--!strict
-- The phone's building blocks: colours, text, buttons, scrolling lists and rows. Sizes are in the phone's own pixels
-- (its screen is 340 x 700); the phone scales itself to the window.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Art = require(ReplicatedStorage.Shared.Config.Art)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local Kit = {}

Kit.BACK = Color3.fromRGB(14, 16, 23)
Kit.CARD = Color3.fromRGB(30, 33, 44)
Kit.LINE = Color3.fromRGB(52, 57, 72)
Kit.WHITE = Color3.new(1, 1, 1)
Kit.SOFT = Color3.fromRGB(152, 160, 180)
Kit.BLUE = Color3.fromRGB(56, 132, 255)
Kit.GREEN = Color3.fromRGB(46, 196, 104)
Kit.RED = Color3.fromRGB(236, 66, 58)
Kit.ORANGE = Color3.fromRGB(255, 158, 56)

local FAMILY = "rbxasset://fonts/families/BuilderSans.json"
Kit.REGULAR = Font.new(FAMILY, Enum.FontWeight.Medium)
Kit.BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
Kit.HEAVY = Font.new(FAMILY, Enum.FontWeight.ExtraBold)

export type TextOptions = {
	color: Color3?,
	font: Font?,
	at: UDim2?,
	size: UDim2?,
	align: Enum.TextXAlignment?,
	wrap: boolean?,
	z: number?,
	auto: boolean?, -- as tall as its text
}

-- The soft tap under every button. Kit's own have it; call this for a button made by hand.
function Kit.tapped(button: GuiButton)
	button.Activated:Connect(function()
		Sfx.flat(Interface.tap)
	end)
end

-- A key click for every change somebody types into a box.
function Kit.typing(box: TextBox)
	local last = 0
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box:IsFocused() and os.clock() - last > 0.05 then
			last = os.clock()
			Sfx.flat(Interface.key)
		end
	end)
end

function Kit.round(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

function Kit.frame(parent: Instance, at: UDim2, size: UDim2, color: Color3?, corner: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position, f.Size = at, size
	f.BackgroundTransparency = if color then 0 else 1
	f.BackgroundColor3 = color or Kit.CARD
	if corner then
		Kit.round(f, corner)
	end
	f.Parent = parent
	return f
end

function Kit.text(parent: Instance, text: string, px: number, options: TextOptions?): TextLabel
	local o: TextOptions = options or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = o.font or Kit.REGULAR
	l.TextSize = px
	l.TextColor3 = o.color or Kit.WHITE
	l.Position = o.at or UDim2.new()
	l.Size = o.size or UDim2.new(1, 0, 0, px + 6)
	l.TextXAlignment = o.align or Enum.TextXAlignment.Left
	l.TextWrapped = o.wrap == true or o.auto == true
	l.TextTruncate = if l.TextWrapped then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	l.ZIndex = o.z or 1
	if o.auto then
		l.AutomaticSize = Enum.AutomaticSize.Y
	end
	l.Text = text
	l.Parent = parent
	return l
end

function Kit.icon(parent: Instance, icon: Art.Icon?, at: UDim2, px: number, color: Color3?): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.Position = at
	l.Size = UDim2.fromOffset(px, px)
	if color then
		l.ImageColor3 = color
	end
	Art.set(l, icon)
	l.Parent = parent
	return l
end

-- A player's picture.
function Kit.portrait(parent: Instance, userId: number, at: UDim2, px: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundColor3 = Kit.LINE
	l.BorderSizePixel = 0
	l.Position = at
	l.Size = UDim2.fromOffset(px, px)
	l.Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`
	Kit.round(l, math.floor(px / 2))
	l.Parent = parent
	return l
end

function Kit.button(
	parent: Instance,
	text: string,
	color: Color3,
	onTap: () -> (),
	size: UDim2?,
	at: UDim2?
): TextButton
	local b = Instance.new("TextButton")
	b.Size = size or UDim2.fromOffset(70, 32)
	b.Position = at or UDim2.new()
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.FontFace = Kit.BOLD
	b.TextSize = 15
	b.TextColor3 = Kit.WHITE
	b.Text = text
	Kit.round(b, 10)
	b.Activated:Connect(onTap)
	Kit.tapped(b)
	b.Parent = parent
	return b
end

-- A column that scrolls.
function Kit.list(parent: Instance, top: number?, bottom: number?): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = UDim2.fromOffset(14, top or 0)
	s.Size = UDim2.new(1, -28, 1, -(top or 0) - (bottom or 0))
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 0
	s.ClipsDescendants = true
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = s
	s.Parent = parent
	return s
end

local function nextOrder(list: Instance): number
	local n = ((list:GetAttribute("Rows") :: number?) or 0) + 1
	list:SetAttribute("Rows", n)
	return n
end

function Kit.clear(list: Instance)
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	list:SetAttribute("Rows", 0)
end

function Kit.heading(list: Instance, text: string): TextLabel
	local l = Kit.text(list, text, 14, { color = Kit.SOFT, font = Kit.BOLD, size = UDim2.new(1, 0, 0, 24) })
	l.LayoutOrder = nextOrder(list)
	return l
end

function Kit.note(list: Instance, text: string): TextLabel
	local l = Kit.text(list, text, 14, { color = Kit.SOFT, auto = true, size = UDim2.fromScale(1, 0) })
	l.LayoutOrder = nextOrder(list)
	return l
end

export type RowOptions = {
	icon: Art.Icon?,
	iconColor: Color3?,
	userId: number?, -- that player's picture instead of an icon
	title: string,
	sub: string?,
	subColor: Color3?,
	buttons: { { text: string, color: Color3?, tap: () -> () } }?, -- from the right
	tap: (() -> ())?,
	height: number?,
}
export type Row = { frame: Frame, title: TextLabel, sub: TextLabel }

function Kit.row(list: Instance, o: RowOptions): Row
	local height = o.height or 56
	local f = Kit.frame(list, UDim2.new(), UDim2.new(1, 0, 0, height), Kit.CARD, 14)
	f.LayoutOrder = nextOrder(list)
	local x = 14
	if o.icon then
		Kit.icon(f, o.icon, UDim2.new(0, 10, 0.5, -17), 34, o.iconColor)
		x = 54
	elseif o.userId then
		Kit.portrait(f, o.userId, UDim2.new(0, 10, 0.5, -18), 36)
		x = 56
	end
	local right = 10
	for _, def in o.buttons or {} do
		local w = math.max(58, 22 + #def.text * 8)
		local b = Kit.button(
			f,
			def.text,
			def.color or Kit.BLUE,
			def.tap,
			UDim2.fromOffset(w, 32),
			UDim2.new(1, -right - w, 0.5, -16)
		)
		b.ZIndex = 3
		right += w + 6
	end
	local width = UDim2.new(1, -x - right, 0, 20)
	local title = Kit.text(
		f,
		o.title,
		16,
		{ font = Kit.BOLD, at = UDim2.new(0, x, 0.5, if o.sub then -20 else -10), size = width }
	)
	local sub =
		Kit.text(f, o.sub or "", 13, { color = o.subColor or Kit.SOFT, at = UDim2.new(0, x, 0.5, 1), size = width })
	if o.tap then
		local b = Instance.new("TextButton")
		b.BackgroundTransparency = 1
		b.Text = ""
		b.Size = UDim2.fromScale(1, 1)
		b.ZIndex = 2
		b.Activated:Connect(o.tap)
		Kit.tapped(b)
		b.Parent = f
	end
	return { frame = f, title = title, sub = sub }
end

function Kit.clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

function Kit.cash(n: number): string
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (if s:sub(1, 1) == "," then s:sub(2) else s)
end

return Kit
