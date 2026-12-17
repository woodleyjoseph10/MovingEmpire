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
end
