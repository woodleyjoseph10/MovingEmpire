--!strict
-- The wind of the city: one strength for everything, and how far each plant leans. Pure, so every client's trees agree.

local CityLife = require(script.Parent.Parent.Config.CityLife)

local Breeze = {}

-- 0 to 1: gusts come and go; rain brings more.
function Breeze.strength(seconds: number, rain: number): number
	local gust = 0.5 + 0.5 * math.sin(seconds * 0.23) * math.cos(seconds * 0.071)
	return math.min(0.3 + 0.45 * gust + 0.35 * rain, 1)
end

-- Neighbours are only a little out of step, so a gust is seen to travel with the wind. In steps of 4 studs: a boat and
-- its paint are two parts in one place.
function Breeze.phase(position: Vector3): number
	return -(position.X // 4 * CityLife.WIND.X + position.Z // 4 * CityLife.WIND.Z) * 0.22
end

-- Which way the top leans, as long as the angle in radians.
function Breeze.lean(kind: CityLife.Kind, seconds: number, phase: number, strength: number): Vector3
	local plant = CityLife.KINDS[kind]
	local most = math.rad(plant.lean) * strength
	local along = most * (0.35 + 0.65 * math.sin(seconds * plant.beat + phase))
	local across = most * 0.4 * math.sin(seconds * plant.beat * 0.73 + phase * 1.7)
	local wind = CityLife.WIND
	return wind * along + Vector3.new(-wind.Z, 0, wind.X) * across
end

-- How a plant bends away from a body `radius` wide; zero out of reach.
function Breeze.push(kind: CityLife.Kind, foot: Vector3, width: number, body: Vector3, radius: number): Vector3
	local away = Vector3.new(foot.X - body.X, 0, foot.Z - body.Z)
	local reach, distance = radius + width, away.Magnitude
	if distance >= reach then
		return Vector3.zero
	end
	local direction = if distance > 0.01 then away / distance else CityLife.WIND
	return direction * math.rad(CityLife.KINDS[kind].push) * math.min((1 - distance / reach) * 2, 1)
end

-- `rest` turned about its foot by a lean.
function Breeze.turn(rest: CFrame, foot: Vector3, lean: Vector3): CFrame
	local angle = lean.Magnitude
	if angle < 1e-4 then
		return rest
	end
	return CFrame.new(foot)
		* CFrame.fromAxisAngle(Vector3.new(lean.Z, 0, -lean.X) / angle, angle)
		* CFrame.new(-foot)
		* rest
end

return Breeze
