--!strict
-- The one window frame of the game: orange title bar with an icon, red close button, dimmed game behind it. Only one
-- window is open at a time. The screens that use it fill `body`.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Widgets = require(script.Parent.Widgets)

export type Window = {
	gui: ScreenGui,
	frame: ImageButton,
	title: TextLabel,
	header: Frame,
	body: Frame,
	-- (open) after the window opened or closed.
	Toggled: Signal.Signal<boolean>,
}

local COLORS = Widgets.COLORS

local current: Window? = nil

local Window = {}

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
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(window.gui) then
		GuiService.SelectedObject = nil
	end
	window.Toggled:Fire(open)
	if open and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService:Select(window.body)
	end
end

-- Swaps the icon that sticks out of the title bar.
function Window.setIcon(window: Window, name: string)
	local spot = window.header:FindFirstChild("IconSpot")
	if spot then
		Widgets.clear(spot)
		Widgets.icon(spot, name, 0).Size = UDim2.fromScale(1, 1)
	end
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

	-- A button, or taps on an empty spot inside would reach the dark part and close the window.
	local frame = Instance.new("ImageButton")
	frame.Name = "Window"
	frame.AutoButtonColor = false
	frame.Selectable = false
	frame.Parent = gui
	Widgets.panel(frame, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.Parent = frame

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Parent = frame
	Widgets.face(header, COLORS.accent, 12, "stripes")
	local spot = Instance.new("Frame")
	spot.Name = "IconSpot"
	spot.AnchorPoint = Vector2.new(0, 1)
	spot.Rotation = -6
	spot.BackgroundTransparency = 1
	spot.Parent = header
	local title = Widgets.title(header, string.upper(titleText), 44)
	Widgets.loud(title)
	title.AutomaticSize = Enum.AutomaticSize.None
	title.TextWrapped = false

	local close = Widgets.button(header, "×", COLORS.danger, 44, 44)
	close.Name = "Close"
	close.AnchorPoint = Vector2.new(1, 0.5)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Parent = frame

	Widgets.autoScale(gui)
	Widgets.onLayout(function(compact: boolean)
		-- Phones: all of it under Roblox's top bar, whose buttons take more or less room from player to player.
		gui.ScreenInsets = if compact then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.DeviceSafeInsets
		frame.AnchorPoint = Vector2.new(0.5, if compact then 0 else 0.5)
		frame.Position = if compact then UDim2.new(0.5, 0, 0, 18) else UDim2.new(0.5, 0, 0.5, 4)
		frame.Size = if compact then UDim2.new(1, -28, 1, -24) else UDim2.fromOffset(940, 600)
		limit.MaxSize = if compact then Vector2.new(760, 420) else Vector2.new(940, 600)
		header.Position = if compact then UDim2.fromOffset(-8, -16) else UDim2.fromOffset(-16, -34)
		header.Size = if compact then UDim2.new(1, 16, 0, 42) else UDim2.new(1, 32, 0, 80)
		spot.Position = if compact then UDim2.new(0, 6, 1, 4) else UDim2.new(0, -8, 1, 6)
		spot.Size = if compact then UDim2.fromOffset(48, 48) else UDim2.fromOffset(150, 150)
		local left = if compact then 62 else 152
		title.Position = UDim2.fromOffset(left, 0)
		title.Size = UDim2.new(1, -left - 70, 1, -4)
		title.TextSize = if compact then 26 else 46
		close.Position = UDim2.new(1, if compact then -4 else -14, 0.5, -2)
		close.Size = if compact then UDim2.fromOffset(48, 42) else UDim2.fromOffset(56, 56)
		close.TextSize = if compact then 34 else 46
		body.Position = if compact then UDim2.fromOffset(12, 30) else UDim2.fromOffset(20, 62)
		body.Size = if compact then UDim2.new(1, -24, 1, -36) else UDim2.new(1, -40, 1, -78)
	end)

	gui.Parent = parent
	local window: Window = {
		gui = gui,
		frame = frame,
		title = title,
		header = header,
		body = body,
		Toggled = Signal.new() :: Signal.Signal<boolean>,
	}
	Window.setIcon(window, icon)
	local function shut()
		Window.setOpen(window, false)
	end
	close.Activated:Connect(shut)
	dim.Activated:Connect(shut)
	return window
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
