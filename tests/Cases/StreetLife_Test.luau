--!strict
-- Tests for the people who sit, chat and play (SpotController) and the dogs (DogController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local RunUnitTest = require(script.Parent.Parent.RunUnitTest)

return function(t: RunUnitTest.TestContext)
	local expect = t.expect
	local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
	local Dogs = require(Controllers.DogController)
	local Spots = require(Controllers.SpotController)
	local Pedestrians = require(ReplicatedStorage.Shared.Config.Pedestrians)

	t.test("every group fits the smallest limit, and people who talk look at each other", function()
		for _, choices in Pedestrians.SPOTS do
			for _, places in choices do
				expect.truthy(#places >= 1 and #places <= Pedestrians.SPOT_MAX_TOUCH)
				local talkers: { CFrame } = {}
				for _, place in places do
					if place.act == "Talk" or place.act == "SitTalk" then
						table.insert(talkers, Spots.frame(CFrame.new(40, 2, -7), place, 3.2, 1))
					end
				end
				expect.truthy(#talkers ~= 1)
				if #talkers == 2 then
					local a, b = talkers[1], talkers[2]
					expect.truthy(a.LookVector:Dot(b.Position - a.Position) > 0)
					expect.truthy(b.LookVector:Dot(a.Position - b.Position) > 0)
				end
			end
		end
	end)

	t.test("a spot turns with its piece and stands as high as its piece", function()
		local place: Pedestrians.Place = { x = 2, z = 0, height = 1, turn = 0, act = "Wait" }
		local frame = Spots.frame(CFrame.new(10, 5, 20) * CFrame.Angles(0, math.pi / 2, 0), place, 3, 1)
		expect.truthy((frame.Position - Vector3.new(10, 9, 18)).Magnitude < 0.001)
		expect.truthy((frame.LookVector - Vector3.new(-1, 0, 0)).Magnitude < 0.001)
	end)

	t.test("a head turns towards the other talker, but never too far", function()
		local facingNorth = CFrame.new(0, 3, 0)
		expect.truthy(math.abs(Spots.look(facingNorth, Vector3.new(0, 3, -4))) < 0.001)
		expect.truthy(Spots.look(facingNorth, Vector3.new(-1, 3, -4)) > 0.2)
		expect.equal(Spots.look(facingNorth, Vector3.new(4, 3, 1)), -0.87)
	end)

	t.test("a dog that stands keeps its legs still, and one that walks does not", function()
		local base = CFrame.new(3, 0.1, 4)
		local still, later = Dogs.frames(base, 0, 0, 0, 0), Dogs.frames(base, 1.2, 0, 0, 0)
		local walking = Dogs.frames(base, 1.2, 1, 0, 0)
		local moved = 0
		for index = 1, #still do
			expect.equal(still[index], later[index])
			if (walking[index].Position - still[index].Position).Magnitude > 0.1 then
				moved += 1
			end
		end
		expect.truthy(moved >= 4)
	end)
end
