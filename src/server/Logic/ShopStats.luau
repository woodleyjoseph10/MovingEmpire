--!strict
-- Pure parts of the shop statistics (ShopStatsSystem).

-- Lowest number of each group: Roblox counts only so many different values, so levels and jobs are reported in groups.
local GROUPS: { { from: number, name: string } } = {
	{ from = 21, name = "21+" },
	{ from = 11, name = "11-20" },
	{ from = 6, name = "6-10" },
	{ from = 3, name = "3-5" },
	{ from = 2, name = "2" },
	{ from = 1, name = "1" },
}

local ShopStats = {}

function ShopStats.group(count: number): string
	for _, group in GROUPS do
		if count >= group.from then
			return group.name
		end
	end
	return "0"
end

-- True the first time a visit meets this, so trying the same look ten times counts once.
function ShopStats.isNew(seen: { [string]: true }, key: string): boolean
	if seen[key] then
		return false
	end
	seen[key] = true
	return true
end

-- Somebody's first purchase, asked right after it was handed out: receipts remembered and passes held, this one included.
function ShopStats.isFirst(receipts: number, passes: { [string]: boolean }): boolean
	local count = receipts
	for _, has in passes do
		count += if has then 1 else 0
	end
	return count <= 1
end

return ShopStats
