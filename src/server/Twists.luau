--!strict
-- De kleine eigen gimmick van elke kaart ("twist"). Algemene spelregels (vliegen, gebouwen, vertragen,
-- sterf-schade...) staan als getallen in Cards.luau; alleen wat echt uniek is voor één kaart staat hier.
-- Een nieuwe twist toevoegen = een nieuw blokje met het Id van de kaart in een van de functies hieronder.

local ServerTypes = require(script.Parent.ServerTypes)
local Units = require(script.Parent.Units)

type Entity = ServerTypes.Entity
type Battle = ServerTypes.Battle

local Twists = {}

local function counter(unit: Entity, key: string): number
	local value = (unit.TwistState[key] or 0) + 1
	unit.TwistState[key] = value
	return value
end

-- Schade van één aanval, vóór verdediging. `base` is de normale schade.
function Twists.attackDamage(battle: Battle, unit: Entity, target: Entity, base: number): number
	local id = unit.CardId
	if id == "Sokkolino" then
		-- Wordt steeds bozer: elke klap op hetzelfde doel +10% schade, maximaal 3 keer.
		local state = unit.TwistState
		if state.RageTarget == target.Id then
			state.Rage = math.min(3, (state.Rage or 0) + 1)
		else
			state.RageTarget = target.Id
			state.Rage = 0
		end
		return base * (1 + 0.1 * (state.Rage or 0))
	elseif id == "PolpoPizzaiolo" then
		-- Elke 4e worp is een calzone met dubbele schade.
		if counter(unit, "Throws") % 4 == 0 then
			return base * 2
		end
	end
	return base
end

-- Na een aanval. `hit` = alle vijanden die geraakt zijn.
function Twists.afterAttack(battle: Battle, unit: Entity, _target: Entity, hit: { Entity })
	if unit.CardId == "LampadinaMagica" then
		-- Elke 3e flits verblindt: geraakte troepen slaan even mis (hun volgende klap komt later).
		if counter(unit, "Flashes") % 3 == 0 then
			for _, e in hit do
				if not e.IsTower then
					e.Cooldown += 0.5
				end
			end
		end
	end
end

-- Tijd tussen twee aanvallen wordt hiermee vermenigvuldigd (kleiner = sneller slaan).
function Twists.hitSpeedFactor(_battle: Battle, unit: Entity): number
	if unit.CardId == "BoxerinoBroccolo" and unit.Hp < unit.MaxHp / 2 then
		-- "Stoomgaar": 20% sneller slaan onder de helft levens.
		return 1 / 1.2
	end
	return 1
end

-- Loopsnelheid wordt hiermee vermenigvuldigd.
function Twists.speedFactor(battle: Battle, unit: Entity): number
	local boostUntil = unit.TwistState.BoostUntil
	if boostUntil and battle.Clock < boostUntil then
		return 1.15
	end
	return 1
end

-- Een troep of gebouw is net gestorven (na de algemene sterf-schade).
function Twists.onDeath(battle: Battle, unit: Entity)
	if unit.CardId == "MiniMuffini" then
		-- Sterft er één, dan lopen de anderen in de buurt 2 seconden 15% sneller.
		for _, e in battle.Entities do
			if e.Alive and e.CardId == "MiniMuffini" and e.Side == unit.Side and Units.distance(e, unit) < 4 then
				e.TwistState.BoostUntil = battle.Clock + 2
			end
		end
	end
end

-- Schade die een troep krijgt, kan hier nog veranderen (bijvoorbeeld een schild).
local function damageTaken(_battle: Battle, _target: Entity, amount: number): number
	return amount
end

Units.Hooks.damageTaken = damageTaken

return Twists
