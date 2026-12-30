--!strict
-- Pure point-in-box tests for zone parts (axis-aligned in the part's own space).

local Zones = {
	-- A truck on the street in front of a place is there: the arrows end on the road, some studs before the lot.
	STREET = 20,
}

-- True if `point` is inside the box described by `cframe` and `size`, grown by `margin`
-- studs on every side (negative margin shrinks it).
function Zones.contains(cframe: CFrame, size: Vector3, point: Vector3, margin: number?): boolean
	local grow = margin or 0
	local localPoint = cframe:PointToObjectSpace(point)
	local half = size / 2
	return math.abs(localPoint.X) <= half.X + grow
		and math.abs(localPoint.Y) <= half.Y + grow
		and math.abs(localPoint.Z) <= half.Z + grow
end

-- Same test against a zone part.
function Zones.partContains(part: BasePart, point: Vector3, margin: number?): boolean
	return Zones.contains(part.CFrame, part.Size, point, margin)
end

return Zones
