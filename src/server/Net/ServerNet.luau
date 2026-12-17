--!strict
-- Server side of the network boundary. Creates every remote from Shared.Net definitions
-- (and only those), and wraps client -> server handlers with:
--   1. argument count check (exactly one payload table),
--   2. per-player rate limiting,
--   3. schema parsing (handlers only ever receive typed, validated data),
--   4. error isolation (a failing handler never leaks an error to the client).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local RateLimiter = require(script.Parent.RateLimiter)
local Types = require(ReplicatedStorage.Shared.Types)

type Result<T> = Types.Result<T>

local ServerNet = {}

local folder: Folder? = nil
local remotes: { [string]: RemoteEvent | RemoteFunction } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}
local handled: { [string]: boolean } = {}

-- Rejections are logged at most this many times per player per remote, so a spamming client
-- cannot flood the server log.
local MAX_LOGGED_REJECTIONS = 5
local rejectionCounts: { [number]: { [string]: number } } = {}

local function logRejection(player: Player, name: string, reason: string)
	local perPlayer = rejectionCounts[player.UserId]
	if perPlayer == nil then
		perPlayer = {}
		rejectionCounts[player.UserId] = perPlayer
	end
	local count = (perPlayer[name] or 0) + 1
	perPlayer[name] = count
	if count <= MAX_LOGGED_REJECTIONS then
		warn(`[ServerNet] rejected {name} from {player.UserId}: {reason}`)
	elseif count == MAX_LOGGED_REJECTIONS + 1 then
		warn(`[ServerNet] further {name} rejections from {player.UserId} will not be logged`)
	end
end

local function getRemoteEvent(name: string): RemoteEvent
	local remote = remotes[name]
	assert(remote ~= nil and remote:IsA("RemoteEvent"), `[ServerNet] '{name}' is not a RemoteEvent; call setup() first`)
	return remote :: RemoteEvent
end

-- Creates the Remotes folder and every defined remote. Called once by the bootstrap before
-- any system initializes.
function ServerNet.setup()
	assert(folder == nil, "[ServerNet] setup() called twice")
	local existing = ReplicatedStorage:FindFirstChild(Net.FOLDER_NAME)
	if existing then
		-- Remotes are only ever created here; anything already present is stale (e.g. saved
		-- into the place file by accident) and is replaced.
		warn(`[ServerNet] replacing pre-existing ReplicatedStorage.{Net.FOLDER_NAME}`)
		existing:Destroy()
	end

	local newFolder = Instance.new("Folder")
	newFolder.Name = Net.FOLDER_NAME
	for _, definition in Net.DEFINITIONS do
		assert(remotes[definition.name] == nil, `[ServerNet] duplicate remote definition '{definition.name}'`)
		local remote: RemoteEvent | RemoteFunction = if definition.className == "RemoteEvent"
			then Instance.new("RemoteEvent")
			else Instance.new("RemoteFunction")
		remote.Name = definition.name
		remote.Parent = newFolder
		remotes[definition.name] = remote
		if definition.rateLimit then
			limiters[definition.name] =
				RateLimiter.new(definition.rateLimit.capacity, definition.rateLimit.refillPerSecond)
		end
	end
	newFolder.Parent = ReplicatedStorage
	folder = newFolder

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:remove(player.UserId)
		end
		rejectionCounts[player.UserId] = nil
	end)
end

-- Registers the single handler for a client -> server RemoteEvent.
function ServerNet.onEvent<T>(
	name: Net.RemoteName,
	parse: (unknown) -> Result<T>,
	handler: (player: Player, args: T) -> ()
)
	local definition = Net.getDefinition(name)
	assert(definition.direction == "ClientToServer", `[ServerNet] '{name}' is not client -> server`)
	assert(not handled[name], `[ServerNet] '{name}' already has a handler`)
	handled[name] = true

	local remote = getRemoteEvent(name)
	local limiter = limiters[name]

	remote.OnServerEvent:Connect(function(player: Player, ...: unknown)
		if select("#", ...) ~= 1 then
			logRejection(player, name, "expected exactly one argument")
			return
		end
		if limiter and not limiter:allow(player.UserId) then
			logRejection(player, name, "rate limited")
			return
		end
		local result = parse((...))
		if not result.ok then
			logRejection(player, name, result.err)
			return
		end
		local ok, err = pcall(handler, player, result.value)
		if not ok then
			warn(`[ServerNet] handler for {name} failed for {player.UserId}: {err}`)
		end
	end)
end

-- Typed server -> client senders. One function per remote keeps payloads type-checked.
function ServerNet.sendState(player: Player, payload: Types.StateSyncPayload)
	getRemoteEvent(Net.Names.StateSync):FireClient(player, payload)
end

function ServerNet.sendNotify(player: Player, payload: Types.NotifyPayload)
	getRemoteEvent(Net.Names.Notify):FireClient(player, payload)
end

-- Warns about client -> server remotes that no system handles (called after all systems init).
function ServerNet.verifyHandlers()
	for _, definition in Net.DEFINITIONS do
		if definition.direction == "ClientToServer" and not handled[definition.name] then
			warn(`[ServerNet] remote '{definition.name}' has no server handler`)
		end
	end
end

return ServerNet
