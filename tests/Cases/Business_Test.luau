--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Business: purchase and unlock rules the server
-- applies before spending money, and the shared catalogs they rely on.
-- Contract: purchases need the level, the money and not already owning the thing; hires need
-- a free roster slot; jobs need the level, an open district and enough cargo slots.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Business = require(ReplicatedStorage.Shared.Logic.Business)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local starterOwned = { [Vehicles.STARTER_ID] = true }

	-- A truck can be bought with the level and the money.
	t.test("vehicle purchase succeeds when unlocked and affordable", function()
		local result = Business.checkVehiclePurchase(3, 3500, starterOwned, "BoxTruck")
		expect.truthy(result.ok)
	end)

	-- Too low a level, too little money, already owned or unknown id: refused.
	t.test("vehicle purchase refusals", function()
		expect.falsy(Business.checkVehiclePurchase(2, 99999, starterOwned, "BoxTruck").ok)
		expect.falsy(Business.checkVehiclePurchase(3, 3499, starterOwned, "BoxTruck").ok)
		expect.falsy(Business.checkVehiclePurchase(99, 99999, starterOwned, Vehicles.STARTER_ID).ok)
		expect.falsy(Business.checkVehiclePurchase(99, 99999, starterOwned, "Spaceship").ok)
	end)

	-- Only owned trucks can be selected.
	t.test("vehicle selection needs ownership", function()
		expect.truthy(Business.checkVehicleSelect(starterOwned, Vehicles.STARTER_ID).ok)
		expect.falsy(Business.checkVehicleSelect(starterOwned, "BoxTruck").ok)
	end)

	-- Equipment: level, money, not owned.
	t.test("equipment purchase rules", function()
		expect.truthy(Business.checkEquipmentPurchase(1, 400, {}, "Dolly").ok)
		expect.falsy(Business.checkEquipmentPurchase(1, 399, {}, "Dolly").ok)
		expect.falsy(Business.checkEquipmentPurchase(1, 400, { Dolly = true }, "Dolly").ok)
		expect.falsy(Business.checkEquipmentPurchase(1, 99999, {}, "MovingBlankets").ok)
		expect.falsy(Business.checkEquipmentPurchase(99, 99999, {}, "Laser").ok)
	end)

	-- Roster capacity grows with level and starts at zero.
	t.test("employee capacity by level", function()
		expect.equal(Business.employeeCapacity(1), 0)
		expect.equal(Business.employeeCapacity(2), 1)
		expect.equal(Business.employeeCapacity(5), 2)
		expect.equal(Business.employeeCapacity(100), 5)
	end)

	-- Hiring needs the role's level, a free slot and the hire cost.
	t.test("hire rules", function()
		local mover = Employees.ROLES.Mover
		expect.truthy(Business.checkHire(2, mover.hireCost, 0, "Mover").ok)
		expect.falsy(Business.checkHire(1, 99999, 0, "Mover").ok)
		expect.falsy(Business.checkHire(2, 99999, 1, "Mover").ok)
		expect.falsy(Business.checkHire(2, mover.hireCost - 1, 0, "Mover").ok)
		expect.falsy(Business.checkHire(99, 99999, 0, "Wizard").ok)
	end)

	-- Training costs the next skill's price and stops at MAX_SKILL.
	t.test("train rules", function()
		local result = Business.checkTrain(99999, 1)
		expect.truthy(result.ok)
		if result.ok then
			expect.equal(result.value, Employees.TRAIN_COST[2])
		end
		expect.falsy(Business.checkTrain(99999, Employees.MAX_SKILL).ok)
		expect.falsy(Business.checkTrain(0, 1).ok)
	end)

	-- Residential is always open; others need level, money and are bought once.
	t.test("district unlock rules", function()
		expect.truthy(Business.isDistrictOpen({}, "Residential"))
		expect.falsy(Business.isDistrictOpen({}, "Commercial"))
		expect.falsy(Business.checkDistrictUnlock(99, 99999, {}, "Residential").ok)
		expect.falsy(Business.checkDistrictUnlock(3, 99999, {}, "Commercial").ok)
		expect.falsy(Business.checkDistrictUnlock(4, 100, {}, "Commercial").ok)
		expect.truthy(Business.checkDistrictUnlock(4, 2500, {}, "Commercial").ok)
		expect.falsy(Business.checkDistrictUnlock(4, 2500, { Commercial = true }, "Commercial").ok)
	end)

	-- Jobs need level, an open district and enough slots for every item at once.
	t.test("contract gating", function()
		local family = Contracts.get("FamilyMove")
		local shop = Contracts.get("ShopRelocation")
		assert(family and shop, "templates exist")
		expect.truthy(Business.checkContract({ level = 1, districts = {}, slots = 3 }, Contracts.STARTER).ok)
		expect.falsy(Business.checkContract({ level = 2, districts = {}, slots = 6 }, family).ok)
		expect.falsy(Business.checkContract({ level = 3, districts = {}, slots = 4 }, family).ok)
		expect.truthy(Business.checkContract({ level = 3, districts = {}, slots = 5 }, family).ok)
		expect.falsy(Business.checkContract({ level = 9, districts = {}, slots = 16 }, shop).ok)
		expect.truthy(Business.checkContract({ level = 4, districts = { Commercial = true }, slots = 6 }, shop).ok)
	end)

	-- Slots include company extras and are capped.
	t.test("truck slots", function()
		expect.equal(Business.truckSlots(Vehicles.STARTER_ID, 0), 3)
		expect.equal(Business.truckSlots(Vehicles.STARTER_ID, 2), 5)
		expect.equal(Business.truckSlots("HeavyHauler", 5), Vehicles.MAX_SLOTS)
		expect.equal(Business.truckSlots("Nope", 2), 0)
	end)

	-- Level 3 unlocks the Box Truck and Family Move; next unlock is found from level 1.
	t.test("unlock lists", function()
		local at3 = Business.unlocksAt(3)
		expect.truthy(table.find(at3, "Box Truck") ~= nil)
		expect.truthy(table.find(at3, "Family Move jobs") ~= nil)
		local nextUnlock = Business.nextUnlock(1)
		expect.truthy(nextUnlock ~= nil)
		if nextUnlock then
			expect.equal(nextUnlock.level, 2)
		end
	end)

	-- Catalog integrity: every template's district and items exist, every job fits the
	-- biggest truck, and every item stack fits on a 5-spot site.
	t.test("catalogs are consistent", function()
		local biggest = 0
		for _, vehicle in Vehicles.list() do
			biggest = math.max(biggest, vehicle.cargoSlots)
			expect.truthy(vehicle.cargoSlots <= Vehicles.MAX_SLOTS)
		end
		for _, template in Contracts.list() do
			expect.truthy(Districts.get(template.district) ~= nil)
			if template.destinationDistrict then
				expect.truthy(Districts.get(template.destinationDistrict) ~= nil)
			end
			local count = 0
			for _, item in template.items do
				expect.truthy(Furniture.get(item.furnitureId) ~= nil)
				count += item.count
			end
			expect.truthy(count <= biggest)
			expect.truthy(count <= 5 * Contracts.MAX_STACK)
		end
	end)

	-- Every job tier can be reached: some truck bought by its level has enough slots
	-- (counting Cargo Straps, available from level 4).
	t.test("every job is reachable at its level", function()
		for _, template in Contracts.list() do
			local count = 0
			for _, item in template.items do
				count += item.count
			end
			local extras = if template.requiredLevel >= 4 then 1 else 0
			local fits = false
			for _, vehicle in Vehicles.list() do
				if vehicle.requiredLevel <= template.requiredLevel and vehicle.cargoSlots + extras >= count then
					fits = true
				end
			end
			expect.truthy(fits)
		end
	end)
end
