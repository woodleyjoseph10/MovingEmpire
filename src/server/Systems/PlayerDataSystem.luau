--!strict
-- Owns each player's profile session: load on join, gate gameplay until loaded, save and
-- release on leave/shutdown. Other systems read data through getData() and change it through
-- update(); money is excluded from update() and can only be written by the single holder of
-- the money writer (EconomySystem).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Janitor = require(ReplicatedStorage.Shared.Util.Janitor)
local ProfileRepository = require(ServerScriptService.Server.Data.ProfileRepository)
local Schema = require(ServerScriptService.Server.Data.Schema)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

type ProfileData = Schema.ProfileData

-- Sections other systems may change through update(). "money" is deliberately absent.
export type WritableSection =
	"company"
	| "stats"
	| "tutorial"
	| "settings"
	| "fleet"
	| "equipment"
	| "employees"
	| "dispatches"
	| "daily"
	| "base"
	| "districts"
	| "objectives"
	| "recentPlaces"
	| "purchases"
	| "cosmetics"

export type MoneyWriter = (player: Player, newBalance: number) -> boolean

type Status = "Loading" | "Ready" | "Leaving"

type Entry = {
	status: Status,
	session: ProfileRepository.Session?,
	janitor: Janitor.Janitor,
}

local LOAD_FAILED_MESSAGE = "Moving Empire could not load your save data, so you were not let in "
	.. "to protect your progress. Please rejoin in a moment."
local SESSION_LOST_MESSAGE = "Your save data was opened on another server. Please rejoin."
local SHUTDOWN_TIMEOUT_SECONDS = 25

local entries: { [Player]: Entry } = {}
local moneyWriterClaimed = false

local PlayerDataSystem = {
	-- (player) after the profile is loaded AND the client has finished loading.
	PlayerReady = Signal.new() :: Signal.Signal<Player>,
	-- (player, section) after a section of a ready player's data changed.
	DataChanged = Signal.new() :: Signal.Signal<Player, Types.StateSection | WritableSection>,
	-- (player) when a player's session is being released (leaving or shutdown).
	PlayerReleasing = Signal.new() :: Signal.Signal<Player>,
	-- (isCritical) when saving is failing repeatedly / recovers.
	SaveHealthChanged = Signal.new() :: Signal.Signal<boolean>,
}

function PlayerDataSystem.isReady(player: Player): boolean
	local entry = entries[player]
	return entry ~= nil and entry.status == "Ready"
end

-- Read access for other systems. Treat the returned table as read-only.
function PlayerDataSystem.getData(player: Player): ProfileData?
	local entry = entries[player]
	if entry == nil or entry.status ~= "Ready" or entry.session == nil then
		return nil
	end
	return entry.session.data
end

-- Applies `mutate` to a ready player's data and announces the change.
-- Returns false (and changes nothing) if the player is not ready.
function PlayerDataSystem.update(player: Player, section: WritableSection, mutate: (data: ProfileData) -> ()): boolean
	local data = PlayerDataSystem.getData(player)
	if data == nil then
		return false
	end
	mutate(data)
	PlayerDataSystem.DataChanged:Fire(player, section)
	return true
end

-- Saves a ready player's profile now and waits until a save that passes `isSaved` is stored. Yields.
function PlayerDataSystem.saveUntil(player: Player, isSaved: (saved: ProfileData) -> boolean): boolean
	local entry = entries[player]
	return entry ~= nil and entry.session ~= nil and entry.session.saveUntil(isSaved)
end

-- Hands out the only function that can set a player's money. Errors if claimed twice, so a
-- second system cannot quietly become a money authority.
function PlayerDataSystem.claimMoneyWriter(): MoneyWriter
	assert(not moneyWriterClaimed, "[PlayerDataSystem] money writer already claimed")
	moneyWriterClaimed = true
	return function(player: Player, newBalance: number): boolean
		local data = PlayerDataSystem.getData(player)
		if data == nil then
			return false
		end
		data.money = newBalance
		PlayerDataSystem.DataChanged:Fire(player, "money")
		return true
	end
end

local function waitForClientLoaded(player: Player): boolean
	-- Player.Presence becomes Connected once the device has loaded the game (and finished any
	-- pre-roll ad). Returns false if the player left first.
	-- Polls instead of waiting on the Presence signal, which never fires if the player leaves.
	while player.Parent == Players and player.Presence ~= Enum.PlayerPresence.Connected do
		task.wait(0.1)
	end
	return player.Parent == Players
end

local function releaseEntry(player: Player)
	local entry = entries[player]
	if entry == nil or entry.status == "Leaving" then
		return
	end
	local wasReady = entry.status == "Ready"
	entry.status = "Leaving"
	if wasReady then
		PlayerDataSystem.PlayerReleasing:Fire(player)
	end
	if entry.session then
		entry.session.release()
	end
	entry.janitor:Cleanup()
	entries[player] = nil
end

local function onPlayerAdded(player: Player)
	if entries[player] then
		return
	end
	local entry: Entry = { status = "Loading", session = nil, janitor = Janitor.new() }
	entries[player] = entry

	local function isGone(): boolean
		return player.Parent ~= Players or entries[player] ~= entry
	end

	local session, reason = ProfileRepository.load(player.UserId, isGone)

	if isGone() then
		-- Left while loading: release immediately so the lock is not held.
		if session then
			session.release()
		end
		return
	end

	if session == nil then
		warn(`[PlayerDataSystem] load failed for {player.UserId}: {reason}`)
		entries[player] = nil
		player:Kick(LOAD_FAILED_MESSAGE)
		return
	end

	entry.session = session
	session.onEnded(function()
		-- Ended while the player is still here. During shutdown that is expected (the server is
		-- saving and closing); otherwise another server took the session lock.
		if entries[player] == entry and entry.status ~= "Leaving" then
			entries[player] = nil
			entry.janitor:Cleanup()
			if not ProfileRepository.isClosing() then
				player:Kick(SESSION_LOST_MESSAGE)
			end
		end
	end)

	if not waitForClientLoaded(player) or isGone() then
		releaseEntry(player)
		return
	end

	if session.data.company.foundedAt == 0 then
		session.data.company.foundedAt = os.time()
	end

	entry.status = "Ready"
	PlayerDataSystem.PlayerReady:Fire(player)
end

-- Studio-only: end a player's session and load it again without leaving, to test that data
-- survives a save/load cycle.
function PlayerDataSystem.debugReload(player: Player): boolean
	local entry = entries[player]
	if entry == nil or entry.status ~= "Ready" or entry.session == nil then
		return false
	end
	-- Wait for the save and lock release to finish before loading again.
	local ended = false
	entry.session.onEnded(function()
		ended = true
	end)
	releaseEntry(player)
	local deadline = os.clock() + 30
	while not ended and os.clock() < deadline do
		task.wait()
	end
	if not ended then
		return false
	end
	task.spawn(onPlayerAdded, player)
	return true
end

function PlayerDataSystem.init()
	ProfileRepository.CriticalStateChanged:Connect(function(isCritical: boolean)
		PlayerDataSystem.SaveHealthChanged:Fire(isCritical)
	end)
end

function PlayerDataSystem.start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(releaseEntry)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		local players = {}
		for player in entries do
			table.insert(players, player)
		end
		print(`[PlayerDataSystem] shutdown: releasing {#players} session(s)`)
		for _, player in players do
			releaseEntry(player)
		end
		-- ProfileStore's own BindToClose waits for the actual saves to finish; this bound
		-- just keeps our handler from hanging if something above yielded unexpectedly.
		local deadline = os.clock() + SHUTDOWN_TIMEOUT_SECONDS
		while next(entries) ~= nil and os.clock() < deadline do
			task.wait()
		end
		print("[PlayerDataSystem] shutdown: all sessions released")
	end)
end

return PlayerDataSystem
