--!strict
-- Quick-time events, server side. Another service starts one for a player and gets the verdict in a callback:
--   QteService:Begin(player, stages, { part, title, subtitle, difficulty, step }, function(result) ... end) -> started
-- The client builds the same plan from the seed (Logic/Qte), plays it and sends back its timed inputs. This service
-- replays them: the client's own idea of how it went is never asked for. A result that claims more time than has
-- passed since the start is refused. One event at a time per player; it ends early when the player is hurt, downed,
-- jailed, seated, carried off or gone, when they move away from the part, or when they drop out.
-- Distances are taken against the part, so an event on a moving train or a rope works like any other.
-- Player attributes read: QteWindow (multiplier on the timing windows).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Qte)
local Armor = require(ReplicatedStorage.Shared.Logic.Armor)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Qte = require(ReplicatedStorage.Shared.Logic.Qte)

local WATCH_SECONDS = 0.1
local CLOCK_SLACK = 0.1 -- seconds a client clock may run ahead

-- reason: "done" | "failed" | "late" | "refused" | "cancelled" (dropped out, hurt, moved away ...)
export type Result = { ok: boolean, misses: number, perfect: boolean, reason: string }
export type Options = {
	part: BasePart,
	title: string,
	subtitle: string,
	difficulty: number,
	jail: boolean?,
	step: string?,
	walk: boolean?, -- the player may walk along while playing it
}
type Active = {
	id: number,
	player: Player,
	humanoid: Humanoid,
	root: BasePart,
	part: BasePart,
	offset: Vector3, -- root minus part when it began
	plan: Qte.Plan,
	startedAt: number,
	health: number,
	armor: number,
	jail: boolean?, -- an inmate may play this one
	walk: boolean?,
	callback: (Result) -> (),
}

local QteService = {}

local active: { [Player]: Active } = {}
local readyAt: { [Player]: number } = {}
local lastId = 0
local rng = Random.new()

local function body(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid, root
end

local function fit(player: Player, humanoid: Humanoid?, root: BasePart?, jail: boolean?): boolean
	return humanoid ~= nil
		and root ~= nil
		and humanoid.Health > 0
		and humanoid.SeatPart == nil
		and player:GetAttribute("Downed") ~= true
		and (jail == true or player:GetAttribute("Jailed") ~= true)
		and player:GetAttribute("Police") ~= true
		and player:GetAttribute("Extracting") ~= true
end

local function stop(event: Active, result: Result, tell: boolean)
	if active[event.player] ~= event then
		return
	end
	active[event.player] = nil
	readyAt[event.player] = os.clock() + (if result.ok then 0 else Config.retrySeconds)
	if tell and event.player.Parent == Players then
		Net.fireClient("QteStop", event.player, event.id)
	end
	event.callback(result)
end

local function cancelled(misses: number): Result
	return { ok = false, misses = misses, perfect = false, reason = "cancelled" }
end

-- Starts an event. Returns false when the player is busy with one, just failed one, or is in no state to play.
function QteService:Begin(
	player: Player,
	stages: { Config.StageSpec },
	opts: Options,
	callback: (Result) -> ()
): boolean
	local humanoid, root = body(player)
	if active[player] or os.clock() < (readyAt[player] or 0) or not fit(player, humanoid, root, opts.jail) then
		return false
	end
	lastId += 1
	local seed = rng:NextInteger(1, 2 ^ 30)
	local window = player:GetAttribute("QteWindow")
	local windowMul = if type(window) == "number" and window == window then window else 1
	active[player] = {
		id = lastId,
		player = player,
		humanoid = humanoid :: Humanoid,
		root = root :: BasePart,
		part = opts.part,
		offset = (root :: BasePart).Position - opts.part.Position,
		plan = Qte.build(stages, seed, windowMul, opts.difficulty),
		startedAt = os.clock(),
		health = (humanoid :: Humanoid).Health,
		armor = Armor.total(player),
		jail = opts.jail,
		walk = opts.walk,
		callback = callback,
	}
	Net.fireClient("QteStart", player, {
		id = lastId,
		seed = seed,
		stages = stages,
		windowMul = windowMul,
		difficulty = opts.difficulty,
		step = opts.step or opts.part:GetAttribute("Step"), -- how it looks (Config/QteArt)
		title = opts.title,
		subtitle = opts.subtitle,
		part = opts.part,
		walk = opts.walk == true,
	})
	return true
end

function QteService:IsActive(player: Player): boolean
	return active[player] ~= nil
end

-- Ends every event being played on a part (somebody else finished the step).
function QteService:CancelPart(part: BasePart)
	for _, event in active do
		if event.part == part then
			stop(event, cancelled(0), true)
		end
	end
end

local function onResult(player: Player, id: number, text: string)
	local event = active[player]
	if event == nil or event.id ~= id then
		return
	end
	local inputs = Qte.decode(text)
	local verdict = if inputs then Qte.judge(event.plan, inputs) else nil
	local elapsed = os.clock() - event.startedAt
	if verdict == nil or not verdict.valid or verdict.time > elapsed + CLOCK_SLACK then
		-- Not an input list, or more play than there was time for.
		warn(`[Qte] refused a result from {player.Name}`)
		stop(event, { ok = false, misses = 1, perfect = false, reason = "refused" }, true)
		return
	end
	stop(event, {
		ok = verdict.ok,
		misses = verdict.misses,
		perfect = verdict.perfect,
		reason = if verdict.ok then "done" else "failed",
	}, false)
end

-- Dropping out costs nothing, except the mistakes already made.
local function onCancel(player: Player, id: number, text: string)
	local event = active[player]
	if event == nil or event.id ~= id then
		return
	end
	local inputs = Qte.decode(text)
	local verdict = if inputs then Qte.judge(event.plan, inputs, true) else nil
	stop(event, cancelled(if verdict then verdict.misses else 0), false)
end

local function watch()
	local t = os.clock()
	for player, event in active do
		local humanoid, root = body(player)
		if
			humanoid ~= event.humanoid
			or root ~= event.root
			or not fit(player, humanoid, root, event.jail)
			or event.part.Parent == nil
		then
			stop(event, cancelled(0), true)
			continue
		end
		local armor = Armor.total(player)
		if event.humanoid.Health < event.health - 0.01 or armor < event.armor then
			stop(event, cancelled(0), true)
			continue
		end
		event.health, event.armor = event.humanoid.Health, armor
		local apart = event.root.Position - event.part.Position
		local gone = if event.walk
			then apart.Magnitude > Config.walkStuds
			else (apart - event.offset).Magnitude > Config.moveStuds
		if gone then
			stop(event, cancelled(0), true)
		elseif t - event.startedAt > event.plan.limit + Config.graceSeconds then
			stop(event, { ok = false, misses = 1, perfect = false, reason = "late" }, true)
		end
	end
end

function QteService:Start()
	Net.onServerEvent("QteResult", onResult)
	Net.onServerEvent("QteCancel", onCancel)
	Players.PlayerRemoving:Connect(function(player: Player)
		local event = active[player]
		if event then
			stop(event, cancelled(0), false)
		end
		readyAt[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= WATCH_SECONDS then
			acc = 0
			watch()
		end
	end)
end

return QteService
