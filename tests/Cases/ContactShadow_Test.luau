--!strict
-- Tests for which pieces get a soft shadow (StarterPlayerScripts.Client.Controllers.ContactShadowController).
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Controller = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ContactShadowController)

	t.test("a shadow only under items at rest", function()
		local cases: { [string]: boolean } =
			{ AtProperty = true, Dropped = true, Delivered = true, Carried = false, Loaded = false }
		for state, expected in cases do
			expect.equal(Controller.itemHasShadow(state), expected)
		end
		expect.equal(Controller.itemHasShadow(nil), false)
	end)

	t.test("no shadow under rugs, floors and furniture a job has replaced", function()
		local part = Instance.new("Part")
		part.Name, part.Size = "ME_Sofa", Vector3.new(7, 3, 3)
		expect.equal(Controller.decorHasShadow(part), true)
		part.Transparency = 1
		expect.equal(Controller.decorHasShadow(part), false)
		part.Transparency, part.Name = 0, "ME_Rug"
		expect.equal(Controller.decorHasShadow(part), false)
		part.Name, part.Size = "ME_Cedar2_Ground", Vector3.new(30, 12, 24)
		expect.equal(Controller.decorHasShadow(part), false)
	end)
end
