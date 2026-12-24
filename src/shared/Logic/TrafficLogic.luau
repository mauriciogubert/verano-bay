--!strict
-- Pure traffic rules shared by the server's two traffic tiers and the client
-- (GAME_PROMPT 7.2): light phases, the Intelligent Driver Model, the stop-or-go
-- decision at a light, and the 7-byte snapshot format (6.4). Unit-tested.

local Traffic = require("../Config/Traffic")

local TrafficLogic = {}

export type IdmParams = { accel: number, decel: number, minGap: number, headway: number, delta: number }
export type SnapshotCar = { id: number, edge: number, fraction: number, speed: number }

local light = Traffic.light
TrafficLogic.CYCLE = 2 * (light.green + light.yellow + light.allRed)

-- Phase of an intersection at time t: "EWG", "EWY", "AR", "NSG", "NSY" or "AR",
-- plus the seconds left in that phase. East-west goes first in each cycle.
function TrafficLogic.phaseAt(t: number, offset: number): (string, number)
	local c = (t + offset) % TrafficLogic.CYCLE
	local half = light.green + light.yellow + light.allRed
	local prefix = "EW"
	if c >= half then
		c -= half
		prefix = "NS"
	end
	if c < light.green then
		return prefix .. "G", light.green - c
	elseif c < light.green + light.yellow then
		return prefix .. "Y", light.green + light.yellow - c
	end
	return "AR", half - c
end

-- "G", "Y" or "R" for traffic travelling along axis ("EW" or "NS").
function TrafficLogic.signalFor(phase: string, axis: string): string
	if string.sub(phase, 1, 2) == axis then
		return string.sub(phase, 3, 3)
	end
	return "R"
end

-- May a pedestrian start crossing a street that runs along `crosses`? Only while that
-- street's traffic is red and the cross traffic is in the first walkSeconds of green.
function TrafficLogic.walkAllowed(phase: string, crosses: string, timeLeft: number): boolean
	local other = if crosses == "EW" then "NS" else "EW"
	return phase == other .. "G" and timeLeft > light.green - Traffic.walkSeconds
end

-- IDM acceleration. v: own speed, v0: desired speed, gap: bumper-to-bumper distance
-- to the obstacle ahead (math.huge if none), dv: own speed minus the obstacle's speed.
function TrafficLogic.idmAccel(v: number, v0: number, gap: number, dv: number, p: IdmParams): number
	local free = 1 - (math.max(v, 0) / math.max(v0, 0.1)) ^ p.delta
	if gap == math.huge then
		return p.accel * free
	end
	local desired = p.minGap + math.max(0, v * p.headway + v * dv / (2 * math.sqrt(p.accel * p.decel)))
	local g = math.max(gap, 0.1)
	return p.accel * (free - (desired / g) ^ 2)
end

-- Is something in, or about to be in, the way? along, side: where it is from here, down the lane and across it (0 = the
-- middle of the lane). valong, vside: its speed the same ways. mine: own speed. reach: half of both widths plus room.
-- soonest: movement further ahead than this many seconds is a guess, so it doesn't count.
function TrafficLogic.conflict(
	along: number,
	side: number,
	vside: number,
	mine: number,
	reach: number,
	soonest: number
): boolean
	if along <= 0 then
		return false
	end
	local arrive = along / math.max(mine, 9)
	local inLane = math.abs(side) < reach
	if math.abs(vside) < 0.6 then
		return inLane
	end
	local enter, leave = (-side - reach * math.sign(vside)) / vside, (-side + reach * math.sign(vside)) / vside
	if leave <= 0 then
		return false -- moving away
	end
	if inLane then
		return leave > arrive - 0.7
	end
	return enter < soonest and enter < arrive + 0.6 and leave > arrive - 0.5
end

-- Should a car stop at the line? distance: to the stop line (negative once past it).
-- Red: stop if not past the line. Yellow: stop only if it can stop at a comfortable
-- deceleration. Green: go.
function TrafficLogic.shouldStop(signal: string, distance: number, speed: number, comfortableDecel: number): boolean
	if signal == "G" or distance < 0 then
		return false
	end
	if signal == "R" then
		return true
	end
	if distance < 1 then
		return false
	end
	return speed * speed / (2 * distance) <= comfortableDecel
end

-- Deterministic look for a traffic car id, so the client can draw a proxy without
-- being told: (vehicle id, color index into Config.Traffic.colors, or 0 = spec color).
function TrafficLogic.lookFor(id: number): (string, number)
	local h = (id * 2654435761) % 4294967296
	local total = 0
	for _, entry in Traffic.mix do
		total += entry.weight
	end
	local pick = (h % 10007) / 10007 * total
	local chosen = Traffic.mix[#Traffic.mix]
	for _, entry in Traffic.mix do
		if pick < entry.weight then
			chosen = entry
			break
		end
		pick -= entry.weight
	end
	local roll, common = math.floor(h / 10007), Traffic.commonColors
	if chosen.paint == "spec" then
		return chosen.id, 0
	elseif chosen.paint == "bright" then
		return chosen.id, common + roll % (#Traffic.colors - common) + 1
	end
	return chosen.id, roll % common + 1
end

-- The color indexes lookFor can give a car of the mix with this paint.
function TrafficLogic.looksOf(paint: string?): { number }
	if paint == "spec" then
		return { 0 }
	end
	local first, last = 1, Traffic.commonColors
	if paint == "bright" then
		first, last = Traffic.commonColors + 1, #Traffic.colors
	end
	local list = {}
	for i = first, last do
		table.insert(list, i)
	end
	return list
end

-- Up to `most` traffic ids that look like this, searched upward from `from`. The look follows from the id, so a certain
-- car in a certain color is a matter of the right id.
function TrafficLogic.idsFor(specId: string, looks: { number }, from: number, most: number): { number }
	local ids = {}
	for i = 0, 65534 do
		local id = (from + i) % 65535 + 1
		local spec, color = TrafficLogic.lookFor(id)
		if spec == specId and table.find(looks, color) then
			table.insert(ids, id)
			if #ids >= most then
				break
			end
		end
	end
	return ids
end

-- Snapshot packing: 7 bytes per car (id u16, edge u16, progress u16 as a fraction of
-- the edge's length, speed u8 in studs/s).
TrafficLogic.BYTES_PER_CAR = 7

function TrafficLogic.pack(cars: { SnapshotCar }): buffer
	local b = buffer.create(#cars * TrafficLogic.BYTES_PER_CAR)
	for i, car in cars do
		local o = (i - 1) * TrafficLogic.BYTES_PER_CAR
		buffer.writeu16(b, o, math.clamp(car.id, 0, 65535))
		buffer.writeu16(b, o + 2, math.clamp(car.edge, 0, 65535))
		buffer.writeu16(b, o + 4, math.clamp(math.round(car.fraction * 65535), 0, 65535))
		buffer.writeu8(b, o + 6, math.clamp(math.round(car.speed), 0, 255))
	end
	return b
end

function TrafficLogic.unpack(b: buffer): { SnapshotCar }
	local cars: { SnapshotCar } = {}
	local count = buffer.len(b) // TrafficLogic.BYTES_PER_CAR
	for i = 1, count do
		local o = (i - 1) * TrafficLogic.BYTES_PER_CAR
		table.insert(cars, {
			id = buffer.readu16(b, o),
			edge = buffer.readu16(b, o + 2),
			fraction = buffer.readu16(b, o + 4) / 65535,
			speed = buffer.readu8(b, o + 6),
		})
	end
	return cars
end

return TrafficLogic
