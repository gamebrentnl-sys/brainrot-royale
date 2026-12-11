--!strict
-- Vaste camera steil boven de arena (bijna van bovenaf), met jouw kant (blauw) onderaan.
-- Zoomt automatisch zo ver in dat de arena het speelvlak tussen scorebord en kaarten vult:
-- op een telefoon zo breed als het scherm, op pc zo hoog als het scherm.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)

local CameraController = {}

local PITCH = math.rad(72) -- hoe steil de camera naar beneden kijkt (90 = recht van boven)
local FOV = 30 -- smalle lens: minder vertekening, de achterkant wordt niet veel kleiner dan de voorkant

local currentCFrame: CFrame? = nil
local shakeStrength = 0
local shakeTime = 0
local random = Random.new()
local viewportConnection: RBXScriptConnection? = nil
local layoutConnection: RBXScriptConnection? = nil
local renderConnection: RBXScriptConnection? = nil

export type Layout = {
	TopFraction: number,
	BottomFraction: number,
	ColumnRatio: number,
}

-- layout: welk deel van het scherm vrij moet blijven voor de UI (boven/onder) en hoe breed het
-- 9:16-speelvlak is. De waarden worden bij elke herberekening opnieuw gelezen, zie BattleUI.
-- layoutChanged: optioneel signaal waarop de camera opnieuw past (bijv. telefoon <-> pc-layout).
function CameraController.focus(origin: Vector3, layout: Layout, layoutChanged: RBXScriptSignal?)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV

	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local margin = 0.15
	local near = {
		ArenaLayout.toWorld(origin, -margin, -margin),
		ArenaLayout.toWorld(origin, w + margin, -margin),
	}
	local far = {
		ArenaLayout.toWorld(origin, -margin, l + margin),
		ArenaLayout.toWorld(origin, w + margin, l + margin),
	}
	-- Richting van de camera vanaf het midden: omhoog en een beetje naar de blauwe kant (+Z).
	local direction = Vector3.new(0, math.sin(PITCH), math.cos(PITCH))

	local function fits(): boolean
		local size = camera.ViewportSize
		local topFraction, bottomFraction = layout.TopFraction, layout.BottomFraction
		local columnWidth = math.min(size.X, size.Y * layout.ColumnRatio)
		local left = (size.X - columnWidth) / 2 + 2
		local right = left + columnWidth - 4
		for _, corner in near do
			local p = camera:WorldToViewportPoint(corner)
			if p.Z <= 0 or p.X < left or p.X > right or p.Y > size.Y * (1 - bottomFraction) then
				return false
			end
		end
		for _, corner in far do
			local p = camera:WorldToViewportPoint(corner)
			-- De achterrand blijft helemaal onder de UI bovenin: niets bedekt het speelveld.
			if p.Z <= 0 or p.X < left or p.X > right or p.Y < size.Y * topFraction then
				return false
			end
		end
		return true
	end

	-- Zoek de kleinste afstand (= grootste arena) waarbij alles past.
	local function fit()
		for distance = 40, 800, 1.5 do
			for shift = -30, 30 do
				local target = ArenaLayout.toWorld(origin, w / 2, l / 2 + shift * 0.15)
				camera.CFrame = CFrame.lookAt(target + direction * distance, target)
				if fits() then
					currentCFrame = camera.CFrame
					return
				end
			end
		end
		local target = ArenaLayout.toWorld(origin, w / 2, l / 2)
		currentCFrame = CFrame.lookAt(target + direction * 200, target)
	end

	fit()

	if viewportConnection then
		viewportConnection:Disconnect()
	end
	viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	if layoutConnection then
		layoutConnection:Disconnect()
		layoutConnection = nil
	end
	if layoutChanged then
		layoutConnection = layoutChanged:Connect(fit)
	end

	if not renderConnection then
		-- Houd de camera vast, ook als een standaard-script hem probeert te verplaatsen.
		renderConnection = RunService.RenderStepped:Connect(function(dt)
			local cf = currentCFrame
			local cam = Workspace.CurrentCamera
			if cf and cam then
				cam.CameraType = Enum.CameraType.Scriptable
				-- Schudden bij explosies: kleine willekeurige verschuiving die snel uitdooft.
				if shakeTime > 0 then
					shakeTime = math.max(0, shakeTime - dt)
					local amount = shakeStrength * shakeTime
					cf = cf
						* CFrame.new(random:NextNumber(-1, 1) * amount, random:NextNumber(-1, 1) * amount, 0)
						* CFrame.Angles(0, 0, random:NextNumber(-1, 1) * amount * 0.01)
				end
				cam.CFrame = cf
			end
		end)
	end
end

-- Laat de camera los (bijv. terug naar de lobby, die zijn eigen camera heeft).
function CameraController.release()
	for _, connection in { viewportConnection, layoutConnection, renderConnection } do
		if connection then
			connection:Disconnect()
		end
	end
	viewportConnection = nil
	layoutConnection = nil
	renderConnection = nil
	currentCFrame = nil
	shakeTime = 0
end

-- Laat de camera even schudden. `strength` in studs (1 = licht, 4 = flinke knal).
function CameraController.shake(strength: number, duration: number?)
	local time = duration or 0.35
	shakeStrength = math.max(shakeStrength * shakeTime, strength) / time
	shakeTime = time
end

return CameraController
