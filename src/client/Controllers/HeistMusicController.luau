--!strict
-- The music of a heist and of running from the police, in both ears (Config/Sounds/Heists). One track at a time:
--   on a job        quiet until the alarm goes or the police come, then loud; each kind of robbery has its own pair
--   off the job     a getaway track while chased with a bag, a chase track from three stars
-- A sting ends it: got away, loot banked, busted or killed. A more urgent track starts at once; anything calmer, and
-- silence, only after it has held for a few seconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Heists = require(ReplicatedStorage.Shared.Config.Sounds.Heists)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local STEP = 0.25
local FADE_IN = 2
local FADE_OUT = 2.5
local HOLD = 5 -- seconds a calmer state has to last
local CHASE_HEAT = 3
local SETTLE = 3 -- seconds after dying or an arrest in which a cleared bag or Heat means nothing

type Want = { track: Sounds.Loop, rank: number }

local HeistMusicController = {}

local player = Players.LocalPlayer

local playing: Sounds.Loop? = nil
local handle: Sfx.Handle? = nil
local rank = 0
local calmSince: number? = nil
local quietUntil = 0 -- a sting is sounding
local heldAt = -math.huge -- when the player was last down, dead, jailed or police
local wasHeat, wasBag, wasJailed, wasDead = 0, 0, false, false

local function number(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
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

local function wanted(heat: number, bag: number): Want?
	local site = player:GetAttribute("HeistSite")
	if type(site) == "string" then
		local blip = blipOf(site)
		local kind = blip and blip:GetAttribute("RobberyKind")
		if blip and type(kind) == "string" then
			local loud = blip:GetAttribute("Alarm") == true or heat > 0
			local track = if loud then Heists.loud[kind] else Heists.sneak[kind]
			return if track then { track = track, rank = if loud then 4 else 1 } else nil
		end
	end
	if heat > 0 and bag > 0 then
		return { track = Heists.getaway, rank = 3 }
	elseif heat >= CHASE_HEAT then
		return { track = Heists.chase, rank = 2 }
	end
	return nil
end

local function play(want: Want?)
	if handle then
		handle:stop(FADE_OUT)
		handle = nil
	end
	playing, rank, calmSince = nil, 0, nil
	if want then
		local new = Sfx.loop(want.track, nil, 0)
		new:volume(1, FADE_IN)
		handle, playing, rank = new, want.track, want.rank
	end
end

local function finish(sting: Sounds.Profile)
	play(nil)
	Sfx.flat(sting)
	quietUntil = os.clock() + sting.seconds
end

local function update()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local dead = humanoid ~= nil and humanoid.Health <= 0
	local jailed = player:GetAttribute("Jailed") == true
	local downed = player:GetAttribute("Downed") == true
	local police = player:GetAttribute("Police") == true
	local heat, bag = number("Heat"), number("Bag")
	local free = not (dead or jailed or downed or police)
	local now = os.clock()
	if not free then
		heldAt = now
	end
	local settled = now - heldAt > SETTLE

	if (jailed and not wasJailed) or (dead and not wasDead) then
		finish(Heists.caught)
	elseif settled and bag == 0 and wasBag > 0 then
		finish(Heists.banked)
	elseif settled and heat == 0 and wasHeat > 0 and player:GetAttribute("HeistSite") == nil then
		if playing ~= nil or wasHeat >= 2 then
			finish(Heists.escaped)
		end
	end
	wasHeat, wasBag, wasJailed, wasDead = heat, bag, jailed, dead

	if not free then
		if playing ~= nil then
			play(nil)
		end
		return
	end
	if now < quietUntil then
		return
	end
	local want = wanted(heat, bag)
	local track = if want then want.track else nil
	if track == playing then
		calmSince = nil
	elseif want ~= nil and want.rank > rank then
		play(want)
	else
		local since = calmSince or now
		calmSince = since
		if now - since >= HOLD then
			play(want)
		end
	end
end

function HeistMusicController:Playing(): boolean
	return playing ~= nil
end

function HeistMusicController:Start()
	task.spawn(function()
		while true do
			update()
			task.wait(STEP)
		end
	end)
end

return HeistMusicController
