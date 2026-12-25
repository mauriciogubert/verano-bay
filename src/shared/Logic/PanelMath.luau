--!strict
-- Pure maths for the item wheel, a panel that floats in the world, and the inventory's layout.
--   A panel is a Part in front of the camera with a SurfaceGui on its Back face (+Z, so an unrotated part in camera
--   space faces the viewer with +X to the right). Clicks are found by casting the pointer's ray onto that face.
-- The wheel's lengths are design units: pixels at 720p, times the panel's scale on other screens.

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = {
	width: number, -- of the canvas
	height: number,
	body: Rect,
	slots: { [string]: Rect }, -- by inventory address
	avatar: Rect,
	close: Rect,
}

local PanelMath = {}

PanelMath.SEGMENTS = 8
PanelMath.MAX_TILT = 16 -- degrees
PanelMath.SEGMENT_DELAY = 0.03 -- seconds between segments popping in
PanelMath.POP = 0.16 -- seconds one segment takes to pop in
PanelMath.CLOSE_DELAY = 0.012
PanelMath.SHRINK = 0.09
local MIN_TEXT_PX = 11

-- How big one design unit is in pixels: `design` units take 78% of the short side of a big screen and up to 96% of a
-- phone's, and never more than `maxWidth` pixels for `designWidth` units.
function PanelMath.scale(shortSide: number, design: number, designWidth: number?, maxWidth: number?): number
	local small = math.clamp((720 - shortSide) / 320, 0, 1)
	local scale = shortSide * (0.78 + 0.18 * small) / design
	if designWidth ~= nil and maxWidth ~= nil then
		scale = math.min(scale, maxWidth / designWidth)
	end
	return math.max(0.1, scale)
end

-- 0 on a 720 pixel or taller screen, 1 on a phone.
function PanelMath.smallness(shortSide: number): number
	return math.clamp((720 - shortSide) / 320, 0, 1)
end

-- A text size in design units that stays readable once scaled down.
function PanelMath.text(size: number, scale: number): number
	return math.ceil(math.max(size, MIN_TEXT_PX / scale))
end

-- Studs one screen pixel covers at `distance` in front of the camera.
function PanelMath.studsPerPixel(distance: number, fovDeg: number, viewportHeight: number): number
	return 2 * distance * math.tan(math.rad(fovDeg) / 2) / math.max(1, viewportHeight)
end

-- The world direction through a viewport pixel, and the pixel a world point is drawn at (vertical field of view).
function PanelMath.viewRay(camera: CFrame, fovDeg: number, viewport: Vector2, at: Vector2): Vector3
	local unit = PanelMath.studsPerPixel(1, fovDeg, viewport.Y)
	local offset = at - viewport / 2
	return camera:VectorToWorldSpace(Vector3.new(offset.X * unit, -offset.Y * unit, -1)).Unit
end

function PanelMath.toViewport(camera: CFrame, fovDeg: number, viewport: Vector2, point: Vector3): Vector2
	local unit = PanelMath.studsPerPixel(1, fovDeg, viewport.Y)
	local l = camera:PointToObjectSpace(point)
	local depth = math.max(1e-3, -l.Z)
	return viewport / 2 + Vector2.new(l.X, -l.Y) / (depth * unit)
end

-- The lean of a panel toward a pointer at (nx, ny), -1..1 from its centre, y down: pitch and yaw in radians for
-- CFrame.Angles(pitch, yaw, 0). The two together never pass maxDeg.
function PanelMath.tilt(nx: number, ny: number, maxDeg: number): (number, number)
	local len = math.sqrt(nx * nx + ny * ny)
	if len > 1 then
		nx, ny = nx / len, ny / len
	end
	return math.rad(ny * maxDeg), math.rad(nx * maxDeg)
end

-- Where a ray meets a panel's Back face, in canvas units (0, 0 = top left); nil when it misses the plane. Points beside
-- the panel come back outside 0..canvas.
function PanelMath.toCanvas(
	plane: CFrame,
	size: Vector3,
	canvas: Vector2,
	origin: Vector3,
	direction: Vector3
): Vector2?
	local o = plane:PointToObjectSpace(origin)
	local d = plane:VectorToObjectSpace(direction)
	if math.abs(d.Z) < 1e-6 then
		return nil
	end
	local t = (size.Z / 2 - o.Z) / d.Z
	if t <= 0 then
		return nil
	end
	local hit = o + d * t
	return Vector2.new((0.5 + hit.X / size.X) * canvas.X, (0.5 - hit.Y / size.Y) * canvas.Y)
end

-- The other way round: the world point of a canvas position.
function PanelMath.toWorld(plane: CFrame, size: Vector3, canvas: Vector2, x: number, y: number): Vector3
	return plane * Vector3.new((x / canvas.X - 0.5) * size.X, (0.5 - y / canvas.Y) * size.Y, size.Z / 2)
end

-- The wheel segment a direction from the centre points at (y down): 1 is centred at the top, then clockwise. Nil
-- inside the dead zone.
function PanelMath.segment(x: number, y: number, deadZone: number): number?
	if x * x + y * y < deadZone * deadZone or (x == 0 and y == 0) then
		return nil
	end
	local step = 360 / PanelMath.SEGMENTS
	local angle = math.deg(math.atan2(x, -y)) % 360
	return math.floor(angle / step + 0.5) % PanelMath.SEGMENTS + 1
end

-- Unit direction of a segment's centre line, y down.
function PanelMath.segmentDir(i: number): (number, number)
	local angle = math.rad((i - 1) * 360 / PanelMath.SEGMENTS)
	return math.sin(angle), -math.cos(angle)
end

-- Size (0..about 1.1..1) of segment i, t seconds after opening: one after another, with a little overshoot.
function PanelMath.popIn(i: number, t: number): number
	local p = math.clamp((t - (i - 1) * PanelMath.SEGMENT_DELAY) / PanelMath.POP, 0, 1)
	local c = 1.9
	local q = p - 1
	return if p <= 0 then 0 else 1 + (c + 1) * q * q * q + c * q * q
end

-- Size of segment i, t seconds after the wheel began to close.
function PanelMath.popOut(i: number, t: number): number
	local p = math.clamp((t - (i - 1) * PanelMath.CLOSE_DELAY) / PanelMath.SHRINK, 0, 1)
	return 1 - p * p
end

function PanelMath.openSeconds(): number
	return (PanelMath.SEGMENTS - 1) * PanelMath.SEGMENT_DELAY + PanelMath.POP
end

function PanelMath.closeSeconds(): number
	return (PanelMath.SEGMENTS - 1) * PanelMath.CLOSE_DELAY + PanelMath.SHRINK
end

-- Inventory layout: in art pixels, on a 176 x 166 panel ---------------------------------------------------------------
local SLOT = 18
local WORN = { "head", "chest", "hands", "feet" } -- the column beside the character

function PanelMath.inventory(): Layout
	local slots: { [string]: Rect } = {}
	local function slot(address: string, x: number, y: number)
		slots[address] = { x = x, y = y, w = SLOT, h = SLOT }
	end
	for i, address in WORN do
		slot(address, 7, 7 + (i - 1) * SLOT)
	end
	slot("face", 76, 61)
	for row = 0, 2 do
		for column = 0, 8 do
			slot(`b{row * 9 + column + 1}`, 7 + column * SLOT, 83 + row * SLOT)
		end
	end
	-- The bottom row is the weapon wheel; the bag on your back ends it.
	for i = 1, PanelMath.SEGMENTS do
		slot(`w{i}`, 7 + (i - 1) * SLOT, 141)
	end
	slot("back", 7 + 8 * SLOT, 141)
	return {
		width = 176,
		height = 166,
		body = { x = 0, y = 0, w = 176, h = 166 },
		slots = slots,
		avatar = { x = 25, y = 7, w = 51, h = 72 },
		close = { x = 158, y = 6, w = 11, h = 11 },
	}
end

-- How many screen pixels one art pixel of the inventory is: whole numbers only, so every bevel stays crisp.
function PanelMath.pixel(viewport: Vector2): number
	local l = PanelMath.inventory()
	local share = 0.8 + 0.16 * PanelMath.smallness(math.min(viewport.X, viewport.Y))
	return math.max(1, math.floor(math.min(viewport.Y * share / l.height, viewport.X * 0.96 / l.width)))
end

function PanelMath.inside(rect: Rect, x: number, y: number): boolean
	return x >= rect.x and y >= rect.y and x < rect.x + rect.w and y < rect.y + rect.h
end

function PanelMath.overlap(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- The key of the rect under a point, if any.
function PanelMath.at(rects: { [string]: Rect }, x: number, y: number): string?
	for key, rect in rects do
		if PanelMath.inside(rect, x, y) then
			return key
		end
	end
	return nil
end

-- Gamepad: the slot next to `from` in a direction (dx, dy), each -1, 0 or 1. Stays put at the edge.
function PanelMath.neighbor(rects: { [string]: Rect }, from: string, dx: number, dy: number): string
	local a = rects[from]
	if a == nil then
		return from
	end
	local ax, ay = a.x + a.w / 2, a.y + a.h / 2
	local best, bestCost = from, math.huge
	for key, rect in rects do
		local ox, oy = rect.x + rect.w / 2 - ax, rect.y + rect.h / 2 - ay
		local along = ox * dx + oy * dy
		local across = math.abs(ox * dy) + math.abs(oy * dx)
		if key ~= from and along > 1 then
			local cost = along + across * 3
			if cost < bestCost - 1e-6 or (math.abs(cost - bestCost) <= 1e-6 and key < best) then
				best, bestCost = key, cost
			end
		end
	end
	return best
end

-- Top-left of a tooltip of size (w, h) beside the pointer, kept on the canvas.
function PanelMath.tooltip(x: number, y: number, w: number, h: number, width: number, height: number): (number, number)
	local tx = x + 18
	if tx + w > width then
		tx = x - 12 - w
	end
	return math.clamp(tx, 0, math.max(0, width - w)), math.clamp(y - h / 2, 0, math.max(0, height - h))
end

return PanelMath
