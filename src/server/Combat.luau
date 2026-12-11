--!strict
-- Het rekenwerk van het gevecht: doelwit kiezen, lopen, aanvallen en schade.
-- Alles gebeurt met getallen (data), niet met Roblox-physics. De client laat het mooi zien.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local ServerTypes = require(script.Parent.ServerTypes)

type Entity = ServerTypes.Entity
type Battle = ServerTypes.Battle

local Combat = {}

-- Afstand tussen de randen van twee entities.
function Combat.edgeDistance(a: Entity, b: Entity): number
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

-- Geeft het volgende punt waar een troep naartoe moet lopen, via een brug als dat nodig is.
local function nextWaypoint(unit: Entity, tx: number, ty: number): (number, number)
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

function Combat.dealDamage(battle: Battle, target: Entity, amount: number)
	if not target.Alive then
		return
	end
	target.Hp -= amount
	if target.IsKing and not target.Active then
		target.Active = true
	end
	if target.Hp <= 0 then
		target.Hp = 0
		target.Alive = false
	end
end

local function attack(battle: Battle, attacker: Entity, target: Entity)
	if attacker.SplashRadius > 0 then
		for _, e in battle.Entities do
			if e.Alive and e.Side ~= attacker.Side then
				local dx, dy = e.X - target.X, e.Y - target.Y
				if math.sqrt(dx * dx + dy * dy) - e.Radius <= attacker.SplashRadius then
					Combat.dealDamage(battle, e, attacker.Damage)
				end
			end
		end
	else
		Combat.dealDamage(battle, target, attacker.Damage)
	end

	table.insert(battle.Effects, {
		kind = "hit",
		side = attacker.Side,
		x = attacker.X,
		y = attacker.Y,
		tx = target.X,
		ty = target.Y,
		ranged = attacker.Ranged or attacker.IsTower,
		splash = attacker.SplashRadius,
	})
end

local function findTarget(battle: Battle, unit: Entity): Entity?
	local best: Entity? = nil
	local bestDistance = math.huge
	local nearestTower: Entity? = nil
	local nearestTowerDistance = math.huge

	for _, e in battle.Entities do
		if e.Alive and e.Side ~= unit.Side then
			local d = Combat.edgeDistance(unit, e)
			if e.IsTower and d < nearestTowerDistance then
				nearestTowerDistance = d
				nearestTower = e
			end
			if not unit.TargetsBuildingsOnly or e.IsTower then
				if d <= unit.Sight and d < bestDistance then
					bestDistance = d
					best = e
				end
			end
		end
	end

	-- Niemand in de buurt? Loop naar de dichtstbijzijnde vijandelijke toren.
	return best or nearestTower
end

local function updateTroop(battle: Battle, unit: Entity, dt: number)
	if unit.DeployTimer > 0 then
		unit.DeployTimer -= dt
		return
	end
	if unit.Cooldown > 0 then
		unit.Cooldown -= dt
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
		if unit.Cooldown <= 0 then
			attack(battle, unit, target)
			unit.Cooldown = unit.HitSpeed
		end
		return
	end

	local wx, wy = nextWaypoint(unit, target.X, target.Y)
	local dx, dy = wx - unit.X, wy - unit.Y
	local distance = math.sqrt(dx * dx + dy * dy)
	if distance > 0.001 then
		local step = math.min(distance, unit.Speed * dt)
		unit.X += dx / distance * step
		unit.Y += dy / distance * step
	end
end

local function updateTower(battle: Battle, tower: Entity, dt: number)
	if not tower.Active then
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
			if e.Alive and not e.IsTower and e.Side ~= tower.Side and e.DeployTimer <= 0 then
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

-- Duwt troepen uit elkaar en uit torens, en houdt ze op het veld en op de bruggen.
local function separate(battle: Battle)
	local entities = battle.Entities
	for i = 1, #entities do
		local a = entities[i]
		if a.Alive then
			for j = i + 1, #entities do
				local b = entities[j]
				if b.Alive and not (a.IsTower and b.IsTower) then
					local dx, dy = b.X - a.X, b.Y - a.Y
					local d = math.sqrt(dx * dx + dy * dy)
					local overlap = a.Radius + b.Radius - d
					if overlap > 0 then
						if d < 0.001 then
							dx, dy, d = (math.random() - 0.5) * 0.01, 0.01, 0.01
						end
						local nx, ny = dx / d, dy / d
						-- Torens bewegen nooit; zwaardere troepen worden minder hard geduwd.
						local wa = if a.IsTower then 0 else a.Radius * a.Radius
						local wb = if b.IsTower then 0 else b.Radius * b.Radius
						local total = wa + wb
						if total > 0 then
							local pushA = overlap * (wb / total)
							local pushB = overlap * (wa / total)
							if a.IsTower then
								pushB = overlap
							elseif b.IsTower then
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
		if e.Alive and not e.IsTower then
			-- Binnen het veld blijven.
			e.X = math.clamp(e.X, e.Radius, ArenaLayout.Width - e.Radius)
			e.Y = math.clamp(e.Y, e.Radius, ArenaLayout.Length - e.Radius)
			-- Niet in de rivier, behalve op een brug.
			if ArenaLayout.isInRiver(e.Y) then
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
end

function Combat.update(battle: Battle, dt: number)
	for _, e in battle.Entities do
		if e.Alive then
			if e.IsTower then
				updateTower(battle, e, dt)
			else
				updateTroop(battle, e, dt)
			end
		end
	end
	separate(battle)
end

return Combat
