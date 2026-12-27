--!strict
-- Builds the shop window: a tab per kind of item and a card per item with its icon, what you get and the price button.
-- ShopController decides what is for sale and what a button does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Widgets = require(script.Parent.Widgets)
local Window = require(script.Parent.Window)

export type ShopWindow = {
	window: Window.Window,
	tabBar: Frame,
	items: ScrollingFrame,
	-- Places the Looks page where the cards of the other tabs are.
	setPage: (page: Frame) -> (),
}

-- Roblox's own Robux sign, part of its fonts.
local ROBUX = utf8.char(0xE002)
local CARD_COLORS: { [string]: Color3 } = {
	Passes = Color3.fromRGB(116, 62, 206),
	Cash = Color3.fromRGB(40, 176, 76),
	Boosts = Color3.fromRGB(138, 71, 238),
	Help = Color3.fromRGB(47, 123, 240),
}

local COLORS = Widgets.COLORS

local ShopWindow = {}

-- A price in Robux, "…" while Roblox has not answered yet.
function ShopWindow.price(price: number?): string
	return if price then `{ROBUX} {price}` else "…"
end

function ShopWindow.create(parent: Instance): ShopWindow
	local window = Window.create(parent, "Shop", "Company Shop", "shop")

	local tabBar = Instance.new("Frame")
	tabBar.Name = "Tabs"
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = window.body
	local bar = Widgets.list(tabBar, 8, true)
	bar.HorizontalFlex = Enum.UIFlexAlignment.Fill

	local items = Widgets.scroll(window.body, UDim2.new())
	items.Name = "Items"
	local list = items:FindFirstChildOfClass("UIListLayout")
	if list then
		list:Destroy()
	end
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = items

	local note = Widgets.label(
		window.body,
		"Everything here is optional. Jobs, trucks and levels are earned by playing.",
		17,
		true,
		COLORS.muted
	)
	note.Name = "Note"
	note.AnchorPoint = Vector2.new(0, 1)
	note.Position = UDim2.fromScale(0, 1)
	note.TextXAlignment = Enum.TextXAlignment.Center

	local page: Frame? = nil
	local function arrange(compact: boolean)
		local tabHeight, noteHeight = if compact then 48 else 58, if compact then 18 else 30
		note.TextSize = if compact then 12 else 17
		tabBar.Size = UDim2.new(1, 0, 0, tabHeight)
		items.Position = UDim2.fromOffset(0, tabHeight)
		items.Size = UDim2.new(1, 0, 1, -tabHeight - noteHeight)
		if page then
			page.Position, page.Size = items.Position, items.Size
		end
		-- Phones: one row to swipe sideways. Large screens: two columns.
		items.ScrollingDirection = if compact then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
		items.AutomaticCanvasSize = if compact then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
		grid.FillDirection = if compact then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		grid.FillDirectionMaxCells = if compact then 1 else 2
		grid.CellSize = if compact then UDim2.new(0, 330, 1, -8) else UDim2.new(0.5, -14, 0, 200)
		grid.CellPadding = UDim2.fromOffset(16, 18)
	end
	Widgets.onLayout(arrange)
	return {
		window = window,
		tabBar = tabBar,
		items = items,
		setPage = function(added: Frame)
			page = added
			arrange(Widgets.isCompact())
		end,
	}
end

function ShopWindow.addTab(shop: ShopWindow, category: Shop.CategoryDefinition, order: number): TextButton
	local compact = Widgets.isCompact()
	local tab = Widgets.button(shop.tabBar, "", COLORS.tab, if compact then 90 else 120, if compact then 42 else 50)
	tab.Name = category.id
	tab.LayoutOrder = order
	Widgets.iconText(tab, category.icon, category.displayName, if compact then 24 else 34, if compact then 15 else 20)
	return tab
end

-- `price` in Robux, nil while Roblox has not answered yet. `owned` is a short line such as "You have 2".
function ShopWindow.addCard(
	shop: ShopWindow,
	product: Shop.ProductDefinition,
	order: number,
	price: number?,
	owned: string?
): TextButton
	local compact = Widgets.isCompact()
	local card = Instance.new("Frame")
	card.Name = product.id
	card.LayoutOrder = order
	card.Parent = shop.items
	Widgets.face(card, CARD_COLORS[product.category] or COLORS.action, 12, "quilt")

	local icon = Widgets.icon(card, product.icon, if compact then 74 else 126)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = if compact then UDim2.new(0, 6, 0.5, 0) else UDim2.new(0, 14, 0.5, 0)

	local left = if compact then 84 else 152
	local text = Instance.new("Frame")
	text.Position = UDim2.fromOffset(left, if compact then 8 else 14)
	text.Size = UDim2.new(1, -left - 10, 1, 0)
	text.BackgroundTransparency = 1
	text.Parent = card
	Widgets.list(text, if compact then 2 else 5)
	Widgets.title(text, product.displayName, if compact then 17 else 26).LayoutOrder = 1
	for index, detail in product.details do
		local line = Widgets.label(text, `✓ {detail}`, if compact then 12 else 17, true)
		line.FontFace = Widgets.FONTS.heavy
		line.LayoutOrder = 1 + index
	end
	if owned then
		Widgets.label(text, owned, if compact then 12 else 17, true, COLORS.gold).LayoutOrder = 10
	end

	local buy = Widgets.button(
		card,
		ShopWindow.price(price),
		COLORS.accept,
		if compact then 104 else 140,
		if compact then 42 else 48
	)
	buy.Name = "Buy"
	buy.TextSize = if compact then 21 else 27
	buy.AnchorPoint = Vector2.new(1, 1)
	buy.Position = UDim2.new(1, if compact then -8 else -14, 1, if compact then -10 else -12)
	return buy
end

return ShopWindow
