-- Kit_Police: district police station, police helicopter, dog, and the army base (built with MeshKit).
--   local P = require(...Kit_Police:Clone())   P.build(name, MK) -> K   (then K:preview(cf) or K:finish())
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local T = {}

local NAVY, BLUE, BRIGHT, GOLD = "#1a2f63", "#2c66d8", "#1450f0", "#e8b63c"
local WALL, WALL2, WALL3, TRIM = "#e2e5ea", "#c4cad4", "#9aa3b2", "#f4f5f7"
local TAR, KERB, LINE = "#4a4d56", "#b9bdc4", "#f2f2ee"
local GLASS = "#22375e"
local OLIVE, OLIVE2, OLIVE3, SAND, SAND2 = "#5f6b43", "#4d5736", "#3b4429", "#b9a882", "#a08f6a"

local function star(K, x, y, z, r, col, ring)
	K:layer("trim"):color(col)
	for i = 0, 6 do
		local a, b, c = i / 7 * math.pi * 2, (i + 0.5) / 7 * math.pi * 2, (i - 0.5) / 7 * math.pi * 2
		local tip = V(x + math.sin(a) * r, y + math.cos(a) * r, z)
		local l = V(x + math.sin(c) * r * 0.62, y + math.cos(c) * r * 0.62, z)
		local rr = V(x + math.sin(b) * r * 0.62, y + math.cos(b) * r * 0.62, z)
		local mid = V(x, y, z - 0.35)
		K:tri(mid, l, tip, col)
		K:tri(mid, tip, rr, "#c9962a")
	end
	K:color(ring)
	local pts = {}
	for i = 0, 11 do
		local a = -i / 12 * math.pi * 2
		table.insert(pts, V(x - math.sin(a) * r * 0.42, y + math.cos(a) * r * 0.42, z - 0.4))
	end
	K:poly(pts)
	local rev = {}
	for i = #pts, 1, -1 do
		rev[#rev + 1] = pts[i]
	end
	K:poly(rev)
end

local function windows(K, x0, x1, y, h, z, n, seed)
	local rng = Random.new(seed)
	local step = (x1 - x0) / n
	for i = 1, n do
		local x = x0 + (i - 0.5) * step
		K:layer("trim"):color(TRIM):box(x, y - 0.4, z, step - 1.2, h + 0.8, 0.5)
		if rng:NextNumber() < 0.5 then
			K:layer("lit"):color("#a9c4d8"):panel("f", x, y, step - 2, h, -z, 0.32)
		else
			K:layer("glass"):color(GLASS):panel("f", x, y, step - 2, h, -z, 0.32)
		end
		K:layer("trim"):color(TRIM):box(x, y, z - 0.3, 0.25, h, 0.2)
	end
end

function T.PD_Station(MK)
	local K = MK.new("PD_Station")
	K:size(92, 66, 46)
	K.collide = { paint = "precise", trim = "none" }
	K.tints = { "#ffffff", "#f1e8da", "#dfe6ee" }
	-- yard
	K:layer("paint"):color(TAR):box(0, 0, 0, 92, 0.35, 66)
	K:color("#aeb4bf"):box(-13, 0.3, -27, 40, 0.12, 11)
	-- main block
	K:color(WALL):box(-13, 0.3, 5, 62, 27, 44, { top = "#8b929e" })
	K:color(WALL2):box(-13, 0.3, 5, 63, 3, 45)
	-- parapet
	for _, b in { { -13, -17, 64, 1.2 }, { -13, 27, 64, 1.2 } } do
		K:color(NAVY):box(b[1], 26.4, b[2], b[3], 2.6, b[4])
	end
	for _, x in { -44.4, 18.4 } do
		K:color(NAVY):box(x, 26.4, 5, 1.2, 2.6, 45.2)
	end
	-- garage wing with three bays
	K:color(WALL2):box(32, 0.3, 9, 28, 17, 36, { top = "#8b929e" })
	K:color(NAVY):box(32, 16.6, -9.2, 29, 2, 1.2)
	K:box(32, 16.6, 27.2, 29, 2, 1.2)
	K:box(46, 16.6, 9, 1.2, 2, 37.4)
	K:layer("trim")
	for i = -1, 1 do
		local x = 32 + i * 9.2
		K:color("#3a4152"):box(x, 0.35, -9.2, 7.6, 11.6, 0.5)
		for j = 0, 6 do
			K:color(if j % 2 == 0 then "#dfe3ea" else "#cfd4dd"):box(x, 0.5 + j * 1.55, -9.5, 6.8, 1.5, 0.3)
		end
		K:color(GOLD):box(x, 12.1, -9.4, 7.6, 0.5, 0.5)
		K:color("#cfd4dd"):box(x, 13, -9.35, 2, 2, 0.3)
	end
	-- blue stripe all round, corner fins
	K:layer("trim")
	K:color(BLUE):box(-13, 13, -17.1, 62.6, 1.3, 0.5)
	K:box(-44.2, 13, 5, 0.5, 1.3, 44.6)
	K:box(-13, 13, 27.1, 62.6, 1.3, 0.5)
	windows(K, -43, -23, 4.4, 6.4, -17, 4, 3)
	windows(K, -2, 17, 4.4, 6.4, -17, 4, 4)
	windows(K, -43, -23, 16.4, 7, -17, 4, 5)
	windows(K, -2, 17, 16.4, 7, -17, 4, 6)
	-- side and back windows
	for _, y in { 4.4, 16.4 } do
		for i = 0, 5 do
			local z = -13 + i * 7
			K:layer("trim"):color(TRIM):box(-44.2, y - 0.4, z, 0.4, 7.2, 5)
			K:layer(if (i + y) % 2 < 1 then "lit" else "glass"):color(if (i + y) % 2 < 1 then "#a9c4d8" else GLASS):panel("l", z, y, 4.2, 6.4, 44.2, 0.3)
			local x = -40 + i * 9.6
			K:layer("trim"):color(TRIM):box(x, y - 0.4, 27.2, 6, 7.2, 0.4)
			K:layer(if (i + y) % 3 < 1 then "lit" else "glass"):color(if (i + y) % 3 < 1 then "#a9c4d8" else GLASS):panel("k", x, y, 5.2, 6.4, 27.2, 0.3)
		end
	end
	-- entrance tower
	K:layer("paint"):color("#3c5796"):box(-12.5, 0.3, -19, 18, 34, 7, { top = NAVY })
	K:layer("trim"):color(NAVY):box(-12.5, 0.4, -22.7, 13, 11.4, 0.5)
	K:layer("lit"):color("#cfe2f2"):panel("f", -15.4, 1, 5.2, 9.6, 22.95, 0.2)
	K:panel("f", -9.6, 1, 5.2, 9.6, 22.95, 0.2)
	K:layer("trim"):color("#c6ccd6"):box(-12.5, 1, -23.2, 0.4, 9.6, 0.3)
	K:color(GOLD):box(-13.3, 5, -23.35, 0.3, 2.4, 0.3)
	K:box(-11.7, 5, -23.35, 0.3, 2.4, 0.3)
	K:layer("paint"):color(NAVY):box(-12.5, 11.8, -26, 22, 1.4, 8)
	for _, x in { -22.4, -2.6 } do
		K:color(WALL2):box(x, 0.3, -28.8, 1.4, 11.6, 1.4)
	end
	K:layer("neon"):color(BRIGHT):box(-12.5, 11.6, -30.1, 22.2, 0.35, 0.3)
	K:layer("neon"):color(BRIGHT):box(-21.7, 0.6, -22.7, 0.4, 33, 0.3)
	K:box(-3.3, 0.6, -22.7, 0.4, 33, 0.3)
	star(K, -12.5, 25.2, -22.8, 6, GOLD, NAVY)
	K:sign("V", -12.5, 25.2, -23.45, 3.6, 3.6, "f", { ink = "#ffffff" })
	K:sign("POLICE", -12.5, 15.6, -22.75, 15, 3.4, "f", { ink = "#ffffff", glow = true })
	K:sign("POLICE", 7.5, 27.7, -17.75, 20, 2.3, "f", { ink = "#ffffff", glow = true })
	K:sign("POLICE GARAGE", 32, 17.6, -9.95, 18, 1.7, "f", { ink = "#ffffff" })
	K:sign("POLICE", 0, 21, 27.6, 24, 4, "k", { ink = "#2c66d8" })
	-- helipad on the roof
	K:layer("paint"):color("#59606c"):cyl(-20, 27.3, 8, 15, 1.4, 8, { top = "#6a717d" })
	K:layer("trim"):color("#f2f2ee")
	local function flatRing(r0, r1, y, n)
		for i = 1, n do
			local a, b = (i - 1) / n * math.pi * 2, i / n * math.pi * 2
			local function p(r, t)
				return V(-20 + math.cos(t) * r, y, 8 + math.sin(t) * r)
			end
			K:quad(p(r0, a), p(r0, b), p(r1, b), p(r1, a))
		end
	end
	flatRing(10, 11, 28.75, 20)
	for _, b in { { -23.4, 8, 1.8, 10 }, { -16.6, 8, 1.8, 10 }, { -20, 8, 5.4, 1.8 } } do
		K:box(b[1], 28.7, b[2], b[3], 0.1, b[4])
	end
	K:layer("neon"):color("#e02a3c")
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		K:box(-20 + math.cos(a) * 13.4, 28.7, 8 + math.sin(a) * 13.4, 0.6, 0.5, 0.6)
	end
	-- roof kit
	K:layer("trim"):color("#c9ced6"):box(6, 27.3, 14, 7, 4, 6, { top = "#aab1bd" })
	K:box(7, 27.3, 2, 5, 3, 5, { top = "#aab1bd" })
	K:color("#59606c"):cyl(6, 31.3, 14, 1.8, 0.4, 10)
	K:color("#c6ccd6"):box(13, 27.3, 20, 0.7, 18, 0.7)
	for i = 0, 2 do
		K:box(13, 33 + i * 4, 20, 5 - i, 0.35, 0.35)
	end
	K:layer("neon"):color("#f0243c"):box(13, 45.2, 20, 0.9, 0.9, 0.9)
	-- flagpole, bollards, planters, bay lines
	K:layer("trim"):color("#d9dde3"):cyl(-39, 0.3, -27, 0.3, 26, 6)
	K:color(GOLD):blob(-39, 26.6, -27, 0.6, 0.6, 0.6, 2, 0)
	K:color(BLUE):box(-34.8, 20, -27, 8, 5, 0.15, { bottom = true })
	K:color("#f4f5f7"):box(-34.8, 21.8, -27, 8.04, 1.5, 0.2, { bottom = true })
	for i = 0, 5 do
		K:color(if i % 2 == 0 then GOLD else GOLD):cyl(-26 + i * 5.4, 0.3, -32, 0.45, 3, 8)
	end
	for _, x in { -30, 5 } do
		K:color("#8b929e"):box(x, 0.3, -28, 7, 1.6, 4)
		K:color("#4f8f3c"):blob(x - 1.5, 2.6, -28, 2, 1.6, 1.6, x + 40)
		K:color("#5da047"):blob(x + 1.6, 2.5, -28, 1.7, 1.4, 1.5, x + 41)
	end
	K:color(LINE)
	for i = 0, 3 do
		K:box(18.2 + i * 9.2, 0.35, -21, 0.4, 0.06, 20)
	end
	return K
end

-- Twin-boom-free, single rotor police helicopter; rotors are separate kits so that the game can spin them.
function T.PD_Heli(MK)
	local K = MK.new("PD_Heli")
	K:size(9, 32, 11)
	K.collide = { paint = "hull", trim = "none" }
	local W, B = "#eef0f3", NAVY
	-- fuselage: rings from nose to boom, points counter-clockwise seen from the front
	local function ring(z, w, y0, y1, k)
		local pts, n = {}, 10
		for i = 0, n - 1 do
			local a = -(i + 0.5) / n * math.pi * 2
			local cx, cy = math.cos(a), math.sin(a)
			cx = math.sign(cx) * math.abs(cx) ^ (k or 0.7)
			cy = math.sign(cy) * math.abs(cy) ^ (k or 0.7)
			pts[i + 1] = V(cx * w, (y0 + y1) / 2 + cy * (y1 - y0) / 2, z)
		end
		return pts
	end
	local cols = {}
	for i = 1, 10 do
		cols[i] = if i >= 1 and i <= 5 then B else W
	end
	K:layer("paint")
	K:loft({ ring(-11, 0.5, 2.6, 3.6), ring(-10, 2.1, 1.7, 4.6), ring(-7.5, 3.3, 1.2, 6.6), ring(-3.5, 3.8, 1, 8), ring(1.5, 3.7, 1.1, 8), ring(5, 2.6, 2.4, 7.6), ring(7.5, 1.3, 4.2, 7), ring(17, 0.7, 5.2, 6.5), ring(18.6, 0.4, 5.6, 6.4) }, cols, { caps = true })
	-- glass: the bubble and the side doors
	K:layer("glass"):color("#1c2c46")
	K:loft({ ring(-10.4, 1.7, 2.7, 4.5), ring(-7.6, 3.36, 2.9, 6.7), ring(-5.2, 3.72, 3.2, 7.5) }, { "#22375e", "#22375e", "#22375e", "#22375e", "#22375e", "#2c4a7c", "#2c4a7c", "#2c4a7c", "#2c4a7c", "#2c4a7c" })
	K:layer("trim"):color("#1c2c46")
	for _, s in { -1, 1 } do
		K:box(s * 3.72, 3.6, -2.6, 0.3, 3, 3.6)
		K:box(s * 3.72, 3.6, 1.2, 0.3, 3, 2.6)
		-- skids
		K:color("#2b2e36"):box(s * 3.6, 0, -1.5, 0.5, 0.45, 15, { bottom = true })
		K:box(s * 3.6, 0.1, -9.2, 0.45, 0.5, 1.4, { bottom = true })
		for _, z in { -5, 2 } do
			K:box(s * 3.1, 0.3, z, 0.4, 1.6, 0.5)
		end
		K:color("#1c2c46")
		-- tail plane
		K:color(NAVY):box(s * 2, 5.7, 14.5, 3.4, 0.3, 1.8, { bottom = true })
		K:box(s * 3.7, 5, 14.5, 0.25, 1.8, 2.2, { bottom = true })
		K:color("#1c2c46")
	end
	K:color(NAVY):box(0, 6.2, 17.6, 0.4, 4.6, 2, { taper = { 1, 0.6 }, shift = { 0, 0.8 } })
	K:color("#c9ced6"):box(0, 7.9, 0, 3, 1.3, 6, { taper = 0.8 })
	K:color("#3a3e48"):cyl(0, 9, -0.4, 0.45, 1.5, 8)
	-- camera ball and searchlight
	K:color("#2b2e36"):blob(0, 0.9, -8.4, 0.9, 0.9, 0.9, 3, 0.02)
	K:cyl(1.8, 0.2, -6.4, 0.7, 1, 10, { bottom = true })
	K:layer("neon"):color("#fff4d0"):cyl(1.8, 0.1, -6.4, 0.55, 0.15, 10, { bottom = true })
	K:color("#f0243c"):box(-3.75, 4.6, 4, 0.3, 0.4, 0.4, { bottom = true })
	K:color("#1fd85a"):box(3.75, 4.6, 4, 0.3, 0.4, 0.4, { bottom = true })
	K:color("#f0243c"):box(0, 10.8, 18.4, 0.4, 0.4, 0.4, { bottom = true })
	K:sign("POLICE", -2.05, 5.4, 9.8, 6, 1.1, 90, { ink = "#1a2f63" })
	K:sign("POLICE", 2.05, 5.4, 9.8, 6, 1.1, -90, { ink = "#1a2f63" })
	return K
end

function T.PD_Rotor(MK)
	local K = MK.new("PD_Rotor")
	K:size(34, 34, 1)
	K.collide = { trim = "none" }
	K:layer("trim")
	for i = 0, 3 do
		K:at(ANG(0, i * math.pi / 2, 0), function()
			K:color("#23262d"):box(8.6, -0.1, 0, 16.6, 0.2, 1.1, { bottom = true })
			K:color("#e8b63c"):box(16.6, -0.12, 0, 1, 0.24, 1.15, { bottom = true })
		end)
	end
	K:color("#4a4f5a"):cyl(0, -0.4, 0, 1, 0.8, 8, { bottom = true })
	return K
end

function T.PD_TailRotor(MK)
	local K = MK.new("PD_TailRotor")
	K:size(1, 5, 5)
	K.collide = { trim = "none" }
	K:layer("trim"):color("#23262d")
	K:box(0, -2.4, 0, 0.15, 4.8, 0.5, { bottom = true })
	K:box(0, -0.25, 0, 0.15, 0.5, 4.8, { bottom = true })
	K:color("#4a4f5a"):box(0, -0.4, 0, 0.5, 0.8, 0.8, { bottom = true })
	return K
end

-- A shepherd: body with head and tail; the legs are separate (PD_DogLeg).
function T.PD_Dog(MK)
	local K = MK.new("PD_Dog")
	K:size(1.4, 5, 3)
	K.collide = { trim = "none" }
	K:layer("trim")
	local TAN, BLK, DK = "#b0793f", "#26201c", "#7a4f28"
	K:color(TAN):box(0, 1.5, -0.8, 1.25, 1.2, 1.7, { bottom = true, taper = 0.85 })
	K:color(BLK):box(0, 1.6, 0.7, 1.15, 1.05, 2, { bottom = true, taper = 0.85 })
	K:color("#20305c"):box(0, 1.62, -0.55, 1.36, 1.16, 1.5, { taper = 0.88 }) -- vest
	K:color(TAN):at(CF(0, 2.4, -1.5) * ANG(rad(-38), 0, 0), function()
		K:box(0, -0.2, 0, 0.85, 1.2, 0.9, { taper = 0.85 })
	end)
	K:color(BLK):box(0, 3, -2.1, 0.95, 0.85, 1, { bottom = true, taper = 0.9 })
	K:color(TAN):box(0, 2.95, -2.85, 0.5, 0.5, 0.8, { bottom = true, taper = 0.85 })
	K:color("#0f0d0c"):box(0, 3.2, -3.27, 0.28, 0.2, 0.12, { bottom = true })
	for _, s in { -1, 1 } do
		K:color(BLK):box(s * 0.33, 3.78, -1.95, 0.3, 0.65, 0.2, { taper = 0.2 })
		K:color("#f4d58a"):box(s * 0.27, 3.45, -2.62, 0.14, 0.14, 0.06, { bottom = true })
	end
	K:color(BLK):at(CF(0, 2.45, 1.7) * ANG(rad(55), 0, 0), function()
		K:box(0, 0, 0, 0.3, 1.8, 0.3, { taper = 0.5 })
	end)
	return K
end

function T.PD_DogLeg(MK)
	local K = MK.new("PD_DogLeg")
	K:size(0.4, 0.5, 1.7)
	K.collide = { trim = "none" }
	K:layer("trim"):color("#b0793f"):box(0, -1.7, 0, 0.32, 1.75, 0.4, { bottom = true })
	K:color("#7a4f28"):box(0, -1.75, -0.12, 0.4, 0.3, 0.65, { bottom = true })
	return K
end

-- The base ---------------------------------------------------------------------------------------------------------

function T.ML_Barracks(MK)
	local K = MK.new("ML_Barracks")
	K:size(70, 30, 18)
	K:layer("paint"):color(SAND2):box(0, 0, 0, 70, 1, 30)
	-- a half round hut
	local n = 10
	for i = 1, n do
		local a, b = (i - 1) / n * math.pi, i / n * math.pi
		local function p(t, x)
			return V(x, 1 + math.sin(t) * 14.5, -math.cos(t) * 14)
		end
		K:color(if i % 2 == 0 then OLIVE else "#657249")
		K:quad(p(a, 34), p(a, -34), p(b, -34), p(b, 34))
	end
	for _, s in { -1, 1 } do
		local pts = {}
		for i = 0, n do
			local t = i / n * math.pi
			pts[#pts + 1] = V(s * 33.6, 1 + math.sin(t) * 14.5, math.cos(t) * 14 * s)
		end
		K:poly(pts, SAND)
		K:layer("trim"):color(OLIVE3):box(s * 33.8, 1, 0, 0.6, 9, 7)
		K:layer("lit"):color("#c9b27a"):panel(if s < 0 then "l" else "r", 7, 4, 3, 3, 33.8, 0.3)
		K:panel(if s < 0 then "l" else "r", -7, 4, 3, 3, 33.8, 0.3)
		K:layer("paint")
	end
	K:layer("trim"):color(OLIVE3)
	for i = -3, 3 do
		K:box(i * 10, 15.2, 0, 1, 0.7, 6)
	end
	return K
end

function T.ML_Hangar(MK)
	local K = MK.new("ML_Hangar")
	K:size(90, 70, 34)
	K:layer("paint"):color("#8d8f88"):box(0, 0, 0, 90, 0.6, 70)
	K:color(SAND):box(0, 0.5, 33.5, 88, 24, 2)
	K:box(-43, 0.5, 0, 2, 24, 68)
	K:box(43, 0.5, 0, 2, 24, 68)
	K:box(-33, 0.5, -33.5, 20, 24, 2)
	K:box(33, 0.5, -33.5, 20, 24, 2)
	K:box(0, 19, -33.5, 48, 5.5, 2, { bottom = true })
	K:color(OLIVE):gable(0, 24.4, 0, 94, 9, 74, { soffit = OLIVE3, gable = SAND, thick = 0.8 })
	K:layer("trim"):color(OLIVE3)
	for _, s in { -1, 1 } do
		K:box(s * 33, 0.6, -34.9, 18, 18, 0.6)
		for i = -2, 2 do
			K:color(OLIVE2):box(s * 33 + i * 3.6, 0.6, -35.3, 0.4, 18, 0.3)
		end
		K:color(OLIVE3)
	end
	K:color("#e8b63c")
	for i = 0, 7 do
		K:box(-21 + i * 6, 18.6, -34.7, 3, 0.5, 0.3)
	end
	K:sign("FORT GANNET", 0, 21.6, -34.8, 40, 3.6, "f", { ink = "#f4efdd", board = OLIVE3 })
	return K
end

function T.ML_Tower(MK)
	local K = MK.new("ML_Tower")
	K:size(14, 14, 36)
	K:layer("paint"):color("#a3a69d")
	for _, x in { -5, 5 } do
		for _, z in { -5, 5 } do
			K:box(x, 0, z, 1.2, 22, 1.2)
		end
	end
	K:color(OLIVE):box(0, 22, 0, 14, 1, 14, { bottom = true })
	for _, b in { { 0, -6.6, 14, 0.7 }, { 0, 6.6, 14, 0.7 }, { -6.6, 0, 0.7, 12.6 }, { 6.6, 0, 0.7, 12.6 } } do
		K:color(OLIVE2):box(b[1], 23, b[2], b[3], 3.6, b[4])
	end
	for _, x in { -6.3, 6.3 } do
		for _, z in { -6.3, 6.3 } do
			K:color(OLIVE3):box(x, 26.5, z, 0.7, 5, 0.7)
		end
	end
	K:color(OLIVE):hip(0, 31.4, 0, 17, 3.6, 17, { ridge = 0, soffit = OLIVE3 })
	K:layer("trim"):color("#7d8078")
	for i = 0, 13 do
		K:box(0, 1 + i * 1.6, -5.2, 2.6, 0.25, 0.3)
	end
	for _, s in { -1, 1 } do
		K:box(s * 1.4, 0, -5.2, 0.3, 24, 0.3)
		K:at(CF(0, 11, s * 5) * ANG(0, 0, rad(45)), function()
			K:box(0, -7, 0, 0.5, 14, 0.4)
		end)
	end
	K:color("#2b2e36"):cyl(5, 26.6, -6.6, 1, 1.4, 8, { bottom = true })
	K:layer("night"):color("#fff2cc"):cyl(5, 26.5, -7.2, 0.8, 1, 8, { bottom = true })
	return K
end

-- 24 studs of wall with wire on top.
function T.ML_Wall(MK)
	local K = MK.new("ML_Wall")
	K:size(24, 3, 15)
	K.collide = { paint = "box", trim = "none" }
	K:layer("paint"):color("#b7b2a2"):box(0, 0, 0, 24.1, 11, 1.4, { top = "#cbc6b6" })
	K:layer("trim"):color("#9c9788")
	for _, x in { -12, 0 } do
		K:box(x, 0, 0, 1.6, 11.6, 2.2)
	end
	K:color("#d9c23a"):box(-6, 4.4, -0.8, 3.4, 3.4, 0.2)
	K:color("#5a5d64")
	for i = 0, 7 do
		local x = -10.5 + i * 3
		for j = 0, 5 do
			local a = j / 6 * math.pi * 2
			K:at(CF(x + j * 0.5 - 1.2, 12.5 + math.sin(a) * 1.1, math.cos(a) * 1.1) * ANG(-a, 0, 0), function()
				K:box(0, -0.6, 0, 0.6, 1.2, 0.12)
			end)
		end
	end
	return K
end

function T.ML_Gate(MK)
	local K = MK.new("ML_Gate")
	K:size(60, 16, 22)
	K:layer("paint")
	for _, s in { -1, 1 } do
		K:color(SAND):box(s * 24, 0, 0, 5, 18, 5, { top = OLIVE3 })
	end
	K:color(OLIVE):box(0, 15, 0, 53, 4.4, 3, { bottom = true })
	K:color(SAND):box(0, 0.2, 4, 7, 9, 9)
	K:color(OLIVE):box(0, 9.2, 4, 9, 0.8, 11, { bottom = true })
	K:layer("lit"):color("#c9b27a")
	K:panel("f", 0, 4, 5, 3.4, -0.5, 0.2)
	K:at(CF(0, 0, 4), function()
		K:panel("l", 0, 4, 5, 3.4, 3.5, 0.2)
		K:panel("r", 0, 4, 5, 3.4, 3.5, 0.2)
	end)
	K:layer("trim")
	for i = 0, 7 do
		K:color(if i % 2 == 0 then "#d8342c" else "#f4f4f0")
		K:at(CF(5, 4, 0) * ANG(0, 0, rad(62)), function()
			K:box(i * 2, -0.3, 0, 2, 0.6, 0.5, { bottom = true })
		end)
		K:at(CF(-5, 4, 0) * ANG(0, 0, rad(-62)), function()
			K:box(-i * 2, -0.3, 0, 2, 0.6, 0.5, { bottom = true })
		end)
	end
	K:color("#4a4f5a"):box(5, 0, 0, 1.4, 4.4, 1.4)
	K:box(-5, 0, 0, 1.4, 4.4, 1.4)
	K:sign("FORT GANNET", 0, 17.2, -1.7, 34, 3.4, "f", { ink = "#f4efdd" })
	K:sign("RESTRICTED AREA\nLETHAL FORCE AUTHORIZED", -24, 9, -2.7, 4.6, 4.6, "f", { ink = "#ffffff", board = "#b3261e" })
	K:sign("RESTRICTED AREA\nLETHAL FORCE AUTHORIZED", 24, 9, -2.7, 4.6, 4.6, "f", { ink = "#ffffff", board = "#b3261e" })
	return K
end

local Kit = {}
Kit.List = { "PD_Station", "PD_Heli", "PD_Rotor", "PD_TailRotor", "PD_Dog", "PD_DogLeg", "ML_Barracks", "ML_Hangar", "ML_Tower", "ML_Wall", "ML_Gate" }
function Kit.build(name, MK)
	return T[name](MK)
end
return Kit
