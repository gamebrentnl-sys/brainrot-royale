--!strict
-- Ranglijst op trofeeën. Gebruikt een OrderedDataStore (de top van alle spelers).
-- Werkt de opslag niet (bijv. in Studio zonder API-toegang), dan toont hij de spelers op deze server.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Leaderboard = {}

export type Entry = { Name: string, Trophies: number, UserId: number }

local SIZE = 50
local REFRESH = 60 -- seconden tussen twee keer de top ophalen
local WRITE_GAP = 30 -- seconden tussen twee keer opslaan per speler

local ordered: OrderedDataStore? = nil
pcall(function()
	ordered = DataStoreService:GetOrderedDataStore("Trophies_v1")
end)

local top: { Entry } = {}
local lastRefresh = -math.huge
local refreshing = false
local names: { [number]: string } = {}
local lastWrite: { [number]: number } = {}
local pendingWrite: { [number]: number } = {}

local function nameOf(userId: number): string
	local cached = names[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	local name = if player then player.DisplayName else nil
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok and typeof(result) == "string" then result else `Speler {userId}`
	end
	names[userId] = name :: string
	return name :: string
end

local function refresh()
	local store = ordered
	if refreshing or not store then
		return
	end
	refreshing = true
	local ok, pages = pcall(function()
		return store:GetSortedAsync(false, SIZE)
	end)
	if ok and pages then
		local list: { Entry } = {}
		for _, item in (pages :: DataStorePages):GetCurrentPage() do
			local userId = tonumber(item.key)
			if userId then
				table.insert(list, { Name = nameOf(userId), Trophies = item.value, UserId = userId })
			end
		end
		top = list
	end
	lastRefresh = os.clock()
	refreshing = false
end

-- Bewaar de trofeeën van een speler in de ranglijst (niet te vaak, de opslag heeft limieten).
function Leaderboard.submit(player: Player, trophies: number)
	local userId = player.UserId
	names[userId] = player.DisplayName
	pendingWrite[userId] = trophies
	if os.clock() - (lastWrite[userId] or -math.huge) < WRITE_GAP then
		return
	end
	lastWrite[userId] = os.clock()
	local store = ordered
	if store and userId > 0 then
		task.spawn(function()
			local value = pendingWrite[userId]
			pendingWrite[userId] = nil
			pcall(function()
				store:SetAsync(tostring(userId), math.floor(value or trophies))
			end)
		end)
	end
end

-- Bij vertrekken nog één keer opslaan.
function Leaderboard.flush(player: Player)
	local value = pendingWrite[player.UserId]
	local store = ordered
	if value and store and player.UserId > 0 then
		pendingWrite[player.UserId] = nil
		task.spawn(function()
			pcall(function()
				store:SetAsync(tostring(player.UserId), math.floor(value))
			end)
		end)
	end
end

-- De top, aangevuld met de spelers op deze server (zo zie je jezelf meteen).
function Leaderboard.get(online: { Entry }): { Entry }
	if os.clock() - lastRefresh > REFRESH then
		task.spawn(refresh)
	end
	local byId: { [number]: Entry } = {}
	for _, entry in top do
		byId[entry.UserId] = table.clone(entry)
	end
	for _, entry in online do
		local existing = byId[entry.UserId]
		if existing then
			existing.Trophies = entry.Trophies
		else
			byId[entry.UserId] = table.clone(entry)
		end
	end
	local list: { Entry } = {}
	for _, entry in byId do
		table.insert(list, entry)
	end
	table.sort(list, function(a, b)
		if a.Trophies ~= b.Trophies then
			return a.Trophies > b.Trophies
		end
		return a.UserId < b.UserId
	end)
	while #list > SIZE do
		table.remove(list)
	end
	return list
end

return Leaderboard
