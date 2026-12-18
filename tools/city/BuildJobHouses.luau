--!strict
-- Moving Empire: builds the walk-in job houses (accessible interiors) as properties in
-- Workspace.District.Properties, using the contract the server reads (World/District.luau):
--   <Model> @DisplayName, Zone (Part), BoxSpots (Folder: Spot1..SpotN, bottom face = floor).
-- Run in Studio (Edit) with execute_luau. Idempotent: rebuilds only the houses listed in HOUSES
-- (shell, rooms, lights, spots). Furniture is placed separately by FurnishInteriors.luau into
-- each house's Interior folder, which this script keeps if it already exists.
--
-- Local frame of a house: origin = centre of the front wall at ground level, front faces local -Z,
-- the house extends to local +Z. World = CFrame.new(pos) * CFrame.Angles(0, yaw, 0).

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Workspace = game:GetService("Workspace")

local FLOOR_TOP = 0.3 -- structural slab top
local FINISH_TOP = 0.32 -- floor finish top (items rest here)
local WALL_H = 12
local WALL_T = 1
local INNER_T = 0.6

type Opening = { lo: number, hi: number, bottom: number, top: number, glass: boolean? }
type Room = { name: string, x1: number, x2: number, z1: number, z2: number, floor: Color3, material: Enum.Material }
type HouseSpec = {
	name: string,
	displayName: string,
	pos: Vector3,
	yaw: number,
	width: number,
	depth: number,
	wallColor: Color3,
	trimColor: Color3,
	roofColor: Color3,
	doorColor: Color3,
	roofRise: number,
	walls: { { any } },
	rooms: { Room },
	spots: { Vector3 },
	-- Parts of the existing model carried over unchanged (the starter houses keep their Zone and
	-- Driveway, so truck parking and reservations stay exactly as before).
	keep: { string }?,
}

local C = {
	white = Color3.fromRGB(240, 240, 236),
	glass = Color3.fromRGB(165, 205, 225),
	concrete = Color3.fromRGB(175, 172, 165),
	woodLight = Color3.fromRGB(196, 160, 112),
	woodWarm = Color3.fromRGB(165, 118, 78),
	tile = Color3.fromRGB(220, 222, 226),
	tileBlue = Color3.fromRGB(190, 214, 226),
	carpetSage = Color3.fromRGB(150, 170, 140),
	carpetRose = Color3.fromRGB(196, 150, 150),
	innerWall = Color3.fromRGB(236, 230, 218),
	lamp = Color3.fromRGB(255, 244, 214),
}

-- Window: sill 3.5, head 8.5 (relative to the floor). High window (bathrooms): 6 .. 8.5.
local function win(lo: number, hi: number): Opening
	return { lo = lo, hi = hi, bottom = 3.5, top = 8.5, glass = true }
end
local function highWin(lo: number, hi: number): Opening
	return { lo = lo, hi = hi, bottom = 6, top = 8.5, glass = true }
end
local function door(lo: number, hi: number, top: number?): Opening
	return { lo = lo, hi = hi, bottom = 0, top = top or 8.5 }
end

-- Wall specs: { "x" | "z", at, from, to, thickness, openings, kind }
--   "x": wall runs along local X at z = at;  "z": wall runs along local Z at x = at.
local HOUSES: { HouseSpec } = {
	{
		name = "House_05",
		displayName = "Willow Cottage",
		pos = Vector3.new(-246, 0, -150),
		yaw = math.rad(90), -- front faces world -X (toward the avenue at x = -280)
		width = 32,
		depth = 26,
		wallColor = Color3.fromRGB(196, 214, 196),
		trimColor = C.white,
		roofColor = Color3.fromRGB(176, 92, 64),
		doorColor = Color3.fromRGB(40, 110, 150),
		roofRise = 7,
		walls = {
			-- exterior
			{ "x", 0, -16, 16, WALL_T, { win(-13, -7), door(-3, 3), win(7, 12) }, "ext" },
			{ "x", 26, -16, 16, WALL_T, { win(-12, -7), highWin(8, 11) }, "ext" },
			{ "z", -16, 0, 26, WALL_T, { win(4, 10), win(17, 23) }, "ext" },
			{ "z", 16, 0, 26, WALL_T, { win(4, 10), highWin(19, 22) }, "ext" },
			-- interior: hallway x -3..3 from z 14 to 26; living room open to the entry
			{ "z", -3, 14, 26, INNER_T, { door(18, 23) }, "int" },
			{ "z", 3, 0, 15, INNER_T, { door(2, 11, 9.5) }, "int" }, -- kitchen archway
			{ "z", 3, 15, 26, INNER_T, { door(18, 22.5) }, "int" },
			{ "x", 14, -16, -3, INNER_T, {}, "int" }, -- living | bedroom
			{ "x", 15, 3, 16, INNER_T, {}, "int" }, -- kitchen | bathroom
		},
		rooms = {
			{
				name = "LivingRoom",
				x1 = -16,
				x2 = 3,
				z1 = 0,
				z2 = 14,
				floor = C.woodLight,
				material = Enum.Material.WoodPlanks,
			},
			{
				name = "Hallway",
				x1 = -3,
				x2 = 3,
				z1 = 14,
				z2 = 26,
				floor = C.woodLight,
				material = Enum.Material.WoodPlanks,
			},
			{ name = "Kitchen", x1 = 3, x2 = 16, z1 = 0, z2 = 15, floor = C.tile, material = Enum.Material.Marble },
			{
				name = "Bedroom",
				x1 = -16,
				x2 = -3,
				z1 = 14,
				z2 = 26,
				floor = C.carpetSage,
				material = Enum.Material.Fabric,
			},
			{
				name = "Bathroom",
				x1 = 3,
				x2 = 16,
				z1 = 15,
				z2 = 26,
				floor = C.tileBlue,
				material = Enum.Material.Marble,
			},
		},
		-- Box spots (local x, z): two in the living room, one at the foot of the bed. They sit on
		-- floor that FurnishInteriors.luau keeps clear.
		spots = { Vector3.new(-5.5, 0, 4), Vector3.new(-5.5, 0, 8.5), Vector3.new(-9.5, 0, 24) },
	},
	{
		name = "House_06",
		displayName = "Aspen House",
		pos = Vector3.new(-246, 0, -70),
		yaw = math.rad(90),
		width = 40,
		depth = 32,
		wallColor = Color3.fromRGB(236, 224, 196),
		trimColor = C.white,
		roofColor = Color3.fromRGB(72, 92, 122),
		doorColor = Color3.fromRGB(196, 72, 60),
		roofRise = 8,
		walls = {
			{ "x", 0, -20, 20, WALL_T, { win(-17, -11), win(-9, -6), door(-3, 3), win(7, 11), win(13, 18) }, "ext" },
			{ "x", 32, -20, 20, WALL_T, { win(-16, -9), win(10, 17) }, "ext" },
			{ "z", -20, 0, 32, WALL_T, { win(4, 12), win(20, 28) }, "ext" },
			{ "z", 20, 0, 32, WALL_T, { win(5, 11), highWin(17.5, 21), win(25, 30) }, "ext" },
			-- hallway x -4..4 runs from the entry to the back
			{ "z", -4, 16, 32, INNER_T, { door(20, 25) }, "int" },
			{ "z", 4, 0, 16, INNER_T, { door(2, 13, 9.5) }, "int" }, -- kitchen/dining archway
			{ "z", 4, 16, 32, INNER_T, { door(17.5, 21.5), door(25, 30) }, "int" },
			{ "x", 16, -20, -4, INNER_T, {}, "int" }, -- living | bedroom 1
			{ "x", 16, 4, 20, INNER_T, {}, "int" }, -- kitchen | bathroom
			{ "x", 23, 4, 20, INNER_T, {}, "int" }, -- bathroom | bedroom 2
		},
		rooms = {
			{
				name = "LivingRoom",
				x1 = -20,
				x2 = 4,
				z1 = 0,
				z2 = 16,
				floor = C.woodWarm,
				material = Enum.Material.WoodPlanks,
			},
			{
				name = "Hallway",
				x1 = -4,
				x2 = 4,
				z1 = 16,
				z2 = 32,
				floor = C.woodWarm,
				material = Enum.Material.WoodPlanks,
			},
			{ name = "Kitchen", x1 = 4, x2 = 20, z1 = 0, z2 = 16, floor = C.tile, material = Enum.Material.Marble },
			{
				name = "Bedroom",
				x1 = -20,
				x2 = -4,
				z1 = 16,
				z2 = 32,
				floor = C.carpetRose,
				material = Enum.Material.Fabric,
			},
			{
				name = "Bathroom",
				x1 = 4,
				x2 = 20,
				z1 = 16,
				z2 = 23,
				floor = C.tileBlue,
				material = Enum.Material.Marble,
			},
			{
				name = "Bedroom2",
				x1 = 4,
				x2 = 20,
				z1 = 23,
				z2 = 32,
				floor = C.carpetSage,
				material = Enum.Material.Fabric,
			},
		},
		spots = { Vector3.new(-6.5, 0, 4), Vector3.new(-17.5, 0, 28.5), Vector3.new(10.5, 0, 25) },
	},
}

local function makePart(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CFrame = cf
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function buildHouse(spec: HouseSpec, properties: Instance)
	local origin = CFrame.new(spec.pos) * CFrame.Angles(0, spec.yaw, 0)
	local function at(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end

	local existing = properties:FindFirstChild(spec.name)
	local keptInterior: Instance? = nil
	local kept: { [string]: BasePart } = {}
	if existing then
		for _, keepName in spec.keep or {} do
			local part = existing:FindFirstChild(keepName)
			if part and part:IsA("BasePart") then
				part.Parent = nil
				kept[keepName] = part
			end
		end
		local interior = existing:FindFirstChild("Interior")
		if interior then
			interior.Parent = nil
			keptInterior = interior
		end
		existing:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = spec.name
	model:SetAttribute("DisplayName", spec.displayName)
	model:SetAttribute("HasInterior", true)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model
	local rooms = Instance.new("Folder")
	rooms.Name = "Rooms"
	rooms.Parent = model

	local W, D = spec.width, spec.depth

	-- Slab, lawn, walkway, porch
	makePart(
		shell,
		"Foundation",
		at(0, FLOOR_TOP / 2 - 0.15, D / 2),
		Vector3.new(W + 1, FLOOR_TOP + 0.3, D + 1),
		C.concrete,
		Enum.Material.Concrete
	)
	makePart(
		shell,
		"Lawn",
		at(0, 0.035, D / 2 - 4),
		Vector3.new(W + 16, 0.07, D + 26),
		Color3.fromRGB(120, 178, 84),
		Enum.Material.Grass
	).CanCollide =
		false
	makePart(shell, "Walkway", at(0, 0.09, -7.25), Vector3.new(5, 0.06, 13.5), C.concrete, Enum.Material.Concrete).CanCollide =
		false
	makePart(shell, "PorchStep", at(0, 0.2, -1.25), Vector3.new(8, 0.4, 2.5), C.concrete, Enum.Material.Concrete)

	-- Walls
	for i, w in spec.walls do
		local axis, along, from, to, thick, openings, kind = w[1], w[2], w[3], w[4], w[5], w[6], w[7]
		local color = if kind == "ext" then spec.wallColor else C.innerWall
		local folder = shell
		local base = FLOOR_TOP
		local function piece(
			name: string,
			a: number,
			b: number,
			y1: number,
			y2: number,
			col: Color3,
			mat: Enum.Material?
		)
			if b - a < 0.05 or y2 - y1 < 0.05 then
				return nil
			end
			local mid, len = (a + b) / 2, b - a
			local cf, size
			if axis == "x" then
				cf = at(mid, base + (y1 + y2) / 2, along)
				size = Vector3.new(len, y2 - y1, thick)
			else
				cf = at(along, base + (y1 + y2) / 2, mid)
				size = Vector3.new(thick, y2 - y1, len)
			end
			return makePart(folder, name, cf, size, col, mat)
		end
		table.sort(openings, function(a, b)
			return a.lo < b.lo
		end)
		local cursor = from
		for j, o in openings do
			piece(`Wall{i}_{j}`, cursor, o.lo, 0, WALL_H, color)
			piece(`Wall{i}_{j}_Below`, o.lo, o.hi, 0, o.bottom, color)
			piece(`Wall{i}_{j}_Above`, o.lo, o.hi, o.top, WALL_H, color)
			if o.glass then
				local g = piece(`Window{i}_{j}`, o.lo, o.hi, o.bottom, o.top, C.glass, Enum.Material.Glass)
				if g then
					g.Transparency = 0.45
					g.Size = if axis == "x"
						then Vector3.new(g.Size.X, g.Size.Y, 0.2)
						else Vector3.new(0.2, g.Size.Y, g.Size.Z)
					g.CastShadow = false
				end
				-- sill (sticks out a little on both sides)
				local sill = piece(`Sill{i}_{j}`, o.lo - 0.3, o.hi + 0.3, o.bottom - 0.25, o.bottom, spec.trimColor)
				if sill then
					sill.Size = if axis == "x"
						then Vector3.new(sill.Size.X, sill.Size.Y, thick + 0.4)
						else Vector3.new(thick + 0.4, sill.Size.Y, sill.Size.Z)
				end
			elseif kind == "ext" then
				-- exterior door: frame trim and the door leaf standing open against the inside wall
				piece(`DoorHead{i}_{j}`, o.lo - 0.4, o.hi + 0.4, o.top, o.top + 0.4, spec.trimColor)
			end
			cursor = o.hi
		end
		piece(`Wall{i}_End`, cursor, to, 0, WALL_H, color)
	end

	-- Front door leaf, swung open (hinged on the left jamb, inside)
	local leaf = makePart(
		shell,
		"FrontDoor",
		at(-3.2, FLOOR_TOP + 4.25, 3),
		Vector3.new(0.3, 8.5, 6),
		spec.doorColor,
		Enum.Material.Wood
	)
	leaf.CanCollide = false
	makePart(
		shell,
		"DoorKnob",
		at(-3.5, FLOOR_TOP + 4, 5.4),
		Vector3.new(0.3, 0.4, 0.4),
		Color3.fromRGB(212, 180, 90),
		Enum.Material.Metal
	).CanCollide =
		false

	-- Ceiling and gable roof (ridge parallel to the front)
	local top = FLOOR_TOP + WALL_H
	makePart(shell, "Ceiling", at(0, top + 0.2, D / 2), Vector3.new(W, 0.4, D), C.innerWall)
	local rise = spec.roofRise
	local half = D / 2 + 1.5
	local front = makePart(
		shell,
		"RoofFront",
		at(0, top + 0.4 + rise / 2, -1.5 + half / 2),
		Vector3.new(W + 3, rise, half),
		spec.roofColor,
		Enum.Material.Slate
	)
	local wedgeF = Instance.new("WedgePart")
	wedgeF.Name = "RoofFront"
	wedgeF.Anchored = true
	wedgeF.Size = front.Size
	wedgeF.CFrame = front.CFrame
	wedgeF.Color = spec.roofColor
	wedgeF.Material = Enum.Material.Slate
	wedgeF.Parent = shell
	front:Destroy()
	local wedgeB = wedgeF:Clone()
	wedgeB.Name = "RoofBack"
	wedgeB.CFrame = at(0, top + 0.4 + rise / 2, D + 1.5 - half / 2) * CFrame.Angles(0, math.pi, 0)
	wedgeB.Parent = shell
	makePart(shell, "Fascia", at(0, top + 0.3, D / 2), Vector3.new(W + 3, 0.6, D + 3), spec.trimColor)
	makePart(
		shell,
		"Chimney",
		at(W / 2 - 5, top + rise * 0.6, D * 0.7),
		Vector3.new(2.5, rise * 1.1, 2.5),
		Color3.fromRGB(150, 84, 66),
		Enum.Material.Brick
	)

	-- Rooms: floor finish and a ceiling light each
	for _, r in spec.rooms do
		local room = Instance.new("Folder")
		room.Name = r.name
		room.Parent = rooms
		local cx, cz = (r.x1 + r.x2) / 2, (r.z1 + r.z2) / 2
		local fl = makePart(
			room,
			"Floor",
			at(cx, FINISH_TOP - 0.01, cz),
			Vector3.new(r.x2 - r.x1, 0.02, r.z2 - r.z1),
			r.floor,
			r.material
		)
		fl.CanCollide = false
		local lamp = makePart(
			room,
			"CeilingLight",
			at(cx, top - 0.1, cz),
			Vector3.new(2.4, 0.2, 2.4),
			C.lamp,
			Enum.Material.Neon
		)
		lamp.Shape = Enum.PartType.Cylinder
		lamp.Size = Vector3.new(0.2, 2.4, 2.4)
		lamp.CFrame = at(cx, top - 0.1, cz) * CFrame.Angles(0, 0, math.rad(90))
		lamp.CanCollide = false
		lamp.CastShadow = false
		local light = Instance.new("PointLight")
		light.Range = math.clamp(math.max(r.x2 - r.x1, r.z2 - r.z1) + 2, 12, 16)
		light.Brightness = 1.4
		light.Color = C.lamp
		-- Shadowed and short-ranged so the light stays inside the walls instead of lighting the lawn.
		light.Shadows = true
		light.Parent = lamp
	end

	-- Contract parts
	for _, part in kept do
		part.Parent = model
	end
	local zone = kept.Zone
	if zone == nil then
		zone = makePart(model, "Zone", at(0, 8, (D + 2 - 40) / 2), Vector3.new(W + 20, 16, D + 42), C.white)
		zone.Transparency = 1
		zone.CanCollide = false
		zone.CanQuery = false
	end
	local spots = Instance.new("Folder")
	spots.Name = "BoxSpots"
	spots.Parent = model
	for i, s in spec.spots do
		local spot = makePart(spots, `Spot{i}`, at(s.X, FINISH_TOP + 0.1, s.Z), Vector3.new(2, 0.2, 2), C.white)
		spot.Transparency = 1
		spot.CanCollide = false
		spot.CanQuery = false
	end

	-- Street sign at the walkway
	local post = makePart(shell, "SignPost", at(4.5, 1.25, -12), Vector3.new(0.4, 2.5, 0.4), C.white)
	post.CanCollide = false
	local sign = makePart(shell, "Sign", at(4.5, 3, -12), Vector3.new(8, 2, 0.3), C.white)
	sign.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = spec.displayName
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(40, 60, 90)
	label.Parent = gui

	local interior = keptInterior or Instance.new("Folder")
	interior.Name = "Interior"
	interior.Parent = model

	model.PrimaryPart = zone
	model.Parent = properties
end

-- The four starter houses (M5): walk-in versions of the original box houses, on the same lots
-- with the same Zone and Driveway. 22 x 24: a living room at the front (the box spots, clear of
-- the doorway), a bedroom and a kitchen behind it. Furnished by FurnishInteriors.luau.
local function starterHouse(
	name: string,
	displayName: string,
	pos: Vector3,
	yaw: number,
	wallColor: Color3,
	roofColor: Color3,
	doorColor: Color3
): HouseSpec
	return {
		name = name,
		displayName = displayName,
		pos = pos,
		yaw = yaw,
		width = 22,
		depth = 24,
		wallColor = wallColor,
		trimColor = C.white,
		roofColor = roofColor,
		doorColor = doorColor,
		roofRise = 6,
		walls = {
			{ "x", 0, -11, 11, WALL_T, { win(-9, -5), door(-3, 3), win(5, 9) }, "ext" },
			{ "x", 24, -11, 11, WALL_T, { win(-8, -4), win(4, 7) }, "ext" },
			{ "z", -11, 0, 24, WALL_T, { win(3, 9), win(16, 21) }, "ext" },
			{ "z", 11, 0, 24, WALL_T, { win(3, 9), highWin(19, 22) }, "ext" },
			{ "x", 13, -11, 11, INNER_T, { door(-2, 1.5), door(6, 9.5) }, "int" },
			{ "z", 2, 13, 24, INNER_T, {}, "int" },
		},
		rooms = {
			{
				name = "LivingRoom",
				x1 = -11,
				x2 = 11,
				z1 = 0,
				z2 = 13,
				floor = C.woodLight,
				material = Enum.Material.WoodPlanks,
			},
			{
				name = "Bedroom",
				x1 = -11,
				x2 = 2,
				z1 = 13,
				z2 = 24,
				floor = C.carpetRose,
				material = Enum.Material.Fabric,
			},
			{ name = "Kitchen", x1 = 2, x2 = 11, z1 = 13, z2 = 24, floor = C.tile, material = Enum.Material.Marble },
		},
		spots = { Vector3.new(6, 0, 4), Vector3.new(6, 0, 8), Vector3.new(9.3, 0, 6) },
		keep = { "Zone", "Driveway" },
	}
end

-- Fronts face the street between the two rows (x = 0): yaw -90 faces world +X, 90 faces -X.
local WEST, EAST = math.rad(-90), math.rad(90)
table.insert(
	HOUSES,
	starterHouse(
		"House_01",
		"Maple House",
		Vector3.new(-58, 0, -110),
		WEST,
		Color3.fromRGB(244, 226, 170),
		Color3.fromRGB(150, 60, 50),
		Color3.fromRGB(40, 110, 150)
	)
)
table.insert(
	HOUSES,
	starterHouse(
		"House_02",
		"Birch House",
		Vector3.new(58, 0, -110),
		EAST,
		Color3.fromRGB(190, 214, 235),
		Color3.fromRGB(95, 120, 150),
		Color3.fromRGB(200, 70, 60)
	)
)
table.insert(
	HOUSES,
	starterHouse(
		"House_03",
		"Cedar House",
		Vector3.new(-58, 0, -170),
		WEST,
		Color3.fromRGB(200, 222, 190),
		Color3.fromRGB(120, 85, 60),
		Color3.fromRGB(230, 170, 60)
	)
)
table.insert(
	HOUSES,
	starterHouse(
		"House_04",
		"Elm House",
		Vector3.new(58, 0, -170),
		EAST,
		Color3.fromRGB(242, 204, 186),
		Color3.fromRGB(80, 110, 75),
		Color3.fromRGB(60, 90, 140)
	)
)

local properties = Workspace.District.Properties
for _, spec in HOUSES do
	buildHouse(spec, properties)
end
ChangeHistoryService:SetWaypoint("Build job houses")
return `built {#HOUSES} houses`
