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

-- True when a property in `district` (any district if nil) is free.
function PropertySystem.hasFreeProperty(district: string?): boolean
	for _, property in District.getProperties() do
		if (district == nil or property.district == district) and HouseReservations.isFree(book, property.name) then
			return true
		end
	end
	return false
end

-- Reserves a random free property in `district` (any district if nil) for `contractId` and
-- marks who is working there.
function PropertySystem.reserve(contractId: string, ownerUserId: number, district: string?): Property?
	local properties = District.getProperties()
	local names: { string } = {}
	for _, property in properties do
		if district == nil or property.district == district then
			table.insert(names, property.name)
		end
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

-- Spawns the template's items on the property's spots, stacking them up to
-- Contracts.MAX_STACK high once every spot holds one. Returns the item ids, or nil if the
-- property cannot hold them (everything spawned so far is removed again).
function PropertySystem.spawnItems(
	property: Property,
	template: Contracts.ContractTemplate,
	contractId: string,
	ownerUserId: number
): { string }?
	local ids: { string } = {}
	local spots = property.boxSpots
	local placed = 0
	-- Height of each spot's stack so far.
	local stackHeight: { [number]: number } = {}
	for _, entry in template.items do
		local definition = Furniture.get(entry.furnitureId)
		for _ = 1, entry.count do
			local spotIndex = placed % math.max(1, #spots) + 1
			local layer = placed // math.max(1, #spots)
			local spot = spots[spotIndex]
			if definition == nil or spot == nil or layer >= Contracts.MAX_STACK then
				FurnitureSystem.destroyContract(contractId)
				warn(`[PropertySystem] {property.name} cannot hold contract items`)
				return nil
			end
			-- Spot parts mark the floor; the item rests on top of them (or of the stack).
			local base = stackHeight[spotIndex] or 0
			local floor = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2 + base, 0)
			stackHeight[spotIndex] = base + definition.restHeight * 2
			placed += 1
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
		end
	end
	return ids
end

return PropertySystem
