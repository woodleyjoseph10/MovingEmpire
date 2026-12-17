--!strict
-- Contract templates. M1 has a single starter contract.

export type ContractItem = {
	furnitureId: string,
	count: number,
}

export type ContractTemplate = {
	id: string,
	title: string,
	items: { ContractItem },
	basePay: number,
	payPerItem: number,
	xp: number,
}

local STARTER: ContractTemplate = {
	id = "StarterMove",
	title = "Starter Move",
	items = { { furnitureId = "CardboardBox", count = 3 } },
	basePay = 150,
	payPerItem = 50,
	xp = 25,
}

local Contracts = {
	STARTER = STARTER,
	-- Seconds the completed delivery stays visible before the job is cleaned up.
	COMPLETION_CLEANUP_SECONDS = 6,
}

function Contracts.get(id: string): ContractTemplate?
	if id == STARTER.id then
		return STARTER
	end
	return nil
end

return Contracts
