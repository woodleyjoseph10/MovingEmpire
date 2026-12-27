--!strict
-- Sets up every job that fits each home, then walks a player-sized box from the street and up the stairs. Reports each
-- piece it cannot get to, or only through a gap narrower than ROOMY. PathfindingService is no use for this: it goes
-- through gaps of 1.6 studs and refuses some of 3. Edit mode only, about half a minute; every piece is put back.
--   require(game.ServerStorage.CityTools.CheckHomeJobs)()

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Server = ServerScriptService.Server
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local District = require(Server.World.District)
local FurnitureSystem = require(Server.Systems.FurnitureSystem)
local PropertySystem = require(Server.Systems.PropertySystem)

local STEP = 0.5
local ROOMY, TIGHT = 2.8, 2.1 -- a character is 2 studs wide
local BODY_HEIGHT, BODY_CENTRE = 3.6, 3.2 -- clear of rugs and door sills
local REACH = 7 -- a player may pick up from 10
local STOREY = 12

local lastWait = os.clock()
local function breathe()
	if os.clock() - lastWait > 0.05 then
		task.wait()
		lastWait = os.clock()
	end
end

-- Every place on one floor where a box `width` wide can go, from `from`.
local function walkable(property: District.Property, floorY: number, from: Vector3, width: number): { Vector3 }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { property.model, Workspace:FindFirstChild("Furniture") :: Instance }
	params.RespectCanCollide = true
	local zone = property.zone
	local seen: { [Vector3]: boolean } = {}
	local open: { Vector3 } = {}
	local function try(p: Vector3)
		if seen[p] then
			return
		end
		seen[p] = true
		local inZone = zone.CFrame:PointToObjectSpace(p)
		if math.abs(inZone.X) > zone.Size.X / 2 + 2 or math.abs(inZone.Z) > zone.Size.Z / 2 + 2 then
			return
		end
		if #Workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(width, BODY_HEIGHT, width), params) == 0 then
			table.insert(open, p)
		end
	end
	try(Vector3.new(math.round(from.X), floorY + BODY_CENTRE, math.round(from.Z)))
	local index = 1
	while index <= #open do
		for _, step in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			try(open[index] + step * STEP)
		end
		index += 1
		breathe()
	end
	return open
end

local function canReach(places: { Vector3 }, position: Vector3, walls: Instance): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { walls }
	for _, p in places do
		if (p - position).Magnitude < REACH and Workspace:Raycast(p, position - p, params) == nil then
			return true
		end
	end
	return false
end

-- Just past the top step.
local function stairTop(walls: Instance): Vector3?
	for _, part in walls:GetChildren() do
		if
			part:IsA("BasePart")
			and part.CFrame.UpVector.Y < 0.95
			and part.CFrame.UpVector.Y > 0.5
			and part.Size.Z > 12
		then
			local along = part.CFrame.LookVector
			if along.Y < 0 then
				along = -along
			end
			return part.Position + along * part.Size.Z / 2 + (along * Vector3.new(1, 0, 1)).Unit * 1.6
		end
	end
	return nil
end

local function putBack(property: District.Property, contractId: string)
	FurnitureSystem.destroyContract(contractId)
	for _, part in property.model:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("ClaimedBy") == contractId then
			part.Transparency = (part:GetAttribute("DecorTransparency") :: number?) or 0
			part.CanCollide = part:GetAttribute("DecorCollide") == true
			part.CanQuery = true
			for _, name in { "ClaimedBy", "DecorTransparency", "DecorCollide" } do
				part:SetAttribute(name, nil)
			end
		end
	end
end

return function(): (number, { string })
	local hadFolder = Workspace:FindFirstChild("Furniture") ~= nil
	local pieces, problems = 0, {}
	for _, property in District.getProperties() do
		local shell = property.model:FindFirstChild("Shell")
		local walls = property.model:FindFirstChild("Collision")
		local path = shell and shell:FindFirstChild("Walkway")
		if walls == nil or path == nil or not path:IsA("BasePart") then
			continue
		end
		local top = stairTop(walls)
		local jobs: { Contracts.ContractTemplate } = {}
		for _, template in Contracts.TEMPLATES do
			if template.district == property.district then
				for number = 1, Contracts.versionCount(template.id) do
					table.insert(jobs, Contracts.version(template.id, number) :: Contracts.ContractTemplate)
				end
			end
		end
		for _, template in jobs do
			local id = `check_{property.name}_{template.title}`
			if not PropertySystem.spawnItems(property, template, id, 1) then
				table.insert(problems, `{property.name} {template.title}: no room for the pieces`)
			end
			local left = FurnitureSystem.forContract(id)
			pieces += #left
			for _, width in { ROOMY, TIGHT } do
				if #left == 0 then
					break
				end
				local ground = walkable(property, path.Position.Y + 0.6, path.Position, width)
				local upstairs = if top then walkable(property, path.Position.Y + 0.6 + STOREY, top, width) else {}
				local missed = {}
				for _, item in left do
					local cframe, size = item.model:GetBoundingBox()
					local up = cframe.Y - size.Y / 2 > path.Position.Y + STOREY - 3
					if not canReach(if up then upstairs else ground, cframe.Position, walls) then
						table.insert(missed, item)
					elseif width == TIGHT then
						table.insert(problems, `{property.name} {template.title}: {item.model.Name} is a tight squeeze`)
					end
				end
				left = missed
			end
			for _, item in left do
				table.insert(problems, `{property.name} {template.title}: {item.model.Name} CANNOT BE REACHED`)
			end
			putBack(property, id)
		end
	end
	if not hadFolder then
		local folder = Workspace:FindFirstChild("Furniture")
		if folder then
			folder:Destroy()
		end
	end
	return pieces, problems
end
