--!strict
-- Small builders for plain-Instance UI (no framework) and the game's visual theme
-- (docs/STYLE_GUIDE.md). Every builder returns the Instance it made, parented to `parent`.

local TweenService = game:GetService("TweenService")

local Widgets = {}

Widgets.COLORS = {
	panel = Color3.fromRGB(18, 28, 52),
	panelStroke = Color3.fromRGB(8, 14, 30),
	row = Color3.fromRGB(30, 44, 78),
	rowStroke = Color3.fromRGB(58, 78, 124),
	rowLocked = Color3.fromRGB(32, 36, 48),
	track = Color3.fromRGB(10, 18, 38),
	text = Color3.new(1, 1, 1),
	muted = Color3.fromRGB(170, 184, 214),
	money = Color3.fromRGB(70, 215, 110),
	gold = Color3.fromRGB(255, 200, 60),
	brand = Color3.fromRGB(30, 79, 160),
	accent = Color3.fromRGB(255, 140, 30),
	accept = Color3.fromRGB(255, 140, 30),
	positive = Color3.fromRGB(46, 170, 90),
	action = Color3.fromRGB(56, 128, 235),
	danger = Color3.fromRGB(220, 68, 72),
	disabled = Color3.fromRGB(70, 78, 96),
	tab = Color3.fromRGB(34, 50, 88),
	tabActive = Color3.fromRGB(255, 140, 30),
}

-- Display type (titles, numbers) and body type. See docs/STYLE_GUIDE.md.
Widgets.FONTS = {
	display = Font.fromEnum(Enum.Font.FredokaOne),
	body = Font.fromEnum(Enum.Font.BuilderSansMedium),
	bold = Font.fromEnum(Enum.Font.BuilderSansBold),
	heavy = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
}

local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- Shrinks an offset-sized ScreenGui on short screens (phones) so panels fit; full size from
-- AUTO_SCALE_HEIGHT pixels tall up.
local AUTO_SCALE_HEIGHT = 800
local AUTO_SCALE_MIN = 0.6

function Widgets.autoScale(gui: ScreenGui): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local camera = workspace.CurrentCamera
	local function update()
		local height = if camera then camera.ViewportSize.Y else AUTO_SCALE_HEIGHT
		scale.Scale = math.clamp(height / AUTO_SCALE_HEIGHT, AUTO_SCALE_MIN, 1)
	end
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
	update()
	return scale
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

-- Styles a frame as a main panel: deep navy, outline, light inner edge, soft shadow, top-light.
function Widgets.panel(frame: GuiObject, radius: number?): GuiObject
	frame.BackgroundColor3 = Widgets.COLORS.panel
	frame.BackgroundTransparency = 0.06
	Widgets.corner(frame, radius or 12)
	Widgets.stroke(frame, Widgets.COLORS.panelStroke, 2, 0.1)
	Widgets.stroke(frame, Widgets.COLORS.rowStroke, 1, 0.35).BorderStrokePosition = Enum.BorderStrokePosition.Inner
	local shadow = Instance.new("UIShadow")
	shadow.BlurRadius = UDim.new(0, 12)
	shadow.Offset = UDim2.fromOffset(0, 4)
	shadow.Transparency = 0.65
	shadow.Parent = frame
	Widgets.shade(frame, 0.18)
	return frame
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

-- A wrapping text label that grows to fit its text.
function Widgets.label(parent: Instance, text: string, size: number, bold: boolean?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.FontFace = if bold then Widgets.FONTS.bold else Widgets.FONTS.body
	l.TextSize = size
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Widgets.COLORS.text
	l.Text = text
	l.Parent = parent
	return l
end

-- A heading in the display font.
function Widgets.title(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local l = Widgets.label(parent, text, size, true, color)
	l.FontFace = Widgets.FONTS.display
	return l
end

-- Called on every button press (the audio controller plugs a click sound in here).
local clickHandler: (() -> ())? = nil
function Widgets.setClickHandler(handler: () -> ())
	clickHandler = handler
end

-- Hover grows the control a little, pressing squashes it: tactile feedback on mouse and touch.
function Widgets.feedback(button: GuiButton)
	local scale = button:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = button
	local hovered = false
	local function to(value: number)
		TweenService:Create(scale, QUICK, { Scale = value }):Play()
	end
	button.MouseEnter:Connect(function()
		hovered = true
		to(1.04)
	end)
	button.MouseLeave:Connect(function()
		hovered = false
		to(1)
	end)
	button.MouseButton1Down:Connect(function()
		to(0.95)
	end)
	button.MouseButton1Up:Connect(function()
		to(if hovered then 1.04 else 1)
	end)
	button.Activated:Connect(function()
		if clickHandler then
			clickHandler()
		end
	end)
end

-- Restyles an existing button in a theme colour (used when a button changes role).
function Widgets.recolor(button: GuiButton, color: Color3)
	button.BackgroundColor3 = color
	local outline = button:FindFirstChild("Outline")
	if outline and outline:IsA("UIStroke") then
		outline.Color = darker(color, 0.45)
	end
end

function Widgets.button(parent: Instance, text: string, color: Color3, width: number?, height: number?): TextButton
	local b = Instance.new("TextButton")
	b.Size = if width then UDim2.fromOffset(width, height or 36) else UDim2.new(1, 0, 0, height or 36)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.FontFace = Widgets.FONTS.heavy
	b.TextSize = 16
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextWrapped = true
	b.Text = text
	b.Parent = parent
	Widgets.corner(b, 10)
	Widgets.shade(b, 0.22)
	local outline = Widgets.stroke(b, darker(color, 0.45), 2)
	outline.Name = "Outline"
	local textStroke = Instance.new("UIStroke")
	textStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	textStroke.Color = Color3.new(0, 0, 0)
	textStroke.Transparency = 0.75
	textStroke.Thickness = 1
	textStroke.Parent = b
	Widgets.feedback(b)
	return b
end

-- A rounded card that grows with its content, laid out top to bottom.
function Widgets.card(parent: Instance, order: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.BackgroundColor3 = color or Widgets.COLORS.row
	f.Parent = parent
	Widgets.corner(f, 10)
	Widgets.stroke(f, Widgets.COLORS.rowStroke, 1, if color == Widgets.COLORS.rowLocked then 0.7 else 0.35)
	Widgets.shade(f, 0.12)
	Widgets.padding(f, 10, 12)
	Widgets.list(f, 4)
	return f
end

-- A pill-shaped tag ("Residential", "★★☆", "3 boxes").
function Widgets.chip(parent: Instance, text: string, color: Color3, order: number?): TextLabel
	local c = Instance.new("TextLabel")
	c.LayoutOrder = order or 0
	c.Size = UDim2.fromOffset(0, 20)
	c.AutomaticSize = Enum.AutomaticSize.X
	c.BackgroundColor3 = color
	c.BackgroundTransparency = 0.75
	c.FontFace = Widgets.FONTS.bold
	c.TextSize = 12
	c.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.55)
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
	Widgets.corner(track, math.ceil(height / 2))
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	fill.Parent = track
	Widgets.corner(fill, math.ceil(height / 2))
	Widgets.shade(fill, 0.2)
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
	s.ScrollBarImageColor3 = Widgets.COLORS.rowStroke
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	Widgets.list(s, 8)
	Widgets.padding(s, 3, 3)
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

-- 1234567 -> "$1,234,567"
function Widgets.money(amount: number): string
	local digits = tostring(math.floor(math.abs(amount)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return (if amount < 0 then "-$" else "$") .. formatted
end

-- 0.15 -> "+15%"
function Widgets.percent(share: number): string
	return `+{math.floor(share * 100 + 0.5)}%`
end

return Widgets
