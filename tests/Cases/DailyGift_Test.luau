--!strict
-- Tests for Shared.Logic.DailyGift: once a day, growing with days in a row, back to the start after a missed day.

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
			expect.truthy(offer.money >= last and offer.tomorrow >= offer.money)
			last = offer.money
			saved = { day = day, streak = offer.streak }
			expect.equal(DailyGift.offer(saved, day, 3, 5), nil)
			expect.equal(DailyGift.offer(saved, day - 1, 3, 5), nil) -- a clock that runs back
		end
		local missed = DailyGift.offer(saved, 112, 3, 5)
		expect.equal(missed and missed.streak, 1)
	end)

	t.test("not for brand-new players", function()
		expect.equal(DailyGift.offer({ day = 0, streak = 0 }, 100, 1, 1), nil)
		expect.truthy(DailyGift.offer({ day = 0, streak = 0 }, 100, 1, 2) ~= nil)
	end)
end
