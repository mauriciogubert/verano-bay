--!strict
-- EffectsController (docs/plans/combat-movement.md, group C): other players' gunfire and
-- the DOWNED feed.
--   ShotFx(shooterUserId, origin, hits): a tracer per hit, a muzzle flash at the shooter's
--     equipped Tool muzzle when that character is present, blood at "flesh" hits. The local
--     player's own shots are drawn by WeaponController, so the server never sends those.
--   DownedFeed(victimName): a caption, "<name> is down."

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Fx)
local Guns = require(Shared.Config.Sounds.Guns)
local Weapons = require(Shared.Config.Weapons)
local Sfx = require(Shared.Util.Sfx)
local Blood = require(Shared.Fx.Blood)
local Muzzle = require(Shared.Fx.Muzzle)
local Tracer = require(Shared.Fx.Tracer)
local Net = require(Shared.Net.Net)
local Caption = require(Shared.Util.Caption)

local PUMP_DELAY = 0.45 -- seconds from another player's shotgun blast to the pump
local FLYBY_NEAR = 10 -- studs: a bullet passing this close to the camera is heard going by
local FLYBY_GAP = 0.08
local IMPACT_HEARD = 110 -- studs: further off than this a landing bullet is not looked up

local EffectsController = {}

local player = Players.LocalPlayer

-- The "Muzzle" attachment on the Handle of the Tool the shooter is holding, if any.
local function muzzleOf(userId: number): Attachment?
	local shooter = Players:GetPlayerByUserId(userId)
	local character = shooter and shooter.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle = handle and handle:FindFirstChild("Muzzle")
	if muzzle and muzzle:IsA("Attachment") then
		return muzzle
	end
	return nil
end

local lastFlyby = -math.huge

local function flyby(from: Vector3, to: Vector3)
	local camera = Workspace.CurrentCamera
	local length = (to - from).Magnitude
	local now = os.clock()
	if camera == nil or length < 20 or now - lastFlyby < FLYBY_GAP then
		return
	end
	local dir = (to - from) / length
	local along = (camera.CFrame.Position - from):Dot(dir)
	local closest = from + dir * along
	-- Not at the gun itself, and not for a bullet that stops short of the ear.
	if along > 12 and along < length and (camera.CFrame.Position - closest).Magnitude < FLYBY_NEAR then
		lastFlyby = now
		Sfx.play(Guns.flyby, closest)
	end
end

-- A hit on this player is heard through FeedbackController.
local function atMe(at: Vector3): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - at).Magnitude < 4
end

-- The bullet landing at `at`, come from `from`. The server does not say what it hit, so a short ray looks.
local function landing(from: Vector3, at: Vector3)
	local camera = Workspace.CurrentCamera
	if camera == nil or (camera.CFrame.Position - at).Magnitude > IMPACT_HEARD or (at - from).Magnitude < 1 then
		return
	end
	local dir = (at - from).Unit
	local result = Workspace:Raycast(at - dir, dir * 2.5)
	local character = player.Character
	if result and not (character and result.Instance:IsDescendantOf(character)) then
		Sfx.play(Guns.surface(result.Instance, result.Material), result.Position)
	end
end

-- The weapon in another player's hands.
local function weaponOf(character: Model?): Weapons.WeaponDef?
	local tool = character and character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("WeaponId")
	return if type(id) == "string" then Weapons.list[id] else nil
end

local function onShotFx(shooterUserId: any, origin: any, hits: any)
	if typeof(shooterUserId) ~= "number" or typeof(origin) ~= "Vector3" or type(hits) ~= "table" then
		return
	end
	if shooterUserId == player.UserId then
		return
	end
	local shooter = Players:GetPlayerByUserId(shooterUserId)
	local shooterChar = shooter and shooter.Character
	if shooterChar then
		-- Client-only attribute: AnimController keeps a sprinting shooter's gun raised after a shot.
		shooterChar:SetAttribute("FxShotAt", os.clock())
	end
	local muzzle = muzzleOf(shooterUserId)
	local from = if muzzle then muzzle.WorldPosition else origin
	Muzzle.flash(muzzle, origin)
	local weapon = weaponOf(shooterChar)
	Sfx.play(Guns.shot[if weapon then weapon.id else "P9"], from)
	if weapon and weapon.class == "shotgun" then
		task.delay(PUMP_DELAY, Sfx.play, Guns.pumpWorld, from)
	end
	local landed = 0
	local count = 0
	for _, hit in hits do
		count += 1
		if count > Config.maxHits then
			break
		end
		local pos = if type(hit) == "table" then hit.pos else nil
		if typeof(pos) == "Vector3" then
			Tracer.draw(from, pos)
			if count == 1 then
				flyby(from, pos)
			end
			if landed < 2 and hit.kind ~= "none" and not (weapon and (weapon.stun or weapon.rocket)) then
				landed += 1
				if hit.kind == "flesh" then
					if not atMe(pos) then
						Sfx.play(Guns.body, pos)
					end
				else
					landing(from, pos)
				end
			end
			if hit.kind == "flesh" then
				Blood.burst(pos, (origin - pos).Unit + Vector3.new(0, 0.3, 0), pos - origin)
			end
		end
	end
end

local function onNpcShot(from: any, to: any, kind: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	if kind == "taser" then
		Sfx.play(Guns.shot.STUN, from)
		Tracer.draw(from, to)
		return
	end
	Muzzle.flash(nil, from, if kind == "heavy" then "sniper" else "pistol")
	Tracer.draw(from, to)
	Sfx.play(if kind == "heavy" then Guns.npcHeavy else Guns.npcPistol, from)
	flyby(from, to)
	landing(from, to)
end

local function onDownedFeed(victimName: any)
	if type(victimName) == "string" and victimName ~= player.DisplayName then
		Caption.say(`{victimName} is down.`)
		Sfx.flat(Guns.downed)
	end
end

function EffectsController:Start()
	-- Loaded ahead, so that the first of each in a fight is not late.
	for _, sound in { Guns.npcPistol, Guns.npcHeavy, Guns.concrete, Guns.metal, Guns.blast } do
		Sfx.warm(sound)
	end
	local okShot, errShot = pcall(Net.onClientEvent, "ShotFx", onShotFx)
	if not okShot then
		warn(`[Effects] ShotFx unavailable: {errShot}`)
	end
	Net.onClientEvent("NpcShotFx", onNpcShot)
	local okFeed, errFeed = pcall(Net.onClientEvent, "DownedFeed", onDownedFeed)
	if not okFeed then
		warn(`[Effects] DownedFeed unavailable: {errFeed}`)
	end
end

return EffectsController
