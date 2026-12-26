--!strict
-- Tests for ReplicatedStorage.Shared.Util.Brand.
-- Contract: signs, gates and trucks show the chosen company looks, and only those: changing one leaves nothing behind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Brand = require(ReplicatedStorage.Shared.Util.Brand)
local Looks = require(ReplicatedStorage.Shared.Config.Looks)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("a sign is written anew", function()
		local sign = Instance.new("Part")
		local gui = Instance.new("SurfaceGui")
		gui.Parent = sign
		Brand.board(sign, "Acme", { Sign = "SignGold", Logo = "LogoTruck" })
		Brand.board(sign, "Acme Moving", {})
		expect.equal(#gui:GetChildren(), 1)
		expect.equal(#gui:QueryDescendants("ImageLabel"), 0)
		local label = gui:FindFirstChild("CompanyName", true)
		expect.truthy(label and label:IsA("TextLabel") and label.Text == "Acme Moving")
		sign:Destroy()
	end)

	t.test("a truck gets one logo panel and loses it again", function()
		local truck = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "Body"
		body:SetAttribute("Vehicle", Vehicles.STARTER_ID)
		body.Parent = truck
		Brand.trucks(truck, { Logo = "LogoTruck" })
		Brand.trucks(truck, { Logo = "LogoBoxes" })
		expect.equal(#body:GetChildren(), 1)
		local panel = body:FindFirstChild("LogoPanel")
		expect.truthy(panel and panel:IsA("BasePart") and panel.Massless and not panel.CanCollide)
		expect.equal(panel and #panel:QueryDescendants("ImageLabel"), 2)
		Brand.trucks(truck, {})
		expect.equal(#body:GetChildren(), 0)
		truck:Destroy()
	end)

	t.test("truck extras replace each other and stay off the logo", function()
		local truck = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "Body"
		body:SetAttribute("Vehicle", Vehicles.STARTER_ID)
		body.Parent = truck
		Brand.trucks(truck, { Extra = "RoofLights", Logo = "LogoTruck" })
		expect.truthy(#body:QueryDescendants("> #TruckExtra") > 1)
		Brand.trucks(truck, { Extra = "GlowBlue" })
		expect.equal(#body:GetChildren(), 1)
		local glow = body:FindFirstChild("TruckExtra")
		expect.truthy(glow and glow:IsA("BasePart") and glow.Massless and not glow.CanCollide and not glow.CanQuery)
		Brand.trucks(truck, {})
		expect.equal(#body:GetChildren(), 0)
		truck:Destroy()
	end)

	t.test("every truck with a body has a place for the logo", function()
		for _, definition in Vehicles.list() do
			expect.equal(definition.body ~= nil, definition.logo ~= nil)
		end
	end)

	t.test("gate lights use all their colours", function()
		local look = Looks.get("LightsParty")
		local model = Brand.gate(CFrame.identity, { Lights = "LightsParty" })
		local seen: { [string]: boolean } = {}
		local count = 0
		for _, bulb in model:GetChildren() do
			if bulb:IsA("BasePart") and not seen[bulb.Color:ToHex()] then
				seen[bulb.Color:ToHex()] = true
				count += 1
			end
		end
		expect.equal(count, look and look.bulbs and #look.bulbs)
		model:Destroy()
		expect.equal(#Brand.gate(CFrame.identity, {}):GetChildren(), 0)
	end)
end
