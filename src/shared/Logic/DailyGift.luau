--!strict
-- A gift of money for every day someone plays, bigger with every day in a row. Days are those of UTC. BusinessSystem
-- pays it out; RevealController opens the box.

export type Saved = {
	-- Day number of the last gift, and how many days in a row it was by then.
	day: number,
	streak: number,
}
export type Offer = { streak: number, money: number, tomorrow: number }

-- By day in a row; the last one stays.
local GROWTH = { 1, 1.25, 1.5, 1.75, 2, 2.5, 3 }
local BASE, PER_LEVEL = 100, 60
-- Nobody gets a gift before they know what the money is for.
local JOBS_FIRST = 2

local DailyGift = {}

function DailyGift.today(now: number): number
	return now // 86400
end

local function money(streak: number, level: number): number
	return math.floor((BASE + PER_LEVEL * level) * GROWTH[math.min(streak, #GROWTH)])
end

-- Today's gift, or nil when it is taken or the player is too new.
function DailyGift.offer(saved: Saved, today: number, level: number, jobsDone: number): Offer?
	if saved.day >= today or jobsDone < JOBS_FIRST then
		return nil
	end
	local streak = if saved.day == today - 1 then saved.streak + 1 else 1
	return { streak = streak, money = money(streak, level), tomorrow = money(streak + 1, level) }
end

return DailyGift
