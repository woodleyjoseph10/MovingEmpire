--!strict
-- Builds the contract panel (left side of the screen): the job board when no job is active,
-- otherwise the job title, objective, progress counts, the Abandon button and the Drop button.
-- Holds no state beyond the last board it drew.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	reward: TextLabel,
	actionButton: TextButton,
	dropButton: TextButton,
	banner: TextLabel,
	-- Job board (offers), shown instead of the job details when no job is active.
	board: ScrollingFrame,
	boardSignature: string,
}

local ContractPanel = {}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(
	name: string,
	parent: Instance,
	order: number,
	height: number,
	size: number,
	bold: boolean
): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.LayoutOrder = order
	text.Size = UDim2.new(1, 0, 0, height)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.BackgroundTransparency = 1
	text.Font = if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium
	text.TextSize = size
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = ""
	text.Parent = parent
	return text
end

local function button(name: string, parent: Instance, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.new(1, 0, 0, 40)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 18
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = ""
	b.Parent = parent
	corner(b, 8)
	return b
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
	frame.Size = UDim2.fromOffset(300, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Color3.fromRGB(24, 32, 28)
	frame.BackgroundTransparency = 0.15
	frame.Parent = gui
	corner(frame, 10)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 12)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local step = label("Step", frame, 1, 14, 12, true)
	step.TextColor3 = Widgets.COLORS.muted
	step.Visible = false
	local title = label("Title", frame, 2, 24, 20, true)
	local objective = label("Objective", frame, 3, 20, 17, true)
	objective.TextColor3 = Color3.fromRGB(255, 225, 140)
	local hint = label("Hint", frame, 4, 18, 14, false)
	hint.TextColor3 = Color3.fromRGB(200, 225, 255)
	hint.Visible = false
	local progress = label("Progress", frame, 5, 20, 15, false)
	local reward = label("Reward", frame, 6, 18, 15, false)
	reward.TextColor3 = Color3.fromRGB(120, 230, 140)

	local actionButton = button("Action", frame, Color3.fromRGB(40, 120, 70))
	actionButton.LayoutOrder = 7

	local board = Widgets.scroll(frame, UDim2.new(1, 0, 0, 300))
	board.Name = "Board"
	board.LayoutOrder = 8
	board.Visible = false

	-- Drop sits bottom-centre so it is easy to reach on touch screens.
	local dropButton = button("Drop", gui, Color3.fromRGB(150, 95, 40))
	dropButton.AnchorPoint = Vector2.new(0.5, 1)
	dropButton.Position = UDim2.new(0.5, 0, 1, -110)
	dropButton.Size = UDim2.fromOffset(200, 48)
	dropButton.Text = "Put down  [G]"
	dropButton.Visible = false

	local banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.fromOffset(600, 80)
	banner.BackgroundTransparency = 1
	banner.Font = Enum.Font.GothamBlack
	banner.TextSize = 48
	banner.TextColor3 = Color3.fromRGB(120, 230, 140)
	banner.TextStrokeTransparency = 0.3
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = Color3.fromRGB(10, 30, 15)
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
		local card = Widgets.card(panel.board, index, if locked then Widgets.COLORS.rowLocked else nil)
		card.Name = offer.templateId
		if offer.templateId == highlightTemplate and not locked then
			local stroke = Instance.new("UIStroke")
			stroke.Color = Widgets.COLORS.gold
			stroke.Thickness = 2
			stroke.Parent = card
			local start = Widgets.label(card, "★ START HERE", 12, true, Widgets.COLORS.gold)
			start.LayoutOrder = 0
		end
		local title = Widgets.label(card, offer.title, 16, true, if locked then Widgets.COLORS.muted else nil)
		title.LayoutOrder = 1
		local where = Widgets.label(card, `{offer.tier} · {offer.districtName}`, 12, false, Widgets.COLORS.gold)
		where.LayoutOrder = 2
		local pay = Widgets.label(card, ContractPanel.payText(offer), 13, false, Widgets.COLORS.money)
		pay.LayoutOrder = 3
		if locked then
			local reason = Widgets.label(card, `🔒 {locked}`, 12, false, Widgets.COLORS.muted)
			reason.LayoutOrder = 4
		else
			local description = Widgets.label(card, offer.description, 12, false, Widgets.COLORS.muted)
			description.LayoutOrder = 4
			local accept = Widgets.button(
				card,
				if offer.available then "Accept job" else "All sites busy, please wait",
				if offer.available then Widgets.COLORS.accept else Widgets.COLORS.disabled,
				nil,
				32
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
