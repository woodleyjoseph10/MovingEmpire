--!strict
-- Contract templates, one per job type. Adding a job type = one entry in TEMPLATES (and job
-- sites in its district); ContractSystem needs no change.
--
-- A template is offered to everyone but can only be accepted when the company has reached
-- requiredLevel, unlocked the template's district, and has a truck with at least as many
-- cargo slots as the job has items (all items travel in one trip).
-- Pay = basePay + payPerItem * items + payPerStud * pickup-to-drop-off distance, before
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

local TEMPLATES: { ContractTemplate } = {
	STARTER,
	{
		id = "NeighborhoodMove",
		title = "Neighborhood Move",
		description = "3 boxes across town. Pays for the distance.",
		order = 2,
		tier = "Residential",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 2,
		items = { { furnitureId = "CardboardBox", count = 3 } },
		basePay = 200,
		payPerItem = 50,
		payPerStud = 0.4,
		xp = 35,
	},
	{
		id = "FamilyMove",
		title = "Family Move",
		description = "A whole family home: 5 boxes. Needs a 5-slot truck.",
		order = 3,
		tier = "Professional",
		district = "Residential",
		destinationDistrict = nil,
		requiredLevel = 3,
		items = { { furnitureId = "CardboardBox", count = 5 } },
		basePay = 300,
		payPerItem = 60,
		payPerStud = 0.5,
		xp = 60,
	},
	{
		id = "ShopRelocation",
		title = "Shop Relocation",
		description = "4 stock crates and 2 boxes from a storefront.",
		order = 4,
		tier = "Commercial",
		district = "Commercial",
		destinationDistrict = nil,
		requiredLevel = 4,
		items = { { furnitureId = "OfficeCrate", count = 4 }, { furnitureId = "CardboardBox", count = 2 } },
		basePay = 450,
		payPerItem = 70,
		payPerStud = 0.5,
		xp = 90,
	},
	{
		id = "OfficeMove",
		title = "Office Move",
		description = "8 crates from an office tower to a new office.",
		order = 5,
		tier = "Commercial",
		district = "Downtown",
		destinationDistrict = nil,
		requiredLevel = 6,
		items = { { furnitureId = "OfficeCrate", count = 8 } },
		basePay = 600,
		payPerItem = 80,
		payPerStud = 0.6,
		xp = 140,
	},
	{
		id = "WarehouseHaul",
		title = "Warehouse Haul",
		description = "10 crates out of a warehouse. Needs a big truck.",
		order = 6,
		tier = "Commercial",
		district = "Industrial",
		destinationDistrict = nil,
		requiredLevel = 9,
		items = { { furnitureId = "OfficeCrate", count = 6 }, { furnitureId = "CardboardBox", count = 4 } },
		basePay = 800,
		payPerItem = 90,
		payPerStud = 0.6,
		xp = 210,
	},
	{
		id = "EstateMove",
		title = "Estate Move",
		description = "9 fragile boxes from a luxury home. Premium pay.",
		order = 7,
		tier = "Premium",
		district = "PremiumEstates",
		destinationDistrict = "Residential",
		requiredLevel = 12,
		items = { { furnitureId = "FragileBox", count = 6 }, { furnitureId = "CardboardBox", count = 3 } },
		basePay = 1200,
		payPerItem = 140,
		payPerStud = 0.8,
		xp = 320,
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
