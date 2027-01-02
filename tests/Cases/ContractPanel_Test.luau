--!strict
-- Tests for the job board's pure helpers (StarterPlayerScripts.Client.UI.ContractPanel).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local SpecialOrder = require(ReplicatedStorage.Shared.Logic.SpecialOrder)
local Types = require(ReplicatedStorage.Shared.Types)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local ContractPanel = require(StarterPlayer.StarterPlayerScripts.Client.UI.ContractPanel)

	-- Difficulty counts pay weight (box 1, sofa 3): up to 3, 11, 20, then more; fragile adds one.
	t.test("difficulty grows with cargo and fragile items", function()
		expect.equal(ContractPanel.difficulty("StarterMove"), 1)
		expect.equal(ContractPanel.difficulty("NeighborhoodMove"), 2)
		expect.equal(ContractPanel.difficulty("FamilyMove"), 3)
		expect.equal(ContractPanel.difficulty("OfficeMove"), 4)
		-- Weight 28 (4 stars) plus fragile, capped at 5.
		expect.equal(ContractPanel.difficulty("EstateMove"), 5)
		expect.equal(ContractPanel.difficulty("NoSuchJob"), 1)
	end)

	t.test("cargo text lists each item kind", function()
		expect.equal(ContractPanel.cargoText("StarterMove"), "📦 ×3")
		expect.equal(ContractPanel.cargoText("NeighborhoodMove"), "🛋️ ×1  💺 ×1  📦 ×4")
		expect.equal(
			ContractPanel.cargoText("ShopRelocation"),
			"🖥️ ×1  📚 ×1  🗂️ ×1  🗄️ ×4  📦 ×2"
		)
	end)

	t.test("the board says when new jobs come", function()
		expect.equal(ContractPanel.comingText(0, 0), "")
		expect.equal(ContractPanel.comingText(1, 185), "🕒 A new job comes in 3:05")
		expect.equal(ContractPanel.comingText(2, -1), "🕒 2 new jobs are on the way, the next in 0:00")
	end)

	t.test("the next job is the first one that can be taken", function()
		local function offer(id: string, locked: string?, available: boolean): Types.ContractOfferView
			return {
				id = id,
				templateId = "BoxRun",
				version = 1,
				title = "",
				description = "",
				tier = "Residential",
				districtName = "",
				basePay = 0,
				payPerStud = 0,
				xp = 0,
				total = 0,
				requiredLevel = 1,
				locked = locked,
				available = available,
			}
		end
		local busy, small = offer("busy", nil, false), offer("small", "Needs a van", true)
		local first = ContractPanel.firstOpen({ busy, small, offer("open", nil, true), offer("later", nil, true) })
		expect.equal(first and first.id, "open")
		expect.equal(ContractPanel.firstOpen({ busy, small }), nil)
	end)

	local function job(state: Types.ContractState, wages: number): Types.ContractView
		return {
			id = "c",
			title = "Neighborhood Move",
			templateId = "NeighborhoodMove",
			state = state,
			payout = 1299,
			advance = 0,
			tip = 0,
			xp = 80,
			grossPay = 1299,
			bonusPay = 0,
			wages = wages,
			stars = 4,
			mustLoad = false,
			total = 5,
			collected = 3,
			loaded = 2,
			delivered = 1,
			carrying = false,
			cargo = {
				{ furnitureId = "Sofa", total = 1, loaded = 0, delivered = 1 },
				{ furnitureId = "CardboardBox", total = 4, loaded = 2, delivered = 0 },
			},
			cargoUsed = 0.5,
			propertyName = "A",
			propertyPosition = Vector3.zero,
			destinationName = "B",
			destinationPosition = Vector3.zero,
			truckId = "t",
		}
	end

	t.test("checklist counts loads, then deliveries, and ticks finished items", function()
		expect.equal(ContractPanel.checklistText(job("Loading", 0)), "🛋️\u{A0}✅    📦\u{A0}2/4")
		expect.equal(ContractPanel.checklistText(job("Unloading", 0)), "🛋️\u{A0}✅    📦\u{A0}0/4")
	end)

	t.test("reward text mentions wages only when there are some", function()
		expect.equal(ContractPanel.rewardText(job("Loading", 0)), "$1,299 · 80 XP\n★★★★☆")
		expect.equal(ContractPanel.rewardText(job("Loading", 21)), "$1,299 · 80 XP (after $21 wages)\n★★★★☆")
	end)

	t.test("a special order says what is left", function()
		local rush = SpecialOrder.new("Rush", 200)
		expect.equal((ContractPanel.specialText(rush, 0)), "Rush order: 3:20 from the first item")
		rush.endsAt = 300
		expect.equal((ContractPanel.specialText(rush, 290)), "Rush order: 0:10 left")
		local fragile = SpecialOrder.new("Fragile", 0)
		SpecialOrder.hit(fragile)
		expect.equal((ContractPanel.specialText(fragile, 0)), "Fragile load ♥♥♡")
		fragile.missed = true
		local _, open = ContractPanel.specialText(fragile, 0)
		expect.falsy(open)
	end)

	t.test("a rush order that was made says how it compares", function()
		expect.equal(ContractPanel.recordText({ left = 33 }), "0:33 left. Your first record!")
		expect.equal(ContractPanel.recordText({ left = 48, best = 33 }), "0:48 left. New record!")
		expect.equal(ContractPanel.recordText({ left = 20, best = 48 }), "0:20 left. Your record: 0:48")
		expect.equal(ContractPanel.recordText({ left = 48, best = 48 }), "0:48 left. Your record: 0:48")
	end)

	t.test("stars always show five", function()
		expect.equal(ContractPanel.stars(2), "★★☆☆☆")
	end)
end
