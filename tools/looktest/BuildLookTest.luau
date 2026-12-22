--!strict
-- Moving Empire M7: builds the look-test corner in its own place (looktest.rbxl), never in the game's map.
-- Run in Studio (Edit) from that place; see README.md here. Idempotent: rebuilds Workspace.LookTest.
--
-- Scale: 1 stud = 1 foot (docs/STYLE_GUIDE.md). Assets face -Z; importing turns them round, so `mesh`
-- turns them back. The main street runs along X at z = 0, the side street along Z at x = 0.

local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local ASSETS: { [string]: number } = {
	House = 95112937941530,
	Buildings = 90404110921242,
	Cottage = 74649585773900,
	Street = 92618710482347,
	Truck = 119184071436325,
	Sedan = 83673898419718,
	Furniture = 91345161584141,
	Equipment = 72015170282020,
	Parts = 113770653892829,
}
-- assets/blender/export/m7/looktest/sky_*.png, painted by tools/looktest/sky.js
local SKY = {
	sideA = "rbxassetid://107921245653603",
	sideB = "rbxassetid://101359217056937",
	up = "rbxassetid://137407555373094",
	down = "rbxassetid://108395851699026",
}
local MAIN_HALF, SIDE_HALF = 20, 16 -- commercial street 40, residential street 32
local WALK = 12
local TOP = 0.1

local C = {
	asphalt = Color3.fromRGB(96, 100, 120),
	walk = Color3.fromRGB(222, 210, 200),
	seam = Color3.fromRGB(190, 178, 172),
	curb = Color3.fromRGB(250, 246, 240),
	white = Color3.fromRGB(255, 255, 255),
	yellow = Color3.fromRGB(255, 206, 60),
	lawn = Color3.fromRGB(126, 208, 82),
	drive = Color3.fromRGB(240, 226, 206),
	glass = Color3.fromRGB(150, 215, 245),
	wood = Color3.fromRGB(208, 134, 78),
}

local root: Folder
local library: { [string]: MeshPart } = {}

local function loadLibrary(folder: Instance)
	for name, id in ASSETS do
		local model = folder:FindFirstChild(name)
		if model and model:GetAttribute("AssetId") ~= id then
			model:Destroy()
			model = nil
		end
		if model == nil then
			model = InsertService:LoadAsset(id)
			assert(model, name).Name = name
			assert(model, name):SetAttribute("AssetId", id)
			assert(model, name).Parent = folder
		end
		for _, part in (model :: Instance):GetDescendants() do
			if part:IsA("MeshPart") then
				library[part.Name:sub(4)] = part
			end
		end
	end
end

local function slab(
	name: string,
	x1: number,
	x2: number,
	z1: number,
	z2: number,
	top: number,
	color: Color3,
	parent: Instance,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = Vector3.new(x2 - x1, 1, z2 - z1)
	part.Position = Vector3.new((x1 + x2) / 2, top - 0.5, (z1 + z2) / 2)
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- A library mesh in the frame of its model (`origin` is ground centre, front -Z). `tint`: the untextured
-- meshes (paint, glass, lenses) take a plain colour.
local function mesh(name: string, origin: CFrame, parent: Instance, tint: Color3?): MeshPart
	local source = assert(library[name], name)
	local part = source:Clone()
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = origin * CFrame.Angles(0, math.pi, 0) * CFrame.new(source.Position)
	if tint then
		part.TextureID = ""
		part.Color = tint
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- A single prop standing at `origin`; library props are laid out in a row, so recentre them.
local function prop(name: string, origin: CFrame, parent: Instance, scale: number?): MeshPart
	local part = mesh(name, origin, parent)
	part.Size *= scale or 1
	part.CFrame = origin * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, part.Size.Y / 2, 0)
	return part
end

local function box(cframe: CFrame, size: Vector3, parent: Instance, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Transparency = 1
	part.CastShadow = false
	part.Parent = parent
	return part
end

------------------------------------------------------------------------------------------------
-- Streets
------------------------------------------------------------------------------------------------
local function streets()
	local g = Instance.new("Folder")
	g.Name = "Ground"
	g.Parent = root
	local far = 420
	slab("Lawn", -far, far, -far, far, 0.04, C.lawn, g) -- just above a Studio baseplate
	slab("MainStreet", -far, far, -MAIN_HALF, MAIN_HALF, TOP, C.asphalt, g)
	slab("SideStreet", -SIDE_HALF, SIDE_HALF, -far, -MAIN_HALF, TOP, C.asphalt, g)
	slab("SideStreetS", -SIDE_HALF, SIDE_HALF, MAIN_HALF, far, TOP, C.asphalt, g)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x0, x1 = sx * SIDE_HALF, sx * far
			local z0, z1 = sz * MAIN_HALF, sz * (MAIN_HALF + WALK)
			local xs, zs = { math.min(x0, x1), math.max(x0, x1) }, { math.min(z0, z1), math.max(z0, z1) }
			slab("Walk", xs[1], xs[2], zs[1], zs[2], TOP, C.walk, g)
			local w0, w1 = sx * SIDE_HALF, sx * (SIDE_HALF + 10)
			local f0, f1 = z1, sz * far
			slab("Walk", math.min(w0, w1), math.max(w0, w1), math.min(f0, f1), math.max(f0, f1), TOP, C.walk, g)
			-- Kerbs are painted, not raised: a truck stops dead at any lip.
			slab("Kerb", xs[1], xs[2], z0 - 0.4, z0 + 0.4, TOP + 0.02, C.curb, g)
			slab("Kerb", x0 - 0.4, x0 + 0.4, math.min(z0, f1), math.max(z0, f1), TOP + 0.02, C.curb, g)
			local x = x0 + sx * 6
			while math.abs(x) < 180 do
				slab("Seam", x - 0.06, x + 0.06, zs[1], zs[2], TOP + 0.01, C.seam, g)
				x += sx * 6
			end
			slab("Seam", xs[1], xs[2], (z0 + z1) / 2 - 0.06, (z0 + z1) / 2 + 0.06, TOP + 0.01, C.seam, g)
		end
	end
	-- Commercial blocks are paved up to the buildings.
	slab("Plaza", SIDE_HALF, far, -80, -MAIN_HALF - WALK, TOP, C.walk, g)
	slab("Plaza", SIDE_HALF, far, MAIN_HALF + WALK, 80, TOP, C.walk, g)
	slab("Plaza", -far, -SIDE_HALF, MAIN_HALF + WALK, 80, TOP, C.walk, g)
	-- Markings: centre lines, parking lines, stop lines and crosswalks.
	local paint = TOP + 0.02
	for _, s in { -1, 1 } do
		for _, z in { -0.45, 0.45 } do
			slab("Centre", math.min(s * 36, s * far), math.max(s * 36, s * far), z - 0.18, z + 0.18, paint, C.yellow, g)
		end
		for i = 0, 34 do
			local z = s * (42 + i * 11)
			slab("Dash", -0.25, 0.25, z - 2.5, z + 2.5, paint, C.white, g)
		end
		for i = 0, 8 do
			local x = s * (44 + i * 21)
			for _, z in { -1, 1 } do
				local a, b = z * 12, z * MAIN_HALF
				slab("Bay", x - 0.15, x + 0.15, math.min(a, b), math.max(a, b), paint, C.white, g)
			end
		end
		for i = 0, 8 do -- across the main street
			local z = -MAIN_HALF + 2.2 + i * 4.45
			slab("Zebra", math.min(s * 20, s * 28), math.max(s * 20, s * 28), z - 1.1, z + 1.1, paint, C.white, g)
		end
		for i = 0, 6 do -- across the side street
			local x = -SIDE_HALF + 2.6 + i * 4.45
			slab("Zebra", x - 1.1, x + 1.1, math.min(s * 24, s * 32), math.max(s * 24, s * 32), paint, C.white, g)
		end
		local z0, z1 = s < 0 and -12 or 0.8, s < 0 and -0.8 or 12
		slab("StopLine", -s * 31 - 0.6, -s * 31 + 0.6, z0, z1, paint, C.white, g)
	end
end

------------------------------------------------------------------------------------------------
-- House
------------------------------------------------------------------------------------------------
-- { name, x, y, floor (1 or 2), yaw in degrees, height above the floor? } in the house script's axes:
-- x to the right seen from inside, y towards the street. Yaw 0 faces the street.
local FURNISH: { { any } } = {
	-- Living room
	{ "Sofa", -12, 12.8, 1, 180 },
	{ "TV_Stand", -13, 1.5, 1, 0 },
	{ "CoffeeTable", -12.5, 7.4, 1, 0 },
	{ "Rug", -12.5, 7.4, 1, 0, 0.02, 1.7 },
	{ "Armchair", -17, 6.5, 1, -70 },
	{ "Bookshelf", -8, 1.1, 1, 0 },
	{ "FloorLamp", -17.6, 13.4, 1, 0 },
	-- Kitchen
	{ "KitchenCounterBase", -8, -14.8, 1, 0 },
	{ "KitchenCounterSink", -4, -14.8, 1, 0 },
	{ "Stove", -0.45, -14.7, 1, 0 },
	{ "KitchenUpperCabinet", -9, -15.3, 1, 0, 5.6 },
	{ "Refrigerator", -17.3, -2.3, 1, -90 },
	{ "DiningTable", -12, -7.5, 1, 0 },
	{ "DiningChair", -12, -5.1, 1, 180 },
	{ "DiningChair", -12, -9.9, 1, 0 },
	{ "DiningChair", -16, -7.5, 1, -90 },
	{ "DiningChair", -8, -7.5, 1, 90 },
	-- Den and laundry
	{ "Desk", 15.6, 13.3, 1, 180 },
	{ "DiningChair", 15.6, 10.8, 1, 0 },
	{ "Bookshelf", 18.2, 5, 1, 90 },
	{ "Armchair", 11.6, 5, 1, -90 },
	{ "WashingMachine", 17.4, -14.4, 1, 0 },
	{ "BoxLarge", 12, -14.2, 1, 8 },
	{ "BoxMedium", 12.1, -14.2, 1, -10, 3.2 },
	{ "BoxMedium", 12, -10.6, 1, 14 },
	-- Hall
	{ "Rug", -1.6, 10.8, 1, 90, 0.02, 1.1 },
	-- Main bedroom
	{ "Bed", -14.8, 7, 2, -90 },
	{ "Nightstand", -17.9, 2.6, 2, -90 },
	{ "Nightstand", -17.9, 11.4, 2, -90 },
	{ "TableLamp", -17.9, 2.6, 2, 0, 2.2 },
	{ "TableLamp", -17.9, 11.4, 2, 0, 2.2 },
	{ "Dresser", -12.6, 13.8, 2, 180 },
	{ "Rug", -12, 7, 2, 90, 0.02, 1.6 },
	-- Back bedroom
	{ "Bed", -14, -11.8, 2, 0 },
	{ "Desk", -11, -1.7, 2, 180 },
	{ "Bookshelf", -18.2, -3, 2, -90 },
	{ "Nightstand", -9.6, -14.9, 2, 0 },
	-- Right bedroom
	{ "Bed", 14.8, 6, 2, 90 },
	{ "Nightstand", 17.9, 1.8, 2, 90 },
	{ "Dresser", 17.9, -5, 2, 90 },
	{ "Armchair", 16.8, 12.6, 2, 130 },
	{ "BoxLarge", 17, -13.9, 2, 5 },
	{ "BoxSmall", 13.6, -14.4, 2, 20 },
	-- Bathroom
	{ "Bathtub", 5.6, 13.3, 2, 180 },
	{ "Toilet", 7.4, 10.2, 2, 90 },
}
local LAMPS = {
	{ -12.5, 7.5, 1 },
	{ -9, -8, 1 },
	{ -1.6, 11, 1 },
	{ 14.3, 7, 1 },
	{ 14.3, -9, 1 },
	{ -12.5, 7.5, 2 },
	{ -12.5, -8, 2 },
	{ -1.8, 4, 2 },
	{ 14.3, 3, 2 },
	{ 5.5, 11.5, 2 },
	{ 5.5, -13, 2 },
}
-- Framed pictures: x, y, floor, yaw, width, height, sky, land
local PICTURES: { { any } } = {
	{ -14, 0.55, 1, 0, 4.6, 3.2, Color3.fromRGB(120, 200, 240), Color3.fromRGB(96, 176, 96) },
	{ -5.75, 14, 1, 90, 1.6, 2.2, Color3.fromRGB(255, 190, 120), Color3.fromRGB(226, 98, 78) },
	{ -5.75, 2.6, 1, 90, 2.0, 2.6, Color3.fromRGB(190, 230, 214), Color3.fromRGB(70, 150, 110) },
	{ 1.25, -3, 1, 90, 3.0, 2.2, Color3.fromRGB(250, 214, 140), Color3.fromRGB(216, 120, 80) },
	{ 18.75, -1, 1, 90, 2.2, 2.8, Color3.fromRGB(150, 190, 250), Color3.fromRGB(90, 100, 190) },
	{ -4.85, 1.5, 1, -90, 2.4, 3.0, Color3.fromRGB(170, 215, 250), Color3.fromRGB(80, 170, 120) },
	{ -13, 0.55, 2, 0, 4.2, 2.6, Color3.fromRGB(250, 170, 170), Color3.fromRGB(130, 100, 200) },
	{ 18.75, 12.5, 2, 90, 2.0, 2.6, Color3.fromRGB(180, 235, 220), Color3.fromRGB(50, 150, 160) },
}

local function plain(parent: Instance, cframe: CFrame, size: Vector3, color: Color3): Part
	local part = box(cframe, size, parent, "Detail")
	part.Transparency = 0
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	return part
end

type HouseSpec = { upper: boolean, furnish: { { any } }, lamps: { { number } }, pictures: { { any } } }
local HOUSES: { [string]: HouseSpec } = {
	House = { upper = true, furnish = FURNISH, lamps = LAMPS, pictures = PICTURES },
	Cottage = {
		upper = false,
		furnish = {
			-- Living and dining
			{ "Sofa", 12.5, 7.4, 1, 180 },
			{ "CoffeeTable", 12.5, 3.2, 1, 0 },
			{ "Rug", 12.5, 3, 1, 0, 0.04, 1.5 },
			{ "Armchair", 17.2, 1.4, 1, 60 },
			{ "Bookshelf", 18.3, 7, 1, 90 },
			{ "DiningTable", 14.2, -4, 1, 90 },
			{ "DiningChair", 11.8, -2.6, 1, -90 },
			{ "DiningChair", 11.8, -5.4, 1, -90 },
			-- Kitchen
			{ "KitchenCounterBase", 6.8, -12.8, 1, 0 },
			{ "KitchenCounterSink", 10.8, -12.8, 1, 0 },
			{ "Stove", 17.5, -12.7, 1, 0 },
			{ "KitchenUpperCabinet", 6.4, -13.3, 1, 0, 5.6 },
			{ "Refrigerator", 14.1, -12.3, 1, 0 },
			-- Front bedroom
			{ "Bed", -14.8, 6.2, 1, 0 },
			{ "Nightstand", -10.6, 3, 1, 0 },
			{ "TableLamp", -10.6, 3, 1, 0, 2.2 },
			{ "Dresser", -12, 17.6, 1, 180 },
			-- Back bedroom
			{ "Bed", -14.8, -9, 1, -90 },
			{ "Nightstand", -17.9, -4.4, 1, -90 },
			{ "Desk", -9, -12.6, 1, 0 },
			{ "WashingMachine", -17.4, -0.2, 1, 180 },
			-- Bathroom
			{ "Bathtub", 0, -12.4, 1, 0 },
			{ "Toilet", 3.1, -9, 1, 90 },
			{ "BathroomSink", -3.4, -9, 1, -90 },
		},
		lamps = { { 12, 2, 1 }, { 11, -10, 1 }, { -12, 9, 1 }, { -12, -6, 1 }, { 0, -10, 1 }, { 0, 2, 1 } },
		pictures = {
			{ 16.85, -5.7, 1, 90, 3, 1.8, Color3.fromRGB(255, 206, 150), Color3.fromRGB(120, 110, 200) },
			{ -4.25, 1.1, 1, -90, 1.7, 2.4, Color3.fromRGB(190, 236, 220), Color3.fromRGB(236, 120, 100) },
			{ -14.8, 1.85, 1, 0, 3.4, 2, Color3.fromRGB(150, 210, 250), Color3.fromRGB(250, 200, 90) },
		},
	},
}

-- Keep a clear lane, 5 wide, from every door into the room: a carried sofa needs it (StairTest checks).
local function house(kind: string, frame: CFrame, wall: Color3, tiles: Color3, plan: { { number } }): Model
	local spec = HOUSES[kind]
	local model = Instance.new("Model")
	model.Name = "House"
	model:SetAttribute("Frame", frame) -- read by StairTest
	model:SetAttribute("Stairs", spec.upper)
	model:SetAttribute("Design", kind)
	-- Shell and Interior stay separate: distance models (SLIM) only support parts that never change.
	local shell, interior, collision = Instance.new("Model"), Instance.new("Model"), Instance.new("Folder")
	shell.Name, interior.Name, collision.Name = "Shell", "Interior", "Collision"
	shell.Parent, interior.Parent, collision.Parent = model, model, model
	mesh(kind .. "_Exterior", frame, shell)
	mesh(kind .. "_Exterior_Paint", frame, shell, wall)
	mesh(kind .. "_Roof", frame, shell)
	mesh(kind .. "_Roof_Paint", frame, shell, wall)
	mesh(kind .. "_Roof_Tiles", frame, shell, tiles)
	local glass = mesh(kind .. "_Exterior_Glass", frame, shell, C.glass)
	glass.Transparency = 0.45
	glass.Reflectance = 0.08
	glass.CastShadow = false
	for _, c in plan do
		box(
			frame * CFrame.new(c[1], c[2], c[3]) * CFrame.Angles(-math.rad(c[7]), 0, 0),
			Vector3.new(c[4], c[5], c[6]),
			collision,
			"Collision"
		)
	end
	mesh(kind .. "_Ground", frame, interior)
	if spec.upper then
		mesh(kind .. "_Upper", frame, interior)
	end
	model.Parent = root
	local floors = { 0.4, 12.4 }
	for _, f in spec.furnish do
		local at = frame * CFrame.new(f[2], floors[f[4]] + (f[6] or 0), -f[3]) * CFrame.Angles(0, math.rad(f[5]), 0)
		local item = prop(f[1], at, interior, f[7])
		item.CanCollide = f[1] ~= "Rug"
		item.CollisionFidelity = item.CollisionFidelity
		if f[1] == "TableLamp" or f[1] == "FloorLamp" then
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 206, 140), 10, 0.5
			glow.Parent = item
		end
	end
	for _, l in spec.lamps do
		local lamp = prop("CeilingLight", frame * CFrame.new(l[1], floors[l[3]] + 10.4, -l[2]), interior)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = Color3.fromRGB(255, 226, 184), 20, 0.5
		-- Hung below the ceiling so the ceiling is lit too.
		local bulb = Instance.new("Attachment")
		bulb.Position = Vector3.new(0, -3, 0)
		bulb.Parent = lamp
		light.Parent = bulb
	end
	for _, p in spec.pictures do
		local at = frame * CFrame.new(p[1], floors[p[3]] + 6.2, -p[2]) * CFrame.Angles(0, math.rad(p[4]), 0)
		plain(interior, at, Vector3.new(p[5] + 0.5, p[6] + 0.5, 0.22), C.wood)
		plain(interior, at * CFrame.new(0, 0, -0.08), Vector3.new(p[5], p[6], 0.16), p[7])
		plain(interior, at * CFrame.new(0, -p[6] * 0.3, -0.11), Vector3.new(p[5], p[6] * 0.4, 0.14), p[8])
	end
	return model
end

------------------------------------------------------------------------------------------------
-- Buildings
------------------------------------------------------------------------------------------------
type Sign = { text: string, x: number, y: number, out: number, w: number, h: number, blade: boolean }
type Building = { paint: Color3, w: number, d: number, h: number, signs: { Sign } }

local function signText(board: Part, face: Enum.NormalId, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.3
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.TextColor3 = if text == "STARLIGHT CINEMA" then Color3.fromRGB(40, 62, 130) else Color3.fromRGB(255, 246, 224)
	label.Text = text
	label.Parent = gui
end

local function building(name: string, spec: Building, frame: CFrame)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Design", name)
	mesh(name, frame, model)
	mesh(name .. "_Paint", frame, model, spec.paint)
	box(frame * CFrame.new(0, spec.h / 2, 0), Vector3.new(spec.w, spec.h, spec.d), model, "Collision")
	for _, s in spec.signs do
		local at = frame * CFrame.new(s.x, s.y, -s.out)
		local board = box(at, if s.blade then Vector3.new(0.9, s.h, s.w) else Vector3.new(s.w, s.h, 0.1), model, "Sign")
		board.CanCollide = false
		if s.blade then
			local stacked = table.concat(s.text:split(""), "\n")
			signText(board, Enum.NormalId.Left, stacked)
			signText(board, Enum.NormalId.Right, stacked)
		else
			signText(board, Enum.NormalId.Front, s.text)
		end
	end
	model.Parent = root
end

-- One row per block front: where it starts, which way it runs, which way it faces. Every design stands once.
local ROWS: { { start: Vector3, along: Vector3, facing: number, names: { string } } } = {
	{
		start = Vector3.new(26, 0, -32),
		along = Vector3.xAxis,
		facing = 180,
		names = { "Bakery", "Walkup", "Cinema", "Deli", "Hotel", "Bookshop" },
	},
	{
		start = Vector3.new(26, 0, 32),
		along = Vector3.xAxis,
		facing = 0,
		names = { "Pizzeria", "Bank", "Florist", "Apartments", "ToyShop", "Barber" },
	},
	{
		start = Vector3.new(-26, 0, 32),
		along = -Vector3.xAxis,
		facing = 0,
		names = { "Hardware", "Townhouse", "Diner", "Gym", "MusicStore" },
	},
	{
		start = Vector3.new(26, 0, -66),
		along = -Vector3.zAxis,
		facing = 90,
		names = { "FireStation", "Laundry", "Loft" },
	},
	{ start = Vector3.new(-26, 0, 66), along = Vector3.zAxis, facing = -90, names = { "IceCream" } },
}

local function blocks(designs: { [string]: Building })
	for _, row in ROWS do
		local turn = CFrame.Angles(0, math.rad(row.facing), 0)
		local cursor = 0
		for _, name in row.names do
			local spec = designs[name]
			local at = row.start + row.along * (cursor + spec.w / 2) - turn.LookVector * (spec.d / 2)
			building(name, spec, CFrame.new(at) * turn)
			cursor += spec.w + 0.2
		end
	end
end

------------------------------------------------------------------------------------------------
-- Vehicles: parts named as VehicleRig expects them
------------------------------------------------------------------------------------------------
type VehicleSpec = { wheelX: number, wheelY: number, front: number, rear: number, size: Vector3 }
local VEHICLES: { [string]: VehicleSpec } = {
	Truck = { wheelX = 3.6, wheelY = 1.5, front = 6.0, rear = -5.5, size = Vector3.new(7, 9, 18.5) },
	Sedan = { wheelX = 2.75, wheelY = 1.12, front = 4.35, rear = -4.2, size = Vector3.new(6, 4.5, 15) },
}

local function vehicle(kind: string, frame: CFrame, paint: Color3, doorOpen: boolean?): Model
	local spec = VEHICLES[kind]
	local model = Instance.new("Model")
	model.Name = kind
	local base = box(frame * CFrame.new(0, spec.size.Y / 2 + 0.6, 0), spec.size, model, "Root")
	base.PivotOffset = CFrame.new(0, -spec.size.Y / 2 - 0.6, 0)
	model.PrimaryPart = base
	mesh(kind, frame, model).Name = "Body"
	mesh(kind .. "_Paint", frame, model, paint).Name = "Paint"
	mesh(kind .. "_Head", frame, model, Color3.fromRGB(255, 244, 200)).Name = "Head"
	mesh(kind .. "_Brake", frame, model, Color3.fromRGB(190, 24, 30)).Name = "Brake"
	mesh(kind .. "_Reverse", frame, model, Color3.fromRGB(225, 228, 232)).Name = "Reverse"
	if kind == "Truck" then
		local door = mesh("Truck_Door", frame, model)
		door.Name = "Door"
		door.Transparency = if doorOpen then 1 else 0
	end
	for _, w in { { "FL", -1, spec.front }, { "FR", 1, spec.front }, { "RL", -1, spec.rear }, { "RR", 1, spec.rear } } do
		local side, along = w[2] :: number, w[3] :: number
		local wheel = mesh(kind .. "Wheel", CFrame.identity, model)
		wheel.Name = "Wheel" .. w[1] :: string
		-- The wheel's hub is on its frame's +X; the left side turns it round.
		wheel.CFrame = frame
			* CFrame.new(side * spec.wheelX, spec.wheelY, -along)
			* CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
	end
	model.Parent = root
	return model
end

------------------------------------------------------------------------------------------------
-- People
------------------------------------------------------------------------------------------------
type Look = { skin: Color3, shirt: Color3, pants: Color3, hair: number? }
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local ANIMATIONS = {
	idle = "rbxassetid://507766388",
	walk = "rbxassetid://507777826",
	wave = "rbxassetid://507770239",
	carry = "rbxassetid://507768375",
}

local function person(look: Look, at: CFrame, pose: string, time: number)
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.LeftArmColor, d.RightArmColor = look.skin, look.shirt, look.shirt
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = look.shirt, look.pants, look.pants
	d.Face = 86487700
	if look.hair then
		d.HairAccessory = tostring(look.hair)
	end
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn(`[LookTest] person failed: {result}`)
		return
	end
	local model = result :: Model
	model.Name = "Person"
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart
	hrp.Anchored = true
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Material = Enum.Material.SmoothPlastic
			-- Bare hands, whatever the sleeves are.
			if part.Name:find("Hand") then
				part.Color = look.skin
			end
		end
	end
	model.Parent = root:FindFirstChild("People")
	model:PivotTo(at * CFrame.new(0, humanoid.HipHeight + hrp.Size.Y / 2, 0))
	-- Edit mode does not run animations, so hold one frame of the pose.
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = ANIMATIONS[pose]
	local track = (animator :: Animator):LoadAnimation(animation)
	local waited = 0
	while track.Length == 0 and waited < 3 do
		waited += task.wait()
	end
	track:Play(0)
	track.TimePosition = time;
	(animator :: any):StepAnimations(0.001)
	model:SetAttribute("Pose", pose)
end

local function people()
	local folder = Instance.new("Folder")
	folder.Name = "People"
	folder.Parent = root
	local skins = { rgb(255, 214, 176), rgb(232, 178, 128), rgb(180, 118, 74), rgb(122, 78, 54) }
	local navy = rgb(38, 96, 200)
	local list: { { any } } = {
		{
			{ skin = skins[1], shirt = rgb(255, 130, 170), pants = rgb(250, 214, 224), hair = 451221329 },
			33,
			-25,
			95,
			"walk",
			0.2,
		},
		{
			{ skin = skins[3], shirt = rgb(255, 178, 60), pants = rgb(70, 90, 170), hair = 62234425 },
			47,
			-27,
			-90,
			"walk",
			0.55,
		},
		{
			{ skin = skins[2], shirt = rgb(110, 200, 150), pants = rgb(90, 80, 130), hair = 376524487 },
			60,
			-25,
			80,
			"walk",
			0.4,
		},
		{
			{ skin = skins[4], shirt = rgb(250, 240, 220), pants = rgb(200, 90, 80), hair = 62234425 },
			37.5,
			-29.5,
			0,
			"idle",
			0.5,
		},
		{
			{ skin = skins[1], shirt = rgb(130, 120, 230), pants = rgb(60, 66, 100), hair = 376524487 },
			80,
			-26,
			-95,
			"walk",
			0.1,
		},
		{
			{ skin = skins[3], shirt = rgb(240, 90, 80), pants = rgb(60, 70, 120), hair = 451221329 },
			24,
			6,
			90,
			"walk",
			0.6,
		},
		{
			{ skin = skins[2], shirt = rgb(80, 180, 220), pants = rgb(240, 220, 180), hair = 62234425 },
			24.6,
			-10,
			-90,
			"walk",
			0.3,
		},
		{
			{ skin = skins[4], shirt = rgb(255, 205, 70), pants = rgb(110, 80, 180), hair = 451221329 },
			-22,
			27,
			40,
			"walk",
			0.35,
		},
		{
			{ skin = skins[1], shirt = rgb(90, 200, 190), pants = rgb(80, 90, 140), hair = 376524487 },
			52,
			26,
			85,
			"walk",
			0.5,
		},
		{
			{ skin = skins[2], shirt = rgb(245, 120, 90), pants = rgb(70, 74, 110), hair = 62234425 },
			-60,
			26,
			-85,
			"walk",
			0.15,
		},
		-- The crew at work, and the customer waving from the porch.
		{
			{ skin = skins[3], shirt = navy, pants = rgb(52, 60, 96), hair = 62234425 },
			-50.5,
			-28,
			20,
			"carry",
			0.1,
			"BoxMedium",
		},
		{
			{ skin = skins[1], shirt = navy, pants = rgb(52, 60, 96), hair = 376524487 },
			-36,
			-19,
			-100,
			"carry",
			0.1,
			"BoxLarge",
		},
		{
			{ skin = skins[2], shirt = rgb(255, 150, 180), pants = rgb(110, 160, 220), hair = 451221329 },
			-45,
			-43,
			200,
			"wave",
			0.9,
		},
	}
	for _, p in list do
		local at = CFrame.new(p[2], if p[3] < -40 then 0.4 else TOP, p[3])
			* CFrame.Angles(0, math.rad(p[4]) - math.pi / 2, 0)
		person(p[1], at, p[5], p[6])
		if p[7] then
			prop(p[7], at * CFrame.new(0, 2.2, -2.1), folder, 0.85)
		end
	end
end

------------------------------------------------------------------------------------------------
-- Dressing
------------------------------------------------------------------------------------------------
local function yaw(x: number, z: number, degrees: number): CFrame
	return CFrame.new(x, TOP, z) * CFrame.Angles(0, math.rad(degrees), 0)
end

local function dressing()
	local d = Instance.new("Folder")
	d.Name = "Props"
	d.Parent = root
	local function tree(x: number, z: number, scale: number, turn: number)
		prop("TreeStreet", CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(turn), 0), d, scale)
		box(CFrame.new(x, 4, z), Vector3.new(1.6, 8, 1.6), d, "Trunk")
	end
	-- Lamps lean over the road from both sidewalks.
	for i = 0, 4 do
		for _, sx in { -1, 1 } do
			local x = sx * (38 + i * 42)
			for _, s in { { -21.6, 180 }, { 21.6, 0 } } do
				local lamp = mesh("StreetLamp", yaw(x, s[1], s[2]), d)
				lamp.CastShadow = false
				local glow = mesh("StreetLamp_Glow", yaw(x, s[1], s[2]), d, Color3.fromRGB(255, 232, 170))
				glow.Material = Enum.Material.Neon
			end
		end
	end
	for _, s in { { 17.5, -21.5, 180 }, { -17.5, 21.5, 0 } } do
		mesh("TrafficSignal", yaw(s[1], s[2], s[3]), d)
	end
	-- Shop side: planters, café tables, benches.
	for _, x in { 29.5, 72, 96, 122 } do
		prop("Planter", yaw(x, -22.6, 0), d)
	end
	for _, x in { 36, 54 } do
		prop("CafeSet", yaw(x, -26.6, 25), d)
	end
	for _, x in { 63.5, 108 } do
		prop("Bench", yaw(x, -23.2, 0), d)
	end
	for _, p in { { 58.5, -22.3 }, { -21, -22.3 }, { 31, 22.5 }, { -40, 22.5 } } do
		prop("LitterBin", yaw(p[1], p[2], 0), d)
	end
	for _, p in { { 23.5, -34 }, { -31, -22.2 }, { 68, 22.3 } } do
		prop("Hydrant", yaw(p[1], p[2], 0), d)
	end
	for i, x in { 45, 84, 110, 140, -34, -70, -104, -140 } do
		tree(x, if x > 0 then -23.4 else 24, 0.92 + (i % 3) * 0.06, i * 67)
		tree(x + 6, 24, 0.95 + (i % 2) * 0.1, i * 41)
	end
	-- Family house: picket fence, hedges, topiary.
	local hx = -50
	for i = 0, 6 do
		local x = hx + 24 - i * 8
		if math.abs(x - (hx + 1.5)) > 7 and x > hx - 21 then
			prop("PicketFence", CFrame.new(x, 0, -33.4), d)
		end
	end
	prop("MailboxHouse", CFrame.new(hx + 7, 0, -31.2) * CFrame.Angles(0, math.pi, 0), d)
	for _, h in { { 12.5, -46 }, { 21, -46 }, { -13.5, -46.2 }, { 23.5, -58 }, { 23.5, -67 } } do
		prop("Hedge", CFrame.new(hx + h[1], 0, h[2]) * CFrame.Angles(0, if h[2] < -50 then math.pi / 2 else 0, 0), d)
	end
	for _, x in { 8.6, -5.6 } do
		prop("Topiary", CFrame.new(hx + x, 0, -39.6), d, 0.9)
	end
	tree(hx + 17, -39.5, 0.95, hx)
	tree(hx - 14.5, -39, 0.82, hx + 100)
	tree(hx + 8, -92, 1.35, 20)
	tree(hx - 16, -96, 1.5, 200)
	slab("Path", hx - 1.5, hx + 4.5, -39, -32, TOP, C.drive, d)
	slab("Driveway", hx - 35, hx - 21, -52, -32, TOP, C.drive, d)
	-- Cottage: low stone wall, one big shade tree, flower beds, hedge down the side.
	hx = -114
	for _, w in { { 3, 24 }, { -19, -6 } } do
		local wall = slab("GardenWall", hx + w[1], hx + w[2], -34.2, -33, 1.9, rgb(150, 156, 176), d)
		wall.Size += Vector3.new(0, 1, 0)
		slab("WallCap", hx + w[1] - 0.2, hx + w[2] + 0.2, -34.5, -32.7, 2.2, C.curb, d).Size -= Vector3.new(0, 0.6, 0)
	end
	prop("MailboxHouse", CFrame.new(hx - 7.5, 0, -31.2) * CFrame.Angles(0, math.pi, 0), d)
	prop("Planter", CFrame.new(hx + 10, 0, -36.5) * CFrame.Angles(0, math.pi, 0), d, 0.9)
	prop("Planter", CFrame.new(hx - 12, 0, -36.5) * CFrame.Angles(0, math.pi, 0), d, 0.9)
	prop("Bench", CFrame.new(hx + 19, 0, -40) * CFrame.Angles(0, math.rad(200), 0), d)
	for i = 0, 3 do
		prop("Hedge", CFrame.new(hx + 25, 0, -42 - i * 9) * CFrame.Angles(0, math.pi / 2, 0), d)
	end
	tree(hx - 13, -41.5, 1.15, 130)
	tree(hx + 14, -90, 1.6, 60)
	tree(hx - 8, -94, 1.3, 10)
	slab("Path", hx - 4.5, hx + 1.5, -44.6, -32, TOP, C.drive, d)
	slab("Driveway", hx - 35, hx - 20.5, -73, -32, TOP, C.drive, d)
	for i = 0, 11 do -- greenery behind everything closes the view
		tree(-26 - i * 14, -112 - (i % 3) * 8, 1.4 + (i % 3) * 0.15, i * 50)
	end
end

local function lighting()
	pcall(function()
		(Lighting :: any).LightingStyle = Enum.LightingStyle.Realistic;
		(Lighting :: any).PrioritizeLightingQuality = true
	end)
	for _, child in Lighting:GetChildren() do
		child:Destroy()
	end
	Lighting.ClockTime = 13.6
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.3
	Lighting.Ambient = rgb(104, 98, 116)
	Lighting.OutdoorAmbient = rgb(126, 128, 160)
	Lighting.ColorShift_Top = rgb(255, 226, 178)
	Lighting.ColorShift_Bottom = rgb(120, 120, 170)
	Lighting.EnvironmentDiffuseScale = 0.45
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.ExposureCompensation = 0
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.35
	local function add(class: string, values: { [string]: any }, parent: Instance)
		local object = Instance.new(class) :: any
		for key, value in values do
			object[key] = value
		end
		object.Parent = parent
	end
	add("Sky", {
		SkyboxFt = SKY.sideA,
		SkyboxBk = SKY.sideA,
		SkyboxLf = SKY.sideB,
		SkyboxRt = SKY.sideB,
		SkyboxUp = SKY.up,
		SkyboxDn = SKY.down,
		SunAngularSize = 14,
	}, Lighting)
	add("Atmosphere", {
		Density = 0.22,
		Offset = 0.1,
		Color = rgb(214, 232, 255),
		Decay = rgb(140, 160, 210),
		Glare = 0.1,
		Haze = 0.8,
	}, Lighting)
	add("BloomEffect", { Intensity = 0.35, Size = 28, Threshold = 1.6 }, Lighting)
	add("SunRaysEffect", { Intensity = 0.04, Spread = 0.7 }, Lighting)
	add(
		"ColorCorrectionEffect",
		{ Saturation = 0.16, Contrast = 0.05, Brightness = 0.02, TintColor = rgb(255, 250, 242) },
		Lighting
	)
	Workspace.Terrain:ClearAllChildren() -- clouds are painted on the sky: cheaper and in style
end

return function(plans: { [string]: { { number } } }, designs: { [string]: Building }): string
	local folder = ServerStorage:FindFirstChild("M7Library") or Instance.new("Folder")
	folder.Name = "M7Library"
	folder.Parent = ServerStorage
	loadLibrary(folder)
	local old = Workspace:FindFirstChild("LookTest")
	if old then
		old:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "LookTest"
	root.Parent = Workspace
	lighting()
	streets()
	local back = CFrame.Angles(0, math.pi, 0)
	-- Houses face the main street (+Z), so their frames are turned round.
	house("House", CFrame.new(-50, 0, -64) * back, rgb(118, 196, 245), rgb(232, 98, 78), plans.House)
	house("Cottage", CFrame.new(-114, 0, -64) * back, rgb(250, 208, 120), rgb(84, 142, 128), plans.Cottage)
	blocks(designs)
	for _, h in
		{
			{ 0, -420, 150 },
			{ -190, -400, 170 },
			{ 200, -430, 180 },
			{ -430, -120, 170 },
			{ -440, 90, 150 },
			{ 450, -90, 180 },
			{ 440, 110, 160 },
			{ 0, 430, 170 },
		}
	do
		local hill = box(CFrame.new(h[1], -h[3] * 0.72, h[2]), Vector3.one * h[3] * 2, root, "Hill")
		hill.Shape = Enum.PartType.Ball
		hill.Transparency = 0
		hill.Color = rgb(134, 206, 104)
		hill.Material = Enum.Material.SmoothPlastic
	end
	local west, east = CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, -math.pi / 2, 0)
	vehicle("Truck", CFrame.new(-54, TOP, -15.5) * west, rgb(38, 110, 225), true)
	for i, box_ in
		{ { "BoxLarge", -1.6, 4 }, { "BoxLarge", 1.7, 5 }, { "BoxMedium", -1.4, 7.2 }, { "BoxMedium", 1.6, 1.4 } }
	do
		prop(
			box_[1] :: string,
			CFrame.new(-54, TOP + 2.1, -15.5)
				* west
				* CFrame.new(box_[2] :: number, 0, box_[3] :: number)
				* CFrame.Angles(0, i * 0.06, 0),
			root
		)
	end
	local cars: { { any } } = {
		{ 66, -6, west, rgb(255, 196, 50) },
		{ -48, 6, east, rgb(232, 62, 56) },
		{ 46, 6, east, rgb(70, 180, 225) },
		{ 104, -6, west, rgb(110, 200, 120) },
		{ 55, -16, west, rgb(245, 240, 230) },
		{ 97, -16, west, rgb(240, 110, 60) },
		{ -96, 6, east, rgb(120, 110, 220) },
		{ 76, 16, east, rgb(60, 130, 230) },
		{ -76, 16, east, rgb(250, 140, 170) },
		{ -110, -6, west, rgb(250, 250, 250) },
		{ -78, -42, back, rgb(80, 190, 170) },
		{ -141, -63, back, rgb(245, 240, 230) },
	}
	for _, c in cars do
		vehicle("Sedan", CFrame.new(c[1], TOP, c[2]) * c[3], c[4])
	end
	vehicle("Sedan", CFrame.new(-6, TOP, 48), rgb(44, 90, 130)).Name = "TurningCar"
	dressing()
	people()
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored, spawn.CanCollide, spawn.CanQuery, spawn.Transparency = true, false, false, 1
	spawn.Size, spawn.CFrame = Vector3.new(6, 1, 6), CFrame.new(-28, 0.5, -28) * east
	spawn.Duration = 0
	spawn.Parent = root
	local parts = 0
	local placed: { [string]: boolean } = {}
	for _, p in root:GetDescendants() do
		-- Every house and building is its own design; a new colour does not count.
		local design = p:GetAttribute("Design") :: string?
		if design then
			assert(not placed[design], design .. " is placed twice")
			placed[design] = true
		end
		if p:IsA("BasePart") then
			parts += 1
		end
	end
	return `parts {parts}`
end
