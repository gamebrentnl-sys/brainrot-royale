--!strict
-- Centrale geluidsmodule van de client.
--
--   Audio.play("HitLight")                       -- speel een effect af
--   Audio.play("Deploy", { volume = 0.5, pitch = 0.9 })
--   Audio.playMusic("MusicBattle")               -- wissel (met fade) naar een muziekstuk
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
local musicName: string? = nil
local musicSound: Sound? = nil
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

local function fadeTo(sound: Sound, volume: number, time: number): Tween
	local tween = TweenService:Create(sound, TweenInfo.new(time, Enum.EasingStyle.Sine), { Volume = volume })
	tween:Play()
	return tween
end

-- Start een muziekstuk. Het vorige stuk faadt weg.
function Audio.playMusic(name: string, fadeTime: number?)
	ensureInit()
	if musicName == name then
		return
	end
	local time = fadeTime or 1.5
	local old = musicSound
	if old then
		local tween = fadeTo(old, 0, time)
		tween.Completed:Once(function()
			if musicSound ~= old then
				old:Stop()
			end
		end)
	end
	musicName = name
	musicSound = nil
	local entry = entries[name]
	local sound = entry and entry.voices[1]
	if not entry or not sound then
		return
	end
	sound.Volume = 0
	sound.TimePosition = 0
	sound:Play()
	fadeTo(sound, entry.def.Volume, time)
	musicSound = sound
end

function Audio.stopMusic(fadeTime: number?)
	local old = musicSound
	musicName = nil
	musicSound = nil
	if old then
		local tween = fadeTo(old, 0, fadeTime or 1)
		tween.Completed:Once(function()
			if musicSound ~= old then
				old:Stop()
			end
		end)
	end
end

function Audio.currentMusic(): string?
	return musicName
end

-- Volumeknoppen: "Master", "Music", "SFX" of "UI", waarde 0 tot 1.
function Audio.setVolume(groupName: string, volume: number)
	ensureInit()
	local group = groups[groupName]
	if group then
		group.Volume = math.clamp(volume, 0, 1) * (if groupName == "Music" then 0.8 else 1)
	end
end

function Audio.getVolume(groupName: string): number
	ensureInit()
	local group = groups[groupName]
	if not group then
		return 0
	end
	return group.Volume / (if groupName == "Music" then 0.8 else 1)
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
