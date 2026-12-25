--!strict
-- Tests for ServerScriptService.Server.Logic.HouseReservations: which house a new contract gets.
-- Contract: a contract gets a free place its player has never seen, or else one of the POOL longest
-- unseen, chosen by `pick`; a held pickup is never handed out again until released; a place is
-- never a pickup and a drop-off at once; nil when nothing is free. Every test uses a fixed picker, so no result depends on real randomness.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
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

	-- Never seen comes first; then the ones seen longest ago.
	t.test("the longest unseen places are chosen", function()
		local recent = { "House_03", "House_01" }
		local seen: { number } = {}
		local book = HouseReservations.new(fixed(2, seen))
		expect.equal(HouseReservations.reserve(book, HOUSES, "a", recent), "House_04")
		expect.equal(HouseReservations.reserve(book, HOUSES, "b", recent), "House_02")
		expect.equal(HouseReservations.reserve(book, HOUSES, "c", recent), "House_01")
		expect.equal(HouseReservations.reserve(book, HOUSES, "d", recent), "House_03")
		expect.deepEqual(seen, { 2, 1, 2, 1 })

		-- All seen: only the POOL oldest are candidates.
		recent = { "House_03", "House_01", "House_04", "House_02" }
		expect.equal(HouseReservations.reserve(HouseReservations.new(fixed(1)), HOUSES, "a", recent), "House_03")
		expect.equal(HouseReservations.reserve(HouseReservations.new(fixed(99)), HOUSES, "a", recent), "House_01")
	end)

	t.test("remember keeps each place once, latest last, up to the limit", function()
		local recent: { string } = {}
		for _, name in { "A", "B", "A" } do
			HouseReservations.remember(recent, name)
		end
		expect.deepEqual(recent, { "B", "A" })
		for n = 1, HouseReservations.MAX_RECENT do
			HouseReservations.remember(recent, `p{n}`)
		end
		expect.equal(#recent, HouseReservations.MAX_RECENT)
		expect.equal(recent[1], "p1")
	end)

	-- Two jobs may deliver to one place, but nobody collects there meanwhile, and the other way round.
	t.test("a place is never a pickup and a drop-off at once", function()
		local book = HouseReservations.new(fixed(1))
		expect.equal(HouseReservations.reserve(book, { "House_01" }, "a"), "House_01")
		expect.equal(HouseReservations.reserveDropOff(book, { "House_01" }, "a"), nil)
		expect.equal(HouseReservations.reserveDropOff(book, { "House_01", "House_02" }, "a"), "House_02")
		expect.equal(HouseReservations.reserveDropOff(book, { "House_02" }, "b"), "House_02")
		expect.equal(HouseReservations.reserve(book, { "House_02" }, "c"), nil)
		HouseReservations.release(book, "a")
		expect.falsy(HouseReservations.isFree(book, "House_02"))
		HouseReservations.release(book, "b")
		expect.truthy(HouseReservations.isFree(book, "House_02"))
	end)

	-- The promise to players, on the real plan: alone, no home comes back within 7 Residential jobs and no other
	-- site on the next job of its type, and trips are not replayed in the same order.
	t.test("a player alone does not see a place again soon", function()
		local groups: { [string]: { [string]: Vector2 } } = { Residential = {} }
		for _, home in CityLayout.HOMES do
			if home.category ~= "Estate" then
				groups.Residential[home.name] = home.center
			end
		end
		for _, site in CityLayout.SITES do
			groups[site.district] = groups[site.district] or {}
			groups[site.district][site.name] = site.center
		end
		for district, places in groups do
			local names: { string } = {}
			for name in places do
				table.insert(names, name)
			end
			table.sort(names)
			local rng = Random.new(7)
			local book = HouseReservations.new(function(count: number): number
				return rng:NextInteger(1, count)
			end)
			local recent: { string } = {}
			local last: { [string]: number } = {}
			local shortest = math.huge
			local lastTrip: { [string]: number } = {}
			local replayed = 0
			for job = 1, 300 do
				local pickup = HouseReservations.reserve(book, names, "job", recent) :: string
				local far: { string } = {}
				for _, name in names do
					if (places[name] - places[pickup]).Magnitude >= HouseReservations.MIN_DISTANCE then
						table.insert(far, name)
					end
				end
				local dropOff = HouseReservations.reserveDropOff(book, far, "job", recent) :: string
				expect.truthy(dropOff ~= nil and dropOff ~= pickup)
				for _, name in { pickup, dropOff } do
					if last[name] then
						shortest = math.min(shortest, job - last[name])
					end
					last[name] = job
					HouseReservations.remember(recent, name)
				end
				local trip = `{pickup}>{dropOff}`
				if lastTrip[trip] and job - lastTrip[trip] <= 12 then
					replayed += 1
				end
				lastTrip[trip] = job
				HouseReservations.release(book, "job")
			end
			if replayed > 150 then
				error(`{district}: {replayed} of 300 trips were replayed within 12 jobs`)
			end
			local promised = if district == "Residential" then 7 else 2
			if shortest < promised then
				error(`{district}: a place came back after {shortest} jobs`)
			end
		end
	end)

	-- House choice does not touch rewards: the starter job still pays $300 and 25 XP.
	t.test("contract rewards unchanged", function()
		expect.equal(ContractLogic.payout(Contracts.STARTER), 300)
		expect.equal(Contracts.STARTER.xp, 25)
	end)
end
