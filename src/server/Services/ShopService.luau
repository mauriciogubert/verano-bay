--!strict
-- ShopService: the gun shop (GAME_PROMPT 7.6, phase-3-plan 3d). A ProximityPrompt
-- on every ShopCounter opens the client's shop panel; every purchase is re-checked
-- here: distance to a counter, rank, ownership and cash.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Weapons)
local Items = require(Shared.Config.Items)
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

local function addPrompt(counter: Instance)
	if not counter:IsA("BasePart") or counter:FindFirstChild("ShopPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "ShopPrompt"
	prompt.ActionText = "Browse"
	prompt.ObjectText = "Gun Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player: Player)
		if atCounter(player) then
			Net.fireClient("ShopOpen", player, counter:GetAttribute("Shop") or "GunShop")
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
	if InventoryService:Room(player, id) < 1 then
		Notify.send(player, "Your inventory is full", "bad")
		return
	end
	if def.price > 0 and not EconomyService:Spend(player, def.price, `weapon:{id}`) then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	WeaponService:Grant(player, id)
	print(`[Shop] {player.Name} bought {id} for ${def.price}`)
	Notify.send(player, `Bought the {def.name}`, "good")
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
		Notify.send(player, "Your inventory is full", "bad")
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

-- The armor service: fills armor up to the player's capacity (50 without any gear).
local function buyArmor(player: Player)
	if not atCounter(player) then
		return
	end
	local cap = HealthService:GetArmorCap(player)
	if HealthService:GetArmor(player) >= cap then
		Notify.send(player, "Your armor is already full", "bad")
		return
	end
	if not EconomyService:Spend(player, Config.armorPrice, "armor") then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	HealthService:SetArmor(player, cap)
	Notify.send(player, "Armor full", "good")
end

function ShopService:Init()
	Net.onServerEvent("BuyWeapon", buyWeapon)
	Net.onServerEvent("BuyAmmo", buyAmmo)
	Net.onServerEvent("BuyArmor", buyArmor)
	Net.onServerEvent("BuyItem", buyItem)
end

function ShopService:Start()
	for _, counter in CollectionService:GetTagged("ShopCounter") do
		addPrompt(counter)
	end
	CollectionService:GetInstanceAddedSignal("ShopCounter"):Connect(addPrompt)
end

return ShopService
