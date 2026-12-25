-- Studio tool: Chinatown (CT_*) and neighbourhood (NB_*) buildings for the city kit, built with Tools.MeshKit.
--   local MK = require(game.ServerStorage.Tools.MeshKit:Clone())
--   local Hoods = require(game.ServerStorage.Tools.Kit_Hoods:Clone())
--   Hoods.build("CT_Shop_A", MK):preview(cf)   or   :finish()
-- Helpers draw on a wall that faces -Z at z = -at; side(K, "r", fn) turns the kit so the same code serves other walls
-- (there local +x runs towards world +Z on "r", -Z on "l", -X on "k").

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
		K:quad(V(q[1], q[2], zf), V(q[1], q[2], zb), V(p[1], p[2], zb), V(p[1], p[2], zf))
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
		bx(K, u - w / 2 - t, u + w / 2 + t, y - t, y + h + t, -at - out, -at, { skip = "k", bottom = true })
		g = out + 0.2
	else
		frame(K, loop, t, at, out)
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
		bx(K, u - w / 2 - t - 0.5, u + w / 2 + t + 0.5, y - t - 0.7, y - t, -at - out - 0.5, -at, { skip = "k", bottom = true })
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
	pane(K, loop, -(at + g))
end

-- A door with a frame. o: frame, leaf, double, glass = lit panel, arch, transom, step
function H.door(K, u, y, w, h, at, o)
	o = o or {}
	local t, out = o.t or 0.8, o.out or 0.8
	local loop = o.arch and arch(u, y, w, h, 6, if o.arch == true then w / 2 else o.arch) or rect(u, y, w, h)
	on(K, "trim", o.frame or "#f3ecdc")
	frame(K, loop, t, at, out, { open = true })
	local leaf = o.leaf or "#6b3a24"
	pane(K, loop, -at - 0.2, leaf)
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
			bx(K, x - 0.2, x + 0.2, y, y + h - 0.6, z + 0.03, z + 0.4, { skip = "t" })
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

-- Curved tiled roofs ----------------------------------------------------------------------------------------------
-- One slope facing -Z. o: L0/L1 = half length at the eave / top, D0/D1 = distance from the axis at the eave / top, y, h,
-- lift + ext = how far the corners swing up / out, tile, rim, soffit, ribs = spacing, wall = distance where the soffit
-- ends, wallL = half length there, ends = close the sides, rows
local COLS = { -1, -0.76, 0, 0.76, 1 }
local COLS3 = { -1, -0.6, 0.6, 1 }
local function curl(s, C)
	s = abs(s)
	for i = 1, #C - 1 do
		local a, b = C[i], C[i + 1]
		if b > 0 and s <= b + 1e-6 then
			if a < 0 then
				return b ^ 4
			end
			local k = (s - a) / (b - a)
			return a ^ 4 * (1 - k) + b ^ 4 * k
		end
	end
	return 1
end
local function slope(K, o)
	local rows = o.rows or { 0, 0.4, 1 }
	local lift, ext = o.lift or 2, o.ext or 0
	local C = o.cols or COLS
	local function P(s, t)
		local c = curl(s, C) * (1 - t) ^ 2
		local a = o.L0 + (o.L1 - o.L0) * t
		return V(s * (a + ext * c * (o.ek or 1)), o.y + o.h * t ^ 1.45 + lift * c, -(o.D0 + (o.D1 - o.D0) * t + ext * c))
	end
	on(K, "trim", o.tile)
	local cols = if o.flatEnds then { -1, 1 } else C
	for i = 1, #rows - 1 do
		for j = 1, #cols - 1 do
			local a, b, c, d = P(cols[j + 1], rows[i]), P(cols[j], rows[i]), P(cols[j], rows[i + 1]), P(cols[j + 1], rows[i + 1])
			if (c - d).Magnitude < 0.02 then
				K:tri(a, b, c)
			else
				K:quad(a, b, c, d)
			end
		end
	end
	-- rim and soffit
	local f = V(0, -(o.f or 1), 0)
	local wall, wl = o.wall or o.D1, o.wallL or o.L1
	for j = 1, #cols - 1 do
		local a, b = P(cols[j], 0), P(cols[j + 1], 0)
		K:quad(b + f, a + f, a, b, o.rim)
		local y = o.y - (o.f or 1) + (o.sy or 0)
		K:quad(a + f, b + f, V(cols[j + 1] * wl, y, -wall), V(cols[j] * wl, y, -wall), o.soffit)
	end
	if o.ends then
		for _, s in { -1, 1 } do
			local pts = { V(s * wl, o.y - (o.f or 1) + (o.sy or 0), -(o.ends == true and wall or o.ends)), P(s, 0) + f }
			for _, t in rows do
				table.insert(pts, P(s, t))
			end
			if s == -1 then
				for i = 1, #pts // 2 do
					pts[i], pts[#pts + 1 - i] = pts[#pts + 1 - i], pts[i]
				end
				K:poly({ pts[#pts], unpack(pts, 1, #pts - 1) }, o.gable or o.rim)
			else
				K:poly(pts, o.gable or o.rim)
			end
		end
	end
	-- tile ribs
	if o.ribs then
		local rc = o.rib or shade(o.tile, 0.1)
		local n = if o.ribs == 0 then 0 else max(1, floor((o.L0 - 1) / o.ribs))
		local rw, rh = o.rw or 0.55, o.rh or 0.6
		for i = -n, n do
			local u = i * (o.L0 - 0.8) / (n + 0.4)
			local tEnd = if o.L0 - o.L1 > 0.01 then min(1, (o.L0 - abs(u)) / (o.L0 - o.L1)) else 1
			local ts = {}
			for _, t in rows do
				if t < tEnd - 0.05 then
					table.insert(ts, t)
				end
			end
			table.insert(ts, tEnd)
			if #ts >= 2 then
				local prev
				for k, t in ts do
					local a = o.L0 + (o.L1 - o.L0) * t
					local p = P(if a < 0.05 then 0 else math.clamp(u / a, -1, 1), t)
					p = V(u, p.Y, p.Z - (if k == 1 then 0.15 else 0))
					local q = { p - V(rw, 0.05, 0), p + V(0, rh, 0), p + V(rw, -0.05, 0) }
					if prev then
						K:quad(prev[2], prev[1], q[1], q[2], rc)
						K:quad(prev[3], prev[2], q[2], q[3], rc)
					else
						K:tri(q[3], q[1], q[2], o.rim)
					end
					prev = q
				end
			end
		end
	end
	return P
end

-- A tiled eave on a party wall front: w wide, from `at` out by d. y = level of the eave.
function H.eave(K, u, y, w, at, o)
	move(K, u, 0, 0, 0, function()
		slope(K, { L0 = w / 2, L1 = w / 2, D0 = at + (o.d or 4.5), D1 = at, y = y, h = o.h or 3, lift = o.lift or 1.8, tile = o.tile or "#2c7a55", rim = o.rim or "#e0a93a", soffit = o.soffit or "#7d1f18", ribs = o.ribs or 3.6, ends = true, f = o.f, rows = o.rows, wall = o.wall })
	end)
end

-- A hipped roof with swung-up corners, centred on (x, z). o: tw, td = size at the top (0 = point), lift, ext, tile, rim, soffit,
-- hip (ridge colour), ribs, bw, bd = body below (soffit edge), crown = ridge height
function H.croof(K, x, y, z, w, d, h, o)
	local tw, td = o.tw or max(0, w - d), o.td or 0
	move(K, x, 0, z, o.yaw or 0, function()
		for _, s in { "f", "r", "k", "l" } do
			local long = s == "f" or s == "k"
			side(K, s, function()
				local P = slope(K, {
					L0 = (if long then w else d) / 2, L1 = (if long then tw else td) / 2, D0 = (if long then d else w) / 2, D1 = (if long then td else tw) / 2,
					y = y, h = h, lift = o.lift or 2.4, ext = o.ext or 1, tile = o.tile or "#2c7a55", rim = o.rim or "#e0a93a", soffit = o.soffit or "#7d1f18", ribs = o.ribs, f = o.f, rows = o.rows, cols = o.cols,
					wall = (if long then (o.bd or d - 6) else (o.bw or w - 6)) / 2, wallL = (if long then (o.bw or w - 6) else (o.bd or d - 6)) / 2, sy = o.sy, rib = o.rib, rw = o.rw, rh = o.rh,
				})
				local pts = {}
				local tip = P(1, 0)
				table.insert(pts, tip + V(0.7, 0.9, -0.7) * (o.tip or 1))
				for _, t in o.rows or { 0, 0.4, 1 } do
					table.insert(pts, P(1, t))
				end
				on(K, "trim", o.hip or "#e0a93a")
				ridge(K, pts, o.hw or 1, o.hh or 0.8)
			end)
		end
		if o.crown and tw > 0.1 then
			local ty, c = y + h - 0.2, o.crown
			on(K, "trim", o.hip or "#e0a93a")
			ridge(K, { V(-tw / 2 - 1.6, ty + c * 0.9, 0), V(-tw / 2, ty, 0), V(tw / 2, ty, 0), V(tw / 2 + 1.6, ty + c * 0.9, 0) }, 1.5, c)
		end
	end)
end

-- A paper lantern hanging at (x, y = centre, z).
function H.lantern(K, x, y, z, r, o)
	o = o or {}
	local n = o.n or 6
	on(K, o.layer or "night", o.color or "#e8301f")
	K:cyl(x, y - r * 0.85, z, r * 0.6, r * 0.85, n, { r2 = r, noTop = true, bottom = true })
	K:cyl(x, y, z, r, r * 0.85, n, { r2 = r * 0.6 })
	on(K, "trim", "#e6b64a")
	K:cyl(x, y + r * 0.85, z, r * 0.45, r * 0.3, 4, { bottom = false })
	if not o.plain then
		K:cyl(x, y - r * 1.7, z, r * 0.22, r * 0.85, 3, { bottom = true, noTop = true })
	end
end

-- Back wall of a party-wall building: flat windows on the given floors, a service door, pipes, air conditioners.
function H.back(K, w, at, o)
	side(K, "k", function()
		local n = o.n or 3
		for fi, y in o.ys do
			for i = 1, n do
				local u = -w / 2 + w * (i - 0.5) / n
				H.win(K, u, y, o.ww or 4, o.wh or 5, at, { flat = true, frame = o.frame, mv = 1, bar = o.frame })
				if (fi + i) % 3 == 0 then
					H.wallac(K, u, y - 3.4, at)
				end
			end
		end
		local du = -w / 2 + w * 0.5 / n
		H.door(K, du, 0.4, 4.4, 8, at, { leaf = o.leaf or "#4b5560", frame = "#8c9298" })
		on(K, "trim", "#8c9298")
		local gx = w / 2 - w * 0.75 / n - 1
		if o.garage ~= false then
			bx(K, gx - 5.5, gx + 5.5, 0.4, 9.6, -at - 0.5, -at, { skip = "k" })
			for i = 0, 3 do
				qF(K, gx - 4.8, gx + 4.8, 0.9 + i * 2.1, 2.6 + i * 2.1, -at - 0.7, "#a9b0b5")
			end
		end
		bx(K, -w / 2 + 1, -w / 2 + 1.7, 0.4, o.top or 30, -at - 0.7, -at, { skip = "k" })
	end)
end

-- Is this colour a lawn? Lawns are not drawn: the lot is marked K.lawn and Tools.BlendGround raises the real grass there.
local function isLawn(c)
	local col = if type(c) == "string" then Color3.fromHex(c) else c
	return col.G > col.R * 1.08 and col.G > col.B * 1.6
end

-- The solid ground of a lot.
function H.slab(K, w, d, c, o)
	on(K, "trim", c or "#b9b4aa")
	if isLawn(c or "#b9b4aa") then
		K.lawn = true
		K:box(0, -4, 0, w, 3.8, d, { skip = "t" })
		return
	end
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

-- CHINATOWN =======================================================================================================
local JADE, RED, GOLD, CREAM, WOOD, TEAL = "#2c7a55", "#b3261e", "#e0a93a", "#f4e6c8", "#6b2f20", "#1c8288"
local GOODS = { "#e4572e", "#f2c14e", "#7fb685", "#f4e6c8", "#c2413b", "#4a90c2" }
local TEAL2 = "#1f7a63"
local CT_TINTS = { "#f1e3c4", "#e2b48a", "#cf6a5c", "#b4cdb8", "#e6cf8e", "#9dbdb8", "#e3a899" }

-- Tea house: arcade, jade eave, stepped "horse head" end walls around a tiled gable roof.
function M.CT_Shop_A(K)
	K:size(48, 60, 40)
	K.tints = CT_TINTS
	H.slab(K, 48, 60, "#a89f92")
	on(K, "paint", "#dedede")
	bx(K, -24, 24, 0.4, 13, -21, 29.6, { skip = "t" })
	for _, s in { -1, 1 } do
		bx(K, min(s * 24, s * 22), max(s * 24, s * 22), 0.4, 13, -28.6, -21, { skip = "tk" })
	end
	K:color("#ffffff")
	bx(K, -24, 24, 13, 31, -27, 29.6, { skip = "t", bottom = true })
	H.shop(K, 0, 0.4, 42, 10.4, 21, { n = 7, door = { [4] = true }, frame = "#8a2219", kick = WOOD, leaf = GOLD, goods = GOODS })
	-- arcade posts, beam, lanterns
	for _, x in { -7.4, 7.4 } do
		on(K, "trim", "#cfc6b4")
		K:cyl(x, 0.4, -27.6, 1.5, 1, 8)
		K:color(RED)
		K:cyl(x, 1.4, -27.6, 1, 9.6, 8, { noTop = true })
	end
	on(K, "trim", "#8a2219")
	bx(K, -22, 22, 11, 13, -28.6, -26.6, { skip = "lrt", bottom = true })
	for _, x in { -14.7, 0, 14.7 } do
		H.lantern(K, x, 9, -27.4, 1.3)
	end
	H.eave(K, 0, 13.6, 47.8, 27, { d = 5.4, h = 3, ribs = 3.4 })
	-- sign and windows
	H.board(K, "茶 JADE MOON TEA", 0, 17.4, 23, 4.2, 27, { board = "#8a2219", rim = GOLD, ink = "#ffd76a", glow = true })
	for _, x in { -17.6, 17.6 } do
		H.win(K, x, 17.6, 6.4, 4.2, 27, { frame = RED, mv = 2, mh = 1, sill = GOLD })
		H.win(K, x, 24.4, 6.4, 5, 27, { frame = RED, mv = 2, mh = 1, sill = GOLD })
	end
	H.win(K, 0, 23.6, 15, 6, 27, { frame = RED, mv = 5, mh = 1 })
	H.balcony(K, 0, 23.2, 21, 27, { d = 3, style = "bars", rail = RED, floor = GOLD, n = 8, h = 3 })
	-- roof
	slope(K, { L0 = 22.6, L1 = 22.6, D0 = 30, D1 = 0, y = 30.8, h = 7.4, lift = 0, flatEnds = true, tile = JADE, rim = GOLD, soffit = "#7d1f18", ribs = 3.4, wall = 27, rh = 0.7 })
	side(K, "k", function()
		slope(K, { L0 = 22.6, L1 = 22.6, D0 = 31.6, D1 = 0, y = 30.8, h = 7.4, lift = 0, flatEnds = true, tile = JADE, rim = GOLD, soffit = "#7d1f18", ribs = 3.4, wall = 29.6, rh = 0.7 })
	end)
	on(K, "trim", GOLD)
	bx(K, -22.4, 22.4, 37.6, 39.4, -0.8, 0.8)
	for _, s in { -1, 1 } do
		for _, p in { { -29, -17, 35 }, { -17, -6.5, 37.8 }, { -6.5, 8, 40.4 }, { 8, 18.5, 37.8 }, { 18.5, 30, 35 } } do
			local a, b = min(s * 24, s * 22.2), max(s * 24, s * 22.2)
			on(K, "paint", "#ffffff")
			bx(K, a, b, 31, p[3], p[1], p[2], { skip = "t", bottom = p[1] == -29 })
			on(K, "trim", "#4b4a4c")
			bx(K, min(s * 24, s * 21.4), max(s * 24, s * 21.4), p[3], p[3] + 1, p[1] - 0.7, p[2] + 0.7, { bottom = true })
		end
	end
	H.back(K, 48, 29.6, { ys = { 16, 24 }, n = 3, top = 30, frame = "#e9dfca" })
end

-- Noodle bar: four floors with a glazed bay, tall neon blade, arched parapet, washing and a tank on the roof.
function M.CT_Shop_B(K)
	K:size(40, 60, 52)
	K.tints = { "#6aa79c", "#cf6a5c", "#e6cf8e", "#8fb594", "#e0a272", "#9db8c8" }
	H.slab(K, 40, 60, "#a89f92")
	on(K, "trim", "#59443a")
	bx(K, -20, 20, 0.4, 13, -27, 29.6, { skip = "t" })
	on(K, "paint", "#ffffff")
	bx(K, -20, 20, 13, 43.4, -27, 29.6, { skip = "t" })
	H.shop(K, 0, 0.4, 36, 10, 27, { n = 5, door = { [4] = true }, frame = "#c8372b", kick = "#59443a", leaf = "#c8372b", goods = GOODS })
	H.awning(K, 0, 8.6, 38, 27, { c1 = "#c8372b", c2 = "#f6e7c4", n = 10, d = 4.4, h = 2.6 })
	H.board(K, "NOODLE HAUS 面", 0, 12.8, 34, 4, 27, { board = "#23262e", rim = "#ff5a3c", rimLayer = "neon", ink = "#ffe27a", glow = true, out = 1.2 })
	-- bay
	on(K, "paint", "#e9e9e9")
	for i = 0, 2 do
		local y = 18.4 + i * 8.4
		bx(K, -14.6, 9.4, y, y + 3, -30, -27, { skip = "kt", bottom = i == 0 })
		on(K, "trim", CREAM)
		bx(K, -15, 9.8, y + 2.8, y + 3.4, -30.4, -27, { skip = "k", bottom = true })
		bx(K, -15, 9.8, y + 7.8, y + 8.4, -30.4, -27, { skip = "k", bottom = true })
		for j = 0, 4 do
			local x = -14.6 + j * 6
			bx(K, max(-14.6, x - 0.4), min(9.4, x + 0.4), y + 3.4, y + 7.8, -30, -29.2, { skip = "t" })
		end
		for j = 0, 3 do
			on(K, "lit", glow(K))
			qF(K, -14.6 + j * 6, -8.6 + j * 6, y + 3.4, y + 7.8, -29.6)
			if (i + j) % 2 == 0 then
				on(K, "trim", "#f0e2c2")
				qF(K, -14.2 + j * 6, -12.2 + j * 6, y + 3.4, y + 7.8, -29.8)
			end
		end
		for _, s in { "l", "r" } do
			side(K, s, function()
				on(K, "lit", "#ffd58a")
				qF(K, if s == "l" then 27 else -29.4, if s == "l" then 29.4 else -27, y + 3.4, y + 7.8, if s == "l" then -14.3 else -9.1)
			end)
		end
		on(K, "paint", "#e9e9e9")
	end
	for i = 0, 2 do
		if i > 0 then
			H.wallac(K, 17.4, 19 + i * 8.4, 27)
		end
	end
	H.blade(K, "N\nO\nO\nD\nL\nE\nS", 13.6, 18, 4.8, 27, 27, { board = "#8c1f1a", rim = "#ffc83d", ink = "#fff0b0" })
	-- parapet with arch
	H.flat(K, -20, 20, -27, 29.6, 43.4, { ph = 2.4, roof = "#8b7f74" })
	on(K, "trim", CREAM)
	bx(K, -20, 20, 43.8, 45, -28.4, -27, { skip = "k", bottom = true })
	bx(K, -20, 20, 45.8, 46.6, -27.8, -25.6, { bottom = true })
	on(K, "paint", "#ffffff")
	extr(K, arch(0, 46.6, 18, 5.6, 8, 5), -27, -26)
	on(K, "trim", CREAM)
	frame(K, arch(0, 46.6, 18, 5.6, 8, 5), 0.8, 26, 1.6, { open = true })
	K:color("#c8372b")
	pane(K, round(0, 48.9, 2, 10), -27.2)
	K:sign("福", 0, 48.9, -27.35, 2.8, 2.8, "f", { ink = "#ffd76a", glow = true })
	H.hut(K, -11, 43.4, 18, 11, 12, 7.4, { wall = "#dcdcdc" })
	H.tank(K, 10, 43.4, 17, 4, 6, { color = "#5f8f9a", roof = "#3d5f68", leg = 3 })
	H.ac(K, 9, 43.4, 0, 1)
	on(K, "trim", "#6a4a35")
	for _, x in { -15, 14 } do
		bx(K, x - 0.3, x + 0.3, 43.4, 50, -14.3, -13.7)
	end
	H.laundry(K, V(-15, 49.4, -14), V(14, 49.4, -14), 8)
	H.back(K, 40, 29.6, { ys = { 16.4, 25, 33.4 }, n = 3, top = 43 })
end

-- Restaurant: wide two floors, moon window, tiled eaves on both levels and a pavilion on the roof.
function M.CT_Shop_C(K)
	K:size(56, 60, 36)
	K.tints = { "#d9584a", "#f1e3c4", "#e3a74e", "#a9cdbf", "#c98a6a" }
	H.slab(K, 56, 60, "#b0a698")
	on(K, "trim", "#8d8478")
	bx(K, -28, 28, 0.4, 2.6, -26.6, 29.8, { skip = "" })
	on(K, "paint", "#ffffff")
	bx(K, -28, 28, 2.6, 24, -26, 29.6, { skip = "t" })
	-- entrance
	on(K, "trim", "#cfc6b4")
	bx(K, -8, 8, 0.4, 1.2, -30, -26.6, { skip = "k" })
	bx(K, -7, 7, 1.2, 2, -28.6, -26.6, { skip = "k" })
	H.door(K, 0, 2, 8.6, 9, 26.2, { double = true, leaf = "#a3231d", frame = GOLD, t = 1.1, out = 1.2 })
	for _, s in { -1, 1 } do
		on(K, "trim", "#cfc6b4")
		K:cyl(s * 7.4, 0.4, -29, 1.7, 1.4, 8)
		K:color(RED)
		K:cyl(s * 7.4, 1.8, -29, 1.15, 10.4, 8, { noTop = true })
		H.win(K, s * 14.2, 4.4, 6.6, 6.6, 26, { frame = "#8a2219", mv = 2, mh = 2, sill = GOLD, t = 0.9, lit = "#ffd58a" })
		H.win(K, s * 23, 4.4, 6.6, 6.6, 26, { frame = "#8a2219", mv = 2, mh = 2, sill = GOLD, t = 0.9, lit = "#ffd58a" })
		H.lantern(K, s * 10.4, 9.4, -28.4, 1.5)
		H.lantern(K, s * 18.6, 9.4, -28.4, 1.5)
		H.lantern(K, s * 26, 9.4, -28.4, 1.5)
	end
	H.eave(K, 0, 12.4, 55.8, 26, { d = 6, h = 3, ribs = 3.5, lift = 2.2, tile = "#2a5f8f", soffit = "#7d1f18" })
	-- upper floor
	H.win(K, 0, 0, 0, 0, 26, { loop = round(0, 19.6, 3.4, 12), frame = GOLD, t = 1, out = 0.9, lit = "#ffd58a" })
	on(K, "trim", RED)
	qF(K, -0.25, 0.25, 16.3, 22.9, -26.5)
	qF(K, -3.3, 3.3, 19.35, 19.85, -26.5)
	for _, x in { -23, -13.6, 13.6, 23 } do
		H.win(K, x, 17.2, 6.4, 5, 26, { frame = "#8a2219", mv = 3, mh = 1, sill = GOLD })
	end
	for _, x in { -27, -18.3, -8, 8, 18.3, 27 } do
		on(K, "trim", RED)
		bx(K, x - 0.7, x + 0.7, 15.4, 24, -27, -26, { skip = "kt", bottom = true })
	end
	-- roof: tiled front parapet, pavilion
	H.eave(K, 0, 24, 55.8, 22, { d = 9.6, h = 4.6, ribs = 3.5, lift = 2.4, tile = "#2a5f8f", wall = 26 })
	on(K, "paint", "#ffffff")
	bx(K, -28, 28, 24, 28.2, -22, -21, { skip = "tf" })
	on(K, "trim", GOLD)
	bx(K, -28, 28, 28.2, 29.2, -22.6, -20.8, { bottom = true })
	H.flat(K, -28, 28, -21, 29.6, 24, { ph = 2, roof = "#9b8f82", cope = CREAM, ox = 0 })
	on(K, "trim", CREAM)
	bx(K, -12, 12, 24, 30, -17, 3, { skip = "t" })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			local at = ({ f = 17, k = 3, l = 12, r = 12 })[s]
			local c = if s == "l" then 7 elseif s == "r" then -7 else 0
			H.win(K, c, 26.4, if s == "f" or s == "k" then 18 else 14, 2.8, at, { frame = RED, mv = 5, t = 0.6, out = 0.5, lit = "#ffc873" })
		end)
	end
	H.croof(K, 0, 30.4, -7, 30, 26, 5.4, { tw = 14, lift = 2.2, ext = 1, tile = "#2a5f8f", bw = 24, bd = 20, ribs = 3.2, crown = 1.2 })
	H.board(K, "GOLDEN CARP 酒家", 0, 25, 26, 3.6, 28.6, { board = "#8a1c17", rim = GOLD, ink = "#ffd76a", glow = true, out = 1.6 })
	H.ac(K, 18, 24, 14, 1.1)
	H.ac(K, 8, 24, 16, 1)
	H.vent(K, -18, 24, 16, 4, 1)
	H.vent(K, -14, 24, 20, 3, 0.8)
	H.back(K, 56, 29.6, { ys = { 15.6 }, n = 4, top = 24 })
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

-- An n-sided pagoda roof around (x, z); R = distance to the middle of the eave, r1 = the same at the top.
function H.proof(K, x, y, z, n, R, r1, h, o)
	local k = math.tan(pi / n)
	for i = 0, n - 1 do
		move(K, x, 0, z, i * 360 / n, function()
			local P = slope(K, {
				L0 = R * k, L1 = r1 * k, D0 = R, D1 = r1, y = y, h = h, lift = o.lift or 1.6, ext = o.ext or 0.8, ek = k, tile = o.tile or JADE, rim = o.rim or GOLD, soffit = o.soffit or "#7d1f18",
				ribs = o.ribs, f = o.f or 0.8, rows = o.rows, cols = o.cols or COLS3, wall = o.wall or r1, wallL = (o.wall or r1) * k, sy = o.sy, rw = o.rw, rh = o.rh,
			})
			on(K, "trim", o.hip or GOLD)
			local pts = { P(1, 0) + V(0.6 * k, 0.7, -0.6) }
			for _, t in o.rows or { 0, 0.4, 1 } do
				table.insert(pts, P(1, t))
			end
			ridge(K, pts, o.hw or 0.8, o.hh or 0.6)
		end)
	end
	if o.finial then
		on(K, "trim", o.hip or GOLD)
		local f, ty = o.finial, y + h - 0.3
		K:cyl(x, ty, z, f * 0.9, f * 0.7, 6)
		K:cyl(x, ty + f * 0.7, z, f * 0.45, f * 0.8, 6, { r2 = f * 0.75, noTop = true })
		K:cyl(x, ty + f * 1.5, z, f * 0.75, f * 2.2, 6, { r2 = 0.001 })
	end
end

-- Herbal pharmacy: five floors of balconies with washing, a stair tower with a tiled cap, roof hut and tank.
function M.CT_Shop_D(K)
	K:size(48, 60, 64)
	K.tints = { "#e6cf8e", "#9dbdb8", "#e2b48a", "#d98f7f", "#b4cdb8", "#f1e3c4" }
	H.slab(K, 48, 60, "#a89f92")
	on(K, "trim", "#4c3a30")
	bx(K, -24, 24, 0.4, 13, -26, 29.6, { skip = "t" })
	on(K, "paint", "#ffffff")
	bx(K, -24, 24, 13, 54, -26, 29.6, { skip = "t" })
	H.shop(K, -5.6, 0.4, 33, 9.8, 26, { n = 5, door = { [3] = true }, frame = "#2f6b45", kick = "#7a4a30", leaf = "#d9a441", goods = { "#c98a4b", "#8f5a34", "#e6cf8e", "#7fb685" } })
	H.board(K, "LUCKY HERBS 药", -5.6, 11.4, 34.6, 3.8, 26, { board = "#1f5a3b", rim = GOLD, ink = "#ffe08a", glow = true, out = 1.4 })
	-- stair tower
	on(K, "paint", "#e2e2e2")
	bx(K, 12, 22, 0.4, 57.6, -28.6, -26, { skip = "kt" })
	bx(K, 12, 22, 54, 57.6, -26, -16, { skip = "ft" })
	H.door(K, 17, 0.4, 5, 8.4, 28.6, { leaf = "#a3231d", frame = CREAM, transom = false })
	on(K, "trim", CREAM)
	frame(K, rect(17, 13, 4.4, 40), 0.9, 28.6, 0.9)
	for i = 0, 4 do
		on(K, "lit", if i % 2 == 0 then "#ffe2b0" else "#ffd488")
		qF(K, 14.8, 19.2, 13 + i * 8, 21 + i * 8, -28.8)
		on(K, "trim", CREAM)
		if i > 0 then
			bx(K, 14.8, 19.2, 12.4 + i * 8, 13.6 + i * 8, -29.2, -28.6, { skip = "klr", bottom = true })
		end
	end
	H.croof(K, 17, 58.4, -22.3, 12.4, 15, 5.4, { tw = 0, td = 2.6, lift = 1.4, ext = 0.3, tip = 0.6, bw = 10, bd = 12.6, ribs = 2.8 })
	-- balconies
	for i = 0, 3 do
		local y = 16.4 + i * 9.6
		if i > 0 then
			H.balcony(K, -6, y, 33.6, 26, { d = 3.9, style = if i % 2 == 1 then "bars" else "panel", rail = if i % 2 == 1 then "#2f6b45" else "#ffffff", layer = if i % 2 == 1 then "trim" else "paint", floor = CREAM, n = 9, h = 3.2, cap = CREAM })
		else
			y = 17.4
		end
		H.win(K, -16.4, y + 0.6, 6.4, 6, 26, { frame = "#2f6b45", mv = 1, mh = 1, t = 0.6 })
		H.win(K, 4.4, y + 0.6, 6.4, 6, 26, { frame = "#2f6b45", mv = 1, mh = 1, t = 0.6 })
		if i > 0 then
			H.door(K, -6, y, 4.6, 7.2, 26, { leaf = "#7a4a30", frame = "#2f6b45", glass = true, t = 0.6 })
		else
			H.win(K, -6, y + 0.6, 6.4, 6, 26, { frame = "#2f6b45", mv = 1, mh = 1, t = 0.6 })
		end
	end
	H.laundry(K, V(-22, 33.2, -28.9), V(-9, 33.2, -28.9), 4)
	H.laundry(K, V(-4, 52.4, -28.9), V(10, 52.4, -28.9), 5)
	H.wallac(K, 9.8, 40, 26)
	H.blade(K, "药", -21, 15.4, 5, 7, 26.4, { board = "#14402a", rim = "#4dff9a", ink = "#c8ffdc" })
	H.flat(K, -24, 24, -26, 29.6, 54, { ph = 2.4, roof = "#8b8076", cope = CREAM, ox = 0 })
	H.hut(K, -8, 54, 12, 16, 14, 7.6, { wall = "#dcdcdc", roof = "#7a3b2c" })
	H.tank(K, 12, 54, 16, 4, 5.4, { leg = 2, color = "#a9b0b4", roof = "#7d858a", band = "#8b9398" })
	H.ac(K, -14, 54, -8, 1)
	H.vent(K, 4, 54, 2, 3)
	H.back(K, 48, 29.6, { ys = { 16.8, 26.4, 36, 45.6 }, n = 3, top = 54 })
end

-- Pearl Arcade: Canton-style arcade with five arches, tall shuttered windows and a curved gable; pavilion at the back.
function M.CT_Shop_E(K)
	K:size(64, 60, 46)
	K.tints = { "#e3a899", "#f1e3c4", "#b4cdb8", "#e6cf8e", "#9dbdb8" }
	H.slab(K, 64, 60, "#b5aa9a")
	on(K, "trim", "#d8ccb4")
	bx(K, -32, 32, 0.4, 14, -19.6, 29.6, { skip = "t" })
	on(K, "paint", "#ffffff")
	local bays = {}
	for i = -2, 2 do
		table.insert(bays, { i * 12.6, 9.4, 11.4, 3.6 })
	end
	H.arcade(K, -32, 32, 0.4, 14, 27.4, 1.8, bays, { n = 5 })
	for _, s in { "l", "r" } do
		side(K, s, function()
			local u = if s == "l" then 27.4 else -27.4
			qF(K, min(u, u - (if s == "l" then 7.8 else -7.8)), max(u, u - (if s == "l" then 7.8 else -7.8)), 0.4, 14, -32)
		end)
	end
	bx(K, -32, 32, 14, 36, -27.4, 29.6, { skip = "t", bottom = true })
	for i, b in bays do
		local n = ({ "SILK", "TEA", nil, "JADE", "FANS" })[i]
		if i == 3 then
			H.door(K, 0, 0.4, 8.6, 9.4, 19.6, { double = true, glass = true, leaf = "#2f6b45", frame = GOLD, transom = true })
		else
			H.shop(K, b[1], 0.4, 10.6, 8.6, 19.6, { n = 2, door = { [if i < 3 then 2 else 1] = true }, frame = ({ RED, TEAL, RED, "#7a4a30", "#6b4a86" })[i], goods = GOODS })
			H.board(K, n, b[1], 9.8, 10, 2.6, 19.6, { board = ({ RED, TEAL, RED, "#7a4a30", "#6b4a86" })[i], ink = "#fff0c8", glow = true })
		end
		H.lantern(K, b[1], 9.4, -24, 1.2, { plain = true })
	end
	on(K, "trim", CREAM)
	for i = 0, 5 do
		local x = math.clamp(-31.5 + i * 12.6, -31.2, 31.2)
		bx(K, x - 0.8, x + 0.8, 0.4, 34, -28.1, -27.4, { skip = "kt" })
	end
	bx(K, -32, 32, 14, 15.4, -28.8, -27.4, { skip = "k", bottom = true })
	bx(K, -32, 32, 34, 36, -29, -27.4, { skip = "k", bottom = true })
	bx(K, -32, 32, 36, 36.9, -29.8, -26.4, { bottom = true })
	for i, b in bays do
		H.win(K, b[1], 18.4, 4.2, 12, 27.4, { arch = 1.6, n = 4, frame = CREAM, mv = 1, mh = 3, shut = "#2f6b45", sill = CREAM, sw = 1.9 })
	end
	H.board(K, "PEARL ARCADE", 0, 14.8, 24, 3, 28.8, { board = "#8a1c17", rim = GOLD, glow = true })
	-- curved gable and balustrade
	on(K, "paint", "#ffffff")
	local g = { { 13, 36.9 }, { -13, 36.9 }, { -13, 38.6 }, { -9.6, 39.4 }, { -8, 42 }, { -5, 44.8 }, { 0, 45.8 }, { 5, 44.8 }, { 8, 42 }, { 9.6, 39.4 }, { 13, 38.6 } }
	pane(K, { { 8, 36.9 }, { -8, 36.9 }, { -8, 42 }, { -5, 44.8 }, { 0, 45.8 }, { 5, 44.8 }, { 8, 42 } }, -28)
	pane(K, { { -8, 36.9 }, { -13, 36.9 }, { -13, 38.6 }, { -9.6, 39.4 } }, -28)
	pane(K, { { -8, 36.9 }, { -9.6, 39.4 }, { -8, 42 } }, -28)
	pane(K, { { 13, 36.9 }, { 8, 36.9 }, { 9.6, 39.4 }, { 13, 38.6 } }, -28)
	pane(K, { { 8, 36.9 }, { 8, 42 }, { 9.6, 39.4 } }, -28)
	side(K, "k", function()
		pane(K, { { 8, 36.9 }, { -8, 36.9 }, { -8, 42 }, { -5, 44.8 }, { 0, 45.8 }, { 5, 44.8 }, { 8, 42 } }, 27)
		pane(K, { { -8, 36.9 }, { -13, 36.9 }, { -13, 38.6 }, { -9.6, 39.4 } }, 27)
		pane(K, { { 13, 36.9 }, { 8, 36.9 }, { 9.6, 39.4 }, { 13, 38.6 } }, 27)
	end)
	on(K, "trim", CREAM)
	frame(K, g, 0.9, 27, 1.7, { open = true })
	H.win(K, 0, 0, 0, 0, 28, { loop = round(0, 41, 2.6, 10), frame = GOLD, lit = "#ffc873" })
	K:sign("福", 0, 41, -28.6, 3.6, 3.6, "f", { ink = "#b3261e", glow = true })
	on(K, "trim", CREAM)
	for _, s in { -1, 1 } do
		bx(K, min(s * 13.6, s * 31), max(s * 13.6, s * 31), 39.4, 40.2, -28.4, -27, { bottom = true })
		for i = 0, 5 do
			local x = s * (14.8 + i * 3.1)
			bx(K, x - 0.45, x + 0.45, 36.9, 39.4, -28.1, -27.3, { skip = "t" })
		end
		bx(K, min(s * 30.4, s * 32), max(s * 30.4, s * 32), 36.9, 41.4, -28.6, -26.8, {})
		K:cyl(s * 31.2, 41.4, -27.7, 0.5, 1.8, 6, { r2 = 1 })
	end
	H.flat(K, -32, 32, -26.4, 29.6, 36, { ph = 1.6, roof = "#9b8f82", cope = CREAM, ox = 0 })
	on(K, "trim", "#9a2b22")
	bx(K, -11, 11, 36, 41, 6, 22, { skip = "t" })
	side(K, "f", function()
		H.win(K, 0, 37.4, 17, 2.8, -6, { frame = CREAM, mv = 4, t = 0.6, out = 0.5 })
	end)
	H.croof(K, 0, 41.4, 14, 28, 22, 4.6, { tw = 12, lift = 1.8, ext = 0.8, bw = 22, bd = 16, ribs = 3.2, crown = 1 })
	H.ac(K, -22, 36, 10, 1.1)
	H.ac(K, 23, 36, 14, 1)
	H.vent(K, -20, 36, -8, 3)
	H.back(K, 64, 29.6, { ys = { 17.4, 26.4 }, n = 4, top = 36 })
end

-- Bakery: brick-red front with a stepped tiled gable, a moon-gate door and a canted jade bay.
function M.CT_Shop_F(K)
	K:size(40, 60, 44)
	K.tints = { "#b8584a", "#8f9ba0", "#e2b48a", "#7f9f8c", "#d8c49a" }
	H.slab(K, 40, 60, "#a89f92")
	on(K, "trim", "#d8ccb4")
	bx(K, -20, 20, 0.4, 12.4, -27, 29.6, { skip = "t" })
	bx(K, -20, 20, 12.4, 13.6, -28, 29.6, { bottom = true })
	on(K, "paint", "#ffffff")
	bx(K, -20, 20, 13.6, 33, -27, 29.6, { skip = "t" })
	-- shop window and moon gate
	H.shop(K, 6.6, 0.4, 23, 9.4, 27, { n = 3, frame = "#7a3b22", kick = "#b8584a", goods = { "#e9b872", "#c98a4b", "#f4e6c8", "#e0a93a" } })
	H.awning(K, 6.6, 8.4, 25, 27, { c1 = "#e0a93a", c2 = "#fbf3dd", n = 9, d = 4.6, h = 2.8 })
	local mg = arch(-12.4, 0.4, 9, 9.8, 8, 5.4)
	on(K, "trim", "#7d1f18")
	frame(K, round(-12.4, 5.6, 4.7, 12), 1, 27, 1)
	pane(K, round(-12.4, 5.6, 4.7, 12), -27.2, "#4a1c14")
	H.door(K, -12.4, 0.5, 4.6, 8, 27.3, { leaf = "#c8372b", frame = GOLD, t = 0.5, out = 0.4, glass = true })
	-- canted bay over two floors
	local o = { { -8, -27 }, { -5.4, -30.6 }, { 5.4, -30.6 }, { 8, -27 } }
	for f = 0, 1 do
		local y = 15.4 + f * 8.6
		on(K, "trim", JADE)
		K:prism(o, y - 0.6, y + 2.6, { bottom = true })
		on(K, "trim", CREAM)
		K:prism({ { -8.6, -27 }, { -5.7, -31.1 }, { 5.7, -31.1 }, { 8.6, -27 } }, y + 2.4, y + 3, { bottom = true })
		K:prism({ { -8.6, -27 }, { -5.7, -31.1 }, { 5.7, -31.1 }, { 8.6, -27 } }, y + 7.4, y + 8, { bottom = true })
		for j = 0, 3 do
			local x = -5.1 + j * 3.4
			bx(K, x - 0.35, x + 0.35, y + 3, y + 7.4, -30.6, -30, { skip = "tk" })
		end
		on(K, "lit", glow(K))
		K:prism({ { -7.6, -27 }, { -5.1, -30.2 }, { 5.1, -30.2 }, { 7.6, -27 } }, y + 3, y + 7.4, { noTop = true })
	end
	on(K, "trim", JADE)
	K:prism({ { -9, -27 }, { -6, -31.6 }, { 6, -31.6 }, { 9, -27 } }, 32, 34, { scale = 0.55, about = { 0, -27 }, bottom = true })
	for _, x in { -14.4, 14.4 } do
		H.win(K, x, 17, 4.4, 5.6, 27, { frame = CREAM, mv = 1, mh = 1, sill = CREAM, head = JADE })
		H.win(K, x, 25.6, 4.4, 5.4, 27, { frame = CREAM, mv = 1, mh = 1, sill = CREAM, head = JADE })
	end
	H.board(K, "福 FORTUNE BAKERY", 6.4, 12.1, 25, 3, 28, { board = "#7d1f18", rim = GOLD, glow = true })
	-- stepped gable with tiled caps
	for i, p in { { 20, 33, 35.4 }, { 14, 35.4, 38.6 }, { 8, 38.6, 41.8 } } do
		on(K, "paint", "#ffffff")
		bx(K, -p[1], p[1], p[2] - (if i == 1 then 0 else 1), p[3], -27, -25.4, { skip = "t" })
		local q = ({ 14, 8, 0 })[i]
		for _, s in { -1, 1 } do
			if i < 3 then
				on(K, "trim", "#4b4a4c")
				bx(K, min(s * p[1], s * q), max(s * p[1], s * q), p[3], p[3] + 1, -28, -24.6, { bottom = true })
			end
		end
	end
	on(K, "trim", "#4b4a4c")
	bx(K, -8.8, 8.8, 41.8, 42.8, -28.2, -24.4, { bottom = true })
	K:color(GOLD)
	bx(K, -1.4, 1.4, 42.8, 44.4, -27.2, -25.4, { taper = 0.6 })
	H.win(K, 0, 0, 0, 0, 27, { loop = round(0, 37.4, 2.3, 8), frame = GOLD, lit = "#ffc873" })
	-- pitched tiled roof behind the gable
	H.flat(K, -20, 20, -25.4, 29.6, 33, { ph = 1.6, roof = "#8b8076", cope = "#4b4a4c", ox = 0 })
	H.hut(K, 8, 33, 14, 14, 12, 7, { wall = "#dcdcdc", roof = "#4b4a4c" })
	H.ac(K, -9, 33, 6, 1.1)
	H.vent(K, -12, 33, 20, 5, 1.2)
	H.vent(K, -7, 33, 21, 4, 0.8)
	H.back(K, 40, 29.6, { ys = { 16.4, 24.6 }, n = 3, top = 33 })
end

-- Runs fn(m) on the two street walls of a corner building: -Z and +X. +m points towards the street corner.
local function streets(K, fn)
	for _, s in { "f", "r" } do
		side(K, s, function()
			fn(if s == "f" then 1 else -1, s)
		end)
	end
end

-- Dim sum corner: octagonal pagoda turret over a cut-off corner, tiled belts on both streets.
function M.CT_Corner_A(K)
	K:size(60, 60, 56)
	K.tints = { "#cf6a5c", "#f1e3c4", "#e6cf8e", "#b4cdb8", "#e2b48a" }
	H.slab(K, 60, 60, "#a89f92")
	local body = { { -30, -27 }, { 14, -27 }, { 27, -14 }, { 27, 29.6 }, { -30, 29.6 } }
	on(K, "trim", "#5d2a20")
	K:prism(body, 0.4, 13, { noTop = true })
	on(K, "paint", "#ffffff")
	K:prism(body, 13, 42, { noTop = true })
	streets(K, function(m, s)
		H.shop(K, m * -9, 0.4, 38, 9.6, 27, { n = 5, door = { [if s == "f" then 2 else 4] = true }, frame = if s == "f" then "#c8372b" else "#2f6b45", kick = "#5d2a20", leaf = GOLD, goods = GOODS })
		H.board(K, if s == "f" then "DIM SUM PALACE" else "JADE BUDDHA TEA 茶", m * -9, 10.3, 32, 3, 27, { board = if s == "f" then "#8a1c17" else "#1f5a3b", rim = GOLD, glow = true })
		H.eave(K, m * -8.4, 14.2, 43, 27, { d = 5, h = 2.8, ribs = 7, lift = 1.4 })
		for i = 0, 3 do
			local u = m * (-25.2 + i * 10.4)
			H.win(K, u, 19, 6, 6.4, 27, { frame = "#8a2219", mv = 2, mh = 1, flat = true })
			H.win(K, u, 29.6, 6, 6.4, 27, { frame = "#8a2219", mv = 2, mh = 1, flat = true })
		end
		H.balcony(K, m * -9.6, 28.4, 40, 27, { d = 2.9, style = "bars", rail = RED, floor = CREAM, n = 7, h = 3 })
		H.eave(K, m * -8.4, 40, 43, 23.4, { d = 8.4, h = 5, ribs = 7, lift = 1.8, wall = 27 })
	end)
	for _, p in { { 27, 0, 4 }, { 0, 0, 0 } } do
		if p[1] > 0 then
			H.blade(K, "酒\n家", -27.6, 18, 4.8, 13, 27, { board = "#1d2233", rim = "#ff3b6b", ink = "#ffe27a" })
		end
	end
	-- cut corner: double door, columns, lanterns
	K:at(CFrame.Angles(0, math.rad(-45), 0), function()
		H.door(K, 0, 0.4, 8, 9.6, 29, { double = true, leaf = "#a3231d", frame = GOLD, glass = true, t = 1, out = 1 })
		for _, s in { -1, 1 } do
			on(K, "trim", RED)
			K:cyl(s * 6.6, 0.4, -34.4, 1.1, 13, 8, { noTop = true })
			H.lantern(K, s * 4, 10, -33.4, 1.3)
		end
	end)
	local R = 8.4
	local r = R / cos(pi / 8)
	on(K, "trim", GOLD)
	K:cyl(21, 12.6, -21, r + 0.7, 1.2, 8, { bottom = true })
	on(K, "paint", "#f0f0f0")
	K:cyl(21, 13.8, -21, r, 32.6, 8, { noTop = true })
	on(K, "trim", RED)
	for _, y in { 16.4, 27.6, 38.2 } do
		K:cyl(21, y - 0.6, -21, r + 0.5, 1, 8, { bottom = true })
	end
	for _, yaw in { 45, 0, -45, -90, -135 } do
		move(K, 21, 0, -21, yaw, function()
			for i, y in { 18.6, 29.6, 40 } do
				if i == 3 or (yaw <= 0 and yaw >= -90) then
					H.win(K, 0, y, 4, if i == 3 then 4.6 else 6.8, R, { frame = "#8a2219", mv = 1, mh = 1, t = 0.6, lit = "#ffd796", flat = i == 3 })
				end
			end
		end)
	end
	H.proof(K, 21, 46.8, -21, 8, 11, 1, 6.2, { wall = R, lift = 1.8, ext = 0.8, ribs = 0, finial = 1.3 })
	-- roof
	on(K, "paint", "#ffffff")
	K:prism(body, 42, 44.4, { noTop = true })
	on(K, "trim", "#8b8076")
	K:prism({ { -28.6, -23 }, { 23, -23 }, { 23, 28.4 }, { -28.6, 28.4 } }, 41, 43, {})
	on(K, "trim", CREAM)
	bx(K, -30, 27, 43, 45, 28.2, 29.6, {})
	bx(K, -30, -28.4, 43, 45, -23.4, 28.2, {})
	H.hut(K, -14, 43, 12, 14, 12, 7.4, { wall = "#dcdcdc", roof = "#7a3b2c" })
	H.tank(K, 8, 43, 16, 4.4, 5.6, { leg = 2.6 })
	H.ac(K, -10, 43, -8, 1.1)
	H.vent(K, 4, 43, 2, 3)
	H.back(K, 54, 29.6, { ys = { 19, 29.6 }, n = 3, top = 42 })
end

-- Lotus corner: three stacked tiled eaves on both streets, a corner pavilion front, garden and pavilion on the roof.
function M.CT_Corner_B(K)
	K:size(60, 60, 48)
	K.tints = { "#f1e3c4", "#9dbdb8", "#e3a899", "#e6cf8e", "#cf6a5c" }
	H.slab(K, 60, 60, "#a89f92")
	local body = { { -30, -26.6 }, { 13, -26.6 }, { 26.6, -13 }, { 26.6, 29.6 }, { -30, 29.6 } }
	on(K, "trim", "#7a5a40")
	K:prism(body, 0.4, 2.4, { noTop = true })
	on(K, "paint", "#ffffff")
	K:prism(body, 2.4, 35, { noTop = true })
	local tile = "#b5502f"
	streets(K, function(m, s)
		local names = if s == "f" then { "LOTUS FLOWERS", "RED CRANE CDS" } else { "KITE SHOP", "茶 & CAKES" }
		for i = 0, 1 do
			local u = m * (-19.4 + i * 21)
			local c = if s == "f" then ({ "#8a4f7d", "#23262e" })[i + 1] else ({ "#2f6b8a", "#7a4a30" })[i + 1]
			H.shop(K, u, 0.4, 18, 8.6, 26.6, { n = 3, door = { [2 + (if i == 0 then 1 else -1)] = true }, frame = c, leaf = "#f0e2c2", goods = GOODS })
			H.board(K, names[i + 1], u, 9.8, 18, 2.6, 26.6, { board = c, ink = "#ffe9a8", glow = true, out = 1.2 })
		end
		H.eave(K, m * -9, 13.2, 41.8, 26.6, { d = 5.6, h = 3, ribs = 5.4, lift = 1.8, tile = tile, rim = CREAM, soffit = "#5a3324" })
		for i = 0, 3 do
			H.win(K, m * (-25 + i * 10.4), 17.6, 5.4, 5, 26.6, { frame = "#5a3324", mv = 2, mh = 1, sill = CREAM })
		end
		H.eave(K, m * -9, 24.2, 41.8, 26.6, { d = 4.6, h = 2.6, ribs = 5.4, lift = 1.6, tile = tile, rim = CREAM, soffit = "#5a3324" })
		for i = 0, 3 do
			H.win(K, m * (-25 + i * 10.4), 28.4, 5.4, 4.4, 26.6, { frame = "#5a3324", mv = 2, mh = 1, flat = true })
		end
		on(K, "trim", CREAM)
		bx(K, min(m * -30, m * 13.4), max(m * -30, m * 13.4), 34.4, 36.4, -27.6, -26.6, { skip = "k", bottom = true })
	end)
	K:at(CFrame.Angles(0, math.rad(-45), 0), function()
		local at = 28
		H.door(K, 0, 0.4, 8.4, 8.6, at, { double = true, leaf = "#2f6b45", frame = CREAM, glass = true, t = 1, out = 1 })
		H.board(K, "LOTUS 市场", 0, 10, 14, 3.2, at, { board = "#8a1c17", rim = GOLD, glow = true, out = 1.4 })
		H.eave(K, 0, 14, 21, at - 1, { d = 9, h = 4, ribs = 4, lift = 2.6, tile = tile, rim = CREAM, soffit = "#5a3324", wall = at })
		for _, s in { -1, 1 } do
			on(K, "trim", "#5a3324")
			K:cyl(s * 7.2, 0.4, -34.6, 0.9, 12.8, 8, { noTop = true })
			H.lantern(K, s * 6.4, 9, -36.2, 1.2)
		end
		H.win(K, 0, 0, 0, 0, at, { loop = round(0, 21.4, 2.6, 10), frame = "#5a3324", lit = "#ffc873" })
		H.eave(K, 0, 25, 20, at - 1, { d = 7, h = 3.4, ribs = 4, lift = 2.2, tile = tile, rim = CREAM, soffit = "#5a3324", wall = at })
		H.win(K, 0, 29, 10, 4, at, { frame = "#5a3324", mv = 4, mh = 1, lit = "#ffd796" })
		on(K, "trim", CREAM)
		bx(K, -10.2, 10.2, 34.4, 37.4, -at - 1.2, -at + 0.6, { bottom = true })
		H.board(K, "福", 0, 34, 4.4, 4.4, at + 1.2, { board = "#a3231d", rim = GOLD, glow = true })
	end)
	-- roof garden
	on(K, "trim", "#a58d72")
	K:prism(body, 35, 35.05, {})
	on(K, "paint", "#ffffff")
	bx(K, -30, 26.6, 35, 37, 28.4, 29.6, {})
	bx(K, -30, -28.8, 35, 37, -26.6, 28.4, {})
	on(K, "trim", "#8a5a3a")
	bx(K, -27, -10, 35, 37, 4, 26, { top = "#5f8a3c" })
	bx(K, -27, -16, 35, 37, -20, 0, { top = "#5f8a3c" })
	on(K, "trim", "#5f8a3c")
	K:blob(-21, 42.4, 20, 5, 4, 5, 3)
	K:blob(-15, 39, 9, 3, 2.6, 3, 5)
	K:blob(-22, 40.6, -12, 4, 3.4, 4, 8)
	K:color("#6b4a34")
	K:cyl(-21, 36.8, 20, 0.6, 3, 5, { noTop = true })
	K:cyl(-22, 36.8, -12, 0.6, 2, 5, { noTop = true })
	for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		on(K, "trim", RED)
		K:cyl(8 + a[1] * 6, 35, 8 + a[2] * 6, 0.7, 6.4, 6, { noTop = true })
	end
	H.croof(K, 8, 42, 8, 18, 18, 5, { tw = 0, td = 0, lift = 2, ext = 0.8, tile = tile, rim = CREAM, hip = CREAM, bw = 12, bd = 12, ribs = 3, soffit = "#5a3324" })
	on(K, "trim", GOLD)
	K:cyl(8, 46.6, 8, 0.8, 2, 6, { r2 = 0.2 })
	H.lantern(K, 8, 40, 8, 1.3)
	H.ac(K, 18, 35, 24, 1)
	H.back(K, 54, 29.6, { ys = { 16, 26 }, n = 4, top = 35 })
end

-- Neon hotel: columned podium with a big tiled eave, tower with framed window columns, giant blade sign, pagoda crown.
function M.CT_Hotel(K)
	K:size(70, 70, 120)
	K.tints = { "#b8453c", "#e6cf8e", "#f1e3c4", "#5f9a94", "#d98a6a" }
	H.slab(K, 70, 70, "#a89f92")
	on(K, "trim", "#5d2a20")
	bx(K, -32, 32, 0.4, 3, -28, 32, {})
	on(K, "trim", CREAM)
	bx(K, -31, 31, 3, 25, -27, 31, { skip = "t" })
	-- entrance
	on(K, "trim", "#cfc6b4")
	bx(K, -12, 12, 0.4, 1.2, -35, -28, { skip = "k" })
	bx(K, -11, 11, 1.2, 2, -33.6, -28, { skip = "k" })
	H.door(K, -5, 2, 7.6, 10, 28, { double = true, glass = true, leaf = "#8a1c17", frame = GOLD, t = 1 })
	H.door(K, 5, 2, 7.6, 10, 28, { double = true, glass = true, leaf = "#8a1c17", frame = GOLD, t = 1 })
	for _, x in { -26, -10.4, 10.4, 26 } do
		on(K, "trim", "#cfc6b4")
		K:cyl(x, 0.4, -31.4, 1.9, 1.6, 8)
		K:color(RED)
		K:cyl(x, 2, -31.4, 1.3, 20.6, 8, { noTop = true })
	end
	on(K, "trim", "#8a2219")
	bx(K, -28, 28, 20.4, 23, -32.4, -30.4, { bottom = true })
	H.board(K, "GOLDEN DRAGON 酒家", 0, 14.4, 40, 5, 28, { board = "#1d1a24", rim = "#ffb52e", rimLayer = "neon", rw = 0.6, ink = "#ffd76a", glow = true, out = 1.2 })
	for _, s in { -1, 1 } do
		H.win(K, s * 19, 4.4, 12, 7.6, 27, { frame = "#8a2219", mv = 3, mh = 1, t = 0.9, sill = GOLD, lit = "#ffe2b0" })
		H.lantern(K, s * 18.2, 11.6, -31.4, 2)
	end
	for _, s in { "l", "r", "k" } do
		side(K, s, function()
			for i = -1, 1 do
				if not (s == "k" and i == 0) then
					H.win(K, i * 18.5 + (if s == "l" then -2 elseif s == "r" then 2 else 0), 5, 10, 13, 31, { frame = "#8a2219", mv = 2, mh = 2, t = 0.9, flat = true, out = 0.8, lit = "#ffe2b0" })
				else
					H.door(K, 0, 3, 8, 9, 31, { double = true, leaf = "#4b5560", frame = "#8c9298" })
				end
			end
		end)
	end
	H.croof(K, 0, 24, 0, 70, 70, 6, { tw = 48, td = 48, lift = 3, ext = 0.6, bw = 62, bd = 62, tile = TEAL2, ribs = 7.5, rw = 0.8, rh = 0.8, f = 1.4, hw = 1.4 })
	-- tower
	on(K, "paint", "#ffffff")
	bx(K, -23, 23, 25, 96, -23, 23, { skip = "t" })
	on(K, "trim", CREAM)
	tube(K, -24.2, 24.2, -24.2, 24.2, 94, 97, 2, { bottom = true })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			for i = -1, 1 do
				local u = i * 13.4
				if s == "f" then
					u = -15.6 + (i + 1) * 11.6
				end
				local w = if s == "f" then 7.6 else 8.6
				on(K, "trim", CREAM)
				frame(K, rect(u, 33, w, 58), 1, 23, 1.2)
				for j = 0, 6 do
					local y = 33 + j * 8.3
					on(K, "lit", glow(K))
					qF(K, u - w / 2, u + w / 2, y, y + 8.2, -23.4)
					on(K, "trim", if j % 2 == 0 then "#8a2219" else JADE)
					if j > 0 then
						bx(K, u - w / 2, u + w / 2, y - 1.4, y + 1.2, -23.9, -23, { skip = "klr" })
					end
				end
				on(K, "trim", CREAM)
				qF(K, u - 0.3, u + 0.3, 33, 91, -23.8)
			end
		end)
	end
	-- neon edges, moon badge and blade
	on(K, "neon", "#ff4a3d")
	for _, a in { { -1, -1 }, { 1, 1 }, { -1, 1 } } do
		bx(K, a[1] * 23.2 - 0.5, a[1] * 23.2 + 0.5, 31, 94, a[2] * 23.2 - 0.5, a[2] * 23.2 + 0.5, { skip = "t" })
	end
	H.blade(K, "H\nO\nT\nE\nL", 18.6, 38, 11, 54, 23, { board = "#1d1a24", rim = "#ffb52e", ink = "#ffe9a8", th = 3, gap = 0.6 })
	-- crown
	H.croof(K, 0, 97, 0, 58, 58, 5.6, { tw = 32, td = 32, lift = 3, ext = 1.2, bw = 46, bd = 46, tile = TEAL2, ribs = 7.5, rw = 0.8, rh = 0.8, f = 1.3, hw = 1.4 })
	on(K, "trim", CREAM)
	bx(K, -14.4, 14.4, 98, 107.6, -14.4, 14.4, { skip = "t" })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			H.win(K, 0, 103.6, 22, 2.8, 14.4, { frame = RED, mv = 5, t = 0.8, lit = "#ffc873" })
		end)
	end
	H.croof(K, 0, 107.6, 0, 40, 40, 8.6, { tw = 0, td = 0, lift = 3, ext = 1.2, bw = 28.8, bd = 28.8, tile = TEAL2, ribs = 6.4, rw = 0.8, rh = 0.8, f = 1.2, hw = 1.4 })
	on(K, "neon", "#ffb52e")
	K:cyl(0, 115.8, 0, 1.6, 2.4, 6, { r2 = 0.5 })
	K:cyl(0, 118.2, 0, 0.5, 4, 5, { r2 = 0.05, noTop = true })
end

-- Market hall: two-tier roof with a clerestory, gate roof in the middle, six stalls under the front eaves.
function M.CT_Market(K)
	K:size(140, 90, 34)
	K.tints = { "#cf6a5c", "#f1e3c4", "#e2b48a", "#9dbdb8" }
	H.slab(K, 140, 90, "#b0a698")
	on(K, "trim", "#7a5a40")
	bx(K, -66, 66, 0.4, 3, -26.6, 41.6, {})
	on(K, "paint", "#ffffff")
	bx(K, -65.4, 65.4, 3, 14.2, -26, 41, { skip = "t" })
	-- front: posts, beam, wide doors, sign
	for i = 0, 7 do
		local x = ({ -64, -46, -28, -11, 11, 28, 46, 64 })[i + 1]
		on(K, "trim", "#cfc6b4")
		K:cyl(x, 0.4, -40, 1.5, 1.2, 8)
		K:color(RED)
		K:cyl(x, 1.6, -40, 1.05, if abs(x) == 11 then 18 else 12, 8, { noTop = true })
	end
	on(K, "trim", "#8a2219")
	bx(K, -65, -11, 11.6, 13.4, -40.8, -39.2, { skip = "lr", bottom = true })
	bx(K, 11, 65, 11.6, 13.4, -40.8, -39.2, { skip = "lr", bottom = true })
	H.shop(K, 0, 0.4, 19, 13, 26.6, { n = 4, door = { [2] = true, [3] = true }, frame = "#8a2219", kick = WOOD, leaf = GOLD, tr = 0.7 })
	local sx = { -55, -37, -20, 20, 37, 55 }
	local words = { "FISH", "FRUIT", "SPICE", "TEA 茶", "NOODLES 面", "ROAST DUCK" }
	local boards = { "#2f6b8a", "#4a7c38", "#c96a2b", "#2f6b45", "#b3261e", "#7a3b22" }
	local goods = { { "#9fb8c4", "#c4d4da", "#e39a86" }, { "#e4572e", "#f2c14e", "#7fb34a" }, { "#c96a2b", "#e0a93a", "#8f3a22" }, { "#6f8f4a", "#4f7a3a", "#a98a5a" }, { "#f0ddb0", "#e6c887", "#d9a86a" }, { "#a3512b", "#8a3b1f", "#c26a3a" } }
	for i, x in sx do
		H.win(K, x, 5.4, 12.6, 5, 26.6, { frame = "#8a2219", mv = 3, t = 0.7, lit = "#ffe2b0" })
		H.board(K, words[i], x, 11.4, 13, 2.6, 26.6, { board = boards[i], ink = "#fff0c8", glow = true })
		-- stall: counter, sloping crates
		on(K, "trim", boards[i])
		bx(K, x - 6.4, x + 6.4, 0.4, 3.2, -38.6, -33.6, { top = "#d8c49a" })
		K:color("#a57a4a")
		for j = 0, 2 do
			local cx = x - 4.2 + j * 4.2
			K:box(cx, 3.2, -36, 3.7, 1, 4.2, { top = goods[i][j + 1] })
			K:color(goods[i][j + 1])
			K:box(cx, 4.2, -36, 3.1, 0.9, 3.6, { taper = 0.55 })
			K:color("#a57a4a")
		end
		H.lantern(K, x + (if x < 0 then 9 else -9) * 0.98, 9.6, -38, 1.3, { plain = true })
		if i % 2 == 0 then
			K:color("#a57a4a")
			K:box(x + 4, 0.4, -31, 3, 2.4, 3, { top = goods[i][1], yaw = 12 })
		end
	end
	-- sides and back
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			for i = 0, 4 do
				if i ~= 2 then
					H.win(K, m * (-18 + i * 12.8), 6, 7, 7, 65.4, { frame = "#8a2219", mv = 2, mh = 1, sill = CREAM })
				end
			end
			H.door(K, m * 7.6, 0.4, 7, 10, 66, { double = true, leaf = "#2f6b45", frame = CREAM })
		end)
	end
	side(K, "k", function()
		for i = -1, 1 do
			on(K, "trim", "#8c9298")
			frame(K, rect(i * 24, 3.4, 13, 9.6), 0.8, 41, 1.2)
			for j = 0, 3 do
				qF(K, i * 24 - 6.5, i * 24 + 6.5, 3.5 + j * 2.4, 5.6 + j * 2.4, -41.3, "#a9b0b5")
			end
		end
		on(K, "trim", "#8b8076")
		bx(K, -34, 34, 0.4, 3.4, -44.6, -41.6, { skip = "k" })
		H.win(K, -50, 6, 7, 6, 41, { flat = true, frame = "#8a2219", mv = 2 })
		H.win(K, 50, 6, 7, 6, 41, { flat = true, frame = "#8a2219", mv = 2 })
	end)
	-- roof
	H.croof(K, 0, 14.4, -0.4, 138, 90, 8, { tw = 88, td = 34, lift = 2.6, ext = 0.8, bw = 130, bd = 80, ribs = 5.8, rw = 0.9, rh = 0.9, f = 1.2, hw = 1.4, hh = 1 })
	on(K, "trim", CREAM)
	bx(K, -42, 42, 20, 26, -15.4, 14.6, { skip = "t" })
	for _, s in { "f", "k" } do
		side(K, s, function()
			for i = -3, 3 do
				if not (s == "f" and i == 0) then
					H.win(K, i * 11.6, 23.1, 9, 2.4, if s == "f" then 15.4 else 14.6, { frame = RED, mv = 2, t = 0.5, out = 0.5, lit = "#ffd796" })
				end
			end
		end)
	end
	H.croof(K, 0, 26, -0.4, 96, 42, 7, { tw = 60, lift = 2.4, ext = 1, bw = 84, bd = 30, ribs = 5.8, rw = 0.9, rh = 0.9, f = 1.1, hw = 1.4, hh = 1, crown = 1.6 })
	-- gate
	on(K, "trim", "#8a2219")
	bx(K, -13, 13, 13.4, 21.4, -41, -24, { skip = "t", bottom = true })
	H.board(K, "市场  MARKET", 0, 16, 23, 4.8, 41, { board = "#6b1712", rim = GOLD, ink = "#ffd76a", glow = true })
	H.croof(K, 0, 21.8, -34, 32, 21, 6.4, { tw = 14, lift = 2.6, ext = 0.9, bw = 26, bd = 14, ribs = 4, f = 1, crown = 1.3 })
	for _, x in { -7, 7 } do
		H.lantern(K, x, 10.4, -38, 1.7)
	end
end

-- Temple: walled courtyard with a gatehouse, side halls, incense burner and a double-roofed main hall on a terrace.
function M.CT_Temple(K)
	K:size(120, 120, 50)
	K.tints = { "#b8402f", "#d8b45a", "#a94a32", "#e6cf8e" }
	local TILE, STONE = "#d08a24", "#d3cabb"
	H.slab(K, 120, 120, "#b8ac98")
	on(K, "trim", "#d6cab4")
	bx(K, -7, 7, 0.4, 0.7, -60, 4, {})
	bx(K, -40, -7, 0.4, 0.7, -21, -9, {})
	bx(K, 7, 40, 0.4, 0.7, -21, -9, {})
	-- outer wall with a tiled cap
	local function wall(x0, x1, z0, z1)
		on(K, "paint", "#ffffff")
		bx(K, x0, x1, 0.4, 9, z0, z1, { skip = "t" })
		on(K, "trim", STONE)
		bx(K, x0 - 0.3, x1 + 0.3, 0.4, 2, z0 - 0.3, z1 + 0.3, {})
		K:color(TILE)
		local along = x1 - x0 > z1 - z0
		bx(K, x0 - 1.2, x1 + 1.2, 9, 11, z0 - 1.2, z1 + 1.2, { bottom = true, taper = if along then { 1, 0.15 } else { 0.15, 1 } })
	end
	wall(-58, -17, -57, -55)
	wall(17, 58, -57, -55)
	wall(-58, 58, 56, 58)
	wall(-58, -56, -54.4, 55.4)
	wall(56, 58, -54.4, 55.4)
	for _, s in { -1, 1 } do
		local x = s * 37.5
		H.win(K, 0, 0, 0, 0, 57, { loop = round(x, 5.8, 1.9, 8), frame = GOLD, t = 0.6, lit = "#ffd796" })
	end
	-- gatehouse
	on(K, "trim", STONE)
	bx(K, -17, 17, 0.4, 1.4, -59, -43, {})
	on(K, "paint", "#ffffff")
	bx(K, -16, -6.4, 1.4, 15, -56, -45.6, { skip = "t" })
	bx(K, 6.4, 16, 1.4, 15, -56, -45.6, { skip = "t" })
	on(K, "trim", "#8a2219")
	bx(K, -16, 16, 12.4, 15, -57, -44.8, { skip = "t", bottom = true })
	for _, x in { -14.6, -7.4, 7.4, 14.6 } do
		on(K, "trim", RED)
		K:cyl(x, 1.4, -58, 0.95, 13.8, 8, { noTop = true })
	end
	for _, s in { -1, 1 } do
		H.win(K, s * 11, 5, 4, 5.4, 56, { frame = GOLD, mv = 2, mh = 2, t = 0.6, lit = "#ffd796" })
		on(K, "trim", "#7d1f18")
		bx(K, min(s * 6.4, s * 5.9), max(s * 6.4, s * 5.9), 1.4, 12.4, -55.4, -49.4, { skip = "" })
		H.lantern(K, s * 11, 10.6, -59.4, 1.5)
	end
	H.board(K, "福", 0, 11, 5.6, 3.4, 57, { board = "#1f4a6b", rim = GOLD, glow = true })
	H.croof(K, 0, 15.6, -51, 40, 20, 7, { tw = 20, lift = 2.8, ext = 1, tile = TILE, hip = JADE, rim = JADE, bw = 32, bd = 12, ribs = 4.4, crown = 1.5 })
	-- terrace, steps, balustrade
	on(K, "trim", STONE)
	bx(K, -42, 42, 0.4, 4.4, 8, 54, { top = "#c6bba6" })
	for i = 0, 3 do
		bx(K, -10, 10, 0.4, 1.4 + i, 4 + i * 1.25 - 1, 8, { skip = "k" })
	end
	local function rail(x0, x1, z0, z1)
		local along = x1 - x0 > z1 - z0
		on(K, "trim", "#efe8da")
		bx(K, x0, x1, 6.8, 7.5, z0, z1, { bottom = true })
		local n = max(1, floor((if along then x1 - x0 else z1 - z0) / 6))
		for i = 0, n do
			local x = if along then x0 + 0.5 + (x1 - x0 - 1) * i / n else (x0 + x1) / 2
			local z = if along then (z0 + z1) / 2 else z0 + 0.5 + (z1 - z0 - 1) * i / n
			K:box(x, 4.4, z, 1.1, 3.8, 1.1, {})
		end
	end
	rail(-42, -10, 8.2, 9)
	rail(10, 42, 8.2, 9)
	rail(-42, -41.2, 9.6, 54)
	rail(41.2, 42, 9.6, 54)
	-- main hall
	on(K, "paint", "#ffffff")
	bx(K, -29, 29, 4.4, 19, 19, 49, { skip = "t" })
	for i = 0, 5 do
		local x = ({ -33, -20, -7.6, 7.6, 20, 33 })[i + 1]
		on(K, "trim", STONE)
		K:cyl(x, 4.4, 13.6, 1.7, 0.9, 8)
		K:color(RED)
		K:cyl(x, 5.3, 13.6, 1.2, 13.6, 8, { noTop = true })
	end
	for _, x in { -33, 33 } do
		for _, z in { 30, 50 } do
			K:cyl(x, 4.4, z, 1.2, 14.5, 6, { noTop = true })
		end
	end
	on(K, "trim", "#1f4a6b")
	bx(K, -34, 34, 16.4, 18.6, 12.8, 14.4, { bottom = true })
	H.door(K, 0, 4.4, 9.6, 10.6, -19, { double = true, leaf = "#7d1f18", frame = GOLD, t = 1, glass = true })
	for _, s in { -1, 1 } do
		H.win(K, s * 13.8, 6.6, 8.4, 7.6, -19, { frame = "#7d1f18", mv = 3, mh = 2, lit = "#ffd796", sill = GOLD })
		H.win(K, s * 24, 6.6, 6.6, 7.6, -19, { frame = "#7d1f18", mv = 2, mh = 2, lit = "#ffd796", sill = GOLD })
		H.lantern(K, s * 13.8, 13.8, 14, 1.8)
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { 27, 41 } do
				H.win(K, if s == "l" then -u else u, 7, 7, 7, 29, { frame = "#7d1f18", mv = 3, mh = 1, flat = true })
			end
		end)
	end
	side(K, "k", function()
		for _, u in { -17, 17 } do
			H.win(K, u, 7, 9, 7, 49, { frame = "#7d1f18", mv = 3, mh = 1, flat = true })
		end
		H.door(K, 0, 4.4, 6, 9, 49, { double = true, leaf = "#7d1f18", frame = GOLD })
	end)
	H.croof(K, 0, 19, 32.5, 82, 50, 7, { tw = 50, td = 22, lift = 3.2, ext = 1, tile = TILE, hip = JADE, rim = JADE, bw = 60, bd = 32, ribs = 6, rw = 0.75, rh = 0.8, f = 1.2, hw = 1.3 })
	on(K, "trim", "#1f4a6b")
	bx(K, -24, 24, 24, 30, 22.5, 42.5, { skip = "t" })
	H.board(K, "TEMPLE", 0, 25.8, 20, 3.8, -22.5, { board = "#7d1f18", rim = GOLD, glow = true })
	for _, s in { "f", "k" } do
		side(K, s, function()
			for _, u in if s == "f" then { -17.4, 17.4 } else { -16, 0, 16 } do
				H.win(K, u, 26.6, 9.6, 2.4, if s == "f" then -22.5 else 42.5, { frame = GOLD, mv = 3, t = 0.5, out = 0.5, lit = "#ffc873" })
			end
		end)
	end
	H.croof(K, 0, 30, 32.5, 66, 38, 11, { tw = 34, lift = 3.6, ext = 1.2, tile = TILE, hip = JADE, rim = JADE, bw = 48, bd = 20, ribs = 5.4, rw = 0.75, rh = 0.8, f = 1.2, hw = 1.5, crown = 2.4 })
	on(K, "neon", "#ffc24a")
	K:blob(0, 45.6, 32.5, 1.7, 1.7, 1.7, 4, 0)
	-- side halls
	for _, s in { -1, 1 } do
		local x = s * 47
		on(K, "trim", STONE)
		K:box(x, 0.4, -15, 16, 1, 34, {})
		on(K, "paint", "#f2f2f2")
		K:box(x, 1.4, -15, 12, 9, 30, { skip = "t" })
		side(K, if s < 0 then "r" else "l", function()
			local m = if s < 0 then 1 else -1
			H.door(K, m * -15, 1.4, 5.4, 7.4, -41, { double = true, leaf = "#7d1f18", frame = GOLD, t = 0.7 })
			for _, u in { -24.6, -5.4 } do
				H.win(K, m * u, 3.6, 7, 4.6, -41, { frame = "#7d1f18", mv = 3, mh = 1, lit = "#ffd796" })
			end
		end)
		H.croof(K, x, 10.6, -15, 36, 18, 5, { yaw = 90, tw = 20, lift = 2, ext = 0.8, tile = TILE, hip = JADE, rim = JADE, bw = 30, bd = 12, crown = 1.1, ribs = 5 })
		-- stone lanterns and pines
		for _, z in { -36, 1 } do
			on(K, "trim", STONE)
			K:box(s * 11.6, 0.4, z, 2.6, 0.8, 2.6, {})
			K:box(s * 11.6, 1.2, z, 1, 2.6, 1, { skip = "t" })
			K:box(s * 11.6, 3.8, z, 2.4, 0.5, 2.4, { bottom = true })
			on(K, "night", "#ffd27a")
			K:box(s * 11.6, 4.3, z, 1.5, 1.6, 1.5, { skip = "t" })
			on(K, "trim", STONE)
			K:box(s * 11.6, 5.9, z, 3.2, 1.4, 3.2, { taper = 0.1, bottom = true })
		end
		on(K, "trim", "#6b4a34")
		K:cyl(s * 28, 0.4, -38, 1, 8, 5, { r2 = 0.6, noTop = true })
		K:color("#4f7a35")
		K:blob(s * 28, 8.6, -38, 6, 2.2, 5.4, 11)
		K:blob(s * 26, 12, -37, 4.2, 1.8, 4, 12)
		K:blob(s * 28.6, 15, -38.4, 2.8, 1.6, 2.6, 13)
	end
	-- incense burner
	on(K, "trim", "#8a6a32")
	K:cyl(0, 0.7, -15, 3.4, 0.8, 8)
	K:cyl(0, 1.5, -15, 1.6, 1.4, 8, { r2 = 2.8, noTop = true })
	K:cyl(0, 2.9, -15, 2.8, 2, 8, { r2 = 3.1, top = "#d9c9a8" })
	for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		K:box(a[1] * 1.7, 4.8, -15 + a[2] * 1.7, 0.5, 3.4, 0.5, { skip = "t" })
	end
	K:cyl(0, 8.2, -15, 3.6, 2, 8, { r2 = 0.6, bottom = true })
	K:cyl(0, 10.2, -15, 0.6, 1.2, 6, { r2 = 0.1 })
	on(K, "night", "#ff9a3d")
	K:cyl(0, 4.9, -15, 1.1, 1.2, 5, { r2 = 0.3 })
end

-- Seven-tier octagonal pagoda on a stepped terrace.
function M.CT_Pagoda(K)
	K:size(60, 60, 140)
	K.tints = { "#b8402f", "#f1e3c4", "#d8b45a", "#8fae9a" }
	K.collide = { paint = "precise", trim = "precise" }
	local STONE = "#d3cabb"
	local k8 = 1 / cos(pi / 8)
	H.slab(K, 60, 60, "#b8ac98")
	on(K, "trim", STONE)
	K:cyl(0, 0.4, 0, 27 * k8, 2, 8, { top = "#c6bba6" })
	K:cyl(0, 2.4, 0, 22 * k8, 2, 8, { top = "#c6bba6" })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			on(K, "trim", "#efe8da")
			bx(K, -5, 5, 0.4, 1.4, -29.4, -26, { skip = "k" })
			bx(K, -5, 5, 2.4, 3.4, -24, -21, { skip = "k" })
		end)
	end
	for i = 0, 7 do
		move(K, 0, 0, 0, i * 45, function()
			on(K, "trim", "#efe8da")
			local e = 25.8 * math.tan(pi / 8)
			if i % 2 == 1 then
				bx(K, -e, e, 4.6, 5.3, -26.2, -25.4, { bottom = true })
			end
			for _, s in { -1, 1 } do
				if i % 2 == 1 then
					bx(K, s * e - 0.55, s * e + 0.55, 2.4, 6, -26.4, -25.2, {})
				end
			end
		end)
	end
	local y = 4.4
	for i = 1, 7 do
		local a = 16.2 - 1.45 * (i - 1)
		local h = 17.4 - 0.75 * (i - 1)
		local wallH = h - 4.4
		local hw = a * math.tan(pi / 8)
		if i > 1 then
			on(K, "trim", CREAM)
			K:cyl(0, y - 0.6, 0, (a + 2.2) * k8, 1, 8, { bottom = true, top = "#c9b48c" })
			for j = 0, 7 do
				move(K, 0, 0, 0, j * 45, function()
					local e = (a + 2) * math.tan(pi / 8)
					on(K, "trim", RED)
					bx(K, -e, e, y + 2.2, y + 2.9, -a - 2.1, -a - 1.6, { skip = "lr", bottom = true })
					bx(K, e - 0.4, e + 0.4, y + 0.4, y + 3.3, -a - 2.2, -a - 1.4, { skip = "k" })
				end)
			end
		end
		on(K, "paint", "#ffffff")
		K:cyl(0, y, 0, a * k8, wallH + 1, 8, { noTop = true })
		for j = 0, 7 do
			move(K, 0, 0, 0, j * 45, function()
				on(K, "trim", "#8a2219")
				bx(K, hw - 0.7, hw + 0.7, y, y + wallH, -a - 0.6, -a + 0.8, { skip = "tk" })
				qF(K, -hw, hw, y + wallH - 1.8, y + wallH, -a - 0.4, "#2b5f86")
				if j % 2 == 0 then
					if i == 1 then
						H.door(K, 0, y, 6, 9.4, a, { double = true, leaf = "#7d1f18", frame = GOLD, glass = true })
					else
						H.win(K, 0, y + 0.4, hw * 0.9, wallH * 0.66, a, { flat = true, arch = nil, frame = GOLD, t = 0.5, mv = 1, bar = "#8a2219", lit = "#ffd796" })
					end
				else
					H.win(K, 0, y + wallH * 0.3, hw * 0.8, wallH * 0.36, a, { flat = true, frame = "#8a2219", t = 0.5, lit = "#ffc873" })
				end
			end)
		end
		local ry = y + wallH
		if i < 7 then
			H.proof(K, 0, ry, 0, 8, a + 7.4 - 0.3 * i, a - 0.6, 3.8, { rows = { 0, 1 }, wall = a, lift = 2.2, ext = 1.1, f = 1, hw = 1, hh = 0.7 })
		else
			H.proof(K, 0, ry, 0, 8, a + 6, 1, 10, { rows = { 0, 0.4, 1 }, wall = a, lift = 2.2, ext = 1.1, f = 1, hw = 1, hh = 0.7 })
		end
		on(K, "night", "#ffb347")
		for j = 0, if i % 2 == 1 then 7 else -1 do
			move(K, 0, 0, 0, j * 45, function()
				local e = (a + 5.2 - 0.3 * i)
				K:box(e * math.tan(pi / 8), ry - 1.6, -e, 1, 1.8, 1, { skip = "t", bottom = false, taper = 1, yaw = 22.5 })
			end)
		end
		y += h
	end
	on(K, "trim", GOLD)
	local top = y + 3.4
	K:cyl(0, top, 0, 1.6, 1.4, 8)
	K:cyl(0, top + 1.4, 0, 0.5, 9, 6, { r2 = 0.3, noTop = true })
	for i = 0, 3 do
		K:cyl(0, top + 2.4 + i * 1.7, 0, 1.9 - i * 0.35, 0.6, 8, { bottom = true })
	end
	on(K, "neon", "#ffc24a")
	K:blob(0, top + 11, 0, 1.2, 1.4, 1.2, 4, 0)
end

-- Paifang: street gate over a 48-wide road (clear opening 52.4 x 20.6).
function M.CT_Gate(K)
	K:size(80, 10, 40)
	K.tints = { "#b8402f", "#c9812f" }
	for _, x in { -37.4, -28.4, 28.4, 37.4 } do
		local big = abs(x) < 30
		on(K, "trim", "#d3cabb")
		K:box(x, -4, 0, if big then 4.4 else 4, 6, if big then 8 else 6.4, {})
		K:box(x, 2, 0, if big then 3.8 else 3.4, 1.4, if big then 5.4 else 4.6, { taper = 0.86 })
		on(K, "paint", "#ffffff")
		K:cyl(x, 3.4, 0, if big then 1.6 else 1.3, if big then 29 else 18, 10, { noTop = true })
		on(K, "trim", GOLD)
		K:cyl(x, if big then 19 else 17, 0, if big then 1.9 else 1.6, 1, 10, { bottom = true })
	end
	on(K, "trim", "#2b5f86")
	bx(K, -30, 30, 21, 23.6, -1.3, 1.3, { bottom = true })
	on(K, "trim", "#2c7a55")
	bx(K, -30, 30, 30.4, 32.6, -1.4, 1.4, { bottom = true })
	for _, s in { "f", "k" } do
		side(K, s, function()
			on(K, "trim", GOLD)
			for i = -5, 5 do
				if abs(i) ~= 0 then
					qF(K, i * 4.9 - 1.5, i * 4.9 + 1.5, 21.7, 22.9, -1.5)
				end
				qF(K, i * 4.9 - 1.5, i * 4.9 + 1.5, 31, 32, -1.6)
			end
			H.board(K, "VERANO CHINATOWN", 0, 23.6, 34, 6.8, 0, { board = "#7d1f18", rim = GOLD, rw = 0.6, ink = "#ffd76a", glow = true, out = 1.2 })
			for _, m in { -1, 1 } do
				on(K, "trim", RED)
				frame(K, rect(m * 22.4, 24.4, 8.6, 5.2), 0.7, 0, 0.6)
				qF(K, m * 22.4 - 0.3, m * 22.4 + 0.3, 24.4, 29.6, -0.4)
				qF(K, m * 22.4 - 4.3, m * 22.4 + 4.3, 26.7, 27.3, -0.4)
			end
		end)
	end
	for _, m in { -1, 1 } do
		on(K, "trim", "#2b5f86")
		bx(K, min(m * 28, m * 39), max(m * 28, m * 39), 16, 18, -1, 1, { bottom = true })
		on(K, "trim", "#7d1f18")
		bx(K, min(m * 30, m * 36), max(m * 30, m * 36), 18, 20.4, -0.7, 0.7, {})
		on(K, "trim", "#2c7a55")
		bx(K, min(m * 28, m * 39), max(m * 28, m * 39), 20.4, 22, -1.1, 1.1, { bottom = true })
		H.croof(K, m * 34, 22.6, 0, 15, 11, 4.4, { tw = 5, lift = 1.8, ext = 0.4, bw = 10, bd = 3, ribs = 3, f = 0.8, crown = 1, tip = 0.6 })
		H.lantern(K, m * 21, 18.9, 0, 1.3, { plain = true })
	end
	H.croof(K, 0, 33, 0, 66, 14, 5.4, { tw = 52, lift = 2.6, ext = 0.8, bw = 56, bd = 4, ribs = 4.2, f = 1, crown = 1.6 })
	on(K, "trim", GOLD)
	K:cyl(0, 39.4, 0, 1.3, 1.8, 8, { r2 = 0.3 })
end

-- Lantern string and a string of pennants across a road, between two poles.
function M.CT_Lanterns(K)
	K:size(76, 3, 24)
	K.collide = { trim = "none" }
	for _, s in { -1, 1 } do
		on(K, "trim", "#4b4a4c")
		K:cyl(s * 37, -4, 0, 1, 5.6, 6)
		K:color(RED)
		K:cyl(s * 37, 1.6, 0, 0.5, 21.6, 6, { noTop = true })
		K:color(GOLD)
		K:cyl(s * 37, 23.2, 0, 0.8, 1, 6, { r2 = 0.2, bottom = true })
	end
	local function rope(z, y0, sag, n, fn)
		local prev
		for i = 0, n do
			local t = i / n * 2 - 1
			local p = V(t * 36.8, y0 - sag * (1 - t * t), z)
			if prev then
				on(K, "trim", "#3a3436")
				local up = V(0, 0.22, 0)
				K:quad(p, prev, prev + up, p + up)
				K:quad(prev, p, p + up, prev + up)
				fn(i, prev, p)
			end
			prev = p
		end
	end
	rope(0.6, 21.4, 1.5, 8, function(i, a, b)
		local m = (a + b) / 2
		local r = if i % 2 == 0 then 1.25 else 1.05
		H.lantern(K, m.X, m.Y - r * 1.15, 0.6, r, { plain = true, color = if i % 2 == 0 then "#e8301f" else "#ff9a2e" })
	end)
	local cols = { "#b3261e", "#e0a93a", "#2c7a55", "#1c8288" }
	rope(-0.6, 23.4, 1.2, 6, function(i, a, b)
		for j = 0, 1 do
			local p, q = a:Lerp(b, j / 2 + 0.06), a:Lerp(b, j / 2 + 0.44)
			local d = (p + q) / 2 - V(0, 1.9, 0)
			local c = cols[(i * 2 + j) % 4 + 1]
			K:tri(q, d, p, c)
			K:tri(p, d, q, c)
		end
	end)
end

local function stallRoof(K, y, w, d, c1, c2, n)
	for _, s in { "f", "k" } do
		side(K, s, function()
			H.awning(K, 0, y, w, 0, { d = d / 2, h = 1.7, v = 0.8, c1 = c1, c2 = c2, n = n })
		end)
	end
end

-- Noodle cart.
function M.CT_Stall_A(K)
	K:size(12, 8, 10)
	on(K, "trim", "#a3231d")
	K:box(0, 1.6, 0, 9.4, 2.4, 4.4, { bottom = true, top = "#d8c49a" })
	K:color(GOLD)
	K:box(0, 3.6, 0, 9.9, 0.5, 4.9, { bottom = true, top = "#d8c49a" })
	for _, s in { -1, 1 } do
		K:color("#4b3a30")
		K:wheel(3 * s, 1.5, -2.6, 1.5, 0.5, 8)
		K:wheel(3 * s, 1.5, 2.6, 1.5, 0.5, 8)
		K:color(WOOD)
		for _, z in { -2, 2 } do
			K:box(4.4 * s, 4.1, z, 0.4, 3.6, 0.4, { skip = "t" })
		end
		K:color("#4b3a30")
		K:box(5.4 * s, 3, 0, 1.6, 0.35, 0.35, {})
	end
	stallRoof(K, 7, 11, 7, "#c8372b", "#f6e7c4", 6)
	on(K, "trim", "#c9a46a")
	for i = 0, 2 do
		K:cyl(-2.8, 4.1 + i * 0.75, 0.4, 1.15, 0.65, 8, { top = "#ecd9ae" })
	end
	K:color("#8c9298")
	K:cyl(0.6, 4.1, 0.4, 1.2, 1.5, 8, { top = "#e9dcc0" })
	K:color("#f4efe2")
	K:cyl(3, 4.1, -0.8, 0.6, 0.6, 6, { r2 = 0.8, top = "#d98b3a" })
	K:cyl(3, 4.1, 1, 0.6, 0.6, 6, { r2 = 0.8, top = "#d98b3a" })
	H.board(K, "NOODLES 面", 0, 1.9, 7.4, 1.5, 2.2, { board = "#f4e6c8", ink = "#a3231d", out = 0.25 })
	H.lantern(K, -4.2, 5.9, -3, 0.7, { plain = true })
	H.lantern(K, 4.2, 5.9, -3, 0.7, { plain = true })
end

-- Fruit and tea stall with a little tiled roof.
function M.CT_Stall_B(K)
	K:size(12, 8, 10)
	on(K, "trim", "#8a5a3a")
	K:box(0, 0, 0.6, 10.4, 2.6, 4.6, { top = "#d8c49a" })
	bx(K, -5.2, 5.2, 2.6, 4, 1.2, 2.9, { top = "#d8c49a" })
	for _, x in { -4.9, 4.9 } do
		for _, z in { -2.6, 3.2 } do
			K:color(RED)
			K:box(x, 0, z, 0.5, 7, 0.5, { skip = "t" })
		end
	end
	local cs = { "#e4572e", "#f2c14e", "#7fb34a", "#c2413b", "#e39a3b", "#8a4f7d" }
	for i = 0, 2 do
		for r = 0, 1 do
			local x, y, z = -3.3 + i * 3.3, if r == 0 then 2.6 else 4, if r == 0 then -0.4 else 2.1
			K:color("#b88a55")
			K:box(x, y, z, 2.8, 0.7, if r == 0 then 2.2 else 1.5, {})
			K:color(cs[i + r * 3 + 1])
			K:box(x, y + 0.7, z, 2.4, 0.7, if r == 0 then 1.8 else 1.2, { taper = 0.6 })
		end
	end
	H.croof(K, 0, 7.2, 0.3, 12.4, 8.4, 2.2, { tw = 6, lift = 0.9, ext = 0.3, tip = 0.4, bw = 9, bd = 5, f = 0.5, ribs = 2.6, rw = 0.3, rh = 0.35, crown = 0.5, hw = 0.5, hh = 0.4, tile = "#b5502f", rim = CREAM, hip = CREAM })
	H.board(K, "FRUIT & TEA 茶", 0, 0.5, 8, 1.6, 1.7, { board = "#2c7a55", ink = "#ffe9a8", out = 0.25 })
	H.lantern(K, 0, 5.9, -2.8, 0.75, { plain = true })
end

-- NEIGHBOURHOODS ==================================================================================================
local STONE, IRON, SLATE = "#e6dcc8", "#2e3034", "#565a60"
local ROW_TINTS = { "#9c5a45", "#b56a4e", "#7f4f40", "#c7a583", "#8b8f84", "#a8765c" }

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

-- A canted bay window: w wide, d deep, from y0 to y1; floors = list of { sill y, height }.
function H.bay(K, u, y0, y1, w, d, at, floors, o)
	o = o or {}
	on(K, o.layer or "paint", o.color or "#ffffff")
	local function out(e, a, b, opts)
		K:prism({ { u - w / 2 - e, -at }, { u - w / 2 + d - e * 0.4, -at - d - e }, { u + w / 2 - d + e * 0.4, -at - d - e }, { u + w / 2 + e, -at } }, a, b, opts or {})
	end
	out(0, y0, y1, { bottom = y0 > 1 })
	on(K, "trim", o.trim or STONE)
	for _, y in o.bands or {} do
		out(0.6, y, y + 0.9, { bottom = true })
	end
	local fw = w - 2 * d
	for _, f in floors do
		local wo = { frame = o.frame or STONE, mh = 1, t = 0.55, out = 0.5 }
		if fw > 7.5 then
			H.win(K, u - fw / 4, f[1], fw / 2 - 1.7, f[2], at + d, wo)
			H.win(K, u + fw / 4, f[1], fw / 2 - 1.7, f[2], at + d, wo)
		else
			H.win(K, u, f[1], fw - 1.8, f[2], at + d, wo)
		end
		for _, s in { -1, 1 } do
			move(K, u + s * (w / 2 - d / 2), 0, -at - d / 2, -45 * s, function()
				H.win(K, 0, f[1], d * 1.414 - 2, f[2], 0, wo)
			end)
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

-- Iron fire escape: platforms at the given heights, ladders between them.
function H.escape(K, u, ys, w, at, o)
	o = o or {}
	local d = o.d or 3
	on(K, "trim", o.color or IRON)
	local x0, x1, z = u - w / 2, u + w / 2, -at - d
	for i, y in ys do
		bx(K, x0, x1, y - 0.4, y, z, -at, { skip = "k", bottom = true })
		for _, yy in { y + 1.4, y + 2.9 } do
			bx(K, x0, x1, yy, yy + 0.35, z, z + 0.3, { skip = "lr", bottom = true })
			bx(K, x0, x0 + 0.3, yy, yy + 0.35, z, -at, { skip = "k", bottom = true })
			bx(K, x1 - 0.3, x1, yy, yy + 0.35, z, -at, { skip = "k", bottom = true })
		end
		for _, x in { x0, u - 0.15, x1 - 0.3 } do
			bx(K, x, x + 0.3, y, y + 2.9, z, z + 0.3, { skip = "t" })
		end
		local y2 = ys[i + 1]
		if y2 then
			local s = if i % 2 == 0 then 1 else -1
			local p, q = V(u - s * (w / 2 - 1), y, -at - 1.5), V(u + s * (w / 2 - 2), y2, -at - 1.5)
			K:at(CFrame.lookAt((p + q) / 2, q), function()
				K:box(0, -0.2, 0, 1.5, 0.35, (q - p).Magnitude, { bottom = true })
			end)
		end
	end
	if o.drop then
		for _, x in { x0 + 1, x0 + 2.4 } do
			bx(K, x, x + 0.25, ys[1] - o.drop, ys[1] + 2, -at - 0.8, -at - 0.55, {})
		end
		for i = 1, 3 do
			bx(K, x0 + 1.25, x0 + 2.4, ys[1] - i * o.drop / 4, ys[1] - i * o.drop / 4 + 0.25, -at - 0.8, -at - 0.55, { skip = "lr", bottom = true })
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

-- Brownstone: stoop, canted bay over two floors, heavy bracketed cornice.
function M.NB_Row_A(K)
	K:size(36, 54, 46)
	K.tints = ROW_TINTS
	H.slab(K, 36, 54, "#b9b1a4")
	on(K, "paint", "#d9d9d9")
	bx(K, -18, 18, 0.4, 5, -21, 26.6, { skip = "t" })
	K:color("#ffffff")
	bx(K, -18, 18, 5, 40, -21, 26.6, { skip = "t" })
	on(K, "trim", STONE)
	bx(K, 2, 18, 4.6, 5.6, -21.6, -21, { skip = "k", bottom = true })
	H.stoop(K, 10, 7, 5, 21, { rail = IRON })
	H.door(K, 10, 5, 5.4, 9.6, 21, { arch = true, leaf = "#2f5d50", frame = STONE, double = true, glass = true, t = 1.1, out = 1.2 })
	H.bay(K, -7.4, 0.4, 29.4, 17, 3.8, 21, { { 8, 6.8 }, { 20, 6.4 } }, { bands = { 5, 16.6, 28.6 } })
	for _, y in { 1.6 } do
		H.win(K, -7.4, y, 6, 2, 24.8, { frame = STONE, t = 0.4, out = 0.4 })
	end
	on(K, "trim", STONE)
	for i = 0, 4 do
		bx(K, -13.4 + i * 2.8, -12.6 + i * 2.8, 29.5, 31.6, -24.8, -24.1, { skip = "t" })
	end
	bx(K, -13.8, -1, 31.6, 32.3, -25, -23.8, { bottom = true })
	H.win(K, 10, 20, 4.4, 6.8, 21, { frame = STONE, mh = 1, sill = STONE, head = STONE })
	for _, x in { -13, -5, 10 } do
		H.win(K, x, 31.4, 4, 5.8, 21, { frame = STONE, mh = 1, sill = STONE, arch = 1.4, n = 4 })
	end
	H.cornice(K, 36, 40, 21, { { 1.2, 0.8, "#5b4034" }, { 1.6, 2, "#6b4c3d" }, { 0.8, 2.8, "#5b4034" } }, { n = 7, bh = 2.4, bw = 1.1, color = "#6b4c3d", back = 1 })
	H.flat(K, -18, 18, -20, 26.6, 40, { ph = 2.2, roof = "#7b7672", cope = "#8c8176", ox = 0 })
	H.hut(K, 9, 40, 14, 9, 10, 7, { wall = "#d8d8d8", roof = SLATE })
	H.vent(K, -10, 40, 4, 4)
	on(K, "paint", "#e4e4e4")
	bx(K, -18, -14, 40, 47, 10, 15, { skip = "" })
	on(K, "trim", "#a8543a")
	K:cyl(-16, 47, 11.4, 0.7, 1.6, 6)
	K:cyl(-16, 47, 13.6, 0.7, 1.6, 6)
	H.planter(K, -16, -2, -26.8, -25.4, {})
	H.back(K, 36, 26.6, { ys = { 7, 19, 30 }, n = 3, top = 40, garage = false, frame = STONE })
end

-- Federal brick house: shutters, columned doorway, slate mansard with dormers.
function M.NB_Row_B(K)
	K:size(36, 54, 44)
	K.tints = { "#a8553f", "#b9735a", "#c9b08c", "#8f9a94", "#d8cdb8", "#7f4f40" }
	H.slab(K, 36, 54, "#b9b1a4")
	on(K, "trim", "#d8ceba")
	bx(K, -18, 18, 0.4, 4, -21.5, 26.6, {})
	on(K, "paint", "#ffffff")
	bx(K, -18, 18, 4, 33, -21, 26.6, { skip = "t" })
	H.stoop(K, -10.6, 7.4, 4, 21, { rail = IRON, color = "#d8ceba" })
	H.door(K, -10.6, 4, 5, 8, 21, { leaf = "#23344d", frame = "#f3efe6", transom = true, t = 0.7 })
	on(K, "trim", "#f3efe6")
	for _, s in { -1, 1 } do
		K:cyl(-10.6 + s * 3.9, 4, -22.6, 0.65, 8.8, 8, { noTop = true })
	end
	bx(K, -15.4, -5.8, 12.8, 14, -23.6, -21, { skip = "k", bottom = true })
	extr(K, { { -5.6, 14 }, { -15.6, 14 }, { -10.6, 16.6 } }, -23.8, -21, true)
	for f, y in { 6, 17, 26 } do
		for i, x in { -10.6, 1.6, 12 } do
			if not (f == 1 and i == 1) then
				H.win(K, x, y, 3.8, if f == 3 then 4.6 else 6.6, 21, { frame = "#f3efe6", mv = 1, mh = 2, bw = 0.3, shut = "#2f4a3c", sill = "#f3efe6", head = "#f3efe6", sw = 1.8, t = 0.5 })
			end
		end
	end
	for _, x in { 1.6, 12 } do
		on(K, "trim", "#5b7f3c")
		bx(K, x - 2.6, x + 2.6, 4.8, 5.9, -22.6, -21.4, { skip = "k", bottom = true })
	end
	H.cornice(K, 36, 33, 21, { { 0.8, 0.7, "#f3efe6" }, { 1, 1.7, "#f3efe6" } }, { n = 13, bh = 0.8, bw = 0.8, color = "#f3efe6", back = 1 })
	-- mansard
	on(K, "trim", SLATE)
	K:box(0, 34.8, 2.8, 36, 7.4, 46.8, { taper = { 1, 0.84 }, top = "#7b7672", skip = "" })
	on(K, "trim", "#f3efe6")
	bx(K, -18, 18, 42.2, 43, -17.4, -16, { bottom = true })
	for _, x in { -9.4, 0, 9.4 } do
		on(K, "trim", "#f3efe6")
		bx(K, x - 2.6, x + 2.6, 35.4, 40, -20.4, -15, { skip = "k" })
		extr(K, { { x + 3.1, 40 }, { x - 3.1, 40 }, { x, 42 } }, -20.9, -15, true)
		H.win(K, x, 36, 3, 3.4, 20.4, { frame = "#f3efe6", mv = 1, mh = 1, t = 0.3, out = 0.3, bw = 0.3 })
	end
	for _, s in { -1, 1 } do
		on(K, "paint", "#e4e4e4")
		bx(K, min(s * 18, s * 15), max(s * 18, s * 15), 35, 45.4, -2, 4, {})
		on(K, "trim", "#d8ceba")
		bx(K, min(s * 18, s * 14.6), max(s * 18, s * 14.6), 45.4, 46.2, -2.4, 4.4, { bottom = true })
	end
	H.planter(K, -5, 17, -26.6, -24.8, { box = "#a8553f" })
	H.back(K, 36, 26.6, { ys = { 6.4, 17, 26 }, n = 3, top = 34, garage = false, frame = "#f3efe6" })
end

-- Romanesque house: round corner turret with a cone roof, heavy arched entrance, small gable.
function M.NB_Row_C(K)
	K:size(36, 54, 52)
	K.tints = { "#a98a6c", "#9c5a45", "#8b8f84", "#c7a583", "#6f6a78" }
	H.slab(K, 36, 54, "#b9b1a4")
	on(K, "trim", "#8d8273")
	bx(K, -18, 18, 0.4, 15, -21.4, 26.6, { skip = "" })
	for i = 0, 2 do
		on(K, "trim", "#9b9080")
		bx(K, -3, 18, 4.4 + i * 3.6, 6.2 + i * 3.6, -21.9, -21.4, { skip = "k", bottom = true })
	end
	on(K, "paint", "#ffffff")
	bx(K, -18, 18, 15, 38, -21, 26.6, { skip = "t" })
	H.stoop(K, 8, 7.6, 4, 21.4, { d = 5.6, color = "#a89c8a" })
	H.door(K, 8, 4, 6.4, 9.4, 21.9, { arch = true, leaf = "#6b2f20", frame = "#c9bda6", double = true, t = 1.6, out = 1 })
	-- turret
	local tx, R = -9.4, 6.2
	local r = R / cos(pi / 8)
	on(K, "trim", "#8d8273")
	K:cyl(tx, 0.4, -20.6, r, 14.6, 8, { noTop = true })
	on(K, "paint", "#ffffff")
	K:cyl(tx, 15, -20.6, r, 25, 8, { noTop = true })
	on(K, "trim", "#c9bda6")
	for _, y in { 14.6, 26, 39.4 } do
		K:cyl(tx, y, -20.6, r + 0.6, 1.1, 8, { bottom = true })
	end
	for _, yaw in { 45, 0, -45 } do
		move(K, tx, 0, -20.6, yaw, function()
			H.win(K, 0, 6, 3.2, 6, R, { frame = "#c9bda6", mh = 1, t = 0.5 })
			H.win(K, 0, 17.4, 3.2, 6.6, R, { frame = "#c9bda6", mh = 1, t = 0.5 })
			H.win(K, 0, 29.4, 3.2, 7.4, R, { frame = "#c9bda6", mh = 1, t = 0.5, arch = true, n = 4 })
		end)
	end
	on(K, "trim", "#4d6b66")
	K:cyl(tx, 40.5, -20.6, r + 1.2, 10.4, 8, { r2 = 0.02, bottom = true })
	on(K, "trim", GOLD)
	K:cyl(tx, 50.2, -20.6, 0.3, 2.4, 5, { r2 = 0.1 })
	K:blob(tx, 52.6, -20.6, 0.6, 0.6, 0.6, 2, 0)
	-- right side: triple arched window, gable
	for i = -1, 1 do
		H.win(K, 8 + i * 4.8, 18, 3, 6, 21, { frame = "#c9bda6", arch = true, n = 4, mh = 1, t = 0.6 })
	end
	on(K, "trim", "#c9bda6")
	bx(K, 0, 16, 16.4, 17.2, -22, -21, { skip = "k", bottom = true })
	H.win(K, 4.4, 29.4, 3.8, 6, 21, { frame = "#c9bda6", mh = 1, sill = "#c9bda6", t = 0.6 })
	H.win(K, 11.6, 29.4, 3.8, 6, 21, { frame = "#c9bda6", mh = 1, sill = "#c9bda6", t = 0.6 })
	on(K, "paint", "#ffffff")
	extr(K, { { 16, 38 }, { 0, 38 }, { 8, 46 } }, -21, -20)
	on(K, "trim", "#c9bda6")
	frame(K, { { 16, 38 }, { 0, 38 }, { 8, 46 } }, 0.9, 20, 1.7, { open = true })
	H.win(K, 0, 0, 0, 0, 21, { loop = round(8, 41, 1.5, 8), frame = "#c9bda6", t = 0.5 })
	on(K, "trim", "#4d6b66")
	K:quad(V(0, 38, 4), V(8, 46, 4), V(8, 46, -20), V(0, 38, -20))
	K:quad(V(8, 46, 4), V(16, 38, 4), V(16, 38, -20), V(8, 46, -20))
	K:tri(V(0, 38, 4), V(16, 38, 4), V(8, 46, 4), "#8d8273")
	H.flat(K, -18, 18, -20, 26.6, 38, { ph = 1.8, roof = "#7b7672", cope = "#8d8273", ox = 0 })
	on(K, "paint", "#e0e0e0")
	bx(K, 13.6, 18, 38, 48, 12, 17, {})
	on(K, "trim", "#8d8273")
	bx(K, 13.2, 18, 48, 49, 11.6, 17.4, { bottom = true })
	H.vent(K, -8, 38, 14, 3)
	H.planter(K, 14, 17.4, -26.6, -23, {})
	H.back(K, 36, 26.6, { ys = { 6.4, 18, 29 }, n = 3, top = 38, garage = false, frame = "#c9bda6" })
end

-- Tenement: four floors, iron fire escape down the middle, name plate in a big painted cornice, water tank.
function M.NB_Row_D(K)
	K:size(36, 54, 56)
	K.tints = { "#c98f5a", "#a8553f", "#7d9088", "#c9b08c", "#93624f", "#b8a13f" }
	H.slab(K, 36, 54, "#b9b1a4")
	on(K, "trim", "#6e6259")
	bx(K, -18, 18, 0.4, 13, -23, 26.6, {})
	on(K, "trim", STONE)
	bx(K, -18, 18, 12.4, 13.8, -23.8, -23, { skip = "k", bottom = true })
	on(K, "paint", "#ffffff")
	bx(K, -18, 18, 13, 48, -22.4, 26.6, { skip = "t" })
	H.stoop(K, 0, 7, 2, 23, { d = 3.6, land = 1.8 })
	H.door(K, 0, 2, 5.6, 8.4, 23, { double = true, glass = true, transom = true, leaf = "#8a3a2a", frame = STONE, t = 1.2, out = 1.2 })
	for _, s in { -1, 1 } do
		H.win(K, s * 11.4, 3.8, 7.6, 6.4, 23, { frame = STONE, mv = 1, mh = 1, sill = STONE })
		H.planter(K, min(s * 5.4, s * 17.4), max(s * 5.4, s * 17.4), -26.8, -25, { box = "#6e6259" })
	end
	for f = 0, 2 do
		local y = 16.2 + f * 11
		for _, x in { -13, -4.2, 4.2, 13 } do
			H.win(K, x, y, 4, 6.4, 22.4, { frame = STONE, mh = 1, sill = STONE, head = if abs(x) > 5 then STONE else nil, t = 0.5, arch = if f == 2 then 1.2 else nil, n = 4 })
		end
		if f > 0 then
			H.wallac(K, if f == 1 then 13 else -13, y - 0.4, 22.4)
		end
	end
	H.escape(K, 0, { 15.4, 26.4, 37.4 }, 14.6, 22.4, { drop = 7 })
	-- pilasters and cornice
	on(K, "paint", "#dcdcdc")
	for _, x in { -17, 17 } do
		bx(K, x - 1, x + 1, 13.8, 47, -23, -22.4, { skip = "k" })
	end
	H.cornice(K, 36, 47, 22.4, { { 2.6, 0.9, "#3f6f63" }, { 0.9, 2.2, "#3f6f63" }, { 0.8, 3, "#355e54" } }, { n = 9, bh = 1.6, bw = 0.9, color = "#355e54", back = 1 })
	on(K, "trim", "#3f6f63")
	extr(K, { { 7, 51.3 }, { -7, 51.3 }, { -7, 53 }, { 0, 55.6 }, { 7, 53 } }, -23.4, -21.6)
	K:sign("THE MARLOWE", 0, 52.8, -23.5, 11, 2, "f", { ink = "#f0e2c2" })
	H.flat(K, -18, 18, -21.4, 26.6, 48, { ph = 2.2, roof = "#7b7672", cope = "#8c8176", ox = 0 })
	H.tank(K, -7, 48, 10, 4.2, 6, { leg = 5 })
	H.hut(K, 9, 48, 12, 9, 10, 7, { wall = "#d8d8d8", roof = SLATE })
	H.vent(K, 8, 48, -6, 3)
	H.back(K, 36, 26.6, { ys = { 16.2, 27.2, 38.2 }, n = 3, top = 48, frame = STONE })
end

-- Dutch gable house: white stepped gable with a hoist beam, tall windows, flower boxes.
function M.NB_Row_E(K)
	K:size(36, 54, 50)
	K.tints = { "#6f8a9a", "#c98f5a", "#a8553f", "#d9c08a", "#8fa58a", "#c98a86" }
	local W = "#f3efe6"
	H.slab(K, 36, 54, "#b9b1a4")
	on(K, "trim", "#4b4f57")
	bx(K, -18, 18, 0.4, 3, -21.6, 26.6, {})
	on(K, "paint", "#ffffff")
	bx(K, -18, 18, 3, 36, -21, 26.6, { skip = "t" })
	H.stoop(K, 11, 6.4, 3, 21, { d = 5, rail = IRON, color = "#8c8f94" })
	H.door(K, 11, 3, 5, 9, 21, { transom = true, leaf = "#c8963a", frame = W, t = 0.9, out = 1 })
	on(K, "trim", W)
	bx(K, 7, 15, 13, 14, -23, -21, { skip = "k", bottom = true })
	H.win(K, -6, 4.8, 15.6, 7.6, 21, { frame = W, mv = 3, mh = 1, t = 0.9 })
	on(K, "trim", "#8a5a3a")
	bx(K, -14, 2, 3, 4.2, -22.8, -21.6, { skip = "k", bottom = true })
	K:color("#5d8a3f")
	bx(K, -13.7, 1.7, 4.2, 5, -22.6, -21.6, { skip = "k" })
	for f, y in { 17.4, 27.4 } do
		for _, x in { -11.4, 0, 11.4 } do
			H.win(K, x, y, 4.4, 6.2, 21, { frame = W, mv = 1, mh = 2, bw = 0.3, t = 0.6, shut = "#39424f", sw = 2, sill = W })
			if f == 1 then
				on(K, "trim", "#d9536b")
				bx(K, x - 2.2, x + 2.2, y - 0.6, y + 0.4, -22.6, -21.8, { skip = "k", bottom = true })
			end
		end
	end
	on(K, "trim", W)
	bx(K, -18, 18, 15, 15.8, -21.8, -21, { skip = "k", bottom = true })
	bx(K, -18, 18, 35.4, 36.4, -22, -21, { skip = "k", bottom = true })
	-- gable steps
	for i, p in { { 18, 36, 38.4 }, { 14, 38.4, 41.4 }, { 10, 41.4, 44.4 }, { 6, 44.4, 47.4 } } do
		on(K, "paint", "#ffffff")
		bx(K, -p[1], p[1], p[2], p[3], -21, -19.4, { skip = "t" })
		on(K, "trim", W)
		local q = ({ 14, 10, 6, 0 })[i]
		if i < 4 then
			for _, s in { -1, 1 } do
				bx(K, min(s * p[1], s * q), max(s * p[1], s * q), p[3], p[3] + 0.8, -21.7, -18.7, { bottom = true })
			end
		else
			bx(K, -6.6, 6.6, p[3], p[3] + 0.9, -21.8, -18.6, { bottom = true })
			K:cyl(0, 48.3, -20.2, 0.8, 1.7, 6, { r2 = 0.3 })
		end
	end
	H.win(K, 0, 38, 4.4, 5, 21, { frame = W, mv = 1, arch = 1.4, n = 4, t = 0.6 })
	on(K, "trim", "#4b3a30")
	bx(K, -0.4, 0.4, 44.8, 45.7, -25, -21, { skip = "k", bottom = true })
	bx(K, -0.15, 0.15, 42.6, 44.8, -24.6, -24.3, { skip = "t" })
	-- pitched roof running back from the gable
	on(K, "trim", "#a5523a")
	K:quad(V(0, 46, 26.6), V(0, 46, -19.4), V(-18, 36, -19.4), V(-18, 36, 26.6))
	K:quad(V(0, 46, -19.4), V(0, 46, 26.6), V(18, 36, 26.6), V(18, 36, -19.4))
	on(K, "paint", "#ffffff")
	K:tri(V(-18, 36, 26.6), V(18, 36, 26.6), V(0, 46, 26.6))
	on(K, "trim", "#8a4330")
	bx(K, -0.7, 0.7, 45.6, 46.6, -19.4, 26.8, { skip = "" })
	for _, s in { -1, 1 } do
		on(K, "paint", "#e2e2e2")
		bx(K, min(s * 18, s * 14.6), max(s * 18, s * 14.6), 36, 47, 8, 12, {})
	end
	H.planter(K, -16.6, 4, -26.4, -24.6, { box = "#4b4f57" })
	H.back(K, 36, 26.6, { ys = { 5, 17, 27 }, n = 3, top = 36, garage = false, frame = W })
end

-- A column of windows over several floors on one tall frame. n floors of fh, window height wh, span = spandrel colour
function H.strip(K, u, y, w, at, n, fh, wh, o)
	local t, out = o.t or 0.6, o.out or 0.4
	on(K, o.layer or "trim", o.frame or STONE)
	local top = y + (n - 1) * fh + wh
	bx(K, u - w / 2 - t, u + w / 2 + t, y - t, top + t, -at - out, -at, { skip = "k", bottom = true })
	for i = 0, n - 1 do
		if o.span and i > 0 then
			on(K, o.spanLayer or "trim", o.span)
			qF(K, u - w / 2, u + w / 2, y + i * fh - (fh - wh) + 0.5, y + i * fh - 0.5, -at - out - 0.2)
		end
		on(K, "lit", glow(K))
		qF(K, u - w / 2, u + w / 2, y + i * fh, y + i * fh + wh, -at - out - 0.2)
	end
	if o.mv then
		on(K, o.layer or "trim", o.frame or STONE)
		for i = 1, o.mv do
			local x = u - w / 2 + w * i / (o.mv + 1)
			qF(K, x - 0.2, x + 0.2, y, top, -at - out - 0.45)
		end
	end
end

-- A light balcony: a closed box, 22 triangles.
function H.lite(K, u, y, w, at, d, o)
	local h, t = o.h or 3.4, o.t or 0.5
	local x0, x1, z = u - w / 2, u + w / 2, -at - d
	on(K, o.layer or "trim", o.color or "#f3efe6")
	bx(K, x0, x1, y - 0.8, y + h, z, -at, { skip = "tk", bottom = true })
	local a, b, c, k = x0 + t, x1 - t, z + t, shade(o.color or "#f3efe6", -0.12)
	K:quad(V(a, y, c), V(b, y, c), V(b, y + h, c), V(a, y + h, c), k)
	K:quad(V(a, y, -at), V(a, y, c), V(a, y + h, c), V(a, y + h, -at), k)
	K:quad(V(b, y, c), V(b, y, -at), V(b, y + h, -at), V(b, y + h, c), k)
	local c2 = o.cap or o.color or "#f3efe6"
	qT(K, x0, x1, z, c, y + h, c2)
	qT(K, x0, a, c, -at, y + h, c2)
	qT(K, b, x1, c, -at, y + h, c2)
	on(K, "trim", "#b9b1a4")
	qT(K, a, b, c, -at, y)
end

-- Victorian corner: round tower with a copper dome, four small shops, two floors of flats.
function M.NB_Corner_A(K)
	K:size(60, 60, 50)
	K.tints = { "#a8553f", "#c7a583", "#8b8f84", "#b8744e", "#c9b08c" }
	H.slab(K, 60, 60, "#b9b1a4")
	local body = { { -30, -27 }, { 15, -27 }, { 27, -15 }, { 27, 29.6 }, { -30, 29.6 } }
	on(K, "trim", "#d8ceba")
	K:prism(body, 0.4, 13, { noTop = true })
	on(K, "paint", "#ffffff")
	K:prism(body, 13, 38, { noTop = true })
	streets(K, function(m, s)
		local names = if s == "f" then { "PLANT SHOP", "CORVO BOOKS" } else { "TAILOR SHOP", "PORT RECORDS" }
		local cols = if s == "f" then { "#3f6f4a", "#23344d" } else { "#7a3550", "#2f3034" }
		for i = 0, 1 do
			local u = m * (-19 + i * 21.5)
			H.shop(K, u, 0.4, 18.4, 9, 27, { n = 3, door = { [if i == 0 then 1 else 3] = true }, frame = cols[i + 1], leaf = "#f0e2c2", goods = { "#d9536b", "#f2c14e", "#7fb685", "#f4e6c8", "#4a90c2" } })
			H.board(K, names[i + 1], u, 9.9, 18.6, 2.7, 27, { board = cols[i + 1], ink = "#f6e7c4", glow = true, out = 1.1 })
			if i == 0 then
				H.awning(K, u, 7.6, 19, 28, { c1 = cols[1], c2 = "#f6eedd", n = 8, d = 3.6, h = 2 })
			end
		end
		on(K, "trim", STONE)
		local a, b = min(m * -30, m * 14.6), max(m * -30, m * 14.6)
		bx(K, a, b, 12.8, 14, -28.2, -27, { skip = "k", bottom = true })
		bx(K, a, b, 25.4, 26.2, -27.6, -27, { skip = "k", bottom = true })
		for i = 0, 3 do
			local u = m * (-24.6 + i * 11)
			H.win(K, u, 16.6, 4.8, 6.8, 27, { frame = STONE, mv = 1, mh = 1, head = STONE, sill = STONE })
			H.win(K, u, 28, 4.8, 7, 27, { frame = STONE, mv = 1, mh = 1, arch = 1.6, n = 4 })
		end
		on(K, "trim", "#5c7f74")
		bx(K, a, b, 38, 39.4, -28, -26, { bottom = true })
		bx(K, a, b, 39.4, 41, -29.4, -25, { bottom = true })
		for i = 0, 5 do
			K:box(m * (-28.6 + i * 8.2), 36, -27.7, 1, 2, 1.4, { skip = "kt", bottom = true })
		end
	end)
	-- tower
	local R, tx, tz = 7.6, 21, -21
	local r = R / cos(pi / 8)
	K:at(CFrame.Angles(0, math.rad(-45), 0), function()
		H.door(K, 0, 0.4, 7, 9.4, 29.7, { double = true, glass = true, leaf = "#6b2f20", frame = STONE, transom = true, t = 1, out = 1 })
		for _, s in { -1, 1 } do
			on(K, "trim", STONE)
			K:cyl(s * 5.6, 0.4, -35, 1, 13, 8, { noTop = true })
		end
	end)
	on(K, "trim", STONE)
	K:cyl(tx, 12.8, tz, r + 0.8, 1.4, 8, { bottom = true })
	on(K, "paint", "#f4f4f4")
	K:cyl(tx, 14.2, tz, r, 26, 8, { noTop = true })
	for _, yaw in { 45, 0, -45, -90, -135 } do
		move(K, tx, 0, tz, yaw, function()
			if yaw <= 0 and yaw >= -90 then
				H.win(K, 0, 16.6, 3.4, 6.8, R, { frame = STONE, mh = 1, t = 0.6 })
				H.win(K, 0, 28, 3.4, 7, R, { frame = STONE, mh = 1, t = 0.6, arch = 1.5, n = 4 })
			end
		end)
	end
	on(K, "trim", STONE)
	K:cyl(tx, 25.2, tz, r + 0.6, 1, 8, { bottom = true })
	K:cyl(tx, 39.4, tz, r + 1.2, 1.6, 8, { bottom = true })
	on(K, "trim", "#5c9484")
	K:cyl(tx, 41, tz, r + 0.2, 3.6, 8, { r2 = r * 0.86, noTop = true })
	K:cyl(tx, 44.6, tz, r * 0.86, 2.6, 8, { r2 = r * 0.5, noTop = true })
	K:cyl(tx, 47.2, tz, r * 0.5, 1.2, 8, { r2 = r * 0.16 })
	on(K, "trim", GOLD)
	K:cyl(tx, 48.4, tz, 0.35, 3.6, 5, { r2 = 0.1 })
	-- roof
	on(K, "trim", "#7b7672")
	K:prism(body, 38, 38.1, {})
	on(K, "paint", "#ffffff")
	bx(K, -30, 27, 38, 40.4, 28.2, 29.6, {})
	bx(K, -30, -28.6, 38, 40.4, -25, 28.2, {})
	H.hut(K, -12, 38, 14, 12, 12, 7.4, { wall = "#d8d8d8", roof = SLATE })
	H.ac(K, 8, 38, 12, 1.1)
	H.ac(K, 8, 38, 4, 1)
	H.vent(K, -20, 38, -6, 4)
	H.back(K, 54, 29.6, { ys = { 16.6, 28 }, n = 4, top = 38, frame = STONE })
end

-- Streamline corner store: curved corner with ribbon windows, fin sign, neon canopy, billboard on the roof.
function M.NB_Corner_B(K)
	K:size(60, 60, 50)
	K.tints = { "#f1e3c4", "#8fc0b8", "#e9a79a", "#e6cf8e", "#a9c4d8" }
	H.slab(K, 60, 60, "#b9b1a4")
	local function shape(e)
		local cx, cz, r = 11, -11, 16 + e
		local t = { { -30, -27 - e } }
		for i = 0, 4 do
			local a = math.rad(-90 + i * 22.5)
			table.insert(t, { cx + cos(a) * r, cz + sin(a) * r })
		end
		table.insert(t, { 27 + e, 29.6 })
		table.insert(t, { -30, 29.6 })
		return t
	end
	local RED2 = "#c8453a"
	on(K, "trim", "#3f4a52")
	K:prism(shape(-0.6), 0.4, 12, { noTop = true })
	on(K, "paint", "#ffffff")
	K:prism(shape(0), 12, 17.4, { bottom = true, noTop = true })
	K:prism(shape(0), 22.8, 27.8, { bottom = true })
	K:prism(shape(0), 33.2, 40.4, { bottom = true, noTop = true })
	on(K, "trim", "#7b7672")
	K:prism(shape(-1.2), 38, 38.05, {})
	for _, y in { 17.4, 27.8 } do
		on(K, "lit", if y < 20 then "#ffd488" else "#ffe0a4")
		K:prism(shape(-1), y, y + 5.4, { noTop = true })
		on(K, "paint", "#f0f0f0")
		bx(K, -30, -26, y, y + 5.4, -27, 29.6, { skip = "t" })
		bx(K, -26, 27, y, y + 5.4, 26, 29.6, { skip = "tl" })
	end
	on(K, "trim", RED2)
	K:prism(shape(0.35), 15.4, 16.4, { bottom = true })
	K:prism(shape(0.35), 24.8, 25.8, { bottom = true })
	K:prism(shape(0.35), 35.6, 36.6, { bottom = true })
	K:prism(shape(0.5), 40.4, 41.4, { bottom = true })
	-- canopy with a neon edge
	on(K, "trim", "#f3efe6")
	K:prism(shape(4), 11.6, 13, { bottom = true })
	on(K, "neon", "#ff5a4a")
	K:prism(shape(4.3), 12.05, 12.5, { noTop = true })
	streets(K, function(m, s)
		on(K, "trim", "#f3efe6")
		for _, y in { 17.4, 27.8 } do
			for i = 0, 5 do
				local x = m * (-25.6 + i * 7.3)
				bx(K, x - 0.35, x + 0.35, y, y + 5.4, -26.8, -26, { skip = "kt" })
			end
		end
		H.shop(K, m * -9, 0.4, 38, 9.6, 26.4, { n = 6, door = { [if s == "f" then 6 else 1] = true }, frame = "#f3efe6", kick = RED2, leaf = RED2, goods = { "#e4572e", "#f2c14e", "#7fb685", "#4a90c2", "#c2413b" } })
		H.board(K, if s == "f" then "SUNNYSIDE CORNER STORE" else "GROCERIES  -  DELI  -  ICE", m * -9, 13.2, 38, 2.6, 27, { board = RED2, ink = "#fff3d6", glow = true, out = 1 })
	end)
	K:at(CFrame.new(11, 0, -11) * CFrame.Angles(0, math.rad(-45), 0), function()
		H.shop(K, 0, 0.4, 7.4, 9.6, 15.1, { n = 1, door = { [1] = true }, frame = "#f3efe6", leaf = RED2 })
		on(K, "paint", "#ffffff")
		bx(K, -1.1, 1.1, 14, 48, -17.6, -12, { skip = "" })
		on(K, "neon", "#ffc83d")
		bx(K, -0.4, 0.4, 16, 47.4, -18.1, -17.6, { skip = "k", bottom = true })
	end)
	-- billboard
	K:at(CFrame.new(2, 0, -2) * CFrame.Angles(0, math.rad(-45), 0), function()
		on(K, "trim", IRON)
		for _, x in { -10, 0, 10 } do
			bx(K, x - 0.4, x + 0.4, 38, 41.6, 6, 6.8, { skip = "t" })
		end
		on(K, "trim", "#d9402f")
		bx(K, -14, 14, 41.4, 50, 5.4, 6.6, { bottom = true })
		on(K, "trim", "#f6e7c4")
		frame(K, rect(0, 42, 26.8, 7.4), 0.6, -5.5, 0.4)
		K:sign("SOLARA COLA", 0, 45.7, 5.1, 25, 6, "f", { ink = "#fff3d6", glow = true })
		for _, x in { -9, 9 } do
			on(K, "night", "#fff0c0")
			bx(K, x - 1, x + 1, 40.4, 41, 3.2, 4.2, { bottom = true })
		end
	end)
	H.hut(K, -16, 38, 16, 13, 12, 7, { wall = "#dcdcdc", roof = "#8c8176" })
	H.ac(K, 14, 38, 20, 1.1)
	H.ac(K, 4, 38, 20, 1)
	H.vent(K, -22, 38, 0, 3)
	H.back(K, 54, 29.6, { ys = { 17.6, 28 }, n = 4, top = 38, wh = 4.6 })
end

-- Garden court flats: two wings round an entrance court, balconies, stone base and pale top floor.
function M.NB_Apt_A(K)
	K:size(100, 64, 72)
	K.tints = { "#a8553f", "#c7a583", "#b8744e", "#8b8f84", "#c98f5a" }
	H.slab(K, 100, 64, "#b9b1a4")
	local FL, Y0 = 10.6, 4
	local function block(x0, x1, z0, z1, top)
		on(K, "trim", "#8d8273")
		bx(K, x0 - 0.5, x1 + 0.5, 0.4, Y0, z0 - 0.5, z1 + 0.5, {})
		on(K, "paint", "#ffffff")
		bx(K, x0, x1, Y0, 57, z0, z1, { skip = "t" })
		on(K, "trim", STONE)
		bx(K, x0, x1, 57, top, z0, z1, { skip = "t" })
		bx(K, x0 - 0.7, x1 + 0.7, 56.2, 57.6, z0 - 0.7, z1 + 0.7, { bottom = true })
		H.flat(K, x0, x1, z0, z1, top, { ph = 2, layer = "trim", wall = STONE, roof = "#7b7672", cope = "#c9bda6", ox = 0.9, oz = 0.9 })
	end
	block(-48, -17, -29, 28, 68)
	block(17, 48, -29, 28, 68)
	block(-17.6, 17.6, -12, 24, 67.6)
	for _, m in { -1, 1 } do
		for f = 0, 5 do
			local y = Y0 + 1.6 + f * FL
			for _, x in { 22.6, 42.4 } do
				H.win(K, m * x, y + 0.6, 5, 6.2, 29, { flat = true, frame = STONE, mv = 1 })
			end
			H.win(K, m * 32.5, if f == 0 then y + 0.6 else y - 1, 7, if f == 0 then 6.2 else 7.8, 29, { flat = true, frame = STONE, mv = 1 })
			if f > 0 then
				H.lite(K, m * 32.5, y - 1.4, 10.4, 29, 3.6, { color = if f == 5 then "#c9bda6" else "#f3efe6" })
			end
		end
	end
	for i = -1, 1 do
		if i ~= 0 then
			H.strip(K, i * 10.6, Y0 + 2.2, 5, 12, 6, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
		else
			H.strip(K, 0, Y0 + 2.2 + FL, 6.4, 12, 5, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
		end
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { -20, -7, 6, 19 } do
				H.strip(K, if s == "l" then -u else u, Y0 + 2.2, 5, 48, 6, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
			end
		end)
	end
	-- court walls
	for _, s in { "l", "r" } do
		side(K, s, function()
			H.strip(K, if s == "l" then 20.5 else -20.5, Y0 + 2.2, 5, -17, 6, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
		end)
	end
	side(K, "k", function()
		for _, u in { -39, -26, 26, 39 } do
			H.strip(K, u, Y0 + 2.2, 5, 28, 6, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
		end
		H.strip(K, 0, Y0 + 2.2 + FL, 5, 24, 5, FL, 6.2, { frame = STONE, span = "#8a4a3a", mv = 1 })
		H.door(K, 0, 0.6, 6, 8.4, 24.5, { double = true, leaf = "#4b5560", frame = "#8c9298" })
	end)
	-- court: entrance, canopy, garden
	H.stoop(K, 0, 9, 3.2, 12.5, { d = 5, color = "#d8ceba" })
	H.door(K, 0, 3.2, 7, 9, 12.5, { double = true, glass = true, transom = true, leaf = "#23344d", frame = STONE, t = 1.1, out = 1.2 })
	on(K, "trim", "#23344d")
	bx(K, -7, 7, 13.4, 14.8, -19.4, -12, { skip = "k", bottom = true })
	for _, s in { -1, 1 } do
		on(K, "trim", STONE)
		K:cyl(s * 6, 0.4, -18.4, 0.6, 13, 6, { noTop = true })
	end
	K:sign("ACACIA COURT", 0, 14.1, -19.5, 12.6, 1.2, "f", { ink = "#f6e7c4", glow = true })
	for _, s in { -1, 1 } do
		H.planter(K, min(s * 7, s * 15.4), max(s * 7, s * 15.4), -30, -21.4, { h = 1, g = 1.2 })
		on(K, "trim", "#6b4a34")
		K:cyl(s * 11.2, 1.4, -25.6, 0.7, 6, 5, { noTop = true })
		K:color("#5d8a3f")
		K:blob(s * 11.2, 10.6, -25.6, 4.4, 4.2, 4.4, 5 + s)
	end
	H.tank(K, 30, 68, 8, 5, 7, { leg = 4 })
	H.hut(K, -34, 68, 6, 14, 14, 8, { wall = "#dcdcdc", roof = SLATE })
	H.hut(K, 0, 67.6, 10, 12, 10, 8, { layer = "trim", wall = "#c9bda6", roof = SLATE })
	H.ac(K, 38, 68, -14, 1.1)
	H.ac(K, 27, 68, -16, 1.1)
	H.ac(K, -30, 68, -16, 1.1)
end

-- Modern flats: coloured stair core between an eight-storey and a six-storey wing, staggered balconies, roof terrace.
function M.NB_Apt_B(K)
	K:size(90, 70, 96)
	K.tints = { "#d9824a", "#3f8f8a", "#d9b44a", "#b5534a", "#6f8f5a" }
	local W, FL = "#efe9dc", 10.4
	H.slab(K, 90, 70, "#b9b1a4")
	on(K, "trim", "#4b4f57")
	bx(K, -43, 43, 0.4, 11.4, -27, 32, { skip = "t" })
	on(K, "trim", W)
	bx(K, -44, -2, 11.4, 86, -30, 32.6, { skip = "t", bottom = true })
	bx(K, 8, 44, 11.4, 65.4, -28, 32.6, { skip = "tl", bottom = true })
	on(K, "paint", "#ffffff")
	bx(K, -3, 9, 0.4, 96, -33, 20, {})
	-- core glazing
	for f = 1, 7 do
		on(K, "lit", if f % 2 == 0 then "#ffe0a4" else "#ffd488")
		qF(K, 0.4, 5.6, 3 + f * FL + 1.2, 3 + f * FL + 9.4, -33.3)
	end
	on(K, "trim", W)
	frame(K, rect(3, 13.6, 5.2, 72.6), 0.7, 33, 0.8)
	H.door(K, 3, 0.4, 7, 9.6, 33, { double = true, glass = true, leaf = "#2f3034", frame = W, transom = true, t = 0.9 })
	on(K, "trim", "#4b4f57")
	bx(K, -4.4, 10.4, 11.2, 12.4, -36, -33, { skip = "k", bottom = true })
	K:sign("THE CITRINE", 3, 90.4, -33.3, 10.6, 3, "f", { ink = "#ffffff", glow = true })
	-- ground floor: shop and lobby glass
	H.shop(K, -23, 0.4, 36, 9.4, 27, { n = 6, door = { [5] = true }, frame = "#2f3034", kick = "#6b6f76", goods = { "#d9824a", "#f2c14e", "#7fb685", "#f4e6c8" } })
	H.board(K, "CORNER COFFEE", -23, 8.6, 20, 2.6, 28, { board = "#7a4a30", ink = "#fff0d0", glow = true, out = 0.8 })
	H.shop(K, 26, 0.4, 30, 9.4, 27, { n = 5, door = { [2] = true }, frame = "#2f3034", kick = "#6b6f76" })
	-- floors
	for f = 0, 6 do
		local y = 13 + f * FL
		for i, x in { -37, -23.4, -9.8 } do
			H.win(K, x, y, 9.4, 7.2, 30, { flat = true, frame = "#4b4f57", mv = 2, t = 0.4 })
		end
		local bx1 = if f % 2 == 0 then -30.2 else -16.6
		H.lite(K, bx1, y - 0.6, 22.6, 30, 4.4, { layer = if f % 2 == 0 then "paint" else "trim", color = "#ffffff", h = 3.2 })
		if f < 5 then
			for _, x in { 17.4, 34.4 } do
				H.win(K, x, y, 12, 7.2, 28, { flat = true, frame = "#4b4f57", mv = 2, t = 0.4 })
			end
			H.lite(K, if f % 2 == 0 then 34 else 17.8, y - 0.6, 15, 28, 4.4, { color = if f % 2 == 0 then "#ffffff" else "#c9c2b4", h = 3.2 })
		end
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { -17, 0, 17 } do
				H.strip(K, if s == "l" then -u else u, 13.6, 6, 44, if s == "l" then 7 else 5, FL, 6, { frame = "#4b4f57", span = "#c9c2b4", t = 0.4 })
			end
		end)
	end
	side(K, "k", function()
		for i, u in { -36, -18, 10, 23, 36 } do
			H.strip(K, u, 13.6, 7, 32.6, if u > 0 then 7 else 5, FL, 6, { frame = "#4b4f57", span = "#c9c2b4", t = 0.4, mv = 1 })
		end
		H.door(K, -4, 0.4, 6, 8.6, 32, { double = true, leaf = "#6b6f76", frame = "#8c9298" })
		on(K, "trim", "#8c9298")
		for _, x in { 14, 30 } do
			bx(K, x - 6, x + 6, 0.4, 9.4, -32.6, -32, { skip = "k" })
			for i = 0, 3 do
				qF(K, x - 5.4, x + 5.4, 0.9 + i * 2.1, 2.6 + i * 2.1, -32.8, "#a9b0b5")
			end
		end
	end)
	-- roofs
	H.flat(K, -44, -2, -30, 32.6, 86, { ph = 2, layer = "trim", wall = W, roof = "#8b8780", cope = "#4b4f57", ox = 0.3, oz = 0.3 })
	H.flat(K, 8, 44, -28, 32.6, 65.4, { ph = 2.4, layer = "trim", wall = W, roof = "#a5805c", cope = "#4b4f57", ox = 0.3, oz = 0.3 })
	K:at(CFrame.new(0, 65, 0), function()
		H.planter(K, 38, 42, -24, 20, { box = "#6b6f76" })
	end)
	on(K, "trim", "#8a5a3a")
	for _, a in { { 14, -18 }, { 32, -18 }, { 14, -4 }, { 32, -4 } } do
		K:box(a[1], 65.4, a[2], 0.9, 8, 0.9, { skip = "t" })
	end
	for i = 0, 5 do
		bx(K, 12 + i * 4.2, 13 + i * 4.2, 73.4, 74.2, -21, -1, { bottom = true })
	end
	H.ac(K, -32, 86, 10, 1.3)
	H.ac(K, -20, 86, 10, 1.3)
	H.ac(K, -32, 86, 22, 1.3)
	H.vent(K, -14, 86, -14, 4, 1)
	H.hut(K, 20, 65.4, 22, 14, 12, 7, { layer = "trim", wall = "#c9c2b4", roof = SLATE })
end

-- Three gabled houses-in-a-row block with dark glazed links and coloured box balconies.
function M.NB_Apt_C(K)
	K:size(120, 64, 60)
	K.tints = { "#f1e6d2", "#c98f5a", "#a8553f", "#9db0a4", "#d9c08a" }
	local FL, DARK = 10.4, "#40464e"
	H.slab(K, 120, 64, "#b9b1a4")
	local accents = { "#d9824a", "#3f8f8a", "#d9b44a" }
	for i, cx in { -40, 0, 40 } do
		local at = if i == 2 then 24 else 28
		on(K, "trim", "#6e6a66")
		bx(K, cx - 16.4, cx + 16.4, 0.4, 3, -at - 0.4, 28.4, {})
		on(K, "paint", "#ffffff")
		local prof = { { cx + 16, 3 }, { cx - 16, 3 }, { cx - 16, 46 }, { cx, 57.6 }, { cx + 16, 46 } }
		pane(K, prof, -at)
		side(K, "k", function()
			pane(K, { { 16 - cx, 3 }, { -16 - cx, 3 }, { -16 - cx, 46 }, { -cx, 57.6 }, { 16 - cx, 46 } }, -28)
		end)
		bx(K, cx - 16, cx + 16, 3, 46, -at, 28, { skip = "fkt" })
		-- roof slabs
		on(K, "trim", if i == 2 then "#8a4a3a" else "#565a60")
		local z0, z1 = -at - 1.6, 29.6
		for _, s in { -1, 1 } do
			local e, eb, r, rb = V(cx + s * 17.6, 44.9, 0), V(cx + s * 17.6, 46.5, 0), V(cx, 57.6, 0), V(cx, 59.4, 0)
			local f, b = V(0, 0, z0), V(0, 0, z1)
			if s < 0 then
				K:quad(rb + b, rb + f, eb + f, eb + b)
				K:quad(eb + b, eb + f, e + f, e + b)
				K:quad(e + b, e + f, r + f, r + b)
				K:quad(r + f, e + f, eb + f, rb + f)
				K:quad(e + b, r + b, rb + b, eb + b)
			else
				K:quad(rb + f, rb + b, eb + b, eb + f)
				K:quad(eb + f, eb + b, e + b, e + f)
				K:quad(e + f, e + b, r + b, r + f)
				K:quad(e + f, r + f, rb + f, eb + f)
				K:quad(r + b, e + b, eb + b, rb + b)
			end
		end
		-- front windows and balconies
		for f = 0, 3 do
			local y = 4.6 + f * FL
			local flip = (f + i) % 2 == 0
			local bxu, wu = cx + (if flip then -6.6 else 6.6), cx + (if flip then 8.6 else -8.6)
			H.win(K, bxu, y, 12, 7.4, at, { flat = true, frame = DARK, mv = 2, t = 0.4 })
			H.win(K, wu, y + 1.6, 6.4, 5.8, at, { flat = true, frame = DARK, mv = 1, t = 0.4 })
			if f > 0 then
				H.lite(K, bxu, y - 0.5, 14, at, 4, { color = accents[(f + i) % 3 + 1], h = 3.2 })
			else
				H.planter(K, cx - 14, cx + 14, -at - 3.4, -at - 1.2, { box = "#6e6a66" })
			end
		end
		H.win(K, cx, 46.6, 6, 6, at, { frame = DARK, mv = 1, t = 0.6, loop = { { cx + 4, 46.4 }, { cx - 4, 46.4 }, { cx - 4, 50.4 }, { cx, 53.4 }, { cx + 4, 50.4 } } })
		side(K, "k", function()
			for _, d in { -8, 8 } do
				H.strip(K, d - cx, 5.6, 7, 28, 4, FL, 6, { frame = DARK, span = "#b9b1a4", t = 0.4, mv = 1 })
			end
		end)
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { -18, 0, 18 } do
				H.strip(K, u, 5.6, 6, 56, 4, FL, 6, { frame = DARK, span = "#b9b1a4", t = 0.4 })
			end
		end)
	end
	-- links
	for _, cx in { -20, 20 } do
		on(K, "trim", DARK)
		bx(K, cx - 4.4, cx + 4.4, 0.4, 44, -18, 22, { skip = "lr", top = "#7b7672" })
		for f = 1, 3 do
			on(K, "lit", "#ffe0a4")
			qF(K, cx - 3.4, cx + 3.4, 4 + f * FL, 12.4 + f * FL, -18.2)
		end
		H.door(K, cx, 0.4, 5.6, 9, 18, { glass = true, double = true, leaf = "#d9824a", frame = "#efe9dc", t = 0.7 })
		on(K, "trim", "#d9824a")
		bx(K, cx - 4.4, cx + 4.4, 11, 12.2, -23, -18, { skip = "klr", bottom = true })
		on(K, "trim", "#d6cab4")
		bx(K, cx - 3, cx + 3, 0.4, 0.8, -32, -18, { skip = "k" })
		side(K, "k", function()
			H.strip(K, -cx, 15, 5, 22, 3, FL, 6, { frame = "#6b6f76", t = 0.3 })
		end)
	end
	K:sign("TRIO LOFTS", -20, 13.4, -18.6, 8, 1.8, "f", { ink = "#ffffff", glow = true })
end

-- Residential tower: podium with shops, cross-shaped shaft with corner balconies, stepped crown.
function M.NB_Apt_D(K)
	K:size(80, 80, 130)
	K.tints = { "#d8b48a", "#a8553f", "#c7a583", "#8fa0a4", "#c98f5a" }
	K.collide = { paint = "precise", trim = "precise" }
	local FL, N, Y0 = 10.4, 9, 20
	H.slab(K, 80, 80, "#b9b1a4")
	on(K, "trim", "#5d5650")
	bx(K, -37, 37, 0.4, 12, -37, 37, { skip = "t" })
	on(K, "trim", STONE)
	bx(K, -38, 38, 12, 18, -38, 38, { bottom = true, top = "#8b8780" })
	H.flat(K, -38, 38, -38, 38, 18, { ph = 1.4, layer = "trim", wall = STONE, roof = "#8b8780" })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			if s == "k" then
				for _, x in { -20, 0, 20 } do
					on(K, "trim", "#8c9298")
					bx(K, x - 7, x + 7, 0.4, 10, -37.5, -37, { skip = "k" })
					for i = 0, 3 do
						qF(K, x - 6.2, x + 6.2, 1 + i * 2.2, 2.8 + i * 2.2, -37.7, "#a9b0b5")
					end
				end
			elseif s == "f" then
				for _, m in { -1, 1 } do
					H.shop(K, m * 23, 0.4, 22, 10, 37, { n = 4, door = { [if m < 0 then 4 else 1] = true }, frame = "#2f3034", kick = "#8d8273", goods = GOODS })
				end
				H.door(K, 0, 0.4, 9, 10, 37, { double = true, glass = true, transom = true, leaf = "#7a5a30", frame = GOLD, t = 1, out = 1.2 })
				on(K, "trim", "#7a5a30")
				bx(K, -8, 8, 11.6, 13.2, -42, -37, { skip = "k", bottom = true })
				K:sign("MERIDIAN TOWER", 0, 12.4, -42.1, 14, 1.4, "f", { ink = "#ffe9a8", glow = true })
				H.board(K, "BLOOM & CO", -23, 13, 18, 3.4, 38, { board = "#3f6f4a", glow = true, ink = "#fff0d0" })
				H.board(K, "DRY CLEANERS", 23, 13, 18, 3.4, 38, { board = "#2b5f86", glow = true, ink = "#fff0d0" })
			else
				H.shop(K, 0, 0.4, 56, 10, 37, { n = 7, frame = "#2f3034", kick = "#8d8273" })
			end
		end)
	end
	-- shaft
	on(K, "paint", "#ffffff")
	bx(K, -22, 22, 18, 113.6, -33, 33, { top = "#8b8780" })
	K:color("#ededed")
	bx(K, -33, 33, 18, 113.2, -22, 22, { top = "#8b8780" })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			for _, u in { -14.5, 0, 14.5 } do
				H.strip(K, u, Y0, 8, 33, N, FL, 6.6, { frame = STONE, span = if u == 0 then "#7a5a30" else "#b59a78", mv = 1, t = 0.8, out = 0.6 })
			end
			on(K, "paint", "#ffffff")
			for _, u in { -7.25, 7.25 } do
				bx(K, u - 0.8, u + 0.8, 18, 118, -34.4, -33, { skip = "k" })
			end
			on(K, "trim", STONE)
			bx(K, -23, 23, 113, 115, -34, -32, { bottom = true })
		end)
	end
	-- balconies in the four notches
	for _, a in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		for f = 0, N - 1 do
			local y = 19 + f * FL
			local x0, x1 = min(a[1] * 22, a[1] * 31), max(a[1] * 22, a[1] * 31)
			local z0, z1 = min(a[2] * 22, a[2] * 31), max(a[2] * 22, a[2] * 31)
			on(K, "trim", "#efe9dc")
			bx(K, x0, x1, y - 0.9, y + 2.8, z0, z1, { skip = (if a[1] < 0 then "r" else "l") .. (if a[2] < 0 then "k" else "f"), bottom = true, top = "#a39b8c" })
		end
		side(K, if a[2] < 0 then "f" else "k", function()
			local m = if a[2] < 0 then a[1] else -a[1]
			for f = 0, N - 1 do
				on(K, "lit", glow(K))
				qF(K, min(m * 23.4, m * 30), max(m * 23.4, m * 30), 22 + f * FL, 28.4 + f * FL, -22.3)
			end
		end)
	end
	-- crown
	on(K, "paint", "#ffffff")
	bx(K, -20, 20, 113.4, 121, -20, 20, { top = "#8b8780" })
	bx(K, -13, 13, 121, 127, -13, 13, { top = "#8b8780" })
	on(K, "trim", STONE)
	tube(K, -20.8, 20.8, -20.8, 20.8, 120.4, 122, 1.6, { bottom = true })
	tube(K, -13.8, 13.8, -13.8, 13.8, 126.4, 128, 1.6, { bottom = true })
	for _, s in { "f", "k", "l", "r" } do
		side(K, s, function()
			on(K, "night", "#ffd27a")
			bx(K, -9, 9, 122.6, 125.6, -13.3, -13, { skip = "k" })
			on(K, "trim", STONE)
			for _, u in { -10, -3.3, 3.3, 10 } do
				bx(K, u - 0.7, u + 0.7, 121, 126.4, -14, -13, { skip = "kt" })
			end
		end)
	end
	on(K, "trim", "#8c9298")
	K:cyl(0, 127, 0, 1, 3, 6)
	K:cyl(0, 130, 0, 0.35, 10, 5, { r2 = 0.12 })
	H.ac(K, -28, 113.2, 0, 1.2)
	H.ac(K, 28, 113.2, 4, 1.2)
	H.ac(K, 0, 113.6, 27, 1.2)
end

-- A band of n panes on one frame plate. o: frame, gap, lit
function H.ribbon(K, u, y, w, h, at, n, o)
	o = o or {}
	local out, t, g = o.out or 0.4, o.t or 0.5, (o.gap or 0.6) / 2
	on(K, "trim", o.frame or "#40464e")
	bx(K, u - w / 2 - t, u + w / 2 + t, y - t, y + h + t, -at - out, -at, { skip = "k", bottom = true })
	for i = 0, n - 1 do
		on(K, "lit", o.lit or glow(K))
		qF(K, u - w / 2 + w * i / n + (i > 0 and g or 0), u - w / 2 + w * (i + 1) / n - (i < n - 1 and g or 0), y, y + h, -at - out - 0.2)
	end
end

-- Roller doors on a wall
function H.roller(K, u, y, w, h, at, o)
	o = o or {}
	on(K, "trim", o.frame or "#8c9298")
	frame(K, rect(u, y, w, h), 0.8, at, 0.9, { open = true })
	local n = o.n or max(3, floor(h / 2.4))
	for i = 0, n - 1 do
		qF(K, u - w / 2, u + w / 2, y + h * i / n + 0.15, y + h * (i + 1) / n - 0.1, -at - 0.3, o.color or "#b4babf")
	end
	qF(K, u - w / 2, u + w / 2, y, y + h, -at - 0.05, shade(o.color or "#b4babf", -0.35))
end

-- Office block: ribbon windows with sun shades, a glass stair tower, recessed lobby behind columns.
function M.NB_Office_A(K)
	K:size(100, 80, 80)
	K.tints = { "#e8e0d0", "#c9a583", "#a9b8bd", "#b5674a", "#8fa39a" }
	local FL, Y0, DARK = 9.6, 14, "#3a4048"
	H.slab(K, 100, 80, "#b9b1a4")
	on(K, "trim", "#6b6f76")
	bx(K, -45, 45, 0.4, Y0, -26, 35, { skip = "t" })
	on(K, "paint", "#ffffff")
	bx(K, -47, 47, Y0, 72, -34, 36, { skip = "t", bottom = true })
	-- lobby
	H.shop(K, -10, 0.4, 66, 11, 26, { n = 10, door = { [5] = true, [6] = true }, frame = DARK, kick = "#8d8273", leaf = "#c9a24a" })
	for _, x in { -44, -29.5, -15, -0.5, 14 } do
		on(K, "trim", STONE)
		bx(K, x - 1.1, x + 1.1, 0.4, Y0, -33, -30.8, { skip = "t" })
	end
	for f = 0, 5 do
		local y = Y0 + 2.4 + f * FL
		H.ribbon(K, -11, y, 68, 5.6, 34, 9, { frame = DARK })
		on(K, "trim", STONE)
		bx(K, -46, 24, y + 6.4, y + 7.1, -36, -34, { skip = "k", bottom = true })
		side(K, "l", function()
			H.ribbon(K, -1, y, 64, 5.6, 47, 8, { frame = DARK })
		end)
		side(K, "r", function()
			H.ribbon(K, 5, y, 54, 5.6, 47, 7, { frame = DARK })
		end)
		side(K, "k", function()
			H.ribbon(K, 0, y, 86, 5.6, 36, 11, { frame = DARK })
		end)
	end
	-- stair tower
	on(K, "trim", "#4b5058")
	bx(K, 26, 45, 0.4, 78, -38, -14, { top = "#7b7672" })
	for f = 0, 6 do
		for i = 0, 2 do
			on(K, "lit", if (f + i) % 3 == 0 then "#ffe0a4" else "#ffd488")
			local y = if f == 0 then 14.6 else 4.4 + f * 10.4
			if f > 0 then
				qF(K, 27.4 + i * 5.6, 32.6 + i * 5.6, y, y + 9.6, -38.3)
			end
		end
		side(K, "r", function()
			if f > 0 then
				on(K, "lit", "#ffe0a4")
				qF(K, -36.6, -27, 4.4 + f * 10.4, 14 + f * 10.4, -45.3)
			end
		end)
	end
	H.door(K, 35.5, 0.4, 8, 9, 38, { double = true, glass = true, transom = true, leaf = "#c9a24a", frame = STONE, t = 1 })
	on(K, "trim", "#c9a24a")
	bx(K, 27, 44, 11, 12.4, -42, -38, { skip = "k", bottom = true })
	tube(K, 25.4, 45.6, -38.6, -13.4, 77.4, 79.4, 1.4, { bottom = true })
	K:sign("HARBOR & VALE", 35.5, 11.7, -42.1, 15, 1.2, "f", { ink = "#2f3034" })
	-- roof
	H.flat(K, -47, 47, -34, 36, 72, { ph = 1.8, roof = "#8b8780", cope = STONE })
	on(K, "trim", "#a9aeb3")
	tube(K, -32, 8, 0, 26, 72, 79, 0.8)
	H.ac(K, -22, 72, 12, 1.5)
	H.ac(K, -6, 72, 12, 1.5)
	H.vent(K, 24, 72, 18, 4, 1)
	H.vent(K, 29, 72, 18, 4, 1)
	H.planter(K, -47, -20, -39, -36.4, {})
	H.planter(K, 0, 22, -39, -36.4, {})
end

-- Brick office: pilaster grid with big steel windows, front colonnade, glass penthouse and roof terrace.
function M.NB_Office_B(K)
	K:size(80, 80, 60)
	K.tints = { "#a8553f", "#c7a583", "#8b8f84", "#c98f5a", "#7f4f40" }
	local DARK = "#33383f"
	H.slab(K, 80, 80, "#b9b1a4")
	on(K, "trim", "#8d8273")
	bx(K, -36, 36, 0.4, 13, -28, 36.4, { skip = "t" })
	on(K, "paint", "#ffffff")
	bx(K, -36.4, 36.4, 13, 50, -36.4, 36.4, { skip = "t", bottom = true })
	H.shop(K, -18, 0.4, 32, 10, 28, { n = 5, door = { [2] = true }, frame = DARK, kick = "#6e6259", goods = GOODS })
	H.shop(K, 22, 0.4, 24, 10, 28, { n = 4, frame = DARK, kick = "#6e6259" })
	H.door(K, 4, 0.4, 7, 9.6, 28, { double = true, glass = true, transom = true, leaf = "#2f5d50", frame = STONE, t = 1 })
	H.board(K, "INKWELL PRINT", -18, 10.4, 20, 2.4, 28, { board = "#23344d", ink = "#f6e7c4", glow = true })
	for i = 0, 6 do
		local x = -36.2 + i * 12.07
		on(K, "paint", "#e9e9e9")
		bx(K, x - 1.3, x + 1.3, 0.4, 50, -38, -35.4, { skip = "t", bottom = false })
		on(K, "trim", STONE)
		bx(K, x - 1.8, x + 1.8, 0.4, 2.4, -38.5, -35, {})
		bx(K, x - 1.8, x + 1.8, 11.2, 13, -38.5, -35, { bottom = true })
	end
	for f = 0, 2 do
		local y = 15 + f * 11.8
		for i = 0, 5 do
			H.win(K, -30.2 + i * 12.07, y, 7.8, 8, 36.4, { frame = DARK, mv = 2, mh = 1, t = 0.5, out = 0.6, bw = 0.35, arch = if f == 2 then 2 else nil, n = 4 })
		end
		on(K, "trim", STONE)
		bx(K, -35, 35, y - 2, y - 1, -37.3, -36.4, { skip = "klr", bottom = true })
		for _, s in { "l", "r", "k" } do
			side(K, s, function()
				for i = 0, 4 do
					H.win(K, -28.6 + i * 14.3, y, 8.6, 8, 36.4, { flat = true, frame = DARK, mv = 2, mh = 1, t = 0.5, bw = 0.35 })
				end
			end)
		end
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			on(K, "paint", "#e9e9e9")
			for i = 0, 4 do
				bx(K, -35.8 + i * 14.3 + (if i == 4 and s == "l" then 0 else 0), -33.6 + i * 14.3, 0.4, 50, -37.4, -36, { skip = "kt" })
			end
		end)
	end
	side(K, "k", function()
		H.roller(K, -20, 0.4, 12, 9.4, 36.4)
		H.roller(K, 0, 0.4, 12, 9.4, 36.4)
		H.door(K, 16, 0.4, 5, 8.4, 36.4, { leaf = "#4b5560", frame = "#8c9298" })
	end)
	on(K, "trim", STONE)
	tube(K, -38.4, 38.4, -38.4, 38.4, 49, 51, 3, { bottom = true })
	H.flat(K, -36.4, 36.4, -36.4, 36.4, 50, { ph = 2.6, roof = "#a5805c", cope = STONE })
	-- penthouse and terrace
	on(K, "trim", "#4b5058")
	bx(K, -22, 22, 50, 59, 0, 28, { skip = "t" })
	bx(K, -24, 24, 59, 60.2, -3, 30, { bottom = true, top = "#8b8780" })
	H.ribbon(K, 0, 51, 40, 7, 0, 7, { frame = "#4b5058", lit = "#ffe0a4", out = 0.3 })
	for _, s in { "l", "r" } do
		side(K, s, function()
			H.ribbon(K, if s == "l" then -14 else 14, 51, 24, 7, 22, 4, { frame = "#4b5058", lit = "#ffe0a4", out = 0.3 })
		end)
	end
	K:at(CFrame.new(0, 49.6, 0), function()
		H.planter(K, -33, -28, -30, 26, {})
		H.planter(K, 28, 33, -30, 26, {})
		H.planter(K, -20, 20, -33, -29, {})
	end)
	for _, x in { -12, 0, 12 } do
		on(K, "trim", "#f3efe6")
		K:cyl(x, 50, -16, 2, 2.6, 6, { r2 = 2 })
		K:cyl(x, 52.6, -16, 0.2, 5, 4, { noTop = true })
		K:color(if x == 0 then "#c8453a" else "#d9b44a")
		K:cyl(x, 57, -16, 4.4, 1.6, 8, { r2 = 0.2, bottom = true })
	end
	H.ac(K, 14, 60.2, 16, 1.2)
	H.vent(K, -14, 60.2, 18, 3)
end

-- Strip mall: five shops with their own fronts, a covered walk, planters.
function M.NB_Strip(K)
	K:size(150, 70, 26)
	K.tints = { "#e8dcc4", "#d9b48f", "#c9c2b4", "#c98f5a" }
	H.slab(K, 150, 70, "#b9b1a4")
	on(K, "trim", "#8d8273")
	bx(K, -74.4, 74.4, 0.4, 2.4, -20.4, 33.4, {})
	on(K, "paint", "#ffffff")
	bx(K, -74, 74, 2.4, 15, -20, 33, { skip = "t" })
	H.flat(K, -74, 74, -18.6, 33, 15, { ph = 1.8, roof = "#8b8780", cope = "#8c8176", t = 1 })
	local S = {
		{ -60, 27, "PIXEL VIDEO", "#2b5f9a", "#ffe27a", 21 },
		{ -30.6, 29, "SLICE CITY PIZZA", "#c8372b", "#fff3d6", 22 },
		{ 0, 29, "GLOSS NAILS", "#d86c93", "#ffffff", 20 },
		{ 30.6, 29, "HAMMER & NAIL", "#d99a2b", "#2f3034", 21 },
		{ 60, 27, "PAWS & FINS", "#3f8a5a", "#fff3d6", 20 },
	}
	local goods = { { "#4a90c2", "#e4572e", "#f2c14e" }, { "#e0a93a", "#c8372b" }, { "#d86c93", "#f4e6c8", "#8a4f7d" }, { "#8c9298", "#d99a2b", "#c8372b" }, { "#7fb685", "#f2c14e", "#4a90c2" } }
	for i, s in S do
		local x, w, c = s[1], s[2], s[4]
		H.shop(K, x, 0.4, w - 2.4, 10, 20.4, { n = 4, door = { [if i % 2 == 0 then 3 else 2] = true }, frame = c, kick = shade(c, -0.25), leaf = "#f3efe6", goods = goods[i] })
		-- fascia with its own outline
		local hw, y0, y1 = w / 2, 14, s[6]
		local loop
		if i == 1 then
			loop = rect(x, y0, w, y1 - y0)
		elseif i == 2 then
			loop = { { x + hw, y0 }, { x - hw, y0 }, { x - hw, 18.6 }, { x, 25 }, { x + hw, 18.6 } }
		elseif i == 3 then
			loop = arch(x, y0, w, 10, 8, 5)
		elseif i == 4 then
			loop = { { x + hw, y0 }, { x - hw, y0 }, { x - hw, 18.4 }, { x - hw + 5, 21.6 }, { x + hw - 5, 21.6 }, { x + hw, 18.4 } }
		else
			loop = { { x + hw, y0 }, { x - hw, y0 }, { x - hw, 22.6 }, { x + hw, 18.4 } }
		end
		on(K, "trim", c)
		extr(K, loop, -22, -18.6)
		K:color("#f3efe6")
		frame(K, loop, 0.6, 18.4, 4, nil)
		K:sign(s[3], x, (if i == 2 then 17 elseif i == 4 then 17.6 else 17.4), -22.6, w - 3, 4, "f", { ink = s[5], glow = true })
		on(K, "neon", s[5])
		if i ~= 4 then
			bx(K, x - hw + 2, x + hw - 2, 14.7, 15, -22.7, -22.3, { skip = "k", bottom = true })
		end
	end
	-- pizza slice on the roof of the pizza shop
	K:at(CFrame.new(-30.6, 21, -14), function()
		on(K, "trim", "#f2c14e")
		extr(K, { { 3.6, 6 }, { 0, -1.4 }, { -3.6, 6 } }, -0.7, 0.7)
		on(K, "trim", "#b9713a")
		bx(K, -4.2, 4.2, 6, 7.4, -1, 1, { bottom = true })
		on(K, "trim", "#c8372b")
		for _, p in { { -1.4, 4.6 }, { 1.3, 4 }, { 0, 1.8 } } do
			pane(K, round(p[1], p[2], 0.75, 6), -0.95)
		end
	end)
	-- covered walk
	on(K, "trim", "#f3efe6")
	bx(K, -74.6, 74.6, 12.6, 14, -29, -20, { skip = "k", bottom = true, top = "#a39b8c" })
	for i = 0, 10 do
		local x = -73 + i * 14.6
		on(K, "trim", "#f3efe6")
		K:box(x, 0.4, -28, 1, 12.2, 1, { skip = "t" })
		K:color("#8d8273")
		K:box(x, 0.4, -28, 2, 2.4, 2, {})
	end
	for _, x in { -58.4, -14.6, 29.2, 58.4 } do
		H.planter(K, x - 5, x + 5, -34, -30.6, {})
	end
	for _, x in { -34, 8 } do
		on(K, "trim", "#8a5a3a")
		bx(K, x - 3, x + 3, 1.7, 2.2, -26, -24.2, { bottom = true })
		bx(K, x - 3, x + 3, 2.6, 4, -24.4, -24, { bottom = true })
		K:color(IRON)
		bx(K, x - 2.6, x - 2.1, 0.4, 3.4, -25.8, -24, {})
		bx(K, x + 2.1, x + 2.6, 0.4, 3.4, -25.8, -24, {})
	end
	side(K, "k", function()
		for i, s in S do
			H.door(K, s[1] - 7, 0.4, 4.6, 8, 33.4, { leaf = "#4b5560", frame = "#8c9298" })
			H.win(K, s[1] + 5, 7, 7, 4, 33, { flat = true, frame = "#6b6f76", mv = 2 })
		end
		on(K, "trim", "#3f6f4a")
		for _, x in { -16, 44 } do
			K:box(x, 0.4, -36, 8, 5, 3.4, { top = "#2f3034", taper = { 1.08, 1.1 } })
		end
	end)
	for _, s in { "l", "r" } do
		side(K, s, function()
			on(K, "trim", "#c9bda6")
			bx(K, if s == "l" then -32 else -19, if s == "l" then 19 else 32, 11, 12, -74.5, -74, { skip = "k", bottom = true })
		end)
	end
	for i, x in { -58, -20, 6, 40, 62 } do
		H.ac(K, x, 15, 6 + (i % 2) * 10, 1.1)
	end
	H.vent(K, -34, 15, 12, 4, 1)
	H.vent(K, -30, 15, 12, 4, 1)
end

-- Supermarket: long low hall, arched entrance hall with a sun sign, awnings, carts, produce, loading docks.
function M.NB_Grocer(K)
	K:size(130, 90, 32)
	K.tints = { "#e8dcc4", "#d9b48f", "#cfd6cc", "#e6c79a" }
	local GR = "#3f8a4a"
	H.slab(K, 130, 90, "#b9b1a4")
	on(K, "trim", GR)
	bx(K, -62.4, 62.4, 0.4, 3, -28.4, 42.4, {})
	on(K, "paint", "#ffffff")
	bx(K, -62, 62, 3, 20, -28, 42, { skip = "t" })
	H.flat(K, -62, 62, -28, 42, 20, { ph = 2.4, roof = "#8b8780", cope = GR, oz = 0.6, ox = 0.6 })
	on(K, "trim", "#f3efe6")
	bx(K, -62, -24, 16.4, 18, -28.7, -28, { skip = "k", bottom = true })
	bx(K, 24, 62, 16.4, 18, -28.7, -28, { skip = "k", bottom = true })
	-- entrance hall
	local A = arch(0, 0.4, 44, 29.4, 10, 11)
	on(K, "trim", "#f3efe6")
	extr(K, A, -37, -20)
	on(K, "trim", GR)
	frame(K, A, 1.6, 20, 19, { open = true })
	H.shop(K, 0, 0.4, 34, 12, 37, { n = 6, door = { [2] = true, [3] = true, [4] = true, [5] = true }, frame = "#2f5d3a", leaf = "#f3efe6", t = 1, tr = 0.76 })
	H.board(K, "SUN MARKET", 0, 13.6, 32, 5.6, 37, { board = "#d9402f", ink = "#fff3d6", glow = true })
	on(K, "neon", "#ffc83d")
	pane(K, round(0, 24, 2.7, 10), -37.6)
	for i = 0, 9 do
		local a = i / 10 * 2 * pi
		local d, n = V(cos(a), sin(a), 0), V(-sin(a), cos(a), 0)
		local c = V(0, 24, -37.6)
		K:tri(c + d * 3.2 + n * 0.8, c + d * 5, c + d * 3.2 - n * 0.8)
		K:tri(c + d * 3.2 - n * 0.8, c + d * 5, c + d * 3.2 + n * 0.8)
	end
	-- side windows with awnings, produce stands
	for _, m in { -1, 1 } do
		for i = 0, 1 do
			local x = m * (33.4 + i * 18)
			H.win(K, x, 4, 14, 8, 28.4, { flat = true, frame = "#2f5d3a", mv = 2, t = 0.6, lit = "#ffe6b5" })
			H.awning(K, x, 11.4, 16, 28, { c1 = if m < 0 then GR else "#d9402f", c2 = "#f6eedd", n = 8, d = 5, h = 2.8 })
		end
		for i = 0, 2 do
			if m < 0 then
				local x = -28 - i * 9
				on(K, "trim", "#8a5a3a")
				K:box(x, 0.4, -34, 7.4, 2.6, 4, {})
				for j = 0, 1 do
					K:color(({ "#e4572e", "#f2c14e", "#7fb34a", "#e39a3b", "#c2413b", "#8a4f7d" })[i * 2 + j + 1])
					K:box(x - 1.8 + j * 3.6, 3, -34, 3.2, 1.2, 3.4, { taper = 0.6 })
				end
			end
		end
	end
	-- cart shelter with carts
	on(K, "trim", IRON)
	for _, x in { 28, 46 } do
		for _, z in { -41, -34 } do
			K:box(x, 0.4, z, 0.5, 7, 0.5, { skip = "t" })
		end
	end
	K:color("#d9402f")
	K:box(37, 7.4, -37.5, 20, 0.7, 9, { bottom = true })
	for i = 0, 5 do
		K:color("#a9b0b5")
		K:box(31.4 + i * 2, 2, -37.5, 1.6, 1.8, 3, { bottom = true, taper = 1.1, top = "#6b6f76" })
		K:color("#d9402f")
		K:box(30.9 + i * 2, 4, -37.5, 0.3, 0.4, 3.2, { bottom = true })
	end
	K:color("#6b6f76")
	bx(K, 30.4, 42.6, 0.4, 2, -37.8, -37.2, {})
	-- sides, back
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			on(K, "trim", GR)
			bx(K, if m < 0 then -42 else -28, if m < 0 then 28 else 42, 16.4, 17.4, -62.6, -62, { skip = "k", bottom = true })
			for i = 0, 3 do
				H.win(K, m * (-18 + i * 17), 10, 9, 4, 62, { flat = true, frame = "#2f5d3a", mv = 2 })
			end
		end)
	end
	side(K, "k", function()
		for _, x in { -30, -12, 6 } do
			H.roller(K, x, 4, 12, 10, 42.4)
		end
		on(K, "trim", "#8d8a84")
		bx(K, -40, 16, 0.4, 4, -45, -42.4, { skip = "k" })
		H.door(K, 26, 0.4, 5, 8.6, 42.4, { leaf = "#4b5560", frame = "#8c9298" })
		on(K, "trim", "#2f5d3a")
		K:box(42, 0.4, -43.4, 9, 5, 3, { top = "#2f3034" })
	end)
	for i = 0, 2 do
		on(K, "trim", "#f3efe6")
		K:box(-40 + i * 40, 20, 16, 16, 1.6, 7, {})
		on(K, "lit", "#ffe0a4")
		K:box(-40 + i * 40, 21.6, 16, 15, 1.6, 6, { taper = { 0.9, 0.2 } })
	end
	for _, a in { { -44, 0 }, { -30, 0 }, { 34, 2 }, { 48, 2 }, { 48, 30 } } do
		H.ac(K, a[1], 20, a[2], 1.3)
	end
end

-- Chrome diner: rounded streamliner, neon bands, roof sign with a comet, kitchen block behind, outdoor tables.
function M.NB_Diner(K)
	K:size(70, 50, 24)
	K.tints = { "#c8453a", "#2f8a94", "#e6cf8e", "#4a6f9a" }
	local CH, CH2 = "#d3dade", "#aeb8be"
	H.slab(K, 70, 50, "#b9b1a4")
	local function shape(e)
		local r, x1, z0, z1 = 7 + e, 27, -18, 6
		local t = {}
		for _, q in { { x1 - 7, z0 + 7, -90 }, { x1 - 7, z1 - 7, 0 }, { -x1 + 7, z1 - 7, 90 }, { -x1 + 7, z0 + 7, 180 } } do
			for i = 0, 3 do
				local a = math.rad(q[3] + i * 30)
				table.insert(t, { q[1] + cos(a) * r, q[2] + sin(a) * r })
			end
		end
		return t
	end
	local function ring(e, y0, y1, layer, c, o)
		on(K, layer, c)
		K:prism(shape(e), y0, y1, o or { noTop = true })
	end
	ring(0.3, 0.4, 2.4, "trim", "#3a4048", {})
	ring(0, 2.4, 6.4, "paint", "#ffffff")
	ring(0.35, 3.4, 4, "trim", CH, { bottom = true })
	ring(0.35, 4.8, 5.4, "trim", CH, { bottom = true })
	ring(0.5, 6.4, 7.2, "trim", CH2, { bottom = true })
	ring(-0.6, 7.2, 12.2, "lit", "#ffd98f")
	ring(0.5, 12.2, 13.6, "trim", CH, { bottom = true, noTop = true })
	ring(0.9, 13.6, 14.4, "neon", "#ff4a5e", { bottom = true })
	ring(0.5, 14.4, 16, "trim", CH, { noTop = true })
	on(K, "trim", CH2)
	K:prism(shape(0.5), 16, 18, { scale = 0.86, about = { 0, -6 } })
	for _, x in { -20, -13.5, 13.5, 20 } do
		on(K, "trim", CH)
		bx(K, x - 0.5, x + 0.5, 7.2, 12.2, -18.2, -17, { skip = "kt" })
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { -11, -1 } do
				on(K, "trim", CH)
				local c = if s == "l" then -u else u
				bx(K, c - 0.5, c + 0.5, 7.2, 12.2, -27.2, -26, { skip = "kt" })
			end
		end)
	end
	-- entrance
	on(K, "paint", "#ffffff")
	bx(K, -6, 6, 0.4, 15, -23, -16, { skip = "t" })
	on(K, "trim", CH)
	bx(K, -6.8, 6.8, 15, 16.4, -24, -15, { bottom = true })
	bx(K, -5, 5, 0.4, 1.2, -25, -23, { skip = "k" })
	H.door(K, 0, 1.2, 6.6, 9, 23, { double = true, glass = true, leaf = "#c8453a", frame = CH, arch = 2.6, t = 0.8 })
	on(K, "neon", "#ffc83d")
	for _, x in { -5.2, 5.2 } do
		bx(K, x - 0.3, x + 0.3, 1.4, 14.6, -23.5, -23, { skip = "k", bottom = true })
	end
	-- roof sign
	on(K, "trim", IRON)
	for _, x in { -14, 0, 14 } do
		bx(K, x - 0.3, x + 0.3, 16.6, 19.6, -10.4, -9.8, { skip = "t" })
	end
	on(K, "trim", "#23344d")
	extr(K, { { 19, 18.6 }, { -19, 18.6 }, { -21, 21.6 }, { -19, 24.6 }, { 19, 24.6 }, { 21, 21.6 } }, -11, -10)
	on(K, "neon", "#ff4a5e")
	frame(K, { { 18.6, 19 }, { -18.6, 19 }, { -20.4, 21.6 }, { -18.6, 24.2 }, { 18.6, 24.2 }, { 20.4, 21.6 } }, 0.4, 10.9, 0.5)
	K:sign("COMET DINER", 3, 21.6, -11.2, 28, 4.4, "f", { ink = "#ffe9a8", glow = true })
	on(K, "neon", "#ffc83d")
	local star = { 0, 0 }
	for i = 0, 4 do
		local function p(a, r)
			return V(-15.4 + cos(a) * r, 21.6 + sin(a) * r, -11.6)
		end
		local a = math.rad(90 + i * 72)
		K:quad(p(a, 0), p(a - 0.628, 0.9), p(a, 2.3), p(a + 0.628, 0.9))
		K:quad(p(a + 0.628, 0.9), p(a, 2.3), p(a - 0.628, 0.9), p(a, 0))
	end
	-- kitchen block
	on(K, "trim", "#e8e0d0")
	bx(K, -22, 22, 0.4, 14.6, 5, 22, { skip = "f", top = "#8b8780" })
	on(K, "trim", "#c8453a")
	bx(K, -22.4, 22.4, 12.6, 13.6, 5.4, 22.4, { bottom = true })
	side(K, "k", function()
		H.door(K, -8, 0.4, 4.6, 8, 22, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, 4, 5, 8, 4, 22, { flat = true, frame = "#8c9298", mv = 2 })
		on(K, "trim", "#3f6f4a")
		K:box(16, 0.4, -23.6, 7, 4.6, 2.8, { top = "#2f3034" })
	end)
	H.vent(K, -12, 14.6, 14, 4, 1)
	H.vent(K, -7, 14.6, 14, 4, 1)
	H.ac(K, 10, 14.6, 14, 1.2)
	-- tables outside
	for _, p in { { -31, 12 }, { 30, 12 }, { 30, 20 }, { -31, 20 } } do
		on(K, "trim", CH)
		K:cyl(p[1], 0.4, p[2], 0.3, 7.4, 4, { noTop = true })
		K:cyl(p[1], 2.8, p[2], 1.7, 0.4, 8, { bottom = true })
		K:color("#c8453a")
		K:cyl(p[1], 7.2, p[2], 3, 1.4, 8, { r2 = 0.2, bottom = true })
	end
	H.planter(K, -32, -9, -23.6, -20.6, { box = "#8d8a84" })
	H.planter(K, 9, 32, -23.6, -20.6, { box = "#8d8a84" })
end

-- Drive-in: tilted space-age roof, giant burger with a neon orbit, menu lane at the side, picnic tables.
function M.NB_Burger(K)
	K:size(70, 60, 30)
	K.tints = { "#f1e3c4", "#e6a04a", "#d9685a", "#8fc0b8" }
	local RD, YE = "#d9402f", "#f2b632"
	H.slab(K, 70, 60, "#b9b1a4")
	on(K, "trim", "#6b6f76")
	bx(K, 17, 31, 0.4, 0.6, -30, 30, {})
	on(K, "trim", YE)
	for i = 0, 4 do
		bx(K, 23.6, 24.4, 0.6, 0.8, -27 + i * 12, -21 + i * 12, {})
	end
	-- body
	on(K, "trim", RD)
	bx(K, -26.4, 14.4, 0.4, 3, -10.4, 24.4, {})
	on(K, "paint", "#ffffff")
	bx(K, -26, 14, 3, 12, -10, 24, { skip = "t" })
	H.shop(K, -6, 0.4, 36, 11, 10.4, { n = 6, door = { [3] = true, [4] = true }, frame = "#f3efe6", kick = RD, leaf = RD, tr = 0.8 })
	-- tilted roof
	on(K, "trim", RD)
	local function slabRoof(x0, x1, z0, z1, yf, yb, t)
		local a, b, c, d = V(x0, yf, z0), V(x1, yf, z0), V(x1, yb, z1), V(x0, yb, z1)
		local u = V(0, t, 0)
		K:quad(b, a, a + u, b + u)
		K:quad(d, c, c + u, d + u)
		K:quad(a, d, d + u, a + u)
		K:quad(c, b, b + u, c + u)
		K:quad(a + u, d + u, c + u, b + u, "#e9e2d2")
		K:quad(a, b, c, d, "#f3efe6")
	end
	slabRoof(-31, 17, -22, 26, 16.4, 11.6, 1.8)
	on(K, "neon", "#ffc83d")
	bx(K, -31, 17, 16.2, 16.7, -22.4, -22, { skip = "k", bottom = true })
	on(K, "paint", "#eeeeee")
	K:quad(V(-26, 12, 24), V(-26, 12, -10), V(-26, 15.2, -10), V(-26, 11.8, 24))
	K:quad(V(14, 12, -10), V(14, 12, 24), V(14, 11.8, 24), V(14, 15.2, -10))
	qF(K, -26, 14, 12, 15.2, -10)
	for _, x in { -28, 14.6 } do
		on(K, "trim", YE)
		K:quad(V(x + 0.8, 0.4, -20.8), V(x - 0.8, 0.4, -20.8), V(x - 0.8, 16.3, -21), V(x + 0.8, 16.3, -21))
		K:box(x, 0.4, -18, 1.6, 15.6, 5.6, { taper = { 1, 0.25 }, skip = "t" })
	end
	-- burger on a mast
	local bx0, by, bz = -6, 19.4, 6
	on(K, "trim", IRON)
	K:cyl(bx0, 13, bz, 1.2, 7, 8, { noTop = true })
	on(K, "trim", "#d98f45")
	K:cyl(bx0, by, bz, 6, 2, 12, { r2 = 7, bottom = true })
	K:color("#6f9f3f")
	K:cyl(bx0, by + 2, bz, 7.8, 0.7, 12, { r2 = 7.4, bottom = true })
	K:color("#6b3a24")
	K:cyl(bx0, by + 2.7, bz, 7.2, 1.8, 12, {})
	K:color("#f2b632")
	K:box(bx0, by + 4.4, bz, 11.6, 0.6, 11.6, { yaw = 20, bottom = true })
	K:color("#d9402f")
	K:cyl(bx0, by + 5, bz, 6.8, 0.7, 12, { noTop = true })
	K:color("#dd9448")
	K:cyl(bx0, by + 5.7, bz, 7.2, 2, 12, { r2 = 6.4, bottom = true, noTop = true })
	K:cyl(bx0, by + 7.7, bz, 6.4, 2, 12, { r2 = 4.2, noTop = true })
	K:cyl(bx0, by + 9.7, bz, 4.2, 1.1, 12, { r2 = 1.2 })
	K:color("#f6e7c4")
	for i = 0, 7 do
		local a = i * 0.785 + 0.2
		local r = if i % 2 == 0 then 5.4 else 3.6
		K:box(bx0 + cos(a) * r, by + (if i % 2 == 0 then 8.6 else 9.9), bz + sin(a) * r, 0.9, 0.5, 0.5, { yaw = i * 50 })
	end
	-- orbit ring
	K:at(CFrame.new(bx0, by + 4.6, bz) * CFrame.Angles(math.rad(12), 0, math.rad(16)), function()
		on(K, "neon", "#ff5ab0")
		local n = 16
		for i = 0, n - 1 do
			local function p(k, r, y)
				local a = k / n * 2 * pi
				return V(cos(a) * r, y, sin(a) * r)
			end
			K:quad(p(i, 10.4, -0.3), p(i, 10.4, 0.3), p(i + 1, 10.4, 0.3), p(i + 1, 10.4, -0.3))
			K:quad(p(i, 9.8, 0.3), p(i, 9.8, -0.3), p(i + 1, 9.8, -0.3), p(i + 1, 9.8, 0.3))
			K:quad(p(i, 10.4, 0.3), p(i, 9.8, 0.3), p(i + 1, 9.8, 0.3), p(i + 1, 10.4, 0.3))
			K:quad(p(i, 9.8, -0.3), p(i, 10.4, -0.3), p(i + 1, 10.4, -0.3), p(i + 1, 9.8, -0.3))
		end
	end)
	H.board(K, nil, -6, 11.9, 34, 2.6, 10.2, { board = YE, out = 0.6 })
	on(K, "trim", "#23344d")
	extr(K, { { 11, 17.8 }, { -23, 17.8 }, { -24.6, 22.4 }, { 12.6, 22.4 } }, -21.2, -20.2)
	on(K, "neon", "#ffc83d")
	frame(K, { { 10.6, 18.2 }, { -22.6, 18.2 }, { -23.9, 22 }, { 11.9, 22 } }, 0.35, 21.1, 0.45)
	K:sign("ORBIT BURGER", -6, 20.1, -21.4, 31, 3.6, "f", { ink = "#fff3d6", glow = true })
	-- pick-up window, menu boards
	side(K, "r", function()
		H.win(K, 8, 5, 7, 5, 14, { frame = RD, mv = 1, lit = "#ffe6b5", sill = "#f3efe6" })
		H.awning(K, 8, 10, 10, 14, { c1 = RD, c2 = "#f6eedd", n = 6, d = 4, h = 1.8 })
		H.win(K, -3, 5, 5, 5, 14, { flat = true, frame = "#f3efe6", mv = 1 })
		H.win(K, 18, 5, 5, 5, 14, { flat = true, frame = "#f3efe6", mv = 1 })
	end)
	on(K, "trim", IRON)
	bx(K, 32.4, 33, 0.4, 3, 6.6, 7.2, {})
	bx(K, 32.4, 33, 0.4, 3, 12.8, 13.4, {})
	K:color(RD)
	bx(K, 32.2, 33.4, 3, 9.6, 5.6, 14.4, { bottom = true })
	on(K, "night", "#ffe6b5")
	side(K, "l", function()
		qF(K, -13.8, -6.2, 3.6, 8, 32)
		K:sign("MENU", -10, 8.8, 32, 6, 1.2, "f", { ink = "#fff3d6" })
	end)
	side(K, "k", function()
		H.door(K, 16, 0.4, 4.6, 8, 24.4, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, 0, 6, 8, 3.6, 24, { flat = true, frame = "#f3efe6", mv = 2 })
	end)
	side(K, "l", function()
		H.win(K, -6, 5, 14, 5.4, 26, { flat = true, frame = "#f3efe6", mv = 3 })
	end)
	for _, p in { { -31, -26 }, { -20, -27 }, { -8, -27 }, { 4, -27 } } do
		on(K, "trim", "#f3efe6")
		K:box(p[1], 2.8, p[2], 4, 0.4, 2.6, { bottom = true })
		K:box(p[1], 0.4, p[2], 0.7, 2.4, 0.7, { skip = "t" })
		K:color(RD)
		for _, m in { -1, 1 } do
			K:box(p[1], 1.5, p[2] + m * 2.1, 4, 0.4, 0.9, { bottom = true })
		end
	end
	H.planter(K, -34, -29, -14, 24, { box = "#8d8a84" })
end

-- A straight run of closed pitched roof along Z between two gable walls: ridge at (cx, top), eaves at half width hw.
local function gableZ(K, cx, hw, eave, top, z0, z1, t, color, soffit)
	on(K, "trim", color)
	for _, s in { -1, 1 } do
		local e, r = V(cx + s * hw, eave, 0), V(cx, top, 0)
		local u, f, b = V(0, t, 0), V(0, 0, z0), V(0, 0, z1)
		local function q(a, b2, c, d, col)
			if s < 0 then
				K:quad(a, b2, c, d, col)
			else
				K:quad(d, c, b2, a, col)
			end
		end
		q(r + u + b, r + u + f, e + u + f, e + u + b)
		q(e + u + b, e + u + f, e + f, e + b, soffit)
		q(e + b, e + f, r + f, r + b, soffit)
		q(r + f, e + f, e + u + f, r + u + f, soffit)
		q(e + b, r + b, r + u + b, e + u + b, soffit)
	end
end
local function flag(K, x, y, z, h, color, c2)
	on(K, "trim", "#c9ced2")
	K:cyl(x, y, z, 0.35, h, 6, { noTop = true })
	on(K, "trim", GOLD)
	K:cyl(x, y + h, z, 0.6, 0.8, 6, { r2 = 0.2, bottom = true })
	for i, c in { color, c2 } do
		local y0 = y + h - 2.6 * i - 0.4
		on(K, "trim", c)
		K:quad(V(x + 0.3, y0, z), V(x + 7.4, y0 - 0.3, z + 0.9), V(x + 7.4, y0 + 2.3, z + 0.9), V(x + 0.3, y0 + 2.6, z))
		K:quad(V(x + 7.4, y0 - 0.3, z + 0.9), V(x + 0.3, y0, z), V(x + 0.3, y0 + 2.6, z), V(x + 7.4, y0 + 2.3, z + 0.9))
	end
end
local function tree(K, x, z, s, seed)
	on(K, "trim", "#6b4a34")
	K:cyl(x, 0.4, z, 0.8 * s, 6 * s, 5, { noTop = true, r2 = 0.6 * s })
	K:color("#5d8a3f")
	K:blob(x, 0.4 + 9.4 * s, z, 4.8 * s, 4.6 * s, 4.8 * s, seed or 3)
end

-- Picture house: stepped deco front with a neon fin, lit marquee on both sides, posters, big hall behind.
function M.NB_Cinema(K)
	K:size(100, 100, 50)
	K.tints = { "#e6cf9e", "#c8685a", "#7fa8a4", "#d99a7a", "#8a7fa0" }
	local RD, CR = "#a3231d", "#f3ead6"
	H.slab(K, 100, 100, "#b9b1a4")
	on(K, "trim", "#4a3f42")
	bx(K, -47, 47, 0.4, 4, -19, 47, {})
	on(K, "paint", "#e2e2e2")
	bx(K, -46, 46, 4, 32, -18, 46, { skip = "t" })
	H.flat(K, -46, 46, -18, 46, 32, { ph = 2, wall = "#e2e2e2", roof = "#8b8780", cope = "#6b5a50" })
	-- front block, stepping up to the middle
	for i, p in { { 38, 30, -38 }, { 26, 36, -39.4 }, { 15, 41, -40.8 } } do
		on(K, "paint", if i == 2 then "#efefef" else "#ffffff")
		bx(K, -p[1], p[1], 0.4, p[2], p[3], -18, { top = "#8b8780" })
		on(K, "trim", RD)
		local q = ({ 26, 15, 6 })[i]
		for _, m in { -1, 1 } do
			bx(K, min(m * p[1], m * q) - (m < 0 and 0.5 or 0), max(m * p[1], m * q) + (m > 0 and 0.5 or 0), p[2], p[2] + 1.4, p[3] - 0.6, -17.6, { bottom = true })
		end
	end
	-- fluting
	on(K, "trim", CR)
	for _, m in { -1, 1 } do
		for i = 0, 2 do
			bx(K, m * (8 + i * 2.6) - 0.7, m * (8 + i * 2.6) + 0.7, 22.4, 41, -41.8, -40.8, { skip = "kt", bottom = true })
		end
		for i = 0, 1 do
			bx(K, m * (18.6 + i * 4) - 0.8, m * (18.6 + i * 4) + 0.8, 22.4, 36, -40.4, -39.4, { skip = "kt", bottom = true })
		end
	end
	-- fin with neon and letters
	on(K, "trim", RD)
	bx(K, -5, 5, 21, 48, -44, -30, { bottom = true })
	bx(K, -3.4, 3.4, 48, 50.4, -43, -32, {})
	on(K, "neon", "#ffc83d")
	for _, x in { -4.6, 4.6 } do
		bx(K, x - 0.35, x + 0.35, 21.6, 47.6, -44.5, -44, { skip = "k", bottom = true })
	end
	K:sign("P\nA\nL\nO\nM\nA", 0, 34.8, -44.2, 7, 25, "f", { ink = "#ffe9a8", glow = true })
	-- marquee
	on(K, "trim", RD)
	K:prism({ { -24, -39 }, { -15, -49.4 }, { 15, -49.4 }, { 24, -39 } }, 13, 21, { bottom = true, top = "#6b1712" })
	on(K, "neon", "#ff4a5e")
	K:prism({ { -24.5, -39 }, { -15.2, -49.9 }, { 15.2, -49.9 }, { 24.5, -39 } }, 13.4, 14, { noTop = true })
	K:prism({ { -24.5, -39 }, { -15.2, -49.9 }, { 15.2, -49.9 }, { 24.5, -39 } }, 20.2, 20.8, { noTop = true })
	on(K, "night", "#fff0c8")
	qF(K, -14.2, 14.2, 14.8, 19.6, -49.7)
	K:sign("NOW SHOWING  NIGHT TIDE\nTHE LAST TRAM  8 PM", 0, 17.2, -49.8, 27, 4.4, "f", { ink = "#2a1a18" })
	for _, m in { -1, 1 } do
		local ang = math.deg(math.atan2(10.4, 9))
		move(K, m * 19.5, 0, -44.2, -m * ang, function()
			on(K, "night", "#fff0c8")
			qF(K, -5.8, 5.8, 14.8, 19.6, -0.4)
			K:sign("NIGHT\nTIDE", 0, 17.2, -0.5, 10.6, 4.4, "f", { ink = "#a3231d" })
		end)
	end
	-- entrance: doors, ticket booth, posters
	H.shop(K, 0, 0.4, 26, 10.6, 40.8, { n = 6, door = { [1] = true, [2] = true, [5] = true, [6] = true }, frame = "#c9a24a", kick = RD, leaf = RD, tr = 0.8 })
	on(K, "trim", CR)
	K:cyl(0, 0.4, -42.8, 3, 3.4, 8, {})
	on(K, "lit", "#ffe0a4")
	K:cyl(0, 3.8, -42.8, 2.6, 4.4, 8, { noTop = true })
	on(K, "trim", RD)
	K:cyl(0, 8.2, -42.8, 3.2, 1.2, 8, { bottom = true })
	for i, x in { -34, -21, 21, 34 } do
		local at = if abs(x) > 26 then 38 else 39.4
		on(K, "trim", "#c9a24a")
		frame(K, rect(x, 3, 6, 8.6), 0.7, at, 0.8)
		qF(K, x - 3, x + 3, 3, 11.6, -at - 0.2, ({ "#23344d", "#c96a2b", "#3f6f5a", "#6b4a86" })[i])
		pane(K, round(x, 8, 1.7, 8), -at - 0.4, ({ "#f2c14e", "#f6e7c4", "#e4572e", "#e9a79a" })[i])
		qF(K, x - 2.2, x + 2.2, 4, 5, -at - 0.4, "#f6e7c4")
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			on(K, "paint", "#ffffff")
			for i = 0, 4 do
				bx(K, m * (-14 + i * 14) - 1.4, m * (-14 + i * 14) + 1.4, 4, 31, -47, -46, { skip = "k" })
			end
			H.door(K, m * 20.6, 0.4, 6, 8.4, 47, { double = true, leaf = "#4b5560", frame = "#8c9298" })
			on(K, "trim", RD)
			bx(K, if m < 0 then -46 else -18, if m < 0 then 18 else 46, 26, 27.4, -47.3, -46, { skip = "k", bottom = true })
			on(K, "trim", CR)
			frame(K, rect(m * -28, 6, 9, 12), 0.7, 38, 0.7)
			qF(K, m * -28 - 4.5, m * -28 + 4.5, 6, 18, -38.2, "#23344d")
		end)
	end
	side(K, "k", function()
		H.door(K, -20, 0.4, 7, 9, 47, { double = true, leaf = "#4b5560", frame = "#8c9298" })
		H.door(K, 20, 0.4, 7, 9, 47, { double = true, leaf = "#4b5560", frame = "#8c9298" })
		on(K, "paint", "#ffffff")
		for i = 0, 5 do
			bx(K, -45 + i * 17.6, -42.4 + i * 17.6, 4, 31, -47, -46, { skip = "k" })
		end
	end)
	H.ac(K, -26, 32, 6, 1.8)
	H.ac(K, -8, 32, 6, 1.8)
	H.ac(K, 20, 32, 24, 1.6)
	H.vent(K, 6, 32, 30, 5, 1.2)
	H.hut(K, 32, 32, 6, 12, 12, 7, { wall = "#d8d8d8", roof = "#6b5a50", yaw = 0 })
end

-- Gym: glass front under a tilted roof, neon bolt, dumbbell on the roof, colour stripes.
function M.NB_Gym(K)
	K:size(80, 70, 34)
	K.tints = { "#4a515c", "#c8453a", "#3f6f8a", "#d9c9a8", "#6f8f5a" }
	local YE, DARK = "#f2c02e", "#2a2e35"
	H.slab(K, 80, 70, "#b9b1a4")
	on(K, "trim", DARK)
	bx(K, -38, 38, 0.4, 3, -28.4, 33.4, {})
	on(K, "paint", "#ffffff")
	bx(K, -37.4, 37.4, 3, 24, -28, 33, { skip = "t" })
	H.flat(K, -37.4, 37.4, -28, 33, 24, { ph = 1.6, roof = "#8b8780", cope = DARK })
	-- glass front
	H.shop(K, -8, 0.4, 56, 19, 28.4, { n = 9, door = { [5] = true, [6] = true }, frame = DARK, kick = DARK, leaf = YE, tr = 0.54, t = 1.2 })
	for i = 0, 4 do
		local x = ({ -32.7, -26.5, 0, 4.5, 10.8 })[i + 1]
		if i ~= 2 then
			on(K, "trim", ({ "#c8453a", YE, YE, "#4a90c2", "#c8453a" })[i + 1])
			qF(K, x - 1.8, x + 1.8, 2, 3.4, -28.9)
			qF(K, x - 0.25, x + 0.25, 3.4, 6.6, -28.9)
			qF(K, x - 2.2, x + 2.2, 6.4, 7, -28.9)
		end
	end
	-- entrance tower
	on(K, "trim", YE)
	bx(K, 22, 38, 0.4, 32, -31, -14, { top = "#8b8780" })
	on(K, "trim", DARK)
	bx(K, 23.4, 36.6, 2, 30.4, -31.4, -31, { skip = "k", bottom = true })
	on(K, "neon", "#ffe14a")
	pane(K, { { 27.6, 16.6 }, { 26.6, 16.6 }, { 28.6, 22.4 }, { 33.2, 22.4 } }, -31.8)
	pane(K, { { 31.6, 17.8 }, { 27.2, 10 }, { 28.8, 20 }, { 33.4, 20 } }, -31.7)
	K:sign("VOLT\nGYM", 30, 6.4, -31.5, 11.6, 7, "f", { ink = "#ffe14a", glow = true })
	K:sign("24H", 30, 26.6, -31.5, 9, 4.4, "f", { ink = "#ffffff", glow = true })
	-- tilted roof blade
	on(K, "trim", DARK)
	local function plate(x0, x1, z0, z1, yl, yr, t)
		local a, b, c, d, u = V(x0, yl, z0), V(x1, yr, z0), V(x1, yr, z1), V(x0, yl, z1), V(0, t, 0)
		K:quad(b, a, a + u, b + u)
		K:quad(d, c, c + u, d + u)
		K:quad(a, d, d + u, a + u)
		K:quad(c, b, b + u, c + u)
		K:quad(a + u, d + u, c + u, b + u)
		K:quad(a, b, c, d)
	end
	plate(-40, 22, -35, -20, 27.4, 21.8, 1.4)
	on(K, "neon", "#ffe14a")
	plate(-40, 22, -35.4, -35, 27.8, 22.2, 0.5)
	on(K, "trim", DARK)
	for _, x in { -36, -20 } do
		bx(K, x - 0.6, x + 0.6, 0.4, 27 - (x + 40) * 0.09, -33.6, -32.4, { skip = "t" })
	end
	-- dumbbell
	K:at(CFrame.new(-6, 30.4, 2) * CFrame.Angles(0, math.rad(20), 0), function()
		on(K, "trim", "#c9ced2")
		K:wheel(0, 0, 0, 0.8, 16, 8)
		for _, m in { -1, 1 } do
			K:color(YE)
			K:wheel(m * 6.4, 0, 0, 4.4, 2, 10)
			K:color(DARK)
			K:wheel(m * 8.4, 0, 0, 3.4, 1.8, 10)
			K:color("#6b6f76")
			K:box(m * 5, -6.4, 0, 1.6, 4.4, 3, {})
		end
	end)
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			for i = 0, 3 do
				if not (s == "r" and i == 0) then
					H.win(K, m * (-20 + i * 14), 12, 10, 6, 37.4, { flat = true, frame = DARK, mv = 2 })
				end
			end
			on(K, "trim", YE)
			bx(K, if m < 0 then -33 else -13.6, if m < 0 then (if s == "l" then 28 else 13) else 33, 7, 8.4, -37.8, -37.4, { skip = "k", bottom = true })
		end)
	end
	side(K, "k", function()
		H.roller(K, -20, 0.4, 12, 10, 33.4)
		H.door(K, 0, 0.4, 5, 8.4, 33.4, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, 20, 13, 16, 5, 33, { flat = true, frame = DARK, mv = 3 })
		H.win(K, -8, 13, 16, 5, 33, { flat = true, frame = DARK, mv = 3 })
	end)
	H.ac(K, -24, 24, 20, 1.4)
	H.ac(K, 14, 24, 20, 1.4)
	H.ac(K, 26, 24, 4, 1.2)
	H.vent(K, -10, 24, 24, 4, 1)
end

-- Filling station: big lit canopy on four posts, two islands with pumps, shop, car wash and price pylon.
function M.NB_Fuel(K)
	K:size(110, 90, 26)
	K.tints = { "#f1ead8", "#d9e0dc", "#e6c79a", "#c9d6dc" }
	local G1, G2, W = "#1f8a78", "#f2b632", "#f6f1e4"
	H.slab(K, 110, 90, "#6b6964")
	on(K, "trim", "#b9b1a4")
	bx(K, -54, 54, 0.4, 0.9, 13, 44.6, {})
	-- canopy
	on(K, "trim", W)
	for _, x in { -20, 20 } do
		for _, z in { -29, -9 } do
			K:color(W)
			K:box(x, 0.4, z, 2.2, 16, 2.2, { skip = "t" })
			K:color(G1)
			K:box(x, 0.4, z, 2.8, 4, 2.8, {})
		end
	end
	K:color(W)
	bx(K, -34, 34, 16, 17, -39, 1, { bottom = true })
	K:color(G1)
	bx(K, -34.6, 34.6, 17, 20, -39.6, 1.6, { bottom = true, top = "#a9aeb0" })
	K:color(G2)
	bx(K, -34.9, 34.9, 17, 17.7, -39.9, 1.9, { bottom = true, skip = "t" })
	on(K, "night", "#fff6dc")
	for _, x in { -24, -8, 8, 24 } do
		for _, z in { -28, -10 } do
			bx(K, x - 2.4, x + 2.4, 15.7, 16, z - 1.4, z + 1.4, { skip = "t", bottom = true })
		end
	end
	for _, s in { { "f", 39.6, 0 }, { "k", 1.6, 0 }, { "l", 34.6, 19 }, { "r", 34.6, -19 } } do
		side(K, s[1], function()
			K:sign("KOLIBRI", s[3], 18.9, -s[2] - 0.2, 18, 2.2, "f", { ink = "#ffffff", glow = true })
		end)
	end
	-- islands and pumps
	for _, z in { -29, -9 } do
		on(K, "trim", "#d3cec2")
		bx(K, -24, 24, 0.4, 1.1, z - 2, z + 2, {})
		for _, x in { -13, 0, 13 } do
			on(K, "trim", W)
			K:box(x, 1.1, z, 3.4, 5.6, 2, {})
			K:color(G1)
			K:box(x, 6.7, z, 3.8, 1.5, 2.4, { bottom = true })
			for _, m in { -1, 1 } do
				K:color("#23303a")
				K:box(x, 4.2, z + m * 1.05, 2.4, 1.6, 0.3, { bottom = true })
				K:color(G2)
				K:box(x + 0.9, 2, z + m * 1.15, 0.7, 1.7, 0.5, { bottom = true })
			end
		end
		K:color("#d9402f")
		K:box(-22, 1.1, z, 1.6, 3, 1.6, {})
	end
	-- shop
	on(K, "trim", G1)
	bx(K, -50.4, 10.4, 0.9, 3, 17.6, 43.4, {})
	on(K, "paint", "#ffffff")
	bx(K, -50, 10, 3, 13, 18, 43, { skip = "t" })
	H.flat(K, -50, 10, 18, 43, 13, { ph = 1.6, roof = "#8b8780" })
	on(K, "trim", G1)
	bx(K, -51, 11, 12.4, 16, 15.4, 18, { skip = "k", bottom = true })
	K:color(G2)
	bx(K, -51.3, 11.3, 12.4, 13.1, 15.1, 18, { skip = "k", bottom = true })
	K:sign("KOLIBRI MART", -26, 14.6, 15.2, 26, 2.4, "f", { ink = "#ffffff", glow = true })
	K:sign("COFFEE  -  ICE  -  SNACKS", 0, 14.6, 15.2, 19, 1.6, "f", { ink = "#ffe9a8", glow = true })
	H.shop(K, -20, 0.9, 54, 9.6, -17.6, { n = 9, door = { [5] = true }, frame = W, kick = G1, leaf = G2, goods = { "#e4572e", "#f2c14e", "#4a90c2", "#7fb685" } })
	-- ice box and gas cage
	on(K, "trim", "#4a90c2")
	bx(K, -49, -44, 0.9, 6.4, 12.6, 16, { top = "#d9e6ec" })
	K:sign("ICE", -46.5, 3.8, 12.4, 4, 2.4, "f", { ink = "#ffffff" })
	-- car wash
	on(K, "paint", "#ffffff")
	bx(K, 18, 21, 0.9, 15, 12, 43, { skip = "t" })
	bx(K, 41, 44, 0.9, 15, 12, 43, { skip = "t" })
	on(K, "trim", G1)
	bx(K, 17.4, 44.6, 15, 18, 11.4, 43.6, { bottom = true, top = "#8b8780" })
	K:sign("CAR WASH", 31, 16.5, 11.2, 20, 2.2, "f", { ink = "#ffffff", glow = true })
	for i, c in { "#4a90c2", "#d9402f", "#4a90c2" } do
		on(K, "trim", c)
		K:cyl(23.4, 1.2, 16 + i * 6, 1.8, 11, 7, {})
		K:cyl(38.6, 1.2, 16 + i * 6, 1.8, 11, 7, {})
	end
	side(K, "k", function()
		H.door(K, 0, 0.9, 5, 8.4, 43.4, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, 20, 7, 12, 3.6, 43, { flat = true, frame = "#6b6f76", mv = 3 })
		H.win(K, 40, 7, 8, 3.6, 43, { flat = true, frame = "#6b6f76", mv = 2 })
	end)
	side(K, "l", function()
		H.win(K, -30, 6, 10, 4.4, 50, { flat = true, frame = "#6b6f76", mv = 2 })
	end)
	H.ac(K, -36, 13, 32, 1.2)
	H.ac(K, -20, 13, 32, 1.2)
	H.vent(K, -4, 13, 34, 3)
	-- pylon
	on(K, "trim", "#b9b1a4")
	K:box(46, 0.4, -36, 10, 1, 5, {})
	K:color(G1)
	K:box(46, 1.4, -36, 8, 24, 2, {})
	for _, s in { "f", "k" } do
		side(K, s, function()
			local at, u = if s == "f" then 37 else -35, if s == "f" then 46 else -46
			on(K, "trim", "#23303a")
			for i = 0, 2 do
				bx(K, u - 3.4, u + 3.4, 3.4 + i * 4, 6.8 + i * 4, -at - 0.3, -at, { skip = "k", bottom = true })
				K:sign(({ "DIESEL 1.72", "SUPER 1.89", "REGULAR 1.64" })[i + 1], u, 5.1 + i * 4, -at - 0.4, 6.4, 2.6, "f", { ink = "#ffe14a", glow = true })
			end
			-- drop mark
			on(K, "neon", "#f2b632")
			pane(K, { { u + 1, 16.8 }, { u - 1, 16.8 }, { u - 2.2, 18 }, { u - 2.4, 19.6 }, { u - 1.6, 21.4 }, { u, 24.2 }, { u + 1.6, 21.4 }, { u + 2.4, 19.6 }, { u + 2.2, 18 } }, -at - 0.4)
			on(K, "trim", W)
			K:sign("K", u, 19.4, -at - 0.6, 3, 3, "f", { ink = G1 })
		end)
	end
	H.planter(K, 38, 54, -33, -30.6, {})
	H.planter(K, -54, -40, -44, -40, {})
end

-- L-shaped two-storey motel: galleries with doors, corner office, pool, parking bays and a tall neon palm sign.
function M.NB_Motel(K)
	K:size(150, 110, 32)
	K.tints = { "#f0b9a0", "#8fc7bd", "#f1e3c4", "#e6cf7e", "#d98f8f" }
	local TEAL3, W = "#2f8f8a", "#f6f1e4"
	H.slab(K, 150, 110, "#6b6964")
	on(K, "trim", "#c4bba9")
	bx(K, -74.6, 74.6, 0.4, 0.9, 19, 54.6, {})
	bx(K, 37, 74.6, 0.4, 0.9, -52, 19, {})
	-- wings
	on(K, "paint", "#ffffff")
	bx(K, -71, 71, 0.9, 22, 28, 52, { skip = "t" })
	bx(K, 46, 71, 0.9, 22, -30, 28, { skip = "tk" })
	on(K, "trim", TEAL3)
	bx(K, -73, 73, 22, 23.6, 20, 54, { bottom = true, top = "#d9d2c2" })
	bx(K, 38, 73, 22, 23.6, -32, 20, { bottom = true, top = "#d9d2c2", skip = "k" })
	on(K, "trim", W)
	bx(K, -71, 71, 11, 11.8, 20.6, 28, { skip = "k", bottom = true })
	bx(K, 38.6, 46, 11, 11.8, -30, 20.6, { skip = "rk", bottom = true })
	local doorC = { "#2f8f8a", "#d9653f", "#e0a93a" }
	local function room(u, y, at, i)
		on(K, "trim", W)
		bx(K, u - 5.6, u - 0.4, y, y + 8.4, -at - 0.3, -at, { skip = "k" })
		on(K, "trim", doorC[i % 3 + 1])
		qF(K, u - 4.9, u - 1.1, y, y + 7.7, -at - 0.5)
		H.win(K, u + 3.4, y + 2.4, 4.6, 4.6, at, { flat = true, frame = W, mv = 1, t = 0.5 })
	end
	local function gallery(x0, x1, at, d, n)
		-- posts and railing in front of a wall
		on(K, "trim", W)
		for i = 0, n do
			local x = x0 + 0.5 + (x1 - x0 - 1) * i / n
			bx(K, x - 0.45, x + 0.45, 0.9, 22, -at - d + 0.1, -at - d + 0.9, { skip = "t" })
		end
		on(K, "trim", TEAL3)
		for _, y in { 12.6, 14.8 } do
			bx(K, x0, x1, y, y + 0.5, -at - d + 0.3, -at - d + 0.7, { bottom = true })
		end
	end
	K:at(CFrame.new(0, 0, 0), function()
		for f = 0, 1 do
			for i = 0, 7 do
				room(-63.4 + i * 13.4, if f == 0 then 0.9 else 11.8, -28, i + f)
			end
		end
		gallery(-57, 39, -28, 7.4, 7)
		on(K, "trim", W)
		bx(K, -71, -70.2, 0.9, 22, 20.7, 21.5, { skip = "t" })
	end)
	side(K, "l", function()
		for f = 0, 1 do
			for i = 0, 2 do
				room(-10 + i * 14, if f == 0 then 0.9 else 11.8, -46, i + f + 1)
			end
		end
		gallery(-20.4, 30, -46, 7.4, 4)
	end)
	-- stairs at the end of the long wing
	on(K, "trim", W)
	for i = 0, 9 do
		bx(K, -70 + i * 1.3, -68.7 + i * 1.3, 0.9 + i * 1.09, 1.99 + i * 1.09, 20.8, 25, { bottom = true })
	end
	on(K, "trim", TEAL3)
	do
		local p, q = V(-70, 5.2, 20.9), V(-57, 15.2, 20.9)
		K:at(CFrame.lookAt((p + q) / 2, q), function()
			K:box(0, -0.25, 0, 0.45, 0.5, (q - p).Magnitude, { bottom = true })
		end)
		bx(K, -70.3, -69.9, 0.9, 5.4, 20.7, 21.1, {})
	end
	-- office
	on(K, "trim", TEAL3)
	bx(K, 41.6, 72.4, 0.9, 2.6, -50.4, -29.6, {})
	on(K, "paint", "#f2f2f2")
	bx(K, 42, 72, 2.6, 13, -50, -30, { skip = "t" })
	H.shop(K, 57, 0.9, 27, 10.4, 50, { n = 5, door = { [3] = true }, frame = W, kick = TEAL3, leaf = "#d9653f" })
	side(K, "l", function()
		H.shop(K, 40, 0.9, 16, 10.4, -42, { n = 3, frame = W, kick = TEAL3 })
	end)
	on(K, "trim", "#d9653f")
	K:prism({ { 38, -54 }, { 74, -54 }, { 74, -29.6 }, { 38, -29.6 } }, 13, 14.6, { bottom = true, top = "#d9d2c2" })
	H.board(K, "OFFICE", 57, 14.6, 16, 3.4, 52, { board = TEAL3, ink = "#fff3d6", glow = true, out = 0.8 })
	-- backs and ends
	side(K, "k", function()
		for f = 0, 1 do
			for i = 0, 6 do
				H.win(K, -60 + i * 20, 5.4 + f * 10.9, 5, 3, 52, { flat = true, frame = W, t = 0.5 })
			end
		end
	end)
	side(K, "r", function()
		for f = 0, 1 do
			for i = 0, 4 do
				H.win(K, -22 + i * 16, 5.4 + f * 10.9, 5, 3, 71, { flat = true, frame = W, t = 0.5 })
			end
		end
	end)
	-- pool
	on(K, "trim", "#d8cdb8")
	bx(K, -70, -18, 0.4, 0.8, -22, 16, {})
	on(K, "trim", W)
	tube(K, -58, -28, -14, 8, 0.8, 1.5, 1.2)
	on(K, "trim", "#37b3cc")
	qT(K, -56.8, -29.2, -12.8, 6.8, 1.1)
	for i, p in { { -64, -10 }, { -64, -2 }, { -64, 6 }, { -23, -8 }, { -23, 2 } } do
		on(K, "trim", if i % 2 == 0 then "#d9653f" else W)
		K:box(p[1], 1.3, p[2], 6, 0.4, 2.4, { bottom = true })
		K:at(CFrame.new(p[1] + (if p[1] < -40 then -2.6 else 2.6), 1.6, p[2]) * CFrame.Angles(0, 0, if p[1] < -40 then 0.6 else -0.6), function()
			K:box(0, 0, 0, 0.4, 2.6, 2.4, {})
		end)
	end
	for i, p in { { -65, -16 }, { -22.6, 10 } } do
		on(K, "trim", W)
		K:cyl(p[1], 0.8, p[2], 0.25, 8, 4, { noTop = true })
		K:color(if i == 1 then "#e0a93a" else "#d9653f")
		K:cyl(p[1], 8, p[2], 4.4, 1.8, 8, { r2 = 0.2, bottom = true })
	end
	-- parking bays
	for i = 0, 5 do
		on(K, "trim", "#ece7da")
		bx(K, -14 + i * 9.4, -13.5 + i * 9.4, 0.4, 0.55, 1, 18, { skip = "" })
	end
	H.planter(K, -70, -30, -52, -47, { box = "#c4bba9" })
	H.planter(K, 14, 34, -52, -48, { box = "#c4bba9" })
	-- sign
	local sx, sz = -10, -49
	on(K, "trim", "#c4bba9")
	K:box(sx, 0.4, sz, 16, 1.6, 5, {})
	K:color(TEAL3)
	bx(K, sx - 6.4, sx - 5, 2, 30, sz - 0.7, sz + 0.7, {})
	bx(K, sx + 5, sx + 6.4, 2, 26, sz - 0.7, sz + 0.7, {})
	on(K, "trim", "#23304a")
	bx(K, sx - 9, sx + 9, 14, 25, sz - 1.1, sz + 1.1, { bottom = true })
	K:color("#d9653f")
	bx(K, sx - 7, sx + 7, 9.6, 13, sz - 0.9, sz + 0.9, { bottom = true })
	for _, s in { "f", "k" } do
		side(K, s, function()
			local u, at = if s == "f" then sx else -sx, if s == "f" then -sz + 1.1 else sz + 1.1
			on(K, "neon", "#ff5a8a")
			frame(K, rect(u, 14.6, 16.8, 9.8), 0.4, at - 0.1, 0.4)
			K:sign("NEON PALM\nMOTEL", u, 19.5, -at - 0.2, 15.6, 8.6, "f", { ink = "#ffe9a8", glow = true })
			K:sign("VACANCY", u, 11.3, -at, 12, 2.6, "f", { ink = "#ffffff", glow = true })
		end)
	end
	-- neon palm on the taller post
	on(K, "neon", "#49e08a")
	for i = 0, 5 do
		local a = math.rad(-20 + i * 44)
		local c, d = V(sx - 5.7, 30.4, sz), V(cos(a), sin(a) * 0.7 + 0.1, 0)
		local tip, mid = c + d * 6 - V(0, 1.6, 0), c + d * 3.2 + V(0, 0.7, 0)
		K:quad(c - V(0, 0.4, 0.2), tip - V(0, 0, 0.2), mid + V(0, 0.2, -0.2), c + V(0, 0.4, -0.2))
		K:quad(c + V(0, 0.4, 0.2), mid + V(0, 0.2, 0.2), tip + V(0, 0, 0.2), c - V(0, 0.4, -0.2))
		K:quad(c + V(0, 0.4, -0.2), mid + V(0, 0.2, -0.2), tip - V(0, 0, 0.2), c - V(0, 0.4, 0.2))
		K:quad(c - V(0, 0.4, -0.2), tip + V(0, 0, 0.2), mid + V(0, 0.2, 0.2), c + V(0, 0.4, 0.2))
	end
	H.ac(K, -40, 23.6, 40, 1.2)
	H.ac(K, 0, 23.6, 40, 1.2)
	H.ac(K, 58, 23.6, 0, 1.2)
end

-- Car repair: three gabled bays, office, tyre on the roof sign. The middle bay is a real opening, x -20.4 to -5.6, and
-- nothing lies behind it: BuildGarages puts the garage in there.
function M.NB_AutoShop(K)
	K:size(90, 70, 26)
	K.tints = { "#d9d2c2", "#c98f5a", "#8fa3a8", "#b5674a" }
	local RD, DARK, YE = "#c8372b", "#33383f", "#f2b632"
	H.slab(K, 90, 70, "#8d8a84")
	on(K, "trim", DARK)
	-- the plinth: only its outside and the ledge on top, the rest would lie in the garage
	bx(K, -43.4, 43.4, 0.4, 3, -12.4, 33.4, { skip = "ft" })
	for _, x in { { -43.4, -40.4 }, { -25.6, -20.4 }, { -5.6, -0.4 }, { 14.4, 43.4 } } do
		qF(K, x[1], x[2], 0.4, 3, -12.4)
		qT(K, x[1], x[2], -12.4, -12, 3)
	end
	for _, x in { -33, 7 } do -- behind the shut doors
		qF(K, x - 7.4, x + 7.4, 0.4, 3, -12.05)
	end
	qT(K, -43.4, 43.4, 33, 33.4, 3)
	qT(K, -43.4, -43, -12, 33, 3)
	qT(K, 43, 43.4, -12, 33, 3)
	on(K, "paint", "#ffffff")
	bx(K, -43, 17, 3, 16, -12, 33, { skip = "f" , top = "#8b8780" })
	bx(K, 17, 43, 3, 13.4, -12, 33, { skip = "t" })
	H.flat(K, 17, 43, -12, 33, 13.4, { ph = 1.6, roof = "#8b8780", cope = RD })
	for i = 0, 2 do
		local cx = -33 + i * 20
		on(K, "paint", "#ffffff")
		pane(K, { { cx + 10, 13.4 }, { cx - 10, 13.4 }, { cx - 10, 16 }, { cx, 22 }, { cx + 10, 16 } }, -12)
		qF(K, cx - 10, cx - 7.4, 3, 13.4, -12)
		qF(K, cx + 7.4, cx + 10, 3, 13.4, -12)
		side(K, "k", function()
			K:tri(V(-cx + 10, 16, -33), V(-cx - 10, 16, -33), V(-cx, 22, -33))
		end)
		gableZ(K, cx, if i == 1 then 10 else 10, 16, 22, -14.6, 34.6, 1.2, RD, "#8a2219")
		on(K, "trim", DARK)
		frame(K, rect(cx, 0.4, 14.8, 13), 1, 12, 1, { open = true })
		local y0 = 0.6
		local n = if i == 1 then 0 else floor((13.4 - y0) / 2.5)
		for j = 0, n - 1 do
			local a = y0 + (13.4 - y0) * j / n
			qF(K, cx - 7.4, cx + 7.4, a + 0.12, a + (13.4 - y0) / n - 0.12, -12.4, if j == n - 2 then "#3a4a5c" else "#dcd7cb")
		end
		if i ~= 1 then
			qF(K, cx - 7.4, cx + 7.4, y0, 13.4, -12.2, "#8f8b82")
		end
		on(K, "trim", YE)
		pane(K, round(cx, 17.4, 1.9, 8), -12.3)
		K:sign(tostring(3 - i), cx, 17.4, -12.45, 2.6, 2.8, "f", { ink = "#23262b" })
	end
	-- office
	H.shop(K, 30, 0.4, 23, 9.6, 12.4, { n = 4, door = { [4] = true }, frame = DARK, kick = RD, leaf = YE, goods = { "#c8372b", "#8c9298", "#f2b632" } })
	H.board(K, "TORQUE BROS AUTO", 30, 10.8, 25, 3.8, 12, { board = RD, rim = YE, ink = "#fff3d6", glow = true, out = 1 })
	side(K, "r", function()
		H.win(K, 0, 5, 9, 5, 43, { flat = true, frame = DARK, mv = 2 })
		H.win(K, 18, 5, 9, 5, 43, { flat = true, frame = DARK, mv = 2 })
	end)
	side(K, "l", function()
		for _, u in { -20, -6 } do
			H.win(K, u, 8, 9, 4, 43, { flat = true, frame = DARK, mv = 2 })
		end
	end)
	side(K, "k", function()
		H.roller(K, 13, 0.4, 14, 11, 33.4, {})
		H.win(K, 33, 7, 10, 4, 33, { flat = true, frame = DARK, mv = 2 })
		H.door(K, -8, 0.4, 5, 8.4, 33.4, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, -30, 5, 10, 4, 33, { flat = true, frame = DARK, mv = 2 })
	end)
	-- tyre and spanner on the office roof
	on(K, "trim", DARK)
	bx(K, 29.4, 30.6, 13.4, 16, 0, 1.2, {})
	K:at(CFrame.new(30, 20.6, 0.6) * CFrame.Angles(0, math.rad(90), 0), function()
		K:color("#2a2c30")
		K:wheel(0, 0, 0, 5.4, 3, 14)
		K:color("#c9ced2")
		K:wheel(0, 0, 0, 3.2, 3.6, 10)
		K:color(RD)
		K:wheel(0, 0, 0, 1, 4.2, 6)
	end)
	-- tyres, drums, bollards
	for i, p in { { 14.8, -16.4 }, { 11.4, -17.4 }, { 41, -17 } } do
		for j = 0, (if i == 2 then 1 else 2) do
			on(K, "trim", if j % 2 == 0 then "#2a2c30" else "#383b40")
			K:cyl(p[1] - 2, 0.4 + j * 1.1, p[2], 1.7, 1.05, 8, { top = "#17181b" })
		end
	end
	for i, c in { "#2b5f86", "#c8372b", "#2b5f86" } do
		on(K, "trim", c)
		K:cyl(-41.4 + (i - 1) * 2.8 - (i == 3 and 4 or 0), 0.4, if i == 3 then -18.4 else -16, 1.2, 3.4, 8, { top = "#8c9298" })
	end
	on(K, "trim", YE)
	for _, x in { -43, -23, -3 } do
		K:cyl(x + (if x == -43 then 0.6 else 0), 0.4, -20.6, 0.5, 3, 6, {})
	end
	for _, x in { 4, 16, 28 } do
		on(K, "trim", "#ece7da")
		bx(K, x + 8, x + 8.5, 0.4, 0.55, -34, -23, {})
	end
	H.ac(K, 36, 13.4, 22, 1.2)
	H.vent(K, 24, 13.4, 24, 3)
end

-- Launderette: porthole windows like washing machines, bubbles on the roof.
function M.NB_Laundry(K)
	K:size(56, 54, 28)
	K.tints = { "#f3f1ea", "#9fd0d8", "#f0c9b4", "#cfe0c4" }
	local BL, LB = "#2b6f9e", "#7cc4d8"
	H.slab(K, 56, 54, "#b9b1a4")
	on(K, "trim", BL)
	bx(K, -27, 27, 0.4, 3, -22.4, 26, {})
	on(K, "paint", "#ffffff")
	bx(K, -26.6, 26.6, 3, 16, -22, 25.6, { skip = "t" })
	H.flat(K, -26.6, 26.6, -22, 25.6, 16, { ph = 1.6, roof = "#8b8780", cope = BL })
	-- front like a row of machines
	for i, x in { -18.6, -6.4, 18.6 } do
		on(K, "trim", "#e2e6e8")
		bx(K, x - 5.4, x + 5.4, 1, 12.4, -23.2, -22, { skip = "k", bottom = true })
		on(K, "trim", "#9fb0ba")
		frame(K, round(x, 6, 3.6, 12), 0.9, 23.2, 0.7)
		on(K, "lit", "#cfeaff")
		pane(K, round(x, 6, 3.6, 12), -23.4)
		on(K, "trim", LB)
		pane(K, { { x + 3, 4.4 }, { x + 1.6, 3 }, { x - 1.6, 3 }, { x - 3, 4.4 }, { x - 1, 5.2 }, { x + 1.2, 4.6 } }, -23.6)
		on(K, "trim", BL)
		qF(K, x - 4.6, x + 0.6, 10.8, 11.8, -23.4)
		pane(K, round(x + 3, 11.3, 0.6, 6), -23.4, "#d9402f")
	end
	H.door(K, 6.2, 0.4, 7, 9.4, 22.4, { double = true, glass = true, leaf = BL, frame = "#ffffff", transom = true, t = 0.9, out = 1 })
	H.awning(K, 6.2, 10.6, 11, 22.4, { c1 = BL, c2 = "#f6f6f2", n = 6, d = 3.8, h = 2 })
	-- sign with a wavy top
	on(K, "trim", BL)
	local pts = { { 24, 13.6 }, { -24, 13.6 }, { -24, 19 }, { -20, 21 }, { 20, 21 }, { 24, 19 } }
	extr(K, pts, -23.6, -21.4)
	on(K, "neon", "#7fe3ff")
	frame(K, { { 23.4, 14.2 }, { -23.4, 14.2 }, { -23.4, 18.6 }, { -19.8, 20.4 }, { 19.8, 20.4 }, { 23.4, 18.6 } }, 0.4, 23.5, 0.45)
	K:sign("BUBBLE BOX LAUNDRY", 0, 17.2, -23.8, 42, 4.6, "f", { ink = "#ffffff", glow = true })
	-- bubbles
	for i, b in { { -13, 24.4, 3.4 }, { -7.6, 22.8, 2 }, { -17.6, 22.8, 1.7 }, { 10, 23.6, 2.6 }, { 14.6, 22.6, 1.6 } } do
		on(K, "trim", if i % 2 == 0 then "#d9f1f7" else "#a9dcea")
		K:blob(b[1], b[2], -20.4, b[3], b[3], b[3], i, 0)
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			for _, u in { -10, 4, 17 } do
				H.win(K, 0, 0, 0, 0, 26.6, { loop = round(if s == "l" then -u else u, 9, 2.8, 10), frame = BL, t = 0.7 })
			end
		end)
	end
	side(K, "k", function()
		H.door(K, -16, 0.4, 5, 8.4, 26, { leaf = "#4b5560", frame = "#8c9298" })
		H.win(K, 2, 7, 10, 4, 25.6, { flat = true, frame = BL, mv = 2 })
		for _, u in { 14, 19 } do
			on(K, "trim", "#c9ced2")
			K:box(u, 7, -26.6, 3, 3, 2, { bottom = true })
		end
	end)
	for i = 0, 2 do
		H.vent(K, -16 + i * 6, 16, 14, 4, 1)
	end
	H.ac(K, 14, 16, 8, 1.2)
	on(K, "trim", "#8a5a3a")
	bx(K, -24, -14, 1.8, 2.3, -26, -24.4, { bottom = true })
	K:color(IRON)
	bx(K, -23, -22.5, 0.4, 1.8, -25.8, -24.6, {})
	bx(K, -15.5, -15, 0.4, 1.8, -25.8, -24.6, {})
end

-- Church: nave with side aisles, buttresses, coloured windows, bell tower with a tall spire over the entrance.
function M.NB_Church(K)
	K:size(70, 110, 90)
	K.tints = { "#e8dcc4", "#c9b49a", "#a8765c", "#b9bcb4" }
	local ST, RF = "#d6c8ae", "#4e5f70"
	local GL = { "#ffb84d", "#ff7a59", "#6fb7ff", "#8fe08a", "#ffd76a" }
	H.slab(K, 70, 110, "#7f9a5a")
	on(K, "trim", "#cfc4b0")
	bx(K, -9, 9, 0.4, 0.8, -55, -46, {})
	bx(K, -27, 27, 0.4, 2, -30, 44, {})
	on(K, "paint", "#f2f2f2")
	bx(K, -24, -14, 2, 14, -26, 34, { skip = "tr" })
	bx(K, 14, 24, 2, 14, -26, 34, { skip = "tl" })
	on(K, "paint", "#ffffff")
	bx(K, -14, 14, 2, 27, -28, 40, { skip = "t" })
	pane(K, { { 14, 27 }, { -14, 27 }, { 0, 43 } }, -28)
	side(K, "k", function()
		pane(K, { { 14, 27 }, { -14, 27 }, { 0, 43 } }, -40)
	end)
	gableZ(K, 0, 15.6, 25.4, 43.2, -29.4, 41.4, 1.4, RF, "#3f4c5a")
	-- aisle roofs
	on(K, "trim", RF)
	for _, s in { -1, 1 } do
		local function p(x, y, z)
			return V(s * x, y, z)
		end
		local a, b, c, d = p(25.4, 13.4, -27.2), p(25.4, 13.4, 35.2), p(14, 20.4, 35.2), p(14, 20.4, -27.2)
		local u = V(0, 1, 0)
		local function q(e, f, g, h, col)
			if s > 0 then
				K:quad(e, f, g, h, col)
			else
				K:quad(h, g, f, e, col)
			end
		end
		q(d + u, c + u, b + u, a + u)
		q(b, a, a + u, b + u, "#3f4c5a")
		q(a, b, c, d, "#3f4c5a")
		q(a, d, d + u, a + u, "#3f4c5a")
		q(c, b, b + u, c + u, "#3f4c5a")
		on(K, "paint", "#f2f2f2")
		if s > 0 then
			K:tri(V(24, 14, -26), V(14, 14, -26), V(14, 20.4, -26))
			K:tri(V(14, 14, 34), V(24, 14, 34), V(14, 20.4, 34))
		else
			K:tri(V(-14, 14, -26), V(-24, 14, -26), V(-14, 20.4, -26))
			K:tri(V(-24, 14, 34), V(-14, 14, 34), V(-14, 20.4, 34))
		end
		on(K, "trim", RF)
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			for i = 0, 4 do
				local u = m * (-19 + i * 12)
				H.win(K, u, 4.4, 4, 7.6, 24, { frame = ST, arch = true, n = 4, mv = 1, lit = GL[i % 5 + 1], t = 0.6 })
				if i < 5 then
					on(K, "trim", ST)
					bx(K, u + m * 6 - 1, u + m * 6 + 1, 2, 12.6, -26.6, -24, { skip = "k", taper = { 1, 0.5 }, shift = { 0, 0.6 } })
				end
				H.win(K, 0, 0, 0, 0, 14, { loop = round(u, 23.6, 1.5, 8), frame = ST, t = 0.5, lit = GL[(i + 2) % 5 + 1] })
			end
		end)
	end
	-- apse
	on(K, "paint", "#f2f2f2")
	local ap = {}
	for i = 0, 4 do
		local a = math.rad(i * 45)
		table.insert(ap, { cos(a) * 10, 40 + sin(a) * 10 })
	end
	K:prism(ap, 0.4, 20, { noTop = true })
	on(K, "trim", RF)
	local ap2 = {}
	for i = 0, 4 do
		local a = math.rad(i * 45)
		table.insert(ap2, { cos(a) * 11.2, 40 + sin(a) * 11.2 })
	end
	K:prism(ap2, 19.4, 27, { scale = 0.02, about = { 0, 40 }, bottom = true })
	-- tower
	on(K, "trim", ST)
	bx(K, -10, 10, 0.4, 5, -46.6, -27, {})
	on(K, "paint", "#ffffff")
	bx(K, -9, 9, 5, 56, -45.6, -27, { skip = "t" })
	on(K, "trim", ST)
	for _, y in { 26, 40.6 } do
		bx(K, -9.7, 9.7, y, y + 1.2, -46.3, -26.3, { bottom = true })
	end
	bx(K, -10.6, 10.6, 55, 57, -47.2, -25.4, { bottom = true })
	for _, c in { { -9, -45.6 }, { 9, -45.6 }, { -9, -27 }, { 9, -27 } } do
		K:box(c[1], 5, c[2], 2.4, 50, 2.4, { skip = "t" })
		K:box(c[1], 57, c[2], 2.4, 7, 2.4, { taper = 0.05 })
	end
	H.stoop(K, 0, 12, 3, 46.6, { d = 5, land = 2, color = "#cfc4b0" })
	H.door(K, 0, 3, 7.6, 11, 46.6, { arch = true, double = true, leaf = "#6b2f20", frame = ST, t = 1.4, out = 1.2 })
	H.win(K, 0, 0, 0, 0, 45.6, { loop = round(0, 20.4, 3.4, 12), frame = ST, t = 1, lit = "#6fb7ff" })
	on(K, "trim", ST)
	qF(K, -3.3, 3.3, 20.15, 20.65, -46.3)
	qF(K, -0.25, 0.25, 17.1, 23.7, -46.3)
	H.win(K, 0, 30, 3.6, 8, 45.6, { frame = ST, arch = true, n = 4, t = 0.7, lit = "#ffd76a" })
	for _, s in { { "f", 45.6, 0 }, { "k", -27, 0 }, { "l", 9, 36.3 }, { "r", 9, -36.3 } } do
		side(K, s[1], function()
			for _, d in { -3.3, 3.3 } do
				local lp = arch(s[3] + d, 43.4, 3.6, 9.6, 4)
				on(K, "trim", ST)
				frame(K, lp, 0.7, s[2], 0.7)
				pane(K, lp, -s[2] - 0.2, "#2c3038")
				for j = 0, 2 do
					qF(K, s[3] + d - 1.8, s[3] + d + 1.8, 44.6 + j * 2.2, 45.4 + j * 2.2, -s[2] - 0.45, "#8d8273")
				end
			end
		end)
	end
	-- spire and cross
	on(K, "trim", RF)
	K:cyl(0, 57, -36.3, 10.4, 5, 8, { r2 = 7, noTop = true })
	K:cyl(0, 62, -36.3, 7, 22, 8, { r2 = 0.3 })
	on(K, "trim", GOLD)
	K:blob(0, 84, -36.3, 0.9, 0.9, 0.9, 2, 0)
	bx(K, -0.35, 0.35, 84.4, 90, -36.65, -35.95, {})
	bx(K, -1.8, 1.8, 87, 87.8, -36.65, -35.95, { bottom = true })
	-- churchyard
	tree(K, -26, -44, 1.1, 4)
	tree(K, 27, -42, 1.2, 6)
	tree(K, 28, 46, 1.1, 8)
	tree(K, -28, 47, 1, 9)
	for _, p in { { -18, -40 }, { 18, -38 } } do
		H.planter(K, p[1] - 5, p[1] + 5, p[2] - 12, p[2] - 9.6, {})
	end
end

-- School: long two-storey wings, taller middle with a clock tower, barrel-roofed gym and a ball court behind.
function M.NB_School(K)
	K:size(200, 120, 40)
	K.tints = { "#b8684c", "#c9a583", "#d9b46a", "#8b9a94" }
	local ST, DARK, GRN = "#ece2cf", "#3a4654", "#2f6f63"
	H.slab(K, 200, 120, "#7f9a5a")
	on(K, "trim", "#cfc6b4")
	bx(K, -8, 8, 0.4, 0.7, -60, -28, {})
	bx(K, -96, -8, 0.4, 0.7, -34, -28, {})
	bx(K, 8, 96, 0.4, 0.7, -34, -28, {})
	bx(K, -96, 96, 0.4, 0.7, 14, 22, {})
	-- wings
	for _, m in { -1, 1 } do
		local x0, x1 = min(m * 26, m * 92), max(m * 26, m * 92)
		on(K, "trim", "#8d8273")
		bx(K, x0 - 0.5, x1 + 0.5, 0.4, 3, -14.5, 14.5, {})
		on(K, "paint", "#ffffff")
		bx(K, x0, x1, 3, 26, -14, 14, { skip = "t" .. (if m < 0 then "r" else "l") })
		local e0, e1 = min(m * 76, m * 95), max(m * 76, m * 95)
		on(K, "paint", "#f0f0f0")
		bx(K, e0, e1, 0.4, 28, -18, 18, { skip = "t" })
		H.flat(K, x0, x1, -14, 14, 26, { ph = 1.4, roof = "#8b8780", cope = ST })
		H.flat(K, e0, e1, -18, 18, 28, { ph = 1.6, wall = "#f0f0f0", roof = "#8b8780", cope = ST, ox = 0.7, oz = 0.7 })
		for _, s in { "f", "k" } do
			side(K, s, function()
				local mm = if s == "f" then m else -m
				on(K, "trim", ST)
				bx(K, min(mm * 26, mm * 76), max(mm * 26, mm * 76), 13.6, 14.8, -14.6, -14, { skip = "klr", bottom = true })
				for f = 0, 1 do
					for i = 0, 2 do
						if not (s == "k" and mm < 0 and f == 0) then
							H.ribbon(K, mm * (35.4 + i * 16), 5 + f * 11, 12, 6.4, 14, 4, { frame = ST, t = 0.8, out = 0.6 })
						end
					end
					if not (s == "k" and mm < 0) then
						H.ribbon(K, mm * 85.5, 5 + f * 11.4, 9, 7, 18, 3, { frame = ST, t = 0.8, out = 0.6 })
					end
				end
			end)
		end
		side(K, if m < 0 then "l" else "r", function()
			for f = 0, 1 do
				H.ribbon(K, 0, 5 + f * 11.4, 22, 7, 95, 6, { frame = ST, t = 0.8, out = 0.6 })
			end
		end)
		for i = 0, 2 do
			tree(K, m * (28 + i * 27), -46 + (i % 2) * 4, 1.25, i + 4)
		end
		H.planter(K, min(m * 30, m * 72), max(m * 30, m * 72), -20.4, -17, { h = 0.8 })
		H.ac(K, m * 60, 26, 2, 1.3)
		H.ac(K, m * 42, 26, 2, 1.3)
	end
	-- middle block
	on(K, "trim", "#8d8273")
	bx(K, -26.6, 26.6, 0.4, 3, -24.6, 16.6, {})
	on(K, "paint", "#ffffff")
	bx(K, -26, 26, 3, 30, -24, 16, { skip = "t" })
	H.flat(K, -26, 26, -24, 16, 30, { ph = 1.8, roof = "#8b8780", cope = ST, ox = 0.8, oz = 0.8 })
	on(K, "trim", ST)
	for _, x in { -25, -13.4, 13.4, 25 } do
		bx(K, x - 1.3, x + 1.3, 3, 29.4, -25, -24, { skip = "kt" })
	end
	bx(K, -13, 13, 13.4, 15, -28.6, -24, { skip = "k", bottom = true })
	for _, x in { -11.6, -4.6, 4.6, 11.6 } do
		K:cyl(x, 3, -27.6, 0.8, 10.4, 8, { noTop = true })
	end
	H.stoop(K, 0, 24, 3, 24.6, { d = 7, land = 4.4, color = "#cfc6b4" })
	for _, x in { -7.6, 0, 7.6 } do
		H.door(K, x, 3, 5.6, 9, 24, { double = true, glass = true, transom = true, leaf = "#a3352a", frame = ST, t = 0.8 })
	end
	for _, x in { -19.2, 19.2 } do
		for f = 0, 1 do
			H.win(K, x, 5 + f * 12.4, 6.4, 7.4, 24, { frame = ST, mv = 1, mh = 1, sill = ST })
		end
	end
	for _, x in { -8, 0, 8 } do
		H.win(K, x, 17.6, 5, 9, 24, { frame = ST, mv = 1, mh = 1, arch = true, n = 5 })
	end
	H.board(K, "VERANO SCHOOL", 0, 13.2, 22, 2, 28.6, { board = GRN, ink = "#fff3d6", glow = true, out = 0.4 })
	side(K, "k", function()
		H.door(K, 0, 3, 6, 8.6, 16, { double = true, glass = true, leaf = "#a3352a", frame = ST })
		H.stoop(K, 0, 9, 3, 16.6, { d = 4, land = 2, color = "#cfc6b4" })
		for _, x in { -16, 0, 16 } do
			H.ribbon(K, x, 18, 12, 7, 16, 4, { frame = ST, t = 0.8, out = 0.6 })
		end
	end)
	-- clock tower
	on(K, "paint", "#f4f4f4")
	bx(K, -7, 7, 30, 38, -21, -7, { skip = "t" })
	on(K, "trim", ST)
	bx(K, -8, 8, 37.4, 39, -22, -6, { bottom = true })
	on(K, "trim", GRN)
	K:box(0, 39, -14, 15, 5, 15, { taper = 0.1 })
	on(K, "trim", GOLD)
	K:cyl(0, 43.6, -14, 0.35, 3, 5, { r2 = 0.1 })
	for _, s in { { "f", 21, 0 }, { "k", -7, 0 }, { "l", 7, 14 }, { "r", 7, -14 } } do
		side(K, s[1], function()
			on(K, "trim", ST)
			frame(K, round(s[3], 34.4, 2.6, 10), 0.6, s[2], 0.6)
			on(K, "night", "#fff3d0")
			pane(K, round(s[3], 34.4, 2.6, 10), -s[2] - 0.2)
			on(K, "trim", "#2a2e35")
			qF(K, s[3] - 0.2, s[3] + 0.2, 34.2, 36.4, -s[2] - 0.45)
			qF(K, s[3] - 1.5, s[3] + 0.1, 34.2, 34.6, -s[2] - 0.45)
		end)
	end
	-- gym with a barrel roof
	on(K, "trim", "#8d8273")
	bx(K, 33.4, 92.6, 0.4, 3, 20, 57.4, {})
	on(K, "paint", "#ececec")
	bx(K, 34, 92, 3, 18, 14, 57, { skip = "tf" })
	K:at(CFrame.new(0, 0, 35.5) * CFrame.Angles(0, math.rad(90), 0), function()
		on(K, "paint", "#ececec")
		pane(K, arch(0, 18, 43, 9, 8, 9), 34)
		on(K, "trim", GRN)
		local prev
		for i = 0, 8 do
			local a = pi - i / 8 * pi
			local x, y = cos(a) * 22.4, 18 + sin(a) * 10
			if prev then
				K:quad(V(x, y, 33), V(prev[1], prev[2], 33), V(prev[1], prev[2], 93), V(x, y, 93))
				K:quad(V(prev[1], prev[2], 33), V(x, y, 33), V(x, y, 93), V(prev[1], prev[2], 93), "#245449")
			end
			prev = { x, y }
		end
	end)
	side(K, "r", function()
		on(K, "paint", "#ececec")
		pane(K, arch(35.5, 18, 43, 9, 8, 9), -92)
		H.win(K, 35.5, 8, 26, 8, 92, { frame = ST, mv = 5, mh = 1, t = 0.8 })
		H.door(K, 53, 0.6, 6, 8, 92.6, { double = true, leaf = "#a3352a", frame = ST })
	end)
	side(K, "k", function()
		for i = 0, 3 do
			H.ribbon(K, -42 - i * 14, 10, 10, 5, 57, 3, { frame = ST, t = 0.7, out = 0.5 })
		end
	end)
	side(K, "l", function()
		H.door(K, -36, 0.6, 7, 9, -33.4, { double = true, leaf = "#a3352a", frame = ST, glass = true })
	end)
	-- ball court
	on(K, "trim", "#b5674a")
	bx(K, -84, -8, 0.4, 0.7, 25, 57, {})
	on(K, "trim", "#4f7f8f")
	bx(K, -78, -14, 0.7, 0.9, 28, 54, {})
	on(K, "trim", "#f3efe6")
	for _, l in { { -77, -15, 29, 29.6 }, { -77, -15, 52.4, 53 }, { -77, -76.4, 29.6, 52.4 }, { -15.6, -15, 29.6, 52.4 }, { -46.3, -45.7, 29.6, 52.4 }, { -65, -64.4, 35, 47 }, { -27.6, -27, 35, 47 }, { -76.4, -65, 35, 35.6 }, { -76.4, -65, 46.4, 47 }, { -27, -15.6, 35, 35.6 }, { -27, -15.6, 46.4, 47 } } do
		qT(K, l[1], l[2], l[3], l[4], 1.1)
	end
	for _, m in { -1, 1 } do
		local x = -46 + m * 32
		on(K, "trim", "#4b5058")
		K:box(x, 0.7, 41, 0.8, 10, 0.8, {})
		K:color("#f3efe6")
		K:box(x - m * 1.2, 9, 41, 0.5, 4.4, 7, { bottom = true })
		K:color("#d9653f")
		K:box(x - m * 2.7, 9.6, 41, 2.4, 0.35, 2.4, { bottom = true })
	end
	tree(K, -92, 48, 1.2, 9)
	tree(K, 2, 52, 1.2, 12)
	tree(K, 22, 44, 1.1, 13)
	flag(K, 20, 0.4, -46, 26, TEAL, GOLD)
	on(K, "trim", "#8d8273")
	bx(K, -34, -18, 0.4, 5.4, -56, -54.6, {})
	K:sign("HOME OF THE HERONS", -26, 3.2, -56.2, 14.6, 3.4, "f", { ink = "#fff3d6" })
	for _, x in { -48, -40 } do
		on(K, "trim", "#8a5a3a")
		bx(K, x - 3, x + 3, 1.9, 2.4, -27, -25, { bottom = true })
		bx(K, x - 2.4, x - 1.8, 0.4, 1.9, -26.8, -25.2, {})
		bx(K, x + 1.8, x + 2.4, 0.4, 1.9, -26.8, -25.2, {})
	end
end

-- Fire station: three red doors under stone arches, hose tower with a lookout, flag and marked apron.
function M.NB_Fire(K)
	K:size(100, 80, 46)
	K.tints = { "#a8503c", "#c9a583", "#b8744e", "#d8ceba" }
	local ST, RD, DARK = "#ece2cf", "#c42f26", "#33383f"
	H.slab(K, 100, 80, "#a8a298")
	on(K, "trim", "#8d8273")
	bx(K, -46.5, 30, 0.4, 2.4, -20.3, 36.5, {})
	on(K, "paint", "#ffffff")
	bx(K, -46, 30, 2.4, 29, -20, 36, { skip = "t" })
	H.flat(K, -46, 30, -20, 36, 29, { ph = 2, roof = "#8b8780", cope = ST, ox = 0.6, oz = 0.6 })
	for i = 0, 2 do
		local x = -32.6 + i * 24.4
		local lp = arch(x, 0.4, 16, 15, 6, 4)
		on(K, "trim", ST)
		frame(K, lp, 1.6, 20, 1.4, { open = true })
		on(K, "trim", RD)
		pane(K, lp, -20.5)
		K:color(shade(RD, -0.3))
		for j = 1, 3 do
			qF(K, x - 8, x + 8, 0.4 + j * 2.7, 0.75 + j * 2.7, -20.75)
		end
		for j = 0, 3 do
			on(K, "trim", "#f3efe6")
			frame(K, rect(x - 5.7 + j * 3.8, 8.9, 2.8, 2.2), 0.3, 20.5, 0.4)
			on(K, "lit", "#ffe0a4")
			qF(K, x - 7.1 + j * 3.8, x - 4.3 + j * 3.8, 8.9, 11.1, -20.75)
		end
		on(K, "trim", GOLD)
		pane(K, round(x, 13.4, 1.3, 8), -20.8)
		K:sign(tostring(3 - i), x, 13.4, -20.95, 1.9, 2, "f", { ink = "#8a1c17" })
		H.win(K, x - 4.6, 20.6, 4.6, 5.6, 20, { frame = ST, mv = 1, mh = 1, sill = ST, head = ST })
		H.win(K, x + 4.6, 20.6, 4.6, 5.6, 20, { frame = ST, mv = 1, mh = 1, sill = ST, head = ST })
		on(K, "trim", "#f2c02e")
		bx(K, x - 9, x - 8.2, 0.4, 0.55, -39, -22, {})
		bx(K, x + 8.2, x + 9, 0.4, 0.55, -39, -22, {})
	end
	on(K, "trim", ST)
	bx(K, -46, 30, 17.8, 18.8, -20.8, -20, { skip = "klr", bottom = true })
	H.board(K, "FIRE STATION 7", -8.2, 29.6, 40, 4.6, 20.4, { board = RD, rim = GOLD, ink = "#fff3d6", glow = true, out = 1.4 })
	-- tower
	on(K, "trim", ST)
	bx(K, 29.4, 47, 0.4, 4, -26.6, -9.4, {})
	on(K, "paint", "#f4f4f4")
	bx(K, 30, 46.4, 4, 38, -26, -10, { skip = "t" })
	on(K, "trim", ST)
	bx(K, 29, 47.4, 37, 38.6, -27, -9, { bottom = true })
	for _, x in { 31, 45.4 } do
		for _, z in { -25, -11 } do
			K:box(x, 38.6, z, 1.6, 5, 1.6, { skip = "t" })
		end
	end
	on(K, "trim", DARK)
	tube(K, 30, 46.4, -26, -10, 38.6, 40.4, 0.6)
	on(K, "trim", RD)
	K:box(38.2, 43.6, -18, 19, 4.6, 18.6, { taper = 0.12, bottom = true })
	on(K, "trim", GOLD)
	K:cyl(38.2, 40.4, -18, 1.8, 1.8, 8, { r2 = 0.8, bottom = true })
	K:cyl(38.2, 42.2, -18, 0.3, 1.6, 4, { noTop = true })
	H.door(K, 38.2, 0.4, 5.6, 9, 26.6, { leaf = RD, frame = ST, transom = true })
	for _, y in { 15, 26 } do
		H.win(K, 38.2, y, 4, 7, 26, { frame = ST, arch = true, n = 4, mh = 1 })
	end
	side(K, "r", function()
		for _, y in { 8, 26 } do
			H.win(K, -18, y, 4, 7, 46.4, { frame = ST, arch = true, n = 4, mh = 1 })
		end
	end)
	-- annex
	on(K, "paint", "#eeeeee")
	bx(K, 30, 45, 0.4, 14, -10, 36, { skip = "tfl" })
	H.flat(K, 30, 45, -10, 36, 14, { ph = 1.4, wall = "#eeeeee", roof = "#8b8780", cope = ST })
	side(K, "r", function()
		for _, u in { 0, 13, 26 } do
			H.win(K, u, 5, 7, 5, 45, { flat = true, frame = ST, mv = 2 })
		end
	end)
	side(K, "l", function()
		for _, u in { -26, -8, 10 } do
			H.win(K, u, 6, 7, 5.6, 46, { flat = true, frame = ST, mv = 2 })
			H.win(K, u, 20.6, 5, 5.6, 46, { flat = true, frame = ST, mv = 1 })
		end
	end)
	side(K, "k", function()
		for i = 0, 2 do
			H.roller(K, 32.6 - i * 24.4, 0.4, 14, 12, 36.4, { color = RD, n = 5 })
			H.win(K, 32.6 - i * 24.4, 20.6, 8, 5.6, 36, { flat = true, frame = ST, mv = 2 })
		end
		H.door(K, -38, 0.4, 5, 8.4, 36, { leaf = "#4b5560", frame = "#8c9298" })
	end)
	H.ac(K, -30, 29, 20, 1.4)
	H.ac(K, -14, 29, 20, 1.4)
	H.hut(K, 14, 29, 20, 12, 12, 7, { wall = "#dcdcdc", roof = "#8a2219" })
	flag(K, 34, 0.4, -34, 28, RD, GOLD)
	H.planter(K, 28, 46, -38.6, -36, {})
end

-- Clinic: stacked white volumes, teal glass hall with a cross, ambulance canopy, helipad on the roof.
function M.NB_Clinic(K)
	K:size(90, 70, 36)
	K.tints = { "#f3f1ea", "#dfe8e6", "#efe0c8", "#d3dfe6" }
	local TL, DARK = "#1f8f88", "#3a4654"
	H.slab(K, 90, 70, "#b9b1a4")
	on(K, "trim", TL)
	bx(K, -42.4, 42.4, 0.4, 2.4, -16.4, 32.4, {})
	on(K, "trim", "#d9d2c4")
	bx(K, -42, 42, 2.4, 14, -16, 32, { top = "#8b8780" })
	on(K, "paint", "#ffffff")
	bx(K, -44, 18, 14, 28, -24, 30, { skip = "t", bottom = true })
	H.flat(K, -44, 18, -24, 30, 28, { ph = 1.6, roof = "#8b8780", cope = TL })
	for _, x in { -41, -26, -11 } do
		on(K, "trim", TL)
		bx(K, x - 0.9, x + 0.9, 0.4, 14, -22.6, -20.8, { skip = "t" })
	end
	H.ribbon(K, -13, 18, 56, 6, 24, 8, { frame = DARK })
	on(K, "trim", TL)
	bx(K, -44, 18, 25.4, 26.4, -25, -24, { skip = "k", bottom = true })
	bx(K, -44, 18, 15.4, 16, -24.6, -24, { skip = "k", bottom = true })
	H.ribbon(K, -28, 4.6, 24, 6.4, 16, 4, { frame = DARK })
	H.shop(K, 0, 0.4, 20, 11, 16.4, { n = 4, door = { [2] = true, [3] = true }, frame = DARK, kick = TL, leaf = TL })
	-- glass hall with cross
	on(K, "trim", TL)
	bx(K, 18, 32, 0.4, 36, -28, 6, { top = "#8b8780" })
	for f = 0, 2 do
		for i = 0, 1 do
			on(K, "lit", "#d9fff4")
			qF(K, 19 + i * 6.2, 24.8 + i * 6.2, 1.6 + f * 7.6, 8.6 + f * 7.6, -28.3)
		end
		side(K, "r", function()
			for i = 0, 2 do
				on(K, "lit", "#d9fff4")
				if i == 0 or f > 0 then
					qF(K, -27 + i * 8, -19.8 + i * 8, 1.6 + f * 7.6, 8.6 + f * 7.6, -32.3)
				end
			end
		end)
	end
	for _, s in { { "f", 28, 25 }, { "r", 32, -11 }, { "k", 6, -25 }, { "l", -18, 11 } } do
		side(K, s[1], function()
			on(K, "neon", "#ffffff")
			bx(K, s[3] - 1.3, s[3] + 1.3, 25.4, 34.4, -s[2] - 0.4, -s[2], { skip = "k", bottom = true })
			bx(K, s[3] - 4.4, s[3] - 1.3, 28.6, 31.2, -s[2] - 0.4, -s[2], { skip = "kr", bottom = true })
			bx(K, s[3] + 1.3, s[3] + 4.4, 28.6, 31.2, -s[2] - 0.4, -s[2], { skip = "kl", bottom = true })
		end)
	end
	H.board(K, "VERANO CLINIC", -6, 11.2, 22, 2.6, 24, { board = TL, ink = "#ffffff", glow = true, out = 0.4 })
	-- ambulance canopy on the right
	on(K, "trim", "#c8372b")
	bx(K, 32, 44.6, 12, 13.6, -14.6, -8, { bottom = true })
	bx(K, 42, 44.6, 12, 13.6, -8, 14, { bottom = true })
	K:sign("EMERGENCY", 38.4, 12.8, -14.8, 11, 1.4, "f", { ink = "#ffffff", glow = true })
	on(K, "trim", "#f3efe6")
	for _, z in { -13.6, 13 } do
		K:box(43.6, 0.4, z, 1.2, 11.6, 1.2, { skip = "t" })
	end
	H.door(K, 37, 0.4, 7, 9, 16.4, { double = true, glass = true, leaf = TL, frame = "#f3efe6" })
	side(K, "r", function()
		H.ribbon(K, 0, 5, 20, 6, 42, 5, { frame = DARK })
		H.ribbon(K, 23, 5, 13, 6, 42, 3, { frame = DARK })
		H.ribbon(K, 18, 18, 18, 6, 18, 3, { frame = DARK })
	end)
	side(K, "l", function()
		H.ribbon(K, -3, 18, 44, 6, 44, 6, { frame = DARK })
		H.ribbon(K, -8, 5, 40, 6, 42, 6, { frame = DARK })
	end)
	side(K, "k", function()
		H.ribbon(K, 13, 18, 52, 6, 30, 7, { frame = DARK })
		H.ribbon(K, 24, 5, 28, 6, 32, 4, { frame = DARK })
		H.door(K, 0, 0.4, 7, 9, 32.4, { double = true, leaf = "#4b5560", frame = "#8c9298" })
		H.roller(K, -24, 0.4, 14, 10.4, 32.4)
	end)
	-- helipad
	on(K, "trim", "#5a6068")
	K:cyl(-20, 28, 4, 15, 2.6, 12, {})
	on(K, "trim", "#f2c02e")
	K:cyl(-20, 30.6, 4, 12.6, 0.2, 12, {})
	on(K, "trim", "#5a6068")
	K:cyl(-20, 30.8, 4, 11.4, 0.2, 12, {})
	on(K, "trim", "#ffffff")
	bx(K, -25, -23, 31, 31.2, -1.4, 9.4, {})
	bx(K, -17, -15, 31, 31.2, -1.4, 9.4, {})
	bx(K, -23, -17, 31, 31.2, 3, 5, {})
	H.ac(K, 8, 28, -10, 1.3)
	H.ac(K, 8, 28, 20, 1.3)
	H.vent(K, 26, 14, 18, 4, 1)
	H.planter(K, -42, -16, -34, -30, {})
	H.planter(K, 14, 34, -34, -30.6, {})
end

-- Library: raised classical hall with a six-column portico, tall arched windows and a copper dome.
function M.NB_Library(K)
	K:size(110, 80, 44)
	K.tints = { "#ece2cf", "#d9c3a0", "#c9cdc6", "#d8b48a" }
	local ST, CU = "#f3ecdc", "#5c9484"
	H.slab(K, 110, 80, "#b9b1a4")
	on(K, "trim", "#cfc4b0")
	bx(K, -51.4, 51.4, 0.4, 4.4, -18.4, 37, {})
	on(K, "paint", "#ffffff")
	bx(K, -50, 50, 4.4, 26, -17, 35.6, { skip = "t" })
	on(K, "trim", ST)
	tube(K, -51.2, 51.2, -18.2, 36.8, 24, 26.6, 3, { bottom = true })
	H.flat(K, -50, 50, -17, 35.6, 26, { ph = 2.4, roof = "#8b8780", cope = ST, ox = 0.5, oz = 0.5 })
	-- portico
	on(K, "trim", "#cfc4b0")
	bx(K, -21, 21, 0.4, 4.4, -29, -18.4, { skip = "k" })
	for i = 0, 2 do
		bx(K, -21, 21, 0.4, 3.4 - i, -31 - i * 2, -29 - i * 2, { skip = "k" })
	end
	for _, m in { -1, 1 } do
		on(K, "trim", "#cfc4b0")
		bx(K, min(m * 21, m * 24), max(m * 21, m * 24), 0.4, 4.4, -36, -18.4, { skip = "k" })
		on(K, "trim", IRON)
		K:cyl(m * 22.5, 4.4, -34.2, 0.35, 4.4, 6, { noTop = true })
		on(K, "night", "#fff0c8")
		K:blob(m * 22.5, 9.8, -34.2, 1.3, 1.3, 1.3, 3, 0)
	end
	for i = 0, 5 do
		local x = -18.5 + i * 7.4
		on(K, "trim", ST)
		K:box(x, 4.4, -26.6, 3, 0.9, 3, {})
		K:cyl(x, 5.3, -26.6, 1.15, 15.6, 8, { r2 = 0.95, noTop = true })
		K:box(x, 20.9, -26.6, 2.8, 1, 2.8, { bottom = true })
	end
	on(K, "trim", ST)
	bx(K, -21, 21, 21.9, 25.6, -28.4, -17, { skip = "k", bottom = true })
	bx(K, -22, 22, 25.6, 26.6, -29.4, -17, { skip = "k", bottom = true })
	K:sign("PUBLIC LIBRARY", 0, 23.8, -28.6, 34, 2.8, "f", { ink = "#6b4a34" })
	on(K, "paint", "#f4f4f4")
	K:tri(V(20, 26.6, -28), V(-20, 26.6, -28), V(0, 33.4, -28))
	on(K, "trim", ST)
	frame(K, { { 20, 26.6 }, { -20, 26.6 }, { 0, 33.4 } }, 0.9, 28, 1.4, { open = true })
	gableZ(K, 0, 22, 26.7, 34.2, -28, -4, 0.6, CU, ST)
	on(K, "trim", GOLD)
	pane(K, round(0, 29.2, 1.6, 8), -28.3)
	H.door(K, 0, 4.4, 8, 12, 17, { double = true, glass = true, transom = true, leaf = "#6b3a24", frame = ST, t = 1.4, out = 1.2 })
	for _, x in { -13, 13 } do
		H.win(K, x, 7, 5, 9.6, 17, { frame = ST, mv = 1, mh = 2, arch = true, n = 5 })
	end
	for _, m in { -1, 1 } do
		for i = 0, 2 do
			H.win(K, m * (27.6 + i * 8.6), 7.6, 4.8, 13, 17, { frame = ST, mv = 1, mh = 2, arch = true, n = 5, sill = ST })
		end
		H.planter(K, min(m * 26, m * 50), max(m * 26, m * 50), -24, -20.4, {})
		tree(K, m * 40, -31, 1.1, 5 + m)
	end
	for _, s in { "l", "r" } do
		side(K, s, function()
			local m = if s == "l" then -1 else 1
			for i = 0, 4 do
				H.win(K, m * (-10 + i * 9.8), 7.6, 4.8, 13, 50, { frame = ST, mv = 1, mh = 2, arch = true, n = 4 })
			end
		end)
	end
	side(K, "k", function()
		for i = -3, 3 do
			if i ~= 0 then
				H.win(K, i * 13, 8, 6, 11, 35.6, { flat = true, frame = ST, mv = 1, mh = 2 })
			end
		end
		H.door(K, 0, 4.4, 6, 8.6, 35.6, { double = true, leaf = "#4b5560", frame = "#8c9298", out = 1.8 })
		H.stoop(K, 0, 8, 4.4, 37, { d = 3, land = 1, color = "#cfc4b0" })
	end)
	-- dome
	on(K, "trim", ST)
	K:cyl(0, 26, 13, 16.4, 2.4, 12, {})
	on(K, "paint", "#ffffff")
	K:cyl(0, 28.4, 13, 14.4, 6, 12, { noTop = true })
	on(K, "trim", ST)
	K:cyl(0, 34, 13, 15.6, 1.2, 12, { bottom = true })
	for i = 0, 11 do
		move(K, 0, 0, 13, i * 30 + 15, function()
			on(K, "lit", if i % 3 == 0 then "#ffd488" else "#ffe0a4")
			qF(K, -1.7, 1.7, 29.4, 33.2, -14.4 - 0.1)
		end)
	end
	on(K, "trim", CU)
	for i = 0, 3 do
		local a, b = i * 0.36, (i + 1) * 0.36
		K:cyl(0, 35.2 + sin(a) * 7, 13, cos(a) * 14.4, (sin(b) - sin(a)) * 7, 12, { r2 = cos(b) * 14.4, noTop = i < 3 })
	end
	on(K, "trim", ST)
	K:cyl(0, 41.8, 13, 2.2, 2.2, 8, { noTop = true })
	on(K, "trim", CU)
	K:cyl(0, 44, 13, 2.8, 2, 8, { r2 = 0.2, bottom = true })
	H.ac(K, -36, 26, 20, 1.3)
	H.ac(K, 36, 26, 20, 1.3)
end

-- Surface car park: four rows of bays, planted islands, two double lamps, pay machine.
function M.NB_ParkingLot(K)
	K:size(140, 100, 1)
	H.slab(K, 140, 100, "#605f5c")
	local WHT = "#ece7da"
	for _, m in { -1, 1 } do
		on(K, "trim", "#b9b1a4")
		bx(K, min(m * 66, m * 70), max(m * 66, m * 70), 0.4, 1, -50, 50, { top = "#7f9a5a" })
		on(K, "trim", "#5d8a3f")
		bx(K, min(m * 67, m * 69.2), max(m * 67, m * 69.2), 1, 3.2, -46, 46, { taper = { 0.8, 0.98 } })
	end
	local function row(z0, z1, x0, n)
		on(K, "trim", WHT)
		for i = 0, n do
			local x = x0 + i * 9.6
			bx(K, x - 0.3, x + 0.3, 0.4, 0.6, z0, z1, {})
		end
	end
	row(31, 49, -57.6, 12)
	row(-49, -31, -57.6, 4)
	row(-49, -31, 19.2, 4)
	row(-17.6, -0.4, -48, 10)
	row(0.4, 17.6, -48, 10)
	on(K, "trim", WHT)
	bx(K, -48, 48, 0.4, 0.6, -0.4, 0.4, {})
	for _, m in { -1, 1 } do
		on(K, "trim", "#b9b1a4")
		local o = {}
		for i = 0, 7 do
			local a = (i + 0.5) / 8 * 2 * pi
			table.insert(o, { m * 53 + cos(a) * 4.2, sin(a) * 18.4 })
		end
		K:prism(o, 0.4, 1.1, { top = "#7f9a5a" })
		tree(K, m * 53, 10, 1, 4 + m)
		tree(K, m * 53, -10, 1, 8 + m)
	end
	on(K, "trim", "#d9b13a")
	for i = 0, 11 do
		local x = -52.8 + i * 9.6
		bx(K, x - 2.6, x + 2.6, 0.4, 1, 47.4, 48.2, {})
	end
	for _, a in { { -9, 0 }, { 9, 180 } } do
		move(K, a[1], 0, -40, a[2], function()
			on(K, "trim", WHT)
			bx(K, -0.6, 0.6, 0.4, 0.6, -4, 3, {})
			K:prism({ { -2, 3 }, { 2, 3 }, { 0, 6.4 } }, 0.4, 0.6, {})
		end)
	end
	on(K, "trim", "#f2c02e")
	bx(K, -0.3, 0.3, 0.4, 0.6, -49, -31, {})
	for _, x in { -24, 24 } do
		on(K, "trim", "#b9b1a4")
		K:cyl(x, 0.4, 0, 1.6, 2.4, 8, {})
		on(K, "trim", "#3a3f46")
		K:cyl(x, 2.8, 0, 0.5, 19, 6, { r2 = 0.35, noTop = true })
		K:box(x, 21.4, 0, 0.6, 0.6, 12, { bottom = true })
		for _, m in { -1, 1 } do
			on(K, "trim", "#3a3f46")
			K:box(x, 21.2, m * 6.6, 2.2, 0.9, 4.2, { bottom = true })
			on(K, "night", "#fff0cc")
			K:box(x, 20.9, m * 6.6, 1.7, 0.3, 3.6, { bottom = true, skip = "t" })
		end
	end
	on(K, "trim", "#2b5f86")
	K:box(15, 0.4, -46, 2.2, 6, 1.6, {})
	bx(K, 13.4, 16.6, 6.4, 7, -47.4, -44.6, { bottom = true })
	K:sign("P", 15, 4.8, -47, 1.8, 2, "f", { ink = "#ffffff", glow = true })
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
