--!strict
-- Zonnig, kleurrijk cartoon-licht voor het gevecht.
-- Draait alleen op jouw scherm (client) en past de Lighting-instellingen van de place aan:
-- warm zonlicht, zachte schaduwen, wat extra kleur en een lichte gloed rond neon-onderdelen.
-- Wil je het licht liever in Studio instellen? Haal dan de regel `SceneLighting.apply()` weg uit Main.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local ArenaThemes = require(script.Parent.ArenaThemes)

local SceneLighting = {}

-- Zoekt een effect van deze soort in Lighting of maakt er een.
local function ensure(className: string, name: string): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

function SceneLighting.apply()
	-- Warm zonlicht schuin van linksboven, met donkerdere schaduwkant: dat geeft diepte.
	-- Geen overbelichting: liever rijke kleuren dan alles fel en vaal.
	pcall(function()
		Lighting.ClockTime = 15.2
		Lighting.GeographicLatitude = 38
		Lighting.Brightness = 2.2
		Lighting.Ambient = Color3.fromRGB(62, 58, 78)
		Lighting.OutdoorAmbient = Color3.fromRGB(105, 100, 125)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 225, 185)
		Lighting.ColorShift_Bottom = Color3.fromRGB(40, 30, 60)
		Lighting.EnvironmentDiffuseScale = 0.45
		Lighting.EnvironmentSpecularScale = 0.25
		-- Geen echte schaduwen: die verschijnen en verdwijnen als Roblox de grafische kwaliteit automatisch
		-- aanpast (dan "springt" het beeld). We tekenen zelf zachte ronde schaduwen onder torens en troepen,
		-- zoals in het genre. Zo ziet het er op elke kwaliteit hetzelfde uit.
		Lighting.ShadowSoftness = 1
		Lighting.GlobalShadows = false
		Lighting.ExposureCompensation = -0.25
	end)
	-- "Future" geeft de mooiste schaduwen en licht. Roblox staat niet altijd toe dat een script dit
	-- verandert; zet het dan in Studio: Explorer > Lighting > Technology = Future.
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	-- Andere kleurfilters uit de place uitzetten, zodat ze niet dubbel werken.
	local ours = { BrainrotColor = true, BrainrotBloom = true, BrainrotFlash = true }
	for _, child in Lighting:GetChildren() do
		local isFilter = child:IsA("ColorCorrectionEffect") or child:IsA("BloomEffect")
		if isFilter and child:IsA("PostEffect") and not ours[child.Name] then
			child.Enabled = false
		end
	end

	local color = ensure("ColorCorrectionEffect", "BrainrotColor") :: ColorCorrectionEffect
	color.Saturation = 0.12
	color.Contrast = 0.16
	color.Brightness = -0.02
	color.TintColor = Color3.fromRGB(255, 246, 232)
	color.Enabled = true

	-- Alleen echt felle dingen (neon-effecten) gloeien op; de rest blijft scherp.
	-- Gloed en zonnestralen staan uit: Roblox zet ze zelf aan en uit bij hogere of lagere kwaliteit.
	local bloom = ensure("BloomEffect", "BrainrotBloom") :: BloomEffect
	bloom.Enabled = false
	local sunRays = ensure("SunRaysEffect", "BrainrotSunRays") :: SunRaysEffect
	sunRays.Enabled = false
	for _, child in Lighting:GetChildren() do
		if
			child:IsA("SunRaysEffect")
			or child:IsA("DepthOfFieldEffect")
			or child:IsA("BlurEffect") and child.Name ~= "BattleBlur"
		then
			(child :: PostEffect).Enabled = false
		end
	end

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or ensure("Atmosphere", "BrainrotAtmosphere")
	local a = atmosphere :: Atmosphere
	a.Density = 0.05
	a.Offset = 0
	a.Color = Color3.fromRGB(170, 190, 220)
	a.Decay = Color3.fromRGB(90, 110, 150)
	a.Glare = 0
	a.Haze = 0
end

-- Zet de zon zo goed mogelijk in de richting `target` door tijd en breedtegraad te zoeken (Roblox heeft geen
-- eigenschap voor de zonrichting zelf). Het resultaat wordt onthouden.
local sunCache: { [string]: { number } } = {}
local function aimSun(target: Vector3)
	local key = tostring(target)
	local cached = sunCache[key]
	if cached then
		Lighting.GeographicLatitude = cached[1]
		Lighting.ClockTime = cached[2]
		return
	end
	local want = target.Unit
	local oldLatitude, oldTime = Lighting.GeographicLatitude, Lighting.ClockTime
	local best, bestLatitude, bestTime = -2, oldLatitude, oldTime
	for latitude = -66, 66, 6 do
		Lighting.GeographicLatitude = latitude
		for clock = 6, 18, 0.25 do
			Lighting.ClockTime = clock
			local score = Lighting:GetSunDirection():Dot(want)
			if score > best then
				best, bestLatitude, bestTime = score, latitude, clock
			end
		end
	end
	if best < 0.8 then
		-- Meer dan ~35 graden ernaast: dan liever de oude stand houden.
		bestLatitude, bestTime = oldLatitude, oldTime
	end
	sunCache[key] = { bestLatitude, bestTime }
	Lighting.GeographicLatitude = bestLatitude
	Lighting.ClockTime = bestTime
end

-- Licht voor een gebakken arena (BakedArena): het licht zit al in de plaatjes, dus Roblox moet ze zo neutraal
-- mogelijk laten zien. Bijna alles komt uit Ambient (even sterk van alle kanten); een zwakke zon uit dezelfde
-- hoek als in Blender geeft de troepen nog wat vorm. Geen nevel: die zou de kleuren vaal maken, want de camera
-- hangt ver weg.
local function applyBaked()
	local settings = GameConfig.BakedArena.Lighting
	pcall(function()
		Lighting.GlobalShadows = false
		Lighting.Ambient = settings.Ambient
		Lighting.OutdoorAmbient = settings.Ambient
		Lighting.Brightness = settings.SunBrightness
		Lighting.ColorShift_Top = settings.SunColor
		Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
		Lighting.EnvironmentDiffuseScale = 0
		Lighting.EnvironmentSpecularScale = 0
		Lighting.ExposureCompensation = settings.Exposure
		aimSun(settings.SunDirection)
	end)
	local color = Lighting:FindFirstChild("BrainrotColor")
	if color and color:IsA("ColorCorrectionEffect") then
		color.TintColor = Color3.new(1, 1, 1)
		color.Saturation = settings.Saturation
		color.Contrast = settings.Contrast
		color.Brightness = 0
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = 0
		atmosphere.Haze = 0
	end
	-- Tonemapper (zomer 2025): "Retro" laat kleuren het dichtst bij het plaatje. Bestaat het effect (nog) niet,
	-- dan gebeurt er gewoon niets.
	pcall(function()
		local grading = ensure("ColorGradingEffect", "BakedGrading") :: any
		grading.TonemapperPreset = (Enum :: any).TonemapperPreset[settings.Tonemapper]
		grading.Enabled = true
	end)
end

local function stopBaked()
	local grading = Lighting:FindFirstChild("BakedGrading")
	if grading then
		pcall(function()
			(grading :: any).Enabled = false
		end)
	end
	pcall(function()
		Lighting.EnvironmentDiffuseScale = 0.45
		Lighting.EnvironmentSpecularScale = 0.25
		Lighting.ColorShift_Bottom = Color3.fromRGB(40, 30, 60)
		Lighting.GeographicLatitude = 38
	end)
	local color = Lighting:FindFirstChild("BrainrotColor")
	if color and color:IsA("ColorCorrectionEffect") then
		color.Brightness = -0.02
	end
end

-- Past het licht aan op de sfeer van een arena (zie ArenaThemes): tijd van de dag, helderheid, kleurfilter en
-- nevel. Zonder `mood` gaat alles terug naar het zonnige standaardlicht.
-- `baked` = true voor een gebakken arena (BakedArena): dan wint het neutrale licht daarvoor.
function SceneLighting.setMood(mood: ArenaThemes.Mood?, baked: boolean?)
	if baked then
		applyBaked()
		return
	end
	stopBaked()
	local m = mood or ArenaThemes.Default
	pcall(function()
		Lighting.ClockTime = m.ClockTime
		Lighting.Brightness = m.Brightness
		Lighting.Ambient = m.Ambient
		Lighting.OutdoorAmbient = m.OutdoorAmbient
		Lighting.ColorShift_Top = m.ColorShiftTop
		Lighting.ExposureCompensation = m.Exposure
	end)
	local color = Lighting:FindFirstChild("BrainrotColor")
	if color and color:IsA("ColorCorrectionEffect") then
		color.TintColor = m.Tint
		color.Saturation = m.Saturation
		color.Contrast = m.Contrast
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Color = m.AtmosphereColor
		atmosphere.Decay = m.AtmosphereDecay
		atmosphere.Density = m.AtmosphereDensity
		atmosphere.Haze = m.Haze
	end
end

return SceneLighting
