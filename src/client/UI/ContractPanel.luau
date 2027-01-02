--!strict
-- Everything about jobs on screen: the job card on the right while a job runs (what to do now, progress), the Job
-- Board window (offers, or the details of the running job with Tow and Abandon) and the Put down button.
-- Holds no state beyond the last board it drew. Look: docs/STYLE_GUIDE.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Hud = require(script.Parent.Hud)
local Language = require(script.Parent.Language)
local SpecialOrder = require(ReplicatedStorage.Shared.Logic.SpecialOrder)
local SpecialOrders = require(ReplicatedStorage.Shared.Config.SpecialOrders)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)
local Window = require(script.Parent.Window)

export type ContractPanel = {
	gui: ScreenGui,
	-- Job card. Its tape says "JOB", or "STEP 2 OF 5" during the first one.
	card: Frame,
	tag: TextLabel,
	objective: TextLabel,
	-- How-to line for the current step (first job only).
	hint: TextLabel,
	-- The clock or the hearts of a special order.
	special: TextLabel,
	progress: TextLabel,
	setProgress: (share: number, drive: boolean?) -> (),
	dropButton: TextButton,
	banner: TextLabel,
	window: Window.Window,
	-- The window without a job: the offers.
	board: ScrollingFrame,
	boardSignature: string,
	-- The window during a job.
	detail: ScrollingFrame,
	jobTitle: TextLabel,
	checklist: TextLabel,
	reward: TextLabel,
	towText: TextLabel,
	towButton: TextButton,
	-- Opens the shop at the tow; only while there is nothing left to tow with.
	getTowButton: TextButton,
	abandonButton: TextButton,
}

local COLORS = Widgets.COLORS
local FONTS = Widgets.FONTS

local ContractPanel = {}

local function iconOf(furnitureId: string): string
	local definition = Furniture.get(furnitureId)
	return if definition then definition.icon else "📦"
end

local TIER_COLORS: { [string]: Color3 } = {
	Residential = Color3.fromRGB(90, 200, 120),
	Professional = Color3.fromRGB(70, 150, 255),
	Commercial = Color3.fromRGB(255, 140, 30),
	Premium = Color3.fromRGB(200, 120, 255),
}

-- Difficulty 1..5 from the cargo: more (and heavier) pieces are harder, fragile items add one.
function ContractPanel.difficulty(templateId: string, version: number?): number
	local template = Contracts.version(templateId, version or 1)
	if template == nil then
		return 1
	end
	local items, fragile = 0, false
	for _, item in template.items do
		local definition = Furniture.get(item.furnitureId)
		items += item.count * (if definition then definition.payWeight else 1)
		fragile = fragile or item.furnitureId == "FragileBox"
	end
	local stars = if items <= 3 then 1 elseif items <= 11 then 2 elseif items <= 20 then 3 else 4
	return math.min(stars + (if fragile then 1 else 0), 5)
end

-- "🛋️ ×1  📦 ×4" for the job's cargo.
function ContractPanel.cargoText(templateId: string, version: number?): string
	local template = Contracts.version(templateId, version or 1)
	if template == nil then
		return ""
	end
	local parts: { string } = {}
	for _, item in template.items do
		table.insert(parts, `{iconOf(item.furnitureId)} ×{item.count}`)
	end
	return table.concat(parts, "  ")
end

-- The active job's furniture types, icons as on the job board: "🛋️ ✅    📦 2/4".
-- Counts are loaded (before the drive) or delivered (while unloading).
function ContractPanel.checklistText(view: Types.ContractView): string
	local unloading = view.state == "Unloading" or view.state == "Completed"
	local parts: { string } = {}
	for _, line in view.cargo do
		local done = if unloading then line.delivered else line.loaded + line.delivered
		local count = if done >= line.total then "✅" else `{done}/{line.total}`
		-- A no-break space keeps an icon and its count on one line.
		table.insert(parts, `{iconOf(line.furnitureId)}\u{A0}{count}`)
	end
	return table.concat(parts, "    ")
end

-- "$1,299 · 80 XP", saying so when crew wages were already taken off.
function ContractPanel.rewardText(view: Types.ContractView): string
	local wages = if view.wages > 0 then ` ({Language.text(`after {Widgets.money(view.wages)} wages`)})` else ""
	return `{Widgets.money(view.payout)} · {view.xp} XP{wages}\n{ContractPanel.stars(view.stars)}`
end

function ContractPanel.stars(count: number): string
	return string.rep("★", count) .. string.rep("☆", 5 - count)
end

local function label(name: string, parent: Instance, order: number, size: number, font: Font): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.LayoutOrder = order
	text.Size = UDim2.new(1, 0, 0, size + 4)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.FontFace = font
	text.TextSize = size
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = COLORS.ink
	text.Text = ""
	text.Parent = parent
	return text
end

function ContractPanel.create(parent: Instance): ContractPanel
	local gui = Hud.screen("ContractPanel")

	local card, body, tag = Widgets.tagCard(gui, "Job", "JOB")
	card.AnchorPoint = Vector2.new(1, 0)
	card.Visible = false
	Widgets.padding(body, 12, 12).PaddingTop = UDim.new(0, 18)
	local objective = label("Objective", body, 1, 18, FONTS.display)
	local hint = label("Hint", body, 2, 14, FONTS.bold)
	hint.TextColor3 = COLORS.inkGold
	hint.Visible = false
	local special = label("Special", body, 3, 15, FONTS.heavy)
	special.Visible = false
	local progress = label("Progress", body, 4, 14, FONTS.bold)
	progress.TextColor3 = COLORS.inkSoft
	local road, setProgress = Widgets.road(body, 16, 5)

	-- Put down sits bottom-centre, or beside the jump button on phones.
	local dropButton = Widgets.button(gui, "Put down  [G]", COLORS.accent, 220, 54)
	dropButton.Name = "Drop"
	dropButton.TextSize = 22
	dropButton.Visible = false

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.34)
	-- On phones this is the room between the menu and the job card. A text that is longer in another language gets smaller.
	banner.Size = UDim2.fromOffset(680, 80)
	banner.BackgroundTransparency = 1
	banner.TextScaled = true
	banner.TextSize = 52 -- Widgets.loud reads it
	local largest = Instance.new("UITextSizeConstraint")
	largest.Parent = banner
	Widgets.loud(banner)
	banner.TextColor3 = COLORS.money
	banner.TextStrokeTransparency = 0
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = COLORS.outline
	banner.Text = ""
	banner.Parent = gui
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	Widgets.onLayout(function(compact: boolean)
		local position, width = Hud.sideSpot(compact)
		card.Position = position
		card.Size = UDim2.fromOffset(width, 0)
		Widgets.setTextSize(objective, if compact then 15 else 19)
		Widgets.setTextSize(hint, if compact then 12 else 15)
		Widgets.setTextSize(special, if compact then 13 else 16)
		Widgets.setTextSize(progress, if compact then 12 else 15)
		bannerScale.Scale = if compact then 0.6 else 1
		largest.MaxTextSize = math.round(52 * bannerScale.Scale) -- a UIScale leaves this number alone
		road.Size = UDim2.new(1, 0, 0, if compact then 12 else 16)
		local touch = Hud.isTouchLayout(compact)
		dropButton.AnchorPoint = Vector2.new(if touch then 1 else 0.5, 1)
		if touch then
			-- Left of Roblox's jump button, at the height of its middle. That one is 70 px wide, 25 from the side and 20
			-- from the bottom, on screens up to 500 px high; on others 120 px, 50 and 90.
			local camera = workspace.CurrentCamera
			local short = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 0
			dropButton.Position = if short <= 500 then UDim2.new(1, -110, 1, -28) else UDim2.new(1, -190, 1, -123)
			dropButton.Size = UDim2.fromOffset(150, 54)
		else
			dropButton.Position = UDim2.new(0.5, 0, 1, -110)
			dropButton.Size = UDim2.fromOffset(220, 54)
		end
	end)

	local window = Window.create(parent, "Jobs", "Job Board", "clipboard")
	local board = Widgets.scroll(window.body, UDim2.fromScale(1, 1))
	board.Name = "Board"

	local detail = Widgets.scroll(window.body, UDim2.fromScale(1, 1))
	detail.Name = "Detail"
	detail.Visible = false
	local both = Widgets.columns(detail, 1)
	local job = Widgets.card(both, 1)
	job.Size = Widgets.share(2)
	local jobTitle = Widgets.heading(job, "", 24)
	jobTitle.LayoutOrder = 1
	local checklist = label("Checklist", job, 2, 20, FONTS.heavy)
	local reward = label("Reward", job, 3, 18, FONTS.heavy)
	reward.TextColor3 = COLORS.inkMoney
	local help = Widgets.card(both, 2)
	help.Size = Widgets.share(2)
	Widgets.heading(help, "Truck stuck?", 20).LayoutOrder = 1
	local towText = label("TowText", help, 2, 15, FONTS.bold)
	towText.TextColor3 = COLORS.inkSoft
	local towRow = Instance.new("Frame")
	towRow.LayoutOrder = 3
	towRow.Size = UDim2.new(1, 0, 0, 48)
	towRow.BackgroundTransparency = 1
	towRow.Parent = help
	Widgets.list(towRow, 8, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
	local towButton = Widgets.button(towRow, "Tow to base", COLORS.action, 150, 44)
	towButton.Name = "Tow"
	towButton.LayoutOrder = 1
	towButton.TextSize = 18
	local getTowButton = Widgets.button(towRow, "Get a tow", COLORS.accept, 100, 44)
	getTowButton.Name = "GetTow"
	getTowButton.LayoutOrder = 2
	getTowButton.TextSize = 18
	getTowButton.Visible = false
	local abandonButton = Widgets.button(detail, "Abandon job", COLORS.danger, 220, 44)
	abandonButton.Name = "Abandon"
	abandonButton.LayoutOrder = 3
	abandonButton.TextSize = 18

	gui.Parent = parent
	return {
		gui = gui,
		card = card,
		tag = tag,
		objective = objective,
		hint = hint,
		special = special,
		progress = progress,
		setProgress = setProgress,
		dropButton = dropButton,
		banner = banner,
		window = window,
		board = board,
		boardSignature = "",
		detail = detail,
		jobTitle = jobTitle,
		checklist = checklist,
		reward = reward,
		towText = towText,
		towButton = towButton,
		getTowButton = getTowButton,
		abandonButton = abandonButton,
	}
end

-- "3:05"
function ContractPanel.clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- The line of a special order on the job card, and whether the tip is still to be had. `now`: server time.
function ContractPanel.specialText(order: SpecialOrder.Order, now: number): (string, boolean)
	if order.missed then
		return "No tip this time. The job still pays.", false
	elseif order.kind == "Fragile" then
		local hearts = string.rep("♥", order.hitsLeft) .. string.rep("♡", SpecialOrders.HITS - order.hitsLeft)
		return `Fragile load {hearts}`, true
	elseif order.endsAt then
		return `Rush order: {ContractPanel.clock(order.endsAt - now)} left`, true
	end
	return `Rush order: {ContractPanel.clock(order.seconds)} from the first item`, true
end

-- The line of a rush order made in time, on the pay slip.
function ContractPanel.recordText(record: SpecialOrder.Record): string
	local left, best = ContractPanel.clock(record.left), record.best
	if best == nil then
		return `{left} left. Your first record!`
	elseif record.left > best then
		return `{left} left. New record!`
	end
	return `{left} left. Your record: {ContractPanel.clock(best)}`
end

-- "🕒 2 new jobs are on the way, the next in 2:41", or "" when none is.
function ContractPanel.comingText(newJobs: number, seconds: number): string
	if newJobs <= 0 then
		return ""
	end
	local clock = ContractPanel.clock(seconds)
	return if newJobs == 1
		then `🕒 A new job comes in {clock}`
		else `🕒 {newJobs} new jobs are on the way, the next in {clock}`
end

local function offerSignature(offers: { Types.ContractOfferView }, highlightTemplate: string?): string
	local parts: { string } = { highlightTemplate or "" }
	for _, offer in offers do
		table.insert(parts, `{offer.id}|{offer.locked or ""}|{offer.available}|{offer.special}`)
	end
	return table.concat(parts, ";")
end

-- One job as a work order on a clipboard: its name on a band in the colour of its kind, what to move, the pay and the
-- button to take it.
local function slip(
	parent: Instance,
	offer: Types.ContractOfferView,
	order: number,
	first: boolean,
	bonus: string?,
	onAccept: (string) -> ()
)
	local compact = Widgets.isCompact()
	local locked = offer.locked
	local card = Instance.new("Frame")
	card.Name = offer.templateId
	card.LayoutOrder = order
	card.BackgroundColor3 = if locked then COLORS.paperOff else COLORS.paper
	card.Parent = parent
	Widgets.corner(card, 9)
	Widgets.stroke(card, COLORS.outline, 3)
	Widgets.dropEdge(card, 4)
	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.AnchorPoint = Vector2.new(0.5, 0.5)
	clip.Position = UDim2.fromScale(0.5, 0)
	clip.Size = if compact then UDim2.fromOffset(44, 9) else UDim2.fromOffset(74, 15)
	clip.ZIndex = 3
	clip.Parent = card
	Widgets.face(clip, Color3.fromRGB(196, 208, 230), 5)

	local bandHeight, side = if compact then 30 else 44, if compact then 9 else 14
	local band = Instance.new("Frame")
	band.Name = "Band"
	band.Size = UDim2.new(1, 0, 0, bandHeight)
	band.BackgroundColor3 = if locked then COLORS.disabled else TIER_COLORS[offer.tier] or COLORS.action
	band.Parent = card
	Widgets.corner(band, 9)
	Widgets.stroke(band, COLORS.outline, 3)
	Widgets.shade(band, 0.12)
	local title = Widgets.title(band, offer.title, if compact then 15 else 21)
	title.AutomaticSize, title.TextWrapped = Enum.AutomaticSize.None, false
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Position, title.Size = UDim2.fromOffset(side, 2), UDim2.new(1, -side * 2 - (if compact then 66 else 96), 1, 0)
	local stars = Widgets.title(
		band,
		ContractPanel.stars(ContractPanel.difficulty(offer.templateId, offer.version)),
		if compact then 13 else 18,
		COLORS.gold
	)
	stars.Name = "Difficulty"
	stars.AutomaticSize = Enum.AutomaticSize.None
	stars.AnchorPoint = Vector2.new(1, 0)
	stars.Position, stars.Size = UDim2.new(1, -side, 0, 2), UDim2.new(0, 96, 1, 0)
	stars.TextXAlignment = Enum.TextXAlignment.Right

	local text = Instance.new("Frame")
	text.Name = "Text"
	text.Position = UDim2.fromOffset(side, bandHeight + (if compact then 4 else 9))
	text.Size, text.AutomaticSize = UDim2.new(1, -2 * side, 0, 0), Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Parent = card
	Widgets.list(text, if compact then 3 else 6)
	local small = if compact then 12 else 16
	Widgets.heading(text, ContractPanel.cargoText(offer.templateId, offer.version), if compact then 14 else 19).LayoutOrder =
		1
	local note = if locked
		then `🔒 {Language.text(locked)}`
		elseif first and bonus then bonus
		elseif
			offer.special == "Rush" and offer.bestRush
		then `Your record: {ContractPanel.clock(offer.bestRush)} left. Can you beat it?`
		elseif offer.special == "Rush" then "Deliver everything before the time is up and get a tip."
		elseif offer.special == "Fragile" then "Drive gently: after three hard bumps the tip is gone."
		else `{Language.text(offer.districtName)}. {Language.text(offer.description)}`
	Widgets.label(text, note, small, true, if first or offer.special then COLORS.inkGold else COLORS.inkSoft).LayoutOrder =
		2

	-- The bottom of the slip: pay on the left, the button on the right.
	local foot = if compact then 42 else 50
	local payText = `{Widgets.money(offer.basePay)}{if offer.payPerStud > 0 then "+" else ""}`
	local pay =
		Widgets.heading(card, payText, if compact then 21 else 32, if locked then COLORS.inkSoft else COLORS.inkMoney)
	pay.Name = "Pay"
	Widgets.loud(pay)
	pay.AutomaticSize = Enum.AutomaticSize.None
	pay.AnchorPoint = Vector2.new(0, 1)
	pay.Position = UDim2.new(0, side, 1, if compact then -20 else -30)
	pay.Size = UDim2.new(0.5, -side, 0, if compact then 22 else 34)
	local xp = Widgets.label(card, `⭐ {offer.xp} XP`, if compact then 12 else 15, true, COLORS.inkSoft)
	xp.Name = "Xp"
	xp.AnchorPoint = Vector2.new(0, 1)
	xp.Position = UDim2.new(0, side, 1, if compact then -5 else -9)
	xp.Size = UDim2.new(0.5, -side, 0, if compact then 14 else 18)
	if locked then
		return
	end
	local accept = Widgets.button(
		card,
		if offer.available then "Take job" else "All sites busy",
		if offer.available then COLORS.accept else COLORS.disabled,
		0,
		foot
	)
	accept.Name = "Accept"
	accept.TextSize = if not offer.available then (if compact then 13 else 16) elseif compact then 18 else 22
	accept.AnchorPoint = Vector2.new(1, 1)
	accept.Position = UDim2.new(1, -side, 1, if compact then -7 else -11)
	accept.Size = UDim2.new(0.5, -side, 0, foot)
	accept.Activated:Connect(function()
		if offer.available then
			onAccept(offer.id)
		end
	end)
	local tag = if first
		then "START HERE"
		elseif offer.special == "Rush" then `RUSH ORDER +{SpecialOrders.TIP_PERCENT}%`
		elseif offer.special == "Fragile" then `FRAGILE ORDER +{SpecialOrders.TIP_PERCENT}%`
		else nil
	if tag then
		local start = Widgets.tape(card, tag, if compact then 12 else 14)
		start.AnchorPoint = Vector2.new(1, 0.5)
		-- The longer tags of special orders would hide the stars: they stick to the top of the button.
		start.Position = if first then UDim2.new(1, 4, 0, bandHeight + 4) else UDim2.new(1, 4, 1, -foot - 18)
		start.ZIndex = 3
	end
end

-- The first job on the board that can be taken now.
function ContractPanel.firstOpen(offers: { Types.ContractOfferView }): Types.ContractOfferView?
	for _, offer in offers do
		if offer.locked == nil and offer.available then
			return offer
		end
	end
	return nil
end

-- Rebuilds the job board rows when the offers changed. `onAccept` gets the offer id.
-- `highlightTemplate` marks one job as the place to start (new players); `bonus` is what that first job pays on top.
function ContractPanel.renderBoard(
	panel: ContractPanel,
	offers: { Types.ContractOfferView },
	onAccept: (string) -> (),
	highlightTemplate: string?,
	bonus: string?,
	-- What is said above the jobs about the ones still to come; "" = nothing.
	coming: string
)
	local signature = `{offerSignature(offers, highlightTemplate)};{Widgets.isCompact()};{coming ~= ""}`
	local line = panel.board:FindFirstChild("Coming")
	if line and line:IsA("TextLabel") then
		line.Text = coming
	end
	if signature == panel.boardSignature then
		return
	end
	panel.boardSignature = signature
	Widgets.clear(panel.board)
	if coming ~= "" then
		local comingLabel = Widgets.label(panel.board, coming, 16, true, COLORS.tapeText)
		comingLabel.Name = "Coming"
		comingLabel.LayoutOrder = 0
	end
	local compact = Widgets.isCompact()
	local slips = Instance.new("Frame")
	slips.Name = "Slips"
	slips.LayoutOrder = 1
	slips.Size, slips.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	slips.BackgroundTransparency = 1
	slips.Parent = panel.board
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellSize = UDim2.new(0.5, if compact then -5 else -9, 0, if compact then 144 else 204)
	grid.CellPadding = if compact then UDim2.fromOffset(10, 14) else UDim2.fromOffset(18, 24)
	grid.Parent = slips
	for index, offer in offers do
		slip(slips, offer, index, offer.templateId == highlightTemplate and offer.locked == nil, bonus, onAccept)
	end
end

return ContractPanel
