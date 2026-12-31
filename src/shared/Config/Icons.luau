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
	flatDolly = { image = "rbxassetid://79599994362941", emoji = "🛹" },
	blankets = { image = "rbxassetid://95284814663522", emoji = "🧣" },
	straps = { image = "rbxassetid://107404390615012", emoji = "🪢" },
	route = { image = "rbxassetid://133458993945793", emoji = "🧭" },
	engine = { image = "rbxassetid://107475706345840", emoji = "🔩" },
	shelf = { image = "rbxassetid://115688893416300", emoji = "🗄️" },
	padding = { image = "rbxassetid://110372694025121", emoji = "🫧" },
	headset = { image = "rbxassetid://122374285339916", emoji = "🎧" },
}

local PATTERNS: { [string]: string } = {
	-- Stitched moving-blanket pattern (windows, cards, tiles) and the slanted stripes of a title bar: light and dark
	-- lines on a transparent picture that repeats.
	quilt = "rbxassetid://78489522298311",
	stripes = "rbxassetid://136493035851235",
}

-- The game's own look (docs/STYLE_GUIDE.md, "Big moments"): pictures of assets/blender/ui/brand.py.
local PICTURES: { [string]: string } = {
	-- The roll-up door of the loading screen.
	door = "rbxassetid://134674771807703",
	-- The crowned box, twice.
	cheer = "rbxassetid://134563610340605",
	thumbs = "rbxassetid://110888020916482",
	logo = "rbxassetid://118709733416659",
	slip = "rbxassetid://111255984504873",
	tag = "rbxassetid://132553846251447",
	stamp = "rbxassetid://82744449521402",
	-- A truck from the side, driving to the right.
	mini = "rbxassetid://86922652557285",
	-- Eight things that fly around, 128 px each.
	bits = "rbxassetid://71251268737375",
	rays = "rbxassetid://97553725353842",
	glow = "rbxassetid://134950937937971",
	-- The badge of each rank, in the order of Shared.Config.Ranks.
	rank1 = "rbxassetid://103130682430417",
	rank2 = "rbxassetid://70768944509250",
	rank3 = "rbxassetid://77718652622772",
	rank4 = "rbxassetid://80325163344496",
	rank5 = "rbxassetid://94077191646824",
	rank6 = "rbxassetid://80705395279268",
}

return {
	LIST = LIST,
	PICTURES = PICTURES,
	PATTERNS = PATTERNS,
}
