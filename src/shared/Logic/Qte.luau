--!strict
-- Quick-time events, pure. Server and client build the same plan from the same seed; the client plays it through a Run
-- and sends its timed inputs, the server replays them through its own Run and trusts only that.
--   plan = Qte.build(kindOrStages, seed, windowMul, difficulty)
--   run  = Qte.newRun(plan); Qte.input(run, t, key, down); Qte.advance(run, t)
--   Qte.judge(plan, inputs) -> { ok, misses, perfects, perfect, time, valid }
-- Times are seconds from the start of the event and never go backwards. Everything that moves is either a function of
-- time or stepped in fixed ticks, so a replay ends exactly where the live run did.

local Config = require("../Config/Qte")

export type Stage = { kind: string, limit: number, min: number, marks: number, [string]: any }
export type Plan = { stages: { Stage }, lives: number, limit: number, min: number, marks: number }
export type Input = { t: number, key: string, down: boolean }
export type Event = { t: number, what: string, index: number } -- what: "hit" | "perfect" | "miss"
export type Run = {
	plan: Plan,
	t: number,
	stage: number, -- index of the live (or next) stage
	at: number, -- when the live stage began
	nextAt: number,
	s: any, -- live stage state; nil between stages
	held: { [string]: boolean },
	misses: number,
	hits: number,
	perfects: number,
	done: boolean,
	ok: boolean,
	time: number, -- when it finished
	log: { Event }, -- for the view
}
export type Verdict = { ok: boolean, misses: number, perfects: number, perfect: boolean, time: number, valid: boolean }

local Qte = {}

local TICK = 1 / 60
local MASH_GAP = 0.045 -- faster presses than this are not a finger
local BOUNCE = 0.12 -- a second press this soon after a ring resolved is ignored
local LOCK = 0.25 -- after a wrong press
local RING_KEYS = { "E", "E", "E", "F", "Q", "R" }
local COMBO_KEYS = { "W", "A", "S", "D" }

Qte.RING_APPROACH = 0.62 -- seconds a ring takes to close
Qte.MAX_INPUTS = 240
Qte.MAX_CHARS = 2400 -- of an encoded input list
Qte.keys = {} :: { [string]: boolean }
for _, key in { "E", "F", "Q", "R", "W", "A", "S", "D", "1", "2", "3", "4" } do
	Qte.keys[key] = true
end

-- Building ---------------------------------------------------------------------------------------

-- The stages of a robbery step, nil when it has none. calm: the clerk is at gunpoint.
function Qte.stagesFor(robbery: string, step: string, calm: boolean?): { Config.StageSpec }?
	local own = Config.robberies[robbery]
	local list = (own and own[step]) or Config.kinds[step]
	if list == nil or not calm then
		return list
	end
	local short = {}
	for _, spec in list do
		if not spec.calm then
			table.insert(short, spec)
		end
	end
	return if #short > 0 then short else list
end

local builders: { [string]: (spec: any, rng: Random, good: number, perfect: number, level: number) -> Stage } = {}

local function count(spec: any, rng: Random, least: number): number
	local n = spec.n or { least, least }
	return math.max(1, rng:NextInteger(n[1], n[2]))
end

-- Marks a sweeping marker has to be stopped on. centre is a range of track positions, sweep of crossing times.
local function sweeps(
	kind: string,
	n: number,
	rng: Random,
	good: number,
	perfect: number,
	centre: { number },
	sweep: { number }
): Stage
	local marks = {}
	local limit, min = 0, 0
	for i = 1, n do
		local narrow = 0.86 ^ (i - 1)
		local g = good * Config.barShare * narrow
		local time = rng:NextNumber(sweep[1], sweep[2])
		local w = g / time
		local c = rng:NextNumber(centre[1], centre[2])
		c = math.min(math.max(c, (Config.read + g) / time), 1 - w - 0.02)
		marks[i] = { c = c, good = g, perfect = math.min(perfect * Config.barShare * narrow, g), sweep = time }
		limit += time * 4 + BOUNCE
		min += c * time - g
	end
	return { kind = kind, key = "E", list = marks, limit = limit, min = min, marks = n }
end

function builders.bar(spec, rng, good, perfect, level)
	local quick = 1 - 0.04 * (level - 1)
	return sweeps("bar", count(spec, rng, 1), rng, good, perfect, { 0.42, 0.8 }, { 1.25 * quick, 1.55 * quick })
end

function builders.pins(spec, rng, good, perfect, level)
	local quick = 1 - 0.04 * (level - 1)
	return sweeps("pins", count(spec, rng, 3), rng, good, perfect, { 0.7, 0.7 }, { 1.05 * quick, 1.45 * quick })
end

function builders.rings(spec, rng, good, perfect, level)
	local n = count(spec, rng, 2)
	local rings = {}
	local due = Qte.RING_APPROACH
	local lastX, lastY = 0, 0
	for i = 1, n do
		if i > 1 then
			due += math.max(2 * good + 0.04, rng:NextNumber(0.46, 0.58) * (1 - 0.04 * (level - 1)))
		end
		-- A new spot in the middle of the screen, clear of the last one.
		local x, y = 0.5, 0.5
		for _ = 1, 12 do
			x, y = rng:NextNumber(0.28, 0.72), rng:NextNumber(0.3, 0.66)
			if i == 1 or math.abs(x - lastX) + math.abs(y - lastY) > 0.24 then
				break
			end
		end
		lastX, lastY = x, y
		rings[i] =
			{ key = RING_KEYS[rng:NextInteger(1, #RING_KEYS)], x = x, y = y, due = due, show = due - Qte.RING_APPROACH }
	end
	return {
		kind = "rings",
		list = rings,
		good = good,
		perfect = perfect,
		need = math.ceil(n / 2),
		limit = due + good,
		min = due - good,
		marks = n,
	}
end

function builders.mash(spec, rng, _good, _perfect, level)
	local n = count(spec, rng, 8) + (level - 1) // 2
	return { kind = "mash", key = "E", count = n, limit = 1 + n * 0.32, min = n * MASH_GAP, marks = 1 }
end

function builders.combo(spec, rng, _good, _perfect, level)
	local n = count(spec, rng, 4)
	local keys = {}
	for i = 1, n do
		keys[i] = COMBO_KEYS[rng:NextInteger(1, 4)]
	end
	return { kind = "combo", keys = keys, limit = 1.4 + n * (0.75 - 0.03 * (level - 1)), min = 0, marks = 1 }
end

function builders.dial(spec, rng, good, perfect, level)
	local n = count(spec, rng, 3)
	local speed = 30 * (1 + 0.06 * (level - 1))
	local targets = {}
	local pos, dir = 0, 1
	local travel = 0
	for i = 1, n do
		local step = rng:NextInteger(22, 46)
		pos += dir * step
		travel += step
		targets[i] = { at = pos, dir = dir }
		dir = -dir
	end
	return {
		kind = "dial",
		list = targets,
		speed = speed,
		tol = good * speed,
		fine = perfect * speed,
		limit = travel / speed + 2.6 * n + 1.5,
		min = math.max(0, (travel - 2 * n * good * speed) / speed),
		marks = n,
	}
end

function builders.wires(spec, rng, _good, _perfect, level)
	local n = math.min(4, count(spec, rng, 4))
	local order = {}
	for i = 1, n do
		order[i] = i
	end
	rng:Shuffle(order)
	local flash = 0.42 - 0.03 * (level - 1)
	return {
		kind = "wires",
		order = order,
		flash = flash,
		show = flash * n,
		limit = flash * n + 2 + n * 0.9,
		min = flash * n,
		marks = 1,
	}
end

function builders.heat(spec, rng, good, _perfect, level)
	local need = spec.need or 2
	local rise = rng:NextNumber(0.62, 0.78) * (1 + 0.05 * (level - 1))
	local top = 0.86
	local low = math.clamp(top - good * 1.5, 0.3, 0.72)
	return {
		kind = "heat",
		key = "E",
		need = need,
		rise = rise,
		fall = rise * 0.7,
		low = low,
		top = top,
		red = 0.93,
		limit = need * 2.5 + 5,
		min = need + low / rise,
		marks = 1,
	}
end

function builders.steady(spec, rng, good, _perfect, level)
	local need = spec.need or 3.5
	return {
		kind = "steady",
		need = need,
		zone = math.clamp(good * 1.7, 0.2, 0.62),
		push = 1.15,
		pull = if rng:NextInteger(0, 1) == 0 then -0.32 else 0.32, -- one way, so it never stays put by itself
		drift = 0.42 + 0.04 * (level - 1),
		a = rng:NextNumber(1.3, 2),
		b = rng:NextNumber(2.6, 3.6),
		pa = rng:NextNumber(0, math.pi * 2),
		pb = rng:NextNumber(0, math.pi * 2),
		limit = need * 2.5 + 4,
		min = need,
		marks = 1,
	}
end

function Qte.build(
	kindOrStages: string | { Config.StageSpec },
	seed: number,
	windowMul: number?,
	difficulty: number?
): Plan
	local specs = if type(kindOrStages) == "string" then Config.kinds[kindOrStages] else kindOrStages
	assert(specs, `no quick-time event for {tostring(kindOrStages)}`)
	local rng = Random.new(seed)
	local level = math.clamp(math.floor(difficulty or 1), 1, 5)
	local mul = math.clamp(windowMul or 1, Config.windowMul[1], Config.windowMul[2])
	local scale = mul * (1 - Config.difficultyShrink * (level - 1))
	local stages: { Stage } = {}
	local limit, min, marks = Config.lead, Config.lead, 0
	for i, given in specs do
		local spec: any = given
		if spec.kind == "pick" then
			local total = 0
			for _, option in spec.of do
				total += option[1]
			end
			local roll = rng:NextInteger(1, total)
			for _, option in spec.of do
				roll -= option[1]
				if roll <= 0 then
					spec = option[2]
					break
				end
			end
		end
		local stage = builders[spec.kind](spec, rng, Config.good * scale, Config.perfect * scale, level)
		stages[i] = stage
		local gap = if i > 1 then Config.gap else 0
		limit += stage.limit + gap
		min += stage.min + gap
		marks += stage.marks
	end
	return {
		stages = stages,
		lives = if marks >= 4 or #stages >= 2 then 2 else 1,
		limit = limit,
		min = min,
		marks = marks,
	}
end

-- Playing ----------------------------------------------------------------------------------------

function Qte.newRun(plan: Plan): Run
	return {
		plan = plan,
		t = 0,
		stage = 1,
		at = 0,
		nextAt = Config.lead,
		s = nil,
		held = {},
		misses = 0,
		hits = 0,
		perfects = 0,
		done = false,
		ok = false,
		time = 0,
		log = {},
	}
end

local function finish(run: Run, t: number, ok: boolean)
	run.done, run.ok, run.time = true, ok, t
end

local function hit(run: Run, t: number, index: number, perfect: boolean)
	run.hits += 1
	if perfect then
		run.perfects += 1
	end
	table.insert(run.log, { t = t, what = if perfect then "perfect" else "hit", index = index })
end

local function miss(run: Run, t: number, index: number)
	run.misses += 1
	table.insert(run.log, { t = t, what = "miss", index = index })
	if run.misses > run.plan.lives then
		finish(run, t, false)
	end
end

-- Out of time: a mistake, and the end.
local function timeout(run: Run, t: number, index: number)
	miss(run, t, index)
	finish(run, t, false)
end

local function endStage(run: Run, t: number)
	run.s = nil
	if run.stage >= #run.plan.stages then
		finish(run, t, true)
	else
		run.stage += 1
		run.nextAt = t + Config.gap
	end
end

-- Marker position on its track [0, 1], `t` seconds after it set off.
function Qte.sweepAt(sweep: number, t: number): number
	local phase = (math.max(0, t) / sweep) % 2
	return if phase <= 1 then phase else 2 - phase
end

-- Where the steady marker is being pushed, `t` seconds into the stage.
function Qte.driftAt(stage: Stage, t: number): number
	return stage.pull + stage.drift * (0.7 * math.sin(stage.a * t + stage.pa) + 0.5 * math.sin(stage.b * t + stage.pb))
end

type Kind = {
	open: (stage: Stage, at: number) -> any,
	step: (run: Run, stage: Stage, s: any, t: number) -> (), -- everything that happens by itself up to t
	press: (run: Run, stage: Stage, s: any, t: number, key: string) -> (),
	release: ((run: Run, stage: Stage, s: any, t: number, key: string) -> ())?,
}

local sweepKind: Kind = {
	open = function(_stage, at)
		return { i = 1, from = at, lock = 0 }
	end,
	step = function(run, stage, s, t)
		local mark = stage.list[s.i]
		if t > s.from + mark.sweep * 4 then
			timeout(run, s.from + mark.sweep * 4, s.i)
		end
	end,
	press = function(run, stage, s, t, key)
		if key ~= stage.key or t < s.from or t < s.lock then
			return
		end
		local mark = stage.list[s.i]
		local off = math.abs(Qte.sweepAt(mark.sweep, t - s.from) - mark.c) * mark.sweep
		if off > mark.good then
			s.lock = t + LOCK
			miss(run, t, s.i)
			return
		end
		hit(run, t, s.i, off <= mark.perfect)
		if s.i >= #stage.list then
			endStage(run, t)
		else
			s.i += 1
			s.from = t + BOUNCE
		end
	end,
}

local function resolveRing(run: Run, stage: Stage, s: any, t: number)
	if run.done then
		return
	end
	s.i += 1
	s.last = t
	if s.i > #stage.list then
		if s.hits >= stage.need then
			endStage(run, t)
		else
			finish(run, t, false)
		end
	end
end

local ringKind: Kind = {
	open = function(_stage, _at)
		return { i = 1, hits = 0, last = -1, results = {} }
	end,
	step = function(run, stage, s, t)
		while not run.done and s.i <= #stage.list do
			local over = run.at + stage.list[s.i].due + stage.good
			if t <= over then
				return
			end
			s.results[s.i] = false
			miss(run, over, s.i)
			resolveRing(run, stage, s, over)
		end
	end,
	press = function(run, stage, s, t, key)
		local ring = stage.list[s.i]
		if t < run.at + ring.show or t - s.last < BOUNCE then
			return
		end
		local off = math.abs(t - run.at - ring.due)
		local good = key == ring.key and off <= stage.good
		s.results[s.i] = good
		if good then
			s.hits += 1
			hit(run, t, s.i, off <= stage.perfect)
		else
			miss(run, t, s.i)
		end
		resolveRing(run, stage, s, t)
	end,
}

local function limitStep(run: Run, stage: Stage, s: any, t: number)
	if t > run.at + stage.limit then
		timeout(run, run.at + stage.limit, s.i)
	end
end

local mashKind: Kind = {
	open = function(_stage, _at)
		return { i = 1, n = 0, last = -1 }
	end,
	step = limitStep,
	press = function(run, stage, s, t, key)
		if key ~= stage.key or t - s.last < MASH_GAP then
			return
		end
		s.last = t
		s.n += 1
		if s.n >= stage.count then
			hit(run, t, 1, t - run.at <= stage.limit * 0.7)
			endStage(run, t)
		end
	end,
}

-- Keys in an order: the combo row and the wires.
local function sequence(
	keysOf: (stage: Stage) -> { any },
	opensAfter: (stage: Stage) -> number,
	allowed: (key: string) -> boolean
): Kind
	return {
		open = function(_stage, _at)
			return { i = 1, lock = 0, clean = true }
		end,
		step = limitStep,
		press = function(run, stage, s, t, key)
			if not allowed(key) or t < s.lock or t < run.at + opensAfter(stage) then
				return
			end
			local keys = keysOf(stage)
			if key ~= tostring(keys[s.i]) then
				s.lock = t + LOCK
				s.clean = false
				miss(run, t, s.i)
				return
			end
			s.i += 1
			if s.i > #keys then
				hit(
					run,
					t,
					#keys,
					s.clean and t - run.at <= opensAfter(stage) + (stage.limit - opensAfter(stage)) * 0.7
				)
				endStage(run, t)
			end
		end,
	}
end

-- Runs fn once per whole tick up to t (or the stage's limit). fn returns true once the stage is over.
local function ticks(run: Run, stage: Stage, s: any, t: number, fn: (at: number) -> boolean)
	while true do
		local at = run.at + (s.tick + 1) * TICK
		if at > run.at + stage.limit then
			if t > run.at + stage.limit then
				timeout(run, run.at + stage.limit, s.i)
			end
			return
		end
		if at > t then
			return
		end
		s.tick += 1
		if fn(at) or run.done then
			return
		end
	end
end

local dialKind: Kind = {
	open = function(_stage, _at)
		return { i = 1, tick = 0, pos = 0, over = false }
	end,
	step = function(run, stage, s, t)
		local turn = (if run.held.D then 1 else 0) - (if run.held.A then 1 else 0)
		ticks(run, stage, s, t, function(at)
			s.pos += turn * stage.speed * TICK
			local target = stage.list[s.i]
			if turn == target.dir and not s.over and (s.pos - target.at) * target.dir > stage.tol then
				s.over = true -- one mistake per number, then the player may turn back to it
				miss(run, at, s.i)
			end
			return false
		end)
	end,
	press = function() end,
	release = function(run, stage, s, t, key)
		if key ~= "A" and key ~= "D" then
			return
		end
		local target = stage.list[s.i]
		local off = math.abs(s.pos - target.at)
		if off <= stage.tol then
			hit(run, t, s.i, not s.over and off <= stage.fine)
			s.i += 1
			s.over = false
			if s.i > #stage.list then
				endStage(run, t)
			end
		end
	end,
}

local heatKind: Kind = {
	open = function(_stage, _at)
		return { i = 1, tick = 0, temp = 0, progress = 0, jam = 0, clean = true }
	end,
	step = function(run, stage, s, t)
		ticks(run, stage, s, t, function(at)
			if at < s.jam then
				s.temp = math.max(0.3, s.temp - 1.2 * TICK)
				return false
			end
			s.temp = math.clamp(s.temp + (if run.held[stage.key] then stage.rise else -stage.fall) * TICK, 0, 1)
			if s.temp >= stage.red then
				s.jam = at + 0.7
				s.clean = false
				miss(run, at, 1)
				return false
			end
			if s.temp >= stage.low then
				s.progress += TICK
				if s.progress >= stage.need then
					hit(run, at, 1, s.clean and at - run.at <= stage.min * 1.5 + 0.5)
					endStage(run, at)
					return true
				end
			end
			return false
		end)
	end,
	press = function() end,
}

local steadyKind: Kind = {
	open = function(_stage, _at)
		return { i = 1, tick = 0, x = 0, progress = 0, slip = 0, worst = 0, clean = true }
	end,
	step = function(run, stage, s, t)
		local push = (if run.held.D then 1 else 0) - (if run.held.A then 1 else 0)
		ticks(run, stage, s, t, function(at)
			if at < s.slip then
				s.x *= 0.85 -- it slipped: back to the middle, nothing counts meanwhile
				return false
			end
			local ease = math.min(1, (at - run.at) / Config.read) -- the drift builds up while the player reads
			s.x += (Qte.driftAt(stage, at - run.at) * ease + push * stage.push) * TICK
			if math.abs(s.x) > stage.zone then
				s.slip = at + 0.5
				s.clean = false
				miss(run, at, 1)
				return false
			end
			s.worst = math.max(s.worst, math.abs(s.x) / stage.zone)
			s.progress += TICK
			if s.progress >= stage.need then
				hit(run, at, 1, s.clean and s.worst <= 0.85)
				endStage(run, at)
				return true
			end
			return false
		end)
	end,
	press = function() end,
}

local kinds: { [string]: Kind } = {
	bar = sweepKind,
	pins = sweepKind,
	rings = ringKind,
	mash = mashKind,
	combo = sequence(function(stage)
		return stage.keys
	end, function()
		return 0
	end, function(key)
		return key == "W" or key == "A" or key == "S" or key == "D"
	end),
	wires = sequence(function(stage)
		return stage.order
	end, function(stage)
		return stage.show
	end, function(key)
		return tonumber(key) ~= nil
	end),
	dial = dialKind,
	heat = heatKind,
	steady = steadyKind,
}

-- Brings a run up to time t.
function Qte.advance(run: Run, t: number)
	while not run.done do
		if run.s == nil then
			if t < run.nextAt then
				break
			end
			run.at = run.nextAt
			run.s = kinds[run.plan.stages[run.stage].kind].open(run.plan.stages[run.stage], run.at)
		end
		local s = run.s
		local stage = run.plan.stages[run.stage]
		kinds[stage.kind].step(run, stage, s, t)
		if run.s == s then
			break -- still in the same stage
		end
	end
	run.t = math.max(run.t, t)
end

function Qte.input(run: Run, t: number, key: string, down: boolean)
	t = math.max(t, run.t)
	Qte.advance(run, t)
	run.held[key] = down
	if run.done or run.s == nil then
		return
	end
	local stage = run.plan.stages[run.stage]
	local kind = kinds[stage.kind]
	if down then
		kind.press(run, stage, run.s, t, key)
	elseif kind.release then
		kind.release(run, stage, run.s, t, key)
	end
end

-- Judging ----------------------------------------------------------------------------------------

-- partial: the player dropped out, so only what happened up to the last input counts.
function Qte.judge(plan: Plan, inputs: any, partial: boolean?): Verdict
	local bad: Verdict = { ok = false, misses = 0, perfects = 0, perfect = false, time = 0, valid = false }
	if type(inputs) ~= "table" or #inputs > Qte.MAX_INPUTS then
		return bad
	end
	local last = 0
	for _, input in inputs do
		if type(input) ~= "table" then
			return bad
		end
		local t = input.t
		if type(t) ~= "number" or t ~= t or t < last or t > plan.limit + 1 then
			return bad
		end
		if type(input.key) ~= "string" or not Qte.keys[input.key] or type(input.down) ~= "boolean" then
			return bad
		end
		last = t
	end
	local run = Qte.newRun(plan)
	for _, input in inputs do
		Qte.input(run, input.t, input.key, input.down)
	end
	if not partial then
		Qte.advance(run, math.huge)
	end
	return {
		ok = run.ok,
		misses = run.misses,
		perfects = run.perfects,
		perfect = run.ok and run.misses == 0 and run.perfects == plan.marks,
		time = run.time,
		valid = true,
	}
end

-- "1234E+": milliseconds, key, down or up. Net's schemas carry strings, not tables.
function Qte.encode(inputs: { Input }): string
	local out = {}
	for i, input in inputs do
		out[i] = string.format(
			"%d%s%s",
			math.round(input.t * 1000),
			if tonumber(input.key) then `#{input.key}` else input.key,
			if input.down then "+" else "-"
		)
	end
	return table.concat(out, " ")
end

-- nil when the text is not an input list.
function Qte.decode(text: string): { Input }?
	local list: { Input } = {}
	if #text > Qte.MAX_CHARS then
		return nil
	end
	for word in string.gmatch(text, "%S+") do
		local ms, key, dir = string.match(word, "^(%d+)#?(%w)([+-])$")
		if ms == nil or #ms > 6 or not Qte.keys[key :: string] or #list >= Qte.MAX_INPUTS then
			return nil
		end
		table.insert(list, { t = (tonumber(ms) :: number) / 1000, key = key :: string, down = dir == "+" })
	end
	return list
end

return Qte
