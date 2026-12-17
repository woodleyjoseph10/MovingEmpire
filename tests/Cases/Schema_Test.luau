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
end
