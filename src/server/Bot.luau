--!strict
-- Een simpele computer-tegenstander (rood, side 2).
-- Hij verdedigt als jouw troepen op zijn helft komen, en valt aan als hij genoeg Aura heeft.
-- Hij wacht expres even voor hij reageert, zodat hij te verslaan is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Battle = require(script.Parent.Battle)
local ServerTypes = require(script.Parent.ServerTypes)

type Battle = ServerTypes.Battle
type Entity = ServerTypes.Entity

local BOT_SIDE = 2
local ENEMY_SIDE = 1
local IDLE = -1000

local Bot = {}

local function affordableCards(battle: Battle, filter: (Cards.Card) -> boolean): { number }
	local state = battle.Sides[BOT_SIDE]
	local result = {}
	for index, cardId in state.Hand do
		local card = Cards.get(cardId)
		if card and card.Cost <= state.Aura and filter(card) then
			table.insert(result, index)
		end
	end
	return result
end

-- Probeert een kaart neer te zetten rond (x, y); schuift een beetje op als de plek niet mag.
local function tryPlay(battle: Battle, handIndex: number, x: number, y: number): boolean
	local offsets = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1.5 }, { 1.5, 1.5 }, { -1.5, 1.5 }, { 0, 3 } }
	for _, offset in offsets do
		local px = math.clamp(x + offset[1], 0.5, ArenaLayout.Width - 0.5)
		local py = math.clamp(y + offset[2], 0.5, ArenaLayout.Length - 0.5)
		local ok = Battle.playCard(battle, BOT_SIDE, handIndex, px, py)
		if ok then
			return true
		end
	end
	return false
end

local function distanceToNearestTower(battle: Battle, e: Entity): number
	local best = math.huge
	for _, t in battle.Entities do
		if t.IsTower and t.Alive and t.Side == BOT_SIDE then
			local dx, dy = t.X - e.X, t.Y - e.Y
			best = math.min(best, math.sqrt(dx * dx + dy * dy))
		end
	end
	return best
end

local function defend(battle: Battle, threats: { Entity }): boolean
	-- Grootste gevaar = troep die het dichtst bij een van onze torens is.
	local main = threats[1]
	local mainDistance = math.huge
	for _, e in threats do
		local d = distanceToNearestTower(battle, e)
		if d < mainDistance then
			mainDistance = d
			main = e
		end
	end

	-- Een groepje bij elkaar? Gooi er een spreuk op.
	local nearby = 0
	for _, e in threats do
		local dx, dy = e.X - main.X, e.Y - main.Y
		if math.sqrt(dx * dx + dy * dy) < 2.5 then
			nearby += 1
		end
	end
	if nearby >= 2 then
		local spells = affordableCards(battle, function(card)
			local spell = card.Spell
			-- Spreuken die troepen oproepen (zoals Valigio) zijn voor de aanval, niet om te verdedigen.
			return spell ~= nil and spell.SpawnCardId == nil
		end)
		if #spells > 0 then
			-- Mik iets voor de troepen uit, want ze lopen naar onze torens.
			return tryPlay(battle, spells[1], main.X, main.Y + 0.8)
		end
	end

	local defenders = affordableCards(battle, function(card)
		local troop = card.Troop
		return troop ~= nil and not troop.TargetsBuildingsOnly
	end)
	if #defenders == 0 then
		return false
	end
	local pick = defenders[math.random(1, #defenders)]
	local y = math.max(main.Y + 3, ArenaLayout.RiverMaxY + 1.5)
	return tryPlay(battle, pick, main.X + (math.random() - 0.5), y)
end

local function finishTower(battle: Battle): boolean
	-- Kan een spreuk een bijna kapotte toren afmaken?
	local state = battle.Sides[BOT_SIDE]
	for index, cardId in state.Hand do
		local card = Cards.get(cardId)
		local spell = card and card.Spell
		if card and spell and card.Cost <= state.Aura then
			for _, t in battle.Entities do
				if t.IsTower and t.Alive and t.Side == ENEMY_SIDE then
					if t.Hp <= spell.Damage * spell.TowerDamageMultiplier then
						return tryPlay(battle, index, t.X, t.Y)
					end
				end
			end
		end
	end
	return false
end

local function push(battle: Battle): boolean
	local troops = affordableCards(battle, function(card)
		local troop = card.Troop
		local spell = card.Spell
		-- Oproep-spreuken gooit hij op een toren; gebouwen zet hij vooraf neer als lokaas.
		return troop ~= nil or (spell ~= nil and spell.SpawnCardId ~= nil)
	end)
	if #troops == 0 then
		return false
	end

	-- Kies de baan waar de toren van de speler duidelijk het zwakst is, anders een willekeurige baan.
	local laneHp: { [number]: number } = {}
	for _, t in battle.Entities do
		if t.IsTower and not t.IsKing and t.Side == ENEMY_SIDE then
			laneHp[t.X] = if t.Alive then t.Hp else 0
		end
	end
	local left, right = ArenaLayout.BridgeXs[1], ArenaLayout.BridgeXs[2]
	local leftHp, rightHp = laneHp[left] or 0, laneHp[right] or 0
	local laneX
	if math.abs(leftHp - rightHp) > 300 then
		laneX = if leftHp < rightHp then left else right
	else
		laneX = if math.random() < 0.5 then left else right
	end

	local pick = troops[math.random(1, #troops)]
	local card = Cards.get(battle.Sides[BOT_SIDE].Hand[pick])
	if card and card.Spell then
		-- Oproep-spreuk: recht op de zijtoren van de speler in die baan.
		return tryPlay(battle, pick, laneX, 6.5)
	end
	local troop = card and card.Troop
	if troop and troop.Building then
		-- Gebouw in het midden van onze helft, iets naar de gekozen baan toe.
		local centerX = (left + right) / 2
		return tryPlay(battle, pick, centerX + (if laneX < centerX then -2 else 2), 21.5)
	end
	-- Trage tanks achteraan, snelle troepen vlak bij de brug.
	local y = if troop and troop.Speed < 1 then 26 else 18.5 + math.random() * 2
	return tryPlay(battle, pick, laneX + (math.random() - 0.5) * 2, y)
end

function Bot.update(battle: Battle, dt: number)
	if not Battle.isRunning(battle) then
		return
	end
	local brain = battle.Bot
	brain.ThinkTimer -= dt
	if brain.ReactTimer > IDLE then
		brain.ReactTimer -= dt
	end
	if brain.ThinkTimer > 0 then
		return
	end
	brain.ThinkTimer = 0.4 + math.random() * 0.4

	-- Vijandelijke troepen op (of vlak voor) onze helft.
	local threats: { Entity } = {}
	local threatHp, defenderHp = 0, 0
	for _, e in battle.Entities do
		if e.Alive and not e.IsTower and e.Y > ArenaLayout.RiverMinY - 2 then
			if e.Side == ENEMY_SIDE then
				table.insert(threats, e)
				threatHp += e.Hp
			else
				defenderHp += e.Hp
			end
		end
	end

	if #threats > 0 and defenderHp < threatHp * 0.8 then
		if brain.ReactTimer <= IDLE then
			-- Net gezien: even "nadenken" voor we reageren.
			brain.ReactTimer = 0.6 + math.random() * 0.9
			return
		end
		if brain.ReactTimer > 0 then
			return
		end
		if defend(battle, threats) then
			brain.ReactTimer = IDLE
		end
		return
	end
	brain.ReactTimer = IDLE

	if finishTower(battle) then
		return
	end

	if battle.Sides[BOT_SIDE].Aura >= brain.NextPushAura then
		if push(battle) then
			brain.NextPushAura = 6 + math.random() * 4
		end
	end
end

return Bot
