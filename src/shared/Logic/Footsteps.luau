--!strict
-- How a step sounds on each kind of ground, as a change to the engine's own running sound.

local Footsteps = {}

-- Playback speed and volume share.
local TONES: { [Enum.Material]: { number } } = {
	[Enum.Material.Grass] = { 0.84, 0.6 },
	[Enum.Material.LeafyGrass] = { 0.84, 0.6 },
	[Enum.Material.Plaster] = { 0.84, 0.6 }, -- the lawns (CityLook.GROUND)
	[Enum.Material.Ground] = { 0.88, 0.7 },
	[Enum.Material.Sand] = { 0.82, 0.55 },
	[Enum.Material.Fabric] = { 0.86, 0.5 },
	[Enum.Material.Carpet] = { 0.86, 0.5 },
	[Enum.Material.Wood] = { 1.14, 0.95 },
	[Enum.Material.WoodPlanks] = { 1.14, 0.95 },
}
-- These splash when wet.
local HARD: { [Enum.Material]: { number } } = {
	[Enum.Material.Concrete] = { 1, 0.95 },
	[Enum.Material.Pavement] = { 1, 0.95 },
	[Enum.Material.Asphalt] = { 0.95, 0.9 },
	[Enum.Material.Brick] = { 1.04, 0.95 },
	[Enum.Material.Cobblestone] = { 1.04, 0.95 },
	[Enum.Material.Metal] = { 1.22, 1 },
	[Enum.Material.DiamondPlate] = { 1.22, 1 },
}

-- Playback speed (0.8 to 1.25) and volume share (0.5 to 1.2); 1, 1 for any other material.
function Footsteps.tone(material: Enum.Material, rain: number): (number, number)
	local hard = HARD[material]
	if hard then
		return hard[1], hard[2] * (1 + 0.2 * rain)
	end
	local tone = TONES[material]
	if tone then
		return tone[1], tone[2]
	end
	return 1, 1
end

return Footsteps
