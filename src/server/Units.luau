--!strict
-- Basisbewerkingen op troepen, gebouwen en torens: aanmaken, schade, verdoven, vertragen, wegduwen,
-- ontploffingen en zones op de grond. Combat, Battle en Twists gebruiken deze functies allemaal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ServerTypes = require(script.Parent.ServerTypes)

type Entity = ServerTypes.Entity
type Battle = ServerTypes.Battle

local Units = {}

-- Twists.luau kan hier inhaken om schade aan te passen of te reageren op geraakt worden.
-- (Zo hoeft deze module Twists niet te kennen.)
Units.Hooks = {
	damageTaken = nil :: ((battle: Battle, target: Entity, amount: number) -> number)?,
	damaged = nil :: ((battle: Battle, target: Entity) -> ())?,
}

function Units.newEntity(battle: Battle): Entity
	battle.NextId += 1
	return {
		Id = battle.NextId,
		TowerId = "",
		IsTower = false,
		IsKing = false,
		CardId = "",
		Side = 1,
		X = 0,
		Y = 0,
		Radius = 0.5,
		Hp = 1,
		MaxHp = 1,
		Alive = true,
		Damage = 0,
		HitSpeed = 1,
		Range = 0,
		Sight = 0,
		Speed = 0,
		TargetsBuildingsOnly = false,
		SplashRadius = 0,
		Ranged = false,
		Active = true,
		DeployTimer = 0,
		Cooldown = 0,
		Target = nil,
		Locked = false,
		Power = 1,

		Troop = nil,
		Flying = false,
		HitsAir = false,
		IsBuilding = false,
		StunTimer = 0,
		SlowTimer = 0,
		SlowAmount = 0,
		SpawnTimer = 0,
		ChargeDistance = 0,
		Charging = false,
		RampTarget = nil,
		RampTimer = 0,
		DeathHandled = false,
		TwistState = {},
	}
end

-- Hoe sterk een kaart van deze kant is door zijn level (1 = level 1, elk level +10%).
function Units.powerFor(battle: Battle, side: number, cardId: string): number
	local state = battle.Sides[side]
	if not state then
		return 1
	end
	return Progression.power(state.Levels[cardId] or state.BaseLevel)
end

-- Zet de troepen van een kaart neer rond (x, y). Geeft de nieuwe troepen terug.
function Units.spawnTroop(
	battle: Battle,
	side: number,
	cardId: string,
	x: number,
	y: number,
	deployTime: number,
	countOverride: number?
): { Entity }
	local card = Cards.get(cardId)
	local troop = card and card.Troop
	if not troop then
		return {}
	end
	local count = countOverride or troop.Count
	local power = Units.powerFor(battle, side, cardId)
	local spawned = {}
	for i = 1, count do
		local unit = Units.newEntity(battle)
		unit.CardId = cardId
		unit.Side = side
		-- Meerdere exemplaren in een klein rondje.
		if count > 1 then
			local angle = (i / count) * math.pi * 2
			local spread = if count > 6 then 1.0 else 0.6
			unit.X = x + math.cos(angle) * spread
			unit.Y = y + math.sin(angle) * spread
		else
			unit.X = x
			unit.Y = y
		end
		unit.Radius = troop.Radius
		unit.Power = power
		unit.Hp = math.floor(troop.Hp * power + 0.5)
		unit.MaxHp = unit.Hp
		unit.Damage = troop.Damage * power
		unit.HitSpeed = troop.HitSpeed
		unit.Range = troop.Range
		unit.Sight = troop.Sight
		unit.Speed = troop.Speed
		unit.TargetsBuildingsOnly = troop.TargetsBuildingsOnly
		unit.SplashRadius = troop.SplashRadius
		unit.Ranged = troop.Ranged
		unit.DeployTimer = deployTime
		unit.Troop = troop
		unit.Flying = troop.Flying == true
		unit.HitsAir = troop.HitsAir == true
		unit.IsBuilding = troop.Building == true
		local spawn = troop.Spawn
		if spawn then
			-- Eerste keer oproepen gebeurt na de helft van de wachttijd.
			unit.SpawnTimer = spawn.Interval * 0.5
		end
		table.insert(battle.Entities, unit)
		table.insert(spawned, unit)
	end
	return spawned
end

function Units.dealDamage(battle: Battle, target: Entity, amount: number)
	if not target.Alive or amount <= 0 then
		return
	end
	local hook = Units.Hooks.damageTaken
	if hook then
		amount = hook(battle, target, amount)
	end
	target.Hp -= amount
	if target.IsKing and not target.Active then
		target.Active = true
	end
	if target.Hp <= 0 then
		target.Hp = 0
		target.Alive = false
	end
	local damaged = Units.Hooks.damaged
	if damaged and target.Alive then
		damaged(battle, target)
	end
end

-- Verdoven/bevriezen: kan even niets doen, en opladen of oplopende schade begint opnieuw.
function Units.stun(target: Entity, seconds: number)
	if seconds <= 0 or not target.Alive then
		return
	end
	target.StunTimer = math.max(target.StunTimer, seconds)
	target.Charging = false
	target.ChargeDistance = 0
	target.RampTarget = nil
	target.RampTimer = 0
	target.Locked = false
end

function Units.slow(target: Entity, amount: number, seconds: number)
	if amount <= 0 or seconds <= 0 or not target.Alive or target.IsTower then
		return
	end
	if amount >= target.SlowAmount or target.SlowTimer <= 0 then
		target.SlowAmount = amount
	end
	target.SlowTimer = math.max(target.SlowTimer, seconds)
end

-- Duwt een troep weg van punt (fromX, fromY). Torens, gebouwen en tanks blijven staan.
function Units.knockback(target: Entity, fromX: number, fromY: number, distance: number)
	if distance <= 0 or target.IsTower or target.IsBuilding or not target.Alive or target.MaxHp > 1000 then
		return
	end
	local dx, dy = target.X - fromX, target.Y - fromY
	local d = math.sqrt(dx * dx + dy * dy)
	if d < 0.01 then
		dx, dy, d = 0, if target.Side == 1 then -1 else 1, 1
	end
	target.X += dx / d * distance
	target.Y += dy / d * distance
	target.Locked = false
end

-- Hoe snel deze troep nu beweegt en aanvalt (1 = normaal, 0.65 = 35% trager).
function Units.slowFactor(unit: Entity): number
	if unit.SlowTimer > 0 then
		return 1 - unit.SlowAmount
	end
	return 1
end

-- Raakt deze aanval of ontploffing dit doel? Vliegende troepen alleen als `hitsAir`.
function Units.canHit(e: Entity, hitsAir: boolean): boolean
	return e.Alive and (hitsAir or not e.Flying)
end

-- Alle vijanden van `side` binnen `radius` rond (x, y).
function Units.enemiesInRadius(
	battle: Battle,
	side: number,
	x: number,
	y: number,
	radius: number,
	hitsAir: boolean
): { Entity }
	local found = {}
	for _, e in battle.Entities do
		if e.Side ~= side and Units.canHit(e, hitsAir) then
			local dx, dy = e.X - x, e.Y - y
			if math.sqrt(dx * dx + dy * dy) - e.Radius <= radius then
				table.insert(found, e)
			end
		end
	end
	return found
end

-- Ontploffing: schade aan alle vijanden in de cirkel (torens krijgen `towerMultiplier` daarvan).
function Units.explode(
	battle: Battle,
	side: number,
	x: number,
	y: number,
	radius: number,
	damage: number,
	towerMultiplier: number,
	cardId: string?
)
	for _, e in Units.enemiesInRadius(battle, side, x, y, radius, true) do
		Units.dealDamage(battle, e, if e.IsTower then damage * towerMultiplier else damage)
	end
	table.insert(battle.Effects, {
		kind = "boom",
		side = side,
		card = cardId,
		x = x,
		y = y,
		radius = radius,
	})
end

function Units.addZone(battle: Battle, zone: ServerTypes.Zone, cardId: string)
	table.insert(battle.Zones, zone)
	table.insert(battle.Effects, {
		kind = "zone",
		side = zone.Side,
		card = cardId,
		x = zone.X,
		y = zone.Y,
		radius = zone.Radius,
		delay = zone.Timer,
	})
end

function Units.distance(a: Entity, b: Entity): number
	local dx, dy = a.X - b.X, a.Y - b.Y
	return math.sqrt(dx * dx + dy * dy)
end

return Units
