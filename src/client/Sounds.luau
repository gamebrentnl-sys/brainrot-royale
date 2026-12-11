--!strict
-- Alle geluiden en muziek van het spel op één plek.
--
-- De geluiden zelf zijn 100% eigen werk: ze worden gemaakt door tools/audio/generate.py
-- (geen samples of muziek van anderen). De .ogg-bestanden staan in assets/audio/.
-- Na het uploaden naar Roblox (Asset Manager > Import) zet je hier het asset-ID neer.
-- Een leeg Id ("") betekent: nog niet geüpload, dan speelt dat geluid gewoon niet.
--
-- Group  = welke volumeknop erbij hoort: "Music", "SFX" of "UI".
-- Volume = basisvolume (0 tot 1).
-- Voices = hoeveel keer hetzelfde geluid tegelijk mag klinken.
-- Gap    = minimale tijd (seconden) tussen twee keer starten, zodat 10 klappen tegelijk geen herrie worden.

export type SoundDef = {
	Id: string,
	Group: "Music" | "SFX" | "UI",
	Volume: number,
	Voices: number?,
	Gap: number?,
	Looped: boolean?,
}

local Sounds: { [string]: SoundDef } = {
	-- Menu en kaarten
	UiClick = { Id = "", Group = "UI", Volume = 0.5, Voices = 3, Gap = 0.03 },
	UiOpen = { Id = "", Group = "UI", Volume = 0.5, Voices = 2 },
	CardSelect = { Id = "", Group = "UI", Volume = 0.55, Voices = 2, Gap = 0.03 },
	CardDeny = { Id = "", Group = "UI", Volume = 0.5, Voices = 1, Gap = 0.2 },

	-- Neerzetten en spreuken
	Deploy = { Id = "", Group = "SFX", Volume = 0.6, Voices = 3, Gap = 0.05 },
	DeployHeavy = { Id = "", Group = "SFX", Volume = 0.75, Voices = 2, Gap = 0.1 },
	SpellCast = { Id = "", Group = "SFX", Volume = 0.55, Voices = 2, Gap = 0.1 },

	-- Aanvallen van troepen
	HitLight = { Id = "", Group = "SFX", Volume = 0.35, Voices = 4, Gap = 0.04 },
	HitHeavy = { Id = "", Group = "SFX", Volume = 0.5, Voices = 3, Gap = 0.06 },
	HitBlade = { Id = "", Group = "SFX", Volume = 0.35, Voices = 4, Gap = 0.04 },
	HitBonk = { Id = "", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.05 },
	HitBite = { Id = "", Group = "SFX", Volume = 0.3, Voices = 4, Gap = 0.04 },
	ShotThrow = { Id = "", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.05 },
	ShotMagic = { Id = "", Group = "SFX", Volume = 0.4, Voices = 3, Gap = 0.06 },
	ShotCannon = { Id = "", Group = "SFX", Volume = 0.45, Voices = 2, Gap = 0.08 },
	ShotLob = { Id = "", Group = "SFX", Volume = 0.4, Voices = 3, Gap = 0.06 },
	TowerShot = { Id = "", Group = "SFX", Volume = 0.22, Voices = 3, Gap = 0.08 },
	ImpactSmall = { Id = "", Group = "SFX", Volume = 0.25, Voices = 4, Gap = 0.04 },

	-- Ontploffingen en speciale effecten
	Explosion = { Id = "", Group = "SFX", Volume = 0.8, Voices = 2, Gap = 0.1 },
	ExplosionSmall = { Id = "", Group = "SFX", Volume = 0.55, Voices = 3, Gap = 0.08 },
	Freeze = { Id = "", Group = "SFX", Volume = 0.6, Voices = 1, Gap = 0.2 },
	Zap = { Id = "", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },
	Zone = { Id = "", Group = "SFX", Volume = 0.45, Voices = 2, Gap = 0.15 },
	Knockback = { Id = "", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },

	-- Verslagen troepen
	DeathPoof = { Id = "", Group = "SFX", Volume = 0.4, Voices = 4, Gap = 0.05 },
	DeathBig = { Id = "", Group = "SFX", Volume = 0.6, Voices = 2, Gap = 0.1 },

	-- Torens en kronen
	TowerDestroyed = { Id = "", Group = "SFX", Volume = 0.9, Voices = 2 },
	KingAwake = { Id = "", Group = "SFX", Volume = 0.7, Voices = 1, Gap = 0.5 },
	CrownGet = { Id = "", Group = "SFX", Volume = 0.75, Voices = 1 },
	CrownLost = { Id = "", Group = "SFX", Volume = 0.65, Voices = 1 },
	AuraFull = { Id = "", Group = "UI", Volume = 0.35, Voices = 1, Gap = 1 },

	-- Verloop van het gevecht
	CountdownTick = { Id = "", Group = "SFX", Volume = 0.6, Voices = 1 },
	CountdownGo = { Id = "", Group = "SFX", Volume = 0.75, Voices = 1 },
	ClockTick = { Id = "", Group = "SFX", Volume = 0.45, Voices = 1 },
	DoubleAura = { Id = "", Group = "SFX", Volume = 0.7, Voices = 1 },
	Overtime = { Id = "", Group = "SFX", Volume = 0.75, Voices = 1 },
	MatchEnd = { Id = "", Group = "SFX", Volume = 0.7, Voices = 1 },
	Win = { Id = "", Group = "Music", Volume = 0.8, Voices = 1 },
	Lose = { Id = "", Group = "Music", Volume = 0.8, Voices = 1 },
	Draw = { Id = "", Group = "Music", Volume = 0.8, Voices = 1 },

	-- Muziek (loopt naadloos rond)
	MusicBattle = { Id = "", Group = "Music", Volume = 0.35, Looped = true },
	MusicTension = { Id = "", Group = "Music", Volume = 0.4, Looped = true },
}

return Sounds
