--!strict
-- What hangs in the air: smoke, steam, fountain spray and fire at pieces of the city, pollen by day, fireflies at dusk,
-- and the rain. Local only; only the emitters nearest to the camera exist.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Areas = require(ReplicatedStorage.Shared.Logic.Areas)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLife = require(ReplicatedStorage.Shared.Config.CityLife)
local LifeController = require(script.Parent.LifeController)
local Weather = require(ReplicatedStorage.Shared.Logic.Weather)

type Source = { at: Vector3, preset: CityLife.Preset, range: number, emitter: ParticleEmitter? }
export type Look = { [string]: any }

local INTERVAL = 0.25
local LOOK_INTERVAL = 1
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FLAME = "rbxasset://textures/particles/fire_main.dds"
local ROOF = 70
local rgb = Color3.fromRGB

local function fade(from: number, peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(from, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Few, big and soft: the cost is the screen they cover, so none is wider than its source needs.
local PRESETS: { [CityLife.Preset]: Look } = {
	Smoke = {
		Rate = 2.5,
		Lifetime = NumberRange.new(6, 8),
		Speed = NumberRange.new(4, 5),
		Size = NumberSequence.new(3, 10),
		Transparency = fade(0.12, 0.5),
		Color = ColorSequence.new(rgb(214, 214, 216)),
		WindAffectsDrag = true,
		Drag = 0.4,
	},
	Grill = {
		Rate = 3,
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(1.5, 2.5),
		Size = NumberSequence.new(0.5, 2.2),
		Transparency = fade(0.2, 0.65),
		Color = ColorSequence.new(rgb(226, 226, 226)),
		WindAffectsDrag = true,
		Drag = 0.4,
	},
	Steam = {
		Rate = 3,
		Lifetime = NumberRange.new(1.6, 2.6),
		Speed = NumberRange.new(2, 3),
		Size = NumberSequence.new(0.8, 3.4),
		Transparency = fade(0.2, 0.72),
		Color = ColorSequence.new(rgb(240, 242, 246)),
		WindAffectsDrag = true,
		Drag = 0.6,
	},
	Spray = {
		Rate = 20,
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(4, 6),
		SpreadAngle = Vector2.new(24, 24),
		Size = NumberSequence.new(0.5, 1.1),
		Transparency = fade(0.1, 0.2),
		Color = ColorSequence.new(rgb(226, 242, 255)),
		Acceleration = Vector3.new(0, -16, 0),
	},
	Fire = {
		Texture = FLAME,
		Rate = 9,
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(14, 14),
		Size = NumberSequence.new(1.3, 0.2),
		Transparency = NumberSequence.new(0.1, 1),
		Color = ColorSequence.new(rgb(255, 176, 70), rgb(230, 84, 40)),
		LightEmission = 0.8,
		LightInfluence = 0,
	},
	Moths = {
		Texture = SPARKLE,
		Rate = 6,
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(0.6, 1.4),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(0.28),
		Transparency = fade(0.3, 0),
		Color = ColorSequence.new(rgb(255, 240, 206)),
		LightEmission = 1,
		LightInfluence = 0,
	},
}
local POLLEN: Look = {
	Texture = SPARKLE,
	Rate = 7,
	Lifetime = NumberRange.new(5, 8),
	Speed = NumberRange.new(0.2, 0.8),
	SpreadAngle = Vector2.new(180, 180),
	Size = NumberSequence.new(0.14),
	Transparency = fade(0.3, 0.35),
	Color = ColorSequence.new(rgb(255, 250, 226)),
}
local FIREFLIES: Look = {
	Texture = SPARKLE,
	Rate = 6,
	Lifetime = NumberRange.new(3, 6),
	Speed = NumberRange.new(0.5, 1.6),
	SpreadAngle = Vector2.new(180, 180),
	Size = NumberSequence.new(0.35),
	Transparency = fade(0.4, 0),
	Color = ColorSequence.new(rgb(226, 255, 120)),
	LightEmission = 1,
	LightInfluence = 0,
}
local RAIN: Look = {
	Lifetime = NumberRange.new(0.55, 0.65),
	Speed = NumberRange.new(62, 70),
	EmissionDirection = Enum.NormalId.Bottom,
	Orientation = Enum.ParticleOrientation.VelocityParallel,
	Rotation = NumberRange.new(0),
	Size = NumberSequence.new(0.5),
	Squash = NumberSequence.new(-3),
	Transparency = NumberSequence.new(0.35),
	Color = ColorSequence.new(rgb(206, 222, 240)),
}
local SPLASH: Look = {
	Lifetime = NumberRange.new(0.2, 0.3),
	Speed = NumberRange.new(2, 4),
	Size = NumberSequence.new(0.1, 0.4),
	Transparency = NumberSequence.new(0.45, 1),
	Color = ColorSequence.new(rgb(214, 228, 244)),
}

local sources: { [BasePart]: { Source } } = {}
local covered = false

local AirController = {}

-- Whether there is a roof over the camera: rain and street sound stay outside (SoundscapeController).
function AirController.covered(): boolean
	return covered
end

function AirController.emitter(look: Look, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.LightInfluence = 1
	-- The property names come from the tables above, so the type checker cannot follow them.
	for property, value in look do
		(emitter :: any)[property] = value
	end
	emitter.Parent = parent
	return emitter
end

-- Whether this one of many equal pieces has the effect; the same ones for everyone.
function AirController.chosen(position: Vector3, every: number): boolean
	return (math.round(position.X) * 7 + math.round(position.Z) * 13) % every == 0
end

function AirController.add(part: Instance)
	local spots = part:IsA("BasePart") and CityLife.SPOTS[part.Name]
	if not (spots and part:IsA("BasePart")) or sources[part] then
		return
	end
	local position = part.Position
	local found: { Source } = {}
	for _, spot in spots do
		-- Steam rises from the streets of the city only.
		if spot.preset == "Steam" and Areas.near(CityLife.CITY, position.X, position.Z, 1) < 1 then
			continue
		end
		if AirController.chosen(position, spot.every) then
			table.insert(found, { at = part.CFrame * spot.at, preset = spot.preset, range = spot.range })
		end
	end
	if #found > 0 then
		sources[part] = found
	end
end

local function drop(source: Source)
	if source.emitter then
		(source.emitter.Parent :: Instance):Destroy()
		source.emitter = nil
	end
end

function AirController.remove(part: Instance)
	if part:IsA("BasePart") and sources[part] then
		for _, source in sources[part] do
			drop(source)
		end
		sources[part] = nil
	end
end

-- Keeps the emitters of the nearest `most` sources; those of the others and the `hidden` presets stop and go.
function AirController.look(folder: Instance, eye: Vector3, hidden: { [CityLife.Preset]: boolean }, most: number)
	local near: { Source } = {}
	for _, list in sources do
		for _, source in list do
			if (source.at - eye).Magnitude < source.range and not hidden[source.preset] then
				table.insert(near, source)
			else
				drop(source)
			end
		end
	end
	table.sort(near, function(a: Source, b: Source): boolean
		return (a.at - eye).Magnitude / a.range < (b.at - eye).Magnitude / b.range
	end)
	for index, source in near do
		if index > most then
			drop(source)
		elseif source.emitter == nil then
			-- A part each: an emitter whose part is far from the camera is not drawn, so they cannot share one.
			local spot = AirController.box(source.preset, Vector3.one * 0.2, folder)
			spot.Position = source.at
			source.emitter = AirController.emitter(PRESETS[source.preset], spot)
		end
	end
end

function AirController.box(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = name, size, 1
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Parent = parent
	return part
end

type Around = {
	low: Part,
	high: Part,
	ground: Part,
	pollen: ParticleEmitter,
	fireflies: ParticleEmitter,
	rain: ParticleEmitter,
	splash: ParticleEmitter,
}

-- The boxes that travel with the camera.
function AirController.around(folder: Instance): Around
	local low = AirController.box("Low", Vector3.new(70, 9, 70), folder)
	local high = AirController.box("High", Vector3.new(64, 1, 64), folder)
	local ground = AirController.box("Ground", Vector3.new(50, 0.2, 50), folder)
	return {
		low = low,
		high = high,
		ground = ground,
		pollen = AirController.emitter(POLLEN, low),
		fireflies = AirController.emitter(FIREFLIES, low),
		rain = AirController.emitter(RAIN, high),
		splash = AirController.emitter(SPLASH, ground),
	}
end

function AirController.follow(around: Around, view: CFrame, rain: number, dusk: boolean, rate: number)
	local eye = view.Position
	covered = Workspace:Raycast(eye, Vector3.new(0, ROOF, 0)) ~= nil
	local flat = Vector3.new(view.LookVector.X, 0, view.LookVector.Z)
	local ahead = eye + (if flat.Magnitude > 0.01 then flat.Unit * 18 else Vector3.zero)
	around.low.Position = Vector3.new(ahead.X, 6, ahead.Z)
	around.high.Position = Vector3.new(ahead.X, eye.Y + 26, ahead.Z)
	-- Just over the raised sidewalks.
	around.ground.Position = Vector3.new(ahead.X, CityLayout.SIDEWALK_TOP + 0.1, ahead.Z)
	-- High over the city you see neither pollen nor drops on the street.
	local street = eye.Y < 45 and not covered
	local green = street and rain == 0 and Areas.suburb(eye.X, eye.Z) > 0.5
	around.pollen.Enabled = green and not dusk
	around.fireflies.Enabled = green and dusk
	around.rain.Enabled = rain > 0 and not covered
	around.rain.Rate = rate * rain
	around.splash.Enabled = rain > 0 and street
	around.splash.Rate = rate * rain / 4
end

function AirController.start()
	local district = Workspace:WaitForChild("District", 60)
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Air"
	folder.Parent = Workspace
	local around = AirController.around(folder)
	local city = Workspace:WaitForChild("City", 60)
	if city == nil then
		return
	end
	city.DescendantAdded:Connect(AirController.add)
	city.DescendantRemoving:Connect(AirController.remove)
	for _, thing in city:GetDescendants() do
		AirController.add(thing)
	end
	local touch = UserInputService.TouchEnabled
	local since = LOOK_INTERVAL
	while true do
		local camera = Workspace.CurrentCamera
		if camera then
			local dusk = Lighting:GetAttribute("LampsOn") == true
			local rate = LifeController.cap(if touch then CityLife.RAIN_RATE_TOUCH else CityLife.RAIN_RATE)
			local rain = Weather.rain(Workspace:GetServerTimeNow())
			AirController.follow(around, camera.CFrame, rain, dusk, rate)
			since += INTERVAL
			if since >= LOOK_INTERVAL then
				since = 0
				local most = LifeController.cap(if touch then CityLife.EMITTERS_TOUCH else CityLife.EMITTERS)
				local hidden = { Fire = not dusk, Moths = not dusk or rain > 0 }
				AirController.look(folder, camera.CFrame.Position, hidden, most)
			end
		end
		task.wait(INTERVAL)
	end
end

return AirController
