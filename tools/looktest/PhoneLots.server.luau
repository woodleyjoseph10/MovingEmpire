--!strict
-- The worst case for the phone test: all six company lots fully built, each with five trucks, a full crew and all equipment.
-- Goes in ServerScriptService of the private phone-test place only. The player really gets it (and it is saved, so the
-- next visit also shows whether a saved company comes back); the other five lots only look like it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

-- The phone-test place, or a local file.
if game.PlaceId ~= 83197477234968 and game.PlaceId ~= 0 then
	return
end

local Systems = ServerScriptService:WaitForChild("Server"):WaitForChild("Systems")
local Base = require(ReplicatedStorage.Shared.Config.Base)
local CrewPlaces = require(ReplicatedStorage.Shared.Logic.CrewPlaces)
local District = require(ServerScriptService.Server.World.District)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local JobNpcSystem = require(Systems.JobNpcSystem)
local Npc = require(ServerScriptService.Server.World.Npc)
local PlayerDataSystem = require(Systems.PlayerDataSystem)
local VehicleSystem = require(Systems.VehicleSystem)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local ROLES = { "Mover", "Packer", "Driver", "Dispatcher", "Mover", "Packer", "Mover", "Driver" }
-- From the middle of the reception desk to the seat behind it (LotLifeSystem).
local SEAT = Vector3.new(0, 0.45, 2.6)

local function fillProfile(player: Player)
	PlayerDataSystem.update(player, "base", function(data)
		data.base.Office, data.base.Yard = #Base.STEPS.Office, #Base.STEPS.Yard
	end)
	PlayerDataSystem.update(player, "fleet", function(data)
		for _, definition in Vehicles.list() do
			data.fleet.owned[definition.id] = true
		end
	end)
	PlayerDataSystem.update(player, "equipment", function(data)
		for _, item in Equipment.list() do
			data.equipment[item.id] = true
		end
	end)
	PlayerDataSystem.update(player, "employees", function(data)
		data.employees = {}
		for index, role in ROLES do
			table.insert(data.employees, { id = `phone{index}`, role = role, name = `Crew {index}`, skill = 1 })
		end
	end)
end

local function fillLot(lot: District.Lot, from: District.Lot)
	local designs = (ServerStorage :: any).CompanyLots[lot.name]
	for _, track in Base.TRACKS do
		local old = lot.folder:FindFirstChild(`{track}Step`)
		if old then
			old:Destroy()
		end
		local built = designs[Base.STEPS[track][#Base.STEPS[track]].id]:Clone()
		built.Name = `{track}Step`
		built.Parent = lot.folder
	end
	for index, definition in Vehicles.list() do
		local truck = VehicleSystem.buildParked(definition, lot.bays[index])
		if truck then
			truck.Parent = lot.folder
		end
	end
	for _, item in (from.folder :: any).Equipment:GetChildren() do
		local copy = item:Clone()
		copy.Position += lot.yard.Position - from.yard.Position
		copy.Parent = lot.folder
	end
	local places = CrewPlaces.assign(ROLES)
	for index, role in ROLES do
		local place = places[index]
		local member = Npc.createCrew({ id = `{lot.name}{index}`, role = role, name = `Crew {index}`, skill = 1 })
		if member == nil or not place then
			continue
		end
		local frame = lot.yard.CFrame
		if place.seat then
			local desk = (lot.folder :: any).OfficeStep:FindFirstChild("DeskPrompt", true).Parent
			Npc.sit(member, frame.Rotation + desk.Position + SEAT)
		else
			Npc.place(
				member,
				frame * Vector3.new(place.x, 0, place.z),
				frame * Vector3.new(place.lookX, 0, place.lookZ)
			)
		end
		Npc.carry(member, if role == "Mover" or role == "Packer" then JobNpcSystem.boxMesh() else nil)
	end
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
while not PlayerDataSystem.isReady(player) do
	task.wait(0.5)
end
local data = PlayerDataSystem.getData(player) :: any
local kept = #data.employees == #ROLES
	and data.base.Office == #Base.STEPS.Office
	and data.fleet.owned.HeavyHauler == true
Workspace:SetAttribute("SavedCompany", kept)
if not kept then
	fillProfile(player)
end
local own: District.Lot?
while own == nil do
	task.wait(3) -- also gives LotLifeSystem time to put the equipment on the rack
	for _, lot in District.getLots() do
		if lot.folder:GetAttribute("OwnerUserId") == player.UserId then
			own = lot
		end
	end
end
for _, lot in District.getLots() do
	if lot.name ~= (own :: District.Lot).name then
		fillLot(lot, own :: District.Lot)
	end
end
Workspace:SetAttribute("PhoneLots", true)
