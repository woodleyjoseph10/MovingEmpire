--!strict
-- Company level curve. Tuning numbers only: the logic lives in Shared.Logic.Progression.
-- XP needed to go from level L to L + 1 = round to ROUND_TO of BASE * L ^ EXPONENT.
-- Level 1 -> 2 needs 60 XP (the first job and its goal). Changing these values re-derives every
-- player's level from their saved total XP on the next load; nobody loses XP.

return {
	BASE = 60,
	EXPONENT = 1.3,
	ROUND_TO = 5,
	-- Highest reachable level. Total XP beyond it still counts but changes nothing.
	MAX_LEVEL = 100,
	-- Sanity cap on stored total XP (far above what MAX_LEVEL needs).
	MAX_TOTAL_XP = 1e9,
}
