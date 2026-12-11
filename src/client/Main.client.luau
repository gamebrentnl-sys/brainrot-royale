--!strict
-- Startpunt van de client (de speler). Staat in Studio onder
-- StarterPlayer > StarterPlayerScripts > Client > Main.
-- Fase 1: koppelt camera, scherm, invoer en de weergave van het gevecht aan elkaar.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local BattleTypes = require(ReplicatedStorage.Shared.BattleTypes)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local BattleAudio = require(script.Parent.BattleAudio)
local BattleRenderer = require(script.Parent.BattleRenderer)
local BattleUI = require(script.Parent.BattleUI)
local CameraController = require(script.Parent.CameraController)
local Placement = require(script.Parent.Placement)
local SceneLighting = require(script.Parent.SceneLighting)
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

BattleUI.init(playerGui, function()
	remotes.RequestBattle:FireServer()
end)
BattleAudio.init(playerGui)
BattleUI.SelectionChanged:Connect(BattleAudio.cardSelected)

-- Valt er een toren, dan vliegt er een kroon naar de teller van de andere kant.
BattleRenderer.TowerFallen:Connect(function(side: number, position: Vector3)
	BattleUI.flyCrown(position, if side == 1 then 2 else 1)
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
		BattleRenderer.start(origin)
		BattleAudio.start()
		Placement.start(origin)
		BattleUI.showStart()
		CameraController.focus(origin, BattleUI, BattleUI.LayoutChanged)
	elseif event.kind == "end" then
		BattleUI.showResult(event.result or "draw", event.crowns or { 0, 0 })
		BattleAudio.showResult(event.result or "draw")
	end
end)

remotes.BattleState.OnClientEvent:Connect(function(snapshot: BattleTypes.Snapshot)
	BattleRenderer.apply(snapshot)
	BattleAudio.apply(snapshot)
	BattleUI.update(snapshot)
	Placement.apply(snapshot)
end)

-- Vraag de server om een gevecht te starten.
remotes.RequestBattle:FireServer()

print(`[{GameConfig.GameName}] Client gestart voor {player.Name}.`)
