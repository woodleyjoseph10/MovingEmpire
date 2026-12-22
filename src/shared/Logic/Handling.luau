--!strict
-- Pure: how a carried item is handled. Small items are held at chest height at full carry speed.
-- Medium and Large items are held low and slow you down, unless the company owns the item's tool
-- (Dolly or Hand Truck), which rolls it in front of you at nearly full speed. The server uses this
-- for walking speed (PerksSystem) and where the item sits (InteractionSystem); the client for hints.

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
