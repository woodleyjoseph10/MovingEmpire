--!strict
-- Tests for the falling leaves (StarterPlayerScripts.Client.Controllers.AmbientController).
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Controller = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.AmbientController)

	t.test("a leaf only falls, and lies still on the ground until it is gone", function()
		local from, ground = Vector3.new(10, 14, -5), 0.1
		local life = Controller.leafLife(from, ground)
		local before = math.huge
		for age = 0, life, 0.1 do
			local y = Controller.leafAt(from, ground, 2, age).Y
			expect.truthy(y <= before and y >= ground)
			before = y
		end
		expect.truthy(before - ground < 0.001)
		expect.equal(Controller.leafAt(from, ground, 2, life), Controller.leafAt(from, ground, 2, life - 1))
	end)
end
