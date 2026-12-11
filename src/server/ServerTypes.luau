--!strict
-- Types die alleen de server gebruikt tijdens een gevecht.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)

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
}

export type SideState = {
	Side: number,
	IsBot: boolean,
	Player: Player?,
	Aura: number,
	Hand: { string },
	Queue: { string }, -- kaarten die nog komen; [1] is de volgende
	Crowns: number,
}

export type PendingSpell = {
	Side: number,
	X: number,
	Y: number,
	Radius: number,
	Damage: number,
	TowerDamageMultiplier: number,
	Timer: number,
}

export type BotBrain = {
	ThinkTimer: number,
	ReactTimer: number,
	NextPushAura: number,
}

export type Battle = {
	Origin: Vector3,
	ArenaName: string,
	Arena: Folder?,
	Phase: string, -- "countdown", "battle", "overtime", "ended"
	TimeLeft: number,
	Entities: { Entity },
	NextId: number,
	Sides: { SideState },
	Effects: { BattleTypes.Effect },
	PendingSpells: { PendingSpell },
	Destroyed: { [string]: boolean },
	Result: number?, -- winnende side, 0 = gelijkspel, nil = nog bezig
	EndAnnounced: boolean,
	Bot: BotBrain,
}

return {}
