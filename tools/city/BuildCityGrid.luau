--!strict
-- Moving Empire city generator, stage 1: road grid, intersections, sidewalks, markings,
-- crosswalks and district ground. Run in Studio (Edit) with execute_luau; it rebuilds
-- Workspace.City.Grid from scratch every time (idempotent) and never touches Workspace.District,
-- the gameplay layout that contracts read.
--
-- Layout (studs, Y up, -Z = north on the map, matches the existing district):
--   avenues (north-south) at x = -560, -280, 0, 280, 560
--   streets (east-west)   at z = -560, -220, -5, 100, 330, 560
--   Main Street (x = 0) is interrupted between z = -5 and z = 100 by the depot block.
--   Districts: Residential x[-560,280] z[-560,-5]   Commercial x[280,560] z[-560,-5]
--              Industrial x[-560,0]   z[-5,560]    Downtown   x[0,560]   z[-5,560]
--   (the depot/HQ block z[-5,100] is industrial on both sides of x = 0)
-- Roads are flush with the ground (no curbs) so the frictionless truck never snags.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Workspace = game:GetService("Workspace")

local AVENUES = { -560, -280, 0, 280, 560 }
local STREETS = { -560, -220, -5, 100, 330, 560 }
local ROAD_W = 24
local WALK_W = 8
local HALF = ROAD_W / 2

-- Heights of top surfaces. Sidewalks are flush with the road: the truck's chassis rides at road
-- height on a frictionless skid, so even a 0.05 lip stops it dead. Road and sidewalk never
-- overlap, so sharing a height does not z-fight; markings sit just above both.
local Y_GROUND_TOP = 0.03
local Y_ROAD_TOP = 0.1
local Y_MARK_TOP = 0.12
local Y_WALK_TOP = 0.1

local C = {
	asphalt = Color3.fromRGB(60, 62, 66),
	sidewalk = Color3.fromRGB(200, 196, 188),
	paintWhite = Color3.fromRGB(245, 245, 240),
	paintYellow = Color3.fromRGB(240, 200, 60),
	grass = Color3.fromRGB(130, 185, 90),
	concrete = Color3.fromRGB(175, 172, 165),
	plaza = Color3.fromRGB(214, 206, 190),
	industrial = Color3.fromRGB(150, 148, 142),
}

-- Gaps in the sidewalks where vehicles drive across (depot yard, destination pad).
local SIDEWALK_GAPS = {
	{ minX = -50, maxX = 50, minZ = 6, maxZ = 16 }, -- depot yard entrance (yard z 10..60)
	{ minX = 115, maxX = 185, minZ = -209, maxZ = -199 }, -- Oak Street Home drop-off
}

local function districtAt(x: number, z: number): string
	if z < -5 then
		return if x < 280 then "Residential" else "Commercial"
	end
	return if x < 0 then "Industrial" else "Downtown"
end

local function avenueExists(x: number, z1: number, z2: number): boolean
	-- Main Street stops at the depot block.
	if x == 0 and z1 == -5 and z2 == 100 then
		return false
	end
	return true
end

local root = Workspace:FindFirstChild("City") or Instance.new("Folder")
root.Name = "City"
root.Parent = Workspace
local old = root:FindFirstChild("Grid")
if old then
	old:Destroy()
end

local grid = Instance.new("Folder")
grid.Name = "Grid"
local folders: { [string]: Folder } = {}
for _, name in { "Roads", "Intersections", "Markings", "Crosswalks", "Sidewalks", "Ground", "GroundCollision" } do
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = grid
	folders[name] = f
end

local count = 0
local function slab(
	folder: string,
	name: string,
	cx: number,
	cz: number,
	sx: number,
	sz: number,
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(sx, thickness, sz)
	p.Position = Vector3.new(cx, top - thickness / 2, cz)
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.CanTouch = false
	p.CanCollide = solid
	p.CanQuery = solid
	p.Parent = folders[folder]
	count += 1
	return p
end

local function overlapsGap(minX: number, maxX: number, minZ: number, maxZ: number): boolean
	for _, g in SIDEWALK_GAPS do
		if minX < g.maxX and maxX > g.minX and minZ < g.maxZ and maxZ > g.minZ then
			return true
		end
	end
	return false
end

-- A sidewalk strip, split around any gap it crosses (strips run along X or along Z).
local function sidewalk(name: string, minX: number, maxX: number, minZ: number, maxZ: number)
	local alongX = (maxX - minX) > (maxZ - minZ)
	local pieces = { { minX, maxX, minZ, maxZ } }
	for _, g in SIDEWALK_GAPS do
		local nextPieces = {}
		for _, s in pieces do
			local a1, a2, b1, b2 = s[1], s[2], s[3], s[4]
			if a1 < g.maxX and a2 > g.minX and b1 < g.maxZ and b2 > g.minZ then
				if alongX then
					if a1 < g.minX then
						table.insert(nextPieces, { a1, g.minX, b1, b2 })
					end
					if a2 > g.maxX then
						table.insert(nextPieces, { g.maxX, a2, b1, b2 })
					end
				else
					if b1 < g.minZ then
						table.insert(nextPieces, { a1, a2, b1, g.minZ })
					end
					if b2 > g.maxZ then
						table.insert(nextPieces, { a1, a2, g.maxZ, b2 })
					end
				end
			else
				table.insert(nextPieces, s)
			end
		end
		pieces = nextPieces
	end
	for i, s in pieces do
		local sx, sz = s[2] - s[1], s[4] - s[3]
		if sx > 0.5 and sz > 0.5 then
			slab(
				"Sidewalks",
				`{name}_{i}`,
				(s[1] + s[2]) / 2,
				(s[3] + s[4]) / 2,
				sx,
				sz,
				Y_WALK_TOP,
				0.3,
				C.sidewalk,
				Enum.Material.Concrete,
				true
			)
		end
	end
end

-- Which intersections exist (avenue x meets street z).
local function hasIntersection(x: number, z: number): boolean
	if x == 0 and z > -5 and z < 100 then
		return false
	end
	return true
end

-- 1. Intersections ---------------------------------------------------------------------------
for _, x in AVENUES do
	for _, z in STREETS do
		if hasIntersection(x, z) then
			slab(
				"Intersections",
				`X_{x}_{z}`,
				x,
				z,
				ROAD_W,
				ROAD_W,
				Y_ROAD_TOP,
				0.4,
				C.asphalt,
				Enum.Material.Asphalt,
				true
			)
			-- sidewalk corners
			for _, dx in { -1, 1 } do
				for _, dz in { -1, 1 } do
					local cx, cz = x + dx * (HALF + WALK_W / 2), z + dz * (HALF + WALK_W / 2)
					if not overlapsGap(cx - 4, cx + 4, cz - 4, cz + 4) then
						slab(
							"Sidewalks",
							`Corner_{x}_{z}_{dx}_{dz}`,
							cx,
							cz,
							WALK_W,
							WALK_W,
							Y_WALK_TOP,
							0.3,
							C.sidewalk,
							Enum.Material.Concrete,
							true
						)
					end
				end
			end
		end
	end
end
task.wait()

-- Crosswalk zebra on one approach: stripes run along the travel direction.
local function crosswalk(x: number, z: number, dirX: number, dirZ: number)
	local depth = 6
	local stripeW, pitch = 2.4, 4.8
	local offset = HALF + 1 + depth / 2
	local cx, cz = x + dirX * offset, z + dirZ * offset
	local n = math.floor(ROAD_W / pitch)
	for i = 1, n do
		local t = -HALF + (i - 0.5) * pitch
		if dirX ~= 0 then
			slab(
				"Crosswalks",
				`CW_{x}_{z}_{dirX}_{dirZ}_{i}`,
				cx,
				z + t,
				depth,
				stripeW,
				Y_MARK_TOP,
				0.05,
				C.paintWhite,
				Enum.Material.SmoothPlastic,
				false
			)
		else
			slab(
				"Crosswalks",
				`CW_{x}_{z}_{dirX}_{dirZ}_{i}`,
				x + t,
				cz,
				stripeW,
				depth,
				Y_MARK_TOP,
				0.05,
				C.paintWhite,
				Enum.Material.SmoothPlastic,
				false
			)
		end
	end
end

-- 2. Avenue segments (north-south) -----------------------------------------------------------
for _, x in AVENUES do
	for i = 1, #STREETS - 1 do
		local z1, z2 = STREETS[i], STREETS[i + 1]
		if avenueExists(x, z1, z2) then
			local a, b = z1 + HALF, z2 - HALF
			-- Main Street ends at the depot yard: the segment south of the depot runs to z = 10.
			local name = `Av_{x}_{z1}_{z2}`
			slab("Roads", name, x, (a + b) / 2, ROAD_W, b - a, Y_ROAD_TOP, 0.4, C.asphalt, Enum.Material.Asphalt, true)
			-- double yellow centre line
			for _, o in { -0.35, 0.35 } do
				slab(
					"Markings",
					`{name}_C{o}`,
					x + o,
					(a + b) / 2,
					0.3,
					b - a - 2,
					Y_MARK_TOP,
					0.05,
					C.paintYellow,
					Enum.Material.SmoothPlastic,
					false
				)
			end
			sidewalk(`Walk_{name}_W`, x - HALF - WALK_W, x - HALF, a, b)
			sidewalk(`Walk_{name}_E`, x + HALF, x + HALF + WALK_W, a, b)
			if hasIntersection(x, z1) then
				crosswalk(x, z1, 0, 1)
			end
			if hasIntersection(x, z2) then
				crosswalk(x, z2, 0, -1)
			end
		end
	end
	task.wait()
end

-- 3. Street segments (east-west) -------------------------------------------------------------
for _, z in STREETS do
	for i = 1, #AVENUES - 1 do
		local x1, x2 = AVENUES[i], AVENUES[i + 1]
		local a, b = x1 + HALF, x2 - HALF
		-- Across the depot block's z range there is no avenue at x = 0, so streets at z = -5 and
		-- z = 100 still meet x = 0 (T-junctions handled by hasIntersection).
		local name = `St_{z}_{x1}_{x2}`
		slab("Roads", name, (a + b) / 2, z, b - a, ROAD_W, Y_ROAD_TOP, 0.4, C.asphalt, Enum.Material.Asphalt, true)
		for _, o in { -0.35, 0.35 } do
			slab(
				"Markings",
				`{name}_C{o}`,
				(a + b) / 2,
				z + o,
				b - a - 2,
				0.3,
				Y_MARK_TOP,
				0.05,
				C.paintYellow,
				Enum.Material.SmoothPlastic,
				false
			)
		end
		sidewalk(`Walk_{name}_N`, a, b, z - HALF - WALK_W, z - HALF)
		sidewalk(`Walk_{name}_S`, a, b, z + HALF, z + HALF + WALK_W)
		crosswalk(x1, z, 1, 0)
		crosswalk(x2, z, -1, 0)
	end
	task.wait()
end

-- Main Street's southern segment continues north from z = -5 + 12 into the depot yard (z = 10).
slab(
	"Roads",
	"MainStreet_DepotApproach",
	0,
	(-5 + HALF + 10) / 2,
	ROAD_W,
	10 - (-5 + HALF),
	Y_ROAD_TOP,
	0.4,
	C.asphalt,
	Enum.Material.Asphalt,
	true
)

-- Collision-only apron under the depot yard, flush with the road from the street edge (z = 7)
-- to the back of the yard (z = 60), and wide enough (x -50..50) to meet the sidewalks on both
-- sides. Without it the yard floor is the ground plate (top 0.03, from z = 15) and the
-- baseplate (0.0) in front of it, and the truck's frictionless chassis stops dead at the
-- street's 0.1 edge: trucks could not leave the depot. Invisible, because District.Depot.Yard
-- already draws the yard at the same height.
local apron = slab(
	"Roads",
	"DepotYardApron",
	0,
	(-5 + HALF + 60) / 2,
	(HALF + WALK_W + 30) * 2,
	60 - (-5 + HALF),
	Y_ROAD_TOP,
	0.4,
	C.asphalt,
	Enum.Material.Asphalt,
	true
)
apron.Transparency = 1

-- 4. District ground plates (block interiors inside the sidewalks) ----------------------------
local GROUND_COLORS = {
	Residential = { C.grass, Enum.Material.Grass },
	Commercial = { C.plaza, Enum.Material.SmoothPlastic },
	Downtown = { C.plaza, Enum.Material.SmoothPlastic },
	Industrial = { C.industrial, Enum.Material.Concrete },
}
for i = 1, #AVENUES - 1 do
	for j = 1, #STREETS - 1 do
		local x1, x2 = AVENUES[i] + HALF + WALK_W, AVENUES[i + 1] - HALF - WALK_W
		local z1, z2 = STREETS[j] + HALF + WALK_W, STREETS[j + 1] - HALF - WALK_W
		local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
		local district = districtAt(cx, cz)
		local style = GROUND_COLORS[district]
		local plate = slab(
			"Ground",
			`Block_{district}_{AVENUES[i]}_{STREETS[j]}`,
			cx,
			cz,
			x2 - x1,
			z2 - z1,
			Y_GROUND_TOP,
			0.2,
			style[1],
			style[2],
			true
		)
		plate:SetAttribute("District", district)
	end
end
-- The depot block straddles x = 0 (no avenue there): one plate across both halves.
for _, name in { "Block_Industrial_-280_-5", "Block_Downtown_0_-5" } do
	local p = folders.Ground:FindFirstChild(name)
	if p then
		p:Destroy()
		count -= 1
	end
end
local depotPlate = slab(
	"Ground",
	"Block_Industrial_DepotHQ",
	0,
	(-5 + HALF + WALK_W + 100 - HALF - WALK_W) / 2,
	(280 - HALF - WALK_W) * 2,
	(100 - HALF - WALK_W) - (-5 + HALF + WALK_W),
	Y_GROUND_TOP,
	0.2,
	C.industrial,
	Enum.Material.Concrete,
	true
)
depotPlate:SetAttribute("District", "Industrial")

-- Collision floors at road height over every ground plate. The plates stay at Y_GROUND_TOP so
-- lawns, driveways and pads drawn just above them stay visible, but a truck that leaves the road
-- would drop 0.07 onto a plate and could never climb back over the sidewalk's edge (the chassis
-- stops dead at any lip). These invisible floors keep every block drivable both ways.
for _, plate in folders.Ground:GetChildren() do
	if plate:IsA("BasePart") then
		local floor = slab(
			"GroundCollision",
			`{plate.Name}_Floor`,
			plate.Position.X,
			plate.Position.Z,
			plate.Size.X,
			plate.Size.Z,
			Y_ROAD_TOP,
			0.2,
			plate.Color,
			plate.Material,
			true
		)
		floor.Transparency = 1
	end
end
-- The same over each sidewalk gap: the gap is left open so the entrance reads as a driveway, but
-- its floor would be the baseplate (0.0), a trench a slow truck dips into and cannot leave.
for i, g in SIDEWALK_GAPS do
	local floor = slab(
		"GroundCollision",
		`SidewalkGap_{i}_Floor`,
		(g.minX + g.maxX) / 2,
		(g.minZ + g.maxZ) / 2,
		g.maxX - g.minX,
		g.maxZ - g.minZ,
		Y_ROAD_TOP,
		0.2,
		C.asphalt,
		Enum.Material.Asphalt,
		true
	)
	floor.Transparency = 1
end

-- The baseplate (default.project.json) provides the ground beyond the ring road.

grid.Parent = root
ChangeHistoryService:SetWaypoint("Build city grid")
return `City grid built: {count} parts`
