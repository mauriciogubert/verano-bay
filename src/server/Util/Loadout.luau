--!strict
-- What an armed NPC carries and wears: a gun in the right hand (the same models players hold) and a vest or helmet
-- (WornGear), by kit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stance = require(ReplicatedStorage.Shared.Anim.Stance)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local WornGear = require(game:GetService("ReplicatedStorage").Shared.Util.WornGear)

local Loadout = {}

Loadout.KITS = {
	officer = { guns = { "P9", "BR9" }, worn = { vest = "vest1" } },
	patrol = { guns = { "P9", "M4", "R12" }, worn = { vest = "vest5", legs = "legs1" } },
	swat = {
		guns = { "M4", "MX", "BEN", "G36" },
		worn = { vest = "vest2", helmet = "helmet6", arms = "arms2", legs = "legs2" },
	},
	soldier = {
		guns = { "M4", "SCAR", "M249" },
		worn = { vest = "vest9", helmet = "helmet2", arms = "arms2", legs = "legs2" },
	},
} :: { [string]: { guns: { string }, worn: { [string]: string } } }

function Loadout.arm(rig: Model, id: string)
	local old = rig:FindFirstChild("HeldGun")
	if old then
		old:Destroy()
	end
	local arm = rig:FindFirstChild("Right Arm")
	local def = (Weapons.list :: any)[id]
	local skin = (ReplicatedStorage :: any).Assets.Weapons:FindFirstChild(id)
	if arm == nil or not arm:IsA("BasePart") or skin == nil or def == nil then
		return
	end
	local gun = Instance.new("Model")
	gun.Name = "HeldGun"
	gun:SetAttribute("WeaponId", id)
	-- Where a Tool's handle would sit in this hand; a long gun rides on the arm so the left hand reaches it.
	local handle = if Stance.isLong(def.class) then Stance.npcGun(def.size) else Stance.handAlong(def.size)
	for _, source in skin:GetChildren() do
		if not source:IsA("BasePart") then
			continue
		end
		local part = source:Clone()
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		local weld = Instance.new("Weld")
		weld.Part0 = arm
		weld.Part1 = part
		weld.C0 = handle * skin.WorldPivot:ToObjectSpace(source.CFrame)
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
