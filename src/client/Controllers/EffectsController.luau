--!strict
-- EffectsController (docs/plans/combat-movement.md, group C): other players' gunfire and
-- the DOWNED feed.
--   ShotFx(shooterUserId, origin, hits): a tracer per hit, a muzzle flash at the shooter's
--     equipped Tool muzzle when that character is present, blood at "flesh" hits. The local
--     player's own shots are drawn by WeaponController, so the server never sends those.
--   DownedFeed(victimName): a caption, "<name> is down."

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Fx)
local Blood = require(Shared.Fx.Blood)
local Muzzle = require(Shared.Fx.Muzzle)
local Tracer = require(Shared.Fx.Tracer)
local Net = require(Shared.Net.Net)
local Caption = require(Shared.Util.Caption)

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
	local count = 0
	for _, hit in hits do
		count += 1
		if count > Config.maxHits then
			break
		end
		local pos = if type(hit) == "table" then hit.pos else nil
		if typeof(pos) == "Vector3" then
			Tracer.draw(from, pos)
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
		Tracer.draw(from, to)
		return
	end
	Muzzle.flash(nil, from, if kind == "heavy" then "sniper" else "pistol")
	Tracer.draw(from, to)
end

local function onDownedFeed(victimName: any)
	if type(victimName) == "string" and victimName ~= player.DisplayName then
		Caption.say(`{victimName} is down.`)
	end
end

function EffectsController:Start()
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
