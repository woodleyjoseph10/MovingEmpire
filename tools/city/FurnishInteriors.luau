--!strict
-- Moving Empire: furnishes the walk-in job houses with the imported Blender meshes from
-- ServerStorage.AssetLibrary (Furniture, BuildingParts). Run in Studio (Edit) with execute_luau
-- after BuildJobHouses.luau. Idempotent: clears and refills each house's Interior folder.
--
-- Positions are in the house's local frame (see BuildJobHouses.luau): origin at the centre of the
-- front wall on the ground, street side = local -Z. Imported meshes face +Z when unrotated; yaw
-- turns that front toward (sin yaw, 0, cos yaw). Meshes are bottom-aligned on the floor finish.
-- Furniture is decoration: anchored, box collision, not interactive.
--
-- It also dresses the shell from the same library: window frames replace the plain glass panes,
-- the front door leaf becomes ME_DoorFront, and interior doorways get an open ME_DoorInterior.
-- The shell's own panes and leaf stay (hidden) so BuildJobHouses.luau and this script can be
-- re-run in either order. Doors and frames never collide: the panes keep the windows solid.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local FINISH_TOP = 0.32
local CEILING = 12.3
local N, E, S, W = math.pi, math.pi / 2, 0, -math.pi / 2 -- front toward -Z, +X, +Z, -X

-- y: height of the item's bottom above the floor finish; on: library mesh it rests on (its top).
type Item = { name: string, x: number, z: number, yaw: number, y: number?, on: string? }
local function I(name: string, x: number, z: number, yaw: number, y: number?, on: string?): Item
	return { name = name, x = x, z = z, yaw = yaw, y = y, on = on }
end

-- An open interior door: hinge on the floor at (x, z), the leaf running from it toward `dir`
-- (a unit vector in the house frame) for `width` studs.
type Door = { x: number, z: number, dir: Vector3, width: number }

local LAYOUTS: { [string]: { origin: CFrame, items: { Item }, doors: { Door } } } = {
	House_05 = {
		origin = CFrame.new(-246, 0, -150) * CFrame.Angles(0, math.rad(90), 0),
		items = {
			-- living room
			I("ME_Sofa", -10, 12.0, N),
			I("ME_Rug", -10, 7, S),
			I("ME_CoffeeTable", -10, 7, S),
			I("ME_TV_Stand", -10, 1.4, S),
			I("ME_Armchair", -14, 6, E),
			I("ME_FloorLamp", -14.6, 12.4, S),
			-- kitchen: appliance and counter run along the right wall
			I("ME_Refrigerator", 13.9, 2.15, W),
			I("ME_Stove", 14.3, 5.2, W),
			I("ME_KitchenCounterSink", 14.3, 8.7, W),
			I("ME_KitchenCounterBase", 14.3, 12.7, W),
			I("ME_DiningTable", 8, 8, E),
			I("ME_DiningChair", 5.3, 6.6, E),
			I("ME_DiningChair", 5.3, 9.4, E),
			I("ME_DiningChair", 10.7, 6.6, W),
			I("ME_DiningChair", 10.7, 9.4, W),
			-- bedroom
			I("ME_Bed", -9.5, 18.4, S),
			I("ME_Nightstand", -13.8, 15.4, S),
			I("ME_Dresser", -14.4, 23.3, E),
			-- bathroom
			I("ME_Bathtub", 12.4, 23.9, N),
			I("ME_Toilet", 5.2, 24.3, E),
			I("ME_BathroomSink", 14.5, 18, W),
			-- hallway
			I("ME_Bookshelf", 0, 24.8, N),
			-- kitchen wall cabinets over the counters; lamp on the nightstand
			I("ME_KitchenUpperCabinet", 14.88, 8.7, W, 5.8),
			I("ME_KitchenUpperCabinet", 14.88, 12.7, W, 5.8),
			I("ME_TableLamp", -13.8, 15.4, S, nil, "ME_Nightstand"),
			-- moving gear left by the crew: a dolly with a folded blanket in the kitchen corner
			I("ME_FurnitureDolly", 5, 13.2, E),
			I("ME_MovingBlanket", 5, 13.2, E, nil, "ME_FurnitureDolly"),
		},
		doors = {
			{ x = -2.5, z = 18, dir = Vector3.new(0, 0, -1), width = 4.6 }, -- bedroom, swung into the hallway
			{ x = 2.5, z = 18, dir = Vector3.new(0, 0, -1), width = 4.3 }, -- bathroom
		},
	},
	House_06 = {
		origin = CFrame.new(-246, 0, -70) * CFrame.Angles(0, math.rad(90), 0),
		items = {
			-- living room
			I("ME_Sofa", -13, 14.2, N),
			I("ME_Rug", -13, 9.5, S),
			I("ME_CoffeeTable", -13, 9.5, S),
			I("ME_TV_Stand", -13, 1.4, S),
			I("ME_Armchair", -18, 9, E),
			I("ME_Armchair", -8, 9, W),
			I("ME_FloorLamp", -18.6, 14.6, S),
			-- kitchen
			I("ME_Refrigerator", 17.9, 2.15, W),
			I("ME_Stove", 18.3, 5.2, W),
			I("ME_KitchenCounterSink", 18.3, 8.7, W),
			I("ME_KitchenCounterBase", 18.3, 12.7, W),
			I("ME_DiningTable", 10, 8, E),
			I("ME_DiningChair", 7.3, 6.6, E),
			I("ME_DiningChair", 7.3, 9.4, E),
			I("ME_DiningChair", 12.7, 6.6, W),
			I("ME_DiningChair", 12.7, 9.4, W),
			-- bedroom 1
			I("ME_Bed", -12, 20.4, S),
			I("ME_Nightstand", -16.3, 17.4, S),
			I("ME_Nightstand", -7.7, 17.4, S),
			I("ME_Dresser", -7, 30.4, N),
			-- bathroom
			I("ME_Bathtub", 16.4, 21.2, N),
			I("ME_Toilet", 9.5, 21.3, N),
			I("ME_BathroomSink", 12.5, 17.3, S),
			I("ME_WashingMachine", 18.05, 17.8, S),
			-- bedroom 2 (a home office, mid-move: mattress on the floor)
			I("ME_Desk", 8.5, 30.1, N),
			I("ME_DiningChair", 8.5, 28.0, S),
			I("ME_Mattress", 16, 27.6, S),
			-- hallway
			I("ME_Bookshelf", 0, 30.8, N),
			-- kitchen wall cabinets over the counters; lamps on the nightstands
			I("ME_KitchenUpperCabinet", 18.88, 8.7, W, 5.8),
			I("ME_KitchenUpperCabinet", 18.88, 12.7, W, 5.8),
			I("ME_TableLamp", -16.3, 17.4, S, nil, "ME_Nightstand"),
			I("ME_TableLamp", -7.7, 17.4, S, nil, "ME_Nightstand"),
			-- moving gear: a hand truck against the bedroom wall, a blanket on the mattress
			I("ME_HandTruck", -18.58, 24, E),
			I("ME_MovingBlanket", 16, 27.6, S, nil, "ME_Mattress"),
		},
		doors = {
			{ x = -3.5, z = 20, dir = Vector3.new(0, 0, -1), width = 4.8 }, -- bedroom 1
			{ x = 3.5, z = 17.5, dir = Vector3.new(0, 0, -1), width = 3.8 }, -- bathroom
			{ x = 4.4, z = 25.35, dir = Vector3.new(1, 0, 0), width = 4.8 }, -- bedroom 2, swung into the room
		},
	},
}

-- The starter houses (BuildJobHouses.luau starterHouse, 22 x 24): one layout for all four, in
-- each house's own frame. The right half of the living room stays clear for the job's boxes.
local function starterLayout(pos: Vector3, yaw: number): { origin: CFrame, items: { Item }, doors: { Door } }
	return {
		origin = CFrame.new(pos) * CFrame.Angles(0, yaw, 0),
		items = {
			-- living room
			I("ME_TV_Stand", -7, 1.35, S),
			I("ME_Sofa", -7, 11.2, N),
			I("ME_Rug", -7, 6.5, S),
			I("ME_CoffeeTable", -7, 6.5, S),
			I("ME_FloorLamp", -10, 3.2, S),
			-- moving day: packed boxes in the corner and a hand truck between the doorways
			I("ME_BoxMedium", 9.2, 1.9, S),
			I("ME_BoxSmall", 9.2, 1.9, S, nil, "ME_BoxMedium"),
			I("ME_HandTruck", 3.8, 11.7, N),
			-- kitchen
			I("ME_Refrigerator", 8.9, 21.95, N),
			I("ME_Stove", 5.4, 22.3, N),
			I("ME_DiningTable", 6.4, 17, S),
			I("ME_DiningChair", 4.6, 19.5, N),
			I("ME_DiningChair", 8.2, 19.5, N),
			-- bedroom
			I("ME_Bed", -6.5, 19.5, N),
			I("ME_Nightstand", -1.5, 22.5, N),
			I("ME_TableLamp", -1.5, 22.5, N, nil, "ME_Nightstand"),
			I("ME_Dresser", -7.6, 14.4, S),
		},
		doors = {},
	}
end
LAYOUTS.House_01 = starterLayout(Vector3.new(-58, 0, -110), math.rad(-90))
LAYOUTS.House_02 = starterLayout(Vector3.new(58, 0, -110), math.rad(90))
LAYOUTS.House_03 = starterLayout(Vector3.new(-58, 0, -170), math.rad(-90))
LAYOUTS.House_04 = starterLayout(Vector3.new(58, 0, -170), math.rad(90))

local library = ServerStorage:FindFirstChild("AssetLibrary")
assert(library, "ServerStorage.AssetLibrary is missing")

local function findMesh(name: string): MeshPart?
	for _, folder in library:GetChildren() do
		local mesh = folder:FindFirstChild(name)
		if mesh and mesh:IsA("MeshPart") then
			return mesh
		end
	end
	return nil
end

local report = {}
for houseName, layout in LAYOUTS do
	local house = Workspace.District.Properties:FindFirstChild(houseName)
	if house == nil then
		table.insert(report, `{houseName}: missing`)
		continue
	end
	local interior = house:FindFirstChild("Interior") or Instance.new("Folder")
	interior.Name = "Interior"
	interior.Parent = house
	interior:ClearAllChildren()
	local placed, missing = 0, {}
	for _, item in layout.items do
		local source = findMesh(item.name)
		local base = if item.on then findMesh(item.on) else nil
		if source == nil or (item.on and base == nil) then
			table.insert(missing, item.name)
			continue
		end
		local bottom = FINISH_TOP + (item.y or 0) + (if base then base.Size.Y else 0)
		local mesh = source:Clone()
		mesh.Anchored = true
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CFrame = layout.origin
			* CFrame.new(item.x, bottom + mesh.Size.Y / 2, item.z)
			* CFrame.Angles(0, item.yaw, 0)
		mesh.Parent = interior
		mesh.CollisionFidelity = Enum.CollisionFidelity.Box -- after parenting, or it is dropped
		placed += 1
	end

	-- Shell dressing (see the header). Window frames: Standard up to 6 studs wide, Wide above.
	local shell = house:FindFirstChild("Shell")
	local windowStd, windowWide = findMesh("ME_WindowStandard"), findMesh("ME_WindowWide")
	local function decor(source: MeshPart, name: string, cf: CFrame, size: Vector3)
		local m = source:Clone()
		m.Name = name
		m.Anchored = true
		m.CanCollide = false
		m.CanTouch = false
		m.CanQuery = false
		m.CastShadow = false -- daylight still reaches the rooms, as through the panes
		m.Size = size
		m.CFrame = cf
		m.Parent = interior
		placed += 1
	end
	if shell and windowStd and windowWide then
		for _, pane in shell:GetChildren() do
			if pane:IsA("BasePart") and pane.Name:match("^Window") then
				local alongX = pane.Size.X > pane.Size.Z
				local length = if alongX then pane.Size.X else pane.Size.Z
				local turn = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
				pane.Transparency = 1
				decor(
					if length > 6 then windowWide else windowStd,
					`Frame_{pane.Name}`,
					pane.CFrame * turn,
					Vector3.new(length, pane.Size.Y, 0.4)
				)
			end
		end
	end
	local frontDoor = findMesh("ME_DoorFront")
	local leaf = shell and shell:FindFirstChild("FrontDoor")
	if frontDoor and leaf and leaf:IsA("BasePart") then
		-- The shell's leaf stands open along local Z; the mesh's width runs along its own X. It is
		-- a little narrower and starts past the front wall, so it does not clip the wall's end.
		leaf.Transparency = 1
		local knob = shell:FindFirstChild("DoorKnob")
		if knob and knob:IsA("BasePart") then
			knob.Transparency = 1
		end
		decor(
			frontDoor,
			"FrontDoor",
			leaf.CFrame * CFrame.new(0, 0, 0.6) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(leaf.Size.Z - 1.2, leaf.Size.Y - 0.1, 0.3)
		)
	end
	local innerDoor = findMesh("ME_DoorInterior")
	if innerDoor then
		for i, d in layout.doors do
			local height = 8.3
			local centre = Vector3.new(d.x, FINISH_TOP + height / 2, d.z) + d.dir * (d.width / 2)
			local yaw = math.atan2(-d.dir.Z, d.dir.X) -- turns the mesh's X axis onto dir
			decor(
				innerDoor,
				`Door{i}`,
				layout.origin * CFrame.new(centre) * CFrame.Angles(0, yaw, 0),
				Vector3.new(d.width, height, 0.3)
			)
		end
	end
	-- Swap each room's neon disc for the ceiling-light mesh; the PointLight stays on the disc.
	local lightMesh = findMesh("ME_CeilingLight")
	for _, room in house.Rooms:GetChildren() do
		local disc = room:FindFirstChild("CeilingLight")
		if lightMesh and disc and disc:IsA("BasePart") then
			disc.Transparency = 1
			local fixture = lightMesh:Clone()
			fixture.Name = `CeilingLight_{room.Name}`
			fixture.Anchored = true
			fixture.CanCollide = false
			fixture.CanTouch = false
			fixture.CanQuery = false
			fixture.CastShadow = false
			local p = disc.Position
			fixture.CFrame = CFrame.new(p.X, CEILING - fixture.Size.Y / 2, p.Z)
			fixture.Parent = interior
			placed += 1
		end
	end
	table.insert(report, `{houseName}: placed {placed}, missing {#missing} {table.concat(missing, ",")}`)
end
ChangeHistoryService:SetWaypoint("Furnish interiors")
return table.concat(report, "\n")
