--!strict
-- Pure: where somebody is who walks along a line of points at a steady speed. The server uses it to know when a crew
-- member arrives, the clients to move them smoothly in between (CrewController).

local WalkPath = {}

function WalkPath.length(points: { Vector3 }): number
	local sum = 0
	for index = 2, #points do
		sum += (points[index] - points[index - 1]).Magnitude
	end
	return sum
end

-- The place `studs` along the line, looking level the way it goes; beyond an end it stays there.
function WalkPath.at(points: { Vector3 }, studs: number): CFrame
	local left = math.max(studs, 0)
	local facing = Vector3.new(0, 0, -1)
	for index = 2, #points do
		local step = points[index] - points[index - 1]
		local flat = Vector3.new(step.X, 0, step.Z)
		if flat.Magnitude > 0.01 then
			facing = flat.Unit
		end
		if left < step.Magnitude then
			return CFrame.lookAlong(points[index - 1] + step.Unit * left, facing)
		end
		left -= step.Magnitude
	end
	return CFrame.lookAlong(points[#points], facing)
end

-- The same line without its last `studs`.
function WalkPath.shorten(points: { Vector3 }, studs: number): { Vector3 }
	local keep = math.max(WalkPath.length(points) - studs, 0)
	local result = { points[1] }
	for index = 2, #points do
		local step = (points[index] - points[index - 1]).Magnitude
		if step >= keep then
			if step > 0 then
				table.insert(result, points[index - 1]:Lerp(points[index], keep / step))
			end
			break
		end
		keep -= step
		table.insert(result, points[index])
	end
	return result
end

return WalkPath
