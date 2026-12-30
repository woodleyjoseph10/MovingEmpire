--!strict
-- Tests for Shared.Logic.Dispatch (drivers on jobs of their own) and how a saved trip is repaired on load.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schema = require(ServerScriptService.Server.Data.Schema)

local function facts(): Dispatch.Facts
	return {
		level = 3,
		districts = {},
		employees = {
			{ id = "d", role = "Driver", name = "Dee", skill = 1 },
			{ id = "m", role = "Mover", name = "Max", skill = 1 },
		},
		owned = { StarterTruck = true, CityVan = true },
		selected = "StarterTruck",
		extraStack = 0,
		trips = {},
	}
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("a driver takes the free truck", function()
		local plan = Dispatch.plan(facts(), "d", "BoxRun", 100)
		expect.truthy(plan.ok)
		if plan.ok then
			expect.equal(plan.value.vehicleId, "CityVan")
			expect.truthy(plan.value.endsAt > 100 and plan.value.endsAt <= 100 + Dispatch.MAX_SECONDS)
			-- Neither the driver nor the truck can go twice.
			local busy = facts()
			busy.trips = { plan.value }
			expect.falsy(Dispatch.plan(busy, "d", "BoxRun", 100).ok)
			table.insert(busy.employees, { id = "d2", role = "Driver", name = "Dot", skill = 1 })
			expect.falsy(Dispatch.plan(busy, "d2", "BoxRun", 100).ok)
			expect.equal(#Dispatch.present(busy.employees, busy.trips), 2)
		end
	end)

	t.test("who and what can't go", function()
		expect.falsy(Dispatch.plan(facts(), "m", "BoxRun", 0).ok) -- not a driver
		expect.falsy(Dispatch.plan(facts(), "nobody", "BoxRun", 0).ok)
		expect.falsy(Dispatch.plan(facts(), "d", "NoSuchJob", 0).ok)
		local one = facts()
		one.owned = { StarterTruck = true }
		expect.falsy(Dispatch.plan(one, "d", "BoxRun", 0).ok) -- the player drives the only truck
		expect.equal(#Dispatch.jobs(one, 1), 0)
		for _, job in Dispatch.jobs(facts(), 1) do
			expect.truthy(job.template.requiredLevel <= 3 and job.template.district == "Residential")
		end
	end)

	-- Doing a job yourself always pays more, and training a driver pays off.
	t.test("terms", function()
		for _, template in Contracts.list() do
			local first, last = Dispatch.terms(template, 1), Dispatch.terms(template, 3)
			expect.truthy(first.pay < last.pay and last.pay < ContractLogic.payout(template, 400))
			expect.truthy(last.seconds < first.seconds and first.seconds <= Dispatch.MAX_SECONDS)
		end
	end)

	t.test("saved trips are repaired", function()
		local good = { employeeId = "d", vehicleId = "CityVan", templateId = "BoxRun", startedAt = 1, endsAt = 9 }
		local function load(trips: unknown): { Dispatch.Trip }
			local saved: { [unknown]: unknown } = {
				employees = facts().employees,
				fleet = { owned = { CityVan = true }, selected = "StarterTruck" },
				dispatches = trips,
			}
			return Schema.normalize(saved).dispatches
		end
		expect.deepEqual(load(nil), {})
		expect.deepEqual(load("x"), {})
		local rich: { [string]: unknown } = table.clone(good) :: any
		rich.pay, rich.endsAt = 1e9, math.huge
		expect.equal(#load({ rich }), 0) -- no end
		rich.endsAt = 1e15
		local kept = load({ rich, good, { employeeId = "m" }, 5 })
		expect.equal(#kept, 1)
		expect.equal(kept[1].pay, Dispatch.terms(Contracts.get("BoxRun") :: any, 1).pay)
		expect.truthy(kept[1].endsAt <= os.time() + Dispatch.MAX_SECONDS)
	end)
end
