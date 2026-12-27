--!strict
-- Moves the crew at a job smoothly: the server says once where somebody walks, when they set out and how fast
-- (`Walk`, written by Server.World.Npc), and every client puts them there each frame.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WalkPath = require(ReplicatedStorage.Shared.Logic.WalkPath)

type Walk = { text: string, points: { Vector3 }, at: number, speed: number }

local TURN_RATE = 10

local walks: { [Instance]: Walk } = {}

local CrewController = {}

function CrewController.start()
	local people = Workspace:WaitForChild("JobNpcs")
	RunService.PreRender:Connect(function(dt: number)
		for _, model in people:GetChildren() do
			local text = model:GetAttribute("Walk")
			local root = model:FindFirstChild("HumanoidRootPart")
			if type(text) ~= "string" or not (root and root:IsA("BasePart")) then
				walks[model] = nil
				continue
			end
			local walk = walks[model]
			if walk == nil or walk.text ~= text then
				local data = HttpService:JSONDecode(text)
				local points: { Vector3 } = {}
				for _, point in data.points do
					table.insert(points, Vector3.new(point[1], point[2], point[3]))
				end
				walk = { text = text, points = points, at = data.at, speed = data.speed }
				walks[model] = walk
			end
			local place = WalkPath.at(walk.points, (Workspace:GetServerTimeNow() - walk.at) * walk.speed)
			root.CFrame = root.CFrame.Rotation:Lerp(place.Rotation, math.min(TURN_RATE * dt, 1)) + place.Position
		end
		for model in walks do
			if model.Parent == nil then
				walks[model] = nil
			end
		end
	end)
end

return CrewController
