--!strict
-- De torens in anime-stijl, per arena aangekleed:
--   * Zijtoren = stenen lantaarn (toro): voet, zuil, lichtkastje met gloeiende ramen, breed puntdak, bolletje.
--   * Koningstoren = pagode: drie verdiepingen met opkrullende daken in de teamkleur en een gouden spits.
--     Bovenin zit een gloeiend raam achter twee luikjes ("Lid"): als de koning wakker wordt, gaan ze open.
-- De teamkleur zit altijd op de daken en de band rond de voet, zodat je meteen ziet van wie een toren is.
-- Elk thema voegt zijn eigen details toe (bloesem, neon, lampionnen, lava-scheuren, sneeuw, goud, touw).
-- Maten zijn in studs vóór het schalen: de voet is 9,6 (zij) en 13 (koning) breed, zie ArenaBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaLayout = require(ReplicatedStorage.Shared.ArenaLayout)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaParts = require(script.Parent.ArenaParts)
local ArenaThemes = require(script.Parent.ArenaThemes)

local ArenaTowers = {}

type Theme = ArenaThemes.Theme

local box = ArenaParts.box
local block = ArenaParts.block
local vcyl = ArenaParts.vcyl
local ball = ArenaParts.ball
local blob = ArenaParts.blob
local shade = ArenaParts.shade

local NEON = Enum.Material.Neon
local PINK = Color3.fromRGB(255, 170, 205)
local PINK_DEEP = Color3.fromRGB(240, 120, 170)
local SNOW = Color3.fromRGB(248, 251, 255)
local ICE = Color3.fromRGB(190, 230, 250)
local PAPER = Color3.fromRGB(250, 246, 234)
local ROPE = Color3.fromRGB(222, 196, 140)
local LANTERN_RED = Color3.fromRGB(240, 70, 50)
local MAGENTA = Color3.fromRGB(255, 70, 210)

-- Moet dit thema echte lampjes hebben? Alleen bij schemer of gloed; overdag zie je ze toch niet.
local function wantsLights(theme: Theme): boolean
	return theme.Mood.ClockTime >= 17 or theme.TowerExtra == "volcano"
end

-- Opkrullend dak (zoals bij een pagode of lantaarn): brede onderrand in de teamkleur, twee kleinere trapjes
-- erop en vier puntjes op de hoeken die omhoog wijzen. `y` = hoogte van de dakrand, `w` = breedte.
local function roof(model: Model, base: Vector3, y: number, w: number, team: Color3, theme: Theme)
	local teamDark = shade(team, -0.3)
	local teamLight = shade(team, 0.12)
	box(model, "RoofUnder", Vector3.new(w - 0.6, 0.35, w - 0.6), base + Vector3.new(0, y - 0.4, 0), teamDark)
	box(model, "Roof", Vector3.new(w, 0.5, w), base + Vector3.new(0, y, 0), team)
	box(model, "Roof", Vector3.new(w * 0.74, 0.5, w * 0.74), base + Vector3.new(0, y + 0.45, 0), teamLight)
	box(model, "Roof", Vector3.new(w * 0.48, 0.5, w * 0.48), base + Vector3.new(0, y + 0.9, 0), team)
	-- Opgekrulde hoekpuntjes.
	local tipColor = if theme.TowerExtra == "neon" then theme.TowerAccent else teamDark
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			local corner = base + Vector3.new(cx * (w / 2 - 0.1), y + 0.3, cz * (w / 2 - 0.1))
			local yaw = math.atan2(cx, cz)
			block(
				model,
				"RoofTip",
				Vector3.new(0.55, 0.45, 1.6),
				CFrame.new(corner) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-28), 0, 0),
				tipColor,
				if theme.TowerExtra == "neon" then NEON else nil
			)
		end
	end

	local extra = theme.TowerExtra
	if extra == "snow" then
		-- Sneeuwlaag op elk trapje en ijspegels onder de rand.
		box(model, "Snow", Vector3.new(w * 0.92, 0.3, w * 0.92), base + Vector3.new(0, y + 0.3, 0), SNOW)
		box(model, "Snow", Vector3.new(w * 0.66, 0.3, w * 0.66), base + Vector3.new(0, y + 0.75, 0), SNOW)
		box(model, "Snow", Vector3.new(w * 0.4, 0.35, w * 0.4), base + Vector3.new(0, y + 1.2, 0), SNOW)
		for i = -1, 1 do
			for _, edge in { -1, 1 } do
				local p = base + Vector3.new(i * w * 0.3, y - 0.75, edge * (w / 2 - 0.4))
				block(model, "Icicle", Vector3.new(0.3, 0.8, 0.3), CFrame.new(p) * CFrame.Angles(0, 0.78, 0), ICE)
			end
		end
	elseif extra == "neon" then
		-- Neonstrips langs de dakrand.
		for _, edge in { -1, 1 } do
			box(
				model,
				"NeonTrim",
				Vector3.new(w - 0.8, 0.14, 0.14),
				base + Vector3.new(0, y - 0.18, edge * (w / 2 + 0.02)),
				theme.TowerAccent,
				NEON
			)
			box(
				model,
				"NeonTrim",
				Vector3.new(0.14, 0.14, w - 0.8),
				base + Vector3.new(edge * (w / 2 + 0.02), y - 0.18, 0),
				MAGENTA,
				NEON
			)
		end
	elseif extra == "gold" then
		box(
			model,
			"GoldTrim",
			Vector3.new(w + 0.15, 0.18, w + 0.15),
			base + Vector3.new(0, y - 0.2, 0),
			theme.TowerAccent
		)
		box(
			model,
			"GoldTrim",
			Vector3.new(w * 0.74 + 0.1, 0.15, w * 0.74 + 0.1),
			base + Vector3.new(0, y + 0.25, 0),
			theme.TowerAccent
		)
	elseif extra == "sakura" then
		-- Twee bloesemtakjes die over de dakrand hangen.
		for _, cx in { -1, 1 } do
			local p = base + Vector3.new(cx * (w / 2 - 0.6), y + 0.55, -cx * (w / 2 - 0.8))
			blob(model, "Blossom", Vector3.new(1.6, 1.1, 1.5), CFrame.new(p), PINK)
			blob(model, "Blossom", Vector3.new(1.1, 0.8, 1.0), CFrame.new(p + Vector3.new(0.6, 0.4, 0.3)), PINK_DEEP)
		end
	elseif extra == "volcano" then
		-- Gloeiende rand onder het dak, alsof het van binnen heet is.
		box(
			model,
			"LavaTrim",
			Vector3.new(w - 0.5, 0.14, w - 0.5),
			base + Vector3.new(0, y - 0.62, 0),
			theme.TowerGlow,
			NEON
		)
	end
end

-- Hangende papieren lampion (Night Market).
local function lantern(model: Model, position: Vector3, size: number, color: Color3)
	vcyl(model, "LanternCord", 0.08, 0.8, position + Vector3.new(0, size * 0.55 + 0.4, 0), Color3.fromRGB(40, 30, 30))
	vcyl(model, "LanternCap", size * 0.55, 0.18, position + Vector3.new(0, size * 0.5, 0), Color3.fromRGB(50, 34, 30))
	blob(model, "Lantern", Vector3.new(size, size * 1.05, size), CFrame.new(position), color, NEON)
	vcyl(model, "LanternCap", size * 0.55, 0.18, position - Vector3.new(0, size * 0.5, 0), Color3.fromRGB(50, 34, 30))
end

-- Voet met een band in de teamkleur (dezelfde maat als vroeger, zodat het schalen klopt).
local function plinth(model: Model, base: Vector3, width: number, height: number, team: Color3, theme: Theme)
	box(model, "Plinth", Vector3.new(width, height, width), base + Vector3.new(0, height / 2, 0), theme.TowerStoneDark)
	box(model, "TeamBand", Vector3.new(width + 0.2, 0.3, width + 0.2), base + Vector3.new(0, height - 0.1, 0), team)
	if theme.TowerExtra == "snow" then
		box(model, "Snow", Vector3.new(width + 0.3, 0.25, width + 0.3), base + Vector3.new(0, 0.12, 0), SNOW)
	end
end

---------------------------------------------------------------------------
-- Zijtoren: stenen lantaarn
---------------------------------------------------------------------------

local function buildSideTower(model: Model, base: Vector3, team: Color3, forward: number, theme: Theme)
	plinth(model, base, 9.6, 1.0, team, theme)
	box(model, "Step", Vector3.new(7.6, 1.2, 7.6), base + Vector3.new(0, 1.6, 0), theme.TowerStoneMid)
	-- Zuil (dit is de "Body" van het model).
	vcyl(model, "Body", 4.2, 3.0, base + Vector3.new(0, 3.7, 0), theme.TowerStone)
	vcyl(model, "Ring", 4.6, 0.35, base + Vector3.new(0, 4.6, 0), theme.TowerStoneMid)
	-- Kraag onder het lichtkastje.
	box(model, "Collar", Vector3.new(6.8, 0.9, 6.8), base + Vector3.new(0, 5.6, 0), theme.TowerStoneMid)
	box(model, "Collar", Vector3.new(6.0, 0.35, 6.0), base + Vector3.new(0, 6.2, 0), team)
	-- Lichtkastje met vier gloeiende ramen en hoekstijlen.
	box(model, "Firebox", Vector3.new(5.0, 2.6, 5.0), base + Vector3.new(0, 7.6, 0), theme.TowerStone)
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			box(
				model,
				"Post",
				Vector3.new(0.9, 2.7, 0.9),
				base + Vector3.new(cx * 2.4, 7.6, cz * 2.4),
				theme.TowerStoneDark
			)
		end
	end
	local glow = theme.TowerGlow
	for _, dir in { Vector3.new(0, 0, 1), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0) } do
		local size = if dir.X ~= 0 then Vector3.new(0.2, 1.7, 2.6) else Vector3.new(2.6, 1.7, 0.2)
		box(model, "Window", size, base + Vector3.new(0, 7.6, 0) + dir * 2.52, glow, NEON)
	end
	-- Gouden lijstje boven het raam aan de voorkant (richting de tegenstander).
	box(model, "WindowTrim", Vector3.new(3.0, 0.25, 0.3), base + Vector3.new(0, 8.6, forward * 2.55), theme.TowerAccent)
	-- Dak en bolletje.
	roof(model, base, 9.2, 8.6, team, theme)
	ball(model, "Finial", 1.5, base + Vector3.new(0, 11.0, 0), theme.TowerAccent)
	ball(model, "FinialTip", 0.7, base + Vector3.new(0, 11.8, 0), theme.TowerAccent)

	local extra = theme.TowerExtra
	if extra == "market" then
		for _, cx in { -1, 1 } do
			lantern(model, base + Vector3.new(cx * 3.6, 7.4, forward * 3.6), 1.2, LANTERN_RED)
		end
	elseif extra == "dojo" then
		-- Touw met papieren slingers rond de zuil.
		vcyl(model, "Rope", 4.6, 0.4, base + Vector3.new(0, 3.9, 0), ROPE)
		for i = -1, 1 do
			block(
				model,
				"Shide",
				Vector3.new(0.5, 1.0, 0.12),
				CFrame.new(base + Vector3.new(i * 1.1, 3.2, forward * 2.3)) * CFrame.Angles(0, 0, 0.2 * i),
				PAPER
			)
		end
	elseif extra == "volcano" then
		-- Gloeiende scheuren in de zuil.
		block(
			model,
			"Crack",
			Vector3.new(0.18, 2.2, 0.18),
			CFrame.new(base + Vector3.new(0.6, 3.6, forward * 2.05)) * CFrame.Angles(0, 0, 0.35),
			theme.TowerGlow,
			NEON
		)
		block(
			model,
			"Crack",
			Vector3.new(0.18, 1.4, 0.18),
			CFrame.new(base + Vector3.new(-0.7, 4.0, forward * 2.05)) * CFrame.Angles(0, 0, -0.5),
			theme.TowerGlow,
			NEON
		)
	elseif extra == "neon" then
		vcyl(model, "NeonRing", 4.5, 0.15, base + Vector3.new(0, 3.0, 0), theme.TowerAccent, NEON)
	end

	if wantsLights(theme) then
		local core = box(model, "LightCore", Vector3.new(1, 1, 1), base + Vector3.new(0, 7.6, 0), glow)
		core.Transparency = 1
		ArenaParts.light(core, glow, 14, 1.4)
	end
end

---------------------------------------------------------------------------
-- Koningstoren: pagode
---------------------------------------------------------------------------

-- Eén verdieping: muren, houten stijlen op de hoeken en een rij stijlen aan de voorkant.
local function floorLevel(model: Model, base: Vector3, y: number, w: number, h: number, theme: Theme, name: string)
	box(model, name, Vector3.new(w, h, w), base + Vector3.new(0, y + h / 2, 0), theme.TowerStone)
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			box(
				model,
				"Pillar",
				Vector3.new(0.8, h + 0.1, 0.8),
				base + Vector3.new(cx * (w / 2 - 0.2), y + h / 2, cz * (w / 2 - 0.2)),
				theme.TowerWood
			)
		end
	end
	-- Houten balk boven de muren.
	box(model, "Beam", Vector3.new(w + 0.2, 0.4, w + 0.2), base + Vector3.new(0, y + h - 0.2, 0), theme.TowerWood)
end

local function buildKingTower(model: Model, base: Vector3, team: Color3, forward: number, theme: Theme)
	plinth(model, base, 13.0, 1.2, team, theme)
	-- Stenen terras met een trapje aan de voorkant.
	box(model, "Terrace", Vector3.new(11.6, 1.4, 11.6), base + Vector3.new(0, 1.9, 0), theme.TowerStoneMid)
	box(model, "Stairs", Vector3.new(3.6, 0.7, 1.2), base + Vector3.new(0, 1.55, forward * 6.3), theme.TowerStoneMid)

	-- Onderste verdieping (de "Body") met een rode poort aan de voorkant.
	floorLevel(model, base, 2.6, 9.4, 3.2, theme, "Body")
	box(model, "Door", Vector3.new(2.8, 2.4, 0.3), base + Vector3.new(0, 3.8, forward * 4.75), theme.TowerWood)
	box(model, "DoorTrim", Vector3.new(3.4, 0.35, 0.35), base + Vector3.new(0, 5.1, forward * 4.8), theme.TowerAccent)
	-- Vaandels in de teamkleur naast de deur.
	for _, cx in { -1, 1 } do
		box(model, "Banner", Vector3.new(1.6, 2.6, 0.2), base + Vector3.new(cx * 3.0, 4.2, forward * 4.8), team)
		box(
			model,
			"BannerTrim",
			Vector3.new(1.8, 0.3, 0.25),
			base + Vector3.new(cx * 3.0, 5.5, forward * 4.82),
			theme.TowerAccent
		)
	end
	roof(model, base, 6.2, 12.6, team, theme)

	-- Tweede verdieping.
	floorLevel(model, base, 7.1, 7.0, 2.0, theme, "Floor2")
	roof(model, base, 9.5, 9.6, team, theme)

	-- Bovenste verdieping met het raam van de koning. De luikjes ("Lid") gaan open als hij wakker wordt.
	floorLevel(model, base, 10.4, 4.8, 1.8, theme, "Floor3")
	local windowCenter = base + Vector3.new(0, 11.3, forward * 2.42)
	box(model, "Eye", Vector3.new(2.6, 1.3, 0.2), windowCenter, theme.TowerGlow, NEON)
	box(model, "Lid", Vector3.new(2.8, 1.45, 0.25), windowCenter + Vector3.new(0, 0, forward * 0.08), theme.TowerWood)
	box(
		model,
		"LidLine",
		Vector3.new(0.12, 1.45, 0.3),
		windowCenter + Vector3.new(0, 0, forward * 0.12),
		theme.TowerAccent
	)
	roof(model, base, 12.5, 7.0, team, theme)

	-- Gouden spits met ringen.
	vcyl(model, "Spire", 0.5, 2.6, base + Vector3.new(0, 14.6, 0), theme.TowerAccent)
	for i = 0, 2 do
		vcyl(model, "SpireRing", 1.3 - i * 0.25, 0.22, base + Vector3.new(0, 13.9 + i * 0.6, 0), theme.TowerAccent)
	end
	ball(model, "SpireTop", 0.9, base + Vector3.new(0, 16.0, 0), theme.TowerAccent)

	local extra = theme.TowerExtra
	if extra == "dojo" then
		-- Dik touw met papieren slingers boven de poort (zoals bij een tempel).
		ArenaParts.hcyl(
			model,
			"Rope",
			0.55,
			base + Vector3.new(-4.6, 5.6, forward * 4.95),
			base + Vector3.new(4.6, 5.6, forward * 4.95),
			ROPE
		)
		for i = -2, 2 do
			block(
				model,
				"Shide",
				Vector3.new(0.5, 1.1, 0.12),
				CFrame.new(base + Vector3.new(i * 1.8, 4.8, forward * 5.0)) * CFrame.Angles(0, 0, 0.15 * i),
				PAPER
			)
		end
	elseif extra == "market" then
		for _, cx in { -1, 1 } do
			for _, cz in { -1, 1 } do
				lantern(model, base + Vector3.new(cx * 5.6, 4.6, cz * 5.6), 1.4, LANTERN_RED)
			end
		end
	elseif extra == "volcano" then
		for _, cx in { -1, 1 } do
			block(
				model,
				"Crack",
				Vector3.new(0.2, 2.4, 0.2),
				CFrame.new(base + Vector3.new(cx * 2.0, 4.0, forward * 4.75)) * CFrame.Angles(0, 0, cx * 0.4),
				theme.TowerGlow,
				NEON
			)
		end
		-- Lava-schalen naast de trap.
		for _, cx in { -1, 1 } do
			local p = base + Vector3.new(cx * 4.6, 2.9, forward * 5.0)
			vcyl(model, "Brazier", 1.6, 0.9, p, theme.TowerStoneDark)
			ball(model, "BrazierFire", 1.2, p + Vector3.new(0, 0.55, 0), theme.TowerGlow, NEON)
		end
	elseif extra == "neon" then
		-- Neon-band rond het terras.
		box(model, "NeonBand", Vector3.new(11.7, 0.16, 11.7), base + Vector3.new(0, 2.45, 0), theme.TowerAccent, NEON)
	elseif extra == "gold" then
		-- Gouden zuilen op het terras.
		for _, cx in { -1, 1 } do
			for _, cz in { -1, 1 } do
				local p = base + Vector3.new(cx * 5.3, 0, cz * 5.3)
				vcyl(model, "Column", 0.9, 2.4, p + Vector3.new(0, 3.8, 0), theme.TowerStone)
				ball(model, "ColumnOrb", 1.0, p + Vector3.new(0, 5.4, 0), theme.TowerAccent)
			end
		end
	elseif extra == "sakura" then
		-- Klein kersenboompje naast de poort.
		for _, cx in { -1, 1 } do
			local p = base + Vector3.new(cx * 5.0, 2.6, forward * 4.6)
			vcyl(model, "Trunk", 0.5, 1.8, p + Vector3.new(0, 0.9, 0), Color3.fromRGB(110, 70, 60))
			blob(model, "Blossom", Vector3.new(2.2, 1.6, 2.2), CFrame.new(p + Vector3.new(0, 2.2, 0)), PINK)
		end
	end

	if wantsLights(theme) then
		local core = box(model, "LightCore", Vector3.new(1, 1, 1), base + Vector3.new(0, 11.3, 0), theme.TowerGlow)
		core.Transparency = 1
		ArenaParts.light(core, theme.TowerGlow, 18, 1.6)
	end
end

-- Bouwt één toren op zijn plek (nog niet geschaald; dat doet ArenaBuilder).
function ArenaTowers.build(model: Model, origin: Vector3, spot: ArenaLayout.TowerSpot, theme: Theme)
	local team = GameConfig.TeamColors[spot.Side]
	local base = ArenaLayout.toWorld(origin, spot.X, spot.Y)
	-- "Voorkant" van de toren: richting de tegenstander.
	local forward = if spot.Side == 1 then -1 else 1
	if spot.IsKing then
		buildKingTower(model, base, team, forward, theme)
	else
		buildSideTower(model, base, team, forward, theme)
	end
end

-- Hoopje puin met een omgevallen vlaggetje, in de steenkleur van de arena.
function ArenaTowers.buildRubble(
	model: Model,
	groundPosition: Vector3,
	radius: number,
	side: number,
	theme: Theme
): BasePart
	vcyl(
		model,
		"Scorch",
		radius * 2.4,
		0.15,
		groundPosition + Vector3.new(0, 0.08, 0),
		shade(theme.TowerStoneDark, -0.3)
	)
	local rubble =
		vcyl(model, "Rubble", radius * 1.8, 1.2, groundPosition + Vector3.new(0, 0.6, 0), theme.TowerStoneDark)
	local random = Random.new()
	for i = 1, 7 do
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(0.5, radius)
		local size = random:NextNumber(1.2, 2.4)
		block(
			model,
			"Rock",
			Vector3.new(size, size * 0.8, size),
			CFrame.new(groundPosition + Vector3.new(math.cos(angle) * distance, 1.3, math.sin(angle) * distance))
				* CFrame.Angles(random:NextNumber(0, 3), random:NextNumber(0, 3), 0),
			if i % 2 == 0 then theme.TowerStone else theme.TowerStoneMid
		)
	end
	-- Een afgebroken stuk dak in de teamkleur.
	local team = GameConfig.TeamColors[side]
	block(
		model,
		"FallenRoof",
		Vector3.new(3.2, 0.5, 3.2),
		CFrame.new(groundPosition + Vector3.new(0.8, 1.5, 0.6)) * CFrame.Angles(0.35, 0.6, 0.25),
		team
	)
	ArenaParts.make({
		Name = "FallenPole",
		Size = Vector3.new(4, 0.3, 0.3),
		CFrame = CFrame.new(groundPosition + Vector3.new(-0.5, 1.6, -0.8)) * CFrame.Angles(0, 0.6, math.rad(20)),
		Color = theme.TowerWood,
		Shape = Enum.PartType.Cylinder,
		Parent = model,
	})
	return rubble
end

return ArenaTowers
