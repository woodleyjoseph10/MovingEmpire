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
local Widgets = require(script.Parent.Parent.UI.Widgets)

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

-- A one-shot burst of gold and green confetti around the player's character.
local CONFETTI_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 215, 90)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 230, 140)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
})

local function celebrate()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "JobConfetti"
	emitter.Color = CONFETTI_COLORS
	emitter.Size = NumberSequence.new(0.35)
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = NumberRange.new(14, 24)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Acceleration = Vector3.new(0, -25, 0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Enabled = false
	emitter.Parent = root
	emitter:Emit(60)
	task.delay(3, function()
		emitter:Destroy()
	end)
end

-- A short burst around the character that marks an action: a dust puff when an item goes into
-- the truck, green sparkles when one lands on the drop-off pad.
local function burst(color: Color3, count: number, speed: number)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(0.5, 0.9)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.LightEmission = 0.3
	emitter.Enabled = false
	emitter.Parent = root
	emitter:Emit(count)
	task.delay(1.5, function()
		emitter:Destroy()
	end)
end

function FeedbackController.start()
	local pickup = Sfx.create("Pickup", Sounds.BoxPickup, 0.8)
	local place = Sfx.create("Place", Sounds.BoxPlace, 0.8)
	local delivered = Sfx.create("Delivered", Sounds.Delivered, 0.7)
	local payment = Sfx.create("Payment", Sounds.Payment, 0.8)
	local click = Sfx.create("UiClick", Sounds.UiClick, 0.5)
	Widgets.setClickHandler(function()
		Sfx.play(click)
	end)
	-- Quiet neighbourhood bed under everything (follows the SFX volume setting).
	local ambience = Sfx.create("Ambience", Sounds.Ambience, 0.25, true)
	Sfx.play(ambience)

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
		if current.loaded > before.loaded and current.state ~= "Unloading" then
			local text = if current.loaded >= current.total
				then "Truck loaded! Time to drive."
				else `Loaded {current.loaded}/{current.total}`
			showBanner(text, Color3.fromRGB(200, 225, 255))
			burst(Color3.fromRGB(235, 225, 205), 14, 8)
		end
		if current.delivered > before.delivered and current.state ~= "Completed" then
			Sfx.play(delivered)
			showBanner(`Delivered {current.delivered}/{current.total}`, Color3.fromRGB(255, 225, 140))
			burst(Color3.fromRGB(120, 230, 140), 20, 10)
		end
		if current.state == "Completed" and before.state ~= "Completed" then
			Sfx.play(delivered)
			Sfx.play(payment)
			showBanner(`Job complete! +${current.payout} · +{current.xp} XP`, Color3.fromRGB(120, 230, 140))
			celebrate()
		end
	end)

	-- Level-ups and goal rewards get a chime (the HUD shows the banner and the toast).
	local shownLevel: number? = nil
	local shownGoals: number? = nil
	StateController.Changed:Connect(function(state, sections)
		if table.find(sections, "company" :: Types.StateSection) then
			if shownLevel and state.company.level > shownLevel then
				Sfx.play(delivered)
			end
			shownLevel = state.company.level
		end
		if table.find(sections, "business" :: Types.StateSection) then
			if shownGoals and state.business.objectivesDone > shownGoals then
				Sfx.play(payment)
			end
			shownGoals = state.business.objectivesDone
		end
	end)
	local state = StateController.get()
	if state then
		Sfx.setMasterVolume(state.settings.sfxVolume)
	end
end

return FeedbackController
