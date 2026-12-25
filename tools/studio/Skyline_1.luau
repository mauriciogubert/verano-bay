-- Downtown's tallest: one design each, 900 to 1,500 studs (250 to 420 m).
return function(S)
local L = {}
local function def(name, h, o, fn)
	table.insert(L, { name, 140, 140, h, fn, o })
end
local V, CF = Vector3.new, CFrame.new
local ANG, rad, floor, cos, sin, pi, max, min, abs = CFrame.Angles, math.rad, math.floor, math.cos, math.sin, math.pi, math.max, math.min, math.abs
local hex = S.X.hex

-- 1 Stepped limestone shaft with a tall mast (1930s).
def("Tower_01", 1500, { seed = 1, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 128, 128, 40, { col = "#b8ab94", neon = "amb", text = "TOWER ONE", lip = "#d8ccb4" })
	local w = { kind = "pier", cell = 11, gap = 0.42, band = 8, g1 = "#20283a", g2 = "#2c3c54", line = 3 }
	local y = 40
	for i, t in { { 112, 92, 150 }, { 96, 82, 300 }, { 82, 72, 1010 }, { 66, 58, 1090 }, { 50, 46, 1150 } } do
		local T = S.tier(K, y, t[3], F.notch(t[1], t[2], if i < 4 then 9 else 6), { col = "#c4b69d", lip = "#ddd2bb", win = w, ph = 4 })
		if i == 3 then
			T.corners(y, t[3], 2, 1.4, "#ddd2bb", "paint", 1)
		end
		y = t[3]
	end
	for i, r in { 20, 16, 12 } do
		C.lantern(K, F.ngon(r, 8), 1150 + (i - 1) * 34, 34, "amb", "#ddd2bb")
	end
	C.spire(K, 0, 1252, 0, 240, 8, "red")
end)

-- 2 Sunburst crown: arches stacked into a needle.
def("Tower_02", 1240, { seed = 2, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 128, 128, 34, { col = "#7d8088", neon = "white", text = "SUNBURST" })
	S.tier(K, 34, 210, F.cham(104, 104, 8), { col = "#d3d6dc", win = { kind = "punch", cell = 11, gap = 0.4 } })
	local T = S.tier(K, 210, 880, F.cham(76, 76, 5), { col = "#dfe2e8", win = { kind = "pier", cell = 10, gap = 0.36, band = 5 } })
	T.corners(210, 880, 4, 1.4, "#8d939f", "paint", 2)
	T.ledges(330, 850, 130, 5, 2, "#70757f")
	local y, r = 880, 38
	for i = 1, 6 do
		local h = 40 - i * 2
		for q = 0, 3 do
			K:at(CF(0, y, 0) * ANG(0, q * pi / 2, 0), function()
				local p = {}
				for k = 0, 10 do
					local a = k / 10 * pi
					p[k + 1] = V(cos(a) * r, sin(a) * (h + 14), -r)
				end
				K:layer("paint"):poly(p, hex("#e6e9ef"))
				for k = 1, 5 do
					local a = (k - 0.5) / 5 * pi
					K:layer("neon"):tri(V(cos(a - 0.2) * r * 0.86, sin(a - 0.2) * (h + 14) * 0.86, -r - 0.4), V(cos(a + 0.2) * r * 0.86, sin(a + 0.2) * (h + 14) * 0.86, -r - 0.4), V(cos(a) * r * 0.45, sin(a) * (h + 14) * 0.45, -r - 0.4), hex("#d9a860"))
				end
				-- the curved back of the arch
				for k = 1, 10 do
					local a, b = p[k], p[k + 1]
					K:layer("paint"):quad(b, a, V(a.X, a.Y, 0), V(b.X, b.Y, 0), hex("#c3c8d2"))
				end
			end)
		end
		y += h
		r *= 0.76
	end
	C.spire(K, 0, y - 10, 0, 1240 - y + 6, 6, "white")
end)

-- 3 Glass shard: facets leaning in to an open point.
def("Tower_03", 1110, { seed = 3, glow = "cool" }, function(K, S, F, C)
	local base = { { -58, -40 }, { -20, -62 }, { 40, -56 }, { 62, -8 }, { 46, 50 }, { -14, 60 }, { -60, 24 } }
	local top = {}
	for i, p in base do
		top[i] = { p[1] * 0.05 + 3, p[2] * 0.05 - 2 }
	end
	local f = F.morph(F.poly(base), F.poly(top))
	local T = S.tier(K, 0, 1040, f, { col = "#9fb4c4", step = 130, ph = 0, win = { kind = "curtain", cell = 13, band = 3, g1 = "#5d87a3", g2 = "#a9cbe0", foot = 26, line = 1.2, m = 0.4 } })
	T.corners(0, 1100, 1.6, 1.2, "#e4eef6", "neon", 1)
	S.plaza(K, T, 140, { neon = "white", text = "THE SHARD ROOM" and "SHARD", leaf = "#3d8a5a" })
	for i = 1, T.n do
		if i % 2 == 1 then
			local a, b = T.at(i, 0, 1000, 0.4), T.at(i, 1, 1000, 0.4)
			K:layer("neon"):tri(a, b, (a + b) / 2 + V(0, 80 + i * 6, 0), hex("#9cc6dc")):tri(b, a, (a + b) / 2 + V(0, 80 + i * 6, 0), hex("#9cc6dc"))
		end
	end
end)

-- 4 Three petals stepping back in a spiral to a needle: the tallest in town.
def("Tower_04", 1540, { seed = 4, glow = "cool" }, function(K, S, F, C)
	S.podium(K, 128, 128, 22, { col = "#d6d9de", neon = "white", text = "SKY HOTEL", cham = 18 })
	local arms = { { 62, 280 }, { 54, 430 }, { 46, 560 }, { 38, 700 }, { 31, 830 }, { 24, 960 }, { 17, 1080 } }
	for a = 0, 2 do
		K:at(ANG(0, a * 2 * pi / 3 + pi / 6, 0), function()
			local y = 22
			for i = 1 + a % 2, #arms, 1 do
				local r, y1 = arms[i][1], arms[i][2] + a * 42
				local w = 25 - i * 1.6
				local T = S.tier(K, y, y1, F.round(w, r, w * 0.44, 2, 0, -r / 2), { col = "#c9d2da", win = { kind = "curtain", cell = 10, band = 4, g1 = "#48708c", g2 = "#86b0c8", line = 1.4 }, ph = 2 })
				T.rib(T.side("f"), 0.5, y, y1 + 8, 1.6, 1.6, "#eef2f6")
				y = y1
			end
		end)
	end
	S.tier(K, 22, 1190, F.taper(F.ngon(17, 9), 0.6), { col = "#c9d2da", step = 300, win = { kind = "curtain", cell = 10, band = 5, g1 = "#5b86a2", g2 = "#9cc3d8" } })
	S.tier(K, 1190, 1290, F.ngon(8, 8), { col = "#dfe5ea", win = { kind = "curtain", cell = 8, band = 3 } })
	C.spire(K, 0, 1290, 0, 246, 6, "red")
end)

-- 5 Eight stacked flaring boxes, a spring coiled on a tall foot.
def("Tower_05", 1330, { seed = 5, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 130, 130, 44, { col = "#6d8f86", neon = "lime", text = "JADE TOWER", n = 4 })
	local w = { kind = "curtain", cell = 11, band = 4, g1 = "#2f6a5e", g2 = "#5b9c8b", line = 1.6 }
	S.tier(K, 44, 300, F.taper(F.cham(98, 98, 10), 0.72), { col = "#5f8379", step = 128, win = w })
	for i = 0, 7 do
		local y = 300 + i * 96
		local T = S.tier(K, y, y + 92, F.taper(F.cham(66, 66, 8), 1.26), { col = "#7da598", step = 92, win = w, bottom = true, lip = "#cfe0d6" })
		T.ledge(y + 90, 3, 2.4, "#cfe0d6")
		T.ledge(y + 1, 1.6, 0.8, "lime", "neon", true)
		for q = 1, 8, 2 do
			T.wall(q, function()
				K:layer("paint"):color(hex("#d9b36a")):box(0, y + 70, -13, 7, 9, 3)
			end)
		end
	end
	S.tier(K, 1068, 1130, F.cham(44, 44, 6), { col = "#7da598", win = w })
	S.tier(K, 1130, 1170, F.cham(28, 28, 4), { col = "#7da598", win = w })
	C.spire(K, 0, 1170, 0, 160, 7, "lime")
end)

-- 6 Soft triangle twisting a third of the way round.
def("Tower_06", 1430, { seed = 6, glow = "cool", smooth = 28 }, function(K, S, F, C)
	local f = F.twist(F.scale(F.petal(50, 9, 3, 18), function(t)
		return 1.08 - 0.5 * t
	end), 118)
	local T = S.tier(K, 0, 1400, f, { col = "#b9c6d0", step = 50, ph = 0, win = { kind = "curtain", cell = 15, band = 3.5 // 1, fh = 16, g1 = "#4e7894", g2 = "#a5c8da", foot = 28, line = 2, m = 0.2 } })
	T.rib(1, 0, 0, 1424, 4, 2, "#f2f6f9", "paint")
	T.ledges(210, 1260, 210, 5, 1.4, "white", "neon", true)
	S.plaza(K, T, 140, { neon = "cyan", text = "SPIRAL", leaf = "#4c9a62" })
end)

-- 7 The bottle opener: a square that sharpens to a blade with a window through the top.
def("Tower_07", 1390, { seed = 7, glow = "cool" }, function(K, S, F, C)
	S.podium(K, 130, 130, 30, { col = "#8f99a8", neon = "cyan", text = "WORLD BANK" and "BANK" })
	local f = F.morph(F.cham(92, 92, 4), F.cham(92, 30, 3))
	local w = { kind = "curtain", cell = 13, band = 4, g1 = "#3f6685", g2 = "#8db6cf", line = 1.8, m = 0.6 }
	S.tier(K, 30, 1230, f, { col = "#a9bccb", step = 120, win = w, ph = 0 })
	for _, q in { -1, 1 } do
		S.tier(K, 1230, 1360, F.taper(F.rect(14, 30, q * 37, 0), 1), { col = "#a9bccb", win = w, ph = 0 })
	end
	local T = S.tier(K, 1350, 1386, F.rect(90, 30), { col = "#a9bccb", win = w, bottom = true })
	T.ledge(1351, 1.6, 1, "cyan", "neon", true)
	K:layer("neon"):color(hex("cyan")):box(0, 1230.5, 0, 60, 1, 24)
end)

-- 8 Nine tubes tied together, dropping out one pair at a time.
def("Tower_08", 1580, { seed = 8, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 128, 128, 26, { col = "#26292f", neon = "red", text = "NINE TUBES" and "NINE", roof = "#2f333b" })
	local tops = { { 720, 1240, 980 }, { 1240, 1480, 1480 }, { 980, 1240, 720 } }
	for a = 1, 3 do
		for b = 1, 3 do
			local h = tops[a][b]
			local T = S.tier(K, 26, h, F.rect(35, 35, (a - 2) * 35.2, (b - 2) * 35.2), { col = "#2c2f37", lip = "#1c1e24", roof = "#33373f", win = { kind = "curtain", cell = 12, band = 5, g1 = "#171b24", g2 = "#2a3240", line = 2 }, ph = 4 })
			for _, y in { 400, 700, 960, 1220, 1460 } do
				if y < h then
					T.ledge(y, 11, 0.9, "#15171c")
				end
			end
		end
	end
	C.spire(K, 0, 1480, -10, 150, 4, "red")
	C.spire(K, 35, 1480, 10, 150, 4, "red")
end)

-- 9 Tapered black shaft with giant X braces and two horns.
def("Tower_09", 1310, { seed = 9, glow = "warm" }, function(K, S, F, C)
	local f = F.taper(F.rect(118, 84), 0.62)
	local T = S.tier(K, 0, 1130, f, { col = "#23262d", lip = "#15171c", roof = "#2c3038", step = 226, win = { kind = "ribbon", cell = 14, fh = 15, wh = 0.5, g1 = "#141822", g2 = "#262f3e", foot = 28 }, ph = 6 })
	T.xbrace(28, 1120, 218, 4.4, 2.2, "#3a3f4a", "paint")
	T.corners(0, 1130, 5, 2.2, "#3a3f4a", "paint")
	T.ledges(246, 1120, 218, 4, 2.2, "#3a3f4a", "paint")
	T.ledge(1108, 14, 1.4, "white", "neon", true)
	S.plaza(K, T, 140, { neon = "white", text = "BRACE" })
	C.spire(K, -22, 1130, 0, 180, 6, "red")
	C.spire(K, 22, 1130, 0, 180, 6, "red")
end)

-- 10 A square turning into the same square, turned: eight tall triangles of glass.
def("Tower_10", 1480, { seed = 10, glow = "cool" }, function(K, S, F, C)
	S.podium(K, 126, 126, 52, { col = "#c9d3da", neon = "white", text = "ONE BAY", cham = 6 })
	local a = 50
	local lo = { { -a, -a }, { 0, -a }, { a, -a }, { a, 0 }, { a, a }, { 0, a }, { -a, a }, { -a, 0 } }
	local hi = { { -a / 2, -a / 2 }, { 0, -a }, { a / 2, -a / 2 }, { a, 0 }, { a / 2, a / 2 }, { 0, a }, { -a / 2, a / 2 }, { -a, 0 } }
	local T = S.tier(K, 52, 1190, F.morph(F.poly(lo), F.scale(F.poly(hi), function() return 0.86 end)), { col = "#b4c8d6", step = 190, win = { kind = "curtain", cell = 12, band = 5, g1 = "#507c9c", g2 = "#9cc4db", line = 1.4, m = 0.3 }, ph = 5 })
	T.corners(52, 1194, 1.4, 1.4, "#eef4f8", nil, 1)
	C.halo(K, 0, 1216, 0, 34, 4, 5, 20, "white")
	C.halo(K, 0, 1236, 0, 27, 3, 4, 20, "white")
	C.spire(K, 0, 1190, 0, 290, 9, "white")
end)

-- 11 A pencil: 28 m wide, 420 m tall, nothing but square windows.
def("Tower_11", 1500, { seed = 11, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 124, 124, 24, { col = "#dcdad4", neon = "amb", text = "PARK 50" and "PARK 95" })
	local T = S.tier(K, 24, 1500, F.rect(94, 94), { col = "#ebe9e4", lip = "#f6f5f1", win = { kind = "punch", cell = 15.6, fh = 15.6, wh = 0.7, gap = 0.3, g1 = "#33404f", g2 = "#5f7c90", m = 0.5, lit = 0.3 } })
	for _, y in { 200, 400, 600, 800, 1000, 1200, 1400 } do
		T.ledge(y, 17, 0.7, "#2b3038")
	end
end)

-- 12 Prisms: four triangular shafts ending one after another, white bracing.
def("Tower_12", 1290, { seed = 12, glow = "cool" }, function(K, S, F, C)
	S.podium(K, 122, 122, 34, { col = "#5d6c7a", neon = "white", text = "PRISM BANK" and "PRISM" })
	local a = 46
	local corner = { { -a, -a }, { a, -a }, { a, a }, { -a, a } }
	for i, h in { 520, 760, 1130, 940 } do
		local p, q = corner[i], corner[i % 4 + 1]
		local peak = h
		local T = S.tier(K, 34, h, F.poly({ p, q, { 0, 0 } }), { col = "#7f97a8", ph = 0, win = { kind = "curtain", cell = 13, band = 4, g1 = "#33566e", g2 = "#7ba4bd", m = 0.8 }, cut = function(x, z)
			return peak - (abs(x) + abs(z)) / (2 * a) * 90
		end })
		for f = 1, 3 do
			if T.len(f) > 80 then
				local y = 34
				while y + 120 < h - 60 do
					T.brace(f, 0, y, 1, y + 120, 3, 1.4, "white", "neon")
					T.brace(f, 1, y, 0, y + 120, 3, 1.4, "white", "neon")
					y += 120
				end
			end
		end
	end
	C.spire(K, -6, 1120, 10, 170, 4, "white")
	C.spire(K, 8, 1090, 22, 170, 4, "white")
end)

-- 13 Clock tower with a green pyramid roof.
def("Tower_13", 1010, { seed = 13, glow = "warm" }, function(K, S, F, C, X)
	S.podium(K, 128, 128, 40, { col = "#a5876b", neon = "amb", text = "CLOCK TOWER", lip = "#d9c2a0" })
	local w = { kind = "punch", cell = 10, gap = 0.46, fh = 14, g1 = "#2a3142", g2 = "#36485c" }
	S.tier(K, 40, 620, F.cham(84, 84, 4), { col = "#b89775", lip = "#d9c2a0", win = w })
	local T = S.tier(K, 620, 770, F.cham(66, 66, 6), { col = "#d9c2a0", lip = "#efe0c2", win = false, ph = 5 })
	for i = 1, 8, 2 do
		T.wall(i, function()
			K:layer("neon")
			K:at(CF(0, 700, -1.2) * ANG(-pi / 2, 0, 0), function()
				K:color(hex("#e8dcc0")):cyl(0, 0, 0, 25, 1, 20)
			end)
			K:layer("glass")
			K:at(CF(0, 700, -2.6) * ANG(0, 0, rad(-52)), function()
				K:color(hex("#20242c")):box(0, -3, 0, 2.6, 24, 0.5)
			end)
			K:at(CF(0, 700, -2.6) * ANG(0, 0, rad(68)), function()
				K:color(hex("#20242c")):box(0, -3, 0, 3.4, 17, 0.5)
			end)
			for q = 0, 11 do
				K:at(CF(0, 700, -2.5) * ANG(0, 0, q * pi / 6), function()
					K:color(hex("#20242c")):box(0, 19, 0, 1.6, 4, 0.4)
				end)
			end
		end)
	end
	S.tier(K, 770, 800, F.cham(56, 56, 5), { col = "#b89775", win = { kind = "pier", cell = 8, gap = 0.4, band = 2 } })
	C.pyramid(K, X.cham(62, 62, 6), 800, 130, "#4f8f7c", 0, 0, 0.16)
	C.lantern(K, F.ngon(6, 8), 930, 20, "amb", "#4f8f7c")
	C.spire(K, 0, 950, 0, 58, 3, "amb")
end)

-- 14 Cucumber: round, fat in the middle, with diamond glass spiralling up.
def("Tower_14", 900, { seed = 14, glow = "cool", smooth = 25 }, function(K, S, F, C)
	local f = F.twist(F.scale(F.ngon(54, 18), function(t)
		return if t < 0.38 then 0.84 + 0.16 * sin(t / 0.38 * pi / 2) else max(0.05, cos(((t - 0.38) / 0.62) ^ 1.7 * pi / 2))
	end), 100)
	local T = S.tier(K, 0, 890, f, { col = "#3c5a63", step = 32, ph = 0, win = { kind = "curtain", cell = 30, band = 2, fh = 16, g1 = "#2c4a55", g2 = "#5c8c98", foot = 26, m = 0.4 } })
	for i = 1, 18, 3 do
		T.rib(i, 0, 26, 860, 3.4, 1.4, "#e6eef0", "paint")
		T.rib(i, 1, 26, 860, 1.4, 1.6, "cyan", "neon")
	end
	S.plaza(K, T, 140, { neon = "cyan", text = "CAPSULE", leaf = "#5aa05a" })
end)

-- 15 Broadcast tower: a waisted lattice with a pod near the top.
def("Tower_15", 1560, { seed = 15, glow = "cool", smooth = 25 }, function(K, S, F, C)
	S.podium(K, 122, 122, 26, { col = "#e2e5ea", neon = "mag", text = "TV TOWER", cham = 20 })
	local core = S.tier(K, 26, 1180, F.ngon(12, 12), { col = "#c9d0d9", win = { kind = "curtain", cell = 20, band = 6 }, ph = 0 })
	local net = F.twist(F.scale(F.ell(52, 40, 14), function(t)
		return 0.42 + 0.58 * abs(t * 1.55 - 1) ^ 1.6
	end), 70)
	local T = S.tier(K, 26, 1080, net, { col = "#c9d0d9", step = 70, ph = 0, win = false })
	-- a net, not a wall: keep the outline's ribs and rings only
	K.layers.paint.faces = (function(list, drop)
		local out = {}
		for i, f in list do
			if i <= drop[1] or i > drop[2] then
				table.insert(out, f)
			end
		end
		return out
	end)(K.layers.paint.faces, T.faces or { #K.layers.paint.faces - (15 * 14 * 2 + 14), #K.layers.paint.faces })
	for i = 1, 14 do
		T.rib(i, 0, 26, 1080, 2.6, 1.4, "#f2f4f7", "paint")
	end
	T.ledges(70, 1050, 70, 2, 1, "#dfe4ea", "paint")
	T.ledges(105, 1050, 140, 1.4, 1.4, "mag", "neon", true)
	local pod = S.tier(K, 1080, 1180, F.scale(F.ngon(44, 16), function(t)
		return 0.7 + 0.3 * sin(t * pi)
	end), { col = "#eef1f5", step = 25, bottom = true, win = { kind = "ribbon", cell = 16, wh = 0.66, lit = 0.7 } })
	pod.ledge(1130, 3, 2, "mag", "neon", true)
	C.spire(K, 0, 1180, 0, 376, 12, "red", 10)
end)

-- 16 Twin round towers joined by a bridge half way.
def("Tower_16", 1240, { seed = 16, glow = "cool", smooth = 20 }, function(K, S, F, C)
	S.podium(K, 134, 110, 34, { col = "#b9c0c8", neon = "white", text = "TWINS" })
	for _, q in { -1, 1 } do
		local x = q * 33
		local w = { kind = "ribbon", cell = 20, wh = 0.5, fh = 15, g1 = "#34566a", g2 = "#6c97ab", m = 0.3 }
		local y = 34
		for i, t in { { 28, 780 }, { 24.5, 900 }, { 20.5, 990 }, { 15.5, 1060 }, { 10, 1110 } } do
			local T = S.tier(K, y, t[2], F.ngon(t[1], 12, x, 0), { col = "#c8d0d6", lip = "#e6ebef", win = w, ph = 2 })
			T.ledge(t[2] - 4, 2, 1.4, "white", "neon", true)
			y = t[2]
		end
		C.spire(K, x, 1110, 0, 126, 6, "white")
	end
	local b = S.tier(K, 560, 584, F.rect(26, 12), { col = "#dfe5ea", bottom = true, win = { kind = "ribbon", fh = 10, lit = 0.8, top = 2, foot = 2 } })
	b.ledge(560, 1.2, 1, "cyan", "neon", true)
	K:layer("paint"):color(hex("#dfe5ea"))
	for _, q in { -1, 1 } do
		K:at(CF(q * 6.5, 520, 0) * ANG(0, 0, rad(-q * 18)), function()
			K:box(0, 0, 0, 2.4, 42, 2.4)
		end)
	end
end)

-- 17 A tall pyramid with two wings.
def("Tower_17", 1080, { seed = 17, glow = "warm" }, function(K, S, F, C)
	local T = S.tier(K, 0, 1040, F.taper(F.rect(112, 112), 0.05), { col = "#e9e6de", step = 260, ph = 0, win = { kind = "ribbon", cell = 12, wh = 0.42, fh = 15, g1 = "#2c3646", g2 = "#465a70", foot = 28, m = 2 } })
	S.plaza(K, T, 140, { neon = "amb", text = "PYRAMID" })
	for _, q in { -1, 1 } do
		K:layer("paint"):color(hex("#dcd8ce"))
		K:box(q * 24, 520, 0, 16, 380, 12, { taper = { 0.5, 0.6 }, shift = { -q * 15, 0 } })
	end
	K:layer("neon"):color(hex("#d8c8a0")):cyl(0, 1040, 0, 2.6, 40, 6, { r2 = 0.2 })
	T.ledge(860, 3, 1, "amb", "neon", true)
end)

-- 18 Claw crown: a rounded shaft whose ribs close like a hand.
def("Tower_18", 1450, { seed = 18, glow = "cool", smooth = 20 }, function(K, S, F, C)
	S.podium(K, 126, 126, 36, { col = "#c5ccd4", neon = "white", text = "BAY FINANCE" and "FINANCE" })
	local w = { kind = "curtain", cell = 11, band = 5, g1 = "#50768c", g2 = "#a2c2d2", m = 0.2 }
	local y = 36
	for i, t in { { 98, 480 }, { 90, 860 }, { 80, 1150 }, { 70, 1350 } } do
		local T = S.tier(K, y, t[2], F.round(t[1], t[1], 20, 2), { col = "#ccd6de", lip = "#eef3f6", win = w, ph = 5 })
		T.ribs(y, t[2] + 4, 11, 1.3, 2, "#eef3f6", "paint")
		y = t[2]
	end
	C.claws(K, 33, 1350, 100, 16, 6.5, 12, "#eef3f6", "white")
end)

-- 19 Golden slab with a sliced roof.
def("Tower_19", 1120, { seed = 19, glow = "warm" }, function(K, S, F, C)
	S.podium(K, 130, 120, 32, { col = "#8c6a3a", neon = "amb", text = "GOLD HOUSE", n = 4 })
	local T = S.tier(K, 32, 1120, F.cham(100, 66, 6), { col = "#b98f45", ph = 0, roof = "#d8b060", win = { kind = "curtain", cell = 12, band = 4, g1 = "#8a6426", g2 = "#d9ad58", line = 1.8, m = 0.6 }, cut = function(x, z)
		return 1085 + x * 0.9
	end })
	T.ribs(32, 1036, 25, 2, 1.6, "#e4c27c", "paint")
	K:layer("neon"):color(hex("amb")):box(0, 32, -33.8, 2.4, 1040, 0.8)
end)

-- 20 Diagrid: a steel net of triangles round clear glass.
def("Tower_20", 1020, { seed = 20, glow = "cool" }, function(K, S, F, C)
	S.podium(K, 126, 126, 48, { col = "#c9b48f", neon = "amb", text = "PRESS HOUSE" and "PRESS", lip = "#e6d6b6" })
	local T = S.tier(K, 48, 1010, F.cham(92, 92, 12), { col = "#97a7b4", win = { kind = "curtain", cell = 13, band = 4, g1 = "#40637a", g2 = "#7fa6bb", m = 0.2 } })
	T.xbrace(48, 1006, 80, 3.4, 1.8, "#eef1f4", "paint")
	T.ledges(128, 1000, 80, 2.4, 1.8, "#eef1f4", "paint")
	C.garden(K, 1010, 40, "#4c9a62", 20, 7)
end)
return L
end
