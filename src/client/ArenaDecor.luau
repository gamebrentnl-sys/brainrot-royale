--!strict
-- De omgeving rond het speelveld, per arena een eigen wereld:
--   dojo      : houten dojovloer, papieren schuifwanden, bamboe, trainingspoppen, grote trom
--   sakura    : grasveld met kersenbomen, schoolgebouw met klokkentoren, roze bloemblaadjes op de grond
--   neon      : donkere stad met wolkenkrabbers, neonstrepen, lichtborden en wegen
--   market    : kraampjes met gestreepte luifels, slingers met lampionnen, warm licht
--   volcano   : zwarte rotsen, lavapoelen, een rokende vulkaan en de ruïne van een dojo
--   snow      : besneeuwde dennen, ijskristallen, een tempel met rode poorten (torii) en stenen lantaarns
--   colosseum : rond colosseum met tribunes vol publiek, gouden vaandels en vuurschalen
-- Alles staat buiten de muren, zodat het speelveld rustig en leesbaar blijft. Simpele vormen, geen zware
-- meshes; de achterkant (achter de rode koning) krijgt het grote herkenningspunt, want die zie je bovenin beeld.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local ArenaParts = require(script.Parent.ArenaParts)
local ArenaThemes = require(script.Parent.ArenaThemes)

local ArenaDecor = {}

type Theme = ArenaThemes.Theme

local TILE = ArenaLayout.TileSize
local NEON = Enum.Material.Neon

local box = ArenaParts.box
local block = ArenaParts.block
local vcyl = ArenaParts.vcyl
local ball = ArenaParts.ball
local blob = ArenaParts.blob
local wedge = ArenaParts.wedge
local shade = ArenaParts.shade

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local PINKS = { rgb(255, 182, 210), rgb(255, 160, 196), rgb(250, 200, 222), rgb(240, 140, 182) }
local PAPER = rgb(250, 244, 228)
local ROPE_COLOR = rgb(222, 196, 140)
local DARK_WOOD = rgb(84, 52, 32)
local BAMBOO = { rgb(120, 176, 70), rgb(100, 160, 64), rgb(140, 186, 84) }
local PINE = { rgb(40, 92, 70), rgb(52, 104, 76), rgb(34, 82, 66) }
local SNOW = rgb(248, 251, 255)
local ICE = rgb(176, 226, 250)
local TORII_RED = rgb(214, 56, 44)
local LANTERN_RED = rgb(240, 70, 50)
local NEON_COLORS = { rgb(0, 230, 255), rgb(255, 60, 210), rgb(255, 220, 60), rgb(120, 90, 255), rgb(60, 255, 160) }
local CROWD = {
	rgb(60, 140, 255),
	rgb(240, 70, 80),
	rgb(255, 200, 60),
	rgb(250, 250, 250),
	rgb(120, 200, 110),
	rgb(200, 120, 255),
	rgb(255, 150, 90),
}

-- Context voor het plaatsen: een Random met vaste seed (elke keer hetzelfde) en de grenzen van het plein.
type Ctx = {
	Folder: Instance,
	Origin: Vector3,
	Theme: Theme,
	Random: Random,
	HalfW: number, -- halve breedte tot buiten het plein rond de muren (studs)
	HalfL: number,
}

-- Willekeurige plek buiten het plein (minstens `minDistance` ervan af), binnen maxX/maxZ van het midden.
local function spot(ctx: Ctx, minDistance: number, maxX: number, maxZ: number): Vector3?
	for _ = 1, 24 do
		local x = ctx.Random:NextNumber(-maxX, maxX)
		local z = ctx.Random:NextNumber(-maxZ, maxZ)
		if math.abs(x) > ctx.HalfW + minDistance or math.abs(z) > ctx.HalfL + minDistance then
			return ctx.Origin + Vector3.new(x, 0.2, z)
		end
	end
	return nil
end

local function scatter(ctx: Ctx, count: number, minDistance: number, maxX: number, maxZ: number, fn: (Vector3) -> ())
	for _ = 1, count do
		local p = spot(ctx, minDistance, maxX, maxZ)
		if p then
			fn(p)
		end
	end
end

-- Plek aan de achterkant (achter de rode koning), `depth` studs voorbij het plein.
local function back(ctx: Ctx, x: number, depth: number): Vector3
	return ctx.Origin + Vector3.new(x, 0.2, -(ctx.HalfL + depth))
end

---------------------------------------------------------------------------
-- Losse bouwstenen
---------------------------------------------------------------------------

local function rock(ctx: Ctx, p: Vector3, color: Color3, scale: number?)
	local r = ctx.Random
	local size = r:NextNumber(1.5, 3.5) * (scale or 1)
	block(
		ctx.Folder,
		"Rock",
		Vector3.new(size * 1.3, size * 0.8, size),
		CFrame.new(p + Vector3.new(0, size * 0.3, 0))
			* CFrame.Angles(r:NextNumber(-0.3, 0.3), r:NextNumber(0, 6), r:NextNumber(-0.3, 0.3)),
		shade(color, r:NextNumber(-0.1, 0.15))
	)
end

local function cherryTree(ctx: Ctx, p: Vector3)
	local r = ctx.Random
	local s = r:NextNumber(0.85, 1.4)
	local f = ctx.Folder
	vcyl(f, "Trunk", 1.3 * s, 5 * s, p + Vector3.new(0, 2.5 * s, 0), rgb(110, 70, 62))
	-- Schuine zijtak.
	block(
		f,
		"Branch",
		Vector3.new(0.6 * s, 3 * s, 0.6 * s),
		CFrame.new(p + Vector3.new(1.0 * s, 5.2 * s, 0)) * CFrame.Angles(0, 0, -0.7),
		rgb(110, 70, 62)
	)
	for i = 1, 4 do
		local offset = Vector3.new(r:NextNumber(-2.4, 2.4), r:NextNumber(5.5, 8), r:NextNumber(-2.4, 2.4)) * s
		local size = r:NextNumber(3.4, 5.2) * s
		blob(
			f,
			"Blossom",
			Vector3.new(size, size * 0.8, size),
			CFrame.new(p + offset),
			PINKS[(i + r:NextInteger(0, 3)) % #PINKS + 1]
		)
	end
	-- Gevallen blaadjes op de grond.
	blob(f, "PetalCarpet", Vector3.new(5.5 * s, 0.12, 4.5 * s), CFrame.new(p + Vector3.new(0, 0.05, 0)), PINKS[2])
end

local function pine(ctx: Ctx, p: Vector3, snowy: boolean)
	local r = ctx.Random
	local s = r:NextNumber(0.8, 1.5)
	local leaf = PINE[r:NextInteger(1, #PINE)]
	vcyl(ctx.Folder, "Trunk", 1.2 * s, 3 * s, p + Vector3.new(0, 1.5 * s, 0), rgb(92, 62, 42))
	for i = 0, 3 do
		local d = (7 - i * 1.6) * s
		local y = (3.4 + i * 1.7) * s
		vcyl(ctx.Folder, "Leaves", d, 1.5 * s, p + Vector3.new(0, y, 0), leaf)
		if snowy then
			vcyl(ctx.Folder, "Snow", d * 0.86, 0.4 * s, p + Vector3.new(0, y + 0.8 * s, 0), SNOW)
		end
	end
end

local function bambooCluster(ctx: Ctx, p: Vector3)
	local r = ctx.Random
	for _ = 1, r:NextInteger(3, 6) do
		local q = p + Vector3.new(r:NextNumber(-2.5, 2.5), 0, r:NextNumber(-2.5, 2.5))
		local h = r:NextNumber(12, 22)
		local color = BAMBOO[r:NextInteger(1, #BAMBOO)]
		local tilt = CFrame.Angles(r:NextNumber(-0.08, 0.08), 0, r:NextNumber(-0.08, 0.08))
		local baseCF = CFrame.new(q) * tilt
		ArenaParts.make({
			Name = "Bamboo",
			Size = Vector3.new(h, 0.8, 0.8),
			CFrame = baseCF * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = color,
			Shape = Enum.PartType.Cylinder,
			Parent = ctx.Folder,
		})
		-- Knopen.
		for k = 1, math.floor(h / 4) do
			ArenaParts.make({
				Name = "BambooNode",
				Size = Vector3.new(0.25, 0.95, 0.95),
				CFrame = baseCF * CFrame.new(0, k * 4, 0) * CFrame.Angles(0, 0, math.pi / 2),
				Color = shade(color, -0.2),
				Shape = Enum.PartType.Cylinder,
				Parent = ctx.Folder,
			})
		end
		-- Blaadjes bovenin.
		local top = (baseCF * CFrame.new(0, h, 0)).Position
		for _ = 1, 2 do
			blob(
				ctx.Folder,
				"BambooLeaves",
				Vector3.new(r:NextNumber(2.5, 4), 0.9, r:NextNumber(1.2, 2)),
				CFrame.new(top + Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1.5, 0), r:NextNumber(-1, 1)))
					* CFrame.Angles(0, r:NextNumber(0, 6), r:NextNumber(-0.4, 0.4)),
				shade(color, -0.1)
			)
		end
	end
end

-- Stenen lantaarn (los decor, kleiner dan de zijtoren).
local function stoneLantern(f: Instance, p: Vector3, s: number, stone: Color3, glow: Color3, snowy: boolean)
	box(f, "LanternBase", Vector3.new(2.2, 0.6, 2.2) * s, p + Vector3.new(0, 0.3 * s, 0), shade(stone, -0.15))
	vcyl(f, "LanternPole", 0.9 * s, 2.4 * s, p + Vector3.new(0, 1.8 * s, 0), stone)
	box(f, "LanternBox", Vector3.new(1.7, 1.3, 1.7) * s, p + Vector3.new(0, 3.6 * s, 0), stone)
	box(f, "LanternLight", Vector3.new(1.75, 0.7, 0.9) * s, p + Vector3.new(0, 3.6 * s, 0), glow, NEON)
	box(f, "LanternRoof", Vector3.new(2.8, 0.45, 2.8) * s, p + Vector3.new(0, 4.5 * s, 0), shade(stone, -0.2))
	ball(f, "LanternTop", 0.7 * s, p + Vector3.new(0, 5.0 * s, 0), shade(stone, -0.2))
	if snowy then
		box(f, "Snow", Vector3.new(2.6, 0.3, 2.6) * s, p + Vector3.new(0, 4.8 * s, 0), SNOW)
	end
end

local function torii(f: Instance, p: Vector3, s: number, facingX: boolean, snowy: boolean)
	local across = if facingX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
	for _, side in { -1, 1 } do
		vcyl(f, "ToriiPost", 1.3 * s, 11 * s, p + across * side * 4.5 * s + Vector3.new(0, 5.5 * s, 0), TORII_RED)
		vcyl(
			f,
			"ToriiFoot",
			1.6 * s,
			1.0 * s,
			p + across * side * 4.5 * s + Vector3.new(0, 0.5 * s, 0),
			rgb(40, 34, 34)
		)
	end
	local beamSize = if facingX then Vector3.new(1.2, 0.9, 12) else Vector3.new(12, 0.9, 1.2)
	local topSize = if facingX then Vector3.new(1.6, 1.0, 14) else Vector3.new(14, 1.0, 1.6)
	box(f, "ToriiBeam", beamSize * s, p + Vector3.new(0, 8.4 * s, 0), TORII_RED)
	box(f, "ToriiTop", topSize * s, p + Vector3.new(0, 10.6 * s, 0), TORII_RED)
	box(f, "ToriiCap", (topSize + Vector3.new(0.2, -0.4, 0.2)) * s, p + Vector3.new(0, 11.3 * s, 0), rgb(40, 34, 34))
	if snowy then
		box(f, "Snow", (topSize + Vector3.new(0, -0.6, 0)) * s, p + Vector3.new(0, 11.7 * s, 0), SNOW)
	end
end

local function paperLantern(f: Instance, p: Vector3, size: number, color: Color3)
	blob(f, "Lantern", Vector3.new(size, size * 1.1, size), CFrame.new(p), color, NEON)
	vcyl(f, "LanternCap", size * 0.5, 0.2, p + Vector3.new(0, size * 0.55, 0), rgb(40, 28, 26))
	vcyl(f, "LanternCap", size * 0.5, 0.2, p - Vector3.new(0, size * 0.55, 0), rgb(40, 28, 26))
end

-- Slinger met lampionnen tussen twee punten (lichtjes doorhangend).
local function lanternString(f: Instance, a: Vector3, b: Vector3, count: number, random: Random)
	local colors = { LANTERN_RED, rgb(255, 170, 60), rgb(255, 120, 80) }
	local previous = a
	for i = 1, count do
		local t = i / (count + 1)
		local sag = math.sin(t * math.pi) * 2.2
		local p = a:Lerp(b, t) - Vector3.new(0, sag, 0)
		ArenaParts.hcyl(f, "Cord", 0.1, previous, p, rgb(40, 30, 30))
		paperLantern(f, p - Vector3.new(0, 0.8, 0), 1.1, colors[random:NextInteger(1, #colors)])
		previous = p
	end
	ArenaParts.hcyl(f, "Cord", 0.1, previous, b, rgb(40, 30, 30))
end

-- Lichtje dat echt licht geeft (spaarzaam gebruiken).
local function glowPoint(f: Instance, p: Vector3, color: Color3, range: number)
	local core = box(f, "LightCore", Vector3.one, p, color)
	core.Transparency = 1
	ArenaParts.light(core, color, range, 1.3)
end

---------------------------------------------------------------------------
-- Trainingsdojo
---------------------------------------------------------------------------

local function dojo(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	-- Houten planken als vloer rond het veld.
	for i = -14, 14 do
		local color = if i % 2 == 0 then theme.Outside else shade(theme.Outside, 0.08)
		box(f, "FloorPlank", Vector3.new(5.9, 0.2, 260), o + Vector3.new(i * 6, 0.12, 0), color)
	end
	-- Papieren schuifwand (shoji) achter de rode kant, met houten stijlen en latjes.
	local wallZ = -(ctx.HalfL + 22)
	local width, height = 170, 26
	box(f, "ShojiPaper", Vector3.new(width, height, 0.6), o + Vector3.new(0, height / 2, wallZ), PAPER)
	for x = -width / 2, width / 2, 10 do
		box(f, "ShojiPost", Vector3.new(1.4, height + 1, 1.2), o + Vector3.new(x, height / 2, wallZ + 0.3), DARK_WOOD)
	end
	for y = 4, height, 5.5 do
		box(f, "ShojiBar", Vector3.new(width, 0.4, 0.9), o + Vector3.new(0, y, wallZ + 0.3), shade(DARK_WOOD, 0.15))
	end
	box(f, "ShojiTop", Vector3.new(width + 4, 2.4, 4), o + Vector3.new(0, height + 1, wallZ + 1), DARK_WOOD)
	-- Grote hangende rol met inktstreken (abstract, geen tekst).
	box(f, "Scroll", Vector3.new(12, 18, 0.3), o + Vector3.new(0, 14, wallZ + 1.2), rgb(250, 248, 238))
	box(f, "ScrollRod", Vector3.new(13.5, 0.8, 0.8), o + Vector3.new(0, 23.2, wallZ + 1.3), DARK_WOOD)
	box(f, "ScrollRod", Vector3.new(13.5, 0.8, 0.8), o + Vector3.new(0, 4.8, wallZ + 1.3), DARK_WOOD)
	block(
		f,
		"Ink",
		Vector3.new(1.4, 9, 0.2),
		CFrame.new(o + Vector3.new(-1.5, 15, wallZ + 1.4)) * CFrame.Angles(0, 0, 0.15),
		rgb(30, 24, 24)
	)
	block(
		f,
		"Ink",
		Vector3.new(6, 1.2, 0.2),
		CFrame.new(o + Vector3.new(1, 17, wallZ + 1.4)) * CFrame.Angles(0, 0, -0.2),
		rgb(30, 24, 24)
	)
	ball(f, "Seal", 1.6, o + Vector3.new(3.5, 8.5, wallZ + 1.4), rgb(210, 50, 40))
	-- Zijwanden (lager), zodat het echt een zaal voelt.
	for _, sx in { -1, 1 } do
		local x = sx * (ctx.HalfW + 30)
		box(f, "ShojiPaper", Vector3.new(0.6, 16, 200), o + Vector3.new(x, 8, 0), PAPER)
		for z = -100, 100, 10 do
			box(f, "ShojiPost", Vector3.new(1.2, 17, 1.4), o + Vector3.new(x - sx * 0.3, 8, z), DARK_WOOD)
		end
		box(f, "ShojiBar", Vector3.new(0.9, 0.4, 200), o + Vector3.new(x - sx * 0.3, 8, 0), DARK_WOOD)
	end
	-- Bamboe in hoeken en langs de zijkant.
	for _, sx in { -1, 1 } do
		for _, z in { -60, -30, 0, 30, 60 } do
			bambooCluster(ctx, o + Vector3.new(sx * (ctx.HalfW + r:NextNumber(10, 24)), 0.2, z + r:NextNumber(-6, 6)))
		end
	end
	-- Houten trainingspoppen (paal met armen).
	for _, pos in { Vector3.new(-1, 0, -0.3), Vector3.new(1, 0, 0.2), Vector3.new(-1, 0, 0.5), Vector3.new(1, 0, -0.6) } do
		local p = o + Vector3.new(pos.X * (ctx.HalfW + 8), 0.2, pos.Z * ctx.HalfL)
		vcyl(f, "Dummy", 1.8, 7, p + Vector3.new(0, 3.5, 0), rgb(176, 120, 72))
		vcyl(f, "DummyBand", 2.0, 0.5, p + Vector3.new(0, 5.0, 0), ROPE_COLOR)
		for _, armY in { 5.6, 4.0 } do
			ArenaParts.hcyl(
				f,
				"DummyArm",
				0.45,
				p + Vector3.new(-1.6, armY, 0),
				p + Vector3.new(1.6, armY + 0.3, 0),
				rgb(150, 100, 60)
			)
		end
	end
	-- Grote taiko-trom op een standaard.
	local drumP = o + Vector3.new(ctx.HalfW + 14, 0.2, -ctx.HalfL + 4)
	for _, side in { -1, 1 } do
		box(f, "DrumStand", Vector3.new(0.8, 5, 0.8), drumP + Vector3.new(side * 3, 2.5, 0), DARK_WOOD)
	end
	ArenaParts.make({
		Name = "Drum",
		Size = Vector3.new(4.5, 6, 6),
		CFrame = CFrame.new(drumP + Vector3.new(0, 5.5, 0)),
		Color = rgb(170, 70, 50),
		Shape = Enum.PartType.Cylinder,
		Parent = f,
	})
	for _, side in { -1, 1 } do
		ArenaParts.make({
			Name = "DrumSkin",
			Size = Vector3.new(0.2, 5.6, 5.6),
			CFrame = CFrame.new(drumP + Vector3.new(side * 2.3, 5.5, 0)),
			Color = PAPER,
			Shape = Enum.PartType.Cylinder,
			Parent = f,
		})
	end
	-- Rek met houten zwaarden.
	local rackP = o + Vector3.new(-(ctx.HalfW + 12), 0.2, -ctx.HalfL + 10)
	box(f, "Rack", Vector3.new(1, 5, 8), rackP + Vector3.new(0, 2.5, 0), DARK_WOOD)
	for i = -1, 1 do
		block(
			f,
			"Bokken",
			Vector3.new(0.3, 6, 0.3),
			CFrame.new(rackP + Vector3.new(0.8, 3.6, i * 2.2)) * CFrame.Angles(0.2, 0, 0),
			rgb(200, 160, 110)
		)
	end
	-- Zitkussens langs de rand.
	scatter(ctx, 10, 3, 60, 75, function(p)
		box(f, "Cushion", Vector3.new(3, 0.7, 3), p + Vector3.new(0, 0.35, 0), rgb(120, 60, 120))
	end)
end

---------------------------------------------------------------------------
-- Sakura School
---------------------------------------------------------------------------

local function sakura(ctx: Ctx)
	local f, o, r = ctx.Folder, ctx.Origin, ctx.Random
	scatter(ctx, 46, 4, 150, 110, function(p)
		cherryTree(ctx, p)
	end)
	scatter(ctx, 30, 1, 110, 90, function(p)
		blob(f, "Bush", Vector3.new(3, 2, 3), CFrame.new(p + Vector3.new(0, 0.8, 0)), rgb(80, 150, 70))
	end)
	scatter(ctx, 40, 0.5, 90, 85, function(p)
		ball(f, "Petal", 0.6, p + Vector3.new(0, 0.1, 0), PINKS[r:NextInteger(1, #PINKS)])
	end)

	-- Schoolgebouw achter de rode kant: lang blok met rijen ramen, een groen dak en een klokkentoren.
	local schoolZ = -(ctx.HalfL + 40)
	local wallColor = rgb(246, 240, 226)
	local glass = rgb(150, 206, 236)
	local roofColor = rgb(70, 140, 130)
	local width, height, depth = 150, 22, 20
	local center = o + Vector3.new(0, height / 2, schoolZ)
	box(f, "School", Vector3.new(width, height, depth), center, wallColor)
	box(f, "SchoolBase", Vector3.new(width + 1, 1.6, depth + 1), o + Vector3.new(0, 0.8, schoolZ), rgb(190, 180, 170))
	box(f, "SchoolRoof", Vector3.new(width + 3, 1.4, depth + 3), o + Vector3.new(0, height + 0.7, schoolZ), roofColor)
	box(
		f,
		"SchoolRoofTrim",
		Vector3.new(width + 3.4, 0.5, depth + 3.4),
		o + Vector3.new(0, height, schoolZ),
		shade(roofColor, -0.25)
	)
	for row = 0, 2 do
		local y = 4.5 + row * 6.2
		box(
			f,
			"Stripe",
			Vector3.new(width + 0.3, 0.5, depth + 0.3),
			o + Vector3.new(0, y - 1.8, schoolZ),
			rgb(220, 210, 196)
		)
		for x = -width / 2 + 6, width / 2 - 6, 7 do
			if math.abs(x) > 9 then
				box(f, "Window", Vector3.new(4.6, 3.2, 0.3), o + Vector3.new(x, y, schoolZ + depth / 2 + 0.1), glass)
				box(
					f,
					"WindowBar",
					Vector3.new(0.3, 3.2, 0.4),
					o + Vector3.new(x, y, schoolZ + depth / 2 + 0.15),
					wallColor
				)
			end
		end
	end
	-- Klokkentoren in het midden.
	local towerZ = schoolZ + 4
	box(f, "ClockTower", Vector3.new(14, 36, 14), o + Vector3.new(0, 18, towerZ), wallColor)
	box(f, "ClockRoof", Vector3.new(16, 1.4, 16), o + Vector3.new(0, 36.7, towerZ), roofColor)
	box(f, "ClockRoof", Vector3.new(11, 1.4, 11), o + Vector3.new(0, 38.1, towerZ), shade(roofColor, 0.1))
	box(f, "ClockRoof", Vector3.new(6, 1.4, 6), o + Vector3.new(0, 39.5, towerZ), roofColor)
	local face = o + Vector3.new(0, 29, towerZ + 7.1)
	-- Cilinders liggen standaard langs X; een kwartslag draaien zodat de wijzerplaat naar het veld kijkt.
	local facingField = CFrame.Angles(0, math.pi / 2, 0)
	ArenaParts.make({
		Name = "ClockRim",
		Size = Vector3.new(0.3, 10, 10),
		CFrame = CFrame.new(face - Vector3.new(0, 0, 0.1)) * facingField,
		Color = rgb(60, 90, 90),
		Shape = Enum.PartType.Cylinder,
		Parent = f,
	})
	ArenaParts.make({
		Name = "ClockFace",
		Size = Vector3.new(0.4, 9, 9),
		CFrame = CFrame.new(face) * facingField,
		Color = rgb(255, 252, 244),
		Shape = Enum.PartType.Cylinder,
		Parent = f,
	})
	block(f, "ClockHand", Vector3.new(0.4, 3.4, 0.2), CFrame.new(face + Vector3.new(0, 1.5, 0.3)), rgb(40, 40, 50))
	block(f, "ClockHand", Vector3.new(2.6, 0.4, 0.2), CFrame.new(face + Vector3.new(1.1, 0, 0.3)), rgb(40, 40, 50))
	-- Ingang met deuren en trap.
	box(f, "Entrance", Vector3.new(14, 8, 1), o + Vector3.new(0, 4, schoolZ + depth / 2 + 4.6), rgb(150, 110, 90))
	box(f, "Steps", Vector3.new(18, 1, 6), o + Vector3.new(0, 0.5, schoolZ + depth / 2 + 6), rgb(200, 190, 180))
	-- Schoolhek met pilaren naast het plein.
	for _, sx in { -1, 1 } do
		local p = o + Vector3.new(sx * 22, 0.2, -(ctx.HalfL + 12))
		box(f, "GatePillar", Vector3.new(3, 7, 3), p + Vector3.new(0, 3.5, 0), rgb(220, 210, 200))
		box(f, "GateCap", Vector3.new(3.6, 0.8, 3.6), p + Vector3.new(0, 7.3, 0), roofColor)
	end
	for x = -60, 60, 4 do
		if math.abs(x) > 24 then
			box(f, "Fence", Vector3.new(0.4, 3.4, 0.4), o + Vector3.new(x, 1.9, -(ctx.HalfL + 12)), rgb(60, 90, 90))
		end
	end
	box(f, "FenceRail", Vector3.new(120, 0.4, 0.4), o + Vector3.new(0, 3.2, -(ctx.HalfL + 12)), rgb(60, 90, 90))
end

---------------------------------------------------------------------------
-- Neon City
---------------------------------------------------------------------------

local function neonBuilding(ctx: Ctx, p: Vector3, width: number, depth: number, height: number)
	local f, r = ctx.Folder, ctx.Random
	local body = rgb(38, 40, 66):Lerp(rgb(70, 64, 110), r:NextNumber())
	box(f, "Skyscraper", Vector3.new(width, height, depth), p + Vector3.new(0, height / 2, 0), body)
	box(
		f,
		"Rooftop",
		Vector3.new(width + 0.6, 0.8, depth + 0.6),
		p + Vector3.new(0, height + 0.4, 0),
		shade(body, -0.3)
	)
	-- Raamstrepen in één neonkleur per gebouw.
	local neon = NEON_COLORS[r:NextInteger(1, #NEON_COLORS)]
	local step = r:NextNumber(5, 8)
	local y = 4
	while y < height - 2 do
		local lit = r:NextNumber() < 0.75
		box(
			f,
			"WindowStrip",
			Vector3.new(width + 0.15, 0.6, depth + 0.15),
			p + Vector3.new(0, y, 0),
			if lit then neon else shade(body, 0.12),
			if lit then NEON else nil
		)
		y += step
	end
	-- Verticaal lichtbord op de hoek (alleen een kleurvlak met een rand, geen tekst).
	if r:NextNumber() < 0.6 then
		local signColor = NEON_COLORS[r:NextInteger(1, #NEON_COLORS)]
		local sx = if r:NextNumber() < 0.5 then -1 else 1
		local signH = math.min(height * 0.5, 18)
		local signP = p + Vector3.new(sx * (width / 2 + 0.6), height * 0.55, depth / 2 - 1)
		box(f, "SignFrame", Vector3.new(0.6, signH + 1, 3.4), signP, rgb(20, 20, 34))
		box(f, "Sign", Vector3.new(0.7, signH, 2.6), signP, signColor, NEON)
		for k = 1, 3 do
			box(
				f,
				"SignMark",
				Vector3.new(0.8, 1.2, 1.6),
				signP + Vector3.new(0, signH / 2 - k * signH / 4, 0),
				rgb(20, 20, 34)
			)
		end
	end
	-- Antenne met lampje.
	if height > 40 then
		vcyl(f, "Antenna", 0.4, 8, p + Vector3.new(0, height + 4.8, 0), rgb(90, 90, 110))
		ball(f, "AntennaLight", 1, p + Vector3.new(0, height + 9, 0), rgb(255, 60, 90), NEON)
	end
end

local function neonCity(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	-- Wegen met witte streepjes langs beide zijkanten en achter.
	for _, sx in { -1, 1 } do
		local x = sx * (ctx.HalfW + 9)
		box(f, "Road", Vector3.new(12, 0.2, 260), o + Vector3.new(x, 0.12, 0), rgb(56, 56, 80))
		for z = -120, 120, 8 do
			box(f, "RoadMark", Vector3.new(0.5, 0.22, 3.5), o + Vector3.new(x, 0.14, z), rgb(230, 230, 240))
		end
		-- Neonstrip langs de buitenkant van de muur.
		box(
			f,
			"WallNeon",
			Vector3.new(0.3, 0.3, ArenaLayout.Length * TILE + 6),
			o + Vector3.new(sx * (ArenaLayout.Width * TILE / 2 + 2.6), 2.3, 0),
			theme.TowerAccent,
			NEON
		)
	end
	box(f, "Road", Vector3.new(260, 0.2, 12), o + Vector3.new(0, 0.12, -(ctx.HalfL + 9)), rgb(56, 56, 80))
	-- Wolkenkrabbers rondom, hoger naar achteren.
	for _, sx in { -1, 1 } do
		local z = -110
		while z < 100 do
			local width = r:NextNumber(12, 20)
			local depth = r:NextNumber(12, 20)
			local height = r:NextNumber(18, 45) + math.max(0, -z) * 0.25
			neonBuilding(
				ctx,
				o + Vector3.new(sx * (ctx.HalfW + 17 + width / 2 + r:NextNumber(0, 6)), 0.2, z),
				width,
				depth,
				height
			)
			z += depth + r:NextNumber(2, 6)
		end
	end
	local x = -100
	while x < 100 do
		local width = r:NextNumber(14, 22)
		local depth = r:NextNumber(14, 22)
		neonBuilding(ctx, back(ctx, x, 18 + depth / 2 + r:NextNumber(0, 8)), width, depth, r:NextNumber(45, 85))
		x += width + r:NextNumber(2, 5)
	end
	-- Groot hologram-bord achter de rode kant.
	local holo = back(ctx, 0, 14) + Vector3.new(0, 20, 0)
	local panel = box(f, "Hologram", Vector3.new(34, 14, 0.3), holo, rgb(0, 200, 255), NEON)
	panel.Transparency = 0.55
	box(f, "HoloFrame", Vector3.new(35, 0.6, 0.6), holo + Vector3.new(0, 7.3, 0), rgb(255, 60, 210), NEON)
	box(f, "HoloFrame", Vector3.new(35, 0.6, 0.6), holo - Vector3.new(0, 7.3, 0), rgb(255, 60, 210), NEON)
	ball(f, "HoloLogo", 6, holo + Vector3.new(0, 0, 0.4), rgb(255, 220, 60), NEON).Transparency = 0.3
	for _, sx in { -1, 1 } do
		box(f, "HoloPole", Vector3.new(1, 14, 1), holo + Vector3.new(sx * 14, -14, 0), rgb(40, 40, 60))
	end
	-- Straatlantaarns met neonkop.
	for _, sx in { -1, 1 } do
		for z = -50, 50, 25 do
			local p = o + Vector3.new(sx * (ctx.HalfW + 2.5), 0.2, z)
			vcyl(f, "StreetPole", 0.6, 9, p + Vector3.new(0, 4.5, 0), rgb(50, 50, 70))
			box(f, "StreetLamp", Vector3.new(2.6, 0.5, 1), p + Vector3.new(-sx * 1, 9, 0), theme.TowerAccent, NEON)
		end
	end
	for _, z in { -40, 40 } do
		glowPoint(f, o + Vector3.new(0, 14, z), rgb(160, 120, 255), 60)
	end
end

---------------------------------------------------------------------------
-- Night Market
---------------------------------------------------------------------------

local function stall(ctx: Ctx, p: Vector3, facing: Vector3)
	local f, r = ctx.Folder, ctx.Random
	local stripe = ({ LANTERN_RED, rgb(255, 150, 40), rgb(60, 150, 220), rgb(60, 170, 110) })[r:NextInteger(1, 4)]
	local right = Vector3.new(facing.Z, 0, -facing.X)
	local width, depth = 9, 5
	-- Toonbank.
	local counterP = p + Vector3.new(0, 1.6, 0)
	local counterSize = if facing.X ~= 0 then Vector3.new(depth, 3.2, width) else Vector3.new(width, 3.2, depth)
	box(f, "Counter", counterSize, counterP, rgb(130, 80, 50))
	-- Waren op de toonbank: bolletjes en doosjes in vrolijke kleuren.
	for i = -2, 2 do
		local goods = ({ rgb(255, 210, 80), rgb(255, 120, 90), rgb(250, 250, 240), rgb(140, 210, 90) })[r:NextInteger(
			1,
			4
		)]
		if r:NextNumber() < 0.5 then
			ball(f, "Goods", 1.1, counterP + right * i * 1.7 + Vector3.new(0, 2.1, 0), goods)
		else
			box(f, "Goods", Vector3.new(1.2, 0.9, 1.2), counterP + right * i * 1.7 + Vector3.new(0, 2.0, 0), goods)
		end
	end
	-- Palen en een gestreepte luifel.
	for _, s in { -1, 1 } do
		for _, d in { -1, 1 } do
			vcyl(
				f,
				"StallPole",
				0.5,
				7,
				p + right * s * (width / 2 - 0.3) + facing * d * (depth / 2 - 0.3) + Vector3.new(0, 3.5, 0),
				rgb(90, 56, 36)
			)
		end
	end
	for i = 0, 5 do
		local t = (i + 0.5) / 6 - 0.5
		local color = if i % 2 == 0 then stripe else rgb(250, 244, 230)
		local stripP = p + right * t * width + Vector3.new(0, 7.4, 0) + facing * 0.6
		local size = if facing.X ~= 0
			then Vector3.new(depth + 2, 0.4, width / 6)
			else Vector3.new(width / 6, 0.4, depth + 2)
		local tilt = CFrame.fromAxisAngle(right, 0.22)
		block(f, "Awning", size, CFrame.new(stripP) * tilt, color)
	end
	paperLantern(f, p + facing * (depth / 2 + 1) + Vector3.new(0, 5.6, 0), 1.3, LANTERN_RED)
end

local function nightMarket(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	-- Straatstenen rond het veld.
	scatter(ctx, 60, 0.5, 90, 100, function(p)
		box(
			f,
			"Cobble",
			Vector3.new(r:NextNumber(2, 4), 0.15, r:NextNumber(2, 4)),
			p,
			shade(theme.Outside, r:NextNumber(0.05, 0.2))
		)
	end)
	-- Rijen kraampjes langs beide kanten, met de voorkant naar het veld.
	for _, sx in { -1, 1 } do
		for z = -75, 75, 13 do
			stall(ctx, o + Vector3.new(sx * (ctx.HalfW + 12), 0.2, z), Vector3.new(-sx, 0, 0))
		end
	end
	for x = -60, 60, 13 do
		stall(ctx, back(ctx, x, 10), Vector3.new(0, 0, 1))
	end
	-- Slingers met lampionnen tussen hoge palen.
	local poles: { Vector3 } = {}
	for _, sx in { -1, 1 } do
		for z = -78, 78, 26 do
			local p = o + Vector3.new(sx * (ctx.HalfW + 4), 0.2, z)
			vcyl(f, "Pole", 0.8, 13, p + Vector3.new(0, 6.5, 0), rgb(90, 56, 36))
			table.insert(poles, p + Vector3.new(0, 12.5, 0))
		end
	end
	local perSide = #poles // 2
	for i = 1, perSide - 1 do
		lanternString(f, poles[i], poles[i + 1], 6, r)
		lanternString(f, poles[perSide + i], poles[perSide + i + 1], 6, r)
	end
	-- Twee slingers achter de rode kant, van links naar rechts.
	lanternString(f, poles[1] + Vector3.new(0, 0, 0), poles[perSide + 1], 12, r)
	-- Grote poort met een leeg uithangbord achter de rode kant.
	local gate = back(ctx, 0, 24)
	for _, sx in { -1, 1 } do
		vcyl(f, "GatePost", 2, 20, gate + Vector3.new(sx * 12, 10, 0), rgb(170, 40, 36))
	end
	box(f, "GateBeam", Vector3.new(32, 2, 2.4), gate + Vector3.new(0, 18, 0), rgb(170, 40, 36))
	box(f, "GateRoof", Vector3.new(36, 1.4, 4), gate + Vector3.new(0, 20.6, 0), rgb(50, 36, 34))
	box(f, "GateSign", Vector3.new(12, 4, 0.6), gate + Vector3.new(0, 14.6, 0.6), rgb(255, 200, 80))
	box(f, "GateSignFrame", Vector3.new(13, 5, 0.4), gate + Vector3.new(0, 14.6, 0.3), rgb(60, 30, 26))
	-- Een paar echte lichtjes voor de warme gloed.
	for _, p in { Vector3.new(-1, 0, -0.5), Vector3.new(1, 0, -0.5), Vector3.new(-1, 0, 0.5), Vector3.new(1, 0, 0.5) } do
		glowPoint(f, o + Vector3.new(p.X * (ctx.HalfW + 8), 8, p.Z * ctx.HalfL), rgb(255, 170, 90), 40)
	end
end

---------------------------------------------------------------------------
-- Volcano Dojo
---------------------------------------------------------------------------

local function volcano(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	scatter(ctx, 50, 1, 120, 100, function(p)
		rock(ctx, p, rgb(56, 46, 48), r:NextNumber(1, 2.2))
	end)
	-- Lavapoelen met een donkere rand.
	scatter(ctx, 16, 3, 75, 85, function(p)
		local s = r:NextNumber(5, 11)
		blob(
			f,
			"LavaRim",
			Vector3.new(s + 1.6, 0.5, s * 0.8 + 1.6),
			CFrame.new(p + Vector3.new(0, 0.1, 0)),
			rgb(40, 30, 30)
		)
		blob(f, "Lava", Vector3.new(s, 0.4, s * 0.8), CFrame.new(p + Vector3.new(0, 0.25, 0)), theme.River, NEON)
	end)
	-- De vulkaan achter de rode kant: kegel van schijven met een gloeiende krater en lavastromen.
	local base = back(ctx, 0, 70)
	local layers = 9
	for i = 0, layers - 1 do
		local d = 150 - i * 14
		vcyl(f, "Volcano", d, 7, base + Vector3.new(0, 3.5 + i * 6.5, 0), shade(rgb(58, 44, 44), -i * 0.04))
		if i % 3 == 1 then
			-- Gloeiende naad tussen de lagen.
			vcyl(f, "VolcanoGlow", d + 0.4, 0.6, base + Vector3.new(0, 0.2 + i * 6.5, 0), theme.River, NEON)
		end
	end
	local top = base + Vector3.new(0, 3.5 + layers * 6.5, 0)
	vcyl(f, "Crater", 30, 1.5, top - Vector3.new(0, 2.5, 0), theme.River, NEON)
	for _, angle in { -0.5, 0.15, 0.7 } do
		local dir = Vector3.new(math.sin(angle), 0, math.cos(angle))
		for k = 0, 6 do
			local t = k / 7
			local p = top + dir * (16 + t * 50) - Vector3.new(0, t * 55 + 2, 0)
			box(
				f,
				"LavaFlow",
				Vector3.new(3 - t, 1.2, 6),
				p,
				if k % 2 == 0 then theme.River else theme.RiverLight,
				NEON
			).CFrame = CFrame.lookAt(
				p,
				p + dir
			) * CFrame.Angles(-0.75, 0, 0)
		end
	end
	glowPoint(f, top + Vector3.new(0, 4, 0), rgb(255, 120, 40), 60)
	-- Ruïne van een dojo aan de zijkanten: gebroken pilaren en een scheef dak.
	for _, sx in { -1, 1 } do
		local p = o + Vector3.new(sx * (ctx.HalfW + 16), 0.2, -20 * sx)
		for k = -1, 1 do
			local h = r:NextNumber(4, 11)
			vcyl(f, "BrokenPillar", 2, h, p + Vector3.new(k * 6, h / 2, 0), rgb(150, 40, 36))
		end
		block(
			f,
			"FallenRoof",
			Vector3.new(16, 1, 8),
			CFrame.new(p + Vector3.new(0, 3, 4)) * CFrame.Angles(0.4, 0.2 * sx, 0.15),
			rgb(54, 40, 40)
		)
		box(f, "RuinFloor", Vector3.new(20, 0.6, 12), p + Vector3.new(0, 0.3, 0), rgb(96, 70, 56))
		ball(f, "Ember", 1.4, p + Vector3.new(0, 1.2, -4), theme.TowerGlow, NEON)
	end
	-- Rotspieken langs de achterkant.
	for x = -90, 90, 12 do
		local h = r:NextNumber(10, 24)
		wedge(
			f,
			"Spike",
			Vector3.new(8, h, 6),
			CFrame.new(back(ctx, x + r:NextNumber(-3, 3), 12 + r:NextNumber(0, 8)) + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(0, r:NextNumber(-0.5, 0.5) + math.pi, 0),
			rgb(48, 38, 40)
		)
	end
end

---------------------------------------------------------------------------
-- Snow Shrine
---------------------------------------------------------------------------

local function iceCrystal(ctx: Ctx, p: Vector3)
	local r = ctx.Random
	for _ = 1, r:NextInteger(3, 5) do
		local h = r:NextNumber(3, 8)
		local crystal = block(
			ctx.Folder,
			"IceCrystal",
			Vector3.new(1.2, h, 1.2),
			CFrame.new(p + Vector3.new(r:NextNumber(-1, 1), h * 0.4, r:NextNumber(-1, 1)))
				* CFrame.Angles(r:NextNumber(-0.4, 0.4), r:NextNumber(0, 6), r:NextNumber(-0.4, 0.4))
				* CFrame.Angles(0, math.pi / 4, 0),
			ICE:Lerp(Color3.new(1, 1, 1), r:NextNumber(0, 0.4))
		)
		crystal.Transparency = 0.15
	end
end

local function snowShrine(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	scatter(ctx, 50, 4, 150, 110, function(p)
		pine(ctx, p, true)
	end)
	scatter(ctx, 14, 2, 100, 90, function(p)
		iceCrystal(ctx, p)
	end)
	scatter(ctx, 30, 0.5, 100, 90, function(p)
		blob(
			f,
			"Snowdrift",
			Vector3.new(r:NextNumber(4, 9), r:NextNumber(1, 2.4), r:NextNumber(3, 6)),
			CFrame.new(p),
			SNOW
		)
	end)
	-- Tempel achter de rode kant: verhoogd plateau, trap, rode zuilen, witte muren en een besneeuwd dak.
	local shrine = back(ctx, 0, 40)
	box(f, "ShrinePlatform", Vector3.new(60, 5, 34), shrine + Vector3.new(0, 2.5, 0), rgb(150, 156, 172))
	box(f, "ShrineStairs", Vector3.new(16, 2.5, 8), shrine + Vector3.new(0, 1.25, 20), rgb(170, 176, 190))
	box(f, "ShrineWall", Vector3.new(44, 12, 22), shrine + Vector3.new(0, 11, 0), rgb(246, 240, 230))
	for x = -21, 21, 7 do
		vcyl(f, "ShrinePillar", 1.6, 12, shrine + Vector3.new(x, 11, 11.4), TORII_RED)
	end
	box(f, "ShrineBeam", Vector3.new(46, 1.4, 1.4), shrine + Vector3.new(0, 16.6, 11.4), TORII_RED)
	local roofColor = rgb(60, 62, 76)
	box(f, "ShrineRoof", Vector3.new(56, 1.6, 32), shrine + Vector3.new(0, 18, 0), roofColor)
	box(f, "ShrineRoof", Vector3.new(44, 1.6, 24), shrine + Vector3.new(0, 19.6, 0), roofColor)
	box(f, "ShrineRoof", Vector3.new(30, 1.6, 14), shrine + Vector3.new(0, 21.2, 0), roofColor)
	box(f, "Snow", Vector3.new(54, 0.6, 30), shrine + Vector3.new(0, 19.0, 0), SNOW)
	box(f, "Snow", Vector3.new(42, 0.6, 22), shrine + Vector3.new(0, 20.6, 0), SNOW)
	box(f, "Snow", Vector3.new(28, 0.8, 12), shrine + Vector3.new(0, 22.3, 0), SNOW)
	for _, sx in { -1, 1 } do
		block(
			f,
			"RoofTip",
			Vector3.new(1.4, 1.2, 4),
			CFrame.new(shrine + Vector3.new(sx * 28, 18.6, 16)) * CFrame.Angles(-0.5, 0, sx * 0.3),
			roofColor
		)
	end
	box(f, "ShrineDoor", Vector3.new(10, 8, 0.4), shrine + Vector3.new(0, 9, 11.1), rgb(120, 60, 40))
	-- Rij torii-poorten op het pad naar de tempel en stenen lantaarns ernaast.
	for k = 0, 2 do
		torii(f, back(ctx, 0, 8 + k * 9), 1.1 - k * 0.08, false, true)
	end
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			stoneLantern(f, back(ctx, sx * 13, 6 + k * 10), 1.3, theme.TowerStone, theme.TowerGlow, true)
		end
		-- Torii aan de zijkanten, naar het veld gericht.
		torii(f, o + Vector3.new(sx * (ctx.HalfW + 12), 0.2, 0), 1.0, true, true)
	end
	-- Bevroren vijvertje.
	for _, sx in { -1, 1 } do
		local p = o + Vector3.new(sx * (ctx.HalfW + 22), 0.2, 35 * sx)
		blob(f, "Ice", Vector3.new(16, 0.4, 11), CFrame.new(p + Vector3.new(0, 0.1, 0)), ICE)
	end
end

---------------------------------------------------------------------------
-- Aura Colosseum
---------------------------------------------------------------------------

local function colosseum(ctx: Ctx)
	local f, o, theme, r = ctx.Folder, ctx.Origin, ctx.Theme, ctx.Random
	-- Ovale tribunes rond het veld: drie ringen die steeds hoger en verder liggen, met gekleurd publiek.
	local segments = 44
	local rx, rz = 64, 92
	local stone = theme.TowerStone
	local stoneDark = theme.TowerStoneDark
	for i = 0, segments - 1 do
		local a = (i + 0.5) / segments * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local yaw = math.atan2(dir.X, dir.Z)
		local circumference = 2 * math.pi * math.sqrt((rx * rx + rz * rz) / 2)
		local segWidth = circumference / segments + 1.2
		for tier = 0, 2 do
			local scale = 1 + tier * 0.13
			local p = o + Vector3.new(dir.X * rx * scale, 0, dir.Z * rz * scale)
			local h = 4 + tier * 4.5
			local tierWidth = segWidth * scale
			block(
				f,
				"Stand",
				Vector3.new(tierWidth, h, 9),
				CFrame.new(p + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, yaw, 0),
				if tier % 2 == 0 then stone else theme.TowerStoneMid
			)
			-- Publiek: een strook gekleurde vlekjes op elke rij.
			local crowd = CROWD[r:NextInteger(1, #CROWD)]
			block(
				f,
				"Crowd",
				Vector3.new(tierWidth * 0.9, 1.2, 2.2),
				CFrame.new(p + Vector3.new(0, h + 0.6, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -2.5),
				crowd
			)
		end
		-- Buitenmuur met bogen.
		local outer = o + Vector3.new(dir.X * rx * 1.42, 0, dir.Z * rz * 1.42)
		local outerWidth = segWidth * 1.42
		block(
			f,
			"OuterWall",
			Vector3.new(outerWidth, 26, 4),
			CFrame.new(outer + Vector3.new(0, 13, 0)) * CFrame.Angles(0, yaw, 0),
			stone
		)
		block(
			f,
			"Arch",
			Vector3.new(outerWidth * 0.45, 9, 4.3),
			CFrame.new(outer + Vector3.new(0, 6, 0)) * CFrame.Angles(0, yaw, 0),
			stoneDark
		)
		block(
			f,
			"Arch",
			Vector3.new(outerWidth * 0.45, 7, 4.3),
			CFrame.new(outer + Vector3.new(0, 18, 0)) * CFrame.Angles(0, yaw, 0),
			stoneDark
		)
		block(
			f,
			"GoldRim",
			Vector3.new(outerWidth + 0.2, 1, 4.6),
			CFrame.new(outer + Vector3.new(0, 26.4, 0)) * CFrame.Angles(0, yaw, 0),
			theme.TowerAccent
		)
		-- Vaandels in team- en goudkleur op elke vierde boog.
		if i % 4 == 0 then
			local team = if dir.Z > 0 then Color3.fromRGB(60, 140, 255) else Color3.fromRGB(240, 70, 80)
			local poleP = outer + Vector3.new(0, 27, 0)
			vcyl(f, "FlagPole", 0.5, 10, poleP + Vector3.new(0, 5, 0), theme.TowerAccent)
			block(
				f,
				"Flag",
				Vector3.new(0.2, 3.6, 5),
				CFrame.new(poleP + Vector3.new(0, 8, 0))
					* CFrame.Angles(0, yaw + math.pi / 2, 0)
					* CFrame.new(0, 0, 2.5),
				team
			)
		end
	end
	-- Zandvloer binnen de tribunes.
	blob(f, "Sand", Vector3.new(rx * 2.1, 0.3, rz * 2.1), CFrame.new(o + Vector3.new(0, 0.15, 0)), theme.FloorB)
	-- Vuurschalen en gouden beelden (Aura-bol op een zuil) bij de ingangen.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = o + Vector3.new(sx * (ctx.HalfW + 7), 0.2, sz * (ctx.HalfL - 10))
			vcyl(f, "BrazierStand", 1.2, 4, p + Vector3.new(0, 2, 0), stoneDark)
			vcyl(f, "Brazier", 3.2, 1.2, p + Vector3.new(0, 4.4, 0), theme.TowerAccent)
			blob(f, "Fire", Vector3.new(2.4, 3, 2.4), CFrame.new(p + Vector3.new(0, 6, 0)), rgb(255, 150, 40), NEON)
		end
		local statue = o + Vector3.new(sx * (ctx.HalfW + 16), 0.2, -ctx.HalfL + 2)
		box(f, "StatueBase", Vector3.new(6, 3, 6), statue + Vector3.new(0, 1.5, 0), stone)
		vcyl(f, "StatueColumn", 3, 10, statue + Vector3.new(0, 8, 0), stone)
		ball(f, "AuraOrb", 5, statue + Vector3.new(0, 15.5, 0), theme.River, NEON)
		vcyl(f, "OrbRing", 6.4, 0.5, statue + Vector3.new(0, 13.2, 0), theme.TowerAccent)
	end
	-- Keizerlijke loge achter de rode kant.
	local box0 = back(ctx, 0, 30)
	box(f, "Loge", Vector3.new(26, 18, 10), box0 + Vector3.new(0, 9, 0), stone)
	box(f, "LogeRoof", Vector3.new(30, 2, 13), box0 + Vector3.new(0, 19, 0), theme.TowerAccent)
	box(f, "LogeCurtain", Vector3.new(18, 8, 0.6), box0 + Vector3.new(0, 11, 5.2), rgb(160, 60, 200))
	ball(f, "LogeOrb", 3, box0 + Vector3.new(0, 22, 0), theme.TowerAccent)
	glowPoint(f, o + Vector3.new(0, 18, 0), rgb(255, 210, 140), 70)
end

-- Bouwt het decor van dit thema in `folder` rond het veld op `origin`.
function ArenaDecor.build(folder: Instance, origin: Vector3, theme: Theme)
	local w, l = ArenaLayout.Width * TILE, ArenaLayout.Length * TILE
	local ctx: Ctx = {
		Folder = folder,
		Origin = origin,
		Theme = theme,
		Random = Random.new(1234 + theme.Index),
		HalfW = w / 2 + 3 * TILE + 3,
		HalfL = l / 2 + 3 * TILE + 3,
	}
	local kind = theme.Decor
	if kind == "dojo" then
		dojo(ctx)
	elseif kind == "neon" then
		neonCity(ctx)
	elseif kind == "market" then
		nightMarket(ctx)
	elseif kind == "volcano" then
		volcano(ctx)
	elseif kind == "snow" then
		snowShrine(ctx)
	elseif kind == "colosseum" then
		colosseum(ctx)
	else
		sakura(ctx)
	end
end

-- Platte details óp het speelveld, zodat je ook in het gevecht (camera bijna van bovenaf) ziet in welke arena
-- je bent. Alles ligt plat tussen de vloer (0,1) en de paden (0,11): lijnen verdwijnen onder paden en plein.
function ArenaDecor.fieldDetails(folder: Instance, origin: Vector3, theme: Theme)
	local f = folder
	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local riverMin, riverMax = ArenaLayout.RiverMinY, ArenaLayout.RiverMaxY
	local random = Random.new(99 + theme.Index)
	local halves = { { 0, riverMin }, { riverMax, l } }
	local rect = ArenaParts.rect
	local kind = theme.Decor
	local function randomTile(): (number, number)
		local half = halves[random:NextInteger(1, 2)]
		return random:NextNumber(0.4, w - 0.4), random:NextNumber(half[1] + 0.4, half[2] - 0.4)
	end
	if kind == "dojo" then
		-- Tatami-randen: donkere stroken tussen de matten (elke 2 tegels breed, 3 tegels lang).
		local border = rgb(110, 96, 60)
		for _, half in halves do
			for x = 2, w - 2, 2 do
				rect(f, "TatamiEdge", origin, x - 0.05, x + 0.05, half[1], half[2], 0.104, 0.02, border)
			end
			for y = half[1] + 3, half[2] - 1, 3 do
				rect(f, "TatamiEdge", origin, 0, w, y - 0.05, y + 0.05, 0.104, 0.02, border)
			end
		end
	elseif kind == "neon" then
		-- Lichtgevend raster (elke 3 tegels), zacht zodat troepen goed zichtbaar blijven.
		for _, half in halves do
			for x = 3, w - 3, 3 do
				local line =
					rect(f, "GridLine", origin, x - 0.04, x + 0.04, half[1], half[2], 0.104, 0.02, theme.River, NEON)
				line.Transparency = 0.45
			end
			for y = half[1] + 3, half[2] - 1, 3 do
				local line = rect(f, "GridLine", origin, 0, w, y - 0.04, y + 0.04, 0.104, 0.02, rgb(255, 60, 210), NEON)
				line.Transparency = 0.55
			end
		end
	elseif kind == "volcano" then
		-- Gloeiende scheuren in de grond: zigzagjes van twee of drie stukjes.
		for _ = 1, 16 do
			local x, y = randomTile()
			local p = ArenaLayout.toWorld(origin, x, y, 0.105)
			local angle = random:NextNumber(0, math.pi * 2)
			for k = 1, random:NextInteger(2, 3) do
				local length = random:NextNumber(1.2, 2.6)
				local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local crack = block(
					f,
					"Crack",
					Vector3.new(0.22, 0.03, length),
					CFrame.lookAt(p + dir * length / 2, p + dir * length),
					if k == 1 then theme.River else theme.RiverLight,
					NEON
				)
				crack.Transparency = 0.15
				p += dir * length
				angle += random:NextNumber(-1, 1)
			end
		end
	elseif kind == "sakura" then
		-- Gevallen bloesemblaadjes op gras en paden.
		for _ = 1, 70 do
			local x, y = randomTile()
			blob(
				f,
				"Petal",
				Vector3.new(0.5, 0.03, 0.35),
				CFrame.new(ArenaLayout.toWorld(origin, x, y, 0.15)) * CFrame.Angles(0, random:NextNumber(0, 6), 0),
				PINKS[random:NextInteger(1, #PINKS)]
			)
		end
	elseif kind == "market" then
		-- Losse straatstenen en wat confetti van het feest.
		for _ = 1, 40 do
			local x, y = randomTile()
			block(
				f,
				"Stone",
				Vector3.new(random:NextNumber(0.8, 1.6), 0.03, random:NextNumber(0.8, 1.6)),
				CFrame.new(ArenaLayout.toWorld(origin, x, y, 0.105)) * CFrame.Angles(0, random:NextNumber(0, 6), 0),
				shade(theme.FloorB, -0.1)
			)
		end
		for _ = 1, 40 do
			local x, y = randomTile()
			block(
				f,
				"Confetti",
				Vector3.new(0.3, 0.03, 0.18),
				CFrame.new(ArenaLayout.toWorld(origin, x, y, 0.15)) * CFrame.Angles(0, random:NextNumber(0, 6), 0),
				({ LANTERN_RED, rgb(255, 200, 60), rgb(80, 170, 230), rgb(250, 250, 240) })[random:NextInteger(1, 4)]
			)
		end
	elseif kind == "snow" then
		-- IJsplekjes en sneeuwhoopjes.
		for _ = 1, 12 do
			local x, y = randomTile()
			blob(
				f,
				"IcePatch",
				Vector3.new(random:NextNumber(2, 4), 0.04, random:NextNumber(1.5, 3)),
				CFrame.new(ArenaLayout.toWorld(origin, x, y, 0.105)) * CFrame.Angles(0, random:NextNumber(0, 6), 0),
				rgb(190, 226, 246)
			)
		end
	elseif kind == "colosseum" then
		-- Gouden rand langs het veld en een gouden cirkel in elke helft (zoals een mozaïek).
		rect(f, "GoldEdge", origin, 0, w, 0, 0.15, 0.104, 0.02, theme.TowerAccent)
		rect(f, "GoldEdge", origin, 0, w, l - 0.15, l, 0.104, 0.02, theme.TowerAccent)
		rect(f, "GoldEdge", origin, 0, 0.15, 0, l, 0.104, 0.02, theme.TowerAccent)
		rect(f, "GoldEdge", origin, w - 0.15, w, 0, l, 0.104, 0.02, theme.TowerAccent)
		for _, cy in { 10.5, l - 10.5 } do
			local c = ArenaLayout.toWorld(origin, w / 2, cy, 0.104)
			vcyl(f, "GoldRing", 4.4 * TILE, 0.02, c, theme.TowerAccent)
			vcyl(f, "GoldRingInner", 4.4 * TILE - 0.6, 0.03, c + Vector3.new(0, 0.002, 0), theme.FloorA)
			vcyl(f, "GoldDot", 1.4, 0.04, c + Vector3.new(0, 0.004, 0), theme.TowerAccent)
		end
	end
end

-- Herkenningsbeeld naast de rivier (links en rechts buiten de muur), per thema.
function ArenaDecor.riverLandmark(folder: Instance, base: Vector3, facing: number, theme: Theme)
	local f = folder
	local stone = theme.Wall
	box(f, "StatueBase", Vector3.new(7, 2.4, 7), base + Vector3.new(0, 1.2, 0), theme.WallDark)
	box(f, "StatueTop", Vector3.new(7.6, 0.6, 7.6), base + Vector3.new(0, 2.6, 0), theme.WallCap)
	local top = base + Vector3.new(0, 2.9, 0)
	local kind = theme.Decor
	if kind == "dojo" then
		-- Taiko-trom op zijn kant.
		ArenaParts.make({
			Name = "Drum",
			Size = Vector3.new(3.4, 5, 5),
			CFrame = CFrame.new(top + Vector3.new(0, 2.6, 0)),
			Color = rgb(170, 70, 50),
			Shape = Enum.PartType.Cylinder,
			Parent = f,
		})
		for _, side in { -1, 1 } do
			ArenaParts.make({
				Name = "DrumSkin",
				Size = Vector3.new(0.2, 4.6, 4.6),
				CFrame = CFrame.new(top + Vector3.new(side * 1.75, 2.6, 0)),
				Color = PAPER,
				Shape = Enum.PartType.Cylinder,
				Parent = f,
			})
		end
	elseif kind == "neon" then
		vcyl(f, "HoloPillar", 2.4, 8, top + Vector3.new(0, 4, 0), rgb(40, 40, 64))
		for k = 0, 3 do
			vcyl(f, "HoloRing", 3.2, 0.3, top + Vector3.new(0, 1.5 + k * 2, 0), NEON_COLORS[k % #NEON_COLORS + 1], NEON)
		end
		ball(f, "HoloOrb", 2.6, top + Vector3.new(0, 9.4, 0), theme.TowerAccent, NEON)
	elseif kind == "market" then
		for k = 0, 2 do
			paperLantern(
				f,
				top + Vector3.new(0, 1.6 + k * 2.6, 0),
				2.4 - k * 0.3,
				if k == 1 then rgb(255, 170, 60) else LANTERN_RED
			)
		end
	elseif kind == "volcano" then
		vcyl(f, "Brazier", 5, 1.6, top + Vector3.new(0, 0.8, 0), rgb(40, 32, 34))
		blob(f, "Fire", Vector3.new(3.6, 4.6, 3.6), CFrame.new(top + Vector3.new(0, 3.4, 0)), theme.River, NEON)
		blob(f, "Fire", Vector3.new(2.0, 2.8, 2.0), CFrame.new(top + Vector3.new(0, 5.2, 0)), theme.RiverLight, NEON)
	elseif kind == "snow" then
		local ctx: Ctx = {
			Folder = f,
			Origin = base,
			Theme = theme,
			Random = Random.new(7),
			HalfW = 0,
			HalfL = 0,
		}
		iceCrystal(ctx, top)
		iceCrystal(ctx, top + Vector3.new(1, 0, 1))
	elseif kind == "colosseum" then
		vcyl(f, "StatueColumn", 2.6, 6, top + Vector3.new(0, 3, 0), stone)
		ball(f, "AuraOrb", 3.4, top + Vector3.new(0, 7.6, 0), theme.River, NEON)
		vcyl(f, "OrbRing", 4.4, 0.4, top + Vector3.new(0, 6.2, 0), theme.TowerAccent)
	else
		-- Sakura: klein kersenboompje in een pot.
		vcyl(f, "Trunk", 1, 4, top + Vector3.new(0, 2, 0), rgb(110, 70, 62))
		blob(f, "Blossom", Vector3.new(6, 4.4, 6), CFrame.new(top + Vector3.new(0, 5.2, 0)), PINKS[1])
		blob(f, "Blossom", Vector3.new(3.6, 3, 3.6), CFrame.new(top + Vector3.new(1.4 * facing, 6.6, 0.8)), PINKS[2])
	end
end

return ArenaDecor
