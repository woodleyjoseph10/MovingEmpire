--!strict
-- The raised sidewalks (called by BuildCityRoads.luau): a slab and a kerb stone along both sides of every road and round the
-- turning circles, and a grass slope behind them down to the lawn. They stop at other roads and slope down to the ground
-- at every gap (driveways, loading bays, the company lots, the gas station). Players walk on them; trucks pass through
-- (Server.World.CollisionGroups), because their flat base stops at any step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLook = require(script.Parent.CityLook)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local CollisionGroups = require(ServerScriptService.Server.World.CollisionGroups)

-- `frame` stands at the back of the sidewalk, -Z towards the road: open `half` studs to each side for `reach` studs.
export type Gap = { frame: CFrame, half: number, reach: number }
type Lines = { { CityPath.Piece } }
-- The road surface of one piece: `before` and `after` lengthen it, the sidewalk runs on `walkBefore` and `walkAfter`.
type Surface = {
	road: number,
	from: Vector2,
	along: Vector2,
	length: number,
	half: number,
	walk: number,
	before: number,
	after: number,
	walkBefore: number,
	walkAfter: number,
}

local rgb = Color3.fromRGB
local TOP = CityLayout.SIDEWALK_TOP
local G = CityLook.GROUND
local WALK, STONE, PATH = G.walk.color, G.kerb.color, G.path.color
-- Downtown has its own paving.
local CITY: { [Color3]: Color3 } = { [WALK] = G.cityWalk.color, [STONE] = G.cityKerb.color }
-- The lines between the paving slabs, and about how far apart they are.
local JOINT, SLAB = rgb(196, 194, 188), 8
CITY[JOINT] = rgb(182, 186, 194)
local SLOPE, VERGE = 2.5, 2.2
-- How far the kerb stone reaches over the asphalt.
local OVER = 0.15
-- How finely to look for the ends of a stretch; nothing in the plan is narrower.
local STEP = 2
local CIRCLE_PIECES = 32

local BuildSidewalks = {}

local function tone(color: Color3, at: Vector2): Color3
	return if at.X > 0 and at.Y > 85 then CITY[color] or color else color
end

-- Half the width and the sidewalk of the road that a road meets end to end at a square corner, else 0, 0.
function BuildSidewalks.corner(lines: Lines, index: number, atStart: boolean): (number, number)
	local own = lines[index]
	local piece = if atStart then own[1] else own[#own]
	local at = if atStart then piece.from else piece.to
	for other, road in CityLayout.ROADS do
		if other == index or road.class == "Alley" then
			continue
		end
		for _, theirs in { lines[other][1], lines[other][#lines[other]] } do
			local touching = (theirs.from - at).Magnitude < 1 or (theirs.to - at).Magnitude < 1
			if touching and math.abs((theirs.to - theirs.from).Unit:Dot((piece.to - piece.from).Unit)) < 0.5 then
				local class = CityLayout.CLASSES[road.class]
				return class.width / 2, class.sidewalk
			end
		end
	end
	return 0, 0
end

local function solid(parent: Instance, shape: string, size: Vector3, cframe: CFrame, color: Color3): BasePart
	local p = Instance.new(shape) :: Part
	p.Name = "Sidewalk"
	p.Anchored, p.CanTouch, p.CastShadow = true, false, false
	p.Material = Enum.Material.Concrete
	p.CollisionGroup = CollisionGroups.SIDEWALK
	p.Color, p.Size, p.CFrame = color, size, cframe
	p.Parent = parent
	return p
end

-- A solid piece of sidewalk that is not beside a road (a cafe terrace).
function BuildSidewalks.terrace(parent: Instance, frame: CFrame, width: number, depth: number)
	solid(
		parent,
		"Part",
		Vector3.new(width, TOP, depth),
		frame * CFrame.new(0, TOP / 2, 0),
		tone(WALK, Vector2.new(frame.X, frame.Z))
	)
end

-- The same with a round outline, for a block at a bend. A little lower, so it never flickers through a terrace.
function BuildSidewalks.round(parent: Instance, x: number, z: number, radius: number)
	local p = solid(
		parent,
		"Part",
		Vector3.new(TOP, radius * 2, radius * 2),
		CFrame.new(x, TOP / 2 - 0.02, z) * CFrame.Angles(0, 0, math.pi / 2),
		tone(WALK, Vector2.new(x, z))
	) :: Part
	p.Shape = Enum.PartType.Cylinder
end

-- The ground a gap and its slopes take up: x0, z0, x1, z1.
function BuildSidewalks.area(gap: Gap): (number, number, number, number)
	local a = gap.frame * Vector3.new(-gap.half - SLOPE, 0, 0)
	local b = gap.frame * Vector3.new(gap.half + SLOPE, 0, -gap.reach)
	return math.min(a.X, b.X), math.min(a.Z, b.Z), math.max(a.X, b.X), math.max(a.Z, b.Z)
end

local function inGap(gaps: { Gap }, point: Vector2, margin: number): boolean
	for _, gap in gaps do
		local at = gap.frame:PointToObjectSpace(Vector3.new(point.X, 0, point.Y))
		if math.abs(at.X) < gap.half + margin and at.Z < 2 and at.Z > -gap.reach then
			return true
		end
	end
	return false
end

-- Stretches of `state` from `from` to `to`; nil is left out. Ends are exact to a few hundredths of a stud.
local function stretches(
	from: number,
	to: number,
	state: (number) -> string?
): { { from: number, to: number, state: string } }
	local result = {}
	local start, current = from, state(from + 0.01)
	local function close(at: number)
		if current and at - start > 0.05 then
			table.insert(result, { from = start, to = at, state = current })
		end
	end
	local last = from + 0.01
	local steps = math.ceil((to - from) / STEP)
	for i = 1, steps do
		local at = math.min(from + (to - from) * i / steps, to - 0.01)
		local found = state(at)
		if found ~= current then
			local low, high = last, at
			for _ = 1, 7 do
				local middle = (low + high) / 2
				if state(middle) == current then
					low = middle
				else
					high = middle
				end
			end
			close(high)
			start, current = high, state(at)
		end
		last = at
	end
	close(to)
	return result
end

-- `drops`: where the sidewalk is down at road level. `paths`: where a garden path meets it. Returns the number of parts.
function BuildSidewalks.build(
	parent: Instance,
	lines: Lines,
	drops: { Gap },
	paths: { Gap },
	grass: (BasePart) -> ()
): number
	local surfaces: { Surface } = {}
	for index, road in CityLayout.ROADS do
		local class = CityLayout.CLASSES[road.class]
		local startHalf, startWalk = BuildSidewalks.corner(lines, index, true)
		local endHalf, endWalk = BuildSidewalks.corner(lines, index, false)
		for number, piece in lines[index] do
			local first, last = number == 1, number == #lines[index]
			-- Only avenues are filled up to the far kerb (BuildCityRoads).
			local fills = road.class == "Avenue"
			-- Corner pieces are drawn a little longer, so their outer edges meet.
			local bend = if piece.curved then class.width / 2 * math.tan(math.pi / 48) + 0.05 else 0
			table.insert(surfaces, {
				road = index,
				from = piece.from,
				along = (piece.to - piece.from).Unit,
				length = (piece.to - piece.from).Magnitude,
				half = class.width / 2,
				walk = class.sidewalk,
				before = if first and fills then startHalf else bend,
				after = if last and fills then endHalf else bend,
				walkBefore = if first then startHalf + startWalk else 0,
				walkAfter = if last then endHalf + endWalk else 0,
			})
		end
	end

	-- On the asphalt of any road but `except`, `within` studs from its edge; with `walks`, on its sidewalk too.
	local function onRoad(point: Vector2, except: number?, walks: boolean, within: number?): boolean
		for _, s in surfaces do
			if s.road == except then
				continue
			end
			local at = point - s.from
			local t = at:Dot(s.along)
			local side = math.abs(at.X * s.along.Y - at.Y * s.along.X)
			local before, after = s.before, s.after
			if walks then
				-- In a bend the pieces are too short to cover the outside of the sidewalk between them.
				local wider = (s.half + s.walk) / s.half
				before = math.max(s.walkBefore, before * wider)
				after = math.max(s.walkAfter, after * wider)
			end
			if
				side < s.half - (within or 0) + (if walks then s.walk else 0)
				and t > -before
				and t < s.length + after
			then
				return true
			end
		end
		return false
	end
	local function inCircle(point: Vector2, extra: number): boolean
		for _, circle in CityLayout.TURNING_CIRCLES do
			if (circle - point).Magnitude < CityLayout.TURNING_RADIUS + extra then
				return true
			end
		end
		return false
	end

	-- Not with the slabs: those stay loaded everywhere, these lines only show from close by.
	local paving = Instance.new("Folder")
	paving.Name = "Paving"
	paving.Parent = parent.Parent

	local count = 0
	-- One side of one piece. `half`: from its line to the kerb. `road`: its own road, nil for a circle.
	-- `grow`: how much longer it is per stud away from the line, at both ends (the outside of a bend; negative inside).
	local function side(
		from: Vector2,
		along: Vector2,
		out: Vector2,
		length: number,
		half: number,
		walk: number,
		road: number?,
		before: number,
		after: number,
		grow: number
	)
		local function point(distance: number, beyond: number): Vector2
			return from + along * distance + out * beyond
		end
		local function onOther(at: Vector2, within: number): boolean
			return onRoad(at, road, false, within) or (road ~= nil and inCircle(at, -within))
		end
		local along3, out3 = Vector3.new(along.X, 0, along.Y), Vector3.new(out.X, 0, out.Y)
		local function frame(at: Vector2, y: number, look: Vector3): CFrame
			local position = Vector3.new(at.X, y, at.Y)
			return CFrame.lookAt(position, position + look)
		end
		local function open(distance: number, within: number): string?
			local front, back = point(distance, half + 0.1), point(distance, half + walk - 0.1)
			if onOther(front, within) or onOther(back, within) then
				return nil
			elseif inGap(drops, front, SLOPE) or inGap(drops, back, SLOPE) then
				return "Gap"
			end
			return "Walk"
		end
		local function slab(distance: number): string?
			return open(distance, 0)
		end
		local function stone(distance: number): string?
			local ahead = point(distance, half - 0.5)
			return if onRoad(ahead, nil, false) or inCircle(ahead, 0) then open(distance, OVER) else nil
		end
		local function verge(distance: number): string?
			local at = point(distance, half + walk + 0.4)
			if onRoad(at, road, true) or (road ~= nil and inCircle(at, CityLayout.CLASSES.Home.sidewalk)) then
				return nil
			elseif inGap(drops, at, SLOPE) then
				return nil
			end
			return if inGap(paths, at, 0) then "Path" else "Grass"
		end
		-- A bar from `inner` to `outer` studs off the line, sloping down where it ends at a gap.
		local function bar(inner: number, outer: number, top: number, color: Color3, state: (number) -> string?)
			local longer = math.max(inner * grow, outer * grow)
			local runs = stretches(-before - longer, length + after + longer, state)
			local middle, width = (inner + outer) / 2, outer - inner
			for index, run in runs do
				if run.state ~= "Walk" then
					continue
				end
				local at = point((run.from + run.to) / 2, middle)
				local size = Vector3.new(width, top + 0.15, run.to - run.from)
				solid(parent, "Part", size, frame(at, top / 2 - 0.075, along3), tone(color, at))
				count += 1
				local slabs = if color == WALK then math.round((run.to - run.from) / SLAB) else 0
				for k = 1, slabs do
					-- Just above the kerb stone, so the line runs on to the edge.
					local line = point(run.from + (run.to - run.from) * (k - 0.5) / slabs, middle)
					-- Where two sidewalks meet, the lines would cross.
					if not onRoad(line, road, true) then
						local size3 = Vector3.new(width, 0.1, 0.16)
						local joint = solid(paving, "Part", size3, frame(line, top - 0.005, along3), tone(JOINT, at))
						joint.CanCollide, joint.CanQuery = false, false
						count += 1
					end
				end
				for _, turn in { -1, 1 } do
					local next = runs[index + turn]
					local edge = if turn == 1 then run.to else run.from
					if
						next
						and next.state == "Gap"
						and math.abs((if turn == 1 then next.from else next.to) - edge) < 0.1
					then
						local foot = point(edge + turn * SLOPE / 2, middle)
						local ramp = Vector3.new(width, top, SLOPE)
						solid(parent, "WedgePart", ramp, frame(foot, top / 2, along3 * turn), tone(color, at))
						count += 1
					end
				end
			end
		end
		bar(half, half + walk, TOP, WALK, slab)
		-- A hair higher and over the edge of the asphalt, so it always shows as one line.
		bar(half - OVER, half + 0.95, TOP + 0.03, STONE, stone)
		local longer = math.max(half * grow, (half + walk + VERGE) * grow)
		for _, run in stretches(-before - longer, length + after + longer, verge) do
			local at = point((run.from + run.to) / 2, half + walk + VERGE / 2)
			local high = TOP - 0.02
			local size = Vector3.new(run.to - run.from, high, VERGE)
			local slope = solid(parent, "WedgePart", size, frame(at, high / 2, out3), PATH)
			slope.Name = "Verge"
			if run.state == "Grass" then
				grass(slope)
			end
			count += 1
		end
	end

	for index, road in CityLayout.ROADS do
		local class = CityLayout.CLASSES[road.class]
		if class.sidewalk == 0 then
			continue
		end
		local pieces = lines[index]
		local own = 0
		for _, s in surfaces do
			if s.road ~= index then
				continue
			end
			own += 1
			local bend = 0
			if pieces[own].curved then
				-- Towards the middle of the bend: 1 right, -1 left.
				local other = pieces[if pieces[own + 1] then own + 1 else own - 1]
				local turn = (other.to - other.from).Unit
				bend = math.sign(s.along.X * turn.Y - s.along.Y * turn.X) * (if pieces[own + 1] then 1 else -1)
			end
			for _, sign in { 1, -1 } do
				local out = Vector2.new(-s.along.Y, s.along.X) * sign
				local grow = -bend * sign * math.tan(math.pi / 48)
				local before, after = s.walkBefore, s.walkAfter
				side(s.from, s.along, out, s.length, s.half, s.walk, index, before, after, grow)
			end
		end
		task.wait()
	end
	local step = 2 * math.pi / CIRCLE_PIECES
	local radius = CityLayout.TURNING_RADIUS / math.cos(step / 2)
	for _, circle in CityLayout.TURNING_CIRCLES do
		for k = 1, CIRCLE_PIECES do
			local a = circle + Vector2.new(math.cos(k * step), math.sin(k * step)) * radius
			local b = circle + Vector2.new(math.cos((k + 1) * step), math.sin((k + 1) * step)) * radius
			local out = ((a + b) / 2 - circle).Unit
			local along, long = (b - a).Unit, (b - a).Magnitude
			side(a, along, out, long, 0, CityLayout.CLASSES.Home.sidewalk, nil, 0, 0, math.tan(step / 2))
		end
	end
	return count
end

return BuildSidewalks
