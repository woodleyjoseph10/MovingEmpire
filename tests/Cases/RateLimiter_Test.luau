--!strict
-- Tests for ServerScriptService.Server.Net.RateLimiter (token bucket, injected clock).
local ServerScriptService = game:GetService("ServerScriptService")

local RateLimiter = require(ServerScriptService.Server.Net.RateLimiter)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function makeClock()
		local now = 0
		return function(): number
			return now
		end, function(seconds: number)
			now += seconds
		end
	end

	-- A full bucket allows a burst of `capacity` calls, then refuses.
	t.test("allows burst then refuses", function()
		local clock = makeClock()
		local limiter = RateLimiter.new(3, 1, clock)
		expect.truthy(limiter:allow(1))
		expect.truthy(limiter:allow(1))
		expect.truthy(limiter:allow(1))
		expect.falsy(limiter:allow(1))
	end)

	-- Tokens refill over time.
	t.test("refills over time", function()
		local clock, advance = makeClock()
		local limiter = RateLimiter.new(1, 2, clock)
		expect.truthy(limiter:allow(1))
		expect.falsy(limiter:allow(1))
		advance(0.5)
		expect.truthy(limiter:allow(1))
	end)

	-- Refill never exceeds capacity.
	t.test("refill is capped at capacity", function()
		local clock, advance = makeClock()
		local limiter = RateLimiter.new(2, 10, clock)
		advance(100)
		expect.truthy(limiter:allow(1))
		expect.truthy(limiter:allow(1))
		expect.falsy(limiter:allow(1))
	end)

	-- Keys are independent.
	t.test("keys are independent", function()
		local clock = makeClock()
		local limiter = RateLimiter.new(1, 1, clock)
		expect.truthy(limiter:allow(1))
		expect.truthy(limiter:allow(2))
		expect.falsy(limiter:allow(1))
	end)

	-- Removing a key resets it.
	t.test("remove resets a key", function()
		local clock = makeClock()
		local limiter = RateLimiter.new(1, 1, clock)
		expect.truthy(limiter:allow(1))
		limiter:remove(1)
		expect.truthy(limiter:allow(1))
	end)

	-- Invalid configuration is refused.
	t.test("rejects invalid config", function()
		expect.throws(function()
			RateLimiter.new(0, 1)
		end)
		expect.throws(function()
			RateLimiter.new(1, 0)
		end)
	end)
end
