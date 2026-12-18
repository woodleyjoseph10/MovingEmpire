--!strict
-- Small builders for plain-Instance UI (no framework). Every function returns the Instance it
-- made, parented to `parent`.

local Widgets = {}

Widgets.COLORS = {
	panel = Color3.fromRGB(24, 32, 28),
	row = Color3.fromRGB(38, 48, 42),
	rowLocked = Color3.fromRGB(34, 36, 36),
	text = Color3.new(1, 1, 1),
	muted = Color3.fromRGB(180, 188, 182),
	money = Color3.fromRGB(120, 230, 140),
	gold = Color3.fromRGB(255, 225, 140),
	accept = Color3.fromRGB(40, 120, 70),
	action = Color3.fromRGB(45, 95, 150),
	danger = Color3.fromRGB(130, 45, 45),
	disabled = Color3.fromRGB(70, 72, 72),
	tab = Color3.fromRGB(44, 56, 50),
	tabActive = Color3.fromRGB(70, 140, 95),
}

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
	l.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	l.TextSize = size
	l.TextWrapped = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = color or Widgets.COLORS.text
	l.Text = text
	l.Parent = parent
	return l
end

function Widgets.button(parent: Instance, text: string, color: Color3, width: number?, height: number?): TextButton
	local b = Instance.new("TextButton")
	b.Size = if width then UDim2.fromOffset(width, height or 36) else UDim2.new(1, 0, 0, height or 36)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 15
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextWrapped = true
	b.Text = text
	b.Parent = parent
	Widgets.corner(b, 8)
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
	Widgets.corner(f, 8)
	Widgets.padding(f, 8, 10)
	Widgets.list(f, 4)
	return f
end

-- A vertical scrolling list whose canvas grows with its content.
function Widgets.scroll(parent: Instance, size: UDim2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Size = size
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 6
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	Widgets.list(s, 6)
	Widgets.padding(s, 2, 2)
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
