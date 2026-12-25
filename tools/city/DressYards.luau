--!strict
-- What lies between the buildings (called by DressCity.luau, before its trees, hedges and bins): the yards and garages of
-- the homes, fenced factory yards, paving and parking behind the shops, City Square, planted medians, the lake and the
-- mounds in open land. Models: assets/blender/city/yards.py. Every yard is as big as the free land beside its building allows.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildHome = require(script.Parent.BuildHome)
local BuildSidewalks = require(script.Parent.BuildSidewalks)
local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local CityLook = require(script.Parent.CityLook)
local TimeOfDay = require(ReplicatedStorage.Shared.Config.TimeOfDay)

export type Rect = { x0: number, z0: number, x1: number, z1: number }
export type Site = {
	city: Instance,
	props: Instance,
	library: BuildHome.Library,
	-- Every building outside the homes: ground level under its middle, front -Z.
	standing: { { name: string, frame: CFrame, w: number, d: number } },
	-- True when nothing stands there and it is `margin` studs from every sidewalk. What contains `own` does not count.
	free: (rect: Rect, margin: number, own: Vector3?) -> boolean,
	-- The same, looking only at loading bays and driveways.
	open: (rect: Rect) -> boolean,
	take: (rect: Rect) -> (),
	groveAt: (at: CFrame) -> Model,
	car: (at: CFrame) -> (),
}
type Way = "Back" | "Left" | "Right"

local rgb = Color3.fromRGB
local GROUND = CityLook.GROUND

-- What stops you: width, depth, height.
local SOLID: { [string]: { number } } = {
	GardenShed = { 8.4, 6.4, 9 },
	Grill = { 2.8, 1.8, 3.4 },
	PatioSet = { 4, 4, 2.4 },
	Loungers = { 7.2, 5, 1.4 },
	Trampoline = { 9, 9, 2.8 },
	VegBed = { 8, 4, 1.4 },
	FirePit = { 3.8, 3.8, 1 },
	DogHouse = { 2.8, 3.6, 3.6 },
	Container = { 8.2, 20.2, 8.5 },
	Trailer = { 8.6, 34.2, 13 },
	Forklift = { 3.8, 7, 7 },
	Pallets = { 9.6, 4, 3.6 },
	Drums = { 5, 4.6, 5 },
	PipeStack = { 8.8, 14, 5 },
	CableReel = { 3.5, 5.2, 5.2 },
	FuelTank = { 6, 12.8, 7.6 },
	GuardBooth = { 5.2, 5.2, 7.6 },
	FloodLight = { 1.6, 1.6, 20 },
	MarketStall = { 8.4, 3, 7 },
	Kiosk = { 7, 7, 10 },
	Boulders = { 6, 4.6, 2.6 },
}
-- The ground one piece of a yard needs: width, depth. Trees have no entry in SOLID (gardenProp makes the trunk).
local ROOM: { [string]: { number } } = {
	GardenShed = { 11, 10 },
	Grill = { 8, 6 },
	PatioSet = { 12, 12 },
	Loungers = { 10, 10 },
	GardenSwing = { 12, 9 },
	Trampoline = { 12, 12 },
	VegBed = { 11, 7 },
	FirePit = { 13, 13 },
	DogHouse = { 8, 6 },
	Tree = { 11, 11 },
	Container = { 10, 21 },
	Trailer = { 11, 36 },
	Forklift = { 6, 11 },
	Pallets = { 12, 6 },
	Drums = { 7, 7 },
	PipeStack = { 11, 15 },
	CableReel = { 6, 7 },
	FuelTank = { 9, 14 },
}
-- What people do in the garden behind each kind of home.
local GARDENS: { [CityLayout.HomeCategory]: { string } } = {
	Starter = { "GardenShed", "VegBed", "Tree", "GardenSwing", "Grill", "PatioSet" },
	Family = { "Trampoline", "PatioSet", "GardenShed", "Tree", "DogHouse", "GardenSwing" },
	Modern = { "Loungers", "FirePit", "Tree", "Grill", "VegBed" },
	Apartments = { "PatioSet", "Tree", "FirePit", "VegBed", "PatioSet" },
	Estate = { "Loungers", "Tree", "PatioSet", "FirePit", "Tree", "GardenShed" },
}
-- Stains of the board fences; one per home, in turn.
local STAINS = { rgb(168, 124, 86), rgb(206, 200, 188), rgb(132, 104, 82), rgb(150, 156, 158), rgb(186, 148, 106) }
-- Every garage is another design and stands once: name, width, depth, only on the estates.
local GARAGES: { { any } } = {
	{ "GarageCourt", 25.4, 20.4, true },
	{ "GarageManor", 26.6, 20, true },
	{ "GarageLodge", 15.8, 19, true },
	{ "GarageGable", 15.8, 20, false },
	{ "GarageHip", 15.8, 18.6, false },
	{ "GarageBarn", 16.4, 20, false },
	{ "GarageFlat", 16, 19.2, false },
	{ "GarageShed", 15, 20, false },
	{ "GarageSide", 16.6, 18, false },
}
-- What a works yard stores.
local STORES: { [string]: { string } } = {
	NorthWarehouse = { "Trailer", "Pallets", "Forklift", "Pallets", "Trailer" },
	FreightYard = { "Container", "Container", "Forklift", "Container", "Trailer" },
	LogisticsCenter = { "Trailer", "Trailer", "Pallets", "Container", "Forklift" },
	RailDepot = { "Container", "CableReel", "Container", "PipeStack", "Pallets" },
	ColdStorage = { "Trailer", "Pallets", "FuelTank", "Forklift" },
	LumberYard = { "PipeStack", "Pallets", "Forklift", "Pallets" },
	ToolWorks = { "Drums", "PipeStack", "CableReel", "Container", "Pallets" },
	GlassWorks = { "Pallets", "Container", "Forklift", "Drums", "Pallets" },
	PowerPlant = { "FuelTank", "CableReel", "FuelTank", "CableReel", "Drums" },
	SodaFactory = { "Drums", "Pallets", "Trailer", "FuelTank", "Pallets" },
	HQ = { "Pallets", "Container", "Pallets" },
	FleetGarage = { "Drums", "Container", "FuelTank", "Pallets" },
}
local STEEL = { rgb(164, 84, 66), rgb(74, 104, 132), rgb(196, 150, 82), rgb(92, 124, 104), rgb(172, 176, 178) }
-- City Square: the middle of the ring road and half the island inside it.
local SQUARE, SQUARE_HALF = Vector3.new(250, 0, 295), 38
-- The lake inside Lake Loop, and its size (`LAKE` in yards.py).
local LAKE, LAKE_SIZE = Vector3.new(-20, 0, -740), Vector2.new(72, 44)
local WATER = rgb(86, 126, 142)
-- Beside the road on open land: about x, z, the way it looks, the text.
local BILLBOARDS: { { any } } = {
	{ -398, -112, Vector3.new(0, 0, 1), "MOVING EMPIRE\nWE CARRY IT ALL" },
	{ 420, 66, Vector3.new(0, 0, -1), "MARKET STREET\nSHOPS & CAFES" },
	{ -430, 96, Vector3.new(-1, 0, 0), "MOVERS WANTED\nJOIN THE CREW" },
}

-- The blocks of the old Downtown, paved from street to street: x0, z0, x1, z1. Roads and sidewalks lie on top.
local PLAZAS: { { number } } = {
	{ 70, 135, 490, 275 },
	{ 70, 315, 490, 450 },
	{ 530, 135, 680, 275 },
	{ 290, 85, 490, 100 },
}
-- Gardens in what is left of them, the largest first.
local GARDEN_SIZES =
	{ Vector2.new(34, 24), Vector2.new(24, 34), Vector2.new(24, 18), Vector2.new(18, 24), Vector2.new(15, 12) }

local DressYards = {}

local function worldRect(frame: CFrame, x0: number, z0: number, x1: number, z1: number): Rect
	-- Everything stands square to the axes.
	local a, b = frame * Vector3.new(x0, 0, z0), frame * Vector3.new(x1, 0, z1)
	return {
		x0 = math.min(a.X, b.X),
		z0 = math.min(a.Z, b.Z),
		x1 = math.max(a.X, b.X),
		z1 = math.max(a.Z, b.Z),
	}
end

local function slab(
	parent: Instance,
	frame: CFrame,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number,
	look: CityLook.Surface
)
	if x1 - x0 < 0.2 or z1 - z0 < 0.2 then
		return
	end
	local at = frame * CFrame.new((x0 + x1) / 2, top - 0.05, (z0 + z1) / 2)
	CityLook.cover(BuildHome.block(parent, "Path", at, Vector3.new(x1 - x0, 0.1, z1 - z0), look.color), look)
end

-- Returns a line for the person who ran it.
function DressYards.build(site: Site): string
	local library, props = site.library, site.props
	local pick = Random.new(11)
	local counts = { yards = 0, garages = 0, lots = 0, mounds = 0, beds = 0, gardens = 0 }

	local function put(name: string, frame: CFrame, parent: Instance, tint: Color3?)
		local s = SOLID[name]
		for _, suffix in { "", "_Paint" } do
			if library[`ME_{name}{suffix}`] then
				local part = BuildHome.mesh(library, name .. suffix, frame, parent, if suffix == "" then nil else tint)
				part.CastShadow = s ~= nil and s[3] > 3
			end
		end
		if s then
			BuildHome.block(parent, "Collision", frame * CFrame.new(0, s[3] / 2, 0), Vector3.new(s[1], s[3], s[2]))
		end
	end

	-- A row of fence between two points of `frame`. Where a neighbour's fence already stands there is no second one.
	local fences: { { at: Vector3, alongX: boolean } } = {}
	local function fence(frame: CFrame, from: Vector2, to: Vector2, kind: string, tint: Color3?)
		local a, b = frame * Vector3.new(from.X, 0, from.Y), frame * Vector3.new(to.X, 0, to.Y)
		local length = (b - a).Magnitude
		if length < 2 then
			return
		end
		local long = if kind == "HedgeRow" then 9.6 else 8
		local pieces = math.max(1, math.round(length / long))
		local line = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		local alongX = math.abs((b - a).X) > math.abs((b - a).Z)
		local stands = false
		for k = 1, pieces do
			local at = line * CFrame.new(((k - 0.5) / pieces - 0.5) * length, 0, 0)
			local double = false
			for _, other in fences do
				local gap = other.at - at.Position
				local along, aside = if alongX then gap.X else gap.Z, if alongX then gap.Z else gap.X
				double = double or (other.alongX == alongX and math.abs(along) < 5 and math.abs(aside) < 8)
			end
			if not double then
				stands = true
				table.insert(fences, { at = at.Position, alongX = alongX })
				local part = BuildHome.mesh(library, kind, at, site.groveAt(at), tint)
				if kind == "HedgeRow" then
					part.CFrame = at * CFrame.new(0, part.Size.Y / 2, 0)
				end
				part.Size *= Vector3.new(length / pieces / long, 1, 1)
				part.CastShadow = false
			end
		end
		if stands then
			BuildHome.block(props, "Collision", line * CFrame.new(0, 2.6, 0), Vector3.new(length, 5.2, 0.6))
		end
	end

	-- How far the free land beside `w` by `d` studs reaches, up to `limit`. The sides start `from` studs along the front.
	local function grow(
		frame: CFrame,
		w: number,
		d: number,
		way: Way,
		limit: number,
		margin: number,
		from: number,
		back: number
	): number
		local reach = 0
		for try = 2, limit, 2 do
			local rect = if way == "Back"
				then worldRect(frame, -w / 2, d / 2, w / 2, d / 2 + try)
				elseif way == "Left" then worldRect(frame, -w / 2 - try, from, -w / 2, d / 2 + back)
				else worldRect(frame, w / 2, from, w / 2 + try, d / 2 + back)
			if not site.free(rect, margin, frame.Position) then
				break
			end
			reach = try
		end
		return reach
	end

	-- Stands `names` in a row in the strip x0..x1, z0..z1 of `frame`, against the side away from the building.
	local function fill(
		frame: CFrame,
		x0: number,
		z0: number,
		x1: number,
		z1: number,
		names: { string },
		start: number,
		place: (name: string, at: CFrame) -> (),
		gap: number
	)
		local alongX = x1 - x0 > z1 - z0
		local long, deep = if alongX then x1 - x0 else z1 - z0, if alongX then z1 - z0 else x1 - x0
		local at, tries = 1.5, 0
		while tries < #names * 2 do
			local name = names[(start + tries) % #names + 1]
			tries += 1
			local room = ROOM[name]
			-- Turned a quarter when it only fits lengthwise.
			local turned = room[2] > deep
			local across, along = if turned then room[1] else room[2], if turned then room[2] else room[1]
			if across > deep or at + along > long - 1 then
				continue
			end
			local u, v = at + along / 2, deep - across / 2
			local spot = if alongX
				then frame * CFrame.new(x0 + u, 0, z0 + v)
				else frame * CFrame.new(if x0 < 0 then x1 - v else x0 + v, 0, z0 + u) * CFrame.Angles(
					0,
					if x0 < 0 then -math.pi / 2 else math.pi / 2,
					0
				)
			place(name, if turned then spot * CFrame.Angles(0, math.pi / 2, 0) else spot)
			at += along + gap
		end
	end

	-- The homes ------------------------------------------------------------------------------------------------------
	local used: { [string]: boolean } = {}
	local properties = assert(workspace:FindFirstChild("District"), "District"):FindFirstChild("Properties") :: Instance

	local function garden(index: number, lot: CityLayout.Home, plan: BuildHome.Plan, model: Model)
		local w, d = plan.across, plan.deep
		local zone = assert(model.PrimaryPart, lot.name)
		-- The lot's own frame, -Z at the street (`buildLot` in BuildCityRoads made the zone from it).
		local frame = zone.CFrame * CFrame.new(0, -zone.Size.Y / 2, (zone.Size.Z - d) / 2)
		local shell = assert(model:FindFirstChild("Shell"), "Shell") :: Instance
		local collision = assert(model:FindFirstChild("Collision"), "Collision") :: Instance
		-- The fences start this far behind the front of the lot.
		local from = 14 - d / 2
		local back = grow(frame, w, d, "Back", 30, 3, 0, 0)
		local left = grow(frame, w, d, "Left", 24, 3, from, back)
		local right = grow(frame, w, d, "Right", 24, 3, from, back)
		local x0, x1, z1 = -w / 2 - left, w / 2 + right, d / 2 + back
		site.take(worldRect(frame, x0 - 1, from, x1 + 1, z1 + 1))
		slab(props, frame, x0, d / 2, x1, z1, 0.03, GROUND.lawn)
		slab(props, frame, x0, from, -w / 2, d / 2, 0.03, GROUND.lawn)
		slab(props, frame, w / 2, from, x1, d / 2, 0.03, GROUND.lawn)

		-- The house and its garden pieces in the lot's frame.
		local function blocked(cx: number, cz: number, hw: number, hd: number): boolean
			local shift = d / 2 + plan.yb
			for _, c in plan.colliders do
				if
					math.abs(c[1] - plan.cx - cx) < c[4] / 2 + hw
					and math.abs(c[3] + shift - cz) < c[6] / 2 + hd
					and c[2] - c[5] / 2 < 12
				then
					return true
				end
			end
			for _, g in plan.props do
				if math.abs(g[2] - plan.cx - cx) < hw + 1.6 and math.abs(shift - g[3] - cz) < hd + 1.6 then
					return true
				end
			end
			return false
		end

		local estate = lot.category == "Estate"
		local garageRect: { number }? = nil
		for _, s in plan.slabs do
			local middle = (s[2] + s[3]) / 2 - plan.cx
			local function toZ(y: number): number
				return d / 2 + plan.yb - y
			end
			if s[1] == "Path" and s[6] then
				local z = -d / 2 + 2.5
				while z < toZ(s[4]) - 1.5 do
					for _, x in { s[2] - 1 - plan.cx, s[3] + 1 - plan.cx } do
						if not blocked(x, z, 0.4, 0.4) then
							put("PathLight", frame * CFrame.new(x, 0, z), shell)
						end
					end
					z += 7.5
				end
			elseif s[1] == "Drive" and s[6] and not garageRect then
				for _, g in GARAGES do
					local name, gw, gd = g[1], g[2], g[3]
					if garageRect or used[name] or g[4] ~= estate then
						continue
					end
					-- As far back as it goes, straight behind the drive or a little to the side.
					for front = math.floor(z1 - gd - 1), -d / 2 + 22, -1 do
						for _, aside in { 0, 2, -2, 4, -4, 6, -6 } do
							local x, z = middle + aside, front + gd / 2
							local inside = x - gw / 2 > x0 + 0.6 and x + gw / 2 < x1 - 0.6
							if
								not garageRect
								and inside
								and front < toZ(s[4]) + 9
								and not blocked(x, z, gw / 2 + 0.6, gd / 2 + 0.6)
							then
								garageRect = { x, z, gw / 2 + 1, gd / 2 + 1 }
								used[name] = true
								counts.garages += 1
								local at = frame * CFrame.new(x, 0, z)
								local p = plan.paint
								local siding = CityLook.siding(rgb(p[1], p[2], p[3]))
								BuildHome.mesh(library, name, at, shell)
								CityLook.cover(BuildHome.mesh(library, `{name}_Paint`, at, shell, siding.color), siding)
								BuildHome.block(
									collision,
									"Collision",
									at * CFrame.new(0, 5, 0),
									Vector3.new(gw - 1.6, 10, gd - 1.8)
								)
								-- The drive runs on to its door.
								slab(
									shell,
									frame,
									x - gw / 2 + 1.6,
									math.min(toZ(s[4]), front) - 7,
									x + gw / 2 - 1.6,
									front + 1.2,
									0.065,
									{ material = GROUND.path.material, color = rgb(188, 184, 176) }
								)
							end
						end
					end
				end
				if lot.category == "Family" or lot.category == "Starter" then
					for _, side in { 1, -1 } do
						local x = (if side == 1 then s[3] else s[2]) - plan.cx + side * 1.6
						if index % 2 == 0 and not blocked(x, from - 6, 1.4, 2.4) and math.abs(x) < w / 2 - 1 then
							BuildHome.prop(
								library,
								"BasketballHoop",
								frame * CFrame.new(x, 0, from - 6) * CFrame.Angles(0, side * math.pi / 2, 0),
								shell,
								1
							)
							break
						end
					end
				end
			end
		end

		-- Estates and the flats have hedges, the rest boards.
		local hedge = estate or lot.category == "Apartments"
		local kind = if hedge then "HedgeRow" else "YardFence_Paint"
		local stain = if hedge then nil else STAINS[index % #STAINS + 1]
		fence(frame, Vector2.new(x0, z1), Vector2.new(x1, z1), kind, stain)
		fence(frame, Vector2.new(x0, from), Vector2.new(x0, z1), kind, stain)
		fence(frame, Vector2.new(x1, from), Vector2.new(x1, z1), kind, stain)
		if left >= 4 then
			fence(frame, Vector2.new(x0, from), Vector2.new(-w / 2, from), kind, stain)
		end
		if right >= 4 then
			fence(frame, Vector2.new(w / 2, from), Vector2.new(x1, from), kind, stain)
		end

		local function stand(name: string, at: CFrame)
			local here = frame:PointToObjectSpace(at.Position)
			local g = garageRect
			if g and math.abs(here.X - g[1]) < g[3] + 6 and math.abs(here.Z - g[2]) < g[4] + 6 then
				return
			end
			local grove = site.groveAt(at)
			if name == "Tree" then
				BuildHome.gardenProp(library, "TreeStreet", at, grove, pick:NextNumber(0.8, 1.05))
				return
			elseif name == "PatioSet" or name == "Loungers" then
				slab(props, at, -5.6, -5.6, 5.6, 5.6, 0.06, GROUND.path)
			end
			put(name, at * CFrame.Angles(0, math.rad(pick:NextInteger(-12, 12)), 0), grove, stain or rgb(206, 200, 188))
		end
		local names = GARDENS[lot.category]
		if back >= 8 then
			fill(frame, x0 + 1, d / 2, x1 - 1, z1 - 1, names, index, stand, 2.5)
		end
		if left >= 8 then
			fill(frame, x0 + 1, from + 1, -w / 2, d / 2, names, index + 2, stand, 2.5)
		end
		if right >= 8 then
			fill(frame, w / 2, from + 1, x1 - 1, d / 2, names, index + 4, stand, 2.5)
		end
		-- Low planting along the fence at the back.
		if back >= 4 then
			for x = x0 + 4, x1 - 4, 9 do
				local at = frame * CFrame.new(x + pick:NextNumber(-1.5, 1.5), 0, z1 - 2)
				local low = if pick:NextNumber() < 0.75 then "GrassTuft" else "Boxwood"
				BuildHome.prop(library, low, at, site.groveAt(at), pick:NextNumber(0.6, 0.85)).CastShadow = false
			end
		end
		counts.yards += 1
	end
	for index, lot in CityLayout.HOMES do
		local model, plan = properties:FindFirstChild(lot.name), BuildHome.plan(lot.name)
		if model and model:IsA("Model") and plan then
			garden(index, lot, plan, model)
		end
	end

	-- The works and the depot: a paved yard behind a steel fence, open at the front beside the building ------------------
	local function works(index: number, b: { name: string, frame: CFrame, w: number, d: number })
		local frame, w, d = b.frame, b.w, b.d
		local back = grow(frame, w, d, "Back", 40, 4, 0, 0)
		local left = grow(frame, w, d, "Left", 38, 4, -d / 2, back)
		local right = grow(frame, w, d, "Right", 38, 4, -d / 2, back)
		local x0, x1, z0, z1 = -w / 2 - left, w / 2 + right, -d / 2, d / 2 + back
		site.take(worldRect(frame, x0 - 1, z0 - 4, x1 + 1, z1 + 1))
		slab(props, frame, x0, z0 - 1.6, x1, z1, 0.05, GROUND.yard)
		fence(frame, Vector2.new(x0, z1), Vector2.new(x1, z1), "SteelFence")
		fence(frame, Vector2.new(x0, z0), Vector2.new(x0, z1), "SteelFence")
		fence(frame, Vector2.new(x1, z0), Vector2.new(x1, z1), "SteelFence")
		-- The gate is in the wider side.
		local gate = if left > right then -1 else 1
		for _, side in { -1, 1 } do
			local wide = if side == -1 then left else right
			local a, c = side * w / 2, side * (w / 2 + wide)
			if side == gate and wide >= 18 then
				fence(frame, Vector2.new(a + side * 15, z0), Vector2.new(c, z0), "SteelFence")
				if wide >= 26 then
					put("GuardBooth", frame * CFrame.new(a + side * 19, 0, z0 + 5), site.groveAt(frame))
				end
			elseif wide >= 3 then
				fence(frame, Vector2.new(a, z0), Vector2.new(c, z0), "SteelFence")
			end
		end
		local names = STORES[b.name] or STORES.HQ
		local function stand(name: string, at: CFrame)
			put(name, at, site.groveAt(at), STEEL[pick:NextInteger(1, #STEEL)])
		end
		if back >= 7 then
			fill(frame, x0 + 1, d / 2 + 1, x1 - 1, z1 - 1, names, index, stand, 4)
		end
		if left >= 8 then
			fill(frame, x0 + 1, z0 + 12, -w / 2 - 1, d / 2, names, index + 2, stand, 5)
		end
		if right >= 8 then
			fill(frame, w / 2 + 1, z0 + 12, x1 - 1, d / 2, names, index + 3, stand, 5)
		end
		if back >= 6 or left >= 6 or right >= 6 then
			local corner = frame * CFrame.new(if gate == 1 then x1 - 2 else x0 + 2, 0, z1 - 2)
			put("FloodLight", CFrame.lookAt(corner.Position, frame.Position), site.groveAt(corner))
		end
	end

	-- Shops and the old Downtown: paving round the building, parking behind it when there is room ------------------------
	local function shop(index: number, b: { name: string, frame: CFrame, w: number, d: number })
		local frame, w, d = b.frame, b.w, b.d
		local downtown = CityLook.area(frame.Position) == "Downtown"
		local back = grow(frame, w, d, "Back", 44, 3, 0, 0)
		local left = grow(frame, w, d, "Left", 16, 3, -d / 2, back)
		local right = grow(frame, w, d, "Right", 16, 3, -d / 2, back)
		local x0, x1, z0, z1 = -w / 2 - left, w / 2 + right, -d / 2, d / 2 + back
		site.take(worldRect(frame, x0, z0 - 2, x1, z1))
		local paving = if downtown then GROUND.cityWalk else GROUND.path
		slab(props, frame, x0, z0 - 1.6, x1, d / 2 + math.min(back, 7), 0.045, paving)
		local bin = frame * CFrame.new(w / 4, 0, d / 2 + 3.2)
		if back >= 7 then
			local dumpster = BuildHome.prop(library, "Dumpster", bin * CFrame.Angles(0, math.pi, 0), props, 1)
			BuildHome.block(props, "Collision", dumpster.CFrame, dumpster.Size)
		end
		if back >= 28 and x1 - x0 >= 30 then
			counts.lots += 1
			slab(props, frame, x0, d / 2 + 7, x1, z1, 0.05, GROUND.road)
			if math.max(left, right) >= 12 then
				local side = if right >= left then 1 else -1
				local a, c = side * (w / 2 + 1), side * (w / 2 + math.max(left, right))
				slab(props, frame, math.min(a, c), z0 - 1.6, math.max(a, c), d / 2 + 7, 0.06, GROUND.road)
			end
			-- Bays along the far edge, a planted bed at each end.
			local first, last = x0 + 5, x1 - 5
			local bays = math.floor((last - first) / 9.4)
			local wide = (last - first) / bays
			for k = 0, bays do
				local line = frame * CFrame.new(first + k * wide, 0.03, z1 - 9.5)
				BuildHome.block(props, "Bay", line, Vector3.new(0.45, 0.1, 17), rgb(226, 226, 220))
				if k < bays and pick:NextNumber() < 0.42 then
					site.car(frame * CFrame.new(first + (k + 0.5) * wide, 0.05, z1 - 9.8))
				end
			end
			for _, x in { x0 + 2.4, x1 - 2.4 } do
				slab(props, frame, x - 2.2, z1 - 18, x + 2.2, z1 - 0.4, 0.14, GROUND.lawn)
				for _, z in { z1 - 14, z1 - 5 } do
					local at = frame * CFrame.new(x, 0.1, z)
					BuildHome.prop(library, "Boxwood", at, site.groveAt(at), 0.8).CastShadow = false
				end
			end
			local lamp = frame * CFrame.new((x0 + x1) / 2, 0, z1 - 0.6)
			BuildHome.mesh(library, "StreetLamp", lamp, props).CastShadow = false
			BuildHome.mesh(library, "StreetLamp_Glow", lamp, props, TimeOfDay.LAMP)
		elseif back >= 8 then
			slab(props, frame, x0, d / 2 + 7, x1, z1, 0.045, paving)
			for x = x0 + 5, x1 - 5, 15 do
				local at = frame * CFrame.new(x, 0, z1 - 2.6)
				BuildHome.prop(library, "RoundPlanter", at, site.groveAt(at), 1.1).CastShadow = false
			end
		end
		-- The strips beside it: a bench under a tree, or a rack for bikes.
		for _, side in { -1, 1 } do
			local wide = if side == -1 then left else right
			local drive = back >= 28 and x1 - x0 >= 30 and wide >= 12 and wide == math.max(left, right)
			if wide >= 5 and not drive then
				local x = side * (w / 2 + wide / 2)
				for k, z in { z0 + 4, z0 + 13, z0 + 22 } do
					if z > d / 2 + back - 3 then
						break
					end
					local at = frame * CFrame.new(x, 0, z)
					local grove = site.groveAt(at)
					local which = (index + k + side) % 3
					if which == 0 then
						BuildHome.prop(library, "Bench", at * CFrame.Angles(0, side * math.pi / 2, 0), grove, 1)
					elseif which == 1 and wide >= 7 then
						BuildHome.prop(library, "TreeGrate", at, grove, 1).CastShadow = false
						BuildHome.prop(library, "Elm", at, grove, 0.8)
						BuildHome.block(grove, "Trunk", at * CFrame.new(0, 2, 0), Vector3.new(2, 4, 2))
					else
						BuildHome.prop(library, "RoundPlanter", at, grove, 1).CastShadow = false
					end
				end
			end
		end
	end
	for index, b in site.standing do
		if b.name == "GasStation" or b.name == "DepotGarage" or b.frame.Y > 0.1 then
			continue
		elseif STORES[b.name] then
			works(index, b)
		else
			shop(index, b)
		end
	end

	-- City Square -----------------------------------------------------------------------------------------------------
	local function square()
		local top = CityLayout.SIDEWALK_TOP
		BuildSidewalks.terrace(props, CFrame.new(SQUARE), SQUARE_HALF * 2, SQUARE_HALF * 2)
		site.take(worldRect(CFrame.new(SQUARE), -SQUARE_HALF, -SQUARE_HALF, SQUARE_HALF, SQUARE_HALF))
		local middle = CFrame.new(SQUARE) * CFrame.new(0, top, 0)
		local model = Instance.new("Model")
		model.Name, model.LevelOfDetail = "CitySquare", Enum.ModelLevelOfDetail.SLIM
		-- A ring of pale stone under the fountain.
		for _, ring in { { 19, GROUND.cityKerb }, { 17.6, GROUND.path } } :: { { any } } do
			local at = middle * CFrame.new(0, ring[1] * -0.002 + 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2)
			local disc = BuildHome.block(model, "Path", at, Vector3.new(0.1, ring[1] * 2, ring[1] * 2), ring[2].color)
			disc.Shape, disc.Material = Enum.PartType.Cylinder, ring[2].material
		end
		BuildHome.mesh(library, "CityFountain", middle, model)
		BuildHome.block(model, "Collision", middle * CFrame.new(0, 1.2, 0), Vector3.new(24, 2.4, 14))
		BuildHome.block(model, "Collision", middle * CFrame.new(0, 1.2, 0), Vector3.new(14, 2.4, 24))
		BuildHome.block(model, "Collision", middle * CFrame.new(0, 6, 0), Vector3.new(7, 12, 7))
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				-- A raised lawn in every corner, with a tree and flowers.
				local bed = middle * CFrame.new(sx * 26, 0, sz * 26)
				local stone = BuildHome.block(
					model,
					"Kerb",
					bed * CFrame.new(0, 0.3, 0),
					Vector3.new(19, 0.6, 19),
					GROUND.kerb.color
				)
				stone.Material, stone.CanCollide = GROUND.kerb.material, true
				CityLook.cover(
					BuildHome.block(
						model,
						"Lawn",
						bed * CFrame.new(0, 0.34, 0),
						Vector3.new(17.8, 0.6, 17.8),
						GROUND.lawn.color
					),
					GROUND.lawn
				)
				BuildHome.prop(
					library,
					"Maple",
					bed * CFrame.new(sx * 2, 0.6, sz * 2) * CFrame.Angles(0, sx * 2 + sz, 0),
					model,
					1
				)
				BuildHome.block(model, "Trunk", bed * CFrame.new(sx * 2, 4, sz * 2), Vector3.new(2, 8, 2))
				BuildHome.prop(library, "FlowerStrip", bed * CFrame.new(0, 0.6, sz * -7), model, 1).CastShadow = false
				BuildHome.prop(library, "HedgeRow", bed * CFrame.new(0, 0.6, sz * 7.4), model, 1).CastShadow = false
				local seat = middle * CFrame.new(sx * 14.5, 0, sz * 14.5)
				BuildHome.prop(library, "Bench", CFrame.lookAt(seat.Position, middle.Position), model, 1)
				local lamp = middle * CFrame.new(sx * 14, 0, sz * 33)
				BuildHome.mesh(library, "Lantern", lamp, props).CastShadow = false
				BuildHome.mesh(library, "Lantern_Glow", lamp, props, TimeOfDay.LAMP)
				-- Two market stalls at the north and south side.
				local stall = middle
					* CFrame.new(sx * 7, 0, sz * 32)
					* CFrame.Angles(0, if sz == 1 then 0 else math.pi, 0)
				put("MarketStall", stall, model, STEEL[(sx + sz * 2 + 6) % #STEEL + 1])
			end
			put("Kiosk", middle * CFrame.new(sx * 31, 0, sx * 7) * CFrame.Angles(0, sx * math.pi / 2, 0), model)
			put("PatioSet", middle * CFrame.new(sx * 30, 0, sx * -6), model)
		end
		model.Parent = props
	end
	square()

	-- Downtown gardens: raised lawns with trees, a hedge and a bench, on paved ground ----------------------------------
	for _, p in PLAZAS do
		slab(props, CFrame.identity, p[1], p[2], p[3], p[4], 0.02, GROUND.cityWalk)
		for _, size in GARDEN_SIZES do
			for x = p[1] + size.X / 2, p[3] - size.X / 2, 4 do
				for z = p[2] + size.Y / 2, p[4] - size.Y / 2, 4 do
					local at = CFrame.new(x, 0, z)
					local w, d = size.X / 2, size.Y / 2
					local rect = worldRect(at, -w - 2, -d - 2, w + 2, d + 2)
					if not site.free(rect, 1) then
						continue
					end
					site.take(rect)
					counts.gardens += 1
					local grove = site.groveAt(at)
					slab(grove, at, -w, -d, w, d, 0.42, GROUND.cityKerb)
					slab(grove, at, -w + 0.7, -d + 0.7, w - 0.7, d - 0.7, 0.46, GROUND.lawn)
					for _, edge in
						{
							{ 0, d - 0.35, w * 2, 0.7 },
							{ 0, 0.35 - d, w * 2, 0.7 },
							{ w - 0.35, 0, 0.7, d * 2 },
							{ 0.35 - w, 0, 0.7, d * 2 },
						}
					do
						local stone = at * CFrame.new(edge[1], 0.22, edge[2])
						BuildHome.block(
							grove,
							"Kerb",
							stone,
							Vector3.new(edge[3], 0.46, edge[4]),
							GROUND.cityKerb.color
						).Material =
							GROUND.cityKerb.material
					end
					local wide = size.X >= size.Y
					local function spot(u: number, v: number): CFrame
						return at
							* CFrame.new(if wide then u else v, 0.42, if wide then v else u)
							* CFrame.Angles(0, if wide then 0 else math.pi / 2, 0)
					end
					local long, short = math.max(w, d), math.min(w, d)
					for _, side in if long > 14 then { -1, 1 } else { 0 } do
						local tree = spot(side * long * 0.55, 0)
						local kind = if counts.gardens % 3 == 0 then "Blossom" elseif side == 1 then "Elm" else "Maple"
						BuildHome.prop(library, kind, tree * CFrame.Angles(0, x, 0), grove, 0.95)
						BuildHome.block(grove, "Trunk", tree * CFrame.new(0, 4, 0), Vector3.new(1.6, 8, 1.6))
					end
					for _, side in { -1, 1 } do
						local low = spot(side * long * 0.62, short - 2.6)
						BuildHome.prop(library, "HedgeRow", low, grove, math.min(1, long / 15)).CastShadow = false
						local patch = spot(side * long * 0.3, 2.4 - short)
						BuildHome.prop(library, if side == 1 then "GrassTuft" else "Boxwood", patch, grove, 0.8).CastShadow =
							false
					end
					if long > 14 then
						put("MedianBed", spot(0, 0.5 - short * 0.5), grove)
						BuildHome.prop(library, "Bench", spot(0, short - 2.4) * CFrame.new(0, 0.04, 0), grove, 1)
					end
				end
			end
		end
	end

	-- The lake --------------------------------------------------------------------------------------------------------
	local function lake()
		local function shore(turn: number, grown: number): CFrame
			-- The outline in yards.py.
			local r = 1 + 0.1 * math.sin(2 * turn + 0.9) + 0.075 * math.sin(3 * turn + 2.2) + 0.03 * math.sin(5 * turn)
			local at = LAKE
				+ Vector3.new(
					math.cos(turn) * (LAKE_SIZE.X * r + grown),
					0,
					-math.sin(turn) * (LAKE_SIZE.Y * r + grown)
				)
			return CFrame.lookAt(at, LAKE)
		end
		local model = Instance.new("Model")
		model.Name = "Lake"
		BuildHome.mesh(library, "Lake", CFrame.new(LAKE), model).CastShadow = false
		local water = BuildHome.mesh(library, "Lake_Paint", CFrame.new(LAKE), model, WATER)
		water.CastShadow, water.Reflectance = false, 0.25
		site.take(worldRect(CFrame.new(LAKE), -94, -58, 94, 58))
		-- A path from Lake Drive to the dock on the south shore.
		local dock = CFrame.new(LAKE.X, 0, shore(-math.pi / 2, 0).Z + 3)
		slab(model, dock, -3.4, 0.4, 3.4, -662 - dock.Z, 0.06, GROUND.path)
		site.take(worldRect(dock, -8, 0, 8, -662 - dock.Z))
		BuildHome.mesh(library, "LakeDock", dock, model)
		for _, deck in { { 4.8, 17, -8.5 }, { 10.8, 9.2, -21.4 } } do
			BuildHome.block(model, "Collision", dock * CFrame.new(0, 0.8, deck[3]), Vector3.new(deck[1], 1.6, deck[2]))
		end
		put("RowBoat", dock * CFrame.new(5, 0.1, -10) * CFrame.Angles(0, 0.15, 0), model, rgb(156, 72, 60))
		put("RowBoat", dock * CFrame.new(-24, 0.1, -30) * CFrame.Angles(0, 1.2, 0), model, rgb(74, 104, 132))
		for _, row in { { "Lantern", 5.5, 4 }, { "Lantern", -5.5, 22 } } :: { { any } } do
			local lamp = dock * CFrame.new(row[2], 0, row[3])
			BuildHome.mesh(library, "Lantern", lamp, props).CastShadow = false
			BuildHome.mesh(library, "Lantern_Glow", lamp, props, TimeOfDay.LAMP)
		end
		-- Round the shore, in degrees: what stands there and how far from the water.
		for _, row in
			{
				{ "Willow", 20, 9 },
				{ "Willow", 118, 9 },
				{ "Willow", 196, 10 },
				{ "Willow", 318, 9 },
				{ "Reeds", 40, 0.5 },
				{ "Reeds", 48, 0 },
				{ "Reeds", 96, 0.5 },
				{ "Reeds", 140, 0.5 },
				{ "Reeds", 148, 0 },
				{ "Reeds", 215, 0.5 },
				{ "Reeds", 236, 0.5 },
				{ "Reeds", 300, 0 },
				{ "Reeds", 345, 0.5 },
				{ "LilyPads", 62, -10 },
				{ "LilyPads", 150, -11 },
				{ "LilyPads", 226, -10 },
				{ "LilyPads", 335, -12 },
				{ "Boulders", 78, 8 },
				{ "Boulders", 178, 7 },
				{ "Boulders", 285, 8 },
				{ "Bench", 250, 10 },
				{ "Bench", 292, 10 },
				{ "Bench", 60, 10 },
				{ "PicnicTable", 232, 13 },
				{ "PicnicTable", 308, 13 },
				{ "WildFlowers", 8, 10 },
				{ "WildFlowers", 88, 11 },
				{ "WildFlowers", 166, 11 },
				{ "WildFlowers", 262, 12 },
			} :: { { any } }
		do
			local name, at = row[1], shore(math.rad(row[2]), row[3])
			if name == "Bench" or name == "PicnicTable" then
				BuildHome.prop(library, name, at, model, 1)
			else
				put(name, at * CFrame.new(0, if name == "LilyPads" then 0.22 else 0, 0), model)
				if name == "Willow" then
					BuildHome.block(model, "Trunk", at * CFrame.new(0, 4, 0), Vector3.new(2, 8, 2))
				end
			end
		end
		model.Parent = props
	end
	lake()

	-- Planted medians: a kerb round every bed, open at the loading bays. Low, so nobody loses sight of the road ---------
	local marks = assert(site.city:FindFirstChild("Markings"), "Markings")
	for _, strip in marks:GetChildren() do
		if strip.Name ~= "Median" or not strip:IsA("BasePart") then
			continue
		end
		local beds = math.floor((strip.Size.Z - 6) / 40)
		for k = 1, beds do
			local at = strip.CFrame * CFrame.new(0, 0.05, ((k - 0.5) / beds - 0.5) * (strip.Size.Z - 6))
			local long = (strip.Size.Z - 6) / beds - 4
			-- Trucks turn across the median at the mouth of an alley.
			local mouth = false
			for _, road in CityLayout.ROADS do
				for _, point in road.points do
					local flat = Vector3.new(point.X, at.Y, point.Y)
					mouth = mouth or (road.class == "Alley" and (flat - at.Position).Magnitude < long / 2 + 14)
				end
			end
			if mouth or not site.open(worldRect(at, -4, -long / 2 - 2, 4, long / 2 + 2)) then
				continue
			end
			counts.beds += 1
			local grove = site.groveAt(at)
			local kerb =
				BuildHome.block(grove, "Kerb", at * CFrame.new(0, 0.2, 0), Vector3.new(7, 0.5, long), GROUND.kerb.color)
			kerb.Material = GROUND.kerb.material
			CityLook.cover(
				BuildHome.block(
					grove,
					"Lawn",
					at * CFrame.new(0, 0.24, 0),
					Vector3.new(6, 0.5, long - 1),
					GROUND.lawn.color
				),
				GROUND.lawn
			)
			for _, along in { -long / 4, long / 4 } do
				local bed = at * CFrame.new(0, 0.48, along) * CFrame.Angles(0, math.pi / 2, 0)
				BuildHome.mesh(library, "MedianBed", bed, grove).CastShadow = false
			end
			local tree = at * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, k * 1.9, 0)
			BuildHome.prop(
				library,
				if CityLook.area(at.Position) == "Downtown" then "Elm" else "Maple",
				tree,
				grove,
				0.9
			)
			BuildHome.block(grove, "Trunk", tree * CFrame.new(0, 4, 0), Vector3.new(1.4, 8, 1.4))
		end
	end

	-- Open land -------------------------------------------------------------------------------------------------------
	for _, b in BILLBOARDS do
		-- The nearest free place, sideways along the road.
		local wish, aside = Vector3.new(b[1], 0, b[2]), Vector3.new(b[3].Z, 0, -b[3].X)
		local at, rect: Rect? = CFrame.identity, nil
		for step = 0, 60 do
			local spot = wish + aside * (if step % 2 == 0 then step else -step - 1) * 3
			at = CFrame.lookAt(spot, spot + b[3])
			local try = worldRect(at, -11, -3, 11, 3)
			if site.free(try, 0) then
				rect = try
				break
			end
		end
		assert(rect, `no room for the billboard near {b[1]}, {b[2]}`)
		site.take(rect)
		BuildHome.mesh(library, "Billboard", at, props)
		BuildHome.block(props, "Collision", at * CFrame.new(0, 4, 0), Vector3.new(13, 8, 1))
		local board = BuildHome.block(props, "Sign", at * CFrame.new(0, 14, -0.65), Vector3.new(18.8, 8.8, 0.1))
		board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
		BuildHome.write(board, Enum.NormalId.Front, b[4], rgb(255, 246, 224), 400)
	end
	for x = -860, 840, 82 do
		for z = -900, 640, 82 do
			local name = if pick:NextNumber() < 0.5 then "MoundA" else "MoundB"
			local turn = pick:NextInteger(0, 1) * math.pi / 2
			local at = CFrame.new(x + pick:NextNumber(-12, 12), 0, z + pick:NextNumber(-12, 12))
				* CFrame.Angles(0, turn, 0)
			local half = if name == "MoundA" then Vector2.new(32, 21) else Vector2.new(23, 18)
			local rect = worldRect(at, -half.X, -half.Y, half.X, half.Y)
			if counts.mounds >= 34 or not site.free(rect, 5) then
				continue
			end
			site.take(rect)
			counts.mounds += 1
			local grove = site.groveAt(at)
			local ground = BuildHome.mesh(library, `{name}_Paint`, at, grove, GROUND.ground.color)
			CityLook.cover(ground, GROUND.ground)
			ground.CastShadow, ground.CanCollide = false, true
			local high = if name == "MoundA" then 5 else 3.2
			local crown = at * CFrame.new(pick:NextNumber(-3, 3), high, pick:NextNumber(-2, 2))
			BuildHome.gardenProp(library, "TreeStreet", crown, grove, pick:NextNumber(0.9, 1.3))
			for _, side in { -1, 1 } do
				local low = at * CFrame.new(side * half.X * 0.5, high * 0.42, side * pick:NextNumber(-5, 5))
				put(if pick:NextNumber() < 0.3 then "Boulders" else "WildFlowers", low, grove)
			end
		end
	end

	return `{counts.yards} home yards, {counts.garages} garages, {counts.lots} car parks, {counts.beds} median beds, {counts.gardens} town gardens, {counts.mounds} mounds`
end

return DressYards
