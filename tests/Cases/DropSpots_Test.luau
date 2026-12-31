--!strict
-- Tests for ServerScriptService.Server.Logic.DropSpots: where the movers put things down.
local ServerScriptService = game:GetService("ServerScriptService")

local DropSpots = require(ServerScriptService.Server.Logic.DropSpots)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	-- A home: the street is at -Z, the lawn starts at -12, the truck stands on the street with its back at x = -10.
	local size = Vector3.new(60, 16, 90)
	local behind = Vector3.new(-10, 0, -30)
	local spots = DropSpots.order(size, 2, behind, -12, 45)

	t.test("starts on the lawn, close to the truck", function()
		expect.truthy(spots[1].Z - 2 >= -12)
		expect.truthy((spots[1] - behind).Magnitude < 25)
	end)

	t.test("the street comes last", function()
		expect.truthy(spots[#spots].Z - 2 < -12)
	end)

	t.test("leaves the back of a truck on the lawn free", function()
		local parked = Vector3.new(0, 0, 10)
		local first = DropSpots.order(size, 2, parked, -12, 45)[1]
		local away = (first - parked).Magnitude
		expect.truthy(away >= 7 and away < 11)
	end)
end
