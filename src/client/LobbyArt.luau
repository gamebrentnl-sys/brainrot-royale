--!strict
-- Getekende onderdelen voor de lobby: munt, gem, trofee, kisten, kaarttegels, balken en pop-ups.
-- Alles in dezelfde stijl als de HUD (UIKit + de sprite-sheets in UIAssets).
-- Maten zijn in pixels op een ontwerp van 420 breed; LobbyUI schaalt het geheel met een UIScale.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local CharacterModels = require(script.Parent.CharacterModels)
local UIAssets = require(script.Parent.UIAssets)
local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors
local F = UIKit.Fonts

local LobbyArt = {}

LobbyArt.Colors = {
	Background = Color3.fromRGB(46, 80, 170),
	BackgroundDark = Color3.fromRGB(28, 40, 104),
	Blue = Color3.fromRGB(70, 150, 255),
	BlueDark = Color3.fromRGB(30, 80, 190),
	Red = Color3.fromRGB(240, 70, 80),
	RedDark = Color3.fromRGB(170, 30, 50),
	Yellow = Color3.fromRGB(255, 205, 50),
	YellowDark = Color3.fromRGB(225, 130, 20),
	Grey = Color3.fromRGB(120, 125, 150),
	GreyDark = Color3.fromRGB(70, 72, 96),
	Gem = Color3.fromRGB(90, 230, 130),
}
local L = LobbyArt.Colors

-- Kleur van de kaartlijst per zeldzaamheid (zelfde als in het gevecht).
LobbyArt.RarityColors = {
	Common = Color3.fromRGB(184, 194, 214),
	Rare = Color3.fromRGB(255, 154, 60),
	Epic = Color3.fromRGB(194, 92, 255),
	Legendary = Color3.fromRGB(120, 235, 255),
} :: { [string]: Color3 }

LobbyArt.RarityNames = {
	Common = "Gewoon",
	Rare = "Zeldzaam",
	Epic = "Episch",
	Legendary = "Legendarisch",
} :: { [string]: string }

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end
local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end
LobbyArt.shade = shade
LobbyArt.tint = tint

-- Tekst met een vaste pixelgrootte.
function LobbyArt.label(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	pixels: number,
	stroke: number?
): TextLabel
	local l = UIKit.text(parent, text, size, position, F.Title, stroke or 1.5)
	UIKit.textSize(l, pixels)
	if parent:IsA("GuiObject") then
		l.ZIndex = parent.ZIndex + 1
	end
	return l
end

----------------------------------------------------------------------------------------------------
-- Iconen
----------------------------------------------------------------------------------------------------

local function circle(parent: Instance, name: string, size: UDim2, position: UDim2, color: Color3): Frame
	local f = UIKit.frame(parent, name, size, position, color)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	UIKit.round(f)
	if parent:IsA("GuiObject") then
		f.ZIndex = parent.ZIndex
	end
	return f
end

-- Gouden munt.
function LobbyArt.coin(parent: Instance, size: number, position: UDim2): Frame
	local icon = UIKit.frame(parent, "Coin", UDim2.fromOffset(size, size), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	if parent:IsA("GuiObject") then
		icon.ZIndex = parent.ZIndex + 1
	end
	local outer = circle(icon, "Outer", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), C.White)
	UIKit.stroke(outer, 2)
	UIKit.gradient(outer, Color3.fromRGB(255, 236, 120), C.GoldDark)
	local inner = circle(icon, "Inner", UDim2.fromScale(0.62, 0.62), UDim2.fromScale(0.5, 0.5), C.White)
	inner.ZIndex = icon.ZIndex + 1
	UIKit.stroke(inner, 1.5, shade(C.GoldDark, 0.25))
	UIKit.gradient(inner, C.GoldDark, C.Gold)
	local glint = circle(icon, "Glint", UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.34, 0.3), C.White)
	glint.ZIndex = icon.ZIndex + 2
	glint.BackgroundTransparency = 0.2
	return icon
end

-- Groene gem (uit de sprite-sheet als die er is).
function LobbyArt.gem(parent: Instance, size: number, position: UDim2): Frame
	local icon = UIKit.frame(parent, "GemIcon", UDim2.fromOffset(size, size), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	if parent:IsA("GuiObject") then
		icon.ZIndex = parent.ZIndex + 1
	end
	local stone = UIKit.frame(icon, "Stone", UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5), C.White)
	stone.AnchorPoint = Vector2.new(0.5, 0.5)
	stone.Rotation = 45
	stone.ZIndex = icon.ZIndex
	UIKit.corner(stone, 4)
	UIKit.stroke(stone, 2)
	UIKit.gradient(stone, Color3.fromRGB(190, 255, 200), Color3.fromRGB(30, 170, 90), 45)
	local shine = UIKit.frame(stone, "Facet", UDim2.fromScale(0.35, 0.35), UDim2.fromScale(0.16, 0.16), C.White)
	shine.BackgroundTransparency = 0.35
	shine.ZIndex = icon.ZIndex + 1
	UIKit.corner(shine, 2)
	return icon
end

-- Gouden trofee: beker met twee oren, voetje en sokkel.
function LobbyArt.trophy(parent: Instance, size: number, position: UDim2): Frame
	local icon = UIKit.frame(parent, "Trophy", UDim2.fromOffset(size, size), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	local z = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 1
	icon.ZIndex = z
	local gold1, gold2 = Color3.fromRGB(255, 236, 120), C.GoldDark
	for _, side in { -1, 1 } do
		local ear = UIKit.frame(icon, "Ear", UDim2.fromScale(0.3, 0.32), UDim2.fromScale(0.5 + side * 0.3, 0.3))
		ear.AnchorPoint = Vector2.new(0.5, 0.5)
		ear.ZIndex = z
		UIKit.round(ear)
		local ring = UIKit.stroke(ear, math.max(2, size * 0.08), gold2)
		ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	end
	local bowl = UIKit.frame(icon, "Bowl", UDim2.fromScale(0.6, 0.5), UDim2.fromScale(0.5, 0.06), C.White)
	bowl.AnchorPoint = Vector2.new(0.5, 0)
	bowl.ZIndex = z + 1
	UIKit.corner(bowl, UDim.new(0.45, 0))
	UIKit.stroke(bowl, 2)
	UIKit.gradient(bowl, gold1, gold2)
	local rim = UIKit.frame(icon, "Rim", UDim2.fromScale(0.68, 0.12), UDim2.fromScale(0.5, 0.06), C.White)
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.ZIndex = z + 2
	UIKit.corner(rim, 3)
	UIKit.stroke(rim, 1.5)
	UIKit.gradient(rim, tint(gold1, 0.3), gold1)
	local stem = UIKit.frame(icon, "Stem", UDim2.fromScale(0.16, 0.2), UDim2.fromScale(0.5, 0.54), gold2)
	stem.AnchorPoint = Vector2.new(0.5, 0)
	stem.ZIndex = z
	UIKit.stroke(stem, 1.5)
	local base = UIKit.frame(icon, "Base", UDim2.fromScale(0.56, 0.18), UDim2.fromScale(0.5, 0.74), C.White)
	base.AnchorPoint = Vector2.new(0.5, 0)
	base.ZIndex = z + 1
	UIKit.corner(base, 3)
	UIKit.stroke(base, 2)
	UIKit.gradient(base, Color3.fromRGB(140, 90, 60), Color3.fromRGB(90, 52, 36))
	local glint = UIKit.frame(bowl, "Glint", UDim2.fromScale(0.16, 0.5), UDim2.fromScale(0.18, 0.15), C.White)
	glint.BackgroundTransparency = 0.35
	glint.ZIndex = z + 2
	UIKit.round(glint)
	return icon
end

-- Getekende kroon (uit UIKit), voor de kroonkist.
function LobbyArt.crown(parent: Instance, size: number, position: UDim2, earned: boolean): Frame
	local icon = UIKit.crown(parent, UDim2.fromOffset(size, size), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	if parent:IsA("GuiObject") then
		icon.ZIndex = parent.ZIndex + 1
		for _, child in icon:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex = icon.ZIndex
			end
		end
	end
	UIKit.setCrown(icon, earned)
	return icon
end

-- Kist: kistje met deksel, metalen banden en een slotje, in de kleur van de soort kist.
function LobbyArt.chest(parent: Instance, kindId: string, size: number, position: UDim2): Frame
	local kind = Progression.Chests[kindId] or Progression.Chests.Snack
	local color = kind.Color
	local icon = UIKit.frame(parent, "Chest", UDim2.fromOffset(size, size), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	local z = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 1
	icon.ZIndex = z

	local shadow = UIKit.frame(icon, "Shadow", UDim2.fromScale(0.9, 0.14), UDim2.fromScale(0.5, 0.9), C.Ink)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.BackgroundTransparency = 0.6
	shadow.ZIndex = z
	UIKit.round(shadow)

	local body = UIKit.frame(icon, "Body", UDim2.fromScale(0.84, 0.44), UDim2.fromScale(0.08, 0.44), C.White)
	body.ZIndex = z + 1
	UIKit.corner(body, UDim.new(0.12, 0))
	UIKit.stroke(body, 2)
	UIKit.gradient(body, color, shade(color, 0.3))

	local lid = UIKit.frame(icon, "Lid", UDim2.fromScale(0.88, 0.36), UDim2.fromScale(0.06, 0.12), C.White)
	lid.ZIndex = z + 2
	UIKit.corner(lid, UDim.new(0.4, 0))
	UIKit.stroke(lid, 2)
	UIKit.gradient(lid, tint(color, 0.35), color)
	local lidShine = UIKit.frame(lid, "Shine", UDim2.new(0.7, 0, 0.2, 0), UDim2.fromScale(0.15, 0.14), C.White)
	lidShine.BackgroundTransparency = 0.45
	lidShine.ZIndex = z + 3
	UIKit.round(lidShine)

	local metal = if kindId == "Golden"
			or kindId == "Crown"
			or kindId == "Magic"
		then C.Gold
		else Color3.fromRGB(205, 210, 230)
	for _, x in { 0.24, 0.76 } do
		local band = UIKit.frame(icon, "Band", UDim2.fromScale(0.1, 0.74), UDim2.fromScale(x, 0.14), C.White)
		band.AnchorPoint = Vector2.new(0.5, 0)
		band.ZIndex = z + 3
		UIKit.corner(band, 2)
		UIKit.stroke(band, 1.5)
		UIKit.gradient(band, tint(metal, 0.3), shade(metal, 0.2))
	end
	local lockPlate = UIKit.frame(icon, "Lock", UDim2.fromScale(0.2, 0.22), UDim2.fromScale(0.5, 0.48), C.White)
	lockPlate.AnchorPoint = Vector2.new(0.5, 0.5)
	lockPlate.ZIndex = z + 4
	UIKit.corner(lockPlate, 3)
	UIKit.stroke(lockPlate, 1.5)
	UIKit.gradient(lockPlate, tint(metal, 0.4), shade(metal, 0.15))
	local hole = UIKit.frame(lockPlate, "Hole", UDim2.fromScale(0.26, 0.4), UDim2.fromScale(0.5, 0.55), C.Ink)
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.ZIndex = z + 5
	UIKit.round(hole)

	-- Kroonkist krijgt een kroontje op het deksel, de magische kist sterretjes.
	if kindId == "Crown" then
		local crown = LobbyArt.crown(icon, size * 0.34, UDim2.fromScale(0.5, 0.12), true)
		crown.ZIndex = z + 5
	elseif kindId == "Magic" then
		for i, p in { { 0.12, 0.08 }, { 0.88, 0.2 }, { 0.82, 0.02 } } do
			local star = UIKit.frame(icon, "Star", UDim2.fromScale(0.09, 0.09), UDim2.fromScale(p[1], p[2]), C.White)
			star.AnchorPoint = Vector2.new(0.5, 0.5)
			star.Rotation = 45
			star.ZIndex = z + 5
			star.BackgroundColor3 = if i == 2 then Color3.fromRGB(255, 180, 255) else C.White
			UIKit.corner(star, 1)
		end
	end
	return icon
end

-- Schildje met een getal (koningslevel of kaartlevel).
function LobbyArt.levelShield(parent: Instance, level: number, size: number, position: UDim2): (Frame, TextLabel)
	local icon = UIKit.frame(parent, "LevelShield", UDim2.fromOffset(size, size * 1.12), position)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.ZIndex = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 1
	if UIAssets.has("shield") then
		local image = UIAssets.image(icon, "shield", L.Blue)
		image.ZIndex = icon.ZIndex
	else
		local plate = UIKit.frame(icon, "Plate", UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0), C.White)
		plate.ZIndex = icon.ZIndex
		UIKit.corner(plate, UDim.new(0.3, 0))
		UIKit.stroke(plate, 2)
		UIKit.gradient(plate, tint(L.Blue, 0.2), L.BlueDark)
	end
	local text = LobbyArt.label(icon, tostring(level), UDim2.fromScale(1, 0.7), UDim2.fromScale(0, 0.1), size * 0.5, 2)
	text.ZIndex = icon.ZIndex + 2
	return icon, text
end

----------------------------------------------------------------------------------------------------
-- Balken, pillen en knoppen
----------------------------------------------------------------------------------------------------

export type Bar = { Root: Frame, Fill: Frame, Label: TextLabel }

-- Plat balkje met een tekst erin, bijvoorbeeld "12/20".
function LobbyArt.bar(parent: Instance, size: UDim2, position: UDim2, color: Color3, textPixels: number?): Bar
	local root = UIKit.frame(parent, "Bar", size, position, C.Ink)
	root.BackgroundTransparency = 0.15
	if parent:IsA("GuiObject") then
		root.ZIndex = parent.ZIndex + 1
	end
	UIKit.corner(root, 4)
	UIKit.stroke(root, 1.5)
	local fill = UIKit.frame(root, "Fill", UDim2.fromScale(0.5, 1), UDim2.fromScale(0, 0), C.White)
	fill.ZIndex = root.ZIndex + 1
	UIKit.corner(fill, 4)
	local gradient = UIKit.gradient(fill, tint(color, 0.3), color)
	gradient.Name = "FillGradient"
	local label = LobbyArt.label(root, "", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), textPixels or 12)
	label.ZIndex = root.ZIndex + 3
	return { Root = root, Fill = fill, Label = label }
end

function LobbyArt.setBar(bar: Bar, fraction: number, text: string, color: Color3?)
	bar.Fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	bar.Fill.Visible = fraction > 0
	bar.Label.Text = text
	if color then
		local gradient = bar.Fill:FindFirstChild("FillGradient")
		if gradient and gradient:IsA("UIGradient") then
			gradient.Color = ColorSequence.new(tint(color, 0.3), color)
		end
	end
end

-- Donker pilletje met een icoon links (goud, gems, trofeeën).
function LobbyArt.pill(parent: Instance, width: number, position: UDim2): (Frame, TextLabel)
	local pill = UIKit.frame(parent, "Pill", UDim2.fromOffset(width, 30), position, Color3.new(0, 0, 0))
	pill.BackgroundTransparency = 0.45
	if parent:IsA("GuiObject") then
		pill.ZIndex = parent.ZIndex + 1
	end
	UIKit.corner(pill, 8)
	UIKit.stroke(pill, 1, C.White, 0.8)
	UIKit.skin(pill, "hud", nil, 0.5)
	local value = LobbyArt.label(pill, "0", UDim2.new(1, -36, 1, 0), UDim2.fromOffset(28, 0), 17)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.ZIndex = pill.ZIndex + 2
	return pill, value
end

-- Grote knop met een tekst (UIKit.button) met vaste maat en tekstgrootte.
function LobbyArt.button(
	parent: Instance,
	text: string,
	color: Color3,
	dark: Color3,
	size: UDim2,
	position: UDim2,
	pixels: number?
): (TextButton, Frame, TextLabel)
	local button, face = UIKit.button(parent, text, color, dark)
	button.Size = size
	button.Position = position
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	if parent:IsA("GuiObject") then
		button.ZIndex = parent.ZIndex + 1
		for _, child in button:GetDescendants() do
			if child:IsA("GuiObject") then
				child.ZIndex += button.ZIndex
			end
		end
	end
	-- Let op: de schaduw van de tekst heet "TextLabelShadow"; het echte label heet "TextLabel".
	local label = face:FindFirstChild("TextLabel") :: TextLabel
	UIKit.textSize(label, pixels or 20)
	return button, face, label
end

function LobbyArt.setButtonColor(face: Frame, color: Color3)
	local skin = face:FindFirstChild("Skin")
	if skin and skin:IsA("ImageLabel") then
		skin.ImageColor3 = color
	else
		face.BackgroundColor3 = color
		local gradient = face:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = ColorSequence.new(tint(color, 0.25), color)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Kaarttegel (collectie en deck)
----------------------------------------------------------------------------------------------------

export type CardTile = {
	Root: TextButton,
	Face: Frame,
	Viewport: ViewportFrame,
	Backdrop: UIGradient,
	FrameArt: ImageLabel?,
	FaceGradient: UIGradient,
	Cost: TextLabel,
	Level: TextLabel,
	Bar: Bar,
	Arrow: TextLabel,
	NewBadge: Frame,
	Lock: Frame,
	LockText: TextLabel,
	CardId: string,
}

-- Kaart met plaatje, kosten, level en een balkje met kaarten voor de volgende upgrade.
-- `width` in pixels; de kaart zelf is 1.2x zo hoog, het balkje komt eronder.
function LobbyArt.cardTile(parent: Instance, width: number): CardTile
	local height = math.floor(width * 1.2)
	local root = Instance.new("TextButton")
	root.Name = "CardTile"
	root.Text = ""
	root.AutoButtonColor = false
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(width, height + 22)
	root.ZIndex = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2
	root.Parent = parent
	local z = root.ZIndex

	local shadow = UIKit.frame(root, "Shadow", UDim2.fromOffset(width, height), UDim2.fromOffset(0, 4), C.Ink)
	shadow.BackgroundTransparency = 0.35
	shadow.ZIndex = z
	UIKit.corner(shadow, 8)

	local face = UIKit.frame(root, "Face", UDim2.fromOffset(width, height), UDim2.fromOffset(0, 0), C.White)
	face.ZIndex = z + 1
	UIKit.corner(face, 8)
	local faceStroke = UIKit.stroke(face, UIKit.Style.Stroke)
	local faceGradient = UIKit.gradient(face, C.White, C.White)

	local backdrop = UIKit.frame(face, "Backdrop", UDim2.new(1, -8, 1, -8), UDim2.fromOffset(4, 4), C.White)
	backdrop.ZIndex = z + 2
	UIKit.corner(backdrop, 5)
	local backdropGradient = UIKit.gradient(backdrop, C.White, C.White)

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Portrait"
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromOffset(4, 2)
	viewport.Size = UDim2.new(1, -8, 0.92, 0)
	viewport.ZIndex = z + 3
	viewport.Parent = face

	local fade = UIKit.frame(face, "Fade", UDim2.new(1, -8, 0.36, -4), UDim2.new(0, 4, 0.64, 0), C.Ink)
	fade.ZIndex = z + 4
	UIKit.corner(fade, 5)
	local fadeGradient = Instance.new("UIGradient")
	fadeGradient.Rotation = 90
	fadeGradient.Transparency = NumberSequence.new(1, 0.25)
	fadeGradient.Parent = fade

	local frameArt: ImageLabel? = nil
	if UIAssets.has("frameCommon") then
		local art = UIAssets.image(face, "frameCommon", nil, 0.5)
		art.Name = "FrameArt"
		art.ZIndex = z + 5
		frameArt = art
		faceStroke.Enabled = false
	end

	-- Aura-kosten linksboven.
	local gemSize = math.floor(width * 0.3)
	local gem = UIKit.frame(root, "Gem", UDim2.fromOffset(gemSize, gemSize), UDim2.fromOffset(-4, -4), C.Aura)
	gem.ZIndex = z + 6
	if UIAssets.has("drop") then
		UIAssets.image(gem, "drop").ZIndex = z + 6
		gem.BackgroundTransparency = 1
	else
		gem.Rotation = 45
		UIKit.corner(gem, 4)
		UIKit.stroke(gem, 2)
		UIKit.gradient(gem, C.AuraLight, C.Aura, 45)
	end
	local cost = LobbyArt.label(root, "", UDim2.fromOffset(gemSize, gemSize), UDim2.fromOffset(-4, -2), gemSize * 0.55)
	cost.ZIndex = z + 7

	local level = LobbyArt.label(face, "", UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -22), 13)
	level.ZIndex = z + 7

	local bar = LobbyArt.bar(root, UDim2.new(1, -4, 0, 16), UDim2.new(0, 2, 0, height + 5), L.Blue, 11)
	bar.Root.ZIndex = z + 2
	bar.Fill.ZIndex = z + 3
	bar.Label.ZIndex = z + 5
	local arrow = LobbyArt.label(bar.Root, "▲", UDim2.fromOffset(16, 16), UDim2.new(0, -2, 0, 0), 12)
	arrow.TextColor3 = C.White
	arrow.ZIndex = z + 6
	arrow.Visible = false

	local newBadge = UIKit.frame(root, "New", UDim2.fromOffset(44, 18), UDim2.new(1, 6, 0, -6), C.White)
	newBadge.AnchorPoint = Vector2.new(1, 0)
	newBadge.ZIndex = z + 8
	newBadge.Rotation = 8
	UIKit.corner(newBadge, 5)
	UIKit.stroke(newBadge, 1.5)
	UIKit.gradient(newBadge, Color3.fromRGB(255, 120, 120), L.RedDark)
	local newText = LobbyArt.label(newBadge, "NIEUW", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 11)
	newText.ZIndex = z + 9
	newBadge.Visible = false

	-- Nog niet gevonden: donker met de arena waar je hem vindt.
	-- (Het silhouet zelf komt van setCardTile; hier alleen een strook met de arenanaam onderin.)
	local lock = UIKit.frame(root, "Locked", UDim2.new(1, -8, 0, 30), UDim2.new(0, 4, 0, height - 34), C.Ink)
	lock.BackgroundTransparency = 0.25
	lock.ZIndex = z + 8
	UIKit.corner(lock, 5)
	local lockText = LobbyArt.label(lock, "", UDim2.new(1, -6, 1, -2), UDim2.fromOffset(3, 1), 11)
	lockText.TextWrapped = true
	lockText.ZIndex = z + 9
	lock.Visible = false

	return {
		Root = root,
		Face = face,
		Viewport = viewport,
		Backdrop = backdropGradient,
		FrameArt = frameArt,
		FaceGradient = faceGradient,
		Cost = cost,
		Level = level,
		Bar = bar,
		Arrow = arrow,
		NewBadge = newBadge,
		Lock = lock,
		LockText = lockText,
		CardId = "",
	}
end

-- Naam van de arena waar je een kaart vindt (arena 0 = de startkaarten).
function LobbyArt.arenaName(index: number): string
	if index <= 0 then
		return "Trainingsdojo"
	end
	local arena = Progression.Arenas[index]
	return if arena then arena.Name else `Arena {index}`
end

-- Kan deze kaart nu een level omhoog (genoeg kaarten en goud)?
function LobbyArt.canUpgrade(cardId: string, entry: Progression.CardEntry?, gold: number): (boolean, boolean)
	local card = Cards.get(cardId)
	if not card or not entry or entry.Level >= Progression.MaxLevel then
		return false, false
	end
	local copies = Progression.copiesNeeded(card.Rarity, entry.Level) or math.huge
	local cost = Progression.goldNeeded(entry.Level) or math.huge
	local enoughCards = entry.Count >= copies
	return enoughCards and gold >= cost, enoughCards
end

-- Vult een kaarttegel. `entry` = nil betekent: nog niet gevonden.
function LobbyArt.setCardTile(tile: CardTile, cardId: string, entry: Progression.CardEntry?, isNew: boolean)
	local card = Cards.get(cardId)
	if not card then
		return
	end
	if tile.CardId ~= cardId then
		tile.CardId = cardId
		CharacterModels.showInViewport(tile.Viewport, cardId)
		local art = tile.FrameArt
		if art then
			UIAssets.apply(art, "frame" .. card.Rarity, 0.5)
		end
		tile.Cost.Text = tostring(card.Cost)
	end

	-- Nog niet gevonden: grijze kaart met een donker silhouet van het personage.
	local rarityColor = LobbyArt.RarityColors[card.Rarity] or LobbyArt.RarityColors.Common
	if entry then
		tile.FaceGradient.Color = ColorSequence.new(tint(rarityColor, 0.25), shade(rarityColor, 0.2))
		tile.Backdrop.Color = ColorSequence.new(tint(card.Color, 0.45), shade(card.Color, 0.25))
	else
		local grey = Color3.fromRGB(120, 124, 140)
		tile.FaceGradient.Color = ColorSequence.new(tint(grey, 0.2), shade(grey, 0.3))
		tile.Backdrop.Color = ColorSequence.new(Color3.fromRGB(150, 155, 172), Color3.fromRGB(96, 100, 118))
	end
	local frameArt = tile.FrameArt
	if frameArt then
		frameArt.ImageColor3 = if entry then C.White else Color3.fromRGB(150, 150, 160)
	end
	tile.Lock.Visible = entry == nil
	tile.NewBadge.Visible = isNew and entry ~= nil
	tile.Viewport.ImageColor3 = if entry then C.White else Color3.fromRGB(22, 20, 40)
	if not entry then
		tile.Level.Text = ""
		tile.LockText.Text = LobbyArt.arenaName(card.Arena)
		LobbyArt.setBar(tile.Bar, 0, "?", L.Blue)
		tile.Arrow.Visible = false
		return
	end
	tile.Level.Text = `Level {entry.Level}`
	local copies = Progression.copiesNeeded(card.Rarity, entry.Level)
	if not copies then
		LobbyArt.setBar(tile.Bar, 1, "MAX", C.Gold)
		tile.Arrow.Visible = false
		return
	end
	local ready = entry.Count >= copies
	LobbyArt.setBar(tile.Bar, entry.Count / copies, `{entry.Count}/{copies}`, if ready then C.Green else L.Blue)
	tile.Arrow.Visible = ready
end

----------------------------------------------------------------------------------------------------
-- Pop-up
----------------------------------------------------------------------------------------------------

export type Popup = { Root: TextButton, Panel: Frame, Body: Frame, Title: TextLabel, Close: TextButton }

-- Donker scherm met een paneel in het midden, een titelbalk en een sluitknop.
local currentPopup: Instance? = nil

function LobbyArt.popup(parent: Instance, title: string, width: number, height: number, color: Color3?): Popup
	-- Maar één popup tegelijk: een nieuwe vervangt de vorige.
	if currentPopup and currentPopup.Parent then
		currentPopup:Destroy()
	end
	-- De achtergrond is een knop: zo vangt hij alle tikken op (een Frame met
	-- Active laat tikken op knoppen eronder soms door) en tikken naast het
	-- paneel sluit de popup.
	local root = Instance.new("TextButton")
	root.Name = "Popup"
	root.Text = ""
	root.AutoButtonColor = false
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 0.45
	root.ZIndex = 50
	root.Parent = parent
	currentPopup = root
	local panel = UIKit.plate(
		root,
		"Panel",
		UDim2.fromOffset(width, height),
		UDim2.fromScale(0.5, 0.5),
		color or Color3.fromRGB(70, 110, 200)
	)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.ZIndex = 51
	for _, child in panel:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex = 51
		end
	end
	-- Onzichtbare knop onder de inhoud: tikken op het paneel zelf sluit niets.
	local blocker = Instance.new("TextButton")
	blocker.Name = "Blocker"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.BackgroundTransparency = 1
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 51
	blocker.Parent = panel
	local header = UIKit.frame(panel, "Header", UDim2.new(1, -12, 0, 40), UDim2.fromOffset(6, 6), C.Ink)
	header.BackgroundTransparency = 0.6
	header.ZIndex = 52
	UIKit.corner(header, 6)
	local titleLabel = LobbyArt.label(header, title, UDim2.new(1, -60, 1, 0), UDim2.fromOffset(12, 0), 20, 2)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.ZIndex = 54

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Text = ""
	close.AutoButtonColor = false
	close.Size = UDim2.fromOffset(34, 34)
	close.Position = UDim2.new(1, -4, 0, 3)
	close.AnchorPoint = Vector2.new(1, 0)
	close.BackgroundColor3 = C.White
	close.ZIndex = 55
	close.Parent = header
	UIKit.corner(close, 6)
	UIKit.stroke(close, 2)
	UIKit.gradient(close, Color3.fromRGB(255, 120, 120), L.RedDark)
	local x = LobbyArt.label(close, "X", UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), 18, 2)
	x.ZIndex = 56

	local body = UIKit.frame(panel, "Body", UDim2.new(1, -16, 1, -58), UDim2.fromOffset(8, 50))
	body.ZIndex = 52

	local function dismiss()
		if currentPopup == root then
			currentPopup = nil
		end
		root:Destroy()
	end
	close.Activated:Connect(dismiss)
	root.Activated:Connect(dismiss)
	UIKit.pop(panel, 0.6, 0.3)
	return { Root = root, Panel = panel, Body = body, Title = titleLabel, Close = close }
end

return LobbyArt
