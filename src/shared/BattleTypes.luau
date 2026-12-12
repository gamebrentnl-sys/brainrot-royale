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
}

export type TowerSnapshot = {
	id: string,
	hp: number,
	maxHp: number,
	alive: boolean,
	active: boolean,
}

-- kind = "hit" (aanval), "spell" (spreuk onderweg), "boom" (spreuk of ontploffing slaat in)
-- of "zone" (een plek op de grond die een tijdje iets doet)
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
	arenaTitle: string?, -- alleen bij "start": naam van de arena (bijv. "Pasta Plaza")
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
}

-- Inhoud van een geopende kist.
export type ChestReward = {
	chest: string,
	gold: number,
	gems: number,
	cards: { { id: string, count: number } },
}

return {}
