--!strict
-- Car crumple maths (pure: no Instances, no services). The server turns a hard enough hit into a small state: a level
-- 0..1 per body zone, and for the four sides where along that side the hit was. It is the car Model's "Crumple"
-- attribute. Every car mesh hangs in the same grid of bones (LATTICE, baked by Tools.Kit_Cars), and `move` says where a
-- point of the body goes: clients move the bones with it, the wheels follow it, and the server fits the car's hull
-- to it (`box`), so what you see is what you bump into.
-- Car space: front = -Z, right = +X, up = +Y, the ground at y = 0.

export type State = {
	Front: number,
	Rear: number,
	Left: number,
	Right: number,
	Top: number,
	FrontAt: number, -- -1 (left corner) .. 1 (right corner)
	RearAt: number,
	LeftAt: number, -- -1 (nose) .. 1 (tail)
	RightAt: number,
}
export type Dir = { X: number, Y: number, Z: number }

local Crumple = {}

Crumple.ZONES = { "Front", "Rear", "Left", "Right", "Top" }
Crumple.SPOTS = { "FrontAt", "RearAt", "LeftAt", "RightAt" }

-- Below this change of speed (studs/s) a car only bumps: no dent at all. FULL is a total wreck in one go.
Crumple.THRESHOLD = 42
Crumple.FULL = 135

-- The bones: shares of half the width, of the height, of half the length.
Crumple.LATTICE = {
	x = { -1, -0.5, 0, 0.5, 1 },
	y = { 0.12, 0.5, 1 },
	z = { -1, -0.88, -0.74, -0.58, -0.42, -0.24, 0.08, 0.4, 0.6, 0.8, 1 },
}

-- Section names on future sectioned bodies (parts with a "Section" attribute) -> zone.
Crumple.SECTION_ZONE = {
	FrontBumper = "Front",
	Hood = "Front",
	Grille = "Front",
	HeadlightL = "Front",
	HeadlightR = "Front",
	FenderFL = "Front",
	FenderFR = "Front",
	RearBumper = "Rear",
	Trunk = "Rear",
	TaillightL = "Rear",
	TaillightR = "Rear",
	FenderRL = "Rear",
	FenderRR = "Rear",
	DoorFL = "Left",
	DoorRL = "Left",
	MirrorL = "Left",
	DoorFR = "Right",
	DoorRR = "Right",
	MirrorR = "Right",
	Roof = "Top",
	Windshield = "Top",
	RearGlass = "Top",
} :: { [string]: string }

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- Zone names are strings, so levels are read and written through an untyped view.
local function level(state: State, zone: string): number
	local view: any = state
	return view[zone]
end

local function setLevel(state: State, zone: string, value: number)
	local view: any = state
	view[zone] = value
end

function Crumple.new(): State
	return { Front = 0, Rear = 0, Left = 0, Right = 0, Top = 0, FrontAt = 0, RearAt = 0, LeftAt = 0, RightAt = 0 }
end

-- dir: from the car's centre toward where it was hit, in the car's own space.
function Crumple.weights(dir: Dir): State
	local raw: { [string]: number } = {
		Front = math.max(0, -dir.Z),
		Rear = math.max(0, dir.Z),
		Left = math.max(0, -dir.X),
		Right = math.max(0, dir.X),
		Top = math.max(0, dir.Y),
	}
	local strongest = 0
	for _, zone in Crumple.ZONES do
		local squared = raw[zone] * raw[zone]
		raw[zone] = squared
		strongest = math.max(strongest, squared)
	end
	local out = Crumple.new()
	if strongest <= 0 then
		return out
	end
	for _, zone in Crumple.ZONES do
		setLevel(out, zone, raw[zone] / strongest)
	end
	return out
end

function Crumple.severity(relativeSpeed: number): number
	if relativeSpeed < Crumple.THRESHOLD then
		return 0
	end
	return math.min(1, 0.25 + 0.75 * (relativeSpeed - Crumple.THRESHOLD) / (Crumple.FULL - Crumple.THRESHOLD))
end

-- at: where the car was hit, as shares of half its width (X) and half its length (Z). A second hit on the same side
-- adds a part of itself and pulls the dent towards it.
function Crumple.add(state: State, dir: Dir, severity: number, at: { X: number, Z: number }?): State
	local w = Crumple.weights(dir)
	local out = Crumple.new()
	for _, zone in Crumple.ZONES do
		local old, new = level(state, zone), severity * level(w, zone)
		setLevel(out, zone, math.min(1, math.max(old, new) + 0.45 * math.min(old, new)))
		if zone ~= "Top" then
			local spot = level(state, zone .. "At")
			if at and new > 0.05 then
				local here = if zone == "Front" or zone == "Rear" then at.X else at.Z
				spot = (spot * old + math.clamp(here, -1, 1) * new) / (old + new)
			end
			setLevel(out, zone .. "At", spot)
		end
	end
	return out
end

local function round2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

function Crumple.encode(state: State): string
	local parts = {}
	for _, list in { Crumple.ZONES, Crumple.SPOTS } do
		for _, name in list do
			table.insert(parts, tostring(round2(level(state, name))))
		end
	end
	return table.concat(parts, ",")
end

function Crumple.decode(text: any): State
	local out = Crumple.new()
	if type(text) ~= "string" then
		return out
	end
	local parts = string.split(text, ",")
	local zones = #Crumple.ZONES
	if #parts ~= zones and #parts ~= zones + #Crumple.SPOTS then
		return out
	end
	local values = {}
	for i, part in parts do
		local n = tonumber(part)
		if n == nil or n ~= n then
			return out
		end
		values[i] = n
	end
	for i, value in values do
		if i <= zones then
			setLevel(out, Crumple.ZONES[i], clamp01(value))
		else
			setLevel(out, Crumple.SPOTS[i - zones], math.clamp(value, -1, 1))
		end
	end
	return out
end

-- How hard a point across the hit side is pushed: most where the hit was, less away from it, never nothing.
local function reach(along: number, at: number, least: number, width: number): number
	local d = (along - at) / width
	return least + (1 - least) * math.exp(-d * d)
end

local END_FROM = 0.27 -- the crush zone at either end starts this far from the middle (shares of half the length)
local END_DEPTH = 0.36
local SIDE_FROM = 0.3
local SIDE_DEPTH = 0.42

-- Where a point of the straight body goes. w, h, l: half width, height, half length of the car.
function Crumple.move(
	x: number,
	y: number,
	z: number,
	s: State,
	w: number,
	h: number,
	l: number
): (number, number, number)
	local nx, ny, nz = x, y, z
	local high = clamp01((y / h - 0.12) / 0.5)
	for _, e in { { s.Front, s.FrontAt, -1 }, { s.Rear, s.RearAt, 1 } } do
		local amount, at, way = e[1], e[2], e[3]
		local t = clamp01((way * z / l - END_FROM) / (1 - END_FROM))
		if amount > 0 and t > 0 then
			local push = amount * reach(x / w, at, 0.42, 0.85)
			nz -= way * push * t ^ 1.25 * END_DEPTH * l
			-- The lid buckles up, the bumper sags, the corner that was hit is dragged inwards.
			ny += push * (0.21 * h * high * math.sin(t * math.pi) ^ 2 - 0.07 * h * t * t)
			nx -= push * t * t * 0.1 * w * (x / w + at * 0.6)
		end
	end
	for _, e in { { s.Left, s.LeftAt, -1 }, { s.Right, s.RightAt, 1 } } do
		local amount, at, way = e[1], e[2], e[3]
		local t = clamp01((way * x / w - SIDE_FROM) / (1 - SIDE_FROM))
		if amount > 0 and t > 0 then
			nx -= way * amount * reach(z / l, at, 0.12, 0.42) * t * SIDE_DEPTH * w
			ny += amount * reach(z / l, at, 0, 0.42) * t * 0.05 * h
		end
	end
	if s.Top > 0 then
		local up = clamp01((y / h - 0.5) / 0.5)
		ny -= s.Top * up * 0.24 * h * (1 - 0.35 * (x / w) * (x / w))
		nx += s.Top * up * 0.07 * w
	end
	return nx, ny, nz
end

-- The bent car's box: x from, x to, z from, z to. It lies at the average depth of each side, so other cars end up
-- against the metal, not in the air before it.
function Crumple.box(s: State, w: number, h: number, l: number): (number, number, number, number)
	local function mean(axis: number, list: { { number } }): number
		local sum = 0
		for _, p in list do
			local v = { Crumple.move(p[1] * w, 0.4 * h, p[2] * l, s, w, h, l) }
			sum += v[axis]
		end
		return sum / #list
	end
	return mean(1, { { -1, -0.5 }, { -1, 0 }, { -1, 0.5 } }),
		mean(1, { { 1, -0.5 }, { 1, 0 }, { 1, 0.5 } }),
		mean(3, { { -0.7, -1 }, { 0, -1 }, { 0.7, -1 } }),
		mean(3, { { -0.7, 1 }, { 0, 1 }, { 0.7, 1 } })
end

-- The zone a small part belongs to, from its centre in car space.
function Crumple.zoneOf(
	cx: number,
	cy: number,
	cz: number,
	halfWidth: number,
	halfLength: number,
	yStart: number
): string
	if cz < -0.45 * halfLength then
		return "Front"
	elseif cz > 0.45 * halfLength then
		return "Rear"
	elseif cx < -0.55 * halfWidth then
		return "Left"
	elseif cx > 0.55 * halfWidth then
		return "Right"
	elseif cy > yStart then
		return "Top"
	end
	return "Core"
end

-- Deterministic value in -1..1, so every client bends the same part the same way.
function Crumple.jitter(index: number, salt: number): number
	local s = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return (s - math.floor(s)) * 2 - 1
end

return Crumple
