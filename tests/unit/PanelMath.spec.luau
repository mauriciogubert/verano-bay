--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame

local function close(a: number, b: number, what: string, eps: number?)
	if math.abs(a - b) > (eps or 1e-3) then
		error(`{what}: {a} is not {b}`, 2)
	end
end

local function makeTests(): { [string]: () -> () }
	local P = loadShared("Logic/PanelMath")

	return {
		["scale is 1 to 1 near 720p and larger relative to a phone"] = function()
			close(P.scale(720, 560), 720 * 0.78 / 560, "720p")
			close(P.scale(360, 560), 360 * 0.96 / 560, "phone")
			close(P.scale(1080, 560), 1080 * 0.78 / 560, "1080p")
			close(P.scale(720, 560, 660, 330), 0.5, "width limit")
		end,
		["text never falls under 11 screen pixels"] = function()
			expect.eq(P.text(14, 1), 14)
			assert(P.text(14, 0.6) * 0.6 >= 11, "small screen")
		end,
		["pointer ray and canvas agree both ways on a tilted panel"] = function()
			local cam = CFrame.new(10, 20, 30) * CFrame.Angles(0.2, 1.1, 0)
			local plane = cam * CFrame.new(2, -1, -8) * CFrame.Angles(math.rad(9), math.rad(-14), 0)
			local size, canvas = Vector3.new(6, 5, 0.05), Vector2.new(660, 556)
			for _, p in { { 0, 0 }, { 330, 278 }, { 659, 1 }, { 40, 500 }, { -50, 600 } } do
				local world = P.toWorld(plane, size, canvas, p[1], p[2])
				local hit = P.toCanvas(plane, size, canvas, cam.Position, (world - cam.Position).Unit)
				assert(hit, "hit")
				close(hit.X, p[1], "x", 0.02)
				close(hit.Y, p[2], "y", 0.02)
			end
		end,
		["pixels to rays and back"] = function()
			local cam = CFrame.new(1, 2, 3) * CFrame.Angles(-0.3, 2, 0)
			local viewport = Vector2.new(1280, 720)
			for _, at in { Vector2.new(640, 360), Vector2.new(0, 0), Vector2.new(1200, 640) } do
				local ray = P.viewRay(cam, 70, viewport, at)
				local back = P.toViewport(cam, 70, viewport, cam.Position + ray * 5)
				close(back.X, at.X, "x", 0.05)
				close(back.Y, at.Y, "y", 0.05)
			end
			local top = P.viewRay(CFrame.new(), 60, viewport, Vector2.new(640, 0))
			close(math.deg(math.asin(top.Y)), 30, "half the field of view up", 0.01)
		end,
		["canvas right and down are screen right and down"] = function()
			local plane, size, canvas = CFrame.new(0, 0, -8), Vector3.new(4, 4, 0), Vector2.new(100, 100)
			local right = P.toCanvas(plane, size, canvas, Vector3.zero, Vector3.new(0.1, 0, -1))
			local down = P.toCanvas(plane, size, canvas, Vector3.zero, Vector3.new(0, -0.1, -1))
			assert(right.X > 50 and math.abs(right.Y - 50) < 0.01, "right")
			assert(down.Y > 50 and math.abs(down.X - 50) < 0.01, "down")
			expect.eq(P.toCanvas(plane, size, canvas, Vector3.zero, Vector3.new(0, 0, 1)), nil, "behind")
			expect.eq(P.toCanvas(plane, size, canvas, Vector3.zero, Vector3.new(1, 0, 0)), nil, "parallel")
		end,
		["tilt leans the panel's face toward the pointer, at most the limit"] = function()
			local pitch, yaw = P.tilt(1, 0, 16)
			local face = CFrame.Angles(pitch, yaw, 0):VectorToWorldSpace(Vector3.zAxis)
			assert(face.X > 0.2 and math.abs(face.Y) < 1e-4, "right")
			pitch, yaw = P.tilt(0, 1, 16)
			face = CFrame.Angles(pitch, yaw, 0):VectorToWorldSpace(Vector3.zAxis)
			assert(face.Y < -0.2 and math.abs(face.X) < 1e-4, "down")
			pitch, yaw = P.tilt(3, 3, 16)
			close(math.sqrt(pitch * pitch + yaw * yaw), math.rad(16), "limit")
		end,
		["segments go clockwise from the top, 45 degrees each"] = function()
			expect.eq(P.segment(0, -10, 2), 1, "up")
			expect.eq(P.segment(10, 0, 2), 3, "right")
			expect.eq(P.segment(0, 10, 2), 5, "down")
			expect.eq(P.segment(-10, 0, 2), 7, "left")
			expect.eq(P.segment(-3, -10, 2), 1, "just left of the top")
			expect.eq(P.segment(1, 1, 2), nil, "dead zone")
			for i = 1, 8 do
				local x, y = P.segmentDir(i)
				expect.eq(P.segment(x, y, 0), i, `segment {i}`)
			end
		end,
		["segments pop in one after another with overshoot and close under 0.2 s"] = function()
			expect.eq(P.popIn(1, 0), 0, "start")
			assert(P.popIn(1, 0.06) > P.popIn(2, 0.06), "order")
			local peak = 0
			for t = 0, 0.6, 0.005 do
				peak = math.max(peak, P.popIn(4, t))
			end
			assert(peak > 1.02 and peak < 1.2, "overshoot")
			close(P.popIn(8, P.openSeconds()), 1, "open")
			assert(P.closeSeconds() < 0.2, "closing time")
			close(P.popOut(8, P.closeSeconds()), 0, "closed")
			expect.eq(P.popOut(1, 0), 1, "closing starts full")
		end,
		["inventory layout: 41 slots and the character, inside, no overlaps"] = function()
			local l = P.inventory()
			local rects: { { any } } = { { "avatar", l.avatar } }
			local slots = 0
			for key, r in l.slots do
				slots += 1
				table.insert(rects, { key, r })
			end
			expect.eq(slots, 41, "slots")
			table.insert(rects, { "close", l.close })
			for i, a in rects do
				local r = a[2]
				assert(
					r.x >= 4 and r.y >= 4 and r.x + r.w <= l.width - 4 and r.y + r.h <= l.height - 4,
					`{a[1]} leaves the panel`
				)
				for j = i + 1, #rects do
					assert(not P.overlap(r, rects[j][2]), `{a[1]} overlaps {rects[j][1]}`)
				end
			end
		end,
		["the inventory is drawn in whole pixels and fits"] = function()
			for viewport, k in
				{
					[Vector2.new(1920, 1080)] = 5,
					[Vector2.new(1280, 720)] = 3,
					[Vector2.new(844, 390)] = 2,
					[Vector2.new(800, 360)] = 2,
				}
			do
				expect.eq(P.pixel(viewport), k, tostring(viewport))
				assert(166 * k <= viewport.Y, "too tall")
			end
		end,
		["points find their slot"] = function()
			local l = P.inventory()
			for key, r in l.slots do
				expect.eq(P.at(l.slots, r.x + r.w / 2, r.y + r.h / 2), key)
			end
			expect.eq(P.at(l.slots, -5, -5), nil, "outside")
		end,
		["the pad walks the grid and reaches every region"] = function()
			local s = P.inventory().slots
			expect.eq(P.neighbor(s, "b1", 1, 0), "b2", "right")
			expect.eq(P.neighbor(s, "b1", 0, 1), "b10", "down")
			expect.eq(P.neighbor(s, "b1", 0, -1), "feet", "to the worn column")
			expect.eq(P.neighbor(s, "b19", 0, 1), "w1", "to the wheel row")
			expect.eq(P.neighbor(s, "w1", 0, 1), "w1", "edge")
		end,
		["tooltips stay on the canvas"] = function()
			for _, p in { { 0, 0 }, { 650, 540 }, { 330, 5 }, { 655, 10 } } do
				local x, y = P.tooltip(p[1], p[2], 220, 90, 660, 556)
				assert(x >= 0 and y >= 0 and x + 220 <= 660 and y + 90 <= 556, "inside")
			end
		end,
	}
end

return makeTests()
