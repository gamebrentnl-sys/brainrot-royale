--!strict
-- Het "geluidsprofiel" van elke kaart: hoe hij praat, loopt, uithaalt, raakt en valt.
-- BattleAudio.luau leest dit en speelt het af. Alleen geluid, de spelregels staan in Cards.luau.
--
-- Zo werkt het, net als bij de grote kaartspellen: elk wezen moet je met je ogen dicht
-- kunnen herkennen. Daarom heeft elke troep:
--   voice  = zijn eigen kreetje uit Japanse lettergrepen (Ha, Ki, Yo, Shi, Ra), bij het neerzetten.
--   notes  = op welke noot elke lettergreep klinkt (halve tonen vanaf C, altijd uit C-groot
--            pentatonisch: ... -12, -10, -8, -5, -3, 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24).
--            Laag = groot en stoer, hoog = klein en schattig. Hurt/Die gebruiken de eerste noot.
--   shout  = extra kreet na het zinnetje ("VoiceLaugh" = "fufufu", voor sluwe/gemene kaarten).
--   yell   = kans (0-1) op een strijdkreet bij een klap.
--   step   = voetstappen: "StepLight", "StepHeavy", "StepWheel" of "StepBuzz" (vliegers).
--   windup = aanloopgeluid vlak vóór de volgende klap ("WindupWhoosh", "WindupBig", "WindupMagic").
--   attack (+ attackLayer) = het geluid van de klap of het schot, met eventueel een materiaal erbovenop.
--   impact (+ impactLayer) = geluid als een projectiel aankomt.
--   pitch  = toonhoogte van klap/schot (1 = normaal).
-- Spreuken: cast = bij het werpen, boom = extra bij de inslag, fall = fluit die eindigt op de inslag.
-- Legendarische kaarten krijgen automatisch een eigen fanfare (LegendaryArrive).
--
-- Een kaart die hier niet staat, krijgt automatisch iets passends uit zijn stats.

export type Profile = {
	voice: { string }?,
	notes: { number }?,
	shout: string?,
	yell: number?,
	step: string?,
	windup: string?,
	attack: string?,
	attackLayer: string?,
	impact: string?,
	impactLayer: string?,
	pitch: number?,
	cast: string?,
	boom: string?,
	fall: boolean?,
}

local CardSounds: { [string]: Profile } = {
	-- Startdeck
	Sokkolino = {
		voice = { "Yo", "Shi", "Ha" }, -- "Yosh! Ha!"
		notes = { 4, 7, 9 },
		yell = 0.15,
		step = "StepLight",
		attack = "HitLight",
		pitch = 1.1,
	},
	MiniMuffini = {
		voice = { "Shi", "Ra", "Shi" },
		notes = { 14, 16, 19 },
		step = "StepLight",
		attack = "HitBite",
		attackLayer = "HitSquish",
		pitch = 1.15,
	},
	PolpoPizzaiolo = {
		voice = { "Ra", "Ha", "Ra", "Ki" },
		notes = { 0, 4, 2, 7 },
		step = "StepLight",
		attack = "ShotThrow",
		impact = "ImpactSmall",
		impactLayer = "HitSquish",
	},
	BoxerinoBroccolo = {
		voice = { "Ha", "Yo", "Ha" },
		notes = { -5, -3, -5 },
		yell = 0.3,
		step = "StepHeavy",
		windup = "WindupWhoosh",
		attack = "HitHeavy",
		pitch = 1.05,
	},
	LampadinaMagica = {
		voice = { "Ki", "Shi", "Ki" },
		notes = { 9, 12, 16 },
		step = "StepLight",
		windup = "WindupMagic",
		attack = "ShotMagic",
		impact = "ImpactSmall",
	},
	MonopattinoMatto = {
		voice = { "Ki", "Ki", "Yo" },
		notes = { 7, 7, 4 },
		shout = "VoiceLaugh",
		step = "StepWheel",
		attack = "HitBonk",
		attackLayer = "HitMetal",
		pitch = 0.9,
	},
	LavatrinoGigante = {
		voice = { "Ha", "Ra", "Ha" },
		notes = { -12, -10, -12 },
		step = "StepHeavy",
		windup = "WindupBig",
		attack = "HitHeavy",
		attackLayer = "HitMetal",
		pitch = 0.8,
	},
	PolpettaCometa = { fall = true, boom = "HitSquish" },

	-- Pasta Plaza en verder
	Clippini = {
		voice = { "Ki" },
		notes = { 19 },
		step = "StepLight",
		attack = "HitBlade",
		attackLayer = "HitMetal",
		pitch = 1.2,
	},
	Buzzini = {
		voice = { "Shi" },
		notes = { 24 },
		step = "StepBuzz",
		attack = "HitBite",
		pitch = 1.35,
	},
	Pentolino = {
		voice = { "Yo", "Ra" },
		notes = { 7, 4 },
		step = "StepLight",
		attack = "ShotLob",
		impact = "HitBonk",
		impactLayer = "HitMetal",
	},
	Cannoncino = { attack = "ShotCannon", attackLayer = "HitWood", impact = "ImpactSmall" },
	Forkaroni = { boom = "HitMetal" },
	Ventolone = {
		voice = { "Ra", "Ra", "Ha" },
		notes = { -3, 0, -5 },
		step = "StepHeavy",
		attack = "HitHeavy",
		attackLayer = "WindupWhoosh",
		pitch = 0.95,
	},
	Staplerone = { attack = "HitMetal", pitch = 0.8 },
	Cucumbo = {
		voice = { "Yo", "Yo", "Shi" },
		notes = { 2, 2, -3 },
		step = "StepLight",
		attack = "ShotThrow",
		impact = "ImpactSmall",
		pitch = 1.35,
	},
	ZappaZappa = { cast = "VoiceLaugh" },
	Fiammo = {
		voice = { "Ki", "Ha" },
		notes = { 12, 7 },
		shout = "VoiceLaugh",
		step = "StepLight",
	},
	Ditalini = {
		voice = { "Ki" },
		notes = { 21 },
		step = "StepLight",
		attack = "HitBite",
		attackLayer = "HitWood",
		pitch = 1.3,
	},
	Valigio = { boom = "SpellPop" },
	Bulloni = {
		voice = { "Yo", "Ki" },
		notes = { 9, 12 },
		step = "StepLight",
		attack = "HitMetal",
		pitch = 1.1,
	},
	Stirella = { attack = "SteamHiss" },
	Donutino = {
		voice = { "Ra", "Shi", "Ra" },
		notes = { 12, 9, 12 },
		step = "StepBuzz",
		attack = "SteamHiss",
		impact = "ImpactSmall",
		pitch = 1.3,
	},
	StregaPasta = {
		voice = { "Shi", "Ra", "Yo", "Shi" },
		notes = { 9, 7, 4, 0 },
		shout = "VoiceLaugh",
		step = "StepLight",
		windup = "WindupMagic",
		attack = "ShotMagic",
		impact = "HitSquish",
		pitch = 0.85,
	},
	Mortadellona = { attack = "ShotLob", attackLayer = "HitWood", impact = "HitSquish" },
	Missilasagna = { cast = "SpellRocket", fall = true },
	Mozzaloon = {
		voice = { "Ra", "Ha" },
		notes = { -3, -5 },
		step = "StepBuzz",
		attack = "HitSquish",
		attackLayer = "ExplosionSmall",
		pitch = 0.9,
	},
	ArmadioArmato = {
		voice = { "Ha", "Yo", "Ha", "Ra" },
		notes = { -12, -8, -5, -12 },
		yell = 0.25,
		step = "StepHeavy",
		windup = "WindupBig",
		attack = "HitHeavy",
		attackLayer = "HitWood",
		pitch = 0.85,
	},

	-- Legendarisch
	MaestroTempo = {
		voice = { "Ki", "Yo", "Ki", "Yo" },
		notes = { 0, 7, 0, 7 },
		step = "StepLight",
		windup = "WindupMagic",
		attack = "ShotMagic",
		attackLayer = "ClockTick",
		impact = "ImpactSmall",
	},
	Telescopino = {
		voice = { "Shi", "Ki", "Ra" },
		notes = { 16, 19, 24 },
		step = "StepLight",
		windup = "WindupMagic",
		attack = "ShotStar",
		impact = "ImpactSmall",
	},
	SirCarrello = {
		voice = { "Ha", "Ra", "Yo", "Ha" },
		notes = { 0, 4, 7, 12 },
		yell = 0.2,
		step = "StepWheel",
		attack = "HitHeavy",
		attackLayer = "HitWood",
	},
}

return CardSounds
