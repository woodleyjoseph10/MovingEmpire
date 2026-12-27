--!strict
-- Truck cargo. Each truck has a cargo floor (Shared.Logic.CargoLayout); the server decides where a
-- loaded item sits, re-packing the load if needed, and welds it to the chassis so it stays put while
-- driving. Players load and unload at the tailgate only: Load puts the carried item in, Unload hands
-- out the top item nearest the back. The truck model shows progress in its CargoCount / CargoUsed
-- attributes (prompts and UI read them).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CargoLayout = require(ReplicatedStorage.Shared.Logic.CargoLayout)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)

type Result<T> = Types.Result<T>
type Item = FurnitureSystem.Item
type Truck = VehicleSystem.Truck

export type LoadResult = {
	item: Item,
	-- True when other items were moved to make room.
	rearranged: boolean,
}

-- truckId -> layout
local layouts: { [string]: CargoLayout.Layout } = {}

local CargoSystem = {}

local function layoutOf(truck: Truck): CargoLayout.Layout
	local layout = layouts[truck.id]
	if layout == nil then
		layout = CargoLayout.new(truck.cargo)
		layouts[truck.id] = layout
	end
	return layout
end

function CargoSystem.atTailgate(player: Player, truck: Truck): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local limit = Furniture.TAILGATE_DISTANCE + Furniture.SERVER_DISTANCE_TOLERANCE
	return (root.Position - truck.tailgate.WorldPosition).Magnitude <= limit
end

local function placeItem(truck: Truck, item: Item, placement: CargoLayout.Placement)
	local cframe = truck.cargoOrigin.WorldCFrame * CargoLayout.localCFrame(truck.cargo, placement, item.definition)
	FurnitureSystem.attachTo(item, truck.chassis, cframe, "Loaded")
end

local function publish(truck: Truck, layout: CargoLayout.Layout)
	truck.model:SetAttribute("CargoCount", CargoLayout.count(layout))
	truck.model:SetAttribute("CargoUsed", math.floor(CargoLayout.used(layout) * 100 + 0.5))
	local nextId = CargoLayout.nextOut(layout)
	local nextItem = if nextId then FurnitureSystem.get(nextId) else nil
	truck.model:SetAttribute("CargoNext", if nextItem then nextItem.definition.displayName else "")
end

function CargoSystem.countLoaded(truck: Truck): number
	return CargoLayout.count(layoutOf(truck))
end

-- Item ids in load order (oldest first), for probes and invariants.
function CargoSystem.loadedIds(truck: Truck): { string }
	return table.clone(layoutOf(truck).order)
end

-- Share of the cargo floor in use, 0..1.
function CargoSystem.used(truck: Truck): number
	return CargoLayout.used(layoutOf(truck))
end

-- Finds room for an item on the truck and puts it there, out of the hands of whoever carries it.
function CargoSystem.stow(truck: Truck, item: Item): Result<LoadResult>
	if item.contractId ~= truck.contractId then
		return { ok = false, err = "That doesn't belong in this truck." }
	end
	if not VehicleSystem.isStationary(truck) then
		return { ok = false, err = "Stop the truck before loading." }
	end
	if not truck.doorOpen then
		return { ok = false, err = "Open the truck's door first." }
	end
	local layout = layoutOf(truck)
	local placement, rearranged = CargoLayout.add(layout, item.id, item.definition)
	if placement == nil then
		return {
			ok = false,
			err = `There's no room left for the {item.definition.noun}. Load big furniture before boxes, or use a bigger truck.`,
		}
	end
	if item.holder then
		FurnitureSystem.endCarry(item.holder)
	end
	item.fell = false
	placeItem(truck, item, placement)
	if rearranged then
		for otherId, otherPlacement in layout.placements do
			local other = FurnitureSystem.get(otherId)
			if other and other ~= item then
				placeItem(truck, other, otherPlacement)
			end
		end
	end
	publish(truck, layout)
	return { ok = true, value = { item = item, rearranged = rearranged } }
end

-- Loads the item the player is carrying. Callers have already checked that the player may use
-- this truck.
function CargoSystem.load(player: Player, truck: Truck): Result<LoadResult>
	local item = FurnitureSystem.getCarried(player)
	if item == nil then
		return { ok = false, err = "You're not carrying anything." }
	end
	if not CargoSystem.atTailgate(player, truck) then
		return { ok = false, err = "Bring it to the back of the truck." }
	end
	return CargoSystem.stow(truck, item)
end

-- The item that comes out next: the top one nearest the back.
function CargoSystem.nextOut(truck: Truck): Item?
	local itemId = CargoLayout.nextOut(layoutOf(truck))
	return if itemId then FurnitureSystem.get(itemId) else nil
end

-- Takes an item off the truck's list; the caller has just put it somewhere else.
function CargoSystem.remove(truck: Truck, item: Item)
	local layout = layoutOf(truck)
	CargoLayout.remove(layout, item.id)
	publish(truck, layout)
end

-- Hands the next item out of the truck into the player's hands, held as the company's equipment allows.
function CargoSystem.unload(player: Player, truck: Truck, owned: { [string]: boolean }): Result<Item>
	if FurnitureSystem.getCarried(player) ~= nil then
		return { ok = false, err = "Your hands are full." }
	end
	local item = CargoSystem.nextOut(truck)
	if item == nil then
		return { ok = false, err = "The truck is empty." }
	end
	if not VehicleSystem.isStationary(truck) then
		return { ok = false, err = "Stop the truck before unloading." }
	end
	if not truck.doorOpen then
		return { ok = false, err = "Open the truck's door first." }
	end
	if not CargoSystem.atTailgate(player, truck) then
		return { ok = false, err = "Go to the back of the truck to unload." }
	end
	local ok, err = FurnitureSystem.beginCarry(player, item, Handling.hold(item.definition, owned))
	if not ok then
		return { ok = false, err = err or "Can't take that out." }
	end
	CargoSystem.remove(truck, item)
	return { ok = true, value = item }
end

-- Forgets a truck's cargo (items are destroyed by their owner system). A truck that is still there shows
-- itself as empty.
function CargoSystem.clear(truckId: string)
	layouts[truckId] = nil
	local truck = VehicleSystem.get(truckId)
	if truck then
		publish(truck, layoutOf(truck))
	end
end

return CargoSystem
