--!strict
-- WitnessService: how the police find out. A crime alone does nothing. Somebody has to see it, get out of sight, get a
-- phone out and finish the call. From the moment they run they carry the tag "Witness", and every client outlines them in
-- red; during the call (CallStart to CallEnds, server time) the red fills them from the feet up (WitnessController).
--   Report(player, kind, pos): a crime. Police with the criminal in sight know at once. Otherwise the nearest witnesses
--     with a clear view start calling (Heat.maxCallers), and further crimes are added to a call that is still going.
--   Alarm(robbers, pos, reached): a robbery's alarm. Whoever is around calls, and after Heat.alarmSeconds the alarm
--     company gets through on its own. reached() runs once, at the first of them.
--   AddSource(fn): who can be a witness. Pedestrians, drivers, clerks and guards register themselves; the ambient crowd
--     exists only on the clients, so the criminal's own client is asked for one of those (WitnessNeeded).
-- A caller who is hit by anything, floored, stunned or gone stops calling. Player attribute WitnessCalls: calls about them now.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Limbs = require(game:GetService("ReplicatedStorage").Shared.Logic.Limbs)
local Config = require(ReplicatedStorage.Shared.Config.Heat)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local HeatService = require(script.Parent.HeatService)
local Notify = require(script.Parent.Parent.Util.Notify)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

export type Candidate = {
	model: Model,
	pos: Vector3, -- the eyes
	ok: () -> boolean, -- still able to call
	ready: ((criminal: Player) -> boolean)?, -- false holds the call back (hands up at gunpoint)
	hide: ((threat: Vector3) -> ())?, -- run for cover first
	hidden: (() -> boolean)?, -- there, or as far as they will get
	start: (() -> ())?, -- the phone comes out
	stop: (() -> ())?, -- the call is over, finished or not
}
type Source = (pos: Vector3, radius: number) -> { Candidate }
type Crime = { kind: string, pos: Vector3, car: boolean, told: boolean } -- shared by everybody calling about it
type Call = {
	who: Candidate?, -- nil: a citizen on the criminal's client
	id: number,
	player: Player,
	crimes: { Crime },
	begins: number,
	face: boolean, -- close enough to describe the face
	hideBy: number?, -- running for cover, until then at most
	hitAt: any, -- the model's HitAt when they made up their mind: a change means they were hit
	armed: boolean?,
	ends: number?, -- nil until the phone is out
	reached: (() -> ())?,
}

local WitnessService = {}

local sources: { Source } = {}
local calls: { Call } = {}
local asked: { [number]: Call } = {} -- citizens asked for, not calling yet
local hurtAt: { [Player]: number } = {} -- last time they hurt a citizen of their own crowd
local nextId = 0
local rng = Random.new()

function WitnessService:AddSource(source: Source)
	table.insert(sources, source)
end

local function publish(player: Player)
	local n = 0
	for _, call in calls do
		if call.player == player and call.ends ~= nil then
			n += 1
		end
	end
	if player.Parent == Players then
		player:SetAttribute("WitnessCalls", n)
	end
end

local function finish(call: Call, through: boolean)
	local i = table.find(calls, call)
	if i then
		table.remove(calls, i)
	end
	local who = call.who
	if who then
		CollectionService:RemoveTag(who.model, "Witness")
		who.model:SetAttribute("Calling", nil)
		who.model:SetAttribute("CallStart", nil)
		who.model:SetAttribute("CallEnds", nil)
		if call.armed and who.stop and who.ok() then
			who.stop()
		end
	end
	publish(call.player)
	if not through then
		return
	end
	local reached = call.reached
	if reached then
		reached()
	end
	if call.player.Parent ~= Players then
		return
	end
	for _, crime in call.crimes do
		if crime.told then
			continue
		end
		crime.told = true
		HeatService:Crime(call.player, crime.kind, crime.pos, { face = call.face, car = crime.car })
	end
end

local function inCar(player: Player): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.SeatPart ~= nil
end

local function gather(pos: Vector3, radius: number, sight: boolean, _about: Player): { Candidate }
	local list: { Candidate } = {}
	for _, source in sources do
		for _, c in source(pos, radius) do
			if
				c.model:GetAttribute("Calling")
				or CollectionService:HasTag(c.model, "Witness")
				or not c.ok()
				or Limbs.armsLeft(tostring(c.model:GetAttribute("Broken") or "")) == 0
			then
				continue
			end
			if not sight or PlayerPositions.hasSight(c.pos, pos) then
				table.insert(list, c)
			end
		end
	end
	table.sort(list, function(a, b)
		return (a.pos - pos).Magnitude < (b.pos - pos).Magnitude
	end)
	return list
end

local function begin(player: Player, who: Candidate, crimes: { Crime }, face: boolean, reached: (() -> ())?)
	nextId += 1
	who.model:SetAttribute("Calling", true)
	table.insert(calls, {
		who = who,
		id = nextId,
		player = player,
		crimes = crimes,
		face = face,
		begins = os.clock() + rng:NextNumber(Config.reactMin, Config.reactMax),
		reached = reached,
	})
end

-- Returns how many people are (or may be) calling about it.
function WitnessService:Report(player: Player, kind: string, pos: Vector3): number
	if player:GetAttribute("Police") == true then
		return 0
	end
	if HeatService:PoliceSee(player) then
		HeatService:Crime(player, kind, pos)
		return 0
	end
	local active = 0
	local this: Crime = { kind = kind, pos = pos, car = inCar(player), told = false }
	for _, call in calls do
		if call.player == player and call.reached == nil then
			active += 1
			local known = false
			for _, crime in call.crimes do
				known = known or crime.kind == kind
			end
			if not known then
				table.insert(call.crimes, this)
			end
		end
	end
	if active >= Config.maxCallers then
		return active
	end
	local seen = gather(pos, Config.witnessRange, true, player)
	for _, who in seen do
		if active >= Config.maxCallers then
			break
		end
		active += 1
		begin(player, who, { this }, (who.pos - pos).Magnitude < Config.faceRange)
	end
	if active < Config.maxCallers then
		nextId += 1
		local id = nextId
		asked[id] = { who = nil, id = id, player = player, crimes = { this }, face = false, begins = os.clock() }
		Net.fireClient("WitnessNeeded", player, id, pos)
		task.delay(Config.reactMax + Config.hideSeconds + 4, function()
			asked[id] = nil
		end)
	end
	print(`[Witness] {kind} by {player.Name}: {active} of {#seen} who saw it will call`)
	return active
end

function WitnessService:Alarm(robbers: { Player }, pos: Vector3, reached: () -> ())
	local done = false
	local function once()
		if not done then
			done = true
			reached()
		end
	end
	local first = robbers[1]
	if first then
		for i, who in gather(pos, Config.alarmRange, false, first) do
			if i > Config.maxCallers then
				break
			end
			begin(first, who, {}, false, once)
		end
	end
	task.delay(Config.alarmSeconds, function()
		if not done then
			for _, player in robbers do
				if player.Parent == Players then
					Notify.send(player, "The alarm company got through to the police", "heat")
				end
			end
		end
		once()
	end)
end

local function tick(now: number)
	for i = #calls, 1, -1 do
		local call = calls[i]
		if call == nil then
			continue
		end
		local who = call.who
		if call.player.Parent ~= Players then
			finish(call, false)
		elseif
			who
			and (
				who.model.Parent == nil
				or Ragdoll.isLimp(who.model)
				or not who.ok()
				or (call.armed and who.model:GetAttribute("HitAt") ~= call.hitAt)
			)
		then
			local wasCalling = call.armed == true
			finish(call, false)
			if wasCalling and (call.player:GetAttribute("WitnessCalls") or 0) == 0 then
				Notify.send(call.player, "That call won't be finished", "good")
			end
		elseif call.ends then
			if now >= call.ends then
				finish(call, true)
			end
		elseif who and now >= call.begins then
			if who.ready and not who.ready(call.player) then
				call.begins = now + 0.5
				continue
			end
			if not call.armed then
				call.armed = true
				call.hitAt = who.model:GetAttribute("HitAt")
				CollectionService:AddTag(who.model, "Witness")
				if who.hide then
					local crime = call.crimes[1]
					who.hide(PlayerPositions.of(call.player) or (if crime then crime.pos else who.pos))
					call.hideBy = now + Config.hideSeconds
				end
			end
			if call.hideBy == nil or now > call.hideBy or who.hidden == nil or who.hidden() then
				local server = Workspace:GetServerTimeNow()
				call.ends = now + Config.callSeconds
				who.model:SetAttribute("CallStart", server)
				who.model:SetAttribute("CallEnds", server + Config.callSeconds)
				if who.start then
					who.start()
				end
				publish(call.player)
			end
		end
	end
end

local function onCitizen(player: Player, id: number, what: string)
	if what == "start" then
		local call = asked[id]
		if call and call.player == player then
			asked[id] = nil
			call.ends = os.clock() + Config.callSeconds + 30 -- the client says when; this is only the latest
			call.begins = os.clock()
			table.insert(calls, call)
			publish(player)
		end
		return
	end
	for _, call in calls do
		if call.id == id and call.player == player and call.who == nil then
			finish(call, what == "done" and os.clock() - call.begins > Config.callSeconds - 1)
			return
		end
	end
end

local function onCitizenHurt(player: Player, how: string, pos: Vector3)
	local at = PlayerPositions.of(player)
	if at == nil or (at - pos).Magnitude > 450 or player:GetAttribute("Passive") == true and how ~= "car" then
		return
	end
	hurtAt[player] = os.clock()
	WitnessService:Report(player, if how == "car" then "HitPedestrian" else "KnockdownCivilian", pos)
end

-- Has this player's client reported hurting one of its own citizens in the last `seconds`? (LootService)
function WitnessService:HurtCitizen(player: Player, seconds: number): boolean
	return os.clock() - (hurtAt[player] or -math.huge) <= seconds
end

function WitnessService:Init()
	Net.onServerEvent("CitizenCall", onCitizen)
	Net.onServerEvent("CitizenHurt", onCitizenHurt)
	-- Caught, jailed or respawned: whatever they were calling about is settled.
	local function setup(player: Player)
		player:SetAttribute("WitnessCalls", 0)
		player:GetAttributeChangedSignal("Jailed"):Connect(function()
			if player:GetAttribute("Jailed") == true then
				WitnessService:Forget(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		hurtAt[player] = nil
	end)
end

-- Ends every call about this player without a report.
function WitnessService:Forget(player: Player)
	for i = #calls, 1, -1 do
		local call = calls[i]
		if call and call.player == player then
			finish(call, false)
		end
	end
end

function WitnessService:Start()
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(tick, os.clock())
			if not ok then
				warn(`[Witness] {err}`)
			end
		end
	end)
end

-- Tests: calls going on now.
function WitnessService:GetCalls(): { { who: string, player: string, kinds: string, calling: boolean } }
	local list = {}
	for _, call in calls do
		local kinds = {}
		for _, crime in call.crimes do
			table.insert(kinds, crime.kind)
		end
		table.insert(list, {
			who = if call.who then call.who.model.Name else "citizen",
			player = call.player.Name,
			kinds = table.concat(kinds, "+"),
			calling = call.ends ~= nil,
		})
	end
	return list
end

return WitnessService
