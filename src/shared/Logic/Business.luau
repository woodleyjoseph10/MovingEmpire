--!strict
-- Pure rules for company purchases and unlocks: what can be bought or accepted at a given
-- level and balance, and what each level unlocks. The server calls these before spending
-- money (BusinessSystem, ContractSystem); the client uses them to grey out buttons only.

local Base = require(script.Parent.Parent.Config.Base)
local CargoLayout = require(script.Parent.CargoLayout)
local Contracts = require(script.Parent.Parent.Config.Contracts)
local Districts = require(script.Parent.Parent.Config.Districts)
local Employees = require(script.Parent.Parent.Config.Employees)
local Equipment = require(script.Parent.Parent.Config.Equipment)
local Furniture = require(script.Parent.Parent.Config.Furniture)
local Looks = require(script.Parent.Parent.Config.Looks)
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

-- Roster size allowed at `level`, with the places the office adds.
function Business.employeeCapacity(level: number, officePlaces: number?): number
	local slots = 0
	for _, step in Employees.CAPACITY do
		if level >= step.level then
			slots = math.max(slots, step.slots)
		end
	end
	return slots + (officePlaces or 0)
end

-- A truck's cargo floor with the company's stacking upgrades, or nil for an unknown truck.
function Business.truckCargo(vehicleId: string, extraStack: number): CargoLayout.Spec?
	local definition = Vehicles.get(vehicleId)
	if definition == nil then
		return nil
	end
	local cargo = definition.cargo
	return {
		width = cargo.width,
		length = cargo.length,
		stack = math.clamp(cargo.stack + math.max(0, math.floor(extraStack)), 1, cargo.maxStack),
	}
end

-- "6 x 12 floor, boxes 2 high" for menus.
function Business.cargoText(spec: CargoLayout.Spec): string
	return `{spec.width} x {spec.length} floor, boxes {spec.stack} high`
end

-- Every item of a job, one definition per piece (unknown ids are skipped).
function Business.contractItems(template: Contracts.ContractTemplate): { Furniture.FurnitureDefinition }
	local result: { Furniture.FurnitureDefinition } = {}
	for _, entry in template.items do
		local definition = Furniture.get(entry.furnitureId)
		if definition then
			for _ = 1, entry.count do
				table.insert(result, definition)
			end
		end
	end
	return result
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
	bays: number,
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
	local trucks = 0
	for _, flag in owned do
		trucks += if flag then 1 else 0
	end
	if trucks >= bays then
		return { ok = false, err = `Your yard is full ({bays} trucks). Upgrade it first.` }
	end
	if balance < definition.price then
		return { ok = false, err = `You need {money(definition.price)} for the {definition.displayName}.` }
	end
	return { ok = true, value = definition }
end

-- The next step of the office or the yard. The id names the step, so a second click never buys one more.
function Business.checkBaseUpgrade(level: number, balance: number, base: Base.Progress, id: string): Check<Base.Step>
	local step = Base.get(id)
	if step == nil then
		return { ok = false, err = "That upgrade doesn't exist." }
	end
	local current = Base.current(base, step.track).index
	if step.index <= current then
		return { ok = false, err = `You already have the {step.displayName}.` }
	end
	if step.index > current + 1 then
		return { ok = false, err = "Build the step before it first." }
	end
	if level < step.requiredLevel then
		return { ok = false, err = `The {step.displayName} unlocks at level {step.requiredLevel}.` }
	end
	if balance < step.price then
		return { ok = false, err = `You need {money(step.price)} for the {step.displayName}.` }
	end
	return { ok = true, value = step }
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
	officePlaces: number,
	roleId: string
): Check<Employees.RoleDefinition>
	local role = Employees.getRole(roleId)
	if role == nil then
		return { ok = false, err = "That role doesn't exist." }
	end
	if level < role.requiredLevel then
		return { ok = false, err = `{role.displayName}s can be hired from level {role.requiredLevel}.` }
	end
	local capacity = Business.employeeCapacity(level, officePlaces)
	if rosterSize >= capacity then
		if capacity == 0 then
			return { ok = false, err = "Reach level 2 to hire your first employee." }
		end
		return { ok = false, err = `Your roster is full ({capacity}). Level up or upgrade your office to hire more.` }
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
	-- Cargo floor of the truck the job would use (nil = no usable truck) and its name.
	cargo: CargoLayout.Spec?,
	truckName: string,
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
	local cargo = facts.cargo
	if cargo == nil or not CargoLayout.fits(cargo, Business.contractItems(template)) then
		return { ok = false, err = `{template.title} won't fit in the {facts.truckName}. Pick a bigger truck.` }
	end
	return { ok = true, value = true }
end

export type Unlock = {
	-- "NEW TRUCK", "NEW JOB", ...
	kind: string,
	-- Alone on a card under its kind, and in a sentence.
	name: string,
	text: string,
	-- Name in Shared.Config.Icons.
	icon: string,
	vehicleId: string?,
}

-- Everything that unlocks at exactly `level`, the most exciting first.
function Business.unlocks(level: number): { Unlock }
	local result: { Unlock } = {}
	local function add(kind: string, icon: string, name: string, text: string?, vehicleId: string?)
		table.insert(result, { kind = kind, icon = icon, name = name, text = text or name, vehicleId = vehicleId })
	end
	for _, vehicle in Vehicles.list() do
		if vehicle.requiredLevel == level and vehicle.price > 0 then
			add("NEW TRUCK", "truck", vehicle.displayName, nil, vehicle.id)
		end
	end
	for _, district in Districts.list() do
		if district.requiredLevel == level and district.permitCost > 0 then
			add("NEW DISTRICT", "sign", district.displayName, `{district.displayName} permit`)
		end
	end
	for _, look in Looks.LIST do
		for _, slot in Looks.SLOTS do
			if look.level == level and look.slot == slot.id then
				add("FREE LOOK", slot.icon, look.displayName, `{look.displayName} look`)
			end
		end
	end
	for _, role in Employees.listRoles() do
		if role.requiredLevel == level then
			add("NEW CREW", "cap", role.displayName, `{role.displayName} hiring`)
		end
	end
	for _, template in Contracts.list() do
		if template.requiredLevel == level and level > 1 then
			add("NEW JOB", "boxes", template.title, `{template.title} jobs`)
		end
	end
	for _, item in Equipment.list() do
		if item.requiredLevel == level and level > 1 then
			add("NEW TOOL", "dolly", item.displayName)
		end
	end
	for _, track in Base.TRACKS do
		for _, step in Base.STEPS[track] do
			if step.requiredLevel == level and step.price > 0 then
				add("BASE UPGRADE", if track == "Office" then "office" else "garage", step.displayName)
			end
		end
	end
	local after = Business.employeeCapacity(level)
	if after > Business.employeeCapacity(level - 1) then
		add("MORE CREW", "vest", if after == 1 then "1 crew place" else `{after} crew places`)
	end
	return result
end

-- Player-facing names of the same.
function Business.unlocksAt(level: number): { string }
	local result: { string } = {}
	for _, unlock in Business.unlocks(level) do
		table.insert(result, unlock.text)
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
