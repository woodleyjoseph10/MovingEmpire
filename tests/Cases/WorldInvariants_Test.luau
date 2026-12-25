--!strict
-- Tests for ServerScriptService.Server.Logic.WorldInvariants: the consistency checks the
-- multiplayer probe runs over live job state. A consistent two-player world has no
-- violations; each kind of corruption (shared or orphaned house, truck, item or cargo slot,
-- wrong owner or holder, duplicate instance) is reported.
local ServerScriptService = game:GetService("ServerScriptService")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local WorldInvariants = require(ServerScriptService.Server.Logic.WorldInvariants)

type Facts = WorldInvariants.Facts

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Two players mid-job: player 1 has one box loaded and one carried, player 2 has nothing
	-- moved yet.
	local function world(): Facts
		return {
			players = { 1, 2 },
			contracts = {
				{
					id = "c1",
					ownerUserId = 1,
					state = "Loading",
					house = "House_01",
					truckId = "t1",
					total = 3,
					paid = false,
				},
				{
					id = "c2",
					ownerUserId = 2,
					state = "Accepted",
					house = "House_02",
					truckId = "t2",
					total = 3,
					paid = false,
				},
			},
			trucks = {
				{ id = "t1", ownerUserId = 1, contractId = "c1", slots = { [2] = "i1" }, driverUserId = nil },
				{ id = "t2", ownerUserId = 2, contractId = "c2", slots = {}, driverUserId = 2 },
			},
			items = {
				{ id = "i1", ownerUserId = 1, contractId = "c1", state = "Loaded", holderUserId = nil },
				{ id = "i2", ownerUserId = 1, contractId = "c1", state = "Carried", holderUserId = 1 },
				{ id = "i3", ownerUserId = 1, contractId = "c1", state = "AtProperty", holderUserId = nil },
				{ id = "i4", ownerUserId = 2, contractId = "c2", state = "AtProperty", holderUserId = nil },
				{ id = "i5", ownerUserId = 2, contractId = "c2", state = "AtProperty", holderUserId = nil },
				{ id = "i6", ownerUserId = 2, contractId = "c2", state = "AtProperty", holderUserId = nil },
			},
			houses = {
				{ name = "House_01", contractId = "c1", ownerUserId = 1 },
				{ name = "House_02", contractId = "c2", ownerUserId = 2 },
				{ name = "House_03", contractId = nil, ownerUserId = nil },
			},
			workspaceTruckIds = { "t1", "t2" },
			workspaceItemIds = { "i1", "i2", "i3", "i4", "i5", "i6" },
		}
	end

	local function hasViolation(facts: Facts, fragment: string): boolean
		for _, line in WorldInvariants.check(facts) do
			if string.find(line, fragment, 1, true) then
				return true
			end
		end
		return false
	end

	t.test("consistent two-player world has no violations", function()
		expect.deepEqual(WorldInvariants.check(world()), {})
	end)

	t.test("empty world has no violations", function()
		local facts = world()
		facts.contracts, facts.trucks, facts.items = {}, {}, {}
		facts.workspaceTruckIds, facts.workspaceItemIds = {}, {}
		facts.houses = { { name = "House_01", contractId = nil, ownerUserId = nil } }
		expect.deepEqual(WorldInvariants.check(facts), {})
	end)

	t.test("house held by a contract that no longer exists", function()
		local facts = world()
		facts.houses[3] = { name = "House_03", contractId = "gone", ownerUserId = 1 }
		expect.truthy(hasViolation(facts, "House_03 is held by contract gone"))
	end)

	t.test("house held under another player's id", function()
		local facts = world()
		facts.houses[2] = { name = "House_02", contractId = "c2", ownerUserId = 1 }
		expect.truthy(hasViolation(facts, "House_02 owner 1 differs"))
	end)

	t.test("contract that lost its house", function()
		local facts = world()
		facts.houses[1] = { name = "House_01", contractId = nil, ownerUserId = nil }
		expect.truthy(hasViolation(facts, "contract c1 does not hold its house House_01"))
	end)

	t.test("player with two contracts", function()
		local facts = world()
		facts.contracts[2].ownerUserId = 1
		expect.truthy(hasViolation(facts, "player 1 has 2 active contracts"))
	end)

	t.test("contract of a player who left", function()
		local facts = world()
		facts.players = { 1 }
		expect.truthy(hasViolation(facts, "belongs to 2, who is not in the server"))
	end)

	t.test("completed contract that was not marked paid", function()
		local facts = world()
		facts.contracts[2].state = "Completed"
		expect.truthy(hasViolation(facts, "Completed but not marked paid"))
	end)

	t.test("truck driven by someone else", function()
		local facts = world()
		facts.trucks[2].driverUserId = 1
		expect.truthy(hasViolation(facts, "driven by 1, not its owner 2"))
	end)

	t.test("truck of an ended contract", function()
		local facts = world()
		table.insert(facts.trucks, { id = "t9", ownerUserId = 1, contractId = "old", slots = {}, driverUserId = nil })
		table.insert(facts.workspaceTruckIds, "t9")
		expect.truthy(hasViolation(facts, "truck t9 belongs to contract old"))
	end)

	t.test("a truck between jobs is fine while it is empty", function()
		local facts = world()
		table.insert(facts.players, 3)
		table.insert(facts.trucks, { id = "t3", ownerUserId = 3, contractId = nil, slots = {}, driverUserId = 3 })
		table.insert(facts.workspaceTruckIds, "t3")
		expect.deepEqual(WorldInvariants.check(facts), {})
		facts.trucks[3].slots = { "i1" }
		expect.truthy(hasViolation(facts, "truck t3 has no contract but is loaded"))
	end)

	t.test("second truck, truck of a player who left, contract without its truck", function()
		local facts = world()
		facts.trucks[2].contractId = nil
		expect.truthy(hasViolation(facts, "contract c2 has no truck"))
		facts.trucks[2].ownerUserId = 1
		expect.truthy(hasViolation(facts, "player 1 has more than one truck"))
		facts.trucks[2].ownerUserId = 9
		expect.truthy(hasViolation(facts, "truck t2 belongs to 9, who is not in the server"))
	end)

	t.test("orphaned truck and item models in Workspace", function()
		local facts = world()
		table.insert(facts.workspaceTruckIds, "ghost")
		table.insert(facts.workspaceItemIds, "i1")
		expect.truthy(hasViolation(facts, "orphaned truck model ghost"))
		expect.truthy(hasViolation(facts, "2 item models share id i1"))
	end)

	t.test("tracked item without a model", function()
		local facts = world()
		table.remove(facts.workspaceItemIds, 6)
		expect.truthy(hasViolation(facts, "item i6 has no model"))
	end)

	t.test("item carried by a player who does not own it", function()
		local facts = world()
		facts.items[4].state = "Carried"
		facts.items[4].holderUserId = 1
		expect.truthy(hasViolation(facts, "item i4 is carried by 1, not its owner 2"))
	end)

	t.test("item owned differently from its contract", function()
		local facts = world()
		facts.items[5].ownerUserId = 1
		expect.truthy(hasViolation(facts, "item i5 owner 1 differs"))
		expect.truthy(hasViolation(facts, "contract c2 has 3 items") == false)
	end)

	t.test("lost or extra items are counted per contract", function()
		local facts = world()
		table.remove(facts.items, 6)
		table.remove(facts.workspaceItemIds, 6)
		expect.truthy(hasViolation(facts, "contract c2 has 2 items, expected 3"))
	end)

	t.test("cargo slot holding another contract's item", function()
		local facts = world()
		facts.items[4].state = "Loaded"
		facts.trucks[1].slots[1] = "i4"
		expect.truthy(hasViolation(facts, "slot 1 holds item i4 of another contract"))
		expect.truthy(hasViolation(facts, "item i4 is Loaded but sits in 1 slots") == false)
	end)

	t.test("loaded item in two slots or in none", function()
		local facts = world()
		facts.trucks[1].slots[3] = "i1"
		expect.truthy(hasViolation(facts, "item i1 is Loaded but sits in 2 slots"))
		local other = world()
		other.trucks[1].slots = {}
		expect.truthy(hasViolation(other, "item i1 is Loaded but sits in 0 slots"))
	end)

	t.test("slot pointing at an item that is not loaded", function()
		local facts = world()
		facts.trucks[1].slots[1] = "i3"
		expect.truthy(hasViolation(facts, "slot 1 holds item i3 in state AtProperty"))
	end)
end
