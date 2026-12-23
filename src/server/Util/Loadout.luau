--!strict
-- What an armed NPC carries and wears: a gun in the right hand (the same models players hold) and a vest or helmet
-- (WornGear), by kit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunModels = require(ReplicatedStorage.Shared.Config.GunModels)
local Stance = require(ReplicatedStorage.Shared.Anim.Stance)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local WornGear = require(script.Parent.WornGear)

local Loadout = {}

Loadout.KITS = {
	officer = { guns = { "P9" }, worn = {} },
	patrol = { guns = { "P9", "P9", "R12" }, worn = { armor = "vest1" } },
	swat = { guns = { "K7", "MX", "R12" }, worn = { armor = "vest2", helmet = "helmet2" } },
	soldier = { guns = { "K7" }, worn = { armor = "vest2", helmet = "helmet2" } },
} :: { [string]: { guns: { string }, worn: { [string]: string } } }

function Loadout.arm(rig: Model, id: string)
	local old = rig:FindFirstChild("HeldGun")
	if old then
		old:Destroy()
	end
	local arm = rig:FindFirstChild("Right Arm")
	local shape, def = (GunModels :: any)[id], (Weapons.list :: any)[id]
	if arm == nil or not arm:IsA("BasePart") or shape == nil or def == nil then
		return
	end
	local gun = Instance.new("Model")
	gun.Name = "HeldGun"
	gun:SetAttribute("WeaponId", id)
	local scale = def.size.Z / shape.length
	-- Where a Tool's handle would sit in this hand; a long gun rides on the arm so the left hand reaches it.
	local handle = if Stance.isLong(def.class) then Stance.npcGun(def.size) else Stance.handAlong(def.size)
	for _, box in shape.boxes do
		local part = Instance.new("Part")
		part.Name = box.name
		part.Size = box.size * scale
		part.Color = box.color
		part.Material = if box.neon then Enum.Material.Neon else Enum.Material.Metal
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Anchored = false
		local weld = Instance.new("Weld")
		weld.Part0 = arm
		weld.Part1 = part
		weld.C0 = handle * CFrame.new(box.pos * scale) * CFrame.Angles(math.rad(box.pitch), 0, 0)
		weld.Parent = part
		part.Parent = gun
	end
	local muzzle = Instance.new("Attachment")
	muzzle.Name = "GunMuzzle"
	muzzle.CFrame = handle * CFrame.new(0, 0.15, -def.size.Z / 2)
	muzzle.Parent = arm
	gun.Parent = rig
end

function Loadout.kit(rig: Model, name: string)
	local kit = Loadout.KITS[name] or Loadout.KITS.officer
	Loadout.arm(rig, kit.guns[math.random(1, #kit.guns)])
	if next(kit.worn) then
		WornGear.apply(rig, kit.worn)
	end
	rig:SetAttribute("Kit", name)
end

-- Where its shots come from.
function Loadout.muzzle(rig: Model): Vector3?
	local arm = rig:FindFirstChild("Right Arm")
	local at = arm and arm:FindFirstChild("GunMuzzle")
	if at and at:IsA("Attachment") then
		return at.WorldPosition
	end
	local head = rig:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position else nil
end

return Loadout
