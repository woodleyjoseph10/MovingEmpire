--!strict
-- Remote definitions: name, class, direction and rate limit for every remote in the game.
-- The server creates exactly these instances (ServerNet); the client binds to them (ClientNet).

local RemoteNames = require(script.RemoteNames)

export type RemoteName = RemoteNames.RemoteName

export type RateLimit = {
	-- Burst size: how many calls a player can make back to back.
	capacity: number,
	-- Sustained rate: tokens restored per second.
	refillPerSecond: number,
}

export type RemoteDefinition = {
	name: RemoteName,
	className: "RemoteEvent" | "RemoteFunction",
	direction: "ClientToServer" | "ServerToClient",
	rateLimit: RateLimit?,
}

local DEFINITIONS: { RemoteDefinition } = {
	{
		name = RemoteNames.PlayerAction,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 10, refillPerSecond = 4 },
	},
	{
		name = RemoteNames.ContractAction,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 4, refillPerSecond = 1 },
	},
	{
		name = RemoteNames.FurnitureAction,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 8, refillPerSecond = 4 },
	},
	{
		name = RemoteNames.CompanyAction,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 5, refillPerSecond = 2 },
	},
	{
		-- For statistics only. Enough to tap through the looks.
		name = RemoteNames.ShopReport,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 20, refillPerSecond = 3 },
	},
	{
		-- For statistics only. Sent once per visit.
		name = RemoteNames.LoadReport,
		className = "RemoteEvent",
		direction = "ClientToServer",
		rateLimit = { capacity = 2, refillPerSecond = 0.1 },
	},
	{
		name = RemoteNames.StateSync,
		className = "RemoteEvent",
		direction = "ServerToClient",
	},
	{
		name = RemoteNames.Notify,
		className = "RemoteEvent",
		direction = "ServerToClient",
	},
}

local Net = {
	-- Folder in ReplicatedStorage that holds every remote.
	FOLDER_NAME = "Remotes",
	DEFINITIONS = DEFINITIONS,
	Names = RemoteNames,
}

function Net.getDefinition(name: RemoteName): RemoteDefinition
	for _, definition in DEFINITIONS do
		if definition.name == name then
			return definition
		end
	end
	error(`[Net] no definition for remote '{name}'`)
end

return Net
