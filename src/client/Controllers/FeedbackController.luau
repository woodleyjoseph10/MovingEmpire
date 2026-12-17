--!strict
-- Sounds and the success banner, derived from changes in the mirrored contract state (so
-- they only play for things the server confirmed).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)

local FeedbackController = {}

local function findBanner(): TextLabel?
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("ContractPanel")
	local banner = gui and gui:FindFirstChild("Banner")
	if banner and banner:IsA("TextLabel") then
		return banner
	end
	return nil
end

local bannerToken = 0

local function showBanner(text: string, color: Color3)
	local banner = findBanner()
	if banner == nil then
		return
	end
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.3
	banner.Size = UDim2.fromOffset(500, 70)
	TweenService:Create(banner, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(600, 80) }):Play()
	task.delay(2.2, function()
		if token == bannerToken then
			TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function FeedbackController.start()
	local pickup = Sfx.create("Pickup", Sounds.BoxPickup, 0.8)
	local place = Sfx.create("Place", Sounds.BoxPlace, 0.8)
	local delivered = Sfx.create("Delivered", Sounds.Delivered, 0.7)
	local payment = Sfx.create("Payment", Sounds.Payment, 0.8)

	local previous: Types.ContractView? = nil

	StateController.Changed:Connect(function(state, sections)
		if table.find(sections, "settings" :: Types.StateSection) then
			Sfx.setMasterVolume(state.settings.sfxVolume)
		end
		if not table.find(sections, "contracts" :: Types.StateSection) then
			return
		end
		local current = state.contracts.active
		local before = previous
		previous = if current then table.clone(current) else nil
		if current == nil or before == nil or before.id ~= current.id then
			return
		end
		if current.carrying and not before.carrying then
			Sfx.play(pickup)
		elseif before.carrying and not current.carrying then
			Sfx.play(place)
		end
		if current.delivered > before.delivered and current.state ~= "Completed" then
			Sfx.play(delivered)
			showBanner(`Delivered {current.delivered}/{current.total}`, Color3.fromRGB(255, 225, 140))
		end
		if current.state == "Completed" and before.state ~= "Completed" then
			Sfx.play(delivered)
			Sfx.play(payment)
			showBanner(`Job complete! +${current.payout}`, Color3.fromRGB(120, 230, 140))
		end
	end)
	local state = StateController.get()
	if state then
		Sfx.setMasterVolume(state.settings.sfxVolume)
	end
end

return FeedbackController
