--!strict
-- Robberies (GAME_PROMPT 7.7): one state machine for every model tagged Robbery.
--   always open:  OPEN --(first step)--> IN_PROGRESS --(done / robbers left / time up)--> COOLDOWN --> OPEN
--   scheduled:    CLOSED --(timer)--> OPEN --> IN_PROGRESS --> CLOSED (also when openFor runs out)
-- Steps are ProximityPrompts on the model's RobberyStep parts (Config/Robberies says
-- which are offered when). A short press starts the step's quick-time event (Config/Qte,
-- QteService); the step is done once the server has judged it good. State, order, distance,
-- team and the robbery volume are checked before the event and again after it.
-- Mistakes add up over a run: Config/Qte alarmMisses of them (plus the player's QteForgive)
-- set a quiet job's alarm off. A flawless event pays perfectBonus more.
-- Payouts go into bags, never banked cash, split evenly with the robber's crew members
-- inside the volume.
--
-- Bank: the keypad offers the drill, which runs 60 s while a robber stays within 40 studs
-- and jams every drillJamEvery s until its prompt is worked again, then the vault door
-- opens. Jewelers: smash the glass (alarm now) or pick the back door (alarm in 20 s); a
-- laser grid turns in the back room.
--
-- Model attributes for clients: State, ReopensAt, OpensAt, ClosesAt, EndsAt (server time),
-- StepsLeft, DrillLeft (s), Objective (Config/HeistLines id), Alarm, LootTaken, LootTotal,
-- LootGoal. Player attribute HeistSite: the robbery the player is a robber of.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Robberies)
local QteConfig = require(ReplicatedStorage.Shared.Config.Qte)
local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local BagService = require(script.Parent.BagService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local WitnessService = require(script.Parent.WitnessService)
local QteService = require(script.Parent.QteService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local Zones = require(script.Parent.Parent.Util.Zones)

local LEAVE_GRACE = 3

type StepRec = {
	part: BasePart,
	prompt: ProximityPrompt,
	kind: string,
	index: number,
	done: boolean,
	transparency: number,
	collide: boolean,
}
type Run = {
	model: Model,
	kind: string, -- key in Config.Robberies
	def: any, -- its Robbery
	label: string,
	volumes: { BasePart }, -- one box round the place; the train has one round each car
	steps: { StepRec },
	state: string,
	startedAt: number,
	total: number,
	robbers: { [Player]: boolean },
	counted: { [Player]: boolean },
	flags: { [string]: boolean },
	alarm: boolean,
	called: boolean?, -- the police know about it
	drillLeft: number?,
	jamIn: number, -- seconds of drilling to the next jam
	jammed: boolean,
	misses: number, -- quick-time mistakes this run
	missedAt: number,
	opensAt: number,
	closesAt: number,
	vault: BasePart?,
	doors: { { part: BasePart, flag: string, transparency: number } }, -- parts with an OpensOn attribute
	drillMount: BasePart?,
	laserPivot: BasePart?,
	lasers: { { part: BasePart, offset: number } },
	laserHit: { [Player]: number },
	clerkHeld: boolean, -- the clerk is at gunpoint: the register is quicker
	clerkToken: number,
}

local RobberyService = {}

local runs: { Run } = {}
local rng = Random.new()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function inside(run: Run, player: Player): boolean
	local root = rootOf(player)
	if root ~= nil and run.def.roam and run.robbers[player] then
		return true -- a job that leaves its site (a stolen car): its robbers count as inside anywhere
	end
	if root == nil then
		return false
	end
	for _, volume in run.volumes do
		if Zones.contains(volume, root.Position) then
			return true
		end
	end
	return false
end

-- Other services follow a run through this: called after a step is done, as fn(model, stepKind, player).
local stepListeners: { (Model, string, Player) -> () } = {}
function RobberyService:OnStep(fn: (Model, string, Player) -> ())
	table.insert(stepListeners, fn)
end

local function stepOpen(run: Run, s: StepRec): boolean
	if run.state ~= "OPEN" and run.state ~= "IN_PROGRESS" or s.done then
		return false
	end
	local def = run.def.steps[s.kind]
	if def.gate and not run.flags[def.gate] then
		return false
	end
	if def.group then
		for _, o in run.steps do
			if o.done and run.def.steps[o.kind].group == def.group then
				return false
			end
		end
	end
	if def.after then
		local any = false
		for _, kind in def.after do
			local all = true
			for _, o in run.steps do
				if o.kind == kind and not o.done then
					all = false
				end
			end
			any = any or all
		end
		if not any then
			return false
		end
	end
	return true
end

-- Done, or closed for good because another step of its group was done.
local function settled(run: Run, s: StepRec): boolean
	if s.done then
		return true
	end
	local group = run.def.steps[s.kind].group
	if group then
		for _, o in run.steps do
			if o.done and run.def.steps[o.kind].group == group then
				return true
			end
		end
	end
	return false
end

-- On offer: open, or the drill waiting to be freed.
local function workable(run: Run, s: StepRec): boolean
	return stepOpen(run, s) or (s.kind == "drill" and run.jammed)
end

-- What the clients' heist HUD shows.
local function publish(run: Run)
	local open: { [string]: boolean } = {}
	local taken, total, goal = 0, 0, 0
	for _, s in run.steps do
		if stepOpen(run, s) then
			open[s.kind] = true
		end
		local def = run.def.steps[s.kind]
		if def.cash or def.share or s.kind == "deliver" then
			total += 1
			goal += def.cash or 0
			if s.done then
				taken += 1
			end
		end
	end
	local objective = Heist.objective(run.kind, open)
	if run.drillLeft then
		objective = if run.jammed then "jammed" else "drilling"
	elseif objective == nil and run.flags.car then
		objective = "deliver"
	end
	local _, most = Heist.reward(run.def, goal)
	run.model:SetAttribute("Objective", objective)
	run.model:SetAttribute("LootTaken", taken)
	run.model:SetAttribute("LootTotal", total)
	run.model:SetAttribute("LootGoal", if goal == 0 and run.total > 0 and not run.def.roam then run.total else most)
	run.model:SetAttribute("Alarm", run.alarm)
end

-- What stands for a step part or a door (the part itself is often only an invisible handle): ObjectValues in it,
-- Subject = shown until it is done, After = shown from then on.
local function show(thing: Instance, on: boolean)
	local list = thing:GetDescendants()
	table.insert(list, thing)
	for _, d in list do
		if d:IsA("BasePart") then
			local clear = d:GetAttribute("Clear")
			if clear == nil then
				clear = d.Transparency
				d:SetAttribute("Clear", clear)
				d:SetAttribute("Solid", d.CanCollide)
			end
			d.Transparency = if on then clear else 1
			d.CanCollide = on and d:GetAttribute("Solid") == true
		elseif d:IsA("Light") or d:IsA("SurfaceGui") then
			d.Enabled = on
		end
	end
end
local function looks(part: BasePart, done: boolean, vanish: boolean)
	local before, after = part:FindFirstChild("Subject"), part:FindFirstChild("After")
	local gone = done and (vanish or after ~= nil)
	if before and before:IsA("ObjectValue") and before.Value then
		show(before.Value, not gone)
	end
	if after and after:IsA("ObjectValue") and after.Value then
		show(after.Value, gone)
	end
end

local function refreshPrompts(run: Run)
	local left = 0
	for _, s in run.steps do
		s.prompt.Enabled = workable(run, s)
		if s.kind == "drill" then
			s.prompt.ActionText = if run.jammed then "Free the drill" else run.def.steps.drill.label
		end
		local vanish = run.def.steps[s.kind].vanish and s.done
		s.part.Transparency = if vanish then 1 else s.transparency
		s.part.CanCollide = if vanish then false else s.collide
		looks(s.part, s.done, vanish == true)
		if not settled(run, s) and s.kind ~= "keypad" and s.kind ~= "drill" then
			left += 1
		end
	end
	run.model:SetAttribute("StepsLeft", left)
	if run.vault then
		run.vault.Transparency = if run.flags.vault
			then (if run.vault:FindFirstChild("Subject") then 1 else 0.85)
			else run.vault:GetAttribute("Clear") or 0
		run.vault.CanCollide = not run.flags.vault
		looks(run.vault, run.flags.vault == true, true)
	end
	for _, door in run.doors do
		local open = run.flags[door.flag] == true
		door.part.Transparency = if open then 1 else door.transparency
		door.part.CanCollide = not open
		looks(door.part, open, true)
	end
	publish(run)
end

local function setState(run: Run, state: string)
	run.state = state
	run.model:SetAttribute("State", state)
	refreshPrompts(run)
end

-- Puts a player on the job.
local function enlist(run: Run, player: Player)
	run.robbers[player] = true
	player:SetAttribute("HeistSite", run.model.Name)
end

local function dismiss(run: Run)
	for player in run.robbers do
		if player.Parent == Players and player:GetAttribute("HeistSite") == run.model.Name then
			player:SetAttribute("HeistSite", nil)
		end
	end
end

local function reset(run: Run)
	for _, s in run.steps do
		s.done = false
	end
	run.robbers = {}
	run.counted = {}
	run.flags = {}
	run.alarm = false
	run.called = false
	run.total = 0
	run.misses = 0
end

local function finish(run: Run, why: string)
	if run.state ~= "IN_PROGRESS" then
		return
	end
	for _, s in run.steps do
		QteService:CancelPart(s.part)
	end
	run.clerkToken += 1
	run.clerkHeld = false
	run.jammed = false
	run.drillLeft = nil
	run.model:SetAttribute("DrillLeft", nil)
	run.model:SetAttribute("EndsAt", 0)
	dismiss(run)
	print(`[Robbery] {run.label} ended ({why})`)
	local every = run.def.opensEvery
	if every then
		run.closesAt = 0
		run.model:SetAttribute("ClosesAt", 0)
		-- A robbery that ran past the next opening time must not reopen the site the moment it ends.
		local t = now()
		while run.opensAt <= t do
			run.opensAt += every
		end
		run.model:SetAttribute("OpensAt", run.opensAt)
		setState(run, "CLOSED")
		return
	end
	setState(run, "COOLDOWN")
	run.model:SetAttribute("ReopensAt", now() + run.def.cooldown)
	task.delay(run.def.cooldown, function()
		reset(run)
		run.model:SetAttribute("ReopensAt", 0)
		setState(run, "OPEN")
	end)
end

-- The alarm: people around start calling, and the police only come once a call (or the alarm company) gets through.
local function soundAlarm(run: Run)
	if run.alarm or run.state ~= "IN_PROGRESS" then
		return
	end
	run.alarm = true
	run.model:SetAttribute("Alarm", true)
	local robbers: { Player } = {}
	local at = run.model:GetPivot().Position
	for player in run.robbers do
		if player.Parent == Players then
			table.insert(robbers, player)
			Analytics.robbery(player, 2, run.model.Name)
			local root = rootOf(player)
			if root and inside(run, player) then
				at = root.Position
			end
			Notify.send(player, `{run.label} alarm! Someone is calling the police.`, "heat")
		end
	end
	WitnessService:Alarm(robbers, at, function()
		run.called = run.state == "IN_PROGRESS"
		for _, player in robbers do
			if player.Parent == Players and player:GetAttribute("Jailed") ~= true then
				HeatService:Crime(player, run.def.heat, at, { face = false, car = false })
			end
		end
	end)
end

-- The robber's crew members inside the volume (the robber first).
local function crewInside(run: Run, player: Player): { Player }
	local list = { player }
	local crew = player:GetAttribute("Crew")
	if type(crew) ~= "string" or crew == "" then
		return list
	end
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("Crew") == crew and p:GetAttribute("Police") ~= true and inside(run, p) then
			table.insert(list, p)
		end
	end
	return list
end

-- clean: earned with a flawless quick-time event.
local function pay(run: Run, player: Player, cash: number, clean: boolean?)
	local members = crewInside(run, player)
	local each, mine = Config.split(cash, #members)
	for i, p in members do
		if not run.robbers[p] then
			Analytics.robbery(p, 1, run.model.Name)
		end
		enlist(run, p)
		local first = not run.counted[p]
		run.counted[p] = true
		local amount = if i == 1 then mine else each
		if amount > 0 or first then
			local added = BagService:Add(p, amount, first)
			if amount > 0 then
				Notify.send(
					p,
					(if clean then "CLEAN TAKE  " else "")
						.. `+${added}`
						.. (if added < amount then " (bag full)" else ""),
					"good"
				)
				Analytics.robbery(p, 3, run.model.Name)
				Analytics.onboarding(p, 2)
			end
		end
	end
end

local function startRun(run: Run, player: Player)
	run.startedAt = os.clock()
	run.total = rng:NextInteger(run.def.payout[1], run.def.payout[2])
	run.model:SetAttribute("EndsAt", now() + run.def.timeLimit)
	setState(run, "IN_PROGRESS")
	-- Everyone else hears of it on the phone (Client.Phone.Apps.Messages).
	print(`[Robbery] {run.label} started by {player.Name}`)
end

-- Mistakes in a quick-time event: enough of them and somebody notices.
local function fumble(run: Run, player: Player, misses: number)
	if misses <= 0 or run.alarm or (run.state ~= "OPEN" and run.state ~= "IN_PROGRESS") then
		return
	end
	local t = os.clock()
	if run.state == "OPEN" and t - run.missedAt > QteConfig.forgetSeconds then
		run.misses = 0
	end
	run.misses += misses
	run.missedAt = t
	local forgive = player:GetAttribute("QteForgive")
	local left = QteConfig.alarmMisses + (if type(forgive) == "number" then math.max(0, forgive) else 0) - run.misses
	if left > 0 then
		Notify.send(
			player,
			if left <= 1 then "One more mistake and they will hear you" else "Careful. That made a noise",
			"bad"
		)
		return
	end
	if run.state == "OPEN" then
		startRun(run, player)
	end
	enlist(run, player)
	soundAlarm(run)
end

local function finishIfDone(run: Run)
	for _, s in run.steps do
		if not settled(run, s) then
			return
		end
	end
	finish(run, "cleaned out")
end

-- May this player work this step right now? Returns their root part if so.
local function mayWork(run: Run, step: StepRec, player: Player): BasePart?
	if not workable(run, step) then
		return nil
	end
	local root = rootOf(player)
	if root == nil or player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return nil
	end
	if player:GetAttribute("Police") == true then
		Notify.send(player, "Cops can't rob", "bad")
		return nil
	end
	if (root.Position - step.part.Position).Magnitude > run.def.stepDistance + 2 or not inside(run, player) then
		return nil
	end
	return root
end

-- The step's quick-time event went well (perfect: without a flaw).
local function complete(run: Run, step: StepRec, player: Player, root: BasePart, perfect: boolean)
	local stepDef = run.def.steps[step.kind]
	player:SetAttribute("Passive", false)

	if run.state == "OPEN" then
		startRun(run, player)
	end
	if not run.robbers[player] then
		Analytics.robbery(player, 1, run.model.Name)
	end
	enlist(run, player)

	step.done = true
	QteService:CancelPart(step.part) -- anybody else who was at it
	if stepDef.flag then
		run.flags[stepDef.flag] = true
	end
	if stepDef.tip then
		Notify.send(player, stepDef.tip, "info")
	end
	if stepDef.alarm == 0 then
		soundAlarm(run)
	elseif stepDef.alarm then
		task.delay(stepDef.alarm, function()
			soundAlarm(run)
		end)
	end
	if step.kind == "drill" then
		run.drillLeft = Config.DRILL_SECONDS
		run.jamIn = QteConfig.drillJamEvery
		run.model:SetAttribute("DrillLeft", Config.DRILL_SECONDS)
		Notify.send(player, `Drilling: stay within {Config.DRILL_RANGE} studs`, "info")
	end
	if step.kind ~= "keypad" then -- a hack alone earns nothing
		if run.called then
			HeatService:Crime(player, run.def.heat, root.Position, { face = true })
		end
		local cash = stepDef.cash or math.floor(run.total * (stepDef.share or 0) + 0.5)
		if perfect then
			cash = math.floor(cash * (1 + QteConfig.perfectBonus) + 0.5)
		end
		pay(run, player, cash, perfect)
	end
	Net.fireClient("HeistTake", player, run.kind, step.kind, run.model.Name)
	refreshPrompts(run)
	for _, fn in stepListeners do
		task.spawn(fn, run.model, step.kind, player)
	end
	finishIfDone(run)
end

local function onPrompt(run: Run, step: StepRec, player: Player)
	if mayWork(run, step, player) == nil then
		return
	end
	local freeing = step.done -- the drill again, jammed
	local stages = if freeing
		then QteConfig.kinds.jam
		else Qte.stagesFor(run.kind, step.kind, step.kind == "register" and run.clerkHeld)
	if stages == nil then
		return
	end
	QteService:Begin(player, stages, {
		part = step.part,
		title = step.prompt.ActionText,
		subtitle = step.prompt.ObjectText,
		step = if freeing then "jam" else step.kind,
		difficulty = run.def.difficulty,
	}, function(result: QteService.Result)
		if player.Parent ~= Players then
			return
		end
		fumble(run, player, result.misses)
		local root = if result.ok then mayWork(run, step, player) else nil
		if root == nil then
			return
		end
		if freeing then
			run.jammed = false
			QteService:CancelPart(step.part)
			Notify.send(player, "The drill is running again", "good")
			refreshPrompts(run)
		else
			complete(run, step, player, root, result.perfect)
		end
	end)
end

local function runOf(model: Model): Run?
	for _, run in runs do
		if run.model == model then
			return run
		end
	end
	return nil
end

-- A step another service judges (a car delivered to the garage): marks every step of `kind` done and pays `cash`.
function RobberyService:Complete(model: Model, kind: string, player: Player, cash: number): boolean
	local run = runOf(model)
	if run == nil or run.state ~= "IN_PROGRESS" or not run.robbers[player] then
		return false
	end
	for _, s in run.steps do
		if s.kind == kind then
			if s.done then
				return false
			end
			s.done = true
		end
	end
	pay(run, player, cash)
	refreshPrompts(run)
	finishIfDone(run)
	return true
end

function RobberyService:Abort(model: Model, why: string)
	local run = runOf(model)
	if run then
		finish(run, why)
	end
end

local function setup(model: Model)
	local kind = model:GetAttribute("Kind")
	local def = if type(kind) == "string" then Config.defs[kind] else nil
	if def == nil then
		warn(`[Robbery] {model:GetFullName()}: unknown Kind {tostring(kind)}`)
		return
	end
	local volumes: { BasePart } = {}
	local steps: { StepRec } = {}
	local lasers = {}
	local doors = {}
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		local opensOn = d:GetAttribute("OpensOn")
		if type(opensOn) == "string" then
			table.insert(doors, { part = d, flag = opensOn, transparency = d.Transparency })
		end
		if CollectionService:HasTag(d, "RobberyVolume") then
			table.insert(volumes, d)
		elseif d.Name == "LaserBar" then
			d.CanCollide = false
			d.CanTouch = false
			table.insert(lasers, { part = d, offset = math.rad((d:GetAttribute("Offset") :: number?) or 0) })
		elseif CollectionService:HasTag(d, "RobberyStep") then
			local stepKind = d:GetAttribute("Step")
			local stepDef = if type(stepKind) == "string" then def.steps[stepKind] else nil
			if stepDef == nil then
				continue
			end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
			prompt.ActionText = stepDef.label
			prompt.ObjectText = (model:GetAttribute("Label") :: string?) or def.label
			prompt.HoldDuration = stepDef.hold
			prompt.MaxActivationDistance = def.stepDistance
			prompt.RequiresLineOfSight = false
			if stepDef.alt then
				prompt.KeyboardKeyCode = Enum.KeyCode.E
				prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
				prompt.UIOffset = Vector2.new(0, 80)
			end
			prompt.Parent = d
			table.insert(steps, {
				part = d,
				prompt = prompt,
				kind = stepKind :: string,
				index = (d:GetAttribute("Index") :: number?) or 99,
				done = false,
				transparency = d.Transparency,
				collide = d.CanCollide,
			})
		end
	end
	if #volumes == 0 or #steps == 0 then
		warn(`[Robbery] {model:GetFullName()}: missing volume or steps`)
		return
	end
	table.sort(steps, function(a, b)
		return a.index < b.index
	end)
	local run: Run = {
		model = model,
		kind = kind :: string,
		def = def,
		label = (string.gsub(model.Name, "(%l)(%u)", "%1 %2")),
		volumes = volumes,
		steps = steps,
		state = "OPEN",
		startedAt = 0,
		total = 0,
		robbers = {},
		counted = {},
		flags = {},
		alarm = false,
		drillLeft = nil,
		jamIn = 0,
		jammed = false,
		misses = 0,
		missedAt = 0,
		opensAt = 0,
		closesAt = 0,
		vault = model:FindFirstChild("VaultDoor", true) :: BasePart?,
		doors = doors,
		drillMount = model:FindFirstChild("DrillMount", true) :: BasePart?,
		laserPivot = model:FindFirstChild("LaserPivot", true) :: BasePart?,
		lasers = lasers,
		laserHit = {},
		clerkHeld = false,
		clerkToken = 0,
	}
	for _, s in steps do
		s.prompt.Triggered:Connect(function(player: Player)
			onPrompt(run, s, player)
		end)
	end
	model:SetAttribute("ReopensAt", 0)
	if def.opensEvery then
		run.opensAt = now() + (def.firstOpen or def.opensEvery)
		model:SetAttribute("OpensAt", run.opensAt)
		model:SetAttribute("ClosesAt", 0)
		setState(run, "CLOSED")
	else
		setState(run, "OPEN")
	end
	table.insert(runs, run)
end

-- 1 Hz: openings, closings, time limits, robbers leaving, the drill.
local outSince: { [Run]: number } = {}
local function tick()
	local t = now()
	for _, run in runs do
		local def = run.def
		if def.opensEvery then
			if run.state == "CLOSED" and t >= run.opensAt then
				reset(run)
				run.closesAt = t + def.openFor
				run.opensAt += def.opensEvery
				while run.opensAt <= t do
					run.opensAt += def.opensEvery
				end
				run.model:SetAttribute("ClosesAt", run.closesAt)
				run.model:SetAttribute("OpensAt", run.opensAt)
				setState(run, "OPEN")
				-- Players hear of it on the phone, from nobody in particular (Client.Phone.Apps.Messages).
				print(`[Robbery] {run.label} opened`)
			elseif run.state == "OPEN" and t >= run.closesAt then
				run.model:SetAttribute("ClosesAt", 0)
				setState(run, "CLOSED")
				print(`[Robbery] {run.label} closed`)
			end
		end
		if run.state ~= "IN_PROGRESS" then
			continue
		end
		if os.clock() - run.startedAt > def.timeLimit then
			finish(run, "time up")
			continue
		end
		if run.drillLeft and run.drillMount then
			local near = false
			for player in run.robbers do
				local root = rootOf(player)
				if
					root
					and player.Parent == Players
					and (root.Position - run.drillMount.Position).Magnitude <= Config.DRILL_RANGE
				then
					near = true
				end
			end
			if near and not run.jammed then
				run.drillLeft -= 1
				run.jamIn -= 1
				run.model:SetAttribute("DrillLeft", run.drillLeft)
				if run.drillLeft <= 0 then
					run.drillLeft = nil
					run.model:SetAttribute("DrillLeft", nil)
					run.flags.vault = true
					refreshPrompts(run)
					for player in run.robbers do
						Notify.send(player, "The vault is open!", "good")
					end
				elseif run.jamIn <= 0 then
					run.jamIn = QteConfig.drillJamEvery
					run.jammed = true
					refreshPrompts(run)
					for player in run.robbers do
						Notify.send(player, "The drill jammed! Free it at the vault door", "bad")
					end
				end
			end
		end
		local anyInside = false
		for player in run.robbers do
			if player.Parent == Players and inside(run, player) then
				anyInside = true
			end
		end
		if anyInside then
			outSince[run] = nil
		else
			outSince[run] = outSince[run] or os.clock()
			if os.clock() - outSince[run] >= LEAVE_GRACE then
				outSince[run] = nil
				finish(run, "robbers left")
			end
		end
	end
end

-- 10 Hz: the jewelers' laser grid turns; touching a bar sets the alarm off and hurts.
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local function laserTick()
	local chars = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	overlap.FilterDescendantsInstances = chars
	local angle = (now() % Config.LASER_PERIOD) / Config.LASER_PERIOD * math.pi * 2
	for _, run in runs do
		local pivot = run.laserPivot
		if pivot == nil or #run.lasers == 0 then
			continue
		end
		local live = run.state == "OPEN" or run.state == "IN_PROGRESS"
		for _, bar in run.lasers do
			bar.part.CFrame = CFrame.new(pivot.Position) * CFrame.Angles(0, angle + bar.offset, 0)
			bar.part.Transparency = if live then 0.2 else 1
			if not live then
				continue
			end
			for _, hit in
				Workspace:GetPartBoundsInBox(bar.part.CFrame, bar.part.Size + Vector3.new(0, 0.6, 0.6), overlap)
			do
				local character = hit:FindFirstAncestorOfClass("Model")
				local player = character and Players:GetPlayerFromCharacter(character)
				if
					player
					and player:GetAttribute("Police") ~= true
					and os.clock() - (run.laserHit[player] or 0) >= 1
				then
					run.laserHit[player] = os.clock()
					HealthService:Damage(player, Config.LASER_DAMAGE, "laser", nil)
					if run.state == "OPEN" then
						startRun(run, player)
					end
					enlist(run, player)
					soundAlarm(run)
				end
			end
		end
	end
end

-- A store's clerk is held at gunpoint: its register opens quicker until that run ends or for 120 s; a later call
-- restarts the 120 s.
local CLERK_HELD_SECONDS = 120
function RobberyService:SetClerkHeld(storeModel: Model)
	local run = runOf(storeModel)
	if run == nil then
		return
	end
	run.clerkHeld = true
	run.clerkToken += 1
	local token = run.clerkToken
	task.delay(CLERK_HELD_SECONDS, function()
		if run.clerkToken == token then
			run.clerkHeld = false
		end
	end)
end

-- Debug and tests: the run state of every robbery.
function RobberyService:GetRuns(): {
	{
		id: string,
		state: string,
		total: number,
		alarm: boolean,
		flags: { [string]: boolean },
	}
}
	local list = {}
	for _, run in runs do
		table.insert(
			list,
			{ id = run.model.Name, state = run.state, total = run.total, alarm = run.alarm, flags = run.flags }
		)
	end
	return list
end

-- Debug: open a scheduled robbery now.
function RobberyService:DebugOpen(id: string)
	for _, run in runs do
		if run.model.Name == id and run.state == "CLOSED" then
			run.opensAt = now()
		end
	end
	tick()
end

-- Debug: a player presses the first prompt on offer of this step kind, with every check a real press gets.
function RobberyService:DebugPress(id: string, kind: string, player: Player): boolean
	for _, run in runs do
		if run.model.Name ~= id then
			continue
		end
		for _, s in run.steps do
			if s.kind == kind and workable(run, s) then
				onPrompt(run, s, player)
				return true
			end
		end
	end
	return false
end

-- Debug: a player finishes the first step on offer of this kind without its quick-time event.
function RobberyService:DebugTake(id: string, kind: string, player: Player): boolean
	for _, run in runs do
		if run.model.Name ~= id then
			continue
		end
		for _, s in run.steps do
			local root = if s.kind == kind then mayWork(run, s, player) else nil
			if root then
				complete(run, s, player, root, false)
				return true
			end
		end
	end
	return false
end

-- Debug: finish the drill now.
function RobberyService:DebugDrill(id: string)
	for _, run in runs do
		if run.model.Name == id and run.drillLeft then
			run.drillLeft = 1
			run.jammed = false
			refreshPrompts(run)
		end
	end
end

function RobberyService:Start()
	for _, model in CollectionService:GetTagged("Robbery") do
		if model:IsA("Model") then
			setup(model)
		end
	end
	print(`[Robbery] {#runs} robberies ready`)
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, run in runs do
			run.laserHit[player] = nil
			run.robbers[player] = nil
			run.counted[player] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			laserTick()
		end
	end)
end

return RobberyService
