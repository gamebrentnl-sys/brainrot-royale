--!strict
-- Houdt het laatste profiel bij dat de server stuurde, en stuurt lobby-acties naar de server.
-- De client verandert nooit zelf iets aan het profiel: alleen de server beslist.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Progression = require(ReplicatedStorage.Shared.Progression)

local ProfileClient = {}

local changed = Instance.new("BindableEvent")
-- Vuurt af als er een nieuw profiel binnenkomt.
ProfileClient.Changed = changed.Event

local data: Progression.ProfileData? = nil
local timeOffset = 0
local actionRemote: RemoteEvent? = nil

function ProfileClient.init(remotes: { [string]: RemoteEvent })
	actionRemote = remotes.LobbyAction
	remotes.ProfileData.OnClientEvent:Connect(function(newData: Progression.ProfileData, serverTime: number)
		data = newData
		if typeof(serverTime) == "number" then
			timeOffset = serverTime - Workspace:GetServerTimeNow()
		end
		changed:Fire(newData)
	end)
end

function ProfileClient.get(): Progression.ProfileData?
	return data
end

-- De tijd van de server in hele seconden (zelfde klok als os.time() op de server).
function ProfileClient.now(): number
	return Workspace:GetServerTimeNow() + timeOffset
end

function ProfileClient.send(action: string, a: any?, b: any?)
	local remote = actionRemote
	if remote then
		remote:FireServer(action, a, b)
	end
end

-- Hoeveel er nog over is tot `at`, als tekst: "2u 14m", "5m 03s" of "12s".
function ProfileClient.formatLeft(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 3600 then
		return string.format("%du %02dm", s // 3600, (s % 3600) // 60)
	elseif s >= 60 then
		return string.format("%dm %02ds", s // 60, s % 60)
	end
	return `{s}s`
end

-- Wachttijd van een kist zoals hij in de lobby staat ("3u", "8u").
function ProfileClient.formatDuration(seconds: number): string
	if seconds >= 3600 then
		local hours = seconds / 3600
		return if hours % 1 == 0 then `{hours}u` else string.format("%.1fu", hours)
	elseif seconds >= 60 then
		return `{math.floor(seconds / 60)}m`
	end
	return `{math.floor(seconds)}s`
end

return ProfileClient
