--!strict
-- Tests for ReplicatedStorage.Shared.Logic.ObjectiveLogic: the company goal chain.
-- Contract: the current goal is the first not completed; progress is clamped to the goal;
-- each kind reads the right fact.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ObjectiveLogic = require(ReplicatedStorage.Shared.Logic.ObjectiveLogic)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function facts(): ObjectiveLogic.Facts
		return {
			contracts = 0,
			byTemplate = {},
			special = 0,
			level = 1,
			vehicles = 1,
			equipment = 0,
			employees = 0,
			districts = { Residential = true },
		}
	end

	-- A fresh company starts on the first goal.
	t.test("first goal is current", function()
		local current = ObjectiveLogic.current({})
		expect.truthy(current ~= nil)
		if current then
			expect.equal(current.id, Objectives.LIST[1].id)
		end
	end)

	-- Completed goals are skipped in order; all done = nil.
	t.test("skips completed goals", function()
		local done = { [Objectives.LIST[1].id] = true }
		local current = ObjectiveLogic.current(done)
		expect.truthy(current ~= nil)
		if current then
			expect.equal(current.id, Objectives.LIST[2].id)
		end
		local all: { [string]: boolean } = {}
		for _, objective in Objectives.LIST do
			all[objective.id] = true
		end
		expect.equal(ObjectiveLogic.current(all), nil)
		expect.equal(ObjectiveLogic.countDone(all), #Objectives.LIST)
	end)

	-- Each kind reads its own fact and progress never passes the goal.
	t.test("progress per kind", function()
		local f = facts()
		f.contracts = 7
		f.byTemplate.FamilyMove = 1
		f.special = 2
		f.level = 4
		f.equipment = 2
		f.districts.Commercial = true
		local first = Objectives.get("FirstJob")
		local family = Objectives.get("FamilyTwo")
		local special = Objectives.get("SpecialThree")
		local level3 = Objectives.get("Level3")
		local equipment = Objectives.get("FirstEquipment")
		local commercial = Objectives.get("UnlockCommercial")
		local downtown = Objectives.get("UnlockDowntown")
		assert(first and family and special and level3 and equipment and commercial and downtown, "objectives exist")
		expect.deepEqual({ ObjectiveLogic.progress(first, f) }, { 1, 1 })
		expect.deepEqual({ ObjectiveLogic.progress(family, f) }, { 1, 2 })
		expect.deepEqual({ ObjectiveLogic.progress(special, f) }, { 2, 3 })
		expect.truthy(ObjectiveLogic.isMet(level3, f))
		expect.truthy(ObjectiveLogic.isMet(equipment, f))
		expect.truthy(ObjectiveLogic.isMet(commercial, f))
		expect.falsy(ObjectiveLogic.isMet(downtown, f))
	end)

	-- Goal ids are unique and template goals name real templates.
	t.test("goal chain is well formed", function()
		local seen: { [string]: boolean } = {}
		for _, objective in Objectives.LIST do
			expect.falsy(seen[objective.id])
			seen[objective.id] = true
			expect.truthy(objective.goal >= 1)
			expect.truthy(objective.rewardMoney >= 0)
			if objective.kind == "template" or objective.kind == "district" then
				expect.truthy(objective.target ~= nil)
			end
		end
	end)
end
