--!strict
-- ShopService: the gun stores, and the prompts of every other counter. A prompt on every ShopCounter, Armory, Closet, ... opens the client's window for it (ShopOpen);
-- every purchase is checked again here: distance to a counter, rank, ownership and cash. Moves between the stash, the
-- hotbar and the body are InventoryService's.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Weapons)
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local Logic = require(Shared.Logic.Weapons)
local Net = require(Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HealthService = require(script.Parent.HealthService)
local InventoryService = require(script.Parent.InventoryService)
local ProgressionService = require(script.Parent.ProgressionService)
local WeaponService = require(script.Parent.WeaponService)
local Notify = require(script.Parent.Parent.Util.Notify)

local ShopService = {}

local function atCounter(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or player:GetAttribute("Jailed") == true or HealthService:IsDowned(player) then
		return false
	end
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		if counter:IsA("BasePart") and (counter.Position - root.Position).Magnitude <= Config.shopDistance then
			return true
		end
	end
	return false
end

local PROMPTS = {
	ShopCounter = { kind = "GunShop", action = "Browse", object = "Gun Store" },
	Armory = { kind = "Armory", action = "Open", object = "Armory" },
	Closet = { kind = "Closet", action = "Change clothes", object = "Closet" },
	Barber = { kind = "Barber", action = "Sit down", object = "Barber" },
	ClothesCounter = { kind = "Clothes", action = "Browse", object = "Clothing store" },
	ContractBoard = { kind = "Contracts", action = "Plan a job", object = "Planning board" },
}

local function addPrompt(tag: string, part: Instance)
	if not part:IsA("BasePart") or part:FindFirstChild("ShopPrompt") then
		return
	end
	local what = PROMPTS[tag]
	local kind = part:GetAttribute("Shop") or what.kind
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "ShopPrompt"
	prompt.ActionText = what.action
	prompt.ObjectText = what.object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player: Player)
		if player:GetAttribute("Jailed") ~= true and not HealthService:IsDowned(player) then
			Net.fireClient("ShopOpen", player, kind)
		end
	end)
end

local function buyWeapon(player: Player, id: string)
	local data = DataService:GetData(player)
	local def = Config.list[id]
	if data == nil or not atCounter(player) then
		return
	end
	local ok, reason = Logic.canBuy(def, ProgressionService:GetRank(player), data.ownedWeapons[id] == true, data.cash)
	if not ok or def == nil then
		Notify.send(player, `Can't buy that: {reason}`, "bad")
		return
	end
	if def.price > 0 and not EconomyService:Spend(player, def.price, `weapon:{id}`) then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	WeaponService:Grant(player, id)
	print(`[Shop] {player.Name} bought {id} for ${def.price}`)
	if Inventory.carries(data.inventory, id) then
		Notify.send(player, `Bought the {def.name}`, "good")
	else
		Notify.send(player, `Bought the {def.name}. Your eight slots are full: it waits at the armory`, "good")
	end
end

local function buyAmmo(player: Player, id: string, count: number)
	local data = DataService:GetData(player)
	local def = Config.list[id]
	if data == nil or def == nil or def.policeOnly == true or not data.ownedWeapons[id] or not atCounter(player) then
		return
	end
	local add, cost = Logic.ammoPurchase(count, data.ammo[id] or 0, def)
	if add <= 0 then
		Notify.send(player, "You can't carry more of that ammo", "bad")
		return
	end
	if not EconomyService:Spend(player, cost, `ammo:{id}`) then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	WeaponService:AddAmmo(player, id, add)
	Notify.send(player, `+{add} {def.name} rounds`, "good")
end

-- Gear (one of each) and supplies.
local function buyItem(player: Player, id: string)
	local def = Items.list[id]
	if def == nil or (def.kind ~= "gear" and def.kind ~= "consumable") or def.price <= 0 or not atCounter(player) then
		return
	end
	if def.kind == "gear" and InventoryService:Has(player, id) then
		Notify.send(player, `You already have the {def.name}`, "bad")
		return
	end
	if InventoryService:Room(player, id) < 1 then
		Notify.send(player, "You can't store more of those", "bad")
		return
	end
	if not EconomyService:Spend(player, def.price, `item:{id}`) then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	InventoryService:Give(player, id, 1)
	print(`[Shop] {player.Name} bought {id} for ${def.price}`)
	Notify.send(player, `Bought: {def.name}`, "good")
end

-- The armor service: makes everything worn whole again.
local function buyArmor(player: Player)
	if not atCounter(player) then
		return
	end
	if HealthService:IsArmorFull(player) then
		Notify.send(player, "Nothing you wear needs repair", "bad")
		return
	end
	if not EconomyService:Spend(player, Config.armorPrice, "armor") then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	InventoryService:RepairGear(player)
	Notify.send(player, "Armor repaired", "good")
end

function ShopService:Init()
	Net.onServerEvent("BuyWeapon", buyWeapon)
	Net.onServerEvent("BuyAmmo", buyAmmo)
	Net.onServerEvent("BuyArmor", buyArmor)
	Net.onServerEvent("BuyItem", buyItem)
end

function ShopService:Start()
	for tag in PROMPTS do
		for _, part in CollectionService:GetTagged(tag) do
			addPrompt(tag, part)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
			addPrompt(tag, part)
		end)
	end
end

return ShopService
