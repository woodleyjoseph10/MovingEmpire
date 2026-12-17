--!strict
-- Types that cross the client/server boundary. Server-only types (the saved profile) live in
-- ServerScriptService.Server.Data.Schema; the client only ever sees the *View types below.

local SettingsConfig = require(script.Parent.Config.Settings)

export type Settings = SettingsConfig.Settings
export type SettingKey = SettingsConfig.SettingKey

-- Generic success/failure result used by validators and server APIs.
export type Result<T> = { ok: true, value: T } | { ok: false, err: string }

-- What the client is allowed to know about its own company.
export type CompanyView = {
	name: string,
	level: number,
	xp: number,
}

export type PlayerStateView = {
	money: number,
	company: CompanyView,
	settings: Settings,
}

-- Top-level sections of PlayerStateView that can be patched independently.
export type StateSection = "money" | "company" | "settings"

export type PlayerStatePatch = {
	money: number?,
	company: CompanyView?,
	settings: Settings?,
}

-- Server -> client: StateSync
export type StateSyncPayload =
	{
		kind: "Full",
		state: PlayerStateView,
	}
	| {
		kind: "Patch",
		patch: PlayerStatePatch,
	}

-- Server -> client: Notify
export type NotifyKind = "Info" | "Success" | "Error"
export type NotifyPayload = {
	kind: NotifyKind,
	text: string,
}

-- Client -> server: PlayerAction
export type PlayerActionArgs = {
	action: "SetSetting",
	key: SettingKey,
	value: number | boolean,
}

return {}
