--!strict
-- Local mirror of the state the server sends. Read-only for the rest of the client: UI reads
-- get() and listens to Changed; nothing here is authoritative.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local state: Types.PlayerStateView? = nil

local StateController = {
	-- (state, changedSections) after every Full or Patch message.
	Changed = Signal.new() :: Signal.Signal<Types.PlayerStateView, { Types.StateSection }>,
}

function StateController.get(): Types.PlayerStateView?
	return state
end

local function apply(payload: Types.StateSyncPayload)
	if payload.kind == "Full" then
		state = payload.state
		local all: { Types.StateSection } = { "money", "company", "settings", "contracts", "business" }
		StateController.Changed:Fire(payload.state, all)
		return
	end

	local current = state
	if current == nil then
		return -- a Patch before the first Full cannot be applied; the Full is on its way
	end
	local patch = payload.patch
	local changed: { Types.StateSection } = {}
	if patch.money ~= nil then
		current.money = patch.money
		table.insert(changed, "money" :: Types.StateSection)
	end
	if patch.company ~= nil then
		current.company = patch.company
		table.insert(changed, "company" :: Types.StateSection)
	end
	if patch.settings ~= nil then
		current.settings = patch.settings
		table.insert(changed, "settings" :: Types.StateSection)
	end
	if patch.contracts ~= nil then
		current.contracts = patch.contracts
		table.insert(changed, "contracts" :: Types.StateSection)
	end
	if patch.business ~= nil then
		current.business = patch.business
		table.insert(changed, "business" :: Types.StateSection)
	end
	StateController.Changed:Fire(current, changed)
end

function StateController.init()
	ClientNet.onStateSync(apply)
end

return StateController
