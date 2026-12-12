--!strict
-- Bolle knoppen en panelen in code, zoals de goedgekeurde lobby-mockup v3 (Supercell-stijl):
-- donkere inktrand, lichte binnenrand, harde glanslijn halverwege, glans bovenin, dikke onderrand
-- en een zachte schaduw. Er zijn geen plaatjes voor nodig, dus ook geen uploads.
--
-- Alle maten zijn mockup-pixels (scherm 1080 breed), net als in Hud.luau. Hoekrondingen schalen we
-- zelf mee met Hud.scale (UICorner werkt in schermpixels).

local Hud = require(script.Parent.Hud)

local Chunky = {}

local rgb = Color3.fromRGB

export type Palette = {
	Top: Color3, -- bovenkant van het vlak
	Mid: Color3, -- net boven de glanslijn
	Low: Color3, -- net onder de glanslijn
	Bottom: Color3, -- onderkant
	Ink: Color3, -- rand en onderrand
	Rim: Color3?, -- binnenrand (standaard wit, half doorzichtig)
	RimAlpha: number?, -- 0 = dicht, 1 = onzichtbaar
}

Chunky.Ink = rgb(18, 13, 46)
Chunky.InkGold = rgb(58, 26, 4)
Chunky.InkGreen = rgb(14, 58, 10)
Chunky.InkRed = rgb(61, 10, 10)

Chunky.Palettes = {
	Blue = {
		Top = rgb(127, 176, 255),
		Mid = rgb(83, 132, 242),
		Low = rgb(61, 102, 214),
		Bottom = rgb(50, 83, 184),
		Ink = Chunky.Ink,
	},
	Pink = {
		Top = rgb(255, 168, 214),
		Mid = rgb(240, 111, 178),
		Low = rgb(217, 82, 154),
		Bottom = rgb(189, 63, 132),
		Ink = Chunky.Ink,
	},
	Teal = {
		Top = rgb(122, 240, 218),
		Mid = rgb(53, 198, 172),
		Low = rgb(34, 168, 144),
		Bottom = rgb(26, 140, 120),
		Ink = Chunky.Ink,
	},
	Gold = {
		Top = rgb(255, 235, 143),
		Mid = rgb(255, 208, 74),
		Low = rgb(248, 168, 28),
		Bottom = rgb(238, 146, 20),
		Ink = Chunky.InkGold,
		Rim = rgb(255, 250, 210),
		RimAlpha = 0.25,
	},
	Steel = {
		Top = rgb(196, 207, 238),
		Mid = rgb(151, 165, 210),
		Low = rgb(124, 139, 189),
		Bottom = rgb(104, 120, 168),
		Ink = Chunky.Ink,
	},
	Plate = {
		Top = rgb(77, 99, 201),
		Mid = rgb(60, 80, 179),
		Low = rgb(51, 68, 158),
		Bottom = rgb(43, 58, 138),
		Ink = Chunky.Ink,
		RimAlpha = 0.82,
	},
	Royal = {
		Top = rgb(90, 63, 174),
		Mid = rgb(74, 51, 150),
		Low = rgb(63, 42, 131),
		Bottom = rgb(53, 34, 112),
		Ink = Chunky.Ink,
		Rim = rgb(232, 180, 58),
		RimAlpha = 0,
	},
	Slot = {
		Top = rgb(125, 147, 240),
		Mid = rgb(90, 114, 224),
		Low = rgb(74, 95, 202),
		Bottom = rgb(61, 79, 174),
		Ink = Chunky.Ink,
	},
	Green = {
		Top = rgb(156, 245, 106),
		Mid = rgb(111, 217, 74),
		Low = rgb(69, 184, 45),
		Bottom = rgb(58, 163, 38),
		Ink = Chunky.InkGreen,
	},
	Red = {
		Top = rgb(255, 122, 122),
		Mid = rgb(240, 72, 72),
		Low = rgb(216, 36, 52),
		Bottom = rgb(192, 28, 44),
		Ink = Chunky.Ink,
	},
} :: { [string]: Palette }

-- Verlopen voor tekst (Hud.text Gradient).
Chunky.TextGold = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 255, 255)),
	ColorSequenceKeypoint.new(0.46, rgb(255, 255, 255)),
	ColorSequenceKeypoint.new(0.54, rgb(255, 233, 166)),
	ColorSequenceKeypoint.new(1, rgb(255, 211, 106)),
})
Chunky.TextPeach = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 255, 255)),
	ColorSequenceKeypoint.new(0.46, rgb(255, 255, 255)),
	ColorSequenceKeypoint.new(0.54, rgb(255, 224, 200)),
	ColorSequenceKeypoint.new(1, rgb(255, 198, 160)),
})
Chunky.TextMint = ColorSequence.new(rgb(255, 255, 255), rgb(226, 255, 208))

---------------------------------------------------------------------------
-- Rondingen die meeschalen
---------------------------------------------------------------------------

local corners: { [UICorner]: number } = setmetatable({}, { __mode = "k" }) :: any

Hud.ScaleChanged:Connect(function(s: number)
	for c, r in corners do
		c.CornerRadius = UDim.new(0, r * s)
	end
end)

function Chunky.corner(object: GuiObject, radius: number): UICorner
	local c = Instance.new("UICorner")
	corners[c] = radius
	c.CornerRadius = UDim.new(0, radius * Hud.scale)
	c.Parent = object
	return c
end

-- Effen vlak op (x, y, w, h) in mockup-pixels.
function Chunky.fill(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	transparency: number?
): Frame
	local f = Hud.frame(parent, name, x, y, w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	return f
end

-- Verloop van boven naar onder met een harde glanslijn halverwege.
function Chunky.split(object: GuiObject, palette: Palette, at: number?)
	local mid = at or 0.5
	object.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, palette.Top),
		ColorSequenceKeypoint.new(mid - 0.01, palette.Mid),
		ColorSequenceKeypoint.new(mid + 0.01, palette.Low),
		ColorSequenceKeypoint.new(1, palette.Bottom),
	})
	g.Parent = object
end

---------------------------------------------------------------------------
-- Bol paneel / knop
---------------------------------------------------------------------------

export type PanelOptions = {
	Radius: number?, -- hoekronding (standaard 28)
	Border: number?, -- inktrand (standaard 6)
	Lip: number?, -- dikke onderrand (standaard 8)
	Rim: number?, -- lichte binnenrand (standaard 4)
	Shadow: boolean?, -- zachte schaduw eronder (standaard aan)
	Gloss: boolean?, -- glans bovenin (standaard aan)
}

export type Panel = {
	Root: Frame, -- alles samen
	Face: Frame, -- het gekleurde vlak (voor de kleur later wisselen)
	Gradient: UIGradient,
	Rim: Frame,
	Gloss: Frame?,
}

-- Tekent een bol paneel van (x, y) met maat (w, h). De onderrand komt eronder (y + h .. y + h + lip).
function Chunky.panel(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	palette: Palette,
	o: PanelOptions?
): Panel
	local opts: PanelOptions = o or {}
	local r = opts.Radius or 28
	local b = opts.Border or 6
	local lip = opts.Lip or 8
	local rimW = opts.Rim or 4
	local root = Hud.frame(parent, name, x, y, w, h)

	if opts.Shadow ~= false then
		local shadow = Chunky.fill(root, "Shadow", 6, lip + 8, w - 12, h, Color3.new(0, 0, 0), 0.6)
		Chunky.corner(shadow, r)
	end
	if lip > 0 then
		local lipFrame = Chunky.fill(root, "Lip", 0, lip, w, h, palette.Ink)
		Chunky.corner(lipFrame, r)
	end
	local body = Chunky.fill(root, "Body", 0, 0, w, h, palette.Ink)
	Chunky.corner(body, r)
	local rim = Chunky.fill(
		body,
		"Rim",
		b,
		b,
		w - b * 2,
		h - b * 2,
		palette.Rim or Color3.new(1, 1, 1),
		palette.RimAlpha or 0.6
	)
	Chunky.corner(rim, math.max(2, r - b))
	local inset = b + rimW
	local face = Chunky.fill(body, "Face", inset, inset, w - inset * 2, h - inset * 2, Color3.new(1, 1, 1))
	Chunky.corner(face, math.max(2, r - inset))
	Chunky.split(face, palette)
	-- Onderste rand van het vlak iets donkerder (licht valt van boven).
	local shade = Chunky.fill(
		face,
		"Shade",
		0,
		(h - inset * 2) * 0.84,
		w - inset * 2,
		(h - inset * 2) * 0.16,
		Color3.new(0, 0, 0),
		0.82
	)
	Chunky.corner(shade, math.max(2, r - inset))

	local gloss: Frame? = nil
	if opts.Gloss ~= false then
		local fw, fh = w - inset * 2, h - inset * 2
		local pad = math.max(4, fw * 0.025)
		local g = Chunky.fill(face, "Gloss", pad, pad * 0.8, fw - pad * 2, fh * 0.4, Color3.new(1, 1, 1))
		Chunky.corner(g, math.max(2, r - inset - pad * 0.5))
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new(0.45, 0.88)
		fade.Parent = g
		gloss = g
	end
	return {
		Root = root,
		Face = face,
		Gradient = face:FindFirstChildOfClass("UIGradient") :: UIGradient,
		Rim = rim,
		Gloss = gloss,
	}
end

-- Andere kleur op een bestaand paneel (bv. kistvak dat van "op slot" naar "klaar" gaat).
function Chunky.recolor(panel: Panel, palette: Palette)
	panel.Gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, palette.Top),
		ColorSequenceKeypoint.new(0.49, palette.Mid),
		ColorSequenceKeypoint.new(0.51, palette.Low),
		ColorSequenceKeypoint.new(1, palette.Bottom),
	})
	panel.Rim.BackgroundColor3 = palette.Rim or Color3.new(1, 1, 1)
	panel.Rim.BackgroundTransparency = palette.RimAlpha or 0.6
	for _, part in { "Body", "Lip" } do
		local f = panel.Root:FindFirstChild(part, true)
		if f and f:IsA("Frame") then
			f.BackgroundColor3 = palette.Ink
		end
	end
end

---------------------------------------------------------------------------
-- Verzonken vlak (balken, geld-pillen, kistenbak)
---------------------------------------------------------------------------

export type WellOptions = {
	Radius: number?,
	Border: number?,
	Color: Color3?, -- binnenkant
	Rim: Color3?, -- optionele gekleurde binnenrand (bv. goud bij de kistenbak)
}

-- Donker, verzonken vlak met een schaduw bovenin en een dun lichtrandje onderaan.
-- Geeft de binnenkant terug (daar komt de inhoud in) en het hele vlak (voor ZIndex / Visible).
function Chunky.well(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	o: WellOptions?
): (Frame, Frame)
	local opts: WellOptions = o or {}
	local r = opts.Radius or math.min(h / 2, 28)
	local b = opts.Border or 5
	local root = Hud.frame(parent, name, x, y, w, h)
	local light = Chunky.fill(root, "Light", 0, 3, w, h, Color3.fromRGB(190, 170, 255), 0.84)
	Chunky.corner(light, r)
	local body = Chunky.fill(root, "Body", 0, 0, w, h, Color3.fromRGB(5, 3, 15))
	Chunky.corner(body, r)
	local inset = b
	if opts.Rim then
		local rim = Chunky.fill(body, "Rim", b, b, w - b * 2, h - b * 2, opts.Rim, 0.3)
		Chunky.corner(rim, math.max(2, r - b))
		inset = b + 4
	end
	local inner = Chunky.fill(body, "Inner", inset, inset, w - inset * 2, h - inset * 2, Color3.new(1, 1, 1))
	Chunky.corner(inner, math.max(2, r - inset))
	local base = opts.Color or Color3.fromRGB(14, 9, 40)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(base:Lerp(Color3.new(0, 0, 0), 0.45), base)
	g.Parent = inner
	-- Schaduw bovenin: alsof het vlak in de knop is gedrukt.
	local top = Chunky.fill(inner, "TopShadow", 0, 0, w - inset * 2, math.min(h * 0.45, 24), Color3.new(0, 0, 0))
	Chunky.corner(top, math.max(2, r - inset))
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.35, 1)
	fade.Parent = top
	return inner, root
end

-- Gekleurde vulling in een verzonken balk. Zet de breedte met Chunky.setBar.
function Chunky.bar(inner: Frame, palette: Palette): Frame
	local w = inner:GetAttribute("DW") :: number
	local h = inner:GetAttribute("DH") :: number
	local fill = Chunky.fill(inner, "Fill", 0, 0, w, h, Color3.new(1, 1, 1))
	fill.ZIndex = inner.ZIndex
	Chunky.corner(fill, h / 2)
	Chunky.split(fill, palette)
	local shine = Chunky.fill(fill, "Shine", w * 0.02, h * 0.14, w * 0.96, h * 0.2, Color3.new(1, 1, 1), 0.55)
	Chunky.corner(shine, h * 0.1)
	return fill
end

-- Balk vullen (0..1). Heel kort = verbergen, anders lelijke afgeronde stip.
function Chunky.setBar(fill: Frame, frac: number)
	local parent = fill.Parent :: Frame
	local w = parent:GetAttribute("DW") :: number
	local h = parent:GetAttribute("DH") :: number
	local f = math.clamp(frac, 0, 1)
	fill.Visible = f * w >= h * 0.9
	fill.Size = UDim2.fromScale(math.max(f, 1e-3), 1)
end

return Chunky
