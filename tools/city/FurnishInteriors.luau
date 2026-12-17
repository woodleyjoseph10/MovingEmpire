--!strict
-- Moving Empire: furnishes the walk-in job houses with the imported Blender meshes from
-- ServerStorage.AssetLibrary (Furniture, BuildingParts). Run in Studio (Edit) with execute_luau
-- after BuildJobHouses.luau. Idempotent: clears and refills each house's Interior folder.
--
-- Positions are in the house's local frame (see BuildJobHouses.luau): origin at the centre of the
-- front wall on the ground, street side = local -Z. Imported meshes face +Z when unrotated; yaw
-- turns that front toward (sin yaw, 0, cos yaw). Meshes are bottom-aligned on the floor finish.
-- Furniture is decoration: anchored, box collision, not interactive.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local FINISH_TOP = 0.32
local CEILING = 12.3
local N, E, S, W = math.pi, math.pi / 2, 0, -math.pi / 2 -- front toward -Z, +X, +Z, -X

type Item = { string, number, number, number }

local LAYOUTS: { [string]: { origin: CFrame, items: { Item }, lights: { Vector3 } } } = {
	House_05 = {
		origin = CFrame.new(-246, 0, -150) * CFrame.Angles(0, math.rad(90), 0),
		items = {
			-- living room
			{ "ME_Sofa", -10, 12.0, N },
			{ "ME_Rug", -10, 7, S },
			{ "ME_CoffeeTable", -10, 7, S },
			{ "ME_TV_Stand", -10, 1.4, S },
			{ "ME_Armchair", -14, 6, E },
			{ "ME_FloorLamp", -14.6, 12.4, S },
			-- kitchen: appliance and counter run along the right wall
			{ "ME_Refrigerator", 14.4, 2.15, W },
			{ "ME_Stove", 14.3, 5.2, W },
			{ "ME_KitchenCounterSink", 14.3, 8.7, W },
			{ "ME_KitchenCounterBase", 14.3, 12.7, W },
			{ "ME_DiningTable", 8, 8, E },
			{ "ME_DiningChair", 5.3, 6.6, E },
			{ "ME_DiningChair", 5.3, 9.4, E },
			{ "ME_DiningChair", 10.7, 6.6, W },
			{ "ME_DiningChair", 10.7, 9.4, W },
			-- bedroom
			{ "ME_Bed", -9.5, 18.4, S },
			{ "ME_Nightstand", -13.8, 15.4, S },
			{ "ME_Dresser", -14.4, 23.3, E },
			-- bathroom
			{ "ME_Bathtub", 12.4, 23.9, N },
			{ "ME_Toilet", 5.2, 24.3, E },
			{ "ME_BathroomSink", 14.5, 18, W },
			-- hallway
			{ "ME_Bookshelf", 0, 24.8, N },
		},
		lights = {},
	},
	House_06 = {
		origin = CFrame.new(-246, 0, -70) * CFrame.Angles(0, math.rad(90), 0),
		items = {
			-- living room
			{ "ME_Sofa", -13, 14.2, N },
			{ "ME_Rug", -13, 9.5, S },
			{ "ME_CoffeeTable", -13, 9.5, S },
			{ "ME_TV_Stand", -13, 1.4, S },
			{ "ME_Armchair", -18, 9, E },
			{ "ME_Armchair", -8, 9, W },
			{ "ME_FloorLamp", -18.6, 14.6, S },
			-- kitchen
			{ "ME_Refrigerator", 18.4, 2.15, W },
			{ "ME_Stove", 18.3, 5.2, W },
			{ "ME_KitchenCounterSink", 18.3, 8.7, W },
			{ "ME_KitchenCounterBase", 18.3, 12.7, W },
			{ "ME_DiningTable", 10, 8, E },
			{ "ME_DiningChair", 7.3, 6.6, E },
			{ "ME_DiningChair", 7.3, 9.4, E },
			{ "ME_DiningChair", 12.7, 6.6, W },
			{ "ME_DiningChair", 12.7, 9.4, W },
			-- bedroom 1
			{ "ME_Bed", -12, 20.4, S },
			{ "ME_Nightstand", -16.3, 17.4, S },
			{ "ME_Nightstand", -7.7, 17.4, S },
			{ "ME_Dresser", -7, 30.4, N },
			-- bathroom
			{ "ME_Bathtub", 16.4, 21.2, N },
			{ "ME_Toilet", 9.5, 21.3, N },
			{ "ME_BathroomSink", 12.5, 17.3, S },
			{ "ME_WashingMachine", 18.4, 17.8, S },
			-- bedroom 2 (a home office, mid-move: mattress on the floor)
			{ "ME_Desk", 8.5, 30.1, N },
			{ "ME_DiningChair", 8.5, 28.0, S },
			{ "ME_Mattress", 16, 27.6, S },
			-- hallway
			{ "ME_Bookshelf", 0, 30.8, N },
		},
		lights = {},
	},
}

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
		local name, x, z, yaw = item[1], item[2], item[3], item[4]
		local source = findMesh(name)
		if source == nil then
			table.insert(missing, name)
			continue
		end
		local mesh = source:Clone()
		mesh.Anchored = true
		mesh.CanTouch = false
		mesh.CanQuery = false
		mesh.CollisionFidelity = Enum.CollisionFidelity.Box
		mesh.CFrame = layout.origin * CFrame.new(x, FINISH_TOP + mesh.Size.Y / 2, z) * CFrame.Angles(0, yaw, 0)
		mesh.Parent = interior
		placed += 1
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
