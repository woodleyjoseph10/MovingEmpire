--!strict
-- Tests for ServerScriptService.Server.Logic.HouseReservations: which house a new contract gets.
-- Contract: a contract gets a house chosen by `pick` from the houses that are free right now
-- (in the given order); a held house is never handed out again until released; nil when every
-- house is held. Every test uses a fixed picker, so no result depends on real randomness.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local HouseReservations = require(ServerScriptService.Server.Logic.HouseReservations)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local HOUSES = { "House_01", "House_02", "House_03", "House_04" }

	-- Always returns `index`, and records each `count` it was asked about.
	local function fixed(index: number, seen: { number }?): HouseReservations.Pick
		return function(count: number): number
			if seen then
				table.insert(seen, count)
			end
			return index
		end
	end

	-- Returns the given indexes in order, one per call.
	local function sequence(indexes: { number }): HouseReservations.Pick
		local i = 0
		return function(_count: number): number
			i += 1
			return indexes[i]
		end
	end

	-- Each of the four houses is reachable by some pick, so a solo player can get any of them.
	t.test("every free house is eligible", function()
		local got: { string } = {}
		for index = 1, #HOUSES do
			local seen: { number } = {}
			local book = HouseReservations.new(fixed(index, seen))
			table.insert(got, HouseReservations.reserve(book, HOUSES, "c1") :: string)
			expect.deepEqual(seen, { 4 })
		end
		expect.deepEqual(got, HOUSES)
	end)

	-- The pick ranges over free houses only; a held house can never come out.
	t.test("reserved house is never chosen", function()
		for index = 1, 3 do
			local seen: { number } = {}
			local book = HouseReservations.new(fixed(index, seen))
			book.holders["House_02"] = "other"
			local chosen = HouseReservations.reserve(book, HOUSES, "c1")
			expect.truthy(chosen ~= nil and chosen ~= "House_02")
			expect.deepEqual(seen, { 3 })
		end
		local book = HouseReservations.new(fixed(2))
		book.holders["House_02"] = "other"
		expect.equal(HouseReservations.reserve(book, HOUSES, "c1"), "House_03")
		expect.equal(HouseReservations.holder(book, "House_02"), "other")
	end)

	-- Releasing a contract frees its house for the next contract.
	t.test("house is eligible again after release", function()
		local book = HouseReservations.new(fixed(1))
		expect.equal(HouseReservations.reserve(book, { "House_01" }, "c1"), "House_01")
		expect.equal(HouseReservations.reserve(book, { "House_01" }, "c2"), nil)
		expect.deepEqual(HouseReservations.release(book, "c1"), { "House_01" })
		expect.truthy(HouseReservations.isFree(book, "House_01"))
		expect.equal(HouseReservations.reserve(book, { "House_01" }, "c2"), "House_01")
		expect.equal(HouseReservations.holder(book, "House_01"), "c2")
	end)

	-- Releasing only frees the releasing contract's house; unknown ids change nothing.
	t.test("release only frees its own house", function()
		local book = HouseReservations.new(fixed(1))
		HouseReservations.reserve(book, HOUSES, "a")
		HouseReservations.reserve(book, HOUSES, "b")
		expect.deepEqual(HouseReservations.release(book, "nobody"), {})
		expect.deepEqual(HouseReservations.release(book, "a"), { "House_01" })
		expect.equal(HouseReservations.holder(book, "House_02"), "b")
		expect.deepEqual(HouseReservations.freeNames(book, HOUSES), { "House_01", "House_03", "House_04" })
	end)

	-- However the picks fall, active contracts never share a house.
	t.test("no house is held by two contracts", function()
		for _, picks in { { 1, 1, 1, 1 }, { 4, 3, 2, 1 }, { 2, 2, 2, 1 }, { 3, 1, 2, 1 } } do
			local book = HouseReservations.new(sequence(picks))
			local seen: { [string]: boolean } = {}
			for n = 1, #HOUSES do
				local name = HouseReservations.reserve(book, HOUSES, `c{n}`)
				expect.truthy(name ~= nil)
				expect.falsy(seen[name :: string])
				seen[name :: string] = true
			end
			for n = 1, #HOUSES do
				expect.equal(#HouseReservations.release(book, `c{n}`), 1)
			end
		end
	end)

	-- Every house held: no house, the picker is not consulted, and nothing changes.
	t.test("all houses occupied", function()
		local seen: { number } = {}
		local book = HouseReservations.new(fixed(1, seen))
		for n = 1, #HOUSES do
			HouseReservations.reserve(book, HOUSES, `c{n}`)
		end
		table.clear(seen)
		expect.equal(HouseReservations.reserve(book, HOUSES, "late"), nil)
		expect.deepEqual(seen, {})
		expect.deepEqual(HouseReservations.freeNames(book, HOUSES), {})
		expect.equal(HouseReservations.reserve(HouseReservations.new(fixed(1)), {}, "c1"), nil)
	end)

	-- A misbehaving picker (out of range, fractional, NaN) still yields a free house.
	t.test("bad picks are clamped", function()
		for _, bad in { 0, -3, 99, 2.7, 0 / 0 } do
			local book = HouseReservations.new(fixed(bad))
			book.holders["House_01"] = "other"
			local chosen = HouseReservations.reserve(book, HOUSES, "c1")
			expect.truthy(chosen ~= nil and chosen ~= "House_01")
		end
	end)

	-- The real random picker stays within the free houses (any seed).
	t.test("default picker stays in range", function()
		for _ = 1, 50 do
			local book = HouseReservations.new()
			book.holders["House_03"] = "other"
			local chosen = HouseReservations.reserve(book, HOUSES, "c1")
			expect.truthy(chosen ~= nil and chosen ~= "House_03" and table.find(HOUSES, chosen) ~= nil)
		end
	end)

	-- House choice does not touch rewards: the starter job still pays $300 and 25 XP.
	t.test("contract rewards unchanged", function()
		expect.equal(ContractLogic.payout(Contracts.STARTER), 300)
		expect.equal(Contracts.STARTER.xp, 25)
	end)
end
