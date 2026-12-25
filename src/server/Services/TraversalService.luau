--!strict
-- Lifts and rappel lines at heist sites. All movement is started and checked on the server.
--   Lift (tag): a part with attributes To (the LiftId of the part it leads to), LiftId and Label. Riders come out on
--     the far part's front side.
--   RappelAnchor (tag): a part at a roof edge whose front faces outwards, attributes Drop (studs down to the window),
--     Out (studs from the wall) and SwingIn (studs from the hanging point to the floor inside). It stands inside a
--     Robbery model. The rope lowers the player to the window; once an entry window is open they swing in.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Notify = require(script.Parent.Parent.Util.Notify)

local ROPE_SPEED = 16
local HANG_SECONDS = 75 -- then the rope is hauled back up
local REACH = 14

type Line = {
	player: Player,
	character: Model,
	root: BasePart,
	anchor: BasePart,
	site: Model?,
	depth: number,
	drop: number,
	since: number,
	rope: Beam,
	top: Attachment,
	grip: Attachment,
}

local TraversalService = {}

local lines: { [Player]: Line } = {}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or humanoid.SeatPart ~= nil then
		return nil
	end
	if player:GetAttribute("Downed") == true or player:GetAttribute("Jailed") == true then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function prompt(part: BasePart, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = part
	return p
end

-- Lifts ----------------------------------------------------------------------------------------

local function setupLift(part: BasePart, byId: { [string]: BasePart })
	local to = part:GetAttribute("To")
	local target = if type(to) == "string" then byId[to] else nil
	if target == nil then
		return -- an arrival-only door
	end
	local p = prompt(part, (part:GetAttribute("Label") :: string?) or "Ride lift", "Lift", 0.8)
	p.Triggered:Connect(function(player: Player)
		local root = rootOf(player)
		if root == nil or lines[player] or (root.Position - part.Position).Magnitude > REACH then
			return
		end
		local at = target.CFrame * CFrame.new(0, 0, -target.Size.Z / 2 - 4)
		pcall(function()
			player:RequestStreamAroundAsync(at.Position, 4)
		end)
		if rootOf(player) == root then
			(player.Character :: Model):PivotTo(at)
		end
	end)
end

-- Rappel ---------------------------------------------------------------------------------------

local function hangFrame(line: Line): CFrame
	local out = (line.anchor:GetAttribute("Out") :: number?) or 3
	-- Facing the building: the anchor's front looks out, so the climber looks back.
	return line.anchor.CFrame * CFrame.new(0, -line.depth, -out) * CFrame.Angles(0, math.pi, 0)
end

local function finish(line: Line, to: CFrame?)
	if lines[line.player] ~= line then
		return
	end
	lines[line.player] = nil
	line.rope:Destroy()
	line.top:Destroy()
	line.grip:Destroy()
	if line.root.Parent then
		line.root.Anchored = false
		if to then
			line.character:PivotTo(to)
		end
		line.root.AssemblyLinearVelocity = Vector3.zero
	end
	if line.player.Parent == Players then
		line.player:SetAttribute("Rappelling", false)
	end
end

local function siteOf(part: Instance): Model?
	local node = part:FindFirstAncestorWhichIsA("Model")
	while node and not CollectionService:HasTag(node, "Robbery") do
		node = node:FindFirstAncestorWhichIsA("Model")
	end
	return node
end

-- An entry window is open once RobberyService has made its step part vanish.
local function windowOpen(site: Model?): boolean
	if site == nil then
		return true
	end
	for _, d in site:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("EntryWindow") == true and d.Transparency >= 1 then
			return true
		end
	end
	return false
end

local function clip(anchor: BasePart, player: Player)
	local root = rootOf(player)
	if root == nil or lines[player] or (root.Position - anchor.Position).Magnitude > REACH then
		return
	end
	if player:GetAttribute("Police") == true then
		Notify.send(player, "Cops take the lift", "info")
		return
	end
	local site = siteOf(anchor)
	local state = site and site:GetAttribute("State")
	if site and state ~= "OPEN" and state ~= "IN_PROGRESS" then
		Notify.send(player, "Shutters are down. Come back when the job opens.", "info")
		return
	end
	local top = Instance.new("Attachment")
	top.Parent = anchor
	local grip = Instance.new("Attachment")
	grip.Position = Vector3.new(0, 1.2, -0.8)
	grip.Parent = root
	local rope = Instance.new("Beam")
	rope.Attachment0, rope.Attachment1 = top, grip
	rope.Width0, rope.Width1 = 0.18, 0.18
	rope.FaceCamera = true
	rope.Color = ColorSequence.new(Color3.fromRGB(28, 28, 30))
	rope.LightInfluence = 1
	rope.Transparency = NumberSequence.new(0)
	rope.Parent = anchor
	local line: Line = {
		player = player,
		character = player.Character :: Model,
		root = root,
		anchor = anchor,
		site = site,
		depth = 0,
		drop = (anchor:GetAttribute("Drop") :: number?) or 30,
		since = os.clock(),
		rope = rope,
		top = top,
		grip = grip,
	}
	lines[player] = line
	player:SetAttribute("Rappelling", true)
	root.Anchored = true
	line.character:PivotTo(hangFrame(line))
	Notify.send(player, "Going down. Open a window when you reach it.", "info")
end

local function step(dt: number)
	for player, line in lines do
		if player.Character ~= line.character or line.root.Parent == nil or rootOf(player) == nil then
			finish(line, nil)
			continue
		end
		if line.depth < line.drop then
			line.depth = math.min(line.drop, line.depth + ROPE_SPEED * dt)
			line.character:PivotTo(hangFrame(line))
		elseif windowOpen(line.site) then
			local inward = (line.anchor:GetAttribute("SwingIn") :: number?) or 10
			finish(line, hangFrame(line) * CFrame.new(0, 0, -inward))
		elseif os.clock() - line.since > HANG_SECONDS then
			Notify.send(player, "The rope was hauled back up", "info")
			finish(line, line.anchor.CFrame * CFrame.new(0, 3, 8))
		end
	end
end

function TraversalService:Start()
	local byId: { [string]: BasePart } = {}
	for _, part in CollectionService:GetTagged("Lift") do
		local id = part:GetAttribute("LiftId")
		if part:IsA("BasePart") and type(id) == "string" then
			byId[id] = part
		end
	end
	for _, part in byId do
		setupLift(part, byId)
	end
	for _, anchor in CollectionService:GetTagged("RappelAnchor") do
		if anchor:IsA("BasePart") then
			prompt(anchor, "Rappel", "Rope", 1).Triggered:Connect(function(player: Player)
				clip(anchor, player)
			end)
		end
	end
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player: Player)
		local line = lines[player]
		if line then
			finish(line, nil)
		end
	end)
end

return TraversalService
