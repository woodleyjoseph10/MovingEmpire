--!strict
-- Tests for ServerScriptService.Server.Logic.Zones: point-in-box checks.
local ServerScriptService = game:GetService("ServerScriptService")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Zones = require(ServerScriptService.Server.Logic.Zones)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local box = CFrame.new(100, 0, 50)
	local size = Vector3.new(20, 10, 40)

	t.test("centre is inside", function()
		expect.truthy(Zones.contains(box, size, Vector3.new(100, 0, 50)))
	end)

	t.test("edge is inside", function()
		expect.truthy(Zones.contains(box, size, Vector3.new(110, 0, 70)))
	end)

	t.test("outside on one axis", function()
		expect.falsy(Zones.contains(box, size, Vector3.new(111, 0, 50)))
	end)

	t.test("margin grows the box", function()
		expect.truthy(Zones.contains(box, size, Vector3.new(111, 0, 50), 2))
	end)

	-- Rotation is respected: a 90-degree turn swaps the X and Z extents.
	t.test("rotated box", function()
		local rotated = box * CFrame.Angles(0, math.rad(90), 0)
		expect.truthy(Zones.contains(rotated, size, Vector3.new(119, 0, 50)))
		expect.falsy(Zones.contains(rotated, size, Vector3.new(100, 0, 65)))
	end)
end
