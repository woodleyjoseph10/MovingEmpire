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
	-- Optional visual body: a part named this in ServerStorage.AssetLibrary.VehicleBodies,
	-- placed at chassis.CFrame * bodyOffset. The template's parts stay as the physics body.
	body: string?,
	bodyOffset: CFrame?,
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
		-- ME_StarterTruck (Blender, assets/blender/vehicles): 9.5 tall, origin at its centre,
		-- imported facing +Z. Chassis centre is 0.6 above the ground, so the mesh centre sits
		-- 4.75 - 0.6 above the chassis, turned to face the template's -Z front.
		body = "ME_StarterTruck",
		bodyOffset = CFrame.new(0, 4.15, 0) * CFrame.Angles(0, math.pi, 0),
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
