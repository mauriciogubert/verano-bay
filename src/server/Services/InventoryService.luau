--!strict
-- InventoryService: owns every player's inventory (data.inventory, a Logic/Inventory model) and what it does to them.
--   * Clients ask through InvMove, InvUse, InvBandage and InvEquip; every answer is an InvSync with the whole model, so a refused
--     or bogus request simply puts the client's picture right again.
--   * Weapons stay Tools (WeaponService): the model only says which wheel slot each owned one sits in. It follows
--     data.ownedWeapons and data.bagTier by itself (attributes OwnedWeapons and BagCap announce changes).
--   * On police duty the wheel shows the kit instead of the player's own guns, which can't be moved meanwhile.
--   * Worn gear: raises the armor capacity, gives each piece's armor once a life (taking a piece off takes that armor
--     along, so it can't be refilled by changing clothes), and shows on the body (Util/WornGear).
-- Player attributes set here: QteForgive, QteWindow (read by the quick-time events), ReloadMul, SpeedMul, Quiet, and
-- SprintBoostUntil (server time). HealthService publishes Armor and ArmorCap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local Limbs = require(Shared.Logic.Limbs)
local Net = require(Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local ProgressionService = require(script.Parent.ProgressionService)
local HandItems = require(script.Parent.Parent.Util.HandItems)
local Notify = require(script.Parent.Parent.Util.Notify)
local WornGear = require(script.Parent.Parent.Util.WornGear)

local HEAL_STEP = 0.25 -- seconds between the small heals of a medkit
local BOOST_REFRESH = 3 -- a new soda is refused while the last one still has more than this many seconds

type State = {
	dressed: Model?, -- the character that already got its gear and armor this life
	worn: { [string]: string }, -- slot -> item id as last applied
	stored: { [string]: number }, -- armor a piece still brings when put on (nil: all of it)
	nextUse: number,
	healing: number, -- bumped to stop a running heal
}

local InventoryService = {}

local states: { [Player]: State } = {}

local function stateOf(player: Player): State
	local s = states[player]
	if s == nil then
		s = { dressed = nil, worn = {}, stored = {}, nextUse = 0, healing = 0 }
		states[player] = s
	end
	return s
end

local function modelOf(player: Player): Inventory.Model?
	local data = DataService:GetData(player)
	return if data ~= nil then data.inventory else nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function onDuty(player: Player): boolean
	return player:GetAttribute("Police") == true
end

-- Alive, standing and free: only then can anyone handle their things.
local function canAct(player: Player): boolean
	local humanoid = humanoidOf(player)
	if humanoid == nil or humanoid.Health <= 0 or HealthService:IsDowned(player) then
		return false
	end
	local stunnedUntil = player:GetAttribute("StunnedUntil")
	if type(stunnedUntil) == "number" and stunnedUntil > Workspace:GetServerTimeNow() then
		return false
	end
	return player:GetAttribute("Jailed") ~= true
end

local function sync(player: Player)
	local model = modelOf(player)
	if model ~= nil then
		Net.fireClient("InvSync", player, model)
	end
end

local function wornOf(model: Inventory.Model): { [string]: string }
	local worn = {}
	for _, slot in Inventory.WORN do
		local stack = model[slot]
		if stack ~= nil and Items.list[stack.id].kind == "gear" then
			worn[slot] = stack.id
		end
	end
	return worn
end

local function armorOf(id: string): number
	local effect = Items.list[id].effect
	return if effect ~= nil then effect.armor or 0 else 0
end

-- Applies what the player wears. newLife: a fresh character starts with the full armor of its gear.
local function applyGear(player: Player, newLife: boolean)
	local model = modelOf(player)
	local character = player.Character
	if model == nil then
		return
	end
	local s = stateOf(player)
	local effects = Inventory.effects(model)
	player:SetAttribute("QteForgive", effects.qteForgive)
	player:SetAttribute("QteWindow", effects.qteWindow)
	player:SetAttribute("ReloadMul", effects.reload)
	player:SetAttribute("SpeedMul", effects.speed)
	player:SetAttribute("Quiet", effects.quiet)

	local worn = wornOf(model)
	if newLife then
		s.stored = {}
		for _, id in worn do
			s.stored[id] = 0
		end
		HealthService:SetArmorCap(player, Inventory.armorCap(model))
		HealthService:SetArmor(player, effects.armor)
	else
		for slot, id in s.worn do
			if worn[slot] ~= id then
				local taken = math.min(armorOf(id), HealthService:GetArmor(player))
				s.stored[id] = taken
				HealthService:SetArmor(player, HealthService:GetArmor(player) - taken)
			end
		end
		HealthService:SetArmorCap(player, Inventory.armorCap(model))
		for slot, id in worn do
			if s.worn[slot] ~= id then
				local brings = s.stored[id] or armorOf(id)
				s.stored[id] = 0
				HealthService:SetArmor(player, HealthService:GetArmor(player) + brings)
			end
		end
	end
	s.worn = worn
	if character ~= nil then
		WornGear.apply(character, worn)
	end
end

-- Gives a new character its gear, once the save is loaded and the body is there (either can come first).
local function dress(player: Player)
	local character = player.Character
	local s = stateOf(player)
	if character == nil or modelOf(player) == nil or s.dressed == character then
		return
	end
	s.dressed = character
	s.healing += 1
	player:SetAttribute("SprintBoostUntil", 0)
	applyGear(player, true)
end

local function findTool(player: Player, id: string): Tool?
	for _, holder in { player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? } do
		for _, child in if holder then holder:GetChildren() else {} do
			if child:IsA("Tool") and child:GetAttribute("WeaponId") == id then
				return child
			end
		end
	end
	return nil
end

local function heldWeapon(player: Player): string?
	local character = player.Character
	local tool = if character then character:FindFirstChildOfClass("Tool") else nil
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	return if type(id) == "string" then id else nil
end

-- A weapon that has left the wheel leaves the hands too.
local function stowIfOffWheel(player: Player, model: Inventory.Model)
	local id = heldWeapon(player)
	local humanoid = humanoidOf(player)
	if id == nil or humanoid == nil or onDuty(player) then
		return
	end
	local at = Inventory.find(model, id)
	if at ~= nil and Inventory.kindOf(at) ~= "wheel" then
		humanoid:UnequipTools()
	end
end

-- Brings the model in line with the save (weapons bought, bag upgraded).
local function reconcile(player: Player)
	local data = DataService:GetData(player)
	if data == nil or type(data.inventory) ~= "table" then
		return
	end
	Inventory.reconcile(data.inventory, data.ownedWeapons, data.bagTier)
	sync(player)
end

function InventoryService:Has(player: Player, id: string): boolean
	local model = modelOf(player)
	return model ~= nil and Inventory.count(model, id) > 0
end

-- How many more of an item the player has room for.
function InventoryService:Room(player: Player, id: string): number
	local model = modelOf(player)
	return if model ~= nil then Inventory.room(model, id) else 0
end

-- Adds up to n of a consumable or a piece of gear. Returns how many went in. (Weapons: WeaponService:Grant.)
function InventoryService:Give(player: Player, id: string, n: number?): number
	local model = modelOf(player)
	local def = Items.list[id]
	if model == nil or def == nil or (def.kind ~= "consumable" and def.kind ~= "gear") then
		return 0
	end
	local want = math.max(0, math.floor(n or 1))
	local given = want - Inventory.add(model, id, want)
	if given > 0 then
		sync(player)
	end
	return given
end

-- Takes up to n of a consumable or a piece of gear. Returns how many there were to take.
function InventoryService:Take(player: Player, id: string, n: number?): number
	local model = modelOf(player)
	local def = Items.list[id]
	if model == nil or def == nil or (def.kind ~= "consumable" and def.kind ~= "gear") then
		return 0
	end
	local taken = Inventory.remove(model, id, n or 1)
	if taken > 0 then
		if def.kind == "gear" then
			applyGear(player, false)
		end
		sync(player)
	end
	return taken
end

-- Whether a consumable would do anything now, and why not.
local function wouldHelp(player: Player, effect: Items.Effect): (boolean, string?)
	if effect.heal ~= nil and HealthService:IsUnhurt(player) then
		return false, "You're not hurt"
	end
	if effect.armor ~= nil and HealthService:GetArmor(player) >= HealthService:GetArmorCap(player) then
		return false, "Your armor is already full"
	end
	if effect.boost ~= nil then
		local boosted = player:GetAttribute("SprintBoostUntil")
		if type(boosted) == "number" and boosted - Workspace:GetServerTimeNow() > BOOST_REFRESH then
			return false, "You're already buzzing"
		end
	end
	return true, nil
end

local function heal(player: Player, amount: number, seconds: number)
	if seconds <= 0 then
		HealthService:Heal(player, amount)
		return
	end
	local s = stateOf(player)
	s.healing += 1
	local token = s.healing
	local character = player.Character
	local steps = math.max(1, math.floor(seconds / HEAL_STEP + 0.5))
	task.spawn(function()
		for _ = 1, steps do
			task.wait(HEAL_STEP)
			if
				s.healing ~= token
				or player.Character ~= character
				or not HealthService:Heal(player, amount / steps)
			then
				return
			end
		end
	end)
end

local function consume(player: Player, model: Inventory.Model, address: string, def: Items.ItemDef)
	local effect = def.effect
	local s = stateOf(player)
	local now = os.clock()
	if effect == nil or effect.limb or now < s.nextUse then
		return
	end
	local ok, why = wouldHelp(player, effect)
	if not ok then
		Notify.send(player, why :: string, "info")
		return
	end
	if Inventory.use(model, address) ~= "consumed" then
		return
	end
	s.nextUse = now + (effect.cooldown or 1)
	if effect.heal ~= nil then
		heal(player, effect.heal, effect.seconds or 0)
	end
	if effect.armor ~= nil then
		HealthService:SetArmor(player, HealthService:GetArmor(player) + effect.armor)
	end
	if effect.boost ~= nil then
		player:SetAttribute("SprintBoostUntil", Workspace:GetServerTimeNow() + (effect.seconds or 0))
	end
	Notify.send(player, `{def.name}: {def.lines[1]}`, "good")
end

local function onMove(player: Player, from: string, to: string, n: number)
	local model = modelOf(player)
	if model == nil then
		return
	end
	if canAct(player) then
		local locked = false
		if onDuty(player) then
			for _, address in { from, to } do
				local stack = model[address]
				locked = locked or (stack ~= nil and Items.list[stack.id].kind == "weapon")
			end
		end
		if locked then
			Notify.send(player, "Your own weapons stay put on duty", "info")
		else
			local moved: boolean
			if to == "q" then
				moved = Inventory.quickMove(model, from)
			else
				moved = Inventory.move(model, from, to, n)
			end
			if moved then
				if Inventory.kindOf(from) == "worn" or Inventory.kindOf(to) == "worn" or to == "q" then
					applyGear(player, false)
				end
				stowIfOffWheel(player, model)
			end
		end
	end
	sync(player)
end

local function onUse(player: Player, address: string)
	local model = modelOf(player)
	if model == nil then
		return
	end
	local stack = model[address]
	if stack ~= nil and canAct(player) then
		local def = Items.list[stack.id]
		if HandItems.has(def.id) then
			HandItems.take(player, def.id)
		elseif def.kind == "consumable" then
			consume(player, model, address, def)
		elseif def.kind == "gear" and Inventory.use(model, address) == "worn" then
			applyGear(player, false)
		end
	end
	sync(player)
end

-- The bandage in the hand goes on one broken arm or leg; it is only used up when it did something.
local function onBandage(player: Player, limb: string)
	local model = modelOf(player)
	local character = player.Character
	if model == nil or character == nil or HandItems.held(character) ~= "bandage" then
		return
	end
	local s = stateOf(player)
	local now = os.clock()
	if Limbs.NAMES[limb] ~= nil and canAct(player) and now >= s.nextUse and Inventory.count(model, "bandage") > 0 then
		if HealthService:Bandage(player, limb) then
			Inventory.remove(model, "bandage", 1)
			s.nextUse = now + 0.4
		end
	end
	if Inventory.count(model, "bandage") == 0 then
		HandItems.drop(player)
	end
	sync(player)
end

local function onEquip(player: Player, segment: number)
	local model = modelOf(player)
	local humanoid = humanoidOf(player)
	if humanoid ~= nil and segment == 0 then
		humanoid:UnequipTools() -- putting something away is always fine
		return
	end
	if model == nil or humanoid == nil or not canAct(player) or humanoid.SeatPart ~= nil then
		return
	end
	local kit = if onDuty(player) then Inventory.kit(ProgressionService:GetRank(player)) else nil
	local entry = Inventory.wheelView(model, kit)[segment]
	if entry == nil then
		return
	elseif HandItems.has(entry.id) then
		HandItems.take(player, entry.id)
		return
	elseif Items.list[entry.id].kind ~= "weapon" then
		return
	end
	local tool = findTool(player, entry.id)
	if tool ~= nil and tool.Parent ~= player.Character then
		humanoid:EquipTool(tool)
	end
end

local function onLoaded(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	data.inventory = Inventory.validate(data.inventory)
	reconcile(player)
	dress(player)
end

function InventoryService:Init()
	Net.onServerEvent("InvMove", onMove)
	Net.onServerEvent("InvUse", onUse)
	Net.onServerEvent("InvBandage", onBandage)
	Net.onServerEvent("InvEquip", onEquip)
	local function setup(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 10)
			if player.Character == character then
				dress(player)
			end
		end)
		player:GetAttributeChangedSignal("Jailed"):Connect(function()
			HandItems.drop(player)
		end)
		for _, attribute in { "OwnedWeapons", "BagCap" } do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				reconcile(player)
			end)
		end
		if DataService:GetData(player) ~= nil then
			onLoaded(player)
		end
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	DataService.Loaded:Connect(onLoaded)
end

return InventoryService
