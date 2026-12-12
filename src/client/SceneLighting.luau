--!strict
-- Zonnig, kleurrijk cartoon-licht voor het gevecht.
-- Draait alleen op jouw scherm (client) en past de Lighting-instellingen van de place aan:
-- warm zonlicht, zachte schaduwen, wat extra kleur en een lichte gloed rond neon-onderdelen.
-- Wil je het licht liever in Studio instellen? Haal dan de regel `SceneLighting.apply()` weg uit Main.

local Lighting = game:GetService("Lighting")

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

-- Past het licht aan op de sfeer van een arena (zie ArenaThemes): tijd van de dag, helderheid, kleurfilter en
-- nevel. Zonder `mood` gaat alles terug naar het zonnige standaardlicht.
function SceneLighting.setMood(mood: ArenaThemes.Mood?)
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
