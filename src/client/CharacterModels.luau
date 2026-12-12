--!strict
-- Bouwt de brainrot-poppetjes uit simpele Roblox-onderdelen (Parts), met per kaart een eigen ontwerp.
-- Wordt gebruikt voor de troepen in de arena, de plaatjes op de kaarten en het "spookje" bij het neerzetten.
-- Later kunnen we deze vervangen door echte 3D-modellen (MeshParts); de rest van de code hoeft dan niet te veranderen.
--
-- Afspraken voor elk ontwerp:
--  * de voorkant kijkt naar -Z,
--  * de voeten staan op Y = 0,
--  * maten zijn in "ontwerp-studs"; build() schaalt alles naar de gevraagde hoogte.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ImportedModels = require(script.Parent.ImportedModels)

local CharacterModels = {}

-- Poppetjes tekenen we groter dan hun "botsingsrondje" in het spel, zodat je ze goed ziet
-- (net als in andere spellen van dit genre). Dit verandert niets aan het gevecht zelf.
CharacterModels.VisualScale = 1.5

local INK = Color3.fromRGB(28, 20, 40)
local WHITE = Color3.fromRGB(255, 255, 255)
local MOUTH = Color3.fromRGB(110, 30, 45)
local METAL = Color3.fromRGB(190, 195, 210)
local RED = Color3.fromRGB(230, 55, 65)
local HALF_PI = math.pi / 2

type Ctx = {
	Model: Model,
	K: number, -- schaal: echte studs per ontwerp-stud
}

local function part(
	ctx: Ctx,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = shape or Enum.PartType.Block
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size * ctx.K
	p.CFrame = CFrame.new(cframe.Position * ctx.K) * cframe.Rotation
	p.Color = color
	p.Parent = ctx.Model
	return p
end

local function ball(ctx: Ctx, diameter: number, position: Vector3, color: Color3, material: Enum.Material?): Part
	return part(ctx, Vector3.one * diameter, CFrame.new(position), color, Enum.PartType.Ball, material)
end

-- Eivorm (een bol die je in elke richting kunt uitrekken).
local function blob(ctx: Ctx, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(ctx, size, cframe, color, Enum.PartType.Block, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Staande cilinder (de ronde kant naar boven).
local function vcyl(
	ctx: Ctx,
	diameter: number,
	height: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return part(
		ctx,
		Vector3.new(height, diameter, diameter),
		CFrame.new(position) * CFrame.Angles(0, 0, HALF_PI),
		color,
		Enum.PartType.Cylinder,
		material
	)
end

-- Liggende cilinder langs de X-as (zoals een as tussen twee wielen).
local function xcyl(ctx: Ctx, diameter: number, length: number, position: Vector3, color: Color3): Part
	return part(ctx, Vector3.new(length, diameter, diameter), CFrame.new(position), color, Enum.PartType.Cylinder)
end

-- Liggende cilinder langs de Z-as (zoals een deurtje aan de voorkant).
local function zcyl(
	ctx: Ctx,
	diameter: number,
	length: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return part(
		ctx,
		Vector3.new(length, diameter, diameter),
		CFrame.new(position) * CFrame.Angles(0, HALF_PI, 0),
		color,
		Enum.PartType.Cylinder,
		material
	)
end

-- Cartoon-oog: wit oogbol, zwarte pupil en een klein glimlichtje.
local function eye(ctx: Ctx, position: Vector3, size: number)
	ball(ctx, size, position, WHITE)
	ball(ctx, size * 0.55, position + Vector3.new(0, -size * 0.04, -size * 0.28), INK)
	ball(ctx, size * 0.2, position + Vector3.new(size * 0.12, size * 0.1, -size * 0.5), WHITE)
end

local function eyes(ctx: Ctx, y: number, z: number, spacing: number, size: number)
	eye(ctx, Vector3.new(-spacing, y, z), size)
	eye(ctx, Vector3.new(spacing, y, z), size)
end

-- Boze wenkbrauwen (binnenkant omlaag).
local function angryBrows(ctx: Ctx, y: number, z: number, spacing: number, size: number)
	for _, sideX in { -1, 1 } do
		part(
			ctx,
			Vector3.new(size * 0.95, size * 0.24, size * 0.25),
			CFrame.new(sideX * spacing, y, z) * CFrame.Angles(0, 0, math.rad(-22) * sideX),
			INK
		)
	end
end

local function mouth(ctx: Ctx, position: Vector3, width: number)
	blob(ctx, Vector3.new(width, width * 0.45, width * 0.35), CFrame.new(position), MOUTH)
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function tint(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

type Design = {
	Height: number, -- hoogte van het ontwerp in ontwerp-studs
	Build: (ctx: Ctx, color: Color3) -> (),
}

local designs: { [string]: Design } = {}

-- Sokkolino: boze sok met bokshandschoenen.
designs.Sokkolino = {
	Height = 4.0,
	Build = function(ctx, color)
		vcyl(ctx, 2.0, 2.9, Vector3.new(0, 1.85, 0.2), color)
		blob(ctx, Vector3.new(2.0, 1.3, 2.8), CFrame.new(0, 0.65, -0.5), color)
		blob(ctx, Vector3.new(2.0, 1.4, 1.8), CFrame.new(0, 0.75, 0.6), color)
		blob(ctx, Vector3.new(1.5, 0.9, 1.0), CFrame.new(0, 0.6, -1.55), shade(color, 0.2))
		-- Boord met streepjes.
		vcyl(ctx, 2.2, 0.8, Vector3.new(0, 3.55, 0.2), WHITE)
		vcyl(ctx, 2.25, 0.2, Vector3.new(0, 3.35, 0.2), RED)
		vcyl(ctx, 2.25, 0.2, Vector3.new(0, 3.75, 0.2), RED)
		vcyl(ctx, 1.7, 0.1, Vector3.new(0, 3.96, 0.2), Color3.fromRGB(80, 50, 40))
		-- Gezicht.
		eyes(ctx, 2.65, -0.85, 0.45, 0.85)
		angryBrows(ctx, 3.12, -0.95, 0.45, 0.85)
		mouth(ctx, Vector3.new(0, 2.0, -0.82), 0.8)
		-- Bokshandschoenen.
		for _, sideX in { -1, 1 } do
			ball(ctx, 1.25, Vector3.new(sideX * 1.4, 1.9, -0.7), RED)
			xcyl(ctx, 0.75, 0.45, Vector3.new(sideX * 0.95, 1.9, -0.55), WHITE)
		end
	end,
}

-- Mini Muffini: muffin op pootjes met een kersje.
designs.MiniMuffini = {
	Height = 4.1,
	Build = function(ctx, _color)
		local cup = Color3.fromRGB(245, 120, 155)
		local cake = Color3.fromRGB(176, 104, 58)
		for _, sideX in { -1, 1 } do
			blob(ctx, Vector3.new(0.7, 0.4, 1.0), CFrame.new(sideX * 0.6, 0.2, -0.2), INK)
		end
		vcyl(ctx, 2.6, 1.7, Vector3.new(0, 1.15, 0), cup)
		-- Ribbels van het papiertje.
		for i = 0, 9 do
			local angle = i / 10 * math.pi * 2
			part(
				ctx,
				Vector3.new(0.28, 1.7, 0.12),
				CFrame.new(math.sin(angle) * 1.28, 1.15, math.cos(angle) * 1.28) * CFrame.Angles(0, angle, 0),
				tint(cup, 0.35)
			)
		end
		blob(ctx, Vector3.new(3.2, 2.0, 3.2), CFrame.new(0, 2.4, 0), cake)
		-- Chocoladestukjes op de bovenkant.
		local function domeY(x: number, z: number): number
			local r = (x * x + z * z) / (1.6 * 1.6)
			return 2.4 + 1.0 * math.sqrt(math.max(0, 1 - r))
		end
		for _, spot in { { -0.8, 0.5 }, { 0.75, 0.45 }, { 0.2, 0.9 }, { -0.4, -0.2 }, { 0.6, -0.5 }, { -1.1, -0.3 } } do
			local x, z = spot[1], spot[2]
			ball(ctx, 0.35, Vector3.new(x, domeY(x, z), z), Color3.fromRGB(70, 35, 25))
		end
		ball(ctx, 0.75, Vector3.new(0, 3.55, 0.1), Color3.fromRGB(225, 25, 50))
		part(ctx, Vector3.new(0.1, 0.55, 0.1), CFrame.new(0.12, 4.0, 0.1) * CFrame.Angles(0, 0, math.rad(-20)), INK)
		eyes(ctx, 2.35, -1.45, 0.5, 0.75)
		mouth(ctx, Vector3.new(0, 1.75, -1.3), 0.6)
	end,
}

-- Polpo Pizzaiolo: inktvis-kok met snor, koksmuts en een pizza.
designs.PolpoPizzaiolo = {
	Height = 5.0,
	Build = function(ctx, color)
		local dark = shade(color, 0.2)
		blob(ctx, Vector3.new(2.8, 2.6, 2.6), CFrame.new(0, 2.2, 0), color)
		for _, spot in { Vector3.new(-1.1, 2.9, 0.4), Vector3.new(1.0, 2.6, 0.8), Vector3.new(0.3, 3.3, 0.9) } do
			ball(ctx, 0.45, spot, tint(color, 0.35))
		end
		-- Tentakels.
		for i = 0, 5 do
			local angle = math.rad(i * 60 + 30)
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local position = dir * 1.0 + Vector3.new(0, 0.55, 0)
			blob(
				ctx,
				Vector3.new(0.8, 1.1, 0.8),
				CFrame.new(position) * CFrame.Angles(dir.Z * 0.4, 0, -dir.X * 0.4),
				dark
			)
			ball(ctx, 0.5, dir * 1.45 + Vector3.new(0, 0.22, 0), dark)
		end
		-- Koksmuts.
		vcyl(ctx, 1.6, 0.9, Vector3.new(0, 3.75, 0.1), WHITE)
		blob(ctx, Vector3.new(2.3, 1.2, 2.1), CFrame.new(0, 4.35, 0.1), WHITE)
		-- Gezicht met snor.
		eyes(ctx, 2.5, -1.2, 0.55, 0.9)
		for _, sideX in { -1, 1 } do
			blob(
				ctx,
				Vector3.new(0.95, 0.35, 0.4),
				CFrame.new(sideX * 0.42, 1.85, -1.22) * CFrame.Angles(0, 0, math.rad(18) * sideX),
				INK
			)
		end
		-- Arm met pizza.
		blob(ctx, Vector3.new(0.6, 1.4, 0.6), CFrame.new(1.55, 2.1, -0.3) * CFrame.Angles(0, 0, math.rad(-25)), dark)
		local pizza = CFrame.new(1.95, 2.95, -0.3) * CFrame.Angles(math.rad(-10), 0, math.rad(12))
		part(
			ctx,
			Vector3.new(0.16, 2.0, 2.0),
			pizza * CFrame.new(0, -0.03, 0) * CFrame.Angles(0, 0, HALF_PI),
			Color3.fromRGB(205, 140, 60),
			Enum.PartType.Cylinder
		)
		part(
			ctx,
			Vector3.new(0.18, 1.7, 1.7),
			pizza * CFrame.Angles(0, 0, HALF_PI),
			Color3.fromRGB(250, 205, 90),
			Enum.PartType.Cylinder
		)
		for _, offset in { Vector2.new(0.4, 0.2), Vector2.new(-0.35, 0.35), Vector2.new(0, -0.45) } do
			part(
				ctx,
				Vector3.new(0.08, 0.42, 0.42),
				pizza * CFrame.new(offset.X, 0.1, offset.Y) * CFrame.Angles(0, 0, HALF_PI),
				Color3.fromRGB(200, 45, 40),
				Enum.PartType.Cylinder
			)
		end
	end,
}

-- Boxerino Broccolo: gespierde broccoli met een zweetband.
designs.BoxerinoBroccolo = {
	Height = 4.8,
	Build = function(ctx, color)
		local stem = Color3.fromRGB(165, 218, 115)
		local floret = shade(color, 0.12)
		for _, sideX in { -1, 1 } do
			vcyl(ctx, 0.55, 0.6, Vector3.new(sideX * 0.45, 0.4, 0), stem)
			blob(ctx, Vector3.new(0.7, 0.35, 0.95), CFrame.new(sideX * 0.45, 0.15, -0.15), INK)
		end
		vcyl(ctx, 1.7, 1.9, Vector3.new(0, 1.6, 0), stem)
		for _, sideX in { -1, 1 } do
			-- Spierballen en vuisten.
			blob(
				ctx,
				Vector3.new(0.95, 1.35, 0.95),
				CFrame.new(sideX * 1.15, 2.1, -0.1) * CFrame.Angles(0, 0, math.rad(30) * sideX),
				stem
			)
			ball(ctx, 0.9, Vector3.new(sideX * 1.4, 1.35, -0.5), shade(stem, 0.08))
		end
		vcyl(ctx, 1.85, 0.32, Vector3.new(0, 2.45, 0), RED)
		-- Roosjes (het hoofd).
		ball(ctx, 2.0, Vector3.new(0, 3.3, 0.1), color)
		ball(ctx, 1.5, Vector3.new(-0.9, 3.0, 0.1), floret)
		ball(ctx, 1.5, Vector3.new(0.9, 3.0, 0.1), floret)
		ball(ctx, 1.5, Vector3.new(0, 3.0, 0.9), floret)
		ball(ctx, 1.4, Vector3.new(-0.55, 3.85, 0.25), floret)
		ball(ctx, 1.4, Vector3.new(0.55, 3.85, 0.25), color)
		ball(ctx, 1.2, Vector3.new(0, 4.15, 0.0), floret)
		eyes(ctx, 3.2, -0.95, 0.4, 0.75)
		angryBrows(ctx, 3.62, -1.0, 0.4, 0.75)
		blob(ctx, Vector3.new(0.85, 0.4, 0.3), CFrame.new(0, 2.8, -0.85), INK)
		blob(ctx, Vector3.new(0.7, 0.15, 0.1), CFrame.new(0, 2.85, -0.99), WHITE)
	end,
}

-- Lampadina Magica: gloeilamp met tovenaarshoed en toverstaf.
designs.LampadinaMagica = {
	Height = 6.0,
	Build = function(ctx, color)
		local hat = Color3.fromRGB(95, 70, 205)
		local gold = Color3.fromRGB(255, 210, 70)
		vcyl(ctx, 0.9, 0.3, Vector3.new(0, 0.15, 0), Color3.fromRGB(60, 60, 72))
		vcyl(ctx, 1.3, 1.1, Vector3.new(0, 0.85, 0), METAL, Enum.Material.Metal)
		vcyl(ctx, 1.4, 0.15, Vector3.new(0, 0.65, 0), shade(METAL, 0.25))
		vcyl(ctx, 1.4, 0.15, Vector3.new(0, 1.05, 0), shade(METAL, 0.25))
		vcyl(ctx, 1.5, 0.4, Vector3.new(0, 1.55, 0), Color3.fromRGB(240, 240, 215))
		local bulb = ball(ctx, 2.8, Vector3.new(0, 2.9, 0), tint(color, 0.45), Enum.Material.Glass)
		bulb.Transparency = 0.15
		local filament = ball(ctx, 0.8, Vector3.new(0, 2.7, 0.25), Color3.fromRGB(255, 190, 60), Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 140)
		light.Range = 8 * ctx.K
		light.Brightness = 1.2
		light.Parent = filament
		-- Tovenaarshoed van steeds kleinere cilinders.
		vcyl(ctx, 2.6, 0.15, Vector3.new(0, 4.0, 0.1), hat)
		vcyl(ctx, 1.65, 0.15, Vector3.new(0, 4.15, 0.1), gold)
		vcyl(ctx, 1.6, 0.5, Vector3.new(0, 4.3, 0.1), hat)
		vcyl(ctx, 1.2, 0.5, Vector3.new(0, 4.75, 0.15), hat)
		vcyl(ctx, 0.8, 0.45, Vector3.new(0, 5.15, 0.2), hat)
		vcyl(ctx, 0.45, 0.35, Vector3.new(0, 5.5, 0.25), hat)
		ball(ctx, 0.45, Vector3.new(0, 5.8, 0.25), gold, Enum.Material.Neon)
		eyes(ctx, 3.0, -1.25, 0.5, 0.8)
		mouth(ctx, Vector3.new(0, 2.45, -1.28), 0.6)
		-- Hand met toverstaf.
		ball(ctx, 0.5, Vector3.new(1.4, 2.1, -0.5), Color3.fromRGB(250, 250, 235))
		part(
			ctx,
			Vector3.new(1.8, 0.15, 0.15),
			CFrame.new(1.6, 2.4, -0.5) * CFrame.Angles(0, 0, math.rad(60)),
			Color3.fromRGB(120, 80, 50),
			Enum.PartType.Cylinder
		)
		ball(ctx, 0.45, Vector3.new(2.05, 3.18, -0.5), gold, Enum.Material.Neon)
	end,
}

-- Monopattino Matto: doorgedraaide e-step met een schermpje als gezicht.
designs.MonopattinoMatto = {
	Height = 4.1,
	Build = function(ctx, color)
		local glow = Color3.fromRGB(150, 255, 250)
		for _, z in { -1.35, 1.35 } do
			xcyl(ctx, 1.0, 0.45, Vector3.new(0, 0.5, z), INK)
			xcyl(ctx, 0.45, 0.5, Vector3.new(0, 0.5, z), METAL)
		end
		part(ctx, Vector3.new(1.3, 0.3, 3.0), CFrame.new(0, 0.75, 0), color)
		part(ctx, Vector3.new(1.1, 0.06, 2.4), CFrame.new(0, 0.92, 0.1), Color3.fromRGB(50, 50, 62))
		blob(ctx, Vector3.new(0.9, 0.5, 1.0), CFrame.new(0, 1.0, 1.45), color)
		part(ctx, Vector3.new(0.35, 3.0, 0.35), CFrame.new(0, 2.2, -1.45) * CFrame.Angles(math.rad(-10), 0, 0), METAL)
		-- Kop met schermpje.
		blob(ctx, Vector3.new(1.9, 1.4, 0.8), CFrame.new(0, 3.25, -1.65), color)
		part(ctx, Vector3.new(1.5, 1.0, 0.1), CFrame.new(0, 3.25, -2.02), Color3.fromRGB(30, 30, 46))
		blob(ctx, Vector3.new(0.45, 0.5, 0.08), CFrame.new(-0.35, 3.35, -2.08), glow, Enum.Material.Neon)
		blob(ctx, Vector3.new(0.3, 0.3, 0.08), CFrame.new(0.38, 3.42, -2.08), glow, Enum.Material.Neon)
		part(
			ctx,
			Vector3.new(0.7, 0.1, 0.06),
			CFrame.new(0, 2.98, -2.08) * CFrame.Angles(0, 0, math.rad(8)),
			glow,
			nil,
			Enum.Material.Neon
		)
		xcyl(ctx, 0.25, 2.4, Vector3.new(0, 3.95, -1.7), METAL)
		for _, sideX in { -1, 1 } do
			xcyl(ctx, 0.35, 0.5, Vector3.new(sideX * 1.05, 3.95, -1.7), INK)
		end
		ball(ctx, 0.45, Vector3.new(0, 2.45, -1.75), Color3.fromRGB(255, 250, 200), Enum.Material.Neon)
	end,
}

-- Lavatrino Gigante: reuzenwasmachine met boze oogjes en sopjes achter het deurtje.
designs.LavatrinoGigante = {
	Height = 4.0,
	Build = function(ctx, color)
		local panel = Color3.fromRGB(200, 206, 222)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(ctx, Vector3.new(0.6, 0.3, 0.6), CFrame.new(sx * 1.3, 0.15, sz * 1.1), INK)
			end
		end
		part(ctx, Vector3.new(3.4, 3.4, 3.0), CFrame.new(0, 2.0, 0), color)
		part(ctx, Vector3.new(3.45, 0.75, 3.05), CFrame.new(0, 3.45, 0), panel)
		part(ctx, Vector3.new(3.3, 0.12, 2.9), CFrame.new(0, 3.86, 0), color)
		-- Deurtje met water en sop.
		zcyl(ctx, 2.5, 0.3, Vector3.new(0, 1.75, -1.5), shade(panel, 0.15), Enum.Material.Metal)
		local glass = zcyl(ctx, 2.0, 0.3, Vector3.new(0, 1.75, -1.6), Color3.fromRGB(90, 175, 255), Enum.Material.Glass)
		glass.Transparency = 0.15
		ball(ctx, 0.5, Vector3.new(-0.4, 1.45, -1.72), WHITE)
		ball(ctx, 0.35, Vector3.new(0.35, 1.25, -1.72), WHITE)
		ball(ctx, 0.4, Vector3.new(0.15, 1.95, -1.72), WHITE)
		-- Gezicht en knoppen op het paneel.
		eyes(ctx, 3.45, -1.55, 0.42, 0.72)
		angryBrows(ctx, 3.9, -1.6, 0.42, 0.72)
		zcyl(ctx, 0.55, 0.25, Vector3.new(1.25, 3.45, -1.55), INK)
		ball(ctx, 0.28, Vector3.new(-1.1, 3.5, -1.55), RED)
		ball(ctx, 0.28, Vector3.new(-1.42, 3.5, -1.55), Color3.fromRGB(80, 210, 90))
	end,
}

-- Polpetta Cometa: vlammende gehaktbal (spreuk).
designs.PolpettaCometa = {
	Height = 3.6,
	Build = function(ctx, color)
		local meat = Color3.fromRGB(140, 72, 42)
		local flameA = blob(
			ctx,
			Vector3.new(1.7, 2.5, 1.7),
			CFrame.new(0, 2.2, 0.7),
			Color3.fromRGB(255, 140, 40),
			Enum.Material.Neon
		)
		flameA.Transparency = 0.15
		local flameB = blob(
			ctx,
			Vector3.new(1.0, 1.9, 1.0),
			CFrame.new(0, 2.7, 1.0),
			Color3.fromRGB(255, 225, 90),
			Enum.Material.Neon
		)
		flameB.Transparency = 0.1
		ball(ctx, 2.2, Vector3.new(0, 1.3, 0), meat)
		for i, spot in
			{
				Vector3.new(-0.8, 1.8, -0.4),
				Vector3.new(0.85, 1.6, -0.2),
				Vector3.new(-0.6, 0.6, -0.5),
				Vector3.new(0.7, 0.7, 0.4),
				Vector3.new(0.1, 2.25, 0.3),
				Vector3.new(-0.9, 1.1, 0.5),
			}
		do
			ball(ctx, 0.7, spot, if i % 2 == 0 then shade(meat, 0.2) else tint(color, 0.15))
		end
		eyes(ctx, 1.5, -1.0, 0.4, 0.65)
		angryBrows(ctx, 1.9, -1.05, 0.4, 0.65)
	end,
}

-- De ontwerpen van de nieuwe kaarten staan in CardDesigns.luau; die krijgen hetzelfde tekengereedschap.
require(script.Parent.CardDesigns)(designs, {
	part = part,
	ball = ball,
	blob = blob,
	vcyl = vcyl,
	xcyl = xcyl,
	eyes = eyes,
	angryBrows = angryBrows,
	mouth = mouth,
	shade = shade,
	tint = tint,
	INK = INK,
	MOUTH = MOUTH,
	WHITE = WHITE,
	METAL = METAL,
	RED = RED,
})

local function fallbackDesign(): Design
	return {
		Height = 3,
		Build = function(ctx, color)
			ball(ctx, 2.6, Vector3.new(0, 1.4, 0), color)
			eyes(ctx, 1.7, -1.15, 0.45, 0.8)
			mouth(ctx, Vector3.new(0, 1.0, -1.2), 0.6)
		end,
	}
end

-- Bouwt het poppetje van een kaart. `height` is de echte hoogte in studs.
-- Het model heeft een onzichtbaar "Root"-onderdeel op de grond als PrimaryPart.
function CharacterModels.build(cardId: string, height: number): Model
	local card = Cards.get(cardId)
	-- Is er een echt 3D-model voor deze kaart (zie ImportedModels)? Dan gebruiken we dat.
	local imported = ImportedModels.build(cardId, height)
	if imported then
		imported.Name = if card then card.Name else cardId
		-- Standaard blauw (eigen team); BattleRenderer kleurt het daarna per team.
		ImportedModels.tint(imported, GameConfig.TeamColors[1])
		return imported
	end
	local design = designs[cardId] or fallbackDesign()
	local model = Instance.new("Model")
	model.Name = if card then card.Name else cardId

	local ctx: Ctx = { Model = model, K = height / design.Height }
	local root = part(ctx, Vector3.one * 0.2, CFrame.new(), WHITE)
	root.Name = "Root"
	root.Transparency = 1
	root.CastShadow = false
	model.PrimaryPart = root

	design.Build(ctx, if card then card.Color else Color3.fromRGB(200, 200, 200))
	return model
end

-- Maakt een model doorzichtig (voor het spookje bij neerzetten).
function CharacterModels.setTransparency(model: Model, transparency: number)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name ~= "Root" then
			descendant.Transparency = math.max(descendant.Transparency, transparency)
			descendant.CastShadow = false
		elseif descendant:IsA("Light") then
			descendant.Enabled = false
		end
	end
end

-- Zet het poppetje van een kaart in een ViewportFrame (het plaatje op een kaart).
function CharacterModels.showInViewport(viewport: ViewportFrame, cardId: string)
	viewport:ClearAllChildren()
	local h = 4
	local model = CharacterModels.build(cardId, h)
	if ImportedModels.has(cardId) then
		model:PivotTo(model:GetPivot() * CFrame.Angles(0, math.rad(GameConfig.ImportedModels.CardYaw), 0))
	end
	model.Parent = viewport

	local camera = Instance.new("Camera")
	camera.FieldOfView = 34
	camera.CFrame = CFrame.lookAt(Vector3.new(h * 0.55, h * 0.95, -h * 1.85), Vector3.new(0, h * 0.5, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.Ambient = Color3.fromRGB(190, 185, 205)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(0.4, -1, 0.7)
end

return CharacterModels
