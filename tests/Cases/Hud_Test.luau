--!strict
-- Tests for the client HUD's pure money formatter (StarterPlayerScripts.Client.UI.Hud).
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Hud = require(StarterPlayer.StarterPlayerScripts.Client.UI.Hud)

	-- Groups thousands with commas and prefixes a dollar sign.
	t.test("formats with separators", function()
		expect.equal(Hud.formatMoney(0), "$0")
		expect.equal(Hud.formatMoney(999), "$999")
		expect.equal(Hud.formatMoney(1000), "$1,000")
		expect.equal(Hud.formatMoney(1234567), "$1,234,567")
		expect.equal(Hud.formatMoney(100000), "$100,000")
	end)

	-- Drops fractions rather than rounding up.
	t.test("floors fractions", function()
		expect.equal(Hud.formatMoney(1999.99), "$1,999")
	end)

	local function company(level: number, into: number, need: number, total: number, isMax: boolean)
		return {
			name = "",
			level = level,
			totalXp = total,
			xpIntoLevel = into,
			xpForLevel = need,
			isMaxLevel = isMax,
			contractsCompleted = 0,
			lifetimeEarnings = 0,
		}
	end

	-- Level and XP text for the progress display.
	t.test("formats level and XP", function()
		expect.equal(Hud.formatLevel(company(3, 40, 250, 250, false)), "Level 3")
		expect.equal(Hud.formatXp(company(3, 40, 250, 250, false)), "40 / 250 XP")
		expect.equal(Hud.formatXp(company(12, 1200, 1500, 9000, false)), "1,200 / 1,500 XP")
		expect.equal(Hud.formatLevel(company(100, 0, 0, 1234567, true)), "Level 100 (max)")
		expect.equal(Hud.formatXp(company(100, 0, 0, 1234567, true)), "1,234,567 XP")
	end)

	-- Bar fill is the share of the current level, full at the cap.
	t.test("XP bar fraction", function()
		expect.equal(Hud.xpFraction(company(1, 0, 60, 0, false)), 0)
		expect.equal(Hud.xpFraction(company(2, 75, 150, 135, false)), 0.5)
		expect.equal(Hud.xpFraction(company(100, 0, 0, 5, true)), 1)
		expect.equal(Hud.xpFraction(company(2, 999, 150, 0, false)), 1)
	end)
end
