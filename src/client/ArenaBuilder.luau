--!strict
-- Bouwt de arena op het scherm van de speler (client) met onderdelen (Parts): een dambord-vloer per tegel met
-- paden, een rivier met bruggen, muurtjes, zes torens en de wereld eromheen.
-- Elke arena heeft een eigen thema (zie ArenaThemes): Trainingsdojo, Sakura School, Neon City, Night Market,
-- Volcano Dojo, Snow Shrine en Aura Colosseum. Het thema bepaalt de kleuren, de torens (ArenaTowers), het decor
-- (ArenaDecor), de zwevende deeltjes (ArenaAmbience) en het licht (SceneLighting.setMood).
-- Waarom op de client? De server rekent het gevecht alleen met getallen uit. Bovendien laadt Roblox met
-- "StreamingEnabled" geen onderdelen van de server in als de speler geen poppetje (character) heeft.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaAmbience = require(script.Parent.ArenaAmbience)
local ArenaDecor = require(script.Parent.ArenaDecor)
local BakedArena = require(script.Parent.BakedArena)
local ArenaParts = require(script.Parent.ArenaParts)
local ArenaThemes = require(script.Parent.ArenaThemes)
local ArenaTowers = require(script.Parent.ArenaTowers)

local ArenaBuilder = {}

local TILE = ArenaLayout.TileSize

-- Precies op hun plek in het raster (zoals in het genre): zijtoren 3x3 tegels, koningstoren 4x4 tegels.
-- De voet (Plinth) is 9,6 en 13 studs breed; met deze schaal wordt dat 9 en 12 studs = 3 en 4 tegels.
ArenaBuilder.SideTowerScale = 3 * TILE / 9.6
ArenaBuilder.KingTowerScale = 4 * TILE / 13

local makePart = ArenaParts.make
local vcyl = ArenaParts.vcyl
local ball = ArenaParts.ball
local blob = ArenaParts.blob
local box = ArenaParts.box
local rect = ArenaParts.rect

local NEON = Enum.Material.Neon

-- Welk thema hoort bij dit arena-mapje (staat als attribuut op het mapje)?
local function themeOf(arena: Instance): ArenaThemes.Theme
	local index = arena:GetAttribute("ArenaIndex")
	return ArenaThemes.get(if type(index) == "number" then index else nil)
end

ArenaBuilder.themeOf = themeOf

local function buildTower(parent: Instance, origin: Vector3, spot: ArenaLayout.TowerSpot, theme: ArenaThemes.Theme)
	local model = Instance.new("Model")
	model.Name = spot.Id
	ArenaTowers.build(model, origin, spot, theme)
	model.PrimaryPart = model:FindFirstChild("Body") :: BasePart
	-- Schalen vanaf de voet van de toren, zodat hij op de grond blijft staan.
	model.WorldPivot = CFrame.new(ArenaLayout.toWorld(origin, spot.X, spot.Y))
	model:ScaleTo(if spot.IsKing then ArenaBuilder.KingTowerScale else ArenaBuilder.SideTowerScale)
	model.Parent = parent
end

-- Wereld rond een gebakken arena: grond tot de horizon (met een geul voor de rivier), de rivier die verder
-- stroomt buiten de kit, en het decor van het thema. De kit zelf loopt tot 45 studs opzij en eindigt in
-- precies de Outside-kleur, dus de naad valt weg.
local function buildBakedSurroundings(folder: Folder, origin: Vector3, theme: ArenaThemes.Theme)
	local surroundings = Instance.new("Folder")
	surroundings.Name = "Surroundings"
	surroundings.Parent = folder
	local groundTop = 0.3 -- net onder de kit (0,6), zodat niets gaat flikkeren
	local riverHalf = (ArenaLayout.RiverMaxY - ArenaLayout.RiverMinY) * TILE / 2
	for _, side in { -1, 1 } do
		makePart({
			Name = "Outside",
			Size = Vector3.new(700, 1, 350),
			CFrame = CFrame.new(origin + Vector3.new(0, groundTop - 0.5, side * (riverHalf + 175))),
			Color = theme.Outside,
			Parent = surroundings,
		})
		makePart({
			Name = "RiverOutside",
			Size = Vector3.new(310, 0.4, riverHalf * 2 + 0.2),
			CFrame = CFrame.new(origin + Vector3.new(side * (45 + 155), 0.6 - 0.95 - 0.2, 0)),
			Color = theme.River,
			Parent = surroundings,
		})
	end
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = surroundings
	ArenaDecor.build(decor, origin, theme)
end

---------------------------------------------------------------------------
-- De arena zelf
---------------------------------------------------------------------------

-- `arenaIndex`: 0 = Trainingsdojo, 1-6 = arena's uit Progression (nil = Sakura School).
function ArenaBuilder.build(origin: Vector3, name: string, arenaIndex: number?): Folder
	local theme = ArenaThemes.get(arenaIndex)
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("Origin", origin)
	folder:SetAttribute("ArenaIndex", theme.Index)

	-- Is er een gebakken arena (Clash Royale-stijl, uit Blender) voor dit thema? Dan die gebruiken.
	if BakedArena.build(folder, origin, theme.Index) then
		buildBakedSurroundings(folder, origin, theme)
		folder.Parent = Workspace
		ArenaAmbience.start(folder, origin, theme)
		return folder
	end

	local w, l = ArenaLayout.Width, ArenaLayout.Length
	local riverMin, riverMax = ArenaLayout.RiverMinY, ArenaLayout.RiverMaxY
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	ground.Parent = folder

	-- De vloer volgt precies het speelraster (18 x 32 tegels), zoals in het genre: een zacht dambord (elke tegel
	-- om en om een tint lichter of donkerder), paden van 3 tegels breed van elke zijtoren naar zijn brug, en een
	-- plein rond de koningstoren. De kleuren komen uit het thema (gras, tatami, sneeuw, zand, tegels...).
	local random = Random.new(42)
	local halves = { { 0, riverMin }, { riverMax, l } }
	local function surface(tx: number, ty: number): string
		local localY = if ty < riverMin then ty else l - 1 - ty
		-- Pad: kolommen 2-4 en 13-15, van vlak voor de zijtoren tot aan de rivier.
		if (tx >= 2 and tx <= 4 or tx >= 13 and tx <= 15) and localY >= 8 then
			return "Path"
		end
		-- Plein rond de koningstoren: kolommen 6-11, rijen 0-5.
		if tx >= 6 and tx <= 11 and localY <= 5 then
			return "Plaza"
		end
		return "Floor"
	end
	local palette: { [string]: { A: Color3, B: Color3, Gap: number, Top: number } } = {
		Floor = { A = theme.FloorA, B = theme.FloorB, Gap = 0, Top = 0.1 },
		Path = { A = theme.PathA, B = theme.PathB, Gap = 0, Top = 0.11 },
		Plaza = { A = theme.PlazaA, B = theme.PlazaB, Gap = theme.PlazaGap, Top = 0.14 },
	}
	for _, half in halves do
		rect(ground, "Under", origin, 0, w, half[1], half[2], 0, 2, ArenaParts.shade(theme.FloorB, -0.25))
		for ty = half[1], half[2] - 1 do
			for tx = 0, w - 1 do
				local kind = surface(tx, ty)
				local p = palette[kind]
				local color = if (tx + ty) % 2 == 0 then p.A else p.B
				rect(ground, kind, origin, tx + p.Gap, tx + 1 - p.Gap, ty + p.Gap, ty + 1 - p.Gap, p.Top, 0.4, color)
			end
		end
	end

	-- Plukjes (gras of sneeuw) in de hoeken langs de muren, voor wat leven.
	local tuft = theme.Tuft
	if tuft then
		for _ = 1, 26 do
			local x = if random:NextNumber() < 0.5
				then random:NextNumber(0.2, 1.2)
				else random:NextNumber(w - 1.2, w - 0.2)
			local y = random:NextNumber(0.5, l - 0.5)
			if not ArenaLayout.isInRiver(y) and math.abs(y - riverMin) > 0.6 and math.abs(y - riverMax) > 0.6 then
				local p = ArenaLayout.toWorld(origin, x, y, 0.15)
				for k = 0, 2 do
					blob(
						ground,
						"Tuft",
						Vector3.new(0.35, 0.9, 0.35),
						CFrame.new(p + Vector3.new((k - 1) * 0.3, 0.2, random:NextNumber(-0.2, 0.2)))
							* CFrame.Angles(0, 0, (k - 1) * 0.4),
						tuft
					)
				end
			end
		end
	end

	-- Thema-details plat op het veld (tatami-randen, neonraster, lava-scheuren, blaadjes...).
	ArenaDecor.fieldDetails(ground, origin, theme)

	-- Rivier dwars door het midden (water, neon-kanaal, lava, ijs of Aura), met lichte stroomstrepen en een
	-- stenen rand aan beide oevers. Hij loopt door tot buiten de muren.
	local glow = if theme.RiverGlow then NEON else nil
	rect(folder, "RiverBed", origin, -1, w + 1, riverMin, riverMax, -1.0, 1, theme.RiverBed)
	rect(folder, "River", origin, -1, w + 1, riverMin, riverMax, -0.25, 0.3, theme.River, glow)
	for _ = 1, 16 do
		local x = random:NextNumber(-1, w - 1)
		local y = random:NextNumber(riverMin + 0.3, riverMax - 0.3)
		local streak = rect(
			folder,
			"Flow",
			origin,
			x,
			x + random:NextNumber(1.2, 3),
			y - 0.06,
			y + 0.06,
			-0.2,
			0.05,
			theme.RiverLight,
			glow
		)
		streak.Transparency = 0.25
	end
	for _, edgeY in { riverMin, riverMax } do
		local outward = if edgeY == riverMin then -1 else 1
		rect(
			folder,
			"Bank",
			origin,
			-1,
			w + 1,
			edgeY + outward * 0.35 - 0.25,
			edgeY + outward * 0.35 + 0.25,
			0.3,
			1.4,
			theme.WallCap
		)
		rect(folder, "BankFace", origin, -1, w + 1, edgeY - 0.05, edgeY + 0.05, 0.15, 1.2, theme.WallDark)
	end

	-- Bruggen: houten planken met ronde palen, of stenen platen met vierkante pilaartjes.
	for _, bx in ArenaLayout.BridgeXs do
		local bridge = Instance.new("Model")
		bridge.Name = "Bridge"
		bridge.Parent = folder
		local half = ArenaLayout.BridgeHalfWidth
		local y1, y2 = riverMin - 0.5, riverMax + 0.5
		local plankCount = if theme.BridgeStone then 4 else 8
		local gap = if theme.BridgeStone then 0.05 else 0.03
		for i = 0, plankCount - 1 do
			local a = y1 + (y2 - y1) * i / plankCount
			local b = y1 + (y2 - y1) * (i + 1) / plankCount
			rect(
				bridge,
				"Plank",
				origin,
				bx - half,
				bx + half,
				a + gap,
				b - gap,
				0.35,
				0.4,
				if i % 2 == 0 then theme.BridgeA else theme.BridgeB
			)
		end
		for _, sideX in { -1, 1 } do
			local edgeX = bx + sideX * (half + 0.05)
			rect(bridge, "Beam", origin, edgeX - 0.15, edgeX + 0.15, y1, y2, 0.7, 0.7, theme.BridgeDark)
			for _, postY in { y1 + 0.15, (y1 + y2) / 2, y2 - 0.15 } do
				local postBase = ArenaLayout.toWorld(origin, edgeX, postY)
				if theme.BridgeStone then
					box(bridge, "Post", Vector3.new(0.8, 2.2, 0.8), postBase + Vector3.new(0, 1.0, 0), theme.BridgeDark)
					box(
						bridge,
						"PostCap",
						Vector3.new(1.0, 0.35, 1.0),
						postBase + Vector3.new(0, 2.2, 0),
						theme.BridgeA
					)
				else
					vcyl(bridge, "Post", 0.8, 2.4, postBase + Vector3.new(0, 1.0, 0), theme.BridgeDark)
					ball(bridge, "PostCap", 0.95, postBase + Vector3.new(0, 2.3, 0), theme.BridgeB)
				end
			end
			rect(bridge, "Rail", origin, edgeX - 0.08, edgeX + 0.08, y1 + 0.15, y2 - 0.15, 1.9, 0.35, theme.BridgeB)
			-- Neon-kanaal: een lichtstrip langs de brugrand.
			if theme.TowerExtra == "neon" then
				rect(bridge, "BridgeNeon", origin, edgeX - 0.05, edgeX + 0.05, y1, y2, 0.75, 0.1, theme.River, NEON)
			end
		end
	end

	-- Muurtjes rondom, met kanteeltjes en hoektorentjes in de teamkleur.
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = folder
	local wallTop = 2.2
	local function wall(minX: number, maxX: number, minY: number, maxY: number)
		rect(walls, "Wall", origin, minX, maxX, minY, maxY, wallTop, 3.2, theme.Wall)
		rect(
			walls,
			"WallCap",
			origin,
			minX - 0.08,
			maxX + 0.08,
			minY - 0.08,
			maxY + 0.08,
			wallTop + 0.3,
			0.3,
			theme.WallCap
		)
		local alongX = (maxX - minX) > (maxY - minY)
		local length = if alongX then maxX - minX else maxY - minY
		local count = math.floor(length / 2)
		for i = 0, count - 1 do
			local t = (i + 0.5) / count
			local cx = if alongX then minX + (maxX - minX) * t else (minX + maxX) / 2
			local cy = if alongX then (minY + maxY) / 2 else minY + (maxY - minY) * t
			rect(walls, "Crenel", origin, cx - 0.3, cx + 0.3, cy - 0.3, cy + 0.3, wallTop + 1.1, 0.8, theme.WallCap)
		end
	end
	wall(-0.8, 0, -0.8, l + 0.8)
	wall(w, w + 0.8, -0.8, l + 0.8)
	wall(0, w, -0.8, 0)
	wall(0, w, l, l + 0.8)
	for _, cornerSpot in { { -0.4, -0.4, 1 }, { w + 0.4, -0.4, 1 }, { -0.4, l + 0.4, 2 }, { w + 0.4, l + 0.4, 2 } } do
		local base = ArenaLayout.toWorld(origin, cornerSpot[1], cornerSpot[2])
		local team = GameConfig.TeamColors[cornerSpot[3]]
		box(walls, "CornerTower", Vector3.new(4.2, 4.6, 4.2), base + Vector3.new(0, 1.7, 0), theme.Wall)
		box(walls, "CornerRoof", Vector3.new(5.4, 0.7, 5.4), base + Vector3.new(0, 4.3, 0), team)
		box(
			walls,
			"CornerRoof",
			Vector3.new(3.8, 0.7, 3.8),
			base + Vector3.new(0, 4.95, 0),
			ArenaParts.shade(team, 0.12)
		)
		box(walls, "CornerRoof", Vector3.new(2.2, 0.7, 2.2), base + Vector3.new(0, 5.6, 0), team)
		ball(walls, "CornerTop", 0.9, base + Vector3.new(0, 6.3, 0), theme.TowerAccent)
	end

	-- Pilaren met een bolletje langs de lange muren, en vaandels in de teamkleur aan de binnenkant.
	for _, wallX in { -0.4, w + 0.4 } do
		for _, pillarY in { 4, 10, 22, 28 } do
			local team = GameConfig.TeamColors[if pillarY < l / 2 then 1 else 2]
			local base = ArenaLayout.toWorld(origin, wallX, pillarY)
			box(walls, "Pillar", Vector3.new(3.0, 4.6, 3.0), base + Vector3.new(0, 2.3, 0), theme.Wall)
			box(walls, "PillarCap", Vector3.new(3.6, 0.7, 3.6), base + Vector3.new(0, 4.8, 0), theme.WallCap)
			ball(
				walls,
				"PillarOrb",
				1.6,
				base + Vector3.new(0, 5.8, 0),
				theme.TowerAccent,
				if theme.TowerExtra == "neon" then NEON else nil
			)
			local inward = if wallX < 0 then 1 else -1
			makePart({
				Name = "Banner",
				Size = Vector3.new(0.2, 3.0, 2.0),
				CFrame = CFrame.new(base + Vector3.new(inward * 1.75, 2.6, 0)),
				Color = team,
				Parent = walls,
			})
			makePart({
				Name = "BannerTrim",
				Size = Vector3.new(0.25, 0.35, 2.2),
				CFrame = CFrame.new(base + Vector3.new(inward * 1.77, 4.0, 0)),
				Color = theme.TowerAccent,
				Parent = walls,
			})
		end
	end
	-- Herkenningsbeelden naast de rivier, per arena anders (trom, kersenboom, hologram, lampionnen...).
	for _, statueX in { -3.2, w + 3.2 } do
		local base = ArenaLayout.toWorld(origin, statueX, (riverMin + riverMax) / 2)
		ArenaDecor.riverLandmark(walls, base, if statueX < 0 then 1 else -1, theme)
	end

	-- Ondergrond en plein rond de muren, daarna het decor van dit thema.
	local surroundings = Instance.new("Folder")
	surroundings.Name = "Surroundings"
	surroundings.Parent = folder
	makePart({
		Name = "Outside",
		Size = Vector3.new(700, 1, 700),
		CFrame = CFrame.new(origin + Vector3.new(0, 0.2 - 0.5, 0)),
		Color = theme.Outside,
		Parent = surroundings,
	})
	makePart({
		Name = "Plaza",
		-- Bovenkant op 0,25: onder de rivier (0,35) en de vloer (0,6), zodat hij die nooit bedekt.
		Size = Vector3.new(w * TILE + 6 * TILE, 0.4, l * TILE + 6 * TILE),
		CFrame = CFrame.new(origin + Vector3.new(0, 0.05, 0)),
		Color = theme.Plaza,
		Parent = surroundings,
	})
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = surroundings
	ArenaDecor.build(decor, origin, theme)

	-- Zachte ronde schaduw onder elke toren (geen echte schaduw, zie SceneLighting).
	for _, spot in ArenaLayout.Towers do
		local size = (if spot.IsKing then 4 else 3) * TILE
		for k, layer in { { 1.3, 0.86 }, { 1.12, 0.78 }, { 0.95, 0.7 } } do
			local disc = vcyl(
				ground,
				"TowerShadow",
				size * layer[1],
				0.05,
				ArenaLayout.toWorld(origin, spot.X, spot.Y - (if spot.Side == 1 then 0.25 else -0.25), 0.16 + k * 0.01),
				Color3.fromRGB(20, 20, 30)
			)
			disc.Transparency = layer[2]
		end
	end

	local towers = Instance.new("Folder")
	towers.Name = "Towers"
	towers.Parent = folder
	for _, spot in ArenaLayout.Towers do
		buildTower(towers, origin, spot, theme)
	end

	folder.Parent = Workspace
	ArenaAmbience.start(folder, origin, theme)
	return folder
end

-- Vervangt een toren door een hoopje puin met een stuk dak in de teamkleur.
function ArenaBuilder.destroyTower(arena: Folder, towerId: string)
	if arena:GetAttribute("Baked") and BakedArena.destroyTower(arena, towerId) then
		return
	end
	local towers = arena:FindFirstChild("Towers")
	local model = towers and towers:FindFirstChild(towerId)
	if not (model and model:IsA("Model")) then
		return
	end
	local origin = arena:GetAttribute("Origin")
	local spot: ArenaLayout.TowerSpot? = nil
	for _, s in ArenaLayout.Towers do
		if s.Id == towerId then
			spot = s
		end
	end
	if not (spot and typeof(origin) == "Vector3") then
		return
	end
	local groundPosition = ArenaLayout.toWorld(origin, spot.X, spot.Y)
	local radius = if spot.IsKing then 5.5 else 4

	for _, child in model:GetChildren() do
		child:Destroy()
	end
	model.PrimaryPart = ArenaTowers.buildRubble(model, groundPosition, radius, spot.Side, themeOf(arena))
	model:SetAttribute("Destroyed", true)
end

return ArenaBuilder
