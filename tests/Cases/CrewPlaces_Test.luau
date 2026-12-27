--!strict
-- Tests for Shared.Logic.CrewPlaces: every crew member of a full roster gets a place of their own, and roles
-- work at the place that is theirs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrewPlaces = require(ReplicatedStorage.Shared.Logic.CrewPlaces)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	t.test("a full roster fits, whatever its roles", function()
		for id in Employees.ROLES do
			local places, seen = CrewPlaces.assign(table.create(Employees.MAX_ROSTER, id)), {}
			t.expect.equal(#places, Employees.MAX_ROSTER)
			for _, place in places do
				assert(place, `{id}: nobody goes without a place`)
				assert(not seen[place], `{id}: a place is used twice`)
				seen[place] = true
			end
		end
	end)

	t.test("roles get their own place first, wherever they are in the roster", function()
		local places = CrewPlaces.assign({ "Mover", "Mover", "Dispatcher", "Driver" })
		local roles = {}
		for index, place in places do
			roles[index] = if place then place.role or "any" else "none"
		end
		t.expect.equal(table.concat(roles, " "), "Mover any Dispatcher Driver")
	end)

	t.test("one too many finds no place", function()
		local places = CrewPlaces.assign(table.create(#CrewPlaces.PLACES + 1, "Mover"))
		t.expect.equal(places[#places], false)
	end)

	t.test("the first ones go to a job, the Dispatcher stays", function()
		local going = CrewPlaces.onJob({ "Dispatcher", "Mover", "Packer", "Driver", "Mover" }, 3)
		t.expect.deepEqual(going, { [2] = true, [3] = true, [4] = true })
		t.expect.deepEqual(CrewPlaces.onJob({ "Mover" }, 0), {})
	end)
end
