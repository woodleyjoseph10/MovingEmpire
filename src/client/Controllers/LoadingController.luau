--!strict
-- Covers the screen until the company is loaded and the player's character stands: without it a new player's first
-- seconds are an empty view.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Language = require(script.Parent.Parent.UI.Language)
local LoadTime = require(ReplicatedStorage.Shared.Logic.LoadTime)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local StateController = require(script.Parent.StateController)
local Tips = require(ReplicatedStorage.Shared.Config.Tips)
local Widgets = require(script.Parent.Parent.UI.Widgets)

-- Never longer than this, whatever is missing.
local LONGEST = 25
local ROAD = 360
local OPEN_SECONDS = 0.55

local LoadingController = {}

function LoadingController.create(parent: Instance): (ScreenGui, (t: number) -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Loading"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 30
	-- The closed door of a truck; it rolls up when the game is ready.
	local door = Instance.new("ImageLabel")
	door.Name = "Door"
	door.Size = UDim2.fromScale(1, 1)
	door.BackgroundColor3 = Widgets.COLORS.action
	door.BorderSizePixel = 0
	door.Image = Icons.PICTURES.door
	door.Parent = gui
	local compact = Widgets.isCompact()
	local function line(text: string, size: number, y: number, color: Color3?): TextLabel
		local label = Widgets.inline(door, text, size, color)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, y)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	-- The name in letters until its picture is there.
	local name = line("MOVING EMPIRE", if compact then 50 else 76, 0.36, Widgets.COLORS.gold)
	Widgets.loud(name)
	local logo = Instance.new("ImageLabel")
	logo.Name = "Logo"
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.36)
	logo.Size = UDim2.fromScale(0.62, 0.62)
	logo.SizeConstraint = Enum.SizeConstraint.RelativeYY
	logo.BackgroundTransparency = 1
	logo.Image = Icons.PICTURES.logo
	logo.Parent = door
	local state = line("Opening your company", if compact then 18 else 24, 0.82)
	local tip = Widgets.tape(door, Tips[math.random(#Tips)], if compact then 13 else 17)
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromScale(0.5, 0.905)
	tip.Rotation = -1
	local road = Instance.new("Frame")
	road.Name = "Road"
	road.AnchorPoint = Vector2.new(0.5, 0)
	road.Position = UDim2.fromScale(0.5, 0.765)
	road.Size = UDim2.fromOffset(ROAD, 6)
	road.BackgroundColor3 = Widgets.COLORS.outline
	road.Parent = door
	Widgets.corner(road, 3)
	local truck = Instance.new("ImageLabel")
	truck.Name = "Truck"
	truck.AnchorPoint = Vector2.new(0.5, 0.9)
	truck.Size = UDim2.fromOffset(72, 45)
	truck.BackgroundTransparency = 1
	truck.Image = Icons.PICTURES.mini
	truck.Parent = road
	gui.Parent = parent
	return gui,
		function(t: number)
			name.Visible = not logo.IsLoaded
			truck.Position = UDim2.new((t * 0.45) % 1, 0, 0, 4 + math.sin(t * 16) * 1.5)
			state.Text = Language.text("Opening your company") .. string.rep(".", math.floor(t * 2) % 4)
		end
end

local function canPlay(player: Player): boolean
	local character = player.Character
	return StateController.get() ~= nil and character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
end

function LoadingController.init()
	local player = Players.LocalPlayer
	task.spawn(function()
		local gui, draw = LoadingController.create(player:WaitForChild("PlayerGui"))
		local began = os.clock()
		local frames = RunService.PreRender:Connect(function()
			draw(os.clock() - began)
		end)
		repeat
			task.wait(0.1)
		until canPlay(player) or os.clock() - began > LONGEST
		task.wait(0.4) -- the camera finds the character
		local up = TweenInfo.new(OPEN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(gui:FindFirstChild("Door") :: Frame, up, { Position = UDim2.fromScale(0, -1) }):Play()
		local sound = Sfx.create("LoadingDoor", Sounds.TruckDoor, 0.7)
		sound.audio.PlaybackSpeed = 1.8
		Sfx.play(sound)
		task.wait(OPEN_SECONDS)
		Sfx.stop(sound)
		frames:Disconnect()
		local screen = gui.AbsoluteSize
		gui:Destroy()
		-- The door may have opened because LONGEST was over.
		while not canPlay(player) do
			task.wait(0.1)
		end
		ClientNet.fireLoadReport({
			device = LoadTime.device(
				GuiService:IsTenFootInterface(),
				UserInputService.TouchEnabled,
				UserInputService.KeyboardEnabled,
				screen
			),
		})
	end)
end

return LoadingController
