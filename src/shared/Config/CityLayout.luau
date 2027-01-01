--!strict
-- The M8 city plan (docs/M8_CITY_PLAN.md): roads, home lots and kerbside job sites, on the ground plane as (x, z).
-- Data only, and nothing in the live game reads it until the map is switched over: a map built from it carries
-- the attribute Layout = ID on Workspace.District. Geometry helpers are in Shared.Logic.CityPath, the checks in
-- CityLayout_Test, the builder in tools/city/BuildCityRoads.luau.

export type RoadClass = "Avenue" | "Street" | "Home" | "Alley"
export type Road = {
	name: string,
	class: RoadClass,
	-- Radius of every corner on the centre line; 0 for a straight road.
	bend: number,
	points: { Vector2 },
}
export type HomeCategory = "Starter" | "Family" | "Modern" | "Apartments" | "Estate"
export type Lot = { name: string, center: Vector2, size: Vector2 }
export type Home = Lot & { category: HomeCategory }
export type Site = { name: string, displayName: string, district: string, center: Vector2 }

local v = Vector2.new

-- Kerb-to-kerb width and the sidewalk on each side, in studs.
local CLASSES: { [RoadClass]: { width: number, sidewalk: number } } = {
	Avenue = { width = 56, sidewalk = 12 },
	Street = { width = 40, sidewalk = 12 },
	Home = { width = 32, sidewalk = 8 },
	Alley = { width = 16, sidewalk = 0 },
}
-- Height of the raised sidewalks (tools/city/BuildSidewalks.luau); roads are at 0.1.
local SIDEWALK_TOP = 0.9
-- Middle of each lane from the centre line, the same on both sides; traffic drives on the right.
local LANES: { [RoadClass]: { number } } = {
	Avenue = { 10, 22 },
	Street = { 7 },
	Home = { 7 },
	Alley = { 0 },
}

local ROADS: { Road } = {
	{ name = "Depot Avenue", class = "Avenue", bend = 0, points = { v(-480, -30), v(510, -30) } },
	{ name = "Grand Avenue", class = "Avenue", bend = 0, points = { v(250, -640), v(250, 225) } },
	{ name = "Grand Avenue South", class = "Avenue", bend = 0, points = { v(250, 365), v(250, 480) } },
	{ name = "South Avenue", class = "Avenue", bend = 0, points = { v(-480, 480), v(510, 480) } },
	{ name = "Maple Street", class = "Home", bend = 0, points = { v(0, -30), v(0, -290) } },
	{ name = "Cedar & Elm Court", class = "Home", bend = 0, points = { v(-150, -175), v(150, -175) } },
	{ name = "Orchard Drive", class = "Home", bend = 70, points = { v(250, -290), v(-250, -290), v(-250, -30) } },
	{
		name = "Park Loop",
		class = "Home",
		bend = 60,
		points = { v(-120, -290), v(-120, -470), v(120, -470), v(120, -290) },
	},
	{ name = "Lake Street", class = "Home", bend = 0, points = { v(0, -470), v(0, -640) } },
	{ name = "Lake Drive", class = "Home", bend = 0, points = { v(250, -640), v(-230, -640) } },
	{
		name = "Lake Loop",
		class = "Home",
		bend = 60,
		points = { v(-160, -640), v(-160, -840), v(120, -840), v(120, -640) },
	},
	{
		name = "Summit Drive",
		class = "Home",
		bend = 90,
		points = { v(-250, -150), v(-820, -150), v(-820, -560), v(-610, -560) },
	},
	{ name = "Hill Drive", class = "Home", bend = 90, points = { v(-610, -560), v(-400, -560), v(-400, -150) } },
	{ name = "Hilltop Court", class = "Home", bend = 0, points = { v(-400, -355), v(-660, -355) } },
	{ name = "Market Street", class = "Street", bend = 60, points = { v(250, -240), v(380, -240), v(380, -30) } },
	{ name = "Harbor Street", class = "Street", bend = 70, points = { v(250, -440), v(510, -440), v(510, -30) } },
	{ name = "Harbor Street South", class = "Street", bend = 0, points = { v(510, -30), v(510, 480) } },
	{
		name = "Bay Street",
		class = "Street",
		bend = 70,
		points = { v(510, -240), v(700, -240), v(700, 295), v(510, 295) },
	},
	{ name = "Shop Alley", class = "Alley", bend = 0, points = { v(445, -440), v(445, -30) } },
	{ name = "Union Street", class = "Street", bend = 0, points = { v(-480, 115), v(700, 115) } },
	{
		name = "City Square",
		class = "Street",
		bend = 35,
		points = { v(250, 225), v(320, 225), v(320, 365), v(180, 365), v(180, 225), v(250, 225) },
	},
	{ name = "Bank Street", class = "Street", bend = 0, points = { v(320, 295), v(510, 295) } },
	{ name = "Theater Street", class = "Street", bend = 60, points = { v(180, 295), v(50, 295), v(50, 480) } },
	{ name = "Freight Road", class = "Street", bend = 0, points = { v(-480, -30), v(-480, 480) } },
	{
		name = "Rail Road",
		class = "Street",
		bend = 70,
		points = { v(-480, 115), v(-740, 115), v(-740, 480), v(-480, 480) },
	},
	{ name = "Foundry Street", class = "Street", bend = 0, points = { v(-160, 115), v(-160, 480) } },
	{ name = "Loading Lane", class = "Alley", bend = 0, points = { v(-320, 115), v(-320, 480) } },
	-- The new downtown (docs/M8_DOWNTOWN.md).
	{ name = "Broadway", class = "Avenue", bend = 0, points = { v(250, 480), v(250, 960) } },
	{
		name = "Skyline Drive",
		class = "Street",
		bend = 70,
		points = { v(50, 480), v(50, 960), v(510, 960), v(510, 480) },
	},
	{ name = "First Street", class = "Street", bend = 0, points = { v(50, 640), v(510, 640) } },
	{ name = "Second Street", class = "Street", bend = 0, points = { v(50, 800), v(510, 800) } },
}

-- Dead ends a truck can turn round in.
local TURNING_RADIUS = 34
local TURNING_CIRCLES: { Vector2 } = { v(-150, -175), v(150, -175), v(-660, -355), v(-230, -640) }

-- Junctions with traffic lights.
local SIGNALS: { Vector2 } = {
	v(250, -30),
	v(250, 480),
	v(250, 115),
	v(380, -30),
	v(510, -30),
	v(510, 115),
	v(-160, 115),
	v(-480, 115),
	v(250, 640),
	v(250, 800),
}

local HOMES: { Home } = {
	{ name = "Home_Cedar1", category = "Starter", center = v(-57, -110), size = v(60, 74) },
	{ name = "Home_Elm1", category = "Family", center = v(57, -110), size = v(60, 74) },
	{ name = "Home_Cedar2", category = "Starter", center = v(-128, -101), size = v(70, 54) },
	{ name = "Home_Elm2", category = "Family", center = v(128, -101), size = v(70, 54) },
	{ name = "Home_Cedar3", category = "Starter", center = v(-57, -232), size = v(60, 60) },
	{ name = "Home_Elm3", category = "Family", center = v(57, -232), size = v(60, 60) },
	{ name = "Home_Cedar4", category = "Starter", center = v(-128, -241), size = v(70, 44) },
	{ name = "Home_Elm4", category = "Family", center = v(128, -241), size = v(70, 44) },
	{ name = "Home_Park1", category = "Modern", center = v(-175, -350), size = v(60, 60) },
	{ name = "Home_Park2", category = "Modern", center = v(-175, -420), size = v(60, 60) },
	{ name = "Home_Park3", category = "Apartments", center = v(174, -350), size = v(60, 60) },
	{ name = "Home_Park4", category = "Apartments", center = v(174, -420), size = v(60, 60) },
	{ name = "Home_Lake1", category = "Starter", center = v(-122, -586), size = v(60, 56) },
	{ name = "Home_Lake2", category = "Starter", center = v(-58, -586), size = v(60, 56) },
	{ name = "Home_Lake3", category = "Family", center = v(58, -586), size = v(60, 56) },
	{ name = "Home_Lake4", category = "Family", center = v(122, -586), size = v(60, 56) },
	{ name = "Home_Lake5", category = "Modern", center = v(-215, -790), size = v(60, 60) },
	{ name = "Home_Lake6", category = "Modern", center = v(-55, -896), size = v(64, 60) },
	{ name = "Home_Lake7", category = "Modern", center = v(20, -896), size = v(64, 60) },
	{ name = "Home_Lake8", category = "Apartments", center = v(175, -740), size = v(60, 64) },
	{ name = "Home_Estate1", category = "Estate", center = v(-331, -235), size = v(88, 76) },
	{ name = "Home_Estate2", category = "Estate", center = v(-475, -210), size = v(88, 70) },
	{ name = "Home_Estate3", category = "Estate", center = v(-570, -210), size = v(88, 70) },
	{ name = "Home_Estate4", category = "Estate", center = v(-665, -210), size = v(88, 70) },
	{ name = "Home_Estate5", category = "Estate", center = v(-475, -292), size = v(88, 76) },
	{ name = "Home_Estate6", category = "Estate", center = v(-570, -292), size = v(88, 76) },
	{ name = "Home_Estate7", category = "Estate", center = v(-475, -418), size = v(88, 76) },
	{ name = "Home_Estate8", category = "Estate", center = v(-570, -418), size = v(88, 76) },
	{ name = "Home_Estate9", category = "Estate", center = v(-565, -497), size = v(88, 74) },
	{ name = "Home_Estate10", category = "Estate", center = v(-660, -497), size = v(88, 74) },
}

-- The company lots between Depot Avenue and Union Street, one per player (docs/COMPANY_BASE.md). Their front is at
-- Depot Avenue; what stands where on a lot is in tools/city/BuildCityRoads.luau.
-- Middle of the gate, from the middle of the lot.
local GATE_X = 21.8
local LOTS: { Lot } = {
	{ name = "Lot_1", center = v(-392, 46), size = v(106, 72) },
	{ name = "Lot_2", center = v(-283, 46), size = v(106, 72) },
	{ name = "Lot_3", center = v(-174, 46), size = v(106, 72) },
	{ name = "Lot_4", center = v(-65, 46), size = v(106, 72) },
	{ name = "Lot_5", center = v(44, 46), size = v(106, 72) },
	{ name = "Lot_6", center = v(153, 46), size = v(106, 72) },
}

-- The lots in the order they are handed out: the quickest first drive to a home first (Route_Test measures it).
local LOT_ORDER = { "Lot_4", "Lot_3", "Lot_2", "Lot_5", "Lot_1", "Lot_6" }

-- Where the truck stops, on the road's centre line.
local SITES: { Site } = {
	{ name = "Site_MarketRow", displayName = "Market Row", district = "Commercial", center = v(320, -240) },
	{ name = "Site_CornerBakery", displayName = "Corner Bakery", district = "Commercial", center = v(380, -115) },
	{ name = "Site_ToyShop", displayName = "Toy Shop", district = "Commercial", center = v(350, -440) },
	{
		name = "Site_HarborStorefront",
		displayName = "Harbor Storefront",
		district = "Commercial",
		center = v(510, -335),
	},
	{ name = "Site_BookNook", displayName = "Book Nook", district = "Commercial", center = v(600, -240) },
	{ name = "Site_BikeShop", displayName = "Bike Shop", district = "Commercial", center = v(700, -120) },
	{ name = "Site_MusicStore", displayName = "Music Store", district = "Commercial", center = v(700, 10) },
	{ name = "Site_GardenShop", displayName = "Garden Shop", district = "Commercial", center = v(510, -135) },
	{ name = "Site_CityTower", displayName = "City Tower", district = "Downtown", center = v(250, 416) },
	{ name = "Site_HarborOffices", displayName = "Harbor Offices", district = "Downtown", center = v(510, 205) },
	{ name = "Site_TechHub", displayName = "Tech Hub", district = "Downtown", center = v(390, 480) },
	{ name = "Site_GrandTheater", displayName = "Grand Theater", district = "Downtown", center = v(50, 400) },
	{ name = "Site_CityBank", displayName = "City Bank", district = "Downtown", center = v(415, 295) },
	{ name = "Site_LawOffices", displayName = "Law Offices", district = "Downtown", center = v(605, 115) },
	{ name = "Site_NewsStudio", displayName = "News Studio", district = "Downtown", center = v(600, 295) },
	{ name = "Site_DesignLoft", displayName = "Design Loft", district = "Downtown", center = v(145, 480) },
	{ name = "Site_DepartmentStore", displayName = "Department Store", district = "Downtown", center = v(250, 545) },
	{ name = "Site_EmpireOffices", displayName = "Empire Offices", district = "Downtown", center = v(250, 697) },
	{ name = "Site_SkylineHotel", displayName = "Skyline Hotel", district = "Downtown", center = v(250, 857) },
	{ name = "Site_BrickLofts", displayName = "Brick Lofts", district = "Downtown", center = v(146, 640) },
	{ name = "Site_RadioHouse", displayName = "Radio House", district = "Downtown", center = v(403, 640) },
	{ name = "Site_ArtStudios", displayName = "Art Studios", district = "Downtown", center = v(145, 800) },
	{ name = "Site_DailyPaper", displayName = "Daily Paper", district = "Downtown", center = v(364, 800) },
	{ name = "Site_RiversideClub", displayName = "Riverside Club", district = "Downtown", center = v(359, 960) },
	{ name = "Site_NorthWarehouse", displayName = "North Warehouse", district = "Industrial", center = v(-160, 215) },
	{ name = "Site_FreightYard", displayName = "Freight Yard", district = "Industrial", center = v(-480, 215) },
	{ name = "Site_LogisticsCenter", displayName = "Logistics Center", district = "Industrial", center = v(-240, 480) },
	{ name = "Site_RailDepot", displayName = "Rail Depot", district = "Industrial", center = v(-740, 300) },
	{ name = "Site_ColdStorage", displayName = "Cold Storage", district = "Industrial", center = v(-600, 115) },
	{ name = "Site_LumberYard", displayName = "Lumber Yard", district = "Industrial", center = v(-600, 480) },
	{ name = "Site_ToolWorks", displayName = "Tool Works", district = "Industrial", center = v(-160, 380) },
	{ name = "Site_GlassWorks", displayName = "Glass Works", district = "Industrial", center = v(-400, 115) },
}

return {
	ID = "M8",
	CLASSES = CLASSES,
	SIDEWALK_TOP = SIDEWALK_TOP,
	LANES = LANES,
	SIGNALS = SIGNALS,
	ROADS = ROADS,
	TURNING_RADIUS = TURNING_RADIUS,
	TURNING_CIRCLES = TURNING_CIRCLES,
	HOMES = HOMES,
	LOTS = LOTS,
	LOT_ORDER = LOT_ORDER,
	GATE_X = GATE_X,
	SITES = SITES,
}
