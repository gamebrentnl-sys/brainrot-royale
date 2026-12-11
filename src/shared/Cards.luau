--!strict
-- Alle kaarten en hun stats op één plek, zodat we kunnen balanceren zonder code te herschrijven.
-- Afstanden en snelheden zijn in "tegels" (het speelveld is 18 tegels breed en 32 lang).
-- Hoe elk poppetje eruitziet staat in src/client/CharacterModels.luau (en CardDesigns.luau voor nieuwe kaarten).
-- Kleine eigen gimmicks per kaart ("twists") staan in src/server/Twists.luau.
-- Alle namen en wezens zijn eigen verzinsels; geen bestaande memes.
--
-- Let op: `Id` is de interne naam en verandert nooit (anders breken decks en ontwerpen).
-- `Name` is wat de speler ziet en mag je gewoon aanpassen.

export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"

-- Een troep (of gebouw) die af en toe andere troepen oproept.
export type SpawnStats = {
	CardId: string, -- welke kaart er verschijnt (gebruikt de troep-stats van die kaart)
	Count: number, -- hoeveel per keer
	Interval: number, -- seconden tussen twee keer oproepen (0 = alleen bij sterven)
	OnDeath: number?, -- hoeveel er nog verschijnen als hij sterft
}

export type TroopStats = {
	Count: number, -- hoeveel exemplaren er verschijnen
	Hp: number,
	Damage: number,
	HitSpeed: number, -- seconden tussen twee aanvallen
	Range: number, -- aanvalsafstand (rand tot rand)
	Sight: number, -- hoe ver hij vijanden opmerkt
	Speed: number, -- tegels per seconde (0 voor gebouwen)
	Radius: number, -- grootte van de troep
	TargetsBuildingsOnly: boolean, -- true = loopt alleen op torens en gebouwen af
	SplashRadius: number, -- 0 = alleen het doelwit
	Ranged: boolean, -- schiet iets (voor de effecten)

	-- Uiterlijk (placeholder)
	Shape: "Ball" | "Block" | "Cylinder",
	Height: number, -- in tegels

	-- Extra spelregels. Weglaten = staat uit.
	Flying: boolean?, -- vliegt over alles heen; alleen te raken door wie HitsAir heeft (en spreuken)
	HitsAir: boolean?, -- kan vliegende troepen aanvallen
	Building: boolean?, -- staat stil op zijn plek
	Lifetime: number?, -- gebouwen: na zoveel seconden is hij vanzelf op (verliest langzaam levens)
	MinRange: number?, -- valt niets aan dat dichterbij staat dan dit
	Kamikaze: boolean?, -- verdwijnt na zijn eerste aanval
	JumpsRiver: boolean?, -- springt over de rivier, hoeft niet via een brug
	DeathDamage: number?, -- schade rondom als hij sterft
	DeathRadius: number?,
	Spawn: SpawnStats?,
	HitSlow: number?, -- elke klap maakt doelen zoveel trager (0.35 = 35%)
	HitSlowTime: number?, -- hoe lang die vertraging duurt (seconden)
	HitStun: number?, -- elke klap verdooft doelen zoveel seconden
	RampDamage: { number }?, -- schade loopt op zolang hij hetzelfde doel raakt (vervangt Damage)
	RampTime: number?, -- seconden per stap van RampDamage
	ChargeAfter: number?, -- na zoveel tegels rechtdoor lopen laadt hij op
	ChargeSpeed: number?, -- snelheid tijdens het opladen
	ChargeDamage: number?, -- schade van de eerste klap als hij opgeladen is
	Knockback: number?, -- duwt geraakte troepen zoveel tegels weg
}

export type SpellStats = {
	Radius: number,
	Damage: number,
	TowerDamageMultiplier: number, -- torens krijgen minder schade
	Delay: number, -- seconden tot inslag
	StunTime: number?, -- verdooft alles in de cirkel
	FreezeTime: number?, -- bevriest alles in de cirkel, ook torens
	Knockback: number?, -- duwt troepen weg van het midden
	SpawnCardId: string?, -- roept troepen op bij de inslag
	SpawnCount: number?,
}

export type Card = {
	Id: string,
	Name: string,
	Description: string,
	Rarity: Rarity,
	Arena: number, -- in welke arena je hem vrijspeelt (0 = startdeck)
	Cost: number,
	Color: Color3,
	Troop: TroopStats?,
	Spell: SpellStats?,
}

local list: { Card } = {
	-- ============ Startdeck (arena 0: Training Kitchen) ============
	{
		Id = "Sokkolino",
		Name = "Sokkolino",
		Description = "Boze sok met bokshandschoenen. Wordt bij elke klap bozer.",
		Rarity = "Common",
		Arena = 0,
		Cost = 2,
		Color = Color3.fromRGB(255, 170, 60),
		Troop = {
			Count = 1,
			Hp = 340,
			Damage = 110,
			HitSpeed = 1.0,
			Range = 0.6,
			Sight = 5.5,
			Speed = 1.5,
			Radius = 0.45,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Block",
			Height = 1.2,
		},
	},
	{
		Id = "MiniMuffini",
		Name = "Mini Muffini",
		Description = "Drie kleine muffins op pootjes. Sterft er één, dan rennen de anderen sneller.",
		Rarity = "Common",
		Arena = 0,
		Cost = 3,
		Color = Color3.fromRGB(190, 120, 70),
		Troop = {
			Count = 3,
			Hp = 210,
			Damage = 75,
			HitSpeed = 1.0,
			Range = 0.5,
			Sight = 5.5,
			Speed = 1.5,
			Radius = 0.35,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Cylinder",
			Height = 0.7,
		},
	},
	{
		Id = "PolpoPizzaiolo",
		Name = "Polpo Pizza",
		Description = "Inktvis-kok die pizza's gooit. Elke 4e worp is een calzone met dubbele schade.",
		Rarity = "Common",
		Arena = 0,
		Cost = 3,
		Color = Color3.fromRGB(230, 90, 200),
		Troop = {
			Count = 1,
			Hp = 300,
			Damage = 100,
			HitSpeed = 1.1,
			Range = 5,
			Sight = 5.5,
			Speed = 1.0,
			Radius = 0.45,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = true,
			Shape = "Ball",
			Height = 1.1,
			HitsAir = true,
		},
	},
	{
		Id = "BoxerinoBroccolo",
		Name = "Brocco Boxer",
		Description = "Gespierde broccoli. Onder de helft levens slaat hij sneller.",
		Rarity = "Rare",
		Arena = 0,
		Cost = 4,
		Color = Color3.fromRGB(70, 190, 80),
		Troop = {
			Count = 1,
			Hp = 1150,
			Damage = 170,
			HitSpeed = 1.3,
			Range = 0.7,
			Sight = 5.5,
			Speed = 1.0,
			Radius = 0.6,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Ball",
			Height = 1.6,
		},
	},
	{
		Id = "LampadinaMagica",
		Name = "Lampadina",
		Description = "Toverende gloeilamp. Haar flits raakt een groepje, ook in de lucht.",
		Rarity = "Rare",
		Arena = 0,
		Cost = 4,
		Color = Color3.fromRGB(255, 235, 90),
		Troop = {
			Count = 1,
			Hp = 460,
			Damage = 115,
			HitSpeed = 1.4,
			Range = 5,
			Sight = 5.5,
			Speed = 1.0,
			Radius = 0.5,
			TargetsBuildingsOnly = false,
			SplashRadius = 1.3,
			Ranged = true,
			Shape = "Ball",
			Height = 1.4,
			HitsAir = true,
		},
	},
	{
		Id = "MonopattinoMatto",
		Name = "Scooterino",
		Description = "Doorgedraaide e-step. Springt over de rivier en racet recht op de torens af.",
		Rarity = "Rare",
		Arena = 0,
		Cost = 4,
		Color = Color3.fromRGB(80, 220, 230),
		Troop = {
			Count = 1,
			Hp = 900,
			Damage = 200,
			HitSpeed = 1.5,
			Range = 0.6,
			Sight = 5.5,
			Speed = 2.0,
			Radius = 0.5,
			TargetsBuildingsOnly = true,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Block",
			Height = 1.0,
			JumpsRiver = true,
		},
	},
	{
		Id = "LavatrinoGigante",
		Name = "Lavatrino",
		Description = "Reuzenwasmachine. Traag met heel veel levens, gaat alleen voor gebouwen. Centrifugeert als hij sterft.",
		Rarity = "Rare",
		Arena = 0,
		Cost = 5,
		Color = Color3.fromRGB(235, 235, 245),
		Troop = {
			Count = 1,
			Hp = 2700,
			Damage = 180,
			HitSpeed = 1.5,
			Range = 0.7,
			Sight = 5.5,
			Speed = 0.75,
			Radius = 0.8,
			TargetsBuildingsOnly = true,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Block",
			Height = 2.0,
			DeathDamage = 150,
			DeathRadius = 2,
		},
	},
	{
		Id = "PolpettaCometa",
		Name = "Polpetta Cometa",
		Description = "Spreuk: een vlammende gehaktbal valt uit de lucht en duwt kleine troepen weg.",
		Rarity = "Rare",
		Arena = 0,
		Cost = 4,
		Color = Color3.fromRGB(200, 80, 40),
		Spell = {
			Radius = 2.5,
			Damage = 450,
			TowerDamageMultiplier = 0.35,
			Delay = 1.0,
			Knockback = 1,
		},
	},

	-- ============ Arena 1: Pasta Plaza ============
	{
		Id = "Clippini",
		Name = "Clippini",
		Description = "Drie boze paperclips. Goedkoop, snel en prima om af te leiden.",
		Rarity = "Common",
		Arena = 1,
		Cost = 1,
		Color = Color3.fromRGB(150, 200, 255),
		Troop = {
			Count = 3,
			Hp = 60,
			Damage = 60,
			HitSpeed = 1.0,
			Range = 0.5,
			Sight = 5.5,
			Speed = 1.5,
			Radius = 0.3,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Block",
			Height = 0.7,
		},
	},
	{
		Id = "Buzzini",
		Name = "Buzzini",
		Description = "Drie muggen met propellerpetjes. Vliegen over alles heen; hun steek jeukt.",
		Rarity = "Common",
		Arena = 1,
		Cost = 3,
		Color = Color3.fromRGB(120, 120, 140),
		Troop = {
			Count = 3,
			Hp = 150,
			Damage = 70,
			HitSpeed = 1.0,
			Range = 1.6,
			Sight = 5.5,
			Speed = 1.5,
			Radius = 0.35,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = false,
			Shape = "Ball",
			Height = 0.8,
			Flying = true,
			HitsAir = true,
			HitSlow = 0.1,
			HitSlowTime = 1,
		},
	},
	{
		Id = "Pentolino",
		Name = "Pentolino",
		Description = "Steelpannetje dat met zijn hete deksel gooit. Raakt groepjes op de grond en kookt over als hij sterft.",
		Rarity = "Common",
		Arena = 1,
		Cost = 3,
		Color = Color3.fromRGB(90, 95, 110),
		Troop = {
			Count = 1,
			Hp = 280,
			Damage = 150,
			HitSpeed = 1.8,
			Range = 4.5,
			Sight = 5.5,
			Speed = 1.0,
			Radius = 0.45,
			TargetsBuildingsOnly = false,
			SplashRadius = 1.5,
			Ranged = true,
			Shape = "Cylinder",
			Height = 1.0,
			DeathDamage = 100,
			DeathRadius = 1.5,
		},
	},
	{
		Id = "Cannoncino",
		Name = "Cannoncino",
		Description = "Gebouw: kanonnetje van soepstengels dat troepen op de grond wegschiet. Leeft 30 seconden.",
		Rarity = "Common",
		Arena = 1,
		Cost = 3,
		Color = Color3.fromRGB(225, 180, 105),
		Troop = {
			Count = 1,
			Hp = 600,
			Damage = 110,
			HitSpeed = 0.8,
			Range = 5.5,
			Sight = 5.5,
			Speed = 0,
			Radius = 0.8,
			TargetsBuildingsOnly = false,
			SplashRadius = 0,
			Ranged = true,
			Shape = "Cylinder",
			Height = 1.2,
			Building = true,
			Lifetime = 30,
			DeathDamage = 50,
			DeathRadius = 2,
		},
	},
}

local byId: { [string]: Card } = {}
for _, card in list do
	byId[card.Id] = card
end

local Cards = {}

Cards.List = list

function Cards.get(id: string): Card?
	return byId[id]
end

return Cards
