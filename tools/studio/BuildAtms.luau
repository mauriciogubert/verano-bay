-- Studio tool: cash machines on the walls of shops, all over the city.
--   require(game.ServerStorage.Tools.BuildAtms:Clone()).build()       run after BuildStores; safe to run again
-- Each is a clone of Kit.AT_Atm in Workspace.Map.Atms with an invisible marker (tag Atm, BankService, blip "atm").
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF = Vector3.new, CFrame.new
local M = {}

function M.kit(MK)
	local K = MK.new("AT_Atm")
	K:layer("body")
	K:color("#1d3f73")
	K:box(0, 0, 0, 3.4, 0.5, 2, { skip = "" })
	K:box(0, 0.5, 0.1, 3.2, 2.5, 1.8)
	K:box(0, 3, 0.35, 3.2, 3.2, 1.3)
	K:color("#16305a")
	K:box(-1.62, 0.5, -0.05, 0.16, 6.1, 1.9)
	K:box(1.62, 0.5, -0.05, 0.16, 6.1, 1.9)
	K:layer("trim")
	K:color("#c9ced8")
	K:box(0, 2.95, -0.55, 3, 0.12, 0.75, { bottom = true })
	K:color("#aeb5c2")
	K:box(0, 3.35, -0.36, 2.5, 1.95, 0.12)
	K:color("#22252c")
	K:box(-0.45, 3.07, -0.6, 1.1, 0.06, 0.5)
	K:box(0.85, 3.7, -0.44, 0.5, 0.1, 0.08)
	K:box(0.85, 4.3, -0.44, 0.5, 0.34, 0.08)
	K:box(0, 1.75, -0.83, 1.7, 0.16, 0.06)
	K:color("#e9edf4")
	for i = 0, 2 do
		for j = 0, 3 do
			K:box(-0.77 + i * 0.32, 3.13, -0.78 + j * 0.13, 0.24, 0.04, 0.09)
		end
	end
	K:layer("neon")
	K:color("#66e6b0")
	K:box(-0.35, 3.62, -0.44, 1.55, 1.3, 0.08)
	K:color("#3fd07f")
	K:box(0, 6.25, -0.35, 3.0, 0.85, 1.5, { bottom = true })
	K:layer("ink")
	K:sign("CASH", 0, 6.68, -1.12, 2.7, 0.66, "f", { ink = "#0c2b1c" })
	K:sign("PAY IN\nHERE", -0.35, 4.27, -0.49, 1.4, 1, "f", { ink = "#0b3a2a" })
	K.collide = { body = "box", trim = "none", neon = "none", ink = "none" }
	return K
end

-- The wall beside a shop's door, or nil: flat, upright, with free ground in front of it. loose: a window will do.
local function wallAt(front, side, out, right, loose)
	local from = front.Position + out * 12 + right * side
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {}
	local spots = {}
	for _, dx in { -1.7, 0, 1.7 } do
		for _, dy in { -1.5, 3 } do
			local hit = Workspace:Raycast(from + right * dx + V(0, dy, 0), -out * 40, params)
			if hit == nil or hit.Normal:Dot(out) < 0.9 or (not loose and (hit.Instance.Transparency > 0.4 or hit.Material == Enum.Material.Glass)) then
				return nil
			end
			table.insert(spots, (hit.Position - from):Dot(out))
		end
	end
	local least, most = math.min(table.unpack(spots)), math.max(table.unpack(spots))
	if most - least > (if loose then 1.6 else 0.5) then
		return nil
	end
	local at = from + out * most
	local floor = Workspace:Raycast(at + out * 2.4 + V(0, 2, 0), V(0, -14, 0), params)
	local behind = Workspace:Raycast(at + out * 0.9 + V(0, 2, 0), V(0, -14, 0), params)
	if floor == nil or behind == nil or math.abs(floor.Position.Y - behind.Position.Y) > 0.6 then
		return nil
	end
	local stand = V(at.X, behind.Position.Y, at.Z) + out * 1
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { Workspace.Terrain }
	local box = CFrame.lookAt(stand, stand + out)
	for _, p in Workspace:GetPartBoundsInBox(box * CF(0, 4.2, -2.4), V(4.4, 6.4, 5.6), overlap) do
		if p.Transparency < 0.95 and p.Position.Y > behind.Position.Y + 0.6 and p.Size.Magnitude < 22 then
			return nil
		end
	end
	return box
end

function M.build()
	local MK = require(ServerStorage.Tools.MeshKit:Clone())
	if not ServerStorage.Kit:FindFirstChild("AT_Atm") then
		M.kit(MK):finish()
	end
	local old = Workspace.Map:FindFirstChild("Atms")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Atms"
	folder.Parent = Workspace.Map
	local taken, misses = {}, {}
	for _, front in CollectionService:GetTagged("StoreFront") do
		local out = V(front.CFrame.LookVector.X, 0, front.CFrame.LookVector.Z).Unit
		local right = out:Cross(V(0, 1, 0))
		local near = false
		for _, p in taken do
			near = near or (p - front.Position).Magnitude < 260
		end
		if near then
			continue
		end
		local at
		for _, side in { 9, -9, 12, -12, 15, -15, 7, -7, 18, -18, 21, -21, 25, -25, 30, -30 } do
			at = wallAt(front, side, out, right)
			if at then
				break
			end
		end
		if at == nil then
			for _, side in { 13, -13, 16, -16, 10, -10, 19, -19, 22, -22, 26, -26, 7, -7 } do
				at = wallAt(front, side, out, right, true)
				if at then
					break
				end
			end
		end
		if at == nil then
			table.insert(misses, front:GetAttribute("Label"))
			continue
		end
		local model = ServerStorage.Kit.AT_Atm:Clone()
		model.Name = "Atm"
		model:PivotTo(at)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		model.Parent = folder
		local mark = Instance.new("Part")
		mark.Name = "AtmMark"
		mark.Size = V(2, 2, 1)
		mark.CFrame = at * CF(0, 4, -1.2)
		mark.Anchored, mark.CanCollide, mark.CanQuery, mark.CanTouch, mark.CastShadow = true, false, false, false, false
		mark.Transparency = 1
		local subject = Instance.new("ObjectValue")
		subject.Name, subject.Value, subject.Parent = "Subject", model:FindFirstChild("body"), mark
		mark.Parent = model
		CollectionService:AddTag(mark, "Atm")
		table.insert(taken, front.Position)
	end
	return #taken, table.concat(misses, "; ")
end

return M
