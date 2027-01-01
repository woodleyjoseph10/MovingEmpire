--!strict
-- Tests for ReplicatedStorage.Shared.Logic.ContractLogic: the contract state machine and pay.
-- Contract: states only move forward; Offered and Completed are never changed by facts;
-- Completed needs every item delivered; payout is base + per item.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

type Facts = ContractLogic.Facts

local function facts(loaded: number, delivered: number, atProperty: boolean, atDestination: boolean): Facts
	return {
		total = 3,
		loaded = loaded,
		delivered = delivered,
		truckAtProperty = atProperty,
		truckAtDestination = atDestination,
	}
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- The first job's door is open to load, shut on the road, open again at the drop-off.
	t.test("the first job's door", function()
		expect.truthy(ContractLogic.selfDoor("Accepted", 0, 3))
		expect.truthy(ContractLogic.selfDoor("Loading", 2, 3))
		expect.falsy(ContractLogic.selfDoor("Loading", 3, 3))
		expect.falsy(ContractLogic.selfDoor("InTransit", 3, 3))
		expect.truthy(ContractLogic.selfDoor("Unloading", 1, 3))
		expect.falsy(ContractLogic.selfDoor("Completed", 0, 3))
	end)
	local nextState = ContractLogic.nextState

	-- Accepting is an explicit action: facts never move an Offered contract.
	t.test("offered is not moved by facts", function()
		expect.equal(nextState("Offered", facts(3, 3, false, true)), "Offered")
	end)

	-- Completed is final.
	t.test("completed is final", function()
		expect.equal(nextState("Completed", facts(0, 0, true, false)), "Completed")
	end)

	-- Nothing loaded yet stays Accepted.
	t.test("accepted with nothing loaded", function()
		expect.equal(nextState("Accepted", facts(0, 0, true, false)), "Accepted")
	end)

	-- The first loaded item starts Loading.
	t.test("first load starts loading", function()
		expect.equal(nextState("Accepted", facts(1, 0, true, false)), "Loading")
	end)

	-- All loaded but still parked at the house is still Loading.
	t.test("all loaded at property stays loading", function()
		expect.equal(nextState("Loading", facts(3, 0, true, false)), "Loading")
	end)

	-- All loaded and the truck has left the house: InTransit.
	t.test("all loaded and away is in transit", function()
		expect.equal(nextState("Loading", facts(3, 0, false, false)), "InTransit")
	end)

	-- Leaving with a partial load is not InTransit.
	t.test("partial load away stays loading", function()
		expect.equal(nextState("Loading", facts(2, 0, false, false)), "Loading")
	end)

	-- Arriving at the destination while in transit starts Unloading.
	t.test("arrival starts unloading", function()
		expect.equal(nextState("InTransit", facts(3, 0, false, true)), "Unloading")
	end)

	-- Being in the destination zone before the job is in transit does not skip ahead.
	t.test("destination before transit does not unload", function()
		expect.equal(nextState("Loading", facts(1, 0, false, true)), "Loading")
	end)

	-- States never go backwards: taking a box off in transit stays InTransit.
	t.test("no regression from in transit", function()
		expect.equal(nextState("InTransit", facts(2, 0, false, false)), "InTransit")
	end)

	-- Two of three delivered is still Unloading.
	t.test("partial delivery is unloading", function()
		expect.equal(nextState("Unloading", facts(1, 2, false, true)), "Unloading")
	end)

	-- Every item delivered completes the contract.
	t.test("all delivered completes", function()
		expect.equal(nextState("Unloading", facts(0, 3, false, true)), "Completed")
	end)

	-- A contract with no items can never complete.
	t.test("empty contract never completes", function()
		local empty: Facts = {
			total = 0,
			loaded = 0,
			delivered = 0,
			truckAtProperty = false,
			truckAtDestination = true,
		}
		expect.equal(nextState("Accepted", empty), "Accepted")
	end)

	-- Starter payout: 150 + 3 * 50.
	t.test("starter payout", function()
		expect.equal(ContractLogic.itemCount(Contracts.STARTER), 3)
		expect.equal(ContractLogic.payout(Contracts.STARTER), 300)
	end)

	-- Furniture pays by weight: Neighborhood = 200 + 45 * (sofa 3 + armchair 2 + 4 boxes).
	t.test("weighted item pay", function()
		local neighborhood = Contracts.get("NeighborhoodMove")
		assert(neighborhood, "template exists")
		expect.equal(ContractLogic.itemCount(neighborhood), 6)
		expect.equal(ContractLogic.itemWeight(neighborhood), 9)
		expect.equal(ContractLogic.payout(neighborhood), 200 + 45 * 9)
		expect.equal(ContractLogic.itemWeight(Contracts.STARTER), 3)
	end)

	-- Distance pay: payPerStud per stud, rounded; starter pays nothing for distance.
	t.test("distance pay", function()
		local neighborhood = Contracts.get("NeighborhoodMove")
		assert(neighborhood, "template exists")
		expect.equal(ContractLogic.payout(Contracts.STARTER, 500), 300)
		local base = ContractLogic.payout(neighborhood)
		expect.equal(ContractLogic.payout(neighborhood, 250), base + math.floor(250 * neighborhood.payPerStud + 0.5))
		expect.equal(ContractLogic.payout(neighborhood, -40), base)
	end)

	-- Every template has a unique id and is listed in board order.
	t.test("template list", function()
		local list = Contracts.list()
		expect.equal(list[1].id, Contracts.STARTER.id)
		for index = 2, #list do
			expect.truthy(list[index].order > list[index - 1].order)
			expect.truthy(Contracts.get(list[index].id) == list[index])
		end
	end)

	t.test("the truck's back is the next step while loading with full hands, and unloading with empty ones", function()
		expect.truthy(ContractLogic.tailgateNext("Accepted", true, 0))
		expect.truthy(ContractLogic.tailgateNext("Loading", true, 3))
		expect.falsy(ContractLogic.tailgateNext("Loading", false, 3))
		expect.falsy(ContractLogic.tailgateNext("InTransit", false, 5))
		expect.truthy(ContractLogic.tailgateNext("Unloading", false, 2))
		expect.falsy(ContractLogic.tailgateNext("Unloading", true, 2))
		expect.falsy(ContractLogic.tailgateNext("Unloading", false, 0))
		expect.falsy(ContractLogic.tailgateNext("Completed", false, 0))
	end)

	t.test("what falls off the truck costs stars and pay", function()
		expect.equal(ContractLogic.stars(0), 5)
		expect.equal(ContractLogic.stars(0.5), 5) -- one wrapped item is forgiven
		expect.equal(ContractLogic.stars(2.5), 3)
		expect.equal(ContractLogic.stars(20), 1)
		expect.equal(ContractLogic.ratedPay(305, 5), 305)
		expect.equal(ContractLogic.ratedPay(300, 4), 270)
		expect.equal(ContractLogic.ratedPay(300, 1), 180)
	end)

	t.test("loading pays a part of the job, a little for each item", function()
		expect.equal(ContractLogic.loadPay(300, 3, 0), 0)
		expect.equal(ContractLogic.loadPay(300, 3, 1), 20)
		expect.equal(ContractLogic.loadPay(300, 3, 3), 60)
		for _, case in { { 1299, 7 }, { 80, 9 }, { 5, 8 }, { 0, 3 } } do
			local before = 0
			for loaded = 1, case[2] do
				local now = ContractLogic.loadPay(case[1], case[2], loaded)
				expect.truthy(now >= before and now % 1 == 0)
				before = now
			end
			-- Even the worst rating leaves more to pay on delivery than came before it.
			expect.truthy(before * 2 <= ContractLogic.ratedPay(case[1], 1))
		end
	end)
end
