--!strict
-- The one list of remote names. Adding a remote: add its name here, its definition in
-- Net/init.luau, a parser in Net/Schemas.luau (client -> server only), and typed wrappers in
-- ServerNet / ClientNet.

export type ClientToServerEvent =
	"PlayerAction"
	| "ContractAction"
	| "FurnitureAction"
	| "CompanyAction"
	| "ShopReport"
	| "LoadReport"
export type ServerToClientEvent = "StateSync" | "Notify"
export type RemoteName = ClientToServerEvent | ServerToClientEvent

local RemoteNames = {
	PlayerAction = "PlayerAction" :: "PlayerAction",
	ContractAction = "ContractAction" :: "ContractAction",
	FurnitureAction = "FurnitureAction" :: "FurnitureAction",
	CompanyAction = "CompanyAction" :: "CompanyAction",
	ShopReport = "ShopReport" :: "ShopReport",
	LoadReport = "LoadReport" :: "LoadReport",
	StateSync = "StateSync" :: "StateSync",
	Notify = "Notify" :: "Notify",
}

return RemoteNames
