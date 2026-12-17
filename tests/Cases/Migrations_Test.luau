--!strict
-- Tests for ServerScriptService.Server.Data.Migrations.
-- Contract: applies steps in order up to the target; missing version means v1; refuses
-- profiles newer than the target, invalid versions, missing steps and failing steps.
-- apply() changes the profile only if every step succeeds. Shipped step v1 -> v2 moves
-- company.xp to company.totalXp and derives the level, leaving stats alone.
local ServerScriptService = game:GetService("ServerScriptService")

local Migrations = require(ServerScriptService.Server.Data.Migrations)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schema = require(ServerScriptService.Server.Data.Schema)

type RawTable = { [unknown]: unknown }

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local steps: { [number]: Migrations.Step } = {
		[1] = function(data: RawTable)
			data.cash = data.money
			data.money = nil
		end,
		[2] = function(data: RawTable)
			data.cash = (data.cash :: number) * 10
		end,
	}

	-- Steps run in order from the stored version to the target.
	t.test("runs steps in order", function()
		local data: RawTable = { version = 1, money = 5 }
		local result = Migrations.run(data, 3, steps)
		expect.truthy(result.ok)
		expect.equal(data.version, 3)
		expect.equal(data.cash, 50)
		expect.equal(data.money, nil)
	end)

	-- Only the remaining steps run for a partially migrated profile.
	t.test("starts from stored version", function()
		local data: RawTable = { version = 2, cash = 7 }
		expect.truthy(Migrations.run(data, 3, steps).ok)
		expect.equal(data.cash, 70)
	end)

	-- A profile already at the target is unchanged.
	t.test("no-op at target version", function()
		local data: RawTable = { version = 3, cash = 1 }
		expect.truthy(Migrations.run(data, 3, steps).ok)
		expect.equal(data.cash, 1)
	end)

	-- Missing version is treated as version 1.
	t.test("missing version means v1", function()
		local data: RawTable = { money = 2 }
		expect.truthy(Migrations.run(data, 2, steps).ok)
		expect.equal(data.cash, 2)
		expect.equal(data.version, 2)
	end)

	-- A profile written by a newer server is refused.
	t.test("refuses newer profiles", function()
		local data: RawTable = { version = 9 }
		expect.falsy(Migrations.run(data, 3, steps).ok)
		expect.equal(data.version, 9)
	end)

	-- Garbage versions are refused.
	t.test("refuses invalid versions", function()
		for _, version in { "1", 0, -1, 1.5, 0 / 0 } :: { unknown } do
			expect.falsy(Migrations.run({ version = version }, 3, steps).ok)
		end
	end)

	-- A gap in the step list is refused rather than skipped.
	t.test("refuses missing steps", function()
		expect.falsy(Migrations.run({ version = 1 }, 3, { [2] = steps[2] }).ok)
	end)

	-- A step that errors is reported, not propagated.
	t.test("reports failing steps", function()
		local result = Migrations.run({ version = 1 }, 2, {
			[1] = function()
				error("boom")
			end,
		})
		expect.falsy(result.ok)
	end)

	-- The shipped step list matches the current schema version.
	t.test("shipped steps reach Schema.VERSION", function()
		for version = 1, Schema.VERSION - 1 do
			expect.truthy(Migrations.STEPS[version] ~= nil)
		end
	end)

	local function v1Profile(): RawTable
		return {
			version = 1,
			money = 4200,
			company = { name = "Acme", level = 1, xp = 900, foundedAt = 1700000000 },
			stats = { contractsCompleted = 36, contractsFailed = 2, lifetimeEarnings = 10800 },
			tutorial = { step = 3, completed = true, skipped = false },
			settings = { musicVolume = 0.2 },
		}
	end

	-- v1 -> v2 keeps every XP point as lifetime XP and derives the level from it.
	t.test("v1 -> v2 moves xp to totalXp", function()
		local data = v1Profile()
		local result = Migrations.run(data, 2)
		expect.truthy(result.ok)
		expect.equal(data.version, 2)
		local company = data.company :: RawTable
		expect.equal(company.totalXp, 900)
		expect.equal(company.xp, nil)
		expect.equal(company.level, 5) -- 825 <= 900 < 1310
		expect.equal(company.name, "Acme")
		expect.equal(company.foundedAt, 1700000000)
	end)

	-- Money, stats, tutorial and settings are not touched by the migration.
	t.test("v1 -> v2 preserves money and statistics", function()
		local data = v1Profile()
		expect.truthy(Migrations.run(data, 2).ok)
		expect.equal(data.money, 4200)
		expect.deepEqual(data.stats, { contractsCompleted = 36, contractsFailed = 2, lifetimeEarnings = 10800 })
		expect.deepEqual(data.tutorial, { step = 3, completed = true, skipped = false })
		expect.deepEqual(data.settings, { musicVolume = 0.2 })
	end)

	-- A stored v1 level that disagrees with XP is replaced by the derived one.
	t.test("v1 -> v2 derives level from xp", function()
		local data = v1Profile();
		(data.company :: RawTable).level = 40
		expect.truthy(Migrations.run(data, 2).ok)
		expect.equal((data.company :: RawTable).level, 5)
	end)

	-- Missing or malformed legacy XP becomes 0 XP at level 1; fractions are floored.
	t.test("v1 -> v2 handles missing and malformed xp", function()
		local cases: { [number]: { value: unknown, expected: number } } = {
			{ value = nil, expected = 0 },
			{ value = "900", expected = 0 },
			{ value = -40, expected = 0 },
			{ value = 0 / 0, expected = 0 },
			{ value = math.huge, expected = 0 },
			{ value = { 1 }, expected = 0 },
			{ value = 61.9, expected = 61 },
		}
		for _, case in cases do
			local data = v1Profile();
			(data.company :: RawTable).xp = case.value
			expect.truthy(Migrations.run(data, 2).ok)
			local company = data.company :: RawTable
			expect.equal(company.totalXp, case.expected)
			expect.equal(company.level, if case.expected >= 60 then 2 else 1)
			expect.equal(company.xp, nil)
		end
	end)

	-- A missing or broken company section is left for Schema.normalize to rebuild.
	t.test("v1 -> v2 tolerates a broken company section", function()
		for _, company in { nil, "Acme", 5 } :: { unknown } do
			local data: RawTable = { version = 1, company = company, money = 10 }
			expect.truthy(Migrations.run(data, 2).ok)
			local normalized = Schema.normalize(data)
			expect.equal(normalized.company.totalXp, 0)
			expect.equal(normalized.company.level, 1)
			expect.equal(normalized.money, 10)
		end
	end)

	-- apply(): a failing step leaves the loaded profile exactly as it was.
	t.test("apply leaves the profile untouched on failure", function()
		local data = v1Profile()
		local before = v1Profile()
		local result = Migrations.apply(data, 3, {
			[1] = Migrations.STEPS[1],
			[2] = function()
				error("boom")
			end,
		})
		expect.falsy(result.ok)
		expect.deepEqual(data, before)
	end)

	-- apply(): a step that changes nested tables before failing does not leak those changes.
	t.test("apply discards partial nested changes", function()
		local data = v1Profile()
		local result = Migrations.apply(data, 2, {
			[1] = function(working: RawTable)
				(working.stats :: RawTable).lifetimeEarnings = 0
				working.money = nil
				error("half way")
			end,
		})
		expect.falsy(result.ok)
		expect.equal(data.money, 4200)
		expect.equal((data.stats :: RawTable).lifetimeEarnings, 10800)
		expect.equal(data.version, 1)
	end)

	-- apply(): success replaces the contents of the same table.
	t.test("apply migrates in place on success", function()
		local data = v1Profile()
		local result = Migrations.apply(data, 2)
		expect.truthy(result.ok)
		expect.equal(data.version, 2)
		expect.equal((data.company :: RawTable).totalXp, 900)
	end)

	-- A v2 profile meets an older (v1) server: refused and left unchanged.
	t.test("apply refuses newer profiles unchanged", function()
		local data: RawTable = { version = 2, company = { totalXp = 500, level = 4 } }
		local result = Migrations.apply(data, 1)
		expect.falsy(result.ok)
		expect.deepEqual(data, { version = 2, company = { totalXp = 500, level = 4 } })
	end)

	-- Full load path for a v1 profile: migrate then normalize, nothing reported as repaired.
	t.test("v1 profile loads cleanly as v2", function()
		local data = v1Profile()
		expect.truthy(Migrations.apply(data, Schema.VERSION).ok)
		local profile, repairs = Schema.normalize(data)
		expect.equal(#repairs, 0)
		expect.equal(profile.version, Schema.VERSION)
		expect.equal(profile.company.totalXp, 900)
		expect.equal(profile.company.level, 5)
		expect.equal(profile.stats.lifetimeEarnings, 10800)
		expect.equal(profile.stats.contractsCompleted, 36)
	end)
end
