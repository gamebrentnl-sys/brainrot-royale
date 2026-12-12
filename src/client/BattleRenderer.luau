--!strict
-- Laat het gevecht zien: bouwt voor elke troep een brainrot-poppetje (zie CharacterModels),
-- beweegt ze vloeiend tussen de server-updates door en speelt effecten af
-- (projectielen, inslagen, explosies, schadegetallen, levensbalken).
-- Alles hier is alleen voor de ogen; de server rekent het echte gevecht uit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local ArenaThemes = require(script.Parent.ArenaThemes)
local CameraController = require(script.Parent.CameraController)
local CardVFX = require(script.Parent.CardVFX)
local CharacterModels = require(script.Parent.CharacterModels)
local ImportedModels = require(script.Parent.ImportedModels)
local Effects = require(script.Parent.Effects)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local SceneLighting = require(script.Parent.SceneLighting)

local TILE = ArenaLayout.TileSize
-- Contourkleur per team: donkerblauw of donkerrood in plaats van één zwart, zodat je ook in een
-- kluwen ziet wie van wie is (zie het game feel-document, sectie Kleur).
local TEAM_INK = {
	[1] = Color3.fromRGB(16, 32, 74),
	[2] = Color3.fromRGB(74, 16, 32),
}
-- Roblox laat maximaal 31 Highlights tegelijk zien; we houden wat ruimte over.
local MAX_HIGHLIGHTS = 26
local SIDE_TOWER_TOP = 9 * ArenaBuilder.SideTowerScale
local KING_TOWER_TOP = 12 * ArenaBuilder.KingTowerScale

local VISUAL_SCALE = CharacterModels.VisualScale
-- Vliegende troepen zweven zoveel studs boven de grond.
local FLY_HEIGHT = 5

-- Game feel-getallen (zie het document "Game feel: kleur en animatie").
local FLASH_FADE = 0.1 -- witte flits kleurt in zoveel seconden terug
local HITSTOP_MIN, HITSTOP_MAX = 0.05, 0.12 -- bevriezen bij een klap, licht tot zwaar
local WINDUP = 0.08 -- aanloop van een klap van dichtbij
local TOWER_FALL_FREEZE = 0.15 -- toren staat even wit stil voordat hij ontploft

type UnitView = {
	Id: number,
	CardId: string,
	Side: number,
	Model: Model,
	Ring: Part,
	Shadow: Model,
	Highlight: Highlight?,
	HpBar: BillboardGui,
	HpFill: ImageLabel,
	Target: Vector3,
	Position: Vector3,
	Facing: Vector3,
	Height: number,
	Moving: number,
	Hp: number,
	SpawnTime: number,
	Landed: boolean,
	Rig: Juice.Rig,
	Squash: Juice.Spring,
	Time: number, -- eigen klok: staat stil tijdens hitstop
	AttackT: number, -- tijd sinds de aanval begon, -1 = geen aanval
	AttackMelee: boolean,
	AttackDir: Vector3,
	HitAt: number, -- wanneer de klap "aankomt" (0 = geen)
	HitPower: number, -- 0 = lichte klap, 1 = zware klap
	HitStop: number,
	Shake: number,
	Flash: number,
	FlashHold: number,
	Offset: number,
	Flying: boolean,
	Static: boolean, -- gebouwen: staan stil, geen loopanimatie
	Stunned: boolean,
	Slowed: boolean,
	MaxHp: number,
	Charge: boolean, -- laadt op voor een stormloop (van de server)
	Boost: boolean, -- sprint even sneller (van de server)
	Rage: number, -- opgebouwde woede/aura 0-3 (van de server)
	Fx: { [string]: any }, -- eigen geheugen van CardVFX (aura-onderdelen, timers, draai, hoogte)
}

type TowerView = {
	Spot: ArenaLayout.TowerSpot,
	Gui: BillboardGui,
	Fill: ImageLabel,
	Label: Hud.Text,
	Hp: number,
	Alive: boolean,
	Active: boolean,
	Highlight: Highlight?,
	Model: Model?,
	BasePivot: CFrame?,
	NextZzz: number,
	HitAt: number,
	HitPower: number,
	Flash: number,
	FlashHold: number,
	Jitter: number,
}

type DyingView = {
	View: UnitView,
	Age: number,
	Pivot: CFrame,
}

local BattleRenderer = {}

-- Vuurt als een toren valt: (kant van de toren, plek in de wereld). De UI laat dan een kroon wegvliegen.
local towerFallen = Instance.new("BindableEvent")
BattleRenderer.TowerFallen = towerFallen.Event

local origin = Vector3.zero
local arena: Folder? = nil

-- Hoogte van de bovenkant van een toren (schoten, levensbalk). Een gebakken arena heeft hogere torens en zet
-- zijn eigen maat als attribuut op het arena-mapje.
local function towerTop(isKing: boolean): number
	local a = arena
	local value = a and a:GetAttribute(if isKing then "KingTowerTop" else "SideTowerTop")
	if type(value) == "number" then
		return value
	end
	return if isKing then KING_TOWER_TOP else SIDE_TOWER_TOP
end

local visuals: Folder? = nil
local units: { [number]: UnitView } = {}
local dying: { DyingView } = {}
local towers: { [string]: TowerView } = {}
local highlightCount = 0
local clock = 0

local function worldPosition(x: number, y: number, height: number?): Vector3
	return ArenaLayout.toWorld(origin, x, y, height)
end

local function groundY(): number
	return origin.Y + ArenaLayout.GroundHeight
end

-- Levensbalken in de stijl van mockup v2: een donker spoor met een 2 px rand in de teamtint en een
-- vulling met een harde lichte streep bovenin (plaatjes uit ui_atlas3.png, maten in mockup-pixels).
-- Bij schade blijft een wit "spoor" even staan en loopt dan leeg, zodat je ziet hoeveel er net af ging.
-- BillboardGuis rekenen in schermpixels, dus de maat volgt Hud.scale (zelfde schaal als de HUD).
local billboards: { [BillboardGui]: Vector2 } = setmetatable({}, { __mode = "k" }) :: any
Hud.ScaleChanged:Connect(function(s: number)
	local k = s * Hud.boost
	for gui, size in billboards do
		gui.Size = UDim2.fromOffset(size.X * k, size.Y * k)
	end
end)

local function newBillboard(
	parent: Instance,
	adornee: BasePart,
	w: number,
	h: number,
	offsetY: number
): (BillboardGui, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = adornee
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = false
	billboards[gui] = Vector2.new(w, h)
	gui.Size = UDim2.fromOffset(w * Hud.scale * Hud.boost, h * Hud.scale * Hud.boost)
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	Hud.setDesign(root, w, h)
	root:SetAttribute("Boosted", true)
	root.Parent = gui
	gui.Parent = parent
	return gui, root
end

-- Balk (spoor + vulling) op (x, y) met maat (w, h) binnen `root`. Geeft de vulling terug: zet
-- Fill.Size = UDim2.fromScale(deel, 1).
local function addBar(
	root: Frame,
	x: number,
	y: number,
	w: number,
	h: number,
	side: number,
	detail: number?
): ImageLabel
	local team = if side == 1 then "Blue" else "Red"
	local track = Hud.image(root, "barTrack" .. team, x, y, w, h, detail)
	track.ZIndex = 1
	local inner = Hud.frame(root, "Back", x + 2, y + 2, w - 4, h - 4)
	inner.ZIndex = 2
	local trail = Instance.new("ImageLabel")
	trail.Name = "Trail"
	trail.BackgroundTransparency = 1
	trail.ImageColor3 = Color3.new(1, 1, 1)
	trail.ImageTransparency = 0.25
	trail.Size = UDim2.fromScale(1, 1)
	trail.ZIndex = 2
	trail.Parent = inner
	Hud.apply(trail, "bar" .. team, detail)
	local fill = Instance.new("ImageLabel")
	fill.Name = "Fill"
	fill.BackgroundTransparency = 1
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 3
	fill.Parent = inner
	Hud.apply(fill, "bar" .. team, detail)
	-- Het witte spoor kleurt wit door het plaatje heel licht te maken.
	trail.ImageColor3 = Color3.fromRGB(255, 255, 255)
	local whiteOverlay = Instance.new("Frame")
	whiteOverlay.BackgroundColor3 = Color3.new(1, 1, 1)
	whiteOverlay.BackgroundTransparency = 0.35
	whiteOverlay.BorderSizePixel = 0
	whiteOverlay.Size = UDim2.fromScale(1, 1)
	whiteOverlay.ZIndex = 2
	whiteOverlay.Parent = trail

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
	return fill
end

-- Kleine balk boven een troep (zonder getal), zichtbaar na schade.
local function makeBar(
	parent: Instance,
	adornee: BasePart,
	width: number,
	offsetY: number,
	side: number
): (BillboardGui, ImageLabel)
	local gui, root = newBillboard(parent, adornee, width, 14, offsetY)
	local fill = addBar(root, 0, 0, width, 14, side, 0.75)
	return gui, fill
end

local function newHighlight(adornee: Instance, parent: Instance, side: number): Highlight?
	if highlightCount >= MAX_HIGHLIGHTS then
		return nil
	end
	highlightCount += 1
	local h = Instance.new("Highlight")
	h.Adornee = adornee
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	-- Geen omlijning (zachte look zoals in het genre); de Highlight is er alleen voor de witte flits.
	h.OutlineColor = TEAM_INK[side] or TEAM_INK[1]
	h.OutlineTransparency = 1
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
	ImportedModels.tint(model, teamColor)
	local start = worldPosition(snap.x, snap.y)
	local facing = if snap.side == 1 then Vector3.new(0, 0, -1) else Vector3.new(0, 0, 1)
	model:PivotTo(CFrame.lookAt(start + Vector3.new(0, 10, 0), start + Vector3.new(0, 10, 0) + facing))
	model.Parent = folder
	local rig = Juice.rig(model)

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
	local shadow = Effects.blobShadow(folder, start, diameter + 1.6)

	local root = model.PrimaryPart :: BasePart
	local hpBar, hpFill = makeBar(folder, root, math.clamp(diameter * 16, 70, 110), height + 1.6, snap.side)
	hpBar.Enabled = false

	return {
		Id = snap.id,
		CardId = snap.card,
		Side = snap.side,
		Model = model,
		Ring = ringPart,
		Shadow = shadow,
		Highlight = newHighlight(model, model, snap.side),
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
		Rig = rig,
		Squash = Juice.spring(),
		Time = 0,
		AttackT = -1,
		AttackMelee = false,
		AttackDir = facing,
		HitAt = 0,
		HitPower = 0,
		HitStop = 0,
		Shake = 0,
		Flash = 0,
		FlashHold = 0,
		Offset = math.random() * 10,
		Flying = troop.Flying == true,
		Static = troop.Building == true,
		Stunned = false,
		Slowed = false,
		MaxHp = snap.maxHp,
		Charge = false,
		Boost = false,
		Rage = 0,
		Fx = {},
	}
end

-- Doodgaan: niet meteen weg, maar eerst wit oplichten, even opzwellen en dan wegkrimpen
-- (0,06 s op, 0,12 s weg). Pas dan het wolkje en de snippers.
local function destroyUnit(view: UnitView)
	pcall(CardVFX.cleanup, view)
	view.HpBar:Destroy()
	view.Shadow:Destroy()
	local ring = view.Ring
	local tween = TweenService:Create(ring, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Transparency = 1 })
	tween.Completed:Once(function()
		ring:Destroy()
	end)
	tween:Play()
	local h = view.Highlight
	if h then
		h.FillColor = Color3.new(1, 1, 1)
		h.FillTransparency = 0
	end
	table.insert(dying, { View = view, Age = 0, Pivot = view.Model:GetPivot() })
end

local function finishDeath(view: UnitView)
	local card = Cards.get(view.CardId)
	local center = view.Position + Vector3.new(0, view.Height / 2, 0)
	local color = if card then card.Color else Color3.new(1, 1, 1)
	local ok, custom = pcall(CardVFX.death, view)
	if not (ok and custom) then
		Effects.poof(center, Color3.new(1, 1, 1), view.Height + 3, 0.35)
		Effects.burst(center, { color, Color3.new(1, 1, 1), GameConfig.TeamColors[view.Side] }, 10, 22, 0.7)
	end
	releaseHighlight(view.Highlight)
	view.Highlight = nil
	view.Model:Destroy()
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

-- Wie wordt er geraakt? De dichtstbijzijnde troep of toren van de andere kant bij (x, y).
local function findVictim(attackerSide: number, x: number, y: number): (UnitView?, TowerView?)
	local best: UnitView? = nil
	local bestDistance = 1.5
	local target = worldPosition(x, y)
	for _, view in units do
		if view.Side ~= attackerSide then
			local d = (Vector3.new(view.Target.X, 0, view.Target.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude
				/ TILE
			if d < bestDistance then
				best = view
				bestDistance = d
			end
		end
	end
	if best then
		return best, nil
	end
	for _, tower in towers do
		local spot = tower.Spot
		if spot.Side ~= attackerSide and tower.Alive and math.abs(spot.X - x) < 2.5 and math.abs(spot.Y - y) < 2.5 then
			return nil, tower
		end
	end
	return nil, nil
end

-- Voor CardVFX: alle vijanden van `side` binnen `radius` studs van `center` (ijsblokken, bliksemvonken).
CardVFX.setQuery(function(side: number, center: Vector3, radius: number): { CardVFX.Target }
	local found: { CardVFX.Target } = {}
	for _, view in units do
		if view.Side ~= side then
			local d = Vector3.new(view.Position.X - center.X, 0, view.Position.Z - center.Z).Magnitude
			if d <= radius + 1 then
				local base = view.Position + Vector3.new(0, if view.Flying then FLY_HEIGHT else 0, 0)
				table.insert(found, { Position = base, Height = view.Height, Tower = false })
			end
		end
	end
	for _, tower in towers do
		local spot = tower.Spot
		if spot.Side ~= side and tower.Alive then
			local base = worldPosition(spot.X, spot.Y)
			local d = Vector3.new(base.X - center.X, 0, base.Z - center.Z).Magnitude
			if d <= radius + ArenaLayout.towerRadius(spot.IsKing) * TILE then
				table.insert(found, {
					Position = base,
					Height = towerTop(spot.IsKing),
					Tower = true,
				})
			end
		end
	end
	return found
end)

-- Zet de klap op het slachtoffer klaar: flits, hitstop en deuk gebeuren in de frame-update.
local function landHit(victim: UnitView?, tower: TowerView?, at: number)
	if victim then
		victim.HitAt = at
	elseif tower then
		tower.HitAt = at
	end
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
		local top = worldPosition(spot.X, spot.Y, towerTop(spot.IsKing))
		if spot.IsKing then
			local victim, victimTower = findVictim(effect.side, tx, ty)
			landHit(victim, victimTower, math.huge)
			Effects.projectile("brain", top, to, 0.3, teamColor, function()
				impact(to, Color3.fromRGB(255, 140, 200), false)
				landHit(victim, victimTower, clock)
			end)
		else
			Effects.poof(top, Color3.fromRGB(255, 240, 200), 2.5, 0.15)
			local victim, victimTower = findVictim(effect.side, tx, ty)
			landHit(victim, victimTower, math.huge)
			Effects.projectile("cannon", top, to, 0.35, teamColor, function()
				impact(to, Color3.fromRGB(90, 85, 100), false)
				landHit(victim, victimTower, clock)
			end)
		end
		return
	end

	local victim, victimTower = findVictim(effect.side, tx, ty)
	local cardId = effect.card or (if attacker then attacker.CardId else "")
	if attacker then
		local direction = Vector3.new(to.X - attacker.Position.X, 0, to.Z - attacker.Position.Z)
		if direction.Magnitude > 0.01 then
			attacker.Facing = direction.Unit
			attacker.AttackDir = direction.Unit
		end
		-- Aanval in drie fases (aanloop, klap, na-zwaai); zie de frame-update.
		attacker.AttackT = 0
		attacker.AttackMelee = not effect.ranged and cardId ~= "LampadinaMagica"
	end

	local from = if attacker
		then attacker.Position + Vector3.new(0, attacker.Height * 0.7 + (if attacker.Flying then FLY_HEIGHT else 0), 0)
		else worldPosition(effect.x, effect.y, 3)

	-- Eigen effect van deze kaart (zie CardVFX.luau). Geeft true als het projectiel daar al geregeld is;
	-- klappen van dichtbij krijgen er alleen iets bij en lopen verder hieronder.
	local handled = CardVFX.hit({
		card = cardId,
		side = effect.side,
		team = teamColor,
		from = from,
		to = to,
		attacker = attacker,
		splash = splash * TILE,
		level = effect.level or 0,
		tag = effect.tag,
		ranged = effect.ranged == true,
		windup = WINDUP,
		hold = function()
			landHit(victim, victimTower, math.huge)
		end,
		land = function()
			landHit(victim, victimTower, clock)
		end,
	})
	if handled then
		return
	end

	if cardId == "LampadinaMagica" then
		local zapColor = Color3.fromRGB(255, 235, 110)
		Effects.zap(from, to, zapColor)
		landHit(victim, victimTower, clock)
		if splash > 0 then
			Effects.ring(to, zapColor, splash * TILE, 0.35)
		end
	elseif effect.ranged then
		local look = if cardId == "PolpoPizzaiolo" then "pizza" elseif cardId == "Cannoncino" then "cannon" else "ball"
		-- Elke kaart schiet in zijn eigen kleur, zo zie je wie er schiet.
		local shotCard = Cards.get(cardId)
		local shotColor = if look == "ball" and shotCard then shotCard.Color else teamColor
		landHit(victim, victimTower, math.huge)
		Effects.projectile(look, from, to, 0.3, shotColor, function()
			landHit(victim, victimTower, clock)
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
		-- Klap van dichtbij: na de aanloop komt de klap aan. Op dat moment bevriezen aanvaller en
		-- slachtoffer even (hitstop, zoals Sakurai het in Smash Bros doet).
		landHit(victim, victimTower, clock + WINDUP)
		task.delay(WINDUP, function()
			local card = Cards.get(cardId)
			impact(to, if card then card.Color else teamColor, true)
			if attacker then
				local power = if victim then victim.HitPower else 0.5
				attacker.HitStop = math.max(attacker.HitStop, HITSTOP_MIN + (HITSTOP_MAX - HITSTOP_MIN) * power)
			end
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
	if
		CardVFX.spell({
			card = effect.card or "",
			side = effect.side,
			team = GameConfig.TeamColors[effect.side],
			at = target,
			radius = radius,
			delay = delay,
		})
	then
		return
	end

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
	if
		CardVFX.zone({
			card = effect.card or "",
			side = effect.side,
			team = GameConfig.TeamColors[effect.side],
			at = worldPosition(effect.x, effect.y),
			radius = radius,
			delay = duration,
		})
	then
		return
	end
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
		if
			effect.card
			and CardVFX.boom({
				card = effect.card,
				side = effect.side,
				team = GameConfig.TeamColors[effect.side],
				at = worldPosition(effect.x, effect.y),
				radius = radius,
				delay = 0,
			})
		then
			return
		end
		Effects.explosion(worldPosition(effect.x, effect.y, 1), radius)
		local card = effect.card and Cards.get(effect.card)
		if card and card.Spell then
			CameraController.addTrauma(0.45)
		else
			-- Kleinere ontploffing, bijvoorbeeld als een troep sterft.
			CameraController.addTrauma(0.2)
		end
	elseif effect.kind == "zone" then
		playZone(effect)
	elseif effect.kind == "spawn" then
		local tx, ty = effect.tx, effect.ty
		pcall(CardVFX.spawn, {
			card = effect.card or "",
			side = effect.side,
			team = GameConfig.TeamColors[effect.side],
			at = worldPosition(effect.x, effect.y),
			radius = 1,
			delay = 0,
			to = if tx and ty then worldPosition(tx, ty) else nil,
		})
	end
end

-- Korte lichtflits over het hele beeld (een toren valt). Eigen kleurfilter, zodat de gewone
-- kleurinstellingen van SceneLighting niet veranderen.
local flashTween: Tween? = nil
local function screenFlash(amount: number, time: number)
	local effect = Lighting:FindFirstChild("BrainrotFlash")
	if not (effect and effect:IsA("ColorCorrectionEffect")) then
		local created = Instance.new("ColorCorrectionEffect")
		created.Name = "BrainrotFlash"
		created.Parent = Lighting
		effect = created
	end
	local cc = effect :: ColorCorrectionEffect
	cc.Enabled = true
	cc.Brightness = amount
	if flashTween then
		flashTween:Cancel()
	end
	local tween = TweenService:Create(cc, TweenInfo.new(time, Enum.EasingStyle.Quad), { Brightness = 0 })
	flashTween = tween
	tween:Play()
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

local function createTowerBars(levels: { number }?)
	local folder = visuals
	if not folder then
		return
	end
	for _, spot in ArenaLayout.Towers do
		-- Compacte balk zoals in het genre: bij de tegenstander boven de toren, bij jou eronder
		-- (aan de kant van de camera), zodat de balken de torens niet bedekken.
		-- De koningstoren van jezelf krijgt de balk ook erboven: eronder valt hij achter het kaartpaneel.
		local mine = spot.Side == 1 and not spot.IsKing
		local barY = if mine then spot.Y - (if spot.IsKing then 2.9 else 2.3) else spot.Y
		local barHeight = if mine then 0.5 else towerTop(spot.IsKing) + (if spot.IsKing then 5 else 4.5)
		local anchor = Effects.newPart(
			Vector3.one * 0.2,
			CFrame.new(worldPosition(spot.X, barY, barHeight)),
			Color3.new()
		) or Instance.new("Part")
		anchor.Transparency = 1
		anchor.Parent = folder

		-- Maten uit mockup v2: zijtoren 118x18, koning 133x18, schildje 32x38 links, getal (26) erboven
		-- in een lichte teamtint.
		local barW = if spot.IsKing then 133 else 118
		local gui, root = newBillboard(folder, anchor, 28 + barW, 60, 0)
		local fill = addBar(root, 28, 34, barW, 18, spot.Side)
		local team = if spot.Side == 1 then "Blue" else "Red"
		local shield = Hud.image(root, "shield" .. team, 0, 22, 32, 38)
		shield.ZIndex = 5
		local ink = if spot.Side == 1 then Hud.Inks.Blue else Hud.Inks.Red
		local level = Hud.text(root, tostring(levels and levels[spot.Side] or 1), 16, 30, 22, {
			Align = 0.5,
			Ink = ink,
		})
		level.Frame.ZIndex = 6
		local label = Hud.text(root, "", 32, 4, 26, {
			Color = if spot.Side == 1 then Color3.fromRGB(191, 224, 255) else Color3.fromRGB(243, 194, 204),
			Ink = ink,
		})
		label.Frame.ZIndex = 6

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
			BasePivot = nil,
			NextZzz = 0,
			HitAt = 0,
			HitPower = 0,
			Flash = 0,
			FlashHold = 0,
			Jitter = 0,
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
	for _, entry in dying do
		releaseHighlight(entry.View.Highlight)
	end
	dying = {}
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
	CardVFX.clear()
	Effects.setParent(nil, 0)
end

-- `arenaIndex`: welke arena (0 = Trainingsdojo, 1-6), bepaalt de look en het licht.
function BattleRenderer.start(newOrigin: Vector3, levels: { number }?, arenaIndex: number?)
	BattleRenderer.clear()
	origin = newOrigin
	local built = ArenaBuilder.build(origin, "BattleArena", arenaIndex)
	arena = built
	local baked = built:GetAttribute("Baked") == true
	SceneLighting.setMood(ArenaThemes.get(arenaIndex).Mood, baked)
	-- Gebakken arena: camera zoals in het genre (~55 graden, smalle lens); anders de oude steile camera.
	if baked then
		CameraController.setLens(GameConfig.BakedArena.CameraPitch, GameConfig.BakedArena.CameraFov)
	else
		CameraController.setLens(nil, nil)
	end
	local folder = Instance.new("Folder")
	folder.Name = "BattleVisuals"
	folder.Parent = Workspace
	visuals = folder
	Effects.setParent(folder, groundY())
	CardVFX.start(origin)
	createTowerBars(levels)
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
			view.BasePivot = model:GetPivot()
			view.Highlight = newHighlight(model, folder, view.Spot.Side)
			if view.Spot.IsKing then
				setKingAwake(model, tower.active)
			end
		end
	end

	local top = worldPosition(view.Spot.X, view.Spot.Y, towerTop(view.Spot.IsKing))
	if view.Hp >= 0 and tower.hp < view.Hp and tower.alive then
		local damage = view.Hp - tower.hp
		Effects.text(
			top + Vector3.new(math.random() * 2 - 1, 1, 0),
			`-{damage}`,
			Color3.fromRGB(255, 235, 235),
			20,
			0.7
		)
		-- Flits en naveren in de frame-update; een schot laat dit pas bij aankomst gebeuren.
		view.HitAt = clock
		view.HitPower = math.clamp((damage - 40) / 220, 0, 1)
	end
	view.Hp = tower.hp

	if view.Alive and not tower.alive then
		-- Groot moment: de toren bevriest eerst even helemaal wit (spanning), dan pas de knal.
		view.Alive = false
		view.Gui.Enabled = false
		view.HitAt = 0
		local h = view.Highlight
		view.Highlight = nil
		if h then
			h.FillColor = Color3.new(1, 1, 1)
			h.FillTransparency = 0
		end
		local base = worldPosition(view.Spot.X, view.Spot.Y, 4)
		local isKing = view.Spot.IsKing
		local battleFolder = folder
		task.delay(TOWER_FALL_FREEZE, function()
			releaseHighlight(h)
			if visuals ~= battleFolder then
				return -- het gevecht is intussen afgelopen
			end
			Effects.explosion(base, if isKing then 9 else 7, {
				GameConfig.TeamColors[view.Spot.Side],
				Color3.fromRGB(214, 208, 226),
				Color3.fromRGB(150, 142, 170),
			})
			Effects.ring(base, Color3.new(1, 1, 1), if isKing then 22 else 16, 0.45)
			Effects.dust(base, if isKing then 7 else 5)
			Effects.text(base + Vector3.new(0, 8, 0), "BOEM!", Color3.fromRGB(255, 220, 80), 40, 1.1)
			towerFallen:Fire(view.Spot.Side, base + Vector3.new(0, 6, 0))
			CameraController.addTrauma(if isKing then 1 else 0.7)
			screenFlash(if isKing then 0.3 else 0.22, 0.3)
			local a = arena
			if a then
				ArenaBuilder.destroyTower(a, view.Spot.Id)
			end
		end)
		return
	end

	if tower.alive then
		view.Fill.Size = UDim2.fromScale(math.clamp(tower.hp / tower.maxHp, 0, 1), 1)
		view.Label:set(tostring(tower.hp))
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
				-- Klap! Hoe zwaarder (absoluut of als deel van het leven), hoe meer flits en hitstop.
				-- Een schot of klap van dichtbij zet HitAt daarna nog op het moment van aankomst.
				local damage = view.Hp - snap.hp
				view.HitPower = math.clamp(math.max((damage - 40) / 220, damage / snap.maxHp * 2), 0, 1)
				view.HitAt = clock
			end
			view.Hp = snap.hp
			view.Stunned = snap.stun == true
			view.Slowed = snap.slow == true
			view.MaxHp = snap.maxHp
			view.Charge = snap.charge == true
			view.Boost = snap.boost == true
			view.Rage = snap.rage or 0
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

local function easeOutQuad(t: number): number
	return 1 - (1 - t) * (1 - t)
end

-- Aanval in drie fases (Disney: anticipatie, actie, follow-through).
-- Geeft terug: verschuiving naar voren (studs), extra hoogte-schaal en rek naar voren.
local function attackPose(view: UnitView): (number, number, number)
	local t = view.AttackT
	if t < 0 then
		return 0, 0, 1
	end
	local reach = 0.3 * view.Height + 0.6
	local back = 0.12 * view.Height
	if view.AttackMelee then
		if t < WINDUP then
			-- Aanloop: terugleunen en inzakken.
			local a = t / WINDUP
			a *= a
			return -back * a, -0.1 * a, 1
		elseif t < WINDUP + 0.05 then
			-- Klap: in een flits naar voren, uitgerekt.
			local b = easeOutQuad((t - WINDUP) / 0.05)
			return -back + (reach + back) * b, -0.05, 1 + 0.18 * b
		elseif t < WINDUP + 0.3 then
			-- Na-zwaai: rustig terug.
			local c = (t - WINDUP - 0.05) / 0.25
			local left = (1 - c) * (1 - c)
			return reach * left, -0.05 * left, 1 + 0.18 * left
		end
	else
		-- Schieten: terugslag naar achteren en een klein deukje.
		if t < 0.06 then
			local a = t / 0.06
			return -back * a, -0.08 * a, 1
		elseif t < 0.26 then
			local c = (t - 0.06) / 0.2
			local left = (1 - c) * (1 - c)
			return -back * left, -0.08 * left, 1
		end
	end
	view.AttackT = -1
	return 0, 0, 1
end

-- Witte flits op een Highlight: eerst `FlashHold` seconden helemaal wit, dan terugkleuren.
local function stepFlash(flash: number, hold: number, dt: number): (number, number)
	if hold > 0 then
		return 1, math.max(0, hold - dt)
	end
	return math.max(0, flash - dt / FLASH_FADE), 0
end

local function updateUnit(view: UnitView, dt: number, ground: number)
	-- De klap komt aan: flits, hitstop met trillen en een deuk.
	if view.HitAt > 0 and clock >= view.HitAt then
		view.HitAt = 0
		local power = view.HitPower
		view.Flash = 1
		view.FlashHold = 0.035 + 0.03 * power
		view.HitStop = math.max(view.HitStop, HITSTOP_MIN + (HITSTOP_MAX - HITSTOP_MIN) * power)
		view.Shake = 0.15 + 0.15 * power + 0.02 * view.Height
		view.Squash.V -= 1.8 + 2.2 * power
	end

	-- Hitstop: dit poppetje staat even stil (zijn eigen klok loopt niet), het slachtoffer trilt.
	local frozen = view.HitStop > 0
	local localDt = dt
	local jitter = Vector3.zero
	if frozen then
		view.HitStop = math.max(0, view.HitStop - dt)
		localDt = 0
		if view.Shake > 0 then
			jitter = Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1) * view.Shake
		end
	else
		view.Shake = 0
	end
	view.Time += localDt
	if view.AttackT >= 0 then
		view.AttackT += localDt
	end

	local previous = view.Position
	local nextPos = if frozen then previous else previous:Lerp(view.Target, 1 - math.exp(-localDt * 12))
	local delta = Vector3.new(view.Target.X - previous.X, 0, view.Target.Z - previous.Z)
	if delta.Magnitude > 0.05 then
		view.Facing = view.Facing:Lerp(delta.Unit, math.min(1, localDt * 10))
		view.Moving = math.min(1, view.Moving + localDt * 6)
	else
		view.Moving = math.max(0, view.Moving - localDt * 6)
	end
	view.Position = nextPos

	-- Neerzetten: valt versnellend uit de lucht (uitgerekt), landt plat en veert terug.
	local age = clock - view.SpawnTime
	local drop = 0
	local fallStretch = 0
	if age < 0.3 then
		local t = 1 - age / 0.3
		drop = t * t * 10
		fallStretch = 0.15 * t
	end
	if not view.Landed and age >= 0.3 then
		view.Landed = true
		view.Squash.X = if view.Flying then -0.15 else -0.3
		view.Squash.V = 0
		Effects.dust(Vector3.new(nextPos.X, ground, nextPos.Z), view.Height * 0.5 + 1)
		Effects.ring(nextPos, GameConfig.TeamColors[view.Side], view.Height * 0.8 + 2, 0.4)
		pcall(CardVFX.deploy, view)
	end
	pcall(CardVFX.step, view, localDt)
	local fx = view.Fx
	local spring = Juice.step(view.Squash, dt)

	-- Verdoofde of bevroren troepen staan stil; gebouwen lopen en ademen niet.
	local alive = if view.Static or view.Stunned then 0 else 1
	local phase = view.Time * 11 + view.Offset
	local step = math.abs(math.sin(phase))
	local hop = step * 0.12 * view.Height * view.Moving * alive
	-- Bij elke stap even inzakken (voet op de grond), bovenin iets uitrekken.
	local walkSquash = (step - 0.35) * 0.12 * view.Moving * alive
	-- Ademen als hij stilstaat: nooit helemaal stil.
	local breath = math.sin(view.Time * 7 + view.Offset) * 0.03 * (1 - view.Moving) * alive
	local waddle = math.sin(phase) * math.rad(9) * view.Moving * alive
	if view.Flying then
		-- Vliegers zweven en deinen zachtjes op en neer in plaats van te huppelen.
		hop = FLY_HEIGHT + math.sin(view.Time * 4 + view.Offset) * 0.4
		walkSquash = 0
		breath = math.sin(view.Time * 4 + view.Offset) * 0.03
		waddle *= 0.3
	end

	local reach, attackSquash, stretch = attackPose(view)

	local facing = Vector3.new(view.Facing.X, 0, view.Facing.Z)
	if facing.Magnitude < 0.01 then
		facing = Vector3.new(0, 0, -1)
	end
	-- Extra's van CardVFX: zweven/zwieren (Offset), over de rivier springen (Lift), draaitrap (Spin)
	-- en een lage hurkhouding vóór een stormloop (Crouch).
	local extra: Vector3 = fx.Offset or Vector3.zero
	local lift: number = fx.Lift or 0
	local spin: number = fx.Spin or 0
	local crouch = fx.Crouch == true
	local drawPos = nextPos + view.AttackDir * reach + jitter + extra + Vector3.new(0, hop + drop + lift, 0)
	local lean = math.rad(if crouch then -22 else -8) * (if crouch then 1 else view.Moving) * alive
	local height = 1 + spring + walkSquash + breath + attackSquash + fallStretch + (if crouch then -0.18 else 0)
	Juice.pose(
		view.Rig,
		CFrame.lookAt(drawPos, drawPos + facing.Unit) * CFrame.Angles(0, spin, 0) * CFrame.Angles(lean, 0, waddle),
		Juice.volume(height, stretch)
	)
	view.Ring.CFrame = CFrame.new(Vector3.new(nextPos.X, ground + 0.3, nextPos.Z)) * CFrame.Angles(0, 0, math.pi / 2)
	view.Shadow:PivotTo(CFrame.new(Vector3.new(nextPos.X, ground + 0.22, nextPos.Z)) * CFrame.Angles(0, 0, math.pi / 2))

	view.Flash, view.FlashHold = stepFlash(view.Flash, view.FlashHold, dt)
	local h = view.Highlight
	if h then
		if view.Flash > 0 then
			h.FillColor = Color3.new(1, 1, 1)
			h.FillTransparency = 1 - view.Flash
		elseif view.Stunned then
			-- Bevroren of verdoofd: lichtblauwe gloed.
			h.FillColor = Color3.fromRGB(150, 220, 255)
			h.FillTransparency = 0.45
		elseif view.Slowed then
			-- Vertraagd: koele cyaan "slow-motion" gloed.
			h.FillColor = Color3.fromRGB(130, 230, 240)
			h.FillTransparency = 0.65
		else
			h.FillTransparency = 1
		end
	end
end

local function updateTowerFeel(view: TowerView, dt: number)
	if not view.Alive then
		return
	end
	if view.HitAt > 0 and clock >= view.HitAt then
		view.HitAt = 0
		view.Flash = 1
		view.FlashHold = 0.03
		-- Alleen flinke klappen laten de toren naveren.
		if view.HitPower > 0.3 then
			view.Jitter = 0.1
		end
	end
	view.Flash, view.FlashHold = stepFlash(view.Flash, view.FlashHold, dt)
	local h = view.Highlight
	if h then
		h.FillColor = Color3.new(1, 1, 1)
		-- Torens zijn groot: een halve flits is genoeg, anders verdwijnt de vorm.
		h.FillTransparency = 1 - view.Flash * 0.7
	end
	local model, base = view.Model, view.BasePivot
	if model and base and view.Jitter > 0 then
		view.Jitter = math.max(0, view.Jitter - dt)
		if view.Jitter > 0 and model.Parent then
			local amount = 0.1 + view.HitPower * 0.15
			model:PivotTo(base * CFrame.new((math.random() * 2 - 1) * amount, 0, (math.random() * 2 - 1) * amount))
		elseif model.Parent then
			model:PivotTo(base)
		end
	end
end

local function updateDying(entry: DyingView, dt: number): boolean
	entry.Age += dt
	local t = entry.Age
	local view = entry.View
	local scale
	if t < 0.06 then
		scale = 1 + 0.2 * (t / 0.06)
	else
		local k = math.min(1, (t - 0.06) / 0.12)
		scale = math.max(0.05, 1.2 * (1 - k * k))
	end
	if view.Model.Parent then
		Juice.pose(view.Rig, entry.Pivot, Vector3.one * scale)
	end
	if t >= 0.18 then
		finishDeath(view)
		return true
	end
	return false
end

-- Elke frame: laat de poppetjes vallen, lopen, ademen, uithalen, oplichten en doodgaan.
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local ground = groundY()
	for _, view in units do
		updateUnit(view, dt, ground)
	end
	for _, tower in towers do
		updateTowerFeel(tower, dt)
	end
	for i = #dying, 1, -1 do
		local ok, done = pcall(updateDying, dying[i], dt)
		if not ok or done then
			if not ok then
				pcall(finishDeath, dying[i].View)
			end
			table.remove(dying, i)
		end
	end
end)

function BattleRenderer.getOrigin(): Vector3
	return origin
end

return BattleRenderer
