--!strict
-- Tests for ReplicatedStorage.Shared.Logic.Business: purchase and unlock rules the server
-- applies before spending money, and the shared catalogs they rely on.
-- Contract: purchases need the level, the money and not already owning the thing; hires need
-- a free roster slot; jobs need the level, an open district and a truck the whole load packs into.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local CargoLayout = require(ReplicatedStorage.Shared.Logic.CargoLayout)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local starterOwned = { [Vehicles.STARTER_ID] = true }

	-- A truck can be bought with the level and the money.
	t.test("vehicle purchase succeeds when unlocked and affordable", function()
		local result = Business.checkVehiclePurchase(3, 3500, starterOwned, 2, "BoxTruck")
		expect.truthy(result.ok)
	end)

	-- Too low a level, too little money, already owned or unknown id: refused.
	t.test("vehicle purchase refusals", function()
		expect.falsy(Business.checkVehiclePurchase(2, 99999, starterOwned, 2, "BoxTruck").ok)
		expect.falsy(Business.checkVehiclePurchase(3, 3499, starterOwned, 2, "BoxTruck").ok)
		expect.falsy(Business.checkVehiclePurchase(99, 99999, starterOwned, 2, Vehicles.STARTER_ID).ok)
		expect.falsy(Business.checkVehiclePurchase(99, 99999, starterOwned, 2, "Spaceship").ok)
	end)

	-- A truck needs a free bay in the yard.
	t.test("a full yard takes no more trucks", function()
		local two = { [Vehicles.STARTER_ID] = true, CityVan = true }
		expect.falsy(Business.checkVehiclePurchase(3, 3500, two, 2, "BoxTruck").ok)
		expect.truthy(Business.checkVehiclePurchase(3, 3500, two, 3, "BoxTruck").ok)
	end)

	-- Base upgrades go one step at a time, with the level and the money; a step already built is never sold again.
	t.test("base upgrade rules", function()
		local start = Base.start()
		expect.truthy(Business.checkBaseUpgrade(2, 1500, start, "Yard2").ok)
		expect.falsy(Business.checkBaseUpgrade(1, 1500, start, "Yard2").ok)
		expect.falsy(Business.checkBaseUpgrade(2, 1499, start, "Yard2").ok)
		expect.falsy(Business.checkBaseUpgrade(99, 1e6, start, "Yard3").ok)
		expect.falsy(Business.checkBaseUpgrade(99, 1e6, { Office = 1, Yard = 2 }, "Yard2").ok)
		expect.falsy(Business.checkBaseUpgrade(99, 1e6, start, "Pool1").ok)
	end)

	-- The office adds crew places to those of the level, never beyond what a saved roster may hold.
	t.test("office crew places", function()
		local full = { Office = #Base.STEPS.Office, Yard = 1 }
		expect.equal(Business.employeeCapacity(12, Base.crew(Base.start())), 5)
		expect.equal(Business.employeeCapacity(12, Base.crew(full)), Employees.MAX_ROSTER)
		expect.falsy(Business.checkHire(12, 99999, 5, 0, "Mover").ok)
		expect.truthy(Business.checkHire(12, 99999, 5, 1, "Mover").ok)
	end)

	-- Every step costs more and gives at least as much as the one before; the largest yard holds the whole fleet.
	t.test("base steps are consistent", function()
		for _, track in Base.TRACKS do
			local steps = Base.STEPS[track]
			expect.equal(steps[1].price, 0)
			for index, step in steps do
				expect.equal(step.index, index)
				expect.equal(Base.get(step.id), step)
				local before = steps[index - 1]
				if before then
					expect.truthy(step.price > before.price and step.requiredLevel > before.requiredLevel)
					expect.truthy(step.crew >= before.crew and step.bays >= before.bays)
				end
			end
		end
		expect.equal(Base.bays({ Yard = #Base.STEPS.Yard }), #Vehicles.list())
		expect.equal(Base.next({ Yard = #Base.STEPS.Yard }, "Yard"), nil)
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
		expect.truthy(Business.checkHire(2, mover.hireCost, 0, 0, "Mover").ok)
		expect.falsy(Business.checkHire(1, 99999, 0, 0, "Mover").ok)
		expect.falsy(Business.checkHire(2, 99999, 1, 0, "Mover").ok)
		expect.falsy(Business.checkHire(2, mover.hireCost - 1, 0, 0, "Mover").ok)
		expect.falsy(Business.checkHire(99, 99999, 0, 0, "Wizard").ok)
	end)

	-- Each training adds the same to the walking speed of a new hire.
	t.test("trained crew walk faster", function()
		expect.equal(Employees.pace(1), 1)
		expect.equal(Employees.pace(2), 1.25)
		expect.equal(Employees.pace(Employees.MAX_SKILL), 1.5)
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

	local function facts(level: number, districts: { [string]: boolean }, vehicleId: string, extraStack: number?)
		return {
			level = level,
			districts = districts,
			cargo = Business.truckCargo(vehicleId, extraStack or 0),
			truckName = vehicleId,
		}
	end

	-- Jobs need level, an open district and a truck the whole load packs into.
	t.test("contract gating", function()
		local neighborhood = Contracts.get("NeighborhoodMove")
		local family = Contracts.get("FamilyMove")
		local shop = Contracts.get("ShopRelocation")
		local estate = Contracts.get("EstateMove")
		assert(neighborhood and family and shop and estate, "templates exist")
		expect.truthy(Business.checkContract(facts(1, {}, "StarterTruck"), Contracts.STARTER).ok)
		-- The jobs before the first bigger truck are open by level 2 and fit the starter bed.
		for _, id in { "BoxRun", "StudioMove", "BedroomMove" } do
			local intro = Contracts.get(id)
			assert(intro, id)
			expect.truthy(Business.checkContract(facts(2, {}, "StarterTruck"), intro).ok)
			expect.truthy(intro.order < neighborhood.order)
		end
		-- A sofa, an armchair and 4 boxes overflow the starter bed but fit the van.
		expect.falsy(Business.checkContract(facts(2, {}, "StarterTruck"), neighborhood).ok)
		expect.truthy(Business.checkContract(facts(2, {}, "CityVan"), neighborhood).ok)
		-- Level first, then the truck: a family home needs the Box Truck.
		expect.falsy(Business.checkContract(facts(2, {}, "BoxTruck"), family).ok)
		expect.falsy(Business.checkContract(facts(3, {}, "CityVan"), family).ok)
		expect.truthy(Business.checkContract(facts(3, {}, "BoxTruck"), family).ok)
		-- District gating still applies.
		expect.falsy(Business.checkContract(facts(9, {}, "HeavyHauler"), shop).ok)
		expect.truthy(Business.checkContract(facts(4, { Commercial = true }, "BoxTruck"), shop).ok)
		-- The estate takes the Heavy Hauler.
		local premium = { PremiumEstates = true }
		expect.falsy(Business.checkContract(facts(12, premium, "LargeMover", 2), estate).ok)
		expect.truthy(Business.checkContract(facts(12, premium, "HeavyHauler"), estate).ok)
		-- An unknown truck never qualifies.
		expect.falsy(Business.checkContract(facts(1, {}, "Nope"), Contracts.STARTER).ok)
	end)

	-- Cargo floors come from the truck; upgrades only raise the box stack, capped.
	t.test("truck cargo", function()
		local starter = Business.truckCargo(Vehicles.STARTER_ID, 0)
		assert(starter, "starter cargo")
		expect.equal(starter.width, 6)
		expect.equal(starter.length, 6)
		expect.equal(starter.stack, 2)
		local strapped = Business.truckCargo(Vehicles.STARTER_ID, 2)
		assert(strapped, "strapped cargo")
		expect.equal(strapped.stack, 3)
		expect.equal(strapped.length, 6)
		local hauler = Business.truckCargo("HeavyHauler", 50)
		assert(hauler, "hauler cargo")
		expect.equal(hauler.stack, 4)
		expect.equal(Business.truckCargo("Nope", 2), nil)
		-- The first upgrade is worth buying whatever the truck.
		for _, vehicle in Vehicles.list() do
			expect.truthy(vehicle.cargo.maxStack > vehicle.cargo.stack)
		end
	end)

	-- Level 3 unlocks the Box Truck and Family Move; next unlock is found from level 1.
	t.test("unlock lists", function()
		local at3 = Business.unlocksAt(3)
		expect.truthy(table.find(at3, "Box Truck") ~= nil)
		expect.truthy(table.find(at3, "Family Move jobs") ~= nil)
		-- The level-up reveal shows the first one big, and has a picture for each.
		expect.equal(Business.unlocks(3)[1].vehicleId, "BoxTruck")
		expect.truthy(table.find(Business.unlocksAt(2), "1 crew place"))
		expect.truthy(table.find(Business.unlocksAt(4), "2 crew places"))
		for level = 1, 20 do
			for _, unlock in Business.unlocks(level) do
				expect.truthy(Icons.LIST[unlock.icon] ~= nil)
			end
		end
		local nextUnlock = Business.nextUnlock(1)
		expect.truthy(nextUnlock ~= nil)
		if nextUnlock then
			expect.equal(nextUnlock.level, 2)
		end
	end)

	-- Catalog integrity: every template's district and items exist, every job packs into the
	-- biggest truck, and the boxes fit stacked on a 5-spot site.
	t.test("catalogs are consistent", function()
		local biggest = Business.truckCargo("HeavyHauler", 0)
		assert(biggest, "hauler cargo")
		for _, template in Contracts.list() do
			expect.truthy(Districts.get(template.district) ~= nil)
			if template.destinationDistrict then
				expect.truthy(Districts.get(template.destinationDistrict) ~= nil)
			end
			local boxes = 0
			for _, item in template.items do
				local definition = Furniture.get(item.furnitureId)
				expect.truthy(definition ~= nil)
				if definition and definition.size == "Small" then
					boxes += item.count
				end
			end
			expect.truthy(CargoLayout.fits(biggest, Business.contractItems(template)))
			expect.truthy(boxes <= 5 * Contracts.MAX_STACK)
		end
	end)

	-- Every job tier can be reached: some truck unlocked by its level packs the whole load
	-- (without any cargo upgrade).
	t.test("every job is reachable at its level", function()
		for _, template in Contracts.list() do
			local fits = false
			for _, vehicle in Vehicles.list() do
				local cargo = Business.truckCargo(vehicle.id, 0)
				if
					vehicle.requiredLevel <= template.requiredLevel
					and cargo
					and CargoLayout.fits(cargo, Business.contractItems(template))
				then
					fits = true
				end
			end
			expect.truthy(fits)
		end
	end)
end
