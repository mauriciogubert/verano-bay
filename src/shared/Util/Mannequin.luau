--!strict
-- Client: a living picture of a character in a ViewportFrame, standing slightly turned and looking at the pointer.

local Mannequin = {}

export type Doll = { view: ViewportFrame, world: WorldModel, model: Model?, root: BasePart?, neck: Motor6D? }

local DROP = {
	"LuaSourceContainer",
	"Sound",
	"AudioEmitter",
	"LayerCollector",
	"ParticleEmitter",
	"Highlight",
	"ProximityPrompt",
	"Light",
	"ForceField",
}
local FOV = 28

function Mannequin.new(parent: Instance): Doll
	local view = Instance.new("ViewportFrame")
	view.Name = "Character"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(170, 170, 176)
	view.LightColor = Color3.fromRGB(230, 226, 216)
	view.LightDirection = Vector3.new(0.5, -0.8, 1)
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.1, -13.2), Vector3.new(0, 0.1, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = view
	view.Parent = parent
	return { view = view, world = world, model = nil, root = nil, neck = nil }
end

function Mannequin.clear(doll: Doll)
	if doll.model ~= nil then
		doll.model:Destroy()
	end
	doll.model, doll.root, doll.neck = nil, nil, nil
end

-- Copies the character as it looks now.
function Mannequin.show(doll: Doll, character: Model)
	Mannequin.clear(doll)
	local was = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = was
	if copy == nil then
		return
	end
	for _, d in copy:GetDescendants() do
		for _, class in DROP do
			if d:IsA(class) then
				d:Destroy()
				break
			end
		end
	end
	local root = copy:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = copy:FindFirstChild("Torso")
	if root == nil or torso == nil then
		copy:Destroy()
		return
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Motor6D") then
			-- Standing straight, whatever the real one is doing (crawling, aiming).
			d.C0 = CFrame.new(d.C0.Position) * d.C1.Rotation
			d.Transform = CFrame.identity
		end
	end
	local joint = root:FindFirstChildWhichIsA("Motor6D")
	if joint ~= nil then
		joint.C0 = joint.C0.Rotation
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	root.CFrame = CFrame.new()
	copy.Parent = doll.world
	doll.model, doll.root, doll.neck = copy, root, torso:FindFirstChild("Neck") :: Motor6D?
end

-- dx, dy: where the pointer is from the figure's face, in art pixels (right and down positive).
function Mannequin.look(doll: Doll, dx: number, dy: number)
	local root = doll.root
	if root == nil then
		return
	end
	-- The camera stands in front of the figure, so its right is the figure's left.
	local turn, nod = math.atan(dx / 40), math.atan(dy / 40)
	root.CFrame = CFrame.Angles(math.rad(-12) * nod, 0, 0) * CFrame.Angles(0, turn * math.rad(26), 0)
	local neck = doll.neck
	if neck ~= nil then
		neck.C0 = CFrame.new(neck.C0.Position)
			* CFrame.Angles(0, turn * math.rad(24), 0)
			* CFrame.Angles(math.rad(-22) * nod, 0, 0)
			* neck.C1.Rotation
	end
end

return Mannequin
