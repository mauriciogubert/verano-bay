--!strict
-- BakeDents (Edit only): makes the crashed versions of every car body with Crumple.dent and uploads them as meshes, so
-- a crash looks the same in every client without the EditableMesh API. For each car in ReplicatedStorage.Assets.Vehicles:
-- Paint, Trim and Lights with the front or the rear crushed, Paint and Trim with the left or right side bowled in.
-- They go to ReplicatedStorage.Assets.Dented.<car>.<part>_<zone>, MeshParts with an "Offset" attribute (how far the
-- part's centre moved, in the part's own space). Existing ones are kept: delete a car's folder to bake it again.
--   require(ServerStorage.Tools.BakeDents:Clone())(workers, seconds)  -> made, left, first error
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LEVEL = 0.85
local ZONES: { [string]: { string } } = {
	Paint = { "Front", "Rear", "Left", "Right" },
	Trim = { "Front", "Rear", "Left", "Right" },
	Lights = { "Front", "Rear" },
	Glass = { "Front", "Rear", "Left", "Right" },
}

return function(workers: number, seconds: number): (number, number, string?)
	local Crumple = (require :: any)(ReplicatedStorage.Shared.Vehicles.Crumple:Clone())
	local assets = ReplicatedStorage:FindFirstChild("Assets") :: Instance
	local out = assets:FindFirstChild("Dented") or Instance.new("Folder")
	out.Name = "Dented"
	out.Parent = assets
	local jobs = {}
	for index, car in (assets :: any).Vehicles:GetChildren() do
		local folder = out:FindFirstChild(car.Name) or Instance.new("Folder")
		folder.Name = car.Name
		folder.Parent = out
		local seed = folder:GetAttribute("Seed") or 11 + index * 7
		folder:SetAttribute("Seed", seed) -- CrumpleController moves the loose parts with the same dent
		local cf, size = car:GetBoundingBox()
		for name, zones in ZONES do
			local part = car:FindFirstChild(name)
			if part and part:IsA("MeshPart") then
				for _, zone in zones do
					if not folder:FindFirstChild(name .. "_" .. zone) then
						table.insert(jobs, { part = part, rel = cf:ToObjectSpace(part.CFrame), size = size, zone = zone, folder = folder, seed = seed, car = car.Name })
					end
				end
			end
		end
	end
	local total, made, nextJob = #jobs, 0, 0
	local failure: string? = nil
	local running = 0
	local stopAt = os.clock() + seconds
	for _ = 1, workers do
		running += 1
		task.spawn(function()
			while os.clock() < stopAt do
				nextJob += 1
				local job = jobs[nextJob]
				if job == nil then
					break
				end
				local ok, err = pcall(function()
					local part, rel, size = job.part :: MeshPart, job.rel :: CFrame, job.size :: Vector3
					local mesh = AssetService:CreateEditableMeshAsync(Content.fromUri(part.MeshId), { FixedSize = true })
					local scale = part.Size / part.MeshSize
					local state = Crumple.new()
					state[job.zone] = LEVEL
					state.Top = 0.1
					local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
					for _, id in mesh:GetVertices() do
						local v = rel:PointToWorldSpace(mesh:GetPosition(id) * scale)
						local moved = Vector3.new(Crumple.dent(v.X, v.Y, v.Z, state, size.X / 2, size.Z / 2, 0.12 * size.Y, 0, job.seed))
						local at = rel:PointToObjectSpace(moved)
						mesh:SetPosition(id, at)
						lo, hi = lo:Min(at), hi:Max(at)
					end
					for _, normal in mesh:GetNormals() do
						mesh:ResetNormal(normal)
					end
					local content = AssetService:CreatePlatformContentAsync(mesh, Enum.AssetType.Mesh, { Name = `Verano {job.car} {part.Name} {job.zone}` })
					local id = string.match(content.Uri :: string, "%d+")
					local copy = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. id))
					copy.Name = part.Name .. "_" .. job.zone
					copy.Size = hi - lo
					copy:SetAttribute("Offset", (lo + hi) / 2)
					copy.Parent = job.folder
					mesh:Destroy()
				end)
				if ok then
					made += 1
				else
					local text = if type(err) == "table" then `{(err :: any).Code}: {(err :: any).Message}` else tostring(err)
					failure = failure or text
					if string.find(text, "Rate") or string.find(text, "429") then
						task.wait(8)
					end
				end
			end
			running -= 1
		end)
	end
	while running > 0 do
		task.wait(0.2)
	end
	return made, total - made, failure
end
