--!strict
-- What a company is called as it grows (the level-up reveal and the company window). For show only.

export type Rank = { level: number, name: string, color: Color3 }

local LIST: { Rank } = {
	{ level = 1, name = "Rookie Crew", color = Color3.fromRGB(150, 176, 214) },
	{ level = 3, name = "Local Movers", color = Color3.fromRGB(60, 200, 90) },
	{ level = 6, name = "Pro Movers", color = Color3.fromRGB(50, 140, 255) },
	{ level = 9, name = "Elite Movers", color = Color3.fromRGB(170, 80, 255) },
	{ level = 12, name = "Moving Legends", color = Color3.fromRGB(255, 176, 16) },
	{ level = 16, name = "Moving Empire", color = Color3.fromRGB(255, 60, 110) },
}

local Ranks = { LIST = LIST }

-- The rank of a level, and its place in the list.
function Ranks.get(level: number): (Rank, number)
	for index = #LIST, 1, -1 do
		if level >= LIST[index].level then
			return LIST[index], index
		end
	end
	return LIST[1], 1
end

return Ranks
