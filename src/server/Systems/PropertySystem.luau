--!strict
-- Reserves residential properties for contracts and spawns/clears their items.
-- A property belongs to at most one active contract at a time.
-- Furniture appears where the house already shows that piece: the decor mesh (ME_Sofa, ...) is
-- hidden and the job's item spawns in its place; release() shows the decor again. Pieces with no
-- matching decor go on clear floor inside the zone; boxes stack on the property's box spots.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local District = require(ServerScriptService.Server.World.District)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local HouseReservations = require(script.Parent.Parent.Logic.HouseReservations)
local Route = require(ReplicatedStorage.Shared.Logic.Route)

type Property = District.Property
type Destination = District.Destination

-- Who is using which place, and the choice among the free ones
local book = HouseReservations.new()

local NAVY = Color3.fromRGB(30, 50, 95)
local ORANGE = Color3.fromRGB(255, 140, 30)

-- What `atBase` built, by contract.
local atBase: { [string]: Model } = {}

local PropertySystem = {}

-- A place to collect boxes from right behind a truck parked in `bay`: a new company's first job starts at its own
-- base, so the first box is a few steps away. Nobody else can use it; `release` takes it away.
function PropertySystem.atBase(contractId: string, ownerUserId: number, bay: BasePart, parent: Instance): Property
	local model = Instance.new("Model")
	model.Name = "FirstJob"
	model:SetAttribute("ActiveContractId", contractId)
	model:SetAttribute("ActiveOwnerUserId", ownerUserId)
	local function area(name: string, size: Vector3, x: number, container: Instance): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Size, part.Transparency = size, 1
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		-- Bays face the street and have 7 clear studs behind the biggest truck a new company can have.
		part.CFrame = bay.CFrame * CFrame.new(x, (size.Y - bay.Size.Y) / 2, 14.3)
		part.Parent = container
		return part
	end
	-- Holds the parked truck, and not any more once it has driven off.
	local zone = area("Zone", Vector3.new(24, 20, 40), 0, model)
	local spots = Instance.new("Folder")
	spots.Name = "BoxSpots"
	spots.Parent = model
	local boxSpots: { BasePart } = {}
	for index = 1, 3 do
		boxSpots[index] = area(`Spot{index}`, Vector3.new(2, 0.2, 2), (index - 2) * 3, spots)
	end
	model.Parent = parent
	atBase[contractId] = model
	return {
		name = `FirstJob_{contractId}`,
		displayName = "your base",
		district = "Residential",
		model = model,
		zone = zone,
		boxSpots = boxSpots,
	}
end

-- What a crew lays out at a home while a job uses it: a runner on the front path and, beside it, strapped
-- blankets. For show only. A place without a front path (a work site) gets nothing.
local function layOutProps(model: Model)
	local shell = model:FindFirstChild("Shell")
	local path = shell and shell:FindFirstChild("Walkway")
	if path == nil or not path:IsA("BasePart") then
		return
	end
	local props = Instance.new("Model")
	props.Name = "MovingProps"
	local size = path.Size
	-- On the path's surface at the house end; the street is towards -Z.
	local door = path.CFrame * CFrame.new(0, size.Y / 2, size.Z / 2)
	local function add(part: BasePart, cframe: CFrame)
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.CFrame = cframe
		part.Parent = props
	end
	local function strip(partSize: Vector3, color: Color3, cframe: CFrame)
		local part = Instance.new("Part")
		part.Material = Enum.Material.SmoothPlastic
		part.Size, part.Color = partSize, color
		add(part, cframe)
	end
	local length = math.min(size.Z - 3, 14)
	strip(Vector3.new(3.6, 0.04, length), ORANGE, door * CFrame.new(0, 0.02, -length / 2))
	strip(Vector3.new(3, 0.06, length), NAVY, door * CFrame.new(0, 0.03, -length / 2))

	local library = ServerStorage:FindFirstChild("AssetLibrary")
	local equipment = library and library:FindFirstChild("Equipment")
	local blanket = equipment and equipment:FindFirstChild("ME_MovingBlanket")
	if blanket and blanket:IsA("BasePart") then
		-- Measured on all 30 homes: clear of plants, fences and the crew at the path's middle (JobNpcSystem), except
		-- that it touches a planter at Park2.
		local pile = path.CFrame * CFrame.new(4, size.Y / 2, if size.Z > 30 then 9 else 4)
		local height = blanket.Size.Y
		for layer = 0, 1 do
			add(blanket:Clone(), pile * CFrame.new(0, height * (layer + 0.5), 0) * CFrame.Angles(0, math.pi * layer, 0))
		end
		for _, x in { -0.8, 0.8 } do
			local strap = Vector3.new(0.22, height * 2 + 0.06, blanket.Size.Z + 0.08)
			strip(strap, ORANGE, pile * CFrame.new(x, height, 0))
		end
	end
	props.Parent = model
end

-- True when a property in `district` (any district if nil) is free.
function PropertySystem.hasFreeProperty(district: string?): boolean
	for _, property in District.getProperties() do
		if (district == nil or property.district == district) and HouseReservations.isFree(book, property.name) then
			return true
		end
	end
	return false
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local roads: { Route.Edge }? = nil

-- How far `place` is for a truck at `near`: seconds over the roads of the city plan, or studs on any other map.
function PropertySystem.drive(near: Vector3, place: Vector3): number
	local district = Workspace:FindFirstChild("District")
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return flatDistance(near, place)
	end
	local edges = roads or Route.network()
	roads = edges
	local _, seconds = Route.find(edges, Vector2.new(near.X, near.Z), Vector2.new(place.X, place.Z))
	return seconds
end

-- Lets `reserve` choose among `places`, or with `near` offers them one by one, the shortest drive first.
local function reserveAmong(
	places: { [string]: Vector3 },
	near: Vector3?,
	reserve: (names: { string }) -> string?
): string?
	local names: { string } = {}
	for name in places do
		table.insert(names, name)
	end
	if near == nil then
		table.sort(names)
		return reserve(names)
	end
	local drives: { [string]: number } = {}
	for name, place in places do
		drives[name] = PropertySystem.drive(near, place)
	end
	table.sort(names, function(a: string, b: string): boolean
		return if drives[a] == drives[b] then a < b else drives[a] < drives[b]
	end)
	for _, name in names do
		local reserved = reserve({ name })
		if reserved then
			return reserved
		end
	end
	return nil
end

-- Reserves a free property in `district` (any district if nil) for `contractId` and marks who is
-- working there: the one missing longest from `recent`, or with `near` the one with the shortest drive from there. Places where
-- `isClear` is false (somebody's truck is parked there) are used only when nothing else is free.
function PropertySystem.reserve(
	contractId: string,
	ownerUserId: number,
	district: string?,
	recent: { string }?,
	near: Vector3?,
	isClear: ((zone: BasePart) -> boolean)?
): Property?
	local properties = District.getProperties()
	local places: { [string]: Vector3 } = {}
	local blocked: { [string]: Vector3 } = {}
	for _, property in properties do
		if district == nil or property.district == district then
			local group = if isClear == nil or isClear(property.zone) then places else blocked
			group[property.name] = property.zone.Position
		end
	end
	local function reserve(names: { string }): string?
		return HouseReservations.reserve(book, names, contractId, recent)
	end
	local name = reserveAmong(places, near, reserve) or reserveAmong(blocked, near, reserve)
	if name == nil then
		return nil
	end
	for _, property in properties do
		if property.name == name then
			property.model:SetAttribute("ActiveContractId", contractId)
			property.model:SetAttribute("ActiveOwnerUserId", ownerUserId)
			layOutProps(property.model)
			return property
		end
	end
	return nil
end

-- Chooses the drop-off for a contract that holds `pickup`, by the same rule. Places closer than
-- HouseReservations.MIN_DISTANCE, or not clear, are used only when nothing better is open.
function PropertySystem.reserveDropOff(
	contractId: string,
	pickup: Property,
	destinations: { Destination },
	recent: { string }?,
	nearPoint: Vector3?,
	isClear: ((zone: BasePart) -> boolean)?
): Destination?
	local far: { [string]: Vector3 } = {}
	local near: { [string]: Vector3 } = {}
	for _, destination in destinations do
		local position = destination.marker.Position
		local isFar = flatDistance(position, pickup.zone.Position) >= HouseReservations.MIN_DISTANCE
		local group = if isFar and (isClear == nil or isClear(destination.zone)) then far else near
		group[destination.name] = position
	end
	local function reserve(names: { string }): string?
		return HouseReservations.reserveDropOff(book, names, contractId, recent)
	end
	local name = reserveAmong(far, nearPoint, reserve) or reserveAmong(near, nearPoint, reserve)
	for _, destination in destinations do
		if destination.name == name then
			layOutProps(destination.model)
			return destination
		end
	end
	return nil
end

-- Shows the decor a contract's furniture had replaced.
local function restoreDecor(model: Model, contractId: string)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("ClaimedBy") == contractId then
			part.Transparency = (part:GetAttribute("DecorTransparency") :: number?) or 0
			part.CanCollide = part:GetAttribute("DecorCollide") == true
			part.CanQuery = true
			part:SetAttribute("ClaimedBy", nil)
			part:SetAttribute("DecorTransparency", nil)
			part:SetAttribute("DecorCollide", nil)
		end
	end
end

function PropertySystem.release(contractId: string)
	local base = atBase[contractId]
	if base then
		atBase[contractId] = nil
		base:Destroy()
	end
	local released = HouseReservations.release(book, contractId)
	if #released == 0 then
		return
	end
	for _, property in District.getProperties() do
		if table.find(released, property.name) then
			restoreDecor(property.model, contractId)
			local props = property.model:FindFirstChild("MovingProps")
			if props then
				props:Destroy()
			end
			property.model:SetAttribute("ActiveContractId", nil)
			property.model:SetAttribute("ActiveOwnerUserId", nil)
		end
	end
end

-- An unclaimed decor part named `name` inside the property, hidden for the contract.
local function claimDecor(model: Model, name: string, contractId: string): BasePart?
	for _, part in model:GetDescendants() do
		if part.Name == name and part:IsA("BasePart") and part:GetAttribute("ClaimedBy") == nil then
			part:SetAttribute("ClaimedBy", contractId)
			part:SetAttribute("DecorTransparency", part.Transparency)
			part:SetAttribute("DecorCollide", part.CanCollide)
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			return part
		end
	end
	return nil
end

-- Where the item rests in place of the decor: same floor point and heading, turned a quarter if
-- the item's long side runs the other way.
local function decorRest(decor: BasePart, definition: Furniture.FurnitureDefinition): CFrame
	local floor = decor.CFrame * CFrame.new(0, -decor.Size.Y / 2, 0)
	local _, yaw = floor:ToEulerAnglesYXZ()
	local flat = CFrame.new(floor.Position) * CFrame.Angles(0, yaw, 0)
	if FurnitureSystem.isTurned(decor.Size, definition.dimensions) then
		flat *= CFrame.Angles(0, math.pi / 2, 0)
	end
	return flat * CFrame.new(0, definition.restHeight, 0)
end

local function insideZone(zone: BasePart, position: Vector3, margin: number): boolean
	local localPoint = zone.CFrame:PointToObjectSpace(position)
	return math.abs(localPoint.X) <= zone.Size.X / 2 - margin and math.abs(localPoint.Z) <= zone.Size.Z / 2 - margin
end

-- Clear floor inside the zone near the box spots for an item without decor: rings of candidate
-- points, each probed for ground and for anything solid (walls, decor, earlier items) in the way.
local function freeFloor(property: Property, definition: Furniture.FurnitureDefinition): CFrame?
	local spots = property.boxSpots
	local centre = if #spots > 0 then spots[1].Position else property.zone.Position
	local size = definition.dimensions
	local margin = math.max(size.X, size.Z) / 2
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { property.zone }
	rayParams.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = false
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { property.zone, table.unpack(spots) }
	for radius = 4, 30, 2.5 do
		for step = 0, 15 do
			local angle = step * math.pi / 8
			local probe = centre + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			if insideZone(property.zone, probe, margin) then
				local hit = Workspace:Raycast(probe + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), rayParams)
				if hit then
					local rest = CFrame.new(hit.Position + Vector3.new(0, definition.restHeight, 0))
					local clear = true
					-- Boxes are placed after furniture, so keep their spots free too.
					for _, spot in spots do
						local offset = spot.Position - rest.Position
						if
							math.abs(offset.X) < size.X / 2 + spot.Size.X / 2 + 0.3
							and math.abs(offset.Z) < size.Z / 2 + spot.Size.Z / 2 + 0.3
						then
							clear = false
							break
						end
					end
					-- Skip the floor itself: only parts reaching above the item's base count.
					for _, part in Workspace:GetPartBoundsInBox(rest, size + Vector3.new(0.6, -0.4, 0.6), overlap) do
						local visible = part.Transparency < 1 or part.CanCollide
						if visible and part.Position.Y + part.Size.Y / 2 > hit.Position.Y + 0.25 then
							clear = false
							break
						end
					end
					if clear then
						return rest
					end
				end
			end
		end
	end
	return nil
end

-- Spawns the template's items: furniture in place of matching decor or on clear floor, boxes on
-- the property's spots, stacking up to Contracts.MAX_STACK high once every spot holds one.
-- Returns the item ids, or nil if the property cannot hold them (everything spawned so far is
-- removed again and the decor restored).
function PropertySystem.spawnItems(
	property: Property,
	template: Contracts.ContractTemplate,
	contractId: string,
	ownerUserId: number
): { string }?
	local ids: { string } = {}
	local spots = property.boxSpots
	local placed = 0
	local function fail(): nil
		FurnitureSystem.destroyContract(contractId)
		restoreDecor(property.model, contractId)
		warn(`[PropertySystem] {property.name} cannot hold contract items`)
		return nil
	end
	-- Furniture first, so its floor search does not trip over the boxes.
	for _, entry in template.items do
		local definition = Furniture.get(entry.furnitureId)
		if definition and definition.size ~= "Small" then
			for _ = 1, entry.count do
				local decorName = definition.decor
				local decor = if decorName then claimDecor(property.model, decorName, contractId) else nil
				local rest = if decor then decorRest(decor, definition) else freeFloor(property, definition)
				if rest == nil then
					return fail()
				end
				local item = FurnitureSystem.spawn(entry.furnitureId, rest, contractId, ownerUserId)
				if item == nil then
					return fail()
				end
				table.insert(ids, item.id)
			end
		end
	end
	-- Height of each spot's stack so far.
	local stackHeight: { [number]: number } = {}
	for _, entry in template.items do
		local definition = Furniture.get(entry.furnitureId)
		if definition and definition.size ~= "Small" then
			continue
		end
		for _ = 1, entry.count do
			local spotIndex = placed % math.max(1, #spots) + 1
			local layer = placed // math.max(1, #spots)
			local spot = spots[spotIndex]
			if definition == nil or spot == nil or layer >= Contracts.MAX_STACK then
				return fail()
			end
			-- Spot parts mark the floor; the item rests on top of them (or of the stack).
			local base = stackHeight[spotIndex] or 0
			local floor = spot.CFrame * CFrame.new(0, -spot.Size.Y / 2 + base, 0)
			stackHeight[spotIndex] = base + definition.restHeight * 2
			placed += 1
			local item = FurnitureSystem.spawn(
				entry.furnitureId,
				floor * CFrame.new(0, definition.restHeight, 0),
				contractId,
				ownerUserId
			)
			if item == nil then
				return fail()
			end
			table.insert(ids, item.id)
		end
	end
	return ids
end

return PropertySystem
