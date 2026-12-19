--!strict
-- Tests for where the job cast stands (Shared.Logic.CastLayout).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local CastLayout = require(ReplicatedStorage.Shared.Logic.CastLayout)

	t.test("crew line up beside the customer without touching", function()
		local points = CastLayout.positions(Vector3.zero, Vector3.new(0, 0, -10), 3)
		expect.equal(#points, 4)
		expect.equal(points[1], Vector3.zero)
		for i = 1, #points do
			for j = i + 1, #points do
				expect.truthy((points[i] - points[j]).Magnitude >= 4.2)
			end
			-- All on the line through the customer, across the facing direction.
			expect.equal(points[i].Z, 0)
		end
	end)

	t.test("clearance is negative inside a box and grows outside it", function()
		local box, size = CFrame.new(0, 0, 0), Vector3.new(10, 8, 20)
		expect.truthy(CastLayout.clearance({ Vector3.zero }, box, size) < 0)
		expect.truthy(
			math.abs(CastLayout.clearance({ Vector3.new(10, 0, 0) }, box, size) - (5 - CastLayout.RADIUS)) < 1e-6
		)
	end)

	t.test("a clear cast stays put; one under the truck moves to the far side of the pad", function()
		-- A 24 x 40 pad with a truck parked lengthwise on its west half.
		local pad = CFrame.new(292, 1, -400)
		local truckCFrame, truckSize = CFrame.new(287, 5, -398), Vector3.new(9, 10, 20)
		local away = Vector3.new(300, 1, -400)
		expect.equal(CastLayout.clearSpot(away, pad, 8, 3, truckCFrame, truckSize), away)

		local under = Vector3.new(292, 1, -408)
		local moved = CastLayout.clearSpot(under, pad, 8, 3, truckCFrame, truckSize)
		expect.truthy(moved ~= under)
		local best = CastLayout.clearance(CastLayout.positions(moved, pad.Position, 3), truckCFrame, truckSize)
		local before = CastLayout.clearance(CastLayout.positions(under, pad.Position, 3), truckCFrame, truckSize)
		expect.truthy(best > before)
		expect.truthy(moved.X > 292)
	end)
end
