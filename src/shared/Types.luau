--!strict
-- Types that cross the client/server boundary. Server-only types (the saved profile) live in
-- ServerScriptService.Server.Data.Schema; the client only ever sees the *View types below.

local ContractLogic = require(script.Parent.Logic.ContractLogic)
local SettingsConfig = require(script.Parent.Config.Settings)

export type Settings = SettingsConfig.Settings
export type SettingKey = SettingsConfig.SettingKey

-- Generic success/failure result used by validators and server APIs.
export type Result<T> = { ok: true, value: T } | { ok: false, err: string }

-- What the client is allowed to know about its own company.
-- Level numbers are computed on the server (Shared.Logic.Progression); the HUD only shows them.
export type CompanyView = {
	name: string,
	level: number,
	-- Lifetime company XP.
	totalXp: number,
	-- XP earned toward the next level, and XP that level needs (0 at the maximum level).
	xpIntoLevel: number,
	xpForLevel: number,
	isMaxLevel: boolean,
}

export type ContractState = ContractLogic.ContractState

-- The player's active contract, as the client sees it.
export type ContractView = {
	id: string,
	title: string,
	state: ContractState,
	payout: number,
	xp: number,
	total: number,
	-- Items moved from where they started (carried, loaded, dropped or delivered).
	collected: number,
	loaded: number,
	delivered: number,
	carrying: boolean,
	propertyName: string,
	propertyPosition: Vector3,
	destinationName: string,
	destinationPosition: Vector3,
	truckId: string,
}

-- A contract the player can accept.
export type ContractOfferView = {
	id: string,
	title: string,
	payout: number,
	xp: number,
	total: number,
	-- False when no property is free (another player is using it).
	available: boolean,
}

export type ContractsView = {
	active: ContractView?,
	offer: ContractOfferView?,
}

export type PlayerStateView = {
	money: number,
	company: CompanyView,
	settings: Settings,
	contracts: ContractsView,
}

-- Top-level sections of PlayerStateView that can be patched independently.
export type StateSection = "money" | "company" | "settings" | "contracts"

export type PlayerStatePatch = {
	money: number?,
	company: CompanyView?,
	settings: Settings?,
	contracts: ContractsView?,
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

-- Client -> server: ContractAction
export type ContractActionArgs =
	{
		action: "Accept",
		contractId: string,
	}
	| {
		action: "Abandon",
	}

-- Client -> server: FurnitureAction. The client names *what* to act on (ids, slot index);
-- every position is decided by the server.
export type FurnitureActionArgs =
	{
		action: "PickUp",
		itemId: string,
	}
	| {
		action: "Drop",
	}
	| {
		action: "Load",
		truckId: string,
		slot: number,
	}
	| {
		action: "Unload",
		truckId: string,
		slot: number,
	}

return {}
