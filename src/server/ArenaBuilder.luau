--!strict
-- Bouwt de arena met blokken in Workspace: gras, rivier, bruggen en zes torens.
-- Dit zijn placeholders. In fase 4 vervangen we dit door echte arena-modellen uit Studio.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local ArenaBuilder = {}

local TILE = ArenaLayout.TileSize

local GRASS_LIGHT = Color3.fromRGB(120, 200, 90)
local GRASS_DARK = Color3.fromRGB(105, 185, 80)
local RIVER = Color3.fromRGB(70, 170, 240)
local BRIDGE = Color3.fromRGB(170, 115, 70)
local WALL = Color3.fromRGB(95, 80, 120)
local STONE = Color3.fromRGB(200, 195, 210)
local GOLD = Color3.fromRGB(255, 205, 60)

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Shape: Enum.PartType?,
	Material: Enum.Material?,
	Parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = true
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

-- Midden van een rechthoek in tegels, als wereld-CFrame.
local function rectCFrame(origin: Vector3, minX: number, maxX: number, minY: number, maxY: number, height: number)
	local center = ArenaLayout.toWorld(origin, (minX + maxX) / 2, (minY + maxY) / 2, height)
	return CFrame.new(center)
end

local function buildTower(parent: Instance, origin: Vector3, spot: ArenaLayout.TowerSpot)
	local model = Instance.new("Model")
	model.Name = spot.Id

	local teamColor = GameConfig.TeamColors[spot.Side]
	local size = ArenaLayout.towerRadius(spot.IsKing) * 2 * TILE
	local height = if spot.IsKing then 9 else 7
	local base = ArenaLayout.toWorld(origin, spot.X, spot.Y)

	local body = makePart({
		Name = "Body",
		Size = Vector3.new(size - 1, height, size - 1),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)),
		Color = STONE,
		Parent = model,
	})
	makePart({
		Name = "Band",
		Size = Vector3.new(size - 0.6, 1.4, size - 0.6),
		CFrame = CFrame.new(base + Vector3.new(0, height * 0.55, 0)),
		Color = teamColor,
		Parent = model,
	})
	makePart({
		Name = "Top",
		Size = Vector3.new(size, 1.2, size),
		CFrame = CFrame.new(base + Vector3.new(0, height + 0.6, 0)),
		Color = teamColor,
		Parent = model,
	})

	if spot.IsKing then
		-- Kroontje van vier gouden blokjes.
		local offset = size / 2 - 1.2
		for _, corner in { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) } do
			makePart({
				Name = "Crown",
				Size = Vector3.new(1.6, 2.2, 1.6),
				CFrame = CFrame.new(base + Vector3.new(0, height + 2.3, 0) + corner * offset),
				Color = GOLD,
				Material = Enum.Material.Neon,
				Parent = model,
			})
		end
	else
		makePart({
			Name = "Turret",
			Size = Vector3.new(2.6, 2.6, 2.6),
			CFrame = CFrame.new(base + Vector3.new(0, height + 2.4, 0)),
			Color = Color3.fromRGB(70, 70, 80),
			Shape = Enum.PartType.Ball,
			Parent = model,
		})
	end

	model.PrimaryPart = body
	model:SetAttribute("TowerHeight", height + 3)
	model.Parent = parent
end

function ArenaBuilder.build(origin: Vector3, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name

	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local groundThickness = 2
	local groundY = -groundThickness / 2

	-- Gras in strepen, zodat je de tegels een beetje ziet.
	for row = 0, l - 1 do
		if row < ArenaLayout.RiverMinY or row >= ArenaLayout.RiverMaxY then
			makePart({
				Name = "Grass",
				Size = Vector3.new(w * TILE, groundThickness, TILE),
				CFrame = rectCFrame(origin, 0, w, row, row + 1, groundY),
				Color = if row % 2 == 0 then GRASS_LIGHT else GRASS_DARK,
				Parent = folder,
			})
		end
	end

	-- Rivier, iets lager dan het gras.
	local riverLength = ArenaLayout.RiverMaxY - ArenaLayout.RiverMinY
	makePart({
		Name = "River",
		Size = Vector3.new(w * TILE, groundThickness, riverLength * TILE),
		CFrame = rectCFrame(origin, 0, w, ArenaLayout.RiverMinY, ArenaLayout.RiverMaxY, groundY - 0.8),
		Color = RIVER,
		Material = Enum.Material.Glass,
		Parent = folder,
	})

	-- Bruggen.
	for _, bx in ArenaLayout.BridgeXs do
		local half = ArenaLayout.BridgeHalfWidth
		makePart({
			Name = "Bridge",
			Size = Vector3.new(half * 2 * TILE, 0.8, (riverLength + 0.6) * TILE),
			CFrame = rectCFrame(
				origin,
				bx - half,
				bx + half,
				ArenaLayout.RiverMinY - 0.3,
				ArenaLayout.RiverMaxY + 0.3,
				0
			),
			Color = BRIDGE,
			Material = Enum.Material.WoodPlanks,
			Parent = folder,
		})
	end

	-- Lage muurtjes rondom.
	local wallHeight = 2.5
	makePart({
		Name = "Wall",
		Size = Vector3.new(TILE, wallHeight, (l + 2) * TILE),
		CFrame = rectCFrame(origin, -1, 0, -1, l + 1, wallHeight / 2 - 1),
		Color = WALL,
		Parent = folder,
	})
	makePart({
		Name = "Wall",
		Size = Vector3.new(TILE, wallHeight, (l + 2) * TILE),
		CFrame = rectCFrame(origin, w, w + 1, -1, l + 1, wallHeight / 2 - 1),
		Color = WALL,
		Parent = folder,
	})
	makePart({
		Name = "Wall",
		Size = Vector3.new(w * TILE, wallHeight, TILE),
		CFrame = rectCFrame(origin, 0, w, -1, 0, wallHeight / 2 - 1),
		Color = WALL,
		Parent = folder,
	})
	makePart({
		Name = "Wall",
		Size = Vector3.new(w * TILE, wallHeight, TILE),
		CFrame = rectCFrame(origin, 0, w, l, l + 1, wallHeight / 2 - 1),
		Color = WALL,
		Parent = folder,
	})

	local towers = Instance.new("Folder")
	towers.Name = "Towers"
	towers.Parent = folder
	for _, spot in ArenaLayout.Towers do
		buildTower(towers, origin, spot)
	end

	folder.Parent = Workspace
	return folder
end

-- Vervangt een toren door een hoopje puin.
function ArenaBuilder.destroyTower(arena: Folder, towerId: string)
	local towers = arena:FindFirstChild("Towers")
	local model = towers and towers:FindFirstChild(towerId)
	if not (model and model:IsA("Model")) then
		return
	end
	local pivot = model:GetPivot()
	local size = model:GetExtentsSize()
	local groundPosition = Vector3.new(pivot.Position.X, pivot.Position.Y - size.Y / 2, pivot.Position.Z)

	for _, child in model:GetChildren() do
		child:Destroy()
	end
	local rubble = makePart({
		Name = "Rubble",
		Size = Vector3.new(size.X * 0.9, 1.5, size.Z * 0.9),
		CFrame = CFrame.new(groundPosition + Vector3.new(0, 0.75, 0)),
		Color = Color3.fromRGB(90, 85, 95),
		Material = Enum.Material.Slate,
		Parent = model,
	})
	for i = 1, 4 do
		makePart({
			Name = "Rock",
			Size = Vector3.new(1.5, 1.5, 1.5) * (0.8 + math.random() * 0.8),
			CFrame = CFrame.new(
				groundPosition
					+ Vector3.new((math.random() - 0.5) * size.X * 0.7, 1.6, (math.random() - 0.5) * size.Z * 0.7)
			) * CFrame.Angles(math.random() * 3, math.random() * 3, 0),
			Color = if i % 2 == 0 then Color3.fromRGB(120, 115, 125) else Color3.fromRGB(70, 65, 75),
			Material = Enum.Material.Slate,
			Parent = model,
		})
	end
	model.PrimaryPart = rubble
	model:SetAttribute("Destroyed", true)
end

return ArenaBuilder
