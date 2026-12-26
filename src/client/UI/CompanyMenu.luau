--!strict
-- Builds the company management window: a row of tabs and a scrolling content area in the game's window frame.
-- CompanyController fills the content; this module only lays it out. Goals and Settings are pages of the same window
-- with their own tile on the main screen, so they have no tab.

local Widgets = require(script.Parent.Widgets)
local Window = require(script.Parent.Window)

export type TabName = "Overview" | "Base" | "Fleet" | "Crew" | "Equipment" | "Districts"
export type PageName = TabName | "Goals" | "Settings"

export type CompanyMenu = {
	window: Window.Window,
	tabs: { [TabName]: TextButton },
	content: ScrollingFrame,
	showTabs: (visible: boolean) -> (),
}

local TABS: { { name: TabName, icon: string } } = {
	{ name = "Overview", icon = "office" },
	{ name = "Base", icon = "garage" },
	{ name = "Fleet", icon = "truck" },
	{ name = "Crew", icon = "cap" },
	{ name = "Equipment", icon = "dolly" },
	{ name = "Districts", icon = "sign" },
}

local CompanyMenu = {}

function CompanyMenu.create(parent: Instance): CompanyMenu
	local window = Window.create(parent, "CompanyMenu", "Company HQ", "office")

	local tabBar = Instance.new("Frame")
	tabBar.Name = "Tabs"
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = window.body
	Widgets.list(tabBar, 8, true)
	local tabs: { [TabName]: TextButton } = {}
	local labels: { TextLabel } = {}
	for index, entry in TABS do
		local tab = Widgets.button(tabBar, "", Widgets.COLORS.tab)
		tab.Name = entry.name
		tab.LayoutOrder = index
		tab.Size = UDim2.new(1 / #TABS, -7, 1, -6)
		table.insert(labels, Widgets.iconText(tab, entry.icon, entry.name, 26, 17))
		tabs[entry.name] = tab
	end

	local content = Widgets.scroll(window.body, UDim2.new())
	content.Name = "Content"
	local function arrange()
		local compact = Widgets.isCompact()
		local tabHeight = if compact then 48 else 56
		tabBar.Size = UDim2.new(1, 0, 0, tabHeight)
		for _, label in labels do
			label.TextSize = if compact then 13 else 18
		end
		local top = if tabBar.Visible then tabHeight + 4 else 0
		content.Position = UDim2.fromOffset(0, top)
		content.Size = UDim2.new(1, 0, 1, -top)
	end
	Widgets.onLayout(arrange)

	return {
		window = window,
		tabs = tabs,
		content = content,
		showTabs = function(visible: boolean)
			tabBar.Visible = visible
			arrange()
		end,
	}
end

return CompanyMenu
