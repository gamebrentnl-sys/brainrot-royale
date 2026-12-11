--!strict
-- Bouwt de arena op het scherm van de speler (client) met onderdelen (Parts): geblokt gras, zandpaden, een rivier met
-- stenen oevers, houten bruggen, stenen muurtjes, decoratie eromheen en zes torens.
-- De koningstoren heeft een groot roze brein met een kroon (dat is het "koning-brein" van Brainrot Royale).
-- Alles is van simpele vormen gemaakt; later kunnen we onderdelen vervangen door echte 3D-modellen uit Studio.
-- Waarom op de client? De server rekent het gevecht alleen met getallen uit. Bovendien laadt Roblox met
-- "StreamingEnabled" geen onderdelen van de server in als de speler geen poppetje (character) heeft.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local ArenaBuilder = {}

local TILE = ArenaLayout.TileSize
local HALF_PI = math.pi / 2

-- Torens zijn iets groter dan hun plek in het raster, zodat ze het veld domineren (net als in het genre).
ArenaBuilder.SideTowerScale = 1.18
ArenaBuilder.KingTowerScale = 1.15

-- Rijke, iets donkerdere kleuren: in fel zonlicht worden ze vanzelf lichter.
-- De arena is het lichtste deel van het beeld; de omgeving eromheen is donkerder zodat hij "naar achteren" valt.
local COLORS = {
	GrassA = Color3.fromRGB(104, 176, 66),
	GrassB = Color3.fromRGB(92, 162, 58),
	GrassDark = Color3.fromRGB(78, 144, 52),
	GrassLight = Color3.fromRGB(128, 192, 76),
	Worn = Color3.fromRGB(150, 168, 84), -- platgelopen gras langs de paden
	Path = Color3.fromRGB(214, 178, 118),
	PathDark = Color3.fromRGB(190, 150, 96),
	Slab = Color3.fromRGB(176, 168, 186),
	SlabDark = Color3.fromRGB(146, 138, 160),
	Water = Color3.fromRGB(48, 178, 232),
	WaterLight = Color3.fromRGB(130, 220, 250),
	RiverBed = Color3.fromRGB(16, 58, 110),
	Foam = Color3.fromRGB(210, 240, 255),
	Bank = Color3.fromRGB(126, 116, 138),
	Wood = Color3.fromRGB(156, 100, 56),
	WoodLight = Color3.fromRGB(176, 118, 68),
	WoodDark = Color3.fromRGB(96, 58, 34),
	Stone = Color3.fromRGB(184, 176, 198),
	StoneMid = Color3.fromRGB(150, 142, 168),
	StoneDark = Color3.fromRGB(98, 90, 116),
	Plaza = Color3.fromRGB(72, 66, 84),
	Outside = Color3.fromRGB(44, 82, 42),
	Trunk = Color3.fromRGB(92, 62, 42),
	Rock = Color3.fromRGB(104, 102, 116),
	Gold = Color3.fromRGB(255, 196, 50),
	Brain = Color3.fromRGB(250, 140, 175),
	BrainDark = Color3.fromRGB(210, 92, 138),
	Ink = Color3.fromRGB(28, 20, 40),
	White = Color3.fromRGB(255, 255, 255),
}

local LEAVES = {
	Color3.fromRGB(46, 112, 52),
	Color3.fromRGB(60, 128, 56),
	Color3.fromRGB(38, 96, 58),
	Color3.fromRGB(78, 136, 54),
}
local FLOWERS = {
	Color3.fromRGB(230, 100, 150),
	Color3.fromRGB(240, 200, 70),
	Color3.fromRGB(235, 235, 235),
}

type PartProps = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Shape: Enum.PartType?,
	Material: Enum.Material?,
	Parent: Instance,
	Shadow: boolean?,
}

local function makePart(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = props.Shadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = props.Shape or Enum.PartType.Block
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Parent = props.Parent
	return part
end

-- Staande cilinder met het midden op `center`.
local function vcyl(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	center: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return makePart({
		Name = name,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, HALF_PI),
		Color = color,
		Shape = Enum.PartType.Cylinder,
		Material = material,
		Parent = parent,
	})
end

local function ball(
	parent: Instance,
	name: string,
	diameter: number,
	center: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return makePart({
		Name = name,
		Size = Vector3.one * diameter,
		CFrame = CFrame.new(center),
		Color = color,
		Shape = Enum.PartType.Ball,
		Material = material,
		Parent = parent,
	})
end

-- Eivorm (bol die je in elke richting kunt uitrekken).
local function blob(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = makePart({ Name = name, Size = size, CFrame = cframe, Color = color, Parent = parent })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Midden van een rechthoek in tegels, als wereld-CFrame.
local function rectCFrame(origin: Vector3, minX: number, maxX: number, minY: number, maxY: number, height: number)
	return CFrame.new(ArenaLayout.toWorld(origin, (minX + maxX) / 2, (minY + maxY) / 2, height))
end

local function rect(
	parent: Instance,
	name: string,
	origin: Vector3,
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material?
): Part
	return makePart({
		Name = name,
		Size = Vector3.new((maxX - minX) * TILE, thickness, (maxY - minY) * TILE),
		CFrame = rectCFrame(origin, minX, maxX, minY, maxY, top - thickness / 2),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

---------------------------------------------------------------------------
-- Torens
---------------------------------------------------------------------------

-- Ring van kanteeltjes bovenop een toren.
local function crenels(parent: Instance, center: Vector3, radius: number, count: number, size: Vector3, color: Color3)
	for i = 0, count - 1 do
		local angle = i / count * math.pi * 2
		makePart({
			Name = "Crenel",
			Size = size,
			CFrame = CFrame.new(center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius)
				* CFrame.Angles(0, -angle, 0),
			Color = color,
			Parent = parent,
		})
	end
end

local function flag(parent: Instance, base: Vector3, height: number, color: Color3)
	vcyl(parent, "FlagPole", 0.3, height, base + Vector3.new(0, height / 2, 0), COLORS.WoodDark)
	ball(parent, "FlagTop", 0.6, base + Vector3.new(0, height + 0.2, 0), COLORS.Gold)
	makePart({
		Name = "Flag",
		Size = Vector3.new(2.2, 1.4, 0.15),
		CFrame = CFrame.new(base + Vector3.new(1.15, height - 0.8, 0)),
		Color = color,
		Parent = parent,
	})
end

local function buildSideTower(model: Model, base: Vector3, team: Color3, forward: number)
	vcyl(model, "Plinth", 9.4, 1.2, base + Vector3.new(0, 0.6, 0), COLORS.StoneDark, Enum.Material.Slate)
	vcyl(model, "Body", 7.6, 5.2, base + Vector3.new(0, 3.8, 0), COLORS.Stone, Enum.Material.Cobblestone)
	vcyl(model, "Ring", 7.9, 0.3, base + Vector3.new(0, 2.6, 0), COLORS.StoneMid)
	vcyl(model, "Ring", 7.9, 0.3, base + Vector3.new(0, 4.1, 0), COLORS.StoneMid)
	vcyl(model, "Band", 8.0, 0.9, base + Vector3.new(0, 5.5, 0), team)
	vcyl(model, "Top", 8.8, 1.0, base + Vector3.new(0, 6.6, 0), COLORS.StoneMid)
	crenels(model, base + Vector3.new(0, 7.6, 0), 3.9, 8, Vector3.new(1.3, 1.1, 1.0), COLORS.Stone)
	-- Poortje aan de voorkant.
	makePart({
		Name = "Door",
		Size = Vector3.new(1.8, 2.4, 0.4),
		CFrame = CFrame.new(base + Vector3.new(0, 2.4, forward * 3.75)),
		Color = COLORS.WoodDark,
		Parent = model,
	})
	ball(model, "DoorArch", 1.8, base + Vector3.new(0, 3.55, forward * 3.7), COLORS.WoodDark)
	-- Kanon.
	ball(model, "Cannon", 2.6, base + Vector3.new(0, 7.7, 0), Color3.fromRGB(70, 68, 86))
	makePart({
		Name = "Barrel",
		Size = Vector3.new(2.6, 1.1, 1.1),
		CFrame = CFrame.new(base + Vector3.new(0, 8.0, forward * 1.5)) * CFrame.Angles(0, HALF_PI, 0),
		Color = Color3.fromRGB(60, 58, 74),
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	makePart({
		Name = "Muzzle",
		Size = Vector3.new(0.4, 1.5, 1.5),
		CFrame = CFrame.new(base + Vector3.new(0, 8.0, forward * 2.75)) * CFrame.Angles(0, HALF_PI, 0),
		Color = team,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	flag(model, base + Vector3.new(-2.6, 7.1, -forward * 2.6), 4, team)
end

local function buildKingTower(model: Model, base: Vector3, team: Color3, forward: number)
	vcyl(model, "Plinth", 12.6, 1.4, base + Vector3.new(0, 0.7, 0), COLORS.StoneDark, Enum.Material.Slate)
	vcyl(model, "Body", 10.6, 6.0, base + Vector3.new(0, 4.4, 0), COLORS.Stone, Enum.Material.Cobblestone)
	vcyl(model, "Ring", 10.9, 0.35, base + Vector3.new(0, 3.0, 0), COLORS.StoneMid)
	vcyl(model, "Ring", 10.9, 0.35, base + Vector3.new(0, 4.8, 0), COLORS.StoneMid)
	vcyl(model, "Band", 11.0, 1.0, base + Vector3.new(0, 6.6, 0), team)
	vcyl(model, "Top", 11.8, 1.2, base + Vector3.new(0, 8.0, 0), COLORS.StoneMid)
	crenels(model, base + Vector3.new(0, 9.1, 0), 5.3, 12, Vector3.new(1.4, 1.2, 1.1), COLORS.Stone)
	makePart({
		Name = "Door",
		Size = Vector3.new(2.6, 3.4, 0.4),
		CFrame = CFrame.new(base + Vector3.new(0, 3.1, forward * 5.25)),
		Color = COLORS.WoodDark,
		Parent = model,
	})
	ball(model, "DoorArch", 2.6, base + Vector3.new(0, 4.75, forward * 5.2), COLORS.WoodDark)

	-- Het koning-brein: twee hersenhelften met kronkels, oogjes en een scheve kroon.
	local brainCenter = base + Vector3.new(0, 11.0, 0)
	for _, sideX in { -1, 1 } do
		blob(
			model,
			"Brain",
			Vector3.new(2.9, 3.4, 4.8),
			CFrame.new(brainCenter + Vector3.new(sideX * 1.3, 0, 0)),
			COLORS.Brain
		)
	end
	makePart({
		Name = "BrainGroove",
		Size = Vector3.new(0.35, 2.9, 4.3),
		CFrame = CFrame.new(brainCenter + Vector3.new(0, 0.35, 0)),
		Color = COLORS.BrainDark,
		Parent = model,
	})
	-- Kronkels: plek op het brein en draaiing (in graden).
	local foldSpots = {
		Vector3.new(-1.5, 1.35, -0.9),
		Vector3.new(-1.2, 1.45, 0.9),
		Vector3.new(1.4, 1.4, -0.6),
		Vector3.new(1.3, 1.35, 1.1),
		Vector3.new(-2.3, 0.4, 0.2),
		Vector3.new(2.3, 0.4, -0.3),
	}
	local foldAngles = { 30, -25, -35, 20, 80, 100 }
	for i, offset in foldSpots do
		blob(
			model,
			"BrainFold",
			Vector3.new(0.45, 0.6, 1.9),
			CFrame.new(brainCenter + offset) * CFrame.Angles(0, math.rad(foldAngles[i]), 0),
			COLORS.BrainDark
		)
	end
	-- Oogjes. De "Lid"-onderdelen zijn de oogleden: de client verbergt ze als de koning wakker wordt.
	for _, sideX in { -1, 1 } do
		local eyeCenter = brainCenter + Vector3.new(sideX * 1.0, -0.3, forward * 2.1)
		ball(model, "Eye", 1.4, eyeCenter, COLORS.White)
		ball(model, "Pupil", 0.75, eyeCenter + Vector3.new(0, -0.05, forward * 0.38), COLORS.Ink)
		ball(model, "Lid", 1.6, eyeCenter, COLORS.Brain)
		makePart({
			Name = "LidLine",
			Size = Vector3.new(1.3, 0.14, 0.2),
			CFrame = CFrame.new(eyeCenter + Vector3.new(0, -0.1, forward * 0.8)),
			Color = COLORS.Ink,
			Parent = model,
		})
	end
	-- Kroon.
	local crownCF = CFrame.new(brainCenter + Vector3.new(0.3, 2.0, 0)) * CFrame.Angles(0, 0, math.rad(-8))
	makePart({
		Name = "Crown",
		Size = Vector3.new(1.0, 3.4, 3.4),
		CFrame = crownCF * CFrame.Angles(0, 0, HALF_PI),
		Color = COLORS.Gold,
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	for i = 0, 4 do
		local angle = i / 5 * math.pi * 2
		makePart({
			Name = "CrownSpike",
			Size = Vector3.new(0.7, 1.2, 0.7),
			CFrame = crownCF
				* CFrame.new(math.cos(angle) * 1.4, 0.9, math.sin(angle) * 1.4)
				* CFrame.Angles(0, -angle, math.rad(45)),
			Color = COLORS.Gold,
			Parent = model,
		})
		ball(
			model,
			"CrownGem",
			0.45,
			(crownCF * CFrame.new(math.cos(angle + 0.6) * 1.72, 0, math.sin(angle + 0.6) * 1.72)).Position,
			if i % 2 == 0 then team else Color3.fromRGB(255, 80, 120),
			Enum.Material.Neon
		)
	end

	flag(model, base + Vector3.new(-5.0, 8.6, -forward * 2.5), 5, team)
	flag(model, base + Vector3.new(4.0, 8.6, -forward * 2.5), 5, team)
end

local function buildTower(parent: Instance, origin: Vector3, spot: ArenaLayout.TowerSpot)
	local model = Instance.new("Model")
	model.Name = spot.Id
	local team = GameConfig.TeamColors[spot.Side]
	local base = ArenaLayout.toWorld(origin, spot.X, spot.Y)
	-- "Voorkant" van de toren: richting de tegenstander.
	local forward = if spot.Side == 1 then -1 else 1

	if spot.IsKing then
		buildKingTower(model, base, team, forward)
	else
		buildSideTower(model, base, team, forward)
	end

	model.PrimaryPart = model:FindFirstChild("Body") :: BasePart
	-- Schalen vanaf de voet van de toren, zodat hij op de grond blijft staan.
	model.WorldPivot = CFrame.new(base)
	model:ScaleTo(if spot.IsKing then ArenaBuilder.KingTowerScale else ArenaBuilder.SideTowerScale)
	model.Parent = parent
end

---------------------------------------------------------------------------
-- Decoratie buiten de arena
---------------------------------------------------------------------------

local function tree(parent: Instance, position: Vector3, random: Random)
	local scale = random:NextNumber(0.8, 1.35)
	local leaf = LEAVES[random:NextInteger(1, #LEAVES)]
	vcyl(parent, "Trunk", 1.4 * scale, 4 * scale, position + Vector3.new(0, 2 * scale, 0), COLORS.Trunk)
	if random:NextNumber() < 0.5 then
		-- Rond bolletjesboompje.
		ball(parent, "Leaves", 6 * scale, position + Vector3.new(0, 6 * scale, 0), leaf)
		ball(
			parent,
			"Leaves",
			4 * scale,
			position + Vector3.new(1.8 * scale, 5 * scale, 0.8 * scale),
			leaf:Lerp(Color3.new(1, 1, 1), 0.12)
		)
		ball(
			parent,
			"Leaves",
			3.6 * scale,
			position + Vector3.new(-1.5 * scale, 7.4 * scale, -0.5 * scale),
			leaf:Lerp(Color3.new(1, 1, 1), 0.08)
		)
	else
		-- Dennetje van steeds kleinere schijven.
		for i = 0, 3 do
			local d = (6.5 - i * 1.5) * scale
			vcyl(
				parent,
				"Leaves",
				d,
				1.6 * scale,
				position + Vector3.new(0, (4 + i * 1.5) * scale, 0),
				leaf:Lerp(Color3.new(0, 0, 0), i * 0.04)
			)
		end
	end
end

local function bush(parent: Instance, position: Vector3, random: Random)
	local leaf = LEAVES[random:NextInteger(1, #LEAVES)]
	for i = 1, 3 do
		local offset = Vector3.new(random:NextNumber(-1.2, 1.2), 0, random:NextNumber(-1.2, 1.2))
		ball(parent, "Bush", random:NextNumber(2, 3.2), position + offset + Vector3.new(0, 0.9, 0), leaf)
	end
	if random:NextNumber() < 0.5 then
		ball(parent, "Berry", 0.5, position + Vector3.new(0.6, 2.1, -0.6), FLOWERS[random:NextInteger(1, #FLOWERS)])
	end
end

local function rock(parent: Instance, position: Vector3, random: Random)
	local size = random:NextNumber(1.5, 3.5)
	makePart({
		Name = "Rock",
		Size = Vector3.new(size * 1.3, size * 0.8, size),
		CFrame = CFrame.new(position + Vector3.new(0, size * 0.3, 0))
			* CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(0, 6), random:NextNumber(-0.3, 0.3)),
		Color = COLORS.Rock:Lerp(Color3.new(1, 1, 1), random:NextNumber(0, 0.2)),
		Material = Enum.Material.Slate,
		Parent = parent,
	})
end

-- Grote snoepkleurige paddenstoel: een vrolijk "brainrot"-accent naast de arena.
local function mushroom(parent: Instance, position: Vector3, random: Random)
	local scale = random:NextNumber(0.8, 1.3)
	local cap = if random:NextNumber() < 0.5 then Color3.fromRGB(255, 90, 120) else Color3.fromRGB(150, 110, 255)
	vcyl(
		parent,
		"Stem",
		1.6 * scale,
		3 * scale,
		position + Vector3.new(0, 1.5 * scale, 0),
		Color3.fromRGB(250, 240, 220)
	)
	blob(
		parent,
		"Cap",
		Vector3.new(5 * scale, 2.6 * scale, 5 * scale),
		CFrame.new(position + Vector3.new(0, 3.3 * scale, 0)),
		cap
	)
	for i = 0, 4 do
		local angle = i / 5 * math.pi * 2 + 0.4
		ball(
			parent,
			"Dot",
			0.8 * scale,
			position + Vector3.new(math.cos(angle) * 1.6 * scale, 4.1 * scale, math.sin(angle) * 1.6 * scale),
			COLORS.White
		)
	end
end

local function buildSurroundings(folder: Instance, origin: Vector3)
	local w, l = ArenaLayout.Width * TILE, ArenaLayout.Length * TILE
	-- Grote grasvlakte onder alles, zodat je de standaard-baseplate niet ziet.
	makePart({
		Name = "Meadow",
		Size = Vector3.new(700, 1, 700),
		CFrame = CFrame.new(origin + Vector3.new(0, 0.2 - 0.5, 0)),
		Color = COLORS.Outside,
		Material = Enum.Material.Grass,
		Parent = folder,
		Shadow = false,
	})
	-- Stenen plein direct rond de muren.
	makePart({
		Name = "Plaza",
		Size = Vector3.new(w + 6 * TILE, 0.4, l + 6 * TILE),
		CFrame = CFrame.new(origin + Vector3.new(0, 0.3, 0)),
		Color = COLORS.Plaza,
		Material = Enum.Material.Slate,
		Parent = folder,
		Shadow = false,
	})

	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = folder
	local random = Random.new(1234)
	local halfW, halfL = w / 2 + 3 * TILE + 3, l / 2 + 3 * TILE + 3

	local function spot(minDistance: number, maxX: number, maxZ: number): Vector3?
		for _ = 1, 20 do
			local x = random:NextNumber(-maxX, maxX)
			local z = random:NextNumber(-maxZ, maxZ)
			if math.abs(x) > halfW + minDistance or math.abs(z) > halfL + minDistance then
				return origin + Vector3.new(x, 0.2, z)
			end
		end
		return nil
	end

	for _ = 1, 70 do
		local p = spot(4, 160, 110)
		if p then
			tree(decor, p, random)
		end
	end
	for _ = 1, 45 do
		local p = spot(1, 120, 90)
		if p then
			bush(decor, p, random)
		end
	end
	for _ = 1, 25 do
		local p = spot(1, 120, 90)
		if p then
			rock(decor, p, random)
		end
	end
	for _ = 1, 4 do
		local p = spot(3, 90, 80)
		if p then
			mushroom(decor, p, random)
		end
	end
	for _ = 1, 25 do
		local p = spot(0.5, 100, 85)
		if p then
			ball(decor, "Flower", 0.7, p + Vector3.new(0, 0.3, 0), FLOWERS[random:NextInteger(1, #FLOWERS)])
		end
	end
end

---------------------------------------------------------------------------
-- De arena zelf
---------------------------------------------------------------------------

function ArenaBuilder.build(origin: Vector3, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("Origin", origin)

	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local riverMin, riverMax = ArenaLayout.RiverMinY, ArenaLayout.RiverMaxY
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = folder

	-- De grond is één doorlopend grasveld per helft, zonder voegen: het raster zie je alleen tijdens het
	-- plaatsen van een kaart (zie Placement). Grote, onregelmatige vlekken lichter en donkerder gras maken
	-- het levendig, alsof de grond met de hand geschilderd is.
	local random = Random.new(42)
	local halves = { { 0, riverMin }, { riverMax, l } }
	for _, half in halves do
		local slab = rect(ground, "Grass", origin, 0, w, half[1], half[2], 0, 2, COLORS.GrassA, Enum.Material.Grass)
		slab.CastShadow = false
	end
	-- Elke soort vlek heeft zijn eigen hoogte (gras < platgelopen < zand), met een klein verschil per vlek
	-- zodat overlappende vlekken niet flikkeren.
	local LAYER_HEIGHT = { GrassPatch = 0.0, Worn = 0.03, Path = 0.06 }
	local layer = 0
	local function disc(name: string, x: number, y: number, diameter: number, color: Color3, material: Enum.Material?)
		layer += 1
		local part = vcyl(
			ground,
			name,
			diameter * TILE,
			0.1,
			ArenaLayout.toWorld(origin, x, y, (LAYER_HEIGHT[name] or 0) + (layer % 10) * 0.002),
			color,
			material or Enum.Material.Grass
		)
		part.CastShadow = false
		return part
	end
	local function shadeOf(base: Color3, amount: number): Color3
		return if amount > 0
			then base:Lerp(Color3.new(1, 1, 0.85), amount)
			else base:Lerp(Color3.new(0, 0.08, 0), -amount)
	end
	for _, half in halves do
		for _ = 1, 16 do
			local y = random:NextNumber(half[1] + 0.5, half[2] - 0.5)
			local x = random:NextNumber(0, w)
			local room = math.min(y - half[1], half[2] - y) * 2
			local diameter = math.min(random:NextNumber(3, 7), room)
			local base = if random:NextNumber() < 0.5 then COLORS.GrassLight else COLORS.GrassDark
			disc("GrassPatch", x, y, diameter, shadeOf(base, random:NextNumber(-0.04, 0.04)))
		end
	end

	-- Zandpaden met zachte, onregelmatige randen: een rij overlappende vlekken in plaats van strakke balken,
	-- met een rand van platgelopen gras eromheen.
	local function path(x1: number, y1: number, x2: number, y2: number, width: number)
		local length = math.max(math.abs(x2 - x1), math.abs(y2 - y1))
		local steps = math.max(1, math.ceil(length / 0.7))
		for pass = 1, 2 do
			for i = 0, steps do
				local t = i / steps
				local x = x1 + (x2 - x1) * t + random:NextNumber(-0.12, 0.12)
				local y = y1 + (y2 - y1) * t + random:NextNumber(-0.12, 0.12)
				local d = width * random:NextNumber(0.9, 1.15)
				if pass == 1 then
					disc("Worn", x, y, d + 0.7, shadeOf(COLORS.Worn, random:NextNumber(-0.03, 0.03)))
				else
					local color = COLORS.Path:Lerp(COLORS.PathDark, random:NextNumber(0, 0.6))
					disc("Path", x, y, d, color, Enum.Material.Sand)
				end
			end
		end
	end
	for _, bx in ArenaLayout.BridgeXs do
		path(bx, 2.6, bx, riverMin + 0.3, 1.7)
		path(bx, riverMax - 0.3, bx, l - 2.6, 1.7)
	end
	path(3.5, 3, 14.5, 3, 1.5)
	path(3.5, l - 3, 14.5, l - 3, 1.5)

	-- Grote stenen platen rond de koningstoren (een "binnenplaats"), met kleine kiertjes.
	for _, side in { 1, 2 } do
		local y0 = if side == 1 then 0 else l - 6
		for row = 0, 2 do
			local slabX = 5.2 + (if row % 2 == 0 then 0 else 1)
			while slabX < 12.8 do
				local slabW = math.min(random:NextNumber(1.6, 2.4), 12.8 - slabX)
				local color = COLORS.Slab:Lerp(COLORS.SlabDark, random:NextNumber(0, 0.7))
				local part = rect(
					ground,
					"Slab",
					origin,
					slabX + 0.06,
					slabX + slabW - 0.06,
					y0 + row * 2 + 0.06,
					y0 + row * 2 + 2 - 0.06,
					0.16 + random:NextNumber(0, 0.04),
					0.3,
					color,
					Enum.Material.Slate
				)
				part.CastShadow = false
				slabX += slabW
			end
		end
	end

	-- Grasplukjes en bloemetjes voor detail (niet op de paden).
	for _ = 1, 50 do
		local x, y = random:NextNumber(0.4, w - 0.4), random:NextNumber(0.5, l - 0.5)
		local onPath = math.abs(x - 3.5) < 1.3 or math.abs(x - 14.5) < 1.3 or ArenaLayout.isInRiver(y)
		if not onPath and math.abs(y - riverMin) > 0.8 and math.abs(y - riverMax) > 0.8 then
			local tuft = ArenaLayout.toWorld(origin, x, y, 0.15)
			for k = 0, 2 do
				blob(
					ground,
					"Tuft",
					Vector3.new(0.35, 0.9, 0.35),
					CFrame.new(tuft + Vector3.new((k - 1) * 0.3, 0.2, random:NextNumber(-0.2, 0.2)))
						* CFrame.Angles(0, 0, (k - 1) * 0.4),
					COLORS.GrassDark
				)
			end
			if random:NextNumber() < 0.3 then
				ball(ground, "Flower", 0.5, tuft + Vector3.new(0.2, 0.7, 0), FLOWERS[random:NextInteger(1, #FLOWERS)])
			end
		end
	end

	-- Rivier: fel, helder water als blikvanger midden in het veld, met stroomstreepjes, schuim en
	-- dikke ronde stenen langs de oevers. Hij loopt door tot buiten de muren.
	rect(folder, "RiverBed", origin, -1, w + 1, riverMin, riverMax, -1.0, 1, COLORS.RiverBed)
	local water = rect(
		folder,
		"River",
		origin,
		-1,
		w + 1,
		riverMin,
		riverMax,
		-0.3,
		0.3,
		COLORS.Water,
		Enum.Material.SmoothPlastic
	)
	water.Transparency = 0.08
	water.CastShadow = false
	for _ = 1, 14 do
		local x = random:NextNumber(0, w - 2)
		local y = random:NextNumber(riverMin + 0.35, riverMax - 0.35)
		local streak = rect(
			folder,
			"Flow",
			origin,
			x,
			x + random:NextNumber(1, 2.5),
			y - 0.05,
			y + 0.05,
			-0.27,
			0.05,
			COLORS.WaterLight
		)
		streak.Transparency = 0.3
		streak.CastShadow = false
	end
	for _, edgeY in { riverMin, riverMax } do
		local inward = if edgeY == riverMin then 1 else -1
		local foam = rect(
			folder,
			"Foam",
			origin,
			-1,
			w + 1,
			edgeY + inward * 0.05 - 0.15,
			edgeY + inward * 0.05 + 0.15,
			-0.26,
			0.05,
			COLORS.Foam
		)
		foam.Transparency = 0.15
		foam.CastShadow = false
		rect(folder, "Bank", origin, -1, w + 1, edgeY - 0.1, edgeY + 0.1, 0.1, 1.1, COLORS.Bank, Enum.Material.Slate)
		local x = -0.6
		while x < w + 0.6 do
			local nearBridge = false
			for _, bx in ArenaLayout.BridgeXs do
				if math.abs(x - bx) < ArenaLayout.BridgeHalfWidth + 0.3 then
					nearBridge = true
				end
			end
			local size = random:NextNumber(0.45, 0.7)
			if not nearBridge then
				blob(
					folder,
					"BankStone",
					Vector3.new(size * TILE, size * TILE * 0.55, size * TILE * 0.8),
					CFrame.new(ArenaLayout.toWorld(origin, x, edgeY - inward * 0.05, 0.05))
						* CFrame.Angles(0, random:NextNumber(-0.4, 0.4), 0),
					COLORS.Bank:Lerp(Color3.new(1, 1, 1), random:NextNumber(0, 0.18))
				)
			end
			x += size * 0.85
		end
	end
	-- Waterlelies.
	for _, lily in { { 1.5, 15.7 }, { 8.2, 16.4 }, { 10.4, 15.6 }, { 16.8, 16.3 } } do
		makePart({
			Name = "LilyPad",
			Size = Vector3.new(0.15, 2.2, 2.2),
			CFrame = CFrame.new(ArenaLayout.toWorld(origin, lily[1], lily[2], -0.15)) * CFrame.Angles(0, 0, HALF_PI),
			Color = Color3.fromRGB(80, 180, 90),
			Shape = Enum.PartType.Cylinder,
			Parent = folder,
		})
	end

	-- Houten bruggen met planken, balken, palen en leuningen.
	for _, bx in ArenaLayout.BridgeXs do
		local bridge = Instance.new("Model")
		bridge.Name = "Bridge"
		bridge.Parent = folder
		local half = ArenaLayout.BridgeHalfWidth
		local y1, y2 = riverMin - 0.5, riverMax + 0.5
		local plankCount = 8
		for i = 0, plankCount - 1 do
			local a = y1 + (y2 - y1) * i / plankCount
			local b = y1 + (y2 - y1) * (i + 1) / plankCount
			rect(
				bridge,
				"Plank",
				origin,
				bx - half,
				bx + half,
				a + 0.03,
				b - 0.03,
				0.35,
				0.4,
				if i % 2 == 0 then COLORS.Wood else COLORS.WoodLight
			)
		end
		for _, sideX in { -1, 1 } do
			local edgeX = bx + sideX * (half + 0.05)
			rect(bridge, "Beam", origin, edgeX - 0.15, edgeX + 0.15, y1, y2, 0.7, 0.7, COLORS.WoodDark)
			for _, postY in { y1 + 0.15, (y1 + y2) / 2, y2 - 0.15 } do
				local postBase = ArenaLayout.toWorld(origin, edgeX, postY)
				vcyl(bridge, "Post", 0.8, 2.4, postBase + Vector3.new(0, 1.0, 0), COLORS.WoodDark)
				ball(bridge, "PostCap", 0.95, postBase + Vector3.new(0, 2.3, 0), COLORS.Wood)
			end
			rect(bridge, "Rail", origin, edgeX - 0.08, edgeX + 0.08, y1 + 0.15, y2 - 0.15, 1.9, 0.35, COLORS.Wood)
		end
	end

	-- Stenen muurtjes rondom, met kanteeltjes en hoektorentjes in de teamkleur.
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = folder
	local wallTop = 2.2
	local function wall(minX: number, maxX: number, minY: number, maxY: number)
		rect(walls, "Wall", origin, minX, maxX, minY, maxY, wallTop, 3.2, COLORS.StoneMid, Enum.Material.Cobblestone)
		rect(
			walls,
			"WallCap",
			origin,
			minX - 0.08,
			maxX + 0.08,
			minY - 0.08,
			maxY + 0.08,
			wallTop + 0.3,
			0.3,
			COLORS.Stone
		)
		local alongX = (maxX - minX) > (maxY - minY)
		local length = if alongX then maxX - minX else maxY - minY
		local count = math.floor(length / 2)
		for i = 0, count - 1 do
			local t = (i + 0.5) / count
			local cx = if alongX then minX + (maxX - minX) * t else (minX + maxX) / 2
			local cy = if alongX then (minY + maxY) / 2 else minY + (maxY - minY) * t
			rect(walls, "Crenel", origin, cx - 0.3, cx + 0.3, cy - 0.3, cy + 0.3, wallTop + 1.1, 0.8, COLORS.Stone)
		end
	end
	wall(-0.8, 0, -0.8, l + 0.8)
	wall(w, w + 0.8, -0.8, l + 0.8)
	wall(0, w, -0.8, 0)
	wall(0, w, l, l + 0.8)
	for _, cornerSpot in { { -0.4, -0.4, 1 }, { w + 0.4, -0.4, 1 }, { -0.4, l + 0.4, 2 }, { w + 0.4, l + 0.4, 2 } } do
		local base = ArenaLayout.toWorld(origin, cornerSpot[1], cornerSpot[2])
		local team = GameConfig.TeamColors[cornerSpot[3]]
		vcyl(walls, "CornerTower", 4.2, 4.6, base + Vector3.new(0, 1.7, 0), COLORS.Stone)
		vcyl(walls, "CornerRoof", 4.8, 0.8, base + Vector3.new(0, 4.3, 0), team)
		vcyl(walls, "CornerRoof", 3.4, 0.8, base + Vector3.new(0, 5.1, 0), team)
		vcyl(walls, "CornerRoof", 2.0, 0.8, base + Vector3.new(0, 5.9, 0), team)
		ball(walls, "CornerTop", 0.9, base + Vector3.new(0, 6.6, 0), COLORS.Gold)
	end

	-- Pilaren met een gouden bol langs de lange muren, en vaandels in de teamkleur aan de binnenkant.
	for _, wallX in { -0.4, w + 0.4 } do
		for _, pillarY in { 4, 10, 22, 28 } do
			local team = GameConfig.TeamColors[if pillarY < l / 2 then 1 else 2]
			local base = ArenaLayout.toWorld(origin, wallX, pillarY)
			vcyl(walls, "Pillar", 3.2, 4.6, base + Vector3.new(0, 2.3, 0), COLORS.Stone, Enum.Material.Cobblestone)
			vcyl(walls, "PillarCap", 3.7, 0.7, base + Vector3.new(0, 4.8, 0), COLORS.StoneMid)
			ball(walls, "PillarOrb", 1.6, base + Vector3.new(0, 5.8, 0), COLORS.Gold)
			local inward = if wallX < 0 then 1 else -1
			makePart({
				Name = "Banner",
				Size = Vector3.new(0.2, 3.0, 2.0),
				CFrame = CFrame.new(base + Vector3.new(inward * 1.85, 2.6, 0)),
				Color = team,
				Parent = walls,
			})
			makePart({
				Name = "BannerTrim",
				Size = Vector3.new(0.25, 0.35, 2.2),
				CFrame = CFrame.new(base + Vector3.new(inward * 1.87, 4.0, 0)),
				Color = COLORS.Gold,
				Parent = walls,
			})
		end
	end
	-- Grote brein-beelden naast de rivier: het herkenningspunt van deze arena.
	for _, statueX in { -3.2, w + 3.2 } do
		local base = ArenaLayout.toWorld(origin, statueX, (riverMin + riverMax) / 2)
		vcyl(walls, "StatueBase", 7, 2.4, base + Vector3.new(0, 1.2, 0), COLORS.StoneMid, Enum.Material.Cobblestone)
		vcyl(walls, "StatueTop", 7.6, 0.6, base + Vector3.new(0, 2.6, 0), COLORS.Stone)
		local facing = if statueX < 0 then 1 else -1
		for _, half in { -1, 1 } do
			blob(
				walls,
				"StatueBrain",
				Vector3.new(4, 4.6, 3.2),
				CFrame.new(base + Vector3.new(0, 5.2, half * 1.5)),
				COLORS.Brain
			)
		end
		for k = -1, 1 do
			blob(
				walls,
				"StatueFold",
				Vector3.new(0.6, 0.8, 2.4),
				CFrame.new(base + Vector3.new(k * 1.1, 7.3, -1.4 + (k + 1) * 1.2)) * CFrame.Angles(0, 0.6 * k, 0),
				COLORS.BrainDark
			)
		end
		for _, eyeZ in { -1.2, 1.2 } do
			local eye = base + Vector3.new(facing * 1.9, 5.2, eyeZ)
			ball(walls, "StatueEye", 1.3, eye, COLORS.White)
			ball(walls, "StatuePupil", 0.65, eye + Vector3.new(facing * 0.4, 0, 0), COLORS.Ink)
		end
	end

	buildSurroundings(folder, origin)

	local towers = Instance.new("Folder")
	towers.Name = "Towers"
	towers.Parent = folder
	for _, spot in ArenaLayout.Towers do
		buildTower(towers, origin, spot)
	end

	folder.Parent = Workspace
	return folder
end

-- Vervangt een toren door een hoopje puin met een omgevallen vlaggetje.
function ArenaBuilder.destroyTower(arena: Folder, towerId: string)
	local towers = arena:FindFirstChild("Towers")
	local model = towers and towers:FindFirstChild(towerId)
	if not (model and model:IsA("Model")) then
		return
	end
	local origin = arena:GetAttribute("Origin")
	local spot: ArenaLayout.TowerSpot? = nil
	for _, s in ArenaLayout.Towers do
		if s.Id == towerId then
			spot = s
		end
	end
	if not (spot and typeof(origin) == "Vector3") then
		return
	end
	local groundPosition = ArenaLayout.toWorld(origin, spot.X, spot.Y)
	local radius = if spot.IsKing then 5.5 else 4

	for _, child in model:GetChildren() do
		child:Destroy()
	end
	vcyl(model, "Scorch", radius * 2.4, 0.15, groundPosition + Vector3.new(0, 0.08, 0), Color3.fromRGB(70, 62, 70))
	local rubble = vcyl(model, "Rubble", radius * 1.8, 1.2, groundPosition + Vector3.new(0, 0.6, 0), COLORS.StoneDark)
	local random = Random.new()
	for i = 1, 7 do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(0.5, radius)
		local size = random:NextNumber(1.2, 2.4)
		makePart({
			Name = "Rock",
			Size = Vector3.new(size, size * 0.8, size),
			CFrame = CFrame.new(
				groundPosition + Vector3.new(math.cos(angle) * distance, 1.3, math.sin(angle) * distance)
			) * CFrame.Angles(random:NextNumber(0, 3), random:NextNumber(0, 3), 0),
			Color = if i % 2 == 0 then COLORS.Stone else COLORS.StoneMid,
			Parent = model,
		})
	end
	-- Omgevallen vlaggetje in de teamkleur.
	local team = GameConfig.TeamColors[spot.Side]
	makePart({
		Name = "FallenPole",
		Size = Vector3.new(4, 0.3, 0.3),
		CFrame = CFrame.new(groundPosition + Vector3.new(0.5, 1.6, 0.8)) * CFrame.Angles(0, 0.6, math.rad(20)),
		Color = COLORS.WoodDark,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	makePart({
		Name = "FallenFlag",
		Size = Vector3.new(1.8, 0.15, 1.3),
		CFrame = CFrame.new(groundPosition + Vector3.new(1.8, 2.1, 0.0)) * CFrame.Angles(0, 0.6, math.rad(20)),
		Color = team,
		Parent = model,
	})
	model.PrimaryPart = rubble
	model:SetAttribute("Destroyed", true)
end

return ArenaBuilder
