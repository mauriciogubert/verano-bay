--!strict
-- Load test (GAME_PROMPT Phase 2): N virtual players drive the road graph at city
-- speed, registered with Server.Util.PlayerPositions, so traffic spawns, promotes,
-- snapshots and despawns around them exactly as for real players. Clone into
-- ServerScriptService during a playtest:
--
--   local s = game.ServerStorage.Tools.LoadTest:Clone()
--   s:SetAttribute("Players", 30)
--   s.Parent = game.ServerScriptService
--
-- It reports the server heartbeat every 10 s as [LoadTest] lines and stores the
-- latest median, 5th percentile, and traffic stats as attributes on itself.
-- Destroy the clone to stop (virtual players are removed).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
local PlayerPositions = require(ServerScriptService.Server.Util.PlayerPositions)

local count = script:GetAttribute("Players")
local N = if type(count) == "number" then count else 30
local SPEED = 36

local graph = RoadGraph.fromTag("RoadNode")
local rng = Random.new(7)

type Walker = { edge: RoadGraph.Edge, progress: number, pos: Vector3, vel: Vector3 }
local walkers: { Walker } = {}

for i = 1, N do
	local edge = graph.edges[rng:NextInteger(1, #graph.edges)]
	local w: Walker = { edge = edge, progress = rng:NextNumber(0, edge.length), pos = edge.a, vel = Vector3.zero }
	table.insert(walkers, w)
	PlayerPositions.setVirtual(`load{i}`, function(): (Vector3, Vector3)
		return w.pos, w.vel
	end)
end

local rates: { number } = {}
local conn = RunService.Heartbeat:Connect(function(dt: number)
	table.insert(rates, 1 / math.max(dt, 1e-4))
	for _, w in walkers do
		w.progress += SPEED * dt
		while w.progress >= w.edge.length do
			w.progress -= w.edge.length
			local options = graph.out[w.edge.to]
			w.edge = options[rng:NextInteger(1, #options)]
		end
		w.pos = RoadGraph.pointOnEdge(w.edge, w.progress) + Vector3.new(0, 3, 0)
		w.vel = w.edge.dir * SPEED
	end
end)

script.Destroying:Connect(function()
	conn:Disconnect()
	for i = 1, N do
		PlayerPositions.setVirtual(`load{i}`, nil)
	end
	print("[LoadTest] stopped")
end)

print(`[LoadTest] {N} virtual players driving`)
local debugCall = game:GetService("ServerStorage"):FindFirstChild("DebugCall") :: BindableFunction?
while script.Parent do
	task.wait(10)
	if #rates == 0 then
		continue
	end
	table.sort(rates)
	local median = rates[#rates // 2 + 1]
	local p5 = rates[math.max(1, #rates // 20)]
	table.clear(rates)
	local statsText = ""
	if debugCall then
		local ok, stats = pcall(function()
			return debugCall:Invoke("TrafficService", "GetStats")
		end)
		if ok then
			statsText = ` logical {stats.logical} physical {stats.physical} cap {stats.cap} stuck {stats.stuckDespawns}`
		end
	end
	script:SetAttribute("MedianHz", median)
	script:SetAttribute("P5Hz", p5)
	script:SetAttribute("Stats", statsText)
	print(`[LoadTest] heartbeat median {math.round(median * 10) / 10} Hz, 5th pct {math.round(p5 * 10) / 10} Hz;{statsText}`)
end
