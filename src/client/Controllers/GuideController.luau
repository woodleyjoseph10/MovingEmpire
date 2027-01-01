--!strict
-- First-session guide. A new company (no completed jobs) gets a welcome card whose button starts the first job, and
-- the first completed job is followed by an offer to buy the first tool, which leads to the second job. The step-by-step
-- hints for the first two jobs live in ContractController. Display only: everything here is
-- derived from the mirrored state, and experienced players (a completed job) never see it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ContractController = require(script.Parent.ContractController)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local Language = require(script.Parent.Parent.UI.Language)
local RevealController = require(script.Parent.RevealController)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local COLORS = Widgets.COLORS
local FIRST_TOOL = "Dolly"

local GuideController = {}

local function makeCard(gui: ScreenGui, heading: string, headingColor: Color3): GuiObject
	local frame = Instance.new("ImageLabel")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	local compact = Widgets.isCompact()
	frame.Size = UDim2.fromOffset(if compact then 500 else 440, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Parent = gui
	Widgets.panel(frame, 16)
	Widgets.padding(frame, if compact then 10 else 18, 22)
	Widgets.list(frame, if compact then 6 else 10)
	local title = Widgets.heading(frame, string.upper(heading), if compact then 24 else 26, headingColor)
	Widgets.loud(title)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.LayoutOrder = 1
	return frame
end

local function line(frame: GuiObject, text: string, order: number, color: Color3?)
	local l = Widgets.label(frame, text, if Widgets.isCompact() then 15 else 17, false, color)
	l.LayoutOrder = order
end

local function popIn(frame: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.8
	scale.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

function GuideController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "Guide"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6 -- over the windows
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Widgets.autoScale(gui)
	gui.Parent = playerGui

	local open: GuiObject? = nil
	local function close()
		if open then
			open:Destroy()
			open = nil
		end
	end

	-- Three pictures instead of a page to read, and one button that starts the first job at once.
	local function showWelcome()
		close()
		local compact = Widgets.isCompact()
		local frame = makeCard(gui, "Your moving company is open!", COLORS.inkGold)
		local steps = Instance.new("Frame")
		steps.LayoutOrder = 2
		steps.Size = UDim2.new(1, 0, 0, if compact then 104 else 132)
		steps.BackgroundTransparency = 1
		steps.Parent = frame
		Widgets.list(steps, 10, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
		for index, step in { { "boxes", "1. Load" }, { "truck", "2. Drive" }, { "money", "3. Get paid" } } do
			local tile = Instance.new("Frame")
			tile.LayoutOrder = index
			tile.Size = UDim2.fromScale(0.3, 1)
			tile.BackgroundColor3 = COLORS.kraft
			tile.Parent = steps
			Widgets.corner(tile, 10)
			Widgets.stroke(tile, COLORS.outline, 3)
			local icon = Widgets.icon(tile, step[1], if compact then 66 else 88)
			icon.AnchorPoint = Vector2.new(0.5, 0)
			icon.Position = UDim2.new(0.5, 0, 0, 5)
			local label = Widgets.inline(tile, step[2], if compact then 18 else 22)
			label.AnchorPoint = Vector2.new(0.5, 1)
			label.Position = UDim2.new(0.5, 0, 1, -5)
			label.TextXAlignment = Enum.TextXAlignment.Center
			Widgets.fit(label, tile, 10)
		end
		local go = Widgets.button(frame, "Start my first job!", COLORS.accept, nil, if compact then 54 else 64)
		go.Name = "Start"
		go.TextSize = if compact then 24 else 28
		go.LayoutOrder = 3
		go.Activated:Connect(function()
			close()
			local state = StateController.get()
			local offers: { Types.ContractOfferView } = if state then state.contracts.offers else {}
			for _, offer in offers do
				if offer.templateId == Contracts.STARTER.id and offer.available then
					ClientNet.fireContractAction({ action = "Accept", contractId = offer.id })
					return
				end
			end
			ContractController.openBoard()
		end)
		open = frame
		popIn(frame)
	end

	-- After the first job: something to spend the first money on. Both buttons start the next job at once: a new player
	-- has just seen the pay slip and the level-up, and meets the Job Board after the second job.
	local function showFirstTool()
		close()
		local state = StateController.get()
		local tool = Equipment.get(FIRST_TOOL)
		if state == nil or tool == nil or state.money < tool.price or table.find(state.business.equipment, tool.id) then
			ContractController.openBoard()
			return
		end
		local compact = Widgets.isCompact()
		local frame = makeCard(gui, "Buy your first tool!", COLORS.inkGold)
		local picture = Widgets.icon(frame, "dolly", if compact then 78 else 110)
		picture.LayoutOrder = 2
		picture.Size = UDim2.new(1, 0, 0, if compact then 78 else 110)
		local name = Widgets.heading(
			frame,
			`{Language.text(tool.displayName)}  ·  {Widgets.money(tool.price)}`,
			22,
			COLORS.inkMoney
		)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.LayoutOrder = 3
		line(frame, tool.description, 4, COLORS.inkSoft)
		local row = Instance.new("Frame")
		row.LayoutOrder = 5
		row.Size = UDim2.new(1, 0, 0, 50)
		row.BackgroundTransparency = 1
		row.Parent = frame
		Widgets.list(row, 10, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
		local buy = Widgets.button(row, "Buy and go!", COLORS.accept, 240, 50)
		buy.TextSize = 22
		buy.LayoutOrder = 1
		buy.Activated:Connect(function()
			close()
			RevealController.skipTool(tool.id)
			ClientNet.fireCompanyAction({ action = "BuyEquipment", id = tool.id })
			ContractController.takeNext()
		end)
		local later = Widgets.button(row, "Next job", COLORS.tab, 150, 50)
		later.TextSize = 18
		later.LayoutOrder = 2
		later.Activated:Connect(function()
			close()
			ContractController.takeNext()
		end)
		open = frame
		popIn(frame)
	end

	local welcomed = false
	local completedBefore: number? = nil
	local function onState(state: Types.PlayerStateView)
		local completed = state.company.contractsCompleted
		local active = state.contracts.active
		if not welcomed and completed == 0 and active == nil then
			welcomed = true
			showWelcome()
		elseif active and open and completed == 0 then
			close() -- accepted a job while the welcome was up
		end
		if completedBefore == 0 and completed > 0 then
			-- After the pay slip and the level-up, which start with the same change.
			task.delay(0.2, function()
				RevealController.whenIdle(showFirstTool)
			end)
		end
		completedBefore = completed
	end

	StateController.Changed:Connect(function(state)
		onState(state)
	end)
	local state = StateController.get()
	if state then
		onState(state)
	end
end

return GuideController
