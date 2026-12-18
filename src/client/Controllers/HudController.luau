--!strict
-- Shows the player's money, company level and XP progress, and server notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Business = require(ReplicatedStorage.Shared.Logic.Business)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Hud = require(script.Parent.Parent.UI.Hud)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

local MONEY: Types.StateSection = "money"
local COMPANY: Types.StateSection = "company"
local BUSINESS: Types.StateSection = "business"
local BANNER_SECONDS = 4

local BAR_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LEVEL_UP_COLOR = Color3.fromRGB(255, 240, 150)

-- Goal kinds completed by buying something in the Company menu.
local COMPANY_GOAL_KINDS: { [string]: boolean } = {
	vehicles = true,
	equipment = true,
	employees = true,
	district = true,
}

local TOAST_SECONDS = 4
local MAX_TOASTS = 4

local HudController = {}

function HudController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hud = Hud.create(playerGui)

	local shownMoney: number? = nil
	local popToken = 0
	local function renderMoney()
		local state = StateController.get()
		hud.moneyLabel.Text = if state then Hud.formatMoney(state.money) else "Loading…"
		if state == nil then
			return
		end
		local gained = if shownMoney then state.money - shownMoney else 0
		shownMoney = state.money
		if gained <= 0 then
			return
		end
		-- Income: "+$300" floats up beside the HUD.
		popToken += 1
		local token = popToken
		hud.moneyPop.Text = `+{Hud.formatMoney(gained)}`
		hud.moneyPop.Position = Hud.MONEY_POP_START
		hud.moneyPop.TextTransparency = 0
		hud.moneyPop.TextStrokeTransparency = 0.3
		TweenService:Create(hud.moneyPop, TweenInfo.new(1.6), { Position = Hud.MONEY_POP_END }):Play()
		task.delay(1.2, function()
			if token == popToken then
				TweenService:Create(hud.moneyPop, TweenInfo.new(0.5), {
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
			end
		end)
	end

	-- Goals met in the Company menu (buy equipment, trucks, crew, permits) light up its button.
	local pulse = TweenService:Create(
		hud.companyStroke,
		TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.8 }
	)
	local function setCompanyPulse(on: boolean)
		if on == hud.companyStroke.Enabled then
			return
		end
		hud.companyStroke.Enabled = on
		if on then
			hud.companyStroke.Transparency = 0
			pulse:Play()
		else
			pulse:Cancel()
		end
	end

	local bannerToken = 0
	local function showLevelBanner(oldLevel: number, newLevel: number)
		local unlocked: { string } = {}
		for level = oldLevel + 1, newLevel do
			for _, name in Business.unlocksAt(level) do
				table.insert(unlocked, name)
			end
		end
		bannerToken += 1
		local token = bannerToken
		hud.levelBanner.Text = `COMPANY LEVEL {newLevel}!`
		hud.levelBannerDetail.Text = if #unlocked > 0 then "Unlocked: " .. table.concat(unlocked, ", ") else ""
		hud.levelBanner.TextTransparency = 0
		hud.levelBanner.Visible = true
		hud.levelBannerDetail.Visible = #unlocked > 0
		task.delay(BANNER_SECONDS, function()
			if token ~= bannerToken then
				return
			end
			local fade = TweenService:Create(hud.levelBanner, TweenInfo.new(0.6), { TextTransparency = 1 })
			fade:Play()
			fade.Completed:Once(function()
				if token == bannerToken then
					hud.levelBanner.Visible = false
					hud.levelBannerDetail.Visible = false
				end
			end)
		end)
	end

	local function renderGoal()
		local state = StateController.get()
		local objective = state and state.business.objective
		local definition = objective and Objectives.get(objective.id)
		setCompanyPulse(definition ~= nil and COMPANY_GOAL_KINDS[definition.kind] == true)
		if objective == nil then
			hud.goalFrame.Visible = state ~= nil
			hud.goalText.Text = "Every goal complete. Keep growing your empire!"
			hud.goalReward.Text = ""
			hud.goalFill.Size = UDim2.fromScale(1, 1)
			return
		end
		hud.goalFrame.Visible = true
		hud.goalText.Text = `{objective.text} ({objective.progress}/{objective.goal})`
		local xp = if objective.rewardXp > 0 then ` + {objective.rewardXp} XP` else ""
		hud.goalReward.Text = `Reward: {Hud.formatMoney(objective.rewardMoney)}{xp}`
		local fraction = if objective.goal > 0 then math.clamp(objective.progress / objective.goal, 0, 1) else 0
		TweenService:Create(hud.goalFill, BAR_TWEEN, { Size = UDim2.fromScale(fraction, 1) }):Play()
	end

	local shownLevel: number? = nil
	local function renderCompany()
		local state = StateController.get()
		if state == nil then
			return
		end
		local company = state.company
		hud.levelLabel.Text = Hud.formatLevel(company)
		hud.levelBadge.Text = tostring(company.level)
		hud.companyNameLabel.Text = company.name
		hud.xpLabel.Text = Hud.formatXp(company)
		local nextUnlock = Business.nextUnlock(company.level)
		hud.nextLabel.Text = if nextUnlock
			then `Lv {nextUnlock.level}: {table.concat(nextUnlock.names, ", ")}`
			else "Everything unlocked"
		local fill = UDim2.fromScale(Hud.xpFraction(company), 1)
		if shownLevel ~= nil and company.level > shownLevel then
			showLevelBanner(shownLevel, company.level)
			-- Level up (the server also sends a toast): flash the bar and the label.
			hud.xpFill.Size = UDim2.fromScale(1, 1)
			hud.xpFill.BackgroundColor3 = LEVEL_UP_COLOR
			hud.levelLabel.TextColor3 = LEVEL_UP_COLOR
			local flash = TweenService:Create(hud.xpFill, TweenInfo.new(0.8), { BackgroundColor3 = Hud.XP_FILL_COLOR })
			flash:Play()
			TweenService:Create(hud.levelLabel, TweenInfo.new(1.2), { TextColor3 = Hud.XP_FILL_COLOR }):Play()
			flash.Completed:Once(function()
				TweenService:Create(hud.xpFill, BAR_TWEEN, { Size = fill }):Play()
			end)
		elseif shownLevel == nil then
			hud.xpFill.Size = fill
		else
			TweenService:Create(hud.xpFill, BAR_TWEEN, { Size = fill }):Play()
		end
		shownLevel = company.level
	end

	StateController.Changed:Connect(function(_state, sections)
		if table.find(sections, MONEY) then
			renderMoney()
		end
		if table.find(sections, COMPANY) then
			renderCompany()
		end
		if table.find(sections, BUSINESS) then
			renderGoal()
		end
	end)
	renderMoney()
	renderCompany()
	renderGoal()

	local toastCount = 0
	local toasts: { Frame } = {}
	ClientNet.onNotify(function(payload)
		toastCount += 1
		local toast = Hud.createToast(hud, payload.kind, payload.text, toastCount)
		table.insert(toasts, toast)
		if #toasts > MAX_TOASTS then
			local oldest = table.remove(toasts, 1)
			if oldest then
				oldest:Destroy()
			end
		end
		task.delay(TOAST_SECONDS, function()
			local index = table.find(toasts, toast)
			if index then
				table.remove(toasts, index)
			end
			toast:Destroy()
		end)
	end)
end

return HudController
