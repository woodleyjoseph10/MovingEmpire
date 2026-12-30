--!strict
-- Each player's own truck (docs/COMPANY_BASE.md): it waits at the base when they join, stays theirs between
-- jobs and leaves with them. ContractSystem only borrows it for a job. Choosing another truck in the
-- Company menu replaces it, and only at the base. The company's other trucks stand in the bays beside it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bonuses = require(ReplicatedStorage.Shared.Logic.Bonuses)
local Brand = require(ReplicatedStorage.Shared.Util.Brand)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local BusinessSystem = require(script.Parent.BusinessSystem)
local CargoSystem = require(script.Parent.CargoSystem)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local LotSystem = require(script.Parent.LotSystem)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local VehicleSystem = require(script.Parent.VehicleSystem)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

type Truck = VehicleSystem.Truck

local fleet: { [Player]: Truck } = {}
local parked: { [Player]: Folder } = {}

local FleetSystem = {}

local function unpark(player: Player)
	local trucks = parked[player]
	if trucks then
		parked[player] = nil
		trucks:Destroy()
	end
end

-- Gives the player's trucks the paint and the logo they chose.
local function paint(player: Player)
	local data = PlayerDataSystem.getData(player)
	local truck, trucks = fleet[player], parked[player]
	if data == nil then
		return
	end
	if truck then
		Dress.paint(truck.model, data.cosmetics.worn.Paint)
		Brand.trucks(truck.model, data.cosmetics.worn)
	end
	if trucks then
		Dress.paint(trucks, data.cosmetics.worn.Paint)
		Brand.trucks(trucks, data.cosmetics.worn)
	end
end

-- Shows the trucks the company owns besides the one that is out, in the bays that one does not use.
local function park(player: Player)
	unpark(player)
	local truck, lot, data = fleet[player], LotSystem.getOwn(player), PlayerDataSystem.getData(player)
	if truck == nil or lot == nil or data == nil then
		return
	end
	local bays = table.clone(lot.bays)
	table.remove(bays, table.find(bays, truck.spawnPart))
	local trucks = Instance.new("Folder")
	trucks.Name = "ParkedTrucks"
	for _, definition in Vehicles.list() do
		if
			data.fleet.owned[definition.id]
			and definition.id ~= truck.definition.id
			and not Dispatch.isTruckOut(data.dispatches, definition.id)
			and #bays > 0
		then
			local model = VehicleSystem.buildParked(definition, table.remove(bays, 1) :: BasePart)
			if model then
				model.Parent = trucks
			end
		end
	end
	trucks.Parent = lot.folder
	parked[player] = trucks
	paint(player)
	LotSystem.clearOut(trucks)
end

local function remove(player: Player)
	unpark(player)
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
	local lot = LotSystem.get(player)
	local spawned, err = VehicleSystem.spawnTruck(player, if lot then lot.bays else {}, {
		vehicleId = vehicleId,
		cargo = cargo,
		speedMultiplier = speedMultiplier,
	})
	if spawned then
		fleet[player] = spawned
		paint(player)
		park(player)
	end
	return spawned, err
end

-- True when the player's truck stands at the base (or they have none out).
function FleetSystem.isHome(player: Player): boolean
	local truck = fleet[player]
	return truck == nil or LotSystem.isAt(player, VehicleSystem.getPosition(truck))
end

-- Brings the player and their truck back to the base. The caller has checked that there is no job.
function FleetSystem.returnToBase(player: Player)
	local truck = FleetSystem.ensure(player)
	local driving = truck ~= nil and truck.driver == player
	if truck and not LotSystem.isAt(player, VehicleSystem.getPosition(truck)) then
		VehicleSystem.sendToBay(truck)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and not LotSystem.isAt(player, root.Position) then
		LotSystem.sendHome(player, driving)
	end
end

local function refresh(player: Player, section: string?)
	local before = fleet[player]
	local truck, err = FleetSystem.ensure(player)
	if truck == nil then
		warn(`[FleetSystem] no truck for {player.UserId}: {err}`) -- tried again when they take a job
	elseif truck == before and section == "fleet" then
		park(player)
	end
end

function FleetSystem.init()
	BusinessSystem.setTruckHomeCheck(FleetSystem.isHome)
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		refresh(player)
	end)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "fleet" or section == "equipment" or section == "employees" or section == "base" then
			refresh(player, section)
		elseif section == "dispatches" then
			park(player)
		elseif section == "cosmetics" then
			paint(player)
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
