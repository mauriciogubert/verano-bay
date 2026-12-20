--!strict
-- Robberies (GAME_PROMPT 7.7): one state machine for every model tagged Robbery.
--   always open:  OPEN --(first step)--> IN_PROGRESS --(done / robbers left / time up)--> COOLDOWN --> OPEN
--   scheduled:    CLOSED --(timer)--> OPEN --> IN_PROGRESS --> CLOSED (also when openFor runs out)
-- Steps are ProximityPrompts on the model's RobberyStep parts (Config/Robberies says
-- which are offered when). The server checks the state, the order, the distance, the
-- team and that the robber stayed inside the robbery volume for the whole hold.
-- Payouts go into bags, never banked cash, split evenly with the robber's crew members
-- inside the volume.
--
-- Bank: the keypad starts a timing hack owned by the server (the client only shows it
-- and sends BankHack on a click); 3 hits offer the drill, which runs 60 s while a robber
-- stays within 40 studs, then the vault door opens. Jewelers: smash the glass (alarm
-- now) or pick the back door (alarm in 20 s); a laser grid turns in the back room.
--
-- Model attributes for clients: State, ReopensAt, OpensAt, ClosesAt (server time),
-- StepsLeft, DrillLeft (s).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Robberies)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local BagService = require(script.Parent.BagService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local Zones = require(script.Parent.Parent.Util.Zones)

local Hack = Config.Hack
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
type HackRun = { player: Player, start: number, hits: number, lockedUntil: number, lastPass: number }
type Run = {
	model: Model,
	def: any, -- Config.Robberies Robbery
	label: string,
	volume: BasePart,
	steps: { StepRec },
	state: string,
	startedAt: number,
	total: number,
	robbers: { [Player]: boolean },
	paidXp: { [Player]: boolean },
	holds: { [ProximityPrompt]: { [Player]: number } },
	flags: { [string]: boolean },
	alarm: boolean,
	hack: HackRun?,
	drillLeft: number?,
	opensAt: number,
	closesAt: number,
	vault: BasePart?,
	drillMount: BasePart?,
	laserPivot: BasePart?,
	lasers: { { part: BasePart, offset: number } },
	laserHit: { [Player]: number },
	holdMult: number, -- register hold multiplier (clerk at gunpoint)
	holdToken: number,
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
	return root ~= nil and Zones.contains(run.volume, root.Position)
end

local function stepOpen(run: Run, s: StepRec): boolean
	if run.state ~= "OPEN" and run.state ~= "IN_PROGRESS" or s.done then
		return false
	end
	local def = run.def.steps[s.kind]
	if def.gate and not run.flags[def.gate] then
		return false
	end
	if s.kind == "keypad" and run.hack ~= nil then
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

local function refreshPrompts(run: Run)
	local left = 0
	for _, s in run.steps do
		s.prompt.Enabled = stepOpen(run, s)
		local vanish = run.def.steps[s.kind].vanish and s.done
		s.part.Transparency = if vanish then 1 else s.transparency
		s.part.CanCollide = if vanish then false else s.collide
		if not settled(run, s) and s.kind ~= "keypad" and s.kind ~= "drill" then
			left += 1
		end
	end
	run.model:SetAttribute("StepsLeft", left)
	if run.vault then
		run.vault.Transparency = if run.flags.vault then 0.85 else 0
		run.vault.CanCollide = not run.flags.vault
	end
end

local function setState(run: Run, state: string)
	run.state = state
	run.model:SetAttribute("State", state)
	refreshPrompts(run)
end

-- Seconds a step has to be held: the register is faster while its clerk is at gunpoint.
local function holdOf(run: Run, s: StepRec): number
	local hold = run.def.steps[s.kind].hold
	return if s.kind == "register" then hold * run.holdMult else hold
end

local function applyHolds(run: Run)
	for _, s in run.steps do
		s.prompt.HoldDuration = holdOf(run, s)
	end
end

local function endHack(run: Run)
	local h = run.hack
	run.hack = nil
	if h and h.player.Parent == Players then
		Net.fireClient("HackState", h.player, false, 0, 0)
	end
end

local function reset(run: Run)
	for _, s in run.steps do
		s.done = false
	end
	endHack(run)
	run.robbers = {}
	run.paidXp = {}
	run.flags = {}
	run.alarm = false
	run.drillLeft = nil
	run.model:SetAttribute("DrillLeft", nil)
end

local function finish(run: Run, why: string)
	if run.state ~= "IN_PROGRESS" then
		return
	end
	endHack(run)
	run.holdToken += 1
	run.holdMult = 1
	applyHolds(run)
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
		Notify.all(`{run.label} is open`, "info")
	end)
end

local function heatAll(run: Run)
	for player in run.robbers do
		if player.Parent == Players and inside(run, player) then
			local root = rootOf(player)
			HeatService:Crime(player, run.def.heat, if root then root.Position else nil)
		end
	end
end

local function soundAlarm(run: Run)
	if run.alarm or run.state ~= "IN_PROGRESS" then
		return
	end
	run.alarm = true
	Notify.all(`{run.label} alarm!`, "heat")
	heatAll(run)
	for player in run.robbers do
		Analytics.robbery(player, 2, run.model.Name)
	end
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

local function pay(run: Run, player: Player, cash: number)
	local members = crewInside(run, player)
	local each, mine = Hack.split(cash, #members)
	for i, p in members do
		if not run.robbers[p] then
			Analytics.robbery(p, 1, run.model.Name)
		end
		run.robbers[p] = true
		local xp = if run.paidXp[p] then 0 else run.def.xp
		run.paidXp[p] = true
		local amount = if i == 1 then mine else each
		if amount > 0 or xp > 0 then
			local added = BagService:Add(p, amount, xp, xp > 0)
			if amount > 0 then
				Notify.send(p, `+${added}` .. (if added < amount then " (bag full)" else ""), "good")
				Analytics.robbery(p, 3, run.model.Name)
				Analytics.onboarding(p, 2)
			end
		end
	end
end

local function startRun(run: Run, player: Player)
	run.startedAt = os.clock()
	run.total = rng:NextInteger(run.def.payout[1], run.def.payout[2])
	setState(run, "IN_PROGRESS")
	Notify.all(`{run.label} is being robbed!`, "heat")
	print(`[Robbery] {run.label} started by {player.Name}`)
end

local function startHack(run: Run, player: Player)
	run.hack = { player = player, start = now(), hits = 0, lockedUntil = 0, lastPass = -1 }
	Net.fireClient("HackState", player, true, run.hack.start, 0)
	refreshPrompts(run)
end

local function onHack(player: Player)
	for _, run in runs do
		local h = run.hack
		if h == nil or h.player ~= player then
			continue
		end
		local t = now()
		if t < h.lockedUntil then
			return
		end
		if
			not inside(run, player)
			or player:GetAttribute("Downed") == true
			or player:GetAttribute("Jailed") == true
			or player:GetAttribute("Police") == true
		then
			endHack(run)
			refreshPrompts(run)
			return
		end
		-- One hit per pass of the marker through the zone (half a period).
		local pass = math.floor((t - h.start) / (Hack.period / 2))
		if pass == h.lastPass then
			return
		end
		if Hack.isHit(t - h.start) then
			h.hits += 1
			h.lastPass = pass
			if h.hits >= Hack.hitsNeeded then
				run.flags.hack = true
				for _, s in run.steps do
					if s.kind == "keypad" then
						s.done = true
					end
				end
				endHack(run)
				run.robbers[player] = true
				Notify.send(player, "Keypad hacked. Set the drill!", "good")
				refreshPrompts(run)
				return
			end
		else
			h.lockedUntil = t + Hack.lockSeconds
			Notify.send(player, `Missed! Locked for {Hack.lockSeconds} s`, "bad")
		end
		Net.fireClient("HackState", player, true, h.start, h.hits, h.lockedUntil)
		return
	end
end

local function onStep(run: Run, step: StepRec, player: Player)
	local began = run.holds[step.prompt][player]
	run.holds[step.prompt][player] = nil
	if not stepOpen(run, step) then
		return
	end
	local stepDef = run.def.steps[step.kind]
	if began == nil or os.clock() - began < holdOf(run, step) * 0.9 then
		return -- the hold didn't run on the server
	end
	local root = rootOf(player)
	if root == nil or player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return
	end
	if player:GetAttribute("Police") == true then
		Notify.send(player, "Cops can't rob", "bad")
		return
	end
	if (root.Position - step.part.Position).Magnitude > run.def.stepDistance + 2 or not inside(run, player) then
		return
	end
	player:SetAttribute("Passive", false)

	if run.state == "OPEN" then
		startRun(run, player)
	end
	if not run.robbers[player] then
		Analytics.robbery(player, 1, run.model.Name)
	end
	run.robbers[player] = true

	if step.kind == "keypad" then
		startHack(run, player)
		return
	end

	step.done = true
	if stepDef.alarm == 0 then
		soundAlarm(run)
	elseif stepDef.alarm then
		task.delay(stepDef.alarm, function()
			soundAlarm(run)
		end)
	end
	if run.alarm then
		HeatService:Crime(player, run.def.heat, root.Position)
	end
	if step.kind == "drill" then
		run.drillLeft = Config.DRILL_SECONDS
		run.model:SetAttribute("DrillLeft", Config.DRILL_SECONDS)
		Notify.send(player, `Drilling: stay within {Config.DRILL_RANGE} studs`, "info")
	end
	local cash = stepDef.cash or math.floor(run.total * (stepDef.share or 0) + 0.5)
	pay(run, player, cash)
	refreshPrompts(run)

	local allDone = true
	for _, s in run.steps do
		if not settled(run, s) then
			allDone = false
		end
	end
	if allDone then
		finish(run, "cleaned out")
	end
end

local function setup(model: Model)
	local kind = model:GetAttribute("Kind")
	local def = if type(kind) == "string" then Config.defs[kind] else nil
	if def == nil then
		warn(`[Robbery] {model:GetFullName()}: unknown Kind {tostring(kind)}`)
		return
	end
	local volume: BasePart? = nil
	local steps: { StepRec } = {}
	local lasers = {}
	for _, d in model:GetDescendants() do
		if not d:IsA("BasePart") then
			continue
		end
		if CollectionService:HasTag(d, "RobberyVolume") then
			volume = d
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
			prompt.ActionText = stepDef.label
			prompt.ObjectText = (model:GetAttribute("Label") :: string?) or def.label
			prompt.HoldDuration = stepDef.hold
			prompt.MaxActivationDistance = def.stepDistance
			prompt.RequiresLineOfSight = false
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
	if volume == nil or #steps == 0 then
		warn(`[Robbery] {model:GetFullName()}: missing volume or steps`)
		return
	end
	table.sort(steps, function(a, b)
		return a.index < b.index
	end)
	local run: Run = {
		model = model,
		def = def,
		label = (string.gsub(model.Name, "(%l)(%u)", "%1 %2")),
		volume = volume :: BasePart,
		steps = steps,
		state = "OPEN",
		startedAt = 0,
		total = 0,
		robbers = {},
		paidXp = {},
		holds = {},
		flags = {},
		alarm = false,
		hack = nil,
		drillLeft = nil,
		opensAt = 0,
		closesAt = 0,
		vault = model:FindFirstChild("VaultDoor", true) :: BasePart?,
		drillMount = model:FindFirstChild("DrillMount", true) :: BasePart?,
		laserPivot = model:FindFirstChild("LaserPivot", true) :: BasePart?,
		lasers = lasers,
		laserHit = {},
		holdMult = 1,
		holdToken = 0,
	}
	for _, s in steps do
		run.holds[s.prompt] = {}
		s.prompt.PromptButtonHoldBegan:Connect(function(player: Player)
			run.holds[s.prompt][player] = os.clock()
		end)
		s.prompt.PromptButtonHoldEnded:Connect(function(player: Player)
			-- Triggered fires before HoldEnded, so a finished hold was already handled.
			task.defer(function()
				run.holds[s.prompt][player] = nil
			end)
		end)
		s.prompt.Triggered:Connect(function(player: Player)
			onStep(run, s, player)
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
				Notify.all(`{run.label} is open for {def.openFor // 60} min`, "info")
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
		local h = run.hack
		if h and (h.player.Parent ~= Players or not inside(run, h.player)) then
			endHack(run)
			refreshPrompts(run)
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
			if near then
				run.drillLeft -= 1
				run.model:SetAttribute("DrillLeft", run.drillLeft)
				if run.drillLeft <= 0 then
					run.drillLeft = nil
					run.model:SetAttribute("DrillLeft", nil)
					run.flags.vault = true
					refreshPrompts(run)
					for player in run.robbers do
						Notify.send(player, "The vault is open!", "good")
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
					run.robbers[player] = true
					soundAlarm(run)
				end
			end
		end
	end
end

-- Scales the register's hold time for one store (a clerk held at gunpoint). It resets
-- when that run ends and after 120 s; a later call restarts the 120 s.
local HOLD_MULTIPLIER_SECONDS = 120
function RobberyService:SetHoldMultiplier(storeModel: Model, mult: number)
	for _, run in runs do
		if run.model ~= storeModel then
			continue
		end
		run.holdMult = math.clamp(mult, 0.1, 1)
		run.holdToken += 1
		local token = run.holdToken
		applyHolds(run)
		task.delay(HOLD_MULTIPLIER_SECONDS, function()
			if run.holdToken == token then
				run.holdMult = 1
				applyHolds(run)
			end
		end)
	end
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

-- Debug: finish the drill now.
function RobberyService:DebugDrill(id: string)
	for _, run in runs do
		if run.model.Name == id and run.drillLeft then
			run.drillLeft = 1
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
	Net.onServerEvent("BankHack", onHack)
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, run in runs do
			run.laserHit[player] = nil
			run.robbers[player] = nil
			run.paidXp[player] = nil
			for _, holders in run.holds do
				holders[player] = nil
			end
			if run.hack and run.hack.player == player then
				endHack(run)
				refreshPrompts(run)
			end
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
