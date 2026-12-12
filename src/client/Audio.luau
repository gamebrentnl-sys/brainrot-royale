--!strict
-- Centrale geluidsmodule van de client.
--
--   Audio.play("HitLight")                       -- speel een effect af
--   Audio.play("Deploy", { volume = 0.5, pitch = 0.9 })
--   Audio.playMusicSet("battle", { "MusicBase", "MusicHarmony" }) -- muziek in lagen (zie onder)
--   Audio.playOnBeat("CrownGet")                 -- wacht op de volgende tel van de muziek
--   Audio.ladderNote("NoteBell", 3)              -- noot uit de toonladder (C-majeur)
--   Audio.stopMusic()
--   Audio.setVolume("Music", 0.5)                -- volumeknoppen: "Master", "Music", "SFX", "UI"
--
-- Welke geluiden er zijn en hun asset-ID's staan in Sounds.luau.

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)

local Audio = {}

export type PlayOptions = {
	volume: number?, -- vermenigvuldigt het basisvolume
	pitch: number?, -- 1 = normaal, 0.8 = lager, 1.2 = hoger
	vary: number?, -- willekeurige toonhoogte erbij (+/-), standaard 0.06
	delay: number?, -- seconden wachten voor het afspelen
}

type Entry = { def: Sounds.SoundDef, voices: { Sound }, nextVoice: number, lastPlay: number }

local root: Folder? = nil
local groups: { [string]: SoundGroup } = {}
local entries: { [string]: Entry } = {}
local warned: { [string]: boolean } = {}

local function makeGroup(name: string, volume: number, parent: Instance): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = volume
	group.Parent = parent
	return group
end

local function ensureInit(): Folder
	local folder = root
	if folder then
		return folder
	end
	-- Alles staat lokaal (alleen op deze client) in SoundService.
	local master = makeGroup("BR_Master", 1, SoundService)
	groups.Master = master
	groups.Music = makeGroup("Music", 0.8, master)
	groups.SFX = makeGroup("SFX", 1, master)
	groups.UI = makeGroup("UI", 1, master)

	local newFolder = Instance.new("Folder")
	newFolder.Name = "BR_Sounds"
	newFolder.Parent = SoundService
	root = newFolder

	local toPreload: { Instance } = {}
	for name, def in Sounds do
		local voices: { Sound } = {}
		if def.Id ~= "" then
			local count = if def.Looped then 1 else (def.Voices or 2)
			for i = 1, count do
				local sound = Instance.new("Sound")
				sound.Name = if count > 1 then `{name}_{i}` else name
				sound.SoundId = def.Id
				sound.Volume = def.Volume
				sound.Looped = def.Looped == true
				sound.SoundGroup = groups[def.Group]
				sound.Parent = newFolder
				table.insert(voices, sound)
			end
			table.insert(toPreload, voices[1])
		end
		entries[name] = { def = def, voices = voices, nextVoice = 1, lastPlay = -math.huge }
	end

	-- Alvast inladen, zodat het eerste geluid niet te laat komt. Niet wachten.
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(toPreload)
		end)
	end)
	return newFolder
end

function Audio.init()
	ensureInit()
end

-- Speelt een geluidseffect. Doet niets als het geluid (nog) geen asset-ID heeft.
function Audio.play(name: string, options: PlayOptions?)
	ensureInit()
	local entry = entries[name]
	if not entry then
		if not warned[name] then
			warned[name] = true
			warn(`[Audio] Onbekend geluid: {name}`)
		end
		return
	end
	if #entry.voices == 0 then
		return
	end
	local opts: PlayOptions = options or {}
	local delayTime = opts.delay or 0
	if delayTime > 0 then
		task.delay(delayTime, function()
			Audio.play(name, {
				volume = opts.volume,
				pitch = opts.pitch,
				vary = opts.vary,
			})
		end)
		return
	end

	local now = os.clock()
	if now - entry.lastPlay < (entry.def.Gap or 0) then
		return
	end
	entry.lastPlay = now

	local sound = entry.voices[entry.nextVoice]
	entry.nextVoice = entry.nextVoice % #entry.voices + 1

	local vary = opts.vary or 0.06
	local pitch = (opts.pitch or 1) * (1 + (math.random() * 2 - 1) * vary)
	sound.Volume = entry.def.Volume * (opts.volume or 1)
	sound.PlaybackSpeed = pitch
	sound.TimePosition = 0
	sound:Play()
end

---------------------------------------------------------------------------
-- Muziek in lagen
--
-- Een "set" is een groep muziekstukken die precies even lang zijn en tegelijk starten
-- (bijv. MusicBase + MusicHarmony + MusicMelody). Met setLayer zet je een laag harder
-- of zachter, zodat de muziek meegaat met wat er in het gevecht gebeurt.
---------------------------------------------------------------------------

-- Alle muziek staat op 128,57 BPM: 1 Aura (2,8 s) = 6 tellen.
Audio.Beat = 2.8 / 6

type MusicSet = { key: string, sounds: { [string]: Sound }, levels: { [string]: number }, master: Sound? }

local current: MusicSet? = nil
local userMusicVolume = 1
local duckLevel = 1
local duckToken = 0

local function fadeTo(sound: Sound, volume: number, time: number): Tween
	local tween = TweenService:Create(sound, TweenInfo.new(time, Enum.EasingStyle.Sine), { Volume = volume })
	tween:Play()
	return tween
end

local function applyMusicGroup(time: number)
	local group = groups.Music
	if group then
		local target = 0.8 * userMusicVolume * duckLevel
		TweenService:Create(group, TweenInfo.new(time, Enum.EasingStyle.Sine), { Volume = target }):Play()
	end
end

local function fadeOutSet(set: MusicSet, time: number)
	for _, sound in set.sounds do
		local tween = fadeTo(sound, 0, time)
		tween.Completed:Once(function()
			local now = current
			if not (now and now.sounds[sound.Name] == sound) then
				sound:Stop()
			end
		end)
	end
end

-- Start een set muziekstukken tegelijk. levels = beginvolume per stuk (0 tot 1), standaard 1.
-- Dezelfde key nog een keer = niets (de muziek loopt gewoon door).
function Audio.playMusicSet(key: string, names: { string }, levels: { [string]: number }?, fadeTime: number?)
	ensureInit()
	if current and current.key == key then
		return
	end
	local time = fadeTime or 1.5
	local old = current
	if old then
		fadeOutSet(old, time)
	end
	local set: MusicSet = { key = key, sounds = {}, levels = {}, master = nil }
	current = set
	-- Alle lagen in hetzelfde frame starten, zodat ze gelijk lopen.
	for _, name in names do
		local entry = entries[name]
		local sound = entry and entry.voices[1]
		if entry and sound then
			local level = if levels and levels[name] ~= nil then levels[name] else 1
			set.sounds[name] = sound
			set.levels[name] = level
			set.master = set.master or sound
			sound.Volume = 0
			sound.PlaybackSpeed = 1
			sound.TimePosition = 0
			sound:Play()
		end
	end
	for name, sound in set.sounds do
		local entry = entries[name]
		fadeTo(sound, entry.def.Volume * set.levels[name], time)
	end
end

-- Eén muziekstuk (oude manier).
function Audio.playMusic(name: string, fadeTime: number?)
	Audio.playMusicSet(name, { name }, nil, fadeTime)
end

-- Zet één laag van de huidige set harder of zachter (0 = uit, 1 = vol).
function Audio.setLayer(name: string, level: number, fadeTime: number?)
	local set = current
	if not set then
		return
	end
	local sound = set.sounds[name]
	if not sound or set.levels[name] == level then
		return
	end
	set.levels[name] = level
	fadeTo(sound, entries[name].def.Volume * level, fadeTime or 1.5)
end

-- Snelheid (en dus toonhoogte) van de huidige muziek. 2^(1/12) = een halve toon hoger.
function Audio.setMusicSpeed(speed: number)
	local set = current
	if set then
		for _, sound in set.sounds do
			sound.PlaybackSpeed = speed
		end
	end
end

function Audio.stopMusic(fadeTime: number?)
	local old = current
	current = nil
	if old then
		fadeOutSet(old, fadeTime or 1)
	end
end

function Audio.currentMusic(): string?
	local set = current
	return if set then set.key else nil
end

-- Muziek even zachter bij een groot moment (toren valt, kroon), daarna vanzelf terug.
function Audio.duck(level: number, holdTime: number)
	duckToken += 1
	local token = duckToken
	duckLevel = level
	applyMusicGroup(0.12)
	task.delay(holdTime, function()
		if duckToken == token then
			duckLevel = 1
			applyMusicGroup(0.8)
		end
	end)
end

---------------------------------------------------------------------------
-- Op de maat spelen en noten
---------------------------------------------------------------------------

-- Seconden tot de volgende tel van de muziek (0 als er geen muziek speelt).
function Audio.timeToNextBeat(): number
	local set = current
	local master = set and set.master
	if not (master and master.IsPlaying) then
		return 0
	end
	local beat = Audio.Beat / math.max(master.PlaybackSpeed, 0.01)
	local position = master.TimePosition / math.max(master.PlaybackSpeed, 0.01)
	local wait = beat - (position % beat)
	-- Heel dicht bij een tel? Dan meteen, dat voelt nog steeds op de maat.
	return if wait > beat - 0.05 then 0 else wait
end

-- Speelt een geluid op de volgende tel van de muziek (zoals Nintendo doet bij beloningen).
function Audio.playOnBeat(name: string, options: PlayOptions?)
	local opts: PlayOptions = table.clone(options or {})
	opts.delay = (opts.delay or 0) + Audio.timeToNextBeat()
	Audio.play(name, opts)
end

-- Noten in C-majeur pentatonisch (C D E G A): elke combinatie klinkt mooi met de muziek.
Audio.Pentatonic = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 }

-- Speelt een noot-geluid (gestemd op C) zoveel halve tonen hoger.
function Audio.playNote(name: string, semitones: number, options: PlayOptions?)
	local opts: PlayOptions = table.clone(options or {})
	opts.pitch = 2 ^ (semitones / 12)
	opts.vary = 0
	Audio.play(name, opts)
end

-- Stap op de pentatonische ladder (1 = laagste). Hoger dan de ladder = bovenste noot.
function Audio.ladderNote(name: string, step: number, options: PlayOptions?)
	local scale = Audio.Pentatonic
	Audio.playNote(name, scale[math.clamp(step, 1, #scale)], options)
end

---------------------------------------------------------------------------
-- Volume
---------------------------------------------------------------------------

-- Volumeknoppen: "Master", "Music", "SFX" of "UI", waarde 0 tot 1.
function Audio.setVolume(groupName: string, volume: number)
	ensureInit()
	local v = math.clamp(volume, 0, 1)
	if groupName == "Music" then
		userMusicVolume = v
		applyMusicGroup(0.1)
		return
	end
	local group = groups[groupName]
	if group then
		group.Volume = v
	end
end

function Audio.getVolume(groupName: string): number
	ensureInit()
	if groupName == "Music" then
		return userMusicVolume
	end
	local group = groups[groupName]
	return if group then group.Volume else 0
end

-- Handig om te testen: hoeveel geluiden hebben al een asset-ID?
function Audio.countReady(): (number, number)
	local ready, total = 0, 0
	for _, def in Sounds do
		total += 1
		if def.Id ~= "" then
			ready += 1
		end
	end
	return ready, total
end

return Audio
