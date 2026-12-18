--!strict
-- Handles the FurnitureAction remote: pick up, drop, load into and unload from a truck.
-- Arguments arrive already shape-checked by Shared.Net.Schemas; here every request is checked
-- against server state: the item/truck exists, belongs to the player's active contract, the
-- player is close enough, and the item is in a state that allows the action.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CargoSystem = require(script.Parent.CargoSystem)
local ContractSystem = require(script.Parent.ContractSystem)
local DeliverySystem = require(script.Parent.DeliverySystem)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Net = require(ReplicatedStorage.Shared.Net)
local NotificationSystem = require(script.Parent.NotificationSystem)
local Schemas = require(ReplicatedStorage.Shared.Net.Schemas)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleSystem = require(script.Parent.VehicleSystem)

type Item = FurnitureSystem.Item

-- How far in front of the player a dropped item lands, and how far down we look for ground.
local DROP_FORWARD = 3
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
local function settleStack(contractId: string, removedAt: Vector3, height: number)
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
	if root == nil or (root.Position - item.root.Position).Magnitude > limit then
		deny(player, "Get closer to pick that up.")
		return
	end
	local below = item.restCFrame.Position
	local wasAtProperty = item.state == "AtProperty"
	local ok, err = FurnitureSystem.beginCarry(player, item)
	if not ok then
		deny(player, `Can't pick that up: {err}.`)
		return
	end
	if wasAtProperty then
		settleStack(contract.id, below, item.definition.restHeight * 2)
	end
end

-- Offsets (studs, in the player's facing frame: X right, Z forward) tried in order when
-- putting an item down: straight ahead first, then beside and behind the player.
local DROP_OFFSETS = {
	Vector3.new(0, 0, DROP_FORWARD),
	Vector3.new(0, 0, DROP_FORWARD - 1),
	Vector3.new(DROP_FORWARD, 0, 0),
	Vector3.new(-DROP_FORWARD, 0, 0),
	Vector3.new(0, 0, -DROP_FORWARD),
}

-- Ground under `spot`, or nil if there is none or it is a truck or another item (no stacking,
-- and trucks are loaded through cargo slots only).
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

-- Finds where a dropped item would rest: clear ground near the player.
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

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { item.model }
	if character then
		table.insert(exclude, character)
	end
	params.FilterDescendantsInstances = exclude

	for _, offset in DROP_OFFSETS do
		local spot = root.Position + right * offset.X + forward * offset.Z
		local ground = groundAt(spot, params)
		if ground then
			local position = ground + Vector3.new(0, item.definition.restHeight, 0)
			local cframe = CFrame.lookAt(position, position + forward)
			if not overlapsOtherItem(item, cframe) then
				return cframe
			end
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
		deny(player, "You can't put that down here.")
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

local function load(player: Player, truckId: string, slot: number)
	local truck = truckFor(player, truckId)
	if truck == nil then
		return
	end
	local result = CargoSystem.load(player, truck, slot)
	if not result.ok then
		deny(player, result.err)
		return
	end
	result.value.unloadedAtDestination = false
end

local function unload(player: Player, truckId: string, slot: number)
	local truck, contract = truckFor(player, truckId)
	if truck == nil or contract == nil then
		return
	end
	local atDestination = DeliverySystem.isTruckAtDestination(truck, contract.destination)
	local result = CargoSystem.unload(player, truck, slot)
	if not result.ok then
		deny(player, result.err)
		return
	end
	result.value.unloadedAtDestination = atDestination
end

local function onFurnitureAction(player: Player, args: Types.FurnitureActionArgs)
	if args.action == "PickUp" then
		pickUp(player, args.itemId)
	elseif args.action == "Drop" then
		drop(player)
	elseif args.action == "Load" then
		load(player, args.truckId, args.slot)
	elseif args.action == "Unload" then
		unload(player, args.truckId, args.slot)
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
