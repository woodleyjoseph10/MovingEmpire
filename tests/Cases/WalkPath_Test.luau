--!strict
-- Tests for Shared.Logic.WalkPath: a steady walk along points, ending at the last one, and stopping short of it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local WalkPath = require(ReplicatedStorage.Shared.Logic.WalkPath)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local corner = { Vector3.zero, Vector3.new(10, 0, 0), Vector3.new(10, 0, 5) }

	t.test("walks round the corner and stays at the end", function()
		expect.equal(WalkPath.length(corner), 15)
		expect.truthy(math.abs(WalkPath.at(corner, 4).Position.X - 4) < 0.001)
		expect.truthy(math.abs(WalkPath.at(corner, 4).LookVector.X - 1) < 0.001)
		expect.truthy(math.abs(WalkPath.at(corner, 12).Position.Z - 2) < 0.001)
		expect.truthy(math.abs(WalkPath.at(corner, 99).Position.Z - 5) < 0.001)
		expect.truthy(math.abs(WalkPath.at(corner, 99).LookVector.Z - 1) < 0.001)
	end)

	t.test("stops short, never before the start", function()
		expect.truthy(math.abs(WalkPath.length(WalkPath.shorten(corner, 2)) - 13) < 0.001)
		expect.truthy(math.abs(WalkPath.length(WalkPath.shorten(corner, 7)) - 8) < 0.001)
		expect.equal(WalkPath.length(WalkPath.shorten(corner, 50)), 0)
	end)
end
