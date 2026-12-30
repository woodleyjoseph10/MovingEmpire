--!strict
-- Watches the frame rate and says how much of the city's extra life (wind, smoke, pigeons) this device can carry:
-- decoration goes first when a device struggles (docs/VISUAL_ROADMAP.md, 4.6).

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local WINDOW = 2
-- Frames per second under which it halves after BAD windows in a row, and over which it comes back after CALM.
-- HIGH stays close to LOW: a device that runs steadily at 35 must not stay at a quarter after one stutter.
local LOW, HIGH = 28, 32
local BAD, CALM = 2, 10
local LEAST = 0.25

-- Phones start with half and get the rest once they prove fast.
local share = if UserInputService.TouchEnabled then 0.5 else 1

local LifeController = {}

-- The share after a window at `fps`, and how many good windows there have been in a row (bad ones count below 0).
function LifeController.after(now: number, calm: number, fps: number): (number, number)
	if fps < LOW then
		local bad = math.min(calm, 0) - 1
		if bad > -BAD then
			return now, bad
		end
		return math.max(now / 2, LEAST), 0
	elseif fps < HIGH then
		return now, 0
	elseif math.max(calm, 0) + 1 < CALM then
		return now, math.max(calm, 0) + 1
	end
	return math.min(now * 2, 1), 0
end

-- A cap for this device, never under 1.
function LifeController.cap(most: number): number
	return math.max(math.floor(most * share), 1)
end

-- Nothing left to take away, and still slow or only just not.
function LifeController.isStruggling(): boolean
	return share <= LEAST
end

function LifeController.start()
	local seconds, frames, calm = 0, 0, 0
	RunService.PreRender:Connect(function(dt: number)
		seconds += dt
		frames += 1
		if seconds >= WINDOW then
			share, calm = LifeController.after(share, calm, frames / seconds)
			seconds, frames = 0, 0
		end
	end)
end

return LifeController
