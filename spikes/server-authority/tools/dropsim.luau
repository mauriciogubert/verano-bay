-- 1-D quarter-car drop test: impulses applied at 60 Hz (BindToSimulation rate), physics integrated at 240 Hz.
local MASS = 16 * 5 * 7.5 * 0.7 -- 420
local CORNER = MASS / 4
local G = 196.2
local REST, RADIUS = 2.5, 1.5
local function run(k, c)
	-- y = height of the wheel mount above ground; ray length = REST + RADIUS
	local y, v = (REST + RADIUS) + 3, 0
	local t, dt = 0, 1 / 240
	local force = 0
	local lastVSign, bounces, settledAt = 0, 0, nil
	local yEq = (REST + RADIUS) - (CORNER * G) / k
	local peakSinceTurn = 0
	for step = 1, 240 * 3 do
		if step % 4 == 1 then
			local x = (REST + RADIUS) - y
			if x > 0 then
				force = math.max(0, k * x + c * -v)
			else
				force = 0
			end
		end
		v += (force / CORNER - G) * dt
		y += v * dt
		t += dt
		local sign = if v > 0.05 then 1 elseif v < -0.05 then -1 else 0
		if sign == -1 and lastVSign == 1 and (y - yEq) > 0.1 then
			bounces += 1
		end
		if sign ~= 0 then
			lastVSign = sign
		end
		if math.abs(y - yEq) < 0.05 and math.abs(v) < 0.5 then
			settledAt = settledAt or t
		else
			settledAt = nil
		end
	end
	return settledAt, bounces, (CORNER * G) / k
end
for _, k in { 15000, 20000, 25000 } do
	for _, c in { 600, 900, 1200, 1500, 1800 } do
		local s, b, sag = run(k, c)
		print(
			string.format(
				"k=%5d c=%4d  settle=%s  bounces=%d  static sag=%.2f",
				k,
				c,
				s and string.format("%.2fs", s) or "never",
				b,
				sag
			)
		)
	end
end
