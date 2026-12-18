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

	t.test("completed has no target", function()
		local o =
			Objective.describe(view("Completed", 0), { carrying = false, driving = false, truckNearProperty = false })
		expect.equal(o.target, nil)
	end)

	t.test("progress text", function()
		expect.equal(Objective.progressText(view("Loading", 2)), "Collected 2/3   Loaded 2/3   Delivered 0/3")
	end)
end
