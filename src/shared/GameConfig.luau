--!strict
-- Gedeelde instellingen die server en client allebei kunnen lezen.
-- Staat in Studio onder ReplicatedStorage > Shared > GameConfig.
-- Wil je het gevecht sneller, langer of anders? Pas dan de getallen hieronder aan.

local GameConfig = {
	GameName = "Brainrot Royale",
	Version = "0.3.0",
	ResourceName = "Aura",

	Battle = {
		-- Hoe vaak de server het gevecht uitrekent (in seconden). 0.1 = 10 keer per seconde.
		TickRate = 0.1,
		-- Aftellen voor het gevecht begint.
		CountdownTime = 3,
		-- Normale speeltijd en overtime, in seconden.
		MatchTime = 180,
		OvertimeTime = 60,
		-- In de laatste zoveel seconden van de normale tijd (en in overtime) laadt Aura 2x zo snel.
		DoubleAuraTime = 60,
		StartAura = 5,
		MaxAura = 10,
		-- 1 Aura per 2,8 seconden.
		AuraPerSecond = 1 / 2.8,
		HandSize = 4,
		-- Hoe lang een troep stilstaat na het neerzetten.
		DeployTime = 1,
	},

	Towers = {
		Side = { Hp = 2000, Damage = 80, HitSpeed = 0.8, Range = 7, Radius = 1.5 },
		King = { Hp = 3200, Damage = 90, HitSpeed = 1.0, Range = 7, Radius = 2 },
	},

	-- Echte 3D-modellen (AI-test). Staat dit aan en staat er in Studio een model in
	-- ReplicatedStorage > ArtModels (bijv. "SideTower" of "PolpoPizzaiolo"), dan gebruikt de game dat model
	-- in plaats van de blokjes-versie. Zet Enabled op false om terug te gaan.
	ImportedModels = {
		Enabled = true,
		-- Kijkt een model na het importeren de verkeerde kant op? Zet dit dan op 180 (graden).
		Yaw = 0,
		-- Asset-ID's van geüploade modellen (naam -> ID). De server laadt ze bij het starten in ArtModels.
		-- Leeg = alleen modellen die je zelf in ArtModels hebt gezet.
		AssetIds = {
			SideTower = 122242576363188,
			PolpoPizzaiolo = 101481054452590,
		} :: { [string]: number },
	},

	-- Kleuren van de twee teams.
	TeamColors = {
		[1] = Color3.fromRGB(60, 140, 255), -- Blauw: jij (onder)
		[2] = Color3.fromRGB(240, 70, 80), -- Rood: tegenstander (boven)
	},

	-- Het startdeck van 8 kaarten voor nieuwe spelers (zie Cards).
	StarterDeck = {
		"Sokkolino",
		"MiniMuffini",
		"PolpoPizzaiolo",
		"BoxerinoBroccolo",
		"LampadinaMagica",
		"MonopattinoMatto",
		"LavatrinoGigante",
		"PolpettaCometa",
	},

	-- Testdeck: staat TestDeckInStudio op true, dan speel je in Studio met dit deck in plaats van je
	-- eigen deck uit de lobby (ook met kaarten die je nog niet hebt). Handig om nieuwe kaarten te testen.
	-- Zet er precies 8 kaart-Id's in (de Id's staan in Cards.luau).
	TestDeckInStudio = false,
	PlayerDeck = {
		"Forkaroni",
		"Ventolone",
		"Staplerone",
		"Cucumbo",
		"ZappaZappa",
		"Fiammo",
		"Ditalini",
		"Valigio",
	},

	-- Het deck van de computer-tegenstander.
	BotDeck = {
		"Bulloni",
		"Stirella",
		"Donutino",
		"StregaPasta",
		"Mozzaloon",
		"ArmadioArmato",
		"Telescopino",
		"SirCarrello",
	},
}

return GameConfig
