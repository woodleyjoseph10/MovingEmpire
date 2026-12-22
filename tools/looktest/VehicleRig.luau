--!strict
-- Look-test vehicle rig: wheels that roll and steer, a body that leans on its springs, lamps and a
-- roll-up door. Purely visual and driven by numbers every client already sees (speed, steer), so the
-- game version can run on each client and sends nothing over the network.
-- Vehicle model: PrimaryPart (chassis box), WheelFL/FR/RL/RR, everything else is body.

export type State = {
	speed: number, -- studs per second, positive forwards
	steer: number, -- -1 (left) to 1 (right)
	braking: boolean,
	reversing: boolean,
	door: number?, -- 0 closed to 1 open
}
type Rig = {
	model: Model,
	base: BasePart,
	wheels: { { part: BasePart, offset: CFrame, front: boolean, radius: number } },
	body: { { part: BasePart, offset: CFrame } },
	door: BasePart?,
	spin: number,
	steer: number,
	pitch: number,
	roll: number,
	lastSpeed: number,
}

local MAX_STEER = math.rad(28)
local DOOR_RISE = 7.4
local LIT = { Brake = Color3.fromRGB(255, 60, 50), Reverse = Color3.fromRGB(255, 255, 255) }
local UNLIT = { Brake = Color3.fromRGB(150, 24, 30), Reverse = Color3.fromRGB(205, 210, 218) }

local VehicleRig = {}

function VehicleRig.new(model: Model): Rig
	local base = assert(model.PrimaryPart, "vehicle has no PrimaryPart")
	local rig: Rig = {
		model = model,
		base = base,
		wheels = {},
		body = {},
		door = nil,
		spin = 0,
		steer = 0,
		pitch = 0,
		roll = 0,
		lastSpeed = 0,
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= base then
			local offset = base.CFrame:ToObjectSpace(part.CFrame)
			if part.Name:sub(1, 5) == "Wheel" then
				table.insert(rig.wheels, {
					part = part,
					offset = offset,
					front = part.Name:sub(6, 6) == "F",
					radius = part.Size.Y / 2,
				})
			else
				table.insert(rig.body, { part = part, offset = offset })
				if part.Name == "Door" then
					rig.door = part
				end
			end
		end
	end
	return rig
end

local function lamp(model: Model, name: "Brake" | "Reverse", on: boolean)
	local part = model:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		part.Color = if on then LIT[name] else UNLIT[name]
		part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

function VehicleRig.step(rig: Rig, dt: number, state: State)
	local ease = 1 - math.exp(-8 * dt)
	local accel = (state.speed - rig.lastSpeed) / math.max(dt, 1e-3)
	rig.lastSpeed = state.speed
	rig.steer += (state.steer * MAX_STEER - rig.steer) * ease
	-- Nose dips under braking and the body rolls out of the turn, both capped at a few degrees.
	rig.pitch += (math.clamp(accel * 0.0025, -0.05, 0.05) - rig.pitch) * ease
	rig.roll += (math.clamp(state.steer * state.speed * 0.0016, -0.06, 0.06) - rig.roll) * ease

	local parts: { BasePart }, frames: { CFrame } = {}, {}
	local base = rig.base.CFrame
	for _, wheel in rig.wheels do
		rig.spin = rig.spin % (2 * math.pi)
		local axle = base * CFrame.new(wheel.offset.Position)
		local turn = if wheel.front then CFrame.Angles(0, -rig.steer, 0) else CFrame.identity
		local roll = CFrame.Angles(-rig.spin, 0, 0)
		table.insert(parts, wheel.part)
		table.insert(frames, axle * turn * roll * wheel.offset.Rotation)
	end
	rig.spin += state.speed * dt / (rig.wheels[1] and rig.wheels[1].radius or 1)
	-- Lean about the axle line, not the middle of the body.
	local pivot = CFrame.new(0, -rig.base.Size.Y / 2, 0)
	local lean = pivot * CFrame.Angles(rig.pitch, 0, rig.roll) * pivot:Inverse()
	for _, piece in rig.body do
		local offset = piece.offset
		if piece.part == rig.door then
			local open = state.door or 0
			offset *= CFrame.new(0, open * DOOR_RISE / 2, 0)
			-- shortcut: the door fades as it rolls up instead of sliding along a curved track.
			piece.part.Transparency = if open > 0.95 then 1 else 0
			piece.part.LocalTransparencyModifier = open * 0.5
		end
		table.insert(parts, piece.part)
		table.insert(frames, base * lean * offset)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	lamp(rig.model, "Brake", state.braking)
	lamp(rig.model, "Reverse", state.reversing)
end

return VehicleRig
