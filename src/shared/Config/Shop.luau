--!strict
-- What the Company Shop sells for Robux (docs/SHOP_AND_UI_PLAN.md). Only things the game can deliver belong here.
-- `productId` is the developer product on Roblox; 0 means it was not created yet, so players don't see the item.
-- Players see Roblox's own price (it can differ per region); `plannedPrice` is only shown in Studio before the
-- product exists.

local Looks = require(script.Parent.Looks)

export type Grant = {
	money: number?,
	-- Minutes of play with more job XP (XP_BOOST).
	boostMinutes: number?,
	-- Tows kept on the profile until the player uses them.
	tows: number?,
	-- A look of Config.Looks, bought once.
	look: string?,
	-- A pass: everything in Config.Looks that names it (PassSystem).
	pass: string?,
}

export type ProductDefinition = {
	id: string,
	category: string,
	displayName: string,
	-- What the player gets, in plain words.
	details: { string },
	-- Name in Config.Icons.
	icon: string,
	-- For a pass its pass id, which is another kind of number.
	productId: number,
	plannedPrice: number,
	grant: Grant,
}

export type CategoryDefinition = { id: string, displayName: string, icon: string }

local PRODUCTS: { ProductDefinition } = {
	{
		id = "FundsSmall",
		category = "Cash",
		displayName = "Small Funds",
		details = { "$400 for your company" },
		icon = "money",
		productId = 3752943395,
		plannedPrice = 19,
		grant = { money = 400 },
	},
	{
		id = "FundsMedium",
		category = "Cash",
		displayName = "Medium Funds",
		details = { "$1,200 for your company" },
		icon = "money",
		productId = 3752943673,
		plannedPrice = 49,
		grant = { money = 1200 },
	},
	{
		id = "FundsLarge",
		category = "Cash",
		displayName = "Large Funds",
		details = { "$2,800 for your company" },
		icon = "money",
		productId = 3752943707,
		plannedPrice = 99,
		grant = { money = 2800 },
	},
	{
		id = "FundsPremium",
		category = "Cash",
		displayName = "Premium Funds",
		details = { "$6,000 for your company" },
		icon = "money",
		productId = 3752943731,
		plannedPrice = 199,
		grant = { money = 6000 },
	},
	{
		id = "BoostShort",
		category = "Boosts",
		displayName = "Short XP Boost",
		details = { "+25% job XP", "15 minutes of play" },
		icon = "bolt",
		productId = 3752943753,
		plannedPrice = 19,
		grant = { boostMinutes = 15 },
	},
	{
		id = "BoostExtended",
		category = "Boosts",
		displayName = "Long XP Boost",
		details = { "+25% job XP", "30 minutes of play" },
		icon = "bolt",
		productId = 3752943781,
		plannedPrice = 29,
		grant = { boostMinutes = 30 },
	},
	{
		id = "BoostPremium",
		category = "Boosts",
		displayName = "Mega XP Boost",
		details = { "+25% job XP", "60 minutes of play" },
		icon = "bolt",
		productId = 3752943810,
		plannedPrice = 49,
		grant = { boostMinutes = 60 },
	},
	{
		id = "Tow",
		category = "Help",
		displayName = "Emergency Tow",
		details = { "One tow without the wait", "Kept until you use it", "Free tow every 5 minutes" },
		icon = "hook",
		productId = 3752943835,
		plannedPrice = 10,
		grant = { tows = 1 },
	},
}

local function pass(id: string, name: string, icon: string, passId: number, price: number, details: { string })
	table.insert(PRODUCTS, {
		id = id,
		category = "Passes",
		displayName = name,
		details = details,
		icon = icon,
		productId = passId,
		plannedPrice = price,
		grant = { pass = id },
	})
end

-- Passes: bought once and kept by Roblox. Looks only, never an advantage in the game.
pass("VIP", "Company VIP", "crown", 2134040500, 299, {
	"VIP suit, crown and purple truck",
	"VIP name plate, title and effect",
	"Giant crown, sign and lights for your gate",
})
pass("Fleet", "Premium Fleet", "truck", 2133812952, 399, {
	"4 shiny paints with matching rims",
	"Blue and pink glow below your trucks",
	"Roof lights",
})
pass("Pro", "Professional Mover", "vest", 2134212372, 149, {
	"Looks for you, your crew and your tools",
	"2 pro uniforms, golden and chrome tools",
	"Pro title and Gold Shower effect",
})
pass("Branding", "Branding Pack", "sign", 2133583168, 99, {
	"4 more logos and 4 more signs",
	"Giant hand truck for your gate",
	"Ice lights for your gate",
})

-- The looks that cost something are products like the others; the shop shows them on their own pages.
for _, look in Looks.LIST do
	for _, slot in Looks.SLOTS do
		if slot.id == look.slot and look.plannedPrice > 0 then
			table.insert(PRODUCTS, {
				id = look.id,
				category = slot.group,
				displayName = look.displayName,
				details = { slot.who },
				icon = slot.icon,
				productId = look.productId,
				plannedPrice = look.plannedPrice,
				grant = { look = look.id },
			})
		end
	end
end

local Shop = {
	CATEGORIES = {
		{ id = "Looks", displayName = "Looks", icon = "roller" },
		{ id = "Company", displayName = "Company", icon = "office" },
		{ id = "Passes", displayName = "Passes", icon = "crown" },
		{ id = "Cash", displayName = "Cash", icon = "money" },
		{ id = "Boosts", displayName = "Boosts", icon = "bolt" },
		{ id = "Help", displayName = "Help", icon = "hook" },
	} :: { CategoryDefinition },
	PRODUCTS = PRODUCTS,
	-- Share added to job XP while a boost runs.
	XP_BOOST = 0.25,
	-- Tows and boost time a profile can hold; far above what anybody uses.
	MAX_TOWS = 1000,
	MAX_BOOST_SECONDS = 1000 * 3600,
	-- After a free tow the next free one takes this long.
	FREE_TOW_SECONDS = 300,
}

-- The repeatable product or look of a receipt. Passes have no receipts.
function Shop.byProductId(productId: number): ProductDefinition?
	for _, product in PRODUCTS do
		if product.productId ~= 0 and product.productId == productId and product.grant.pass == nil then
			return product
		end
	end
	return nil
end

function Shop.byPassId(passId: number): ProductDefinition?
	for _, product in PRODUCTS do
		if passId ~= 0 and product.productId == passId and product.grant.pass then
			return product
		end
	end
	return nil
end

function Shop.get(id: string): ProductDefinition?
	for _, product in PRODUCTS do
		if product.id == id then
			return product
		end
	end
	return nil
end

return Shop
