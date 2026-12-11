--!strict
-- Vaste camera schuin boven de arena, met jouw kant (blauw) onderaan.
-- Zoomt automatisch zo dat de hele arena past, ook op een staand telefoonscherm.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)

local CameraController = {}

local PITCH = math.rad(60) -- hoe schuin de camera naar beneden kijkt
local FOV = 45

local currentCFrame: CFrame? = nil
local shakeStrength = 0
local shakeTime = 0
local random = Random.new()
local viewportConnection: RBXScriptConnection? = nil
local renderConnection: RBXScriptConnection? = nil

-- topFraction/bottomFraction: welk deel van het scherm vrij moet blijven voor de UI.
function CameraController.focus(origin: Vector3, topFraction: number, bottomFraction: number)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV

	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local corners = {
		ArenaLayout.toWorld(origin, -0.5, -0.5),
		ArenaLayout.toWorld(origin, w + 0.5, -0.5),
		ArenaLayout.toWorld(origin, -0.5, l + 0.5),
		ArenaLayout.toWorld(origin, w + 0.5, l + 0.5),
		ArenaLayout.toWorld(origin, w / 2, l - 3, 16), -- bovenkant van de vijandelijke koningstoren
	}
	-- Richting van de camera vanaf het midden: omhoog en naar de blauwe kant (+Z).
	local direction = Vector3.new(0, math.sin(PITCH), math.cos(PITCH))

	local function fits(): boolean
		local size = camera.ViewportSize
		for _, corner in corners do
			local p = camera:WorldToViewportPoint(corner)
			if p.Z <= 0 then
				return false
			end
			if p.X < size.X * 0.02 or p.X > size.X * 0.98 then
				return false
			end
			if p.Y < size.Y * topFraction or p.Y > size.Y * (1 - bottomFraction) then
				return false
			end
		end
		return true
	end

	local function fit()
		for distance = 30, 600, 3 do
			for shift = -14, 14 do
				local target = ArenaLayout.toWorld(origin, w / 2, l / 2 + shift * 0.5)
				camera.CFrame = CFrame.lookAt(target + direction * distance, target)
				if fits() then
					currentCFrame = camera.CFrame
					return
				end
			end
		end
		local target = ArenaLayout.toWorld(origin, w / 2, l / 2)
		currentCFrame = CFrame.lookAt(target + direction * 150, target)
	end

	fit()

	if viewportConnection then
		viewportConnection:Disconnect()
	end
	viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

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

-- Laat de camera even schudden. `strength` in studs (1 = licht, 4 = flinke knal).
function CameraController.shake(strength: number, duration: number?)
	local time = duration or 0.35
	shakeStrength = math.max(shakeStrength * shakeTime, strength) / time
	shakeTime = time
end

return CameraController
