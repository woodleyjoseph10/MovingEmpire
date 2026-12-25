--!strict
-- Small tufts of grass and daisies on every open lawn, so the plain green does not look empty. Runs last: it reads what
-- the other builders have put down. Decoration only: nothing here collides.

local BuildHome = require(script.Parent.BuildHome)

local DressLawns = {}

local CELL, STEP = 24, 15
-- Half of what one piece covers.
local REACH = 3.4
local SHARE = 0.55

type Spot = { part: BasePart, green: boolean, top: number }

local function isGreen(color: Color3): boolean
	local h, s = color:ToHSV()
	return h > 0.2 and h < 0.42 and s > 0.25
end

-- `homes`: where the houses stand, so nothing grows through a floor.
function DressLawns.build(city: Instance, homes: Instance, library: { [string]: MeshPart }): number
	local cells: { [string]: { Spot } } = {}
	local x0: number, z0: number, x1: number, z1: number = math.huge, math.huge, -math.huge, -math.huge
	local items = city:GetDescendants()
	table.move(homes:GetDescendants(), 1, #homes:GetDescendants(), #items + 1, items)
	for _, item in items do
		if not item:IsA("BasePart") then
			continue
		end
		-- The unseen floor under everything does not count; unseen walls do.
		if item.Transparency >= 1 and (not item.CanCollide or item.Position.Y + item.Size.Y / 2 < 0.5) then
			continue
		end
		local size, frame = item.Size, item.CFrame
		local half = Vector3.new(
			math.abs(frame.XVector.X) * size.X + math.abs(frame.YVector.X) * size.Y + math.abs(frame.ZVector.X) * size.Z,
			math.abs(frame.XVector.Y) * size.X + math.abs(frame.YVector.Y) * size.Y + math.abs(frame.ZVector.Y) * size.Z,
			math.abs(frame.XVector.Z) * size.X + math.abs(frame.YVector.Z) * size.Y + math.abs(frame.ZVector.Z) * size.Z
		) / 2
		local at = frame.Position
		if at.Y - half.Y > 3 then
			continue -- a roof or a branch: grass grows below it
		end
		-- No tufts on an office's plot: a larger office may be built there.
		local green = item.Name ~= "OfficePlot" and not item:IsA("MeshPart") and half.Y < 1.2 and isGreen(item.Color)
		if green then
			x0, z0 = math.min(x0, at.X - half.X), math.min(z0, at.Z - half.Z)
			x1, z1 = math.max(x1, at.X + half.X), math.max(z1, at.Z + half.Z)
		end
		local spot = { part = item, green = green, top = at.Y + half.Y }
		for x = (at.X - half.X) // CELL, (at.X + half.X) // CELL do
			for z = (at.Z - half.Z) // CELL, (at.Z + half.Z) // CELL do
				local key = `{x},{z}`
				cells[key] = cells[key] or {}
				table.insert(cells[key], spot)
			end
		end
	end
	-- The height of the lawn at a point, nil where something else lies or stands.
	local function lawn(x: number, z: number): number?
		local best: Spot? = nil
		for _, spot in cells[`{x // CELL},{z // CELL}`] or {} do
			local at = spot.part.CFrame:PointToObjectSpace(Vector3.new(x, spot.part.Position.Y, z))
			local size = spot.part.Size
			if math.abs(at.X) < size.X / 2 and math.abs(at.Z) < size.Z / 2 and (not best or spot.top > best.top) then
				best = spot
			end
		end
		return if best and best.green then best.top else nil
	end

	local folder = Instance.new("Folder")
	folder.Name = "Lawns"
	local pick, count = Random.new(23), 0
	for gx = x0, x1, STEP do
		for gz = z0 :: number, z1 :: number, STEP do
			local x, z = gx + pick:NextNumber(-3, 3), gz + pick:NextNumber(-3, 3)
			local turn, flowers = pick:NextNumber(0, 6.28), pick:NextNumber() < 0.3
			if pick:NextNumber() > SHARE then
				continue
			end
			local top = lawn(x, z)
			local clear = top ~= nil
			for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
				clear = clear and lawn(x + corner[1] * REACH, z + corner[2] * REACH) == top
			end
			if top and clear then
				local at = CFrame.new(x, top - 0.02, z) * CFrame.Angles(0, turn, 0)
				BuildHome.prop(library, if flowers then "LawnDaisies" else "LawnTufts", at, folder, 1).CastShadow =
					false
				count += 1
			end
		end
	end
	folder.Parent = city
	return count
end

return DressLawns
