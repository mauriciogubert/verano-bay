--!strict
-- EffectsController (docs/plans/combat-movement.md, group C): other players' gunfire and
-- the DOWNED feed.
--   ShotFx(shooterUserId, origin, hits): a tracer per hit, a muzzle flash at the shooter's
--     equipped Tool muzzle when that character is present, blood at "flesh" hits. The local
--     player's own shots are drawn by WeaponController, so the server never sends those.
--   DownedFeed(victimName): "DOWNED <name>" in red, low and centered inside the safe
--     insets, 2.5 s each, newest on top, three lines at most.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Fx)
local Blood = require(Shared.Fx.Blood)
local Muzzle = require(Shared.Fx.Muzzle)
local Tracer = require(Shared.Fx.Tracer)
local Net = require(Shared.Net.Net)

local FEED_COLOR = Color3.fromRGB(230, 40, 40)
local FEED_LINE_HEIGHT = 30
local FEED_TEXT_SIZE = 24

local EffectsController = {}

local player = Players.LocalPlayer
local feedList: Frame? = nil
local feedLines: { TextLabel } = {}
local feedCounter = 0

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

local function buildFeed()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DownedFeed"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local list = Instance.new("Frame")
	list.Name = "Lines"
	list.AnchorPoint = Vector2.new(0.5, 0.5)
	list.Position = UDim2.fromScale(0.5, 0.78)
	list.Size = UDim2.new(1, 0, 0, FEED_LINE_HEIGHT * Config.feedLines)
	list.BackgroundTransparency = 1
	list.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Parent = list

	feedList = list
	-- Start must not yield: parent the gui once PlayerGui exists.
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
end

local function removeLine(line: TextLabel)
	local index = table.find(feedLines, line)
	if index then
		table.remove(feedLines, index)
	end
	line:Destroy()
end

local function onDownedFeed(victimName: any)
	local list = feedList
	if list == nil or type(victimName) ~= "string" then
		return
	end
	while #feedLines >= Config.feedLines do
		removeLine(feedLines[1])
	end
	feedCounter += 1
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.LayoutOrder = -feedCounter -- newest first, so newest on top
	line.Size = UDim2.new(1, 0, 0, FEED_LINE_HEIGHT)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.GothamBold
	line.TextSize = FEED_TEXT_SIZE
	line.TextColor3 = FEED_COLOR
	line.TextStrokeColor3 = Color3.new(0, 0, 0)
	line.TextStrokeTransparency = 0.2
	line.TextTruncate = Enum.TextTruncate.AtEnd
	line.Text = `DOWNED {victimName}`
	line.Parent = list
	table.insert(feedLines, line)
	task.delay(Config.feedSeconds, removeLine, line)
end

function EffectsController:Start()
	local ok, err = pcall(buildFeed)
	if not ok then
		warn(`[Effects] feed gui failed: {err}`)
	end
	local okShot, errShot = pcall(Net.onClientEvent, "ShotFx", onShotFx)
	if not okShot then
		warn(`[Effects] ShotFx unavailable: {errShot}`)
	end
	local okFeed, errFeed = pcall(Net.onClientEvent, "DownedFeed", onDownedFeed)
	if not okFeed then
		warn(`[Effects] DownedFeed unavailable: {errFeed}`)
	end
end

return EffectsController
