--!strict
-- Startpunt van de server. Staat in Studio onder ServerScriptService > Server > Main.
-- Elke speler heeft een lobby (deck, kisten, trofeeën). Met de Gevecht-knop zoek je een tegenstander
-- (Matchmaking.luau): een echte speler online, of de bot als er niemand te vinden is.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Emotes = require(ReplicatedStorage.Shared.Emotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ArtLoader = require(script.Parent.ArtLoader)
local Battle = require(script.Parent.Battle)
local Bot = require(script.Parent.Bot)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Leaderboard = require(script.Parent.Leaderboard)
local Matchmaking = require(script.Parent.Matchmaking)
local PlayerData = require(script.Parent.PlayerData)
local Progress = require(script.Parent.Progress)
local ServerTypes = require(script.Parent.ServerTypes)

type Battle = ServerTypes.Battle
-- Geen poppetjes: je bent de "generaal" die van bovenaf kijkt.
Players.CharacterAutoLoads = false

-- Echte 3D-modellen ophalen (als er asset-ID's zijn ingevuld).
ArtLoader.start()

local remotes = Net.setup()
local TICK = GameConfig.Battle.TickRate

-- Eén lopend gevecht: online (twee spelers) of tegen de bot (alleen side 1 is een speler).
type Match = {
	Battle: Battle,
	Players: { [number]: Player }, -- side -> speler (wie weggaat, wordt eruit gehaald)
	Online: boolean,
	Slot: number,
	Done: { [number]: boolean }, -- side -> uitslag al verwerkt
	Names: { [number]: string }, -- side -> naam (blijft bewaard als iemand weggaat)
	UserIds: { [number]: number }, -- side -> UserId (0 = bot)
	Crowns: { number }, -- kronen bij de vorige tick (de bot reageert met een emote als dit verandert)
	BotEmoteAt: number, -- os.clock() van de laatste emote van de bot
}

local matches: { [Match]: boolean } = {}
local matchOf: { [Player]: Match } = {}
local sideOf: { [Player]: number } = {}
local slots: { [number]: Match } = {}
local lastPlay: { [Player]: number } = {}
local lastAction: { [Player]: number } = {}
local lastView: { [Player]: number } = {}
local lastEmote: { [Player]: number } = {}
local rng = Random.new()

-- Wedstrijd-server (na een match tussen servers): wie hier hoort en wie er al is.
local expected: { [number]: boolean } = {}
local arrived: { Player } = {}
local isMatchServer = false

local function notice(player: Player, text: string)
	remotes.Notice:FireClient(player, text)
end

local function sendStatus(player: Player, status: BattleTypes.MatchStatus)
	if player.Parent then
		remotes.MatchStatus:FireClient(player, status)
	end
end

-- Elke arena krijgt een eigen plek in de wereld, zodat ze niet over elkaar heen liggen.
local function claimSlot(match: Match): number
	local slot = 0
	while slots[slot] do
		slot += 1
	end
	slots[slot] = match
	return slot
end

local function destroyMatch(match: Match)
	Battle.destroy(match.Battle)
	matches[match] = nil
	if slots[match.Slot] == match then
		slots[match.Slot] = nil
	end
	for _, p in match.Players do
		matchOf[p] = nil
		sideOf[p] = nil
	end
end

-- Haalt een speler uit zijn (afgelopen) gevecht; is er niemand meer, dan ruimen we het op.
local function leaveMatch(player: Player)
	local match = matchOf[player]
	if not match then
		return
	end
	local side = sideOf[player]
	matchOf[player] = nil
	sideOf[player] = nil
	if side then
		match.Players[side] = nil
	end
	if next(match.Players) == nil then
		destroyMatch(match)
	end
end

local function setupFor(player: Player): ServerTypes.SideSetup?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	Progress.refresh(data, os.time())
	local setup = Progress.playerSetup(data)
	if GameConfig.TestDeckInStudio and RunService:IsStudio() then
		-- Testmodus: speel met GameConfig.PlayerDeck, ook met kaarten die je nog niet hebt.
		setup.Deck = table.clone(GameConfig.PlayerDeck)
	end
	return setup
end

-- Start een gevecht. `p2` = nil betekent: tegen de bot.
local function startMatch(p1: Player, p2: Player?)
	local data1 = PlayerData.get(p1)
	local setup1 = setupFor(p1)
	if not data1 or not setup1 or not p1.Parent then
		return
	end
	local setup2: ServerTypes.SideSetup
	if p2 then
		local s2 = setupFor(p2)
		if not s2 or not p2.Parent then
			-- De tweede speler is er niet (meer): dan tegen de bot.
			startMatch(p1, nil)
			return
		end
		setup2 = s2
	else
		setup2 = Progress.botSetup(data1, rng)
	end
	leaveMatch(p1)
	Matchmaking.drop(p1)
	if p2 then
		leaveMatch(p2)
		Matchmaking.drop(p2)
	end

	local match: Match = {
		Battle = nil :: any,
		Players = { [1] = p1 },
		Online = p2 ~= nil,
		Slot = 0,
		Done = {},
		Names = { [1] = p1.DisplayName, [2] = if p2 then p2.DisplayName else "Bot" },
		UserIds = { [1] = p1.UserId, [2] = if p2 then p2.UserId else 0 },
		Crowns = { 0, 0 },
		BotEmoteAt = 0,
	}
	if p2 then
		match.Players[2] = p2
	end
	local slot = claimSlot(match)
	match.Slot = slot
	local origin = Vector3.new(slot * 150, 0, 200)
	match.Battle = Battle.new(origin, `Arena_{slot}`, p1, setup1, p2, setup2)
	matches[match] = true

	local setups = { setup1, setup2 }
	for side, player in match.Players do
		matchOf[player] = match
		sideOf[player] = side
		local other = match.Players[3 - side]
		local data = PlayerData.get(player)
		sendStatus(player, { state = "found", opponent = if other then other.DisplayName else "Bot" })
		remotes.BattleEvent:FireClient(player, {
			kind = "start",
			origin = origin,
			arenaName = match.Battle.ArenaName,
			-- [1] = jij, [2] = tegenstander
			towerLevels = { setups[side].TowerLevel, setups[3 - side].TowerLevel },
			opponentName = if other then other.DisplayName else "Bot",
			online = match.Online,
			arenaTitle = if data then Progression.arenaFor(data.Trophies).Name else "",
		})
	end
	local who = if p2 then `{p1.Name} tegen {p2.Name}` else `{p1.Name} tegen de bot`
	print(`[{GameConfig.GameName}] Gevecht gestart: {who} (arena {slot}).`)
end

-- Verwerkt de uitslag van één kant in het profiel en slaat de trofeeën op in de ranglijst.
local function finishSide(match: Match, side: number, player: Player, result: string): BattleTypes.BattleRewards?
	if match.Done[side] then
		return nil
	end
	match.Done[side] = true
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local sides = match.Battle.Sides
	local rewards = Progress.battleResult(data, result, sides[side].Crowns, os.time())
	Progress.recordBattle(data, {
		Time = os.time(),
		Result = result,
		Opponent = match.Names[3 - side] or "Bot",
		OpponentId = match.UserIds[3 - side] or 0,
		Crowns = sides[side].Crowns,
		OppCrowns = sides[3 - side].Crowns,
		TrophyChange = rewards.trophyChange,
		Deck = table.clone(sides[side].Deck),
		OppDeck = table.clone(sides[3 - side].Deck),
	}, sides[side].Plays)
	Leaderboard.submit(player, data.Trophies)
	PlayerData.push(player)
	return rewards
end

-- "Gevecht"-knop: zoek een tegenstander (of meteen de bot als matchmaking uit staat).
remotes.RequestBattle.OnServerEvent:Connect(function(player: Player)
	local match = matchOf[player]
	if match and match.Battle.Phase ~= "ended" then
		return
	end
	leaveMatch(player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	Matchmaking.join(player, data.Trophies)
end)

remotes.PlayCard.OnServerEvent:Connect(function(player: Player, handIndex: unknown, x: unknown, y: unknown)
	-- Controleer alles wat de client stuurt: die kan liegen.
	if typeof(handIndex) ~= "number" or typeof(x) ~= "number" or typeof(y) ~= "number" then
		return
	end
	if handIndex ~= handIndex or x ~= x or y ~= y then -- NaN
		return
	end
	local now = os.clock()
	if now - (lastPlay[player] or 0) < 0.15 then
		return
	end
	lastPlay[player] = now

	local match = matchOf[player]
	local side = sideOf[player]
	if match and side then
		local px, py = x, y
		if side == 2 then
			-- Rood ziet het veld gedraaid: terugdraaien naar de echte positie.
			px, py = Battle.mirrorPoint(x, y)
		end
		Battle.playCard(match.Battle, side, math.floor(handIndex), px, py)
	end
end)

----------------------------------------------------------------------------------------------------
-- Emotes: een speler kiest een emote uit zijn emote-deck; beide spelers zien hem boven de koningstoren
-- van die speler. Maximaal één per Emotes.Cooldown seconden. Tegen de bot reageert de bot soms terug.
----------------------------------------------------------------------------------------------------

-- Stuurt emote `emoteId` van kant `side` naar iedereen in het gevecht.
local function broadcastEmote(match: Match, side: number, emoteId: string)
	for s, p in match.Players do
		remotes.Emote:FireClient(p, if s == side then "me" else "opponent", emoteId)
	end
end

-- De bot (kant 2) stuurt na een korte pauze soms een emote uit de lijst `kind` (Emotes.BotReactions).
local function botEmote(match: Match, kind: string, chance: number)
	if match.Online or rng:NextNumber() > chance then
		return
	end
	local options = Emotes.BotReactions[kind]
	if not options then
		return
	end
	local now = os.clock()
	if now - match.BotEmoteAt < Emotes.Cooldown + 1 then
		return
	end
	match.BotEmoteAt = now
	local emoteId = options[rng:NextInteger(1, #options)]
	task.delay(rng:NextNumber(0.7, 1.6), function()
		if matches[match] then
			broadcastEmote(match, 2, emoteId)
		end
	end)
end

remotes.Emote.OnServerEvent:Connect(function(player: Player, slot: unknown)
	if typeof(slot) ~= "number" or slot ~= slot then
		return
	end
	local match = matchOf[player]
	local side = sideOf[player]
	local data = PlayerData.get(player)
	if not match or not side or not data then
		return
	end
	local now = os.clock()
	if now - (lastEmote[player] or 0) < Emotes.Cooldown - 0.1 then
		return
	end
	local emoteId = data.EmoteDeck[math.floor(slot)]
	if type(emoteId) ~= "string" or not Emotes.isOwned(emoteId, data.Emotes) then
		return
	end
	lastEmote[player] = now
	broadcastEmote(match, side, emoteId)
	botEmote(match, "reply", 0.35)
end)

Players.PlayerRemoving:Connect(function(player)
	Matchmaking.drop(player)
	local match = matchOf[player]
	local side = sideOf[player]
	if match and side and match.Battle.Phase ~= "ended" and not match.Battle.EndAnnounced then
		-- Weggaan tijdens een gevecht telt als verlies (anders kun je verliezen ontlopen).
		finishSide(match, side, player, "lose")
		local other = match.Players[3 - side]
		if match.Online and other then
			-- De ander wint meteen.
			local battle = match.Battle
			battle.Phase = "ended"
			battle.Result = 3 - side
			battle.TimeLeft = 0
			notice(other, "Je tegenstander is weggegaan. Jij wint!")
		end
	end
	leaveMatch(player)
	Leaderboard.flush(player)
	PlayerData.release(player)
	lastAction[player] = nil
	lastView[player] = nil
	lastPlay[player] = nil
	lastEmote[player] = nil
	local index = table.find(arrived, player)
	if index then
		table.remove(arrived, index)
	end
end)

Matchmaking.init({
	onMatch = function(a, b)
		startMatch(a, b)
	end,
	onBot = function(player)
		if player.Parent and not matchOf[player] then
			startMatch(player, nil)
		end
	end,
	onStatus = sendStatus,
})

-- De vaste klok van alle gevechten.
local function announceEnd(match: Match)
	local battle = match.Battle
	battle.EndAnnounced = true
	if not match.Online then
		botEmote(match, if battle.Result == 2 then "win" else "lose", 0.7)
	end
	for side, player in match.Players do
		local result = if battle.Result == side then "win" elseif battle.Result == 0 then "draw" else "lose"
		remotes.BattleEvent:FireClient(player, {
			kind = "end",
			result = result,
			-- [1] = jij, [2] = tegenstander
			crowns = { battle.Sides[side].Crowns, battle.Sides[3 - side].Crowns },
			rewards = finishSide(match, side, player, result),
		})
	end
end

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator = math.min(accumulator + dt, TICK * 5)
	while accumulator >= TICK do
		accumulator -= TICK
		for match in matches do
			local battle = match.Battle
			Battle.step(battle, TICK)
			if not match.Online then
				Bot.update(battle, TICK)
				-- Kroon erbij of eraf: de bot reageert soms met een emote.
				for side = 1, 2 do
					local crowns = battle.Sides[side].Crowns
					if crowns > match.Crowns[side] then
						botEmote(match, if side == 2 then "gotCrown" else "lostCrown", 0.6)
					end
					match.Crowns[side] = crowns
				end
			end
			for side, player in match.Players do
				remotes.BattleState:FireClient(player, Battle.snapshot(battle, side))
			end
			Battle.clearEffects(battle)

			if battle.Phase == "ended" and not battle.EndAnnounced then
				announceEnd(match)
			end
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Lobby: profiel laden en acties van de speler uitvoeren
----------------------------------------------------------------------------------------------------

PlayerData.init(remotes.ProfileData)

local function onlineEntries(): { Leaderboard.Entry }
	local list: { Leaderboard.Entry } = {}
	for _, p in Players:GetPlayers() do
		local data = PlayerData.get(p)
		if data then
			table.insert(list, { Name = p.DisplayName, Trophies = data.Trophies, UserId = p.UserId })
		end
	end
	return list
end

-- Wedstrijd-server: zijn beide spelers er en is hun profiel geladen? Dan begint het gevecht.
local function tryStartArrivals()
	if not isMatchServer then
		return
	end
	local ready: { Player } = {}
	for _, p in arrived do
		if p.Parent and not matchOf[p] and PlayerData.get(p) then
			table.insert(ready, p)
		end
	end
	if #ready >= 2 then
		isMatchServer = false
		table.clear(arrived)
		startMatch(ready[1], ready[2])
	end
end

local function onArrived(player: Player)
	if isMatchServer and expected[player.UserId] and not table.find(arrived, player) then
		table.insert(arrived, player)
		sendStatus(player, { state = "waiting" })
		tryStartArrivals()
	end
end

local function onPlayerAdded(player: Player)
	PlayerData.load(player, function(_, data)
		Progress.refresh(data, os.time())
		PlayerData.push(player)
		Leaderboard.submit(player, data.Trophies)
		onArrived(player)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Zijn we een wedstrijd-server (gereserveerd na een match tussen twee servers)?
task.spawn(function()
	local info = Matchmaking.matchServerInfo()
	if not info then
		return
	end
	isMatchServer = true
	for _, userId in info.Players do
		expected[userId] = true
	end
	for _, p in Players:GetPlayers() do
		if PlayerData.get(p) then
			onArrived(p)
		end
	end
	-- Komt de tegenstander niet opdagen? Dan speel je tegen de bot.
	task.delay(GameConfig.Matchmaking.ArrivalTimeout, function()
		if not isMatchServer then
			return
		end
		isMatchServer = false
		for _, p in arrived do
			if p.Parent and not matchOf[p] then
				notice(p, "Je tegenstander kwam niet opdagen. Je speelt tegen de bot.")
				startMatch(p, nil)
			end
		end
		table.clear(arrived)
	end)
end)

-- Alle knoppen in de lobby komen hier binnen. Controleer alles: de client kan liegen.
remotes.LobbyAction.OnServerEvent:Connect(function(player: Player, action: unknown, a: unknown, b: unknown)
	if typeof(action) ~= "string" then
		return
	end
	local now = os.clock()
	if now - (lastAction[player] or 0) < 0.12 then
		return
	end
	lastAction[player] = now

	local data = PlayerData.get(player)
	if not data then
		return
	end
	local time = os.time()
	Progress.refresh(data, time)

	local ok, err = true, nil :: string?
	local reward: BattleTypes.ChestReward? = nil
	if action == "Home" then
		-- Terug naar de lobby: ruim een afgelopen gevecht op.
		local match = matchOf[player]
		if match and match.Battle.Phase == "ended" then
			leaveMatch(player)
		end
	elseif action == "CancelSearch" then
		Matchmaking.cancel(player)
		return
	elseif action == "SetDeck" then
		if typeof(a) == "number" and typeof(b) == "string" then
			ok, err = Progress.setDeck(data, a, b)
		end
	elseif action == "SetEmote" then
		if typeof(a) == "number" and typeof(b) == "string" then
			ok, err = Progress.setEmote(data, a, b)
		end
	elseif action == "BuyEmote" then
		if typeof(a) == "string" then
			ok, err = Progress.buyEmote(data, a)
			if ok then
				local emote = Emotes.get(a)
				notice(player, `Nieuwe emote: {if emote then emote.Name else a}!`)
			end
		end
	elseif action == "Upgrade" then
		if typeof(a) == "string" then
			ok, err = Progress.upgrade(data, a)
		end
	elseif action == "SeenCard" then
		if typeof(a) == "string" then
			data.NewCards[a] = nil
		end
	elseif action == "UnlockChest" then
		if typeof(a) == "number" then
			ok, err = Progress.startUnlock(data, a, time)
		end
	elseif action == "OpenChest" then
		if typeof(a) == "number" then
			reward, err = Progress.openSlot(data, a, time, rng)
		end
	elseif action == "FreeChest" then
		reward, err = Progress.claimFree(data, time, rng)
	elseif action == "CrownChest" then
		reward, err = Progress.claimCrown(data, time, rng)
	elseif action == "Daily" or action == "Gift" then
		local result
		if action == "Daily" then
			result, err = Progress.claimDaily(data, time, rng)
		else
			result, err = Progress.claimGift(data, time, rng)
		end
		if result then
			remotes.RewardClaimed:FireClient(player, result)
		end
	elseif action == "SetSettings" then
		ok = Progress.setSettings(data, a)
		if ok then
			-- Geen PlayerData.push nodig: de client heeft de nieuwe waarden al.
			return
		end
	elseif action == "ViewProfile" then
		if typeof(a) == "number" and a == a and a > 0 then
			local userId = math.floor(a)
			local clock = os.clock()
			if clock - (lastView[player] or 0) < 1.5 then
				return
			end
			lastView[player] = clock
			task.spawn(function()
				local target = Players:GetPlayerByUserId(userId)
				local viewData = if target then PlayerData.get(target) else PlayerData.view(userId)
				local name = if target then target.DisplayName else nil
				if viewData and not name then
					local okName, fetched = pcall(function()
						return Players:GetNameFromUserIdAsync(userId)
					end)
					name = if okName and type(fetched) == "string" then fetched else "Speler"
				end
				if player.Parent then
					remotes.PublicProfile:FireClient(
						player,
						if viewData then Progress.publicProfile(viewData, userId, name or "Speler") else nil
					)
				end
			end)
		end
		return
	elseif action == "Leaderboard" then
		task.spawn(function()
			remotes.LeaderboardData:FireClient(player, Leaderboard.get(onlineEntries()))
		end)
		return
	else
		return
	end

	if not ok or err then
		notice(player, err or "Dat lukt nu niet")
	end
	if reward then
		remotes.ChestOpened:FireClient(player, reward)
	end
	PlayerData.push(player)
end)

-- Speeltijd tellen voor de speeltijd-cadeaus: elke seconde, voor iedereen die online is.
task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(1)
		local now = os.clock()
		local dt = math.min(5, now - last)
		last = now
		local time = os.time()
		for _, p in Players:GetPlayers() do
			local data = PlayerData.get(p)
			if data and Progress.addPlaytime(data, dt, time) then
				PlayerData.push(p)
			end
		end
	end
end)

print(`[{GameConfig.GameName}] Server gestart, versie {GameConfig.Version}.`)
