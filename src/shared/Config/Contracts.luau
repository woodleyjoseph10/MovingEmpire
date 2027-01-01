--!strict
-- Contract templates, one per job type. Adding a job type = one entry in TEMPLATES (and job
-- sites in its district); ContractSystem needs no change.
--
-- A template is offered to everyone but can only be accepted when the company has reached
-- requiredLevel, unlocked the template's district, and its selected truck can pack every item
-- (all items travel in one trip; Shared.Logic.CargoLayout).
-- Pay = basePay + payPerItem * (sum of item payWeights) + payPerStud * pickup-to-drop-off distance, before
-- equipment and employee bonuses (Shared.Logic.ContractLogic / Bonuses).

export type ContractItem = {
	furnitureId: string,
	count: number,
}

export type Tier = "Residential" | "Professional" | "Commercial" | "Premium"

export type ContractTemplate = {
	id: string,
	title: string,
	description: string,
	order: number,
	tier: Tier,
	-- Where the items are picked up (Shared.Config.Districts id).
	district: string,
	-- Where they are delivered; nil = the same district.
	destinationDistrict: string?,
	requiredLevel: number,
	items: { ContractItem },
	basePay: number,
	payPerItem: number,
	payPerStud: number,
	xp: number,
}

local STARTER: ContractTemplate = {
	id = "StarterMove",
	title = "Starter Move",
	description = "Move 3 boxes to a new home.",
	order = 1,
	tier = "Residential",
	district = "Residential",
	destinationDistrict = nil,
	requiredLevel = 1,
	items = { { furnitureId = "CardboardBox", count = 3 } },
	basePay = 150,
	payPerItem = 50,
	payPerStud = 0,
	xp = 25,
}

local function n(furnitureId: string, count: number): ContractItem
	return { furnitureId = furnitureId, count = count }
end

local TEMPLATES: { ContractTemplate } = {
	STARTER,
	-- Three small jobs that fit the Starter Truck, until the first bigger one.
	{
		id = "BoxRun",
		title = "Box Run",
		description = "A packed-up room: 6 boxes. Fits your Starter Truck.",
		order = 2,
		tier = "Residential",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 1,
		items = { n("CardboardBox", 6) },
		basePay = 150,
		payPerItem = 32,
		payPerStud = 0.05,
		xp = 30,
	},
	{
		id = "StudioMove",
		title = "Studio Move",
		description = "First furniture: a coffee table, an armchair and 4 boxes. Fits your Starter Truck.",
		order = 3,
		tier = "Residential",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 1,
		items = { n("CoffeeTable", 1), n("Armchair", 1), n("CardboardBox", 4) },
		basePay = 170,
		payPerItem = 32,
		payPerStud = 0.07,
		xp = 34,
	},
	{
		id = "BedroomMove",
		title = "Bedroom Move",
		description = "A dresser, an armchair and 5 boxes. Fills your Starter Truck.",
		order = 4,
		tier = "Residential",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 2,
		items = { n("Dresser", 1), n("Armchair", 1), n("CardboardBox", 5) },
		basePay = 190,
		payPerItem = 36,
		payPerStud = 0.09,
		xp = 40,
	},
	{
		id = "NeighborhoodMove",
		title = "Neighborhood Move",
		description = "A living room: sofa, armchair and 4 boxes. Needs a van.",
		order = 5,
		tier = "Residential",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 2,
		items = { n("Sofa", 1), n("Armchair", 1), n("CardboardBox", 4) },
		basePay = 200,
		payPerItem = 45,
		payPerStud = 0.17,
		xp = 45,
	},
	{
		id = "FamilyMove",
		title = "Family Move",
		description = "A whole family home: sofa, bed, dresser, armchair and 6 boxes. Needs a Box Truck.",
		order = 6,
		tier = "Professional",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 3,
		items = { n("Bed", 1), n("Sofa", 1), n("Armchair", 1), n("Dresser", 1), n("CardboardBox", 6) },
		basePay = 300,
		payPerItem = 50,
		payPerStud = 0.21,
		xp = 80,
	},
	{
		id = "ShopRelocation",
		title = "Shop Relocation",
		description = "Stock crates, a desk, a bookshelf and a filing cabinet from a storefront.",
		order = 7,
		tier = "Commercial",
		district = "Commercial",
		destinationDistrict = nil,
		requiredLevel = 4,
		items = {
			n("Desk", 1),
			n("Bookshelf", 1),
			n("FilingCabinet", 1),
			n("OfficeCrate", 4),
			n("CardboardBox", 2),
		},
		basePay = 450,
		payPerItem = 60,
		payPerStud = 0.5,
		xp = 100,
	},
	{
		id = "OfficeMove",
		title = "Office Relocation",
		description = "Desks, office chairs, filing cabinets and crates for a new office.",
		order = 8,
		tier = "Commercial",
		district = "Downtown",
		destinationDistrict = nil,
		requiredLevel = 6,
		items = { n("Desk", 4), n("DiningChair", 4), n("FilingCabinet", 2), n("OfficeCrate", 6) },
		basePay = 600,
		payPerItem = 55,
		payPerStud = 0.385,
		xp = 160,
	},
	{
		id = "WarehouseHaul",
		title = "Appliance Haul",
		description = "Fridges, washers, stoves and crates out of a warehouse. Needs a Large Mover.",
		order = 9,
		tier = "Commercial",
		district = "Industrial",
		destinationDistrict = nil,
		requiredLevel = 9,
		items = {
			n("Refrigerator", 2),
			n("WashingMachine", 2),
			n("Stove", 2),
			n("OfficeCrate", 8),
			n("CardboardBox", 6),
		},
		basePay = 800,
		payPerItem = 60,
		payPerStud = 0.41,
		xp = 230,
	},
	{
		id = "EstateMove",
		title = "Estate Move",
		description = "A luxury home, room by room: sofas, bed, wardrobe, dining set and fragile boxes. Needs the Heavy Hauler.",
		order = 10,
		tier = "Premium",
		district = "PremiumEstates",
		destinationDistrict = "Residential",
		requiredLevel = 12,
		items = {
			n("Sofa", 2),
			n("Bed", 1),
			n("Armchair", 2),
			n("Wardrobe", 1),
			n("DiningTable", 1),
			n("DiningChair", 4),
			n("FragileBox", 6),
		},
		basePay = 1200,
		payPerItem = 90,
		payPerStud = 0.38,
		xp = 360,
	},
}

-- The other versions of each job type: after a finished job the next one takes its place on the Job Board
-- (Server.Logic.JobBoard). `items` nil = the same load. A version fits the same trucks and pays about the same
-- (JobBoard_Test). In homes, pieces a house does not show may block the way (bookshelf, desk, second bed), and so may a
-- big dining set that stays: after a change here run tools/city/CheckHomeJobs.
type Version = { title: string, description: string, items: { ContractItem }? }
local VERSIONS: { [string]: { Version } } = {
	StarterMove = {
		{ title = "Dorm Drop-Off", description = "A student's 3 boxes to a first home." },
		{ title = "Attic Clear-Out", description = "3 boxes that were up in the attic for years." },
		{ title = "Storage Pickup", description = "The last 3 boxes that stayed behind." },
		{ title = "Hobby Box Move", description = "3 boxes full of paint, yarn and model trains." },
	},
	BoxRun = {
		{
			title = "Garage Clear-Out",
			description = "Tools and old toys: 7 boxes. Fits your Starter Truck.",
			items = { n("CardboardBox", 7) },
		},
		{
			title = "Kitchen Pack-Up",
			description = "4 boxes and 2 fragile ones with the plates. Fits your Starter Truck.",
			items = { n("CardboardBox", 4), n("FragileBox", 2) },
		},
		{ title = "Book Lover's Move", description = "A whole library, packed: 6 boxes. Fits your Starter Truck." },
		{
			title = "Toy Room Move",
			description = "6 boxes of toys, and not one may be forgotten. Fits your Starter Truck.",
		},
	},
	StudioMove = {
		{
			title = "Loft Move",
			description = "A coffee table, an armchair and 5 boxes. Fits your Starter Truck.",
			items = { n("CoffeeTable", 1), n("Armchair", 1), n("CardboardBox", 5) },
		},
		{
			title = "Reading Nook Move",
			description = "An armchair, a coffee table, 2 boxes and 2 fragile ones. Fits your Starter Truck.",
			items = { n("Armchair", 1), n("CoffeeTable", 1), n("CardboardBox", 2), n("FragileBox", 2) },
		},
		{
			title = "Movie Night Move",
			description = "A TV stand, a coffee table and 5 boxes. Fits your Starter Truck.",
			items = { n("TVStand", 1), n("CoffeeTable", 1), n("CardboardBox", 5) },
		},
		{
			title = "First Apartment",
			description = "A dresser, a coffee table and 4 boxes. Fits your Starter Truck.",
			items = { n("Dresser", 1), n("CoffeeTable", 1), n("CardboardBox", 4) },
		},
	},
	BedroomMove = {
		{
			title = "Guest Room Move",
			description = "A dresser, an armchair, 3 boxes and 2 fragile ones. Fills your Starter Truck.",
			items = { n("Dresser", 1), n("Armchair", 1), n("CardboardBox", 3), n("FragileBox", 2) },
		},
		{
			title = "Teen Room Move",
			description = "A dresser, a TV stand and 6 boxes. Fills your Starter Truck.",
			items = { n("Dresser", 1), n("TVStand", 1), n("CardboardBox", 6) },
		},
		{
			title = "Nursery Move",
			description = "A dresser, a coffee table and 6 boxes. Fills your Starter Truck.",
			items = { n("Dresser", 1), n("CoffeeTable", 1), n("CardboardBox", 6) },
		},
		{
			title = "Grandma's Room Move",
			description = "A dresser, a coffee table, 4 boxes and 2 fragile ones. Fills your Starter Truck.",
			items = { n("Dresser", 1), n("CoffeeTable", 1), n("CardboardBox", 4), n("FragileBox", 2) },
		},
	},
	NeighborhoodMove = {
		{
			title = "Living Room Move",
			description = "A sofa, a coffee table, a TV stand and 4 boxes. Needs a van.",
			items = { n("Sofa", 1), n("CoffeeTable", 1), n("TVStand", 1), n("CardboardBox", 4) },
		},
		{
			title = "TV Lounge Move",
			description = "A sofa, an armchair, a TV stand and 3 boxes. Needs a van.",
			items = { n("Sofa", 1), n("Armchair", 1), n("TVStand", 1), n("CardboardBox", 3) },
		},
		{
			title = "Next Door Move",
			description = "A sofa, an armchair, a coffee table and 3 boxes, just around the corner. Needs a van.",
			items = { n("Sofa", 1), n("Armchair", 1), n("CoffeeTable", 1), n("CardboardBox", 3) },
		},
		{
			title = "Dining Room Move",
			description = "A dining table, an armchair and 5 boxes. Needs a van.",
			items = { n("DiningTable", 1), n("Armchair", 1), n("CardboardBox", 5) },
		},
	},
	FamilyMove = {
		{
			title = "Townhouse Move",
			description = "A family's sofa, bed, armchair, coffee table and 6 boxes. Needs a Box Truck.",
			items = { n("Bed", 1), n("Sofa", 1), n("Armchair", 1), n("CoffeeTable", 1), n("CardboardBox", 6) },
		},
		{
			title = "Cottage Move",
			description = "A sofa, bed, dresser, coffee table and 6 boxes. Needs a Box Truck.",
			items = { n("Bed", 1), n("Sofa", 1), n("Dresser", 1), n("CoffeeTable", 1), n("CardboardBox", 6) },
		},
		{
			title = "Grandparents' Move",
			description = "A bed, a dining table, a dresser and 8 boxes of memories. Needs a Box Truck.",
			items = { n("Bed", 1), n("DiningTable", 1), n("Dresser", 1), n("CardboardBox", 8) },
		},
		{
			title = "Corner House Move",
			description = "A bed, a dining table, a coffee table and 8 boxes. Needs a Box Truck.",
			items = { n("Bed", 1), n("DiningTable", 1), n("CoffeeTable", 1), n("CardboardBox", 8) },
		},
	},
	ShopRelocation = {
		{
			title = "Bookshop Move",
			description = "Three bookshelves, crates and boxes full of books.",
			items = { n("Bookshelf", 3), n("OfficeCrate", 2), n("CardboardBox", 4) },
		},
		{
			title = "Café Move",
			description = "Two coffee tables, chairs and 6 boxes of cups from a small café.",
			items = { n("CoffeeTable", 2), n("DiningChair", 2), n("CardboardBox", 6) },
		},
		{
			title = "Pop-Up Shop Move",
			description = "A counter, a shelf and a lot of stock crates.",
			items = { n("Desk", 1), n("Bookshelf", 1), n("OfficeCrate", 6), n("CardboardBox", 2) },
		},
		{
			title = "Record Store Move",
			description = "Two shelves, a filing cabinet, crates and boxes of records.",
			items = { n("Bookshelf", 2), n("FilingCabinet", 1), n("OfficeCrate", 4), n("CardboardBox", 3) },
		},
	},
	OfficeMove = {
		{
			title = "Design Studio Move",
			description = "Desks, chairs, bookshelves and crates for a design studio.",
			items = { n("Desk", 4), n("DiningChair", 4), n("Bookshelf", 2), n("OfficeCrate", 4) },
		},
		{
			title = "Law Firm Move",
			description = "Desks, chairs and four filing cabinets full of cases.",
			items = { n("Desk", 3), n("DiningChair", 4), n("FilingCabinet", 4), n("OfficeCrate", 6) },
		},
		{
			title = "Call Center Move",
			description = "Five desks, five chairs and crates of phones.",
			items = { n("Desk", 5), n("DiningChair", 5), n("OfficeCrate", 6) },
		},
		{
			title = "Newsroom Move",
			description = "Desks, chairs, a TV stand and crates of old newspapers.",
			items = { n("Desk", 4), n("DiningChair", 4), n("TVStand", 1), n("OfficeCrate", 7) },
		},
	},
	WarehouseHaul = {
		{
			title = "Laundromat Haul",
			description = "Six washing machines, crates and boxes. Needs a Large Mover.",
			items = { n("WashingMachine", 6), n("OfficeCrate", 8), n("CardboardBox", 6) },
		},
		{
			title = "Restaurant Kitchen Haul",
			description = "Three fridges, three stoves and the kitchen's crates. Needs a Large Mover.",
			items = { n("Refrigerator", 3), n("Stove", 3), n("OfficeCrate", 8), n("CardboardBox", 6) },
		},
		{
			title = "Showroom Haul",
			description = "Fridges, washers and stoves straight from a showroom. Needs a Large Mover.",
			items = {
				n("Refrigerator", 2),
				n("WashingMachine", 2),
				n("Stove", 3),
				n("OfficeCrate", 5),
				n("CardboardBox", 5),
			},
		},
		{
			title = "Cold Storage Haul",
			description = "Four fridges, crates and boxes. Needs a Large Mover.",
			items = { n("Refrigerator", 4), n("OfficeCrate", 8), n("CardboardBox", 7) },
		},
	},
	EstateMove = {
		{
			title = "Mansion Move",
			description = "A mansion's sofas, armchairs, bed, dining table, TV stand and fragile boxes. Needs the Heavy Hauler.",
			items = {
				n("Sofa", 2),
				n("Bed", 1),
				n("Armchair", 2),
				n("DiningTable", 1),
				n("TVStand", 1),
				n("FragileBox", 10),
			},
		},
		{
			title = "Villa Move",
			description = "A villa's sofas, bed, dresser, dining set and fragile boxes. Needs the Heavy Hauler.",
			items = {
				n("Sofa", 2),
				n("Bed", 1),
				n("Armchair", 2),
				n("Dresser", 1),
				n("DiningTable", 1),
				n("DiningChair", 4),
				n("FragileBox", 6),
			},
		},
		{
			title = "Art Collector's Move",
			description = "Sofas, armchairs, a wardrobe and 11 fragile boxes of art. Needs the Heavy Hauler.",
			items = {
				n("Sofa", 2),
				n("Armchair", 2),
				n("Wardrobe", 1),
				n("Dresser", 1),
				n("DiningTable", 1),
				n("FragileBox", 11),
			},
		},
		{
			title = "Country House Move",
			description = "Sofas, bed, dining set, TV stand and fragile boxes. Needs the Heavy Hauler.",
			items = {
				n("Sofa", 2),
				n("Bed", 1),
				n("DiningTable", 1),
				n("DiningChair", 4),
				n("TVStand", 1),
				n("Dresser", 1),
				n("FragileBox", 7),
			},
		},
	},
}

local byId: { [string]: ContractTemplate } = {}
for _, template in TEMPLATES do
	assert(byId[template.id] == nil, `duplicate contract template {template.id}`)
	byId[template.id] = template
end

local Contracts = {
	STARTER = STARTER,
	TEMPLATES = TEMPLATES,
	-- Seconds the completed delivery stays visible before the job is cleaned up.
	COMPLETION_CLEANUP_SECONDS = 6,
	-- Percent of a job's pay that comes while loading, a little for each item. A rating can cost up to 40 percent.
	LOADING_PERCENT = 20,
	-- Items stack on a property's spots up to this many high.
	MAX_STACK = 3,
	-- Seconds until a new job takes the place of a finished one.
	NEW_JOB_MIN = 180,
	NEW_JOB_MAX = 300,
}

function Contracts.get(id: string): ContractTemplate?
	return byId[id]
end

function Contracts.versionCount(id: string): number
	return 1 + #(VERSIONS[id] or {})
end

-- The template with the name, text and load of its `number`-th version (1 = the template itself).
function Contracts.version(id: string, number: number): ContractTemplate?
	local template = byId[id]
	local version = (VERSIONS[id] or {})[number - 1]
	if template == nil or version == nil then
		return template
	end
	local result = table.clone(template)
	result.title = version.title
	result.description = version.description
	result.items = version.items or template.items
	return result
end

-- Templates in job-board order.
function Contracts.list(): { ContractTemplate }
	local list = table.clone(TEMPLATES)
	table.sort(list, function(a: ContractTemplate, b: ContractTemplate): boolean
		return a.order < b.order
	end)
	return list
end

return Contracts
