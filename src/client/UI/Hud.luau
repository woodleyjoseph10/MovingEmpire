--!strict
-- Builds the main screen (plain Instances, no UI framework). Returns handles the HUD controller updates; this module
-- holds no state. Look: docs/STYLE_GUIDE.md, measures: docs/ui/.
--
-- Menu boxes on the left, Jobs and Base on top, money and level bottom left, goal on the right. Touch screens: money and
-- level top right, the boxes in two rows under Roblox's top bar. Roblox's thumbstick takes the left 40% of the lower two
-- thirds of the screen, so nothing to press may reach far into that. Toasts drop in under the top buttons; level-ups take the centre.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type TileName = "Shop" | "Company" | "Trucks" | "Crew" | "Goals" | "Settings"

export type Hud = {
	gui: ScreenGui,
	tiles: { [TileName]: TextButton },
	jobsButton: TextButton,
	baseButton: TextButton,
	-- "!" on Jobs while there is no job, and on Company while the goal is bought there.
	jobsBadge: TextLabel,
	companyBadge: TextLabel,
	crewBadge: TextLabel,
	-- The daily roll: "Roll!" or the time until the next one.
	rollButton: TextButton,
	rollLabel: TextLabel,
	rollBadge: TextLabel,
	moneyLabel: TextLabel,
	-- Next to the money: opens the shop's cash page.
	moreMoneyButton: TextButton,
	levelBadge: TextLabel,
	xpLabel: TextLabel,
	xpFill: Frame,
	-- Share of the level that is done, at once or driving there.
	setXp: (share: number, drive: boolean?) -> (),
	-- Current company goal.
	goalFrame: Frame,
	goalText: TextLabel,
	goalReward: TextLabel,
	setGoal: (share: number, drive: boolean?) -> (),
	goalCount: TextLabel,
	moneyPop: TextLabel,
	-- Where "+$300" starts to rise, beside the money.
	moneyPopStart: UDim2,
	-- Big centre banner for level-ups.
	toastList: Frame,
}

local COLORS = Widgets.COLORS
local FONTS = Widgets.FONTS
local XP_FILL_COLOR = COLORS.gold

local TILES: { { name: TileName, icon: string, color: Color3 } } = {
	{ name = "Shop", icon = "shop", color = COLORS.accent },
	{ name = "Company", icon = "office", color = COLORS.action },
	{ name = "Trucks", icon = "truck", color = COLORS.cyan },
	{ name = "Crew", icon = "cap", color = COLORS.purple },
	{ name = "Goals", icon = "trophy", color = COLORS.positive },
	{ name = "Settings", icon = "gear", color = COLORS.disabled },
}

local Hud = {}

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

local function row(parent: Instance, name: string, order: number, spacing: number): (Frame, UIListLayout)
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.AutomaticSize = Enum.AutomaticSize.X
	f.BackgroundTransparency = 1
	f.Parent = parent
	return f, Widgets.list(f, spacing, true)
end

-- Touch screens keep the lower left corner free for the thumbstick.
function Hud.isTouchLayout(compact: boolean): boolean
	return compact or UserInputService.TouchEnabled
end

-- The free place on the right side: the goal, or the job card while a job runs. Position and width.
function Hud.sideSpot(compact: boolean): (UDim2, number)
	if compact then
		return UDim2.new(1, -8, 0, 92), 204
	elseif Hud.isTouchLayout(compact) then
		return UDim2.new(1, -16, 0, 132), 290
	end
	-- Below Roblox's player list.
	return UDim2.new(1, -16, 0.34, 0), 290
end

-- A screen for things that are always visible. On phones it also uses the empty part of Roblox's top bar.
function Hud.screen(name: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	Widgets.autoScale(gui)
	return gui
end

function Hud.create(parent: Instance): Hud
	local gui = Hud.screen("Hud")

	-- Menu tiles.
	local tileGrid = Instance.new("Frame")
	tileGrid.Name = "Tiles"
	tileGrid.AutomaticSize = Enum.AutomaticSize.XY
	tileGrid.BackgroundTransparency = 1
	tileGrid.Parent = gui
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = tileGrid
	local tiles: { [TileName]: TextButton } = {}
	for index, tile in TILES do
		local button = Widgets.tile(tileGrid, tile.icon, tile.name, tile.color)
		button.LayoutOrder = index
		tiles[tile.name] = button
	end
	local companyBadge = Widgets.badge(tiles.Company, "!")
	companyBadge.Visible = false
	local crewBadge = Widgets.badge(tiles.Crew, "!")
	crewBadge.Visible = false

	-- The daily roll: a wide box under the others, on touch screens the last one of the second row.
	local rollButton = Widgets.tile(gui, nil, "Dice", COLORS.disabled)
	rollButton.Name = "Roll"
	local rollLabel = rollButton:FindFirstChild("Label") :: TextLabel
	local rollBadge = Widgets.badge(rollButton, "!")
	rollBadge.Visible = false
	local dice = Widgets.dice(rollButton)

	-- Jobs and Base.
	local top = row(gui, "Top", 1, 12)
	local jobsButton = Widgets.button(top, "", COLORS.accept)
	jobsButton.Name = "Jobs"
	jobsButton.LayoutOrder = 1
	local jobsLabel = Widgets.iconText(jobsButton, "clipboard", "Jobs", 40, 26)
	local baseButton = Widgets.button(top, "", COLORS.action)
	baseButton.Name = "Base"
	baseButton.LayoutOrder = 2
	local baseLabel = Widgets.iconText(baseButton, "garage", "Base", 40, 26)
	local jobsBadge = Widgets.badge(jobsButton, "!")
	jobsBadge.Visible = false

	-- Money, then level and XP.
	local stats = Instance.new("Frame")
	stats.Name = "Stats"
	stats.BackgroundTransparency = 1
	stats.Parent = gui
	local statsLayout = Widgets.list(stats, 8)
	local moneyRow, moneyLayout = row(stats, "Money", 1, 6)
	local moneyIcon = Widgets.icon(moneyRow, "money", 56)
	moneyIcon.LayoutOrder = 1
	local moneyLabel = Widgets.inline(moneyRow, "Loading…", 40, COLORS.money)
	moneyLabel.Name = "Amount"
	Widgets.loud(moneyLabel)
	local moneyEdge = moneyLabel:FindFirstChildOfClass("UIStroke") :: UIStroke
	moneyLabel.LayoutOrder = 2
	local moreMoneyButton = Widgets.button(moneyRow, "+", COLORS.accept, 42, 42)
	moreMoneyButton.Name = "MoreMoney"
	moreMoneyButton.LayoutOrder = 3
	moreMoneyButton.TextSize = 32
	moreMoneyButton.Visible = false

	local levelRow = Instance.new("Frame")
	levelRow.Name = "Level"
	levelRow.LayoutOrder = 2
	levelRow.BackgroundTransparency = 1
	levelRow.Parent = stats
	-- The way to the next level is a road.
	local xpTrack, setXp = Widgets.road(levelRow, 28)
	local xpFill = xpTrack:FindFirstChild("Fill") :: Frame
	xpTrack.AnchorPoint = Vector2.new(0, 0.5)
	local xpLabel = Widgets.title(levelRow, "", 17)
	xpLabel.Name = "Xp"
	xpLabel.ZIndex = 4
	xpLabel.TextXAlignment = Enum.TextXAlignment.Right
	local badge = text(levelRow, "LevelBadge", FONTS.display, 28, COLORS.text, Enum.TextXAlignment.Center)
	badge.Text = "1"
	badge.ZIndex = 5
	Widgets.face(badge, COLORS.gold, 9)
	Widgets.outlined(badge)

	-- Current goal.
	local goalFrame, goalCard = Widgets.tagCard(gui, "Goal", "GOAL")
	goalFrame.AnchorPoint = Vector2.new(1, 0)
	goalFrame.Visible = false
	local goalPadding = Widgets.padding(goalCard, 14, 12)
	goalPadding.PaddingTop = UDim.new(0, 18)
	local goalText = Widgets.heading(goalCard, "", 18)
	goalText.Name = "Text"
	goalText.LayoutOrder = 1
	local goalReward = Widgets.heading(goalCard, "", 18, COLORS.inkMoney)
	goalReward.Name = "Reward"
	goalReward.LayoutOrder = 2
	local goalCount = Widgets.heading(goalReward, "", 15, COLORS.inkSoft)
	goalCount.Name = "Count"
	goalCount.AutomaticSize = Enum.AutomaticSize.None
	goalCount.Size = UDim2.fromScale(1, 1)
	goalCount.TextXAlignment = Enum.TextXAlignment.Right
	local goalTrack, setGoal = Widgets.road(goalCard, 18, 3)

	-- Toasts have a screen above the windows: most toasts answer a click in one.
	local toastGui = Hud.screen("Toasts")
	toastGui.DisplayOrder = 5
	toastGui.Parent = parent

	-- Toasts.
	local toastList = Instance.new("Frame")
	toastList.Name = "List"
	toastList.BackgroundTransparency = 1
	toastList.Parent = toastGui
	local layout = Widgets.list(toastList, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center

	-- "+$300" that floats up beside the money when money comes in.
	local moneyPop = text(gui, "MoneyPop", FONTS.loud, 30, COLORS.money)
	Widgets.loud(moneyPop)
	moneyPop.Size = UDim2.fromOffset(220, 30)
	moneyPop.TextStrokeTransparency = 0.2
	moneyPop.TextStrokeColor3 = COLORS.outline
	moneyPop.TextTransparency = 1
	moneyPop.ZIndex = 5

	gui.Parent = parent
	local hud: Hud = {
		gui = gui,
		tiles = tiles,
		jobsButton = jobsButton,
		baseButton = baseButton,
		jobsBadge = jobsBadge,
		companyBadge = companyBadge,
		crewBadge = crewBadge,
		rollButton = rollButton,
		rollLabel = rollLabel,
		rollBadge = rollBadge,
		moneyLabel = moneyLabel,
		moreMoneyButton = moreMoneyButton,
		levelBadge = badge,
		xpLabel = xpLabel,
		xpFill = xpFill,
		setXp = setXp,
		goalFrame = goalFrame,
		goalText = goalText,
		goalReward = goalReward,
		setGoal = setGoal,
		goalCount = goalCount,
		moneyPop = moneyPop,
		moneyPopStart = UDim2.new(),
		toastList = toastList,
	}
	Widgets.onLayout(function(compact: boolean)
		local touch = Hud.isTouchLayout(compact)
		local sidePosition, sideWidth = Hud.sideSpot(compact)
		local edge = if compact then 8 else 16

		-- Two columns beside the game. Touch: two rows under Roblox's own buttons, above the thumb.
		local tileSize = if compact
			then Vector2.new(56, 44)
			elseif touch then Vector2.new(88, 80)
			else Vector2.new(92, 92)
		local gap = if compact then 6 else 14
		grid.CellSize = UDim2.fromOffset(tileSize.X, tileSize.Y)
		grid.CellPadding = UDim2.fromOffset(gap, gap)
		grid.FillDirectionMaxCells = if touch then 4 else 2
		tileGrid.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		tileGrid.Position = if touch
			then UDim2.fromOffset(edge + 2, if compact then 58 else 76)
			else UDim2.new(0, 18, 0.47, 0)
		local bandHeight, word = if compact then 17 else 26, if compact then 12 else 17
		for _, tile in tiles do
			Widgets.setTileLabel(tile, bandHeight, word)
		end
		Widgets.setTileLabel(rollButton, bandHeight, word)

		rollButton.Position = tileGrid.Position
			+ (
				if touch
					then UDim2.fromOffset(2 * (tileSize.X + gap), tileSize.Y + gap)
					else UDim2.fromOffset(0, 1.5 * tileSize.Y + 2 * gap)
			)
		rollButton.Size = if touch
			then UDim2.fromOffset(tileSize.X, tileSize.Y)
			else UDim2.fromOffset(2 * tileSize.X + gap, 0.9 * tileSize.Y)
		dice.AnchorPoint = Vector2.new(0.5, 0)
		dice.Position = UDim2.new(0.5, 0, 0, if compact then 0 else 4)
		dice.Size = UDim2.new(1, 0, 1, if compact then -bandHeight else -bandHeight - 6)

		-- Phones: beside the money, clear of Roblox's own buttons on the left.
		top.AnchorPoint = Vector2.new(if compact then 1 else 0.5, 0)
		top.Position = if compact then UDim2.new(1, -(sideWidth + edge + 10), 0, 6) else UDim2.new(0.5, 0, 0, 12)
		top.Size = UDim2.fromOffset(0, if compact then 44 else 56)
		local buttonSize = if compact then UDim2.fromOffset(102, 42) else UDim2.fromOffset(150, 56)
		jobsButton.Size, baseButton.Size = buttonSize, buttonSize
		for _, button in { jobsButton, baseButton } do
			local icon = button:FindFirstChild("Icon", true)
			if icon and icon:IsA("GuiObject") then
				icon.Size = if compact then UDim2.fromOffset(32, 32) else UDim2.fromOffset(44, 44)
			end
		end
		jobsLabel.TextSize, baseLabel.TextSize = if compact then 19 else 27, if compact then 19 else 27

		local statsWidth = if touch then sideWidth else 360
		local corner = Vector2.new(if touch then 1 else 0, if touch then 0 else 1)
		stats.AnchorPoint = corner
		stats.Position = if touch then UDim2.new(1, -edge, 0, if compact then 4 else 12) else UDim2.new(0, 18, 1, -18)
		stats.Size = UDim2.fromOffset(statsWidth, if compact then 82 else 114)
		statsLayout.Padding = UDim.new(0, if compact then 4 else 8)
		moneyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		statsLayout.HorizontalAlignment = if touch
			then Enum.HorizontalAlignment.Right
			else Enum.HorizontalAlignment.Left
		moneyRow.Size = UDim2.fromOffset(0, if compact then 42 else 54)
		moneyIcon.Size = if compact then UDim2.fromOffset(38, 38) else UDim2.fromOffset(58, 58)
		moneyLabel.TextSize = if compact then 26 elseif touch then 34 else 42
		moneyEdge.Thickness = if compact then 2 else 3

		local levelHeight = if compact then 34 else 50
		levelRow.Size = UDim2.new(1, 0, 0, levelHeight)
		badge.Size = UDim2.fromOffset(levelHeight, levelHeight)
		badge.TextSize = if compact then 20 else 30
		xpTrack.Position = UDim2.new(0, levelHeight - 6, 0.5, 0)
		xpTrack.Size = UDim2.new(1, 6 - levelHeight, 0, if compact then 22 else 30)
		xpLabel.Position = UDim2.fromOffset(levelHeight, 0)
		xpLabel.Size = UDim2.new(1, -levelHeight - 10, 1, 0)
		xpLabel.TextSize = if compact then 13 else 17

		goalFrame.Position = sidePosition
		goalFrame.Size = UDim2.fromOffset(sideWidth, 0)
		goalTrack.Size = UDim2.new(1, 0, 0, if compact then 12 else 18)
		Widgets.setTextSize(goalText, if compact then 14 else 19)
		Widgets.setTextSize(goalReward, if compact then 14 else 19)
		goalCount.TextSize = if compact then 12 else 16

		-- Under the top buttons; on phones between the tiles and the column on the right.
		toastList.AnchorPoint = Vector2.new(if compact then 1 else 0.5, 0)
		toastList.Position = if compact then UDim2.new(1, -(sideWidth + edge + 10), 0, 62) else UDim2.new(0.5, 0, 0, 90)
		toastList.Size = UDim2.fromOffset(if compact then 260 else 440, 300)
		moneyPop.AnchorPoint = corner
		moneyPop.TextXAlignment = if touch then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
		hud.moneyPopStart = if touch
			then UDim2.new(1, -(sideWidth + edge + 12), 0, if compact then 98 else 92)
			else UDim2.new(0, 90, 1, -136)
	end)
	return hud
end

local TOAST_STYLE = {
	Info = { color = COLORS.action, icon = "ℹ️" },
	Success = { color = COLORS.accept, icon = "✅" },
	Error = { color = COLORS.danger, icon = "⚠️" },
}

function Hud.createToast(hud: Hud, kind: "Info" | "Success" | "Error", message: string, order: number): GuiObject
	local style = TOAST_STYLE[kind]
	local toast = Instance.new("ImageLabel")
	toast.Name = "Toast"
	toast.LayoutOrder = order
	toast.Size = UDim2.fromScale(1, 0)
	toast.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.panel(toast, 10)
	local accentBar = Instance.new("Frame")
	accentBar.Name = "Accent"
	accentBar.Size = UDim2.new(0, 7, 1, 0)
	accentBar.BackgroundColor3 = style.color
	accentBar.Parent = toast
	Widgets.corner(accentBar, 4)

	local icon = text(toast, "Icon", FONTS.display, 18, COLORS.text, Enum.TextXAlignment.Center)
	icon.Position = UDim2.fromOffset(10, 0)
	icon.Size = UDim2.new(0, 26, 1, 0)
	icon.Text = style.icon

	local label = text(toast, "Text", FONTS.bold, 16, COLORS.ink)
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
