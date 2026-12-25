-- Studio tool: pavements of the small streets for the strollers (AmbientCrowdController). Run after BuildCrowd, which
-- writes the four-lane streets into Config.CrowdSpots.Walk1: this adds the rest of the island as Walk2, Walk3...
--   require(game.ServerStorage.Tools.BuildWalks:Clone()).build()
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local City = require(ReplicatedStorage.Shared.Config.City)
local V = Vector3.new
local M = {}
M.STEP = 34
M.STAND = 3 -- HumanoidRootPart above the pavement, as in BuildCrowd

local function flat(v)
	return V(v.X, 0, v.Z)
end

-- Height of the pavement at p, or nil (road, grass, or something standing there).
local function pavement(p, y)
	local hit = Workspace:Raycast(V(p.X, y + 2.6, p.Z), V(0, -3.2, 0))
	if hit then
		local h = hit.Position.Y - y
		local paved = hit.Instance.Name == "Pavement" or hit.Instance.Name == "Sidewalk"
		if h < 1.1 and (h > 0.25 or (paved and h > -0.5)) then
			return hit.Position.Y
		end
	end
	return nil
end

local function clear(a, b, y)
	local n = math.max(1, math.floor(flat(b - a).Magnitude / 4))
	local gap = 0
	for i = 1, n do
		if pavement(a:Lerp(b, i / (n + 1)), y) then
			gap = 0
		else
			gap += 1
			if gap >= 3 then
				return false
			end
		end
	end
	return true
end

function M.build()
	local module = ReplicatedStorage.Shared.Config.CrowdSpots
	-- Walk1 stays as it is, except for the gates of the parks on its streets.
	local first = 0
	local wide = {}
	for line in string.gmatch(require(module.Walk1:Clone()), "[^\n]+") do
		first += 1
		local w = string.split(line, " ")
		wide[first] = { head = `{w[1]} {w[2]} {w[3]}`, rest = table.concat(w, " ", 5), pos = V(tonumber(w[1]), tonumber(w[2]) - M.STAND, tonumber(w[3])), links = {} }
		for j in string.gmatch(w[4] or "", "%d+") do
			table.insert(wide[first].links, tonumber(j))
		end
	end
	for _, node in wide do
		for k = #node.links, 1, -1 do
			if node.links[k] > first then
				table.remove(node.links, k)
			end
		end
	end
	local nodes = {}
	local function link(a, b)
		table.insert(nodes[a].links, b)
		table.insert(nodes[b].links, a)
	end
	local ends = {}
	for n, st in City.locals() do
		if (st.s or 0) < 3 then
			continue
		end
		local pts = {}
		for _, p in st.pts do
			local q = V(p.X, st.y, p.Z)
			if #pts == 0 or (q - pts[#pts]).Magnitude > 0.5 then
				table.insert(pts, q)
			end
		end
		for side = -1, 1, 2 do
			local last, skipped = nil, 0
			local carry = M.STEP / 2
			for i = 2, #pts do
				local a, b = pts[i - 1], pts[i]
				local d = flat(b - a)
				local len = d.Magnitude
				d = d.Unit
				local out = V(-d.Z, 0, d.X) * side * (st.w / 2 + st.s * 0.5)
				while carry < len do
					local p = a + d * carry + out
					local y = pavement(p, st.y)
					if y == nil then
						for _, shift in { 4, -4, 8, -8 } do
							local q = p + d * shift
							y = pavement(q, st.y)
							if y then
								p = q
								break
							end
						end
					end
					if y then
						table.insert(nodes, { pos = V(p.X, y, p.Z), links = {}, y = st.y })
						if last and skipped < 2 and clear(nodes[last].pos, p, st.y) then
							link(last, #nodes)
						end
						last, skipped = #nodes, 0
					else
						skipped += 1
					end
					carry += M.STEP
				end
				carry -= len
			end
		end
		if n % 6 == 0 then
			task.wait()
		end
	end
	-- Along the paths of the parks (BuildParks), and out through their gates to the pavement.
	local parks = script and script.Parent and script.Parent:FindFirstChild("BuildParks") or game:GetService("ServerStorage").Tools.BuildParks
	local street = #nodes
	local gates = 0
	for _, plan in require(parks:Clone()).plan() do
		local mine = {}
		local function at(p)
			local w = plan.cf * V(p.X, 0, p.Z)
			for _, i in mine do
				if flat(nodes[i].pos - w).Magnitude < 5 then
					return i
				end
			end
			table.insert(nodes, { pos = V(w.X, plan.cf.Y + 0.15, w.Z), links = {}, y = plan.cf.Y - 0.6, park = true })
			table.insert(mine, #nodes)
			return #nodes
		end
		local round = {}
		for i = 0, 5 do -- round the square, not through what stands in it
			local t = i * math.pi / 3
			table.insert(round, at(V(math.cos(t), 0, math.sin(t)) * plan.ring * 0.86))
		end
		for i = 1, 6 do
			link(round[i], round[i % 6 + 1])
		end
		for _, path in plan.paths do
			local last, first1, since = nil, nil, 1e9
			for j, p in path.pts do
				since += if j > 1 then (p - path.pts[j - 1]).Magnitude else 0
				if since < 15 and j < #path.pts then
					continue
				end
				if not path.loop and p.Magnitude < plan.ring + 3 then
					break
				end
				since = 0
				local i = at(p)
				if last and last ~= i and not table.find(nodes[last].links, i) then
					link(last, i)
				end
				first1 = first1 or i
				last = i
			end
			if not path.loop and last and first1 then
				local best, bd = nil, math.huge
				for _, i in round do
					local d = (nodes[i].pos - nodes[last].pos).Magnitude
					if d < bd then
						best, bd = i, d
					end
				end
				link(last, best)
				-- The gate.
				best, bd = nil, 48
				for i = 1, street do
					local d = (nodes[i].pos - nodes[first1].pos).Magnitude
					if d < bd then
						best, bd = i, d
					end
				end
				local old = nil
				for i, node in wide do
					local d = (node.pos - nodes[first1].pos).Magnitude
					if d < bd then
						old, bd = i, d
					end
				end
				if old then
					nodes[first1].old = old
					table.insert(wide[old].links, first + first1)
					gates += 1
				elseif best then
					link(first1, best)
					gates += 1
				end
			end
		end
		-- Where the way round meets the ways in.
		for a = 1, #mine do
			for b = a + 1, #mine do
				local i, j = mine[a], mine[b]
				if (nodes[i].pos - nodes[j].pos).Magnitude < 11 and not table.find(nodes[i].links, j) then
					link(i, j)
				end
			end
		end
	end
	-- Round the corners.
	for i, node in nodes do
		if #node.links < 2 then
			table.insert(ends, i)
		end
	end
	for k, i in ends do
		local best, bd = nil, 44
		for _, j in ends do
			if j ~= i and not table.find(nodes[i].links, j) then
				local d = (nodes[i].pos - nodes[j].pos).Magnitude
				if d < bd and d > 3 and clear(nodes[i].pos, nodes[j].pos, nodes[i].y) then
					best, bd = j, d
				end
			end
		end
		if best then
			link(i, best)
		end
		if k % 80 == 0 then
			task.wait()
		end
	end
	for _, old in module:GetChildren() do
		if string.match(old.Name, "^Walk") and old.Name ~= "Walk1" then
			old:Destroy()
		end
	end
	local parts, size, linked = { {} }, 0, 0
	for _, node in nodes do
		local list = {}
		for _, j in node.links do
			table.insert(list, first + j)
		end
		if node.old then
			table.insert(list, node.old)
		end
		linked += if #list > 0 then 1 else 0
		local line = string.format("%.1f %.1f %.1f %s", node.pos.X, node.pos.Y + M.STAND, node.pos.Z, if #list > 0 then table.concat(list, ",") else "-")
		if size > 140000 then
			table.insert(parts, {})
			size = 0
		end
		table.insert(parts[#parts], line)
		size += #line + 1
	end
	local lines1 = {}
	for _, node in wide do
		table.insert(lines1, node.head .. " " .. (if #node.links > 0 then table.concat(node.links, ",") else "-") .. (if node.rest ~= "" then " " .. node.rest else ""))
	end
	module.Walk1.Source = "return [[\n" .. table.concat(lines1, "\n") .. "\n]]\n"
	for i, lines in parts do
		local child = Instance.new("ModuleScript")
		child.Name = "Walk" .. (i + 1)
		child.Source = "return [[\n" .. table.concat(lines, "\n") .. "\n]]\n"
		child.Parent = module
	end
	return `{first} old, {#nodes} new, {linked} linked, {#parts} parts, {gates} park gates, {#nodes - street} park nodes`
end

return M
