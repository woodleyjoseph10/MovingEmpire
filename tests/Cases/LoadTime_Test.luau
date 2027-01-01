--!strict
-- Tests for Shared.Logic.LoadTime and Schemas.LoadReport.
-- Contract: a client names a kind of device and nothing else; the time is the server's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LoadTime = require(ReplicatedStorage.Shared.Logic.LoadTime)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("kinds of devices", function()
		expect.equal(LoadTime.device(false, true, false, Vector2.new(844, 390)), "Phone")
		expect.equal(LoadTime.device(false, true, false, Vector2.new(390, 844)), "Phone")
		expect.equal(LoadTime.device(false, true, false, Vector2.new(1180, 820)), "Tablet")
		expect.equal(LoadTime.device(false, false, true, Vector2.new(874, 430)), "Computer")
		-- A laptop with a touch screen.
		expect.equal(LoadTime.device(false, true, true, Vector2.new(1920, 1080)), "Computer")
		expect.equal(LoadTime.device(true, false, false, Vector2.new(1920, 1080)), "Console")
	end)

	t.test("groups and the number that is sent", function()
		local groups = {}
		for index, seconds in { 0, 4.9, 5, 19.9, 20, 30, 59.9, 60, 900 } do
			groups[index] = LoadTime.group(seconds)
		end
		expect.deepEqual(
			groups,
			{ "0-5 s", "0-5 s", "5-10 s", "10-20 s", "20-30 s", "30-60 s", "30-60 s", "60+ s", "60+ s" }
		)
		expect.equal(LoadTime.value(12.34), 12.3)
		expect.equal(LoadTime.value(900), 120)
	end)

	t.test("a report names a kind of device only", function()
		for device in LoadTime.DEVICES do
			expect.truthy(Schemas.LoadReport({ device = device }).ok)
		end
		expect.falsy(Schemas.LoadReport({ device = "Unknown" }).ok)
		expect.falsy(Schemas.LoadReport({ device = 1 }).ok)
		expect.falsy(Schemas.LoadReport({}).ok)
		expect.falsy(Schemas.LoadReport({ device = "Phone", seconds = 1 }).ok)
		expect.falsy(Schemas.LoadReport(nil).ok)
	end)
end
