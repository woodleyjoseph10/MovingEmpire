--!strict
-- M8: builds the new city from Shared.Config.CityLayout: roads, the company lots, every home finished so far (tools/city/homes,
-- placed by BuildHome.luau), and the buildings, lights and trees (DressCity.luau). A lot without a finished home is a garden, and no job goes there. Run in Studio (Edit) in a separate copy:
--   rojo build tools/city/copy.project.json -o citytest.rbxl
--   require(game.ServerStorage.CityTools.BuildCityRoads)()
-- Rebuilds everything it made. It refuses to touch a map that was not built from this layout.
--
-- One invisible floor at road height carries everything, so no truck can meet a lip; what you see is thin parts
-- that do not collide. The raised sidewalks (BuildSidewalks.luau) carry players only. Where roads cross, each lies a hair lower
-- than the one before (`layer`): two textures at the same height would flicker.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local BuildHome = require(script.Parent.BuildHome)
local BuildSidewalks = require(script.Parent.BuildSidewalks)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLook = require(script.Parent.CityLook)
local CityPath = require(ReplicatedStorage.Shared.Logic.CityPath)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local DressCity = require(script.Parent.DressCity)
local DressLawns = require(script.Parent.DressLawns)

local WORLD = 2040 -- a part can be at most 2,048 long
local TOP = { ground = 0, walk = 0.05, road = 0.1, mark = 0.13 }
-- Width of the grass down the middle of an avenue.
local MEDIAN = 8
local rgb = Color3.fromRGB
local COLOR = {
	road = CityLook.GROUND.road.color,
	alley = CityLook.GROUND.alley.color,
	walk = CityLook.GROUND.walk.color,
	line = rgb(224, 188, 84),
	lane = rgb(233, 233, 233),
	grey = CityLook.GROUND.yard.color,
}
-- District ground: min x, min z, max x, max z.
local GROUND: { { any } } = {
	{ "Residential", -292, -1000, 250, -30 },
	{ "PremiumEstates", -1000, -1000, -292, -30 },
	{ "Commercial", 250, -1000, 1000, 85 },
	{ "Downtown", 0, 85, 1000, 1000 },
	{ "Industrial", -1000, -30, 0, 1000 },
	{ "Industrial", 0, -30, 250, 85 },
}
-- What each colour is made of; paint and markings stay plain.
local MATERIAL: { [Color3]: Enum.Material } = {}
for _, kind in { "road", "alley", "walk", "yard" } do
	MATERIAL[CityLook.GROUND[kind].color] = CityLook.GROUND[kind].material
end
local drops: { BuildSidewalks.Gap }, paths: { BuildSidewalks.Gap } = {}, {}
local lines: { { CityPath.Piece } } = {}
for index, road in CityLayout.ROADS do
	lines[index] = CityPath.centreline(road.points, road.bend)
end

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = MATERIAL[color] or Enum.Material.SmoothPlastic
	p.Color, p.Size, p.CFrame = color, size, cframe
	p.Parent = parent
	return p
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Roads and ground stay loaded everywhere: a truck never outruns them, and flat parts cost next to nothing.
local function alwaysLoaded(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = name, Enum.ModelStreamingMode.Persistent
	model.Parent = parent
	return model
end

-- A flat strip along a piece, `offset` studs to its right. `extra` lengthens it at both ends.
local function strip(
	parent: Instance,
	name: string,
	piece: CityPath.Piece,
	width: number,
	top: number,
	color: Color3,
	extra: number,
	offset: number?
): Part
	local from, to = Vector3.new(piece.from.X, top, piece.from.Y), Vector3.new(piece.to.X, top, piece.to.Y)
	local cframe = CFrame.lookAt((from + to) / 2, to) * CFrame.new(offset or 0, -0.05, 0)
	return part(parent, name, Vector3.new(width, 0.1, (to - from).Magnitude + extra * 2), cframe, color)
end

local function disc(parent: Instance, center: Vector2, radius: number, top: number, color: Color3)
	local cframe = CFrame.new(center.X, top - 0.05, center.Y) * CFrame.Angles(0, 0, math.pi / 2)
	part(parent, "TurningCircle", Vector3.new(0.1, radius * 2, radius * 2), cframe, color).Shape =
		Enum.PartType.Cylinder
end

-- Zebra crossings lie this far beyond the kerb of the road they lead along, in the line of its sidewalk.
local CROSSING, CROSSING_DEEP = 6, 7

-- True where a painted line would cross a junction, its zebra crossing or a turning circle.
local function inJunction(index: number, point: Vector2): boolean
	for other, road in CityLayout.ROADS do
		local clear = CityLayout.CLASSES[road.class].width / 2 + (if road.class == "Home" then 4 else 13)
		if other ~= index and road.class ~= "Alley" and CityPath.distance(lines[other], point) < clear then
			return true
		end
	end
	for _, circle in CityLayout.TURNING_CIRCLES do
		if (circle - point).Magnitude < CityLayout.TURNING_RADIUS then
			return true
		end
	end
	return false
end

-- The parts of a centre line outside every junction.
local function openPieces(index: number): { CityPath.Piece }
	local result: { CityPath.Piece } = {}
	for _, piece in lines[index] do
		local count = math.ceil((piece.to - piece.from).Magnitude / 4)
		local start: Vector2? = nil
		for i = 1, count do
			local open = not inJunction(index, piece.from:Lerp(piece.to, (i - 0.5) / count))
			if open and start == nil then
				start = piece.from:Lerp(piece.to, (i - 1) / count)
			end
			if start and (not open or i == count) then
				local stop = piece.from:Lerp(piece.to, (if open then i else i - 1) / count)
				table.insert(result, { from = start, to = stop, curved = piece.curved })
				start = nil
			end
		end
	end
	return result
end

-- Where a road meets an avenue or a shopping street.
local function findCrossings(): { DressCity.Crossing }
	local result: { DressCity.Crossing } = {}
	local function reach(class: CityLayout.RoadClass): number
		return CityLayout.CLASSES[class].width / 2 + CROSSING
	end
	for index, road in CityLayout.ROADS do
		-- Not inside another junction, and once where two roads run on from each other.
		local function add(other: CityLayout.Road, at: Vector2, out: Vector2)
			for k, third in CityLayout.ROADS do
				if k ~= index and third.class ~= "Alley" and third.class ~= "Home" then
					if CityPath.distance(lines[k], at) < reach(third.class) - 0.5 then
						return
					end
				end
			end
			for _, known in result do
				if known.road == road and (known.at - at).Magnitude < 2 then
					return
				end
			end
			table.insert(result, { road = road, other = other, at = at, out = out })
		end
		for _, piece in lines[index] do
			if road.class == "Alley" or piece.curved then
				continue
			end
			local along = (piece.to - piece.from).Unit
			for otherIndex, other in CityLayout.ROADS do
				if otherIndex == index or other.class == "Alley" or other.class == "Home" then
					continue
				end
				local before: number? = nil
				for distance = 0, (piece.to - piece.from).Magnitude, 0.25 do
					local at = piece.from + along * distance
					local gap = CityPath.distance(lines[otherIndex], at) - reach(other.class)
					if before and before > 0 and gap <= 0 then
						add(other, at, along)
					elseif before and before < 0 and gap >= 0 then
						add(other, at, -along)
					end
					before = gap
				end
			end
		end
	end
	return result
end

-- On the approach to every crossing: a stop line, and on the avenues an arrow in each lane.
local function buildApproaches(marks: Instance, crossings: { DressCity.Crossing })
	for _, crossing in crossings do
		local at = Vector3.new(crossing.at.X, TOP.mark - 0.05, crossing.at.Y)
		local frame = CFrame.lookAt(at, at + Vector3.new(crossing.out.X, 0, crossing.out.Y))
		local avenue = crossing.road.class == "Avenue"
		-- Traffic drives on the right; the median of an avenue stays free.
		local from, to = if avenue then 5 else 1, CityLayout.CLASSES[crossing.road.class].width / 2 - 1
		local line = frame * CFrame.new((from + to) / 2, 0, CROSSING_DEEP / 2 + 2.4)
		part(marks, "StopLine", Vector3.new(to - from, 0.1, 1.2), line, COLOR.lane)
		for _, lane in if avenue then CityLayout.LANES.Avenue else {} do
			local arrow = frame * CFrame.new(lane, 0, CROSSING_DEEP / 2 + 22)
			part(marks, "Arrow", Vector3.new(0.7, 0.1, 5), arrow, COLOR.lane)
			for _, side in { -1, 1 } do
				local half = Instance.new("WedgePart")
				half.Name, half.Anchored, half.CastShadow = "Arrow", true, false
				half.CanCollide, half.CanQuery, half.CanTouch = false, false, false
				half.Material, half.Color = Enum.Material.SmoothPlastic, COLOR.lane
				half.Size = Vector3.new(0.1, 3, 1.4)
				-- Lying flat: its point forwards, its square corner on the shaft.
				local up, forward, out = arrow.UpVector, arrow.LookVector, arrow.RightVector * side
				local middle = (arrow * CFrame.new(side * 0.7, 0, -4)).Position
				half.CFrame = CFrame.fromMatrix(middle, up * side, forward, -out)
				half.Parent = marks
			end
		end
	end
end

-- Mended asphalt here and there, so long roads are not one even grey.
local function buildPatches(roads: Instance)
	local pick = Random.new(9)
	for index, road in CityLayout.ROADS do
		if road.class == "Alley" then
			continue
		end
		for _, piece in lines[index] do
			local along = (piece.to - piece.from).Unit
			local length = (piece.to - piece.from).Magnitude
			for distance = 30, length - 30, 64 do
				local lanes = CityLayout.LANES[road.class]
				local side = lanes[pick:NextInteger(1, #lanes)] * (if pick:NextNumber() < 0.5 then -1 else 1)
				local size = Vector3.new(pick:NextNumber(4, 7), 0.1, pick:NextNumber(6, 20))
				local middle = piece.from + along * (distance + pick:NextNumber(-16, 16))
				if pick:NextNumber() < 0.6 and not inJunction(index, middle) then
					local at = Vector3.new(middle.X, TOP.road + 0.012 - 0.05, middle.Y)
					local frame = CFrame.lookAt(at, at + Vector3.new(along.X, 0, along.Y)) * CFrame.new(side, 0, 0)
					part(roads, "Patch", size, frame, rgb(178, 184, 194)).Material = Enum.Material.Asphalt
				end
			end
		end
	end
end

local function buildRoads(city: Instance): { DressCity.Crossing }
	local walks, roads, marks =
		alwaysLoaded(city, "Sidewalks"), alwaysLoaded(city, "Roads"), alwaysLoaded(city, "Markings")
	for index, road in CityLayout.ROADS do
		local class = CityLayout.CLASSES[road.class]
		local layer = index * 0.0006
		local color = if road.class == "Alley" then COLOR.alley else COLOR.road
		for number, piece in lines[index] do
			-- Corner pieces overlap just enough that their outer edges meet.
			local function overlap(width: number): number
				return if piece.curved then width / 2 * math.tan(math.pi / 48) + 0.05 else 0
			end
			-- An avenue runs on to the far kerb of the road it ends at, so corners are filled.
			if road.class == "Avenue" then
				local along = (piece.to - piece.from).Unit
				piece = {
					from = piece.from - along * (if number == 1 then BuildSidewalks.corner(lines, index, true) else 0),
					to = piece.to + along * (if number == #lines[index]
						then BuildSidewalks.corner(lines, index, false)
						else 0),
					curved = false,
				}
			end
			if class.sidewalk > 0 then
				local width = class.width + class.sidewalk * 2
				strip(
					walks,
					road.name,
					piece,
					width,
					TOP.walk - layer - number % 2 * 0.0003,
					COLOR.walk,
					overlap(width)
				)
			end
			-- Alleys sit a hair lower: another colour at the same height would flicker where they meet.
			local top = if road.class == "Alley" then TOP.road - 0.02 else TOP.road
			strip(roads, road.name, piece, class.width, top - layer - number % 2 * 0.0003, color, overlap(class.width))
		end
		if road.class ~= "Alley" then
			for _, piece in openPieces(index) do
				if road.class == "Avenue" then
					CityLook.cover(strip(marks, "Median", piece, MEDIAN, TOP.mark, COLOR.line, 0), CityLook.GROUND.lawn)
					strip(marks, "Lane", piece, 0.5, TOP.mark, COLOR.lane, 0, -16)
					strip(marks, "Lane", piece, 0.5, TOP.mark, COLOR.lane, 0, 16)
				else
					strip(marks, "Centre", piece, 0.6, TOP.mark, COLOR.line, 0)
				end
			end
		end
	end
	for _, circle in CityLayout.TURNING_CIRCLES do
		disc(walks, circle, CityLayout.TURNING_RADIUS + CityLayout.CLASSES.Home.sidewalk, TOP.walk + 0.002, COLOR.walk)
		-- A hair wider, so it reaches under the kerb stones, which are straight.
		disc(roads, circle, CityLayout.TURNING_RADIUS + 0.2, TOP.road + 0.002, COLOR.road)
	end
	local crossings = findCrossings()
	for _, crossing in crossings do
		local at = Vector3.new(crossing.at.X, TOP.mark - 0.05, crossing.at.Y)
		local frame = CFrame.lookAt(at, at + Vector3.new(crossing.out.X, 0, crossing.out.Y))
		local half = CityLayout.CLASSES[crossing.road.class].width / 2
		for x = 2 - half, half - 2, 4 do
			part(marks, "Crossing", Vector3.new(2, 0.1, CROSSING_DEEP), frame * CFrame.new(x, 0, 0), COLOR.lane)
		end
	end
	buildApproaches(marks, crossings)
	buildPatches(roads)
	return crossings
end

-- Which way a lot faces: the side nearest a home street, and how far the kerb is.
local function facing(lot: CityLayout.Home): (Vector2, number)
	local class = CityLayout.CLASSES.Home
	for gap = 0, 20 do
		for _, side in { Vector2.new(0, 1), Vector2.new(0, -1), Vector2.new(1, 0), Vector2.new(-1, 0) } do
			local point = lot.center + side * (lot.size * side:Abs() / 2 + Vector2.one * gap)
			for index, road in CityLayout.ROADS do
				if
					road.class == "Home"
					and CityPath.distance(lines[index], point) <= class.width / 2 + class.sidewalk
				then
					return side, gap + class.sidewalk
				end
			end
			for _, circle in CityLayout.TURNING_CIRCLES do
				if (circle - point).Magnitude <= CityLayout.TURNING_RADIUS + class.sidewalk then
					return side, gap + class.sidewalk
				end
			end
		end
	end
	error(`{lot.name} faces no street`)
end

-- From a point on a lot's front edge to the road, going `side`.
local function toRoad(point: Vector2, side: Vector2): number
	for gap = 0, 60, 0.5 do
		local at = point + side * gap
		for index, road in CityLayout.ROADS do
			if road.class == "Home" and CityPath.distance(lines[index], at) <= CityLayout.CLASSES.Home.width / 2 then
				return gap
			end
		end
		for _, circle in CityLayout.TURNING_CIRCLES do
			if (circle - at).Magnitude <= CityLayout.TURNING_RADIUS then
				return gap
			end
		end
	end
	error(`no road ahead of {point}`)
end

local function site(parent: Instance, name: string, displayName: string, district: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("DisplayName", displayName)
	model:SetAttribute("District", district)
	model.Parent = parent
	return model
end

local function zone(model: Model, size: Vector3, cframe: CFrame): Part
	local z = part(model, "Zone", size, cframe, COLOR.walk)
	z.Transparency = 1
	model.PrimaryPart = z
	return z
end

-- Item spots on the floor in `frame`, in rows of `perRow`; the first row is nearest the street.
local function boxSpots(model: Model, frame: CFrame, count: number, perRow: number, gap: number, color: Color3)
	local spots = folder(model, "BoxSpots")
	for index = 0, count - 1 do
		local x, z = (index % perRow - (perRow - 1) / 2) * gap, (index // perRow) * 8
		-- The bottom face is the floor the item rests on.
		local spot = part(
			spots,
			string.format("Spot%02d", index + 1),
			Vector3.new(2, 0.2, 2),
			frame * CFrame.new(x, TOP.road + 0.1, z),
			color
		)
		spot.Transparency = 1
	end
end

local function marker(model: Model, cframe: CFrame)
	part(model, "Marker", Vector3.new(2, 2, 2), cframe, COLOR.walk).Transparency = 1
end

-- Every finished home is a pickup and a drop-off. Returns false for a garden.
local function buildLot(lot: CityLayout.Home, city: Instance, properties: Instance, library: BuildHome.Library): boolean
	local side, kerb = facing(lot)
	local out = Vector3.new(side.X, 0, side.Y)
	local center = Vector3.new(lot.center.X, 0, lot.center.Y)
	-- In the lot's own frame -Z points at the street.
	local frame = CFrame.lookAt(center, center + out)
	local across = math.abs(side.X) * lot.size.Y + math.abs(side.Y) * lot.size.X
	local deep = math.abs(side.X) * lot.size.X + math.abs(side.Y) * lot.size.Y

	local lawn = frame * CFrame.new(0, TOP.walk - 0.02 - 0.05, 0)
	CityLook.cover(part(city, lot.name, Vector3.new(across, 0.1, deep), lawn, COLOR.grey), CityLook.GROUND.lawn)
	local plan = BuildHome.plan(lot.name)
	if plan == nil then
		BuildHome.garden(library, frame, across, deep, city)
		return false
	end
	assert(
		plan.across == across and plan.deep == deep and plan.category == lot.category,
		`{lot.name} is for another lot`
	)

	local label = string.gsub(string.sub(lot.name, 6), "(%a)(%d)", "%1 %2")
	local district = if lot.category == "Estate" then "PremiumEstates" else "Residential"
	local model = site(properties, lot.name, label, district)
	-- The lot and the street up to its centre line, where the truck parks.
	local reach = kerb + CityLayout.CLASSES.Home.width / 2
	local height = if plan.upper then 28 else 16
	zone(model, Vector3.new(across, height, deep + reach), frame * CFrame.new(0, height / 2, -reach / 2))
	marker(model, frame * CFrame.new(0, 1.1, -deep / 2 - kerb))
	local function kerbAt(x: number): number
		local edge = frame * Vector3.new(x, 0, -deep / 2)
		return toRoad(Vector2.new(edge.X, edge.Z), side)
	end
	BuildHome.build(library, plan, frame, kerbAt, model)
	for _, s in plan.slabs do
		if s[6] then
			local x0, x1 = s[2] - plan.cx, s[3] - plan.cx
			table.insert(if s[1] == "Drive" then drops else paths, {
				frame = frame * CFrame.new((x0 + x1) / 2, 0, -deep / 2),
				half = (x1 - x0) / 2,
				reach = math.max(kerbAt(x0), kerbAt(x1)) + 2,
			})
		end
	end
	return true
end

-- A shop, office or industrial site: a loading bay over one half of the road and its sidewalk, on the
-- side with nothing else in the way. Also a pickup and a drop-off.
local BAY_LENGTH = 44
local function buildSite(s: CityLayout.Site, properties: Instance): DressCity.Bay
	local definition = Districts.get(s.district)
	assert(definition, s.district)
	local center = Vector3.new(s.center.X, 0, s.center.Y)
	for index, road in CityLayout.ROADS do
		for _, piece in lines[index] do
			if CityPath.distance({ piece }, s.center) > 1.5 then
				continue
			end
			local class = CityLayout.CLASSES[road.class]
			local depth = class.width / 2 + class.sidewalk
			local along = (piece.to - piece.from).Unit
			for _, sign in { 1, -1 } do
				local inward = Vector2.new(-along.Y, along.X) * sign
				local clear = true
				for other, otherRoad in CityLayout.ROADS do
					local width = CityLayout.CLASSES[otherRoad.class].width
					for _, slide in { -BAY_LENGTH / 2, 0, BAY_LENGTH / 2 } do
						local point = s.center + along * slide + inward * (depth - class.sidewalk / 2)
						clear = clear and (other == index or CityPath.distance(lines[other], point) > width / 2 + 6)
					end
				end
				-- In the bay's own frame -Z points away from the road.
				local frame = CFrame.lookAt(center, center + Vector3.new(inward.X, 0, inward.Y))
				local bay = { name = s.name, frame = frame, depth = depth }
				if clear and DressCity.fits(bay, lines) then
					local model = site(properties, s.name, s.displayName, s.district)
					local middle = frame * CFrame.new(0, 0, -depth / 2)
					zone(model, Vector3.new(BAY_LENGTH, 16, depth), middle * CFrame.new(0, 8, 0))
					-- The paint stops at the grass in the middle of an avenue.
					local inner = if road.class == "Avenue" then MEDIAN / 2 else 0
					local painted = depth - inner
					local paint = frame * CFrame.new(0, 0, -inner - painted / 2)
					local pad = part(
						model,
						"LoadingBay",
						Vector3.new(BAY_LENGTH, 0.1, painted),
						paint * CFrame.new(0, TOP.mark + 0.02 - 0.05, 0),
						COLOR.lane
					)
					pad.Transparency = 0.9
					-- Painted on the road like a real bay: a frame and the word.
					local lines3: { { number } } = {
						{ 0, painted / 2 - 0.4, BAY_LENGTH, 0.5 },
						{ 0, 0.4 - painted / 2, BAY_LENGTH, 0.5 },
						{ BAY_LENGTH / 2 - 0.25, 0, 0.5, painted },
						{ 0.25 - BAY_LENGTH / 2, 0, 0.5, painted },
					}
					for _, l in lines3 do
						local at = paint * CFrame.new(l[1], TOP.mark - 0.02, l[2])
						part(model, "BayLine", Vector3.new(l[3], 0.1, l[4]), at, COLOR.line)
					end
					local word = part(
						model,
						"BayLine",
						Vector3.new(20, 0.1, 5),
						paint * CFrame.new(0, TOP.mark + 0.03 - 0.05, painted / 2 - 5),
						COLOR.lane
					)
					word.Transparency = 1
					BuildHome.write(word, Enum.NormalId.Top, "LOADING", COLOR.line, 160)
					marker(model, middle * CFrame.new(0, 1.1, 0))
					-- Further out where the building keeps its doorstep.
					local out = if DressCity.blockFront(s.name) then 8.5 else 6
					boxSpots(model, frame * CFrame.new(0, 0, out - depth), 6, 6, 6, definition.color)
					local back = frame * CFrame.new(0, 0, -depth) * CFrame.Angles(0, math.pi, 0)
					table.insert(drops, { frame = back, half = BAY_LENGTH / 2, reach = class.sidewalk + 2 })
					return bay
				end
			end
		end
	end
	error(`{s.name} has no clear side`)
end

-- The company lots (docs/COMPANY_BASE.md): a plot for the office on the left, the truck yard and a gate
-- with the company's name on the right. Measured from the middle of the lot, -Z towards Depot Avenue.
local BAYS, BAY_WIDE, BAY_LONG = 5, 10.7, 37
local BAYS_FROM = -3.5
-- The way in: a truck drives straight out of any bay. Wider on the left, where the rear of a long one swings out.
local GATE_X, GATE_HALF = CityLayout.GATE_X, 31.5
-- A truck is up to 14 high.
local SIGN_Y, SIGN = 19.5, Vector3.new(40, 5, 0.8)

-- The plot of the office; its models stand a little higher than the lawn round them.
local PLOT = CFrame.new(-31, 0, -10)
local EARTH, RAISED = rgb(150, 130, 100), 0.12
-- What lies behind the office, from the yard step on: what it is, that step, its place on the lot and its solid size.
local YARD_THINGS: { { any } } = {
	{ "Pallets", 2, CFrame.new(-18, 0, 30), Vector3.new(9.6, 3.6, 4) },
	{ "Container", 3, CFrame.new(-38, 0, 29) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(8.2, 8.5, 20.2) },
	{ "Forklift", 4, CFrame.new(-19, 0, 21.5) * CFrame.Angles(0, 0.4, 0), Vector3.new(3.8, 7, 7) },
	{ "FuelTank", 5, CFrame.new(-39, 0, 20.5) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(6, 7.6, 12.8) },
	{ "FloodLight", 5, CFrame.new(-10, 0, 31), Vector3.new(1.6, 20, 1.6) },
}

-- The plan of an office: assets/blender/base (one design per lot).
local function officePlan(lot: string, index: number): BuildHome.Plan
	local name = `{lot:gsub("_", "")}_Office{index}`
	return assert(BuildHome.plan(name), name)
end

-- Works for the owner of the lot only (CompanyController switches it on for them).
local function ownerPrompt(parent: Instance, name: string, action: string, object: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = name, action, object
	prompt.KeyboardKeyCode, prompt.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled = 9, false, false
	prompt.Parent = parent
	prompt:AddTag("UpgradePrompt")
end

local function buildOffice(parent: Instance, frame: CFrame, library: BuildHome.Library, lot: string, index: number)
	local model = Instance.new("Model")
	model.Name = `Office{index}`
	-- The path to the door ends at the sidewalk, one stud past the plot.
	BuildHome.build(library, officePlan(lot, index), frame * PLOT * CFrame.new(0, RAISED, 0), function(): number
		return CityLayout.CLASSES.Home.sidewalk + 1
	end, model)
	-- The first desk of a plan is the one at the door: the Company menu for the lot's owner (CompanyController).
	local desk = assert(model:FindFirstChild("ME_Desk", true), "ME_Desk")
	ownerPrompt(desk, "DeskPrompt", "Open", "Company menu")
	model.Parent = parent
end

-- Lines round the bays that are open, bare earth where there is none yet, and the lot's own garage as the last step.
local function buildYard(parent: Instance, frame: CFrame, library: BuildHome.Library, lot: string, step: Base.Step)
	local model = Instance.new("Model")
	model.Name = step.id
	-- The garage wears the colours of the headquarters.
	local plan = officePlan(lot, #Base.STEPS.Office)
	local paint = CityLook.siding(rgb(plan.paint[1], plan.paint[2], plan.paint[3])).color
	local tiles = CityLook.rich(rgb(plan.tiles[1], plan.tiles[2], plan.tiles[3]))
	local function pieces(name: string, at: CFrame)
		for suffix, tint in { [""] = false, _Paint = paint, _Tiles = tiles } :: { [string]: any } do
			if library[`ME_{name}{suffix}`] then
				BuildHome.mesh(library, name .. suffix, at, model, tint or nil)
			end
		end
	end
	for index = 0, step.bays do
		local x = BAYS_FROM + index * BAY_WIDE
		part(model, "BayLine", Vector3.new(0.4, 0.1, BAY_LONG), frame * CFrame.new(x, TOP.mark, 14.5), COLOR.lane)
	end
	local rest = (BAYS - step.bays) * BAY_WIDE
	if rest > 0 then
		local x = BAYS_FROM + BAYS * BAY_WIDE - rest / 2
		part(model, "Earth", Vector3.new(rest - 1, 0.1, BAY_LONG), frame * CFrame.new(x, TOP.mark, 14.5), EARTH)
	end
	if step.effect.truckSpeedBonus then
		-- As wide as the way out of the outer bays needs, as high as the tallest truck.
		local left, right = BAYS_FROM - 2.4, BAYS_FROM + BAYS * BAY_WIDE + 3.6
		local middle, width = (left + right) / 2, right - left
		local garage = `{lot:gsub("_", "")}_Garage`
		pieces(garage, frame)
		BuildHome.details(library, garage, frame, model, paint)
		BuildHome.lit(library, garage, frame, model)
		for _, wall in
			{
				{ CFrame.new(left, 7.6, 17.4), Vector3.new(0.5, 15.2, 33) },
				{ CFrame.new(right, 7.6, 17.4), Vector3.new(0.5, 15.2, 33) },
				{ CFrame.new(middle, 7.6, 34), Vector3.new(width, 15.2, 0.6) },
			} :: { { any } }
		do
			BuildHome.block(model, "Collision", frame * wall[1], wall[2])
		end
	end
	for _, thing in YARD_THINGS do
		if step.index >= thing[2] then
			local at = frame * thing[3]
			pieces(thing[1], at)
			BuildHome.block(model, "Collision", at * CFrame.new(0, thing[4].Y / 2, 0), thing[4])
		end
	end
	model.Parent = parent
end

local function buildCompanyLot(parent: Instance, designs: Instance, library: BuildHome.Library, plan: CityLayout.Lot)
	local lot = folder(parent, plan.name)
	local frame = CFrame.new(plan.center.X, 0, plan.center.Y)
	local w, d = plan.size.X, plan.size.Y
	part(lot, "Yard", Vector3.new(w, 0.1, d), frame * CFrame.new(0, TOP.mark - 0.05, 0), COLOR.grey)
	local bays = folder(lot, "TruckSpawns")
	-- The sign and the bays stand beside this: a distance model only supports parts that never change.
	local look = Instance.new("Model")
	look.Name, look.LevelOfDetail = "Look", Enum.ModelLevelOfDetail.SLIM
	for index = 0, BAYS - 1 do
		local x = BAYS_FROM + index * BAY_WIDE
		local at = frame * CFrame.new(x + BAY_WIDE / 2, TOP.road + 0.1, 14.5)
		part(bays, `Spot{index + 1}`, Vector3.new(10, 0.2, BAY_LONG), at, COLOR.lane).Transparency = 1
	end
	-- As big as the largest office.
	local plot =
		part(look, "OfficePlot", Vector3.new(40, 0.1, 50), frame * PLOT * CFrame.new(0, TOP.mark, 0), COLOR.walk)
	CityLook.cover(plot, CityLook.GROUND.lawn)
	local steps = folder(designs, plan.name)
	for index in Base.STEPS.Office do
		buildOffice(steps, frame, library, plan.name, index)
	end
	for _, step in Base.STEPS.Yard do
		buildYard(steps, frame, library, plan.name, step)
	end
	-- What the server starts with, so that the map looks right without it too.
	for _, track in Base.TRACKS do
		local first = (steps:FindFirstChild(`{track}1`) :: Instance):Clone()
		first.Name = `{track}Step`
		first.Parent = lot
	end
	-- Ahead of the spawn point: opens the Company menu for the lot's owner (CompanyController).
	local board = BuildHome.block(
		lot,
		"UpgradeSign",
		frame * CFrame.new(-8.6, 4.2, -6),
		Vector3.new(4.4, 2.6, 0.4),
		rgb(52, 92, 168)
	)
	BuildHome.block(look, "Post", frame * CFrame.new(-8.6, 1.5, -6), Vector3.new(0.4, 3, 0.4), COLOR.lane)
	BuildHome.write(board, Enum.NormalId.Front, "UPGRADES", rgb(255, 255, 255), 90)
	ownerPrompt(board, "SignPrompt", "Upgrade", "Company base")
	-- Behind the office, looking at the bays: LotLifeSystem puts the bought equipment on it.
	local rack = frame * CFrame.new(-13.5, 0, 21) * CFrame.Angles(0, -math.pi / 2, 0)
	BuildHome.mesh(library, "EquipmentRack", rack, look)
	BuildHome.block(lot, "EquipmentRack", rack * CFrame.new(0, 3.8, 0), Vector3.new(8.6, 7.6, 2.6))
	for _, side in { -1, 1 } do
		local post = frame * CFrame.new(GATE_X + side * GATE_HALF, 11, 1 - d / 2)
		BuildHome.block(look, "Post", post, Vector3.new(0.8, 22, 0.8), COLOR.lane)
		BuildHome.block(look, "Collision", post, Vector3.new(0.8, 22, 0.8))
	end
	local gate = frame * CFrame.new(GATE_X, SIGN_Y, 1 - d / 2)
	BuildHome.block(look, "Beam", gate * CFrame.new(0, 2, 0), Vector3.new(GATE_HALF * 2, 0.6, 0.6), COLOR.lane)
	local sign = BuildHome.block(lot, "Sign", gate, SIGN, rgb(52, 92, 168))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		BuildHome.write(sign, face, "FREE LOT", rgb(255, 255, 255), 260)
	end
	-- A steel fence at the back and on both sides; between two lots there is one.
	local function fence(from: Vector2, to: Vector2)
		local a, b = frame * Vector3.new(from.X, 0, from.Y), frame * Vector3.new(to.X, 0, to.Y)
		local length = (b - a).Magnitude
		local pieces = math.round(length / 8)
		local line = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		for k = 1, pieces do
			local at = line * CFrame.new(((k - 0.5) / pieces - 0.5) * length, 0, 0)
			local piece = BuildHome.mesh(library, "SteelFence", at, look)
			piece.Size *= Vector3.new(length / pieces / 8, 1, 1)
			piece.CastShadow = false
		end
		BuildHome.block(look, "Collision", line * CFrame.new(0, 2.6, 0), Vector3.new(length, 5.2, 0.6))
	end
	local side, front, back = w / 2 + 1.5, 2 - d / 2, d / 2 - 2
	fence(Vector2.new(-side, back), Vector2.new(side, back))
	fence(Vector2.new(-side, front), Vector2.new(-side, back))
	if plan == CityLayout.LOTS[#CityLayout.LOTS] then
		fence(Vector2.new(side, front), Vector2.new(side, back))
	end
	-- Between the office and the bays, looking at both; the first camera hangs 12 studs behind the player.
	local home = Instance.new("SpawnLocation")
	home.Name = "ReturnPoint"
	home.Anchored, home.CanCollide, home.CanQuery, home.Transparency = true, false, false, 1
	home.Size, home.Duration = Vector3.new(4, 0.2, 4), 0
	home.CFrame = frame * CFrame.new(-6.5, TOP.road + 0.1, -22) * CFrame.Angles(0, math.pi, 0)
	home.Parent = lot
	look.Parent = lot
	table.insert(drops, {
		frame = frame * CFrame.new(GATE_X, 0, -d / 2),
		half = GATE_HALF - 0.5,
		reach = CityLayout.CLASSES.Avenue.sidewalk + 2,
	})
end

-- The gas station, and where the park's paths meet the sidewalk (DressPark.luau).
local function otherGaps()
	table.insert(drops, { frame = DressCity.GAS_ENTRANCE, half = 32, reach = 14 })
	for _, out in { Vector3.new(0, 0, 66), Vector3.new(0, 0, -66), Vector3.new(96, 0, 0), Vector3.new(-96, 0, 0) } do
		local at = Vector3.new(0, 0, -380) + out
		table.insert(paths, { frame = CFrame.lookAt(at, at + out), half = 4.2, reach = 10 })
	end
end

return function(): string
	table.clear(drops)
	table.clear(paths)
	local old: { Instance } = {}
	for _, name in { "District", "City" } do
		local root = Workspace:FindFirstChild(name)
		if root then
			assert(root:GetAttribute("Layout") == CityLayout.ID, `Workspace.{name} is another map: use a separate copy`)
			table.insert(old, root)
		end
	end
	-- Only once both are known to be ours.
	for _, root in old do
		root:Destroy()
	end

	local city, district = folder(Workspace, "City"), folder(Workspace, "District")
	city:SetAttribute("Layout", CityLayout.ID)
	district:SetAttribute("Layout", CityLayout.ID)
	local floor = part(
		alwaysLoaded(city, "FloorModel"),
		"Floor",
		Vector3.new(WORLD, 4, WORLD),
		CFrame.new(0, TOP.road - 2, 0),
		COLOR.road
	)
	floor.CanCollide, floor.CanQuery, floor.Transparency = true, true, 1
	-- Realistic suits the textured surfaces; phones fall back by themselves at low graphics quality.
	Lighting.LightingStyle = Enum.LightingStyle.Realistic
	Lighting.PrioritizeLightingQuality = false
	local base = Workspace:FindFirstChild("Baseplate")
	if base and base:IsA("BasePart") then
		-- Hidden, at the height a Rojo sync gives it, level with the district ground: "rojo build" leaves out Position.
		base.Transparency = 1
		base.Position = Vector3.new(0, -base.Size.Y / 2, 0)
	end
	local ground = alwaysLoaded(city, "Ground")
	for _, g in GROUND do
		local definition = Districts.get(g[1])
		assert(definition, g[1])
		local size = Vector3.new(g[4] - g[2], 0.1, g[5] - g[3])
		local cframe = CFrame.new((g[2] + g[4]) / 2, TOP.ground - 0.05, (g[3] + g[5]) / 2)
		CityLook.cover(part(ground, g[1], size, cframe, COLOR.grey), CityLook.GROUND.ground)
	end

	local crossings = buildRoads(city)
	local properties = folder(district, "Properties")
	-- Stays empty: a place with a Marker is a drop-off too (World/District.luau).
	folder(district, "Destinations")
	local lots = alwaysLoaded(city, "Lots")
	local library = BuildHome.loadLibrary()
	local homes = 0
	for _, lot in CityLayout.HOMES do
		homes += if buildLot(lot, lots, properties, library) then 1 else 0
	end
	local bays: { DressCity.Bay } = {}
	for _, s in CityLayout.SITES do
		table.insert(bays, buildSite(s, properties))
	end
	local companyLots = folder(district, "Lots")
	local oldDesigns = ServerStorage:FindFirstChild("CompanyLots")
	if oldDesigns then
		oldDesigns:Destroy()
	end
	local designs = folder(ServerStorage, "CompanyLots")
	for _, plan in CityLayout.LOTS do
		buildCompanyLot(companyLots, designs, library, plan)
	end
	otherGaps()
	local walks = assert(city:FindFirstChild("Sidewalks"), "Sidewalks")
	local kerbs = BuildSidewalks.build(walks, lines, drops, paths, function(slope: BasePart)
		-- Between the streets of Downtown everything is paved (PLAZAS in DressYards).
		local paved = CityLook.area(slope.Position) == "Downtown" and slope.Position.X < 690
		CityLook.cover(slope, if paved then CityLook.GROUND.cityWalk else CityLook.GROUND.lawn)
	end)
	local dressed = DressCity.build(city, library, bays, lines, crossings, drops)
	dressed ..= `\n{DressLawns.build(city, district, library)} tufts of grass`
	ChangeHistoryService:SetWaypoint("Build M8 city")
	local count = 0
	for _, root in { city, district } do
		for _, item in root:GetDescendants() do
			count += if item:IsA("BasePart") then 1 else 0
		end
	end
	return `{#CityLayout.ROADS} roads, {homes} homes on {#CityLayout.HOMES} lots, {#CityLayout.SITES} sites, {count} parts, {kerbs} of them sidewalks\n{dressed}`
end
