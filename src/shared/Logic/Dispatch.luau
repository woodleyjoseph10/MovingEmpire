--!strict
-- Drivers who do jobs on their own: a hired Driver takes a truck the player is not using, is away for some minutes and
-- comes back with a share of what the job pays, then goes again until called back. Pure rules; DispatchSystem runs
-- them, the company window shows them. Times are Unix seconds.

local Bonuses = require(script.Parent.Bonuses)
local Business = require(script.Parent.Business)
local ContractLogic = require(script.Parent.ContractLogic)
local Contracts = require(script.Parent.Parent.Config.Contracts)
local Vehicles = require(script.Parent.Parent.Config.Vehicles)

export type Trip = {
	employeeId: string,
	vehicleId: string,
	templateId: string,
	startedAt: number,
	endsAt: number,
	-- Fixed when they leave.
	pay: number,
	xp: number,
	-- Goes again when back.
	again: boolean,
}
export type Facts = {
	level: number,
	districts: { [string]: boolean },
	employees: { Bonuses.EmployeeRecord },
	owned: { [string]: boolean },
	-- The truck the player drives.
	selected: string,
	extraStack: number,
	trips: { Trip },
}
export type Job = { template: Contracts.ContractTemplate, terms: Terms }
export type Terms = { seconds: number, pay: number, xp: number }
type Check<T> = { ok: true, value: T } | { ok: false, err: string }

-- A job of the player's own takes 3 to 5 minutes. A driver needs longer for a share of the money, so doing jobs
-- yourself always pays best.
local BASE_SECONDS, SECONDS_PER_LEVEL, FASTER_PER_SKILL = 210, 25, 0.1
local PAY_SHARE, PAY_PER_SKILL = 0.35, 0.1
local XP_SHARE = 0.25
-- Studs of an ordinary job, for the part of the pay that depends on the way.
local DISTANCE = 400

local Dispatch = {
	ROLE = "Driver",
	-- No trip is longer (checked on load).
	MAX_SECONDS = 3600,
}

function Dispatch.terms(template: Contracts.ContractTemplate, skill: number): Terms
	local seconds = (BASE_SECONDS + SECONDS_PER_LEVEL * template.requiredLevel) * (1 - FASTER_PER_SKILL * (skill - 1))
	local share = PAY_SHARE + PAY_PER_SKILL * skill
	return {
		seconds = math.floor(seconds),
		pay = math.floor(ContractLogic.payout(template, DISTANCE) * share),
		xp = math.floor(template.xp * XP_SHARE),
	}
end

function Dispatch.tripOf(trips: { Trip }, employeeId: string): Trip?
	for _, trip in trips do
		if trip.employeeId == employeeId then
			return trip
		end
	end
	return nil
end

function Dispatch.isTruckOut(trips: { Trip }, vehicleId: string): boolean
	for _, trip in trips do
		if trip.vehicleId == vehicleId then
			return true
		end
	end
	return false
end

-- The crew that is not away.
function Dispatch.present(employees: { Bonuses.EmployeeRecord }, trips: { Trip }): { Bonuses.EmployeeRecord }
	local result: { Bonuses.EmployeeRecord } = {}
	for _, employee in employees do
		if Dispatch.tripOf(trips, employee.id) == nil then
			table.insert(result, employee)
		end
	end
	return result
end

-- The smallest free truck that takes the job, or why the job can't be done; the error is player-facing.
function Dispatch.truckFor(facts: Facts, template: Contracts.ContractTemplate): Check<string>
	local err = "Your driver needs a truck of their own: buy a second one."
	for _, vehicle in Vehicles.list() do
		if
			facts.owned[vehicle.id]
			and vehicle.id ~= facts.selected
			and not Dispatch.isTruckOut(facts.trips, vehicle.id)
		then
			local check = Business.checkContract({
				level = facts.level,
				districts = facts.districts,
				cargo = Business.truckCargo(vehicle.id, facts.extraStack),
				truckName = vehicle.displayName,
			}, template)
			if check.ok then
				return { ok = true, value = vehicle.id }
			end
			err = check.err
		end
	end
	return { ok = false, err = err }
end

-- The trip a request leads to, or a player-facing reason against it.
function Dispatch.plan(facts: Facts, employeeId: string, templateId: string, now: number): Check<Trip>
	local driver: Bonuses.EmployeeRecord? = nil
	for _, employee in facts.employees do
		if employee.id == employeeId and employee.role == Dispatch.ROLE then
			driver = employee
		end
	end
	local template = Contracts.get(templateId)
	if driver == nil or template == nil then
		return { ok = false, err = "Only a Driver on your roster can do that job alone." }
	end
	if Dispatch.tripOf(facts.trips, employeeId) then
		return { ok = false, err = `{driver.name} is already out on a job.` }
	end
	local truck = Dispatch.truckFor(facts, template)
	if not truck.ok then
		return { ok = false, err = truck.err }
	end
	local terms = Dispatch.terms(template, driver.skill)
	return {
		ok = true,
		value = {
			employeeId = employeeId,
			vehicleId = truck.value,
			templateId = templateId,
			startedAt = now,
			endsAt = now + terms.seconds,
			pay = terms.pay,
			xp = terms.xp,
			again = true,
		},
	}
end

-- What a driver can be sent on right now, the best paid first.
function Dispatch.jobs(facts: Facts, skill: number): { Job }
	local result: { Job } = {}
	for _, template in Contracts.list() do
		if template.id ~= Contracts.STARTER.id and Dispatch.truckFor(facts, template).ok then
			table.insert(result, { template = template, terms = Dispatch.terms(template, skill) })
		end
	end
	table.sort(result, function(a: Job, b: Job): boolean
		return a.terms.pay > b.terms.pay
	end)
	return result
end

return Dispatch
