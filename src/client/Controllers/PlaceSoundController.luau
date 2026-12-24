--!strict
-- PlaceSoundController: what the city around you sounds like (Config/Sounds/Places).
--   Music and machines in and at the doors of buildings, at most 3 tracks at once, started only near the player.
--   A background for each part of the island that crossfades as you move, different by night; at most 6 loops.
--   Small sounds by chance (birds, gulls, passing traffic), far ones every 10 to 40 seconds, water and wind.
-- Everything is this player's alone. The ambient crowd's voices are PeopleSoundController's, the train's
-- TrainSoundController's. Nothing here scans the map: places are data, looked up by grid cell.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local HeistMusic = require(script.Parent.HeistMusicController)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Places = require(ReplicatedStorage.Shared.Config.Sounds.Places)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local TICK = 0.25 -- water and wind; the rest every other tick
local MOST_MUSIC, MOST_BEDS = 3, 6
local CELL = 128
local FADE_IN, FADE_OUT = 1.2, 0.8
local DOOR_FULL, DOOR_GONE = 16, 36 -- studs from a door
local WALL = 12 -- studs outside a room over which it falls silent
local THROUGH = 60 -- and over which a club is still heard through its walls
local APART = 110 -- places closer than this do not share a track
local MUFFLE: Sounds.Eq = { 4, -14, -30 }
local PRISON = Vector3.new(2817, 4, 1021)

type Anchor = {
	index: number,
	kind: Places.Kind,
	at: Vector3,
	hx: number?, -- a room's half sizes; a door has none
	hz: number,
	turn: CFrame,
	track: string?,
}
type Want = { key: string, loop: Sounds.Loop, at: Vector3?, share: number, family: string? }
type Live = { handle: Sfx.Handle, spot: Attachment?, family: string? }
type Zone = { x0: number, x1: number, z0: number, z1: number, level: number }

local CITY: { Zone } = {
	{ x0 = -1250, x1 = 1250, z0 = -1250, z1 = 1330, level = 1 }, -- Downtown
	{ x0 = -1250, x1 = 1250, z0 = 1330, z1 = 2330, level = 0.6 }, -- Uptown
	{ x0 = 1900, x1 = 3700, z0 = -850, z1 = 850, level = 0.8 }, -- Eastside
	{ x0 = 1250, x1 = 2350, z0 = 700, z1 = 2100, level = 0.8 }, -- Chinatown
}
local HARBOR: { Zone } = {
	{ x0 = -3192, x1 = -1900, z0 = -1212, z1 = 70, level = 1 }, -- Harborside
	{ x0 = 2760, x1 = 4200, z0 = -2350, z1 = -1950, level = 0.8 }, -- the old town's quay
}
local AIRPORT: { Zone } = { { x0 = -2320, x1 = -1330, z0 = 60, z1 = 1400, level = 1 } }
local GREEN: { Zone } = {
	{ x0 = 5560, x1 = 6720, z0 = 1500, z1 = 2300, level = 1 }, -- the golf course
	{ x0 = -640, x1 = 2300, z0 = -4060, z1 = -3380, level = 1 }, -- vineyards
	{ x0 = -4260, x1 = -1620, z0 = 1520, z1 = 2880, level = 1 }, -- the valley's farms
}
local SUBURBS: { Zone } = {}
for _, name in { "Westbrook", "Northridge", "Sunfield", "Eastvale", "Baywood", "Palmera", "Southport" } do
	local pad = Island.pad(name)
	table.insert(SUBURBS, { x0 = pad.x0, x1 = pad.x1, z0 = pad.z0, z1 = pad.z1, level = 1 })
end

local PlaceSoundController = {}

local player = Players.LocalPlayer
local rng = Random.new()
local grid: { [number]: { Anchor } } = {}
local live: { [string]: Live } = {}
local parks: { Vector2 } = {}
local works: { Vector2 } = {}

local water: Sfx.Handle? = nil
local wind: Sfx.Handle? = nil
local wasSwimming = false
local fallSpeed = 0

-- What the last look found, for the chance sounds.
local zone = { city = 0, harbor = 0, surf = 0, airport = 0, works = 0, green = 0, suburb = 0, prison = 0 }
local indoors = 0 -- 1 inside a room
local near: Anchor? = nil -- the place with something to hear now and then
local night = false

local due: { [string]: number } = {}

local function cell(x: number, z: number): number
	return (math.floor(x / CELL) + 512) * 1024 + math.floor(z / CELL) + 512
end

local function points(text: string): { Vector2 }
	local out = {}
	for x, z in string.gmatch(text, "(%-?%d+) (%-?%d+)") do
		table.insert(out, Vector2.new(tonumber(x), tonumber(z)))
	end
	return out
end

-- The first of the kind's tracks that no place close by has taken.
local function pickTrack(a: Anchor, music: { string }): string
	local taken: { [string]: boolean } = {}
	for i = -1, 1 do
		for j = -1, 1 do
			for _, other in grid[cell(a.at.X + i * CELL, a.at.Z + j * CELL)] or {} do
				if other.track and (other.at - a.at).Magnitude < APART then
					taken[other.track] = true
				end
			end
		end
	end
	for _, name in music do
		if not taken[name] then
			return name
		end
	end
	return music[a.index % #music + 1]
end

local count = 0

local function add(kind: Places.Kind, at: Vector3, hx: number?, hz: number, yaw: number)
	count += 1
	local a: Anchor = {
		index = count,
		kind = kind,
		at = at,
		hx = hx,
		hz = hz,
		turn = CFrame.Angles(0, math.rad(yaw), 0),
		track = nil,
	}
	if kind.music then
		a.track = pickTrack(a, kind.music)
	end
	-- Into every cell it can be heard from.
	local reach = if hx then math.max(hx, hz) * 1.5 + THROUGH else DOOR_GONE
	for x = math.floor((at.X - reach) / CELL), math.floor((at.X + reach) / CELL) do
		for z = math.floor((at.Z - reach) / CELL), math.floor((at.Z + reach) / CELL) do
			local key = cell(x * CELL, z * CELL)
			local list = grid[key] or {}
			grid[key] = list
			table.insert(list, a)
		end
	end
end

local function read()
	-- In order of name, so that the tracks fall the same way every time.
	local function sorted(t: { [string]: string }): { string }
		local names = {}
		for name in t do
			table.insert(names, name)
		end
		table.sort(names)
		return names
	end
	for _, name in sorted(Places.rooms) do
		for entry in string.gmatch(Places.rooms[name], "[^;\n]+") do
			local n = string.split(string.match(entry, "^%s*(.-)%s*$") :: string, " ")
			local at = Vector3.new(tonumber(n[1]), tonumber(n[2]), tonumber(n[3]))
			add(Places.kinds[name], at, tonumber(n[4]), tonumber(n[5]) :: number, tonumber(n[6]) :: number)
		end
	end
	for _, name in sorted(Places.doors) do
		for x, y, z in string.gmatch(Places.doors[name], "(%-?%d+) (%-?%d+) (%-?%d+)") do
			add(Places.kinds[name], Vector3.new(tonumber(x), tonumber(y), tonumber(z)), nil, 0, 0)
		end
	end
	parks = points(Places.parks)
	works = points(Places.works)
end

-- Where the player is: the body, or the camera without one.
local function focus(): (Vector3?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root then
		return root.Position, root, humanoid
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else nil, nil, nil
end

-- 1 inside a zone, down to 0 over 150 studs around it.
local function within(zones: { Zone }, at: Vector3): number
	local best = 0
	for _, r in zones do
		local dx = math.max(r.x0 - at.X, 0, at.X - r.x1)
		local dz = math.max(r.z0 - at.Z, 0, at.Z - r.z1)
		best = math.max(best, r.level * math.clamp(1 - math.sqrt(dx * dx + dz * dz) / 150, 0, 1))
	end
	return best
end

local function nearPoint(list: { Vector2 }, at: Vector3, full: number, gone: number): number
	local flat = Vector2.new(at.X, at.Z)
	local best = gone
	for _, p in list do
		best = math.min(best, (p - flat).Magnitude)
	end
	return math.clamp((gone - best) / (gone - full), 0, 1)
end

local function survey(at: Vector3)
	local shore = Island.shore(at.X, at.Z)
	local high = math.clamp(1 - (at.Y - 120) / 250, 0.15, 1) -- the streets fade below a tower's roof
	zone.city = within(CITY, at) * high
	zone.harbor = within(HARBOR, at) * high
	zone.surf = math.clamp(1 - math.abs(shore - 20) / 220, 0, 1) * (1 - zone.harbor) * high
	zone.airport = within(AIRPORT, at) * high
	zone.works = nearPoint(works, at, 120, 380) * high
	zone.suburb = within(SUBURBS, at) * high
	local green = math.max(within(GREEN, at), nearPoint(parks, at, 110, 220))
	-- Open country: land that nothing else claims.
	if shore > 150 then
		local claimed = math.max(zone.city, zone.harbor, zone.airport, zone.works, zone.suburb)
		green = math.max(green, (1 - claimed) * 0.7)
	end
	zone.green = green * high
	zone.prison = math.clamp((200 - (at - PRISON).Magnitude) / 70, 0, 1)
end

-- What the places around want heard.
local function places(at: Vector3, music: { Want }, beds: { Want })
	local inside, spoken, spokenShare = 0, nil, 0.5
	for _, a in grid[cell(at.X, at.Z)] or {} do
		local share, muffled = 0, a.kind.muffled == true
		local hx = a.hx
		local offset = at - a.at
		if hx then
			local v = a.turn:VectorToObjectSpace(offset)
			local dx, dz = math.max(math.abs(v.X) - hx, 0), math.max(math.abs(v.Z) - a.hz, 0)
			local out = math.sqrt(dx * dx + dz * dz)
			local level = math.abs(offset.Y) < 30
			if muffled then
				muffled = out > 0 or not level
				local above = math.clamp((60 - math.abs(offset.Y)) / 30, 0, 1) -- floors away
				share = above * math.clamp(1 - out / THROUGH, 0, 1)
			elseif level then
				share = math.clamp(1 - out / WALL, 0, 1)
			end
			if out == 0 and level then
				inside = 1
			end
		else
			share = math.clamp((DOOR_GONE - offset.Magnitude) / (DOOR_GONE - DOOR_FULL), 0, 1)
		end
		if share <= 0.02 then
			continue
		end
		local level = share * (a.kind.level or 1)
		local from = if hx then a.at + Vector3.new(0, 3, 0) else a.at
		if a.track then
			local loop = Places.tracks[a.track]
			local key = `m{a.index}`
			local big = hx ~= nil and math.max(hx, a.hz) > 40
			if muffled or big or not hx then
				local copy = table.clone(loop)
				copy.reach = if big then "street" else "near"
				copy.eq = if muffled then MUFFLE else nil
				loop, key = copy, key .. (if muffled then "-wall" else "")
			end
			table.insert(music, { key = key, loop = loop, at = from, share = level, family = `m{a.index}` })
		end
		for _, name in a.kind.machines or {} do
			local loop = Places.machines[name]
			if not hx and loop.reach == "room" then
				local copy = table.clone(loop)
				copy.reach = "near"
				loop = copy
			end
			table.insert(beds, { key = `{name}{a.index}`, loop = loop, at = from, share = level * 0.9 })
		end
		if a.kind.extra and share > spokenShare then
			spoken, spokenShare = a, share
		end
	end
	indoors = inside
	near = spoken
end

local function background(beds: { Want })
	local open = 1 - 0.8 * indoors
	local function bed(name: string, share: number)
		if share * open > 0.05 then
			table.insert(beds, { key = name, loop = Places.beds[name], share = share * open })
		end
	end
	bed("city", zone.city * (if night then 0.6 else 1))
	bed("harbor", zone.harbor)
	bed("surf", zone.surf * (if night then 1 else 0.85))
	bed("works", zone.works * (if night then 0.6 else 1))
	bed("airport", zone.airport * (if night then 0.6 else 1))
	bed("prison", zone.prison * (if night then 0.3 else 1))
	if night then
		bed("crickets", math.max(zone.green, zone.suburb * 0.8, zone.surf * 0.3) * (1 - zone.city))
	end
end

local function stop(key: string)
	local l = live[key]
	if l == nil then
		return
	end
	live[key] = nil
	l.handle:stop(FADE_OUT)
	local spot = l.spot
	if spot then
		task.delay(FADE_OUT + 0.1, function()
			spot:Destroy()
		end)
	end
end

-- Starts, turns and stops the loops of one sort ("music" or "bed") so that the loudest wanted ones sound.
local function settle(sort: string, wants: { Want }, most: number, heard: { [string]: boolean })
	table.sort(wants, function(a, b)
		return a.share > b.share
	end)
	local played: { [Sounds.Loop | number]: boolean } = {}
	local n = 0
	for _, w in wants do
		-- Two doors of one track would play it twice over itself.
		local same: Sounds.Loop | number = if sort == "music" then w.loop.id else w.loop
		if n >= most or played[same] then
			continue
		end
		played[same] = true
		n += 1
		local key = `{sort}:{w.key}`
		heard[key] = true
		local l = live[key]
		if l == nil then
			local spot: Attachment? = nil
			if w.at then
				local at = Instance.new("Attachment")
				at.Name = "PlaceSound"
				at.Parent = Workspace.Terrain
				at.WorldPosition = w.at
				spot = at
			end
			local new: Live = { handle = Sfx.loop(w.loop, spot, 0), spot = spot, family = w.family }
			-- Stepping through a club's door carries on the same bar of the song.
			for _, other in live do
				if w.family and other.family == w.family then
					new.handle.player.TimePosition = other.handle.player.TimePosition
				end
			end
			live[key] = new
			l = new
		end
		(l :: Live).handle:volume(w.share, FADE_IN)
	end
end

local function look(at: Vector3)
	survey(at)
	local music: { Want }, beds: { Want } = {}, {}
	places(at, music, beds)
	if HeistMusic:Playing() then
		table.clear(music) -- one piece of music at a time
	end
	background(beds)
	local heard: { [string]: boolean } = {}
	settle("music", music, MOST_MUSIC, heard)
	-- Water and wind take two of the six while they sound.
	settle("bed", beds, MOST_BEDS - (if water then 1 else 0) - (if wind then 1 else 0), heard)
	for key in live do
		if not heard[key] then
			stop(key)
		end
	end
end

-- Water around a swimmer and wind around someone falling or high up.
local function elements(at: Vector3, root: BasePart?, humanoid: Humanoid?)
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local alive = humanoid ~= nil and humanoid.Health > 0
	local swimming = alive and (humanoid :: Humanoid):GetState() == Enum.HumanoidStateType.Swimming
	if swimming and not wasSwimming then
		Sfx.flat(Places.splash, math.clamp(fallSpeed / 45, 0.3, 1.6))
	end
	wasSwimming = swimming
	fallSpeed = math.max(-velocity.Y, 0)

	local swim = if swimming then math.clamp(0.35 + velocity.Magnitude / 24, 0, 1) else 0
	if swim > 0 then
		local handle = water or Sfx.loop(Places.beds.swim, nil, 0)
		water = handle
		handle:volume(swim, 0.3)
	elseif water then
		water:stop(0.4)
		water = nil
	end

	local blow = 0
	if alive and not swimming and (humanoid :: Humanoid).SeatPart == nil then
		local falling = math.clamp((-velocity.Y - 35) / 90, 0, 1)
		local height = math.clamp((at.Y - 120) / 250, 0, 1) * 0.35 * (1 - indoors)
		blow = math.max(falling, height)
	end
	if blow > 0.02 then
		local handle = wind or Sfx.loop(Places.beds.wind, nil, 0)
		wind = handle
		handle:volume(blow, 0.3)
		handle:pitch(0.9 + blow * 0.35)
	elseif wind then
		wind:stop(0.6)
		wind = nil
	end
end

-- Whether it is time for one of these, `from` to `to` seconds after the last.
local function timeFor(name: string, now: number, from: number, to: number): boolean
	local at = due[name]
	if at == nil or now >= at then
		due[name] = now + rng:NextNumber(from, to)
		return at ~= nil
	end
	return false
end

local function somewhere(at: Vector3, from: number, to: number, up: number): Vector3
	local angle, far = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(from, to)
	return at + Vector3.new(math.cos(angle) * far, up, math.sin(angle) * far)
end

local function chance(at: Vector3, now: number)
	local outside = indoors == 0
	if timeFor("birds", now, 2.5, 8) and outside and not night then
		if math.max(zone.green, zone.suburb * 0.8) > rng:NextNumber(0.2, 1) then
			Sfx.play(Places.birds, somewhere(at, 20, 60, 15))
		end
	end
	if timeFor("gulls", now, 4, 12) and outside and not night then
		if math.max(zone.harbor, zone.surf) > rng:NextNumber(0.3, 1) then
			Sfx.play(Places.gulls, somewhere(at, 25, 80, 25))
		end
	end
	if timeFor("traffic", now, 4, 10) and outside then
		if zone.city * (if night then 0.5 else 1) > rng:NextNumber(0.2, 1) then
			Sfx.play(Places.traffic, somewhere(at, 45, 90, 0))
		end
	end

	if timeFor("far", now, 10, 40) and outside then
		local could: { Sounds.Profile } = {}
		if zone.city > 0.4 then
			table.insert(could, Places.siren)
			table.insert(could, if night then Places.siren else Places.construction)
		end
		if math.max(zone.suburb, zone.city * 0.5) > 0.3 then
			table.insert(could, Places.dog)
		end
		if zone.harbor > 0.3 or zone.surf > 0.6 then
			table.insert(could, Places.shipHorn)
		end
		if zone.airport > 0.3 then
			table.insert(could, Places.plane)
			table.insert(could, Places.plane)
		end
		if zone.works > 0.3 and not night then
			table.insert(could, Places.construction)
			table.insert(could, Places.whistle)
		end
		table.insert(could, if rng:NextNumber() < 0.5 then Places.plane else Places.siren)
		local pick = could[rng:NextInteger(1, #could)]
		local up = if pick == Places.plane then 250 else 0
		Sfx.play(pick, somewhere(at, 120, 300, up))
	end

	local place = near
	if timeFor("room", now, 3, 9) and place and place.kind.extra then
		Sfx.play(Places.extras[place.kind.extra], somewhere(at, 6, 16, 0))
	end
	if timeFor("cells", now, 9, 25) and zone.prison > 0.5 then
		Sfx.play(Places.extras.prison, somewhere(at, 30, 90, 0))
	end
end

function PlaceSoundController:Start()
	task.spawn(function()
		read()
		local half = false
		while true do
			local at, root, humanoid = focus()
			if at then
				elements(at, root, humanoid)
				half = not half
				if half then
					local clock = Lighting.ClockTime
					night = clock >= 18.5 or clock < 6.25
					look(at)
					chance(at, os.clock())
				end
			end
			task.wait(TICK)
		end
	end)
end

return PlaceSoundController
