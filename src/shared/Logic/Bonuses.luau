--!strict
-- Pure: adds up the operational bonuses from owned equipment, the employee roster and the company base, and
-- applies them to pay, XP, carry speed, truck speed and cargo stacking. The server is
-- authoritative (it calls these with the saved profile); the client uses the same maths only
-- to display numbers.

local Base = require(script.Parent.Parent.Config.Base)
local Employees = require(script.Parent.Parent.Config.Employees)
local Equipment = require(script.Parent.Parent.Config.Equipment)

export type EmployeeRecord = {
	id: string,
	role: string,
	name: string,
	skill: number,
}

export type Totals = {
	payoutBonus: number,
	xpBonus: number,
	carrySpeedBonus: number,
	truckSpeedBonus: number,
	extraStack: number,
	towSeconds: number,
	-- Wages paid out of each completed contract.
	wagesPerJob: number,
}

-- Caps keep stacked bonuses sane whatever the config grows into.
local CAPS = {
	payoutBonus = 1,
	xpBonus = 1,
	carrySpeedBonus = 1,
	truckSpeedBonus = 0.3,
	extraStack = 2,
	towSeconds = 180,
}

local Bonuses = {
	CAPS = CAPS,
}

function Bonuses.empty(): Totals
	return {
		payoutBonus = 0,
		xpBonus = 0,
		carrySpeedBonus = 0,
		truckSpeedBonus = 0,
		extraStack = 0,
		towSeconds = 0,
		wagesPerJob = 0,
	}
end

local function add(totals: Totals, effect: Equipment.Effect, times: number)
	totals.payoutBonus += (effect.payoutBonus or 0) * times
	totals.xpBonus += (effect.xpBonus or 0) * times
	totals.carrySpeedBonus += (effect.carrySpeedBonus or 0) * times
	totals.truckSpeedBonus += (effect.truckSpeedBonus or 0) * times
	totals.extraStack += (effect.extraStack or 0) * times
	totals.towSeconds += (effect.towSeconds or 0) * times
end

-- Rounds to 4 decimals so sums of shares like 0.1 + 0.2 compare and display cleanly.
local function tidy(value: number): number
	return math.floor(value * 10000 + 0.5) / 10000
end

-- Bonuses from owned equipment (id -> true), the roster and the base. Unknown ids are ignored.
function Bonuses.compute(equipment: { [string]: boolean }, employees: { EmployeeRecord }, base: Base.Progress?): Totals
	local totals = Bonuses.empty()
	for id, owned in equipment do
		local definition = Equipment.get(id)
		if owned and definition then
			add(totals, definition.effect, 1)
		end
	end
	for _, employee in employees do
		local role = Employees.getRole(employee.role)
		if role then
			local skill = math.clamp(math.floor(employee.skill), 1, Employees.MAX_SKILL)
			add(totals, role.perSkill, skill)
			totals.wagesPerJob += role.wagePerSkill * skill
		end
	end
	for _, track in if base then Base.TRACKS else {} do
		add(totals, Base.current(base :: Base.Progress, track).effect, 1)
	end
	totals.payoutBonus = tidy(math.min(totals.payoutBonus, CAPS.payoutBonus))
	totals.xpBonus = tidy(math.min(totals.xpBonus, CAPS.xpBonus))
	totals.carrySpeedBonus = tidy(math.min(totals.carrySpeedBonus, CAPS.carrySpeedBonus))
	totals.truckSpeedBonus = tidy(math.min(totals.truckSpeedBonus, CAPS.truckSpeedBonus))
	totals.extraStack = math.min(math.floor(totals.extraStack), CAPS.extraStack)
	totals.towSeconds = math.min(totals.towSeconds, CAPS.towSeconds)
	return totals
end

export type Pay = {
	gross: number,
	bonus: number,
	wages: number,
	-- What the player is paid: gross + bonus - wages, never below zero.
	net: number,
}

-- Splits a contract's base pay into bonus, wages and the net amount paid.
function Bonuses.applyPay(gross: number, totals: Totals): Pay
	local base = math.max(0, math.floor(gross))
	local bonus = math.floor(base * totals.payoutBonus + 0.5)
	local wages = math.max(0, math.floor(totals.wagesPerJob))
	return {
		gross = base,
		bonus = bonus,
		wages = wages,
		net = math.max(0, base + bonus - wages),
	}
end

function Bonuses.applyXp(xp: number, totals: Totals): number
	return math.max(0, math.floor(xp * (1 + totals.xpBonus) + 0.5))
end

-- Walking speed while carrying an item.
function Bonuses.carrySpeed(totals: Totals): number
	local speed = Equipment.CARRY_WALK_SPEED * (1 + totals.carrySpeedBonus)
	return math.min(speed, Equipment.MAX_CARRY_WALK_SPEED)
end

-- Multiplier on truck top speed and acceleration.
function Bonuses.truckSpeedMultiplier(totals: Totals): number
	return 1 + math.clamp(totals.truckSpeedBonus, 0, CAPS.truckSpeedBonus)
end

return Bonuses
