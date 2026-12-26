-- Prints what the game sells, for tools/shop/list.js. Run it in Studio's command bar in a copy of the current code.
local Config = game:GetService("ReplicatedStorage").Shared.Config
local Shop, Looks = require(Config.Shop), require(Config.Looks)
local items = {}
for _, product in Shop.PRODUCTS do
	local look = Looks.get(product.grant.look)
	table.insert(items, {
		id = product.id,
		name = product.displayName,
		price = product.plannedPrice,
		productId = product.productId,
		slot = if look then look.slot else product.category,
		color = if look then look.color:ToHex() else nil,
		ink = if look and look.ink then look.ink:ToHex() else nil,
	})
end
print(game:GetService("HttpService"):JSONEncode(items))
