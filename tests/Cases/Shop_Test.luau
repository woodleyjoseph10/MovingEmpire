--!strict
-- Tests for ReplicatedStorage.Shared.Config.Shop and ServerScriptService.Server.Logic.Receipts.
-- Contract: every item gives something and stands in a real category, a Roblox product belongs to one item only, items
-- without a product are never matched, and a purchase number is remembered so it can't be paid twice.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Business = require(ReplicatedStorage.Shared.Logic.Business)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local Receipts = require(ServerScriptService.Server.Logic.Receipts)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("items are complete and unique", function()
		local categories: { [string]: boolean } = {}
		for _, category in Shop.CATEGORIES do
			categories[category.id] = true
		end
		local ids: { [string]: boolean } = {}
		-- Passes and products are numbered apart, so the same number may come up in both.
		local products: { [string]: boolean } = {}
		for _, product in Shop.PRODUCTS do
			expect.falsy(ids[product.id])
			ids[product.id] = true
			if product.productId ~= 0 then
				local number = `{product.grant.pass ~= nil} {product.productId}`
				expect.falsy(products[number])
				products[number] = true
			end
			expect.truthy(categories[product.category])
			expect.truthy(product.plannedPrice > 0)
			expect.truthy(#product.details > 0)
			local goods = product.grant
			local amount = (goods.money or 0) + (goods.boostMinutes or 0) + (goods.tows or 0)
			expect.truthy(amount > 0 or Looks.get(goods.look) ~= nil or goods.pass == product.id)
		end
	end)

	-- A look on sale must have its pictures; before that it only shows in Studio.
	t.test("looks are complete", function()
		for _, look in Looks.LIST do
			local product = Shop.get(look.id)
			if look.pass then
				local pass = Shop.get(look.pass)
				expect.truthy(pass ~= nil and pass.grant.pass == look.pass)
				-- A pass goes on sale only with all its pictures.
				if pass and pass.productId ~= 0 then
					expect.truthy(look.sheet ~= "" and look.shirt ~= "" and look.pants ~= "")
				end
			end
			if look.plannedPrice == 0 then
				expect.equal(product, nil)
			else
				expect.truthy(product ~= nil and product.grant.look == look.id)
			end
			if look.slot == "Logo" then
				expect.truthy(Icons.LIST[look.logo or ""] ~= nil)
			end
			expect.truthy(Looks.isSlot(look.slot))
			expect.falsy(Looks.isSlot(look.id))
			if look.productId ~= 0 then
				expect.truthy(look.sheet ~= "" and look.shirt ~= "" and look.pants ~= "")
			end
		end
	end)

	t.test("free looks are everybody's", function()
		expect.truthy(Looks.owns({}, "SignRed"))
		expect.falsy(Looks.owns({}, "SignGold"))
		expect.truthy(Looks.owns({ SignGold = true }, "SignGold"))
		expect.falsy(Looks.owns({ Nothing = true }, "Nothing"))
		expect.falsy(Looks.owns({}, nil))
	end)

	t.test("a pass gives its looks and takes them away again", function()
		expect.falsy(Looks.owns({}, "SignVip"))
		local bought = { SignGold = true }
		local owned = Looks.allOwned(bought, { VIP = true, Fleet = false }, 1)
		expect.truthy(Looks.owns(owned, "SignVip") and Looks.owns(owned, "SignGold"))
		expect.falsy(Looks.owns(owned, "PaintRuby"))
		expect.deepEqual(bought, { SignGold = true })

		local worn = { Sign = "SignVip", Paint = "PaintRuby", Hat = "Beanie", Logo = "LogoTruck" }
		Looks.takeOff(worn, "VIP")
		expect.deepEqual(worn, { Paint = "PaintRuby", Hat = "Beanie", Logo = "LogoTruck" })
	end)

	t.test("levels give looks that are never sold", function()
		local count = 0
		for _, look in Looks.LIST do
			local level = look.level
			if level then
				count += 1
				expect.equal(look.plannedPrice, 0)
				expect.equal(look.pass, nil)
				expect.equal(Shop.get(look.id), nil)
				expect.falsy(Looks.owns({}, look.id))
				expect.falsy(Looks.owns(Looks.allOwned({}, {}, level - 1), look.id))
				expect.truthy(Looks.owns(Looks.allOwned({}, {}, level), look.id))
				expect.truthy(table.find(Business.unlocksAt(level), `{look.displayName} look`) ~= nil)
			end
		end
		expect.equal(count, 3)

		-- On by itself, but never over something the player chose, and only when its level is new.
		local worn: { [string]: string } = { Effect = "EffectMoney" }
		Looks.putOnEarned(worn, 4, 10)
		expect.deepEqual(worn, { Effect = "EffectMoney", Plate = "PlateRoad" })
		worn = {}
		Looks.putOnEarned(worn, 5, 9)
		expect.deepEqual(worn, {})
	end)

	t.test("a whole pass goes on at once", function()
		for _, product in Shop.PRODUCTS do
			if product.grant.pass then
				-- WearLook takes either kind of id.
				expect.falsy(Looks.isSlot(product.id) or Looks.get(product.id) ~= nil)
				local worn: { [string]: string } = {}
				expect.falsy(Looks.isOn(worn, product.id))
				Looks.putOn(worn, product.id)
				expect.truthy(Looks.isOn(worn, product.id))
			end
		end
		local worn = { Hat = "Beanie", Tools = "ToolsChrome", Plate = "PlateGold" }
		Looks.putOn(worn, "Pro")
		expect.equal(worn.Hat, "Beanie")
		expect.equal(worn.Tools, "ToolsChrome")
		expect.equal(worn.Plate, "PlateGold")
		expect.truthy(worn.Uniform ~= nil and worn.Title ~= nil and worn.Effect ~= nil)
	end)

	t.test("every pass has looks", function()
		for _, product in Shop.PRODUCTS do
			if product.grant.pass then
				local count = 0
				for _, look in Looks.LIST do
					count += if look.pass == product.id then 1 else 0
				end
				expect.truthy(count >= 6)
			end
		end
	end)

	-- 0 means "not created on Roblox yet"; a receipt can never match it.
	t.test("no product for id 0", function()
		expect.equal(Shop.byProductId(0), nil)
	end)

	t.test("bigger packs give more for each Robux", function()
		local last = 0
		for _, product in Shop.PRODUCTS do
			local money = product.grant.money
			if money then
				local value = money / product.plannedPrice
				expect.truthy(value > last)
				last = value
			end
		end
	end)

	t.test("receipts are remembered, the oldest forgotten", function()
		local list: { string } = {}
		expect.falsy(Receipts.has(list, "p1"))
		for index = 1, Receipts.KEEP + 1 do
			Receipts.add(list, `p{index}`)
		end
		expect.equal(#list, Receipts.KEEP)
		expect.falsy(Receipts.has(list, "p1"))
		expect.truthy(Receipts.has(list, `p{Receipts.KEEP + 1}`))
	end)
end
