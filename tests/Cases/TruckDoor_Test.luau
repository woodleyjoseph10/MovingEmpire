--!strict
-- Tests for Shared.Util.TruckDoor: every truck's door closes its opening and rolls out of sight.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TruckDoor = require(ReplicatedStorage.Shared.Util.TruckDoor)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

-- Each body mesh in studs (assets/blender/vehicles): its length and half its width at the side walls.
local BODIES: { [string]: { length: number, half: number } } = {
	StarterTruck = { length = 18, half = 3.41 },
	CityVan = { length = 15.03, half = 2.9 },
	BoxTruck = { length = 22, half = 3.66 },
	LargeMover = { length = 30, half = 3.91 },
	HeavyHauler = { length = 30, half = 3.91 },
}

return function(t: RunUnitTest.TestContext)
	t.test("the load stays inside the walls and the closed door", function()
		for _, vehicle in Vehicles.list() do
			local door = vehicle.door
			assert(door, vehicle.id)
			local body, fit = BODIES[vehicle.id], (vehicle.bodyScale or 1) * vehicle.scale
			t.expect.truthy(vehicle.cargo.width / 2 < body.half * fit)
			-- The van's opening is a dark panel 0.18 in front of its door.
			local hangs = -door.rear * body.length * fit
			local face = hangs - (if door.solid then 0.23 else 0.09)
			t.expect.truthy(vehicle.cargo.front + vehicle.cargo.length + 0.025 < face)
		end
	end)

	t.test("each truck has a door that closes and opens fully", function()
		local size = Vector3.new(8, 10, 20)
		for _, vehicle in Vehicles.list() do
			local door = vehicle.door
			assert(door, vehicle.id)
			local sill = size.Y * door.bottom
			local slat = size.Y * door.high / TruckDoor.SLATS
			for index = 1, TruckDoor.SLATS do
				local shut, hidden = TruckDoor.pose(size, door, index, 0)
				t.expect.falsy(hidden)
				t.expect.truthy(math.abs(shut.Position.Y - (sill + slat * (index - 0.5))) < 0.001)
				local _, away = TruckDoor.pose(size, door, index, 1)
				t.expect.truthy(away)
			end
			-- At the back: the cab is at the mesh's +Z.
			t.expect.truthy(door.rear < -0.45)
			t.expect.truthy(door.bottom > -0.5 and door.bottom + door.high < 0.5)
		end
	end)
end
