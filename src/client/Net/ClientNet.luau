--!strict
-- Client side of the network boundary: typed wrappers around the remotes the server created.
-- The client never creates remotes and never sends anything the server does not re-validate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Types = require(ReplicatedStorage.Shared.Types)

local WAIT_SECONDS = 30

local ClientNet = {}

local folder: Instance? = nil

local function getFolder(): Instance
	if folder == nil then
		local found = ReplicatedStorage:WaitForChild(Net.FOLDER_NAME, WAIT_SECONDS)
		assert(found, `[ClientNet] ReplicatedStorage.{Net.FOLDER_NAME} did not appear`)
		folder = found
	end
	return folder :: Instance
end

local function getEvent(name: Net.RemoteName): RemoteEvent
	local remote = getFolder():WaitForChild(name, WAIT_SECONDS)
	assert(remote and remote:IsA("RemoteEvent"), `[ClientNet] RemoteEvent '{name}' missing`)
	return remote
end

function ClientNet.firePlayerAction(args: Types.PlayerActionArgs)
	getEvent(Net.Names.PlayerAction):FireServer(args)
end

function ClientNet.fireContractAction(args: Types.ContractActionArgs)
	getEvent(Net.Names.ContractAction):FireServer(args)
end

function ClientNet.fireCompanyAction(args: Types.CompanyActionArgs)
	getEvent(Net.Names.CompanyAction):FireServer(args)
end

function ClientNet.fireFurnitureAction(args: Types.FurnitureActionArgs)
	getEvent(Net.Names.FurnitureAction):FireServer(args)
end

-- Statistics only (ShopStatsSystem).
function ClientNet.fireShopReport(args: Types.ShopReportArgs)
	getEvent(Net.Names.ShopReport):FireServer(args)
end

-- Statistics only (AnalyticsSystem).
function ClientNet.fireLoadReport(args: Types.LoadReportArgs)
	getEvent(Net.Names.LoadReport):FireServer(args)
end

function ClientNet.onStateSync(handler: (payload: Types.StateSyncPayload) -> ()): RBXScriptConnection
	return getEvent(Net.Names.StateSync).OnClientEvent:Connect(function(payload: unknown)
		handler(payload :: Types.StateSyncPayload)
	end)
end

function ClientNet.onNotify(handler: (payload: Types.NotifyPayload) -> ()): RBXScriptConnection
	return getEvent(Net.Names.Notify).OnClientEvent:Connect(function(payload: unknown)
		handler(payload :: Types.NotifyPayload)
	end)
end

return ClientNet
