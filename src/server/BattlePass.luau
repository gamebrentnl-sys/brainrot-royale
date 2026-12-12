--!strict
-- Aura Pass (seizoenspas) op de server: XP geven, tiers bijhouden, beloningen geven, premium kopen.
-- Alle getallen staan in Shared/Season.luau. De client vraagt alleen ("pak tier 5 gratis") en de server
-- controleert alles zelf: de client kan liegen. Premium kopen met Robux zit in ShopServer (PassProduct).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Season = require(ReplicatedStorage.Shared.Season)
local Progress = require(script.Parent.Progress)

type ProfileData = Progression.ProfileData
type PassClaim = BattleTypes.PassClaim

local BattlePass = {}

local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary" }

----------------------------------------------------------------------------------------------------
-- Onderhoud
----------------------------------------------------------------------------------------------------

-- Zorgt dat de pas bij het huidige seizoen hoort. Nieuw seizoen = alles opnieuw: niet gepakte
-- beloningen vervallen en premium moet opnieuw gekocht worden. Skins en emotes houd je.
-- Geeft true als er iets veranderde (dan moet het profiel naar de speler).
function BattlePass.refresh(data: ProfileData, now: number): boolean
	local d = data :: any
	for _, key in { "PassFree", "PassPaid", "Skins", "EquippedSkins", "Emotes" } do
		if type(d[key]) ~= "table" then
			d[key] = {}
		end
	end
	for _, key in { "PassSeason", "PassXp" } do
		if type(d[key]) ~= "number" then
			d[key] = 0
		end
	end
	if type(d.PassBattleDay) ~= "number" then
		d.PassBattleDay = -1
	end
	if type(d.PassPremium) ~= "boolean" then
		d.PassPremium = false
	end

	local number = Season.number(now)
	if data.PassSeason ~= number then
		data.PassSeason = number
		data.PassXp = 0
		data.PassPremium = false
		data.PassFree = {}
		data.PassPaid = {}
		return true
	end
	return false
end

-- Telt XP op (na de laatste tier telt XP niet meer door, zo blijft de balk netjes vol).
function BattlePass.addXp(data: ProfileData, amount: number)
	local cap = Season.Tiers * Season.XpPerTier
	data.PassXp = math.min(cap, data.PassXp + math.max(0, math.floor(amount)))
end

-- Na een gevecht: XP voor de uitslag, kronen en het eerste gevecht van de dag (VIP: bonus).
-- Geeft het aantal XP dat je kreeg (voor het eindscherm).
function BattlePass.onBattle(data: ProfileData, result: string, crowns: number, vip: boolean, now: number): number
	BattlePass.refresh(data, now)
	local xp = if result == "win" then Season.Xp.Win elseif result == "draw" then Season.Xp.Draw else Season.Xp.Lose
	xp += crowns * Season.Xp.Crown
	local today = Progression.dayIndex(now)
	if data.PassBattleDay ~= today then
		data.PassBattleDay = today
		xp += Season.Xp.FirstBattle
	end
	if vip then
		xp = math.floor(xp * (1 + Season.Xp.VipBonus) + 0.5)
	end
	BattlePass.addXp(data, xp)
	return xp
end

----------------------------------------------------------------------------------------------------
-- Beloningen pakken
----------------------------------------------------------------------------------------------------

-- Kaarten van een zeldzaamheid uit jouw arena. Bestaat die zeldzaamheid daar nog niet, dan de laag eronder.
local function cardsOfRarity(arenaIndex: number, rarity: string): { Cards.Card }
	local pool = Progression.cardPool(arenaIndex)
	local start = table.find(RARITY_ORDER, rarity) or 1
	for i = start, 1, -1 do
		local list = {}
		for _, card in pool do
			if card.Rarity == RARITY_ORDER[i] then
				table.insert(list, card)
			end
		end
		if #list > 0 then
			return list
		end
	end
	return pool
end

local function giveCards(data: ProfileData, id: string, count: number)
	Progress.giveChest(data, { chest = "", gold = 0, gems = 0, cards = { { id = id, count = count } } })
end

-- Geeft de beloning van `track` ("Free" of "Premium") op `tier`.
-- Geeft (claim, kist, fout): bij een kist zit de inhoud in het tweede antwoord.
function BattlePass.claim(
	data: ProfileData,
	track: string,
	tier: number,
	now: number,
	rng: Random
): (PassClaim?, BattleTypes.ChestReward?, string?)
	BattlePass.refresh(data, now)
	if tier % 1 ~= 0 or tier < 1 or tier > Season.Tiers then
		return nil, nil, "Deze tier bestaat niet"
	end
	local isPremium = track == "Premium"
	if not isPremium and track ~= "Free" then
		return nil, nil, "Onbekende rij"
	end
	if isPremium and not data.PassPremium then
		return nil, nil, "Koop eerst Aura Pass Premium"
	end
	if tier > Season.tierFor(data.PassXp) then
		return nil, nil, "Deze tier heb je nog niet gehaald"
	end
	local claimed = if isPremium then data.PassPaid else data.PassFree
	local key = tostring(tier)
	if claimed[key] then
		return nil, nil, "Deze beloning heb je al"
	end
	local reward = (if isPremium then Season.Premium else Season.Free)[tier]
	if not reward then
		return nil, nil, "Deze tier bestaat niet"
	end
	-- Premium is altijd vast: nooit een kist of willekeurige kaarten (regels NL/BE).
	if isPremium and (reward.Kind == "Chest" or reward.Kind == "Cards") then
		return nil, nil, "Deze beloning bestaat niet"
	end

	local theme = Season.theme(data.PassSeason)
	local arena = Progression.arenaFor(data.Trophies).Index
	local claim: PassClaim = { track = track, tier = tier, kind = reward.Kind, amount = 0, id = "" }
	local chestReward: BattleTypes.ChestReward? = nil

	if reward.Kind == "Gold" then
		claim.amount = Progression.rewardAmount({ Kind = "Gold", Amount = reward.Amount }, arena)
		data.Gold += claim.amount
	elseif reward.Kind == "Gems" then
		claim.amount = reward.Amount or 0
		data.Gems += claim.amount
	elseif reward.Kind == "Chest" then
		local rolled = Progress.rollChest(reward.Chest or "Snack", arena, rng)
		Progress.giveChest(data, rolled)
		chestReward = rolled
		claim.id = rolled.chest
	elseif reward.Kind == "Cards" then
		local list = cardsOfRarity(arena, reward.Rarity or "Common")
		local card = list[rng:NextInteger(1, #list)]
		claim.id = card.Id
		claim.amount = reward.Amount or 1
		giveCards(data, card.Id, claim.amount)
	elseif reward.Kind == "Card" then
		local id = Season.featuredCard(theme, reward.Featured or "Rare")
		claim.id = id
		claim.amount = reward.Amount or 1
		giveCards(data, id, claim.amount)
	elseif reward.Kind == "Skin" then
		local skin = theme.Skins[reward.Index or 1]
		if skin then
			data.Skins[skin.Id] = true
			claim.id = skin.Id
		end
	elseif reward.Kind == "Emote" then
		local emote = theme.Emotes[reward.Index or 1]
		if emote then
			data.Emotes[emote.Id] = true
			claim.id = emote.Id
		end
	end
	claimed[key] = true
	return claim, chestReward, nil
end

----------------------------------------------------------------------------------------------------
-- Kopen met gems
----------------------------------------------------------------------------------------------------

function BattlePass.buyPremium(data: ProfileData, now: number): (boolean, string?)
	BattlePass.refresh(data, now)
	if data.PassPremium then
		return false, "Je hebt Aura Pass Premium al"
	end
	if data.Gems < Season.PremiumCost then
		return false, "Te weinig gems"
	end
	data.Gems -= Season.PremiumCost
	data.PassPremium = true
	return true, nil
end

-- Koop één tier met gems. Niet toegestaan waar betaalde willekeurige items verboden zijn (NL/BE):
-- de gratis rij bevat kisten, dus een gekochte tier zou een betaalde kist kunnen openen.
function BattlePass.buyTier(data: ProfileData, now: number, restricted: boolean): (boolean, string?)
	BattlePass.refresh(data, now)
	if restricted then
		return false, "Tiers kopen kan niet in jouw land"
	end
	if Season.tierFor(data.PassXp) >= Season.Tiers then
		return false, "Je hebt alle tiers al"
	end
	if data.Gems < Season.TierSkipCost then
		return false, "Te weinig gems"
	end
	data.Gems -= Season.TierSkipCost
	BattlePass.addXp(data, Season.XpPerTier)
	return true, nil
end

return BattlePass
