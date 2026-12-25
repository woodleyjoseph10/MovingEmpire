--!strict
-- Slides a box the size of the biggest truck along every lane of a city built by BuildCityRoads, both ways. Reports
-- anything solid in its path and any spot where the floor is not exactly at road height (the chassis stops at a lip).
--   require(game.ServerStorage.CityTools.CheckCityRoads)()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local CollisionGroups = require(ServerScriptService.Server.World.CollisionGroups)

-- Heavy Hauler with a stud to spare: width, height, length.
local TRUCK = Vector3.new(11, 14, 38)
local ROAD_TOP = 0.1

return function(): (number, { string })
	local problems: { [string]: number } = {}
	local checked = 0
	-- Only what a truck collides with: it drives through the kerbs.
	local overlap, down = OverlapParams.new(), RaycastParams.new()
	overlap.CollisionGroup, down.CollisionGroup = CollisionGroups.TRUCK, CollisionGroups.TRUCK
	local function report(text: string)
		problems[text] = (problems[text] or 0) + 1
	end
	for _, road in CityLayout.ROADS do
		local points = CityPath.samples(CityPath.centreline(road.points, road.bend), 4)
		for _, lane in CityLayout.LANES[road.class] do
			for _, sign in { -1, 1 } do
				for index = 1, #points - 1 do
					local from = Vector3.new(points[index].X, ROAD_TOP, points[index].Y)
					local to = Vector3.new(points[index + 1].X, ROAD_TOP, points[index + 1].Y)
					local truck = CFrame.lookAt(from, to) * CFrame.new(lane * sign, 0, 0)
					local body = truck * CFrame.new(0, TRUCK.Y / 2 + 0.2, 0)
					for _, hit in Workspace:GetPartBoundsInBox(body, TRUCK, overlap) do
						if hit.CanCollide then
							report(`{road.name}: {hit:GetFullName()} is in the way`)
						end
					end
					for _, corner in
						{
							Vector3.new(-5, 3, -18),
							Vector3.new(5, 3, -18),
							Vector3.new(-5, 3, 18),
							Vector3.new(5, 3, 18),
						}
					do
						local hit = Workspace:Raycast(truck * corner, Vector3.new(0, -8, 0), down)
						if hit == nil or math.abs(hit.Position.Y - ROAD_TOP) > 0.001 then
							report(`{road.name}: floor is not at road height`)
						end
					end
					checked += 1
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
