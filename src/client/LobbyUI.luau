--!strict
-- De lobby (hoofdmenu), in een staande 9:16-kolom zoals het gevecht:
--  * bovenin je koningslevel, goud en gems,
--  * drie tabbladen onderin: Kaarten, Gevecht (midden) en Ranglijst; je veegt er met een tik tussen,
--  * op Gevecht: je trofeeën, je arena (tik voor alle arena's), de grote GEVECHT-knop,
--    de gratis kist, de kroonkist en je 4 kistplekken.
-- Achter de UI staat een echte 3D-arena (LobbyScene). Alle getallen komen van de server (ProfileClient).
-- Bovenbalk, Gevecht-pagina en onderbalk zijn v3-stijl en staan in HomeScreen.luau (mockup-pixels);
-- de kaartenpagina, ranglijst en pop-ups staan hier nog op het oude 420-brede canvas.

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ChestReveal = require(script.Parent.ChestReveal)
local DeckPage = require(script.Parent.DeckPage)
local HomeScreen = require(script.Parent.HomeScreen)
local Hud = require(script.Parent.Hud)
local LobbyArt = require(script.Parent.LobbyArt)
local LobbyScene = require(script.Parent.LobbyScene)
local MenuScreens = require(script.Parent.MenuScreens)
local ProfileClient = require(script.Parent.ProfileClient)
local RewardsUI = require(script.Parent.RewardsUI)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local LobbyUI = {}

local WIDTH = 420 -- ontwerpbreedte; alles schaalt mee met de kolom
local TAB_HEIGHT = 84 -- onderbalk (HomeScreen.NavHeight = 216 mockup-px) in 420-breed-maten
local TABS = { "Kaarten", "Gevecht", "Ranglijst" }

local gui: ScreenGui
local canvas: Frame
local overlay: Frame
local pageHolder: Frame
local pages: { Frame } = {}
local overlayCanvas: Frame
local columnFrame: Frame
local onBattle: () -> () = function() end

-- Ranglijst
local rankList: ScrollingFrame
local rankStatus: TextLabel

local toastFrame: Frame
local toastLabel: TextLabel
local toastToken = 0
local visible = false
local pendingRewards: BattleTypes.BattleRewards? = nil
local shownChallengeReady = 0 -- hoeveel klare missies we al meldden
local insetTop = 0

----------------------------------------------------------------------------------------------------
-- Algemeen
----------------------------------------------------------------------------------------------------

function LobbyUI.toast(text: string)
	if not toastFrame then
		return
	end
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastFrame.Visible = true
	UIKit.pop(toastFrame, 0.7, 0.25)
	task.delay(2.4, function()
		if token == toastToken then
			toastFrame.Visible = false
		end
	end)
end

local function pageBackground(page: Frame, color: Color3)
	local bg = UIKit.frame(page, "Background", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), C.White)
	bg.ZIndex = 1
	UIKit.gradient(bg, LobbyArt.tint(color, 0.08), LobbyArt.shade(color, 0.45))
	-- Ruitjespatroon, heel licht, zoals een tafelkleed.
	local pattern = UIKit.frame(bg, "Pattern", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	pattern.ZIndex = 1
	pattern.ClipsDescendants = true
	for i = 0, 14 do
		local stripe =
			UIKit.frame(pattern, "Stripe", UDim2.new(0, 34, 2, 0), UDim2.new(0, i * 68 - 200, -0.5, 0), C.White)
		stripe.BackgroundTransparency = 0.95
		stripe.Rotation = 30
		stripe.ZIndex = 1
	end
end

----------------------------------------------------------------------------------------------------
-- Tabbladen
----------------------------------------------------------------------------------------------------

local function selectTab(index: number, instant: boolean?)
	local goal = UDim2.fromOffset(-(index - 1) * WIDTH, 0)
	if instant then
		pageHolder.Position = goal
	else
		UIKit.tween(pageHolder, 0.28, { Position = goal }, Enum.EasingStyle.Quint)
	end
	HomeScreen.selectTab(index, instant)
	if index ~= 1 then
		DeckPage.cancelSwap()
	end
	if index == 3 then
		rankStatus.Text = "Laden..."
		rankStatus.Visible = #rankList:GetChildren() <= 1
		ProfileClient.send("Leaderboard")
	end
end

----------------------------------------------------------------------------------------------------
-- Pop-ups: kist, arena's, nieuwe arena
----------------------------------------------------------------------------------------------------

local function openChestInfo(slotIndex: number)
	local data = ProfileClient.get()
	if not data then
		return
	end
	local slot = data.Chests[slotIndex]
	if not slot or slot.Kind == "" then
		return
	end
	local kind = Progression.Chests[slot.Kind] or Progression.Chests.Snack
	local now = ProfileClient.now()
	local popup = LobbyArt.popup(overlay, kind.Name, 380, 400, LobbyArt.shade(kind.Color, 0.35))
	local body = popup.Body
	local chest = LobbyArt.chest(body, slot.Kind, 130, UDim2.fromOffset(82, 80))
	UIKit.pop(chest, 0.5, 0.4)
	local arena = Progression.Arenas[slot.Arena]
	local arenaLabel = LobbyArt.label(
		body,
		`Arena {slot.Arena}{if arena then ": " .. arena.Name else ""}`,
		UDim2.fromOffset(200, 24),
		UDim2.fromOffset(160, 8),
		14
	)
	arenaLabel.TextXAlignment = Enum.TextXAlignment.Left
	arenaLabel.TextWrapped = true

	-- Wat er in zit.
	local cards = Progression.chestCards(kind, slot.Arena)
	local goldMin, goldMax = Progression.chestGold(kind, slot.Arena)
	local rares, epics = Progression.chestGuarantees(kind, slot.Arena)
	local lines = {
		`{cards} kaarten`,
		`{goldMin} - {goldMax} goud`,
	}
	if rares > 0 then
		table.insert(lines, `Minstens {rares} zeldzaam`)
	end
	if epics > 0 then
		table.insert(lines, `Minstens {epics} episch`)
	end
	for i, line in lines do
		local label =
			LobbyArt.label(body, line, UDim2.fromOffset(200, 24), UDim2.fromOffset(160, 36 + (i - 1) * 28), 17)
		label.TextXAlignment = Enum.TextXAlignment.Left
		if i >= 3 then
			label.TextColor3 = if i == 3 then LobbyArt.RarityColors.Rare else LobbyArt.RarityColors.Epic
		end
	end

	local unlocking = slot.UnlockAt > 0
	local left = if unlocking then slot.UnlockAt - now else Progression.scaled(kind.UnlockTime)
	local busy = false
	for _, other in data.Chests do
		if other.Kind ~= "" and other.UnlockAt > now then
			busy = true
		end
	end
	local status = LobbyArt.label(
		body,
		if unlocking
			then `Open over {ProfileClient.formatLeft(left)}`
			else `Openen duurt {ProfileClient.formatDuration(left)}`,
		UDim2.new(1, 0, 0, 26),
		UDim2.fromOffset(0, 172),
		18,
		2
	)
	status.TextColor3 = C.Gold

	local gems = Progression.gemsToOpen(left)
	if not unlocking then
		local start = LobbyArt.button(
			body,
			"START",
			if busy then L.Grey else L.Yellow,
			if busy then L.GreyDark else L.YellowDark,
			UDim2.fromOffset(170, 62),
			UDim2.new(0.5, 0, 0, 236),
			22
		)
		start.Activated:Connect(function()
			if busy then
				LobbyUI.toast("Er gaat al een kist open")
				return
			end
			ProfileClient.send("UnlockChest", slotIndex)
			popup.Root:Destroy()
		end)
		if busy then
			local note = LobbyArt.label(
				body,
				"Er kan maar één kist tegelijk opengaan",
				UDim2.new(1, 0, 0, 20),
				UDim2.fromOffset(0, 202),
				13
			)
			note.TextColor3 = Color3.fromRGB(200, 210, 255)
		end
	end
	local open, openFace, openLabel = LobbyArt.button(
		body,
		"",
		C.Green,
		C.GreenDark,
		UDim2.fromOffset(170, 52),
		UDim2.new(0.5, 0, 0, if unlocking then 250 else 306),
		20
	)
	openLabel.Text = `NU OPENEN  {gems}`
	openLabel.Size = UDim2.new(1, -40, 0.62, 0)
	openLabel.Position = UDim2.new(0, 10, 0.17, 0)
	LobbyArt.gem(openFace, 28, UDim2.new(1, -20, 0.5, 0))
	open.Activated:Connect(function()
		local current = ProfileClient.get()
		if current and current.Gems < gems then
			LobbyUI.toast("Te weinig gems")
			return
		end
		ProfileClient.send("OpenChest", slotIndex)
		popup.Root:Destroy()
	end)
end

local function openArenaRoad()
	local data = ProfileClient.get()
	if not data then
		return
	end
	local height = math.min(640, canvas.AbsoluteSize.Y / math.max(0.01, UIKit.scale(canvas).Scale) - 120)
	local popup = LobbyArt.popup(overlay, "Arena's", 396, height, Color3.fromRGB(60, 80, 160))
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.ZIndex = 53
	scroll.Parent = popup.Body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = scroll

	local current = Progression.arenaFor(data.Trophies)
	for i = #Progression.Arenas, 1, -1 do
		local arena = Progression.Arenas[i]
		local reached = arena.Index <= data.ArenaReached
		local color = if reached then arena.Color else L.Grey
		local row =
			UIKit.plate(scroll, "Arena", UDim2.fromOffset(362, 158), UDim2.fromScale(0, 0), LobbyArt.shade(color, 0.2))
		row.LayoutOrder = #Progression.Arenas - i
		row.ZIndex = 54
		for _, child in row:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex = 54
			end
		end
		local title = LobbyArt.label(row, `Arena {arena.Index}`, UDim2.fromOffset(120, 18), UDim2.fromOffset(12, 8), 13)
		title.TextXAlignment = Enum.TextXAlignment.Left
		local name = LobbyArt.label(row, arena.Name, UDim2.fromOffset(240, 26), UDim2.fromOffset(12, 26), 21, 2)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local need = UIKit.hudBox(row, "Need", UDim2.fromOffset(96, 30), UDim2.new(1, -106, 0, 10))
		need.ZIndex = 55
		LobbyArt.trophy(need, 24, UDim2.fromOffset(16, 15))
		local needText =
			LobbyArt.label(need, tostring(arena.Trophies), UDim2.new(1, -34, 1, 0), UDim2.fromOffset(30, 0), 16)
		needText.TextXAlignment = Enum.TextXAlignment.Left
		if arena == current then
			local here = UIKit.frame(row, "Here", UDim2.fromOffset(84, 22), UDim2.new(1, -96, 0, 44), C.White)
			here.ZIndex = 56
			UIKit.corner(here, 5)
			UIKit.stroke(here, 1.5)
			UIKit.gradient(here, C.Green, C.GreenDark)
			LobbyArt.label(here, "JIJ HIER", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 12)
		end
		-- De kaarten die je hier vrijspeelt.
		local cards = Progression.cardsOfArena(arena.Index)
		for c, card in cards do
			local tile = LobbyArt.cardTile(row, 62)
			tile.Root.Position = UDim2.fromOffset(12 + (c - 1) * 70, 58)
			tile.Root.ZIndex = 56
			LobbyArt.setCardTile(tile, card.Id, data.Cards[card.Id] or { Level = 1, Count = 0 }, false)
			tile.Bar.Root.Visible = false
			tile.Level.Text = ""
			if not reached then
				tile.Viewport.ImageColor3 = Color3.fromRGB(80, 80, 100)
			end
		end
		if #cards == 0 then
			local soon =
				LobbyArt.label(row, "Kaarten komen eraan!", UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 90), 15)
			soon.TextColor3 = Color3.fromRGB(210, 215, 240)
		end
	end
	-- Begin onderaan (bij arena 1) zodat je omhoog kijkt naar wat er komt.
	task.defer(function()
		scroll.CanvasPosition = Vector2.new(0, math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteSize.Y))
	end)
end

local function celebrateArena(index: number, newCards: { string })
	local arena = Progression.Arenas[index]
	if not arena then
		return
	end
	local popup = LobbyArt.popup(overlay, "Nieuwe arena!", 380, 390, LobbyArt.shade(arena.Color, 0.3))
	local body = popup.Body
	local title = LobbyArt.label(body, arena.Name, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 10), 30, 3)
	UIKit.gradient(title, Color3.fromRGB(255, 250, 200), C.Gold)
	UIKit.pop(title, 2, 0.5)
	local sub =
		LobbyArt.label(body, "Je krijgt deze nieuwe kaarten:", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 58), 16)
	sub.TextColor3 = Color3.fromRGB(220, 225, 255)
	local data = ProfileClient.get()
	local count = math.min(4, #newCards)
	local startX = (364 - (count * 78 + (count - 1) * 8)) / 2
	for i = 1, count do
		local id = newCards[i]
		local tile = LobbyArt.cardTile(body, 78)
		tile.Root.Position = UDim2.fromOffset(startX + (i - 1) * 86, 96)
		LobbyArt.setCardTile(tile, id, (if data then data.Cards[id] else nil) or { Level = 1, Count = 0 }, true)
		tile.Bar.Root.Visible = false
		local s = UIKit.scale(tile.Root)
		s.Scale = 0
		task.delay(0.3 + i * 0.15, function()
			UIKit.tween(s, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end)
	end
	local ok =
		LobbyArt.button(body, "SUPER!", C.Green, C.GreenDark, UDim2.fromOffset(170, 58), UDim2.new(0.5, 0, 0, 290), 22)
	ok.Activated:Connect(function()
		popup.Root:Destroy()
	end)
end

----------------------------------------------------------------------------------------------------
-- Gevecht-pagina
----------------------------------------------------------------------------------------------------

local function onSlot(index: number)
	local data = ProfileClient.get()
	local slot = data and data.Chests[index]
	if not slot or slot.Kind == "" then
		return
	end
	if slot.UnlockAt > 0 and ProfileClient.now() >= slot.UnlockAt then
		ProfileClient.send("OpenChest", index)
	else
		openChestInfo(index)
	end
end

local function onFree()
	local data = ProfileClient.get()
	if data and data.FreeChests > 0 then
		ProfileClient.send("FreeChest")
	else
		LobbyUI.toast("Elke 4 uur staat er een gratis kist klaar")
	end
end

local function onCrown()
	local data = ProfileClient.get()
	if data and data.CrownChestAt == 0 and data.CrownCount >= Progression.CrownsForChest then
		ProfileClient.send("CrownChest")
	elseif data and data.CrownChestAt > 0 then
		LobbyUI.toast("Nieuwe kroonkist over " .. ProfileClient.formatLeft(data.CrownChestAt - ProfileClient.now()))
	else
		LobbyUI.toast(`Verzamel {Progression.CrownsForChest} kronen in gevechten voor de kroonkist`)
	end
end

-- Alles wat uit het profiel komt opnieuw tonen.
local function refresh(data: Progression.ProfileData)
	DeckPage.refresh(data)
	local newCount = 0
	for _ in data.NewCards do
		newCount += 1
	end
	HomeScreen.refresh(data, DeckPage.upgradeCount(data) + newCount)
	LobbyScene.setCrowd(data.Deck)
end

----------------------------------------------------------------------------------------------------
-- Ranglijst
----------------------------------------------------------------------------------------------------

local function buildRankPage(page: Frame)
	pageBackground(page, Color3.fromRGB(90, 70, 170))
	local header = LobbyArt.label(page, "Ranglijst", UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 64), 28, 3)
	header.Name = "Header"
	local sub =
		LobbyArt.label(page, "De beste spelers op trofeeën", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 100), 14)
	sub.Name = "Sub"
	sub.TextColor3 = Color3.fromRGB(210, 210, 250)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.new(1, -20, 1, -(130 + TAB_HEIGHT + 10))
	scroll.Position = UDim2.fromOffset(10, 130)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.ZIndex = 3
	scroll.Parent = page
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = scroll
	rankList = scroll
	rankStatus = LobbyArt.label(page, "", UDim2.new(1, 0, 0, 30), UDim2.fromOffset(0, 200), 18)
end

function LobbyUI.setLeaderboard(entries: { { Name: string, Trophies: number, UserId: number } })
	if not rankList then
		return
	end
	for _, child in rankList:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	rankStatus.Visible = #entries == 0
	rankStatus.Text = "Nog niemand op de ranglijst"
	local me = Players.LocalPlayer.UserId
	local medals = { C.Gold, Color3.fromRGB(210, 220, 235), Color3.fromRGB(225, 150, 90) }
	for i, entry in entries do
		local mine = entry.UserId == me
		local row = UIKit.plate(
			rankList,
			"Row",
			UDim2.fromOffset(384, 48),
			UDim2.fromScale(0, 0),
			if mine then Color3.fromRGB(70, 150, 90) else Color3.fromRGB(70, 80, 150),
			0.1
		)
		row.LayoutOrder = i
		row.ZIndex = 4
		local medal =
			UIKit.frame(row, "Rank", UDim2.fromOffset(34, 34), UDim2.fromOffset(8, 7), medals[i] or L.BlueDark)
		medal.ZIndex = 5
		UIKit.round(medal)
		UIKit.stroke(medal, 2)
		LobbyArt.label(medal, tostring(i), UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 15)
		local name = LobbyArt.label(row, entry.Name, UDim2.fromOffset(220, 30), UDim2.fromOffset(52, 9), 17)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextTruncate = Enum.TextTruncate.AtEnd
		LobbyArt.trophy(row, 26, UDim2.new(1, -96, 0.5, 0))
		local trophies =
			LobbyArt.label(row, tostring(entry.Trophies), UDim2.fromOffset(70, 30), UDim2.new(1, -80, 0, 9), 17)
		trophies.TextXAlignment = Enum.TextXAlignment.Left
		trophies.TextColor3 = Color3.fromRGB(255, 230, 110)
		-- Tik op een speler: bekijk zijn profiel.
		local hit = Instance.new("TextButton")
		hit.Name = "Open"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 10
		hit.Parent = row
		local userId = entry.UserId
		hit.Activated:Connect(function()
			if mine then
				MenuScreens.openOwnProfile()
			elseif typeof(userId) == "number" and userId > 0 then
				ProfileClient.send("ViewProfile", userId)
			end
		end)
	end
end

----------------------------------------------------------------------------------------------------
-- Opbouw
----------------------------------------------------------------------------------------------------

function LobbyUI.init(playerGui: PlayerGui, battleCallback: () -> ())
	onBattle = battleCallback
	local root = Instance.new("ScreenGui")
	root.Name = "Lobby"
	root.ResetOnSpawn = false
	root.IgnoreGuiInset = true
	root.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	root.DisplayOrder = 5
	root.Enabled = false
	gui = root

	-- Op pc: donkere zijkanten naast de kolom.
	local shades: { Frame } = {}
	for i = 1, 2 do
		local shadeFrame = UIKit.frame(root, "SideShade", UDim2.fromScale(0, 1), UDim2.fromScale(0, 0), C.Ink)
		shadeFrame.BackgroundTransparency = 0.25
		shades[i] = shadeFrame
	end

	local column = UIKit.frame(root, "Column", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0))
	columnFrame = column
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.ClipsDescendants = true

	canvas = UIKit.frame(column, "Canvas", UDim2.fromOffset(WIDTH, 800), UDim2.fromScale(0, 0))
	canvas.ZIndex = 1
	local scale = UIKit.scale(canvas)
	-- Pop-ups en meldingen liggen boven de v3-boven- en onderbalk, op een eigen (420-breed) vlak.
	overlayCanvas = UIKit.frame(column, "OverlayCanvas", UDim2.fromOffset(WIDTH, 800), UDim2.fromScale(0, 0))
	overlayCanvas.ZIndex = 10
	local overlayScale = UIKit.scale(overlayCanvas)

	pageHolder = UIKit.frame(canvas, "Pages", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	for i = 1, #TABS do
		local page = UIKit.frame(pageHolder, TABS[i], UDim2.fromScale(1, 1), UDim2.fromOffset((i - 1) * WIDTH, 0))
		page.ZIndex = 2
		pages[i] = page
	end
	pageBackground(pages[1], Color3.fromRGB(60, 100, 200))
	DeckPage.build(pages[1], {
		Overlay = overlayCanvas,
		toast = function(text)
			LobbyUI.toast(text)
		end,
	})
	buildRankPage(pages[3])
	HomeScreen.build(column, {
		onTab = function(i)
			selectTab(i)
		end,
		onBattle = function()
			if ProfileClient.get() then
				onBattle()
			end
		end,
		onArena = openArenaRoad,
		onFree = onFree,
		onCrown = onCrown,
		onSlot = onSlot,
		onShop = function()
			LobbyUI.toast("De winkel komt binnenkort!")
		end,
		onDaily = RewardsUI.openDaily,
		onGift = RewardsUI.openGift,
		onChallenges = RewardsUI.openChallenges,
		onSettings = MenuScreens.openSettings,
		onProfile = MenuScreens.openOwnProfile,
	})
	MenuScreens.build(column)
	RewardsUI.init(column)

	overlay = UIKit.frame(overlayCanvas, "Overlay", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	overlay.ZIndex = 50

	local toast = UIKit.frame(overlayCanvas, "Toast", UDim2.fromOffset(340, 44), UDim2.new(0.5, 0, 0, 120), C.Ink)
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.BackgroundTransparency = 0.1
	toast.ZIndex = 120
	toast.Visible = false
	UIKit.corner(toast, 8)
	UIKit.stroke(toast, 2, C.Gold, 0.3)
	toastLabel = LobbyArt.label(toast, "", UDim2.new(1, -16, 1, -8), UDim2.fromOffset(8, 4), 15)
	toastLabel.TextWrapped = true
	toastLabel.TextColor3 = C.Gold
	toastLabel.ZIndex = 121
	toastFrame = toast

	-- Kolom passend maken: 9:16 midden in beeld, de inhoud schaalt mee met de breedte.
	local function fit()
		local size = root.AbsoluteSize
		if size.Y <= 0 then
			return
		end
		local width = math.min(size.X, size.Y * 9 / 16)
		local spare = (size.X - width) / 2
		column.Size = UDim2.new(0, width, 1, 0)
		shades[1].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Size = UDim2.new(0, spare, 1, 0)
		shades[2].Position = UDim2.new(1, -spare, 0, 0)
		local s = width / WIDTH
		scale.Scale = s
		overlayScale.Scale = s
		local height = size.Y / s
		canvas.Size = UDim2.fromOffset(WIDTH, height)
		overlayCanvas.Size = UDim2.fromOffset(WIDTH, height)
		Hud.setScale(width / Hud.DesignWidth)
		-- Op een telefoon staan de Roblox-knoppen linksboven over de kolom: schuif de bovenbalk eronder.
		local inset = GuiService:GetGuiInset().Y
		insetTop = if spare < 60 then inset / s else 0
		HomeScreen.fit(width, size.Y, if spare < 60 then inset else 0)
		for _, page in pages do
			for _, child in page:GetChildren() do
				local base = child:GetAttribute("BaseY")
				if child:IsA("GuiObject") and typeof(base) == "number" then
					child.Position = UDim2.new(child.Position.X, UDim.new(0, base + insetTop))
				end
			end
		end
		DeckPage.setInsets(insetTop + HomeScreen.TopHeight * WIDTH / Hud.DesignWidth + 4, TAB_HEIGHT + 4)
		rankList.Size = UDim2.new(1, -20, 1, -(130 + insetTop + TAB_HEIGHT + 10))
		toast.Position = UDim2.new(0.5, 0, 0, insetTop + 64)
	end
	-- Onderdelen bovenin de pagina's schuiven mee met de bovenbalk.
	for _, page in pages do
		for _, child in page:GetChildren() do
			if child:IsA("GuiObject") and child.Position.Y.Scale == 0 and child.Name ~= "Background" then
				child:SetAttribute("BaseY", child.Position.Y.Offset)
			end
		end
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	selectTab(2, true)
	root.Parent = playerGui
	fit()
	Hud.preload()

	ProfileClient.Changed:Connect(function(data)
		refresh(data)
		-- Missie gepakt: dan mag een nieuwe klare missie weer gemeld worden.
		local ready = Challenges.readyCount(data.Challenges, Progression.dayIndex(ProfileClient.now()))
		shownChallengeReady = math.min(shownChallengeReady, ready)
		if visible and not pendingRewards then
			RewardsUI.autoShow()
		end
	end)
	local existing = ProfileClient.get()
	if existing then
		refresh(existing)
	end

	-- Aftellen en kleine animaties.
	local timer = 0
	RunService.RenderStepped:Connect(function(dt)
		if not visible then
			return
		end
		timer += dt
		if timer >= 0.25 then
			timer = 0
			local data = ProfileClient.get()
			if data then
				HomeScreen.updateTimers(data)
				RewardsUI.update()
			end
		end
		DeckPage.step(dt)
		HomeScreen.step(dt)
	end)
end

-- Laat de lobby zien (bij het begin en na een gevecht). `rewards` = beloningen van het laatste gevecht.
function LobbyUI.show(rewards: BattleTypes.BattleRewards?)
	visible = true
	gui.Enabled = true
	selectTab(2, true)
	LobbyScene.show()
	local blur = Lighting:FindFirstChild("BattleBlur")
	if blur and blur:IsA("BlurEffect") then
		blur.Size = 0
	end
	pendingRewards = rewards
	local r = pendingRewards
	if r and r.newArena > 0 then
		pendingRewards = nil
		task.delay(0.4, function()
			celebrateArena(r.newArena, r.newCards)
		end)
	end
	-- Eerste keer vandaag in de lobby: de dagelijkse beloning komt vanzelf (niet bovenop een nieuwe arena).
	if not (r and r.newArena > 0) then
		task.delay(0.6, function()
			if visible then
				RewardsUI.autoShow()
			end
		end)
	end
	-- Missie gehaald in het laatste gevecht? Even melden (de knop rechts krijgt ook een rondje).
	if r then
		task.delay(1, function()
			local data = ProfileClient.get()
			if not visible or not data then
				return
			end
			local ready = Challenges.readyCount(data.Challenges, Progression.dayIndex(ProfileClient.now()))
			if ready > shownChallengeReady then
				LobbyUI.toast("Missie gehaald! Pak je beloning bij Missies.")
			end
			shownChallengeReady = ready
		end)
	end
	-- Nieuwe kist in je kistplekken: even laten stuiteren.
	if r and r.chest ~= "" then
		local data = ProfileClient.get()
		if data then
			for i, slot in data.Chests do
				if slot.Kind == r.chest and slot.UnlockAt == 0 then
					task.delay(0.3, function()
						HomeScreen.popSlot(i)
					end)
				end
			end
		end
	end
end

function LobbyUI.hide()
	visible = false
	gui.Enabled = false
	LobbyScene.hide()
	RewardsUI.close()
	MenuScreens.close()
	for _, child in overlay:GetChildren() do
		child:Destroy()
	end
end

function LobbyUI.isVisible(): boolean
	return visible
end

-- Dagelijkse beloning of speeltijd-cadeau gepakt (bericht van de server).
function LobbyUI.rewardClaimed(result: BattleTypes.RewardResult)
	RewardsUI.claimed(result)
end

-- Profiel van een andere speler (antwoord van de server).
function LobbyUI.showPublicProfile(profile: Progression.PublicProfile?)
	if not visible then
		return
	end
	if profile then
		MenuScreens.openPublicProfile(profile)
	else
		LobbyUI.toast("Dit profiel kon niet geladen worden")
	end
end

-- Een kist gaat open (bericht van de server).
function LobbyUI.playChest(reward: BattleTypes.ChestReward)
	ChestReveal.play(columnFrame, reward, nil)
end

return LobbyUI
