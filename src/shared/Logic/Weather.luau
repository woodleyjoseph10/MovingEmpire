--!strict
-- Short, light showers from the server clock alone, like the time of day: every player gets wet at the same moment and
-- nothing is sent.

local CityLife = require(script.Parent.Parent.Config.CityLife)
local DayCycle = require(script.Parent.DayCycle)
local TimeOfDay = require(script.Parent.Parent.Config.TimeOfDay)

local Weather = {}

-- 0 is dry, 1 the full shower.
function Weather.rain(seconds: number): number
	-- The shower ends the period, so a fresh clock starts dry.
	local into = seconds % CityLife.SHOWER_EVERY - (CityLife.SHOWER_EVERY - CityLife.SHOWER)
	return math.clamp(math.min(into, CityLife.SHOWER - into) / CityLife.SHOWER_FADE, 0, 1)
end

-- The same look under rain clouds; a dry look comes back as the same table.
function Weather.look(look: TimeOfDay.Look, rain: number): TimeOfDay.Look
	if rain == 0 then
		return look
	end
	local wet: TimeOfDay.Look = {}
	for class, properties in look do
		wet[class] = table.clone(properties)
		for property, value in TimeOfDay.RAIN[class] or {} do
			wet[class][property] = value
		end
	end
	return DayCycle.blend(look, wet, rain)
end

return Weather
