--!strict
-- Pure rules for company purchases and unlocks: what can be bought or accepted at a given
-- level and balance, and what each level unlocks. The server calls these before spending
-- money (BusinessSystem, ContractSystem); the client uses them to grey out buttons only.

local Contracts = require(script.Parent.Parent.Config.Contracts)
local Districts = require(script.Parent.Parent.Config.Districts)
local Employees = require(script.Parent.Parent.Config.Employees)
local Equipment = require(script.Parent.Parent.Config.Equipment)
local Vehicles = require(script.Parent.Parent.Config.Vehicles)

export type Check<T> = { ok: true, value: T } | { ok: false, err: string }

local Business = {}

local function money(amount: number): string
	local digits = tostring(math.floor(amount))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return "$" .. formatted
end
Business.formatMoney = money

-- Roster size allowed at `level`.
function Business.employeeCapacity(level: number): number
	local slots = 0
	for _, step in Employees.CAPACITY do
		if level >= step.level then
			slots = math.max(slots, step.slots)
		end
	end
	return slots
end

-- Cargo slots of a truck with the company's extra slots, capped at Vehicles.MAX_SLOTS.
function Business.truckSlots(vehicleId: string, extraSlots: number): number
	local definition = Vehicles.get(vehicleId)
	if definition == nil then
		return 0
	end
	return math.clamp(definition.cargoSlots + math.max(0, math.floor(extraSlots)), 0, Vehicles.MAX_SLOTS)
end

-- True when a district is open for business (Residential always is).
function Business.isDistrictOpen(unlocked: { [string]: boolean }, id: string): boolean
	local definition = Districts.get(id)
	if definition == nil then
		return false
	end
	return definition.permitCost <= 0 or unlocked[id] == true
end

function Business.checkVehiclePurchase(
	level: number,
	balance: number,
	owned: { [string]: boolean },
	id: string
): Check<Vehicles.VehicleDefinition>
	local definition = Vehicles.get(id)
	if definition == nil then
		return { ok = false, err = "That truck doesn't exist." }
	end
	if owned[id] then
		return { ok = false, err = `You already own the {definition.displayName}.` }
	end
	if level < definition.requiredLevel then
		return { ok = false, err = `The {definition.displayName} unlocks at level {definition.requiredLevel}.` }
	end
	if balance < definition.price then
		return { ok = false, err = `You need {money(definition.price)} for the {definition.displayName}.` }
	end
	return { ok = true, value = definition }
end

function Business.checkVehicleSelect(owned: { [string]: boolean }, id: string): Check<Vehicles.VehicleDefinition>
	local definition = Vehicles.get(id)
	if definition == nil then
		return { ok = false, err = "That truck doesn't exist." }
	end
	if not owned[id] then
		return { ok = false, err = `You don't own the {definition.displayName}.` }
	end
	return { ok = true, value = definition }
end

function Business.checkEquipmentPurchase(
	level: number,
	balance: number,
	owned: { [string]: boolean },
	id: string
): Check<Equipment.EquipmentDefinition>
	local definition = Equipment.get(id)
	if definition == nil then
		return { ok = false, err = "That equipment doesn't exist." }
	end
	if owned[id] then
		return { ok = false, err = `You already own the {definition.displayName}.` }
	end
	if level < definition.requiredLevel then
		return { ok = false, err = `The {definition.displayName} unlocks at level {definition.requiredLevel}.` }
	end
	if balance < definition.price then
		return { ok = false, err = `You need {money(definition.price)} for the {definition.displayName}.` }
	end
	return { ok = true, value = definition }
end

function Business.checkHire(
	level: number,
	balance: number,
	rosterSize: number,
	roleId: string
): Check<Employees.RoleDefinition>
	local role = Employees.getRole(roleId)
	if role == nil then
		return { ok = false, err = "That role doesn't exist." }
	end
	if level < role.requiredLevel then
		return { ok = false, err = `{role.displayName}s can be hired from level {role.requiredLevel}.` }
	end
	local capacity = Business.employeeCapacity(level)
	if rosterSize >= capacity then
		if capacity == 0 then
			return { ok = false, err = "Reach level 2 to hire your first employee." }
		end
		return { ok = false, err = `Your roster is full ({capacity}). Level up to hire more.` }
	end
	if balance < role.hireCost then
		return { ok = false, err = `You need {money(role.hireCost)} to hire a {role.displayName}.` }
	end
	return { ok = true, value = role }
end

-- Cost to train an employee from `skill` to skill + 1, or an error at the maximum.
function Business.checkTrain(balance: number, skill: number): Check<number>
	if skill >= Employees.MAX_SKILL then
		return { ok = false, err = "This employee is already fully trained." }
	end
	local cost = Employees.TRAIN_COST[skill + 1]
	if cost == nil then
		return { ok = false, err = "This employee can't be trained further." }
	end
	if balance < cost then
		return { ok = false, err = `You need {money(cost)} for this training.` }
	end
	return { ok = true, value = cost }
end

function Business.checkDistrictUnlock(
	level: number,
	balance: number,
	unlocked: { [string]: boolean },
	id: string
): Check<Districts.DistrictDefinition>
	local definition = Districts.get(id)
	if definition == nil then
		return { ok = false, err = "That district doesn't exist." }
	end
	if Business.isDistrictOpen(unlocked, id) then
		return { ok = false, err = `{definition.displayName} is already unlocked.` }
	end
	if level < definition.requiredLevel then
		return { ok = false, err = `{definition.displayName} unlocks at level {definition.requiredLevel}.` }
	end
	if balance < definition.permitCost then
		return { ok = false, err = `You need {money(definition.permitCost)} for the {definition.displayName} permit.` }
	end
	return { ok = true, value = definition }
end

export type ContractFacts = {
	level: number,
	districts: { [string]: boolean },
	-- Cargo slots of the truck the job would use.
	slots: number,
}

-- Whether the company may accept a job of this template; the error is player-facing.
function Business.checkContract(facts: ContractFacts, template: Contracts.ContractTemplate): Check<true>
	if facts.level < template.requiredLevel then
		return { ok = false, err = `Reach level {template.requiredLevel} to take {template.title} jobs.` }
	end
	if not Business.isDistrictOpen(facts.districts, template.district) then
		local district = Districts.get(template.district)
		local name = if district then district.displayName else template.district
		return { ok = false, err = `Unlock the {name} to take {template.title} jobs.` }
	end
	local count = 0
	for _, item in template.items do
		count += item.count
	end
	if facts.slots < count then
		return { ok = false, err = `{template.title} needs a truck with {count} cargo slots (yours has {facts.slots}).` }
	end
	return { ok = true, value = true }
end

-- Player-facing names of everything that unlocks at exactly `level`.
function Business.unlocksAt(level: number): { string }
	local result: { string } = {}
	for _, template in Contracts.list() do
		if template.requiredLevel == level and level > 1 then
			table.insert(result, `{template.title} jobs`)
		end
	end
	for _, vehicle in Vehicles.list() do
		if vehicle.requiredLevel == level and vehicle.price > 0 then
			table.insert(result, vehicle.displayName)
		end
	end
	for _, item in Equipment.list() do
		if item.requiredLevel == level and level > 1 then
			table.insert(result, item.displayName)
		end
	end
	for _, district in Districts.list() do
		if district.requiredLevel == level and district.permitCost > 0 then
			table.insert(result, `{district.displayName} permit`)
		end
	end
	for _, role in Employees.listRoles() do
		if role.requiredLevel == level then
			table.insert(result, `{role.displayName} hiring`)
		end
	end
	local before = Business.employeeCapacity(level - 1)
	local after = Business.employeeCapacity(level)
	if after > before then
		table.insert(result, `Roster size {after}`)
	end
	return result
end

export type NextUnlock = {
	level: number,
	names: { string },
}

-- The first level above `level` that unlocks something (searches up to `limit` levels).
function Business.nextUnlock(level: number, limit: number?): NextUnlock?
	local last = level + (limit or 30)
	for candidate = level + 1, last do
		local names = Business.unlocksAt(candidate)
		if #names > 0 then
			return { level = candidate, names = names }
		end
	end
	return nil
end

return Business
