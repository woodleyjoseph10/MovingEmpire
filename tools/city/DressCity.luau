--!strict
-- The city outside the homes (called by BuildCityRoads.luau): one building at every work site, more along the streets,
-- the gas station, street lights, trees, parked cars and street furniture. Every building design stands exactly once (the owner's rule).
-- Sizes, paint and signs come from the generated tables in Designs.
--
-- Meshes never collide: one invisible block per building does (SOLID for the open ones), and one per tree trunk.
-- Parked cars stop a truck, and stand clear of its lanes. Lights, signs, bins, benches and hedges do not.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildHome = require(script.Parent.BuildHome)
local BuildSidewalks = require(script.Parent.BuildSidewalks)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLook = require(script.Parent.CityLook)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local DressPark = require(script.Parent.DressPark)
local DressYards = require(script.Parent.DressYards)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)
local Traffic = require(ReplicatedStorage.Shared.Config.Traffic)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)

type Sign = { text: string, x: number, y: number, out: number, w: number, h: number, blade: boolean }
-- `brick`: the walls get the built-in brick material.
type Building = { paint: Color3, brick: boolean?, w: number, d: number, h: number, signs: { Sign } }
-- `frame`: the bay's middle on the road, -Z away from the road; `depth`: road centre to the back of the sidewalk.
export type Bay = { name: string, frame: CFrame, depth: number }
-- A zebra crossing over `road` where it meets `other`; `out` points at the junction.
export type Crossing = { road: CityLayout.Road, other: CityLayout.Road, at: Vector2, out: Vector2 }
type Lines = { { CityPath.Piece } }
type Rect = { x0: number, z0: number, x1: number, z1: number }

local designs: { [string]: Building } = {}
for _, module in script.Parent.Designs:GetChildren() do
	for name, spec in (require :: any)(module) do
		assert(designs[name] == nil, name)
		designs[name] = spec
	end
end

-- Made in park.py, not in the generated tables.
designs.GasStation = {
	paint = Color3.fromRGB(255, 236, 190),
	w = 60,
	d = 44,
	h = 26,
	signs = {
		{ text = "GAS & GO", x = 0, y = 16.8, out = 19.1, w = 14, h = 1.7, blade = false },
		{ text = "GAS", x = -25.5, y = 17.6, out = 18.9, w = 6, h = 3.6, blade = false },
		{ text = "2.49", x = -25.5, y = 13, out = 19.1, w = 5, h = 1.8, blade = false },
		{ text = "2.79", x = -25.5, y = 10.2, out = 19.1, w = 5, h = 1.8, blade = false },
	},
}

local SITES: { [string]: string } = {
	Site_MarketRow = "Market",
	Site_CornerBakery = "Bakery",
	Site_ToyShop = "ToyShop",
	Site_HarborStorefront = "HarborStore",
	Site_BookNook = "Bookshop",
	Site_BikeShop = "BikeShop",
	Site_MusicStore = "MusicStore",
	Site_GardenShop = "Florist",
	Site_CityTower = "CityTower",
	Site_HarborOffices = "HarborOffices",
	Site_TechHub = "TechHub",
	Site_GrandTheater = "Cinema",
	Site_CityBank = "Bank",
	Site_LawOffices = "LawOffices",
	Site_NewsStudio = "NewsStudio",
	Site_DesignLoft = "Loft",
	Site_NorthWarehouse = "NorthWarehouse",
	Site_FreightYard = "FreightYard",
	Site_LogisticsCenter = "LogisticsCenter",
	Site_RailDepot = "RailDepot",
	Site_ColdStorage = "ColdStorage",
	Site_LumberYard = "LumberYard",
	Site_ToolWorks = "ToolWorks",
	Site_GlassWorks = "GlassWorks",
	-- These stand in BLOCKS already.
	Site_DepartmentStore = "BroadwayStore",
	Site_EmpireOffices = "EmpireOffices",
	Site_SkylineHotel = "SkylineHotel",
	Site_BrickLofts = "StoopLofts",
	Site_RadioHouse = "RadioHouse",
	Site_ArtStudios = "ArtStudios",
	Site_DailyPaper = "DailyPaper",
	Site_RiversideClub = "RiversideClub",
}
-- The buildings of the old shared depot made way for the company lots; their models stay in the library.
designs.HQ, designs.FleetGarage, designs.DepotGarage = nil, nil, nil
-- The middle of the gas station, front towards Union Street.
local GAS = Vector3.new(-60, 0, 172)
-- Street fillers: each takes the free place on a street front nearest to this point.
local FILL: { { any } } = {
	{ "Pizzeria", 300, -160 },
	{ "Deli", 300, -110 },
	{ "Walkup", 300, -320 },
	{ "Arcade", 300, -370 },
	{ "IceCream", 410, -200 },
	{ "Barber", 410, -170 },
	{ "Pharmacy", 420, -60 },
	{ "TeaHouse", 560, -190 },
	{ "Laundry", 560, -110 },
	{ "Diner", 560, -60 },
	{ "PetShop", 660, -180 },
	{ "Supermarket", 430, -480 },
	{ "Tailor", 560, -420 },
	{ "Gym", 560, -290 },
	{ "Hardware", 750, -60 },
	{ "Townhouse", 210, -560 },
	{ "Hotel", 300, 70 },
	{ "PlazaTower", 380, 160 },
	{ "RoundTower", 420, 430 },
	{ "Apartments", 460, 430 },
	{ "Clinic", 570, 70 },
	{ "Library", 110, 250 },
	{ "Museum", 100, 160 },
	{ "FireStation", 200, 160 },
	{ "PowerPlant", -400, 420 },
	{ "SodaFactory", -240, 160 },
}
-- The downtown blocks: name, x, z, the way it faces. They stand wall to wall, right at the sidewalk.
local NORTH, SOUTH = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
local EAST, WEST = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
local BLOCKS: { { any } } = {
	{ "BroadwayStore", 189, 542, EAST },
	{ "VioletHouse", 189, 586, EAST },
	{ "BalconyFlats", 104, 539.5, NORTH },
	{ "ClayStack", 104, 590, SOUTH },
	{ "StoopLofts", 146, 590, SOUTH },
	{ "SunstoneTower", 312, 542, WEST },
	{ "BlueGable", 309, 586, WEST },
	{ "MintHouse", 351, 537, NORTH },
	{ "MetroOffices", 445, 537, NORTH },
	{ "RubyHouse", 353, 590, SOUTH },
	{ "RadioHouse", 403, 590, SOUTH },
	{ "GoldenArcade", 453, 590, SOUTH },
	-- First to Second Street.
	{ "EmpireOffices", 188, 695, EAST },
	{ "CornerGlass", 188, 743, EAST },
	{ "LanternHouse", 145, 694, NORTH },
	{ "PetitHotel", 103, 694, NORTH },
	{ "ArtStudios", 145, 746, SOUTH },
	{ "FernCourt", 103, 746, SOUTH },
	{ "FinTower", 312, 695, WEST },
	{ "Meridian", 312, 743, WEST },
	{ "PalaceHall", 358, 694, NORTH },
	{ "TwinGables", 406, 694, NORTH },
	{ "BayFlats", 454, 694, NORTH },
	{ "DailyPaper", 364, 746, SOUTH },
	{ "ParkHouse", 436, 746, SOUTH },
	-- Second Street to the river.
	{ "SkylineHotel", 188, 855, EAST },
	{ "CopperSpire", 188, 903, EAST },
	{ "PrintWorks", 145, 854, NORTH },
	{ "IvyHouse", 103, 854, NORTH },
	{ "Bookbinders", 146, 906, SOUTH },
	{ "DrumHouse", 109, 897, SOUTH },
	{ "SlateTower", 312, 855, WEST },
	{ "WaveTower", 312, 903, WEST },
	{ "Academy", 358, 854, NORTH },
	{ "WeaveHouse", 406, 854, NORTH },
	{ "PostOffice", 454, 854, NORTH },
	{ "RiversideClub", 359, 908, SOUTH },
	{ "MarketHall", 409, 908, SOUTH },
	{ "TurnHouse", 451, 897, SOUTH },
}
-- Paving under and between them, level with the sidewalks: x0, z0, x1, z1. Tech Hub and the Loft stand at road height,
-- behind their loading bays.
local PAVED: { { number } } = {
	{ 82, 520, 126, 608 },
	{ 126, 558, 164, 608 },
	{ 164, 520, 210, 608 },
	{ 290, 520, 368, 608 },
	{ 368, 559, 412, 608 },
	{ 412, 520, 478, 608 },
	{ 82, 672, 210, 768 },
	{ 290, 672, 478, 768 },
	{ 82, 832, 210, 890 },
	{ 120, 890, 210, 928 },
	{ 290, 832, 478, 890 },
	{ 290, 890, 440, 928 },
}
-- Kept at sidewalk height along the front of a block building with a bay, so its doorstep does not hang over the bay.
local STEP = 3
-- What reaches further out, from the middle of the front: x, distance.
local POSTS: { [string]: { { number } } } = { SkylineHotel = { { -8, 6 }, { 8, 6 } } }
-- The block corners inside the bends of Skyline Drive: x, z, radius.
local ROUNDED: { { number } } = { { 120, 890, 38 }, { 440, 890, 38 } }
-- The promenade on the river, behind Skyline Drive: x0, z0, x1, z1.
local QUAY = { 118, 992, 442, 1002 }
-- What stops you at the open buildings: x, z, width, height, depth.
local SOLID: { [string]: { { number } } } = {
	Market = { { 0, 10, 40, 15, 9 }, { 0, -7.4, 36, 4, 4 } },
	GasStation = {
		{ 6, 13.5, 34, 13.8, 15 },
		{ -14, -9.5, 3.8, 7.6, 9.8 },
		{ 0, -9.5, 3.8, 7.6, 9.8 },
		{ 14, -9.5, 3.8, 7.6, 9.8 },
		{ -25.5, -18, 7.4, 21, 1.8 },
		{ -16.5, 11, 2, 4.6, 2 },
	},
	LumberYard = { { 9, 0, 32, 14, 30 }, { -16, 0, 20, 10, 20 } },
}
-- Buildings stand this far behind the sidewalk, so columns and awnings stay off it.
local SETBACK = 4
local LAMP_STEP, TREE_STEP = 84, 42
local GROVE = 128
local rgb = Color3.fromRGB
-- The middle of a parked car is this far from the kerb: on a street its side stays clear of the biggest truck's lane.
local PARKED = 3.5
local CAFES = { Pizzeria = true, Deli = true, IceCream = true, Diner = true, TeaHouse = true }
local RANK: { [CityLayout.RoadClass]: number } = { Alley = 0, Home = 1, Street = 2, Avenue = 3 }

local DressCity = {
	-- At the back of the sidewalk, -Z towards the road (BuildCityRoads lowers it here).
	GAS_ENTRANCE = CFrame.new(GAS.X, 0, 147),
}

local function rectOf(center: Vector3, w: number, d: number, frame: CFrame, margin: number): Rect
	-- Everything stands square to the axes.
	local turned = math.abs(frame.LookVector.X) > 0.5
	local x, z = (if turned then d else w) / 2 + margin, (if turned then w else d) / 2 + margin
	return { x0 = center.X - x, z0 = center.Z - z, x1 = center.X + x, z1 = center.Z + z }
end

local function overlaps(rect: Rect, others: { Rect }): boolean
	for _, o in others do
		if rect.x0 < o.x1 and rect.x1 > o.x0 and rect.z0 < o.z1 and rect.z1 > o.z0 then
			return true
		end
	end
	return false
end

local function clearOfRoads(lines: Lines, rect: Rect, margin: number): boolean
	for x = 0, 6 do
		for z = 0, 6 do
			local point = Vector2.new(rect.x0 + (rect.x1 - rect.x0) * x / 6, rect.z0 + (rect.z1 - rect.z0) * z / 6)
			for index, road in CityLayout.ROADS do
				local class = CityLayout.CLASSES[road.class]
				if CityPath.distance(lines[index], point) < class.width / 2 + class.sidewalk + margin then
					return false
				end
			end
			for _, circle in CityLayout.TURNING_CIRCLES do
				if (circle - point).Magnitude < CityLayout.TURNING_RADIUS + 8 + margin then
					return false
				end
			end
		end
	end
	return true
end

-- The front door of a site's building in BLOCKS, facing the road; nil for a site with a building of its own.
function DressCity.blockFront(site: string): CFrame?
	for _, row in BLOCKS do
		if row[1] == SITES[site] then
			local at = Vector3.new(row[2], 0, row[3])
			return CFrame.lookAt(at, at + row[4]) * CFrame.new(0, 0, -designs[row[1]].d / 2)
		end
	end
	return nil
end

-- Where a site's building goes, behind its bay and facing the road.
local function siteFrame(bay: Bay): (CFrame, Building)
	local spec = designs[assert(SITES[bay.name], bay.name)]
	return bay.frame * CFrame.new(0, 0, -bay.depth - SETBACK - spec.d / 2) * CFrame.Angles(0, math.pi, 0), spec
end

-- False when the building would stand on a road: the bay then belongs on the other side.
function DressCity.fits(bay: Bay, lines: Lines): boolean
	local front = DressCity.blockFront(bay.name)
	if front then
		return bay.frame.LookVector:Dot(front.LookVector) < -0.9
	end
	local frame, spec = siteFrame(bay)
	return clearOfRoads(lines, rectOf(frame.Position, spec.w, spec.d, frame, 0), 0)
end

-- Signs are pictures, not letters: anyone can read them, at any size and in any language.
local PICTURES: { [string]: string } = {
	Bakery = "🧁",
	Bookshop = "📚",
	Deli = "🥪",
	Cinema = "🎬",
	Hotel = "🛎️",
	Pizzeria = "🍕",
	Florist = "🌷",
	Bank = "💰",
	ToyShop = "🧸",
	Hardware = "🔨",
	Barber = "✂️",
	Gym = "💪",
	IceCream = "🍦",
	FireStation = "🚒",
	Diner = "🍔",
	MusicStore = "🎸",
	Laundry = "🧺",
	Loft = "🔑",
	Market = "🍎",
	CityTower = "🏙️",
	HarborOffices = "⚓",
	TechHub = "💡",
	PlazaTower = "⛲",
	Museum = "🏛️",
	NorthWarehouse = "📦",
	FreightYard = "🚛",
	LogisticsCenter = "🌐",
	RailDepot = "🚂",
	ColdStorage = "❄️",
	LumberYard = "🪵",
	ToolWorks = "🔧",
	GlassWorks = "🏺",
	PowerPlant = "⚡",
	SodaFactory = "🥤",
	GasStation = "⛽",
	HQ = "📦",
	FleetGarage = "🚚",
	DepotGarage = "📦",
	HarborStore = "🛍️",
	BikeShop = "🚲",
	LawOffices = "⚖️",
	NewsStudio = "🎙️",
	Pharmacy = "💊",
	Arcade = "🎮",
	PetShop = "🐶",
	Supermarket = "🛒",
	Library = "📖",
	Clinic = "🩺",
	Tailor = "🧵",
	TeaHouse = "🍵",
	BroadwayStore = "👗",
	VioletHouse = "🍇",
	BlueGable = "🐳",
	ClayStack = "🏺",
	SunstoneTower = "☀️",
	BalconyFlats = "🌹",
	MintHouse = "🌿",
	MetroOffices = "🚇",
	RubyHouse = "💎",
	RadioHouse = "📻",
	GoldenArcade = "👑",
	EmpireOffices = "📦",
	CornerGlass = "🚢",
	LanternHouse = "🏮",
	PetitHotel = "🛏️",
	ArtStudios = "🎨",
	FernCourt = "🍀",
	FinTower = "🐬",
	Meridian = "🧭",
	PalaceHall = "🎭",
	TwinGables = "🏡",
	BayFlats = "🐚",
	DailyPaper = "📰",
	ParkHouse = "🌳",
	SkylineHotel = "🌇",
	CopperSpire = "🔔",
	PrintWorks = "🖨️",
	IvyHouse = "🍃",
	Bookbinders = "📕",
	DrumHouse = "☕",
	SlateTower = "⛰️",
	WaveTower = "🌊",
	Academy = "🎵",
	WeaveHouse = "🧶",
	PostOffice = "✉️",
	RiversideClub = "🚣",
	MarketHall = "💐",
	TurnHouse = "🛶",
}

local function signs(model: Model, name: string, spec: Building, frame: CFrame)
	for _, s in spec.signs do
		local size = if s.blade then Vector3.new(1.1, s.h, s.w) else Vector3.new(s.w, s.h, 0.1)
		local board = BuildHome.block(model, "Sign", frame * CFrame.new(s.x, s.y, -s.out), size)
		board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
		-- The blue is here and not in the mesh: there, brand_blue means "wall paint".
		board.Color, board.Transparency, board.CastShadow = rgb(48, 72, 184), 0, false
		for _, face in if s.blade then { Enum.NormalId.Left, Enum.NormalId.Right } else { Enum.NormalId.Front } do
			BuildHome.write(board, face, PICTURES[name], rgb(237, 237, 237), 350)
		end
	end
end

-- A car standing at `car`, front to -Z.
local function sedan(library: BuildHome.Library, car: CFrame, parent: Instance, paint: Color3)
	BuildHome.mesh(library, "Sedan", car, parent)
	BuildHome.mesh(library, "Sedan_Paint", car, parent, paint)
	BuildHome.mesh(library, "Sedan_Head", car, parent, rgb(255, 244, 200))
	BuildHome.mesh(library, "Sedan_Brake", car, parent, rgb(190, 24, 30))
	for _, side in { -1, 1 } do
		for _, along in { -4.35, 4.2 } do
			local wheel = BuildHome.mesh(library, "CarWheel", CFrame.identity, parent)
			wheel.CastShadow = false
			-- The hub is on the wheel's +X; the left side turns it round.
			wheel.CFrame = car
				* CFrame.new(side * 2.75, 1.12, along)
				* CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		end
	end
end

-- `bays`: the work sites. `lines`: each road's centre line. `crossings`: the zebra crossings.
-- `drops`: where the sidewalk is down for a driveway or a bay. Returns what to tell the person who ran it.
function DressCity.build(
	city: Instance,
	library: BuildHome.Library,
	bays: { Bay },
	lines: { { CityPath.Piece } },
	crossings: { Crossing },
	drops: { BuildSidewalks.Gap }
): string
	local buildings, props = Instance.new("Folder"), Instance.new("Folder")
	buildings.Name, props.Name = "Buildings", "Props"
	buildings.Parent, props.Parent = city, city

	-- `taken`: no building or tree here. `front`: no street furniture here either (bays, driveways).
	local taken: { Rect }, front: { Rect } = {}, {}
	for _, lot in CityLayout.HOMES do
		local half = lot.size / 2
		table.insert(taken, {
			x0 = lot.center.X - half.X - 2,
			z0 = lot.center.Y - half.Y - 2,
			x1 = lot.center.X + half.X + 2,
			z1 = lot.center.Y + half.Y + 2,
		})
		-- The way in, but not the corners of the lot: a light may stand between two homes.
		for _, grow in { Vector2.new(-4, 16), Vector2.new(16, -4) } do
			local reach = half + grow
			table.insert(front, {
				x0 = lot.center.X - reach.X,
				z0 = lot.center.Y - reach.Y,
				x1 = lot.center.X + reach.X,
				z1 = lot.center.Y + reach.Y,
			})
		end
	end
	for _, gap in drops do
		local x0, z0, x1, z1 = BuildSidewalks.area(gap)
		table.insert(front, { x0 = x0, z0 = z0, x1 = x1, z1 = z1 })
	end
	for _, lot in CityLayout.LOTS do
		local half = lot.size / 2 + Vector2.new(2, 2)
		table.insert(taken, {
			x0 = lot.center.X - half.X,
			z0 = lot.center.Y - half.Y,
			x1 = lot.center.X + half.X,
			z1 = lot.center.Y + half.Y,
		})
	end
	for _, bay in bays do
		table.insert(
			front,
			rectOf((bay.frame * CFrame.new(0, 0, -bay.depth / 2)).Position, 52, bay.depth, bay.frame, 0)
		)
	end

	local standing: { { name: string, frame: CFrame, spec: Building } } = {}
	-- `frame`: ground level under the building's middle, front -Z.
	local function place(name: string, frame: CFrame): Model
		local spec = assert(designs[name], name)
		local model = Instance.new("Model")
		model.Name = name
		model:SetAttribute("Design", name)
		model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		BuildHome.mesh(library, name, frame, model)
		CityLook.cover(BuildHome.mesh(library, `{name}_Paint`, frame, model, spec.paint), CityLook.wall(name))
		BuildHome.roofs(library, name, frame, model)
		BuildHome.details(library, name, frame, model, CityLook.wall(name).color)
		for _, s in SOLID[name] or { { 0, 0, spec.w, spec.h, spec.d } } do
			BuildHome.block(model, "Collision", frame * CFrame.new(s[1], s[4] / 2, s[2]), Vector3.new(s[3], s[4], s[5]))
		end
		signs(model, name, spec, frame)
		-- Beside the model, not in it: a distance model only supports parts that never change.
		BuildHome.lit(library, name, frame, props)
		local area = CityLook.area(frame.Position)
		local works = area == "Works"
		if not works and frame.Y < 0.1 then
			-- Paving up to the door instead of grass.
			local court = frame * CFrame.new(0, 0.02, -spec.d / 2 - SETBACK / 2)
			local size = Vector3.new(spec.w + 2, 0.1, SETBACK + 0.6)
			CityLook.cover(
				BuildHome.block(props, "Path", court, size, CityLook.GROUND.walk.color),
				if area == "Downtown" then CityLook.GROUND.cityWalk else CityLook.GROUND.walk
			)
			for _, side in { -1, 1 } do
				local bush = frame * CFrame.new(side * (spec.w / 2 + 2.6), 0, 3 - spec.d / 2)
				BuildHome.prop(library, "Boxwood", bush, props, 0.7).CastShadow = false
			end
		end
		table.insert(standing, { name = name, frame = frame, spec = spec })
		if CAFES[name] then
			local terrace = frame * CFrame.new(spec.w / 2 - 4, 0, -spec.d / 2 - SETBACK / 2)
			BuildSidewalks.terrace(props, terrace, 10, SETBACK)
			local cafe = terrace * CFrame.new(0, CityLayout.SIDEWALK_TOP, -SETBACK / 2 - 0.6)
			BuildHome.prop(library, "CafeSet", cafe, model, 1)
		end
		model.Parent = buildings
		table.insert(taken, rectOf(frame.Position, spec.w, spec.d, frame, 3))
		return model
	end

	local used: { [string]: boolean } = {}
	local function once(name: string): string
		assert(not used[name], `{name} would stand twice`)
		used[name] = true
		return name
	end
	place(once("GasStation"), CFrame.new(GAS))
	-- The way into the gas station.
	table.insert(front, { x0 = GAS.X - 32, z0 = 133, x1 = GAS.X + 32, z1 = 151 })
	local edge = DressPark.build(city, library, function(rect: Rect)
		table.insert(taken, rect)
	end)
	for _, bay in bays do
		local front3 = DressCity.blockFront(bay.name)
		if front3 then
			local at = bay.frame:PointToObjectSpace(front3.Position)
			assert(
				math.abs(at.X) < 4 and math.abs(at.Z + bay.depth) < 0.6,
				`{bay.name} is not in front of its building`
			)
			local back = bay.frame * CFrame.new(0, 0, -bay.depth)
			BuildSidewalks.terrace(props, back * CFrame.new(0, 0, STEP / 2), 49, STEP)
			for _, post in POSTS[SITES[bay.name]] or {} do
				BuildSidewalks.terrace(props, front3 * CFrame.new(post[1], 0, -post[2]), 1.6, 1.6)
			end
			continue
		end
		local name = once(assert(SITES[bay.name], bay.name))
		local frame, spec = siteFrame(bay)
		local rect = rectOf(frame.Position, spec.w, spec.d, frame, 0)
		assert(not overlaps(rect, taken) and clearOfRoads(lines, rect, 0), `{name} does not fit at {bay.name}`)
		place(name, frame)
	end

	-- Points along both sides of every road: `at` returns the frame `inset` studs beyond the road's edge, facing it, on
	-- top of the sidewalk where there is one.
	type Spot = { road: CityLayout.Road, at: (number) -> CFrame }
	local function sides(step: number): { Spot }
		local result: { Spot } = {}
		for index, road in CityLayout.ROADS do
			if road.class == "Alley" then
				continue
			end
			local half, walk = CityLayout.CLASSES[road.class].width / 2, CityLayout.CLASSES[road.class].sidewalk
			for _, piece in lines[index] do
				if piece.curved then
					continue
				end
				local along = (piece.to - piece.from).Unit
				local length = (piece.to - piece.from).Magnitude
				for _, sign in { 1, -1 } do
					local out = Vector2.new(-along.Y, along.X) * sign
					-- The two sides are staggered.
					for distance = if sign == 1 then step / 4 else step * 3 / 4, length, step do
						local point = piece.from + along * distance
						table.insert(result, {
							road = road,
							at = function(inset: number): CFrame
								local p = point + out * (half + inset)
								local y = if inset > 0 and inset < walk then CityLayout.SIDEWALK_TOP else 0
								return CFrame.lookAt(Vector3.new(p.X, y, p.Y), Vector3.new(point.X, y, point.Y))
							end,
						})
					end
				end
			end
		end
		return result
	end

	type Place = { cframe: CFrame, far: number }
	local fronts = sides(4)
	for _, row in FILL do
		local name, wish = once(row[1]), Vector3.new(row[2], 0, row[3])
		local spec = designs[name]
		local places: { Place } = {}
		for _, spot in fronts do
			local cframe = spot.at(CityLayout.CLASSES[spot.road.class].sidewalk + SETBACK + spec.d / 2)
			local far = (cframe.Position - wish).Magnitude
			if far < 260 then
				table.insert(places, { cframe = cframe, far = far })
			end
		end
		table.sort(places, function(a: Place, b: Place): boolean
			return a.far < b.far
		end)
		local done = false
		for _, candidate in places do
			local rect = rectOf(candidate.cframe.Position, spec.w, spec.d, candidate.cframe, 0)
			if not overlaps(rect, taken) and clearOfRoads(lines, rect, 0) then
				place(name, candidate.cframe)
				done = true
				break
			end
		end
		assert(done, `no room for {name}`)
	end
	for _, p in PAVED do
		local middle = CFrame.new((p[1] + p[3]) / 2, 0, (p[2] + p[4]) / 2)
		BuildSidewalks.terrace(props, middle, p[3] - p[1], p[4] - p[2])
	end
	for _, r in ROUNDED do
		BuildSidewalks.round(props, r[1], r[2], r[3])
	end
	for _, row in BLOCKS do
		local name, at = once(row[1]), Vector3.new(row[2], CityLayout.SIDEWALK_TOP, row[3])
		local frame, spec = CFrame.lookAt(at, at + row[4]), designs[name]
		local rect = rectOf(at, spec.w, spec.d, frame, -0.1)
		for _, other in taken do
			-- `place` keeps 3 studs free round a building; here only the walls may not meet.
			local inner = { x0 = other.x0 + 3, z0 = other.z0 + 3, x1 = other.x1 - 3, z1 = other.z1 - 3 }
			assert(not overlaps(rect, { inner }), `{name} stands in another building`)
		end
		assert(clearOfRoads(lines, rect, 0), `{name} stands on a sidewalk`)
		place(name, frame)
	end
	for _, p in PAVED do
		table.insert(taken, { x0 = p[1], z0 = p[2], x1 = p[3], z1 = p[4] })
	end
	for name in designs do
		assert(used[name], `{name} stands nowhere`)
	end

	-- The promenade: paving up to an iron rail, lanterns, and benches that look at the river.
	local length, top = QUAY[3] - QUAY[1], CityLayout.SIDEWALK_TOP
	local quay = CFrame.new((QUAY[1] + QUAY[3]) / 2, 0, (QUAY[2] + QUAY[4]) / 2)
	BuildSidewalks.terrace(props, quay, length, QUAY[4] - QUAY[2])
	table.insert(taken, { x0 = QUAY[1], z0 = QUAY[2], x1 = QUAY[3], z1 = QUAY[4] })
	local iron, edgeZ = rgb(44, 46, 50), (QUAY[4] - QUAY[2]) / 2 - 0.5
	for _, high in { 1.6, 3.4 } do
		BuildHome.block(props, "Rail", quay * CFrame.new(0, top + high, edgeZ), Vector3.new(length, 0.3, 0.3), iron)
	end
	for k = 0, 40 do
		local post = quay * CFrame.new((k / 40 - 0.5) * (length - 0.5), top + 1.8, edgeZ)
		BuildHome.block(props, "Rail", post, Vector3.new(0.35, 3.6, 0.35), iron)
	end
	for k = 1, 7 do
		local at = quay * CFrame.new((k / 8 - 0.5) * length, top, 0)
		BuildHome.prop(library, "Bench", at * CFrame.new(0, 0, 1) * CFrame.Angles(0, math.pi, 0), props, 1)
		local lamp = at * CFrame.new(20, 0, 3)
		BuildHome.mesh(library, "Lantern", lamp, props).CastShadow = false
		BuildHome.mesh(library, "Lantern_Glow", lamp, props, TimeOfDay.LAMP)
	end

	-- Street lights on the kerb, clear of junctions, bays and driveways.
	local counts = { lights = 0, trees = 0, extras = 0, cars = 0, stops = 0 }
	local function nearJunction(road: CityLayout.Road, point: Vector3, margin: number): boolean
		for index, other in CityLayout.ROADS do
			local reach = CityLayout.CLASSES[other.class].width / 2 + margin
			if other ~= road and CityPath.distance(lines[index], Vector2.new(point.X, point.Z)) < reach then
				return true
			end
		end
		for _, circle in CityLayout.TURNING_CIRCLES do
			if (circle - Vector2.new(point.X, point.Z)).Magnitude < CityLayout.TURNING_RADIUS + 4 then
				return true
			end
		end
		return false
	end
	local function around(point: Vector3, radius: number): Rect
		return { x0 = point.X - radius, z0 = point.Z - radius, x1 = point.X + radius, z1 = point.Z + radius }
	end
	-- What stands on the sidewalks so far.
	local kerb: { Rect } = {}
	-- Every `gap` studs along both sides of the roads of these classes, the first clear spot of each stretch, so a
	-- driveway only moves it along. `inset`: beyond the kerb. `margin`: from a junction. `radius`: room it needs.
	local function lineUp(
		classes: { CityLayout.RoadClass },
		gap: number,
		inset: number,
		margin: number,
		radius: number,
		put: (CFrame) -> (),
		areas: { CityLook.Area }?
	)
		local last: { Vector3 } = {}
		for _, spot in sides(6) do
			local at = spot.at(inset)
			local here = at.Position
			local close = table.find(classes, spot.road.class) == nil
				or (areas ~= nil and not table.find(areas, CityLook.area(here)))
			for _, other in last do
				close = close or (other - here).Magnitude < gap
			end
			local rect = around(here, radius)
			if close or nearJunction(spot.road, here, margin) or overlaps(rect, front) or overlaps(rect, kerb) then
				continue
			end
			table.insert(last, here)
			table.insert(kerb, rect)
			put(at)
		end
	end
	-- A traffic light for every direction, where the moving cars stop for it.
	local posts: { Vector3 } = {}
	for _, lane in TrafficLogic.network() do
		if lane.post and not table.find(posts, lane.post.Position) then
			table.insert(posts, lane.post.Position)
			table.insert(kerb, around(lane.post.Position, 1.5))
			BuildHome.mesh(library, "TrafficSignal", lane.post, props)
		end
	end
	lineUp({ "Avenue", "Street", "Home" }, LAMP_STEP, 1.6, 10, 1, function(at: CFrame)
		local lamp = CityLook.lamp(at.Position)
		BuildHome.mesh(library, lamp, at, props).CastShadow = false
		-- DayController lights it at dusk.
		BuildHome.mesh(library, `{lamp}_Glow`, at, props, TimeOfDay.LAMP)
		counts.lights += 1
	end)

	-- Trees, cars and hedges share a distance model per GROVE square: one each would be far too many.
	local groves: { [string]: Model } = {}
	local function groveAt(at: CFrame): Model
		local key = `Grove_{math.floor(at.X / GROVE)}_{math.floor(at.Z / GROVE)}`
		local grove = groves[key]
		if not grove then
			grove = Instance.new("Model")
			grove.Name, grove.LevelOfDetail = key, Enum.ModelLevelOfDetail.SLIM
			grove.Parent = props
			groves[key] = grove
		end
		return grove
	end

	-- At a junction: the names of both roads on one corner, and a stop sign for whoever joins a bigger road without lights.
	local named: { Vector2 } = {}
	for _, crossing in crossings do
		local out = Vector3.new(crossing.out.X, 0, crossing.out.Y)
		-- Signs stand beside the crossing, on the sidewalk.
		local at = Vector3.new(crossing.at.X, CityLayout.SIDEWALK_TOP, crossing.at.Y)
		-- On the crossing, looking at the junction.
		local frame = CFrame.lookAt(at, at + out)
		local half = CityLayout.CLASSES[crossing.road.class].width / 2
		local lit, known = false, false
		for _, s in CityLayout.SIGNALS do
			lit = lit or (s - crossing.at).Magnitude < 50
		end
		if not lit and RANK[crossing.road.class] < RANK[crossing.other.class] then
			local sign = frame * CFrame.new(half + 1.8, 0, 5) * CFrame.Angles(0, math.pi, 0)
			BuildHome.prop(library, "StopSign", sign, props, 1).CastShadow = false
			table.insert(kerb, around(sign.Position, 1.5))
		end
		for _, other in named do
			known = known or (other - crossing.at).Magnitude < 90
		end
		if not known then
			table.insert(named, crossing.at)
			local pole = frame * CFrame.new(-half - 1.8, 0, 0)
			BuildHome.block(props, "NamePole", pole * CFrame.new(0, 5, 0), Vector3.new(0.35, 10, 0.35), rgb(44, 46, 50))
			for level, row in { { crossing.road.name, math.pi / 2 }, { crossing.other.name, 0 } } :: { { any } } do
				local blade = pole * CFrame.new(0, 10.9 - level * 1.3, 0) * CFrame.Angles(0, row[2], 0)
				local board = BuildHome.block(props, "RoadName", blade, Vector3.new(7, 1.2, 0.2), rgb(48, 72, 184))
				BuildHome.write(board, Enum.NormalId.Front, row[1], rgb(255, 246, 224), 160)
				BuildHome.write(board, Enum.NormalId.Back, row[1], rgb(255, 246, 224), 160)
			end
			table.insert(kerb, around(pole.Position, 1.5))
		end
	end

	lineUp({ "Avenue", "Street" }, 330, 9.4, 24, 5.5, function(at: CFrame)
		BuildHome.prop(library, "BusStopShelter", at, groveAt(at), 1)
		counts.stops += 1
	end)
	lineUp({ "Avenue", "Street", "Home" }, 170, 1.6, 14, 1.5, function(at: CFrame)
		BuildHome.prop(library, "Hydrant", at, groveAt(at), 1).CastShadow = false
	end)
	-- Street trees in iron grates downtown, planters between them.
	lineUp({ "Avenue", "Street" }, 32, 3.4, 12, 2.8, function(at: CFrame)
		counts.trees += 1
		local grove = groveAt(at)
		if counts.trees % 3 == 0 then
			BuildHome.prop(library, "RoundPlanter", at, grove, 1)
		else
			BuildHome.prop(library, "TreeGrate", at, grove, 1).CastShadow = false
			local turn = at * CFrame.Angles(0, counts.trees * 1.3, 0)
			BuildHome.prop(library, "Elm", turn, grove, 0.85 + counts.trees % 4 * 0.05)
		end
		BuildHome.block(grove, "Trunk", at * CFrame.new(0, 2, 0), Vector3.new(2, 4, 2))
	end, { "Downtown" })
	-- The small things of a street, at the kerb or against the buildings: name, roads, areas, gap, inset, room.
	local busy: { CityLook.Area } = { "Shops", "Downtown" }
	local kit: { { any } } = {
		{ "ParkingMeter", { "Street" }, busy, 26, 1.4, 1 },
		{ "SignNoParking", { "Street", "Avenue" }, { "Shops", "Downtown", "Works" }, 230, 1.5, 1 },
		{ "SignSpeed", { "Avenue", "Home" }, nil, 380, 1.5, 1 },
		{ "MailDrop", { "Street", "Avenue" }, busy, 300, 2.2, 1.6 },
		{ "NewsBoxes", { "Street", "Avenue" }, busy, 280, 2.2, 2.4 },
		{ "BikeRack", { "Street" }, busy, 210, 2.6, 3 },
		{ "UtilityBox", { "Street", "Home" }, nil, 340, 6.4, 2 },
		{ "LitterBin", { "Street", "Avenue" }, busy, 190, 2.4, 1.4 },
	}
	for _, row in kit do
		lineUp(row[2], row[4], row[5], 14, row[6], function(at: CFrame)
			BuildHome.prop(library, row[1], at, groveAt(at), 1).CastShadow = false
			counts.extras += 1
		end, row[3])
	end
	-- In the asphalt: drains along the kerb and manholes in the driving lane, flat enough for any truck.
	for index, spot in sides(74) do
		local half = CityLayout.CLASSES[spot.road.class].width / 2
		local drain = index % 3 ~= 0
		local at = spot.at(if drain then -0.75 else 7 - half)
		if not nearJunction(spot.road, at.Position, 3) then
			local lid = BuildHome.prop(library, if drain then "StormDrain" else "Manhole", at, props, 1)
			lid.CastShadow = false
			lid.CFrame = at * CFrame.new(0, 0.135 - lid.Size.Y / 2, 0)
		end
	end
	-- Yards, car parks, City Square, the lake: they take the free land first.
	local plots = {}
	for _, b in standing do
		table.insert(plots, { name = b.name, frame = b.frame, w = b.spec.w, d = b.spec.d })
	end
	local lotPaint = 0
	local yards = DressYards.build({
		city = city,
		props = props,
		library = library,
		standing = plots,
		free = function(rect: Rect, margin: number, own: Vector3?): boolean
			for _, list in { taken, front } do
				for _, o in list do
					local mine = own and own.X > o.x0 and own.X < o.x1 and own.Z > o.z0 and own.Z < o.z1
					if not mine and overlaps(rect, { o }) then
						return false
					end
				end
			end
			return clearOfRoads(lines, rect, margin)
		end,
		open = function(rect: Rect): boolean
			return not overlaps(rect, front)
		end,
		take = function(rect: Rect)
			table.insert(taken, rect)
		end,
		groveAt = groveAt,
		car = function(at: CFrame)
			lotPaint += 1
			sedan(library, at, groveAt(at), Traffic.PAINT[lotPaint % #Traffic.PAINT + 1])
			BuildHome.block(groveAt(at), "ParkedCar", at * CFrame.new(0, 2.4, 0), Vector3.new(6.2, 4.6, 15.2))
		end,
	})
	-- Behind the shops: the bins. In front: a board with the day's offer.
	for _, b in standing do
		local area = CityLook.area(b.frame.Position)
		local back = b.frame * CFrame.new(b.spec.w / 4, 0, b.spec.d / 2 + 3.2)
		local rect = around(back.Position, 3.8)
		local clear = area ~= "Homes" and clearOfRoads(lines, rect, 1) and not overlaps(rect, front)
		for _, other in taken do
			local inner = { x0 = other.x0 + 3, z0 = other.z0 + 3, x1 = other.x1 - 3, z1 = other.z1 - 3 }
			clear = clear and not overlaps(rect, { inner })
		end
		if clear then
			local bin = BuildHome.prop(library, "Dumpster", back * CFrame.Angles(0, math.pi, 0), props, 1)
			BuildHome.block(props, "Collision", bin.CFrame, bin.Size)
			table.insert(taken, rect)
		end
		if CAFES[b.name] then
			local board = b.frame * CFrame.new(3 - b.spec.w / 2, 0.07, -b.spec.d / 2 - 2)
			BuildHome.prop(library, "SandwichBoard", board, props, 1).CastShadow = false
		end
	end
	-- Parked on the right, nose in the driving direction. Not every place is taken.
	local parking = Random.new(4)
	lineUp({ "Street" }, 22, -PARKED, 28, 8, function(at: CFrame)
		local empty = parking:NextNumber() > 0.4
		-- Not beside a bend: a long truck cuts the corner there.
		for _, line in lines do
			for _, piece in line do
				if piece.curved and CityPath.distance({ piece }, Vector2.new(at.X, at.Z)) < 34 then
					return
				end
			end
		end
		-- The marks of a parking place at both ends.
		for _, x in { -9.4, 9.4 } do
			BuildHome.block(
				props,
				"Bay",
				at * CFrame.new(x, 0.08, -0.4),
				Vector3.new(0.4, 0.1, 6.2),
				rgb(226, 226, 220)
			)
		end
		if empty then
			return
		end
		counts.cars += 1
		local car = at * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, -math.pi / 2, 0)
		local grove = groveAt(at)
		sedan(library, car, grove, Traffic.PAINT[counts.cars % #Traffic.PAINT + 1])
		BuildHome.block(grove, "ParkedCar", car * CFrame.new(0, 2.4, 0), Vector3.new(6.2, 4.6, 15.2))
	end)

	-- What TrafficController drives around.
	local old = ReplicatedStorage:FindFirstChild("TrafficCar")
	if old then
		old:Destroy()
	end
	local moving = Instance.new("Model")
	moving.Name = "TrafficCar"
	sedan(library, CFrame.identity, moving, Traffic.PAINT[1])
	moving.Parent = ReplicatedStorage

	-- Hedges along the open land beside the bigger roads and the estates (x < -292), picket fences beside the smaller homes.
	local edges: { Vector3 } = {}
	for _, spot in sides(6) do
		local at = spot.at(CityLayout.CLASSES[spot.road.class].sidewalk + 1.6)
		local fence = spot.road.class == "Home" and at.X > -292
		local name, long = if fence then "PicketRow" else "HedgeRow", if fence then 8 else 9.6
		-- Deep enough that none stands right in front of a yard's own fence.
		local rect = rectOf(spot.at(CityLayout.CLASSES[spot.road.class].sidewalk + 4.4).Position, long * 3, 8, at, 0)
		local close = false
		for _, other in edges do
			close = close or (other - at.Position).Magnitude < 48
		end
		if close or overlaps(rect, taken) or overlaps(rect, front) or not clearOfRoads(lines, rect, 0) then
			continue
		end
		table.insert(edges, at.Position)
		for piece = -1, 1 do
			BuildHome.prop(library, name, at * CFrame.new(piece * long, 0, 0), groveAt(at), 1).CastShadow = false
		end
	end

	-- Trees behind the sidewalk wherever nothing stands; on shopping streets something to sit on or look at between them.
	local shade = Random.new(8)
	local function plant(at: CFrame, scale: number)
		BuildHome.gardenProp(library, "TreeStreet", at, groveAt(at), scale)
		counts.trees += 1
	end
	for index, spot in sides(TREE_STEP) do
		local walk = CityLayout.CLASSES[spot.road.class].sidewalk
		local at = spot.at(walk + 7)
		local rect = around(at.Position, 6)
		if
			not overlaps(rect, taken)
			and not overlaps(rect, front)
			and clearOfRoads(lines, around(at.Position, 5), 0)
		then
			local turn = at * CFrame.Angles(0, shade:NextNumber(0, 6), 0)
			plant(turn, shade:NextNumber(0.85, 1.25))
			table.insert(taken, rect)
		elseif spot.road.class == "Street" then
			local seat = spot.at(walk - 2.4)
			local room = around(seat.Position, 4)
			if
				not nearJunction(spot.road, seat.Position, 14)
				and not overlaps(room, front)
				and not overlaps(room, kerb)
			then
				BuildHome.prop(library, ({ "StonePlanter", "Bench", "StonePlanter" })[index % 3 + 1], seat, props, 1)
				counts.extras += 1
			end
		end
	end
	-- Single trees near the streets and small woods further out, so no land between the streets is bare.
	for x = -900, 860, 58 do
		for z = -940, 980, 58 do
			local point = Vector3.new(x + shade:NextNumber(-18, 18), 0, z + shade:NextNumber(-18, 18))
			local near = math.huge
			for index in CityLayout.ROADS do
				near = math.min(near, CityPath.distance(lines[index], Vector2.new(point.X, point.Z)))
			end
			local rect = around(point, 8)
			local wide = around(point, 17)
			if near > 58 and near < 230 and not overlaps(wide, taken) and not overlaps(wide, front) then
				local turn = CFrame.new(point) * CFrame.Angles(0, shade:NextNumber(0, 6), 0)
				local pines = CityLook.area(point) == "Works" or shade:NextNumber() < 0.3
				local size = shade:NextNumber(0.9, 1.2)
				BuildHome.prop(library, if pines then "CopseB" else "CopseA", turn, groveAt(turn), size)
				-- Loose growth round the edge of the wood.
				for k = 1, 4 do
					local foot = turn
						* CFrame.Angles(0, k * 1.57 + shade:NextNumber(0, 1), 0)
						* CFrame.new(shade:NextNumber(9, 14) * size, 0, 0)
					local kind = ({ "WildFlowers", "GrassTuft", "Boxwood", "GrassTuft" })[k]
					BuildHome.prop(library, kind, foot, groveAt(foot), shade:NextNumber(0.8, 1.2)).CastShadow = false
				end
				counts.trees += 4
				table.insert(taken, wide)
			elseif
				near < 150
				and not overlaps(rect, taken)
				and not overlaps(rect, front)
				and clearOfRoads(lines, rect, 6)
			then
				local turn = CFrame.new(point) * CFrame.Angles(0, shade:NextNumber(0, 6), 0)
				plant(turn, shade:NextNumber(0.9, 1.5))
				table.insert(taken, rect)
				-- Low growth round the foot, so the trees do not stand on a bare lawn.
				for k = 1, 2 do
					local foot = turn * CFrame.Angles(0, k * 2.1, 0) * CFrame.new(shade:NextNumber(2.5, 6.5), 0, 0)
					local kind = if k == 2 then "Boxwood" else "GrassTuft"
					local low = BuildHome.prop(library, kind, foot, groveAt(foot), shade:NextNumber(0.7, 1.1))
					low.CastShadow = false
				end
			end
		end
	end

	return `{#buildings:GetChildren()} buildings, {counts.lights} lights, {counts.trees} trees, {counts.extras} benches and planters, {counts.cars} parked cars, {counts.stops} bus stops, {#named} name signs, {#edges} hedges and fences, {edge}\n{yards}`
end

return DressCity
