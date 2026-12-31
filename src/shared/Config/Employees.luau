--!strict
-- Employee roles. Employees give server-calculated bonuses, and up to three of them work at every job
-- (CrewSystem); the Dispatcher stays at the office. Each employee has a skill from 1 to
-- MAX_SKILL: their bonus and their wage both scale with skill. Wages are paid out of every
-- completed contract's pay, so a crew is worth it on bigger jobs.

local Equipment = require(script.Parent.Equipment)

export type RoleDefinition = {
	id: string,
	-- Name in Shared.Config.Icons.
	icon: string,
	displayName: string,
	description: string,
	order: number,
	hireCost: number,
	requiredLevel: number,
	-- Paid per completed contract, per skill point.
	wagePerSkill: number,
	-- Bonus per skill point (same keys as equipment effects).
	perSkill: Equipment.Effect,
}

local ROLES: { [string]: RoleDefinition } = {
	Mover = {
		id = "Mover",
		icon = "boxes",
		displayName = "Mover",
		description = "Carries boxes to and from the truck with you, bigger pieces once trained. +10% contract pay per skill.",
		order = 1,
		hireCost = 800,
		requiredLevel = 2,
		wagePerSkill = 20,
		perSkill = { payoutBonus = 0.10 },
	},
	Packer = {
		id = "Packer",
		icon = "blankets",
		displayName = "Packer",
		description = "Wraps your items: a wrapped one that falls costs half the rating. +6% carry speed per skill.",
		order = 2,
		hireCost = 1000,
		requiredLevel = 3,
		wagePerSkill = 15,
		perSkill = { carrySpeedBonus = 0.06 },
	},
	Driver = {
		id = "Driver",
		icon = "cap",
		displayName = "Driver",
		description = "Does jobs without you in a second truck and brings the money home. Or comes along: works the truck's door, +4% truck speed per skill.",
		order = 3,
		hireCost = 1200,
		requiredLevel = 3,
		wagePerSkill = 15,
		perSkill = { truckSpeedBonus = 0.04 },
	},
	Dispatcher = {
		id = "Dispatcher",
		icon = "headset",
		displayName = "Dispatcher",
		description = "Runs the office and sends your free tow 1 minute sooner per skill. +10% contract XP per skill.",
		order = 4,
		hireCost = 1800,
		requiredLevel = 5,
		wagePerSkill = 25,
		perSkill = { xpBonus = 0.10, towSeconds = 60 },
	},
}

local Employees = {
	ROLES = ROLES,
	MAX_SKILL = 3,
	-- Cost to train an employee up TO this skill.
	TRAIN_COST = { [2] = 1500, [3] = 4000 } :: { [number]: number },
	-- How much faster each training makes them walk at a job.
	PACE_PER_TRAINING = 0.25,
	-- Roster size: the highest entry whose level the company has reached.
	CAPACITY = {
		{ level = 2, slots = 1 },
		{ level = 4, slots = 2 },
		{ level = 6, slots = 3 },
		{ level = 9, slots = 4 },
		{ level = 12, slots = 5 },
	},
	-- Hard cap used to repair saved data.
	MAX_ROSTER = 8,
	FIRST_NAMES = {
		"Alex",
		"Sam",
		"Jordan",
		"Riley",
		"Casey",
		"Morgan",
		"Taylor",
		"Jamie",
		"Drew",
		"Quinn",
		"Avery",
		"Rowan",
		"Parker",
		"Reese",
		"Skyler",
		"Dakota",
	},
}

function Employees.getRole(id: string): RoleDefinition?
	return ROLES[id]
end

-- Times the walking speed of a new hire (skill 1).
function Employees.pace(skill: number): number
	return 1 + Employees.PACE_PER_TRAINING * (skill - 1)
end

function Employees.listRoles(): { RoleDefinition }
	local list: { RoleDefinition } = {}
	for _, role in ROLES do
		table.insert(list, role)
	end
	table.sort(list, function(a: RoleDefinition, b: RoleDefinition): boolean
		return a.order < b.order
	end)
	return list
end

return Employees
