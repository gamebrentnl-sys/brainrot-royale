--!strict
-- Matchmaking: een tegenstander zoeken voor online 1v1.
--
-- Hoe het werkt (zoals in andere spellen van dit genre):
--  * Je komt in een wachtrij met je trofeeën. Eerst mag het verschil klein zijn (StartRange),
--    elke seconde mag het wat groter worden (RangeGrowthPerSecond), tot MaxRange.
--  * Zit er iemand in dezelfde server die past? Dan begint het gevecht meteen hier.
--  * Anders zoeken we in alle servers tegelijk via MemoryStoreService (een gedeelde lijst die alle servers
--    kunnen lezen). Bij een match bedenken we een id voor een eigen wedstrijd-server
--    (TeleportOptions.ReservedServerId) en sturen we beide spelers daarheen. Dat werkt alleen in de echte game, niet in Studio.
--  * Na BotFallbackTime seconden zonder tegenstander speel je tegen de bot, zodat je nooit eindeloos wacht.

local MemoryStoreService = game:GetService("MemoryStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local Config = GameConfig.Matchmaking

type MatchStatus = BattleTypes.MatchStatus

export type Callbacks = {
	-- Twee spelers in deze server passen bij elkaar: start het gevecht.
	onMatch: (Player, Player) -> (),
	-- Te lang gezocht: speel tegen de bot.
	onBot: (Player) -> (),
	-- Stuur de stand van het zoeken naar de client.
	onStatus: (Player, MatchStatus) -> (),
}

type Ticket = {
	Player: Player,
	Trophies: number,
	Since: number, -- os.clock() toen het zoeken begon
	SinceUnix: number, -- dezelfde tijd, maar voor andere servers (seconden sinds 1970)
	Busy: boolean, -- true = er loopt een poging om deze speler te koppelen of te teleporteren
}

-- Wat er per wachtende speler in de gedeelde lijst staat (korte namen: minder data).
type QueueEntry = {
	u: number, -- UserId
	t: number, -- trofeeën
	j: string, -- JobId van de server waar de speler zit
	s: number, -- sinds wanneer hij zoekt (unix-tijd)
	c: string?, -- "claim": een server is bezig deze speler te koppelen
	m: string?, -- "match": id van de wedstrijd-server waar deze speler heen moet
}

export type MatchServerInfo = {
	Players: { number }, -- UserIds die in deze wedstrijd-server horen
	Friendly: boolean?, -- true = vriendengevecht (FriendBattles.luau): geen trofeeën, geen bot als je vriend niet komt
}

local QUEUE_TTL = 30 -- seconden; een server die crasht laat zo geen spookspelers achter
local MATCH_INFO_TTL = 3600
local CROSS_INTERVAL = 2

local Matchmaking = {}

local tickets: { [Player]: Ticket } = {}
local callbacks: Callbacks
local crossServer = false
local queueMap: MemoryStoreSortedMap? = nil
local matchMap: MemoryStoreHashMap? = nil

local function now(): number
	return DateTime.now().UnixTimestampMillis / 1000
end

local function rangeAfter(seconds: number): number
	return math.min(Config.MaxRange, Config.StartRange + Config.RangeGrowthPerSecond * math.max(0, seconds))
end

local function botFallbackTime(): number
	return if RunService:IsStudio() then Config.StudioBotFallbackTime else Config.BotFallbackTime
end

local function key(userId: number): string
	return tostring(userId)
end

-- Haalt een speler uit de gedeelde lijst (zonder te wachten).
local function removeRemote(userId: number)
	local map = queueMap
	if map then
		task.spawn(function()
			pcall(function()
				map:RemoveAsync(key(userId))
			end)
		end)
	end
end

local function stopTicket(player: Player)
	if tickets[player] then
		tickets[player] = nil
		if crossServer then
			removeRemote(player.UserId)
		end
	end
end

-- Begin met zoeken. `trophies` = huidige trofeeën van de speler.
function Matchmaking.join(player: Player, trophies: number)
	if tickets[player] then
		return
	end
	if not Config.Enabled then
		callbacks.onBot(player)
		return
	end
	tickets[player] = {
		Player = player,
		Trophies = trophies,
		Since = os.clock(),
		SinceUnix = now(),
		Busy = false,
	}
	callbacks.onStatus(player, { state = "searching", botIn = botFallbackTime() })
end

-- Stop met zoeken (knop "Annuleren" of speler gaat weg).
function Matchmaking.cancel(player: Player)
	local ticket = tickets[player]
	if ticket and not ticket.Busy then
		stopTicket(player)
		if player.Parent then
			callbacks.onStatus(player, { state = "idle" })
		end
	end
end

function Matchmaking.isSearching(player: Player): boolean
	return tickets[player] ~= nil
end

-- Wachtende spelers, wie het langst wacht eerst.
local function waiting(): { Ticket }
	local list: { Ticket } = {}
	for _, ticket in tickets do
		if not ticket.Busy and ticket.Player.Parent then
			table.insert(list, ticket)
		end
	end
	table.sort(list, function(a, b)
		return a.Since < b.Since
	end)
	return list
end

----------------------------------------------------------------------------------------------------
-- In deze server
----------------------------------------------------------------------------------------------------

local function localStep()
	local list = waiting()
	local clock = os.clock()
	local used: { [Ticket]: boolean } = {}
	for i, a in list do
		if not used[a] then
			-- Zoek de tegenstander met het kleinste trofee-verschil dat voor allebei mag.
			local best: Ticket? = nil
			local bestDiff = math.huge
			for j = i + 1, #list do
				local b = list[j]
				if not used[b] then
					local diff = math.abs(a.Trophies - b.Trophies)
					local allowed = math.min(rangeAfter(clock - a.Since), rangeAfter(clock - b.Since))
					if diff <= allowed and diff < bestDiff then
						best, bestDiff = b, diff
					end
				end
			end
			if best then
				used[a], used[best] = true, true
				stopTicket(a.Player)
				stopTicket(best.Player)
				callbacks.onMatch(a.Player, best.Player)
			end
		end
	end

	-- Te lang gewacht: tegen de bot.
	local limit = botFallbackTime()
	for _, ticket in waiting() do
		if clock - ticket.Since >= limit then
			stopTicket(ticket.Player)
			callbacks.onBot(ticket.Player)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Tussen servers (MemoryStore + teleport)
----------------------------------------------------------------------------------------------------

-- Stuurt de speler naar de wedstrijd-server met dit id (game.PrivateServerId daar = serverId).
local function teleport(ticket: Ticket, serverId: string)
	ticket.Busy = true
	local player = ticket.Player
	callbacks.onStatus(player, { state = "teleporting" })
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = serverId
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn(`[Matchmaking] Teleport van {player.Name} mislukt: {err}`)
		tickets[player] = nil
		callbacks.onBot(player)
	end
end

-- Probeert een UpdateAsync; geeft de nieuwe waarde terug, of nil als het niet lukte of werd afgebroken.
local function update(map: MemoryStoreSortedMap, k: string, transform: (QueueEntry?) -> QueueEntry?): QueueEntry?
	local ok, result = pcall(function()
		return map:UpdateAsync(k, function(old: any, _sortKey: any)
			local new = transform(old :: QueueEntry?)
			if new == nil then
				return nil
			end
			return new, new.t
		end, QUEUE_TTL)
	end)
	if ok then
		return result :: QueueEntry?
	end
	return nil
end

-- Koppelt onze speler `mine` aan `other` uit een andere server.
local function tryCrossMatch(map: MemoryStoreSortedMap, mine: Ticket, other: QueueEntry): boolean
	local hashMap = matchMap
	if not hashMap then
		return false
	end
	mine.Busy = true
	local claim = HttpService:GenerateGUID(false)
	local myKey = key(mine.Player.UserId)

	-- 1. Eigen speler vastzetten, zodat geen andere server hem tegelijk pakt.
	local claimed = update(map, myKey, function(old)
		if old == nil or old.c ~= nil or old.m ~= nil then
			return nil
		end
		old.c = claim
		return old
	end)
	if not claimed then
		mine.Busy = false
		return false
	end

	local function release()
		update(map, myKey, function(old)
			if old and old.c == claim then
				old.c = nil
				return old
			end
			return nil
		end)
		mine.Busy = false
	end

	-- 2. Een id voor de wedstrijd-server bedenken en opschrijven wie erin hoort. De server zelf maakt
	--    Roblox pas aan bij de eerste teleport met dit id (TeleportOptions.ReservedServerId).
	local serverId = HttpService:GenerateGUID(false)
	local info: MatchServerInfo = { Players = { mine.Player.UserId, other.u } }
	local okInfo = pcall(function()
		hashMap:SetAsync(serverId, info, MATCH_INFO_TTL)
	end)
	if not okInfo then
		release()
		return false
	end

	-- 3. De andere speler het id geven. Zijn server ziet dat en stuurt hem erheen.
	local given = update(map, key(other.u), function(old)
		if old == nil or old.c ~= nil or old.m ~= nil then
			return nil
		end
		old.m = serverId
		return old
	end)
	if not given then
		release()
		return false
	end

	-- 4. Zelf ook gaan.
	if not mine.Player.Parent then
		-- Net weggegaan: de ander komt in een lege server en speelt daar tegen de bot.
		removeRemote(mine.Player.UserId)
		return true
	end
	removeRemote(mine.Player.UserId)
	callbacks.onStatus(mine.Player, { state = "found", opponent = "Tegenstander" })
	teleport(mine, serverId)
	return true
end

local function crossStep()
	local map = queueMap
	if not map then
		return
	end
	local list = waiting()
	if #list == 0 then
		return
	end
	local stamp = now()

	-- Onze wachtende spelers in de gedeelde lijst zetten (of hun plek verlengen).
	for _, ticket in list do
		local entry: QueueEntry = {
			u = ticket.Player.UserId,
			t = ticket.Trophies,
			j = game.JobId,
			s = ticket.SinceUnix,
		}
		update(map, key(ticket.Player.UserId), function(old)
			if old and (old.c ~= nil or old.m ~= nil) then
				return nil -- een andere server is met deze speler bezig: niet aankomen
			end
			return entry
		end)
	end

	local ok, items = pcall(function()
		return map:GetRangeAsync(Enum.SortDirection.Ascending, 200)
	end)
	if not ok or typeof(items) ~= "table" then
		return
	end

	local entries: { QueueEntry } = {}
	local byUser: { [number]: QueueEntry } = {}
	for _, item in items :: { any } do
		local value = item.value
		if typeof(value) == "table" and typeof(value.u) == "number" and typeof(value.t) == "number" then
			local entry = value :: QueueEntry
			table.insert(entries, entry)
			byUser[entry.u] = entry
		end
	end

	-- Heeft een andere server een van onze spelers gekoppeld? Dan gaat hij nu.
	for _, ticket in list do
		local entry = byUser[ticket.Player.UserId]
		local code = entry and entry.m
		if code and tickets[ticket.Player] == ticket and not ticket.Busy then
			removeRemote(ticket.Player.UserId)
			callbacks.onStatus(ticket.Player, { state = "found", opponent = "Tegenstander" })
			teleport(ticket, code)
		end
	end

	-- Zelf koppelen. Alleen de speler die het langst wacht "trekt", zo pakken twee servers niet
	-- tegelijk elkaars speler.
	for _, ticket in waiting() do
		local mineRange = rangeAfter(stamp - ticket.SinceUnix)
		local best: QueueEntry? = nil
		local bestDiff = math.huge
		for _, other in entries do
			local free = other.c == nil and other.m == nil and other.j ~= game.JobId
			local olderThanThem = ticket.SinceUnix < other.s
				or (ticket.SinceUnix == other.s and ticket.Player.UserId < other.u)
			if free and olderThanThem then
				local diff = math.abs(ticket.Trophies - other.t)
				if diff <= math.min(mineRange, rangeAfter(stamp - other.s)) and diff < bestDiff then
					best, bestDiff = other, diff
				end
			end
		end
		if best then
			local target = best
			if tryCrossMatch(map, ticket, target) then
				target.m = "taken"
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Wedstrijd-server
----------------------------------------------------------------------------------------------------

-- Zijn we een gereserveerde wedstrijd-server? Dan: wie hoort er hier (anders nil).
function Matchmaking.matchServerInfo(): MatchServerInfo?
	if game.PrivateServerId == "" or game.PrivateServerOwnerId ~= 0 then
		return nil
	end
	local hashMap = matchMap
	if not hashMap then
		return nil
	end
	for _ = 1, 3 do
		local ok, value = pcall(function()
			return hashMap:GetAsync(game.PrivateServerId)
		end)
		if ok then
			if typeof(value) == "table" and typeof(value.Players) == "table" then
				return value :: MatchServerInfo
			end
			return nil
		end
		task.wait(1)
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Start
----------------------------------------------------------------------------------------------------

function Matchmaking.init(cb: Callbacks)
	callbacks = cb
	crossServer = Config.Enabled and Config.CrossServer and not RunService:IsStudio() and game.PlaceId ~= 0
	if crossServer or (game.PrivateServerId ~= "" and game.PlaceId ~= 0) then
		local ok = pcall(function()
			queueMap = MemoryStoreService:GetSortedMap("MatchQueue_v1")
			matchMap = MemoryStoreService:GetHashMap("MatchServers_v1")
		end)
		if not ok then
			crossServer = false
		end
	end
	if not crossServer then
		queueMap = nil
	end

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result, message: string)
		if not tickets[player] then
			return -- geen teleport van ons (bijv. een vriendengevecht)
		end
		warn(`[Matchmaking] Teleport van {player.Name} mislukt: {message}`)
		tickets[player] = nil
		callbacks.onBot(player)
	end)

	task.spawn(function()
		local sinceCross = 0
		while true do
			local dt = task.wait(1)
			localStep()
			sinceCross += dt
			if crossServer and sinceCross >= CROSS_INTERVAL then
				sinceCross = 0
				local ok, err = pcall(function()
					crossStep()
				end)
				if not ok then
					warn("[Matchmaking] Fout bij zoeken tussen servers:", err)
				end
			end
		end
	end)
end

-- Speler uit de wachtrij halen zonder bericht (hij gaat weg, of zijn gevecht begint al).
function Matchmaking.drop(player: Player)
	stopTicket(player)
end

return Matchmaking
