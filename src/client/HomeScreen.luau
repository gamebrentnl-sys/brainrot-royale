--!strict
-- Homescherm v3 (Supercell-achtige stijl), precies volgens de goedgekeurde mockup
-- (/mnt/project-files/ui-v3/mockup-home-1080x1920.png, tekenscript tools/ui_v3/kit.js).
-- Alle maten zijn mockup-pixels (scherm 1080 breed), net als de gevechts-HUD (Hud.luau).
--
-- Lagen in de kolom:
--  * TopBar (altijd): level-schild met XP, naam, goud en gems.
--  * Home (schuift mee met de tabbladen): trofeeën, arena-lint, trofeeënweg, Gevecht!-knop,
--    gratis box, kroonbox en de 4 kistvakken.
--  * Nav (altijd): onderbalk met 3 tabbladen, het actieve tabblad is opgetild.
-- LobbyUI regelt de rest (kaartenpagina, ranglijst, pop-ups) en geeft de klikken door.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Progression = require(ReplicatedStorage.Shared.Progression)
local Hud = require(script.Parent.Hud)
local ProfileClient = require(script.Parent.ProfileClient)

local HomeScreen = {}

local W = 1080
local TOP_H = 140
local HOME_TOP_H = 380
local HOME_BOTTOM_H = 960 -- mockup y 960..1920
local NAV_H = 244 -- mockup y 1676..1920
HomeScreen.NavHeight = 220 -- zichtbare hoogte van de onderbalk (zonder het opgetilde tabblad)
HomeScreen.TopHeight = 130

local CREAM = Hud.Cream
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local INK_ORANGE = Color3.fromRGB(90, 35, 6)
local GOLD_TEXT = Color3.fromRGB(255, 230, 128)
local MUTED = Color3.fromRGB(138, 134, 184)

local TABS = { "Kaarten", "Gevecht", "Ranglijst" }
local NAV_ICONS = { "nav_cards", "nav_battle", "nav_rank" }

-- Kist uit het profiel -> plaatje in de atlas.
local CHEST_ART: { [string]: string } = {
	Snack = "chest_snack",
	Golden = "chest_golden",
	Giant = "chest_fridge",
	Magic = "chest_pizza",
	Crown = "chest_crown",
	Free = "chest_free",
}
local CHEST_SLOT: { [string]: string } = {
	Snack = "slotBlue",
	Golden = "slotGold",
	Giant = "slotOrange",
	Magic = "slotPurple",
}

export type Callbacks = {
	onTab: (index: number) -> (),
	onBattle: () -> (),
	onArena: () -> (),
	onFree: () -> (),
	onCrown: () -> (),
	onSlot: (index: number) -> (),
	onShop: () -> (),
}

type SlotView = {
	Root: Frame,
	Face: Frame,
	Rays: ImageLabel,
	Plate: ImageLabel,
	ChestHolder: Frame,
	Chest: ImageLabel,
	Ribbon: ImageLabel,
	OpenText: Hud.Text,
	Timer: Hud.Text,
	CostPill: ImageLabel,
	CostGem: ImageLabel,
	Cost: Hud.Text,
	Name: Hud.Text,
	TimePill: ImageLabel,
	Time: Hud.Text,
	Empty: Hud.Text,
	Kind: string,
	State: string,
}

local cb: Callbacks
local topCanvas: Frame
local homeLayer: Frame
local homeTop: Frame
local navCanvas: Frame
local currentTab = 2

local levelText: Hud.Text
local xpFill: ImageLabel
local xpText: Hud.Text
local goldText: Hud.Text
local gemText: Hud.Text
local trophyText: Hud.Text
local arenaNumber: Hud.Text
local arenaName: Hud.Text
local roadFill: ImageLabel
local roadText: Hud.Text
local roadNext: Hud.Text
local battleFace: Frame
local slots: { SlotView } = {}
local free: { Face: Frame, Chest: ImageLabel, Sub: Hud.Text, Badge: ImageLabel, BadgeText: Hud.Text, Ready: boolean }
local crown: {
	Face: Frame,
	Chest: ImageLabel,
	Sub: Hud.Text,
	Bar: Frame,
	Fill: ImageLabel,
	BarText: Hud.Text,
	Badge: ImageLabel,
	Ready: boolean,
}
local navActive: ImageLabel
local navIcons: { ImageLabel } = {}
local navLabel: Hud.Text
local deckBadge: ImageLabel
local deckBadgeText: Hud.Text

---------------------------------------------------------------------------
-- Hulpjes
---------------------------------------------------------------------------

local function tween(
	object: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local t = TweenService:Create(
		object,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- Vlak dat altijd de verhouding w:h houdt en aan de boven- of onderkant van de kolom vastzit.
local function canvas(parent: Instance, name: string, h: number, anchorY: number, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0, anchorY)
	f.Position = UDim2.fromScale(0, anchorY)
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	Hud.setDesign(f, W, h)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / h
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = f
	f.Parent = parent
	return f
end

local function image(
	parent: Instance,
	piece: string,
	x: number,
	y: number,
	w: number,
	h: number,
	detail: number?,
	z: number?
): ImageLabel
	local img = Hud.image(parent, piece, x, y, w, h, detail)
	img.ZIndex = z or 1
	return img
end

local function text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	size: number,
	opts: Hud.TextOptions?,
	z: number?
): Hud.Text
	local t = Hud.text(parent, value, x, y, size, opts)
	t.Frame.ZIndex = z or 5
	return t
end

-- Knop die indeukt bij aanraken (0,94) en terugveert (Back Out). Inhoud hoort in de teruggegeven Face.
local function pressable(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	onClick: () -> ()
): Frame
	local root = Hud.frame(parent, name, x, y, w, h)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(face, w, h)
	face.Parent = root
	local button = Instance.new("TextButton")
	button.Name = "Hit"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 20
	button.Parent = root
	local function release()
		if face:GetAttribute("Pressed") then
			face:SetAttribute("Pressed", false)
			tween(face, 0.2, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		end
	end
	button.MouseButton1Down:Connect(function()
		face:SetAttribute("Pressed", true)
		tween(face, 0.06, { Size = UDim2.fromScale(0.94, 0.94) })
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Activated:Connect(function()
		release()
		onClick()
	end)
	return face
end

-- Kort "plop": 0 -> 1,15 -> 1 (Back Out).
local function pop(object: GuiObject, from: number?)
	object.Size = UDim2.fromScale(from or 0.3, from or 0.3)
	tween(object, 0.3, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
end

-- 1250 -> "1.250"
local function thousands(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end

-- Teller die optelt naar een nieuw getal (Quad Out, 0,6 s).
local function counter(t: Hud.Text, format: (number) -> string)
	local value = Instance.new("NumberValue")
	local first = true
	value.Changed:Connect(function(v)
		t:set(format(v))
	end)
	return function(target: number)
		if first then
			first = false
			value.Value = target
			t:set(format(target))
			return
		end
		if math.abs(target - value.Value) < 0.5 then
			return
		end
		tween(value, 0.7, { Value = target })
	end
end

local setGold: (number) -> ()
local setGems: (number) -> ()
local setTrophies: (number) -> ()

-- Balk vullen: de vulling is een 9-slice die korter wordt. Heel kort = verbergen.
local function setFill(fill: ImageLabel, x: number, y: number, fullW: number, h: number, frac: number)
	local w = math.max(0, math.min(1, frac)) * fullW
	fill.Visible = w >= h * 0.7
	local parent = fill.Parent :: Instance
	Hud.place(fill, parent, x, y, math.max(w, 1), h)
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

local function buildTop(column: Frame)
	topCanvas = canvas(column, "HomeTopBar", TOP_H, 0, 3)
	image(topCanvas, "shieldBig", 20, 14, 100, 118)
	levelText = text(topCanvas, "1", 70, 40, 52, { Align = 0.5, Ink = Hud.Inks.Blue })
	text(topCanvas, Players.LocalPlayer.DisplayName, 136, 16, 40)
	image(topCanvas, "barTrack", 136, 70, 230, 34, 0.95)
	xpFill = image(topCanvas, "barGreen", 139, 73, 224, 28, 1, 2)
	xpText = text(topCanvas, "0/0", 251, 74, 22, { Align = 0.5 })

	local function currency(x: number, pillW: number, icon: string, iw: number, ih: number, iconX: number): Hud.Text
		image(topCanvas, "pill", x, 30, pillW, 64)
		image(topCanvas, icon, iconX, 20 + (84 - ih) / 2, iw, ih, nil, 3)
		local t = text(topCanvas, "0", x + pillW - 26, 42, 40, { Align = 1 })
		local plus = pressable(topCanvas, "Plus", x + pillW - 20, 34, 56, 58, function()
			cb.onShop()
		end)
		image(plus, "plus", 0, 0, 56, 58)
		return t
	end
	goldText = currency(578, 200, "coin", 80, 80, 540)
	gemText = currency(842, 170, "gem", 76, 84, 806)
	setGold = counter(goldText, thousands)
	setGems = counter(gemText, thousands)
end

local function buildChestSlot(parent: Frame, index: number, x: number, y: number): SlotView
	local face = pressable(parent, "ChestSlot" .. index, x, y, 232, 268, function()
		cb.onSlot(index)
	end)
	local rays = image(face, "rays", -60, -50, 352, 368, nil, 0)
	rays.ImageColor3 = Color3.fromRGB(255, 216, 74)
	local plate = image(face, "slot", 0, 0, 232, 268, 1, 1)
	local holder = Hud.frame(face, "ChestHolder", 31, 22, 170, 150)
	holder.ZIndex = 2
	local chest = Instance.new("ImageLabel")
	chest.Name = "Chest"
	chest.BackgroundTransparency = 1
	chest.AnchorPoint = Vector2.new(0.5, 0.5)
	chest.Position = UDim2.fromScale(0.5, 0.5)
	chest.Size = UDim2.fromScale(1, 1)
	chest.ZIndex = 2
	Hud.setDesign(chest, 170, 150)
	chest.Parent = holder
	Hud.apply(chest, "chest_snack")

	local ribbon = image(face, "ribbonGreen", 16, 196, 200, 60, 0.57, 3)
	local openText = text(face, "Open!", 116, 200, 34, { Align = 0.5, Ink = INK_GREEN }, 6)
	local timer = text(face, "", 116, 166, 38, { Align = 0.5 }, 6)
	local costPill = image(face, "pill", 46, 212, 140, 44, 0.7, 3)
	local costGem = image(face, "gem", 40, 206, 48, 54, nil, 4)
	local cost = text(face, "", 140, 218, 30, { Align = 0.5 }, 6)
	local name = text(face, "", 116, 172, 22, { Align = 0.5, Color = CREAM }, 6)
	local timePill = image(face, "pill", 56, 202, 120, 46, 0.72, 3)
	local time = text(face, "", 116, 208, 32, { Align = 0.5 }, 6)
	local empty = text(face, "Leeg", 116, 116, 32, { Align = 0.5, Color = MUTED }, 6)
	return {
		Root = face.Parent :: Frame,
		Face = face,
		Rays = rays,
		Plate = plate,
		ChestHolder = holder,
		Chest = chest,
		Ribbon = ribbon,
		OpenText = openText,
		Timer = timer,
		CostPill = costPill,
		CostGem = costGem,
		Cost = cost,
		Name = name,
		TimePill = timePill,
		Time = time,
		Empty = empty,
		Kind = "?",
		State = "?",
	}
end

local function buildHome(column: Frame)
	homeLayer = Instance.new("Frame")
	homeLayer.Name = "Home"
	homeLayer.BackgroundTransparency = 1
	homeLayer.Size = UDim2.fromScale(1, 1)
	homeLayer.ZIndex = 2
	homeLayer.Parent = column

	-- Donkere banden boven en onder, zodat het midden (de 3D-arena) het podium is.
	local function band(name: string, y: number, h: number, from: number, to: number)
		local f = Instance.new("Frame")
		f.Name = name
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(20, 18, 56)
		f.Position = UDim2.fromScale(0, y)
		f.Size = UDim2.fromScale(1, h)
		f.ZIndex = 0
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new(from, to)
		g.Parent = f
		f.Parent = homeLayer
	end
	band("TopShade", 0, 0.2, 0.07, 1)
	band("BottomShade", 0.61, 0.39, 1, 0.2)

	-- Bovenin: trofeeën en arena-lint.
	homeTop = canvas(homeLayer, "HomeTop", HOME_TOP_H, 0, 1)
	local trophies = pressable(homeTop, "Trophies", 12, 136, 248, 88, cb.onArena)
	image(trophies, "pill", 8, 14, 236, 66)
	image(trophies, "trophy", 0, 2, 80, 84, nil, 2)
	trophyText = text(trophies, "0", 88, 28, 40, { Color = GOLD_TEXT })
	setTrophies = counter(trophyText, tostring)

	local ribbon = pressable(homeTop, "Arena", 200, 250, 680, 120, cb.onArena)
	image(ribbon, "ribbonRare", 0, 0, 680, 120, 1.13)
	arenaNumber =
		text(ribbon, "Arena 1", 340, 12, 26, { Align = 0.5, Color = Color3.fromRGB(255, 240, 208), Ink = INK_ORANGE })
	arenaName = text(ribbon, "", 340, 44, 52, { Align = 0.5 })

	-- Onderin (mockup-y min 960).
	local bottom = canvas(homeLayer, "HomeBottom", HOME_BOTTOM_H, 1, 1)
	local road = pressable(bottom, "TrophyRoad", 112, 0, 816, 100, cb.onArena)
	image(road, "barTrack", 48, 20, 760, 48, 1.33)
	roadFill = image(road, "barGold", 52, 24, 752, 40, 1.4, 2)
	image(road, "trophy", 8, 2, 80, 84, nil, 3)
	roadText = text(road, "", 428, 30, 30, { Align = 0.5 })
	roadNext = text(road, "", 428, 76, 24, { Align = 0.5, Color = CREAM })

	battleFace = pressable(bottom, "BattleButton", 270, 160, 540, 190, cb.onBattle)
	image(battleFace, "buttonBigGold", 0, 0, 540, 190, 1.55)
	text(battleFace, "Gevecht!", 270, 46, 80, { Align = 0.5, Ink = INK_GOLD })

	local function sideBox(x: number, kind: string, title: string, onClick: () -> ())
		local face = pressable(bottom, kind .. "Box", x, 166, 232, 176, onClick)
		image(face, "slot", 0, 0, 232, 176, 1)
		local chest = image(face, "chest_" .. kind, 50, -4, 132, 118, nil, 2)
		text(face, title, 116, 100, 26, { Align = 0.5, Color = CREAM })
		return face, chest
	end
	local freeFace, freeChest = sideBox(22, "free", "Gratis box", cb.onFree)
	local freeSub = text(freeFace, "", 116, 132, 30, { Align = 0.5 })
	local freeBadge = image(freeFace, "badge", 196, -14, 52, 52, nil, 7)
	local freeBadgeText = text(freeFace, "1", 222, -8, 30, { Align = 0.5 }, 8)
	free = {
		Face = freeFace,
		Chest = freeChest,
		Sub = freeSub,
		Badge = freeBadge,
		BadgeText = freeBadgeText,
		Ready = false,
	}

	local crownFace, crownChest = sideBox(826, "crown", "Kroonbox", cb.onCrown)
	local barFrame = Hud.frame(crownFace, "Bar", 30, 138, 172, 26)
	barFrame.ZIndex = 3
	image(barFrame, "barTrack", 0, 0, 172, 26, 0.72)
	local crownFill = image(barFrame, "barPink", 3, 3, 166, 20, 0.7, 2)
	local crownBarText = text(crownFace, "", 116, 136, 22, { Align = 0.5 }, 6)
	local crownSub = text(crownFace, "", 116, 132, 30, { Align = 0.5 })
	local crownBadge = image(crownFace, "badge", 196, -14, 52, 52, nil, 7)
	crown = {
		Face = crownFace,
		Chest = crownChest,
		Sub = crownSub,
		Bar = barFrame,
		Fill = crownFill,
		BarText = crownBarText,
		Badge = crownBadge,
		Ready = false,
	}

	image(bottom, "well", 20, 396, 1040, 300, 1)
	for i, sx in { 34, 294, 554, 814 } do
		if i <= Progression.ChestSlots then
			slots[i] = buildChestSlot(bottom, i, sx, 412)
		end
	end
end

local function navX(index: number): number
	return 180 + (index - 1) * 360
end

local function buildNav(column: Frame)
	navCanvas = canvas(column, "HomeNav", NAV_H, 1, 3)
	image(navCanvas, "navBar", 0, 24, 1080, 220, 1)
	navActive = image(navCanvas, "navActive", navX(2) - 190, 0, 380, 244, 1.2, 2)
	for i = 1, #TABS do
		local icon = image(navCanvas, NAV_ICONS[i], navX(i) - 75, 60, 150, 150, nil, 3)
		navIcons[i] = icon
		local hit = Instance.new("TextButton")
		hit.Name = "Tab" .. i
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.ZIndex = 10
		Hud.place(hit, navCanvas, (i - 1) * 360, 0, 360, NAV_H)
		hit.Activated:Connect(function()
			cb.onTab(i)
		end)
	end
	navLabel = text(navCanvas, "Gevecht", navX(2), 162, 36, { Align = 0.5 }, 6)
	deckBadge = image(navCanvas, "badge", navX(1) + 42, 48, 50, 50, nil, 7)
	deckBadgeText = text(navCanvas, "", navX(1) + 67, 54, 30, { Align = 0.5 }, 8)
end

function HomeScreen.build(column: Frame, callbacks: Callbacks)
	cb = callbacks
	buildHome(column)
	buildTop(column)
	buildNav(column)
	HomeScreen.selectTab(2, true)
end

---------------------------------------------------------------------------
-- Tabbladen en schaal
---------------------------------------------------------------------------

function HomeScreen.selectTab(index: number, instant: boolean?)
	currentTab = index
	local goal = UDim2.fromScale(-(index - 2), 0)
	if instant then
		homeLayer.Position = goal
	else
		tween(homeLayer, 0.28, { Position = goal }, Enum.EasingStyle.Quint)
	end
	local function placeIcon(i: number, active: boolean)
		local icon = navIcons[i]
		local size = if active then 150 else 130
		local y = if active then 14 else 66
		local pw, ph = W, NAV_H
		local goalPos = UDim2.fromScale((navX(i) - size / 2) / pw, y / ph)
		local goalSize = UDim2.fromScale(size / pw, size / ph)
		icon.ImageColor3 = if active then Color3.new(1, 1, 1) else Color3.fromRGB(190, 190, 205)
		if instant then
			icon.Position, icon.Size = goalPos, goalSize
		else
			tween(icon, 0.25, { Position = goalPos, Size = goalSize }, Enum.EasingStyle.Back)
		end
	end
	for i = 1, #TABS do
		placeIcon(i, i == index)
	end
	local activePos = UDim2.fromScale((navX(index) - 190) / W, 0)
	if instant then
		navActive.Position = activePos
	else
		tween(navActive, 0.25, { Position = activePos }, Enum.EasingStyle.Back)
	end
	-- Hud.text plaatst zichzelf bij het maken; opnieuw maken is simpeler dan verschuiven.
	navLabel.Frame:Destroy()
	navLabel = text(navCanvas, TABS[index], navX(index), 162, 36, { Align = 0.5 }, 6)
end

-- `inset` = schermpixels die de Roblox-knoppen bovenin innemen (telefoon), anders 0.
function HomeScreen.setInset(inset: number)
	topCanvas.Position = UDim2.new(0, 0, 0, inset)
	homeTop.Position = UDim2.new(0, 0, 0, inset)
end

---------------------------------------------------------------------------
-- Gegevens tonen
---------------------------------------------------------------------------

local function slotState(slot: Progression.ChestSlot?, now: number): string
	if not slot or slot.Kind == "" then
		return "empty"
	elseif slot.UnlockAt > 0 and now >= slot.UnlockAt then
		return "ready"
	elseif slot.UnlockAt > 0 then
		return "opening"
	end
	return "locked"
end

local function showSlot(view: SlotView, slot: Progression.ChestSlot?, now: number)
	local state = slotState(slot, now)
	local kind = if slot then slot.Kind else ""
	if kind ~= view.Kind then
		local wasEmpty = view.Kind == "" or view.Kind == "?"
		view.Kind = kind
		if kind ~= "" then
			Hud.apply(view.Chest, CHEST_ART[kind] or "chest_snack")
			if not wasEmpty then
				pop(view.Chest)
			end
		end
	end
	if state ~= view.State then
		view.State = state
		view.Chest.Visible = state ~= "empty"
		view.Rays.Visible = state == "ready"
		view.Ribbon.Visible = state == "ready"
		view.OpenText:setVisible(state == "ready")
		view.Timer:setVisible(state == "opening")
		view.CostPill.Visible = state == "opening"
		view.CostGem.Visible = state == "opening"
		view.Cost:setVisible(state == "opening")
		view.Name:setVisible(state == "locked")
		view.TimePill.Visible = state == "locked"
		view.Time:setVisible(state == "locked")
		view.Empty:setVisible(state == "empty")
		local plate = if state == "ready"
			then "slotGold"
			elseif state == "opening" then "slotOrange"
			elseif state == "locked" then CHEST_SLOT[kind] or "slotBlue"
			else "slot"
		Hud.apply(view.Plate, plate, 1)
		view.Chest.Rotation = 0
	end
	if not slot then
		return
	end
	local info = Progression.Chests[slot.Kind] or Progression.Chests.Snack
	if state == "opening" then
		local left = slot.UnlockAt - now
		view.Timer:set(ProfileClient.formatLeft(left))
		view.Cost:set(tostring(Progression.gemsToOpen(left)))
	elseif state == "locked" then
		view.Name:set(info.Name)
		view.Time:set(ProfileClient.formatDuration(Progression.scaled(info.UnlockTime)))
	end
end

-- Elke kwartseconde: aftellen van kisten en boxen.
function HomeScreen.updateTimers(data: Progression.ProfileData)
	local now = ProfileClient.now()
	for i, view in slots do
		showSlot(view, data.Chests[i], now)
	end

	free.Ready = data.FreeChests > 0
	free.Badge.Visible = free.Ready
	free.BadgeText:setVisible(free.Ready)
	if free.Ready then
		free.Sub:set("Open!")
		free.Sub:setColor(Color3.fromRGB(170, 255, 140), INK_GREEN)
		free.BadgeText:set(tostring(data.FreeChests))
	else
		free.Sub:set(ProfileClient.formatLeft(data.FreeChestAt - now))
		free.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	end

	local need = Progression.CrownsForChest
	crown.Ready = data.CrownChestAt == 0 and data.CrownCount >= need
	crown.Badge.Visible = crown.Ready
	local waiting = data.CrownChestAt > 0
	crown.Bar.Visible = not waiting and not crown.Ready
	crown.BarText:setVisible(not waiting and not crown.Ready)
	crown.Sub:setVisible(waiting or crown.Ready)
	if waiting then
		crown.Sub:set(ProfileClient.formatLeft(data.CrownChestAt - now))
		crown.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	elseif crown.Ready then
		crown.Sub:set("Open!")
		crown.Sub:setColor(Color3.fromRGB(170, 255, 140), INK_GREEN)
	else
		setFill(crown.Fill, 3, 3, 166, 20, data.CrownCount / need)
		crown.BarText:set(`{data.CrownCount}/{need}`)
	end
end

function HomeScreen.refresh(data: Progression.ProfileData, badgeCount: number)
	levelText:set(tostring(data.KingLevel))
	local xpNeeded = Progression.KingXp[data.KingLevel]
	if xpNeeded then
		setFill(xpFill, 139, 73, 224, 28, data.Xp / xpNeeded)
		xpText:set(`{data.Xp}/{xpNeeded}`)
	else
		setFill(xpFill, 139, 73, 224, 28, 1)
		xpText:set("Max")
	end
	setGold(data.Gold)
	setGems(data.Gems)
	setTrophies(data.Trophies)

	local arena = Progression.arenaFor(data.Trophies)
	arenaNumber:set(`Arena {arena.Index}`)
	arenaName:set(arena.Name)
	local nextArena = Progression.Arenas[arena.Index + 1]
	if nextArena then
		local span = nextArena.Trophies - arena.Trophies
		setFill(roadFill, 52, 24, 752, 40, (data.Trophies - arena.Trophies) / span)
		roadText:set(`{data.Trophies} / {nextArena.Trophies}`)
		roadNext:set(`Volgende arena: {nextArena.Name}`)
	else
		setFill(roadFill, 52, 24, 752, 40, 1)
		roadText:set(tostring(data.Trophies))
		roadNext:set("Hoogste arena!")
	end

	deckBadge.Visible = badgeCount > 0
	deckBadgeText:setVisible(badgeCount > 0)
	deckBadgeText:set(tostring(badgeCount))
	HomeScreen.updateTimers(data)
end

-- Nieuwe kist in vak `index`: laten ploffen.
function HomeScreen.popSlot(index: number)
	local view = slots[index]
	if view then
		pop(view.Chest, 0.2)
	end
end

---------------------------------------------------------------------------
-- Kleine animaties (elk frame)
---------------------------------------------------------------------------

-- Wiebel: elke 2 s een kort schudden dat uitdooft.
local function wobble(t: number, phase: number): number
	local local_t = (t + phase) % 2
	if local_t > 0.5 then
		return 0
	end
	return math.sin(local_t * 40) * 7 * (1 - local_t / 0.5)
end

function HomeScreen.step(_dt: number)
	local t = os.clock()
	if currentTab ~= 2 then
		return
	end
	if not battleFace:GetAttribute("Pressed") then
		local s = 1 + math.sin(t * 3) * 0.02
		battleFace.Size = UDim2.fromScale(s, s)
	end
	for i, view in slots do
		if view.State == "ready" then
			view.Rays.Rotation = (t * 25) % 360
			view.Chest.Rotation = wobble(t, i * 0.37)
		end
	end
	free.Chest.Rotation = if free.Ready then wobble(t, 0.9) else 0
	crown.Chest.Rotation = if crown.Ready then wobble(t, 1.3) else 0
	for _, badge in { free.Badge, crown.Badge, deckBadge } do
		if badge.Visible then
			badge.Rotation = math.sin(t * 4) * 4
		end
	end
end

return HomeScreen
