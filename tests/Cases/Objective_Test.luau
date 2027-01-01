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
			advance = 0,
			tip = 0,
			xp = 25,
			grossPay = 300,
			bonusPay = 0,
			wages = 0,
			stars = 5,
			mustLoad = false,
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

	-- The door is as it should be for the step, unless a test says otherwise.
	local function describe(
		job: Types.ContractView,
		carrying: boolean,
		driving: boolean,
		near: ("property" | "destination")?,
		door: boolean?,
		input: Enum.PreferredInput?
	): Objective.Objective
		return Objective.describe(job, {
			carrying = carrying,
			driving = driving,
			truckNearProperty = near == "property",
			truckNearDestination = near == "destination",
			doorOpen = if door == nil then near ~= nil and not driving else door,
			input = input,
		})
	end

	t.test("truck at depot: go get it", function()
		local o = describe(view("Accepted", 0), false, false)
		expect.equal(o.target, "truck")
	end)

	t.test("driving to the house", function()
		local o = describe(view("Accepted", 0), false, true)
		expect.equal(o.target, "property")
		expect.equal(o.text, "Drive to Maple House.")
	end)

	t.test("carrying at the house: load it", function()
		local o = describe(view("Loading", 1), true, false, "property")
		expect.equal(o.target, "truck")
	end)

	t.test("in transit: destination", function()
		local o = describe(view("InTransit", 3), false, true)
		expect.equal(o.target, "destination")
	end)

	t.test("unloading: from the truck, then anything left off the pad", function()
		local some = describe(view("Unloading", 2), false, false, "destination")
		expect.equal(some.target, "truck")
		local none = describe(view("Unloading", 0), false, false, "destination")
		expect.equal(none.target, "destination")
	end)

	t.test("completed has no target", function()
		local o = describe(view("Completed", 0), false, false)
		expect.equal(o.target, nil)
	end)

	t.test("the back door: open it to load, close it to drive", function()
		local shut = describe(view("Accepted", 0), false, false, "property", false)
		expect.equal(shut.text, "Open the back of your truck.")
		expect.truthy(string.find(shut.hint, "press R", 1, true) ~= nil)
		expect.equal(describe(view("Loading", 3), false, false, "property", true).text, "Close the back door first.")
		expect.equal(describe(view("Loading", 3), false, false, "property", false).text, "Get back in your truck.")
		expect.equal(describe(view("InTransit", 3), false, true, nil, true).text, "Stop! The back door is open.")
		-- At the drop-off the door of a first job opens before the driver got out.
		expect.equal(
			describe(view("Unloading", 3), false, true, "destination", true).text,
			"Park by the pad and get out."
		)
		expect.equal(describe(view("Unloading", 3), false, false, "destination", false).target, "truck")
	end)

	t.test("what fell off is fetched and loaded again before the drive goes on", function()
		local job = view("InTransit", 2)
		job.fallen = Vector3.new(50, 0, 0)
		expect.equal(describe(job, false, true, nil, false).target, "fallen")
		expect.equal(describe(job, false, false, nil, true).target, "fallen")
		job.fallen = nil
		job.mustLoad = true
		for _, state in { "InTransit", "Unloading" } :: { Types.ContractState } do
			job.state = state
			expect.equal(describe(job, true, false, nil, true).text, "Load it back into your truck.")
		end
		-- Back on the truck, far from the pad: on to the drop-off, although unloading had begun.
		expect.equal(describe(view("Unloading", 1), false, true, nil, false).target, "destination")
	end)

	t.test("progress text", function()
		expect.equal(Objective.progressText(view("Loading", 2)), "Loaded 2/3   ·   Truck 0% full")
		expect.equal(Objective.progressText(view("Unloading", 2)), "Delivered 0/3")
	end)

	t.test("still seated at the house: park and get out", function()
		local o = describe(view("Loading", 1), false, true, "property")
		expect.equal(o.step, 3)
		expect.equal(o.text, "Park and get out to load.")
	end)

	t.test("loaded but on foot: back to the truck, not the destination", function()
		local o = describe(view("InTransit", 3), false, false)
		expect.equal(o.target, "truck")
		expect.equal(o.step, 4)
	end)

	t.test("hints follow the input device", function()
		local keyboard = describe(view("Loading", 0), false, false, "property")
		expect.truthy(string.find(keyboard.hint, "press E", 1, true) ~= nil)
		local touch = describe(view("Loading", 0), false, false, "property", true, Enum.PreferredInput.Touch)
		expect.truthy(string.find(touch.hint, "tap the prompt", 1, true) ~= nil)
	end)

	t.test("steps run 1 to STEPS", function()
		local first = describe(view("Accepted", 0), false, false)
		expect.equal(first.step, 1)
		local unloading = describe(view("Unloading", 3), true, false, "destination")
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
