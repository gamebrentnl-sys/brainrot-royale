--!strict
-- Instellingen van de speler aan de clientkant: past volumes en scherm schudden meteen toe,
-- en stuurt wijzigingen (even later, gebundeld) naar de server, die ze in je profiel opslaat.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(ReplicatedStorage.Shared.Progression)
local Audio = require(script.Parent.Audio)
local CameraController = require(script.Parent.CameraController)
local ProfileClient = require(script.Parent.ProfileClient)

local ClientSettings = {}

local current: Progression.Settings = Progression.defaultSettings()
local dirty = false
local sendToken = 0
local fromServer = false

local function apply()
	Audio.setVolume("Master", if current.Muted then 0 else 1)
	Audio.setVolume("Music", current.Music)
	Audio.setVolume("SFX", current.Sfx)
	Audio.setVolume("UI", current.Ui)
	CameraController.shakeEnabled = current.Shake
end

function ClientSettings.init()
	local function load(data: Progression.ProfileData)
		-- Eigen wijzigingen die nog onderweg zijn, gaan voor.
		if dirty or type(data.Settings) ~= "table" then
			return
		end
		local s = data.Settings
		current = {
			Music = if type(s.Music) == "number" then s.Music else 1,
			Sfx = if type(s.Sfx) == "number" then s.Sfx else 1,
			Ui = if type(s.Ui) == "number" then s.Ui else 1,
			Muted = s.Muted == true,
			Shake = s.Shake ~= false,
		}
		fromServer = true
		apply()
	end
	ProfileClient.Changed:Connect(load)
	local data = ProfileClient.get()
	if data then
		load(data)
	end
end

function ClientSettings.get(): Progression.Settings
	return current
end

function ClientSettings.loaded(): boolean
	return fromServer
end

-- Verandert één instelling (bijv. ("Music", 0.6) of ("Shake", false)).
function ClientSettings.set(key: string, value: number | boolean)
	(current :: any)[key] = value
	apply()
	dirty = true
	sendToken += 1
	local token = sendToken
	-- Pas versturen als je even niet meer schuift (scheelt veel berichten).
	task.delay(0.6, function()
		if token ~= sendToken then
			return
		end
		ProfileClient.send("SetSettings", table.clone(current))
		dirty = false
	end)
end

return ClientSettings
