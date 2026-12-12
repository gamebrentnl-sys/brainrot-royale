--!strict
-- Startpunt van de server. Staat in Studio onder ServerScriptService > Server > Main.
-- Elke speler heeft een lobby (deck, kisten, trofeeën) en speelt in een eigen arena tegen een bot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Progression = require(ReplicatedStorage.Shared.Progression)
local ArtLoader = require(script.Parent.ArtLoader)
local Battle = require(script.Parent.Battle)
local Bot = require(script.Parent.Bot)
local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local Leaderboard = require(script.Parent.Leaderboard)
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
local PLAYER_SIDE = 1

local battles: { [Player]: Battle } = {}
local slots: { [number]: Player } = {}
local lastPlay: { [Player]: number } = {}
local lastAction: { [Player]: number } = {}
local rng = Random.new()

-- Elke arena krijgt een eigen plek in de wereld, zodat ze niet over elkaar heen liggen.
local function claimSlot(player: Player): number
	local slot = 0
	while slots[slot] and slots[slot] ~= player do
		slot += 1
	end
	slots[slot] = player
	return slot
end

local function releaseSlot(player: Player)
	for slot, owner in slots do
		if owner == player then
			slots[slot] = nil
		end
	end
end

local function stopBattle(player: Player)
	local battle = battles[player]
	if battle then
		Battle.destroy(battle)
		battles[player] = nil
	end
end

local function startBattle(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	stopBattle(player)
	local slot = claimSlot(player)
	local origin = Vector3.new(slot * 150, 0, 200)
	Progress.refresh(data, os.time())
	local mine = Progress.playerSetup(data)
	if GameConfig.TestDeckInStudio and RunService:IsStudio() then
		-- Testmodus: speel met GameConfig.PlayerDeck, ook met kaarten die je nog niet hebt.
		mine.Deck = table.clone(GameConfig.PlayerDeck)
	end
	local bot = Progress.botSetup(data, rng)
	local battle = Battle.new(player, origin, `Arena_{player.UserId}`, mine, bot)
	battles[player] = battle
	remotes.BattleEvent:FireClient(player, {
		kind = "start",
		origin = origin,
		arenaName = battle.ArenaName,
		towerLevels = { mine.TowerLevel, bot.TowerLevel },
		opponentName = "Bot",
		arenaTitle = Progression.arenaFor(data.Trophies).Name,
	})
	print(`[{GameConfig.GameName}] Gevecht gestart voor {player.Name} (arena {slot}).`)
end

-- Verwerkt de uitslag in het profiel en slaat de trofeeën op in de ranglijst.
local function finishBattle(player: Player, battle: Battle, result: string): BattleTypes.BattleRewards?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local rewards = Progress.battleResult(data, result, battle.Sides[PLAYER_SIDE].Crowns, os.time())
	Leaderboard.submit(player, data.Trophies)
	PlayerData.push(player)
	return rewards
end

remotes.RequestBattle.OnServerEvent:Connect(function(player: Player)
	local battle = battles[player]
	-- Alleen een nieuw gevecht als er nog geen loopt.
	if battle == nil or battle.Phase == "ended" then
		startBattle(player)
	end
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

	local battle = battles[player]
	if battle then
		Battle.playCard(battle, PLAYER_SIDE, math.floor(handIndex), x, y)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	-- Weggaan tijdens een gevecht telt als verlies (anders kun je verliezen ontlopen).
	local battle = battles[player]
	if battle and battle.Phase ~= "ended" and not battle.EndAnnounced then
		battle.EndAnnounced = true
		finishBattle(player, battle, "lose")
	end
	stopBattle(player)
	Leaderboard.flush(player)
	PlayerData.release(player)
	lastAction[player] = nil
	releaseSlot(player)
	lastPlay[player] = nil
end)

-- De vaste klok van het gevecht.
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator = math.min(accumulator + dt, TICK * 5)
	while accumulator >= TICK do
		accumulator -= TICK
		for player, battle in battles do
			Battle.step(battle, TICK)
			Bot.update(battle, TICK)
			remotes.BattleState:FireClient(player, Battle.snapshot(battle, PLAYER_SIDE))
			Battle.clearEffects(battle)

			if battle.Phase == "ended" and not battle.EndAnnounced then
				battle.EndAnnounced = true
				local result = if battle.Result == PLAYER_SIDE
					then "win"
					elseif battle.Result == 0 then "draw"
					else "lose"
				remotes.BattleEvent:FireClient(player, {
					kind = "end",
					result = result,
					crowns = { battle.Sides[1].Crowns, battle.Sides[2].Crowns },
					rewards = finishBattle(player, battle, result),
				})
			end
		end
	end
end)

----------------------------------------------------------------------------------------------------
-- Lobby: profiel laden en acties van de speler uitvoeren
----------------------------------------------------------------------------------------------------

PlayerData.init(remotes.ProfileData)

local function notice(player: Player, text: string)
	remotes.Notice:FireClient(player, text)
end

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

local function onPlayerAdded(player: Player)
	PlayerData.load(player, function(_, data)
		Progress.refresh(data, os.time())
		PlayerData.push(player)
		Leaderboard.submit(player, data.Trophies)
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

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
		local battle = battles[player]
		if battle and battle.Phase == "ended" then
			stopBattle(player)
			releaseSlot(player)
		end
	elseif action == "SetDeck" then
		if typeof(a) == "number" and typeof(b) == "string" then
			ok, err = Progress.setDeck(data, a, b)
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

print(`[{GameConfig.GameName}] Server gestart, versie {GameConfig.Version}.`)
