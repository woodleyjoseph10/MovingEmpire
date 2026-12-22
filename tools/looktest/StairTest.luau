--!strict
-- Can one player carry an item from its room to the street? Searches every 1-stud position
-- and 16 headings with the hold the game uses (Shared.Logic.Handling: long side forwards, 1.2 in front).
-- `pitched`: the item follows the slope of the stairs. false = held level, as M6 does today.

local Workspace = game:GetService("Workspace")

local PERSON = Vector3.new(2, 4.4, 1)
local TURNS = 16
local F1, F2 = 0.4, 12.4
local STREET = 23 -- past the front of every house
-- The stairwell in the house script's axes (y towards the street).
local X0, X1, Y_BOTTOM, Y_TOP = 2, 9, 7.5, -9

export type Step = { person: CFrame, item: CFrame }

-- `item` is left out of the obstacles; the search starts from every free pose within 6 studs of it.
return function(house: Model, item: BasePart, pitched: boolean, obstacles: { Instance }): (boolean, number, { Step })
	-- Held as the game holds it: long side forwards.
	local SIZE = Vector3.new(math.min(item.Size.X, item.Size.Z), item.Size.Y, math.max(item.Size.X, item.Size.Z))
	local AHEAD = 1.2 + SIZE.Z / 2
	-- The house frame: its exterior mesh sits at a known offset, so read the frame from the plan's origin.
	local frame = house:GetAttribute("Frame") :: CFrame
	local hasStairs = house:GetAttribute("Stairs") == true
	local function onStairs(x: number, y: number): boolean
		return hasStairs and x > X0 and x < X1 and y < Y_BOTTOM and y > Y_TOP
	end

	local function height(x: number, y: number, level: number): number
		if onStairs(x, y) then
			return F1 + (Y_BOTTOM - y) / (Y_BOTTOM - Y_TOP) * (F2 - F1)
		elseif level == 0 then
			return if y >= Y_BOTTOM then F1 else F2
		end
		return if level == 1 then F1 else F2
	end
	local probes = Instance.new("Folder")
	probes.Parent = Workspace
	local function probe(size: Vector3): Part
		local part = Instance.new("Part")
		part.Size = size
		part.Anchored = true
		part.CanCollide = false
		part.Transparency = 1
		part.Parent = probes
		return part
	end
	local personProbe, itemProbe = probe(PERSON), probe(SIZE)
	local params, ray = OverlapParams.new(), RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = obstacles
	params.MaxParts = 1
	ray.FilterType, ray.FilterDescendantsInstances = params.FilterType, obstacles

	local function place(x: number, y: number, turn: number, level: number): Step
		local yaw = turn / TURNS * 2 * math.pi
		local dx, dy = math.sin(yaw), math.cos(yaw)
		local here = height(x, y, level)
		local near = height(x + dx * 1.2, y + dy * 1.2, level)
		local far = height(x + dx * (1.2 + SIZE.Z), y + dy * (1.2 + SIZE.Z), level)
		local middle = height(x + dx * AHEAD, y + dy * AHEAD, level)
		local rise = math.max(middle - (near + far) / 2, 0)
		-- House axes to Roblox axes: x stays, y (street) is -Z.
		local base = frame * CFrame.new(x, 0, -y) * CFrame.Angles(0, -yaw, 0)
		local slope = if pitched then math.atan2(far - near, SIZE.Z) else 0
		local lift = if pitched then (near + far) / 2 + rise else here
		return {
			person = base * CFrame.new(0, here + 0.9 + PERSON.Y / 2, 0),
			item = base * CFrame.new(0, lift + 0.7 + SIZE.Y / 2, -AHEAD) * CFrame.Angles(slope, 0, 0),
		}
	end
	local function free(step: Step): boolean
		personProbe.CFrame, itemProbe.CFrame = step.person, step.item
		return #Workspace:GetPartsInPart(personProbe, params) == 0 and #Workspace:GetPartsInPart(itemProbe, params) == 0
	end

	type Node = { x: number, y: number, turn: number, level: number, from: Node?, step: Step }
	local queue: { Node } = {}
	local seen: { [number]: boolean } = {}
	local at0 = frame:PointToObjectSpace(item.Position)
	local floor = if at0.Y > F2 then 2 else 1
	for x = math.round(at0.X) - 6, math.round(at0.X) + 6 do
		for y = math.round(-at0.Z) - 6, math.round(-at0.Z) + 6 do
			for turn = 0, TURNS - 1 do
				local step = place(x, y, turn, floor)
				-- The ray keeps the start on the item's side of the walls.
				local reach = step.person.Position - item.Position
				if not onStairs(x, y) and free(step) and not Workspace:Raycast(item.Position, reach, ray) then
					seen[((x + 60) * 200 + (y + 60)) * TURNS * 3 + turn * 3 + floor] = true
					table.insert(queue, { x = x, y = y, turn = turn, level = floor, from = nil, step = step })
				end
			end
		end
	end
	local head, goal = 1, nil :: Node?
	while head <= #queue do
		local node = queue[head]
		head += 1
		if node.level == 1 and node.y >= STREET then
			goal = node
			break
		end
		for _, m in { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } } do
			local x, y, turn = node.x + m[1], node.y + m[2], (node.turn + m[3]) % TURNS
			local level = node.level
			if onStairs(x, y) then
				level = 0
			elseif node.level == 0 then
				level = if y >= Y_BOTTOM then 1 else 2
			end
			local key = ((x + 60) * 200 + (y + 60)) * TURNS * 3 + turn * 3 + level
			if not seen[key] and math.abs(x) < 22 and math.abs(y) <= STREET then
				seen[key] = true
				local step = place(x, y, turn, level)
				if free(step) then
					table.insert(queue, { x = x, y = y, turn = turn, level = level, from = node, step = step })
				end
			end
		end
		if head % 1500 == 0 then
			task.wait()
		end
	end
	probes:Destroy()
	local path: { Step } = {}
	local at = goal
	while at do
		table.insert(path, 1, at.step)
		at = at.from
	end
	return goal ~= nil, #queue, path
end
