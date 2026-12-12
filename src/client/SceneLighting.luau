--!strict
-- Zonnig, kleurrijk cartoon-licht voor het gevecht.
-- Draait alleen op jouw scherm (client) en past de Lighting-instellingen van de place aan:
-- warm zonlicht, zachte schaduwen, wat extra kleur en een lichte gloed rond neon-onderdelen.
-- Wil je het licht liever in Studio instellen? Haal dan de regel `SceneLighting.apply()` weg uit Main.

local Lighting = game:GetService("Lighting")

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
		Lighting.ShadowSoftness = 0.15
		Lighting.GlobalShadows = true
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
	local bloom = ensure("BloomEffect", "BrainrotBloom") :: BloomEffect
	bloom.Intensity = 0.3
	bloom.Size = 18
	bloom.Threshold = 2.2
	bloom.Enabled = true

	local sunRays = ensure("SunRaysEffect", "BrainrotSunRays") :: SunRaysEffect
	sunRays.Intensity = 0.01
	sunRays.Spread = 0.4

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or ensure("Atmosphere", "BrainrotAtmosphere")
	local a = atmosphere :: Atmosphere
	a.Density = 0.05
	a.Offset = 0
	a.Color = Color3.fromRGB(170, 190, 220)
	a.Decay = Color3.fromRGB(90, 110, 150)
	a.Glare = 0
	a.Haze = 0
end

return SceneLighting
