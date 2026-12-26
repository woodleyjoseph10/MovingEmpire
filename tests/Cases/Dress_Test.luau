--!strict
-- Tests for ReplicatedStorage.Shared.Util.Dress.
-- Contract: a look can be put on, changed and taken off again, and afterwards the person or truck is as it was.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dress = require(ReplicatedStorage.Shared.Util.Dress)
local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

local function part(name: string, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Parent = parent
	return made
end

return function(t: RunUnitTest.TestContext)
	local expect = t.expect

	t.test("a uniform goes on and off", function()
		local person = Instance.new("Model")
		local own = Instance.new("Shirt")
		own.Parent = person
		local jacket = Instance.new("Accessory")
		jacket.AccessoryType = Enum.AccessoryType.Jacket
		jacket.Parent = person
		local handle = part("Handle", jacket)
		handle.Transparency = 0.25

		Dress.wear(person, { Uniform = "UniformRoyal" })
		Dress.wear(person, { Uniform = "UniformSafety" }) -- a second one replaces the first
		expect.equal(#person:QueryDescendants("> Shirt"), 1)
		expect.falsy(own.Parent == person)
		expect.equal(handle.Transparency, 1)

		Dress.wear(person, {})
		expect.equal(#person:QueryDescendants("> Shirt"), 1)
		expect.equal(#person:QueryDescendants("> Pants"), 0)
		expect.equal(own.Parent, person)
		expect.equal(handle.Transparency, 0.25)
		person:Destroy()
	end)

	-- Without its mesh a hat must not hide the cap that is there.
	t.test("a missing hat hides nothing", function()
		local person = Instance.new("Model")
		part("Head", person)
		local cap = part("Cap", person)
		Dress.wear(person, { Hat = "NoSuchHat" })
		expect.equal(cap.Transparency, 0)
		person:Destroy()
	end)

	-- Hair would cover a hat that fits a bare head.
	t.test("hats are bigger over hair", function()
		local models = ReplicatedStorage:FindFirstChild("LookModels")
		if models == nil or models:FindFirstChild("ME_Beanie") == nil then
			return -- only in a place with the asset library
		end
		local person = Instance.new("Model")
		part("Head", person)
		Dress.wear(person, { Hat = "Beanie" })
		local bare = (person:FindFirstChild("LookHat") :: BasePart).Size.X
		local hair = Instance.new("Accessory")
		hair.AccessoryType = Enum.AccessoryType.Hair
		hair.Parent = person
		Dress.wear(person, { Hat = "Beanie" })
		expect.truthy((person:FindFirstChild("LookHat") :: BasePart).Size.X > bare * 1.2)
		person:Destroy()
	end)

	t.test("only a tool look changes a tool", function()
		local tool = Instance.new("MeshPart")
		tool.Color = Color3.new(1, 0, 0)
		Dress.tool(tool, nil)
		Dress.tool(tool, "PaintGold")
		expect.equal(tool.Color, Color3.new(1, 0, 0))
		Dress.tool(tool, "ToolsGold")
		expect.falsy(tool.Color == Color3.new(1, 0, 0))
		tool:Destroy()
	end)

	t.test("plates show only when something is worn", function()
		local spot = Instance.new("Frame")
		expect.equal(Dress.plate(spot, "Alex", {}), nil)
		expect.truthy(Dress.plate(spot, "Alex", { Title = "TitleBoxBoss" }) ~= nil)
		spot:Destroy()
	end)
end
