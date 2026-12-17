--!strict
-- Pure arcade driving model: integrates speed from throttle and gives a yaw rate from steer.
-- The driver's client runs it every frame; the server only enforces speed limits.

local Vehicles = require(script.Parent.Parent.Config.Vehicles)

local Driving = {}

local function approach(value: number, target: number, maxDelta: number): number
	if value < target then
		return math.min(value + maxDelta, target)
	end
	return math.max(value - maxDelta, target)
end

-- Returns the new forward speed (studs/s, negative = reverse) and yaw rate (radians/s,
-- positive = turning left, i.e. counter-clockwise seen from above).
-- throttle and steer are in [-1, 1] (VehicleSeat.ThrottleFloat / SteerFloat).
function Driving.step(
	speed: number,
	throttle: number,
	steer: number,
	dt: number,
	config: Vehicles.VehicleDefinition
): (number, number)
	throttle = math.clamp(throttle, -1, 1)
	steer = math.clamp(steer, -1, 1)

	local target: number
	if throttle > 0 then
		target = config.maxSpeed * throttle
	elseif throttle < 0 then
		target = -config.reverseSpeed * -throttle
	else
		target = 0
	end

	local rate: number
	if throttle == 0 then
		rate = config.coastDeceleration
	elseif math.abs(speed) > 0.5 and math.sign(throttle) ~= math.sign(speed) then
		rate = config.braking -- pressing against the direction of travel brakes
	else
		rate = config.acceleration
	end

	local newSpeed = approach(speed, target, rate * dt)

	-- Steering needs some speed, and reverses when backing up like a real vehicle.
	local grip = math.clamp(math.abs(newSpeed) / 8, 0, 1)
	local direction = if newSpeed < 0 then -1 else 1
	local yawRate = -steer * config.turnRate * grip * direction

	return newSpeed, yawRate
end

return Driving
