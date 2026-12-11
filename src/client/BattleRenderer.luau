--!strict
-- Laat het gevecht zien: bouwt voor elke troep een brainrot-poppetje (zie CharacterModels),
-- beweegt ze vloeiend tussen de server-updates door en speelt effecten af
-- (projectielen, inslagen, explosies, schadegetallen, levensbalken).
-- Alles hier is alleen voor de ogen; de server rekent het echte gevecht uit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local CameraController = require(script.Parent.CameraController)
local CharacterModels = require(script.Parent.CharacterModels)
local Effects = require(script.Parent.Effects)
local UIAssets = require(script.Parent.UIAssets)
local UIKit = require(script.Parent.UIKit)

local TILE = ArenaLayout.TileSize
local INK = Color3.fromRGB(28, 20, 40)
-- Roblox laat maximaal 31 Highlights tegelijk zien; we houden wat ruimte over.
local MAX_HIGHLIGHTS = 26
local SIDE_TOWER_TOP = 9 * ArenaBuilder.SideTowerScale
local KING_TOWER_TOP = 12 * ArenaBuilder.KingTowerScale
local VISUAL_SCALE = CharacterModels.VisualScale
-- Vliegende troepen zweven zoveel studs boven de grond.
local FLY_HEIGHT = 5

type UnitView = {
	Id: number,
	CardId: string,
	Side: number,
	Model: Model,
	Ring: Part,
	Highlight: Highlight?,
	HpBar: BillboardGui,
	HpFill: Frame,
	Target: Vector3,
	Position: Vector3,
	Facing: Vector3,
	Height: number,
	Moving: number,
	Hp: number,
	SpawnTime: number,
	Landed: boolean,
	Lunge: number,
	LungeDir: Vector3,
	Flash: number,
	Offset: number,
	Flying: boolean,
	Static: boolean, -- gebouwen: staan stil, geen loopanimatie
	Stunned: boolean,
	Slowed: boolean,
}

type TowerView = {
	Spot: ArenaLayout.TowerSpot,
	Gui: BillboardGui,
	Fill: Frame,
	Label: TextLabel,
	Hp: number,
	Alive: boolean,
	Active: boolean,
	Highlight: Highlight?,
	Model: Model?,
	NextZzz: number,
}

local BattleRenderer = {}

-- Vuurt als een toren valt: (kant van de toren, plek in de wereld). De UI laat dan een kroon wegvliegen.
local towerFallen = Instance.new("BindableEvent")
BattleRenderer.TowerFallen = towerFallen.Event

local origin = Vector3.zero
local arena: Folder? = nil
local visuals: Folder? = nil
local units: { [number]: UnitView } = {}
local towers: { [string]: TowerView } = {}
local highlightCount = 0
local clock = 0

local function worldPosition(x: number, y: number, height: number?): Vector3
	return ArenaLayout.toWorld(origin, x, y, height)
end

local function groundY(): number
	return origin.Y + ArenaLayout.GroundHeight
end

-- Levensbalk boven een troep of toren, plat en dun zoals in het genre: een donker spoor met 1 px rand,
-- een effen vulling in de teamkleur (onderste 40% iets donkerder) en geen glans.
-- Bij schade blijft een wit "spoor" even staan en loopt dan leeg, zodat je ziet hoeveel er net af ging.
local function makeBar(
	parent: Instance,
	adornee: BasePart,
	width: number,
	height: number,
	offsetY: number,
	color: Color3
): (BillboardGui, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = adornee
	gui.Size = UDim2.fromOffset(width, height)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	-- Kinderen altijd boven hun ouder tekenen (anders vallen iconen achter het schildje).
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(34, 26, 48)
	back.BorderSizePixel = 0
	back.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 2)
	corner.Parent = back
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = INK
	stroke.Parent = back

	local trail = Instance.new("Frame")
	trail.Name = "Trail"
	trail.Size = UDim2.fromScale(1, 1)
	trail.BackgroundColor3 = Color3.new(1, 1, 1)
	trail.BorderSizePixel = 0
	trail.ZIndex = 2
	trail.Parent = back
	corner:Clone().Parent = trail

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 3
	fill.Parent = back
	corner:Clone().Parent = fill
	-- Harde overgang: bovenste 60% de teamkleur, onderste 40% 15% donkerder.
	local darker = color:Lerp(Color3.new(0, 0, 0), 0.15)
	local split = Instance.new("UIGradient")
	split.Rotation = 90
	split.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(0.6, color),
		ColorSequenceKeypoint.new(0.601, darker),
		ColorSequenceKeypoint.new(1, darker),
	})
	split.Parent = fill

	fill:GetPropertyChangedSignal("Size"):Connect(function()
		local target = fill.Size
		if target.X.Scale >= trail.Size.X.Scale then
			trail.Size = target
			return
		end
		task.delay(0.3, function()
			if trail.Parent then
				TweenService:Create(trail, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Size = fill.Size }):Play()
			end
		end)
	end)

	gui.Parent = parent
	return gui, fill
end

local function newHighlight(adornee: Instance, parent: Instance): Highlight?
	if highlightCount >= MAX_HIGHLIGHTS then
		return nil
	end
	highlightCount += 1
	local h = Instance.new("Highlight")
	h.Adornee = adornee
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.OutlineColor = INK
	h.OutlineTransparency = 0
	h.FillColor = Color3.new(1, 1, 1)
	h.FillTransparency = 1
	h.Parent = parent
	return h
end

local function releaseHighlight(h: Highlight?)
	if h then
		highlightCount -= 1
		h:Destroy()
	end
end

local function createUnit(snap: BattleTypes.UnitSnapshot): UnitView?
	local folder = visuals
	local card = Cards.get(snap.card)
	local troop = card and card.Troop
	if not (folder and card and troop) then
		return nil
	end

	local height = troop.Height * TILE * VISUAL_SCALE
	local diameter = troop.Radius * 2 * TILE * VISUAL_SCALE
	local teamColor = GameConfig.TeamColors[snap.side]

	local model = CharacterModels.build(snap.card, height)
	local start = worldPosition(snap.x, snap.y)
	local facing = if snap.side == 1 then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
	model:PivotTo(CFrame.lookAt(start + Vector3.new(0, 10, 0), start + Vector3.new(0, 10, 0) + facing))
	model.Parent = folder

	-- Gekleurde schijf onder de troep laat zien bij welk team hij hoort.
	local ring = Effects.newPart(
		Vector3.new(0.2, diameter + 1, diameter + 1),
		CFrame.new(start) * CFrame.Angles(0, 0, math.pi / 2),
		teamColor,
		Enum.PartType.Cylinder
	)
	local ringPart: Part = ring or Instance.new("Part")
	ringPart.Transparency = 0.25
	ringPart.Parent = folder

	local root = model.PrimaryPart :: BasePart
	local hpBar, hpFill = makeBar(folder, root, math.clamp(diameter * 6, 26, 40), 4, height + 1.6, teamColor)
	hpBar.Enabled = false

	return {
		Id = snap.id,
		CardId = snap.card,
		Side = snap.side,
		Model = model,
		Ring = ringPart,
		Highlight = newHighlight(model, model),
		HpBar = hpBar,
		HpFill = hpFill,
		Target = start,
		Position = start,
		Facing = facing,
		Height = height,
		Moving = 0,
		Hp = snap.hp,
		SpawnTime = clock,
		Landed = false,
		Lunge = 0,
		LungeDir = Vector3.zero,
		Flash = 0,
		Offset = math.random() * 10,
		Flying = troop.Flying == true,
		Static = troop.Building == true,
		Stunned = false,
		Slowed = false,
	}
end

local function destroyUnit(view: UnitView)
	local card = Cards.get(view.CardId)
	local center = view.Position + Vector3.new(0, view.Height / 2, 0)
	local color = if card then card.Color else Color3.new(1, 1, 1)
	Effects.poof(center, Color3.new(1, 1, 1), view.Height + 3, 0.35)
	Effects.burst(center, { color, Color3.new(1, 1, 1), GameConfig.TeamColors[view.Side] }, 10, 22, 0.7)
	releaseHighlight(view.Highlight)
	view.Model:Destroy()
	view.Ring:Destroy()
	view.HpBar:Destroy()
end

-- Welke troep (of toren) vuurde dit schot af? We zoeken de dichtstbijzijnde van die kant.
local function findAttacker(side: number, x: number, y: number): (UnitView?, TowerView?)
	for _, tower in towers do
		local spot = tower.Spot
		if spot.Side == side and math.abs(spot.X - x) < 0.05 and math.abs(spot.Y - y) < 0.05 then
			return nil, tower
		end
	end
	local best: UnitView? = nil
	local bestDistance = 1.5
	local target = worldPosition(x, y)
	for _, view in units do
		if view.Side == side then
			local d = (Vector3.new(view.Target.X, 0, view.Target.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude
				/ TILE
			if d < bestDistance then
				best = view
				bestDistance = d
			end
		end
	end
	return best, nil
end

local function impact(position: Vector3, color: Color3, big: boolean)
	Effects.poof(position, Color3.new(1, 1, 1), if big then 3.2 else 2.2, 0.2)
	Effects.burst(position, { color, Color3.new(1, 1, 1) }, if big then 6 else 4, 16, 0.45)
end

local function playHit(effect: BattleTypes.Effect)
	local tx, ty = effect.tx, effect.ty
	if not (tx and ty) then
		return
	end
	local to = worldPosition(tx, ty, 2)
	local teamColor = GameConfig.TeamColors[effect.side]
	local attacker, tower = findAttacker(effect.side, effect.x, effect.y)
	local splash = effect.splash or 0

	if tower then
		local spot = tower.Spot
		local top = worldPosition(spot.X, spot.Y, if spot.IsKing then KING_TOWER_TOP else SIDE_TOWER_TOP)
		if spot.IsKing then
			Effects.projectile("brain", top, to, 0.3, teamColor, function()
				impact(to, Color3.fromRGB(255, 140, 200), false)
			end)
		else
			Effects.poof(top, Color3.fromRGB(255, 240, 200), 2.5, 0.15)
			Effects.projectile("cannon", top, to, 0.35, teamColor, function()
				impact(to, Color3.fromRGB(90, 85, 100), false)
			end)
		end
		return
	end

	if attacker then
		local direction = Vector3.new(to.X - attacker.Position.X, 0, to.Z - attacker.Position.Z)
		if direction.Magnitude > 0.01 then
			attacker.Facing = direction.Unit
			attacker.LungeDir = direction.Unit
		end
		attacker.Lunge = 1
	end

	local cardId = effect.card or (if attacker then attacker.CardId else "")
	local from = if attacker
		then attacker.Position + Vector3.new(0, attacker.Height * 0.7 + (if attacker.Flying then FLY_HEIGHT else 0), 0)
		else worldPosition(effect.x, effect.y, 3)

	if cardId == "LampadinaMagica" then
		local zapColor = Color3.fromRGB(255, 235, 110)
		Effects.zap(from, to, zapColor)
		if splash > 0 then
			Effects.ring(to, zapColor, splash * TILE, 0.35)
		end
	elseif effect.ranged then
		local look = if cardId == "PolpoPizzaiolo" then "pizza" elseif cardId == "Cannoncino" then "cannon" else "ball"
		-- Elke kaart schiet in zijn eigen kleur, zo zie je wie er schiet.
		local shotCard = Cards.get(cardId)
		local shotColor = if look == "ball" and shotCard then shotCard.Color else teamColor
		Effects.projectile(look, from, to, 0.3, shotColor, function()
			if look == "pizza" then
				Effects.burst(to, { Color3.fromRGB(250, 205, 90), Color3.fromRGB(200, 45, 40) }, 7, 18, 0.5)
				Effects.poof(to, Color3.fromRGB(255, 230, 160), 2.6, 0.2)
			else
				impact(to, shotColor, false)
			end
			if splash > 0 then
				Effects.ring(to, shotColor, splash * TILE, 0.35)
			end
		end)
	else
		-- Klap van dichtbij: wacht tot de "uithaal" halverwege is.
		task.delay(0.08, function()
			local card = Cards.get(cardId)
			impact(to, if card then card.Color else teamColor, true)
		end)
	end
end

local function playSpell(effect: BattleTypes.Effect)
	local folder = visuals
	if not folder then
		return
	end
	local radius = (effect.radius or 2) * TILE
	local delay = effect.delay or 1
	local target = worldPosition(effect.x, effect.y)

	-- Waarschuwingscirkel op de grond die oplicht tot de inslag.
	local marker = Effects.newPart(
		Vector3.new(0.2, radius * 2, radius * 2),
		CFrame.new(target + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(255, 120, 50),
		Enum.PartType.Cylinder,
		Enum.Material.Neon
	)
	if marker then
		marker.Transparency = 0.75
	end

	-- De spreuk (bijvoorbeeld de gehaktbal) komt uit de lucht vallen, met vuurstaart.
	local meatball = CharacterModels.build(effect.card or "PolpettaCometa", 6)
	meatball.Parent = folder
	local skyStart = target + Vector3.new(0, 55, 25)
	local age = 0
	local trail = 0
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / delay)
		local eased = t * t
		local position = skyStart:Lerp(target, eased)
		meatball:PivotTo(
			CFrame.lookAt(position, position + (target - skyStart).Unit) * CFrame.Angles(math.rad(-70), 0, 0)
		)
		trail += dt
		if trail > 0.04 then
			trail = 0
			Effects.poof(position + Vector3.new(0, 2, 2), Color3.fromRGB(255, 150, 50), 3, 0.3)
		end
		if marker then
			marker.Transparency = 0.75 - 0.35 * t + math.sin(age * 25) * 0.08
		end
		if t >= 1 then
			meatball:Destroy()
			if marker then
				marker:Destroy()
			end
			return true
		end
		return false
	end)
end

-- Een plek op de grond die een tijdje iets doet (brandplek, gladde vlek): gekleurde schijf die vervaagt.
local function playZone(effect: BattleTypes.Effect)
	local folder = visuals
	if not folder then
		return
	end
	local card = effect.card and Cards.get(effect.card)
	local color = if card then card.Color else Color3.fromRGB(255, 150, 60)
	local radius = (effect.radius or 1) * TILE
	local duration = effect.delay or 2
	local disc = Effects.newPart(
		Vector3.new(0.2, radius * 2, radius * 2),
		CFrame.new(worldPosition(effect.x, effect.y, 0.3)) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		Enum.PartType.Cylinder,
		Enum.Material.Neon
	)
	if not disc then
		return
	end
	disc.Transparency = 0.55
	disc.Parent = folder
	local age = 0
	Effects.animate(function(dt)
		age += dt
		disc.Transparency = 0.55 + 0.45 * math.clamp(age / duration, 0, 1) + math.sin(age * 8) * 0.05
		if age >= duration then
			disc:Destroy()
			return true
		end
		return false
	end)
end

local function playEffect(effect: BattleTypes.Effect)
	if effect.kind == "hit" then
		playHit(effect)
	elseif effect.kind == "spell" then
		playSpell(effect)
	elseif effect.kind == "boom" then
		local radius = (effect.radius or 2) * TILE
		Effects.explosion(worldPosition(effect.x, effect.y, 1), radius)
		local card = effect.card and Cards.get(effect.card)
		if card and card.Spell then
			CameraController.shake(1.2, 0.35)
		else
			-- Kleinere ontploffing, bijvoorbeeld als een troep sterft.
			CameraController.shake(0.5, 0.2)
		end
	elseif effect.kind == "zone" then
		playZone(effect)
	end
end

-- Zoekt het torenmodel in de arena (voor de cartoon-rand, hit-flits en de oogjes van de koning).
local function findTowerModel(id: string): Model?
	local a = arena
	local folder = a and a:FindFirstChild("Towers")
	local model = folder and folder:FindFirstChild(id)
	if model and model:IsA("Model") then
		return model
	end
	return nil
end

local function setKingAwake(model: Model, awake: boolean)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and (descendant.Name == "Lid" or descendant.Name == "LidLine") then
			descendant.Transparency = if awake then 1 else 0
		end
	end
end

local function createTowerBars()
	local folder = visuals
	if not folder then
		return
	end
	for _, spot in ArenaLayout.Towers do
		-- Kleine, compacte balk zoals in het genre: bij de tegenstander boven de toren, bij jou eronder
		-- (aan de kant van de camera), zodat de balken de torens niet bedekken.
		-- De koningstoren van jezelf krijgt de balk ook erboven: eronder valt hij achter het kaartpaneel.
		local mine = spot.Side == 1 and not spot.IsKing
		local barY = if mine then spot.Y - (if spot.IsKing then 2.9 else 2.3) else spot.Y
		local barHeight = if mine then 0.5 elseif spot.IsKing then KING_TOWER_TOP + 5 else SIDE_TOWER_TOP + 4.5
		local anchor = Effects.newPart(
			Vector3.one * 0.2,
			CFrame.new(worldPosition(spot.X, barY, barHeight)),
			Color3.new()
		) or Instance.new("Part")
		anchor.Transparency = 1
		anchor.Parent = folder
		local width = if spot.IsKing then 64 else 52
		local barThickness = if spot.IsKing then 8 else 6
		local badgeWidth, badgeHeight = 16, 18
		local labelHeight = 13
		local gap = 3
		local gui, fill = makeBar(folder, anchor, width, barThickness, 0, GameConfig.TeamColors[spot.Side])
		gui.Size = UDim2.fromOffset(width + badgeWidth + gap, labelHeight + barThickness + 1)
		local back = fill.Parent :: Frame
		back.Size = UDim2.fromOffset(width, barThickness)
		back.Position = UDim2.new(0, badgeWidth + gap, 1, -barThickness - 1)

		-- Het getal staat links boven de balk, 12 px.
		local label = UIKit.text(
			gui,
			"",
			UDim2.fromOffset(width, labelHeight),
			UDim2.fromOffset(badgeWidth + gap, -2),
			UIKit.Fonts.Title,
			1.5
		)
		UIKit.textSize(label, 12)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Bottom
		label.ZIndex = 3

		-- Klein schildje in de teamkleur links van de balk: kroon voor de koning, torentje voor de zijtorens.
		local team = GameConfig.TeamColors[spot.Side]
		local badge = Instance.new("Frame")
		badge.Name = "Badge"
		badge.Size = UDim2.fromOffset(badgeWidth, badgeHeight)
		badge.Position = UDim2.new(0, 0, 1, -barThickness / 2 - 1)
		badge.AnchorPoint = Vector2.new(0, 0.5)
		badge.BackgroundColor3 = team
		badge.BorderSizePixel = 0
		badge.ZIndex = 5
		badge.Parent = gui
		local badgeCorner = Instance.new("UICorner")
		badgeCorner.CornerRadius = UDim.new(0, 3)
		badgeCorner.Parent = badge
		local badgeStroke = Instance.new("UIStroke")
		badgeStroke.Thickness = 1
		badgeStroke.Color = INK
		badgeStroke.Parent = badge
		-- Met het tweede plaatje: een echt schildje in de teamkleur in plaats van een vierkantje.
		if UIAssets.has("shield") then
			badge.BackgroundTransparency = 1
			badgeCorner:Destroy()
			badgeStroke:Destroy()
			UIAssets.image(badge, "shield", team:Lerp(Color3.new(1, 1, 1), 0.15)).ZIndex = 5
		end
		if spot.IsKing then
			local crown = UIKit.crown(badge, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
			crown.ZIndex = 7
			UIKit.setCrown(crown, true)
		else
			local icon = UIKit.towerIcon(badge, UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.1, 0.1))
			icon.ZIndex = 7
		end

		towers[spot.Id] = {
			Spot = spot,
			Gui = gui,
			Fill = fill,
			Label = label,
			Hp = -1,
			Alive = true,
			Active = not spot.IsKing,
			Highlight = nil,
			Model = nil,
			NextZzz = 0,
		}
	end
end

function BattleRenderer.clear()
	for _, view in units do
		releaseHighlight(view.Highlight)
	end
	for _, tower in towers do
		releaseHighlight(tower.Highlight)
	end
	local folder = visuals
	if folder then
		folder:Destroy()
	end
	local a = arena
	if a then
		a:Destroy()
	end
	arena = nil
	visuals = nil
	units = {}
	towers = {}
	Effects.setParent(nil, 0)
end

function BattleRenderer.start(newOrigin: Vector3)
	BattleRenderer.clear()
	origin = newOrigin
	arena = ArenaBuilder.build(origin, "BattleArena")
	local folder = Instance.new("Folder")
	folder.Name = "BattleVisuals"
	folder.Parent = Workspace
	visuals = folder
	Effects.setParent(folder, groundY())
	createTowerBars()
end

local function updateTower(view: TowerView, tower: BattleTypes.TowerSnapshot)
	local folder = visuals
	if not folder then
		return
	end
	-- Model en cartoon-rand pas toevoegen als de server het model heeft doorgestuurd.
	if not view.Model then
		local model = findTowerModel(tower.id)
		if model then
			view.Model = model
			view.Highlight = newHighlight(model, folder)
			if view.Spot.IsKing then
				setKingAwake(model, tower.active)
			end
		end
	end

	local top = worldPosition(view.Spot.X, view.Spot.Y, if view.Spot.IsKing then KING_TOWER_TOP else SIDE_TOWER_TOP)
	if view.Hp >= 0 and tower.hp < view.Hp and tower.alive then
		local damage = view.Hp - tower.hp
		Effects.text(
			top + Vector3.new(math.random() * 2 - 1, 1, 0),
			`-{damage}`,
			Color3.fromRGB(255, 235, 235),
			20,
			0.7
		)
		local h = view.Highlight
		if h then
			h.FillTransparency = 0.45
			task.delay(0.08, function()
				h.FillTransparency = 1
			end)
		end
	end
	view.Hp = tower.hp

	if view.Alive and not tower.alive then
		view.Alive = false
		view.Gui.Enabled = false
		releaseHighlight(view.Highlight)
		view.Highlight = nil
		local base = worldPosition(view.Spot.X, view.Spot.Y, 4)
		Effects.explosion(base, if view.Spot.IsKing then 9 else 7, {
			GameConfig.TeamColors[view.Spot.Side],
			Color3.fromRGB(214, 208, 226),
			Color3.fromRGB(150, 142, 170),
		})
		Effects.text(base + Vector3.new(0, 8, 0), "BOEM!", Color3.fromRGB(255, 220, 80), 40, 1.1)
		towerFallen:Fire(view.Spot.Side, base + Vector3.new(0, 6, 0))
		CameraController.shake(if view.Spot.IsKing then 3.5 else 2.5, 0.6)
		local a = arena
		if a then
			ArenaBuilder.destroyTower(a, view.Spot.Id)
		end
		return
	end

	if tower.alive then
		view.Fill.Size = UDim2.fromScale(math.clamp(tower.hp / tower.maxHp, 0, 1), 1)
		view.Label.Text = tostring(tower.hp)
		if view.Spot.IsKing and tower.active ~= view.Active then
			local model = view.Model
			if model then
				setKingAwake(model, tower.active)
			end
			if tower.active then
				Effects.text(top + Vector3.new(0, 4, 0), "!", Color3.fromRGB(255, 90, 90), 46, 0.9)
			end
		end
		view.Active = tower.active
		if not tower.active and clock >= view.NextZzz then
			view.NextZzz = clock + 1.6
			Effects.text(top + Vector3.new(1.5, 2, 0), "z", Color3.fromRGB(200, 220, 255), 18, 1.4)
		end
	end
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
			if snap.hp < view.Hp then
				view.Flash = 1
			end
			view.Hp = snap.hp
			view.Stunned = snap.stun == true
			view.Slowed = snap.slow == true
			local fraction = math.clamp(snap.hp / snap.maxHp, 0, 1)
			view.HpFill.Size = UDim2.fromScale(fraction, 1)
			view.HpBar.Enabled = fraction < 1
		end
	end

	-- Troepen die niet meer in de lijst staan zijn verslagen.
	for id, view in units do
		if not seen[id] then
			destroyUnit(view)
			units[id] = nil
		end
	end

	for _, tower in snapshot.towers do
		local view = towers[tower.id]
		if view then
			updateTower(view, tower)
		end
	end

	for _, effect in snapshot.effects do
		playEffect(effect)
	end
end

-- Elke frame: laat de poppetjes vallen, lopen, waggelen, uithalen en oplichten.
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local alpha = 1 - math.exp(-dt * 12)
	local ground = groundY()
	for _, view in units do
		local previous = view.Position
		local nextPos = previous:Lerp(view.Target, alpha)
		local delta = Vector3.new(view.Target.X - previous.X, 0, view.Target.Z - previous.Z)
		if delta.Magnitude > 0.05 then
			view.Facing = view.Facing:Lerp(delta.Unit, math.min(1, dt * 10))
			view.Moving = math.min(1, view.Moving + dt * 6)
		else
			view.Moving = math.max(0, view.Moving - dt * 6)
		end
		view.Position = nextPos

		-- Neerzetten: valt uit de lucht en stuitert even na.
		local age = clock - view.SpawnTime
		local drop = 0
		if age < 0.3 then
			local t = 1 - age / 0.3
			drop = t * t * 10
		elseif age < 0.5 then
			drop = math.sin((age - 0.3) / 0.2 * math.pi) * 0.8
		end
		if not view.Landed and age >= 0.3 then
			view.Landed = true
			Effects.dust(Vector3.new(nextPos.X, ground, nextPos.Z), view.Height * 0.5 + 1)
			Effects.ring(nextPos, GameConfig.TeamColors[view.Side], view.Height * 0.8 + 2, 0.4)
		end

		-- Verdoofde of bevroren troepen staan stil; gebouwen lopen niet.
		local alive = if view.Static or view.Stunned then 0 else 1
		local phase = clock * 11 + view.Offset
		local hop = math.abs(math.sin(phase)) * 0.12 * view.Height * view.Moving * alive
		local idle = math.sin(clock * 3 + view.Offset) * 0.04 * view.Height * (1 - view.Moving) * alive
		local waddle = math.sin(phase) * math.rad(9) * view.Moving * alive
		if view.Flying then
			-- Vliegers zweven en deinen zachtjes op en neer in plaats van te huppelen.
			hop = FLY_HEIGHT + math.sin(clock * 4 + view.Offset) * 0.4
			waddle *= 0.3
		end

		-- Uithalen bij een aanval.
		local lungeOffset = Vector3.zero
		if view.Lunge > 0 then
			view.Lunge = math.max(0, view.Lunge - dt * 5)
			lungeOffset = view.LungeDir * math.sin((1 - view.Lunge) * math.pi) * (0.3 * view.Height + 0.6)
		end

		local facing = Vector3.new(view.Facing.X, 0, view.Facing.Z)
		if facing.Magnitude < 0.01 then
			facing = Vector3.new(0, 0, -1)
		end
		local drawPos = nextPos + lungeOffset + Vector3.new(0, hop + idle + drop, 0)
		local lean = math.rad(-8) * view.Moving * alive
		view.Model:PivotTo(CFrame.lookAt(drawPos, drawPos + facing.Unit) * CFrame.Angles(lean, 0, waddle))
		view.Ring.CFrame = CFrame.new(Vector3.new(nextPos.X, ground + 0.3, nextPos.Z))
			* CFrame.Angles(0, 0, math.pi / 2)

		local h = view.Highlight
		if h then
			if view.Flash > 0 then
				view.Flash = math.max(0, view.Flash - dt * 7)
			end
			if view.Stunned then
				-- Bevroren of verdoofd: lichtblauwe gloed.
				h.FillColor = Color3.fromRGB(150, 220, 255)
				h.FillTransparency = 0.45
			elseif view.Slowed then
				-- Vertraagd: paarse gloed.
				h.FillColor = Color3.fromRGB(190, 140, 255)
				h.FillTransparency = math.min(0.7, 1 - view.Flash * 0.8)
			else
				h.FillColor = Color3.new(1, 1, 1)
				h.FillTransparency = 1 - view.Flash * 0.8
			end
		end
	end
end)

function BattleRenderer.getOrigin(): Vector3
	return origin
end

return BattleRenderer
