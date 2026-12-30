--!strict
-- The three times of day (docs/STYLE_GUIDE.md) and how long each lasts. Shared.Logic.DayCycle mixes them.
-- Never a dark night: people must always be able to read the street.

local rgb = Color3.fromRGB

-- Class -> property -> value. "Lighting" is the service, the rest are the effects inside it.
export type Look = { [string]: { [string]: number | Color3 } }
export type Beat = { look: Look, hold: number, change: number }

local Morning: Look = {
	Lighting = {
		ClockTime = 9.6,
		Brightness = 2.05,
		Ambient = rgb(114, 119, 140),
		OutdoorAmbient = rgb(128, 137, 162),
		ColorShift_Top = rgb(30, 18, 0),
		ColorShift_Bottom = rgb(0, 0, 0),
		ExposureCompensation = 0.02,
	},
	Atmosphere = {
		Density = 0.25,
		Offset = 0,
		Color = rgb(196, 222, 250),
		Decay = rgb(120, 176, 240),
		Glare = 0,
		Haze = 0.35,
	},
	BloomEffect = { Intensity = 0.05, Size = 18, Threshold = 2 },
	SunRaysEffect = { Intensity = 0.03, Spread = 0.65 },
	ColorCorrectionEffect = { Saturation = 0.05, Contrast = 0.07, Brightness = 0.01, TintColor = rgb(255, 253, 248) },
}

-- Clear sunny day: warm light, blue shadows, a clean blue sky, colours a touch fuller than on the sheet.
local Afternoon: Look = {
	Lighting = {
		ClockTime = 13.6,
		Brightness = 2.15,
		Ambient = rgb(112, 116, 136),
		OutdoorAmbient = rgb(128, 136, 160),
		ColorShift_Top = rgb(26, 16, 0),
		ColorShift_Bottom = rgb(0, 0, 0),
		ExposureCompensation = 0.02,
	},
	Atmosphere = {
		Density = 0.25,
		Offset = 0,
		Color = rgb(196, 222, 250),
		Decay = rgb(120, 176, 240),
		Glare = 0,
		Haze = 0.35,
	},
	BloomEffect = { Intensity = 0.05, Size = 18, Threshold = 2 },
	SunRaysEffect = { Intensity = 0.03, Spread = 0.65 },
	ColorCorrectionEffect = { Saturation = 0.05, Contrast = 0.07, Brightness = 0.01, TintColor = rgb(255, 252, 246) },
}

-- A low warm sun just above the hills; at 17.8 it is gone.
local Dusk: Look = {
	Lighting = {
		ClockTime = 17.62,
		Brightness = 1.8,
		Ambient = rgb(128, 112, 142),
		OutdoorAmbient = rgb(142, 124, 156),
		ColorShift_Top = rgb(60, 24, 0),
		ColorShift_Bottom = rgb(112, 98, 136),
		ExposureCompensation = 0.05,
	},
	Atmosphere = {
		Density = 0.26,
		Offset = 0.1,
		Color = rgb(255, 186, 170),
		Decay = rgb(150, 120, 205),
		Glare = 0,
		Haze = 1.1,
	},
	-- Lower threshold: windows and lamps glow.
	BloomEffect = { Intensity = 0.3, Size = 22, Threshold = 1.3 },
	SunRaysEffect = { Intensity = 0.08, Spread = 0.8 },
	ColorCorrectionEffect = {
		Saturation = 0.02,
		Contrast = 0.07,
		Brightness = 0.02,
		TintColor = rgb(255, 240, 232),
	},
}

-- What a shower changes in any of the three (Shared.Logic.Weather): grey, flat and hazy, but still light.
local Rain: Look = {
	Lighting = {
		Brightness = 1.5,
		ColorShift_Top = rgb(206, 214, 226),
		OutdoorAmbient = rgb(128, 132, 140),
	},
	Atmosphere = {
		Density = 0.42,
		Color = rgb(204, 212, 208),
		Decay = rgb(150, 162, 158),
		Glare = 0,
		Haze = 2.6,
	},
	SunRaysEffect = { Intensity = 0 },
	ColorCorrectionEffect = { Saturation = -0.22, TintColor = rgb(244, 250, 242) },
}

local TimeOfDay = {
	Morning = Morning,
	Afternoon = Afternoon,
	Dusk = Dusk,
	RAIN = Rain,
	-- Share of the sky under cloud in a full shower.
	RAIN_COVER = 0.92,
	-- `hold`: seconds a time of day stands still; `change`: seconds it then takes to become the next one.
	BEATS = {
		{ look = Morning, hold = 300, change = 75 },
		{ look = Afternoon, hold = 420, change = 75 },
		{ look = Dusk, hold = 300, change = 60 },
	} :: { Beat },
	-- Lamps come on over the first pair of clock hours and go off over the second.
	LAMPS_ON = { 16.9, 17.5 },
	LAMPS_OFF = { 6.2, 7.2 },
	-- Neon shows brighter and yellower than this.
	WINDOW = rgb(140, 108, 82),
	LAMP = rgb(255, 232, 170),
	-- Street lamps near the camera that get a cone of light, and how many of those really light the ground.
	CONES = 24,
	LIGHTS = 10,
	CONES_TOUCH = 12,
	LIGHTS_TOUCH = 3,
	LAMP_RANGE = 260,
}

return TimeOfDay
