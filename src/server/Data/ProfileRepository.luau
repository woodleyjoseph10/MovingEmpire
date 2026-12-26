--!strict
-- The only module that talks to the persistence library. Everything else uses the Session
-- type below, so ProfileStore can be swapped for another backend by rewriting this file.
--
-- ProfileStore provides: session locking (one server owns a profile at a time), auto-save,
-- retries with backoff, and saving every open profile on BindToClose. In Studio without
-- API access it automatically uses an in-memory mock store (data is not persisted).

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Migrations = require(script.Parent.Migrations)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Schema = require(script.Parent.Schema)
local Signal = require(game:GetService("ReplicatedStorage").Shared.Util.Signal)

type RawTable = { [unknown]: unknown }

export type Session = {
	data: Schema.ProfileData,
	isActive: () -> boolean,
	-- Saves now and waits until a save that passes `isSaved` is stored. False when that did not happen in time.
	saveUntil: (isSaved: (saved: Schema.ProfileData) -> boolean) -> boolean,
	-- Saves and releases the session lock. Safe to call more than once.
	release: () -> (),
	-- Fires once when the session ends for any reason (released here, taken over by another
	-- server, or server shutdown).
	onEnded: (callback: () -> ()) -> (),
}

local STORE_NAME = "MovingEmpire_Profiles_v1"
local AUTO_SAVE_SECONDS = 120
local CONFIRM_SAVE_SECONDS = 60

ProfileStore.SetConstant("AUTO_SAVE_PERIOD", AUTO_SAVE_SECONDS)

-- No ProfileStore template: a new profile starts as {} and Schema.normalize fills it from
-- Schema.defaults(), so defaults live in one place and are applied the same way on every load.
local store = ProfileStore.New(STORE_NAME)

local ProfileRepository = {
	-- Fires (isCritical) when the DataStore is failing repeatedly / recovers.
	CriticalStateChanged = Signal.new() :: Signal.Signal<boolean>,
}

-- Studio-only fault injection for testing the load-failure path.
local simulateLoadFailure = false

function ProfileRepository.setSimulatedLoadFailure(enabled: boolean)
	assert(RunService:IsStudio(), "[ProfileRepository] fault injection is Studio-only")
	simulateLoadFailure = enabled
end

function ProfileRepository.keyFor(userId: number): string
	return `Player_{userId}`
end

-- True once the server has begun shutting down (ProfileStore is saving and ending sessions).
function ProfileRepository.isClosing(): boolean
	return ProfileStore.IsClosing
end

-- Where data is going: "Access" (real DataStore), "NoAccess"/"NoInternet" (mock), "NotReady".
function ProfileRepository.getBackendState(): string
	return ProfileStore.DataStoreState
end

-- Loads and locks a player's profile, then migrates and repairs it.
-- `isCancelled` is polled while waiting (e.g. the player left).
-- Returns nil and a reason when the profile must not be used.
function ProfileRepository.load(userId: number, isCancelled: () -> boolean): (Session?, string?)
	if simulateLoadFailure then
		return nil, "simulated load failure (Studio fault injection)"
	end

	local profile = store:StartSessionAsync(ProfileRepository.keyFor(userId), { Cancel = isCancelled })
	if profile == nil then
		return nil, if isCancelled() then "cancelled" else "profile could not be loaded"
	end

	local raw = (profile.Data :: unknown) :: RawTable
	-- Migrates a copy: if any step fails, the profile is released exactly as it was loaded,
	-- never half-migrated. A profile from a newer server version is refused the same way.
	local migrated = Migrations.apply(raw, Schema.VERSION)
	if not migrated.ok then
		profile:EndSession()
		return nil, migrated.err
	end

	local data, repairs = Schema.normalize(raw)
	if #repairs > 0 then
		warn(`[ProfileRepository] repaired profile for {userId}: {table.concat(repairs, "; ")}`)
	end

	profile:AddUserId(userId) -- GDPR / right-to-erasure association

	local released = false
	local session: Session = {
		data = data,
		isActive = function(): boolean
			return profile:IsActive()
		end,
		saveUntil = function(isSaved: (saved: Schema.ProfileData) -> boolean): boolean
			local function stored(): boolean
				local saved = (profile.LastSavedData :: unknown) :: RawTable
				-- A save from before the profile had every section can't hold the change either.
				local ok, result = pcall(isSaved, (saved :: unknown) :: Schema.ProfileData)
				return ok and result
			end
			if stored() then
				return true
			end
			if profile:IsActive() then
				profile:Save()
			end
			-- The player may leave meanwhile: releasing the session saves as well.
			local deadline = os.clock() + CONFIRM_SAVE_SECONDS
			while not stored() and os.clock() < deadline do
				task.wait(0.1)
			end
			return stored()
		end,
		release = function()
			if not released then
				released = true
				profile:EndSession()
			end
		end,
		onEnded = function(callback: () -> ())
			profile.OnSessionEnd:Connect(callback)
		end,
	}
	return session, nil
end

ProfileStore.OnError:Connect(function(message: string, storeName: string, key: string)
	warn(`[ProfileRepository] DataStore error ({storeName}/{key}): {message}`)
end)

ProfileStore.OnCriticalToggle:Connect(function(isCritical: boolean)
	ProfileRepository.CriticalStateChanged:Fire(isCritical)
end)

return ProfileRepository
