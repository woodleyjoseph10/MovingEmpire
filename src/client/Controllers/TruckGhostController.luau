--!strict
-- A truck between the camera and your character turns see-through. Nothing else keeps the camera out: the bodies are for
-- show only (VehicleSystem), so behind a closed door you would see the inside of the truck and not yourself.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GHOST = 0.85
-- Of the way there per second.
local SPEED = 8
-- Of the size of the body, so that standing right beside a truck does not count.
local INSIDE = 0.9

local TruckGhostController = {}

-- Whether the line from `a` to `b` goes through the box.
function TruckGhostController.crosses(cframe: CFrame, size: Vector3, a: Vector3, b: Vector3): boolean
	local from = cframe:PointToObjectSpace(a)
	local way = cframe:PointToObjectSpace(b) - from
	local enter: number = 0
	local leave: number = 1
	for _, axis in { "X", "Y", "Z" } do
		local start: number, step: number = (from :: any)[axis], (way :: any)[axis]
		local half: number = (size :: any)[axis] / 2
		if math.abs(step) < 1e-6 then -- runs along this side
			if math.abs(start) > half then
				return false
			end
			continue
		end
		local one: number, two: number = (-half - start) / step, (half - start) / step
		enter = math.max(enter, math.min(one, two))
		leave = math.min(leave, math.max(one, two))
	end
	return enter < leave
end

function TruckGhostController.start()
	local vehicles = Workspace:WaitForChild("Vehicles")
	local shown: { [BasePart]: number } = {}
	RunService.PreRender:Connect(function(dt: number)
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local head = character and character:FindFirstChild("Head")
		local eye = Workspace.CurrentCamera.CFrame.Position
		local walking = humanoid ~= nil and humanoid.SeatPart == nil
		for _, truck in vehicles:GetChildren() do
			local body = truck:FindFirstChild("Body")
			if not (body and body:IsA("BasePart")) then
				continue
			end
			local hides = walking
				and head ~= nil
				and head:IsA("BasePart")
				and TruckGhostController.crosses(body.CFrame, body.Size * INSIDE, eye, head.Position)
			local goal = if hides then GHOST else 0
			local now = shown[body] or 0
			if now == goal then
				continue
			end
			now += math.clamp(goal - now, -SPEED * dt, SPEED * dt)
			shown[body] = now
			body.LocalTransparencyModifier = now
			for _, part in body:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = now
				end
			end
		end
		for body in shown do
			if body.Parent == nil then
				shown[body] = nil
			end
		end
	end)
end

return TruckGhostController
