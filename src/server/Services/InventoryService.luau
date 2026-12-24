--!strict
-- InventoryService: owns every player's inventory (data.inventory, a Logic/Inventory model) and what it does to them.
--   * Clients ask through InvMove, InvUse, InvDrop, InvBandage and InvEquip; every answer is an InvSync with the whole
--     model, so a refused or bogus request simply puts the client's picture right again.
--   * Weapons stay Tools (WeaponService): the model only says which wheel slot each owned one sits in. It follows
--     data.ownedWeapons and data.bagTier by itself (attributes OwnedWeapons and BagCap announce changes).
--   * On police duty the wheel shows the kit instead of the player's own guns, which can't be moved meanwhile.
--   * The hotbar is all a player carries. The stash is reached at an armory (tag Armory: weapons and supplies) and a
--     closet (tag Closet: whatever is worn).
--   * Worn gear guards its regions (Logic/Armor), full at the start of a life. A piece taken off keeps its damage until the
--     next life, so changing clothes repairs nothing. It shows on the body (Util/WornGear).
--   * A loose gun (looted off a body or picked up) is carried, not owned: it works from the hotbar, can't go in the
--     stash or be bought rounds for, and is lost with its rounds on death, arrest or leaving. Buying it makes it owned.
--   * InvDrop puts a hotbar stack on the ground (Util/Pickups) for anybody to take. An owned gun can't be given away
--     like that, or one purchase would arm the whole server: it goes back to the stash, and only its owner can pick it
--     up again.
-- Player attributes set here: QteForgive, QteWindow (read by the quick-time events), ReloadMul, SpeedMul, Quiet, and
-- SprintBoostUntil (server time). HealthService publishes the armor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Armor = require(Shared.Logic.Armor)
local Items = require(Shared.Config.Items)
local Inventory = require(Shared.Logic.Inventory)
local Limbs = require(Shared.Logic.Limbs)
local LootLogic = require(Shared.Logic.Loot)
local Weapons = require(Shared.Config.Weapons)
local Net = require(Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local QteService = require(script.Parent.QteService)
local WeaponService = require(script.Parent.WeaponService)
local HandItems = require(script.Parent.Parent.Util.HandItems)
local Near = require(script.Parent.Parent.Util.Near)
local Notify = require(script.Parent.Parent.Util.Notify)
local Pickups = require(script.Parent.Parent.Util.Pickups)
local WornGear = require(game:GetService("ReplicatedStorage").Shared.Util.WornGear)

local REACH = 14 -- studs from an armory or a closet
local HEAL_STEP = 0.25 -- seconds between the small heals of a medkit
local BOOST_REFRESH = 3 -- a new soda is refused while the last one still has more than this many seconds

type State = {
	dressed: Model?, -- the character that already got its gear and armor this life
	worn: { [string]: string }, -- slot -> item id as last applied
	stored: { [string]: number }, -- how whole a piece is, 0..1, since it was last taken off (nil: all of it)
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

-- Both hands free to drop, pick up or search? And why not (nil: no need to say).
function InventoryService:CanHandle(player: Player): (boolean, string?)
	local humanoid = humanoidOf(player)
	if modelOf(player) == nil or humanoid == nil or not canAct(player) or QteService:IsActive(player) then
		return false, nil
	elseif onDuty(player) then
		return false, "Not while you're on duty"
	elseif humanoid.SeatPart ~= nil then
		return false, "Get out first"
	end
	return true, nil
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

local function guardsOf(id: string): { [string]: number }
	local effect = Items.list[id].effect
	return if effect ~= nil and effect.guards ~= nil then effect.guards else {}
end

-- Applies what the player wears. newLife: a fresh character starts with whole gear.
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
	local armor = HealthService:GetArmor(player)
	if newLife then
		s.stored = {}
		armor = effects.guards
	else
		local before: Armor.Pools = Armor.none()
		for _, id in s.worn do
			for region, n in guardsOf(id) do
				before[region] += n
			end
		end
		for slot, id in s.worn do
			if worn[slot] ~= id then
				local whole = 1
				for region, n in guardsOf(id) do
					local share = armor[region] / math.max(1, before[region])
					armor[region] -= n * share
					before[region] -= n
					whole = math.min(whole, share)
				end
				s.stored[id] = whole
			end
		end
		for slot, id in worn do
			if s.worn[slot] ~= id then
				for region, n in guardsOf(id) do
					armor[region] += n * (s.stored[id] or 1)
				end
			end
		end
	end
	HealthService:SetArmor(player, armor, effects.guards)
	s.worn = worn
	if character ~= nil then
		WornGear.apply(character, worn)
	end
	local ids = {}
	for _, id in worn do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("WornGear", table.concat(ids, ",")) -- LookService and the wardrobe read it
end

-- Slot -> item id of what is on the body.
function InventoryService:Worn(player: Player): { [string]: string }
	return stateOf(player).worn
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

-- Brings the model in line with the save (weapons bought, bag upgraded).
local function reconcile(player: Player)
	local data = DataService:GetData(player)
	if data == nil or type(data.inventory) ~= "table" then
		return
	end
	Inventory.reconcile(data.inventory, data.ownedWeapons, data.bagTier)
	WeaponService:SyncTools(player)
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
		if def.kind == "gear" then -- new gear is put on at once; what was there goes to the stash
			Inventory.quickMove(model, Inventory.stashOf(id))
			applyGear(player, false)
		end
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

-- A gun off a body or off the ground. "gun": it is on the hotbar now, loose. "rounds": they have one already, so only
-- its rounds went in (the second result says how many). "full": no free slot. nil: not possible now.
function InventoryService:GiveLoose(player: Player, id: string, rounds: number): (string?, number)
	local data = DataService:GetData(player)
	local def = Weapons.list[id]
	if data == nil or def == nil or def.policeOnly or onDuty(player) or player:GetAttribute("Jailed") == true then
		return nil, 0
	end
	local model: Inventory.Model = data.inventory
	local add = LootLogic.roundsThatFit(id, data.ammo[id] or 0, rounds)
	if data.ownedWeapons[id] == true or Inventory.count(model, id) > 0 then
		if add > 0 then
			WeaponService:AddAmmo(player, id, add)
		end
		return "rounds", add
	end
	if Inventory.addLoose(model, id) == nil then
		return "full", 0
	end
	data.ammo[id] = add -- before the Tool is made: it comes with a full magazine if there are rounds for one
	WeaponService:SyncTools(player)
	sync(player)
	return "gun", add
end

-- Loose guns and their rounds go: death, arrest, leaving.
local function loseLoose(player: Player, leaving: boolean?)
	local data = DataService:GetData(player)
	if data == nil or type(data.inventory) ~= "table" then
		return
	end
	local gone = Inventory.dropLoose(data.inventory)
	for _, id in gone do
		data.ammo[id] = nil
	end
	if #gone > 0 and not leaving then
		WeaponService:SyncTools(player)
		sync(player)
	end
end

-- Somebody takes a pickup. True when nothing of it is left.
local function takePickup(who: Player, item: Pickups.Pickup): boolean
	local model = modelOf(who)
	local def = Items.list[item.id]
	local ok, why = InventoryService:CanHandle(who)
	if not ok or model == nil then
		if why then
			Notify.send(who, why, "info")
		end
		return false
	end
	if item.owner == who then -- it has been in the stash all along
		local stash = Inventory.stashOf(item.id)
		if model[stash] ~= nil then
			local moved, reason = Inventory.quickMove(model, stash)
			if not moved then
				Notify.send(who, reason or "Your eight slots are full", "info")
				return false
			end
			WeaponService:SyncTools(who)
			sync(who)
		end
		return true
	elseif def.kind == "weapon" then
		local what, added = InventoryService:GiveLoose(who, item.id, item.rounds)
		if what == "gun" then
			Notify.send(who, `{def.name}, until you lose it`, "good")
			return true
		elseif what == "rounds" and added > 0 then
			Notify.send(who, `+{added} {def.name} rounds`, "good")
			return true
		elseif what == "rounds" then
			Notify.send(who, "You already have one", "info")
		elseif what == "full" then
			Notify.send(who, "Your eight slots are full", "info")
		end
		return false
	end
	local got = InventoryService:Give(who, item.id, item.n)
	item.n -= got
	if got == 0 then
		Notify.send(who, "You can't carry more of those", "info")
	end
	return item.n <= 0
end

-- Leaves something on the ground under pos for anybody (what a looter has no room for). past: not on top of this.
function InventoryService:PutDown(pos: Vector3, id: string, n: number, rounds: number, by: Player?, past: Instance?)
	local floor = Pickups.floorAt(pos, if past then { past } else nil) or pos
	Pickups.put(floor, { id = id, n = n, rounds = rounds }, by, takePickup)
end

local function onDrop(player: Player, address: string)
	local data = DataService:GetData(player)
	local model = modelOf(player)
	local character = player.Character
	if data == nil or model == nil then
		return
	end
	local stack = model[address]
	local ok, why = InventoryService:CanHandle(player)
	local pos = if character then Pickups.inFront(character) else nil
	if why then
		Notify.send(player, why, "info")
	end
	if not ok or stack == nil or pos == nil or Inventory.kindOf(address) ~= "wheel" then
		sync(player)
		return
	end
	local id, n = stack.id, stack.n
	local def = Items.list[id]
	if def.kind == "consumable" then
		model[address] = nil
		if Inventory.count(model, id) == 0 and character and HandItems.held(character) == id then
			HandItems.drop(player)
		end
		Pickups.put(pos, { id = id, n = n, rounds = 0 }, player, takePickup)
	elseif stack.loose then
		local rounds = data.ammo[id] or 0
		model[address] = nil
		data.ammo[id] = nil
		WeaponService:SyncTools(player)
		Pickups.put(pos, { id = id, n = 1, rounds = rounds }, player, takePickup)
	elseif Inventory.move(model, address, Inventory.stashOf(id)) then
		WeaponService:SyncTools(player)
		Pickups.put(pos, { id = id, n = 1, rounds = 0, owner = player }, player, takePickup)
		Notify.send(player, `Your {def.name} stays yours. It waits at the armory if you leave it`, "info")
	end
	sync(player)
end

-- Whether a consumable would do anything now, and why not.
local function wouldHelp(player: Player, effect: Items.Effect): (boolean, string?)
	if effect.heal ~= nil and HealthService:IsUnhurt(player) then
		return false, "You're not hurt"
	end
	if effect.armor ~= nil and HealthService:IsArmorFull(player) then
		return false, "Nothing you wear needs a plate"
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
		HealthService:RepairArmor(player, effect.armor)
	end
	if effect.boost ~= nil then
		player:SetAttribute("SprintBoostUntil", Workspace:GetServerTimeNow() + (effect.seconds or 0))
	end
	Notify.send(player, `{def.name}: {def.lines[1]}`, "good")
end

-- The stash is not in the pocket: whatever goes in or out needs the right furniture close by.
local function mayReach(player: Player, model: Inventory.Model, from: string, to: string): boolean
	local stack = model[from]
	if stack == nil then
		return true
	end
	local gear = Items.list[stack.id].kind == "gear"
	if not gear and Inventory.kindOf(from) == "wheel" and Inventory.kindOf(to) == "wheel" then
		return true
	end
	if Near.tagged(player, if gear then "Closet" else "Armory", REACH) ~= nil then
		return true
	end
	Notify.send(player, if gear then "You change at a closet" else "Your stash is at the armory", "info")
	return false
end

local function onMove(player: Player, from: string, to: string, n: number)
	local model = modelOf(player)
	if model == nil then
		return
	end
	if canAct(player) and mayReach(player, model, from, to) then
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
				WeaponService:SyncTools(player)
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
	local reach = if stack ~= nil and Items.list[stack.id].kind == "gear" then "q" else "w1"
	if stack ~= nil and canAct(player) and mayReach(player, model, address, reach) then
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
	local kit = if onDuty(player) then Inventory.kit() else nil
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
	-- What was only carried ended with the last visit, and rounds for guns that are gone with it.
	data.inventory = Inventory.validate(data.inventory)
	Inventory.dropLoose(data.inventory)
	for _, id in Weapons.order do
		if data.ownedWeapons[id] ~= true then
			data.ammo[id] = nil
		end
	end
	reconcile(player)
	dress(player)
end

-- The counter's repair: everything worn is whole again.
function InventoryService:RepairGear(player: Player)
	stateOf(player).stored = {}
	HealthService:RepairArmor(player, math.huge)
end

function InventoryService:Init()
	Net.onServerEvent("InvMove", onMove)
	Net.onServerEvent("InvUse", onUse)
	Net.onServerEvent("InvDrop", onDrop)
	Net.onServerEvent("InvBandage", onBandage)
	Net.onServerEvent("InvEquip", onEquip)
	local function setup(player: Player)
		player.CharacterAdded:Connect(function(character)
			loseLoose(player) -- a new life: only death makes a new character
			character:WaitForChild("Humanoid", 10)
			if player.Character == character then
				dress(player)
			end
		end)
		player:GetAttributeChangedSignal("Jailed"):Connect(function()
			HandItems.drop(player)
			if player:GetAttribute("Jailed") == true then
				loseLoose(player)
			end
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
		loseLoose(player, true) -- not saved, if the save is still open; onLoaded strips it otherwise
		states[player] = nil
	end)
	DataService.Loaded:Connect(onLoaded)
end

return InventoryService
