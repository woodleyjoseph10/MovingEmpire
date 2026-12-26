--!strict
-- Pure geometry for Shared.Config.CityLayout: a road's centre line as short straight pieces, with rounded corners.

export type Piece = { from: Vector2, to: Vector2, curved: boolean }

-- Straight pieces per corner. More looks rounder and costs more parts.
local CORNER_PIECES = 12

local CityPath = {}

function CityPath.centreline(points: { Vector2 }, bend: number): { Piece }
	local pieces: { Piece } = {}
	local cursor = points[1]
	local function lineTo(to: Vector2, curved: boolean)
		if (to - cursor).Magnitude > 0.01 then
			table.insert(pieces, { from = cursor, to = to, curved = curved })
			cursor = to
		end
	end
	for i = 2, #points - 1 do
		local corner = points[i]
		local back, ahead = (points[i - 1] - corner).Unit, (points[i + 1] - corner).Unit
		-- Every corner in the plan is square, so the arc starts and ends `bend` studs from it.
		assert(math.abs(back:Dot(ahead)) < 0.001, "corners must be 90 degrees")
		local centre = corner + (back + ahead) * bend
		lineTo(corner + back * bend, false)
		for step = 1, CORNER_PIECES do
			local angle = step / CORNER_PIECES * math.pi / 2
			lineTo(centre - ahead * (bend * math.cos(angle)) - back * (bend * math.sin(angle)), true)
		end
	end
	lineTo(points[#points], false)
	return pieces
end

-- Distance from a point to the nearest place on the centre line.
function CityPath.distance(pieces: { Piece }, point: Vector2): number
	local best = math.huge
	for _, piece in pieces do
		local along = piece.to - piece.from
		local t = math.clamp((point - piece.from):Dot(along) / along:Dot(along), 0, 1)
		best = math.min(best, (piece.from + along * t - point).Magnitude)
	end
	return best
end

-- Points along the centre line, at most `step` studs apart, both ends included.
function CityPath.samples(pieces: { Piece }, step: number): { Vector2 }
	local result = { pieces[1].from }
	for _, piece in pieces do
		local count = math.ceil((piece.to - piece.from).Magnitude / step)
		for i = 1, count do
			table.insert(result, piece.from:Lerp(piece.to, i / count))
		end
	end
	return result
end

-- Where two lines meet, ends included.
function CityPath.meetings(a: { Piece }, b: { Piece }): { Vector2 }
	local result: { Vector2 } = {}
	for _, p in a do
		local u = p.to - p.from
		for _, q in b do
			local v, between = q.to - q.from, q.from - p.from
			local cross = u:Cross(v)
			if math.abs(cross) > 0.001 then
				local alongP, alongQ = between:Cross(v) / cross, between:Cross(u) / cross
				local slackP, slackQ = 1 / u.Magnitude, 1 / v.Magnitude
				if alongP > -slackP and alongP < 1 + slackP and alongQ > -slackQ and alongQ < 1 + slackQ then
					table.insert(result, p.from + u * alongP)
				end
			else
				for _, point in { q.from, q.to } do
					if (point - p.from).Magnitude < 1 or (point - p.to).Magnitude < 1 then
						table.insert(result, point)
					end
				end
			end
		end
	end
	return result
end

return CityPath
