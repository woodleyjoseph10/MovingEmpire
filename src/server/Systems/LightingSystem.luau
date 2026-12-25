--!strict
-- Applies the game's lighting look at server start: the settings that never change, and the afternoon look
-- (Shared.Config.TimeOfDay) for a map without the time of day. Lighting replicates to every client; each client then
-- moves the time of day itself (DayController), so the server sends nothing for it.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)

local LightingSystem = {}

-- The painted sky: a blue gradient with round clouds. Haze covers it at dusk and in rain.
local SKY = {
	SkyboxFt = "rbxassetid://107921245653603",
	SkyboxBk = "rbxassetid://107921245653603",
	SkyboxLf = "rbxassetid://101359217056937",
	SkyboxRt = "rbxassetid://101359217056937",
	SkyboxUp = "rbxassetid://137407555373094",
	SkyboxDn = "rbxassetid://108395851699026",
	StarCount = 0,
	SunAngularSize = 11,
}

function LightingSystem.init()
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	for key, value in SKY :: { [string]: any } do
		(sky :: any)[key] = value
	end
	sky.Parent = Lighting
	-- LightingStyle (Realistic) and PrioritizeLightingQuality (off) are saved in the place: a running game may not write them,
	-- and the error would stop the whole server from starting. tools/city/BuildCityRoads.luau sets them.
	Lighting.GeographicLatitude = -28 -- the sun lights the depot and shop fronts
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.15
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	DayCycle.apply(TimeOfDay.Afternoon)

	-- Depth of field blurs distant HUD-relevant detail on small screens; keep it off.
	local depth = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if depth then
		depth.Enabled = false
	end
end

return LightingSystem
