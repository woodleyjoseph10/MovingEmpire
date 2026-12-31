--!strict
-- Builds the company management window: tabs on the rail and a scrolling content area in the game's window frame.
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
}

local TABS: { { name: TabName, icon: string, text: string? } } = {
	{ name = "Overview", icon = "office" },
	{ name = "Base", icon = "garage" },
	{ name = "Fleet", icon = "truck", text = "Trucks" },
	{ name = "Crew", icon = "cap" },
	{ name = "Equipment", icon = "dolly", text = "Tools" },
	{ name = "Districts", icon = "sign", text = "Permits" },
}

local CompanyMenu = {}

function CompanyMenu.create(parent: Instance): CompanyMenu
	local window = Window.create(parent, "CompanyMenu", "Company HQ", "office")

	local tabs: { [TabName]: TextButton } = {}
	for index, entry in TABS do
		tabs[entry.name] = Window.addTab(window, entry.name, entry.icon, entry.text or entry.name, index)
	end
	local content = Widgets.scroll(window.body, UDim2.fromScale(1, 1))
	content.Name = "Content"
	return { window = window, tabs = tabs, content = content }
end

return CompanyMenu
