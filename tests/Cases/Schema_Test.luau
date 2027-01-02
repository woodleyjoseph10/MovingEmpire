--!strict
-- Tests for ServerScriptService.Server.Data.Schema.normalize: profile repair on load.
-- Contract: missing fields are filled silently; wrong types are reset and reported; numbers
-- are clamped into range; unknown extra fields are preserved.
local ServerScriptService = game:GetService("ServerScriptService")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schema = require(ServerScriptService.Server.Data.Schema)

type RawTable = { [unknown]: unknown }

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Defaults are already valid: nothing to repair.
	t.test("defaults need no repair", function()
		local _, repairs = Schema.normalize((Schema.defaults() :: unknown) :: RawTable)
		expect.equal(#repairs, 0)
	end)

	-- An empty table becomes a complete default profile without reported repairs.
	t.test("fills missing fields silently", function()
		local data, repairs = Schema.normalize({})
		expect.equal(#repairs, 0)
		expect.deepEqual(data, Schema.defaults())
	end)

	-- Negative money is clamped to zero and reported.
	t.test("clamps negative money", function()
		local data, repairs = Schema.normalize({ money = -500 })
		expect.equal(data.money, 0)
		expect.equal(#repairs, 1)
	end)

	-- Fractional money is floored.
	t.test("floors fractional money", function()
		local data = Schema.normalize({ money = 10.9 })
		expect.equal(data.money, 10)
	end)

	-- Money above the cap is clamped.
	t.test("caps money", function()
		local data = Schema.normalize({ money = Schema.MAX_MONEY * 10 })
		expect.equal(data.money, Schema.MAX_MONEY)
	end)

	-- Wrong types are reset to defaults and reported.
	t.test("resets wrong types", function()
		local data, repairs = Schema.normalize({ money = "lots", company = "Acme", settings = { showHints = "yes" } })
		expect.equal(data.money, 0)
		expect.equal(data.company.level, 1)
		expect.equal(data.settings.showHints, true)
		expect.equal(#repairs, 3)
	end)

	-- Recent places keep their order; junk is dropped and repeats keep the latest position.
	t.test("repairs recent places", function()
		local data, repairs = Schema.normalize({ recentPlaces = { "A", "B", 5, "A" } })
		expect.deepEqual(data.recentPlaces, { "B", "A" })
		expect.equal(#repairs, 1)
		expect.deepEqual(Schema.normalize({ recentPlaces = "x" }).recentPlaces, {})
	end)

	-- NaN is not accepted as a number.
	t.test("resets NaN", function()
		local data = Schema.normalize({ money = 0 / 0 })
		expect.equal(data.money, 0)
	end)

	-- Over-long company names are truncated.
	t.test("truncates long names", function()
		local data = Schema.normalize({ company = { name = string.rep("a", 100) } })
		expect.equal(#data.company.name, Schema.MAX_COMPANY_NAME_LENGTH)
	end)

	-- Unknown fields (written by a newer server) are preserved.
	t.test("preserves unknown fields", function()
		local raw: RawTable = { futureField = { 1, 2, 3 } }
		Schema.normalize(raw)
		expect.deepEqual(raw.futureField, { 1, 2, 3 })
	end)

	-- Valid existing values are kept.
	t.test("keeps valid values", function()
		local data = Schema.normalize({ money = 1234, settings = { musicVolume = 0.1 } })
		expect.equal(data.money, 1234)
		expect.equal(data.settings.musicVolume, 0.1)
	end)

	-- The stored level always follows total XP, whatever was saved.
	t.test("derives level from totalXp", function()
		local data, repairs = Schema.normalize({ version = 2, company = { totalXp = 900, level = 99 } })
		expect.equal(data.company.level, 5)
		expect.equal(#repairs, 1)
		local fresh, freshRepairs = Schema.normalize({ version = 2, company = { totalXp = 60 } })
		expect.equal(fresh.company.level, 2)
		expect.equal(#freshRepairs, 0)
	end)

	-- Malformed total XP is reset or clamped and the level follows.
	t.test("repairs totalXp", function()
		expect.equal(Schema.normalize({ company = { totalXp = -5 } }).company.totalXp, 0)
		expect.equal(Schema.normalize({ company = { totalXp = 0 / 0 } }).company.level, 1)
		expect.equal(Schema.normalize({ company = { totalXp = 70.6 } }).company.totalXp, 70)
	end)

	-- M3 sections: a fresh profile owns and has selected only the starter truck.
	t.test("fleet defaults", function()
		local data = Schema.normalize({})
		expect.deepEqual(data.fleet.owned, { StarterTruck = true })
		expect.equal(data.fleet.selected, "StarterTruck")
		expect.deepEqual(data.employees, {})
		expect.deepEqual(data.districts, {})
	end)

	-- Unknown ids are dropped, the starter is always owned, selection must be owned.
	t.test("repairs fleet", function()
		local data, repairs = Schema.normalize({
			fleet = { owned = { BoxTruck = true, Rocket = true }, selected = "LargeMover" },
		})
		expect.deepEqual(data.fleet.owned, { BoxTruck = true, StarterTruck = true })
		expect.equal(data.fleet.selected, "StarterTruck")
		expect.truthy(#repairs >= 2)
	end)

	-- A company from before the base has the first office and a bay for every truck it owns; bad steps are repaired.
	t.test("base steps", function()
		expect.deepEqual(Schema.normalize({}).base, { Office = 1, Yard = 1 })
		local owned = { CityVan = true, BoxTruck = true, HeavyHauler = true }
		local old, repairs = Schema.normalize({ fleet = { owned = owned, selected = "BoxTruck" } })
		expect.deepEqual(old.base, { Office = 1, Yard = 3 })
		expect.equal(#repairs, 0)
		expect.deepEqual(Schema.normalize({ base = { Office = 99, Yard = "x" } }).base, { Office = 4, Yard = 1 })
		expect.deepEqual(Schema.normalize({ base = { Office = 2, Yard = 5 } }).base, { Office = 2, Yard = 5 })
	end)

	-- Purchases: a profile from before the shop gets an empty record; broken entries are repaired, paid ones kept.
	t.test("repairs purchases", function()
		expect.deepEqual(Schema.normalize({}).purchases, { receipts = {}, boostSeconds = 0, tows = 0 })
		local data = Schema.normalize({ purchases = { receipts = { "a", 5, "b" }, boostSeconds = -3, tows = 2 } })
		expect.deepEqual(data.purchases, { receipts = { "a", "b" }, boostSeconds = 0, tows = 2 })
	end)

	-- Looks are paid for: owned ones stay, even unknown ones. Worn ones must be owned and fit their slot.
	t.test("repairs looks", function()
		expect.deepEqual(Schema.normalize({}).cosmetics, { owned = {}, worn = {} })
		local data = Schema.normalize({
			cosmetics = {
				owned = { Beanie = true, PaintOcean = true, FromALaterVersion = true, HardHat = 1 },
				worn = { Hat = "Beanie", Uniform = "PaintOcean", Paint = "PaintForest", Title = 5 },
			},
		})
		expect.deepEqual(data.cosmetics.owned, { Beanie = true, PaintOcean = true, FromALaterVersion = true })
		expect.deepEqual(data.cosmetics.worn, { Hat = "Beanie" })
		-- Free looks need not be owned.
		local company = Schema.normalize({ cosmetics = { worn = { Sign = "SignRed", Logo = "LogoCrown" } } })
		expect.deepEqual(company.cosmetics.worn, { Sign = "SignRed" })
		-- Roblox is asked about passes later: until then their looks stay on, but are not owned.
		local earned = Schema.normalize({ cosmetics = { worn = { Plate = "PlateRoad" } } })
		expect.deepEqual(earned.cosmetics.worn, { Plate = "PlateRoad" })

		local vip = Schema.normalize({ cosmetics = { worn = { Sign = "SignVip", Hat = "PaintVip" } } })
		expect.deepEqual(vip.cosmetics, { owned = {}, worn = { Sign = "SignVip" } })
	end)

	-- Equipment, districts and goals keep only known ids set to true.
	t.test("repairs id sets", function()
		local data = Schema.normalize({
			equipment = { Dolly = true, Jetpack = true, HandTruck = 1 },
			districts = { Commercial = true, Moon = true },
			objectives = { FirstJob = true, Nope = true },
		})
		expect.deepEqual(data.equipment, { Dolly = true })
		expect.deepEqual(data.districts, { Commercial = true })
		expect.deepEqual(data.objectives, { FirstJob = true })
	end)

	-- Employees: invalid entries dropped, duplicates removed, skill clamped, roster capped.
	t.test("repairs employees", function()
		local roster: { unknown } = {
			{ id = "a", role = "Mover", name = "Alex", skill = 7 },
			{ id = "a", role = "Mover", name = "Dup", skill = 1 },
			{ id = "b", role = "Wizard", name = "Merlin", skill = 1 },
			"junk",
			{ id = "c", role = "Driver", skill = 0 / 0 },
		}
		for index = 1, 20 do
			table.insert(roster, { id = `x{index}`, role = "Packer", name = "P", skill = 1 })
		end
		local data = Schema.normalize({ employees = roster })
		expect.equal(#data.employees, 8)
		expect.equal(data.employees[1].skill, 3)
		expect.equal(data.employees[2].id, "c")
		expect.equal(data.employees[2].skill, 1)
		expect.equal(data.employees[2].name, "Employee")
	end)

	-- Per-template stats keep only non-negative whole counts.
	t.test("repairs contract counts", function()
		local data = Schema.normalize({
			stats = { contractsByTemplate = { StarterMove = 3.7, FamilyMove = -1, [5] = 2 } },
		})
		expect.deepEqual(data.stats.contractsByTemplate, { StarterMove = 3 })
		expect.equal(data.stats.specialOrders, 0)
		expect.deepEqual(data.stats.bestRush, {})
	end)

	t.test("repairs rush records", function()
		local data = Schema.normalize({
			stats = { bestRush = { FamilyMove = 48, StarterMove = -1, OfficeMove = "9", [5] = 2 } },
		})
		expect.deepEqual(data.stats.bestRush, { FamilyMove = 48 })
	end)
end
