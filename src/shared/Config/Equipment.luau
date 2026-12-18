--!strict
-- Moving equipment the company can buy once each. Every effect is applied by the server:
--   payoutBonus      share added to contract pay (0.10 = +10%)
--   xpBonus          share added to contract XP
--   carrySpeedBonus  share added to walking speed while carrying an item
--   truckSpeedBonus  share added to truck top speed and acceleration
--   extraSlots       cargo slots added to every truck
-- Bonuses from equipment and employees add up (Shared.Logic.Bonuses).

export type Effect = {
	payoutBonus: number?,
	xpBonus: number?,
	carrySpeedBonus: number?,
	truckSpeedBonus: number?,
	extraSlots: number?,
}

export type EquipmentDefinition = {
	id: string,
	displayName: string,
	description: string,
	order: number,
	price: number,
	requiredLevel: number,
	effect: Effect,
}

local DEFINITIONS: { [string]: EquipmentDefinition } = {
	Dolly = {
		id = "Dolly",
		displayName = "Furniture Dolly",
		description = "Walk 15% faster while carrying.",
		order = 1,
		price = 400,
		requiredLevel = 1,
		effect = { carrySpeedBonus = 0.15 },
	},
	MovingBlankets = {
		id = "MovingBlankets",
		displayName = "Moving Blankets",
		description = "Careful handling: +10% contract pay.",
		order = 2,
		price = 900,
		requiredLevel = 2,
		effect = { payoutBonus = 0.10 },
	},
	HandTruck = {
		id = "HandTruck",
		displayName = "Hand Truck",
		description = "Walk 20% faster while carrying.",
		order = 3,
		price = 1600,
		requiredLevel = 3,
		effect = { carrySpeedBonus = 0.20 },
	},
	CargoStraps = {
		id = "CargoStraps",
		displayName = "Cargo Straps",
		description = "+1 cargo slot on every truck.",
		order = 4,
		price = 2500,
		requiredLevel = 4,
		effect = { extraSlots = 1 },
	},
	RouteGps = {
		id = "RouteGps",
		displayName = "Route Planner",
		description = "Smarter routes: +15% contract XP.",
		order = 5,
		price = 3500,
		requiredLevel = 5,
		effect = { xpBonus = 0.15 },
	},
	EngineTune = {
		id = "EngineTune",
		displayName = "Engine Tune-Up",
		description = "Trucks get +10% top speed and acceleration.",
		order = 6,
		price = 5000,
		requiredLevel = 6,
		effect = { truckSpeedBonus = 0.10 },
	},
	CargoOrganizer = {
		id = "CargoOrganizer",
		displayName = "Cargo Organizer",
		description = "+1 more cargo slot on every truck.",
		order = 7,
		price = 8000,
		requiredLevel = 8,
		effect = { extraSlots = 1 },
	},
	PremiumPadding = {
		id = "PremiumPadding",
		displayName = "Premium Padding",
		description = "White-glove service: +15% contract pay.",
		order = 8,
		price = 12000,
		requiredLevel = 10,
		effect = { payoutBonus = 0.15 },
	},
}

local Equipment = {
	DEFINITIONS = DEFINITIONS,
	-- Walking speed without and with an item (before carry bonuses), and the carry cap.
	WALK_SPEED = 16,
	CARRY_WALK_SPEED = 12,
	MAX_CARRY_WALK_SPEED = 19,
}

function Equipment.get(id: string): EquipmentDefinition?
	return DEFINITIONS[id]
end

function Equipment.list(): { EquipmentDefinition }
	local list: { EquipmentDefinition } = {}
	for _, definition in DEFINITIONS do
		table.insert(list, definition)
	end
	table.sort(list, function(a: EquipmentDefinition, b: EquipmentDefinition): boolean
		return a.order < b.order
	end)
	return list
end

return Equipment
