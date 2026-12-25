--!strict
-- Tests for the time of day (Shared.Config.TimeOfDay, Shared.Logic.DayCycle, DayController.kindOf).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local DayCycle = require(ReplicatedStorage.Shared.Logic.DayCycle)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("the three times of day follow each other and start again", function()
		local start = 0
		for _, beat in TimeOfDay.BEATS do
			for _, lap in { 0, 1, 1e6 } do
				expect.equal(DayCycle.at(lap * DayCycle.LENGTH + start + 1), beat.look)
			end
			start += beat.hold + beat.change
		end
		expect.equal(start, DayCycle.LENGTH)
	end)

	t.test("every look sets the same properties", function()
		for _, beat in TimeOfDay.BEATS do
			for class, properties in TimeOfDay.Afternoon do
				for property, value in properties do
					expect.equal(typeof(beat.look[class][property]), typeof(value))
				end
			end
		end
	end)

	t.test("nothing jumps, and the clock only runs forward", function()
		local before = DayCycle.at(0)
		for seconds = 0.1, DayCycle.LENGTH, 0.1 do
			local look = DayCycle.at(seconds)
			if look ~= before then
				local hours = ((look.Lighting.ClockTime :: number) - (before.Lighting.ClockTime :: number)) % 24
				expect.truthy(hours < 0.05)
				local bright = (look.Lighting.Brightness :: number) - (before.Lighting.Brightness :: number)
				expect.truthy(math.abs(bright) < 0.02)
			end
			before = look
		end
	end)

	t.test("lamps are off by day, on at dusk and stay on through the short night", function()
		local function lampsOf(look: TimeOfDay.Look): number
			return DayCycle.lamps(look.Lighting.ClockTime :: number)
		end
		expect.equal(lampsOf(TimeOfDay.Morning), 0)
		expect.equal(lampsOf(TimeOfDay.Afternoon), 0)
		expect.equal(lampsOf(TimeOfDay.Dusk), 1)
		for _, clock in { 18, 23.9, 0, 5 } do
			expect.equal(DayCycle.lamps(clock), 1)
		end
		expect.equal(DayCycle.lamps(12), 0)
	end)

	t.test("only windows and lamp heads light up", function()
		local Controller = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DayController)
		expect.equal(Controller.kindOf("ME_Cedar2_Exterior_Glass"), "Glass")
		expect.equal(Controller.kindOf("ME_Bakery_Lit"), "Lit")
		expect.equal(Controller.kindOf("ME_StreetLamp_Glow"), "Lamp")
		expect.equal(Controller.kindOf("ME_StreetLamp"), nil)
		expect.equal(Controller.kindOf("ME_GlassWorks"), nil)
	end)

	t.test("glass stays clear for a camera inside the home only", function()
		local Controller = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.DayController)
		local glass = Instance.new("Part")
		glass.Size, glass.CFrame = Vector3.new(20, 5, 30), CFrame.new(100, 6, 0) * CFrame.Angles(0, math.pi / 2, 0)
		expect.truthy(Controller.within(glass, Vector3.new(114, 10, 9)))
		expect.falsy(Controller.within(glass, Vector3.new(114, 10, 11)))
		expect.falsy(Controller.within(glass, Vector3.new(100, 14, 0)))
		glass:Destroy()
	end)
end
