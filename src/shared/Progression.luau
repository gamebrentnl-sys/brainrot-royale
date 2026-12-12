--!strict
-- Alle spelregels buiten het gevecht op één plek: arena's, trofeeën, kaartlevels, kisten en goud.
-- Server en client lezen allebei dit bestand, zodat de lobby precies laat zien wat de server doet.
-- Wil je iets sneller of langzamer maken? Pas dan de getallen hieronder aan.

local RunService = game:GetService("RunService")

local Cards = require(script.Parent.Cards)
local Challenges = require(script.Parent.Challenges)

local Progression = {}

-- In Studio gaan kisten en wachttijden 60x sneller, zodat je alles meteen kunt testen.
-- In het echte spel (op Roblox) gelden de normale tijden.
Progression.TimeScale = if RunService:IsStudio() then 1 / 60 else 1

----------------------------------------------------------------------------------------------------
-- Arena's
----------------------------------------------------------------------------------------------------

export type Arena = {
	Index: number,
	Name: string,
	Trophies: number, -- vanaf zoveel trofeeën ben je in deze arena
	Color: Color3, -- hoofdkleur van de banner
}

-- Arena 0 (Trainingsdojo) is het startdeck; je begint in arena 1.
Progression.Arenas = {
	{ Index = 1, Name = "Sakura School", Trophies = 0, Color = Color3.fromRGB(255, 120, 175) },
	{ Index = 2, Name = "Neon City", Trophies = 300, Color = Color3.fromRGB(0, 200, 210) },
	{ Index = 3, Name = "Night Market", Trophies = 600, Color = Color3.fromRGB(255, 140, 40) },
	{ Index = 4, Name = "Volcano Dojo", Trophies = 1000, Color = Color3.fromRGB(235, 70, 50) },
	{ Index = 5, Name = "Snow Shrine", Trophies = 1400, Color = Color3.fromRGB(130, 190, 255) },
	{ Index = 6, Name = "Aura Colosseum", Trophies = 1800, Color = Color3.fromRGB(245, 190, 30) },
} :: { Arena }

function Progression.arenaFor(trophies: number): Arena
	local current = Progression.Arenas[1]
	for _, arena in Progression.Arenas do
		if trophies >= arena.Trophies then
			current = arena
		end
	end
	return current
end

-- Kaarten die je in een arena vrijspeelt (alleen kaarten die al in het spel zitten).
function Progression.cardsOfArena(index: number): { Cards.Card }
	local result = {}
	for _, card in Cards.List do
		if card.Arena == index then
			table.insert(result, card)
		end
	end
	return result
end

-- Alle kaarten die je tot en met deze arena kunt vinden (startdeck telt mee).
function Progression.cardPool(arenaIndex: number): { Cards.Card }
	local result = {}
	for _, card in Cards.List do
		if card.Arena <= arenaIndex then
			table.insert(result, card)
		end
	end
	return result
end

----------------------------------------------------------------------------------------------------
-- Trofeeën
----------------------------------------------------------------------------------------------------

Progression.Trophies = {
	Win = 30,
	Lose = 20,
	-- Je zakt nooit terug onder het begin van een arena die je al gehaald hebt.
	KeepArenaFloor = true,
}

-- Goud dat je per gewonnen gevecht krijgt, bovenop de kist.
function Progression.winGold(arenaIndex: number): number
	return 5 + 5 * arenaIndex
end

----------------------------------------------------------------------------------------------------
-- Kaartlevels
----------------------------------------------------------------------------------------------------

Progression.MaxLevel = 9

-- Hoeveel kaarten (kopieën) je nodig hebt om van level N naar N+1 te gaan.
Progression.CopiesNeeded = {
	Common = { 2, 4, 10, 20, 50, 100, 200, 400 },
	Rare = { 1, 2, 4, 10, 20, 50, 100, 200 },
	Epic = { 1, 2, 4, 6, 10, 20, 30, 50 },
	Legendary = { 1, 1, 2, 3, 4, 6, 8, 10 },
} :: { [string]: { number } }

-- Goud om van level N naar N+1 te gaan.
Progression.GoldNeeded = { 5, 20, 50, 150, 400, 1000, 2000, 4000 }

-- Ervaring (XP) voor je koningslevel als je een kaart naar level N+1 brengt.
Progression.XpForUpgrade = { 4, 5, 6, 10, 25, 50, 100, 200 }

-- XP om van koningslevel N naar N+1 te gaan. Je torens worden sterker met je koningslevel.
Progression.KingXp = { 20, 50, 100, 200, 400, 800, 1600, 3000 }

-- Elk level maakt een kaart (of toren) 10% sterker.
function Progression.power(level: number): number
	return 1.1 ^ (math.max(1, level) - 1)
end

function Progression.copiesNeeded(rarity: string, level: number): number?
	local list = Progression.CopiesNeeded[rarity] or Progression.CopiesNeeded.Common
	return list[level]
end

function Progression.goldNeeded(level: number): number?
	return Progression.GoldNeeded[level]
end

----------------------------------------------------------------------------------------------------
-- Kisten
----------------------------------------------------------------------------------------------------

export type ChestKind = {
	Id: string,
	Name: string,
	Color: Color3,
	UnlockTime: number, -- seconden (0 = meteen open)
	Cards: number, -- kaarten in arena 1
	CardsPerArena: number, -- extra kaarten per hogere arena
	Gold: { number }, -- min en max goud in arena 1
	Gems: { number }?, -- min en max gems (alleen sommige kisten)
	RareRate: number, -- deel van de kaarten dat (minstens) zeldzaam is
	EpicRate: number,
	LegendaryRate: number,
	MinEpics: number?, -- gegarandeerde epische kaarten
	Stacks: number, -- in hoeveel verschillende gewone kaarten de kist wordt verdeeld
}

Progression.Chests = {
	Snack = {
		Id = "Snack",
		Name = "Bento Box",
		Color = Color3.fromRGB(160, 200, 235),
		UnlockTime = 3 * 3600,
		Cards = 4,
		CardsPerArena = 2,
		Gold = { 18, 26 },
		RareRate = 0.1,
		EpicRate = 0.01,
		LegendaryRate = 0.001,
		Stacks = 2,
	},
	Golden = {
		Id = "Golden",
		Name = "Golden Chest",
		Color = Color3.fromRGB(255, 200, 60),
		UnlockTime = 8 * 3600,
		Cards = 12,
		CardsPerArena = 5,
		Gold = { 60, 90 },
		RareRate = 0.1,
		EpicRate = 0.01,
		LegendaryRate = 0.001,
		Stacks = 3,
	},
	Giant = {
		Id = "Giant",
		Name = "Shogun Chest",
		Color = Color3.fromRGB(255, 96, 70),
		UnlockTime = 12 * 3600,
		Cards = 60,
		CardsPerArena = 20,
		Gold = { 300, 400 },
		RareRate = 0.12,
		EpicRate = 0.01,
		LegendaryRate = 0.002,
		Stacks = 4,
	},
	Magic = {
		Id = "Magic",
		Name = "Spirit Chest",
		Color = Color3.fromRGB(190, 100, 255),
		UnlockTime = 12 * 3600,
		Cards = 25,
		CardsPerArena = 8,
		Gold = { 150, 220 },
		RareRate = 0.25,
		EpicRate = 0.06,
		LegendaryRate = 0.01,
		MinEpics = 1,
		Stacks = 3,
	},
	Crown = {
		Id = "Crown",
		Name = "Crown Box",
		Color = Color3.fromRGB(255, 90, 110),
		UnlockTime = 0,
		Cards = 16,
		CardsPerArena = 6,
		Gold = { 100, 150 },
		Gems = { 4, 8 },
		RareRate = 0.15,
		EpicRate = 0.02,
		LegendaryRate = 0.002,
		Stacks = 3,
	},
	Free = {
		Id = "Free",
		Name = "Free Box",
		Color = Color3.fromRGB(110, 220, 120),
		UnlockTime = 0,
		Cards = 4,
		CardsPerArena = 2,
		Gold = { 15, 25 },
		Gems = { 0, 2 },
		RareRate = 0.1,
		EpicRate = 0.01,
		LegendaryRate = 0.001,
		Stacks = 2,
	},
} :: { [string]: ChestKind }

-- Vaste volgorde van kisten die je met winnen verdient (draait steeds rond).
-- Vast en zichtbaar: geen verborgen kansen, en je ziet in de lobby welke kist er komt.
Progression.ChestCycle = {
	"Snack",
	"Snack",
	"Golden",
	"Snack",
	"Snack",
	"Snack",
	"Golden",
	"Snack",
	"Giant",
	"Snack",
	"Snack",
	"Golden",
	"Snack",
	"Snack",
	"Snack",
	"Golden",
	"Snack",
	"Snack",
	"Magic",
	"Golden",
}

Progression.ChestSlots = 4
Progression.CrownsForChest = 10
Progression.CrownChestCooldown = 24 * 3600
Progression.FreeChestInterval = 4 * 3600
Progression.MaxFreeChests = 2

-- Echte wachttijd (met de Studio-versnelling).
function Progression.scaled(seconds: number): number
	return math.max(1, math.floor(seconds * Progression.TimeScale + 0.5))
end

-- Gems om een kist meteen te openen: 1 gem per 10 minuten die nog over zijn (minstens 1).
function Progression.gemsToOpen(secondsLeft: number): number
	local real = secondsLeft / Progression.TimeScale
	return math.max(1, math.ceil(real / 600))
end

function Progression.chestCards(kind: ChestKind, arenaIndex: number): number
	return kind.Cards + kind.CardsPerArena * (arenaIndex - 1)
end

function Progression.chestGold(kind: ChestKind, arenaIndex: number): (number, number)
	local scale = 1 + 0.3 * (arenaIndex - 1)
	return math.floor(kind.Gold[1] * scale), math.floor(kind.Gold[2] * scale)
end

-- Wat je minimaal krijgt aan zeldzaamheden (voor het informatiescherm van een kist).
function Progression.chestGuarantees(kind: ChestKind, arenaIndex: number): (number, number)
	local total = Progression.chestCards(kind, arenaIndex)
	local rares = math.floor(total * kind.RareRate)
	local epics = math.max(kind.MinEpics or 0, math.floor(total * kind.EpicRate))
	return rares, epics
end

----------------------------------------------------------------------------------------------------
-- Dagelijkse beloning en speeltijd-cadeaus (gratis, niets te koop, geen verborgen kansen)
----------------------------------------------------------------------------------------------------

-- Een beloning: goud, gems of een kist die meteen opengaat.
export type Reward = {
	Kind: string, -- "Gold", "Gems", "Chest" of "Cards"
	Amount: number?, -- goud, gems of aantal kaarten (goud wordt meer in hogere arena's, behalve bij Fixed)
	Chest: string?, -- welke kist (Progression.Chests)
	Rarity: string?, -- bij "Cards": zeldzaamheid van de kaarten (willekeurige kaart uit jouw arena's)
	Fixed: boolean?, -- true = het getal groeit niet mee met je arena (trofeeënweg)
}

-- Een nieuwe dag begint om middernacht UTC (01:00 in Nederland in de winter, 02:00 in de zomer).
Progression.DayLength = 24 * 3600

-- Elke dag dat je inlogt pak je de volgende beloning. Na dag 7 begint het weer bij dag 1.
-- Mis je een dag, dan ga je gewoon verder waar je was: je raakt niets kwijt.
Progression.DailyRewards = {
	{ Kind = "Gold", Amount = 50 },
	{ Kind = "Gems", Amount = 5 },
	{ Kind = "Chest", Chest = "Snack" },
	{ Kind = "Gold", Amount = 120 },
	{ Kind = "Gems", Amount = 10 },
	{ Kind = "Chest", Chest = "Golden" },
	{ Kind = "Chest", Chest = "Magic" }, -- minstens 1 epische kaart
} :: { Reward }

-- Speeltijd-cadeaus: na zoveel minuten spelen op een dag ligt het cadeau klaar. Elke dag opnieuw.
Progression.PlaytimeGifts = {
	{ Minutes = 5, Reward = { Kind = "Gold", Amount = 20 } },
	{ Minutes = 15, Reward = { Kind = "Gems", Amount = 2 } },
	{ Minutes = 30, Reward = { Kind = "Chest", Chest = "Snack" } },
	{ Minutes = 60, Reward = { Kind = "Gold", Amount = 50 } },
	{ Minutes = 90, Reward = { Kind = "Gems", Amount = 4 } },
	{ Minutes = 120, Reward = { Kind = "Chest", Chest = "Golden" } },
} :: { { Minutes: number, Reward: Reward } }

-- Welke dag het is (een getal dat elke dag één hoger wordt). In Studio duurt een dag 24 minuten.
function Progression.dayIndex(now: number): number
	return math.floor(now / Progression.scaled(Progression.DayLength))
end

-- Wanneer de volgende dag begint (os.time).
function Progression.nextDayAt(now: number): number
	local length = Progression.scaled(Progression.DayLength)
	return (math.floor(now / length) + 1) * length
end

-- Seconden speeltijd die je nodig hebt voor cadeau `index`.
function Progression.giftSeconds(index: number): number
	local gift = Progression.PlaytimeGifts[index]
	return if gift then Progression.scaled(gift.Minutes * 60) else math.huge
end

-- Goud groeit mee met je arena (net als in kisten); gems niet.
function Progression.rewardAmount(reward: Reward, arenaIndex: number): number
	local amount = reward.Amount or 0
	if reward.Kind == "Gold" and not reward.Fixed then
		return math.floor(amount * (1 + 0.3 * (arenaIndex - 1)) + 0.5)
	end
	return amount
end

-- Welke dag (1-7) je nu kunt pakken of als volgende krijgt.
function Progression.dailySlot(step: number): number
	return step % #Progression.DailyRewards + 1
end

----------------------------------------------------------------------------------------------------
-- Trofeeënweg: beloningen bij trofee-mijlpalen (gratis, vast en zichtbaar)
----------------------------------------------------------------------------------------------------

export type Milestone = {
	Trophies: number, -- vanaf zoveel trofeeën (je hoogste stand ooit) kun je hem pakken
	Reward: Reward,
	Arena: number?, -- arena-poort: hier begint deze arena (speciale beloning)
}

-- Je pakt een mijlpaal met je HOOGSTE trofeeën ooit (BestTrophies): zak je weer, dan blijft hij open.
-- Elke mijlpaal pak je maar één keer. Goud en gems groeien hier niet mee met je arena.
Progression.TrophyRoad = {
	-- Arena 1: Sakura School
	{ Trophies = 30, Reward = { Kind = "Gold", Amount = 50, Fixed = true } },
	{ Trophies = 60, Reward = { Kind = "Cards", Rarity = "Common", Amount = 10 } },
	{ Trophies = 100, Reward = { Kind = "Chest", Chest = "Snack" } },
	{ Trophies = 150, Reward = { Kind = "Gems", Amount = 10 } },
	{ Trophies = 200, Reward = { Kind = "Gold", Amount = 150, Fixed = true } },
	{ Trophies = 250, Reward = { Kind = "Cards", Rarity = "Rare", Amount = 3 } },
	{ Trophies = 300, Arena = 2, Reward = { Kind = "Chest", Chest = "Golden" } },
	-- Arena 2: Neon City
	{ Trophies = 350, Reward = { Kind = "Gold", Amount = 200, Fixed = true } },
	{ Trophies = 400, Reward = { Kind = "Cards", Rarity = "Common", Amount = 25 } },
	{ Trophies = 450, Reward = { Kind = "Gems", Amount = 15 } },
	{ Trophies = 500, Reward = { Kind = "Chest", Chest = "Golden" } },
	{ Trophies = 550, Reward = { Kind = "Cards", Rarity = "Rare", Amount = 6 } },
	{ Trophies = 600, Arena = 3, Reward = { Kind = "Chest", Chest = "Giant" } },
	-- Arena 3: Night Market
	{ Trophies = 680, Reward = { Kind = "Gold", Amount = 300, Fixed = true } },
	{ Trophies = 760, Reward = { Kind = "Cards", Rarity = "Rare", Amount = 10 } },
	{ Trophies = 840, Reward = { Kind = "Gems", Amount = 20 } },
	{ Trophies = 920, Reward = { Kind = "Cards", Rarity = "Epic", Amount = 1 } },
	{ Trophies = 1000, Arena = 4, Reward = { Kind = "Chest", Chest = "Magic" } },
	-- Arena 4: Volcano Dojo
	{ Trophies = 1080, Reward = { Kind = "Gold", Amount = 500, Fixed = true } },
	{ Trophies = 1160, Reward = { Kind = "Cards", Rarity = "Rare", Amount = 15 } },
	{ Trophies = 1240, Reward = { Kind = "Gems", Amount = 25 } },
	{ Trophies = 1320, Reward = { Kind = "Cards", Rarity = "Epic", Amount = 2 } },
	{ Trophies = 1400, Arena = 5, Reward = { Kind = "Chest", Chest = "Giant" } },
	-- Arena 5: Snow Shrine
	{ Trophies = 1480, Reward = { Kind = "Gold", Amount = 750, Fixed = true } },
	{ Trophies = 1560, Reward = { Kind = "Cards", Rarity = "Epic", Amount = 3 } },
	{ Trophies = 1640, Reward = { Kind = "Gems", Amount = 30 } },
	{ Trophies = 1720, Reward = { Kind = "Chest", Chest = "Magic" } },
	{ Trophies = 1800, Arena = 6, Reward = { Kind = "Cards", Rarity = "Legendary", Amount = 1 } },
	-- Arena 6: Aura Colosseum en verder
	{ Trophies = 2000, Reward = { Kind = "Gold", Amount = 1000, Fixed = true } },
	{ Trophies = 2200, Reward = { Kind = "Gems", Amount = 50 } },
	{ Trophies = 2400, Reward = { Kind = "Chest", Chest = "Giant" } },
	{ Trophies = 2700, Reward = { Kind = "Cards", Rarity = "Epic", Amount = 5 } },
	{ Trophies = 3000, Reward = { Kind = "Cards", Rarity = "Legendary", Amount = 1 } },
} :: { Milestone }

-- Sleutel waaronder een gepakte mijlpaal in het profiel staat (RoadClaimed).
function Progression.roadKey(index: number): string
	local milestone = Progression.TrophyRoad[index]
	return if milestone then tostring(milestone.Trophies) else ""
end

-- Hoeveel mijlpalen klaarliggen om te pakken.
function Progression.roadReady(data: ProfileData): number
	local claimed = data.RoadClaimed or {}
	local count = 0
	for i, milestone in Progression.TrophyRoad do
		if data.BestTrophies >= milestone.Trophies and not claimed[Progression.roadKey(i)] then
			count += 1
		end
	end
	return count
end

----------------------------------------------------------------------------------------------------
-- Profiel: hoe een nieuw profiel eruitziet
----------------------------------------------------------------------------------------------------

export type CardEntry = { Level: number, Count: number }
export type ChestSlot = { Kind: string, Arena: number, UnlockAt: number } -- Kind "" = lege plek; UnlockAt 0 = nog dicht

-- Instellingen van de speler (volumes 0 tot 1).
export type Settings = {
	Music: number,
	Sfx: number,
	Ui: number,
	Muted: boolean,
	Shake: boolean,
}

-- Eén gespeeld gevecht in je geschiedenis.
export type HistoryEntry = {
	Time: number, -- os.time() aan het einde
	Result: string, -- "win", "lose" of "draw"
	Opponent: string, -- naam van de tegenstander ("Bot" tegen de bot)
	OpponentId: number, -- UserId van de tegenstander, 0 = bot
	Crowns: number, -- jouw kronen
	OppCrowns: number, -- kronen van de tegenstander
	TrophyChange: number,
	Deck: { string },
	OppDeck: { string },
}

-- Hoeveel gevechten je geschiedenis onthoudt.
Progression.HistorySize = 20

function Progression.defaultSettings(): Settings
	return { Music = 1, Sfx = 1, Ui = 1, Muted = false, Shake = true }
end

-- Je favoriete kaart: de kaart die je het vaakst hebt gespeeld ("" als je nog niets speelde).
function Progression.favoriteCard(data: ProfileData): (string, number)
	local best, count = "", 0
	local plays: { [string]: number } = data.CardPlays or {}
	-- Zelf gekozen favoriet (ster in de kaartenpagina) gaat voor de meest gespeelde kaart.
	local chosen = data.FavoriteCard
	if type(chosen) == "string" and chosen ~= "" and data.Cards[chosen] then
		return chosen, plays[chosen] or 0
	end
	for id, n in plays do
		if n > count or (n == count and id < best) then
			best, count = id, n
		end
	end
	return best, count
end

-- Wat anderen van je profiel zien (zonder geschiedenis, goud of kisten).
export type PublicProfile = {
	UserId: number,
	Name: string,
	KingLevel: number,
	Trophies: number,
	BestTrophies: number,
	Wins: number,
	Losses: number,
	Draws: number,
	ThreeCrowns: number,
	Battles: number,
	Favorite: string,
	FavoriteCount: number,
	Deck: { string },
	CardLevels: { [string]: number },
}

-- Winkel (zie Shop.luau): een dagelijkse deal en de deals van één dag.
export type DealItem = {
	Card: string, -- kaart-Id
	Count: number, -- hoeveel kaarten
	Price: number, -- 0 = gratis
	Currency: string, -- "Gold" of "Gems"
	Bought: boolean,
}
export type ShopDeals = { Day: number, Items: { DealItem } }

-- Inhoud van een kist die al vastligt (open kist in de winkel, voor Nederland en België).
export type ChestContents = {
	chest: string,
	gold: number,
	gems: number,
	cards: { { id: string, count: number } },
}

export type ProfileData = {
	Trophies: number,
	BestTrophies: number,
	Gold: number,
	Gems: number,
	KingLevel: number,
	Xp: number,
	Cards: { [string]: CardEntry },
	NewCards: { [string]: boolean },
	Deck: { string },
	Chests: { ChestSlot },
	ChestCycle: number,
	CrownCount: number,
	CrownChestAt: number, -- wanneer je weer kronen kunt verzamelen (os.time)
	FreeChestAt: number, -- wanneer de volgende gratis kist klaar is
	FreeChests: number,
	Wins: number,
	Losses: number,
	Draws: number,
	ThreeCrowns: number,
	Battles: number,
	ArenaReached: number,
	DailyDay: number, -- dag (Progression.dayIndex) waarop je de dagelijkse beloning het laatst pakte
	DailyStep: number, -- hoeveel dagelijkse beloningen je in totaal al pakte
	PlayDay: number, -- dag waarvan PlaySeconds de speeltijd is
	PlaySeconds: number, -- seconden gespeeld op die dag
	PlayClaimed: number, -- hoeveel speeltijd-cadeaus je die dag al pakte
	Settings: Settings,
	History: { HistoryEntry }, -- nieuwste eerst, maximaal Progression.HistorySize
	CardPlays: { [string]: number }, -- hoe vaak je elke kaart in een gevecht hebt gespeeld (favoriete kaart)
	FavoriteCard: string, -- zelf gekozen favoriete kaart ("" = meest gespeelde kaart)
	EmoteDeck: { string }, -- je 8 emotes in een gevecht
	-- Winkel
	Purchases: { string }, -- laatste Robux-aankopen (PurchaseId), zodat niets dubbel wordt gegeven
	RobuxSpent: number,
	StarterBought: boolean,
	Deals: ShopDeals,
	ChestPreviews: { [string]: ChestContents }, -- open kisten in de winkel (vaste inhoud)
	-- Aura Pass (seizoenspas)
	PassSeason: number, -- seizoen waar PassXp en de beloningen bij horen
	PassXp: number,
	PassPremium: boolean, -- premium gekocht voor dit seizoen
	PassFree: { [string]: boolean }, -- gepakte gratis treden ("1", "2", ...)
	PassPaid: { [string]: boolean }, -- gepakte premium treden
	PassBattleDay: number, -- dag (dayIndex) van je laatste "eerste gevecht van de dag"-bonus
	-- Skins (cosmetisch)
	Skins: { [string]: boolean },
	EquippedSkins: { [string]: string }, -- kaart-Id -> skin-Id
	Emotes: { [string]: boolean }, -- extra emotes (winkel, Aura Pass); de standaard 8 heb je altijd (Emotes.luau)
	Challenges: Challenges.State, -- dagelijkse en wekelijkse challenges (Shared/Challenges)
	RoadClaimed: { [string]: boolean }, -- gepakte mijlpalen van de trofeeënweg (sleutel = trofeeën)
	TutorialDone: boolean, -- speluitleg gespeeld (of overgeslagen)
}

function Progression.template(starterDeck: { string }): ProfileData
	local cards: { [string]: CardEntry } = {}
	for _, id in starterDeck do
		cards[id] = { Level = 1, Count = 0 }
	end
	local chests: { ChestSlot } = {}
	for i = 1, Progression.ChestSlots do
		chests[i] = { Kind = "", Arena = 1, UnlockAt = 0 }
	end
	return {
		Trophies = 0,
		BestTrophies = 0,
		Gold = 100,
		Gems = 100,
		KingLevel = 1,
		Xp = 0,
		Cards = cards,
		NewCards = {},
		Deck = table.clone(starterDeck),
		Chests = chests,
		ChestCycle = 1,
		CrownCount = 0,
		CrownChestAt = 0,
		FreeChestAt = 0,
		FreeChests = 1,
		Wins = 0,
		Losses = 0,
		Draws = 0,
		ThreeCrowns = 0,
		Battles = 0,
		ArenaReached = 1,
		DailyDay = 0,
		DailyStep = 0,
		PlayDay = 0,
		PlaySeconds = 0,
		PlayClaimed = 0,
		Settings = Progression.defaultSettings(),
		History = {},
		TutorialDone = false,
		CardPlays = {},
		FavoriteCard = "",
		EmoteDeck = {}, -- Progress.refresh vult hem met de standaard emotes
		Purchases = {},
		RobuxSpent = 0,
		StarterBought = false,
		Deals = { Day = -1, Items = {} },
		ChestPreviews = {},
		PassSeason = 0,
		PassXp = 0,
		PassPremium = false,
		PassFree = {},
		PassPaid = {},
		PassBattleDay = -1,
		Skins = {},
		EquippedSkins = {},
		Emotes = {},
		Challenges = Challenges.empty(),
		RoadClaimed = {},
	}
end

-- Gemiddelde Aura-kosten van een deck (voor de deck-pagina).
function Progression.averageCost(deck: { string }): number
	local total, count = 0, 0
	for _, id in deck do
		local card = Cards.get(id)
		if card then
			total += card.Cost
			count += 1
		end
	end
	return if count > 0 then total / count else 0
end

return Progression
