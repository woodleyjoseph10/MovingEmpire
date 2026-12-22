--!strict
-- Reserves residential properties for contracts and spawns/clears their items.
-- A property belongs to at most one active contract at a time.
-- Furniture appears where the house already shows that piece: the decor mesh (ME_Sofa, ...) is
-- hidden and the job's item spawns in its place; release() shows the decor again. Pieces with no
-- matching decor go on clear floor inside the zone; boxes stack on the property's box spots.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local District = require(ServerScriptService.Server.World.District)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local FurnitureSystem = require(script.Parent.FurnitureSystem)
local HouseReservations = require(script.Parent.Parent.Logic.HouseReservations)

type Property = District.Property

-- property name -> contract id, with a random choice among free houses
local book = HouseReservations.new()

local PropertySystem = {}

-- True when a property in `district` (any district if nil) is free.
function PropertySystem.hasFreeProperty(district: string?): boolean
	for _, property in District.getProperties() do
		if (district == nil or property.district == district) and HouseReservations.isFree(book, property.name) then
			return true
		end
	end
	return false
end

-- Reserves a random free property in `district` (any district if nil) for `contractId` and
-- marks who is working there.
function PropertySystem.reserve(contractId: string, ownerUserId: number, district: string?): Property?
	local properties = District.getProperties()
	local names: { string } = {}
	for _, property in properties do
		if district == nil or property.district == district then
			table.insert(names, property.name)
		end
	end
	local name = HouseReservations.reserve(book, names, contractId)
	if name == nil then
		return nil
	end
	for _, property in properties do
		if property.name == name then
			property.model:SetAttribute("ActiveContractId", contractId)
			property.model:SetAttribute("ActiveOwnerUserId", ownerUserId)
			return property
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
	local released = HouseReservations.release(book, contractId)
	if #released == 0 then
		return
	end
	for _, property in District.getProperties() do
		if table.find(released, property.name) then
			restoreDecor(property.model, contractId)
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
