--!strict
-- Yellow arrows on the road from the player to the place of the job, along the fastest way (Shared.Logic.Route).
-- Client only. They lie at fixed places and go out behind the player; leaving the way finds a new one from there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CityLayout = require(ReplicatedStorage.Shared.Config.CityLayout)
local Route = require(ReplicatedStorage.Shared.Logic.Route)

export type RouteTrail = {
	-- Two halves each.
	arrows: { { Part } },
	edges: { Route.Edge },
	goal: Vector2?,
	way: { { at: Vector2, heading: Vector2 } },
	-- The arrow the player is at.
	reached: number,
}

local COUNT = 22
local SPACING = 13
-- Off the way when this far from the arrows around the last one passed.
local OFF_WAY = 32
local LOOK_AHEAD = 5
-- No arrow under the truck.
local SKIP = 2
local HEIGHT = 0.3
local COLOR = Color3.fromRGB(235, 140, 20)
-- Length, thickness and width of half an arrow, and how far it is turned.
local HALF, TURNED = Vector3.new(1.3, 0.2, 4.6), math.rad(42)

local RouteTrail = {}

function RouteTrail.create(): RouteTrail
	local arrows = {}
	for _ = 1, COUNT do
		local halves = {}
		for _ = 1, 2 do
			local part = Instance.new("Part")
			part.Name = "RouteArrow"
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Material = Enum.Material.Neon
			part.Color = COLOR
			part.Size = HALF
			table.insert(halves, part)
		end
		table.insert(arrows, halves)
	end
	return { arrows = arrows, edges = Route.network(), goal = nil, way = {}, reached = 1 }
end

function RouteTrail.hide(trail: RouteTrail)
	trail.goal = nil
	for _, halves in trail.arrows do
		for _, part in halves do
			part.Parent = nil
		end
	end
end

-- The arrow nearest to a point, from the last one reached on, and how far away it is.
local function nearest(trail: RouteTrail, from: Vector2): (number, number)
	local best, distance = trail.reached, math.huge
	for index = trail.reached, math.min(trail.reached + LOOK_AHEAD, #trail.way) do
		local away = (trail.way[index].at - from).Magnitude
		if away < distance then
			best, distance = index, away
		end
	end
	return best, distance
end

function RouteTrail.show(trail: RouteTrail, goal: Vector3, from: Vector3, facing: Vector3?)
	local district = Workspace:FindFirstChild("District")
	if district == nil or district:GetAttribute("Layout") ~= CityLayout.ID then
		return -- the old map has other roads
	end
	local at, to = Vector2.new(from.X, from.Z), Vector2.new(goal.X, goal.Z)
	local moved = trail.goal ~= to
	local reached, distance = nearest(trail, at)
	if moved or distance > OFF_WAY then
		local points = Route.find(trail.edges, at, to, if facing then Vector2.new(facing.X, facing.Z) else nil)
		trail.goal, trail.way, trail.reached = to, Route.spaced(points, SPACING), 1
	elseif reached == trail.reached then
		return
	else
		trail.reached = reached
	end
	for index, halves in trail.arrows do
		local spot = trail.way[trail.reached + SKIP + index - 1]
		for side, part in halves do
			if spot then
				local middle = Vector3.new(spot.at.X, HEIGHT, spot.at.Y)
				local frame = CFrame.lookAt(middle, middle + Vector3.new(spot.heading.X, 0, spot.heading.Y))
				local turned = frame * CFrame.Angles(0, if side == 1 then TURNED else -TURNED, 0)
				part.CFrame = turned * CFrame.new(0, 0, HALF.Z / 2 - HALF.X / 2)
				-- The far end fades.
				part.Transparency = math.clamp((index - COUNT + 6) / 7, 0, 1)
			end
			part.Parent = if spot then Workspace else nil
		end
	end
end

return RouteTrail
