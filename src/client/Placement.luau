--!strict
-- Kaart neerzetten: kies een kaart onderin en tik daarna op de arena.
-- Laat een licht vlak zien waar je mag neerzetten, en op pc een doorzichtig "spookje" van het poppetje onder je muis.
-- De server controleert alles nog een keer; dit is alleen voor het gemak van de speler.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local BattleUI = require(script.Parent.BattleUI)
local CharacterModels = require(script.Parent.CharacterModels)

local TILE = ArenaLayout.TileSize
local PLAYER_SIDE = 1

local Placement = {}

local origin: Vector3? = nil
local destroyed: { [string]: boolean } = {}
local phase = ""
local zoneFolder: Folder? = nil
local ghost: Part? = nil
local ghostModel: Model? = nil
local onPlay: ((number, number, number) -> ())? = nil

local function screenToTile(position: Vector3): (number?, number?)
	local o = origin
	if not o then
		return nil, nil
	end
	local ray = Workspace.CurrentCamera:ScreenPointToRay(position.X, position.Y)
	local planeY = o.Y + ArenaLayout.GroundHeight
	if math.abs(ray.Direction.Y) < 1e-4 then
		return nil, nil
	end
	local t = (planeY - ray.Origin.Y) / ray.Direction.Y
	if t < 0 then
		return nil, nil
	end
	local hit = ray.Origin + ray.Direction * t
	return ArenaLayout.fromWorld(o, hit)
end

local function isValid(cardId: string, x: number, y: number): boolean
	local card = Cards.get(cardId)
	if not card then
		return false
	end
	if card.Troop then
		return ArenaLayout.canDeploy(PLAYER_SIDE, x, y, destroyed)
	end
	return ArenaLayout.isInBounds(x, y)
end

local function clearZone()
	local folder = zoneFolder
	if folder then
		folder:Destroy()
	end
	zoneFolder = nil
	ghost = nil
	ghostModel = nil
end

local function plainPart(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

-- Lichte vlakken (met een rand) waar je mag neerzetten.
local function showZone(cardId: string)
	clearZone()
	local o = origin
	local card = Cards.get(cardId)
	if not (o and card) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DeployZone"
	folder.Parent = Workspace
	zoneFolder = folder

	if card.Troop then
		local white = Color3.fromRGB(255, 255, 255)
		for _, rect in ArenaLayout.deployRects(PLAYER_SIDE, destroyed) do
			local sizeX = (rect.MaxX - rect.MinX) * TILE
			local sizeZ = (rect.MaxY - rect.MinY) * TILE
			local center = ArenaLayout.toWorld(o, (rect.MinX + rect.MaxX) / 2, (rect.MinY + rect.MaxY) / 2, 0.15)
			plainPart(folder, Vector3.new(sizeX, 0.1, sizeZ), CFrame.new(center), white, 0.85)
			-- Randjes.
			for _, sideZ in { -1, 1 } do
				plainPart(
					folder,
					Vector3.new(sizeX, 0.15, 0.3),
					CFrame.new(center + Vector3.new(0, 0, sideZ * sizeZ / 2)),
					white,
					0.35
				)
			end
			for _, sideX in { -1, 1 } do
				plainPart(
					folder,
					Vector3.new(0.3, 0.15, sizeZ),
					CFrame.new(center + Vector3.new(sideX * sizeX / 2, 0, 0)),
					white,
					0.35
				)
			end
		end
	end

	-- Cirkel op de grond die laat zien waar de kaart komt (bij een spreuk: hoe groot de inslag is).
	local radius = if card.Spell then card.Spell.Radius elseif card.Troop then card.Troop.Radius + 0.3 else 1
	local g = plainPart(
		folder,
		Vector3.new(0.3, radius * 2 * TILE, radius * 2 * TILE),
		CFrame.new(),
		Color3.fromRGB(255, 255, 255),
		1
	)
	g.Shape = Enum.PartType.Cylinder
	ghost = g

	-- Doorzichtig poppetje boven de cirkel.
	local troop = card.Troop
	if troop then
		local model = CharacterModels.build(cardId, troop.Height * TILE * CharacterModels.VisualScale)
		CharacterModels.setTransparency(model, 0.5)
		model:PivotTo(CFrame.new(0, -1000, 0))
		model.Parent = folder
		ghostModel = model
	end
end

local function moveGhost(position: Vector3)
	local g, o = ghost, origin
	local cardId = BattleUI.getSelectedCardId()
	if not (g and o and cardId) then
		return
	end
	local model = ghostModel
	local x, y = screenToTile(position)
	if not (x and y) or not ArenaLayout.isInBounds(x, y) then
		g.Transparency = 1
		if model then
			model:PivotTo(CFrame.new(0, -1000, 0))
		end
		return
	end
	local valid = isValid(cardId, x, y)
	g.Transparency = 0.45
	g.Color = if valid then Color3.fromRGB(90, 160, 255) else Color3.fromRGB(255, 70, 70)
	local spot = ArenaLayout.toWorld(o, x, y, 0.3)
	g.CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, math.rad(90))
	if model then
		local facing = Vector3.new(0, 0, -1)
		model:PivotTo(if valid then CFrame.lookAt(spot, spot + facing) else CFrame.new(0, -1000, 0))
	end
end

local function tryPlace(position: Vector3)
	local index = BattleUI.getSelected()
	local cardId = BattleUI.getSelectedCardId()
	if not (index and cardId) then
		return
	end
	if phase ~= "battle" and phase ~= "overtime" then
		BattleUI.toast("Wacht tot het gevecht begint")
		return
	end
	local x, y = screenToTile(position)
	if not (x and y) then
		return
	end
	local card = Cards.get(cardId)
	if not card then
		return
	end
	if not isValid(cardId, x, y) then
		BattleUI.toast("Hier kun je niet neerzetten")
		return
	end
	if BattleUI.currentAura() < card.Cost then
		BattleUI.toast("Te weinig Aura")
		return
	end
	local play = onPlay
	if play then
		play(index, x, y)
	end
	BattleUI.clearSelection()
end

function Placement.init(playCallback: (number, number, number) -> ())
	onPlay = playCallback

	BattleUI.SelectionChanged:Connect(function()
		local cardId = BattleUI.getSelectedCardId()
		if cardId then
			showZone(cardId)
		else
			clearZone()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			tryPlace(input.Position)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			moveGhost(input.Position)
		end
	end)
end

function Placement.start(newOrigin: Vector3)
	origin = newOrigin
	destroyed = {}
	clearZone()
end

function Placement.apply(snapshot: BattleTypes.Snapshot)
	phase = snapshot.phase
	local changed = false
	for _, tower in snapshot.towers do
		if not tower.alive and not destroyed[tower.id] then
			destroyed[tower.id] = true
			changed = true
		end
	end
	-- Een toren viel: misschien mag je nu verder naar voren.
	local cardId = BattleUI.getSelectedCardId()
	if changed and cardId then
		showZone(cardId)
	end
end

return Placement
