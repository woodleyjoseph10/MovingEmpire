--!strict
-- What makes a company lot look used (docs/COMPANY_BASE.md, piece 5): the hired crew at their work places
-- (Shared.Logic.CrewPlaces) and the bought equipment on the rack. It only shows what the profile says.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ContractSystem = require(script.Parent.ContractSystem)
local CrewPlaces = require(ReplicatedStorage.Shared.Logic.CrewPlaces)
local Dispatch = require(ReplicatedStorage.Shared.Logic.Dispatch)
local District = require(script.Parent.Parent.World.District)
local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local JobNpcSystem = require(script.Parent.JobNpcSystem)
local LotSystem = require(script.Parent.LotSystem)
local Npc = require(script.Parent.Parent.World.Npc)
local PlayerDataSystem = require(script.Parent.PlayerDataSystem)

type Crew = {
	members: { [string]: Npc.Npc },
	-- Rigs load slowly: a change that comes meanwhile makes the loop go round once more.
	busy: boolean,
	again: boolean,
}
type Slot = { mesh: string, x: number, y: number, yaw: number? }

-- Equipment id -> its meshes in ServerStorage.AssetLibrary on the rack: across, and height of its underside. Meshes come
-- in turned round, so half a turn puts their front forward.
local LOW, MIDDLE, TOP = 0.5, 2.7, 4.8
local SLOTS: { [string]: { Slot } } = {
	Dolly = { { mesh = "ME_FurnitureDolly", x = -2.1, y = LOW } },
	EngineTune = { { mesh = "ME_ToolBox", x = 2, y = LOW } },
	MovingBlankets = {
		{ mesh = "ME_MovingBlanket", x = -2.1, y = MIDDLE },
		{ mesh = "ME_MovingBlanket", x = -2.1, y = MIDDLE + 0.6, yaw = 0 },
	},
	PremiumPadding = { { mesh = "ME_PaddingRolls", x = 2, y = MIDDLE } },
	CargoStraps = { { mesh = "ME_CargoStraps", x = -2.7, y = TOP } },
	RouteGps = { { mesh = "ME_RoutePlanner", x = 0, y = TOP } },
	CargoOrganizer = { { mesh = "ME_CargoOrganizer", x = 2.5, y = TOP } },
	HandTruck = { { mesh = "ME_HandTruck", x = 5.4, y = 0.13 } },
}
-- From the seat of a chair to its floor, and from the middle of a desk to the middle of its chair.
local SEAT, BEHIND_DESK = 1.95, 2.6
local GESTURE_SECONDS = 7

local crews: { [Player]: Crew } = {}
local equipment: { [Player]: Folder } = {}
local random = Random.new()

local LotLifeSystem = {}

local function showEquipment(player: Player)
	local lot, data = LotSystem.getOwn(player), PlayerDataSystem.getData(player)
	local rack, library = lot and lot.rack, ServerStorage:FindFirstChild("AssetLibrary")
	if lot == nil or data == nil or rack == nil or library == nil then
		return
	end
	if equipment[player] then
		equipment[player]:Destroy()
	end
	local shown = Instance.new("Folder")
	shown.Name = "Equipment"
	for id, slots in SLOTS do
		for _, slot in if data.equipment[id] then slots else {} do
			local source = library:FindFirstChild(slot.mesh, true)
			if source and source:IsA("BasePart") then
				local item = source:Clone()
				item.Anchored = true
				if id == "Dolly" or id == "HandTruck" then
					Dress.tool(item, data.cosmetics.worn.Tools)
				end
				item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
				item.CFrame = rack.CFrame
					* CFrame.new(slot.x, slot.y + (item.Size.Y - rack.Size.Y) / 2, 0)
					* CFrame.Angles(0, math.rad(slot.yaw or 180), 0)
				item.Parent = shown
			else
				warn(`[LotLifeSystem] {slot.mesh} not found`)
			end
		end
	end
	shown.Parent = lot.folder
	equipment[player] = shown
end

-- The desk of the office with the prompt for the Company menu.
local function receptionDesk(lot: District.Lot): BasePart?
	local office = lot.folder:FindFirstChild("OfficeStep")
	local prompt = office and office:FindFirstChild("DeskPrompt", true)
	local desk = prompt and prompt.Parent
	return if desk and desk:IsA("BasePart") then desk else nil
end

local function placeMember(member: Npc.Npc, place: CrewPlaces.Place, lot: District.Lot)
	local frame = lot.yard.CFrame
	local desk = if place.seat then receptionDesk(lot) else nil
	if desk then
		-- Behind it, looking at the door like the lot looks at the street.
		local floor = desk.Position.Y - desk.Size.Y / 2
		local chair = frame:PointToObjectSpace(Vector3.new(desk.Position.X, floor + SEAT, desk.Position.Z))
		Npc.sit(member, frame * CFrame.new(chair + Vector3.new(0, 0, BEHIND_DESK)))
	else
		Npc.place(member, frame * Vector3.new(place.x, 0, place.z), frame * Vector3.new(place.lookX, 0, place.lookZ))
	end
end

-- Brings the people on the lot in line with the roster, the job and the office.
local function arrange(player: Player, crew: Crew)
	local lot, data = LotSystem.getOwn(player), PlayerDataSystem.getData(player)
	local wanted: { [string]: boolean } = {}
	if lot and lot.rack and data then
		local roles: { string } = {}
		local present = Dispatch.present(data.employees, data.dispatches)
		for index, employee in present do
			roles[index] = employee.role
		end
		local places = CrewPlaces.assign(roles)
		local away = CrewPlaces.onJob(roles, if ContractSystem.getActive(player) then JobNpcSystem.MAX_CREW else 0)
		for index, employee in present do
			local place = places[index]
			if away[index] or not place then
				continue
			end
			wanted[employee.id] = true
			local member = crew.members[employee.id] or Npc.createCrew(employee, player, data.cosmetics.worn)
			if member then
				crew.members[employee.id] = member
				placeMember(member, place, lot)
				local holds = not place.seat and (employee.role == "Mover" or employee.role == "Packer")
				Npc.carry(member, if holds then JobNpcSystem.boxMesh() else nil)
			end
		end
	end
	for id, member in crew.members do
		if not wanted[id] then
			crew.members[id] = nil
			member.model:Destroy()
		end
	end
end

local function showCrew(player: Player)
	local crew = crews[player]
	if crew == nil then
		crew = { members = {}, busy = false, again = false }
		crews[player] = crew
	end
	crew.again = true
	if crew.busy then
		return
	end
	crew.busy = true
	while crew.again do
		crew.again = false
		arrange(player, crew)
	end
	crew.busy = false
	if LotSystem.getOwn(player) == nil then
		crews[player] = nil
	end
end

local function show(player: Player)
	LotSystem.get(player)
	showEquipment(player)
	showCrew(player)
end

function LotLifeSystem.init()
	PlayerDataSystem.PlayerReady:Connect(function(player: Player)
		task.spawn(show, player)
	end)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		if section == "equipment" or section == "cosmetics" then
			showEquipment(player)
		elseif section == "employees" or section == "dispatches" or section == "base" then
			-- After LotSystem has put the new office there.
			task.defer(showCrew, player)
		end
	end)
	ContractSystem.StateChanged:Connect(function(contract: ContractSystem.Contract, old: string)
		if old == "Offered" then
			task.defer(showCrew, contract.owner)
		end
	end)
	ContractSystem.Ended:Connect(function(contract: ContractSystem.Contract)
		task.defer(showCrew, contract.owner)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		if equipment[player] then
			equipment[player]:Destroy()
			equipment[player] = nil
		end
		-- By then they have no lot any more, so nobody is wanted there.
		task.defer(showCrew, player)
	end)
end

function LotLifeSystem.start()
	for _, player in Players:GetPlayers() do
		if PlayerDataSystem.isReady(player) and crews[player] == nil then
			task.spawn(show, player)
		end
	end
	-- Now and then somebody with free hands points at something or waves.
	while true do
		task.wait(GESTURE_SECONDS)
		for _, crew in crews do
			for _, member in crew.members do
				if member.prop == nil and not member.tracks.sit.IsPlaying and random:NextNumber() < 0.4 then
					Npc.gesture(member, if random:NextNumber() < 0.5 then "point" else "wave")
				end
			end
		end
	end
end

return LotLifeSystem
