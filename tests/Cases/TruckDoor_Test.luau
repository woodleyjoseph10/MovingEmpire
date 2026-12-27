--!strict
-- Tests for Shared.Util.TruckDoor: every truck's door closes its opening and rolls out of sight.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local TruckDoor = require(ReplicatedStorage.Shared.Util.TruckDoor)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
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
