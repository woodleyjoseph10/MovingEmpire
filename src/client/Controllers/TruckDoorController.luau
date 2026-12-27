--!strict
-- Rolls the back doors of all trucks up and down (Shared.Util.TruckDoor) as the server's `DoorOpen` on them says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local TruckDoor = require(ReplicatedStorage.Shared.Util.TruckDoor)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local ROLL_SECONDS = 0.9
local HEAR_DISTANCE = 60

-- The recording is longer: it stops with the door.
local SOUND_SECONDS = ROLL_SECONDS + 0.35

-- How far each door is open right now (0 to 1), before easing.
local shown: { [Instance]: number } = {}

local TruckDoorController = {}

local function pose(body: BasePart, folder: Instance, door: Vehicles.Door, open: number)
	for index = 1, TruckDoor.SLATS do
		local slat = folder:FindFirstChild(`Slat{index}`)
		local weld = slat and slat:FindFirstChild("Hang")
		if slat and slat:IsA("BasePart") and weld and weld:IsA("Weld") then
			local at, hidden = TruckDoor.pose(body.Size, door, index, open)
			weld.C0 = at
			slat.Transparency = if hidden then 1 else 0
			if index == 1 then
				local handle = folder:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					handle.Transparency = slat.Transparency
				end
			end
		end
	end
end

function TruckDoorController.start()
	local vehicles = Workspace:WaitForChild("Vehicles")
	local sound = Sfx.create("TruckDoor", Sounds.TruckDoor, 0.5)
	local soundEnds = 0
	RunService.PreRender:Connect(function(dt: number)
		if soundEnds > 0 and os.clock() > soundEnds then
			soundEnds = 0
			Sfx.stop(sound)
		end
		for _, truck in vehicles:GetChildren() do
			local body = truck:FindFirstChild("Body")
			local folder = body and body:FindFirstChild("Door")
			local vehicle = Vehicles.get(truck:GetAttribute("VehicleId") :: any)
			if not (body and body:IsA("BasePart") and folder and vehicle and vehicle.door) then
				continue
			end
			local goal = if truck:GetAttribute("DoorOpen") == true then 1 else 0
			local now = shown[folder]
			if now == goal then
				continue
			end
			if now == nil then
				now = goal -- a truck that just came into view is simply as it is
				folder.Destroying:Once(function()
					shown[folder] = nil
				end)
			else
				local camera = Workspace.CurrentCamera
				if (now == 0 or now == 1) and (camera.CFrame.Position - body.Position).Magnitude < HEAR_DISTANCE then
					Sfx.play(sound)
					soundEnds = os.clock() + SOUND_SECONDS
				end
				now = math.clamp(now + math.sign(goal - now) * dt / ROLL_SECONDS, 0, 1)
			end
			shown[folder] = now
			local eased = TweenService:GetValue(now, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			pose(body, folder, vehicle.door, eased)
		end
	end)
end

return TruckDoorController
