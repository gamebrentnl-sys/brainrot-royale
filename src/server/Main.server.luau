--!strict
-- Startpunt van de server. Staat in Studio onder ServerScriptService > Server > Main.
-- Fase 1: elke speler krijgt een eigen arena en speelt tegen een bot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Battle = require(script.Parent.Battle)
local Bot = require(script.Parent.Bot)
local ServerTypes = require(script.Parent.ServerTypes)

type Battle = ServerTypes.Battle

-- Geen poppetjes: je bent de "generaal" die van bovenaf kijkt.
Players.CharacterAutoLoads = false

local remotes = Net.setup()
local TICK = GameConfig.Battle.TickRate
local PLAYER_SIDE = 1

local battles: { [Player]: Battle } = {}
local slots: { [number]: Player } = {}
local lastPlay: { [Player]: number } = {}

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
	stopBattle(player)
	local slot = claimSlot(player)
	local origin = Vector3.new(slot * 150, 0, 200)
	local battle = Battle.new(player, origin, `Arena_{player.UserId}`)
	battles[player] = battle
	remotes.BattleEvent:FireClient(player, {
		kind = "start",
		origin = origin,
		arenaName = battle.ArenaName,
	})
	print(`[{GameConfig.GameName}] Gevecht gestart voor {player.Name} (arena {slot}).`)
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
	stopBattle(player)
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
				})
			end
		end
	end
end)

print(`[{GameConfig.GameName}] Server gestart, versie {GameConfig.Version}.`)
