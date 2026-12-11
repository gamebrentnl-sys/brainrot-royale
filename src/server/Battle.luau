--!strict
-- Eén gevecht: Aura, kaarten in je hand, de timer, kronen en wie er wint.
-- De server is de baas: de client mag alleen vragen "speel deze kaart hier",
-- en deze module controleert of dat mag.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local Combat = require(script.Parent.Combat)
local ServerTypes = require(script.Parent.ServerTypes)

type Battle = ServerTypes.Battle
type Entity = ServerTypes.Entity
type SideState = ServerTypes.SideState

local Config = GameConfig.Battle

local Battle = {}

local function shuffled(list: { string }): { string }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = math.random(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

local function newSide(side: number, player: Player?): SideState
	local deck = shuffled(GameConfig.StarterDeck)
	local hand = {}
	for i = 1, Config.HandSize do
		hand[i] = deck[i]
	end
	local queue = {}
	for i = Config.HandSize + 1, #deck do
		table.insert(queue, deck[i])
	end
	return {
		Side = side,
		IsBot = player == nil,
		Player = player,
		Aura = Config.StartAura,
		Hand = hand,
		Queue = queue,
		Crowns = 0,
	}
end

local function newEntity(battle: Battle): Entity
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
	}
end

function Battle.new(player: Player, origin: Vector3, arenaName: string): Battle
	local battle: Battle = {
		Origin = origin,
		ArenaName = arenaName,
		Arena = nil,
		Phase = "countdown",
		TimeLeft = Config.CountdownTime,
		Entities = {},
		NextId = 0,
		Sides = { newSide(1, player), newSide(2, nil) },
		Effects = {},
		PendingSpells = {},
		Destroyed = {},
		Result = nil,
		EndAnnounced = false,
		Bot = { ThinkTimer = 1, ReactTimer = -1000, NextPushAura = 8 },
	}

	for _, spot in ArenaLayout.Towers do
		local stats = if spot.IsKing then GameConfig.Towers.King else GameConfig.Towers.Side
		local tower = newEntity(battle)
		tower.TowerId = spot.Id
		tower.IsTower = true
		tower.IsKing = spot.IsKing
		tower.Side = spot.Side
		tower.X = spot.X
		tower.Y = spot.Y
		tower.Radius = stats.Radius
		tower.Hp = stats.Hp
		tower.MaxHp = stats.Hp
		tower.Damage = stats.Damage
		tower.HitSpeed = stats.HitSpeed
		tower.Range = stats.Range
		tower.Ranged = true
		tower.Active = not spot.IsKing
		table.insert(battle.Entities, tower)
	end

	battle.Arena = ArenaBuilder.build(origin, arenaName)
	return battle
end

function Battle.isRunning(battle: Battle): boolean
	return battle.Phase == "battle" or battle.Phase == "overtime"
end

function Battle.auraRate(battle: Battle): number
	local double = battle.Phase == "overtime" or (battle.Phase == "battle" and battle.TimeLeft <= Config.DoubleAuraTime)
	return Config.AuraPerSecond * (if double then 2 else 1)
end

local function spawnTroop(battle: Battle, side: number, cardId: string, troop: Cards.TroopStats, x: number, y: number)
	for i = 1, troop.Count do
		local unit = newEntity(battle)
		unit.CardId = cardId
		unit.Side = side
		-- Meerdere exemplaren in een klein rondje.
		if troop.Count > 1 then
			local angle = (i / troop.Count) * math.pi * 2
			unit.X = x + math.cos(angle) * 0.6
			unit.Y = y + math.sin(angle) * 0.6
		else
			unit.X = x
			unit.Y = y
		end
		unit.Radius = troop.Radius
		unit.Hp = troop.Hp
		unit.MaxHp = troop.Hp
		unit.Damage = troop.Damage
		unit.HitSpeed = troop.HitSpeed
		unit.Range = troop.Range
		unit.Sight = troop.Sight
		unit.Speed = troop.Speed
		unit.TargetsBuildingsOnly = troop.TargetsBuildingsOnly
		unit.SplashRadius = troop.SplashRadius
		unit.Ranged = troop.Ranged
		unit.DeployTimer = Config.DeployTime
		table.insert(battle.Entities, unit)
	end
end

-- Probeert een kaart te spelen. Geeft true terug als het gelukt is, anders false plus de reden.
function Battle.playCard(battle: Battle, side: number, handIndex: number, x: number, y: number): (boolean, string?)
	if not Battle.isRunning(battle) then
		return false, "Het gevecht is nog niet bezig"
	end
	local state = battle.Sides[side]
	local cardId = state.Hand[handIndex]
	if not cardId then
		return false, "Die kaart heb je niet"
	end
	local card = Cards.get(cardId)
	if not card then
		return false, "Onbekende kaart"
	end
	if state.Aura < card.Cost then
		return false, "Te weinig Aura"
	end

	local troop = card.Troop
	local spell = card.Spell
	if troop then
		if not ArenaLayout.canDeploy(side, x, y, battle.Destroyed) then
			return false, "Hier kun je niet neerzetten"
		end
	elseif not ArenaLayout.isInBounds(x, y) then
		return false, "Buiten de arena"
	end

	state.Aura -= card.Cost
	-- Gespeelde kaart gaat achteraan de stapel, de volgende komt in je hand.
	local nextCard = table.remove(state.Queue, 1)
	if nextCard then
		state.Hand[handIndex] = nextCard
	end
	table.insert(state.Queue, cardId)

	if troop then
		spawnTroop(battle, side, cardId, troop, x, y)
	elseif spell then
		table.insert(battle.PendingSpells, {
			Side = side,
			X = x,
			Y = y,
			Radius = spell.Radius,
			Damage = spell.Damage,
			TowerDamageMultiplier = spell.TowerDamageMultiplier,
			Timer = spell.Delay,
		})
		table.insert(battle.Effects, {
			kind = "spell",
			side = side,
			x = x,
			y = y,
			radius = spell.Radius,
			delay = spell.Delay,
		})
	end
	return true, nil
end

local function updateSpells(battle: Battle, dt: number)
	for i = #battle.PendingSpells, 1, -1 do
		local spell = battle.PendingSpells[i]
		spell.Timer -= dt
		if spell.Timer <= 0 then
			table.remove(battle.PendingSpells, i)
			for _, e in battle.Entities do
				if e.Alive and e.Side ~= spell.Side then
					local dx, dy = e.X - spell.X, e.Y - spell.Y
					if math.sqrt(dx * dx + dy * dy) - e.Radius <= spell.Radius then
						local damage = spell.Damage
						if e.IsTower then
							damage *= spell.TowerDamageMultiplier
						end
						Combat.dealDamage(battle, e, damage)
					end
				end
			end
			table.insert(battle.Effects, {
				kind = "boom",
				side = spell.Side,
				x = spell.X,
				y = spell.Y,
				radius = spell.Radius,
			})
		end
	end
end

local function finish(battle: Battle, winner: number)
	battle.Phase = "ended"
	battle.Result = winner
	battle.TimeLeft = 0
end

-- Ruimt dode troepen op en verwerkt vernietigde torens.
local function handleDeaths(battle: Battle)
	for i = #battle.Entities, 1, -1 do
		local e = battle.Entities[i]
		if not e.Alive then
			if e.IsTower then
				if not battle.Destroyed[e.TowerId] then
					battle.Destroyed[e.TowerId] = true
					local enemy = battle.Sides[3 - e.Side]
					if e.IsKing then
						enemy.Crowns = 3
					else
						enemy.Crowns = math.min(3, enemy.Crowns + 1)
						-- De koning wordt wakker als een zijtoren valt.
						for _, other in battle.Entities do
							if other.IsKing and other.Side == e.Side then
								other.Active = true
							end
						end
					end
					local arena = battle.Arena
					if arena then
						ArenaBuilder.destroyTower(arena, e.TowerId)
					end
				end
			else
				table.remove(battle.Entities, i)
			end
		end
	end
	-- Niemand mag een dode toren nog als doelwit hebben.
	for _, e in battle.Entities do
		local target = e.Target
		if target and not target.Alive then
			e.Target = nil
			e.Locked = false
		end
	end
end

local function checkWinner(battle: Battle)
	local blue, red = battle.Sides[1].Crowns, battle.Sides[2].Crowns
	-- Koningstoren gevallen = direct gewonnen.
	if blue >= 3 or red >= 3 then
		finish(battle, if blue >= 3 then 1 else 2)
		return
	end
	-- In overtime wint de eerste die een toren meer heeft.
	if battle.Phase == "overtime" and blue ~= red then
		finish(battle, if blue > red then 1 else 2)
	end
end

local function lowestTowerHp(battle: Battle, side: number): number
	local lowest = math.huge
	for _, e in battle.Entities do
		if e.IsTower and e.Side == side and e.Alive then
			lowest = math.min(lowest, e.Hp)
		end
	end
	return lowest
end

local function onTimeUp(battle: Battle)
	local blue, red = battle.Sides[1].Crowns, battle.Sides[2].Crowns
	if battle.Phase == "battle" then
		if blue ~= red then
			finish(battle, if blue > red then 1 else 2)
		else
			battle.Phase = "overtime"
			battle.TimeLeft = Config.OvertimeTime
		end
	elseif battle.Phase == "overtime" then
		-- Nog steeds gelijk: wie de zwakste toren heeft, verliest.
		local blueLow, redLow = lowestTowerHp(battle, 1), lowestTowerHp(battle, 2)
		if blueLow == redLow then
			finish(battle, 0)
		else
			finish(battle, if blueLow > redLow then 1 else 2)
		end
	end
end

-- Eén stap van het gevecht. Wordt TickRate keer per seconde aangeroepen.
function Battle.step(battle: Battle, dt: number)
	if battle.Phase == "ended" then
		return
	end
	battle.TimeLeft -= dt

	if battle.Phase == "countdown" then
		if battle.TimeLeft <= 0 then
			battle.Phase = "battle"
			battle.TimeLeft = Config.MatchTime
		end
		return
	end

	local rate = Battle.auraRate(battle)
	for _, side in battle.Sides do
		side.Aura = math.min(Config.MaxAura, side.Aura + rate * dt)
	end

	updateSpells(battle, dt)
	Combat.update(battle, dt)
	handleDeaths(battle)
	checkWinner(battle)

	if battle.Phase ~= "ended" and battle.TimeLeft <= 0 then
		onTimeUp(battle)
	end
end

local function round(n: number): number
	return math.floor(n * 100 + 0.5) / 100
end

-- Wat de speler aan `side` te zien krijgt.
function Battle.snapshot(battle: Battle, side: number): BattleTypes.Snapshot
	local state = battle.Sides[side]
	local units: { BattleTypes.UnitSnapshot } = {}
	local towers: { BattleTypes.TowerSnapshot } = {}
	for _, e in battle.Entities do
		if e.IsTower then
			table.insert(towers, {
				id = e.TowerId,
				hp = math.ceil(e.Hp),
				maxHp = e.MaxHp,
				alive = e.Alive,
				active = e.Active,
			})
		elseif e.Alive then
			table.insert(units, {
				id = e.Id,
				card = e.CardId,
				side = e.Side,
				x = round(e.X),
				y = round(e.Y),
				hp = math.ceil(e.Hp),
				maxHp = e.MaxHp,
			})
		end
	end

	return {
		phase = battle.Phase,
		timeLeft = math.max(0, battle.TimeLeft),
		doubleAura = Battle.auraRate(battle) > Config.AuraPerSecond,
		aura = state.Aura,
		auraRate = if Battle.isRunning(battle) then Battle.auraRate(battle) else 0,
		hand = table.clone(state.Hand),
		nextCard = state.Queue[1] or "",
		crowns = { battle.Sides[1].Crowns, battle.Sides[2].Crowns },
		units = units,
		towers = towers,
		effects = battle.Effects,
	}
end

function Battle.clearEffects(battle: Battle)
	battle.Effects = {}
end

function Battle.destroy(battle: Battle)
	local arena = battle.Arena
	if arena then
		arena:Destroy()
		battle.Arena = nil
	end
end

return Battle
