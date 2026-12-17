--!strict
-- Tests for ServerScriptService.Server.Data.Migrations.
-- Contract: applies steps in order up to the target; missing version means v1; refuses
-- profiles newer than the target, invalid versions, missing steps and failing steps.
local ServerScriptService = game:GetService("ServerScriptService")

local Migrations = require(ServerScriptService.Server.Data.Migrations)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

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
		local Schema = require(ServerScriptService.Server.Data.Schema)
		for version = 1, Schema.VERSION - 1 do
			expect.truthy(Migrations.STEPS[version] ~= nil)
		end
	end)
end
