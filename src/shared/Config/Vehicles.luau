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
	-- Reverse builds speed at this rate (slower than forward, for controlled backing up).
	reverseAcceleration: number,
	-- Yaw rate (radians/second) at full steer, the cap at moderate speed.
	turnRate: number,
	-- Tightest turning circle radius (studs) at low speed: yaw is limited to speed / turnRadius.
	turnRadius: number,
	-- Share of turnRate left at top speed (steering gets calmer as speed rises).
	highSpeedSteer: number,
	-- How fast steering input and the truck's yaw follow the wheel (per second): lower = heavier.
	steerResponse: number,
	yawResponse: number,
	-- Driving camera distance (studs) and engine sound pitch (1 = starter truck).
	cameraDistance: number,
	enginePitch: number,
	-- Optional visual body: a part named this in ServerStorage.AssetLibrary.VehicleBodies,
	-- placed at chassis.CFrame * bodyOffset. The template's parts stay as the physics body.
	body: string?,
	bodyOffset: CFrame?,
	-- Fleet (M3): shop order, price, company level needed to buy, and a one-line pitch.
	order: number,
	price: number,
	requiredLevel: number,
	description: string,
	-- Uniform model scale (1 = the template's size). Bigger trucks are longer and wider.
	scale: number,
}

local STARTER_BODY_OFFSET = CFrame.new(0, 4.15, 0) * CFrame.Angles(0, math.pi, 0)

local DEFINITIONS: { [string]: VehicleDefinition } = {
	StarterTruck = {
		id = "StarterTruck",
		displayName = "Starter Truck",
		template = "StarterTruck",
		cargoSlots = 3,
		maxSpeed = 40,
		reverseSpeed = 14,
		acceleration = 16,
		reverseAcceleration = 12,
		braking = 40,
		coastDeceleration = 8,
		turnRate = 1.1,
		turnRadius = 14,
		highSpeedSteer = 0.55,
		steerResponse = 6,
		yawResponse = 7,
		cameraDistance = 20,
		enginePitch = 1.0,
		-- ME_StarterTruck (Blender, assets/blender/vehicles): 9.5 tall, origin at its centre,
		-- imported facing +Z. On the skids (VehicleSystem) the chassis centre rests about 0.6
		-- above the road surface (road top 0.1, chassis centre ~0.71 measured), so the mesh
		-- centre sits 4.75 - 0.6 above the chassis, turned to face the template's -Z front.
		body = "ME_StarterTruck",
		bodyOffset = STARTER_BODY_OFFSET,
		order = 1,
		price = 0,
		requiredLevel = 1,
		description = "Reliable and nimble. Three cargo slots.",
		scale = 1,
	},
	-- The trucks below reuse the starter template and body mesh at another scale; their cargo
	-- slots are laid out by VehicleSystem (2 columns x 5 rows per layer on the bed).
	CityVan = {
		id = "CityVan",
		displayName = "City Van",
		template = "StarterTruck",
		cargoSlots = 4,
		maxSpeed = 46,
		reverseSpeed = 13,
		acceleration = 13,
		reverseAcceleration = 10,
		braking = 36,
		coastDeceleration = 6,
		turnRate = 1.0,
		turnRadius = 17,
		highSpeedSteer = 0.45,
		steerResponse = 4.5,
		yawResponse = 4.5,
		cameraDistance = 22,
		enginePitch = 0.94,
		body = "ME_StarterTruck",
		bodyOffset = STARTER_BODY_OFFSET,
		order = 2,
		price = 1500,
		requiredLevel = 2,
		description = "Highest top speed, but heavier: slower to pick up speed and calmer to steer. Four slots.",
		scale = 0.92,
	},
	BoxTruck = {
		id = "BoxTruck",
		displayName = "Box Truck",
		template = "StarterTruck",
		cargoSlots = 6,
		maxSpeed = 38,
		reverseSpeed = 12,
		acceleration = 11,
		reverseAcceleration = 8,
		braking = 32,
		coastDeceleration = 6,
		turnRate = 0.9,
		turnRadius = 20,
		highSpeedSteer = 0.5,
		steerResponse = 3.5,
		yawResponse = 3.5,
		cameraDistance = 26,
		enginePitch = 0.86,
		body = "ME_StarterTruck",
		bodyOffset = STARTER_BODY_OFFSET,
		order = 3,
		price = 3500,
		requiredLevel = 3,
		description = "Six slots: opens family and shop moves.",
		scale = 1.1,
	},
	LargeMover = {
		id = "LargeMover",
		displayName = "Large Mover",
		template = "StarterTruck",
		cargoSlots = 10,
		maxSpeed = 36,
		reverseSpeed = 11,
		acceleration = 9,
		reverseAcceleration = 7,
		braking = 28,
		coastDeceleration = 5,
		turnRate = 0.8,
		turnRadius = 25,
		highSpeedSteer = 0.45,
		steerResponse = 3,
		yawResponse = 2.8,
		cameraDistance = 30,
		enginePitch = 0.78,
		body = "ME_StarterTruck",
		bodyOffset = STARTER_BODY_OFFSET,
		order = 4,
		price = 9500,
		requiredLevel = 6,
		description = "Ten slots for office and warehouse work. Slower to turn.",
		scale = 1.2,
	},
	HeavyHauler = {
		id = "HeavyHauler",
		displayName = "Heavy Hauler",
		template = "StarterTruck",
		cargoSlots = 14,
		maxSpeed = 34,
		reverseSpeed = 10,
		acceleration = 8,
		reverseAcceleration = 6,
		braking = 26,
		coastDeceleration = 5,
		turnRate = 0.72,
		turnRadius = 29,
		highSpeedSteer = 0.4,
		steerResponse = 2.5,
		yawResponse = 2.3,
		cameraDistance = 34,
		enginePitch = 0.7,
		body = "ME_StarterTruck",
		bodyOffset = STARTER_BODY_OFFSET,
		order = 5,
		price = 24000,
		requiredLevel = 9,
		description = "Fourteen slots, two layers. Built for the biggest contracts.",
		scale = 1.3,
	},
}

local Vehicles = {
	DEFINITIONS = DEFINITIONS,
	STARTER_ID = "StarterTruck",
	-- A truck counts as stopped (loading/unloading allowed) below this speed.
	STATIONARY_SPEED = 3,
}

-- Hard cap on slots per truck (cargo upgrades included); matches Shared.Net.Schemas MAX_SLOT.
Vehicles.MAX_SLOTS = 16

function Vehicles.get(id: string): VehicleDefinition?
	return DEFINITIONS[id]
end

-- Every definition, in shop order.
function Vehicles.list(): { VehicleDefinition }
	local list: { VehicleDefinition } = {}
	for _, definition in DEFINITIONS do
		table.insert(list, definition)
	end
	table.sort(list, function(a: VehicleDefinition, b: VehicleDefinition): boolean
		return a.order < b.order
	end)
	return list
end

return Vehicles
