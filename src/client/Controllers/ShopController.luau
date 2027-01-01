--!strict
-- The Robux shop. Opens only when the player opens it; no offers pop up. Prices come from Roblox, which may show other
-- ones per region. Buying is Roblox's own window; the server hands out the goods (ShopSystem).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local LooksController = require(script.Parent.LooksController)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local ShopWindow = require(script.Parent.Parent.UI.ShopWindow)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Parent.UI.Widgets)
local Window = require(script.Parent.Parent.UI.Window)

type ProductDefinition = Shop.ProductDefinition

local COLORS = Widgets.COLORS

local ShopController = {}

local shop: ShopWindow.ShopWindow? = nil
local currentTab = Shop.CATEGORIES[1].id
local tabs: { [string]: TextButton } = {}
-- What Roblox answered per item: the price, or false when it is not for sale.
local prices: { [string]: number | false } = {}
-- Looks paid on Roblox that the server has not handed out yet: nobody should pay for one twice.
local arriving: { [number]: boolean } = {}

-- Items that don't exist on Roblox yet or are off sale are shown in Studio only, so the shop can be tested before.
local function isShown(product: ProductDefinition): boolean
	return RunService:IsStudio() or (product.productId ~= 0 and prices[product.id] ~= false)
end

function ShopController.sells(id: string): boolean
	local product = Shop.get(id)
	return product ~= nil and isShown(product)
end

function ShopController.sellsAnything(): boolean
	for _, product in Shop.PRODUCTS do
		if isShown(product) then
			return true
		end
	end
	return false
end

local function buy(product: ProductDefinition)
	if product.productId == 0 then
		warn(`[ShopController] {product.id} has no product on Roblox yet; test it with the debug hook "buy" or "pass"`)
		return
	end
	ClientNet.fireShopReport({ step = "Press", id = product.id })
	if product.grant.pass then
		MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, product.productId)
	else
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, product.productId)
	end
end

local function priceOf(product: ProductDefinition): number?
	local answer = prices[product.id]
	if product.productId == 0 or answer == false then
		return product.plannedPrice
	end
	return answer
end

-- The price of an item as it stands on buttons.
function ShopController.price(id: string): string
	local product = Shop.get(id)
	return ShopWindow.price(if product then priceOf(product) else nil)
end

local function render()
	local current = shop
	if current == nil or not current.window.gui.Enabled then
		return
	end
	for _, tab in tabs do
		tab:Destroy()
	end
	table.clear(tabs)
	local shown: { [string]: boolean } = {}
	for _, product in Shop.PRODUCTS do
		shown[product.category] = shown[product.category] or isShown(product)
	end
	for index, category in Shop.CATEGORIES do
		if shown[category.id] then
			local tab = ShopWindow.addTab(current, category, index)
			Widgets.recolor(tab, if category.id == currentTab then COLORS.tabActive else COLORS.tab)
			tab.Activated:Connect(function()
				ShopController.show(category.id)
			end)
			tabs[category.id] = tab
		end
	end

	local group: Looks.Group? = if currentTab == "Looks"
		then "Looks"
		elseif currentTab == "Company" then "Company"
		else nil
	current.items.Visible = group == nil
	LooksController.setGroup(group)
	LooksController.render(false)

	local state = StateController.get()
	local tows = if state then state.contracts.tows else 0
	local passes = if state then state.business.looks.passes else {}
	local worn = if state then state.business.looks.worn else {}
	current.window.arrange()
	current.setRoomy(currentTab == "Passes" or currentTab == "Help")
	Widgets.clear(current.items)
	for index, product in Shop.PRODUCTS do
		local has = product.grant.pass ~= nil and table.find(passes, product.id) ~= nil
		if group == nil and product.category == currentTab and (has or isShown(product)) then
			local owned = if product.grant.tows and tows > 0 then `You have {tows}` else nil
			local button = ShopWindow.addCard(current, product, index, priceOf(product), owned)
			if has and Looks.isOn(worn, product.id) then
				button.Text = "✓ All on"
				Widgets.recolor(button, COLORS.disabled)
			elseif has then
				ShopWindow.setWide(button, "Put it all on")
				Widgets.recolor(button, COLORS.action)
				button.Activated:Connect(function()
					ClientNet.fireCompanyAction({ action = "WearLook", id = product.id })
				end)
			else
				button.Activated:Connect(function()
					buy(product)
				end)
			end
		end
	end
end

-- Asks Roblox for the prices it has not told us yet.
local function loadPrices()
	for _, product in Shop.PRODUCTS do
		local id = product.productId
		if id ~= 0 and prices[product.id] == nil then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(
						id,
						if product.grant.pass then Enum.InfoType.GamePass else Enum.InfoType.Product
					)
				end)
				if ok then
					local price: number? = info.PriceInRobux
					prices[product.id] = if info.IsForSale and price then price else false
					render()
				end -- otherwise asked again the next time the shop opens
			end)
		end
	end
end

-- Opens the shop at a category of Config.Shop, or at the last one.
function ShopController.show(category: string?)
	local current = shop
	if current == nil or not ShopController.sellsAnything() then
		return
	end
	currentTab = category or currentTab
	current.items.CanvasPosition = Vector2.zero
	if current.window.gui.Enabled then
		ClientNet.fireShopReport({ step = "Look", id = currentTab })
		render()
	else
		Window.setOpen(current.window, true)
	end
end

function ShopController.start()
	local created = ShopWindow.create(Players.LocalPlayer:WaitForChild("PlayerGui"))
	shop = created
	created.setPage(LooksController.mount(created.window.body, {
		offer = function(id: string): LooksController.Offer
			local look = Looks.get(id)
			local pass = look and look.pass
			local product = Shop.get(pass or id)
			if look and look.level then
				return { shown = true, price = `Level {look.level}`, arriving = false }
			end
			return {
				shown = product ~= nil and isShown(product),
				price = if pass then `{pass} pass  {ShopController.price(pass)}` else ShopController.price(id),
				arriving = product ~= nil and arriving[product.productId] == true,
			}
		end,
		buy = function(id: string)
			local product = Shop.get(id)
			if product then
				buy(product)
			else
				ShopController.show("Passes")
			end
		end,
		close = function()
			Window.setOpen(created.window, false)
		end,
	}))
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, paid: boolean)
		local product = Shop.byProductId(productId)
		if paid and product and product.grant.look and userId == Players.LocalPlayer.UserId then
			arriving[productId] = true
			render()
		end
	end)
	created.window.Toggled:Connect(function(open: boolean)
		if open then
			ClientNet.fireShopReport({ step = "Open", id = currentTab })
			loadPrices()
			render()
		else
			LooksController.setGroup(nil)
		end
	end)
	StateController.Changed:Connect(function(_state, sections)
		if
			(currentTab == "Help" and table.find(sections, "contracts" :: Types.StateSection))
			or (currentTab == "Passes" and table.find(sections, "business" :: Types.StateSection))
		then
			render()
		elseif
			table.find(sections, "business" :: Types.StateSection)
			or (currentTab == "Company" and table.find(sections, "company" :: Types.StateSection))
		then
			LooksController.render(false)
		end
	end)
	Widgets.onLayout(render)
	loadPrices()
end

return ShopController
