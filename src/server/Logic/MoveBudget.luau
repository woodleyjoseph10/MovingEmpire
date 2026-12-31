--!strict
-- How far a truck may have moved since the last check. A phone's connection stutters: the server hears nothing for a
-- second or two, then the whole drive arrives at once. So the way it could have driven is saved up while it stands
-- still for the server. Over time a truck is never faster than its limit, and only longer jumps are refused.

-- The most that is saved, in seconds at the limit. The limit is well above a truck's own top speed, so this covers
-- a silence of more than six seconds on the road.
local SAVED_SECONDS = 4
-- For the small corrections of the physics.
local SLACK = 5

local MoveBudget = {}

-- `limit` is in studs per second. Returns the budget that is left, and whether the move is possible.
function MoveBudget.spend(budget: number, moved: number, limit: number, dt: number): (number, boolean)
	local saved = math.min(budget + limit * dt, limit * SAVED_SECONDS)
	if moved > saved + SLACK then
		return 0, false
	end
	return math.max(saved - moved, 0), true
end

return MoveBudget
