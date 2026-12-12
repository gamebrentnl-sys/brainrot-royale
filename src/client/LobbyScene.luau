--!strict
-- 3D-achtergrond van de lobby: een arena ver weg in de wereld, met de eerste kaarten uit je deck
-- voor de blauwe koningstoren. De camera zweeft langzaam heen en weer, zodat de lobby leeft.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Cards = require(ReplicatedStorage.Shared.Cards)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local ArenaThemes = require(script.Parent.ArenaThemes)
local BakedArena = require(script.Parent.BakedArena)
local CharacterModels = require(script.Parent.CharacterModels)
local SceneLighting = require(script.Parent.SceneLighting)

local LobbyScene = {}

-- Ver weg van de gevechtsarena's (die liggen bij Z = 200).
local ORIGIN = Vector3.new(0, 0, -900)
local TILE = ArenaLayout.TileSize

local arena: Folder? = nil
local crowd: Folder? = nil
local crowdIds = ""
local connection: RBXScriptConnection? = nil
local models: { { Model: Model, Base: CFrame, Phase: number } } = {}

-- De lobby laat de arena zien waar je nu in zit (volgens je trofeeën).
local arenaIndex = 1
local showing = false

local function build(force: boolean?)
	local current = arena
	if current and current.Parent then
		if current:GetAttribute("ArenaIndex") == arenaIndex and not force then
			return
		end
		current:Destroy()
	end
	arena = ArenaBuilder.build(ORIGIN, "LobbyArena", arenaIndex)
end

-- Licht passend bij de arena die er nu staat (een gebakken arena krijgt neutraal licht, zie SceneLighting).
local function applyLight()
	local current = arena
	SceneLighting.setMood(ArenaThemes.get(arenaIndex).Mood, current ~= nil and current:GetAttribute("Baked") == true)
end

-- Komt de gebakken arena pas binnen nadat de lobby al gebouwd is (de server laadt hem bij het starten), bouw dan
-- opnieuw zodat je meteen de mooie versie ziet.
BakedArena.onTemplateAdded(function(index: number)
	local current = arena
	if showing and index == arenaIndex and not (current and current:GetAttribute("Baked")) then
		build(true)
		applyLight()
	end
end)

-- Kies welke arena de lobby toont (0 = Trainingsdojo, 1-6 = arena's). Bouwt opnieuw als hij al zichtbaar is.
function LobbyScene.setArena(index: number)
	if index == arenaIndex then
		return
	end
	arenaIndex = index
	if showing then
		build()
		applyLight()
	end
end

-- Zet tot 4 poppetjes uit je deck voor de koningstoren.
function LobbyScene.setCrowd(deck: { string })
	local ids = table.concat(deck, ",", 1, math.min(4, #deck))
	if ids == crowdIds and crowd and crowd.Parent then
		return
	end
	crowdIds = ids
	local old = crowd
	if old then
		old:Destroy()
	end
	models = {}
	local folder = Instance.new("Folder")
	folder.Name = "LobbyCrowd"
	folder.Parent = Workspace
	crowd = folder
	local spots = { { 5.5, 10 }, { 12.5, 10 }, { 7.5, 12.5 }, { 10.5, 12.5 } }
	for i = 1, math.min(4, #deck) do
		local card = Cards.get(deck[i])
		local troop = card and card.Troop
		local height = if troop then troop.Height * TILE * CharacterModels.VisualScale * 1.3 else 6
		local model = CharacterModels.build(deck[i], math.clamp(height, 4, 11))
		local spot = spots[i]
		local position = ArenaLayout.toWorld(ORIGIN, spot[1], spot[2])
		local base = CFrame.lookAt(position, position + Vector3.new(0, 0, 1))
		model:PivotTo(base)
		model.Parent = folder
		table.insert(models, { Model = model, Base = base, Phase = i * 1.3 })
	end
end

function LobbyScene.show()
	showing = true
	build()
	local current = arena
	if current then
		current:SetAttribute("Paused", nil)
	end
	applyLight()
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 40
	local focus = ArenaLayout.toWorld(ORIGIN, ArenaLayout.Width / 2, 12, 2)
	if connection then
		connection:Disconnect()
	end
	local clock = 0
	connection = RunService.RenderStepped:Connect(function(dt)
		clock += dt
		local cam = Workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		-- Langzaam heen en weer zwaaien boven de blauwe helft.
		local angle = math.sin(clock * 0.12) * math.rad(22)
		local offset = CFrame.Angles(0, angle, 0) * Vector3.new(0, 48, 80)
		cam.CFrame = CFrame.lookAt(focus + offset, focus)
		-- Poppetjes wiebelen een beetje op hun plek.
		for _, entry in models do
			local t = clock * 2.2 + entry.Phase
			entry.Model:PivotTo(
				entry.Base * CFrame.new(0, math.abs(math.sin(t)) * 0.6, 0) * CFrame.Angles(0, 0, math.sin(t) * 0.08)
			)
		end
	end)
end

function LobbyScene.hide()
	showing = false
	-- Zwevende deeltjes van de lobby-arena stilzetten zolang je in een gevecht zit.
	local current = arena
	if current then
		current:SetAttribute("Paused", true)
	end
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

return LobbyScene
