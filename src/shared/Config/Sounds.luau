--!strict
-- Temporary sound assets (free Creator Store audio). Replace with final audio later.

local Sounds = {
	-- "Box Slide Cardboard Rub 18 (SFX)" by ProSoundEffects
	BoxPickup = "rbxassetid://9113578867",
	-- "Cardboard Carton 1 (SFX)" by ProSoundEffects
	BoxPlace = "rbxassetid://9113721416",
	-- "Carnival Ride 1 (SFX)", diesel generator loop, by ProSoundEffects
	EngineLoop = "rbxassetid://9112754989",
	-- "Air Brakes Bus Truck Several Bursts 2 (SFX)" by ProSoundEffects
	AirBrake = "rbxassetid://9113052763",
	-- "Truck Reverse Beep (Single, Quiet)", loopable, by Andrewdude302
	ReverseBeep = "rbxassetid://5471337533",
	-- "old diesel truck engine start" by vladisky_1
	EngineStart = "rbxassetid://78728037565492",
	-- "Truck Trailer Door 1 (SFX)", the rear door of a trailer rolling, by ProSoundEffects, 6 s
	TruckDoor = "rbxassetid://9120272875",
	-- "Success_Chime"
	Delivered = "rbxassetid://99465753537158",
	-- "Cash Register Ding"
	Payment = "rbxassetid://18264787819",
	-- The big moments (RevealController): "Snare Drum Roll" by APM Music, 5 s
	DrumRoll = "rbxassetid://1842251033",
	-- "Big Low-End Impacts 2 (SFX)" by ProSoundEffects, 8 s
	Burst = "rbxassetid://9113435861",
	-- "Winning Spirit", a horn riff by APM Music
	Win = "rbxassetid://1836860398",
	-- "ui-simple-button-click" by AmbientSorcery
	UiClick = "rbxassetid://88442833509532",
	-- "Neighborhood Quiet Suburbs Happy Birds 1 (SFX)" by ProSoundEffects, 115 s loop
	Ambience = "rbxassetid://9117064941",
	-- The other beds of SoundscapeController, all by ProSoundEffects:
	-- "Freeway Traffic 3 (SFX)", distant city rumble with birds and wind, 52 s loop
	City = "rbxassetid://9112785475",
	-- "Oil Refinery Ambience 2 (SFX)", compressors and machine hum, 37 s loop
	Industry = "rbxassetid://9112839913",
	-- "Water Lap Active 1 (SFX)", small waves under a dock, 32 s
	Water = "rbxassetid://9120570701",
	-- "Leaves Rustle Wind Blowing Through Trees 2 (SFX)", 87 s
	Leaves = "rbxassetid://9116258282",
	-- "Crickets Canyon 1 (SFX)", suburban neighbourhood at night, 36 s loop
	Crickets = "rbxassetid://9112764040",
	-- "Rain Continuous Drizzle 3 (SFX)", 52 s loop
	Rain = "rbxassetid://9112852739",
	-- "Bird Wing Flaps Pigeon Two 1 (SFX)", 2 s
	Pigeons = "rbxassetid://9113444620",
	-- "Elementary School Playground 1 (SFX)", children playing, 35 s loop
	Children = "rbxassetid://9114295857",
	-- Now and then (SoundEventController), all by ProSoundEffects:
	-- "Church Bell Single Hits Double At Head 2 (SFX)", 9 s
	ChurchBell = "rbxassetid://9113804175",
	-- "1998 Ford Expedition V8 Suv Horn Honks 1 (SFX)", 0.7 s
	CarHorn = "rbxassetid://9113013987",
	-- "Bicycle Bell Ringing Single Double (SFX)", 3 s
	BicycleBell = "rbxassetid://9125390528",
	-- Elevator music (MusicController), all by APM Music. `volume` evens out how loud they were recorded:
	-- 0.04 divided by the measured level (RMS), so all four sound the same and stay under the game's own sounds.
	Music = {
		-- "Life in an Elevator", 211 s
		{ asset = "rbxassetid://1841647093", volume = 0.19 },
		-- "Happy Muzak", 127 s
		{ asset = "rbxassetid://1839048725", volume = 0.23 },
		-- "Happy Shoppers", 165 s
		{ asset = "rbxassetid://1840383905", volume = 0.42 },
		-- "Elevator Bob (d)", 91 s
		{ asset = "rbxassetid://1841998974", volume = 0.27 },
	},
}

return Sounds
