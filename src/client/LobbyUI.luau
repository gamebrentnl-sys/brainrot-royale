--!strict
-- De lobby (hoofdmenu), in een staande 9:16-kolom zoals het gevecht:
--  * bovenin je koningslevel, goud en gems,
--  * drie tabbladen onderin: Kaarten, Gevecht (midden) en Ranglijst; je veegt er met een tik tussen,
--  * op Gevecht: je trofeeën, je arena (tik voor alle arena's), de grote GEVECHT-knop,
--    de gratis kist, de kroonkist en je 4 kistplekken.
-- Achter de UI staat een echte 3D-arena (LobbyScene). Alle getallen komen van de server (ProfileClient).

local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ChestReveal = require(script.Parent.ChestReveal)
local DeckPage = require(script.Parent.DeckPage)
local LobbyArt = require(script.Parent.LobbyArt)
local LobbyScene = require(script.Parent.LobbyScene)
local ProfileClient = require(script.Parent.ProfileClient)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local L = LobbyArt.Colors

local LobbyUI = {}

local WIDTH = 420 -- ontwerpbreedte; alles schaalt mee met de kolom
local TAB_HEIGHT = 78
local TABS = { "Kaarten", "Gevecht", "Ranglijst" }

type ChestSlotView = {
	Button: TextButton,
	Plate: Frame,
	ChestHolder: Frame,
	Chest: Frame?,
	Kind: string,
	Top: TextLabel,
	Bottom: TextLabel,
	GemIcon: Frame,
	Empty: TextLabel,
}

local gui: ScreenGui
local canvas: Frame
local overlay: Frame
local pageHolder: Frame
local pages: { Frame } = {}
local tabButtons: { { Button: TextButton, Face: Frame, Label: TextLabel, Badge: Frame } } = {}
local onBattle: () -> () = function() end

-- Bovenbalk
local kingShield: TextLabel
local nameLabel: TextLabel
local xpBar: LobbyArt.Bar
local goldLabel: TextLabel
local gemLabel: TextLabel

-- Gevecht-pagina
local trophyLabel: TextLabel
local arenaBanner: Frame
local arenaNumber: TextLabel
local arenaName: TextLabel
local arenaBar: LobbyArt.Bar
local battleButton: TextButton
local slotViews: { ChestSlotView } = {}
local freeChest: { Button: TextButton, Label: TextLabel, Badge: Frame, BadgeText: TextLabel }
local crownChest: { Button: TextButton, Label: TextLabel, Bar: LobbyArt.Bar }

-- Ranglijst
local rankList: ScrollingFrame
local rankStatus: TextLabel

local toastFrame: Frame
local toastLabel: TextLabel
local toastToken = 0
local visible = false
local pendingRewards: BattleTypes.BattleRewards? = nil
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
	for i, tab in tabButtons do
		local active = i == index
		LobbyArt.setButtonColor(tab.Face, if active then L.Yellow else L.BlueDark)
		tab.Label.TextColor3 = if active then C.White else Color3.fromRGB(190, 205, 255)
		UIKit.tween(tab.Button, 0.15, {
			Size = UDim2.fromOffset(if active then 150 else 124, if active then 62 else 52),
		}, Enum.EasingStyle.Back)
	end
	if index ~= 1 then
		DeckPage.cancelSwap()
	end
	if index == 3 then
		rankStatus.Text = "Laden..."
		rankStatus.Visible = #rankList:GetChildren() <= 1
		ProfileClient.send("Leaderboard")
	end
end

local function buildTabBar()
	local bar = UIKit.frame(canvas, "Tabs", UDim2.new(1, 0, 0, TAB_HEIGHT), UDim2.new(0, 0, 1, -TAB_HEIGHT), C.Ink)
	bar.BackgroundTransparency = 0.2
	bar.ZIndex = 30
	UIKit.gradient(bar, Color3.fromRGB(40, 50, 110), C.Ink)
	local line = UIKit.frame(bar, "Line", UDim2.new(1, 0, 0, 2), UDim2.fromScale(0, 0), C.White)
	line.BackgroundTransparency = 0.7
	line.ZIndex = 31
	for i, name in TABS do
		local button, face, label = LobbyArt.button(
			bar,
			string.upper(name),
			L.BlueDark,
			LobbyArt.shade(L.BlueDark, 0.4),
			UDim2.fromOffset(124, 52),
			UDim2.new(0, 70 + (i - 1) * 140, 0.5, -4),
			16
		)
		local badge = UIKit.frame(button, "Badge", UDim2.fromOffset(26, 26), UDim2.new(1, 4, 0, -8), C.White)
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.ZIndex = button.ZIndex + 10
		badge.Visible = false
		UIKit.round(badge)
		UIKit.stroke(badge, 2)
		UIKit.gradient(badge, Color3.fromRGB(255, 120, 120), L.RedDark)
		local badgeText = LobbyArt.label(badge, "", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 14)
		badgeText.Name = "Count"
		button.Activated:Connect(function()
			selectTab(i)
		end)
		tabButtons[i] = { Button = button, Face = face, Label = label, Badge = badge }
	end
end

----------------------------------------------------------------------------------------------------
-- Bovenbalk
----------------------------------------------------------------------------------------------------

local topBar: Frame

local function buildTopBar()
	local bar = UIKit.frame(canvas, "TopBar", UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 0))
	bar.ZIndex = 30
	topBar = bar
	local back = UIKit.frame(bar, "Shade", UDim2.new(1, 0, 1, 20), UDim2.fromOffset(0, -10), C.Ink)
	back.ZIndex = 30
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.35, 1)
	fade.Parent = back

	local _, shieldText = LobbyArt.levelShield(bar, 1, 40, UDim2.fromOffset(30, 26))
	kingShield = shieldText
	nameLabel =
		LobbyArt.label(bar, Players.LocalPlayer.DisplayName, UDim2.fromOffset(150, 22), UDim2.fromOffset(56, 4), 17)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.ZIndex = 33
	xpBar = LobbyArt.bar(bar, UDim2.fromOffset(120, 16), UDim2.fromOffset(56, 29), L.Blue, 10)
	xpBar.Root.ZIndex = 31

	local goldPill, goldValue = LobbyArt.pill(bar, 112, UDim2.new(1, -228, 0, 11))
	goldPill.ZIndex = 31
	goldValue.ZIndex = 34
	LobbyArt.coin(goldPill, 30, UDim2.fromOffset(6, 15)).ZIndex = 35
	goldLabel = goldValue
	local gemPill, gemValue = LobbyArt.pill(bar, 100, UDim2.new(1, -108, 0, 11))
	gemPill.ZIndex = 31
	gemValue.ZIndex = 34
	LobbyArt.gem(gemPill, 32, UDim2.fromOffset(6, 15)).ZIndex = 35
	gemLabel = gemValue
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

local function makeChestSlot(parent: Frame, index: number): ChestSlotView
	local button = Instance.new("TextButton")
	button.Name = "ChestSlot" .. index
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromOffset(96, 112)
	button.ZIndex = 10
	button.Parent = parent
	local plate = UIKit.frame(button, "Plate", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), C.Ink)
	plate.BackgroundTransparency = 0.35
	plate.ZIndex = 10
	UIKit.corner(plate, 8)
	UIKit.stroke(plate, 2, C.White, 0.75)
	local holder = UIKit.frame(button, "ChestHolder", UDim2.fromOffset(70, 70), UDim2.new(0.5, 0, 0, 44))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.ZIndex = 11
	local top = LobbyArt.label(button, "", UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 4), 13)
	top.ZIndex = 20
	local bottom = LobbyArt.label(button, "", UDim2.new(1, -6, 0, 20), UDim2.new(0, 3, 1, -26), 15)
	bottom.ZIndex = 20
	local gemIcon = LobbyArt.gem(button, 20, UDim2.new(0, 18, 1, -16))
	gemIcon.ZIndex = 21
	gemIcon.Visible = false
	local empty = LobbyArt.label(button, "Kistplek", UDim2.new(1, -8, 1, 0), UDim2.fromOffset(4, 0), 14)
	empty.TextColor3 = Color3.fromRGB(170, 180, 220)
	empty.TextTransparency = 0.3
	empty.ZIndex = 20
	button.Activated:Connect(function()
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
	end)
	return {
		Button = button,
		Plate = plate,
		ChestHolder = holder,
		Chest = nil,
		Kind = "",
		Top = top,
		Bottom = bottom,
		GemIcon = gemIcon,
		Empty = empty,
	}
end

local function buildBattlePage(page: Frame)
	-- Trofeeën bovenaan, tik = alle arena's.
	local trophyButton = Instance.new("TextButton")
	trophyButton.Name = "Trophies"
	trophyButton.Text = ""
	trophyButton.AutoButtonColor = false
	trophyButton.BackgroundTransparency = 1
	trophyButton.Size = UDim2.fromOffset(150, 40)
	trophyButton.AnchorPoint = Vector2.new(0.5, 0)
	trophyButton.Position = UDim2.new(0.5, 0, 0, 62)
	trophyButton.ZIndex = 10
	trophyButton.Parent = page
	local trophyPill = UIKit.hudBox(trophyButton, "Pill", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	trophyPill.ZIndex = 10
	LobbyArt.trophy(trophyPill, 36, UDim2.fromOffset(24, 19))
	trophyLabel = LobbyArt.label(trophyPill, "0", UDim2.new(1, -52, 1, 0), UDim2.fromOffset(46, 0), 22, 2)
	trophyLabel.TextXAlignment = Enum.TextXAlignment.Left
	trophyLabel.TextColor3 = Color3.fromRGB(255, 230, 110)
	trophyButton.Activated:Connect(openArenaRoad)

	-- Arenabanner.
	local bannerButton = Instance.new("TextButton")
	bannerButton.Name = "ArenaBanner"
	bannerButton.Text = ""
	bannerButton.AutoButtonColor = false
	bannerButton.BackgroundTransparency = 1
	bannerButton.Size = UDim2.fromOffset(340, 96)
	bannerButton.AnchorPoint = Vector2.new(0.5, 0)
	bannerButton.Position = UDim2.new(0.5, 0, 0, 112)
	bannerButton.ZIndex = 10
	bannerButton.Parent = page
	local banner = UIKit.plate(bannerButton, "Plate", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), L.Blue, 0.15)
	banner.ZIndex = 10
	arenaBanner = banner
	arenaNumber = LobbyArt.label(banner, "ARENA 1", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 8), 14)
	arenaNumber.TextColor3 = Color3.fromRGB(255, 240, 200)
	arenaName = LobbyArt.label(banner, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 26), 28, 3)
	arenaBar = LobbyArt.bar(banner, UDim2.new(1, -60, 0, 18), UDim2.new(0, 30, 0, 66), C.Gold, 11)
	bannerButton.Activated:Connect(openArenaRoad)

	-- Gratis kist (links) en kroonkist (rechts) naast de gevechtsknop.
	local function sideButton(x: number): TextButton
		local button = Instance.new("TextButton")
		button.Text = ""
		button.AutoButtonColor = false
		button.BackgroundTransparency = 1
		button.Size = UDim2.fromOffset(88, 92)
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.new(0, x, 1, -TAB_HEIGHT - 196)
		button.ZIndex = 10
		button.Parent = page
		local plate = UIKit.hudBox(button, "Plate", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
		plate.ZIndex = 10
		return button
	end
	local freeButton = sideButton(56)
	LobbyArt.chest(freeButton, "Free", 58, UDim2.fromOffset(44, 36))
	local freeLabel = LobbyArt.label(freeButton, "", UDim2.new(1, -4, 0, 18), UDim2.new(0, 2, 1, -22), 12)
	freeLabel.ZIndex = 20
	local freeBadge = UIKit.frame(freeButton, "Badge", UDim2.fromOffset(24, 24), UDim2.new(1, 6, 0, -6), C.White)
	freeBadge.AnchorPoint = Vector2.new(1, 0)
	freeBadge.ZIndex = 22
	UIKit.round(freeBadge)
	UIKit.stroke(freeBadge, 2)
	UIKit.gradient(freeBadge, Color3.fromRGB(255, 120, 120), L.RedDark)
	local freeBadgeText = LobbyArt.label(freeBadge, "", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 13)
	freeBadgeText.ZIndex = 23
	freeButton.Activated:Connect(function()
		local data = ProfileClient.get()
		if data and data.FreeChests > 0 then
			ProfileClient.send("FreeChest")
		else
			LobbyUI.toast("Elke 4 uur staat er een gratis kist klaar")
		end
	end)
	freeChest = { Button = freeButton, Label = freeLabel, Badge = freeBadge, BadgeText = freeBadgeText }

	local crownButton = sideButton(WIDTH - 56)
	LobbyArt.chest(crownButton, "Crown", 58, UDim2.fromOffset(44, 34))
	local crownBar = LobbyArt.bar(crownButton, UDim2.new(1, -12, 0, 16), UDim2.new(0, 6, 1, -24), C.Gold, 11)
	crownBar.Root.ZIndex = 18
	crownBar.Fill.ZIndex = 19
	crownBar.Label.ZIndex = 21
	local crownLabel = LobbyArt.label(crownButton, "", UDim2.new(1, -4, 0, 16), UDim2.new(0, 2, 1, -24), 12)
	crownLabel.ZIndex = 22
	crownButton.Activated:Connect(function()
		local data = ProfileClient.get()
		if data and data.CrownChestAt == 0 and data.CrownCount >= Progression.CrownsForChest then
			ProfileClient.send("CrownChest")
		elseif data and data.CrownChestAt > 0 then
			LobbyUI.toast("Nieuwe kroonkist over " .. ProfileClient.formatLeft(data.CrownChestAt - ProfileClient.now()))
		else
			LobbyUI.toast(`Verzamel {Progression.CrownsForChest} kronen in gevechten voor de kroonkist`)
		end
	end)
	crownChest = { Button = crownButton, Label = crownLabel, Bar = crownBar }

	-- De grote gevechtsknop.
	local button = LobbyArt.button(
		page,
		"GEVECHT!",
		L.Yellow,
		L.YellowDark,
		UDim2.fromOffset(200, 82),
		UDim2.new(0.5, 0, 1, -TAB_HEIGHT - 200),
		32
	)
	battleButton = button
	button.Activated:Connect(function()
		if ProfileClient.get() then
			onBattle()
		end
	end)

	-- Vier kistplekken.
	local row =
		UIKit.frame(page, "ChestSlots", UDim2.fromOffset(4 * 96 + 3 * 6, 112), UDim2.new(0.5, 0, 1, -TAB_HEIGHT - 10))
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.ZIndex = 10
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	for i = 1, Progression.ChestSlots do
		local view = makeChestSlot(row, i)
		view.Button.LayoutOrder = i
		slotViews[i] = view
	end
end

-- Teksten die elke halve seconde veranderen (aftellen van kisten).
local function updateTimers()
	local data = ProfileClient.get()
	if not data then
		return
	end
	local now = ProfileClient.now()
	for i, view in slotViews do
		local slot = data.Chests[i]
		if not slot or slot.Kind == "" then
			continue
		end
		local kind = Progression.Chests[slot.Kind] or Progression.Chests.Snack
		view.GemIcon.Visible = false
		if slot.UnlockAt > 0 and now >= slot.UnlockAt then
			view.Top.Text = ""
			view.Bottom.Text = "OPEN!"
			view.Bottom.TextColor3 = Color3.fromRGB(150, 255, 140)
			view.Plate.BackgroundColor3 = Color3.fromRGB(40, 120, 60)
			local s = UIKit.scale(view.ChestHolder)
			s.Scale = 1 + math.abs(math.sin(os.clock() * 4)) * 0.08
		elseif slot.UnlockAt > 0 then
			view.Top.Text = ProfileClient.formatLeft(slot.UnlockAt - now)
			view.Top.TextColor3 = C.White
			view.Bottom.Text = tostring(Progression.gemsToOpen(slot.UnlockAt - now))
			view.Bottom.TextColor3 = C.White
			view.GemIcon.Visible = true
			view.Plate.BackgroundColor3 = Color3.fromRGB(30, 70, 150)
		else
			view.Top.Text = ProfileClient.formatDuration(Progression.scaled(kind.UnlockTime))
			view.Top.TextColor3 = Color3.fromRGB(255, 230, 110)
			view.Bottom.Text = "Openen"
			view.Bottom.TextColor3 = C.White
			view.Plate.BackgroundColor3 = C.Ink
		end
	end

	-- Gratis kist.
	if data.FreeChests > 0 then
		freeChest.Label.Text = "OPEN!"
		freeChest.Label.TextColor3 = Color3.fromRGB(150, 255, 140)
		freeChest.Badge.Visible = true
		freeChest.BadgeText.Text = tostring(data.FreeChests)
	else
		freeChest.Label.Text = ProfileClient.formatLeft(data.FreeChestAt - now)
		freeChest.Label.TextColor3 = C.White
		freeChest.Badge.Visible = false
	end

	-- Kroonkist.
	if data.CrownChestAt > 0 then
		LobbyArt.setBar(crownChest.Bar, 0, "")
		crownChest.Label.Text = ProfileClient.formatLeft(data.CrownChestAt - now)
	elseif data.CrownCount >= Progression.CrownsForChest then
		LobbyArt.setBar(crownChest.Bar, 1, "", C.Green)
		crownChest.Label.Text = "OPEN!"
	else
		LobbyArt.setBar(crownChest.Bar, data.CrownCount / Progression.CrownsForChest, "", C.Gold)
		crownChest.Label.Text = `{data.CrownCount}/{Progression.CrownsForChest}`
	end
end

-- Alles wat uit het profiel komt opnieuw tonen.
local function refresh(data: Progression.ProfileData)
	kingShield.Text = tostring(data.KingLevel)
	local xpNeeded = Progression.KingXp[data.KingLevel]
	if xpNeeded then
		LobbyArt.setBar(xpBar, data.Xp / xpNeeded, `{data.Xp}/{xpNeeded}`)
	else
		LobbyArt.setBar(xpBar, 1, "MAX", C.Gold)
	end
	goldLabel.Text = tostring(data.Gold)
	gemLabel.Text = tostring(data.Gems)
	trophyLabel.Text = tostring(data.Trophies)

	local arena = Progression.arenaFor(data.Trophies)
	arenaNumber.Text = `ARENA {arena.Index}`
	arenaName.Text = arena.Name
	local skin = arenaBanner:FindFirstChild("Skin")
	if skin and skin:IsA("ImageLabel") then
		skin.ImageColor3 = arena.Color
	else
		local gradient = arenaBanner:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = ColorSequence.new(LobbyArt.tint(arena.Color, 0.1), LobbyArt.shade(arena.Color, 0.3))
		end
	end
	local nextArena = Progression.Arenas[arena.Index + 1]
	if nextArena then
		local span = nextArena.Trophies - arena.Trophies
		LobbyArt.setBar(
			arenaBar,
			(data.Trophies - arena.Trophies) / span,
			`{data.Trophies}/{nextArena.Trophies} naar {nextArena.Name}`
		)
	else
		LobbyArt.setBar(arenaBar, 1, "Hoogste arena!")
	end

	for i, view in slotViews do
		local slot = data.Chests[i]
		local kind = if slot then slot.Kind else ""
		if kind ~= view.Kind then
			view.Kind = kind
			local old = view.Chest
			if old then
				old:Destroy()
			end
			view.Chest = nil
			if kind ~= "" then
				view.Chest = LobbyArt.chest(view.ChestHolder, kind, 70, UDim2.fromScale(0.5, 0.5))
				UIKit.pop(view.ChestHolder, 0.3, 0.4)
			else
				UIKit.scale(view.ChestHolder).Scale = 1
			end
		end
		view.Empty.Visible = kind == ""
		view.Top.Visible = kind ~= ""
		view.Bottom.Visible = kind ~= ""
		if kind == "" then
			view.GemIcon.Visible = false
			view.Plate.BackgroundColor3 = C.Ink
		end
	end
	updateTimers()

	DeckPage.refresh(data)
	local upgrades = DeckPage.upgradeCount(data)
	local newCount = 0
	for _ in data.NewCards do
		newCount += 1
	end
	local deckTab = tabButtons[1]
	if deckTab then
		local count = upgrades + newCount
		deckTab.Badge.Visible = count > 0
		local text = deckTab.Badge:FindFirstChild("Count")
		if text and text:IsA("TextLabel") then
			text.Text = tostring(count)
		end
	end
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
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.ClipsDescendants = true

	canvas = UIKit.frame(column, "Canvas", UDim2.fromOffset(WIDTH, 800), UDim2.fromScale(0, 0))
	local scale = UIKit.scale(canvas)

	pageHolder = UIKit.frame(canvas, "Pages", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	for i = 1, #TABS do
		local page = UIKit.frame(pageHolder, TABS[i], UDim2.fromScale(1, 1), UDim2.fromOffset((i - 1) * WIDTH, 0))
		page.ZIndex = 2
		pages[i] = page
	end
	pageBackground(pages[1], Color3.fromRGB(60, 100, 200))
	DeckPage.build(pages[1], {
		Overlay = canvas,
		toast = function(text)
			LobbyUI.toast(text)
		end,
	})
	buildBattlePage(pages[2])
	buildRankPage(pages[3])
	buildTopBar()
	buildTabBar()

	overlay = UIKit.frame(canvas, "Overlay", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	overlay.ZIndex = 50

	local toast = UIKit.frame(canvas, "Toast", UDim2.fromOffset(340, 44), UDim2.new(0.5, 0, 0, 120), C.Ink)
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
		local height = size.Y / s
		canvas.Size = UDim2.fromOffset(WIDTH, height)
		-- Op een telefoon staan de Roblox-knoppen linksboven over de kolom: schuif de bovenbalk eronder.
		local inset = GuiService:GetGuiInset().Y
		insetTop = if spare < 60 then inset / s else 0
		topBar.Position = UDim2.fromOffset(0, insetTop + 4)
		for _, page in pages do
			for _, child in page:GetChildren() do
				local base = child:GetAttribute("BaseY")
				if child:IsA("GuiObject") and typeof(base) == "number" then
					child.Position = UDim2.new(child.Position.X, UDim.new(0, base + insetTop))
				end
			end
		end
		DeckPage.setInsets(insetTop + 60, TAB_HEIGHT + 4)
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

	ProfileClient.Changed:Connect(function(data)
		refresh(data)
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
			updateTimers()
		end
		DeckPage.step(dt)
		-- De gevechtsknop "ademt" zachtjes.
		local s = UIKit.scale(battleButton)
		s.Scale = 1 + math.sin(os.clock() * 3) * 0.025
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
	-- Nieuwe kist in je kistplekken: even laten stuiteren.
	if r and r.chest ~= "" then
		local data = ProfileClient.get()
		if data then
			for i, slot in data.Chests do
				if slot.Kind == r.chest and slot.UnlockAt == 0 then
					local view = slotViews[i]
					if view then
						task.delay(0.3, function()
							UIKit.pop(view.ChestHolder, 1.6, 0.5)
						end)
					end
				end
			end
		end
	end
end

function LobbyUI.hide()
	visible = false
	gui.Enabled = false
	LobbyScene.hide()
	for _, child in overlay:GetChildren() do
		child:Destroy()
	end
end

function LobbyUI.isVisible(): boolean
	return visible
end

-- Een kist gaat open (bericht van de server).
function LobbyUI.playChest(reward: BattleTypes.ChestReward)
	ChestReveal.play(canvas, reward, nil)
end

return LobbyUI
