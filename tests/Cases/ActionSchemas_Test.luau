--!strict
-- Tests for the M1 remote parsers in ReplicatedStorage.Shared.Net.Schemas:
-- ContractAction and FurnitureAction. Contract: each action accepts exactly its own fields
-- with the right types; ids are bounded strings. Load/Unload name only the truck: where an item
-- goes in the truck is the server's choice, so a slot field is refused.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)

local GUID = "0F8FAD5B-D9CB-469F-A165-70867728950E"

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	local function contractRejects(value: unknown)
		expect.falsy(Schemas.ContractAction(value).ok)
	end
	local function furnitureRejects(value: unknown)
		expect.falsy(Schemas.FurnitureAction(value).ok)
	end

	t.test("accept with id", function()
		local result = Schemas.ContractAction({ action = "Accept", contractId = GUID })
		expect.truthy(result.ok)
		if result.ok and result.value.action == "Accept" then
			expect.equal(result.value.contractId, GUID)
		end
	end)

	t.test("abandon and return to base without fields", function()
		expect.truthy(Schemas.ContractAction({ action = "Abandon" }).ok)
		expect.deepEqual(
			Schemas.ContractAction({ action = "ReturnToBase" }),
			{ ok = true, value = { action = "ReturnToBase" } }
		)
	end)

	t.test("tow takes no fields", function()
		expect.deepEqual(Schemas.ContractAction({ action = "Tow" }), { ok = true, value = { action = "Tow" } })
		contractRejects({ action = "Tow", contractId = GUID })
	end)

	-- No client message can complete or advance a contract.
	t.test("unknown contract actions rejected", function()
		contractRejects({ action = "Complete", contractId = GUID })
		contractRejects({ action = "Deliver" })
		contractRejects({ action = "SetState", contractId = GUID })
	end)

	t.test("bad contract ids rejected", function()
		contractRejects({ action = "Accept" })
		contractRejects({ action = "Accept", contractId = "" })
		contractRejects({ action = "Accept", contractId = 5 })
		contractRejects({ action = "Accept", contractId = string.rep("a", 65) })
		contractRejects({ action = "Abandon", contractId = GUID })
		contractRejects({ action = "ReturnToBase", contractId = GUID })
		contractRejects({ action = "Accept", contractId = GUID, payout = 1e9 })
		contractRejects("Accept")
		contractRejects(nil)
	end)

	t.test("pick up and drop", function()
		expect.truthy(Schemas.FurnitureAction({ action = "PickUp", itemId = GUID }).ok)
		expect.truthy(Schemas.FurnitureAction({ action = "Drop" }).ok)
	end)

	t.test("load and unload", function()
		expect.truthy(Schemas.FurnitureAction({ action = "Load", truckId = GUID }).ok)
		expect.truthy(Schemas.FurnitureAction({ action = "Unload", truckId = GUID }).ok)
		expect.truthy(Schemas.FurnitureAction({ action = "Door", truckId = GUID, open = false }).ok)
	end)

	-- Positions are decided by the server; any extra field is refused.
	t.test("client positions rejected", function()
		furnitureRejects({ action = "Drop", position = Vector3.zero })
		furnitureRejects({ action = "PickUp", itemId = GUID, cframe = CFrame.identity })
		furnitureRejects({ action = "Load", truckId = GUID, itemId = GUID })
	end)

	t.test("slots and bad truck ids rejected", function()
		furnitureRejects({ action = "Load", truckId = GUID, slot = 1 })
		furnitureRejects({ action = "Unload", truckId = GUID, slot = 3 })
		furnitureRejects({ action = "Load", truckId = GUID, slot = "1" })
		furnitureRejects({ action = "Door", truckId = GUID })
		furnitureRejects({ action = "Door", truckId = GUID, open = 1 })
		furnitureRejects({ action = "Door", truckId = GUID, open = true, itemId = GUID })
		furnitureRejects({ action = "Door", open = true })
		furnitureRejects({ action = "Load", truckId = GUID, open = true })
		furnitureRejects({ action = "Load" })
		furnitureRejects({ action = "Unload" })
		furnitureRejects({ action = "Unload", truckId = "" })
		furnitureRejects({ action = "Load", truckId = 5 })
		furnitureRejects({ action = "Load", truckId = string.rep("a", 65) })
	end)

	t.test("bad furniture shapes rejected", function()
		furnitureRejects({ action = "PickUp" })
		furnitureRejects({ action = "PickUp", itemId = 7 })
		furnitureRejects({ action = "Teleport", itemId = GUID })
		furnitureRejects({ GUID })
		furnitureRejects(nil)
	end)

	-- CompanyAction: exactly { action, id } with a known action and a bounded string id.
	t.test("company action parsing", function()
		local ok = Schemas.CompanyAction({ action = "BuyVehicle", id = "BoxTruck" })
		expect.truthy(ok.ok)
		if ok.ok then
			expect.equal(ok.value.action, "BuyVehicle")
			expect.equal(ok.value.id, "BoxTruck")
		end
		for _, action in
			{ "SelectVehicle", "BuyEquipment", "Hire", "Train", "Fire", "UnlockDistrict", "UpgradeBase", "WearLook" }
		do
			expect.truthy(Schemas.CompanyAction({ action = action, id = GUID }).ok)
		end
		expect.falsy(Schemas.CompanyAction({ action = "GrantMoney", id = "x" }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "BuyVehicle" }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "BuyVehicle", id = "" }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "BuyVehicle", id = string.rep("a", 65) }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "BuyVehicle", id = 5 }).ok)
		expect.falsy(Schemas.CompanyAction({ action = "BuyVehicle", id = "BoxTruck", price = 0 }).ok)
		expect.falsy(Schemas.CompanyAction("BuyVehicle").ok)
		expect.falsy(Schemas.CompanyAction(nil).ok)
	end)
end
