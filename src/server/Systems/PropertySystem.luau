--!strict
-- Reserves residential properties for contracts and spawns/clears their items.
-- A property belongs to at most one active contract at a time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local District = require(ServerScriptService.Server.World.District)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local HouseReservations = require(script.Parent.Parent.Logic.HouseReservations)

type Property = District.Property

-- property name -> contract id, with a random choice among free houses
local book = HouseReservations.new()

local PropertySystem = {}

function PropertySystem.hasFreeProperty(): boolean
	for _, property in District.getProperties() do
		if HouseReservations.isFree(book, property.name) then
			return true
		end
	end
	return false
end

-- Reserves a random free property for `contractId` and marks who is working there.
function PropertySystem.reserve(contractId: string, ownerUserId: number): Property?
	local properties = District.getProperties()
	local names: { string } = {}
	for _, property in properties do
		table.insert(names, property.name)
	end
	local name = HouseReservations.reserve(book, names, contractId)
	if name == nil then
		return nil
	end
	for _, property in properties do
		if property.name == name then
			property.model:SetAttribute("ActiveContractId", contractId)
			property.model:SetAttribute("ActiveOwnerUserId", ownerUserId)
			return property
		end
	end
	return nil
end

function PropertySystem.release(contractId: string)
	local released = HouseReservations.release(book, contractId)
	if #released == 0 then
		return
	end
	for _, property in District.getProperties() do
		if table.find(released, property.name) then
			property.model:SetAttribute("ActiveContractId", nil)
			property.model:SetAttribute("ActiveOwnerUserId", nil)
		end
	end
end

-- Spawns the template's items on the property's spots. Returns the item ids, or nil if the
-- property cannot hold them (everything spawned so far is removed again).
function PropertySystem.spawnItems(
	property: Property,
	template: Contracts.ContractTemplate,
	contractId: string,
	ownerUserId: number
): { string }?
	local ids: { string } = {}
	local spotIndex = 1
	for _, entry in template.items do
		local definition = Furniture.get(entry.furnitureId)
		for _ = 1, entry.count do
			local spot = property.boxSpots[spotIndex]
			if definition == nil or spot == nil then
				FurnitureSystem.destroyContract(contractId)
				warn(`[PropertySystem] {property.name} cannot hold contract items`)
				return nil
			end
			-- Spot parts mark the floor; the item rests on top of them.
			local floor = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2, 0)
			local item = FurnitureSystem.spawn(
				entry.furnitureId,
				floor * CFrame.new(0, definition.restHeight, 0),
				contractId,
				ownerUserId
			)
			if item == nil then
				FurnitureSystem.destroyContract(contractId)
				return nil
			end
			table.insert(ids, item.id)
			spotIndex += 1
		end
	end
	return ids
end

return PropertySystem
