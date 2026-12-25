--!strict
-- Plays the sounds of Config.Sounds. Client only.
--   Sfx.play(profile, position)   once, at a place in the world
--   Sfx.flat(profile)             once, in both ears (phone, menus, the player's own hands)
--   Sfx.loop(loop, parent)        a repeating sound on a part or attachment; without a parent, in both ears
-- Voices are kept and used again, so a gun firing twelve times a second makes no new instances once it has warmed up.
-- Nothing is ever played for a place too far away to hear.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local JITTER = 0.03
local MAX_VOICES = 6
local MAX_BUSY = 40 -- one-shot voices sounding at once, over all profiles; quiet far ones are left out first

type Voice = {
	spot: Attachment?, -- nil for a flat voice
	players: { AudioPlayer },
	busyUntil: number,
	turn: number, -- counts plays, so that a delayed layer knows it has been cut off
}

export type Handle = {
	volume: (self: Handle, to: number, seconds: number?) -> (), -- a share of the loop's own volume
	pitch: (self: Handle, to: number) -> (), -- times the loop's own pitch
	stop: (self: Handle, fadeSeconds: number?) -> (), -- also removes it
	player: AudioPlayer,
}

local Sfx = {}

local rng = Random.new()
local voices: { [Sounds.Profile]: { Voice } } = {}
local flatVoices: { [Sounds.Profile]: { Voice } } = {}
local output: AudioDeviceOutput? = nil

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = from, to
	w.Parent = from
end

-- The player's speakers. Sounds in the world reach them through the camera's listener, which Roblox makes.
local function speakers(): AudioDeviceOutput
	local out = output
	if out == nil then
		out = Instance.new("AudioDeviceOutput")
		out.Name = "SfxOutput"
		out.Parent = SoundService
		output = out
	end
	return out :: AudioDeviceOutput
end

-- Where players of a sound are wired to: `to`, or an equaliser in front of it.
local function equalize(eq: Sounds.Eq?, to: Instance, parent: Instance): Instance
	if eq == nil then
		return to
	end
	local filter = Instance.new("AudioEqualizer")
	filter.LowGain, filter.MidGain, filter.HighGain = eq[1], eq[2], eq[3]
	filter.Parent = parent
	wire(filter, to)
	return filter
end

local function emitterOn(parent: Instance, reach: string?): AudioEmitter
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation(Sounds.reach[reach or "near"])
	emitter.Parent = parent
	return emitter
end

local function newVoice(profile: Sounds.Profile, flat: boolean): Voice
	local spot: Attachment? = nil
	local holder: Instance = SoundService
	local target: Instance
	if flat then
		target = speakers()
		holder = target
	else
		local at = Instance.new("Attachment")
		at.Name = "Sfx"
		at.Parent = Workspace.Terrain
		spot, holder = at, at
		target = emitterOn(at, profile.reach)
	end
	local into = equalize(profile.eq, target, holder)
	local players = {}
	for i, layer in profile.layers do
		local p = Instance.new("AudioPlayer")
		p.Asset = `rbxassetid://{layer.id}`
		p.Volume = layer.volume
		if layer.from or layer.to then
			p.PlaybackRegion = NumberRange.new(layer.from or 0, layer.to or 60000)
		end
		p.Parent = holder
		wire(p, into)
		players[i] = p
	end
	return { spot = spot, players = players, busyUntil = 0, turn = 0 }
end

local function take(store: { [Sounds.Profile]: { Voice } }, profile: Sounds.Profile, now: number, flat: boolean): Voice
	local list = store[profile]
	if list == nil then
		list = {}
		store[profile] = list
	end
	local oldest: Voice? = nil
	for _, v in list do
		if v.busyUntil <= now then
			return v
		end
		if oldest == nil or v.busyUntil < oldest.busyUntil then
			oldest = v
		end
	end
	if oldest and #list >= (profile.voices or MAX_VOICES) then
		return oldest
	end
	local v = newVoice(profile, flat)
	table.insert(list, v)
	return v
end

local function start(p: AudioPlayer, layer: Sounds.Layer, loud: number, bend: number)
	p:Stop()
	p.PlaybackSpeed = (layer.pitch or 1) * bend
	p.Volume = layer.volume * loud
	p.TimePosition = layer.from or 0
	p:Play()
end

local function sound(v: Voice, profile: Sounds.Profile, now: number, loud: number, pitch: number)
	v.turn += 1
	v.busyUntil = now + profile.seconds
	local turn = v.turn
	local jitter = profile.jitter or JITTER
	local bend = pitch * rng:NextNumber(1 - jitter, 1 + jitter)
	local only = if profile.pick then rng:NextInteger(1, #profile.layers) else nil
	for i, layer in profile.layers do
		local p = v.players[i]
		if only ~= nil and only ~= i then
			p:Stop()
		elseif layer.delay then
			p:Stop()
			task.delay(layer.delay, function()
				if v.turn == turn then
					start(p, layer, loud, bend)
				end
			end)
		else
			start(p, layer, loud, bend)
		end
	end
end

-- The share of its loudness that a sound of this reach keeps at a distance.
local function heard(reach: string?, distance: number): number
	local nearD, nearV, farD, farV = 0, 1, math.huge, 0
	for d, share in Sounds.reach[reach or "near"] do
		if d <= distance and d >= nearD then
			nearD, nearV = d, share
		end
		if d > distance and d < farD then
			farD, farV = d, share
		end
	end
	if farD == math.huge then
		return 0
	end
	return nearV + (farV - nearV) * (distance - nearD) / (farD - nearD)
end

local busy: { [Voice]: boolean } = {} -- the voices sounding in the world

-- Room for one more, given how loud it would be here?
local function room(now: number, share: number): boolean
	local count = 0
	for v in busy do
		if v.busyUntil <= now then
			busy[v] = nil
		else
			count += 1
		end
	end
	return count < MAX_BUSY * (if share > 0.3 then 1 elseif share > 0.1 then 0.75 else 0.5)
end

-- Loads a profile's recordings ahead of time, so that its first play is not late.
function Sfx.warm(profile: Sounds.Profile?, flat: boolean?)
	if profile == nil then
		return
	end
	local store = if flat then flatVoices else voices
	if store[profile] == nil then
		store[profile] = { newVoice(profile, flat == true) }
	end
end

-- `loud` and `pitch` multiply the profile's own.
function Sfx.play(profile: Sounds.Profile?, at: Vector3, loud: number?, pitch: number?)
	local camera = Workspace.CurrentCamera
	if profile == nil or camera == nil then
		return
	end
	local share = heard(profile.reach, (camera.CFrame.Position - at).Magnitude) * (loud or 1)
	local now = os.clock()
	if share < 0.01 or not room(now, share) then
		return
	end
	local v = take(voices, profile, now, false)
	busy[v] = true
	if v.spot then
		v.spot.WorldPosition = at
	end
	sound(v, profile, now, loud or 1, pitch or 1)
end

function Sfx.flat(profile: Sounds.Profile?, loud: number?, pitch: number?)
	if profile == nil then
		return
	end
	local now = os.clock()
	sound(take(flatVoices, profile, now, true), profile, now, loud or 1, pitch or 1)
end

-- Starts at the given share of the loop's volume (1 when missing). Stop it with handle:stop().
function Sfx.loop(loop: Sounds.Loop, parent: Instance?, share: number?): Handle
	local owned: Instance, target: Instance -- owned holds all of the loop's instances
	if parent then
		local emitter = emitterOn(parent, loop.reach)
		owned, target = emitter, emitter
	else
		owned = Instance.new("Folder")
		owned.Name = "SfxLoop"
		owned.Parent = SoundService
		target = speakers()
	end
	local p = Instance.new("AudioPlayer")
	p.Asset = `rbxassetid://{loop.id}`
	p.Looping = true
	p.PlaybackSpeed = loop.pitch or 1
	p.Volume = loop.volume * (share or 1)
	if loop.from or loop.to then
		p.PlaybackRegion = NumberRange.new(loop.from or 0, loop.to or 60000)
		p.TimePosition = loop.from or 0
	end
	p.Parent = owned
	wire(p, equalize(loop.eq, target, owned))
	p:Play()

	local tween: Tween? = nil
	local stopped = false
	local function settle(to: number, seconds: number)
		if tween then
			tween:Cancel()
			tween = nil
		end
		if seconds <= 0 then
			p.Volume = to
		else
			local t = TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Volume = to })
			tween = t
			t:Play()
		end
	end
	local handle: any = { player = p }
	function handle.volume(_self: Handle, to: number, seconds: number?)
		if not stopped then
			settle(loop.volume * to, seconds or 0)
		end
	end
	function handle.pitch(_self: Handle, to: number)
		p.PlaybackSpeed = (loop.pitch or 1) * to
	end
	function handle.stop(_self: Handle, fadeSeconds: number?)
		if stopped then
			return
		end
		stopped = true
		local fade = fadeSeconds or 0
		settle(0, fade)
		task.delay(fade, function()
			owned:Destroy()
		end)
	end
	return handle
end

return Sfx
