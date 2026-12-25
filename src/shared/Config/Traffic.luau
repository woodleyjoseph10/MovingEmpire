--!strict
-- Moving cars on the M8 map (client-side; TrafficController). The driving rules are in Shared.Logic.TrafficLogic.

local rgb = Color3.fromRGB

return {
	-- Per client; every player sees their own cars. Phones get fewer.
	MAX = 10,
	MAX_TOUCH = 6,
	-- They appear between these distances from the player, and past FAR they are moved back near.
	NEAR = 130,
	SPAWN = 300,
	FAR = 380,
	-- Never closer than this in front of the camera.
	IN_VIEW = 230,
	-- A car honks at who stands in its way after this many seconds; at least HONK_PAUSE between two honks of any car.
	HONK_AFTER = 4,
	HONK_PAUSE = 20,
	-- Studs from which you do not hear it.
	HONK_RANGE = 90,
	-- One car in many colours (docs/STYLE_GUIDE.md allows that for cars, not for buildings). Parked cars use them too.
	PAINT = {
		rgb(150, 42, 40),
		rgb(46, 76, 124),
		rgb(202, 168, 84),
		rgb(228, 228, 224),
		rgb(66, 100, 96),
		rgb(184, 106, 62),
		rgb(150, 154, 160),
		rgb(50, 53, 59),
	},
}
