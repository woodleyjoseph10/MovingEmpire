--!strict
-- Covers the screen until the company is loaded and the player's character stands: without it a new player's first
-- seconds are an empty view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local StateController = require(script.Parent.StateController)
local Tips = require(ReplicatedStorage.Shared.Config.Tips)
local Widgets = require(script.Parent.Parent.UI.Widgets)

-- Never longer than this, whatever is missing.
local LONGEST = 25
local ROAD = 340

local LoadingController = {}

function LoadingController.create(parent: Instance): (ScreenGui, (t: number) -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Loading"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 30
	local back = Instance.new("ImageLabel")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Widgets.COLORS.panel
	back.BorderSizePixel = 0
	back.Parent = gui
	Widgets.pattern(back, "quilt", 44, 0.6)
	local function line(text: string, size: number, y: number, color: Color3?): TextLabel
		local label = Widgets.inline(back, text, size, color)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0.5, y)
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	line("MOVING EMPIRE", if Widgets.isCompact() then 50 else 76, -76, Widgets.COLORS.gold)
	local state = line("Opening your company…", 22, 66)
	line(Tips[math.random(#Tips)], if Widgets.isCompact() then 15 else 18, 104, Widgets.COLORS.muted)
	local road = Instance.new("Frame")
	road.Name = "Road"
	road.AnchorPoint = Vector2.new(0.5, 0)
	road.Position = UDim2.new(0.5, 0, 0.5, 28)
	road.Size = UDim2.fromOffset(ROAD, 6)
	road.BackgroundColor3 = Widgets.COLORS.outline
	road.Parent = back
	Widgets.corner(road, 3)
	local truck = Widgets.icon(road, "truck", 64)
	truck.AnchorPoint = Vector2.new(0.5, 1)
	gui.Parent = parent
	return gui,
		function(t: number)
			-- The picture faces left.
			truck.Position = UDim2.new(1 - (t * 0.45) % 1, 0, 0, 4 + math.sin(t * 16) * 1.5)
			state.Text = "Opening your company" .. string.rep(".", math.floor(t * 2) % 4)
		end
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
			local character = player.Character
			local ready = StateController.get() ~= nil
				and character ~= nil
				and character:FindFirstChild("HumanoidRootPart") ~= nil
		until ready or os.clock() - began > LONGEST
		task.wait(0.4) -- the camera finds the character
		local group = Instance.new("CanvasGroup")
		group.Size, group.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		for _, child in gui:GetChildren() do
			child.Parent = group
		end
		group.Parent = gui
		TweenService:Create(group, TweenInfo.new(0.4), { GroupTransparency = 1 }):Play()
		task.wait(0.4)
		frames:Disconnect()
		gui:Destroy()
	end)
end

return LoadingController
