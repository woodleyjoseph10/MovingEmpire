--!strict
-- Pure: where items sit in a truck's cargo area. The floor is a grid of 1-stud cells, `width`
-- across and `length` from the cab back to the tailgate. Every item covers its footprint (X by Z of
-- its dimensions, rounded up; it may be turned 90 degrees). Small items stack up to `stack` high on
-- top of identical small items; nothing stacks on furniture. The server keeps one layout per truck
-- (CargoSystem); acceptance checks use `fits` with every item of a job.
--
-- Placement is "front-left first": the earliest row, then the leftmost column. Big pieces are packed
-- before boxes. When a new item does not fit around what is already loaded, the whole load is
-- re-packed (the crew reorganises the truck); it is refused only if no packing holds everything.

local Furniture = require(script.Parent.Parent.Config.Furniture)

export type Spec = {
	width: number,
	length: number,
	stack: number,
}

export type Placement = {
	x: number,
	z: number,
	-- Footprint in cells after turning.
	w: number,
	d: number,
	turned: boolean,
	-- Height in the stack (0 = on the floor).
	layer: number,
}

export type Entry = {
	id: string,
	definition: Furniture.FurnitureDefinition,
}

export type Layout = {
	spec: Spec,
	placements: { [string]: Placement },
	definitions: { [string]: Furniture.FurnitureDefinition },
	-- Load order, oldest first.
	order: { string },
}

local CargoLayout = {}

function CargoLayout.footprint(definition: Furniture.FurnitureDefinition): (number, number)
	local size = definition.dimensions
	return math.max(1, math.ceil(size.X - 0.05)), math.max(1, math.ceil(size.Z - 0.05))
end

function CargoLayout.stackable(definition: Furniture.FurnitureDefinition): boolean
	return definition.size == "Small"
end

function CargoLayout.new(spec: Spec): Layout
	return { spec = spec, placements = {}, definitions = {}, order = {} }
end

type Grid = { [number]: string }

local function cellKey(spec: Spec, x: number, z: number): number
	return z * spec.width + x
end

-- Which item owns each floor cell (a stack is owned by its bottom item).
local function occupancy(spec: Spec, placements: { [string]: Placement }): Grid
	local grid: Grid = {}
	for id, placement in placements do
		if placement.layer == 0 then
			for x = placement.x, placement.x + placement.w - 1 do
				for z = placement.z, placement.z + placement.d - 1 do
					grid[cellKey(spec, x, z)] = id
				end
			end
		end
	end
	return grid
end

local function isFree(spec: Spec, grid: Grid, x: number, z: number, w: number, d: number): boolean
	if x < 0 or z < 0 or x + w > spec.width or z + d > spec.length then
		return false
	end
	for cx = x, x + w - 1 do
		for cz = z, z + d - 1 do
			if grid[cellKey(spec, cx, cz)] ~= nil then
				return false
			end
		end
	end
	return true
end

-- Earliest (row, then column) free spot for a w x d footprint, or nil.
local function firstFree(spec: Spec, grid: Grid, w: number, d: number): (number?, number?)
	for z = 0, spec.length - d do
		for x = 0, spec.width - w do
			if isFree(spec, grid, x, z, w, d) then
				return x, z
			end
		end
	end
	return nil, nil
end

local function placeOne(
	spec: Spec,
	placements: { [string]: Placement },
	definitions: { [string]: Furniture.FurnitureDefinition },
	definition: Furniture.FurnitureDefinition
): Placement?
	local w, d = CargoLayout.footprint(definition)
	if CargoLayout.stackable(definition) then
		-- On top of a stack of the same footprint with room left, front stacks first.
		local best: Placement? = nil
		local heights: { [string]: number } = {}
		local bases: { [string]: Placement } = {}
		for otherId, other in placements do
			local otherDefinition = definitions[otherId]
			if otherDefinition and CargoLayout.stackable(otherDefinition) then
				local key = `{other.x},{other.z}`
				heights[key] = math.max(heights[key] or 0, other.layer + 1)
				if other.layer == 0 then
					bases[key] = other
				end
			end
		end
		for key, base in bases do
			local height = heights[key]
			if base.w == w and base.d == d and not base.turned and height < spec.stack then
				if best == nil or base.z < best.z or (base.z == best.z and base.x < best.x) then
					best = { x = base.x, z = base.z, w = w, d = d, turned = false, layer = height }
				end
			end
		end
		if best then
			return best
		end
	end
	local grid = occupancy(spec, placements)
	local x1, z1 = firstFree(spec, grid, w, d)
	local x2, z2 = nil, nil
	if w ~= d and not CargoLayout.stackable(definition) then
		x2, z2 = firstFree(spec, grid, d, w)
	end
	if x1 and z1 and (z2 == nil or z1 < z2 or (z1 == z2 and x1 <= (x2 :: number))) then
		return { x = x1, z = z1, w = w, d = d, turned = false, layer = 0 }
	elseif x2 and z2 then
		return { x = x2, z = z2, w = d, d = w, turned = true, layer = 0 }
	end
	return nil
end

-- Big pieces first (largest footprint, then longest side), then boxes; ties by id.
local function packOrder(entries: { Entry }): { Entry }
	local sorted = table.clone(entries)
	table.sort(sorted, function(a: Entry, b: Entry): boolean
		local sa, sb = CargoLayout.stackable(a.definition), CargoLayout.stackable(b.definition)
		if sa ~= sb then
			return sb
		end
		local aw, ad = CargoLayout.footprint(a.definition)
		local bw, bd = CargoLayout.footprint(b.definition)
		if aw * ad ~= bw * bd then
			return aw * ad > bw * bd
		end
		if math.max(aw, ad) ~= math.max(bw, bd) then
			return math.max(aw, ad) > math.max(bw, bd)
		end
		return a.id < b.id
	end)
	return sorted
end

-- A packing of every entry, or nil if they cannot all fit.
function CargoLayout.pack(spec: Spec, entries: { Entry }): { [string]: Placement }?
	local placements: { [string]: Placement } = {}
	local definitions: { [string]: Furniture.FurnitureDefinition } = {}
	for _, entry in packOrder(entries) do
		local placement = placeOne(spec, placements, definitions, entry.definition)
		if placement == nil then
			return nil
		end
		placements[entry.id] = placement
		definitions[entry.id] = entry.definition
	end
	return placements
end

function CargoLayout.fits(spec: Spec, definitions: { Furniture.FurnitureDefinition }): boolean
	local entries: { Entry } = {}
	for index, definition in definitions do
		table.insert(entries, { id = string.format("%04d", index), definition = definition })
	end
	return CargoLayout.pack(spec, entries) ~= nil
end

-- Adds an item. Returns its placement and whether the rest of the load was rearranged to make room,
-- or nil if it cannot fit at all (the layout is unchanged).
function CargoLayout.add(layout: Layout, id: string, definition: Furniture.FurnitureDefinition): (Placement?, boolean)
	local placement = placeOne(layout.spec, layout.placements, layout.definitions, definition)
	if placement then
		layout.placements[id] = placement
		layout.definitions[id] = definition
		table.insert(layout.order, id)
		return placement, false
	end
	local entries: { Entry } = { { id = id, definition = definition } }
	for otherId, otherDefinition in layout.definitions do
		table.insert(entries, { id = otherId, definition = otherDefinition })
	end
	local packed = CargoLayout.pack(layout.spec, entries)
	if packed == nil then
		return nil, false
	end
	layout.placements = packed
	layout.definitions[id] = definition
	table.insert(layout.order, id)
	return packed[id], true
end

-- True if nothing rests on top of the item (it can be taken out).
function CargoLayout.isTop(layout: Layout, id: string): boolean
	local placement = layout.placements[id]
	if placement == nil then
		return false
	end
	for otherId, other in layout.placements do
		if otherId ~= id and other.x == placement.x and other.z == placement.z and other.layer > placement.layer then
			return false
		end
	end
	return true
end

function CargoLayout.remove(layout: Layout, id: string)
	layout.placements[id] = nil
	layout.definitions[id] = nil
	local index = table.find(layout.order, id)
	if index then
		table.remove(layout.order, index)
	end
end

-- The item to hand out next at the tailgate: the top item nearest the back of the truck.
function CargoLayout.nextOut(layout: Layout): string?
	local best: string? = nil
	local bestScore = -math.huge
	for id, placement in layout.placements do
		if CargoLayout.isTop(layout, id) then
			local score = (placement.z + placement.d) * 100 + placement.layer
			if score > bestScore or (score == bestScore and best ~= nil and id < best) then
				best, bestScore = id, score
			end
		end
	end
	return best
end

function CargoLayout.count(layout: Layout): number
	return #layout.order
end

-- Share of the floor covered (0..1).
function CargoLayout.used(layout: Layout): number
	local covered = 0
	for _, placement in layout.placements do
		if placement.layer == 0 then
			covered += placement.w * placement.d
		end
	end
	return covered / math.max(1, layout.spec.width * layout.spec.length)
end

-- The item's centre relative to the cargo origin (front centre of the floor, +Z toward the tailgate).
function CargoLayout.localCFrame(spec: Spec, placement: Placement, definition: Furniture.FurnitureDefinition): CFrame
	local x = placement.x + placement.w / 2 - spec.width / 2
	local z = placement.z + placement.d / 2
	local y = placement.layer * definition.dimensions.Y + definition.restHeight
	local turn = if placement.turned then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	return CFrame.new(x, y, z) * turn
end

return CargoLayout
