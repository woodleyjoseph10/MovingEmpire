--!strict
-- Where a job's customer and crew stand (JobNpcSystem): the customer at a spot facing a point,
-- the crew in a line beside them, and, at the drop-off, a spot on the pad clear of the parked truck.

local CastLayout = {}

-- Rigs are about 4.2 studs wide arm to arm.
CastLayout.SPACING = 5
-- Half a rig's width: a stand closer than this to the truck's footprint overlaps it.
CastLayout.RADIUS = 2.1

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Customer first, then the crew alternating sides of them, all facing the same way.
function CastLayout.positions(spot: Vector3, faceTo: Vector3, crewCount: number): { Vector3 }
	local side = flat(faceTo - spot)
	side = if side.Magnitude > 0.1 then side.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	local points = { spot }
	for index = 1, crewCount do
		local step = CastLayout.SPACING * math.ceil(index / 2) * (if index % 2 == 1 then 1 else -1)
		table.insert(points, spot + side * step)
	end
	return points
end

-- Smallest ground distance from any point to a box (e.g. a truck's bounding box), minus a rig's radius.
function CastLayout.clearance(points: { Vector3 }, boxCFrame: CFrame, boxSize: Vector3): number
	local least = math.huge
	for _, point in points do
		local localPoint = boxCFrame:PointToObjectSpace(point)
		local dx = math.max(math.abs(localPoint.X) - boxSize.X / 2, 0)
		local dz = math.max(math.abs(localPoint.Z) - boxSize.Z / 2, 0)
		least = math.min(least, math.sqrt(dx * dx + dz * dz) - CastLayout.RADIUS)
	end
	return least
end

-- Keeps `current` if the cast there clears the box; otherwise the stand `reach` from the pad centre
-- (in one of 8 directions of the pad's frame) whose cast is farthest from it. Everyone faces the centre.
function CastLayout.clearSpot(
	current: Vector3,
	pad: CFrame,
	reach: number,
	crewCount: number,
	boxCFrame: CFrame,
	boxSize: Vector3
): Vector3
	local centre = pad.Position
	if CastLayout.clearance(CastLayout.positions(current, centre, crewCount), boxCFrame, boxSize) > 0 then
		return current
	end
	local best, bestClearance = current, -math.huge
	for step = 0, 7 do
		local angle = step * math.pi / 4
		local direction = flat(pad:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))).Unit
		local spot = centre + direction * reach
		local clearance = CastLayout.clearance(CastLayout.positions(spot, centre, crewCount), boxCFrame, boxSize)
		if clearance > bestClearance then
			best, bestClearance = spot, clearance
		end
	end
	return best
end

return CastLayout
