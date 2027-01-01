--!strict
-- Tests for the pieces a title is drawn in (StarterPlayerScripts.Client.UI.Language).
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Language = require(StarterPlayer.StarterPlayerScripts.Client.UI.Language)

	t.test("without a translation the English text stays", function()
		expect.equal(Language.text("Take job"), "Take job")
		expect.equal(Language.join({ "Pay $5", "Bonus +$1" }, " · "), "Pay $5 · Bonus +$1")
	end)

	t.test("a title is drawn letter by letter, but not in joined scripts", function()
		expect.equal(table.concat(Language.letters("AÜF!"), "|"), "A|Ü|F|!")
		expect.equal(#Language.letters("レベル"), 3)
		expect.equal(#Language.letters("مستوى"), 1)
		expect.equal(#Language.letters("เลเวล"), 1)
	end)

	t.test("longer words need more room", function()
		expect.equal(Language.width("AUFTRAG FERTIG!") > Language.width("JOB DONE!"), true)
	end)
end
