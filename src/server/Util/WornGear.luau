--!strict
-- Worn gear on a character: plain low-poly parts welded to the limbs, massless and without collision, rays or touch.
-- Pieces are drawn for R6 limbs (head 1.2 wide, torso 2 x 2 x 1, arms and legs 1 x 2 x 1) and scaled to R15 ones.

local WornGear = {}

local FOLDER = "WornGear"
local HIDDEN = "HiddenByGear"

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

type Piece = {
	on: string, -- head, torso, arms or legs (the last two are drawn on both sides)
	size: Vector3,
	at: Vector3, -- from the limb's centre; -Z is the front
	color: Color3?, -- nil = skin, taken from the limb
	shape: string?, -- "ball": an ellipsoid, "head": a rounded head, "wedge"
	turn: Vector3?, -- degrees
	material: Enum.Material?,
}

local V = Vector3.new
local BLACK = rgb(28, 28, 36)
local FABRIC = Enum.Material.Fabric

local PIECES: { [string]: { Piece } } = {
	helmet1 = {
		{ on = "head", size = V(1.5, 0.95, 1.56), at = V(0, 0.5, 0), color = rgb(59, 130, 235), shape = "ball" },
		{ on = "head", size = V(0.34, 1, 1.62), at = V(0, 0.5, 0), color = rgb(250, 248, 240), shape = "ball" },
		{ on = "head", size = V(1.3, 0.1, 0.34), at = V(0, 0.32, -0.74), color = rgb(30, 74, 150) },
		{ on = "head", size = V(0.08, 0.6, 0.12), at = V(-0.63, 0, -0.1), color = BLACK },
		{ on = "head", size = V(0.08, 0.6, 0.12), at = V(0.63, 0, -0.1), color = BLACK },
	},
	helmet2 = {
		{ on = "head", size = V(1.56, 1.02, 1.62), at = V(0, 0.5, 0.02), color = rgb(89, 102, 63), shape = "ball" },
		{ on = "head", size = V(0.16, 0.62, 0.8), at = V(-0.7, 0.04, 0.08), color = rgb(65, 76, 46) },
		{ on = "head", size = V(0.16, 0.62, 0.8), at = V(0.7, 0.04, 0.08), color = rgb(65, 76, 46) },
		{ on = "head", size = V(1.36, 0.12, 0.26), at = V(0, 0.38, -0.72), color = rgb(65, 76, 46) },
		{
			on = "head",
			size = V(1.1, 0.26, 0.12),
			at = V(0, 0.16, -0.68),
			color = rgb(143, 212, 232),
			material = Enum.Material.Glass,
		},
		{ on = "head", size = V(0.36, 0.26, 0.2), at = V(0, 0.68, -0.68), color = BLACK },
	},
	mask1 = {
		{ on = "head", size = V(1.34, 1.34, 1.34), at = V(0, 0, 0), color = BLACK, shape = "head", material = FABRIC },
		{ on = "head", size = V(0.32, 0.18, 0.06), at = V(-0.24, 0.16, -0.66) },
		{ on = "head", size = V(0.32, 0.18, 0.06), at = V(0.24, 0.16, -0.66) },
		{ on = "head", size = V(0.1, 0.14, 0.06), at = V(-0.22, 0.16, -0.68), color = BLACK },
		{ on = "head", size = V(0.1, 0.14, 0.06), at = V(0.22, 0.16, -0.68), color = BLACK },
		{ on = "head", size = V(0.42, 0.12, 0.06), at = V(0, -0.24, -0.67) },
	},
	mask2 = {
		{ on = "head", size = V(1.2, 0.62, 0.16), at = V(0, 0.18, -0.62), color = rgb(255, 138, 40) },
		{ on = "head", size = V(0.8, 0.42, 0.18), at = V(0, -0.26, -0.63), color = rgb(252, 248, 240) },
		{ on = "head", size = V(0.34, 0.3, 0.34), at = V(0, -0.2, -0.82), color = rgb(255, 138, 40) },
		{ on = "head", size = V(0.16, 0.12, 0.1), at = V(0, -0.12, -1.02), color = BLACK },
		{ on = "head", size = V(0.28, 0.1, 0.06), at = V(-0.3, 0.16, -0.71), color = BLACK, turn = V(0, 0, -16) },
		{ on = "head", size = V(0.28, 0.1, 0.06), at = V(0.3, 0.16, -0.71), color = BLACK, turn = V(0, 0, 16) },
		{
			on = "head",
			size = V(0.16, 0.46, 0.4),
			at = V(-0.42, 0.7, -0.5),
			color = rgb(255, 138, 40),
			shape = "wedge",
			turn = V(0, 90, 0),
		},
		{
			on = "head",
			size = V(0.16, 0.46, 0.4),
			at = V(0.42, 0.7, -0.5),
			color = rgb(255, 138, 40),
			shape = "wedge",
			turn = V(0, -90, 0),
		},
	},
	vest1 = {
		{ on = "torso", size = V(1.8, 1.6, 0.16), at = V(0, -0.1, -0.56), color = rgb(36, 66, 128), material = FABRIC },
		{ on = "torso", size = V(1.8, 1.6, 0.16), at = V(0, -0.1, 0.56), color = rgb(36, 66, 128), material = FABRIC },
		{
			on = "torso",
			size = V(0.36, 0.12, 1.28),
			at = V(-0.6, 1.02, 0),
			color = rgb(36, 66, 128),
			material = FABRIC,
		},
		{ on = "torso", size = V(0.36, 0.12, 1.28), at = V(0.6, 1.02, 0), color = rgb(36, 66, 128), material = FABRIC },
		{
			on = "torso",
			size = V(0.36, 0.4, 0.16),
			at = V(-0.6, 0.84, -0.56),
			color = rgb(36, 66, 128),
			material = FABRIC,
		},
		{
			on = "torso",
			size = V(0.36, 0.4, 0.16),
			at = V(0.6, 0.84, -0.56),
			color = rgb(36, 66, 128),
			material = FABRIC,
		},
		{
			on = "torso",
			size = V(0.36, 0.4, 0.16),
			at = V(-0.6, 0.84, 0.56),
			color = rgb(36, 66, 128),
			material = FABRIC,
		},
		{
			on = "torso",
			size = V(0.36, 0.4, 0.16),
			at = V(0.6, 0.84, 0.56),
			color = rgb(36, 66, 128),
			material = FABRIC,
		},
		{
			on = "torso",
			size = V(0.5, 0.36, 0.08),
			at = V(-0.42, 0.3, -0.66),
			color = rgb(58, 90, 156),
			material = FABRIC,
		},
		{
			on = "torso",
			size = V(0.5, 0.36, 0.08),
			at = V(0.42, 0.3, -0.66),
			color = rgb(58, 90, 156),
			material = FABRIC,
		},
		{ on = "torso", size = V(1.84, 0.2, 0.2), at = V(0, -0.35, -0.56), color = rgb(21, 41, 79), material = FABRIC },
	},
	vest2 = {
		{
			on = "torso",
			size = V(1.94, 1.86, 0.26),
			at = V(0, -0.08, -0.6),
			color = rgb(59, 63, 73),
			material = FABRIC,
		},
		{ on = "torso", size = V(1.94, 1.86, 0.26), at = V(0, -0.08, 0.6), color = rgb(59, 63, 73), material = FABRIC },
		{
			on = "torso",
			size = V(0.46, 0.18, 1.46),
			at = V(-0.62, 1.02, 0),
			color = rgb(59, 63, 73),
			material = FABRIC,
		},
		{ on = "torso", size = V(0.46, 0.18, 1.46), at = V(0.62, 1.02, 0), color = rgb(59, 63, 73), material = FABRIC },
		{ on = "torso", size = V(1.3, 0.62, 0.08), at = V(0, 0.4, -0.76), color = rgb(92, 99, 114), material = FABRIC },
		{ on = "torso", size = V(0.86, 0.2, 0.06), at = V(0, 0.44, -0.81), color = rgb(255, 202, 58) },
		{
			on = "torso",
			size = V(0.5, 0.54, 0.2),
			at = V(-0.6, -0.55, -0.8),
			color = rgb(38, 41, 50),
			material = FABRIC,
		},
		{ on = "torso", size = V(0.5, 0.54, 0.2), at = V(0, -0.55, -0.8), color = rgb(38, 41, 50), material = FABRIC },
		{
			on = "torso",
			size = V(0.5, 0.54, 0.2),
			at = V(0.6, -0.55, -0.8),
			color = rgb(38, 41, 50),
			material = FABRIC,
		},
	},
	gloves1 = {
		{ on = "arms", size = V(1.08, 0.5, 1.08), at = V(0, -0.79, 0), color = rgb(255, 138, 40), material = FABRIC },
		{ on = "arms", size = V(1.12, 0.14, 1.12), at = V(0, -0.48, 0), color = rgb(140, 82, 44), material = FABRIC },
	},
	gloves2 = {
		{ on = "arms", size = V(1.08, 0.5, 1.08), at = V(0, -0.79, 0), color = BLACK, material = FABRIC },
		{ on = "arms", size = V(1.12, 0.14, 1.12), at = V(0, -0.48, 0), color = rgb(36, 184, 176), material = FABRIC },
		{
			on = "arms",
			size = V(0.6, 0.24, 0.08),
			at = V(0, -0.72, -0.54),
			color = rgb(36, 184, 176),
			material = FABRIC,
		},
	},
	shoes1 = {
		{
			on = "legs",
			size = V(1.08, 0.36, 1.26),
			at = V(0, -0.74, -0.08),
			color = rgb(232, 64, 58),
			material = FABRIC,
		},
		{ on = "legs", size = V(1.12, 0.14, 1.34), at = V(0, -0.94, -0.08), color = rgb(250, 248, 240) },
		{ on = "legs", size = V(0.5, 0.08, 0.4), at = V(0, -0.54, -0.42), color = rgb(250, 248, 240) },
	},
	shoes2 = {
		{
			on = "legs",
			size = V(1.1, 0.76, 1.1),
			at = V(0, -0.5, 0),
			color = rgb(74, 53, 36),
			material = Enum.Material.Leather,
		},
		{
			on = "legs",
			size = V(1.1, 0.34, 1.34),
			at = V(0, -0.72, -0.1),
			color = rgb(74, 53, 36),
			material = Enum.Material.Leather,
		},
		{ on = "legs", size = V(1.14, 0.14, 1.4), at = V(0, -0.94, -0.1), color = BLACK },
		{ on = "legs", size = V(1.14, 0.12, 1.14), at = V(0, -0.14, 0), color = rgb(214, 170, 116), material = FABRIC },
	},
}
WornGear.PIECES = PIECES

-- Accessories each piece hides, so hair does not poke through a helmet.
local HIDES: { [string]: { Enum.AccessoryType } } = {
	helmet1 = { Enum.AccessoryType.Hat, Enum.AccessoryType.Hair },
	helmet2 = { Enum.AccessoryType.Hat, Enum.AccessoryType.Hair },
	mask1 = { Enum.AccessoryType.Hat, Enum.AccessoryType.Hair, Enum.AccessoryType.Face, Enum.AccessoryType.Eyebrow },
	mask2 = { Enum.AccessoryType.Face },
}

-- Limb names (R6, then R15), and the limb size the pieces were drawn for.
local LIMBS: { [string]: { r6: { string }, r15: { string }, drawn: Vector3 } } = {
	head = { r6 = { "Head" }, r15 = { "Head" }, drawn = V(1.2, 1.2, 1.2) },
	torso = { r6 = { "Torso" }, r15 = { "UpperTorso" }, drawn = V(2, 2, 1) },
	arms = { r6 = { "Left Arm", "Right Arm" }, r15 = { "LeftHand", "RightHand" }, drawn = V(1, 2, 1) },
	legs = { r6 = { "Left Leg", "Right Leg" }, r15 = { "LeftFoot", "RightFoot" }, drawn = V(1, 2, 1) },
}

local function buildPiece(piece: Piece, limb: BasePart, scale: Vector3, drop: number): BasePart
	local size = piece.size * scale
	local part: BasePart
	if piece.shape == "wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
	end
	part.Name = "Gear"
	part.Size = size
	part.Color = piece.color or limb.Color
	part.Material = piece.material or Enum.Material.SmoothPlastic
	if piece.shape == "ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif piece.shape == "head" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Parent = part
	end
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	local turn = piece.turn or Vector3.zero
	local offset = CFrame.new(piece.at * scale + Vector3.new(0, drop, 0))
		* CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = limb
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	return part
end

local function hideAccessories(character: Model, worn: { [string]: string })
	local hide: { [Enum.AccessoryType]: boolean } = {}
	for _, id in worn do
		for _, kind in HIDES[id] or {} do
			hide[kind] = true
		end
	end
	for _, accessory in character:GetChildren() do
		if not accessory:IsA("Accessory") then
			continue
		end
		local handle = accessory:FindFirstChild("Handle")
		if handle == nil or not handle:IsA("BasePart") then
			continue
		end
		local was = accessory:GetAttribute(HIDDEN)
		if hide[accessory.AccessoryType] and was == nil then
			accessory:SetAttribute(HIDDEN, handle.Transparency)
			handle.Transparency = 1
		elseif not hide[accessory.AccessoryType] and type(was) == "number" then
			handle.Transparency = was
			accessory:SetAttribute(HIDDEN, nil)
		end
	end
end

-- Dresses a character in `worn` (slot -> item id), replacing whatever it wore. The bag has its own part (BagService).
function WornGear.apply(character: Model, worn: { [string]: string })
	local old = character:FindFirstChild(FOLDER)
	if old ~= nil then
		old:Destroy()
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local r6 = humanoid == nil or humanoid.RigType == Enum.HumanoidRigType.R6
	local model = Instance.new("Model")
	model.Name = FOLDER
	for _, id in worn do
		for _, piece in PIECES[id] or {} do
			local limbs = LIMBS[piece.on]
			for _, name in if r6 then limbs.r6 else limbs.r15 do
				local limb = character:FindFirstChild(name)
				if limb ~= nil and limb:IsA("BasePart") then
					local scale, drop = Vector3.one, 0
					if not r6 and (piece.on == "head" or piece.on == "torso") then
						scale = limb.Size / limbs.drawn
					elseif not r6 then
						-- Hands and feet are short parts at the end of the limb the piece was drawn for.
						scale = Vector3.new(limb.Size.X, 1, limb.Size.Z)
							/ Vector3.new(1, 1, if piece.on == "legs" then 1.2 else 1)
						drop = 1 - limb.Size.Y / 2
					end
					buildPiece(piece, limb, scale, drop).Parent = model
				end
			end
		end
	end
	if #model:GetChildren() > 0 then
		model.Parent = character
	else
		model:Destroy()
	end
	hideAccessories(character, worn)
end

return WornGear
