--!strict
-- Spelregels buiten het gevecht, uitgevoerd op het profiel van een speler:
-- trofeeën, kisten, kaarten, upgrades en het deck. De getallen staan in Shared/Progression.
-- Alles hier draait op de server; de client vraagt alleen ("open deze kist") en krijgt het resultaat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Emotes = require(ReplicatedStorage.Shared.Emotes)
local Challenges = require(ReplicatedStorage.Shared.Challenges)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ServerTypes = require(script.Parent.ServerTypes)

type ProfileData = Progression.ProfileData
type ChestReward = BattleTypes.ChestReward

local Progress = {}

local RARITIES = { "Common", "Rare", "Epic", "Legendary" }

----------------------------------------------------------------------------------------------------
-- Onderhoud: oude of kapotte profielen repareren, gratis kisten bijvullen
----------------------------------------------------------------------------------------------------

-- Zorgt dat het deck uit 8 verschillende kaarten bestaat die je hebt (kaarten kunnen uit het spel verdwijnen).
local function fixDeck(data: ProfileData)
	local seen: { [string]: boolean } = {}
	local deck: { string } = {}
	for _, id in data.Deck do
		if #deck < 8 and Cards.get(id) and data.Cards[id] and not seen[id] then
			seen[id] = true
			table.insert(deck, id)
		end
	end
	local fillers = table.clone(GameConfig.StarterDeck)
	for id in data.Cards do
		table.insert(fillers, id)
	end
	for _, id in fillers do
		if #deck >= 8 then
			break
		end
		if Cards.get(id) and not seen[id] then
			seen[id] = true
			data.Cards[id] = data.Cards[id] or { Level = 1, Count = 0 }
			table.insert(deck, id)
		end
	end
	data.Deck = deck
end

-- Emote-deck: precies 8 verschillende emotes die je hebt; aanvullen met de standaard set.
local function fixEmoteDeck(data: ProfileData)
	local deck: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(id: unknown)
		if #deck < Emotes.DeckSize and type(id) == "string" and not seen[id] and Emotes.isOwned(id, data.Emotes) then
			seen[id] = true
			table.insert(deck, id)
		end
	end
	if type(data.EmoteDeck) == "table" then
		for _, id in data.EmoteDeck do
			add(id)
		end
	end
	for _, id in Emotes.defaultDeck() do
		add(id)
	end
	data.EmoteDeck = deck
end

function Progress.refresh(data: ProfileData, now: number)
	-- Oudere profielen: nieuwe velden aanvullen (Reconcile doet dit ook, dit is extra veilig).
	if type(data.Settings) ~= "table" then
		data.Settings = Progression.defaultSettings()
	end
	if type(data.History) ~= "table" then
		data.History = {}
	end
	if type(data.CardPlays) ~= "table" then
		data.CardPlays = {}
	end
	if type(data.Emotes) ~= "table" then
		data.Emotes = {}
	end
	fixEmoteDeck(data)
	if type(data.Challenges) ~= "table" then
		data.Challenges = Challenges.empty()
	end
	if type(data.RoadClaimed) ~= "table" then
		data.RoadClaimed = {}
	end
	-- Wie al gevechten heeft gespeeld (van voor de speluitleg bestond), hoeft de uitleg niet meer.
	if type(data.TutorialDone) ~= "boolean" or (not data.TutorialDone and data.Battles > 0) then
		data.TutorialDone = data.Battles > 0
	end
	-- Startkaarten heb je altijd.
	for _, id in GameConfig.StarterDeck do
		if Cards.get(id) and not data.Cards[id] then
			data.Cards[id] = { Level = 1, Count = 0 }
		end
	end
	fixDeck(data)
	while #data.Chests < Progression.ChestSlots do
		table.insert(data.Chests, { Kind = "", Arena = 1, UnlockAt = 0 })
	end

	-- Gratis kist: elke paar uur één, maximaal een paar opsparen.
	local interval = Progression.scaled(Progression.FreeChestInterval)
	if data.FreeChests >= Progression.MaxFreeChests then
		data.FreeChestAt = now + interval
	else
		if data.FreeChestAt <= 0 then
			data.FreeChestAt = now + interval
		end
		while data.FreeChests < Progression.MaxFreeChests and now >= data.FreeChestAt do
			data.FreeChests += 1
			data.FreeChestAt += interval
		end
		if data.FreeChests >= Progression.MaxFreeChests then
			data.FreeChestAt = now + interval
		end
	end

	Progress.rollPlayDay(data, now)
	Progress.rollChallenges(data, now)

	-- Kroonkist: na de wachttijd begin je weer bij 0 kronen.
	if data.CrownChestAt > 0 and now >= data.CrownChestAt then
		data.CrownChestAt = 0
		data.CrownCount = 0
	end
end

----------------------------------------------------------------------------------------------------
-- Gevecht
----------------------------------------------------------------------------------------------------

-- Deck, levels en torenlevel van de speler voor een gevecht.
function Progress.playerSetup(data: ProfileData): ServerTypes.SideSetup
	local levels: { [string]: number } = {}
	local total = 0
	for _, id in data.Deck do
		local entry = data.Cards[id]
		local level = if entry then entry.Level else 1
		levels[id] = level
		total += level
	end
	return {
		Deck = table.clone(data.Deck),
		Levels = levels,
		BaseLevel = math.max(1, math.floor(total / math.max(1, #data.Deck) + 0.5)),
		TowerLevel = data.KingLevel,
	}
end

-- Een bot op jouw niveau: 8 kaarten uit jouw arena (met minstens één spreuk), op jouw gemiddelde level.
function Progress.botSetup(data: ProfileData, rng: Random): ServerTypes.SideSetup
	local mine = Progress.playerSetup(data)
	local arena = Progression.arenaFor(data.Trophies)
	local pool = Progression.cardPool(arena.Index)
	local spells, troops = {}, {}
	for _, card in pool do
		table.insert(if card.Spell then spells else troops, card.Id)
	end
	local deck: { string } = {}
	local function take(list: { string })
		if #list > 0 then
			table.insert(deck, table.remove(list, rng:NextInteger(1, #list)) :: string)
		end
	end
	take(spells)
	while #deck < 8 and #troops > 0 and #deck < 6 do
		take(troops)
	end
	local rest = table.clone(troops)
	for _, id in spells do
		table.insert(rest, id)
	end
	while #deck < 8 and #rest > 0 do
		take(rest)
	end
	-- Te weinig kaarten in het spel? Vul aan met het startdeck.
	for _, id in GameConfig.StarterDeck do
		if #deck >= 8 then
			break
		end
		if not table.find(deck, id) then
			table.insert(deck, id)
		end
	end
	return { Deck = deck, Levels = {}, BaseLevel = mine.BaseLevel, TowerLevel = data.KingLevel }
end

local function grantCards(data: ProfileData, id: string, count: number)
	local entry = data.Cards[id]
	if entry then
		entry.Count += count
	else
		-- Nieuwe kaart: de eerste is de kaart zelf, de rest telt mee voor upgrades.
		data.Cards[id] = { Level = 1, Count = math.max(0, count - 1) }
		data.NewCards[id] = true
	end
end
Progress.grantCards = grantCards

-- Verwerkt de uitslag: trofeeën, goud, kroonkist, een kist uit de vaste volgorde en een nieuwe arena.
function Progress.battleResult(
	data: ProfileData,
	result: string,
	crowns: number,
	now: number
): BattleTypes.BattleRewards
	Progress.refresh(data, now)
	local before = data.Trophies
	local beforeArena = Progression.arenaFor(before)
	local rewards: BattleTypes.BattleRewards = {
		trophyChange = 0,
		trophies = before,
		gold = 0,
		chest = "",
		chestsFull = false,
		newArena = 0,
		newCards = {},
	}

	data.Battles += 1
	if result == "win" then
		data.Wins += 1
		data.Trophies += Progression.Trophies.Win
		if crowns >= 3 then
			data.ThreeCrowns += 1
		end
		rewards.gold = Progression.winGold(beforeArena.Index)
		data.Gold += rewards.gold

		-- Kist uit de vaste volgorde in de eerste lege plek.
		for _, slot in data.Chests do
			if slot.Kind == "" then
				local kind = Progression.ChestCycle[data.ChestCycle] or "Snack"
				slot.Kind = kind
				slot.Arena = beforeArena.Index
				slot.UnlockAt = 0
				data.ChestCycle = data.ChestCycle % #Progression.ChestCycle + 1
				rewards.chest = kind
				break
			end
		end
		rewards.chestsFull = rewards.chest == ""
	elseif result == "lose" then
		data.Losses += 1
		local floor = if Progression.Trophies.KeepArenaFloor then beforeArena.Trophies else 0
		data.Trophies = math.max(floor, data.Trophies - Progression.Trophies.Lose)
	else
		data.Draws += 1
	end

	-- Kronen voor de kroonkist (ook bij verlies).
	if data.CrownChestAt == 0 then
		data.CrownCount = math.min(Progression.CrownsForChest, data.CrownCount + crowns)
	end

	data.BestTrophies = math.max(data.BestTrophies, data.Trophies)
	rewards.trophyChange = data.Trophies - before
	rewards.trophies = data.Trophies

	-- Nieuwe arena voor het eerst gehaald: je krijgt meteen één van elke nieuwe kaart.
	local arena = Progression.arenaFor(data.Trophies)
	if arena.Index > data.ArenaReached then
		for index = data.ArenaReached + 1, arena.Index do
			for _, card in Progression.cardsOfArena(index) do
				grantCards(data, card.Id, 1)
				table.insert(rewards.newCards, card.Id)
			end
		end
		data.ArenaReached = arena.Index
		rewards.newArena = arena.Index
	end
	return rewards
end

----------------------------------------------------------------------------------------------------
-- Geschiedenis, instellingen en profiel
----------------------------------------------------------------------------------------------------

-- Zet een gevecht bovenaan je geschiedenis en telt je gespeelde kaarten op (voor je favoriete kaart).
function Progress.recordBattle(data: ProfileData, entry: Progression.HistoryEntry, plays: { [string]: number })
	table.insert(data.History, 1, entry)
	while #data.History > Progression.HistorySize do
		table.remove(data.History)
	end
	for id, n in plays do
		if Cards.get(id) then
			data.CardPlays[id] = (data.CardPlays[id] or 0) + n
		end
	end
end

-- Neemt instellingen van de client over, maar alleen bekende velden met geldige waarden.
function Progress.setSettings(data: ProfileData, incoming: unknown): boolean
	if type(incoming) ~= "table" then
		return false
	end
	local t = incoming :: { [any]: any }
	local settings = data.Settings
	for _, key in { "Music", "Sfx", "Ui" } do
		local v = t[key]
		if type(v) == "number" and v == v then
			(settings :: any)[key] = math.clamp(math.floor(v * 100 + 0.5) / 100, 0, 1)
		end
	end
	for _, key in { "Muted", "Shake" } do
		local v = t[key]
		if type(v) == "boolean" then
			(settings :: any)[key] = v
		end
	end
	return true
end

-- Wat anderen van een profiel mogen zien.
function Progress.publicProfile(data: ProfileData, userId: number, name: string): Progression.PublicProfile
	local favorite, count = Progression.favoriteCard(data)
	local levels: { [string]: number } = {}
	for _, id in data.Deck do
		local entry = data.Cards[id]
		levels[id] = if entry then entry.Level else 1
	end
	return {
		UserId = userId,
		Name = name,
		KingLevel = data.KingLevel,
		Trophies = data.Trophies,
		BestTrophies = data.BestTrophies,
		Wins = data.Wins,
		Losses = data.Losses,
		Draws = data.Draws,
		ThreeCrowns = data.ThreeCrowns,
		Battles = data.Battles,
		Favorite = favorite,
		FavoriteCount = count,
		Deck = table.clone(data.Deck),
		CardLevels = levels,
	}
end

----------------------------------------------------------------------------------------------------
-- Kisten
----------------------------------------------------------------------------------------------------

-- Verdeelt `total` kaarten over maximaal `stacks` verschillende kaarten uit `list`.
local function splitInto(
	out: { { id: string, count: number } },
	list: { Cards.Card },
	total: number,
	stacks: number,
	rng: Random
)
	if total <= 0 or #list == 0 then
		return
	end
	local pool = table.clone(list)
	local picks: { string } = {}
	for _ = 1, math.min(stacks, #pool, total) do
		local card = table.remove(pool, rng:NextInteger(1, #pool)) :: Cards.Card
		table.insert(picks, card.Id)
	end
	-- Willekeurige verdeling, iedereen krijgt er minstens één.
	local weights: { number } = {}
	local sum = 0
	for i = 1, #picks do
		weights[i] = rng:NextNumber(0.5, 1.5)
		sum += weights[i]
	end
	local left = total - #picks
	local counts: { number } = {}
	local given = 0
	for i = 1, #picks do
		counts[i] = 1 + math.floor(left * weights[i] / sum)
		given += counts[i]
	end
	counts[1] += total - given
	for i, id in picks do
		table.insert(out, { id = id, count = counts[i] })
	end
end

-- Rolt de inhoud van een kist (zonder hem al te geven).
function Progress.rollChest(kindId: string, arenaIndex: number, rng: Random): ChestReward
	local kind = Progression.Chests[kindId] or Progression.Chests.Snack
	local total = Progression.chestCards(kind, arenaIndex)
	local goldMin, goldMax = Progression.chestGold(kind, arenaIndex)

	local byRarity: { [string]: { Cards.Card } } = { Common = {}, Rare = {}, Epic = {}, Legendary = {} }
	for _, card in Progression.cardPool(arenaIndex) do
		table.insert(byRarity[card.Rarity], card)
	end

	local function roll(rate: number): number
		local exact = total * rate
		local whole = math.floor(exact)
		if rng:NextNumber() < exact - whole then
			whole += 1
		end
		return whole
	end
	local counts: { [string]: number } = {
		Legendary = roll(kind.LegendaryRate),
		Epic = math.max(kind.MinEpics or 0, roll(kind.EpicRate)),
		Rare = roll(kind.RareRate),
	}
	-- Zeldzaamheden die in deze arena nog niet bestaan schuiven door naar de laag eronder.
	for i = #RARITIES, 2, -1 do
		local rarity = RARITIES[i]
		if #byRarity[rarity] == 0 and (counts[rarity] or 0) > 0 then
			local lower = RARITIES[i - 1]
			counts[lower] = (counts[lower] or 0) + (counts[rarity] or 0)
			counts[rarity] = 0
		end
	end
	counts.Legendary = math.min(counts.Legendary, 1)
	local special = counts.Rare + counts.Epic + counts.Legendary
	counts.Common = math.max(0, total - special)

	local cards: { { id: string, count: number } } = {}
	splitInto(cards, byRarity.Common, counts.Common, kind.Stacks, rng)
	splitInto(cards, byRarity.Rare, counts.Rare, math.max(1, kind.Stacks - 1), rng)
	splitInto(cards, byRarity.Epic, counts.Epic, if counts.Epic >= 4 then 2 else 1, rng)
	splitInto(cards, byRarity.Legendary, counts.Legendary, 1, rng)

	local gems = 0
	local gemRange = kind.Gems
	if gemRange then
		gems = rng:NextInteger(gemRange[1], gemRange[2])
	end
	return {
		chest = kind.Id,
		gold = rng:NextInteger(goldMin, goldMax),
		gems = gems,
		cards = cards,
	}
end

-- Speluitleg klaar (of overgeslagen): eenmalig een kist. Geeft nil als je de uitleg al eerder deed.
function Progress.finishTutorial(data: ProfileData, rng: Random): ChestReward?
	if data.TutorialDone then
		return nil
	end
	data.TutorialDone = true
	local reward = Progress.rollChest(GameConfig.Tutorial.RewardChest, 1, rng)
	Progress.giveChest(data, reward)
	return reward
end

function Progress.giveChest(data: ProfileData, reward: ChestReward)
	data.Gold += reward.gold
	data.Gems += reward.gems
	for _, stack in reward.cards do
		grantCards(data, stack.id, stack.count)
	end
end

-- Start het openen (aftellen) van een kist. Er kan er maar één tegelijk aftellen.
function Progress.startUnlock(data: ProfileData, slotIndex: number, now: number): (boolean, string?)
	local slot = data.Chests[slotIndex]
	if not slot or slot.Kind == "" then
		return false, "Daar staat geen kist"
	end
	if slot.UnlockAt > 0 then
		return false, "Deze kist gaat al open"
	end
	for _, other in data.Chests do
		if other.Kind ~= "" and other.UnlockAt > now then
			return false, "Er gaat al een kist open"
		end
	end
	local kind = Progression.Chests[slot.Kind] or Progression.Chests.Snack
	slot.UnlockAt = now + Progression.scaled(kind.UnlockTime)
	return true, nil
end

-- Hoeveel gems het kost om deze kist nu meteen te openen (0 = hij is al klaar).
function Progress.openCost(slot: Progression.ChestSlot, now: number): number
	if slot.UnlockAt > 0 and now >= slot.UnlockAt then
		return 0
	end
	local kind = Progression.Chests[slot.Kind] or Progression.Chests.Snack
	local left = if slot.UnlockAt > 0 then slot.UnlockAt - now else Progression.scaled(kind.UnlockTime)
	-- Zet een emote op plek `slotIndex` van je emote-deck (staat hij er al in, dan wisselen ze).
	function Progress.setEmote(data: ProfileData, slotIndex: number, emoteId: string): (boolean, string?)
		if slotIndex < 1 or slotIndex > Emotes.DeckSize or slotIndex % 1 ~= 0 then
			return false, "Ongeldige plek"
		end
		if not Emotes.isOwned(emoteId, data.Emotes) then
			return false, "Die emote heb je nog niet"
		end
		local existing = table.find(data.EmoteDeck, emoteId)
		if existing then
			data.EmoteDeck[existing], data.EmoteDeck[slotIndex] = data.EmoteDeck[slotIndex], data.EmoteDeck[existing]
		else
			data.EmoteDeck[slotIndex] = emoteId
		end
		return true, nil
	end

	-- Koopt een winkel-emote met gems.
	function Progress.buyEmote(data: ProfileData, emoteId: string): (boolean, string?)
		local emote = Emotes.get(emoteId)
		if not emote or emote.Source ~= "Winkel" then
			return false, "Deze emote is niet te koop"
		end
		if data.Emotes[emoteId] then
			return false, "Die emote heb je al"
		end
		if data.Gems < emote.Price then
			return false, "Te weinig gems"
		end
		data.Gems -= emote.Price
		data.Emotes[emoteId] = true
		return true, nil
	end

	return Progression.gemsToOpen(left)
end

-- Opent een kist uit een plek: gratis als hij klaar is, anders voor gems.
function Progress.openSlot(data: ProfileData, slotIndex: number, now: number, rng: Random): (ChestReward?, string?)
	local slot = data.Chests[slotIndex]
	if not slot or slot.Kind == "" then
		return nil, "Daar staat geen kist"
	end
	local cost = Progress.openCost(slot, now)
	if cost > data.Gems then
		return nil, "Te weinig gems"
	end
	data.Gems -= cost
	Progress.trackChallenge(data, "Chest", 1)
	local reward = Progress.rollChest(slot.Kind, slot.Arena, rng)
	Progress.giveChest(data, reward)
	slot.Kind = ""
	slot.UnlockAt = 0
	return reward, nil
end

function Progress.claimFree(data: ProfileData, now: number, rng: Random): (ChestReward?, string?)
	Progress.refresh(data, now)
	if data.FreeChests <= 0 then
		return nil, "De gratis kist is nog niet klaar"
	end
	data.FreeChests -= 1
	if data.FreeChests == Progression.MaxFreeChests - 1 then
		data.FreeChestAt = now + Progression.scaled(Progression.FreeChestInterval)
	end
	Progress.trackChallenge(data, "Chest", 1)
	local reward = Progress.rollChest("Free", Progression.arenaFor(data.Trophies).Index, rng)
	Progress.giveChest(data, reward)
	return reward, nil
end

function Progress.claimCrown(data: ProfileData, now: number, rng: Random): (ChestReward?, string?)
	Progress.refresh(data, now)
	if data.CrownChestAt > 0 or data.CrownCount < Progression.CrownsForChest then
		return nil, `Verzamel eerst {Progression.CrownsForChest} kronen`
	end
	data.CrownCount = 0
	data.CrownChestAt = now + Progression.scaled(Progression.CrownChestCooldown)
	Progress.trackChallenge(data, "Chest", 1)
	local reward = Progress.rollChest("Crown", Progression.arenaFor(data.Trophies).Index, rng)
	Progress.giveChest(data, reward)
	return reward, nil
end

----------------------------------------------------------------------------------------------------
-- Dagelijkse beloning en speeltijd-cadeaus
-- De server bepaalt de tijd (os.time); wat de klok van de speler zegt telt niet.
----------------------------------------------------------------------------------------------------

type RewardResult = BattleTypes.RewardResult

-- Kaarten van één zeldzaamheid uit alle arena's die je al gehaald hebt (geen kist eromheen).
-- Bestaat die zeldzaamheid daar nog niet, dan wordt het de eerstvolgende lagere.
local function rollCards(rarity: string, amount: number, arenaIndex: number, rng: Random): ChestReward
	local pool = Progression.cardPool(arenaIndex)
	local start = table.find(RARITIES, rarity) or 1
	local list: { Cards.Card } = {}
	for r = start, 1, -1 do
		for _, card in pool do
			if card.Rarity == RARITIES[r] then
				table.insert(list, card)
			end
		end
		if #list > 0 then
			break
		end
	end
	local cards: { { id: string, count: number } } = {}
	-- Gewone kaarten over 2 soorten verdelen, de rest is één kaart.
	splitInto(cards, list, amount, if start == 1 then 2 else 1, rng)
	local chest = if start >= 3 then "Magic" elseif start == 2 then "Golden" else "Snack"
	return { chest = chest, gold = 0, gems = 0, cards = cards, title = "Trofee-beloning" }
end

-- Geeft een beloning uit Progression (goud, gems, kaarten of een kist die meteen opengaat).
local function giveReward(
	data: ProfileData,
	reward: Progression.Reward,
	source: string,
	index: number,
	rng: Random
): RewardResult
	local arena = Progression.arenaFor(data.Trophies).Index
	local result: RewardResult = { source = source, index = index, kind = reward.Kind, amount = 0 }
	if reward.Kind == "Cards" then
		local best = Progression.arenaFor(data.BestTrophies).Index
		local chest = rollCards(reward.Rarity or "Common", reward.Amount or 1, math.max(arena, best), rng)
		Progress.giveChest(data, chest)
		result.chest = chest
		result.amount = reward.Amount or 1
	elseif reward.Kind == "Chest" then
		local chest = Progress.rollChest(reward.Chest or "Snack", arena, rng)
		Progress.giveChest(data, chest)
		result.chest = chest
	elseif reward.Kind == "Gems" then
		result.amount = Progression.rewardAmount(reward, arena)
		data.Gems += result.amount
	else
		result.amount = Progression.rewardAmount(reward, arena)
		data.Gold += result.amount
	end
	return result
end

-- Nieuwe dag? Dan begint je speeltijd weer bij 0. Geeft true als er iets veranderde.
function Progress.rollPlayDay(data: ProfileData, now: number): boolean
	local today = Progression.dayIndex(now)
	if data.PlayDay ~= today then
		data.PlayDay = today
		data.PlaySeconds = 0
		data.PlayClaimed = 0
		return true
	end
	return false
end

-- Kan de dagelijkse beloning vandaag nog gepakt worden?
function Progress.dailyReady(data: ProfileData, now: number): boolean
	-- "~=" en niet "<": een profiel uit Studio (waar dagen korter zijn) mag nooit vastlopen.
	return data.DailyDay ~= Progression.dayIndex(now)
end

function Progress.claimDaily(data: ProfileData, now: number, rng: Random): (RewardResult?, string?)
	if not Progress.dailyReady(data, now) then
		return nil, "Je hebt de beloning van vandaag al. Kom morgen terug!"
	end
	local index = Progression.dailySlot(data.DailyStep)
	data.DailyDay = Progression.dayIndex(now)
	data.DailyStep += 1
	return giveReward(data, Progression.DailyRewards[index], "Daily", index, rng), nil
end

-- Telt speeltijd op (de server roept dit elke seconde aan voor iedereen die online is).
-- Geeft true als er net een cadeau klaar kwam of een nieuwe dag begon (dan moet het profiel naar de speler).
function Progress.addPlaytime(data: ProfileData, seconds: number, now: number): boolean
	local changed = Progress.rollPlayDay(data, now)
	local before = data.PlaySeconds
	-- Na het laatste cadeau hoeft er niet verder geteld te worden.
	local cap = Progression.giftSeconds(#Progression.PlaytimeGifts)
	data.PlaySeconds = math.min(cap, before + seconds)
	for i = 1, #Progression.PlaytimeGifts do
		local need = Progression.giftSeconds(i)
		if before < need and data.PlaySeconds >= need then
			changed = true
		end
	end
	return changed
end

-- Hoeveel cadeaus er nu klaarliggen om te pakken.
function Progress.giftsReady(data: ProfileData): number
	local ready = 0
	for i = data.PlayClaimed + 1, #Progression.PlaytimeGifts do
		if data.PlaySeconds >= Progression.giftSeconds(i) then
			ready += 1
		end
	end
	return ready
end

function Progress.claimGift(data: ProfileData, now: number, rng: Random): (RewardResult?, string?)
	Progress.rollPlayDay(data, now)
	local index = data.PlayClaimed + 1
	local gift = Progression.PlaytimeGifts[index]
	if not gift then
		return nil, "Je hebt alle cadeaus van vandaag al. Morgen zijn er nieuwe!"
	end
	if data.PlaySeconds < Progression.giftSeconds(index) then
		return nil, "Dit cadeau is nog niet klaar"
	end
	data.PlayClaimed = index
	return giveReward(data, gift.Reward, "Gift", index, rng), nil
end

-- Trofeeënweg: pak mijlpaal `index` (als je hoogste trofeeën hoog genoeg zijn en je hem nog niet had).
function Progress.claimRoad(data: ProfileData, index: number, rng: Random): (RewardResult?, string?)
	local milestone = Progression.TrophyRoad[index]
	if not milestone then
		return nil, "Die beloning bestaat niet"
	end
	local key = Progression.roadKey(index)
	if data.RoadClaimed[key] then
		return nil, "Die beloning heb je al"
	end
	if data.BestTrophies < milestone.Trophies then
		return nil, `Haal eerst {milestone.Trophies} trofeeën`
	end
	data.RoadClaimed[key] = true
	return giveReward(data, milestone.Reward, "Road", index, rng), nil
end

----------------------------------------------------------------------------------------------------
-- Dagelijkse en wekelijkse challenges (lijst en beloningen: Shared/Challenges)
----------------------------------------------------------------------------------------------------

local challengeRng = Random.new()

-- Nieuwe dag of week? Dan komen er nieuwe challenges. Geeft true als er iets veranderde.
-- "~=" en niet "<": een profiel uit Studio (waar dagen korter zijn) mag nooit vastlopen.
function Progress.rollChallenges(data: ProfileData, now: number): boolean
	local state = data.Challenges
	local day = Progression.dayIndex(now)
	local week = Challenges.weekIndex(day)
	local changed = false
	local function ids(list: { Challenges.Slot }): { [string]: boolean }
		local set = {}
		for _, slot in list do
			set[slot.Id] = true
		end
		return set
	end
	if state.Day ~= day or #state.Daily == 0 then
		state.Daily = Challenges.pick(data.Cards, challengeRng, ids(state.Daily))
		state.Day = day
		changed = true
	end
	if state.Week ~= week or #state.Weekly == 0 then
		state.Weekly = Challenges.pick(data.Cards, challengeRng, ids(state.Weekly))
		state.Week = week
		changed = true
	end
	return changed
end

-- Telt `amount` op bij elke actieve challenge die `stat` meet. Geeft de teksten van net voltooide challenges.
function Progress.trackChallenge(data: ProfileData, stat: string, amount: number): { string }
	local done: { string } = {}
	if amount <= 0 or type(data.Challenges) ~= "table" then
		return done
	end
	for _, kind in { "Daily", "Weekly" } do
		local list: { Challenges.Slot } = (data.Challenges :: any)[kind]
		for _, slot in list do
			local def = Challenges.get(slot.Id)
			if def and slot.Id == stat and not slot.Claimed then
				local target = Challenges.target(def, kind)
				local before = slot.Progress
				slot.Progress = math.min(target, before + amount)
				if before < target and slot.Progress >= target then
					table.insert(done, Challenges.describe(def, kind))
				end
			end
		end
	end
	return done
end

-- Verwerkt een gevecht voor de challenges. Geeft de teksten van net voltooide challenges.
function Progress.challengeBattle(data: ProfileData, info: Challenges.BattleInfo): { string }
	local done: { string } = {}
	for stat, amount in Challenges.battleStats(info) do
		for _, line in Progress.trackChallenge(data, stat, amount) do
			table.insert(done, line)
		end
	end
	return done
end

-- Pakt de beloning van een voltooide challenge: goud, gems en (wekelijks) een kist die meteen opengaat.
function Progress.claimChallenge(
	data: ProfileData,
	kind: string,
	index: number,
	now: number,
	rng: Random
): (RewardResult?, string?)
	if kind ~= "Daily" and kind ~= "Weekly" then
		return nil, "Onbekende challenge"
	end
	Progress.rollChallenges(data, now)
	local list: { Challenges.Slot } = (data.Challenges :: any)[kind]
	local slot = list[index]
	local def = if slot then Challenges.get(slot.Id) else nil
	if not slot or not def then
		return nil, "Deze challenge bestaat niet meer"
	end
	if slot.Claimed then
		return nil, "Deze beloning heb je al"
	end
	if slot.Progress < Challenges.target(def, kind) then
		return nil, "Deze challenge is nog niet klaar"
	end
	slot.Claimed = true
	local reward = Challenges.reward(def, kind)
	data.Gold += reward.Gold
	data.Gems += reward.Gems
	local result: RewardResult = {
		source = "Challenge",
		index = index,
		kind = kind,
		amount = reward.Gold,
		gold = reward.Gold,
		gems = reward.Gems,
	}
	if reward.Chest then
		local chest = Progress.rollChest(reward.Chest, Progression.arenaFor(data.Trophies).Index, rng)
		Progress.giveChest(data, chest)
		result.chest = chest
	end
	return result, nil
end

----------------------------------------------------------------------------------------------------
-- Kaarten en deck
----------------------------------------------------------------------------------------------------

function Progress.upgrade(data: ProfileData, cardId: string): (boolean, string?)
	local card = Cards.get(cardId)
	local entry = data.Cards[cardId]
	if not card or not entry then
		return false, "Die kaart heb je nog niet"
	end
	if entry.Level >= Progression.MaxLevel then
		return false, "Deze kaart is al op het hoogste level"
	end
	local copies = Progression.copiesNeeded(card.Rarity, entry.Level) or math.huge
	local gold = Progression.goldNeeded(entry.Level) or math.huge
	if entry.Count < copies then
		return false, "Je hebt nog niet genoeg kaarten"
	end
	if data.Gold < gold then
		return false, "Te weinig goud"
	end
	data.Gold -= gold
	entry.Count -= copies
	Progress.trackChallenge(data, "Upgrade", 1)
	local xp = Progression.XpForUpgrade[entry.Level] or 0
	entry.Level += 1

	-- Koningslevel: ervaring van upgrades.
	data.Xp += xp
	while data.KingLevel <= #Progression.KingXp and data.Xp >= Progression.KingXp[data.KingLevel] do
		data.Xp -= Progression.KingXp[data.KingLevel]
		data.KingLevel += 1
	end
	return true, nil
end

-- Zet een kaart op een plek in je deck. Zit hij al in je deck, dan ruilen de twee van plek.
-- Favoriete kaart kiezen (te zien op je profiel). "" = weer de meest gespeelde kaart.
function Progress.setFavorite(data: ProfileData, cardId: string): (boolean, string?)
	if cardId ~= "" and not data.Cards[cardId] then
		return false, "Die kaart heb je nog niet"
	end
	data.FavoriteCard = cardId
	return true, nil
end

function Progress.setDeck(data: ProfileData, slotIndex: number, cardId: string): (boolean, string?)
	if slotIndex < 1 or slotIndex > 8 or slotIndex % 1 ~= 0 then
		return false, "Ongeldige plek"
	end
	if not Cards.get(cardId) or not data.Cards[cardId] then
		return false, "Die kaart heb je nog niet"
	end
	local existing = table.find(data.Deck, cardId)
	if existing then
		data.Deck[existing], data.Deck[slotIndex] = data.Deck[slotIndex], data.Deck[existing]
	else
		data.Deck[slotIndex] = cardId
	end
	return true, nil
end

-- Zet een emote op plek `slotIndex` van je emote-deck (staat hij er al in, dan wisselen ze).
function Progress.setEmote(data: ProfileData, slotIndex: number, emoteId: string): (boolean, string?)
	if slotIndex < 1 or slotIndex > Emotes.DeckSize or slotIndex % 1 ~= 0 then
		return false, "Ongeldige plek"
	end
	if not Emotes.isOwned(emoteId, data.Emotes) then
		return false, "Die emote heb je nog niet"
	end
	local existing = table.find(data.EmoteDeck, emoteId)
	if existing then
		data.EmoteDeck[existing], data.EmoteDeck[slotIndex] = data.EmoteDeck[slotIndex], data.EmoteDeck[existing]
	else
		data.EmoteDeck[slotIndex] = emoteId
	end
	return true, nil
end

-- Koopt een winkel-emote met gems.
function Progress.buyEmote(data: ProfileData, emoteId: string): (boolean, string?)
	local emote = Emotes.get(emoteId)
	if not emote or emote.Source ~= "Winkel" then
		return false, "Deze emote is niet te koop"
	end
	if data.Emotes[emoteId] then
		return false, "Die emote heb je al"
	end
	if data.Gems < emote.Price then
		return false, "Te weinig gems"
	end
	data.Gems -= emote.Price
	data.Emotes[emoteId] = true
	return true, nil
end

return Progress
