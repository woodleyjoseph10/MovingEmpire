--!strict
-- Looks for the player's truck, crew and character, and for their company (docs/SHOP_AND_UI_PLAN.md, steps 3 and 4).
-- They change nothing but how things look. A look is bought once and saved in the profile (`cosmetics`); Config.Shop lists each one as a product;
-- one with a price of 0 is everybody's and never a product, unless it has a `pass`: then it comes with that pass of Config.Shop,
-- or a `level`: then every company that reaches it has it. Levels are looked up, never saved.
-- The pictures and hats are made by assets/blender/looks/looks.py. `productId` 0: not created on Roblox yet (PRODUCT_IDS).

export type Slot =
	"Paint"
	| "Extra"
	| "Uniform"
	| "Hat"
	| "Tools"
	| "Plate"
	| "Title"
	| "Effect"
	| "Logo"
	| "Sign"
	| "Figure"
	| "Lights"
-- The tab of the shop it is on.
export type Group = "Looks" | "Company"

export type SlotDefinition = { id: Slot, group: Group, displayName: string, icon: string, who: string }

export type Look = {
	id: string,
	slot: Slot,
	displayName: string,
	-- Its button in the shop; for a name plate and a title also the colour of the plate and of the words.
	color: Color3,
	productId: number,
	plannedPrice: number,
	-- Only with this pass (its id in Config.Shop).
	pass: string?,
	-- Earned at this company level, never sold.
	level: number?,
	-- Paint: the colour sheet of the truck in these colours, and how much it mirrors.
	sheet: string?,
	shine: number?,
	-- Uniform: clothing pictures.
	shirt: string?,
	pants: string?,
	-- Hat and gate figure: mesh in ServerStorage.AssetLibrary.
	mesh: string?,
	-- Name plate and sign: colour of the letters.
	ink: Color3?,
	-- Logo, and the badge on a name plate: name in Config.Icons.
	logo: string?,
	-- Gate figure: studs high, turned by so many degrees, and all in gold.
	height: number?,
	turn: number?,
	golden: boolean?,
	-- Gate lights and the lights on a truck's roof: colours of the bulbs, one after the other.
	bulbs: { Color3 }?,
	-- Truck: colour of the light below it.
	glow: Color3?,
}

local rgb = Color3.fromRGB

local SLOTS: { SlotDefinition } = {
	{ id = "Paint", group = "Looks", displayName = "Paint", icon = "roller", who = "On all your trucks" },
	{ id = "Extra", group = "Looks", displayName = "Extras", icon = "truck", who = "On all your trucks" },
	{ id = "Uniform", group = "Looks", displayName = "Uniforms", icon = "vest", who = "For you and your crew" },
	{ id = "Hat", group = "Looks", displayName = "Hats", icon = "cap", who = "For you and your crew" },
	{ id = "Tools", group = "Looks", displayName = "Tools", icon = "dolly", who = "Your dolly and hand truck" },
	{ id = "Plate", group = "Looks", displayName = "Name plates", icon = "sign", who = "Over your head" },
	{ id = "Title", group = "Looks", displayName = "Titles", icon = "crown", who = "Under your name" },
	{ id = "Effect", group = "Looks", displayName = "Effects", icon = "trophy", who = "When you finish a job" },
	{ id = "Logo", group = "Company", displayName = "Logos", icon = "boxes", who = "On your sign and your trucks" },
	{ id = "Sign", group = "Company", displayName = "Signs", icon = "sign", who = "Over your gate" },
	{ id = "Figure", group = "Company", displayName = "Figures", icon = "trophy", who = "On top of your gate" },
	{ id = "Lights", group = "Company", displayName = "Lights", icon = "bolt", who = "Round your gate" },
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

local function logo(id: string, name: string, icon: string, color: Color3, price: number): Look
	local look = simple("Logo", id, name, color, price)
	look.logo = icon
	return look
end

local function sign(id: string, name: string, color: Color3, ink: Color3, price: number): Look
	local look = simple("Sign", id, name, color, price)
	look.ink = ink
	return look
end

local function figure(
	id: string,
	name: string,
	color: Color3,
	price: number,
	mesh: string,
	height: number,
	turn: number,
	golden: boolean
): Look
	local look = simple("Figure", id, name, color, price)
	look.mesh, look.height, look.turn, look.golden = mesh, height, turn, golden
	return look
end

local function lights(id: string, name: string, color: Color3, price: number, bulbs: { Color3 }): Look
	local look = simple("Lights", id, name, color, price)
	look.bulbs = bulbs
	return look
end

local function earned(level: number, look: Look): Look
	look.level = level
	return look
end

local WHITE = rgb(255, 255, 255)
local GOLD = rgb(255, 176, 0)

-- Earned looks get a badge, so they are not taken for a bought one.
local roadPlate = plate("PlateRoad", "Open Road", rgb(62, 68, 84), rgb(255, 214, 70), 0)
roadPlate.logo = "truck"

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
	earned(5, roadPlate),
	plate("PlateTape", "Packing Tape", rgb(246, 220, 154), rgb(90, 52, 19), 49),
	plate("PlateOrange", "Truck Orange", rgb(240, 124, 16), rgb(255, 255, 255), 49),
	plate("PlateGold", "Gold", rgb(255, 200, 40), rgb(84, 48, 4), 99),
	simple("Title", "TitleBoxBoss", "Box Boss", rgb(255, 178, 92), 49),
	simple("Title", "TitleSofaHero", "Sofa Hero", rgb(120, 214, 255), 49),
	simple("Title", "TitleRoadLegend", "Road Legend", rgb(255, 214, 70), 49),
	earned(10, simple("Effect", "EffectTrophies", "Trophy Burst", rgb(40, 124, 78), 0)),
	simple("Effect", "EffectBoxes", "Box Burst", rgb(186, 134, 80), 49),
	simple("Effect", "EffectMoney", "Money Rain", rgb(40, 160, 76), 79),
	simple("Effect", "EffectFireworks", "Fireworks", rgb(128, 72, 230), 99),
	logo("LogoTruck", "Truck", "truck", rgb(54, 130, 196), 0),
	logo("LogoBoxes", "Boxes", "boxes", rgb(186, 134, 80), 0),
	logo("LogoDolly", "Hand Truck", "dolly", rgb(196, 62, 58), 0),
	logo("LogoTrophy", "Trophy", "trophy", rgb(40, 140, 80), 49),
	logo("LogoBolt", "Lightning", "bolt", rgb(116, 70, 200), 49),
	logo("LogoCrown", "Crown", "crown", rgb(214, 150, 20), 79),
	sign("SignRed", "Red", rgb(190, 48, 52), WHITE, 0),
	sign("SignGreen", "Green", rgb(40, 124, 78), WHITE, 0),
	sign("SignOrange", "Orange", rgb(226, 112, 24), WHITE, 0),
	sign("SignBubblegum", "Bubblegum", rgb(232, 104, 164), WHITE, 49),
	sign("SignMidnight", "Midnight Gold", rgb(36, 40, 62), rgb(255, 200, 60), 79),
	sign("SignGold", "Gold", rgb(255, 196, 40), rgb(84, 48, 4), 99),
	earned(15, figure("FigureChair", "Boss Chair", rgb(214, 150, 20), 0, "ME_Armchair", 8, 0, true)),
	figure("FigureBox", "Giant Box", rgb(186, 134, 80), 49, "ME_BoxFragile", 8, 20, false),
	figure("FigureSofa", "Giant Sofa", rgb(34, 116, 112), 79, "ME_Sofa", 6, 0, false),
	figure("FigureTruck", "Golden Truck", rgb(214, 150, 20), 149, "ME_StarterTruck", 7.5, 90, true),
	lights("LightsWarm", "Warm Lights", rgb(222, 150, 50), 49, { rgb(255, 204, 110) }),
	lights(
		"LightsParty",
		"Party Lights",
		rgb(200, 64, 170),
		79,
		{ rgb(255, 72, 92), rgb(255, 206, 60), rgb(80, 214, 110), rgb(70, 160, 255), rgb(214, 90, 255) }
	),
}

-- What comes with a pass and is not sold on its own.
local function inPass(pass: string, looks: { Look })
	for _, look in looks do
		look.pass = pass
		table.insert(LIST, look)
	end
end

local function shiny(look: Look, shine: number): Look
	look.shine = shine
	return look
end

local function extra(id: string, name: string, color: Color3, glow: Color3?, bulbs: { Color3 }?): Look
	local look = simple("Extra", id, name, color, 0)
	look.glow, look.bulbs = glow, bulbs
	return look
end

-- The mesh is the one on the try-on stage; the game puts the colour on both tools.
local function tools(id: string, name: string, color: Color3): Look
	local look = simple("Tools", id, name, color, 0)
	look.mesh = "ME_HandTruck"
	return look
end

local vipHat, vipPlate =
	hat("VipCrown", "Crown", rgb(214, 150, 20), 0), plate("PlateVip", "VIP", rgb(92, 44, 168), rgb(255, 208, 84), 0)
vipPlate.logo = "crown"
inPass("VIP", {
	shiny(paint("PaintVip", "VIP Purple", rgb(92, 44, 168), 0, "rbxassetid://82560378032109"), 0.12),
	uniform(
		"UniformVip",
		"VIP Suit",
		rgb(92, 44, 168),
		0,
		"rbxassetid://77037187093618",
		"rbxassetid://107001266784473"
	),
	vipHat,
	vipPlate,
	simple("Title", "TitleVip", "VIP Boss", rgb(255, 208, 84), 0),
	simple("Effect", "EffectCrowns", "Crown Burst", rgb(214, 150, 20), 0),
	sign("SignVip", "VIP Purple", rgb(92, 44, 168), rgb(255, 208, 84), 0),
	figure("FigureCrown", "Giant Crown", rgb(214, 150, 20), 0, "ME_VipCrown", 8, 0, false),
	lights("LightsVip", "Royal Lights", rgb(128, 72, 230), 0, { rgb(170, 90, 255), rgb(255, 200, 60) }),
})
inPass("Fleet", {
	shiny(paint("PaintGold", "Solid Gold", rgb(222, 164, 40), 0, "rbxassetid://124928472445488"), 0.2),
	shiny(paint("PaintSilver", "Silver", rgb(130, 142, 160), 0, "rbxassetid://93456125611036"), 0.2),
	shiny(paint("PaintRuby", "Ruby Night", rgb(150, 20, 44), 0, "rbxassetid://104369260518766"), 0.15),
	shiny(paint("PaintEmerald", "Emerald", rgb(10, 104, 82), 0, "rbxassetid://135124098625798"), 0.15),
	extra("GlowBlue", "Blue Glow", rgb(30, 130, 230), rgb(40, 160, 255)),
	extra("GlowPink", "Pink Glow", rgb(220, 60, 160), rgb(255, 60, 180)),
	extra("RoofLights", "Roof Lights", rgb(226, 140, 20), nil, { rgb(255, 170, 30) }),
})
inPass("Pro", {
	uniform(
		"UniformPro",
		"Pro Crew",
		rgb(28, 120, 130),
		0,
		"rbxassetid://95211219179246",
		"rbxassetid://123883200356809"
	),
	uniform(
		"UniformHarness",
		"Heavy Lifter",
		rgb(52, 56, 66),
		0,
		"rbxassetid://75669769892478",
		"rbxassetid://113486835510928"
	),
	tools("ToolsGold", "Golden Tools", GOLD),
	tools("ToolsChrome", "Chrome Tools", rgb(176, 188, 204)),
	simple("Title", "TitlePro", "Pro Mover", rgb(110, 232, 200), 0),
	simple("Effect", "EffectGold", "Gold Shower", rgb(214, 150, 20), 0),
})
inPass("Branding", {
	logo("LogoOffice", "Office", "office", rgb(66, 120, 190), 0),
	logo("LogoCap", "Cap", "cap", rgb(52, 92, 190), 0),
	logo("LogoHook", "Tow Hook", "hook", rgb(220, 110, 30), 0),
	logo("LogoMoney", "Money", "money", rgb(40, 150, 76), 0),
	sign("SignBlack", "Black", rgb(28, 30, 38), WHITE, 0),
	sign("SignSnow", "Snow", rgb(236, 240, 246), rgb(36, 60, 130), 0),
	sign("SignTeal", "Teal", rgb(20, 128, 130), rgb(255, 232, 150), 0),
	sign("SignSunset", "Sunset", rgb(240, 96, 80), rgb(255, 240, 190), 0),
	figure("FigureHandTruck", "Giant Hand Truck", rgb(196, 62, 58), 0, "ME_HandTruck", 9, 0, false),
	lights("LightsIce", "Ice Lights", rgb(90, 160, 220), 0, { WHITE, rgb(110, 200, 255) }),
})

-- The product of each look on Roblox. A new look without one shows in Studio only.
local PRODUCT_IDS: { [string]: number } = {
	PaintOcean = 3752944248,
	PaintForest = 3752944274,
	PaintCherry = 3752944302,
	PaintBubblegum = 3752944321,
	PaintMidnight = 3752944347,
	UniformSafety = 3752944372,
	UniformStripes = 3752944404,
	UniformRoyal = 3752944433,
	HardHat = 3752944456,
	Beanie = 3752944484,
	CowboyHat = 3752944514,
	BoxHat = 3752944532,
	PlateTape = 3752944553,
	PlateOrange = 3752944581,
	PlateGold = 3752944606,
	TitleBoxBoss = 3752944629,
	TitleSofaHero = 3752944985,
	TitleRoadLegend = 3752945004,
	EffectBoxes = 3752945018,
	EffectMoney = 3752945036,
	EffectFireworks = 3752945497,
	LogoTrophy = 3752945107,
	LogoBolt = 3752945127,
	LogoCrown = 3752945149,
	SignBubblegum = 3752945194,
	SignMidnight = 3752945227,
	SignGold = 3752945255,
	FigureBox = 3752945284,
	FigureSofa = 3752945308,
	FigureTruck = 3752945342,
	LightsWarm = 3752945365,
	LightsParty = 3752945397,
}

local BY_ID: { [string]: Look } = {}
for _, look in LIST do
	look.productId = PRODUCT_IDS[look.id] or 0
	BY_ID[look.id] = look
end

local Looks = {
	SLOTS = SLOTS,
	LIST = LIST,
}

function Looks.get(id: string?): Look?
	return if id then BY_ID[id] else nil
end

-- A free look belongs to everybody.
function Looks.isFree(look: Look): boolean
	return look.plannedPrice == 0 and look.pass == nil and look.level == nil
end

function Looks.owns(owned: { [string]: boolean }, id: string?): boolean
	local look = Looks.get(id)
	return look ~= nil and (Looks.isFree(look) or owned[look.id] == true)
end

-- The bought looks plus those of the passes in `held` and those earned up to `level`.
function Looks.allOwned(
	bought: { [string]: boolean },
	held: { [string]: boolean },
	level: number
): { [string]: boolean }
	local all = table.clone(bought)
	for _, look in LIST do
		if (look.pass and held[look.pass]) or (look.level and level >= look.level) then
			all[look.id] = true
		end
	end
	return all
end

-- Puts on what the levels after `old` up to `new` brought, where nothing is worn yet.
function Looks.putOnEarned(worn: { [string]: string }, old: number, new: number)
	for _, look in LIST do
		if look.level and look.level > old and look.level <= new and worn[look.slot] == nil then
			worn[look.slot] = look.id
		end
	end
end

-- Takes off everything that came with a pass.
function Looks.takeOff(worn: { [string]: string }, pass: string)
	for slot, id in worn do
		local look = Looks.get(id)
		if look and look.pass == pass then
			worn[slot] = nil
		end
	end
end

-- Puts on a whole pass: one look for each kind of thing. What is already on from this pass stays.
function Looks.putOn(worn: { [string]: string }, pass: string)
	for _, look in LIST do
		local now = Looks.get(worn[look.slot])
		if look.pass == pass and (now == nil or now.pass ~= pass) then
			worn[look.slot] = look.id
		end
	end
end

-- Whether there is nothing left of a pass to put on.
function Looks.isOn(worn: { [string]: string }, pass: string): boolean
	for _, look in LIST do
		local now = Looks.get(worn[look.slot])
		if look.pass == pass and (now == nil or now.pass ~= pass) then
			return false
		end
	end
	return true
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
