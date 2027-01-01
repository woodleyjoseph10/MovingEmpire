--!strict
-- The company's goal chain. Players work on one goal at a time, in this order; each pays a
-- reward when it is met (the server checks, Shared.Logic.Objectives). Kinds:
--   contracts   completed contracts of any kind   (goal = count)
--   template    completed contracts of `target`   (goal = count)
--   special     special orders finished, with or without the tip: nobody gets stuck on a goal they can't manage
--   level       company level                     (goal = level)
--   vehicles    trucks owned (starter included)   (goal = count)
--   equipment   equipment owned                   (goal = count)
--   employees   employees on the roster           (goal = count)
--   district    district `target` unlocked        (goal = 1)

export type Kind = "contracts" | "template" | "special" | "level" | "vehicles" | "equipment" | "employees" | "district"

export type ObjectiveDefinition = {
	id: string,
	text: string,
	kind: Kind,
	target: string?,
	goal: number,
	rewardMoney: number,
	rewardXp: number,
}

-- The goal that is the first job itself: the job card shows its reward, not the goal card.
local FIRST_JOB = "FirstJob"

local LIST: { ObjectiveDefinition } = {
	{
		id = FIRST_JOB,
		text = "Complete your first moving job",
		kind = "contracts",
		goal = 1,
		rewardMoney = 150,
		-- With the job's own XP exactly level 2 (Progression_Test): the first job ends with a level-up.
		rewardXp = 35,
	},
	{
		id = "Level2",
		text = "Reach company level 2",
		kind = "level",
		goal = 2,
		rewardMoney = 200,
		rewardXp = 0,
	},
	{
		id = "FirstEquipment",
		text = "Buy your first piece of equipment",
		kind = "equipment",
		goal = 1,
		rewardMoney = 150,
		rewardXp = 15,
	},
	{
		id = "BoxRunOne",
		text = "Complete a Box Run",
		kind = "template",
		target = "BoxRun",
		goal = 1,
		rewardMoney = 100,
		rewardXp = 10,
	},
	{
		id = "StudioOne",
		text = "Complete a Studio Move",
		kind = "template",
		target = "StudioMove",
		goal = 1,
		rewardMoney = 150,
		rewardXp = 10,
	},
	{
		id = "BedroomOne",
		text = "Complete a Bedroom Move",
		kind = "template",
		target = "BedroomMove",
		goal = 1,
		rewardMoney = 200,
		rewardXp = 15,
	},
	{
		id = "SecondTruck",
		text = "Buy a second truck",
		kind = "vehicles",
		goal = 2,
		rewardMoney = 750,
		rewardXp = 30,
	},
	{
		id = "NeighborhoodTwo",
		text = "Complete 2 Neighborhood Moves",
		kind = "template",
		target = "NeighborhoodMove",
		goal = 2,
		rewardMoney = 250,
		rewardXp = 20,
	},
	{
		id = "FirstHire",
		text = "Hire your first employee",
		kind = "employees",
		goal = 1,
		rewardMoney = 300,
		rewardXp = 20,
	},
	{
		id = "Level3",
		text = "Reach company level 3",
		kind = "level",
		goal = 3,
		rewardMoney = 400,
		rewardXp = 0,
	},
	{
		id = "FamilyTwo",
		text = "Complete 2 Family Moves",
		kind = "template",
		target = "FamilyMove",
		goal = 2,
		rewardMoney = 500,
		rewardXp = 40,
	},
	{
		id = "SpecialThree",
		text = "Finish 3 special orders",
		kind = "special",
		goal = 3,
		rewardMoney = 600,
		rewardXp = 40,
	},
	{
		id = "UnlockCommercial",
		text = "Unlock the Commercial District",
		kind = "district",
		target = "Commercial",
		goal = 1,
		rewardMoney = 800,
		rewardXp = 50,
	},
	{
		id = "ShopThree",
		text = "Complete 3 Shop Relocations",
		kind = "template",
		target = "ShopRelocation",
		goal = 3,
		rewardMoney = 1000,
		rewardXp = 60,
	},
	{
		id = "CrewOfTwo",
		text = "Have 2 employees on your roster",
		kind = "employees",
		goal = 2,
		rewardMoney = 800,
		rewardXp = 40,
	},
	{
		id = "Level6",
		text = "Reach company level 6",
		kind = "level",
		goal = 6,
		rewardMoney = 1500,
		rewardXp = 0,
	},
	{
		id = "UnlockDowntown",
		text = "Unlock Downtown",
		kind = "district",
		target = "Downtown",
		goal = 1,
		rewardMoney = 2000,
		rewardXp = 80,
	},
	{
		id = "OfficeThree",
		text = "Complete 3 Office Moves",
		kind = "template",
		target = "OfficeMove",
		goal = 3,
		rewardMoney = 2500,
		rewardXp = 100,
	},
	{
		id = "SpecialTen",
		text = "Finish 10 special orders",
		kind = "special",
		goal = 10,
		rewardMoney = 3000,
		rewardXp = 100,
	},
	{
		id = "Level9",
		text = "Reach company level 9",
		kind = "level",
		goal = 9,
		rewardMoney = 3000,
		rewardXp = 0,
	},
	{
		id = "UnlockIndustrial",
		text = "Unlock the Industrial District",
		kind = "district",
		target = "Industrial",
		goal = 1,
		rewardMoney = 4000,
		rewardXp = 120,
	},
	{
		id = "Level12",
		text = "Reach company level 12",
		kind = "level",
		goal = 12,
		rewardMoney = 5000,
		rewardXp = 0,
	},
	{
		id = "UnlockEstates",
		text = "Unlock Premium Estates",
		kind = "district",
		target = "PremiumEstates",
		goal = 1,
		rewardMoney = 6000,
		rewardXp = 200,
	},
	{
		id = "EstateThree",
		text = "Complete 3 Estate Moves",
		kind = "template",
		target = "EstateMove",
		goal = 3,
		rewardMoney = 10000,
		rewardXp = 300,
	},
	{
		id = "Century",
		text = "Complete 100 moving jobs",
		kind = "contracts",
		goal = 100,
		rewardMoney = 25000,
		rewardXp = 500,
	},
}

local byId: { [string]: ObjectiveDefinition } = {}
for _, objective in LIST do
	assert(byId[objective.id] == nil, `duplicate objective {objective.id}`)
	byId[objective.id] = objective
end

local Objectives = {
	LIST = LIST,
	FIRST_JOB = FIRST_JOB,
}

function Objectives.get(id: string): ObjectiveDefinition?
	return byId[id]
end

return Objectives
