--!strict
-- Pure: how a carried item is handled. Small items are held at chest height at full carry speed.
-- Medium and Large items are held low and slow you down, unless the company owns the item's tool
-- (Dolly or Hand Truck), which rolls it in front of you at nearly full speed. The server uses this
-- for walking speed (PerksSystem) and where the item sits (InteractionSystem); the client for hints and the sway.

local Furniture = require(script.Parent.Parent.Config.Furniture)

export type Hold = {
	-- Equipment used to move the item, or nil when carried by hand.
	tool: Furniture.Tool?,
	-- Multiplier on the carry walking speed.
	speedFactor: number,
	-- The item's Root relative to the carrier's HumanoidRootPart (R15, -Z is forward).
	offset: CFrame,
}

local Handling = {
	-- Carry speed share by hand, per size.
	HAND_SPEED = { Small = 1, Medium = 0.7, Large = 0.45 } :: { [Furniture.Size]: number },
	-- Carry speed share when rolled on the right tool.
	TOOL_SPEED = 0.95,
	-- HumanoidRootPart centre above the ground for a standard R15 character.
	ROOT_HEIGHT = 3,
	-- Height of the dolly deck / hand truck toe plate.
	TOOL_DECK = 0.6,
}

-- How a held item moves: studs up and down, degrees side to side, and seconds to lift it.
local SWAY: { [Furniture.Size]: { bob: number, tilt: number, lift: number } } = {
	Small = { bob = 0.07, tilt = 1, lift = 0.2 },
	Medium = { bob = 0.12, tilt = 2.5, lift = 0.4 },
	Large = { bob = 0.18, tilt = 3.5, lift = 0.65 },
}
-- Studs per step, and how far below its place an item starts when lifted (big ones start on the floor).
local STEP, LIFT_FROM = 3.2, 1.1

-- Where the item is relative to its place in `hold`, for looks only. `walked`: studs since it was picked up,
-- `pace`: 0 standing to 1 walking, `age`: seconds since it was picked up.
function Handling.sway(size: Furniture.Size, rolled: boolean, walked: number, pace: number, age: number): CFrame
	if rolled then
		return CFrame.new(0, 0.02 * pace * math.sin(walked * 4), 0) -- wheels on the ground: only a rattle
	end
	local sway = SWAY[size]
	local left = 1 - math.clamp(age / sway.lift, 0, 1)
	local step = walked / STEP * math.pi
	local bob = sway.bob * pace * math.sin(step * 2)
	return CFrame.new(0, bob - LIFT_FROM * left * left, 0)
		* CFrame.Angles(0, 0, math.rad(sway.tilt) * pace * math.sin(step))
end

function Handling.toolFor(definition: Furniture.FurnitureDefinition, owned: { [string]: boolean }): Furniture.Tool?
	local tool = definition.tool
	if tool and owned[tool] then
		return tool
	end
	return nil
end

function Handling.hold(definition: Furniture.FurnitureDefinition, owned: { [string]: boolean }): Hold
	local size = definition.dimensions
	local tool = Handling.toolFor(definition, owned)
	if definition.size == "Small" then
		return { tool = nil, speedFactor = Handling.HAND_SPEED.Small, offset = CFrame.new(0, 0.3, -2.2) }
	end
	-- Long pieces go lengthwise (along the walking direction) so they pass through doorways.
	local turned = size.X > size.Z
	local depth = if turned then size.X else size.Z
	local turn = if turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	if tool then
		local y = -Handling.ROOT_HEIGHT + Handling.TOOL_DECK + size.Y / 2
		return { tool = tool, speedFactor = Handling.TOOL_SPEED, offset = CFrame.new(0, y, -(depth / 2 + 1.6)) * turn }
	end
	-- By hand: lifted just off the ground in front of you.
	local y = -Handling.ROOT_HEIGHT + 1.2 + size.Y / 2
	return {
		tool = nil,
		speedFactor = Handling.HAND_SPEED[definition.size],
		offset = CFrame.new(0, y, -(depth / 2 + 1.2)) * turn,
	}
end

return Handling
