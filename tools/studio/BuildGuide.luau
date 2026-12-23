-- Studio tool: direction signs before the big junctions. What a sign says is looked up in the road graph (the way out of
-- the junction that really is the quickest), so it always leads there. Run after BuildTraffic.
--   require(game.ServerStorage.Tools.BuildGuide:Clone()).build()
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local V = Vector3.new
local M = {}
M.GAP = 420 -- studs between signs that face the same way
M.PLACES = {
	{ "HARBORSIDE DOCKS", -2790, -620 }, { "AIRPORT", -1960, 520 }, { "DOWNTOWN", 0, 0 }, { "UPTOWN", 0, 1716 }, { "CHINATOWN", 1800, 1370 },
	{ "EASTSIDE", 2772, -12 }, { "CASINO", 1845, 200 }, { "OLD TOWN", 3300, -1700 }, { "PALMERA BEACH", 5440, -1920 }, { "SOUTHPORT", -1330, -2230 },
	{ "ARENA", 396, -1560 }, { "RACE TRACK", 900, -2060 }, { "VERANO BAY PRISON", 2804, 860 }, { "WESTBROOK", -2900, 700 }, { "NORTHRIDGE", -600, 3000 },
	{ "SUNFIELD", 4200, 2400 }, { "EASTVALE", 4830, 0 }, { "BAYWOOD", 1750, -2400 }, { "VINEYARDS", 900, -3400 }, { "FARMS", -2400, 2200 },
}

local function flat(v)
	return V(v.X, 0, v.Z)
end

function M.plan()
	local shared = ReplicatedStorage.Shared:Clone() -- fresh: Studio keeps old copies of required modules
	shared.Parent = game:GetService("ServerStorage")
	local Graph = require(shared.Traffic.RoadGraph)
	local g = Graph.fromTag("RoadNode")
	shared:Destroy()
	local Trips = require(ServerScriptService.Server.Util.Trips:Clone())
	Trips.init(g, nil)
	local ways = {}
	for i, p in M.PLACES do
		local at, best, bd = V(p[2], 0, p[3]), nil, math.huge
		for _, id in g.ids do
			local n = g.nodes[id]
			if n.kind == "lane" or n.kind == "entry" then
				local d = flat(n.pos - at).Magnitude
				if d < bd then
					best, bd = id, d
				end
			end
		end
		ways[i] = { node = best, way = Trips.solve(best), at = at }
		task.wait()
	end
	local index = {}
	for i, id in g.ids do
		index[id] = i - 1
	end
	local signs = {}
	local n = 0
	for _, id in g.ids do
		local node = g.nodes[id]
		if not node.approach or node.speedLimit < 40 or #g.into[id] == 0 then
			continue
		end
		local into = g.into[id][1]
		local dir = flat(into.dir).Unit
		-- The nearest place each way out leads to.
		local best = {}
		for i, w in ways do
			local far = flat(w.at - node.pos).Magnitude
			if far < 380 or far > 4600 then
				continue
			end
			local at, heading = id, dir
			for _ = 1, 9 do
				local list = g.out[at]
				local e = list and list[buffer.readu8(w.way, index[at])]
				if not e then
					heading = nil
					break
				end
				at = e.to
				heading = flat(e.dir).Unit
				local k = g.nodes[at].kind
				if k ~= "turn" and (g.nodes[at].pos - node.pos).Magnitude > 45 then
					break
				end
			end
			if heading then
				local s = heading:Dot(V(-dir.Z, 0, dir.X))
				local f = heading:Dot(dir)
				local turn = if f > 0.75 then "S" elseif s > 0.4 then "R" elseif s < -0.4 then "L" else nil
				if turn then
					local list = best[turn] or {}
					best[turn] = list
					table.insert(list, { name = M.PLACES[i][1], far = far })
				end
			end
		end
		local rows, ways2 = {}, 0
		for _, turn in { "S", "L", "R" } do
			local list = best[turn]
			if list then
				ways2 += 1
				table.sort(list, function(a, b)
					return a.far < b.far
				end)
				table.insert(rows, { turn = turn, name = list[1].name, far = list[1].far })
			end
		end
		if ways2 >= 2 then
			table.insert(signs, { stop = id, pos = node.pos, dir = dir, rows = rows, rank = ways2 * 10 + rows[1].far * 0.0001 })
		end
		n += 1
		if n % 60 == 0 then
			task.wait()
		end
	end
	return signs, g
end

local BOARD, INK, POST = Color3.fromRGB(14, 92, 98), Color3.fromRGB(245, 248, 248), Color3.fromRGB(52, 56, 62)

local function part(parent, size, cf, color)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Parent = parent
	return p
end

function M.build()
	local signs = M.plan()
	local map = Workspace.Map
	local old = map:FindFirstChild("Guide")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Guide"
	table.sort(signs, function(a, b)
		return if a.rank ~= b.rank then a.rank > b.rank else a.stop < b.stop
	end)
	local placed = {}
	local names = {}
	for _, s in signs do
		local ok = true
		for _, q in placed do
			local d = (q.at - s.pos).Magnitude
			if d < 110 or (d < M.GAP and q.dir:Dot(s.dir) > 0.5) then
				ok = false
				break
			end
		end
		if not ok then
			continue
		end
		local right = V(-s.dir.Z, 0, s.dir.X)
		-- A free spot at the kerb, some way before the line.
		local spot
		for back = 52, 100, 6 do
			local from = s.pos - s.dir * back
			for out = 4, 34, 1 do
				local p = from + right * out
				local hit = Workspace:Raycast(p + V(0, 1.6, 0), V(0, -3, 0))
				if hit and hit.Position.Y > s.pos.Y + 0.28 and hit.Position.Y < s.pos.Y + 1.2 then
					local at = hit.Position + right * 2
					local free = true
					for _, b in Workspace:GetPartBoundsInBox(CFrame.lookAt(at + V(0, 10, 0), at + V(0, 10, 0) + s.dir), V(5, 17, 9)) do
						if b.Position.Y - b.Size.Y / 2 > s.pos.Y - 0.5 and b.Size.Magnitude > 1.5 and b.Size.Magnitude < 70 then
							free = false
							break
						end
					end
					if free then
						spot = at
					end
					break
				end
			end
			if spot then
				break
			end
		end
		if not spot then
			continue
		end
		local model = Instance.new("Model")
		model.Name = "GuideSign"
		local h = #s.rows * 2.5 + 0.5
		-- A mast at the kerb with the board over the lane, clear of the trees; `face` looks at the drivers.
		local face = CFrame.lookAt(spot, spot - s.dir)
		local top = 16.5 + h
		local post = part(model, V(0.8, top + 0.4, 0.8), face * CFrame.new(0, top / 2, 0.45), POST)
		post.Name = "Post"
		post.CanCollide = true
		part(model, V(1.8, 0.8, 1.8), face * CFrame.new(0, 0.4, 0.45), POST)
		for _, y in { top - 0.5, top - h + 0.9 } do
			part(model, V(19, 0.45, 0.45), face * CFrame.new(9.3, y, 0.45), POST)
		end
		local board = part(model, V(14.4, h, 0.3), face * CFrame.new(11.4, top - h / 2, 0), BOARD)
		board.Name = "Board"
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.35
		gui.MaxDistance = 420
		gui.Parent = board
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Position, frame.Size = UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -18)
		frame.Parent = gui
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness = INK, 5
		line.Parent = frame
		for i, row in s.rows do
			local y = (i - 1) * 100 + 1
			local arrow = Instance.new("TextLabel")
			arrow.BackgroundTransparency = 1
			arrow.Size, arrow.Position = UDim2.fromOffset(84, 84), UDim2.fromOffset(8, y + 7)
			arrow.Rotation = if row.turn == "S" then 0 elseif row.turn == "R" then 90 else -90
			arrow.Font, arrow.TextScaled, arrow.TextColor3 = Enum.Font.GothamBlack, true, INK
			arrow.Text = utf8.char(0x2191)
			arrow.Parent = frame
			local text = Instance.new("TextLabel")
			text.BackgroundTransparency = 1
			text.Size, text.Position = UDim2.new(1, -112, 0, 62), UDim2.fromOffset(104, y + 18)
			text.Font, text.TextScaled, text.TextColor3 = Enum.Font.GothamBold, true, INK
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.Text = row.name
			text.Parent = frame
			names[row.name] = (names[row.name] or 0) + 1
		end
		model.PrimaryPart = post
		model.Parent = folder
		table.insert(placed, { at = s.pos, dir = s.dir })
	end
	folder.Parent = map
	local list = {}
	for name, c in names do
		table.insert(list, `{name} {c}`)
	end
	table.sort(list)
	return `{#placed} signs of {#signs} possible: {table.concat(list, ", ")}`
end

return M
