--!strict
-- Vorm van de berichten die de server naar de client stuurt.

export type UnitSnapshot = {
	id: number,
	card: string,
	side: number,
	x: number,
	y: number,
	hp: number,
	maxHp: number,
	stun: boolean?, -- verdoofd of bevroren
	slow: boolean?, -- vertraagd
	-- Alleen voor de effecten:
	charge: boolean?, -- laadt op voor een stormloop
	boost: boolean?, -- sprint even sneller (na het verlies van een maatje)
	rage: number?, -- opgebouwde woede/aura (0-3)
}

export type TowerSnapshot = {
	id: string,
	hp: number,
	maxHp: number,
	alive: boolean,
	active: boolean,
}

-- kind = "hit" (aanval), "spell" (spreuk onderweg), "boom" (spreuk of ontploffing slaat in)
-- "zone" (een plek op de grond die een tijdje iets doet) of "spawn" (een gebouw of troep roept troepen op)
export type Effect = {
	kind: string,
	side: number,
	card: string?, -- welke kaart het effect veroorzaakt
	delay: number?,
	x: number,
	y: number,
	tx: number?,
	ty: number?,
	ranged: boolean?,
	splash: number?,
	radius: number?,
	level: number?, -- trap van oplopende schade of woede (alleen voor de effecten)
	tag: string?, -- "big" (extra sterke klap) of "charge" (opgeladen stormloop-klap)
}

-- Speluitleg: welke stap de client moet uitleggen (zie client/TutorialUI.luau).
export type TutorialSnapshot = {
	step: string,
	index: number,
	cards: number, -- zoveel kaarten van je hand zijn zichtbaar
	showNext: boolean, -- "volgende kaart" zichtbaar
	frozen: boolean, -- het gevecht staat stil
}
export type Snapshot = {
	phase: string, -- "countdown", "battle", "overtime" of "ended"
	timeLeft: number,
	doubleAura: boolean,
	aura: number,
	auraRate: number,
	hand: { string },
	nextCard: string,
	crowns: { number }, -- [1] = blauw (jij), [2] = rood
	units: { UnitSnapshot },
	towers: { TowerSnapshot },
	effects: { Effect },
	tutorial: TutorialSnapshot?, -- alleen tijdens de speluitleg
}

export type BattleEvent = {
	kind: string, -- "start" of "end"
	origin: Vector3?,
	arenaName: string?,
	result: string?, -- "win", "lose" of "draw"
	crowns: { number }?,
	rewards: BattleRewards?, -- alleen bij "end"
	towerLevels: { number }?, -- alleen bij "start": [1] = jij, [2] = tegenstander
	opponentName: string?, -- alleen bij "start"
	online: boolean?, -- alleen bij "start": true = tegen een echte speler, false = tegen de bot
	friendly: boolean?, -- alleen bij "start": true = vriendengevecht (geen trofeeën, geen kist)
	arenaTitle: string?, -- alleen bij "start": naam van de arena (bijv. "Sakura School")
	arenaIndex: number?, -- alleen bij "start": welke arena je ziet (0 = Trainingsdojo, 1-6), zie ArenaThemes
}

-- Hoe het zoeken naar een tegenstander gaat (server -> client).
-- state = "searching" (aan het zoeken), "found" (gevonden, gevecht start zo), "teleporting" (op weg naar
-- de wedstrijd-server), "waiting" (in de wedstrijd-server, wachten op de ander) of "idle" (gestopt).
export type MatchStatus = {
	state: string,
	opponent: string?, -- naam van de tegenstander (bij "found")
	botIn: number?, -- seconden tot je tegen de bot speelt (bij "searching")
	message: string?, -- uitleg, bijv. waarom het zoeken stopte
}

-- Hoe het vriendengevecht gaat (server -> client).
-- state = "hosting" (je code staat klaar, wacht op je vriend), "joining" (code van je vriend wordt
-- opgezocht), "found" (vriend gevonden, gevecht start zo), "teleporting" (op weg naar een eigen server),
-- "expired" (je vriend kwam niet binnen de tijd), "error" (bijv. code bestaat niet) of "idle" (gestopt).
export type FriendStatus = {
	state: string,
	code: string?, -- bij "hosting": de code om te delen
	expiresIn: number?, -- bij "hosting": seconden tot de code verloopt
	opponent: string?, -- bij "found": naam van je vriend
	message: string?, -- bij "error": wat er misging
}

-- Wat je na een gevecht krijgt (voor het eindscherm).
export type BattleRewards = {
	trophyChange: number, -- +30, -20 of 0
	trophies: number, -- nieuwe stand
	gold: number,
	chest: string, -- soort kist die je kreeg, "" = geen
	chestsFull: boolean, -- gewonnen, maar alle kistplekken waren vol
	newArena: number, -- index van de nieuwe arena, 0 = geen
	newCards: { string }, -- kaarten die je met de nieuwe arena vrijspeelt
	passXp: number?, -- Aura Pass XP uit dit gevecht
	vipGold: number?, -- extra goud door VIP (zit al in gold)
}

-- Inhoud van een geopende kist.
export type ChestReward = {
	chest: string,
	gold: number,
	gems: number,
	cards: { { id: string, count: number } },
	title: string?, -- andere titel dan de naam van de kist (bijv. "Trofee-beloning")
}

-- Dagelijkse beloning of speeltijd-cadeau dat net gepakt is.
export type RewardResult = {
	source: string, -- "Daily", "Gift", "Road" (trofeeënweg) of "Challenge"
	index: number, -- dag 1-7, cadeau 1-6, mijlpaal van de trofeeënweg of challenge 1-3
	kind: string, -- "Gold", "Gems", "Chest" of "Cards" (bij een challenge: "Daily" of "Weekly")
	amount: number,
	gold: number?, -- challenge: goud
	gems: number?, -- challenge: gems
	chest: ChestReward?, -- als het een kist of kaarten waren: wat erin zat (al gegeven)
}

-- Beloning uit de Aura Pass die net gepakt is (een kist komt via ChestOpened).
export type PassClaim = {
	track: string, -- "Free" of "Premium"
	tier: number,
	kind: string, -- "Gold", "Gems", "Chest", "Cards", "Card", "Skin" of "Emote"
	amount: number,
	id: string, -- kaart-, skin- of emote-id (of soort kist)
}

return {}
