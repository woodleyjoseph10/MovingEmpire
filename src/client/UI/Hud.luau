--!strict
-- Builds the HUD ScreenGui (plain Instances, no UI framework). Returns handles the HUD
-- controller updates; this module holds no state. Look: docs/STYLE_GUIDE.md.
--
-- Top-right column: cash, company card (level badge, name, XP), current goal. The Company
-- button sits left of the cash. Toasts drop in at the top centre; level-ups take the centre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type Hud = {
	gui: ScreenGui,
	moneyLabel: TextLabel,
	companyNameLabel: TextLabel,
	levelBadge: TextLabel,
	levelLabel: TextLabel,
	xpLabel: TextLabel,
	xpFill: Frame,
	-- "Next unlock" line under the XP bar (hidden when nothing is left to unlock).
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

local COLORS = Widgets.COLORS
local FONTS = Widgets.FONTS
local XP_FILL_COLOR = COLORS.gold
local COLUMN_WIDTH = 260

local Hud = {
	-- "+$300" rises from START to END, left of the company card.
	MONEY_POP_START = UDim2.new(1, -(COLUMN_WIDTH + 28), 0, 96),
	MONEY_POP_END = UDim2.new(1, -(COLUMN_WIDTH + 28), 0, 78),
}

local function text(
	parent: Instance,
	name: string,
	font: Font,
	size: number,
	color: Color3,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Text = ""
	l.Parent = parent
	return l
end

local function card(stack: Frame, name: string, order: number, height: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.Size = UDim2.new(1, 0, 0, height)
	f.Parent = stack
	Widgets.panel(f)
	return f
end

function Hud.create(parent: Instance): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local stack = Instance.new("Frame")
	stack.Name = "Stats"
	stack.AnchorPoint = Vector2.new(1, 0)
	stack.Position = UDim2.new(1, -16, 0, 16)
	stack.Size = UDim2.fromOffset(COLUMN_WIDTH, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui
	Widgets.list(stack, 10)

	-- Cash.
	local moneyFrame = card(stack, "Money", 1, 52)
	Widgets.padding(moneyFrame, 0, 14)
	local cashIcon = text(moneyFrame, "Icon", FONTS.display, 26, COLORS.money)
	cashIcon.Size = UDim2.new(0, 34, 1, 0)
	cashIcon.Text = "💵"
	local moneyLabel = text(moneyFrame, "Amount", FONTS.display, 30, COLORS.money, Enum.TextXAlignment.Right)
	moneyLabel.Position = UDim2.fromOffset(36, 0)
	moneyLabel.Size = UDim2.new(1, -36, 1, 0)
	moneyLabel.TextScaled = true
	moneyLabel.Text = "Loading…"
	local sizeLimit = Instance.new("UITextSizeConstraint")
	sizeLimit.MaxTextSize = 30
	sizeLimit.Parent = moneyLabel
	Widgets.stroke(moneyLabel, Color3.fromRGB(10, 40, 20), 1.5, 0.3).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual

	-- Company card: level badge, company name, XP bar, next unlock (it shrinks when that is hidden).
	local companyFrame = card(stack, "Company", 2, 0)
	companyFrame.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(companyFrame, 0, 0).PaddingBottom = UDim.new(0, 10)
	local badge =
		text(companyFrame, "LevelBadge", FONTS.display, 22, Color3.fromRGB(60, 36, 0), Enum.TextXAlignment.Center)
	badge.Position = UDim2.fromOffset(12, 12)
	badge.Size = UDim2.fromOffset(44, 44)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = COLORS.gold
	badge.Text = "1"
	Widgets.corner(badge, 22)
	Widgets.stroke(badge, Color3.fromRGB(150, 95, 0), 2)
	Widgets.shade(badge, 0.25)

	local companyNameLabel = text(companyFrame, "CompanyName", FONTS.display, 17, COLORS.text)
	companyNameLabel.Position = UDim2.fromOffset(66, 10)
	companyNameLabel.Size = UDim2.new(1, -78, 0, 22)
	companyNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	companyNameLabel.Text = "Moving Empire"

	local levelLabel = text(companyFrame, "Level", FONTS.bold, 13, COLORS.gold)
	levelLabel.Position = UDim2.fromOffset(66, 32)
	levelLabel.Size = UDim2.new(0.5, -40, 0, 16)
	levelLabel.Text = "Level 1"

	local xpLabel = text(companyFrame, "Xp", FONTS.bold, 12, COLORS.muted, Enum.TextXAlignment.Right)
	xpLabel.AnchorPoint = Vector2.new(1, 0)
	xpLabel.Position = UDim2.new(1, -12, 0, 32)
	xpLabel.Size = UDim2.new(0.5, 0, 0, 16)

	local xpTrack, xpFill = Widgets.bar(companyFrame, 10, XP_FILL_COLOR)
	xpTrack.Name = "XpBar"
	xpTrack.Position = UDim2.fromOffset(66, 50)
	xpTrack.Size = UDim2.new(1, -78, 0, 10)

	local nextLabel = text(companyFrame, "NextUnlock", FONTS.body, 12, COLORS.muted)
	nextLabel.Position = UDim2.fromOffset(12, 66)
	nextLabel.Size = UDim2.new(1, -24, 0, 16)
	nextLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- Current goal.
	local goalFrame = card(stack, "Goal", 3, 0)
	goalFrame.AutomaticSize = Enum.AutomaticSize.Y
	goalFrame.Visible = false
	Widgets.padding(goalFrame, 10, 12)
	Widgets.list(goalFrame, 5)
	-- Heading and reward share one line.
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.LayoutOrder = 1
	head.Size = UDim2.new(1, 0, 0, 16)
	head.BackgroundTransparency = 1
	head.Parent = goalFrame
	Widgets.label(head, "🎯  GOAL", 12, true, COLORS.accent).Name = "Heading"
	local goalReward = Widgets.label(head, "", 12, true, COLORS.money)
	goalReward.Name = "Reward"
	goalReward.TextXAlignment = Enum.TextXAlignment.Right
	local goalText = Widgets.label(goalFrame, "", 14, true)
	goalText.Name = "Text"
	goalText.LayoutOrder = 2
	local _, goalFill = Widgets.bar(goalFrame, 8, COLORS.money, 3)

	-- Company menu button, left of the cash.
	local companyButton = Widgets.button(gui, "🏢  Company", COLORS.action, 150, 52)
	companyButton.Name = "CompanyButton"
	companyButton.AnchorPoint = Vector2.new(1, 0)
	companyButton.Position = UDim2.new(1, -(COLUMN_WIDTH + 28), 0, 16)
	companyButton.TextSize = 18

	-- Draws the eye to the Company button while the current goal is bought there.
	local companyStroke = Instance.new("UIStroke")
	companyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	companyStroke.Color = COLORS.gold
	companyStroke.Thickness = 4
	companyStroke.Enabled = false
	companyStroke.Parent = companyButton

	-- Level-up banner (centre).
	local levelBanner = text(gui, "LevelBanner", FONTS.display, 60, COLORS.gold, Enum.TextXAlignment.Center)
	levelBanner.AnchorPoint = Vector2.new(0.5, 0.5)
	levelBanner.Position = UDim2.fromScale(0.5, 0.24)
	levelBanner.Size = UDim2.new(0.9, 0, 0, 70)
	levelBanner.TextScaled = true
	levelBanner.TextStrokeColor3 = Color3.fromRGB(70, 35, 0)
	levelBanner.TextStrokeTransparency = 0
	levelBanner.Visible = false
	local bannerLimit = Instance.new("UITextSizeConstraint")
	bannerLimit.MaxTextSize = 64
	bannerLimit.Parent = levelBanner
	local bannerGradient = Instance.new("UIGradient")
	bannerGradient.Rotation = 90
	bannerGradient.Color = ColorSequence.new(Color3.fromRGB(255, 245, 170), Color3.fromRGB(255, 170, 40))
	bannerGradient.Parent = levelBanner

	local levelBannerDetail = text(gui, "LevelBannerDetail", FONTS.heavy, 20, COLORS.text, Enum.TextXAlignment.Center)
	levelBannerDetail.AnchorPoint = Vector2.new(0.5, 0)
	levelBannerDetail.Position = UDim2.new(0.5, 0, 0.24, 42)
	levelBannerDetail.Size = UDim2.new(0.9, 0, 0, 30)
	levelBannerDetail.TextWrapped = true
	levelBannerDetail.TextStrokeTransparency = 0.3
	levelBannerDetail.Visible = false

	-- Toasts.
	local toastList = Instance.new("Frame")
	toastList.Name = "Toasts"
	toastList.AnchorPoint = Vector2.new(0.5, 0)
	toastList.Position = UDim2.new(0.5, 0, 0, 16)
	toastList.Size = UDim2.fromOffset(440, 300)
	toastList.BackgroundTransparency = 1
	toastList.Parent = gui
	local layout = Widgets.list(toastList, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- "+$300" that floats up left of the company card when money comes in.
	local moneyPop = text(gui, "MoneyPop", FONTS.display, 28, COLORS.money, Enum.TextXAlignment.Right)
	moneyPop.AnchorPoint = Vector2.new(1, 0)
	moneyPop.Position = Hud.MONEY_POP_START
	moneyPop.Size = UDim2.fromOffset(220, 30)
	moneyPop.TextStrokeTransparency = 0.2
	moneyPop.TextStrokeColor3 = Color3.fromRGB(10, 40, 20)
	moneyPop.TextTransparency = 1
	moneyPop.ZIndex = 5

	Widgets.autoScale(gui)
	gui.Parent = parent
	return {
		gui = gui,
		moneyLabel = moneyLabel,
		companyNameLabel = companyNameLabel,
		levelBadge = badge,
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

local TOAST_STYLE = {
	Info = { color = COLORS.action, icon = "ℹ️" },
	Success = { color = COLORS.money, icon = "✅" },
	Error = { color = COLORS.danger, icon = "⚠️" },
}

function Hud.createToast(hud: Hud, kind: "Info" | "Success" | "Error", message: string, order: number): Frame
	local style = TOAST_STYLE[kind]
	local toast = Instance.new("Frame")
	toast.Name = "Toast"
	toast.LayoutOrder = order
	toast.Size = UDim2.fromOffset(440, 0)
	toast.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.panel(toast, 10)
	local accentBar = Instance.new("Frame")
	accentBar.Name = "Accent"
	accentBar.Size = UDim2.new(0, 5, 1, 0)
	accentBar.BackgroundColor3 = style.color
	accentBar.Parent = toast
	Widgets.corner(accentBar, 3)

	local icon = text(toast, "Icon", FONTS.display, 18, COLORS.text, Enum.TextXAlignment.Center)
	icon.Position = UDim2.fromOffset(10, 0)
	icon.Size = UDim2.new(0, 26, 1, 0)
	icon.Text = style.icon

	local label = text(toast, "Text", FONTS.bold, 16, COLORS.text)
	label.Position = UDim2.fromOffset(40, 0)
	label.Size = UDim2.new(1, -52, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextWrapped = true
	label.Text = message
	Widgets.padding(label, 9, 0)

	toast.Parent = hud.toastList
	-- Drop in: slide down a little while fading in.
	local scale = Instance.new("UIScale")
	scale.Scale = 0.9
	scale.Parent = toast
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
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
