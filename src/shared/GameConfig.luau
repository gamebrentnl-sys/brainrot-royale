--!strict
-- Gedeelde instellingen die server en client allebei kunnen lezen.
-- Staat in Studio onder ReplicatedStorage > Shared > GameConfig.
-- Wil je het gevecht sneller, langer of anders? Pas dan de getallen hieronder aan.

local GameConfig = {
	GameName = "Aura Royale", -- werktitel (anime-thema); "Anime Royale" is al bezet op Roblox
	Version = "0.5.0",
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

	-- Speluitleg (tutorial) voor nieuwe spelers: een oefengevecht met uitleg stap voor stap.
	Tutorial = {
		-- false = nieuwe spelers beginnen meteen in de lobby.
		Enabled = true,
		-- Torens van de oefenbot: levens en schade (1 = normaal, 0.5 = de helft).
		EnemyTowerHp = 0.7,
		EnemyTowerDamage = 0.5,
		-- De oefenbot speelt pas na zoveel seconden vrij spel een held, daarna om de zoveel seconden.
		BotFirstDelay = 6,
		BotInterval = 12,
		-- Duurste kaart die de oefenbot mag spelen.
		BotMaxCost = 3,
		-- Kist die je krijgt als je de uitleg af hebt (of overslaat).
		RewardChest = "Golden",
	},

	-- Online 1v1: een tegenstander zoeken met ongeveer evenveel trofeeën.
	Matchmaking = {
		-- false = altijd meteen tegen de bot (zoals vroeger).
		Enabled = true,
		-- Trofee-verschil dat mag bij het begin van het zoeken; het groeit elke seconde, tot het maximum.
		StartRange = 100,
		RangeGrowthPerSecond = 40,
		MaxRange = 1000,
		-- Geen tegenstander gevonden na zoveel seconden? Dan speel je tegen de bot (in Studio sneller).
		BotFallbackTime = 25,
		StudioBotFallbackTime = 8,
		-- Spelers in andere servers zoeken (werkt alleen in de echte game, niet in Studio).
		CrossServer = true,
		-- Zo lang wacht de wedstrijd-server op beide spelers na het teleporteren.
		ArrivalTimeout = 30,
	},

	-- Vriendengevecht: speel met een code tegen een vriend. Telt niet voor trofeeën, geen kist of goud.
	FriendBattle = {
		Enabled = true,
		-- Zo lang blijft een code geldig (de maker ziet een klok en kan altijd annuleren).
		CodeTimeout = 60,
		-- Lengte van de code (letters en cijfers die je niet kunt verwarren, dus geen O/0 of I/1).
		CodeLength = 5,
	},

	-- De computer-tegenstander (als er geen echte tegenstander is). Hoe slim hij is hangt af van je trofeeën.
	Bot = {
		-- "Auto" = op trofeeën. Of zet hier "Easy", "Normal" of "Hard" om altijd tegen dat niveau te testen.
		Difficulty = "Auto",
		-- Vanaf zoveel trofeeën speelt de bot op Normaal (daaronder Makkelijk).
		NormalFrom = 300,
		-- Vanaf zoveel trofeeën speelt de bot op Moeilijk.
		HardFrom = 1000,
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
		-- Extra draai voor helden (alles behalve torens). 0 = zoals op het veld goed staat.
		CharacterYaw = 0,
		-- Extra draai van geimporteerde helden in kaartplaatjes (de kaartcamera kijkt van de andere kant).
		CardYaw = 180,
		-- Asset-ID's van geüploade modellen (naam -> ID). De server laadt ze bij het starten in ArtModels.
		-- Leeg = alleen modellen die je zelf in ArtModels hebt gezet.
		AssetIds = {
			-- Anime-helden (assets/models/heroes), geimporteerd via de Asset Manager.
			Sokkolino = 83066482722195,
			MiniMuffini = 72012603514681,
			PolpoPizzaiolo = 97052060299387,
			BoxerinoBroccolo = 88831884153502,
			LampadinaMagica = 78970415600634,
			MonopattinoMatto = 130650721751085,
			LavatrinoGigante = 134908269704336,
			PolpettaCometa = 138895559140900,
			-- Arena-kaarten (assets/models/cards), geimporteerd via de 3D Importer.
			ArmadioArmato = 101490510676357,
			Bulloni = 101060315378175,
			Buzzini = 79469795095248,
			Cannoncino = 98361509985954,
			Clippini = 87518898689786,
			Cucumbo = 71601072228748,
			Ditalini = 135729033664131,
			Donutino = 127642412864552,
			Fiammo = 97092541636778,
			Forkaroni = 99734710560007,
			Granita = 135462963116409,
			MaestroTempo = 112969845610930,
			Missilasagna = 124585686109334,
			Mortadellona = 112907321460942,
			Mozzaloon = 108350344745888,
			Pentolino = 140708523624886,
			SirCarrello = 130346463269566,
			Staplerone = 75519449541463,
			Stirella = 94434044702008,
			StregaPasta = 123401836613322,
			Telescopino = 79197346316429,
			Valigio = 113172914958053,
			Ventolone = 136821691526475,
			ZappaZappa = 114101640458966,
		} :: { [string]: number },
	},

	-- Gebakken arena in Clash Royale-stijl (gemaakt in Blender met tools/arena3d, zie BakedArena.luau).
	-- Staat er in ReplicatedStorage > ArtModels een model "Arena<nummer>" (bijv. "Arena1" voor Sakura School),
	-- of staat het ID hierboven in ImportedModels.AssetIds, dan gebruikt de game die in plaats van de arena van
	-- blokjes. Het licht zit dan al in de plaatjes; Roblox moet ze zo neutraal mogelijk laten zien.
	BakedArena = {
		Enabled = true,
		-- Camera zoals in het genre: ~55 graden schuin en een smalle lens (bijna geen perspectief).
		-- Verdwijnt de arena op een oude telefoon met lage grafische kwaliteit? Zet de lens dan wat wijder (bijv. 20).
		CameraPitch = 55,
		CameraFov = 14,
		Lighting = {
			-- Bijna al het licht komt van alle kanten tegelijk (Ambient), zodat de gebakken plaatjes niet nog een
			-- keer belicht worden. Arena te donker? Ambient hoger. Te fel of vaal? Ambient lager.
			Ambient = Color3.fromRGB(236, 236, 240),
			-- Een zwakke zon uit dezelfde hoek als in Blender (rechtsachter, hoog) geeft de troepen nog wat vorm.
			SunBrightness = 0.25,
			SunColor = Color3.fromRGB(255, 240, 220),
			-- Richting náár de zon in Roblox-assen (x = rechts, y = omhoog, z = naar jou toe).
			SunDirection = Vector3.new(0.45, 1, -0.38),
			Exposure = 0,
			-- "Retro" laat kleuren het dichtst bij het plaatje zien; "Default" is de filmische look van Roblox.
			Tonemapper = "Retro",
			Saturation = 0.04,
			Contrast = 0,
		},
	},

	-- Arena bekijken in Studio: zet hier een nummer (0 = Trainingsdojo, 1 = Sakura School, 2 = Neon City,
	-- 3 = Night Market, 4 = Volcano Dojo, 5 = Snow Shrine, 6 = Aura Colosseum) en start een gevecht.
	-- nil = de arena die bij je trofeeën hoort (de speluitleg speelt altijd in de Trainingsdojo).
	-- Werkt alleen in Studio, nooit in de echte game.
	-- Nu 1: om de gebakken Sakura School-arena (Arena1 in ArtModels) te testen. Daarna weer nil.
	StudioArena = 1 :: number?,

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
