--!strict
-- Where the corner pieces of the HUD go, pure. Drawn for a screen 900 px high (the minimap 252 x 140, 27 from the left and 24
-- from the bottom) and scaled with the real one. Rectangles are in viewport pixels.

export type Rect = { x: number, y: number, w: number, h: number }

local HudLayout = {}

HudLayout.TOPBAR = 58 -- Roblox's own buttons, top left

function HudLayout.scale(viewport: Vector2): number
	return math.clamp(math.min(viewport.Y / 900, viewport.X / 1200), 0.5, 2)
end

-- Bottom left; on touch the thumb stick lives there, so it goes to the top left, under Roblox's buttons.
function HudLayout.map(viewport: Vector2, touch: boolean): Rect
	if touch then
		local w = math.clamp(viewport.X * 0.2, 140, 200)
		return { x = 16, y = HudLayout.TOPBAR + 4, w = w, h = math.min(w * 0.55, 88) }
	end
	local k = HudLayout.scale(viewport)
	local w, h = 252 * k, 140 * k
	return { x = 27 * k, y = viewport.Y - 24 * k - h, w = w, h = h }
end

-- The limb figure: standing on the map's top edge; on touch beside the map, clear of the thumb stick.
function HudLayout.body(viewport: Vector2, touch: boolean): Rect
	local map = HudLayout.map(viewport, touch)
	if not touch then
		local k = HudLayout.scale(viewport)
		local h = 128 * k
		return { x = map.x, y = map.y - 12 * k - h, w = h * 0.8, h = h }
	end
	local h = map.h * 0.94
	return { x = map.x + map.w + 14 * HudLayout.scale(viewport), y = map.y + (map.h - h) / 2, w = h * 0.8, h = h }
end

-- The round speedometer: bottom right; on touch at the bottom centre, between the pedals.
function HudLayout.speed(viewport: Vector2, touch: boolean): Rect
	local k = HudLayout.scale(viewport)
	local d = 212 * k
	if touch then
		d = math.clamp(viewport.Y * 0.3, 96, 170)
		return { x = viewport.X / 2 - d / 2, y = viewport.Y - d - 8, w = d, h = d }
	end
	return { x = viewport.X - 30 * k - d, y = viewport.Y - 26 * k - d, w = d, h = d }
end

-- The needle of a round dial: degrees clockwise from straight up. It sweeps 250 degrees with the gap at the bottom.
HudLayout.SWEEP = 250
function HudLayout.needle(fraction: number): number
	return (math.clamp(fraction, 0, 1) - 0.5) * HudLayout.SWEEP
end

-- A world offset (studs, x and z) seen on a map turned so that `look` points up: right and up, in studs.
function HudLayout.turn(dx: number, dz: number, lookX: number, lookZ: number): (number, number)
	return dx * -lookZ + dz * lookX, dx * lookX + dz * lookZ
end

-- The point where a ray from (cx, cy) along (dx, dy) leaves the box (0, 0)-(w, h).
function HudLayout.edge(cx: number, cy: number, dx: number, dy: number, w: number, h: number): (number, number)
	local t = math.huge
	if dx > 1e-6 then
		t = math.min(t, (w - cx) / dx)
	elseif dx < -1e-6 then
		t = math.min(t, -cx / dx)
	end
	if dy > 1e-6 then
		t = math.min(t, (h - cy) / dy)
	elseif dy < -1e-6 then
		t = math.min(t, -cy / dy)
	end
	if t == math.huge then
		return cx, cy
	end
	return cx + dx * t, cy + dy * t
end

return HudLayout
