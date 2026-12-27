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
	-- Items stack on a property's spots up to this many high.
	MAX_STACK = 3,
}

function Contracts.get(id: string): ContractTemplate?
	return byId[id]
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
