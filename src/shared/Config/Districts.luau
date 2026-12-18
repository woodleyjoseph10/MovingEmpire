--!strict
-- Operating districts. A district is unlocked by reaching its level and buying its operating
-- permit (Residential is open from the start). Contract tiers pick up in one district; the
-- job sites (Workspace.District properties and destinations) say which district they are in
-- through their District attribute, or PROPERTY_DISTRICTS below for the hand-built houses.

export type DistrictDefinition = {
	id: string,
	displayName: string,
	description: string,
	order: number,
	requiredLevel: number,
	permitCost: number,
	color: Color3,
}

local DEFINITIONS: { [string]: DistrictDefinition } = {
	Residential = {
		id = "Residential",
		displayName = "Residential District",
		description = "Quiet streets and family homes. Where every mover starts.",
		order = 1,
		requiredLevel = 1,
		permitCost = 0,
		color = Color3.fromRGB(110, 200, 120),
	},
	Commercial = {
		id = "Commercial",
		displayName = "Commercial District",
		description = "Shops and storefronts. Crate jobs with better pay.",
		order = 2,
		requiredLevel = 4,
		permitCost = 2500,
		color = Color3.fromRGB(80, 150, 235),
	},
	Downtown = {
		id = "Downtown",
		displayName = "Downtown",
		description = "Office towers. Big relocations, big trucks.",
		order = 3,
		requiredLevel = 6,
		permitCost = 6000,
		color = Color3.fromRGB(175, 110, 235),
	},
	Industrial = {
		id = "Industrial",
		displayName = "Industrial District",
		description = "Warehouses and freight yards. The heaviest hauls.",
		order = 4,
		requiredLevel = 9,
		permitCost = 12000,
		color = Color3.fromRGB(240, 150, 60),
	},
	PremiumEstates = {
		id = "PremiumEstates",
		displayName = "Premium Estates",
		description = "Luxury homes. Fragile items and the best pay in town.",
		order = 5,
		requiredLevel = 12,
		permitCost = 20000,
		color = Color3.fromRGB(235, 200, 80),
	},
}

local Districts = {
	DEFINITIONS = DEFINITIONS,
	DEFAULT_ID = "Residential",
	-- Hand-built job sites in the place file that are not in the default district.
	PROPERTY_DISTRICTS = {
		House_05 = "PremiumEstates",
		House_06 = "PremiumEstates",
	} :: { [string]: string },
}

function Districts.get(id: string): DistrictDefinition?
	return DEFINITIONS[id]
end

function Districts.list(): { DistrictDefinition }
	local list: { DistrictDefinition } = {}
	for _, definition in DEFINITIONS do
		table.insert(list, definition)
	end
	table.sort(list, function(a: DistrictDefinition, b: DistrictDefinition): boolean
		return a.order < b.order
	end)
	return list
end

return Districts
