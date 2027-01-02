--!strict
-- Tests for Shared.Logic.SpecialOrder: the clock, the hits, the tip and what counts as a crash.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local SpecialOrder = require(ReplicatedStorage.Shared.Logic.SpecialOrder)
local SpecialOrders = require(ReplicatedStorage.Shared.Config.SpecialOrders)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("the clock starts with the first item and runs out once", function()
		local order = SpecialOrder.new("Rush", 100)
		expect.falsy(SpecialOrder.tick(order, 50, false, false))
		expect.equal(order.endsAt, nil)
		expect.falsy(SpecialOrder.tick(order, 60, true, false))
		expect.equal(order.endsAt, 160)
		expect.falsy(SpecialOrder.tick(order, 159, true, false))
		expect.truthy(SpecialOrder.tick(order, 160, true, false))
		expect.falsy(SpecialOrder.tick(order, 161, true, false))
		expect.equal(SpecialOrder.tip(order, 1000), 0)
	end)

	t.test("delivered is delivered, also when the next look at the clock is late", function()
		local order = SpecialOrder.new("Rush", 100)
		SpecialOrder.tick(order, 0, true, false)
		expect.falsy(SpecialOrder.tick(order, 100, true, true))
		expect.equal(SpecialOrder.tip(order, 1001), 250)
	end)

	t.test("only a rush order that was made has time left", function()
		local order = SpecialOrder.new("Rush", 100)
		expect.equal(SpecialOrder.left(order, 0), nil)
		SpecialOrder.tick(order, 0, true, false)
		-- Rounded like the clock on the job card.
		expect.equal(SpecialOrder.left(order, 66.5), 34)
		-- Delivered in time, but looked at late.
		expect.equal(SpecialOrder.left(order, 100.2), 1)
		SpecialOrder.tick(order, 101, true, false)
		expect.equal(SpecialOrder.left(order, 101), nil)
		expect.equal(SpecialOrder.left(SpecialOrder.new("Fragile", 0), 0), nil)
		expect.equal(SpecialOrder.left(nil, 0), nil)
	end)

	t.test("the last hit costs the tip, and a rush order has no hits", function()
		local order = SpecialOrder.new("Fragile", 0)
		for _ = 1, SpecialOrders.HITS - 1 do
			expect.truthy(SpecialOrder.hit(order))
			expect.equal(SpecialOrder.tip(order, 400), 100)
		end
		expect.truthy(SpecialOrder.hit(order))
		expect.falsy(SpecialOrder.hit(order))
		expect.equal(SpecialOrder.tip(order, 400), 0)
		expect.falsy(SpecialOrder.hit(SpecialOrder.new("Rush", 1)))
		expect.equal(SpecialOrder.tip(nil, 400), 0)
	end)

	t.test("more items, a longer way and a slower truck get more time", function()
		local base = SpecialOrder.rushSeconds(5, 30, 40)
		expect.truthy(SpecialOrder.rushSeconds(6, 30, 40) > base)
		expect.truthy(SpecialOrder.rushSeconds(5, 40, 40) > base)
		expect.truthy(SpecialOrder.rushSeconds(5, 30, 34) > base)
		expect.equal(SpecialOrder.rushSeconds(5, 30, 50), base)
	end)

	t.test("a wall is a crash, the best brakes are not", function()
		local hardest = 0
		for _, vehicle in Vehicles.list() do
			hardest = math.max(hardest, vehicle.braking)
		end
		local braking: SpecialOrder.Track = {}
		for frame = 0, 60 do
			expect.falsy(SpecialOrder.isCrash(braking, frame / 60, math.max(0, 46 - hardest * frame / 60)))
		end
		local wall: SpecialOrder.Track = {}
		expect.falsy(SpecialOrder.isCrash(wall, 0, 30))
		expect.truthy(SpecialOrder.isCrash(wall, 0.1, 5))
	end)
end
