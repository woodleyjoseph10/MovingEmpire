--!strict
-- True if the humanoid really sits in a seat. After the server ejects a character from a seat
-- it may not use (another player's truck, or its own while carrying), Humanoid.SeatPart can
-- keep pointing at that seat although the seat no longer lists the humanoid as occupant; that
-- stale value must not lock the player out of their truck or out of carrying items.

local Seating = {}

function Seating.isSeated(humanoid: Humanoid): boolean
	local part = humanoid.SeatPart
	if part == nil then
		return false
	elseif part:IsA("VehicleSeat") then
		return part.Occupant == humanoid
	elseif part:IsA("Seat") then
		return part.Occupant == humanoid
	end
	return true
end

return Seating
