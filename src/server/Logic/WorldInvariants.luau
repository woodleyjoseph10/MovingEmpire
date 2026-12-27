--!strict
-- Pure consistency checks over a snapshot of the server's job state: contracts, house holds,
-- trucks, cargo slots and items. Used by the Studio-only probe (Debug/WorldProbe) during
-- multiplayer tests; it never changes anything. Each violation is one readable line.

local WorldInvariants = {}

export type ContractFact = {
	id: string,
	ownerUserId: number,
	state: string,
	house: string,
	truckId: string,
	total: number,
	paid: boolean,
}

export type TruckFact = {
	id: string,
	ownerUserId: number,
	-- nil between jobs
	contractId: string?,
	-- load position -> item id
	slots: { [number]: string },
	driverUserId: number?,
}

export type ItemFact = {
	id: string,
	ownerUserId: number,
	contractId: string,
	state: string,
	holderUserId: number?,
	-- Carried by a crew member instead of a player.
	crew: boolean?,
}

export type HouseFact = {
	name: string,
	contractId: string?,
	ownerUserId: number?,
}

export type Facts = {
	-- UserIds of players in the server.
	players: { number },
	contracts: { ContractFact },
	trucks: { TruckFact },
	items: { ItemFact },
	houses: { HouseFact },
	-- Ids read from the Workspace folders (TruckId / ItemId attributes), to catch instances
	-- the systems no longer track.
	workspaceTruckIds: { string },
	workspaceItemIds: { string },
}

local function short(id: string): string
	return string.sub(id, 1, 8)
end

local function countIds(ids: { string }): { [string]: number }
	local counts: { [string]: number } = {}
	for _, id in ids do
		counts[id] = (counts[id] or 0) + 1
	end
	return counts
end

function WorldInvariants.check(facts: Facts): { string }
	local violations: { string } = {}
	local function fail(text: string)
		table.insert(violations, text)
	end

	local present: { [number]: boolean } = {}
	for _, userId in facts.players do
		present[userId] = true
	end

	local contracts: { [string]: ContractFact } = {}
	local contractsPerOwner: { [number]: number } = {}
	for _, contract in facts.contracts do
		if contracts[contract.id] then
			fail(`contract {short(contract.id)} listed twice`)
		end
		contracts[contract.id] = contract
		contractsPerOwner[contract.ownerUserId] = (contractsPerOwner[contract.ownerUserId] or 0) + 1
		if not present[contract.ownerUserId] then
			fail(`contract {short(contract.id)} belongs to {contract.ownerUserId}, who is not in the server`)
		end
		if contract.state == "Completed" and not contract.paid then
			fail(`contract {short(contract.id)} is Completed but not marked paid`)
		end
	end
	for userId, count in contractsPerOwner do
		if count > 1 then
			fail(`player {userId} has {count} active contracts`)
		end
	end

	-- Houses: each held house points at a live contract of the same owner, and each contract
	-- holds exactly its own house.
	local heldBy: { [string]: string } = {}
	for _, house in facts.houses do
		local contractId = house.contractId
		if contractId then
			local contract = contracts[contractId]
			if contract == nil then
				fail(`{house.name} is held by contract {short(contractId)}, which is not active`)
			else
				if contract.ownerUserId ~= house.ownerUserId then
					fail(
						`{house.name} owner {house.ownerUserId} differs from its contract's owner {contract.ownerUserId}`
					)
				end
				if contract.house ~= house.name then
					fail(`{house.name} is held by contract {short(contractId)}, which belongs to {contract.house}`)
				end
			end
			if heldBy[contractId] then
				fail(`contract {short(contractId)} holds both {heldBy[contractId]} and {house.name}`)
			end
			heldBy[contractId] = house.name
		end
	end
	for id, contract in contracts do
		if heldBy[id] ~= contract.house then
			fail(`contract {short(id)} does not hold its house {contract.house}`)
		end
	end

	-- Trucks: one per player in the server, working on at most one contract of its owner.
	local trucks: { [string]: TruckFact } = {}
	local truckOfOwner: { [number]: string } = {}
	for _, truck in facts.trucks do
		trucks[truck.id] = truck
		local contractId = truck.contractId
		local contract = if contractId then contracts[contractId] else nil
		if contractId == nil then
			if next(truck.slots) ~= nil then
				fail(`truck {short(truck.id)} has no contract but is loaded`)
			end
		elseif contract == nil then
			fail(`truck {short(truck.id)} belongs to contract {short(contractId)}, which is not active`)
		else
			if contract.truckId ~= truck.id then
				fail(`truck {short(truck.id)} is not the truck of contract {short(contractId)}`)
			end
			if contract.ownerUserId ~= truck.ownerUserId then
				fail(`truck {short(truck.id)} owner {truck.ownerUserId} differs from its contract's owner`)
			end
		end
		if truckOfOwner[truck.ownerUserId] then
			fail(`player {truck.ownerUserId} has more than one truck`)
		end
		truckOfOwner[truck.ownerUserId] = truck.id
		if not present[truck.ownerUserId] then
			fail(`truck {short(truck.id)} belongs to {truck.ownerUserId}, who is not in the server`)
		end
		if truck.driverUserId ~= nil and truck.driverUserId ~= truck.ownerUserId then
			fail(`truck {short(truck.id)} is driven by {truck.driverUserId}, not its owner {truck.ownerUserId}`)
		end
	end
	for id, contract in contracts do
		local truck = trucks[contract.truckId]
		if truck == nil or truck.contractId ~= id then
			fail(`contract {short(id)} has no truck`)
		end
	end

	-- Items: unique, owned like their contract, carried only by their owner.
	local items: { [string]: ItemFact } = {}
	local itemsPerContract: { [string]: number } = {}
	for _, item in facts.items do
		if items[item.id] then
			fail(`item {short(item.id)} listed twice`)
		end
		items[item.id] = item
		itemsPerContract[item.contractId] = (itemsPerContract[item.contractId] or 0) + 1
		local contract = contracts[item.contractId]
		if contract == nil then
			fail(`item {short(item.id)} belongs to contract {short(item.contractId)}, which is not active`)
		elseif contract.ownerUserId ~= item.ownerUserId then
			fail(`item {short(item.id)} owner {item.ownerUserId} differs from its contract's owner`)
		end
		if item.state == "Carried" then
			if item.crew then
				if item.holderUserId ~= nil then
					fail(`item {short(item.id)} is carried by the crew and by {item.holderUserId}`)
				end
			elseif item.holderUserId ~= item.ownerUserId then
				fail(`item {short(item.id)} is carried by {item.holderUserId}, not its owner {item.ownerUserId}`)
			end
		elseif item.holderUserId ~= nil then
			fail(`item {short(item.id)} is {item.state} but held by {item.holderUserId}`)
		end
	end
	for id, contract in contracts do
		local count = itemsPerContract[id] or 0
		if count ~= contract.total then
			fail(`contract {short(id)} has {count} items, expected {contract.total}`)
		end
	end

	-- Cargo: every slot holds a Loaded item of the same contract, and every Loaded item is in
	-- exactly one slot of its own contract's truck.
	local slotsOfItem: { [string]: number } = {}
	for _, truck in facts.trucks do
		for slot, itemId in truck.slots do
			slotsOfItem[itemId] = (slotsOfItem[itemId] or 0) + 1
			local item = items[itemId]
			if item == nil then
				fail(`truck {short(truck.id)} slot {slot} holds unknown item {short(itemId)}`)
			else
				if item.state ~= "Loaded" then
					fail(`truck {short(truck.id)} slot {slot} holds item {short(itemId)} in state {item.state}`)
				end
				if item.contractId ~= truck.contractId then
					fail(`truck {short(truck.id)} slot {slot} holds item {short(itemId)} of another contract`)
				end
			end
		end
	end
	for id, item in items do
		local slots = slotsOfItem[id] or 0
		if item.state == "Loaded" and slots ~= 1 then
			fail(`item {short(id)} is Loaded but sits in {slots} slots`)
		end
	end

	-- Workspace: no untracked or duplicated instances.
	for id, count in countIds(facts.workspaceTruckIds) do
		if count > 1 then
			fail(`{count} truck models share id {short(id)}`)
		end
		if trucks[id] == nil then
			fail(`orphaned truck model {short(id)} in Workspace`)
		end
	end
	for id, count in countIds(facts.workspaceItemIds) do
		if count > 1 then
			fail(`{count} item models share id {short(id)}`)
		end
		if items[id] == nil then
			fail(`orphaned item model {short(id)} in Workspace`)
		end
	end
	local seenTrucks = countIds(facts.workspaceTruckIds)
	for id in trucks do
		if seenTrucks[id] == nil then
			fail(`truck {short(id)} has no model in Workspace`)
		end
	end
	local seenItems = countIds(facts.workspaceItemIds)
	for id in items do
		if seenItems[id] == nil then
			fail(`item {short(id)} has no model in Workspace`)
		end
	end

	table.sort(violations)
	return violations
end

return WorldInvariants
