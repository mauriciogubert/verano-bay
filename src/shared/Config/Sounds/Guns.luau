--!strict
-- Weapon sounds: a shot for every gun in Config.Weapons, the handling and reload noises, bullets landing and passing,
-- grenades, explosions and the tank. Volumes are set from each recording's measured loudness.

local Sounds = require(script.Parent)

local Guns = {}

-- id, volume, pitch, and the seconds of the recording to stop at, start at and wait before.
local function l(id: number, volume: number, pitch: number?, to: number?, from: number?, delay: number?): Sounds.Layer
	return { id = id, volume = volume, pitch = pitch, to = to, from = from, delay = delay }
end

local function profile(seconds: number, reach: string, voices: number, layers: { Sounds.Layer }): Sounds.Profile
	return { layers = layers, seconds = seconds, reach = reach, voices = voices }
end

local function gun(seconds: number, voices: number, layers: { Sounds.Layer }): Sounds.Profile
	return profile(seconds, "loud", voices, layers)
end

local function big(seconds: number, layers: { Sounds.Layer }): Sounds.Profile
	return profile(seconds, "far", 3, layers)
end

-- Low thumps, clicks and echoes mixed under the shots.
local THUMP_A = 9114688796 -- Gun 9 Mm 102
local THUMP_B = 9114689310 -- Gun 9 Mm 402
local THUMP_C = 9114697169 -- Gun Blank Ammunition 302
local THUMP_D = 9114694854 -- Gun 9 Mm Beretta 8
local THUMP_E = 9114709050 -- Gun Live Ammunition 202
local THUMP_F = 9114694655 -- Gun 9 Mm Beretta 6
local CHAMBER = 9116361515 -- Machine Gun Chamber 1
local CHAMBER_2 = 9116361560 -- Machine Gun Chamber 2
local NAIL = 9117048600 -- Nail Gun Clicking 2
local NAIL_2 = 9117048518 -- Nail Gun Clicking 1
local NAIL_3 = 9117048753 -- Nail Gun Clicking 4
local LATCH_HARD = 9116726510 -- Metal Latches 4
local LATCH_SOFT = 9116726198 -- Metal Latches 1
local LATCH_LID = 9116723292 -- Metal Latches 8
local LATCH_SNAP = 9116727042 -- Metal Latches 10
local ECHO = 9114725473 -- Gun Retort 3
local ROLL = 9113169429 -- Artillery Distant 1

Guns.shot = {
	-- Pistols
	P9 = gun(0.55, 4, {
		l(9117397964, 4.8, 1.05, 0.55), -- Pistol Single Shots 10
		l(CHAMBER, 0.5, 1.7, 0.2),
		l(THUMP_A, 0.5, 1.2, 0.2),
	}),
	BR9 = gun(0.4, 4, {
		l(9114694267, 4, 1, 0.35), -- Gun 9 Mm Beretta 1101
		l(NAIL, 1.2, 1.4, 0.12),
		l(THUMP_F, 0.6, 1.3, 0.2),
	}),
	M19 = gun(0.55, 4, {
		l(9114720229, 3.8, 0.92, 0.45), -- Gun Live Ammunition 101
		l(THUMP_B, 0.8, 0.95, 0.24),
		l(LATCH_HARD, 0.5, 1.5, 0.2),
	}),
	FN57 = gun(0.3, 4, {
		l(9114729252, 2.2, 1.25, 0.3), -- Gun Single Shots 11
		l(NAIL_3, 1.3, 1.7, 0.16),
	}),
	DE50 = gun(1.2, 4, {
		l(9119296200, 3.6, 0.8, 0.9), -- Smith Wesson 357 Magnum 3
		l(THUMP_C, 1, 0.75, 0.34),
		l(CHAMBER_2, 0.8, 0.9, 0.3),
		l(ECHO, 0.25, 0.9, 1.6, 0.8, 0.1),
	}),
	G18 = gun(0.14, 5, {
		l(9114727096, 2, 1.12, 0.16), -- Gun Single Shots 10
		l(NAIL, 0.9, 2, 0.12),
	}),
	-- Revolvers
	SNUB = gun(0.45, 4, {
		l(9119298682, 4.2, 1.15, 0.45), -- Smith Wesson 38 Revolver 2
		l(THUMP_D, 0.6, 1.3, 0.2),
	}),
	RV6 = gun(1.4, 4, {
		l(9113024574, 2.8, 0.95, 1.3), -- 357 Magnum 3
		l(THUMP_E, 0.8, 0.9, 0.3),
		l(9119297843, 1.2, 0.9, 0.9), -- Smith Wesson 357 Magnum 3
	}),
	-- SMGs
	UZI = gun(0.24, 5, {
		l(9117930925, 6, 1.1, 0.22), -- Processed Mac-10 Machine Gun 19
		l(NAIL_2, 1, 1.3, 0.12),
		l(THUMP_F, 0.4, 1.5, 0.12),
	}),
	MX = gun(0.14, 6, {
		l(9114728959, 2, 1.15, 0.16), -- Gun Single Shots 5
		l(LATCH_SOFT, 1.2, 1.8, 0.12),
	}),
	MP7 = gun(0.18, 6, {
		l(9117925041, 6, 1.35, 0.22), -- Processed Mac-10 Machine Gun 2
		l(NAIL_3, 0.8, 1.9, 0.16),
	}),
	TOM = gun(0.3, 5, {
		l(9114696738, 1.5, 0.95, 0.18), -- Gun Blank Ammunition 701
		l(9117928144, 4, 0.8, 0.22), -- Processed Mac-10 Machine Gun 20
		l(LATCH_HARD, 0.6, 0.9, 0.24),
	}),
	VEC = gun(0.1, 6, {
		l(9114727431, 2, 1.45, 0.12), -- Gun Single Shots 17
		l(NAIL, 0.7, 2.4, 0.12),
	}),
	P90 = gun(0.18, 6, {
		l(9117925540, 4, 1.55, 0.26), -- Processed Mac-10 Machine Gun 5
		l(CHAMBER, 0.6, 2.2, 0.2),
	}),
	-- Shotguns
	DB = gun(1.6, 3, {
		l(9112912602, 3.5, 0.9, 3.5, 2.76), -- 12 Gauge Shotgun 201
		l(THUMP_C, 1.3, 0.7, 0.34),
		l(9112910429, 3.5, 0.82, 0.6, 0, 0.02), -- 12 Gauge Shotgun
	}),
	R12 = gun(1, 3, {
		l(9112912379, 4.3, 0.92, 0.8), -- 12 Gauge Shotgun 101
		l(THUMP_B, 0.9, 0.85, 0.24),
	}),
	SPAS = gun(0.8, 3, {
		l(9112912844, 4.5, 0.85, 0.6), -- 12 Gauge Shotgun 301
		l(THUMP_A, 0.9, 0.9, 0.24),
		l(LATCH_HARD, 0.7, 1, 0.24),
	}),
	BEN = gun(0.45, 4, {
		l(9112910526, 4, 1.05, 0.42), -- 12 Gauge Shotgun 4
		l(THUMP_E, 0.6, 1.1, 0.25),
		l(CHAMBER_2, 0.8, 1.3, 0.3),
	}),
	AA12 = gun(0.32, 5, {
		l(9112912106, 4.5, 1, 0.32), -- 12 Gauge Shotgun 1
		l(THUMP_D, 0.8, 0.85, 0.22),
		l(NAIL_2, 1, 0.7, 0.12),
	}),
	-- Rifles
	GAL = gun(0.3, 5, {
		l(9114551929, 2.1, 1, 0.28), -- Galil Assault Rifle 6
		l(CHAMBER, 0.8, 1.2, 0.2),
	}),
	FAM = gun(0.2, 6, {
		l(9113181639, 3.6, 1.15, 0.24, 0.02), -- Assault Rifle 20
		l(NAIL_3, 0.9, 1.2, 0.16),
	}),
	M16 = gun(0.28, 5, {
		l(9116362114, 2.6, 1.08, 0.3), -- Machine Gun M-16 1
		l(LATCH_SOFT, 1.3, 1.4, 0.2),
	}),
	K7 = gun(0.42, 5, {
		l(9113182293, 1.7, 0.95, 0.38), -- Assault Rifle 5
		l(THUMP_B, 0.5, 1.05, 0.2),
		l(LATCH_HARD, 0.7, 0.8, 0.24),
	}),
	M4 = gun(0.28, 6, {
		l(9113193315, 2, 1.05, 0.3), -- Assault Rifle 1
		l(CHAMBER_2, 0.6, 1.6, 0.3),
	}),
	AUG = gun(0.34, 5, {
		l(9113198919, 1.7, 1.02, 0.3), -- Assault Rifle 3
		l(NAIL, 1, 0.9, 0.12),
	}),
	G36 = gun(0.28, 6, {
		l(9113176384, 2, 1.15, 0.32), -- Assault Rifle 3
		l(THUMP_F, 0.4, 1.4, 0.16),
	}),
	SCAR = gun(0.55, 5, {
		l(9113189096, 1.8, 0.85, 0.4), -- Assault Rifle 5
		l(THUMP_C, 0.6, 0.95, 0.3),
	}),
	-- Snipers
	MOS = big(1.9, {
		l(9118174539, 4.2, 0.9, 0.9), -- Rifle Single Shots 8
		l(THUMP_A, 0.8, 0.8, 0.24),
		l(ECHO, 0.4, 0.85, 2.3, 0.8, 0.12),
	}),
	DMR = big(0.7, {
		l(9118174272, 4, 1.05, 0.6), -- Rifle Single Shots 5
		l(CHAMBER, 1, 1, 0.2),
		l(THUMP_F, 0.5, 1, 0.2),
	}),
	SR1 = big(2.3, {
		l(9118173739, 4, 0.82, 1), -- Rifle Single Shots 1
		l(THUMP_D, 1, 0.75, 0.24),
		l(ECHO, 0.5, 0.75, 2.4, 0.8, 0.14),
	}),
	AWP = big(2.3, {
		l(9113198012, 2.3, 0.72, 0.6), -- Assault Rifle 1
		l(THUMP_C, 1.1, 0.65, 0.34),
		l(ROLL, 0.6, 1.1, 2.5, 0.68, 0.08),
	}),
	BAR50 = big(3.2, {
		l(9114689605, 2, 0.6, 0.6), -- Gun 9 Mm 802
		l(9118174271, 3.2, 0.62, 0.9), -- Rifle Single Shots 7
		l(9114841454, 4, 0.9, 2.4, 0.78), -- Howitzer Tank 1
		l(ROLL, 1, 0.85, 2.9, 0.68, 0.12),
	}),
	-- Heavy
	M249 = gun(0.16, 6, {
		l(9116337104, 2, 1.05, 0.18), -- Machine Gun 1
		l(LATCH_SOFT, 1.5, 1.2, 0.14),
		l(THUMP_B, 0.35, 1.3, 0.14),
	}),
	M60 = gun(0.32, 6, {
		l(9116343230, 2.6, 0.82, 0.24), -- Machine Gun 6
		l(THUMP_C, 0.55, 0.9, 0.26),
		l(CHAMBER_2, 0.8, 0.75, 0.24),
	}),
	RPG = big(1.6, {
		l(9120006500, 4, 0.85, 0.66), -- Thruster Blast 4
		l(9117985933, 3, 1, 1, 0.28), -- Pyro Fire Ball Burst 7
		l(THUMP_C, 1, 0.6, 0.34),
	}),
	MINI = gun(0.1, 5, {
		l(9116343569, 1.9, 1.3, 0.12), -- Machine Gun 4
		l(NAIL_2, 0.8, 2.2, 0.12),
	}),
	-- The stun gun
	STUN = profile(0.8, "near", 3, {
		l(9119594928, 2.4, 1.2, 0.82, 0.06), -- Static Zap Impact Gun Shot Buzz Twice 2
	}),
} :: { [string]: Sounds.Profile }

-- What police, guards and the helicopter fire: the client is told only where from and where to.
Guns.npcPistol = gun(0.35, 6, {
	l(9114695236, 2.3, 1, 0.3), -- Gun 9 Mm Beretta 401
	l(THUMP_A, 0.4, 1.3, 0.2),
})
Guns.npcHeavy = big(0.3, {
	l(9116335036, 2.8, 0.78, 0.22), -- Machine Gun 1
	l(THUMP_E, 0.7, 0.8, 0.22),
})

-- Handling. These are the player's own hands, so they are played flat.
local function hand(seconds: number, layers: { Sounds.Layer }): Sounds.Profile
	return profile(seconds, "close", 3, layers)
end

Guns.dry = hand(0.2, { l(NAIL_3, 1.5, 1.1, 0.2, 0.06) })
Guns.draw = hand(0.75, { l(9114701864, 0.8, 1, 0.8, 0.06) }) -- Gun From Holster 1
Guns.drawLong = hand(0.6, {
	l(9114702107, 0.6, 0.9, 0.5), -- Gun Grab Hard 1
	l(CHAMBER_2, 0.7, 1.1, 0.3, 0, 0.18),
})
Guns.holster = hand(0.4, { l(9114704545, 2.6, 1.1, 1, 0.7) }) -- Gun Holster 2
Guns.holsterLong = hand(0.85, { l(9117396716, 4, 0.85, 0.7) }) -- Pistol Handling 3
Guns.aimUp = hand(0.3, { l(9117396530, 1.6, 1, 0.3) }) -- Pistol Handling 1
Guns.aimDown = hand(0.35, { l(9117396777, 1.4, 0.85, 0.3) }) -- Pistol Handling 4
Guns.zoomIn = hand(0.15, { l(9120439258, 0.4, 1.4, 0.14) }) -- Visor Visor Up And Down 2
Guns.zoomOut = hand(0.2, { l(9120439258, 0.3, 1.05, 0.14) })
Guns.zoomStep = hand(0.15, { l(9113873357, 1.2, 1.3, 0.14) }) -- Computer Keyboard 68

-- Cycling the action.
Guns.pump = hand(0.45, { l(9119117472, 1.8, 1, 0.45) }) -- Shotgun Slide 1
Guns.pumpWorld = profile(0.45, "near", 3, Guns.pump.layers)
Guns.bolt = hand(0.75, {
	l(9116357621, 0.9, 0.95, 0.22), -- Machine Gun Bolt 4
	l(9116357355, 1.3, 0.9, 0.2, 0, 0.45), -- Machine Gun Bolt 2
})
Guns.cylinderTurn = hand(0.1, { l(NAIL, 0.8, 1.8, 0.12) })

-- Empty cases landing.
local SHELL = 9113633304 -- Bullet Shell 1
local TINK = 9116669695 -- Metal Impact 1
Guns.casing = hand(0.55, { l(SHELL, 6, 1.6, 0.8), l(TINK, 0.4, 2.8, 0.1) })
Guns.casingRifle = hand(0.7, { l(SHELL, 6, 1.2, 0.8), l(TINK, 0.5, 2.1, 0.12) })
Guns.casingShell = hand(0.95, { l(SHELL, 6, 0.8, 0.7), l(9120907222, 0.25, 1.9, 0.24, 0.1) }) -- Wood Impact 3

-- Reload steps.
local magOut = hand(0.2, { l(9117396156, 2.6, 1, 0.2, 0.02) }) -- Pistol Clip 2
local magIn = hand(0.4, { l(9117396464, 2.2, 1, 0.72, 0.55) }) -- Pistol Clip 3
local slide = hand(0.25, { l(CHAMBER, 1.3, 1.15, 0.2) })
local longOut = hand(0.35, { l(LATCH_SOFT, 2, 0.85, 0.28) })
local longIn = hand(0.3, { l(LATCH_HARD, 1, 0.9, 0.24) })
local longBolt = hand(0.2, { l(9116357621, 0.9, 1.1, 0.22) })
local cylinderOpen = hand(0.25, { l(LATCH_SNAP, 1.4, 1.3, 0.26) })
local cylinderClose = hand(0.25, { l(LATCH_SNAP, 1.6, 1, 0.26), l(NAIL, 1, 1.5, 0.12, 0, 0.05) })
local empties = hand(0.7, { l(SHELL, 6, 1.4, 0.8), l(TINK, 0.4, 2.4, 0.1), l(TINK, 0.3, 3, 0.1, 0, 0.09) })
local rounds = hand(0.5, {
	l(NAIL_2, 1.6, 1.2, 0.1),
	l(NAIL_2, 1.4, 1.35, 0.1, 0, 0.16),
	l(NAIL_2, 1.5, 1.1, 0.1, 0, 0.34),
})
local shellIn = hand(0.35, { l(9119116960, 4, 1.2, 0.4, 0.08), l(NAIL_2, 1, 0.8, 0.12, 0, 0.12) }) -- Shotgun Shells 10
local boxOut = hand(0.75, { l(9113102913, 4, 1, 0.8, 0.08), l(LATCH_SOFT, 1.6, 0.7, 0.28) }) -- Ammo Box Movement 1
local boxIn = hand(0.45, { l(LATCH_HARD, 1.2, 0.65, 0.24), l(THUMP_A, 0.3, 0.7, 0.2) })
local belt = hand(1.2, { l(9116362481, 1.3, 0.9, 0.9, 0.08), l(LATCH_LID, 1.1, 0.9, 0.5, 0, 0.6) }) -- Machine Gun Movement 2
local rocketIn = hand(1.1, { l(9118594081, 3.5, 0.7, 0.37), l(LATCH_LID, 1.3, 0.75, 0.55, 0, 0.35) }) -- Rockets Handle 5

export type Step = { at: number, sound: Sounds.Profile } -- at: share of the reload's time

local function steps(...: any): { Step }
	local list = {}
	local args = { ... }
	for i = 1, #args, 2 do
		table.insert(list, { at = args[i], sound = args[i + 1] })
	end
	return list
end

local PISTOL = steps(0.1, magOut, 0.6, magIn, 0.84, slide)
local LONG = steps(0.1, longOut, 0.56, longIn, 0.83, longBolt)
local RELOADS: { [string]: { Step } } = {
	STUN = {},
	DB = steps(0.06, cylinderOpen, 0.2, empties, 0.45, shellIn, 0.65, shellIn, 0.86, cylinderClose),
	R12 = steps(0.08, shellIn, 0.24, shellIn, 0.4, shellIn, 0.56, shellIn, 0.84, Guns.pump),
	SPAS = steps(0.06, shellIn, 0.2, shellIn, 0.34, shellIn, 0.48, shellIn, 0.62, shellIn, 0.83, Guns.pump),
	BEN = steps(0.1, shellIn, 0.25, shellIn, 0.4, shellIn, 0.55, shellIn, 0.83, longBolt),
	MOS = steps(0.05, longBolt, 0.3, rounds, 0.55, rounds, 0.82, Guns.bolt),
	SR1 = steps(0.05, longBolt, 0.3, Guns.casingRifle, 0.55, shellIn, 0.76, longBolt),
	M249 = steps(0.06, longBolt, 0.2, boxOut, 0.48, boxIn, 0.62, belt, 0.9, longBolt),
	M60 = steps(0.07, cylinderOpen, 0.2, boxOut, 0.46, boxIn, 0.6, belt, 0.88, longBolt),
	MINI = steps(0.05, longOut, 0.18, boxOut, 0.4, boxIn, 0.55, belt, 0.74, belt, 0.93, longBolt),
	RPG = steps(0.35, rocketIn, 0.82, longBolt),
}
local REVOLVER = steps(0.07, cylinderOpen, 0.22, empties, 0.52, rounds, 0.84, cylinderClose)

function Guns.reload(id: string, kind: string): { Step }
	if RELOADS[id] then
		return RELOADS[id]
	end
	if kind == "revolver" then
		return REVOLVER
	end
	return if kind == "pistol" then PISTOL else LONG
end

-- Bullets landing.
local function impact(seconds: number, layers: { Sounds.Layer }): Sounds.Profile
	return { layers = layers, seconds = seconds, reach = "near", voices = 3, jitter = 0.12 }
end

Guns.concrete = impact(0.2, {
	l(9113225186, 0.6, 1.7, 0.22), -- Axe Impact Big Hits Against Concrete 1
	l(9114103786, 0.6, 1.3, 0.12), -- Dirt Impacts 17
})
Guns.metal = impact(0.3, {
	l(9116676213, 1.8, 1.3, 0.3), -- Metal Impact Railroad Hammer 2
	l(TINK, 1.8, 1.8, 0.2),
})
Guns.wood = impact(0.2, {
	l(9120907213, 1.2, 1.3, 0.38, 0.16), -- Wood Impact 2
})
Guns.glass = impact(0.8, {
	l(9114591322, 2.2, 1.1, 0.6), -- Glass Breaks 1
	l(9114619235, 3, 1.6, 1.2, 0.12), -- Glass Tinks 4
})
Guns.dirt = impact(0.2, {
	l(9114098785, 2.4, 0.9, 0.2), -- Dirt Impacts 29
})
Guns.body = impact(0.35, {
	l(9117973532, 3, 1.1, 0.54, 0.26), -- Punch Thud 9
	l(9114482791, 2, 0.9, 0.2, 0.08), -- Flesh Kicks 1
})
Guns.ricochet = impact(0.7, {
	l(9117395846, 1, 1.2, 1.3, 0.5), -- Pistol 38 Ricochet 8
})

local MATERIALS: { [Enum.Material]: Sounds.Profile } = {
	[Enum.Material.Metal] = Guns.metal,
	[Enum.Material.CorrodedMetal] = Guns.metal,
	[Enum.Material.DiamondPlate] = Guns.metal,
	[Enum.Material.Foil] = Guns.metal,
	[Enum.Material.Wood] = Guns.wood,
	[Enum.Material.WoodPlanks] = Guns.wood,
	[Enum.Material.Glass] = Guns.glass,
	[Enum.Material.Grass] = Guns.dirt,
	[Enum.Material.LeafyGrass] = Guns.dirt,
	[Enum.Material.Ground] = Guns.dirt,
	[Enum.Material.Mud] = Guns.dirt,
	[Enum.Material.Sand] = Guns.dirt,
	[Enum.Material.Snow] = Guns.dirt,
	[Enum.Material.Fabric] = Guns.dirt,
}

-- What a bullet sounds like landing on this part.
function Guns.surface(part: Instance, material: Enum.Material): Sounds.Profile
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return Guns.body
	end
	local vehicles = workspace:FindFirstChild("Vehicles")
	if vehicles and part:IsDescendantOf(vehicles) then
		return if material == Enum.Material.Glass then Guns.glass else Guns.metal
	end
	return MATERIALS[material] or Guns.concrete
end

-- A bullet going by the ear.
Guns.flyby = profile(0.3, "close", 3, {
	l(9126089328, 6, 2.6, 1.06, 0.36), -- Synth Whooshes Airy Pass Bys
	l(NAIL, 0.8, 2.6, 0.12),
})
Guns.flyby.jitter = 0.15

-- The player's own hits.
local function tick(seconds: number, layers: { Sounds.Layer }): Sounds.Profile
	return { layers = layers, seconds = seconds, voices = 2, jitter = 0 }
end

Guns.hit = tick(0.12, { l(9113873357, 1.4, 1.8, 0.14) }) -- Computer Keyboard 68
Guns.hitHead = tick(0.2, {
	l(9116674812, 1.2, 2.2, 0.3), -- Metal Impact Railroad Hammer 2
	l(9113873357, 1, 2.2, 0.14),
})
Guns.kill = tick(0.3, {
	l(9117973375, 1.6, 1.2, 0.54, 0.28), -- Punch Thud 8
	l(9113873357, 1.2, 0.9, 0.14, 0, 0.06),
})
Guns.downed = tick(0.3, { l(9126064462, 1.4, 0.7, 0.14) }) -- Synth Fx Small High Pitch Synth Tones

-- Grenades.
Guns.pin = profile(1, "close", 2, { l(9114659662, 3.5, 1, 1, 0.06) }) -- Grenade Pull Pin 1
Guns.throw = profile(0.6, "close", 3, { l(9126089063, 5, 1.3, 0.86, 0.24) }) -- Synth Whooshes Airy Pass Bys
Guns.bounce = profile(0.4, "near", 4, { l(9114700558, 0.8, 1.2, 0.5, 0.1) }) -- Gun Drop 1

-- Explosions: the big one for anything over a grenade, and what either sounds like from far off.
Guns.blast = big(3.4, {
	l(9120379848, 2.2, 1, 2), -- Vehicle Explosion 8
	l(9125402735, 2.4, 1, 1.6), -- Boom Impact Deep Distant Thumping Hits
	l(9114220669, 0.6, 1.1, 2.6, 0.58, 0.3), -- Earthquake Debris 3
})
Guns.blastBig = big(5.2, {
	l(9114361755, 2.2, 0.85, 1.8), -- Explosion Oxyacetylene Gas 2
	l(9125402749, 3.4, 0.8, 1.6), -- Boom Impact Deep Distant Thumping Hits
	l(9114363843, 2, 0.9, 3.5, 0.32), -- Explosive Boom 1
	l(9114220676, 0.8, 0.9, 3.6, 0.6, 0.4), -- Earthquake Debris 2
})
Guns.blastFar = big(3.4, {
	l(ROLL, 2.4, 0.9, 2.6, 0.68), -- Artillery Distant 1
	l(9125402982, 2.4, 0.7, 1.6), -- Boom Impact Deep Distant Thumping Hits
})

-- The tank.
Guns.cannon = big(5.2, {
	l(9114841454, 5, 0.85, 4.3, 0.78), -- Howitzer Tank 1
	l(THUMP_C, 1.8, 0.45, 0.34),
	l(9114361763, 1.6, 0.7, 1.7), -- Explosion Oxyacetylene Gas 1
	l(9119915228, 1, 0.6, 0.4), -- Tank Impact 2
})
Guns.breech = hand(1, {
	l(LATCH_LID, 1.3, 0.55, 0.55),
	l(LATCH_HARD, 1.4, 0.55, 0.24, 0, 0.55),
})
Guns.turret = {
	id = 9114259512, -- Electric Typewriter Light Motor Hum 4
	volume = 6,
	pitch = 0.65,
	from = 0.1,
	to = 4,
	reach = "street",
} :: Sounds.Loop

-- A rocket in the air, and a car thrown by a blast.
Guns.rocket = {
	id = 9126009937, -- Super Animal Rocket By Hissing Jet Whooshes
	volume = 7,
	from = 0.3,
	to = 1.2,
	reach = "loud",
} :: Sounds.Loop
Guns.carThrown = profile(3, "street", 2, { l(9116546325, 2.4, 0.9, 2.8, 0.18) }) -- Metal Crash 1

return Guns
