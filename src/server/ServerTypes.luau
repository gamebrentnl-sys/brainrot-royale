--!strict
-- Types die alleen de server gebruikt tijdens een gevecht.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Cards = require(ReplicatedStorage.Shared.Cards)

-- Een "entity" is alles wat levens heeft op het veld: troepen én torens.
export type Entity = {
	Id: number,
	TowerId: string, -- "" voor troepen
	IsTower: boolean,
	IsKing: boolean,
	CardId: string, -- "" voor torens
	Side: number,
	X: number,
	Y: number,
	Radius: number,
	Hp: number,
	MaxHp: number,
	Alive: boolean,
	Damage: number,
	HitSpeed: number,
	Range: number,
	Sight: number,
	Speed: number,
	TargetsBuildingsOnly: boolean,
	SplashRadius: number,
	Ranged: boolean,
	Active: boolean, -- de koningstoren "slaapt" tot hij geraakt wordt of een zijtoren valt
	DeployTimer: number,
	Cooldown: number,
	Target: Entity?,
	Locked: boolean, -- true = staat stil en valt aan
	Power: number, -- sterkte door het kaartlevel (1 = level 1, 1.1 = level 2, ...)

	-- Extra spelregels uit de kaart (nil voor torens).
	Troop: Cards.TroopStats?,
	Flying: boolean,
	HitsAir: boolean,
	IsBuilding: boolean,
	-- Toestand tijdens het gevecht.
	StunTimer: number, -- > 0 = verdoofd of bevroren
	SlowTimer: number,
	SlowAmount: number,
	SpawnTimer: number,
	ChargeDistance: number,
	Charging: boolean,
	RampTarget: Entity?,
	RampTimer: number,
	DeathHandled: boolean,
	-- Vrij geheugen voor twists (zie Twists.luau), bijvoorbeeld een teller.
	TwistState: { [string]: number },
}

export type SideState = {
	Side: number,
	IsBot: boolean,
	Player: Player?,
	Aura: number,
	Hand: { string },
	Queue: { string }, -- kaarten die nog komen; [1] is de volgende
	Crowns: number,
	Levels: { [string]: number }, -- level per kaart-Id
	BaseLevel: number, -- level voor kaarten die niet in Levels staan (bijv. opgeroepen troepjes)
	Deck: { string }, -- het deck waarmee deze kant begon (voor de gevechtsgeschiedenis)
	Plays: { [string]: number }, -- hoe vaak elke kaart is gespeeld in dit gevecht
	Kills: number, -- vijandelijke troepen verslagen (voor challenges)
	Towers: number, -- vijandelijke torens vernietigd (voor challenges)
}

-- Wat een kant meeneemt naar een gevecht: deck, kaartlevels en torenlevel.
export type SideSetup = {
	Deck: { string },
	Levels: { [string]: number },
	BaseLevel: number,
	TowerLevel: number,
}

export type PendingSpell = {
	Side: number,
	CardId: string,
	X: number,
	Y: number,
	Spell: Cards.SpellStats,
	Timer: number,
}

-- Een plek op de grond die een tijdje iets doet (brandplek, gladde vlek).
export type Zone = {
	Side: number, -- van wie de zone is; raakt alleen vijanden
	X: number,
	Y: number,
	Radius: number,
	Timer: number, -- hoe lang hij nog blijft
	DamagePerSecond: number,
	Slow: number, -- 0.2 = 20% trager zolang je erin staat
	HitsAir: boolean,
}

-- Het "brein" van de computer-tegenstander (zie Bot.luau en BotBrain.luau).
-- Alle plekken die de bot onthoudt zijn in zijn eigen beeld: zijn eigen kant onderaan.
export type BotBrain = {
	Difficulty: string, -- "Easy", "Normal" of "Hard"
	ThinkTimer: number, -- tijd tot hij weer nadenkt
	ReactTimer: number, -- > 0 = hij heeft een aanval gezien en "denkt na"; IDLE = niets gezien
	NextPushAura: number, -- bij zoveel Aura begint hij een aanval
	PushLane: number, -- 0 = geen aanval bezig, 1 = linkerbaan, 2 = rechterbaan (in zijn eigen beeld)
	PushUntil: number, -- battle.Clock waarop de aanval "op" is
	PushAnchor: number, -- Id van de tank/aanvaller die de aanval leidt (0 = geen)
	PushSupports: number, -- hoeveel steuntroepen er al achter de aanval staan
	SeenPlays: { [string]: number }, -- hoe vaak hij elke vijandelijke kaart al zag
	LastSeen: { [string]: number }, -- vijandelijke kaart -> bij welke zet hij hem het laatst zag
	EnemyPlays: number, -- hoeveel kaarten de vijand in totaal speelde
	SkipThreat: number, -- Easy: battle.Clock tot wanneer hij een aanval expres negeert
	LastDefense: number, -- battle.Clock van zijn laatste verdediging
}

-- Speluitleg (tutorial): welke stap, wat de speler al mag en of het gevecht stilstaat.
export type TutorialState = {
	Step: string,
	Index: number, -- telt op bij elke nieuwe stap (zo ziet de client dat er iets veranderd is)
	StepTime: number, -- seconden in deze stap (alleen als het gevecht loopt)
	Cards: number, -- hoeveel kaarten van je hand je mag gebruiken (2 of 4)
	ShowNext: boolean, -- "volgende kaart" al laten zien?
	Frozen: boolean, -- true = het gevecht staat stil tot de speler iets doet
	WaitPlay: boolean, -- true = wacht tot de speler een kaart speelt
	Played: number, -- hoeveel kaarten de speler heeft gespeeld
	PlayedAtStart: number, -- Played bij het begin van deze stap
	BotTimer: number,
	CrownShown: boolean,
}

export type Battle = {
	Origin: Vector3,
	ArenaName: string,
	Arena: Folder?,
	Phase: string, -- "countdown", "battle", "overtime", "ended"
	TimeLeft: number,
	Clock: number, -- seconden sinds het begin van het gevecht
	Entities: { Entity },
	NextId: number,
	Sides: { SideState },
	Effects: { BattleTypes.Effect },
	PendingSpells: { PendingSpell },
	Zones: { Zone },
	Destroyed: { [string]: boolean },
	Result: number?, -- winnende side, 0 = gelijkspel, nil = nog bezig
	EndAnnounced: boolean,
	Bot: BotBrain,
	Tutorial: TutorialState?, -- alleen bij de speluitleg
}

return {}
