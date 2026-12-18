--!strict
-- Studio multiplayer test driver (client side). Not part of the game: it is installed into a
-- running Studio test client (Test > Clients and Servers) as LocalPlayer._MPDrive by the
-- test tooling, and runs only there. Every action goes through the game's real client ->
-- server remotes or the server's own ProximityPrompt, so the server validates it exactly as
-- it validates a player; nothing here can change server state directly.
--
-- Truck driving sets the VehicleSeat's ThrottleFloat/SteerFloat (what keyboard input sets),
-- so the game's own VehicleController and the server's speed checks run unchanged.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild(Net.FOLDER_NAME)

local Driver = {}

function Driver.furniture(args: { [string]: unknown })
	(remotes:WaitForChild("FurnitureAction") :: RemoteEvent):FireServer(args)
end

function Driver.contract(args: { [string]: unknown })
	(remotes:WaitForChild("ContractAction") :: RemoteEvent):FireServer(args)
end

function Driver.root(): BasePart
	local character = player.Character :: Model
	return character:WaitForChild("HumanoidRootPart") :: BasePart
end

-- Walk-free reposition of the local character (the client owns its character's physics).
function Driver.teleport(position: Vector3, lookAt: Vector3?)
	local at = position + Vector3.new(0, 3, 0)
	local target = lookAt or (at + Vector3.new(0, 0, -1))
	local flat = Vector3.new(target.X, at.Y, target.Z)
	local character = player.Character :: Model
	character:PivotTo(CFrame.lookAt(at, if (flat - at).Magnitude > 0.01 then flat else at + Vector3.zAxis))
	Driver.root().AssemblyLinearVelocity = Vector3.zero
end

function Driver.item(prefix: string): Model?
	for _, model in (Workspace:WaitForChild("Furniture")):GetChildren() do
		local id = model:GetAttribute("ItemId")
		if type(id) == "string" and string.sub(id, 1, #prefix) == prefix then
			return model :: Model
		end
	end
	return nil
end

function Driver.itemsOf(userId: number): { Model }
	local result: { Model } = {}
	for _, model in (Workspace:WaitForChild("Furniture")):GetChildren() do
		if model:GetAttribute("OwnerUserId") == userId then
			table.insert(result, model :: Model)
		end
	end
	table.sort(result, function(a: Model, b: Model): boolean
		return (a:GetAttribute("ItemId") :: string) < (b:GetAttribute("ItemId") :: string)
	end)
	return result
end

function Driver.truckOf(userId: number): Model?
	for _, model in (Workspace:WaitForChild("Vehicles")):GetChildren() do
		if model:GetAttribute("OwnerUserId") == userId then
			return model :: Model
		end
	end
	return nil
end

-- Triggers the server's Drive prompt on a truck (as pressing F does).
function Driver.pressDrive(truck: Model): boolean
	local prompt = truck:FindFirstChild("DrivePrompt", true)
	if prompt == nil or not prompt:IsA("ProximityPrompt") then
		return false
	end
	prompt:InputHoldBegin()
	task.wait(0.1)
	prompt:InputHoldEnd()
	return true
end

function Driver.seat(): VehicleSeat?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = humanoid and humanoid.SeatPart
	if part and part:IsA("VehicleSeat") then
		return part
	end
	return nil
end

function Driver.leaveSeat()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Jump = true
	end
end

-- Drives the seated truck through `waypoints` (XZ only) with throttle and steering input.
-- Returns true once the last waypoint is reached, false on timeout or losing the seat.
function Driver.drive(waypoints: { Vector3 }, timeout: number?, cruise: number?): boolean
	local seat = Driver.seat()
	if seat == nil then
		return false
	end
	local chassis = (seat.Parent :: Instance):FindFirstChild("Chassis") or seat.Parent
	local deadline = os.clock() + (timeout or 60)
	local index = 1
	local done = false
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local current = Driver.seat()
		if current ~= seat or os.clock() > deadline then
			seat.ThrottleFloat, seat.SteerFloat = 0, 0
			connection:Disconnect()
			return
		end
		local base = chassis :: BasePart
		local position = base.Position
		local target = waypoints[index]
		local offset = Vector3.new(target.X - position.X, 0, target.Z - position.Z)
		local last = index == #waypoints
		if offset.Magnitude < (if last then 4 else 7) then
			if last then
				seat.ThrottleFloat, seat.SteerFloat = 0, 0
				if base.AssemblyLinearVelocity.Magnitude < 1 then
					done = true
					connection:Disconnect()
				else
					seat.ThrottleFloat = -1 -- brake
				end
				return
			end
			index += 1
			return
		end
		local look = base.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z).Unit
		local want = offset.Unit
		local angle = math.atan2(forward:Cross(want).Y, forward:Dot(want))
		seat.SteerFloat = math.clamp(-angle * 2.5, -1, 1)
		local speed = base.AssemblyLinearVelocity.Magnitude
		local limit = if last then math.max(6, offset.Magnitude * 0.6) else (cruise or 28)
		if math.abs(angle) > 0.6 then
			limit = math.min(limit, 10)
		end
		seat.ThrottleFloat = if speed < limit then 1 elseif speed > limit + 4 then -1 else 0
	end)
	while connection.Connected do
		task.wait(0.1)
	end
	return done
end

return Driver
