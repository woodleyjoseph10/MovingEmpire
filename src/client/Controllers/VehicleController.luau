--!strict
-- Drives the player's own truck while they sit in its VehicleSeat. The server gives the
-- driver network ownership; this sets the drive constraint targets each physics step from
-- the seat's throttle/steer (VehicleSeat input works on keyboard, gamepad and touch).
-- The server still enforces speed limits and access.
-- Also the driving feel on this client: smoothed steering and yaw (per-truck weight), the
-- camera (vehicle follow camera, per-truck distance, speed FOV), engine/brake/reverse audio
-- and a controls hint for the current input device.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Driving = require(ReplicatedStorage.Shared.Logic.Driving)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local localPlayer = Players.LocalPlayer

local VehicleController = {}

-- Camera field of view: wider with speed (sense of speed) and when reversing (see around).
local FOV_SPEED_BONUS = 8
local FOV_REVERSE_BONUS = 6
local FOV_RATE = 20
-- Air brake hiss when braking hard from at least this speed (studs/s), at most this often.
local BRAKE_SOUND_SPEED = 12
local BRAKE_SOUND_COOLDOWN = 2
-- The driving model may lead the chassis's real speed by at most this much (studs/s), so a
-- truck stopped by a wall or another truck is not still driven and steered as if at speed.
local SPEED_SLACK = 3
-- Camera distance on foot (studs). In the truck it is the truck's own; players can't zoom.
local WALK_CAMERA = 14

type Session = {
	seat: VehicleSeat,
	humanoid: Humanoid,
	chassis: BasePart,
	drive: LinearVelocity,
	steer: AngularVelocity,
	config: Vehicles.VehicleDefinition,
	speed: number,
	steerInput: number,
	yaw: number,
	load: number,
	wasBraking: boolean,
	baseFov: number,
}

local session: Session? = nil
local engine: Sfx.Player? = nil
local engineStart: Sfx.Player? = nil
local airBrake: Sfx.Player? = nil
local reverseBeep: Sfx.Player? = nil
local lastBrakeSound = 0
local hint: TextLabel? = nil

local HINTS: { [Enum.PreferredInput]: string } = {
	[Enum.PreferredInput.KeyboardAndMouse] = "W / S  drive and brake   ·   A / D  steer   ·   Space  get out",
	[Enum.PreferredInput.Gamepad] = "RT / LT  drive and brake   ·   Left stick  steer   ·   A  get out",
	[Enum.PreferredInput.Touch] = "Thumbstick  drive   ·   Jump  get out",
}

local function updateHint()
	if hint then
		hint.Text = HINTS[UserInputService.PreferredInput] or HINTS[Enum.PreferredInput.KeyboardAndMouse]
	end
end

local function createHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DrivingHint"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local label = Widgets.label(gui, "", 15, true, Widgets.COLORS.text)
	Widgets.onLayout(function(compact: boolean)
		-- Phones: between the thumbstick area (the left 40%) and the jump button.
		label.AnchorPoint = Vector2.new(if compact then 0 else 0.5, 1)
		label.Position = if compact then UDim2.new(0.4, 12, 1, -12) else UDim2.new(0.5, 0, 1, -24)
		label.Size = if compact then UDim2.new(0.6, -122, 0, 28) else UDim2.fromOffset(560, 30)
		label.TextSize = if compact then 14 else 15
	end)
	label.AutomaticSize = Enum.AutomaticSize.None
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.BackgroundTransparency = 0.35
	label.BackgroundColor3 = Widgets.COLORS.panel
	Widgets.corner(label, 8)
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	hint = label
	updateHint()
end

local function setHintVisible(visible: boolean)
	if hint then
		(hint.Parent :: ScreenGui).Enabled = visible
	end
end

local function beginSession(seat: VehicleSeat, humanoid: Humanoid): Session?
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
			scaled.reverseAcceleration *= multiplier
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
		humanoid = humanoid,
		chassis = chassis,
		drive = drive,
		steer = steer,
		config = config,
		speed = chassis.AssemblyLinearVelocity:Dot(chassis.CFrame.LookVector),
		steerInput = 0,
		yaw = 0,
		load = 0,
		wasBraking = false,
		baseFov = Workspace.CurrentCamera.FieldOfView,
	}
end

-- Keeps the camera at one distance: with the nearest and the farthest zoom the same there is no zooming.
local function lockZoom(distance: number)
	-- The nearest may never be above the farthest, not even for a moment.
	if distance > localPlayer.CameraMaxZoomDistance then
		localPlayer.CameraMaxZoomDistance = distance
		localPlayer.CameraMinZoomDistance = distance
	else
		localPlayer.CameraMinZoomDistance = distance
		localPlayer.CameraMaxZoomDistance = distance
	end
end

local function startCamera(current: Session)
	Workspace.CurrentCamera.CameraSubject = current.seat
	lockZoom(current.config.cameraDistance)
end

local function stopCamera(current: Session)
	local camera = Workspace.CurrentCamera
	camera.FieldOfView = current.baseFov
	lockZoom(WALK_CAMERA)
	if camera.CameraSubject == current.seat then
		camera.CameraSubject = current.humanoid
	end
end

local function endSession()
	local current = session
	session = nil
	if current then
		current.drive.PlaneVelocity = Vector2.zero
		current.steer.AngularVelocity = Vector3.zero
		stopCamera(current)
	end
	for _, entry in { engine, reverseBeep } do
		if entry then
			Sfx.stop(entry)
		end
	end
	setHintVisible(false)
	ProximityPromptService.Enabled = true
end

local function onSeatChanged(humanoid: Humanoid)
	local seat = humanoid.SeatPart
	endSession()
	if seat and seat:IsA("VehicleSeat") then
		local current = beginSession(seat, humanoid)
		session = current
		if current then
			startCamera(current)
			ProximityPromptService.Enabled = false -- no "Drive" or other buttons over the road
			setHintVisible(true)
			if engineStart then
				Sfx.play(engineStart)
			end
			if engine then
				Sfx.setLevel(engine, 0.6)
				Sfx.play(engine)
			end
		end
	end
end

-- Engine pitch follows speed and throttle (revs up under load); volume rises with load.
-- Air brake hiss on hard braking, a reverse beeper while backing up.
local function updateAudio(current: Session, throttle: number, braking: boolean, dt: number)
	local config = current.config
	local pulling = throttle ~= 0 and not braking
	current.load = Driving.approach(current.load, if pulling then 1 else 0, 3 * dt)
	if engine then
		local revs = math.clamp(math.abs(current.speed) / config.maxSpeed, 0, 1)
		engine.audio.PlaybackSpeed = config.enginePitch * (0.7 + 0.55 * revs + 0.15 * current.load)
		Sfx.setLevel(engine, 0.6 + 0.4 * current.load)
	end
	if braking and not current.wasBraking and math.abs(current.speed) >= BRAKE_SOUND_SPEED then
		local now = os.clock()
		if airBrake and now - lastBrakeSound >= BRAKE_SOUND_COOLDOWN then
			lastBrakeSound = now
			Sfx.play(airBrake)
		end
	end
	current.wasBraking = braking
	if reverseBeep then
		local reversing = current.speed < -0.5
		if reversing and not reverseBeep.audio.IsPlaying then
			Sfx.play(reverseBeep)
		elseif not reversing and reverseBeep.audio.IsPlaying then
			Sfx.stop(reverseBeep)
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
	local config = current.config
	local throttle = current.seat.ThrottleFloat
	local measured = current.chassis.AssemblyLinearVelocity:Dot(current.chassis.CFrame.LookVector)
	current.speed = math.clamp(current.speed, measured - SPEED_SLACK, measured + SPEED_SLACK)
	-- Steering input and the truck's yaw ease toward their targets: heavier trucks respond slower.
	current.steerInput = Driving.approach(current.steerInput, current.seat.SteerFloat, config.steerResponse * dt)
	local speed, targetYaw = Driving.step(current.speed, throttle, current.steerInput, dt, config)
	local braking = throttle ~= 0 and math.abs(current.speed) > 0.5 and math.sign(throttle) ~= math.sign(current.speed)
	current.speed = speed
	current.yaw = Driving.approach(current.yaw, targetYaw, config.yawResponse * dt)
	current.drive.PlaneVelocity = Vector2.new(speed, 0)
	current.steer.AngularVelocity = Vector3.new(0, current.yaw, 0)

	updateAudio(current, throttle, braking, dt)

	local camera = Workspace.CurrentCamera
	local fovTarget = current.baseFov
		+ FOV_SPEED_BONUS * math.clamp(speed / config.maxSpeed, 0, 1)
		+ (if speed < -0.5 then FOV_REVERSE_BONUS else 0)
	camera.FieldOfView = Driving.approach(camera.FieldOfView, fovTarget, FOV_RATE * dt)
end

function VehicleController.start()
	engine = Sfx.create("Engine", Sounds.EngineLoop, 0.35, true)
	engineStart = Sfx.create("EngineStart", Sounds.EngineStart, 0.3)
	airBrake = Sfx.create("AirBrake", Sounds.AirBrake, 0.25)
	reverseBeep = Sfx.create("ReverseBeep", Sounds.ReverseBeep, 0.18, true)
	createHint()
	lockZoom(WALK_CAMERA)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateHint)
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
