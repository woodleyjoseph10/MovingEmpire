--!strict
-- Sends each player a read-only view of their own state: a Full snapshot when they become
-- ready, then Patch messages for changed sections. Changes within one frame are batched into
-- a single Patch per player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerDataSystem = require(script.Parent.PlayerDataSystem)
local Schema = require(ServerScriptService.Server.Data.Schema)
local ServerNet = require(ServerScriptService.Server.Net.ServerNet)
local Types = require(ReplicatedStorage.Shared.Types)

type ProfileData = Schema.ProfileData

local dirty: { [Player]: { [Types.StateSection]: true } } = {}

local StateSyncSystem = {}

local function companyView(data: ProfileData): Types.CompanyView
	return {
		name = data.company.name,
		level = data.company.level,
		xp = data.company.xp,
	}
end

function StateSyncSystem.buildView(data: ProfileData): Types.PlayerStateView
	return {
		money = data.money,
		company = companyView(data),
		settings = table.clone(data.settings),
	}
end

local function sendFull(player: Player)
	local data = PlayerDataSystem.getData(player)
	if data then
		dirty[player] = nil
		ServerNet.sendState(player, { kind = "Full", state = StateSyncSystem.buildView(data) })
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
			ServerNet.sendState(player, { kind = "Patch", patch = patch })
		end
	end
end

local VISIBLE_SECTIONS: { [string]: Types.StateSection } = {
	money = "money",
	company = "company",
	settings = "settings",
}

function StateSyncSystem.init()
	PlayerDataSystem.PlayerReady:Connect(sendFull)
	PlayerDataSystem.DataChanged:Connect(function(player: Player, section: string)
		local visible = VISIBLE_SECTIONS[section]
		if visible == nil then
			return -- server-only section, nothing to send
		end
		local sections = dirty[player]
		if sections == nil then
			sections = {}
			dirty[player] = sections
		end
		sections[visible] = true
	end)
	PlayerDataSystem.PlayerReleasing:Connect(function(player: Player)
		dirty[player] = nil
	end)
end

function StateSyncSystem.start()
	RunService.Heartbeat:Connect(flush)
end

return StateSyncSystem
