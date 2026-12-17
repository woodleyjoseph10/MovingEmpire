--!strict
-- Shows the player's money, company level and XP progress, and server notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Hud = require(script.Parent.Parent.UI.Hud)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

local MONEY: Types.StateSection = "money"
local COMPANY: Types.StateSection = "company"

local BAR_TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local LEVEL_UP_COLOR = Color3.fromRGB(255, 240, 150)

local TOAST_SECONDS = 4
local MAX_TOASTS = 4

local HudController = {}

function HudController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hud = Hud.create(playerGui)

	local function renderMoney()
		local state = StateController.get()
		hud.moneyLabel.Text = if state then Hud.formatMoney(state.money) else "Loading…"
	end

	local shownLevel: number? = nil
	local function renderCompany()
		local state = StateController.get()
		if state == nil then
			return
		end
		local company = state.company
		hud.levelLabel.Text = Hud.formatLevel(company)
		hud.xpLabel.Text = Hud.formatXp(company)
		local fill = UDim2.fromScale(Hud.xpFraction(company), 1)
		if shownLevel ~= nil and company.level > shownLevel then
			-- Level up (the server also sends a toast): flash the bar and the label.
			hud.xpFill.Size = UDim2.fromScale(1, 1)
			hud.xpFill.BackgroundColor3 = LEVEL_UP_COLOR
			hud.levelLabel.TextColor3 = LEVEL_UP_COLOR
			local flash = TweenService:Create(hud.xpFill, TweenInfo.new(0.8), { BackgroundColor3 = Hud.XP_FILL_COLOR })
			flash:Play()
			TweenService:Create(hud.levelLabel, TweenInfo.new(1.2), { TextColor3 = Color3.new(1, 1, 1) }):Play()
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
	end)
	renderMoney()
	renderCompany()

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
