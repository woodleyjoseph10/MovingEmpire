--!strict
-- The neighbourhood park inside Park Loop and the hills that close off the map (called by DressCity.luau, which keeps
-- trees, hedges and lights out of the rectangles this adds). Meshes: assets/blender/city/park.py.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BuildHome = require(script.Parent.BuildHome)
local CityLook = require(script.Parent.CityLook)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)

type Rect = { x0: number, z0: number, x1: number, z1: number }

local rgb = Color3.fromRGB
local PATH, PLAY = CityLook.GROUND.path, CityLook.GROUND.play
local HOME_VIEW = Vector3.new(0, 0, -380) -- the plaza with the gazebo

-- What stops you: x, z, width, height, depth, all from the ground up, in the piece's own frame.
local SOLID: { [string]: { { number } } } = {
	Seesaw = { { 0, 0, 1.8, 2.6, 2.6 } },
	SpringDuck = { { 0, 0, 1.8, 5, 3 } },
	PicnicTable = { { 0, 0, 7.6, 1.9, 7.4 }, { 0, 0, 7.6, 3.1, 3.4 } },
	FlowerBed = { { 0, 0, 7.6, 0.8, 7.6 } },
	ParkArch = { { -8.4, 0, 3, 12, 3 }, { 8.4, 0, 3, 12, 3 } },
	Swings = { { -8.3, 0, 0.8, 10, 6 }, { 8.3, 0, 0.8, 10, 6 } },
}
-- Name, x, z, turn in degrees (0 faces north).
local PIECES: { { any } } = {
	{ "Gazebo", 0, -380, 0 },
	{ "ParkArch", 0, -318, 0 },
	{ "Pond", -50, -414, 180 },
	{ "PlayTower", 47, -424, 0 },
	{ "Swings", 68, -401, 0 },
	{ "Seesaw", 47, -400, 0 },
	{ "Roundabout", 30, -402, 0 },
	{ "Sandbox", 74, -420, 20 },
	{ "SpringDuck", 24, -414, 150 },
	{ "SpringDuck", 24, -422, 200 },
	{ "PicnicTable", -32, -345, 15 },
	{ "PicnicTable", -54, -334, -25 },
	{ "PicnicTable", -68, -354, 60 },
	{ "FlowerBed", -14, -332, 0 },
	{ "FlowerBed", 14, -332, 40 },
	{ "FlowerBed", -14, -434, 80 },
	{ "FlowerBed", 14, -434, 20 },
}
-- Shade on the open lawn: x, z, scale.
local TREES: { { number } } = { { 44, -346, 1.1 }, { 64, -336, 0.95 }, { 82, -354, 1.15 }, { 58, -362, 0.9 } }
-- Benches and lamps look at the point in the last two columns.
local SEATS: { { any } } = {
	{ "Bench", 13.5, -366.5, 0, -380 },
	{ "Bench", -13.5, -366.5, 0, -380 },
	{ "Bench", 13.5, -393.5, 0, -380 },
	{ "Bench", -13.5, -393.5, 0, -380 },
	{ "Bench", -38, -388, -38, -414 },
	{ "Bench", -62, -388, -62, -414 },
	{ "Bench", 38, -388, 38, -414 },
	{ "Bench", 60, -388, 60, -414 },
	{ "LitterBin", -50, -387, -50, -414 },
	{ "LitterBin", 49, -387, 49, -414 },
	{ "Lantern", 6.4, -346, 0, -346 },
	{ "Lantern", -6.4, -412, 0, -412 },
	{ "Lantern", 28, -374, 28, -380 },
	{ "Lantern", -28, -374, -28, -380 },
	{ "Lantern", 78, -374, 78, -380 },
	{ "Lantern", -78, -374, -78, -380 },
}
-- The line the hills stand on, round the map: 65 studs beyond it their foot is reached. No street comes closer.
-- Open to the south, where the river is.
local RIDGE: { Vector2 } = {
	Vector2.new(-150, 1100),
	Vector2.new(-150, 650),
	Vector2.new(-945, 650),
	Vector2.new(-945, -670),
	Vector2.new(-400, -690),
	Vector2.new(-380, -1030),
	Vector2.new(290, -1030),
	Vector2.new(290, -750),
	Vector2.new(620, -640),
	Vector2.new(890, -400),
	Vector2.new(890, 420),
	Vector2.new(710, 650),
	Vector2.new(710, 1100),
}
local HILL_STEP = 235
-- The far side of the river.
local WATER: CityLook.Surface = { material = Enum.Material.SmoothPlastic, color = rgb(100, 169, 226) }
-- One pale colour each, as if seen through haze.
local SKYLINE: { { any } } = {
	{ "SkylineA", -30, rgb(144, 189, 225) },
	{ "SkylineB", 170, rgb(153, 196, 228) },
	{ "SkylineC", 370, rgb(139, 186, 223) },
	{ "SkylineA", 570, rgb(150, 192, 226) },
}

-- Low mountains right behind the hills, so the land never just ends: design, x and z of the crest, the way they face,
-- height, haze.
local RANGES: { { any } } = {
	{ "RangeA", -1085, -330, Vector3.new(1, 0, 0), 0.5, rgb(139, 187, 147) },
	{ "RangeB", -1085, 420, Vector3.new(1, 0, 0), 0.6, rgb(150, 193, 162) },
	{ "RangeA", -590, 800, Vector3.new(0, 0, -1), 0.4, rgb(133, 181, 141) },
	{ "RangeB", -770, -850, Vector3.new(0, 0, 1), 0.58, rgb(143, 189, 154) },
	{ "RangeA", -20, -1180, Vector3.new(0, 0, 1), 0.54, rgb(154, 195, 170) },
	{ "RangeB", 680, -850, Vector3.new(-0.45, 0, 1), 0.6, rgb(140, 187, 151) },
	{ "RangeA", 1050, -60, Vector3.new(-1, 0, 0), 0.48, rgb(148, 191, 162) },
	{ "RangeB", 890, 800, Vector3.new(-1, 0, 0), 0.5, rgb(138, 185, 146) },
}

local DressPark = {}

local function flat(
	parent: Instance,
	x: number,
	z: number,
	w: number,
	d: number,
	top: number,
	look: CityLook.Surface
): Part
	local slab = BuildHome.block(parent, "Path", CFrame.new(x, top - 0.05, z), Vector3.new(w, 0.1, d), look.color)
	slab.Material = look.material
	return slab
end

local function disc(parent: Instance, name: string, at: Vector3, radius: number, high: number, color: Color3?)
	local turned = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local round = BuildHome.block(parent, name, turned, Vector3.new(high, radius * 2, radius * 2), color)
	round.Shape, round.Material = Enum.PartType.Cylinder, PATH.material
end

-- An invisible slope from one point to another, for the slide and the steps.
local function ramp(parent: Instance, frame: CFrame, from: Vector3, to: Vector3, width: number)
	local a, b = frame * from, frame * to
	local middle = CFrame.lookAt((a + b) / 2, b)
	BuildHome.block(parent, "Collision", middle * CFrame.new(0, -0.25, 0), Vector3.new(width, 0.5, (b - a).Magnitude))
end

local function tower(parent: Instance, frame: CFrame)
	BuildHome.block(parent, "Collision", frame * CFrame.new(0, 5.9, 0), Vector3.new(8.4, 0.6, 8.4))
	for _, z in { -3.6, 3.6 } do
		BuildHome.block(parent, "Collision", frame * CFrame.new(0, 8, z), Vector3.new(7.6, 3.6, 0.5))
		for _, x in { -3.6, 3.6 } do
			BuildHome.block(parent, "Collision", frame * CFrame.new(x, 6.6, z), Vector3.new(0.9, 13.2, 0.9))
		end
	end
	BuildHome.block(parent, "Collision", frame * CFrame.new(0, 3, 5.2), Vector3.new(6.4, 6, 1.6))
	ramp(parent, frame, Vector3.new(-12, 0.1, 0), Vector3.new(-4.2, 6.2, 0), 5.2)
	ramp(parent, frame, Vector3.new(4.2, 6.2, 0), Vector3.new(16.6, 1.1, 0), 3.6)
end

local function gazebo(parent: Instance, frame: CFrame)
	disc(parent, "Collision", frame.Position + Vector3.new(0, 0.48, 0), 11.6, 0.95)
	for k = 0, 7 do
		local turn = frame * CFrame.Angles(0, math.rad(22.5 + k * 45), 0)
		BuildHome.block(parent, "Collision", turn * CFrame.new(10.2, 6, 0), Vector3.new(1, 10, 1))
	end
	for k = 0, 3 do
		-- Rail and seat on the four corners between the ways in.
		local turn = frame * CFrame.Angles(0, math.rad(45 + k * 90), 0)
		BuildHome.block(parent, "Collision", turn * CFrame.new(8.8, 1.7, 0), Vector3.new(2, 1.6, 6.4))
		BuildHome.block(parent, "Collision", turn * CFrame.new(9.4, 2.6, 0), Vector3.new(0.4, 3.6, 6.8))
	end
end

local function park(city: Instance, library: BuildHome.Library, add: (Rect) -> ())
	local model = Instance.new("Model")
	model.Name, model.LevelOfDetail = "Park", Enum.ModelLevelOfDetail.SLIM
	-- Paths join the sidewalks at both ends of Maple and Lake Street and on the two sides of the loop.
	flat(model, 0, -380, 9, 132, 0.06, PATH)
	flat(model, 0, -380, 192, 8, 0.06, PATH)
	disc(model, "Path", HOME_VIEW, 21, 0.14, PATH.color)
	flat(model, 52, -412, 66, 40, 0.07, PLAY)
	add({ x0 = -7, z0 = -448, x1 = 7, z1 = -312 })
	add({ x0 = -98, z0 = -391, x1 = 98, z1 = -370 })
	add({ x0 = -23, z0 = -403, x1 = 23, z1 = -357 })
	add({ x0 = 18, z0 = -434, x1 = 86, z1 = -384 })
	add({ x0 = -81, z0 = -434, x1 = -19, z1 = -384 })
	for _, p in PIECES do
		local name = p[1]
		local frame = CFrame.new(p[2], 0, p[3]) * CFrame.Angles(0, math.rad(p[4]), 0)
		BuildHome.mesh(library, name, frame, model)
		for _, s in SOLID[name] or {} do
			local size = Vector3.new(s[3], s[4], s[5])
			BuildHome.block(model, "Collision", frame * CFrame.new(s[1], s[4] / 2, s[2]), size)
		end
		if name == "PlayTower" then
			tower(model, frame)
		elseif name == "Gazebo" then
			gazebo(model, frame)
		elseif name == "Roundabout" then
			disc(model, "Collision", frame.Position + Vector3.new(0, 0.5, 0), 4.6, 1)
		elseif name == "ParkArch" then
			local board = BuildHome.block(model, "Sign", frame * CFrame.new(0, 13.2, 0), Vector3.new(12, 2.8, 1.4))
			board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				BuildHome.write(board, face, "MAPLE PARK", rgb(255, 246, 224), 250)
			end
		end
		local room = if name == "PicnicTable" or name == "FlowerBed" then 7 else 0
		add({ x0 = p[2] - room, z0 = p[3] - room, x1 = p[2] + room, z1 = p[3] + room })
	end
	for index, t in TREES do
		local at = CFrame.new(t[1], 0, t[2]) * CFrame.Angles(0, index * 1.7, 0)
		BuildHome.gardenProp(library, "TreeStreet", at, model, t[3])
		add({ x0 = t[1] - 8, z0 = t[2] - 8, x1 = t[1] + 8, z1 = t[2] + 8 })
	end
	for _, s in SEATS do
		local at = CFrame.lookAt(Vector3.new(s[2], 0, s[3]), Vector3.new(s[4], 0, s[5]))
		if s[1] == "Lantern" then
			BuildHome.mesh(library, "Lantern", at, model).CastShadow = false
			-- Not in the distance model: DayController lights it at dusk.
			BuildHome.mesh(library, "Lantern_Glow", at, city, TimeOfDay.LAMP)
		else
			BuildHome.prop(library, s[1], at, model, 1)
		end
	end
	model.Parent = city
end

-- Always loaded, so no street ever ends in empty land. The hills are hollow: a solid block in each keeps players out.
local function horizon(city: Instance, library: BuildHome.Library, add: (Rect) -> ()): number
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = "Horizon", Enum.ModelStreamingMode.Persistent
	local count = 0
	for index = 1, #RIDGE - 1 do
		local from, to = RIDGE[index], RIDGE[index + 1]
		local along = (to - from).Unit
		-- The line runs clockwise on the map, so the city is on its right.
		local inward = Vector3.new(-along.Y, 0, along.X)
		local steps = math.ceil((to - from).Magnitude / HILL_STEP)
		local step = (to - from).Magnitude / steps
		for k = 1, steps do
			local flatAt = from + along * (k - 0.5) * step
			local at = Vector3.new(flatAt.X, 0, flatAt.Y)
			local frame = CFrame.lookAt(at, at + inward)
			local design = ({ "HillA", "HillB", "HillC" })[count % 3 + 1]
			local hill = BuildHome.mesh(library, design, frame, model)
			hill.CastShadow = false
			local ground = BuildHome.mesh(library, `{design}_Paint`, frame, model, CityLook.GROUND.ground.color)
			CityLook.cover(ground, CityLook.GROUND.ground)
			ground.CastShadow = false
			BuildHome.block(model, "Edge", frame * CFrame.new(0, 60, 0), Vector3.new(step + 20, 120, 116))
			count += 1
		end
		for distance = 0, (to - from).Magnitude, 30 do
			local p = from + along * distance
			add({ x0 = p.X - 62, z0 = p.Y - 62, x1 = p.X + 62, z1 = p.Y + 62 })
		end
	end
	for _, r in RANGES do
		local at = Vector3.new(r[2], 0, r[3])
		local range = BuildHome.mesh(library, `{r[1]}_Paint`, CFrame.lookAt(at, at + r[4]), model, r[6])
		local foot = range.Position.Y - range.Size.Y / 2
		range.Size *= Vector3.new(1, r[5], 1)
		range.Position = Vector3.new(range.Position.X, foot + range.Size.Y / 2, range.Position.Z)
		range.CastShadow = false
	end
	-- A plain sheet of water; an invisible wall at the rail of the promenade keeps players out of it.
	flat(model, 280, 1200, 1000, 400, 0.02, WATER).Reflectance = 0.25
	BuildHome.block(model, "Edge", CFrame.new(280, 60, 1004), Vector3.new(860, 120, 4))
	for _, s in SKYLINE do
		BuildHome.mesh(library, s[1], CFrame.new(s[2], 0, 1230), model, s[3]).CastShadow = false
	end
	-- The clouds are painted on the sky (LightingSystem).
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds:Destroy()
	end
	-- On the hill at the end of Grand Avenue.
	BuildHome.mesh(library, "WaterTower", CFrame.new(330, 42, -742), model).CastShadow = false
	model.Parent = city
	return count
end

function DressPark.build(city: Instance, library: BuildHome.Library, add: (Rect) -> ()): string
	park(city, library, add)
	return `a park, {horizon(city, library, add)} hills`
end

return DressPark
