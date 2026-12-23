--!strict
-- Worn gear on an R6 character: the models of ReplicatedStorage.Assets.Gear (built by Tools/Kit_Gear) welded to the limbs,
-- massless and without collision, rays or touch. Hair and hats that would poke through are hidden meanwhile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WornGear = {}

local FOLDER = "WornGear"
local HIDDEN = "HiddenByGear"

local LIMBS: { [string]: { string } } = {
	head = { "Head" },
	torso = { "Torso" },
	arms = { "Left Arm", "Right Arm" },
	legs = { "Left Leg", "Right Leg" },
}

-- What a piece hides, by the item id without its number; WHOLE: it closes over the whole head.
local HEAD = { Enum.AccessoryType.Hat, Enum.AccessoryType.Hair }
local FACE = { Enum.AccessoryType.Face, Enum.AccessoryType.Eyebrow, Enum.AccessoryType.Eyelash }
local WHOLE: { [string]: boolean } =
	{ mask1 = true, mask9 = true, helmet3 = true, helmet7 = true, helmet8 = true }

local function hides(id: string): { [Enum.AccessoryType]: boolean }
	local set: { [Enum.AccessoryType]: boolean } = {}
	local helmet, mask = string.sub(id, 1, 6) == "helmet", string.sub(id, 1, 4) == "mask"
	if helmet or WHOLE[id] then
		for _, kind in HEAD do
			set[kind] = true
		end
	end
	if mask or WHOLE[id] then
		for _, kind in FACE do
			set[kind] = true
		end
	end
	return set
end

local function hideAccessories(character: Model, worn: { [string]: string })
	local hide: { [Enum.AccessoryType]: boolean } = {}
	for _, id in worn do
		for kind in hides(id) do
			hide[kind] = true
		end
	end
	for _, accessory in character:GetChildren() do
		if not accessory:IsA("Accessory") then
			continue
		end
		local handle = accessory:FindFirstChild("Handle")
		if handle == nil or not handle:IsA("BasePart") then
			continue
		end
		local was = accessory:GetAttribute(HIDDEN)
		if hide[accessory.AccessoryType] and was == nil then
			accessory:SetAttribute(HIDDEN, handle.Transparency)
			handle.Transparency = 1
		elseif not hide[accessory.AccessoryType] and type(was) == "number" then
			handle.Transparency = was
			accessory:SetAttribute(HIDDEN, nil)
		end
	end
end

-- The Marketplace things a player wears are parts welded on by Outfit, marked with their Kind.
local PART_KIND = {
	Hat = Enum.AccessoryType.Hat,
	Hair = Enum.AccessoryType.Hair,
	Glasses = Enum.AccessoryType.Face,
	Beard = Enum.AccessoryType.Face,
}
local function hideParts(character: Model, worn: { [string]: string })
	local hide: { [Enum.AccessoryType]: boolean } = {}
	for _, id in worn do
		for kind in hides(id) do
			hide[kind] = true
		end
	end
	for _, part in character:GetChildren() do
		local kind = PART_KIND[part:GetAttribute("Kind")]
		if kind and part:IsA("BasePart") then
			local was = part:GetAttribute(HIDDEN)
			if hide[kind] and was == nil then
				part:SetAttribute(HIDDEN, part.Transparency)
				part.Transparency = 1
			elseif not hide[kind] and type(was) == "number" then
				part.Transparency = was
				part:SetAttribute(HIDDEN, nil)
			end
		end
	end
end

-- Whether nobody can tell who is behind these pieces (item ids).
function WornGear.hidesFace(worn: { [any]: string }): boolean
	for _, id in worn do
		if string.sub(id, 1, 4) == "mask" or WHOLE[id] then
			return true
		end
	end
	return false
end

-- After the clothes were changed underneath: hats and hair that must not poke through are hidden again.
function WornGear.refresh(character: Model, worn: { [string]: string })
	hideAccessories(character, worn)
	hideParts(character, worn)
end

local function put(source: Model, limb: BasePart, into: Model)
	for _, part in source:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local copy = part:Clone()
		copy.Anchored = false
		copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.Massless = false, false, false, true
		local offset = source.WorldPivot:ToObjectSpace(part.CFrame)
		copy.CFrame = limb.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = limb, copy, offset
		weld.Parent = copy
		copy.Parent = into
	end
end

-- Dresses a character in `worn` (slot -> item id), replacing whatever it wore. The bag has its own part (BagService).
function WornGear.apply(character: Model, worn: { [string]: string })
	local old = character:FindFirstChild(FOLDER)
	if old ~= nil then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = FOLDER
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local gear = if assets ~= nil then assets:FindFirstChild("Gear") else nil
	for _, id in if gear ~= nil then worn else {} :: any do
		local piece = (gear :: Instance):FindFirstChild(id)
		for _, group in if piece ~= nil then piece:GetChildren() else {} do
			for _, name in LIMBS[group.Name] or {} do
				local limb = character:FindFirstChild(name)
				if limb ~= nil and limb:IsA("BasePart") and group:IsA("Model") then
					put(group, limb, model)
				end
			end
		end
	end
	if #model:GetChildren() > 0 then
		model.Parent = character
	else
		model:Destroy()
	end
	WornGear.refresh(character, worn)
end

return WornGear
