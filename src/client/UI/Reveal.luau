--!strict
-- The big moments: a moving box that shakes harder and harder and bursts open to show what the company won (a level, a
-- truck, a district), and the pay slip of a finished job. A scene is drawn from the time since it began and nothing
-- else, so it can be skipped, and looked at frame by frame. RevealController plays them, with their sounds.

local TweenService = game:GetService("TweenService")

local Icons = require(game:GetService("ReplicatedStorage").Shared.Config.Icons)
local Ranks = require(game:GetService("ReplicatedStorage").Shared.Config.Ranks)
local Widgets = require(script.Parent.Widgets)

export type Cue = { at: number, sound: string, pitch: number }
export type Scene = {
	gui: ScreenGui,
	-- Fills the screen behind everything: a press skips or closes.
	catch: TextButton,
	draw: (t: number) -> (),
	-- A press before this jumps to it; after `ready` it closes. `ends` closes by itself.
	peak: number,
	ready: number,
	ends: number,
	cues: { Cue },
}
export type Card = { kind: string, name: string, icon: string }
export type Win = {
	-- "LEVEL UP!", then "LEVEL 3" and a line on a strip below it.
	tag: string,
	title: string,
	sub: string,
	color: Color3,
	-- How far up the ranks the light climbs before the box bursts (1 to 6).
	power: number,
	-- The number that climbs meanwhile, with what stands before and after it.
	from: number,
	to: number,
	before: string,
	after: string,
	icon: string,
	-- A truck to turn in place of the icon.
	truck: Model?,
	cards: { Card },
}
export type Pay = {
	title: string,
	stars: number,
	total: number,
	xp: number,
	-- "Pay $300 · Bonus +$30 · Crew -$15"
	details: string,
	-- Share of the level bar before and after, and the level it belongs to.
	level: number,
	from: number,
	to: number,
	levelUp: boolean,
	button: string,
}

local COLORS = Widgets.COLORS
local MAX_CARDS = 6
local CONFETTI = 44
local RAYS = 14
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(109, 255, 90),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(255, 90, 120),
	Color3.new(1, 1, 1),
}

local Reveal = {}

-- 0 before `a`, 1 after `b`.
local function span(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end

local function pop(x: number): number
	return if x <= 0 then 0 else TweenService:GetValue(x, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

local function smooth(x: number): number
	return TweenService:GetValue(x, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
end

-- Sizes are made for a screen 620 high; phones get at least 0.6 of them, so no text is smaller than 12.
local function unitOf(): number
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1100, 620)
	return math.clamp(math.min(view.X / 1100, view.Y / 620), 0.6, 1.6)
end

local function scaleOn(target: Instance): UIScale
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = target
	return scale
end

local function screen(name: string): (ScreenGui, TextButton)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 20 -- over windows, toasts and the guide
	local catch = Instance.new("TextButton")
	catch.Name = "Dim"
	catch.Size = UDim2.fromScale(1, 1)
	catch.BackgroundColor3 = Color3.fromRGB(10, 12, 34)
	catch.BackgroundTransparency = 1
	catch.AutoButtonColor = false
	catch.Text = ""
	catch.Modal = true
	catch.Parent = gui
	return gui, catch
end

local function centred(parent: Instance, name: string, text: string, size: number, color: Color3?): TextLabel
	local label = Widgets.inline(parent, text, size, color)
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.TextXAlignment = Enum.TextXAlignment.Center
	return label
end

-- Paper that flies out of `at` (screen share) from the moment `start`.
local function confetti(parent: Instance, unit: number, start: number, at: UDim2): (t: number) -> ()
	local random = Random.new(7)
	local bits: { { frame: Frame, across: number, up: number, spin: number } } = {}
	for index = 1, CONFETTI do
		local frame = Instance.new("Frame")
		frame.Name = "Confetti"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.Size = UDim2.fromOffset(random:NextInteger(9, 17) * unit, random:NextInteger(6, 11) * unit)
		frame.BackgroundColor3 = CONFETTI_COLORS[index % #CONFETTI_COLORS + 1]
		frame.Visible = false
		frame.ZIndex = 5
		frame.Parent = parent
		bits[index] = {
			frame = frame,
			across = random:NextNumber(-620, 620),
			up = random:NextNumber(260, 900),
			spin = random:NextNumber(-500, 500),
		}
	end
	return function(t: number)
		local age = t - start
		for _, bit in bits do
			bit.frame.Visible = age > 0 and age < 2.4
			if bit.frame.Visible then
				-- Fast at first, then paper sinking through the air.
				local out = 1 - math.exp(-2.6 * age)
				bit.frame.Position = at
					+ UDim2.fromOffset(bit.across * out * unit, (-bit.up * out + 330 * age * age) * unit * 0.8)
				bit.frame.Rotation = bit.spin * age
				bit.frame.BackgroundTransparency = span(age, 1.7, 2.4)
			end
		end
	end
end

local function part(parent: Instance, size: Vector3, at: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Size, p.Position, p.Color = size, at, color
	p.Anchored, p.Material = true, Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A taped moving box, 5 studs wide, around the origin.
local function movingBox(): Model
	local model = Instance.new("Model")
	local card, edge = Color3.fromRGB(214, 160, 98), Color3.fromRGB(176, 122, 68)
	model.PrimaryPart = part(model, Vector3.new(5, 4.4, 5), Vector3.zero, card)
	part(model, Vector3.new(5.06, 0.12, 1.1), Vector3.new(0, 2.2, 0), COLORS.tape)
	for _, side in { -1, 1 } do
		part(model, Vector3.new(0.12, 1.3, 1.1), Vector3.new(2.48 * side, 1.56, 0), COLORS.tape)
		part(model, Vector3.new(5.04, 0.12, 0.1), Vector3.new(0, 2.2, 2.46 * side), edge)
		-- A stripe in the company's orange and the hand holes.
		part(model, Vector3.new(5.04, 0.8, 0.1), Vector3.new(0, -1.2, 2.47 * side), COLORS.accent)
		part(model, Vector3.new(0.1, 0.8, 5.04), Vector3.new(2.47 * side, -1.2, 0), COLORS.accent)
		part(model, Vector3.new(1.3, 0.42, 0.1), Vector3.new(0, 1.1, 2.47 * side), edge)
	end
	return model
end

-- Flat triangles around the middle, seen from +Z.
local function sunburst(parent: Instance): Model
	local model = Instance.new("Model")
	local length = 40
	local height = length * math.tan(math.pi / RAYS)
	local faceOn = CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.yAxis)
	for index = 1, RAYS do
		local ray = Instance.new("WedgePart")
		ray.Anchored, ray.Material = true, Enum.Material.SmoothPlastic
		ray.Size = Vector3.new(0.05, height, length)
		ray.CFrame = CFrame.Angles(0, 0, 2 * math.pi * index / RAYS) * faceOn * CFrame.new(0, height / 2, length / 2)
		ray.Parent = model
	end
	model.WorldPivot = CFrame.identity
	model.Parent = parent
	return model
end

local function cardOf(parent: Instance, card: Card, unit: number, order: number): UIScale
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.LayoutOrder = order
	holder.Size = UDim2.fromOffset(158 * unit, 132 * unit)
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local face = Instance.new("Frame")
	face.Name = "Card"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = holder
	Widgets.panel(face, 10)
	if Icons.LIST[card.icon] then
		local icon = Widgets.icon(face, card.icon, 58 * unit)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 22 * unit)
	end
	local tape = Widgets.tape(face, card.kind, math.max(12, 15 * unit))
	tape.AnchorPoint = Vector2.new(0.5, 0.5)
	tape.Position = UDim2.fromScale(0.5, 0.04)
	local name = Widgets.title(face, card.name, math.max(12, 19 * unit))
	name.AutomaticSize = Enum.AutomaticSize.None
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.new(0.5, 0, 1, -4 * unit)
	name.Size = UDim2.new(1, -8, 0, 44 * unit)
	name.TextXAlignment = Enum.TextXAlignment.Center
	return scaleOn(face)
end

function Reveal.win(parent: Instance, win: Win): Scene
	local unit = unitOf()
	local gui, catch = screen("Reveal")
	local power = math.clamp(win.power, 1, #Ranks.LIST)
	-- The box lands, then one shake per rank, each shorter and harder than the last.
	local beats: { number } = {}
	local at = 0.75
	for index = 1, power + 2 do
		beats[index] = at
		at += math.max(0.24, 0.52 - 0.07 * index)
	end
	local peak = at + 0.1

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Size = UDim2.fromScale(1, 1)
	stage.BackgroundTransparency = 1
	stage.Parent = gui

	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(176, 180, 196)
	view.LightColor = Color3.fromRGB(255, 246, 228)
	view.LightDirection = Vector3.new(-0.5, -0.8, -1)
	view.Parent = stage
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.new(0, 0, 44)
	camera.Parent = view
	view.CurrentCamera = camera
	local rays = sunburst(view)
	local box = movingBox()
	box.Parent = view
	local truck = win.truck
	local truckSize = 1
	if truck then
		truckSize = truck:GetExtentsSize().Magnitude
		truck:ScaleTo(truck:GetScale() * 15.5 / truckSize)
		truck.WorldPivot = truck:GetBoundingBox()
	end

	local bars: { Frame } = {}
	for index = 1, 2 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0, index - 1)
		bar.BackgroundColor3 = Color3.new()
		bar.BorderSizePixel = 0
		bar.Parent = gui
		bars[index] = bar
	end

	-- While the box shakes: what is coming, a light per rank, the climbing number.
	local tag = centred(stage, "Tag", win.tag, 40 * unit, COLORS.text)
	tag.Position = UDim2.fromScale(0.5, 0.17)
	local lights = Instance.new("Frame")
	lights.Name = "Lights"
	lights.AnchorPoint = Vector2.new(0.5, 0.5)
	lights.Position = UDim2.new(0.5, 0, 0.17, 46 * unit)
	lights.Size = UDim2.fromOffset(0, 20 * unit)
	lights.AutomaticSize = Enum.AutomaticSize.X
	lights.BackgroundTransparency = 1
	lights.Parent = stage
	Widgets.list(lights, 10 * unit, true)
	local bulbs: { Frame } = {}
	for index = 1, #Ranks.LIST do
		local bulb = Instance.new("Frame")
		bulb.LayoutOrder = index
		bulb.Size = UDim2.fromOffset(18 * unit, 18 * unit)
		bulb.Rotation = 45
		bulb.Parent = lights
		Widgets.stroke(bulb, COLORS.outline, 3)
		bulbs[index] = bulb
	end
	local counter = centred(stage, "Counter", "", 54 * unit, COLORS.gold)
	counter.Position = UDim2.fromScale(0.5, 0.82)
	local counterScale = scaleOn(counter)

	-- After it burst.
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.48)
	ring.BackgroundTransparency = 1
	ring.Parent = stage
	Widgets.corner(ring, 0).CornerRadius = UDim.new(0.5, 0)
	local ringLine = Widgets.stroke(ring, Color3.new(1, 1, 1), 10 * unit)

	local hero: GuiObject? = nil
	local heroScale: UIScale? = nil
	if truck == nil then
		local icon = Widgets.icon(stage, win.icon, 190 * unit)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.48)
		hero, heroScale = icon, scaleOn(icon)
	end
	local title = centred(stage, "Title", win.title, 92 * unit, COLORS.gold)
	title.Position = UDim2.fromScale(0.5, 0.13)
	title.ZIndex = 6
	local titleScale = scaleOn(title)
	local strip = Instance.new("TextLabel")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0.5, 0.5)
	strip.Position = UDim2.new(0.5, 0, 0.13, 62 * unit)
	strip.Size = UDim2.fromOffset(0, 38 * unit)
	strip.AutomaticSize = Enum.AutomaticSize.X
	strip.BackgroundColor3 = win.color
	strip.FontFace = Widgets.FONTS.display
	strip.TextSize = 25 * unit
	strip.TextColor3 = Color3.new(1, 1, 1)
	strip.Text = win.sub
	strip.ZIndex = 6
	strip.Parent = stage
	Widgets.padding(strip, 0, 20 * unit)
	Widgets.corner(strip, 8)
	Widgets.stroke(strip, COLORS.outline, 3)
	Widgets.outlined(strip)
	local stripScale = scaleOn(strip)

	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -58 * unit)
	row.Size = UDim2.new(1, 0, 0, 132 * unit)
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	row.Parent = stage
	Widgets.list(row, 14 * unit, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
	local cards: { UIScale } = {}
	for index = 1, math.min(#win.cards, MAX_CARDS) do
		local card = win.cards[index]
		if index == MAX_CARDS and #win.cards > MAX_CARDS then
			card = { kind = "AND", name = `{#win.cards - MAX_CARDS + 1} more unlocks`, icon = "trophy" }
		end
		cards[index] = cardOf(row, card, unit, index)
	end
	local tap = centred(stage, "Tap", "Tap to continue", 24 * unit, COLORS.muted)
	tap.Position = UDim2.new(0.5, 0, 1, -28 * unit)
	tap.ZIndex = 6

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BorderSizePixel = 0
	flash.ZIndex = 8
	flash.Parent = gui
	local paper = confetti(stage, unit, peak, UDim2.fromScale(0.5, 0.48))
	gui.Parent = parent

	local ready = peak + 0.55 + 0.16 * #cards
	local cues: { Cue } = { { at = 0.45, sound = "Thud", pitch = 0.8 }, { at = beats[1], sound = "Roll", pitch = 1 } }
	for index, beat in beats do
		table.insert(cues, { at = beat, sound = "Rise", pitch = 0.75 + 0.16 * index })
	end
	table.insert(cues, { at = peak, sound = "Burst", pitch = 1 })
	table.insert(cues, { at = peak + 0.05, sound = "Win", pitch = 1 })
	for index in cards do
		table.insert(cues, { at = peak + 0.5 + 0.16 * index, sound = "Card", pitch = 0.9 + 0.1 * index })
	end

	local function draw(t: number)
		local open = t >= peak
		local since = t - peak
		catch.BackgroundTransparency = 1 - 0.88 * span(t, 0, 0.25)
		local slide = span(t, 0, 0.3) * (1 - span(since, 0, 0.12))
		for index, bar in bars do
			bar.Size = UDim2.fromScale(1, 0.09 * slide)
			bar.Position = UDim2.fromScale(0, index - 1)
		end

		-- How many shakes began, and how fresh the last one is.
		local beat, fresh = 0, 0
		for index, start in beats do
			if t >= start then
				beat, fresh = index, 1 - span(t, start, start + 0.3)
			end
		end
		local reached = math.clamp(beat - 2, 0, power)
		local color = if open then win.color else Ranks.LIST[math.max(1, reached)].color
		local strength = beat / #beats
		local kick = if open then 26 * unit * (1 - span(since, 0, 0.35)) else fresh * strength * strength * 16 * unit
		stage.Position = UDim2.fromOffset(math.sin(t * 71) * kick, math.cos(t * 57) * kick)

		rays:PivotTo(CFrame.new(0, 0, -9) * CFrame.Angles(0, 0, t * (if open then 0.35 else 0.15 + strength)))
		local seen = if open then 0.42 else 1 - 0.3 * strength - 0.2 * fresh * strength
		for _, ray in rays:GetChildren() do
			if ray:IsA("BasePart") then
				ray.Color, ray.Transparency = color, if t < beats[1] then 1 else seen
			end
		end

		-- Dropped in from above, squashed a little when it lands; jumps with every shake.
		local fall = 1 - TweenService:GetValue(span(t, 0.1, 0.7), Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
		local jolt = fresh * strength
		if open then
			box.Parent = nil
		else
			box.Parent = view
			box:PivotTo(
				CFrame.new(0, 16 * fall + jolt * 1.6 - 0.6, 0)
					* CFrame.Angles(0.42, 0.7 + math.sin(t * 46) * 0.34 * jolt, math.sin(t * 39) * 0.3 * jolt)
			)
			box:ScaleTo(1 + 0.35 * strength + 0.12 * jolt)
		end
		tag.Visible, lights.Visible, counter.Visible = not open, not open, not open and beat > 0
		tag.TextTransparency = 1 - span(t, 0.1, 0.4)
		for index, bulb in bulbs do
			local lit = index <= reached
			bulb.BackgroundColor3 = if lit then Ranks.LIST[index].color else COLORS.track
			local size = (if lit and index == reached then 18 + 12 * fresh else 18) * unit
			bulb.Size = UDim2.fromOffset(size, size)
		end
		local climbed = span(t, beats[1], peak)
		counter.Text = win.before .. Widgets.count(win.from + (win.to - win.from) * climbed * climbed) .. win.after
		counter.TextColor3 = if reached > 0 then color:Lerp(Color3.new(1, 1, 1), 0.25) else COLORS.text
		counterScale.Scale = 0.8 + 0.4 * strength + 0.25 * jolt

		flash.BackgroundTransparency = if open then smooth(span(since, 0, 0.45)) else 1
		ring.Visible = open and since < 0.7
		local width = smooth(span(since, 0, 0.7)) * 1300 * unit
		ring.Size = UDim2.fromOffset(width, width)
		ringLine.Transparency = span(since, 0.2, 0.7)
		if truck then
			truck.Parent = if open then view else nil
			if open then
				truck:PivotTo(
					CFrame.new(0, 0.3, 4)
						* CFrame.Angles(0.24, 0, 0)
						* CFrame.Angles(0, since * 0.9 + 0.7 + 5 * (1 - smooth(span(since, 0, 0.7))), 0)
				)
			end
		elseif hero and heroScale then
			hero.Visible = open
			heroScale.Scale = pop(span(since, 0, 0.4)) * (1 + 0.04 * math.sin(since * 4))
			hero.Rotation = math.sin(since * 2.4) * 6
		end
		title.Visible, strip.Visible, row.Visible = open, open, open
		-- Slams down onto the screen.
		titleScale.Scale = 1 + 2.2 * (1 - smooth(span(since, 0.08, 0.3))) + 0.02 * math.sin(since * 5)
		title.TextTransparency = 1 - span(since, 0.08, 0.2)
		stripScale.Scale = pop(span(since, 0.32, 0.6))
		for index, card in cards do
			card.Scale = pop(span(since, 0.4 + 0.16 * index, 0.7 + 0.16 * index))
		end
		tap.Visible = t >= ready
		tap.TextTransparency = 0.25 + 0.25 * math.sin(t * 5)
		paper(t)
	end
	draw(0)
	return { gui = gui, catch = catch, draw = draw, peak = peak, ready = ready, ends = ready + 7, cues = cues }
end

-- The pay slip. `button` closes it like a press beside it; `Scene.catch` is the space around it.
function Reveal.pay(parent: Instance, pay: Pay): (Scene, TextButton)
	local unit = math.min(unitOf(), 1.15)
	local gui, catch = screen("PaySlip")
	local holder = Instance.new("Frame")
	holder.Name = "Slip"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.52)
	holder.Size = UDim2.fromOffset(560 * unit, 430 * unit)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local holderScale = scaleOn(holder)
	local card = Instance.new("ImageLabel")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.Parent = holder
	Widgets.panel(card, 14)

	local function place(label: GuiObject, y: number)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0, y * unit)
	end
	local head = centred(card, "Head", "JOB DONE!", 54 * unit, COLORS.gold)
	place(head, 8)
	place(centred(card, "Job", pay.title, 24 * unit, COLORS.muted), 56)
	local stars: { UIScale } = {}
	for index = 1, 5 do
		local star =
			centred(card, "Star", "★", 72 * unit, if index <= pay.stars then COLORS.gold else COLORS.disabled)
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.new(0.5, (index - 3) * 84 * unit, 0, (112 + math.abs(index - 3) * 7) * unit)
		star.Rotation = (index - 3) * 7
		stars[index] = scaleOn(star)
	end
	local total = centred(card, "Total", "", 74 * unit, COLORS.money)
	place(total, 200)
	local totalScale = scaleOn(total)
	local details = Widgets.label(card, pay.details, math.max(12, 20 * unit), true, COLORS.muted)
	details.Name = "Details"
	details.AutomaticSize = Enum.AutomaticSize.None
	details.Size = UDim2.new(1, -30 * unit, 0, 26 * unit)
	details.TextXAlignment = Enum.TextXAlignment.Center
	place(details, 252)
	local track, fill = Widgets.bar(card, 34 * unit, COLORS.cyan)
	track.Size = UDim2.new(1, -56 * unit, 0, 34 * unit)
	place(track, 296)
	local xp = centred(track, "Xp", "", 22 * unit)
	xp.Position = UDim2.fromScale(0.5, 0.5)
	local button = Widgets.button(card, pay.button, COLORS.accept, 260 * unit, math.max(42, 62 * unit))
	button.Name = "Go"
	button.TextSize = 28 * unit
	place(button, 368)
	local paper = confetti(gui, unit, 0.12, UDim2.fromScale(0.5, 0.4))
	gui.Parent = parent

	local counted = 1.35 + 0.18 * 5
	local ready = counted + 0.9
	local cues: { Cue } = { { at = 0.02, sound = "Win", pitch = 1 } }
	for index = 1, pay.stars do
		table.insert(cues, { at = 0.3 + 0.18 * index, sound = "Rise", pitch = 0.9 + 0.12 * index })
	end
	table.insert(cues, { at = counted - 0.1, sound = "Money", pitch = 1 })
	table.insert(cues, { at = counted + 0.7, sound = if pay.levelUp then "Burst" else "Card", pitch = 1.2 })

	local function draw(t: number)
		catch.BackgroundTransparency = 1 - 0.5 * span(t, 0, 0.25)
		holderScale.Scale = pop(span(t, 0, 0.3))
		head.Rotation = -2 + math.sin(t * 3) * 1.5
		for index, star in stars do
			local x = span(t, 0.3 + 0.18 * index, 0.55 + 0.18 * index)
			star.Scale = if x <= 0 then 0 else 1 + 1.6 * (1 - pop(x))
		end
		local paid = smooth(span(t, 1.3, counted))
		total.Text = `+{Widgets.money(pay.total * paid)}`
		totalScale.Scale = pop(span(t, 1.15, 1.35)) * (1 + 0.16 * (1 - span(t, counted, counted + 0.25)) * paid)
		details.TextTransparency = 1 - span(t, counted, counted + 0.2)
		local filled = smooth(span(t, counted, ready - 0.1))
		fill.Size = UDim2.fromScale(pay.from + (pay.to - pay.from) * filled, 1)
		local full = pay.levelUp and filled >= 1
		fill.BackgroundColor3 = if full then COLORS.gold else COLORS.cyan
		xp.Text = if full then "LEVEL UP!" else `Level {pay.level}  ·  +{Widgets.count(pay.xp * filled)} XP`
		paper(t)
	end
	draw(0)
	return { gui = gui, catch = catch, draw = draw, peak = ready, ready = ready, ends = ready + 9, cues = cues }, button
end

return Reveal
