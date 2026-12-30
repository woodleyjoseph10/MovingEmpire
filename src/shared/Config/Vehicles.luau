--!strict
-- Vehicle definitions. Driving numbers are studs and seconds.

-- The opening at the back of a body mesh, as shares of the mesh's size: `bottom` from its middle up to the sill, `rear`
-- from its middle to the door (the cab is at +). `solid`: the mesh has no opening of its own.
export type Door = { wide: number, high: number, bottom: number, rear: number, solid: boolean? }

export type VehicleDefinition = {
	id: string,
	displayName: string,
	template: string,
	-- Cargo floor in 1-stud cells (Shared.Logic.CargoLayout): across, cab back to tailgate, how many
	-- boxes high, how many upgrades may raise that to (boxes are 2 studs: more would go through the
	-- roof); `front` is where the floor starts behind the cab, in studs from the chassis centre
	-- (after scaling, negative = toward the cab). The floor must end in front of the closed `door`
	-- and stay inside the side walls (TruckDoor_Test).
	cargo: { width: number, length: number, stack: number, maxStack: number, front: number },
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
	-- Uniform size factor for the body mesh before `scale` (default 1): fits a fleet mesh to the
	-- template's length so its wheels stay round.
	bodyScale: number?,
	-- Where the body has the panel for the company logo on both sides, as shares of its size: how far from the middle
	-- towards the cab and up, how long and high it is, and the width of the truck there (assets/blender/vehicles); `roof`:
	-- the front edge of the roof, for the lights on it.
	logo: { along: number, up: number, long: number, high: number, wide: number, roof: number }?,
	-- The roll-up door of the body mesh (Shared.Util.TruckDoor).
	door: Door?,
	-- Fleet (M3): shop order, price, company level needed to buy, and a one-line pitch.
	order: number,
	price: number,
	requiredLevel: number,
	description: string,
	-- Uniform model scale (1 = the template's size). Bigger trucks are longer and wider.
	scale: number,
}

local STARTER_BODY_OFFSET = CFrame.new(0, 4.15, 0) * CFrame.Angles(0, math.pi, 0)

-- Fleet meshes (assets/blender/vehicles/Trucks.py) rest their wheels on the road like the starter
-- body: the mesh centre sits half its fitted height, minus the 0.6 skid clearance, above the chassis.
local function fleetBody(height: number, fit: number): CFrame
	return CFrame.new(0, height * fit / 2 - 0.6, 0) * CFrame.Angles(0, math.pi, 0)
end

-- Mesh heights (AssetManifest.json) and fit factors: the van and box truck match the template's
-- 18-stud length; the long truck is fitted a little longer so the bigger tiers look bigger.
local VAN_FIT = 18 / 15.03
local MEDIUM_FIT = 18 / 22
local LARGE_FIT = 0.68

local LOGO = {
	Starter = { along = -0.1097, up = 0.2316, long = 0.2108, high = 0.3474, wide = 0.8298, roof = 0.205 },
	Van = { along = -0.2172, up = 0.1693, long = 0.1796, high = 0.3543, wide = 0.8918, roof = 0.12 },
	Medium = { along = -0.1034, up = 0.2156, long = 0.23, high = 0.4037, wide = 0.8965, roof = 0.435 },
	Large = { along = -0.0975, up = 0.2, long = 0.2185, high = 0.456, wide = 0.9022, roof = 0.305 },
	Heavy = { along = -0.0975, up = 0.2, long = 0.2185, high = 0.456, wide = 0.9022, roof = 0.255 },
}

-- From the measures of the models in studs (assets/blender/vehicles/vkit.py): size of the mesh, half the width of the
-- opening, its sill and its top above the road, and how far the door hangs in from the rear end.
local function door(size: Vector3, half: number, sill: number, top: number, inset: number, solid: boolean?): Door
	return {
		wide = 2 * half / size.X,
		high = (top - sill) / size.Y,
		bottom = sill / size.Y - 0.5,
		rear = inset / size.Z - 0.5,
		solid = solid,
	}
end

local DOOR = {
	Starter = door(Vector3.new(8.58, 9.5, 18), 3.02, 2.1, 8.65, 0.5),
	Van = door(Vector3.new(6.84, 7.62, 15.03), 2.25, 1.42, 6.75, -0.12, true),
	Medium = door(Vector3.new(8.5, 10.9, 22), 3.27, 2.4, 10.05, 0.5),
	Large = door(Vector3.new(9, 12.5, 30), 3.52, 2.6, 11.65, 0.5),
}

local DEFINITIONS: { [string]: VehicleDefinition } = {
	StarterTruck = {
		id = "StarterTruck",
		displayName = "Starter Truck",
		template = "StarterTruck",
		-- The rear 6 studs of the bed (z 2.3..8.3), up to the door.
		cargo = { width = 6, length = 6, stack = 2, maxStack = 3, front = 2.3 },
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
		-- ME_RetroTruck (Blender, assets/blender/vehicles/Trucks.py): 9.5 tall, origin at its centre,
		-- imported facing +Z. On the skids (VehicleSystem) the chassis centre rests about 0.6
		-- above the road surface (road top 0.1, chassis centre ~0.71 measured), so the mesh
		-- centre sits 4.75 - 0.6 above the chassis, turned to face the template's -Z front.
		body = "ME_RetroTruck",
		logo = LOGO.Starter,
		door = DOOR.Starter,
		bodyOffset = STARTER_BODY_OFFSET,
		order = 1,
		price = 0,
		requiredLevel = 1,
		description = "An old canvas truck, reliable and nimble. Room for boxes and a few pieces.",
		scale = 1,
	},
	-- The trucks below reuse the starter template at another scale with their own body mesh; their
	-- cargo floor starts at the scaled cab back.
	CityVan = {
		id = "CityVan",
		displayName = "City Van",
		template = "StarterTruck",
		cargo = { width = 6, length = 12, stack = 2, maxStack = 3, front = -4.0 },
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
		body = "ME_StepVan",
		logo = LOGO.Van,
		door = DOOR.Van,
		bodyOffset = fleetBody(7.62, VAN_FIT),
		bodyScale = VAN_FIT,
		order = 2,
		price = 1500,
		requiredLevel = 2,
		description = "Highest top speed, but calmer to steer. Room for a sofa and an armchair.",
		scale = 0.92,
	},
	BoxTruck = {
		id = "BoxTruck",
		displayName = "Box Truck",
		template = "StarterTruck",
		cargo = { width = 6, length = 14, stack = 2, maxStack = 3, front = -4.7 },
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
		body = "ME_LutonTruck",
		logo = LOGO.Medium,
		door = DOOR.Medium,
		bodyOffset = fleetBody(10.9, MEDIUM_FIT),
		bodyScale = MEDIUM_FIT,
		order = 3,
		price = 3500,
		requiredLevel = 3,
		description = "Its box goes on over the cab. A full family home: sofa, bed and dresser together.",
		scale = 1.1,
	},
	LargeMover = {
		id = "LargeMover",
		displayName = "Large Mover",
		template = "StarterTruck",
		cargo = { width = 6, length = 18, stack = 2, maxStack = 3, front = -6.4 },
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
		body = "ME_RoadTruck",
		logo = LOGO.Large,
		door = DOOR.Large,
		bodyOffset = fleetBody(12.5, LARGE_FIT),
		bodyScale = LARGE_FIT,
		order = 4,
		price = 9500,
		requiredLevel = 6,
		description = "A modern road truck, wider and longer: offices and appliance hauls. Slower to turn.",
		scale = 1.2,
	},
	HeavyHauler = {
		id = "HeavyHauler",
		displayName = "Heavy Hauler",
		template = "StarterTruck",
		cargo = { width = 7, length = 22, stack = 3, maxStack = 4, front = -7.85 },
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
		body = "ME_HeavyTruck",
		logo = LOGO.Heavy,
		door = DOOR.Large,
		bodyOffset = fleetBody(12.5, LARGE_FIT),
		bodyScale = LARGE_FIT,
		order = 5,
		price = 24000,
		requiredLevel = 9,
		description = "The long-nosed king of the road, with the biggest load floor. Built for estate moves.",
		scale = 1.45,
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
