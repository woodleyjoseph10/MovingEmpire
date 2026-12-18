--!strict
-- Furniture definitions. Adding a new item type = one entry here plus a template model in
-- ServerStorage.Templates (assets/Templates). Interaction code never special-cases an id.

export type FurnitureDefinition = {
	id: string,
	displayName: string,
	-- Name of the template Model in ServerStorage.Templates.
	template: string,
	-- Where the item sits relative to the carrier's HumanoidRootPart.
	carryOffset: CFrame,
	-- Half the item's height, used to rest it on the ground or a cargo slot.
	restHeight: number,
}

local DEFINITIONS: { [string]: FurnitureDefinition } = {
	CardboardBox = {
		id = "CardboardBox",
		displayName = "Cardboard Box",
		template = "CardboardBox",
		carryOffset = CFrame.new(0, 0.3, -2.2),
		restHeight = 1,
	},
	-- Box-sized variants for commercial and premium jobs (same size and handling as a box).
	OfficeCrate = {
		id = "OfficeCrate",
		displayName = "Office Crate",
		template = "OfficeCrate",
		carryOffset = CFrame.new(0, 0.3, -2.2),
		restHeight = 1,
	},
	FragileBox = {
		id = "FragileBox",
		displayName = "Fragile Box",
		template = "FragileBox",
		carryOffset = CFrame.new(0, 0.3, -2.2),
		restHeight = 1,
	},
}

local Furniture = {
	DEFINITIONS = DEFINITIONS,
	-- Max distance (studs) between a player's root part and an item/slot for an interaction.
	-- Prompts use these; the server allows SERVER_DISTANCE_TOLERANCE extra for latency.
	PICKUP_DISTANCE = 10,
	-- The front slot is ~13 studs from a player standing at the tailgate.
	SLOT_DISTANCE = 17,
	SERVER_DISTANCE_TOLERANCE = 4,
}

function Furniture.get(id: string): FurnitureDefinition?
	return DEFINITIONS[id]
end

return Furniture
