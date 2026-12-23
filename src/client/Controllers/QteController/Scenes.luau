--!strict
-- One scene per kind of stage: a safe door, a lock cut open, a hacking device, a wire box, a drill and its gauge ...
-- Scenes[kind](scene, stage) -> { draw(run, state, t), mark(entry), spot(entry) }: draw moves it every frame (state is
-- nil until the stage begins; t in seconds of the event), mark plays a hit or a miss, spot is where a word about it
-- pops up. The rules live in Logic/Qte; nothing here decides anything.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Qte = require(ReplicatedStorage.Shared.Logic.Qte)
local Kit = require(script.Parent.SceneKit)

local at = Kit.at
local WHITE, INK, GREY, GOLD, GREEN, RED, CYAN = Kit.WHITE, Kit.INK, Kit.GREY, Kit.GOLD, Kit.GREEN, Kit.RED, Kit.CYAN
local AMBER = Color3.fromRGB(255, 150, 50)

type View = {
	draw: (run: Qte.Run, s: any, t: number) -> (),
	mark: (entry: Qte.Event) -> (),
	spot: (entry: Qte.Event) -> (number, number),
}
local Scenes: { [string]: (s: Kit.Scene, stage: Qte.Stage) -> View } = {}

local function colorOf(entry: Qte.Event): Color3
	return if entry.what == "miss" then RED elseif entry.what == "perfect" then GOLD else GREEN
end

-- When the stage began, or will.
local function startOf(run: Qte.Run): number
	return if run.s then run.at else run.nextAt
end

local function timeLeft(run: Qte.Run, stage: Qte.Stage, t: number): number
	return 1 - math.max(0, t - startOf(run)) / stage.limit
end

-- The clock under a scene that has a time limit.
local function clock(s: Kit.Scene, y: number): (run: Qte.Run, stage: Qte.Stage, t: number) -> ()
	local set = Kit.meter(s, 500, y, 360, 9, WHITE)
	return function(run, stage, t)
		local k = timeLeft(run, stage, t)
		set(k, if k < 0.3 then RED else WHITE)
	end
end

local function loot(s: Kit.Scene, i: number): string
	local list = s.theme.loot or { "cash" }
	return list[(s.pick + i) % #list + 1]
end

-- Cracks in glass: broken lines out of a point.
local function crack(s: Kit.Scene, parent: Instance, x: number, y: number, reach: number, n: number)
	for i = 1, n do
		local a = i / n * math.pi * 2 + math.random() * 0.5
		local px, py = x, y
		for _ = 1, 3 do
			local len = reach * (0.18 + math.random() * 0.26)
			a += (math.random() - 0.5) * 0.9
			local nx, ny = px + math.cos(a) * len, py + math.sin(a) * len
			Kit.box(
				s,
				(px + nx) / 2,
				(py + ny) / 2,
				len + 2,
				1.5 + math.random() * 2,
				WHITE,
				nil,
				{ parent = parent, rot = math.deg(a), clear = 0.15, z = 4 }
			)
			px, py = nx, ny
		end
	end
end

local function pane(s: Kit.Scene, x: number, y: number, w: number, h: number): Frame
	Kit.box(s, x, y, w + 26, h + 26, Color3.fromRGB(58, 64, 74), 14)
	local glass = Kit.box(s, x, y, w, h, Color3.fromRGB(150, 205, 226), 4, { clear = 0.45, z = 2 })
	glass.ClipsDescendants = true
	Kit.shade(glass, Color3.fromRGB(225, 246, 255), Color3.fromRGB(110, 160, 190), 55)
	for i, band in { { 0.24, 60 }, { 0.36, 18 }, { 0.78, 34 } } do
		Kit.box(
			s,
			w * band[1],
			h / 2,
			band[2],
			h * 1.6,
			WHITE,
			nil,
			{ parent = glass, rot = 24, clear = 0.8 + i * 0.02 }
		)
	end
	return glass
end

-- bar: stop the marker in the gold ------------------------------------------------------------------

function Scenes.bar(s, stage)
	Kit.touchArea(s, false)
	local theme = s.theme
	local signal = theme.bar == "signal"
	local left, width, y = 156, 688, 452
	local columns = {}
	local band: Frame
	local marker: Frame
	local prop: ImageLabel? = nil
	local glass: Frame? = nil
	local propY, propSize = 300, 230
	if signal then
		-- The device: a wall of noise with one clean stretch in it.
		Kit.image(s, "hacker", 500, 280, 800, { z = 2 })
		left, width, y = 276, 448, 256
		Kit.words(
			s,
			500,
			142,
			440,
			26,
			(theme.screen or "SIGNAL") .. "  //  LOCK ON",
			18,
			GREEN,
			{ font = Enum.Font.Code, z = 4 }
		)
		band = Kit.box(s, left, y, 60, 190, GOLD, 4, { z = 3, clear = 0.72 })
		local rng = Random.new(s.pick + 7)
		for i = 1, 44 do
			columns[i] = Kit.box(s, left + (i - 0.5) / 44 * width, y, 6, rng:NextInteger(14, 150), GREEN, 2, { z = 4 })
		end
		marker = Kit.box(s, left, y, 4, 206, WHITE, 2, { z = 5 })
		Kit.new("UIStroke", { Color = GREEN, Thickness = 2, Transparency = 0.4 }, marker)
	else
		if theme.pane then
			propY = 190
			propSize = 250
			glass = pane(s, 500, 205, 640, 300)
		else
			Kit.glow(s, 500, 300, 620, Color3.new(), { clear = 0.35, h = 420 })
		end
		Kit.image(s, "slot", 500, y, 860, { z = 2 })
		band = Kit.box(s, left, y, 60, 52, GOLD, 8, { z = 3 })
		Kit.shade(band, Color3.new(1, 1, 1), Color3.fromRGB(196, 150, 60))
		Kit.new("UIStroke", { Color = GOLD, Thickness = 4, Transparency = 0.6 }, band)
		local name = theme.bar or loot(s, 0)
		prop = Kit.image(s, name, left, propY, propSize, { z = 5 })
		marker = Kit.box(s, left, y, 10, 74, WHITE, 5, { z = 4 })
		Kit.new("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.3 }, marker)
	end
	local core = Kit.box(s, 0, 0, 1, 1, WHITE, 5, { parent = band, clear = 0.35 })
	core.Position = UDim2.fromScale(0.5, 0.5)
	local key = Kit.cap(s, stage.key, 500, if signal then 540 else 548, 58)
	local pips = {}
	if stage.marks > 1 then
		for i = 1, stage.marks do
			pips[i] = Kit.box(s, 596 + i * 26, 548, 16, 16, GREY, 8)
		end
	end
	local at0, busy, index = 0, 0, 1
	return {
		draw = function(_run, st, t)
			local i = if st then math.min(st.i, #stage.list) else 1
			local mark = stage.list[i]
			local k = if st then Qte.sweepAt(mark.sweep, t - st.from) else 0
			at0, index = k, i
			local half = mark.good / mark.sweep
			band.Position = at(left + mark.c * width, y)
			band.Size = at(half * 2 * width, band.Size.Y.Offset)
			core.Size = UDim2.fromScale(mark.perfect / mark.good, 1)
			marker.Position = at(left + k * width, y)
			local due = st ~= nil and math.abs(k - mark.c) * mark.sweep <= mark.good
			key.set(if due then GOLD else WHITE)
			key.down(due)
			if prop and t > busy then
				prop.Position = at(left + k * width, propY + math.sin(t * 5) * 5)
				prop.Rotation = math.sin(t * 3) * 4 + (if theme.pane then 18 else 0)
				prop.Size = at(propSize, prop.Size.Y.Offset)
			end
			for n, column in columns do
				local c = (n - 0.5) / #columns
				local inside = math.abs(c - mark.c) <= half
				local near = math.abs(c - k) < 0.035
				column.BackgroundColor3 = if near then WHITE elseif inside then GOLD else GREEN
				column.BackgroundTransparency = if inside or near then 0 else 0.55
				if not inside then
					column.Size = at(6, 24 + 110 * math.abs(math.sin(n * 1.7 + t * (3 + n % 4))))
				else
					column.Size = at(6, 150 - 90 * math.abs(c - mark.c) / half)
				end
			end
			for n, pip in pips do
				pip.BackgroundColor3 = if n < i then GREEN else GREY
			end
		end,
		mark = function(entry)
			local color = colorOf(entry)
			local x = left + at0 * width
			key.set(color)
			key.pop()
			Kit.spark(s, x, y, if entry.what == "miss" then 8 else 22, color, 420)
			if prop then
				busy = entry.t + 0.3
				if theme.pane then
					-- The blow.
					Kit.tween(prop, 0.08, { Rotation = -34, Position = at(x - 10, propY + 26) })
					if glass and entry.what ~= "miss" then
						local gx, gy = x - 180, propY - 40
						crack(s, glass, gx, gy, 300, 11)
						Kit.spark(s, x - 20, propY, 26, CYAN, 560)
						if index >= #stage.list then
							task.delay(0.16, function()
								Kit.tween(
									glass,
									0.35,
									{ BackgroundTransparency = 1, Position = glass.Position + at(0, 60) }
								)
								Kit.spark(s, 500, 200, 40, CYAN, 700)
							end)
						end
					end
				elseif entry.what == "miss" then
					Kit.tween(prop, 0.1, { Rotation = 26 })
				else
					Kit.tween(
						prop,
						0.12,
						{
							Position = at(x, y - 70),
							Rotation = 0,
							Size = at(propSize * 1.12, prop.Size.Y.Offset * 1.12),
						},
						Enum.EasingStyle.Back
					)
				end
			end
		end,
		spot = function()
			return if signal then 500 else left + at0 * width, if signal then 100 else 380
		end,
	}
end

-- pins: a lock cut open ----------------------------------------------------------------------------

function Scenes.pins(s, stage)
	Kit.touchArea(s, false)
	local n = #stage.list
	local gap = 118
	local function xOf(i: number): number
		return 510 + (i - (n + 1) / 2) * gap
	end
	-- Heights in the chamber: 0 is down in the keyway, 1 against the top.
	local function yOf(k: number): number
		return 326 - k * 214
	end
	Kit.image(s, "lock_body", 500, 290, 940)
	Kit.image(s, "tension", 130, 452, 300, { z = 1 })
	local pins = {}
	for i, mark in stage.list do
		local x = xOf(i)
		Kit.image(s, "chamber", x, 222, 80, { z = 2, h = 262 })
		local well = Kit.box(s, x, 222, 56, 236, INK, nil, { z = 3, clear = 1 })
		well.ClipsDescendants = true
		local band =
			Kit.box(s, 28, yOf(mark.c) - 104, 58, 214 * mark.good * 2 / mark.sweep, GOLD, nil, { parent = well, z = 1 })
		local spring = Kit.image(s, "spring", 28, 40, 34, { parent = well, z = 2, h = 60 })
		local high = Kit.image(s, "pin_high", 28, 100, 40, { parent = well, z = 3, h = 48 })
		local low = Kit.image(s, "pin_low", x, 300, 40, { z = 4, h = 92 })
		local lamp = Kit.box(s, x, 72, 18, 18, GREY, 9, { z = 3 })
		Kit.new("UIStroke", { Color = INK, Thickness = 3 }, lamp)
		pins[i] = { x = x, band = band, spring = spring, high = high, low = low, lamp = lamp }
	end
	local shear = Kit.box(s, 510, yOf(stage.list[1].c), n * gap + 40, 3, WHITE, nil, { z = 5, clear = 0.25 })
	Kit.new("UIStroke", { Color = GOLD, Thickness = 2, Transparency = 0.5 }, shear)
	local pick = Kit.image(s, "pick", 700, 400, 640, { z = 6 })
	local key = Kit.cap(s, stage.key, 500, 520, 62)
	local jolt = 0
	return {
		draw = function(_run, st, t)
			local live = if st then st.i else 1
			for i, pin in pins do
				local mark = stage.list[i]
				local k = if i < live
					then mark.c
					elseif i == live and st then Qte.sweepAt(mark.sweep, t - st.from)
					else 0.05
				local y = yOf(k)
				pin.low.Position = at(pin.x, y + 46)
				pin.high.Position = at(28, y - 104 - 24)
				local top = y - 104 - 48
				pin.spring.Size = at(34, math.max(10, top + 6))
				pin.spring.Position = at(28, math.max(5, top / 2))
				pin.spring.Visible = top > 4
				local due = i == live and st ~= nil and math.abs(k - mark.c) * mark.sweep <= mark.good
				pin.band.BackgroundTransparency = if i == live then (if due then 0.1 else 0.45) else 0.9
				pin.lamp.BackgroundColor3 = if i < live then GREEN elseif i == live then GOLD else GREY
				pin.low.ImageColor3 = if i < live then Color3.fromRGB(190, 255, 190) else Color3.new(1, 1, 1)
				if i == live then
					key.set(if due then GOLD else WHITE)
					key.down(due)
					-- The pick's tip sits under the pin; it tips up as it lifts.
					local tilt = 2 + 13 * k + (if t < jolt then math.sin(t * 90) * 3 else 0)
					local c = math.rad(tilt)
					local tipX, tipY = -0.93 * 320, -0.06 * 320
					local px = tipX * math.cos(c) - tipY * math.sin(c)
					local py = tipX * math.sin(c) + tipY * math.cos(c)
					pick.Rotation = tilt
					pick.Position = at(pin.x - px, y + 94 - py)
				end
			end
		end,
		mark = function(entry)
			local pin = pins[entry.index]
			key.set(colorOf(entry))
			key.pop()
			if entry.what == "miss" then
				jolt = entry.t + 0.25
				Kit.spark(s, pin.x, yOf(0.4), 8, RED, 260)
			else
				Kit.spark(s, pin.x, yOf(0.7), 18, GOLD, 360)
				if entry.index >= n then
					Kit.tween(pick, 0.25, { ImageTransparency = 1 })
				end
			end
		end,
		spot = function(entry)
			return pins[entry.index].x, 40
		end,
	}
end

-- rings: press as each one closes; what is inside goes in the bag ------------------------------------

function Scenes.rings(s, stage)
	local target = 150
	local drops = s.theme.drops == true
	local bag: ImageLabel? = nil
	if not drops then
		Kit.glow(s, 500, 560, 520, Color3.new(), { clear = 0.3, h = 260 })
		bag = Kit.image(s, "bag", 500, 540, 250, { z = 7 })
	end
	local views = {}
	for i, ring in stage.list do
		local x, y = ring.x * Kit.W, ring.y * Kit.H - 30
		local holder = Kit.new("CanvasGroup", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = at(x, y),
			Size = at(400, 400),
			BackgroundTransparency = 1,
			GroupTransparency = 1,
			ZIndex = 20 - i,
		}, s.root)
		Kit.glow(s, 200, 200, 280, Color3.new(), { parent = holder, clear = 0.15 })
		local disc = Kit.box(
			s,
			200,
			200,
			target,
			target,
			Color3.fromRGB(34, 38, 48),
			target / 2,
			{ parent = holder, clear = 0.12 }
		)
		Kit.shade(disc, Color3.fromRGB(255, 255, 255), Color3.fromRGB(130, 130, 150))
		local shine = Kit.glow(s, 200, 200, target * 1.5, GOLD, { parent = holder, clear = 0.6, z = 2 })
		local item = Kit.image(s, loot(s, i), 200, 200, target * 0.86, { parent = holder, z = 3 })
		local band = Kit.circle(s, 200, 200, target + 14, GOLD, true, { parent = holder, z = 4 })
		local closing = Kit.circle(s, 200, 200, target * 2.5, WHITE, false, { parent = holder, z = 5 })
		local key = Kit.cap(s, ring.key, 200, 200 + target / 2 + 8, 52, 6, holder)
		if Kit.touching() then
			Kit.button(s, holder, at(200, 200), at(230, 230), ring.key, 9)
		end
		views[i] = {
			x = x,
			y = y,
			holder = holder,
			closing = closing,
			band = band,
			key = key,
			item = item,
			shine = shine,
			done = nil :: number?,
		}
	end
	return {
		draw = function(run, st, t)
			local now = t - startOf(run)
			for i, view in views do
				local ring = stage.list[i]
				if view.done then
					view.holder.GroupTransparency = math.clamp((t - view.done) / 0.24, 0, 1)
					continue
				end
				local live = st ~= nil and st.i == i
				local k = (ring.due - now) / Qte.RING_APPROACH
				view.holder.GroupTransparency = 1
					- math.clamp((now - ring.show + 0.14) / 0.2, 0, 1) * (if live then 1 else 0.55)
				local size = (target + 14) * (1 + 1.45 * math.clamp(k, -0.2, 1))
				view.closing.Size = at(size, size)
				view.closing.ImageColor3 = WHITE:Lerp(GOLD, math.clamp(1 - k * 1.6, 0, 1))
				local due = live and math.abs(now - ring.due) <= stage.good
				view.key.set(if due then GOLD else WHITE)
				view.key.down(due)
				view.shine.ImageTransparency = if due then 0.2 else 0.65
				view.item.Rotation = math.sin(t * 4 + i) * 6
			end
		end,
		mark = function(entry)
			local view = views[entry.index]
			if view == nil then
				return
			end
			local color = colorOf(entry)
			view.done = entry.t
			view.key.set(color)
			view.key.pop()
			view.band.ImageColor3 = color
			view.closing.Visible = false
			if entry.what == "miss" then
				Kit.spark(s, view.x, view.y, 8, RED, 280)
				return
			end
			Kit.spark(s, view.x, view.y, if entry.what == "perfect" then 26 else 16, GOLD, 460)
			-- A copy of the prize leaves the ring.
			local prize = Kit.image(s, view.item.Name, view.x, view.y, target * 0.95, { z = 25 })
			if drops then
				Kit.fly(prize, view.x + math.random(-70, 70), 660, target * 0.8, 0.42, 120)
			else
				Kit.fly(prize, 500, 500, 60, 0.34, 40)
				task.delay(0.34, function()
					if bag and bag.Parent then
						bag.Size = at(286, 215)
						Kit.tween(bag, 0.22, { Size = at(250, 187) }, Enum.EasingStyle.Back)
					end
				end)
			end
			task.delay(0.42, prize.Destroy, prize)
		end,
		spot = function(entry)
			local view = views[entry.index]
			return view.x, view.y - 110
		end,
	}
end

-- mash: something gives way ------------------------------------------------------------------------

function Scenes.mash(s, stage)
	Kit.touchArea(s, false)
	local theme = s.theme
	local move = theme.move or "shake"
	local name = theme.mash or loot(s, 0)
	local x, y = 500, 235
	Kit.glow(s, x, y, 640, Color3.new(), { clear = 0.2 })
	local shine = Kit.glow(s, x, y, 420, GOLD, { clear = 0.75 })
	local ring = Kit.arc(s, x, y, 208, 60, 0, 360, 20, 7, GREY, { z = 2 })
	local wide = if name == "register" then 380 else 300
	local prop = Kit.image(s, name, x, y, wide, { z = 3 })
	local tall = prop.Size.Y.Offset
	local tool: ImageLabel? = nil
	if theme.tool then
		tool = Kit.image(s, theme.tool, x + 120, y + 40, 210, { z = 4 })
	end
	local key = Kit.cap(s, stage.key, 500, 515, 78)
	local tick = clock(s, 588)
	local seen, kick = 0, 0
	return {
		draw = function(run, st, t)
			local n = if st then st.n else 0
			local k = n / stage.count
			if n ~= seen then
				seen = n
				kick = 1
				key.pop()
				Kit.spark(
					s,
					x + math.random(-90, 90),
					y + math.random(-60, 90),
					7,
					if move == "push" then AMBER else GOLD,
					340
				)
			end
			kick *= 0.82
			for i, tickMark in ring do
				local on = (i - 1) / #ring < k
				tickMark.BackgroundColor3 = if on then GOLD else GREY
				tickMark.BackgroundTransparency = if on then 0 else 0.6
			end
			shine.ImageTransparency = 0.85 - 0.5 * k - kick * 0.2
			local shake = kick * 9 + k * 2
			local dx, dy = (math.random() - 0.5) * shake, (math.random() - 0.5) * shake
			if move == "pull" then
				prop.Position = at(x + dx, y + dy - k * 70 - kick * 12)
			elseif move == "push" then
				local z = 1 - kick * 0.1
				prop.Size = at(wide * z, tall * z)
				prop.Position = at(x + dx, y + dy)
			elseif move == "pry" then
				prop.Rotation = -34 * k - kick * 10
				prop.Position = at(x + dx, y + dy)
			else
				prop.Rotation = (math.random() - 0.5) * kick * 8 + k * 4
				prop.Position = at(x + dx, y + dy)
			end
			if tool then
				tool.Rotation = 14 - kick * 34 - k * 12
				tool.Position = at(x + 128 - kick * 18, y + 46 - kick * 8)
			end
			local beat = math.floor(t * 9) % 2 == 0
			key.set(if beat then GOLD else WHITE)
			key.down(run.held[stage.key] == true or beat)
			tick(run, stage, t)
		end,
		mark = function(entry)
			key.set(colorOf(entry))
			if entry.what ~= "miss" then
				Kit.spark(s, x, y, 40, GOLD, 640)
				if tool then
					Kit.tween(tool, 0.25, { ImageTransparency = 1, Position = at(x + 260, y - 60) })
				end
				Kit.tween(prop, 0.2, { Size = at(wide * 1.12, tall * 1.12) }, Enum.EasingStyle.Back)
			end
		end,
		spot = function()
			return 500, 110
		end,
	}
end

-- combo: a code on the hacking device ---------------------------------------------------------------

function Scenes.combo(s, stage)
	local n = #stage.keys
	Kit.image(s, "hacker", 500, 290, 900, { z = 1 })
	-- The screen is 556 x 324 around (500, 256).
	local screen = Kit.box(s, 500, 256, 556, 322, Color3.fromRGB(4, 20, 14), 6, { z = 2, clear = 0.2 })
	screen.ClipsDescendants = true
	Kit.shade(screen, Color3.fromRGB(190, 255, 220), Color3.fromRGB(80, 160, 130))
	local dim = Color3.fromRGB(64, 190, 120)
	local title = Kit.words(
		s,
		278,
		24,
		520,
		24,
		"> " .. (s.theme.screen or "ACCESS CONTROL") .. " : BYPASS",
		20,
		GREEN,
		{ parent = screen, font = Enum.Font.Code, align = Enum.TextXAlignment.Left }
	)
	local lines = {}
	for i = 1, 3 do
		lines[i] = Kit.words(
			s,
			278,
			40 + i * 19,
			520,
			18,
			"",
			15,
			dim,
			{ parent = screen, font = Enum.Font.Code, align = Enum.TextXAlignment.Left, clear = 0.35 }
		)
	end
	local cells = {}
	local gap = math.min(78, 520 / n)
	for i, key in stage.keys do
		local x = 278 + (i - (n + 1) / 2) * gap
		local cell = Kit.box(s, x, 178, gap - 10, 82, Color3.fromRGB(10, 44, 30), 8, { parent = screen, z = 2 })
		local edge = Kit.new("UIStroke", { Color = dim, Thickness = 2 }, cell)
		local arrow =
			Kit.words(s, 0, 0, gap, 44, Kit.arrows[key], 40, dim, { parent = cell, font = Enum.Font.GothamBold })
		arrow.Position = UDim2.new(0.5, 0, 0.5, -14)
		local letter = Kit.words(
			s,
			0,
			0,
			gap,
			24,
			if Kit.touching() then "" else key,
			22,
			dim,
			{ parent = cell, font = Enum.Font.Code }
		)
		letter.Position = UDim2.new(0.5, 0, 0.5, 24)
		cells[i] = { x = 222 + x, cell = cell, edge = edge, arrow = arrow, letter = letter }
	end
	local percent = Kit.words(s, 278, 252, 520, 22, "", 18, GREEN, { parent = screen, font = Enum.Font.Code })
	local fill = Kit.box(s, 278, 284, 500, 14, GREEN, nil, { parent = screen })
	Kit.box(s, 278, 284, 508, 22, GREEN, nil, { parent = screen, clear = 0.85 })
	local scan = Kit.box(s, 278, 0, 560, 26, WHITE, nil, { parent = screen, clear = 0.93, z = 8 })
	local tick = clock(s, 588)
	if Kit.touching() then
		for key, way in { W = { 0, -1 }, A = { -1, 0 }, S = { 0, 1 }, D = { 1, 0 } } do
			local x, y = 890 + way[1] * 84, 430 + way[2] * 84
			Kit.cap(s, key, x, y, 72)
			Kit.button(s, s.root, at(x, y), at(84, 84), key, 12)
		end
	end
	local wrong, nextLine, open = 0, 0, false
	return {
		draw = function(run, st, t)
			local live = if open then n + 1 elseif st then st.i else 1
			for i, c in cells do
				local color = if i < live then GREEN elseif i > live then dim elseif t < wrong then RED else GOLD
				c.edge.Color, c.arrow.TextColor3, c.letter.TextColor3 = color, color, color
				c.edge.Thickness = if i == live then 4 else 2
				c.cell.BackgroundColor3 = if i < live
					then Color3.fromRGB(22, 96, 56)
					elseif i == live then Color3.fromRGB(56, 46, 14)
					else Color3.fromRGB(10, 44, 30)
				local up = if i == live then math.sin(t * 10) * 3 else 0
				c.cell.Position = at(c.x - 222, 178 + up)
			end
			fill.Size = at(math.max(2, 500 * (live - 1) / n), 14)
			fill.Position = at(28 + fill.Size.X.Offset / 2, 284)
			percent.Text = if open
				then "ACCESS GRANTED"
				elseif t < wrong then "KEY REJECTED"
				else `CODE {live - 1} OF {n}`
			percent.TextColor3 = if t < wrong then RED else GREEN
			title.TextColor3 = percent.TextColor3
			scan.Position = at(278, (t * 130) % 350 - 14)
			if t > nextLine then
				nextLine = t + 0.09
				for i = 1, 2 do
					lines[i].Text = lines[i + 1].Text
				end
				lines[3].Text = string.format(
					"%04X  %08X %08X  %s",
					math.random(0, 65535),
					math.random(0, 2 ^ 31),
					math.random(0, 2 ^ 31),
					if math.random() < 0.3 then "OK" else ".."
				)
			end
			tick(run, stage, t)
		end,
		mark = function(entry)
			local c = cells[math.min(entry.index, n)]
			if entry.what == "miss" then
				wrong = entry.t + 0.28
				Kit.spark(s, c.x, 256, 8, RED, 260)
			else
				open = true
				Kit.spark(s, 500, 256, 36, GREEN, 560)
			end
		end,
		spot = function()
			return 500, 74
		end,
	}
end

-- wires: a junction box ------------------------------------------------------------------------------

local WIRES = {
	Color3.fromRGB(222, 58, 50),
	Color3.fromRGB(58, 136, 236),
	Color3.fromRGB(244, 200, 58),
	Color3.fromRGB(72, 196, 98),
}

function Scenes.wires(s, stage)
	local n = #stage.order
	Kit.image(s, "wirebox", 500, 300, 860)
	local PARTS = 18
	local x0, x1 = 268, 732
	local wires = {}
	local rng = Random.new(s.pick + n)
	for i = 1, n do
		local y = 300 - (0.42 - (i - 1) * 0.28) * 426
		local sag, turn = rng:NextNumber(14, 34), rng:NextNumber(-9, 9)
		local parts, glows = {}, {}
		for k = 1, PARTS do
			glows[k] = Kit.box(s, 0, 0, 10, 34, WHITE, 10, { z = 2, clear = 1 })
			parts[k] = Kit.box(s, 0, 0, 10, 20, WIRES[i], 6, { z = 3 })
			Kit.new("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(170, 170, 170)),
					ColorSequenceKeypoint.new(0.3, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 90, 90)),
				}),
			}, parts[k])
		end
		local key = Kit.cap(s, tostring(i), 88, y, 46, 7)
		Kit.button(s, s.root, at(480, y), at(900, 110), tostring(i), 10)
		wires[i] = { y = y, sag = sag, turn = turn, parts = parts, glows = glows, key = key, cut = nil :: number? }
	end
	-- Lays a wire out; `drop` is how far its two halves have fallen since it was cut.
	local function lay(w: any, t: number)
		local drop = if w.cut then math.min(1, (t - w.cut) / 0.35) else 0
		drop = 1 - (1 - drop) ^ 2
		local function point(u: number): (number, number)
			local x = x0 + (x1 - x0) * u
			local y = w.y + math.sin(u * math.pi) * w.sag + math.sin(u * math.pi * 2) * w.turn
			if w.cut then
				local side = if u < 0.5 then u / 0.5 else (1 - u) / 0.5
				y += side * side * 62 * drop
				x += (if u < 0.5 then -1 else 1) * side * (10 + 44 * drop)
			end
			return x, y
		end
		for k = 1, PARTS do
			local ax, ay = point((k - 1) / PARTS)
			local bx, by = point(k / PARTS)
			if w.cut and k == PARTS / 2 then
				bx, by = point(k / PARTS - 0.001)
			end
			local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			local rot = math.deg(math.atan2(by - ay, bx - ax))
			local mid = at((ax + bx) / 2, (ay + by) / 2)
			w.parts[k].Position, w.parts[k].Size, w.parts[k].Rotation = mid, at(len + 7, 20), rot
			w.glows[k].Position, w.glows[k].Size, w.glows[k].Rotation = mid, at(len + 10, 36), rot
		end
	end
	local pliers = Kit.image(s, "pliers", 500, 640, 230, { z = 8, rot = 0 })
	local note = Kit.words(s, 500, 40, 500, 30, "WATCH", 26, WHITE, { z = 6 })
	local tick = clock(s, 588)
	local wrong, busy, last = 0, 0, 0
	return {
		draw = function(run, st, t)
			local now = t - startOf(run)
			local shown = if now >= 0 and now < stage.show then stage.order[now // stage.flash + 1] else 0
			local lit = shown ~= 0 and (now % stage.flash) < stage.flash * 0.8
			local live = if st then st.i else 1
			local watch = now < stage.show
			note.Text = if watch then "WATCH" elseif t < wrong then "WRONG WIRE" else "CUT"
			note.TextColor3 = if watch then WHITE elseif t < wrong then RED else GOLD
			for i, w in wires do
				local on = lit and i == shown
				for k = 1, live - 1 do
					if stage.order[k] == i and w.cut == nil then
						w.cut = t
						last = i
						busy = t + 0.2
						Kit.spark(s, 500, w.y + w.sag, 20, GOLD, 460)
						Kit.tween(pliers, 0.09, { Position = at(500, w.y + w.sag + 96), Rotation = -4 })
					end
				end
				lay(w, t)
				for k = 1, PARTS do
					w.glows[k].BackgroundTransparency = if on then 0.35 else 1
					w.parts[k].BackgroundColor3 = if watch and not on
						then WIRES[i]:Lerp(INK, 0.45)
						elseif on then WIRES[i]:Lerp(WHITE, 0.35)
						else WIRES[i]
				end
				w.key.set(
					if w.cut then GREEN elseif on then GOLD elseif t < wrong then RED elseif watch then GREY else WHITE
				)
				w.key.down(w.cut ~= nil or on)
			end
			if t > busy then
				local goal = if watch then at(760, 610) else at(620, 560 + math.sin(t * 4) * 6)
				pliers.Position = pliers.Position:Lerp(goal, 0.16)
				pliers.Rotation += (14 - pliers.Rotation) * 0.16
			end
			tick(run, stage, t)
		end,
		mark = function(entry)
			if entry.what == "miss" then
				wrong = entry.t + 0.3
				Kit.spark(s, 500, 300, 26, CYAN, 560)
			else
				-- The last one: the stage is over before the next frame could cut it.
				local w = wires[stage.order[n]]
				if w.cut == nil then
					w.cut = entry.t
					Kit.spark(s, 500, w.y + w.sag, 26, GOLD, 520)
					Kit.tween(pliers, 0.09, { Position = at(500, w.y + w.sag + 96), Rotation = -4 })
					busy = entry.t + 1
				end
			end
		end,
		spot = function()
			return 500, if last > 0 then wires[last].y - 40 else 120
		end,
	}
end

-- dial: the safe door --------------------------------------------------------------------------------

function Scenes.dial(s, stage)
	Kit.touchArea(s, true)
	local cx, cy = 500, 292
	Kit.image(s, "safe_plate", cx, cy, 590)
	-- Everything on the face turns with it.
	local face = Kit.box(s, cx, cy, 420, 420, INK, nil, { z = 3, clear = 1 })
	local dial = Kit.image(s, "safe_dial", 210, 210, 408, { parent = face })
	local goal = Kit.box(s, 210, 210, 420, 420, INK, nil, { parent = face, z = 3, clear = 1 })
	local shine = Kit.glow(s, 210, 14, 90, GOLD, { parent = goal, clear = 0.35 })
	local gem = Kit.box(s, 210, 14, 22, 22, GOLD, 4, { parent = goal, z = 2, rot = 45 })
	Kit.new("UIStroke", { Color = INK, Thickness = 3 }, gem)
	local hub = Kit.box(s, cx, cy, 104, 104, INK, 52, { z = 5, clear = 0.08 })
	local hubRing = Kit.new("UIStroke", { Color = GREY, Thickness = 4 }, hub)
	local number = Kit.words(s, 52, 52, 104, 60, "", 44, WHITE, { parent = hub })
	local left = Kit.cap(s, "A", 132, cy, 70)
	local right = Kit.cap(s, "D", 868, cy, 70)
	local ways = {
		Kit.words(s, 132, cy - 74, 120, 50, "\u{2190}", 52, WHITE, { font = Enum.Font.GothamBold }),
		Kit.words(s, 868, cy - 74, 120, 50, "\u{2192}", 52, WHITE, { font = Enum.Font.GothamBold }),
	}
	local lamps = {}
	for i = 1, #stage.list do
		lamps[i] = Kit.box(s, 868, cy + 74 + i * 30, 20, 20, GREY, 10)
		Kit.new("UIStroke", { Color = INK, Thickness = 3 }, lamps[i])
	end
	local handle = Kit.image(s, "safe_handle", cx, cy, 380, { z = 6, clear = 1 })
	local tick = clock(s, 594)
	local before, over = 0, false
	return {
		draw = function(run, st, t)
			local index = if st then math.min(st.i, #stage.list) else 1
			local target = stage.list[index]
			local pos = if st then st.pos else before
			face.Rotation = pos * 3.6
			goal.Rotation = -target.at * 3.6
			number.Text = tostring(target.at % 100)
			local near = math.abs(pos - target.at) <= stage.tol
			number.TextColor3 = if near then GOLD else WHITE
			hubRing.Color = if near then GOLD else GREY
			gem.BackgroundColor3 = if near then GREEN else GOLD
			shine.ImageColor3 = gem.BackgroundColor3
			shine.ImageTransparency = if near then 0 else 0.35 + 0.2 * math.sin(t * 8)
			-- A click for every number that goes by.
			if math.floor(pos) ~= math.floor(before) then
				dial.Position = at(210 + (math.random() - 0.5) * 1.5, 210)
			end
			before = pos
			local way = if st and st.over then (if pos > target.at then -1 else 1) else target.dir
			left.set(if run.held.A then GREEN elseif way < 0 then GOLD else GREY)
			right.set(if run.held.D then GREEN elseif way > 0 then GOLD else GREY)
			left.down(run.held.A == true)
			right.down(run.held.D == true)
			ways[1].TextTransparency = if way < 0 then 0 else 0.8
			ways[2].TextTransparency = if way > 0 then 0 else 0.8
			for i, lamp in lamps do
				lamp.BackgroundColor3 = if over or i < index then GREEN elseif i == index then GOLD else GREY
			end
			tick(run, stage, t)
		end,
		mark = function(entry)
			hubRing.Color = colorOf(entry)
			Kit.spark(s, cx, cy - 200, if entry.what == "miss" then 8 else 18, colorOf(entry), 340)
			if entry.what ~= "miss" and entry.index >= #stage.list then
				-- The bolts let go.
				over = true
				hub.Visible = false
				handle.Rotation = -40
				Kit.tween(handle, 0.12, { ImageTransparency = 0 })
				Kit.tween(handle, 0.6, { Rotation = 200 }, Enum.EasingStyle.Cubic)
			end
		end,
		spot = function()
			return cx, cy - 130
		end,
	}
end

-- heat: a drill (or a torch) and its gauge ---------------------------------------------------------------

function Scenes.heat(s, stage)
	Kit.touchArea(s, false)
	local torch = s.theme.heat == "torch"
	-- The steel it goes through.
	local plate = Kit.box(s, 868, 250, 190, 400, Color3.fromRGB(96, 104, 116), 10, { z = 4 })
	Kit.shade(plate, Color3.new(1, 1, 1), Color3.fromRGB(110, 114, 124), 20)
	Kit.new("UIStroke", { Color = INK, Thickness = 4 }, plate)
	Kit.box(s, 60, 200, 6, 392, Color3.fromRGB(64, 70, 80), nil, { parent = plate })
	Kit.box(s, 128, 200, 6, 392, Color3.fromRGB(64, 70, 80), nil, { parent = plate })
	for _, y in { 24, 376 } do
		for _, x in { 30, 94, 160 } do
			local bolt = Kit.box(s, x, y, 18, 18, Color3.fromRGB(176, 182, 190), 9, { parent = plate })
			Kit.shade(bolt, Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 130))
		end
	end
	local hole = Kit.box(s, 0, 200, 10, 26, AMBER, 6, { parent = plate, z = 3 })
	local heat = Kit.glow(s, 776, 250, 260, AMBER, { z = 5, clear = 1 })
	local tool = Kit.image(
		s,
		if torch then "torch" else "drill",
		560,
		300,
		if torch then 440 else 420,
		{ z = if torch then 6 else 3 }
	)
	local flame = Kit.glow(s, 776, 250, 90, CYAN, { z = 7, clear = 1 })
	-- The gauge.
	local gx, gy = 200, 236
	Kit.image(s, "gauge", gx, gy, 340)
	local arc = Kit.arc(s, gx, gy, 134, 60, -120, 120, 14, 6, GREY, { z = 2 })
	for i, f in arc do
		local k = (i - 1) / (#arc - 1)
		f.BackgroundColor3 = if k >= stage.red
			then RED
			elseif k >= stage.low then GREEN
			else Color3.fromRGB(170, 176, 186)
	end
	local needle = Kit.image(s, "needle", gx, gy, 38, { z = 3, h = 254 })
	local lamp = Kit.box(s, gx, gy + 92, 22, 22, GREY, 11, { z = 3 })
	Kit.new("UIStroke", { Color = INK, Thickness = 3 }, lamp)
	local key = Kit.cap(s, stage.key, gx, 480, 76)
	local progress = Kit.meter(s, 640, 492, 560, 26, GOLD)
	local depth = Kit.words(s, 640, 528, 560, 24, "", 18, WHITE, { font = Enum.Font.GothamBold })
	local tick = clock(s, 588)
	local nextSpark = 0
	return {
		draw = function(run, st, t)
			local temp = if st then st.temp else 0
			local stuck = st ~= nil and t < st.jam
			local held = run.held[stage.key] == true and not stuck
			local done = if st then st.progress / stage.need else 0
			needle.Rotation = -120 + 240 * temp + (if held then (math.random() - 0.5) * 3 else 0)
			lamp.BackgroundColor3 = if stuck or temp > stage.top then RED elseif temp >= stage.low then GREEN else GREY
			progress(done, if stuck then RED else GOLD)
			depth.Text = if stuck
				then (if torch then "TOO HOT" else "BIT JAMMED")
				else `{math.floor(done * 100)}% THROUGH`
			depth.TextColor3 = if stuck then RED else WHITE
			tick(run, stage, t)
			key.set(if stuck then RED elseif temp > stage.top then WHITE else GOLD)
			key.down(held)
			-- The tool works its way in.
			local shake = if held then 4 else 0
			local tip = 772 + done * 120
			local dx, dy = (math.random() - 0.5) * shake, (math.random() - 0.5) * shake
			if torch then
				tool.Position = at(tip - 176 + dx * 0.4, 196 + dy * 0.4)
				flame.Position = at(tip + 4, 268)
				flame.ImageTransparency = if held then 0.1 + math.random() * 0.2 else 0.75
			else
				tool.Position = at(tip - 177 + dx, 276 + dy)
			end
			local hy = if torch then 268 else 250
			hole.Position = at(done * 60, hy - 50)
			hole.Size = at(8 + done * 120, if torch then 14 else 26)
			hole.BackgroundTransparency = 1 - math.max(0.1, temp)
			hole.BackgroundColor3 = AMBER:Lerp(Color3.fromRGB(255, 240, 190), temp * temp)
			heat.Position = at(778, hy)
			heat.ImageTransparency = 1 - temp * 0.85
			heat.ImageColor3 = if temp > stage.red - 0.04 then RED else AMBER
			if held and temp > 0.25 and t > nextSpark then
				nextSpark = t + 0.05
				Kit.spark(s, 774, hy, if temp >= stage.low then 3 else 1, AMBER, 420)
			end
		end,
		mark = function(entry)
			key.pop()
			Kit.spark(s, 780, 255, 34, if entry.what == "miss" then RED else GOLD, 620)
		end,
		spot = function()
			return 560, 90
		end,
	}
end

-- steady: a glass cutter on its circle, or a grinder along the bars -------------------------------------------

function Scenes.steady(s, stage)
	Kit.touchArea(s, true)
	local span = stage.zone * 1.7 -- half the track, in the marker's units
	local grate = s.theme.steady == "grate"
	local cx, cy, r = 500, 214, 132
	local place: (k: number, x: number, out: boolean, t: number) -> ()
	if grate then
		Kit.image(s, "grate", cx, cy, 620)
		local tool = Kit.image(s, "grinder", cx, cy, 300, { z = 5 })
		local hot = Kit.glow(s, cx, cy, 150, AMBER, { z = 4, clear = 0.4 })
		local cuts = {}
		for i = 1, 7 do
			local x = cx + (-0.72 + (i - 1) * 0.24) * 304
			cuts[i] = Kit.box(s, x, cy, 34, 12, INK, 2, { z = 3, clear = 1 })
		end
		local nextSpark = 0
		place = function(k, x, out, t)
			local on = k * 7
			local bar = math.min(7, math.floor(on) + 1)
			for i, c in cuts do
				c.BackgroundTransparency = if i <= on then 0 else 1
			end
			local px = cx + (-0.72 + (bar - 1) * 0.24) * 304
			local py = cy + math.clamp(x / span, -1, 1) * 34
			tool.Position = at(px - 63 + (math.random() - 0.5) * 3, py - 33 + (math.random() - 0.5) * 3)
			hot.Position = at(px, py)
			hot.ImageColor3 = if out then RED else AMBER
			if t > nextSpark then
				nextSpark = t + 0.045
				Kit.spark(s, px, py, 2, if out then RED else AMBER, 460, 6)
			end
		end
	else
		local glass = pane(s, cx, cy, 660, 370)
		Kit.image(s, "suction", cx, cy, 170, { z = 3 })
		local line = Kit.arc(s, cx, cy, r, 84, 0, 360, 9, 7, WHITE, { z = 3, clear = 0.75 })
		local tool = Kit.image(s, "cutter", cx, cy, 190, { z = 6 })
		local spot = Kit.glow(s, cx, cy, 70, CYAN, { z = 5, clear = 0.2 })
		local scratch = 0
		place = function(k, x, out, t)
			for i, f in line do
				local on = (i - 1) / #line < k
				f.BackgroundTransparency = if on then 0 else 0.75
				f.BackgroundColor3 = if on then CYAN else WHITE
			end
			local a = k * math.pi * 2
			local rr = r + math.clamp(x / span, -1, 1) * 30
			local px, py = cx + math.sin(a) * rr, cy - math.cos(a) * rr
			tool.Position = at(px, py - 72)
			spot.Position = at(px, py)
			spot.ImageColor3 = if out then RED else CYAN
			if out and t > scratch then
				scratch = t + 0.6
				crack(s, glass, px - (cx - 330), py - (cy - 185), 60, 3)
			elseif math.random() < 0.3 then
				Kit.spark(s, px, py, 1, WHITE, 140, 6)
			end
		end
	end
	local y = 462
	Kit.image(s, "slot", 500, y, 640, { z = 1 })
	local zone = Kit.box(s, 500, y, 512 * stage.zone / span, 40, GREEN, 8, { z = 2, clear = 0.35 })
	local marker = Kit.box(s, 500, y, 36, 36, WHITE, 18, { z = 3 })
	Kit.new("UIStroke", { Color = INK, Thickness = 3 }, marker)
	local left = Kit.cap(s, "A", 128, y, 66)
	local right = Kit.cap(s, "D", 872, y, 66)
	local progress = Kit.meter(s, 500, 526, 512, 20, CYAN)
	local tick = clock(s, 556)
	return {
		draw = function(run, st, t)
			local x = if st then st.x else 0
			local out = st ~= nil and t < st.slip
			local k = if st then st.progress / stage.need else 0
			marker.Position = at(500 + math.clamp(x / span, -1, 1) * 256, y)
			local near = math.abs(x) > stage.zone * 0.65
			marker.BackgroundColor3 = if out then RED elseif near then GOLD else WHITE
			zone.BackgroundColor3 = if out then RED elseif near then GOLD else GREEN
			left.set(if run.held.A then GREEN elseif x > stage.zone * 0.35 then GOLD else WHITE)
			right.set(if run.held.D then GREEN elseif x < -stage.zone * 0.35 then GOLD else WHITE)
			left.down(run.held.A == true)
			right.down(run.held.D == true)
			progress(k)
			place(k, x, out, t)
			tick(run, stage, t)
		end,
		mark = function(entry)
			marker.BackgroundColor3 = colorOf(entry)
			if entry.what ~= "miss" then
				Kit.spark(s, cx, cy, 44, if grate then GOLD else CYAN, 620)
			end
		end,
		spot = function()
			return 500, 60
		end,
	}
end

return Scenes
