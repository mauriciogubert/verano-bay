--!strict
-- LootService: searching the dead. Everything tagged "Lootable" (PedestrianService and NpcRig tag each body they lay
-- down: people in the street, clerks, guards, officers, SWAT, soldiers, drivers pulled out of a car) gets a "Search"
-- prompt on its torso, so it goes wherever the body rolls. The first to hold it out empties the pockets (Logic/Loot):
-- cash, supplies, and the gun they held with some rounds. A gun got this way is only carried
-- (InventoryService:GiveLoose). What does not fit is left on the ground (Util/Pickups).
--   * The ambient crowd exists only on the clients. CitizenBody(pos) asks for a marker where such a body came to rest:
--     an invisible part that only the killer's client shows a prompt for. The claim is worth little on purpose (a few
--     at once, then one now and then, near the player, just after a reported CitizenHurt; Config/Loot.citizen).
--   * Not on police duty, in a cell, a seat or a quick-time event (InventoryService:CanHandle).
-- No crime of its own: whatever put the body there was one already.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Loot)
local Items = require(Shared.Config.Items)
local Logic = require(Shared.Logic.Loot)
local Net = require(Shared.Net.Net)
local RateLimiter = require(Shared.Net.RateLimiter)
local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local WitnessService = require(script.Parent.WitnessService)
local Notify = require(script.Parent.Parent.Util.Notify)
local Pickups = require(script.Parent.Parent.Util.Pickups)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local TAG = "Lootable"

local LootService = {}

local bodies: { Model } = {} -- oldest first
local markers: { [Player]: { BasePart } } = {}
local citizens = RateLimiter.new(1 / Config.citizen.every, Config.citizen.burst)
local rng = Random.new()
local folder: Folder

-- Hands everything over and says what it was. pos: where the body lies.
local function give(player: Player, find: Logic.Find, pos: Vector3, body: Instance?)
	local got: { string } = {}
	local left = false
	if find.cash > 0 and EconomyService:Grant(player, find.cash, "loot") then
		table.insert(got, `${find.cash}`)
	end
	for _, item in find.items do
		local n = InventoryService:Give(player, item.id, item.n)
		local name = Items.list[item.id].name
		if n > 0 then
			table.insert(got, if n > 1 then `{n} x {name}` else name)
		end
		if n < item.n then
			InventoryService:PutDown(pos, item.id, item.n - n, 0, player, body)
			left = true
		end
	end
	local gun = find.gun
	if gun ~= nil then
		local name = Items.list[gun].name
		local what, rounds = InventoryService:GiveLoose(player, gun, find.rounds)
		if what == "gun" then
			table.insert(got, if rounds > 0 then `{name}, {rounds} rounds` else name)
		elseif what == "rounds" and rounds > 0 then
			table.insert(got, `{rounds} {name} rounds`)
		elseif what == "full" then
			InventoryService:PutDown(pos, gun, 1, find.rounds, player, body)
			left = true
		end
	end
	if #got > 0 then
		Notify.send(player, `Found: {table.concat(got, ", ")}`, "good")
	elseif not left then
		Notify.send(player, "Nothing on them", "info")
	end
	if left then
		Notify.send(player, "Your hands are full: the rest is on the ground", "info")
	end
end

-- The prompt on `host`. roll() says what is found; it runs once, for whoever is first.
local function offer(host: BasePart, name: string, only: Player?, roll: () -> Logic.Find)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LootPrompt"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.ActionText = "Search"
	prompt.ObjectText = name
	prompt.HoldDuration = Config.holdSeconds
	prompt.MaxActivationDistance = Config.reach
	prompt.RequiresLineOfSight = false
	if only then
		Pickups.private(prompt, only)
	end
	prompt.Parent = host
	local searched = false
	prompt.Triggered:Connect(function(player: Player)
		if searched or not host:IsDescendantOf(Workspace) or (only ~= nil and only ~= player) then
			return
		end
		if not Pickups.beside(player, host.Position, Config.reach) then
			return
		end
		local ok, why = InventoryService:CanHandle(player)
		if not ok then
			if why then
				Notify.send(player, why, "info")
			end
			return
		end
		searched = true
		local pos = host.Position
		prompt:Destroy()
		give(player, roll(), pos, host.Parent)
	end)
end

local function onBody(inst: Instance)
	if not inst:IsA("Model") or inst:FindFirstChild("LootPrompt", true) ~= nil then
		return
	end
	local rig: Model = inst
	local host = rig:FindFirstChild("Torso") or rig:FindFirstChild("HumanoidRootPart")
	if host == nil or not host:IsA("BasePart") then
		return
	end
	local kind = Logic.kindOf(rig:GetAttribute("Kit"), rig:GetAttribute("NpcName"))
	offer(host, Config.pockets[kind].name, nil, function()
		local held = rig:FindFirstChild("HeldGun")
		local find = Logic.roll(kind, if held then held:GetAttribute("WeaponId") else nil, rng)
		if held then
			held:Destroy() -- it is out of their hand now
		end
		return find
	end)
	table.insert(bodies, rig)
	rig.Destroying:Once(function()
		local i = table.find(bodies, rig)
		if i then
			table.remove(bodies, i)
		end
	end)
	if #bodies > Config.maxBodies then
		(table.remove(bodies, 1) :: Model):Destroy()
	end
end

local function dropMarker(player: Player, marker: BasePart)
	local mine = markers[player]
	local i = if mine then table.find(mine, marker) else nil
	if mine and i then
		table.remove(mine, i)
	end
	marker:Destroy()
end

-- A client says one of its own citizens died there.
local function onCitizenBody(player: Player, pos: Vector3)
	local rules = Config.citizen
	local at = PlayerPositions.of(player)
	local mine = markers[player]
	if at == nil or mine == nil or (at - pos).Magnitude > rules.range or player:GetAttribute("Jailed") == true then
		return
	end
	if not WitnessService:HurtCitizen(player, rules.hurtWithin) then
		return
	end
	if #mine >= rules.atOnce or not citizens:allow(tostring(player.UserId), os.clock()) then
		return
	end
	local marker = Instance.new("Part")
	marker.Name = "CitizenBody"
	marker.Size = Vector3.new(1, 1, 1)
	marker.Transparency = 1
	marker.Anchored = true
	marker.CanCollide, marker.CanQuery, marker.CanTouch = false, false, false
	marker.Position = pos
	offer(marker, Config.pockets.civilian.name, player, function()
		task.defer(dropMarker, player, marker)
		return Logic.roll("civilian", nil, rng)
	end)
	marker.Parent = folder
	table.insert(mine, marker)
	task.delay(rules.seconds, dropMarker, player, marker)
end

function LootService:Init()
	folder = Instance.new("Folder")
	folder.Name = "CitizenBodies"
	folder.Parent = Workspace
	Net.onServerEvent("CitizenBody", onCitizenBody)
	Players.PlayerAdded:Connect(function(player)
		markers[player] = markers[player] or {}
	end)
	for _, player in Players:GetPlayers() do
		markers[player] = markers[player] or {}
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, marker in markers[player] or {} do
			marker:Destroy()
		end
		markers[player] = nil
		citizens:forget(tostring(player.UserId))
	end)
end

function LootService:Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(onBody)
	for _, rig in CollectionService:GetTagged(TAG) do
		onBody(rig)
	end
end

-- Tests: bodies waiting, and one player's markers.
function LootService:GetStats(player: Player?): { [string]: number }
	return { bodies = #bodies, markers = if player and markers[player] then #markers[player] else 0 }
end

return LootService
