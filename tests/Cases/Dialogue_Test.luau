--!strict
-- Tests for the customer's lines (Shared.Logic.Dialogue).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Dialogue = require(ReplicatedStorage.Shared.Logic.Dialogue)

	local context: Dialogue.Context = {
		customerName = "Maya",
		destinationName = "Oak Street",
		items = { { noun = "box", count = 3 } },
		furniture = false,
	}

	t.test("talk introduces the job with the item count and destination", function()
		expect.equal(
			Dialogue.talk("Accepted", context),
			"I need 3 boxes moved to Oak Street. Please handle them with care!"
		)
		local crate = table.clone(context)
		crate.items = { { noun = "crate", count = 1 } }
		expect.equal(
			Dialogue.talk("Loading", crate),
			"I need 1 crate moved to Oak Street. Please handle them with care!"
		)
	end)

	t.test("furniture jobs list each piece and give the packing tip", function()
		local home = table.clone(context)
		home.items = { { noun = "sofa", count = 1 }, { noun = "armchair", count = 1 }, { noun = "box", count = 4 } }
		home.furniture = true
		expect.equal(
			Dialogue.talk("Accepted", home),
			"I need a sofa, an armchair and 4 boxes moved to Oak Street. Load the big pieces first, they take the most room!"
		)
		expect.equal(Dialogue.listItems({ { noun = "bookshelf", count = 2 } }, true), "2 bookshelves")
		expect.equal(Dialogue.listItems({}, false), "a few things")
	end)

	t.test("reactions cover the move and stay quiet otherwise", function()
		expect.equal(Dialogue.reaction("InTransit", context), "That's everything! I'll meet you at Oak Street.")
		expect.truthy(Dialogue.reaction("Completed", context))
		expect.equal(Dialogue.reaction("Accepted", context), nil)
	end)

	t.test("names are picked within the list for any seed", function()
		expect.equal(Dialogue.pickName(0), Dialogue.NAMES[1])
		expect.equal(Dialogue.pickName(#Dialogue.NAMES), Dialogue.NAMES[1])
		expect.equal(Dialogue.pickName(-1), Dialogue.NAMES[2])
	end)
end
