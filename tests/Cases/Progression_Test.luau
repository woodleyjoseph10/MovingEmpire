--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Progression: the company level curve.
-- Contract: xpToNext follows round5(60 * L^1.3) up to MAX_LEVEL; the level is always derived
-- from total XP; invalid XP counts as 0; one award can cross several levels.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local curve = Progression.getCurve()

	-- The shipped curve's first steps, rounded to multiples of 5.
	t.test("curve values", function()
		expect.equal(Progression.xpToNext(1), 60)
		expect.equal(Progression.xpToNext(2), 150)
		expect.equal(Progression.xpToNext(3), 250)
		expect.equal(Progression.xpToNext(4), 365)
		expect.equal(Progression.xpToNext(5), 485)
		expect.equal(Progression.xpToNext(10), 1195)
		for level = 1, curve.MAX_LEVEL - 1 do
			local step = Progression.xpToNext(level)
			expect.equal(step % 5, 0)
			expect.truthy(step >= Progression.xpToNext(math.max(1, level - 1)))
		end
	end)

	-- A new player's very first job ends with a level-up.
	t.test("the first job and its goal give level 2", function()
		local first = Objectives.LIST[1]
		expect.equal(first.id, "FirstJob")
		expect.truthy(Progression.levelFor(Contracts.STARTER.xp + first.rewardXp) >= 2)
	end)

	-- No next level at the cap; invalid levels behave as level 1.
	t.test("xpToNext at cap and invalid levels", function()
		expect.equal(Progression.xpToNext(curve.MAX_LEVEL), 0)
		expect.equal(Progression.xpToNext(curve.MAX_LEVEL + 50), 0)
		for _, level in { 0, -3, 0 / 0, math.huge, -math.huge } do
			expect.equal(Progression.xpToNext(level), 60)
		end
		expect.equal(Progression.xpToNext(2.9), 150)
	end)

	-- Cumulative thresholds are sums of the steps.
	t.test("total XP per level", function()
		expect.equal(Progression.totalXpFor(1), 0)
		expect.equal(Progression.totalXpFor(2), 60)
		expect.equal(Progression.totalXpFor(3), 210)
		expect.equal(Progression.totalXpFor(5), 825)
		local sum = 0
		for level = 1, curve.MAX_LEVEL - 1 do
			sum += Progression.xpToNext(level)
			expect.equal(Progression.totalXpFor(level + 1), sum)
		end
	end)

	-- Exactly at a threshold is the new level; one XP short is the old one.
	t.test("level boundaries", function()
		expect.equal(Progression.levelFor(0), 1)
		expect.equal(Progression.levelFor(59), 1)
		expect.equal(Progression.levelFor(60), 2)
		expect.equal(Progression.levelFor(209), 2)
		expect.equal(Progression.levelFor(210), 3)
		for level = 2, curve.MAX_LEVEL do
			local threshold = Progression.totalXpFor(level)
			expect.equal(Progression.levelFor(threshold), level)
			expect.equal(Progression.levelFor(threshold - 1), level - 1)
		end
	end)

	-- XP past the last threshold stays at the cap.
	t.test("level cap", function()
		expect.equal(Progression.levelFor(curve.MAX_TOTAL_XP), curve.MAX_LEVEL)
		local top = Progression.progress(curve.MAX_TOTAL_XP)
		expect.truthy(top.isMaxLevel)
		expect.equal(top.xpForLevel, 0)
		expect.equal(top.xpIntoLevel, 0)
	end)

	-- Zero, negative, fractional, NaN and infinite XP.
	t.test("invalid XP inputs", function()
		expect.equal(Progression.levelFor(0), 1)
		expect.equal(Progression.levelFor(-100), 1)
		expect.equal(Progression.levelFor(0 / 0), 1)
		expect.equal(Progression.levelFor(math.huge), 1)
		expect.equal(Progression.levelFor(-math.huge), 1)
		expect.equal(Progression.levelFor(59.99), 1)
		expect.equal(Progression.levelFor(60.5), 2)
		expect.equal(Progression.sanitizeXp("50"), 0)
		expect.equal(Progression.sanitizeXp(nil), 0)
		expect.equal(Progression.sanitizeXp(12.7), 12)
		expect.equal(Progression.sanitizeXp(curve.MAX_TOTAL_XP * 10), curve.MAX_TOTAL_XP)
	end)

	-- progress() splits total XP into the current level's share.
	t.test("progress within a level", function()
		local p = Progression.progress(100)
		expect.equal(p.level, 2)
		expect.equal(p.totalXp, 100)
		expect.equal(p.xpIntoLevel, 40)
		expect.equal(p.xpForLevel, 150)
		expect.falsy(p.isMaxLevel)
		local start = Progression.progress(0)
		expect.equal(start.level, 1)
		expect.equal(start.xpIntoLevel, 0)
		expect.equal(start.xpForLevel, 60)
	end)

	-- A single award reports the level before and after, across several thresholds.
	t.test("award crossing several levels", function()
		local total, before, after = Progression.award(50, 800)
		expect.equal(total, 850)
		expect.equal(before, 1)
		expect.equal(after, 5)
		local _, b2, a2 = Progression.award(0, 25)
		expect.equal(b2, 1)
		expect.equal(a2, 1)
		local _, b3, a3 = Progression.award(35, 25)
		expect.equal(b3, 1)
		expect.equal(a3, 2)
	end)

	-- Invalid awards add nothing.
	t.test("award ignores invalid amounts", function()
		for _, amount in { 0, -10, 0 / 0, math.huge, -math.huge } do
			local total, before, after = Progression.award(70, amount)
			expect.equal(total, 70)
			expect.equal(before, after)
		end
		expect.equal((Progression.award(0, 10.8)), 10)
		expect.equal((Progression.award(curve.MAX_TOTAL_XP - 1, 100)), curve.MAX_TOTAL_XP)
	end)

	-- The curve comes from config: a different curve re-derives levels from the same XP.
	t.test("configurable curve", function()
		local ok, err = pcall(function()
			Progression.setCurve({ BASE = 100, EXPONENT = 1, ROUND_TO = 10, MAX_LEVEL = 5, MAX_TOTAL_XP = 1e6 })
			expect.equal(Progression.xpToNext(1), 100)
			expect.equal(Progression.xpToNext(3), 300)
			expect.equal(Progression.levelFor(299), 2)
			expect.equal(Progression.levelFor(300), 3)
			expect.equal(Progression.levelFor(1e6), 5)
		end)
		Progression.setCurve(Progression.DEFAULT_CURVE)
		expect.equal(Progression.xpToNext(1), 60)
		if not ok then
			error(err, 0)
		end
	end)
end
