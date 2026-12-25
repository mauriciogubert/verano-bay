--!strict
-- Limb health, pure: six limbs with their own health. The head or the chest at zero is death; an arm or a leg at zero is
-- broken until it is healed. Who carries it (attributes, limping, the gun in the other hand) is Util/Body and the animators.

export type State = { kind: string, hp: { [string]: number }, broken: { [string]: boolean } }

local Limbs = {}

Limbs.ORDER = { "Head", "Chest", "RightArm", "LeftArm", "RightLeg", "LeftLeg" }
Limbs.PARTS = {
	Head = "Head",
	Torso = "Chest",
	HumanoidRootPart = "Chest",
	["Right Arm"] = "RightArm",
	["Left Arm"] = "LeftArm",
	["Right Leg"] = "RightLeg",
	["Left Leg"] = "LeftLeg",
} :: { [string]: string }
Limbs.NAMES = {
	Head = "head",
	Chest = "chest",
	RightArm = "right arm",
	LeftArm = "left arm",
	RightLeg = "right leg",
	LeftLeg = "left leg",
} :: { [string]: string }

local function body(head: number, chest: number, arm: number, leg: number): { [string]: number }
	return { Head = head, Chest = chest, RightArm = arm, LeftArm = arm, RightLeg = leg, LeftLeg = leg }
end

Limbs.MAX = {
	player = body(50, 100, 45, 55),
	police = body(42, 85, 36, 44),
	guard = body(30, 70, 30, 38),
	civilian = body(22, 42, 22, 28),
} :: { [string]: { [string]: number } }

-- One bullet to the head ends everybody but players and the police, whatever the gun.
Limbs.ONE_TAP = { guard = true, civilian = true } :: { [string]: boolean }
Limbs.SPILL = 0.35 -- share of the damage a broken limb passes on to the chest
Limbs.MEND = 0.35 -- a broken limb works again from this fraction
Limbs.BANDAGE = 0.6 -- a bandaged limb comes back to this fraction
Limbs.REGEN_TO = 0.5
Limbs.REGEN_DELAY = 8 -- seconds without damage
Limbs.BREAK_DELAY = 25 -- the same for a broken limb
Limbs.REGEN = 0.1 -- of the maximum, a second
Limbs.BREAK_REGEN = 0.015
-- Where a shot that was not traced lands (guards' and officers' fire): cumulative chances.
local AIMED: { { any } } = {
	{ "Chest", 0.44 },
	{ "RightArm", 0.58 },
	{ "LeftArm", 0.7 },
	{ "RightLeg", 0.83 },
	{ "LeftLeg", 0.95 },
	{ "Head", 1 },
}

function Limbs.new(kind: string): State
	return { kind = kind, hp = table.clone(Limbs.MAX[kind] or Limbs.MAX.civilian), broken = {} }
end

function Limbs.max(s: State, limb: string): number
	return (Limbs.MAX[s.kind] or Limbs.MAX.civilian)[limb]
end

function Limbs.fraction(s: State, limb: string): number
	return math.clamp(s.hp[limb] / Limbs.max(s, limb), 0, 1)
end

function Limbs.isVital(limb: string): boolean
	return limb == "Head" or limb == "Chest"
end

function Limbs.isDead(s: State): boolean
	return s.hp.Head <= 0 or s.hp.Chest <= 0
end

-- 0..100 for whatever still wants one number.
function Limbs.health(s: State): number
	return 100 * math.min(Limbs.fraction(s, "Head"), Limbs.fraction(s, "Chest"))
end

-- One hit. `bullet`: a head hit by one is fatal for the kinds in ONE_TAP. Returns whether it killed.
function Limbs.hit(s: State, limb: string, damage: number, bullet: boolean?): boolean
	if damage <= 0 then
		return Limbs.isDead(s)
	end
	if limb == "Head" and bullet and Limbs.ONE_TAP[s.kind] then
		s.hp.Head = 0
		return true
	end
	local took = math.min(s.hp[limb], damage)
	s.hp[limb] -= took
	if not Limbs.isVital(limb) then
		if s.hp[limb] <= 0 then
			s.broken[limb] = true
		end
		s.hp.Chest = math.max(0, s.hp.Chest - (damage - took) * Limbs.SPILL)
	end
	return Limbs.isDead(s)
end

-- How damage that was not aimed at one limb is shared out. `roll` 0..1 picks the limb of a shot.
function Limbs.split(source: string, damage: number, roll: number): { [string]: number }
	if source == "fall" then
		return { RightLeg = damage * 0.9, LeftLeg = damage * 0.9, Chest = math.max(0, (damage - 45) * 1.82) }
	elseif source == "car" or source == "crash" then
		return {
			Chest = damage,
			RightLeg = damage * 0.7,
			LeftLeg = damage * 0.6,
			RightArm = damage * 0.3,
			LeftArm = damage * 0.2,
		}
	elseif source == "blast" or source == "grenade" then
		return {
			Head = damage * 0.3,
			Chest = damage,
			RightArm = damage * 0.55,
			LeftArm = damage * 0.55,
			RightLeg = damage * 0.6,
			LeftLeg = damage * 0.6,
		}
	end
	for _, entry in AIMED do
		if roll <= entry[2] then
			return { [entry[1]] = damage }
		end
	end
	return { Chest = damage }
end

local function mend(s: State, limb: string)
	if s.broken[limb] and Limbs.fraction(s, limb) >= Limbs.MEND then
		s.broken[limb] = nil
	end
end

-- Time passing, `idle` seconds since the last hit. Returns whether anything changed.
function Limbs.regen(s: State, dt: number, idle: number): boolean
	local changed = false
	for _, limb in Limbs.ORDER do
		local top = Limbs.max(s, limb)
		if s.broken[limb] then
			if idle >= Limbs.BREAK_DELAY then
				s.hp[limb] = math.min(top, s.hp[limb] + top * Limbs.BREAK_REGEN * dt)
				mend(s, limb)
				changed = true
			end
		elseif idle >= Limbs.REGEN_DELAY and s.hp[limb] < top * Limbs.REGEN_TO then
			s.hp[limb] = math.min(top * Limbs.REGEN_TO, s.hp[limb] + top * Limbs.REGEN * dt)
			changed = true
		end
	end
	return changed
end

-- Heals every limb by `percent` of its maximum.
function Limbs.heal(s: State, percent: number)
	for _, limb in Limbs.ORDER do
		local top = Limbs.max(s, limb)
		s.hp[limb] = math.min(top, s.hp[limb] + top * percent / 100)
		mend(s, limb)
	end
end

-- A bandage: one broken arm or leg works again. Returns whether it was broken.
function Limbs.bandage(s: State, limb: string): boolean
	if not s.broken[limb] then
		return false
	end
	s.hp[limb] = Limbs.max(s, limb) * Limbs.BANDAGE
	s.broken[limb] = nil
	return true
end

function Limbs.isFull(s: State): boolean
	for _, limb in Limbs.ORDER do
		if s.hp[limb] < Limbs.max(s, limb) then
			return false
		end
	end
	return true
end

-- The "Broken" attribute: the broken limbs in a fixed order, "" for none.
function Limbs.brokenText(s: State): string
	local list = {}
	for _, limb in Limbs.ORDER do
		if s.broken[limb] then
			table.insert(list, limb)
		end
	end
	return table.concat(list, ",")
end

-- How fast somebody with these broken limbs moves, against a healthy one.
function Limbs.pace(broken: string): number
	local right, left = string.find(broken, "RightLeg", 1, true) ~= nil, string.find(broken, "LeftLeg", 1, true) ~= nil
	return if right and left then 0.24 elseif right or left then 0.52 else 1
end

function Limbs.crawls(broken: string): boolean
	return string.find(broken, "RightLeg", 1, true) ~= nil and string.find(broken, "LeftLeg", 1, true) ~= nil
end

function Limbs.armsLeft(broken: string): number
	local n = 2
	if string.find(broken, "RightArm", 1, true) then
		n -= 1
	end
	if string.find(broken, "LeftArm", 1, true) then
		n -= 1
	end
	return n
end

local GREEN, YELLOW = Color3.fromRGB(74, 214, 98), Color3.fromRGB(250, 220, 62)
local ORANGE, RED = Color3.fromRGB(255, 146, 40), Color3.fromRGB(232, 44, 40)
Limbs.BROKEN_COLOR = Color3.fromRGB(8, 8, 10)

-- Green when healthy, then yellow, orange and red; black when broken.
function Limbs.color(fraction: number, broken: boolean): Color3
	if broken then
		return Limbs.BROKEN_COLOR
	elseif fraction >= 0.7 then
		return YELLOW:Lerp(GREEN, (fraction - 0.7) / 0.3)
	elseif fraction >= 0.4 then
		return ORANGE:Lerp(YELLOW, (fraction - 0.4) / 0.3)
	end
	return RED:Lerp(ORANGE, math.max(fraction, 0) / 0.4)
end

return Limbs
