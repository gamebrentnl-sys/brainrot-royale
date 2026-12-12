--!strict
-- Seizoenspas (battle pass) op de server: XP geven, tiers bijhouden, beloningen geven, premium kopen.
-- Alle getallen staan in Shared/Season.luau. De client vraagt alleen ("pak tier 5 gratis") en de server
-- controleert alles zelf: de client kan liegen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Season = require(ReplicatedStorage.Shared.Season)
local Progress = require(script.Parent.Progress)

type ProfileData = Progression.ProfileData
type PassData = Progression.PassData
type PassClaim = BattleTypes.PassClaim

local BattlePass = {}

local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary" }

----------------------------------------------------------------------------------------------------
-- Onderhoud
----------------------------------------------------------------------------------------------------

-- Zorgt dat de pas bij het huidige seizoen en de huidige dag hoort. Nieuw seizoen = alles opnieuw
-- (niet gepakte beloningen vervallen, premium moet opnieuw gekocht worden).
-- Geeft true als er iets veranderde (dan moet het profiel naar de speler).
function BattlePass.refresh(data: ProfileData, now: number): boolean
	local changed = false
	local number = Season.number(now)
	local pass = data.Pass
	if type(pass) ~= "table" or pass.Season ~= number then
		data.Pass = Progression.emptyPass(number)
		pass = data.Pass
		changed = true
	end
	if type(data.Cosmetics) ~= "table" then
		data.Cosmetics = { Skins = {}, Emotes = {} }
	end
	data.Cosmetics.Skins = data.Cosmetics.Skins or {}
	data.Cosmetics.Emotes = data.Cosmetics.Emotes or {}

	local today = Progression.dayIndex(now)
	if pass.ChallengeDay ~= today then
		pass.ChallengeDay = today
		pass.ChallengeProgress = table.create(Season.ChallengesPerDay, 0)
		pass.ChallengeDone = 0
		changed = true
	end
	return changed
end

local function addXp(data: ProfileData, amount: number)
	-- Na de laatste tier telt XP niet meer door (zo blijft de balk netjes vol).
	local cap = Season.Tiers * Season.XpPerTier
	data.Pass.Xp = math.min(cap, data.Pass.Xp + math.max(0, math.floor(amount)))
end

-- Telt `amount` op bij elke uitdaging van vandaag die `stat` meet. Geeft de XP van uitdagingen die
-- daardoor klaar zijn.
local function progressStat(data: ProfileData, stat: string, amount: number): number
	if amount <= 0 then
		return 0
	end
	local pass = data.Pass
	local gained = 0
	for i, challenge in Season.challengesFor(pass.ChallengeDay) do
		if challenge.Stat == stat and not bit32.btest(pass.ChallengeDone, bit32.lshift(1, i - 1)) then
			local goal = Season.challengeGoal(challenge)
			pass.ChallengeProgress[i] = math.min(goal, (pass.ChallengeProgress[i] or 0) + amount)
			if pass.ChallengeProgress[i] >= goal then
				pass.ChallengeDone = bit32.bor(pass.ChallengeDone, bit32.lshift(1, i - 1))
				gained += challenge.Xp
			end
		end
	end
	addXp(data, gained)
	return gained
end

----------------------------------------------------------------------------------------------------
-- XP verdienen
----------------------------------------------------------------------------------------------------

-- Na een gevecht: XP voor de uitslag, kronen, het eerste gevecht van de dag en uitdagingen.
-- Geeft het totaal aan XP dat je kreeg.
function BattlePass.onBattle(
	data: ProfileData,
	result: string,
	crowns: number,
	plays: { [string]: number },
	now: number
): number
	BattlePass.refresh(data, now)
	local pass = data.Pass
	local xp = if result == "win" then Season.Xp.Win elseif result == "draw" then Season.Xp.Draw else Season.Xp.Lose
	xp += crowns * Season.Xp.Crown
	local today = Progression.dayIndex(now)
	if pass.BattleDay ~= today then
		pass.BattleDay = today
		xp += Season.Xp.FirstBattle
	end
	addXp(data, xp)

	local cardsPlayed, spells = 0, 0
	for id, n in plays do
		local card = Cards.get(id)
		if card then
			cardsPlayed += n
			if card.Spell then
				spells += n
			end
		end
	end
	xp += progressStat(data, "Battles", 1)
	xp += progressStat(data, "Crowns", crowns)
	xp += progressStat(data, "Cards", cardsPlayed)
	xp += progressStat(data, "Spells", spells)
	if result == "win" then
		xp += progressStat(data, "Wins", 1)
		if crowns >= 3 then
			xp += progressStat(data, "ThreeCrowns", 1)
		end
	end
	return xp
end

-- Speeltijd (elke seconde vanuit Main). Geeft true als het profiel naar de speler moet
-- (nieuwe dag, nieuw seizoen of een uitdaging klaar).
function BattlePass.addPlaytime(data: ProfileData, seconds: number, now: number): boolean
	local changed = BattlePass.refresh(data, now)
	if progressStat(data, "Minutes", seconds) > 0 then
		changed = true
	end
	return changed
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
-- Geeft (claim, kist) terug: bij een kist zit de inhoud in het tweede antwoord.
function BattlePass.claim(
	data: ProfileData,
	track: string,
	tier: number,
	now: number,
	rng: Random
): (PassClaim?, BattleTypes.ChestReward?, string?)
	BattlePass.refresh(data, now)
	local pass = data.Pass
	if tier % 1 ~= 0 or tier < 1 or tier > Season.Tiers then
		return nil, nil, "Deze tier bestaat niet"
	end
	local isPremium = track == "Premium"
	if not isPremium and track ~= "Free" then
		return nil, nil, "Onbekende track"
	end
	if isPremium and not pass.Premium then
		return nil, nil, "Koop eerst de premium pas"
	end
	local reached = Season.tierFor(pass.Xp)
	if tier > reached then
		return nil, nil, "Deze tier heb je nog niet gehaald"
	end
	local mask = if isPremium then pass.PremiumClaimed else pass.FreeClaimed
	if Season.isClaimed(mask, tier) then
		return nil, nil, "Deze beloning heb je al"
	end
	local reward = (if isPremium then Season.Premium else Season.Free)[tier]
	if not reward then
		return nil, nil, "Deze tier bestaat niet"
	end

	local theme = Season.theme(pass.Season)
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
		if isPremium then
			-- Nooit: betaalde kisten zijn niet toegestaan (zie Season.luau).
			return nil, nil, "Deze beloning bestaat niet"
		end
		local rolled = Progress.rollChest(reward.Chest or "Snack", arena, rng)
		Progress.giveChest(data, rolled)
		chestReward = rolled
		claim.id = rolled.chest
	elseif reward.Kind == "Cards" then
		if isPremium then
			return nil, nil, "Deze beloning bestaat niet"
		end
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
			data.Cosmetics.Skins[skin.Id] = true
			claim.id = skin.Id
		end
	elseif reward.Kind == "Emote" then
		local emote = theme.Emotes[reward.Index or 1]
		if emote then
			data.Cosmetics.Emotes[emote.Id] = true
			claim.id = emote.Id
		end
	end

	if isPremium then
		pass.PremiumClaimed = Season.markClaimed(pass.PremiumClaimed, tier)
	else
		pass.FreeClaimed = Season.markClaimed(pass.FreeClaimed, tier)
	end
	return claim, chestReward, nil
end

----------------------------------------------------------------------------------------------------
-- Kopen met gems
----------------------------------------------------------------------------------------------------

function BattlePass.buyPremium(data: ProfileData, now: number): (boolean, string?)
	BattlePass.refresh(data, now)
	if data.Pass.Premium then
		return false, "Je hebt de premium pas al"
	end
	if data.Gems < Season.PremiumCost then
		return false, "Te weinig gems"
	end
	data.Gems -= Season.PremiumCost
	data.Pass.Premium = true
	return true, nil
end

-- Koop één tier met gems. Niet toegestaan waar betaalde willekeurige items verboden zijn (NL/BE):
-- de gratis track bevat kisten, dus een gekochte tier zou een betaalde kist kunnen openen.
function BattlePass.buyTier(data: ProfileData, now: number, restricted: boolean): (boolean, string?)
	BattlePass.refresh(data, now)
	if restricted then
		return false, "Tiers kopen kan niet in jouw land"
	end
	local tier = Season.tierFor(data.Pass.Xp)
	if tier >= Season.Tiers then
		return false, "Je hebt alle tiers al"
	end
	if data.Gems < Season.TierSkipCost then
		return false, "Te weinig gems"
	end
	data.Gems -= Season.TierSkipCost
	addXp(data, Season.XpPerTier)
	return true, nil
end

return BattlePass
