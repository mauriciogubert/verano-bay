-- Studio tool: the clusters of tiny cubes that fire, smoke and explosions are made of. One MeshPart is a whole
-- handful of cubes, so thousands of voxels cost a few hundred parts. Writes ReplicatedStorage.Assets.Voxels:
--   Hot1..3 / Smoke1..3   12 cubes in a ball one stud across;  HotMany / SmokeMany   34 smaller cubes;  HotFine / SmokeFine 84 tiny ones
--   require(game.ServerStorage.Tools.BuildVoxels:Clone()).build(require(game.ServerStorage.Tools.MeshKit:Clone()))
local M = {}

local HOT = { "#ffffff", "#fff0d8", "#ffe0b4", "#ffd29a" } -- multiplied by the part's colour
local SMOKE = { "#ffffff", "#e6e6ea", "#cfcfd4", "#b9b9bf" }

function M.build(MK, only)
	local rng = Random.new(11)
	local assets = game:GetService("ReplicatedStorage").Assets
	local old = assets:FindFirstChild("Voxels")
	local folder = Instance.new("Folder")
	folder.Name = "Voxels"
	local function make(name, count, lo, hi, colors)
		if only and old and not name:find(only) and old:FindFirstChild(name) then
			old[name].Parent = folder -- unchanged
			return count
		end
		local K = MK.new("VX_" .. name)
		K:layer("paint")
		K.collide = { paint = "none" }
		local spots = {}
		local tries = 0
		while #spots < count and tries < 4000 do
			tries += 1
			local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
			if dir.Magnitude > 0.05 and dir.Magnitude < 1 then
				local s = rng:NextNumber(lo, hi)
				local p = dir * (0.5 - s * 0.5)
				local clear = true
				for _, q in spots do
					if (q[1] - p).Magnitude < (q[2] + s) * 0.52 then
						clear = false
					end
				end
				if clear then
					table.insert(spots, { p, s })
				end
			end
		end
		for i, q in spots do
			K:color(colors[(i - 1) % #colors + 1])
			K:box(q[1].X, q[1].Y - q[2] / 2, q[1].Z, q[2], q[2], q[2], { bottom = true })
		end
		local model = K:finish()
		local part = model:FindFirstChildWhichIsA("MeshPart")
		part.Name = name
		part:SetAttribute("Cubes", #spots)
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		part.Material = if name:find("^Hot") then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Parent = folder
		model:Destroy()
		return #spots
	end
	local out = {}
	for i = 1, 3 do
		table.insert(out, make("Hot" .. i, 12, 0.15, 0.25, HOT))
		table.insert(out, make("Smoke" .. i, 12, 0.15, 0.25, SMOKE))
	end
	table.insert(out, make("HotMany", 34, 0.085, 0.15, HOT))
	table.insert(out, make("SmokeMany", 34, 0.085, 0.15, SMOKE))
	table.insert(out, make("HotFine", 84, 0.05, 0.095, HOT))
	table.insert(out, make("SmokeFine", 84, 0.05, 0.095, SMOKE))
	if old then
		old:Destroy()
	end
	folder.Parent = assets
	return table.concat(out, ",")
end

return M
