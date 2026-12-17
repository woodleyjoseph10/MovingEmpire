--!strict
-- Tests for ReplicatedStorage.Shared.Config.Settings: defaults must agree with definitions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local SettingsConfig = require(ReplicatedStorage.Shared.Config.Settings)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	-- Every definition's default equals the defaults() table, and vice versa.
	t.test("defaults match definitions", function()
		local defaults = SettingsConfig.defaults() :: { [string]: unknown }
		local count = 0
		for key, definition in SettingsConfig.DEFINITIONS do
			count += 1
			expect.equal(defaults[key], definition.default)
		end
		local defaultCount = 0
		for _ in defaults do
			defaultCount += 1
		end
		expect.equal(defaultCount, count)
	end)

	-- isKey accepts known keys only.
	t.test("isKey", function()
		expect.truthy(SettingsConfig.isKey("musicVolume"))
		expect.falsy(SettingsConfig.isKey("money"))
		expect.falsy(SettingsConfig.isKey(1))
	end)
end
