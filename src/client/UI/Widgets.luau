--!strict
-- Small builders for plain-Instance UI (no framework) and the game's visual theme
-- (docs/STYLE_GUIDE.md): things of a moving company: cardboard boxes, white paper with ink on it, strips of packing
-- tape, roads and lamps, all with thick navy outlines. Every builder returns the Instance it made, parented to `parent`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)

local Widgets = {}

Widgets.COLORS = {
	outline = Color3.fromRGB(18, 22, 46),
	panel = Color3.fromRGB(34, 57, 127),
	row = Color3.fromRGB(24, 38, 92),
	rowStroke = Color3.fromRGB(77, 116, 214),
	rowLocked = Color3.fromRGB(40, 46, 74),
	track = Color3.fromRGB(20, 26, 58),
	text = Color3.new(1, 1, 1),
	muted = Color3.fromRGB(200, 212, 245),
	money = Color3.fromRGB(109, 255, 90),
	gold = Color3.fromRGB(255, 200, 40),
	accent = Color3.fromRGB(255, 138, 20),
	accept = Color3.fromRGB(46, 190, 66),
	positive = Color3.fromRGB(34, 150, 70),
	action = Color3.fromRGB(47, 123, 240),
	danger = Color3.fromRGB(230, 60, 52),
	purple = Color3.fromRGB(128, 72, 230),
	cyan = Color3.fromRGB(40, 176, 216),
	disabled = Color3.fromRGB(92, 102, 132),
	tab = Color3.fromRGB(52, 70, 138),
	tabActive = Color3.fromRGB(255, 176, 16),
	tape = Color3.fromRGB(246, 220, 154),
	tapeText = Color3.fromRGB(90, 52, 19),
	-- The paint of the truck around every window, cardboard, and paper with what is written on it.
	body = Color3.fromRGB(255, 132, 24),
	kraft = Color3.fromRGB(222, 178, 120),
	kraftDark = Color3.fromRGB(180, 132, 80),
	paper = Color3.fromRGB(255, 250, 236),
	paperOff = Color3.fromRGB(226, 214, 192),
	ink = Color3.fromRGB(44, 40, 66),
	inkSoft = Color3.fromRGB(104, 90, 92),
	inkMoney = Color3.fromRGB(12, 128, 52),
	inkGold = Color3.fromRGB(176, 84, 4),
	road = Color3.fromRGB(62, 66, 84),
	lamp = Color3.fromRGB(255, 206, 60),
}

-- The loudest type (big titles in capitals, money: `Widgets.loud`), display type (small titles, buttons, numbers) and
-- body type. See docs/STYLE_GUIDE.md.
Widgets.FONTS = {
	loud = Font.fromEnum(Enum.Font.LuckiestGuy),
	display = Font.fromEnum(Enum.Font.FredokaOne),
	body = Font.fromEnum(Enum.Font.BuilderSansMedium),
	bold = Font.fromEnum(Enum.Font.BuilderSansBold),
	heavy = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
}

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Screens whose short side is at most this (phones, small tablets) are "compact": they get their own arrangement
-- at full size, because shrinking the big one makes text and buttons too small to use.
local COMPACT_SIZE = 620
-- Larger screens shrink an offset-sized ScreenGui a little until this many pixels tall.
local AUTO_SCALE_HEIGHT = 800
-- The widest thing on a large screen (a window with its title bar) needs this much room.
local AUTO_SCALE_WIDTH = 1010

function Widgets.isCompact(): boolean
	local camera = workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	local short = math.min(size.X, size.Y)
	-- The viewport is 1 x 1 until the window is ready.
	return short > 1 and short <= COMPACT_SIZE
end

-- Calls `apply` now and whenever the screen size changes.
function Widgets.onLayout(apply: (compact: boolean) -> ())
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			apply(Widgets.isCompact())
		end)
	end
	apply(Widgets.isCompact())
end

function Widgets.autoScale(gui: ScreenGui)
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	Widgets.onLayout(function(compact: boolean)
		local camera = workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(AUTO_SCALE_WIDTH, AUTO_SCALE_HEIGHT)
		local fit = math.min(size.X / AUTO_SCALE_WIDTH, size.Y / AUTO_SCALE_HEIGHT)
		scale.Scale = if compact then 1 else math.clamp(fit, 0.6, 1)
	end)
end

function Widgets.corner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

function Widgets.stroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

-- Top-light shading: full colour at the top, `shade` darker at the bottom.
function Widgets.shade(parent: Instance, shade: number): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1 - shade, 1 - shade, 1 - shade))
	g.Parent = parent
	return g
end

local function darker(color: Color3, amount: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s, v * (1 - amount))
end
Widgets.darker = darker

-- Repeats a pattern over a picture; `strength` is how strongly it shows.
function Widgets.pattern(label: ImageLabel | ImageButton, name: "quilt" | "stripes", size: number, strength: number?)
	label.Image = Icons.PATTERNS[name]
	label.ScaleType = Enum.ScaleType.Tile
	label.TileSize = UDim2.fromOffset(size, size)
	label.ImageTransparency = 1 - (strength or 1)
end

-- Styles a frame as a sheet of paper on a piece of cardboard: navy outline, cardboard edge, a hard drop edge.
function Widgets.panel(frame: GuiObject, radius: number?): GuiObject
	frame.BackgroundColor3 = Widgets.COLORS.paper
	frame.BackgroundTransparency = 0
	frame.BorderSizePixel = 0
	Widgets.corner(frame, radius or 10)
	Widgets.stroke(frame, Widgets.COLORS.outline, 3)
	Widgets.stroke(frame, Widgets.COLORS.kraft, 4).BorderStrokePosition = Enum.BorderStrokePosition.Inner
	Widgets.dropEdge(frame, 4)
	return frame
end

-- A hard navy edge under a control, so it looks thick.
function Widgets.dropEdge(target: Instance, depth: number)
	local shadow = Instance.new("UIShadow")
	shadow.BlurRadius = UDim.new(0, 0)
	shadow.Color = Widgets.COLORS.outline
	shadow.Offset = UDim2.fromOffset(0, depth)
	shadow.Transparency = 0
	shadow.Spread = UDim2.fromOffset(3, 3)
	shadow.Parent = target
end

function Widgets.padding(parent: Instance, vertical: number, horizontal: number): UIPadding
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, vertical)
	p.PaddingBottom = UDim.new(0, vertical)
	p.PaddingLeft = UDim.new(0, horizontal)
	p.PaddingRight = UDim.new(0, horizontal)
	p.Parent = parent
	return p
end

function Widgets.list(parent: Instance, spacing: number, horizontal: boolean?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, spacing)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	if horizontal then
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
	end
	layout.Parent = parent
	return layout
end

-- A wrapping text label that grows to fit its text; ink on paper unless told otherwise.
function Widgets.label(parent: Instance, text: string, size: number, bold: boolean?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.FontFace = if bold then Widgets.FONTS.bold else Widgets.FONTS.body
	l.TextSize = size
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Widgets.COLORS.ink
	l.Text = text
	l.Parent = parent
	return l
end

-- Changes the text size of a label together with the room it takes.
function Widgets.setTextSize(label: TextLabel, size: number)
	label.TextSize = size
	label.Size = UDim2.new(label.Size.X, UDim.new(0, size + 2))
end

-- A navy line around the letters.
function Widgets.outlined(text: GuiObject, thickness: number?): UIStroke
	local s = Widgets.stroke(text, Widgets.COLORS.outline, thickness or 2)
	s.Name = "TextOutline"
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	return s
end

-- A heading printed on paper: display font, no outline.
function Widgets.heading(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local l = Widgets.label(parent, text, size, true, color)
	l.FontFace = Widgets.FONTS.display
	return l
end

-- A heading in the display font, white with an outline: for everything that is not paper.
function Widgets.title(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local l = Widgets.label(parent, text, size, true, color or Widgets.COLORS.text)
	l.FontFace = Widgets.FONTS.display
	Widgets.outlined(l, if size >= 26 then 3 else 2)
	return l
end

-- Big titles and money. The letters of this font stand high in their line: a label moves them down to the middle.
Widgets.LOUD_DROP = 0.1 -- share of the text size
function Widgets.loud(label: TextLabel)
	label.FontFace = Widgets.FONTS.loud
	local shift = Instance.new("UIPadding")
	shift.Parent = label
	local function follow()
		local drop = math.round(label.TextSize * Widgets.LOUD_DROP)
		shift.PaddingTop, shift.PaddingBottom = UDim.new(0, drop), UDim.new(0, -drop)
	end
	follow()
	label:GetPropertyChangedSignal("TextSize"):Connect(follow)
end

-- One line in the display font that is as wide as its text.
function Widgets.inline(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local l = Widgets.title(parent, text, size, color)
	l.Size = UDim2.fromOffset(0, size + 4)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.TextWrapped = false
	return l
end

-- Keeps a one-line text inside `box`, with `margin` and the room of `beside` left free: words that are longer in another
-- language get smaller.
function Widgets.fit(label: TextLabel, box: GuiObject, margin: number, beside: GuiObject?)
	local scale = Instance.new("UIScale")
	scale.Name = "Fit"
	scale.Parent = label
	local function follow()
		local wide = label.AbsoluteSize.X / scale.Scale
		local room = box.AbsoluteSize.X - margin - (if beside then beside.AbsoluteSize.X else 0)
		if wide > 0 and room > 0 then
			local share = math.min(1, room / wide)
			if math.abs(share - scale.Scale) > 0.01 then
				scale.Scale = share
			end
		end
	end
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
	box:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow)
	follow()
end

-- One of the game's icons (Shared.Config.Icons), square.
function Widgets.icon(parent: Instance, name: string, size: number): GuiObject
	local icon = Icons.LIST[name]
	assert(icon, `[Widgets] no icon '{name}'`)
	local made: GuiObject
	if icon.image ~= "" then
		local picture = Instance.new("ImageLabel")
		picture.Image = icon.image
		picture.ScaleType = Enum.ScaleType.Fit
		made = picture
	else
		local emoji = Instance.new("TextLabel")
		emoji.Text = icon.emoji
		emoji.TextScaled = true
		made = emoji
	end
	made.Name = "Icon"
	made.Size = UDim2.fromOffset(size, size)
	made.BackgroundTransparency = 1
	made.Parent = parent
	return made
end

-- Called on every button press (the audio controller plugs a click sound in here).
local clickHandler: (() -> ())? = nil
function Widgets.setClickHandler(handler: () -> ())
	clickHandler = handler
end

-- Hover grows the control a little, pressing turns its shine over so it looks pushed in. It never shrinks: a press on
-- the very edge would end up beside the button and be lost.
function Widgets.feedback(button: GuiButton)
	local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = button
	local shine = button:FindFirstChild("Shine")
	local gradient = shine and shine:FindFirstChildOfClass("UIGradient")
	local function press(down: boolean)
		if gradient then
			gradient.Rotation = if down then 270 else 90
		end
	end
	local function to(value: number)
		TweenService:Create(scale, QUICK, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		to(1.04)
	end)
	button.MouseLeave:Connect(function()
		to(1)
		press(false)
	end)
	button.MouseButton1Down:Connect(function()
		press(true)
	end)
	button.MouseButton1Up:Connect(function()
		press(false)
	end)
	button.Activated:Connect(function()
		if clickHandler then
			clickHandler()
		end
	end)
end

local COLUMN_GAP = 12
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

-- See-through shine: a light edge on top, clear in the middle, a dark edge at the bottom.
local GLOSS_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, WHITE),
	ColorSequenceKeypoint.new(0.5, WHITE),
	ColorSequenceKeypoint.new(0.51, BLACK),
	ColorSequenceKeypoint.new(1, BLACK),
})
local GLOSS_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.45),
	NumberSequenceKeypoint.new(0.07, 0.45),
	NumberSequenceKeypoint.new(0.08, 0.8),
	NumberSequenceKeypoint.new(0.5, 1),
	NumberSequenceKeypoint.new(0.87, 1),
	NumberSequenceKeypoint.new(0.88, 0.7),
	NumberSequenceKeypoint.new(1, 0.7),
})

local function cover(parent: GuiObject, radius: number, pattern: "quilt" | "stripes")
	local picture = Instance.new("ImageLabel")
	picture.Name = "Pattern"
	picture.ZIndex = 0
	picture.Size = UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.Parent = parent
	Widgets.corner(picture, radius)
	Widgets.pattern(picture, pattern, if pattern == "stripes" then 96 else 28)
end

-- Gives a control its glossy surface, navy outline and thick lower edge. The shine is a layer of its own: a gradient
-- on the control itself would colour its text as well.
function Widgets.face(parent: GuiObject, color: Color3, radius: number, pattern: ("quilt" | "stripes")?)
	parent.BackgroundColor3 = color
	parent.BackgroundTransparency = 0
	parent.BorderSizePixel = 0
	Widgets.corner(parent, radius)
	Widgets.stroke(parent, Widgets.COLORS.outline, 3)
	Widgets.dropEdge(parent, 4)
	if pattern then
		cover(parent, radius, pattern)
	end
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.ZIndex = 0
	shine.Size = UDim2.fromScale(1, 1)
	shine.BackgroundColor3 = WHITE
	shine.BorderSizePixel = 0
	shine.Parent = parent
	Widgets.corner(shine, radius)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = GLOSS_COLOR
	gradient.Transparency = GLOSS_TRANSPARENCY
	gradient.Parent = shine
end

-- Restyles an existing button in a theme colour (used when a button changes role).
function Widgets.recolor(button: GuiButton, color: Color3)
	button.BackgroundColor3 = color
end

function Widgets.button(parent: Instance, text: string, color: Color3, width: number?, height: number?): TextButton
	local b = Instance.new("TextButton")
	b.Size = if width then UDim2.fromOffset(width, height or 36) else UDim2.new(1, 0, 0, height or 36)
	b.AutoButtonColor = false
	b.FontFace = Widgets.FONTS.display
	b.TextSize = 16
	b.TextColor3 = WHITE
	b.TextWrapped = true
	b.Text = text
	b.Parent = parent
	Widgets.face(b, color, 8)
	Widgets.outlined(b)
	Widgets.feedback(b)
	return b
end

-- A one-line text field.
function Widgets.input(parent: Instance, text: string, placeholder: string): TextBox
	local box = Instance.new("TextBox")
	box.AutoLocalize = false -- what the player wrote
	box.BackgroundColor3 = Widgets.COLORS.panel
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	box.ClipsDescendants = true
	box.FontFace = Widgets.FONTS.bold
	box.TextSize = 17
	box.TextColor3 = Widgets.COLORS.text
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Widgets.COLORS.muted
	box.Text = text
	box.Parent = parent
	Widgets.corner(box, 8)
	Widgets.stroke(box, Widgets.COLORS.outline, 3)
	Widgets.padding(box, 0, 12)
	return box
end

-- Puts an icon and a text side by side in the middle of a button. Returns the text.
function Widgets.iconText(button: TextButton, icon: string, text: string, iconSize: number, textSize: number): TextLabel
	button.Text = ""
	local row = Instance.new("Frame")
	row.Name = "Content"
	row.Size = UDim2.fromScale(1, 1)
	row.BackgroundTransparency = 1
	row.Parent = button
	Widgets.list(row, 4, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local picture = Widgets.icon(row, icon, iconSize)
	picture.LayoutOrder = 1
	local label = Widgets.inline(row, text, textSize)
	label.Name = "Label"
	label.LayoutOrder = 2
	Widgets.fit(label, button, 14, picture)
	return label
end

-- A menu button that is a moving box: cardboard, taped down the middle, with a coloured label that says what is in it.
-- The caller sizes it, and the label with `Widgets.setTileLabel`.
function Widgets.tile(parent: Instance, icon: string?, text: string, color: Color3): TextButton
	local b = Widgets.button(parent, "", Widgets.COLORS.kraft)
	b.Name = text
	local tape = Instance.new("Frame")
	tape.Name = "Strip"
	tape.ZIndex = 0
	tape.AnchorPoint = Vector2.new(0.5, 0)
	tape.Position = UDim2.fromScale(0.5, 0)
	tape.Size = UDim2.fromScale(0.26, 1)
	tape.BackgroundColor3 = Widgets.COLORS.tape
	tape.BackgroundTransparency = 0.25
	tape.BorderSizePixel = 0
	tape.Parent = b
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.AnchorPoint = Vector2.new(0, 1)
	band.Position = UDim2.fromScale(0, 1)
	band.BackgroundColor3 = color
	band.BorderSizePixel = 0
	band.Parent = b
	Widgets.corner(band, 8)
	Widgets.stroke(band, Widgets.COLORS.outline, 2)
	Widgets.shade(band, 0.22)
	if icon then
		local picture = Widgets.icon(b, icon, 0)
		picture.AnchorPoint = Vector2.new(0.5, 0)
		picture.ZIndex = 2
	end
	local label = Widgets.inline(b, text, 14)
	label.Name = "Label"
	label.ZIndex = 3
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	Widgets.fit(label, b, 6)
	Widgets.setTileLabel(b, 24, 14)
	return b
end

-- Height of the label on a tile and size of the word on it; the icon takes the rest and stands a little over both edges.
function Widgets.setTileLabel(tile: TextButton, height: number, textSize: number)
	local band = tile:FindFirstChild("Band") :: Frame
	band.Size = UDim2.new(1, 0, 0, height)
	local label = tile:FindFirstChild("Label") :: TextLabel
	Widgets.setTextSize(label, textSize)
	label.Position = UDim2.new(0.5, 0, 1, -height / 2)
	local picture = tile:FindFirstChild("Icon")
	if picture and picture:IsA("GuiObject") then
		picture.Position = UDim2.new(0.5, 0, 0, -4)
		picture.Size = UDim2.new(1, 0, 1, 8 - height)
	end
end

-- The colours of a die.
Widgets.IVORY = Color3.fromRGB(244, 242, 234)
local INK = Color3.fromRGB(24, 24, 32)
-- Where the dots of each number are: 1 to 3 across and down.
local DOTS: { { { number } } } = {
	{ { 2, 2 } },
	{ { 1, 1 }, { 3, 3 } },
	{ { 1, 1 }, { 2, 2 }, { 3, 3 } },
	{ { 1, 1 }, { 1, 3 }, { 3, 1 }, { 3, 3 } },
	{ { 1, 1 }, { 1, 3 }, { 2, 2 }, { 3, 1 }, { 3, 3 } },
	{ { 1, 1 }, { 1, 2 }, { 1, 3 }, { 3, 1 }, { 3, 2 }, { 3, 3 } },
}

-- The dots of a die with `number` on top, across all of `parent`.
function Widgets.dots(parent: Instance, number: number)
	for _, at in DOTS[number] do
		local dot = Instance.new("Frame")
		dot.Name, dot.BackgroundColor3, dot.AnchorPoint = "Dot", INK, Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(at[1] * 0.35 - 0.2, at[2] * 0.35 - 0.2)
		dot.Size = UDim2.fromScale(0.26, 0.26)
		dot.Parent = parent
		Widgets.corner(dot, 0).CornerRadius = UDim.new(0.5, 0)
	end
end

-- Two dice, drawn: the picture of the daily roll.
function Widgets.dice(parent: Instance): Frame
	local pair = Instance.new("Frame")
	pair.Name = "Dice"
	pair.BackgroundTransparency = 1
	pair.Parent = parent
	local shape = Instance.new("UIAspectRatioConstraint")
	shape.AspectRatio = 1.25
	shape.Parent = pair
	for index, number in { 5, 3 } do
		local die = Instance.new("Frame")
		die.Name = "Die"
		die.AnchorPoint = Vector2.new(0.5, 0.5)
		die.Position = if index == 1 then UDim2.fromScale(0.31, 0.42) else UDim2.fromScale(0.71, 0.62)
		die.Size = UDim2.fromScale(0.5, 0.625)
		die.Rotation = if index == 1 then -14 else 12
		die.BackgroundColor3 = Widgets.IVORY
		die.Parent = pair
		Widgets.corner(die, 0).CornerRadius = UDim.new(0.2, 0)
		Widgets.stroke(die, Widgets.COLORS.outline, 2)
		local face = Instance.new("Frame")
		face.Position, face.Size = UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.8, 0.8)
		face.BackgroundTransparency = 1
		face.Parent = die
		Widgets.dots(face, number)
	end
	return pair
end

-- A small red mark on a button's corner ("!").
function Widgets.badge(parent: GuiObject, text: string): TextLabel
	local b = Instance.new("TextLabel")
	b.Name = "Badge"
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.new(1, -3, 0, 3)
	b.Size = UDim2.fromOffset(20, 20)
	b.Rotation = 8
	b.BackgroundColor3 = Widgets.COLORS.danger
	b.FontFace = Widgets.FONTS.display
	b.TextSize = 14
	b.TextColor3 = WHITE
	b.Text = text
	b.Parent = parent
	Widgets.corner(b, 5)
	Widgets.stroke(b, Widgets.COLORS.outline, 2)
	return b
end

-- A strip of packing tape with a word on it.
function Widgets.tape(parent: Instance, text: string, size: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = "Tape"
	t.Size = UDim2.fromOffset(0, size + 10)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Rotation = -3
	t.BackgroundColor3 = Widgets.COLORS.tape
	t.FontFace = Widgets.FONTS.heavy
	t.TextSize = size
	t.TextColor3 = Widgets.COLORS.tapeText
	t.Text = text
	t.Parent = parent
	Widgets.padding(t, 0, 12)
	Widgets.stroke(t, Widgets.COLORS.outline, 2)
	return t
end

-- A road: grey, with a dashed line; `share` of it is behind the little truck that drives on it. Returns the road and a
-- function that moves the truck, at once or by driving there.
function Widgets.road(parent: Instance, height: number, order: number?): (Frame, (share: number, drive: boolean?) -> ())
	local track = Instance.new("Frame")
	track.Name = "Road"
	track.LayoutOrder = order or 0
	track.Size = UDim2.new(1, 0, 0, height)
	track.BackgroundColor3 = Widgets.COLORS.road
	track.Parent = parent
	Widgets.corner(track, height // 4)
	Widgets.stroke(track, Widgets.COLORS.outline, 2)
	local done = Instance.new("Frame")
	done.Name = "Fill"
	done.Size = UDim2.fromScale(0, 1)
	done.BackgroundColor3 = Widgets.COLORS.gold
	done.Parent = track
	Widgets.corner(done, height // 4)
	Widgets.shade(done, 0.2)
	for index = 1, 9 do
		local dash = Instance.new("Frame")
		dash.Name = "Dash"
		dash.AnchorPoint = Vector2.new(0.5, 0.5)
		dash.Position = UDim2.fromScale((index - 0.5) / 9, 0.5)
		dash.Size = UDim2.new(0.055, 0, 0, math.max(2, height // 8))
		dash.BackgroundColor3 = Color3.new(1, 1, 1)
		dash.BackgroundTransparency = 0.35
		dash.BorderSizePixel = 0
		dash.Parent = track
	end
	local truck = Instance.new("ImageLabel")
	truck.Name = "Truck"
	truck.AnchorPoint = Vector2.new(0.5, 0.86)
	truck.Size = UDim2.fromOffset(height * 2.1, height * 1.3)
	truck.BackgroundTransparency = 1
	truck.Image = Icons.PICTURES.mini
	truck.ZIndex = 3
	truck.Parent = track
	local function set(share: number, drive: boolean?)
		local at = math.clamp(share, 0, 1)
		local fill, place = UDim2.fromScale(at, 1), UDim2.new(at, (0.5 - at) * height * 2.2, 1, 0)
		if drive then
			local move = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(done, move, { Size = fill }):Play()
			TweenService:Create(truck, move, { Position = place }):Play()
		else
			done.Size, truck.Position = fill, place
		end
	end
	set(0)
	return track, set
end

-- A licence plate with something to read on it (the player's money on every window).
function Widgets.plate(parent: Instance, text: string, size: number): TextLabel
	local plate = Instance.new("TextLabel")
	plate.Name = "Plate"
	plate.AutomaticSize = Enum.AutomaticSize.X
	plate.Size = UDim2.fromOffset(0, size + 14)
	plate.BackgroundColor3 = Color3.fromRGB(240, 246, 255)
	plate.TextColor3 = Widgets.COLORS.inkMoney
	plate.FontFace = Widgets.FONTS.display
	plate.TextSize = size
	plate.Text = text
	plate.Parent = parent
	Widgets.padding(plate, 0, 14)
	Widgets.corner(plate, 7)
	Widgets.stroke(plate, Widgets.COLORS.outline, 3)
	return plate
end

-- A round stamp in ink, for what is done or yours ("OWNED").
function Widgets.stamp(parent: Instance, text: string, size: number, color: Color3): TextLabel
	local stamp = Instance.new("TextLabel")
	stamp.Name = "Stamp"
	stamp.AutomaticSize = Enum.AutomaticSize.X
	stamp.Size = UDim2.fromOffset(0, size + 12)
	stamp.Rotation = -7
	stamp.BackgroundTransparency = 1
	stamp.TextColor3 = color
	stamp.FontFace = Widgets.FONTS.heavy
	stamp.TextSize = size
	stamp.Text = text
	stamp.Parent = parent
	Widgets.padding(stamp, 0, 9)
	Widgets.corner(stamp, 5)
	Widgets.stroke(stamp, color, 3)
	return stamp
end

-- A panel with a tape label over its top left corner. Returns the holder to place, the panel to fill (top to bottom)
-- and the label.
function Widgets.tagCard(parent: Instance, name: string, tag: string): (Frame, ImageLabel, TextLabel)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local card = Instance.new("ImageLabel")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(0, 12)
	card.Size = UDim2.fromScale(1, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Parent = holder
	Widgets.panel(card)
	Widgets.list(card, 5)
	local tape = Widgets.tape(holder, tag, 13)
	tape.Position = UDim2.fromOffset(-6, 0)
	return holder, card, tape
end

-- A sheet of paper that grows with its content, laid out top to bottom.
function Widgets.card(parent: Instance, order: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = color or Widgets.COLORS.paper
	f.Parent = parent
	Widgets.corner(f, 9)
	Widgets.stroke(f, Widgets.COLORS.outline, 3)
	Widgets.padding(f, 10, 14)
	Widgets.list(f, 4)
	return f
end

-- Cards side by side, `count` in a row, as high as their content; give each one the size `Widgets.share(count)`.
function Widgets.columns(parent: Instance, order: number): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundTransparency = 1
	f.Parent = parent
	local layout = Widgets.list(f, COLUMN_GAP, true)
	layout.Wraps = true
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.ItemLineAlignment = Enum.ItemLineAlignment.Stretch
	return f
end

function Widgets.share(count: number): UDim2
	return UDim2.new(1 / count, -math.ceil(COLUMN_GAP * (count - 1) / count) - 1, 0, 0)
end

-- A pill-shaped tag ("Residential", "★★☆", "3 boxes").
function Widgets.chip(parent: Instance, text: string, color: Color3, order: number?): TextLabel
	local c = Instance.new("TextLabel")
	c.LayoutOrder = order or 0
	c.Size = UDim2.fromOffset(0, 20)
	c.AutomaticSize = Enum.AutomaticSize.X
	c.BackgroundColor3 = color
	c.BackgroundTransparency = 0.72
	c.FontFace = Widgets.FONTS.bold
	c.TextSize = if Widgets.isCompact() then 12 else 13
	c.TextColor3 = color:Lerp(Widgets.COLORS.ink, 0.7)
	c.Text = text
	c.Parent = parent
	Widgets.corner(c, 10)
	Widgets.padding(c, 0, 8)
	Widgets.stroke(c, color, 1, 0.4)
	return c
end

-- A horizontal row of chips (wraps on narrow screens).
function Widgets.chipRow(parent: Instance, order: number): Frame
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.fromScale(1, 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	row.BackgroundTransparency = 1
	row.Parent = parent
	local layout = Widgets.list(row, 4, true)
	layout.Wraps = true
	return row
end

-- A progress bar: returns the track and its fill (set fill.Size.X.Scale to the fraction).
function Widgets.bar(parent: Instance, height: number, color: Color3, order: number?): (Frame, Frame)
	local track = Instance.new("Frame")
	track.Name = "Bar"
	track.LayoutOrder = order or 0
	track.Size = UDim2.new(1, 0, 0, height)
	track.BackgroundColor3 = Widgets.COLORS.track
	track.Parent = parent
	Widgets.corner(track, 6)
	Widgets.stroke(track, Widgets.COLORS.outline, 2)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.Parent = track
	Widgets.corner(fill, 6)
	Widgets.shade(fill, 0.25)
	return track, fill
end

-- Pops a window in (slightly small to full size, with overshoot).
function Widgets.popIn(target: GuiObject)
	local scale = target:FindFirstChild("PopScale")
	if scale == nil then
		local s = Instance.new("UIScale")
		s.Name = "PopScale"
		s.Parent = target
		scale = s
	end
	if scale and scale:IsA("UIScale") then
		scale.Scale = 0.85
		TweenService:Create(scale, POP, { Scale = 1 }):Play()
	end
end

-- A vertical scrolling list whose canvas grows with its content.
function Widgets.scroll(parent: Instance, size: UDim2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Size = size
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 6
	s.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	s.ScrollBarImageColor3 = Widgets.COLORS.outline
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	Widgets.list(s, 12)
	Widgets.padding(s, 5, 5)
	return s
end

-- Removes everything but layout objects.
function Widgets.clear(container: Instance)
	for _, child in container:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") and not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end
end

-- 1234567 -> "1,234,567"
function Widgets.count(amount: number): string
	local digits = tostring(math.floor(amount))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return if string.sub(formatted, 1, 1) == "," then string.sub(formatted, 2) else formatted
end

-- 1234567 -> "$1,234,567"
function Widgets.money(amount: number): string
	return (if amount < 0 then "-$" else "$") .. Widgets.count(math.abs(amount))
end

-- 0.15 -> "+15%"
function Widgets.percent(share: number): string
	return `+{math.floor(share * 100 + 0.5)}%`
end

return Widgets
