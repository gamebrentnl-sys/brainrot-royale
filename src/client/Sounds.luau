--!strict
-- Alle geluiden en muziek van het spel op één plek.
--
-- De geluiden zelf zijn 100% eigen werk: ze worden gemaakt door tools/audio/generate.py
-- (geen samples of muziek van anderen). De .ogg-bestanden staan in assets/audio/.
-- Ze zijn op 11-12-2026 geüpload via de Asset Manager (account van de eigenaar) en gecontroleerd:
-- elk ID laadt en heeft dezelfde lengte als het bestand.
-- Een nieuw geluid? Upload het, zet het ID hieronder. Een leeg Id ("") betekent: speelt (nog) niet.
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
	UiClick = { Id = "rbxassetid://137875664069022", Group = "UI", Volume = 0.5, Voices = 3, Gap = 0.03 },
	UiOpen = { Id = "rbxassetid://125369308652172", Group = "UI", Volume = 0.5, Voices = 2 },
	CardSelect = { Id = "rbxassetid://81522367129426", Group = "UI", Volume = 0.55, Voices = 2, Gap = 0.03 },
	CardDeny = { Id = "rbxassetid://126853930452216", Group = "UI", Volume = 0.5, Voices = 1, Gap = 0.2 },

	-- Neerzetten en spreuken
	Deploy = { Id = "rbxassetid://79879225310535", Group = "SFX", Volume = 0.6, Voices = 3, Gap = 0.05 },
	DeployHeavy = { Id = "rbxassetid://109450996766623", Group = "SFX", Volume = 0.75, Voices = 2, Gap = 0.1 },
	SpellCast = { Id = "rbxassetid://110869869467691", Group = "SFX", Volume = 0.55, Voices = 2, Gap = 0.1 },

	-- Aanvallen van troepen
	HitLight = { Id = "rbxassetid://83276219939947", Group = "SFX", Volume = 0.35, Voices = 4, Gap = 0.04 },
	HitHeavy = { Id = "rbxassetid://136490584994243", Group = "SFX", Volume = 0.5, Voices = 3, Gap = 0.06 },
	HitBlade = { Id = "rbxassetid://91679802458064", Group = "SFX", Volume = 0.35, Voices = 4, Gap = 0.04 },
	HitBonk = { Id = "rbxassetid://109478820006220", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.05 },
	HitBite = { Id = "rbxassetid://111609026415025", Group = "SFX", Volume = 0.3, Voices = 4, Gap = 0.04 },
	ShotThrow = { Id = "rbxassetid://131219380067381", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.05 },
	ShotMagic = { Id = "rbxassetid://105206196792607", Group = "SFX", Volume = 0.4, Voices = 3, Gap = 0.06 },
	ShotCannon = { Id = "rbxassetid://131866467382120", Group = "SFX", Volume = 0.45, Voices = 2, Gap = 0.08 },
	ShotLob = { Id = "rbxassetid://129330439612535", Group = "SFX", Volume = 0.4, Voices = 3, Gap = 0.06 },
	TowerShot = { Id = "rbxassetid://135847578363802", Group = "SFX", Volume = 0.22, Voices = 3, Gap = 0.08 },
	ImpactSmall = { Id = "rbxassetid://107824032740964", Group = "SFX", Volume = 0.25, Voices = 4, Gap = 0.04 },

	-- Ontploffingen en speciale effecten
	Explosion = { Id = "rbxassetid://101476054528808", Group = "SFX", Volume = 0.8, Voices = 2, Gap = 0.1 },
	ExplosionSmall = { Id = "rbxassetid://72378705278624", Group = "SFX", Volume = 0.55, Voices = 3, Gap = 0.08 },
	Freeze = { Id = "rbxassetid://79470690368702", Group = "SFX", Volume = 0.6, Voices = 1, Gap = 0.2 },
	Zap = { Id = "rbxassetid://138533606896847", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },
	Zone = { Id = "rbxassetid://79605921334847", Group = "SFX", Volume = 0.45, Voices = 2, Gap = 0.15 },
	Knockback = { Id = "rbxassetid://113655059021855", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },

	-- Verslagen troepen
	DeathPoof = { Id = "rbxassetid://135161327309755", Group = "SFX", Volume = 0.4, Voices = 4, Gap = 0.05 },
	DeathBig = { Id = "rbxassetid://72253507398735", Group = "SFX", Volume = 0.6, Voices = 2, Gap = 0.1 },

	-- Torens en kronen
	TowerDestroyed = { Id = "rbxassetid://104372458590134", Group = "SFX", Volume = 0.9, Voices = 2 },
	KingAwake = { Id = "rbxassetid://111325174951536", Group = "SFX", Volume = 0.7, Voices = 1, Gap = 0.5 },
	CrownGet = { Id = "rbxassetid://137678464315538", Group = "SFX", Volume = 0.75, Voices = 1 },
	CrownLost = { Id = "rbxassetid://108129457079189", Group = "SFX", Volume = 0.65, Voices = 1 },

	-- Verloop van het gevecht
	CountdownGo = { Id = "rbxassetid://98141321025081", Group = "SFX", Volume = 0.75, Voices = 1 },
	ClockTick = { Id = "rbxassetid://122257758683806", Group = "SFX", Volume = 0.45, Voices = 1 },
	DoubleAura = { Id = "rbxassetid://139870426768378", Group = "SFX", Volume = 0.7, Voices = 1 },
	Overtime = { Id = "rbxassetid://116103987342368", Group = "SFX", Volume = 0.75, Voices = 1 },
	MatchEnd = { Id = "rbxassetid://100836801640692", Group = "SFX", Volume = 0.7, Voices = 1 },
	Win = { Id = "rbxassetid://110172993844105", Group = "Music", Volume = 0.8, Voices = 1 },
	Lose = { Id = "rbxassetid://135687177685991", Group = "Music", Volume = 0.8, Voices = 1 },
	Draw = { Id = "rbxassetid://110126007436342", Group = "Music", Volume = 0.8, Voices = 1 },

	-- Noten in C (de code stemt ze naar andere toonhoogtes, voor toonladders en beloningen)
	NoteMarimba = { Id = "rbxassetid://140048543216812", Group = "SFX", Volume = 0.28, Voices = 6, Gap = 0.02 },
	NoteBell = { Id = "rbxassetid://100893802874982", Group = "SFX", Volume = 0.22, Voices = 6, Gap = 0.02 },

	-- Personages. Stemmen (set v4, anime, tools/audio/anime_sfx.py): Japanse lettergrepen
	-- ("ha", "ki", "yo", "shi", "ra") die BattleAudio per held tot een eigen kreetje rijgt.
	-- LET OP: tot de v4-bestanden geüpload zijn, staan hier nog de ID's van de oude
	-- brainrot-lettergrepen (Ba, Ti, Ko, Lu, Me), zodat er niets stil valt.
	VoiceHa = { Id = "rbxassetid://125724329711574", Group = "SFX", Volume = 0.45, Voices = 4, Gap = 0.03 },
	VoiceKi = { Id = "rbxassetid://119062333824752", Group = "SFX", Volume = 0.42, Voices = 4, Gap = 0.03 },
	VoiceYo = { Id = "rbxassetid://106128464295409", Group = "SFX", Volume = 0.45, Voices = 4, Gap = 0.03 },
	VoiceRa = { Id = "rbxassetid://128746270320244", Group = "SFX", Volume = 0.42, Voices = 4, Gap = 0.03 },
	VoiceShi = { Id = "rbxassetid://134818125228551", Group = "SFX", Volume = 0.42, Voices = 4, Gap = 0.03 },
	-- Kreten (v4): "ngh!" (geraakt), "gwaah..." (verslagen), kiai "hyaaah!", "fufufu" (lachje).
	VoiceHurt = { Id = "rbxassetid://76210772677580", Group = "SFX", Volume = 0.3, Voices = 3, Gap = 0.12 },
	VoiceDie = { Id = "rbxassetid://85835992412020", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.12 },
	VoiceYell = { Id = "rbxassetid://132463942845102", Group = "SFX", Volume = 0.4, Voices = 2, Gap = 0.25 },
	VoiceLaugh = { Id = "rbxassetid://131836181428562", Group = "SFX", Volume = 0.4, Voices = 2, Gap = 0.3 },
	-- Materialen, aanloop en bewegen
	HitMetal = { Id = "rbxassetid://71943663085489", Group = "SFX", Volume = 0.3, Voices = 4, Gap = 0.04 },
	HitSquish = { Id = "rbxassetid://90086336033072", Group = "SFX", Volume = 0.35, Voices = 4, Gap = 0.04 },
	HitWood = { Id = "rbxassetid://89081409637455", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.05 },
	WindupWhoosh = { Id = "rbxassetid://82227504658391", Group = "SFX", Volume = 0.3, Voices = 3, Gap = 0.08 },
	WindupBig = { Id = "rbxassetid://118819044103732", Group = "SFX", Volume = 0.4, Voices = 2, Gap = 0.15 },
	WindupMagic = { Id = "rbxassetid://137733547626167", Group = "SFX", Volume = 0.25, Voices = 3, Gap = 0.1 },
	StepLight = { Id = "rbxassetid://82361661198812", Group = "SFX", Volume = 0.18, Voices = 4, Gap = 0.05 },
	StepHeavy = { Id = "rbxassetid://120798481216571", Group = "SFX", Volume = 0.35, Voices = 3, Gap = 0.12 },
	StepWheel = { Id = "rbxassetid://130575844875242", Group = "SFX", Volume = 0.2, Voices = 2, Gap = 0.2 },
	StepBuzz = { Id = "rbxassetid://138940062064975", Group = "SFX", Volume = 0.14, Voices = 3, Gap = 0.15 },
	-- Spreuken, gebouwen en legendarisch
	BuildPlace = { Id = "rbxassetid://122823657719297", Group = "SFX", Volume = 0.55, Voices = 2, Gap = 0.1 },
	SpellFall = { Id = "rbxassetid://91418869156440", Group = "SFX", Volume = 0.45, Voices = 2, Gap = 0.1 },
	SpellRocket = { Id = "rbxassetid://130333470912481", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },
	SpellPop = { Id = "rbxassetid://99040331647189", Group = "SFX", Volume = 0.5, Voices = 2, Gap = 0.1 },
	SteamHiss = { Id = "rbxassetid://125665531540190", Group = "SFX", Volume = 0.25, Voices = 3, Gap = 0.08 },
	ShotStar = { Id = "rbxassetid://109287840537872", Group = "SFX", Volume = 0.4, Voices = 2, Gap = 0.08 },
	LegendaryArrive = { Id = "rbxassetid://135393245220346", Group = "SFX", Volume = 0.6, Voices = 1, Gap = 0.5 },

	-- Muziek v4 (anime, tools/audio/anime_music.py): C-majeur, 128,57 BPM (1 Aura = 6 tellen).
	-- Base/Harmony/Melody zijn lagen van hetzelfde stuk en lopen samen; Final is de laatste minuut
	-- (en overtime). MusicArena<Naam> is een extra laag per arena die precies meeloopt met de
	-- gevechtsmuziek (zie BattleAudio.ARENA_LAYER). Leeg Id = die laag speelt (nog) niet.
	MusicBase = { Id = "rbxassetid://119168473137982", Group = "Music", Volume = 0.45, Looped = true },
	MusicHarmony = { Id = "rbxassetid://84943213724864", Group = "Music", Volume = 0.45, Looped = true },
	MusicMelody = { Id = "rbxassetid://95108039621265", Group = "Music", Volume = 0.45, Looped = true },
	MusicFinal = { Id = "rbxassetid://77574373646900", Group = "Music", Volume = 0.5, Looped = true },
	MusicArenaSakura = { Id = "rbxassetid://135255015030023", Group = "Music", Volume = 0.45, Looped = true },
	MusicArenaNeon = { Id = "rbxassetid://73133578203775", Group = "Music", Volume = 0.45, Looped = true },
	MusicArenaMarket = { Id = "rbxassetid://92026545508450", Group = "Music", Volume = 0.45, Looped = true },
	MusicArenaVolcano = { Id = "rbxassetid://118633415912461", Group = "Music", Volume = 0.45, Looped = true },
	MusicArenaSnow = { Id = "rbxassetid://99730931662690", Group = "Music", Volume = 0.45, Looped = true },
	MusicArenaColosseum = { Id = "rbxassetid://116879291088458", Group = "Music", Volume = 0.45, Looped = true },
	-- Rustig thema in de lobby (piano, bamboefluit, koto).
	MusicLobby = { Id = "rbxassetid://91907980036223", Group = "Music", Volume = 0.4, Looped = true },
}

return Sounds
