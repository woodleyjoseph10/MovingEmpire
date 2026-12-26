--!strict
-- First-session guide. A new company (no completed jobs) gets a short welcome card, and the
-- first completed job gets a "what next" card that points at the Company menu. The step-by-step
-- hints for the first job live in ContractController. Display only: everything here is
-- derived from the mirrored state, and experienced players (a completed job) never see it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CompanyController = require(script.Parent.CompanyController)
local ContractController = require(script.Parent.ContractController)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local COLORS = Widgets.COLORS
local CELEBRATE_DELAY = 2.5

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
	local title = Widgets.title(frame, heading, if compact then 24 else 32, headingColor)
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

	local function showWelcome()
		close()
		local frame = makeCard(gui, "Welcome to Moving Empire!", COLORS.gold)
		line(frame, "You just opened your own moving company. Here's the job:", 2, COLORS.muted)
		line(frame, "📋  Take a job with the green Jobs button", 3)
		line(frame, "📦  Load the items into your truck", 4)
		line(frame, "🚚  Drive them to their new home", 5)
		line(frame, "💰  Get paid, earn XP and grow your company", 6)
		local go = Widgets.button(frame, "Let's move!", COLORS.accept, nil, 44)
		go.TextSize = 20
		go.LayoutOrder = 7
		go.Activated:Connect(function()
			close()
			ContractController.openBoard()
		end)
		open = frame
		popIn(frame)
	end

	local function showFirstJobDone(payout: number, xp: number)
		close()
		local frame = makeCard(gui, "First job done!", COLORS.money)
		local reward = Widgets.label(frame, `+${payout}   ·   +{xp} XP`, 24, true, COLORS.money)
		reward.TextXAlignment = Enum.TextXAlignment.Center
		reward.LayoutOrder = 2
		line(frame, "That's how it works: every job pays money and XP.", 3)
		line(
			frame,
			"Spend your money in the Company menu. Equipment, bigger trucks and crew make every job pay more, and new levels unlock bigger jobs.",
			4,
			COLORS.muted
		)
		local row = Instance.new("Frame")
		row.LayoutOrder = 5
		row.Size = UDim2.new(1, 0, 0, 44)
		row.BackgroundTransparency = 1
		row.Parent = frame
		Widgets.list(row, 10, true).HorizontalFlex = Enum.UIFlexAlignment.Fill
		local company = Widgets.button(row, "Open Company", COLORS.action, 210, 44)
		company.Activated:Connect(function()
			close()
			CompanyController.show("Overview")
		end)
		local later = Widgets.button(row, "Next job", COLORS.tab, 170, 44)
		later.Activated:Connect(function()
			close()
			ContractController.openBoard()
		end)
		open = frame
		popIn(frame)
	end

	local welcomed = false
	local completedBefore: number? = nil
	local lastJob: Types.ContractView? = nil
	local function onState(state: Types.PlayerStateView)
		local completed = state.company.contractsCompleted
		local active = state.contracts.active
		if active then
			lastJob = active
		end
		if not welcomed and completed == 0 and active == nil then
			welcomed = true
			showWelcome()
		elseif active and open and completed == 0 then
			close() -- accepted a job while the welcome was up
		end
		if completedBefore == 0 and completed > 0 then
			local job = lastJob
			task.delay(CELEBRATE_DELAY, function()
				showFirstJobDone(if job then job.payout else 0, if job then job.xp else 0)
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
