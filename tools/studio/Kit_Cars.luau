-- Studio tool: low-poly vehicle skins and wheels, built with MeshKit.
--   local MK = require(game.ServerStorage.Tools.MeshKit:Clone())
--   local Cars = require(game.ServerStorage.Tools.Kit_Cars:Clone())
--   Cars.show(name, MK, cf, paint)   throwaway look with stand-in wheels
--   Cars.publish(name, MK)           publishes the meshes -> ServerStorage.KitCars.<name> (wheels: ServerStorage.Kit)
-- A skin is built at its in-game size (Config.Vehicles size / wheelbase), faces -Z, ground at y = 0, origin midway
-- between the axles, and has no wheels. Everything is written for the right side (+X) and mirrored.
-- Layers -> parts: paint -> Paint (attribute Paint = true), trim -> Trim, glass -> Glass (see-through), neon -> Lights,
-- trim_FrontBumper / trim_RearBumper -> loose pieces with a Section attribute (CrumpleController bends and drops them).

local V = Vector3.new
local Cars = {}
Cars.List = {
	"HaldenBrawler", "CorsoVento", "KaitoMino", "BrandtArlo", "HaldenSentinel", "BrandtKestrel", "HaldenHauler",
	"BoxVan", "SWATVan", "VeranoTransitBus", "KaitoRush", "WheelSport", "WheelTruck", "WheelBike",
	"CorsoCuneo", "VarroStrada", "VarroQuaranta", "AldaneVelo", "ValmontSouverain", "ReinhardtNeun", "HaldenManta", "KaitoRyujin",
	"KaitoTora", "KaitoHachi", "BrandtFalke", "HaldenStallion", "BrandtRegent", "AshcombeMonarch", "KaitoSora", "VoltraArc", "TaxiCab",
	"HaldenRidge", "HaldenBaron", "VoltraSlab", "Ambulance", "HaldenBulwark", "Juggernaut", "WheelY", "WheelTen", "WheelStar", "WheelSteel", "WheelDisc",
}
-- Cars that also exist as a parked, three-mesh copy with its wheels on (ServerStorage.Kit.PC_<name>).
Cars.Parked = {
	"KaitoSora", "BrandtArlo", "KaitoMino", "VoltraArc", "KaitoHachi", "BrandtFalke", "BrandtRegent", "HaldenBrawler", "HaldenStallion",
	"HaldenBaron", "HaldenRidge", "HaldenHauler", "BrandtKestrel", "KaitoRyujin", "HaldenManta", "ReinhardtNeun", "VarroStrada", "CorsoVento",
}
local make = {}

local function g(v)
	return Color3.new(v, v, v)
end
-- Shades of the paint layer: the planes read even in flat light.
local TOP, SHOULDER, SIDE, LOW, LIP = g(1), g(0.95), g(0.88), g(0.79), g(0.68)
local DARK, BLACK, GREY, SILVER = "#1c1d20", "#0f1012", "#34363b", "#c6c8cc"
local NAVY = "#13213a"
local CABIN, CABIN2 = "#303136", "#212226"
local LAMP, TAIL, AMBER = "#ffd36b", "#b8140f", "#e07a10"

-- Faces ------------------------------------------------------------------------------------------------------------

local function mir(p)
	return V(-p.X, p.Y, p.Z)
end

local function t1(K, a, b, c, col)
	if (b - a):Cross(c - a).Magnitude > 4e-4 then
		K:tri(a, b, c, col)
	end
end

-- A quad cut along the diagonal that makes it bulge outwards. both = also its mirror image.
local function quad(K, a, b, c, d, col, both)
	local n = (c - a):Cross(d - b)
	local list
	if ((a + c) / 2 - (b + d) / 2):Dot(n) >= -1e-5 then
		list = { { a, b, c }, { a, c, d } }
	else
		list = { { a, b, d }, { b, c, d } }
	end
	for _, t in list do
		t1(K, t[1], t[2], t[3], col)
		if both then
			t1(K, mir(t[1]), mir(t[3]), mir(t[2]), col)
		end
	end
end

local function q1(K, a, b, c, d, col)
	quad(K, a, b, c, d, col, false)
end

local function q2(K, a, b, c, d, col)
	quad(K, a, b, c, d, col, true)
end

local function t2(K, a, b, c, col)
	t1(K, a, b, c, col)
	t1(K, mir(a), mir(c), mir(b), col)
end

-- Runs fn(1) and fn(-1) for things built from K:box and the like.
local function both(fn)
	fn(1)
	fn(-1)
end

-- A box given by its 8 corners: lo and hi are { x0, x1, z0, z1, y } rectangles (bottom and top), mirrored if both.
local function hexa(K, lo, hi, col, o)
	o = o or {}
	local function r(s)
		return V(s[2], s[5], s[3]), V(s[1], s[5], s[3]), V(s[1], s[6] or s[5], s[4]), V(s[2], s[6] or s[5], s[4])
	end
	local a, b, c, d = r(lo) -- front right, front left, back left, back right
	local A, B, C, D = r(hi)
	local skip = o.skip or ""
	local m = o.both or false
	if not skip:find("f") then
		quad(K, a, b, B, A, o.front or col, m)
	end
	if not skip:find("k") then
		quad(K, c, d, D, C, o.back or col, m)
	end
	if not skip:find("r") then
		quad(K, d, a, A, D, o.side or col, m)
	end
	if not skip:find("l") then
		quad(K, b, c, C, B, o.side or col, m)
	end
	if not skip:find("t") then
		quad(K, D, A, B, C, o.top or col, m)
	end
	if not skip:find("b") then
		quad(K, a, d, c, b, o.under or col, m)
	end
end

-- A round lamp or pipe along Z: its face looks to -Z (dir -1) or +Z (dir 1); z = the face, depth = how far it goes back.
local function lamp(K, x, y, z, r, n, dir, depth, faceCol, sideCol)
	local function p(i, zz)
		local a = (i - 0.5) / n * math.pi * 2
		return V(x + math.sin(a) * r, y + math.cos(a) * r, zz)
	end
	local face, back = {}, {}
	for i = 1, n do
		face[i], back[i] = p(i, z), p(i, z - dir * depth)
	end
	if faceCol then
		for i = 2, n - 1 do
			if dir < 0 then
				t1(K, face[1], face[i], face[i + 1], faceCol)
			else
				t1(K, face[1], face[i + 1], face[i], faceCol)
			end
		end
	end
	if sideCol then
		for i = 1, n do
			local j = i % n + 1
			if dir < 0 then
				q1(K, face[i], back[i], back[j], face[j], sideCol)
			else
				q1(K, face[j], back[j], back[i], face[i], sideCol)
			end
		end
	end
end

-- Body shell -------------------------------------------------------------------------------------------------------
-- o.secs: cross-sections from nose to tail, { z, {x, y, dz}, ... }: points run from the sill up over the shoulder to the
--   centre line (last x = 0). The last but one point is the foot of the windows in the cabin.
-- o.arches: { { z = , y = , r = } }, o.open = { zFrom, zTo }: no top strip there (the cabin), o.cols: colour per strip.

local function sectionAt(o, z)
	local secs = o.secs
	local i = 1
	while i < #secs - 1 and z > secs[i + 1][1] do
		i += 1
	end
	local a, b = secs[i], secs[i + 1]
	local t = math.clamp((z - a[1]) / (b[1] - a[1]), 0, 1)
	local out = {}
	for j = 2, #a do
		local p, q = a[j], b[j]
		out[j - 1] = V(p[1], p[2], a[1] + (p[3] or 0)):Lerp(V(q[1], q[2], b[1] + (q[3] or 0)), t)
	end
	return out
end

local ARCH_N = 5
local function archPath(a)
	local pts = {}
	for i = 0, ARCH_N do
		local t = i / ARCH_N * math.pi
		pts[i + 1] = { a.z - math.cos(t) * a.r, a.y + math.sin(t) * a.r }
	end
	return pts
end

local function archY(a, z)
	local pts = archPath(a)
	for i = 1, #pts - 1 do
		local p, q = pts[i], pts[i + 1]
		if z <= q[1] + 1e-6 then
			return p[2] + (q[2] - p[2]) * math.clamp((z - p[1]) / (q[1] - p[1]), 0, 1)
		end
	end
	return pts[#pts][2]
end

local function clip(pts, y)
	for j = 1, #pts - 1 do
		local p, q = pts[j], pts[j + 1]
		if p.Y < y and q.Y >= y then
			local cut = p:Lerp(q, (y - p.Y) / (q.Y - p.Y))
			for k = 1, j do
				pts[k] = cut
			end
			return pts
		end
	end
	return pts
end

-- Half-width of the shell at height y.
local function shellX(o, z, y)
	local pts = sectionAt(o, z)
	if y <= pts[1].Y then
		return pts[1].X
	end
	for j = 1, #pts - 1 do
		local p, q = pts[j], pts[j + 1]
		if p.Y <= y and q.Y >= y and q.Y > p.Y then
			return p.X + (q.X - p.X) * (y - p.Y) / (q.Y - p.Y)
		end
	end
	return pts[#pts - 1].X
end

local function shell(K, o)
	local cols = o.cols or { LOW, SIDE, SHOULDER, TOP, TOP }
	local zs, seen = {}, {}
	local function add(z)
		local key = math.floor(z * 1000 + 0.5)
		if not seen[key] then
			seen[key] = true
			table.insert(zs, z)
		end
	end
	for _, s in o.secs do
		add(s[1])
	end
	for _, a in o.arches do
		for _, p in archPath(a) do
			add(p[1])
		end
	end
	if o.open then
		add(o.open[1])
		add(o.open[2])
	end
	for _, z in o.cuts or {} do
		add(z)
	end
	table.sort(zs)
	for i = 1, #zs - 1 do
		local za, zb = zs[i], zs[i + 1]
		local mid = (za + zb) / 2
		local A, B = sectionAt(o, za), sectionAt(o, zb)
		for _, a in o.arches do
			if math.abs(mid - a.z) < a.r then
				clip(A, archY(a, za))
				clip(B, archY(a, zb))
			end
		end
		for j = 1, #A - 1 do
			if o.open and j == #A - 1 and mid > o.open[1] and mid < o.open[2] then
				continue
			end
			local c, layer = cols[j], "paint"
			if o.special then -- function(strip, z) -> colour, layer for parts of the shell that are not body colour
				local c2, l2 = o.special(j, mid)
				if c2 then
					c, layer = c2, l2 or "trim"
				end
			end
			K:layer(layer)
			q2(K, B[j], A[j], A[j + 1], B[j + 1], c)
		end
	end
	-- Underside.
	if o.under ~= false then
		K:layer("trim")
		local cuts = { zs[1], zs[#zs] }
		for _, a in o.arches do
			table.insert(cuts, a.z - a.r)
			table.insert(cuts, a.z + a.r)
		end
		table.sort(cuts)
		for i = 1, #cuts - 1 do
			local za, zb = cuts[i], cuts[i + 1]
			local a, b = sectionAt(o, za)[1], sectionAt(o, zb)[1]
			local xa, xb = a.X, b.X
			for _, arch in o.arches do
				if math.abs((za + zb) / 2 - arch.z) < arch.r then
					xa, xb = o.wellX, o.wellX
				end
			end
			local ra, rb = V(xa, a.Y, a.Z), V(xb, b.Y, b.Z)
			q1(K, ra, rb, mir(rb), mir(ra), BLACK)
		end
	end
end

-- A thin plate lying on strip j of the shell from z0 to z1, on both sides. t = where across the strip (0 lower line,
-- 1 upper line): { t low at z0, t high at z0, t low at z1, t high at z1 }. z0 and z1 may be { low, high } for slanted ends.
local function plate(K, o, j, z0, z1, t, col, layer, off, oneSide)
	local function spot(z, k)
		local pts = sectionAt(o, z)
		return pts[j]:Lerp(pts[j + 1], k)
	end
	z0, z1 = if type(z0) == "table" then z0 else { z0, z0 }, if type(z1) == "table" then z1 else { z1, z1 }
	local al, au = spot(z0[1], t[1]), spot(z0[2], t[2])
	local bl, bu = spot(z1[1], t[3]), spot(z1[2], t[4])
	local n = (al - bl):Cross(au - bl)
	if n.Magnitude < 1e-4 then
		n = (au - bl):Cross(bu - bl)
	end
	local d = n.Unit * (off or 0.05)
	K:layer(layer or "trim")
	quad(K, bl + d, al + d, au + d, bu + d, col or DARK, not oneSide)
end

-- Closes the nose (dir -1) or tail (dir 1) with one plane per strip. skip[j] leaves strip j open (for a recess).
local function cap(K, o, dir, skip, cols)
	K:layer("paint")
	local secs = o.secs
	local pts = sectionAt(o, if dir < 0 then secs[1][1] else secs[#secs][1])
	cols = cols or { LOW, SIDE, SHOULDER, SHOULDER, SHOULDER }
	for j = 1, #pts - 1 do
		if skip and skip[j] then
			continue
		end
		local a, b = pts[j], pts[j + 1]
		if dir < 0 then
			q1(K, a, mir(a), mir(b), b, cols[j])
		else
			q1(K, mir(a), a, b, mir(b), cols[j])
		end
	end
	return pts
end

-- A dark recess in place of a strip of the nose or tail: a = lower, b = upper right corner, depth inwards.
local function recess(K, a, b, dir, depth, back, wall)
	K:layer("trim")
	local d = V(0, 0, -dir * depth)
	local sx = V(0.12, 0, 0)
	local A, B = a + d - sx + V(0, 0.06, 0), b + d - sx - V(0, 0.06, 0)
	back, wall = back or BLACK, wall or DARK
	if dir < 0 then
		q1(K, A, mir(A), mir(B), B, back)
		q1(K, a, mir(a), mir(A), A, wall)
		q1(K, B, mir(B), mir(b), b, wall)
		q2(K, a, A, B, b, wall)
	else
		q1(K, mir(A), A, B, mir(B), back)
		q1(K, mir(a), a, A, mir(A), wall)
		q1(K, mir(B), B, b, mir(b), wall)
		q2(K, A, a, b, B, wall)
	end
end

-- Wheel openings: a chunky painted flare and a dark well behind it.
-- f: out = outer x, band = width on the body, lip = flat part, layer / cols for dark plastic flares.
local function flares(K, o, f)
	for _, a in o.arches do
		local path = archPath(a)
		local inner, dirs = {}, {}
		local function sill(z)
			return sectionAt(o, z)[1].Y
		end
		table.insert(inner, { path[1][1], sill(path[1][1]) })
		table.insert(dirs, { -1, 0 })
		for i, p in path do
			local t = (i - 1) / ARCH_N * math.pi
			table.insert(inner, p)
			table.insert(dirs, { -math.cos(t), math.sin(t) })
		end
		table.insert(inner, { path[#path][1], sill(path[#path][1]) })
		table.insert(dirs, { 1, 0 })
		local rows = {}
		for i, p in inner do
			local d = dirs[i]
			local lip, band, out = f.lip or 0.18, f.band or 0.4, f.out
			if i == 1 or i == #inner then -- the feet thin out towards the sill
				lip, band, out = lip * 0.4, band * 0.4, shellX(o, p[1], p[2]) + 0.04
			end
			local z2, y2 = p[1] + d[1] * band, p[2] + d[2] * band
			local pts = sectionAt(o, z2)
			local ceil = pts[#pts - 2].Y - 0.03
			y2 = math.min(y2, ceil)
			local z1, y1 = p[1] + d[1] * lip, math.min(p[2] + d[2] * lip, ceil - 0.05)
			rows[i] = {
				V(out - 0.3, p[2], p[1]),
				V(out, p[2], p[1]),
				V(out - 0.03, y1, z1),
				V(shellX(o, z2, y2) - 0.03, y2, z2),
				V(o.wellX, p[2], p[1]),
			}
			-- The well must stay below the bonnet or boot.
			local h, c = sectionAt(o, p[1])[#pts - 1], sectionAt(o, p[1])[#pts]
			local roof = c.Y + (h.Y - c.Y) * math.min(1, o.wellX / h.X)
			if p[2] > roof - 0.03 then
				warn(`[Kit_Cars] {K.name}: the wheel well at z {a.z} comes through the body ({p[2]} > {roof})`)
			end
		end
		K:layer(f.layer or "paint")
		local c = f.cols or { LIP, SIDE, SHOULDER }
		for i = 1, #rows - 1 do
			local A, B = rows[i], rows[i + 1]
			for j = 1, 3 do
				q2(K, B[j], A[j], A[j + 1], B[j + 1], c[j])
			end
		end
		K:layer("trim")
		local wall = {}
		for i = 1, #rows - 1 do
			local A, B = rows[i], rows[i + 1]
			q2(K, B[5], A[5], A[1], B[1], BLACK)
			table.insert(wall, A[5])
		end
		table.insert(wall, rows[#rows][5])
		for i = 2, #wall - 1 do
			t2(K, wall[1], wall[i], wall[i + 1], BLACK)
		end
	end
end

-- Windows ----------------------------------------------------------------------------------------------------------

-- A framed window. pts: corners, counter-clockwise from outside; inset[i]: frame width along edge i (pts i -> i + 1).
-- o.layer / o.col: the frame; o.dark[i] = true makes that side of the frame dark plastic.
local function window(K, pts, inset, o)
	o = o or {}
	local p, e, dark = {}, {}, {}
	for i, a in pts do
		local b = pts[i % #pts + 1]
		if (a - b).Magnitude > 0.02 then
			table.insert(p, a)
			table.insert(e, inset[i])
			table.insert(dark, (o.dark and o.dark[i]) or false)
		end
	end
	local n = #p
	local c, nrm = Vector3.zero, Vector3.zero
	for _, a in p do
		c += a / n
	end
	for i, a in p do
		nrm += (a - c):Cross(p[i % n + 1] - c)
	end
	nrm = nrm.Unit
	local u = p[2] - p[1]
	u = (u - nrm * u:Dot(nrm)).Unit
	local v = nrm:Cross(u)
	local function ring(extra, depth)
		local lines = {}
		for i, a in p do
			local b = p[i % n + 1]
			local ax, ay = (a - c):Dot(u), (a - c):Dot(v)
			local dx, dy = (b - c):Dot(u) - ax, (b - c):Dot(v) - ay
			local l = math.sqrt(dx * dx + dy * dy)
			dx, dy = dx / l, dy / l
			local k = e[i] + extra
			lines[i] = { ax - dy * k, ay + dx * k, dx, dy }
		end
		local out = {}
		for i = 1, n do
			local m, q = lines[(i - 2) % n + 1], lines[i]
			local det = m[3] * q[4] - m[4] * q[3]
			local t = ((q[1] - m[1]) * q[4] - (q[2] - m[2]) * q[3]) / det
			out[i] = c + u * (m[1] + m[3] * t) + v * (m[2] + m[4] * t) - nrm * depth
		end
		return out
	end
	local inner = ring(0, 0)
	for i = 1, n do
		local j = i % n + 1
		if dark[i] then
			K:layer("trim")
			q1(K, p[i], p[j], inner[j], inner[i], DARK)
		else
			K:layer(o.layer or "paint")
			q1(K, p[i], p[j], inner[j], inner[i], o.col or SHOULDER)
		end
		if not o.noBack then
			K:layer("trim")
			q1(K, p[i], inner[i], inner[j], p[j], CABIN2)
		end
	end
	if o.pane ~= false then
		K:layer(o.paneLayer or "glass")
		local pane = ring(-0.05, 0.07)
		for i = 2, n - 1 do
			t1(K, pane[1], pane[i], pane[i + 1], K.pane or NAVY)
		end
	end
	return inner
end

local function windows(K, pts, inset, o)
	window(K, pts, inset, o)
	local n = #pts
	local rp, ri, rd = {}, {}, {}
	for i = 1, n do
		rp[i] = mir(pts[n + 1 - i])
		local e = (n - 1 - i) % n + 1 -- the edge from old point n+1-i back to n-i
		ri[i] = inset[e]
		rd[i] = o and o.dark and o.dark[e]
	end
	local copy = {}
	for k, val in o or {} do
		copy[k] = val
	end
	copy.dark = rd
	window(K, rp, ri, copy)
end

-- The cabin above the belt. o.base = z of each window post at the foot (points are taken from the shell), o.top = the same
-- posts at the roof { x, y, z }. o.posts[i] = { front, back } frame widths of side window i.
-- o.front / o.back = { bottom, side, top } frame widths of the windscreen and rear window (back = false: none).
local function cabin(K, s, o)
	local base, top = {}, {}
	for i, z in o.base do
		if type(z) == "table" then
			base[i] = V(z[1], z[2], z[3])
		else
			local pts = sectionAt(s, z)
			base[i] = pts[#pts - 1] + V(0.03, -0.05, 0) -- a little into the shell, so no light shows between them
		end
		top[i] = V(o.top[i][1], o.top[i][2], o.top[i][3])
	end
	local n = #base
	local f = o.front or { 0.12, 0.2, 0.2 }
	local R0, R1 = base[1], top[1]
	local solid = o.opaque -- dark glass nobody can see through: no inner faces at all
	window(K, { R0, mir(R0), mir(R1), R1 }, { f[1], f[2], f[3], f[2] }, { col = o.frontCol or TOP, dark = o.frontDark or { true }, layer = o.frontLayer, noBack = solid })
	if o.back ~= false then
		local k = o.back or { 0.15, 0.25, 0.2 }
		local B0, B1 = base[n], top[n]
		window(K, { mir(B0), B0, B1, mir(B1) }, { k[1], k[2], k[3], k[2] }, { col = o.backCol or SHOULDER, dark = o.backDark, pane = o.backPane, layer = o.backLayer, noBack = solid })
	end
	for i = 1, n - 1 do
		local w = o.posts[i]
		if w.solid then
			K:layer(w.layer or "paint")
			q2(K, base[i + 1], base[i], top[i], top[i + 1], w.col or SHOULDER)
		else
			windows(K, { base[i + 1], base[i], top[i], top[i + 1] }, { w[3] or o.sill or 0.12, w[1], w[4] or o.head or 0.16, w[2] }, { col = w.col or o.postCol or SHOULDER, dark = w.dark, pane = w.pane, layer = w.layer or o.postLayer, noBack = solid })
		end
	end
	-- Roof: a bevel up to a flat top, and a dark ceiling.
	local ri, rise = o.bevel or 0.4, o.crown or 0.2
	local inner = {}
	for i, p in top do
		local dz = if i == 1 then ri else if i == n then -ri else 0
		inner[i] = p + V(-ri, rise, dz)
	end
	K:layer(o.roofLayer or "paint")
	local ct, cs = o.roofCol or TOP, o.bevelCol or SHOULDER
	q1(K, top[1], mir(top[1]), mir(inner[1]), inner[1], cs)
	q1(K, mir(top[n]), top[n], inner[n], mir(inner[n]), cs)
	for i = 1, n - 1 do
		q2(K, top[i + 1], top[i], inner[i], inner[i + 1], cs)
		q1(K, inner[i + 1], inner[i], mir(inner[i]), mir(inner[i + 1]), ct)
	end
	K:layer("trim")
	if not solid then
		for i = 1, n - 1 do
			q1(K, top[i], top[i + 1], mir(top[i + 1]), mir(top[i]), CABIN2)
		end
	end
	-- Tub: walls from the belt down to the floor, seen through the windows.
	K.floorY = o.floor
	if o.floor then
		local fy, fx = o.floor, o.floorX
		local z0, z1 = base[1].Z + (o.toe or 0.4), base[n].Z - (o.heel or 0.4)
		if o.tubEnd then
			z1 = o.tubEnd
		end
		local low = {}
		for i, p in base do
			low[i] = V(fx, fy, math.clamp(p.Z, z0, z1))
		end
		for i = 1, n - 1 do
			q2(K, base[i + 1], base[i], low[i], low[i + 1], CABIN)
		end
		q1(K, base[1], mir(base[1]), mir(low[1]), low[1], CABIN)
		q1(K, mir(base[n]), base[n], low[n], mir(low[n]), CABIN)
		q1(K, low[n], low[1], mir(low[1]), mir(low[n]), CABIN2)
	end
	return base, top
end

-- A plate on side wall i of the cabin: u runs from post i (0) to post i + 1 (1), v from the foot (0) to the roof (1).
local function wallPlate(K, base, top, i, u0, u1, v0, v1, off, col, layer)
	local function at(u, v)
		return base[i]:Lerp(base[i + 1], u):Lerp(top[i]:Lerp(top[i + 1], u), v)
	end
	local a, b, c, d = at(u1, v0), at(u0, v0), at(u0, v1), at(u1, v1)
	local n = (c - a):Cross(d - b).Unit * off
	K:layer(layer or "trim")
	q2(K, a + n, b + n, c + n, d + n, col)
end

-- Interior ---------------------------------------------------------------------------------------------------------

-- y = top of the cushion, z = where the sitter's back is.
local function seat(K, x, y, z, w, col, h)
	K:layer("trim")
	local hw = w / 2
	hexa(K, { x - hw, x + hw, z - 1.7, z + 0.1, math.max(y - 0.7, K.floorY or 0) }, { x - hw, x + hw, z - 1.7, z + 0.1, y }, col, { skip = "bk" })
	h = h or 2.3
	hexa(K, { x - hw, x + hw, z, z + 0.45, y - 0.1 }, { x - hw + 0.12, x + hw - 0.12, z + 0.45, z + 0.8, y + h }, col, { skip = "b" })
	hexa(K, { x - 0.4, x + 0.4, z + 0.42, z + 0.72, y + h + 0.05 }, { x - 0.34, x + 0.34, z + 0.5, z + 0.78, y + h + 0.6 }, col, { skip = "b" })
end

local function dash(K, w, y0, y1, z0, z1, wheelX, wheelY)
	K:layer("trim")
	hexa(K, { -w, w, z0, z1, y0 }, { -w, w, z0, z1 - 0.25, y1 }, CABIN2, { skip = "fb", top = CABIN })
	if wheelX then
		K:color(BLACK)
		K:at(CFrame.new(wheelX, wheelY, z1 + 0.35) * CFrame.Angles(math.rad(65), 0, 0), function()
			K:cyl(0, 0, 0, 0.55, 0.1, 6, { bottom = true, top = GREY })
		end)
	end
end

-- A round lamp in a dark ring.
local function roundLamp(K, x, y, z, r, dir, col, ring)
	K:layer("trim")
	lamp(K, x, y, z, r, 8, dir, 0.45, BLACK, ring or DARK)
	K:layer("neon")
	lamp(K, x, y, z + dir * 0.05, r * 0.8, 8, dir, 0.1, col, nil)
end

-- A bumper lip that follows the nose: outline in plan { x at the back, x at the front }, front z, back z, y0, y1.
local function chin(K, xb, xf, zf, zb, y0, y1, lean, col, top)
	local dir = if zf < zb then -1 else 1
	local function ring(y, zz, dx)
		return V(xb + dx, y, zb), V(xf + dx, y, zz)
	end
	local a, b = ring(y0, zf, -0.12)
	local A, B = ring(y1, zf + dir * (lean or 0.12), 0)
	col, top = col or DARK, top or GREY
	if dir < 0 then
		q2(K, a, b, B, A, col)
		q1(K, b, mir(b), mir(B), B, col)
		q1(K, A, B, mir(B), mir(A), top)
		q1(K, b, a, mir(a), mir(b), BLACK)
	else
		q2(K, b, a, A, B, col)
		q1(K, mir(b), b, B, mir(B), col)
		q1(K, B, A, mir(A), mir(B), top)
		q1(K, a, b, mir(b), mir(a), BLACK)
	end
end

-- Words on both sides of the shell: strip j between its lines, centred at z.
local function words(K, o, text, j, z, w, h, opts)
	local pts = sectionAt(o, z)
	local a, b = pts[j], pts[j + 1]
	local mid = (a + b) / 2
	local lean = math.atan2(a.X - b.X, b.Y - a.Y)
	both(function(k)
		K:at(CFrame.new(k * mid.X, mid.Y, z) * CFrame.Angles(0, 0, k * lean) * CFrame.new(-k * 0.1, 0, 0), function()
			K:sign(text, 0, 0, 0, w, h, if k > 0 then "r" else "l", opts)
		end)
	end)
end

local function mirror(K, x, y, z, layer, col)
	K:layer(layer or "paint")
	hexa(K, { x - 0.1, x + 0.42, z - 0.12, z + 0.12, y }, { x - 0.1, x + 0.48, z - 0.05, z + 0.14, y + 0.36 }, col or SIDE, { both = true, top = if layer then nil else TOP })
end

-- Muscle car: long hood with a scoop, round lamps in a dark grille, fastback, ducktail.
function make.HaldenBrawler(K)
	K.wheelbase = 10
	K:size(6.8, 17, 4.8)
	K.tints = { "#c22a22", "#e2761b", "#1f4f9c", "#f0c020", "#2c3038", "#e8e8e4", "#2f7a45" }
	K.wheels = { x = 2.85, r = 1.25, kind = "WheelSport" }
	local s = {
		wellX = 1.75,
		arches = { { z = -5, y = 1.25, r = 1.46 }, { z = 5, y = 1.25, r = 1.46 } },
		open = { -2.75, 4.25 },
		secs = {
			{ -8.15, { 2.6, 0.95, 0.1 }, { 2.85, 1.45, -0.15 }, { 3.0, 2.1, -0.15 }, { 2.82, 2.95, 0 }, { 2.4, 3.08, 0 }, { 0, 3.14, 0 } },
			{ -7.4, { 2.92, 0.72 }, { 3.1, 1.4 }, { 3.28, 2.2 }, { 3.0, 3.02 }, { 2.5, 3.16 }, { 0, 3.24 } },
			{ -5, { 2.9, 0.68 }, { 3.1, 1.4 }, { 3.32, 2.25 }, { 3.0, 3.12 }, { 2.55, 3.26 }, { 0, 3.36 } },
			{ -2.9, { 2.86, 0.68 }, { 3.02, 1.4 }, { 3.24, 2.3 }, { 2.94, 3.12 }, { 2.6, 3.26 }, { 0, 3.42 } },
			{ 0.8, { 2.82, 0.68 }, { 2.92, 1.4 }, { 3.14, 2.35 }, { 2.88, 3.12 }, { 2.58, 3.24 }, { 0, 3.3 } },
			{ 3.2, { 2.88, 0.7 }, { 3.05, 1.4 }, { 3.3, 2.45 }, { 3.0, 3.34 }, { 2.55, 3.45 }, { 0, 3.5 } },
			{ 5, { 2.92, 0.72 }, { 3.12, 1.45 }, { 3.37, 2.5 }, { 3.04, 3.46 }, { 2.5, 3.54 }, { 0, 3.58 } },
			{ 7.6, { 2.9, 0.95 }, { 3.08, 1.55 }, { 3.24, 2.4 }, { 2.98, 3.4 }, { 2.45, 3.5 }, { 0, 3.55 } },
			{ 8.3, { 2.6, 1.1, 0 }, { 2.85, 1.6, 0.12 }, { 3.02, 2.4, 0.12 }, { 2.84, 3.33, -0.1 }, { 2.4, 3.42, -0.1 }, { 0, 3.45, -0.1 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.4)
	local tail = cap(K, s, 1, { [3] = true })
	recess(K, tail[3], tail[4], 1, 0.3)
	flares(K, s, { out = 3.42, band = 0.42, lip = 0.18 })
	plate(K, s, 3, 2.3, 3.35, { 0.12, 0.8, 0.12, 0.62 }, BLACK)
	-- Hood scoop and ducktail.
	K:layer("paint")
	hexa(K, { -1.25, 1.25, -6.7, -3.1, 3.1 }, { -0.95, 0.95, -6.35, -3.3, 3.5 }, SHOULDER, { skip = "bf", top = TOP })
	hexa(K, { -2.95, 2.95, 7.1, 8.2, 3.4 }, { -2.8, 2.8, 7.95, 8.45, 3.88 }, SHOULDER, { skip = "b", back = SIDE, top = TOP })
	K:layer("trim")
	hexa(K, { -1.25, 1.25, -6.7, -6.6, 3.1 }, { -0.95, 0.95, -6.35, -6.2, 3.5 }, BLACK, { skip = "btkrl" })
	-- Lamps.
	K:layer("neon")
	both(function(k)
		lamp(K, k * 2.32, 2.52, -8.12, 0.34, 8, -1, 0.3, LAMP, LAMP)
		lamp(K, k * 1.5, 2.52, -8.12, 0.34, 8, -1, 0.3, LAMP, LAMP)
		hexa(K, { k * 2.05 - 0.5, k * 2.05 + 0.5, 8.0, 8.32, 2.66 }, { k * 2.05 - 0.5, k * 2.05 + 0.5, 8.0, 8.26, 3.14 }, TAIL, { skip = "fb" })
		hexa(K, { k * 0.95 - 0.4, k * 0.95 + 0.4, 8.0, 8.32, 2.66 }, { k * 0.95 - 0.4, k * 0.95 + 0.4, 8.0, 8.26, 3.14 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	hexa(K, { -1.05, 1.05, -8.12, -7.8, 2.47 }, { -1.05, 1.05, -8.12, -7.8, 2.57 }, SILVER, { skip = "k" })
	-- Loose bumpers.
	K:layer("trim_FrontBumper")
	chin(K, 3.18, 2.72, -8.12, -7.2, 0.55, 1.12, 0.16)
	K:layer("trim_RearBumper")
	chin(K, 3.15, 2.75, 8.3, 7.4, 0.75, 1.25, 0.14)
	both(function(k)
		lamp(K, k * 1.75, 0.95, 8.62, 0.22, 6, 1, 0.4, BLACK, SILVER)
	end)
	-- Cabin.
	cabin(K, s, {
		base = { -2.9, 0.9, 4.4 },
		top = { { 2.08, 4.5, -1.3 }, { 2.12, 4.6, 0.75 }, { 1.95, 4.5, 1.95 } },
		posts = { { 0.2, 0.14 }, { 0.14, 0.95 } },
		back = { 0.2, 0.3, 0.2 },
		crown = 0.2, bevel = 0.4, floor = 0.75, floorX = 1.72,
	})
	dash(K, 2.3, 1.6, 2.95, -2.7, -1.75, -1.36, 2.62)
	seat(K, -1.36, 1.05, 0.0, 1.5, "#b9bec7")
	seat(K, 1.36, 1.05, 0.0, 1.5, "#b9bec7")
	hexa(K, { -2.0, 2.0, 1.8, 3.2, 0.8 }, { -2.0, 2.0, 1.8, 3.2, 1.3 }, "#b9bec7", { skip = "bk" })
	hexa(K, { -2.0, 2.0, 2.9, 3.3, 1.2 }, { -2.0, 2.0, 3.3, 3.6, 3.1 }, "#b9bec7", { skip = "bk" })
	mirror(K, 2.75, 3.3, -2.0)
end

-- Wheels lie along X; both faces are alike, so one mesh serves every corner.
local function wheelRing(r, n, x)
	local out = {}
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		out[i] = V(x, math.cos(a) * r, math.sin(a) * r)
	end
	return out
end

-- prof: { {x, r, colour}, ... } from the tread to the hub on the +X face; the colour is that of the strip that starts there.
local function wheelBody(K, n, prof)
	K:layer("trim")
	local r1 = wheelRing(prof[1][2], n, prof[1][1])
	for i = 1, n do
		local j = i % n + 1
		q1(K, mir(r1[i]), mir(r1[j]), r1[j], r1[i], prof.tread or DARK)
	end
	for k = 1, #prof - 1 do
		local A, B = wheelRing(prof[k][2], n, prof[k][1]), wheelRing(prof[k + 1][2], n, prof[k + 1][1])
		for i = 1, n do
			local j = i % n + 1
			q2(K, A[i], A[j], B[j], B[i], prof[k][3])
		end
	end
	local last = prof[#prof]
	local R = wheelRing(last[2], n, last[1])
	for i = 2, n - 1 do
		t2(K, R[1], R[i], R[i + 1], last[3])
	end
end

-- Flat spokes on the outer face: from radius r0 (half-width w0) to r1 (half-width w1), x at hub and rim.
local function spokes(K, count, x0, r0, w0, x1, r1, w1, col, twist)
	for i = 1, count do
		local a = i / count * math.pi * 2
		local function p(x, r, w, da)
			local aa = a + (da or 0)
			return V(x, math.cos(aa) * r - math.sin(aa) * w, math.sin(aa) * r + math.cos(aa) * w)
		end
		q2(K, p(x0, r0, -w0), p(x1, r1, -w1, twist), p(x1, r1, w1, twist), p(x0, r0, w0), col)
	end
end

function make.WheelSport(K)
	K.radius, K.width = 1.25, 0.9
	K:size(0.9, 2.5, 2.5)
	wheelBody(K, 12, { { 0.36, 1.25, "#23262c" }, { 0.45, 0.93, SILVER }, { 0.28, 0.86, "#14161b" }, tread = "#1a1c21" })
	spokes(K, 5, 0.42, 0.1, 0.17, 0.4, 0.9, 0.13, SILVER)
	local hub = wheelRing(0.24, 5, 0.46)
	for i = 2, 4 do
		t2(K, hub[1], hub[i], hub[i + 1], "#8e959f")
	end
end

-- Supercar: needle nose, cab forward, side intakes, louvred engine cover, big wing.
function make.CorsoCuneo(K)
	K.wheelbase = 9.6
	K:size(7, 15.6, 4.42)
	K.tints = { "#e85c20", "#f2c014", "#d4262a", "#2a63c8", "#e9e7e2", "#3fae49", "#26282d" }
	K.wheels = { x = 2.95, r = 1.2, kind = "WheelSport" }
	K.speckY = 1.0
	local s = {
		wellX = 1.85,
		arches = { { z = -4.8, y = 1.2, r = 1.38 }, { z = 4.8, y = 1.2, r = 1.38 } },
		open = { -3.25, 5.4 },
		secs = {
			{ -7.45, { 2.5, 0.5, 0.1 }, { 2.85, 0.62, -0.1 }, { 2.85, 1.2, -0.15 }, { 2.65, 1.5, 0 }, { 1.9, 1.56, -0.1 }, { 0, 1.6, -0.35 } },
			{ -6.3, { 2.95, 0.45 }, { 3.2, 0.7 }, { 3.3, 1.4 }, { 3.05, 2.24 }, { 2.25, 2.22 }, { 0, 2.2 } },
			{ -4.8, { 3.0, 0.45 }, { 3.2, 0.9 }, { 3.38, 1.95 }, { 3.08, 2.96 }, { 2.35, 2.72 }, { 0, 2.7 } },
			{ -3.4, { 2.9, 0.45 }, { 3.05, 0.9 }, { 3.22, 1.85 }, { 2.98, 2.86 }, { 2.52, 2.8 }, { 0, 2.86 } },
			{ 1.2, { 2.8, 0.45 }, { 2.82, 0.9 }, { 2.98, 1.75 }, { 2.9, 2.8 }, { 2.48, 2.94 }, { 0, 2.94 } },
			{ 2.7, { 2.95, 0.45 }, { 3.2, 0.9 }, { 3.44, 1.9 }, { 3.18, 3.04 }, { 2.3, 3.14 }, { 0, 3.14 } },
			{ 4.8, { 3.0, 0.5 }, { 3.25, 1.0 }, { 3.47, 2.1 }, { 3.18, 3.18 }, { 2.2, 3.28 }, { 0, 3.28 } },
			{ 6.9, { 2.95, 0.8 }, { 3.15, 1.2 }, { 3.32, 2.1 }, { 3.02, 2.95 }, { 2.1, 3.12 }, { 0, 3.14 } },
			{ 7.5, { 2.65, 1.0, -0.1 }, { 2.9, 1.4, 0.1 }, { 3.08, 2.1, 0.15 }, { 2.82, 2.82, 0 }, { 2.0, 2.98, -0.05 }, { 0, 3.0, -0.05 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [2] = true })
	recess(K, nose[2], nose[3], -1, 0.5)
	local tail = cap(K, s, 1, { [3] = true })
	recess(K, tail[3], tail[4], 1, 0.3)
	flares(K, s, { out = 3.5, band = 0.4, lip = 0.16 })
	K:layer("paint")
	hexa(K, { -0.5, 0.5, -7.62, -7.1, 0.6 }, { -0.3, 0.3, -7.62, -7.1, 1.25 }, SHOULDER, { skip = "kbt" })
	-- Intakes behind the doors, slim lamps on the nose.
	plate(K, s, 3, { 1.55, 2.0 }, 2.62, { 0, 0.8, 0, 0.8 }, BLACK)
	plate(K, s, 2, { 1.28, 1.55 }, 2.62, { 0.2, 1, 0.45, 1 }, BLACK)
	plate(K, s, 4, -7.3, -6.2, { 0.02, 0.98, 0.3, 0.98 }, BLACK, "trim", 0.03)
	plate(K, s, 4, -7.18, -6.35, { 0.2, 0.72, 0.5, 0.8 }, LAMP, "neon", 0.09)
	-- Tail: one long light, pipes, wing.
	K:layer("neon")
	hexa(K, { -2.75, 2.75, 7.3, 7.6, 2.42 }, { -2.7, 2.7, 7.3, 7.56, 2.6 }, TAIL, { skip = "fb" })
	K:layer("trim_RearBumper")
	chin(K, 3.05, 2.6, 7.55, 6.7, 0.55, 1.12, 0.12)
	both(function(k)
		lamp(K, k * 0.5, 1.5, 7.9, 0.3, 6, 1, 0.4, BLACK, SILVER)
	end)
	K:layer("trim_FrontBumper")
	chin(K, 3.15, 2.7, -7.6, -6.5, 0.3, 0.52, 0.1)
	K:layer("trim")
	both(function(k)
		hexa(K, { k * 1.9 - 0.12, k * 1.9 + 0.12, 6.3, 7.1, 3.0 }, { k * 1.9 - 0.12, k * 1.9 + 0.12, 6.7, 7.4, 4.0 }, DARK, { skip = "tb" })
		hexa(K, { k * 3.2 - 0.09, k * 3.2 + 0.09, 6.25, 7.75, 3.62 }, { k * 3.2 - 0.09, k * 3.2 + 0.09, 6.4, 7.85, 4.35 }, DARK)
	end)
	K:layer("paint")
	hexa(K, { -3.12, 3.12, 6.35, 7.6, 3.92, 4.05 }, { -3.12, 3.12, 6.4, 7.7, 4.06, 4.26 }, SIDE, { top = TOP, under = LOW, skip = "lr" })
	-- Cabin.
	cabin(K, s, {
		base = { -3.4, 1.15, 5.6 },
		top = { { 1.82, 4.2, -1.25 }, { 1.86, 4.23, 0.45 }, { 1.55, 4.04, 1.5 } }, -- just clears the driver's head
		posts = { { 0.18, 0.2 }, { solid = true } },
		back = { 0.35, 0.3, 0.12 },
		crown = 0.19, bevel = 0.35, floor = 0.5, floorX = 1.72, tubEnd = 1.3,
	})
	K:layer("trim")
	for i = 0, 3 do
		local t = 0.16 + i * 0.2
		local z, y, w = 5.6 - 4.1 * t, 3.21 + 0.83 * t, 1.75 - 0.55 * t
		hexa(K, { -w, w, z - 0.24, z + 0.24, y + 0.05, y - 0.03 }, { -w, w, z - 0.24, z + 0.24, y + 0.2, y + 0.1 }, DARK, { skip = "b", top = GREY })
	end
	dash(K, 2.2, 1.4, 2.62, -3.1, -1.85, -1.4, 2.35)
	seat(K, -1.4, 0.75, 0.0, 1.4, "#d8d4cb", 2.0)
	seat(K, 1.4, 0.75, 0.0, 1.4, "#d8d4cb", 2.0)
	mirror(K, 2.75, 3.0, -2.3)
end

-- Small sporty coupe: short nose with round eyes, tall glasshouse, roof spoiler.
function make.KaitoMino(K)
	K.wheelbase = 9
	K:size(6.2, 14, 5.3)
	K.tints = { "#3f8ccc", "#f2c230", "#e4512f", "#e9e7e2", "#6fbf73", "#d9709a", "#3a3d44" }
	K.wheels = { x = 2.55, r = 1.1, kind = "WheelSport" }
	local s = {
		wellX = 1.5,
		arches = { { z = -4.5, y = 1.1, r = 1.3 }, { z = 4.5, y = 1.1, r = 1.3 } },
		open = { -2.75, 5.5 },
		secs = {
			{ -6.7, { 2.2, 0.72, 0.15 }, { 2.5, 1.25, -0.15 }, { 2.6, 1.8, -0.1 }, { 2.4, 2.45, 0.15 }, { 2.0, 2.62, 0.3 }, { 0, 2.72, 0.3 } },
			{ -5.9, { 2.6, 0.6 }, { 2.78, 1.25 }, { 2.95, 1.9 }, { 2.7, 2.7 }, { 2.25, 2.88 }, { 0, 3.0 } },
			{ -4.5, { 2.62, 0.58 }, { 2.8, 1.25 }, { 3.0, 2.0 }, { 2.74, 2.9 }, { 2.3, 3.04 }, { 0, 3.18 } },
			{ -2.9, { 2.58, 0.58 }, { 2.7, 1.25 }, { 2.94, 2.1 }, { 2.7, 3.02 }, { 2.38, 3.16 }, { 0, 3.32 } },
			{ 0.8, { 2.56, 0.58 }, { 2.66, 1.25 }, { 2.88, 2.15 }, { 2.68, 3.1 }, { 2.38, 3.24 }, { 0, 3.3 } },
			{ 3, { 2.6, 0.6 }, { 2.76, 1.25 }, { 2.98, 2.15 }, { 2.76, 3.24 }, { 2.36, 3.38 }, { 0, 3.4 } },
			{ 4.5, { 2.62, 0.62 }, { 2.82, 1.25 }, { 3.04, 2.15 }, { 2.78, 3.3 }, { 2.32, 3.44 }, { 0, 3.45 } },
			{ 6.1, { 2.58, 0.72 }, { 2.78, 1.3 }, { 2.92, 2.15 }, { 2.66, 3.22 }, { 2.2, 3.42 }, { 0, 3.46 } },
			{ 6.75, { 2.2, 0.9, 0 }, { 2.5, 1.35, 0.1 }, { 2.62, 2.15, 0.12 }, { 2.42, 3.0, -0.02 }, { 2.05, 3.25, -0.12 }, { 0, 3.3, -0.12 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [1] = true })
	recess(K, nose[1], nose[2], -1, 0.35)
	cap(K, s, 1)
	flares(K, s, { out = 3.12, band = 0.42, lip = 0.18 })
	both(function(k)
		roundLamp(K, k * 1.9, 2.06, -6.98, 0.44, -1, LAMP)
		roundLamp(K, k * 2.0, 2.5, 7.0, 0.36, 1, TAIL)
	end)
	K:layer("trim")
	hexa(K, { -1.3, 1.3, -6.92, -6.6, 1.95 }, { -1.3, 1.3, -6.86, -6.6, 2.2 }, BLACK, { skip = "kb" })
	hexa(K, { -1.2, 1.2, 6.6, 6.98, 2.2 }, { -1.2, 1.2, 6.6, 6.92, 2.75 }, BLACK, { skip = "fb" })
	K:layer("trim_FrontBumper")
	chin(K, 2.7, 2.2, -6.72, -5.85, 0.45, 0.74, 0.1)
	K:layer("trim_RearBumper")
	chin(K, 2.65, 2.2, 6.8, 6.0, 0.6, 1.1, 0.12)
	lamp(K, 1.5, 0.85, 7.15, 0.26, 6, 1, 0.4, BLACK, SILVER)
	cabin(K, s, {
		base = { -2.9, 1.0, 5.7 },
		top = { { 1.92, 4.9, -1.4 }, { 1.98, 5.02, 1.0 }, { 1.8, 4.88, 3.6 } },
		posts = { { 0.18, 0.14 }, { 0.14, 0.85 } },
		back = { 0.2, 0.25, 0.2 },
		crown = 0.22, bevel = 0.42, floor = 0.7, floorX = 1.48,
	})
	K:layer("paint")
	hexa(K, { -1.85, 1.85, 3.3, 4.2, 4.86, 4.8 }, { -1.75, 1.75, 3.0, 4.35, 5.08, 5.0 }, SHOULDER, { top = TOP, under = LOW })
	dash(K, 2.1, 1.6, 2.95, -2.7, -1.7, -1.24, 2.65)
	seat(K, -1.24, 1.2, 0.05, 1.45, "#d9b58a")
	seat(K, 1.24, 1.2, 0.05, 1.45, "#d9b58a")
	K:layer("trim")
	hexa(K, { -1.8, 1.8, 2.6, 3.0, 1.2 }, { -1.8, 1.8, 3.1, 3.5, 3.1 }, "#d9b58a", { skip = "bk" })
	mirror(K, 2.5, 3.2, -2.0)
end

-- Family hatchback: long roof, five doors, upright tail with tall lamps.
function make.BrandtArlo(K)
	K.wheelbase = 9.8
	K:size(6.6, 16, 5.2)
	K.tints = { "#7d8794", "#e6e6e2", "#2e3a4d", "#b0352f", "#4f7f6a", "#c9b58c", "#4d86b8" }
	K.wheels = { x = 2.75, r = 1.15, kind = "WheelSport" }
	local s = {
		wellX = 1.7,
		arches = { { z = -4.9, y = 1.15, r = 1.35 }, { z = 4.9, y = 1.15, r = 1.35 } },
		open = { -2.95, 6.7 },
		secs = {
			{ -7.65, { 2.4, 0.78, 0.1 }, { 2.7, 1.3, -0.15 }, { 2.78, 1.9, -0.1 }, { 2.6, 2.5, 0.1 }, { 2.2, 2.64, 0.25 }, { 0, 2.76, 0.25 } },
			{ -6.8, { 2.8, 0.62 }, { 2.98, 1.3 }, { 3.12, 1.95 }, { 2.88, 2.76 }, { 2.4, 2.92 }, { 0, 3.06 } },
			{ -4.9, { 2.82, 0.6 }, { 2.98, 1.3 }, { 3.18, 2.05 }, { 2.92, 2.96 }, { 2.45, 3.1 }, { 0, 3.24 } },
			{ -3.1, { 2.8, 0.6 }, { 2.92, 1.3 }, { 3.14, 2.1 }, { 2.88, 3.06 }, { 2.56, 3.2 }, { 0, 3.36 } },
			{ 1, { 2.78, 0.6 }, { 2.88, 1.3 }, { 3.1, 2.15 }, { 2.88, 3.14 }, { 2.56, 3.28 }, { 0, 3.35 } },
			{ 4.9, { 2.82, 0.62 }, { 3.0, 1.3 }, { 3.2, 2.15 }, { 2.94, 3.24 }, { 2.52, 3.38 }, { 0, 3.42 } },
			{ 7.0, { 2.78, 0.74 }, { 2.96, 1.3 }, { 3.12, 2.15 }, { 2.88, 3.24 }, { 2.45, 3.42 }, { 0, 3.46 } },
			{ 7.75, { 2.4, 0.9, 0 }, { 2.72, 1.35, 0.1 }, { 2.86, 2.15, 0.12 }, { 2.66, 3.1, 0 }, { 2.25, 3.32, -0.1 }, { 0, 3.36, -0.1 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.3)
	cap(K, s, 1)
	flares(K, s, { out = 3.3, band = 0.34, lip = 0.14 })
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 1.98 - 0.6, k * 1.98 + 0.6, -7.68, -7.4, 1.98 }, { k * 1.98 - 0.45, k * 1.98 + 0.5, -7.6, -7.4, 2.44 }, LAMP, { skip = "kb" })
		hexa(K, { k * 2.35 - 0.3, k * 2.35 + 0.3, 7.6, 7.98, 2.0 }, { k * 2.2 - 0.3, k * 2.2 + 0.3, 7.5, 7.84, 3.05 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	hexa(K, { -1.15, 1.15, -7.72, -7.4, 2.12 }, { -1.15, 1.15, -7.7, -7.4, 2.24 }, SILVER, { skip = "k" })
	hexa(K, { -1.1, 1.1, 7.6, 7.96, 1.7 }, { -1.1, 1.1, 7.6, 7.92, 2.15 }, BLACK, { skip = "fb" })
	K:layer("trim_FrontBumper")
	chin(K, 2.92, 2.42, -7.66, -6.7, 0.5, 1.02, 0.12)
	K:layer("trim_RearBumper")
	chin(K, 2.88, 2.45, 7.78, 6.9, 0.62, 1.15, 0.12)
	cabin(K, s, {
		base = { -3.1, 0.55, 4.1, 6.95 },
		top = { { 2.05, 4.78, -1.5 }, { 2.12, 4.92, 0.55 }, { 2.1, 4.9, 3.5 }, { 1.92, 4.74, 5.5 } },
		posts = { { 0.18, 0.12 }, { 0.12, 0.14 }, { 0.14, 0.75 } },
		back = { 0.2, 0.28, 0.2 },
		crown = 0.2, bevel = 0.4, floor = 0.7, floorX = 1.68,
	})
	K:layer("paint")
	hexa(K, { -1.8, 1.8, 5.2, 5.95, 4.74, 4.68 }, { -1.7, 1.7, 5.0, 6.05, 4.95, 4.86 }, SHOULDER, { top = TOP, under = LOW })
	dash(K, 2.2, 1.6, 3.0, -2.9, -1.85, -1.32, 2.65)
	seat(K, -1.32, 1.2, -0.05, 1.45, "#8d8f94")
	seat(K, 1.32, 1.2, -0.05, 1.45, "#8d8f94")
	K:layer("trim")
	hexa(K, { -1.95, 1.95, 1.9, 3.4, 0.8 }, { -1.95, 1.95, 1.9, 3.4, 1.4 }, "#8d8f94", { skip = "bk" })
	hexa(K, { -1.95, 1.95, 3.1, 3.5, 1.3 }, { -1.95, 1.95, 3.5, 3.9, 3.3 }, "#8d8f94", { skip = "bk" })
	mirror(K, 2.68, 3.26, -2.2)
end

-- Patrol sedan: three boxes, black doors, push bar. The two flashing lights come from Graybox and sit on this base.
function make.HaldenSentinel(K)
	K.wheelbase = 10.4
	K:size(6.9, 18, 5.4)
	K.tints = { "#ebebeb", "#20242e", "#2b4a86", "#d9dde2" }
	K.wheels = { x = 2.9, r = 1.2, kind = "WheelSport" }
	K.lightbar = true
	local door = { "#0f1013", "#17181c", "#1e1f24" }
	local s = {
		wellX = 1.82,
		arches = { { z = -5.2, y = 1.2, r = 1.42 }, { z = 5.2, y = 1.2, r = 1.42 } },
		open = { -3.15, 4.9 },
		cuts = { -3.2, 3.6 },
		special = function(j, z)
			if j <= 3 and z > -3.2 and z < 3.6 then
				return door[j]
			end
			return nil
		end,
		secs = {
			{ -8.7, { 2.65, 0.88, 0.1 }, { 2.95, 1.4, -0.12 }, { 3.02, 2.1, -0.1 }, { 2.85, 2.85, 0 }, { 2.4, 2.98, 0.05 }, { 0, 3.08, 0.05 } },
			{ -7.9, { 2.95, 0.7 }, { 3.12, 1.4 }, { 3.28, 2.15 }, { 3.0, 3.0 }, { 2.5, 3.14 }, { 0, 3.26 } },
			{ -5.2, { 2.95, 0.66 }, { 3.12, 1.4 }, { 3.33, 2.2 }, { 3.05, 3.16 }, { 2.55, 3.3 }, { 0, 3.44 } },
			{ -3.3, { 2.92, 0.66 }, { 3.06, 1.4 }, { 3.28, 2.25 }, { 3.0, 3.24 }, { 2.68, 3.38 }, { 0, 3.54 } },
			{ 0.6, { 2.9, 0.66 }, { 3.02, 1.4 }, { 3.25, 2.25 }, { 3.0, 3.3 }, { 2.68, 3.44 }, { 0, 3.5 } },
			{ 5.2, { 2.95, 0.68 }, { 3.12, 1.4 }, { 3.34, 2.25 }, { 3.06, 3.38 }, { 2.6, 3.52 }, { 0, 3.58 } },
			{ 8.0, { 2.92, 0.82 }, { 3.1, 1.4 }, { 3.26, 2.25 }, { 3.0, 3.3 }, { 2.5, 3.46 }, { 0, 3.54 } },
			{ 8.75, { 2.6, 0.98, 0 }, { 2.9, 1.5, 0.1 }, { 3.02, 2.25, 0.1 }, { 2.82, 3.16, 0 }, { 2.4, 3.32, -0.05 }, { 0, 3.38, -0.05 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.3)
	local tail = cap(K, s, 1, { [3] = true })
	recess(K, tail[3], tail[4], 1, 0.25)
	flares(K, s, { out = 3.45, band = 0.36, lip = 0.15 })
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 2.15 - 0.62, k * 2.15 + 0.62, -8.76, -8.4, 2.24 }, { k * 2.15 - 0.6, k * 2.15 + 0.55, -8.68, -8.4, 2.74 }, LAMP, { skip = "kb" })
		hexa(K, { k * 2.1 - 0.72, k * 2.1 + 0.72, 8.5, 8.84, 2.45 }, { k * 2.1 - 0.72, k * 2.1 + 0.6, 8.5, 8.76, 3.0 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	for i = 0, 1 do
		hexa(K, { -1.35, 1.35, -8.78, -8.4, 2.3 + i * 0.24 }, { -1.35, 1.35, -8.76, -8.4, 2.4 + i * 0.24 }, SILVER, { skip = "k" })
	end
	K:layer("trim_FrontBumper")
	chin(K, 3.05, 2.65, -8.72, -7.7, 0.52, 1.1, 0.12)
	both(function(k)
		hexa(K, { k * 0.95 - 0.13, k * 0.95 + 0.13, -9.1, -8.75, 0.75 }, { k * 0.95 - 0.13, k * 0.95 + 0.13, -9.15, -8.8, 2.35 }, DARK, { skip = "b" })
	end)
	hexa(K, { -1.6, 1.6, -9.2, -8.95, 1.72 }, { -1.6, 1.6, -9.22, -8.95, 1.98 }, GREY)
	K:layer("trim_RearBumper")
	chin(K, 3.02, 2.65, 8.8, 7.9, 0.68, 1.25, 0.12)
	cabin(K, s, {
		base = { -3.3, 0.7, 5.05 },
		top = { { 2.12, 4.88, -1.75 }, { 2.2, 5.0, 0.7 }, { 2.05, 4.9, 3.0 } },
		posts = { { 0.18, 0.13 }, { 0.13, 0.85 } },
		back = { 0.2, 0.3, 0.2 },
		crown = 0.2, bevel = 0.4, floor = 0.8, floorX = 1.8,
	})
	-- Light bar base.
	K:layer("trim")
	hexa(K, { -2.25, 2.25, -0.25, 0.97, 5.12 }, { -2.3, 2.3, -0.15, 0.87, 5.4 }, DARK, { skip = "b" })
	hexa(K, { -0.1, 0.1, -0.02, 0.74, 5.38 }, { -0.1, 0.1, 0.02, 0.7, 5.74 }, SILVER, { skip = "b" })
	dash(K, 2.35, 1.7, 3.15, -3.1, -2.0, -1.38, 2.8)
	seat(K, -1.38, 1.32, -0.05, 1.5, "#4a4c52")
	seat(K, 1.38, 1.32, -0.05, 1.5, "#4a4c52")
	K:layer("trim")
	hexa(K, { -2.05, 2.05, 1.9, 3.3, 0.9 }, { -2.05, 2.05, 1.9, 3.3, 1.45 }, "#4a4c52", { skip = "bk" })
	hexa(K, { -2.05, 2.05, 3.0, 3.5, 1.3 }, { -2.05, 2.05, 3.5, 3.9, 3.3 }, "#4a4c52", { skip = "bk" })
	mirror(K, 2.8, 3.42, -2.5)
	words(K, s, "POLICE", 3, 0.1, 4.6, 0.95, { ink = "#f4f4f2" })
end

-- Off-road wagon: upright box, black cladding and arches, roof rails, spare wheel on the tailgate.
function make.BrandtKestrel(K)
	K.wheelbase = 11.2
	K:size(7.4, 18, 6.4)
	K.tints = { "#3f5c74", "#7d8b5a", "#d9d4c5", "#a43a2c", "#c98f2d", "#2c3038", "#8a9299" }
	K.wheels = { x = 3.1, r = 1.45, kind = "WheelTruck" }
	K.speckY = 2.4
	local clad = { "#17181b", "#1f2024" }
	local s = {
		wellX = 1.98,
		arches = { { z = -5.6, y = 1.45, r = 1.7 }, { z = 5.6, y = 1.45, r = 1.7 } },
		open = { -3.75, 7.9 },
		special = function(j)
			return if j == 1 then clad[2] else nil
		end,
		secs = {
			{ -8.6, { 2.85, 1.3, 0.3 }, { 3.15, 1.9, -0.1 }, { 3.22, 2.6, -0.1 }, { 3.08, 3.5, 0 }, { 2.6, 3.62, 0.1 }, { 0, 3.72, 0.1 } },
			{ -7.8, { 3.15, 1.05 }, { 3.35, 1.9 }, { 3.5, 2.7 }, { 3.28, 3.66 }, { 2.72, 3.8 }, { 0, 3.92 } },
			{ -5.6, { 3.18, 0.98 }, { 3.35, 1.9 }, { 3.54, 2.75 }, { 3.3, 3.78 }, { 2.78, 3.92 }, { 0, 4.05 } },
			{ -3.9, { 3.15, 0.95 }, { 3.3, 1.9 }, { 3.5, 2.8 }, { 3.26, 3.86 }, { 2.92, 4.0 }, { 0, 4.16 } },
			{ 0.5, { 3.12, 0.95 }, { 3.26, 1.9 }, { 3.46, 2.8 }, { 3.24, 3.9 }, { 2.92, 4.04 }, { 0, 4.1 } },
			{ 5.6, { 3.18, 0.98 }, { 3.35, 1.9 }, { 3.54, 2.8 }, { 3.3, 3.96 }, { 2.92, 4.08 }, { 0, 4.1 } },
			{ 8.0, { 3.12, 1.12 }, { 3.32, 1.9 }, { 3.48, 2.8 }, { 3.24, 3.96 }, { 2.86, 4.08 }, { 0, 4.1 } },
			{ 8.65, { 2.85, 1.35, -0.1 }, { 3.15, 1.95, 0.1 }, { 3.26, 2.8, 0.1 }, { 3.08, 3.88, 0.05 }, { 2.74, 4.02, 0 }, { 0, 4.05, 0 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.35)
	cap(K, s, 1)
	flares(K, s, { out = 3.7, band = 0.5, lip = 0.26, layer = "trim", cols = { BLACK, clad[2], GREY } })
	both(function(k)
		roundLamp(K, k * 2.35, 3.06, -8.72, 0.4, -1, LAMP, GREY)
		K:layer("neon")
		hexa(K, { k * 2.95 - 0.2, k * 2.95 + 0.2, 8.5, 8.92, 2.45 }, { k * 2.85 - 0.2, k * 2.85 + 0.2, 8.5, 8.86, 3.7 }, TAIL, { skip = "fb" })
		-- Rails.
		K:layer("trim")
		hexa(K, { k * 2.15 - 0.1, k * 2.15 + 0.1, -1.5, 7.0, 6.16 }, { k * 2.15 - 0.1, k * 2.15 + 0.1, -1.2, 6.7, 6.4 }, DARK, { skip = "b" })
	end)
	K:layer("trim")
	for i = 0, 4 do
		local x = -1.4 + i * 0.7
		hexa(K, { x - 0.16, x + 0.16, -8.74, -8.3, 2.62 }, { x - 0.16, x + 0.16, -8.64, -8.3, 3.46 }, GREY, { skip = "ktb" })
	end
	for _, z in { 0.6, 4.6 } do
		hexa(K, { -2.1, 2.1, z, z + 0.4, 6.2 }, { -2.1, 2.1, z, z + 0.4, 6.34 }, DARK, { skip = "lrb" })
	end
	-- Spare wheel.
	lamp(K, 0, 2.85, 9.2, 1.1, 10, 1, 0.55, GREY, BLACK)
	K:layer("paint")
	lamp(K, 0, 2.85, 9.26, 0.72, 10, 1, 0.1, TOP, nil)
	K:layer("trim_FrontBumper")
	chin(K, 3.3, 2.85, -8.72, -7.6, 1.0, 1.75, 0.12, clad[2])
	chin(K, 2.0, 1.7, -8.95, -8.5, 0.85, 1.25, 0.05, SILVER, SILVER)
	K:layer("trim_RearBumper")
	chin(K, 3.3, 2.85, 8.8, 7.8, 1.05, 1.75, 0.12, clad[2])
	cabin(K, s, {
		base = { -3.9, 0.35, 4.3, 8.15 },
		top = { { 2.42, 5.8, -2.35 }, { 2.5, 5.92, 0.35 }, { 2.5, 5.92, 4.3 }, { 2.36, 5.82, 7.45 } },
		posts = { { 0.2, 0.13, dark = { false, false, false, true } }, { 0.13, 0.13, dark = { false, true, false, true } }, { 0.13, 0.5, dark = { false, true } } },
		back = { 0.25, 0.3, 0.2 },
		crown = 0.24, bevel = 0.42, floor = 1.25, floorX = 1.95,
	})
	dash(K, 2.6, 2.2, 3.75, -3.7, -2.4, -1.48, 3.4)
	seat(K, -1.48, 1.95, -0.05, 1.6, "#b98a5c")
	seat(K, 1.48, 1.95, -0.05, 1.6, "#b98a5c")
	K:layer("trim")
	hexa(K, { -2.2, 2.2, 1.9, 3.5, 1.3 }, { -2.2, 2.2, 1.9, 3.5, 2.05 }, "#b98a5c", { skip = "bk" })
	hexa(K, { -2.2, 2.2, 3.2, 3.7, 1.9 }, { -2.2, 2.2, 3.6, 4.0, 4.1 }, "#b98a5c", { skip = "b" })
	mirror(K, 3.05, 4.1, -2.9, "trim", DARK)
end

-- Pickup: tall square nose, two-door cab, open bed with a roll bar.
function make.HaldenHauler(K)
	K.wheelbase = 12
	K:size(7.2, 19, 6.4)
	K.tints = { "#476148", "#b23a2a", "#d8d2c0", "#2f5f95", "#c9822b", "#33363d", "#6b7f8c" }
	K.wheels = { x = 3.0, r = 1.4, kind = "WheelTruck" }
	K.speckY = 2.4
	local s = {
		wellX = 1.88,
		arches = { { z = -6, y = 1.4, r = 1.66 }, { z = 6, y = 1.4, r = 1.66 } },
		open = { -3.95, 8.85 },
		secs = {
			{ -9.15, { 2.85, 1.25, 0.2 }, { 3.12, 1.8, -0.1 }, { 3.2, 2.45, -0.1 }, { 3.06, 3.5, -0.05 }, { 2.55, 3.64, 0.05 }, { 0, 3.78, 0.05 } },
			{ -8.35, { 3.1, 1.0 }, { 3.24, 1.8 }, { 3.42, 2.6 }, { 3.18, 3.64 }, { 2.62, 3.8 }, { 0, 3.98 } },
			{ -6, { 3.12, 0.96 }, { 3.26, 1.8 }, { 3.46, 2.65 }, { 3.2, 3.76 }, { 2.68, 3.92 }, { 0, 4.1 } },
			{ -4.1, { 3.1, 0.95 }, { 3.22, 1.8 }, { 3.42, 2.7 }, { 3.18, 3.84 }, { 2.85, 3.98 }, { 0, 4.18 } },
			{ 1.8, { 3.08, 0.95 }, { 3.2, 1.8 }, { 3.4, 2.7 }, { 3.18, 3.86 }, { 2.85, 4.0 }, { 0, 4.0 } },
			{ 6, { 3.12, 0.96 }, { 3.26, 1.8 }, { 3.46, 2.7 }, { 3.22, 3.88 }, { 2.85, 4.0 }, { 0, 4.0 } },
			{ 8.7, { 3.08, 1.12 }, { 3.22, 1.8 }, { 3.4, 2.7 }, { 3.18, 3.88 }, { 2.85, 4.0 }, { 0, 4.0 } },
			{ 9.3, { 2.9, 1.3, -0.05 }, { 3.1, 1.85, 0.05 }, { 3.24, 2.7, 0.05 }, { 3.06, 3.82, 0 }, { 2.8, 3.94, 0 }, { 0, 3.94, 0 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.4)
	cap(K, s, 1)
	flares(K, s, { out = 3.62, band = 0.48, lip = 0.24 })
	-- Bed.
	local F, B = sectionAt(s, 2.05)[5], sectionAt(s, 8.85)[5]
	local f, b = V(2.7, 2.4, F.Z), V(2.7, 2.4, B.Z)
	K:layer("trim")
	q2(K, B, F, f, b, DARK)
	q1(K, F, mir(F), mir(f), f, DARK)
	q1(K, mir(B), B, b, mir(b), DARK)
	q1(K, b, f, mir(f), mir(b), GREY)
	both(function(k)
		local x0, x1 = math.min(k * 1.8, k * 2.75), math.max(k * 1.8, k * 2.75)
		hexa(K, { x0, x1, 4.1, 7.9, 2.38 }, { x0, x1, 4.7, 7.3, 3.15 }, DARK, { skip = if k > 0 then "br" else "bl", top = GREY })
		-- Roll bar.
		hexa(K, { k * 2.45 - 0.16, k * 2.45 + 0.16, 2.35, 2.8, 3.95 }, { k * 2.2 - 0.16, k * 2.2 + 0.16, 2.35, 2.8, 6.05 }, DARK, { skip = "b" })
		hexa(K, { k * 2.55 - 0.14, k * 2.55 + 0.14, 5.0, 5.5, 3.95 }, { k * 2.22 - 0.14, k * 2.22 + 0.14, 2.5, 2.8, 6.0 }, DARK, { skip = "b" })
	end)
	hexa(K, { -2.36, 2.36, 2.35, 2.8, 5.98 }, { -2.3, 2.3, 2.35, 2.8, 6.36 }, DARK)
	K:layer("paint")
	local C = sectionAt(s, 1.7)[5]
	q1(K, F, C, mir(C), mir(F), TOP)
	-- Nose and tail.
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 2.5 - 0.42, k * 2.5 + 0.42, -9.2, -8.9, 2.72 }, { k * 2.5 - 0.42, k * 2.5 + 0.38, -9.16, -8.9, 3.28 }, LAMP, { skip = "kb" })
		hexa(K, { k * 2.92 - 0.2, k * 2.92 + 0.2, 9.1, 9.5, 2.35 }, { k * 2.86 - 0.2, k * 2.86 + 0.2, 9.1, 9.44, 3.6 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	for i = 0, 1 do
		hexa(K, { -1.85, 1.85, -9.22, -8.8, 2.74 + i * 0.36 }, { -1.85, 1.85, -9.2, -8.8, 2.88 + i * 0.36 }, SILVER, { skip = "k" })
	end
	hexa(K, { -1.4, 1.4, 9.1, 9.42, 3.2 }, { -1.4, 1.4, 9.1, 9.4, 3.5 }, DARK, { skip = "fb" })
	K:layer("trim_FrontBumper")
	chin(K, 3.25, 2.85, -9.25, -8.2, 0.95, 1.75, 0.1)
	K:layer("trim_RearBumper")
	chin(K, 3.2, 2.85, 9.45, 8.6, 1.0, 1.6, 0.1)
	cabin(K, s, {
		base = { -4.1, 0.2, 1.7 },
		top = { { 2.38, 5.68, -2.6 }, { 2.44, 5.82, 0.2 }, { 2.4, 5.78, 1.45 } },
		posts = { { 0.2, 0.14 }, { 0.14, 0.3 } },
		back = { 0.3, 0.4, 0.3 },
		crown = 0.22, bevel = 0.42, floor = 1.25, floorX = 1.85,
	})
	dash(K, 2.5, 2.2, 3.7, -3.9, -2.6, -1.44, 3.35)
	seat(K, -1.44, 1.92, -0.1, 1.6, "#a08a6c")
	seat(K, 1.44, 1.92, -0.1, 1.6, "#a08a6c")
	mirror(K, 2.98, 4.05, -3.1, "trim", DARK)
end

function make.WheelTruck(K)
	K.radius, K.width = 1.45, 0.9
	K:size(0.9, 2.9, 2.9)
	wheelBody(K, 12, { { 0.4, 1.45, "#23262c" }, { 0.45, 0.9, "#9b9da3" }, { 0.22, 0.8, "#101216" }, tread = "#1a1c21" })
	spokes(K, 6, 0.3, 0.2, 0.2, 0.4, 0.86, 0.2, "#a9abb0")
	local hub = wheelRing(0.36, 6, 0.4)
	for i = 2, 5 do
		t2(K, hub[1], hub[i], hub[i + 1], "#d2d4d8")
	end
	local rim = wheelRing(0.36, 6, 0.25)
	for i = 1, 6 do
		local j = i % 6 + 1
		q2(K, rim[i], rim[j], hub[j], hub[i], "#8b8d92")
	end
end

-- Box truck: short nose, painted cab and wind deflector, framed white box with a slanted colour block.
function make.BoxVan(K)
	K.wheelbase = 13
	K:size(7.5, 22, 9.5)
	K.tints = { "#d8482f", "#2f6fb0", "#e9a321", "#3c8a5a", "#ebebe6", "#5a4a86" }
	K.wheels = { x = 3.15, r = 1.4, kind = "WheelTruck" }
	K.glassClear = 0 -- the driver sits far back, inside the box: dark glass, no interior
	local s = {
		wellX = 2.0,
		arches = { { z = -6.5, y = 1.4, r = 1.64 } },
		open = { -8.05, -3.0 },
		secs = {
			{ -10.6, { 2.8, 1.45, 0.2 }, { 3.15, 2.1, -0.1 }, { 3.25, 2.9, -0.1 }, { 3.1, 3.9, 0 }, { 2.6, 4.1, 0.15 }, { 0, 4.25, 0.15 } },
			{ -9.7, { 3.2, 1.1 }, { 3.36, 2.0 }, { 3.55, 3.0 }, { 3.28, 4.25 }, { 2.72, 4.45 }, { 0, 4.65 } },
			{ -8.2, { 3.22, 1.05 }, { 3.38, 2.0 }, { 3.6, 3.1 }, { 3.34, 4.6 }, { 2.95, 4.82 }, { 0, 5.05 } },
			{ -3.0, { 3.22, 1.05 }, { 3.38, 2.0 }, { 3.6, 3.1 }, { 3.36, 4.7 }, { 3.0, 4.9 }, { 0, 4.9 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.35)
	cap(K, s, 1, { [4] = true, [5] = true })
	flares(K, s, { out = 3.72, band = 0.46, lip = 0.22 })
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 2.45 - 0.5, k * 2.45 + 0.5, -10.7, -10.4, 3.05 }, { k * 2.45 - 0.5, k * 2.45 + 0.45, -10.66, -10.4, 3.72 }, LAMP, { skip = "kb" })
		hexa(K, { k * 3.0 - 0.5, k * 3.0 + 0.5, 10.6, 10.98, 3.16 }, { k * 3.0 - 0.5, k * 3.0 + 0.5, 10.6, 10.98, 3.5 }, TAIL, { skip = "f" })
		hexa(K, { k * 2.0 - 0.3, k * 2.0 + 0.3, -6.3, -6.0, 7.85 }, { k * 2.0 - 0.3, k * 2.0 + 0.3, -6.1, -5.9, 8.05 }, AMBER, { skip = "kb" })
	end)
	K:layer("trim")
	for i = 0, 1 do
		hexa(K, { -1.7, 1.7, -10.7, -10.3, 3.1 + i * 0.32 }, { -1.7, 1.7, -10.68, -10.3, 3.24 + i * 0.32 }, SILVER, { skip = "k" })
	end
	K:layer("trim_FrontBumper")
	chin(K, 3.36, 2.9, -10.7, -9.4, 1.1, 1.95, 0.1)
	cabin(K, s, {
		opaque = true,
		base = { -8.2, -4.5, -2.9 },
		top = { { 2.55, 7.45, -6.7 }, { 2.7, 7.62, -4.5 }, { 2.7, 7.62, -2.9 } },
		posts = { { 0.22, 0.2, 0.15, 0.3 }, { solid = true } },
		front = { 0.15, 0.22, 0.25 },
		back = false,
		crown = 0.25, bevel = 0.5,
	})
	K:layer("paint")
	hexa(K, { -2.3, 2.3, -5.6, -2.7, 7.8 }, { -2.05, 2.05, -3.7, -2.7, 9.2 }, SIDE, { skip = "kb", front = SHOULDER, top = TOP })
	K:layer("trim")
	hexa(K, { 3.2, 3.9, -7.5, -7.25, 5.3 }, { 3.2, 3.9, -7.4, -7.15, 6.7 }, DARK, { both = true })
	-- Box.
	local WHITE, FRAME, ROOF = "#e6e3da", "#a9abb0", "#d3d0c6"
	hexa(K, { -3.6, 3.6, -2.7, 10.75, 3.3 }, { -3.6, 3.6, -2.7, 10.75, 9.32 }, WHITE, { top = ROOF, under = BLACK })
	hexa(K, { 3.36, 3.76, -2.86, 10.9, 9.12 }, { 3.36, 3.66, -2.8, 10.84, 9.5 }, FRAME, { both = true })
	hexa(K, { 3.36, 3.76, -2.86, 10.9, 3.1 }, { 3.36, 3.76, -2.86, 10.9, 3.52 }, FRAME, { both = true })
	for _, z in { -2.86, 10.5 } do
		hexa(K, { 3.36, 3.74, z, z + 0.38, 3.5 }, { 3.36, 3.74, z, z + 0.38, 9.14 }, FRAME, { both = true, skip = "tb" })
	end
	hexa(K, { -3.4, 3.4, -2.84, -2.4, 9.12 }, { -3.4, 3.4, -2.8, -2.4, 9.48 }, FRAME, { skip = "kblr" })
	hexa(K, { -3.4, 3.4, 10.4, 10.88, 9.0 }, { -3.4, 3.4, 10.4, 10.84, 9.48 }, FRAME, { skip = "flr" })
	-- Roll-up door.
	hexa(K, { -2.95, 2.95, 10.6, 10.84, 3.6 }, { -2.95, 2.95, 10.6, 10.84, 8.9 }, "#c9ccd1", { skip = "f" })
	for i = 1, 4 do
		local y = 3.6 + i * 1.02
		hexa(K, { -2.95, 2.95, 10.8, 10.92, y }, { -2.95, 2.95, 10.8, 10.92, y + 0.12 }, FRAME, { skip = "flr" })
	end
	hexa(K, { -0.5, 0.5, 10.8, 11.0, 4.0 }, { -0.5, 0.5, 10.8, 11.0, 4.2 }, DARK, { skip = "f" })
	-- Frame, tank, step and mud flaps below.
	hexa(K, { -1.75, 1.75, -3.0, 10.5, 1.5 }, { -1.75, 1.75, -3.0, 10.5, 3.2 }, BLACK, { skip = "t" })
	hexa(K, { 2.2, 3.55, -1.6, 2.6, 1.2 }, { 2.2, 3.55, -1.6, 2.6, 2.75 }, GREY, { both = true, skip = "l" })
	hexa(K, { 2.5, 3.7, 8.35, 8.5, 0.75 }, { 2.5, 3.7, 8.35, 8.5, 3.2 }, BLACK, { both = true, skip = "t" })
	K:layer("trim_RearBumper")
	chin(K, 3.4, 3.2, 10.95, 9.9, 1.55, 2.1, 0.04)
	-- Colour block and name.
	K:layer("paint")
	q2(K, V(3.67, 3.56, 0.9), V(3.67, 3.56, -2.44), V(3.67, 9.08, -2.44), V(3.67, 9.08, 3.3), SIDE)
	both(function(k)
		K:sign("VERANO FREIGHT", k * 3.55, 6.4, 6.7, 6.2, 2.6, if k > 0 then "r" else "l", { ink = "#27364f" })
	end)
end

-- Armoured police truck: one slab-sided wedge, slit windows, heavy bumper. The flashing lights come from Graybox.
function make.SWATVan(K)
	K.wheelbase = 13
	K:size(7.5, 22, 9.5)
	K.tints = { "#323a4e", "#23272f", "#4a5440", "#5b6270" }
	K.wheels = { x = 3.15, r = 1.4, kind = "WheelTruck" }
	K.glassClear = 0
	K.lightbar = true
	local s = {
		wellX = 2.0,
		arches = { { z = -6.5, y = 1.4, r = 1.66 }, { z = 6.5, y = 1.4, r = 1.66 } },
		open = { -7.25, 10.6 },
		special = function(j)
			return if j == 1 then "#1a1c21" else nil
		end,
		secs = {
			{ -10.5, { 2.8, 1.6, 0.3 }, { 3.15, 2.2, -0.05 }, { 3.25, 3.1, -0.05 }, { 3.1, 4.45, 0.1 }, { 2.5, 4.75, 0.3 }, { 0, 4.8, 0.3 } },
			{ -9.7, { 3.2, 1.2 }, { 3.42, 2.1 }, { 3.62, 3.2 }, { 3.36, 4.8 }, { 2.75, 5.08 }, { 0, 5.14 } },
			{ -7.4, { 3.22, 1.1 }, { 3.44, 2.1 }, { 3.68, 3.25 }, { 3.44, 5.0 }, { 3.1, 5.25 }, { 0, 5.4 } },
			{ 10.2, { 3.22, 1.1 }, { 3.44, 2.1 }, { 3.68, 3.25 }, { 3.44, 5.0 }, { 3.15, 5.25 }, { 0, 5.3 } },
			{ 10.75, { 3.0, 1.3, -0.05 }, { 3.24, 2.1, 0.05 }, { 3.42, 3.25, 0.05 }, { 3.24, 4.95, 0 }, { 3.0, 5.2, 0 }, { 0, 5.2, 0 } },
		},
	}
	shell(K, s)
	local nose = cap(K, s, -1, { [3] = true })
	recess(K, nose[3], nose[4], -1, 0.35)
	cap(K, s, 1)
	flares(K, s, { out = 3.75, band = 0.5, lip = 0.28, layer = "trim", cols = { BLACK, "#1f2126", GREY } })
	K.pane = "#2c4566"
	local base, top = cabin(K, s, {
		opaque = true,
		base = { -7.4, -3.7, 10.7 },
		top = { { 2.3, 8.5, -6.0 }, { 2.5, 8.95, -4.0 }, { 2.35, 8.85, 9.7 } },
		posts = { { 0.5, 0.45, 0.45, 1.3 }, { solid = true } },
		front = { 0.35, 0.45, 0.9 },
		back = { 1.3, 0.85, 1.0 },
		frontDark = {},
		crown = 0.28, bevel = 0.65,
	})
	for i = 0, 2 do
		local u = 0.12 + i * 0.27
		wallPlate(K, base, top, 2, u, u + 0.17, 0.36, 0.76, 0.07, "#101114")
		wallPlate(K, base, top, 2, u + 0.02, u + 0.15, 0.46, 0.66, 0.13, K.pane, "glass")
	end
	K:layer("paint")
	hexa(K, { -0.2, 0.2, -7.6, -7.2, 5.3 }, { -0.2, 0.2, -6.12, -5.7, 8.5 }, TOP, { skip = "kbt" })
	hexa(K, { -0.2, 0.2, 10.5, 10.86, 5.2 }, { -0.2, 0.2, 9.5, 9.86, 8.8 }, SHOULDER, { skip = "fbt" })
	hexa(K, { -1.1, 1.1, 4.2, 6.6, 9.1 }, { -0.95, 0.95, 4.35, 6.45, 9.5 }, SHOULDER, { skip = "b", top = TOP })
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 2.5 - 0.42, k * 2.5 + 0.42, -10.6, -10.3, 3.3 }, { k * 2.5 - 0.42, k * 2.5 + 0.36, -10.5, -10.2, 3.85 }, LAMP, { skip = "kb" })
		hexa(K, { k * 2.95 - 0.22, k * 2.95 + 0.22, 10.6, 10.94, 3.3 }, { k * 2.9 - 0.22, k * 2.9 + 0.22, 10.6, 10.88, 4.7 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	-- Light base, side steps, mirrors, rear door seam and handles.
	hexa(K, { -2.45, 2.45, -0.2, 1.08, 9.16 }, { -2.45, 2.45, -0.1, 0.98, 9.5 }, DARK, { skip = "b" })
	hexa(K, { -0.1, 0.1, 0.06, 0.82, 9.48 }, { -0.1, 0.1, 0.1, 0.78, 9.84 }, SILVER, { skip = "b" })
	hexa(K, { 3.1, 3.8, -4.4, 4.4, 0.95 }, { 3.1, 3.8, -4.4, 4.4, 1.25 }, "#1f2126", { both = true, skip = "l", top = GREY })
	hexa(K, { 2.8, 3.85, -6.7, -6.45, 5.7 }, { 2.8, 3.85, -6.6, -6.35, 6.8 }, DARK, { both = true })
	hexa(K, { -0.07, 0.07, 10.7, 10.88, 1.8 }, { -0.07, 0.07, 10.6, 10.86, 5.15 }, BLACK, { skip = "fbt" })
	both(function(k)
		hexa(K, { k * 0.45 - 0.09, k * 0.45 + 0.09, 10.7, 10.98, 3.3 }, { k * 0.45 - 0.09, k * 0.45 + 0.09, 10.7, 10.98, 4.3 }, SILVER, { skip = "f" })
	end)
	K:layer("trim_FrontBumper")
	chin(K, 3.45, 2.95, -10.7, -9.4, 1.0, 2.0, 0.1)
	both(function(k)
		hexa(K, { k * 1.3 - 0.17, k * 1.3 + 0.17, -11.0, -10.6, 1.4 }, { k * 1.3 - 0.17, k * 1.3 + 0.17, -11.0, -10.6, 3.9 }, DARK, { skip = "b" })
	end)
	hexa(K, { -2.3, 2.3, -11.15, -10.8, 2.35 }, { -2.3, 2.3, -11.15, -10.8, 2.75 }, GREY)
	hexa(K, { -1.9, 1.9, -11.1, -10.8, 3.55 }, { -1.9, 1.9, -11.1, -10.8, 3.85 }, GREY)
	K:layer("trim_RearBumper")
	chin(K, 3.4, 3.0, 10.95, 9.9, 1.0, 1.65, 0.05)
	words(K, s, "POLICE", 3, 1.4, 7.4, 1.5, { ink = "#f2f3f5" })
end

-- City bus: painted waist, black window band, white roof with cooler pods, two double doors on the kerb side.
function make.VeranoTransitBus(K)
	K.wheelbase = 24
	K:size(8.5, 40, 10)
	K.tints = { "#e6aa28", "#2f7fb8", "#3f9a6a", "#d0522f" }
	K.wheels = { x = 3.55, r = 1.7, kind = "WheelTruck" }
	K.speckY = 2.4
	local s = {
		wellX = 2.35,
		arches = { { z = -12, y = 1.7, r = 1.96 }, { z = 12, y = 1.7, r = 1.96 } },
		open = { -19.5, 19.4 },
		special = function(j)
			return if j == 1 then "#26272b" else nil
		end,
		secs = {
			{ -19.65, { 3.6, 1.0, 0.15 }, { 3.85, 1.7, -0.1 }, { 3.95, 3.0, -0.15 }, { 3.85, 4.35, 0 }, { 3.7, 4.5, 0.12 }, { 0, 4.5, 0.12 } },
			{ -18.7, { 4.0, 0.85 }, { 4.12, 1.7 }, { 4.22, 3.0 }, { 4.16, 4.55 }, { 4.05, 4.7 }, { 0, 4.7 } },
			{ 18.8, { 4.0, 0.85 }, { 4.12, 1.7 }, { 4.22, 3.0 }, { 4.16, 4.55 }, { 4.05, 4.7 }, { 0, 4.7 } },
			{ 19.65, { 3.65, 1.0, -0.1 }, { 3.9, 1.7, 0.1 }, { 4.0, 3.0, 0.1 }, { 3.9, 4.5, 0 }, { 3.78, 4.62, 0 }, { 0, 4.62, 0 } },
		},
	}
	shell(K, s)
	cap(K, s, -1)
	cap(K, s, 1)
	flares(K, s, { out = 4.26, band = 0.3, lip = 0.12, layer = "trim", cols = { BLACK, "#26272b", GREY } })
	local posts = {}
	for i = 1, 8 do
		posts[i] = { if i == 1 then 0.3 else 0.13, if i == 8 then 0.5 else 0.13 }
	end
	cabin(K, s, {
		base = { -19.5, -15.6, -10.4, -5.2, 0, 5.2, 10.4, 15.6, 19.5 },
		top = {
			{ 3.65, 8.6, -19.15 }, { 3.9, 8.6, -15.6 }, { 3.9, 8.6, -10.4 }, { 3.9, 8.6, -5.2 }, { 3.9, 8.6, 0 },
			{ 3.9, 8.6, 5.2 }, { 3.9, 8.6, 10.4 }, { 3.9, 8.6, 15.6 }, { 3.72, 8.6, 19.35 },
		},
		posts = posts, postLayer = "trim", postCol = DARK,
		sill = 0.1, head = 0.35,
		front = { 0.12, 0.25, 1.25 }, frontDark = { true, true, true, true },
		back = { 0.7, 0.9, 1.0 },
		roofLayer = "trim", roofCol = "#e9e7e0", bevelCol = "#dcd9d0",
		crown = 0.8, bevel = 0.8, floor = 3.5, floorX = 3.6,
	})
	K:layer("trim")
	for _, z in { -9.5, 5.5 } do
		hexa(K, { -2.1, 2.1, z, z + 5.5, 9.3 }, { -1.8, 1.8, z + 0.4, z + 5.1, 10 }, "#c9c7bf", { skip = "b", top = "#e9e7e0" })
	end
	-- Seats.
	for _, z in { -8.6, -5.4, -2.2, 4.4, 7.6, 10.8, 14, 17.2 } do
		hexa(K, { 1.1, 3.5, z - 1.4, z, 3.6 }, { 1.1, 3.5, z - 1.4, z, 4.35 }, "#3f6fa3", { both = true, skip = "bkr" })
		hexa(K, { 1.1, 3.5, z - 0.1, z + 0.25, 4.2 }, { 1.2, 3.5, z + 0.15, z + 0.45, 6.2 }, "#4a7db5", { both = true, skip = "br" })
	end
	seat(K, -1.8, 4.7, -16.4, 1.7, "#3a3c42")
	dash(K, 3.4, 3.6, 4.6, -19.2, -18.0, -1.8, 4.9)
	-- Doors on the right-hand side.
	for _, z in { -18.3, -2.0 } do
		local z1 = z + 3.7
		plate(K, s, 1, z, z1, { 0.1, 1, 0.1, 1 }, BLACK, "trim", 0.05, true)
		plate(K, s, 2, z, z1, { 0, 1, 0, 1 }, BLACK, "trim", 0.05, true)
		plate(K, s, 3, z, z1, { 0, 1, 0, 1 }, BLACK, "trim", 0.05, true)
		for i = 0, 1 do
			local a = z + 0.2 + i * 1.7
			plate(K, s, 2, a, a + 1.6, { 0.05, 1, 0.05, 1 }, "#2b3f63", "trim", 0.1, true)
			plate(K, s, 3, a, a + 1.6, { 0, 1, 0, 1 }, "#2b3f63", "trim", 0.1, true)
		end
	end
	-- Lamps, bumpers, words.
	K:layer("neon")
	both(function(k)
		hexa(K, { k * 3.0 - 0.6, k * 3.0 + 0.6, -19.95, -19.4, 2.1 }, { k * 3.0 - 0.6, k * 3.0 + 0.55, -19.95, -19.4, 2.7 }, LAMP, { skip = "kb" })
		hexa(K, { k * 3.3 - 0.35, k * 3.3 + 0.35, 19.4, 19.9, 2.2 }, { k * 3.3 - 0.35, k * 3.3 + 0.35, 19.4, 19.86, 4.0 }, TAIL, { skip = "fb" })
	end)
	K:layer("trim")
	hexa(K, { -2.0, 2.0, 19.4, 19.88, 2.0 }, { -2.0, 2.0, 19.4, 19.82, 3.8 }, "#26272b", { skip = "fb" })
	K:layer("trim_FrontBumper")
	chin(K, 4.12, 3.75, -19.78, -18.6, 0.8, 1.6, 0.06)
	K:layer("trim_RearBumper")
	chin(K, 4.12, 3.75, 19.8, 18.6, 0.8, 1.6, 0.06)
	K:sign("12  MARINA", 0, 8.02, -19.18, 5.6, 0.95, "f", { ink = "#ffb52e", glow = true })
	words(K, s, "VERANO TRANSIT", 3, 5.8, 8.6, 1.15, { ink = "#26272b" })
	mirror(K, 3.9, 6.6, -19.4, "trim", DARK)
end

-- Sport motorbike. No wheels: VehicleFxController draws one at each end.
function make.KaitoRush(K)
	K.wheelbase = 5.6
	K:size(3.6, 8.4, 4.2)
	K.tints = { "#2c9a6c", "#d8362b", "#2b6fce", "#f0b81f", "#e8e8e4", "#2a2d34" }
	K.wheels = { x = 0, r = 1.15, kind = "WheelBike" }
	K.speckY, K.speckL = 2.95, 2.85
	local cols = { LOW, SIDE, SHOULDER }
	local function skin(secs)
		local o = { arches = {}, under = false, secs = secs, cols = cols }
		shell(K, o)
		return o
	end
	-- Fairing, belly pan, tank, tail.
	local fairing = skin({
		{ -3.35, { 0.1, 2.5 }, { 0.26, 2.68 }, { 0.16, 2.95 }, { 0, 3.0 } },
		{ -2.4, { 0.4, 2.42 }, { 0.72, 2.75 }, { 0.5, 3.3 }, { 0, 3.42 } },
		{ -1.45, { 0.55, 1.55 }, { 0.84, 2.55 }, { 0.6, 3.38 }, { 0, 3.5 } },
		{ -0.7, { 0.5, 1.3 }, { 0.7, 2.2 }, { 0.62, 2.9 }, { 0, 3.0 } },
	})
	cap(K, fairing, -1, nil, cols)
	cap(K, fairing, 1, nil, cols)
	local belly = skin({
		{ -1.45, { 0.2, 1.0 }, { 0.42, 1.25 }, { 0.5, 1.6 }, { 0, 1.62 } },
		{ -0.4, { 0.3, 0.6 }, { 0.58, 0.95 }, { 0.62, 1.5 }, { 0, 1.52 } },
		{ 1.35, { 0.16, 0.8 }, { 0.34, 0.95 }, { 0.36, 1.2 }, { 0, 1.22 } },
	})
	cap(K, belly, -1, nil, cols)
	cap(K, belly, 1, nil, cols)
	local tank = skin({
		{ -0.95, { 0.4, 2.5 }, { 0.62, 2.9 }, { 0.42, 3.34 }, { 0, 3.44 } },
		{ -0.1, { 0.42, 2.35 }, { 0.7, 2.85 }, { 0.46, 3.32 }, { 0, 3.44 } },
		{ 0.7, { 0.3, 2.3 }, { 0.4, 2.45 }, { 0.3, 2.6 }, { 0, 2.64 } },
	})
	cap(K, tank, 1, nil, cols)
	local tail = skin({
		{ 1.7, { 0.3, 2.2 }, { 0.5, 2.45 }, { 0.36, 2.78 }, { 0, 2.84 } },
		{ 2.7, { 0.22, 2.6 }, { 0.4, 2.84 }, { 0.28, 3.1 }, { 0, 3.16 } },
		{ 3.6, { 0.06, 3.0 }, { 0.18, 3.08 }, { 0.1, 3.22 }, { 0, 3.24 } },
	})
	cap(K, tail, -1, nil, cols)
	cap(K, tail, 1, nil, cols)
	-- Front mudguard: three plates over the wheel.
	K:layer("paint")
	local function arc(deg, r, x)
		local a = math.rad(deg)
		return V(x, 1.15 + math.sin(a) * r, -2.8 - math.cos(a) * r)
	end
	for i = 0, 2 do
		local d0, d1 = 40 + i * 32, 72 + i * 32
		q1(K, arc(d1, 1.32, 0.3), arc(d0, 1.32, 0.3), arc(d0, 1.32, -0.3), arc(d1, 1.32, -0.3), TOP)
		q2(K, arc(d1, 1.08, 0.42), arc(d0, 1.08, 0.42), arc(d0, 1.32, 0.3), arc(d1, 1.32, 0.3), SIDE)
	end
	-- Lamps.
	plate(K, fairing, 2, -3.22, -2.55, { 0.05, 0.75, 0.3, 0.7 }, BLACK, "trim", 0.03)
	plate(K, fairing, 2, -3.12, -2.65, { 0.18, 0.62, 0.38, 0.62 }, LAMP, "neon", 0.06)
	K:layer("neon")
	hexa(K, { -0.16, 0.16, 3.5, 3.68, 3.02 }, { -0.12, 0.12, 3.5, 3.66, 3.2 }, TAIL, { skip = "f" })
	-- Engine, seat, fork, swingarm, bars, pipe.
	K:layer("trim")
	hexa(K, { -0.5, 0.5, -0.9, 1.1, 1.2 }, { -0.44, 0.44, -0.75, 1.0, 2.45 }, GREY, { skip = "tb" })
	hexa(K, { -0.58, 0.58, -0.35, 0.65, 1.35 }, { -0.58, 0.58, -0.25, 0.55, 2.05 }, "#55585f", { skip = "tb" })
	hexa(K, { -0.3, 0.3, 0.6, 1.9, 1.9 }, { -0.42, 0.42, 0.55, 1.95, 2.3 }, DARK, { skip = "b" })
	hexa(K, { -0.42, 0.42, 0.6, 1.85, 2.3 }, { -0.36, 0.36, 0.7, 1.75, 2.52 }, BLACK, { skip = "b" })
	hexa(K, { 0.46, 0.62, -2.95, -2.65, 1.0 }, { 0.46, 0.62, -1.95, -1.65, 3.0 }, SILVER, { both = true })
	hexa(K, { 0.42, 0.6, 0.7, 2.95, 1.3, 1.0 }, { 0.42, 0.6, 0.7, 2.95, 1.75, 1.3 }, "#7b7e86", { both = true })
	hexa(K, { -0.12, 0.12, 1.6, 2.4, 1.9, 2.4 }, { -0.12, 0.12, 1.6, 2.4, 2.3, 2.7 }, DARK)
	hexa(K, { 0.5, 1.5, -1.45, -1.25, 3.26 }, { 0.5, 1.5, -1.35, -1.15, 3.44 }, BLACK, { both = true })
	hexa(K, { 0.62, 0.7, -1.9, -1.78, 3.3 }, { 1.0, 1.08, -1.8, -1.68, 3.75 }, DARK, { both = true })
	hexa(K, { 0.85, 1.4, -1.86, -1.74, 3.68 }, { 0.9, 1.4, -1.8, -1.66, 3.98 }, DARK, { both = true })
	hexa(K, { 0.62, 1.0, 1.1, 3.1, 1.2, 1.55 }, { 0.62, 1.0, 1.05, 3.2, 1.55, 2.0 }, SILVER, { back = BLACK })
	-- Screen.
	K:layer("glass")
	local a, b, c, d = V(0.42, 3.32, -2.3), V(0, 3.4, -2.55), V(0, 4.15, -1.62), V(0.3, 4.0, -1.45)
	q2(K, a, b, c, d, NAVY)
	q2(K, d, c, b, a, NAVY)
end

function make.WheelBike(K)
	K.radius, K.width = 1.15, 0.6
	K:size(0.6, 2.3, 2.3)
	wheelBody(K, 12, { { 0.13, 1.15, "#23262c" }, { 0.3, 0.88, SILVER }, { 0.16, 0.8, "#101216" }, tread = "#1a1c21" })
	spokes(K, 3, 0.26, 0.1, 0.16, 0.26, 0.84, 0.16, SILVER, 0.18)
	local hub = wheelRing(0.28, 6, 0.3)
	for i = 2, 5 do
		t2(K, hub[1], hub[i], hub[i + 1], "#8e959f")
	end
end

--@@CARS

-- Drawing on the bodywork ----------------------------------------------------------------------------------------------
-- decal: a convex polygon in body coordinates { {z, u}, ... } that follows the shell exactly. z = along the car, u = up the
-- side: 0 sill, 1 lower side, 2 shoulder line, 3 top of the wing, 4 edge of the bonnet, 5 centre line.

local function surf(o, z, u)
	local pts = sectionAt(o, z)
	local j = math.clamp(math.floor(u), 0, #pts - 2)
	return pts[j + 1]:Lerp(pts[j + 2], u - j)
end

local function surfN(o, z, u)
	local first, last = o.secs[1][1], o.secs[#o.secs][1]
	local dz = surf(o, math.min(z + 0.02, last), u) - surf(o, math.max(z - 0.02, first), u)
	local du = surf(o, z, math.min(u + 0.02, 5)) - surf(o, z, math.max(u - 0.02, 0))
	local n = du:Cross(dz)
	return if n.Magnitude > 1e-7 then n.Unit else Vector3.xAxis
end

local function cut(poly, axis, at, sign)
	local out = {}
	for i, a in poly do
		local b = poly[i % #poly + 1]
		local da, db = (a[axis] - at) * sign, (b[axis] - at) * sign
		if da >= 0 then
			table.insert(out, a)
		end
		if (da > 0 and db < 0) or (da < 0 and db > 0) then
			local t = da / (da - db)
			table.insert(out, { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t })
		end
	end
	return out
end

local function emit(K, pts, normal, col, both)
	for i = 2, #pts - 1 do
		local a, b, c = pts[1], pts[i], pts[i + 1]
		if (b - a):Cross(c - a):Dot(normal) < 0 then
			b, c = c, b
		end
		if both then
			t2(K, a, b, c, col)
		else
			t1(K, a, b, c, col)
		end
	end
end

local function decal(K, o, poly, col, layer, off, oneSide)
	K:layer(layer or "trim")
	for i = 1, #o.secs - 1 do
		local strip = cut(cut(poly, 1, o.secs[i][1], 1), 1, o.secs[i + 1][1], -1)
		if #strip < 3 then
			continue
		end
		for j = 0, 4 do
			local cell = cut(cut(strip, 2, j, 1), 2, j + 1, -1)
			if #cell < 3 then
				continue
			end
			local pts, cz, cu = {}, 0, 0
			for k, p in cell do
				pts[k] = surf(o, p[1], p[2]) + surfN(o, p[1], p[2]) * (off or 0.05)
				cz += p[1] / #cell
				cu += p[2] / #cell
			end
			emit(K, pts, surfN(o, cz, cu), col, not oneSide)
		end
	end
end

-- A line of the given width along { {z, u}, ... }.
local function stroke(K, o, path, w, col, layer, off, oneSide)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local mz, mu = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local su = math.max(0.15, (surf(o, mz, math.min(5, mu + 0.05)) - surf(o, mz, math.max(0, mu - 0.05))).Magnitude / 0.1)
		local dz, du = b[1] - a[1], (b[2] - a[2]) * su
		local l = math.max(1e-4, math.sqrt(dz * dz + du * du))
		local nz, nu = -du / l * w / 2, dz / l * w / 2 / su
		decal(K, o, { { a[1] - nz, a[2] - nu }, { b[1] - nz, b[2] - nu }, { b[1] + nz, b[2] + nu }, { a[1] + nz, a[2] + nu } }, col, layer, off, oneSide)
	end
end

-- The same on the flat nose (dir -1) or tail (dir 1): { {x, y}, ... }. both = mirrored too.
local function face(K, o, dir, poly, col, layer, off, both)
	K:layer(layer or "trim")
	local pts = sectionAt(o, if dir < 0 then o.secs[1][1] else o.secs[#o.secs][1])
	local top = pts[1].Y
	for j = 1, #pts - 1 do
		local a, b = pts[j], pts[j + 1]
		if b.Y <= top + 1e-4 then
			continue
		end
		local lo = if j == 1 then -99 else top
		local cell = cut(cut(poly, 2, lo, 1), 2, b.Y, -1)
		top = b.Y
		if #cell < 3 then
			continue
		end
		local out = {}
		for k, p in cell do
			out[k] = V(p[1], p[2], a.Z + (b.Z - a.Z) * math.clamp((p[2] - a.Y) / math.max(1e-4, b.Y - a.Y), 0, 1) + dir * (off or 0.05))
		end
		emit(K, out, V(0, 0, dir), col, both)
	end
end

local function rect(x0, x1, y0, y1)
	return { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } }
end

local function faceLine(K, o, dir, path, w, col, layer, off, both)
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local l = math.max(1e-4, math.sqrt(dx * dx + dy * dy))
		local nx, ny = -dy / l * w / 2, dx / l * w / 2
		face(K, o, dir, { { a[1] - nx, a[2] - ny }, { b[1] - nx, b[2] - ny }, { b[1] + nx, b[2] + ny }, { a[1] + nx, a[2] + ny } }, col, layer, off, both)
	end
end

local function disc(x, y, r, n, sy)
	local out = {}
	for i = 1, n do
		local a = (i - 0.5) / n * math.pi * 2
		out[i] = { x + math.sin(a) * r, y + math.cos(a) * r * (sy or 1) }
	end
	return out
end

-- A round patch of radius r on the bodywork.
local function orb(K, o, z, u, r, col, layer, off, squash)
	local su = math.max(0.15, (surf(o, z, math.min(5, u + 0.05)) - surf(o, z, math.max(0, u - 0.05))).Magnitude / 0.1)
	local sz = math.max(0.3, (surf(o, z + 0.05, u) - surf(o, z - 0.05, u)).Magnitude / 0.1)
	local out = {}
	for i = 1, 12 do
		local a = (i - 0.5) / 12 * math.pi * 2
		out[i] = { z + math.sin(a) * r / sz, u + math.cos(a) * r * (squash or 1) / su }
	end
	decal(K, o, out, col, layer, off)
end

-- w = half-width, y = height of the blade, z = its middle, c = chord. plates = end plates, legs = x of the struts.
local function wing(K, w, y, z, c, o)
	o = o or {}
	K:layer(o.layer or "paint")
	local top = if o.layer then (o.col or DARK) else TOP
	hexa(K, { -w, w, z - c / 2, z + c / 2, y, y + 0.12 }, { -w, w, z - c / 2 + 0.05, z + c / 2 + 0.05, y + 0.12, y + 0.26 }, o.col or SIDE, { top = o.topCol or top, under = o.col or LOW })
	K:layer(o.legLayer or "trim")
	for _, x in o.legs or {} do
		hexa(K, { x - 0.08, x + 0.08, z - c / 2 + (o.lean or -0.3), z + c / 2 - 0.3 + (o.lean or -0.3), o.foot }, { x - 0.08, x + 0.08, z - c / 2 + 0.15, z + c / 2 - 0.15, y + 0.05 }, o.legCol or DARK, { both = true, skip = "tb" })
	end
	if o.plates then
		hexa(K, { w - 0.02, w + 0.1, z - c / 2 - 0.1, z + c / 2 + 0.15, y - o.plates }, { w - 0.02, w + 0.1, z - c / 2 - 0.05, z + c / 2 + 0.2, y + 0.4 }, o.legCol or DARK, { both = true })
	end
end

local function pipes(K, list, y, z, r, col)
	K:layer("trim")
	for _, x in list do
		both(function(k)
			if x > 0 or k > 0 then
				lamp(K, k * x, y, z, r, 8, 1, 0.5, BLACK, col or SILVER)
				lamp(K, k * x, y, z - 0.02, r + 0.05, 8, 1, 0.4, col or SILVER, nil)
			end
		end)
	end
end

local function fins(K, list, y0, y1, z0, z1, col)
	K:layer("trim")
	for _, x in list do
		hexa(K, { x - 0.05, x + 0.05, z0, z1, y0 }, { x - 0.05, x + 0.05, z0, z1 - 0.15, y1 }, col or DARK, { both = x > 0 })
	end
end

-- A whole car from its table. body rows: { z, half-width, sill, y shoulder, y wing top, y bonnet edge, y centre, x bonnet edge }.
local function car(K, d)
	local W, r, wb = d.W, d.r, d.wb
	K.wheelbase = wb
	K:size(W, d.L, d.H)
	K.tints = d.tints
	K.wheels = { x = W / 2 - 0.55, r = r, kind = d.wheel }
	K.speckY = d.speckY
	local s = { wellX = d.wellX or W / 2 - 1.65, arches = {}, secs = {}, open = d.open, special = d.special }
	for i = -1, 1, 2 do
		table.insert(s.arches, { z = i * wb / 2, y = r, r = r + (d.arch or 0.16) })
	end
	for i, b in d.body do
		local z, w, sill, ys, yf, yh, yc, hx = table.unpack(b)
		local dz = b[9] or (if i == 1 then d.noseLean or { 0.14, -0.04, -0.08, 0.06, 0.16, 0.16 } elseif i == #d.body then d.tailLean or { -0.12, 0.05, 0.08, -0.04, -0.12, -0.12 } else {})
		s.secs[i] = {
			z,
			{ w - (d.tuck or 0.3), sill, dz[1] },
			{ w - (d.lean or 0.12), sill + (ys - sill) * 0.45, dz[2] },
			{ w, ys, dz[3] },
			{ w - (b.top or d.top or 0.28), yf, dz[4] },
			{ hx, yh, dz[5] },
			{ 0, yc, dz[6] },
		}
	end
	shell(K, s)
	cap(K, s, -1)
	cap(K, s, 1)
	flares(K, s, d.flare or { out = W / 2, band = 0.34, lip = 0.13 })
	-- Shut lines, handles, sills.
	for _, door in d.doors or {} do
		local z0, z1, u0 = door[1], door[2], door[3] or 0.55
		stroke(K, s, { { z0 + (door.rake or 0), 3.9 }, { z0, 2 }, { z0, u0 } }, 0.055, d.line or "#202126", "trim", 0.03)
		stroke(K, s, { { z1 + (door.rake2 or 0), 3.9 }, { z1, 2 }, { z1, u0 } }, 0.055, d.line or "#202126", "trim", 0.03)
		stroke(K, s, { { z0, u0 }, { z1, u0 } }, 0.055, d.line or "#202126", "trim", 0.03)
		if door.handle ~= false then
			decal(K, s, { { z1 - 0.95, 2.62 }, { z1 - 0.3, 2.62 }, { z1 - 0.3, 2.82 }, { z1 - 0.95, 2.82 } }, door.handle or "#2a2b30", "trim", 0.07)
		end
	end
	if d.skirt then
		decal(K, s, { { -wb / 2 + r + 0.35, 0 }, { wb / 2 - r - 0.35, 0 }, { wb / 2 - r - 0.35, d.skirtU or 0.6 }, { -wb / 2 + r + 0.35, d.skirtU or 0.6 } }, d.skirt, "trim", 0.04)
	end
	-- Cabin and seats.
	local c = d.cab
	c.crown, c.bevel, c.floor, c.floorX = c.crown or 0.17, c.bevel or 0.34, c.floor or 0.55, c.floorX or W / 2 - 1.7
	local base, top = cabin(K, s, c)
	if not c.opaque then
		local sx, zs, col = W * 0.2, d.seatZ or 0, d.seat or "#3a3b41"
		local fz = base[1].Z
		dash(K, base[1].X - 0.35, 1.3, base[1].Y - 0.2, fz + 0.3, math.min(fz + 1.5, zs - 1.75), -sx, base[1].Y - 0.45)
		seat(K, -sx, d.seatY or 0.85, zs, 1.4, col, d.seatH or 2.0)
		seat(K, sx, d.seatY or 0.85, zs, 1.4, col, d.seatH or 2.0)
		for _, bz in d.bench or {} do
			K:layer("trim")
			local bw = W * 0.29
			hexa(K, { -bw, bw, bz - 1.5, bz, 0.7 }, { -bw, bw, bz - 1.5, bz, 1.45 }, col, { skip = "bk" })
			hexa(K, { -bw, bw, bz - 0.1, bz + 0.3, 1.3 }, { -bw, bw, bz + 0.3, bz + 0.7, base[1].Y + 0.25 }, col, { skip = "b" })
		end
	end
	if d.mirror ~= false then
		local m = d.mirror or {}
		local p = surf(s, m.z or base[1].Z + 1.05, 3.5)
		local up = math.min(m.up or 0.16, 0.2)
		K:layer("trim")
		hexa(K, { p.X - 0.3, p.X + 0.3, p.Z - 0.08, p.Z + 0.1, p.Y - 0.12 }, { p.X - 0.1, p.X + 0.34, p.Z - 0.06, p.Z + 0.1, p.Y + up + 0.06 }, DARK, { both = true, skip = "b" })
		mirror(K, p.X + (m.out or 0.12), p.Y + up, p.Z, m.layer, m.col)
	end
	-- Loose bumper pieces.
	local n, t = d.chin, d.tail
	if n then
		K:layer("trim_FrontBumper")
		chin(K, n[1], n[2], n[3], n[4], n[5], n[6], n.lean or 0.08, n.col or DARK, n.top or GREY)
	end
	if t then
		K:layer("trim_RearBumper")
		chin(K, t[1], t[2], t[3], t[4], t[5], t[6], t.lean or 0.1, t.col or DARK, t.top or GREY)
	end
	local P = d.plate or {}
	local PLATE = "#e9e6da"
	if P.front then
		face(K, s, -1, rect(-0.75, 0.75, P.front, P.front + 0.38), PLATE, "trim", 0.1)
	end
	if P.rear then
		face(K, s, 1, rect(-0.75, 0.75, P.rear, P.rear + 0.38), PLATE, "trim", 0.1)
	end
	return s, base, top
end

-- More wheels ---------------------------------------------------------------------------------------------------------

local function wheel(K, n, rim, dish, deep)
	K.radius, K.width = 1.25, 0.9
	K:size(0.9, 2.5, 2.5)
	wheelBody(K, n, { { 0.36, 1.25, "#202227" }, { 0.45, 1.0, rim }, { deep or 0.24, 0.92, dish or "#101114" }, tread = "#17181c" })
end
local function hub(K, r, x, col)
	local h = wheelRing(r, 8, x)
	K:layer("trim")
	for i = 2, 7 do
		t2(K, h[1], h[i], h[i + 1], col)
	end
end

-- Five twin spokes: supercars.
function make.WheelY(K)
	wheel(K, 16, "#8d929a")
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		for _, da in { -0.2, 0.2 } do
			local function p(x, r, w, t)
				return V(x, math.cos(t) * r - math.sin(t) * w, math.sin(t) * r + math.cos(t) * w)
			end
			q2(K, p(0.4, 0.12, -0.08, a), p(0.44, 0.96, -0.07, a + da), p(0.44, 0.96, 0.07, a + da), p(0.4, 0.12, 0.08, a), "#c3c7ce")
		end
	end
	hub(K, 0.2, 0.46, "#33353b")
end

-- Ten thin spokes: sports cars and saloons.
function make.WheelTen(K)
	wheel(K, 16, SILVER)
	spokes(K, 10, 0.4, 0.12, 0.07, 0.44, 0.96, 0.07, "#c9ccd2")
	hub(K, 0.22, 0.45, "#a4a9b1")
end

-- Deep-dish five star: classics and muscle.
function make.WheelStar(K)
	wheel(K, 16, "#d7dade", "#1b1d21", 0.16)
	spokes(K, 5, 0.32, 0.1, 0.24, 0.26, 0.95, 0.17, "#a9aeb6")
	hub(K, 0.26, 0.38, "#d7dade")
end

-- Steel wheel with a cap: taxis, vans, police.
function make.WheelSteel(K)
	wheel(K, 14, "#3a3d44", "#24262b", 0.3)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local function p(r, t)
			return V(0.33, math.cos(t) * r, math.sin(t) * r)
		end
		q2(K, p(0.55, a - 0.2), p(0.8, a - 0.15), p(0.8, a + 0.15), p(0.55, a + 0.2), "#0c0d0f")
	end
	hub(K, 0.42, 0.42, "#c6c8cc")
end

-- Smooth covers: electric cars and limousines.
function make.WheelDisc(K)
	wheel(K, 16, "#b9bdc4", "#6c717a", 0.36)
	spokes(K, 5, 0.41, 0.1, 0.3, 0.43, 0.96, 0.4, "#c9ccd2", 0.25)
	hub(K, 0.2, 0.45, "#8e939b")
end

-- Shared with the car modules (Tools.Kit_Cars_*): each adds its cars to make.
Cars.make = make
local H = {
	V = V, car = car, decal = decal, stroke = stroke, face = face, faceLine = faceLine, rect = rect, disc = disc, wing = wing, pipes = pipes, fins = fins,
	hexa = hexa, both = both, lamp = lamp, roundLamp = roundLamp, surf = surf, quad = quad, q1 = q1, q2 = q2, t1 = t1, t2 = t2, chin = chin, mir = mir,
	orb = orb, sectionAt = sectionAt, words = words, wallPlate = wallPlate, seat = seat, mirror = mirror,
	TOP = TOP, SHOULDER = SHOULDER, SIDE = SIDE, LOW = LOW, LIP = LIP, DARK = DARK, BLACK = BLACK, GREY = GREY, SILVER = SILVER, TAIL = "#d01510", AMBER = AMBER,
	WHITE = "#f3f7ff", WARM = "#ffe9b8", CARBON = "#1f2024",
}
for _, m in game:GetService("ServerStorage").Tools:GetChildren() do
	if m.Name:sub(1, 9) == "Kit_Cars_" then
		require(m:Clone())(H, make, Cars)
	end
end

-- Output -----------------------------------------------------------------------------------------------------------

local PARTS = { paint = "Paint", trim = "Trim", glass = "Glass", neon = "Lights" }

-- Turns MeshKit's model into a skin the game code understands.
local function dress(model, K)
	model:SetAttribute("Wheelbase", K.wheelbase)
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "Sign" then
			-- A "cover" follows the panel it is on when the car crumples.
			p:SetAttribute("Cover", true)
			p.Massless = true
			local gui = p:FindFirstChildOfClass("SurfaceGui")
			if gui then
				gui.MaxDistance = 220
			end
			continue
		end
		local section = p.Name:match("_(%a+)$")
		if p.Name:sub(1, 5) == "paint" then
			p:SetAttribute("Paint", true)
			p.Color = Color3.fromHex(K.tints[1])
		end
		if section then
			p:SetAttribute("Section", section)
		end
		if p.Name == "glass" then
			p.Transparency = K.glassClear or 0.3
			p.Reflectance = 0.08
		end
		p.Name = section or PARTS[p.Name] or p.Name
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	end
	return model
end

function Cars.build(name, MK)
	local K = MK.new(name)
	K.collide = {}
	for _, l in { "paint", "trim", "trim_FrontBumper", "trim_RearBumper" } do
		K.collide[l] = "none"
	end
	make[name](K)
	if K.wheelbase and K.layers.glass then
		-- Two specks hidden in the nose and tail make the glass as long as the body, so a crash squashes both alike.
		K:layer("glass")
		local l = K.speckL or K.foot[2] / 2 - 0.6
		for _, z in { -l, l } do
			K:tri(V(0, K.speckY or 1.7, z), V(0.02, K.speckY or 1.7, z), V(0, (K.speckY or 1.7) + 0.02, z), NAVY)
		end
	end
	return K
end

-- wheelInfo { x, y, z, r, w, kind }: stand-ins for the wheels VehicleFxController draws.
function Cars.show(name, MK, folder, cf, paint, bare)
	local K = Cars.build(name, MK)
	local m = K:preview(cf)
	if K.wheelbase then
		dress(m, K)
		if paint then
			for _, p in m:GetChildren() do
				if p:GetAttribute("Paint") then
					p.Color = paint
				end
			end
		end
		if K.lightbar then -- the two lights Graybox adds to police cars
			for _, sx in { -1, 1 } do
				local p = Instance.new("Part")
				p.Anchored, p.Material = true, Enum.Material.Neon
				p.Size = V(K.foot[1] * 0.3, 0.4, 0.8)
				p.Color = if sx < 0 then Color3.fromRGB(220, 30, 30) else Color3.fromRGB(30, 60, 230)
				p.CFrame = cf * CFrame.new(sx * K.foot[1] * 0.16, K.tall + 0.2, K.foot[2] * 0.02)
				p.Parent = m
			end
		end
		if not bare then
			local w = K.wheels
			local kind = MK.new(w.kind)
			make[w.kind](kind)
			local src = kind:preview(CFrame.new())
			for _, sx in (if w.x == 0 then { 1 } else { -1, 1 }) do
				for _, sz in { -1, 1 } do
					local c = src:Clone()
					for _, p in c:GetChildren() do
						p.Size = V(p.Size.X, p.Size.Y / kind.radius * w.r, p.Size.Z / kind.radius * w.r)
						p.CFrame = cf * CFrame.new(sx * w.x, w.r, sz * K.wheelbase / 2) * CFrame.Angles(0.3 * sz + 0.2, 0, 0)
					end
					c.Parent = m
				end
			end
			src:Destroy()
		end
	end
	m.Parent = folder
	return m, K
end

function Cars.publish(name, MK)
	local K = Cars.build(name, MK)
	local m = K:finish()
	if K.wheelbase then
		dress(m, K)
		local store = game:GetService("ServerStorage")
		local folder = store:FindFirstChild("KitCars") or Instance.new("Folder")
		folder.Name = "KitCars"
		folder.Parent = store
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		m.Parent = folder
	else
		m:SetAttribute("Radius", K.radius)
		m:SetAttribute("Width", K.width)
	end
	return m
end

-- One parked car: body and wheels in three meshes (paint, trim, glass); lamps are off.
function Cars.parked(name, MK)
	local K = MK.new("PC_" .. name)
	K.collide = { paint = "hull", trim = "none" }
	local layer, tri = K.layer, K.tri
	K.layer = function(self, n)
		return layer(self, if n == "paint" or n == "glass" then n else "trim")
	end
	make[name](K)
	local foot, tall, w, wb = K.foot, K.tall, K.wheels, K.wheelbase
	K.signs = {}
	local sx, sr = 0.95 * math.max(1, w.r / 1.2) / 0.9, w.r / 1.25
	K.tri = function(self, a, b, c, col)
		local k = V(sx, sr, sr)
		return tri(self, a * k, b * k, c * k, col)
	end
	for _, x in { -w.x, w.x } do
		for _, z in { -wb / 2, wb / 2 } do
			K:at(CFrame.new(x, w.r, z), function()
				make[w.kind](K)
			end)
		end
	end
	K.tri = tri
	K.foot, K.tall = { foot[1], foot[2] }, tall
	return K:finish()
end

return Cars
