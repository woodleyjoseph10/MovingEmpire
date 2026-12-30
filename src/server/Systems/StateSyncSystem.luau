--!strict
-- Sends each player a read-only view of their own state: a Full snapshot when they become
-- ready, then Patch messages for changed sections. Changes within one frame are batched into
-- a single Patch per player.
--
-- Sections backed by the profile (money, company, settings) are read from PlayerDataSystem.
-- Runtime sections that are not saved (contracts) come from a provider that the owning system
-- registers in its init(); it then calls markDirty when that state changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local Schema = require(ServerScriptService.Server.Data.Schema)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)

type ProfileData = Schema.ProfileData

local dirty: { [Player]: { [Types.StateSection]: true } } = {}

export type ContractsProvider = (player: Player) -> Types.ContractsView
export type BusinessProvider = (player: Player, data: ProfileData) -> Types.BusinessView

local contractsProvider: ContractsProvider? = nil
local businessProvider: BusinessProvider? = nil

local StateSyncSystem = {}

local function contractsView(player: Player): Types.ContractsView
	local provider = contractsProvider
	if provider then
		return provider(player)
	end
	return { offers = {}, newJobs = 0, nextJobAt = 0, freeTowAt = 0, tows = 0 }
end

local function businessView(player: Player, data: ProfileData): Types.BusinessView
	local provider = businessProvider
	assert(provider, "[StateSyncSystem] business provider not set")
	return provider(player, data)
end

-- Registers the function that builds a player's business section. Call once, from init().
function StateSyncSystem.setBusinessProvider(provider: BusinessProvider)
	assert(businessProvider == nil, "business provider already set")
	businessProvider = provider
end

-- Registers the function that builds a player's contracts section. Call once, from init().
function StateSyncSystem.setContractsProvider(provider: ContractsProvider)
	assert(contractsProvider == nil, "contracts provider already set")
	contractsProvider = provider
end

-- Queues a section for the next Patch. Ignored until the player has had their Full snapshot.
function StateSyncSystem.markDirty(player: Player, section: Types.StateSection)
	if not PlayerDataSystem.isReady(player) then
		return
	end
	local sections = dirty[player]
	if sections == nil then
		sections = {}
		dirty[player] = sections
	end
	sections[section] = true
end

local function companyView(data: ProfileData): Types.CompanyView
	local progress = Progression.progress(data.company.totalXp)
	return {
		name = data.company.name,
		level = progress.level,
		totalXp = progress.totalXp,
		xpIntoLevel = progress.xpIntoLevel,
		xpForLevel = progress.xpForLevel,
		isMaxLevel = progress.isMaxLevel,
		contractsCompleted = data.stats.contractsCompleted,
		lifetimeEarnings = data.stats.lifetimeEarnings,
	}
end

function StateSyncSystem.buildView(
	data: ProfileData,
	contracts: Types.ContractsView,
	business: Types.BusinessView
): Types.PlayerStateView
	return {
		money = data.money,
		company = companyView(data),
		settings = table.clone(data.settings),
		contracts = contracts,
		business = business,
	}
end

local function sendFull(player: Player)
	local data = PlayerDataSystem.getData(player)
	if data then
		dirty[player] = nil
		ServerNet.sendState(player, {
			kind = "Full",
			state = StateSyncSystem.buildView(data, contractsView(player), businessView(player, data)),
		})
	end
end

local function flush()
	if next(dirty) == nil then
		return
	end
	local batch = dirty
	dirty = {}
	for player, sections in batch do
		local data = PlayerDataSystem.getData(player)
		if data then
			local patch: Types.PlayerStatePatch = {}
			if sections.money then
				patch.money = data.money
			end
			if sections.company then
				patch.company = companyView(data)
			end
			if sections.settings then
				patch.settings = table.clone(data.settings)
			end
			if sections.contracts then
				patch.contracts = contractsView(player)
			end
			if sections.business then
				patch.business = businessView(player, data)
			end
			ServerNet.sendState(player, { kind = "Patch", patch = patch })
		end
	end
end

-- Which client sections a change to a saved section affects. Unlock states, goal progress
-- and the job board depend on level, stats and everything the company owns.
local VISIBLE_SECTIONS: { [string]: { Types.StateSection } } = {
	money = { "money" },
	company = { "company", "business", "contracts" },
	settings = { "settings" },
	stats = { "company", "business" },
	fleet = { "business", "contracts" },
	equipment = { "business", "contracts" },
	base = { "business", "contracts" },
	employees = { "business", "contracts" },
	dispatches = { "business", "contracts" },
	daily = { "business" },
	districts = { "business", "contracts" },
	objectives = { "business" },
	purchases = { "contracts" },
	cosmetics = { "business" },
}

function StateSyncSystem.init()
	PlayerDataSystem.PlayerReady:Connect(sendFull)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		local visible = VISIBLE_SECTIONS[section]
		if visible == nil then
			return -- server-only section, nothing to send
		end
		for _, name in visible do
			StateSyncSystem.markDirty(player, name)
		end
	end)
	PlayerDataSystem.PlayerReleasing:Connect(function(player: Player)
		dirty[player] = nil
	end)
end

function StateSyncSystem.start()
	RunService.Heartbeat:Connect(flush)
end

return StateSyncSystem
