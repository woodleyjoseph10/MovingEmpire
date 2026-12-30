--!strict
-- Tests for TruckGhostController.crosses: is the truck between the camera and the character?

local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TruckGhostController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TruckGhostController)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local at = CFrame.new(100, 5, 50) * CFrame.Angles(0, math.pi / 2, 0)
	local size = Vector3.new(8, 10, 20) -- 20 along the world's X

	local function crosses(a: Vector3, b: Vector3): boolean
		return TruckGhostController.crosses(at, size, a, b)
	end

	t.test("in the way, or with the camera inside", function()
		expect.truthy(crosses(Vector3.new(100, 5, 30), Vector3.new(100, 5, 70)))
		expect.truthy(crosses(Vector3.new(100, 5, 50), Vector3.new(120, 5, 50)))
	end)

	t.test("beside it, above it or behind the character", function()
		expect.falsy(crosses(Vector3.new(80, 5, 60), Vector3.new(120, 5, 60)))
		expect.falsy(crosses(Vector3.new(100, 12, 30), Vector3.new(100, 12, 70)))
		expect.falsy(crosses(Vector3.new(100, 5, 80), Vector3.new(100, 5, 60)))
	end)
end
