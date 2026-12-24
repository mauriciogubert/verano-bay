--!strict
-- What a phone shows on top of everything when something comes in: light glass cards that slide in from the top right, who
-- wrote on the left with the app's mark on their picture, the words, "now". The newest is on top and pushes the rest down.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Kit = require(script.Parent.Kit)

local WIDTH = 348
local TOP = 104
local GAP = 8
local MOST = 3
local LINE = 18
local GLASS = Color3.fromRGB(246, 246, 249)
local INK = Color3.fromRGB(16, 16, 20)
local GREY = Color3.fromRGB(116, 118, 128)
local IN = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local OUT = TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In)

export type Banner = {
	app: string,
	title: string,
	text: string,
	icon: Art.Icon?, -- the app's
	face: any, -- whoever wrote, a picture or a player's UserId; the app's icon becomes the small mark
	seconds: number?,
	tap: () -> (),
	tone: string?, -- which sound: "message", "job", "police", "money", "none"; a short notice otherwise
}
type Card = { app: string, frame: CanvasGroup, height: number, since: number, gone: boolean }

local Banners = {}
local holder: Frame
local cards: { Card } = {} -- the newest first
local TONES = {
	message = Interface.message,
	job = Interface.job,
	police = Interface.police,
	money = Interface.money,
	notice = Interface.notice,
}

local function settle()
	local y = 0
	for _, card in cards do
		TweenService:Create(card.frame, IN, { Position = UDim2.fromOffset(0, y) }):Play()
		y += card.height + GAP
	end
end

local function leave(card: Card)
	if card.gone then
		return
	end
	card.gone = true
	local i = table.find(cards, card)
	if i then
		table.remove(cards, i)
	end
	local at = card.frame.Position.Y.Offset
	local slide =
		TweenService:Create(card.frame, OUT, { Position = UDim2.fromOffset(WIDTH + 40, at), GroupTransparency = 0.4 })
	slide.Completed:Once(function()
		card.frame:Destroy()
	end)
	slide:Play()
	settle()
end

function Banners.build(gui: ScreenGui)
	holder = Kit.frame(gui, UDim2.new(1, -14, 0, TOP), UDim2.fromOffset(WIDTH, 10))
	holder.Name = "Banners"
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.ZIndex = 80
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local function fit()
		scale.Scale = math.clamp(gui.AbsoluteSize.Y / 720, 0.8, 1.5)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

function Banners.push(b: Banner)
	local tone = b.tone or (if b.app == "dispatch" then "police" elseif b.app == "call" then "none" else "notice")
	Sfx.flat((TONES :: any)[tone])
	local frame = Instance.new("CanvasGroup")
	frame.Name = b.app
	frame.BackgroundColor3 = GLASS
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(WIDTH + 40, 0)
	frame.Size = UDim2.fromOffset(WIDTH, 70)
	Kit.round(frame, 24)
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.new(1, 1, 1)
	rim.Transparency = 0.35
	rim.Thickness = 1
	rim.Parent = frame
	if b.face then
		local at = UDim2.new(0, 14, 0.5, -21)
		if type(b.face) == "number" then
			Kit.portrait(frame, b.face, at, 42)
		else
			Kit.round(Kit.icon(frame, b.face, at, 42), 21)
		end
		local ring = Kit.frame(frame, UDim2.new(0, 40, 0.5, 4), UDim2.fromOffset(20, 20), GLASS, 7)
		ring.ZIndex = 2
		Kit.icon(ring, b.icon, UDim2.fromOffset(1, 1), 18)
	else
		Kit.icon(frame, b.icon, UDim2.new(0, 14, 0.5, -20), 40)
	end
	local wide = UDim2.new(1, -86, 0, LINE)
	Kit.text(
		frame,
		b.title,
		16,
		{ font = Kit.BOLD, color = INK, at = UDim2.fromOffset(70, 12), size = UDim2.new(1, -126, 0, 20) }
	)
	Kit.text(frame, "now", 13, {
		color = GREY,
		at = UDim2.new(1, -56, 0, 13),
		size = UDim2.fromOffset(40, 18),
		align = Enum.TextXAlignment.Right,
	})
	local words = Kit.text(
		frame,
		b.text,
		15,
		{ color = INK, wrap = true, at = UDim2.fromOffset(70, 32), size = wide + UDim2.fromOffset(0, LINE * 2) }
	)
	words.TextYAlignment = Enum.TextYAlignment.Top
	words.TextTruncate = Enum.TextTruncate.AtEnd
	local press = Instance.new("TextButton")
	press.BackgroundTransparency = 1
	press.Text = ""
	press.Size = UDim2.fromScale(1, 1)
	press.ZIndex = 5
	press.Parent = frame
	Kit.tapped(press)
	frame.Parent = holder

	local card: Card = { app = b.app, frame = frame, height = 70, since = os.clock(), gone = false }
	press.Activated:Connect(function()
		leave(card)
		b.tap()
	end)
	task.spawn(function()
		RunService.PreRender:Wait()
		RunService.PreRender:Wait()
		if card.gone then
			return
		end
		-- One to three lines, and the card as tall as they need.
		local tall = words.TextBounds.Y / math.max(0.1, holder.AbsoluteSize.X / WIDTH)
		local lines = math.clamp(math.ceil(tall / LINE - 0.35), 1, 3)
		words.Size = UDim2.new(1, -86, 0, lines * LINE)
		card.height = math.max(68, 32 + lines * LINE + 13)
		frame.Size = UDim2.fromOffset(WIDTH, card.height)
		table.insert(cards, 1, card)
		if #cards > MOST then
			leave(cards[#cards])
		else
			settle()
		end
		task.wait(b.seconds or 6)
		leave(card)
	end)
end

-- Takes an app's cards away early.
function Banners.drop(app: string)
	for _, card in table.clone(cards) do
		if card.app == app then
			leave(card)
		end
	end
end

return Banners
