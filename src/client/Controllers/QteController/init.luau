--!strict
-- Quick-time events, client side. The server starts one (QteStart); this builds the same plan, plays it against the
-- local clock and sends the timed inputs back (QteResult). The server judges them again, so nothing here is trusted.
--   * Input: one context above all others while an event runs. It sinks movement, weapons and menus, and the default
--     controls are switched off so that a key held on the way in does not keep the player walking. Nothing is anchored.
--     Touch goes through QteView's buttons.
--   * An event on the move (info.walk, a pocket being picked) leaves walking alone: the player keeps up while it plays.
--   * Leaving: Backspace, ButtonB where the event does not use it, the X on touch, or a movement key in a stage that
--     does not use those (QteCancel). Taking damage ends it from the server (QteStop).
--   * QteView draws the event, CloseUp moves the camera in.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Qte)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)
local CloseUp = require(script.CloseUp)
local QteView = require(script.QteView)

local PRIORITY = 3000 -- above movement, weapons, phone and menus
local MOVE_GRACE = 0.5 -- seconds into a stage before a movement key means "let me go"
local OUTRO_SECONDS = 0.7 -- the last scene plays out this long
local STICK = 0.45

-- Keys each stage kind listens to.
local USES: { [string]: { [string]: boolean } } = {
	bar = { E = true },
	pins = { E = true },
	mash = { E = true },
	heat = { E = true },
	rings = { E = true, F = true, Q = true, R = true },
	combo = { W = true, A = true, S = true, D = true },
	dial = { A = true, D = true },
	steady = { A = true, D = true },
	wires = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true },
}
local MOVES = { W = true, A = true, S = true, D = true }
local PAD_WIRES = { E = "1", F = "2", Q = "3", R = "4" } -- the wires' face buttons on a gamepad

local KEYBOARD: { [string]: { Enum.KeyCode } } = {
	E = { Enum.KeyCode.E },
	F = { Enum.KeyCode.F },
	Q = { Enum.KeyCode.Q },
	R = { Enum.KeyCode.R },
	W = { Enum.KeyCode.W, Enum.KeyCode.Up },
	A = { Enum.KeyCode.A, Enum.KeyCode.Left },
	S = { Enum.KeyCode.S, Enum.KeyCode.Down },
	D = { Enum.KeyCode.D, Enum.KeyCode.Right },
	["1"] = { Enum.KeyCode.One, Enum.KeyCode.KeypadOne },
	["2"] = { Enum.KeyCode.Two, Enum.KeyCode.KeypadTwo },
	["3"] = { Enum.KeyCode.Three, Enum.KeyCode.KeypadThree },
	["4"] = { Enum.KeyCode.Four, Enum.KeyCode.KeypadFour },
}
local GAMEPAD: { [string]: { Enum.KeyCode } } = {
	E = { Enum.KeyCode.ButtonX },
	F = { Enum.KeyCode.ButtonY },
	Q = { Enum.KeyCode.ButtonB },
	R = { Enum.KeyCode.ButtonA },
	W = { Enum.KeyCode.DPadUp },
	A = { Enum.KeyCode.DPadLeft },
	S = { Enum.KeyCode.DPadDown },
	D = { Enum.KeyCode.DPadRight },
}
-- Held back while an event runs: shooting, jumping, sprinting, menus.
local BLOCKED = {
	Enum.KeyCode.MouseLeftButton,
	Enum.KeyCode.MouseRightButton,
	Enum.KeyCode.Space,
	Enum.KeyCode.LeftShift,
	Enum.KeyCode.LeftControl,
	Enum.KeyCode.C,
	Enum.KeyCode.G,
	Enum.KeyCode.M,
	Enum.KeyCode.B,
	Enum.KeyCode.I,
	Enum.KeyCode.Tab,
	Enum.KeyCode.ButtonL1,
	Enum.KeyCode.ButtonL2,
	Enum.KeyCode.ButtonL3,
	Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonR2,
	Enum.KeyCode.ButtonR3,
}

type Event = {
	id: number,
	run: Qte.Run,
	inputs: { Qte.Input },
	startedAt: number,
	stage: number,
	stageAt: number,
	logged: number,
	walk: boolean, -- the player may walk meanwhile
}

local QteController = {}

local context: InputContext
local legs: { InputAction } = {} -- the actions that keep the player from walking
local event: Event? = nil
local token = 0

-- The default movement controls. Roblox puts PlayerModule under StarterPlayer when a session starts.
local function setControls(on: boolean)
	local module = StarterPlayer:FindFirstChild("PlayerModule")
	if module then
		(require :: any)(module).ControlModule.Enabled = on
	end
end

local function setMouse(e: Event)
	local kind = e.run.plan.stages[e.run.stage].kind
	Modal.set("Qte", true, kind == "wires" and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse)
end

-- Puts the screen and the controls back. The view closes itself after its last flash.
local function close()
	event = nil
	context.Enabled = false
	setControls(true)
	CloseUp.close()
	Modal.set("Qte", false)
	-- A failed step cannot be tried again at once: its prompt comes back when it can.
	token += 1
	local mine = token
	task.delay(Config.retrySeconds, function()
		if token == mine and event == nil then
			ProximityPromptService.Enabled = true
		end
	end)
end

local function cancel()
	local e = event
	if e and not e.run.done then
		Net.fireServer("QteCancel", e.id, Qte.encode(e.inputs))
		QteView.close(0)
		close()
	end
end

-- Shows what the run went through since the last look, and reports a finished one.
local function follow(e: Event)
	while e.logged < #e.run.log do
		e.logged += 1
		local entry = e.run.log[e.logged]
		QteView.event(entry, e.run)
		if entry.what ~= "miss" then
			CloseUp.reach()
		end
	end
	if e.run.done then
		Net.fireServer("QteResult", e.id, Qte.encode(e.inputs))
		QteView.result(e.run)
		QteView.close(OUTRO_SECONDS)
		close()
	elseif e.run.stage ~= e.stage then
		e.stage = e.run.stage
		e.stageAt = os.clock()
		QteView.stage(e.run)
		setMouse(e)
	end
end

local function feed(e: Event, key: string, down: boolean)
	if e.run.done or #e.inputs >= Qte.MAX_INPUTS then
		return
	end
	-- Whole milliseconds, never before what has already been played: the server replays exactly this.
	local t = math.ceil(math.max(os.clock() - e.startedAt, e.run.t) * 1000 - 1e-6) / 1000
	table.insert(e.inputs, { t = t, key = key, down = down })
	Qte.input(e.run, t, key, down)
	follow(e)
end

local function press(key: string, pad: boolean)
	local e = event
	if e == nil then
		return
	end
	local kind = e.run.plan.stages[e.run.stage].kind
	local uses = USES[kind]
	local as = if pad and kind == "wires" then PAD_WIRES[key] or key else key
	if uses[as] then
		if not e.run.held[as] then
			feed(e, as, true)
		end
	elseif
		(pad and key == "Q") or (MOVES[key] and not e.walk and not uses.A and os.clock() - e.stageAt > MOVE_GRACE)
	then
		cancel()
	end
end

local function release(key: string, pad: boolean)
	local e = event
	if e == nil then
		return
	end
	if e.run.held[key] then
		feed(e, key, false)
	elseif pad and PAD_WIRES[key] and e.run.held[PAD_WIRES[key]] then
		feed(e, PAD_WIRES[key], false)
	end
end

local function begin(info: any)
	if event then
		close()
	end
	local plan = Qte.build(info.stages, info.seed, info.windowMul, info.difficulty)
	local e: Event = {
		id = info.id,
		run = Qte.newRun(plan),
		inputs = {},
		startedAt = os.clock(),
		stage = 1,
		stageAt = os.clock(),
		logged = 0,
		walk = info.walk == true,
	}
	event = e
	token += 1
	ProximityPromptService.Enabled = false
	setMouse(e)
	for _, action in legs do
		action.Enabled = not e.walk
	end
	context.Enabled = true
	setControls(e.walk)
	QteView.open(info.title, info.subtitle, {
		press = function(key: string)
			press(key, false)
		end,
		release = function(key: string)
			release(key, false)
		end,
		cancel = cancel,
	}, info.step, info.id)
	QteView.stage(e.run)
	CloseUp.open(if e.walk then nil else info.part) -- nil when the part is not streamed in: the event still plays
end

local function bind(name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

local function buildInput()
	context = Instance.new("InputContext")
	context.Name = "Qte"
	context.Priority = PRIORITY
	context.Sink = true
	context.Enabled = false
	for pad, map in { [false] = KEYBOARD, [true] = GAMEPAD } :: { [boolean]: { [string]: { Enum.KeyCode } } } do
		for key, codes in map do
			local action = bind((if pad then "Pad" else "Key") .. key, codes)
			if MOVES[key] and not pad then
				table.insert(legs, action)
			end
			action.Pressed:Connect(function()
				press(key, pad)
			end)
			action.Released:Connect(function()
				release(key, pad)
			end)
		end
	end
	bind("Leave", { Enum.KeyCode.Backspace }).Pressed:Connect(cancel)
	bind("Blocked", BLOCKED)

	-- The left stick counts as A and D, and as a movement key where those are not used.
	local stick = Instance.new("InputAction")
	stick.Name = "Stick"
	stick.Type = Enum.InputActionType.Direction2D
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.Thumbstick1
	binding.Parent = stick
	stick.Parent = context
	table.insert(legs, stick)
	local side = ""
	stick.StateChanged:Connect(function(value: Vector2)
		local now = if value.X > STICK
			then "D"
			elseif value.X < -STICK then "A"
			elseif math.abs(value.Y) > STICK then "W"
			else ""
		if now ~= side then
			local before = side
			side = now
			if before ~= "" then
				release(before, true)
			end
			if now ~= "" then
				press(now, true)
			end
		end
	end)
	context.Parent = Players.LocalPlayer
end

function QteController:Start()
	buildInput()
	QteView.build()
	Net.onClientEvent("QteStart", begin)
	Net.onClientEvent("QteStop", function(id: number)
		if event and event.id == id then
			QteView.close(0)
			close()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local e = event
		if e then
			Qte.advance(e.run, os.clock() - e.startedAt)
			follow(e)
		end
	end)
	RunService.RenderStepped:Connect(function()
		local e = event
		if e then
			QteView.draw(e.run, os.clock() - e.startedAt)
		end
		QteView.update()
	end)
end

return QteController
