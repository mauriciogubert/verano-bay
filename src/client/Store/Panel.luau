--!strict
-- The window every counter in town opens: kinds of things on the left, cards in the middle, the chosen one on the right.
-- Sizes are in the window's own pixels (1120 x 700); it scales itself to the screen. One is open at a time, and walking
-- away from where it was opened shuts it.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local ItemPicture = require(ReplicatedStorage.Shared.Util.ItemPicture)
local Modal = require(ReplicatedStorage.Shared.Util.Modal)
local Kit = require(script.Parent.Parent.Phone.Kit)

local WIDTH, HEIGHT = 1120, 700
local WALK_AWAY = 16
local DARK = Color3.fromRGB(24, 20, 10)
local PLAIN, GAP, ACROSS = 108, 8, 5 -- cards that are only a picture: size, gap, how many side by side
local AT_ONCE, A_FRAME = 30, 24 -- cards made right away, and per frame after that

export type Tab = { id: string, name: string, item: string?, icon: Art.Icon? }
export type Card = {
	id: string,
	name: string,
	note: string,
	noteColor: Color3?,
	item: string?, -- drawn with ItemPicture
	icon: Art.Icon?, -- or a plain icon
	draw: ((holder: Frame) -> ())?, -- or whatever this draws
	late: ((holder: Frame) -> ())?, -- like draw, but only once it scrolls into view
	on: boolean?, -- framed in the accent colour: worn, owned, carried
	tag: string?, -- small mark in the corner ("" for just a dot)
	plain: boolean?, -- only the picture, no words
	thumb: number?, -- with plain: a Marketplace item, fetched when it scrolls into view
	crop: Rect?, -- which part of that 150 x 150 picture
	tap: () -> (),
}
export type Setup = {
	title: string,
	icon: Art.Icon?,
	accent: Color3,
	tabs: { Tab },
	fill: (tab: string) -> (), -- (re)draws cards and detail
	closed: (() -> ())?,
	footer: number?, -- pixels kept free under the cards
	sound: any?, -- what opening it sounds like; the shop bell when missing
}

type Shown = {
	button: TextButton,
	rim: UIStroke,
	note: TextLabel?,
	name: TextLabel?,
	tag: TextLabel,
	card: Card,
	waiting: ImageLabel?, -- its picture has not been asked for
	undrawn: Frame?, -- its `late` has not been called
}

local Panel = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local scaler: UIScale
local back: Frame
local rim: UIStroke
local titleIcon: ImageLabel
local title: TextLabel
local cash: TextLabel
local closeButton: TextButton
local tabList: ScrollingFrame
local grid: ScrollingFrame
local context: InputContext
Panel.footer = nil :: any
Panel.detail = nil :: any

local setup: Setup? = nil
local tab = ""
local shown: { Shown } = {}
local wanted: { Card } = {} -- what is to be shown; the last ones may still be in the making
local making = 0
local from: Vector3? = nil
local spin: ((number) -> ())? = nil
local spinSince = 0
local stale = false
local had = 0 -- the cash when last looked: less of it at a counter is a sale

local function rootOf(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Panel.stroke(parent: Instance, color: Color3, thick: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness = color, thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Panel.isOpen(title_: string?): boolean
	return setup ~= nil and (title_ == nil or (setup :: Setup).title == title_)
end

function Panel.accent(): Color3
	return if setup then setup.accent else Kit.ORANGE
end

local function paint(s: Shown)
	local card = s.card
	if s.name and s.note then
		s.name.Text = card.name
		s.note.Text = card.note
		s.note.TextColor3 = card.noteColor or Kit.SOFT
	end
	s.rim.Color = if card.on then Panel.accent() else Kit.LINE
	s.rim.Thickness = if card.on then 3 else 1.5
	s.button.BackgroundTransparency = 0
	s.tag.Text = card.tag or ""
	s.tag.Visible = card.tag ~= nil
end

-- Fetches the pictures of the plain cards that are in view, or nearly.
local function reveal()
	local step = (PLAIN + GAP) * scaler.Scale
	local top = grid.CanvasPosition.Y - step * 2
	local bottom = grid.CanvasPosition.Y + grid.AbsoluteSize.Y + step * 3
	for i, s in shown do
		local waiting, undrawn = s.waiting, s.undrawn
		if waiting or undrawn then
			local y = (i - 1) // ACROSS * step
			if y >= top and y <= bottom then
				if waiting then
					waiting.Image = `rbxthumb://type=Asset&id={s.card.thumb}&w=150&h=150`
				elseif undrawn and s.card.late then
					s.card.late(undrawn)
				end
				s.waiting, s.undrawn = nil, nil
			end
		end
	end
end

local function make(i: number)
	local card = wanted[i]
	local b = Instance.new("TextButton")
	b.Name = "Card_" .. card.id
	b.LayoutOrder = i
	b.Text = ""
	b.BackgroundColor3 = Kit.CARD
	b.Size = if card.plain then UDim2.fromOffset(PLAIN, PLAIN) else UDim2.fromOffset(140, 148)
	Kit.round(b, 12)
	local stroke = Panel.stroke(b, Kit.LINE, 1.5)
	local waiting: ImageLabel? = nil
	local undrawn: Frame? = nil
	if card.late then
		undrawn = Kit.frame(b, UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6))
	elseif card.thumb then
		local picture = Kit.icon(b, nil, UDim2.fromOffset(5, 5), PLAIN - 10)
		if card.crop then
			picture.ImageRectOffset = card.crop.Min
			picture.ImageRectSize = Vector2.new(card.crop.Width, card.crop.Height)
		end
		waiting = picture
	elseif card.draw then
		card.draw(
			if card.plain
				then Kit.frame(b, UDim2.fromOffset(6, 6), UDim2.fromOffset(PLAIN - 12, PLAIN - 12))
				else Kit.frame(b, UDim2.fromOffset(10, 8), UDim2.fromOffset(120, 94))
		)
	else
		local picture = if card.plain
			then Kit.icon(b, nil, UDim2.fromOffset(8, 8), PLAIN - 16)
			else Kit.icon(b, nil, UDim2.new(0.5, -47, 0, 8), 94)
		picture.Name = "Picture"
		if card.item then
			ItemPicture.set(picture, card.item)
		else
			Art.set(picture, card.icon)
		end
	end
	local name: TextLabel?, note: TextLabel? = nil, nil
	if not card.plain then
		name = Kit.text(b, "", 15, {
			font = Kit.BOLD,
			align = Enum.TextXAlignment.Center,
			at = UDim2.new(0, 4, 1, -44),
			size = UDim2.new(1, -8, 0, 18),
		})
		note = Kit.text(b, "", 14, {
			align = Enum.TextXAlignment.Center,
			at = UDim2.new(0, 4, 1, -24),
			size = UDim2.new(1, -8, 0, 17),
		})
	end
	local dot = card.tag == ""
	local tag = Kit.text(b, "", 13, {
		font = Kit.HEAVY,
		color = DARK,
		align = Enum.TextXAlignment.Center,
		at = if dot then UDim2.new(1, -20, 0, 8) else UDim2.new(1, -28, 0, 6),
		size = if dot then UDim2.fromOffset(12, 12) else UDim2.fromOffset(22, 22),
		z = 3,
	})
	tag.BackgroundTransparency = 0
	tag.BackgroundColor3 = Panel.accent()
	Kit.round(tag, 11)
	local s: Shown = {
		button = b,
		rim = stroke,
		name = name,
		note = note,
		tag = tag,
		card = card,
		waiting = waiting,
		undrawn = undrawn,
	}
	b.MouseEnter:Connect(function()
		if not s.card.on then
			stroke.Color = Kit.WHITE
		end
	end)
	b.MouseLeave:Connect(function()
		stroke.Color = if s.card.on then Panel.accent() else Kit.LINE
	end)
	Kit.tapped(b)
	b.Activated:Connect(function()
		s.card.tap()
	end)
	shown[i] = s
	paint(s)
	b.Parent = grid
end

local function clearCards()
	making += 1
	for _, s in shown do
		s.button:Destroy()
	end
	table.clear(shown)
	wanted = {}
end

-- The cards in the middle. The same ones as before are only repainted. A long list is made over a few frames.
function Panel.cards(cards: { Card })
	local same = #cards == #wanted
	for i, card in cards do
		same = same and wanted[i].id == card.id
	end
	if same then
		wanted = cards
		for i, s in shown do
			s.card = cards[i]
			paint(s)
		end
		return
	end
	clearCards()
	wanted = cards
	local mine = making
	for i = 1, math.min(AT_ONCE, #cards) do
		make(i)
	end
	grid.CanvasPosition = Vector2.zero
	reveal()
	if #cards > AT_ONCE then
		task.spawn(function()
			local i = AT_ONCE
			while i < #cards do
				task.wait()
				if making ~= mine then
					return
				end
				for _ = 1, A_FRAME do
					i += 1
					if wanted[i] then
						make(i)
					end
				end
				reveal()
			end
		end)
	end
end

-- The right side. Rows go down from the top, buttons up from the bottom.
local down, up = 0, 0
function Panel.clearDetail()
	spin = nil
	for _, child in Panel.detail:GetChildren() do
		if child:IsA("GuiObject") and child:GetAttribute("Keep") ~= true then
			child:Destroy()
		end
	end
	down, up = 0, 0
end

function Panel.skip(pixels: number)
	down += pixels
end

-- A big slowly turning picture of an item (or its icon).
function Panel.picture(id: string, height: number?)
	local h = height or 214
	local box = Kit.frame(Panel.detail, UDim2.fromOffset(0, down), UDim2.new(1, 0, 0, h), Kit.CARD, 12)
	local view, turn = ItemPicture.view(id, 1.4)
	if view then
		view.Position, view.Size = UDim2.fromOffset(10, 8), UDim2.new(1, -20, 1, -16)
		view.Parent = box
		spin, spinSince = turn, os.clock()
	else
		ItemPicture.set(Kit.icon(box, nil, UDim2.new(0.5, -70, 0.5, -70), 140), id)
	end
	down += h + 12
end

function Panel.text(text: string, px: number, color: Color3?, heavy: boolean?)
	local label = Kit.text(Panel.detail, text, px, {
		color = color,
		font = if heavy then Kit.HEAVY else nil,
		at = UDim2.fromOffset(0, down),
		size = UDim2.new(1, 0, 0, px + 6),
		wrap = not heavy,
	})
	if not heavy then
		label.TextYAlignment = Enum.TextYAlignment.Top
		local lines = math.max(1, math.ceil(#text * px * 0.48 / 304))
		label.Size = UDim2.new(1, 0, 0, lines * (px + 3) + 3)
		down += lines * (px + 3) + 5
	else
		down += px + 8
	end
end

-- A labelled bar, 0..1.
function Panel.bar(name: string, share: number, value: string)
	Kit.text(
		Panel.detail,
		name,
		14,
		{ color = Kit.SOFT, at = UDim2.fromOffset(0, down), size = UDim2.fromOffset(92, 18) }
	)
	local track = Kit.frame(Panel.detail, UDim2.fromOffset(94, down + 6), UDim2.new(1, -150, 0, 7), Kit.LINE, 4)
	Kit.frame(track, UDim2.new(), UDim2.fromScale(math.clamp(share, 0.02, 1), 1), Panel.accent(), 4)
	Kit.text(Panel.detail, value, 14, {
		font = Kit.BOLD,
		align = Enum.TextXAlignment.Right,
		at = UDim2.new(1, -52, 0, down),
		size = UDim2.fromOffset(52, 18),
	})
	down += 24
end

-- A button at the bottom; `half` puts two on one line.
function Panel.action(text: string, enabled: boolean, onTap: () -> (), quiet: boolean?): TextButton
	up += 52
	local color = if not enabled then Kit.LINE elseif quiet then Kit.CARD else Panel.accent()
	local b = Kit.button(Panel.detail, text, color, function()
		if enabled then
			onTap()
		elseif string.find(text, "$", 1, true) then
			Sfx.flat(Interface.denied) -- a price they cannot pay
		end
	end, UDim2.new(1, 0, 0, 44), UDim2.new(0, 0, 1, -up + 8))
	b.Name = "Action"
	b.TextSize = 17
	b.TextColor3 = if enabled and not quiet then DARK elseif enabled then Kit.WHITE else Kit.SOFT
	b.AutoButtonColor = enabled
	return b
end

function Panel.refresh()
	if setup and not stale then
		stale = true
		task.defer(function()
			stale = false
			if setup then
				setup.fill(tab)
			end
		end)
	end
end

function Panel.pick(id: string)
	tab = id
	for _, b in tabList:GetChildren() do
		if b:IsA("TextButton") then
			local on = b.Name == id
			b.BackgroundColor3 = if on then Panel.accent() else Kit.CARD
			local label = b:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then DARK else Kit.WHITE
		end
	end
	if setup then
		setup.fill(id)
	end
end

local function drawTabs(tabs: { Tab })
	for _, b in tabList:GetChildren() do
		if b:IsA("GuiObject") then
			b:Destroy()
		end
	end
	for i, t in tabs do
		local b = Instance.new("TextButton")
		b.Name = t.id
		b.LayoutOrder = i
		b.Text = ""
		b.BorderSizePixel = 0
		b.Size = UDim2.fromOffset(164, 38)
		Kit.round(b, 10)
		local x = 12
		if t.item or t.icon then
			local picture = Kit.icon(b, t.icon, UDim2.new(0, 8, 0.5, -16), 32)
			if t.item then
				ItemPicture.set(picture, t.item)
			end
			x = 48
		end
		local label =
			Kit.text(b, t.name, 15, { font = Kit.BOLD, at = UDim2.fromOffset(x, 0), size = UDim2.new(1, -x - 4, 1, 0) })
		label.Name = "Label"
		b.Activated:Connect(function()
			Panel.pick(t.id)
		end)
		Kit.tapped(b)
		b.Parent = tabList
	end
end

local function layout()
	local size = Workspace.CurrentCamera.ViewportSize
	scaler.Scale = math.clamp(math.min(size.X / (WIDTH + 40), size.Y / (HEIGHT + 60)), 0.35, 1.7)
end

local function money()
	cash.Text = Kit.cash((player:GetAttribute("Cash") :: number?) or 0)
end

function Panel.close()
	local was = setup
	if was == nil then
		return
	end
	setup = nil
	spin = nil
	gui.Enabled = false
	context.Enabled = false
	Modal.set("Store", false)
	Sfx.flat(Interface.shopClose)
	clearCards()
	Panel.clearDetail()
	for _, child in Panel.footer:GetChildren() do
		child:Destroy()
	end
	if was.closed then
		was.closed()
	end
end

function Panel.open(what: Setup, first: string?)
	Panel.close()
	setup = what
	local root = rootOf()
	from = if root then root.Position else nil
	rim.Color = what.accent
	Art.set(titleIcon, what.icon)
	title.Text = what.title
	money()
	local footer = what.footer or 0
	grid.Size = UDim2.fromOffset(596, 604 - footer)
	Panel.footer.Position = UDim2.fromOffset(196, 682 - footer)
	Panel.footer.Size = UDim2.fromOffset(596, footer)
	drawTabs(what.tabs)
	layout()
	gui.Enabled = true
	context.Enabled = true
	Modal.set("Store", true)
	had = (player:GetAttribute("Cash") :: number?) or 0
	Sfx.flat(what.sound or Interface.shopOpen)
	Panel.pick(first or what.tabs[1].id)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.defer(function()
			GuiService.SelectedObject = tabList:FindFirstChildWhichIsA("TextButton")
		end)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Store"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 40
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	back = Kit.frame(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(WIDTH, HEIGHT), Kit.BACK, 18)
	back.AnchorPoint = Vector2.new(0.5, 0.5)
	back.BackgroundTransparency = 0.06
	back.Active = true
	scaler = Instance.new("UIScale")
	scaler.Parent = back
	rim = Panel.stroke(back, Kit.ORANGE, 2)
	rim.Transparency = 0.3
	titleIcon = Kit.icon(back, nil, UDim2.fromOffset(18, 14), 44)
	title =
		Kit.text(back, "", 26, { font = Kit.HEAVY, at = UDim2.fromOffset(74, 20), size = UDim2.fromOffset(560, 32) })
	cash = Kit.text(back, "", 22, {
		font = Kit.HEAVY,
		color = Kit.GREEN,
		align = Enum.TextXAlignment.Right,
		at = UDim2.new(1, -290, 0, 20),
		size = UDim2.fromOffset(212, 32),
	})
	closeButton = Kit.button(back, "X", Kit.CARD, Panel.close, UDim2.fromOffset(40, 40), UDim2.new(1, -58, 0, 16))
	closeButton.Name = "Close"

	tabList = Instance.new("ScrollingFrame")
	tabList.Name = "Tabs"
	tabList.BackgroundTransparency = 1
	tabList.BorderSizePixel = 0
	tabList.ScrollBarThickness = 0
	tabList.Position, tabList.Size = UDim2.fromOffset(18, 78), UDim2.fromOffset(166, 604)
	tabList.CanvasSize = UDim2.new()
	tabList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local column = Instance.new("UIListLayout")
	column.Padding = UDim.new(0, 5)
	column.SortOrder = Enum.SortOrder.LayoutOrder
	column.Parent = tabList
	tabList.Parent = back

	grid = Instance.new("ScrollingFrame")
	grid.Name = "Cards"
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Position = UDim2.fromOffset(196, 78)
	grid.ScrollBarThickness = 5
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3), UDim.new(0, 6)
	pad.Parent = grid
	local flow = Instance.new("UIListLayout")
	flow.FillDirection = Enum.FillDirection.Horizontal
	flow.Wraps = true
	flow.Padding = UDim.new(0, GAP)
	flow.SortOrder = Enum.SortOrder.LayoutOrder
	flow.Parent = grid
	grid:GetPropertyChangedSignal("CanvasPosition"):Connect(reveal)
	grid.Parent = back

	Panel.footer = Kit.frame(back, UDim2.fromOffset(196, 682), UDim2.fromOffset(596, 0))
	Panel.detail = Kit.frame(back, UDim2.fromOffset(806, 78), UDim2.fromOffset(296, 604))
	gui.Parent = player:WaitForChild("PlayerGui")

	context = Instance.new("InputContext")
	context.Name = "Store"
	context.Priority = 3000
	context.Sink = false
	context.Enabled = false
	local action = Instance.new("InputAction")
	action.Name = "Close"
	action.Type = Enum.InputActionType.Bool
	for _, code in { Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			Panel.close()
		end
	end)
	action.Parent = context
	context.Parent = player:WaitForChild("PlayerScripts")

	player:GetAttributeChangedSignal("Cash"):Connect(function()
		local now = (player:GetAttribute("Cash") :: number?) or 0
		if setup and now < had then
			Sfx.flat(Interface.buy)
		end
		had = now
		money()
		Panel.refresh()
	end)
	RunService.PreRender:Connect(function()
		if setup == nil then
			return
		end
		if spin then
			spin((os.clock() - spinSince) * 26 % 360 + 0.001)
		end
		local root = rootOf()
		if from and (root == nil or (root.Position - from).Magnitude > WALK_AWAY) then
			Panel.close()
		end
	end)
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
end

build()

return Panel
