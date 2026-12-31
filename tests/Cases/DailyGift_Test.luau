--!strict
-- Tests for Shared.Logic.DailyGift: once a day, growing with days in a row, back to the start after a missed day; every
-- throw pays for the dots it shows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyGift = require(ReplicatedStorage.Shared.Logic.DailyGift)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("once a day, more every day in a row", function()
		local saved: DailyGift.Saved = { day = 0, streak = 0 }
		local last = 0
		for day = 100, 110 do
			local offer = DailyGift.offer(saved, day, 3, 5)
			assert(offer, "a new day has a gift")
			expect.equal(offer.streak, day - 99)
			expect.truthy(offer.dot >= last and offer.tomorrow >= offer.dot)
			last = offer.dot
			saved = { day = day, streak = offer.streak }
			expect.equal(DailyGift.offer(saved, day, 3, 5), nil)
			expect.equal(DailyGift.offer(saved, day - 1, 3, 5), nil) -- a clock that runs back
		end
		local missed = DailyGift.offer(saved, 112, 3, 5)
		expect.equal(missed and missed.streak, 1)
	end)

	t.test("every throw pays its dots, doubles twice", function()
		local offer = DailyGift.offer({ day = 0, streak = 0 }, 100, 3, 5)
		assert(offer, "a new day has a roll")
		expect.equal(offer.dot, 40)
		local random, seen = Random.new(1), {}
		local sum, throws = 0, 6000
		for _ = 1, throws do
			local roll = DailyGift.roll(offer, random)
			local a, b = roll.dice[1], roll.dice[2]
			expect.equal(roll.dots, if a == b then 4 * a else a + b)
			expect.equal(roll.money, roll.dots * 40)
			seen[a * 10 + b] = true
			sum += roll.dots
		end
		local kinds = 0
		for _ in seen do
			kinds += 1
		end
		expect.equal(kinds, 36)
		expect.truthy(math.abs(sum / throws - 49 / 6) < 0.25) -- 8.17 dots on average
	end)

	t.test("the time until the next roll", function()
		expect.equal(DailyGift.countdown(86400 * 5), "24h 0m")
		expect.equal(DailyGift.countdown(86400 * 5 + 1), "24h 0m")
		expect.equal(DailyGift.countdown(86400 * 6 - 5 * 3600 - 12 * 60), "5h 12m")
		expect.equal(DailyGift.countdown(86400 * 6 - 3600), "1h 0m")
		expect.equal(DailyGift.countdown(86400 * 6 - 3540), "59m")
		expect.equal(DailyGift.countdown(86400 * 6 - 1), "1m")
	end)

	t.test("not for brand-new players", function()
		expect.equal(DailyGift.offer({ day = 0, streak = 0 }, 100, 1, 1), nil)
		expect.truthy(DailyGift.offer({ day = 0, streak = 0 }, 100, 1, 2) ~= nil)
	end)
end
