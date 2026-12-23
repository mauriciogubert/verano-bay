--!strict
-- Turns the forecourt of every Torque Bros into a working garage: a bay ("ModShop" part) with a glowing outline and a
-- wrench floating over it. Run again after BuildDistricts. Map.ModShops is made new every time.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Build = {}
local SIZE = Vector3.new(13, 8, 22)
local AT = CFrame.new(-13, 4.45, -24)
local GLOW = Color3.fromRGB(255, 176, 64)

function Build.build(): number
	local map = Workspace:FindFirstChild("Map") :: Instance
	local old = map:FindFirstChild("ModShops")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ModShops"
	local shown: { Vector3 } = {}
	local count = 0
	for _, shop in map:GetDescendants() do
		if shop.Name ~= "NB_AutoShop" or not shop:IsA("Model") then
			continue
		end
		count += 1
		local model = Instance.new("Model")
		model.Name = "Bay"
		local cf = shop:GetPivot() * AT
		local bay = Instance.new("Part")
		bay.Name = "Bay"
		bay.Size = SIZE
		bay.CFrame = cf
		bay.Transparency = 1
		bay.Anchored, bay.CanCollide, bay.CanQuery, bay.CanTouch = true, false, false, false
		local lonely = true
		for _, pos in shown do
			if (pos - cf.Position).Magnitude < 450 then
				lonely = false
				break
			end
		end
		if lonely then
			table.insert(shown, cf.Position)
			bay:SetAttribute("Blip", true)
		end
		CollectionService:AddTag(bay, "ModShop")
		bay.Parent = model
		model.PrimaryPart = bay
		local function strip(x: number, z: number, w: number, l: number)
			local p = Instance.new("Part")
			p.Name = "Glow"
			p.Size = Vector3.new(w, 0.12, l)
			p.CFrame = cf * CFrame.new(x, -SIZE.Y / 2 + 0.04, z)
			p.Material = Enum.Material.Neon
			p.Color = GLOW
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = model
		end
		-- Corners, like a parking bay's.
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				strip(sx * (SIZE.X / 2 - 1.4), sz * SIZE.Z / 2, 2.8, 0.3)
				strip(sx * SIZE.X / 2, sz * (SIZE.Z / 2 - 1.9), 0.3, 3.8)
			end
		end
		model.Parent = folder
	end
	folder.Parent = map
	return count
end

return Build
