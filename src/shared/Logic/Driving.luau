--!strict
-- Pure arcade driving model: integrates speed from throttle and gives a yaw rate from steer.
-- The driver's client runs it every frame; the server only enforces speed limits.

local Vehicles = require(script.Parent.Parent.Config.Vehicles)

local Driving = {}

-- Share of acceleration left at top speed: pulling power fades as the truck speeds up.
local TOP_SPEED_PULL = 0.5

-- Moves `value` toward `target` by at most `maxDelta`.
function Driving.approach(value: number, target: number, maxDelta: number): number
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

	local braking = math.abs(speed) > 0.5 and throttle ~= 0 and math.sign(throttle) ~= math.sign(speed)
	local rate: number
	if throttle == 0 then
		rate = config.coastDeceleration
	elseif braking then
		rate = config.braking -- pressing against the direction of travel brakes
	elseif throttle > 0 then
		local fraction = math.clamp(math.abs(speed) / config.maxSpeed, 0, 1)
		rate = config.acceleration * (1 - (1 - TOP_SPEED_PULL) * fraction * fraction)
	else
		rate = config.reverseAcceleration
	end

	local newSpeed = Driving.approach(speed, target, rate * dt)
	-- Braking stops the truck; it only starts the other way on a later step.
	if braking and math.sign(newSpeed) ~= math.sign(speed) then
		newSpeed = 0
	end

	-- Yaw is limited by the turning circle at low speed and calms down toward top speed;
	-- steering reverses when backing up like a real vehicle.
	local absSpeed = math.abs(newSpeed)
	local calm = 1 - (1 - config.highSpeedSteer) * math.clamp(absSpeed / config.maxSpeed, 0, 1)
	local maxYaw = math.min(config.turnRate * calm, absSpeed / config.turnRadius)
	local direction = if newSpeed < 0 then -1 else 1
	local yawRate = -steer * maxYaw * direction

	return newSpeed, yawRate
end

return Driving
