--!strict
-- Builds the HUD ScreenGui (plain Instances, no UI framework). Returns handles the HUD
-- controller updates; this module holds no state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Hud = {
	gui: ScreenGui,
	moneyLabel: TextLabel,
	levelLabel: TextLabel,
	xpLabel: TextLabel,
	xpFill: Frame,
	toastList: Frame,
}

local XP_FILL_COLOR = Color3.fromRGB(240, 190, 70)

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

	-- Company level and XP progress, under the money display.
	local companyFrame = Instance.new("Frame")
	companyFrame.Name = "Company"
	companyFrame.AnchorPoint = Vector2.new(1, 0)
	companyFrame.Position = UDim2.new(1, -16, 0, 72)
	companyFrame.Size = UDim2.fromOffset(220, 50)
	companyFrame.BackgroundColor3 = Color3.fromRGB(24, 32, 28)
	companyFrame.BackgroundTransparency = 0.15
	companyFrame.Parent = gui
	corner(companyFrame, 10)

	local levelLabel = Instance.new("TextLabel")
	levelLabel.Name = "Level"
	levelLabel.Position = UDim2.fromOffset(14, 6)
	levelLabel.Size = UDim2.new(0.5, -14, 0, 20)
	levelLabel.BackgroundTransparency = 1
	levelLabel.Font = Enum.Font.GothamBold
	levelLabel.TextSize = 17
	levelLabel.TextColor3 = Color3.new(1, 1, 1)
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	levelLabel.Text = "Level 1"
	levelLabel.Parent = companyFrame

	local xpLabel = Instance.new("TextLabel")
	xpLabel.Name = "Xp"
	xpLabel.AnchorPoint = Vector2.new(1, 0)
	xpLabel.Position = UDim2.new(1, -14, 0, 6)
	xpLabel.Size = UDim2.new(0.5, 0, 0, 20)
	xpLabel.BackgroundTransparency = 1
	xpLabel.Font = Enum.Font.GothamMedium
	xpLabel.TextSize = 14
	xpLabel.TextColor3 = Color3.fromRGB(210, 215, 210)
	xpLabel.TextXAlignment = Enum.TextXAlignment.Right
	xpLabel.Text = ""
	xpLabel.Parent = companyFrame

	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "XpBar"
	xpTrack.Position = UDim2.fromOffset(14, 32)
	xpTrack.Size = UDim2.new(1, -28, 0, 8)
	xpTrack.BackgroundColor3 = Color3.fromRGB(60, 70, 64)
	xpTrack.Parent = companyFrame
	corner(xpTrack, 4)

	local xpFill = Instance.new("Frame")
	xpFill.Name = "Fill"
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = XP_FILL_COLOR
	xpFill.Parent = xpTrack
	corner(xpFill, 4)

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
	return {
		gui = gui,
		moneyLabel = moneyLabel,
		levelLabel = levelLabel,
		xpLabel = xpLabel,
		xpFill = xpFill,
		toastList = toastList,
	}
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

Hud.XP_FILL_COLOR = XP_FILL_COLOR

-- 1234567 -> "1,234,567" (whole part of the absolute value)
function Hud.formatNumber(amount: number): string
	local digits = tostring(math.floor(math.abs(amount)))
	local formatted = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(formatted, 1, 1) == "," then
		formatted = string.sub(formatted, 2)
	end
	return formatted
end

-- 1234567 -> "$1,234,567"
function Hud.formatMoney(amount: number): string
	return (if amount < 0 then "-$" else "$") .. Hud.formatNumber(amount)
end

function Hud.formatLevel(company: Types.CompanyView): string
	return if company.isMaxLevel then `Level {company.level} (max)` else `Level {company.level}`
end

-- "120 / 250 XP", or the lifetime total once the maximum level is reached.
function Hud.formatXp(company: Types.CompanyView): string
	if company.isMaxLevel then
		return `{Hud.formatNumber(company.totalXp)} XP`
	end
	return `{Hud.formatNumber(company.xpIntoLevel)} / {Hud.formatNumber(company.xpForLevel)} XP`
end

-- How full the XP bar is, in [0, 1].
function Hud.xpFraction(company: Types.CompanyView): number
	if company.isMaxLevel or company.xpForLevel <= 0 then
		return 1
	end
	return math.clamp(company.xpIntoLevel / company.xpForLevel, 0, 1)
end

return Hud
