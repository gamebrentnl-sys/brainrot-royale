--!strict
-- Alle kaarten en hun stats op één plek, zodat we kunnen balanceren zonder code te herschrijven.
-- Afstanden en snelheden zijn in "tegels" (het speelveld is 18 tegels breed en 32 lang).
-- Hoe elk poppetje eruitziet staat in src/client/CharacterModels.luau (Shape wordt daar niet meer gebruikt).
-- Alle namen en wezens zijn eigen verzinsels; geen bestaande memes.

export type TroopStats = {
	Count: number, -- hoeveel exemplaren er verschijnen
	Hp: number,
	Damage: number,
	HitSpeed: number, -- seconden tussen twee aanvallen
	Range: number, -- aanvalsafstand (rand tot rand)
	Sight: number, -- hoe ver hij vijanden opmerkt
	Speed: number, -- tegels per seconde
	Radius: number, -- grootte van de troep
	TargetsBuildingsOnly: boolean, -- true = loopt alleen op torens af
	SplashRadius: number, -- 0 = alleen het doelwit
	Ranged: boolean, -- schiet iets (voor de effecten)

	-- Uiterlijk (placeholder)
	Shape: "Ball" | "Block" | "Cylinder",
	Height: number, -- in tegels
}

export type SpellStats = {
	Radius: number,
	Damage: number,
	TowerDamageMultiplier: number, -- torens krijgen minder schade
	Delay: number, -- seconden tot inslag
}

export type Card = {
	Id: string,
	Name: string,
	Description: string,
	Cost: number,
	Color: Color3,
	Troop: TroopStats?,
	Spell: SpellStats?,
}

local list: { Card } = {
	{
		Id = "Sokkolino",
		Name = "Sokkolino",
		Description = "Boze sok met bokshandschoenen. Snel en goedkoop.",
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
		Description = "Drie kleine muffins op pootjes. Sterk in een groepje.",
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
		Name = "Polpo Pizzaiolo",
		Description = "Inktvis-kok die pizza's gooit. Raakt van afstand.",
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
		},
	},
	{
		Id = "BoxerinoBroccolo",
		Name = "Boxerino Broccolo",
		Description = "Gespierde broccoli die hard terugslaat.",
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
		Name = "Lampadina Magica",
		Description = "Toverende gloeilamp. Haar flits raakt een groepje tegelijk.",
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
		},
	},
	{
		Id = "MonopattinoMatto",
		Name = "Monopattino Matto",
		Description = "Doorgedraaide e-step. Racet recht op de torens af.",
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
		},
	},
	{
		Id = "LavatrinoGigante",
		Name = "Lavatrino Gigante",
		Description = "Reuzenwasmachine. Traag, maar heel veel levens. Gaat alleen voor torens.",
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
		},
	},
	{
		Id = "PolpettaCometa",
		Name = "Polpetta Cometa",
		Description = "Spreuk: een vlammende gehaktbal valt uit de lucht.",
		Cost = 3,
		Color = Color3.fromRGB(200, 80, 40),
		Spell = {
			Radius = 2.5,
			Damage = 380,
			TowerDamageMultiplier = 0.35,
			Delay = 1.0,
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
