--!strict
-- A world-space marker (always on top) with a label and distance readout, and the glowing pad to put things down on.

local Workspace = game:GetService("Workspace")

-- Studs across. Anywhere on the lot counts; the pad only shows a good place.
local PAD_SIZE = 14

export type Waypoint = {
	anchor: Part,
	label: TextLabel,
	distance: TextLabel,
	pad: Part,
}

local Waypoint = {}

function Waypoint.create(): Waypoint
	local anchor = Instance.new("Part")
	anchor.Name = "MovingEmpireWaypoint"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one

	local billboard = Instance.new("BillboardGui")
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(200, 70)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
	billboard.LightInfluence = 0
	billboard.Parent = anchor

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.new(1, 0, 0, 30)
	arrow.Position = UDim2.fromOffset(0, 40)
	arrow.BackgroundTransparency = 1
	arrow.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	arrow.TextSize = 30
	arrow.TextColor3 = Color3.fromRGB(255, 200, 60)
	arrow.TextStrokeTransparency = 0.2
	arrow.Text = "▼"
	arrow.Parent = billboard

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 22)
	label.BackgroundTransparency = 1
	label.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
	label.TextSize = 18
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.2
	label.Parent = billboard

	local distance = Instance.new("TextLabel")
	distance.Size = UDim2.new(1, 0, 0, 18)
	distance.Position = UDim2.fromOffset(0, 22)
	distance.BackgroundTransparency = 1
	distance.FontFace = Font.fromEnum(Enum.Font.BuilderSansBold)
	distance.TextSize = 15
	distance.TextColor3 = Color3.fromRGB(230, 230, 230)
	distance.TextStrokeTransparency = 0.3
	distance.Parent = billboard

	local pad = Instance.new("Part")
	pad.Name = "MovingEmpirePad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Size = Vector3.new(0.3, PAD_SIZE, PAD_SIZE)
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.CastShadow = false
	pad.Material = Enum.Material.Neon
	pad.Color = Color3.fromRGB(255, 200, 60)
	pad.Transparency = 0.45

	-- Not parented until shown.
	return { anchor = anchor, label = label, distance = distance, pad = pad }
end

function Waypoint.show(waypoint: Waypoint, parent: Instance, position: Vector3, text: string, from: Vector3?)
	waypoint.anchor.Position = position
	waypoint.label.Text = text
	waypoint.distance.Text = if from then `{math.floor((position - from).Magnitude)} studs` else ""
	if waypoint.anchor.Parent ~= parent then
		waypoint.anchor.Parent = parent
	end
end

-- Lays the pad on the ground at `position`; nil takes it away.
function Waypoint.setPad(waypoint: Waypoint, position: Vector3?)
	if position == nil then
		waypoint.pad.Parent = nil
	elseif waypoint.pad.Parent == nil then
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		params.FilterDescendantsInstances = {
			Workspace:FindFirstChild("Vehicles") :: Instance,
			Workspace:FindFirstChild("Furniture") :: Instance,
		}
		local hit = Workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -20, 0), params)
		waypoint.pad.CFrame = CFrame.new(if hit then hit.Position else position) * CFrame.Angles(0, 0, math.pi / 2)
		waypoint.pad.Parent = Workspace
	end
end

function Waypoint.hide(waypoint: Waypoint)
	waypoint.anchor.Parent = nil
end

return Waypoint
