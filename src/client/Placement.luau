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
local Audio = require(script.Parent.Audio)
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
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

-- Bij een troep: elke tegel waar je mag neerzetten krijgt een licht vakje (zo zie je het raster),
-- de rest van het veld kleurt rood. Bij een spreuk: alleen de cirkel van de inslag.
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

	local troop = card.Troop
	if troop then
		local white = Color3.fromRGB(255, 255, 255)
		local red = Color3.fromRGB(220, 40, 50)
		for row = 0, ArenaLayout.Length - 1 do
			local y = row + 0.5
			-- Rode stroken: aaneengesloten tegels waar het niet mag, per rij samengevoegd tot één vlak.
			local runStart: number? = nil
			for col = 0, ArenaLayout.Width do
				local allowed = col < ArenaLayout.Width and ArenaLayout.canDeploy(PLAYER_SIDE, col + 0.5, y, destroyed)
				local forbidden = col < ArenaLayout.Width and not allowed
				if forbidden and runStart == nil then
					runStart = col
				elseif not forbidden and runStart ~= nil then
					local startCol: number = runStart
					local center = ArenaLayout.toWorld(o, (startCol + col) / 2, y, 0.32)
					plainPart(folder, Vector3.new((col - startCol) * TILE, 0.1, TILE), CFrame.new(center), red, 0.6)
					runStart = nil
				end
				if allowed then
					local center = ArenaLayout.toWorld(o, col + 0.5, y, 0.32)
					plainPart(folder, Vector3.new(TILE * 0.88, 0.1, TILE * 0.88), CFrame.new(center), white, 0.72)
				end
			end
		end
	end

	-- Bij een troep: een vakje op de gekozen tegel. Bij een spreuk: cirkel met de grootte van de inslag.
	local g: Part
	if troop then
		g = plainPart(folder, Vector3.new(TILE, 0.2, TILE), CFrame.new(), Color3.fromRGB(255, 255, 255), 1)
	else
		local radius = if card.Spell then card.Spell.Radius else 1
		g = plainPart(
			folder,
			Vector3.new(0.3, radius * 2 * TILE, radius * 2 * TILE),
			CFrame.new(),
			Color3.fromRGB(255, 255, 255),
			1
		)
		g.Shape = Enum.PartType.Cylinder
	end
	ghost = g

	-- Doorzichtig poppetje op de gekozen tegel.
	if troop then
		local model = CharacterModels.build(cardId, troop.Height * TILE * CharacterModels.VisualScale)
		CharacterModels.setTransparency(model, 0.5)
		model:PivotTo(CFrame.new(0, -1000, 0))
		model.Parent = folder
		ghostModel = model
	end
end

-- Waar de kaart echt komt: troepen klikken vast op het midden van een tegel.
local function placementSpot(cardId: string, x: number, y: number): (number, number)
	local card = Cards.get(cardId)
	if card and card.Troop then
		return ArenaLayout.snapToTile(x, y)
	end
	return x, y
end

local function moveGhost(position: Vector3)
	local g, o = ghost, origin
	local cardId = BattleUI.getSelectedCardId()
	if not (g and o and cardId) then
		return
	end
	local model = ghostModel
	local rawX, rawY = screenToTile(position)
	if not (rawX and rawY) or not ArenaLayout.isInBounds(rawX, rawY) then
		g.Transparency = 1
		if model then
			model:PivotTo(CFrame.new(0, -1000, 0))
		end
		return
	end
	local x, y = placementSpot(cardId, rawX, rawY)
	local valid = isValid(cardId, x, y)
	g.Transparency = if model then 0.3 else 0.45
	g.Color = if valid then Color3.fromRGB(90, 160, 255) else Color3.fromRGB(255, 70, 70)
	local spot = ArenaLayout.toWorld(o, x, y, 0.42)
	g.CFrame = if model then CFrame.new(spot) else CFrame.new(spot) * CFrame.Angles(0, 0, math.rad(90))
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
		Audio.play("CardDeny")
		return
	end
	local rawX, rawY = screenToTile(position)
	if not (rawX and rawY) then
		return
	end
	local x, y = placementSpot(cardId, rawX, rawY)
	local card = Cards.get(cardId)
	if not card then
		return
	end
	if not isValid(cardId, x, y) then
		BattleUI.toast("Hier kun je niet neerzetten")
		Audio.play("CardDeny")
		return
	end
	if BattleUI.currentAura() < card.Cost then
		BattleUI.toast("Te weinig Aura")
		Audio.play("CardDeny")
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
