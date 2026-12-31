--!strict
-- Moving equipment the company can buy once each. Every effect is applied by the server:
--   payoutBonus      share added to contract pay (0.10 = +10%)
--   xpBonus          share added to contract XP
--   carrySpeedBonus  share added to walking speed while carrying an item
--   truckSpeedBonus  share added to truck top speed and acceleration
--   extraStack       boxes stack this many layers higher, up to the truck's roof (Vehicles `cargo.maxStack`)
--   towSeconds       the next free tow comes this much sooner (Dispatcher)
-- The Dolly and Hand Truck are also tools: owning one lets you roll the furniture that names it
-- (Shared.Config.Furniture `tool`) at nearly full speed instead of carrying it slowly.
-- Bonuses from equipment and employees add up (Shared.Logic.Bonuses).

export type Effect = {
	payoutBonus: number?,
	xpBonus: number?,
	carrySpeedBonus: number?,
	truckSpeedBonus: number?,
	extraStack: number?,
	towSeconds: number?,
}

export type EquipmentDefinition = {
	id: string,
	-- Name in Shared.Config.Icons.
	icon: string,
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
		icon = "flatDolly",
		displayName = "Furniture Dolly",
		description = "Roll sofas, beds, dressers and tables at nearly full speed. +15% carry speed.",
		order = 1,
		price = 400,
		requiredLevel = 1,
		effect = { carrySpeedBonus = 0.15 },
	},
	MovingBlankets = {
		id = "MovingBlankets",
		icon = "blankets",
		displayName = "Moving Blankets",
		description = "Careful handling: +10% contract pay.",
		order = 2,
		price = 900,
		requiredLevel = 2,
		effect = { payoutBonus = 0.10 },
	},
	HandTruck = {
		id = "HandTruck",
		icon = "dolly",
		displayName = "Hand Truck",
		description = "Wheel fridges, washers, stoves and cabinets at nearly full speed. +20% carry speed.",
		order = 3,
		price = 1600,
		requiredLevel = 3,
		effect = { carrySpeedBonus = 0.20 },
	},
	CargoStraps = {
		id = "CargoStraps",
		icon = "straps",
		displayName = "Cargo Straps",
		description = "Strap boxes one layer higher in every truck.",
		order = 4,
		price = 2500,
		requiredLevel = 4,
		effect = { extraStack = 1 },
	},
	RouteGps = {
		id = "RouteGps",
		icon = "route",
		displayName = "Route Planner",
		description = "Smarter routes: +15% contract XP.",
		order = 5,
		price = 3500,
		requiredLevel = 5,
		effect = { xpBonus = 0.15 },
	},
	EngineTune = {
		id = "EngineTune",
		icon = "engine",
		displayName = "Engine Tune-Up",
		description = "Trucks get +10% top speed and acceleration.",
		order = 6,
		price = 5000,
		requiredLevel = 6,
		effect = { truckSpeedBonus = 0.10 },
	},
	CargoOrganizer = {
		id = "CargoOrganizer",
		icon = "shelf",
		displayName = "Cargo Organizer",
		description = "Everything sorted and easy to unpack: +10% contract pay.",
		order = 7,
		price = 8000,
		requiredLevel = 8,
		effect = { payoutBonus = 0.10 },
	},
	PremiumPadding = {
		id = "PremiumPadding",
		icon = "padding",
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
