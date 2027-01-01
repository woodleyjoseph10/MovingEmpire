--!strict
-- Pure parts of the loading-time statistics (AnalyticsSystem): the kind of device and the group a time falls in.

export type Device = "Phone" | "Tablet" | "Computer" | "Console"

-- Shorter side of the screen, in Roblox's pixels, from which a touch device is a tablet.
local TABLET = 600
-- Creator Hub shows averages only, so one forgotten phone must not count for more than this many seconds.
local LONGEST = 120
-- Each group ends below `to`; the groups show what the average hides.
local GROUPS: { { to: number, name: string } } = {
	{ to = 5, name = "0-5 s" },
	{ to = 10, name = "5-10 s" },
	{ to = 20, name = "10-20 s" },
	{ to = 30, name = "20-30 s" },
	{ to = 60, name = "30-60 s" },
}

local LoadTime = {}

LoadTime.DEVICES = { Phone = true, Tablet = true, Computer = true, Console = true } :: { [string]: true }

function LoadTime.device(tenFoot: boolean, touch: boolean, keyboard: boolean, screen: Vector2): Device
	if tenFoot then
		return "Console"
	elseif touch and not keyboard then
		return if math.min(screen.X, screen.Y) < TABLET then "Phone" else "Tablet"
	end
	return "Computer"
end

function LoadTime.group(seconds: number): string
	for _, group in GROUPS do
		if seconds < group.to then
			return group.name
		end
	end
	return "60+ s"
end

-- What is sent: tenths of a second, never more than LONGEST.
function LoadTime.value(seconds: number): number
	return math.round(math.clamp(seconds, 0, LONGEST) * 10) / 10
end

return LoadTime
