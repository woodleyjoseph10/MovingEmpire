--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Driving: the arcade speed/steer model.
-- Contract: speed approaches the throttle target at the configured rates and never exceeds
-- max/reverse speed; no steering when stopped; steering flips in reverse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Driving = require(ReplicatedStorage.Shared.Logic.Driving)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local config = Vehicles.get(Vehicles.STARTER_ID)
	assert(config, "starter truck definition missing")

	-- Full throttle accelerates at the acceleration rate.
	t.test("accelerates", function()
		local speed = Driving.step(0, 1, 0, 1, config)
		expect.equal(speed, config.acceleration)
	end)

	-- Speed is capped at maxSpeed.
	t.test("capped at max speed", function()
		local speed = 0
		for _ = 1, 100 do
			speed = Driving.step(speed, 1, 0, 0.5, config)
		end
		expect.equal(speed, config.maxSpeed)
	end)

	-- Reverse is capped at reverseSpeed.
	t.test("reverse is capped", function()
		local speed = 0
		for _ = 1, 100 do
			speed = Driving.step(speed, -1, 0, 0.5, config)
		end
		expect.equal(speed, -config.reverseSpeed)
	end)

	-- Pressing against the direction of travel brakes (faster than accelerating).
	t.test("brakes", function()
		local speed = Driving.step(30, -1, 0, 0.1, config)
		expect.equal(speed, 30 - config.braking * 0.1)
	end)

	-- No throttle coasts down to zero and stops there.
	t.test("coasts to a stop", function()
		local speed = 4
		for _ = 1, 20 do
			speed = Driving.step(speed, 0, 0, 0.5, config)
		end
		expect.equal(speed, 0)
	end)

	-- A stopped truck does not turn.
	t.test("no steering when stopped", function()
		local _, yaw = Driving.step(0, 0, 1, 0.1, config)
		expect.equal(yaw, 0)
	end)

	-- Steering right (positive steer) turns clockwise (negative yaw) going forward...
	t.test("steer right forward", function()
		local _, yaw = Driving.step(20, 1, 1, 0.1, config)
		expect.truthy(yaw < 0)
	end)

	-- ...and the other way in reverse.
	t.test("steer right reversing", function()
		local _, yaw = Driving.step(-10, -1, 1, 0.1, config)
		expect.truthy(yaw > 0)
	end)

	-- Out-of-range inputs are clamped.
	t.test("inputs are clamped", function()
		local speed = Driving.step(0, 50, 0, 1, config)
		expect.equal(speed, config.acceleration)
	end)
end
