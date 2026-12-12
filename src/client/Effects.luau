--!strict
-- Losse visuele effecten: wolkjes, vonken, schokgolven, explosies, projectielen en zwevende tekst.
-- Alles is alleen voor de ogen en ruimt zichzelf op.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Effects = {}

local folder: Instance? = nil
local groundY = 0
local random = Random.new()

-- Lopende animaties: elke functie krijgt dt en geeft true terug als hij klaar is.
local running: { (number) -> boolean } = {}

function Effects.animate(step: (number) -> boolean)
	table.insert(running, step)
end

RunService.RenderStepped:Connect(function(dt)
	for i = #running, 1, -1 do
		local ok, done = pcall(running[i], dt)
		if not ok or done then
			table.remove(running, i)
		end
	end
end)

function Effects.setParent(parent: Instance?, ground: number)
	folder = parent
	groundY = ground
end

local function newPart(
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	material: Enum.Material?
): Part?
	local parent = folder
	if not parent then
		return nil
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = shape or Enum.PartType.Block
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = parent
	return part
end
Effects.newPart = newPart

-- Zachte ronde schaduw op de grond: drie platte schijven over elkaar, naar buiten steeds doorzichtiger.
-- Geen echte schaduw van Roblox, dus hij ziet er op elke grafische kwaliteit hetzelfde uit.
function Effects.blobShadow(parent: Instance, position: Vector3, diameter: number): Model
	local model = Instance.new("Model")
	model.Name = "BlobShadow"
	for i, layer in { { 1.25, 0.86 }, { 1.0, 0.78 }, { 0.72, 0.7 } } do
		local part = Instance.new("Part")
		part.Name = `Layer{i}`
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Shape = Enum.PartType.Cylinder
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(20, 30, 20)
		part.Transparency = layer[2]
		part.Size = Vector3.new(0.05, diameter * layer[1], diameter * layer[1])
		part.CFrame = CFrame.new(position + Vector3.new(0, 0.01 * i, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		part.Parent = model
	end
	model.PrimaryPart = model:FindFirstChild("Layer1") :: BasePart
	model.Parent = parent
	return model
end

local function fadeOut(part: Instance, time: number, goal: { [string]: any })
	local tween = TweenService:Create(part, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween.Completed:Once(function()
		part:Destroy()
	end)
	tween:Play()
end

-- Bol die snel groter wordt en vervaagt.
function Effects.poof(position: Vector3, color: Color3, size: number, time: number?, neon: boolean?)
	local part = newPart(
		Vector3.one * size * 0.35,
		CFrame.new(position),
		color,
		Enum.PartType.Ball,
		if neon == false then Enum.Material.SmoothPlastic else Enum.Material.Neon
	)
	if not part then
		return
	end
	part.Transparency = 0.15
	fadeOut(part, time or 0.35, { Size = Vector3.one * size, Transparency = 1 })
end

-- Platte ring op de grond die uitdijt (schokgolf).
function Effects.ring(position: Vector3, color: Color3, radius: number, time: number?)
	local base = CFrame.new(Vector3.new(position.X, groundY + 0.35, position.Z)) * CFrame.Angles(0, 0, math.pi / 2)
	local part =
		newPart(Vector3.new(0.15, radius * 0.4, radius * 0.4), base, color, Enum.PartType.Cylinder, Enum.Material.Neon)
	if not part then
		return
	end
	part.Transparency = 0.2
	fadeOut(part, time or 0.4, { Size = Vector3.new(0.15, radius * 2, radius * 2), Transparency = 1 })
end

-- Stukjes die alle kanten op vliegen en met zwaartekracht neervallen.
function Effects.burst(position: Vector3, colors: { Color3 }, count: number, speed: number, size: number?)
	local s = size or 0.6
	for _ = 1, count do
		local color = colors[random:NextInteger(1, #colors)]
		local part = newPart(
			Vector3.one * s * random:NextNumber(0.6, 1.2),
			CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0),
			color
		)
		if not part then
			return
		end
		local p: Part = part
		local direction = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.6, 1.6), random:NextNumber(-1, 1))
		local velocity = direction.Unit * speed * random:NextNumber(0.6, 1.2)
		local spin = CFrame.Angles(random:NextNumber(-8, 8), random:NextNumber(-8, 8), 0)
		local life = random:NextNumber(0.45, 0.8)
		local age = 0
		local startSize = p.Size
		Effects.animate(function(dt)
			age += dt
			velocity += Vector3.new(0, -60 * dt, 0)
			local nextPos = p.Position + velocity * dt
			if nextPos.Y < groundY + 0.2 then
				nextPos = Vector3.new(nextPos.X, groundY + 0.2, nextPos.Z)
				velocity = Vector3.new(velocity.X * 0.6, -velocity.Y * 0.35, velocity.Z * 0.6)
			end
			local rotation = p.CFrame.Rotation:Lerp(p.CFrame.Rotation * spin, math.min(1, dt))
			p.CFrame = CFrame.new(nextPos) * rotation
			local t = age / life
			p.Size = startSize * math.max(0.05, 1 - t * t)
			if t >= 1 then
				p:Destroy()
				return true
			end
			return false
		end)
	end
end

-- Stofwolkjes op de grond (landen, neerzetten).
function Effects.dust(position: Vector3, radius: number)
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2 + random:NextNumber(0, 0.5)
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local start = Vector3.new(position.X, groundY + 0.6, position.Z) + offset * 0.5
		local part = newPart(Vector3.one * 1.2, CFrame.new(start), Color3.fromRGB(235, 225, 205), Enum.PartType.Ball)
		if part then
			part.Transparency = 0.25
			fadeOut(part, 0.45, {
				Size = Vector3.one * 2.4,
				Transparency = 1,
				CFrame = CFrame.new(start + offset * 0.9 + Vector3.new(0, 0.8, 0)),
			})
		end
	end
end

-- Grote knal: vuurbal, rook, rondvliegende brokken en een schokgolf.
function Effects.explosion(position: Vector3, radius: number, debrisColors: { Color3 }?)
	Effects.poof(position, Color3.fromRGB(255, 240, 150), radius * 1.2, 0.25)
	Effects.poof(position, Color3.fromRGB(255, 140, 40), radius * 2, 0.5)
	Effects.ring(position, Color3.fromRGB(255, 200, 120), radius * 1.4, 0.5)
	Effects.burst(position + Vector3.new(0, 1, 0), debrisColors or {
		Color3.fromRGB(255, 170, 60),
		Color3.fromRGB(255, 230, 120),
		Color3.fromRGB(120, 80, 60),
	}, 14, radius * 4, 0.9)
	for i = 1, 5 do
		local angle = i / 5 * math.pi * 2
		local start = position + Vector3.new(math.cos(angle), 0.5, math.sin(angle)) * radius * 0.5
		local smoke =
			newPart(Vector3.one * radius * 0.6, CFrame.new(start), Color3.fromRGB(90, 80, 95), Enum.PartType.Ball)
		if smoke then
			smoke.Transparency = 0.35
			fadeOut(smoke, 0.9, {
				Size = Vector3.one * radius * 1.4,
				Transparency = 1,
				CFrame = CFrame.new(start + Vector3.new(0, radius * 1.2, 0)),
			})
		end
	end
end

-- Zwevende tekst (schade, "Zzz", "!") die omhoog drijft en vervaagt.
function Effects.text(position: Vector3, text: string, color: Color3, size: number?, time: number?)
	local parent = folder
	if not parent then
		return
	end
	local anchor = newPart(Vector3.one * 0.1, CFrame.new(position), color)
	if not anchor then
		return
	end
	anchor.Transparency = 1
	local px = size or 26
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(px * 4, px * 1.4)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(28, 20, 40)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = anchor

	local duration = time or 0.8
	local age = 0
	Effects.animate(function(dt)
		age += dt
		local t = age / duration
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3 * t, 0)
		local pop = if t < 0.15 then 0.6 + t / 0.15 * 0.5 elseif t < 0.3 then 1.1 - (t - 0.15) / 0.15 * 0.1 else 1
		gui.Size = UDim2.fromOffset(px * 4 * pop, px * 1.4 * pop)
		local fade = math.clamp((t - 0.6) / 0.4, 0, 1)
		label.TextTransparency = fade
		stroke.Transparency = fade
		if t >= 1 then
			anchor:Destroy()
			return true
		end
		return false
	end)
end

-- Projectiel in een boogje van `from` naar `to`. `look` bepaalt hoe het eruitziet.
-- `look`: "ball", "cannon", "pizza" of "brain".
function Effects.projectile(look: string, from: Vector3, to: Vector3, time: number, color: Color3, onArrive: () -> ())
	local part: Part?
	local arc = (to - from).Magnitude * 0.18
	if look == "pizza" then
		part =
			newPart(Vector3.new(0.3, 2.2, 2.2), CFrame.new(from), Color3.fromRGB(250, 205, 90), Enum.PartType.Cylinder)
		local p = part
		if p then
			local crust = newPart(
				Vector3.new(0.25, 2.5, 2.5),
				CFrame.new(from),
				Color3.fromRGB(205, 140, 60),
				Enum.PartType.Cylinder
			)
			if crust then
				crust.Parent = p
			end
		end
	elseif look == "cannon" then
		part = newPart(Vector3.one * 1.4, CFrame.new(from), Color3.fromRGB(45, 42, 55), Enum.PartType.Ball)
	elseif look == "brain" then
		part = newPart(
			Vector3.one * 1.8,
			CFrame.new(from),
			Color3.fromRGB(255, 120, 190),
			Enum.PartType.Ball,
			Enum.Material.Neon
		)
		arc = 0
	else
		part = newPart(Vector3.one * 1.2, CFrame.new(from), color, Enum.PartType.Ball, Enum.Material.Neon)
	end
	local p = part
	if not p then
		onArrive()
		return
	end
	local crust = p:FindFirstChildOfClass("Part")
	local age = 0
	local trailTimer = 0
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / time)
		local position = from:Lerp(to, t) + Vector3.new(0, arc * 4 * t * (1 - t), 0)
		local spin = if look == "pizza"
			then CFrame.Angles(0, age * 25, 0) * CFrame.Angles(0, 0, math.pi / 2)
			else CFrame.new()
		p.CFrame = CFrame.new(position) * spin
		if crust then
			crust.CFrame = p.CFrame * CFrame.new(-0.03, 0, 0)
		end
		trailTimer += dt
		if look == "brain" and trailTimer > 0.03 then
			trailTimer = 0
			Effects.poof(position, Color3.fromRGB(255, 160, 210), 1.6, 0.25)
		end
		if t >= 1 then
			p:Destroy()
			onArrive()
			return true
		end
		return false
	end)
end

-- Bliksemflits van `from` naar `to` (voor Lampadina Magica).
function Effects.zap(from: Vector3, to: Vector3, color: Color3)
	local points = { from }
	local segments = 5
	for i = 1, segments - 1 do
		local t = i / segments
		local jitter = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)) * 1.2
		table.insert(points, from:Lerp(to, t) + jitter)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local widths = { 0.5, 0.22 }
		local colors = { color, Color3.new(1, 1, 1) }
		for layer = 1, 2 do
			local width = widths[layer]
			local seg = newPart(
				Vector3.new(width, width, length),
				CFrame.lookAt((a + b) / 2, b),
				colors[layer],
				Enum.PartType.Block,
				Enum.Material.Neon
			)
			if seg then
				fadeOut(seg, 0.2, { Transparency = 1 })
			end
		end
	end
	Effects.poof(to, color, 3, 0.25)
end

return Effects
