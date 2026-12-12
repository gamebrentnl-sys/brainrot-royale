--!strict
-- Kaartdetail-popup in de stijl van de goedgekeurde mockup (Supercell-achtig, net als lobby v4):
-- donkere achtergrond met vignet, bol paneel, titelplaat en kaartrand in de kleur van de zeldzaamheid,
-- zeldzaamheidsbadge met ster, stralen achter de kaart, stats in verzonken vakjes met een gekleurd
-- icoon, en bolle knoppen (blauw GEBRUIK, goud UPGRADE met munt). Alles in code via Chunky, dus
-- zonder nieuwe uploads.
--
-- Maten zijn mockup-pixels (1080 breed), net als HomeScreen. De popup hangt in de kolom van de lobby
-- (boven de boven- en onderbalk, onder de meldingen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Chunky = require(script.Parent.Chunky)
local Hud = require(script.Parent.Hud)
local LobbyArt = require(script.Parent.LobbyArt)
local UIKit = require(script.Parent.UIKit)
local Progression = require(ReplicatedStorage.Shared.Progression)

local CardPopup = {}

local W = 1080
local rgb = Color3.fromRGB
local INK = Chunky.Ink

export type Info = {
	CardId: string,
	Name: string,
	Rarity: string,
	RarityName: string,
	TypeName: string,
	Description: string,
	Owned: boolean,
	Entry: Progression.CardEntry?,
	LevelText: string, -- "Level 3" of "Te vinden in ..."
	InDeck: boolean,
	Favorite: boolean,
	Rows: { { string } }, -- { naam, waarde, extra bij upgrade }
	CardsHave: number,
	CardsNeed: number?, -- nil = hoogste level
	GoldCost: number?,
	CanUpgrade: boolean,
	EnoughCards: boolean,
	onUse: () -> (),
	onUpgrade: () -> (),
	onFavorite: () -> (),
}

-- Kleuren per zeldzaamheid (dezelfde tinten als LobbyArt.RarityColors).
local RARITY: { [string]: Chunky.Palette } = {
	Common = {
		Top = rgb(240, 244, 251),
		Mid = rgb(201, 210, 229),
		Low = rgb(166, 177, 203),
		Bottom = rgb(132, 144, 174),
		Ink = INK,
	},
	Rare = {
		Top = rgb(255, 218, 156),
		Mid = rgb(255, 172, 82),
		Low = rgb(242, 136, 38),
		Bottom = rgb(212, 108, 24),
		Ink = INK,
	},
	Epic = {
		Top = rgb(238, 182, 255),
		Mid = rgb(200, 112, 255),
		Low = rgb(168, 76, 234),
		Bottom = rgb(138, 51, 204),
		Ink = INK,
	},
	Legendary = {
		Top = rgb(206, 252, 255),
		Mid = rgb(146, 234, 255),
		Low = rgb(108, 204, 250),
		Bottom = rgb(84, 170, 236),
		Ink = INK,
	},
}

-- Het grote paneel: diep paars, zonder harde glanslijn (te groot vlak daarvoor).
local BODY: Chunky.Palette = {
	Top = rgb(92, 65, 178),
	Mid = rgb(72, 51, 150),
	Low = rgb(70, 50, 147),
	Bottom = rgb(52, 37, 120),
	Ink = INK,
	RimAlpha = 0.72,
}

-- Icoon (teken + kleur) per stat.
type StatIcon = { Glyph: string, Palette: Chunky.Palette }
local STAT_ICONS: { [string]: StatIcon } = {
	Kosten = { Glyph = "", Palette = Chunky.Palettes.Pink },
	Levens = { Glyph = "♥", Palette = Chunky.Palettes.Red },
	Schade = { Glyph = "✸", Palette = Chunky.Palettes.Gold },
	["Schade (gebied)"] = { Glyph = "✸", Palette = Chunky.Palettes.Gold },
	Torenschade = { Glyph = "♜", Palette = Chunky.Palettes.Gold },
	Doelwit = { Glyph = "◎", Palette = Chunky.Palettes.Green },
	Bereik = { Glyph = "↔", Palette = Chunky.Palettes.Blue },
	["Aanval elke"] = { Glyph = "↻", Palette = Chunky.Palettes.Slot },
	Aantal = { Glyph = "×", Palette = Chunky.Palettes.Teal },
	Maakt = { Glyph = "+", Palette = Chunky.Palettes.Teal },
	["Roept op"] = { Glyph = "+", Palette = Chunky.Palettes.Teal },
	Snelheid = { Glyph = "»", Palette = Chunky.Palettes.Teal },
	["Blijft staan"] = { Glyph = "◷", Palette = Chunky.Palettes.Steel },
	Bevriest = { Glyph = "❄", Palette = Chunky.Palettes.Blue },
	Verdooft = { Glyph = "✦", Palette = Chunky.Palettes.Gold },
	Gebied = { Glyph = "◉", Palette = Chunky.Palettes.Pink },
}

local current: Frame? = nil

---------------------------------------------------------------------------
-- Kleine hulpjes
---------------------------------------------------------------------------

-- Gewone TextLabel waarvan de lettergrootte en rand meeschalen met Hud.scale (voor lange tekst en tekens
-- die niet in de letter-atlas staan).
local scaledLabels: { [TextLabel]: { number } } = setmetatable({}, { __mode = "k" }) :: any

Hud.ScaleChanged:Connect(function(s: number)
	for label, sizes in scaledLabels do
		label.TextSize = sizes[1] * s
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Thickness = sizes[2] * s
		end
	end
end)

local function label(
	parent: Instance,
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	font: Enum.Font,
	color: Color3,
	stroke: number?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = font
	l.TextColor3 = color
	l.TextSize = size * Hud.scale
	l.ZIndex = 6
	Hud.place(l, parent, x, y, w, h)
	if stroke and stroke > 0 then
		local s = Instance.new("UIStroke")
		s.Thickness = stroke * Hud.scale
		s.Color = INK
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = l
	end
	scaledLabels[l] = { size, stroke or 0 }
	return l
end

local function text(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	size: number,
	opts: Hud.TextOptions?
): Hud.Text
	local t = Hud.text(parent, value, x, y, size, opts)
	t.Frame.ZIndex = 6
	return t
end

-- Onzichtbare knop over een bol paneel, met een kleine indruk-animatie.
local function hit(panel: Chunky.Panel, onTap: () -> ()): TextButton
	local root = panel.Root
	local b = Instance.new("TextButton")
	b.Name = "Hit"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Size = UDim2.fromScale(1, 1)
	b.ZIndex = 20
	b.Parent = root
	local scale = UIKit.scale(root)
	b.MouseButton1Down:Connect(function()
		scale.Scale = 0.94
	end)
	local function release()
		scale.Scale = 1
	end
	b.MouseButton1Up:Connect(release)
	b.MouseLeave:Connect(release)
	b.Activated:Connect(function()
		release()
		onTap()
	end)
	return b
end

local function glowImage(
	parent: Instance,
	piece: string,
	cx: number,
	cy: number,
	size: number,
	color: Color3,
	t: number
): ImageLabel
	local img = Hud.image(parent, piece, cx - size / 2, cy - size / 2, size, size)
	img.ImageColor3 = color
	img.ImageTransparency = t
	img.ZIndex = 1
	return img
end

---------------------------------------------------------------------------
-- Openen / sluiten
---------------------------------------------------------------------------

function CardPopup.close()
	local c = current
	current = nil
	if c then
		c:Destroy()
	end
end

function CardPopup.isOpen(): boolean
	return current ~= nil and current.Parent ~= nil
end

function CardPopup.open(column: Instance, info: Info)
	CardPopup.close()
	local rarityPalette = RARITY[info.Rarity] or RARITY.Common
	local rarityColor = LobbyArt.RarityColors[info.Rarity] or LobbyArt.RarityColors.Common

	-- Maten van boven naar onder.
	local rows = info.Rows
	local statRows = math.ceil(#rows / 2)
	local PANEL_X, PANEL_W = 40, 1000
	local panelTop = 56
	local plateY, plateH = panelTop + 20, 136
	local badgeY = plateY + plateH - 26
	local cardTop = badgeY + 104
	local CARD_X, CARD_W, CARD_H = 92, 318, 382
	local barY = cardTop + CARD_H + 30
	local statsTop = barY + 92
	local STAT_H, STAT_GAP = 118, 18
	local statsH = statRows * (STAT_H + STAT_GAP) - STAT_GAP
	local actionsTop = statsTop + statsH + 42
	local actionsH = if info.Owned then 150 else 120
	local panelH = actionsTop + actionsH + 44 - panelTop
	local H = panelTop + panelH + 40

	-- Laag in de kolom: donker scherm (tik = sluiten) met een vignet.
	local layer = Instance.new("Frame")
	layer.Name = "CardPopup"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 9
	layer.Parent = column
	current = layer

	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = rgb(8, 5, 26)
	dim.BackgroundTransparency = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 1
	dim:SetAttribute("ClickSound", "None")
	dim.Parent = layer
	local vignette = Instance.new("UIGradient")
	vignette.Rotation = 90
	vignette.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.5, 0.36),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	vignette.Parent = dim
	dim.Activated:Connect(CardPopup.close)

	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.AnchorPoint = Vector2.new(0.5, 0.5)
	c.Position = UDim2.fromScale(0.5, 0.5)
	c.Size = UDim2.fromScale(1, 1)
	c.ZIndex = 2
	Hud.setDesign(c, W, H)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = W / H
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = c
	c.Parent = layer

	-- Paneel zelf. Een onzichtbare knop eronder vangt tikken op, zodat tikken op het paneel niets sluit.
	local panel = Chunky.panel(
		c,
		"Panel",
		PANEL_X,
		panelTop,
		PANEL_W,
		panelH,
		BODY,
		{ Radius = 58, Border = 8, Lip = 20, Rim = 5, Gloss = false }
	)
	local blocker = Instance.new("TextButton")
	blocker.Name = "Blocker"
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.BackgroundTransparency = 1
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.ZIndex = 0
	blocker:SetAttribute("ClickSound", "None")
	blocker.Parent = panel.Root

	-- Titelplaat in de kleur van de zeldzaamheid.
	Chunky.panel(
		c,
		"TitlePlate",
		PANEL_X + 22,
		plateY,
		PANEL_W - 44,
		plateH,
		rarityPalette,
		{ Radius = 42, Border = 7, Lip = 10, Rim = 4, Shadow = false }
	)
	text(
		c,
		info.Name,
		W / 2,
		plateY + (plateH - 10) / 2 - 31,
		64,
		{ Align = 0.5, Color = rgb(255, 255, 255), Ink = INK }
	)

	-- Sluitknop: rode bolle knop die over de hoek steekt.
	local close = Chunky.panel(
		c,
		"Close",
		PANEL_X + PANEL_W - 104,
		panelTop - 40,
		122,
		122,
		Chunky.Palettes.Red,
		{ Radius = 34, Border = 7, Lip = 12, Rim = 4, Shadow = false }
	)
	text(close.Root, "X", 61, 30, 60, { Align = 0.5, Color = rgb(255, 255, 255), Ink = Chunky.InkRed })
	hit(close, CardPopup.close)

	-- Zeldzaamheidsbadge met ster, half over de onderkant van de titelplaat.
	local rarityText = string.upper(info.RarityName)
	local badgeW = 120 + utf8.len(rarityText) :: number * 26
	local badge = Chunky.panel(
		c,
		"Rarity",
		W / 2 - badgeW / 2,
		badgeY,
		badgeW,
		66,
		rarityPalette,
		{ Radius = 33, Border = 5, Lip = 7, Rim = 3, Shadow = false }
	)
	label(badge.Root, "★", 16, 4, 52, 54, 44, Enum.Font.GothamBlack, rgb(255, 255, 255), 3)
	text(badge.Root, rarityText, 74, 15, 36, { Color = rgb(255, 255, 255), Ink = INK })

	-- Kaart met stralen en gloed in de kleur van de zeldzaamheid, en een bolle rand eromheen.
	local cardCx, cardCy = CARD_X + CARD_W / 2, cardTop + CARD_H / 2
	local rays = glowImage(c, "rays", cardCx, cardCy, 640, rarityColor, 0.45)
	glowImage(c, "glow", cardCx, cardCy, 560, rarityColor, 0.35)
	local spin = RunService.RenderStepped:Connect(function(dt: number)
		rays.Rotation = (rays.Rotation + dt * 18) % 360
	end)
	layer.Destroying:Connect(function()
		spin:Disconnect()
	end)
	Chunky.panel(
		c,
		"CardRim",
		CARD_X - 18,
		cardTop - 18,
		CARD_W + 36,
		CARD_H + 36,
		rarityPalette,
		{ Radius = 34, Border = 7, Lip = 12, Rim = 4, Shadow = true, Gloss = false }
	)

	-- De kaarttegel van de collectie (3D-plaatje, kosten, level) op het 420-brede canvas, meegeschaald.
	local TILE_W = 130
	local holder = Hud.frame(c, "CardHolder", CARD_X, cardTop, CARD_W, CARD_H)
	holder.ZIndex = 3
	local tileCanvas = Instance.new("Frame")
	tileCanvas.Name = "TileCanvas"
	tileCanvas.BackgroundTransparency = 1
	tileCanvas.Size = UDim2.fromOffset(TILE_W, math.floor(TILE_W * 1.2))
	tileCanvas.ZIndex = 3
	tileCanvas.Parent = holder
	local tileScale = Instance.new("UIScale")
	tileScale.Parent = tileCanvas
	local function fitTile()
		tileScale.Scale = Hud.scale * CARD_W / TILE_W
	end
	fitTile()
	local scaleConn = Hud.ScaleChanged:Connect(fitTile)
	layer.Destroying:Connect(function()
		scaleConn:Disconnect()
	end)
	local tile = LobbyArt.cardTile(tileCanvas, TILE_W)
	tile.Root.Active = false
	LobbyArt.setCardTile(tile, info.CardId, info.Entry, false)
	tile.Bar.Root.Visible = false
	tile.Arrow.Visible = false
	tile.NewBadge.Visible = false

	-- Favoriet-ster rechtsboven op de kaart.
	if info.Owned then
		local favPalette = if info.Favorite then Chunky.Palettes.Gold else Chunky.Palettes.Plate
		local fav = Chunky.panel(
			c,
			"Favorite",
			CARD_X + CARD_W - 50,
			cardTop - 46,
			96,
			96,
			favPalette,
			{ Radius = 48, Border = 6, Lip = 8, Rim = 3, Shadow = false }
		)
		label(
			fav.Root,
			"★",
			0,
			4,
			96,
			80,
			56,
			Enum.Font.GothamBlack,
			if info.Favorite then rgb(255, 255, 255) else rgb(170, 166, 214),
			3
		)
		hit(fav, info.onFavorite)
	end

	-- Kaartenbalk onder de kaart.
	local barInner = Chunky.well(c, "CardsBar", CARD_X - 10, barY, CARD_W + 20, 62, { Radius = 31, Border = 5 })
	if info.Owned then
		local need = info.CardsNeed
		local ready = need ~= nil and info.CardsHave >= need
		local fill = Chunky.bar(barInner, if ready then Chunky.Palettes.Green else Chunky.Palettes.Blue)
		Chunky.setBar(fill, if need then info.CardsHave / need else 1)
		local barText = if need then `{info.CardsHave}/{need}` else "MAX"
		text(c, barText, CARD_X + CARD_W / 2, barY + 14, 38, { Align = 0.5, Color = rgb(255, 255, 255), Ink = INK })
	else
		text(
			c,
			"Nog niet gevonden",
			CARD_X + CARD_W / 2,
			barY + 17,
			30,
			{ Align = 0.5, Color = rgb(190, 196, 230), Ink = INK }
		)
	end

	-- Rechts: soort en status als chips, dan de beschrijving in een verzonken vak.
	local RIGHT_X = CARD_X + CARD_W + 66
	local RIGHT_W = PANEL_X + PANEL_W - 40 - RIGHT_X
	local chipX = RIGHT_X
	local function chip(value: string, color: Color3)
		local t = 30
		local w = 52 + utf8.len(value) :: number * 17
		Chunky.well(c, "Chip", chipX, cardTop - 6, w, 62, { Radius = 31, Border = 4 })
		text(c, value, chipX + w / 2, cardTop + 10, t, { Align = 0.5, Color = color, Ink = INK })
		chipX += w + 14
	end
	chip(info.TypeName, rgb(185, 198, 255))
	if info.InDeck then
		chip("In je deck", rgb(255, 226, 122))
	end
	-- Level naast de kaartenbalk.
	local levelSize = if info.Owned then 44 else 32
	text(
		c,
		info.LevelText,
		RIGHT_X + 6,
		barY + (62 - levelSize) / 2 + 2,
		levelSize,
		{ Color = rgb(255, 255, 255), Ink = INK }
	)
	local descY = cardTop + 82
	local descH = cardTop + CARD_H - descY
	Chunky.well(c, "Description", RIGHT_X, descY, RIGHT_W, descH, { Radius = 30, Border = 5 })
	local desc = label(
		c,
		info.Description,
		RIGHT_X + 26,
		descY + 22,
		RIGHT_W - 52,
		descH - 40,
		36,
		Enum.Font.FredokaOne,
		rgb(230, 233, 255),
		0
	)
	desc.TextWrapped = true
	desc.TextXAlignment = Enum.TextXAlignment.Left
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.LineHeight = 1.05

	-- Stats in twee kolommen; een losse laatste stat krijgt de hele breedte.
	local STAT_X, STAT_W, COL_GAP = PANEL_X + 40, (PANEL_W - 80 - 20) / 2, 20
	for i, row in rows do
		local colIndex = (i - 1) % 2
		local rowIndex = math.floor((i - 1) / 2)
		local x = STAT_X + colIndex * (STAT_W + COL_GAP)
		local y = statsTop + rowIndex * (STAT_H + STAT_GAP)
		local w = if i == #rows and colIndex == 0 then STAT_W * 2 + COL_GAP else STAT_W
		Chunky.well(c, "Stat", x, y, w, STAT_H, { Radius = 30, Border = 5 })
		local icon = STAT_ICONS[row[1]] or { Glyph = "•", Palette = Chunky.Palettes.Steel }
		local ix, iy = x + 18, y + (STAT_H - 78) / 2 - 3
		if row[1] == "Kosten" then
			Hud.image(c, "drop", ix + 6, iy - 4, 68, 79).ZIndex = 6
		else
			local circle = Chunky.panel(
				c,
				"StatIcon",
				ix,
				iy,
				78,
				78,
				icon.Palette,
				{ Radius = 39, Border = 5, Lip = 5, Rim = 3, Shadow = false }
			)
			label(circle.Root, icon.Glyph, 0, 2, 78, 70, 42, Enum.Font.GothamBlack, rgb(255, 255, 255), 3)
		end
		local tx = ix + 100
		text(c, row[1], tx, y + 16, 28, { Color = rgb(159, 176, 255), Ink = INK })
		-- Lange waarden (bv. "2x Mini-ninja") iets kleiner, zodat ze in het vakje passen.
		local chars = utf8.len(row[2]) or #row[2]
		local size = if w > STAT_W or chars <= 11 then 46 elseif chars <= 15 then 38 else 31
		local value = text(c, row[2], tx, y + 54 + (46 - size) * 0.6, size, { Color = rgb(255, 255, 255), Ink = INK })
		if row[3] ~= "" and info.Owned then
			text(c, row[3], tx + value.Width + 14, y + 64, 34, { Color = rgb(109, 255, 122), Ink = Chunky.InkGreen })
		end
	end

	-- Knoppen (of een hint als je de kaart nog niet hebt).
	if not info.Owned then
		local hint = label(
			c,
			"Win gevechten en open kisten om deze kaart te vinden!",
			PANEL_X + 50,
			actionsTop,
			PANEL_W - 100,
			actionsH,
			38,
			Enum.Font.FredokaOne,
			rgb(255, 226, 122),
			3
		)
		hint.TextWrapped = true
	else
		local BTN_H = 140
		local useW, upW = 420, 460
		local gap = 40
		local total = (if info.InDeck then 0 else useW + gap) + upW
		local x = W / 2 - total / 2
		if not info.InDeck then
			local use = Chunky.panel(
				c,
				"Use",
				x,
				actionsTop,
				useW,
				BTN_H,
				Chunky.Palettes.Blue,
				{ Radius = 46, Border = 7, Lip = 14, Rim = 4 }
			)
			text(use.Root, "GEBRUIK", useW / 2, 40, 60, { Align = 0.5, Color = rgb(255, 255, 255), Ink = INK })
			hit(use, info.onUse)
			x += useW + gap
		end
		if info.GoldCost then
			local ready = info.EnoughCards
			local palette = if ready then Chunky.Palettes.Gold else Chunky.Palettes.Steel
			local up = Chunky.panel(
				c,
				"Upgrade",
				x,
				actionsTop,
				upW,
				BTN_H,
				palette,
				{ Radius = 46, Border = 7, Lip = 14, Rim = 4 }
			)
			local ink = if ready then Chunky.InkGold else INK
			if ready then
				text(up.Root, "UPGRADE", upW / 2, 22, 50, { Align = 0.5, Color = rgb(255, 255, 255), Ink = ink })
				local costText = tostring(info.GoldCost)
				local costColor = if info.CanUpgrade then rgb(255, 255, 255) else rgb(255, 120, 110)
				local cost =
					text(up.Root, costText, upW / 2 + 26, 78, 40, { Align = 0.5, Color = costColor, Ink = ink })
				Hud.image(up.Root, "coin", upW / 2 + 26 - cost.Width / 2 - 56, 74, 46, 46).ZIndex = 6
			else
				local missing = math.max(1, (info.CardsNeed or 0) - info.CardsHave)
				local word = if missing == 1 then "KAART" else "KAARTEN"
				text(
					up.Root,
					`NOG {missing} {word}`,
					upW / 2,
					44,
					44,
					{ Align = 0.5, Color = rgb(255, 255, 255), Ink = ink }
				)
			end
			hit(up, info.onUpgrade)
		else
			text(
				c,
				"Hoogste level!",
				x + upW / 2,
				actionsTop + 44,
				54,
				{ Align = 0.5, Color = rgb(255, 214, 90), Ink = Chunky.InkGold }
			)
		end
	end

	UIKit.pop(c, 0.75, 0.28)
end

return CardPopup
