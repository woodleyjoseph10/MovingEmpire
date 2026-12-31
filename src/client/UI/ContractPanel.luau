--!strict
-- Everything about jobs on screen: the job card on the right while a job runs (what to do now, progress), the Job
-- Board window (offers, or the details of the running job with Tow and Abandon) and the Put down button.
-- Holds no state beyond the last board it drew. Look: docs/STYLE_GUIDE.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Hud = require(script.Parent.Hud)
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
	progress: TextLabel,
	progressFill: Frame,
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
	local wages = if view.wages > 0 then ` (after {Widgets.money(view.wages)} wages)` else ""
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
	text.TextColor3 = COLORS.text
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
	Widgets.outlined(objective)
	local hint = label("Hint", body, 2, 14, FONTS.bold)
	hint.TextColor3 = COLORS.gold
	hint.Visible = false
	local progress = label("Progress", body, 3, 14, FONTS.bold)
	progress.TextColor3 = COLORS.muted
	local _, progressFill = Widgets.bar(body, 14, COLORS.money, 4)

	-- Put down sits bottom-centre, or beside the jump button on phones.
	local dropButton = Widgets.button(gui, "Put down  [G]", COLORS.accent, 220, 54)
	dropButton.Name = "Drop"
	dropButton.TextSize = 22
	dropButton.Visible = false

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.34)
	banner.Size = UDim2.fromOffset(700, 80)
	banner.BackgroundTransparency = 1
	banner.TextSize = 52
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
		Widgets.setTextSize(progress, if compact then 12 else 15)
		bannerScale.Scale = if compact then 0.6 else 1
		dropButton.AnchorPoint = Vector2.new(if compact then 1 else 0.5, 1)
		if compact then
			-- Roblox's jump button is 70 px on phones and 120 px on tablets.
			local camera = workspace.CurrentCamera
			local short = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 0
			dropButton.Position = UDim2.new(1, if short <= 500 then -110 else -185, 1, -28)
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
	local job = Widgets.card(detail, 1)
	local jobTitle = Widgets.title(job, "", 24)
	jobTitle.LayoutOrder = 1
	local checklist = label("Checklist", job, 2, 20, FONTS.heavy)
	local reward = label("Reward", job, 3, 18, FONTS.heavy)
	reward.TextColor3 = COLORS.money
	local help = Widgets.card(detail, 2)
	Widgets.title(help, "Truck stuck?", 20).LayoutOrder = 1
	local towText = label("TowText", help, 2, 15, FONTS.bold)
	towText.TextColor3 = COLORS.muted
	local towRow = Instance.new("Frame")
	towRow.LayoutOrder = 3
	towRow.Size = UDim2.new(1, 0, 0, 48)
	towRow.BackgroundTransparency = 1
	towRow.Parent = help
	Widgets.list(towRow, 12, true)
	local towButton = Widgets.button(towRow, "Tow to base", COLORS.action, 220, 44)
	towButton.Name = "Tow"
	towButton.LayoutOrder = 1
	towButton.TextSize = 18
	local getTowButton = Widgets.button(towRow, "Get a tow", COLORS.accept, 150, 44)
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
		progress = progress,
		progressFill = progressFill,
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
		table.insert(parts, `{offer.id}|{offer.locked or ""}|{offer.available}`)
	end
	return table.concat(parts, ";")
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
		local comingLabel = Widgets.label(panel.board, coming, 16, true, COLORS.muted)
		comingLabel.Name = "Coming"
		comingLabel.LayoutOrder = 0
	end
	local buttonWidth = if Widgets.isCompact() then 130 else 160
	for index, offer in offers do
		local locked = offer.locked
		local card = Widgets.card(panel.board, index, if locked then COLORS.rowLocked else nil)
		card.Name = offer.templateId
		local first = offer.templateId == highlightTemplate and not locked

		-- What the job is on the left; pay and the button on the right.
		local list = card:FindFirstChildOfClass("UIListLayout")
		if list then
			list:Destroy()
		end
		local left = Instance.new("Frame")
		left.Name = "Left"
		left.Size = UDim2.new(1, -buttonWidth - 14, 0, 0)
		left.AutomaticSize = Enum.AutomaticSize.Y
		left.BackgroundTransparency = 1
		left.Parent = card
		Widgets.list(left, 6)
		Widgets.title(left, offer.title, 20, if locked then COLORS.muted elseif first then COLORS.gold else nil).LayoutOrder =
			1
		local chips = Widgets.chipRow(left, 2)
		local function tone(color: Color3): Color3
			return if locked then COLORS.disabled else color
		end
		local stars = ContractPanel.stars(ContractPanel.difficulty(offer.templateId, offer.version))
		Widgets.chip(chips, stars, tone(TIER_COLORS[offer.tier] or COLORS.action), 1)
		Widgets.chip(chips, `🗺️ {offer.districtName}`, tone(COLORS.action), 2)
		Widgets.chip(chips, ContractPanel.cargoText(offer.templateId, offer.version), tone(COLORS.accent), 3)
		Widgets.chip(chips, `⭐ {offer.xp} XP`, tone(COLORS.gold), 4)
		local note = if locked
			then `🔒 {locked}`
			elseif first and bonus then `{offer.description}\n{bonus}`
			else offer.description
		Widgets.label(left, note, 14, true, COLORS.muted).LayoutOrder = 4

		local payText = `{Widgets.money(offer.basePay)}{if offer.payPerStud > 0 then "+" else ""}`
		local pay = Widgets.title(card, payText, 24, if locked then COLORS.muted else COLORS.money)
		Widgets.loud(pay)
		pay.AnchorPoint = Vector2.new(1, 0)
		pay.Position = UDim2.fromScale(1, 0)
		pay.Size = UDim2.fromOffset(buttonWidth, 28)
		pay.TextXAlignment = Enum.TextXAlignment.Center
		if not locked then
			local accept = Widgets.button(
				card,
				if offer.available then "Accept" else "All sites busy",
				if offer.available then COLORS.accept else COLORS.disabled,
				buttonWidth,
				44
			)
			accept.Name = "Accept"
			accept.TextSize = if offer.available then 20 else 14
			accept.AnchorPoint = Vector2.new(1, 0)
			accept.Position = UDim2.new(1, 0, 0, 34)
			accept.Activated:Connect(function()
				if offer.available then
					onAccept(offer.id)
				end
			end)
			if first then
				local start = Widgets.tape(card, "START HERE", 13)
				start.Position = UDim2.new(1, -buttonWidth - 130, 0, -4)
			end
		end
	end
end

return ContractPanel
