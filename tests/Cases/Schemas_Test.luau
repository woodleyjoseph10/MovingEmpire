--!strict
-- Tests for ReplicatedStorage.Shared.Net.Schemas: client -> server argument parsing.
-- Contract: only an exact { action = "SetSetting", key, value } table with a known key and a
-- value of the right type and range is accepted; everything else is rejected.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function rejects(value: unknown)
		local result = Schemas.PlayerAction(value)
		expect.falsy(result.ok)
	end

	-- A valid numeric setting is accepted and returned typed.
	t.test("accepts a valid volume", function()
		local result = Schemas.PlayerAction({ action = "SetSetting", key = "musicVolume", value = 0.25 })
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value.key, "musicVolume")
			expect.equal(result.value.value, 0.25)
		end
	end)

	-- A valid boolean setting is accepted.
	t.test("accepts a valid boolean", function()
		local result = Schemas.PlayerAction({ action = "SetSetting", key = "showHints", value = false })
		expect.truthy(result.ok)
	end)

	-- Range boundaries are inclusive.
	t.test("accepts range boundaries", function()
		expect.truthy(Schemas.PlayerAction({ action = "SetSetting", key = "sfxVolume", value = 0 }).ok)
		expect.truthy(Schemas.PlayerAction({ action = "SetSetting", key = "sfxVolume", value = 1 }).ok)
	end)

	-- Non-table payloads are rejected.
	t.test("rejects non-tables", function()
		rejects(nil)
		rejects(5)
		rejects("SetSetting")
		rejects(true)
	end)

	-- Unknown actions are rejected.
	t.test("rejects unknown action", function()
		rejects({ action = "GiveMoney", key = "musicVolume", value = 1 })
	end)

	-- Extra keys (e.g. an injected money field) are rejected.
	t.test("rejects extra keys", function()
		rejects({ action = "SetSetting", key = "musicVolume", value = 0.5, money = 1e9 })
	end)

	-- Non-string keys are rejected.
	t.test("rejects array-style payloads", function()
		rejects({ "SetSetting", "musicVolume", 0.5 })
	end)

	-- Unknown setting keys are rejected.
	t.test("rejects unknown setting key", function()
		rejects({ action = "SetSetting", key = "money", value = 1 })
	end)

	-- NaN, infinity and out-of-range numbers are rejected.
	t.test("rejects bad numbers", function()
		rejects({ action = "SetSetting", key = "musicVolume", value = 0 / 0 })
		rejects({ action = "SetSetting", key = "musicVolume", value = math.huge })
		rejects({ action = "SetSetting", key = "musicVolume", value = -0.01 })
		rejects({ action = "SetSetting", key = "musicVolume", value = 1.01 })
	end)

	-- Values of the wrong type are rejected.
	t.test("rejects wrong value types", function()
		rejects({ action = "SetSetting", key = "musicVolume", value = "0.5" })
		rejects({ action = "SetSetting", key = "showHints", value = 1 })
		rejects({ action = "SetSetting", key = "showHints" })
	end)

	-- Oversized tables are rejected before their contents are inspected.
	t.test("rejects oversized tables", function()
		local big: { [string]: number } = {}
		for i = 1, 100 do
			big["k" .. i] = i
		end
		rejects(big)
	end)
end
