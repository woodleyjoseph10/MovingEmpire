--!strict
-- Shows the player's money, company level and XP progress, and server notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Business = require(ReplicatedStorage.Shared.Logic.Business)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local CompanyController = require(script.Parent.CompanyController)
local ContractController = require(script.Parent.ContractController)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local Hud = require(script.Parent.Parent.UI.Hud)
local Objectives = require(ReplicatedStorage.Shared.Config.Objectives)
local ShopController = require(script.Parent.ShopController)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local MONEY: Types.StateSection = "money"
local COMPANY: Types.StateSection = "company"
local BUSINESS: Types.StateSection = "business"
local CONTRACTS: Types.StateSection = "contracts"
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
		hud.moneyPop.Position = hud.moneyPopStart
		hud.moneyPop.TextTransparency = 0
		hud.moneyPop.TextStrokeTransparency = 0.3
		TweenService
			:Create(hud.moneyPop, TweenInfo.new(1.6), { Position = hud.moneyPopStart - UDim2.fromOffset(0, 18) })
			:Play()
		task.delay(1.2, function()
			if token == popToken then
				TweenService:Create(hud.moneyPop, TweenInfo.new(0.5), {
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
			end
		end)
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
		if state == nil then
			return
		end
		local objective = state.business.objective
		local definition = objective and Objectives.get(objective.id)
		hud.companyBadge.Visible = definition ~= nil and COMPANY_GOAL_KINDS[definition.kind] == true
		local busy = state.contracts.active ~= nil
		hud.jobsBadge.Visible = not busy
		-- The job card takes its place while a job runs.
		hud.goalFrame.Visible = objective ~= nil and not busy
		if objective == nil then
			return
		end
		hud.goalText.Text = objective.text
		hud.goalCount.Text = `{objective.progress} / {objective.goal}`
		local xp = if objective.rewardXp > 0 then ` · {objective.rewardXp} XP` else ""
		hud.goalReward.Text = `+{Hud.formatMoney(objective.rewardMoney)}{xp}`
		local fraction = if objective.goal > 0 then math.clamp(objective.progress / objective.goal, 0, 1) else 0
		TweenService:Create(hud.goalFill, BAR_TWEEN, { Size = UDim2.fromScale(fraction, 1) }):Play()
	end

	-- "120 / 420 XP", and the time left while an XP boost runs.
	local function renderXpText()
		local state = StateController.get()
		local boostEnd = Players.LocalPlayer:GetAttribute("BoostEndsAt")
		local left = if type(boostEnd) == "number" then boostEnd - Workspace:GetServerTimeNow() else 0
		if state then
			hud.xpLabel.Text = Hud.formatXp(state.company)
				.. (if left > 0 then `  ⚡{ContractPanel.clock(left)}` else "")
			hud.xpFill.BackgroundColor3 = if left > 0 then Widgets.COLORS.purple else Hud.XP_FILL_COLOR
		end
	end

	local shownLevel: number? = nil
	local function renderCompany()
		local state = StateController.get()
		if state == nil then
			return
		end
		local company = state.company
		hud.levelBadge.Text = tostring(company.level)
		renderXpText()
		local fill = UDim2.fromScale(Hud.xpFraction(company), 1)
		if shownLevel ~= nil and company.level > shownLevel then
			showLevelBanner(shownLevel, company.level)
			-- Level up: flash the bar.
			hud.xpFill.Size = UDim2.fromScale(1, 1)
			hud.xpFill.BackgroundColor3 = LEVEL_UP_COLOR
			local flash = TweenService:Create(hud.xpFill, TweenInfo.new(0.8), { BackgroundColor3 = Hud.XP_FILL_COLOR })
			flash:Play()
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
		if table.find(sections, BUSINESS) or table.find(sections, CONTRACTS) then
			renderGoal()
		end
	end)
	renderMoney()
	renderCompany()
	renderGoal()
	Players.LocalPlayer:GetAttributeChangedSignal("BoostEndsAt"):Connect(renderXpText)
	task.spawn(function()
		while true do
			task.wait(1)
			-- The countdown, and the shop's buttons once Roblox has told us what is for sale.
			renderXpText()
			hud.tiles.Shop.Visible = ShopController.sellsAnything()
			hud.moreMoneyButton.Visible = ShopController.sells("FundsSmall")
		end
	end)

	local tiles = hud.tiles
	tiles.Company.Activated:Connect(function()
		CompanyController.show("Overview")
	end)
	tiles.Trucks.Activated:Connect(function()
		CompanyController.show("Fleet")
	end)
	tiles.Crew.Activated:Connect(function()
		CompanyController.show("Crew")
	end)
	tiles.Goals.Activated:Connect(function()
		CompanyController.show("Goals")
	end)
	tiles.Settings.Activated:Connect(function()
		CompanyController.show("Settings")
	end)
	tiles.Shop.Activated:Connect(function()
		ShopController.show()
	end)
	hud.moreMoneyButton.Activated:Connect(function()
		ShopController.show("Cash")
	end)
	hud.jobsButton.Activated:Connect(ContractController.openBoard)
	hud.baseButton.Activated:Connect(ContractController.goToBase)

	local toastCount = 0
	local toasts: { GuiObject } = {}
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
