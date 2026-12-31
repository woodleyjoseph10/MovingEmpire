--!strict
-- Where the movers put things down, in the space of a place's zone: on its own ground (the lawn, or the sidewalk in
-- front of a shop) and as near to the truck as they can without blocking its back.

local STEP = 2.6
-- Room behind the truck that stays free for people.
local CLEAR = 5

local DropSpots = {}

-- All places for an item `margin` studs from its middle to its side, the best first. `behind` is the back of the truck;
-- the ground of the place runs from `near` to `far` along Z. What lies outside it (the street) comes last.
function DropSpots.order(size: Vector3, margin: number, behind: Vector3, near: number, far: number): { Vector3 }
	local spots: { Vector3 } = {}
	local cost: { [Vector3]: number } = {}
	for x = -size.X / 2 + margin, size.X / 2 - margin, STEP do
		for z = -size.Z / 2 + margin, size.Z / 2 - margin, STEP do
			local spot = Vector3.new(x, 0, z)
			local away = Vector2.new(x - behind.X, z - behind.Z).Magnitude
			local onGround = z - margin >= near and z + margin <= far
			cost[spot] = away + (if onGround then 0 else 1000) + (if away < CLEAR + margin then 500 else 0)
			table.insert(spots, spot)
		end
	end
	table.sort(spots, function(a: Vector3, b: Vector3): boolean
		return cost[a] < cost[b]
	end)
	return spots
end

return DropSpots
