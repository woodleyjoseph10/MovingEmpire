--!strict
-- Tests for the client's pure objective text (StarterPlayerScripts.Client.UI.Objective).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Types = require(ReplicatedStorage.Shared.Types)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Objective = require(StarterPlayer.StarterPlayerScripts.Client.UI.Objective)

	local function view(state: Types.ContractState, loaded: number): Types.ContractView
		return {
			id = "c",
			title = "Starter Move",
			templateId = "StarterMove",
			state = state,
			payout = 300,
			xp = 25,
			grossPay = 300,
			bonusPay = 0,
			wages = 0,
			total = 3,
			collected = loaded,
			loaded = loaded,
			delivered = 0,
			carrying = false,
			cargo = { { furnitureId = "CardboardBox", total = 3, loaded = loaded, delivered = 0 } },
			cargoUsed = 0,
			propertyName = "Maple House",
			propertyPosition = Vector3.zero,
			destinationName = "New Home",
			destinationPosition = Vector3.zero,
			truckId = "t",
		}
	end

	t.test("truck at depot: go get it", function()
		local o =
			Objective.describe(view("Accepted", 0), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(o.target, "truck")
	end)

	t.test("driving to the house", function()
		local o =
			Objective.describe(view("Accepted", 0), { carrying = false, driving = true, truckNearProperty = false })
		expect.equal(o.target, "property")
		expect.equal(o.text, "Drive to Maple House.")
	end)

	t.test("carrying at the house: load it", function()
		local o = Objective.describe(view("Loading", 1), { carrying = true, driving = false, truckNearProperty = true })
		expect.equal(o.target, "truck")
	end)

	t.test("in transit: destination", function()
		local o =
			Objective.describe(view("InTransit", 3), { carrying = false, driving = true, truckNearProperty = false })
		expect.equal(o.target, "destination")
	end)

	t.test("unloading: from the truck, then anything left off the pad", function()
		local some =
			Objective.describe(view("Unloading", 2), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(some.target, "truck")
		local none =
			Objective.describe(view("Unloading", 0), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(none.target, "destination")
	end)

	t.test("completed has no target", function()
		local o =
			Objective.describe(view("Completed", 0), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(o.target, nil)
	end)

	t.test("progress text", function()
		expect.equal(Objective.progressText(view("Loading", 2)), "Loaded 2/3   ·   Truck 0% full")
		expect.equal(Objective.progressText(view("Unloading", 2)), "Delivered 0/3")
	end)

	t.test("still seated at the house: park and get out", function()
		local o = Objective.describe(view("Loading", 1), { carrying = false, driving = true, truckNearProperty = true })
		expect.equal(o.step, 3)
		expect.equal(o.text, "Park and get out to load.")
	end)

	t.test("loaded but on foot: back to the truck, not the destination", function()
		local o =
			Objective.describe(view("InTransit", 3), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(o.target, "truck")
		expect.equal(o.step, 4)
	end)

	t.test("hints follow the input device", function()
		local keyboard =
			Objective.describe(view("Loading", 0), { carrying = false, driving = false, truckNearProperty = true })
		expect.truthy(string.find(keyboard.hint, "press E", 1, true) ~= nil)
		local touch = Objective.describe(view("Loading", 0), {
			carrying = false,
			driving = false,
			truckNearProperty = true,
			input = Enum.PreferredInput.Touch,
		})
		expect.truthy(string.find(touch.hint, "tap the prompt", 1, true) ~= nil)
	end)

	t.test("steps run 1 to STEPS", function()
		local first =
			Objective.describe(view("Accepted", 0), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(first.step, 1)
		local unloading =
			Objective.describe(view("Unloading", 3), { carrying = true, driving = false, truckNearProperty = false })
		expect.equal(unloading.step, Objective.STEPS)
	end)

	t.test("progress fraction counts moved and delivered items", function()
		expect.equal(Objective.progressFraction(view("Accepted", 0)), 0)
		expect.equal(Objective.progressFraction(view("InTransit", 3)), 0.5)
		local done = view("Completed", 3)
		done.delivered = 3
		expect.equal(Objective.progressFraction(done), 1)
	end)
end
