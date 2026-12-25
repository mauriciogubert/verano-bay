--!strict
-- NpcRig: the shared R6 NPC body for traffic drivers, police crews and store clerks.
--   * build(look, name): an R6 Humanoid model with our colors, no overhead name, and the
--     states that would fight a scripted pose switched off.
--   * pose(rig, kind): "stand" | "sit" | "handsUp" | "cower" | "slump". "sit" and "slump" edit the
--     Motor6D C0 values (allowed on R6, and it replicates); the stock C0s are remembered so every
--     other kind restores them. handsUp and cower are played by the client (NpcAnimController)
--     from the "NpcAnim" attribute, which setAnim writes. Axis signs come from
--     docs/plans/r6-rig-calibration.md.
--   * seat / unseat: weld a posed rig into a car, or stand it up beside it.
--   * knockDown: the ragdoll everybody uses (Util.Ragdoll), a body to search (tag Lootable, LootService), then destroy
--     the rig.
--
-- Building the first rig calls Players:CreateHumanoidModelFromDescription, which yields.
-- Every later build is a Clone of that template and does not yield. Callers that cannot
-- yield (a Heartbeat loop) call warm() from their own thread first and wait for isReady().

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage").Shared
local Cabin = require(Shared.Vehicles.Cabin)
local Vehicles = require(Shared.Config.Vehicles)
local Outfit = require(Shared.Util.Outfit)
local Ragdoll = require(Shared.Util.Ragdoll)

export type Look = { skin: Color3, shirt: Color3, pants: Color3 }

local SIT_HEIGHT = 1.6 -- HumanoidRootPart above the seat's center
local DESTROY_AFTER = 45 -- a knocked-down rig stays this long: time to search it
local JOINTS = { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder", "Right Hip", "Left Hip" }
local OFF_STATES = {
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Flying,
}

type Flags = { [BasePart]: { collide: boolean, massless: boolean } }

local NpcRig = {}

local template: Model? = nil
local templateState = "idle" -- "idle" | "building" | "ready" | "failed"
-- Strong keys, cleared when the rig is destroyed: weak ones are collected while only the data model holds the rig.
local stock: { [Model]: { [string]: CFrame } } = {}
local saved: { [Model]: Flags } = {}
local function forgetWith(rig: Model)
	rig.Destroying:Once(function()
		stock[rig] = nil
		saved[rig] = nil
	end)
end

-- Template ----------------------------------------------------------------------------------

local function ensureTemplate(): Model?
	if template then
		return template
	end
	if templateState == "failed" then
		return nil
	end
	if templateState == "building" then
		while templateState == "building" do
			task.wait()
		end
		return template
	end
	templateState = "building"
	local ok, made = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	end)
	if ok and made then
		local model = made :: Model
		template = model
		-- The stock Animate script never runs on a non-player model; NpcAnimController animates the rig.
		for _, inst in model:GetDescendants() do
			if inst:IsA("LuaSourceContainer") then
				inst:Destroy()
			end
		end
		templateState = "ready"
	else
		warn(`[NpcRig] could not build the R6 template: {made}`)
		templateState = "failed"
	end
	return template
end

-- Builds the template (yields once). Safe to call from several threads.
function NpcRig.warm()
	ensureTemplate()
end

-- True once build() will not yield (the template exists, or building it failed for good).
function NpcRig.isReady(): boolean
	return templateState == "ready" or templateState == "failed"
end

-- Joints and poses -------------------------------------------------------------------------

local function jointOf(rig: Model, name: string): Motor6D?
	local found = rig:FindFirstChild(name, true)
	if found and found:IsA("Motor6D") then
		return found
	end
	return nil
end

local function ensureStock(rig: Model): { [string]: CFrame }
	local existing = stock[rig]
	if existing then
		return existing
	end
	local made: { [string]: CFrame } = {}
	for _, name in JOINTS do
		local joint = jointOf(rig, name)
		if joint then
			made[name] = joint.C0
		end
	end
	stock[rig] = made
	forgetWith(rig)
	return made
end

-- Transform of a shoulder or hip: pitch (+ raises forward), then roll (+ swings outward).
local function limb(right: boolean, pitch: number, roll: number): CFrame
	local pitchRot = CFrame.Angles(0, 0, math.rad(if right then pitch else -pitch))
	local rollRot = CFrame.Angles(math.rad(-roll), 0, 0)
	return pitchRot * rollRot
end

-- Transform of the neck: + looks up.
local function neck(pitch: number): CFrame
	return CFrame.Angles(math.rad(-pitch), 0, 0)
end

local function posesFor(kind: string): { [string]: CFrame }
	if kind == "sit" then
		return {
			["Right Hip"] = limb(true, 90, 0),
			["Left Hip"] = limb(false, 90, 0),
			["Right Shoulder"] = limb(true, 60, 0),
			["Left Shoulder"] = limb(false, 60, 0),
		}
	elseif kind == "slump" then
		return {
			["Right Hip"] = limb(true, 90, 0),
			["Left Hip"] = limb(false, 90, 0),
			["Neck"] = neck(-50),
		}
	end
	return {}
end

-- Sets the client animation state ("" = infer from velocity); writes only on change.
function NpcRig.setAnim(rig: Model, state: string)
	if rig:GetAttribute("NpcAnim") ~= state then
		rig:SetAttribute("NpcAnim", state)
	end
end

-- Stamps the moment this NPC fired; NpcAnimController plays the firing pose and recoil on each change.
function NpcRig.markShot(rig: Model)
	rig:SetAttribute("NpcShotAt", Workspace:GetServerTimeNow())
end

function NpcRig.pose(rig: Model, kind: string)
	local base = ensureStock(rig)
	local transforms = posesFor(kind)
	for _, name in JOINTS do
		local joint = jointOf(rig, name)
		local c0 = base[name]
		if joint and c0 then
			joint.C0 = c0 * (transforms[name] or CFrame.identity)
		end
	end
	if kind == "handsUp" or kind == "cower" or kind == "sit" or kind == "slump" then
		NpcRig.setAnim(rig, kind)
	else
		NpcRig.setAnim(rig, "")
	end
end

-- Build ----------------------------------------------------------------------------------------

local function paint(rig: Model, partName: string, color: Color3)
	local part = rig:FindFirstChild(partName)
	if part and part:IsA("BasePart") then
		part.Color = color
	end
end

-- role: dresses the rig in full clothes ("street", "office"; see Outfit) instead of the plain colors.
function NpcRig.build(look: Look, name: string, clothes: string?): Model
	local base = ensureTemplate()
	if base == nil then
		error("[NpcRig] no R6 template")
	end
	local rig = base:Clone()
	rig.Name = name
	rig:SetAttribute("NpcName", name)
	paint(rig, "Head", look.skin)
	paint(rig, "Left Arm", look.skin)
	paint(rig, "Right Arm", look.skin)
	paint(rig, "Torso", look.shirt)
	paint(rig, "Left Leg", look.pants)
	paint(rig, "Right Leg", look.pants)
	local colors = rig:FindFirstChildOfClass("BodyColors")
	if colors then
		colors.HeadColor3 = look.skin
		colors.LeftArmColor3 = look.skin
		colors.RightArmColor3 = look.skin
		colors.TorsoColor3 = look.shirt
		colors.LeftLegColor3 = look.pants
		colors.RightLegColor3 = look.pants
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		for _, state in OFF_STATES do
			humanoid:SetStateEnabled(state, false)
		end
	end
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanTouch = false
		end
	end
	if rig.PrimaryPart == nil then
		rig.PrimaryPart = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	end
	-- Clothes for clerks and guards; everyone else keeps the uniform colors above and gets a face and hair.
	local role = clothes
		or ({ Clerk = "vendor", Guard = "guard", Officer = "police", ["Correctional Officer"] = "guard" } :: any)[name]
	if role then
		Outfit.dress(rig, math.random(1, 1000000), role)
	else
		Outfit.head(rig, math.random(1, 1000000))
	end
	ensureStock(rig)
	CollectionService:AddTag(rig, "AnimNpc")
	rig:SetAttribute("NpcAnim", "")
	rig:SetAttribute("NpcSeed", math.random(0, 9999))
	return rig
end

-- Seating -------------------------------------------------------------------------------------

local function restoreFlags(rig: Model)
	local flags = saved[rig]
	if flags == nil then
		return
	end
	saved[rig] = nil
	for part, flag in flags do
		if part.Parent then
			part.CanCollide = flag.collide
			part.Massless = flag.massless
		end
	end
end

local function freeNetwork(part: BasePart)
	if part:IsDescendantOf(Workspace) and part:CanSetNetworkOwnership() then
		part:SetNetworkOwner(nil)
	end
end

-- Sits the rig at seatCFrame inside carModel, welded to the car's PrimaryPart. The rig is
-- named "NpcDriver" (seat left of the car's centre line) or "NpcPassenger", unless the
-- caller already gave it one of those names.
-- place: one of Cabin.places, for the seats behind the front ones.
function NpcRig.seat(rig: Model, seatCFrame: CFrame, carModel: Model, place: Cabin.Place?)
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local carRoot = carModel.PrimaryPart
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if hrp == nil or carRoot == nil or humanoid == nil then
		return
	end
	NpcRig.pose(rig, "sit")
	if saved[rig] == nil then
		local flags: Flags = {}
		for _, part in rig:GetDescendants() do
			if part:IsA("BasePart") then
				flags[part] = { collide = part.CanCollide, massless = part.Massless }
			end
		end
		saved[rig] = flags
	end
	for _, part in rig:GetDescendants() do
		if part:IsA("BasePart") then
			part.Massless = true
			part.CanCollide = false
		end
	end
	if rig.Name ~= "NpcDriver" and rig.Name ~= "NpcPassenger" then
		local side = carRoot.CFrame:PointToObjectSpace(seatCFrame.Position).X
		rig.Name = if side <= 0 then "NpcDriver" else "NpcPassenger"
	end
	if rig.Name == "NpcDriver" then
		NpcRig.setAnim(rig, "drive")
	end
	humanoid.PlatformStand = true
	local id = carModel:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local front = seatCFrame.Position - carRoot.Position
	if spec and place then
		rig:PivotTo(carRoot.CFrame * CFrame.new(place.root) * hrp.CFrame:ToObjectSpace(rig:GetPivot()))
		for name, rel in Cabin.ride(spec, place, 0) do
			local joint = jointOf(rig, name)
			if joint then
				joint.C0 = rel * joint.C1
			end
		end
	elseif spec and (rig.Name == "NpcDriver" or front:Dot(carRoot.CFrame.LookVector) > -1.5) then
		-- The front seats are where the car model has them; a driver holds the wheel (DriverController moves it from there).
		rig:PivotTo(
			carRoot.CFrame * Cabin.root(spec, rig.Name ~= "NpcDriver") * hrp.CFrame:ToObjectSpace(rig:GetPivot())
		)
		if rig.Name == "NpcDriver" then
			for name, rel in Cabin.pose(spec, { angle = 0 }) do
				local joint = jointOf(rig, name)
				if joint then
					joint.C0 = rel * joint.C1
				end
			end
		end
	else
		rig:PivotTo(seatCFrame * CFrame.new(0, SIT_HEIGHT, 0))
	end
	rig.Parent = carModel
	local old = hrp:FindFirstChild("NpcSeatWeld")
	if old then
		old:Destroy()
	end
	local weld = Instance.new("WeldConstraint")
	weld.Name = "NpcSeatWeld"
	weld.Part0 = carRoot
	weld.Part1 = hrp
	weld.Parent = hrp
end

-- Takes the rig out of its seat and stands it at `at`, in the Workspace.
function NpcRig.unseat(rig: Model, at: CFrame)
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if hrp == nil or humanoid == nil then
		return
	end
	local weld = hrp:FindFirstChild("NpcSeatWeld")
	if weld then
		weld:Destroy()
	end
	restoreFlags(rig)
	NpcRig.pose(rig, "stand")
	humanoid.PlatformStand = false
	local original = rig:GetAttribute("NpcName")
	if type(original) == "string" then
		rig.Name = original
	end
	rig.Parent = Workspace
	rig:PivotTo(at * hrp.CFrame:ToObjectSpace(rig:GetPivot()))
	freeNetwork(hrp)
end

-- Knock down ----------------------------------------------------------------------------------

-- Limp (Util.Ragdoll), open to a search, and gone after DESTROY_AFTER.
function NpcRig.knockDown(rig: Model)
	if rig:GetAttribute("NpcDown") == true then
		return
	end
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if hrp == nil or humanoid == nil then
		return
	end
	rig:SetAttribute("NpcDown", true)
	local weld = hrp:FindFirstChild("NpcSeatWeld")
	if weld then
		weld:Destroy()
		restoreFlags(rig)
		rig.Parent = Workspace
	end
	Ragdoll.limp(rig)
	hrp.AssemblyLinearVelocity += Vector3.new(0, 6, 0)
	CollectionService:AddTag(rig, "Lootable")
	task.delay(DESTROY_AFTER, function()
		if rig.Parent then
			rig:Destroy()
		end
	end)
end

return NpcRig
