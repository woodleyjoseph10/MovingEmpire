--!strict
-- Vehicle definitions. Driving numbers are studs and seconds.

export type VehicleDefinition = {
	id: string,
	displayName: string,
	template: string,
	cargoSlots: number,
	maxSpeed: number,
	reverseSpeed: number,
	acceleration: number,
	braking: number,
	coastDeceleration: number,
	-- Yaw rate (radians/second) at full steer once moving.
	turnRate: number,
}

local DEFINITIONS: { [string]: VehicleDefinition } = {
	StarterTruck = {
		id = "StarterTruck",
		displayName = "Starter Truck",
		template = "StarterTruck",
		cargoSlots = 3,
		maxSpeed = 40,
		reverseSpeed = 14,
		acceleration = 16,
		braking = 40,
		coastDeceleration = 8,
		turnRate = 1.1,
	},
}

local Vehicles = {
	DEFINITIONS = DEFINITIONS,
	STARTER_ID = "StarterTruck",
	-- A truck counts as stopped (loading/unloading allowed) below this speed.
	STATIONARY_SPEED = 3,
}

function Vehicles.get(id: string): VehicleDefinition?
	return DEFINITIONS[id]
end

return Vehicles
