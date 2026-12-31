--!strict
-- The Looks and Company pages of the shop: on the left a stage that shows the looks on the player's own truck, character
-- or gate, on the right a button per kind and a tile per look. LooksController decides what they show and do.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local Widgets = require(script.Parent.Widgets)

export type LooksPanel = {
	root: Frame,
	viewport: ViewportFrame,
	world: WorldModel,
	plateSpot: Frame,
	-- For a logo, in place of the 3D view.
	logoSpot: Frame,
	name: TextLabel,
	-- Use or buy what is on the stage.
	action: TextButton,
	-- Plays a job effect.
	play: TextButton,
	slotBar: Frame,
	who: TextLabel,
	tiles: ScrollingFrame,
}

local COLORS = Widgets.COLORS
-- Share of the width for the stage.
local STAGE = 0.38
local GAP = 14

local LooksPanel = {}

function LooksPanel.create(parent: Instance): LooksPanel
	local root = Instance.new("Frame")
	root.Name = "Looks"
	root.BackgroundTransparency = 1
	root.Visible = false
	root.Parent = parent

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Position = UDim2.fromOffset(4, 6)
	stage.Size = UDim2.new(STAGE, 0, 1, -14)
	stage.Parent = root
	Widgets.face(stage, COLORS.cyan, 12, "quilt")

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "TryOn"
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(170, 176, 196)
	viewport.LightColor = Color3.fromRGB(255, 246, 228)
	viewport.Parent = stage
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = viewport

	local plateSpot = Instance.new("Frame")
	plateSpot.Name = "PlateSpot"
	plateSpot.Position = UDim2.fromOffset(0, 6)
	plateSpot.BackgroundTransparency = 1
	plateSpot.Parent = stage

	local logoSpot = Instance.new("Frame")
	logoSpot.Name = "LogoSpot"
	logoSpot.BackgroundTransparency = 1
	logoSpot.Parent = stage

	local name = Widgets.title(stage, "", 26)
	name.Name = "LookName"
	name.AnchorPoint = Vector2.new(0, 1)
	name.TextXAlignment = Enum.TextXAlignment.Center

	local action = Widgets.button(stage, "", COLORS.accept, 140, 42)
	action.Name = "Action"
	action.AnchorPoint = Vector2.new(0.5, 1)
	local play = Widgets.button(stage, "Show me", COLORS.purple, 140, 42)
	play.Name = "Play"
	play.AnchorPoint = Vector2.new(0.5, 1)

	-- The view fills what the name plate and the buttons leave free.
	local function fit()
		local compact = Widgets.isCompact()
		local top = if not plateSpot.Visible then 4 elseif compact then 38 else 52
		local low = if compact then -8 else -12
		viewport.Position = UDim2.fromOffset(0, top)
		viewport.Size = UDim2.new(1, 0, 1, -top - (if compact then 52 else 104))
		logoSpot.Position, logoSpot.Size = viewport.Position, viewport.Size
		local height = if compact then 42 else 50
		action.Size = if play.Visible then UDim2.new(0.46, 0, 0, height) else UDim2.new(0.6, 0, 0, height)
		action.Position = UDim2.new(if play.Visible then 0.74 else 0.5, 0, 1, low)
		play.Size = UDim2.new(0.46, 0, 0, height)
		play.Position = UDim2.new(0.26, 0, 1, low)
	end
	plateSpot:GetPropertyChangedSignal("Visible"):Connect(fit)
	play:GetPropertyChangedSignal("Visible"):Connect(fit)

	local side = Instance.new("Frame")
	side.Name = "Choices"
	side.Position = UDim2.new(STAGE, GAP, 0, 0)
	side.Size = UDim2.new(1 - STAGE, -GAP, 1, 0)
	side.BackgroundTransparency = 1
	side.Parent = root

	local slotBar = Instance.new("Frame")
	slotBar.Name = "Kinds"
	slotBar.BackgroundTransparency = 1
	slotBar.Parent = side
	local bar = Widgets.list(slotBar, 6, true)
	bar.HorizontalFlex = Enum.UIFlexAlignment.Fill
	Widgets.padding(slotBar, 0, 5)

	local who = Widgets.label(side, "", 17, true, COLORS.tapeText)
	who.Name = "Who"

	local tiles = Widgets.scroll(side, UDim2.new())
	tiles.Name = "Tiles"
	local list = tiles:FindFirstChildOfClass("UIListLayout")
	if list then
		list:Destroy()
	end
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirectionMaxCells = 3
	grid.Parent = tiles

	Widgets.onLayout(function(compact: boolean)
		local kinds, line = if compact then 44 else 58, if compact then 18 else 28
		slotBar.Position = UDim2.fromOffset(0, 6)
		slotBar.Size = UDim2.new(1, 0, 0, kinds)
		who.Position = UDim2.fromOffset(8, kinds + 11)
		Widgets.setTextSize(who, if compact then 13 else 19)
		tiles.Position = UDim2.fromOffset(0, kinds + 11 + line)
		tiles.Size = UDim2.new(1, 0, 1, -kinds - 11 - line)
		grid.CellSize = UDim2.new(1 / 3, -9, 0, if compact then 54 else 92)
		grid.CellPadding = UDim2.fromOffset(12, if compact then 11 else 16)
		plateSpot.Size = UDim2.new(1, 0, 0, if compact then 34 else 48)
		name.Position = UDim2.new(0, 0, 1, -66)
		name.Visible = not compact -- no room; the chosen tile says it
		action.TextSize = if compact then 19 else 25
		play.TextSize = if compact then 17 else 21
		fit()
	end)
	return {
		root = root,
		viewport = viewport,
		world = world,
		plateSpot = plateSpot,
		logoSpot = logoSpot,
		name = name,
		action = action,
		play = play,
		slotBar = slotBar,
		who = who,
		tiles = tiles,
	}
end

local function holder(parent: Instance, share: number, shape: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint, frame.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(share, share)
	frame.BackgroundTransparency = 1
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = shape
	aspect.Parent = frame
	Widgets.stroke(frame, COLORS.outline, 3)
	frame.Parent = parent
	return frame
end

-- Room with the shape of the sign over the gate, for `fill` to draw in.
function LooksPanel.addSign(panel: LooksPanel, fill: (Frame) -> ())
	fill(holder(panel.plateSpot, 0.94, 8))
end

-- Room with the shape of the logo on a truck.
function LooksPanel.addLogo(panel: LooksPanel, fill: (Frame) -> ())
	fill(holder(panel.logoSpot, 0.8, 1.15))
end

function LooksPanel.addSlot(panel: LooksPanel, slot: Looks.SlotDefinition, order: number, active: boolean): TextButton
	local compact = Widgets.isCompact()
	local button = Widgets.button(
		panel.slotBar,
		"",
		if active then COLORS.tabActive else COLORS.tab,
		44,
		if compact then 42 else 54
	)
	button.Name = slot.id
	button.LayoutOrder = order
	local icon = Widgets.icon(button, slot.icon, if compact then 34 else 46)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	return button
end

-- `status` is the price or whether it is owned or worn.
function LooksPanel.addTile(
	panel: LooksPanel,
	text: string,
	status: string,
	color: Color3,
	order: number,
	selected: boolean
): TextButton
	local compact = Widgets.isCompact()
	local tile = Widgets.button(panel.tiles, "", color)
	tile.Name = text
	tile.LayoutOrder = order
	local name = Widgets.title(tile, text, if compact then 14 else 20)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Position = UDim2.fromScale(0, if compact then 0.08 else 0.14)
	local line = Widgets.title(tile, status, if compact then 13 else 18, COLORS.gold)
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.AnchorPoint = Vector2.new(0, 1)
	line.Position = UDim2.fromScale(0, if compact then 0.95 else 0.88)
	if selected then
		Widgets.stroke(tile, COLORS.gold, 4).BorderStrokePosition = Enum.BorderStrokePosition.Inner
	end
	return tile
end

return LooksPanel
