--!strict
-- Shows the player's money and server notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Hud = require(script.Parent.Parent.UI.Hud)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

local MONEY: Types.StateSection = "money"

local TOAST_SECONDS = 4
local MAX_TOASTS = 4

local HudController = {}

function HudController.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hud = Hud.create(playerGui)

	local function render()
		local state = StateController.get()
		hud.moneyLabel.Text = if state then Hud.formatMoney(state.money) else "Loading…"
	end

	StateController.Changed:Connect(function(_state, sections)
		if table.find(sections, MONEY) then
			render()
		end
	end)
	render()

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
