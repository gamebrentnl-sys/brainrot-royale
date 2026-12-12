--!strict
-- Gebakken arena in Clash Royale-stijl (gemaakt in Blender met tools/arena3d).
--
-- Zo doet Supercell het: de arena wordt in 3D gebouwd, één keer met een echte lichtopstelling uitgerekend, en dat
-- licht wordt in de plaatjes "gebakken". In de game brandt daarna geen lamp meer: elk stuk laat gewoon zijn plaatje
-- zien, met zachte schaduwen, donkere naden en lichte randjes er al in. Wij doen precies hetzelfde in Blender;
-- deze module zet de stukken op de goede plek.
--
-- Wat de game nodig heeft: in ReplicatedStorage > ArtModels een model "Arena<nummer>" (bijv. "Arena1" voor
-- Sakura School), gemaakt door assets/arenas/arena<nummer>/Arena<nummer>.fbx te importeren. Staat het er niet,
-- dan bouwt ArenaBuilder gewoon de arena van blokjes (er gaat dus nooit iets stuk).
--
-- Inhoud van de kit (namen uit Blender):
--   Floor_*, River_*, Bridge_*, Walls_*, Rim_*, Decor_*, FieldDecor  vaste stukken
--   SideTower_Blue/Red, KingTower_Blue/Red (+ _Lid, + _Shadow)        torens (sjablonen)
--   Rubble_Side/King (+ _Shadow)                                       puin na het verwoesten
--   Mark_O, Mark_X, Mark_Z                                             ijkpunten: daarmee zetten we schaal en plek
--                                                                       goed, wat de importer er ook mee doet
-- De sjablonen staan op de plek van B_Left/B_King (blauw) en R_Left/R_King (rood); het puin op B_Left/B_King.
-- Voor de andere torenplekken schuiven we een kopie op.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local BakedArena = {}

-- Hoogte (boven de vloer) waar schoten vandaan komen en waar de levensbalk boven hangt.
BakedArena.SideTowerTop = 9.5
BakedArena.KingTowerTop = 12.5

local MARK_DISTANCE = 30 -- studs tussen Mark_O en Mark_X / Mark_Z in Blender

-- Op welke torenplek staat elk sjabloon in de kit?
local BUILT_AT: { [string]: string } = {
	SideTower_Blue = "B_Left",
	KingTower_Blue = "B_King",
	SideTower_Red = "R_Left",
	KingTower_Red = "R_King",
	Rubble_Side = "B_Left",
	Rubble_King = "B_King",
}

-- Wat staat er waar? Per gebouwde arena (Folder) bewaren we de kit en hoe die op de wereld ligt.
type Kit = {
	Parts: { [string]: BasePart },
	Frame: CFrame, -- kit-ruimte (Blender-assen, maal Scale) -> plek van de template
	Scale: number,
	Origin: Vector3,
}
local kits: { [Instance]: Kit } = setmetatable({}, { __mode = "k" }) :: any

local function enabled(): boolean
	return GameConfig.BakedArena.Enabled == true
end

-- Naam zonder hoofdletters en zonder ".001" die Blender of de importer er soms achter zet.
local function normalize(name: string): string
	local lower = string.lower(name)
	return (string.gsub(lower, "%.%d+$", ""))
end

-- Zoekt het kit-model "Arena<index>" in ReplicatedStorage > ArtModels.
function BakedArena.template(index: number): Instance?
	if not enabled() then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild("ArtModels")
	if not folder then
		return nil
	end
	local wanted = `arena{index}`
	for _, descendant in folder:GetDescendants() do
		if normalize(descendant.Name) == wanted and (descendant:IsA("Model") or descendant:IsA("Folder")) then
			return descendant
		end
	end
	return nil
end

local function readKit(template: Instance, origin: Vector3): Kit?
	local parts: { [string]: BasePart } = {}
	for _, descendant in template:GetDescendants() do
		if descendant:IsA("BasePart") then
			parts[normalize(descendant.Name)] = descendant
		end
	end
	local o, x, z = parts["mark_o"], parts["mark_x"], parts["mark_z"]
	if not (o and x and z) then
		warn("[Aura Royale] Gebakken arena mist de ijkpunten Mark_O/Mark_X/Mark_Z; ik gebruik de gewone arena.")
		return nil
	end
	local ex = x.Position - o.Position
	local ez = z.Position - o.Position
	local scale = ex.Magnitude / MARK_DISTANCE
	if scale < 1e-3 or ez.Magnitude < 1e-3 then
		return nil
	end
	-- Assen van de kit zoals ze na het importeren liggen (meestal gewoon X, Y, Z met schaal 1).
	local right = ex.Unit
	local back = (ez - right * ez:Dot(right)).Unit
	local up = back:Cross(right)
	return {
		Parts = parts,
		Frame = CFrame.fromMatrix(o.Position, right, up, back),
		Scale = scale,
		Origin = origin,
	}
end

local function prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0
	if part:IsA("MeshPart") then
		-- Volle detail ook van ver weg (de spelcamera hangt honderden studs boven de arena).
		pcall(function()
			part.RenderFidelity = Enum.RenderFidelity.Precise
		end)
	end
	-- Schaduwkaarten zijn half doorzichtig: het plaatje heeft een alfakanaal. Een heel klein beetje
	-- Transparency zet ze in de doorzichtige tekenronde (na de vloer), zodat ze er netjes overheen vallen.
	-- Alle andere stukken zijn helemaal dicht (hun plaatje heeft geen alfakanaal): die horen in de gewone,
	-- dichte tekenronde, ook als de importer ze toch op "doorzichtig" heeft gezet.
	local isShadow = string.find(string.lower(part.Name), "shadow") ~= nil
	part.Transparency = if isShadow then 0.02 else 0
	local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
	if appearance then
		pcall(function()
			(appearance :: any).AlphaMode = if isShadow then Enum.AlphaMode.Transparency else Enum.AlphaMode.Overlay
		end)
	end
end

-- Kopieert één stuk uit de kit naar de wereld, `delta` studs opgeschoven.
local function place(kit: Kit, name: string, parent: Instance, delta: Vector3?): BasePart?
	local source = kit.Parts[normalize(name)]
	if not source then
		return nil
	end
	local rel = kit.Frame:ToObjectSpace(source.CFrame)
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	part.Size = source.Size / kit.Scale
	part.CFrame = CFrame.new(kit.Origin + rel.Position / kit.Scale + (delta or Vector3.zero)) * rel.Rotation
	part.Name = name
	prepare(part)
	part.Parent = parent
	return part
end

local function spotById(id: string): ArenaLayout.TowerSpot?
	for _, spot in ArenaLayout.Towers do
		if spot.Id == id then
			return spot
		end
	end
	return nil
end

-- Hoeveel moet een sjabloon opschuiven om op `spot` te staan?
local function shift(kit: Kit, template: string, spot: ArenaLayout.TowerSpot): Vector3
	local from = spotById(BUILT_AT[template])
	if not from then
		return Vector3.zero
	end
	return ArenaLayout.toWorld(kit.Origin, spot.X, spot.Y) - ArenaLayout.toWorld(kit.Origin, from.X, from.Y)
end

local function isTemplate(name: string): boolean
	return string.find(name, "^sidetower_") ~= nil
		or string.find(name, "^kingtower_") ~= nil
		or string.find(name, "^rubble_") ~= nil
		or string.find(name, "^mark_") ~= nil
end

local function buildTower(kit: Kit, spot: ArenaLayout.TowerSpot, towers: Instance, shadows: Instance)
	local team = if spot.Side == 1 then "Blue" else "Red"
	local name = (if spot.IsKing then "KingTower_" else "SideTower_") .. team
	local delta = shift(kit, name, spot)
	local model = Instance.new("Model")
	model.Name = spot.Id
	local body = place(kit, name, model, delta)
	if body then
		body.Name = "Body"
		model.PrimaryPart = body
	end
	-- Het luikje voor het raam van de koning ("Lid"): BattleRenderer maakt het onzichtbaar als hij wakker wordt.
	local lid = place(kit, name .. "_Lid", model, delta)
	if lid then
		lid.Name = "Lid"
	end
	model.WorldPivot = CFrame.new(ArenaLayout.toWorld(kit.Origin, spot.X, spot.Y))
	model.Parent = towers
	-- De schaduw ligt los op de grond (niet in het model), anders flitst hij mee wit bij een klap.
	local shadow = place(kit, name .. "_Shadow", shadows, delta)
	if shadow then
		shadow.Name = spot.Id
	end
end

-- Bouwt de gebakken stukken in `folder`. Geeft false terug als er geen (bruikbare) kit is; dan bouwt
-- ArenaBuilder de gewone arena.
function BakedArena.build(folder: Folder, origin: Vector3, index: number): boolean
	local template = BakedArena.template(index)
	if not template then
		return false
	end
	local kit = readKit(template, origin)
	if not kit then
		return false
	end
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = folder
	for key, source in kit.Parts do
		if not isTemplate(key) then
			place(kit, source.Name, ground, nil)
		end
	end
	local towers = Instance.new("Folder")
	towers.Name = "Towers"
	towers.Parent = folder
	local shadows = Instance.new("Folder")
	shadows.Name = "TowerShadows"
	shadows.Parent = folder
	for _, spot in ArenaLayout.Towers do
		buildTower(kit, spot, towers, shadows)
	end
	kits[folder] = kit
	folder:SetAttribute("Baked", true)
	folder:SetAttribute("SideTowerTop", BakedArena.SideTowerTop)
	folder:SetAttribute("KingTowerTop", BakedArena.KingTowerTop)
	return true
end

-- Vervangt een toren door gebakken puin (met een eigen, kleinere schaduw).
function BakedArena.destroyTower(arena: Folder, towerId: string): boolean
	local kit = kits[arena]
	local spot = spotById(towerId)
	local towers = arena:FindFirstChild("Towers")
	local model = towers and towers:FindFirstChild(towerId)
	if not (kit and spot and model and model:IsA("Model")) then
		return false
	end
	for _, child in model:GetChildren() do
		child:Destroy()
	end
	local name = if spot.IsKing then "Rubble_King" else "Rubble_Side"
	local delta = shift(kit, name, spot)
	local body = place(kit, name, model, delta)
	if body then
		body.Name = "Body"
		model.PrimaryPart = body
	end
	local shadows = arena:FindFirstChild("TowerShadows")
	if shadows then
		local old = shadows:FindFirstChild(towerId)
		if old then
			old:Destroy()
		end
		local shadow = place(kit, name .. "_Shadow", shadows, delta)
		if shadow then
			shadow.Name = towerId
		end
	end
	model:SetAttribute("Destroyed", true)
	return true
end

-- Roept `callback(index)` aan zodra er een kit "Arena<index>" in ArtModels verschijnt (de server laadt ze bij
-- het starten via ArtLoader; de lobby is dan soms al gebouwd).
function BakedArena.onTemplateAdded(callback: (number) -> ())
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("ArtModels", 60)
		if not folder then
			return
		end
		folder.DescendantAdded:Connect(function(descendant: Instance)
			local index = string.match(normalize(descendant.Name), "^arena(%d+)$")
			if index and (descendant:IsA("Model") or descendant:IsA("Folder")) then
				-- Even wachten tot alle stukken binnen zijn.
				task.delay(2, callback, tonumber(index) :: number)
			end
		end)
	end)
end

return BakedArena
