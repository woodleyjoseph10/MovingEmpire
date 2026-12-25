--!strict
-- Sounds that happen now and then: a church bell, a horn far off, a bicycle bell. One at a time and quiet, over the
-- beds of SoundscapeController. Not positional, like those: only the neighbourhood you are in decides what you hear.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AirController = require(script.Parent.AirController)
local Areas = require(ReplicatedStorage.Shared.Logic.Areas)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

export type Event = "ChurchBell" | "CarHorn" | "BicycleBell"

local VOLUME = 0.3
local EVENTS: { Event } = { "ChurchBell", "CarHorn", "BicycleBell" }
local ASSETS: { [Event]: string } = {
	ChurchBell = Sounds.ChurchBell,
	CarHorn = Sounds.CarHorn,
	BicycleBell = Sounds.BicycleBell,
}
-- Shares in the middle of the city add up to this; where they add up to less, some turns stay silent.
local TURN = 4

local SoundEventController = {}

-- What to play at a place, or nothing. `roll`: 0 to 1.
function SoundEventController.pick(x: number, z: number, rain: number, roll: number): Event?
	local city = Areas.near(CityLife.CITY, x, z, CityLife.AREA_FADE)
	local shares: { [Event]: number } = {
		ChurchBell = city,
		CarHorn = 2 * city,
		-- Nobody cycles in the rain or between the factories.
		BicycleBell = if rain > 0 then 0 else math.max(city, Areas.suburb(x, z)),
	}
	local left = roll * TURN
	for _, event in EVENTS do
		left -= shares[event]
		if left < 0 then
			return event
		end
	end
	return nil
end

function SoundEventController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local random = Random.new()
	local sounds: { [Event]: Sfx.Player } = {}
	while true do
		task.wait(random:NextNumber(CityLife.EVENT_GAP[1], CityLife.EVENT_GAP[2]))
		local camera = Workspace.CurrentCamera
		if camera == nil or AirController.covered() then
			continue
		end
		local eye = camera.CFrame.Position
		local event =
			SoundEventController.pick(eye.X, eye.Z, Weather.rain(Workspace:GetServerTimeNow()), random:NextNumber())
		if event then
			local sound = sounds[event] or Sfx.create(event, ASSETS[event], VOLUME)
			sounds[event] = sound
			Sfx.setLevel(sound, random:NextNumber(0.3, 0.8))
			Sfx.play(sound)
		end
	end
end

return SoundEventController
