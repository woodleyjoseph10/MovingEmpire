--!strict
-- A truck that drives with its back door open loses its load: one item after the other lands on the road behind it and
-- has to be picked up and loaded again, and every one lowers the customer's rating (ContractSystem.addDamage).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CargoSystem = require(script.Parent.CargoSystem)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local ContractSystem = require(script.Parent.ContractSystem)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local NotificationSystem = require(script.Parent.NotificationSystem)
local VehicleSystem = require(script.Parent.VehicleSystem)

local CHECK_INTERVAL = 0.25
-- Studs per second: rolling to a better parking spot loses nothing.
local MIN_SPEED = 12
-- Between two items, so there is time to stop.
local PAUSE = 1.5
-- How far behind the tailgate the middle of a fallen item lies.
local BEHIND = 2.5

local lastFall: { [string]: number } = {}

local SpillSystem = {}

local function spill(truck: VehicleSystem.Truck, contract: ContractSystem.Contract)
	local item = CargoSystem.nextOut(truck)
	if item == nil then
		return
	end
	local reach = math.max(item.root.Size.X, item.root.Size.Z) / 2
	local back = truck.chassis.CFrame.LookVector * -(BEHIND + reach)
	local over = truck.tailgate.WorldPosition + Vector3.new(back.X, 2, back.Z)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = {
		Workspace:FindFirstChild("Vehicles") :: Instance,
		Workspace:FindFirstChild("Furniture") :: Instance,
	}
	local hit = Workspace:Raycast(over, Vector3.new(0, -30, 0), params)
	if hit == nil then
		return -- nothing to land on here: it stays on the truck for now
	end
	local _, yaw = item.root.CFrame:ToEulerAnglesYXZ()
	local rest = CFrame.new(hit.Position + Vector3.new(0, item.definition.restHeight, 0))
		* CFrame.Angles(0, yaw + math.rad(math.random(-35, 35)), 0)
	CargoSystem.remove(truck, item)
	item.fell = true
	item.unloadedAtDestination = false
	FurnitureSystem.restAt(item, rest, "Dropped")
	ContractSystem.addDamage(contract, if item.wrapped then 0.5 else 1)
	local stars = ContractLogic.stars(contract.damage)
	NotificationSystem.notify(
		contract.owner,
		"Error",
		`Your {item.definition.noun} fell off the truck! Stop, load it again and close the door. Rating: {stars} of 5 stars.`
	)
end

function SpillSystem.start()
	while true do
		task.wait(CHECK_INTERVAL)
		local now = os.clock()
		for _, truck in VehicleSystem.listAll() do
			local contract = if truck.contractId then ContractSystem.getById(truck.contractId) else nil
			if
				truck.doorOpen
				and contract
				and not contract.ended
				and not contract.firstJob -- its door works itself: nothing the player forgot
				and CargoSystem.countLoaded(truck) > 0
				and VehicleSystem.getSpeed(truck) >= MIN_SPEED
				and now - (lastFall[truck.id] or 0) >= PAUSE
			then
				lastFall[truck.id] = now
				spill(truck, contract)
			end
		end
		for id in lastFall do
			if VehicleSystem.get(id) == nil then
				lastFall[id] = nil
			end
		end
	end
end

return SpillSystem
