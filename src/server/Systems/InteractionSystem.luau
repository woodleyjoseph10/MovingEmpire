--!strict
-- Handles the FurnitureAction remote: pick up, drop, load into and unload from a truck (at its
-- tailgate; CargoSystem decides where each item sits).
-- Arguments arrive already shape-checked by Shared.Net.Schemas; here every request is checked
-- against server state: the item/truck exists, belongs to the player's active contract, the
-- player is close enough, and the item is in a state that allows the action.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local BusinessSystem = require(script.Parent.BusinessSystem)
local CargoSystem = require(script.Parent.CargoSystem)
local CollisionGroups = require(ServerScriptService.Server.World.CollisionGroups)
local ContractSystem = require(script.Parent.ContractSystem)
local DeliverySystem = require(script.Parent.DeliverySystem)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local Net = require(ReplicatedStorage.Shared.Net)
local NotificationSystem = require(script.Parent.NotificationSystem)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)

type Item = FurnitureSystem.Item

-- How far in front of the player a dropped item lands, and how far down we look for ground.
local DROP_PROBE_UP = 3
local DROP_PROBE_DOWN = 12

local InteractionSystem = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function deny(player: Player, text: string)
	NotificationSystem.notify(player, "Error", text)
end

-- The player's contract, if it is still in progress.
local function workingContract(player: Player): ContractSystem.Contract?
	local contract = ContractSystem.getActive(player)
	if contract == nil or contract.ended or contract.state == "Completed" then
		return nil
	end
	return contract
end

-- Items of a job can start stacked on a spot (PropertySystem). When one is picked up, the
-- items resting above it in the same stack move down to fill the gap.
function InteractionSystem.settleStack(contractId: string, removedAt: Vector3, height: number)
	for _, other in FurnitureSystem.forContract(contractId) do
		local rest = other.restCFrame.Position
		if
			other.state == "AtProperty"
			and other.holder == nil
			and rest.Y > removedAt.Y + 0.1
			and Vector2.new(rest.X - removedAt.X, rest.Z - removedAt.Z).Magnitude < 0.5
		then
			FurnitureSystem.restAt(other, other.restCFrame - Vector3.new(0, height, 0), "AtProperty")
		end
	end
end

-- Distance from a point to the nearest point of the item (big pieces are long).
local function distanceToItem(position: Vector3, item: Item): number
	local localPoint = item.root.CFrame:PointToObjectSpace(position)
	local half = item.root.Size / 2
	local nearest = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	return (localPoint - nearest).Magnitude
end

local function pickUp(player: Player, itemId: string)
	local contract = workingContract(player)
	local item = FurnitureSystem.get(itemId)
	if item == nil then
		return
	end
	-- Ownership: only items of the player's own active contract.
	if contract == nil or item.contractId ~= contract.id or item.ownerUserId ~= player.UserId then
		deny(player, "That isn't yours to move.")
		return
	end
	if item.state ~= "AtProperty" and item.state ~= "Dropped" then
		return -- carried, loaded (use Unload) or already delivered
	end
	local root = rootOf(player)
	local limit = Furniture.PICKUP_DISTANCE + Furniture.SERVER_DISTANCE_TOLERANCE
	if root == nil or distanceToItem(root.Position, item) > limit then
		deny(player, "Get closer to pick that up.")
		return
	end
	local below = item.restCFrame.Position
	local wasAtProperty = item.state == "AtProperty"
	local hold = Handling.hold(item.definition, BusinessSystem.getEquipment(player))
	local ok, err = FurnitureSystem.beginCarry(player, item, hold)
	if not ok then
		deny(player, `Can't pick that up: {err}.`)
		return
	end
	if wasAtProperty then
		InteractionSystem.settleStack(contract.id, below, item.definition.restHeight * 2)
	end
end

-- Ground under `spot`, or nil if there is none or it is a truck or another item (no stacking,
-- and trucks are loaded at the tailgate only).
local function groundAt(spot: Vector3, params: RaycastParams): Vector3?
	local result = Workspace:Raycast(
		spot + Vector3.new(0, DROP_PROBE_UP, 0),
		Vector3.new(0, -(DROP_PROBE_UP + DROP_PROBE_DOWN), 0),
		params
	)
	if result == nil then
		return nil
	end
	local hit = result.Instance
	local vehicles = Workspace:FindFirstChild("Vehicles")
	local furniture = Workspace:FindFirstChild("Furniture")
	if (vehicles and hit:IsDescendantOf(vehicles)) or (furniture and hit:IsDescendantOf(furniture)) then
		return nil
	end
	return result.Position
end

-- True if `item` resting at `cframe` would sit inside another item. The ground probe only
-- looks under the centre, so two players dropping boxes on the same spot could otherwise
-- leave them interpenetrating.
local function overlapsOtherItem(item: Item, cframe: CFrame): boolean
	local furniture = Workspace:FindFirstChild("Furniture")
	if furniture == nil then
		return false
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { furniture }
	params.MaxParts = 8
	-- Slightly smaller than the box, so resting side by side does not count.
	local size = item.root.Size * 0.9
	for _, part in Workspace:GetPartBoundsInBox(cframe, size, params) do
		if not part:IsDescendantOf(item.model) then
			return true
		end
	end
	return false
end

-- True if `item` resting at `cframe` would sit inside a wall, a piece of decor or a truck. Parts
-- whose top is at the item's base (floors, rugs, lawns) do not count, and neither does the kerb beside it.
local function blockedByWorld(item: Item, cframe: CFrame, character: Model?): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { item.model }
	local furniture = Workspace:FindFirstChild("Furniture")
	if furniture then
		table.insert(exclude, furniture)
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	if character then
		table.insert(exclude, character)
	end
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	params.MaxParts = 16
	local base = cframe.Position.Y - item.definition.restHeight
	local size = item.root.Size * Vector3.new(0.9, 1, 0.9) - Vector3.new(0, 0.3, 0)
	for _, part in Workspace:GetPartBoundsInBox(cframe * CFrame.new(0, 0.15, 0), size, params) do
		if part.CollisionGroup ~= CollisionGroups.SIDEWALK and part.Position.Y + part.Size.Y / 2 > base + 0.3 then
			return true
		end
	end
	return false
end

-- The item at rest on the ground under `spot`, or nil if it has no room there.
function InteractionSystem.restOn(item: Item, spot: Vector3, turn: CFrame, character: Model?): CFrame?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { item.model }
	if character then
		table.insert(exclude, character)
	end
	params.FilterDescendantsInstances = exclude
	local ground = groundAt(spot, params)
	if ground then
		local cframe = CFrame.new(ground + Vector3.new(0, item.definition.restHeight, 0)) * turn
		if not overlapsOtherItem(item, cframe) and not blockedByWorld(item, cframe, character) then
			return cframe
		end
	end
	return nil
end

-- Finds where a dropped item would rest: where it is held first, then beside or behind the player.
local function dropCFrame(player: Player, item: Item): CFrame?
	local root = rootOf(player)
	if root == nil then
		return nil
	end
	local character = player.Character
	local look = root.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	end
	forward = forward.Unit
	local right = forward:Cross(Vector3.yAxis)
	-- Keep the item's carried heading (long pieces are carried lengthwise).
	local _, yaw = item.root.CFrame:ToEulerAnglesYXZ()
	local turn = CFrame.Angles(0, yaw, 0)
	local size = item.definition.dimensions
	local reach = math.max(size.X, size.Z) / 2 + 1.5

	local held = item.root.Position
	local spots = {
		Vector3.new(held.X, root.Position.Y, held.Z),
		root.Position + forward * (reach - 1),
		root.Position + right * reach,
		root.Position - right * reach,
		root.Position - forward * reach,
	}
	for _, spot in spots do
		local cframe = InteractionSystem.restOn(item, spot, turn, character)
		if cframe then
			return cframe
		end
	end
	return nil
end

local function drop(player: Player)
	local item = FurnitureSystem.getCarried(player)
	if item == nil then
		return
	end
	local cframe = dropCFrame(player, item)
	if cframe == nil then
		deny(player, "No room to put that down here. Find a clear spot.")
		return
	end
	local contract = ContractSystem.getById(item.contractId)
	local state: FurnitureSystem.ItemState = "Dropped"
	if contract and DeliverySystem.isInZone(contract.destination, cframe.Position) then
		local check = DeliverySystem.canDeliver(item, contract.destination, cframe.Position)
		if check.ok then
			state = "Delivered"
		else
			deny(player, check.err)
			return
		end
	end
	FurnitureSystem.endCarry(player)
	FurnitureSystem.restAt(item, cframe, state)
end

local function truckFor(player: Player, truckId: string): (VehicleSystem.Truck?, ContractSystem.Contract?)
	local truck = VehicleSystem.get(truckId)
	if truck == nil then
		return nil, nil
	end
	local contract = workingContract(player)
	if contract == nil or contract.truck.id ~= truck.id or truck.ownerUserId ~= player.UserId then
		deny(player, "That's not your truck.")
		return nil, nil
	end
	return truck, contract
end

local function load(player: Player, truckId: string)
	local truck = truckFor(player, truckId)
	if truck == nil then
		return
	end
	local result = CargoSystem.load(player, truck)
	if not result.ok then
		deny(player, result.err)
		return
	end
	local item = result.value.item
	item.unloadedAtDestination = false
	if result.value.rearranged then
		NotificationSystem.notify(player, "Info", `The crew shuffled the load to fit the {item.definition.noun}.`)
	end
end

local function unload(player: Player, truckId: string)
	local truck, contract = truckFor(player, truckId)
	if truck == nil or contract == nil then
		return
	end
	local atDestination = DeliverySystem.isTruckAtDestination(truck, contract.destination)
	local result = CargoSystem.unload(player, truck, BusinessSystem.getEquipment(player))
	if not result.ok then
		deny(player, result.err)
		return
	end
	result.value.unloadedAtDestination = atDestination
end

-- Rolls the back door of the player's own truck up or down; works between jobs too.
local function door(player: Player, truckId: string, open: boolean)
	local truck = VehicleSystem.get(truckId)
	if truck == nil then
		return
	end
	if truck.ownerUserId ~= player.UserId then
		deny(player, "That's not your truck.")
	elseif not VehicleSystem.isStationary(truck) then
		deny(player, "Stop the truck first.")
	elseif not CargoSystem.atTailgate(player, truck) then
		deny(player, "Go to the back of the truck.")
	else
		VehicleSystem.setDoor(truck, open)
	end
end

local function onFurnitureAction(player: Player, args: Types.FurnitureActionArgs)
	if args.action == "PickUp" then
		pickUp(player, args.itemId)
	elseif args.action == "Drop" then
		drop(player)
	elseif args.action == "Load" then
		load(player, args.truckId)
	elseif args.action == "Unload" then
		unload(player, args.truckId)
	elseif args.action == "Door" then
		door(player, args.truckId, args.open)
	end
end

function InteractionSystem.init()
	ServerNet.onEvent(Net.Names.FurnitureAction, Schemas.FurnitureAction, onFurnitureAction)
	VehicleSystem.AccessDenied:Connect(function(truck: VehicleSystem.Truck, player: Player)
		if player.Parent == Players and player.UserId ~= truck.ownerUserId then
			deny(player, "That's not your truck.")
		elseif player.Parent == Players then
			deny(player, "Put the box down before driving.")
		end
	end)
end

return InteractionSystem
