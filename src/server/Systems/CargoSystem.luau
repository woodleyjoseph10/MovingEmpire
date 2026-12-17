--!strict
-- Discrete cargo slots on trucks. The server decides where a loaded item sits (the slot
-- attachment); the client only names a slot index. Loaded items are welded to the chassis
-- so they stay attached while driving.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)

type Result<T> = Types.Result<T>
type Item = FurnitureSystem.Item
type Truck = VehicleSystem.Truck

-- truckId -> slot index -> itemId
local slotItems: { [string]: { [number]: string } } = {}

local CargoSystem = {}

local function slotsOf(truck: Truck): { [number]: string }
	local slots = slotItems[truck.id]
	if slots == nil then
		slots = {}
		slotItems[truck.id] = slots
	end
	return slots
end

local function slotAttachment(truck: Truck, slot: number): Attachment?
	if slot % 1 ~= 0 or slot < 1 or slot > #truck.slots then
		return nil
	end
	return truck.slots[slot]
end

local function withinReach(player: Player, position: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local limit = Furniture.SLOT_DISTANCE + Furniture.SERVER_DISTANCE_TOLERANCE
	return (root.Position - position).Magnitude <= limit
end

function CargoSystem.getItemIn(truck: Truck, slot: number): string?
	return slotsOf(truck)[slot]
end

function CargoSystem.countLoaded(truck: Truck): number
	local count = 0
	for _ in slotsOf(truck) do
		count += 1
	end
	return count
end

-- Validates and loads the item the player is carrying into `slot`.
-- Callers have already checked that the player may use this truck.
function CargoSystem.load(player: Player, truck: Truck, slot: number): Result<Item>
	local item = FurnitureSystem.getCarried(player)
	if item == nil then
		return { ok = false, err = "You're not carrying anything." }
	end
	if item.contractId ~= truck.contractId then
		return { ok = false, err = "That box doesn't belong in this truck." }
	end
	local attachment = slotAttachment(truck, slot)
	if attachment == nil then
		return { ok = false, err = "That cargo slot doesn't exist." }
	end
	local slots = slotsOf(truck)
	if slots[slot] ~= nil then
		return { ok = false, err = "That cargo slot is already full." }
	end
	if not VehicleSystem.isStationary(truck) then
		return { ok = false, err = "Stop the truck before loading." }
	end
	if not withinReach(player, attachment.WorldPosition) then
		return { ok = false, err = "Get closer to the truck." }
	end

	FurnitureSystem.endCarry(player)
	local cframe = attachment.WorldCFrame
	FurnitureSystem.attachTo(item, truck.chassis, cframe, "Loaded")
	slots[slot] = item.id
	attachment:SetAttribute("ItemId", item.id)
	return { ok = true, value = item }
end

-- Validates and takes the item out of `slot` into the player's hands.
function CargoSystem.unload(player: Player, truck: Truck, slot: number): Result<Item>
	if FurnitureSystem.getCarried(player) ~= nil then
		return { ok = false, err = "Your hands are full." }
	end
	local attachment = slotAttachment(truck, slot)
	if attachment == nil then
		return { ok = false, err = "That cargo slot doesn't exist." }
	end
	local slots = slotsOf(truck)
	local itemId = slots[slot]
	local item = if itemId then FurnitureSystem.get(itemId) else nil
	if item == nil then
		return { ok = false, err = "That cargo slot is empty." }
	end
	if not VehicleSystem.isStationary(truck) then
		return { ok = false, err = "Stop the truck before unloading." }
	end
	if not withinReach(player, attachment.WorldPosition) then
		return { ok = false, err = "Get closer to the truck." }
	end

	local ok, err = FurnitureSystem.beginCarry(player, item)
	if not ok then
		return { ok = false, err = err or "Can't pick that up." }
	end
	slots[slot] = nil
	attachment:SetAttribute("ItemId", "")
	return { ok = true, value = item }
end

-- Forgets a truck's cargo (items are destroyed by their owner system).
function CargoSystem.clear(truckId: string)
	slotItems[truckId] = nil
end

return CargoSystem
