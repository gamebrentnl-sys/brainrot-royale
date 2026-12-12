--!strict
-- Vaste camera steil boven de arena (bijna van bovenaf), met jouw kant (blauw) onderaan.
-- Zoomt automatisch zo ver in dat de arena het speelvlak tussen scorebord en kaarten vult:
-- op een telefoon zo breed als het scherm, op pc zo hoog als het scherm.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)

local CameraController = {}

local DEFAULT_PITCH = 72 -- hoe steil de camera naar beneden kijkt in graden (90 = recht van boven)
local DEFAULT_FOV = 30 -- smalle lens: minder vertekening, de achterkant wordt niet veel kleiner dan de voorkant
local PITCH = math.rad(DEFAULT_PITCH)
local FOV = DEFAULT_FOV

local currentCFrame: CFrame? = nil
-- Schudden volgens Squirrel Eiserloh (GDC 2016): grote momenten tellen "trauma" op (0 tot 1),
-- de camera schudt met trauma² en vloeiende ruis, en het trauma zakt vanzelf weer.
local trauma = 0
local shakeClock = 0
local TRAUMA_DECAY = 1.5 -- per seconde
local MAX_OFFSET = 3 -- studs bij trauma 1 (de camera hangt ver weg, dus dit is op je scherm klein)
local MAX_ROLL = math.rad(1.5)
local NOISE_SPEED = 16
local viewportConnection: RBXScriptConnection? = nil
local layoutConnection: RBXScriptConnection? = nil
local renderConnection: RBXScriptConnection? = nil

export type Layout = {
	TopFraction: number,
	BottomFraction: number,
	ColumnRatio: number,
}

-- Kies de lens voor de volgende focus(): hoek in graden en kijkhoek (FieldOfView). nil = de standaard.
-- De gebakken arena (BakedArena) gebruikt ~55 graden en een heel smalle lens, zoals in het genre.
function CameraController.setLens(pitchDegrees: number?, fov: number?)
	PITCH = math.rad(pitchDegrees or DEFAULT_PITCH)
	FOV = fov or DEFAULT_FOV
end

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

	-- Zoek de kleinste afstand (= grootste arena) waarbij alles past. Per verschuiving zoeken we die afstand
	-- door steeds te halveren (verder weg past altijd), dat is snel, ook met een smalle lens ver weg.
	local function fit()
		local farthest = 800 * 30 / FOV
		local bestDistance, bestTarget = math.huge, ArenaLayout.toWorld(origin, w / 2, l / 2)
		for shift = -30, 30 do
			local target = ArenaLayout.toWorld(origin, w / 2, l / 2 + shift * 0.15)
			local function fitsAt(distance: number): boolean
				camera.CFrame = CFrame.lookAt(target + direction * distance, target)
				return fits()
			end
			if fitsAt(farthest) then
				local lo, hi = 20, farthest
				while hi - lo > 0.5 do
					local mid = (lo + hi) / 2
					if fitsAt(mid) then
						hi = mid
					else
						lo = mid
					end
				end
				if hi < bestDistance then
					bestDistance, bestTarget = hi, target
				end
			end
		end
		local distance = if bestDistance < math.huge then bestDistance else 200 * 30 / FOV
		currentCFrame = CFrame.lookAt(bestTarget + direction * distance, bestTarget)
		camera.CFrame = currentCFrame :: CFrame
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
		renderConnection = RunService.RenderStepped:Connect(function(dt: number)
			local cf = currentCFrame
			local cam = Workspace.CurrentCamera
			if cf and cam then
				cam.CameraType = Enum.CameraType.Scriptable
				-- Schudden bij grote knallen: vloeiende ruis, sterkte = trauma².
				if trauma > 0 then
					shakeClock += dt * NOISE_SPEED
					local amount = trauma * trauma
					local x = math.noise(shakeClock, 1.7) * 2
					local y = math.noise(shakeClock, 9.3) * 2
					local roll = math.noise(shakeClock, 23.1) * 2
					cf = cf
						* CFrame.new(x * amount * MAX_OFFSET, y * amount * MAX_OFFSET, 0)
						* CFrame.Angles(0, 0, roll * amount * MAX_ROLL)
					trauma = math.max(0, trauma - TRAUMA_DECAY * dt)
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
	trauma = 0
end

-- Telt trauma op (0 tot 1). Richtwaarden: ontploffende troep 0,2, spreuk 0,45, toren 0,7, koning 1.
-- Uit te zetten in de instellingen ("Scherm schudden").
CameraController.shakeEnabled = true

function CameraController.addTrauma(amount: number)
	if not CameraController.shakeEnabled then
		return
	end
	trauma = math.clamp(trauma + amount, 0, 1)
end

-- Oude manier (sterkte in studs, 1 = licht, 3,5 = koningstoren); rekent om naar trauma.
function CameraController.shake(strength: number, _duration: number?)
	CameraController.addTrauma(strength / 3.5)
end

return CameraController
