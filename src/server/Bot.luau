--!strict
-- De computer-tegenstander, met 3 moeilijkheden (instellingen in BotBrain.luau):
--  * Makkelijk: speelt willekeurige kaarten op zijn eigen helft, wacht soms lang en laat aanvallen door.
--  * Normaal:   bouwt een aanval met een tank + schutter erachter, verdedigt met een passende counter
--               en spaart Aura zodat hij kan reageren.
--  * Moeilijk:  kiest de beste counter, gebruikt spreuken alleen als ze veel opleveren, valt de andere
--               baan aan als jij al je Aura kwijt bent (splitpush), en onthoudt welke kaarten jij net
--               gespeeld hebt (lokken en straffen).
--
-- De bot rekent in zijn "eigen beeld": zijn eigen kant is onderaan (Y = 0), net als voor een speler.
-- Daardoor werkt dezelfde code voor side 1 en side 2 (handig om bots tegen elkaar te testen).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Battle = require(script.Parent.Battle)
local BotBrain = require(script.Parent.BotBrain)
local ServerTypes = require(script.Parent.ServerTypes)
local Units = require(script.Parent.Units)

type Battle = ServerTypes.Battle
type Entity = ServerTypes.Entity
type Brain = ServerTypes.BotBrain
type Tuning = BotBrain.Tuning

local W, L = ArenaLayout.Width, ArenaLayout.Length
local MID_X = W / 2
local LANE_X = { ArenaLayout.BridgeXs[1], ArenaLayout.BridgeXs[2] }
local DEPLOY_MAX = ArenaLayout.DeployMaxY
local IDLE = BotBrain.IDLE
-- Zoveel torenlevens zijn ongeveer 1 Aura waard (om spreuk-op-toren te vergelijken met troepen).
local TOWER_HP_PER_AURA = 250

local Bot = {}

-- Optioneel: functie die elke zet van de bot krijgt (handig om te testen waarom hij iets doet).
Bot.onPlay = nil :: ((battle: Battle, side: number, cardId: string, reason: string) -> ())?

----------------------------------------------------------------------------------------------------
-- Wat kan een kaart? (één keer per kaart uitgerekend)
----------------------------------------------------------------------------------------------------

export type Profile = {
	Id: string,
	Cost: number,
	IsSpell: boolean,
	SpawnSpell: boolean, -- spreuk die troepen oproept (aanval)
	IsBuilding: boolean,
	WinCon: boolean, -- loopt alleen op torens af (of roept troepen op bij een toren)
	Tank: boolean, -- veel levens in één troep
	Ranged: boolean,
	HitsAir: boolean,
	Splash: boolean,
	Swarm: boolean, -- veel kleine troepjes
	Flying: boolean,
	Slow: boolean, -- trager dan normaal lopen
	Dps: number, -- schade per seconde van de hele kaart
	TotalHp: number,
	SpellDamage: number,
	SpellRadius: number,
	SpellDelay: number,
	TowerMult: number,
	Control: boolean, -- bevriezen of verdoven
}

local profiles: { [string]: Profile } = {}

local function profileOf(cardId: string): Profile?
	local cached = profiles[cardId]
	if cached then
		return cached
	end
	local card = Cards.get(cardId)
	if not card then
		return nil
	end
	local troop = card.Troop
	local spell = card.Spell
	local p: Profile = {
		Id = cardId,
		Cost = card.Cost,
		IsSpell = spell ~= nil,
		SpawnSpell = spell ~= nil and spell.SpawnCardId ~= nil,
		IsBuilding = false,
		WinCon = false,
		Tank = false,
		Ranged = false,
		HitsAir = spell ~= nil,
		Splash = spell ~= nil,
		Swarm = false,
		Flying = false,
		Slow = false,
		Dps = 0,
		TotalHp = 0,
		SpellDamage = 0,
		SpellRadius = 0,
		SpellDelay = 0,
		TowerMult = 0,
		Control = false,
	}
	if troop then
		local damage = troop.Damage
		local ramp = troop.RampDamage
		if ramp and #ramp > 0 then
			damage = ramp[math.min(2, #ramp)]
		end
		p.IsBuilding = troop.Building == true
		p.WinCon = troop.TargetsBuildingsOnly
		p.Tank = troop.Count == 1 and troop.Hp >= 1000 and not p.IsBuilding
		p.Ranged = troop.Range >= 3 and not p.IsBuilding
		p.HitsAir = troop.HitsAir == true
		p.Splash = troop.SplashRadius > 0
		p.Flying = troop.Flying == true
		p.Slow = troop.Speed > 0 and troop.Speed < 1
		p.Dps = damage * troop.Count / math.max(troop.HitSpeed, 0.1)
		p.TotalHp = troop.Hp * troop.Count
		p.Swarm = troop.Count >= 3
		local spawn = troop.Spawn
		if spawn then
			local spawned = Cards.get(spawn.CardId)
			local st = spawned and spawned.Troop
			if st then
				-- Opgeroepen troepjes tellen half mee (ze komen pas later).
				p.Dps += st.Damage * spawn.Count / math.max(st.HitSpeed, 0.1) * 0.5
				p.HitsAir = p.HitsAir or st.HitsAir == true
			end
			p.Swarm = p.Swarm or spawn.Count >= 2
		end
	elseif spell then
		p.SpellDamage = spell.Damage
		p.SpellRadius = spell.Radius
		p.SpellDelay = spell.Delay
		p.TowerMult = spell.TowerDamageMultiplier
		p.Control = spell.FreezeTime ~= nil or spell.StunTime ~= nil
		p.WinCon = p.SpawnSpell
		p.Swarm = p.SpawnSpell
	end
	profiles[cardId] = p
	return p
end

Bot.profileOf = profileOf

-- Hoeveel Aura is één troepje op het veld ongeveer waard?
local function unitCost(e: Entity): number
	local card = Cards.get(e.CardId)
	local troop = card and card.Troop
	if not card or not troop then
		return 0.5
	end
	return card.Cost / math.max(troop.Count, 1)
end

local function unitDps(e: Entity): number
	if e.IsTower then
		return e.Damage / math.max(e.HitSpeed, 0.1)
	end
	local troop = e.Troop
	if troop and troop.RampDamage then
		return 100 / math.max(e.HitSpeed, 0.1)
	end
	return e.Damage / math.max(e.HitSpeed, 0.1)
end

----------------------------------------------------------------------------------------------------
-- Het veld bekijken vanuit de bot
----------------------------------------------------------------------------------------------------

-- Echte positie <-> eigen beeld (180 graden draaien voor side 2; de functie is zijn eigen omgekeerde).
local function flip(side: number, x: number, y: number): (number, number)
	if side == 1 then
		return x, y
	end
	return W - x, L - y
end

local function laneOf(x: number): number
	return if x < MID_X then 1 else 2
end

type Unit = {
	E: Entity,
	X: number,
	Y: number,
	Lane: number,
	Cost: number,
	Air: boolean,
	Small: boolean,
	Hunter: boolean, -- loopt alleen op gebouwen/torens af
	Splash: boolean,
	Building: boolean,
	Dps: number,
}

type Threat = {
	Lane: number,
	Units: { Unit },
	Hp: number,
	AirHp: number,
	Value: number, -- geschatte Aura op het veld
	Swarm: number, -- aantal kleine troepjes
	Tank: number, -- grootste levens van één troep
	Hunters: number,
	HasSplash: boolean,
	Dps: number,
	FrontX: number,
	FrontY: number,
}

type View = {
	Side: number,
	Enemy: number,
	Aura: number,
	EnemyAura: number,
	Clock: number,
	Double: boolean,
	Mine: { Unit },
	Theirs: { Unit },
	MyTowerHp: { number }, -- [1] links, [2] rechts (0 = kapot)
	MyKingHp: number,
	EnemyTowerHp: { number },
	EnemyKingHp: number,
	EnemyTowers: { Entity },
}

local function makeUnit(side: number, e: Entity): Unit
	local x, y = flip(side, e.X, e.Y)
	local troop = e.Troop
	return {
		E = e,
		X = x,
		Y = y,
		Lane = laneOf(x),
		Cost = unitCost(e),
		Air = e.Flying,
		Small = e.MaxHp <= 260,
		Hunter = e.TargetsBuildingsOnly,
		Splash = e.SplashRadius > 0 or (troop ~= nil and troop.DeathDamage ~= nil and troop.Kamikaze == true),
		Building = e.IsBuilding,
		Dps = unitDps(e),
	}
end

local function look(battle: Battle, side: number): View
	local enemy = 3 - side
	local view: View = {
		Side = side,
		Enemy = enemy,
		Aura = battle.Sides[side].Aura,
		EnemyAura = battle.Sides[enemy].Aura,
		Clock = battle.Clock,
		Double = Battle.auraRate(battle) > 0.5,
		Mine = {},
		Theirs = {},
		MyTowerHp = { 0, 0 },
		MyKingHp = 0,
		EnemyTowerHp = { 0, 0 },
		EnemyKingHp = 0,
		EnemyTowers = {},
	}
	for _, e in battle.Entities do
		if not e.Alive then
			continue
		end
		if e.IsTower then
			local x = flip(side, e.X, e.Y)
			if e.Side == side then
				if e.IsKing then
					view.MyKingHp = e.Hp
				else
					view.MyTowerHp[laneOf(x)] = e.Hp
				end
			else
				table.insert(view.EnemyTowers, e)
				if e.IsKing then
					view.EnemyKingHp = e.Hp
				else
					view.EnemyTowerHp[laneOf(x)] = e.Hp
				end
			end
		else
			table.insert(if e.Side == side then view.Mine else view.Theirs, makeUnit(side, e))
		end
	end
	return view
end

-- Vijandelijke troepen die onze helft aanvallen, per baan.
local function threats(view: View, watchY: number): { Threat }
	local result: { Threat } = {}
	for _, u in view.Theirs do
		local reach = if u.Building then u.Y - u.E.Range else u.Y
		local threatening = if u.Building then reach <= 9 else u.Y < watchY
		if not threatening then
			continue
		end
		local t = result[u.Lane]
		if not t then
			t = {
				Lane = u.Lane,
				Units = {},
				Hp = 0,
				AirHp = 0,
				Value = 0,
				Swarm = 0,
				Tank = 0,
				Hunters = 0,
				HasSplash = false,
				Dps = 0,
				FrontX = u.X,
				FrontY = u.Y,
			}
			result[u.Lane] = t
		end
		table.insert(t.Units, u)
		t.Hp += u.E.Hp
		if u.Air then
			t.AirHp += u.E.Hp
		end
		t.Value += u.Cost * u.E.Hp / math.max(u.E.MaxHp, 1)
		if u.Small then
			t.Swarm += 1
		end
		t.Tank = math.max(t.Tank, u.E.Hp)
		if u.Hunter then
			t.Hunters += 1
		end
		t.HasSplash = t.HasSplash or u.Splash
		t.Dps += u.Dps
		if u.Y < t.FrontY then
			t.FrontX, t.FrontY = u.X, u.Y
		end
	end
	local list = {}
	for lane = 1, 2 do
		local t = result[lane]
		if t then
			table.insert(list, t)
		end
	end
	-- Gevaarlijkste baan eerst (dichtst bij onze torens, daarna de meeste waarde).
	table.sort(list, function(a, b)
		if math.abs(a.FrontY - b.FrontY) > 3 then
			return a.FrontY < b.FrontY
		end
		return a.Value > b.Value
	end)
	return list
end

-- Hoe sterk staan wij al in die baan (troepen die kunnen helpen verdedigen)?
local function defenseStrength(view: View, lane: number): (number, number)
	local hp, dps = 0, 0
	for _, u in view.Mine do
		if u.Lane == lane and u.Y < 18 and not u.Hunter then
			hp += u.E.Hp
			dps += u.Dps
		end
	end
	return hp, dps
end

----------------------------------------------------------------------------------------------------
-- Kaarten spelen
----------------------------------------------------------------------------------------------------

type Option = { Index: number, P: Profile }

local function hand(battle: Battle, side: number, aura: number?): { Option }
	local state = battle.Sides[side]
	local budget = aura or state.Aura
	local result = {}
	for index, cardId in state.Hand do
		local p = profileOf(cardId)
		if p and p.Cost <= budget then
			table.insert(result, { Index = index, P = p })
		end
	end
	return result
end

local function rand(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

-- Probeert een kaart te spelen rond (x, y) in eigen beeld; schuift een beetje op als het niet mag.
-- Geeft de Id van de laatst opgeroepen troep terug (0 bij een spreuk), of nil als het niet lukte.
local function play(battle: Battle, side: number, handIndex: number, x: number, y: number, reason: string): number?
	local cardId = battle.Sides[side].Hand[handIndex]
	local offsets =
		{ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, -1 }, { 1, -1 }, { -1, -1 }, { 0, -2 }, { 2, -2 }, { -2, -2 } }
	for _, offset in offsets do
		local lx = math.clamp(x + offset[1], 0.5, W - 0.5)
		local ly = math.clamp(y + offset[2], 0.5, L - 0.5)
		local wx, wy = flip(side, lx, ly)
		local before = battle.NextId
		local ok = Battle.playCard(battle, side, handIndex, wx, wy)
		if ok then
			local log = Bot.onPlay
			if log then
				log(battle, side, cardId, reason)
			end
			return if battle.NextId > before then battle.NextId else 0
		end
	end
	return nil
end

-- Hoeveel "Aura aan waarde" levert een spreuk op als hij op (x, y) (eigen beeld) landt?
local function spellValue(battle: Battle, side: number, p: Profile, x: number, y: number): number
	local wx, wy = flip(side, x, y)
	local damage = p.SpellDamage * Units.powerFor(battle, side, p.Id)
	local total = 0
	for _, e in Units.enemiesInRadius(battle, side, wx, wy, p.SpellRadius, true) do
		if e.IsTower then
			if e.Active or not e.IsKing then
				total += damage * p.TowerMult / TOWER_HP_PER_AURA
			else
				-- Een slapende koningstoren wakker maken is slecht voor ons.
				total -= 1.5
			end
			if p.Control then
				total += 0.5
			end
		else
			local cost = unitCost(e)
			total += math.min(e.Hp, damage) / math.max(e.MaxHp, 1) * cost
			if p.Control then
				total += cost * 0.35
			end
		end
	end
	return total
end

-- Beste plek voor een spreuk tussen deze vijanden; mikt een beetje vooruit op lopende troepen.
local function bestSpellSpot(
	battle: Battle,
	side: number,
	p: Profile,
	units: { Unit },
	leadSpells: boolean
): (number, number, number)
	local bestValue, bx, by = -math.huge, 0, 0
	for _, u in units do
		local lead = 0
		if leadSpells and not u.E.Locked and not u.Building and u.E.StunTimer <= 0 then
			lead = u.E.Speed * (p.SpellDelay + 0.3) * 0.8
		end
		local x, y = u.X, u.Y - lead
		local value = spellValue(battle, side, p, x, y)
		if value > bestValue then
			bestValue, bx, by = value, x, y
		end
	end
	return bestValue, bx, by
end

----------------------------------------------------------------------------------------------------
-- Verdedigen
----------------------------------------------------------------------------------------------------

-- Hoe goed past deze troep tegen deze aanval? nil = helemaal niet.
local function defenseScore(p: Profile, t: Threat): number?
	if p.IsSpell or p.WinCon then
		return nil
	end
	local score = 0
	local airShare = t.AirHp / math.max(t.Hp, 1)
	if not p.HitsAir then
		if airShare > 0.6 then
			return nil
		end
		score -= airShare * 4
	end
	if t.Swarm >= 3 then
		score += if p.Splash then 2.5 elseif p.Swarm then 0.3 else -1
	end
	local bigThreat = t.Tank >= 900 or t.Hunters > 0
	if bigThreat then
		if p.IsBuilding then
			score += 2
		end
		if p.Swarm and not t.HasSplash then
			score += 1.5
		end
		score += math.min(p.Dps, 450) / 150
	else
		score += math.min(p.Dps, 300) / 200
	end
	if t.HasSplash and p.Swarm then
		score -= 1.5
	end
	score += math.min(p.TotalHp, 2000) / 1000
	-- Goedkoop verdedigen is beter; veel te duur voor deze aanval is zonde.
	score -= p.Cost * 0.45
	if p.Cost > t.Value + 2 then
		score -= 0.8
	end
	return score
end

-- Waar zetten we een verdediger neer (eigen beeld)?
local function defensePos(p: Profile, t: Threat): (number, number)
	local laneX = LANE_X[t.Lane]
	local toCenter = if t.Lane == 1 then 1 else -1
	if p.IsBuilding then
		-- In het midden voor de koningstoren: trekt torenjagers weg van de zijtoren.
		return MID_X - toCenter * 1.5, 9.5
	end
	if p.Ranged and not p.Tank then
		-- Schutters veilig achter de zijtoren.
		return laneX + toCenter * 1.5, 3.5
	end
	local fy = t.FrontY
	local y = if fy > 16 then 11.5 else math.clamp(fy - 2.5, 1.5, DEPLOY_MAX)
	local x = t.FrontX
	if t.Hunters > 0 then
		-- Iets naast het pad, zodat de toren ook mee kan schieten.
		x += toCenter
	end
	return math.clamp(x, 1, W - 1), y
end

local function defend(battle: Battle, side: number, view: View, tuning: Tuning, t: Threat): boolean
	local options = hand(battle, side)
	-- 1. Een spreuk die meer oplevert dan hij kost?
	local bestSpell: Option?
	local bestRatio, sx, sy = 0, 0, 0
	for _, o in options do
		if o.P.IsSpell and not o.P.SpawnSpell then
			local value, x, y = bestSpellSpot(battle, side, o.P, t.Units, tuning.LeadSpells)
			local ratio = value / o.P.Cost
			if ratio > bestRatio then
				bestSpell, bestRatio, sx, sy = o, ratio, x, y
			end
		end
	end
	local needed = tuning.SpellValue
	if t.FrontY < 9 then
		-- Vlak bij onze toren: dan mag het iets minder opleveren.
		needed *= 0.75
	end
	if bestSpell and bestRatio >= needed then
		return play(battle, side, bestSpell.Index, sx, sy, "defend-spell") ~= nil
	end

	-- 2. De troep die het beste past.
	local scored: { { O: Option, S: number } } = {}
	for _, o in options do
		local s = defenseScore(o.P, t)
		if s then
			table.insert(scored, { O = o, S = s + (math.random() - 0.5) * tuning.Noise })
		end
	end
	if #scored == 0 then
		-- Geen passende troep: dan toch een spreuk als het iets oplevert.
		if bestSpell and bestRatio >= 0.5 and t.FrontY < 9 then
			return play(battle, side, bestSpell.Index, sx, sy, "defend-spell") ~= nil
		end
		return false
	end
	table.sort(scored, function(a, b)
		return a.S > b.S
	end)
	local pick = scored[1].O
	-- Torenjagers die nog ver weg zijn: gebouw pas neerzetten als ze bijna over de brug zijn.
	if pick.P.IsBuilding and t.FrontY > 20 then
		return false
	end
	local x, y = defensePos(pick.P, t)
	return play(battle, side, pick.Index, x, y, "defend") ~= nil
end

-- Moet deze aanval verdedigd worden, of kan de toren het zelf?
local function needsDefense(view: View, t: Threat, tuning: Tuning): boolean
	if t.Hunters == 0 and t.Value < 1.2 and t.Hp < 350 then
		return false
	end
	local hp, dps = defenseStrength(view, t.Lane)
	local towerHp = view.MyTowerHp[t.Lane]
	local towerPart = if towerHp > 0 then math.sqrt(towerHp * 100) else 0
	local ours = math.sqrt(hp * dps) + towerPart * tuning.TowerTrust
	local theirs = math.sqrt(t.Hp * t.Dps)
	if t.Hunters > 0 then
		theirs *= 1.3
	end
	return theirs > ours
end

----------------------------------------------------------------------------------------------------
-- Aanvallen
----------------------------------------------------------------------------------------------------

-- Mag je in deze baan verder naar voren (vijandelijke zijtoren kapot)?
local function bridgeY(view: View, lane: number): number
	return if view.EnemyTowerHp[lane] <= 0 then 19.5 else 13.5
end

local function enemyTowerSpot(view: View, lane: number): (number, number)
	if view.EnemyTowerHp[lane] > 0 then
		return LANE_X[lane], L - 6.5
	end
	return MID_X, L - 3
end

local function pushPos(view: View, p: Profile, lane: number, anchor: Unit?, pocket: boolean): (number, number)
	local laneX = LANE_X[lane]
	if p.SpawnSpell then
		local x, y = enemyTowerSpot(view, lane)
		return x, y + 1
	end
	if pocket and view.EnemyTowerHp[lane] <= 0 and not p.IsBuilding then
		-- Zijtoren is kapot: meteen in het gat zetten, vlak voor de koningstoren.
		return laneX + (if lane == 1 then 2 else -2), 20.5
	end
	if anchor then
		-- Ondersteuning: een paar tegels achter de leider.
		return math.clamp(anchor.X, 1, W - 1), math.clamp(anchor.Y - 2.5, 1.5, bridgeY(view, lane))
	end
	if p.IsBuilding then
		return laneX + (if lane == 1 then 2 else -2), DEPLOY_MAX - 1
	end
	if p.Slow or (p.Tank and p.WinCon) then
		-- Trage tank achteraan, zodat er tijd is om er Aura bij te sparen.
		return laneX, 1.5
	end
	if p.Tank then
		return laneX, 9.5
	end
	if p.Ranged then
		return laneX + (if lane == 1 then 1.5 else -1.5), 3.5
	end
	return laneX, bridgeY(view, lane)
end

-- Beste baan om aan te vallen: de zwakste toren, of (Moeilijk) de baan waar de vijand niets heeft.
local function chooseLane(view: View, splitPush: boolean): number
	local left, right = view.EnemyTowerHp[1], view.EnemyTowerHp[2]
	if splitPush then
		local value = { 0, 0 }
		for _, u in view.Theirs do
			value[u.Lane] += u.Cost
		end
		if math.abs(value[1] - value[2]) >= 3 then
			return if value[1] < value[2] then 1 else 2
		end
	end
	if left > 0 and right > 0 and math.abs(left - right) > 250 then
		return if left < right then 1 else 2
	end
	-- Toren al kapot: daar staat de koningstoren open.
	if left <= 0 and right > 0 then
		return 1
	elseif right <= 0 and left > 0 then
		return 2
	end
	return if math.random() < 0.5 then 1 else 2
end

-- Kan een spreuk een bijna kapotte toren afmaken?
local function finishTower(battle: Battle, side: number, view: View): boolean
	for _, o in hand(battle, side) do
		local p = o.P
		if p.IsSpell and not p.SpawnSpell then
			local damage = p.SpellDamage * Units.powerFor(battle, side, p.Id) * p.TowerMult
			for _, t in view.EnemyTowers do
				if t.Hp <= damage then
					local x, y = flip(side, t.X, t.Y)
					return play(battle, side, o.Index, x, y, "finish") ~= nil
				end
			end
		end
	end
	return false
end

-- Houdt bij welke kaarten de vijand speelde (alleen Moeilijk gebruikt dit).
local function trackEnemy(battle: Battle, brain: Brain, enemy: number)
	for cardId, count in battle.Sides[enemy].Plays do
		local seen = brain.SeenPlays[cardId] or 0
		if count > seen then
			brain.EnemyPlays += count - seen
			brain.LastSeen[cardId] = brain.EnemyPlays
			brain.SeenPlays[cardId] = count
		end
	end
end

-- Zit deze vijandelijke kaart zeker niet in zijn hand? (net gespeeld: hij moet eerst 4 kaarten verder)
local function outOfCycle(brain: Brain, cardId: string): boolean
	local last = brain.LastSeen[cardId]
	return last ~= nil and brain.EnemyPlays - last < 4
end

-- Moeilijk: heeft de vijand zijn counter voor deze kaart net gebruikt? Dan is het straftijd.
local function punishable(brain: Brain, p: Profile): boolean
	if not (p.Swarm or p.Flying or p.WinCon) then
		return false
	end
	local sawCounter = false
	for cardId in brain.SeenPlays do
		local e = profileOf(cardId)
		if e then
			local counters = (p.Swarm and e.Splash) or (p.Flying and e.HitsAir and not e.IsSpell)
			if p.WinCon and not p.Flying and e.IsBuilding then
				counters = true
			end
			if counters then
				sawCounter = true
				if not outOfCycle(brain, cardId) then
					return false
				end
			end
		end
	end
	return sawCounter
end

local function startPush(battle: Battle, side: number, view: View, brain: Brain, tuning: Tuning, lane: number): boolean
	local options = hand(battle, side)
	local best: Option?
	local bestScore = -math.huge
	for _, o in options do
		local p = o.P
		local score = -math.huge
		if p.WinCon then
			score = 5 + p.Cost * 0.3
		elseif p.Tank then
			score = 3 + p.Cost * 0.2
		elseif tuning.CardCounting and punishable(brain, p) then
			score = 4
		end
		if score > bestScore then
			best, bestScore = o, score
		end
	end
	if not best or bestScore == -math.huge then
		-- Geen aanvaller in de hand. Bijna volle Aura? Dan de goedkoopste troep achteraan om te rouleren.
		if view.Aura < 9.5 then
			return false
		end
		local cheapest: Option?
		for _, o in options do
			if not o.P.IsSpell and (cheapest == nil or o.P.Cost < cheapest.P.Cost) then
				cheapest = o
			end
		end
		if not cheapest then
			return false
		end
		local x, y = pushPos(view, cheapest.P, lane, nil, false)
		if not cheapest.P.IsBuilding then
			y = math.min(y, 3.5)
		end
		return play(battle, side, cheapest.Index, x, y, "cycle") ~= nil
	end
	local x, y = pushPos(view, best.P, lane, nil, tuning.Punish)
	local id = play(battle, side, best.Index, x, y, "push")
	if id == nil then
		return false
	end
	brain.PushLane = lane
	brain.PushAnchor = id
	brain.PushSupports = 0
	brain.PushUntil = view.Clock + (if best.P.Slow then 22 else 14)
	return true
end

local function findMine(view: View, id: number): Unit?
	for _, u in view.Mine do
		if u.E.Id == id then
			return u
		end
	end
	return nil
end

-- Schutter, splash of zwerm achter de leider van de aanval.
local function supportPush(battle: Battle, side: number, view: View, brain: Brain, tuning: Tuning): boolean
	local anchor = findMine(view, brain.PushAnchor)
	if not anchor or view.Clock > brain.PushUntil then
		brain.PushLane = 0
		brain.PushAnchor = 0
		return false
	end
	-- Wacht tot de tank in beweging is richting de brug (anders staat alles op een hoopje thuis).
	if anchor.Y < 8 and not anchor.Air then
		return false
	end
	local reserve = tuning.Reserve
	local best: Option?
	local bestScore = -math.huge
	for _, o in hand(battle, side, view.Aura - reserve) do
		local p = o.P
		if p.IsSpell or p.IsBuilding or (p.WinCon and p.Tank) then
			continue
		end
		local score = (if p.Ranged then 2 else 0) + (if p.Splash then 1 else 0) + (if p.HitsAir then 0.5 else 0)
		score += (if p.Swarm then 0.5 else 0) - p.Cost * 0.2
		if score > bestScore then
			best, bestScore = o, score
		end
	end
	if not best then
		return false
	end
	local x, y = pushPos(view, best.P, brain.PushLane, anchor, false)
	if play(battle, side, best.Index, x, y, "support") then
		brain.PushSupports += 1
		if brain.PushSupports >= tuning.SupportCount then
			-- Genoeg steun: de aanval is compleet.
			brain.PushUntil = math.min(brain.PushUntil, view.Clock + 4)
		end
		return true
	end
	return false
end

-- Moeilijk: spreuk op de verdedigers rond onze aanval, of bevriezen als onze tank bij de toren is.
local function spellCombo(battle: Battle, side: number, view: View, tuning: Tuning): boolean
	local anchor = nil :: Unit?
	for _, u in view.Mine do
		if u.Y > 18 and (anchor == nil or u.E.Hp > anchor.E.Hp) then
			anchor = u
		end
	end
	if not anchor then
		return false
	end
	local near: { Unit } = {}
	for _, u in view.Theirs do
		local dx, dy = u.X - anchor.X, u.Y - anchor.Y
		if dx * dx + dy * dy < 25 then
			table.insert(near, u)
		end
	end
	for _, o in hand(battle, side) do
		local p = o.P
		if p.IsSpell and not p.SpawnSpell then
			local value, x, y = bestSpellSpot(battle, side, p, near, tuning.LeadSpells)
			-- Ook de toren in de buurt mag meetellen: spreuk op toren + verdedigers tegelijk.
			for _, t in view.EnemyTowers do
				local tx, ty = flip(side, t.X, t.Y)
				local dx, dy = tx - anchor.X, ty - anchor.Y
				if dx * dx + dy * dy < 16 then
					local v = spellValue(battle, side, p, tx, ty - 1)
					if v > value then
						value, x, y = v, tx, ty - 1
					end
				end
			end
			if value / p.Cost >= tuning.SpellValue then
				return play(battle, side, o.Index, x, y, "combo") ~= nil
			end
		end
	end
	return false
end

-- Na het verdedigen: overgebleven troepen lopen naar voren; zet er iets bij voor een tegenaanval.
local function counterPush(view: View, brain: Brain): boolean
	if brain.PushLane ~= 0 or view.Clock - brain.LastDefense > 10 then
		return false
	end
	local hp = { 0, 0 }
	local lead: { Unit? } = { nil, nil }
	for _, u in view.Mine do
		if not u.Building and u.Y > 9 then
			hp[u.Lane] += u.E.Hp
			local current = lead[u.Lane]
			if current == nil or u.E.Hp > current.E.Hp then
				lead[u.Lane] = u
			end
		end
	end
	for lane = 1, 2 do
		local u = lead[lane]
		if u and hp[lane] >= 600 then
			brain.PushLane = lane
			brain.PushAnchor = u.E.Id
			brain.PushSupports = 0
			brain.PushUntil = view.Clock + 8
			return true
		end
	end
	return false
end

-- Moeilijk: de vijand heeft bijna geen Aura meer. Snel aanvallen in de andere baan.
local function punish(battle: Battle, side: number, view: View, brain: Brain): boolean
	if view.EnemyAura > 2.5 or view.Aura < 4 then
		return false
	end
	local lane = chooseLane(view, true)
	local best: Option?
	local bestScore = -math.huge
	for _, o in hand(battle, side) do
		local p = o.P
		if p.IsBuilding or (p.IsSpell and not p.SpawnSpell) or p.Slow then
			continue
		end
		local score = (if p.WinCon then 3 else 0) + (if punishable(brain, p) then 2 else 0) + p.Dps / 200
		if not p.WinCon and not p.Swarm and p.Dps < 150 then
			score -= 2
		end
		if score > bestScore then
			best, bestScore = o, score
		end
	end
	if not best or bestScore < 1.5 then
		return false
	end
	local x, y = pushPos(view, best.P, lane, nil, true)
	if not best.P.SpawnSpell then
		-- Straffen = meteen bij de brug.
		x, y = LANE_X[lane], bridgeY(view, lane)
	end
	local id = play(battle, side, best.Index, x, y, "punish")
	if id == nil then
		return false
	end
	if id > 0 then
		brain.PushLane = lane
		brain.PushAnchor = id
		brain.PushSupports = 0
		brain.PushUntil = view.Clock + 10
	end
	return true
end

----------------------------------------------------------------------------------------------------
-- Makkelijk: geen plan, gewoon iets doen
----------------------------------------------------------------------------------------------------

local function easyPlay(battle: Battle, side: number, view: View, near: Threat?): boolean
	local options = hand(battle, side)
	if #options == 0 then
		return false
	end
	local o = options[math.random(1, #options)]
	local p = o.P
	if p.IsSpell then
		if p.SpawnSpell then
			local lane = math.random(1, 2)
			local x, y = enemyTowerSpot(view, lane)
			return play(battle, side, o.Index, x, y, "easy") ~= nil
		end
		-- Spreuk op een willekeurige vijand (als die er is).
		if #view.Theirs == 0 then
			return false
		end
		local u = view.Theirs[math.random(1, #view.Theirs)]
		return play(battle, side, o.Index, u.X, u.Y, "easy") ~= nil
	end
	if near then
		return play(
			battle,
			side,
			o.Index,
			near.FrontX + (math.random() - 0.5) * 4,
			math.clamp(near.FrontY - 2, 1.5, DEPLOY_MAX),
			"easy-defend"
		) ~= nil
	end
	-- Ergens op de eigen helft, zonder plan.
	return play(battle, side, o.Index, 1 + math.random() * (W - 2), 2 + math.random() * 10, "easy") ~= nil
end

local function updateEasy(battle: Battle, side: number, view: View, brain: Brain, tuning: Tuning)
	local list = threats(view, 13)
	local t = list[1]
	if t then
		if view.Clock < brain.SkipThreat then
			-- Deze aanval laat hij expres door.
		elseif brain.ReactTimer <= IDLE then
			if math.random() > tuning.DefendChance then
				brain.SkipThreat = view.Clock + 6
				return
			end
			brain.ReactTimer = rand(tuning.React)
			return
		elseif brain.ReactTimer > 0 then
			return
		else
			if easyPlay(battle, side, view, t) then
				brain.ReactTimer = IDLE
			end
			return
		end
	else
		brain.ReactTimer = IDLE
	end
	if view.Aura >= brain.NextPushAura then
		if easyPlay(battle, side, view, nil) then
			brain.NextPushAura = rand(tuning.PushAura)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- De hoofdlus
----------------------------------------------------------------------------------------------------

-- Laat de bot nadenken. `side` en `brain` zijn standaard rood (side 2) en battle.Bot.
function Bot.update(battle: Battle, dt: number, sideOverride: number?, brainOverride: Brain?)
	if not Battle.isRunning(battle) then
		return
	end
	local side = sideOverride or 2
	local brain = brainOverride or battle.Bot
	local tuning = BotBrain.tuning(brain.Difficulty)
	brain.ThinkTimer -= dt
	if brain.ReactTimer > IDLE then
		brain.ReactTimer -= dt
	end
	if brain.ThinkTimer > 0 then
		return
	end
	brain.ThinkTimer = rand(tuning.Think)

	local view = look(battle, side)
	if brain.Difficulty == "Easy" then
		updateEasy(battle, side, view, brain, tuning)
		return
	end
	if tuning.CardCounting then
		trackEnemy(battle, brain, view.Enemy)
	end

	-- 1. Verdedigen als er een aanval aankomt die de toren niet alleen aankan.
	local hard = tuning.Punish
	local dangerous: Threat? = nil
	for _, t in threats(view, if hard then 20 else 18) do
		if needsDefense(view, t, tuning) then
			dangerous = t
			break
		end
	end
	if dangerous then
		if brain.ReactTimer <= IDLE then
			-- Net gezien: even "nadenken" voor we reageren.
			brain.ReactTimer = rand(tuning.React)
			return
		end
		if brain.ReactTimer > 0 then
			return
		end
		if defend(battle, side, view, tuning, dangerous) then
			brain.LastDefense = view.Clock
			brain.ReactTimer = IDLE
			return
		end
		-- Moeilijk: geen goede counter? Dan straffen in de andere baan als de vijand alles uitgaf.
		if tuning.Punish and punish(battle, side, view, brain) then
			return
		end
		-- Anders Aura sparen voor de volgende kans om te verdedigen.
		if view.Aura < 9.5 then
			return
		end
	else
		brain.ReactTimer = IDLE
	end

	-- 2. Een toren afmaken met een spreuk.
	if tuning.FinishTowers and finishTower(battle, side, view) then
		return
	end

	-- 3. Moeilijk: spreuk-combo bij onze aanval, of straffen als de vijand geen Aura heeft.
	if tuning.SpellCombos and spellCombo(battle, side, view, tuning) then
		return
	end
	if tuning.Punish and brain.PushLane == 0 and punish(battle, side, view, brain) then
		return
	end

	-- 4. Lopende aanval ondersteunen (of een tegenaanval na het verdedigen).
	if tuning.CounterPush then
		counterPush(view, brain)
	end
	if brain.PushLane ~= 0 then
		if tuning.SupportPush and supportPush(battle, side, view, brain, tuning) then
			return
		end
		if brain.PushLane ~= 0 then
			return
		end
	end

	-- 5. Nieuwe aanval als we genoeg Aura gespaard hebben.
	local needed = brain.NextPushAura
	if view.Double and tuning.Punish then
		needed -= 1
	end
	if view.Aura >= needed then
		local lane = chooseLane(view, tuning.Punish)
		if startPush(battle, side, view, brain, tuning, lane) then
			brain.NextPushAura = rand(tuning.PushAura)
		end
	end
end

-- Moeilijkheid voor een speler met zoveel trofeeën (instellingen in GameConfig.Bot).
function Bot.difficultyFor(
	trophies: number,
	config: { Difficulty: string, NormalFrom: number, HardFrom: number }
): string
	if config.Difficulty ~= "Auto" and BotBrain.Tunings[config.Difficulty] then
		return config.Difficulty
	end
	if trophies >= config.HardFrom then
		return "Hard"
	elseif trophies >= config.NormalFrom then
		return "Normal"
	end
	return "Easy"
end

-- Bouwt een deck voor de bot uit de kaarten van deze arena. Makkelijk = willekeurig;
-- Normaal en Moeilijk krijgen een deck met een plan (aanvaller, tank, spreuken, luchtafweer, splash).
function Bot.buildDeck(pool: { Cards.Card }, difficulty: string, rng: Random): { string }
	local ids: { string } = {}
	for _, card in pool do
		table.insert(ids, card.Id)
	end
	local deck: { string } = {}
	local function has(id: string): boolean
		return table.find(deck, id) ~= nil
	end
	local function takeWhere(filter: (Profile) -> boolean)
		local candidates = {}
		for _, id in ids do
			local p = profileOf(id)
			if p and not has(id) and filter(p) then
				table.insert(candidates, id)
			end
		end
		if #candidates > 0 and #deck < 8 then
			table.insert(deck, candidates[rng:NextInteger(1, #candidates)])
		end
	end
	if difficulty ~= "Easy" then
		takeWhere(function(p)
			return p.WinCon and not p.IsSpell
		end)
		takeWhere(function(p)
			return p.Tank and not p.WinCon
		end)
		takeWhere(function(p)
			return p.IsSpell and not p.SpawnSpell and p.SpellDamage >= 300
		end)
		takeWhere(function(p)
			return p.IsSpell and not p.SpawnSpell and p.Cost <= 3
		end)
		takeWhere(function(p)
			return p.Ranged and p.HitsAir
		end)
		takeWhere(function(p)
			return p.Ranged and p.HitsAir
		end)
		takeWhere(function(p)
			return p.Splash and not p.IsSpell
		end)
		takeWhere(function(p)
			return p.IsBuilding or (p.Swarm and not p.IsSpell)
		end)
	else
		takeWhere(function(p)
			return p.IsSpell
		end)
	end
	-- Aanvullen met willekeurige troepen, en als de arena te weinig kaarten heeft met het startdeck.
	while #deck < 8 do
		local before = #deck
		takeWhere(function(p)
			return not p.IsSpell or difficulty == "Easy"
		end)
		if #deck == before then
			break
		end
	end
	return deck
end

return Bot
