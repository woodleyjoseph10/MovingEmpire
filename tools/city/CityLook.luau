--!strict
-- The look of the city's surfaces (docs/STYLE_GUIDE.md): one place for colours and materials. Bright, clean and plain:
-- every surface is one flat colour, the shapes do the rest. The models share one 8 x 8 colour sheet, so one small image
-- re-colours all of them without a new upload.

local rgb = Color3.fromRGB

local CityLook = {}

-- The colour sheet of all models: assets/blender/palette_m7.png, written by lib/me_kit.py from its VIVID colours on every
-- export. Change a colour there, upload that one image and put its id here; the models need no new upload.
local SHEET = "rbxassetid://127617520256483"

-- Gives a model that uses the colour sheet the new colours. The trucks have sheets of their own (attribute OwnColors).
function CityLook.dress(part: MeshPart)
	if part.TextureID ~= "" and not part:GetAttribute("OwnColors") then
		part.TextureID = SHEET
	end
end

local PLAIN = Enum.Material.SmoothPlastic
export type Surface = { material: Enum.Material, color: Color3 }
local function plain(r: number, g: number, b: number): Surface
	return { material = PLAIN, color = rgb(r, g, b) }
end

-- Paving and asphalt have a light grain (and sound right underfoot). The built-in textures darken their colour, so these
-- are brighter than what you see. Lawns are plaster, which is matte, so the sun leaves no glare; tufts of grass stand on
-- them (DressLawns).
CityLook.GROUND = {
	road = { material = Enum.Material.Asphalt, color = rgb(196, 202, 212) },
	alley = { material = Enum.Material.Asphalt, color = rgb(214, 219, 227) },
	walk = { material = Enum.Material.Concrete, color = rgb(250, 247, 240) },
	kerb = plain(222, 222, 218),
	path = { material = Enum.Material.Concrete, color = rgb(255, 246, 226) },
	-- Downtown: a little cooler, so the blocks read as one place.
	cityWalk = { material = Enum.Material.Concrete, color = rgb(238, 240, 246) },
	cityKerb = plain(214, 217, 222),
	-- Mown lawns are a little fresher than the land around them.
	lawn = { material = Enum.Material.Plaster, color = rgb(142, 200, 114) },
	ground = { material = Enum.Material.Plaster, color = rgb(134, 192, 110) },
	-- The ground under the woods.
	meadow = { material = Enum.Material.Plaster, color = rgb(124, 182, 104) },
	play = plain(224, 170, 116),
	yard = { material = Enum.Material.Concrete, color = rgb(222, 224, 228) },
} :: { [string]: Surface }

-- One wall colour per building; neighbours never share one. Orange and white with blue belong to the company.
local WALLS: { [string]: Surface } = {
	Bakery = plain(226, 168, 154),
	Walkup = plain(225, 196, 148),
	Bookshop = plain(132, 188, 117),
	Deli = plain(116, 189, 169),
	Cinema = plain(197, 89, 78),
	Hotel = plain(181, 167, 228),
	Pizzeria = plain(218, 192, 104),
	Florist = plain(225, 145, 160),
	Bank = plain(233, 223, 204),
	Townhouse = plain(218, 123, 104),
	ToyShop = plain(99, 145, 214),
	Hardware = plain(132, 188, 117),
	Barber = plain(228, 229, 232),
	Apartments = plain(223, 174, 133),
	Gym = plain(225, 145, 160),
	IceCream = plain(116, 189, 169),
	FireStation = plain(197, 89, 78),
	Diner = plain(87, 175, 177),
	MusicStore = plain(135, 117, 202),
	Laundry = plain(218, 192, 104),
	Loft = plain(218, 123, 104),
	Market = plain(233, 223, 204),
	CityTower = plain(196, 214, 228),
	HarborOffices = plain(228, 229, 232),
	TechHub = plain(228, 229, 232),
	RoundTower = plain(225, 196, 148),
	PlazaTower = plain(181, 167, 228),
	Museum = plain(233, 223, 204),
	NorthWarehouse = plain(116, 189, 169),
	FreightYard = plain(228, 229, 232),
	LogisticsCenter = plain(228, 229, 232),
	RailDepot = plain(218, 123, 104),
	ColdStorage = plain(138, 188, 224),
	LumberYard = plain(197, 89, 78),
	ToolWorks = plain(223, 174, 133),
	GlassWorks = plain(233, 223, 204),
	PowerPlant = plain(209, 212, 220),
	SodaFactory = plain(218, 192, 104),
	GasStation = plain(228, 229, 232),
	HQ = plain(207, 113, 45),
	FleetGarage = plain(228, 229, 232),
	DepotGarage = plain(207, 113, 45),
	HarborStore = plain(99, 145, 214),
	BikeShop = plain(213, 136, 76),
	LawOffices = plain(225, 196, 148),
	NewsStudio = plain(135, 117, 202),
	Pharmacy = plain(132, 188, 117),
	Arcade = plain(135, 117, 202),
	PetShop = plain(223, 174, 133),
	Supermarket = plain(218, 123, 104),
	Library = plain(225, 196, 148),
	Clinic = plain(196, 214, 228),
	Tailor = plain(225, 145, 160),
	TeaHouse = plain(132, 188, 117),
	BroadwayStore = plain(218, 123, 104),
	VioletHouse = plain(181, 167, 228),
	BlueGable = plain(138, 188, 224),
	ClayStack = plain(213, 136, 76),
	StoopLofts = plain(226, 168, 154),
	SunstoneTower = plain(225, 196, 148),
	BalconyFlats = plain(225, 145, 160),
	MintHouse = plain(116, 189, 169),
	MetroOffices = plain(209, 212, 220),
	RubyHouse = plain(197, 89, 78),
	RadioHouse = plain(223, 174, 133),
	GoldenArcade = plain(218, 192, 104),
	EmpireOffices = plain(233, 223, 204),
	CornerGlass = plain(207, 113, 45),
	LanternHouse = plain(218, 123, 104),
	PetitHotel = plain(225, 196, 148),
	ArtStudios = plain(135, 117, 202),
	FernCourt = plain(132, 188, 117),
	FinTower = plain(99, 145, 214),
	Meridian = plain(228, 229, 232),
	PalaceHall = plain(218, 192, 104),
	TwinGables = plain(107, 126, 167),
	BayFlats = plain(226, 168, 154),
	DailyPaper = plain(223, 174, 133),
	ParkHouse = plain(87, 175, 177),
	SkylineHotel = plain(223, 174, 133),
	CopperSpire = plain(233, 223, 204),
	PrintWorks = plain(61, 149, 141),
	IvyHouse = plain(197, 89, 78),
	Bookbinders = plain(225, 196, 148),
	DrumHouse = plain(228, 229, 232),
	SlateTower = plain(107, 126, 167),
	WaveTower = plain(196, 214, 228),
	Academy = plain(218, 123, 104),
	WeaveHouse = plain(213, 136, 76),
	PostOffice = plain(138, 188, 224),
	RiversideClub = plain(116, 189, 169),
	MarketHall = plain(225, 145, 160),
	TurnHouse = plain(99, 145, 214),
}

function CityLook.wall(design: string): Surface
	return assert(WALLS[design], `{design} has no wall in CityLook`)
end

-- The colours in the home plans are the first, bright ones: a little calmer and deeper, so a street is easy on the eyes.
function CityLook.rich(color: Color3): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s * (1 - 0.14 * s), v * (0.93 - 0.13 * s))
end

-- A home: one wall colour.
function CityLook.siding(paint: Color3): Surface
	return { material = PLAIN, color = CityLook.rich(paint) }
end

function CityLook.cover(part: BasePart, surface: Surface)
	part.Material, part.Color = surface.material, surface.color
end

export type Area = "Homes" | "Estates" | "Shops" | "Downtown" | "Works"

-- The character of a place on the map: decides its trees, planting and lamps.
function CityLook.area(at: Vector3): Area
	if at.X > 0 and at.Z > 85 then
		return "Downtown"
	elseif at.X > 250 then
		return "Shops"
	elseif at.Z > -30 then
		return "Works"
	end
	return if at.X < -292 then "Estates" else "Homes"
end

-- Some kinds stand more than once in a list: they grow there more often.
local TREES: { [Area]: { string } } = {
	Homes = { "Oak", "Birch", "Oak", "Blossom", "Elm" },
	Estates = { "Cypress", "Oak", "Cypress", "Blossom", "Pine" },
	Shops = { "Elm", "Birch", "Elm", "Oak" },
	Downtown = { "Elm" },
	Works = { "Pine", "Birch", "Pine", "Oak" },
}
-- The first planting set -> what grows there now, and how much larger it stands.
local PLANTS: { [string]: { any } } = {
	PicketFence = { "PicketRow", 1 },
	Planter = { "StonePlanter", 1 },
	Hedge = { "HedgeRow", 0.94 },
	ShrubPot = { "RoundPlanter", 1 },
}

-- `at` decides, so a rebuilt city always grows the same trees.
function CityLook.plant(name: string, at: Vector3): (string, number)
	local pick = math.floor(math.abs(at.X * 7.3 + at.Z * 3.1))
	if name == "TreeStreet" then
		local kinds = TREES[CityLook.area(at)]
		return kinds[pick % #kinds + 1], 1.06
	elseif name == "Topiary" then
		if CityLook.area(at) == "Estates" then
			return "Cypress", 0.62
		end
		return ({ "Boxwood", "Hydrangea" })[pick % 2 + 1], 0.8
	end
	local plant = PLANTS[name]
	if plant then
		return plant[1], plant[2]
	end
	return name, 1
end

-- Old iron lanterns downtown and on the estates, tall street lights elsewhere.
function CityLook.lamp(at: Vector3): string
	local area = CityLook.area(at)
	return if area == "Downtown" or area == "Estates" then "Lantern" else "StreetLamp"
end

return CityLook
