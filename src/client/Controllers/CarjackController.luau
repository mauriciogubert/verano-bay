--!strict
-- CarjackController: decides, every frame, which "Threaten" prompts the local player can see.
-- It handles both traffic drivers (TrafficService) and store clerks (ClerkService): each puts a
-- ProximityPrompt named ThreatenPrompt on its rig's Head and tags it "ThreatenPrompt".
--   A prompt is shown (Enabled locally) only while
--     * the local player has a gun out (a Tool with a WeaponId other than STUN),
--     * is alive, not downed and not seated, and
--     * the screen-centre camera ray (the one WeaponController aims with) hits that rig, or
--       the car it sits in, within RANGE studs of the player. Touch gets a 6 degree assist
--       toward the rig's head, like the touch aim assist.
--   While a driver's prompt is shown, that car's hold-to-carjack door prompt is pushed out of
--   range locally, so the two never fight over the E key.
-- The server never trusts any of this: it re-validates every Triggered (gun, distance, line of
-- sight, car speed). Nothing here talks to the server.
-- A prompt whose server-owned "Blocked" attribute is true is never shown (the client never writes it):
-- ClerkService sets it while a clerk's hands are up.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TAG = "ThreatenPrompt"
local RANGE = 30 -- studs from the player's body
local RAY_LENGTH = 90 -- the camera sits behind the shoulder, so the ray starts further back
local ASSIST_DEGREES = 6

local CarjackController = {}

local player = Players.LocalPlayer
local prompts: { [ProximityPrompt]: boolean } = {}
local suppressed: { [ProximityPrompt]: number } = {} -- door prompt -> its real MaxActivationDistance
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local rayChar: Model? = nil

local function track(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		inst.Enabled = false -- hidden until the first frame says otherwise
		prompts[inst] = true
	end
end

local function untrack(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		prompts[inst] = nil
	end
end

local function isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function holdsGun(char: Model): boolean
	local tool = char:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("WeaponId") else nil
	return type(id) == "string" and id ~= "STUN"
end

-- The rig a prompt belongs to and the car it sits in (nil for a clerk).
local function targetOf(prompt: ProximityPrompt): (Model?, Model?)
	local head = prompt.Parent
	local rig = head and head.Parent
	if rig == nil or not rig:IsA("Model") then
		return nil, nil
	end
	local parent = rig.Parent
	local car = if parent and parent:IsA("Model") and parent:GetAttribute("VehicleId") ~= nil then parent else nil
	return rig, car
end

local function doorPromptOf(car: Model): ProximityPrompt?
	local root = car.PrimaryPart
	local door = root and root:FindFirstChild("Door")
	local prompt = door and door:FindFirstChild("EnterPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		return prompt
	end
	return nil
end

-- Which prompt (if any) the player is aiming at.
local function aimedPrompt(camera: Camera, char: Model, root: BasePart): ProximityPrompt?
	if rayChar ~= char then
		rayChar = char
		-- Store models (counters, shelves) are skipped like the server's sight check does, so a clerk behind
		-- the counter can be aimed at.
		local map = Workspace:FindFirstChild("Map")
		local stores = if map ~= nil then map:FindFirstChild("Robberies") else nil
		rayParams.FilterDescendantsInstances = if stores ~= nil then { char, stores } else { char }
	end
	local owner: { [Instance]: ProximityPrompt } = {}
	for prompt in prompts do
		if prompt:GetAttribute("Blocked") == true then
			continue
		end
		local rig, car = targetOf(prompt)
		if rig then
			owner[rig] = prompt
		end
		if car then
			owner[car] = prompt
		end
	end
	local size = camera.ViewportSize
	local ray = camera:ViewportPointToRay(size.X / 2, size.Y / 2)
	local result = Workspace:Raycast(ray.Origin, ray.Direction.Unit * RAY_LENGTH, rayParams)
	if result and (result.Position - root.Position).Magnitude <= RANGE then
		local node: Instance? = result.Instance
		while node and node ~= Workspace do
			local found = owner[node]
			if found then
				return found
			end
			node = node.Parent
		end
	end
	if isTouch() then
		local best: ProximityPrompt? = nil
		local bestAngle = math.rad(ASSIST_DEGREES)
		for prompt in prompts do
			if prompt:GetAttribute("Blocked") == true then
				continue
			end
			local head = prompt.Parent
			if head and head:IsA("BasePart") and (head.Position - root.Position).Magnitude <= RANGE then
				local to = head.Position - ray.Origin
				local angle = math.acos(math.clamp(to.Unit:Dot(ray.Direction.Unit), -1, 1))
				if angle < bestAngle then
					best, bestAngle = prompt, angle
				end
			end
		end
		return best
	end
	return nil
end

local function update()
	local camera = Workspace.CurrentCamera
	local char = player.Character
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local aimed: ProximityPrompt? = nil
	if
		camera
		and char
		and humanoid
		and root
		and root:IsA("BasePart")
		and humanoid.Health > 0
		and humanoid.SeatPart == nil
		and player:GetAttribute("Downed") ~= true
		and player:GetAttribute("Police") ~= true -- the server refuses on-duty police: treat them as unarmed
		and holdsGun(char)
	then
		aimed = aimedPrompt(camera, char, root)
	end

	local wanted: { [ProximityPrompt]: boolean } = {}
	for prompt in prompts do
		local on = prompt == aimed and prompt:GetAttribute("Blocked") ~= true
		if prompt.Enabled ~= on then
			prompt.Enabled = on
		end
		if on then
			local _, car = targetOf(prompt)
			local door = if car then doorPromptOf(car) else nil
			if door then
				wanted[door] = true
			end
		end
	end

	-- Push the held-up car's carjack prompt out of range; give it back when we look away.
	for door, distance in suppressed do
		if door.Parent == nil then
			suppressed[door] = nil
		elseif not wanted[door] then
			door.MaxActivationDistance = distance
			suppressed[door] = nil
		end
	end
	for door in wanted do
		if suppressed[door] == nil then
			suppressed[door] = door.MaxActivationDistance
			door.MaxActivationDistance = 0
		end
	end
end

function CarjackController:Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	for _, inst in CollectionService:GetTagged(TAG) do
		track(inst)
	end
	RunService.RenderStepped:Connect(update)
end

return CarjackController
