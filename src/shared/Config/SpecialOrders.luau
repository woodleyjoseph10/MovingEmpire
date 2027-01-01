--!strict
-- Special orders: a job on the board with a challenge and a tip (docs/M3_PROGRESSION.md). Tuning numbers only; the rules
-- are in Shared.Logic.SpecialOrder and Server.Logic.JobBoard.

return {
	-- Company level from which one job on the board is a special order.
	LEVEL = 3,
	-- Percent of what the job pays, on top of it.
	TIP_PERCENT = 25,
	-- Seconds from the end of one until the next.
	NEXT_MIN = 180,
	NEXT_MAX = 300,

	-- Rush: seconds to begin with, for each item, and for each second of driving without a mistake at the wheel (Logic.Route).
	RUSH_SECONDS = 90,
	RUSH_ITEM_SECONDS = 18,
	RUSH_DRIVE_FACTOR = 2.2,
	-- The top speed those driving seconds are made for; a slower truck gets more.
	RUSH_TRUCK_SPEED = 40,

	-- Fragile: the tip is gone with this hit. One mistake and one stutter of a phone are forgiven.
	HITS = 3,
	-- A hit is this much speed (studs per second) lost within CRASH_SECONDS; the best brakes lose 8.
	CRASH_SPEED = 16,
	CRASH_SECONDS = 0.2,
	-- One crash is one hit, however long the truck scrapes along.
	CRASH_PAUSE = 1.5,
}
