--!strict
-- The roll-up door at the back of a truck: slats that go up behind the header one after the other. The server hangs
-- them, closed, on the truck's body mesh; each client rolls them through their welds (TruckDoorController), like the
-- sway of a carried item. Only looks: whether a door is open is `DoorOpen` on the truck (VehicleSystem).

local Vehicles = require(script.Parent.Parent.Config.Vehicles)

local SLATS = 8
local THICK = 0.18
local LIGHT, SHADE = Color3.fromRGB(214, 217, 222), Color3.fromRGB(190, 195, 203)
local DARK, INSIDE = Color3.fromRGB(62, 66, 76), Color3.fromRGB(38, 34, 36)

local TruckDoor = {
	SLATS = SLATS,
}

-- Middle of the opening on the body mesh (the cab is at its +Z), and the opening's width and height, in studs.
local function opening(body: Vector3, door: Vehicles.Door): (Vector3, number, number)
	local height = body.Y * door.high
	return Vector3.new(0, body.Y * door.bottom + height / 2, body.Z * door.rear), body.X * door.wide, height
end

-- Where slat `index` (1 = the lowest) hangs on the body while the door is `open` (0 to 1), and whether it has gone up
-- behind the header.
function TruckDoor.pose(body: Vector3, door: Vehicles.Door, index: number, open: number): (CFrame, boolean)
	local middle, _, height = opening(body, door)
	local rise = (index - 0.5) / SLATS + open
	return CFrame.new(middle + Vector3.new(0, height * (rise - 0.5), 0)), rise > 1
end

local function hang(parent: Instance, body: BasePart, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size, part.Color, part.Material = size, color, Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Massless = true
	part.CFrame = body.CFrame * at
	local weld = Instance.new("Weld")
	weld.Name = "Hang"
	weld.Part0, weld.Part1, weld.C0 = body, part, at
	weld.Parent = part
	part.Parent = parent
	return part
end

-- Hangs a closed door on a truck body that is in its place.
function TruckDoor.build(body: BasePart, door: Vehicles.Door)
	local folder = Instance.new("Folder")
	folder.Name = "Door"
	local middle, width, height = opening(body.Size, door)
	for index = 1, SLATS do
		local at = TruckDoor.pose(body.Size, door, index, 0)
		local color = if index % 2 == 0 then SHADE else LIGHT
		hang(folder, body, `Slat{index}`, Vector3.new(width, height / SLATS, THICK), at, color)
	end
	-- The handle goes up with the lowest slat.
	local low = folder:FindFirstChild("Slat1") :: Part
	hang(folder, low, "Handle", Vector3.new(width * 0.2, 0.16, 0.1), CFrame.new(0, 0, -THICK / 2 - 0.05), DARK)
	if door.solid then
		-- This mesh has no opening: a dark one is put on its back, in a frame with a box for the rolled-up door.
		local back = middle.Z + THICK
		hang(folder, body, "Inside", Vector3.new(width, height, 0.1), CFrame.new(middle.X, middle.Y, back), INSIDE)
		for _, side in { -1, 1 } do
			local at = CFrame.new(side * (width / 2 + 0.08), middle.Y, middle.Z)
			hang(folder, body, "Frame", Vector3.new(0.16, height, 0.34), at, DARK)
		end
		local top = CFrame.new(0, middle.Y + height / 2 + 0.2, middle.Z)
		hang(folder, body, "Header", Vector3.new(width + 0.32, 0.5, 0.44), top, DARK)
	end
	folder.Parent = body
end

return TruckDoor
