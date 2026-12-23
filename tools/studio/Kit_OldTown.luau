-- Studio tool: Old Town houses (OT_*) for the city kit: a sunny harbour town with stucco walls and terracotta roofs.
--   local MK = require(game.ServerStorage.Tools.MeshKit:Clone())
--   require(game.ServerStorage.Tools.Kit_OldTown:Clone()).build("OT_40_2", MK):preview(cf)   or   :finish()
-- Drawing helpers as in Kit_Hoods: walls face -Z at z = -at; side(K, "r", fn) turns the kit for the other walls.

local V = Vector3.new
local H, M = {}, {}
local YAW = { f = 0, k = 180, l = 90, r = -90 }
local pi, sin, cos, abs, floor, max, min = math.pi, math.sin, math.cos, math.abs, math.floor, math.max, math.min

local function on(K, layer, color)
	K:layer(layer):color(color)
end
local function shade(c, k)
	if type(c) == "string" then
		c = Color3.fromHex(c)
	end
	return if k < 0 then c:Lerp(Color3.new(), -k) else c:Lerp(Color3.new(1, 1, 1), k)
end
local function side(K, s, fn)
	K:at(CFrame.Angles(0, math.rad(YAW[s]), 0), fn)
end
local function move(K, x, y, z, yaw, fn)
	K:at(CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0), fn)
end
-- a box from its extents
local function bx(K, x0, x1, y0, y1, z0, z1, o)
	K:box((x0 + x1) / 2, y0, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, o)
end
-- a rectangle facing -Z / up / down
local function qF(K, x0, x1, y0, y1, z, c)
	K:quad(V(x1, y0, z), V(x0, y0, z), V(x0, y1, z), V(x1, y1, z), c)
end
local function qT(K, x0, x1, z0, z1, y, c)
	K:quad(V(x0, y, z0), V(x0, y, z1), V(x1, y, z1), V(x1, y, z0), c)
end
local function qB(K, x0, x1, z0, z1, y, c)
	K:quad(V(x0, y, z0), V(x1, y, z0), V(x1, y, z1), V(x0, y, z1), c)
end

-- Window light at night; a third of the windows stays dim.
local WARM = { "#ffd488", "#ffe0a4", "#ffc873", "#ffebc4", "#ffd995", "#ffcf80" }
local function glow(K)
	if K.rng:NextNumber() < 0.34 then
		return "#39415e"
	end
	return WARM[K.rng:NextInteger(1, #WARM)]
end

-- Outlines on a wall, { {x, y}, ... } in the order MeshKit wants for a face seen from -Z.
local function rect(u, y, w, h)
	return { { u + w / 2, y }, { u - w / 2, y }, { u - w / 2, y + h }, { u + w / 2, y + h } }
end
local function arch(u, y, w, h, n, rise)
	rise = rise or w / 2
	local s = y + h - rise
	local t = { { u + w / 2, y }, { u - w / 2, y } }
	for i = 0, n do
		local a = pi - i / n * pi
		table.insert(t, { u + cos(a) * w / 2, s + sin(a) * rise })
	end
	return t
end
local function round(u, y, r, n, ry)
	local t = {}
	for i = 1, n do
		local a = -(i - 0.5) / n * 2 * pi
		t[i] = { u + cos(a) * r, y + sin(a) * (ry or r) }
	end
	return t
end
local function pane(K, loop, z, c)
	local p = {}
	for i, q in loop do
		p[i] = V(q[1], q[2], z)
	end
	K:poly(p, c)
end
-- The same outline pushed out by k, so that a pane runs on behind its frame.
local function wide(loop, k)
	local x, y, r = 0, 0, {}
	for _, p in loop do
		x += p[1] / #loop
		y += p[2] / #loop
	end
	for i, p in loop do
		local dx, dy = p[1] - x, p[2] - y
		local l = math.sqrt(dx * dx + dy * dy)
		r[i] = { p[1] + dx / l * k, p[2] + dy / l * k }
	end
	return r
end
-- o.slim leaves out the inner edges.
-- A raised frame around an outline: t wide, standing `out` off the wall. o.open leaves the first edge (bottom) out.
local function frame(K, loop, t, at, out, o)
	local n, zf, zb, nor, outer = #loop, -(at + out), -at, {}, {}
	for i = 1, n do
		local p, q = loop[i], loop[i % n + 1]
		local dx, dy = q[1] - p[1], q[2] - p[2]
		local l = math.sqrt(dx * dx + dy * dy)
		nor[i] = { -dy / l, dx / l }
	end
	for i = 1, n do
		local a, b = nor[(i - 2) % n + 1], nor[i]
		local k = t / (1 + a[1] * b[1] + a[2] * b[2])
		outer[i] = { loop[i][1] + (a[1] + b[1]) * k, loop[i][2] + (a[2] + b[2]) * k }
	end
	for i = if o and o.open then 2 else 1, n do
		local j = i % n + 1
		local p, q, P, Q = loop[i], loop[j], outer[i], outer[j]
		K:quad(V(P[1], P[2], zf), V(Q[1], Q[2], zf), V(q[1], q[2], zf), V(p[1], p[2], zf))
		K:quad(V(Q[1], Q[2], zf), V(P[1], P[2], zf), V(P[1], P[2], zb), V(Q[1], Q[2], zb))
		if not (o and o.slim) then
			K:quad(V(q[1], q[2], zf), V(q[1], q[2], zb), V(p[1], p[2], zb), V(p[1], p[2], zf))
		end
	end
end

-- A window, glass w x h with its bottom at y. o: frame, t, out, layer, arch = rise or true, loop, flat = cheap plate,
-- mv / mh = number of bars, bar = colour, sill, head = colours, shut = shutter colour, lit = night colour.
function H.win(K, u, y, w, h, at, o)
	o = o or {}
	local t, out, layer = o.t or 0.7, o.out or 0.7, o.layer or "trim"
	local loop = o.loop or (o.arch and arch(u, y, w, h, o.n or 5, if o.arch == true then w / 2 else o.arch)) or rect(u, y, w, h)
	on(K, layer, o.frame or "#f3ecdc")
	local g = 0.2
	if o.flat then
		out = o.out or 0.4
		bx(K, u - w / 2 - t, u + w / 2 + t, y - t, y + h + t, -at - out, -at, { skip = "k" })
		g = out + 0.2
	else
		frame(K, loop, t, at, out, { slim = true })
	end
	if o.bar then
		K:color(o.bar)
	end
	local b = o.bw or 0.4
	for i = 1, o.mv or 0 do
		local x = u - w / 2 + w * i / (o.mv + 1)
		qF(K, x - b / 2, x + b / 2, y, y + h - (if o.arch then 0.4 else 0), -(at + g + 0.25))
	end
	for i = 1, o.mh or 0 do
		local yy = y + (if o.arch then h - w / 2 else h) * i / (o.mh + (if o.arch then 0 else 1))
		qF(K, u - w / 2, u + w / 2, yy - b / 2, yy + b / 2, -(at + g + 0.25))
	end
	if o.sill then
		K:color(o.sill)
		bx(K, u - w / 2 - t - 0.5, u + w / 2 + t + 0.5, y - t - 0.7, y - t, -at - out - 0.5, -at, { skip = "k" })
	end
	if o.head then
		K:color(o.head)
		bx(K, u - w / 2 - t - 0.5, u + w / 2 + t + 0.5, y + h + t, y + h + t + 0.9, -at - out - 0.5, -at, { skip = "k", bottom = true })
	end
	if o.shut then
		local sw = o.sw or w * 0.42
		for _, s in { -1, 1 } do
			local cx = u + s * (w / 2 + t + sw / 2 + 0.15)
			K:color(o.shut)
			bx(K, cx - sw / 2, cx + sw / 2, y - 0.2, y + h + 0.2, -at - 0.45, -at, { skip = "k", bottom = true })
		end
	end
	on(K, "lit", o.lit or glow(K))
	pane(K, if o.flat then loop else wide(loop, 0.4), -(at + g))
end

-- A door with a frame. o: frame, leaf, double, glass = lit panel, arch, transom, step
function H.door(K, u, y, w, h, at, o)
	o = o or {}
	local t, out = o.t or 0.8, o.out or 0.8
	local loop = o.arch and arch(u, y, w, h, 6, if o.arch == true then w / 2 else o.arch) or rect(u, y, w, h)
	on(K, "trim", o.frame or "#f3ecdc")
	frame(K, loop, t, at, out, { open = true, slim = true })
	local leaf = o.leaf or "#6b3a24"
	pane(K, wide(loop, 0.4), -at - 0.2, leaf)
	local dh = if o.arch then h - (if o.arch == true then w / 2 else o.arch) else h - (o.transom and 2.4 or 0)
	if o.transom then
		qF(K, u - w / 2, u + w / 2, y + dh, y + dh + 0.6, -at - 0.6)
		on(K, "lit", "#ffd58a")
		qF(K, u - w / 2 + 0.3, u + w / 2 - 0.3, y + dh + 0.6, y + h - 0.2, -at - 0.4)
	end
	local n = if o.double then 2 else 1
	local lw = w / n
	for i = 1, n do
		local cx = u - w / 2 + lw * (i - 0.5)
		on(K, "trim", shade(leaf, 0.16))
		qF(K, cx - lw * 0.32, cx + lw * 0.32, y + 0.9, y + dh * 0.42, -at - 0.4)
		if o.glass then
			on(K, "lit", "#ffd58a")
		end
		qF(K, cx - lw * 0.32, cx + lw * 0.32, y + dh * 0.5, y + dh - 0.8, -at - 0.4)
	end
	on(K, "trim", "#e6b64a")
	local kx = if n == 2 then u + 0.45 else u + w * 0.38
	bx(K, kx - 0.2, kx + 0.2, y + dh * 0.42, y + dh * 0.42 + 0.9, -at - 0.8, -at, { skip = "k" })
	if n == 2 then
		qF(K, u - 0.12, u + 0.12, y, y + dh, -at - 0.42, shade(leaf, -0.45))
	end
end

-- A shop front, w x h. o: frame, kick (colour), n panes, door = { [i] = true }, leaf, goods = colours, lit, tr = transom (0..1)
function H.shop(K, u, y, w, h, at, o)
	o = o or {}
	local n = o.n or max(2, floor(w / 6 + 0.5))
	local pw, x = w / n, u - w / 2
	local tr = y + h * (o.tr or 0.78)
	local doors = o.door or {}
	local fc = o.frame or "#2d3440"
	on(K, "trim", fc)
	frame(K, rect(u, y, w, h), o.t or 0.8, at, 1, { open = true })
	bx(K, x, x + w, tr, tr + 0.6, -at - 0.7, -at, { skip = "klr", bottom = true })
	for i = 1, n do
		local a, b, d = x + pw * (i - 1), x + pw * i, doors[i]
		on(K, "trim", fc)
		if i < n then
			bx(K, b - 0.3, b + 0.3, y, y + h, -at - 0.65, -at, { skip = "ktb" })
		end
		if d then
			K:color(o.leaf or shade(fc, 0.12))
			frame(K, rect((a + b) / 2, y + 0.9, pw - 2, tr - y - 1.7), 0.7, at + 0.1, 0.35)
			K:color("#e8c46a")
			bx(K, b - 1.7, b - 1.4, y + 3.2, y + 5.2, -at - 1, -at, { skip = "k" })
		else
			K:color(o.kick or shade(fc, 0.15))
			bx(K, a, b, y, y + 1.6, -at - 0.55, -at, { skip = "klr" })
			if o.goods then
				local gx = a + 0.8
				while gx < b - 1.6 do
					local gw = K.rng:NextNumber(0.9, 1.7)
					if gx + gw < b - 0.4 then
						qF(K, gx, gx + gw, y + 1.6, y + 1.6 + K.rng:NextNumber(1, 2.8), -at - 0.4, o.goods[K.rng:NextInteger(1, #o.goods)])
					end
					gx += gw + K.rng:NextNumber(0.3, 0.9)
				end
			end
		end
		on(K, "lit", o.lit or "#ffe6b5")
		qF(K, a, b, y, tr, -at - 0.2)
		qF(K, a, b, tr, y + h, -at - 0.2, o.lit2 or shade(o.lit or "#ffe6b5", -0.1))
	end
end

-- A sloping awning; y = bottom of the front edge. o: d depth, h rise, v valance, c1, c2, n stripes
function H.awning(K, u, y, w, at, o)
	local d, h, v, n = o.d or 4, o.h or 2.4, o.v or 1.1, o.n or 8
	local zf, yf, yt = -(at + d), y + v, y + v + h
	local x0, x1 = u - w / 2, u + w / 2
	local c1, c2 = o.c1, o.c2 or "#f6eedd"
	on(K, "trim", c1)
	for i = 1, n do
		local a, b, c = x0 + w * (i - 1) / n, x0 + w * i / n, if i % 2 == 1 then c1 else c2
		K:quad(V(b, yf, zf), V(a, yf, zf), V(a, yt, -at), V(b, yt, -at), c)
		qF(K, a, b, y + (if i % 2 == 0 then 0.35 else 0), yf, zf, shade(c, -0.06))
	end
	local dark = shade(c1, -0.4)
	K:quad(V(x0, yf, zf), V(x1, yf, zf), V(x1, yt, -at), V(x0, yt, -at), dark)
	K:quad(V(x0, y, zf), V(x1, y, zf), V(x1, yf, zf), V(x0, yf, zf), dark)
	K:tri(V(x0, yf, zf), V(x0, yf, -at), V(x0, yt, -at), c1)
	K:tri(V(x1, yf, -at), V(x1, yf, zf), V(x1, yt, -at), c1)
end

-- A sign board on the wall with text on it. o: board, rim (colour), rimLayer, ink, glow, out, font
function H.board(K, text, u, y, w, h, at, o)
	local out = o.out or 0.8
	on(K, "trim", o.board or "#a3231d")
	bx(K, u - w / 2, u + w / 2, y, y + h, -at - out, -at, { skip = "k", bottom = true })
	if o.rim then
		on(K, o.rimLayer or "trim", o.rim)
		local r = o.rw or 0.45
		frame(K, rect(u, y + r, w - 2 * r, h - 2 * r), r, at + out - 0.1, 0.35)
	end
	local m = o.rim and (o.rw or 0.45) or 0
	if text then
		K:sign(text, u, y + h / 2, -at - out - 0.1, w - 2 * m - 0.4, h - 2 * m - 0.2, "f", { ink = o.ink or "#ffd76a", glow = o.glow, font = o.font, stroke = o.stroke })
	end
end

-- A blade sign standing out from the wall, w deep and h tall, readable from both sides. o: board, rim, rimLayer, ink
function H.blade(K, text, u, y, w, h, at, o)
	local th, gap = (o.th or 1.4) / 2, o.gap or 0.5
	local zc = at + gap + w / 2
	on(K, "trim", o.board or "#1d2233")
	bx(K, u - th, u + th, y, y + h, -at - gap - w, -at - gap, { bottom = true })
	for _, f in { 0.15, 0.8 } do
		bx(K, u - 0.3, u + 0.3, y + h * f, y + h * f + 0.6, -at - gap, -at, { skip = "fk", bottom = true })
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			local d = if s == "l" then th - u else u + th
			local cx = if s == "l" then zc else -zc
			if o.rim then
				on(K, o.rimLayer or "neon", o.rim)
				frame(K, rect(cx, y + 0.4, w - 0.8, h - 0.8), 0.4, d - 0.1, 0.35)
			end
			K:sign(text, cx, y + h / 2, -d - 0.1, w - 1, h - 1, "f", { ink = o.ink or "#ffe9a8", glow = true, font = o.font })
		end)
	end
end

-- A hollow rectangle of walls (parapets, copings): o.bottom also closes it below.
local function tube(K, x0, x1, z0, z1, y0, y1, t, o)
	o = o or {}
	local a, b, c, d = x0 + t, x1 - t, z0 + t, z1 - t
	bx(K, x0, x1, y0, y1, z0, z1, { skip = "t" })
	K:quad(V(a, y0, c), V(b, y0, c), V(b, y1, c), V(a, y1, c))
	K:quad(V(b, y0, d), V(a, y0, d), V(a, y1, d), V(b, y1, d))
	K:quad(V(a, y0, d), V(a, y0, c), V(a, y1, c), V(a, y1, d))
	K:quad(V(b, y0, c), V(b, y0, d), V(b, y1, d), V(b, y1, c))
	local function lid(y, flip)
		local O = { V(x0, y, z0), V(x0, y, z1), V(x1, y, z1), V(x1, y, z0) }
		local I = { V(a, y, c), V(a, y, d), V(b, y, d), V(b, y, c) }
		for i = 1, 4 do
			local j = i % 4 + 1
			if flip then
				K:quad(O[j], O[i], I[i], I[j])
			else
				K:quad(O[i], O[j], I[j], I[i], o.top)
			end
		end
	end
	lid(y1)
	if o.bottom then
		lid(y0, true)
	end
end

-- A flat roof with a parapet (wall colour) and a coping. o: ph height, t, roof, cope, ox / oz = overhang of the coping
function H.flat(K, x0, x1, z0, z1, y, o)
	o = o or {}
	local ph, t = o.ph or 2.4, o.t or 1
	on(K, o.layer or "paint", o.wall or "#ffffff")
	tube(K, x0, x1, z0, z1, y, y + ph, t)
	on(K, "trim", o.roof or "#7d8288")
	qT(K, x0 + t, x1 - t, z0 + t, z1 - t, y + 0.05)
	if o.cope then
		K:color(o.cope)
		local ox, oz = o.ox or 0.4, o.oz or 0.4
		tube(K, x0 - ox, x1 + ox, z0 - oz, z1 + oz, y + ph, y + ph + 0.7, t + 0.8, { bottom = true })
	end
end

-- Roof and yard furniture
function H.ac(K, x, y, z, s, yaw)
	s = s or 1
	move(K, x, y, z, yaw, function()
		on(K, "trim", "#b9bfc4")
		K:box(0, 0, 0, 6 * s, 3.4 * s, 4.4 * s, { top = "#a2a9af" })
		K:color("#4a5058")
		K:cyl(-1.3 * s, 3.4 * s, 0, 1.5 * s, 0.4, 8)
		qF(K, 0.6 * s, 2.6 * s, 0.7 * s, 2.7 * s, -2.4 * s)
	end)
end
function H.wallac(K, u, y, at)
	on(K, "trim", "#c9ced2")
	bx(K, u - 1.5, u + 1.5, y, y + 2, -at - 1.6, -at, { skip = "k", bottom = true })
	qF(K, u - 1, u + 0.6, y + 0.35, y + 1.65, -at - 1.8, "#565d66")
end
function H.tank(K, x, y, z, r, h, o)
	o = o or {}
	local leg = o.leg or 4
	on(K, "trim", "#4b4f57")
	for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		K:box(x + a[1] * r * 0.62, y, z + a[2] * r * 0.62, 0.7, leg, 0.7, { skip = "t" })
	end
	K:box(x, y + leg - 0.6, z, r * 1.7, 0.6, r * 1.7, { bottom = true })
	K:color(o.color or "#8a5a3a")
	K:cyl(x, y + leg, z, r, h, 8, { noTop = true })
	K:color(o.band or "#4b4f57")
	K:cyl(x, y + leg + h * 0.3, z, r + 0.2, 0.5, 8, { noTop = true })
	K:cyl(x, y + leg + h * 0.72, z, r + 0.2, 0.5, 8, { noTop = true })
	K:color(o.roof or "#5a3a28")
	K:cyl(x, y + leg + h, z, r + 0.5, r * 0.7, 8, { r2 = 0.001, bottom = true })
end
function H.hut(K, x, y, z, w, d, h, o)
	o = o or {}
	on(K, o.layer or "paint", o.wall or "#eeeeee")
	K:box(x, y, z, w, h, d, { skip = "t" })
	on(K, "trim", o.roof or "#6d7278")
	K:box(x, y + h, z, w + 1, 0.8, d + 1, { bottom = true })
	move(K, x, y, z, o.yaw or 0, function()
		local at = if (o.yaw or 0) % 180 == 0 then d / 2 else w / 2
		qF(K, -1.8, 1.8, 0, 6.6, -at - 0.2, "#39424f")
	end)
end
function H.vent(K, x, y, z, h, r)
	on(K, "trim", "#9aa1a8")
	K:cyl(x, y, z, r or 0.6, h or 3, 6, { noTop = true })
	K:cyl(x, y + (h or 3), z, (r or 0.6) + 0.45, 0.7, 6, { bottom = true })
end
-- things on lines: a rope with washing from a to b
function H.laundry(K, a, b, n)
	local cols = { "#f2f0ea", "#e4572e", "#4a90c2", "#f2c14e", "#f2f0ea", "#7fb685", "#d86c9a" }
	local dir = b - a
	local f = V(-dir.Z, 0, dir.X).Unit
	on(K, "trim", "#3a3a3a")
	local up = V(0, 0.2, 0)
	K:quad(a, b, b + up, a + up)
	K:quad(b, a, a + up, b + up)
	for i = 1, n do
		local p = a + dir * ((i - 0.8) / n)
		local q = a + dir * ((i - 0.2) / n)
		local dn = V(0, -K.rng:NextNumber(1.8, 3.2), 0)
		local c = cols[K.rng:NextInteger(1, #cols)]
		K:quad(p + dn, q + dn, q, p, c)
		K:quad(q + dn, p + dn, p, q, c)
	end
end

-- A balcony on the wall. o: d depth, floor, rail (colour), style = "panel" | "bars", h, n bars, layer
function H.balcony(K, u, y, w, at, o)
	o = o or {}
	local d, h = o.d or 4, o.h or 3.4
	local x0, x1, z = u - w / 2, u + w / 2, -at - d
	on(K, "trim", o.floor or "#cfc8ba")
	bx(K, x0, x1, y - 0.9, y, z, -at, { skip = "k", bottom = true })
	on(K, o.layer or "trim", o.rail or "#2f6f5e")
	if o.style == "bars" then
		local t = 0.45
		for _, yy in if o.low then { y + 0.5, y + h - 0.6 } else { y + h - 0.6 } do
			bx(K, x0, x1, yy, yy + 0.6, z, z + t, { bottom = true })
			bx(K, x0, x0 + t, yy, yy + 0.6, z + t, -at, { skip = "fk", bottom = true })
			bx(K, x1 - t, x1, yy, yy + 0.6, z + t, -at, { skip = "fk", bottom = true })
		end
		local n = o.n or max(2, floor(w / 2.4))
		for i = 0, n do
			local x = x0 + 0.22 + (w - 0.44) * i / n
			bx(K, x - 0.22, x + 0.22, y, y + h - 0.6, z + 0.03, z + 0.4, { skip = "tk" })
		end
	else
		local t = 0.5
		local a, b, c = x0 + t, x1 - t, z + t
		bx(K, x0, x1, y, y + h, z, -at, { skip = "tk" })
		K:quad(V(a, y, c), V(b, y, c), V(b, y + h, c), V(a, y + h, c))
		K:quad(V(a, y, -at), V(a, y, c), V(a, y + h, c), V(a, y + h, -at))
		K:quad(V(b, y, c), V(b, y, -at), V(b, y + h, -at), V(b, y + h, c))
		on(K, "trim", o.cap or "#f3ecdc")
		bx(K, x0 - 0.2, x1 + 0.2, y + h, y + h + 0.45, z - 0.2, z + t + 0.2, { bottom = true })
		bx(K, x0 - 0.2, a + 0.2, y + h, y + h + 0.45, c + 0.2, -at, { skip = "fk", bottom = true })
		bx(K, b - 0.2, x1 + 0.2, y + h, y + h + 0.45, c + 0.2, -at, { skip = "fk", bottom = true })
	end
end

-- A box ridge along a list of points, w wide and h tall, sitting on them.
local function ridge(K, pts, w, h, color)
	if color then
		K:color(color)
	end
	local S = {}
	for i, p in pts do
		local d = (pts[min(i + 1, #pts)] - pts[max(i - 1, 1)])
		local n = V(-d.Z, 0, d.X).Unit * (w / 2)
		S[i] = { p - n - V(0, 0.4, 0), p + n - V(0, 0.4, 0), p + n + V(0, h, 0), p - n + V(0, h, 0) }
	end
	for i = 1, #S - 1 do
		local a, b = S[i], S[i + 1]
		K:quad(a[4], a[3], b[3], b[4])
		K:quad(a[1], a[4], b[4], b[1])
		K:quad(a[3], a[2], b[2], b[3])
	end
	local a, b = S[1], S[#S]
	K:quad(a[2], a[3], a[4], a[1])
	K:quad(b[1], b[4], b[3], b[2])
end

-- The solid ground of a lot.
function H.slab(K, w, d, c, o)
	on(K, "trim", c or "#b9b4aa")
	K:box(0, -4, 0, w, 4.4, d, o)
end

-- A wall-parallel shape (outline as for windows) from z0 (front) to z1 (back).
local function extr(K, loop, z0, z1, noBack)
	pane(K, loop, z0)
	local n = #loop
	if not noBack then
		local r = {}
		for i = n, 1, -1 do
			table.insert(r, loop[i])
		end
		pane(K, r, z1)
	end
	for i = 1, n do
		local p, q = loop[i], loop[i % n + 1]
		K:quad(V(q[1], q[2], z0), V(p[1], p[2], z0), V(p[1], p[2], z1), V(q[1], q[2], z1))
	end
end

-- A wall with arched openings: from x0 to x1, y0 to y1, front at `at`, th thick. bays = { { c, w, h, rise }, ... }
function H.arcade(K, x0, x1, y0, y1, at, th, bays, o)
	o = o or {}
	local zf, zb, n = -at, -at + th, o.n or 6
	for i, b in bays do
		local c, w, h, rise = b[1], b[2], b[3], b[4] or b[2] / 2
		local xl = if i == 1 then x0 else (c + bays[i - 1][1]) / 2
		local xr = if i == #bays then x1 else (c + bays[i + 1][1]) / 2
		local a, e, ys = c - w / 2, c + w / 2, y0 + h - rise
		qF(K, xl, a, y0, y1, zf)
		qF(K, e, xr, y0, y1, zf)
		K:quad(V(a, y0, zb), V(a, y0, zf), V(a, ys, zf), V(a, ys, zb))
		K:quad(V(e, y0, zf), V(e, y0, zb), V(e, ys, zb), V(e, ys, zf))
		if o.back then
			K:quad(V(xl, y0, zb), V(a, y0, zb), V(a, y1, zb), V(xl, y1, zb))
			K:quad(V(e, y0, zb), V(xr, y0, zb), V(xr, y1, zb), V(e, y1, zb))
		end
		local px, py = a, ys
		for k = 1, n do
			local t = pi - k / n * pi
			local x, y = c + cos(t) * w / 2, ys + sin(t) * rise
			K:quad(V(x, y, zf), V(px, py, zf), V(px, y1, zf), V(x, y1, zf))
			K:quad(V(px, py, zf), V(x, y, zf), V(x, y, zb), V(px, py, zb))
			if o.back then
				K:quad(V(px, py, zb), V(x, y, zb), V(x, y1, zb), V(px, y1, zb))
			end
			px, py = x, y
		end
	end
end

-- Front steps up to a door. h = height, w = width, d = depth in front of the wall; rail = colour of the railings
function H.stoop(K, u, w, h, at, o)
	o = o or {}
	local d, land = o.d or 6, o.land or 2.2
	local n = floor(h + 0.5)
	on(K, "trim", o.color or "#cbbfa9")
	for i = 1, n do
		local top = 0.4 + (h - 0.4) * i / n
		local z0 = -at - land - (d - land) * (n - i) / max(1, n - 1)
		local z1 = if i == n then -at else -at - land - (d - land) * (n - i - 1) / max(1, n - 1)
		bx(K, u - w / 2, u + w / 2, 0.4, top, z0, z1, { skip = "klr" })
	end
	for _, s in { -1, 1 } do
		local a, b = min(u + s * w / 2, u + s * (w / 2 + 0.9)), max(u + s * w / 2, u + s * (w / 2 + 0.9))
		bx(K, a, b, 0.4, h + 0.2, -at - land, -at, { skip = "k" })
		bx(K, a, b, 0.4, 1.6, -at - d, -at - land, { skip = "k" })
		if o.rail then
			local x = (a + b) / 2
			on(K, "trim", o.rail)
			bx(K, x - 0.25, x + 0.25, 1.6, 4.8, -at - d + 0.2, -at - d + 0.7, {})
			bx(K, x - 0.2, x + 0.2, h + 0.2, h + 3.4, -at - land, -at - land + 0.4, {})
			local p, q = V(x, 4.5, -at - d + 0.4), V(x, h + 3.2, -at - land + 0.2)
			local m, l = (p + q) / 2, (q - p).Magnitude
			K:at(CFrame.lookAt(m, q), function()
				K:box(0, -0.2, 0, 0.45, 0.45, l, { bottom = true })
			end)
			bx(K, x - 0.22, x + 0.22, h + 2.9, h + 3.35, -at - land, -at, { skip = "fk", bottom = true })
			on(K, "trim", o.color or "#cbbfa9")
		end
	end
end

-- A cornice across a party-wall front: list of { height, out, colour }, then brackets below it.
function H.cornice(K, w, y, at, steps, o)
	o = o or {}
	local yy = y
	for _, s in steps do
		on(K, s[4] or "trim", s[3] or STONE)
		bx(K, -w / 2, w / 2, yy, yy + s[1], -at - s[2], -at + (o.back or 0), { skip = if o.back then "" else "k", bottom = true })
		yy += s[1]
	end
	if o.n then
		on(K, "trim", o.color or STONE)
		for i = 0, o.n - 1 do
			local x = -w / 2 + 1.4 + (w - 2.8) * i / (o.n - 1)
			K:box(x, y - (o.bh or 2), -at - 0.7, o.bw or 1, o.bh or 2, 1.4, { skip = "kt", bottom = true })
		end
	end
end

-- Low hedge / planter in a front yard
function H.planter(K, x0, x1, z0, z1, o)
	o = o or {}
	on(K, "trim", o.box or "#cbbfa9")
	local h = o.h or 1.4
	bx(K, x0, x1, 0.4, 0.4 + h, z0, z1, { top = "#5a4636" })
	K:color(o.green or "#5d8a3f")
	bx(K, x0 + 0.4, x1 - 0.4, 0.4 + h, 0.4 + h + (o.g or 1.6), z0 + 0.4, z1 - 0.4, { taper = 0.86 })
end

-- OLD TOWN ========================================================================================================
local CREAM, STONE, IRON, GOLD, WOOD = "#f6efdf", "#dccbaa", "#2e3034", "#e0a93a", "#7a4a2c"
local TILE, RIB, RIDGE, EDGE = "#c4623c", "#d27a50", "#9c4428", "#a24c2e"
local BLUE, GREEN, RED, TEAL, NAVY = "#2f74ad", "#2f7d5c", "#b3412d", "#2b8a8c", "#2b4a78"
local PAVE = "#cdbfa6"
local TINTS = { "#f2e2c0", "#eebb8c", "#e69a86", "#f0d086", "#a8cfdc", "#bcd9bf", "#f3efe6" }
local BLOOM = { "#d9385a", "#f2c14e", "#e86a9a", "#f4f0e8", "#e4572e" }

-- One tiled roof slope. a, b = eave from left to right seen from outside, c, d = top edge (right, left; may be one point).
-- o: t = thickness, c = tile colour, edge, ribs = spacing (0 = none), open = no underside
local function tiles(K, a, b, c, d, o)
	o = o or {}
	local u = V(0, o.t or 1, 0)
	local point = (c - d).Magnitude < 0.05
	on(K, "trim", o.c or TILE)
	if point then
		K:tri(a + u, b + u, c + u)
	else
		K:quad(a + u, b + u, c + u, d + u)
	end
	local edge = o.edge or EDGE
	K:quad(a, b, b + u, a + u, edge)
	if not o.open then
		if point then
			K:tri(b, a, c, edge)
		else
			K:quad(b, a, d, c, edge)
		end
		if not o.hip then
			K:quad(b, c, c + u, b + u, edge)
			K:quad(d, a, a + u, d + u, edge)
		end
	end
	local gap = o.ribs or 6
	if gap <= 0 then
		return
	end
	local L, U = (b - a).Magnitude, (b - a).Unit
	local w = (d - a) - U * (d - a):Dot(U)
	local top, W = w.Magnitude, w.Unit
	local du, cu, N = (d - a):Dot(U), (c - a):Dot(U), U:Cross(W)
	if N.Y < 0 then
		N = -N
	end
	local n = max(1, floor(L / gap + 0.5))
	local rw, rh = 0.55, 0.55
	K:color(o.rib or RIB)
	for i = 1, n do
		local x = L * (i - 0.5) / n
		local h = top
		if x < du then
			h = top * x / du
		elseif x > cu then
			h = top * (L - x) / (L - cu)
		end
		if h > 1.5 then
			local p = a + u + U * x - W * 0.25
			local q = p + W * h
			local e, f = U * rw, N * rh
			K:quad(p + f, p + e, q + e, q + f)
			K:quad(p - e, p + f, q + f, q - e)
			K:tri(p - e, p + e, p + f, RIDGE)
		end
	end
end

-- Gable roof with the ridge along X between two party walls. Walls at z0 / z1 are y high; over = overhang front, back.
local function roofX(K, x0, x1, z0, z1, y, rise, o)
	o = o or {}
	local zr = o.zr or (z0 + z1) / 2
	local of, ob = o.of or 3, o.ob or 1.4
	local yf, yb = y - of * rise / (zr - z0), y - ob * rise / (z1 - zr)
	local L, R = V(x0, y + rise, zr), V(x1, y + rise, zr)
	tiles(K, V(x1, yf, z0 - of), V(x0, yf, z0 - of), L, R, o)
	tiles(K, V(x0, yb, z1 + ob), V(x1, yb, z1 + ob), R, L, o)
	on(K, "trim", o.ridge or RIDGE)
	local t = V(0, o.t or 1, 0)
	ridge(K, { L + t, R + t }, 1.8, 0.9)
	on(K, "paint", o.wall or "#ffffff")
	if o.gl ~= false then
		K:tri(V(x0, y, z0), V(x0, y, z1), L)
	end
	if o.gr ~= false then
		K:tri(V(x1, y, z1), V(x1, y, z0), R)
	end
end

-- Gable roof with the ridge along Z, the gable looks at the street. ox = sideways overhang.
local function roofZ(K, x0, x1, z0, z1, y, rise, o)
	o = o or {}
	local xr = o.xr or (x0 + x1) / 2
	local ox, of, ob = o.ox or 0, o.of or 2.6, o.ob or 1.4
	local yl, yr = y - ox * rise / (xr - x0), y - ox * rise / (x1 - xr)
	local F, B = V(xr, y + rise, z0 - of), V(xr, y + rise, z1 + ob)
	tiles(K, V(x0 - ox, yl, z0 - of), V(x0 - ox, yl, z1 + ob), B, F, o)
	tiles(K, V(x1 + ox, yr, z1 + ob), V(x1 + ox, yr, z0 - of), F, B, o)
	on(K, "trim", o.ridge or RIDGE)
	local t = V(0, o.t or 1, 0)
	ridge(K, { F + t - V(0, 0, 0.3), B + t }, 1.8, 0.9)
	on(K, "paint", o.wall or "#ffffff")
	K:tri(V(x1, y, z0), V(x0, y, z0), V(xr, y + rise, z0))
	K:tri(V(x0, y, z1), V(x1, y, z1), V(xr, y + rise, z1))
end

-- Hipped roof over the rectangle, eaves ox / of / ob outside of it.
local function roofHip(K, x0, x1, z0, z1, y, rise, o)
	o = o or {}
	local ox, of, ob = o.ox or 0, o.of or 3, o.ob or 1.4
	local X0, X1, Z0, Z1 = x0 - ox, x1 + ox, z0 - of, z1 + ob
	local w, d = X1 - X0, Z1 - Z0
	local xm, zm = (X0 + X1) / 2, (Z0 + Z1) / 2
	local ye = y - (o.drop or 0.6)
	local inset = o.inset or min(w, d) / 2
	local A, B
	local fl, fr, bl, br = V(X0, ye, Z0), V(X1, ye, Z0), V(X0, ye, Z1), V(X1, ye, Z1)
	local p = setmetatable({ hip = true, open = true }, { __index = o })
	if w >= d then
		A, B = V(min(xm, X0 + inset), y + rise, zm), V(max(xm, X1 - inset), y + rise, zm)
		tiles(K, fr, fl, A, B, p)
		tiles(K, bl, br, B, A, p)
		tiles(K, fl, bl, A, A, p)
		tiles(K, br, fr, B, B, p)
	else
		A, B = V(xm, y + rise, min(zm, Z0 + inset)), V(xm, y + rise, max(zm, Z1 - inset))
		tiles(K, fr, fl, A, A, p)
		tiles(K, bl, br, B, B, p)
		tiles(K, fl, bl, B, A, p)
		tiles(K, br, fr, A, B, p)
	end
	on(K, "trim", o.soffit or EDGE)
	qB(K, X0, X1, Z0, Z1, ye)
	K:color(o.ridge or RIDGE)
	local t = V(0, o.t or 1, 0)
	local function r(a, b)
		ridge(K, { a + t, b + t }, 1.5, 0.8)
	end
	r(fl, A)
	r(bl, if w >= d then A else B)
	r(fr, if w >= d then B else A)
	r(br, B)
	if (A - B).Magnitude > 1 then
		r(A, B)
	end
end

local function flowers(K, u, y, w, at, o)
	o = o or {}
	on(K, "trim", o.box or "#a9532f")
	bx(K, u - w / 2, u + w / 2, y, y + 1.3, -at - 1.7, -at - 0.1, { skip = "k", bottom = true })
	K:color("#4f8f45")
	bx(K, u - w / 2 + 0.2, u + w / 2 - 0.2, y + 1.3, y + 2.3, -at - 1.8, -at - 0.2, { skip = "k", taper = { 0.92, 0.7 } })
	local n = o.n or max(2, floor(w / 2.1))
	for i = 1, n do
		K:color(BLOOM[K.rng:NextInteger(1, #BLOOM)])
		local x = u - w / 2 + w * (i - 0.5) / n
		K:cyl(x, y + 1.7 + (i % 2) * 0.3, -at - 1.35, 0.8, 1.1, 4, { r2 = 0 })
	end
end

-- Shuttered window: cream frame, cross bars, sill, shutters with a lighter panel; o.box = flower box below it.
local function win(K, u, y, w, h, at, shut, o)
	o = o or {}
	H.win(K, u, y, w, h, at, { frame = o.frame or CREAM, t = o.t or 0.6, out = 0.6, mv = o.mv or 1, mh = o.mh or 1, arch = o.arch, n = o.n or 5, sill = if o.sill == false then nil else o.sill or CREAM, flat = o.flat, bar = o.bar, head = o.head })
	if shut then
		local sw = o.sw or w * 0.46
		local t = o.t or 0.6
		for _, s in { -1, 1 } do
			local cx = u + s * (w / 2 + t + sw / 2 + 0.1)
			on(K, "trim", shut)
			bx(K, cx - sw / 2, cx + sw / 2, y - 0.2, y + h + 0.2, -at - (if o.flat then 0.35 else 0.55), -at, { skip = if o.flat then "klrt" else "k" })
			if not o.flat then
				K:color(shade(shut, 0.18))
				qF(K, cx - sw / 2 + 0.4, cx + sw / 2 - 0.4, y + 0.4, y + h - 0.4, -at - 0.75)
			end
		end
	end
	if o.box then
		flowers(K, u, y - 2.2, w + 1, at)
	end
end

-- Chimney stack with a little tiled cap.
local function chimney(K, x, y, z, h, o)
	o = o or {}
	local w = o.w or 3
	on(K, "paint", "#f4f4f4")
	K:box(x, y, z, w, h, w * 0.9, { skip = "t" })
	on(K, "trim", CREAM)
	K:box(x, y + h, z, w + 0.8, 0.7, w * 0.9 + 0.8, { bottom = true })
	K:color("#4a3a34")
	K:box(x, y + h + 0.7, z, w * 0.6, 1, w * 0.5, { skip = "t" })
	K:color(RIDGE)
	K:box(x, y + h + 1.7, z, w + 0.4, 1, w * 0.9 + 0.4, { taper = { 0.9, 0.05 }, bottom = true })
end

-- The back wall: flat shuttered windows on the upper floors, a door and small windows below.
local function back(K, W, at, ys, shut, o)
	o = o or {}
	side(K, "k", function()
		local n = o.n or floor(W / 14 + 0.5)
		for _, y in ys do
			for i = 1, n do
				win(K, -W / 2 + W * (i - 0.5) / n, y, 4.6, 6, at, shut, { flat = true, t = 0.5, sw = 2, mh = 0, sill = false })
			end
		end
		local du = W / 2 - W * 0.5 / n
		H.door(K, du, 0.4, 5, 8.6, at, { leaf = o.leaf or shut, frame = CREAM, arch = 1.6 })
		for i = 1, n - 1 do
			if i % 2 == 1 or n > 3 then
				win(K, -W / 2 + W * (i - 0.5) / n, 4.4, 4.2, 4.4, at, nil, { flat = true, t = 0.5, mh = 0, sill = false })
			end
		end
	end)
end

-- Umbrella with a table
local function parasol(K, x, y, z, c, o)
	o = o or {}
	local r = o.r or 4
	on(K, "trim", CREAM)
	K:cyl(x, y, z, 0.22, o.h or 8, 4, { noTop = true })
	if o.table ~= false then
		K:cyl(x, y + 2.8, z, 1.7, 0.4, 8, { bottom = true })
	end
	K:color(c)
	K:cyl(x, y + (o.h or 8) - 0.6, z, r, 1.9, 8, { r2 = 0.15, bottom = true })
end

local function pot(K, x, z, s, c)
	on(K, "trim", "#b8603a")
	K:cyl(x, 0.4, z, 0.8 * s, 1.7 * s, 6, { r2 = 1.1 * s, top = "#5a4636" })
	K:color(c or "#4f8f45")
	K:blob(x, 0.4 + 2.9 * s, z, 1.4 * s, 1.6 * s, 1.4 * s, floor(x * 7 + z) % 50 + 3)
end

-- Plain plinth along the street front.
local function plinth(K, x0, x1, at, h, c)
	on(K, "trim", c or STONE)
	bx(K, x0, x1, 0.4, h or 2, -at - 0.5, -at, { skip = "klr" })
end

local function body(K, x0, x1, y0, y1, z0, z1, o)
	on(K, "paint", o and o.c or "#ffffff")
	bx(K, x0, x1, y0, y1, z0, z1, { skip = (o and o.skip) or "t", top = o and o.top })
end
local function band(K, x0, x1, y, at, h, out, c)
	on(K, "trim", c or CREAM)
	bx(K, x0, x1, y, y + (h or 0.9), -at - (out or 0.6), -at, { skip = "klr", bottom = true })
end

-- Bakery: gable to the street, striped awning, round window, hanging loaf.
function M.OT_40_2(K)
	K:size(40, 54, 40)
	K.tints = TINTS
	H.slab(K, 40, 54, PAVE)
	body(K, -20, 20, 0.4, 26, -24, 26)
	roofZ(K, -20, 20, -24, 26, 26, 12.4, { of = 2.8 })
	plinth(K, -20, 20, 24)
	band(K, -20, 20, 13, 24)
	H.shop(K, 5, 0.4, 24, 9.6, 24, { n = 4, door = { [1] = true }, frame = "#6b3a24", kick = "#8a5030", leaf = "#a8683c", goods = { "#d99a4e", "#c97f35", "#e8c07a", "#f0d8a0" } })
	H.awning(K, 5, 9.4, 27, 24, { c1 = RED, c2 = CREAM, n = 9, d = 4, h = 2.4 })
	H.door(K, -13.4, 0.4, 5.4, 9.6, 24, { arch = true, leaf = GREEN, frame = STONE })
	H.board(K, "PANIFICIO", 5, 14.6, 21, 2.8, 24, { board = "#6b3a24", rim = GOLD, ink = "#ffe9b8", glow = true, out = 0.6 })
	for _, u in { -9.6, 9.6 } do
		win(K, u, 19.4, 5.4, 6, 24, GREEN)
	end
	H.win(K, 0, 0, 0, 0, 24, { loop = round(0, 30.6, 2.2, 10), frame = CREAM, t = 0.8 })
	-- hanging loaf
	on(K, "trim", IRON)
	bx(K, -7.7, -7.3, 13.6, 14, -27, -24, { bottom = true, skip = "k" })
	K:color("#d99a4e")
	K:blob(-7.5, 11.8, -26.4, 0.9, 1.3, 1.9, 5, 0.04)
	pot(K, -18, -25.6, 0.9)
	pot(K, -8.9, -25.6, 0.9, "#c2557a")
	chimney(K, 10, 31, 8, 8)
	back(K, 40, 26, { 16.4 }, GREEN, { n = 3 })
end

-- Tall narrow house: arched door, iron balcony, open loggia under a hipped roof.
function M.OT_40_3(K)
	K:size(40, 54, 51)
	K.tints = TINTS
	H.slab(K, 40, 54, PAVE)
	body(K, -20, 20, 0.4, 26, -24, 26, { skip = "", top = "#c98a5e" })
	body(K, -20, 20, 26, 39, -16, 26)
	plinth(K, -20, 20, 24, 3)
	on(K, "paint", "#ffffff")
	H.arcade(K, -20, 20, 26, 39, 24, 1.6, { { -12.6, 9.4, 10 }, { 0, 9.4, 10 }, { 12.6, 9.4, 10 } }, { back = true, n = 6 })
	side(K, "l", function()
		qF(K, 16, 24, 26, 39, -20)
	end)
	side(K, "r", function()
		qF(K, -24, -16, 26, 39, -20)
	end)
	K:quad(V(-19, 26, -16), V(-19, 26, -22.4), V(-19, 39, -22.4), V(-19, 39, -16))
	K:quad(V(19, 26, -22.4), V(19, 26, -16), V(19, 39, -16), V(19, 39, -22.4))
	band(K, -20, 20, 25.6, 24, 1, 0.8)
	for _, u in { -12.6, 0, 12.6 } do
		on(K, "trim", CREAM)
		bx(K, u - 4.7, u + 4.7, 29, 29.7, -23.9, -22.9, { skip = "lr", bottom = true })
		for i = -1, 1 do
			K:cyl(u + i * 2.6, 26.4, -23.4, 0.45, 2.6, 4, { noTop = true })
		end
		win(K, u, 28, 4.6, 7.4, 16, nil, { flat = true, t = 0.5 })
	end
	H.door(K, 0, 0.4, 7, 10.6, 24, { arch = true, double = true, leaf = NAVY, frame = STONE, t = 1.2, out = 1 })
	for _, u in { -12.8, 12.8 } do
		win(K, u, 4.4, 5, 5.6, 24, NAVY)
		win(K, u, 14.4, 5, 8, 24, NAVY, { sill = false })
	end
	win(K, 0, 14.4, 5, 8, 24, nil, { sill = false })
	H.balcony(K, 0, 13.6, 38, 24, { d = 3.6, style = "bars", rail = IRON, floor = CREAM, n = 10 })
	flowers(K, -11, 14, 9, 25.8)
	flowers(K, 11, 14, 9, 25.8)
	roofHip(K, -20, 20, -24, 26, 39, 11, {})
	chimney(K, -8, 43, 10, 9)
	back(K, 40, 26, { 16.4, 29.4 }, NAVY, { n = 3 })
end

-- Trattoria with a roof terrace: pergola with vines, tables, stair house at the back.
function M.OT_48_2(K)
	K:size(48, 54, 38)
	K.tints = TINTS
	H.slab(K, 48, 54, PAVE)
	body(K, -24, 24, 0.4, 26, -24, 26)
	H.flat(K, -24, 24, -24, 26, 26, { ph = 3, t = 1.2, roof = "#d08a5c" })
	on(K, "trim", RIDGE)
	bx(K, -24, 24, 29, 29.8, -24.8, -22.4, { bottom = true })
	bx(K, -24, 24, 29, 29.8, 24.4, 26.8, { bottom = true })
	bx(K, -24, -22.4, 29, 29.8, -22.4, 24.4, { skip = "fk", bottom = true })
	bx(K, 22.4, 24, 29, 29.8, -22.4, 24.4, { skip = "fk", bottom = true })
	plinth(K, -24, 24, 24, 2, "#b98f6a")
	for i, u in { -15.6, 0, 15.6 } do
		H.win(K, u, if i == 2 then 0.4 else 2.6, 9, if i == 2 then 10.4 else 8.2, 24, { arch = 3, n = 6, frame = STONE, t = 1, out = 0.8, mv = 2, bar = "#6b3a24", mh = 1 })
	end
	H.awning(K, 0, 9.6, 44, 24, { c1 = GREEN, c2 = CREAM, n = 11, d = 4.4, h = 3 })
	H.board(K, "TRATTORIA", 0, 15.4, 20, 3.2, 24, { board = GREEN, rim = CREAM, ink = "#fff3d6", glow = true, out = 0.6 })
	for _, u in { -17.4, 17.4 } do
		win(K, u, 16.8, 5.4, 6.6, 24, GREEN, { box = true })
	end
	win(K, 0, 20, 5.4, 4, 24, GREEN, { mh = 0 })
	for _, x in { -22, -7.8, 7.8, 22 } do
		pot(K, x, -25.4, 0.95, if x < 0 then "#c2557a" else nil)
	end
	-- pergola
	on(K, "trim", WOOD)
	for _, x in { -19, 0, 19 } do
		for _, z in { -19, -3 } do
			K:box(x, 26, z, 1.1, 10, 1.1, { skip = "t" })
		end
	end
	for _, z in { -19, -3 } do
		bx(K, -21.6, 21.6, 36, 37, z - 0.5, z + 0.5, { bottom = true })
	end
	K:color(shade(WOOD, 0.15))
	for i = 0, 6 do
		bx(K, -19.4 + i * 6.3, -18.6 + i * 6.3, 37, 37.8, -21.4, -0.6, { bottom = true })
	end
	for i, p in { { -15, -6, 5 }, { -5, -16, 4.4 }, { 8, -7, 5.4 }, { 17, -17, 4.2 }, { -19, -18, 3.6 } } do
		on(K, "trim", if i % 2 == 0 then "#5a9a48" else "#4a8742")
		K:blob(p[1], 38.4, p[2], p[3], 1.5, p[3] * 0.8, i * 3)
	end
	for _, x in { -11, 11 } do
		on(K, "trim", CREAM)
		K:cyl(x, 26.1, -11, 0.4, 2.6, 6, { noTop = true })
		K:cyl(x, 28.7, -11, 2.4, 0.4, 8, { bottom = true })
	end
	body(K, -21, -9, 26, 34, 12, 24.8)
	roofZ(K, -21, -9, 12, 24.8, 34, 3.4, { ox = 1, of = 1, ob = 1, ribs = 3.4 })
	H.door(K, -15, 26, 4.4, 7, -12, { leaf = GREEN, frame = CREAM, t = 0.5 })
	chimney(K, 17, 26, 18, 8)
	back(K, 48, 26, { 16.4 }, GREEN)
end

-- Townhouse with a lookout tower on one side and a portal below it.
function M.OT_48_3(K)
	K:size(48, 54, 56)
	K.tints = TINTS
	H.slab(K, 48, 54, PAVE)
	body(K, -8, 24, 0.4, 39, -23, 26, { skip = "tl" })
	body(K, -24, -8, 0.4, 48, -25, 26, { skip = "tk" })
	on(K, "paint", "#ffffff")
	side(K, "k", function()
		qF(K, 8, 24, 0.4, 39, -26)
	end)
	roofX(K, -8, 24, -23, 26, 39, 10, { gl = false })
	-- tower top set back from the rear, with its own roof
	plinth(K, -8, 24, 23)
	plinth(K, -24, -8, 25, 2)
	band(K, -8, 24, 13, 23)
	band(K, -24, -8, 25.8, 25, 1, 0.7)
	band(K, -24, -8, 38.6, 25, 1, 0.7)
	H.door(K, -16, 0.4, 7.4, 11.4, 25, { arch = true, double = true, leaf = RED, frame = STONE, t = 1.4, out = 1.2 })
	win(K, -16, 16, 5, 8, 25, nil, { arch = true })
	win(K, -16, 29, 5, 7.6, 25, nil, { arch = true })
	for _, s in { { "f", 25, -16 }, { "r", 8, -16 } } do
		side(K, s[1], function()
			if s[1] == "f" then
				for _, d in { -3.4, 3.4 } do
					H.win(K, s[3] + d, 41, 3.6, 6, s[2], { arch = true, n = 5, frame = CREAM, t = 0.6 })
				end
			end
		end)
	end
	roofHip(K, -24, -8, -25, 26, 48, 7, { of = 2, ob = 1.2, inset = 14 })
	H.shop(K, 8, 0.4, 25, 9.6, 23, { n = 4, door = { [2] = true }, frame = NAVY, kick = NAVY, leaf = "#c96a3a", goods = { "#e4572e", "#f2c14e", "#4a90c2", "#7fb685" } })
	H.awning(K, 8, 9.6, 28, 23, { c1 = "#e0a02e", c2 = CREAM, n = 9, d = 4, h = 2.6 })
	for _, u in { 1, 15.6 } do
		win(K, u, 15.4, 5, 7.6, 23, RED, { sill = false })
		win(K, u, 29.6, 5, 6, 23, RED, { box = true })
	end
	H.balcony(K, 8.4, 14.4, 27, 23, { d = 3.4, style = "bars", rail = IRON, floor = CREAM, n = 8 })
	flowers(K, 8.4, 14.8, 10, 24.6)
	chimney(K, 16, 43, 10, 9)
	back(K, 48, 26, { 16.4, 29.4 }, RED)
end

-- Arcaded ground floor with a bookshop and a coffee bar, two dormers in a long tiled roof.
function M.OT_56_2(K)
	K:size(56, 54, 39)
	K.tints = TINTS
	H.slab(K, 56, 54, PAVE)
	body(K, -28, 28, 0.4, 13, -14, 26)
	body(K, -28, 28, 13, 26, -24, 26, { skip = "tf" })
	on(K, "paint", "#ffffff")
	local bays = {}
	for i = 0, 3 do
		table.insert(bays, { -20.4 + i * 13.6, 10.4, 11, 4.4 })
	end
	H.arcade(K, -28, 28, 0.4, 26, 24, 2, bays, { n = 6 })
	side(K, "l", function()
		qF(K, 14, 24, 0.4, 13, -28)
	end)
	side(K, "r", function()
		qF(K, -24, -14, 0.4, 13, -28)
	end)
	K:quad(V(-27, 0.4, -14), V(-27, 0.4, -22), V(-27, 13, -22), V(-27, 13, -14))
	K:quad(V(27, 0.4, -22), V(27, 0.4, -14), V(27, 13, -14), V(27, 13, -22))
	on(K, "trim", CREAM)
	qB(K, -28, 28, -22, -14, 13)
	for _, x in { -13.6, 0, 13.6 } do
		bx(K, x - 1.9, x + 1.9, 6.4, 7.3, -24.5, -21.8, { bottom = true })
		K:color(STONE)
		bx(K, x - 2, x + 2, 0.4, 1.8, -24.6, -21.6, {})
		K:color(CREAM)
	end
	H.shop(K, -14, 0.4, 24, 9.4, 14, { n = 4, door = { [2] = true }, frame = "#274b3c", kick = "#2f7d5c", leaf = GOLD, goods = { "#b3412d", "#2f74ad", "#e0a93a", "#f4f0e8", "#2f7d5c" } })
	H.shop(K, 14, 0.4, 24, 9.4, 14, { n = 4, door = { [3] = true }, frame = "#5a2f22", kick = "#8a4632", leaf = "#c96a3a" })
	H.board(K, "LIBRERIA", -14, 13.2, 16, 2.6, 24, { board = "#274b3c", ink = "#ffe9b8", glow = true, out = 0.6 })
	H.board(K, "CAFFE SOLE", 14, 13.2, 18, 2.6, 24, { board = "#8a4632", ink = "#ffe9b8", glow = true, out = 0.6 })
	for i = 0, 3 do
		local u = -20.4 + i * 13.6
		win(K, u, 18, 5.2, 5.8, 24, TEAL, { sill = CREAM })
	end
	for _, x in { 8, 20 } do
		on(K, "trim", CREAM)
		K:cyl(x, 0.4, -18, 0.3, 2.6, 6, { noTop = true })
		K:cyl(x, 3, -18, 1.9, 0.4, 8, { bottom = true })
	end
	pot(K, 0, -25.8, 0.85)
	roofX(K, -28, 28, -24, 26, 26, 12.4)
	for _, x in { -13.6, 13.6 } do
		body(K, x - 4, x + 4, 27, 33.4, -20.4, -8)
		roofZ(K, x - 4, x + 4, -20.4, -6, 33.4, 3, { ox = 0.8, of = 1, ob = 0, ribs = 0 })
		H.win(K, x, 29, 3.6, 3.8, 20.4, { frame = CREAM, t = 0.6, mv = 1 })
	end
	chimney(K, 0, 33, 8, 9)
	back(K, 56, 26, { 16.4 }, TEAL)
end

-- Stepped house: a tall gable next to a lower wing with a sunny terrace and stairs up to it.
function M.OT_56_3(K)
	K:size(56, 54, 50)
	K.tints = TINTS
	H.slab(K, 56, 54, PAVE)
	body(K, -28, 4, 0.4, 39, -25, 26)
	body(K, 4, 28, 0.4, 26, -22, 26, { skip = "tl", c = "#f3e6d6" })
	roofZ(K, -28, 4, -25, 26, 39, 11, { of = 2.4 })
	H.flat(K, 4, 28, -22, 26, 26, { ph = 2.6, t = 1, wall = "#f3e6d6", roof = "#d08a5c", cope = RIDGE, ox = 0, oz = 0.5 })
	plinth(K, -28, 4, 25)
	plinth(K, 4, 28, 22)
	band(K, -28, 4, 13, 25)
	H.door(K, -12, 0.4, 8.4, 11, 25, { arch = true, double = true, leaf = WOOD, frame = STONE, t = 1.4, out = 1.2 })
	for _, u in { -21.6, -2.4 } do
		win(K, u, 4, 4, 5, 25, BLUE)
	end
	for _, u in { -20, -4 } do
		win(K, u, 16.4, 5, 7, 25, BLUE, { box = true })
	end
	for _, u in { -20, -12, -4 } do
		win(K, u, 28.4, 3.8, 7, 25, nil, { arch = true, n = 5, sill = false })
	end
	H.balcony(K, -12, 27, 25, 25, { d = 2.8, style = "bars", rail = IRON, floor = CREAM, n = 8 })
	H.win(K, 0, 0, 0, 0, 25, { loop = round(-12, 42.6, 1.8, 8), frame = CREAM, t = 0.7 })
	-- wing: wine bar with an awning
	H.shop(K, 16, 0.4, 20, 9.4, 22, { n = 3, door = { [2] = true }, frame = "#5a2433", kick = "#7c3247", leaf = GOLD, goods = { "#5c2436", "#7c3247", "#d8b45a", "#3f6b48" } })
	H.awning(K, 16, 9.6, 22.6, 22, { c1 = "#8c2f45", c2 = CREAM, n = 7, d = 4.4, h = 2.6 })
	H.board(K, "ENOTECA", 16, 14.8, 14, 2.8, 22, { board = "#5a2433", rim = GOLD, ink = "#ffe9b8", glow = true, out = 0.6 })
	for _, u in { 10.4, 21.6 } do
		win(K, u, 19, 4.4, 5, 22, BLUE)
	end
	for _, x in { 5.8, 26.4 } do
		on(K, "trim", "#9a6238")
		K:cyl(x, 0.4, -24, 1.3, 3.2, 8, { top = "#c08a52" })
		K:color(IRON)
		K:cyl(x, 1.2, -24, 1.45, 0.4, 8, { noTop = true })
		K:cyl(x, 2.5, -24, 1.45, 0.4, 8, { noTop = true })
	end
	-- terrace
	parasol(K, 18, 26, -13, "#f2c14e", { r = 5 })
	parasol(K, 18, 26, 4, "#f4f0e8", { r = 5 })
	on(K, "trim", CREAM)
	for i = 1, 4 do
		bx(K, 4, 10 - i * 1.4 + 1.4, 26, 26 + i * 1.1, 11, 18, {})
	end
	side(K, "r", function()
		H.door(K, 14.5, 30.4, 4.6, 7.2, -4 + 8, { leaf = BLUE, frame = CREAM, t = 0.6 })
		win(K, -8, 30, 4.4, 5.4, 4, BLUE)
	end)
	flowers(K, 16, 27, 14, 20)
	chimney(K, -20, 41, 12, 9)
	back(K, 56, 26, { 16.4 }, BLUE)
	side(K, "k", function()
		for _, u in { 6, 18 } do
			win(K, u, 29.4, 4.6, 6, 26, BLUE, { flat = true, t = 0.5, sw = 2, mh = 0 })
		end
	end)
end

-- House with an outside stair up to a covered porch, gable wing beside it.
function M.OT_64_2(K)
	K:size(64, 54, 39)
	K.tints = TINTS
	H.slab(K, 64, 54, PAVE)
	body(K, -32, -4, 0.4, 26, -25, 26)
	body(K, -4, 32, 0.4, 26, -16, 26, { skip = "tl" })
	roofZ(K, -32, -4, -25, 26, 26, 12, { of = 2.4 })
	roofX(K, -4, 32, -16, 26, 26, 9, { of = 4 })
	plinth(K, -32, -4, 25)
	plinth(K, -4, 32, 16)
	-- gable wing
	H.door(K, -18, 0.4, 9.6, 10.4, 25, { arch = 3, double = true, leaf = GREEN, frame = STONE, t = 1.2, out = 1 })
	for _, u in { -26.6, -9.4 } do
		win(K, u, 4.4, 3.4, 5, 25, nil, { arch = true })
	end
	for _, u in { -25, -11 } do
		win(K, u, 16.6, 5, 7, 25, GREEN, { box = true })
	end
	win(K, -18, 28.4, 3.4, 5, 25, nil, { arch = true, n = 5 })
	band(K, -32, -4, 13, 25)
	-- stair against the set-back wall, landing in the corner
	body(K, -4, 6, 0.4, 13, -24, -16, { skip = "kl", top = "#c98a5e" })
	local n = 10
	for i = 1, n do
		local x1 = 29 - (i - 1) * 2.3
		on(K, "trim", STONE)
		K:quad(V(x1, 0.4 + (i - 1) * 1.145, -22.4), V(x1, 0.4 + (i - 1) * 1.145, -16), V(x1, 0.4 + i * 1.145, -16), V(x1, 0.4 + i * 1.145, -22.4), shade(STONE, -0.12))
		qT(K, x1 - 2.3, x1, -22.8, -16, 0.4 + i * 1.145)
		K:color("#c98a5e")
		bx(K, x1 - 2.3, x1 + 0.3, i * 1.145, 0.4 + i * 1.145 + 0.06, -22.9, -22.4, { skip = "k", bottom = true })
		on(K, "paint", "#f1f1f1")
		qF(K, x1 - 2.3, x1, 0.4, 0.4 + i * 1.145, -22.4)
		if i % 3 == 1 then
			on(K, "trim", IRON)
			K:box(x1 - 1.1, 0.4 + i * 1.145, -22, 0.4, 3.2, 0.4, { skip = "t" })
		end
	end
	on(K, "trim", IRON)
	do
		local p, q = V(29, 4.2, -22), V(6, 15.6, -22)
		K:at(CFrame.lookAt((p + q) / 2, q), function()
			K:box(0, 0, 0, 0.6, 0.5, (q - p).Magnitude, { bottom = true })
		end)
	end
	H.win(K, 11, 3, 3.4, 4, 22.4, { frame = STONE, arch = true, n = 5, t = 0.7, mv = 1 })
	-- niche under the landing, parapet and porch roof
	H.door(K, 1, 0.4, 5, 8.4, 24, { arch = true, leaf = WOOD, frame = STONE })
	on(K, "paint", "#f1f1f1")
	bx(K, -4, 6, 13, 15.6, -24, -23, { skip = "l" })
	on(K, "trim", RIDGE)
	bx(K, -4, 6.4, 15.6, 16.3, -24.4, -22.6, { skip = "l", bottom = true })
	on(K, "trim", WOOD)
	K:box(5.2, 13, -22.4, 1.1, 9.4, 1.1, { skip = "t" })
	bx(K, -4, 6, 22, 23, -23, -21.8, { skip = "l", bottom = true })
	tiles(K, V(6.8, 22.6, -25), V(-4, 22.6, -25), V(-4, 26, -16), V(6.8, 26, -16), {})
	H.door(K, 1, 13, 5, 8.4, 16, { leaf = GREEN, frame = CREAM })
	for _, u in { 12.4, 24 } do
		win(K, u, 17, 5, 6, 16, GREEN, { box = true })
	end
	pot(K, 17, -25, 0.95, "#c2557a")
	pot(K, 22, -25, 0.75)
	pot(K, -13, -26, 0.8)
	pot(K, -23, -26, 0.8, "#c2557a")
	chimney(K, 20, 30, 12, 8)
	back(K, 64, 26, { 16.4 }, GREEN)
end

-- Guest house: long balconies, blue awnings, blade sign, hipped roof with two chimneys.
function M.OT_64_3(K)
	K:size(64, 54, 51)
	K.tints = TINTS
	H.slab(K, 64, 54, PAVE)
	body(K, -32, 32, 0.4, 39, -24, 26)
	plinth(K, -32, 32, 24, 3)
	band(K, -32, 32, 37.6, 24, 1.4, 1)
	H.door(K, 0, 0.4, 8, 10.6, 24, { arch = true, double = true, glass = true, leaf = NAVY, frame = STONE, t = 1.4, out = 1.2 })
	for _, u in { -23, -11.6, 11.6, 23 } do
		H.win(K, u, 3.6, 7, 6.6, 24, { frame = CREAM, mv = 1, mh = 1, t = 0.7 })
		H.awning(K, u, 9, 9, 24, { c1 = BLUE, c2 = CREAM, n = 5, d = 2.8, h = 2.2, v = 0.9 })
	end
	for i = -2, 2 do
		local u = i * 12.4
		win(K, u, 14.6, 4.8, 7.6, 24, BLUE, { sill = false, sw = 2 })
		if abs(i) == 2 or i == 0 then
			win(K, u, 27.6, 4.8, 7.6, 24, BLUE, { sill = false, sw = 2 })
			H.balcony(K, u, 27, 11, 24, { d = 2.6, style = "bars", rail = IRON, floor = CREAM, n = 5 })
		else
			win(K, u, 28.4, 4.8, 6, 24, BLUE, { sw = 2 })
		end
	end
	H.balcony(K, 0, 13.8, 62, 24, { d = 3, rail = CREAM, cap = "#e6d6b4", floor = CREAM, h = 2.4 })
	flowers(K, -18, 15, 14, 25.6, { n = 5 })
	flowers(K, 18, 15, 14, 25.6, { n = 5 })
	H.blade(K, "P\nE\nN\nS\nI\nO\nN\nE", 6.2, 17.4, 2.6, 17, 24, { board = NAVY, rim = "#ffd76a", gap = 0.2, th = 1 })
	roofHip(K, -32, 32, -24, 26, 39, 11, { ribs = 6 })
	chimney(K, -16, 44, 9, 7)
	chimney(K, 18, 44, 9, 7)
	back(K, 64, 26, { 16.4, 29.4 }, BLUE, { n = 4 })
end

-- Two gables around a gate court with a terrace: fish shop on one side, ice cream on the other.
function M.OT_72_2(K)
	K:size(72, 54, 39)
	K.tints = TINTS
	H.slab(K, 72, 54, PAVE)
	body(K, -36, -10, 0.4, 26, -25, 26)
	body(K, 10, 36, 0.4, 26, -25, 26, { c = "#f6e8dc" })
	body(K, -10, 10, 0.4, 26, -8, 26, { skip = "tlr" })
	roofZ(K, -36, -10, -25, 26, 26, 11.6, { of = 2.2, ox = 0 })
	roofZ(K, 10, 36, -25, 26, 26, 11.6, { of = 2.2, wall = "#f6e8dc" })
	roofX(K, -10, 10, -8, 26, 26, 8, { gl = false, gr = false, of = 2 })
	-- gate and terrace
	on(K, "paint", "#ffffff")
	H.arcade(K, -10, 10, 0.4, 13, 22, 1.6, { { 0, 12, 11, 5 } }, { n = 8 })
	on(K, "trim", STONE)
	frame(K, arch(0, 0.4, 12, 11, 8, 5), 1.2, 22, 0.8, { open = true })
	on(K, "trim", "#c98a5e")
	qT(K, -10, 10, -22, -8, 13)
	K:color(CREAM)
	qB(K, -10, 10, -22, -8, 12.6)
	H.balcony(K, 0, 13.4, 20, 21.4, { d = 1.2, rail = CREAM, cap = "#e6d6b4", floor = CREAM, h = 2.8 })
	H.door(K, 0, 0.4, 7, 9, 8, { arch = true, double = true, leaf = RED, frame = STONE })
	H.door(K, -4.6, 13, 4.8, 8.4, 8, { leaf = RED, frame = CREAM, glass = true })
	win(K, 4.4, 16, 4.6, 5, 8, nil)
	parasol(K, 3.4, 13, -14.4, "#e86a5a", { r = 4, h = 8 })
	-- shops
	plinth(K, -36, -10, 25)
	plinth(K, 10, 36, 25)
	H.shop(K, -23, 0.4, 21, 9.4, 25, { n = 4, door = { [4] = true }, frame = NAVY, kick = "#3f86b8", leaf = "#3f86b8", goods = { "#c9d6dc", "#f0a27a", "#a8c4d0" } })
	H.awning(K, -23, 9.4, 24, 25, { c1 = BLUE, c2 = CREAM, n = 8, d = 3.6, h = 2.6 })
	H.board(K, "PESCHERIA", -23, 14.4, 18, 2.8, 25, { board = NAVY, rim = CREAM, ink = "#e8f4ff", glow = true, out = 0.6 })
	H.shop(K, 23, 0.4, 21, 9.4, 25, { n = 4, door = { [1] = true }, frame = "#8c3a52", kick = "#e58aa0", leaf = "#e58aa0", goods = { "#f5b8c8", "#f6e7b0", "#b9dcc0", "#c98a5e" } })
	H.awning(K, 23, 9.4, 24, 25, { c1 = "#e06a88", c2 = CREAM, n = 8, d = 3.6, h = 2.6 })
	H.board(K, "GELATERIA", 23, 14.4, 18, 2.8, 25, { board = "#8c3a52", rim = CREAM, ink = "#fff0f4", glow = true, out = 0.6 })
	for _, u in { -29, -17, 17, 29 } do
		win(K, u, 19, 4.8, 5.4, 25, RED)
	end
	for _, u in { -23, 23 } do
		win(K, u, 28, 3.2, 4.6, 25, nil, { arch = true, n = 5 })
	end
	for _, x in { -11.6, 11.6 } do
		pot(K, x, -26, 0.8, if x < 0 then "#c2557a" else nil)
	end
	chimney(K, -28, 32, 8, 7)
	chimney(K, 28, 32, 8, 7)
	back(K, 72, 26, { 16.4 }, RED)
end

-- Palazzo: stone ground floor, tall arched windows, bracketed cornice, hipped roof with a lantern room.
function M.OT_72_3(K)
	K:size(72, 54, 53)
	K.tints = TINTS
	H.slab(K, 72, 54, PAVE)
	on(K, "trim", "#dccbaa")
	bx(K, -36, 36, 0.4, 13, -24.8, -22, { skip = "klr" })
	body(K, -36, 36, 0.4, 39, -24, 26)
	on(K, "trim", shade("#dccbaa", -0.16))
	for _, y in { 3.4, 6.6, 9.8 } do
		for _, s in { { -36, -7.6 }, { 7.6, 36 } } do
			qF(K, s[1], s[2], y, y + 0.35, -25)
		end
	end
	band(K, -36, 36, 13, 24, 1.2, 1.5)
	H.door(K, 0, 0.4, 9, 11.6, 24.8, { arch = true, double = true, leaf = GREEN, frame = CREAM, t = 1.6, out = 1.6 })
	for _, m in { -1, 1 } do
		for _, d in { 14, 23, 32 } do
			H.win(K, m * d, 3.6, 4.4, 6.6, 24.8, { frame = CREAM, arch = true, n = 5, mv = 1, mh = 1, t = 0.8 })
		end
		for _, x in { 34.8, 6.6 } do
			on(K, "trim", CREAM)
			bx(K, m * x - 1.2, m * x + 1.2, 14.2, 36, -24.7, -24, { skip = "kt" })
		end
	end
	for i = -3, 3 do
		local u = if i == 0 then 0 else (abs(i) * 9.2 + 1.8) * (if i < 0 then -1 else 1)
		H.win(K, u, 16.4, 4.8, 9.4, 24, { frame = CREAM, arch = true, n = 5, mv = 1, mh = 1, t = 0.9, out = 0.8, sill = CREAM })
		if i ~= 0 then
			H.win(K, u, 29.8, 4.4, 4.4, 24, { frame = CREAM, mv = 1, t = 0.7, sill = CREAM })
		end
	end
	H.balcony(K, 0, 14.6, 15, 24, { d = 3.6, rail = CREAM, cap = "#e6d6b4", floor = CREAM, h = 2.8 })
	-- crest
	on(K, "trim", GOLD)
	pane(K, { { 2.8, 30 }, { 0, 28 }, { -2.8, 30 }, { -2.8, 34.6 }, { 2.8, 34.6 } }, -24.4)
	K:color(BLUE)
	pane(K, { { 2.1, 30.4 }, { 0, 28.9 }, { -2.1, 30.4 }, { -2.1, 34 }, { 2.1, 34 } }, -24.65)
	H.cornice(K, 72, 36, 24, { { 1.2, 0.9, CREAM }, { 1.4, 1.9, CREAM }, { 0.6, 2.4, "#e6d6b4" } }, { n = 11, color = CREAM, bh = 1.4 })
	roofHip(K, -36, 36, -24, 26, 39.4, 8, { of = 2.4, ribs = 6, inset = 27 })
	body(K, -9, 9, 42, 49, -8, 10)
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			local at = ({ f = 8, k = 10, l = 9, r = 9 })[s]
			local c = ({ f = 0, k = 0, l = -1, r = 1 })[s]
			H.win(K, c, 44.8, 12, 3.2, at, { flat = true, frame = CREAM, t = 0.5, mv = 3, bw = 0.8 })
		end)
	end
	roofHip(K, -9, 9, -8, 10, 49, 4.4, { ox = 1.4, of = 1.4, ob = 1.4, ribs = 0 })
	K:sign("MUSEO DEL MARE", 0, 27, -24.4, 10.4, 1.6, "f", { ink = "#8a4632" })
	back(K, 72, 26, { 16.4, 29.4 }, GREEN, { n = 4 })
end

-- Four storeys with a round corner tower under a cone roof and a top-floor terrace.
function M.OT_56_4(K)
	K:size(56, 54, 66)
	K.tints = TINTS
	H.slab(K, 56, 54, PAVE)
	body(K, -28, 28, 0.4, 39, -21, 26, { skip = "", top = "#c98a5e" })
	body(K, -28, 28, 39, 52, -11, 26)
	roofX(K, -28, 28, -11, 26, 52, 9.6, { of = 2.4 })
	-- tower
	local tx, tz, R, S = 18.6, -17, 8.8, 10
	on(K, "trim", STONE)
	K:cyl(tx, 0.4, tz, R + 0.5, 3, S, {})
	on(K, "paint", "#ffffff")
	K:cyl(tx, 3.4, tz, R, 48.6, S, { noTop = true })
	on(K, "trim", CREAM)
	for _, y in { 13, 26, 39 } do
		K:cyl(tx, y, tz, R + 0.5, 0.9, S, { bottom = true })
	end
	K:cyl(tx, 51.4, tz, R + 0.6, 1.2, S, { bottom = true })
	on(K, "trim", TILE)
	K:cyl(tx, 52.6, tz, R + 0.4, 11.4, S, { r2 = 0.2, bottom = true })
	on(K, "trim", GOLD)
	K:blob(tx, 64.4, tz, 0.8, 0.8, 0.8, 2, 0)
	for f = 0, 3 do
		for _, a in { -36, 0, 36 } do
			if a ~= 0 or f % 2 == 1 then
				move(K, tx, 0, tz, a, function()
					H.win(K, 0, 4.6 + f * 13, 3.2, 6, R * cos(pi / S), { frame = CREAM, arch = true, n = 4, t = 0.6, mh = 1 })
				end)
			end
		end
	end
	-- street front
	plinth(K, -28, 11, 21)
	band(K, -28, 11, 13, 21)
	band(K, -28, 11, 26, 21)
	H.door(K, 2, 0.4, 6.4, 10.4, 21, { arch = true, double = true, leaf = TEAL, frame = STONE, t = 1.2, out = 1 })
	H.shop(K, -15, 0.4, 21, 9.4, 21, { n = 4, door = { [3] = true }, frame = "#1f4f52", kick = TEAL, leaf = GOLD, goods = { "#e4572e", "#f2c14e", "#7fb685", "#f4f0e8" } })
	H.awning(K, -15, 9.6, 23.4, 21, { c1 = TEAL, c2 = CREAM, n = 8, d = 4.4, h = 2.6 })
	H.board(K, "BOTTEGA", -15, 13.6, 13, 2.4, 21, { board = "#1f4f52", ink = "#ffe9b8", glow = true, out = 0.9 })
	for _, u in { -21.6, -9.6, 2.4 } do
		win(K, u, if u < 0 then 18 else 16.6, 4.8, if u < 0 then 6 else 7, 21, TEAL)
		win(K, u, 28.4, 4.8, 7, 21, TEAL, { sill = false })
	end
	H.balcony(K, -15.6, 27, 23, 21, { d = 3, style = "bars", rail = IRON, floor = CREAM, n = 7 })
	flowers(K, -15.6, 27.2, 9, 22.4)
	-- terrace on the third floor
	on(K, "paint", "#ffffff")
	bx(K, -28, 10.4, 39, 41.6, -21, -20, {})
	side(K, "l", function()
		bx(K, 11, 20, 39, 41.6, -28, -27, {})
	end)
	on(K, "trim", RIDGE)
	bx(K, -28, 10.4, 41.6, 42.3, -21.4, -19.6, { bottom = true })
	for _, u in { -20, -8, 4 } do
		win(K, u, 41, 4.8, 7.6, 11, TEAL, { sill = false })
	end
	H.awning(K, -14, 49, 20, 11, { c1 = TEAL, c2 = CREAM, n = 7, d = 5, h = 1.6 })
	pot(K, -26, -25, 0.8)
	chimney(K, -14, 57, 10, 7)
	back(K, 56, 26, { 16.4, 29.4, 42.4 }, TEAL, { n = 3 })
end

-- A dome in rings: r = radius, h = height, n sides; turned so that a flat side faces the street.
local function dome(K, x, y, z, r, h, n, c, o)
	o = o or {}
	local rows = o.rows or 4
	on(K, "trim", c)
	for i = 0, rows - 1 do
		local a, b = i / rows * pi / 2, (i + 1) / rows * pi / 2
		local r0, r1 = cos(a) * r, max(cos(b) * r, if i == rows - 1 then 0 else 0.1)
		K:color(shade(c, i * 0.05))
		K:cyl(x, y + sin(a) * h, z, r0, (sin(b) - sin(a)) * h, n, { r2 = r1, noTop = true })
	end
end
-- Cheap window for high walls: a cream plate with the glass on it. o: loop, n, mv
local function plate(K, u, y, w, h, at, o)
	o = o or {}
	local loop = o.loop or (o.arch and arch(u, y, w, h, o.n or 4) or rect(u, y, w, h))
	on(K, "trim", o.frame or CREAM)
	pane(K, wide(loop, o.t or 1.1), -at - 0.35)
	if o.mv then
		qF(K, u - 0.22, u + 0.22, y, y + h - 0.2, -at - 0.8)
	end
	on(K, "lit", o.lit or glow(K))
	pane(K, loop, -at - 0.6)
end
local function shade0(K, x, y, z, c, r)
	on(K, "trim", CREAM)
	K:cyl(x, y, z, 0.25, 8, 3, { noTop = true })
	K:color(c)
	K:cyl(x, y + 7.4, z, r, 2, 8, { r2 = 0, bottom = true })
end
local function palm(K, x, y, z, h, seed)
	on(K, "trim", "#a47a4e")
	K:cyl(x, y, z, 1.1, h, 5, { r2 = 0.65, noTop = true })
	for i = 0, 5 do
		local a = i / 6 * 2 * pi + seed
		local d, s = V(cos(a), 0, sin(a)), V(-sin(a), 0, cos(a))
		local c = V(x, y + h, z)
		local m, t = c + d * 4.2 + V(0, 1.2, 0), c + d * 8 - V(0, 2 + (i % 2) * 0.8, 0)
		K:color(if i % 2 == 0 then "#4f9146" else "#5fa550")
		K:quad(c - s * 0.4, c + s * 0.4, m + s * 1.3, m - s * 1.3)
		K:tri(m - s * 1.3, m + s * 1.3, t)
		K:quad(c + s * 0.4, c - s * 0.4, m - s * 1.3, m + s * 1.3)
		K:tri(m + s * 1.3, m - s * 1.3, t)
	end
end
-- A column of windows on one flat strip, used for the long back and side walls.
local function column(K, u, at, ys, w, h, c)
	on(K, "trim", c or CREAM)
	bx(K, u - w / 2 - 0.8, u + w / 2 + 0.8, ys[1] - 1, ys[#ys] + h + 1, -at - 0.5, -at, { skip = "k" })
	qF(K, u - 0.25, u + 0.25, ys[1], ys[#ys] + h, -at - 0.95)
	for _, y in ys do
		on(K, "lit", glow(K))
		qF(K, u - w / 2, u + w / 2, y, y + h, -at - 0.75)
	end
end
-- Small stone balcony: front and side panels around a floor.
local function box3(K, u, y, w, at, d, h)
	local a, b, z = u - w / 2, u + w / 2, -at - d
	on(K, "trim", CREAM)
	bx(K, a, b, y - 0.8, y + h, z, -at, { skip = "kt", bottom = true })
	qT(K, a, b, z, -at, y, "#d8c7a6")
	qF(K, b, a, y, y + h, z + 0.5)
	K:quad(V(a + 0.02, y, -at), V(a + 0.02, y, z), V(a + 0.02, y + h, z), V(a + 0.02, y + h, -at))
	K:quad(V(b - 0.02, y, z), V(b - 0.02, y, -at), V(b - 0.02, y + h, -at), V(b - 0.02, y + h, z))
	qT(K, a, b, z, z + 0.5, y + h, "#ead3a4")
end

local function flag2(K, x, y, h)
	on(K, "trim", CREAM)
	K:cyl(x, y, -6, 0.35, h, 6, { noTop = true })
	on(K, "trim", GOLD)
	K:cyl(x, y + h, -6, 0.7, 0.9, 6, { r2 = 0.2, bottom = true })
	local y1 = y + h - 0.6
	for i, c in { BLUE, CREAM } do
		local a, b = y1 - 2.4 * i, y1 - 2.4 * (i - 1)
		K:quad(V(x + 0.3, a, -6), V(x + 8, a - 0.4, -5), V(x + 8, b - 0.4, -5), V(x + 0.3, b, -6), c)
		K:quad(V(x + 8, a - 0.4, -5), V(x + 0.3, a, -6), V(x + 0.3, b, -6), V(x + 8, b - 0.4, -5), c)
	end
end
local function tree2(K, x, z, s)
	on(K, "trim", "#6b4a34")
	K:cyl(x, 0.4, z, 0.7 * s, 5 * s, 5, { noTop = true })
	K:color("#6f9a48")
	K:blob(x, 8.2 * s, z, 4.2 * s, 4 * s, 4.2 * s, floor(z) % 20 + 4)
end
-- Square bell tower centred on (x, z): r = half width, walls from y to y + h, belfry on top with a tiled cap.
local function bell(K, x, z, r, y, h, o)
	on(K, "trim", STONE)
	bx(K, x - r - 0.8, x + r + 0.8, y, y + 5, z - r - 0.8, z + r + 0.8, {})
	on(K, "paint", "#ffffff")
	local top = y + h - 15
	bx(K, x - r, x + r, y + 5, top, z - r, z + r, { skip = "" , top = "#c98a5e" })
	on(K, "trim", CREAM)
	local ys = {}
	for i = 1, 2 do
		table.insert(ys, y + 5 + (top - y - 5) * i / 2.0 - (if i == 2 then 1.4 else 0.6))
	end
	bx(K, x - r - 0.8, x + r + 0.8, ys[1], ys[1] + 1.2, z - r - 0.8, z + r + 0.8, { bottom = true })
	bx(K, x - r - 1.4, x + r + 1.4, ys[2], ys[2] + 2, z - r - 1.4, z + r + 1.4, { bottom = true })
	for _, s in { "f", "k", "l", "r" } do
		move(K, x, 0, z, YAW[s], function()
			on(K, "trim", CREAM)
			for _, m in { -1, 1 } do
				bx(K, m * (r - 1.1) - 1.1, m * (r - 1.1) + 1.1, y + 5, ys[2], -r - 0.5, -r, { skip = "kt" })
			end
			if o.door and s == "f" then
				H.door(K, 0, y, 5.4, 9.6, r + 0.8, { arch = true, leaf = "#6b3a24", frame = CREAM, t = 1 })
			end
			H.win(K, 0, y + 16, 2.8, 8, r, { arch = true, n = 4, frame = STONE, t = 0.7, mh = 1 })
			if o.clock then
				on(K, "trim", GOLD)
				frame(K, round(0, top - 9.4, 4, 12), 0.8, r, 0.7)
				on(K, "night", "#fff3d0")
				pane(K, wide(round(0, top - 9.4, 4, 12), 0.3), -r - 0.2)
				on(K, "trim", "#2a2e35")
				qF(K, -0.25, 0.25, top - 9.6, top - 6.3, -r - 0.5)
				qF(K, -2.3, 0.2, top - 9.7, top - 9.2, -r - 0.5)
			else
				H.win(K, 0, top - 14, 3.6, 8.6, r, { arch = true, n = 4, frame = STONE, t = 0.7, mh = 1 })
			end
			-- belfry: open arch between corner piers
			on(K, "paint", "#ffffff")
			H.arcade(K, -r + 0.6, r - 0.6, top + 0.6, y + h, r - 0.6, 2, { { 0, r * 1.05, 11.6 } }, { n = 6, back = true })
			on(K, "trim", CREAM)
			bx(K, -r * 0.52, r * 0.52, top + 3, top + 3.6, -r + 1.2, -r + 2, { skip = "lr", bottom = true })
			for i = -1, 1 do
				bx(K, i * 2.4 - 0.3, i * 2.4 + 0.3, top + 0.6, top + 3, -r + 1.3, -r + 1.9, { skip = "t" })
			end
		end)
	end
	local t = y + h
	on(K, "trim", CREAM)
	bx(K, x - r - 1.2, x + r + 1.2, t, t + 1.8, z - r - 1.2, z + r + 1.2, { bottom = true })
	-- bell
	on(K, "trim", GOLD)
	K:cyl(x, t - 8.4, z, 2.6, 1.2, 8, { r2 = 2, bottom = true, noTop = true })
	K:cyl(x, t - 7.2, z, 2, 3, 8, { r2 = 1.2 })
	K:cyl(x, t - 4.2, z, 0.35, 4.2, 4, { noTop = true })
	-- cap: eight-sided drum and a steep tiled roof
	on(K, "paint", "#ffffff")
	K:cyl(x, t + 1.8, z, r * 0.92, 3.2, 8, { noTop = true })
	on(K, "trim", CREAM)
	K:cyl(x, t + 5, z, r * 1.02, 0.9, 8, { bottom = true })
	on(K, "trim", TILE)
	K:cyl(x, t + 5.9, z, r * 0.98, 4, 8, { r2 = r * 0.6, noTop = true })
	K:color(shade(TILE, 0.06))
	K:cyl(x, t + 9.9, z, r * 0.6, 7.6, 8, { r2 = 0.25 })
	on(K, "trim", GOLD)
	K:blob(x, t + 18, z, 0.8, 0.8, 0.8, 2, 0)
	bx(K, x - 0.25, x + 0.25, t + 18.4, t + 22, z - 0.25, z + 0.25, {})
	bx(K, x - 1.2, x + 1.2, t + 20.2, t + 20.7, z - 0.25, z + 0.25, { bottom = true })
end

-- Grand seaside hotel: arcades, twin domed towers, balconies, blue awnings, front garden with palms.
function M.OT_Hotel(K)
	K:size(280, 150, 90)
	K.tints = { "#f7f2e8", "#f6e4c6", "#f5d5c4", "#dfeaee" }
	local DOME, SAND = "#2f74ad", "#ead3a4"
	H.slab(K, 280, 150, PAVE)
	for _, m in { -1, 1 } do
		local function mx(a, b)
			return min(m * a, m * b), max(m * a, m * b)
		end
		-- main wing above the arcade
		local x0, x1 = mx(34, 107)
		body(K, x0, x1, 0.4, 60, 8, 62, { skip = "tlr" })
		local bays = {}
		for i = 0, 5 do
			table.insert(bays, { m * (40.5 + i * 12.1), 8.6, 12.6 })
		end
		if m < 0 then
			for i = 1, 3 do
				bays[i], bays[7 - i] = bays[7 - i], bays[i]
			end
		end
		on(K, "paint", "#ffffff")
		H.arcade(K, x0, x1, 0.4, 16, 4, 2, bays, { n = 5 })
		on(K, "trim", CREAM)
		qB(K, x0, x1, -2, 8, 15)
		qT(K, x0, x1, -4, 8, 16.2, "#d08a5c")
		K:color(SAND)
		bx(K, x0, x1, 15.6, 17, -4.8, -4, { skip = "klr", bottom = true })
		K:color(CREAM)
		bx(K, x0, x1, 17, 19.4, -4.4, -3.6, { skip = "lr" })
		K:color(SAND)
		bx(K, x0, x1, 19.4, 20, -4.8, -3.2, { skip = "lr", bottom = true })
		for i, b in bays do
			local u = b[1]
			plate(K, u, 0.6, 5.4, 10.2, -8, { arch = true, n = 5, mv = 1, frame = SAND, lit = "#ffe0a4" })
			on(K, "trim", SAND)
			if i > 1 then
				local px = u - 6.05
				bx(K, px - 1, px + 1, 17, 20.8, -4.9, -3.1, {})
			end
			-- upper floors
			H.win(K, u, 18, 5, 8, -8, { frame = SAND, mv = 1, t = 0.8, flat = true })
			H.win(K, u, 31, 5, 7.6, -8, { frame = SAND, mv = 1, t = 0.8, flat = true })
			plate(K, u, 45, 5, 8.4, -8, { frame = SAND, mv = 1, arch = true, n = 5 })
			if i % 2 == (if m > 0 then 0 else 1) then
				box3(K, u, 30.4, 8.4, -8, 3, 2.6)
				H.awning(K, u, 25.2, 7.6, -8, { c1 = BLUE, c2 = CREAM, n = 3, d = 3, h = 2, v = 0.8 })
			else
				box3(K, u, 44.4, 8.4, -8, 3, 2.6)
				H.awning(K, u, 38.2, 7.6, -8, { c1 = BLUE, c2 = CREAM, n = 3, d = 3, h = 2, v = 0.8 })
			end
		end
		on(K, "trim", SAND)
		bx(K, x0, x1, 28, 28.9, 7.3, 8, { skip = "klr", bottom = true })
		bx(K, x0, x1, 57.4, 59.4, 6.6, 8, { skip = "klr", bottom = true })
		roofX(K, x0, x1, 8, 62, 59.4, 11, { of = 3, ob = 2.4, ribs = 14, gl = false, gr = false })
		chimney(K, m * 70, 65, 44, 10, { w = 5 })
		-- end wing behind the tower
		local e0, e1 = mx(107, 134)
		body(K, e0, e1, 0.4, 48, 16, 62, { skip = "tf" })
		H.flat(K, e0, e1, 16, 62, 48, { ph = 3, roof = "#d08a5c", cope = SAND })
		shade0(K, m * 120, 48, 40, BLUE, 6)
		side(K, if m < 0 then "l" else "r", function()
			for i = 0, 2 do
				column(K, m * (26 + i * 13), 134, { 4, 18, 30, 40 }, 5, 6.4)
			end
		end)
		-- tower
		local tx, tz, th = m * 121, 1, 15
		on(K, "trim", STONE)
		bx(K, tx - th - 0.8, tx + th + 0.8, 0.4, 4, tz - th - 0.8, tz + th, {})
		body(K, tx - th, tx + th, 4, 66, tz - th, tz + th)
		on(K, "trim", SAND)
		for _, y in { 16, 48, 64 } do
			local e = if y == 64 then 1.6 else 0.7
			bx(K, tx - th - e, tx + th + e, y, y + (if y == 64 then 2.4 else 1.2), tz - th - e, tz + th + e, { bottom = true })
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				if not (sz == 1) then
					bx(K, tx + sx * (th - 1.6) - 2, tx + sx * (th - 1.6) + 2, 4, 64, tz + sz * th - 0.5, tz + sz * th + 3, { skip = "kt" })
				end
			end
		end
		for _, s in { "f", "l", "r", "k" } do
			move(K, tx, 0, tz, YAW[s], function()
				local inner = (s == "l" and m > 0) or (s == "r" and m < 0)
				if s == "f" then
					H.win(K, 0, 4.4, 9, 9.4, th, { frame = CREAM, arch = true, n = 6, mv = 2, t = 1.2, out = 1 })
				end
				if s ~= "k" then
					for _, d in if s == "f" or not inner then { -5, 5 } else {} do
						plate(K, d, 20.4, 4.6, 9, th, { frame = SAND, arch = true, mv = 1 })
						plate(K, d, 35, 4.6, 9, th, { frame = SAND, arch = true, mv = 1 })
					end
					if s == "f" then
						box3(K, 0, 34, 18, th, 3, 2.8)
					end
				end
				for _, d in if s == "k" then { -5, 5 } else { -7, 0, 7 } do
					plate(K, d, 51.6, 4, 9.6, th, { frame = SAND, arch = true, mv = 1 })
				end
			end)
		end
		on(K, "paint", "#ffffff")
		K:cyl(tx, 66.4, tz, 13, 5, 12, { noTop = true })
		on(K, "trim", SAND)
		K:cyl(tx, 71.4, tz, 14, 1.4, 12, { bottom = true })
		dome(K, tx, 72.8, tz, 13, 12, 12, DOME, { rows = 3 })
		on(K, "trim", CREAM)
		K:cyl(tx, 83.6, tz, 2.6, 4, 6, { noTop = true })
		on(K, "trim", DOME)
		K:cyl(tx, 87.6, tz, 3.2, 2.6, 6, { r2 = 0.3, bottom = true })
		on(K, "trim", GOLD)
		K:blob(tx, 91, tz, 0.9, 0.9, 0.9, 2, 0)
		-- front garden
		local g0, g1 = mx(22, 128)
		on(K, "trim", CREAM)
		bx(K, g0, g1, 0.4, 1.6, -64, -30, { top = "#7fa35a" })
		on(K, "trim", "#5d8a3f")
		local h0, h1 = mx(26, 124)
		bx(K, h0, h1, 1.6, 4.2, -62, -59.4, { taper = { 0.99, 0.7 } })
		for i, p in { { 36, -45 }, { 76, -51 }, { 116, -45 } } do
			palm(K, m * p[1], 1.6, p[2], 17 + (i % 2) * 3, i + m)
		end
		for i, p in { { 54, -44 }, { 78, -38 }, { 98, -46 } } do
			on(K, "trim", BLOOM[i])
			K:cyl(m * p[1], 1.6, p[2], 4.4, 1.2, 7, { r2 = 3.4 })
			local px = m * (24 + i * 24)
			shade0(K, px, 0.4, -19, if i % 2 == 1 then BLUE else CREAM, 5)
			on(K, "trim", CREAM)
			K:cyl(px, 2.6, -19, 1.8, 0.5, 6, {})
		end
		-- lamps at the garden path
		for _, z in { -62, -34 } do
			on(K, "trim", IRON)
			K:cyl(m * 18, 0.4, z, 0.5, 9, 4, { r2 = 0.35, noTop = true })
			on(K, "night", "#fff0c8")
			K:cyl(m * 18, 9.2, z, 1, 2.2, 6, { r2 = 1.3, bottom = true })
		end
	end
	-- centre
	body(K, -34, 34, 0.4, 68, -8, 62)
	H.flat(K, -34, 34, -8, 62, 68, { ph = 3, t = 1.4, roof = "#d08a5c", cope = SAND, ox = 1.4, oz = 1.4 })
	on(K, "trim", SAND)
	bx(K, -35.6, 35.6, 65, 67.4, -9.8, -8, { skip = "k", bottom = true })
	for _, x in { -32, -11.6, 11.6, 32 } do
		bx(K, x - 1.6, x + 1.6, 17, 65, -9, -8, { skip = "kt" })
	end
	for _, u in { -21.8, 0, 21.8 } do
		H.win(K, u, 20, 8.6, 15, 8, { frame = SAND, arch = true, n = 6, mv = 2, mh = 2, t = 1.1, out = 0.9 })
		for _, d in { -4, 4 } do
			H.win(K, u + d, 41, 4.6, 7, 8, { frame = SAND, mv = 1, t = 0.8, flat = true })
			H.win(K, u + d, 54, 4.6, 7, 8, { frame = SAND, mv = 1, t = 0.8, flat = true })
		end
		box3(K, u, 40, 16, 8, 3, 2.6)
		H.awning(K, u, 48, 15, 8, { c1 = BLUE, c2 = CREAM, n = 7, d = 3.4, h = 2.4, v = 0.9 })
	end
	-- porch with three arches and steps
	on(K, "paint", "#ffffff")
	H.arcade(K, -28, 28, 2, 17, 20, 2, { { -17.6, 12, 13 }, { 0, 14, 13.6 }, { 17.6, 12, 13 } }, { n = 6 })
	side(K, "l", function()
		H.arcade(K, 8, 20, 2, 17, 28, 2, { { 14, 7, 11.6 } }, { n = 6 })
	end)
	side(K, "r", function()
		H.arcade(K, -20, -8, 2, 17, 28, 2, { { -14, 7, 11.6 } }, { n = 6 })
	end)
	on(K, "trim", CREAM)
	qB(K, -28, 28, -20, -8, 15.6)
	qT(K, -28, 28, -20, -8, 17.2, "#d08a5c")
	K:color(SAND)
	bx(K, -28.8, 28.8, 16.4, 17.6, -20.8, -8, { skip = "kt", bottom = true })
	K:color(CREAM)
	tube(K, -28.6, 28.6, -20.6, -8, 17.6, 20.4, 0.7)
	K:color("#d9c9a8")
	bx(K, -28.4, 28.4, 0.4, 2, -20.4, -8, {})
	for i = 1, 2 do
		bx(K, -24, 24, 0.4, 2 - i * 0.55, -20.4 - i * 1.8, -18.6 - i * 1.8, { skip = "k" })
	end
	H.door(K, 0, 2, 10, 11.6, 8, { arch = true, double = true, glass = true, leaf = NAVY, frame = GOLD, t = 1, out = 1 })
	for _, u in { -17.6, 17.6 } do
		H.win(K, u, 4, 7, 9, 8, { frame = CREAM, arch = true, n = 5, mv = 1, t = 0.8 })
	end
	on(K, "trim", BLUE)
	K:prism({ { -7, -20 }, { -7, -27 }, { 7, -27 }, { 7, -20 } }, 12.4, 14.2, { bottom = true, top = NAVY })
	on(K, "trim", GOLD)
	bx(K, -7.3, 7.3, 12, 12.6, -27.3, -20, { skip = "k", bottom = true })
	for _, x in { -6.4, 6.4 } do
		K:cyl(x, 0.4, -26.2, 0.35, 11.8, 6, { noTop = true })
	end
	-- attic with the name and a rising sun
	on(K, "trim", CREAM)
	bx(K, -30, 30, 71, 80.4, -8.6, -5, {})
	K:color(SAND)
	bx(K, -31, 31, 80.4, 81.8, -9.4, -4.4, { bottom = true })
	on(K, "trim", CREAM)
	extr(K, arch(0, 81.8, 24, 9, 8, 9), -8, -5.6)
	on(K, "neon", "#ffc83d")
	pane(K, arch(0, 82.2, 9, 4.6, 8, 4.5), -8.4)
	for i = 1, 5 do
		local a = math.rad(i * 30)
		local c, s = cos(a), sin(a)
		local function p(r, w)
			return { c * r - s * w, 82.2 + s * r + c * w }
		end
		pane(K, { p(5.4, -0.7), p(5.4, 0.7), p(7.9, 0) }, -8.4)
	end
	K:sign("HOTEL MARISOL", 0, 75.8, -8.8, 56, 8, "f", { ink = "#1f5f9a", glow = true })
	flag2(K, -30, 71.5, 20)
	flag2(K, 30, 71.5, 20)
	-- back
	side(K, "k", function()
		for i = -9, 9 do
			local u = i * 13.4
			local c = abs(u) < 34
			local e = abs(u) > 107
			if abs(i) ~= 8 or true then
				column(K, u, 62, if c then { 5, 20, 32, 44, 56 } elseif e then { 5, 20, 32, 40 } else { 5, 20, 32, 44 }, 5, 6.4)
			end
		end
		on(K, "trim", SAND)
		bx(K, -134, 134, 15, 16.2, -62.9, -62, { skip = "k", bottom = true })
	end)
	H.ac(K, -14, 68, 30, 1.8)
	H.ac(K, 14, 68, 30, 1.8)
	H.hut(K, 0, 68, 46, 18, 12, 9, { wall = "#f0f0f0", roof = RIDGE, yaw = 0 })
end

-- Harbour church: curved baroque front, bell tower at its side, tiled dome over the crossing.
function M.OT_Church(K)
	K:size(60, 90, 95)
	K.tints = { "#f2d79c", "#efc6ae", "#f6ecd6", "#e3eaea" }
	H.slab(K, 60, 90, PAVE)
	on(K, "trim", STONE)
	bx(K, -27, 13, 0.4, 2.4, -34.6, 41, {})
	body(K, -20, 6, 2.4, 34, -32, 32)
	body(K, -26, 12, 2.4, 20, -28, 40, { c = "#f4f4f4", skip = "t" })
	roofZ(K, -20, 6, -31, 32, 34, 9, { ox = 1.2, of = 0, ob = 1.2, ribs = 7 })
	-- aisle roofs
	tiles(K, V(-27.4, 19.6, -28.4), V(-27.4, 19.6, 33), V(-20, 25, 33), V(-20, 25, -28.4), { ribs = 9 })
	tiles(K, V(13.4, 19.6, 33), V(13.4, 19.6, -28.4), V(6, 25, -28.4), V(6, 25, 33), { ribs = 9 })
	-- choir
	roofHip(K, -26, 12, 32, 40, 20, 5, { ox = 0.8, of = 0, ob = 1, ribs = 0 })
	-- facade
	local c = -7
	on(K, "paint", "#ffffff")
	extr(K, { { c + 15.4, 2.4 }, { c - 15.4, 2.4 }, { c - 15.4, 32 }, { c - 13, 38 }, { c - 9, 41 }, { c - 6, 47 }, { c, 50 }, { c + 6, 47 }, { c + 9, 41 }, { c + 13, 38 }, { c + 15.4, 32 } }, -35, -31.4)
	on(K, "trim", CREAM)
	frame(K, { { c + 14.6, 32 }, { c - 14.6, 32 }, { c - 12.4, 37.4 }, { c - 8.4, 40.4 }, { c - 5.6, 46.2 }, { c, 49 }, { c + 5.6, 46.2 }, { c + 8.4, 40.4 }, { c + 12.4, 37.4 } }, 1.4, 34.8, 1, { open = true })
	for _, d in { -13.8, -8, 8, 13.8 } do
		bx(K, c + d - 1.1, c + d + 1.1, 2.4, 30, -35.9, -35, { skip = "kt" })
	end
	bx(K, c - 16.2, c + 16.2, 30, 31.4, -36.4, -35, { skip = "k", bottom = true })
	bx(K, c - 16.6, c + 16.6, 31.4, 32.4, -36.9, -31.4, { bottom = true })
	H.stoop(K, c, 14, 2.4, 35, { d = 6, land = 3, color = "#d9c9a8" })
	H.door(K, c, 2.4, 8, 12.4, 35, { arch = true, double = true, leaf = "#6b3a24", frame = STONE, t = 1.4, out = 1.2 })
	H.win(K, 0, 0, 0, 0, 35, { loop = round(c, 23.4, 3.6, 12), frame = STONE, t = 1.1, lit = "#6fb7ff" })
	on(K, "trim", STONE)
	qF(K, c - 3.6, c + 3.6, 23.15, 23.65, -35.5)
	qF(K, c - 0.25, c + 0.25, 19.8, 27, -35.5)
	H.win(K, c, 36, 3.6, 7, 35, { arch = true, n = 5, frame = CREAM, t = 0.8, lit = "#ffd76a" })
	for _, d in { -10.9, 10.9 } do
		H.win(K, c + d, 8, 2.6, 8, 35, { arch = true, n = 4, frame = CREAM, t = 0.6, lit = "#ffb84d" })
	end
	on(K, "trim", GOLD)
	bx(K, c - 0.35, c + 0.35, 50, 56, -33.6, -32.9, {})
	bx(K, c - 1.8, c + 1.8, 53, 53.8, -33.6, -32.9, { bottom = true })
	-- windows along the sides
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			local at = if s == "l" then 26 else 12
			for i = 0, 4 do
				local z = -20 + i * 13
				if s == "l" or i > 0 then
					H.win(K, m * z, 6.4, 4, 8.6, at, { arch = true, n = 4, frame = STONE, t = 0.7, mv = 1, lit = ({ "#ffb84d", "#ff7a59", "#6fb7ff", "#8fe08a", "#ffd76a" })[i + 1] })
				end
				if i < 4 then
					plate(K, 0, 0, 0, 0, at - 6, { loop = round(m * (z + 3), 29.4, 1.6, 8), frame = CREAM, t = 0.7 })
				end
			end
		end)
	end
	side(K, "k", function()
		H.win(K, 7, 7, 5, 9, 40, { arch = true, n = 5, frame = STONE, mv = 1, lit = "#6fb7ff" })
		H.door(K, -6, 2.4, 4.4, 7.6, 40, { leaf = "#6b3a24", frame = STONE })
		H.win(K, 0, 0, 0, 0, 32, { loop = round(7, 30, 2.4, 10), frame = STONE, t = 0.7 })
	end)
	-- dome over the crossing
	on(K, "paint", "#ffffff")
	K:cyl(c, 30, 20, 10.4, 17, 10, { noTop = true })
	on(K, "trim", CREAM)
	K:cyl(c, 46, 20, 11.4, 1.4, 10, { bottom = true })
	for i = 0, 9 do
		if i % 2 == 0 then
			move(K, c, 0, 20, i * 36, function()
				plate(K, 0, 39.6, 2.4, 5, 10.4 * cos(pi / 10), { arch = true, t = 0.7 })
			end)
		end
	end
	dome(K, c, 47.4, 20, 10.6, 9.4, 10, TILE, { rows = 4 })
	on(K, "trim", CREAM)
	K:cyl(c, 56.4, 20, 1.7, 3, 6, { noTop = true })
	on(K, "trim", RIDGE)
	K:cyl(c, 59.4, 20, 2.4, 2.4, 6, { r2 = 0.2, bottom = true })
	-- bell tower
	bell(K, 20, -26, 8, 0.4, 72, { step = 24 })
	tree2(K, 21, 4, 1)
	tree2(K, 22, 26, 1.1)
	H.planter(K, -27.6, -24.4, -42, -36, { green = "#5d8a3f", h = 1 })
end

-- Free-standing bell tower with a clock.
function M.OT_Tower(K)
	K:size(24, 24, 96)
	K.tints = { "#f0cf98", "#efc6ae", "#f6ecd6", "#e8e0d0" }
	H.slab(K, 24, 24, PAVE)
	on(K, "trim", STONE)
	bx(K, -11, 11, 0.4, 1.4, -11, 11, {})
	bell(K, 0, 0, 9, 1.4, 72, { step = 23, clock = true, door = true })
end

-- Square fountain place: eight-sided basin, two bowls, spouting jets.
function M.OT_Fountain(K)
	K:size(30, 30, 16)
	local W, W2 = "#4fc3dc", "#c9f1f8"
	on(K, "trim", STONE)
	K:cyl(0, -4, 0, 15, 4.8, 8, { top = "#d9c9a8" })
	local function ring(r0, r1, y0, y1, c, n)
		on(K, "trim", c)
		K:cyl(0, y0, 0, r1, y1 - y0, n, { noTop = true })
		for i = 0, n - 1 do
			local a, b = (i + 0.5) / n * 2 * pi, (i + 1.5) / n * 2 * pi
			local function p(t, r, y)
				return V(cos(t) * r, y, sin(t) * r)
			end
			K:quad(p(b, r1, y1), p(a, r1, y1), p(a, r0, y1), p(b, r0, y1))
			K:quad(p(a, r0, y0), p(b, r0, y0), p(b, r0, y1), p(a, r0, y1))
		end
	end
	ring(10.6, 12.4, 0.8, 3.4, CREAM, 8)
	ring(10.3, 12.9, 3.4, 4, "#e6d6b4", 8)
	on(K, "trim", W)
	K:cyl(0, 0.8, 0, 10.6, 2, 8, {})
	on(K, "trim", CREAM)
	K:cyl(0, 2.8, 0, 2.2, 1, 8, {})
	K:cyl(0, 3.8, 0, 1.3, 3, 8, { noTop = true, r2 = 1 })
	K:cyl(0, 6.4, 0, 1.4, 1.4, 10, { r2 = 5.4, noTop = true })
	ring(4.7, 5.6, 7.8, 8.4, "#e6d6b4", 10)
	on(K, "trim", W)
	K:cyl(0, 7.8, 0, 4.7, 0.3, 10, {})
	on(K, "trim", CREAM)
	K:cyl(0, 8.1, 0, 0.9, 2.6, 6, { noTop = true, r2 = 0.7 })
	K:cyl(0, 10.5, 0, 0.9, 0.9, 8, { r2 = 2.8, noTop = true })
	on(K, "trim", "#e6d6b4")
	K:cyl(0, 11.4, 0, 3, 0.4, 8, { top = W, bottom = true })
	on(K, "trim", W2)
	K:cyl(0, 11.8, 0, 0.7, 4, 5, { r2 = 0.15 })
	for i = 0, 7 do
		move(K, 0, 0, 0, i * 45, function()
			-- water arcs from the bowl into the basin
			local pts = { { 5.4, 8.5 }, { 6.6, 8.1 }, { 7.6, 6.2 }, { 8.1, 2.8 } }
			on(K, "trim", W2)
			for j = 1, 3 do
				local p, q = pts[j], pts[j + 1]
				K:quad(V(0.45, q[2], -q[1]), V(-0.45, q[2], -q[1]), V(-0.45, p[2], -p[1]), V(0.45, p[2], -p[1]))
				K:quad(V(-0.45, q[2], -q[1]), V(0.45, q[2], -q[1]), V(0.45, p[2], -p[1]), V(-0.45, p[2], -p[1]))
			end
		end)
	end
	K.collide = { trim = "precise" }
end

-- Iron street lamp, 13 studs high.
function M.OT_Lamp(K)
	K:size(3, 3, 13)
	K.collide = { trim = "precise" }
	on(K, "trim", IRON)
	K:cyl(0, 0, 0, 1.2, 0.8, 6, {})
	K:cyl(0, 0.8, 0, 0.75, 1.6, 6, { r2 = 0.4 })
	K:cyl(0, 2.4, 0, 0.32, 7, 6, { r2 = 0.26, noTop = true })
	K:cyl(0, 8.7, 0, 0.6, 0.35, 6, { bottom = true })
	K:cyl(0, 9.4, 0, 0.35, 0.8, 4, { r2 = 0.95, noTop = true, bottom = true, turn = 0 })
	on(K, "night", "#fff0c4")
	K:cyl(0, 10.2, 0, 0.8, 1.7, 4, { r2 = 1.05, noTop = true })
	on(K, "trim2", IRON)
	K:cyl(0, 11.9, 0, 1.45, 0.9, 4, { r2 = 0.35, bottom = true })
	K:cyl(0, 12.8, 0, 0.25, 0.6, 4, { r2 = 0.05 })
	for i = 0, 3 do
		local a = (i + 0.5) / 4 * 2 * pi
		local p, q = V(cos(a) * 0.86, 10.2, sin(a) * 0.86), V(cos(a) * 1.12, 11.9, sin(a) * 1.12)
		K:at(CFrame.lookAt((p + q) / 2, q), function()
			K:box(0, -0.08, 0, 0.2, 0.2, 1.75, { skip = "fk", bottom = true })
		end)
	end
	K.collide.trim2 = "none"
end

-- Slim cypress.
function M.OT_Cypress(K)
	K:size(8, 8, 24)
	K.collide = { trim = "hull" }
	on(K, "trim", "#6b4a34")
	K:cyl(0, 0, 0, 0.9, 2.4, 5, { noTop = true })
	local rows = { { 1.8, 1.4, "#2c5a38" }, { 4.4, 2.9, "#2f6340" }, { 9.4, 3.3, "#356d45" }, { 14.6, 2.7, "#3b774b" }, { 19.6, 1.6, "#448354" }, { 24, 0.05, nil } }
	local n = 7
	local prev
	for i, r in rows do
		local ring = {}
		for j = 1, n do
			local a = (j + (i % 2) * 0.5) / n * 2 * pi
			local k = r[2] * K.rng:NextNumber(0.9, 1.1)
			ring[j] = V(cos(a) * k, r[1] + K.rng:NextNumber(-0.3, 0.3) * (if i == 6 then 0 else 1), sin(a) * k)
		end
		if prev then
			local c = rows[i - 1][3]
			for j = 1, n do
				local j2 = j % n + 1
				if i % 2 == 0 then
					K:tri(prev[j2], prev[j], ring[j2], c)
					K:tri(ring[j2], prev[j], ring[j], shade(c, 0.06))
				else
					K:tri(prev[j2], prev[j], ring[j], c)
					K:tri(ring[j2], prev[j2], ring[j], shade(c, 0.06))
				end
			end
		else
			K:poly((function()
				local t = {}
				for j = 1, n do
					t[j] = ring[j]
				end
				return t
			end)(), "#24492e")
		end
		prev = ring
	end
end

-- Flower trough standing on the ground.
function M.OT_FlowerBox(K)
	K:size(6, 2, 3)
	K.collide = { trim = "box" }
	on(K, "trim", "#b8603a")
	K:box(0, 0, 0, 5.4, 1.5, 1.6, { skip = "t", taper = { 1.04, 1.12 } })
	K:color("#d27a50")
	K:box(0, 1.5, 0, 6, 0.4, 2, { bottom = true, top = "#5a4636" })
	K:color("#4f8f45")
	K:box(0, 1.9, 0, 5.4, 0.8, 1.5, { taper = { 0.94, 0.7 } })
	for i = 0, 5 do
		K:color(BLOOM[i % #BLOOM + 1])
		K:cyl(-2.3 + i * 0.92, 2.35 + (i % 2) * 0.2, if i % 2 == 0 then -0.35 else 0.35, 0.55, 0.8, 5, { r2 = 0 })
	end
end

--@@NEXT@@

local List = {}
for name in M do
	table.insert(List, name)
end
table.sort(List)

local function build(name, MK)
	local K = MK.new(name)
	local seed = 7
	for i = 1, #name do
		seed = (seed * 31 + string.byte(name, i)) % 1000003
	end
	K.rng = Random.new(seed)
	M[name](K)
	return K
end

return { List = List, build = build, H = H }
