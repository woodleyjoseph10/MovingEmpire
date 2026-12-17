--!strict
-- Builds the contract panel (left side of the screen): job title, objective, progress
-- counts, the Accept/Abandon button and the Drop button. Holds no state.

export type ContractPanel = {
	gui: ScreenGui,
	frame: Frame,
	title: TextLabel,
	objective: TextLabel,
	progress: TextLabel,
	reward: TextLabel,
	actionButton: TextButton,
	dropButton: TextButton,
	banner: TextLabel,
}

local ContractPanel = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(
	name: string,
	parent: Instance,
	order: number,
	height: number,
	size: number,
	bold: boolean
): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.LayoutOrder = order
	text.Size = UDim2.new(1, 0, 0, height)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	text.TextSize = size
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = ""
	text.Parent = parent
	return text
end

local function button(name: string, parent: Instance, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.new(1, 0, 0, 40)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = ""
	b.Parent = parent
	corner(b, 8)
	return b
end

function ContractPanel.create(parent: Instance): ContractPanel
	local gui = Instance.new("ScreenGui")
	gui.Name = "ContractPanel"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 16, 0.45, 0)
	frame.Size = UDim2.fromOffset(280, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Color3.fromRGB(24, 32, 28)
	frame.BackgroundTransparency = 0.15
	frame.Parent = gui
	corner(frame, 10)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local title = label("Title", frame, 1, 24, 20, true)
	local objective = label("Objective", frame, 2, 20, 16, false)
	objective.TextColor3 = Color3.fromRGB(255, 225, 140)
	local progress = label("Progress", frame, 3, 20, 15, false)
	local reward = label("Reward", frame, 4, 18, 15, false)
	reward.TextColor3 = Color3.fromRGB(120, 230, 140)

	local actionButton = button("Action", frame, Color3.fromRGB(40, 120, 70))
	actionButton.LayoutOrder = 5

	-- Drop sits bottom-centre so it is easy to reach on touch screens.
	local dropButton = button("Drop", gui, Color3.fromRGB(150, 95, 40))
	dropButton.AnchorPoint = Vector2.new(0.5, 1)
	dropButton.Position = UDim2.new(0.5, 0, 1, -110)
	dropButton.Size = UDim2.fromOffset(200, 48)
	dropButton.Text = "Put down  [G]"
	dropButton.Visible = false

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.fromOffset(600, 80)
	banner.BackgroundTransparency = 1
	banner.Font = Enum.Font.GothamBlack
	banner.TextSize = 48
	banner.TextColor3 = Color3.fromRGB(120, 230, 140)
	banner.TextStrokeTransparency = 0.3
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = Color3.fromRGB(10, 30, 15)
	banner.Text = ""
	banner.Parent = gui

	gui.Parent = parent
	return {
		gui = gui,
		frame = frame,
		title = title,
		objective = objective,
		progress = progress,
		reward = reward,
		actionButton = actionButton,
		dropButton = dropButton,
		banner = banner,
	}
end

return ContractPanel
