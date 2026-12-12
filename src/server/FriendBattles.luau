--!strict
-- Vriendengevecht: speel tegen een vriend met een code.
--
-- Hoe het werkt:
--  * Speler A drukt "Code maken" en krijgt een korte code (bijv. "K7XQ2"). Die geeft hij aan zijn vriend,
--    of hij stuurt een Roblox-uitnodiging (dan zit de code er al in, zie `fromJoinData`).
--  * Speler B tikt de code in. Zit A in dezelfde server? Dan begint het gevecht meteen.
--  * Zit A in een andere server? Dan staat de code ook in een gedeelde lijst (MemoryStore HashMap
--    "FriendCodes_v1"). B bedenkt een id voor een eigen wedstrijd-server, schrijft dat bij de code en
--    gaat erheen; de server van A ziet het id en stuurt A er ook heen (zelfde systeem als Matchmaking).
--  * Komt er binnen CodeTimeout seconden niemand, dan verloopt de code. A kan altijd annuleren.
--  * Een vriendengevecht telt niet voor trofeeën en geeft geen kist of goud (dat regelt Main).

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local Config = GameConfig.FriendBattle

type FriendStatus = BattleTypes.FriendStatus

export type Callbacks = {
	-- Host en gast zitten in deze server: start het vriendengevecht.
	onMatch: (host: Player, guest: Player) -> (),
	-- Stuur de stand naar de client.
	onStatus: (Player, FriendStatus) -> (),
	-- Speler gaat iets anders doen (zoeken stoppen, oud gevecht opruimen) voordat hij een code maakt of invoert.
	onBusy: (Player) -> (),
}

type Host = {
	Player: Player,
	Code: string,
	Expires: number, -- os.clock() waarop de code verloopt
	Busy: boolean, -- true = er komt al een vriend, of we teleporteren
}

-- Wat er per code in de gedeelde lijst staat (korte namen: minder data).
type CodeEntry = {
	u: number, -- UserId van de maker
	n: string, -- naam van de maker (voor het scherm van de vriend)
	m: string?, -- id van de wedstrijd-server (gezet door de vriend die de code invoerde)
}

-- Zonder O/0, I/1/L en S/5 die je verkeerd kunt overtikken.
local CODE_CHARS = "ABCDEFGHJKMNPQRTUVWXYZ2346789"
local CROSS_INTERVAL = 2
local JOIN_COOLDOWN = 1 -- seconden tussen twee pogingen (gokken naar codes wordt zo onbegonnen werk)
local MATCH_INFO_TTL = 3600

local FriendBattles = {}

local callbacks: Callbacks
local hosts: { [Player]: Host } = {}
local byCode: { [string]: Host } = {}
local lastJoin: { [Player]: number } = {}
local crossServer = false
local codeMap: MemoryStoreHashMap? = nil
local matchMap: MemoryStoreHashMap? = nil
local rng = Random.new()
local teleporting: { [Player]: boolean } = {}

local function ttl(): number
	return Config.CodeTimeout + 30
end

local function newCode(): string
	local chars = table.create(Config.CodeLength)
	for i = 1, Config.CodeLength do
		local index = rng:NextInteger(1, #CODE_CHARS)
		chars[i] = string.sub(CODE_CHARS, index, index)
	end
	return table.concat(chars)
end

-- Maakt van wat de speler intikte een nette code ("k7x q2" -> "K7XQ2"), of nil als het geen code kan zijn.
function FriendBattles.normalize(input: unknown): string?
	if typeof(input) ~= "string" or #input > 20 then
		return nil
	end
	local code = string.upper((string.gsub(input, "[%s%-]", "")))
	if #code ~= Config.CodeLength or string.find(code, "[^%w]") then
		return nil
	end
	return code
end

local function removeRemote(code: string)
	local map = codeMap
	if map then
		task.spawn(function()
			pcall(function()
				map:RemoveAsync(code)
			end)
		end)
	end
end

local function stopHost(player: Player): Host?
	local host = hosts[player]
	if not host then
		return nil
	end
	hosts[player] = nil
	if byCode[host.Code] == host then
		byCode[host.Code] = nil
	end
	if crossServer then
		removeRemote(host.Code)
	end
	return host
end

local function status(player: Player, s: FriendStatus)
	if player.Parent then
		callbacks.onStatus(player, s)
	end
end

local function fail(player: Player, message: string)
	status(player, { state = "error", message = message })
end

-- Stuurt de speler naar de wedstrijd-server met dit id.
local function teleport(player: Player, serverId: string): boolean
	status(player, { state = "teleporting" })
	teleporting[player] = true
	local options = Instance.new("TeleportOptions")
	options.ReservedServerId = serverId
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn(`[Vriendengevecht] Teleport van {player.Name} mislukt: {err}`)
		teleporting[player] = nil
		fail(player, "Verbinden met je vriend mislukte. Probeer het nog eens.")
	end
	return ok
end

----------------------------------------------------------------------------------------------------
-- Code maken
----------------------------------------------------------------------------------------------------

function FriendBattles.isBusy(player: Player): boolean
	return hosts[player] ~= nil
end

function FriendBattles.create(player: Player)
	if not Config.Enabled then
		fail(player, "Vriendengevechten staan nu uit.")
		return
	end
	callbacks.onBusy(player)
	stopHost(player)

	-- Een code die nog niemand heeft (hier en, als het kan, in alle servers).
	local code: string? = nil
	for _ = 1, 8 do
		local candidate = newCode()
		if not byCode[candidate] then
			local map = codeMap
			if not map then
				code = candidate
				break
			end
			local entry: CodeEntry = { u = player.UserId, n = player.DisplayName }
			local ok, result = pcall(function()
				return map:UpdateAsync(candidate, function(old: any)
					if old ~= nil then
						return nil -- bestaat al: niet overschrijven
					end
					return entry
				end, ttl())
			end)
			if ok and result ~= nil then
				code = candidate
				break
			end
		end
	end
	if not code then
		fail(player, "Kon geen code maken. Probeer het zo nog eens.")
		return
	end
	if not player.Parent then
		removeRemote(code)
		return
	end
	local host: Host = {
		Player = player,
		Code = code,
		Expires = os.clock() + Config.CodeTimeout,
		Busy = false,
	}
	hosts[player] = host
	byCode[code] = host
	status(player, { state = "hosting", code = code, expiresIn = Config.CodeTimeout })
end

-- Knop "Annuleren" of "Sluiten".
function FriendBattles.cancel(player: Player)
	local host = hosts[player]
	if host and host.Busy then
		return -- je vriend is al onderweg
	end
	stopHost(player)
	status(player, { state = "idle" })
end

----------------------------------------------------------------------------------------------------
-- Code invoeren
----------------------------------------------------------------------------------------------------

-- Probeert de code in andere servers. Geeft een foutmelding terug, of nil als het gelukt is.
local function joinRemote(guest: Player, code: string): string?
	local map, hashMap = codeMap, matchMap
	if not map or not hashMap then
		return "Code niet gevonden. Klopt hij?"
	end
	local okGet, value = pcall(function()
		return map:GetAsync(code)
	end)
	if not okGet then
		return "Er ging iets mis. Probeer het nog eens."
	end
	if typeof(value) ~= "table" or typeof(value.u) ~= "number" then
		return "Code niet gevonden. Klopt hij?"
	end
	local found = value :: CodeEntry
	if found.u == guest.UserId then
		return "Dit is je eigen code. Geef hem aan een vriend!"
	end
	if found.m ~= nil then
		return "Deze code is al gebruikt."
	end

	-- Eerst opschrijven wie er in de wedstrijd-server hoort, dan pas de code "pakken".
	local serverId = HttpService:GenerateGUID(false)
	local okInfo = pcall(function()
		hashMap:SetAsync(serverId, { Players = { found.u, guest.UserId }, Friendly = true }, MATCH_INFO_TTL)
	end)
	if not okInfo then
		return "Er ging iets mis. Probeer het nog eens."
	end
	local claimed = false
	pcall(function()
		map:UpdateAsync(code, function(old: any)
			if typeof(old) ~= "table" or old.u ~= found.u or old.m ~= nil then
				return nil
			end
			old.m = serverId
			claimed = true
			return old
		end, ttl())
	end)
	if not claimed then
		return "Deze code is net verlopen of al gebruikt."
	end
	if not guest.Parent then
		return nil
	end
	status(guest, { state = "found", opponent = found.n })
	teleport(guest, serverId)
	return nil
end

function FriendBattles.join(guest: Player, input: unknown)
	if not Config.Enabled then
		fail(guest, "Vriendengevechten staan nu uit.")
		return
	end
	local clock = os.clock()
	if clock - (lastJoin[guest] or -math.huge) < JOIN_COOLDOWN then
		return
	end
	lastJoin[guest] = clock

	local code = FriendBattles.normalize(input)
	if not code then
		fail(guest, `Een code heeft {Config.CodeLength} tekens.`)
		return
	end
	local own = hosts[guest]
	if own and own.Code == code then
		fail(guest, "Dit is je eigen code. Geef hem aan een vriend!")
		return
	end
	callbacks.onBusy(guest)
	stopHost(guest)

	-- Zit de maker in deze server? Dan meteen.
	local host = byCode[code]
	if host and host.Player.Parent and not host.Busy then
		host.Busy = true
		stopHost(host.Player)
		callbacks.onMatch(host.Player, guest)
		return
	end

	if not crossServer then
		fail(guest, "Code niet gevonden. Klopt hij?")
		return
	end
	status(guest, { state = "joining" })
	task.spawn(function()
		local err = joinRemote(guest, code)
		if err then
			fail(guest, err)
		end
	end)
end

-- Kwam de speler binnen via een Roblox-uitnodiging met een code erin? Dan doen we alsof hij hem intikte.
function FriendBattles.fromJoinData(player: Player)
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(data) ~= "table" then
		return
	end
	local code = FriendBattles.normalize(data.LaunchData)
	if code then
		FriendBattles.join(player, code)
	end
end

----------------------------------------------------------------------------------------------------
-- Klok: codes laten verlopen en kijken of een vriend in een andere server onze code pakte
----------------------------------------------------------------------------------------------------

local function expireStep()
	local clock = os.clock()
	for player, host in hosts do
		if not player.Parent then
			stopHost(player)
		elseif not host.Busy and clock >= host.Expires then
			stopHost(player)
			status(player, { state = "expired" })
		end
	end
end

local function crossStep()
	local map = codeMap
	if not map then
		return
	end
	for player, host in hosts do
		if not host.Busy then
			local ok, value = pcall(function()
				return map:GetAsync(host.Code)
			end)
			local serverId = ok and typeof(value) == "table" and value.m
			if typeof(serverId) == "string" and hosts[player] == host and not host.Busy then
				host.Busy = true
				stopHost(player)
				status(player, { state = "found", opponent = "Je vriend" })
				teleport(player, serverId)
			end
		end
	end
end

function FriendBattles.init(cb: Callbacks)
	callbacks = cb
	crossServer = Config.Enabled
		and GameConfig.Matchmaking.CrossServer
		and not RunService:IsStudio()
		and game.PlaceId ~= 0
	if crossServer then
		local ok = pcall(function()
			codeMap = MemoryStoreService:GetHashMap("FriendCodes_v1")
			matchMap = MemoryStoreService:GetHashMap("MatchServers_v1")
		end)
		if not ok then
			crossServer = false
			codeMap = nil
			matchMap = nil
		end
	end

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result, message: string)
		if teleporting[player] then
			teleporting[player] = nil
			warn(`[Vriendengevecht] Teleport van {player.Name} mislukt: {message}`)
			fail(player, "Verbinden met je vriend mislukte. Probeer het nog eens.")
		end
	end)

	task.spawn(function()
		local sinceCross = 0
		while true do
			local dt = task.wait(1)
			expireStep()
			sinceCross += dt
			if crossServer and sinceCross >= CROSS_INTERVAL and next(hosts) ~= nil then
				sinceCross = 0
				local ok, err: any = pcall(crossStep)
				if not ok then
					warn("[Vriendengevecht] Fout bij kijken naar codes:", err)
				end
			end
		end
	end)
end

-- Speler gaat weg of zijn gevecht begint al: code weg, zonder bericht.
function FriendBattles.drop(player: Player)
	stopHost(player)
	lastJoin[player] = nil
	teleporting[player] = nil
end

return FriendBattles
