--!strict
-- What time of day it is, from the server clock alone: every player sees the same sky and nothing is sent.

local Lighting = game:GetService("Lighting")

local TimeOfDay = require(script.Parent.Parent.Config.TimeOfDay)

local DayCycle = {}

DayCycle.LENGTH = 0
for _, beat in TimeOfDay.BEATS do
	DayCycle.LENGTH += beat.hold + beat.change
end

local function mix(from: number | Color3, to: number | Color3, share: number): number | Color3
	if typeof(from) == "Color3" and typeof(to) == "Color3" then
		return from:Lerp(to, share)
	end
	assert(type(from) == "number" and type(to) == "number", "a look mixes numbers and colours only")
	return from + (to - from) * share
end

-- Clock hours run forward only, so dusk becomes morning through a short night.
function DayCycle.blend(from: TimeOfDay.Look, to: TimeOfDay.Look, share: number): TimeOfDay.Look
	local result: TimeOfDay.Look = {}
	for class, properties in from do
		result[class] = {}
		for property, value in properties do
			local target = to[class][property]
			if property == "ClockTime" then
				local start, finish = value :: number, target :: number
				local hours = if finish < start then finish + 24 else finish
				result[class][property] = (start + (hours - start) * share) % 24
			else
				result[class][property] = mix(value, target, share)
			end
		end
	end
	return result
end

-- The look at a server time. The same table comes back for as long as nothing changes.
function DayCycle.at(seconds: number): TimeOfDay.Look
	local left = seconds % DayCycle.LENGTH
	for index, beat in TimeOfDay.BEATS do
		if left < beat.hold then
			return beat.look
		end
		left -= beat.hold
		if left < beat.change then
			local share = left / beat.change
			local following = TimeOfDay.BEATS[index % #TimeOfDay.BEATS + 1]
			return DayCycle.blend(beat.look, following.look, share * share * (3 - 2 * share))
		end
		left -= beat.change
	end
	return TimeOfDay.BEATS[1].look
end

-- How much of the lamps and windows is on, 0 to 1.
function DayCycle.lamps(clock: number): number
	local on, off = TimeOfDay.LAMPS_ON, TimeOfDay.LAMPS_OFF
	if clock > 12 then
		return math.clamp((clock - on[1]) / (on[2] - on[1]), 0, 1)
	end
	return math.clamp((off[2] - clock) / (off[2] - off[1]), 0, 1)
end

function DayCycle.apply(look: TimeOfDay.Look)
	for class, properties in look do
		-- The property names come from the config, so the type checker cannot follow them.
		local target: any = Lighting
		if class ~= "Lighting" then
			target = Lighting:FindFirstChildOfClass(class)
			if target == nil then
				target = (Instance.new :: any)(class)
				target.Parent = Lighting
			end
		end
		for property, value in properties do
			target[property] = value
		end
	end
end

return DayCycle
