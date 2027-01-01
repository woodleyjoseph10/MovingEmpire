--!strict
-- Pure: progress on the company goal chain (Shared.Config.Objectives) from facts about the
-- company. The server marks goals done and pays rewards; the client only displays progress.

local Objectives = require(script.Parent.Parent.Config.Objectives)

export type Facts = {
	contracts: number,
	byTemplate: { [string]: number },
	special: number,
	level: number,
	vehicles: number,
	equipment: number,
	employees: number,
	districts: { [string]: boolean },
}

local ObjectiveLogic = {}

-- (current, goal) with current clamped to [0, goal].
function ObjectiveLogic.progress(objective: Objectives.ObjectiveDefinition, facts: Facts): (number, number)
	local kind = objective.kind
	local current = 0
	if kind == "contracts" then
		current = facts.contracts
	elseif kind == "template" then
		current = facts.byTemplate[objective.target or ""] or 0
	elseif kind == "special" then
		current = facts.special
	elseif kind == "level" then
		current = facts.level
	elseif kind == "vehicles" then
		current = facts.vehicles
	elseif kind == "equipment" then
		current = facts.equipment
	elseif kind == "employees" then
		current = facts.employees
	elseif kind == "district" then
		current = if facts.districts[objective.target or ""] then 1 else 0
	end
	return math.clamp(current, 0, objective.goal), objective.goal
end

function ObjectiveLogic.isMet(objective: Objectives.ObjectiveDefinition, facts: Facts): boolean
	local current, goal = ObjectiveLogic.progress(objective, facts)
	return current >= goal
end

-- The goal the player is working on: the first in the chain not yet completed.
function ObjectiveLogic.current(completed: { [string]: boolean }): Objectives.ObjectiveDefinition?
	for _, objective in Objectives.LIST do
		if not completed[objective.id] then
			return objective
		end
	end
	return nil
end

function ObjectiveLogic.countDone(completed: { [string]: boolean }): number
	local count = 0
	for _, objective in Objectives.LIST do
		if completed[objective.id] then
			count += 1
		end
	end
	return count
end

return ObjectiveLogic
