--!strict
-- Trips: the places cars drive to (kerb bays in front of buildings, parking garages) and the way there from anywhere.
-- For each place one search over the whole road graph, run backwards, notes at every node which way out leads there
-- soonest: 1 byte per node. After that a car only looks up its next turn. The searches run a slice per frame (step), the
-- places near players first; a place can be chosen once its search is done.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)

export type Place = {
	node: number, -- where the car ends up
	leave: number, -- the node a car leaves from
	kind: string, -- "bay" | "garage" | "bus" (a stop: for buses only)
	pos: Vector3,
	dir: Vector3, -- how a parked car faces
	door: Vector3, -- where its driver goes
	house: boolean, -- door is a building's entrance (else just the pavement)
	way: buffer?, -- the finished search
	owner: number?, -- the car that is there or on its way
}

local BUDGET, HURRY, ENOUGH = 0.001, 0.003, 60 -- seconds of searching per step; faster until there are enough places
local LANE_CHANGE, STOP = 2.5, 3 -- seconds

local Trips = {}

local graph: RoadGraph.Graph
local indexOf: { [number]: number } = {}
local slot: { number } = {} -- edge index -> its place in out[from]
local cost: { number } = {}
local places: { Place } = {}
local ready: { Place } = {}
local byNode: { [number]: Place } = {}
local private: { [number]: boolean } = {} -- edges into a bay or a garage: not for cars passing by
local search: thread? = nil
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Trips.init(g: RoadGraph.Graph, data: { garages: string, bays: string, stops: string? }?)
	graph = g
	table.clear(places)
	table.clear(ready)
	table.clear(byNode)
	table.clear(private)
	for i, id in g.ids do
		indexOf[id] = i - 1
		for k, e in g.out[id] do
			slot[e.index] = k
			local to = g.nodes[e.to]
			local c = e.length / math.max(to.speedLimit, 10)
			if to.approach then
				c += STOP
			end
			local intoPlace = to.kind == "bay"
				or to.kind == "bus"
				or to.kind == "garage"
				or (#g.out[e.to] == 1 and g.nodes[g.out[e.to][1].to].kind == "garage")
			if intoPlace and g.nodes[id].kind ~= "garage" then
				private[e.index] = true
			elseif k > 1 and g.nodes[id].approach == nil then
				c += LANE_CHANGE
			end
			cost[e.index] = c
		end
	end
	if data == nil then
		return
	end
	for line in string.gmatch(data.bays, "[^\n]+") do
		local w = string.split(line, " ")
		local id = tonumber(w[1]) :: number
		local into, out = g.into[id], g.out[id]
		if into and into[1] and out and out[1] then
			local place: Place = {
				node = id,
				leave = id,
				kind = "bay",
				pos = g.nodes[id].pos,
				dir = flat(out[1].b - into[1].a).Unit,
				door = Vector3.new(tonumber(w[2]) :: number, tonumber(w[3]) :: number, tonumber(w[4]) :: number),
				house = w[5] == "1",
			}
			table.insert(places, place)
			byNode[id] = place
		end
	end
	for line in string.gmatch(data.stops or "", "[^\n]+") do
		local w = string.split(line, " ")
		local id = tonumber(w[1]) :: number
		local into, out = g.into[id], g.out[id]
		if into and into[1] and out and out[1] then
			local place: Place = {
				node = id,
				leave = id,
				kind = "bus",
				pos = g.nodes[id].pos,
				dir = flat(out[1].b - into[1].a).Unit,
				door = Vector3.new(tonumber(w[2]) :: number, tonumber(w[3]) :: number, tonumber(w[4]) :: number),
				house = false,
			}
			table.insert(places, place)
			byNode[id] = place
		end
	end
	for line in string.gmatch(data.garages, "[^\n]+") do
		local w = string.split(line, " ")
		local id, leave = tonumber(w[1]) :: number, tonumber(w[2]) :: number
		if g.nodes[id] and g.nodes[leave] then
			local pos = g.nodes[id].pos
			local place: Place = {
				node = id,
				leave = leave,
				kind = "garage",
				pos = pos,
				dir = Vector3.new(tonumber(w[5]) :: number, 0, tonumber(w[6]) :: number),
				door = pos,
				house = true,
			}
			table.insert(places, place)
			byNode[id] = place
		end
	end
end

-- Which way out of every node reaches `target` soonest. Yields when a slice is used up.
function Trips.solve(target: number, slice: (() -> ())?): buffer
	local g = graph
	local way = buffer.create(#g.ids)
	local dist = table.create(#g.ids, math.huge)
	local done = table.create(#g.ids, false)
	local keys: { number }, items: { number } = { 0 }, { target }
	local n = 1
	dist[indexOf[target] + 1] = 0
	local steps = 0
	while n > 0 do
		local d, node = keys[1], items[1]
		local lastKey, lastItem = keys[n], items[n]
		keys[n], items[n] = nil :: any, nil :: any
		n -= 1
		if n > 0 then
			local i = 1
			while true do
				local c = i * 2
				if c > n then
					break
				end
				if c < n and keys[c + 1] < keys[c] then
					c += 1
				end
				if keys[c] >= lastKey then
					break
				end
				keys[i], items[i] = keys[c], items[c]
				i = c
			end
			keys[i], items[i] = lastKey, lastItem
		end
		local at = indexOf[node] + 1
		if done[at] then
			continue
		end
		done[at] = true
		steps += 1
		if slice and steps % 48 == 0 then
			slice()
		end
		local kind = g.nodes[node].kind
		if node ~= target and (kind == "bay" or kind == "garage" or kind == "bus") then
			continue -- one can start here, not pass through
		end
		for _, e in g.into[node] do
			local from = indexOf[e.from] + 1
			local nd = d + cost[e.index]
			if nd < dist[from] and not done[from] then
				dist[from] = nd
				buffer.writeu8(way, from - 1, slot[e.index])
				n += 1
				local i = n
				while i > 1 do
					local p = i // 2
					if keys[p] <= nd then
						break
					end
					keys[i], items[i] = keys[p], items[p]
					i = p
				end
				keys[i], items[i] = nd, e.from
			end
		end
	end
	return way
end

-- One slice of searching. near: positions to serve first.
function Trips.step(near: { Vector3 })
	local current = search
	if current == nil then
		if #ready == #places then
			return
		end
		local pick: Place? = nil
		local best = math.huge
		for _, p in places do
			if p.way == nil then
				local d = 1e6
				for _, pos in near do
					d = math.min(d, (p.pos - pos).Magnitude)
				end
				d += rng:NextNumber(0, 300)
				if d < best then
					pick, best = p, d
				end
			end
		end
		local place = pick :: Place
		current = coroutine.create(function()
			local budget = if #ready < ENOUGH then HURRY else BUDGET
			local stop = os.clock() + budget
			place.way = Trips.solve(place.node, function()
				if os.clock() > stop then
					coroutine.yield()
					stop = os.clock() + budget
				end
			end)
			table.insert(ready, place)
		end)
		search = current
	end
	local ok, err = coroutine.resume(current :: thread)
	if not ok then
		warn(`[Trips] {err}`)
	end
	if coroutine.status(current :: thread) == "dead" then
		search = nil
	end
end

-- The way out of `node` towards the place, or nil (not searched yet, or no way).
function Trips.next(place: Place, node: number): RoadGraph.Edge?
	local way = place.way
	if way == nil then
		return nil
	end
	return graph.out[node][buffer.readu8(way, indexOf[node])]
end

-- A free place to drive to from `from`: mostly near a player, so that people are seen arriving.
function Trips.pick(from: Vector3, near: { Vector3 }): Place?
	if #ready == 0 then
		return nil
	end
	local roll = rng:NextNumber()
	local close = #near > 0 and roll < 0.7
	local reach = if roll < 0.35 then 170 else 420 -- a third right where somebody can watch them park
	local function free(p: Place): boolean
		return p.kind ~= "bus" and (p.kind == "garage" or p.owner == nil) and (p.pos - from).Magnitude > 180
	end
	if close then
		local list: { Place } = {}
		for _, p in ready do
			if free(p) then
				for _, pos in near do
					if (p.pos - pos).Magnitude < reach then
						table.insert(list, p)
						break
					end
				end
			end
		end
		if #list > 0 then
			return list[rng:NextInteger(1, #list)]
		end
	end
	for _ = 1, 40 do
		local p = ready[rng:NextInteger(1, #ready)]
		if free(p) then
			return p
		end
	end
	return nil
end

-- The next stop of a bus: one of the closest ones that no other bus is on its way to.
function Trips.pickStop(from: Vector3, near: { Vector3 }): Place?
	local list: { { p: Place, d: number } } = {}
	for _, p in ready do
		if p.kind == "bus" and p.owner == nil then
			local d = (p.pos - from).Magnitude
			if d > 150 then
				for _, pos in near do
					d += math.min((p.pos - pos).Magnitude, 900) * 0.5 -- towards where somebody can take it
				end
				table.insert(list, { p = p, d = d })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	return if #list > 0 then list[rng:NextInteger(1, math.min(4, #list))].p else nil
end

function Trips.isPrivate(edgeIndex: number): boolean
	return private[edgeIndex] == true
end

function Trips.at(node: number): Place?
	return byNode[node]
end

function Trips.places(): { Place }
	return places
end

function Trips.readyCount(): number
	return #ready
end

return Trips
