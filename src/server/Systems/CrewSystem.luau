--!strict
-- The crew's real work at a job, each by their role (Shared.Config.Employees): a Mover carries items from the house to
-- the truck and from the truck to the lawn, a Packer wraps them, a Driver opens and shuts the back door. JobNpcSystem
-- brings the people and starts `work` for each. They follow the same rules as the player: the truck stands still at
-- the place, its door is open, and the server's cargo and delivery checks decide.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BusinessSystem = require(script.Parent.BusinessSystem)
local CargoSystem = require(script.Parent.CargoSystem)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local ContractSystem = require(script.Parent.ContractSystem)
local DeliverySystem = require(script.Parent.DeliverySystem)
local District = require(script.Parent.Parent.World.District)
local DropSpots = require(script.Parent.Parent.Logic.DropSpots)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local Handling = require(ReplicatedStorage.Shared.Logic.Handling)
local InteractionSystem = require(script.Parent.InteractionSystem)
local Npc = require(script.Parent.Parent.World.Npc)
local VehicleSystem = require(script.Parent.VehicleSystem)
local WalkPath = require(ReplicatedStorage.Shared.Logic.WalkPath)
local Zones = require(script.Parent.Parent.Logic.Zones)

type Contract = ContractSystem.Contract
type Item = FurnitureSystem.Item

export type Worker = {
	npc: Npc.Npc,
	role: string,
	skill: number,
	-- Place in the line of the crew: two never stand on the same spot at the truck.
	index: number,
}

local THINK_SECONDS = 0.4
-- Studs per second of a new hire, empty-handed and with a small item; bigger ones are slower (Handling), trained
-- people faster (Employees.pace).
local WALK_SPEED, CARRY_SPEED = 11, 9
-- From the middle of a person to the thing they work on.
local REACH = 2.6
local WRAP_SECONDS = 4.5
-- How long somebody with their hands full waits for the truck's door.
local DOOR_PATIENCE = 12
local LINE_SECONDS = 4
-- A mover takes this size from this skill.
local SKILL_FOR: { [Furniture.Size]: number } = { Small = 1, Medium = 2, Large = 3 }

-- Items somebody of the crew is on the way to, and those they cannot get to, by item id.
local claimed: { [string]: boolean } = {}
local unreachable: { [string]: boolean } = {}

local CrewSystem = {}

function CrewSystem.canCarry(skill: number, size: Furniture.Size): boolean
	return skill >= SKILL_FOR[size]
end

local function ground(npc: Npc.Npc): Vector3
	return npc.root.Position - Vector3.new(0, Npc.height(npc), 0)
end

-- The way round walls and furniture, ending `short` studs before `target`; nil if there is none. With room to spare if
-- possible, else through the narrow doorways some homes have.
local function wayTo(from: Vector3, target: Vector3, short: number): { Vector3 }?
	for _, radius in { 1.5, 1.1 } do
		local path = PathfindingService:CreatePath({ AgentRadius = radius, AgentHeight = 5, AgentCanJump = false })
		local ok = pcall(function()
			path:ComputeAsync(from, target)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			local points: { Vector3 } = {}
			for _, waypoint in path:GetWaypoints() do
				table.insert(points, waypoint.Position)
			end
			return if #points > 1 then WalkPath.shorten(points, short) else nil
		end
	end
	return nil
end

-- Walks there; false when there is no way or `goOn` says to stop. `straight`: without a way, simply cross the open ground.
local function walkTo(
	worker: Worker,
	target: Vector3,
	short: number,
	speed: number,
	goOn: () -> boolean,
	straight: boolean?
): boolean
	local from = ground(worker.npc)
	if (target - from).Magnitude <= short + 0.5 then
		return true
	end
	local points = wayTo(from, target, short) or (if straight then WalkPath.shorten({ from, target }, short) else nil)
	return points ~= nil and Npc.walk(worker.npc, points, speed * Employees.pace(worker.skill), goOn)
end

local function truckStandsAt(contract: Contract, zone: BasePart): boolean
	return VehicleSystem.isStationary(contract.truck)
		and Zones.partContains(zone, VehicleSystem.getPosition(contract.truck), Zones.STREET)
end

-- Behind the truck, each a step aside.
local function tailgateSpot(contract: Contract, index: number): Vector3
	local truck = contract.truck
	local side = truck.chassis.CFrame.RightVector * (if index % 2 == 0 then 2.4 else -2.4)
	local spot = truck.tailgate.WorldPosition + side - truck.chassis.CFrame.LookVector
	return Vector3.new(spot.X, truck.chassis.Position.Y - truck.chassis.Size.Y / 2, spot.Z)
end

local function isLoading(contract: Contract): boolean
	return contract.state == "Accepted" or contract.state == "Loading"
end

-- The nearest item still in the house that passes `wanted`, the top one of its stack first.
local function nearestItem(contract: Contract, from: Vector3, wanted: (Item) -> boolean): Item?
	local best: Item? = nil
	local least = math.huge
	for _, item in FurnitureSystem.forContract(contract.id) do
		if item.state ~= "AtProperty" or claimed[item.id] or unreachable[item.id] or not wanted(item) then
			continue
		end
		local offset = item.restCFrame.Position - from
		local distance = Vector2.new(offset.X, offset.Z).Magnitude - offset.Y * 0.1
		if distance < least then
			best, least = item, distance
		end
	end
	return best
end

local function take(worker: Worker, contract: Contract, item: Item): number
	local hold = Handling.hold(item.definition, BusinessSystem.getEquipment(contract.owner))
	FurnitureSystem.crewCarry(item, worker.npc.root, hold, contract.owner:GetAttribute("ToolLook") :: string?)
	Npc.pose(worker.npc, true)
	return CARRY_SPEED * hold.speedFactor
end

-- One item from the house into the truck. False when there is nothing to do.
local function loadOne(worker: Worker, contract: Contract, goOn: () -> boolean): boolean
	local npc = worker.npc
	local item = nearestItem(contract, ground(npc), function(candidate: Item): boolean
		return CrewSystem.canCarry(worker.skill, candidate.definition.size)
	end)
	if item == nil then
		return false
	end
	claimed[item.id] = true
	local function going(): boolean
		return goOn() and isLoading(contract) and item.state == "AtProperty"
	end
	local floor = item.restCFrame.Position * Vector3.new(1, 0, 1)
		+ Vector3.new(0, item.restCFrame.Position.Y - item.definition.restHeight, 0)
	local reach = REACH + math.min(item.root.Size.X, item.root.Size.Z) / 2 - 1
	if not walkTo(worker, floor, reach, WALK_SPEED, going) then
		if going() then
			unreachable[item.id] = true -- the player can get it
		end
	elseif going() then
		local below, height = item.restCFrame.Position, item.definition.restHeight * 2
		local speed = take(worker, contract, item)
		InteractionSystem.settleStack(contract.id, below, height)
		local function carrying(): boolean
			return goOn() and item.crew and truckStandsAt(contract, contract.property.zone)
		end
		local there = walkTo(worker, tailgateSpot(contract, worker.index), 0, speed, carrying)
		local patience = os.clock() + DOOR_PATIENCE
		if there and not contract.truck.doorOpen then
			Npc.say(npc, "Can you open the door?", LINE_SECONDS)
		end
		while there and carrying() and not contract.truck.doorOpen and os.clock() < patience do
			task.wait(THINK_SECONDS)
		end
		local stowed = there and carrying() and CargoSystem.stow(contract.truck, item).ok
		if not stowed then
			if there then
				unreachable[item.id] = true -- no room for it, or the door stays shut
			end
			if item.crew and FurnitureSystem.get(item.id) then
				FurnitureSystem.returnToRest(item)
			end
		end
	end
	Npc.pose(npc, false)
	claimed[item.id] = nil
	return true
end

-- The part of a zone that belongs to the place itself, along the zone's Z: the lawn and the house of a home, the
-- sidewalk before the door of a work site.
local function ownGround(destination: District.Destination): (number, number)
	local zone = destination.zone
	local half = zone.Size.Z / 2
	if destination.model:FindFirstChild("LoadingBay") then
		return -half, CityLayout.CLASSES.Street.sidewalk - half
	end
	-- The marker of a home stands at the kerb, on the side of the street.
	return zone.CFrame:PointToObjectSpace(destination.marker.Position).Z + CityLayout.CLASSES.Home.sidewalk, half
end

-- Whether somebody with their hands full can go there from the truck in one line: no wall, fence or hedge between.
local function isOpenWay(contract: Contract, rest: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, name in { "Furniture", "Vehicles" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(exclude, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true
	local height = contract.destination.marker.Position.Y + 0.6
	local behind = contract.truck.tailgate.WorldPosition
	local from, to = Vector3.new(behind.X, height, behind.Z), Vector3.new(rest.X, height, rest.Z)
	return Workspace:Raycast(from, to - from, params) == nil
end

-- A free place on the lawn near the truck; one behind a fence or in the house only when nothing else is left.
local function dropSpot(contract: Contract, item: Item): CFrame?
	local zone = contract.destination.zone
	local margin = math.max(item.root.Size.X, item.root.Size.Z) / 2 + 0.5
	local behind = zone.CFrame:PointToObjectSpace(contract.truck.tailgate.WorldPosition)
	local near, far = ownGround(contract.destination)
	local second: CFrame? = nil
	for _, place in DropSpots.order(zone.Size, margin, behind, near, far) do
		local spot = zone.CFrame * place
		local above = Vector3.new(spot.X, contract.destination.marker.Position.Y + 1, spot.Z)
		local rest = InteractionSystem.restOn(item, above, zone.CFrame.Rotation, nil)
		if rest and DeliverySystem.isInZone(contract.destination, rest.Position) then
			if isOpenWay(contract, rest.Position) then
				return rest
			end
			second = second or rest
		end
	end
	return second
end

-- One item from the truck to the lawn. False when there is nothing to do.
local function unloadOne(worker: Worker, contract: Contract, goOn: () -> boolean): boolean
	local truck = contract.truck
	local function mayTake(): Item?
		local item = CargoSystem.nextOut(truck)
		local ready = truck.doorOpen and truckStandsAt(contract, contract.destination.zone)
		return if ready and item and CrewSystem.canCarry(worker.skill, item.definition.size) then item else nil
	end
	if mayTake() == nil then
		return false
	end
	local spot = tailgateSpot(contract, worker.index)
	walkTo(worker, spot, 0, WALK_SPEED, function(): boolean
		return goOn() and mayTake() ~= nil
	end, true)
	local item = mayTake()
	if not goOn() or item == nil then
		return true
	end
	local rest = dropSpot(contract, item)
	if rest == nil then
		return false
	end
	CargoSystem.remove(truck, item)
	item.unloadedAtDestination = true
	local speed = take(worker, contract, item)
	walkTo(worker, rest.Position - Vector3.new(0, item.definition.restHeight, 0), REACH, speed, function(): boolean
		return goOn() and item.crew
	end, true)
	Npc.pose(worker.npc, false)
	if goOn() and item.crew then
		-- Somebody may have put something there meanwhile.
		FurnitureSystem.restAt(item, dropSpot(contract, item) or rest, "Delivered")
	end
	return true
end

-- Wraps one item in the house.
local function wrapOne(worker: Worker, contract: Contract, goOn: () -> boolean): boolean
	local item = nearestItem(contract, ground(worker.npc), function(candidate: Item): boolean
		return not candidate.wrapped
	end)
	if item == nil then
		return false
	end
	claimed[item.id] = true
	local function going(): boolean
		return goOn() and item.state == "AtProperty"
	end
	local floor = item.restCFrame.Position - Vector3.new(0, item.definition.restHeight, 0)
	if walkTo(worker, floor, REACH, WALK_SPEED, going) then
		Npc.pose(worker.npc, true)
		local done = os.clock() + WRAP_SECONDS / worker.skill
		while going() and os.clock() < done do
			task.wait(THINK_SECONDS / 2)
		end
		Npc.pose(worker.npc, false)
		if going() then
			FurnitureSystem.wrap(item)
		end
	elseif going() then
		unreachable[item.id] = true
	end
	claimed[item.id] = nil
	return true
end

-- Whether the door should be open now: while there is something to load or to unload and nobody is about to drive off.
local function wantsOpen(contract: Contract): boolean
	local truck = contract.truck
	if truck.seat.Occupant ~= nil then
		return false
	end
	if isLoading(contract) then
		return CargoSystem.countLoaded(truck) < contract.total and truckStandsAt(contract, contract.property.zone)
	end
	return contract.state == "Unloading"
		and CargoSystem.countLoaded(truck) > 0
		and truckStandsAt(contract, contract.destination.zone)
end

local function useDoor(worker: Worker, contract: Contract, goOn: () -> boolean, open: boolean)
	local function going(): boolean
		return goOn() and VehicleSystem.isStationary(contract.truck) and wantsOpen(contract) == open
	end
	-- They stay at the back of the truck, so shutting it takes no time.
	if walkTo(worker, tailgateSpot(contract, worker.index), 0, WALK_SPEED, going, true) and going() then
		Npc.gesture(worker.npc, "point")
		VehicleSystem.setDoor(contract.truck, open)
	end
end

-- Runs one member of the crew until the job's people leave (`here` turns false). `ready` is false while JobNpcSystem is
-- still putting them in their places.
function CrewSystem.work(worker: Worker, contract: Contract, here: () -> boolean, ready: () -> boolean)
	-- What the Driver did last: they only act when it changes, so the player can still use the door themselves.
	local opened = false
	while here() do
		task.wait(THINK_SECONDS)
		if not here() or not ready() or contract.state == "Completed" then
			opened = contract.truck.doorOpen
			continue
		end
		local function goOn(): boolean
			return here() and ready()
		end
		local loading = isLoading(contract)
		if worker.role == "Driver" then
			local want = wantsOpen(contract)
			if want ~= opened and VehicleSystem.isStationary(contract.truck) then
				useDoor(worker, contract, goOn, want)
				opened = contract.truck.doorOpen
			end
		elseif worker.role == "Packer" and loading then
			wrapOne(worker, contract, goOn)
		elseif worker.role == "Mover" and loading then
			if truckStandsAt(contract, contract.property.zone) then
				loadOne(worker, contract, goOn)
			end
		elseif worker.role == "Mover" and contract.state == "Unloading" then
			unloadOne(worker, contract, goOn)
		end
	end
end

function CrewSystem.init()
	ContractSystem.Ended:Connect(function()
		-- Item ids are never used twice: drop those that are gone.
		for _, list in { claimed, unreachable } do
			for id in list do
				if FurnitureSystem.get(id) == nil then
					list[id] = nil
				end
			end
		end
	end)
end

return CrewSystem
