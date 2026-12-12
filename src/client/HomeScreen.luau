--!strict
-- Homescherm v4 (lobby-mockup v3, "Clash Royale-diepte"), zie /mnt/project-files/ui-v4/ en de canvas
-- https://claude.ai/artifact/JQt1UdiHAQxpPkFr2v936Z. Alle maten zijn mockup-pixels (scherm 1080 breed),
-- net als de gevechts-HUD (Hud.luau). Knoppen, panelen, balken en de kistenbak worden in code getekend
-- (Chunky.luau: inktrand, lichte binnenrand, harde glanslijn, onderrand), dus zonder nieuwe uploads.
-- Kisten, munt, gem, trofee, schild en tab-iconen zijn de bestaande 3D-renders uit de atlassen.
--
-- Lagen in de kolom:
--  * TopBar (altijd): level-schild met XP, naam, goud, gems en het tandwiel.
--  * Home (schuift mee met de tabbladen): achtergrond, Gratis box + Kroonbox-platen, zijknoppen,
--    3D-arena met arena-bord en held, trofeeënweg, Gevecht! + Met vriend, kistenbak met 4 vakken.
--  * Nav (altijd): onderbalk met 3 tabbladen, het actieve tabblad is roze en opgetild.
-- LobbyUI regelt de rest (kaartenpagina, ranglijst, pop-ups) en geeft de klikken door.
--
-- "Eén ding tegelijk": alleen het belangrijkste dat klaarligt wiebelt en krijgt stralen (zie focusKey).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Season = require(ReplicatedStorage.Shared.Season)
local Audio = require(script.Parent.Audio)
local CharacterModels = require(script.Parent.CharacterModels)
local Chunky = require(script.Parent.Chunky)
local Hud = require(script.Parent.Hud)
local LobbyAtlas = require(script.Parent.LobbyAtlas)
local ProfileClient = require(script.Parent.ProfileClient)
local Theme = require(script.Parent.Theme)
local Petals = require(script.Parent.Petals)

local HomeScreen = {}

local W = 1080
local TOP_H = 116
local HOME_TOP_H = 250 -- mockup y 0..250: bovenbalk + Gratis box / Kroonbox
local HERO_Y = 250 -- arena + arena-bord begint hier
local HERO_W, HERO_H = 780, 880
local BOTTOM_Y = 1080 -- vanaf hier vast aan de onderkant (trofeeënweg, Gevecht!, kistenbak)
local HOME_BOTTOM_H = 1920 - BOTTOM_Y
local NAV_Y = 1672
local NAV_H = 1920 - NAV_Y
local SIDE_H = 960
HomeScreen.NavHeight = 216 -- zichtbare hoogte van de onderbalk (zonder het opgetilde tabblad)
HomeScreen.TopHeight = TOP_H

local P = Chunky.Palettes
local LABEL = Color3.fromRGB(255, 246, 216)
local INK_GOLD = Chunky.InkGold
local INK_GREEN = Chunky.InkGreen
local INK_ORANGE = Theme.InkVermilion -- inkt op het vermiljoen arena-bord
local OPEN_GREEN = Color3.fromRGB(182, 255, 138)
local DIM = Color3.fromRGB(200, 196, 225)
local TAB_LABEL = Color3.fromRGB(201, 192, 240)

local TABS = { "Kaarten", "Gevecht", "Ranglijst" }
local NAV_ICONS = { "nav_cards", "nav_battle", "nav_rank" }

-- Kist uit het profiel -> 3D-plaatje in de atlas.
local CHEST_ART: { [string]: string } = {
	Snack = "chest_snack",
	Golden = "chest_golden",
	Giant = "chest_fridge",
	Magic = "chest_pizza",
	Crown = "chest_crown",
	Free = "chest_free",
}
HomeScreen.ChestArt = CHEST_ART

export type Callbacks = {
	onTab: (index: number) -> (),
	onBattle: () -> (),
	onFriend: () -> (), -- knop "Met vriend": vriendengevecht met een code
	onArena: () -> (),
	onFree: () -> (),
	onCrown: () -> (),
	onSlot: (index: number) -> (),
	onShop: () -> (),
	onPass: () -> (),
	onDaily: () -> (),
	onGift: () -> (),
	onChallenges: () -> (),
	onSettings: () -> (),
	onProfile: () -> (),
}

type SlotView = {
	Face: Frame,
	Rays: ImageLabel,
	Panel: Chunky.Panel,
	Well: Frame,
	Engraved: Frame,
	ChestBox: Frame,
	Chest: ImageLabel,
	Ribbon: Frame,
	OpenText: Hud.Text,
	Timer: Hud.Text,
	Pill: Frame,
	CostGem: ImageLabel,
	Cost: Hud.Text,
	Name: Hud.Text,
	Time: Hud.Text,
	Kind: string,
	State: string,
}

local cb: Callbacks
local topCanvas: Frame
local homeLayer: Frame
local homeTop: Frame
local hero: Frame
local heroArena: ImageLabel
local navCanvas: Frame
local sideCanvas: Frame
local bottomCanvas: Frame
local currentTab = 2

local levelText: Hud.Text
local xpFill: Frame
local xpText: Hud.Text
local goldText: Hud.Text
local gemText: Hud.Text
local arenaNumber: Hud.Text
local arenaName: Hud.Text
local roadFill: Frame
local roadText: Hud.Text
local roadBadge: ImageLabel
local roadBadgeText: Hud.Text
local roadTrophy: ImageLabel
local battleFace: Frame
local battleShine: UIGradient
local slots: { SlotView } = {}
local free: { Chest: ImageLabel, Sub: Hud.Text, Badge: ImageLabel, BadgeText: Hud.Text, Ready: boolean }
local crown: {
	Chest: ImageLabel,
	Sub: Hud.Text,
	Bar: Frame,
	Fill: Frame,
	BarText: Hud.Text,
	Badge: ImageLabel,
	Ready: boolean,
}
local navActive: Frame
local navRays: ImageLabel
local navIcons: { ImageLabel } = {}
local navLabels: { Hud.Text } = {}
local deckBadge: ImageLabel
local deckBadgeText: Hud.Text
local bgRays: ImageLabel

-- Held naast de arena (je favoriete kaart als 3D-poppetje).
local heroViewport: ViewportFrame
local heroModel: Model? = nil
local heroCard = ""
local heroBase: CFrame = CFrame.new()

-- Seizoensbanner boven de Aura Pass-knop.
local seasonName: Hud.Text
local seasonLeft: Hud.Text
local seasonPlate: Chunky.Panel
local seasonShown = -1

type SideButton = {
	Face: Frame,
	Icon: ImageLabel,
	Rays: ImageLabel,
	Sub: Hud.Text,
	Tag: Frame,
	Badge: ImageLabel,
	BadgeText: Hud.Text,
	Ready: boolean,
}
local dailyButton: SideButton
local giftButton: SideButton
local challengeButton: SideButton
local shopButton: SideButton
local passButton: SideButton

---------------------------------------------------------------------------
-- Hulpjes
---------------------------------------------------------------------------

local function tween(
	object: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
): Tween
	local t = TweenService:Create(
		object,
		TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- Vlak dat altijd de verhouding W:h houdt en aan de boven- of onderkant van de kolom vastzit.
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

local function fit(parent: Instance, piece: string, x: number, y: number, w: number, h: number, z: number?): ImageLabel
	local img = Hud.imageFit(parent, piece, x, y, w, h)
	img.ZIndex = z or 2
	return img
end

-- Ander 3D-plaatje op een "fit"-plaatje zetten (verhouding mee aanpassen).
local function setFitPiece(img: ImageLabel, piece: string)
	Hud.apply(img, piece)
	local aspect = img:FindFirstChildOfClass("UIAspectRatioConstraint")
	local p = LobbyAtlas.Pieces[piece]
	if aspect and p then
		aspect.AspectRatio = p.Rect[3] / p.Rect[4]
	end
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

-- Het vlak om een pressable heen (pressable geeft de Face terug).
local function rootOf(inner: Frame): Frame
	return inner.Parent :: Frame
end

-- Knop die indeukt bij aanraken (0,93) en terugveert (Back Out). Het klikgeluid komt van
-- BattleAudio.hookButtons (elke GuiButton).
-- Inhoud hoort in de teruggegeven Face.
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
			tween(face, 0.22, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
		end
	end
	button.MouseButton1Down:Connect(function()
		face:SetAttribute("Pressed", true)
		tween(face, 0.06, { Size = UDim2.fromScale(0.93, 0.93) })
	end)
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.Activated:Connect(function()
		release()
		onClick()
	end)
	return face
end

-- Kort "plop": klein -> 1,15 -> 1 (Back Out).
local function pop(object: GuiObject, from: number?)
	local goal = object.Size
	local k = from or 0.3
	object.Size = UDim2.new(goal.X.Scale * k, 0, goal.Y.Scale * k, 0)
	tween(object, 0.35, { Size = goal }, Enum.EasingStyle.Back)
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

-- Teller die optelt naar een nieuw getal (Quad Out, 0,7 s); bij erbij krijgen ploft het getal even op.
local function counter(t: Hud.Text, format: (number) -> string): (number) -> ()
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
		-- Getal ploft kort op als het omhoog gaat.
		if target > value.Value then
			local frame = t.Frame
			local scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Parent = frame
			scale.Scale = 1.25
			tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

local setGold: (number) -> ()
local setGems: (number) -> ()

-- Draaiende stralen achter iets dat klaarligt.
local function rays(parent: Instance, x: number, y: number, size: number, z: number?): ImageLabel
	local r = image(parent, "rays", x - size / 2, y - size / 2, size, size, nil, z or 0)
	r.ImageColor3 = Color3.fromRGB(255, 240, 160)
	r.ImageTransparency = 0.25
	r.Visible = false
	return r
end

-- Zacht licht (de "glow"-bol uit de atlas), gekleurd.
local function glow(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	alpha: number,
	z: number?
)
	local g = image(parent, "glow", x, y, w, h, nil, z or 0)
	g.ImageColor3 = color
	g.ImageTransparency = alpha
	return g
end

-- Rood bolletje met een getal.
local function badge(parent: Instance, x: number, y: number): (ImageLabel, Hud.Text)
	local b = image(parent, "badge", x, y, 48, 48, nil, 7)
	local t = text(parent, "", x + 24, y + 7, 28, { Align = 0.5 }, 8)
	b.Visible = false
	t:setVisible(false)
	return b, t
end

---------------------------------------------------------------------------
-- Bovenbalk
---------------------------------------------------------------------------

local function buildTop(column: Frame)
	topCanvas = canvas(column, "HomeTopBar", TOP_H, 0, 3)
	local bar = Chunky.fill(topCanvas, "Bar", 0, 0, W, TOP_H, Color3.new(1, 1, 1))
	bar.ZIndex = 0
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.fromRGB(14, 9, 48), Color3.fromRGB(26, 18, 80))
	g.Parent = bar
	local hl = Chunky.fill(topCanvas, "Highlight", 0, TOP_H - 8, W, 4, Color3.fromRGB(160, 140, 255), 0.8)
	hl.ZIndex = 1
	local ink = Chunky.fill(topCanvas, "Ink", 0, TOP_H - 4, W, 6, Color3.fromRGB(7, 4, 26))
	ink.ZIndex = 1

	fit(topCanvas, "shieldBig", 12, 6, 92, 106, 3)
	levelText = text(topCanvas, "1", 58, 34, 50, { Align = 0.5, Ink = Hud.Inks.Blue }, 6)
	-- Lange namen afkappen, anders lopen ze door de munt heen.
	local displayName = Players.LocalPlayer.DisplayName
	if utf8.len(displayName) and (utf8.len(displayName) :: number) > 11 then
		displayName = string.sub(displayName, 1, (utf8.offset(displayName, 12) or 12) - 1)
	end
	text(topCanvas, displayName, 120, 14, 34, nil, 6)
	local xpWell, xpRoot = Chunky.well(topCanvas, "Xp", 118, 64, 230, 34, { Radius = 17, Border = 4 })
	xpRoot.ZIndex = 2
	xpFill = Chunky.bar(xpWell, P.Green)
	xpText = text(topCanvas, "0/0", 233, 70, 22, { Align = 0.5 }, 6)

	local function currency(x: number, pillW: number, icon: string, box: { number }): Hud.Text
		local _, wellRoot = Chunky.well(topCanvas, "Pill", x, 24, pillW, 66, { Radius = 33, Border = 4 })
		wellRoot.ZIndex = 2
		fit(topCanvas, icon, box[1], box[2], box[3], box[4], 4)
		local t = text(topCanvas, "0", x + pillW - 76, 40, 34, { Align = 1 }, 6)
		local plus = pressable(topCanvas, "Plus", x + pillW - 66, 20, 72, 74, function()
			cb.onShop()
		end)
		rootOf(plus).ZIndex = 5
		image(plus, "plus", 0, 0, 72, 74)
		return t
	end
	goldText = currency(396, 268, "coin", { 366, 12, 86, 86 })
	gemText = currency(716, 232, "gem", { 690, 16, 82, 82 })
	setGold = counter(goldText, thousands)
	setGems = counter(gemText, thousands)

	-- Tandwiel (instellingen) rechts in de bovenbalk.
	local gear = pressable(topCanvas, "Settings", 976, 14, 86, 80, function()
		cb.onSettings()
	end)
	rootOf(gear).ZIndex = 5
	Chunky.panel(gear, "Panel", 0, 0, 86, 80, P.Steel, { Radius = 22, Border = 5, Lip = 6, Rim = 3 })
	fit(gear, "gear", 14, 8, 58, 60, 3)

	-- Onzichtbare knop over het level-schild en je naam: tikken opent je profiel.
	local hit = Instance.new("TextButton")
	hit.Name = "ProfileHit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.ZIndex = 20
	Hud.place(hit, topCanvas, 0, 0, 350, TOP_H)
	hit.Activated:Connect(function()
		cb.onProfile()
	end)
end

---------------------------------------------------------------------------
-- Achtergrond
---------------------------------------------------------------------------

local function buildBackground()
	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.Size = UDim2.fromScale(1, 1)
	bg.ZIndex = 0
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 39, 126)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(54, 41, 140)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(34, 26, 98)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 11, 50)),
	})
	g.Parent = bg
	bg.Parent = homeLayer

	-- Lichtstralen van bovenaf (draaien heel langzaam).
	bgRays = Instance.new("ImageLabel")
	bgRays.Name = "SkyRays"
	bgRays.BackgroundTransparency = 1
	bgRays.AnchorPoint = Vector2.new(0.5, 0.5)
	bgRays.Position = UDim2.fromScale(0.5, 0.08)
	bgRays.Size = UDim2.fromScale(1.9, 1.9 * 1080 / 1920)
	bgRays.ImageColor3 = Color3.fromRGB(255, 225, 255)
	bgRays.ImageTransparency = 0.9
	bgRays.ZIndex = 0
	local square = Instance.new("UIAspectRatioConstraint")
	square.AspectRatio = 1
	square.Parent = bgRays
	Hud.apply(bgRays, "rays")
	bgRays.Parent = homeLayer

	-- Roze gloed achter de arena.
	local warm = Instance.new("ImageLabel")
	warm.Name = "Glow"
	warm.BackgroundTransparency = 1
	warm.AnchorPoint = Vector2.new(0.5, 0.5)
	warm.Position = UDim2.fromScale(0.5, 0.36)
	warm.Size = UDim2.fromScale(1.3, 0.55)
	warm.ImageColor3 = Theme.HomeGlow
	warm.ImageTransparency = 0.3
	warm.ZIndex = 0
	Hud.apply(warm, "glow")
	warm.Parent = homeLayer

	if Hud.hasAnime() then
		-- Zachte seigaiha-golfjes (Japans patroon) over het hele scherm, onderin iets sterker.
		local waves = Instance.new("ImageLabel")
		waves.Name = "Waves"
		waves.BackgroundTransparency = 1
		waves.Size = UDim2.fromScale(1, 1)
		waves.ImageTransparency = 0.9
		waves.ZIndex = 0
		Hud.apply(waves, "waveTile")
		waves.ScaleType = Enum.ScaleType.Tile
		waves.TileSize = UDim2.fromScale(0.085, 0.085 * 1080 / 1920)
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new(0.5, 0)
		fade.Parent = waves
		waves.Parent = homeLayer
		Petals.start(homeLayer, { Count = 16, ZIndex = 1, Size = 0.03 })
	end

	-- Donkere "vloer" onderin, zodat de knoppen en de kistenbak eruit springen.
	local floor = Instance.new("Frame")
	floor.Name = "Floor"
	floor.BorderSizePixel = 0
	floor.BackgroundColor3 = Color3.fromRGB(8, 5, 30)
	floor.AnchorPoint = Vector2.new(0, 1)
	floor.Position = UDim2.fromScale(0, 1)
	floor.Size = UDim2.fromScale(1, 0.42)
	floor.ZIndex = 0
	local ff = Instance.new("UIGradient")
	ff.Rotation = 90
	ff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.4, 0.5),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	ff.Parent = floor
	floor.Parent = homeLayer

	-- Donkere randen (vignet) links en rechts.
	for _, side in { 0, 1 } do
		local v = Instance.new("Frame")
		v.Name = "Vignette"
		v.BorderSizePixel = 0
		v.BackgroundColor3 = Color3.fromRGB(6, 3, 24)
		v.AnchorPoint = Vector2.new(side, 0)
		v.Position = UDim2.fromScale(side, 0)
		v.Size = UDim2.fromScale(0.14, 1)
		v.ZIndex = 0
		local vg = Instance.new("UIGradient")
		vg.Transparency = if side == 0 then NumberSequence.new(0.45, 1) else NumberSequence.new(1, 0.45)
		vg.Parent = v
		v.Parent = homeLayer
	end
end

---------------------------------------------------------------------------
-- Gratis box en Kroonbox (brede platen onder de bovenbalk)
---------------------------------------------------------------------------

local function buildPlates()
	local freeFace = pressable(homeTop, "FreeBox", 16, 134, 512, 96, cb.onFree)
	Chunky.panel(freeFace, "Panel", 0, 0, 512, 96, P.Plate, { Radius = 24, Border = 6, Lip = 8 })
	text(freeFace, "Gratis box", 30, 14, 30, nil, 6)
	local freeSub = text(freeFace, "", 30, 52, 28, nil, 6)
	local freeChest = fit(freeFace, "chest_free", 376, -28, 124, 120, 4)
	local freeBadge, freeBadgeText = badge(freeFace, 456, -22)
	free = { Chest = freeChest, Sub = freeSub, Badge = freeBadge, BadgeText = freeBadgeText, Ready = false }

	local crownFace = pressable(homeTop, "CrownBox", 552, 134, 512, 96, cb.onCrown)
	Chunky.panel(crownFace, "Panel", 0, 0, 512, 96, P.Royal, { Radius = 24, Border = 6, Lip = 8 })
	text(crownFace, "Kroonbox", 30, 14, 30, nil, 6)
	local barWell, barRoot = Chunky.well(crownFace, "Bar", 28, 54, 262, 30, { Radius = 15, Border = 4 })
	local crownFill = Chunky.bar(barWell, P.Gold)
	local crownBarText = text(crownFace, "", 159, 58, 20, { Align = 0.5 }, 6)
	local crownSub = text(crownFace, "", 30, 52, 28, nil, 6)
	local crownChest = fit(crownFace, "chest_crown", 380, -32, 128, 124, 4)
	local crownBadge = badge(crownFace, 456, -22)
	crown = {
		Chest = crownChest,
		Sub = crownSub,
		Bar = barRoot,
		Fill = crownFill,
		BarText = crownBarText,
		Badge = crownBadge,
		Ready = false,
	}
end

---------------------------------------------------------------------------
-- Zijknoppen naast de arena
---------------------------------------------------------------------------

local function buildSideButton(
	x: number,
	y: number,
	name: string,
	palette: Chunky.Palette,
	iconPiece: string,
	iconBox: { number },
	label: string,
	onClick: () -> ()
): SideButton
	local holder = Hud.frame(sideCanvas, name, x, y, 152, 196)
	local rayImg = rays(holder, 76, 64, 250, 0)
	local face = pressable(holder, "Button", 8, 0, 136, 128, onClick)
	Chunky.panel(face, "Panel", 0, 0, 136, 128, palette, { Radius = 30, Border = 6, Lip = 8 })
	local icon = fit(face, iconPiece, iconBox[1], iconBox[2], iconBox[3], iconBox[4], 4)
	text(holder, label, 76, 108, 27, { Align = 0.5, Color = LABEL }, 6)
	local _, tagRoot = Chunky.well(holder, "Tag", 14, 146, 124, 42, { Radius = 14, Border = 3 })
	tagRoot.ZIndex = 2
	local sub = text(holder, "", 76, 155, 23, { Align = 0.5 }, 6)
	local b, bt = badge(holder, 116, -16)
	return {
		Face = face,
		Icon = icon,
		Rays = rayImg,
		Sub = sub,
		Tag = tagRoot,
		Badge = b,
		BadgeText = bt,
		Ready = false,
	}
end

local function buildSeasonBanner()
	-- Seizoensbanner boven de Aura Pass-knop: naam van het seizoen en hoeveel dagen het nog loopt.
	local face = pressable(sideCanvas, "SeasonBanner", 868, 712, 200, 64, cb.onPass)
	rootOf(face).ZIndex = 3
	seasonPlate = Chunky.panel(face, "Panel", 0, 0, 200, 64, P.Royal, { Radius = 18, Border = 5, Lip = 5, Rim = 3 })
	seasonName = text(face, "", 100, 9, 20, { Align = 0.5, Gradient = Chunky.TextGold }, 6)
	seasonLeft = text(face, "", 100, 36, 17, { Align = 0.5, Color = Theme.SakuraLight }, 6)
end

local function buildSideButtons()
	sideCanvas = canvas(homeLayer, "SideButtons", SIDE_H, 0, 2)
	dailyButton =
		buildSideButton(10, 280, "DailyButton", P.Blue, "calendar", { 14, -26, 108, 128 }, "Dagelijks", cb.onDaily)
	giftButton = buildSideButton(10, 500, "GiftButton", P.Pink, "gift", { 12, -34, 112, 134 }, "Cadeau", cb.onGift)
	challengeButton =
		buildSideButton(918, 300, "ChallengeButton", P.Blue, "medal", { 30, -30, 76, 120 }, "Missies", cb.onChallenges)
	shopButton = buildSideButton(918, 500, "ShopButton", P.Teal, "gem_pile", { 0, 8, 136, 74 }, "Winkel", cb.onShop)
	passButton =
		buildSideButton(918, 800, "PassButton", P.Gold, "crownBigOn", { 2, -6, 132, 84 }, "Aura Pass", cb.onPass)
	buildSeasonBanner()
end

---------------------------------------------------------------------------
-- Arena, arena-bord en held
---------------------------------------------------------------------------

local function buildHero()
	hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.BackgroundTransparency = 1
	hero.AnchorPoint = Vector2.new(0.5, 0.5)
	hero.ZIndex = 1
	Hud.setDesign(hero, HERO_W, HERO_H)
	hero.Parent = homeLayer

	-- Wolkjes en schaduw onder het zwevende eiland.
	glow(hero, 40, 560, 700, 220, Color3.new(0, 0, 0), 0.45, 0)
	glow(hero, -120, 520, 380, 170, Color3.fromRGB(255, 232, 248), 0.45, 0)
	glow(hero, 520, 500, 400, 180, Color3.fromRGB(255, 232, 248), 0.45, 0)

	heroArena = Instance.new("ImageLabel")
	heroArena.Name = "Arena"
	heroArena.BackgroundTransparency = 1
	heroArena.Image = Hud.HomeArena
	heroArena.ZIndex = 2
	-- Warm licht van linksboven: het plaatje net iets warmer kleuren.
	heroArena.ImageColor3 = Color3.fromRGB(255, 248, 236)
	Hud.place(heroArena, hero, 0, 0, HERO_W, HERO_W * LobbyAtlas.ArenaSize.Y / LobbyAtlas.ArenaSize.X)
	local heroHit = Instance.new("TextButton")
	heroHit.Name = "Hit"
	heroHit.Text = ""
	heroHit.BackgroundTransparency = 1
	heroHit.ZIndex = 10
	Hud.place(heroHit, hero, 60, 0, HERO_W - 120, 700)
	heroHit.Activated:Connect(function()
		cb.onArena()
	end)

	-- Arena-bord onder de arena (vermiljoen lint met zwaluwstaarten).
	local plaque = pressable(hero, "ArenaPlaque", 70, 748, 640, 128, cb.onArena)
	rootOf(plaque).ZIndex = 6
	image(plaque, "ribbonRare", 0, 0, 640, 128, 1.1, 1)
	arenaNumber = text(plaque, "Arena 1", 320, 18, 24, { Align = 0.5, Color = Theme.SakuraLight, Ink = INK_ORANGE }, 6)
	arenaName = text(plaque, "", 320, 46, 50, { Align = 0.5, Ink = INK_ORANGE, Gradient = Chunky.TextPeach }, 6)

	-- Held: je favoriete kaart als 3D-poppetje linksonder naast het arena-bord (onder de Cadeau-knop).
	heroViewport = Instance.new("ViewportFrame")
	heroViewport.Name = "HeroCharacter"
	heroViewport.BackgroundTransparency = 1
	heroViewport.ZIndex = 7
	Hud.place(heroViewport, hero, -150, 520, 260, 340)
end

local function showHeroCharacter(cardId: string)
	if cardId == "" or cardId == heroCard then
		return
	end
	heroCard = cardId
	local ok = pcall(CharacterModels.showInViewport, heroViewport, cardId)
	if not ok then
		heroModel = nil
		return
	end
	heroModel = heroViewport:FindFirstChildOfClass("Model")
	if heroModel then
		heroBase = heroModel:GetPivot()
	end
	local camera = heroViewport.CurrentCamera
	if camera then
		-- Iets meer van voren en met de voeten in beeld.
		camera.FieldOfView = 30
		camera.CFrame = CFrame.lookAt(Vector3.new(2.2, 3.2, -9.4), Vector3.new(0, 2.1, 0))
	end
	pop(heroViewport, 0.4)
end

---------------------------------------------------------------------------
-- Onderkant: trofeeënweg, Gevecht!, Met vriend, kistenbak
---------------------------------------------------------------------------

local function by(y: number): number
	return y - BOTTOM_Y
end

local function buildChestSlot(parent: Frame, index: number, x: number, y: number): SlotView
	local face = pressable(parent, "ChestSlot" .. index, x, y, 236, 226, function()
		cb.onSlot(index)
	end)
	rootOf(face).ZIndex = 3
	local rayImg = rays(face, 118, 110, 320, 0)

	-- Leeg vak: verzonken, met een ingegraveerde kist en een slotje.
	local _, wellRoot =
		Chunky.well(face, "Empty", 0, 0, 236, 226, { Radius = 24, Border = 5, Color = Color3.fromRGB(37, 30, 92) })
	local engraved = Hud.frame(face, "Engraved", 40, 30, 156, 150)
	engraved.ZIndex = 2
	-- Twee keer dezelfde kist: een lichte kopie iets lager (lichtrandje) en een donkere erboven.
	local lightCopy = fit(engraved, "chest_snack", 0, 5, 156, 128, 1)
	lightCopy.ImageColor3 = Color3.fromRGB(190, 170, 255)
	lightCopy.ImageTransparency = 0.72
	local darkCopy = fit(engraved, "chest_snack", 0, 0, 156, 128, 2)
	darkCopy.ImageColor3 = Color3.fromRGB(58, 48, 132)
	darkCopy.ImageTransparency = 0.12
	local lock = fit(engraved, "lock", 58, 122, 40, 40, 3)
	lock.ImageColor3 = Color3.fromRGB(150, 145, 175)
	lock.ImageTransparency = 0.35

	-- Vol vak: bol paneel (kleur wisselt per toestand).
	local panel = Chunky.panel(face, "Panel", 0, 0, 236, 226, P.Slot, { Radius = 24, Border = 6, Lip = 6 })
	local chestBox = Hud.frame(face, "ChestBox", 30, 52, 176, 150)
	chestBox.ZIndex = 3
	local chest = fit(chestBox, "chest_snack", 0, 0, 176, 150, 3)

	-- Groen "Open!"-lint over de onderkant.
	local ribbon = Chunky.fill(face, "OpenRibbon", 10, 156, 216, 56, Chunky.InkGreen)
	ribbon.ZIndex = 4
	local ribbonFace = Chunky.fill(ribbon, "Face", 0, 6, 216, 44, Color3.new(1, 1, 1))
	Chunky.split(ribbonFace, P.Green)
	local openText = text(face, "Open!", 118, 164, 34, { Align = 0.5, Ink = INK_GREEN, Gradient = Chunky.TextMint }, 6)

	local timer = text(face, "", 118, 16, 32, { Align = 0.5 }, 6)
	local name = text(face, "", 118, 16, 24, { Align = 0.5, Color = LABEL }, 6)
	local _, pillRoot = Chunky.well(face, "Pill", 26, 168, 184, 46, { Radius = 23, Border = 4 })
	pillRoot.ZIndex = 4
	local costGem = fit(face, "gem", 40, 166, 50, 50, 6)
	local cost = text(face, "", 132, 178, 28, { Align = 0.5 }, 7)
	local time = text(face, "", 118, 178, 28, { Align = 0.5 }, 7)
	return {
		Face = face,
		Rays = rayImg,
		Panel = panel,
		Well = wellRoot,
		Engraved = engraved,
		ChestBox = chestBox,
		Chest = chest,
		Ribbon = ribbon,
		OpenText = openText,
		Timer = timer,
		Pill = pillRoot,
		CostGem = costGem,
		Cost = cost,
		Name = name,
		Time = time,
		Kind = "?",
		State = "?",
	}
end

local function buildBottom()
	bottomCanvas = canvas(homeLayer, "HomeBottom", HOME_BOTTOM_H, 1, 1)
	local bottom = bottomCanvas

	-- Trofeeënweg: verzonken balk, trofee links, volgende beloning rechts.
	local road = pressable(bottom, "TrophyRoad", 22, by(1090), 1036, 88, cb.onArena)
	local roadWell = Chunky.well(road, "Track", 60, 16, 880, 58, { Radius = 16, Border = 5 })
	roadFill = Chunky.bar(roadWell, P.Gold)
	for _, f in { 1 / 3, 2 / 3 } do
		local tick = Chunky.fill(roadWell, "Tick", 870 * f, 0, 4, 48, Color3.new(1, 1, 1), 0.88)
		tick.ZIndex = 3
	end
	roadTrophy = fit(road, "trophy", -4, -12, 100, 100, 4)
	roadText = text(road, "", 500, 28, 32, { Align = 0.5 }, 6)
	local goal = Chunky.panel(road, "Goal", 948, 0, 88, 82, P.Royal, { Radius = 22, Border = 5, Lip = 6, Rim = 3 })
	goal.Root.ZIndex = 3
	fit(road, "chest_golden", 956, 6, 72, 68, 5)
	roadBadge, roadBadgeText = badge(road, 1000, -22)

	-- Gevecht! met warme gloed erachter, en Met vriend ernaast.
	glow(bottom, -60, by(1130), 960, 300, Color3.fromRGB(255, 205, 80), 0.5, 0)
	battleFace = pressable(bottom, "BattleButton", 26, by(1196), 790, 186, cb.onBattle)
	rootOf(battleFace).ZIndex = 2
	local battlePanel =
		Chunky.panel(battleFace, "Panel", 0, 0, 790, 186, P.Gold, { Radius = 40, Border = 7, Lip = 12, Rim = 5 })
	-- Glansstreep die over de knop glijdt: een wit vlak met een schuin verloop dat alleen in een smalle
	-- streep zichtbaar is; we schuiven het verloop (Offset) in step(). Zo blijft het binnen de ronde hoeken.
	local shine = Chunky.fill(battlePanel.Face, "Shine", 0, 0, 1, 1, Color3.new(1, 1, 1))
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 3
	Chunky.corner(shine, 28)
	battleShine = Instance.new("UIGradient")
	battleShine.Rotation = 20
	battleShine.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.44, 1),
		NumberSequenceKeypoint.new(0.46, 0.5),
		NumberSequenceKeypoint.new(0.52, 0.5),
		NumberSequenceKeypoint.new(0.54, 1),
		NumberSequenceKeypoint.new(0.56, 1),
		NumberSequenceKeypoint.new(0.57, 0.65),
		NumberSequenceKeypoint.new(0.59, 0.65),
		NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	battleShine.Offset = Vector2.new(-1, 0)
	battleShine.Parent = shine
	text(battleFace, "Gevecht!", 395, 46, 92, { Align = 0.5, Ink = INK_GOLD, Gradient = Chunky.TextGold }, 8)

	local friend = pressable(bottom, "FriendButton", 840, by(1196), 216, 186, cb.onFriend)
	rootOf(friend).ZIndex = 2
	Chunky.panel(friend, "Panel", 0, 0, 216, 186, P.Blue, { Radius = 36, Border = 6, Lip = 12 })
	text(friend, "Met", 108, 44, 36, { Align = 0.5, Ink = Hud.Inks.Blue }, 6)
	text(friend, "vriend", 108, 94, 36, { Align = 0.5, Ink = Hud.Inks.Blue }, 6)

	-- Kistenbak: verzonken, met gouden binnenrand en gouden hoekjes.
	local _, trayRoot = Chunky.well(
		bottom,
		"Tray",
		16,
		by(1408),
		1048,
		270,
		{ Radius = 32, Border = 6, Rim = Color3.fromRGB(232, 180, 58), Color = Color3.fromRGB(24, 18, 70) }
	)
	trayRoot.ZIndex = 1
	for _, c in { { 0, 0, 0 }, { 1, 0, 90 }, { 1, 1, 180 }, { 0, 1, 270 } } do
		local cx = 16 + c[1] * 1048 - 8
		local cy = by(1408) + c[2] * 270 - 8
		local holder = Hud.frame(bottom, "Corner", cx - c[1] * 28, cy - c[2] * 28, 44, 44)
		holder.ZIndex = 2
		holder.Rotation = c[3]
		-- Gouden hoekje: twee balkjes in een L, met een donkere rand erachter.
		Chunky.corner(Chunky.fill(holder, "InkA", -3, -3, 50, 22, Chunky.InkGold), 6)
		Chunky.corner(Chunky.fill(holder, "InkB", -3, -3, 22, 50, Chunky.InkGold), 6)
		for _, box in { { 44, 16 }, { 16, 44 } } do
			local piece = Chunky.fill(holder, "Gold", 0, 0, box[1], box[2], Color3.new(1, 1, 1))
			piece.ZIndex = 2
			Chunky.corner(piece, 4)
			local sheen = Instance.new("UIGradient")
			sheen.Rotation = 45
			sheen.Color = ColorSequence.new(Color3.fromRGB(255, 240, 168), Color3.fromRGB(214, 150, 34))
			sheen.Parent = piece
		end
	end
	for i = 1, Progression.ChestSlots do
		if i <= 4 then
			slots[i] = buildChestSlot(bottom, i, 40 + (i - 1) * 252, by(1430))
		end
	end
end

---------------------------------------------------------------------------
-- Onderbalk
---------------------------------------------------------------------------

local function navX(index: number): number
	return 180 + (index - 1) * 360
end

local function buildNav(column: Frame)
	navCanvas = canvas(column, "HomeNav", NAV_H, 1, 3)
	local barTop = 1704 - NAV_Y
	local bar = Chunky.fill(navCanvas, "Bar", 0, barTop, W, NAV_H - barTop, Color3.new(1, 1, 1))
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.fromRGB(44, 36, 120), Color3.fromRGB(20, 14, 68))
	g.Parent = bar
	Chunky.fill(navCanvas, "Ink", 0, barTop - 6, W, 6, Color3.fromRGB(5, 3, 18)).ZIndex = 1
	Chunky.fill(navCanvas, "Highlight", 0, barTop, W, 5, Color3.fromRGB(170, 150, 255), 0.82).ZIndex = 1
	for _, x in { 358, 718 } do
		Chunky.fill(navCanvas, "Separator", x, barTop + 10, 4, NAV_H - barTop - 10, Color3.fromRGB(0, 0, 0), 0.6).ZIndex =
			1
		Chunky.fill(navCanvas, "SeparatorLight", x + 4, barTop + 10, 3, NAV_H - barTop - 10, Color3.new(1, 1, 1), 0.93).ZIndex =
			1
	end

	-- Actief tabblad: roze bol paneel dat boven de balk uitsteekt, met stralen achter het icoon.
	navActive = Hud.frame(navCanvas, "Active", navX(2) - 180 + 8, 0, 344, NAV_H + 40)
	navActive.ZIndex = 2
	Chunky.panel(
		navActive,
		"Panel",
		0,
		0,
		344,
		NAV_H + 40,
		P.Pink,
		{ Radius = 40, Border = 6, Lip = 0, Shadow = false }
	)
	navRays = image(navActive, "rays", 22, -70, 300, 300, nil, 3)
	navRays.ImageTransparency = 0.6
	navRays.ImageColor3 = Color3.fromRGB(255, 240, 250)

	for i = 1, #TABS do
		navIcons[i] = fit(navCanvas, NAV_ICONS[i], navX(i) - 75, 70, 150, 124, 4)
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
	deckBadge, deckBadgeText = badge(navCanvas, navX(1) + 40, 62)
end

local function drawNavLabels(index: number)
	for _, label in navLabels do
		label.Frame:Destroy()
	end
	table.clear(navLabels)
	for i = 1, #TABS do
		if i == index then
			navLabels[i] =
				text(navCanvas, TABS[i], navX(i), 176, 36, { Align = 0.5, Ink = Color3.fromRGB(74, 13, 46) }, 6)
		else
			navLabels[i] = text(navCanvas, TABS[i], navX(i), 190, 24, { Align = 0.5, Color = TAB_LABEL }, 6)
		end
	end
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

local function buildHome(column: Frame)
	homeLayer = Instance.new("Frame")
	homeLayer.Name = "Home"
	homeLayer.BackgroundTransparency = 1
	homeLayer.Size = UDim2.fromScale(1, 1)
	homeLayer.ZIndex = 2
	homeLayer.Parent = column
	buildBackground()
	homeTop = canvas(homeLayer, "HomeTop", HOME_TOP_H, 0, 2)
	buildPlates()
	buildHero()
	buildBottom()
	buildSideButtons()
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

-- Bij terugkomen op het Gevecht-tabblad: knoppen ploffen kort binnen (overgang).
local function intro()
	for i, side in { dailyButton, giftButton, challengeButton, shopButton, passButton } do
		task.delay(0.03 * i, function()
			pop(side.Face, 0.6)
		end)
	end
end

function HomeScreen.selectTab(index: number, instant: boolean?)
	local wasOther = currentTab ~= 2
	currentTab = index
	local goal = UDim2.fromScale(-(index - 2), 0)
	if instant then
		homeLayer.Position = goal
	else
		tween(homeLayer, 0.3, { Position = goal }, Enum.EasingStyle.Quint)
	end
	for i = 1, #TABS do
		local icon = navIcons[i]
		local active = i == index
		-- Actief: groter en hoger, anders kleiner met een label eronder.
		local w = if active then 176 else 132
		local h = if active then 150 else 110
		local y = if active then 8 else 70
		local goalPos = UDim2.fromScale(navX(i) / W, (y + h / 2) / NAV_H)
		local goalSize = UDim2.fromScale(w / W, h / NAV_H)
		icon.ImageColor3 = if active then Color3.new(1, 1, 1) else DIM
		if instant then
			icon.Position, icon.Size = goalPos, goalSize
		else
			tween(icon, 0.28, { Position = goalPos, Size = goalSize }, Enum.EasingStyle.Back)
		end
	end
	local activePos = UDim2.fromScale((navX(index) - 180 + 8) / W, 0)
	if instant then
		navActive.Position = activePos
	else
		tween(navActive, 0.28, { Position = activePos }, Enum.EasingStyle.Back)
	end
	drawNavLabels(index)
	if index == 2 and wasOther and not instant then
		intro()
	end
end

-- Kolommaat in schermpixels en de ruimte die de Roblox-knoppen bovenin innemen (telefoon), anders 0.
-- De arena komt midden tussen de kistplaten en de trofeeënweg, en krimpt als daar te weinig plek is.
function HomeScreen.fit(width: number, height: number, inset: number)
	topCanvas.Position = UDim2.new(0, 0, 0, inset)
	homeTop.Position = UDim2.new(0, 0, 0, inset)
	sideCanvas.Position = UDim2.new(0, 0, 0, inset)
	local s = width / W
	local top = inset + HERO_Y * s
	local bottom = height - (1920 - BOTTOM_Y) * s
	local room = math.max(0, bottom - top)
	local h = math.min(HERO_H * s, room)
	local k = h / math.max(1e-3, HERO_H * s)
	hero.Position = UDim2.new(0.5, 0, 0, (top + bottom) / 2)
	hero.Size = UDim2.new(0, HERO_W * s * k, 0, h)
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
		local wasSet = view.Kind ~= "?"
		view.Kind = kind
		if kind ~= "" then
			setFitPiece(view.Chest, CHEST_ART[kind] or "chest_snack")
			if wasSet then
				pop(view.Chest)
			end
		end
	end
	if state ~= view.State then
		view.State = state
		local ready = state == "ready"
		local empty = state == "empty"
		view.Well.Visible = empty
		view.Engraved.Visible = empty
		view.Panel.Root.Visible = not empty
		view.Chest.Visible = not empty
		view.Rays.Visible = false
		view.Ribbon.Visible = ready
		view.OpenText:setVisible(ready)
		view.Timer:setVisible(state == "opening")
		view.CostGem.Visible = state == "opening"
		view.Cost:setVisible(state == "opening")
		view.Name:setVisible(state == "locked" or ready)
		view.Time:setVisible(state == "locked")
		view.Pill.Visible = state == "opening" or state == "locked"
		if ready then
			Chunky.recolor(view.Panel, P.Gold)
		elseif state == "opening" then
			Chunky.recolor(view.Panel, P.Slot)
		elseif state == "locked" then
			Chunky.recolor(view.Panel, P.Steel)
		end
		-- Een klare kist staat groter en hoger in het vak.
		if ready then
			Hud.place(view.ChestBox, view.Face, 26, 34, 184, 146)
		else
			Hud.place(view.ChestBox, view.Face, 40, 52, 156, 124)
		end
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
		view.Name:setColor(LABEL, Hud.Inks.Default)
		view.Time:set(ProfileClient.formatDuration(Progression.scaled(info.UnlockTime)))
	elseif state == "ready" then
		view.Name:set(info.Name)
		view.Name:setColor(LABEL, INK_GOLD)
	end
end

local function showSeason(now: number)
	local number = Season.number(now)
	local left = math.max(0, Season.endsAt(number) - now)
	if number ~= seasonShown then
		seasonShown = number
		local theme = Season.theme(number)
		seasonName:set(theme.Name)
		local color = (theme :: any).Color
		if typeof(color) == "Color3" then
			-- Paneel in de kleur van het seizoen (donker gehouden zodat de gouden tekst leesbaar blijft).
			local dark = color:Lerp(Color3.fromRGB(30, 20, 70), 0.62)
			Chunky.recolor(seasonPlate, {
				Top = dark:Lerp(Color3.new(1, 1, 1), 0.18),
				Mid = dark:Lerp(Color3.new(1, 1, 1), 0.06),
				Low = dark,
				Bottom = dark:Lerp(Color3.new(0, 0, 0), 0.25),
				Ink = Chunky.Ink,
				Rim = Color3.fromRGB(232, 180, 58),
				RimAlpha = 0,
			})
		end
	end
	local days = math.floor(left / 86400)
	if days >= 1 then
		seasonLeft:set(`nog {days} dagen`)
	else
		seasonLeft:set(`nog {ProfileClient.formatLeft(left)}`)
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
		free.Sub:setColor(OPEN_GREEN, INK_GREEN)
		free.BadgeText:set(tostring(data.FreeChests))
	else
		free.Sub:set(ProfileClient.formatLeft(data.FreeChestAt - now))
		free.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	end

	HomeScreen.updateRewards()
	showSeason(now)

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
		crown.Sub:setColor(OPEN_GREEN, INK_GREEN)
	else
		Chunky.setBar(crown.Fill, data.CrownCount / need)
		crown.BarText:set(`{data.CrownCount}/{need}`)
	end
end

local function setSide(button: SideButton, ready: boolean, sub: string, badgeValue: string)
	button.Ready = ready
	button.Badge.Visible = ready
	button.BadgeText:setVisible(ready)
	button.BadgeText:set(badgeValue)
	button.Sub:set(sub)
	button.Tag.Visible = sub ~= ""
	if ready then
		button.Sub:setColor(OPEN_GREEN, INK_GREEN)
	else
		button.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	end
end

-- Dagelijkse beloning, speeltijd-cadeau en missies op de zijknoppen (aftellen of "Pak!").
function HomeScreen.updateRewards()
	local now = ProfileClient.now()
	local tomorrow = ProfileClient.formatLeft(Progression.nextDayAt(now) - now)
	if ProfileClient.dailyReady() then
		setSide(dailyButton, true, "Pak!", "!")
	else
		setSide(dailyButton, false, tomorrow, "")
	end
	local ready, nextIndex, left = ProfileClient.giftStatus()
	if ready > 0 then
		setSide(giftButton, true, "Pak!", tostring(ready))
	elseif nextIndex then
		setSide(giftButton, false, ProfileClient.formatLeft(left), "")
	else
		setSide(giftButton, false, tomorrow, "")
	end
	local data = ProfileClient.get()
	local day = Progression.dayIndex(now)
	local challenges = if data then data.Challenges else nil
	local claimable = Challenges.readyCount(challenges, day)
	if claimable > 0 then
		setSide(challengeButton, true, "Pak!", tostring(claimable))
	elseif challenges and challenges.Day == day then
		local done = 0
		for _, slot in challenges.Daily do
			if slot.Claimed then
				done += 1
			end
		end
		setSide(challengeButton, false, `{done}/{#challenges.Daily}`, "")
	else
		setSide(challengeButton, false, "", "")
	end
end

-- Winkel en Aura Pass op de rechter zijknoppen. `shopFree` = gratis deal ligt klaar,
-- `passReady` = aantal pas-beloningen dat je kunt pakken.
function HomeScreen.setShopState(shopFree: boolean, shopSub: string, passReady: number, passSub: string)
	if not shopButton then
		return
	end
	setSide(shopButton, shopFree, if shopFree then "Gratis!" else shopSub, "!")
	setSide(passButton, passReady > 0, if passReady > 0 then "Pak!" else passSub, tostring(passReady))
end

function HomeScreen.refresh(data: Progression.ProfileData, badgeCount: number)
	levelText:set(tostring(data.KingLevel))
	local xpNeeded = Progression.KingXp[data.KingLevel]
	if xpNeeded then
		Chunky.setBar(xpFill, data.Xp / xpNeeded)
		xpText:set(`{data.Xp}/{xpNeeded}`)
	else
		Chunky.setBar(xpFill, 1)
		xpText:set("Max")
	end
	setGold(data.Gold)
	setGems(data.Gems)

	local arena = Progression.arenaFor(data.Trophies)
	arenaNumber:set(`Arena {arena.Index}`)
	arenaName:set(arena.Name)
	local nextArena = Progression.Arenas[arena.Index + 1]
	if nextArena then
		local span = nextArena.Trophies - arena.Trophies
		Chunky.setBar(roadFill, (data.Trophies - arena.Trophies) / span)
		roadText:set(`{data.Trophies} / {nextArena.Trophies}`)
	else
		Chunky.setBar(roadFill, 1)
		roadText:set(tostring(data.Trophies))
	end

	local roadReady = Progression.roadReady(data)
	roadBadge.Visible = roadReady > 0
	roadBadgeText:setVisible(roadReady > 0)
	roadBadgeText:set(tostring(roadReady))

	deckBadge.Visible = badgeCount > 0
	deckBadgeText:setVisible(badgeCount > 0)
	deckBadgeText:set(tostring(badgeCount))

	-- Held naast de arena: je favoriete kaart, anders de eerste kaart uit je deck.
	local favorite = Progression.favoriteCard(data)
	if favorite == "" and data.Deck then
		favorite = data.Deck[1] or ""
	end
	showHeroCharacter(favorite)

	HomeScreen.updateTimers(data)
end

-- Nieuwe kist in vak `index`: laten ploffen.
function HomeScreen.popSlot(index: number)
	local view = slots[index]
	if view then
		pop(view.Chest, 0.2)
		pcall(Audio.play, "Deploy")
	end
end

---------------------------------------------------------------------------
-- Kleine animaties (elk frame)
---------------------------------------------------------------------------

-- Wiebel: elke 2,4 s een kort schudden dat uitdooft.
local function wobble(t: number, phase: number): number
	local u = (t + phase) % 2.4
	if u > 0.55 then
		return 0
	end
	return math.sin(u * 38) * 7 * (1 - u / 0.55)
end

-- Hup: elke 2,6 s een sprongetje (in mockup-pixels omhoog).
local function hop(t: number): number
	local u = t % 2.6
	if u > 0.4 then
		return 0
	end
	return math.sin(u / 0.4 * math.pi) * 10
end

-- Zijknoppen in volgorde van belangrijkheid (voor "één ding tegelijk").
local SIDE_KEYS = { "daily", "gift", "challenge", "pass", "shop" }
local function sideButtons(): { SideButton }
	return { dailyButton, giftButton, challengeButton, passButton, shopButton }
end

-- Wat krijgt nu de aandacht? Alleen het belangrijkste dat klaarligt wiebelt en krijgt stralen;
-- de rest toont alleen een stil rood bolletje. Volgorde: kist open > gratis box > kroonbox >
-- dagelijks > cadeau > missies > Aura Pass > winkel.
local function focusKey(): string
	for i, view in slots do
		if view.State == "ready" then
			return "slot" .. i
		end
	end
	if free.Ready then
		return "free"
	elseif crown.Ready then
		return "crown"
	end
	for i, side in sideButtons() do
		if side.Ready then
			return SIDE_KEYS[i]
		end
	end
	return ""
end

function HomeScreen.step(_dt: number)
	if currentTab ~= 2 then
		navRays.Rotation = (os.clock() * 12) % 360
		return
	end
	local t = os.clock()
	local focus = focusKey()

	-- Gevecht! deint zachtjes en er glijdt elke 3,2 s een glansstreep over.
	if not battleFace:GetAttribute("Pressed") then
		local s = 1 + math.sin(t * 3.4) * 0.012
		battleFace.Size = UDim2.fromScale(s, s)
	end
	local u = math.min(1, (t % 3.2) / 3.2 / 0.5)
	battleShine.Offset = Vector2.new(-0.7 + u * 1.4, 0)

	bgRays.Rotation = (t * 2) % 360
	navRays.Rotation = (t * 12) % 360

	-- De arena wiegt heel zachtjes, de held ademt en draait een beetje heen en weer.
	hero.Rotation = math.sin(t * 0.8) * 0.5
	local model = heroModel
	if model and model.Parent then
		local breathe = math.sin(t * 2.2) * 0.05
		model:PivotTo(heroBase * CFrame.new(0, breathe, 0) * CFrame.Angles(0, math.sin(t * 0.7) * 0.25, 0))
	end

	for i, view in slots do
		local focused = focus == "slot" .. i
		view.Rays.Visible = focused
		if focused then
			view.Rays.Rotation = (t * 25) % 360
		end
		view.Chest.Rotation = if focused then wobble(t, i * 0.37) else 0
	end
	free.Chest.Rotation = if focus == "free" then wobble(t, 0.9) else 0
	free.Chest.Position = UDim2.fromScale((376 + 62) / 512, (-28 + 60 - (if free.Ready then hop(t) else 0)) / 96)
	crown.Chest.Rotation = if focus == "crown" then wobble(t, 1.3) else 0
	for i, side in sideButtons() do
		local focused = focus == SIDE_KEYS[i]
		side.Icon.Rotation = if focused then wobble(t, 0.5) else 0
		side.Rays.Visible = focused
		if focused then
			side.Rays.Rotation = (t * 25) % 360
		end
	end
	roadTrophy.Rotation = if roadBadge.Visible and focus == "" then wobble(t, 0.2) else 0

	-- Bolletjes kloppen alleen bij het ding dat de aandacht heeft; de rest staat stil.
	local pulse = 1 + math.max(0, math.sin(t * 4.5)) * 0.1
	for key, b in
		{
			free = free.Badge,
			crown = crown.Badge,
			daily = dailyButton.Badge,
			gift = giftButton.Badge,
			challenge = challengeButton.Badge,
			shop = shopButton.Badge,
			pass = passButton.Badge,
		} :: { [string]: ImageLabel }
	do
		if b.Visible then
			b.Rotation = if key == focus then math.sin(t * 4) * 6 * pulse else 0
		end
	end
end

return HomeScreen
