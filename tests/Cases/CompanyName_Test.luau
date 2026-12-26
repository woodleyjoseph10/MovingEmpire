--!strict
-- Tests for ReplicatedStorage.Shared.Logic.CompanyName and the Rename request.
-- Contract: spaces are tidied, "" stays "", and anything too short, too long or not plain text is refused.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CompanyName = require(ReplicatedStorage.Shared.Logic.CompanyName)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("tidies spaces", function()
		expect.equal(CompanyName.clean("  Big   Box Movers "), "Big Box Movers")
		expect.equal(CompanyName.clean("   "), "")
	end)

	t.test("counts letters, not bytes", function()
		expect.equal(CompanyName.clean("Mö"), nil)
		expect.equal(CompanyName.clean("Möb"), "Möb")
		expect.equal(CompanyName.clean(string.rep("ö", CompanyName.MAX)), string.rep("ö", CompanyName.MAX))
		expect.equal(CompanyName.clean(string.rep("ö", CompanyName.MAX + 1)), nil)
	end)

	t.test("refuses what is no plain text", function()
		expect.equal(CompanyName.clean("Two\nlines"), nil)
		expect.equal(CompanyName.clean("Bad \255\254 bytes"), nil)
		expect.equal(CompanyName.clean(string.rep(" ", 1000)), nil)
	end)

	t.test("a rename request carries a clean name", function()
		local result = Schemas.CompanyAction({ action = "Rename", id = " Acme  Moving " })
		expect.truthy(result.ok and result.value.id == "Acme Moving")
		expect.truthy(Schemas.CompanyAction({ action = "Rename", id = "" }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "Rename", id = "ab" }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "Rename", id = 5 }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "WearLook", id = "" }).ok)
	end)
end
