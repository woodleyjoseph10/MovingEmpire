--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Handling.
-- Contract: boxes are held at full speed; medium and large pieces are slow by hand and nearly
-- full speed on the tool they name, only when the company owns that tool.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local function def(id: string): Furniture.FurnitureDefinition
	local definition = Furniture.get(id)
	assert(definition, `furniture {id}`)
	return definition
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("boxes ignore tools", function()
		local hold = Handling.hold(def("CardboardBox"), { Dolly = true, HandTruck = true })
		expect.equal(hold.tool, nil)
		expect.equal(hold.speedFactor, 1)
	end)

	t.test("big pieces are slow by hand", function()
		expect.equal(Handling.hold(def("Sofa"), {}).speedFactor, Handling.HAND_SPEED.Large)
		expect.equal(Handling.hold(def("Dresser"), {}).speedFactor, Handling.HAND_SPEED.Medium)
		expect.truthy(Handling.HAND_SPEED.Large < Handling.HAND_SPEED.Medium)
	end)

	t.test("the right tool speeds them up; the wrong one does not", function()
		local sofa = Handling.hold(def("Sofa"), { Dolly = true })
		expect.equal(sofa.tool, "Dolly")
		expect.equal(sofa.speedFactor, Handling.TOOL_SPEED)
		local fridge = Handling.hold(def("Refrigerator"), { Dolly = true })
		expect.equal(fridge.tool, nil)
		expect.equal(fridge.speedFactor, Handling.HAND_SPEED.Large)
		expect.equal(Handling.hold(def("Refrigerator"), { HandTruck = true }).tool, "HandTruck")
		expect.equal(Handling.hold(def("Sofa"), { Dolly = false }).tool, nil)
	end)

	-- Light pieces (chairs, nightstands) have no tool; boxes never do; large pieces always do.
	t.test("tools are known, and every piece sits in front of the carrier", function()
		for _, definition in Furniture.DEFINITIONS do
			local tool = definition.tool
			expect.truthy(tool == nil or tool == "Dolly" or tool == "HandTruck")
			if definition.size == "Small" then
				expect.equal(tool, nil)
			elseif definition.size == "Large" then
				expect.truthy(tool ~= nil)
			end
			local hold = Handling.hold(definition, {})
			expect.truthy(hold.offset.Position.Z < 0)
		end
	end)

	-- An R15 arm reaches about 1.7 studs from the shoulder to the palm, and its wrist bends 30 degrees: fingers that
	-- point straight up never arrive (0.81 on the hand truck does; both measured in a running game).
	t.test("both hands reach every piece, by hand and with its tool", function()
		for _, definition in Furniture.DEFINITIONS do
			for _, owned in { {}, { Dolly = true, HandTruck = true } } :: { { [string]: boolean } } do
				local hold = Handling.hold(definition, owned)
				local waist = CFrame.new(0, -0.6, 0) * CFrame.Angles(-math.rad(hold.lean), 0, 0)
				for side, palm in { [-1] = hold.left, [1] = hold.right } do
					local shoulder = waist * Vector3.new(side, 1.15, 0)
					expect.truthy(((hold.offset * palm).Position - shoulder).Magnitude < 2.1)
					expect.truthy((hold.offset * palm).UpVector.Y > -0.85)
					if hold.tool ~= "HandTruck" then
						local inside = palm.Position:Abs() - definition.dimensions / 2
						expect.truthy(math.max(inside.X, inside.Y, inside.Z) < 0.16)
					end
				end
			end
		end
	end)

	t.test("a held item comes to rest exactly in its place", function()
		for _, size in { "Small", "Medium", "Large" } :: { Furniture.Size } do
			expect.equal(Handling.sway(size, false, 40, 0, 5), CFrame.new())
			-- Lifted from below, never from above.
			expect.truthy(Handling.sway(size, false, 0, 0, 0).Y < -1)
		end
	end)

	t.test("heavy pieces lift slower and sway more; rolled ones stay on their wheels", function()
		local function most(size: Furniture.Size, rolled: boolean): number
			local highest = 0
			for walked = 0, 20, 0.1 do
				highest = math.max(highest, math.abs(Handling.sway(size, rolled, walked, 1, 5).Y))
			end
			return highest
		end
		expect.truthy(most("Large", false) > most("Medium", false) and most("Medium", false) > most("Small", false))
		expect.truthy(most("Large", false) < 0.25 and most("Large", true) < 0.03)
		expect.truthy(Handling.sway("Large", false, 0, 0, 0.3).Y < Handling.sway("Small", false, 0, 0, 0.3).Y)
	end)
end
