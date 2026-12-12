--!strict
-- Sfeerdeeltjes die door de lucht boven de arena zweven: bloesemblaadjes, sneeuw, vonken, neonlichtjes,
-- vuurvliegjes, bamboeblaadjes of goudglitter.
-- Gemaakt van kleine Parts (geen ParticleEmitters): die zien er op elke grafische kwaliteit hetzelfde uit en
-- hebben geen plaatjes nodig. ~60 stukjes die we elke frame in één keer verplaatsen (BulkMoveTo), dus licht.
-- Staat het arena-mapje op Paused (attribuut), dan staat alles stil (bijv. de lobby-arena tijdens een gevecht).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaParts = require(script.Parent.ArenaParts)
local ArenaThemes = require(script.Parent.ArenaThemes)

local ArenaAmbience = {}

type Motion = "fall" | "rise" | "wander"

type Style = {
	Count: number,
	Motion: Motion,
	Size: Vector3,
	Colors: { Color3 },
	Speed: NumberRange, -- studs per seconde (omlaag of omhoog)
	Sway: number, -- hoe ver ze heen en weer waaien
	Spin: number, -- draaisnelheid
	Neon: boolean,
	Ball: boolean,
	Wind: Vector3, -- vaste drift
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local STYLES: { [string]: Style } = {
	petals = {
		Count = 70,
		Motion = "fall",
		Size = Vector3.new(0.7, 0.08, 0.5),
		Colors = { rgb(255, 182, 210), rgb(255, 160, 196), rgb(255, 214, 230) },
		Speed = NumberRange.new(2.2, 3.6),
		Sway = 2.2,
		Spin = 2.5,
		Neon = false,
		Ball = false,
		Wind = Vector3.new(1.4, 0, 0.6),
	},
	leaves = {
		Count = 40,
		Motion = "fall",
		Size = Vector3.new(1.0, 0.08, 0.35),
		Colors = { rgb(120, 176, 70), rgb(150, 190, 90), rgb(200, 190, 100) },
		Speed = NumberRange.new(2, 3.2),
		Sway = 2.6,
		Spin = 2,
		Neon = false,
		Ball = false,
		Wind = Vector3.new(0.8, 0, 0.3),
	},
	snow = {
		Count = 90,
		Motion = "fall",
		Size = Vector3.new(0.35, 0.35, 0.35),
		Colors = { rgb(255, 255, 255), rgb(235, 245, 255) },
		Speed = NumberRange.new(2.5, 4.5),
		Sway = 1.2,
		Spin = 0,
		Neon = false,
		Ball = true,
		Wind = Vector3.new(-0.8, 0, 0.4),
	},
	embers = {
		Count = 60,
		Motion = "rise",
		Size = Vector3.new(0.25, 0.25, 0.25),
		Colors = { rgb(255, 150, 40), rgb(255, 210, 90), rgb(255, 90, 30) },
		Speed = NumberRange.new(2.5, 5),
		Sway = 1.4,
		Spin = 3,
		Neon = true,
		Ball = false,
		Wind = Vector3.new(0.5, 0, -0.3),
	},
	neon = {
		Count = 50,
		Motion = "rise",
		Size = Vector3.new(0.3, 0.3, 0.3),
		Colors = { rgb(0, 230, 255), rgb(255, 60, 210), rgb(160, 120, 255) },
		Speed = NumberRange.new(1, 2.2),
		Sway = 1,
		Spin = 1.5,
		Neon = true,
		Ball = false,
		Wind = Vector3.new(0, 0, 0),
	},
	fireflies = {
		Count = 45,
		Motion = "wander",
		Size = Vector3.new(0.3, 0.3, 0.3),
		Colors = { rgb(255, 220, 120), rgb(255, 190, 90) },
		Speed = NumberRange.new(0.6, 1.4),
		Sway = 2.5,
		Spin = 0,
		Neon = true,
		Ball = true,
		Wind = Vector3.new(0, 0, 0),
	},
	gold = {
		Count = 50,
		Motion = "rise",
		Size = Vector3.new(0.3, 0.3, 0.06),
		Colors = { rgb(255, 210, 80), rgb(255, 236, 150), rgb(230, 170, 50) },
		Speed = NumberRange.new(0.8, 1.8),
		Sway = 1.2,
		Spin = 3,
		Neon = true,
		Ball = false,
		Wind = Vector3.new(0, 0, 0),
	},
}

-- Gebied boven de arena (studs vanaf het midden): breed genoeg voor de camera, niet de hele wereld.
local HALF_X, HALF_Z = 42, 60
local TOP = 34

type Mote = {
	Part: BasePart,
	Pos: Vector3,
	Speed: number,
	Phase: number,
	SpinAxis: Vector3,
	Life: number, -- 0..1, voor in- en uitfaden bij opstijgen
}

-- Start de deeltjes voor dit thema; stopt vanzelf als het arena-mapje verdwijnt.
function ArenaAmbience.start(arena: Instance, origin: Vector3, theme: ArenaThemes.Theme)
	local style = STYLES[theme.Ambience]
	if not style then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Ambience"
	folder.Parent = arena

	local random = Random.new()
	local motes: { Mote } = {}
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}

	local function respawn(mote: Mote, anywhere: boolean)
		local x = random:NextNumber(-HALF_X, HALF_X)
		local z = random:NextNumber(-HALF_Z, HALF_Z)
		local y
		if style.Motion == "fall" then
			y = if anywhere then random:NextNumber(0, TOP) else TOP
		elseif style.Motion == "rise" then
			y = if anywhere then random:NextNumber(0, TOP * 0.7) else random:NextNumber(0, 2)
		else
			y = random:NextNumber(1.5, 10)
		end
		mote.Pos = origin + Vector3.new(x, y, z)
		mote.Speed = random:NextNumber(style.Speed.Min, style.Speed.Max)
		mote.Phase = random:NextNumber(0, math.pi * 2)
		mote.Life = 0
	end

	for i = 1, style.Count do
		local part = ArenaParts.make({
			Name = "Mote",
			Size = style.Size * random:NextNumber(0.8, 1.25),
			CFrame = CFrame.new(origin),
			Color = style.Colors[random:NextInteger(1, #style.Colors)],
			Shape = if style.Ball then Enum.PartType.Ball else Enum.PartType.Block,
			Material = if style.Neon then Enum.Material.Neon else nil,
			Parent = folder,
		})
		local mote: Mote = {
			Part = part,
			Pos = origin,
			Speed = 1,
			Phase = 0,
			SpinAxis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)).Unit,
			Life = 0,
		}
		respawn(mote, true)
		motes[i] = mote
		parts[i] = part
		cframes[i] = CFrame.new(mote.Pos)
	end

	local clock = 0
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function(dt)
		if not arena.Parent then
			if connection then
				connection:Disconnect()
			end
			return
		end
		if arena:GetAttribute("Paused") then
			return
		end
		dt = math.min(dt, 0.1)
		clock += dt
		for i, mote in motes do
			local t = clock + mote.Phase
			local sway = Vector3.new(math.sin(t * 0.9), 0, math.cos(t * 0.7)) * style.Sway
			if style.Motion == "fall" then
				mote.Pos += (Vector3.new(0, -mote.Speed, 0) + style.Wind) * dt
				if mote.Pos.Y < origin.Y + 0.3 then
					respawn(mote, false)
				end
			elseif style.Motion == "rise" then
				mote.Pos += (Vector3.new(0, mote.Speed, 0) + style.Wind) * dt
				mote.Life += dt * mote.Speed / (TOP * 0.6)
				-- Faden: langzaam zichtbaar worden, en hoog in de lucht weer verdwijnen.
				local fade = math.clamp(math.min(mote.Life * 5, (1 - mote.Life) * 3), 0, 1)
				mote.Part.Transparency = 1 - fade
				if mote.Life >= 1 then
					respawn(mote, false)
				end
			else
				-- Vuurvliegjes: zachtjes rondzweven rond hun plekje en knipperen.
				mote.Pos += Vector3.new(math.sin(t * 0.6), math.sin(t * 1.1) * 0.4, math.cos(t * 0.5)) * mote.Speed * dt
				mote.Part.Transparency = 0.2 + 0.8 * math.max(0, math.sin(t * 1.7)) ^ 4
			end
			local spin = if style.Spin > 0 then CFrame.fromAxisAngle(mote.SpinAxis, t * style.Spin) else CFrame.identity
			local offset = if style.Motion == "wander" then Vector3.zero else sway
			cframes[i] = CFrame.new(mote.Pos + offset) * spin
		end
		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return ArenaAmbience
