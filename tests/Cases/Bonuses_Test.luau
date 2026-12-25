--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Bonuses: equipment and employee bonuses.
-- Contract: bonuses from owned equipment and the roster add up (unknown ids ignored), are
-- capped, scale with employee skill; pay = base + bonus - wages, never below zero; carry and
-- truck speed use the configured base and caps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function employee(role: string, skill: number): Bonuses.EmployeeRecord
		return { id = `{role}{skill}`, role = role, name = "Test", skill = skill }
	end

	-- No equipment and no crew: no bonus, no wages.
	t.test("empty company has no bonuses", function()
		local totals = Bonuses.compute({}, {})
		expect.deepEqual(totals, Bonuses.empty())
	end)

	-- Equipment effects add up; unknown ids and false flags count for nothing.
	t.test("equipment adds up", function()
		local totals = Bonuses.compute(
			{ MovingBlankets = true, PremiumPadding = true, CargoStraps = true, Bogus = true, Dolly = false },
			{}
		)
		expect.equal(totals.payoutBonus, 0.25)
		expect.equal(totals.extraStack, 1)
		expect.equal(totals.carrySpeedBonus, 0)
		expect.equal(totals.wagesPerJob, 0)
	end)

	-- Employee bonus and wage both scale with skill.
	t.test("employee bonus and wage scale with skill", function()
		local mover = Employees.ROLES.Mover
		local totals = Bonuses.compute({}, { employee("Mover", 3) })
		expect.equal(totals.payoutBonus, 0.3)
		expect.equal(totals.wagesPerJob, mover.wagePerSkill * 3)
	end)

	-- Unknown roles are ignored; skill is clamped to [1, MAX_SKILL].
	t.test("bad roster entries are ignored or clamped", function()
		local totals = Bonuses.compute({}, { employee("Wizard", 2), employee("Dispatcher", 99) })
		expect.equal(totals.xpBonus, 0.3)
		expect.equal(totals.wagesPerJob, Employees.ROLES.Dispatcher.wagePerSkill * Employees.MAX_SKILL)
	end)

	-- Stacked bonuses never exceed the caps.
	t.test("bonuses are capped", function()
		local roster = {}
		for index = 1, 8 do
			table.insert(roster, employee("Mover", 3))
			table.insert(roster, { id = `d{index}`, role = "Driver", name = "D", skill = 3 })
		end
		local totals = Bonuses.compute({ CargoOrganizer = true, EngineTune = true }, roster)
		expect.equal(totals.payoutBonus, Bonuses.CAPS.payoutBonus)
		expect.equal(totals.truckSpeedBonus, Bonuses.CAPS.truckSpeedBonus)
	end)

	-- Pay: base + rounded bonus - wages.
	t.test("pay splits into bonus and wages", function()
		local totals = Bonuses.empty()
		totals.payoutBonus = 0.1
		totals.wagesPerJob = 20
		local pay = Bonuses.applyPay(420, totals)
		expect.equal(pay.gross, 420)
		expect.equal(pay.bonus, 42)
		expect.equal(pay.wages, 20)
		expect.equal(pay.net, 442)
	end)

	-- Wages larger than the job's pay leave zero, never a negative payment.
	t.test("pay never goes below zero", function()
		local totals = Bonuses.empty()
		totals.wagesPerJob = 1000
		expect.equal(Bonuses.applyPay(300, totals).net, 0)
	end)

	-- XP bonus rounds to a whole number.
	t.test("xp bonus", function()
		local totals = Bonuses.empty()
		totals.xpBonus = 0.15
		expect.equal(Bonuses.applyXp(25, totals), 29)
		expect.equal(Bonuses.applyXp(25, Bonuses.empty()), 25)
	end)

	-- Carry speed starts below walking speed and is capped.
	t.test("carry speed uses base and cap", function()
		expect.equal(Bonuses.carrySpeed(Bonuses.empty()), Equipment.CARRY_WALK_SPEED)
		local fast = Bonuses.empty()
		fast.carrySpeedBonus = 1
		expect.equal(Bonuses.carrySpeed(fast), Equipment.MAX_CARRY_WALK_SPEED)
		local dolly = Bonuses.compute({ Dolly = true }, {})
		expect.equal(Bonuses.carrySpeed(dolly), Equipment.CARRY_WALK_SPEED * 1.15)
	end)

	-- Truck speed multiplier is 1 + bonus, capped.
	t.test("truck speed multiplier", function()
		expect.equal(Bonuses.truckSpeedMultiplier(Bonuses.empty()), 1)
		local based = Bonuses.compute({ EngineTune = true }, {}, { Office = 2, Yard = 5 })
		expect.equal(based.payoutBonus, 0.05)
		expect.equal(based.truckSpeedBonus, 0.15)
		local tuned = Bonuses.compute({ EngineTune = true }, {})
		expect.equal(Bonuses.truckSpeedMultiplier(tuned), 1.1)
	end)
end
