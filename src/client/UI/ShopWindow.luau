--!strict
-- Builds the shop window: a tab per kind of item and a shipping label per item with its icon, what you get and the price button.
-- ShopController decides what is for sale and what a button does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Language = require(script.Parent.Language)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Widgets = require(script.Parent.Widgets)
local Window = require(script.Parent.Window)

export type ShopWindow = {
	window: Window.Window,
	items: ScrollingFrame,
	-- Places the Looks page where the cards of the other tabs are.
	setPage: (page: Frame) -> (),
	setRoomy: (wanted: boolean) -> (),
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
	-- A space that keeps the sign and the number on one line.
	return if price then `{ROBUX}\u{00A0}{price}` else "…"
end

function ShopWindow.create(parent: Instance): ShopWindow
	local window = Window.create(parent, "Shop", "Company Shop", "shop")

	Window.showRail(window, true)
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
		COLORS.tapeText
	)
	note.Name = "Note"
	note.AnchorPoint = Vector2.new(0, 1)
	note.Position = UDim2.fromScale(0, 1)
	note.TextXAlignment = Enum.TextXAlignment.Center

	local page: Frame? = nil
	-- What has a long list in it needs higher cards.
	local roomy = false
	local function arrange(compact: boolean)
		local noteHeight = if compact then 18 else 28
		note.TextSize = if compact then 12 else 16
		items.Size = UDim2.new(1, 0, 1, -noteHeight)
		if page then
			page.Size = items.Size
		end
		grid.FillDirectionMaxCells = 2
		local height = (if compact then 132 else 212) + (if not roomy then 0 elseif compact then 44 else 30)
		grid.CellSize = UDim2.new(0.5, if compact then -6 else -9, 0, height)
		grid.CellPadding = if compact then UDim2.fromOffset(10, 12) else UDim2.fromOffset(16, 18)
	end
	Widgets.onLayout(arrange)
	return {
		window = window,
		items = items,
		setRoomy = function(wanted: boolean)
			roomy = wanted
			arrange(Widgets.isCompact())
		end,
		setPage = function(added: Frame)
			page = added
			arrange(Widgets.isCompact())
		end,
	}
end

function ShopWindow.addTab(shop: ShopWindow, category: Shop.CategoryDefinition, order: number): TextButton
	return Window.addTab(shop.window, category.id, category.icon, category.displayName, order)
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
	-- A shipping label: the picture on a coloured side, then what is in it, the price at the bottom.
	card.BackgroundColor3 = COLORS.paper
	Widgets.corner(card, 12)
	Widgets.stroke(card, COLORS.outline, 3)
	Widgets.dropEdge(card, 4)
	local left = if compact then 84 else 150
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.Size = UDim2.new(0, left - 10, 1, 0)
	side.Parent = card
	Widgets.face(side, CARD_COLORS[product.category] or COLORS.action, 12, "quilt")
	local icon = Widgets.icon(card, product.icon, if compact then 74 else 132)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0, (left - 10) / 2, 0.5, 0)

	local text = Instance.new("Frame")
	text.Position = UDim2.fromOffset(left, if compact then 6 else 12)
	text.Size = UDim2.new(1, -left - 10, 1, 0)
	text.BackgroundTransparency = 1
	text.Parent = card
	Widgets.list(text, if compact then 2 else 5)
	Widgets.heading(text, product.displayName, if compact then 16 else 25).LayoutOrder = 1
	for index, detail in product.details do
		local line = Widgets.label(text, `✓ {Language.text(detail)}`, if compact then 12 else 17, true)
		line.FontFace = Widgets.FONTS.heavy
		line.LayoutOrder = 1 + index
	end
	if owned then
		Widgets.label(text, owned, if compact then 12 else 17, true, COLORS.inkGold).LayoutOrder = 10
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

-- Words instead of a price on the button of a card.
function ShopWindow.setWide(button: TextButton, text: string)
	local compact = Widgets.isCompact()
	button.Text = text
	button.TextSize = if compact then 16 else 22
	button.Size = UDim2.fromOffset(if compact then 118 else 170, button.Size.Y.Offset)
end

return ShopWindow
