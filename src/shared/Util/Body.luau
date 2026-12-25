--!strict
-- Body: limb health (Logic/Limbs) on a character. The server owns it for players and NPCs; a client owns it for its
-- own ambient crowd. On the model: attributes "Broken" ("RightArm,LeftLeg") and, for players, "L_<limb>" in percent.
-- Broken legs slow an NPC's WalkSpeed whoever sets it, and two of them lay the body flat (RootJoint.C0, so that the hit
-- boxes lie down too). Humanoid.Health follows the worse of head and chest.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local Rig6 = require(Shared.Anim.Rig6)
local Limbs = require(Shared.Logic.Limbs)

export type Hit = { limb: string?, source: string?, bullet: boolean? }

local Body = {}

local LIE = Rig6.toTransform("root", { pitch = 82 }, Vector3.new(0, -2.3, 0))
-- Cleared when the model is destroyed. Weak keys would not do: the game would forget wounds while a script holds no
-- other reference to the model.
local states: { [Model]: Limbs.State } = {}
local rootC0: { [Model]: CFrame } = {}
local paced: { [Model]: boolean } = {}
local rng = Random.new()

local function kindOf(model: Model): string
	if Players:GetPlayerFromCharacter(model) then
		return "player"
	elseif CollectionService:HasTag(model, "PoliceOfficer") then
		return "police"
	elseif CollectionService:HasTag(model, "HeistGuard") then
		return "guard"
	end
	return "civilian"
end

function Body.brokenOf(model: Instance): string
	local text = model:GetAttribute("Broken")
	return if type(text) == "string" then text else ""
end

-- Keeps an NPC's WalkSpeed down to what its legs can do, whichever service sets it.
local function pace(model: Model, humanoid: Humanoid)
	if paced[model] then
		return
	end
	paced[model] = true
	local wanted = humanoid.WalkSpeed
	local applied = wanted
	local function write()
		applied = wanted * Limbs.pace(Body.brokenOf(model))
		if humanoid.WalkSpeed ~= applied then
			humanoid.WalkSpeed = applied
		end
	end
	-- Signals are deferred: a change back to what was written here is this script's own.
	humanoid:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
		if math.abs(humanoid.WalkSpeed - applied) > 1e-3 then
			wanted = humanoid.WalkSpeed
			write()
		end
	end)
	model:GetAttributeChangedSignal("Broken"):Connect(write)
end

local function lie(model: Model, down: boolean)
	local root = model:FindFirstChild("HumanoidRootPart")
	local joint = root and root:FindFirstChild("RootJoint")
	if joint == nil or not joint:IsA("Motor6D") then
		return
	end
	if down and rootC0[model] == nil then
		rootC0[model] = joint.C0
		joint.C0 = joint.C0 * LIE
	elseif not down and rootC0[model] ~= nil then
		joint.C0 = rootC0[model]
		rootC0[model] = nil
	end
end

-- Writes the state to the model.
function Body.publish(model: Model)
	local s = states[model]
	if s == nil then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local text = Limbs.brokenText(s)
	if Body.brokenOf(model) ~= text then
		if s.kind ~= "player" and humanoid then
			pace(model, humanoid)
		end
		model:SetAttribute("Broken", text)
		if model:GetAttribute("Limp") ~= true then
			lie(model, Limbs.crawls(text) and not Limbs.isDead(s))
		end
	end
	if s.kind == "player" then
		for _, limb in Limbs.ORDER do
			model:SetAttribute(`L_{limb}`, math.ceil(100 * Limbs.fraction(s, limb)))
		end
	end
	if humanoid and humanoid.Health > 0 then
		-- A player never reaches 0 this way: HealthService puts them down instead.
		humanoid.Health = math.max(if s.kind == "player" then 1 else 0, Limbs.health(s))
	end
end

function Body.setup(model: Model, kind: string?): Limbs.State
	local s = Limbs.new(kind or kindOf(model))
	if states[model] == nil then
		model.Destroying:Once(function()
			states[model], rootC0[model], paced[model] = nil, nil, nil
		end)
	end
	states[model] = s
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = 100
	end
	Body.publish(model)
	return s
end

function Body.of(model: Model): Limbs.State
	return states[model] or Body.setup(model)
end

-- The limb a hit on `part` at `pos` counts for: hats, hair and vests count for the limb they sit on.
function Body.limbAt(model: Model, part: Instance, pos: Vector3): string
	local own = if part.Parent == model then Limbs.PARTS[part.Name] else nil
	if own then
		return own
	end
	local best, bestAway = "Chest", math.huge
	for name, limb in Limbs.PARTS do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") and name ~= "HumanoidRootPart" then
			local rel, half = p.CFrame:PointToObjectSpace(pos), p.Size / 2
			local out = Vector3.new(
				math.max(0, math.abs(rel.X) - half.X),
				math.max(0, math.abs(rel.Y) - half.Y),
				math.max(0, math.abs(rel.Z) - half.Z)
			).Magnitude
			if out < bestAway then
				best, bestAway = limb, out
			end
		end
	end
	return best
end

-- Hurts an NPC: one limb (hit.limb), or shared out by hit.source ("car" when there is none). Returns whether it died;
-- Humanoid.Health is 0 then.
function Body.take(model: Model, damage: number, hit: Hit?): boolean
	local s = Body.of(model)
	local dead = false
	local limb = if hit then hit.limb else nil
	if limb then
		dead = Limbs.hit(s, limb, damage, hit and hit.bullet)
	else
		for name, share in Limbs.split((hit and hit.source) or "car", damage, rng:NextNumber()) do
			dead = Limbs.hit(s, name, share) or dead
		end
	end
	Body.publish(model)
	return dead
end

return Body
