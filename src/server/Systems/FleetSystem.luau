--!strict
-- Each player's own truck (docs/COMPANY_BASE.md): it waits at the base when they join, stays theirs between
-- jobs and leaves with them. ContractSystem only borrows it for a job. Choosing another truck in the
-- Company menu replaces it, and only at the base.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local BusinessSystem = require(script.Parent.BusinessSystem)
local CargoSystem = require(script.Parent.CargoSystem)
local District = require(ServerScriptService.Server.World.District)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local VehicleSystem = require(script.Parent.VehicleSystem)

type Truck = VehicleSystem.Truck

-- Studs from the return point that count as being at the base (its furthest bay corner is 70 away).
local BASE_RADIUS = 75
-- Moving a player home is checked and repeated this often.
local MOVE_ATTEMPTS, MOVE_CHECK_SECONDS = 5, 0.5

local fleet: { [Player]: Truck } = {}

local FleetSystem = {}

local function remove(player: Player)
	local truck = fleet[player]
	if truck then
		fleet[player] = nil
		VehicleSystem.despawnTruck(truck.id)
		CargoSystem.clear(truck.id)
	end
end

-- The player's truck, spawned or brought up to date with their company (chosen truck, stacking and speed
-- upgrades) unless it is on a job. Returns nil and a reason when it can't be there right now.
function FleetSystem.ensure(player: Player): (Truck?, string?)
	if player.Parent ~= Players or not PlayerDataSystem.isReady(player) then
		return nil, "the player is not ready"
	end
	local truck: Truck? = fleet[player]
	if truck and truck.contractId then
		return truck, nil
	end
	local bonuses = BusinessSystem.getBonuses(player)
	local vehicleId = BusinessSystem.getSelectedVehicle(player)
	local cargo = Business.truckCargo(vehicleId, bonuses.extraStack)
	if cargo == nil then
		return nil, `unknown vehicle {vehicleId}`
	end
	local speedMultiplier = Bonuses.truckSpeedMultiplier(bonuses)
	if truck and truck.definition.id == vehicleId then
		VehicleSystem.configure(truck, cargo, speedMultiplier)
		CargoSystem.clear(truck.id)
		return truck, nil
	end
	remove(player)
	local spawned, err = VehicleSystem.spawnTruck(player, District.getTruckSpawns(), {
		vehicleId = vehicleId,
		cargo = cargo,
		speedMultiplier = speedMultiplier,
	})
	if spawned then
		fleet[player] = spawned
	end
	return spawned, err
end

local function isAtBase(position: Vector3): boolean
	local base = District.getReturnPoint()
	return base == nil or (position - base.Position).Magnitude <= BASE_RADIUS
end

-- True when the player's truck stands at the base (or they have none out).
function FleetSystem.isHome(player: Player): boolean
	local truck = fleet[player]
	return truck == nil or isAtBase(VehicleSystem.getPosition(truck))
end

-- Brings the player and their truck back to the base. The caller has checked that there is no job.
function FleetSystem.returnToBase(player: Player)
	local truck = FleetSystem.ensure(player)
	local driving = truck ~= nil and truck.driver == player
	if truck and not isAtBase(VehicleSystem.getPosition(truck)) then
		VehicleSystem.sendToBay(truck)
	end
	local base = District.getReturnPoint()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if base == nil or character == nil or root == nil or not root:IsA("BasePart") or isAtBase(root.Position) then
		return
	end
	-- A driver's own device still holds them in the seat for a moment and undoes an early move.
	task.spawn(function()
		for attempt = 1, MOVE_ATTEMPTS do
			if driving or attempt > 1 then
				task.wait(MOVE_CHECK_SECONDS)
			end
			if character.Parent == nil or (attempt > 1 and isAtBase(root.Position)) then
				return
			end
			character:PivotTo(base.CFrame * CFrame.new(0, 3, 0))
		end
	end)
end

local function refresh(player: Player)
	local truck, err = FleetSystem.ensure(player)
	if truck == nil then
		warn(`[FleetSystem] no truck for {player.UserId}: {err}`) -- tried again when they take a job
	end
end

function FleetSystem.init()
	BusinessSystem.setTruckHomeCheck(FleetSystem.isHome)
	PlayerDataSystem.PlayerReady:Connect(refresh)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "fleet" or section == "equipment" or section == "employees" then
			refresh(player)
		end
	end)
	Players.PlayerRemoving:Connect(remove)
end

function FleetSystem.start()
	for _, player in Players:GetPlayers() do
		if PlayerDataSystem.isReady(player) and fleet[player] == nil then
			refresh(player)
		end
	end
end

return FleetSystem
