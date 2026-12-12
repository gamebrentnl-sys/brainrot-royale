--!strict
-- Kleine bouwhulpjes voor de arena (vloer, torens, decor): blokken, cilinders, bollen en wiggen.
-- Alles is verankerd, niet aanklikbaar, zonder botsingen en zonder echte schaduw (zie SceneLighting).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)

local ArenaParts = {}

local TILE = ArenaLayout.TileSize
local HALF_PI = math.pi / 2

export type PartProps = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Shape: Enum.PartType?,
	Material: Enum.Material?,
	Parent: Instance,
	Transparency: number?,
}

function ArenaParts.make(props: PartProps): Part
	local part = Instance.new("Part")
	part.Name = props.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Shape = props.Shape or Enum.PartType.Block
	-- Effen plastic: Roblox-materialen (gras, steen) tonen hun structuur alleen dichtbij en op hoge kwaliteit.
	-- Neon alleen voor dingen die zelf licht geven (lantaarns, lava, neonborden).
	part.Material = if props.Material == Enum.Material.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color
	part.Transparency = props.Transparency or 0
	part.Parent = props.Parent
	return part
end

-- Rechthoekig blok met het midden op `center`.
function ArenaParts.box(
	parent: Instance,
	name: string,
	size: Vector3,
	center: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return ArenaParts.make({
		Name = name,
		Size = size,
		CFrame = CFrame.new(center),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- Blok met een eigen CFrame (voor schuine of gedraaide stukken).
function ArenaParts.block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return ArenaParts.make({
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- Staande cilinder met het midden op `center`.
function ArenaParts.vcyl(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	center: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return ArenaParts.make({
		Name = name,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, HALF_PI),
		Color = color,
		Shape = Enum.PartType.Cylinder,
		Material = material,
		Parent = parent,
	})
end

-- Liggende cilinder langs een richting (bijv. een balk of een touw).
function ArenaParts.hcyl(
	parent: Instance,
	name: string,
	diameter: number,
	from: Vector3,
	to: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local length = (to - from).Magnitude
	return ArenaParts.make({
		Name = name,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, HALF_PI, 0),
		Color = color,
		Shape = Enum.PartType.Cylinder,
		Material = material,
		Parent = parent,
	})
end

function ArenaParts.ball(
	parent: Instance,
	name: string,
	diameter: number,
	center: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	return ArenaParts.make({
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
function ArenaParts.blob(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = ArenaParts.make({
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = color,
		Material = material,
		Parent = parent,
	})
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Wig (schuin vlak): de schuine kant loopt omhoog naar -Z van de CFrame.
function ArenaParts.wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return ArenaParts.make({
		Name = name,
		Size = size,
		CFrame = cframe,
		Color = color,
		Shape = Enum.PartType.Wedge,
		Material = material,
		Parent = parent,
	})
end

-- Midden van een rechthoek in tegels, als wereld-CFrame.
function ArenaParts.rectCFrame(
	origin: Vector3,
	minX: number,
	maxX: number,
	minY: number,
	maxY: number,
	height: number
): CFrame
	return CFrame.new(ArenaLayout.toWorld(origin, (minX + maxX) / 2, (minY + maxY) / 2, height))
end

-- Plat blok over een rechthoek in tegels; `top` is de hoogte van de bovenkant boven de vloer.
function ArenaParts.rect(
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
	return ArenaParts.make({
		Name = name,
		Size = Vector3.new((maxX - minX) * TILE, thickness, (maxY - minY) * TILE),
		CFrame = ArenaParts.rectCFrame(origin, minX, maxX, minY, maxY, top - thickness / 2),
		Color = color,
		Material = material,
		Parent = parent,
	})
end

-- Zacht lampje (alleen voor echte lichtbronnen; houd het aantal klein).
function ArenaParts.light(part: BasePart, color: Color3, range: number, brightness: number?)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness or 1.2
	light.Shadows = false
	light.Parent = part
end

-- Kleur iets lichter (t > 0) of donkerder (t < 0) maken.
function ArenaParts.shade(color: Color3, t: number): Color3
	if t >= 0 then
		return color:Lerp(Color3.new(1, 1, 1), t)
	end
	return color:Lerp(Color3.new(0, 0, 0), -t)
end

return ArenaParts
