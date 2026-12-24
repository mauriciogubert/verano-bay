-- Studio tool: a front door that shuts and windows that break for every safehouse on the map (SafeDoorService runs them).
--   require(game.ServerStorage.Tools.BuildSafeDoors:Clone()).kit()     once after Kit_Stores changed: publishes Kit.SV_Safehouse
--   require(game.ServerStorage.Tools.BuildSafeDoors:Clone()).build()   run after BuildStores; safe to run again
-- The first build after kit() also puts the new walls (openings without bars, glass or glass doors) in the houses.
-- Leaves in every Workspace.Map.Stores.safehouse_* a Model SafeDoor (tag SafeDoor; attributes Safehouse, Frame):
--   Door      HingeL / HingeR (anchored, turned by the server) with a Panel and its trim welded on
--   DoorPost  invisible, where the prompts go         LockLight  two strips over the door
--   Window    one per pane (tag SafeWindow): Pane, Shard...; attributes Target (what WeaponService calls), X (across the front), Entry
-- Everything stays within the front wall: the ground beside the house belongs to the garages (BuildSafeGarages).
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local FRONT = -20.45 -- the middle of the front wall, in the house's own space
local GLASS = -20.65
local SHELL = { "trim", "paint", "inside", "neon" } -- the layers that changed with the openings
local M = {}

function M.kit()
	local Tools = ServerStorage.Tools
	local MK = require(Tools.MeshKit:Clone())
	require(Tools.Kit_Stores:Clone()).build("SV_Safehouse", MK):finish()
	return "Kit.SV_Safehouse published"
end

local function part(parent, name, size, cf, color, material, class)
	local p = Instance.new(class or "Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Drawn only: nothing bumps into it and bullets go through.
local function thin(p)
	p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
	return p
end

-- One leaf, hinged on side s (-1 left, 1 right), reaching to the middle.
local function leaf(door, at, s)
	local hinge = thin(part(door, if s < 0 then "HingeL" else "HingeR", V(0.2, 9.6, 0.2), at * CF(s * 3.75, 5.35, FRONT), "#23262b"))
	hinge.Transparency = 1
	local function hang(name, w, h, d, x, y, z, color, material)
		local p = part(door, name, V(w, h, d), hinge.CFrame * CF(-s * x, y, z), color, material)
		if name ~= "Panel" then
			thin(p)
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = hinge, p, p
		p.Anchored, p.Massless = false, true
	end
	hang("Panel", 3.7, 9.6, 0.34, 1.87, 0, 0, "#33463f", Enum.Material.Metal)
	for _, z in { -0.2, 0.2 } do
		for _, y in { -2.55, 2.1 } do
			hang("Inset", 2.7, if y < 0 then 3.2 else 4.6, 0.08, 1.87, y, z, "#3d544b", Enum.Material.Metal)
		end
		hang("Kick", 3.5, 0.8, 0.1, 1.87, -4.3, z, "#8b8f98", Enum.Material.Metal)
		hang("Handle", 0.22, 2, 0.22, 3.3, -0.6, z * 2, "#c9ccd2", Enum.Material.Metal)
	end
end

-- What is left in the frame of a broken pane: x, y from its middle, width, height; upside down along the top.
local TEETH = { { -2.3, -3.2, 0.8, 1.3 }, { -1.1, -3.2, 1.1, 0.6 }, { 2.2, -3.2, 1, 0.9 }, { 2.35, 3.2, 0.7, 1.4 }, { -1.9, 3.2, 1.4, 0.8 }, { 0.6, 3.2, 1, 0.5 } }

local function window(parent, at, x, entry)
	local w = Instance.new("Model")
	w.Name = "Window"
	local pane = part(w, "Pane", V(5.44, 6.4, 0.16), at * CF(x, 7.4, GLASS), "#bfe2f2", Enum.Material.Glass)
	pane.Transparency, pane.CastShadow = 0.72, false
	for _, t in TEETH do
		local up = if t[2] < 0 then 1 else -1
		local cf = pane.CFrame * CF(t[1], t[2] + up * t[4] / 2, 0) * ANG(0, rad(90), 0) * ANG(if up > 0 then 0 else rad(180), 0, 0)
		thin(part(w, "Shard", V(0.12, t[4], t[3]), cf, "#d5eef8", Enum.Material.Glass, "WedgePart")).Transparency = 1
	end
	w:SetAttribute("Target", "SafeWindow")
	w:SetAttribute("X", x)
	w:SetAttribute("Entry", entry)
	CollectionService:AddTag(w, "SafeWindow")
	w.Parent = parent
end

-- The house's walls from the kit, where they are still the old ones: same place, same look.
local function reshell(house, kit, at)
	local changed = false
	for _, name in SHELL do
		local old, new = house:FindFirstChild(name), kit:FindFirstChild(name)
		if old and new and old.MeshId ~= new.MeshId then
			local copy = new:Clone()
			copy.CFrame = at * kit:GetPivot():ToObjectSpace(new.CFrame)
			copy.Material, copy.MaterialVariant, copy.Color = old.Material, old.MaterialVariant, old.Color
			copy.Parent = house
			old:Destroy()
			changed = true
		end
	end
	local clear = house:FindFirstChild("clear") -- the old panes and glass doors
	if clear then
		clear:Destroy()
	end
	return changed
end

function M.build()
	local kit = ServerStorage.Kit:FindFirstChild("SV_Safehouse")
	if kit == nil or kit:FindFirstChild("clear") then
		return "Kit.SV_Safehouse still has its bars and glass doors: run kit() first"
	end
	local built, shells = 0, 0
	for _, f in Workspace.Map.Stores:GetChildren() do
		local house, bed = f:FindFirstChild("SV_Safehouse"), f:FindFirstChild("SafehouseBed")
		if house == nil or bed == nil then
			continue
		end
		local old = f:FindFirstChild("SafeDoor")
		if old then
			old:Destroy()
		end
		local at = house:GetPivot()
		if reshell(house, kit, at) then
			shells += 1
		end
		local root = Instance.new("Model")
		root.Name = "SafeDoor"
		root:SetAttribute("Safehouse", bed:GetAttribute("Safehouse"))
		root:SetAttribute("Frame", at)
		local door = Instance.new("Model")
		door.Name = "Door"
		for _, s in { -1, 1 } do
			leaf(door, at, s)
		end
		door.Parent = root
		local post = thin(part(root, "DoorPost", V(2, 4, 1), at * CF(0, 4.5, FRONT), "#ffffff"))
		post.Transparency = 1
		local subject = Instance.new("ObjectValue")
		subject.Name, subject.Value, subject.Parent = "Subject", door, post
		for _, z in { FRONT - 0.8, FRONT + 0.8 } do
			thin(part(root, "LockLight", V(1.8, 0.2, 0.12), at * CF(0, 10.4, z), "#46e08a", Enum.Material.Neon))
		end
		-- The left pair has the television behind it: officers come in on the right.
		for _, x in { -17.875, -12.125, 12.125, 17.875 } do
			window(root, at, x, x > 0)
		end
		CollectionService:AddTag(root, "SafeDoor")
		root.Parent = f
		built += 1
	end
	return `{built} safehouses with doors and windows, {shells} with new walls`
end

return M
