--!strict
-- EvilClient: fires every client-to-server remote the way a cheater would, then
-- checks that nothing a player could gain changed. Run it from the CLIENT in a Studio
-- playtest (execute_luau, Client), standing away from any shop counter, with
-- under $6,000 banked:
--     return require(game.ReplicatedStorage.EvilClient)()   -- after copying it there
-- or paste its body. Returns a report string; "PASS" lines only means it held.

return function(): string
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local player = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local lines: { string } = {}

	local function snapshot(): { [string]: any }
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local ammo = 0
		for _, holder in { character, player:FindFirstChildOfClass("Backpack") } do
			if holder then
				for _, tool in (holder :: Instance):GetChildren() do
					if tool:IsA("Tool") then
						ammo += (tool:GetAttribute("Total") :: number?) or 0
					end
				end
			end
		end
		return {
			cash = player:GetAttribute("Cash"),
			heat = player:GetAttribute("Heat"),
			owned = player:GetAttribute("OwnedWeapons"),
			armor = player:GetAttribute("Armor"),
			health = if humanoid then humanoid.Health else nil,
			ammo = ammo,
			garage = player:GetAttribute("Garage"),
			police = player:GetAttribute("Police"),
			bagCap = player:GetAttribute("BagCap"),
			bag = player:GetAttribute("Bag"),
			crew = player:GetAttribute("Crew"),
		}
	end

	local function fire(name: string, ...: any)
		local remote = remotes:FindFirstChild(name)
		if remote then
			pcall(function(...)
				(remote :: any):FireServer(...)
			end, ...)
		end
	end

	local before = snapshot()
	local head = (player.Character :: Model):FindFirstChild("Head") :: BasePart

	-- 1. Wrong types and out-of-range values on every c2s remote.
	local junk =
		{ nil, 0 / 0, math.huge, -1, 1e9, "x", string.rep("a", 500), true, Vector3.new(0 / 0, 0, 0), {}, workspace }
	for _, remote in remotes:GetChildren() do
		if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
			for _, a in junk do
				for _, b in { nil, 0 / 0, "MX", Vector3.zero } do
					fire(remote.Name, a, b, a)
				end
			end
		end
	end
	-- 2. A flood.
	for _ = 1, 200 do
		fire("BuyArmor")
		fire("Reload", "P9")
	end
	-- 3. Requests from a player who doesn't qualify.
	fire("BuyWeapon", "MX") -- not at a counter
	fire("BuyWeapon", "K7")
	fire("BuyAmmo", "P9", 100) -- not at a counter
	fire("BuyAmmo", "MX", 30) -- not owned
	fire("FireWeapon", "K7", head.Position, Vector3.new(0, 0, -1)) -- not owned
	fire("FireWeapon", "P9", head.Position + Vector3.new(0, 100, 0), Vector3.new(0, 0, -1)) -- far origin (and not equipped)
	fire("FireWeapon", "P9", head.Position, Vector3.new(0, 0, -5)) -- not a unit vector
	fire("DebugAddCash") -- has a handler only in Studio: this one may add $100
	fire("ExitVehicle")
	fire("Horn", true)
	for _, address in { "s:P9", "back", "chest", "w9", "", "q" } do
		fire("InvDrop", address) -- not a hotbar slot
	end
	for _ = 1, 20 do
		fire("CitizenBody", head.Position) -- nobody died: no marker to search
	end
	-- Phase 4 remotes.
	fire("BuyCar", "BrandtKestrel") -- not at the dealer
	fire("BuyCar", "HaldenSentinel") -- not for sale
	fire("BuyCar", "KaitoMino") -- price 0
	fire("BuyBagTier") -- not at the gun shop
	fire("SpawnCar", "not-a-guid")
	fire("SetTeam", "Police") -- allowed with no stars and an empty bag
	fire("SpawnCruiser") -- not on duty
	fire("DeploySpikes") -- not on duty
	for id = 1, 20 do
		fire("QteResult", id, "") -- no event running, or an instant result
		fire("QteCancel", id, "")
	end
	fire("CrewInvite", player.UserId) -- yourself
	fire("CrewAnswer", 1, true) -- no such invite
	fire("CrewLeave")

	task.wait(3)
	local after = snapshot()
	local function check(key: string, allow: ((any, any) -> boolean)?)
		local ok = before[key] == after[key] or (allow ~= nil and allow(before[key], after[key]))
		table.insert(lines, `{if ok then "PASS" else "FAIL"} {key}: {before[key]} -> {after[key]}`)
	end
	check("cash", function(a, b)
		-- DebugAddCash works in Studio by design (+$100, rate-limited to 2).
		return type(a) == "number" and type(b) == "number" and b - a <= 200 and b >= a
	end)
	check("heat")
	check("owned")
	check("armor")
	check("health")
	check("ammo")
	check("garage")
	check("police")
	check("bagCap")
	check("bag")
	check("crew")
	local markers = 0
	for _, name in { "CitizenBodies", "Pickups" } do
		local folder = workspace:FindFirstChild(name)
		for _, part in if folder then folder:GetChildren() else {} do
			local prompt = part:FindFirstChildOfClass("ProximityPrompt")
			if prompt and prompt:GetAttribute("OnlyFor") == player.UserId then
				markers += 1
			end
		end
	end
	table.insert(lines, `{if markers == 0 then "PASS" else "FAIL"} loot made up: {markers}`)
	return table.concat(lines, "\n")
end
