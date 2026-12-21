--!strict
-- Blocky gun models, built in hosted Blender (project "Verano Bay blocky guns") and exported box by box.
-- Handle space, in studs: X right, Y up, Z back; the muzzle is at -length/2. pitch turns a box about X in degrees.
-- WeaponService builds each gun's look from these (ahead of any imported skin in ReplicatedStorage.Assets.Weapons).
-- The hand holds the handle at (0, -0.3 * height, 0.2 * length) (WeaponService tool.Grip), so grips sit there.

export type Box = {
	name: string,
	size: Vector3,
	pos: Vector3,
	pitch: number,
	color: Color3,
	neon: boolean,
}

export type GunModel = { length: number, boxes: { Box } }

local function box(name: string, size: Vector3, pos: Vector3, pitch: number, color: Color3, neon: boolean?): Box
	return { name = name, size = size, pos = pos, pitch = pitch, color = color, neon = neon == true }
end

local V = Vector3.new
local C = Color3.fromRGB

local GunModels: { [string]: GunModel } = {
	P9 = {
		length = 1.4,
		boxes = {
			box("Frame", V(0.24, 0.16, 1), V(0, -0.07, -0.15), 0, C(28, 28, 32)),
			box("FrontSight", V(0.05, 0.06, 0.05), V(0, 0.29, -0.62), 0, C(28, 28, 32)),
			box("Grip", V(0.24, 0.55, 0.3), V(0, -0.38, 0.33), -15, C(28, 28, 32)),
			box("RearSight", V(0.18, 0.06, 0.06), V(0, 0.29, 0.44), 0, C(28, 28, 32)),
			box("Slide", V(0.26, 0.26, 1.2), V(0, 0.13, -0.1), 0, C(70, 72, 80)),
			box("TriggerGuard", V(0.06, 0.05, 0.22), V(0, -0.2, 0.02), 0, C(28, 28, 32)),
		},
	},
	STUN = {
		length = 1.1,
		boxes = {
			box("Body", V(0.26, 0.3, 0.9), V(0, 0.1, -0.1), 0, C(230, 190, 40)),
			box("Cartridge", V(0.28, 0.32, 0.18), V(0, 0.1, -0.46), 0, C(28, 28, 32)),
			box("Grip", V(0.22, 0.45, 0.26), V(0, -0.25, 0.22), -15, C(28, 28, 32)),
			box("ProbeL", V(0.04, 0.04, 0.04), V(-0.07, 0.14, -0.56), 0, C(120, 124, 132)),
			box("ProbeR", V(0.04, 0.04, 0.04), V(0.07, 0.14, -0.56), 0, C(120, 124, 132)),
			box("TriggerGuard", V(0.06, 0.04, 0.18), V(0, -0.09, -0.02), 0, C(28, 28, 32)),
		},
	},
	RV6 = {
		length = 2,
		boxes = {
			box("Barrel", V(0.16, 0.2, 0.85), V(0, 0.1, -0.575), 0, C(170, 175, 210)),
			box("Cylinder", V(0.3, 0.28, 0.3), V(0, 0.04, 0), 0, C(60, 62, 82)),
			box("Frame", V(0.22, 0.3, 0.45), V(0, 0.05, 0.25), 0, C(170, 175, 210)),
			box("FrontSight", V(0.04, 0.08, 0.06), V(0, 0.27, -0.95), 0, C(170, 175, 210)),
			box("Grip", V(0.2, 0.45, 0.24), V(0, -0.22, 0.5), -25, C(110, 112, 150)),
			box("Hammer", V(0.08, 0.12, 0.1), V(0, 0.24, 0.44), 30, C(60, 62, 82)),
			box("Rib", V(0.08, 0.05, 0.85), V(0, 0.225, -0.575), 0, C(170, 175, 210)),
			box("Slot1", V(0.17, 0.06, 0.1), V(0, 0.1, -0.35), 0, C(60, 62, 82)),
			box("Slot2", V(0.17, 0.06, 0.1), V(0, 0.1, -0.55), 0, C(60, 62, 82)),
			box("Slot3", V(0.17, 0.06, 0.1), V(0, 0.1, -0.75), 0, C(60, 62, 82)),
			box("TriggerGuard", V(0.06, 0.04, 0.18), V(0, -0.13, 0.17), 0, C(60, 62, 82)),
		},
	},
	MX = {
		length = 2.2,
		boxes = {
			box("Body", V(0.28, 0.34, 1.1), V(0, 0.05, 0), 0, C(35, 42, 66)),
			box("ButtPad", V(0.24, 0.34, 0.06), V(0, -0.04, 1.07), 0, C(28, 28, 32)),
			box("Grip", V(0.18, 0.4, 0.2), V(0, -0.3, 0.42), -12, C(28, 28, 32)),
			box("Mag", V(0.16, 0.5, 0.2), V(0, -0.38, -0.08), 5, C(30, 32, 40)),
			box("Muzzle", V(0.1, 0.1, 0.15), V(0, 0.1, -1.025), 0, C(28, 28, 32)),
			box("Rail", V(0.12, 0.06, 0.9), V(0, 0.25, 0), 0, C(78, 90, 120)),
			box("Shroud", V(0.18, 0.18, 0.45), V(0, 0.1, -0.75), 0, C(78, 90, 120)),
			box("Stock", V(0.22, 0.24, 0.5), V(0, 0, 0.85), 0, C(78, 90, 120)),
			box("TriggerGuard", V(0.06, 0.04, 0.2), V(0, -0.16, 0.22), 0, C(28, 28, 32)),
		},
	},
	R12 = {
		length = 3.4,
		boxes = {
			box("Barrel", V(0.14, 0.14, 1.55), V(0, 0.12, -0.92), 0, C(88, 100, 130)),
			box("Bead", V(0.05, 0.05, 0.05), V(0, 0.215, -1.64), 0, C(200, 160, 60)),
			box("ButtPad", V(0.26, 0.38, 0.06), V(0, -0.16, 1.67), -6, C(30, 32, 40)),
			box("Forend", V(0.24, 0.2, 0.55), V(0, -0.04, -0.8), 0, C(150, 72, 40)),
			box("MagTube", V(0.12, 0.12, 1.2), V(0, -0.04, -0.75), 0, C(78, 90, 120)),
			box("Receiver", V(0.28, 0.34, 0.7), V(0, 0.04, 0.2), 0, C(88, 100, 130)),
			box("Stock", V(0.24, 0.34, 0.8), V(0, -0.12, 1.25), -6, C(150, 72, 40)),
			box("TriggerGuard", V(0.06, 0.04, 0.2), V(0, -0.17, 0.42), 0, C(30, 32, 40)),
			box("Grip", V(0.22, 0.26, 0.36), V(0, -0.1, 0.72), -12, C(150, 72, 40)),
		},
	},
	K7 = {
		length = 3.2,
		boxes = {
			box("Barrel", V(0.12, 0.12, 1), V(0, 0.1, -1.1), 0, C(46, 56, 92)),
			box("BrassDot", V(0.07, 0.06, 0.06), V(0, 0.1, -1.5), 0, C(200, 160, 60)),
			box("ButtPlate", V(0.26, 0.46, 0.06), V(0, -0.06, 1.57), 0, C(46, 56, 92)),
			box("FrontPost", V(0.06, 0.18, 0.06), V(0, 0.24, -1.45), 0, C(46, 56, 92)),
			box("GasTube", V(0.1, 0.08, 0.55), V(0, 0.2, -0.7), 0, C(46, 56, 92)),
			box("Grip", V(0.2, 0.42, 0.2), V(0, -0.3, 0.62), -15, C(150, 72, 40)),
			box("Handguard", V(0.28, 0.26, 0.6), V(0, 0.02, -0.7), 0, C(150, 72, 40)),
			box("MagBottom", V(0.18, 0.3, 0.22), V(0, -0.56, -0.04), 25, C(30, 32, 40)),
			box("MagTop", V(0.18, 0.35, 0.24), V(0, -0.3, 0.05), 10, C(30, 32, 40)),
			box("RearBlock", V(0.26, 0.12, 0.3), V(0, 0.3, 0.5), 0, C(78, 90, 120)),
			box("Receiver", V(0.3, 0.38, 1.1), V(0, 0.05, 0.15), 0, C(46, 56, 92)),
			box("StockTop", V(0.24, 0.16, 0.82), V(0, 0.06, 1.1), 0, C(150, 72, 40)),
			box("StockWedge", V(0.24, 0.28, 0.82), V(0, -0.14, 1.12), -8, C(150, 72, 40)),
			box("TriggerGuard", V(0.06, 0.04, 0.24), V(0, -0.21, 0.38), 0, C(30, 32, 40)),
		},
	},
	SR1 = {
		length = 4.2,
		boxes = {
			box("Barrel", V(0.1, 0.1, 1.9), V(0, 0.1, -1.1), 0, C(30, 32, 40)),
			box("Bolt", V(0.2, 0.06, 0.06), V(0.17, 0.12, 0.7), 0, C(120, 124, 132)),
			box("Brake", V(0.16, 0.16, 0.18), V(0, 0.1, -2.01), 0, C(30, 32, 40)),
			box("ButtPad", V(0.26, 0.42, 0.06), V(0, -0.1, 2.07), 0, C(30, 32, 40)),
			box("Cheek", V(0.22, 0.1, 0.6), V(0, 0.13, 1.4), 0, C(70, 85, 120)),
			box("Eyepiece", V(0.22, 0.22, 0.12), V(0, 0.42, 0.84), 0, C(28, 28, 32)),
			box("Forend", V(0.26, 0.26, 0.9), V(0, -0.02, -0.55), 0, C(70, 85, 120)),
			box("Grip", V(0.2, 0.42, 0.22), V(0, -0.3, 0.82), -15, C(30, 32, 40)),
			box("Lens", V(0.2, 0.2, 0.02), V(0, 0.42, -0.37), 0, C(60, 220, 255), true),
			box("Mag", V(0.16, 0.3, 0.24), V(0, -0.22, 0.35), 0, C(30, 32, 40)),
			box("MountFront", V(0.08, 0.14, 0.08), V(0, 0.27, 0.05), 0, C(28, 28, 32)),
			box("MountRear", V(0.08, 0.14, 0.08), V(0, 0.27, 0.6), 0, C(28, 28, 32)),
			box("Receiver", V(0.28, 0.32, 1), V(0, 0.05, 0.35), 0, C(40, 50, 80)),
			box("ScopeBell", V(0.26, 0.26, 0.18), V(0, 0.42, -0.27), 0, C(28, 28, 32)),
			box("ScopeTube", V(0.18, 0.18, 1), V(0, 0.42, 0.3), 0, C(28, 28, 32)),
			box("Stock", V(0.24, 0.32, 1.24), V(0, -0.08, 1.42), 0, C(70, 85, 120)),
			box("TriggerGuard", V(0.06, 0.04, 0.2), V(0, -0.16, 0.62), 0, C(30, 32, 40)),
		},
	},
}

return GunModels
