--!strict
-- Startpunt van de server. Staat in Studio onder ServerScriptService > Server > Main.
-- Elke speler heeft een lobby (deck, kisten, trofeeën). Met de Gevecht-knop zoek je een tegenstander
-- (Matchmaking.luau): een echte speler online, of de bot als er niemand te vinden is.
-- Met "Speel met vriend" maak je een code of tik je die van een vriend in (FriendBattles.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Emotes = require(ReplicatedStorage.Shared.Emotes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Progression = require(ReplicatedStorage.Shared.Progression)
local Season = require(ReplicatedStorage.Shared.Season)
local ArtLoader = require(script.Parent.ArtLoader)
local Battle = require(script.Parent.Battle)
local BattlePass = require(script.Parent.BattlePass)
local Bot = require(script.Parent.Bot)
local FriendBattles = require(script.Parent.FriendBattles)
local BotBrain = require(script.Parent.BotBrain)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Leaderboard = require(script.Parent.Leaderboard)
local Matchmaking = require(script.Parent.Matchmaking)
local PlayerData = require(script.Parent.PlayerData)
local Progress = require(script.Parent.Progress)
local ServerTypes = require(script.Parent.ServerTypes)
local ShopServer = require(script.Parent.ShopServer)
local Tutorial = require(script.Parent.Tutorial)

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
	Friendly: boolean, -- vriendengevecht: geen trofeeën, kist of goud, en weggaan kost niets
	Slot: number,
	Done: { [number]: boolean }, -- side -> uitslag al verwerkt
	Names: { [number]: string }, -- side -> naam (blijft bewaard als iemand weggaat)
	UserIds: { [number]: number }, -- side -> UserId (0 = bot)
	Crowns: { number }, -- kronen bij de vorige tick (de bot reageert met een emote als dit verandert)
	BotEmoteAt: number, -- os.clock() van de laatste emote van de bot
	Tutorial: boolean, -- speluitleg tegen de oefenbot (telt niet mee voor trofeeën)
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
-- Kist van de speluitleg: wordt geopend zodra de speler terug in de lobby is.
local tutorialChest: { [Player]: BattleTypes.ChestReward } = {}

-- Wedstrijd-server (na een match tussen servers): wie hier hoort en wie er al is.
local expected: { [number]: boolean } = {}
local arrived: { Player } = {}
local isMatchServer = false
local isFriendServer = false -- wedstrijd-server voor een vriendengevecht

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

-- Welke arena ziet deze speler? De arena die bij je trofeeën hoort (de speluitleg speelt in de
-- Trainingsdojo, arena 0). In Studio kun je met GameConfig.StudioArena elke arena bekijken.
local function arenaToShow(data: Progression.ProfileData?): (number, string)
	local index = 1
	if GameConfig.StudioArena ~= nil and RunService:IsStudio() then
		index = GameConfig.StudioArena
	elseif data then
		index = Progression.arenaFor(data.Trophies).Index
	end
	if index == 0 then
		return 0, "Trainingsdojo"
	end
	local arena = Progression.Arenas[index]
	return index, if arena then arena.Name else ""
end

-- Start een gevecht. `p2` = nil betekent: tegen de bot. `friendly` = vriendengevecht (telt niet mee).
local function startMatch(p1: Player, p2: Player?, friendly: boolean?)
	local data1 = PlayerData.get(p1)
	local setup1 = setupFor(p1)
	if not data1 or not setup1 or not p1.Parent then
		return
	end
	local setup2: ServerTypes.SideSetup
	local botDifficulty = "Normal"
	if p2 then
		local s2 = setupFor(p2)
		if not s2 or not p2.Parent then
			if friendly then
				-- Geen bot in plaats van je vriend: gewoon terug naar de lobby.
				remotes.FriendStatus:FireClient(p1, { state = "error", message = "Je vriend is er niet meer." })
				return
			end
			-- De tweede speler is er niet (meer): dan tegen de bot.
			startMatch(p1, nil)
			return
		end
		setup2 = s2
	else
		botDifficulty = Bot.difficultyFor(data1.Trophies, GameConfig.Bot)
		setup2 = Progress.botSetup(data1, rng, botDifficulty)
	end
	leaveMatch(p1)
	Matchmaking.drop(p1)
	FriendBattles.drop(p1)
	if p2 then
		leaveMatch(p2)
		Matchmaking.drop(p2)
		FriendBattles.drop(p2)
	end
	local isFriendly = friendly == true and p2 ~= nil

	local botName = `Bot ({BotBrain.DisplayNames[botDifficulty] or botDifficulty})`
	local match: Match = {
		Battle = nil :: any,
		Players = { [1] = p1 },
		Online = p2 ~= nil,
		Friendly = isFriendly,
		Slot = 0,
		Done = {},
		Names = { [1] = p1.DisplayName, [2] = if p2 then p2.DisplayName else botName },
		UserIds = { [1] = p1.UserId, [2] = if p2 then p2.UserId else 0 },
		Crowns = { 0, 0 },
		BotEmoteAt = 0,
		Tutorial = false,
	}
	if p2 then
		match.Players[2] = p2
	end
	local slot = claimSlot(match)
	match.Slot = slot
	local origin = Vector3.new(slot * 150, 0, 200)
	match.Battle = Battle.new(origin, `Arena_{slot}`, p1, setup1, p2, setup2, botDifficulty)
	matches[match] = true

	local setups = { setup1, setup2 }
	for side, player in match.Players do
		matchOf[player] = match
		sideOf[player] = side
		local data = PlayerData.get(player)
		local arenaIndex, arenaTitle = arenaToShow(data)
		sendStatus(player, { state = "found", opponent = match.Names[3 - side] or "Bot" })
		remotes.BattleEvent:FireClient(player, {
			kind = "start",
			origin = origin,
			arenaName = match.Battle.ArenaName,
			-- [1] = jij, [2] = tegenstander
			towerLevels = { setups[side].TowerLevel, setups[3 - side].TowerLevel },
			opponentName = match.Names[3 - side] or "Bot",
			online = match.Online,
			friendly = match.Friendly,
			arenaTitle = if match.Friendly then "Vriendengevecht" else arenaTitle,
			arenaIndex = arenaIndex,
		})
	end
	local who = if p2 then `{p1.Name} tegen {p2.Name}` else `{p1.Name} tegen de bot ({botDifficulty})`
	if isFriendly then
		who ..= " (vriendengevecht)"
	end
	print(`[{GameConfig.GameName}] Gevecht gestart: {who} (arena {slot}).`)
end

-- Speluitleg: een oefengevecht tegen een zwakke bot, met vaste stappen (zie Tutorial.luau).
local function startTutorial(player: Player)
	local data = PlayerData.get(player)
	if not data or not player.Parent then
		return
	end
	leaveMatch(player)
	Matchmaking.drop(player)
	local setup: ServerTypes.SideSetup = {
		Deck = table.clone(Tutorial.Deck),
		Levels = {},
		BaseLevel = 1,
		TowerLevel = 1,
	}
	local match: Match = {
		Battle = nil :: any,
		Players = { [1] = player },
		Online = false,
		Slot = 0,
		Done = {},
		Names = { [1] = player.DisplayName, [2] = "Oefenbot" },
		UserIds = { [1] = player.UserId, [2] = 0 },
		Friendly = false,
		Crowns = { 0, 0 },
		BotEmoteAt = math.huge, -- de oefenbot stuurt geen emotes
		Tutorial = true,
	}
	local slot = claimSlot(match)
	match.Slot = slot
	local origin = Vector3.new(slot * 150, 0, 200)
	match.Battle = Battle.new(origin, `Arena_{slot}`, player, setup, nil, table.clone(setup))
	Tutorial.setup(match.Battle)
	matches[match] = true
	matchOf[player] = match
	sideOf[player] = 1
	remotes.BattleEvent:FireClient(player, {
		kind = "start",
		origin = origin,
		arenaName = match.Battle.ArenaName,
		towerLevels = { 1, 1 },
		opponentName = "Oefenbot",
		online = false,
		arenaTitle = "Speluitleg",
		arenaIndex = 0, -- de speluitleg speelt in de Trainingsdojo
	})
	print(`[{GameConfig.GameName}] Speluitleg gestart voor {player.Name} (arena {slot}).`)
end

-- Speluitleg klaar of overgeslagen: kist geven (eenmalig) en bewaren tot de speler in de lobby is.
local function finishTutorial(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local reward = Progress.finishTutorial(data, rng)
	if reward then
		tutorialChest[player] = reward
	end
	PlayerData.push(player)
end

-- Terug in de lobby na de speluitleg: de kist gaat open.
local function deliverTutorialChest(player: Player)
	local reward = tutorialChest[player]
	if not reward then
		return
	end
	tutorialChest[player] = nil
	notice(player, "Speluitleg klaar! Hier is je eerste kist.")
	remotes.ChestOpened:FireClient(player, reward)
end

-- Verwerkt de uitslag van één kant in het profiel en slaat de trofeeën op in de ranglijst.
local function finishSide(match: Match, side: number, player: Player, result: string): BattleTypes.BattleRewards?
	if match.Done[side] then
		return nil
	end
	match.Done[side] = true
	if match.Tutorial then
		-- Oefengevecht: geen trofeeën of geschiedenis, wel de kist van de speluitleg.
		finishTutorial(player)
		return nil
	end
	if match.Friendly then
		-- Vriendengevecht: geen trofeeën, kist, goud of statistieken.
		return nil
	end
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
	-- VIP-goud (past `rewards` aan voor het eindscherm).
	ShopServer.onBattle(player, data, rewards)
	-- Challenges: wat er in dit gevecht gebeurde telt mee.
	Progress.challengeBattle(data, {
		Result = result,
		Crowns = sides[side].Crowns,
		OppCrowns = sides[3 - side].Crowns,
		Towers = sides[side].Towers,
		Kills = sides[side].Kills,
		Duration = math.max(0, match.Battle.Clock - GameConfig.Battle.CountdownTime),
		Plays = sides[side].Plays,
	})
	-- Aura Pass XP (VIP krijgt een bonus).
	rewards.passXp = BattlePass.onBattle(data, result, sides[side].Crowns, ShopServer.isVip(player), os.time())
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
	FriendBattles.drop(player)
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
	FriendBattles.drop(player)
	local match = matchOf[player]
	local side = sideOf[player]
	if match and side and not match.Tutorial and match.Battle.Phase ~= "ended" and not match.Battle.EndAnnounced then
		-- Weggaan tijdens een gevecht telt als verlies (anders kun je verliezen ontlopen).
		finishSide(match, side, player, "lose")
		local other = match.Players[3 - side]
		if match.Online and other then
			-- De ander wint meteen.
			local battle = match.Battle
			battle.Phase = "ended"
			battle.Result = 3 - side
			battle.TimeLeft = 0
			notice(
				other,
				if match.Friendly
					then "Je vriend is weggegaan. Jij wint!"
					else "Je tegenstander is weggegaan. Jij wint!"
			)
		end
	end
	leaveMatch(player)
	ShopServer.playerRemoving(player)
	Leaderboard.flush(player)
	PlayerData.release(player)
	lastAction[player] = nil
	lastView[player] = nil
	lastPlay[player] = nil
	lastEmote[player] = nil
	tutorialChest[player] = nil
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

FriendBattles.init({
	onMatch = function(host, guest)
		startMatch(host, guest, true)
	end,
	onStatus = function(player, status)
		if player.Parent then
			remotes.FriendStatus:FireClient(player, status)
		end
	end,
	onBusy = function(player)
		-- Wie een code maakt of invoert, zoekt niet meer naar een gewone tegenstander.
		if Matchmaking.isSearching(player) then
			Matchmaking.cancel(player)
		end
		local match = matchOf[player]
		if match and match.Battle.Phase == "ended" then
			leaveMatch(player)
		end
	end,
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
			if match.Tutorial then
				Tutorial.update(battle, TICK)
			elseif not match.Online then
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
ShopServer.init(remotes)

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
		startMatch(ready[1], ready[2], isFriendServer)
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
		ShopServer.refresh(player, data, os.time())
		BattlePass.refresh(data, os.time())
		PlayerData.push(player)
		task.spawn(function()
			-- Winkelregels voor deze speler (NL/BE, VIP). Yields, dus los van de rest.
			ShopServer.playerAdded(player, data)
			if player.Parent then
				PlayerData.push(player)
			end
		end)
		Leaderboard.submit(player, data.Trophies)
		onArrived(player)
		if not expected[player.UserId] then
			-- Binnengekomen via een uitnodiging van een vriend? Dan meteen naar zijn code.
			FriendBattles.fromJoinData(player)
		end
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
	isFriendServer = info.Friendly == true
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
				if isFriendServer then
					-- Geen bot bij een vriendengevecht: terug naar de lobby.
					sendStatus(p, { state = "idle" })
					notice(p, "Je vriend kwam niet opdagen.")
				else
					notice(p, "Je tegenstander kwam niet opdagen. Je speelt tegen de bot.")
					startMatch(p, nil)
				end
			end
		end
		table.clear(arrived)
	end)
end)

-- Speluitleg: starten (nieuwe speler, of opnieuw vanuit de instellingen), verder tikken of overslaan.
remotes.TutorialAction.OnServerEvent:Connect(function(player: Player, action: unknown, a: unknown)
	if typeof(action) ~= "string" then
		return
	end
	local match = matchOf[player]
	if action == "start" then
		local data = PlayerData.get(player)
		if not data or not GameConfig.Tutorial.Enabled or isMatchServer then
			return
		end
		-- Alleen als je de uitleg nog niet deed, of als je hem zelf opnieuw wilt spelen (a = true).
		if data.TutorialDone and a ~= true then
			return
		end
		if match and match.Battle.Phase ~= "ended" then
			return
		end
		startTutorial(player)
	elseif action == "next" then
		if match and match.Tutorial and typeof(a) == "number" then
			Tutorial.next(match.Battle, a)
		end
	elseif action == "skip" then
		if match and match.Tutorial then
			finishTutorial(player)
			leaveMatch(player)
			deliverTutorialChest(player)
		else
			-- Overslaan vanuit de lobby (nog niet begonnen): ook klaar.
			local data = PlayerData.get(player)
			if data and not data.TutorialDone then
				finishTutorial(player)
				deliverTutorialChest(player)
			end
		end
	end
end)

-- Alle knoppen in de lobby komen hier binnen. Controleer alles: de client kan liegen.
remotes.LobbyAction.OnServerEvent:Connect(function(player: Player, action: unknown, a: unknown, b: unknown, c: unknown)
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
	ShopServer.refresh(player, data, time)
	BattlePass.refresh(data, time)

	local ok, err = true, nil :: string?
	local reward: BattleTypes.ChestReward? = nil
	if action == "Home" then
		-- Terug naar de lobby: ruim een afgelopen gevecht op.
		local match = matchOf[player]
		if match and match.Battle.Phase == "ended" then
			leaveMatch(player)
		end
		deliverTutorialChest(player)
	elseif action == "CancelSearch" then
		Matchmaking.cancel(player)
		return
	elseif action == "FriendCreate" or action == "FriendJoin" then
		local match = matchOf[player]
		if match and match.Battle.Phase ~= "ended" then
			return -- eerst je gevecht afmaken
		end
		if action == "FriendCreate" then
			task.spawn(FriendBattles.create, player)
		else
			FriendBattles.join(player, a)
		end
		return
	elseif action == "FriendCancel" then
		FriendBattles.cancel(player)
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
	elseif action == "SetFavorite" then
		if typeof(a) == "string" and #a <= 64 then
			ok, err = Progress.setFavorite(data, a)
		end
	elseif action == "SeenCard" then
		if typeof(a) == "string" then
			data.NewCards[a] = nil
		end
	elseif action == "UnlockChest" then
		if typeof(a) == "number" then
			ok, err = Progress.startUnlock(data, a, time)
			if ok then
				ShopServer.afterUnlock(player, data, a, time)
			end
		end
	elseif action == "OpenChest" then
		if typeof(a) == "number" then
			reward, err = Progress.openSlot(data, a, time, rng)
		end
	elseif action == "FreeChest" then
		reward, err = Progress.claimFree(data, time, rng)
	elseif action == "CrownChest" then
		reward, err = Progress.claimCrown(data, time, rng)
	elseif action == "Daily" or action == "Gift" or action == "Challenge" then
		local result
		if action == "Daily" then
			result, err = Progress.claimDaily(data, time, rng)
		elseif action == "Gift" then
			result, err = Progress.claimGift(data, time, rng)
		elseif typeof(a) == "string" and typeof(b) == "number" and b == b then
			result, err = Progress.claimChallenge(data, a, math.floor(b), time, rng)
			if result then
				-- Missies geven ook Aura Pass XP.
				BattlePass.addXp(data, if a == "Weekly" then Season.Xp.WeeklyMission else Season.Xp.DailyMission)
			end
		else
			return
		end
		if result then
			remotes.RewardClaimed:FireClient(player, result)
		end
	elseif action == "PassClaim" then
		if typeof(a) == "string" and typeof(b) == "number" and b == b then
			local claim
			claim, reward, err = BattlePass.claim(data, a, b, time, rng)
			if claim then
				remotes.PassClaimed:FireClient(player, claim)
			end
		end
	elseif action == "PassBuy" then
		ok, err = BattlePass.buyPremium(data, time)
	elseif action == "PassTier" then
		-- Niet waar betaalde willekeurige items verboden zijn (NL/BE): de gratis rij heeft kisten.
		ok, err = BattlePass.buyTier(data, time, ShopServer.isRestricted(player))
	elseif action == "Shop" then
		local shopResult
		ok, err, shopResult = ShopServer.action(player, data, a, b, c, time)
		if shopResult then
			remotes.ShopResult:FireClient(player, shopResult)
		end
	elseif action == "Road" then
		if typeof(a) == "number" and a == a then
			local result
			result, err = Progress.claimRoad(data, math.floor(a), rng)
			if result then
				remotes.RewardClaimed:FireClient(player, result)
			end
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
			if
				data
				and (
					Progress.addPlaytime(data, dt, time)
					or Progress.rollChallenges(data, time)
					or ShopServer.refresh(p, data, time)
					or BattlePass.refresh(data, time)
				)
			then
				PlayerData.push(p)
			end
		end
	end
end)

print(`[{GameConfig.GameName}] Server gestart, versie {GameConfig.Version}.`)
