--!strict
-- Trucks at speed stir up the street: leaves when it is dry, spray in the rain. Local only, for the nearest trucks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AirController = require(script.Parent.AirController)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local LifeController = require(script.Parent.LifeController)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Wake = { leaves: ParticleEmitter, spray: ParticleEmitter }
type Near = { truck: Model, away: number }

local INTERVAL = 0.2
local TRUCKS, RANGE = 2, 150
-- Of the effect above the road.
local HEIGHT = 0.8
local LEAVES: AirController.Look = {
	Texture = "rbxasset://textures/whiteCircle.png",
	Lifetime = NumberRange.new(0.9, 1.6),
	Speed = NumberRange.new(4, 10),
	SpreadAngle = Vector2.new(50, 50),
	Size = NumberSequence.new(0.24),
	Squash = NumberSequence.new(0.55),
	RotSpeed = NumberRange.new(-260, 260),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Color = ColorSequence.new(Color3.fromRGB(150, 112, 44), Color3.fromRGB(140, 78, 38)),
	Acceleration = Vector3.new(0, -5, 0),
	Drag = 1.2,
}
local SPRAY: AirController.Look = {
	Lifetime = NumberRange.new(0.7, 1.1),
	Speed = NumberRange.new(3, 7),
	SpreadAngle = Vector2.new(60, 60),
	Size = NumberSequence.new(1.6, 5),
	Transparency = NumberSequence.new(0.3, 1),
	Color = ColorSequence.new(Color3.fromRGB(214, 228, 244)),
	Acceleration = Vector3.new(0, -7, 0),
}

local wakes: { [Instance]: Wake } = {}

local TruckAirController = {}

-- Leaves and spray per second behind a truck; full at twice the speed where it starts.
function TruckAirController.rates(speed: number, rain: number, most: number): (number, number)
	if speed < CityLife.WAKE_SPEED then
		return 0, 0
	end
	local rate = most * math.min(speed / (CityLife.WAKE_SPEED * 2), 1)
	return if rain == 0 then rate else 0, rate * rain
end

-- The emitters behind this truck; nil for one that has no tailgate (yet).
function TruckAirController.wake(truck: Instance): Wake?
	local found = wakes[truck]
	if found then
		return found
	end
	local tailgate = truck:FindFirstChild("Tailgate", true)
	if tailgate == nil or not tailgate:IsA("Attachment") then
		return nil
	end
	-- An attachment, not a part: a part would add to the weight of the truck you drive.
	local at = Instance.new("Attachment")
	at.Name = "Wake"
	at.Parent = tailgate.Parent
	at.WorldPosition = Vector3.new(tailgate.WorldPosition.X, HEIGHT, tailgate.WorldPosition.Z)
	local wake = { leaves = AirController.emitter(LEAVES, at), spray = AirController.emitter(SPRAY, at) }
	wake.leaves.Rate, wake.spray.Rate = 0, 0
	wakes[truck] = wake
	return wake
end

function TruckAirController.look(vehicles: Instance, eye: Vector3, rain: number, most: number)
	local near: { Near } = {}
	for _, truck in vehicles:GetChildren() do
		if truck:IsA("Model") then
			local away = (truck:GetPivot().Position - eye).Magnitude
			if away < RANGE then
				table.insert(near, { truck = truck, away = away })
			end
		end
	end
	table.sort(near, function(a: Near, b: Near): boolean
		return a.away < b.away
	end)
	local busy: { [Instance]: boolean } = {}
	for index = 1, math.min(#near, TRUCKS) do
		local truck = near[index].truck
		local wake, root = TruckAirController.wake(truck), truck.PrimaryPart
		if wake and root then
			busy[truck] = true
			wake.leaves.Rate, wake.spray.Rate =
				TruckAirController.rates(root.AssemblyLinearVelocity.Magnitude, rain, most)
		end
	end
	for truck, wake in wakes do
		if truck.Parent == nil then
			wakes[truck] = nil
		elseif not busy[truck] then
			wake.leaves.Rate, wake.spray.Rate = 0, 0
		end
	end
end

function TruckAirController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local rate = if UserInputService.TouchEnabled then CityLife.WAKE_RATE_TOUCH else CityLife.WAKE_RATE
	while true do
		local vehicles, camera = Workspace:FindFirstChild("Vehicles"), Workspace.CurrentCamera
		if vehicles and camera then
			local rain = Weather.rain(Workspace:GetServerTimeNow())
			TruckAirController.look(vehicles, camera.CFrame.Position, rain, LifeController.cap(rate))
		end
		task.wait(INTERVAL)
	end
end

return TruckAirController
