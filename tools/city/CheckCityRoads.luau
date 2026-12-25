--!strict
-- Slides a box the size of the biggest truck along every lane of a city built by BuildCityRoads, both ways, and out of
-- every bay of the company lots into the right-hand lane, with the largest office and yard built and the
-- biggest truck parked in every other bay. Reports
-- anything solid in its path and any spot where the floor is not exactly at road height (the chassis stops at a lip).
--   require(game.ServerStorage.CityTools.CheckCityRoads)()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local CollisionGroups = require(ServerScriptService.Server.World.CollisionGroups)
local District = require(ServerScriptService.Server.World.District)
local VehicleSystem = require(ServerScriptService.Server.Systems.VehicleSystem)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

-- Heavy Hauler with a stud to spare: width, height, length.
local TRUCK = Vector3.new(11, 14, 38)
local ROAD_TOP = 0.1
-- Out of a bay: straight on to here, then right round into the lane, as tight as the Heavy Hauler can.
-- It turns about its middle, and only the parts that collide count: wider over the wheels, shorter than what you see.
local TURN_FROM, TURNING = 12, Vector3.new(12.5, 14, 27)
local HEAVY = Vehicles.get("HeavyHauler") :: Vehicles.VehicleDefinition
local TURN_RADIUS = HEAVY.turnRadius

return function(): (number, { string })
	local problems: { [string]: number } = {}
	local checked = 0
	local designs = ServerStorage:FindFirstChild("CompanyLots") :: any
	-- Only what a truck collides with: it drives through the kerbs.
	local overlap, down = OverlapParams.new(), RaycastParams.new()
	overlap.CollisionGroup, down.CollisionGroup = CollisionGroups.TRUCK, CollisionGroups.TRUCK
	local function report(text: string)
		problems[text] = (problems[text] or 0) + 1
	end
	local function slide(name: string, truck: CFrame, size: Vector3)
		for _, hit in Workspace:GetPartBoundsInBox(truck * CFrame.new(0, size.Y / 2 + 0.2, 0), size, overlap) do
			if hit.CanCollide then
				report(`{name}: {hit:GetFullName()} is in the way`)
			end
		end
		for _, x in { -5, 5 } do
			for _, z in { 1 - size.Z / 2, size.Z / 2 - 1 } do
				local hit = Workspace:Raycast(truck * Vector3.new(x, 3, z), Vector3.new(0, -8, 0), down)
				if hit == nil or math.abs(hit.Position.Y - ROAD_TOP) > 0.001 then
					report(`{name}: floor is not at road height`)
				end
			end
		end
		checked += 1
	end
	for _, lot in District.getLots() do
		local largest = Instance.new("Folder")
		for _, steps in Base.STEPS do
			designs[lot.name][steps[#steps].id]:Clone().Parent = largest
		end
		largest.Parent = Workspace
		local parked: { Model } = {}
		for index, bay in lot.bays do
			parked[index] = assert(VehicleSystem.buildParked(HEAVY, bay), "no truck body")
		end
		for index, bay in lot.bays do
			for other, truck in parked do
				truck.Parent = if other == index then nil else largest
			end
			local name = `{lot.name} {bay.Name}`
			local at = Vector3.new(bay.Position.X, ROAD_TOP, bay.Position.Z)
			for z = at.Z, TURN_FROM, -2 do
				slide(name, CFrame.new(at.X, ROAD_TOP, z), TRUCK)
			end
			local center = CFrame.new(at.X + TURN_RADIUS, ROAD_TOP, TURN_FROM)
			for angle = 0, 90, 5 do
				slide(name, center * CFrame.Angles(0, -math.rad(angle), 0) * CFrame.new(-TURN_RADIUS, 0, 0), TURNING)
			end
		end
		largest:Destroy()
	end
	for _, road in CityLayout.ROADS do
		local points = CityPath.samples(CityPath.centreline(road.points, road.bend), 4)
		for _, lane in CityLayout.LANES[road.class] do
			for _, sign in { -1, 1 } do
				for index = 1, #points - 1 do
					local from = Vector3.new(points[index].X, ROAD_TOP, points[index].Y)
					local to = Vector3.new(points[index + 1].X, ROAD_TOP, points[index + 1].Y)
					local truck = CFrame.lookAt(from, to) * CFrame.new(lane * sign, 0, 0)
					slide(road.name, truck, TRUCK)
				end
			end
		end
	end
	local list = {}
	for text, count in problems do
		table.insert(list, `{text} ({count} places)`)
	end
	return checked, list
end
