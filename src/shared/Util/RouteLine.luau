--!strict
-- Client: draws a line of world points on a 2D map with round-ended frames.
--   line:draw(points, toMap, width, w, h)   toMap(worldPoint) -> x, y in pixels; legs outside 0..w, 0..h are skipped

local BLUE = Color3.fromRGB(58, 142, 255)
local EDGE = Color3.fromRGB(18, 66, 160)

local RouteLine = {}
RouteLine.__index = RouteLine

function RouteLine.new(parent: Instance, zIndex: number)
	return setmetatable({ parent = parent, z = zIndex, legs = {} :: { { Frame } } }, RouteLine)
end

local function bar(parent: Instance, z: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = "Leg"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.ZIndex = z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

function RouteLine.draw(
	self: any,
	points: { Vector3 },
	toMap: (Vector3) -> (number, number),
	width: number,
	x0: number,
	y0: number,
	x1: number,
	y1: number
)
	local used = 0
	local px, py = 0, 0
	for i, p in points do
		local x, y = toMap(p)
		if
			i > 1
			and math.max(x, px) > x0
			and math.max(y, py) > y0
			and math.min(x, px) < x1
			and math.min(y, py) < y1
		then
			used += 1
			local leg = self.legs[used]
			if leg == nil then
				leg = { bar(self.parent, self.z, EDGE), bar(self.parent, self.z + 1, BLUE) }
				self.legs[used] = leg
			end
			local dx, dy = x - px, y - py
			local long, turn = math.sqrt(dx * dx + dy * dy), math.deg(math.atan2(dy, dx))
			local at = UDim2.fromOffset((x + px) / 2, (y + py) / 2)
			for j, f in leg do
				local w = if j == 1 then width + 2.5 else width
				f.Position = at
				f.Size = UDim2.fromOffset(long + w, w)
				f.Rotation = turn
				f.Visible = true
			end
		end
		px, py = x, y
	end
	for i = used + 1, #self.legs do
		self.legs[i][1].Visible = false
		self.legs[i][2].Visible = false
	end
end

return RouteLine
