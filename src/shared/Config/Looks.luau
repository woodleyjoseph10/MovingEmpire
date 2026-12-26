--!strict
-- Looks for the player's truck, crew and character (docs/SHOP_AND_UI_PLAN.md, step 3). They change nothing but how
-- things look. A look is bought once and saved in the profile (`cosmetics`); Config.Shop lists each one as a product.
-- The pictures and hats are made by assets/blender/looks/looks.py. `productId` 0: not created on Roblox yet.

export type Slot = "Paint" | "Uniform" | "Hat" | "Plate" | "Title" | "Effect"

export type SlotDefinition = { id: Slot, displayName: string, icon: string, who: string }

export type Look = {
	id: string,
	slot: Slot,
	displayName: string,
	-- Its button in the shop; for a name plate and a title also the colour of the plate and of the words.
	color: Color3,
	productId: number,
	plannedPrice: number,
	-- Paint: the colour sheet of the truck in these colours.
	sheet: string?,
	-- Uniform: clothing pictures.
	shirt: string?,
	pants: string?,
	-- Hat: mesh in ServerStorage.AssetLibrary.Hats.
	mesh: string?,
	-- Name plate: colour of the letters.
	ink: Color3?,
}

local rgb = Color3.fromRGB

local SLOTS: { SlotDefinition } = {
	{ id = "Paint", displayName = "Paint", icon = "roller", who = "On all your trucks" },
	{ id = "Uniform", displayName = "Uniforms", icon = "vest", who = "For you and your crew" },
	{ id = "Hat", displayName = "Hats", icon = "cap", who = "For you and your crew" },
	{ id = "Plate", displayName = "Name plates", icon = "sign", who = "Over your head" },
	{ id = "Title", displayName = "Titles", icon = "crown", who = "Under your name" },
	{ id = "Effect", displayName = "Effects", icon = "trophy", who = "When you finish a job" },
}

local function paint(id: string, name: string, color: Color3, price: number, sheet: string): Look
	return {
		id = id,
		slot = "Paint",
		displayName = name,
		color = color,
		productId = 0,
		plannedPrice = price,
		sheet = sheet,
	}
end

local function uniform(id: string, name: string, color: Color3, price: number, shirt: string, pants: string): Look
	return {
		id = id,
		slot = "Uniform",
		displayName = name,
		color = color,
		productId = 0,
		plannedPrice = price,
		shirt = shirt,
		pants = pants,
	}
end

local function hat(id: string, name: string, color: Color3, price: number): Look
	return {
		id = id,
		slot = "Hat",
		displayName = name,
		color = color,
		productId = 0,
		plannedPrice = price,
		mesh = `ME_{id}`,
	}
end

local function plate(id: string, name: string, color: Color3, ink: Color3, price: number): Look
	return {
		id = id,
		slot = "Plate",
		displayName = name,
		color = color,
		productId = 0,
		plannedPrice = price,
		ink = ink,
	}
end

local function simple(slot: Slot, id: string, name: string, color: Color3, price: number): Look
	return { id = id, slot = slot, displayName = name, color = color, productId = 0, plannedPrice = price }
end

local LIST: { Look } = {
	paint("PaintOcean", "Ocean Blue", rgb(36, 104, 196), 49, "rbxassetid://87577541452734"),
	paint("PaintForest", "Forest Green", rgb(44, 120, 78), 49, "rbxassetid://88896782835141"),
	paint("PaintCherry", "Cherry Red", rgb(196, 44, 52), 49, "rbxassetid://96426994224787"),
	paint("PaintBubblegum", "Bubblegum", rgb(232, 104, 164), 79, "rbxassetid://99980545963999"),
	paint("PaintMidnight", "Midnight Gold", rgb(44, 50, 74), 149, "rbxassetid://80221884911071"),
	uniform(
		"UniformSafety",
		"Bright Vest",
		rgb(226, 160, 20),
		49,
		"rbxassetid://93849254359093",
		"rbxassetid://79560067162686"
	),
	uniform(
		"UniformStripes",
		"Red Stripes",
		rgb(206, 58, 56),
		79,
		"rbxassetid://123091564194186",
		"rbxassetid://101982052677920"
	),
	uniform(
		"UniformRoyal",
		"Royal Movers",
		rgb(116, 40, 70),
		99,
		"rbxassetid://73361956678912",
		"rbxassetid://136686120016075"
	),
	hat("HardHat", "Hard Hat", rgb(222, 164, 20), 29),
	hat("Beanie", "Beanie", rgb(40, 140, 132), 29),
	hat("CowboyHat", "Cowboy Hat", rgb(150, 94, 60), 49),
	hat("BoxHat", "Box Hat", rgb(186, 134, 80), 49),
	plate("PlateTape", "Packing Tape", rgb(246, 220, 154), rgb(90, 52, 19), 49),
	plate("PlateOrange", "Truck Orange", rgb(240, 124, 16), rgb(255, 255, 255), 49),
	plate("PlateGold", "Gold", rgb(255, 200, 40), rgb(84, 48, 4), 99),
	simple("Title", "TitleBoxBoss", "Box Boss", rgb(255, 178, 92), 49),
	simple("Title", "TitleSofaHero", "Sofa Hero", rgb(120, 214, 255), 49),
	simple("Title", "TitleRoadLegend", "Road Legend", rgb(255, 214, 70), 49),
	simple("Effect", "EffectBoxes", "Box Burst", rgb(186, 134, 80), 49),
	simple("Effect", "EffectMoney", "Money Rain", rgb(40, 160, 76), 79),
	simple("Effect", "EffectFireworks", "Fireworks", rgb(128, 72, 230), 99),
}

local BY_ID: { [string]: Look } = {}
for _, look in LIST do
	BY_ID[look.id] = look
end

local Looks = {
	SLOTS = SLOTS,
	LIST = LIST,
}

function Looks.get(id: string?): Look?
	return if id then BY_ID[id] else nil
end

function Looks.isSlot(id: string): boolean
	for _, slot in SLOTS do
		if slot.id == id then
			return true
		end
	end
	return false
end

return Looks
