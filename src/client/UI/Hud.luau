--!strict
-- Builds the HUD ScreenGui (plain Instances, no UI framework). Returns handles the HUD
-- controller updates; this module holds no state.

export type Hud = {
	gui: ScreenGui,
	moneyLabel: TextLabel,
	toastList: Frame,
}

local Hud = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Hud.create(parent: Instance): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local moneyFrame = Instance.new("Frame")
	moneyFrame.Name = "Money"
	moneyFrame.AnchorPoint = Vector2.new(1, 0)
	moneyFrame.Position = UDim2.new(1, -16, 0, 16)
	moneyFrame.Size = UDim2.fromOffset(220, 48)
	moneyFrame.BackgroundColor3 = Color3.fromRGB(24, 32, 28)
	moneyFrame.BackgroundTransparency = 0.15
	moneyFrame.Parent = gui
	corner(moneyFrame, 10)

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = moneyFrame

	local moneyLabel = Instance.new("TextLabel")
	moneyLabel.Name = "Amount"
	moneyLabel.Size = UDim2.fromScale(1, 1)
	moneyLabel.BackgroundTransparency = 1
	moneyLabel.Font = Enum.Font.GothamBold
	moneyLabel.TextScaled = true
	moneyLabel.TextColor3 = Color3.fromRGB(120, 230, 140)
	moneyLabel.TextXAlignment = Enum.TextXAlignment.Right
	moneyLabel.Text = "Loading…"
	moneyLabel.Parent = moneyFrame

	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = 28
	sizeLimit.Parent = moneyLabel

	local toastList = Instance.new("Frame")
	toastList.Name = "Toasts"
	toastList.AnchorPoint = Vector2.new(0.5, 0)
	toastList.Position = UDim2.new(0.5, 0, 0, 16)
	toastList.Size = UDim2.fromOffset(420, 300)
	toastList.BackgroundTransparency = 1
	toastList.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = toastList

	gui.Parent = parent
	return { gui = gui, moneyLabel = moneyLabel, toastList = toastList }
end

local TOAST_COLORS = {
	Info = Color3.fromRGB(40, 60, 90),
	Success = Color3.fromRGB(30, 90, 50),
	Error = Color3.fromRGB(120, 35, 35),
}

function Hud.createToast(hud: Hud, kind: "Info" | "Success" | "Error", text: string, order: number): Frame
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.LayoutOrder = order
	toast.Size = UDim2.fromOffset(420, 40)
	toast.BackgroundColor3 = TOAST_COLORS[kind]
	toast.BackgroundTransparency = 0.1
	corner(toast, 8)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -20, 1, 0)
	label.Position = UDim2.fromOffset(10, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 16
	label.TextWrapped = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = toast

	toast.Parent = hud.toastList
	return toast
end

-- 1234567 -> "$1,234,567"
function Hud.formatMoney(amount: number): string
	local digits = tostring(math.floor(math.abs(amount)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return (if amount < 0 then "-$" else "$") .. formatted
end

return Hud
