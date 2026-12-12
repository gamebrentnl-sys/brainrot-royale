--!strict
-- Instellingen per moeilijkheid van de computer-tegenstander, en een nieuw "brein" maken.
-- Het slimme werk zelf staat in Bot.luau. Wil je de bot makkelijker of moeilijker maken?
-- Pas dan de getallen hieronder aan.

local ServerTypes = require(script.Parent.ServerTypes)

export type Tuning = {
	-- Seconden tussen twee keer nadenken (willekeurig tussen min en max).
	Think: { number },
	-- Hoe lang hij "schrikt" voordat hij een aanval verdedigt.
	React: { number },
	-- Kans dat hij een aanval überhaupt verdedigt (Easy laat er soms een door).
	DefendChance: number,
	-- Bij hoeveel Aura (min, max) hij zelf een aanval begint.
	PushAura: { number },
	-- Kiest de beste kaart (0) of een beetje willekeurig (hoger = meer toeval in de keuze).
	Noise: number,
	-- Spreuken alleen als ze minstens zoveel keer hun eigen Aura aan "waarde" opleveren.
	SpellValue: number,
	-- Hoeveel hij erop vertrouwt dat zijn toren een aanval zelf aankan (hoger = minder snel verdedigen).
	TowerTrust: number,
	-- Zoveel Aura houdt hij over als hij zijn aanval versterkt (voor een counter).
	Reserve: number,
	-- Hoeveel steuntroepen hij achter een tank zet.
	SupportCount: number,
	-- Slimme trucs aan of uit.
	SmartPlacement: boolean, -- tanks achteraan, schutters achter de toren, gebouwen in het midden
	SupportPush: boolean, -- zet schutters achter zijn tank
	CounterPush: boolean, -- na verdedigen meteen terugaanvallen
	FinishTowers: boolean, -- maakt een bijna kapotte toren af met een spreuk
	CardCounting: boolean, -- onthoudt welke kaarten van jou net gespeeld zijn
	Punish: boolean, -- valt aan in de andere baan als jij al je Aura hebt uitgegeven
	SpellCombos: boolean, -- bevriezen/verdoven op het goede moment, spreuk op toren + troepen
	LeadSpells: boolean, -- mikt spreuken op waar lopende troepen straks zijn (in plaats van waar ze nu staan)
}

local BotBrain = {}

BotBrain.IDLE = -1000

BotBrain.Tunings = {
	-- Makkelijk: speelt zonder plan, wacht soms lang, zet bijna alles op zijn eigen helft.
	Easy = {
		Think = { 1.0, 1.9 },
		React = { 2.0, 3.2 },
		DefendChance = 0.45,
		PushAura = { 5, 10 },
		Noise = 100,
		SpellValue = 0,
		TowerTrust = 0.5,
		Reserve = 0,
		SupportCount = 0,
		SmartPlacement = false,
		SupportPush = false,
		CounterPush = false,
		FinishTowers = false,
		CardCounting = false,
		Punish = false,
		SpellCombos = false,
		LeadSpells = false,
	},
	-- Normaal: tank + schutter, reageert op jouw aanvallen, spaart Aura voor een counter.
	Normal = {
		Think = { 0.45, 0.75 },
		React = { 0.9, 1.6 },
		DefendChance = 1,
		PushAura = { 8, 10 },
		Noise = 1.2,
		SpellValue = 1.0,
		TowerTrust = 0.5,
		Reserve = 2,
		SupportCount = 1,
		SmartPlacement = true,
		SupportPush = true,
		CounterPush = false,
		FinishTowers = true,
		CardCounting = false,
		Punish = false,
		SpellCombos = false,
		LeadSpells = false,
	},
	-- Moeilijk: beste counters, splitpush, spreuken op het juiste moment, lokken en straffen.
	Hard = {
		Think = { 0.2, 0.35 },
		React = { 0.25, 0.5 },
		DefendChance = 1,
		PushAura = { 8.5, 10 },
		Noise = 0,
		SpellValue = 1.25,
		TowerTrust = 0.6,
		Reserve = 1,
		SupportCount = 2,
		SmartPlacement = true,
		SupportPush = true,
		CounterPush = true,
		FinishTowers = true,
		CardCounting = true,
		Punish = true,
		SpellCombos = true,
		LeadSpells = true,
	},
} :: { [string]: Tuning }

function BotBrain.tuning(difficulty: string): Tuning
	return BotBrain.Tunings[difficulty] or BotBrain.Tunings.Normal
end

function BotBrain.new(difficulty: string): ServerTypes.BotBrain
	local name = if BotBrain.Tunings[difficulty] then difficulty else "Normal"
	return {
		Difficulty = name,
		ThinkTimer = 1,
		ReactTimer = BotBrain.IDLE,
		NextPushAura = 8,
		PushLane = 0,
		PushUntil = 0,
		PushAnchor = 0,
		PushSupports = 0,
		SeenPlays = {},
		LastSeen = {},
		EnemyPlays = 0,
		SkipThreat = 0,
		LastDefense = -100,
	}
end

-- Nederlandse naam voor in beeld ("Bot (Normaal)").
BotBrain.DisplayNames = {
	Easy = "Makkelijk",
	Normal = "Normaal",
	Hard = "Moeilijk",
} :: { [string]: string }

return BotBrain
