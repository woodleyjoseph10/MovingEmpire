--!strict
-- Applies the game's lighting look (docs/STYLE_GUIDE.md: late-afternoon sun, lifted blue-grey
-- shadows, soft bloom and haze) at server start. Lighting replicates to every client, so this
-- one place sets it; the values live in source instead of only in the place file.

local Lighting = game:GetService("Lighting")

local LightingSystem = {}

function LightingSystem.init()
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(78, 82, 98)
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 148, 170)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 236, 210)
	Lighting.ColorShift_Bottom = Color3.fromRGB(60, 70, 95)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.ExposureCompensation = 0.1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(205, 225, 255)
	atmosphere.Decay = Color3.fromRGB(110, 120, 150)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Parent = Lighting
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 1.4

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	sunRays.Parent = Lighting
	sunRays.Intensity = 0.06
	sunRays.Spread = 0.6

	-- Slightly richer colour so the pastel world and brand colours pop.
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	grade.Parent = Lighting
	grade.Saturation = 0.12
	grade.Contrast = 0.06
	grade.Brightness = 0.01
	grade.TintColor = Color3.fromRGB(255, 251, 245)

	-- Depth of field blurs distant HUD-relevant detail on small screens; keep it off.
	local depth = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if depth then
		depth.Enabled = false
	end
end

return LightingSystem
