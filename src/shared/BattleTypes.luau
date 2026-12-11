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
}

export type TowerSnapshot = {
	id: string,
	hp: number,
	maxHp: number,
	alive: boolean,
	active: boolean,
}

-- kind = "hit" (aanval), "spell" (spreuk onderweg) of "boom" (spreuk slaat in)
export type Effect = {
	kind: string,
	side: number,
	x: number,
	y: number,
	tx: number?,
	ty: number?,
	ranged: boolean?,
	splash: number?,
	radius: number?,
	delay: number?,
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
}

return {}
