--!strict
-- Tests for the job board's pure helpers (StarterPlayerScripts.Client.UI.ContractPanel).
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local ContractPanel = require(StarterPlayer.StarterPlayerScripts.Client.UI.ContractPanel)

	-- Difficulty counts pay weight (box 1, sofa 3): up to 3, 11, 20, then more; fragile adds one.
	t.test("difficulty grows with cargo and fragile items", function()
		expect.equal(ContractPanel.difficulty("StarterMove"), 1)
		expect.equal(ContractPanel.difficulty("NeighborhoodMove"), 2)
		expect.equal(ContractPanel.difficulty("FamilyMove"), 3)
		expect.equal(ContractPanel.difficulty("OfficeMove"), 4)
		-- Weight 28 (4 stars) plus fragile, capped at 5.
		expect.equal(ContractPanel.difficulty("EstateMove"), 5)
		expect.equal(ContractPanel.difficulty("NoSuchJob"), 1)
	end)

	t.test("cargo text lists each item kind", function()
		expect.equal(ContractPanel.cargoText("StarterMove"), "📦 ×3")
		expect.equal(ContractPanel.cargoText("NeighborhoodMove"), "🛋️ ×1  💺 ×1  📦 ×4")
		expect.equal(
			ContractPanel.cargoText("ShopRelocation"),
			"🖥️ ×1  📚 ×1  🗂️ ×1  🗄️ ×4  📦 ×2"
		)
	end)

	t.test("stars always show five", function()
		expect.equal(ContractPanel.stars(2), "★★☆☆☆")
	end)
end
