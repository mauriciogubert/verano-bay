--!strict
-- LookService: what players look like. Everybody is their own Roblox avatar, on an R6 body: nothing to fill in, nobody is
-- asked who they are. Closets, barbershops and clothing stores put things over it.
--   * The avatar is looked up once per visit. What an R6 body can't wear is made up for: layered hair is put on as a piece,
--     and somebody in nothing but layered clothes gets plain ones, not a bare body.
--   * data.look (Logic/Look: only what is worn over the avatar), data.clothes (owned keys) and data.customs (Marketplace
--     items bought by id).
--   * An item bought by id is built once per server into ReplicatedStorage.CustomWear.<#id> (attributes Kind, Title,
--     Template; accessories also a part "Piece" with Limb and At), where Outfit finds it on both sides.
--   * On police duty the uniform goes over it, in jail the orange suit; hair, face and skin stay.
-- Player attributes: Dress (what a witness would describe), Masked. HeatService compares them.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local HairColors = require(Shared.Config.HairColors)
local Look = require(Shared.Logic.Look)
local Net = require(Shared.Net.Net)
local Outfit = require(Shared.Util.Outfit)
local WornGear = require(Shared.Util.WornGear)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HealthService = require(script.Parent.HealthService)
local InventoryService = require(script.Parent.InventoryService)
local Near = require(script.Parent.Parent.Util.Near)
local Notify = require(script.Parent.Parent.Util.Notify)
local R6Character = require(script.Parent.Parent.Util.R6Character)

local REACH = 14
local MAX_CUSTOMS = 60
local AVATAR_WAIT = 8 -- seconds a spawn waits for the avatar
local AVATAR_TRIES = 3
local PLACES = { "Closet", "Barber", "ClothesCounter" }
local ACCESSORY = {
	[8] = "HatAccessory",
	[41] = "HairAccessory",
	[42] = "FaceAccessory",
	[43] = "NeckAccessory",
	[44] = "ShouldersAccessory",
	[45] = "FrontAccessory",
	[46] = "BackAccessory",
	[47] = "WaistAccessory",
} :: { [number]: string }

local LookService = {}

local folder: Folder
local building: { [string]: boolean } = {}

type Avatar = { description: HumanoidDescription, hair: { string }, fill: Look.Look }
local avatars: { [Player]: Avatar } = {}
local asking: { [Player]: boolean } = {}

-- Newer hair is a layer made for smaller heads. A blocky body doesn't wear it by itself: this much bigger, at the crown.
local LAYERED_HAIR = Vector3.new(2.45, 2.15, 2.15)

local function near(player: Player, tags: { string }): boolean
	if player:GetAttribute("Jailed") == true or HealthService:IsDowned(player) then
		return false
	end
	for _, tag in tags do
		if Near.tagged(player, tag, REACH) then
			return true
		end
	end
	return false
end

-- Items by id ------------------------------------------------------------------------------------------------------

-- Builds the item once. Returns its folder entry, or why it can't be worn.
local function resolve(id: number): (Instance?, string?)
	local key = Look.customKey(id)
	while building[key] do
		task.wait(0.1)
	end
	local have = folder:FindFirstChild(key)
	if have then
		return have, nil
	end
	building[key] = true
	local entry: Instance? = nil
	local why: string? = "There is no item with that id"
	local ok, err = pcall(function()
		local info = MarketplaceService:GetProductInfoAsync(id, Enum.InfoType.Asset)
		local kind = Look.ASSET_KIND[info.AssetTypeId]
		if kind == nil then
			why = "That item can't be worn here. Use a classic shirt, pants, face, hair, hat or accessory"
			return
		end
		why = "That item could not be loaded"
		local description = Instance.new("HumanoidDescription")
		local property = ACCESSORY[info.AssetTypeId]
		if property then
			(description :: any)[property] = tostring(id)
		else
			(description :: any)[kind] = id
		end
		local rig = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
		local made = Instance.new("Configuration")
		made.Name = key
		made:SetAttribute("Kind", kind)
		made:SetAttribute("Title", string.sub(info.Name or "Item", 1, 40))
		local template: string? = nil
		if kind == "Shirt" then
			local shirt = rig:FindFirstChildOfClass("Shirt")
			template = shirt and shirt.ShirtTemplate
		elseif kind == "Pants" then
			local pants = rig:FindFirstChildOfClass("Pants")
			template = pants and pants.PantsTemplate
		elseif kind == "Face" then
			local decal = (rig :: any).Head:FindFirstChildOfClass("Decal")
			template = decal and decal.Texture
		else
			local accessory = rig:FindFirstChildOfClass("Accessory")
			local scale = Vector3.one
			if accessory == nil and kind == "Hair" then
				rig:Destroy()
				rig = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
				accessory = rig:FindFirstChildOfClass("Accessory")
				scale = LAYERED_HAIR
			end
			local handle = accessory and accessory:FindFirstChild("Handle") :: BasePart?
			local weld = handle and handle:FindFirstChildWhichIsA("Weld", true)
			local limb = weld and (if weld.Part0 == handle then weld.Part1 else weld.Part0)
			if handle and (scale ~= Vector3.one or weld and limb) then
				local piece = handle:Clone()
				piece.Size *= scale
				local at = CFrame.new(0, 0.8 - piece.Size.Y / 2, 0.07)
				if scale == Vector3.one then
					local w = weld :: Weld
					at = if w.Part0 == handle then w.C1 * w.C0:Inverse() else w.C0 * w.C1:Inverse()
				end
				for _, d in piece:GetDescendants() do
					if not (d:IsA("SpecialMesh") or d:IsA("SurfaceAppearance")) then
						d:Destroy()
					end
				end
				piece.Name = "Piece"
				piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch, piece.Massless =
					false, false, false, false, true
				piece:SetAttribute("Limb", if scale == Vector3.one then (limb :: BasePart).Name else "Head")
				piece:SetAttribute("At", at)
				piece.Parent = made
				template = "piece"
			end
		end
		rig:Destroy()
		if template and template ~= "" then
			made:SetAttribute("Template", template)
			made.Parent = folder
			entry = made
		else
			made:Destroy()
		end
	end)
	building[key] = nil
	if not ok then
		warn(`[Look] item {id}: {err}`)
	end
	return entry, if entry then nil else why
end

-- The look -----------------------------------------------------------------------------------------------------------

local function lookOf(player: Player): Look.Look
	local data = DataService:GetData(player)
	local look: Look.Look = if data then table.clone(data.look) else {}
	local jailed, police = player:GetAttribute("Jailed") == true, player:GetAttribute("Police") == true
	if jailed or police then
		for _, kind in { "Hat", "Neck", "Shoulder", "Waist", "Back" } do
			look[kind] = Look.NONE
		end
	end
	if jailed then
		look.Shirt, look.Pants = "inmate", "inmatepants"
	elseif police then
		look.Shirt, look.Pants, look.Hat = "officer", "officerpants", "policecap"
	end
	return look
end

local function publish(player: Player)
	local worn = (player:GetAttribute("WornGear") :: string?) or ""
	player:SetAttribute("Dress", Look.dress(lookOf(player), worn))
	player:SetAttribute("Masked", worn ~= "" and WornGear.hidesFace(string.split(worn, ",")))
end

local function wear(player: Player, model: Model?)
	local character = model or player.Character
	if character then
		Outfit.over(character, lookOf(player) :: any)
		WornGear.refresh(character, InventoryService:Worn(player))
	end
	publish(player)
end

-- The avatar -------------------------------------------------------------------------------------------------------

-- Looks the player's avatar up. Yields.
local function fetch(player: Player)
	if asking[player] or avatars[player] then
		return
	end
	asking[player] = true
	for attempt = 1, AVATAR_TRIES do
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		end)
		if ok then
			local avatar: Avatar = { description = result, hair = {}, fill = {} }
			local layered = false
			for _, worn in result:GetAccessories(true) do
				if worn.IsLayered and worn.AccessoryType == Enum.AccessoryType.Hair then
					if resolve(worn.AssetId) then
						table.insert(avatar.hair, Look.customKey(worn.AssetId))
					end
				elseif worn.IsLayered then
					layered = true
				end
			end
			if layered then
				local plain = Look.random(Random.new(player.UserId))
				avatar.fill.Shirt = if result.Shirt == 0 and result.GraphicTShirt == 0 then plain.Shirt else nil :: any
				avatar.fill.Pants = if result.Pants == 0 then plain.Pants else nil :: any
			end
			if player.Parent then
				avatars[player] = avatar
			end
			break
		end
		if player.UserId <= 0 or attempt == AVATAR_TRIES then -- (a test player in Studio has none)
			warn(`[Look] no avatar for {player.UserId}: {result}`)
			break
		end
		task.wait(attempt)
	end
	asking[player] = nil
end

-- A new body for the player. Yields while the avatar is on its way.
local function body(player: Player): Model
	local since = os.clock()
	task.spawn(fetch, player)
	while asking[player] and os.clock() - since < AVATAR_WAIT and player.Parent do
		task.wait(0.05)
	end
	local avatar = avatars[player]
	local description = if avatar then avatar.description else Instance.new("HumanoidDescription")
	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	if avatar then
		for _, key in avatar.hair do
			Outfit.put(model, key, HairColors.OWN)
		end
		Outfit.fill(model, avatar.fill :: any)
	else
		Outfit.wear(model, Look.random(Random.new(player.UserId)) :: any)
	end
	Outfit.own(model)
	wear(player, model)
	return model
end

local function sync(player: Player)
	local data = DataService:GetData(player)
	if data then
		Net.fireClient("LookSync", player, { look = data.look, clothes = data.clothes, customs = data.customs })
	end
end

local function onLoaded(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	data.look = Look.clean(data.look, function(key)
		return data.clothes[key] == true
	end, data.customs)
	sync(player)
	wear(player)
	-- What they bought by id has to be built on this server first; it goes on when it is there.
	task.spawn(function()
		for key in data.customs do
			local id = Look.idOf(key)
			if id then
				resolve(id)
			end
		end
		if next(data.customs) ~= nil and player.Parent then
			wear(player)
		end
	end)
end

local function onWear(player: Player, text: string)
	local data = DataService:GetData(player)
	local raw = Look.decode(text)
	if data == nil or raw == nil or not near(player, PLACES) then
		return sync(player)
	end
	data.look = Look.clean(raw, function(key)
		return data.clothes[key] == true
	end, data.customs)
	wear(player)
	return sync(player)
end

local function own(player: Player, data: any, key: string, kind: string, name: string)
	data.clothes[key] = true
	data.look[kind] = key
	wear(player)
	sync(player)
	Notify.send(player, `Bought: {name}`, "good")
end

local function onBuy(player: Player, key: string)
	local data = DataService:GetData(player)
	local kind = Look.kindOf(key)
	if data == nil or kind == nil or data.clothes[key] then
		return
	end
	local item: any = nil
	for _, other in Look.catalog(kind) do
		if other.key == key then
			item = other
		end
	end
	if item == nil or not near(player, { if Look.BARBER[kind] then "Barber" else "ClothesCounter" }) then
		return
	end
	if not EconomyService:Spend(player, Look.PRICE, `look:{key}`) then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	own(player, data, key, kind, item.name)
end

local function onFind(player: Player, id: number)
	local entry, why = resolve(id)
	if entry then
		Net.fireClient("LookFound", player, id, entry:GetAttribute("Kind"), entry:GetAttribute("Title"))
	else
		Net.fireClient("LookFound", player, id, nil, why)
	end
end

local function onBuyId(player: Player, id: number)
	local data = DataService:GetData(player)
	local key = Look.customKey(id)
	if data == nil or data.clothes[key] or not near(player, { "Barber", "ClothesCounter" }) then
		return
	end
	local n = 0
	for _ in data.customs do
		n += 1
	end
	if n >= MAX_CUSTOMS then
		Notify.send(player, "Your closet can't hold any more of those", "bad")
		return
	end
	local entry, why = resolve(id)
	if entry == nil then
		Notify.send(player, why or "That didn't work", "bad")
		return
	end
	-- Looking it up can take a while: is it still theirs to buy?
	if data.clothes[key] or DataService:GetData(player) ~= data then
		return
	end
	if not EconomyService:Spend(player, Look.CUSTOM_PRICE, "look:custom") then
		Notify.send(player, "Not enough cash", "bad")
		return
	end
	local kind, name = entry:GetAttribute("Kind") :: string, entry:GetAttribute("Title") :: string
	data.customs[key] = { k = kind, n = name }
	own(player, data, key, kind, name)
end

function LookService:Init()
	folder = Instance.new("Folder")
	folder.Name = "CustomWear"
	folder.Parent = ReplicatedStorage
	R6Character.body = body
	Net.onServerEvent("LookWear", onWear)
	Net.onServerEvent("LookBuy", onBuy)
	Net.onServerEvent("LookFind", onFind)
	Net.onServerEvent("LookBuyId", onBuyId)
	local function setup(player: Player)
		task.spawn(fetch, player)
		for _, attribute in { "Jailed", "Police" } do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				wear(player)
			end)
		end
		player:GetAttributeChangedSignal("WornGear"):Connect(function()
			publish(player)
		end)
		if DataService:GetData(player) then
			onLoaded(player)
		end
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	DataService.Loaded:Connect(onLoaded)
	Players.PlayerRemoving:Connect(function(player)
		avatars[player], asking[player] = nil, nil
	end)
end

return LookService
