--!strict
-- Eigen effecten (VFX) voor alle 32 kaarten: aanvallen, projectielen, spreuken, gebouwen, doodgaan en
-- blijvende effecten zoals een aura of stoom. BattleRenderer roept dit aan; alles is alleen voor de ogen.
--
-- Stijlregels (zachte look, zie PR 36):
--  * Alleen gewone Parts in SmoothPlastic (geen ParticleEmitters, geen Neon, geen Highlights-rand),
--    zodat het er op elke grafische kwaliteit hetzelfde uitziet.
--  * Gloed = lichte kleur + doorzichtigheid, nooit bloom.
--  * Elk effect: korte aanloop, duidelijke piek, snelle fade (anticipatie, actie, follow-through).
--  * Teamkleur alleen op de plekken die in het ontwerp staan.
-- Een limiet (BUDGET) houdt het aantal losse effect-onderdelen in de hand; daarboven slaan
-- sierlijke extra's (rookjes, vonkjes) zichzelf over.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local Cards = require(ReplicatedStorage.Shared.Cards)
local Audio = require(script.Parent.Audio)
local CameraController = require(script.Parent.CameraController)
local Effects = require(script.Parent.Effects)

local CardVFX = {}

local FLY_HEIGHT = 5
local BUDGET = 700 -- maximaal aantal effect-onderdelen tegelijk
local random = Random.new()

local WHITE = Color3.new(1, 1, 1)
local SMOKE = Color3.fromRGB(236, 232, 226)
local GOLD = Color3.fromRGB(255, 212, 71)
local FIRE = Color3.fromRGB(255, 140, 40)
local FIRE_LIGHT = Color3.fromRGB(255, 214, 120)
local PURPLE = Color3.fromRGB(150, 100, 230)
local INK = Color3.fromRGB(40, 26, 56)

-- Wat CardVFX van een troep op het veld mag weten (BattleRenderer's UnitView heeft dit allemaal).
export type Unit = {
	CardId: string,
	Side: number,
	Position: Vector3, -- op de grond
	Height: number,
	Facing: Vector3,
	Flying: boolean,
	Hp: number,
	MaxHp: number,
	Moving: number,
	Time: number,
	Charge: boolean,
	Boost: boolean,
	Rage: number,
	Stunned: boolean,
	Fx: { [string]: any },
}

export type HitCtx = {
	card: string,
	side: number,
	team: Color3,
	from: Vector3,
	to: Vector3,
	attacker: Unit?,
	splash: number, -- in studs
	level: number,
	tag: string?,
	ranged: boolean,
	windup: number,
	hold: () -> (), -- het slachtoffer wacht op de inslag
	land: () -> (), -- de klap komt nu aan (flits, hitstop)
}

export type AreaCtx = {
	card: string,
	side: number,
	team: Color3,
	at: Vector3, -- midden, op de grond
	radius: number, -- in studs
	delay: number,
	to: Vector3?, -- (spawn) waar de nieuwe troepen verschijnen
}

export type Target = { Position: Vector3, Height: number, Tower: boolean }

local origin = Vector3.zero
local live = 0
-- Vijanden in een cirkel (voor ijsblokken en vonken); zet BattleRenderer.
local query: (side: number, center: Vector3, radius: number) -> { Target } = function()
	return {}
end
-- Alle blijvende onderdelen per troep, zodat we ze bij het sterven opruimen.
local owned: { [Instance]: boolean } = {}

function CardVFX.start(newOrigin: Vector3)
	origin = newOrigin
end

function CardVFX.setQuery(fn: (side: number, center: Vector3, radius: number) -> { Target })
	query = fn
end

-- ============================================================ bouwstenen

local function part(
	size: Vector3,
	cf: CFrame,
	color: Color3,
	shape: Enum.PartType?,
	transparency: number?,
	material: Enum.Material?
): Part?
	if live >= BUDGET then
		return nil
	end
	local p = Effects.newPart(size, cf, color, shape, material or Enum.Material.SmoothPlastic)
	if not p then
		return nil
	end
	live += 1
	p.Destroying:Once(function()
		live -= 1
	end)
	p.Transparency = transparency or 0
	return p
end

-- Laat `fn(t)` lopen van t = 0 tot 1 in `time` seconden en ruim daarna `parts` op.
local function life(time: number, parts: { any }, fn: (t: number, dt: number) -> ())
	local age = 0
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / time)
		fn(t, dt)
		if t >= 1 then
			for _, p in parts do
				p:Destroy()
			end
			return true
		end
		return false
	end)
end

local function flatCF(position: Vector3): CFrame
	return CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2)
end

local function ground(position: Vector3, lift: number?): Vector3
	return Vector3.new(position.X, origin.Y + ArenaLayout.GroundHeight + (lift or 0.05), position.Z)
end

-- Bol die opzwelt en vervaagt (wolkje, gloed, rook).
local function puff(
	position: Vector3,
	color: Color3,
	from: number,
	to: number,
	time: number,
	rise: number?,
	alpha: number?
)
	local p = part(Vector3.one * from, CFrame.new(position), color, Enum.PartType.Ball, alpha or 0.2)
	if not p then
		return
	end
	local a0 = alpha or 0.2
	local up = rise or 0
	life(time, { p }, function(t)
		local e = 1 - (1 - t) * (1 - t)
		p.Size = Vector3.one * (from + (to - from) * e)
		p.Position = position + Vector3.new(0, up * e, 0)
		p.Transparency = a0 + (1 - a0) * t * t
	end)
end

-- Platte schijf op de grond die groeit en vervaagt (schokgolf, vlek).
local function disc(
	position: Vector3,
	color: Color3,
	r0: number,
	r1: number,
	time: number,
	alpha: number?,
	lift: number?
)
	local cf = flatCF(ground(position, lift or 0.12))
	local p = part(Vector3.new(0.12, r0 * 2, r0 * 2), cf, color, Enum.PartType.Cylinder, alpha or 0.3)
	if not p then
		return
	end
	local a0 = alpha or 0.3
	life(time, { p }, function(t)
		local e = 1 - (1 - t) * (1 - t)
		local r = r0 + (r1 - r0) * e
		p.Size = Vector3.new(0.12, r * 2, r * 2)
		p.Transparency = a0 + (1 - a0) * t
	end)
end

-- Twee loodrechte richtingen bij een normaal (voor ringen in elk vlak).
local function basis(normal: Vector3): (Vector3, Vector3)
	local n = normal.Unit
	local helper = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local u = n:Cross(helper).Unit
	local v = n:Cross(u).Unit
	return u, v
end

-- Holle ring van blokjes die uitdijt (drukgolf, oproep-cirkel, rookring).
local function hoop(
	center: Vector3,
	color: Color3,
	r0: number,
	r1: number,
	time: number,
	normal: Vector3?,
	thickness: number?,
	alpha: number?
)
	local n = normal or Vector3.yAxis
	local u, v = basis(n)
	local count = 16
	local thick = thickness or 0.5
	local parts: { Part } = {}
	for _ = 1, count do
		local p = part(Vector3.new(thick, thick, 1), CFrame.new(center), color, Enum.PartType.Block, alpha or 0.15)
		if p then
			table.insert(parts, p)
		end
	end
	local a0 = alpha or 0.15
	life(time, parts, function(t)
		local e = 1 - (1 - t) * (1 - t)
		local r = r0 + (r1 - r0) * e
		local seg = 2 * math.pi * r / count * 1.08
		local th = thick * (1 - 0.6 * t)
		for i, p in parts do
			local angle = (i - 1) / count * math.pi * 2
			local pos = center + (u * math.cos(angle) + v * math.sin(angle)) * r
			local tangent = -u * math.sin(angle) + v * math.cos(angle)
			p.Size = Vector3.new(th, th, seg)
			p.CFrame = CFrame.lookAt(pos, pos + tangent, n)
			p.Transparency = a0 + (1 - a0) * t
		end
	end)
end

-- Vonkjes: dunne streepjes die vanuit een punt wegschieten en uitdoven.
local function sparks(
	position: Vector3,
	color: Color3,
	count: number,
	speed: number,
	length: number?,
	time: number?,
	upward: number?
)
	local len = length or 0.9
	for _ = 1, count do
		local dir =
			Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.2, 1) + (upward or 0), random:NextNumber(-1, 1))
		if dir.Magnitude < 0.05 then
			dir = Vector3.yAxis
		end
		dir = dir.Unit
		local p =
			part(Vector3.new(0.18, 0.18, len), CFrame.lookAt(position, position + dir), color, Enum.PartType.Block, 0)
		if p then
			local velocity = dir * speed * random:NextNumber(0.6, 1.2)
			local pos = position
			life((time or 0.3) * random:NextNumber(0.7, 1.2), { p }, function(t, dt)
				velocity *= math.max(0, 1 - dt * 5)
				pos += velocity * dt
				p.CFrame = CFrame.lookAt(pos, pos + dir)
				p.Size = Vector3.new(0.18, 0.18, len * (1 - t))
				p.Transparency = t
			end)
		end
	end
end

-- Viertandig sterretje dat even fonkelt.
local function star(position: Vector3, color: Color3, size: number, time: number)
	local a = part(Vector3.new(size * 0.22, size, size * 0.22), CFrame.new(position), color, Enum.PartType.Block, 0)
	local b = part(Vector3.new(size, size * 0.22, size * 0.22), CFrame.new(position), color, Enum.PartType.Block, 0)
	if not (a and b) then
		return
	end
	local spin = random:NextNumber(-3, 3)
	life(time, { a, b }, function(t)
		local s = if t < 0.3 then t / 0.3 else 1 - (t - 0.3) / 0.7
		local cf = CFrame.new(position + Vector3.new(0, t * 1.2, 0))
			* CFrame.Angles(0, 0, t * spin)
			* CFrame.Angles(0, math.pi / 4, 0)
		a.CFrame = cf
		b.CFrame = cf
		a.Size = Vector3.new(size * 0.22, size, size * 0.22) * math.max(0.05, s)
		b.Size = Vector3.new(size, size * 0.22, size * 0.22) * math.max(0.05, s)
	end)
end

-- Rechte straal van `from` naar `to` die dunner wordt en vervaagt.
local function beam(from: Vector3, to: Vector3, width: number, color: Color3, time: number, alpha: number?)
	local length = (to - from).Magnitude
	if length < 0.05 then
		return
	end
	local cf = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	local p = part(Vector3.new(length, width, width), cf, color, Enum.PartType.Cylinder, alpha or 0)
	if not p then
		return
	end
	local a0 = alpha or 0
	life(time, { p }, function(t)
		local w = width * (1 - t * 0.8)
		p.Size = Vector3.new(length, w, w)
		p.Transparency = a0 + (1 - a0) * t * t
	end)
end

-- Zwaai-boog (sikkel) rond `center` in de kijkrichting `dir`. `tilt` kantelt de boog.
local function slash(
	center: Vector3,
	dir: Vector3,
	radius: number,
	color: Color3,
	time: number,
	tilt: number?,
	width: number?
)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local frame = CFrame.lookAt(center, center + flat.Unit) * CFrame.Angles(0, 0, tilt or 0)
	local count = 9
	local w = width or 0.45
	local parts: { Part } = {}
	for i = 1, count do
		local p = part(Vector3.new(w, 0.12, 1), frame, color, Enum.PartType.Block, 1)
		if p then
			p:SetAttribute("I", i)
			table.insert(parts, p)
		end
	end
	life(time, parts, function(t)
		local sweep = math.min(1, t / 0.3)
		for _, p in parts do
			local i = p:GetAttribute("I") :: number
			local k = (i - 1) / (count - 1)
			local angle = math.rad(-75 + 150 * k)
			local visible = k <= sweep
			local a = angle
			local local0 = CFrame.Angles(0, -a, 0) * CFrame.new(0, 0, -radius)
			local thickness = w * math.sin(k * math.pi) * (1 - t * 0.7) + 0.05
			p.Size = Vector3.new(thickness, 0.12, 2 * math.pi * radius / count * 0.95)
			p.CFrame = frame * local0 * CFrame.Angles(0, math.pi / 2, 0)
			p.Transparency = if visible then 0.15 + 0.85 * math.max(0, (t - 0.3) / 0.7) else 1
		end
	end)
end

-- Een groepje onderdelen dat samen beweegt (projectiel, vuist, schip).
type Group = { Parts: { BasePart }, Offsets: { CFrame } }

local function group(): Group
	return { Parts = {}, Offsets = {} }
end

local function add(g: Group, p: BasePart?, offset: CFrame)
	if p then
		table.insert(g.Parts, p)
		table.insert(g.Offsets, offset)
	end
end

local function place(g: Group, cf: CFrame)
	for i, p in g.Parts do
		p.CFrame = cf * g.Offsets[i]
	end
end

local function destroyGroup(g: Group)
	for _, p in g.Parts do
		p:Destroy()
	end
end

-- Laat een groep in een boog van `from` naar `to` vliegen. `spin` draait hem (rad/s, om de as `axis`).
local function fly(
	g: Group,
	from: Vector3,
	to: Vector3,
	time: number,
	arc: number,
	spin: number?,
	trail: ((Vector3, number) -> ())?,
	onArrive: (() -> ())?,
	axis: Vector3?
)
	if #g.Parts == 0 then
		if onArrive then
			onArrive()
		end
		return
	end
	local dir = to - from
	local look = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
	local age = 0
	local turnAxis = axis or Vector3.xAxis
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / time)
		local pos = from:Lerp(to, t) + Vector3.new(0, arc * 4 * t * (1 - t), 0)
		local cf = CFrame.lookAt(pos, pos + look) * CFrame.fromAxisAngle(turnAxis, age * (spin or 0))
		place(g, cf)
		if trail then
			trail(pos, dt)
		end
		if t >= 1 then
			destroyGroup(g)
			if onArrive then
				onArrive()
			end
			return true
		end
		return false
	end)
end

-- Roept `fn` om de `every` seconden aan (ongeveer), bijgehouden in de Fx-tabel van een troep.
local function every(fx: { [string]: any }, key: string, interval: number, dt: number): boolean
	local timer = (fx[key] or random:NextNumber(0, interval)) - dt
	if timer <= 0 then
		fx[key] = timer + interval
		return true
	end
	fx[key] = timer
	return false
end

local function center(u: Unit, k: number?): Vector3
	return u.Position + Vector3.new(0, (if u.Flying then FLY_HEIGHT else 0) + u.Height * (k or 0.5), 0)
end

local function own(u: Unit, p: Instance?)
	if p then
		local list = u.Fx.Owned
		if not list then
			list = {}
			u.Fx.Owned = list
		end
		table.insert(list, p)
		owned[p] = true
	end
end

local function lighter(c: Color3, k: number): Color3
	return c:Lerp(WHITE, k)
end

-- Kleine bouwsels ----------------------------------------------------------

-- Houten blok (vervangingstruc van de ninja's en de oproep-rol).
local function makeLog(g: Group, size: number)
	add(
		g,
		part(
			Vector3.new(size * 1.6, size * 0.7, size * 0.7),
			CFrame.new(),
			Color3.fromRGB(150, 98, 56),
			Enum.PartType.Cylinder
		),
		CFrame.new()
	)
	for s = -1, 1, 2 do
		add(
			g,
			part(
				Vector3.new(0.1, size * 0.62, size * 0.62),
				CFrame.new(),
				Color3.fromRGB(226, 186, 128),
				Enum.PartType.Cylinder
			),
			CFrame.new(s * size * 0.8, 0, 0)
		)
	end
	add(
		g,
		part(Vector3.new(size * 0.5, size * 0.12, size * 0.12), CFrame.new(), Color3.fromRGB(120, 76, 40)),
		CFrame.new(0, size * 0.36, 0)
	)
end

local function spawnLog(position: Vector3, size: number, time: number)
	local g = group()
	makeLog(g, size)
	local spin = random:NextNumber(-6, 6)
	local drift = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * 2
	life(time, g.Parts, function(t)
		local y = math.max(0, 2.5 * t * (1 - t) * 4 - t * 1)
		place(g, CFrame.new(position + drift * t + Vector3.new(0, y, 0)) * CFrame.Angles(0, t * spin, t * spin * 0.5))
		for _, p in g.Parts do
			p.Transparency = math.max(0, (t - 0.6) / 0.4)
		end
	end)
end

-- Krater met barsten (zware stappen, vuist).
local function crater(position: Vector3, radius: number, time: number)
	local base = ground(position, 0.08)
	local parts: { Part } = {}
	local hole = part(
		Vector3.new(0.1, radius * 2, radius * 2),
		flatCF(base),
		Color3.fromRGB(96, 84, 70),
		Enum.PartType.Cylinder,
		0.35
	)
	if hole then
		table.insert(parts, hole)
	end
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2 + random:NextNumber(-0.3, 0.3)
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local len = radius * random:NextNumber(0.8, 1.4)
		local pos = base + dir * (radius * 0.6 + len / 2) + Vector3.new(0, 0.02, 0)
		local crack = part(
			Vector3.new(0.25, 0.08, len),
			CFrame.lookAt(pos, pos + dir),
			Color3.fromRGB(70, 60, 52),
			Enum.PartType.Block,
			0.3
		)
		if crack then
			table.insert(parts, crack)
		end
	end
	life(time, parts, function(t)
		local fade = math.max(0, (t - 0.6) / 0.4)
		for _, p in parts do
			p.Transparency = 0.3 + 0.7 * fade
		end
	end)
end

local function smokeCloud(position: Vector3, radius: number, color: Color3?, count: number?)
	local n = count or 7
	for i = 1, n do
		local angle = i / n * math.pi * 2 + random:NextNumber(0, 0.6)
		local off = Vector3.new(math.cos(angle), random:NextNumber(0, 0.6), math.sin(angle)) * radius * 0.6
		puff(
			position + off,
			color or SMOKE,
			radius * 0.6,
			radius * 1.3,
			random:NextNumber(0.45, 0.7),
			radius * 0.5,
			0.15
		)
	end
end

-- Vuurbloem: korte oranje bol met blaadjes (explosies van klei- en piratenbommen).
local function blossom(position: Vector3, size: number, accent: Color3?)
	puff(position, FIRE_LIGHT, size * 0.3, size * 1.1, 0.22, 0, 0.05)
	puff(position, FIRE, size * 0.5, size * 1.6, 0.4, size * 0.3, 0.2)
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0.35, math.sin(angle))
		puff(
			position + dir * size * 0.4,
			if accent and i % 2 == 0 then accent else FIRE,
			size * 0.3,
			size * 0.7,
			0.35,
			size * 0.2,
			0.1
		)
	end
	sparks(position, FIRE_LIGHT, 6, size * 8, 0.8, 0.3, 0.4)
end

-- ============================================================ aanvallen

local hitHandlers: { [string]: (HitCtx) -> boolean } = {}

-- 1. Aura Brawler: stoten-combo die eindigt in een energie-handpalmstoot; aura groeit per klap.
hitHandlers.Sokkolino = function(c)
	local rage = c.level
	task.delay(c.windup, function()
		local color = if rage >= 3 then GOLD else lighter(c.team, 0.35)
		puff(c.to, color, 0.6, 2.6 + rage * 0.5, 0.25, 0, 0.1)
		if rage >= 2 then
			beam(c.from, c.to, 0.8 + rage * 0.2, lighter(color, 0.3), 0.18, 0.2)
		end
		if rage >= 3 then
			hoop(ground(c.to, 0.3), SMOKE, 0.5, 4, 0.4, nil, 0.45, 0.2)
			sparks(c.to, GOLD, 6, 14, 0.8, 0.3, 0.6)
		end
	end)
	return false
end

-- 3. Rice Ball Chef: draaitrap en draaiende witte borden met stoom; elke 4e worp een enorme bot-met-vlees.
hitHandlers.PolpoPizzaiolo = function(c)
	local attacker = c.attacker
	if attacker then
		attacker.Fx.Spin = math.pi * 2
	end
	c.hold()
	local g = group()
	local big = c.tag == "big"
	if big then
		add(
			g,
			part(Vector3.new(2.4, 1.9, 1.9), CFrame.new(), Color3.fromRGB(176, 84, 48), Enum.PartType.Ball),
			CFrame.new()
		)
		add(
			g,
			part(Vector3.new(3.6, 0.5, 0.5), CFrame.new(), Color3.fromRGB(245, 236, 214), Enum.PartType.Cylinder),
			CFrame.new()
		)
		for s = -1, 1, 2 do
			add(
				g,
				part(Vector3.one * 0.75, CFrame.new(), Color3.fromRGB(245, 236, 214), Enum.PartType.Ball),
				CFrame.new(s * 1.8, 0.2, 0)
			)
			add(
				g,
				part(Vector3.one * 0.75, CFrame.new(), Color3.fromRGB(245, 236, 214), Enum.PartType.Ball),
				CFrame.new(s * 1.8, -0.2, 0)
			)
		end
		Audio.play("WindupBig", { volume = 0.7 })
	else
		add(
			g,
			part(Vector3.new(0.18, 2.1, 2.1), CFrame.new(), Color3.fromRGB(250, 250, 246), Enum.PartType.Cylinder),
			CFrame.Angles(0, 0, math.pi / 2)
		)
		add(
			g,
			part(Vector3.new(0.2, 1.3, 1.3), CFrame.new(), Color3.fromRGB(226, 232, 240), Enum.PartType.Cylinder),
			CFrame.Angles(0, 0, math.pi / 2)
		)
	end
	local steam = 0
	fly(g, c.from, c.to, if big then 0.38 else 0.3, if big then 2.5 else 1, if big then 8 else 22, function(pos, dt)
		steam += dt
		if steam > 0.035 then
			steam = 0
			puff(pos, SMOKE, 0.5, if big then 1.8 else 1.2, 0.35, 0.8, 0.35)
		end
	end, function()
		c.land()
		if big then
			blossom(c.to, 2.2)
			hoop(ground(c.to, 0.3), FIRE_LIGHT, 0.5, 5.5, 0.4, nil, 0.5, 0.15)
			CameraController.addTrauma(0.2)
			Audio.play("HitHeavy", { volume = 0.8 })
		else
			puff(c.to, WHITE, 0.6, 2, 0.18, 0, 0.1)
			sparks(c.to, Color3.fromRGB(240, 244, 250), 5, 12, 0.6, 0.25)
		end
	end, if big then Vector3.xAxis else Vector3.yAxis)
	return true
end

-- 4. School Boss: zware trage stoten; onder de helft levens een regen van paarse geest-vuisten.
hitHandlers.BoxerinoBroccolo = function(c)
	local attacker = c.attacker
	local phase2 = attacker ~= nil and attacker.Hp < attacker.MaxHp / 2
	if phase2 then
		for i = 0, 3 do
			task.delay(i * 0.05, function()
				local jitter =
					Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.6, 0.8), random:NextNumber(-1, 1))
				local g = group()
				add(g, part(Vector3.new(1.3, 1.1, 1.3), CFrame.new(), PURPLE, Enum.PartType.Ball, 0.45), CFrame.new())
				add(
					g,
					part(Vector3.new(0.7, 0.7, 1.4), CFrame.new(), PURPLE, Enum.PartType.Ball, 0.6),
					CFrame.new(0, 0, 0.8)
				)
				fly(g, c.from + jitter, c.to + jitter * 0.4, 0.09, 0, nil, nil, function()
					sparks(c.to, Color3.fromRGB(205, 170, 255), 3, 12, 0.6, 0.2)
					puff(c.to + jitter * 0.4, lighter(PURPLE, 0.4), 0.4, 1.6, 0.15, 0, 0.3)
				end)
			end)
		end
	else
		task.delay(c.windup, function()
			hoop(ground(c.to, 0.3), SMOKE, 0.4, 3.2, 0.35, nil, 0.5, 0.2)
			Effects.dust(c.to, 2)
		end)
	end
	return false
end

-- 5. Star Witch: draaiende staf, sterrenlicht-straal in geel en teamkleur, fonkelsterren bij de inslag.
hitHandlers.LampadinaMagica = function(c)
	local attacker = c.attacker
	if attacker then
		attacker.Fx.Spin = math.pi * 2
	end
	local yellow = Color3.fromRGB(255, 236, 130)
	star(c.from, yellow, 1.4, 0.25)
	beam(c.from, c.to, 1.3, lighter(c.team, 0.25), 0.22, 0.45)
	beam(c.from, c.to, 0.55, yellow, 0.22, 0)
	c.land()
	for _ = 1, 5 do
		local off = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0, 1.2), random:NextNumber(-1, 1))
			* math.max(1.5, c.splash * 0.6)
		star(
			c.to + off,
			if random:NextNumber() < 0.5 then yellow else lighter(c.team, 0.4),
			random:NextNumber(0.7, 1.3),
			0.45
		)
	end
	if c.splash > 0 then
		disc(c.to, yellow, 0.5, c.splash, 0.35, 0.55)
	end
	return true
end

-- 6. Hover Courier: ramt gebouwen met een gouden impact-ring.
hitHandlers.MonopattinoMatto = function(c)
	task.delay(c.windup, function()
		hoop(c.to, GOLD, 0.6, 4.5, 0.35, c.to - c.from, 0.55, 0.1)
		puff(c.to, Color3.fromRGB(255, 240, 190), 0.8, 2.6, 0.25, 0, 0.2)
	end)
	return false
end

-- 7. Baby Kaiju: dreunende klap met stof.
hitHandlers.LavatrinoGigante = function(c)
	task.delay(c.windup, function()
		Effects.dust(c.to, 3)
		hoop(ground(c.to, 0.3), SMOKE, 0.6, 4, 0.4, nil, 0.6, 0.25)
	end)
	return false
end

-- 9. Paper Spirits: snelle bijt-uitval met witte zwaai-bogen.
hitHandlers.Clippini = function(c)
	task.delay(c.windup * 0.6, function()
		slash(
			c.to + Vector3.new(0, 0.5, 0),
			c.to - c.from,
			1.4,
			WHITE,
			0.22,
			math.rad(random:NextNumber(-40, 40)),
			0.35
		)
	end)
	return false
end

-- 10. Crow Tengu: pikken met snelle rode vonken.
hitHandlers.Buzzini = function(c)
	task.delay(c.windup * 0.6, function()
		sparks(c.to, Color3.fromRGB(235, 70, 70), 5, 14, 0.7, 0.2)
		slash(c.to, c.to - c.from, 1, Color3.fromRGB(255, 120, 120), 0.18, math.rad(70), 0.25)
	end)
	return false
end

-- 11. Lantern Ghost: spuugt kleine stuiterende vuurballetjes.
hitHandlers.Pentolino = function(c)
	c.hold()
	local g = group()
	add(g, part(Vector3.one * 1.1, CFrame.new(), FIRE, Enum.PartType.Ball, 0.05), CFrame.new())
	add(g, part(Vector3.one * 0.6, CFrame.new(), FIRE_LIGHT, Enum.PartType.Ball, 0), CFrame.new())
	local mid = c.from:Lerp(c.to, 0.55)
	local midGround = ground(mid, 0.5)
	local emberT = 0
	local trail = function(pos: Vector3, dt: number)
		emberT += dt
		if emberT > 0.05 then
			emberT = 0
			puff(pos, FIRE_LIGHT, 0.4, 0.9, 0.2, 0.4, 0.3)
		end
	end
	fly(g, c.from, midGround, 0.16, 1.2, nil, trail, function()
		puff(midGround, FIRE_LIGHT, 0.3, 1.2, 0.15, 0, 0.3)
		local g2 = group()
		add(g2, part(Vector3.one * 1.1, CFrame.new(), FIRE, Enum.PartType.Ball, 0.05), CFrame.new())
		add(g2, part(Vector3.one * 0.6, CFrame.new(), FIRE_LIGHT, Enum.PartType.Ball, 0), CFrame.new())
		fly(g2, midGround, c.to, 0.14, 1.4, nil, trail, function()
			c.land()
			puff(c.to, FIRE_LIGHT, 0.5, 2.2, 0.2, 0, 0.1)
			sparks(c.to, FIRE, 5, 12, 0.6, 0.25, 0.6)
			if c.splash > 0 then
				disc(c.to, FIRE, 0.5, c.splash, 0.35, 0.5)
			end
		end)
	end)
	return true
end

-- 12. Drum Cannon: terugslag, mondingsvuur met dikke rookringen, ijzeren kogel met witte luchtstreep.
hitHandlers.Cannoncino = function(c)
	c.hold()
	local dir = c.to - c.from
	local muzzle = c.from + (if dir.Magnitude > 0 then dir.Unit else Vector3.zero) * 1.5
	puff(muzzle, FIRE_LIGHT, 0.6, 2.2, 0.12, 0, 0)
	hoop(muzzle, Color3.fromRGB(220, 220, 220), 0.4, 1.8, 0.45, dir, 0.6, 0.25)
	task.delay(0.06, function()
		hoop(
			muzzle + (if dir.Magnitude > 0 then dir.Unit else Vector3.zero) * 0.8,
			Color3.fromRGB(200, 200, 200),
			0.3,
			1.4,
			0.5,
			dir,
			0.5,
			0.35
		)
	end)
	local g = group()
	add(g, part(Vector3.one * 1.3, CFrame.new(), Color3.fromRGB(52, 52, 60), Enum.PartType.Ball), CFrame.new())
	local last = c.from
	fly(g, c.from, c.to, 0.32, 1.2, nil, function(pos)
		beam(last, pos, 0.35, WHITE, 0.25, 0.3)
		last = pos
	end, function()
		c.land()
		puff(c.to, Color3.fromRGB(210, 205, 200), 0.6, 2.4, 0.25, 0.5, 0.2)
		sparks(c.to, FIRE_LIGHT, 4, 12, 0.6, 0.2)
	end)
	return true
end

-- 14. Wind Dancer: wijde waaier-zwaai, sikkelvormige windbladen in groen en wit, blaadjes en windstoot.
hitHandlers.Ventolone = function(c)
	local attacker = c.attacker
	if attacker then
		attacker.Fx.Spin = math.pi
	end
	c.hold()
	local green = Color3.fromRGB(150, 230, 170)
	local dir = c.to - c.from
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	end
	local g = group()
	for i = 1, 7 do
		local k = (i - 1) / 6
		local angle = math.rad(-60 + 120 * k)
		local w = 0.55 * math.sin(k * math.pi) + 0.15
		add(
			g,
			part(
				Vector3.new(w, 0.15, 0.9),
				CFrame.new(),
				if i % 2 == 0 then WHITE else green,
				Enum.PartType.Block,
				0.35
			),
			CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, -1.4) * CFrame.Angles(0, math.pi / 2, 0)
		)
	end
	local leafT = 0
	fly(g, c.from, c.to, 0.28, 0.3, nil, function(pos, dt)
		leafT += dt
		if leafT > 0.05 then
			leafT = 0
			local leaf =
				part(Vector3.new(0.5, 0.08, 0.3), CFrame.new(pos), Color3.fromRGB(110, 190, 90), Enum.PartType.Block)
			if leaf then
				local drift = Vector3.new(random:NextNumber(-2, 2), random:NextNumber(0.5, 2), random:NextNumber(-2, 2))
				life(0.5, { leaf }, function(t)
					leaf.CFrame = CFrame.new(pos + drift * t) * CFrame.Angles(t * 9, t * 6, 0)
					leaf.Transparency = t
				end)
			end
		end
	end, function()
		c.land()
		hoop(ground(c.to, 0.4), lighter(green, 0.4), 0.5, math.max(3, c.splash + 1), 0.35, nil, 0.4, 0.3)
		puff(c.to, lighter(green, 0.6), 0.6, 2.2, 0.25, 0.5, 0.4)
	end)
	return true
end

-- 16. Silent Archer: blauwwitte geest-pijl; eerste schot een dubbel zo grote, doorborende lichtstraal met knal-ring.
hitHandlers.Cucumbo = function(c)
	local blue = Color3.fromRGB(170, 215, 255)
	local dir = c.to - c.from
	local unit = if dir.Magnitude > 0 then dir.Unit else Vector3.new(0, 0, -1)
	if c.tag == "big" then
		local past = c.to + unit * 8
		beam(c.from, past, 1.6, lighter(blue, 0.3), 0.3, 0.35)
		beam(c.from, past, 0.6, WHITE, 0.3, 0)
		hoop(c.from + unit * 1.2, WHITE, 0.5, 3, 0.3, dir, 0.4, 0.1)
		hoop(c.to, blue, 0.5, 2.6, 0.3, dir, 0.35, 0.2)
		c.land()
		sparks(c.to, WHITE, 6, 16, 0.8, 0.25)
		Audio.play("ShotStar", { volume = 0.8 })
		return true
	end
	c.hold()
	local g = group()
	add(g, part(Vector3.new(0.18, 0.18, 2.4), CFrame.new(), lighter(blue, 0.4), Enum.PartType.Block, 0.1), CFrame.new())
	add(
		g,
		part(Vector3.new(0.45, 0.45, 0.6), CFrame.new(), WHITE, Enum.PartType.Block, 0),
		CFrame.new(0, 0, -1.3) * CFrame.Angles(0, 0, math.pi / 4)
	)
	add(g, part(Vector3.new(0.6, 0.6, 2.2), CFrame.new(), blue, Enum.PartType.Ball, 0.6), CFrame.new())
	fly(g, c.from, c.to, 0.2, 0.2, nil, nil, function()
		c.land()
		sparks(c.to, blue, 4, 12, 0.6, 0.2)
	end)
	return true
end

-- 18. Fire Wisp: duikt op het doel en ontploft in oranje en teamkleur, met een gloeiende schroeiplek.
hitHandlers.Fiammo = function(c)
	task.delay(c.windup, function()
		blossom(c.to, 1.8, c.team)
		hoop(ground(c.to, 0.3), lighter(c.team, 0.3), 0.5, math.max(3, c.splash), 0.35, nil, 0.45, 0.2)
	end)
	return false
end

-- 19. Oni Horde: snelle tackle met een plets.
hitHandlers.Ditalini = function(c)
	task.delay(c.windup, function()
		local card = Cards.get(c.card)
		local color = if card then card.Color else c.team
		for _ = 1, 3 do
			puff(
				c.to + Vector3.new(random:NextNumber(-0.6, 0.6), 0, random:NextNumber(-0.6, 0.6)),
				lighter(color, 0.3),
				0.3,
				0.9,
				0.2,
				0.3,
				0.3
			)
		end
	end)
	return false
end

-- 21. Shield Wall: in elkaar grijpende dubbele zwaardbogen (een X).
hitHandlers.Bulloni = function(c)
	task.delay(c.windup * 0.7, function()
		local blade = Color3.fromRGB(225, 235, 245)
		slash(c.to + Vector3.new(0, 0.6, 0), c.to - c.from, 1.6, blade, 0.22, math.rad(40), 0.35)
		slash(c.to + Vector3.new(0, 0.6, 0), c.to - c.from, 1.6, blade, 0.22, math.rad(-40), 0.35)
	end)
	return false
end

-- 22. Dragon Statue: aanhoudende straal uit de bek die dikker en heter wordt zolang hij hetzelfde doel raakt.
hitHandlers.Stirella = function(c)
	local stage = math.clamp(c.level, 1, 3)
	local colors = {
		Color3.fromRGB(255, 200, 120),
		Color3.fromRGB(255, 150, 70),
		Color3.fromRGB(255, 90, 50),
	}
	local width = 0.45 + 0.4 * stage
	beam(c.from, c.to, width * 1.8, lighter(colors[stage], 0.3), 0.45, 0.55)
	beam(c.from, c.to, width, colors[stage], 0.45, 0.05)
	beam(c.from, c.to, width * 0.4, Color3.fromRGB(255, 245, 220), 0.45, 0)
	puff(c.to, colors[stage], 0.6, 1.4 + stage * 0.6, 0.25, 0, 0.2)
	if stage >= 2 then
		sparks(c.to, colors[stage], 2 + stage * 2, 10, 0.6, 0.35, 0.8)
	end
	c.land()
	return true
end

-- 23. Sky Kite: laat witte klei-spinbommetjes vallen die rood knipperen en openbloeien in vuur.
hitHandlers.Donutino = function(c)
	c.hold()
	local g = group()
	local body = part(Vector3.one * 1.1, CFrame.new(), Color3.fromRGB(244, 240, 232), Enum.PartType.Ball)
	add(g, body, CFrame.new())
	for i = 1, 4 do
		local angle = i / 4 * math.pi * 2 + math.pi / 4
		add(
			g,
			part(Vector3.new(0.15, 0.15, 0.9), CFrame.new(), Color3.fromRGB(230, 226, 218)),
			CFrame.Angles(0, angle, 0) * CFrame.new(0, -0.2, -0.6) * CFrame.Angles(math.rad(25), 0, 0)
		)
	end
	local blink = 0
	fly(g, c.from, c.to, 0.32, 0.3, 3, function(_, dt)
		blink += dt
		if body then
			body.Color = if math.floor(blink / 0.06) % 2 == 0
				then Color3.fromRGB(244, 240, 232)
				else Color3.fromRGB(235, 70, 70)
		end
	end, function()
		c.land()
		blossom(c.to, 1.7, WHITE)
		if c.splash > 0 then
			disc(c.to, FIRE, 0.5, c.splash, 0.3, 0.5)
		end
	end, Vector3.yAxis)
	return true
end

-- 24. Masked Exorcist: paars-zwarte vervloekte bollen uit de schaduw.
hitHandlers.StregaPasta = function(c)
	c.hold()
	local g = group()
	add(g, part(Vector3.one * 1.3, CFrame.new(), INK, Enum.PartType.Ball, 0.1), CFrame.new())
	add(g, part(Vector3.one * 2, CFrame.new(), PURPLE, Enum.PartType.Ball, 0.6), CFrame.new())
	local t0 = 0
	fly(g, c.from, c.to, 0.32, 0.8, nil, function(pos, dt)
		t0 += dt
		if t0 > 0.04 then
			t0 = 0
			puff(pos, if random:NextNumber() < 0.5 then INK else PURPLE, 0.6, 1.3, 0.3, 0.3, 0.45)
		end
	end, function()
		c.land()
		puff(c.to, PURPLE, 0.6, 2.4 + c.splash * 0.5, 0.3, 0, 0.3)
		sparks(c.to, Color3.fromRGB(200, 160, 255), 4, 10, 0.6, 0.3)
	end)
	return true
end

-- 25. Mochi Catapult: gloeiende groene zaaddozen in een hoge boog; slingerplanten en sporen bij de inslag.
hitHandlers.Mortadellona = function(c)
	c.hold()
	local green = Color3.fromRGB(140, 220, 110)
	local g = group()
	add(g, part(Vector3.new(1.4, 1.9, 1.4), CFrame.new(), green, Enum.PartType.Ball), CFrame.new())
	add(g, part(Vector3.new(2.2, 2.7, 2.2), CFrame.new(), lighter(green, 0.4), Enum.PartType.Ball, 0.65), CFrame.new())
	add(g, part(Vector3.new(0.3, 0.6, 0.3), CFrame.new(), Color3.fromRGB(90, 140, 60)), CFrame.new(0, 1.1, 0))
	fly(g, c.from, c.to, 0.45, 6, 6, nil, function()
		c.land()
		puff(c.to, lighter(green, 0.4), 0.8, 3, 0.3, 0, 0.3)
		for i = 1, 6 do
			local angle = i / 6 * math.pi * 2 + random:NextNumber(0, 0.4)
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local base = ground(c.to, 0.2) + dir * random:NextNumber(0.5, 2.5)
			local vine = part(
				Vector3.new(0.35, 0.1, 0.35),
				CFrame.new(base),
				Color3.fromRGB(90, 170, 80),
				Enum.PartType.Cylinder
			)
			if vine then
				local h = random:NextNumber(1.2, 2.4)
				life(0.7, { vine }, function(t)
					local grow = math.min(1, t / 0.25)
					vine.Size = Vector3.new(h * grow, 0.35, 0.35)
					vine.CFrame = CFrame.new(base + Vector3.new(0, h * grow / 2, 0))
						* CFrame.Angles(0, angle, math.pi / 2 + 0.4)
					vine.Transparency = math.max(0, (t - 0.6) / 0.4)
				end)
			end
		end
		for _ = 1, 6 do
			puff(
				c.to + Vector3.new(random:NextNumber(-2, 2), random:NextNumber(0, 1), random:NextNumber(-2, 2)),
				Color3.fromRGB(205, 160, 230),
				0.3,
				0.6,
				0.8,
				2,
				0.3
			)
		end
	end)
	return true
end

-- 28. Koi Balloon: ronde zwarte bommen met sissende lont op gebouwen.
hitHandlers.Mozzaloon = function(c)
	c.hold()
	local g = group()
	add(g, part(Vector3.one * 1.5, CFrame.new(), Color3.fromRGB(40, 40, 48), Enum.PartType.Ball), CFrame.new())
	add(g, part(Vector3.new(0.15, 0.5, 0.15), CFrame.new(), Color3.fromRGB(160, 130, 90)), CFrame.new(0, 0.9, 0))
	local fuse = part(Vector3.one * 0.35, CFrame.new(), FIRE_LIGHT, Enum.PartType.Ball)
	add(g, fuse, CFrame.new(0, 1.2, 0))
	local t0 = 0
	fly(g, c.from, c.to, 0.32, 0, nil, function(pos, dt)
		t0 += dt
		if fuse then
			fuse.Size = Vector3.one * (0.3 + 0.15 * math.abs(math.sin(t0 * 40)))
		end
		if t0 > 0.05 then
			t0 = 0
			sparks(pos + Vector3.new(0, 1.2, 0), FIRE_LIGHT, 1, 5, 0.3, 0.15, 0.6)
		end
	end, function()
		c.land()
		blossom(c.to, 2)
		smokeCloud(c.to, 1.6, Color3.fromRGB(120, 116, 120), 4)
	end)
	return true
end

-- 29. Samurai Mech: zware klievende zwaardslagen met paarse energiebogen.
hitHandlers.ArmadioArmato = function(c)
	task.delay(c.windup, function()
		local energy = Color3.fromRGB(185, 140, 255)
		slash(c.to + Vector3.new(0, 1, 0), c.to - c.from, 3, energy, 0.3, math.rad(random:NextNumber(55, 80)), 0.7)
		slash(c.to + Vector3.new(0, 1, 0), c.to - c.from, 2.4, WHITE, 0.25, math.rad(random:NextNumber(55, 80)), 0.3)
		Effects.dust(c.to, 2)
	end)
	return false
end

-- 30. Time Sensei: afstotende rood-en-blauwe energiebollen die om elkaar heen draaien.
hitHandlers.MaestroTempo = function(c)
	c.hold()
	local g = group()
	add(
		g,
		part(Vector3.one * 0.9, CFrame.new(), Color3.fromRGB(255, 110, 110), Enum.PartType.Ball),
		CFrame.new(0.6, 0, 0)
	)
	add(
		g,
		part(Vector3.one * 0.9, CFrame.new(), Color3.fromRGB(110, 170, 255), Enum.PartType.Ball),
		CFrame.new(-0.6, 0, 0)
	)
	add(g, part(Vector3.one * 1.6, CFrame.new(), Color3.fromRGB(200, 180, 255), Enum.PartType.Ball, 0.7), CFrame.new())
	fly(g, c.from, c.to, 0.3, 0.6, 20, nil, function()
		c.land()
		puff(c.to, Color3.fromRGB(180, 160, 255), 0.6, 2.4, 0.25, 0, 0.3)
		hoop(c.to, Color3.fromRGB(160, 230, 255), 0.4, math.max(2, c.splash + 0.5), 0.3, c.to - c.from, 0.35, 0.25)
	end, Vector3.zAxis)
	return true
end

-- 31. Moon Rabbit: laadt een bol geestenergie in teamkleur op en vuurt dan een lange laserstraal.
hitHandlers.Telescopino = function(c)
	c.hold()
	local orb = part(Vector3.one * 0.3, CFrame.new(c.from), lighter(c.team, 0.35), Enum.PartType.Ball, 0.1)
	if orb then
		life(0.16, { orb }, function(t)
			orb.Size = Vector3.one * (0.3 + 1.4 * t)
		end)
	end
	task.delay(0.16, function()
		local dir = c.to - c.from
		local unit = if dir.Magnitude > 0 then dir.Unit else Vector3.new(0, 0, -1)
		beam(c.from, c.to + unit * 1.5, 1.2, lighter(c.team, 0.3), 0.22, 0.4)
		beam(c.from, c.to + unit * 1.5, 0.45, WHITE, 0.22, 0)
		puff(c.from, lighter(c.team, 0.5), 0.8, 1.8, 0.15, 0, 0.2)
		c.land()
		puff(c.to, lighter(c.team, 0.4), 0.6, 2.4, 0.2, 0, 0.15)
		sparks(c.to, WHITE, 5, 14, 0.7, 0.25)
	end)
	return true
end

-- 32. Wandering Ronin: na de stormloop een razendsnelle dash met drie kruisende groene en teamkleurige windsneden.
hitHandlers.SirCarrello = function(c)
	if c.tag == "charge" then
		local green = Color3.fromRGB(70, 220, 140)
		local dir = c.to - c.from
		local unit = if dir.Magnitude > 0 then Vector3.new(dir.X, 0, dir.Z).Unit else Vector3.new(0, 0, -1)
		local side = unit:Cross(Vector3.yAxis)
		local start = c.to - unit * 6
		for i, color in { green, c.team, green } do
			local off = side * (i - 2) * 0.9
			beam(
				start + off + Vector3.new(0, 0.6 * i, 0),
				c.to + unit * 3 - off + Vector3.new(0, 1.8 - 0.6 * i, 0),
				0.5,
				lighter(color, 0.2),
				0.35,
				0.15
			)
		end
		task.delay(c.windup, function()
			slash(c.to + Vector3.new(0, 1, 0), unit, 2.4, green, 0.25, math.rad(30), 0.5)
			slash(c.to + Vector3.new(0, 1, 0), unit, 2.4, lighter(c.team, 0.2), 0.25, math.rad(-30), 0.5)
			slash(c.to + Vector3.new(0, 1, 0), unit, 2.4, WHITE, 0.25, math.rad(90), 0.35)
			puff(c.to, WHITE, 0.6, 3, 0.15, 0, 0.1)
		end)
		Audio.play("WindupWhoosh", { volume = 0.8 })
		Audio.play("HitBlade", { volume = 0.9, delay = c.windup })
	else
		task.delay(c.windup, function()
			slash(
				c.to + Vector3.new(0, 1, 0),
				c.to - c.from,
				1.8,
				Color3.fromRGB(190, 245, 210),
				0.2,
				math.rad(random:NextNumber(-50, 50)),
				0.35
			)
		end)
	end
	return false
end

-- Kleinere melee-kaarten zonder eigen projectiel krijgen alleen een kleine zwaai-boog.
hitHandlers.MiniMuffini = function(c)
	task.delay(c.windup * 0.6, function()
		slash(
			c.to + Vector3.new(0, 0.4, 0),
			c.to - c.from,
			1.1,
			Color3.fromRGB(255, 236, 200),
			0.18,
			math.rad(random:NextNumber(-60, 60)),
			0.25
		)
	end)
	return false
end

-- Geeft true terug als CardVFX het projectiel zelf afhandelt (dan doet BattleRenderer niets meer).
function CardVFX.hit(c: HitCtx): boolean
	local handler = hitHandlers[c.card]
	if not handler then
		return false
	end
	local ok, handled = pcall(handler, c)
	return ok and handled == true
end

-- ============================================================ spreuken

local spellHandlers: { [string]: (AreaCtx) -> boolean } = {}
local boomHandlers: { [string]: (AreaCtx) -> boolean } = {}

local function warning(c: AreaCtx, color: Color3?): Part?
	return part(
		Vector3.new(0.12, c.radius * 2, c.radius * 2),
		flatCF(ground(c.at, 0.15)),
		color or lighter(c.team, 0.3),
		Enum.PartType.Cylinder,
		0.75
	)
end

-- 8. Fox Fire: meteoor met draaiende vuurlinten; ontploft in een brullende vossengeest en een vuurgolf.
spellHandlers.PolpettaCometa = function(c)
	local marker = warning(c, FIRE)
	local g = group()
	add(g, part(Vector3.one * 3.2, CFrame.new(), FIRE, Enum.PartType.Ball), CFrame.new())
	add(g, part(Vector3.one * 2, CFrame.new(), FIRE_LIGHT, Enum.PartType.Ball), CFrame.new())
	add(g, part(Vector3.one * 4.4, CFrame.new(), FIRE, Enum.PartType.Ball, 0.6), CFrame.new())
	local sky = c.at + Vector3.new(0, 55, 25)
	local age = 0
	local trailT = 0
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / c.delay)
		local pos = sky:Lerp(c.at, t * t)
		place(g, CFrame.new(pos))
		trailT += dt
		if trailT > 0.03 then
			trailT = 0
			-- Twee vuurlinten die om de meteoor heen draaien.
			for k = 0, 1 do
				local a = age * 18 + k * math.pi
				local off = Vector3.new(math.cos(a), math.sin(a), 0) * 1.8
				puff(pos + off, if k == 0 then FIRE else FIRE_LIGHT, 1.2, 2.2, 0.3, 0, 0.2)
			end
		end
		if marker then
			marker.Transparency = 0.75 - 0.3 * t
		end
		if t >= 1 then
			destroyGroup(g)
			if marker then
				marker:Destroy()
			end
			return true
		end
		return false
	end)
	return true
end

-- Vossengeest van onderdelen: kop, oren, snuit en negen staarten in een waaier.
local function foxSpirit(at: Vector3, size: number, color: Color3)
	local g = group()
	local alpha = 0.35
	add(
		g,
		part(Vector3.new(1.6, 1.4, 1.4) * size, CFrame.new(), color, Enum.PartType.Ball, alpha),
		CFrame.new(0, 2.2 * size, 0)
	)
	add(
		g,
		part(Vector3.new(0.8, 0.6, 1) * size, CFrame.new(), lighter(color, 0.3), Enum.PartType.Ball, alpha),
		CFrame.new(0, 2.0 * size, -0.8 * size)
	)
	for s = -1, 1, 2 do
		add(
			g,
			part(Vector3.new(0.3, 1.1, 0.7) * size, CFrame.new(), color, Enum.PartType.Wedge, alpha),
			CFrame.new(s * 0.55 * size, 3.1 * size, 0) * CFrame.Angles(0, 0, -s * 0.25)
		)
	end
	add(
		g,
		part(Vector3.new(1.8, 1.6, 2.4) * size, CFrame.new(), color, Enum.PartType.Ball, alpha),
		CFrame.new(0, 0.9 * size, 0.6 * size)
	)
	for i = 1, 9 do
		local k = (i - 1) / 8
		local angle = math.rad(-70 + 140 * k)
		add(
			g,
			part(
				Vector3.new(0.7, 0.7, 2.6) * size,
				CFrame.new(),
				if i % 2 == 0 then lighter(color, 0.35) else color,
				Enum.PartType.Ball,
				alpha
			),
			CFrame.new(0, 1.4 * size, 1.6 * size)
				* CFrame.Angles(0, angle, 0)
				* CFrame.Angles(math.rad(35), 0, 0)
				* CFrame.new(0, 0, 1.4 * size)
		)
	end
	local base = CFrame.lookAt(at, at + Vector3.new(0, 0, 1))
	life(0.9, g.Parts, function(t)
		local grow = if t < 0.2 then 0.4 + 0.6 * (t / 0.2) else 1 + 0.15 * (t - 0.2)
		local cf = base * CFrame.new(0, t * 2.5, 0)
		for i, p in g.Parts do
			local off = g.Offsets[i]
			p.CFrame = cf * CFrame.new(off.Position * grow) * off.Rotation
			p.Transparency = alpha + (1 - alpha) * math.max(0, (t - 0.45) / 0.55)
		end
	end)
end

boomHandlers.PolpettaCometa = function(c)
	foxSpirit(ground(c.at), c.radius / 4, FIRE)
	puff(ground(c.at, 1), FIRE_LIGHT, 1, c.radius * 1.1, 0.3, 0, 0.1)
	hoop(ground(c.at, 0.5), FIRE, 1, c.radius * 1.4, 0.45, nil, 0.9, 0.1)
	hoop(ground(c.at, 0.3), FIRE_LIGHT, 0.6, c.radius * 1.1, 0.4, nil, 0.6, 0.2)
	disc(c.at, Color3.fromRGB(110, 70, 50), c.radius * 0.5, c.radius * 0.8, 1.5, 0.5)
	sparks(ground(c.at, 1), FIRE_LIGHT, 10, 26, 1.2, 0.4, 0.5)
	CameraController.addTrauma(0.45)
	return true
end

-- 13. Shuriken Rain: 40 vallende werpmessen in een grote cirkel, elk met een dun teamkleurig spoor en metalen vonken.
spellHandlers.Forkaroni = function(c)
	local marker = warning(c)
	local count = 40
	local metal = Color3.fromRGB(200, 205, 215)
	for i = 1, count do
		local r = c.radius * math.sqrt(random:NextNumber())
		local a = random:NextNumber(0, math.pi * 2)
		local target = ground(c.at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 0.4)
		local start = target
			+ Vector3.new(-6, 26, 10)
			+ Vector3.new(random:NextNumber(-2, 2), random:NextNumber(-3, 3), 0)
		local landAt = c.delay * random:NextNumber(0.65, 1)
		local flyTime = 0.35
		task.delay(math.max(0, landAt - flyTime), function()
			local g = group()
			add(g, part(Vector3.new(0.25, 0.25, 1.6), CFrame.new(), metal), CFrame.new())
			add(g, part(Vector3.new(0.45, 0.12, 0.45), CFrame.new(), Color3.fromRGB(80, 80, 92)), CFrame.new(0, 0, 0.7))
			add(
				g,
				part(Vector3.new(0.1, 0.1, 3.2), CFrame.new(), lighter(c.team, 0.25), Enum.PartType.Block, 0.35),
				CFrame.new(0, 0, 2.2)
			)
			fly(g, start, target, flyTime, 0, nil, nil, function()
				if i % 2 == 0 then
					sparks(target, Color3.fromRGB(255, 240, 200), 3, 10, 0.5, 0.2, 0.8)
				end
				local stuck =
					part(Vector3.new(0.25, 0.25, 1.2), CFrame.lookAt(target, target + (target - start).Unit), metal)
				if stuck then
					life(0.6, { stuck }, function(t)
						stuck.Transparency = math.max(0, (t - 0.5) / 0.5)
					end)
				end
			end)
		end)
	end
	if marker then
		life(c.delay + 0.2, { marker }, function(t)
			marker.Transparency = 0.75 + 0.25 * t
		end)
	end
	return true
end

boomHandlers.Forkaroni = function(c)
	Effects.dust(c.at, c.radius * 0.6)
	CameraController.addTrauma(0.25)
	return true
end

-- 17. Thunder Clap: donker stormwolkje, verticale bliksem en statische vonkjes op wie verdoofd is.
spellHandlers.ZappaZappa = function(c)
	local top = ground(c.at, 20)
	local g = group()
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		add(
			g,
			part(
				Vector3.one * random:NextNumber(3, 4.5),
				CFrame.new(),
				Color3.fromRGB(70, 72, 90),
				Enum.PartType.Ball,
				0.1
			),
			CFrame.new(math.cos(a) * 2, random:NextNumber(-0.5, 0.5), math.sin(a) * 2)
		)
	end
	add(g, part(Vector3.one * 4.5, CFrame.new(), Color3.fromRGB(56, 58, 74), Enum.PartType.Ball, 0.05), CFrame.new())
	life(c.delay + 0.5, g.Parts, function(t)
		local s = if t < 0.25 then t / 0.25 else 1
		for i, p in g.Parts do
			local off = g.Offsets[i]
			p.CFrame = CFrame.new(top + off.Position * s)
			if t > 0.6 then
				p.Transparency = 0.1 + 0.9 * (t - 0.6) / 0.4
			end
		end
	end)
	return true
end

local function bolt(from: Vector3, to: Vector3, color: Color3, width: number)
	local points = { from }
	local segments = 7
	for i = 1, segments - 1 do
		local t = i / segments
		table.insert(
			points,
			from:Lerp(to, t) + Vector3.new(random:NextNumber(-1.6, 1.6), 0, random:NextNumber(-1.6, 1.6))
		)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		beam(a, b, width * 2.2, color, 0.25, 0.5)
		beam(a, b, width, WHITE, 0.25, 0)
	end
end

boomHandlers.ZappaZappa = function(c)
	local yellow = Color3.fromRGB(255, 244, 150)
	bolt(ground(c.at, 19), ground(c.at, 0.3), yellow, 0.4)
	puff(ground(c.at, 1), WHITE, 1, c.radius * 1.2, 0.18, 0, 0.2)
	disc(c.at, yellow, 0.5, c.radius, 0.3, 0.45)
	for _, target in query(c.side, c.at, c.radius) do
		local p = target.Position + Vector3.new(0, target.Height * 0.6, 0)
		bolt(p + Vector3.new(0, 4, 0), p, yellow, 0.18)
		for k = 0, 2 do
			task.delay(k * 0.15, function()
				sparks(p, yellow, 3, 8, 0.5, 0.15)
			end)
		end
	end
	CameraController.addTrauma(0.25)
	return true
end

-- 20. Summon Scroll: blok valt uit de lucht, witte rookknal, blok tolt weg en drie vechters springen
-- uit met oproep-ringen in teamkleur.
spellHandlers.Valigio = function(c)
	local marker = warning(c)
	local g = group()
	makeLog(g, 2.2)
	local sky = c.at + Vector3.new(0, 40, 6)
	local age = 0
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / c.delay)
		place(g, CFrame.new(sky:Lerp(ground(c.at, 1.2), t * t)) * CFrame.Angles(age * 6, 0, 0))
		if t >= 1 then
			destroyGroup(g)
			if marker then
				marker:Destroy()
			end
			return true
		end
		return false
	end)
	return true
end

boomHandlers.Valigio = function(c)
	smokeCloud(ground(c.at, 1), 3.4, WHITE, 9)
	spawnLog(ground(c.at, 1.2), 2.2, 0.8)
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		local spot = ground(c.at + Vector3.new(math.cos(a), 0, math.sin(a)) * 2.2, 0.2)
		hoop(spot, lighter(c.team, 0.2), 0.4, 2.2, 0.5, nil, 0.35, 0.1)
		disc(spot, lighter(c.team, 0.4), 1.8, 2.2, 0.5, 0.5)
	end
	CameraController.addTrauma(0.2)
	return true
end

-- 26. Mecha Fist: schaduwcirkel die groeit, reuzenvuist slaat recht omlaag uit de wolken,
-- witte drukgolven, barsten en flink schudden.
spellHandlers.Missilasagna = function(c)
	local shadow = part(
		Vector3.new(0.1, 0.4, 0.4),
		flatCF(ground(c.at, 0.15)),
		Color3.fromRGB(20, 20, 30),
		Enum.PartType.Cylinder,
		0.35
	)
	local size = c.radius / 2.2
	local metal = Color3.fromRGB(176, 186, 204)
	local g = group()
	add(g, part(Vector3.new(3.4, 2.6, 3) * size, CFrame.new(), metal, Enum.PartType.Ball), CFrame.new())
	for i = 1, 4 do
		add(
			g,
			part(Vector3.new(0.8, 1, 1) * size, CFrame.new(), lighter(metal, 0.15), Enum.PartType.Ball),
			CFrame.new((i - 2.5) * 0.85 * size, -1.1 * size, -0.9 * size)
		)
	end
	add(
		g,
		part(Vector3.new(1, 1.4, 1) * size, CFrame.new(), lighter(metal, 0.1), Enum.PartType.Ball),
		CFrame.new(1.8 * size, -0.2 * size, -0.4 * size)
	)
	add(
		g,
		part(Vector3.new(2.2, 3.4, 2.2) * size, CFrame.new(), Color3.fromRGB(120, 128, 146), Enum.PartType.Cylinder),
		CFrame.new(0, 2.6 * size, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	add(
		g,
		part(Vector3.new(0.6, 2.5, 2.5) * size, CFrame.new(), c.team, Enum.PartType.Cylinder),
		CFrame.new(0, 1.6 * size, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	local sky = ground(c.at, 60)
	local impact = ground(c.at, 1.5 * size)
	local fallTime = 0.35
	local age = 0
	place(g, CFrame.new(sky))
	Effects.animate(function(dt)
		age += dt
		local t = math.min(1, age / c.delay)
		if shadow then
			local r = c.radius * (0.2 + 0.8 * t)
			shadow.Size = Vector3.new(0.1, r * 2, r * 2)
			shadow.Transparency = 0.7 - 0.35 * t
		end
		local fall = math.clamp((age - (c.delay - fallTime)) / fallTime, 0, 1)
		place(g, CFrame.new(sky:Lerp(impact, fall * fall)))
		if fall > 0 and fall < 1 and random:NextNumber() < 0.6 then
			hoop(sky:Lerp(impact, fall * fall) + Vector3.new(0, 3 * size, 0), WHITE, 1, 2.5 * size, 0.2, nil, 0.3, 0.5)
		end
		if t >= 1 then
			if shadow then
				shadow:Destroy()
			end
			-- De vuist blijft nog heel even liggen en zakt dan weg.
			local parts = g.Parts
			local base = CFrame.new(impact)
			life(0.5, parts, function(k)
				place(g, base * CFrame.new(0, 3 * k * k, 0))
				for _, p in parts do
					p.Transparency = math.max(0, (k - 0.3) / 0.7)
				end
			end)
			return true
		end
		return false
	end)
	return true
end

boomHandlers.Missilasagna = function(c)
	for i = 0, 2 do
		task.delay(i * 0.08, function()
			hoop(ground(c.at, 0.5 + i * 0.6), WHITE, 1, c.radius * (1.4 + i * 0.5), 0.45, nil, 0.8 - i * 0.2, 0.15)
		end)
	end
	crater(c.at, c.radius * 0.6, 2.5)
	smokeCloud(ground(c.at, 0.8), c.radius * 0.8, SMOKE, 8)
	Effects.burst(ground(c.at, 1), { Color3.fromRGB(150, 140, 125), Color3.fromRGB(210, 200, 185) }, 10, 26, 0.8)
	CameraController.addTrauma(0.75)
	return true
end

-- 27. Frost Seal: een golf van vorst over de cirkel; alle vijanden en torens zitten 4 seconden in
-- doorzichtige ijsblokken, met vallende sneeuwvlokjes.
spellHandlers.Granita = function(c)
	local marker = warning(c, Color3.fromRGB(190, 230, 255))
	for _ = 1, 6 do
		puff(
			ground(c.at + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * c.radius, 0.6),
			Color3.fromRGB(220, 240, 255),
			0.5,
			1.6,
			c.delay + 0.1,
			1.5,
			0.4
		)
	end
	if marker then
		life(c.delay, { marker }, function(t)
			marker.Transparency = 0.75 - 0.2 * t
		end)
	end
	return true
end

boomHandlers.Granita = function(c)
	local ice = Color3.fromRGB(196, 232, 255)
	local card = Cards.get(c.card)
	local freeze = card and card.Spell and card.Spell.FreezeTime or 4
	disc(c.at, WHITE, 0.5, c.radius, 0.35, 0.2)
	disc(c.at, ice, c.radius * 0.9, c.radius, freeze, 0.55, 0.1)
	hoop(ground(c.at, 0.4), WHITE, 0.6, c.radius, 0.35, nil, 0.6, 0.1)
	for _, target in query(c.side, c.at, c.radius) do
		local w = if target.Tower then 8 else math.max(2.6, target.Height * 0.9)
		local h = if target.Tower then target.Height + 2 else target.Height + 1
		local base = target.Position
		local block = part(Vector3.new(w, 0.2, w), CFrame.new(base), ice, Enum.PartType.Block, 0.45)
		local shine = part(Vector3.new(w * 0.15, 0.2, w * 1.02), CFrame.new(base), WHITE, Enum.PartType.Block, 0.5)
		if block and shine then
			life(freeze, { block, shine }, function(t)
				local grow = math.min(1, t * freeze / 0.18)
				local hh = h * grow
				block.Size = Vector3.new(w, hh, w)
				block.CFrame = CFrame.new(base + Vector3.new(0, hh / 2, 0))
				shine.Size = Vector3.new(w * 0.15, hh * 0.9, w * 1.02)
				shine.CFrame = CFrame.new(base + Vector3.new(w * 0.25, hh / 2, 0)) * CFrame.Angles(0, math.rad(20), 0)
				local fade = math.max(0, (t - 0.9) / 0.1)
				block.Transparency = 0.45 + 0.55 * fade
				shine.Transparency = 0.5 + 0.5 * fade
			end)
		end
	end
	-- Sneeuwvlokjes zolang de vorst duurt.
	local snow = 0
	local age = 0
	Effects.animate(function(dt)
		age += dt
		snow += dt
		if snow > 0.08 then
			snow = 0
			local r = c.radius * math.sqrt(random:NextNumber())
			local a = random:NextNumber(0, math.pi * 2)
			local start = ground(c.at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 7)
			local flake = part(Vector3.one * 0.35, CFrame.new(start), WHITE, Enum.PartType.Block, 0.1)
			if flake then
				life(1.2, { flake }, function(t)
					flake.CFrame = CFrame.new(start + Vector3.new(math.sin(t * 6) * 0.5, -6.5 * t, 0))
						* CFrame.Angles(t * 4, t * 3, 0)
					flake.Transparency = 0.1 + 0.9 * math.max(0, (t - 0.7) / 0.3)
				end)
			end
		end
		return age >= freeze
	end)
	CameraController.addTrauma(0.2)
	return true
end

-- Sterf-explosies van troepen (DeathDamage) ------------------------------------------

-- 7. Baby Kaiju: enorme uitdijende wit-hete stoomkoepel met zwaar schudden.
boomHandlers.LavatrinoGigante = function(c)
	local at = ground(c.at, 0.5)
	local dome = part(Vector3.one * 2, CFrame.new(at), Color3.fromRGB(255, 250, 240), Enum.PartType.Ball, 0.1)
	if dome then
		life(0.9, { dome }, function(t)
			local e = 1 - (1 - t) ^ 3
			dome.Size = Vector3.one * (2 + c.radius * 2.6 * e)
			dome.Transparency = 0.1 + 0.9 * t
		end)
	end
	puff(at, Color3.fromRGB(255, 220, 170), 1, c.radius * 1.4, 0.3, 0, 0.1)
	smokeCloud(at, c.radius, SMOKE, 10)
	hoop(at, WHITE, 1, c.radius * 2.2, 0.5, nil, 0.9, 0.1)
	Audio.play("SteamHiss", { volume = 0.9 })
	CameraController.addTrauma(0.8)
	return true
end

-- 11. Lantern Ghost: zwelt op en knalt in een vuurwerk in teamkleur.
boomHandlers.Pentolino = function(c)
	local at = ground(c.at, 3)
	puff(at, lighter(c.team, 0.4), 1, c.radius * 1.5, 0.25, 0, 0.1)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		local dir = Vector3.new(math.cos(a), random:NextNumber(0.2, 1), math.sin(a)).Unit
		local s = part(
			Vector3.one * 0.5,
			CFrame.new(at),
			if i % 2 == 0 then lighter(c.team, 0.3) else FIRE_LIGHT,
			Enum.PartType.Ball
		)
		if s then
			life(0.6, { s }, function(t)
				local e = 1 - (1 - t) * (1 - t)
				local pos = at + dir * c.radius * 1.6 * e + Vector3.new(0, -2 * t * t, 0)
				s.Position = pos
				s.Transparency = t * t
				if t > 0.5 and random:NextNumber() < 0.25 then
					star(pos, WHITE, 0.6, 0.25)
				end
			end)
		end
	end
	Audio.play("SpellPop", { volume = 0.7 })
	CameraController.addTrauma(0.2)
	return true
end

-- 23. Sky Kite: stort neer in een enorme wit-en-oranje explosie.
boomHandlers.Donutino = function(c)
	local at = ground(c.at, 1)
	puff(at, WHITE, 1, c.radius * 2.2, 0.3, 0, 0.05)
	blossom(at, c.radius * 1.2, WHITE)
	hoop(at, FIRE_LIGHT, 1, c.radius * 2, 0.45, nil, 0.7, 0.1)
	CameraController.addTrauma(0.35)
	return true
end

-- 28. Koi Balloon: ballon knapt in confetti en rook, het schip ploft op de grond.
boomHandlers.Mozzaloon = function(c)
	local high = ground(c.at, FLY_HEIGHT + 4)
	local confetti = {
		Color3.fromRGB(255, 120, 120),
		Color3.fromRGB(255, 220, 90),
		Color3.fromRGB(120, 210, 255),
		Color3.fromRGB(150, 240, 150),
		Color3.fromRGB(240, 150, 255),
	}
	Effects.burst(high, confetti, 16, 18, 0.45)
	smokeCloud(high, 2, SMOKE, 5)
	local hull = group()
	add(hull, part(Vector3.new(3.4, 1.2, 1.6), CFrame.new(), Color3.fromRGB(150, 98, 56)), CFrame.new())
	add(hull, part(Vector3.new(2.6, 0.4, 1.2), CFrame.new(), Color3.fromRGB(110, 72, 40)), CFrame.new(0, 0.7, 0))
	add(hull, part(Vector3.new(0.2, 2.2, 0.2), CFrame.new(), Color3.fromRGB(120, 80, 44)), CFrame.new(0, 1.6, 0))
	local start = ground(c.at, FLY_HEIGHT)
	local stop = ground(c.at, 0.6)
	life(0.9, hull.Parts, function(t)
		local fall = math.min(1, t / 0.35)
		place(
			hull,
			CFrame.new(start:Lerp(stop, fall * fall)) * CFrame.Angles(0, 0, if fall >= 1 then math.rad(14) else 0)
		)
		if t > 0.6 then
			for _, p in hull.Parts do
				p.Transparency = (t - 0.6) / 0.4
			end
		end
	end)
	task.delay(0.32, function()
		Effects.dust(stop, 2.5)
		blossom(stop, c.radius)
		CameraController.addTrauma(0.3)
	end)
	Audio.play("SpellPop", { volume = 0.8 })
	return true
end

function CardVFX.spell(c: AreaCtx): boolean
	local handler = spellHandlers[c.card]
	if not handler then
		return false
	end
	local ok, handled = pcall(handler, c)
	return ok and handled == true
end

function CardVFX.boom(c: AreaCtx): boolean
	local handler = boomHandlers[c.card]
	if not handler then
		return false
	end
	local ok, handled = pcall(handler, c)
	return ok and handled == true
end

-- ============================================================ zones en oproepen

-- 18. Fire Wisp: gloeiende schroeiplek met vlammetjes.
local function scorch(c: AreaCtx)
	local base = ground(c.at, 0.1)
	local dark = part(
		Vector3.new(0.1, c.radius * 1.6, c.radius * 1.6),
		flatCF(base),
		Color3.fromRGB(60, 40, 36),
		Enum.PartType.Cylinder,
		0.35
	)
	local glow = part(
		Vector3.new(0.12, c.radius * 1.0, c.radius * 1.0),
		flatCF(base + Vector3.new(0, 0.02, 0)),
		FIRE,
		Enum.PartType.Cylinder,
		0.4
	)
	if not (dark and glow) then
		return
	end
	local flame = 0
	life(c.delay, { dark, glow }, function(t, dt)
		glow.Transparency = 0.4 + 0.6 * t + math.sin(t * 40) * 0.05
		dark.Transparency = 0.35 + 0.65 * math.max(0, (t - 0.5) / 0.5)
		flame += dt
		if flame > 0.12 and t < 0.85 then
			flame = 0
			local off = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * c.radius * 0.6
			puff(base + off, if random:NextNumber() < 0.5 then FIRE else FIRE_LIGHT, 0.4, 0.9, 0.35, 1.4, 0.2)
		end
	end)
end

-- 25. Mochi Catapult: kleverige paars-groene plek met slingers en sporen.
local function vines(c: AreaCtx)
	local base = ground(c.at, 0.1)
	local patch = part(
		Vector3.new(0.1, c.radius * 2, c.radius * 2),
		flatCF(base),
		Color3.fromRGB(150, 120, 190),
		Enum.PartType.Cylinder,
		0.45
	)
	local inner = part(
		Vector3.new(0.12, c.radius * 1.3, c.radius * 1.3),
		flatCF(base + Vector3.new(0, 0.02, 0)),
		Color3.fromRGB(120, 190, 100),
		Enum.PartType.Cylinder,
		0.45
	)
	if not (patch and inner) then
		return
	end
	local spore = 0
	life(c.delay, { patch, inner }, function(t, dt)
		local fade = math.max(0, (t - 0.7) / 0.3)
		patch.Transparency = 0.45 + 0.55 * fade
		inner.Transparency = 0.45 + 0.55 * fade
		spore += dt
		if spore > 0.15 and t < 0.8 then
			spore = 0
			local off = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * c.radius * 0.8
			puff(base + off, Color3.fromRGB(220, 200, 120), 0.25, 0.5, 0.8, 1.6, 0.3)
		end
	end)
end

function CardVFX.zone(c: AreaCtx): boolean
	if c.card == "Fiammo" then
		scorch(c)
		return true
	elseif c.card == "Mortadellona" then
		vines(c)
		return true
	end
	return false
end

-- Een gebouw of troep roept troepen op (server stuurt "spawn").
function CardVFX.spawn(c: AreaCtx)
	local to = c.to or c.at
	if c.card == "Staplerone" then
		-- 15. Spirit Shrine: poort zwaait open met wervelende groene blaadjes en witte rookwolkjes.
		smokeCloud(ground(to, 1), 1.4, WHITE, 5)
		for i = 1, 10 do
			local leaf =
				part(Vector3.new(0.55, 0.08, 0.35), CFrame.new(to), Color3.fromRGB(110, 200, 100), Enum.PartType.Block)
			if leaf then
				local a0 = i / 10 * math.pi * 2
				local base = ground(to, 0.8)
				life(0.8, { leaf }, function(t)
					local a = a0 + t * 9
					local r = 0.6 + 2.2 * t
					leaf.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r, t * 3, math.sin(a) * r))
						* CFrame.Angles(a, a * 0.7, 0)
					leaf.Transparency = math.max(0, (t - 0.6) / 0.4)
				end)
			end
		end
		Audio.play("WindupWhoosh", { volume = 0.5 })
	elseif c.card == "StregaPasta" then
		-- 24. Masked Exorcist: borrelende zwarte inktplas waar de wezens uit opstaan.
		local base = ground(to, 0.1)
		local pool = part(Vector3.new(0.12, 0.5, 0.5), flatCF(base), INK, Enum.PartType.Cylinder, 0.15)
		if pool then
			local bubble = 0
			life(1.4, { pool }, function(t, dt)
				local r = 3.4 * math.min(1, t / 0.2)
				pool.Size = Vector3.new(0.12, r, r)
				pool.Transparency = 0.15 + 0.85 * math.max(0, (t - 0.6) / 0.4)
				bubble += dt
				if bubble > 0.08 and t < 0.7 then
					bubble = 0
					local off = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * 1.2
					puff(base + off, if random:NextNumber() < 0.5 then INK else PURPLE, 0.2, 0.7, 0.25, 0.4, 0.2)
				end
			end)
		end
		Audio.play("HitSquish", { volume = 0.6 })
	else
		hoop(ground(to, 0.2), lighter(c.team, 0.3), 0.4, 2, 0.4, nil, 0.3, 0.2)
	end
end

-- ============================================================ troepen op het veld

-- Bij het landen na het neerzetten.
function CardVFX.deploy(u: Unit)
	if u.CardId == "Sokkolino" or u.CardId == "MiniMuffini" then
		-- Teleport-rookwolkje van de ninja-achtige vechters.
		smokeCloud(center(u, 0.3), 1.2, WHITE, 4)
	elseif u.CardId == "LavatrinoGigante" or u.CardId == "ArmadioArmato" then
		crater(u.Position, 2.6, 1.5)
		CameraController.addTrauma(0.15)
	elseif
		u.CardId == "Staplerone"
		or u.CardId == "Cannoncino"
		or u.CardId == "Stirella"
		or u.CardId == "Mortadellona"
	then
		Effects.dust(u.Position, 3)
	elseif u.CardId == "MaestroTempo" or u.CardId == "Telescopino" or u.CardId == "SirCarrello" then
		-- Legendarisch: gouden ring en sterretjes.
		hoop(ground(u.Position, 0.3), GOLD, 0.5, 4, 0.5, nil, 0.45, 0.1)
		for _ = 1, 5 do
			star(
				center(u) + Vector3.new(random:NextNumber(-2, 2), random:NextNumber(-1, 2), random:NextNumber(-2, 2)),
				GOLD,
				1,
				0.5
			)
		end
	end
end

local function trailPuff(u: Unit, color: Color3, size: number, alpha: number, k: number?)
	local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
	puff(center(u, k or 0.3) + back * u.Height * 0.3, color, size, size * 1.8, 0.4, 0.6, alpha)
end

-- Elke frame: blijvende effecten (aura, stoom, sporen). `dt` staat stil tijdens hitstop.
local stepHandlers: { [string]: (Unit, number) -> () } = {}

-- 1. Aura Brawler: aura rond het lijf die per klap feller wordt; vol = goud met opstijgende vonkjes.
stepHandlers.Sokkolino = function(u, dt)
	local fx = u.Fx
	local rage = math.clamp(u.Rage, 0, 3)
	local aura: Part? = fx.Aura
	if not aura then
		local p = part(Vector3.one, CFrame.new(center(u)), WHITE, Enum.PartType.Ball, 1)
		own(u, p)
		fx.Aura = p
		aura = p
	end
	if aura then
		local team = if u.Side == 1 then Color3.fromRGB(140, 190, 255) else Color3.fromRGB(255, 150, 150)
		local color = if rage >= 3 then GOLD else team
		local pulse = 1 + math.sin(u.Time * 9) * 0.06
		local size = u.Height * (0.9 + 0.12 * rage) * pulse
		aura.Size = Vector3.new(size * 0.8, size * 1.1, size * 0.8)
		aura.CFrame = CFrame.new(center(u, 0.5))
		aura.Color = color
		aura.Transparency = if rage <= 0 then 1 else 0.82 - 0.06 * rage
	end
	if rage >= 3 and every(fx, "Spark", 0.08, dt) then
		local p = center(u, 0.2) + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * u.Height * 0.4
		local s = part(Vector3.new(0.15, 0.6, 0.15), CFrame.new(p), GOLD, Enum.PartType.Block, 0)
		if s then
			life(0.5, { s }, function(t)
				s.Position = p + Vector3.new(0, t * u.Height * 1.2, 0)
				s.Transparency = t
			end)
		end
	end
	if rage >= 3 and not fx.MaxSaid then
		fx.MaxSaid = true
		hoop(ground(u.Position, 0.3), GOLD, 0.5, 4, 0.45, nil, 0.5, 0.1)
		Effects.dust(u.Position, 2.5)
		Audio.play("WindupMagic", { volume = 0.6 })
	elseif rage < 3 then
		fx.MaxSaid = nil
	end
end

-- 2. Scarf Ninjas: valt er één, dan trekken de anderen een rode sprintstreep.
stepHandlers.MiniMuffini = function(u, dt)
	if u.Boost and u.Moving > 0.2 and every(u.Fx, "Trail", 0.04, dt) then
		local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
		local from = center(u, 0.45)
		beam(from + back * 0.4, from + back * 2.6, 0.35, Color3.fromRGB(235, 70, 70), 0.25, 0.25)
	end
end

-- 4. School Boss: onder de helft levens scheurt de lange jas los in een windstoot; daarna zweven er
-- twee paarse geest-vuisten naast hem.
stepHandlers.BoxerinoBroccolo = function(u, _dt)
	local fx = u.Fx
	if u.Hp < u.MaxHp / 2 and not fx.Phase2 then
		fx.Phase2 = true
		local c = center(u, 0.55)
		local coat = part(
			Vector3.new(u.Height * 0.6, u.Height * 0.7, 0.3),
			CFrame.new(c),
			Color3.fromRGB(28, 28, 34),
			Enum.PartType.Block
		)
		if coat then
			local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
			life(0.8, { coat }, function(t)
				coat.CFrame = CFrame.new(c + back * 5 * t + Vector3.new(0, 3 * t, 0)) * CFrame.Angles(t * 3, t * 5, 0)
				coat.Transparency = math.max(0, (t - 0.4) / 0.6)
			end)
		end
		hoop(c, WHITE, 0.5, 4.5, 0.4, nil, 0.4, 0.2)
		for i = 1, 6 do
			local a = i / 6 * math.pi * 2
			beam(c, c + Vector3.new(math.cos(a), 0.3, math.sin(a)) * 4, 0.25, WHITE, 0.3, 0.3)
		end
		Audio.play("Knockback", { volume = 0.7 })
		Audio.play("WindupMagic", { volume = 0.6 })
	end
	if fx.Phase2 then
		for s = -1, 1, 2 do
			local key = if s < 0 then "FistL" else "FistR"
			local fist: Part? = fx[key]
			if not fist then
				local p = part(Vector3.new(1.3, 1.2, 1.3), CFrame.new(center(u)), PURPLE, Enum.PartType.Ball, 0.55)
				own(u, p)
				fx[key] = p
				fist = p
			end
			if fist then
				local side = Vector3.new(u.Facing.X, 0, u.Facing.Z):Cross(Vector3.yAxis)
				fist.CFrame = CFrame.new(
					center(u, 0.75) + side * s * u.Height * 0.55 + Vector3.new(0, math.sin(u.Time * 5 + s) * 0.3, 0)
				)
			end
		end
	end
end

-- 6. Hover Courier: gouden wolkjes en windstrepen achter hem; zweeft over de rivier.
stepHandlers.MonopattinoMatto = function(u, dt)
	local fx = u.Fx
	if u.Moving > 0.2 and every(fx, "Cloud", 0.07, dt) then
		trailPuff(u, Color3.fromRGB(255, 226, 140), 0.8, 0.25, 0.1)
	end
	if u.Moving > 0.2 and every(fx, "Lines", 0.12, dt) then
		local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
		local side = back:Cross(Vector3.yAxis) * random:NextNumber(-1, 1) * u.Height * 0.4
		local from = center(u, random:NextNumber(0.3, 0.9)) + side
		beam(from + back * 0.8, from + back * 3.5, 0.12, WHITE, 0.2, 0.3)
	end
	-- Over de rivier: zachte sprong omhoog.
	local _, y = ArenaLayout.fromWorld(origin, u.Position)
	local lo, hi = ArenaLayout.RiverMinY - 1, ArenaLayout.RiverMaxY + 1
	if y > lo and y < hi then
		local k = (y - lo) / (hi - lo)
		fx.Lift = math.sin(k * math.pi) * 3.5
	else
		fx.Lift = 0
	end
end

-- 7. Baby Kaiju: dreunende stappen met kraters en stoom uit de schouders.
stepHandlers.LavatrinoGigante = function(u, dt)
	local fx = u.Fx
	if u.Moving > 0.5 and every(fx, "Step", 0.55, dt) then
		crater(u.Position, 1.6, 1.4)
		Effects.dust(u.Position, 2)
		CameraController.addTrauma(0.06)
	end
	if every(fx, "Steam", 0.22, dt) then
		local side = Vector3.new(u.Facing.X, 0, u.Facing.Z):Cross(Vector3.yAxis)
		local s = if random:NextNumber() < 0.5 then -1 else 1
		puff(center(u, 0.85) + side * s * u.Height * 0.3, WHITE, 0.6, 1.8, 0.7, 2.5, 0.35)
	end
end

-- 9. Paper Spirits: deinende zweefmaskers met donkerpaarse rookslierten.
stepHandlers.Clippini = function(u, dt)
	if every(u.Fx, "Smoke", 0.12, dt) then
		trailPuff(u, Color3.fromRGB(90, 60, 130), 0.5, 0.45, 0.4)
	end
	u.Fx.Offset = Vector3.new(0, 0.6 + math.sin(u.Time * 5) * 0.35, 0)
end

-- 10. Crow Tengu: snelle grillige vlucht met zwarte veertjes erachter.
stepHandlers.Buzzini = function(u, dt)
	local t = u.Time
	u.Fx.Offset = Vector3.new(math.sin(t * 3.1) * 1.1, math.sin(t * 5.3) * 0.5, math.cos(t * 2.3) * 0.7)
	if every(u.Fx, "Feather", 0.16, dt) then
		local p = center(u, 0.5) + (u.Fx.Offset :: Vector3)
		local f = part(Vector3.new(0.12, 0.06, 0.6), CFrame.new(p), Color3.fromRGB(30, 30, 38), Enum.PartType.Block)
		if f then
			local spin = random:NextNumber(3, 6)
			life(0.9, { f }, function(k)
				f.CFrame = CFrame.new(p + Vector3.new(math.sin(k * 8) * 0.6, -3 * k, 0))
					* CFrame.Angles(0, k * spin, math.sin(k * 8) * 0.6)
				f.Transparency = k * k
			end)
		end
	end
end

-- 11. Lantern Ghost: knetterend vuur met opstijgende vonkjes.
stepHandlers.Pentolino = function(u, dt)
	if every(u.Fx, "Ember", 0.1, dt) then
		local p = center(u, 0.7) + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * u.Height * 0.3
		local e = part(
			Vector3.one * 0.25,
			CFrame.new(p),
			if random:NextNumber() < 0.5 then FIRE else FIRE_LIGHT,
			Enum.PartType.Block
		)
		if e then
			local drift = random:NextNumber(-0.8, 0.8)
			life(0.7, { e }, function(k)
				e.Position = p + Vector3.new(drift * k, 3 * k, 0)
				e.Transparency = k
			end)
		end
	end
end

-- 19. Oni Horde: hupjes met kleine spatdruppeltjes bij elke landing.
stepHandlers.Ditalini = function(u, dt)
	if u.Moving > 0.5 and every(u.Fx, "Hop", 0.29, dt) and random:NextNumber() < 0.35 then
		local card = Cards.get(u.CardId)
		local color = if card then lighter(card.Color, 0.3) else WHITE
		for _ = 1, 3 do
			local p = ground(u.Position, 0.3)
			local d = part(Vector3.one * 0.25, CFrame.new(p), color, Enum.PartType.Ball)
			if d then
				local v = Vector3.new(random:NextNumber(-3, 3), random:NextNumber(4, 6), random:NextNumber(-3, 3))
				life(0.35, { d }, function(k)
					d.Position = p + v * k * 0.35 + Vector3.new(0, -8 * k * k * 0.35, 0)
					d.Transparency = k
				end)
			end
		end
	end
end

-- 21. Shield Wall: witte luchtstralen uit de heupuitrusting bij het rennen.
stepHandlers.Bulloni = function(u, dt)
	if u.Moving > 0.4 and every(u.Fx, "Jet", 0.09, dt) then
		local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
		local side = back:Cross(Vector3.yAxis)
		local s = if random:NextNumber() < 0.5 then -1 else 1
		local from = center(u, 0.4) + side * s * u.Height * 0.3
		beam(from, from + back * 2.2 + Vector3.new(0, -0.3, 0), 0.3, WHITE, 0.2, 0.3)
	end
end

-- 23/28. Vliegers: zacht wolkje achter zich.
stepHandlers.Donutino = function(u, dt)
	if u.Moving > 0.3 and every(u.Fx, "Glide", 0.14, dt) then
		trailPuff(u, WHITE, 0.6, 0.5, 0.5)
	end
end

stepHandlers.Mozzaloon = stepHandlers.Donutino

-- 29. Samurai Mech: onder de helft levens springt het borstluik open met stoom en schiet de piloot
-- in een energiecapsule in teamkleur naar voren (de server zet hem daar neer).
stepHandlers.ArmadioArmato = function(u, _dt)
	local fx = u.Fx
	if u.Hp < u.MaxHp / 2 and not fx.Hatch then
		fx.Hatch = true
		local chest = center(u, 0.6)
		local forward = Vector3.new(u.Facing.X, 0, u.Facing.Z)
		if forward.Magnitude < 0.01 then
			forward = Vector3.new(0, 0, if u.Side == 1 then -1 else 1)
		end
		forward = forward.Unit
		for _ = 1, 6 do
			puff(
				chest
					+ forward * 1
					+ Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0, 1), random:NextNumber(-1, 1)),
				WHITE,
				0.8,
				2.4,
				0.6,
				2.5,
				0.25
			)
		end
		local team = if u.Side == 1 then Color3.fromRGB(120, 180, 255) else Color3.fromRGB(255, 130, 140)
		local g = group()
		add(g, part(Vector3.one * 2.2, CFrame.new(), team, Enum.PartType.Ball, 0.4), CFrame.new())
		add(g, part(Vector3.one * 1.2, CFrame.new(), lighter(team, 0.6), Enum.PartType.Ball, 0.1), CFrame.new())
		local landing = ground(u.Position + forward * 3.5, 1)
		fly(g, chest, landing, 0.3, 3, 6, function(pos)
			puff(pos, lighter(team, 0.4), 0.6, 1.2, 0.25, 0, 0.4)
		end, function()
			hoop(ground(landing, 0.3), lighter(team, 0.2), 0.4, 2.6, 0.4, nil, 0.4, 0.15)
			puff(landing, WHITE, 0.6, 2.4, 0.25, 0, 0.2)
		end, Vector3.yAxis)
		Audio.play("SteamHiss", { volume = 0.8 })
		Audio.play("SpellPop", { volume = 0.6, delay = 0.25 })
	end
end

-- 30. Time Sensei: glinsterende blauwpaarse vervormingsbel om hem heen.
stepHandlers.MaestroTempo = function(u, _dt)
	local fx = u.Fx
	local bubble: Part? = fx.Bubble
	if not bubble then
		local p = part(Vector3.one, CFrame.new(center(u)), Color3.fromRGB(150, 140, 255), Enum.PartType.Ball, 0.82)
		own(u, p)
		fx.Bubble = p
		bubble = p
	end
	if bubble then
		local size = u.Height * 1.9 + math.sin(u.Time * 3) * 0.3
		bubble.Size = Vector3.new(size, size * 0.9, size)
		bubble.CFrame = CFrame.new(center(u, 0.45))
		bubble.Transparency = 0.8 + math.sin(u.Time * 6) * 0.04
	end
end

-- 32. Wandering Ronin: na 3 tegels lopen een lage hurkhouding, met groene windslierten.
stepHandlers.SirCarrello = function(u, dt)
	u.Fx.Crouch = u.Charge
	if u.Charge and every(u.Fx, "Wind", 0.07, dt) then
		local back = -Vector3.new(u.Facing.X, 0, u.Facing.Z)
		local side = back:Cross(Vector3.yAxis) * random:NextNumber(-1, 1) * u.Height * 0.4
		local from = center(u, random:NextNumber(0.2, 0.7)) + side
		beam(from + back * 0.5, from + back * 3, 0.15, Color3.fromRGB(150, 240, 190), 0.2, 0.3)
	end
end

function CardVFX.step(u: Unit, dt: number)
	local fx = u.Fx
	-- Draai (draaitrap, waaier-zwaai) loopt vanzelf terug naar 0.
	local spin = fx.Spin
	if spin and spin > 0 then
		fx.Spin = math.max(0, spin - dt * 22)
	end
	local handler = stepHandlers[u.CardId]
	if handler and not u.Stunned then
		handler(u, dt)
	end
end

-- Doodgaan. Geeft true terug als de standaard wolk en snippers niet meer nodig zijn.
function CardVFX.death(u: Unit): boolean
	local id = u.CardId
	local c = center(u)
	if id == "MiniMuffini" then
		-- Vervangingstruc: wit rookwolkje en een houten blok blijft achter.
		smokeCloud(c, 1.4, WHITE, 6)
		spawnLog(ground(u.Position, 0.8), 1.2, 0.9)
		return true
	elseif id == "Clippini" then
		-- Lost op in donkere inktdeeltjes.
		Effects.burst(c, { INK, Color3.fromRGB(80, 50, 110), Color3.fromRGB(60, 40, 80) }, 10, 14, 0.5)
		puff(c, Color3.fromRGB(60, 40, 90), 0.6, 2.4, 0.4, 0.5, 0.3)
		return true
	elseif id == "Buzzini" then
		Effects.burst(c, { Color3.fromRGB(30, 30, 38), Color3.fromRGB(60, 60, 70) }, 8, 14, 0.4)
		puff(c, WHITE, 0.6, 2, 0.3, 0, 0.3)
		return true
	elseif id == "Staplerone" or id == "Cannoncino" or id == "Stirella" or id == "Mortadellona" then
		-- Gebouwen storten in in een stofwolk.
		smokeCloud(ground(u.Position, 1.5), 3, Color3.fromRGB(214, 200, 180), 9)
		Effects.dust(u.Position, 4)
		Effects.burst(c, { Color3.fromRGB(150, 140, 125), Color3.fromRGB(210, 200, 185) }, 8, 18, 0.7)
		CameraController.addTrauma(0.15)
		return true
	elseif id == "Ditalini" then
		local card = Cards.get(id)
		puff(c, if card then lighter(card.Color, 0.3) else WHITE, 0.5, 2, 0.25, 0, 0.2)
		return true
	elseif id == "Sokkolino" then
		smokeCloud(c, 1, WHITE, 4)
		return false
	end
	return false
end

-- Ruimt blijvende onderdelen (aura, bel, vuisten) van een troep op.
function CardVFX.cleanup(u: Unit)
	local list = u.Fx.Owned
	if list then
		for _, p in list do
			owned[p] = nil
			p:Destroy()
		end
		u.Fx.Owned = nil
	end
end

function CardVFX.clear()
	for p in owned do
		p:Destroy()
	end
	owned = {}
end

return CardVFX
