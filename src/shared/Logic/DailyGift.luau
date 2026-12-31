--!strict
-- The daily roll: two dice, once a day and free. Every dot pays, doubles count twice, and a dot is worth more with every
-- day in a row. Days are those of UTC. BusinessSystem rolls and pays; RevealController shows the dice.
-- Never sell a roll, a second try or better odds: that would make it a paid random item (docs/STORE_PAGE.md).

export type Saved = {
	-- Day number of the last roll, and how many days in a row it was by then.
	day: number,
	streak: number,
}
-- Money per dot, today and tomorrow.
export type Offer = { streak: number, dot: number, tomorrow: number }
export type Roll = { dice: { number }, dots: number, money: number }

-- By day in a row; the last one stays.
local GROWTH = { 1, 1.25, 1.5, 1.75, 2, 2.5, 3 }
-- Worth of an average throw (7 dots) on the first day.
local BASE, PER_LEVEL = 100, 60
-- Nobody rolls before they know what the money is for.
local JOBS_FIRST = 2

local DailyGift = { JOBS_FIRST = JOBS_FIRST }

function DailyGift.today(now: number): number
	return now // 86400
end

-- Until the next day starts: "5h 12m", or "12m".
function DailyGift.countdown(now: number): string
	local minutes = math.ceil((86400 - now % 86400) / 60)
	return if minutes >= 60 then `{minutes // 60}h {minutes % 60}m` else `{minutes}m`
end

local function dot(streak: number, level: number): number
	return math.round((BASE + PER_LEVEL * level) * GROWTH[math.min(streak, #GROWTH)] / 7 / 5) * 5
end

-- Today's roll, or nil when it is taken or the player is too new.
function DailyGift.offer(saved: Saved, today: number, level: number, jobsDone: number): Offer?
	if saved.day >= today or jobsDone < JOBS_FIRST then
		return nil
	end
	local streak = if saved.day == today - 1 then saved.streak + 1 else 1
	return { streak = streak, dot = dot(streak, level), tomorrow = dot(streak + 1, level) }
end

function DailyGift.roll(offer: Offer, random: Random): Roll
	local first, second = random:NextInteger(1, 6), random:NextInteger(1, 6)
	local dots = (first + second) * (if first == second then 2 else 1)
	return { dice = { first, second }, dots = dots, money = dots * offer.dot }
end

return DailyGift
