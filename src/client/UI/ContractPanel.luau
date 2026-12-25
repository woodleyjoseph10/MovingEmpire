--!strict
-- Builds the contract panel (left side of the screen): the job board when no job is active,
-- otherwise the job title, objective, progress, the Abandon button and the Drop button.
-- Holds no state beyond the last board it drew. Look: docs/STYLE_GUIDE.md.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Widgets)

export type ContractPanel = {
	gui: ScreenGui,
	frame: Frame,
	-- "STEP 2 OF 5" during the first job (hidden otherwise).
	step: TextLabel,
	title: TextLabel,
	objective: TextLabel,
	-- How-to line for the current step (first job only).
	hint: TextLabel,
	progress: TextLabel,
	-- Job progress bar (items loaded and delivered); hidden with `progress`.
	progressBar: Frame,
	progressFill: Frame,
	reward: TextLabel,
	actionButton: TextButton,
	dropButton: TextButton,
	banner: TextLabel,
	-- Job board (offers), shown instead of the job details when no job is active.
	board: ScrollingFrame,
	boardSignature: string,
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
function ContractPanel.difficulty(templateId: string): number
	local template = Contracts.get(templateId)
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
function ContractPanel.cargoText(templateId: string): string
	local template = Contracts.get(templateId)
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
	return `{Widgets.money(view.payout)} · {view.xp} XP{wages}`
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
	local gui = Instance.new("ScreenGui")
	gui.Name = "ContractPanel"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Panel"
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 16, 0.45, 0)
	frame.Size = UDim2.fromOffset(320, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Parent = gui
	Widgets.panel(frame)
	Widgets.padding(frame, 14, 14)
	Widgets.list(frame, 7)

	local step = label("Step", frame, 1, 12, FONTS.heavy)
	step.TextColor3 = COLORS.accent
	step.Visible = false
	local title = label("Title", frame, 2, 24, FONTS.display)
	local objective = label("Objective", frame, 3, 17, FONTS.heavy)
	objective.TextColor3 = COLORS.gold
	local hint = label("Hint", frame, 4, 14, FONTS.body)
	hint.TextColor3 = Color3.fromRGB(190, 215, 255)
	hint.Visible = false
	local progress = label("Progress", frame, 5, 14, FONTS.bold)
	progress.TextColor3 = COLORS.muted
	local progressBar, progressFill = Widgets.bar(frame, 10, COLORS.money, 6)
	progressBar.Name = "ProgressBar"
	local reward = label("Reward", frame, 7, 15, FONTS.heavy)
	reward.TextColor3 = COLORS.money

	local actionButton = Widgets.button(frame, "", COLORS.danger, nil, 42)
	actionButton.Name = "Action"
	actionButton.LayoutOrder = 8

	local board = Widgets.scroll(frame, UDim2.new(1, 0, 0, 330))
	board.Name = "Board"
	board.LayoutOrder = 9
	board.Visible = false

	-- Drop sits bottom-centre so it is easy to reach on touch screens.
	local dropButton = Widgets.button(gui, "Put down  [G]", COLORS.accent, 220, 54)
	dropButton.Name = "Drop"
	dropButton.AnchorPoint = Vector2.new(0.5, 1)
	dropButton.Position = UDim2.new(0.5, 0, 1, -110)
	dropButton.TextSize = 20
	dropButton.Visible = false

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.fromOffset(700, 80)
	banner.BackgroundTransparency = 1
	banner.FontFace = FONTS.display
	banner.TextSize = 52
	banner.TextColor3 = COLORS.money
	banner.TextStrokeTransparency = 0
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = Color3.fromRGB(8, 40, 18)
	banner.Text = ""
	banner.Parent = gui

	Widgets.autoScale(gui)
	gui.Parent = parent
	return {
		gui = gui,
		frame = frame,
		step = step,
		title = title,
		objective = objective,
		hint = hint,
		progress = progress,
		progressBar = progressBar,
		progressFill = progressFill,
		reward = reward,
		actionButton = actionButton,
		dropButton = dropButton,
		banner = banner,
		board = board,
		boardSignature = "",
	}
end

local function offerSignature(offers: { Types.ContractOfferView }, highlightTemplate: string?): string
	local parts: { string } = { highlightTemplate or "" }
	for _, offer in offers do
		table.insert(parts, `{offer.id}|{offer.locked or ""}|{offer.available}`)
	end
	return table.concat(parts, ";")
end

-- Pay shown on the board: base pay, plus "+" when distance adds to it.
function ContractPanel.payText(offer: Types.ContractOfferView): string
	local suffix = if offer.payPerStud > 0 then "+" else ""
	return `{Widgets.money(offer.basePay)}{suffix} · {offer.xp} XP · {offer.total} items`
end

-- Rebuilds the job board rows when the offers changed. `onAccept` gets the offer id.
-- `highlightTemplate` marks one job as the place to start (new players).
function ContractPanel.renderBoard(
	panel: ContractPanel,
	offers: { Types.ContractOfferView },
	onAccept: (string) -> (),
	highlightTemplate: string?
)
	local signature = offerSignature(offers, highlightTemplate)
	if signature == panel.boardSignature then
		return
	end
	panel.boardSignature = signature
	Widgets.clear(panel.board)
	for index, offer in offers do
		local locked = offer.locked
		local card = Widgets.card(panel.board, index, if locked then COLORS.rowLocked else nil)
		card.Name = offer.templateId
		if offer.templateId == highlightTemplate and not locked then
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = COLORS.gold
				stroke.Thickness = 3
				stroke.Transparency = 0
			end
			local start = Widgets.label(card, "★ START HERE", 12, true, COLORS.gold)
			start.FontFace = FONTS.heavy
			start.LayoutOrder = 0
		end

		-- Title and pay on one line.
		local head = Instance.new("Frame")
		head.Name = "Head"
		head.LayoutOrder = 1
		head.Size = UDim2.new(1, 0, 0, 24)
		head.BackgroundTransparency = 1
		head.Parent = card
		local title = Widgets.title(head, offer.title, 18, if locked then COLORS.muted else nil)
		title.Size = UDim2.fromScale(0.62, 1)
		title.AutomaticSize = Enum.AutomaticSize.None
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local payText = `{Widgets.money(offer.basePay)}{if offer.payPerStud > 0 then "+" else ""}`
		local pay = Widgets.title(head, payText, 18, if locked then COLORS.muted else COLORS.money)
		pay.AnchorPoint = Vector2.new(1, 0)
		pay.Position = UDim2.fromScale(1, 0)
		pay.Size = UDim2.fromScale(0.38, 1)
		pay.AutomaticSize = Enum.AutomaticSize.None
		pay.TextXAlignment = Enum.TextXAlignment.Right

		local chips = Widgets.chipRow(card, 2)
		local function tone(color: Color3): Color3
			return if locked then COLORS.disabled else color
		end
		local stars = ContractPanel.stars(ContractPanel.difficulty(offer.templateId))
		Widgets.chip(chips, stars, tone(TIER_COLORS[offer.tier] or COLORS.action), 1)
		Widgets.chip(chips, `🗺️ {offer.districtName}`, tone(COLORS.action), 2)
		Widgets.chip(chips, ContractPanel.cargoText(offer.templateId), tone(COLORS.accent), 3)
		Widgets.chip(chips, `⭐ {offer.xp} XP`, tone(COLORS.gold), 4)

		if locked then
			local reason = Widgets.label(card, `🔒 {locked}`, 13, true, COLORS.muted)
			reason.LayoutOrder = 4
		else
			local description = Widgets.label(card, offer.description, 13, false, COLORS.muted)
			description.LayoutOrder = 4
			local accept = Widgets.button(
				card,
				if offer.available then "Accept job" else "All sites busy, please wait",
				if offer.available then COLORS.accept else COLORS.disabled,
				nil,
				36
			)
			accept.Name = "Accept"
			accept.LayoutOrder = 5
			accept.Activated:Connect(function()
				if offer.available then
					onAccept(offer.id)
				end
			end)
		end
	end
end

return ContractPanel
