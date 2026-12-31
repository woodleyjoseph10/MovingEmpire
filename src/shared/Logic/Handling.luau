--!strict
-- Pure: how a carried item is held, by whom ever carries it: where it is in front of the body, where the two hands are on
-- it and how far the body leans. The poses follow the guides for movers (docs/STYLE_GUIDE.md, "Carrying"): the load close
-- to the body, a box by opposite corners, a chair by the rails of its seat, tall pieces tilted back with one hand high and
-- one low, handles between hip and chest. Medium and Large items slow you down, unless the company owns the item's tool
-- (Dolly or Hand Truck), which rolls it in front of you at nearly full speed. The server uses this for walking speed
-- (PerksSystem) and where the item sits (InteractionSystem); the client for the hands (CarryPose), hints and the sway.

local Furniture = require(script.Parent.Parent.Config.Furniture)

export type Hold = {
	-- Equipment used to move the item, or nil when carried by hand.
	tool: Furniture.Tool?,
	-- Multiplier on the carry walking speed.
	speedFactor: number,
	-- The item's Root relative to the carrier's HumanoidRootPart (R15, -Z is forward).
	offset: CFrame,
	-- Where the palms lie on it, relative to the item's Root (see `hand`).
	left: CFrame,
	right: CFrame,
	-- The tool's mesh relative to the item's Root.
	prop: CFrame?,
	-- Degrees the upper body leans forward (negative: back, against the weight).
	lean: number,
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
	-- The hand truck, from its wheels to its grips.
	TRUCK_HEIGHT = 3.9,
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

-- Ways to hold a piece by hand; `x`, `y`, `z` are its width, height and depth as the carrier sees it, the depth away from
-- them. Its near bottom edge is `edge` above and `near` before the middle of the root part; it tips back by `tilt` degrees.
-- Everything about hands is from the middle of the piece.
type Place = { edge: number, near: number, tilt: number, lean: number, left: CFrame, right: CFrame }

local UP, AHEAD = Vector3.yAxis, -Vector3.zAxis

-- A palm at `point`, facing `palm`, with the fingers along `fingers`. These are the axes of an R15 hand: the arm hangs
-- along Y, the palm faces the body.
local function hand(right: boolean, point: Vector3, palm: Vector3, fingers: Vector3): CFrame
	return CFrame.fromMatrix(point, if right then -palm else palm, -fingers)
end

-- The same on both sides; `point` and `palm` are for the right hand.
local function both(point: Vector3, palm: Vector3, fingers: Vector3): (CFrame, CFrame)
	local mirror = Vector3.new(-1, 1, 1)
	return hand(false, point * mirror, palm * mirror, fingers * mirror), hand(true, point, palm, fingers)
end

local GRIPS: { [Furniture.Grip]: (x: number, y: number, z: number) -> Place } = {
	-- Opposite corners: one hand under the near edge, the other high on the far side. Against the belly.
	Corners = function(x, y, z)
		return {
			edge = -0.75,
			near = 0.55,
			tilt = 3,
			lean = -4,
			left = hand(false, Vector3.new(-x / 2, y * 0.18, -z * 0.1), Vector3.xAxis, Vector3.new(0, 0.35, -1).Unit),
			right = hand(true, Vector3.new(x / 2 - 0.1, -y / 2 + 0.1, z / 2 - 0.35), Vector3.new(-1, 1, 0).Unit, AHEAD),
		}
	end,
	-- By the side rails of the seat.
	Seat = function(x, y, _z)
		local left, right = both(Vector3.new(x / 2, -y * 0.06, 0.1), -Vector3.xAxis, Vector3.new(0, -0.5, -1).Unit)
		return { edge = -0.35 - y / 2, near = 0.5, tilt = 6, lean = -4, left = left, right = right }
	end,
	-- Hugged and tilted back against the shoulder: one hand high, one low on the other side.
	HighLow = function(x, y, z)
		local edge = math.max(-2.15, -0.4 - y / 2)
		local middle = edge + y / 2
		return {
			edge = edge,
			near = 0.6,
			tilt = 8,
			lean = -8,
			left = hand(
				false,
				Vector3.new(-x / 2, 0.8 - middle, z / 2 - 0.8),
				Vector3.xAxis,
				Vector3.new(0, 0.6, -1).Unit
			),
			right = hand(
				true,
				Vector3.new(x / 2, -0.5 - middle, z / 2 - 0.4),
				-Vector3.xAxis,
				Vector3.new(0, -0.6, -1).Unit
			),
		}
	end,
	-- Long and closed (sofa, bed): the near end lifted from below, by the frame between the legs.
	End = function(x, y, z)
		local left, right = both(Vector3.new(math.min(x / 2 - 0.1, 0.95), -y / 2 + 0.35, z / 2 - 0.1), UP, AHEAD)
		return { edge = -0.85, near = 0.65, tilt = -5, lean = 3, left = left, right = right }
	end,
	-- Long with a top on legs: both hands under the edge of the top.
	Top = function(x, y, z)
		local left, right = both(Vector3.new(math.min(x / 2 - 0.1, 0.95), y / 2 - 0.3, z / 2 - 0.25), UP, AHEAD)
		return { edge = math.max(-0.1 - y, -2.6), near = 0.75, tilt = -2, lean = -5, left = left, right = right }
	end,
}
-- Pushing: the near side of the item, how far the hands are apart, and their height (0.9 to 1.1 m on a person).
local PUSH_NEAR, PUSH_HALF, PUSH_HEIGHT = 1.75, 0.75, 0.3
-- Low items are pushed from closer by, or the arms do not get there.
local LOW_NEAR = 1.25
-- The wrist of a Roblox character bends 30 degrees and no more: a hand that should stand upright never arrives.
local PUSH_PALM, PUSH_FINGERS = Vector3.new(0, -0.87, -0.5), Vector3.new(0, 0.5, -0.87)
-- The heel of the hand pushes; the fingers need this much room.
local PUSH_ROOM = 0.15
-- A hand truck is tipped back until its weight is over the wheels.
local TRUCK_TILT, TRUCK_DEPTH = 24, 0.5

-- Turns what is said about the hands into the item's own axes.
local function held(
	speed: number,
	tool: Furniture.Tool?,
	place: CFrame,
	turn: CFrame,
	lean: number,
	left: CFrame,
	right: CFrame,
	prop: CFrame?
): Hold
	local back = turn:Inverse()
	return {
		tool = tool,
		speedFactor = speed,
		offset = place * turn,
		left = back * left,
		right = back * right,
		prop = if prop then back * prop else nil,
		lean = lean,
	}
end

function Handling.hold(definition: Furniture.FurnitureDefinition, owned: { [string]: boolean }): Hold
	local size = definition.dimensions
	local tool = Handling.toolFor(definition, owned)
	-- Long pieces go lengthwise (along the walking direction) so they pass through doorways.
	local turned = definition.size ~= "Small" and size.X > size.Z
	local turn = if turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	local x, y, z = if turned then size.Z else size.X, size.Y, if turned then size.X else size.Z
	if tool == "HandTruck" then
		local tilt = CFrame.Angles(math.rad(TRUCK_TILT), 0, 0)
		local left, right =
			both(Vector3.new(0.75, Handling.TRUCK_HEIGHT - y / 2 - 0.15, z / 2 + TRUCK_DEPTH), PUSH_PALM, PUSH_FINGERS)
		-- The wheels: on the ground, as far ahead as puts the grips in front of the belly.
		local axle =
			CFrame.new(0, -Handling.ROOT_HEIGHT + 0.35, -1.35 - Handling.TRUCK_HEIGHT * math.sin(math.rad(TRUCK_TILT)))
		return held(
			Handling.TOOL_SPEED,
			tool,
			axle * tilt * CFrame.new(0, y / 2, -TRUCK_DEPTH - z / 2),
			turn,
			8,
			left,
			right,
			-- Its mesh looks the other way.
			CFrame.new(0, (Handling.TRUCK_HEIGHT - y) / 2, z / 2 + TRUCK_DEPTH / 2) * CFrame.Angles(0, math.pi, 0)
		)
	elseif tool then
		local middle = -Handling.ROOT_HEIGHT + Handling.TOOL_DECK + y / 2
		local half = math.min(PUSH_HALF, x / 2 - 0.2)
		local place = CFrame.new(0, middle, -PUSH_NEAR - z / 2)
		local prop = CFrame.new(0, -(y + Handling.TOOL_DECK) / 2, 0)
		if middle + y / 2 > PUSH_HEIGHT then
			local left, right =
				both(Vector3.new(half, PUSH_HEIGHT - middle, z / 2 + PUSH_ROOM), PUSH_PALM, PUSH_FINGERS)
			return held(Handling.TOOL_SPEED, tool, place, turn, 14, left, right, prop)
		end
		-- Too low for that: bent over it, with the hands on top.
		local left, right = both(Vector3.new(half, y / 2, z / 2 - 0.1), -UP, AHEAD)
		return held(Handling.TOOL_SPEED, tool, CFrame.new(0, middle, -LOW_NEAR - z / 2), turn, 26, left, right, prop)
	end
	local grip = GRIPS[definition.grip](x, y, z)
	return held(
		Handling.HAND_SPEED[definition.size],
		nil,
		CFrame.new(0, grip.edge, -grip.near) * CFrame.Angles(math.rad(grip.tilt), 0, 0) * CFrame.new(0, y / 2, -z / 2),
		turn,
		grip.lean,
		grip.left,
		grip.right
	)
end

return Handling
