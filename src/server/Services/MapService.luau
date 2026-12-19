--!strict
-- MapService: publishes the minimap's fixed blips to ReplicatedStorage.MapBlips, so
-- the client has them even when StreamingEnabled has streamed the sites out.
-- Each blip is a Configuration with attributes Kind ("store" | "jewelry" | "bank" |
-- "safehouse" | "gunshop" | "dealer" | "police" | "hospital"), Label and Position.
-- Robbery blips also mirror the robbery model's state attributes (State, ReopensAt,
-- OpensAt, ClosesAt, StepsLeft, Robbers) and carry RobberyId, for the phone's Jobs app
-- and the robbery banner.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ROBBERY_KIND = { CornerStore = "store", Jewelry = "jewelry", Bank = "bank" }
local MIRRORED = { "State", "ReopensAt", "OpensAt", "ClosesAt", "StepsLeft" }

local MapService = {}

local folder: Folder

local function centerOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function add(kind: string, label: string, inst: Instance): Configuration?
	local pos = centerOf(inst)
	if pos == nil then
		return nil
	end
	local blip = Instance.new("Configuration")
	blip.Name = `{kind}_{inst.Name}`
	blip:SetAttribute("Kind", kind)
	blip:SetAttribute("Label", label)
	blip:SetAttribute("Position", pos)
	blip.Parent = folder
	return blip
end

function MapService:Init()
	local old = ReplicatedStorage:FindFirstChild("MapBlips")
	if old then
		old:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "MapBlips"
	folder.Parent = ReplicatedStorage
end

function MapService:Start()
	for _, model in CollectionService:GetTagged("Robbery") do
		local label = model:GetAttribute("Label")
		local kind = ROBBERY_KIND[model:GetAttribute("Kind") :: string] or "store"
		local blip = add(kind, if type(label) == "string" then label else model.Name, model)
		if blip then
			blip:SetAttribute("RobberyId", model.Name)
			for _, name in MIRRORED do
				local function sync()
					blip:SetAttribute(name, model:GetAttribute(name))
				end
				sync()
				model:GetAttributeChangedSignal(name):Connect(sync)
			end
		end
	end
	for _, zone in CollectionService:GetTagged("SafehouseZone") do
		local name = zone:GetAttribute("Safehouse")
		add("safehouse", if type(name) == "string" then `{name} safehouse` else "Safehouse", zone)
	end
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		add("gunshop", "Gun Shop", counter)
	end
	for _, counter in CollectionService:GetTagged("DealerCounter") do
		add("dealer", "Bayview Motors", counter)
	end
	for _, desk in CollectionService:GetTagged("PoliceStation") do
		add("police", "Verano PD", desk)
	end
	for _, spot in CollectionService:GetTagged("HospitalSpawn") do
		add("hospital", "St. Ines", spot)
	end
end

return MapService
