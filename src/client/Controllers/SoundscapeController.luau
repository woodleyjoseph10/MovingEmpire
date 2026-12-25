--!strict
-- The background sound of where you are: loops for suburb, city, industry, water, leaves, crickets, rain and the
-- playground that fade into each other. Not positional: each loop's volume comes from the camera's place, which is cheap and never jumps.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AirController = require(script.Parent.AirController)
local Areas = require(ReplicatedStorage.Shared.Logic.Areas)
local Breeze = require(ReplicatedStorage.Shared.Logic.Breeze)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

export type Bed = "Suburb" | "City" | "Industry" | "Water" | "Leaves" | "Crickets" | "Rain" | "Children"
type Playing = { sound: Sfx.Player, level: number, on: boolean }

local INTERVAL = 0.1
-- Seconds for a full fade.
local FADE = 2.5
-- What is left of the street indoors.
local INDOORS = 0.35

local BEDS: { [Bed]: { asset: string, volume: number } } = {
	Suburb = { asset = Sounds.Ambience, volume = 0.25 },
	City = { asset = Sounds.City, volume = 0.22 },
	Industry = { asset = Sounds.Industry, volume = 0.14 },
	Water = { asset = Sounds.Water, volume = 0.3 },
	Leaves = { asset = Sounds.Leaves, volume = 0.16 },
	Crickets = { asset = Sounds.Crickets, volume = 0.16 },
	Rain = { asset = Sounds.Rain, volume = 0.4 },
	Children = { asset = Sounds.Children, volume = 0.8 },
}

local SoundscapeController = {}

-- How loud each bed is at a place, 0 to 1.
function SoundscapeController.levels(
	x: number,
	z: number,
	rain: number,
	dusk: boolean,
	wind: number,
	indoors: boolean
): { [Bed]: number }
	local suburb = Areas.suburb(x, z)
	local inside = if indoors then INDOORS else 1
	-- Birds go quiet in the evening and in the rain.
	local birds = (if dusk then 0.25 else 1) * (1 - 0.7 * rain)
	return {
		Suburb = suburb * birds * inside,
		City = Areas.near(CityLife.CITY, x, z, CityLife.AREA_FADE) * inside,
		Industry = Areas.near(CityLife.INDUSTRY, x, z, CityLife.AREA_FADE) * inside,
		Water = Areas.near(CityLife.WATER, x, z, CityLife.WATER_FADE) * inside,
		Leaves = suburb * wind * inside,
		Crickets = if dusk then suburb * (1 - rain) * inside else 0,
		Rain = rain * (if indoors then 0.6 else 1),
		Children = if dusk
			then 0
			else Areas.near(CityLife.PLAYGROUND, x, z, CityLife.PLAYGROUND_FADE) * (1 - rain) * inside,
	}
end

function SoundscapeController.start()
	local playing: { [Bed]: Playing } = {}
	local function bed(name: Bed): Playing
		local new: Playing =
			{ sound = Sfx.create(name, BEDS[name].asset, BEDS[name].volume, true), level = 0, on = false }
		Sfx.setLevel(new.sound, 0)
		playing[name] = new
		return new
	end
	-- The old map has the suburb bed alone.
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		local suburb = bed("Suburb")
		Sfx.setLevel(suburb.sound, 1)
		Sfx.play(suburb.sound)
		return
	end
	while true do
		local camera = Workspace.CurrentCamera
		if camera then
			local now, eye = Workspace:GetServerTimeNow(), camera.CFrame.Position
			local rain, dusk = Weather.rain(now), Lighting:GetAttribute("LampsOn") == true
			local levels = SoundscapeController.levels(
				eye.X,
				eye.Z,
				rain,
				dusk,
				Breeze.strength(now, rain),
				AirController.covered()
			)
			for name, target in levels do
				-- A loop is loaded the first time you come near its place.
				local loop = playing[name] or (if target > 0 then bed(name) else nil)
				if loop == nil then
					continue
				end
				local most = INTERVAL / FADE
				loop.level += math.clamp(target - loop.level, -most, most)
				if loop.level > 0 and not loop.on then
					Sfx.play(loop.sound)
				elseif loop.level == 0 and loop.on then
					Sfx.stop(loop.sound)
				end
				loop.on = loop.level > 0
				Sfx.setLevel(loop.sound, loop.level)
			end
		end
		task.wait(INTERVAL)
	end
end

return SoundscapeController
