--!strict
-- Puts the hands of whoever carries something where Shared.Logic.Handling says, on this client: two arms that reach for
-- the item and an upper body that leans, over the walking animation. The item moves (MotionController), the hands follow.

local TweenService = game:GetService("TweenService")

local Handling = require(script.Parent.Parent.Logic.Handling)

local CarryPose = {}

-- Seconds in which the arms get there.
local REACH_SECONDS = 0.12
-- Picking up: bent over it this many degrees more, then up within these seconds.
local BEND, RISE = 32, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
-- Elbows point here from the middle of the body: down, and a little out and back.
local ELBOW = Vector3.new(1.7, -2.5, 1.2)

local function control(
	humanoid: Humanoid,
	name: string,
	part: BasePart,
	from: BasePart,
	kind: Enum.IKControlType
): IKControl
	local ik = Instance.new("IKControl")
	ik.Name = name
	ik.Type = kind
	ik.EndEffector, ik.ChainRoot = part, from
	ik.SmoothTime = REACH_SECONDS
	-- The arms after the body that carries them.
	ik.Priority = if kind == Enum.IKControlType.Transform then 2 else 1
	ik.Parent = humanoid
	return ik
end

local function target(part: BasePart, name: string, cframe: CFrame): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = cframe
	attachment.Parent = part
	return attachment
end

-- Poses `character` for `item` (the part it hangs on). Returns what ends it; nothing happens on a rig without R15 arms.
function CarryPose.start(character: Instance, item: BasePart, hold: Handling.Hold): () -> ()
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local made: { Instance } = {}
	if not (humanoid and root and root:IsA("BasePart")) then
		return function() end
	end
	local torso = character:FindFirstChild("UpperTorso")
	if torso and torso:IsA("BasePart") then
		local lean = target(root, "CarryLean", CFrame.Angles(-math.rad(hold.lean + BEND), 0, 0))
		local ik = control(humanoid, "CarryBody", torso, torso, Enum.IKControlType.Rotation)
		ik.Target = lean
		TweenService:Create(lean, RISE, { CFrame = CFrame.Angles(-math.rad(hold.lean), 0, 0) }):Play()
		table.insert(made, lean)
		table.insert(made, ik)
	end
	for side, palm in { Left = hold.left, Right = hold.right } :: { [string]: CFrame } do
		local hand, arm = character:FindFirstChild(`{side}Hand`), character:FindFirstChild(`{side}UpperArm`)
		if hand and hand:IsA("BasePart") and arm and arm:IsA("BasePart") then
			-- The palm on the item, not the middle of the hand in it.
			local thick = hand.Size.X / 2 * (if side == "Left" then -1 else 1)
			local place = target(item, `{side}Palm`, palm * CFrame.new(thick, 0, 0))
			local ik = control(humanoid, `Carry{side}`, hand, arm, Enum.IKControlType.Transform)
			local elbow = target(root, `{side}Elbow`, CFrame.new(ELBOW * Vector3.new(math.sign(thick), 1, 1)))
			ik.Target, ik.Pole = place, elbow
			table.insert(made, elbow)
			table.insert(made, place)
			table.insert(made, ik)
		end
	end
	return function()
		for _, instance in made do
			instance:Destroy()
		end
	end
end

return CarryPose
