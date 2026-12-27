--!strict
-- Where the hired crew stand on their company's lot (LotLifeSystem): each role has its own work place, the rest take
-- what is left. The lot's axes: x across (the office on the left, the bays on the right), -z towards Depot Avenue.

export type Place = {
	-- Whose place it is first of all (an Employees role).
	role: string?,
	-- On the chair at the reception desk; x and z do not count then.
	seat: boolean?,
	x: number,
	z: number,
	lookX: number,
	lookZ: number,
}

-- Clear of the sign, the spawn point, the bays and everything a yard step puts behind the office.
local PLACES: { Place } = {
	{ x = -8.6, z = 12, lookX = -8.6, lookZ = 20 },
	{ x = -9.5, z = 27, lookX = -18, lookZ = 30 },
	{ x = -26, z = 21, lookX = -20, lookZ = 29 },
	{ x = -7.5, z = -30, lookX = -7.5, lookZ = -40 },
	{ role = "Mover", x = -8.6, z = 4, lookX = -8.6, lookZ = -6 },
	{ role = "Packer", x = -10, z = 19, lookX = -14, lookZ = 19 },
	{ role = "Driver", x = -5, z = -3, lookX = 2, lookZ = -3 },
	{ role = "Dispatcher", seat = true, x = 0, z = 0, lookX = 0, lookZ = 0 },
}

local CrewPlaces = { PLACES = PLACES }

-- One place per crew member, in the order of `roles`; false for whoever finds none left.
function CrewPlaces.assign(roles: { string }): { Place | false }
	local result: { Place | false } = {}
	local taken: { [Place]: boolean } = {}
	for index, role in roles do
		result[index] = false
		for _, place in PLACES do
			if place.role == role and not taken[place] then
				taken[place], result[index] = true, place
				break
			end
		end
	end
	for index in roles do
		for _, place in PLACES do
			if result[index] == false and not taken[place] then
				taken[place], result[index] = true, place
			end
		end
	end
	return result
end

-- Who of the roster goes along to a job, by index: the first `most`, but the Dispatcher runs the office.
function CrewPlaces.onJob(roles: { string }, most: number): { [number]: boolean }
	local result: { [number]: boolean } = {}
	for index, role in roles do
		if most > 0 and role ~= "Dispatcher" then
			result[index] = true
			most -= 1
		end
	end
	return result
end

return CrewPlaces
