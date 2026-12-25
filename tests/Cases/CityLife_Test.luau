--!strict
-- Tests for the wind, the showers, the neighbourhoods and the pigeons (docs/CITY_LIFE.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Areas = require(ReplicatedStorage.Shared.Logic.Areas)
local Breeze = require(ReplicatedStorage.Shared.Logic.Breeze)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local Footsteps = require(ReplicatedStorage.Shared.Logic.Footsteps)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

	t.test("the wind stays between a breeze and full strength", function()
		for seconds = 0, 600, 0.5 do
			for _, rain in { 0, 1 } do
				local strength = Breeze.strength(seconds, rain)
				expect.truthy(strength > 0.2 and strength <= 1)
			end
		end
	end)

	t.test("a plant leans no further than its kind allows, and its foot stays put", function()
		local rest = CFrame.new(10, 8, -4) * CFrame.Angles(0, 1, 0)
		local foot = Vector3.new(10, 0, -4)
		for kind, plant in CityLife.KINDS do
			for seconds = 0, 30, 0.25 do
				local lean = Breeze.lean(kind, seconds, 1, 1)
				expect.truthy(lean.Magnitude <= math.rad(plant.lean) * 1.1 and lean.Y == 0)
				local now = Breeze.turn(rest, foot, lean)
				local moved = now * rest:PointToObjectSpace(foot)
				expect.truthy((moved - foot).Magnitude < 1e-3)
			end
		end
	end)

	t.test("grass bends away from whoever walks through it, and only within reach", function()
		local foot = Vector3.new(0, 0, 0)
		local push = Breeze.push("Grass", foot, 1, Vector3.new(-1, 3, 0), 1.5)
		expect.truthy(push.X > 0 and push.Y == 0)
		-- Its top moves the way it is pushed.
		expect.truthy(Breeze.turn(CFrame.new(0, 1, 0), foot, push).Position.X > 0)
		expect.equal(Breeze.push("Grass", foot, 1, Vector3.new(-3, 3, 0), 1.5), Vector3.zero)
		-- Right on top of it: no direction, but no error either.
		expect.truthy(Breeze.push("Grass", foot, 1, foot, 1.5).Magnitude > 0)
	end)

	t.test("a shower comes and goes without a jump, and it is mostly dry", function()
		local before, wet = Weather.rain(0), 0
		expect.equal(before, 0)
		for seconds = 0, CityLife.SHOWER_EVERY * 2, 0.5 do
			local rain = Weather.rain(seconds)
			expect.truthy(rain >= 0 and rain <= 1 and math.abs(rain - before) < 0.05)
			wet += if rain > 0 then 0.5 else 0
			before = rain
		end
		expect.truthy(wet > 0 and wet < CityLife.SHOWER_EVERY * 2 * 0.2)
	end)

	t.test("rain falls at every time of day in the end", function()
		local looks: { [TimeOfDay.Look]: boolean } = {}
		for shower = 1, 40 do
			looks[DayCycle.at(shower * CityLife.SHOWER_EVERY - CityLife.SHOWER / 2)] = true
		end
		for _, beat in TimeOfDay.BEATS do
			expect.truthy(looks[beat.look])
		end
	end)

	t.test("a dry look is left alone, a wet one is greyer and keeps the clock", function()
		for _, beat in TimeOfDay.BEATS do
			expect.equal(Weather.look(beat.look, 0), beat.look)
			local wet = Weather.look(beat.look, 1)
			expect.equal(wet.Lighting.ClockTime, beat.look.Lighting.ClockTime)
			expect.equal(wet.Lighting.Brightness, TimeOfDay.RAIN.Lighting.Brightness)
			expect.truthy(beat.look.Lighting.Brightness ~= wet.Lighting.Brightness)
		end
		for class, properties in TimeOfDay.RAIN do
			for property, value in properties do
				expect.equal(typeof(TimeOfDay.Afternoon[class][property]), typeof(value))
			end
		end
	end)

	t.test("work sites sound like their district and homes like the suburb", function()
		for _, home in CityLayout.HOMES do
			expect.truthy(Areas.suburb(home.center.X, home.center.Y) > 0.5)
		end
		for _, site in CityLayout.SITES do
			local rects = if site.district == "Industrial" then CityLife.INDUSTRY else CityLife.CITY
			expect.truthy(Areas.near(rects, site.center.X, site.center.Y, CityLife.AREA_FADE) > 0.4)
		end
	end)

	t.test("sound: rain hushes the birds, dusk brings crickets, a roof keeps the street out", function()
		local Soundscape = require(controllers.SoundscapeController)
		local day = Soundscape.levels(0, -300, 0, false, 0.5, false)
		local wet = Soundscape.levels(0, -300, 1, false, 0.5, false)
		local dusk = Soundscape.levels(0, -300, 0, true, 0.5, false)
		local inside = Soundscape.levels(0, -300, 0, false, 0.5, true)
		expect.truthy(day.Suburb == 1 and day.Rain == 0 and day.Crickets == 0 and day.City == 0)
		expect.truthy(wet.Suburb < day.Suburb and wet.Rain == 1)
		expect.truthy(dusk.Crickets == 1 and dusk.Suburb < day.Suburb)
		expect.truthy(inside.Suburb < day.Suburb)
	end)

	t.test("children play by day, when it is dry, and only near the playground", function()
		local levels = require(controllers.SoundscapeController).levels
		expect.equal(levels(47, -410, 0, false, 0.5, false).Children, 1)
		expect.equal(levels(47, -410, 1, false, 0.5, false).Children, 0)
		expect.equal(levels(47, -410, 0, true, 0.5, false).Children, 0)
		expect.equal(levels(-300, -300, 0, false, 0.5, false).Children, 0)
	end)

	t.test("bells and horns sound in the city, bicycles also near homes, and factories stay out of it", function()
		local pick = require(controllers.SoundEventController).pick
		local function heard(x: number, z: number, rain: number): { [string]: number }
			local count: { [string]: number } = {}
			for roll = 0, 999 do
				local event = pick(x, z, rain, roll / 1000) or "None"
				count[event] = (count[event] or 0) + 1
			end
			return count
		end
		local city, wet = heard(250, 500, 0), heard(250, 500, 1)
		expect.truthy(city.ChurchBell > 0 and city.CarHorn > city.ChurchBell and city.BicycleBell > 0)
		expect.truthy(wet.BicycleBell == nil and wet.CarHorn > 0)
		local home = heard(0, -300, 0)
		expect.truthy(home.ChurchBell == nil and home.CarHorn == nil)
		expect.truthy(home.BicycleBell > 0 and home.None > home.BicycleBell)
		expect.equal(heard(-450, 300, 0).None, 1000)
	end)

	t.test("a slow device loses decoration step by step and gets it back slowly", function()
		local Life = require(controllers.LifeController)
		-- One stutter changes nothing, two bad windows in a row do.
		local share, calm = Life.after(1, 5, 20)
		expect.equal(share, 1)
		expect.equal((Life.after(share, (select(2, Life.after(share, calm, 60))), 20)), 1)
		share, calm = Life.after(share, calm, 20)
		expect.truthy(share == 0.5 and calm == 0)
		expect.equal((Life.after(0.25, -1, 5)), 0.25)
		expect.equal((Life.after(0.5, 9, 30)), 0.5)
		expect.equal((Life.after(0.5, 0, 60)), 0.5)
		share, calm = 0.5, 0
		-- A device that runs steadily at 35 gets everything back.
		for _ = 1, 10 do
			share, calm = Life.after(share, calm, 35)
		end
		expect.equal(share, 1)
		expect.truthy(Life.cap(1) >= 1)
	end)

	t.test("a pigeon stands on its place, and flies up and away from it", function()
		local Pigeon = require(controllers.PigeonController)
		local home = CFrame.new(5, 1, 5)
		expect.truthy((Pigeon.pose(home, 2, 0, 9).Position - home.Position).Magnitude < 0.01)
		local before = home.Position.Y
		for flown = 0.5, 3, 0.25 do
			local body = Pigeon.pose(home, 2, flown, 9)
			expect.truthy(body.Position.Y > before)
			before = body.Position.Y
		end
		expect.truthy(Pigeon.nearest(Vector3.new(250, 5, 290)) ~= nil)
		expect.equal(Pigeon.nearest(Vector3.new(-600, 5, -600)), nil)
	end)

	t.test("people hurry in the rain and stroll when it is dry", function()
		local pace = require(controllers.PedestrianController).pace
		expect.equal(pace(0), 1)
		expect.truthy(math.abs(pace(1) - CityLife.HURRY) < 1e-6)
		local before = 1
		for wet = 0, 1, 0.1 do
			expect.truthy(pace(wet) >= before)
			before = pace(wet)
		end
	end)

	t.test("a dog looks at whoever is in front of it, both ways and no further than it can", function()
		local gaze = require(controllers.DogController).gaze
		local dog = CFrame.new(3, 0, 3) * CFrame.Angles(0, 0.7, 0)
		local left = gaze(dog, dog * Vector3.new(-4, 2, -5))
		local right = gaze(dog, dog * Vector3.new(4, 2, -5))
		expect.truthy(left > 0 and right < 0)
		-- It turns towards the player, not away.
		local nose = (dog * CFrame.Angles(0, left, 0)).LookVector
		expect.truthy(nose:Dot((dog * Vector3.new(-4, 0, -5) - dog.Position).Unit) > 0.99)
		expect.truthy(math.abs(gaze(dog, dog * Vector3.new(9, 2, -0.1))) <= 1.1)
		expect.equal(gaze(dog, dog * Vector3.new(2, 2, 5)), 0)
		expect.equal(gaze(dog, dog * Vector3.new(0, 2, -CityLife.DOG_NOTICE - 1)), 0)
	end)

	t.test("a fast truck stirs up leaves when it is dry and spray in the rain", function()
		local TruckAir = require(controllers.TruckAirController)
		for _, rain in { 0, 0.5, 1 } do
			local leaves, spray = TruckAir.rates(CityLife.WAKE_SPEED - 1, rain, 24)
			expect.truthy(leaves == 0 and spray == 0)
			for speed = CityLife.WAKE_SPEED, 120, 6 do
				leaves, spray = TruckAir.rates(speed, rain, 24)
				expect.truthy((leaves > 0) == (rain == 0) and (spray > 0) == (rain > 0))
				expect.truthy(leaves <= 24 and spray <= 24)
			end
		end
		-- A truck that has not streamed in fully is no error.
		local bare = Instance.new("Model")
		expect.equal(TruckAir.wake(bare), nil)
		bare:Destroy()
	end)

	t.test("moths circle about one lamp in four, the same ones each time", function()
		local chosen = require(controllers.AirController).chosen
		local count = 0
		for x = 0, 19 do
			for z = 0, 9 do
				local lamp = Vector3.new(x * 42 - 400, 16, z * 57 - 300)
				expect.equal(chosen(lamp, 4), chosen(lamp, 4))
				count += if chosen(lamp, 4) then 1 else 0
			end
		end
		expect.truthy(count >= 40 and count <= 66)
	end)

	t.test("steps are soft on grass, bright on wood and wetter on hard ground", function()
		local grass, grassLoud = Footsteps.tone(Enum.Material.Grass, 0)
		local stone, stoneLoud = Footsteps.tone(Enum.Material.Concrete, 0)
		expect.truthy(grass < stone and grassLoud < stoneLoud)
		expect.truthy(Footsteps.tone(Enum.Material.WoodPlanks, 0) > stone)
		expect.truthy(select(2, Footsteps.tone(Enum.Material.Concrete, 1)) > stoneLoud)
		for _, material in Enum.Material:GetEnumItems() do
			for _, rain in { 0, 1 } do
				local speed, share = Footsteps.tone(material, rain)
				expect.truthy(speed >= 0.8 and speed <= 1.25 and share >= 0.5 and share <= 1.2)
			end
		end
		local speed, share = Footsteps.tone(Enum.Material.Neon, 1)
		expect.truthy(speed == 1 and share == 1)
	end)

	t.test("walkers greet who is near and in front of them", function()
		local sees = require(controllers.PedestrianController).sees
		expect.truthy(sees(CFrame.new(0, 3, 0), Vector3.new(0, 3, -8)))
		expect.falsy(sees(CFrame.new(0, 3, 0), Vector3.new(0, 3, 8)))
		expect.falsy(sees(CFrame.new(0, 3, 0), Vector3.new(0, 3, -30)))
	end)
end
