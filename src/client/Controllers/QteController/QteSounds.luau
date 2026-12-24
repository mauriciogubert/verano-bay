--!strict
-- The sounds of a quick-time event, read off the Logic/Qte run: QteView tells it what happens, and it looks at the
-- live stage every frame for what has no entry of its own (dial numbers, key presses, tools running, the last seconds).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)
local QteArt = require(ReplicatedStorage.Shared.Config.QteArt)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TICK_SECONDS = 3 -- a limited stage ticks this long before it runs out
local DIAL_GAP = 0.04
local WARN_GAP = 0.25
-- The stage kinds with a time limit.
local TIMED = { mash = true, combo = true, wires = true, dial = true, heat = true, steady = true }
local WIRE_PITCH = { 0.8, 1, 1.2, 1.5 }

local QteSounds = {}

local step = ""
local theme: QteArt.Theme = {}
local pick = 0
local stage: Qte.Stage? = nil
local index = 0 -- of the run's stage
local tool: Sfx.Handle? = nil
local seen = 0 -- the stage's count at the last look: presses, pins, keys, dial number
local flashed = 0
local ticked = 0
local nextAt = 0

local function stopTool()
	if tool then
		tool:stop(0.1)
		tool = nil
	end
end

function QteSounds.stop()
	stopTool()
	stage = nil
end

function QteSounds.open(stepName: string, given: QteArt.Theme, id: number)
	QteSounds.stop()
	step, theme, pick = stepName, given, id
	Sfx.flat(Heists.begin)
end

function QteSounds.stage(run: Qte.Run)
	stopTool()
	stage, index = run.plan.stages[run.stage], run.stage
	seen, flashed, ticked, nextAt = 0, 0, 0, 0
end

-- The same choice the rings make for their pictures (Scenes).
local function loot(i: number)
	local list = theme.loot or { "cash" }
	Sfx.flat(Heists.loot[list[(pick + i) % #list + 1]])
end

local function swing(s: Qte.Stage, entry: Qte.Event)
	if theme.pane then
		Sfx.flat(if step == "kick" then Heists.kickIn else Heists.glassCrack)
		if entry.index >= #s.list then
			Sfx.flat(Heists.glassShatter)
		end
		return
	end
	local own = Heists.bar[step]
	if own then
		Sfx.flat(own)
	elseif step == "safe" then
		Sfx.flat(Heists.safeOpen)
	elseif theme.bar == nil then
		loot(0)
	else
		Sfx.flat(Heists.dialClunk)
	end
end

local function missed(kind: string)
	if kind == "pins" then
		Sfx.flat(Heists.pinSlip)
	elseif kind == "combo" then
		Sfx.flat(Heists.keyWrong)
	elseif kind == "wires" then
		Sfx.flat(Heists.wireZap)
	elseif kind == "heat" then
		Sfx.flat(Heists.drillJam)
	elseif kind == "steady" and theme.steady ~= "grate" then
		Sfx.flat(Heists.glassCrack)
	else
		Sfx.flat(Heists.fumble)
	end
end

function QteSounds.event(entry: Qte.Event)
	local s = stage
	if s == nil then
		return
	end
	local kind = s.kind
	local lift = if entry.what == "perfect" then 1.15 else 1
	if entry.what == "miss" then
		missed(kind)
	elseif kind == "bar" then
		swing(s, entry)
	elseif kind == "pins" then
		Sfx.flat(Heists.pinSet, 1, lift)
	elseif kind == "rings" then
		loot(entry.index)
	elseif kind == "mash" then
		Sfx.flat(if theme.mash == "register" then Heists.register else Heists.through)
	elseif kind == "combo" then
		Sfx.flat(Heists.granted)
	elseif kind == "wires" then
		Sfx.flat(Heists.wireCut)
		Sfx.flat(Heists.granted)
	elseif kind == "dial" then
		Sfx.flat(Heists.dialClunk, 1, lift)
		if entry.index >= #s.list and step ~= "safe" then -- a safe opens by its handle, after the dial
			Sfx.flat(Heists.safeOpen)
		end
	elseif kind == "heat" then
		Sfx.flat(Heists.through)
	elseif kind == "steady" then
		Sfx.flat(if theme.steady == "grate" then Heists.through else Heists.glassCrack)
	end
end

local function running(loop: any, on: boolean): Sfx.Handle
	local h = tool or Sfx.loop(loop, nil, 0)
	tool = h
	h:volume(if on then 1 else 0, 0.08)
	return h
end

-- Every frame.
function QteSounds.update(run: Qte.Run, t: number)
	local s, state = stage, run.s
	if s == nil or state == nil or run.stage ~= index or run.done then
		stopTool()
		return
	end
	local kind = s.kind
	if kind == "pins" then
		if state.i ~= seen then
			seen = state.i
			Sfx.flat(Heists.pinProbe)
		end
	elseif kind == "mash" then
		if state.n > seen then
			seen = state.n
			local press = Heists.mash[theme.mash or ""] or Heists.fumble
			Sfx.flat(press, 1, 1 + 0.2 * state.n / s.count)
		end
	elseif kind == "combo" then
		if state.i > math.max(seen, 1) then
			Sfx.flat(Heists.key, 1, 0.9 + 0.05 * state.i)
		end
		seen = state.i
	elseif kind == "wires" then
		local now = t - run.at
		local n = if now >= 0 and now < s.show then now // s.flash + 1 else 0
		if n > flashed then
			flashed = n
			Sfx.flat(Heists.wireFlash, 1, WIRE_PITCH[s.order[n]])
		end
		if state.i > math.max(seen, 1) then
			Sfx.flat(Heists.wireCut)
		end
		seen = state.i
	elseif kind == "dial" then
		local n = math.floor(state.pos)
		if n ~= seen and t >= nextAt then
			seen, nextAt = n, t + DIAL_GAP
			local near = math.abs(state.pos - s.list[math.min(state.i, #s.list)].at) <= s.tol
			Sfx.flat(Heists.dialTick, 1, if near then 0.75 else 1)
		end
	elseif kind == "heat" then
		local jammed = t < state.jam
		local loop = if theme.heat == "torch" then Heists.torch else Heists.handDrill
		running(loop, run.held[s.key] == true and not jammed):pitch(0.85 + 0.4 * state.temp)
		if not jammed and state.temp > s.top and t >= nextAt then
			nextAt = t + WARN_GAP
			Sfx.flat(Heists.tooHot)
		end
	elseif kind == "steady" then
		local loop = if theme.steady == "grate" then Heists.grinder else Heists.glassCutter
		running(loop, t >= state.slip):pitch(1 + 0.15 * math.abs(state.x) / s.zone)
	end
	if (TIMED :: { [string]: boolean })[kind] then
		local left = math.ceil(s.limit - (t - run.at))
		if left >= 1 and left <= TICK_SECONDS and left ~= ticked then
			ticked = left
			Sfx.flat(Heists.tick)
		end
	end
end

function QteSounds.result(run: Qte.Run)
	stopTool()
	if step == "pocket" then
		Sfx.flat(if run.ok then Heists.pocketDone else Heists.pocketCaught)
	elseif run.ok then
		Sfx.flat(Heists.success)
	else
		if stage and stage.kind == "pins" then
			Sfx.flat(Heists.pickBreak)
		end
		Sfx.flat(Heists.fail)
	end
end

return QteSounds
