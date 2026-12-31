--!strict
-- A new building of a company base comes in a moving box: the box drops on the lot, bursts open and the building flies
-- out of it piece by piece, from the ground up. What flies are copies on this device only. The real parts stay where the
-- server put them, unseen until the end, so nobody can walk through a building that is on its way.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Widgets = require(script.Parent.Widgets)

export type Unpack = {
	-- The middle of what is built, and its longest side.
	center: Vector3,
	reach: number,
	-- Something low like a yard is seen from higher up.
	flat: boolean,
	draw: (t: number) -> (),
	-- Shows the real building. Safe to call at any time, and twice.
	finish: () -> (),
}
type Piece = { part: BasePart, size: Vector3, home: CFrame, start: number, spin: CFrame }

local COLORS = Widgets.COLORS
local Unpack = {
	-- Seconds: the box lands, bursts, and the last piece is in its place.
	LANDS = 0.5,
	BURSTS = 1.45,
	DONE = 4.4,
}

local FLIGHT = 0.75
local WALL = 0.5
local DROP = 70
local DUST = Color3.fromRGB(226, 214, 192)

local function block(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Parent = parent
	return part
end

local function puff(parent: Instance, at: Vector3, color: Color3, size: number, speed: number): ParticleEmitter
	local place = Instance.new("Attachment")
	place.WorldPosition = at
	place.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size * 0.5, size)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.7, 1.3)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(85, 85)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Drag = 2.5
	emitter.Enabled = false
	emitter.Parent = place
	return emitter
end

local function confetti(parent: Instance, at: Vector3, color: Color3): ParticleEmitter
	local emitter = puff(parent, at, color, 1, 46)
	emitter.Texture = "rbxasset://textures/particles/SquareParticle.png"
	emitter.Size = NumberSequence.new(0.7)
	emitter.Transparency = NumberSequence.new(0)
	emitter.LightInfluence = 0.4
	emitter.Lifetime = NumberRange.new(1.6, 2.6)
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Acceleration = Vector3.new(0, -26, 0)
	return emitter
end

-- `built` is the new step on the lot. `spot` is where the box comes down (nil: in the middle of the building).
function Unpack.new(built: Model, spot: Vector3?): Unpack
	local frame, extent = built:GetBoundingBox()
	local ground = frame.Position.Y - extent.Y / 2
	local center = frame.Position
	local land = spot or center
	land = Vector3.new(land.X, ground, land.Z)
	local side = if spot then 14 else math.clamp(math.min(extent.X, extent.Z) * 0.75, 12, 28)
	local tall = side * 0.8

	local folder = Instance.new("Folder")
	folder.Name = "Unpack"
	folder.Parent = Workspace

	-- The real parts are hidden, copies of all that can be seen take their place.
	local shown: { () -> () } = {}
	local function off(target: any, property: string, value: any)
		local before = target[property]
		target[property] = value
		table.insert(shown, function()
			target[property] = before
		end)
	end
	local pieces: { Piece } = {}
	for _, item in built:GetDescendants() do
		if item:IsA("BasePart") then
			if item.Transparency < 1 then
				local copy = item:Clone()
				for _, inside in copy:GetDescendants() do
					if inside:IsA("BasePart") or inside:IsA("ProximityPrompt") or inside:IsA("JointInstance") then
						inside:Destroy()
					end
				end
				for _, tag in CollectionService:GetTags(copy) do
					CollectionService:RemoveTag(copy, tag)
				end
				copy.Anchored = true
				copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
				table.insert(pieces, {
					part = copy,
					size = item.Size,
					home = item.CFrame,
					start = item.Position.Y - ground + (item.Position - center).Magnitude * 0.05,
					spin = CFrame.Angles(math.random() * 3 - 1.5, math.random() * 6 - 3, math.random() * 3 - 1.5),
				})
			end
			off(item, "LocalTransparencyModifier", 1)
		elseif item:IsA("Decal") then
			off(item, "LocalTransparencyModifier", 1)
		elseif item:IsA("SurfaceGui") or item:IsA("BillboardGui") or item:IsA("Light") then
			off(item, "Enabled", false)
		end
	end
	table.sort(pieces, function(a: Piece, b: Piece): boolean
		return a.start < b.start
	end)
	local rush = Unpack.DONE - Unpack.BURSTS - FLIGHT
	for index, piece in pieces do
		piece.start = Unpack.BURSTS + rush * (index - 1) / math.max(1, #pieces - 1)
	end

	-- The box: four walls that fall over outwards and four flaps, with tape round the middle and a label.
	local walls: { { part: Part, tape: Part, flap: Part, label: Part, turn: CFrame } } = {}
	for index = 1, 4 do
		local color = if index % 2 == 0 then COLORS.kraft else COLORS.kraftDark
		walls[index] = {
			part = block(folder, "Wall", Vector3.new(side, tall, WALL), color),
			tape = block(folder, "Tape", Vector3.new(side * 0.16, tall + 0.1, WALL + 0.12), COLORS.tape),
			flap = block(folder, "Flap", Vector3.new(side, WALL, side / 2), color),
			label = block(folder, "Label", Vector3.new(side * 0.36, side * 0.36, 0.1), Color3.fromRGB(255, 250, 238)),
			turn = CFrame.Angles(0, index * math.pi / 2, 0),
		}
		local logo = Instance.new("Decal")
		logo.Texture = Icons.PICTURES.thumbs
		logo.Face = Enum.NormalId.Back
		logo.Parent = walls[index].label
	end
	local dust = puff(folder, land + Vector3.new(0, 1, 0), DUST, side * 0.7, side * 2.2)
	local party: { ParticleEmitter } = {}
	for index, color in { COLORS.accent, COLORS.action, COLORS.gold, COLORS.money } do
		party[index] = confetti(folder, land + Vector3.new(0, tall, 0), color)
	end

	local landed, burst, over = false, false, false
	local flying = 1
	local function finish()
		if over then
			return
		end
		over = true
		for _, show in shown do
			show()
		end
		folder:Destroy()
	end
	local function draw(t: number)
		if over then
			return
		end
		if t >= Unpack.LANDS and not landed then
			landed = true
			dust:Emit(45)
		end
		if t >= Unpack.BURSTS and not burst then
			burst = true
			dust:Emit(30)
			for _, emitter in party do
				emitter:Emit(26)
			end
		end
		-- Falls, lands flat with a wobble, shakes harder and harder, opens.
		local fall = math.clamp(t / Unpack.LANDS, 0, 1)
		local waits = math.clamp((t - Unpack.LANDS) / (Unpack.BURSTS - Unpack.LANDS), 0, 1)
		local open = math.clamp((t - Unpack.BURSTS) / 0.55, 0, 1)
		local shake = if open > 0 then 0 else waits * math.sin(t * 46) * 0.05
		local base = CFrame.new(land + Vector3.new(0, DROP * (1 - fall * fall), 0)) * CFrame.Angles(shake, 0, -shake)
		local gone = math.clamp((t - Unpack.BURSTS - 0.7) / 0.5, 0, 1)
		for _, wall in walls do
			-- A wall falls over its lower edge.
			local foot = base * wall.turn * CFrame.new(0, 0, side / 2)
			local lean = CFrame.Angles(math.rad(90 * open * open), 0, 0)
			local at = foot * lean * CFrame.new(0, tall / 2, 0)
			wall.part.CFrame, wall.tape.CFrame = at, at
			wall.label.CFrame = at * CFrame.new(side * 0.28, tall * 0.18, WALL / 2 + 0.06)
			local lid = math.rad(-90 + 200 * math.min(1, open * 1.6) - 6 * waits * math.abs(math.sin(t * 23)))
			wall.flap.CFrame = at
				* CFrame.new(0, tall / 2, 0)
				* CFrame.Angles(-lid - math.pi / 2, 0, 0)
				* CFrame.new(0, 0, -side / 4)
			for _, part in { wall.part, wall.tape, wall.flap, wall.label } do
				part.Transparency = gone
			end
			if open > 0.6 then
				wall.label.Parent = nil
			end
		end
		local from = land + Vector3.new(0, tall * 0.4, 0)
		for index = flying, #pieces do
			local piece = pieces[index]
			local x = (t - piece.start) / FLIGHT
			if x < 0 then
				break -- they are in order
			end
			x = math.min(x, 1)
			-- Overshoots a little and settles.
			local y = 1 + 2.4 * (x - 1) ^ 3 + 1.4 * (x - 1) ^ 2
			local place = from:Lerp(piece.home.Position, y) + Vector3.new(0, 34 * x * (1 - x), 0)
			piece.part.Size = piece.size * math.max(0.12, math.min(1, y))
			piece.part.CFrame = CFrame.new(place) * piece.home.Rotation * CFrame.new():Lerp(piece.spin, 1 - x)
			if piece.part.Parent == nil then
				piece.part.Parent = folder
			end
			if x == 1 and index == flying then
				flying += 1
			end
		end
	end
	draw(0)
	return {
		center = center,
		reach = math.min(math.max(extent.X, extent.Y, extent.Z), 64),
		flat = spot ~= nil,
		draw = draw,
		finish = finish,
	}
end

return Unpack
