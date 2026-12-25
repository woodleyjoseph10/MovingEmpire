--!strict
-- Finds the sidewalk runs ambient pedestrians may walk on the M8 map (Shared.Config.Pedestrians.M8_RUNS).
-- Run in the city copy (Edit): return require(game.ServerStorage.CityTools.ScanPedestrianRuns)()
-- It changes nothing and returns the runs as Luau table rows to paste into the config.
--
-- A run follows a straight stretch of road between the things at the kerb and the benches (INSET studs in, WIDE_INSET on
-- the wide sidewalks of avenues and streets). Every 4 studs it must be on the raised sidewalk (not at a driveway), clear of
-- the other roads, 1.6 studs clear of anything standing there, 6 studs outside every loading bay and front garden and 45 studs from where players spawn. Clear stretches of 40 studs or more become runs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)

local INSET, WIDE_INSET = 5, 6.5
local STEP, MIN_LENGTH = 4, 40

return function(): (number, string)
	local city = assert(Workspace:FindFirstChild("City"), "City")
	local district = assert(Workspace:FindFirstChild("District"), "District")
	assert(district:GetAttribute("Layout") == CityLayout.ID, "this is not the M8 map")
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances =
		{ assert(city:FindFirstChild("Props"), "Props"), (assert(city:FindFirstChild("Buildings"), "Buildings")) }

	local onto = RaycastParams.new()
	onto.FilterType = Enum.RaycastFilterType.Include
	onto.FilterDescendantsInstances = { (assert(city:FindFirstChild("Sidewalks"), "Sidewalks")) }

	local lines: { { CityPath.Piece } } = {}
	for index, road in CityLayout.ROADS do
		lines[index] = CityPath.centreline(road.points, road.bend)
	end
	local zones: { BasePart } = {}
	local spawns: { Vector3 } = {}
	for _, item in district:GetDescendants() do
		if item:IsA("BasePart") and item.Name == "Zone" then
			table.insert(zones, item)
		elseif item:IsA("SpawnLocation") then
			table.insert(spawns, item.Position)
		end
	end

	local function isClear(road: number, point: Vector3): boolean
		local flat = Vector2.new(point.X, point.Z)
		for index, other in CityLayout.ROADS do
			if
				index ~= road
				and CityPath.distance(lines[index], flat) < CityLayout.CLASSES[other.class].width / 2 + 2
			then
				return false
			end
		end
		for _, circle in CityLayout.TURNING_CIRCLES do
			if (circle - flat).Magnitude < CityLayout.TURNING_RADIUS + 2 then
				return false
			end
		end
		for _, zone in zones do
			local at = zone.CFrame:PointToObjectSpace(Vector3.new(point.X, zone.Position.Y, point.Z))
			if math.abs(at.X) < zone.Size.X / 2 + 6 and math.abs(at.Z) < zone.Size.Z / 2 + 6 then
				return false
			end
		end
		for _, spawn in spawns do
			if Vector2.new(spawn.X - point.X, spawn.Z - point.Z).Magnitude < 45 then
				return false
			end
		end
		local ground = Workspace:Raycast(point + Vector3.new(0, 1.5, 0), Vector3.new(0, -3, 0), onto)
		if ground == nil or ground.Position.Y < CityLayout.SIDEWALK_TOP - 0.01 then
			return false
		end
		return #Workspace:GetPartBoundsInRadius(point + Vector3.new(0, 3, 0), 1.6, overlap) == 0
	end

	local rows: { string } = {}
	for index, road in CityLayout.ROADS do
		local class = CityLayout.CLASSES[road.class]
		for _, piece in lines[index] do
			if class.sidewalk == 0 or piece.curved then
				continue
			end
			local along = (piece.to - piece.from).Unit
			for _, sign in { 1, -1 } do
				local inset = if class.sidewalk > 8 then WIDE_INSET else INSET
				local side = Vector2.new(-along.Y, along.X) * sign * (class.width / 2 + inset)
				local start: Vector2?, last = nil, piece.from
				local function close()
					if start and (last - start).Magnitude >= MIN_LENGTH then
						local row = string.format("{ %d, %d, %d, %d },", start.X, start.Y, last.X, last.Y)
						table.insert(rows, row)
					end
					start = nil
				end
				for distance = 0, (piece.to - piece.from).Magnitude, STEP do
					local point = piece.from + along * distance + side
					if isClear(index, Vector3.new(point.X, 0, point.Y)) then
						start = start or point
						last = point
					else
						close()
					end
				end
				close()
			end
		end
	end
	return #rows, table.concat(rows, "\n")
end
