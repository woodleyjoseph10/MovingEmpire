--!strict
-- Builds the HUD ScreenGui (plain Instances, no UI framework). Returns handles the HUD
-- controller updates; this module holds no state.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type Hud = {
	gui: ScreenGui,
	moneyLabel: TextLabel,
	levelLabel: TextLabel,
	xpLabel: TextLabel,
	xpFill: Frame,
	-- "Next unlock" line under the XP bar.
	nextLabel: TextLabel,
	-- Current company goal.
	goalFrame: Frame,
	goalText: TextLabel,
	goalReward: TextLabel,
	goalFill: Frame,
	companyButton: TextButton,
	companyStroke: UIStroke,
	moneyPop: TextLabel,
	-- Big centre banner for level-ups.
	levelBanner: TextLabel,
	levelBannerDetail: TextLabel,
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
	companyFrame.Size = UDim2.fromOffset(220, 68)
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

	local nextLabel = Instance.new("TextLabel")
	nextLabel.Name = "NextUnlock"
	nextLabel.Position = UDim2.fromOffset(14, 44)
	nextLabel.Size = UDim2.new(1, -28, 0, 18)
	nextLabel.BackgroundTransparency = 1
	nextLabel.Font = Enum.Font.GothamMedium
	nextLabel.TextSize = 12
	nextLabel.TextScaled = false
	nextLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nextLabel.TextColor3 = Color3.fromRGB(255, 225, 140)
	nextLabel.TextXAlignment = Enum.TextXAlignment.Left
	nextLabel.Text = ""
	nextLabel.Parent = companyFrame

	-- Current goal, under the company panel.
	local goalFrame = Instance.new("Frame")
	goalFrame.Name = "Goal"
	goalFrame.AnchorPoint = Vector2.new(1, 0)
	goalFrame.Position = UDim2.new(1, -16, 0, 148)
	goalFrame.Size = UDim2.fromOffset(220, 0)
	goalFrame.AutomaticSize = Enum.AutomaticSize.Y
	goalFrame.BackgroundColor3 = Color3.fromRGB(24, 32, 28)
	goalFrame.BackgroundTransparency = 0.15
	goalFrame.Visible = false
	goalFrame.Parent = gui
	corner(goalFrame, 10)
	local goalPadding = Instance.new("UIPadding")
	goalPadding.PaddingTop = UDim.new(0, 8)
	goalPadding.PaddingBottom = UDim.new(0, 10)
	goalPadding.PaddingLeft = UDim.new(0, 14)
	goalPadding.PaddingRight = UDim.new(0, 14)
	goalPadding.Parent = goalFrame
	local goalLayout = Instance.new("UIListLayout")
	goalLayout.Padding = UDim.new(0, 4)
	goalLayout.SortOrder = Enum.SortOrder.LayoutOrder
	goalLayout.Parent = goalFrame

	local function goalLine(name: string, order: number, size: number, color: Color3, font: Enum.Font): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.LayoutOrder = order
		l.Size = UDim2.new(1, 0, 0, size + 2)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.Font = font
		l.TextSize = size
		l.TextWrapped = true
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = ""
		l.Parent = goalFrame
		return l
	end
	goalLine("Heading", 1, 12, Color3.fromRGB(180, 188, 182), Enum.Font.GothamBold).Text = "GOAL"
	local goalText = goalLine("Text", 2, 14, Color3.new(1, 1, 1), Enum.Font.GothamBold)
	local goalTrack = Instance.new("Frame")
	goalTrack.Name = "Bar"
	goalTrack.LayoutOrder = 3
	goalTrack.Size = UDim2.new(1, 0, 0, 6)
	goalTrack.BackgroundColor3 = Color3.fromRGB(60, 70, 64)
	goalTrack.Parent = goalFrame
	corner(goalTrack, 3)
	local goalFill = Instance.new("Frame")
	goalFill.Name = "Fill"
	goalFill.Size = UDim2.fromScale(0, 1)
	goalFill.BackgroundColor3 = Color3.fromRGB(120, 230, 140)
	goalFill.Parent = goalTrack
	corner(goalFill, 3)
	local goalReward = goalLine("Reward", 4, 12, Color3.fromRGB(120, 230, 140), Enum.Font.GothamMedium)

	local companyButton = Instance.new("TextButton")
	companyButton.Name = "CompanyButton"
	companyButton.AnchorPoint = Vector2.new(1, 0)
	companyButton.Position = UDim2.new(1, -248, 0, 16)
	companyButton.Size = UDim2.fromOffset(130, 48)
	companyButton.BackgroundColor3 = Color3.fromRGB(45, 95, 150)
	companyButton.Font = Enum.Font.GothamBold
	companyButton.TextSize = 16
	companyButton.TextColor3 = Color3.new(1, 1, 1)
	companyButton.Text = "Company [C]"
	companyButton.Parent = gui
	corner(companyButton, 10)

	local levelBanner = Instance.new("TextLabel")
	levelBanner.Name = "LevelBanner"
	levelBanner.AnchorPoint = Vector2.new(0.5, 0.5)
	levelBanner.Position = UDim2.fromScale(0.5, 0.24)
	levelBanner.Size = UDim2.new(0.9, 0, 0, 70)
	levelBanner.BackgroundTransparency = 1
	levelBanner.Font = Enum.Font.GothamBlack
	levelBanner.TextScaled = true
	levelBanner.TextColor3 = Color3.fromRGB(255, 225, 120)
	levelBanner.TextStrokeColor3 = Color3.fromRGB(40, 30, 0)
	levelBanner.TextStrokeTransparency = 0.2
	levelBanner.Text = ""
	levelBanner.Visible = false
	levelBanner.Parent = gui
	local bannerLimit = Instance.new("UITextSizeConstraint")
	bannerLimit.MaxTextSize = 60
	bannerLimit.Parent = levelBanner

	local levelBannerDetail = Instance.new("TextLabel")
	levelBannerDetail.Name = "LevelBannerDetail"
	levelBannerDetail.AnchorPoint = Vector2.new(0.5, 0)
	levelBannerDetail.Position = UDim2.new(0.5, 0, 0.24, 40)
	levelBannerDetail.Size = UDim2.new(0.9, 0, 0, 30)
	levelBannerDetail.BackgroundTransparency = 1
	levelBannerDetail.Font = Enum.Font.GothamBold
	levelBannerDetail.TextSize = 20
	levelBannerDetail.TextWrapped = true
	levelBannerDetail.TextColor3 = Color3.new(1, 1, 1)
	levelBannerDetail.TextStrokeTransparency = 0.3
	levelBannerDetail.Text = ""
	levelBannerDetail.Visible = false
	levelBannerDetail.Parent = gui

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

	-- "+$300" that floats up left of the level panel (the right column is full) when money comes in.
	local moneyPop = Instance.new("TextLabel")
	moneyPop.Name = "MoneyPop"
	moneyPop.AnchorPoint = Vector2.new(1, 0)
	moneyPop.Position = UDim2.new(1, -244, 0, 90)
	moneyPop.Size = UDim2.fromOffset(220, 30)
	moneyPop.BackgroundTransparency = 1
	moneyPop.Font = Enum.Font.GothamBlack
	moneyPop.TextSize = 26
	moneyPop.TextColor3 = Color3.fromRGB(120, 230, 140)
	moneyPop.TextStrokeTransparency = 0.3
	moneyPop.TextXAlignment = Enum.TextXAlignment.Right
	moneyPop.TextTransparency = 1
	moneyPop.TextStrokeColor3 = Color3.fromRGB(10, 30, 15)
	moneyPop.ZIndex = 5
	moneyPop.Text = ""
	moneyPop.Parent = gui

	-- Draws the eye to the Company button while the current goal is bought there.
	local companyStroke = Instance.new("UIStroke")
	companyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	companyStroke.Color = Color3.fromRGB(255, 225, 120)
	companyStroke.Thickness = 3
	companyStroke.Enabled = false
	companyStroke.Parent = companyButton

	Widgets.autoScale(gui)
	gui.Parent = parent
	return {
		gui = gui,
		moneyLabel = moneyLabel,
		levelLabel = levelLabel,
		xpLabel = xpLabel,
		xpFill = xpFill,
		nextLabel = nextLabel,
		goalFrame = goalFrame,
		goalText = goalText,
		goalReward = goalReward,
		goalFill = goalFill,
		companyButton = companyButton,
		companyStroke = companyStroke,
		moneyPop = moneyPop,
		levelBanner = levelBanner,
		levelBannerDetail = levelBannerDetail,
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
