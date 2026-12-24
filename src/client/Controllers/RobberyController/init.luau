--!strict
-- The heist HUD (GAME_PROMPT 7.7), from the robbery's state on its MapBlips entry (MapService) and the player's
-- HeistSite attribute (RobberyService):
--   * What to do next is a caption (Util.Caption): when it changes, and again after a while.
--   * The handler's lines, one per turn of events (Config/HeistLines), are captions too.
--   * Bottom right, over the "E - ..." prompt: the time left, the take against the goal, items taken.
--   * Inspect: a closer look at special loot.
-- The quick-time events themselves are QteController's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local HeistLines = require(ReplicatedStorage.Shared.Config.HeistLines)
local HudLayout = require(ReplicatedStorage.Shared.Logic.HudLayout)
local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local HudText = require(ReplicatedStorage.Shared.Util.HudText)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Inspect = require(script.Inspect)
local SiteSounds = require(script.SiteSounds)

local GREEN = Color3.fromRGB(150, 232, 150)
local RED = Color3.fromRGB(255, 105, 95)
local WHITE = Color3.new(1, 1, 1)
local NEAR = 70 -- studs (flat) at which a site counts as approached
local APPROACH_AGAIN = 300 -- seconds before the handler greets the same site again
local REMIND_SECONDS = 28 -- the objective is said again after this long
local ESCAPE_SECONDS = 90 -- how long the way out stays on the card
local UPDATE_SECONDS = 0.1

type Job = { -- the run the player is on, and its way out
	site: string,
	kind: string,
	bag: number, -- in the bag before it
	said: { [string]: boolean },
	seen: { [string]: number }, -- closer looks per step kind
	endedAt: number?,
}

local RobberyController = {}

local player = Players.LocalPlayer
local rng = Random.new()
local gui: ScreenGui
local rows: { [string]: { name: TextLabel, value: TextLabel } } = {}
local ROWS = { "TIME", "TAKE", "ITEMS" } -- from the top

local job: Job? = nil
local lastBag = 0 -- in the bag at the last look: what a job started with, when one starts
local greeted: { [string]: number } = {}
local told = "" -- the objective last said
local toldAt = 0

local function attribute(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- Small word, big value, right-aligned in the corner above the prompts.
local function layout()
	local viewport = gui.AbsoluteSize
	if viewport.X <= 0 then
		return
	end
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local k = HudLayout.scale(viewport)
	local bottom = if touch then viewport.Y * 0.46 else viewport.Y - 110 * k
	for i, name in ROWS do
		local row = rows[name]
		local y = bottom - (#ROWS - i) * 34 * k
		row.value.Position = UDim2.fromOffset(viewport.X - 27 * k, y)
		row.value.Size = UDim2.fromOffset(0, 32 * k)
		row.name.Size = UDim2.fromOffset(0, 26 * k)
		row.name.Position = UDim2.fromOffset(viewport.X - 196 * k, y - 2 * k)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Heist"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	for _, name in ROWS do
		local word = HudText.new(name, gui, 16, HudText.BOLD, 11)
		word.Text = name
		local value = HudText.new(`{name}Value`, gui, 27, HudText.NUMBERS, 15)
		for _, l in { word, value } do
			l.AnchorPoint = Vector2.new(1, 1)
			l.AutomaticSize = Enum.AutomaticSize.X
			l.TextXAlignment = Enum.TextXAlignment.Right
			l.TextYAlignment = Enum.TextYAlignment.Bottom
			l.Visible = false
		end
		rows[name] = { name = word, value = value }
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
end

local function setRow(name: string, value: string?, color: Color3?)
	local row = rows[name]
	row.name.Visible = value ~= nil
	row.value.Visible = value ~= nil
	if value ~= nil then
		row.value.Text = value
		row.value.TextColor3 = color or WHITE
	end
end

local function clearRows()
	for _, name in ROWS do
		setRow(name, nil)
	end
end

-- A line for a turn of events.
local function say(kind: string, event: string)
	local lines = HeistLines.lines[kind]
	local list = lines and lines[event]
	if list ~= nil then
		Caption.say(list[rng:NextInteger(1, #list)])
	end
end

local function sayOnce(current: Job, event: string)
	if not current.said[event] then
		current.said[event] = true
		say(current.kind, event)
	end
end

local function blipOf(site: string): Instance?
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	if folder then
		for _, blip in folder:GetChildren() do
			if blip:GetAttribute("RobberyId") == site then
				return blip
			end
		end
	end
	return nil
end

-- The open site the player has walked up to.
local function nearbySite(): Instance?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local folder = ReplicatedStorage:FindFirstChild("MapBlips")
	if root == nil or humanoid == nil or humanoid.SeatPart ~= nil or folder == nil then
		return nil
	end
	local best, bestDistance = nil, NEAR
	for _, blip in folder:GetChildren() do
		local state = blip:GetAttribute("State")
		local at = blip:GetAttribute("Position")
		if
			blip:GetAttribute("RobberyId")
			and (state == "OPEN" or state == "IN_PROGRESS")
			and typeof(at) == "Vector3"
		then
			local d = Vector2.new(at.X - root.Position.X, at.Z - root.Position.Z).Magnitude
			if d < bestDistance then
				best, bestDistance = blip, d
			end
		end
	end
	return best
end

-- What to do now, as a caption: when it changes, and as a reminder. The time left goes in the corner.
local function showCard(kind: string, objective: string?, blip: Instance?)
	local title, hint = nil :: string?, nil :: string?
	if objective then
		title, hint = Heist.objectiveText(kind, objective)
	end
	if title == nil then
		told = ""
		return
	end
	local t = os.clock()
	local line = `{title}.{if hint and #title + #hint < 84 then " " .. hint else ""}`
	if line ~= told or t - toldAt > REMIND_SECONDS then
		told, toldAt = line, t
		Caption.say(line)
	end
	local drill = blip and blip:GetAttribute("DrillLeft")
	local endsAt = blip and blip:GetAttribute("EndsAt")
	if type(endsAt) == "number" and endsAt > 0 then
		local left = endsAt - Workspace:GetServerTimeNow()
		local hot = left < 30 or (blip :: Instance):GetAttribute("Alarm") == true
		setRow("TIME", Heist.clock(if type(drill) == "number" then drill else left), if hot then RED else WHITE)
		rows.TIME.name.Text = if type(drill) == "number" then "DRILL" else "TIME"
	else
		setRow("TIME", nil)
	end
end

local function showLoot(current: Job, blip: Instance)
	local total = (blip:GetAttribute("LootTotal") :: number?) or 0
	local goal = (blip:GetAttribute("LootGoal") :: number?) or 0
	local take = math.max(0, attribute("Bag") - current.bag)
	if total <= 0 then
		setRow("TAKE", nil)
		setRow("ITEMS", nil)
		return
	end
	setRow("TAKE", `${Heist.commas(take)}`, if goal > 0 and take >= goal then GREEN else WHITE)
	setRow("ITEMS", `{(blip:GetAttribute("LootTaken") :: number?) or 0}/{total}`)
end

-- What happened since the last look, for the handler.
local function follow(current: Job, blip: Instance)
	if blip:GetAttribute("Alarm") == true then
		sayOnce(current, "alarm")
	end
	local total = (blip:GetAttribute("LootTotal") :: number?) or 0
	local left = total - ((blip:GetAttribute("LootTaken") :: number?) or 0)
	if left == 1 and (total > 1 or blip:GetAttribute("Objective") == "deliver") then
		sayOnce(current, "last")
	end
	if player:GetAttribute("HeatSeen") == true and attribute("Heat") > 0 then
		sayOnce(current, "police")
	end
end

local function refresh()
	local t = os.clock()
	local site = player:GetAttribute("HeistSite")
	local current = job
	if type(site) == "string" and (current == nil or current.site ~= site or current.endedAt ~= nil) then
		local blip = blipOf(site)
		local kind = blip and blip:GetAttribute("RobberyKind")
		if type(kind) == "string" then
			current = { site = site, kind = kind, bag = lastBag, said = {}, seen = {}, endedAt = nil }
			job = current
		end
	elseif site == nil and current and current.endedAt == nil then
		current.endedAt = t
	end

	if current == nil then
		clearRows()
		local blip = if player:GetAttribute("Police") == true or player:GetAttribute("Jailed") == true
			then nil
			else nearbySite()
		if blip == nil then
			told = ""
			return
		end
		local kind = blip:GetAttribute("RobberyKind") :: string
		local id = blip:GetAttribute("RobberyId") :: string
		showCard(kind, blip:GetAttribute("Objective") :: string?, blip)
		if greeted[id] == nil or t - greeted[id] > APPROACH_AGAIN then
			greeted[id] = t
			say(kind, "approach")
		end
		return
	end

	if player:GetAttribute("Jailed") == true then
		Caption.clear()
		sayOnce(current, "busted")
		job = nil
		return
	end
	if current.endedAt == nil then
		local blip = blipOf(current.site)
		if blip then
			follow(current, blip)
			showCard(current.kind, blip:GetAttribute("Objective") :: string?, blip)
			showLoot(current, blip)
		end
		return
	end

	-- The way out.
	clearRows()
	if attribute("Bag") <= 0 then
		job = nil
		return
	end
	showCard(current.kind, "escape")
	if attribute("Heat") == 0 and t - current.endedAt > 1.5 then
		sayOnce(current, "escaped")
	end
	if t - current.endedAt > ESCAPE_SECONDS then
		job = nil
	end
end

local function update()
	refresh()
	lastBag = attribute("Bag")
end

function RobberyController:Start()
	build()
	Net.onClientEvent("HeistTake", function(kind: string, step: string)
		update() -- the job starts with this step
		local current = job
		if current == nil then
			return
		end
		sayOnce(current, "first")
		Sfx.flat(Heists.take[step])
		local show = HeistLines.items[kind] and HeistLines.items[kind][step]
		local looks = current.seen[step] or 0
		if show and (looks == 0 or show.every) then
			current.seen[step] = looks + 1
			local item = show.list[rng:NextInteger(1, #show.list)]
			Inspect.show(gui, show.shape, item.title, item.sub)
		end
	end)
	player:GetAttributeChangedSignal("Scoped"):Connect(function()
		gui.Enabled = player:GetAttribute("Scoped") ~= true
	end)
	SiteSounds.start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= UPDATE_SECONDS then
			acc = 0
			update()
		end
	end)
end

return RobberyController
