--!strict
-- Tests for Server.Logic.JobBoard and the versions of each job type (Shared.Config.Contracts).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Business = require(ReplicatedStorage.Shared.Logic.Business)
local CargoLayout = require(ReplicatedStorage.Shared.Logic.CargoLayout)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local Contracts = require(ReplicatedStorage.Shared.Config.Contracts)
local Furniture = require(ReplicatedStorage.Shared.Config.Furniture)
local JobBoard = require(ServerScriptService.Server.Logic.JobBoard)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("a finished job leaves the board and a new one with a new name follows", function()
		local board = JobBoard.new({})
		local first = board[1]
		expect.equal(first.template.title, Contracts.STARTER.title)
		local oldId, oldTitle = first.id, first.template.title
		JobBoard.finish(board, oldId, 100)
		expect.equal(first.readyAt, 100)
		expect.falsy(JobBoard.restock(board, 99))
		expect.equal(first.readyAt, 100)
		expect.truthy(JobBoard.restock(board, 100))
		expect.equal(first.readyAt, nil)
		expect.truthy(first.id ~= oldId and first.template.title ~= oldTitle)
		expect.equal(first.template.id, Contracts.STARTER.id)
		expect.equal(board[2].template.title, Contracts.list()[2].title)
	end)

	t.test("only a new job pays for loading again", function()
		local board = JobBoard.new({})
		local first = board[1]
		expect.equal(first.advance, 0)
		first.advance = 60
		JobBoard.restock(board, 1e9) -- abandoned: it keeps its place
		expect.equal(first.advance, 60)
		JobBoard.finish(board, first.id, 0)
		JobBoard.restock(board, 0)
		expect.equal(first.advance, 0)
	end)

	t.test("special orders come one at a time and take turns", function()
		local board = JobBoard.new({})
		local specials: JobBoard.Specials = { nextAt = 100, last = nil }
		local function small(template: Contracts.ContractTemplate): boolean
			return template.requiredLevel == 1
		end
		local function tagged(): { JobBoard.Offer }
			local found = {}
			for _, offer in board do
				if offer.special then
					table.insert(found, offer)
				end
			end
			return found
		end
		expect.falsy(JobBoard.tag(board, specials, 99, small))
		-- Nothing the player can do: it waits.
		expect.falsy(JobBoard.tag(board, specials, 100, function()
			return false
		end))
		expect.equal(specials.nextAt, 100)
		expect.truthy(JobBoard.tag(board, specials, 100, small))
		local first = tagged()
		expect.equal(#first, 1)
		expect.truthy(small(first[1].template))
		local kind = first[1].special
		-- No second one while this one is open.
		expect.falsy(JobBoard.tag(board, specials, 1e9, small))
		first[1].special = nil
		specials.nextAt = 200
		expect.truthy(JobBoard.tag(board, specials, 200, small))
		local second = tagged()
		expect.equal(#second, 1)
		expect.truthy(second[1].special ~= kind)
		-- A new job in the same place is an ordinary one.
		JobBoard.finish(board, second[1].id, 0)
		JobBoard.restock(board, 0)
		expect.equal(#tagged(), 0)
	end)

	t.test("every version comes by before one returns", function()
		local board = JobBoard.new({})
		local seen: { [string]: boolean } = {}
		for _ = 1, Contracts.versionCount(Contracts.STARTER.id) do
			expect.falsy(seen[board[1].template.title])
			seen[board[1].template.title] = true
			JobBoard.finish(board, board[1].id, 0)
			JobBoard.restock(board, 0)
		end
		expect.equal(board[1].template.title, Contracts.STARTER.title)
	end)

	t.test("a player always has a job they can do", function()
		local board = JobBoard.new({})
		local function canTake(template: Contracts.ContractTemplate): boolean
			return template.requiredLevel == 1
		end
		JobBoard.finish(board, board[1].id, 300)
		JobBoard.finish(board, board[2].id, 200)
		-- The third small job is still there.
		expect.falsy(JobBoard.restock(board, 0, canTake))
		JobBoard.finish(board, board[3].id, 400)
		expect.truthy(JobBoard.restock(board, 0, canTake))
		expect.equal(board[1].readyAt, 300)
		expect.equal(board[2].readyAt, nil)
		expect.equal(board[3].readyAt, 400)
	end)

	-- A version is a different load for the same trucks, sites and about the same pay.
	t.test("versions are fair swaps", function()
		local titles: { [string]: boolean } = {}
		for _, template in Contracts.list() do
			expect.truthy(Contracts.versionCount(template.id) >= 5)
			for number = 1, Contracts.versionCount(template.id) do
				local version = Contracts.version(template.id, number)
				assert(version, template.id)
				assert(not titles[version.title], `{version.title} is used twice`)
				titles[version.title] = true
				expect.equal(version.id, template.id)
				local boxes = 0
				for _, item in version.items do
					local definition = Furniture.get(item.furnitureId)
					assert(definition, item.furnitureId)
					boxes += if definition.size == "Small" then item.count else 0
				end
				assert(boxes <= 5 * Contracts.MAX_STACK, `{version.title}: too many boxes`)
				local share = ContractLogic.payout(version) / ContractLogic.payout(template)
				assert(share > 0.88 and share < 1.13, `{version.title} pays {share} of {template.title}`)
				for _, vehicle in Vehicles.list() do
					local cargo = Business.truckCargo(vehicle.id, 0)
					assert(cargo, vehicle.id)
					assert(
						CargoLayout.fits(cargo, Business.contractItems(version))
							== CargoLayout.fits(cargo, Business.contractItems(template)),
						`{version.title} and {template.title} differ in the {vehicle.id}`
					)
				end
			end
		end
	end)
end
