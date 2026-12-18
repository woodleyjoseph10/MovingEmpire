--!strict
-- Drives the player's own truck while they sit in its VehicleSeat. The server gives the
-- driver network ownership; this sets the drive constraint targets each physics step from
-- the seat's throttle/steer (VehicleSeat input works on keyboard, gamepad and touch).
-- The server still enforces speed limits and access.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Driving = require(ReplicatedStorage.Shared.Logic.Driving)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local localPlayer = Players.LocalPlayer

local VehicleController = {}

type Session = {
	seat: VehicleSeat,
	chassis: BasePart,
	drive: LinearVelocity,
	steer: AngularVelocity,
	config: Vehicles.VehicleDefinition,
	speed: number,
}

local session: Session? = nil
local engine: Sfx.Player? = nil

local function beginSession(seat: VehicleSeat): Session?
	local model = seat:FindFirstAncestorWhichIsA("Model")
	if model == nil or model:GetAttribute("OwnerUserId") ~= localPlayer.UserId then
		return nil
	end
	local vehicleId = model:GetAttribute("VehicleId")
	local baseConfig = if type(vehicleId) == "string" then Vehicles.get(vehicleId) else nil
	-- Company speed bonuses (set by the server, which also checks speeds against them).
	local multiplier = model:GetAttribute("SpeedMultiplier")
	local config: Vehicles.VehicleDefinition? = nil
	if baseConfig then
		local scaled = table.clone(baseConfig)
		if type(multiplier) == "number" and multiplier >= 1 and multiplier <= 2 then
			scaled.maxSpeed *= multiplier
			scaled.reverseSpeed *= multiplier
			scaled.acceleration *= multiplier
		end
		config = scaled
	end
	local chassis = model:FindFirstChild("Chassis")
	local drive = chassis and chassis:FindFirstChild("Drive")
	local steer = chassis and chassis:FindFirstChild("Steer")
	if
		config == nil
		or chassis == nil
		or not chassis:IsA("BasePart")
		or drive == nil
		or not drive:IsA("LinearVelocity")
		or steer == nil
		or not steer:IsA("AngularVelocity")
	then
		return nil
	end
	return {
		seat = seat,
		chassis = chassis,
		drive = drive,
		steer = steer,
		config = config,
		speed = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector),
	}
end

local function endSession()
	local current = session
	session = nil
	if current then
		current.drive.PlaneVelocity = Vector2.zero
		current.steer.AngularVelocity = Vector3.zero
	end
	if engine then
		Sfx.stop(engine)
	end
end

local function onSeatChanged(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	endSession()
	if seat and seat:IsA("VehicleSeat") then
		session = beginSession(seat)
		if session and engine then
			Sfx.play(engine)
		end
	end
end

local function step(dt: number)
	local current = session
	if current == nil then
		return
	end
	if current.seat.Occupant == nil or current.chassis.Parent == nil then
		endSession()
		return
	end
	local speed, yawRate =
		Driving.step(current.speed, current.seat.ThrottleFloat, current.seat.SteerFloat, dt, current.config)
	current.speed = speed
	current.drive.PlaneVelocity = Vector2.new(speed, 0)
	current.steer.AngularVelocity = Vector3.new(0, yawRate, 0)
	if engine then
		engine.audio.PlaybackSpeed = 0.8 + math.abs(speed) / current.config.maxSpeed * 0.7
	end
end

function VehicleController.start()
	engine = Sfx.create("Engine", Sounds.EngineLoop, 0.35, true)
	local function onCharacter(character: Model)
		endSession()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
				onSeatChanged(humanoid)
			end)
			onSeatChanged(humanoid)
		end
	end
	localPlayer.CharacterAdded:Connect(onCharacter)
	if localPlayer.Character then
		task.spawn(onCharacter, localPlayer.Character)
	end
	RunService.PreSimulation:Connect(step)
end

return VehicleController
