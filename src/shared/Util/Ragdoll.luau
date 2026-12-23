--!strict
-- Ragdoll: one limp body for everybody (players, pedestrians, guards, officers; on the client the ambient crowd), and
-- the over-the-top launches that go with it. limp() swaps every joint for a ball socket, restore() puts them back,
-- fling() throws the body and sets it spinning. Whoever simulates the body calls it (the server for replicated ones).

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Ragdoll = {}

local KEEP: { [string]: boolean } = { RootJoint = true, Root = true } -- the root part rides along with the torso
local MAX_SPIN = 45
local RUBBER = PhysicalProperties.new(0.7, 0.35, 0.45, 1, 2) -- bodies bounce and slide
local rng = Random.new()

function Ragdoll.isLimp(model: Instance): boolean
	return model:GetAttribute("Limp") == true
end

local function own(part: BasePart)
	if RunService:IsServer() and part:IsDescendantOf(Workspace) and part:CanSetNetworkOwnership() then
		part:SetNetworkOwner(nil)
	end
end

function Ragdoll.limp(model: Model)
	if Ragdoll.isLimp(model) then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil then
		return
	end
	model:SetAttribute("Limp", true)
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	local joints: { Motor6D } = {}
	for _, inst in model:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.Anchored = false
			if inst.CustomPhysicalProperties == nil then
				inst.CustomPhysicalProperties = RUBBER
				inst:SetAttribute("Rubber", true)
			end
		elseif inst:IsA("Motor6D") and inst.Part0 and inst.Part1 and inst.Enabled and not KEEP[inst.Name] then
			table.insert(joints, inst)
		end
	end
	for _, motor in joints do
		local a0 = Instance.new("Attachment")
		a0.Name = "RagdollA0"
		a0.CFrame = motor.C0
		a0.Parent = motor.Part0
		local a1 = Instance.new("Attachment")
		a1.Name = "RagdollA1"
		a1.CFrame = motor.C1
		a1.Parent = motor.Part1
		local socket = Instance.new("BallSocketConstraint")
		socket.Name = "Ragdoll"
		socket.Attachment0 = a0
		socket.Attachment1 = a1
		socket.LimitsEnabled = true
		socket.UpperAngle = if motor.Name == "Neck" then 45 else 100
		socket.TwistLimitsEnabled = true
		socket.TwistLowerAngle = -60
		socket.TwistUpperAngle = 60
		socket.Parent = motor.Part0
		local part = motor.Part1 :: BasePart
		if part:GetAttribute("StoodCollide") == nil then
			part:SetAttribute("StoodCollide", part.CanCollide)
		end
		motor.Enabled = false
		part.CanCollide = true
	end
	own(root)
	humanoid.PlatformStand = true
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

-- Back on joints. The caller stands the body up.
function Ragdoll.restore(model: Model)
	if not Ragdoll.isLimp(model) then
		return
	end
	for _, inst in model:GetDescendants() do
		if inst.Name == "Ragdoll" or inst.Name == "RagdollA0" or inst.Name == "RagdollA1" then
			inst:Destroy()
		elseif inst:IsA("Motor6D") then
			inst.Enabled = true
		elseif inst:IsA("BasePart") then
			if inst:GetAttribute("Rubber") then
				inst.CustomPhysicalProperties = nil
				inst:SetAttribute("Rubber", nil)
			end
			local was = inst:GetAttribute("StoodCollide")
			if type(was) == "boolean" then
				inst.CanCollide = was
				inst:SetAttribute("StoodCollide", nil)
			end
		end
	end
	model:SetAttribute("Limp", nil)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.PlatformStand = false
	end
end

-- Throws a body: every limb gets the velocity plus its own bit of chaos, the torso spins at `spin` rad/s.
function Ragdoll.fling(model: Model, velocity: Vector3, spin: number)
	Ragdoll.limp(model)
	spin = math.min(spin, MAX_SPIN)
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local across = if flat.Magnitude > 1 then Vector3.new(0, 1, 0):Cross(flat.Unit) else Vector3.xAxis
	local turn = across * spin + rng:NextUnitVector() * spin * 0.45
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			own(part)
			part.AssemblyLinearVelocity = velocity + rng:NextUnitVector() * velocity.Magnitude * 0.12
			part.AssemblyAngularVelocity = if part.Name == "Torso" or part.Name == "HumanoidRootPart"
				then turn
				else turn + rng:NextUnitVector() * spin * 0.6
		end
	end
end

-- A nudge for a body that is already down.
function Ragdoll.push(part: BasePart, velocity: Vector3)
	if not part.Anchored then
		part.AssemblyLinearVelocity += velocity
		part.AssemblyAngularVelocity += rng:NextUnitVector() * math.min(20, velocity.Magnitude * 0.4)
	end
end

return Ragdoll
