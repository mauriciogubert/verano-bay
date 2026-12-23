-- Kit_Skyline: the engine behind downtown's one-of-a-kind skyscrapers. 1 stud = 0.28 m, so a 300 m tower is 1070 studs.
-- A tower is one or more tiers. A tier is an outline that changes with height (form(t) -> { {x, z}, ... }, t = 0..1, always
-- the same number of points, star-shaped about the axis), dressed by one of the window styles. The designs are in the
-- Skyline_* modules next to this one; each returns a list of { name, w, d, h, function(K, S) }.
local Tw = require(script.Parent.Kit_Towers)
local X = Tw.tools
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad, floor, min, max, sqrt, cos, sin, pi, abs = math.rad, math.floor, math.min, math.max, math.sqrt, math.cos, math.sin, math.pi, math.abs
local hex, mix = X.hex, X.mix

local S = { X = X }

-- Forms --------------------------------------------------------------------------------------------------------------
local F = {}
S.F = F
local function const(p)
	return function()
		return p
	end
end
function F.rect(w, d, x, z)
	return const(X.rect(w, d, x, z))
end
function F.cham(w, d, c, x, z)
	return const(X.cham(w, d, c, x, z))
end
function F.ngon(r, n, x, z, turn)
	return const(X.ngon(r, n, x, z, turn))
end
function F.ell(a, b, n, x, z)
	local p = {}
	for i = 1, n do
		local t = (i - 0.5) / n * 2 * pi
		p[i] = { (x or 0) + a * cos(t), (z or 0) + b * sin(t) }
	end
	return const(p)
end
-- A rectangle with round corners, k steps each.
function F.round(w, d, r, k, x, z)
	local p = {}
	for q = 0, 3 do
		local sx, sz = if q == 0 or q == 3 then 1 else -1, if q < 2 then 1 else -1
		for i = 0, k do
			local a = (q + i / k) * pi / 2
			table.insert(p, { (x or 0) + sx * (w / 2 - r) + cos(a) * r, (z or 0) + sz * (d / 2 - r) + sin(a) * r })
		end
	end
	return const(p)
end
-- A square whose corners are cut in by c (a fat cross).
function F.notch(w, d, c)
	local a, b = w / 2, d / 2
	return const({ { -a + c, -b }, { a - c, -b }, { a - c, -b + c }, { a, -b + c }, { a, b - c }, { a - c, b - c }, { a - c, b }, { -a + c, b }, { -a + c, b - c }, { -a, b - c }, { -a, -b + c }, { -a + c, -b + c } })
end
-- r = mean radius, amp = how deep, k = how many petals, n = points, sharp > 1 for petals with narrow valleys.
function F.petal(r, amp, k, n, turn)
	local p = {}
	for i = 1, n do
		local a = i / n * 2 * pi
		local q = r + amp * cos(a * k)
		p[i] = { cos(a + rad(turn or 0)) * q, sin(a + rad(turn or 0)) * q }
	end
	return const(p)
end
function F.star(r1, r2, k, turn)
	local p = {}
	for i = 1, k * 2 do
		local a, q = (i - 1) / (k * 2) * 2 * pi + rad(turn or 0), if i % 2 == 1 then r1 else r2
		p[i] = { cos(a) * q, sin(a) * q }
	end
	return const(p)
end
-- A triangle with cut corners.
function F.tri(r, c, turn)
	local p = {}
	for i = 0, 2 do
		local a = i / 3 * 2 * pi + rad(turn or 90)
		table.insert(p, { cos(a - c) * r, sin(a - c) * r })
		table.insert(p, { cos(a + c) * r, sin(a + c) * r })
	end
	return const(p)
end
function F.poly(p)
	return const(p)
end
-- What a form does on the way up. k(t) = scale, or { kx(t), kz(t) }.
function F.scale(f, k)
	return function(t)
		local a, b
		if type(k) == "table" then
			a, b = k[1](t), k[2](t)
		else
			a = k(t)
			b = a
		end
		local o = {}
		for i, p in f(t) do
			o[i] = { p[1] * a, p[2] * b }
		end
		return o
	end
end
function F.taper(f, k, pow)
	return F.scale(f, function(t)
		return 1 + (k - 1) * t ^ (pow or 1)
	end)
end
function F.twist(f, deg)
	return function(t)
		local c, s, o = cos(rad(deg * t)), sin(rad(deg * t)), {}
		for i, p in f(t) do
			o[i] = { p[1] * c - p[2] * s, p[1] * s + p[2] * c }
		end
		return o
	end
end
function F.lean(f, x, z, pow)
	return function(t)
		local o, k = {}, t ^ (pow or 1)
		for i, p in f(t) do
			o[i] = { p[1] + x * k, p[2] + z * k }
		end
		return o
	end
end
function F.morph(f, g)
	return function(t)
		local a, b, o = f(t), g(t), {}
		for i, p in a do
			o[i] = { p[1] + (b[i][1] - p[1]) * t, p[2] + (b[i][2] - p[2]) * t }
		end
		return o
	end
end

-- Tiers --------------------------------------------------------------------------------------------------------------

-- o: col (hull), roof, step (hull slices, studs: needed when the form changes with height), cut(x, z) -> highest y there,
--    win = window style (see below) or false, bottom = close it underneath, ph = parapet height (0 = none), lip = its colour
-- win: { kind = "ribbon" | "pier" | "curtain" | "punch", fh = floor height, wh = share of it that is glass, cell = window width,
--    lit, g1, g2 = glass low/high, m = margin, band = floors per curtain panel, out }
-- Returns the tier: rib, ledge, brace, at ... draw on its surface.
function S.tier(K, y0, y1, form, o)
	o = o or {}
	local H = y1 - y0
	local cache = {}
	local n
	local function ringAt(y)
		local p = cache[y]
		if p == nil then
			p = form(math.clamp((y - y0) / H, 0, 1))
			if X.area(p) > 0 then
				local r = {}
				for i = #p, 1, -1 do
					table.insert(r, p[i])
				end
				p = r
			end
			cache[y] = p
			n = #p
		end
		return p
	end
	ringAt(y0)
	local cut = o.cut
	local function level(x, z, y)
		return if cut then min(y, cut(x, z)) else y
	end
	local T = { y0 = y0, y1 = y1, n = n, ring = ringAt }
	function T.len(i, y)
		local r = ringAt(y or y0)
		local a, b = r[i], r[i % n + 1]
		return sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	end
	-- A point of face i: u = 0..1 along it, y, out = studs off the wall.
	function T.at(i, u, y, out)
		local r = ringAt(y)
		local a, b = r[i], r[i % n + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = max(1e-3, sqrt(dx * dx + dz * dz))
		local x, z = a[1] + dx * u, a[2] + dz * u
		return V(x - dz / len * out, level(x, z, y), z + dx / len * out)
	end
	local at = T.at
	function T.quad(i, u0, u1, ya, yb, out, col)
		K:quad(at(i, u0, ya, out), at(i, u1, ya, out), at(i, u1, yb, out), at(i, u0, yb, out), col)
	end
	local ys = {}
	do
		local k = max(1, math.ceil(H / (o.step or H) - 0.01))
		for i = 0, k do
			ys[i + 1] = y0 + H * i / k
		end
	end
	T.ys = ys
	-- A rib up the wall, w wide and `out` deep, following the surface.
	function T.rib(i, u, ya, yb, w, out, col, layer, from)
		K:layer(layer or K.det)
		col = hex(X.N[col] or col)
		local list = { ya }
		for _, y in ys do
			if y > ya + 0.5 and y < yb - 0.5 then
				table.insert(list, y)
			end
		end
		table.insert(list, yb)
		local base = from or 0
		for k = 1, #list - 1 do
			local a, b = list[k], list[k + 1]
			local la, lb = w / 2 / T.len(i, a), w / 2 / T.len(i, b)
			local p = { at(i, u - la, a, out), at(i, u + la, a, out), at(i, u + lb, b, out), at(i, u - lb, b, out) }
			K:quad(p[1], p[2], p[3], p[4], col)
			if out - base > 0.3 then
				local q = { at(i, u - la, a, base), at(i, u + la, a, base), at(i, u + lb, b, base), at(i, u - lb, b, base) }
				K:quad(q[1], p[1], p[4], q[4], col)
				K:quad(p[2], q[2], q[3], p[3], col)
			end
		end
	end
	function T.ribs(ya, yb, every, w, out, col, layer)
		for i = 1, n do
			local len = T.len(i, ya)
			local k = max(1, floor(len / every + 0.5))
			for c = 0, k - 1 do
				T.rib(i, (c + 0.5) / k, ya, yb, w, out, col, layer)
			end
		end
	end
	-- A rib on every corner of the outline (or every `each`-th).
	function T.corners(ya, yb, w, out, col, layer, each)
		for i = 1, n, each or 1 do
			T.rib(i, w / 2 / T.len(i, ya), ya, yb, w, out, col, layer)
		end
	end
	-- A ledge right round, h high and `out` deep.
	function T.ledge(y, h, out, col, layer, open)
		K:layer(layer or K.det)
		col = hex(X.N[col] or col)
		local r = ringAt(y)
		local g = X.inset(r, -out)
		for i = 1, n do
			local j = i % n + 1
			local a, b, c, d = V(g[i][1], y, g[i][2]), V(g[j][1], y, g[j][2]), V(r[i][1], y, r[i][2]), V(r[j][1], y, r[j][2])
			local up = V(0, h, 0)
			K:quad(a, b, b + up, a + up, col)
			if not open then
				K:quad(a + up, b + up, d + up, c + up, col)
				K:quad(c, d, b, a, col)
			end
		end
	end
	function T.ledges(ya, yb, every, h, out, col, layer, open)
		local y = ya
		while y <= yb + 0.01 do
			T.ledge(y, h, out, col, layer, open)
			y += every
		end
	end
	-- A straight bar across one face, from (u, y) to (u, y).
	function T.brace(i, ua, ya, ub, yb, t, out, col, layer)
		K:layer(layer or K.det)
		col = hex(X.N[col] or col)
		local len = T.len(i, (ya + yb) / 2)
		local dx, dy = (ub - ua) * len, yb - ya
		local l = sqrt(dx * dx + dy * dy)
		local px, py = -dy / l * t / 2 / len, dx / l * t / 2
		local function p(u, y, q, e)
			return at(i, u + px * q, math.clamp(y + py * q, y0, y1), e)
		end
		local a, b, c, d = p(ua, ya, -1, out), p(ub, yb, -1, out), p(ub, yb, 1, out), p(ua, ya, 1, out)
		if (ub - ua) < 0 then
			a, b, c, d = b, a, d, c
		end
		K:quad(a, b, c, d, col)
		local a2, b2, c2, d2 = p(ua, ya, -1, 0), p(ub, yb, -1, 0), p(ub, yb, 1, 0), p(ua, ya, 1, 0)
		if (ub - ua) < 0 then
			a2, b2, c2, d2 = b2, a2, d2, c2
		end
		K:quad(a2, b2, b, a, col)
		K:quad(d, c, c2, d2, col)
	end
	-- An X on every long face, bays studs high.
	function T.xbrace(ya, yb, bay, t, out, col, layer, each)
		local k = max(1, floor((yb - ya) / bay + 0.5))
		local h = (yb - ya) / k
		for i = 1, n do
			if T.len(i, ya) > 18 then
				for b = 0, k - 1 do
					local a, c = ya + b * h, ya + (b + 1) * h
					if each == "zig" then
						if b % 2 == 0 then
							T.brace(i, 0, a, 1, c, t, out, col, layer)
						else
							T.brace(i, 1, a, 0, c, t, out, col, layer)
						end
					else
						T.brace(i, 0, a, 1, c, t, out, col, layer)
						T.brace(i, 1, a, 0, c, t, out, col, layer)
					end
				end
			end
		end
	end
	-- Runs fn in the wall frame of face i (straight walls only).
	function T.wall(i, fn)
		local r = ringAt(y0)
		local a, b = r[i], r[i % n + 1]
		local nx, nz = -(b[2] - a[2]), b[1] - a[1]
		K:at(CF((a[1] + b[1]) / 2, 0, (a[2] + b[2]) / 2) * ANG(0, math.atan2(-nx, -nz), 0), function()
			fn(T.len(i, y0), i)
		end)
	end
	-- The face that looks furthest to the front (-Z), back, left or right.
	function T.side(which)
		local want = ({ f = V(0, 0, -1), k = V(0, 0, 1), l = V(-1, 0, 0), r = V(1, 0, 0) })[which]
		local best, score = 1, -9e9
		for i = 1, n do
			local d = (at(i, 0.5, y0, 1) - at(i, 0.5, y0, 0)):Dot(want) * 100 + T.len(i, y0) * 0.1
			if d > score then
				best, score = i, d
			end
		end
		return best
	end

	-- the hull
	local col = hex(o.col or "#8d95a5")
	K:layer("paint")
	local first = #K.cur.faces
	for k = 1, #ys - 1 do
		for i = 1, n do
			T.quad(i, 0, 1, ys[k], ys[k + 1], 0, col)
		end
	end
	local function lid(y, down, c)
		local r = ringAt(y)
		local x, z = 0, 0
		for _, p in r do
			x += p[1] / n
			z += p[2] / n
		end
		local mid = V(x, level(x, z, y), z)
		for i = 1, n do
			local a, b = r[i], r[i % n + 1]
			local p, q = V(a[1], level(a[1], a[2], y), a[2]), V(b[1], level(b[1], b[2], y), b[2])
			if down then
				K:tri(q, p, mid, c)
			else
				K:tri(p, q, mid, c)
			end
		end
	end
	lid(y1, false, hex(o.roof or "#6f7480"))
	if o.bottom then
		lid(y0, true, col)
	end
	T.faces = { first, #K.layers.paint.faces }
	if (o.ph or 3) > 0 and not cut then
		T.ledge(y1 - 1, (o.ph or 3) + 1, 0.8, o.lip or o.col or "#8d95a5")
		-- its inner face
		local r = ringAt(y1)
		local g = X.inset(r, 1)
		K:layer(K.det)
		for i = 1, n do
			local j = i % n + 1
			local up = V(0, (o.ph or 3), 0)
			local a, b = V(r[i][1], y1, r[i][2]), V(r[j][1], y1, r[j][2])
			local c, d = V(g[i][1], y1, g[i][2]), V(g[j][1], y1, g[j][2])
			K:quad(a + up, b + up, d + up, c + up, hex(o.lip or o.col or "#8d95a5"))
			K:quad(d, c, c + up, d + up, col)
		end
	end

	-- the windows
	local w = o.win
	if w ~= false then
		w = w or {}
		local kind = w.kind or "ribbon"
		local out = w.out or 0.5
		local fh0 = w.fh or 14
		local top, foot = w.top or 5, w.foot or 2
		local floors = max(1, floor((H - top - foot) / fh0 + 0.5))
		local fh = (H - top - foot) / floors
		local wh = fh * (w.wh or 0.64)
		local cell = w.cell or 14
		local lit = w.lit or K.amt
		local rng = K.rng
		local function glass(y)
			return mix(w.g1 or "#1b2538", w.g2 or "#33546e", math.clamp((y - y0) / H, 0, 1))
		end
		local function free(i, u, y)
			if cut then
				local p = at(i, u, y, 0)
				return p.Y >= y - 0.05
			end
			return true
		end
		local function pane(i, u0, u1, ya, yb, e, c)
			if cut and not (free(i, u0, yb + 2) and free(i, u1, yb + 2)) then
				return
			end
			K:quad(at(i, u0, ya, e), at(i, u1, ya, e), at(i, u1, yb, e), at(i, u0, yb, e), c)
		end
		for i = 1, n do
			local len = min(T.len(i, y0), T.len(i, y1))
			if max(T.len(i, y0), T.len(i, y1)) < 2.5 or (w.skip and w.skip(i)) then
				continue
			end
			local ref = max(T.len(i, y0), T.len(i, y1))
			local m = (w.m or 1) / max(ref, 4)
			local cells = max(1, floor(ref / cell + 0.5))
			local function u(c)
				return m + (1 - 2 * m) * c / cells
			end
			if kind == "ribbon" or kind == "punch" then
				local gap = if kind == "punch" then (w.gap or 0.32) / 2 / cells * (1 - 2 * m) else 0
				for f = 0, floors - 1 do
					local ya = y0 + foot + f * fh + (fh - wh) / 2
					local g = glass(ya)
					if kind == "punch" then
						for c = 1, cells do
							local on = rng:NextNumber() < lit
							K:layer(if on then "lit" else K.det)
							pane(i, u(c - 1) + gap, u(c) - gap, ya, ya + wh, out, if on then X.glowColor(K) else g)
						end
					else
						local c, dark = 0, nil
						while c < cells do
							local run = min(rng:NextInteger(1, 3), cells - c)
							if rng:NextNumber() < lit then
								if dark then
									K:layer(K.det)
									pane(i, u(dark), u(c), ya, ya + wh, out, g)
									dark = nil
								end
								K:layer("lit")
								pane(i, u(c), u(c + run), ya, ya + wh, out, X.glowColor(K))
							elseif dark == nil then
								dark = c
							end
							c += run
						end
						if dark then
							K:layer(K.det)
							pane(i, u(dark), u(cells), ya, ya + wh, out, g)
						end
					end
				end
			else
				-- tall panels of dark glass with lit rooms laid over them
				local per = w.band or 6
				local gap = if kind == "pier" then (w.gap or 0.3) / 2 / cells * (1 - 2 * m) else 0
				local cols = if kind == "pier" then cells else 1
				local f = 0
				while f < floors do
					local k = min(per, floors - f)
					local ya, yb = y0 + foot + f * fh, y0 + foot + (f + k) * fh - (w.line or 1.6)
					K:layer(K.det)
					for c = 1, cols do
						local a, b = if cols == 1 then u(0) else u(c - 1) + gap, if cols == 1 then u(cells) else u(c) - gap
						if cut and not (free(i, a, yb + 2) and free(i, b, yb + 2)) then
							-- the slanted end: floor by floor
							for q = 0, k - 1 do
								pane(i, a, b, ya + q * fh, ya + (q + 1) * fh - (w.line or 1.6), out, glass(ya + q * fh))
							end
						else
							pane(i, a, b, ya, yb, out, glass(ya))
						end
					end
					f += k
				end
				K:layer("lit")
				for c = 1, cells do
					f = 0
					while f < floors do
						local k = 1
						if rng:NextNumber() < lit * 0.62 then
							k = min(if kind == "pier" and rng:NextNumber() < 0.3 then 2 else 1, floors - f)
							local span = if kind == "curtain" and c < cells and rng:NextNumber() < 0.35 then 1 else 0
							local ya = y0 + foot + f * fh + (fh - wh) / 2
							pane(i, u(c - 1) + max(gap, 0.06 / cells), u(c + span) - max(gap, 0.06 / cells), ya, ya + (k - 1) * fh + wh, out + 0.25, X.glowColor(K))
						end
						f += k
					end
				end
			end
		end
	end
	return T
end

-- Street level -------------------------------------------------------------------------------------------------------

-- A block of shops w x d x h with the lobby in front. o { col, neon, text, n = shops per side, up = window floors above, glow }
function S.podium(K, w, d, h, o)
	o = o or {}
	local c = o.cham or 0
	local pts = if c > 0 then X.cham(w, d, c) else X.rect(w, d)
	X.body(K, pts, 0, h, { col = o.col or "#a4a9b6", roof = o.roof or "#6f7480", g = 1.2, lip = o.lip })
	if o.neon ~= false then
		X.ring(K, pts, h - 5, 1.4, 1.2, o.neon or "cyan")
	end
	X.edges(K, pts, function(len, i)
		if len < 40 then
			X.neon(K, 0, 0.4, 2, h - 6, 1, o.neon or "cyan", "b")
			return
		end
		local yaw = select(2, K.cf:ToEulerAnglesYXZ())
		if abs(yaw) < 0.1 then -- the front
			X.entrance(K, 0, 32, { h = min(h - 6, 24), col = o.neon or "cyan", text = o.text, th = 4.2, glow = o.glow or "#8aa7b8", post = o.post })
			local side = (len - 44) / 2
			if side > 16 then
				for _, q in { -1, 1 } do
					K:at(CF(q * (22 + side / 2), 0, 0), function()
						X.shops(K, side, { n = 1 })
					end)
				end
			end
		else
			X.shops(K, len - 4, { n = o.n or max(2, floor(len / 32 + 0.5)), text = 2 })
			if h >= 30 then
				X.facade(K, len - 4, 15.5, max(1, floor((h - 21) / 11)), 11, { wh = 6.5 })
			end
		end
	end)
end
-- An open square: lobby glass on the tier itself, trees and benches round it. o { neon, text, leaf, h }
function S.plaza(K, T, lot, o)
	o = o or {}
	local h = o.h or 26
	for i = 1, T.n do
		local len = T.len(i)
		if len > 5 then
			K:layer("lit")
			T.quad(i, 1 / len, 1 - 1 / len, T.y0 + 0.8, T.y0 + h, 0.7, hex(o.glow or "#bd9c72"))
			local k = max(1, floor(len / 11 + 0.5))
			for c = 0, k do
				T.rib(i, math.clamp(c / k, 0.6 / len, 1 - 0.6 / len), T.y0, T.y0 + h, 1.1, 1.6, o.post or "#2b3140")
			end
		end
	end
	T.ledge(T.y0 + h, 2.4, 2.2, o.post or "#2b3140")
	T.ledge(T.y0 + h + 0.5, 1, 2.5, o.neon or "cyan", "neon", true)
	local front = T.at(T.side("f"), 0.5, T.y0, 0)
	K:at(CF(0, 0, front.Z), function()
		X.entrance(K, 0, min(30, T.len(T.side("f")) * 0.6 + 8), { h = h - 4, col = o.neon or "cyan", text = o.text, th = 4, glow = o.glow, out = 9 })
	end)
	local e = lot / 2 - 11
	for a = -1, 1, 2 do
		for b = -1, 1, 2 do
			X.planter(K, a * e, 0.6, b * e, 13, 13, 2.2, o.leaf)
			X.tree(K, a * e, 2.8, b * e, 1.5, o.leaf, floor(a * 3 + b * 7 + 40))
			for _, q in { { a * (e - 15), b * e }, { a * e, b * (e - 15) } } do
				X.planter(K, q[1], 0.6, q[2], 7, 7, 1.6, o.leaf)
				X.tree(K, q[1], 2.2, q[2], 0.95, o.leaf, floor(q[1] + q[2] * 3 + 400))
			end
		end
	end
end

-- Crowns -------------------------------------------------------------------------------------------------------------
local C = {}
S.C = C
local function at(K, x, y, z, fn)
	K:at(CF(x, y, z), fn)
end
function C.spire(K, x, y, z, h, r, col, n)
	K:layer(K.det):color(hex("#c3cad8")):cyl(x, y, z, r, h * 0.3, n or 8, { r2 = r * 0.55 })
	K:cyl(x, y + h * 0.3, z, r * 0.42, h * 0.7, 6, { r2 = 0.35 })
	K:layer("neon"):color(hex(X.N[col] or col)):cyl(x, y + h * 0.3, z, r * 0.75, 1.6, n or 8, { bottom = true })
	K:cyl(x, y + h, z, 0.9, 2.6, 6, { bottom = true })
end
-- Bits every roof has: machines, a tank, a dish, inside a box of w x d.
function C.plant(K, y, w, d, seed)
	local r = Random.new(seed or 1)
	K:layer("paint"):color(hex("#7f8592")):box(r:NextNumber(-w, w) * 0.12, y, r:NextNumber(-d, d) * 0.12, w * 0.42, r:NextNumber(8, 15), d * 0.4, { top = hex("#5b606c") })
	for i = 1, 3 do
		local a = i / 3 * 2 * pi + r:NextNumber(0, 1)
		X.ac(K, cos(a) * w * 0.34, y, sin(a) * d * 0.34, 9, 5, 7, 2)
	end
end
-- A lantern: a glowing storey under a floating roof.
function C.lantern(K, form, y, h, col, roof)
	local T = S.tier(K, y, y + h, form, { col = "#2b3140", ph = 0, win = false, roof = roof or "#3a3f4c" })
	K:layer("neon")
	for i = 1, T.n do
		if T.len(i) > 3 then
			T.quad(i, 0.04, 0.96, y + 1, y + h - 2, 0.4, hex(X.N[col] or col):Lerp(Color3.new(), 0.25))
		end
	end
	T.ribs(y, y + h, 8, 1, 1, "#2b3140")
	T.ledge(y + h - 1, 2.4, 2.6, roof or "#3a3f4c")
	return T
end
function C.pyramid(K, pts, y, h, col, x, z, k)
	K:layer("paint"):color(hex(col)):prism(pts, y, y + h, { scale = k or 0.0001, about = { x or 0, z or 0 }, top = hex("#5b606c") })
end
function C.dome(K, x, y, z, r, h, n, col, rings, lit)
	K:layer(if lit then "neon" else "paint")
	local k = rings or 5
	for i = 0, k - 1 do
		local a, b = i / k * pi / 2, (i + 1) / k * pi / 2
		K:color(hex(col)):cyl(x, y + sin(a) * h, z, r * cos(a), (sin(b) - sin(a)) * h, n, { r2 = max(0.05, r * cos(b)) })
	end
end
-- A ring of blades standing on the roof edge and leaning in or out.
function C.claws(K, r, y, h, k, w, lean, col, neon)
	for i = 1, k do
		K:at(CF(0, y, 0) * ANG(0, i / k * 2 * pi, 0), function()
			K:layer("paint"):color(hex(col)):box(0, 0, -r, w, h, 4, { taper = { 0.35, 0.5 }, shift = { 0, -lean } })
			if neon then
				K:layer("neon"):color(hex(X.N[neon] or neon)):box(0, 0, -r - 2.2, w * 0.22, h * 0.98, 0.6, { taper = { 0.6, 1 }, shift = { 0, -lean + 1.1 } })
			end
		end)
	end
end
-- A ring lying in the air on thin posts.
function C.halo(K, x, y, z, r, t, h, n, col, body, tilt)
	K:at(CF(x, y, z) * ANG(rad(tilt or 0), 0, 0), function()
		local function hoop(r1, r2, a, b, c, layer)
			K:layer(layer):color(hex(X.N[c] or c))
			for i = 1, n do
				local p, q = i / n * 2 * pi, (i + 1) / n * 2 * pi
				local function P(rr, yy, ang)
					return V(cos(ang) * rr, yy, sin(ang) * rr)
				end
				K:quad(P(r1, a, q), P(r1, a, p), P(r1, b, p), P(r1, b, q))
				K:quad(P(r2, a, p), P(r2, a, q), P(r2, b, q), P(r2, b, p))
				K:quad(P(r2, b, p), P(r2, b, q), P(r1, b, q), P(r1, b, p))
				K:quad(P(r1, a, p), P(r1, a, q), P(r2, a, q), P(r2, a, p))
			end
		end
		hoop(r, r - t, 0, h, body or "#c3cad8", K.det)
		hoop(r + 0.5, r + 0.1, h * 0.3, h * 0.7, col, "neon")
	end)
end
-- Roof garden inside a square of half-size a.
function C.garden(K, y, a, leaf, seed, k)
	K:layer(K.det):color(hex("#c9a47e")):box(0, y, 0, a * 1.8, 0.5, a * 1.8)
	local r = Random.new(seed or 1)
	for i = 1, k or 6 do
		local t = i / (k or 6) * 2 * pi
		local x, z = cos(t) * a * 0.62, sin(t) * a * 0.62
		X.planter(K, x, y + 0.5, z, 6, 6, 1.6, leaf)
		X.tree(K, x, y + 2, z, r:NextNumber(0.8, 1.25), leaf, i + (seed or 1))
	end
end
-- Letters across a wall frame, big enough to read from the next district.
function S.name(K, T, side, text, y, h, col)
	T.wall(T.side(side), function()
		X.letters(K, text, 0, y, h, 3, col, 2)
	end)
end
function S.ad(K, T, side, y, w, h, ad, col, x)
	T.wall(T.side(side), function()
		X.screen(K, x or 0, y, w, h, 3, ad, col)
	end)
end

-- Building them ------------------------------------------------------------------------------------------------------

S.designs, S.order = {}, {}
for _, m in script.Parent:GetChildren() do
	if m:IsA("ModuleScript") and m.Name:find("^Skyline_%d") then
		for _, d in require(m)(S) do
			S.designs[d[1]] = d
			table.insert(S.order, d[1])
		end
	end
end
function S.build(name, MK)
	local d = assert(S.designs[name], `Kit_Skyline has no {name}`)
	local o = d[6] or {}
	local K = MK.new(name)
	K:size(d[2], d[3], d[4])
	K.rng = Random.new(o.seed or #name * 31 + d[4])
	K.det = "glass"
	K.glow = X.GLOW[o.glow or "warm"]
	K.amt = o.lit or 0.4
	K.collide = { paint = "precise", trim = "none" }
	K.nshop = o.shop or floor(d[4]) % 16
	K.smooth = o.smooth
	X.slab(K, d[2], d[3], o.ground)
	d[5](K, S, S.F, S.C, X)
	return K
end
return S
