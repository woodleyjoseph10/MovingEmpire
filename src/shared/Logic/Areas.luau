--!strict
-- How much a point belongs to a neighbourhood: for the sounds of the city, which fade into each other.

local CityLife = require(script.Parent.Parent.Config.CityLife)

local Areas = {}

-- 1 inside any of the rectangles, falling to 0 at `fade` studs from the nearest.
function Areas.near(rects: { CityLife.Rect }, x: number, z: number, fade: number): number
	local best = 0
	for _, area in rects do
		local away = Vector2.new(math.max(area.x1 - x, x - area.x2, 0), math.max(area.z1 - z, z - area.z2, 0)).Magnitude
		best = math.max(best, 1 - away / fade)
	end
	return best
end

-- Homes, park and lake: whatever is neither city nor industry.
function Areas.suburb(x: number, z: number): number
	return 1
		- math.max(
			Areas.near(CityLife.CITY, x, z, CityLife.AREA_FADE),
			Areas.near(CityLife.INDUSTRY, x, z, CityLife.AREA_FADE)
		)
end

return Areas
