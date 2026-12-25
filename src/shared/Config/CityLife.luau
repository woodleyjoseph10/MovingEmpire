--!strict
-- What makes the M8 city feel alive besides people and cars (docs/CITY_LIFE.md): wind, air effects, sound beds and
-- pigeons. All of it is client-side. The caps are per client; LifeController lowers them on a device that struggles.

export type Kind = "Tree" | "Shrub" | "Grass" | "Float"
export type Rect = { x1: number, z1: number, x2: number, z2: number }
export type Preset = "Smoke" | "Grill" | "Steam" | "Spray" | "Fire" | "Moths"
-- `at` is in the space of the piece; `every`: one in so many of these pieces has it.
export type Spot = { at: Vector3, preset: Preset, range: number, every: number }

local function rect(x1: number, z1: number, x2: number, z2: number): Rect
	return { x1 = x1, z1 = z1, x2 = x2, z2 = z2 }
end

local CityLife = {
	-- Where the wind blows to; the falling leaves of AmbientController drift the same way.
	WIND = Vector3.new(0.91, 0, 0.41),
	-- Studs per second at full strength, for clouds and smoke.
	WIND_SPEED = 12,

	-- `lean`: degrees at full wind. `push`: degrees when someone walks into it. `beat`: radians per second.
	KINDS = {
		Tree = { lean = 1.3, push = 0, beat = 1.1, range = 150 },
		Shrub = { lean = 2, push = 12, beat = 1.7, range = 60 },
		Grass = { lean = 6, push = 38, beat = 2.4, range = 70 },
		Float = { lean = 2.2, push = 0, beat = 0.9, range = 130 },
	} :: { [Kind]: { lean: number, push: number, beat: number, range: number } },
	PLANTS = {
		ME_Birch = "Tree",
		ME_Blossom = "Tree",
		ME_Cypress = "Tree",
		ME_Elm = "Tree",
		ME_Maple = "Tree",
		ME_Oak = "Tree",
		ME_Pine = "Tree",
		ME_Willow = "Tree",
		ME_Boxwood = "Shrub",
		ME_Hydrangea = "Shrub",
		ME_GrassTuft = "Grass",
		ME_Reeds = "Grass",
		ME_WildFlowers = "Grass",
		ME_LilyPads = "Float",
		ME_RowBoat = "Float",
		ME_RowBoat_Paint = "Float",
	} :: { [string]: Kind },
	MOVING = 48,
	MOVING_TOUCH = 18,

	SPOTS = {
		ME_ToolWorks = {
			{ at = Vector3.new(19, 27.2, -11.2), preset = "Smoke", range = 420, every = 1 },
			{ at = Vector3.new(10, 19.1, -11.2), preset = "Smoke", range = 420, every = 1 },
		},
		ME_GlassWorks = {
			{ at = Vector3.new(12.3, 22.3, -3.4), preset = "Smoke", range = 420, every = 1 },
			{ at = Vector3.new(-10, 16.4, -6.1), preset = "Smoke", range = 420, every = 1 },
		},
		-- Four of its eight jets.
		ME_CityFountain = {
			{ at = Vector3.new(8, -5.2, 3), preset = "Spray", range = 140, every = 1 },
			{ at = Vector3.new(-8, -5.2, -3), preset = "Spray", range = 140, every = 1 },
			{ at = Vector3.new(3, -5.2, -8), preset = "Spray", range = 140, every = 1 },
			{ at = Vector3.new(-3, -5.2, 8), preset = "Spray", range = 140, every = 1 },
		},
		ME_Grill = { { at = Vector3.new(0, 1.9, 0.3), preset = "Grill", range = 110, every = 3 } },
		ME_FirePit = { { at = Vector3.new(0, -0.6, 0), preset = "Fire", range = 110, every = 1 } },
		-- Round every fourth street lamp.
		ME_StreetLamp_Glow = { { at = Vector3.new(0, -0.8, 0), preset = "Moths", range = 80, every = 4 } },
		ME_Manhole = { { at = Vector3.new(0, 0.1, 0), preset = "Steam", range = 120, every = 5 } },
	} :: { [string]: { Spot } },
	EMITTERS = 8,
	EMITTERS_TOUCH = 4,
	-- Raindrops per second. A phone draws at most 100 per emitter.
	RAIN_RATE = 260,
	RAIN_RATE_TOUCH = 90,

	-- Neighbourhoods by sound; everywhere else is quiet suburb.
	CITY = { rect(290, -440, 730, 60), rect(20, 60, 730, 1000) },
	INDUSTRY = { rect(-780, 80, -120, 510) },
	WATER = { rect(-100, -790, 68, -692), rect(-78, -432, -24, -396), rect(240, 285, 260, 305) },
	PLAYGROUND = { rect(20, -428, 80, -396) },
	-- Studs over which one neighbourhood's sound turns into the next, and how far water and children carry.
	AREA_FADE = 90,
	WATER_FADE = 55,
	PLAYGROUND_FADE = 70,
	-- Seconds between two chances of a bell or a horn, least and most.
	EVENT_GAP = { 12, 35 },

	-- Open ground where pigeons land: x, z and its height.
	PIGEONS = {
		{ 250, 268, 0.9 },
		{ 250, 322, 0.9 },
		{ 215, 680, 0.9 },
		{ 285, 760, 0.9 },
		{ 215, 840, 0.9 },
		{ 330, -64, 0.9 },
		{ 410, -64, 0.9 },
		{ 0, -380, 0.1 },
	} :: { { number } },
	FLOCK = 7,
	FLOCK_TOUCH = 4,
	-- People and trucks this near scare them; they come back when nobody is within PIGEON_CALM.
	PIGEON_SCARE = 13,
	PIGEON_TRUCK = 26,
	PIGEON_CALM = 45,

	-- A shower of SHOWER seconds in every SHOWER_EVERY; it does not divide the day, so it moves through the day.
	SHOWER_EVERY = 1100,
	SHOWER = 150,
	SHOWER_FADE = 25,
	-- How much faster people walk in the rain.
	HURRY = 1.35,

	-- Studs from which a dog looks at you.
	DOG_NOTICE = 14,

	-- A truck stirs up leaves or spray from this speed; particles per second at most.
	WAKE_SPEED = 18,
	WAKE_RATE = 24,
	WAKE_RATE_TOUCH = 10,
}

return CityLife
