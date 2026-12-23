--!strict
-- Client: the look of the inventory: flat grey panels with a cut-corner black outline and a white and a dark edge, and
-- sunken slots. Everything is laid out in whole "art pixels", k screen pixels each.

local BlockPanel = {}

BlockPanel.BODY = Color3.fromRGB(198, 198, 198)
BlockPanel.SUNK = Color3.fromRGB(139, 139, 139)
BlockPanel.LIGHT = Color3.new(1, 1, 1)
BlockPanel.SHADE = Color3.fromRGB(85, 85, 85)
BlockPanel.DEEP = Color3.fromRGB(55, 55, 55)
BlockPanel.INK = Color3.fromRGB(64, 64, 64)
BlockPanel.FONT = Enum.Font.Arcade

local BLACK = Color3.new(0, 0, 0)

function BlockPanel.box(
	parent: Instance,
	name: string,
	k: number,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Position = UDim2.fromOffset(x * k, y * k)
	f.Size = UDim2.fromOffset(w * k, h * k)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end
local box = BlockPanel.box

-- A raised panel of w x h art pixels, in the middle of its parent.
function BlockPanel.panel(parent: Instance, name: string, k: number, w: number, h: number): Frame
	local root = Instance.new("Frame")
	root.Name = name
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(w * k, h * k)
	root.BackgroundTransparency = 1
	local C = BlockPanel
	-- The outline, one art pixel wide, with stepped corners.
	box(root, "Edge", k, 2, 0, w - 5, h, BLACK)
	box(root, "Edge", k, 0, 2, w, h - 5, BLACK)
	box(root, "Edge", k, 1, 1, w - 3, h - 3, BLACK)
	box(root, "Edge", k, 3, 3, w - 4, h - 4, BLACK)
	box(root, "Edge", k, 3, 3, w - 3, h - 5, BLACK)
	box(root, "Edge", k, 3, 3, w - 5, h - 3, BLACK)
	-- White from the top left, dark from the bottom right, the face over both.
	box(root, "Light", k, 1, 2, w - 4, h - 5, C.LIGHT)
	box(root, "Light", k, 2, 1, w - 5, h - 4, C.LIGHT)
	box(root, "Shade", k, 3, 3, w - 4, h - 5, C.SHADE)
	box(root, "Shade", k, 3, 3, w - 5, h - 4, C.SHADE)
	box(root, "Face", k, 3, 3, w - 6, h - 6, C.BODY)
	box(root, "Corner", k, 3, 3, 1, 1, C.LIGHT)
	box(root, "Corner", k, w - 4, h - 4, 1, 1, C.SHADE)
	root.Parent = parent
	return root
end

-- A sunken field: dark from the top left, white from the bottom right.
function BlockPanel.well(
	parent: Instance,
	name: string,
	k: number,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3?
): Frame
	local C = BlockPanel
	local f = box(parent, name, k, x, y, w, h, color or C.SUNK)
	box(f, "Top", k, 0, 0, w - 1, 1, C.DEEP)
	box(f, "Left", k, 0, 0, 1, h - 1, C.DEEP)
	box(f, "Bottom", k, 1, h - 1, w - 1, 1, C.LIGHT)
	box(f, "Right", k, w - 1, 1, 1, h - 1, C.LIGHT)
	return f
end

-- White figures with a hard shadow, bottom right.
function BlockPanel.count(parent: Instance, k: number, w: number): TextLabel
	local function text(name: string, dx: number, color: Color3, z: number): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.AnchorPoint = Vector2.new(1, 1)
		l.Position = UDim2.new(1, dx * k, 1, dx * k)
		l.Size = UDim2.fromOffset(w * k, 9 * k)
		l.BackgroundTransparency = 1
		l.Font = BlockPanel.FONT
		l.TextSize = 9 * k
		l.TextColor3 = color
		l.TextXAlignment = Enum.TextXAlignment.Right
		l.TextYAlignment = Enum.TextYAlignment.Bottom
		l.Text = ""
		l.ZIndex = z
		return l
	end
	local front = text("Count", 0, BlockPanel.LIGHT, 6)
	local shadow = text("Shadow", 1, Color3.fromRGB(63, 63, 63), 5)
	front:GetPropertyChangedSignal("Text"):Connect(function()
		shadow.Text = front.Text
	end)
	shadow.Parent = parent
	front.Parent = parent
	return front
end

return BlockPanel
