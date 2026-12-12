--!strict
-- Battle pass ("Seizoenspas"): seizoenen van 30 dagen met een gratis en een premium track van 30 tiers.
-- Alle getallen staan hier, zodat je ze makkelijk kunt aanpassen. Server (src/server/BattlePass.luau)
-- en client (src/client/BattlePassUI.luau) gebruiken allebei deze module.
--
-- Regels:
-- * Een seizoen duurt 30 dagen. Het volgende seizoen begint vanzelf, met een nieuw thema.
-- * Je verdient pas-XP met gevechten, de eerste gevecht van de dag en dagelijkse uitdagingen.
--   Elke 200 XP is een tier. Bij normaal spelen haal je ongeveer 1 tier per dag.
-- * Gratis track: voor iedereen. Premium track: koop je met gems (Season.PremiumCost).
-- * Aan het einde van het seizoen vervalt alles wat je niet gepakt hebt.
-- * Premium-beloningen zijn altijd VAST (nooit een kist of iets willekeurigs): je koopt met gems dus
--   nooit een "loot box". Dat is belangrijk voor de regels in Nederland en België.

local Cards = require(script.Parent.Cards)
local Progression = require(script.Parent.Progression)

local Season = {}

----------------------------------------------------------------------------------------------------
-- Tijd
----------------------------------------------------------------------------------------------------

-- Seizoen 1 begon op 1 december 2026, 00:00 UTC (01:00 in Nederland).
Season.Epoch = 1796083200
Season.LengthDays = 30
Season.Tiers = 30
Season.XpPerTier = 200
Season.PremiumCost = 500 -- gems
Season.TierSkipCost = 60 -- gems voor 1 tier (niet in landen waar betaalde willekeurige items verboden zijn)

-- Lengte van een seizoen in seconden (in Studio 60x korter, net als alle andere tijden: 12 uur).
function Season.length(): number
	return Progression.scaled(Season.LengthDays * 24 * 3600)
end

-- Welk seizoen het nu is (1, 2, 3, ...).
function Season.number(now: number): number
	return math.max(1, math.floor((now - Season.Epoch) / Season.length()) + 1)
end

function Season.startsAt(number: number): number
	return Season.Epoch + (number - 1) * Season.length()
end

function Season.endsAt(number: number): number
	return Season.startsAt(number + 1)
end

----------------------------------------------------------------------------------------------------
-- Thema's (lopen rond: na het laatste thema komt het eerste weer)
----------------------------------------------------------------------------------------------------

export type Skin = { Id: string, CardId: string, Name: string, Tint: Color3 }
export type Emote = { Id: string, Name: string, Icon: string }

export type Theme = {
	Name: string,
	Color: Color3, -- hoofdkleur van het seizoen (banner, balk)
	Rare: string, -- uitgelichte kaarten (vaste premium-beloningen)
	Epic: string,
	Legendary: string,
	Skins: { Skin },
	Emotes: { Emote },
}

local function skin(id: string, cardId: string, name: string, tint: Color3): Skin
	return { Id = id, CardId = cardId, Name = name, Tint = tint }
end

local function emote(id: string, name: string, icon: string): Emote
	return { Id = id, Name = name, Icon = icon }
end

Season.Themes = {
	{
		Name = "Sakura Season",
		Color = Color3.fromRGB(255, 128, 178),
		Rare = "Ventolone",
		Epic = "StregaPasta",
		Legendary = "SirCarrello",
		Skins = {
			skin("SakuraBrawler", "Sokkolino", "Sakura Brawler", Color3.fromRGB(255, 170, 205)),
			skin("SakuraExorcist", "StregaPasta", "Blossom Exorcist", Color3.fromRGB(255, 140, 190)),
		},
		Emotes = {
			emote("SakuraWave", "Bloesem-zwaai", "🌸"),
			emote("SakuraLaugh", "Lachbui", "😂"),
			emote("SakuraTea", "Theepauze", "🍵"),
			emote("SakuraBow", "Buiging", "🙇"),
		},
	},
	{
		Name = "Neon Night",
		Color = Color3.fromRGB(90, 230, 255),
		Rare = "Missilasagna",
		Epic = "ArmadioArmato",
		Legendary = "MaestroTempo",
		Skins = {
			skin("NeonNinjas", "MiniMuffini", "Neon Ninjas", Color3.fromRGB(120, 240, 255)),
			skin("NeonMech", "ArmadioArmato", "Cyber Samurai", Color3.fromRGB(190, 120, 255)),
		},
		Emotes = {
			emote("NeonCool", "Zonnebril", "😎"),
			emote("NeonZap", "Bliksem", "⚡"),
			emote("NeonGame", "Gamer", "🎮"),
			emote("NeonRobot", "Robotdans", "🤖"),
		},
	},
	{
		Name = "Moonlit Shrine",
		Color = Color3.fromRGB(180, 170, 255),
		Rare = "Staplerone",
		Epic = "Mozzaloon",
		Legendary = "Telescopino",
		Skins = {
			skin("MoonChef", "PolpoPizzaiolo", "Moon Chef", Color3.fromRGB(200, 200, 255)),
			skin("MoonKoi", "Mozzaloon", "Lantern Koi", Color3.fromRGB(255, 220, 140)),
		},
		Emotes = {
			emote("MoonSleep", "Slaapkop", "😴"),
			emote("MoonFull", "Volle maan", "🌕"),
			emote("MoonGhost", "Boe!", "👻"),
			emote("MoonStar", "Sterretje", "⭐"),
		},
	},
	{
		Name = "Summer Festival",
		Color = Color3.fromRGB(255, 190, 70),
		Rare = "Cucumbo",
		Epic = "Donutino",
		Legendary = "SirCarrello",
		Skins = {
			skin("FestivalBoss", "BoxerinoBroccolo", "Festival Boss", Color3.fromRGB(255, 200, 110)),
			skin("FestivalKite", "Donutino", "Firework Kite", Color3.fromRGB(255, 120, 90)),
		},
		Emotes = {
			emote("FestFirework", "Vuurwerk", "🎆"),
			emote("FestIce", "IJsje", "🍧"),
			emote("FestParty", "Feest", "🥳"),
			emote("FestFan", "Waaier", "🪭"),
		},
	},
	{
		Name = "Frost Temple",
		Color = Color3.fromRGB(150, 220, 255),
		Rare = "BoxerinoBroccolo",
		Epic = "Granita",
		Legendary = "MaestroTempo",
		Skins = {
			skin("FrostWitch", "LampadinaMagica", "Frost Witch", Color3.fromRGB(170, 230, 255)),
			skin("FrostSeal", "Granita", "Glacier Seal", Color3.fromRGB(210, 245, 255)),
		},
		Emotes = {
			emote("FrostCold", "Brrr", "🥶"),
			emote("FrostFlake", "Sneeuwvlok", "❄️"),
			emote("FrostSnow", "Sneeuwpop", "☃️"),
			emote("FrostThumbs", "Duim omhoog", "👍"),
		},
	},
	{
		Name = "Thunder Dojo",
		Color = Color3.fromRGB(255, 230, 80),
		Rare = "LampadinaMagica",
		Epic = "Ditalini",
		Legendary = "Telescopino",
		Skins = {
			skin("ThunderKaiju", "LavatrinoGigante", "Storm Kaiju", Color3.fromRGB(255, 235, 120)),
			skin("ThunderOni", "Ditalini", "Thunder Oni", Color3.fromRGB(255, 160, 80)),
		},
		Emotes = {
			emote("ThunderFlex", "Spierballen", "💪"),
			emote("ThunderFire", "Vuur!", "🔥"),
			emote("ThunderAngry", "Boos", "😤"),
			emote("ThunderGG", "GG", "🤝"),
		},
	},
} :: { Theme }

function Season.theme(number: number): Theme
	return Season.Themes[(number - 1) % #Season.Themes + 1]
end

-- Alle skins en emotes uit alle thema's, op Id (voor de collectie en om te controleren).
Season.SkinById = {} :: { [string]: Skin }
Season.EmoteById = {} :: { [string]: Emote }
for _, theme in Season.Themes do
	for _, s in theme.Skins do
		Season.SkinById[s.Id] = s
	end
	for _, e in theme.Emotes do
		Season.EmoteById[e.Id] = e
	end
end

----------------------------------------------------------------------------------------------------
-- Beloningen per tier
----------------------------------------------------------------------------------------------------

-- Kind: "Gold", "Gems", "Chest" (alleen gratis track), "Cards" (willekeurige kaarten van een zeldzaamheid
-- uit jouw arena, alleen gratis track), "Card" (een VASTE kaart van het seizoen: Featured = "Rare",
-- "Epic" of "Legendary"), "Skin" of "Emote" (Index = welke van het seizoen).
export type PassReward = {
	Kind: string,
	Amount: number?,
	Chest: string?,
	Rarity: string?,
	Featured: string?,
	Index: number?,
}

local function gold(n: number): PassReward
	return { Kind = "Gold", Amount = n }
end
local function gems(n: number): PassReward
	return { Kind = "Gems", Amount = n }
end
local function chest(id: string): PassReward
	return { Kind = "Chest", Chest = id }
end
local function cards(rarity: string, n: number): PassReward
	return { Kind = "Cards", Rarity = rarity, Amount = n }
end
local function featured(which: string, n: number): PassReward
	return { Kind = "Card", Featured = which, Amount = n }
end
local function skinReward(i: number): PassReward
	return { Kind = "Skin", Index = i }
end
local function emoteReward(i: number): PassReward
	return { Kind = "Emote", Index = i }
end

-- Gratis track: goud, kaarten en kisten (kisten zijn willekeurig, maar gratis, dus dat mag).
Season.Free = {
	gold(100),
	cards("Common", 10),
	chest("Snack"),
	gold(150),
	chest("Golden"),
	cards("Rare", 3),
	gold(200),
	gems(10),
	cards("Common", 20),
	chest("Giant"),
	gold(250),
	cards("Rare", 5),
	chest("Snack"),
	gold(300),
	chest("Magic"),
	cards("Common", 30),
	gems(15),
	gold(400),
	cards("Rare", 8),
	chest("Giant"),
	gold(500),
	cards("Epic", 1),
	chest("Golden"),
	gold(600),
	chest("Magic"),
	cards("Rare", 10),
	gems(20),
	gold(800),
	cards("Epic", 2),
	chest("Giant"),
} :: { PassReward }

-- Premium track: alleen vaste beloningen. Tier 30 = gegarandeerde legendarische kaart van het seizoen.
Season.Premium = {
	emoteReward(1),
	gold(300),
	gems(10),
	featured("Rare", 10),
	skinReward(1),
	gold(500),
	featured("Epic", 2),
	gems(15),
	emoteReward(2),
	gold(800),
	featured("Rare", 15),
	gems(20),
	featured("Epic", 3),
	gold(1000),
	emoteReward(3),
	gold(1200),
	gems(25),
	featured("Rare", 20),
	featured("Epic", 4),
	skinReward(2),
	gold(1500),
	gems(30),
	featured("Epic", 5),
	gold(2000),
	emoteReward(4),
	gems(40),
	featured("Epic", 6),
	gold(2500),
	gems(50),
	featured("Legendary", 1),
} :: { PassReward }

-- De kaart-id van een vaste seizoenskaart ("Rare", "Epic" of "Legendary").
function Season.featuredCard(theme: Theme, which: string): string
	if which == "Legendary" then
		return theme.Legendary
	elseif which == "Epic" then
		return theme.Epic
	end
	return theme.Rare
end

----------------------------------------------------------------------------------------------------
-- Pas-XP
----------------------------------------------------------------------------------------------------

Season.Xp = {
	Win = 40,
	Draw = 20,
	Lose = 15,
	Crown = 5, -- per kroon die je pakt
	FirstBattle = 40, -- eerste gevecht van de dag (ook bij verlies)
}

-- Op welke tier je zit (0 = nog niets, Season.Tiers = alles vrijgespeeld) en hoeveel XP in de huidige tier.
function Season.tierFor(xp: number): (number, number)
	local tier = math.min(Season.Tiers, math.floor(xp / Season.XpPerTier))
	local into = if tier >= Season.Tiers then Season.XpPerTier else xp - tier * Season.XpPerTier
	return tier, into
end

----------------------------------------------------------------------------------------------------
-- Dagelijkse uitdagingen: elke dag 3, voor iedereen dezelfde (gekozen met de dag als "seed").
----------------------------------------------------------------------------------------------------

-- Stat: wat er geteld wordt. "Wins", "Battles", "Crowns", "Cards" (kaarten gespeeld), "Spells",
-- "ThreeCrowns" (winst met 3 kronen) of "Minutes" (minuten gespeeld).
export type Challenge = { Id: string, Stat: string, Goal: number, Xp: number, Text: string }

Season.ChallengePool = {
	{ Id = "Win2", Stat = "Wins", Goal = 2, Xp = 60, Text = "Win 2 gevechten" },
	{ Id = "Win3", Stat = "Wins", Goal = 3, Xp = 80, Text = "Win 3 gevechten" },
	{ Id = "Play3", Stat = "Battles", Goal = 3, Xp = 50, Text = "Speel 3 gevechten" },
	{ Id = "Crowns6", Stat = "Crowns", Goal = 6, Xp = 50, Text = "Pak 6 kronen" },
	{ Id = "Cards30", Stat = "Cards", Goal = 30, Xp = 40, Text = "Speel 30 kaarten" },
	{ Id = "Spells6", Stat = "Spells", Goal = 6, Xp = 40, Text = "Gebruik 6 spreuken" },
	{ Id = "Three1", Stat = "ThreeCrowns", Goal = 1, Xp = 70, Text = "Win met 3 kronen" },
	{ Id = "Minutes20", Stat = "Minutes", Goal = 20, Xp = 40, Text = "Speel 20 minuten" },
} :: { Challenge }

Season.ChallengesPerDay = 3

-- De uitdagingen van dag `day` (Progression.dayIndex). Nooit twee met dezelfde Stat.
function Season.challengesFor(day: number): { Challenge }
	local rng = Random.new(day * 7919 + 17)
	local pool = table.clone(Season.ChallengePool)
	local picked: { Challenge } = {}
	local stats: { [string]: boolean } = {}
	while #picked < Season.ChallengesPerDay and #pool > 0 do
		local c = table.remove(pool, rng:NextInteger(1, #pool)) :: Challenge
		if not stats[c.Stat] then
			stats[c.Stat] = true
			table.insert(picked, c)
		end
	end
	return picked
end

-- Het doel in de eenheid waarin de server telt ("Minutes" telt in seconden; in Studio 60x sneller).
function Season.challengeGoal(challenge: Challenge): number
	if challenge.Stat == "Minutes" then
		return Progression.scaled(challenge.Goal * 60)
	end
	return challenge.Goal
end

----------------------------------------------------------------------------------------------------
-- Opslag in het profiel (ProfileData.Pass)
----------------------------------------------------------------------------------------------------

export type PassData = Progression.PassData

function Season.isClaimed(mask: number, tier: number): boolean
	return bit32.btest(mask, bit32.lshift(1, tier - 1))
end

function Season.markClaimed(mask: number, tier: number): number
	return bit32.bor(mask, bit32.lshift(1, tier - 1))
end

-- Hoeveel beloningen je nu kunt pakken (voor het rode bolletje op de knop).
function Season.claimable(pass: PassData): number
	local tier = Season.tierFor(pass.Xp)
	local n = 0
	for t = 1, tier do
		if not Season.isClaimed(pass.FreeClaimed, t) then
			n += 1
		end
		if pass.Premium and not Season.isClaimed(pass.PremiumClaimed, t) then
			n += 1
		end
	end
	return n
end

-- Korte tekst voor een beloning, bijv. "300" of "Fire Wisp x2".
function Season.rewardLabel(reward: PassReward, theme: Theme): string
	if reward.Kind == "Gold" or reward.Kind == "Gems" then
		return tostring(reward.Amount or 0)
	elseif reward.Kind == "Chest" then
		local kind = Progression.Chests[reward.Chest or "Snack"]
		return if kind then kind.Name else "Kist"
	elseif reward.Kind == "Cards" then
		local names = { Common = "Gewoon", Rare = "Zeldzaam", Epic = "Episch", Legendary = "Legendarisch" }
		return `{reward.Amount or 1}x {names[reward.Rarity or "Common"] or ""}`
	elseif reward.Kind == "Card" then
		local card = Cards.get(Season.featuredCard(theme, reward.Featured or "Rare"))
		return `{if card then card.Name else "Kaart"} x{reward.Amount or 1}`
	elseif reward.Kind == "Skin" then
		local s = theme.Skins[reward.Index or 1]
		return if s then s.Name else "Skin"
	elseif reward.Kind == "Emote" then
		local e = theme.Emotes[reward.Index or 1]
		return if e then e.Name else "Emote"
	end
	return ""
end

return Season
