--!strict
-- Types that cross the client/server boundary. Server-only types (the saved profile) live in
-- ServerScriptService.Server.Data.Schema; the client only ever sees the *View types below.

local Bonuses = require(script.Parent.Logic.Bonuses)
local ContractLogic = require(script.Parent.Logic.ContractLogic)
local DailyGift = require(script.Parent.Logic.DailyGift)
local Dispatch = require(script.Parent.Logic.Dispatch)
local SettingsConfig = require(script.Parent.Config.Settings)
local SpecialOrder = require(script.Parent.Logic.SpecialOrder)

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
	contractsCompleted: number,
	lifetimeEarnings: number,
}

export type ContractState = ContractLogic.ContractState

-- One furniture type of a job and how far along it is.
export type CargoLine = {
	furnitureId: string,
	total: number,
	loaded: number,
	delivered: number,
}

-- The player's active contract, as the client sees it.
export type ContractView = {
	id: string,
	title: string,
	templateId: string,
	state: ContractState,
	-- What the job pays on completion (after bonuses and wages) and its XP (after bonuses).
	payout: number,
	-- The part of the payout that already came, for loading (ContractLogic.loadPay).
	advance: number,
	xp: number,
	-- Breakdown of payout: base pay, equipment/employee bonus, crew wages.
	grossPay: number,
	bonusPay: number,
	wages: number,
	-- The customer's rating so far, 5 down to 1: every item that falls off the truck lowers it, and the pay with it.
	stars: number,
	-- Where the next item lies that fell off the truck, if any.
	fallen: Vector3?,
	-- What the player carries fell off and can't be delivered before it was on the truck again.
	mustLoad: boolean,
	total: number,
	-- Items moved from where they started (carried, loaded, dropped or delivered).
	collected: number,
	loaded: number,
	delivered: number,
	carrying: boolean,
	-- Required cargo by type, in job order.
	cargo: { CargoLine },
	-- Share of the truck's cargo floor in use, 0..1.
	cargoUsed: number,
	propertyName: string,
	propertyPosition: Vector3,
	destinationName: string,
	destinationPosition: Vector3,
	truckId: string,
	-- The challenge of a special order, and its tip once it is paid.
	special: SpecialOrder.Order?,
	tip: number,
	-- Once a rush order was made in time: how it compares with the player's record.
	record: SpecialOrder.Record?,
}

-- A job on the board. Every template has a place there, empty for a while after the job is done; `locked` explains why
-- one can't be taken.
export type ContractOfferView = {
	id: string,
	templateId: string,
	-- Which version of the template (Contracts.version).
	version: number,
	title: string,
	description: string,
	tier: string,
	districtName: string,
	-- Pay before distance, bonuses and wages; distance adds up to payPerStud per stud.
	basePay: number,
	payPerStud: number,
	xp: number,
	total: number,
	requiredLevel: number,
	special: SpecialOrder.Kind?,
	-- The player's record in rush orders of this template: seconds left.
	bestRush: number?,
	-- Player-facing reason the job can't be accepted (level, district, truck size), or nil.
	locked: string?,
	-- False when every job site for it is busy (other players are using them).
	available: boolean,
}

export type ContractsView = {
	active: ContractView?,
	offers: { ContractOfferView },
	-- Jobs still to come in place of finished ones, and the server time of the next (0 = none).
	newJobs: number,
	nextJobAt: number,
	-- Server time when the next free tow is ready (0 = now), and bought tows left.
	freeTowAt: number,
	tows: number,
}

export type EmployeeView = Bonuses.EmployeeRecord

export type ObjectiveView = {
	id: string,
	text: string,
	progress: number,
	goal: number,
	rewardMoney: number,
	rewardXp: number,
}

-- Fleet, equipment, crew, districts and goals. Catalogs (prices, stats, requirements) come
-- from the shared configs; this is only what the player owns.
export type BusinessView = {
	ownedVehicles: { string },
	selectedVehicle: string,
	equipment: { string },
	employees: { EmployeeView },
	employeeCapacity: number,
	-- Drivers out on jobs of their own.
	trips: { Dispatch.Trip },
	-- Today's roll of the dice until it is taken, and then what they showed.
	gift: DailyGift.Offer?,
	roll: DailyGift.Roll?,
	-- Step reached on the office and the yard (Shared.Config.Base).
	base: { [string]: number },
	districts: { string },
	-- Looks (Shared.Config.Looks): ids owned (with those of the passes), the one worn per slot, and the passes held.
	looks: { owned: { string }, worn: { [string]: string }, passes: { string } },
	bonuses: Bonuses.Totals,
	objective: ObjectiveView?,
	objectivesDone: number,
	objectivesTotal: number,
}

export type PlayerStateView = {
	money: number,
	company: CompanyView,
	settings: Settings,
	contracts: ContractsView,
	business: BusinessView,
}

-- Top-level sections of PlayerStateView that can be patched independently.
export type StateSection = "money" | "company" | "settings" | "contracts" | "business"

export type PlayerStatePatch = {
	money: number?,
	company: CompanyView?,
	settings: Settings?,
	contracts: ContractsView?,
	business: BusinessView?,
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
		action: "Abandon" | "ReturnToBase" | "Tow",
	}

-- Client -> server: CompanyAction. `id` names a catalog entry (vehicle, equipment, role or
-- district id), for Train/Fire an employee id, for WearLook a look, a pass or a slot to clear,
-- for Rename the new company name, for Dispatch a driver and a job ("<employee>|<template>") or the driver alone
-- (go again or not), for OpenGift "Daily". The server checks everything else.
export type CompanyActionKind =
	"BuyVehicle"
	| "SelectVehicle"
	| "BuyEquipment"
	| "Hire"
	| "Train"
	| "Fire"
	| "UnlockDistrict"
	| "UpgradeBase"
	| "WearLook"
	| "Rename"
	| "Dispatch"
	| "OpenGift"

export type CompanyActionArgs = {
	action: CompanyActionKind,
	id: string,
}

-- Client -> server: ShopReport, for statistics only. `id`: a tab of the shop (Open, Look), a look (Look) or a product (Press).
export type ShopReportArgs = {
	step: "Open" | "Look" | "Press",
	id: string,
}

-- Client -> server: LoadReport, for statistics only: this player can move now. The server has the clock.
export type LoadReportArgs = { device: string }

-- Client -> server: FurnitureAction. The client names *what* to act on (ids); every position,
-- including where an item sits in the truck, is decided by the server.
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
	}
	| {
		action: "Unload",
		truckId: string,
	}
	| {
		action: "Door",
		truckId: string,
		open: boolean,
	}

return {}
