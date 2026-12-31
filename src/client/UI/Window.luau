--!strict
-- The one window frame of the game: the open back of a moving truck. The title stands on the beam with the marker lamps,
-- the player's money on the licence plate, tabs hang on a rail on the left, and the door rolls up when it opens. Only
-- one window is open at a time. The screens that use it fill `body`. Look: docs/STYLE_GUIDE.md.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Widgets = require(script.Parent.Widgets)

export type Window = {
	gui: ScreenGui,
	frame: ImageButton,
	title: TextLabel,
	header: Frame,
	body: Frame,
	-- Holds the tabs (Window.addTab); hidden until Window.showRail.
	rail: ScrollingFrame,
	door: ImageLabel,
	arrange: () -> (),
	-- (open) after the window opened or closed.
	Toggled: Signal.Signal<boolean>,
}

local COLORS = Widgets.COLORS

local STRIPES = 9
local ROLL_UP = TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local current: Window? = nil
local plates: { TextLabel } = {}
local money = "$0"

local Window = {}

-- As much of the open door stays in sight.
local function lip(): number
	return if Widgets.isCompact() then 5 else 14
end

function Window.setOpen(window: Window, open: boolean)
	if window.gui.Enabled == open then
		return
	end
	if open then
		if current then
			Window.setOpen(current, false)
		end
		current = window
	elseif current == window then
		current = nil
	end
	window.gui.Enabled = open
	if open then
		Widgets.popIn(window.frame)
		window.door.Position = UDim2.fromScale(0, 1)
		TweenService:Create(window.door, ROLL_UP, { Position = UDim2.fromOffset(0, lip()) }):Play()
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window.gui) then
		GuiService.SelectedObject = nil
	end
	window.Toggled:Fire(open)
	if open and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(window.body)
	end
end

-- Swaps the icon that sticks out of the beam.
function Window.setIcon(window: Window, name: string)
	local spot = window.header:FindFirstChild("IconSpot")
	if spot then
		Widgets.clear(spot)
		Widgets.icon(spot, name, 0).Size = UDim2.fromScale(1, 1)
	end
end

-- The player's money on the licence plate of every window.
function Window.setMoney(text: string)
	money = text
	for _, plate in plates do
		plate.Text = text
	end
end

-- Red and white like the reflecting strip on the back of every truck.
local function strip(parent: Instance): Frame
	local band = Instance.new("Frame")
	band.Name = "Strip"
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Parent = parent
	local points: { ColorSequenceKeypoint } = {}
	local red, white = COLORS.danger, Color3.fromRGB(250, 250, 250)
	for index = 0, STRIPES - 1 do
		local color = if index % 2 == 0 then red else white
		table.insert(points, ColorSequenceKeypoint.new(index / STRIPES + (if index == 0 then 0 else 0.0005), color))
		table.insert(points, ColorSequenceKeypoint.new((index + 1) / STRIPES, color))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(points)
	gradient.Parent = band
	Widgets.corner(band, 4)
	Widgets.stroke(band, COLORS.outline, 2)
	return band
end

local function lamp(parent: Instance, color: Color3): Frame
	local made = Instance.new("Frame")
	made.Name = "Lamp"
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.BackgroundColor3 = color
	made.Parent = parent
	Widgets.corner(made, 0).CornerRadius = UDim.new(0.5, 0)
	Widgets.stroke(made, COLORS.outline, 2)
	Widgets.shade(made, 0.25)
	return made
end

function Window.create(parent: Instance, name: string, titleText: string, icon: string): Window
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Enabled = false
	gui.ClipToDeviceSafeArea = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- The game behind the window: dark, and a tap on it closes the window.
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.AnchorPoint = Vector2.new(0.5, 0.5)
	dim.Position = UDim2.fromScale(0.5, 0.5)
	dim.Size = UDim2.new(2, 400, 2, 400)
	dim.BackgroundColor3 = Color3.fromRGB(11, 18, 48)
	dim.BackgroundTransparency = 0.4
	dim.AutoButtonColor = false
	dim.Selectable = false
	dim.Text = ""
	dim.Parent = gui

	-- The back of the truck. A button, or taps on an empty spot inside would reach the dark part and close the window.
	local frame = Instance.new("ImageButton")
	frame.Name = "Window"
	frame.AutoButtonColor = false
	frame.Selectable = false
	frame.Parent = gui
	Widgets.face(frame, COLORS.body, 18)
	local limit = Instance.new("UISizeConstraint")
	limit.Parent = frame

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Parent = frame
	local spot = Instance.new("Frame")
	spot.Name = "IconSpot"
	spot.AnchorPoint = Vector2.new(0, 1)
	spot.Rotation = -6
	spot.BackgroundTransparency = 1
	spot.ZIndex = 4
	spot.Parent = header
	local title = Widgets.title(header, string.upper(titleText), 44)
	Widgets.loud(title)
	title.AutomaticSize = Enum.AutomaticSize.None
	title.TextWrapped = false
	-- Marker lamps on the beam, brake lamps below.
	local lamps: { Frame } = {}
	for index = 1, 3 do
		lamps[index] = lamp(header, COLORS.lamp)
	end
	local reflector = strip(frame)
	local brakes = { lamp(frame, COLORS.danger), lamp(frame, COLORS.danger) }

	local plate = Widgets.plate(header, money, 24)
	plate.AnchorPoint = Vector2.new(1, 0.5)
	table.insert(plates, plate)
	local close = Widgets.button(header, "×", COLORS.danger, 44, 44)
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)

	-- Inside the truck: cardboard, the rail with the tabs, the page and the door, which rolls up.
	local hold = Instance.new("Frame")
	hold.Name = "Hold"
	hold.BackgroundColor3 = COLORS.kraft
	hold.Parent = frame
	Widgets.corner(hold, 10)
	Widgets.stroke(hold, COLORS.outline, 3)
	local rail = Widgets.scroll(hold, UDim2.new())
	rail.Name = "Rail"
	rail.Visible = false
	rail.BackgroundTransparency = 0
	rail.BackgroundColor3 = COLORS.kraftDark
	rail.ScrollBarThickness = 0
	Widgets.corner(rail, 10)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Parent = hold
	local doorway = Instance.new("Frame")
	doorway.Name = "Doorway"
	doorway.Size = UDim2.fromScale(1, 1)
	doorway.BackgroundTransparency = 1
	doorway.ClipsDescendants = true
	doorway.ZIndex = 5
	doorway.Parent = hold
	local door = Instance.new("ImageLabel")
	door.Name = "Door"
	door.AnchorPoint = Vector2.new(0, 1)
	door.Size = UDim2.fromScale(1, 1)
	door.BackgroundColor3 = COLORS.action
	door.BorderSizePixel = 0
	door.Image = Icons.PICTURES.door
	door.Parent = doorway

	local window: Window
	local function arrange()
		local compact = Widgets.isCompact()
		-- Phones: all of it under Roblox's top bar, whose buttons take more or less room from player to player.
		gui.ScreenInsets = if compact then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.DeviceSafeInsets
		frame.AnchorPoint = Vector2.new(0.5, if compact then 0 else 0.5)
		frame.Position = if compact then UDim2.new(0.5, 0, 0, 3) else UDim2.new(0.5, 0, 0.5, 6)
		frame.Size = if compact then UDim2.new(1, -16, 1, -10) else UDim2.fromOffset(980, 624)
		limit.MaxSize = if compact then Vector2.new(780, 430) else Vector2.new(980, 624)
		local beam, side, low = if compact then 46 else 80, if compact then 7 else 14, if compact then 13 else 28
		header.Size = UDim2.new(1, 0, 0, beam)
		for index, each in lamps do
			each.Position = UDim2.new(0.5, (index - 2) * (if compact then 23 else 38), 0, if compact then 5 else 10)
			each.Size = if compact then UDim2.fromOffset(16, 6) else UDim2.fromOffset(28, 10)
		end
		spot.Position = if compact then UDim2.new(0, 4, 1, 2) else UDim2.new(0, -18, 1, 4)
		spot.Size = if compact then UDim2.fromOffset(46, 46) else UDim2.fromOffset(124, 124)
		local left, low2 = if compact then 56 else 116, if compact then 2 else 5
		title.Position = UDim2.fromOffset(left, low2)
		title.Size = UDim2.new(1, -left - 200, 1, 0)
		title.TextSize = if compact then 25 else 44
		close.Position = UDim2.new(1, if compact then -8 else -16, 0.5, low2)
		close.Size = if compact then UDim2.fromOffset(46, 42) else UDim2.fromOffset(54, 54)
		close.TextSize = if compact then 34 else 44
		plate.Position = UDim2.new(1, if compact then -64 else -88, 0.5, low2)
		plate.TextSize = if compact then 16 else 26
		plate.Size = UDim2.fromOffset(0, if compact then 28 else 44)
		reflector.AnchorPoint = Vector2.new(0.5, 0.5)
		reflector.Position = UDim2.new(0.5, 0, 1, -low / 2)
		reflector.Size = UDim2.new(1, if compact then -90 else -150, 0, if compact then 5 else 10)
		for index, each in brakes do
			each.Position = UDim2.new(index - 1, (if compact then 24 else 42) * (3 - 2 * index), 1, -low / 2)
			each.Size = if compact then UDim2.fromOffset(26, 7) else UDim2.fromOffset(42, 14)
		end
		hold.Position = UDim2.fromOffset(side, beam)
		hold.Size = UDim2.new(1, -2 * side, 1, -beam - low)

		local top, pad = lip(), if compact then 5 else 12
		door.Position = UDim2.fromOffset(0, top)
		local railWidth = if not rail.Visible then 0 elseif compact then 106 else 160
		rail.Position = UDim2.fromOffset(0, top)
		rail.Size = UDim2.new(0, railWidth, 1, -top)
		body.Position = UDim2.fromOffset(railWidth + pad, top + pad)
		body.Size = UDim2.new(1, -railWidth - 2 * pad, 1, -top - 2 * pad)
		-- All tabs fit when there is room for buttons that a thumb can hit.
		local tabs: { TextButton } = {}
		for _, child in rail:GetChildren() do
			if child:IsA("TextButton") then
				table.insert(tabs, child)
			end
		end
		local gap = if compact then 4 else 9
		local layout = rail:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout.Padding = UDim.new(0, gap)
		end
		local height = rail.AbsoluteWindowSize.Y - 10
		for _, tab in tabs do
			local fit = (height - gap * (#tabs - 1)) / #tabs
			tab.Size =
				UDim2.new(1, 0, 0, math.clamp(math.floor(fit), if compact then 42 else 50, if compact then 46 else 58))
			local label = tab:FindFirstChild("Label", true)
			if label and label:IsA("TextLabel") then
				label.TextSize = if compact then 13 else 18
			end
			local picture = tab:FindFirstChild("Icon", true)
			if picture and picture:IsA("GuiObject") then
				picture.Size = if compact then UDim2.fromOffset(24, 24) else UDim2.fromOffset(36, 36)
			end
		end
	end

	gui.Parent = parent
	window = {
		gui = gui,
		frame = frame,
		title = title,
		header = header,
		body = body,
		rail = rail,
		door = door,
		arrange = arrange,
		Toggled = Signal.new() :: Signal.Signal<boolean>,
	}
	Widgets.autoScale(gui)
	Widgets.onLayout(arrange)
	rail:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(arrange)
	Window.setIcon(window, icon)
	local function shut()
		Window.setOpen(window, false)
	end
	close.Activated:Connect(shut)
	dim.Activated:Connect(shut)
	return window
end

-- Adds a tab to the rail on the left.
function Window.addTab(window: Window, name: string, icon: string, text: string, order: number): TextButton
	local tab = Widgets.button(window.rail, "", COLORS.tab)
	tab.Name = name
	tab.LayoutOrder = order
	local label = Widgets.iconText(tab, icon, text, 36, 18)
	label.Name = "Label"
	local row = tab:FindFirstChild("Content") :: Frame
	local list = row:FindFirstChildOfClass("UIListLayout")
	if list then
		list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end
	Widgets.padding(row, 0, 4)
	return tab
end

function Window.showRail(window: Window, visible: boolean)
	window.rail.Visible = visible
	window.arrange()
end

-- A key and a gamepad button that call `onPressed`. Screen buttons do the same for everyone else.
function Window.bind(name: string, key: Enum.KeyCode, padButton: Enum.KeyCode, onPressed: () -> ())
	local ok, err = pcall(function()
		local context = Instance.new("InputContext")
		context.Name = `MovingEmpire{name}`
		context.Priority = 1500
		local action = Instance.new("InputAction")
		action.Name = `Toggle{name}`
		action.Type = Enum.InputActionType.Bool
		action.Parent = context
		for index, code in { key, padButton } do
			local binding = Instance.new("InputBinding")
			binding.Name = if index == 1 then "KeyboardBinding" else "GamepadBinding"
			binding.KeyCode = code
			binding.Parent = action
		end
		context.Parent = Players.LocalPlayer:WaitForChild("PlayerScripts")
		action.Pressed:Connect(onPressed)
	end)
	if not ok then
		warn(`[Window] Input Action System unavailable, {name} has its screen button only: {err}`)
	end
end

return Window
