--!strict
-- Eén gevecht: Aura, kaarten in je hand, de timer, kronen en wie er wint.
-- De server is de baas: de client mag alleen vragen "speel deze kaart hier",
-- en deze module controleert of dat mag.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Progression = require(ReplicatedStorage.Shared.Progression)
local BotBrain = require(script.Parent.BotBrain)
local Combat = require(script.Parent.Combat)
local ServerTypes = require(script.Parent.ServerTypes)
local Units = require(script.Parent.Units)

type Battle = ServerTypes.Battle
type Entity = ServerTypes.Entity
type SideState = ServerTypes.SideState
type SideSetup = ServerTypes.SideSetup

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

local function newSide(side: number, player: Player?, setup: SideSetup): SideState
	local deck = shuffled(setup.Deck)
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
		Levels = setup.Levels,
		BaseLevel = setup.BaseLevel,
		Deck = table.clone(setup.Deck),
		Plays = {},
		Kills = 0,
		Towers = 0,
	}
end

-- Side 1 (blauw, onder) is altijd een speler. Side 2 (rood, boven) is een tweede speler (online)
-- of de bot (`player2` = nil, met `botDifficulty` "Easy", "Normal" of "Hard"). Zonder setups spelen beide kanten met de decks uit GameConfig op level 1.
function Battle.new(
	origin: Vector3,
	arenaName: string,
	player1: Player,
	setup1: SideSetup?,
	player2: Player?,
	setup2: SideSetup?,
	botDifficulty: string?
): Battle
	local mine: SideSetup = setup1 or { Deck = GameConfig.PlayerDeck, Levels = {}, BaseLevel = 1, TowerLevel = 1 }
	local theirs: SideSetup = setup2 or { Deck = GameConfig.BotDeck, Levels = {}, BaseLevel = 1, TowerLevel = 1 }
	local towerLevels = { mine.TowerLevel, theirs.TowerLevel }
	local battle: Battle = {
		Origin = origin,
		ArenaName = arenaName,
		Arena = nil,
		Phase = "countdown",
		TimeLeft = Config.CountdownTime,
		Entities = {},
		NextId = 0,
		Clock = 0,
		Sides = { newSide(1, player1, mine), newSide(2, player2, theirs) },
		Effects = {},
		PendingSpells = {},
		Zones = {},
		Destroyed = {},
		Result = nil,
		EndAnnounced = false,
		Bot = BotBrain.new(botDifficulty or "Normal"),
	}

	for _, spot in ArenaLayout.Towers do
		local stats = if spot.IsKing then GameConfig.Towers.King else GameConfig.Towers.Side
		local tower = Units.newEntity(battle)
		tower.TowerId = spot.Id
		tower.IsTower = true
		tower.IsKing = spot.IsKing
		tower.Side = spot.Side
		tower.X = spot.X
		tower.Y = spot.Y
		tower.Radius = stats.Radius
		-- Torens worden sterker met het koningslevel van hun kant.
		local power = Progression.power(towerLevels[spot.Side] or 1)
		tower.Power = power
		tower.Hp = math.floor(stats.Hp * power)
		tower.MaxHp = tower.Hp
		tower.Damage = stats.Damage * power
		tower.HitSpeed = stats.HitSpeed
		tower.Range = stats.Range
		tower.Ranged = true
		tower.HitsAir = true
		tower.Active = not spot.IsKing
		table.insert(battle.Entities, tower)
	end

	-- De arena zelf (gras, torens, decoratie) bouwt de client: de server rekent alleen met getallen.
	return battle
end

function Battle.isRunning(battle: Battle): boolean
	return battle.Phase == "battle" or battle.Phase == "overtime"
end

function Battle.auraRate(battle: Battle): number
	local double = battle.Phase == "overtime" or (battle.Phase == "battle" and battle.TimeLeft <= Config.DoubleAuraTime)
	return Config.AuraPerSecond * (if double then 2 else 1)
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
	-- Speluitleg: alleen de kaarten die al "open" zijn, en niet terwijl er iets uitgelegd wordt.
	local tutorial = battle.Tutorial
	if tutorial and side == 1 then
		if handIndex > tutorial.Cards then
			return false, "Die kaart komt zo"
		end
		if tutorial.Frozen and not tutorial.WaitPlay then
			return false, "Even luisteren"
		end
	end

	local troop = card.Troop
	local spell = card.Spell
	if troop then
		-- Troepen en gebouwen komen altijd midden op een tegel.
		x, y = ArenaLayout.snapToTile(x, y)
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
	state.Plays[cardId] = (state.Plays[cardId] or 0) + 1
	if tutorial and side == 1 then
		tutorial.Played += 1
	end

	if troop then
		Units.spawnTroop(battle, side, cardId, x, y, Config.DeployTime)
	elseif spell then
		table.insert(battle.PendingSpells, {
			Side = side,
			CardId = cardId,
			X = x,
			Y = y,
			Spell = spell,
			Timer = spell.Delay,
		})
		table.insert(battle.Effects, {
			kind = "spell",
			side = side,
			card = cardId,
			x = x,
			y = y,
			radius = spell.Radius,
			delay = spell.Delay,
		})
	end
	return true, nil
end

-- Spreuken die onderweg zijn: als de timer op is, slaan ze in.
local function landSpell(battle: Battle, pending: ServerTypes.PendingSpell)
	local spell = pending.Spell
	for _, e in Units.enemiesInRadius(battle, pending.Side, pending.X, pending.Y, spell.Radius, true) do
		local damage = spell.Damage * Units.powerFor(battle, pending.Side, pending.CardId)
		if e.IsTower then
			damage *= spell.TowerDamageMultiplier
		end
		Units.dealDamage(battle, e, damage)
		if e.Alive then
			local freeze = spell.FreezeTime
			if freeze then
				-- Bevriezen werkt ook op torens.
				Units.stun(e, freeze)
			elseif spell.StunTime and not e.IsTower then
				Units.stun(e, spell.StunTime)
			end
			if spell.Knockback then
				Units.knockback(e, pending.X, pending.Y, spell.Knockback)
			end
		end
	end
	local spawnCard = spell.SpawnCardId
	if spawnCard then
		Units.spawnTroop(battle, pending.Side, spawnCard, pending.X, pending.Y, 0.3, spell.SpawnCount)
	end
	table.insert(battle.Effects, {
		kind = "boom",
		side = pending.Side,
		card = pending.CardId,
		x = pending.X,
		y = pending.Y,
		radius = spell.Radius,
	})
end

local function updateSpells(battle: Battle, dt: number)
	for i = #battle.PendingSpells, 1, -1 do
		local pending = battle.PendingSpells[i]
		pending.Timer -= dt
		if pending.Timer <= 0 then
			table.remove(battle.PendingSpells, i)
			landSpell(battle, pending)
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
					enemy.Towers += 1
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
				end
			else
				-- Telt mee voor challenges ("versla vijandelijke troepen").
				local killer = battle.Sides[3 - e.Side]
				if killer then
					killer.Kills += 1
				end
				-- Eerst sterf-schade en troepen die eruit komen, dan opruimen.
				Combat.onDeath(battle, e)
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
	-- Speluitleg: tijdens een uitleg staat alles stil (geen tijd, geen Aura, niemand beweegt).
	local tutorial = battle.Tutorial
	if tutorial and tutorial.Frozen and battle.Phase ~= "countdown" then
		return
	end
	battle.TimeLeft -= dt
	battle.Clock += dt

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

----------------------------------------------------------------------------------------------------
-- Spiegelen: iedere speler ziet zijn eigen kant onderaan.
-- De server rekent altijd met blauw (side 1) onder en rood (side 2) boven. De speler van rood krijgt
-- alles 180 graden gedraaid en met de kanten omgewisseld, zodat zijn client denkt dat hij blauw is.
-- Zo hoeft de client niets te weten van spiegelen.
----------------------------------------------------------------------------------------------------

local MIRROR_TOWER: { [string]: string } = {
	B_King = "R_King",
	R_King = "B_King",
	B_Left = "R_Right",
	R_Right = "B_Left",
	B_Right = "R_Left",
	R_Left = "B_Right",
}

-- Draait een tegel-positie 180 graden om het midden van de arena (werkt beide kanten op).
function Battle.mirrorPoint(x: number, y: number): (number, number)
	return ArenaLayout.Width - x, ArenaLayout.Length - y
end

-- "Kant `s` gezien door de ogen van `viewer`": de kijker is altijd 1.
local function viewSide(viewer: number, s: number): number
	if viewer == 1 or s == 0 then
		return s
	end
	return 3 - s
end
Battle.viewSide = viewSide

-- Wat de speler aan `side` te zien krijgt.
function Battle.snapshot(battle: Battle, side: number): BattleTypes.Snapshot
	local snap = Battle.rawSnapshot(battle, side)
	if side == 1 then
		return snap
	end
	for _, tower in snap.towers do
		tower.id = MIRROR_TOWER[tower.id] or tower.id
	end
	for _, unit in snap.units do
		unit.side = viewSide(side, unit.side)
		unit.x, unit.y = Battle.mirrorPoint(unit.x, unit.y)
	end
	local effects: { BattleTypes.Effect } = {}
	for _, effect in snap.effects do
		local copy = table.clone(effect)
		copy.side = viewSide(side, copy.side)
		copy.x, copy.y = Battle.mirrorPoint(copy.x, copy.y)
		local tx, ty = copy.tx, copy.ty
		if tx and ty then
			copy.tx, copy.ty = Battle.mirrorPoint(tx, ty)
		end
		table.insert(effects, copy)
	end
	snap.effects = effects
	snap.crowns = { snap.crowns[2], snap.crowns[1] }
	return snap
end

-- Momentopname zoals de server hem ziet (blauw onder). Hand en Aura zijn van `side`.
function Battle.rawSnapshot(battle: Battle, side: number): BattleTypes.Snapshot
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
				stun = if e.StunTimer > 0 then true else nil,
				slow = if e.SlowTimer > 0 then true else nil,
				charge = if e.Charging then true else nil,
				boost = if (e.TwistState.BoostUntil or 0) > battle.Clock then true else nil,
				rage = e.TwistState.Rage,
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
		tutorial = if battle.Tutorial
			then {
				step = battle.Tutorial.Step,
				index = battle.Tutorial.Index,
				cards = battle.Tutorial.Cards,
				showNext = battle.Tutorial.ShowNext,
				frozen = battle.Tutorial.Frozen,
			}
			else nil,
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
