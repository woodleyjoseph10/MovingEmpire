-- Prints the texts of the catalogs, for tools/language/list.js. Run it in Studio's command bar in a copy of the current
-- code and save what it prints as tools/language/config.json.
local Shared = game:GetService("ReplicatedStorage").Shared
local texts, titles = {}, {}
-- Fields with words a player reads.
local FIELDS = { displayName = true, description = true, title = true, text = true, noun = true, who = true }
local function walk(value, into)
	for key, entry in value do
		if type(entry) == "table" then
			if key == "details" then
				for _, line in entry do
					into[line] = true
				end
			else
				walk(entry, into)
			end
		elseif type(entry) == "string" and FIELDS[key] then
			into[entry] = true
			-- Big titles show these in capitals.
			if key == "displayName" and into == titles then
				texts[string.upper(entry)] = true
			end
		end
	end
end
local Config = Shared.Config
for _, name in { "Contracts", "Furniture", "Looks", "Objectives", "Settings", "Shop" } do
	walk(require(Config[name]), texts)
end
for _, name in { "Base", "Districts", "Employees", "Equipment", "Vehicles" } do
	local config = require(Config[name])
	walk(config, titles)
	local all = config.list or config.listRoles
	walk(if all then all() else {}, titles)
end
for text in titles do
	texts[text] = true
end
for _, rank in require(Config.Ranks).LIST do
	texts[rank.name] = true
end
for _, tip in require(Config.Tips) do
	texts[tip] = true
end
-- Every version of every job, and how its customer says what has to move.
local Contracts, Furniture = require(Config.Contracts), require(Config.Furniture)
local Dialogue = require(Shared.Logic.Dialogue)
for _, template in Contracts.list() do
	for number = 1, Contracts.versionCount(template.id) do
		local version = Contracts.version(template.id, number)
		texts[version.title], texts[version.description] = true, true
		local items, furniture = {}, false
		for _, entry in version.items do
			local definition = Furniture.get(entry.furnitureId)
			table.insert(items, { noun = definition.noun, count = entry.count })
			furniture = furniture or definition.size ~= "Small"
		end
		texts[Dialogue.listItems(items, furniture)] = true
	end
end
local list = {}
for text in texts do
	table.insert(list, text)
end
table.sort(list)
print(game:GetService("HttpService"):JSONEncode(list))
