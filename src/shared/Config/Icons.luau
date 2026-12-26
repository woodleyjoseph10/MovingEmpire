--!strict
-- The game's icons and the two surface patterns of the screens (docs/SHOP_AND_UI_PLAN.md). An empty image id shows the
-- emoji instead (icons) or a plain surface (patterns), so the screens work before an upload.

export type Icon = { image: string, emoji: string }

local LIST: { [string]: Icon } = {
	shop = { image = "rbxassetid://133171366579212", emoji = "🛒" },
	office = { image = "rbxassetid://116933222411738", emoji = "🏢" },
	garage = { image = "rbxassetid://107548120119353", emoji = "🏠" },
	truck = { image = "rbxassetid://73707292312045", emoji = "🚚" },
	cap = { image = "rbxassetid://118442767643665", emoji = "👷" },
	clipboard = { image = "rbxassetid://107156065191362", emoji = "📋" },
	trophy = { image = "rbxassetid://114093130607518", emoji = "🏆" },
	gear = { image = "rbxassetid://125506926820162", emoji = "⚙️" },
	money = { image = "rbxassetid://113638912212127", emoji = "💵" },
	sign = { image = "rbxassetid://113550413569494", emoji = "🗺️" },
	hook = { image = "rbxassetid://90404196158480", emoji = "🔧" },
	bolt = { image = "rbxassetid://127327705165120", emoji = "⚡" },
	boxes = { image = "rbxassetid://94818727592314", emoji = "📦" },
	crown = { image = "rbxassetid://117587163800132", emoji = "👑" },
	roller = { image = "rbxassetid://130044797938521", emoji = "🎨" },
	vest = { image = "rbxassetid://94544714305490", emoji = "🦺" },
	dolly = { image = "rbxassetid://127812327897197", emoji = "🧰" },
}

local PATTERNS: { [string]: string } = {
	-- Stitched moving-blanket pattern (windows, cards, tiles) and the slanted stripes of a title bar: light and dark
	-- lines on a transparent picture that repeats.
	quilt = "rbxassetid://78489522298311",
	stripes = "rbxassetid://136493035851235",
}

return {
	LIST = LIST,
	PATTERNS = PATTERNS,
}
