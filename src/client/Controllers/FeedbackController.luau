--!strict
-- Sounds and the success banner, derived from changes in the mirrored contract state (so
-- they only play for things the server confirmed).

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Hud = require(script.Parent.Parent.UI.Hud)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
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

-- The burst for a finished job: gold and green confetti, or the effect the player wears (Shared.Config.Looks).
local CONFETTI_COLORS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 215, 90)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 230, 140)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
})

type Burst = {
	image: string?,
	size: number,
	color: ColorSequence?,
	count: number,
	speed: NumberRange,
	fall: number,
	-- Start this high above the player.
	above: number?,
	-- Comes this many times, one after the other.
	times: number?,
	-- Fireworks: every burst has its own colour and place.
	colors: { Color3 }?,
}
local BURST_GAP = 0.45
local EFFECTS: { [string]: Burst } = {
	Confetti = { size = 0.35, color = CONFETTI_COLORS, count = 60, speed = NumberRange.new(14, 24), fall = 25 },
	EffectBoxes = {
		image = Icons.LIST.boxes.image,
		size = 1.5,
		count = 26,
		speed = NumberRange.new(16, 26),
		fall = 34,
	},
	EffectMoney = {
		image = Icons.LIST.money.image,
		size = 1.3,
		count = 14,
		speed = NumberRange.new(2, 7),
		fall = 9,
		above = 9,
		times = 4,
	},
	EffectCrowns = {
		image = Icons.LIST.crown.image,
		size = 1.5,
		count = 26,
		speed = NumberRange.new(16, 26),
		fall = 34,
	},
	EffectGold = {
		size = 0.9,
		colors = {
			Color3.fromRGB(255, 176, 0),
			Color3.fromRGB(255, 214, 90),
			Color3.fromRGB(255, 176, 0),
			Color3.fromRGB(255, 236, 170),
		},
		count = 90,
		speed = NumberRange.new(3, 10),
		fall = 14,
		above = 9,
		times = 4,
	},
	EffectFireworks = {
		size = 1.8,
		colors = {
			Color3.fromRGB(255, 60, 140),
			Color3.fromRGB(40, 130, 255),
			Color3.fromRGB(255, 170, 0),
			Color3.fromRGB(150, 60, 255),
			Color3.fromRGB(40, 190, 90),
		},
		count = 80,
		speed = NumberRange.new(13, 16),
		fall = 6,
		above = 8,
		times = 5,
	},
}

local function playBurst(root: BasePart, effect: Burst, index: number)
	local color = if effect.colors then effect.colors[index] else nil
	local place = Instance.new("Attachment")
	place.Name = "JobEffect"
	place.Position = Vector3.new(if color then math.random(-5, 5) else 0, effect.above or 0, 0)
	local emitter = Instance.new("ParticleEmitter")
	if effect.image then
		emitter.Texture = effect.image
	end
	if effect.color then
		emitter.Color = effect.color
	end
	emitter.Size = NumberSequence.new(effect.size)
	if color then
		emitter.Color = ColorSequence.new(color)
		emitter.Size = NumberSequence.new(effect.size, 0)
		emitter.LightInfluence = 0
		emitter.Brightness = 1.5
		emitter.Drag = 2
	end
	emitter.Lifetime = NumberRange.new(1.2, 2)
	emitter.Speed = effect.speed
	local spread = if effect.above then 180 else 60
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Acceleration = Vector3.new(0, -effect.fall, 0)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Enabled = false
	emitter.Parent = place
	place.Parent = root
	if effect.image then
		-- A picture that is not loaded yet would show nothing.
		ContentProvider:PreloadAsync({ emitter })
	end
	emitter:Emit(effect.count)
	Debris:AddItem(place, 2.5)
end

function FeedbackController.celebrate(character: Model?, id: string?)
	local effect = EFFECTS[id or ""] or EFFECTS.Confetti
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	task.spawn(function()
		for index = 1, effect.times or 1 do
			playBurst(root, effect, index)
			task.wait(BURST_GAP)
		end
	end)
end

-- Everybody sees the effect of whoever finished a job.
local function watch(player: Player)
	local done = player:GetAttribute("JobsDone")
	player:GetAttributeChangedSignal("JobsDone"):Connect(function()
		local now = player:GetAttribute("JobsDone")
		if type(done) == "number" and type(now) == "number" and now > done then
			FeedbackController.celebrate(player.Character, player:GetAttribute("JobEffect") :: string?)
		end
		done = now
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

local POP = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- The item's share of the pay floats up from the back of the truck. The money itself comes when the job is done.
local function popShare(job: Types.ContractView)
	local vehicles = Workspace:FindFirstChild("Vehicles")
	for _, truck in if vehicles then vehicles:GetChildren() else {} do
		local chassis = truck:GetAttribute("TruckId") == job.truckId and truck:FindFirstChild("Chassis")
		local tailgate = chassis and chassis:FindFirstChild("Tailgate")
		if not (tailgate and tailgate:IsA("Attachment")) then
			continue
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "LoadPop"
		gui.Adornee, gui.AlwaysOnTop, gui.ResetOnSpawn = tailgate, true, false
		gui.Size = UDim2.fromOffset(280, 64)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		local group = Instance.new("CanvasGroup")
		group.Size, group.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		group.Parent = gui
		local money = ContractLogic.itemShare(job.payout, job.total, job.loaded)
		local xp = ContractLogic.itemShare(job.xp, job.total, job.loaded)
		for index, text in { `+{Hud.formatMoney(money)} · +{xp} XP`, "paid on delivery" } do
			local label = Widgets.label(group, text, if index == 1 then 30 else 17, true)
			label.TextColor3 = if index == 1 then Widgets.COLORS.gold else Widgets.COLORS.text
			label.TextXAlignment = Enum.TextXAlignment.Center
			label.AutomaticSize = Enum.AutomaticSize.None
			label.Position = UDim2.fromOffset(0, if index == 1 then 2 else 38)
			label.Size = UDim2.new(1, 0, 0, if index == 1 then 34 else 22)
			local edge = Instance.new("UIStroke")
			edge.Thickness, edge.Color = 2, Color3.fromRGB(20, 26, 44)
			edge.Parent = label
			if index == 1 then
				label.FontFace = Widgets.FONTS.display
			end
		end
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		TweenService:Create(gui, POP, { StudsOffsetWorldSpace = Vector3.new(0, 8, 0) }):Play()
		TweenService:Create(group, TweenInfo.new(0.5, POP.EasingStyle, POP.EasingDirection, 0, false, 1.1), {
			GroupTransparency = 1,
		}):Play()
		task.delay(1.7, function()
			gui:Destroy()
		end)
	end
end

function FeedbackController.start()
	local pickup = Sfx.create("Pickup", Sounds.BoxPickup, 0.8)
	local place = Sfx.create("Place", Sounds.BoxPlace, 0.8)
	local delivered = Sfx.create("Delivered", Sounds.Delivered, 0.7)
	-- The same chime, shorter and brighter, for an item that is on the truck.
	local loaded = Sfx.create("Loaded", Sounds.Delivered, 0.4)
	loaded.audio.PlaybackSpeed = 1.5
	local payment = Sfx.create("Payment", Sounds.Payment, 0.8)
	local click = Sfx.create("UiClick", Sounds.UiClick, 0.5)
	Widgets.setClickHandler(function()
		Sfx.play(click)
	end)

	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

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
			Sfx.play(loaded)
			popShare(current)
		end
		if current.delivered > before.delivered and current.state ~= "Completed" then
			Sfx.play(delivered)
			showBanner(`Delivered {current.delivered}/{current.total}`, Color3.fromRGB(255, 225, 140))
			burst(Color3.fromRGB(120, 230, 140), 20, 10)
		end
		if current.state == "Completed" and before.state ~= "Completed" then
			Sfx.play(delivered)
			Sfx.play(payment)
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
