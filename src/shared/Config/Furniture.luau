--!strict
-- Movable items: boxes and household furniture. Adding a type = one entry here. An item is built
-- from its template model in ServerStorage.Templates when it has one, otherwise from a Root part of
-- `dimensions` with a mesh from ServerStorage.AssetLibrary welded over it (plain coloured block if
-- the mesh is missing). Interaction code never special-cases an id.
--
-- Handling (Shared.Logic.Handling): Small items are carried at chest height and stack in the truck;
-- Medium and Large items are carried low and slowly, or rolled on the company's Dolly / Hand Truck
-- when the item's `tool` is owned. Truck space (Shared.Logic.CargoLayout) is the item's footprint in
-- 1-stud cells.

export type Size = "Small" | "Medium" | "Large"
export type Tool = "Dolly" | "HandTruck"
-- How it is held by hand (Shared.Logic.Handling).
export type Grip = "Corners" | "Seat" | "HighLow" | "End" | "Top"

-- A sticker on the sides of a box.
export type Label = { text: string, color: Color3 }

export type FurnitureDefinition = {
	id: string,
	displayName: string,
	-- Lower-case noun for dialogue and notices ("sofa", "box").
	noun: string,
	icon: string,
	size: Size,
	grip: Grip,
	-- Root part size: X across, Y up, Z front to back. Truck footprint is X by Z rounded up.
	dimensions: Vector3,
	-- Half the item's height, used to rest it on the ground or in the truck.
	restHeight: number,
	-- Equipment that makes this item easier to move (an Equipment id).
	tool: Tool?,
	-- Share of a contract's per-item pay (a box is 1).
	payWeight: number,
	-- Template Model in ServerStorage.Templates (boxes); nil = built from `dimensions`.
	template: string?,
	-- Visual mesh (a MeshPart in any ServerStorage.AssetLibrary group), stretched over the Root.
	mesh: string?,
	-- Colour of the Root when there is no mesh.
	color: Color3?,
	-- A matching decor piece inside a house that this item replaces while a job uses the house.
	decor: string?,
	-- Boxes: each new one takes the next of these stickers.
	labels: { Label }?,
}

local function box(
	id: string,
	displayName: string,
	noun: string,
	icon: string,
	template: string,
	mesh: string?,
	labels: { Label }
): FurnitureDefinition
	return {
		id = id,
		displayName = displayName,
		noun = noun,
		icon = icon,
		size = "Small" :: Size,
		grip = "Corners" :: Grip,
		dimensions = Vector3.new(2, 2, 2),
		restHeight = 1,
		payWeight = 1,
		template = template,
		mesh = mesh,
		labels = labels,
	}
end

local function piece(
	id: string,
	displayName: string,
	noun: string,
	icon: string,
	size: Size,
	grip: Grip,
	dimensions: Vector3,
	tool: Tool?,
	payWeight: number,
	mesh: string?,
	color: Color3?
): FurnitureDefinition
	return {
		id = id,
		displayName = displayName,
		noun = noun,
		icon = icon,
		size = size,
		grip = grip,
		dimensions = dimensions,
		restHeight = dimensions.Y / 2,
		tool = tool,
		payWeight = payWeight,
		mesh = mesh,
		color = color,
		decor = mesh,
	}
end

local WOOD = Color3.fromRGB(150, 105, 70)
local STEEL = Color3.fromRGB(150, 155, 165)

local RED = Color3.fromRGB(214, 48, 49)
local BLUE = Color3.fromRGB(43, 108, 210)
local ROOMS: { Label } = {
	{ text = "KITCHEN", color = Color3.fromRGB(222, 104, 20) },
	{ text = "BEDROOM", color = Color3.fromRGB(122, 74, 190) },
	{ text = "BATHROOM", color = Color3.fromRGB(20, 128, 140) },
	{ text = "LIVING ROOM", color = Color3.fromRGB(38, 132, 70) },
	{ text = "KIDS' ROOM", color = Color3.fromRGB(204, 58, 122) },
}

local DEFINITIONS: { [string]: FurnitureDefinition } = {
	CardboardBox = box("CardboardBox", "Cardboard Box", "box", "📦", "CardboardBox", "ME_BoxSmall", ROOMS),
	OfficeCrate = box(
		"OfficeCrate",
		"Office Crate",
		"crate",
		"🗄️",
		"OfficeCrate",
		"ME_OfficeCrate",
		{ { text = "OFFICE", color = BLUE } }
	),
	FragileBox = box(
		"FragileBox",
		"Fragile Box",
		"fragile box",
		"🥚",
		"FragileBox",
		"ME_BoxFragile",
		{ { text = "FRAGILE", color = RED } }
	),

	DiningChair = piece(
		"DiningChair",
		"Chair",
		"chair",
		"🪑",
		"Medium",
		"Seat",
		Vector3.new(1.8, 3.9, 1.8),
		nil,
		1,
		"ME_DiningChair"
	),
	Nightstand = piece(
		"Nightstand",
		"Nightstand",
		"nightstand",
		"🗃️",
		"Medium",
		"Corners",
		Vector3.new(1.9, 2.2, 1.8),
		nil,
		1,
		"ME_Nightstand"
	),
	FilingCabinet = piece(
		"FilingCabinet",
		"Filing Cabinet",
		"filing cabinet",
		"🗂️",
		"Medium",
		"HighLow",
		Vector3.new(1.8, 4.4, 2),
		"HandTruck",
		1.5,
		"ME_FilingCabinet",
		STEEL
	),
	CoffeeTable = piece(
		"CoffeeTable",
		"Coffee Table",
		"coffee table",
		"☕", -- there is no emoji of a table
		"Medium",
		"Top",
		Vector3.new(2, 1.5, 4),
		"Dolly",
		1.5,
		"ME_CoffeeTable"
	),
	TVStand = piece(
		"TVStand",
		"TV Stand",
		"TV stand",
		"📺",
		"Medium",
		"End",
		Vector3.new(1.7, 2, 5),
		"Dolly",
		1.5,
		"ME_TV_Stand"
	),
	Dresser = piece(
		"Dresser",
		"Dresser",
		"dresser",
		"🗄️",
		"Medium",
		"HighLow",
		Vector3.new(2, 3.6, 3.9),
		"Dolly",
		2,
		"ME_Dresser"
	),
	Bookshelf = piece(
		"Bookshelf",
		"Bookshelf",
		"bookshelf",
		"📚",
		"Medium",
		"HighLow",
		Vector3.new(1.2, 6, 3.2),
		"Dolly",
		2,
		"ME_Bookshelf"
	),
	Desk = piece("Desk", "Desk", "desk", "🖥️", "Medium", "Top", Vector3.new(2, 3, 4.8), "Dolly", 2, "ME_Desk"),
	Armchair = piece(
		"Armchair",
		"Armchair",
		"armchair",
		"💺",
		"Medium",
		"End",
		Vector3.new(3, 3, 3.4),
		"Dolly",
		2,
		"ME_Armchair"
	),

	Wardrobe = piece(
		"Wardrobe",
		"Wardrobe",
		"wardrobe",
		"🚪",
		"Large",
		"HighLow",
		Vector3.new(2, 6.6, 3.8),
		"Dolly",
		2.5,
		"ME_Wardrobe",
		WOOD
	),
	WashingMachine = piece(
		"WashingMachine",
		"Washing Machine",
		"washing machine",
		"🧺",
		"Large",
		"HighLow",
		Vector3.new(2.8, 3.2, 2.9),
		"HandTruck",
		2.5,
		"ME_WashingMachine"
	),
	Stove = piece(
		"Stove",
		"Stove",
		"stove",
		"🍳",
		"Large",
		"HighLow",
		Vector3.new(3, 4, 2.4),
		"HandTruck",
		2.5,
		"ME_Stove"
	),
	Refrigerator = piece(
		"Refrigerator",
		"Refrigerator",
		"fridge",
		"🧊",
		"Large",
		"HighLow",
		Vector3.new(3.2, 7, 3.1),
		"HandTruck",
		3,
		"ME_Refrigerator"
	),
	DiningTable = piece(
		"DiningTable",
		"Dining Table",
		"dining table",
		"🍽️",
		"Large",
		"Top",
		Vector3.new(3.5, 3, 6),
		"Dolly",
		2.5,
		"ME_DiningTable"
	),
	Sofa = piece("Sofa", "Sofa", "sofa", "🛋️", "Large", "End", Vector3.new(3, 3, 6), "Dolly", 3, "ME_Sofa"),
	-- A single bed (the house beds are doubles; the mesh is stretched to fit).
	Bed = piece("Bed", "Bed", "bed", "🛏️", "Large", "End", Vector3.new(3.9, 3.2, 7.8), "Dolly", 3, "ME_Bed"),
}

for id, definition in DEFINITIONS do
	assert(definition.id == id, `furniture id mismatch {id}`)
end

local Furniture = {
	DEFINITIONS = DEFINITIONS,
	-- Max distance (studs) between a player's root part and an item for picking it up, measured to the
	-- nearest point of the item (big pieces are long). The server allows SERVER_DISTANCE_TOLERANCE extra.
	PICKUP_DISTANCE = 10,
	-- Max distance from the truck's tailgate (rear of the cargo area) for loading and unloading.
	TAILGATE_DISTANCE = 9,
	SERVER_DISTANCE_TOLERANCE = 4,
}

function Furniture.get(id: string): FurnitureDefinition?
	return DEFINITIONS[id]
end

return Furniture
