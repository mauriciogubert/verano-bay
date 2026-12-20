--!strict
-- FeedbackController: what a hit looks and feels like to the shooter.
--   HitFx(pos, damage, headshot, killed): a floating damage number at the hit (gold, or red with
--     a CRITICAL line on a headshot), a green wash over the top of the screen (stronger and longer
--     on a kill), and a "TARGET DOWN" line near the bottom on a kill.
--   The local Humanoid losing health: a pink-red tint on the top and bottom edges.
-- Damage numbers are a fixed pool of BillboardGuis on invisible anchored parts. All animation runs
-- in one RenderStepped connection, wrapped in pcall so one error cannot stop the frame loop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Fx)
local Net = require(Shared.Net.Net)

local FOLDER_NAME = "Fx"
local NUMBER_COLOR = Color3.fromRGB(255, 214, 90)
local CRIT_COLOR = Color3.fromRGB(255, 70, 60)
local HIT_WASH_COLOR = Color3.fromRGB(120, 255, 170)
local HURT_COLOR = Color3.fromRGB(255, 90, 110)
local DOWN_COLOR = Color3.fromRGB(230, 60, 50)
local NUMBER_LIFT = 1.5 -- studs above the hit
local NUMBER_BASE_SIZE = 30
local NUMBER_MAX_SCALE = 1.6
local NUMBER_FADE_START = 0.5 -- fraction of the life after which the number fades
local NUMBER_MAX_DISTANCE = 500
local TOP_BAND = 0.35 -- share of the screen height the hit wash covers
local HURT_BAND = 0.25 -- share of the screen height of each hurt edge
local DOWN_SHOW_SECONDS = 1.1
local DOWN_FADE_SECONDS = 0.3

type NumberSlot = {
	part: Part,
	gui: BillboardGui,
	label: TextLabel,
	crit: TextLabel,
	active: boolean,
	age: number,
	base: Vector3,
	scale: number,
	headshot: boolean,
}

local FeedbackController = {}

local player = Players.LocalPlayer
local slots: { NumberSlot } = {}
local hitWash: Frame? = nil
local hurtTop: Frame? = nil
local hurtBottom: Frame? = nil
local downLabel: TextLabel? = nil

local washLeft = 0
local washDuration = 1
local washAlpha = 0
local washIsKill = false
local hurtLeft = 0
local downLeft = 0

local function getFolder(): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function newBand(name: string, parent: Instance, color: Color3, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = parent
	-- Opaque at one edge, clear at the other; the frame's own transparency sets the strength.
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	return frame
end

local function buildGui()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Feedback"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	local wash = newBand("HitWash", gui, HIT_WASH_COLOR, 90)
	wash.Size = UDim2.fromScale(1, TOP_BAND)
	hitWash = wash

	local top = newBand("HurtTop", gui, HURT_COLOR, 90)
	top.Size = UDim2.fromScale(1, HURT_BAND)
	hurtTop = top

	local bottom = newBand("HurtBottom", gui, HURT_COLOR, 270)
	bottom.AnchorPoint = Vector2.new(0, 1)
	bottom.Position = UDim2.fromScale(0, 1)
	bottom.Size = UDim2.fromScale(1, HURT_BAND)
	hurtBottom = bottom

	local down = Instance.new("TextLabel")
	down.Name = "TargetDown"
	down.AnchorPoint = Vector2.new(0.5, 1)
	down.Position = UDim2.fromScale(0.5, 0.86)
	down.Size = UDim2.fromOffset(480, 44)
	down.BackgroundTransparency = 1
	down.Font = Enum.Font.GothamBlack
	down.TextSize = 36
	down.TextColor3 = DOWN_COLOR
	down.TextStrokeColor3 = Color3.new(0, 0, 0)
	down.TextStrokeTransparency = 0.2
	down.Text = "TARGET DOWN"
	down.TextTransparency = 1
	down.TextStrokeTransparency = 1
	down.Parent = gui
	downLabel = down

	-- Start must not yield: parent the gui once PlayerGui exists.
	task.spawn(function()
		gui.Parent = player:WaitForChild("PlayerGui")
	end)
end

local function newNumberLabel(name: string, parent: Instance, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0.3
	label.Parent = parent
	return label
end

local function buildPool()
	local folder = getFolder()
	for i = 1, Config.numbers.pool do
		local part = Instance.new("Part")
		part.Name = "DamageNumber"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.one

		local gui = Instance.new("BillboardGui")
		gui.Name = "Number"
		gui.AlwaysOnTop = true
		gui.Size = UDim2.fromOffset(120, 50)
		gui.MaxDistance = NUMBER_MAX_DISTANCE
		gui.Enabled = false
		gui.Adornee = part
		gui.Parent = part

		local label = newNumberLabel("Amount", gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.7))
		local crit = newNumberLabel("Critical", gui, UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3))
		crit.Text = "CRITICAL"
		crit.TextSize = 14
		crit.TextColor3 = CRIT_COLOR
		crit.Visible = false

		part.Parent = folder
		slots[i] = {
			part = part,
			gui = gui,
			label = label,
			crit = crit,
			active = false,
			age = 0,
			base = Vector3.zero,
			scale = 1,
			headshot = false,
		}
	end
end

-- A free slot, or the one that has been showing longest.
local function takeSlot(): NumberSlot?
	local oldest: NumberSlot? = nil
	for _, slot in slots do
		if not slot.active then
			return slot
		end
		if oldest == nil or slot.age > oldest.age then
			oldest = slot
		end
	end
	return oldest
end

local function showNumber(pos: Vector3, damage: number, headshot: boolean)
	local slot = takeSlot()
	if slot == nil then
		return
	end
	slot.active = true
	slot.age = 0
	slot.base = pos + Vector3.new(0, NUMBER_LIFT, 0)
	slot.scale = math.min(0.9 + damage / 60, NUMBER_MAX_SCALE)
	slot.headshot = headshot
	slot.part.Position = slot.base
	slot.label.Text = tostring(math.round(damage))
	slot.label.TextColor3 = if headshot then CRIT_COLOR else NUMBER_COLOR
	slot.label.TextSize = math.round(NUMBER_BASE_SIZE * slot.scale)
	slot.label.TextTransparency = 0
	slot.label.TextStrokeTransparency = 0.3
	slot.crit.Visible = headshot
	slot.crit.TextTransparency = 0
	slot.crit.TextStrokeTransparency = 0.3
	slot.gui.Enabled = true
end

local function startWash(isKill: boolean)
	local flash = Config.flash
	local duration = if isKill then flash.kill else flash.hit
	local alpha = if isKill then flash.killAlpha else flash.hitAlpha
	-- A kill wash is never cut short by a later plain hit.
	if washLeft > 0 and washIsKill and not isKill then
		return
	end
	washLeft = duration
	washDuration = duration
	washAlpha = alpha
	washIsKill = isKill
end

local function onHitFx(pos: any, damage: any, headshot: any, killed: any)
	if typeof(pos) ~= "Vector3" or type(damage) ~= "number" then
		return
	end
	local isHead = headshot == true
	local isKill = killed == true
	pcall(showNumber, pos, damage, isHead)
	startWash(isKill)
	if isKill then
		downLeft = DOWN_SHOW_SECONDS + DOWN_FADE_SECONDS
	end
end

local function animateNumbers(dt: number)
	local life = Config.numbers.time
	for _, slot in slots do
		if slot.active then
			slot.age += dt
			local t = slot.age / life
			if t >= 1 then
				slot.active = false
				slot.gui.Enabled = false
			else
				local eased = 1 - (1 - t) * (1 - t)
				slot.part.Position = slot.base + Vector3.new(0, Config.numbers.rise * eased, 0)
				local fade = math.clamp((t - NUMBER_FADE_START) / (1 - NUMBER_FADE_START), 0, 1)
				slot.label.TextTransparency = fade
				slot.label.TextStrokeTransparency = 0.3 + 0.7 * fade
				slot.crit.TextTransparency = fade
				slot.crit.TextStrokeTransparency = 0.3 + 0.7 * fade
			end
		end
	end
end

local function animateWashes(dt: number)
	local wash = hitWash
	if wash then
		if washLeft > 0 then
			washLeft = math.max(0, washLeft - dt)
			wash.BackgroundTransparency = 1 - washAlpha * (washLeft / washDuration)
		else
			wash.BackgroundTransparency = 1
		end
	end
	local strength = 0
	if hurtLeft > 0 then
		hurtLeft = math.max(0, hurtLeft - dt)
		strength = Config.flash.hurtAlpha * (hurtLeft / Config.flash.hurt)
	end
	if hurtTop and hurtBottom then
		hurtTop.BackgroundTransparency = 1 - strength
		hurtBottom.BackgroundTransparency = 1 - strength
	end
	local down = downLabel
	if down then
		local fade = 1
		if downLeft > 0 then
			downLeft = math.max(0, downLeft - dt)
			fade = if downLeft >= DOWN_FADE_SECONDS then 0 else 1 - downLeft / DOWN_FADE_SECONDS
		end
		down.TextTransparency = fade
		down.TextStrokeTransparency = 0.2 + 0.8 * fade
	end
end

local function onFrame(dt: number)
	animateNumbers(dt)
	animateWashes(dt)
end

-- Watches one character's Humanoid: a drop in Health starts the hurt tint.
local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(health: number)
		if health < last then
			hurtLeft = Config.flash.hurt
		end
		last = health
	end)
end

function FeedbackController:Start()
	local okGui, errGui = pcall(buildGui)
	if not okGui then
		warn(`[Feedback] gui failed: {errGui}`)
	end
	local okPool, errPool = pcall(buildPool)
	if not okPool then
		warn(`[Feedback] number pool failed: {errPool}`)
	end
	local okNet, errNet = pcall(Net.onClientEvent, "HitFx", onHitFx)
	if not okNet then
		warn(`[Feedback] HitFx unavailable: {errNet}`)
	end

	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(watchCharacter, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end

	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(onFrame, dt)
		if not ok then
			warn(`[Feedback] frame error: {err}`)
		end
	end)
end

return FeedbackController
