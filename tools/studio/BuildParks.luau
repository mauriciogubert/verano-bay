-- Studio tool: footpaths, squares, benches and lamps for the parks and courtyards (every part "Lawn" of the map).
-- Run after BuildDistricts; then BuildWalks (people stroll along the paths) and BuildLights.
--   require(game.ServerStorage.Tools.BuildParks:Clone()).build(require(game.ServerStorage.Tools.MeshKit:Clone()))
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")
local V = Vector3.new
local M = {}
local GRAVEL, EDGE, STONE = "#d9cba9", "#a89a80", "#c4b8a2"

local function lawns()
	local list = {}
	for _, d in Workspace.Map:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Lawn" and math.min(d.Size.X, d.Size.Z) > 60 and not d:FindFirstAncestor("HeistSites") then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a, b)
		return if a.Position.X ~= b.Position.X then a.Position.X < b.Position.X else a.Position.Z < b.Position.Z
	end)
	return list
end

local function curve(a, b, bend, n)
	local pts = {}
	local d = b - a
	local side = V(-d.Z, 0, d.X).Unit
	for i = 0, n do
		local t = i / n
		table.insert(pts, a + d * t + side * math.sin(t * math.pi * 2) * bend)
	end
	return pts
end

-- { lawn, big, paths = { { pts, w } }, ring = radius } in the lawn's own space, y = 0 on the grass.
function M.plan()
	local out = {}
	for _, lawn in lawns() do
		local a, b = lawn.Size.X / 2, lawn.Size.Z / 2
		local big = math.min(a, b) > 80
		local paths = {}
		local ring = if big then 21 else 9
		if big then
			local o = 14
			table.insert(paths, { pts = curve(V(-a - 9, 0, 0), V(-ring + 1, 0, 0), 6, 14), w = 10 })
			table.insert(paths, { pts = curve(V(a + 9, 0, 0), V(ring - 1, 0, 0), 6, 14), w = 10 })
			table.insert(paths, { pts = curve(V(0, 0, -b - 9), V(0, 0, -ring + 1), -5, 12), w = 10 })
			table.insert(paths, { pts = curve(V(0, 0, b + 9), V(0, 0, ring - 1), -5, 12), w = 10 })
			-- The way round, with rounded corners.
			local loop, r = {}, 30
			for c = 0, 3 do
				local sx, sz = if c == 0 or c == 3 then 1 else -1, if c < 2 then 1 else -1
				local mid = V(sx * (a - o - r), 0, sz * (b - o - r))
				for k = 0, 6 do
					local t = math.rad(c * 90 + k * 15)
					table.insert(loop, mid + V(math.cos(t), 0, math.sin(t)) * r)
				end
			end
			table.insert(loop, loop[1])
			table.insert(paths, { pts = loop, w = 7, loop = true })
		else
			local n = 16
			table.insert(paths, { pts = curve(V(-a - 9, 0, 0), V(-ring + 1, 0, 0), 5, n), w = 7 })
			table.insert(paths, { pts = curve(V(a + 9, 0, 0), V(ring - 1, 0, 0), 5, n), w = 7 })
			table.insert(paths, { pts = curve(V(0, 0, -b - 5), V(0, 0, -ring + 1), 0, 3), w = 6 })
			table.insert(paths, { pts = curve(V(0, 0, b + 5), V(0, 0, ring - 1), 0, 3), w = 6 })
		end
		local _, yaw = lawn.CFrame:ToOrientation()
		table.insert(out, {
			lawn = lawn, big = big, paths = paths, ring = ring, a = a, b = b,
			cf = CFrame.new(lawn.Position + V(0, lawn.Size.Y / 2, 0)) * CFrame.Angles(0, yaw, 0),
		})
	end
	return out
end

local function ribbon(K, pts, w, y, color, closed)
	local n = #pts
	local L, R = {}, {}
	for i, p in pts do
		local a = if i > 1 then pts[i - 1] elseif closed then pts[n - 1] else p
		local b = if i < n then pts[i + 1] elseif closed then pts[2] else p
		local d = (b - a).Unit
		local s = V(-d.Z, 0, d.X) * w / 2
		L[i], R[i] = p - s + V(0, y, 0), p + s + V(0, y, 0)
	end
	for i = 1, n - 1 do
		local n1 = (R[i] - L[i]):Cross(L[i + 1] - L[i])
		if n1.Y > 0 then
			K:quad(L[i], R[i], R[i + 1], L[i + 1], color)
		else
			K:quad(L[i], L[i + 1], R[i + 1], R[i], color)
		end
	end
end

local function disc(K, r, y, color)
	local n = 20
	for i = 0, n - 1 do
		local t, u = i / n * 2 * math.pi, (i + 1) / n * 2 * math.pi
		K:tri(V(0, y, 0), V(math.cos(u) * r, y, math.sin(u) * r), V(math.cos(t) * r, y, math.sin(t) * r), color)
	end
end

local function toPath(plan, p)
	local best = p.Magnitude - plan.ring
	for _, path in plan.paths do
		for i = 2, #path.pts do
			local a, b = path.pts[i - 1], path.pts[i]
			local d = b - a
			local t = math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1)
			best = math.min(best, (p - a - d * t).Magnitude - path.w / 2)
		end
	end
	return best
end

function M.build(MK)
	local kit = ServerStorage.Kit
	local old = Workspace.Map:FindFirstChild("Parks")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Parks"
	folder.Parent = Workspace.Map
	local rng = Random.new(41)
	local made = {}
	local moved, count, props = 0, 0, 0
	for index, plan in M.plan() do
		count += 1
		local group = Instance.new("Folder")
		group.Name = `Park{index}`
		-- One mesh per shape of park.
		local key = `PK_Paths{math.floor(plan.a * 2 + 0.5)}x{math.floor(plan.b * 2 + 0.5)}`
		if not made[key] then
			local K = MK.new(key)
			K:size(plan.a * 2 + 20, plan.b * 2 + 20, 0.2)
			K:layer("trim")
			for i, path in plan.paths do
				ribbon(K, path.pts, path.w + 1.6, 0.05 + i * 0.004, EDGE, path.loop)
			end
			disc(K, plan.ring + 0.8, 0.045, EDGE)
			for i, path in plan.paths do
				ribbon(K, path.pts, path.w, 0.12 + i * 0.006, GRAVEL, path.loop)
			end
			disc(K, plan.ring, 0.17, STONE)
			disc(K, plan.ring * 0.72, 0.2, GRAVEL)
			K:finish()
			made[key] = true
		end
		local mesh = kit[key]:Clone()
		mesh:PivotTo(plan.cf)
		for _, p in mesh:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			end
		end
		mesh.Parent = group
		-- What stands in the way goes; ponds, playgrounds and the like get a quarter of the park each.
		local yards = plan.lawn.Parent
		local features = {}
		local function each(fn)
			for _, m in yards:GetChildren() do
				if m ~= plan.lawn and m.Name ~= "Lawn" and m:IsA("PVInstance") and not table.find(features, m) then
					local p = plan.cf:PointToObjectSpace(m:GetPivot().Position)
					if math.abs(p.X) < plan.a + 8 and math.abs(p.Z) < plan.b + 8 then
						fn(m, V(p.X, 0, p.Z))
					end
				end
			end
		end
		if plan.big then
			each(function(m)
				if m.Name:find("^PK_") or m.Name:find("^LS_") then
					table.insert(features, m)
				end
			end)
		end
		each(function(m, p)
			if not m.Name:find("^NB_") and not m.Name:find("^PD_") and toPath(plan, p) < (if m.Name:find("^SX_") or m.Name:find("^LS_") then 5 else 2.2) then
				m:Destroy()
				moved += 1
			end
		end)
		local function place(name, at, yaw)
			local k = kit:FindFirstChild(name)
			if k then
				local c = k:Clone()
				c:PivotTo(plan.cf * CFrame.new(at) * CFrame.Angles(0, yaw, 0))
				c.Parent = group
				props += 1
			end
			return k ~= nil
		end
		local function clearing(at, r)
			each(function(m, p)
				if not m.Name:find("^NB_") and not m.Name:find("^PD_") and (p - at).Magnitude < r then
					m:Destroy()
					moved += 1
				end
			end)
		end
		if plan.big then
			local function take(name)
				for i, m in features do
					if m.Name == name then
						return table.remove(features, i)
					end
				end
				return nil
			end
			-- Moves something that was here already, or brings a new one. It shrinks to fit its place.
			local function set(name, at, yaw, room)
				local m = take(name)
				if m == nil then
					if not kit:FindFirstChild(name) then
						return
					end
					m = kit[name]:Clone()
					m.Parent = group
				end
				local k = kit:FindFirstChild(name)
				local w, d = k:GetAttribute("W") or 40, k:GetAttribute("D") or 40
				if yaw ~= 0 then
					w, d = d, w
				end
				local scale = math.min(1, room.X / w, room.Z / d)
				if m:IsA("Model") then
					m:ScaleTo(scale)
				elseif m:IsA("BasePart") then
					-- A kit of one mesh was placed as the bare part: find the ground again from the kit.
					local mesh1 = k:FindFirstChildWhichIsA("MeshPart")
					local rel = k:GetPivot():ToObjectSpace(mesh1.CFrame)
					m.Size = mesh1.Size * scale
					m.PivotOffset = CFrame.new()
					m.CFrame = plan.cf * CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.new(rel.Position * scale) * rel.Rotation
					props += 1
					return
				end
				m:PivotTo(plan.cf * CFrame.new(at) * CFrame.Angles(0, yaw, 0))
				props += 1
			end
			local statue = take("PK_Statue")
			if statue then
				statue:PivotTo(plan.cf)
			else
				set("PK_Fountain", V(0, 0, 0), 0, V(27, 0, 27))
			end
			local qx, qz = (plan.a - 14) / 2 + 2, (plan.b - 14) / 2 + 2
			local room = V(plan.a - 30, 0, plan.b - 32)
			local spots = { V(qx, 0, -qz), V(-qx, 0, -qz), V(-qx, 0, qz), V(qx, 0, qz) }
			local court = false
			for _, m in features do
				court = court or m.Name == "LS_Court"
			end
			local names = { "LS_Playground", "PK_Gazebo", if court then "LS_Court" else "PK_Picnic", "PK_Pond" }
			for i, at in spots do
				local name = names[i]
				if name == "PK_Picnic" then
					for k = 0, 3 do
						local t = k * math.pi / 2 + 0.5
						place("ST_Cafe", at + V(math.cos(t) * 17, 0, math.sin(t) * 13), t)
					end
				else
					clearing(at, if name == "PK_Gazebo" then 18 elseif name == "PK_Pond" then math.min(room.X, room.Z) * 0.62 else 36)
					set(name, at, if name == "LS_Court" then math.pi / 2 else 0, room)
				end
			end
			for _, m in features do -- more than there is room for
				m:Destroy()
				moved += 1
			end
			for i = 0, 7 do -- benches round the square
				if i % 2 == 1 then
					local t = i * math.pi / 4
					place("ST_Bench", V(math.cos(t), 0, math.sin(t)) * (plan.ring - 3), -t + math.pi / 2)
				end
			end
		else
			place("SX_TreeLights", V(0, 0, 0), 0)
		end
		-- Lamps, benches and bins beside the paths.
		for i, path in plan.paths do
			local step, carry, k = 26, 13, i
			for j = 2, #path.pts do
				local a, b = path.pts[j - 1], path.pts[j]
				local d = b - a
				local len = d.Magnitude
				d = d.Unit
				while carry < len do
					local p = a + d * carry
					if math.abs(p.X) < plan.a and math.abs(p.Z) < plan.b and p.Magnitude > plan.ring + 5 then
						local side = if k % 2 == 0 then 1 else -1
						local out = V(-d.Z, 0, d.X) * side
						local what = if k % 3 == 0 then "ST_Bench" elseif k % 3 == 1 then "ST_LampPark" else (if k % 6 == 2 then "TR_Flowers" else "ST_Bin")
						local at = p + out * (path.w / 2 + (if what == "ST_Bench" then 2.6 else 1.8))
						if toPath(plan, at) > 1.1 then
							place(what, at, math.atan2(out.X, out.Z))
						end
					end
					k += 1
					carry += step
				end
				carry -= len
			end
		end
		group.Parent = folder
		task.wait()
	end
	return `{count} parks, {props} props, {moved} things cleared off the paths`
end

return M
