--!strict
-- Builds the company management window: a header, a row of tabs and a scrolling content
-- area. CompanyController fills the content; this module only lays it out. Scales to the
-- screen (fits phones in landscape) and caps its size on large displays.

local Widgets = require(script.Parent.Widgets)

export type TabName = "Overview" | "Base" | "Fleet" | "Crew" | "Equipment" | "Districts"

export type CompanyMenu = {
	gui: ScreenGui,
	window: Frame,
	closeButton: TextButton,
	tabs: { [TabName]: TextButton },
	content: ScrollingFrame,
}

local CompanyMenu = {
	TABS = { "Overview", "Base", "Fleet", "Crew", "Equipment", "Districts" } :: { TabName },
}

local TAB_ICONS: { [TabName]: string } = {
	Overview = "📊",
	Base = "🏢",
	Fleet = "🚚",
	Crew = "👷",
	Equipment = "🧰",
	Districts = "🗺️",
}

function CompanyMenu.create(parent: Instance): CompanyMenu
	local gui = Instance.new("ScreenGui")
	gui.Name = "CompanyMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.52)
	window.Size = UDim2.fromScale(0.94, 0.84)
	window.Parent = gui
	Widgets.panel(window, 16)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(780, 580)
	limit.MinSize = Vector2.new(300, 260)
	limit.Parent = window
	Widgets.padding(window, 12, 14)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundTransparency = 1
	header.Parent = window

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -50, 1, 0)
	title.BackgroundTransparency = 1
	title.FontFace = Widgets.FONTS.display
	title.TextSize = 28
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Widgets.COLORS.text
	title.Text = "🏢  Company HQ"
	title.Parent = header

	local closeButton = Widgets.button(header, "✕", Widgets.COLORS.danger, 40, 36)
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)

	local tabBar = Instance.new("Frame")
	tabBar.Name = "Tabs"
	tabBar.Position = UDim2.fromOffset(0, 44)
	tabBar.Size = UDim2.new(1, 0, 0, 34)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = window
	Widgets.list(tabBar, 6, true)

	local tabs: { [TabName]: TextButton } = {}
	for index, name in CompanyMenu.TABS do
		local tab = Widgets.button(tabBar, `{TAB_ICONS[name]} {name}`, Widgets.COLORS.tab)
		tab.Name = name
		tab.LayoutOrder = index
		tab.Size = UDim2.new(1 / #CompanyMenu.TABS, -6, 1, 0)
		tab.TextSize = 14
		local textLimit = Instance.new("UITextSizeConstraint")
		textLimit.MaxTextSize = 15
		textLimit.Parent = tab
		tab.TextScaled = true
		tabs[name] = tab
	end

	local content = Widgets.scroll(window, UDim2.new(1, 0, 1, -88))
	content.Name = "Content"
	content.Position = UDim2.fromOffset(0, 88)

	gui.Parent = parent
	return {
		gui = gui,
		window = window,
		closeButton = closeButton,
		tabs = tabs,
		content = content,
	}
end

return CompanyMenu
