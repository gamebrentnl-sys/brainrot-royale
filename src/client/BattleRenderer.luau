--!strict
-- Laat het gevecht zien: maakt voor elke troep een placeholder-poppetje,
-- beweegt ze vloeiend tussen de server-updates door, en tekent levensbalken en effecten.
-- Alles hier is alleen voor de ogen; de server rekent het echte gevecht uit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local TILE = ArenaLayout.TileSize

type UnitView = {
	Model: Model,
	Target: Vector3,
	Position: Vector3,
	Facing: Vector3,
	HpBar: BillboardGui,
	HpFill: Frame,
	Height: number,
	Moving: number,
}

type TowerView = {
	Gui: BillboardGui,
	Fill: Frame,
	Label: TextLabel,
	Anchor: BasePart,
}

local BattleRenderer = {}

local origin = Vector3.zero
local visuals: Folder? = nil
local units: { [number]: UnitView } = {}
local towers: { [string]: TowerView } = {}
local clock = 0

local function newPart(
	parent: Instance,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = shape or Enum.PartType.Block
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = parent
	return part
end

local function makeBar(adornee: BasePart, width: number, offsetY: number, color: Color3): (BillboardGui, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(width, 8)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = back

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 3)
	fillCorner.Parent = fill

	gui.Parent = adornee
	return gui, fill
end

local function worldPosition(x: number, y: number): Vector3
	return ArenaLayout.toWorld(origin, x, y)
end

-- Bouwt een placeholder-troep: een vorm in de kleur van de kaart, een gekleurde ring voor het team
-- en twee grote ogen, zodat het al een beetje een brainrot-wezentje is.
local function createUnit(snap: BattleTypes.UnitSnapshot): UnitView?
	local folder = visuals
	local card = Cards.get(snap.card)
	local troop = card and card.Troop
	if not (folder and card and troop) then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = card.Name
	local diameter = troop.Radius * 2 * TILE
	local height = troop.Height * TILE
	local teamColor = GameConfig.TeamColors[snap.side]

	local root = newPart(model, Vector3.new(0.2, 0.2, 0.2), CFrame.new(), teamColor)
	root.Transparency = 1
	model.PrimaryPart = root

	-- Team-ring op de grond.
	newPart(
		model,
		Vector3.new(0.3, diameter + 0.8, diameter + 0.8),
		CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.rad(90)),
		teamColor,
		Enum.PartType.Cylinder,
		Enum.Material.Neon
	)

	-- Lijf.
	local frontZ: number
	if troop.Shape == "Ball" then
		newPart(model, Vector3.one * height, CFrame.new(0, height / 2 + 0.3, 0), card.Color, Enum.PartType.Ball)
		frontZ = -height / 2 * 0.85
	elseif troop.Shape == "Cylinder" then
		newPart(
			model,
			Vector3.new(height, diameter, diameter),
			CFrame.new(0, height / 2 + 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
			card.Color,
			Enum.PartType.Cylinder
		)
		frontZ = -diameter / 2
	else
		newPart(model, Vector3.new(diameter, height, diameter), CFrame.new(0, height / 2 + 0.3, 0), card.Color)
		frontZ = -diameter / 2
	end

	-- Ogen.
	local eyeSize = math.max(0.5, diameter * 0.28)
	for _, sideX in { -1, 1 } do
		local eyePos = Vector3.new(sideX * eyeSize * 0.6, height * 0.68 + 0.3, frontZ)
		newPart(model, Vector3.one * eyeSize, CFrame.new(eyePos), Color3.new(1, 1, 1), Enum.PartType.Ball)
		newPart(
			model,
			Vector3.one * eyeSize * 0.5,
			CFrame.new(eyePos + Vector3.new(0, 0, -eyeSize * 0.35)),
			Color3.new(0.05, 0.05, 0.08),
			Enum.PartType.Ball
		)
	end

	local start = worldPosition(snap.x, snap.y)
	local facing = if snap.side == 1 then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
	-- Valt een stukje uit de lucht bij het neerzetten.
	local dropFrom = start + Vector3.new(0, 6, 0)
	model:PivotTo(CFrame.lookAt(dropFrom, dropFrom + facing))
	model.Parent = folder

	local hpBar, hpFill = makeBar(root, math.clamp(diameter * 9, 28, 60), height + 1.5, teamColor)
	hpBar.Enabled = false

	return {
		Model = model,
		Target = start,
		Position = dropFrom,
		Facing = facing,
		HpBar = hpBar,
		HpFill = hpFill,
		Height = height,
		Moving = 0,
	}
end

local function poof(position: Vector3, color: Color3, size: number)
	local folder = visuals
	if not folder then
		return
	end
	local part =
		newPart(folder, Vector3.one * size * 0.4, CFrame.new(position), color, Enum.PartType.Ball, Enum.Material.Neon)
	part.Transparency = 0.2
	local tween = TweenService:Create(
		part,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad),
		{ Size = Vector3.one * size, Transparency = 1 }
	)
	tween.Completed:Once(function()
		part:Destroy()
	end)
	tween:Play()
end

local function playEffect(effect: BattleTypes.Effect)
	local folder = visuals
	if not folder then
		return
	end
	local from = worldPosition(effect.x, effect.y)
	local tx, ty = effect.tx, effect.ty

	if effect.kind == "hit" and tx and ty then
		local to = worldPosition(tx, ty) + Vector3.new(0, 2, 0)
		local color = GameConfig.TeamColors[effect.side]
		if effect.ranged then
			local start = from + Vector3.new(0, 3, 0)
			local ball =
				newPart(folder, Vector3.one * 1.2, CFrame.new(start), color, Enum.PartType.Ball, Enum.Material.Neon)
			local tween =
				TweenService:Create(ball, TweenInfo.new(0.22, Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
			tween.Completed:Once(function()
				ball:Destroy()
				local splash = effect.splash or 0
				if splash > 0 then
					poof(to, color, splash * 2 * TILE)
				else
					poof(to, Color3.new(1, 1, 1), 2)
				end
			end)
			tween:Play()
		else
			poof(to, Color3.new(1, 1, 1), 2.5)
		end
	elseif effect.kind == "spell" then
		local radius = (effect.radius or 2) * TILE
		local delay = effect.delay or 1
		local target = from
		-- Rode cirkel op de grond waar de spreuk landt.
		local marker = newPart(
			folder,
			Vector3.new(0.2, radius * 2, radius * 2),
			CFrame.new(target + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(255, 80, 60),
			Enum.PartType.Cylinder,
			Enum.Material.Neon
		)
		marker.Transparency = 0.6
		-- De gehaktbal valt uit de lucht.
		local meatball = newPart(
			folder,
			Vector3.one * 4,
			CFrame.new(target + Vector3.new(0, 45, 15)),
			Color3.fromRGB(140, 60, 30),
			Enum.PartType.Ball
		)
		local fire = Instance.new("Fire")
		fire.Size = 6
		fire.Parent = meatball
		local tween =
			TweenService:Create(meatball, TweenInfo.new(delay, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				CFrame = CFrame.new(target + Vector3.new(0, 1, 0)),
			})
		tween.Completed:Once(function()
			meatball:Destroy()
			marker:Destroy()
		end)
		tween:Play()
	elseif effect.kind == "boom" then
		local radius = (effect.radius or 2) * TILE
		poof(from + Vector3.new(0, 1, 0), Color3.fromRGB(255, 140, 40), radius * 2)
	end
end

local function createTowerBars()
	local folder = visuals
	if not folder then
		return
	end
	for _, spot in ArenaLayout.Towers do
		local height = if spot.IsKing then 15 else 13
		local anchor = newPart(
			folder,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(ArenaLayout.toWorld(origin, spot.X, spot.Y, height)),
			Color3.new()
		)
		anchor.Transparency = 1
		local gui, fill = makeBar(anchor, if spot.IsKing then 110 else 90, 0, GameConfig.TeamColors[spot.Side])
		gui.Size = UDim2.fromOffset(if spot.IsKing then 110 else 90, 16)

		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.ZIndex = 3
		label.Text = ""
		label.Parent = gui

		towers[spot.Id] = { Gui = gui, Fill = fill, Label = label, Anchor = anchor }
	end
end

function BattleRenderer.clear()
	local folder = visuals
	if folder then
		folder:Destroy()
	end
	visuals = nil
	units = {}
	towers = {}
end

function BattleRenderer.start(newOrigin: Vector3)
	BattleRenderer.clear()
	origin = newOrigin
	local folder = Instance.new("Folder")
	folder.Name = "BattleVisuals"
	folder.Parent = Workspace
	visuals = folder
	createTowerBars()
end

function BattleRenderer.apply(snapshot: BattleTypes.Snapshot)
	if not visuals then
		return
	end

	local seen: { [number]: boolean } = {}
	for _, snap in snapshot.units do
		seen[snap.id] = true
		local view: UnitView? = units[snap.id]
		if not view then
			local created = createUnit(snap)
			if created then
				units[snap.id] = created
			end
			view = created
		end
		if view then
			view.Target = worldPosition(snap.x, snap.y)
			local fraction = math.clamp(snap.hp / snap.maxHp, 0, 1)
			view.HpFill.Size = UDim2.fromScale(fraction, 1)
			view.HpBar.Enabled = fraction < 1
		end
	end

	-- Troepen die niet meer in de lijst staan zijn verslagen.
	for id, view in units do
		if not seen[id] then
			poof(view.Position + Vector3.new(0, view.Height / 2, 0), Color3.new(1, 1, 1), view.Height + 2)
			view.Model:Destroy()
			units[id] = nil
		end
	end

	for _, tower in snapshot.towers do
		local view = towers[tower.id]
		if view then
			if tower.alive then
				view.Fill.Size = UDim2.fromScale(math.clamp(tower.hp / tower.maxHp, 0, 1), 1)
				view.Label.Text = if tower.active then tostring(tower.hp) else `zzz {tower.hp}`
			else
				view.Gui.Enabled = false
			end
		end
	end

	for _, effect in snapshot.effects do
		playEffect(effect)
	end
end

-- Elke frame: schuif de poppetjes richting hun echte plek, met een klein huppeltje.
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local alpha = 1 - math.exp(-dt * 12)
	for _, view in units do
		local previous = view.Position
		local nextPos = previous:Lerp(view.Target, alpha)
		local delta = Vector3.new(view.Target.X - previous.X, 0, view.Target.Z - previous.Z)
		if delta.Magnitude > 0.05 then
			view.Facing = delta.Unit
			view.Moving = math.min(1, view.Moving + dt * 6)
		else
			view.Moving = math.max(0, view.Moving - dt * 6)
		end
		view.Position = nextPos
		local hop = math.abs(math.sin(clock * 12)) * 0.6 * view.Moving
		local drawPos = nextPos + Vector3.new(0, hop, 0)
		view.Model:PivotTo(CFrame.lookAt(drawPos, drawPos + view.Facing))
	end
end)

function BattleRenderer.getOrigin(): Vector3
	return origin
end

return BattleRenderer
