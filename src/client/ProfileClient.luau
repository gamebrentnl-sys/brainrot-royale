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
local receivedAt = 0
local actionRemote: RemoteEvent? = nil

function ProfileClient.init(remotes: { [string]: RemoteEvent })
	actionRemote = remotes.LobbyAction
	remotes.ProfileData.OnClientEvent:Connect(function(newData: Progression.ProfileData, serverTime: number)
		data = newData
		if typeof(serverTime) == "number" then
			timeOffset = serverTime - Workspace:GetServerTimeNow()
		end
		receivedAt = Workspace:GetServerTimeNow() + timeOffset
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

-- Speeltijd van vandaag in seconden, ook tussen twee profielen in (de server telt door en stuurt
-- alleen een nieuw profiel als er een cadeau klaar is).
function ProfileClient.playSeconds(): number
	local d = data
	if not d then
		return 0
	end
	local now = ProfileClient.now()
	if d.PlayDay ~= Progression.dayIndex(now) then
		return now - Progression.nextDayAt(now) + Progression.scaled(Progression.DayLength)
	end
	return d.PlaySeconds + math.max(0, now - receivedAt)
end

-- Speeltijd-cadeaus: hoeveel er klaarliggen, welk cadeau het volgende is (nil = alles gepakt)
-- en hoeveel seconden je nog moet spelen tot het volgende cadeau klaar is.
function ProfileClient.giftStatus(): (number, number?, number)
	local d = data
	if not d then
		return 0, nil, 0
	end
	local now = ProfileClient.now()
	local claimed = if d.PlayDay == Progression.dayIndex(now) then d.PlayClaimed else 0
	local played = ProfileClient.playSeconds()
	local ready = 0
	local nextIndex: number? = nil
	local left = 0
	for i = claimed + 1, #Progression.PlaytimeGifts do
		local need = Progression.giftSeconds(i)
		if played >= need then
			ready += 1
		elseif not nextIndex then
			nextIndex = i
			left = need - played
		end
	end
	if ready > 0 then
		nextIndex = claimed + 1
	end
	return ready, nextIndex, left
end

-- Kan de dagelijkse beloning vandaag nog gepakt worden?
function ProfileClient.dailyReady(): boolean
	local d = data
	return d ~= nil and d.DailyDay ~= Progression.dayIndex(ProfileClient.now())
end

function ProfileClient.send(action: string, a: any?, b: any?, c: any?)
	local remote = actionRemote
	if remote then
		remote:FireServer(action, a, b, c)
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
