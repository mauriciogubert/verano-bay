--!strict
-- PeopleSoundController: what people and the player's own body sound like (Config/Sounds/People).
--   Other controllers call it for what only they know (moves, hits, things eaten). It watches for the rest itself:
--   players being downed, cuffed, stunned or losing armor, people (tag AnimNpc) running, hurt or falling, police dogs,
--   and the groups of the ambient crowd, which murmur, laugh and clap.
-- Voices are rationed, so that a panicking street is a few screams and not all of them at once.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Armor = require(ReplicatedStorage.Shared.Logic.Armor)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local People = require(ReplicatedStorage.Shared.Config.Sounds.People)
local AmbientCrowd = require(script.Parent.AmbientCrowdController)

local TICK = 0.2
local CROWD_TICK = 0.6
local BEDS = 4
local BED_REACH = 90 -- studs from the camera: further groups have no murmur
local VOICE_REACH = 110
local VOICE_GAP = 0.35 -- seconds between two people's voices
local VOICE_EACH = 5 -- seconds before the same person is heard again
local LOW_HEALTH = 0.35
local LAND_SOFT, LAND_HARD = 18, 60 -- studs/s of fall
local TILTED: { [string]: boolean } = { Slide = true, Dive = true, Prone = true, Vault = true, WallRun = true }
local EATEN = { medkit = People.medkit, bar = People.bar, soda = People.soda, plate = People.plate }

type Bed = { handle: Sfx.Handle, spot: Attachment, next: number }

local PeopleSoundController = {}

local player = Players.LocalPlayer
local rng = Random.new()
local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local heardAt: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local rigs: { [Model]: boolean } = {}
local dogs: { [Model]: number } = {} -- when each barks next
local beds: { [Vector3]: Bed } = {} -- by the group's place
local lastVoice = 0
local lastPanic = -math.huge
local lastHurt = 0
local lastArmor = 0
local lastGear = 0
local nextBeat = 0
local spawnedAt = 0

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function distanceTo(position: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else math.huge
end

-- A sound of a character's body: this player's own in both ears, anybody else's where they are.
local function body(profile: any, character: Model, loud: number?, pitch: number?)
	if character == player.Character then
		Sfx.flat(profile, loud, pitch)
		return
	end
	local root = rootOf(character)
	if root then
		Sfx.play(profile, root.Position, loud, pitch)
	end
end

-- One person's voice, if there is room for it. Who has which voice is chance: their seed.
local function voice(rig: Model, female: any, male: any)
	local root = rootOf(rig)
	local now = os.clock()
	if
		root == nil
		or rig.Parent == nil
		or now - lastVoice < VOICE_GAP
		or now - (heardAt[rig] or -math.huge) < VOICE_EACH
		or distanceTo(root.Position) > VOICE_REACH
	then
		return
	end
	lastVoice = now
	heardAt[rig] = now
	local seed: any = rig:GetAttribute("NpcSeed")
	local high = type(seed) == "number" and seed % 2 == 0
	Sfx.play(if high then female else male, root.Position)
end

-- Moves, from AnimController ------------------------------------------------------------------------------------------

function PeopleSoundController:Jump(character: Model)
	body(People.jump, character)
end

-- A thump for a fall of `speed` studs/s. `state` is the move the body is in as it touches down.
function PeopleSoundController:Land(character: Model, speed: number, state: string)
	if speed < LAND_SOFT or TILTED[state] or state == "Roll" then
		return
	end
	local hard = speed >= LAND_HARD
	body(if hard then People.landHard else People.landSoft, character, math.clamp(speed / LAND_HARD, 0.5, 1.3))
end

function PeopleSoundController:Move(character: Model, from: string, to: string)
	if from == "" then
		return
	end
	if to == "Slide" then
		body(People.slide, character)
	elseif to == "Dive" then
		body(People.dive, character)
	elseif to == "Roll" then
		body(People.roll, character)
	elseif to == "Vault" then
		body(People.vault, character)
	elseif to == "WallRun" or to == "Sidestep" then
		body(People.swish, character)
	elseif to == "Crouch" then
		body(People.crouch, character)
	elseif from == "Crouch" then
		body(People.crouch, character, 0.8, 1.2)
	elseif from == "Dive" then
		body(People.landHard, character)
	end
end

-- Hits, from FeedbackController ---------------------------------------------------------------------------------------

-- This player lost health.
function PeopleSoundController:Hurt()
	Sfx.flat(People.hurt)
	if os.clock() - lastHurt > 1.2 then
		lastHurt = os.clock()
		Sfx.flat(People.painMale, 0.7)
	end
end

function PeopleSoundController:Struck(position: Vector3, headshot: boolean, killed: boolean)
	Sfx.play(People.struck, position, if killed then 1.2 else 1, if headshot then 0.85 else 1)
end

-- What was eaten or put on, from the server's note about it ("Soda: ..."), from CaptionController.
function PeopleSoundController:Consumed(message: string)
	for id, profile in EATEN do
		local def = Items.list[id]
		if def and string.sub(message, 1, #def.name + 1) == `{def.name}:` then
			Sfx.flat(profile)
			return
		end
	end
end

-- People --------------------------------------------------------------------------------------------------------------

local function onState(rig: Model)
	local state = rig:GetAttribute("NpcAnim")
	if state == "flee" or state == "cower" then
		if rng:NextNumber() < 0.6 then
			task.delay(rng:NextNumber(0.05, 1.8), function()
				if state == "cower" and rng:NextNumber() < 0.5 then
					voice(rig, People.gaspFemale, People.gaspMale)
				else
					voice(rig, People.screamFemale, People.screamMale)
				end
			end)
		end
	elseif state == "handsUp" then
		voice(rig, People.gaspFemale, People.gaspMale)
	end
end

-- Limp: the body hits the ground. Whoever is only knocked out groans.
local function onLimp(model: Model)
	if not Ragdoll.isLimp(model) then
		return
	end
	task.delay(0.35, function()
		local root = rootOf(model)
		if root == nil then
			return
		end
		body(People.bodyFall, model)
		if Players:GetPlayerFromCharacter(model) then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local knocked = model:GetAttribute("Pedestrian") == true or model:GetAttribute("NpcDown") == true
		if knocked and humanoid and humanoid.Health > 0 then
			task.wait(1.4)
			if Ragdoll.isLimp(model) and humanoid.Health > 0 then
				voice(model, People.groanFemale, People.groanMale)
			end
		elseif rng:NextNumber() < 0.45 then
			voice(model, People.cryFemale, People.cryMale)
		end
	end)
end

local function watchRig(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	rigs[inst] = true
	if watched[inst] then
		return
	end
	watched[inst] = true
	inst:GetAttributeChangedSignal("NpcAnim"):Connect(function()
		onState(inst)
	end)
	inst:GetAttributeChangedSignal("HitAt"):Connect(function()
		if inst:GetAttribute("HitAt") ~= nil then
			voice(inst, People.painFemale, People.painMale)
		end
	end)
	inst:GetAttributeChangedSignal("Limp"):Connect(function()
		onLimp(inst)
	end)
end

-- Gunfire in a crowded street: one scream from many throats.
local function onPanic()
	local at: any = Workspace:GetAttribute("PanicAt")
	if typeof(at) ~= "Vector3" or os.clock() - lastPanic < 12 or distanceTo(at) > 200 then
		return
	end
	local near = 0
	for rig in rigs do
		local root = rootOf(rig)
		if root and rig.Parent and (root.Position - at).Magnitude < 90 then
			near += 1
		end
	end
	if near >= 4 then
		lastPanic = os.clock()
		Sfx.play(People.crowdScream, at)
	end
end

-- Players -------------------------------------------------------------------------------------------------------------

local function watchCharacter(owner: Player, character: Model)
	if owner == player then
		spawnedAt = os.clock()
	end
	if watched[character] then
		return
	end
	watched[character] = true
	character:GetAttributeChangedSignal("Limp"):Connect(function()
		onLimp(character)
	end)
end

local function watchPlayer(owner: Player)
	local wasDowned = owner:GetAttribute("Downed") == true
	owner:GetAttributeChangedSignal("Downed"):Connect(function()
		local downed = owner:GetAttribute("Downed") == true
		if downed == wasDowned then
			return
		end
		wasDowned = downed
		local character = owner.Character
		if character == nil then
			return
		end
		if downed then
			body(People.painMale, character)
		else
			body(People.respawn, character)
		end
	end)
	owner:GetAttributeChangedSignal("Jailed"):Connect(function()
		local character = owner.Character
		if character and owner:GetAttribute("Jailed") == true then
			body(People.cuffs, character)
		end
	end)
	owner:GetAttributeChangedSignal("StunnedUntil"):Connect(function()
		-- A tumble sets the same attribute and goes limp: only a taser leaves the body standing.
		task.delay(0.15, function()
			local character = owner.Character
			local untilTime = owner:GetAttribute("StunnedUntil")
			if
				character
				and not Ragdoll.isLimp(character)
				and type(untilTime) == "number"
				and untilTime > Workspace:GetServerTimeNow()
			then
				body(People.stun, character)
			end
		end)
	end)
	owner.CharacterAdded:Connect(function(character)
		watchCharacter(owner, character)
	end)
	if owner.Character then
		watchCharacter(owner, owner.Character)
	end
end

-- This player's armor: a knock on the plates, the crack when a piece gives out, buckles when one goes on.
local function watchArmor()
	for _, region in Armor.REGIONS do
		local name, capName = Armor.ATTRIBUTE[region], Armor.CAP_ATTRIBUTE[region]
		local left = (player:GetAttribute(name) :: number?) or 0
		local cap = (player:GetAttribute(capName) :: number?) or 0
		player:GetAttributeChangedSignal(name):Connect(function()
			local was = left
			left = (player:GetAttribute(name) :: number?) or 0
			-- The cap may arrive just after: a piece taken off is not one that broke.
			task.defer(function()
				if left >= was or ((player:GetAttribute(capName) :: number?) or 0) <= 0 then
					return
				end
				if left <= 0 then
					Sfx.flat(People.armorBreak)
				elseif os.clock() - lastArmor > 0.2 then
					lastArmor = os.clock()
					Sfx.flat(People.armorHit)
				end
			end)
		end)
		player:GetAttributeChangedSignal(capName):Connect(function()
			local was = cap
			cap = (player:GetAttribute(capName) :: number?) or 0
			local now = os.clock()
			-- The wardrobe has its own sound, and one piece can raise two caps.
			if cap > was and now - spawnedAt > 3 and now - lastGear > 0.2 and not Modal.isOpen("Store") then
				lastGear = now
				Sfx.flat(People.gearOn)
			end
		end)
	end
end

-- The heart, faster the less is left.
local function beat(now: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 or now < nextBeat then
		return
	end
	local share = humanoid.Health / math.max(1, humanoid.MaxHealth)
	local downed = player:GetAttribute("Downed") == true
	if share < LOW_HEALTH or downed then
		local calm = math.clamp(share / LOW_HEALTH, 0, 1)
		nextBeat = now + (if downed then 1.5 else 0.65 + 0.55 * calm)
		Sfx.flat(People.heart, if downed then 0.8 else 1.1 - 0.3 * calm)
	end
end

-- Police dogs ---------------------------------------------------------------------------------------------------------

local function watchDog(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	dogs[inst] = 0
	if watched[inst] then
		return
	end
	watched[inst] = true
	inst:GetAttributeChangedSignal("BiteAt"):Connect(function()
		local root = rootOf(inst)
		if root then
			Sfx.play(People.growl, root.Position)
		end
	end)
	task.spawn(function()
		local humanoid = inst:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			local fled = humanoid.WalkSpeed > 30
			humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
				local root = rootOf(inst)
				if not fled and humanoid.WalkSpeed > 30 and root then
					fled = true -- shot: it runs for it
					Sfx.play(People.whimper, root.Position)
				end
			end)
		end
	end)
end

local function barks(now: number)
	for dog, at in dogs do
		local root = rootOf(dog)
		local humanoid = dog:FindFirstChildOfClass("Humanoid")
		if now < at or root == nil or humanoid == nil or distanceTo(root.Position) > 200 then
			continue
		end
		dogs[dog] = now + rng:NextNumber(1.2, 3)
		local moving = root.AssemblyLinearVelocity.Magnitude > 6
		if humanoid.WalkSpeed <= 30 then
			Sfx.play(if moving then People.bark else People.growl, root.Position)
		end
	end
end

-- Crowds --------------------------------------------------------------------------------------------------------------

local function dropBed(key: Vector3)
	local bed = beds[key]
	if bed then
		beds[key] = nil
		bed.handle:stop(1)
		task.delay(1.1, function()
			bed.spot:Destroy()
		end)
	end
end

local function crowds(now: number)
	local near: { { at: Vector3, size: number, lively: boolean, d: number } } = {}
	for _, group in AmbientCrowd:Gatherings() do
		local d = distanceTo(group.at)
		if d < BED_REACH then
			table.insert(near, { at = group.at, size = group.size, lively = group.lively, d = d })
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	local wanted: { [Vector3]: boolean } = {}
	for i = 1, math.min(#near, BEDS) do
		local group = near[i]
		local share = math.clamp(group.size / 5, 0.4, 1.2)
		wanted[group.at] = true
		local bed = beds[group.at]
		if bed == nil then
			local spot = Instance.new("Attachment")
			spot.Name = "Murmur"
			spot.Parent = Workspace.Terrain
			spot.WorldPosition = group.at
			local which = math.floor(math.abs(group.at.X + group.at.Z)) % #People.murmurs + 1
			local handle = Sfx.loop(People.murmurs[which], spot, 0)
			bed = { handle = handle, spot = spot, next = now + rng:NextNumber(1, 6) }
			beds[group.at] = bed
		end
		local mine = bed :: Bed
		mine.handle:volume(share, 0.5)
		if group.lively and now >= mine.next then
			mine.next = now + rng:NextNumber(5, 11)
			Sfx.play(if rng:NextNumber() < 0.55 then People.applause else People.laughter, group.at, share)
		end
	end
	for key in beds do
		if not wanted[key] then
			dropBed(key)
		end
	end
end

local function track(tag: string, add: (Instance) -> (), remove: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(remove)
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
end

function PeopleSoundController:Start()
	for _, profile in { People.jump, People.landSoft, People.hurt, People.heart, People.roll, People.slide } do
		Sfx.warm(profile, true)
	end
	track("AnimNpc", watchRig, function(inst)
		rigs[inst :: Model] = nil
	end)
	track("PoliceDog", watchDog, function(inst)
		dogs[inst :: Model] = nil
	end)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	watchArmor()
	player:GetAttributeChangedSignal("Keycard"):Connect(function()
		if player:GetAttribute("Keycard") == true then
			Sfx.flat(People.keycard)
		end
	end)
	Workspace:GetAttributeChangedSignal("PanicAt"):Connect(onPanic)
	task.spawn(function()
		local crowdAt = 0
		while true do
			task.wait(TICK)
			local now = os.clock()
			beat(now)
			barks(now)
			if now - crowdAt >= CROWD_TICK then
				crowdAt = now
				crowds(now)
			end
		end
	end)
end

return PeopleSoundController
