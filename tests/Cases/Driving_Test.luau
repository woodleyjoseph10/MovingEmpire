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

	-- Pulling power fades toward top speed (smooth approach, no abrupt cap).
	t.test("acceleration tapers near top speed", function()
		local slow = Driving.step(0, 1, 0, 0.1, config)
		local fast = Driving.step(config.maxSpeed * 0.9, 1, 0, 0.1, config) - config.maxSpeed * 0.9
		expect.truthy(fast < slow)
		expect.truthy(fast > 0)
	end)

	-- Reverse builds speed at its own, gentler rate.
	t.test("reverse acceleration", function()
		local speed = Driving.step(0, -1, 0, 0.1, config)
		expect.equal(speed, -config.reverseAcceleration * 0.1)
	end)

	-- Braking through zero stops the truck instead of jumping straight into reverse.
	t.test("braking stops before reversing", function()
		local speed = Driving.step(1, -1, 0, 0.5, config)
		expect.equal(speed, 0)
		speed = Driving.step(speed, -1, 0, 0.1, config)
		expect.truthy(speed < 0)
	end)

	-- Low speed: yaw follows the turning circle (speed / radius).
	t.test("turning circle at low speed", function()
		local _, yaw = Driving.step(5, 1, 1, 0, config)
		expect.truthy(math.abs(math.abs(yaw) - 5 / config.turnRadius) < 1e-6)
	end)

	-- High speed: steering calms down to highSpeedSteer of the turn rate.
	t.test("calmer steering at top speed", function()
		local _, yaw = Driving.step(config.maxSpeed, 1, 1, 0, config)
		expect.truthy(math.abs(math.abs(yaw) - config.turnRate * config.highSpeedSteer) < 1e-6)
	end)

	t.test("approach moves toward the target without overshoot", function()
		expect.equal(Driving.approach(0, 1, 0.25), 0.25)
		expect.equal(Driving.approach(0.9, 1, 0.25), 1)
		expect.equal(Driving.approach(0, -1, 0.25), -0.25)
	end)

	-- Every truck: sane handling numbers, drive forces the server's MaxForce (mass * 60) can
	-- deliver even with the largest speed bonus (x2), and bigger trucks are not just better.
	t.test("fleet handling is consistent", function()
		local fleet = Vehicles.list()
		for _, truck in fleet do
			for _, value in { truck.maxSpeed, truck.reverseSpeed, truck.acceleration, truck.reverseAcceleration } do
				expect.truthy(value > 0)
			end
			expect.truthy(truck.reverseSpeed < truck.maxSpeed)
			expect.truthy(truck.braking > truck.acceleration)
			expect.truthy(truck.braking <= 60 and truck.acceleration * 2 <= 60)
			expect.truthy(truck.highSpeedSteer > 0 and truck.highSpeedSteer <= 1)
			expect.truthy(truck.turnRadius > 0 and truck.steerResponse > 0 and truck.yawResponse > 0)
		end
		for index = 2, #fleet do
			local smaller, bigger = fleet[index - 1], fleet[index]
			if bigger.scale > smaller.scale then
				expect.truthy(bigger.turnRadius > smaller.turnRadius)
				expect.truthy(bigger.acceleration <= smaller.acceleration)
			end
		end
	end)
end
