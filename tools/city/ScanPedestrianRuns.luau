--!strict
-- Finds the sidewalk runs ambient pedestrians may walk (Shared.Config.Pedestrians.RUNS).
-- Run in Studio with execute_luau (Edit or a test server); it changes nothing and returns the
-- runs as Luau table rows to paste into the config.
--
-- A run is a straight line 18.5 studs from a road's centre (the building-side half of the
-- 8-stud sidewalk), kept off the block corners. Every 4 studs it must be over a sidewalk part,
-- 1.6 studs clear of props, buildings and district parts, 6 studs outside every job zone and
-- 45 studs from the depot spawns. Clear stretches of 40 studs or more become runs.

local Workspace = game:GetService("Workspace")

local AVENUES = { -560, -280, 0, 280, 560 }
local STREETS = { -560, -220, -5, 100, 330, 560 }
local OFFSET = 18.5
local CORNER_MARGIN = 12
local STEP = 4
local MIN_LENGTH = 40

local city = Workspace:WaitForChild("City")
local district = Workspace:WaitForChild("District")
local sidewalks = city:WaitForChild("Grid"):WaitForChild("Sidewalks")

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { sidewalks }
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
overlapParams.FilterDescendantsInstances = { city:WaitForChild("Props"), city:WaitForChild("Buildings"), district }

local zones: { BasePart } = {}
local avoid: { Vector3 } = {}
for _, part in district:GetDescendants() do
	if part:IsA("BasePart") then
		if part.Name == "Zone" then
			table.insert(zones, part)
		elseif string.match(part.Name, "Spawn") or string.match(part.Name, "Return") then
			table.insert(avoid, part.Position)
		end
	end
end

local function isClear(point: Vector3): boolean
	if Workspace:Raycast(Vector3.new(point.X, 5, point.Z), Vector3.new(0, -10, 0), rayParams) == nil then
		return false
	end
	for _, zone in zones do
		local localPoint = zone.CFrame:PointToObjectSpace(Vector3.new(point.X, zone.Position.Y, point.Z))
		if math.abs(localPoint.X) < zone.Size.X / 2 + 6 and math.abs(localPoint.Z) < zone.Size.Z / 2 + 6 then
			return false
		end
	end
	for _, position in avoid do
		if Vector3.new(position.X - point.X, 0, position.Z - point.Z).Magnitude < 45 then
			return false
		end
	end
	for _, part in Workspace:GetPartBoundsInRadius(Vector3.new(point.X, 2.5, point.Z), 1.6, overlapParams) do
		if part.Name ~= "Zone" and part.Transparency < 1 then
			return false
		end
	end
	return true
end

local rows: { string } = {}
local function scan(from: Vector3, to: Vector3)
	local direction = (to - from).Unit
	local start: Vector3? = nil
	local last = from
	local function close()
		if start and (last - start).Magnitude >= MIN_LENGTH then
			table.insert(rows, string.format("{ %d, %d, %d, %d },", start.X, start.Z, last.X, last.Z))
		end
		start = nil
	end
	for distance = 0, (to - from).Magnitude, STEP do
		local point = from + direction * distance
		if isClear(point) then
			start = start or point
			last = point
		else
			close()
		end
	end
	close()
end

for i = 1, #AVENUES - 1 do
	for j = 1, #STREETS - 1 do
		local x1, x2 = AVENUES[i] + OFFSET, AVENUES[i + 1] - OFFSET
		local z1, z2 = STREETS[j] + OFFSET, STREETS[j + 1] - OFFSET
		local m = CORNER_MARGIN
		scan(Vector3.new(x1 + m, 0, z1), Vector3.new(x2 - m, 0, z1))
		scan(Vector3.new(x1 + m, 0, z2), Vector3.new(x2 - m, 0, z2))
		scan(Vector3.new(x1, 0, z1 + m), Vector3.new(x1, 0, z2 - m))
		scan(Vector3.new(x2, 0, z1 + m), Vector3.new(x2, 0, z2 - m))
	end
end

return table.concat(rows, "\n")
