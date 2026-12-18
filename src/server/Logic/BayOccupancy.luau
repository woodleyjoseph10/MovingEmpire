--!strict
-- Decides whether a depot parking bay can take a new truck. A bay is usable only when no
-- active truck has it reserved AND nothing solid is physically standing in it (for example
-- another player's truck parked there after its original truck left). Server-side only;
-- nothing here is moved or deleted to make room.

local Workspace = game:GetService("Workspace")

-- Height of the checked volume above the bay floor. It starts slightly above the floor so the
-- ground, yard and bay marking underneath never count as obstructions.
local CHECK_HEIGHT = 10
local FLOOR_CLEARANCE = 0.5

local BayOccupancy = {}

-- The box checked for a bay: the bay's footprint, from just above its bottom face upwards.
function BayOccupancy.volumeFor(bay: BasePart): (CFrame, Vector3)
	local floor = bay.CFrame * CFrame.new(0, -bay.Size.Y / 2, 0)
	local center = floor * CFrame.new(0, FLOOR_CLEARANCE + CHECK_HEIGHT / 2, 0)
	return center, Vector3.new(bay.Size.X, CHECK_HEIGHT, bay.Size.Z)
end

-- True when a collidable part (a truck, a dropped box, world geometry) is inside the bay.
-- `ignore` lists instances that never block a bay (player characters: a player standing in a
-- bay must not be able to block spawning, and spawning never moved them before either).
function BayOccupancy.isBlocked(bay: BasePart, ignore: { Instance }): boolean
	local center, size = BayOccupancy.volumeFor(bay)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	params.MaxParts = 1
	return #Workspace:GetPartBoundsInBox(center, size, params) > 0
end

-- The first bay (in the given order) that is neither reserved nor blocked, or nil if none is.
-- Blocked is only checked for unreserved bays.
function BayOccupancy.choose<T>(bays: { T }, isReserved: (T) -> boolean, isBlocked: (T) -> boolean): T?
	for _, bay in bays do
		if not isReserved(bay) and not isBlocked(bay) then
			return bay
		end
	end
	return nil
end

-- Where a truck that fell out of the world is put back. Its own bay if nothing stands in it;
-- otherwise the first clear bay no other truck has reserved; otherwise any clear bay (its
-- truck is away). Only if every bay is blocked does it fall back to its own bay, so the truck
-- is never lost. `isBlocked` must ignore the falling truck itself.
function BayOccupancy.chooseLanding<T>(own: T, bays: { T }, isReserved: (T) -> boolean, isBlocked: (T) -> boolean): T
	if not isBlocked(own) then
		return own
	end
	local free = BayOccupancy.choose(bays, function(bay: T): boolean
		return bay == own or isReserved(bay)
	end, isBlocked)
	if free ~= nil then
		return free
	end
	for _, bay in bays do
		if bay ~= own and not isBlocked(bay) then
			return bay
		end
	end
	return own
end

return BayOccupancy
