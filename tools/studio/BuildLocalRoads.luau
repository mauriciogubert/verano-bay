-- Studio tool: driving lanes for every road that is not a four-lane grid street (small-street grids, suburbs,
-- boulevards, highways, farm lanes), and the places where computer traffic starts and ends its trips: parking garages in
-- the big grids, kerb bays on the small streets. Planning only; ServerStorage.Tools.BuildTraffic writes the result.
--
-- How: every road is a polyline. Where they meet, points are grouped into junctions; a road between two junctions is a
-- "leg" with one lane each way. Three or more legs make an all-way stop, two a bend, one a turning loop. A road that
-- ends at a four-lane junction becomes a new arm of it and obeys its lights; one that ends in the side of a four-lane
-- street gets a right-in, right-out turning with a give-way line.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local City = require(ReplicatedStorage.Shared.Config.City)
local Island = require(ReplicatedStorage.Shared.Config.Island)

local M = {}
M.FIRST_ID = 10001
M.BAY = { [28] = 10.8, [32] = 12.6, [36] = 14, [42] = 17, [48] = 19.5 } -- from the centre line, by street width: also where cars stand parked

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function rightOf(d)
	return Vector3.new(-d.Z, 0, d.X)
end
local function angle(a, b)
	return math.deg(math.acos(math.clamp(flat(a).Unit:Dot(flat(b).Unit), -1, 1)))
end

-- Polylines ----------------------------------------------------------------------------------------------------------

local LANE = { [24] = 5, [26] = 5.5, [28] = 4.2, [32] = 4.6, [36] = 6, [40] = 8, [42] = 6.5, [48] = 7 }
local function speedOf(st)
	if st.dirt then
		return 26
	elseif st.grid then
		return 36
	elseif st.w >= 48 then
		return 46
	elseif st.w >= 40 then
		return 48
	elseif st.collector then
		return 38
	elseif st.w <= 28 then
		return 26
	end
	return 36
end

local function finish(L)
	L.cum = { 0 }
	for i = 2, #L.pts do
		L.cum[i] = L.cum[i - 1] + flat(L.pts[i] - L.pts[i - 1]).Magnitude
	end
	L.len = L.cum[#L.cum]
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in L.pts do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	L.lo, L.hi = lo, hi
	L.knots, L.legs = {}, {}
	return L
end

local function lines()
	local list = {}
	for _, st in City.locals() do
		local pts = {}
		for _, p in st.pts do
			local q = Vector3.new(p.X, st.y, p.Z)
			if #pts == 0 or (q - pts[#pts]).Magnitude > 0.5 then
				table.insert(pts, q)
			end
		end
		table.insert(list, finish({ name = st.name, district = st.district, w = st.w, s = st.s, pts = pts, bulb = st.bulb, dirt = st.dirt, o = LANE[st.w] or st.w / 4, speed = speedOf(st) }))
	end
	local names = {}
	for name in Island.roadSamples() do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local pts = {}
		for _, s in Island.roadSamples()[name] do
			local p = s.pos + Vector3.new(0, Island.ROAD_LIFT, 0)
			if #pts == 0 or flat(p - pts[#pts]).Magnitude > 0.5 then
				table.insert(pts, p)
			end
		end
		table.insert(list, finish({ name = name, district = "Highway", w = 40, s = 0, pts = pts, highway = true, o = 9, speed = 62 }))
	end
	return list
end

local function at(L, s)
	s = math.clamp(s, 0, L.len)
	local lo, hi = 1, #L.pts - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if L.cum[mid] <= s then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local a, b = L.pts[lo], L.pts[lo + 1]
	local d = flat(b - a)
	return a:Lerp(b, (s - L.cum[lo]) / math.max(d.Magnitude, 1e-6)), d.Unit
end
-- Direction smoothed over a few studs, so lanes don't jump at the corners of the polyline.
local function heading(L, s)
	local a, b = at(L, s - 7), at(L, s + 7)
	return flat(b - a).Unit
end

local function project(L, p)
	local best, bs, by = math.huge, 0, 0
	for i = 2, #L.pts do
		local a, b = L.pts[i - 1], L.pts[i]
		local d = flat(b - a)
		local len = d.Magnitude
		d /= len
		local t = math.clamp(flat(p - a):Dot(d), 0, len)
		local q = (flat(a) + d * t - flat(p)).Magnitude
		if q < best then
			best, bs, by = q, L.cum[i - 1] + t, a.Y + (b.Y - a.Y) * t / len
		end
	end
	return best, bs, by
end

local function cross(a, b, c, d)
	local r, s = flat(b - a), flat(d - c)
	local den = r.X * s.Z - r.Z * s.X
	if math.abs(den) < 1e-6 then
		return nil
	end
	local q = flat(c - a)
	local t, u = (q.X * s.Z - q.Z * s.X) / den, (q.X * r.Z - q.Z * r.X) / den
	if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
		return a:Lerp(b, t), math.abs(a.Y + (b.Y - a.Y) * t - (c.Y + (d.Y - c.Y) * u))
	end
	return nil
end

-- The whole plan ------------------------------------------------------------------------------------------------------

function M.plan(old, garageSpots, parked, busSpots)
	local notes = {}
	local function note(text)
		table.insert(notes, text)
	end
	local nodes, byId = {}, {}
	local function add(pos, kind, intersection, speed, approach)
		local rec = { id = M.FIRST_ID + #nodes, pos = pos, links = {}, kind = kind, intersection = intersection or "", speed = speed or 30, approach = approach }
		table.insert(nodes, rec)
		byId[rec.id] = rec
		return rec
	end
	local function link(a, b)
		if not table.find(a.links, b.id) then
			table.insert(a.links, b.id)
		end
	end
	local extra, inserted = {}, {} -- links added to old nodes; nodes set into an old lane, by "from to"

	local all = lines()
	local ints, segs = City.network()

	-- 1. Four-lane junctions and streets that these roads end at or run through.
	for _, L in all do
		for id, n in ints do
			local p = Vector3.new(n.x, 0, n.z)
			if p.X > L.lo.X - 70 and p.X < L.hi.X + 70 and p.Z > L.lo.Z - 70 and p.Z < L.hi.Z + 70 then
				local d, s = project(L, p)
				if d < 12 or ((s < 1 or s > L.len - 1) and d < 60) then
					table.insert(L.knots, { s = s, kind = "int", int = n, legs = {} })
				end
			end
		end
	end
	local function knotNear(L, s, reach)
		for _, k in L.knots do
			if math.abs(k.s - s) < reach then
				return k
			end
		end
		return nil
	end
	for _, L in all do
		for _, s in { 0, L.len } do
			if knotNear(L, s, 60) then
				continue
			end
			local p = at(L, s)
			for _, seg in segs do
				for i = 2, #seg.pts do
					local a, b = seg.pts[i - 1], seg.pts[i]
					local d = (b - a).Unit
					local t = (flat(p) - a):Dot(d)
					if t >= 0 and t <= (b - a).Magnitude and (a + d * t - flat(p)).Magnitude < 25 and not knotNear(L, s, 1) then
						table.insert(L.knots, { s = s, kind = "seg", seg = seg, at = a + d * t, dir = d, legs = {} })
					end
				end
			end
		end
	end

	-- 2. Junctions among themselves.
	local cands = {}
	local function cand(p, i, j)
		table.insert(cands, { p = p, on = { [i] = true, [j] = true } })
	end
	for i = 1, #all do
		for j = 1, #all do
			local A, B = all[i], all[j]
			if i == j or A.lo.X > B.hi.X + 40 or B.lo.X > A.hi.X + 40 or A.lo.Z > B.hi.Z + 40 or B.lo.Z > A.hi.Z + 40 then
				continue
			end
			if i < j then
				for a = 2, #A.pts do
					for b = 2, #B.pts do
						local hit, gap = cross(A.pts[a - 1], A.pts[a], B.pts[b - 1], B.pts[b])
						if hit and gap < 8 then
							cand(hit, i, j)
						end
					end
				end
			end
			for _, s in { 0, A.len } do
				local p = at(A, s)
				local d, bs, y = project(B, p)
				if d < 32 and math.abs(y - p.Y) < 8 then
					cand((at(B, bs)), i, j)
				end
			end
		end
	end
	local groups = {}
	for _, c in cands do
		local home
		for g = #groups, 1, -1 do
			if flat(groups[g].p - c.p).Magnitude < 45 then
				if home then -- joins two groups
					for i in groups[g].on do
						home.on[i] = true
					end
					home.sum += groups[g].sum
					home.n += groups[g].n
					home.p = home.sum / home.n
					table.remove(groups, g)
				else
					home = groups[g]
					for i in c.on do
						home.on[i] = true
					end
					home.sum += c.p
					home.n += 1
					home.p = home.sum / home.n
				end
			end
		end
		if not home then
			table.insert(groups, { p = c.p, sum = c.p, n = 1, on = c.on })
		end
	end
	local junctions = {}
	for _, g in groups do
		local list = {}
		for i in g.on do
			local d, s = project(all[i], g.p)
			if d < 45 and not knotNear(all[i], s, 48) then
				table.insert(list, { L = all[i], s = s })
			end
		end
		if #list >= 2 then
			table.sort(list, function(a, b)
				return a.L.name < b.L.name
			end)
			local J = { kind = "cross", p = g.p, legs = {}, id = `J{#junctions + 1}` }
			table.insert(junctions, J)
			for _, e in list do
				table.insert(e.L.knots, { s = e.s, kind = "cross", J = J })
			end
		end
	end

	-- 3. Legs: from knot to knot along each road.
	local legs = {}
	for _, L in all do
		table.sort(L.knots, function(a, b)
			return a.s < b.s
		end)
		if #L.knots == 0 or L.knots[1].s > 45 then
			table.insert(L.knots, 1, { s = 0, kind = "end" })
		end
		if L.knots[#L.knots].s < L.len - 45 then
			table.insert(L.knots, { s = L.len, kind = "end", bulb = L.bulb })
		end
		for k = 1, #L.knots - 1 do
			local leg = { L = L, a = L.knots[k], b = L.knots[k + 1] }
			table.insert(legs, leg)
			for _, e in { { leg.a, 1, "amine" }, { leg.b, -1, "bmine" } } do
				local knot = e[1]
				local home = knot.J or knot
				home.legs = home.legs or {}
				local _, d = at(L, knot.s + e[2] * 20)
				local arm = { leg = leg, out = d * e[2], sign = e[2], knot = knot, w = L.w, L = L }
				table.insert(home.legs, arm)
				leg[e[3]] = arm
			end
		end
	end
	-- How far from the meeting point each leg stops.
	local function setback(home, arm)
		local n = #home.legs
		if n <= 2 then
			return 16
		end
		local r = 22
		for _, o in home.legs do
			if o ~= arm then
				local t = math.rad(math.max(angle(o.out, arm.out), 28))
				if t < math.rad(150) then
					r = math.max(r, (o.w / 2 + arm.w / 2 * math.max(0, math.cos(t))) / math.sin(t) + 7)
				end
			end
		end
		return math.min(r, 66)
	end
	local function dirOf(int, out)
		local cf = CFrame.Angles(0, math.rad(int.yaw), 0)
		local dirs = { [0] = cf * Vector3.xAxis, cf * Vector3.zAxis, cf * -Vector3.xAxis, cf * -Vector3.zAxis }
		local best, dot = 0, -2
		for d = 0, 3 do
			local x = dirs[d]:Dot(out)
			if x > dot then
				best, dot = d, x
			end
		end
		return best, dot
	end

	local function lanePoint(L, s, sign, o)
		local p = at(L, s)
		return p + rightOf(heading(L, s) * sign) * o
	end
	local function curveSpeed(L, s)
		local turn = math.rad(angle(heading(L, s - 22), heading(L, s + 22)))
		return math.min(L.speed, math.max(16, math.sqrt(26 * 44 / math.max(turn, 0.01))))
	end

	local lanes = {} -- { L, nodes, stations, sign, leg } for the bays
	for _, leg in legs do
		local L = leg.L
		for _, side in { "a", "b" } do
			local knot, mine = leg[side], leg[side .. "mine"]
			local r
			if knot.kind == "cross" then
				r = setback(knot.J, mine)
			elseif knot.kind == "int" then
				local dir, dot = dirOf(knot.int, mine.out)
				mine.diag = dot < 0.9 or knot.int.nb[dir] ~= nil
				mine.dir = dir
				r = if mine.diag then 72 else 36
			elseif knot.kind == "seg" then
				r = 38
			else
				r = if knot.bulb then 0 else 22
			end
			mine.r = r
		end
		local s0, s1 = leg.a.s + leg.amine.r, leg.b.s - leg.bmine.r
		if s1 - s0 < 16 then
			local mid = (leg.a.s + leg.b.s) / 2
			note(`short leg on {L.name}: {math.round(leg.b.s - leg.a.s)} studs between knots`)
			s0, s1 = mid - 8, mid + 8
		end
		leg.s0, leg.s1 = s0, s1
		-- Stations: long steps on the straight, short ones in bends.
		local stations = { s0 }
		local s = s0
		while true do
			local step = 54
			local turn = angle(heading(L, s), heading(L, math.min(s + 50, s1)))
			if turn > 25 then
				step = 24
			elseif turn > 8 then
				step = 36
			end
			if s1 - s < step * 1.5 then
				break
			end
			s += step
			table.insert(stations, s)
		end
		table.insert(stations, s1)
		for _, sign in { 1, -1 } do
			local list, where = {}, {}
			for i = 1, #stations do
				local q = stations[if sign == 1 then i else #stations + 1 - i]
				where[i] = q
				table.insert(list, add(lanePoint(L, q, sign, L.o), "lane", "", curveSpeed(L, q)))
				if i > 1 then
					link(list[i - 1], list[i])
				end
			end
			list[1].kind = "entry"
			local first, last = if sign == 1 then leg.amine else leg.bmine, if sign == 1 then leg.bmine else leg.amine
			first.exit, first.exitHeading = list[1], heading(L, if sign == 1 then s0 else s1) * sign
			last.stop, last.stopHeading = list[#list], heading(L, if sign == 1 then s1 else s0) * sign
			table.insert(lanes, { L = L, nodes = list, where = where, sign = sign, leg = leg })
			-- The railway: a stop line before the track.
			for _, c in City.CROSSINGS do
				local d, cs = project(L, Vector3.new(c[1], 0, c[2]))
				if d < 10 then
					for i = 2, #list - 1 do
						local ahead = (cs - where[i]) * sign
						if ahead > 0 and ahead <= 54 then
							list[i].pos = lanePoint(L, cs - sign * 26, sign, L.o)
							list[i].approach, list[i].kind = "RAIL", "stop"
							list[i].intersection = `R{c[1]}_{c[2]}`
							list[i + 1].kind = "entry"
							break
						end
					end
				end
			end
		end
	end

	-- Kerb bays: a gap between the parked cars, reached from one lane node and left at the next.
	local bays = {}
	for _, lane in lanes do
		local L, list, where = lane.L, lane.nodes, lane.where
		local offset = M.BAY[L.w]
		if L.highway or L.dirt or not offset then
			continue
		end
		local last = -1e9
		for i = 2, #list - 2 do
			local s0, s1 = where[i], where[i + 1]
			local mid = (s0 + s1) / 2
			if math.abs(s1 - s0) < 44 or math.abs(mid - last) < 100 or list[i].approach or list[i + 1].approach then
				continue
			end
			if angle(heading(L, s0), heading(L, s1)) > 4 or angle(heading(L, mid), heading(L, s1)) > 4 then
				continue
			end
			local pos = lanePoint(L, mid, lane.sign, offset)
			local free = true
			for _, p in parked or {} do
				if flat(p - pos).Magnitude < 20 then
					free = false
					break
				end
			end
			if free then
				last = mid
				local rec = add(pos, "bay", `B{#bays + 1}`, 14)
				link(list[i], rec)
				link(rec, list[i + 1])
				table.insert(bays, { id = rec.id, pos = pos, heading = heading(L, mid) * lane.sign, w = L.w, s = L.s, L = L })
			end
		end
	end

	-- 4. The ways through.
	local function connect(a, ha, b, hb, id, slow)
		local delta = flat(b.pos - a.pos)
		local len = delta.Magnitude
		local turn = angle(ha, hb)
		if len < 6.4 then
			return -- two arms side by side: no room to turn from one into the other
		end
		if len < 16 or (turn < 12 and angle(delta, ha) < 8) then
			link(a, b)
			return
		end
		local det = ha.X * hb.Z - ha.Z * hb.X
		local c = flat(a.pos + b.pos) / 2
		if math.abs(det) > 0.15 then
			local t = (delta.X * hb.Z - delta.Z * hb.X) / det
			local u = (delta.X * ha.Z - delta.Z * ha.X) / det -- the corner is b + hb * u
			if t > 2 and t < len * 1.5 and u < -2 and -u < len * 1.5 then
				c = flat(a.pos) + ha * t
			end
		else
			c = nil
		end
		local n = math.clamp(math.round(len / 11), 2, 6)
		local speed = slow or (if turn > 50 then 15 elseif turn > 22 then 20 else 30)
		local prev = a
		for i = 1, n - 1 do
			local t = i / n
			local p
			if c then
				p = flat(a.pos) * (1 - t) ^ 2 + c * 2 * t * (1 - t) + flat(b.pos) * t ^ 2
			else -- sideways shift, or straight back: cubic
				local k = len * 0.4
				local p1, p2 = flat(a.pos) + ha * k, flat(b.pos) - hb * k
				p = flat(a.pos) * (1 - t) ^ 3 + p1 * 3 * t * (1 - t) ^ 2 + p2 * 3 * t ^ 2 * (1 - t) + flat(b.pos) * t ^ 3
			end
			p = Vector3.new(p.X, a.pos.Y + (b.pos.Y - a.pos.Y) * t, p.Z)
			if (p - prev.pos).Magnitude > 6.4 and (p - b.pos).Magnitude > 6.4 then
				local rec = add(p, "turn", id, speed)
				link(prev, rec)
				prev = rec
			end
		end
		link(prev, b)
	end

	local stopSigns = {}
	for _, J in junctions do
		local n = #J.legs
		for _, arm in J.legs do
			arm.exit.intersection = J.id
			arm.stop.intersection = J.id
			if n >= 3 then
				arm.stop.approach, arm.stop.kind = "STOP", "stop"
				table.insert(stopSigns, { L = arm.L, pos = arm.stop.pos, heading = arm.stopHeading })
			end
			for _, other in J.legs do
				if other ~= arm then
					connect(arm.stop, arm.stopHeading, other.exit, other.exitHeading, J.id)
				end
			end
		end
		if n == 1 then
			note(`junction with one leg at {J.p}`)
		end
	end

	-- Dead ends: once around the turning circle.
	for _, leg in legs do
		for _, e in { { leg.a, leg.amine }, { leg.b, leg.bmine } } do
			local knot, arm = e[1], e[2]
			if knot.kind == "end" then
				local h = arm.stopHeading
				local right = rightOf(h)
				local tip = at(leg.L, knot.s)
				local R = if knot.bulb then 23 else 13
				local c = if knot.bulb then tip else tip - h * (R + 3)
				local prev = arm.stop
				for phi = -30, 210, 40 do
					local a = math.rad(phi)
					local p = c + (right * math.cos(a) + h * math.sin(a)) * R
					if (p - prev.pos).Magnitude > 7 and (p - arm.exit.pos).Magnitude > 7 then
						local rec = add(p, "turn", `D{leg.L.name}`, 13)
						link(prev, rec)
						prev = rec
					end
				end
				arm.stop.intersection, arm.exit.intersection = `D{leg.L.name}`, `D{leg.L.name}`
				link(prev, arm.exit)
			end
		end
	end

	-- 5. New arms of the signalled junctions.
	local oldById = {}
	for _, rec in old do
		oldById[rec.id] = rec
	end
	local function addExtra(rec, id)
		extra[rec.id] = extra[rec.id] or {}
		if not table.find(extra[rec.id], id) then
			table.insert(extra[rec.id], id)
		end
	end
	local signals = {}
	for _, leg in legs do
		for _, e in { { leg.a, leg.amine }, { leg.b, leg.bmine } } do
			local knot, arm = e[1], e[2]
			if knot.kind ~= "int" then
				continue
			end
			local int = knot.int
			local centre = Vector3.new(int.x, 0, int.z)
			arm.exit.intersection = int.id
			arm.stop.intersection, arm.stop.kind = int.id, "stop"
			local hin = arm.stopHeading
			arm.stop.approach = if arm.diag then "DIAG" else City.axisOf(arm.dir)
			if not arm.diag then
				table.insert(signals, { int = int, dir = (arm.dir + 2) % 4, heading = hin, L = leg.L })
			end
			for _, rec in old do
				if rec.intersection ~= int.id then
					continue
				end
				if rec.kind == "entry" then
					local out = rec.heading
					if angle(hin, out) > 135 then
						continue
					end
					local side = out:Dot(rightOf(hin))
					local lane1 = (flat(rec.pos) - centre):Dot(rightOf(out)) < 12
					-- Straight on and left into the inner lane, right into the outer one.
					local twin = false
					for _, q in old do
						if q ~= rec and q.kind == "entry" and q.intersection == int.id and q.heading:Dot(out) > 0.99 then
							twin = true
						end
					end
					if not twin or (side > 0.3 and not lane1) or (side <= 0.3 and lane1) then
						connect(arm.stop, hin, rec, out, int.id)
					end
				elseif rec.kind == "stop" then
					local h = rec.meta.heading
					if angle(h, arm.exitHeading) > 115 then
						continue
					end
					local side = arm.exitHeading:Dot(rightOf(h))
					local lane = rec.meta.lane
					if (side > 0.3 and lane ~= 2 and not rec.meta.both) or (side < -0.3 and lane ~= 1) then
						continue
					end
					local stand = { id = rec.id, pos = rec.pos, links = {} }
					connect(stand, h, arm.exit, arm.exitHeading, int.id)
					for _, id in stand.links do
						addExtra(rec, id)
					end
				end
			end
			for _, other in legs do
				for _, f in { { other.a, other.amine }, { other.b, other.bmine } } do
					if f[1].kind == "int" and f[1].int == int and f[2] ~= arm and angle(hin, f[2].exitHeading) < 115 then
						connect(arm.stop, hin, f[2].exit, f[2].exitHeading, int.id)
					end
				end
			end
		end
	end

	-- 6. Turnings into the side of a four-lane street: right in, right out.
	-- Finds the lane edge at a point and sets a node into it.
	local function setIn(p, d)
		local best, bestD, bestT = nil, 2.5, 0
		for _, a in old do
			if (a.kind == "lane" or a.kind == "entry") and a.links[1] and flat(a.pos - p).Magnitude < 130 then
				local b = oldById[a.links[1]]
				local e = flat(b.pos - a.pos)
				if e.Unit:Dot(d) > 0.8 then
					local t = flat(p - a.pos):Dot(e.Unit)
					if t > 7 and t < e.Magnitude - 7 then
						local off = (flat(a.pos) + e.Unit * t - flat(p)).Magnitude
						if off < bestD then
							best, bestD, bestT = { a, b, e }, off, t
						end
					end
				end
			end
		end
		if not best then
			return nil
		end
		local a, b, e = best[1], best[2], best[3]
		local key = `{a.id} {b.id}`
		inserted[key] = inserted[key] or { from = a.id, to = b.id, list = {} }
		for _, x in inserted[key].list do
			if math.abs(x.t - bestT) < 7 then
				return nil
			end
		end
		local rec = add(a.pos + e.Unit * bestT, "lane", "", a.speed or 48)
		table.insert(inserted[key].list, { t = bestT, rec = rec })
		return rec, e.Unit
	end
	local function drop(rec)
		for _, ins in inserted do
			for i = #ins.list, 1, -1 do
				if ins.list[i].rec == rec then
					table.remove(ins.list, i)
				end
			end
		end
		rec.dead = true
	end
	for _, leg in legs do
		for _, e in { { leg.a, leg.amine }, { leg.b, leg.bmine } } do
			local knot, arm = e[1], e[2]
			if knot.kind ~= "seg" then
				continue
			end
			local n, d = arm.out, knot.dir
			if rightOf(d):Dot(n) < 0 then
				d = -d
			end
			local id = `T{leg.L.name}`
			local lane = knot.at + rightOf(d) * City.Downtown.driveOffset
			local done
			for _, push in { 0, 5, -5, 10, 15, 20 } do
				local t1, d1 = setIn(lane - d * (24 + push), d)
				local t2, d2 = setIn(lane + d * (24 + push), d)
				if t1 and t2 then
					arm.stop.intersection, arm.stop.approach, arm.stop.kind = id, "YIELD", "stop"
					arm.exit.intersection = id
					connect(t1, d1, arm.exit, arm.exitHeading, id)
					connect(arm.stop, arm.stopHeading, t2, d2, id)
					t1.intersection, t2.kind = id, "entry"
					done = true
					break
				end
				if t1 then drop(t1) end
				if t2 then drop(t2) end
			end
			if not done then
				note(`no room for the turning of {leg.L.name}`)
			end
		end
	end

	-- 7. Garages: a door in a building's front, in on the upstream side, out on the downstream side.
	local garages = {}
	for _, g in garageSpots or {} do
		local d, n = g.dir, g.out
		local c = g.at
		local pave = Vector3.new(0, City.SIDEWALK_TOP, 0)
		local t1, d1, t2, d2
		for push = 21, 36, 5 do
			if not t1 then
				t1, d1 = setIn(c - d * push + n * City.Downtown.driveOffset, d)
			end
			if not t2 then
				t2, d2 = setIn(c + d * push + n * City.Downtown.driveOffset, d)
			end
		end
		if not (t1 and t2) then
			if t1 then drop(t1) end
			if t2 then drop(t2) end
			continue
		end
		local id = `G{#garages + 1}`
		local mouth = add(c - d * 6.5 + n * 34 + pave, "turn", id, 13)
		local inside = add(c - d * 6.5 + n * (g.depth + 15) + pave, "garage", id, 13)
		local ready = add(c + d * 6.5 + n * (g.depth + 15) + pave, "garage", id, 13)
		local line = add(c + d * 6.5 + n * 36 + pave, "stop", id, 13, "YIELD")
		connect(t1, d1, mouth, n, id, 13)
		link(mouth, inside)
		link(inside, ready)
		link(ready, line)
		connect(line, -n, t2, d2, id, 13)
		t1.intersection, t2.kind = id, "entry"
		table.insert(garages, { id = id, inId = inside.id, outId = ready.id, at = c, dir = d, out = n, depth = g.depth, spot = g })
	end

	-- 8. Bus stops on the big streets: out of the lane to the kerb in front of the shelter, and back.
	local stops = {}
	for _, b in busSpots or {} do
		local d, n = b.dir, rightOf(b.dir)
		local t1, d1, t2, d2
		for _, push in { 40, 46, 52, 58, 34 } do
			if not t1 then
				t1, d1 = setIn(b.at - d * push + n * City.Downtown.driveOffset, d)
			end
			if not t2 then
				t2, d2 = setIn(b.at + d * push + n * City.Downtown.driveOffset, d)
			end
		end
		if not (t1 and t2) then
			if t1 then drop(t1) end
			if t2 then drop(t2) end
			note(`no room for the bus stop at {b.at}`)
			continue
		end
		local rec = add(b.at + n * City.Downtown.pocketOffset + Vector3.new(0, City.ROAD_TOP, 0), "bus", `S{#stops + 1}`, 14)
		link(t1, rec)
		link(rec, t2)
		table.insert(stops, { id = rec.id, spot = b })
	end

	return { stops = stops, nodes = nodes, byId = byId, extra = extra, inserted = inserted, notes = notes, lanes = lanes, legs = legs, lines = all, junctions = junctions, bays = bays, garages = garages, signals = signals, stopSigns = stopSigns, add = add, link = link }
end

M.at, M.heading, M.project, M.flat, M.rightOf, M.angle = at, heading, project, flat, rightOf, angle

-- Old and new nodes together as RoadGraph records.
function M.records(old, plan)
	local out, swap = {}, {}
	for _, ins in plan.inserted do
		table.sort(ins.list, function(a, b)
			return a.t < b.t
		end)
		if #ins.list > 0 then
			swap[ins.from] = swap[ins.from] or {}
			swap[ins.from][ins.to] = ins.list[1].rec.id
			for i, x in ins.list do
				local nextId = if ins.list[i + 1] then ins.list[i + 1].rec.id else ins.to
				if x.rec.links[1] ~= nextId then
					table.insert(x.rec.links, 1, nextId) -- the lane goes on first
				end
			end
		end
	end
	plan.swap = swap
	for _, rec in old do
		local links = {}
		for _, id in rec.links do
			table.insert(links, (swap[rec.id] and swap[rec.id][id]) or id)
		end
		for _, id in plan.extra[rec.id] or {} do
			table.insert(links, id)
		end
		table.insert(out, { id = rec.id, pos = rec.pos, links = links, speedLimit = rec.speed or 48, intersection = rec.intersection, approach = rec.approach, kind = rec.kind })
	end
	for _, rec in plan.nodes do
		if not rec.dead then
			table.insert(out, { id = rec.id, pos = rec.pos, links = rec.links, speedLimit = rec.speed, intersection = rec.intersection, approach = rec.approach, kind = rec.kind })
		end
	end
	return out
end

return M
