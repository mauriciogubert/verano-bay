--!strict
-- Things lying on the ground: a gun or some supplies that somebody dropped, or that did not fit in their pockets. A tap
-- takes them. They go after Config/Loot.pickup.seconds, and there is a cap per player and one for the whole city.
-- Who may take one, and what happens then, is up to whoever puts it down (InventoryService).
--
-- A prompt meant for one player only has the tag "PrivatePrompt" and the attribute OnlyFor (a UserId): every other
-- client hides it (LootController), and the server checks it again.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Items = require(Shared.Config.Items)
local Loot = require(Shared.Config.Loot)
local Weapons = require(Shared.Config.Weapons)

export type Pickup = {
	id: string,
	n: number,
	rounds: number, -- that come with a gun
	owner: Player?, -- a gun this player owns: only they can take it back
}
type Entry = { part: BasePart, by: Player?, owner: Player? }

local Pickups = {}

local folder: Folder? = nil
local entries: { Entry } = {} -- oldest first

-- What supplies look like on the ground.
local BOXES: { [string]: { size: Vector3, color: Color3, stripe: Color3 } } = {
	medkit = {
		size = Vector3.new(1.3, 0.55, 0.95),
		color = Color3.fromRGB(236, 236, 232),
		stripe = Color3.fromRGB(206, 44, 44),
	},
	bandage = {
		size = Vector3.new(0.7, 0.5, 0.5),
		color = Color3.fromRGB(240, 234, 220),
		stripe = Color3.fromRGB(206, 44, 44),
	},
	bar = {
		size = Vector3.new(0.9, 0.18, 0.35),
		color = Color3.fromRGB(214, 122, 40),
		stripe = Color3.fromRGB(250, 214, 90),
	},
	soda = {
		size = Vector3.new(0.45, 0.8, 0.45),
		color = Color3.fromRGB(200, 40, 48),
		stripe = Color3.fromRGB(240, 240, 240),
	},
	plate = {
		size = Vector3.new(1, 0.2, 1.25),
		color = Color3.fromRGB(70, 76, 82),
		stripe = Color3.fromRGB(112, 120, 128),
	},
}
local PLAIN = {
	size = Vector3.new(0.9, 0.5, 0.7),
	color = Color3.fromRGB(150, 116, 78),
	stripe = Color3.fromRGB(90, 70, 48),
}

local function folderOf(): Folder
	local existing = folder
	if existing ~= nil and existing.Parent ~= nil then
		return existing
	end
	local made = Instance.new("Folder")
	made.Name = "Pickups"
	made.Parent = Workspace
	folder = made
	return made
end

local function still(part: BasePart)
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
end

-- Only this player's client shows the prompt.
function Pickups.private(prompt: ProximityPrompt, player: Player)
	prompt:SetAttribute("OnlyFor", player.UserId)
	CollectionService:AddTag(prompt, "PrivatePrompt")
end

-- Is a player who triggered a prompt really beside it? Triggered is a client's claim.
function Pickups.beside(player: Player, pos: Vector3, reach: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - pos).Magnitude <= reach + 5 -- the walk while the message travels
end

-- The floor in front of a character, short of any wall.
function Pickups.inFront(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.05 then look.Unit else Vector3.zAxis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local wall = Workspace:Raycast(root.Position, look * (Loot.pickup.throw + 0.6), params)
	local out = if wall then math.max(0, wall.Distance - 0.6) else Loot.pickup.throw
	return Pickups.floorAt(root.Position + look * out, { character }) or root.Position - Vector3.new(0, 3, 0)
end

-- The floor under a point, past people and cars (they move away again).
function Pickups.floorAt(pos: Vector3, skip: { Instance }?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = if skip then table.clone(skip) else {}
	for _, name in { "Vehicles", "Pedestrians", "Guards", "Police", "Clerks", "PrisonOfficers" } do
		local crowd = Workspace:FindFirstChild(name)
		if crowd then
			table.insert(ignore, crowd)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -30, 0), params)
	return if hit then hit.Position else nil
end

-- A gun lying on its side, muzzle along the look of `at`; nil when it has no model.
local function gunModel(def: Weapons.WeaponDef, at: CFrame): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skins = if assets then assets:FindFirstChild("Weapons") else nil
	local skin = if skins then skins:FindFirstChild(def.id) else nil
	if skin == nil or not skin:IsA("Model") then
		return nil
	end
	local model = skin:Clone()
	local length = model:GetAttribute("Length")
	if type(length) == "number" and length > 0 then
		model:ScaleTo(model:GetScale() * def.size.Z / length)
	end
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			still(inst)
		end
	end
	local _, box = model:GetBoundingBox() -- a skin is thinner than its handle box
	model:PivotTo(at * CFrame.new(0, box.X / 2 + 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)))
	return model
end

local function boxModel(id: string, at: CFrame): Model
	local look = BOXES[id] or PLAIN
	local model = Instance.new("Model")
	local box = Instance.new("Part")
	box.Name = "Box"
	box.Size = look.size
	box.Color = look.color
	box.Material = Enum.Material.SmoothPlastic
	box.CFrame = at * CFrame.new(0, look.size.Y / 2, 0)
	still(box)
	box.Parent = model
	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Size = Vector3.new(look.size.X * 0.3, look.size.Y + 0.04, look.size.Z + 0.04)
	stripe.Color = look.stripe
	stripe.Material = Enum.Material.SmoothPlastic
	stripe.CFrame = box.CFrame
	still(stripe)
	stripe.Parent = model
	return model
end

local function forget(part: BasePart)
	for i, entry in entries do
		if entry.part == part then
			table.remove(entries, i)
			break
		end
	end
end

-- Makes room: the oldest of this player's when they have too many, and the oldest of all when the city has.
local function trim(by: Player?)
	local mine: { Entry } = {}
	for _, entry in entries do
		if by ~= nil and entry.by == by then
			table.insert(mine, entry)
		end
	end
	local old: BasePart? = nil
	if #mine > Loot.pickup.perPlayer then
		old = mine[1].part
	elseif #entries > Loot.pickup.total then
		old = entries[1].part
	end
	if old then
		forget(old)
		old:Destroy()
	end
end

local function describe(item: Pickup): (string, string)
	local def = Items.list[item.id]
	if def.kind == "weapon" then
		return def.name, if item.rounds > 0 then `{item.rounds} rounds` else ""
	end
	return if item.n > 1 then `{item.n} x {def.name}` else def.name, ""
end

-- Puts it on the floor at pos. take(who, item) hands it over and returns whether all of it is gone; it may lower item.n
-- when only some fits. It must not yield.
function Pickups.put(pos: Vector3, item: Pickup, by: Player?, take: (who: Player, item: Pickup) -> boolean)
	local def = Items.list[item.id]
	if def == nil or item.n < 1 then
		return
	end
	local at = CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	local host = Instance.new("Part") -- the prompt's place; what is seen is the model on it
	host.Name = "Pickup"
	host.Size = Vector3.new(1.5, 1, 1.5)
	host.Transparency = 1
	host.CFrame = at * CFrame.new(0, 0.6, 0)
	still(host)
	host:SetAttribute("Item", item.id)
	local gun = Weapons.list[item.id]
	local model = (if gun then gunModel(gun, at) else nil) or boxModel(item.id, at)
	model.Name = "Look"
	model.Parent = host
	local subject = Instance.new("ObjectValue") -- InteractController lights this up
	subject.Name = "Subject"
	subject.Value = model
	subject.Parent = host
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Loot.pickup.reach
	prompt.RequiresLineOfSight = false
	local function write()
		local name, more = describe(item)
		prompt.ActionText = `Pick up {name}`
		prompt.ObjectText = more
	end
	write()
	if item.owner then
		Pickups.private(prompt, item.owner)
	end
	prompt.Parent = host
	local gone = false
	prompt.Triggered:Connect(function(who: Player)
		if gone or host.Parent == nil or (item.owner ~= nil and item.owner ~= who) then
			return
		end
		if not Pickups.beside(who, host.Position, Loot.pickup.reach) then
			return
		end
		if take(who, item) then
			gone = true
			forget(host)
			host:Destroy()
		else
			write()
		end
	end)
	host.Parent = folderOf()
	table.insert(entries, { part = host, by = by, owner = item.owner })
	trim(by)
	task.delay(Loot.pickup.seconds, function()
		if host.Parent then
			forget(host)
			host:Destroy()
		end
	end)
end

-- Somebody left: the guns they own go with them.
Players.PlayerRemoving:Connect(function(player)
	for i = #entries, 1, -1 do
		local entry = entries[i]
		if entry.owner == player then
			table.remove(entries, i)
			entry.part:Destroy()
		elseif entry.by == player then
			entry.by = nil
		end
	end
end)

return Pickups
