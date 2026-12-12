--!strict
-- Het rekenwerk van het gevecht: doelwit kiezen, lopen, aanvallen en schade.
-- Alles gebeurt met getallen (data), niet met Roblox-physics. De client laat het mooi zien.
-- Basisbewerkingen (schade, verdoven, ontploffen) staan in Units.luau, kaart-gimmicks in Twists.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local ServerTypes = require(script.Parent.ServerTypes)
local Twists = require(script.Parent.Twists)
local Units = require(script.Parent.Units)

type Entity = ServerTypes.Entity
type Battle = ServerTypes.Battle

local Combat = {}

-- Hoe lang een opgeroepen troep (uit een gebouw of bij sterven) stilstaat.
local SPAWNED_DEPLOY_TIME = 0.4

-- Torens zijn vierkant: een koningstoren is 4x4 tegels, een zijtoren 3x3.
-- `Radius` van een toren is de halve breedte van dat vierkant.
-- Afstand van punt (x, y) tot het vierkant van een toren (0 als het punt erin ligt).
local function towerBoxDistance(tower: Entity, x: number, y: number): number
	local h = tower.Radius
	local dx = math.max(math.abs(x - tower.X) - h, 0)
	local dy = math.max(math.abs(y - tower.Y) - h, 0)
	return math.sqrt(dx * dx + dy * dy)
end

-- Afstand tussen de randen van twee entities.
-- Valt een troep een toren aan, dan telt de rand van het torenvierkant
-- (anders kan een troep die schuin bij de hoek staat er nooit bij).
function Combat.edgeDistance(a: Entity, b: Entity): number
	if b.IsTower and not a.IsTower then
		return towerBoxDistance(b, a.X, a.Y) - a.Radius
	end
	local dx, dy = a.X - b.X, a.Y - b.Y
	return math.sqrt(dx * dx + dy * dy) - a.Radius - b.Radius
end

local function riverSide(y: number): number
	if y <= ArenaLayout.RiverMinY then
		return -1
	elseif y >= ArenaLayout.RiverMaxY then
		return 1
	end
	return 0
end

-- Hoeft deze troep niet via een brug? (vliegt, of springt over de rivier)
local function ignoresRiver(unit: Entity): boolean
	local troop = unit.Troop
	return unit.Flying or (troop ~= nil and troop.JumpsRiver == true)
end

-- Geeft het volgende punt waar een troep naartoe moet lopen, via een brug als dat nodig is.
local function nextWaypoint(unit: Entity, tx: number, ty: number): (number, number)
	if ignoresRiver(unit) then
		return tx, ty
	end
	local mySide, targetSide = riverSide(unit.Y), riverSide(ty)
	if mySide == targetSide then
		return tx, ty
	end

	-- Kies de brug met de kortste route.
	local bridgeX = ArenaLayout.BridgeXs[1]
	local bestCost = math.huge
	for _, bx in ArenaLayout.BridgeXs do
		local cost = math.abs(unit.X - bx) + math.abs(tx - bx)
		if cost < bestCost then
			bestCost = cost
			bridgeX = bx
		end
	end

	local goingUp = ty > unit.Y
	local exitY = if goingUp then ArenaLayout.RiverMaxY + 0.6 else ArenaLayout.RiverMinY - 0.6
	if mySide == 0 then
		-- Al op de brug: oversteken.
		return bridgeX, exitY
	end

	local entryY = if mySide < 0 then ArenaLayout.RiverMinY - 0.5 else ArenaLayout.RiverMaxY + 0.5
	local onBridgeLine = math.abs(unit.X - bridgeX) < ArenaLayout.BridgeHalfWidth - 0.2
	if onBridgeLine and math.abs(unit.Y - entryY) < 1.2 then
		return bridgeX, exitY
	end
	return bridgeX, entryY
end

-- Snijdt het lijnstuk van (px, py) naar (qx, qy) het vierkant rond (cx, cy) met halve breedte h?
local function segmentHitsBox(
	px: number,
	py: number,
	qx: number,
	qy: number,
	cx: number,
	cy: number,
	h: number
): boolean
	local tMin, tMax = 0, 1
	local d = { qx - px, qy - py }
	local p = { px, py }
	local c = { cx, cy }
	for axis = 1, 2 do
		local lo, hi = c[axis] - h, c[axis] + h
		if math.abs(d[axis]) < 1e-6 then
			if p[axis] <= lo or p[axis] >= hi then
				return false
			end
		else
			local t1 = (lo - p[axis]) / d[axis]
			local t2 = (hi - p[axis]) / d[axis]
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tMin = math.max(tMin, t1)
			tMax = math.min(tMax, t2)
			if tMin >= tMax then
				return false
			end
		end
	end
	return true
end

-- Hoeveel ruimte een troep houdt rond een toren als hij eromheen loopt.
local TOWER_CLEARANCE = 0.1
local CORNER_MARGIN = 0.2

-- Staat er een toren tussen de troep en zijn volgende punt? Dan lopen we via
-- de handigste hoek van die toren eromheen. Vliegende troepen vliegen erover.
local function avoidTowers(battle: Battle, unit: Entity, target: Entity, wx: number, wy: number): (number, number)
	if unit.Flying then
		return wx, wy
	end
	local blocker: Entity? = nil
	local blockerDistance = math.huge
	for _, e in battle.Entities do
		if e.IsTower and e.Alive and e ~= target then
			local h = e.Radius + unit.Radius + TOWER_CLEARANCE - 0.02
			if segmentHitsBox(unit.X, unit.Y, wx, wy, e.X, e.Y, h) then
				local d = towerBoxDistance(e, unit.X, unit.Y)
				if d < blockerDistance then
					blockerDistance = d
					blocker = e
				end
			end
		end
	end
	if not blocker then
		return wx, wy
	end

	local h = blocker.Radius + unit.Radius + TOWER_CLEARANCE
	local reach = h + CORNER_MARGIN
	-- Staat de troep al tegen de toren aan (bijvoorbeeld klem tussen toren en rand),
	-- dan glijdt hij langs de kant waar hij staat naar een van de twee hoeken daar.
	local ox, oy = unit.X - blocker.X, unit.Y - blocker.Y
	local touching = math.abs(ox) < h - 0.02 and math.abs(oy) < h - 0.02
	local faceIsX = math.abs(ox) >= math.abs(oy)
	local bestX, bestY = wx, wy
	local bestCost = math.huge
	local bestSeesGoal = false
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			local cx = math.clamp(blocker.X + sx * reach, unit.Radius, ArenaLayout.Width - unit.Radius)
			local cy = math.clamp(blocker.Y + sy * reach, unit.Radius, ArenaLayout.Length - unit.Radius)
			local toCorner = math.sqrt((cx - unit.X) ^ 2 + (cy - unit.Y) ^ 2)
			local usable
			if toCorner < 0.1 then
				-- Hier staan we al: geen doel meer.
				usable = false
			elseif touching then
				usable = if faceIsX then sx * ox > 0 else sy * oy > 0
			else
				-- Alleen hoeken waar we in een rechte lijn heen kunnen zonder door de toren te gaan.
				usable = not segmentHitsBox(unit.X, unit.Y, cx, cy, blocker.X, blocker.Y, h - 0.02)
			end
			if usable then
				-- Liefst een hoek van waaruit je het doel vrij ziet; anders de kortste.
				local seesGoal = not segmentHitsBox(cx, cy, wx, wy, blocker.X, blocker.Y, h - 0.02)
				local cost = toCorner + math.sqrt((wx - cx) ^ 2 + (wy - cy) ^ 2)
				if (seesGoal and not bestSeesGoal) or (seesGoal == bestSeesGoal and cost < bestCost - 1e-4) then
					bestCost = cost
					bestSeesGoal = seesGoal
					bestX, bestY = cx, cy
				end
			end
		end
	end
	return bestX, bestY
end

-- Duwt een lopende troep helemaal uit het vierkant van een toren.
local function pushOutOfTower(unit: Entity, tower: Entity)
	local h = tower.Radius
	local r = unit.Radius
	local qx = math.clamp(unit.X, tower.X - h, tower.X + h)
	local qy = math.clamp(unit.Y, tower.Y - h, tower.Y + h)
	local dx, dy = unit.X - qx, unit.Y - qy
	local d = math.sqrt(dx * dx + dy * dy)
	if d > 1e-4 then
		if d < r then
			unit.X = qx + dx / d * r
			unit.Y = qy + dy / d * r
		end
		return
	end
	-- Middelpunt zit in de toren: via de kortste kant eruit.
	local ox, oy = unit.X - tower.X, unit.Y - tower.Y
	local outX = h + r - math.abs(ox)
	local outY = h + r - math.abs(oy)
	if outX < outY then
		unit.X = tower.X + (if ox < 0 then -1 else 1) * (h + r)
	else
		unit.Y = tower.Y + (if oy < 0 then -1 else 1) * (h + r)
	end
end

-- Mag `unit` dit doel aanvallen?
local function canTarget(unit: Entity, e: Entity): boolean
	if not e.Alive or e.Side == unit.Side then
		return false
	end
	if e.Flying and not unit.HitsAir then
		return false
	end
	if unit.TargetsBuildingsOnly and not (e.IsTower or e.IsBuilding) then
		return false
	end
	local troop = unit.Troop
	local minRange = troop and troop.MinRange
	if minRange and Combat.edgeDistance(unit, e) < minRange then
		return false
	end
	return true
end

local function attack(battle: Battle, attacker: Entity, target: Entity)
	local troop = attacker.Troop
	local damage = attacker.Damage

	-- Oplopende schade (zoals een strijkijzer dat steeds heter wordt).
	-- `level` en `tag` gaan mee naar de client, alleen voor de effecten (zie CardVFX.luau).
	local level: number? = nil
	local tag: string? = nil
	local ramp = troop and troop.RampDamage
	if ramp and #ramp > 0 then
		local stepTime = (troop and troop.RampTime) or 2
		local stage = math.clamp(math.floor(attacker.RampTimer / stepTime) + 1, 1, #ramp)
		damage = ramp[stage] * attacker.Power
		level = stage
	end
	-- Opgeladen eerste klap.
	if attacker.Charging and troop and troop.ChargeDamage then
		damage = troop.ChargeDamage * attacker.Power
		tag = "charge"
	end
	attacker.Charging = false
	attacker.ChargeDistance = 0

	local before = damage
	damage = Twists.attackDamage(battle, attacker, target, damage)
	if damage >= before * 1.5 then
		tag = "big" -- bijvoorbeeld elke 4e worp of het eerste schot
	end
	local rage = attacker.TwistState.Rage
	if rage then
		level = rage
	end

	local hit: { Entity } = {}
	if attacker.SplashRadius > 0 then
		hit = Units.enemiesInRadius(battle, attacker.Side, target.X, target.Y, attacker.SplashRadius, attacker.HitsAir)
	else
		hit = { target }
	end

	for _, e in hit do
		Units.dealDamage(battle, e, damage)
		if troop and e.Alive and not e.IsTower then
			if troop.HitSlow then
				Units.slow(e, troop.HitSlow, troop.HitSlowTime or 1)
			end
			if troop.HitStun then
				Units.stun(e, troop.HitStun)
			end
			if troop.Knockback then
				Units.knockback(e, attacker.X, attacker.Y, troop.Knockback)
			end
		end
	end

	table.insert(battle.Effects, {
		kind = "hit",
		side = attacker.Side,
		card = attacker.CardId,
		x = attacker.X,
		y = attacker.Y,
		tx = target.X,
		ty = target.Y,
		ranged = attacker.Ranged or attacker.IsTower,
		splash = attacker.SplashRadius,
		level = level,
		tag = tag,
	})

	Twists.afterAttack(battle, attacker, target, hit)

	if troop and troop.Kamikaze then
		attacker.Hp = 0
		attacker.Alive = false
	end
end

local function findTarget(battle: Battle, unit: Entity): Entity?
	local best: Entity? = nil
	local bestDistance = math.huge
	local nearestTower: Entity? = nil
	local nearestTowerDistance = math.huge
	-- Gebouwen lopen niet, dus die kijken alleen binnen hun bereik.
	local sight = if unit.IsBuilding then unit.Range else unit.Sight

	for _, e in battle.Entities do
		if canTarget(unit, e) then
			local d = Combat.edgeDistance(unit, e)
			if e.IsTower and d < nearestTowerDistance then
				nearestTowerDistance = d
				nearestTower = e
			end
			if d <= sight and d < bestDistance then
				bestDistance = d
				best = e
			end
		end
	end

	-- Niemand in de buurt? Loop naar de dichtstbijzijnde vijandelijke toren.
	if unit.IsBuilding then
		return best
	end
	return best or nearestTower
end

local function updateSpawner(battle: Battle, unit: Entity, dt: number)
	local troop = unit.Troop
	local spawn = troop and troop.Spawn
	if not spawn or spawn.Interval <= 0 then
		return
	end
	unit.SpawnTimer += dt
	if unit.SpawnTimer >= spawn.Interval then
		unit.SpawnTimer -= spawn.Interval
		local forward = if unit.Side == 1 then 1 else -1
		Units.spawnTroop(
			battle,
			unit.Side,
			spawn.CardId,
			unit.X,
			unit.Y + forward * (unit.Radius + 0.5),
			SPAWNED_DEPLOY_TIME,
			spawn.Count
		)
		-- Alleen voor de ogen: deuren open, bladeren, inktplas (zie CardVFX.luau).
		table.insert(battle.Effects, {
			kind = "spawn",
			side = unit.Side,
			card = unit.CardId,
			x = unit.X,
			y = unit.Y,
			tx = unit.X,
			ty = unit.Y + forward * (unit.Radius + 0.5),
		})
	end
end

local function updateTroop(battle: Battle, unit: Entity, dt: number)
	if unit.DeployTimer > 0 then
		unit.DeployTimer -= dt
		return
	end
	local troop = unit.Troop

	-- Gebouwen gaan vanzelf langzaam kapot.
	local lifetime = troop and troop.Lifetime
	if lifetime and lifetime > 0 then
		unit.Hp -= unit.MaxHp / lifetime * dt
		if unit.Hp <= 0 then
			unit.Hp = 0
			unit.Alive = false
			return
		end
	end

	if unit.StunTimer > 0 then
		return
	end
	updateSpawner(battle, unit, dt)
	-- Gebouwen die alleen troepen oproepen (zoals Staplerone) vallen zelf niets aan.
	if unit.Damage <= 0 and not (troop and troop.RampDamage) then
		return
	end

	local slowFactor = Units.slowFactor(unit)
	if unit.Cooldown > 0 then
		unit.Cooldown -= dt * slowFactor
	end

	local target = unit.Target
	if target and not target.Alive then
		target = nil
		unit.Locked = false
	end
	if unit.Locked and target and Combat.edgeDistance(unit, target) > unit.Range + 0.4 then
		unit.Locked = false
	end
	if not unit.Locked then
		target = findTarget(battle, unit)
	end
	unit.Target = target
	if not target then
		return
	end

	if Combat.edgeDistance(unit, target) <= unit.Range then
		if not unit.Locked then
			unit.Locked = true
			-- Eerste klap komt na een korte aanloop.
			unit.Cooldown = math.max(unit.Cooldown, unit.HitSpeed * 0.4)
		end
		if unit.RampTarget == target then
			unit.RampTimer += dt
		else
			unit.RampTarget = target
			unit.RampTimer = 0
		end
		if unit.Cooldown <= 0 then
			attack(battle, unit, target)
			unit.Cooldown = unit.HitSpeed * Twists.hitSpeedFactor(battle, unit)
		end
		return
	end

	unit.RampTarget = nil
	unit.RampTimer = 0
	if unit.IsBuilding or unit.Speed <= 0 then
		return
	end

	local speed = unit.Speed
	if unit.Charging and troop and troop.ChargeSpeed then
		speed = troop.ChargeSpeed
	end
	speed *= slowFactor * Twists.speedFactor(battle, unit)

	local wx, wy = nextWaypoint(unit, target.X, target.Y)
	wx, wy = avoidTowers(battle, unit, target, wx, wy)
	local dx, dy = wx - unit.X, wy - unit.Y
	local distance = math.sqrt(dx * dx + dy * dy)
	if distance > 0.001 then
		local step = math.min(distance, speed * dt)
		unit.X += dx / distance * step
		unit.Y += dy / distance * step
		local chargeAfter = troop and troop.ChargeAfter
		if chargeAfter then
			unit.ChargeDistance += step
			if unit.ChargeDistance >= chargeAfter then
				unit.Charging = true
			end
		end
	end
end

local function updateTower(battle: Battle, tower: Entity, dt: number)
	if not tower.Active or tower.StunTimer > 0 then
		return
	end
	if tower.Cooldown > 0 then
		tower.Cooldown -= dt
	end

	local target = tower.Target
	if target and (not target.Alive or Combat.edgeDistance(tower, target) > tower.Range) then
		target = nil
	end
	if not target then
		local bestDistance = math.huge
		for _, e in battle.Entities do
			-- Torens schieten op troepen (ook vliegende), niet op gebouwen.
			if e.Alive and not e.IsTower and not e.IsBuilding and e.Side ~= tower.Side and e.DeployTimer <= 0 then
				local d = Combat.edgeDistance(tower, e)
				if d <= tower.Range and d < bestDistance then
					bestDistance = d
					target = e
				end
			end
		end
	end
	tower.Target = target

	if target and tower.Cooldown <= 0 then
		attack(battle, tower, target)
		tower.Cooldown = tower.HitSpeed
	end
end

local function updateZones(battle: Battle, dt: number)
	for i = #battle.Zones, 1, -1 do
		local zone = battle.Zones[i]
		zone.Timer -= dt
		if zone.Timer <= 0 then
			table.remove(battle.Zones, i)
		else
			for _, e in Units.enemiesInRadius(battle, zone.Side, zone.X, zone.Y, zone.Radius, zone.HitsAir) do
				if not e.IsTower then
					if zone.DamagePerSecond > 0 then
						Units.dealDamage(battle, e, zone.DamagePerSecond * dt)
					end
					if zone.Slow > 0 then
						Units.slow(e, zone.Slow, 0.25)
					end
				end
			end
		end
	end
end

-- Staat dit ding vast op zijn plek? (torens en gebouwen)
local function isStatic(e: Entity): boolean
	return e.IsTower or e.IsBuilding
end

-- Duwt troepen uit elkaar en uit torens, en houdt ze op het veld en op de bruggen.
-- Vliegende troepen botsen alleen met andere vliegende troepen.
local function separate(battle: Battle)
	local entities = battle.Entities
	for i = 1, #entities do
		local a = entities[i]
		if a.Alive then
			for j = i + 1, #entities do
				local b = entities[j]
				-- Torens tegen lopende troepen gaat apart (vierkant, zie hieronder).
				if
					b.Alive
					and a.Flying == b.Flying
					and not (isStatic(a) and isStatic(b))
					and not a.IsTower
					and not b.IsTower
				then
					local dx, dy = b.X - a.X, b.Y - a.Y
					local d = math.sqrt(dx * dx + dy * dy)
					local overlap = a.Radius + b.Radius - d
					if overlap > 0 then
						if d < 0.001 then
							dx, dy, d = (math.random() - 0.5) * 0.01, 0.01, 0.01
						end
						local nx, ny = dx / d, dy / d
						-- Torens en gebouwen bewegen nooit; zwaardere troepen worden minder hard geduwd.
						local wa = if isStatic(a) then 0 else a.Radius * a.Radius
						local wb = if isStatic(b) then 0 else b.Radius * b.Radius
						local total = wa + wb
						if total > 0 then
							local pushA = overlap * (wb / total)
							local pushB = overlap * (wa / total)
							if isStatic(a) then
								pushB = overlap
							elseif isStatic(b) then
								pushA = overlap
							end
							a.X -= nx * pushA * 0.5
							a.Y -= ny * pushA * 0.5
							b.X += nx * pushB * 0.5
							b.Y += ny * pushB * 0.5
						end
					end
				end
			end
		end
	end

	for _, e in entities do
		if e.Alive and not isStatic(e) then
			-- Binnen het veld blijven.
			e.X = math.clamp(e.X, e.Radius, ArenaLayout.Width - e.Radius)
			e.Y = math.clamp(e.Y, e.Radius, ArenaLayout.Length - e.Radius)
			-- Niet in de rivier, behalve op een brug (of als je vliegt of springt).
			if ArenaLayout.isInRiver(e.Y) and not ignoresRiver(e) then
				local bx = ArenaLayout.nearestBridgeX(e.X)
				local half = ArenaLayout.BridgeHalfWidth
				if math.abs(e.X - bx) <= half then
					local limit = math.max(0, half - e.Radius * 0.5)
					e.X = math.clamp(e.X, bx - limit, bx + limit)
				else
					local mid = (ArenaLayout.RiverMinY + ArenaLayout.RiverMaxY) / 2
					e.Y = if e.Y < mid then ArenaLayout.RiverMinY else ArenaLayout.RiverMaxY
				end
			end
		end
	end

	-- Lopende troepen kunnen nooit door een toren heen (vliegers wel eroverheen).
	for _, tower in entities do
		if tower.Alive and tower.IsTower then
			for _, e in entities do
				if e.Alive and not e.Flying and not isStatic(e) then
					pushOutOfTower(e, tower)
				end
			end
		end
	end
end

-- Wordt één keer aangeroepen als een troep of gebouw sterft: sterf-schade, troepen die eruit komen, twists.
function Combat.onDeath(battle: Battle, e: Entity)
	if e.DeathHandled or e.IsTower then
		return
	end
	e.DeathHandled = true
	local troop = e.Troop
	if troop then
		local deathDamage = troop.DeathDamage
		if deathDamage and deathDamage > 0 then
			Units.explode(battle, e.Side, e.X, e.Y, troop.DeathRadius or 1.5, deathDamage * e.Power, 1, e.CardId)
		end
		local spawn = troop.Spawn
		local onDeath = spawn and spawn.OnDeath
		if spawn and onDeath and onDeath > 0 then
			Units.spawnTroop(battle, e.Side, spawn.CardId, e.X, e.Y, SPAWNED_DEPLOY_TIME, onDeath)
		end
	end
	Twists.onDeath(battle, e)
end

function Combat.update(battle: Battle, dt: number)
	-- Effecten (verdoofd, vertraagd) tellen af.
	for _, e in battle.Entities do
		if e.StunTimer > 0 then
			e.StunTimer = math.max(0, e.StunTimer - dt)
		end
		if e.SlowTimer > 0 then
			e.SlowTimer = math.max(0, e.SlowTimer - dt)
		end
	end
	-- Gebruik een kopie: troepen die nu verschijnen doen pas de volgende stap mee.
	for _, e in table.clone(battle.Entities) do
		if e.Alive then
			if e.IsTower then
				updateTower(battle, e, dt)
			else
				updateTroop(battle, e, dt)
			end
		end
	end
	updateZones(battle, dt)
	separate(battle)
end

return Combat
