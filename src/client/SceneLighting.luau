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
	pcall(function()
		Lighting.ClockTime = 14.5
		Lighting.GeographicLatitude = 30
		Lighting.Brightness = 2.6
		Lighting.Ambient = Color3.fromRGB(95, 90, 115)
		Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 170)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 215)
		Lighting.EnvironmentDiffuseScale = 0.6
		Lighting.EnvironmentSpecularScale = 0.2
		Lighting.ShadowSoftness = 0.35
		Lighting.GlobalShadows = true
		Lighting.ExposureCompensation = 0.1
	end)

	-- Andere kleurfilters uit de place uitzetten, zodat ze niet dubbel werken.
	local ours = { BrainrotColor = true, BrainrotBloom = true }
	for _, child in Lighting:GetChildren() do
		local isFilter = child:IsA("ColorCorrectionEffect") or child:IsA("BloomEffect")
		if isFilter and child:IsA("PostEffect") and not ours[child.Name] then
			child.Enabled = false
		end
	end

	local color = ensure("ColorCorrectionEffect", "BrainrotColor") :: ColorCorrectionEffect
	color.Saturation = 0.28
	color.Contrast = 0.08
	color.Brightness = 0.02
	color.TintColor = Color3.fromRGB(255, 251, 242)
	color.Enabled = true

	local bloom = ensure("BloomEffect", "BrainrotBloom") :: BloomEffect
	bloom.Intensity = 0.6
	bloom.Size = 22
	bloom.Threshold = 1.4
	bloom.Enabled = true

	local sunRays = ensure("SunRaysEffect", "BrainrotSunRays") :: SunRaysEffect
	sunRays.Intensity = 0.03
	sunRays.Spread = 0.6

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or ensure("Atmosphere", "BrainrotAtmosphere")
	local a = atmosphere :: Atmosphere
	a.Density = 0.15
	a.Offset = 0.25
	a.Color = Color3.fromRGB(205, 230, 255)
	a.Decay = Color3.fromRGB(130, 180, 240)
	a.Glare = 0
	a.Haze = 0.6
end

return SceneLighting
