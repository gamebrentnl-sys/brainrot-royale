--!strict
-- Startpunt van de client (de speler). Staat in Studio onder
-- StarterPlayer > StarterPlayerScripts > Client > Main.
-- Koppelt de lobby, camera, scherm, invoer en de weergave van het gevecht aan elkaar.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local BattleAudio = require(script.Parent.BattleAudio)
local BattleEmotes = require(script.Parent.BattleEmotes)
local BattleRenderer = require(script.Parent.BattleRenderer)
local BattleUI = require(script.Parent.BattleUI)
local CameraController = require(script.Parent.CameraController)
local FriendBattle = require(script.Parent.FriendBattle)
local ClientSettings = require(script.Parent.ClientSettings)
local LobbyUI = require(script.Parent.LobbyUI)
local MatchSearch = require(script.Parent.MatchSearch)
local MenuScreens = require(script.Parent.MenuScreens)
local Placement = require(script.Parent.Placement)
local ProfileClient = require(script.Parent.ProfileClient)
local SceneLighting = require(script.Parent.SceneLighting)
local ShopUI = require(script.Parent.ShopUI)
local TutorialUI = require(script.Parent.TutorialUI)
local UIAssets = require(script.Parent.UIAssets)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

-- Standaard Roblox-knoppen die we in een gevecht niet nodig hebben.
pcall(function()
	GuiService.TouchControlsEnabled = false
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

SceneLighting.apply()
UIAssets.preload()

local remotes = Net.setup()

ProfileClient.init(remotes)
ClientSettings.init()

local lastRewards: BattleTypes.BattleRewards? = nil
local lobbyOk = false

-- Terug naar de lobby: gevecht opruimen, camera los, lobby aan.
local function backToLobby()
	TutorialUI.stop()
	BattleUI.clearSelection()
	BattleEmotes.stop()
	BattleRenderer.clear()
	CameraController.release()
	local battleGui = BattleUI.getGui()
	if battleGui then
		battleGui.Enabled = false
	end
	remotes.LobbyAction:FireServer("Home")
	BattleAudio.lobby()
	if lobbyOk then
		LobbyUI.show(lastRewards)
	else
		remotes.RequestBattle:FireServer()
	end
	lastRewards = nil
end

-- Gevecht-knop: zoekscherm tonen en de server vragen een tegenstander te zoeken.
MatchSearch.init(playerGui, function()
	remotes.LobbyAction:FireServer("CancelSearch")
end)
local function findBattle()
	FriendBattle.close()
	MatchSearch.show()
	remotes.RequestBattle:FireServer()
end
remotes.MatchStatus.OnClientEvent:Connect(function(status: BattleTypes.MatchStatus)
	MatchSearch.apply(status)
end)

-- "Met vriend"-knop: code maken of de code van een vriend invoeren.
FriendBattle.init(playerGui, {
	create = function()
		remotes.LobbyAction:FireServer("FriendCreate")
	end,
	join = function(code)
		remotes.LobbyAction:FireServer("FriendJoin", code)
	end,
	cancel = function()
		remotes.LobbyAction:FireServer("FriendCancel")
	end,
})
remotes.FriendStatus.OnClientEvent:Connect(function(status: BattleTypes.FriendStatus)
	FriendBattle.apply(status)
end)

BattleUI.init(playerGui, backToLobby)
BattleEmotes.init(function(slot: number)
	remotes.Emote:FireServer(slot)
end)
BattleEmotes.stop()
remotes.Emote.OnClientEvent:Connect(function(who: unknown, emoteId: unknown)
	if typeof(who) == "string" and typeof(emoteId) == "string" then
		BattleEmotes.show(who, emoteId)
	end
end)
-- Gaat er iets mis met de lobby, dan kun je in elk geval nog gevechten spelen (zie de Output).
local lobbyError
lobbyOk, lobbyError = pcall(LobbyUI.init, playerGui, findBattle, FriendBattle.open)
if not lobbyOk then
	warn("[Lobby] Kon de lobby niet bouwen, je gaat meteen naar een gevecht:", lobbyError)
end
BattleAudio.init(playerGui)

-- Speluitleg: tikken gaat naar de server, overslaan brengt je meteen naar de lobby (met je kist).
TutorialUI.init(playerGui, function(index: number)
	remotes.TutorialAction:FireServer("next", index)
end, function()
	remotes.TutorialAction:FireServer("skip")
	BattleUI.clearSelection()
	BattleRenderer.clear()
	CameraController.release()
	local battleGui = BattleUI.getGui()
	if battleGui then
		battleGui.Enabled = false
	end
	if lobbyOk then
		LobbyUI.show(nil)
	end
end)
if lobbyOk then
	-- Knop "Speluitleg opnieuw" in de instellingen.
	MenuScreens.onReplayTutorial = function()
		remotes.TutorialAction:FireServer("start", true)
	end
end
BattleUI.SelectionChanged:Connect(BattleAudio.cardSelected)

-- Valt er een toren, dan vliegt er een kroon naar de teller van de andere kant.
BattleRenderer.TowerFallen:Connect(function(side: number, position: Vector3)
	BattleUI.flyCrown(position, if side == 1 then 2 else 1)
end)

do
	local battleGui = BattleUI.getGui()
	if battleGui then
		battleGui.Enabled = false
	end
end

remotes.ChestOpened.OnClientEvent:Connect(function(reward: BattleTypes.ChestReward)
	LobbyUI.playChest(reward)
end)
remotes.RewardClaimed.OnClientEvent:Connect(function(result: BattleTypes.RewardResult)
	if lobbyOk then
		LobbyUI.rewardClaimed(result)
	end
end)
remotes.ShopInfo.OnClientEvent:Connect(function(info)
	ShopUI.setInfo(info)
end)
remotes.ShopResult.OnClientEvent:Connect(function(result)
	if lobbyOk then
		ShopUI.result(result)
	end
end)
remotes.PassClaimed.OnClientEvent:Connect(function(claim: BattleTypes.PassClaim)
	if lobbyOk and type(claim) == "table" then
		LobbyUI.passClaimed(claim)
	end
end)
remotes.Notice.OnClientEvent:Connect(function(text: string)
	if typeof(text) == "string" then
		LobbyUI.toast(text)
	end
end)
remotes.LeaderboardData.OnClientEvent:Connect(function(entries)
	LobbyUI.setLeaderboard(entries)
end)
remotes.PublicProfile.OnClientEvent:Connect(function(profile)
	if lobbyOk then
		LobbyUI.showPublicProfile(if type(profile) == "table" then profile else nil)
	end
end)

Placement.init(function(handIndex, x, y)
	remotes.PlayCard:FireServer(handIndex, x, y)
end)

remotes.BattleEvent.OnClientEvent:Connect(function(event: BattleTypes.BattleEvent)
	if event.kind == "start" then
		local origin = event.origin
		if typeof(origin) ~= "Vector3" then
			return
		end
		MatchSearch.hide()
		FriendBattle.close()
		if lobbyOk then
			LobbyUI.hide()
		end
		local battleGui = BattleUI.getGui()
		if battleGui then
			battleGui.Enabled = true
		end
		BattleRenderer.start(origin, event.towerLevels, event.arenaIndex)
		BattleAudio.start(event.arenaTitle)
		Placement.start(origin)
		BattleEmotes.start(origin)
		TutorialUI.start(origin)
		BattleUI.showStart(event)
		CameraController.focus(origin, BattleUI, BattleUI.LayoutChanged)
	elseif event.kind == "end" then
		TutorialUI.stop()
		BattleUI.showResult(event.result or "draw", event.crowns or { 0, 0 })
		BattleAudio.showResult(event.result or "draw")
		lastRewards = event.rewards
		BattleUI.showRewards(event.rewards)
	end
end)

remotes.BattleState.OnClientEvent:Connect(function(snapshot: BattleTypes.Snapshot)
	BattleRenderer.apply(snapshot)
	BattleAudio.apply(snapshot)
	BattleUI.update(snapshot)
	Placement.apply(snapshot)
	TutorialUI.apply(snapshot)
end)

-- Je begint in de lobby. Nieuwe speler? Dan start eerst de speluitleg.
if lobbyOk then
	BattleAudio.lobby()
	LobbyUI.show(nil)
else
	remotes.RequestBattle:FireServer()
end
do
	local asked = false
	local function maybeTutorial()
		local data = ProfileClient.get()
		if not asked and GameConfig.Tutorial.Enabled and data and data.TutorialDone == false then
			asked = true
			remotes.TutorialAction:FireServer("start")
		end
	end
	ProfileClient.Changed:Connect(maybeTutorial)
	maybeTutorial()
end

-- Laat het laadscherm (ReplicatedFirst > LoadingScreen) weten dat alles klaarstaat.
player:SetAttribute("ClientReady", true)

print(`[{GameConfig.GameName}] Client gestart voor {player.Name}.`)
