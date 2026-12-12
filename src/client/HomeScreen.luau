--!strict
-- Homescherm v3 (Supercell-achtige stijl, anime-thema), volgens de goedgekeurde mockup
-- (/mnt/project-files/ui-v3/mockup-home-v3-1080x1920.png, tekenscripts in tools/ui_v3).
-- Alle maten zijn mockup-pixels (scherm 1080 breed), net als de gevechts-HUD (Hud.luau).
-- Kisten, munt, gem, trofee, schild en tab-iconen zijn 3D-renders (tools/ui_v3/render3d).
--
-- Lagen in de kolom:
--  * TopBar (altijd): level-schild met XP, naam, goud en gems.
--  * Home (schuift mee met de tabbladen): achtergrond, arena-lint, 3D-arena, trofeeënweg,
--    Gevecht!-knop, gratis box, kroonbox en de 4 kistvakken.
--  * Nav (altijd): onderbalk met 3 tabbladen, het actieve tabblad is opgetild.
-- LobbyUI regelt de rest (kaartenpagina, ranglijst, pop-ups) en geeft de klikken door.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Challenges = require(ReplicatedStorage.Shared.Challenges)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Hud = require(script.Parent.Hud)
local LobbyAtlas = require(script.Parent.LobbyAtlas)
local ProfileClient = require(script.Parent.ProfileClient)
local Theme = require(script.Parent.Theme)
local Petals = require(script.Parent.Petals)

local HomeScreen = {}

local W = 1080
local TOP_H = 130
local HOME_TOP_H = 290 -- mockup y 0..290: arena-lint
local HERO_Y, HERO_H = 290, 720 -- 3D-arena
local BOTTOM_Y = 990 -- vanaf hier vast aan de onderkant
local ROAD_FILL = { 64, 26, 672, 46 } -- x, y, breedte, hoogte van de gouden vulling in de trofeeënbalk
local HOME_BOTTOM_H = 1920 - BOTTOM_Y
local NAV_Y = 1672
local NAV_H = 1920 - NAV_Y
HomeScreen.NavHeight = 216 -- zichtbare hoogte van de onderbalk (zonder het opgetilde tabblad)
HomeScreen.TopHeight = TOP_H

local LABEL = Color3.fromRGB(255, 246, 216)
local INK_GOLD = Color3.fromRGB(58, 26, 4)
local INK_GREEN = Color3.fromRGB(18, 61, 16)
local INK_ORANGE = Theme.InkVermilion -- inkt op het vermiljoen arena-lint
local OPEN_GREEN = Color3.fromRGB(170, 255, 140)
local MUTED = Color3.fromRGB(122, 98, 196)
local MUTED_INK = Color3.fromRGB(22, 10, 54)
local DIM = Color3.fromRGB(217, 217, 217)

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
	Plate: ImageLabel,
	ChestBox: Frame,
	Chest: ImageLabel,
	Ribbon: ImageLabel,
	OpenText: Hud.Text,
	Timer: Hud.Text,
	Pill: ImageLabel,
	CostGem: ImageLabel,
	Cost: Hud.Text,
	Name: Hud.Text,
	Time: Hud.Text,
	Empty: Hud.Text,
	Kind: string,
	State: string,
}

local cb: Callbacks
local topCanvas: Frame
local homeLayer: Frame
local homeTop: Frame
local hero: Frame
local navCanvas: Frame
local currentTab = 2

local levelText: Hud.Text
local xpFill: ImageLabel
local xpText: Hud.Text
local goldText: Hud.Text
local gemText: Hud.Text
local arenaNumber: Hud.Text
local arenaName: Hud.Text
local roadFill: ImageLabel
local roadText: Hud.Text
local roadBadge: ImageLabel
local roadBadgeText: Hud.Text
local roadTrophy: ImageLabel
local battleFace: Frame
local slots: { SlotView } = {}
local free: { Chest: ImageLabel, Sub: Hud.Text, Badge: ImageLabel, BadgeText: Hud.Text, Ready: boolean }
local crown: {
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

-- Zijknoppen links naast de arena: dagelijkse beloning en speeltijd-cadeau.
type SideButton = {
	Face: Frame,
	Icon: ImageLabel,
	Rays: ImageLabel,
	Sub: Hud.Text,
	Badge: ImageLabel,
	BadgeText: Hud.Text,
	Ready: boolean,
}
local sideCanvas: Frame
local dailyButton: SideButton
local giftButton: SideButton
local challengeButton: SideButton
-- Rechts naast de arena: winkel en Aura Pass.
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

-- Teller die optelt naar een nieuw getal (Quad Out, 0,7 s).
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
	end
end

local setGold: (number) -> ()
local setGems: (number) -> ()

-- Balk vullen: de vulling is een 9-slice die korter wordt. Heel kort = verbergen.
local function setFill(fill: ImageLabel, x: number, y: number, fullW: number, h: number, frac: number)
	local w = math.max(0, math.min(1, frac)) * fullW
	fill.Visible = w >= h * 0.7
	Hud.place(fill, fill.Parent :: Instance, x, y, math.max(w, 1), h)
end

---------------------------------------------------------------------------
-- Opbouw
---------------------------------------------------------------------------

local function buildTop(column: Frame)
	topCanvas = canvas(column, "HomeTopBar", TOP_H, 0, 3)
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.BorderSizePixel = 0
	shade.BackgroundColor3 = Theme.Night
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.2, 1)
	fade.Parent = shade
	shade.Parent = topCanvas

	fit(topCanvas, "shieldBig", 16, 10, 104, 120)
	levelText = text(topCanvas, "1", 68, 40, 54, { Align = 0.5, Ink = Hud.Inks.Blue })
	text(topCanvas, Players.LocalPlayer.DisplayName, 136, 14, 40)
	image(topCanvas, "barTrack", 136, 68, 230, 34, 0.95)
	xpFill = image(topCanvas, "barGreen", 139, 71, 224, 28, 1, 2)
	xpText = text(topCanvas, "0/0", 251, 72, 22, { Align = 0.5 })

	local function currency(x: number, pillW: number, icon: string, box: { number }): Hud.Text
		image(topCanvas, "pill", x, 30, pillW, 64)
		fit(topCanvas, icon, box[1], box[2], box[3], box[4], 3)
		local t = text(topCanvas, "0", x + pillW - 26, 42, 40, { Align = 1 })
		local plus = pressable(topCanvas, "Plus", x + pillW - 20, 34, 56, 58, function()
			cb.onShop()
		end)
		image(plus, "plus", 0, 0, 56, 58)
		return t
	end
	goldText = currency(578, 200, "coin", { 536, 18, 86, 86 })
	gemText = currency(862, 170, "gem", { 822, 18, 84, 86 })
	setGold = counter(goldText, thousands)
	setGems = counter(gemText, thousands)
end

local function buildChestSlot(parent: Frame, index: number, x: number, y: number): SlotView
	local face = pressable(parent, "ChestSlot" .. index, x, y, 240, 290, function()
		cb.onSlot(index)
	end)
	local rays = image(face, "rays", -70, -60, 380, 410, nil, 0)
	rays.ImageColor3 = Color3.fromRGB(255, 242, 160)
	rays.ImageTransparency = 0.2
	local plate = image(face, "slotEmpty", 0, 0, 240, 290, 1, 1)
	local chestBox = Hud.frame(face, "ChestBox", 26, 58, 188, 160)
	chestBox.ZIndex = 2
	local chest = fit(chestBox, "chest_snack", 0, 0, 188, 160, 2)

	local ribbon = image(face, "ribbonGreen", 20, 206, 200, 67, 0.56, 3)
	local openText = text(face, "Open!", 120, 210, 34, { Align = 0.5, Ink = INK_GREEN }, 6)
	local timer = text(face, "", 120, 18, 36, { Align = 0.5 }, 6)
	local name = text(face, "", 120, 18, 26, { Align = 0.5, Color = LABEL }, 6)
	local pill = image(face, "pill", 50, 222, 140, 48, 0.75, 3)
	local costGem = fit(face, "gem", 40, 214, 56, 60, 4)
	local cost = text(face, "", 146, 230, 30, { Align = 0.5 }, 6)
	local time = text(face, "", 120, 230, 32, { Align = 0.5 }, 6)
	local empty = text(face, "Kistvak", 120, 124, 28, { Align = 0.5, Color = MUTED, Ink = MUTED_INK }, 6)
	return {
		Face = face,
		Rays = rays,
		Plate = plate,
		ChestBox = chestBox,
		Chest = chest,
		Ribbon = ribbon,
		OpenText = openText,
		Timer = timer,
		Pill = pill,
		CostGem = costGem,
		Cost = cost,
		Name = name,
		Time = time,
		Empty = empty,
		Kind = "?",
		State = "?",
	}
end

local function buildBackground()
	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.BorderSizePixel = 0
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.Size = UDim2.fromScale(1, 1)
	bg.ZIndex = 0
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = Theme.HomeSky
	g.Parent = bg
	bg.Parent = homeLayer
	-- Lichtgloed achter de arena.
	local glow = Instance.new("ImageLabel")
	glow.Name = "Glow"
	glow.BackgroundTransparency = 1
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.34)
	glow.Size = UDim2.fromScale(1.24, 0.6)
	glow.ImageColor3 = Theme.HomeGlow
	glow.ImageTransparency = 0.4
	glow.ZIndex = 0
	glow.Parent = homeLayer
	Hud.apply(glow, "glow")
	if Hud.hasAnime() then
		-- Heel zachte seigaiha-golfjes (Japans patroon) onderin, en dwarrelende sakura-blaadjes.
		local waves = Instance.new("ImageLabel")
		waves.Name = "Waves"
		waves.BackgroundTransparency = 1
		waves.AnchorPoint = Vector2.new(0, 1)
		waves.Position = UDim2.fromScale(0, 1)
		waves.Size = UDim2.fromScale(1, 0.55)
		waves.ImageTransparency = 0.94
		waves.ZIndex = 0
		Hud.apply(waves, "waveTile")
		waves.ScaleType = Enum.ScaleType.Tile
		waves.TileSize = UDim2.fromScale(0.12, 0.12 * 1080 / (1920 * 0.55))
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new(1, 0)
		fade.Parent = waves
		waves.Parent = homeLayer
		Petals.start(homeLayer, { Count = 14, ZIndex = 1, Size = 0.03 })
	end
end

-- Ronde knop met 3D-icoon, label en een pil eronder (mockup-beloningen.png, links naast de arena).
local function buildSideButton(
	y: number,
	name: string,
	iconPiece: string,
	label: string,
	onClick: () -> (),
	x: number?
): SideButton
	local face = pressable(sideCanvas, name, x or 22, y, 150, 196, onClick)
	local rays = image(face, "rays", -40, -45, 230, 230, nil, 0)
	rays.ImageColor3 = Color3.fromRGB(255, 243, 160)
	rays.ImageTransparency = 0.3
	rays.Visible = false
	image(face, "panelBlue", 0, 0, 150, 150, 1, 1)
	local icon = fit(face, iconPiece, 10, -6, 130, 120, 2)
	text(face, label, 75, 108, 26, { Align = 0.5, Color = LABEL })
	image(face, "pill", 8, 146, 134, 46, 0.72, 3)
	local sub = text(face, "", 75, 154, 28, { Align = 0.5 }, 6)
	local badge = image(face, "badge", 118, -18, 50, 50, nil, 7)
	local badgeText = text(face, "!", 143, -12, 31, { Align = 0.5 }, 8)
	return { Face = face, Icon = icon, Rays = rays, Sub = sub, Badge = badge, BadgeText = badgeText, Ready = false }
end

local function buildSideButtons()
	sideCanvas = canvas(homeLayer, "SideButtons", 800, 0, 2)
	dailyButton = buildSideButton(336, "DailyButton", "calendar", "Dagelijks", cb.onDaily)
	giftButton = buildSideButton(566, "GiftButton", "gift", "Cadeau", cb.onGift)
	-- Rechts naast de arena: dagelijkse en wekelijkse challenges.
	challengeButton = buildSideButton(336, "ChallengeButton", "medal", "Missies", cb.onChallenges, W - 22 - 150)
	-- Daaronder: winkel en Aura Pass.
	shopButton = buildSideButton(566, "ShopButton", "gem_pile", "Winkel", cb.onShop, W - 22 - 150)
	passButton = buildSideButton(796, "PassButton", "crownBigOn", "Aura Pass", cb.onPass, W - 22 - 150)
end

local function buildHome(column: Frame)
	homeLayer = Instance.new("Frame")
	homeLayer.Name = "Home"
	homeLayer.BackgroundTransparency = 1
	homeLayer.Size = UDim2.fromScale(1, 1)
	homeLayer.ZIndex = 2
	homeLayer.Parent = column
	buildBackground()

	-- Bovenin: arena-lint.
	homeTop = canvas(homeLayer, "HomeTop", HOME_TOP_H, 0, 1)
	local ribbon = pressable(homeTop, "Arena", 170, 150, 740, 149, cb.onArena)
	image(ribbon, "ribbonRare", 0, 0, 740, 149, 1.24)
	arenaNumber = text(ribbon, "Arena 1", 370, 13, 26, { Align = 0.5, Color = Theme.SakuraLight, Ink = INK_ORANGE })
	arenaName = text(ribbon, "", 370, 46, 56, { Align = 0.5 })

	-- Midden: de 3D-arena (eigen plaatje), met een zachte schaduw eronder. Plek wordt in fit() gezet.
	hero = Instance.new("Frame")
	hero.Name = "Hero"
	hero.BackgroundTransparency = 1
	hero.AnchorPoint = Vector2.new(0.5, 0.5)
	hero.ZIndex = 1
	Hud.setDesign(hero, 780, HERO_H)
	hero.Parent = homeLayer
	local shadow = image(hero, "glow", 20, 610, 740, 120, nil, 1)
	shadow.ImageColor3 = Color3.new(0, 0, 0)
	shadow.ImageTransparency = 0.6
	local arenaImage = Instance.new("ImageLabel")
	arenaImage.Name = "Arena"
	arenaImage.BackgroundTransparency = 1
	arenaImage.Image = Hud.HomeArena
	arenaImage.AnchorPoint = Vector2.new(0.5, 0.5)
	arenaImage.Position = UDim2.fromScale(0.5, 0.5)
	arenaImage.Size = UDim2.fromScale(1, 1)
	arenaImage.ZIndex = 2
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = LobbyAtlas.ArenaSize.X / LobbyAtlas.ArenaSize.Y
	aspect.Parent = arenaImage
	arenaImage.Parent = hero
	local heroHit = Instance.new("TextButton")
	heroHit.Name = "Hit"
	heroHit.Text = ""
	heroHit.BackgroundTransparency = 1
	heroHit.Size = UDim2.fromScale(1, 1)
	heroHit.ZIndex = 10
	heroHit.Parent = hero
	heroHit.Activated:Connect(cb.onArena)

	-- Onderin (mockup-y min 990).
	local bottom = canvas(homeLayer, "HomeBottom", HOME_BOTTOM_H, 1, 1)
	local function by(y: number): number
		return y - BOTTOM_Y
	end
	-- Trofeeënbalk links, knop "Met vriend" rechts ernaast.
	local road = pressable(bottom, "TrophyRoad", 20, by(990), 760, 100, cb.onArena)
	image(road, "barTrack", 60, 22, 680, 54, 1.5)
	roadFill = image(road, "barGold", ROAD_FILL[1], ROAD_FILL[2], ROAD_FILL[3], ROAD_FILL[4], 1.64, 2)
	roadTrophy = fit(road, "trophy", 8, 0, 92, 96, 3)
	roadText = text(road, "", 400, 33, 32, { Align = 0.5 })
	-- Rood bolletje: zoveel beloningen liggen klaar op de trofeeënweg.
	roadBadge = image(road, "badge", 710, -14, 52, 52, nil, 7)
	roadBadgeText = text(road, "", 736, -8, 30, { Align = 0.5 }, 8)

	local friend = pressable(bottom, "FriendButton", 796, by(992), 264, 96, cb.onFriend)
	image(friend, "buttonBigBlue", 0, 0, 264, 96, 0.75)
	text(friend, "Met vriend", 132, 26, 36, { Align = 0.5, Ink = Hud.Inks.Blue })

	battleFace = pressable(bottom, "BattleButton", 276, by(1100), 528, 196, cb.onBattle)
	image(battleFace, "buttonBigGold", 0, 0, 528, 196, 1.5)
	text(battleFace, "Gevecht!", 264, 48, 84, { Align = 0.5, Ink = INK_GOLD })

	local function sideBox(x: number, kind: string, title: string, onClick: () -> ()): (Frame, ImageLabel)
		local face = pressable(bottom, kind .. "Box", x, by(1110), 236, 186, onClick)
		image(face, "panelBlue", 0, 0, 236, 186, 1)
		local chest = fit(face, "chest_" .. kind, 48, -20, 140, 120, 2)
		text(face, title, 118, 96, 26, { Align = 0.5, Color = LABEL })
		return face, chest
	end
	local freeFace, freeChest = sideBox(20, "free", "Gratis box", cb.onFree)
	local freeSub = text(freeFace, "", 118, 128, 30, { Align = 0.5 })
	local freeBadge = image(freeFace, "badge", 194, -16, 52, 52, nil, 7)
	local freeBadgeText = text(freeFace, "1", 220, -10, 30, { Align = 0.5 }, 8)
	free = { Chest = freeChest, Sub = freeSub, Badge = freeBadge, BadgeText = freeBadgeText, Ready = false }

	local crownFace, crownChest = sideBox(824, "crown", "Kroonbox", cb.onCrown)
	local barFrame = Hud.frame(crownFace, "Bar", 30, 134, 176, 28)
	barFrame.ZIndex = 3
	image(barFrame, "barTrack", 0, 0, 176, 28, 0.78)
	local crownFill = image(barFrame, "barGold", 3, 3, 170, 22, 0.79, 2)
	local crownBarText = text(crownFace, "", 118, 133, 22, { Align = 0.5 }, 6)
	local crownSub = text(crownFace, "", 118, 128, 30, { Align = 0.5 })
	local crownBadge = image(crownFace, "badge", 194, -16, 52, 52, nil, 7)
	crown = {
		Chest = crownChest,
		Sub = crownSub,
		Bar = barFrame,
		Fill = crownFill,
		BarText = crownBarText,
		Badge = crownBadge,
		Ready = false,
	}

	-- Donkere bak achter de kistvakken.
	local tray = Hud.frame(bottom, "Tray", 10, by(1340), 1060, 334)
	tray.BackgroundTransparency = 0.45
	tray.BackgroundColor3 = Theme.NightDeep
	tray.ZIndex = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.084, 0)
	corner.Parent = tray
	for i, sx in { 24, 288, 552, 816 } do
		if i <= Progression.ChestSlots then
			slots[i] = buildChestSlot(bottom, i, sx, by(1360))
		end
	end
	buildSideButtons()
end

local function navX(index: number): number
	return 180 + (index - 1) * 360
end

local function buildNav(column: Frame)
	navCanvas = canvas(column, "HomeNav", NAV_H, 1, 3)
	image(navCanvas, "navBar", 0, 1704 - NAV_Y, 1080, 216, 1)
	for _, x in { 358, 718 } do
		local line = Hud.frame(navCanvas, "Separator", x, 52, 4, 180)
		line.BackgroundTransparency = 0.4
		line.BackgroundColor3 = Theme.NightDeep
		line.ZIndex = 1
	end
	navActive = image(navCanvas, "navActive", navX(2) - 180, 0, 360, 248, 1.2, 2)
	for i = 1, #TABS do
		navIcons[i] = fit(navCanvas, NAV_ICONS[i], navX(i) - 75, 80, 150, 124, 3)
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
	navLabel = text(navCanvas, "Gevecht", navX(2), 168, 38, { Align = 0.5 }, 6)
	deckBadge = image(navCanvas, "badge", navX(1) + 42, 58, 50, 50, nil, 7)
	deckBadgeText = text(navCanvas, "", navX(1) + 67, 64, 30, { Align = 0.5 }, 8)
end

-- Tandwiel (instellingen) rechts naast het arena-lint, en een onzichtbare knop over het level-schild
-- en je naam in de bovenbalk: tikken opent je profiel.
local function buildMenuButtons()
	local gear = pressable(homeTop, "Settings", 950, 160, 112, 112, function()
		cb.onSettings()
	end)
	image(gear, "panelBlue", 0, 0, 112, 112)
	fit(gear, "gear", 14, 8, 84, 90, 3)

	local hit = Instance.new("TextButton")
	hit.Name = "ProfileHit"
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.ZIndex = 20
	Hud.place(hit, topCanvas, 0, 0, 380, TOP_H)
	hit.Activated:Connect(function()
		cb.onProfile()
	end)
end

function HomeScreen.build(column: Frame, callbacks: Callbacks)
	cb = callbacks
	buildHome(column)
	buildTop(column)
	buildNav(column)
	buildMenuButtons()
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
	for i = 1, #TABS do
		local icon = navIcons[i]
		local active = i == index
		-- Actief: groter en hoger (170x150 vanaf y 18), anders 150x124 vanaf y 80.
		local w = if active then 170 else 150
		local h = if active then 150 else 124
		local y = if active then 18 else 80
		local goalPos = UDim2.fromScale(navX(i) / W, (y + h / 2) / NAV_H)
		local goalSize = UDim2.fromScale(w / W, h / NAV_H)
		icon.ImageColor3 = if active then Color3.new(1, 1, 1) else DIM
		if instant then
			icon.Position, icon.Size = goalPos, goalSize
		else
			tween(icon, 0.25, { Position = goalPos, Size = goalSize }, Enum.EasingStyle.Back)
		end
	end
	local activePos = UDim2.fromScale((navX(index) - 180) / W, 0)
	if instant then
		navActive.Position = activePos
	else
		tween(navActive, 0.25, { Position = activePos }, Enum.EasingStyle.Back)
	end
	-- Hud.text plaatst zichzelf bij het maken; opnieuw maken is simpeler dan verschuiven.
	navLabel.Frame:Destroy()
	navLabel = text(navCanvas, TABS[index], navX(index), 168, 38, { Align = 0.5 }, 6)
end

-- Kolommaat in schermpixels en de ruimte die de Roblox-knoppen bovenin innemen (telefoon), anders 0.
-- De arena komt midden tussen het lint en de trofeeënweg, en krimpt als daar te weinig plek is.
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
	hero.Size = UDim2.new(0, 780 * s * k, 0, h)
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
		view.Chest.Visible = state ~= "empty"
		view.Rays.Visible = ready
		view.Ribbon.Visible = ready
		view.OpenText:setVisible(ready)
		view.Timer:setVisible(state == "opening")
		view.CostGem.Visible = state == "opening"
		view.Cost:setVisible(state == "opening")
		view.Name:setVisible(state == "locked")
		view.Time:setVisible(state == "locked")
		view.Pill.Visible = state == "opening" or state == "locked"
		view.Empty:setVisible(state == "empty")
		local plate = if ready
			then "panelGold"
			elseif state == "opening" then "panelBlue"
			elseif state == "locked" then "panelSteel"
			else "slotEmpty"
		Hud.apply(view.Plate, plate, 1)
		-- Een klare kist staat groter en hoger in het vak.
		if ready then
			Hud.place(view.ChestBox, view.Face, 22, 22, 196, 170)
		else
			Hud.place(view.ChestBox, view.Face, 26, 58, 188, 160)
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
		free.Sub:setColor(OPEN_GREEN, INK_GREEN)
		free.BadgeText:set(tostring(data.FreeChests))
	else
		free.Sub:set(ProfileClient.formatLeft(data.FreeChestAt - now))
		free.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	end

	HomeScreen.updateRewards()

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
		setFill(crown.Fill, 3, 3, 170, 22, data.CrownCount / need)
		crown.BarText:set(`{data.CrownCount}/{need}`)
	end
end

local function setSide(button: SideButton, ready: boolean, sub: string, badge: string)
	button.Ready = ready
	button.Rays.Visible = ready
	button.Badge.Visible = ready
	button.BadgeText:setVisible(ready)
	button.BadgeText:set(badge)
	button.Sub:set(sub)
	if ready then
		button.Sub:setColor(OPEN_GREEN, INK_GREEN)
	else
		button.Sub:setColor(Hud.TextColor, Hud.Inks.Default)
	end
end

-- Dagelijkse beloning en speeltijd-cadeau op de zijknoppen (aftellen of "Pak!").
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
		setFill(xpFill, 139, 71, 224, 28, data.Xp / xpNeeded)
		xpText:set(`{data.Xp}/{xpNeeded}`)
	else
		setFill(xpFill, 139, 71, 224, 28, 1)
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
		setFill(
			roadFill,
			ROAD_FILL[1],
			ROAD_FILL[2],
			ROAD_FILL[3],
			ROAD_FILL[4],
			(data.Trophies - arena.Trophies) / span
		)
		roadText:set(`{data.Trophies} / {nextArena.Trophies}`)
	else
		setFill(roadFill, ROAD_FILL[1], ROAD_FILL[2], ROAD_FILL[3], ROAD_FILL[4], 1)
		roadText:set(tostring(data.Trophies))
	end

	local roadReady = Progression.roadReady(data)
	roadBadge.Visible = roadReady > 0
	roadBadgeText:setVisible(roadReady > 0)
	roadBadgeText:set(tostring(roadReady))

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
	local u = (t + phase) % 2
	if u > 0.5 then
		return 0
	end
	return math.sin(u * 40) * 7 * (1 - u / 0.5)
end

function HomeScreen.step(_dt: number)
	if currentTab ~= 2 then
		return
	end
	local t = os.clock()
	if not battleFace:GetAttribute("Pressed") then
		local s = 1 + math.sin(t * 3) * 0.02
		battleFace.Size = UDim2.fromScale(s, s)
	end
	-- De arena wiegt heel zachtjes.
	hero.Rotation = math.sin(t * 0.8) * 0.6
	for i, view in slots do
		if view.State == "ready" then
			view.Rays.Rotation = (t * 25) % 360
			view.Chest.Rotation = wobble(t, i * 0.37)
		end
	end
	free.Chest.Rotation = if free.Ready then wobble(t, 0.9) else 0
	for i, side in { dailyButton, giftButton, challengeButton, shopButton, passButton } do
		side.Icon.Rotation = if side.Ready then wobble(t, 0.5 + i * 0.6) else 0
		if side.Ready then
			side.Rays.Rotation = (t * 25) % 360
		end
	end
	crown.Chest.Rotation = if crown.Ready then wobble(t, 1.3) else 0
	roadTrophy.Rotation = if roadBadge.Visible then wobble(t, 0.2) else 0
	for _, badge in
		{
			free.Badge,
			crown.Badge,
			deckBadge,
			roadBadge,
			dailyButton.Badge,
			giftButton.Badge,
			challengeButton.Badge,
			shopButton.Badge,
			passButton.Badge,
		}
	do
		if badge.Visible then
			badge.Rotation = math.sin(t * 4) * 4
		end
	end
end

return HomeScreen
