--!strict
-- "Juice": hulpjes die het gevecht lekker laten voelen (zie het game feel-document).
--  * Rig: een heel poppetje platdrukken of uitrekken (squash en stretch), ook ongelijk per as.
--  * Spring: een veer die na een duw vanzelf terugveert met een klein beetje doorschieten.
-- Alles is alleen voor de ogen.

local Workspace = game:GetService("Workspace")

local Juice = {}

export type Rig = {
	Parts: { BasePart },
	Local: { CFrame },
	Sizes: { Vector3 },
	-- Stond het model de vorige keer vervormd? Dan zetten we de maten één keer terug.
	Deformed: boolean,
	-- Laatst gebruikte schaal: maten aanpassen kost wat, dus kleine verschillen slaan we over.
	Last: Vector3,
	-- Bewegende delen van echte 3D-modellen (zie ImportedModels): per onderdeel-index.
	Limbs: { [number]: Limb },
	HasLimbs: boolean,
}

export type Limb = { Role: string, Hinge: Vector3, Axis: Vector3, Phase: number }

-- Hoeken voor de bewegende delen, per frame door de renderer berekend.
--  Throw: hoek (radialen) van een gooi-arm, positief = naar voren.
--  Walk: fase van de loopcyclus; WalkAmp: hoe ver tentakels/benen meezwaaien (radialen).
export type LimbPose = { Throw: number, Walk: number, WalkAmp: number }

-- Onthoudt waar elk onderdeel zit ten opzichte van het draaipunt (de voeten) van het model.
function Juice.rig(model: Model): Rig
	local pivot = model:GetPivot()
	local parts: { BasePart } = {}
	local locals: { CFrame } = {}
	local sizes: { Vector3 } = {}
	local limbs: { [number]: Limb } = {}
	local hasLimbs = false
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
			table.insert(locals, pivot:ToObjectSpace(descendant.CFrame))
			table.insert(sizes, descendant.Size)
			local role = descendant:GetAttribute("Role")
			local hinge = descendant:GetAttribute("Hinge")
			local axis = descendant:GetAttribute("Axis")
			if typeof(role) == "string" and typeof(hinge) == "Vector3" and typeof(axis) == "Vector3" then
				local phase = descendant:GetAttribute("Phase")
				limbs[#parts] = {
					Role = role,
					Hinge = hinge,
					Axis = if axis.Magnitude > 0 then axis.Unit else Vector3.xAxis,
					Phase = if typeof(phase) == "number" then phase else 0,
				}
				hasLimbs = true
			end
		end
	end
	return {
		Parts = parts,
		Local = locals,
		Sizes = sizes,
		Deformed = false,
		Last = Vector3.one,
		Limbs = limbs,
		HasLimbs = hasLimbs,
	}
end

-- Zet het model op `pivot` met schaal `scale` (X = breedte, Y = hoogte, Z = diepte, 1 = normaal).
-- Schaalt vanaf de voeten, dus platdrukken blijft op de grond staan.
-- Hoek van een bewegend deel voor deze frame.
local function limbAngle(limb: Limb, pose: LimbPose): number
	if limb.Role == "Throw" then
		return pose.Throw
	elseif limb.Role == "Walk" then
		return math.sin(pose.Walk + limb.Phase * 2.1) * pose.WalkAmp
	end
	return 0
end

function Juice.pose(rig: Rig, pivot: CFrame, scale: Vector3, limbPose: LimbPose?)
	local parts = rig.Parts
	local count = #parts
	if count == 0 then
		return
	end
	local deformed = math.abs(scale.X - 1) > 0.002 or math.abs(scale.Y - 1) > 0.002 or math.abs(scale.Z - 1) > 0.002
	local resize = true
	if deformed and rig.Deformed and (scale - rig.Last).Magnitude < 0.008 then
		-- Bijna dezelfde vorm als vorige frame (bijvoorbeeld ademen): alleen verplaatsen.
		scale = rig.Last
		resize = false
	end
	local cframes = table.create(count) :: { CFrame }
	local limbs = if rig.HasLimbs and limbPose then rig.Limbs else nil
	for i = 1, count do
		local offset = rig.Local[i]
		local limb = limbs and limbs[i]
		if limb and limbPose then
			-- Draai het deel om zijn eigen scharnier (schouder, aanzet van een tentakel).
			local angle = limbAngle(limb, limbPose)
			if angle ~= 0 then
				offset = CFrame.new(limb.Hinge)
					* CFrame.fromAxisAngle(limb.Axis, angle)
					* CFrame.new(-limb.Hinge)
					* offset
			end
		end
		if deformed then
			cframes[i] = pivot * CFrame.new(offset.Position * scale) * offset.Rotation
			if resize then
				-- Hoeveel elke eigen as van het onderdeel meerekt: mengsel van de modelassen
				-- (kwadraten tellen op tot 1, dus een schuin onderdeel krijgt een gemiddelde).
				local x, y, z = offset.XVector, offset.YVector, offset.ZVector
				local sx = x.X * x.X * scale.X + x.Y * x.Y * scale.Y + x.Z * x.Z * scale.Z
				local sy = y.X * y.X * scale.X + y.Y * y.Y * scale.Y + y.Z * y.Z * scale.Z
				local sz = z.X * z.X * scale.X + z.Y * z.Y * scale.Y + z.Z * z.Z * scale.Z
				parts[i].Size = rig.Sizes[i] * Vector3.new(sx, sy, sz)
			end
		else
			cframes[i] = pivot * offset
			if rig.Deformed then
				parts[i].Size = rig.Sizes[i]
			end
		end
	end
	rig.Deformed = deformed
	rig.Last = if deformed then scale else Vector3.one
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Schaal met (ongeveer) gelijk volume: hoogte `h`, breedte en diepte schalen mee de andere kant op.
-- `forward` rekt alleen de diepte (voor een uithaal naar voren).
function Juice.volume(h: number, forward: number?): Vector3
	local f = forward or 1
	local w = 1 / math.sqrt(math.max(0.2, h * f))
	return Vector3.new(w, h, w * f)
end

export type Spring = {
	X: number,
	V: number,
	K: number, -- stijfheid: hoger = sneller terug
	D: number, -- demping: lager = meer naveren
}

-- Een veer rond 0. Standaard veert hij in ~0,3 s terug met ~25% doorschieten (landen op 0,7 veert door tot ~1,08).
function Juice.spring(stiffness: number?, damping: number?): Spring
	return { X = 0, V = 0, K = stiffness or 320, D = damping or 14 }
end

function Juice.step(s: Spring, dt: number): number
	-- Kleine stapjes, zodat de veer ook bij een haperend beeld niet ontspoort.
	local remaining = math.min(dt, 0.1)
	while remaining > 0 do
		local h = math.min(remaining, 1 / 120)
		local acceleration = -s.K * s.X - s.D * s.V
		s.V += acceleration * h
		s.X += s.V * h
		remaining -= h
	end
	return s.X
end

return Juice
