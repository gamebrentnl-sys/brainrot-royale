--!strict
-- Bouwstenen voor de gevechts-HUD v3 (Supercell-achtige "geschilderde" stijl).
-- Alles komt uit één plaatje: assets/ui/ui_atlas3.png (gemaakt door tools/ui_v3/build_atlas.js,
-- uit precies dezelfde tekeningen als de goedgekeurde mockup). Maten staan in HudAtlas.luau.
--
-- Maten werken in "mockup-pixels": het speelveld is in de mockup 1080 breed. Elk vlak onthoudt zijn
-- ontwerpmaat (attributen DW/DH), en kinderen krijgen hun plek als fractie daarvan. Zo schaalt alles mee
-- met het scherm. 9-slice-hoeken (SliceScale) schalen we zelf mee met Hud.scale.

local EmoteAtlas = require(script.Parent.EmoteAtlas)
local HudAtlas = require(script.Parent.HudAtlas)
local LobbyAtlas = require(script.Parent.LobbyAtlas)
local RewardAtlas = require(script.Parent.RewardAtlas)
local MenuAtlas = require(script.Parent.MenuAtlas)
local AnimeAtlas = require(script.Parent.AnimeAtlas)

local Hud = {}

-- Asset-ID van ui_atlas3.png na het uploaden (Image-ID, niet het Decal-ID).
Hud.Atlas = "rbxassetid://94951476219847"
-- Asset-ID van ui_atlas4.png (homescherm en eindscherm: kisten, munten, knoppen, linten). Image-ID.
Hud.LobbyAtlas = "rbxassetid://74675805686457"
-- Asset-ID van ui_home_arena.png (de 3D-arena midden op het homescherm). Image-ID.
Hud.HomeArena = "rbxassetid://123765536403133"
-- Asset-ID van ui_atlas_rewards.png (dagelijkse beloning en speeltijd-cadeaus). Image-ID.
Hud.RewardAtlas = "rbxassetid://90305872960054"
-- Asset-ID van ui_atlas5.png (instellingen en profiel: tandwiel, schuifjes, schakelaars, pop-up). Image-ID.
Hud.MenuAtlas = "rbxassetid://120208439887706"
-- Asset-ID van ui_atlas_emotes.png (anime-emotes, emote-knop, ballon, mute-knop). Image-ID.
-- Leeg = de emotes tonen een emoji als reserve tot het plaatje geüpload is.
Hud.EmoteAtlas = "rbxassetid://82462211136954"
-- Asset-ID van ui_atlas_anime.png (anime-extra's: kaartranden per zeldzaamheid, sakura-blaadjes,
-- snelheidslijnen, golfjestegel). Image-ID. Leeg = die extra's worden gewoon overgeslagen.
Hud.AnimeAtlas = "rbxassetid://92985458905034"

Hud.DesignWidth = 1080

-- Huidige schaal: schermpixels per mockup-pixel.
Hud.scale = 0.37
-- Extra vergroting voor dingen die leesbaar moeten blijven (balken boven torens, namen, klok).
Hud.boost = 1
local scaleChanged = Instance.new("BindableEvent")
Hud.ScaleChanged = scaleChanged.Event

-- Vergroot getekend (BOOST)? Dan moeten ook de 9-slice-hoeken mee.
local function factorFor(image: Instance): number
	local node: Instance? = image.Parent
	while node do
		if node:GetAttribute("Boosted") then
			return Hud.boost
		end
		node = node.Parent
	end
	return 1
end

local slices: { [ImageLabel]: number } = setmetatable({}, { __mode = "k" }) :: any

local lastBoost = 1
function Hud.setScale(s: number)
	if math.abs(s - Hud.scale) < 1e-4 and Hud.boost == lastBoost then
		return
	end
	lastBoost = Hud.boost
	Hud.scale = s
	for image, base in slices do
		if image.Parent then
			image.SliceScale = base * s * factorFor(image)
		end
	end
	scaleChanged:Fire(s)
end

---------------------------------------------------------------------------
-- Plek en maat in mockup-pixels
---------------------------------------------------------------------------

local function designSize(parent: Instance): (number, number)
	local w = parent:GetAttribute("DW")
	local h = parent:GetAttribute("DH")
	assert(type(w) == "number" and type(h) == "number", "Hud: ouder heeft geen ontwerpmaat (DW/DH)")
	return w, h
end

function Hud.setDesign(frame: GuiObject, w: number, h: number)
	frame:SetAttribute("DW", w)
	frame:SetAttribute("DH", h)
end

-- Zet `object` op (x, y) met maat (w, h) in mockup-pixels binnen zijn ouder.
function Hud.place(object: GuiObject, parent: Instance, x: number, y: number, w: number, h: number)
	local pw, ph = designSize(parent)
	object.Position = UDim2.fromScale(x / pw, y / ph)
	object.Size = UDim2.fromScale(w / pw, h / ph)
	Hud.setDesign(object, w, h)
	object.Parent = parent
end

function Hud.frame(parent: Instance, name: string, x: number, y: number, w: number, h: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	Hud.place(f, parent, x, y, w, h)
	return f
end

-- De lobby gebruikt ZIndexBehavior.Sibling: de ZIndex van een plaatje telt alleen binnen zijn eigen
-- groep. Een knopgroep met ZIndex 1 kwam daardoor achter een kopstrook met ZIndex 2 te liggen, ook
-- al had het plaatje erin ZIndex 8. Dit tilt de groep mee naar de hoogste ZIndex van zijn inhoud.
function Hud.raiseToContent(holder: GuiObject, face: GuiObject)
	local function consider(z: number)
		if z > holder.ZIndex then
			holder.ZIndex = z
		end
	end
	local function watch(child: Instance)
		if child:IsA("GuiObject") then
			consider(child.ZIndex)
			child:GetPropertyChangedSignal("ZIndex"):Connect(function()
				consider(child.ZIndex)
			end)
		end
	end
	for _, child in face:GetChildren() do
		watch(child)
	end
	face.ChildAdded:Connect(watch)
end

---------------------------------------------------------------------------
-- Plaatjes uit de atlas
---------------------------------------------------------------------------

-- Laadt het plaatje vooraf en zet een duidelijke melding in de Output als dat niet lukt
-- (meestal: een Decal-ID ingevuld in plaats van het Image-ID).
-- Controle: zijn de twee lobby-plaatjes niet omgewisseld? (Kijkt naar de naam van het geüploade plaatje.)
-- Zo ja: wissel ze om en zet alle al getekende plaatjes goed.
local function checkSwapped()
	local MarketplaceService = game:GetService("MarketplaceService")
	local function nameOf(id: string): string
		local num = tonumber(string.match(id, "%d+"))
		if not num then
			return ""
		end
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(num, Enum.InfoType.Asset)
		end)
		return if ok and type(info) == "table" and type(info.Name) == "string" then string.lower(info.Name) else ""
	end
	local lobbyName, arenaName = nameOf(Hud.LobbyAtlas), nameOf(Hud.HomeArena)
	if string.find(lobbyName, "arena") and not string.find(arenaName, "arena") then
		local a, b = Hud.LobbyAtlas, Hud.HomeArena
		Hud.LobbyAtlas, Hud.HomeArena = b, a
		local player = game:GetService("Players").LocalPlayer
		local gui = player and player:FindFirstChildOfClass("PlayerGui")
		if gui then
			for _, d in gui:GetDescendants() do
				if d:IsA("ImageLabel") or d:IsA("ImageButton") then
					if d.Image == a then
						d.Image = b
					elseif d.Image == b then
						d.Image = a
					end
				end
			end
		end
		warn("[Hud] LobbyAtlas en HomeArena waren omgewisseld; zet ze om in src/client/Hud.luau.")
	end
end

local preloaded = false
function Hud.preload()
	if preloaded then
		return
	end
	preloaded = true
	task.spawn(checkSwapped)
	for _, entry in
		{
			{ Hud.Atlas, "ui_atlas3.png", "Atlas" },
			{ Hud.LobbyAtlas, "ui_atlas4.png", "LobbyAtlas" },
			{ Hud.HomeArena, "ui_home_arena.png", "HomeArena" },
			{ Hud.RewardAtlas, "ui_atlas_rewards.png", "RewardAtlas" },
			{ Hud.MenuAtlas, "ui_atlas5.png", "MenuAtlas" },
			{ Hud.EmoteAtlas, "ui_atlas_emotes.png", "EmoteAtlas" },
			{ Hud.AnimeAtlas, "ui_atlas_anime.png", "AnimeAtlas" },
		}
	do
		local id, file, field = entry[1], entry[2], entry[3]
		if id == "" then
			warn(`[Hud] Hud.{field} is leeg: upload assets/ui/{file} en zet het Image-ID in src/client/Hud.luau.`)
			continue
		end
		task.spawn(function()
			local ok = false
			pcall(function()
				game:GetService("ContentProvider"):PreloadAsync({ id }, function(_, status)
					ok = status == Enum.AssetFetchStatus.Success
				end)
			end)
			if not ok then
				warn(`[Hud] Kon {id} niet laden. Is dit het Image-ID (niet het Decal-ID)?`)
			end
		end)
	end
end

function Hud.has(): boolean
	return Hud.Atlas ~= ""
end

-- Is het anime-extraplaatje er (kaartranden, blaadjes, snelheidslijnen)?
function Hud.hasAnime(): boolean
	return Hud.AnimeAtlas ~= ""
end

-- Kaartrand voor een zeldzaamheid: gekleurde rand (vanaf episch met gouden hoekbeslag) uit de anime-atlas,
-- of de gewone donkere rand als die atlas er nog niet is.
function Hud.cardFrame(rarity: string?): string
	local name = "cardFrame" .. (rarity or "Common")
	if Hud.hasAnime() and AnimeAtlas.Pieces[name] then
		return name
	end
	return "cardFrame"
end

-- Zet een onderdeel op een ImageLabel. `detail` = hoeveel mockup-pixels één atlaspixel is (1 = zelfde maat).
function Hud.apply(image: ImageLabel, piece: string, detail: number?)
	local p = HudAtlas.Pieces[piece]
	local sheet = Hud.Atlas
	if not p then
		p = LobbyAtlas.Pieces[piece]
		sheet = Hud.LobbyAtlas
	end
	if not p then
		p = RewardAtlas.Pieces[piece]
		sheet = Hud.RewardAtlas
	end
	if not p then
		p = MenuAtlas.Pieces[piece]
		sheet = Hud.MenuAtlas
	end
	if not p then
		p = EmoteAtlas.Pieces[piece]
		sheet = Hud.EmoteAtlas
	end
	if not p then
		p = AnimeAtlas.Pieces[piece]
		sheet = Hud.AnimeAtlas
	end
	assert(p, "Hud: onbekend onderdeel " .. piece)
	image.Image = sheet
	image.ImageRectOffset = Vector2.new(p.Rect[1], p.Rect[2])
	image.ImageRectSize = Vector2.new(p.Rect[3], p.Rect[4])
	local s = p.Slice
	if s then
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = Rect.new(s[1], s[2], p.Rect[3] - s[3], p.Rect[4] - s[4])
		local base = detail or 1
		slices[image] = base
		image.SliceScale = base * Hud.scale * factorFor(image)
	else
		image.ScaleType = Enum.ScaleType.Stretch
		slices[image] = nil
	end
end

function Hud.image(
	parent: Instance,
	piece: string,
	x: number,
	y: number,
	w: number,
	h: number,
	detail: number?
): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = piece
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	Hud.place(image, parent, x, y, w, h)
	Hud.apply(image, piece, detail)
	return image
end

-- Plaatje dat in het vak (x, y, w, h) past met behoud van verhouding, in het midden ervan
-- (zoals "object-fit: contain" in de mockup). Voor de 3D-iconen.
function Hud.imageFit(parent: Instance, piece: string, x: number, y: number, w: number, h: number): ImageLabel
	local image = Hud.image(parent, piece, x, y, w, h)
	local p = HudAtlas.Pieces[piece]
		or LobbyAtlas.Pieces[piece]
		or RewardAtlas.Pieces[piece]
		or MenuAtlas.Pieces[piece]
		or EmoteAtlas.Pieces[piece]
		or AnimeAtlas.Pieces[piece]
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.new(
		image.Position.X.Scale + image.Size.X.Scale / 2,
		0,
		image.Position.Y.Scale + image.Size.Y.Scale / 2,
		0
	)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = p.Rect[3] / p.Rect[4]
	aspect.Parent = image
	return image
end

---------------------------------------------------------------------------
-- Tekst als plaatjes: Lilita One met een donkere rand (~11%) en een harde schaduw recht omlaag (~6%),
-- precies zoals in de mockup. Per letter twee plaatjes: eerst alle randen, dan alle vullingen erover,
-- zodat letters netjes in elkaar overlopen. Rand en vulling zijn wit in het plaatje en krijgen hier hun kleur.
---------------------------------------------------------------------------

Hud.TextColor = Color3.fromRGB(242, 236, 230) -- gebroken wit
Hud.Cream = Color3.fromRGB(230, 217, 181) -- kleine labels
Hud.Inks = {
	Default = Color3.fromRGB(26, 15, 31),
	Red = Color3.fromRGB(42, 6, 20),
	Blue = Color3.fromRGB(6, 26, 58),
}

export type TextOptions = {
	Align: number?, -- 0 = links, 0.5 = midden, 1 = rechts (ten opzichte van x)
	Color: Color3?, -- kleur van de letters
	Ink: Color3?, -- kleur van rand en schaduw
	Transparency: number?,
	Gradient: ColorSequence?, -- verloop over de letters (van boven naar onder), bv. wit -> lichtgoud
}

export type Text = {
	Frame: Frame,
	Text: string,
	Width: number, -- breedte van de huidige tekst in mockup-pixels
	set: (self: Text, text: string) -> (),
	setColor: (self: Text, color: Color3, ink: Color3?) -> (),
	setTransparency: (self: Text, t: number) -> (),
	setVisible: (self: Text, visible: boolean) -> (),
}

-- Tekst met lettergrootte `size` (mockup-pixels). (x, y) zoals in de mockup: y is de bovenkant van de
-- hoofdletters ongeveer, de basislijn ligt op y + 0.82 * size.
function Hud.text(parent: Instance, text: string, x: number, y: number, size: number, o: TextOptions?): Text
	local opts: TextOptions = o or {}
	local k = size / HudAtlas.FontSize -- mockup-pixels per atlaspixel
	local cellH = HudAtlas.GlyphHeight * k
	local cellTop = y + 0.82 * size - HudAtlas.Baseline * k
	local align = opts.Align or 0
	local color = opts.Color or Hud.TextColor
	local ink = opts.Ink or Hud.Inks.Default
	local transparency = opts.Transparency or 0
	local gradient = opts.Gradient
	if gradient then
		color = Color3.new(1, 1, 1)
	end

	local holder = Instance.new("Frame")
	holder.Name = "Text"
	holder.BackgroundTransparency = 1
	Hud.place(holder, parent, x, cellTop, 1, cellH)

	local outlines: { ImageLabel } = {}
	local fills: { ImageLabel } = {}
	local self = { Frame = holder, Text = "", Width = 0 } :: any

	local function glyphImage(i: number, list: { ImageLabel }, isFill: boolean): ImageLabel
		local existing = list[i]
		if existing then
			return existing
		end
		local image = Instance.new("ImageLabel")
		image.Name = if isFill then "Fill" else "Outline"
		image.BackgroundTransparency = 1
		image.Image = Hud.Atlas
		image.ScaleType = Enum.ScaleType.Stretch
		image.ZIndex = holder.ZIndex + (if isFill then 1 else 0)
		if isFill and gradient then
			local g = Instance.new("UIGradient")
			g.Rotation = 90
			g.Color = gradient
			g.Parent = image
		end
		image.Parent = holder
		list[i] = image
		return image
	end

	local function layout()
		local glyphs: { { Glyph: HudAtlas.Glyph? } } = {}
		local total = 0
		for _, code in utf8.codes(self.Text) do
			local c = utf8.char(code)
			local g = HudAtlas.Glyphs[c]
			if g then
				table.insert(glyphs, { Glyph = g })
				total += g.Advance + 0.5
			elseif c == " " then
				table.insert(glyphs, {})
				total += HudAtlas.Space
			end
		end
		local width = math.max(1, total * k)
		self.Width = width
		local pad = HudAtlas.GlyphPad
		local frameW = width + pad * 2 * k
		Hud.place(holder, parent, x - width * align - pad * k, cellTop, frameW, cellH)
		local cursor = 0
		local n = 0
		for _, entry in glyphs do
			local g = entry.Glyph
			if g then
				n += 1
				local outline = glyphImage(n, outlines, false)
				local fill = glyphImage(n, fills, true)
				for layer = 1, 2 do
					local image = if layer == 1 then outline else fill
					local rect = if layer == 1 then g.Outline else g.Fill
					image.ImageRectOffset = Vector2.new(rect[1], rect[2])
					image.ImageRectSize = Vector2.new(rect[3], rect[4])
					image.Position = UDim2.fromScale(cursor * k / frameW, 0)
					image.Size = UDim2.fromScale(rect[3] * k / frameW, 1)
					image.Visible = true
					image.ImageTransparency = transparency
				end
				outline.ImageColor3 = ink
				fill.ImageColor3 = color
				cursor += g.Advance + 0.5
			else
				cursor += HudAtlas.Space
			end
		end
		for i = n + 1, #outlines do
			outlines[i].Visible = false
			fills[i].Visible = false
		end
	end

	function self.set(_: Text, value: string)
		if value == self.Text then
			return
		end
		self.Text = value
		layout()
	end
	function self.setColor(_: Text, newColor: Color3, newInk: Color3?)
		color = newColor
		ink = newInk or ink
		for _, f in fills do
			f.ImageColor3 = color
		end
		for _, outline in outlines do
			outline.ImageColor3 = ink
		end
	end
	function self.setTransparency(_: Text, t: number)
		transparency = t
		for i = 1, #outlines do
			outlines[i].ImageTransparency = t
			fills[i].ImageTransparency = t
		end
	end
	function self.setVisible(_: Text, visible: boolean)
		holder.Visible = visible
	end

	holder:GetPropertyChangedSignal("ZIndex"):Connect(function()
		for _, outline in outlines do
			outline.ZIndex = holder.ZIndex
		end
		for _, f in fills do
			f.ZIndex = holder.ZIndex + 1
		end
	end)

	self.Text = text
	layout()
	return self :: Text
end

return Hud
