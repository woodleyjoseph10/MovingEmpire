--!strict
-- Delivery rules. An item counts as delivered only if it came off its contract's truck while
-- the truck was parked at the destination, and it is dropped inside the destination zone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local District = require(ServerScriptService.Server.World.District)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)
local Zones = require(ServerScriptService.Server.Logic.Zones)

type Result<T> = Types.Result<T>
type Item = FurnitureSystem.Item

local DeliverySystem = {}

function DeliverySystem.isTruckAtDestination(truck: VehicleSystem.Truck, destination: District.Destination): boolean
	return Zones.partContains(destination.zone, VehicleSystem.getPosition(truck), Zones.STREET)
end

function DeliverySystem.isInZone(destination: District.Destination, position: Vector3): boolean
	return Zones.partContains(destination.zone, position)
end

-- Checks whether dropping `item` at `position` delivers it. Does not change anything.
function DeliverySystem.canDeliver(item: Item, destination: District.Destination, position: Vector3): Result<boolean>
	if not DeliverySystem.isInZone(destination, position) then
		return { ok = false, err = "not in the drop-off zone" }
	end
	if not item.unloadedAtDestination then
		return { ok = false, err = "Deliveries must come off your truck at the destination." }
	end
	return { ok = true, value = true }
end

return DeliverySystem
