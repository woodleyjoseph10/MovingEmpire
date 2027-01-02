--!strict
-- Celebrates what the company achieved, one scene after another (UI/Reveal): the pay slip of a finished job, every new
-- level, and everything bought for the company. Derived from changes in the mirrored state, so it only shows what the
-- server confirmed. Waits while the player sits in a truck: a scene covers the screen.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Base = require(ReplicatedStorage.Shared.Config.Base)
local BaseController = require(script.Parent.BaseController)
local Business = require(ReplicatedStorage.Shared.Logic.Business)
local ClientNet = require(script.Parent.Parent.Net.ClientNet)
local ContractController = require(script.Parent.ContractController)
local ContractPanel = require(script.Parent.Parent.UI.ContractPanel)
local DailyGift = require(ReplicatedStorage.Shared.Logic.DailyGift)
local Districts = require(ReplicatedStorage.Shared.Config.Districts)
local Employees = require(ReplicatedStorage.Shared.Config.Employees)
local Equipment = require(ReplicatedStorage.Shared.Config.Equipment)
local Hud = require(script.Parent.Parent.UI.Hud)
local Icons = require(ReplicatedStorage.Shared.Config.Icons)
local Language = require(script.Parent.Parent.UI.Language)
local LooksController = require(script.Parent.LooksController)
local Ranks = require(ReplicatedStorage.Shared.Config.Ranks)
local Reveal = require(script.Parent.Parent.UI.Reveal)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Stage = require(script.Parent.Parent.UI.Stage)
local StateController = require(script.Parent.StateController)
local Types = require(ReplicatedStorage.Shared.Types)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Widgets = require(script.Parent.Parent.UI.Widgets)

-- A press this soon after the door opened was meant to skip the shaking.
local CLOSE_AFTER = 0.6
local SKIP_KEYS: { [Enum.KeyCode]: true } = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonB] = true,
}

local RevealController = {}

-- Each makes its scene when its turn comes, with a button of its own if it has one and what that does.
type Maker = (parent: Instance) -> (Reveal.Scene, TextButton?, (() -> ())?)
local queue: { Maker } = {}
local playing = false
local idle: { () -> () } = {}
-- Tools bought on a card that already showed them: no scene.
local shownTools: { [string]: boolean } = {}
local sounds: { [string]: Sfx.Player } = {}

local function busy(): boolean
	if Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("Loading") then
		return true
	end
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

local function play(make: Maker)
	local scene, button, onButton = make(Players.LocalPlayer:WaitForChild("PlayerGui"))
	local done = Instance.new("BindableEvent")
	local t, heard = 0, 0
	local function press()
		if scene.begin then
			scene.begin()
		elseif t < scene.peak then
			t = scene.peak
		elseif t > scene.peak + CLOSE_AFTER then
			done:Fire(false)
		end
	end
	scene.catch.Activated:Connect(press)
	if button then
		button.Activated:Connect(function()
			done:Fire(true)
		end)
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = button
		end
	end
	local keys = UserInputService.InputBegan:Connect(function(input: InputObject)
		if SKIP_KEYS[input.KeyCode] and GuiService.SelectedObject == nil then
			press()
		end
	end)
	local frames = RunService.PreRender:Connect(function(dt: number)
		-- What was skipped stays silent, but for the moment skipped to.
		for _, cue in scene.cues do
			if cue.at >= heard and cue.at < t + dt and cue.at > t - 0.1 then
				local sound = sounds[cue.sound]
				sound.audio.PlaybackSpeed = cue.pitch
				Sfx.play(sound)
				if cue.sound == "Burst" then
					Sfx.stop(sounds.Roll)
				end
			end
		end
		t += dt
		heard = t
		local ok, err = pcall(scene.draw, t)
		if not ok then
			warn(`[RevealController] {err}`)
		end
		if t > scene.ends or not ok then
			done:Fire(false)
		end
	end)
	local chosen = done.Event:Wait()
	frames:Disconnect()
	keys:Disconnect()
	Sfx.stop(sounds.Roll)
	if scene.leave then
		scene.leave()
	end
	scene.gui:Destroy()
	done:Destroy()
	if chosen and onButton then
		onButton()
	end
end

local function add(make: Maker)
	table.insert(queue, make)
	if playing then
		return
	end
	playing = true
	task.spawn(function()
		-- One frame: a job's slip and its level come together.
		task.wait()
		while #queue > 0 do
			while busy() do
				task.wait(0.3)
			end
			local ok, err = pcall(play, table.remove(queue, 1) :: Maker)
			if not ok then
				warn(`[RevealController] {err}`)
			end
			Stage.close() -- whatever happened, the player gets the camera back
		end
		playing = false
		local waiting = idle
		idle = {}
		for _, callback in waiting do
			task.spawn(callback)
		end
	end)
end

-- Calls back once no scene is running or waiting (now, if so).
function RevealController.whenIdle(callback: () -> ())
	if playing then
		table.insert(idle, callback)
	else
		callback()
	end
end

function RevealController.skipTool(id: string)
	shownTools[id] = true
end

-- The scene for `new` levels reached at once.
function RevealController.levelWin(old: Types.CompanyView, new: Types.CompanyView): Reveal.Win
	local rank, index = Ranks.get(new.level)
	local cards: { Reveal.Card } = {}
	for level = old.level + 1, new.level do
		for _, unlock in Business.unlocks(level) do
			table.insert(cards, { kind = unlock.kind, name = unlock.name, icon = unlock.icon })
		end
	end
	local promoted = Ranks.get(old.level) ~= rank
	return {
		tag = "LEVEL UP!",
		title = `LEVEL {new.level}!`,
		sub = if promoted then `New rank: {rank.name}` else rank.name,
		color = rank.color,
		power = index,
		from = old.totalXp,
		to = new.totalXp,
		before = "",
		after = " XP",
		icon = "trophy",
		level = new.level,
		truck = LooksController.ownTruck(),
		prize = false,
		cards = cards,
	}
end

local function bought(tag: string, title: string, sub: string, icon: string, price: number, level: number): Reveal.Win
	local rank, index = Ranks.get(level)
	return {
		tag = tag,
		title = title,
		sub = sub,
		color = rank.color,
		power = index,
		from = 0,
		to = price,
		before = "$",
		after = "",
		icon = icon,
		truck = LooksController.ownTruck(),
		prize = false,
		cards = {},
	}
end

local function newIds(old: { string }, new: { string }): { string }
	local ids: { string } = {}
	for _, id in new do
		if table.find(old, id) == nil then
			table.insert(ids, id)
		end
	end
	return ids
end

-- What the company has now and had not before.
local function purchases(old: Types.BusinessView, new: Types.BusinessView): { Reveal.Win }
	local wins: { Reveal.Win } = {}
	for _, id in newIds(old.ownedVehicles, new.ownedVehicles) do
		local vehicle = Vehicles.get(id)
		if vehicle then
			local win = bought(
				"NEW TRUCK!",
				vehicle.displayName,
				"Joins your fleet",
				"truck",
				vehicle.price,
				vehicle.requiredLevel
			)
			win.truck, win.prize = LooksController.truckModel(id), true
			table.insert(wins, win)
		end
	end
	for _, id in newIds(old.equipment, new.equipment) do
		local item = Equipment.get(id)
		if item and not shownTools[id] then
			table.insert(
				wins,
				bought("NEW TOOL!", item.displayName, item.description, "dolly", item.price, item.requiredLevel)
			)
		end
	end
	for _, id in newIds(old.districts, new.districts) do
		local district = Districts.get(id)
		if district then
			table.insert(
				wins,
				bought(
					"NEW DISTRICT!",
					district.displayName,
					"New jobs on the board",
					"sign",
					district.permitCost,
					district.requiredLevel
				)
			)
		end
	end
	local known: { [string]: boolean } = {}
	for _, employee in old.employees do
		known[employee.id] = true
	end
	for _, employee in new.employees do
		local role = Employees.getRole(employee.role)
		if role and not known[employee.id] then
			table.insert(
				wins,
				bought(
					"NEW CREW!",
					employee.name,
					`Your new {role.displayName}`,
					"cap",
					role.hireCost,
					role.requiredLevel
				)
			)
		end
	end
	return wins
end

-- A new step of the base: its building unpacks on the lot. If that part of the city is not here, a truck brings the news.
local function addBuilding(step: Base.Step)
	add(function(parent: Instance)
		local lot = BaseController.ownLot()
		local unpack = lot and BaseController.unpack(lot, step.track, step.index)
		local yard = lot and lot:FindFirstChild("Yard")
		if lot and unpack and yard and yard:IsA("BasePart") then
			local street = BaseController.street(lot)
			return Reveal.build(
				parent,
				"YOUR BASE GROWS!",
				step.displayName,
				step.description,
				unpack,
				street,
				yard.Position
			),
				nil,
				nil
		end
		if unpack then
			unpack.finish()
		end
		local icon = if step.track == "Office" then "office" else "garage"
		return Reveal.win(
			parent,
			bought("YOUR BASE GROWS!", step.displayName, step.description, icon, step.price, step.requiredLevel)
		),
			nil,
			nil
	end)
end

-- The daily roll. `roll` and `result`: see Reveal.Dice.
function RevealController.giftWin(gift: DailyGift.Offer, roll: () -> (), result: () -> DailyGift.Roll?): Reveal.Win
	return {
		tag = "YOUR DAILY ROLL!",
		title = "",
		sub = "",
		color = Widgets.COLORS.money,
		power = math.min(gift.streak, #Ranks.LIST),
		from = 0,
		to = 0,
		before = "",
		after = "",
		icon = "money",
		truck = LooksController.ownTruck(),
		prize = false,
		cards = {},
		dice = {
			roll = roll,
			result = result,
			dot = gift.dot,
			note = `Day {gift.streak} in a row  ·  Tomorrow: {Widgets.money(gift.tomorrow)} a dot`,
		},
	}
end

-- The pay slip of `job`; `money` is all that came in on delivery (goal rewards too). The total counts the money for
-- loading as well.
function RevealController.paySlip(
	job: Types.ContractView,
	money: number,
	old: Types.CompanyView,
	new: Types.CompanyView
): Reveal.Pay
	local all = money + job.advance
	local parts = { `Pay {Widgets.money(job.grossPay - job.advance)}` }
	if job.advance > 0 then
		table.insert(parts, 1, `Loading {Widgets.money(job.advance)}`)
	end
	if job.bonusPay > 0 then
		table.insert(parts, `Bonus +{Widgets.money(job.bonusPay)}`)
	end
	if job.wages > 0 then
		table.insert(parts, `Crew -{Widgets.money(job.wages)}`)
	end
	local lost = job.grossPay + job.bonusPay - job.wages - job.payout
	if lost > 0 then
		table.insert(parts, `Fell off -{Widgets.money(lost)}`)
	end
	if job.tip > 0 then
		table.insert(parts, `Tip +{Widgets.money(job.tip)}`)
	end
	local goals = all - job.payout - job.tip
	if goals > 0 then
		table.insert(parts, `Goal +{Widgets.money(goals)}`)
	end
	local levelUp = new.level > old.level
	return {
		title = job.title,
		stars = job.stars,
		total = math.max(all, job.payout + job.tip),
		xp = new.totalXp - old.totalXp,
		details = Language.join(parts, "  ·  "),
		record = if job.record then ContractPanel.recordText(job.record) else nil,
		level = old.level,
		from = Hud.xpFraction(old),
		to = if levelUp then 1 else Hud.xpFraction(new),
		levelUp = levelUp,
		-- The first job is followed by the guide's own card.
		button = if levelUp or new.contractsCompleted <= 1 then "Continue" else "Next job",
	}
end

-- The daily roll: the server says when there is one, and throws and pays when it is asked to. It shows by itself once;
-- `rollWaits` for its turn.
local rollShown, rollWaits = false, false

local function addRoll(gift: DailyGift.Offer)
	rollWaits = true
	add(function(parent: Instance)
		rollWaits = false
		-- The level may have grown while this waited for its turn.
		local latest = StateController.get()
		local offer = latest and latest.business.gift or gift
		return Reveal.win(
			parent,
			RevealController.giftWin(offer, function()
				ClientNet.fireCompanyAction({ action = "OpenGift", id = "Daily" })
			end, function()
				local current = StateController.get()
				return if current and current.business.gift == nil then current.business.roll else nil
			end)
		),
			nil,
			nil
	end)
end

local function offerGift(gift: DailyGift.Offer?)
	if gift and not rollShown then
		addRoll(gift)
	end
	rollShown = gift ~= nil
end

-- The button of the daily roll. False if there is a roll but the player must leave the truck first.
function RevealController.openRoll(): boolean
	local state = StateController.get()
	if state and state.business.gift and not rollWaits then
		addRoll(state.business.gift)
	end
	return not busy()
end

function RevealController.start()
	sounds = {
		Reverse = Sfx.create("RevealReverse", Sounds.ReverseBeep, 0.5),
		Brake = Sfx.create("RevealBrake", Sounds.AirBrake, 0.5),
		Door = Sfx.create("RevealDoor", Sounds.TruckDoor, 0.9),
		Thud = Sfx.create("RevealThud", Sounds.BoxPlace, 1),
		Roll = Sfx.create("RevealRoll", Sounds.DrumRoll, 0.45),
		Rise = Sfx.create("RevealRise", Sounds.Delivered, 0.4),
		Burst = Sfx.create("RevealBurst", Sounds.Burst, 0.7),
		Win = Sfx.create("RevealWin", Sounds.Win, 0.55),
		Card = Sfx.create("RevealCard", Sounds.UiClick, 0.6),
		Money = Sfx.create("RevealMoney", Sounds.Payment, 0.8),
	}

	-- The first scene should not wait for its pictures. Ids alone do not load, labels do.
	task.spawn(function()
		local pictures: { Instance } = {}
		for _, id in Icons.PICTURES do
			local picture = Instance.new("ImageLabel")
			picture.Image = id
			table.insert(pictures, picture)
		end
		for _, icon in Icons.LIST do
			local picture = Instance.new("ImageLabel")
			picture.Image = icon.image
			table.insert(pictures, picture)
		end
		ContentProvider:PreloadAsync(pictures)
	end)

	local state = StateController.get()
	if state then
		offerGift(state.business.gift)
	end
	local company = if state then table.clone(state.company) else nil
	local business = if state then state.business else nil
	local money = if state then state.money else 0
	local paidJob: string? = nil
	StateController.Changed:Connect(function(now)
		local oldCompany, oldBusiness, oldMoney = company, business, money
		company, business, money = table.clone(now.company), now.business, now.money
		if oldCompany == nil or oldBusiness == nil then
			offerGift(now.business.gift)
			return
		end
		local job = now.contracts.active
		if job and job.state == "Completed" and paidJob ~= job.id then
			paidJob = job.id
			local slip = RevealController.paySlip(job, money - oldMoney, oldCompany, now.company)
			add(function(parent: Instance)
				local scene, button = Reveal.pay(parent, slip)
				return scene,
					button,
					function()
						if slip.button == "Next job" then
							RevealController.whenIdle(ContractController.openBoard)
						end
					end
			end)
		end
		if now.company.level > oldCompany.level then
			local reached = table.clone(now.company)
			add(function(parent: Instance)
				return Reveal.win(parent, RevealController.levelWin(oldCompany, reached)), nil, nil
			end)
		end
		if oldBusiness ~= now.business then
			for _, win in purchases(oldBusiness, now.business) do
				add(function(parent: Instance)
					return Reveal.win(parent, win), nil, nil
				end)
			end
			for _, track in Base.TRACKS do
				local step = Base.current(now.business.base, track)
				if step.index > Base.current(oldBusiness.base, track).index then
					addBuilding(step)
				end
			end
			offerGift(now.business.gift)
		end
	end)
end

return RevealController
