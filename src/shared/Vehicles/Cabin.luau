--!strict
-- Cabin: where people sit in each car, and how they hold the wheel. One source for players, NPC drivers and the far-off
-- traffic figures: the server seats rigs with it, DriverController animates them with it, Graybox draws proxies with it.
-- Everything is in the car's own space: the Chassis part's centre, facing -Z.
-- Seat and steering wheel positions are those of the car models (ServerStorage.Tools.Kit_Cars*, seat() and dash()).

local Vehicles = require("../Config/Vehicles")

export type Pose = { [string]: CFrame } -- Motor6D name -> Part1 relative to Part0

-- asset -> seat x, cushion height, front of the backrest, steering wheel height, steering wheel z, roof height
local SEATS: { [string]: { number } } = {
	VoltraArc = { -1.39, 1.05, 0, 2.67, -1.65, 5 },
	HaldenManta = { -1.39, 0.78, 0, 2.33, -1.85, 4.4 },
	AshcombeMonarch = { -1.44, 1.4, 0, 3.22, -1.55, 5.75 },
	BrandtFalke = { -1.36, 1.1, 0, 2.8, -1.4, 5.05 },
	BrandtArlo = { -1.3, 1.2, 0, 2.82, -1.4, 5.2 },
	HaldenSentinel = { -1.39, 1.2, 0, 2.8, -1.4, 5.35 },
	CorsoVento = { -1.45, 0.7, 0, 2.27, -1.75, 4.25 },
	KaitoTora = { -1.31, 0.95, 0, 2.6, -1.4, 4.8 },
	VeranoTransitBus = { -1.8, 4.7, -16.4, 5.9, -17.85, 10 },
	ValmontSouverain = { -1.46, 0.85, 0, 2.45, -1.65, 4.45 },
	KaitoRyujin = { -1.37, 1.05, 0, 2.74, -1.4, 5 },
	VarroQuaranta = { -1.41, 0.72, 0, 2.29, -1.4, 4.25 },
	TaxiCab = { -1.39, 1.2, 0, 2.8, -1.4, 5.35 },
	HaldenStallion = { -1.32, 1, 0, 2.66, -1.4, 4.85 },
	KaitoHachi = { -1.22, 1.1, 0, 2.54, -1.4, 4.95 },
	AldaneVelo = { -1.39, 0.75, 0, 2.29, -1.85, 4.3 },
	HaldenRidge = { -1.36, 1.9, 0, 3.48, -1.4, 6.6 },
	HaldenBaron = { -1.48, 1.8, 0, 3.54, -1.4, 6.8 },
	CorsoCuneo = { -1.4, 0.75, 0, 2.35, -1.5, 4.42 },
	HaldenHauler = { -1.52, 1.95, -1, 3.66, -2.55, 6.7 },
	KaitoSora = { -1.31, 1.2, 0, 2.78, -1.4, 5.15 },
	ReinhardtNeun = { -1.35, 0.95, 0, 2.62, -1.4, 4.75 },
	VarroStrada = { -1.41, 0.75, 0, 2.33, -1.55, 4.3 },
	HaldenBrawler = { -1.39, 1.15, 0, 2.9, -1.4, 5.1 },
	VoltraSlab = { -1.52, 1.75, -0.4, 3.53, -2.75, 6.5 },
	BrandtRegent = { -1.37, 1.2, 0, 2.86, -1.4, 5.2 },
	KaitoMino = { -1.24, 1.2, 0, 2.74, -1.4, 5.2 },
	BrandtKestrel = { -1.4, 1.9, 0, 3.46, -1.4, 7 },
	Ambulance = { -1.5, 2.3, -3.2, 3.89, -4.6, 9.2 },
	HaldenHeron = { -1.35, 2.6, -5.6, 4.3, -7.3, 8 },
	HaldenWarden = { -1.35, 2.6, -5.6, 4.3, -7.3, 8 },
	BrandtSwift = { 0, 4.2, -4.4, 5.8, -5.9, 9 },
	ValmontAzur = { 0, 3.9, -14.6, 5.2, -16.1, 8 },
	HaldenWasp = { 0, 4.2, -9.6, 5.8, -11.1, 9 },
}

-- Cars with a bench behind, and where the front of its backrest is.
local BENCH: { [string]: number } = {
	BrandtKestrel = 3.6,
	HaldenRidge = 3.7,
	HaldenBaron = 3.9,
	HaldenHauler = 2.6,
	VoltraSlab = 2.9,
	BrandtRegent = 4,
	AshcombeMonarch = 4.5,
	KaitoSora = 3.5,
	VoltraArc = 3.8,
	BrandtArlo = 3.5,
	KaitoMino = 3.6,
	HaldenSentinel = 3.9,
	TaxiCab = 3.9,
	HaldenBulwark = 3.4,
	HaldenHeron = -1,
	HaldenWarden = -1,
}

-- Narrow aircraft: one behind the other, the z of every seat after the pilot's.
local ROWS: { [string]: { number } } = {
	BrandtSwift = { -0.8 },
	ValmontAzur = { -10.6, -7, -3.4 },
}

local GRAVITY, MOUNT_Y = 196.2, -0.5 -- as in Graybox (which requires this module)
local WHEEL_TILT = CFrame.Angles(math.rad(65), 0, 0) -- the rim's plane leans towards the driver
local RIM = 0.72

export type Seat = {
	root: Vector3, -- the driver's HumanoidRootPart
	lean: number, -- radians, backwards
	wheel: CFrame?, -- centre of the steering wheel, +Y towards the driver
	legY: number,
	bike: boolean,
	ground: number,
}

local Cabin = {}
local cache: { [string]: Seat } = {}

function Cabin.of(spec: Vehicles.VehicleSpec): Seat
	local known = cache[spec.id]
	if known then
		return known
	end
	local s = spec.suspension
	local ground = -(-MOUNT_Y + (s.restLength - spec.mass * GRAVITY / 4 / s.stiffness) + spec.wheelRadius)
	local seat: Seat
	if spec.bike then
		seat = {
			root = Vector3.new(0, ground + 3.35, 0.75),
			lean = -math.rad(26),
			wheel = nil,
			legY = ground + 2.4,
			bike = true,
			ground = ground,
		}
	else
		local d = SEATS[spec.asset]
			or {
				-spec.size.X * 0.2,
				spec.size.Y * 0.27,
				-spec.size.Z * 0.04 + 0.6,
				spec.size.Y * 0.27 + 1.6,
				-spec.size.Z * 0.04 - 0.8,
				spec.size.Y,
			}
		local low = d[6] < 5.4
		-- As high as the cushion says, but the head stays under the roof.
		local y = math.min(d[2] + 1.35, d[6] - 2.72)
		seat = {
			root = Vector3.new(d[1] * 0.96, ground + y, d[3] - 0.52),
			lean = math.rad(if low then 9 else 5),
			wheel = CFrame.new(d[1], ground + d[4] + 0.04, d[5] - 0.02) * WHEEL_TILT,
			legY = ground + math.max(y - 0.95, 1.02),
			bike = false,
			ground = ground,
		}
	end
	cache[spec.id] = seat
	return seat
end

-- HumanoidRootPart relative to the Chassis, for the left (driver) or right front seat.
function Cabin.root(spec: Vehicles.VehicleSpec, right: boolean?): CFrame
	local seat = Cabin.of(spec)
	if right and seat.bike then
		return CFrame.new(seat.root + Vector3.new(0, 0.2, 1.3))
	end
	return CFrame.new(if right then seat.root * Vector3.new(-1, 1, 1) else seat.root)
end

-- shared: one door for several seats (a bus): only the next free one offers itself.
export type Place = { name: string, seat: string, root: Vector3, side: number, door: Vector3, shared: boolean? }
local places: { [string]: { Place } } = {}

-- Everywhere somebody can sit: the driver first. `seat` is the name of the Seat in the car model, `side` -1 left or 1
-- right, `door` where one stands to get in.
function Cabin.places(spec: Vehicles.VehicleSpec): { Place }
	local known = places[spec.id]
	if known then
		return known
	end
	local front = Cabin.of(spec).root
	local out = spec.size.X / 2 + 0.5
	local doorZ = if spec.air then front.Z + 0.5 else -spec.size.Z * 0.05
	local list: { Place } = {
		{
			name = "Driver",
			seat = "DriverSeat",
			root = front,
			side = -1,
			door = Vector3.new(-out, 0.5, doorZ),
		},
	}
	if spec.asset == "VeranoTransitBus" then
		for i, z in { -8.6, -5.4, -2.2, 4.4, 7.6, 10.8 } do
			for _, side in { 1, -1 } do
				local name = `Row{i}{if side > 0 then "R" else "L"}`
				table.insert(list, {
					name = name,
					seat = "Seat_" .. name,
					root = Vector3.new(2.25 * side, front.Y - 0.3, z - 0.6),
					side = 1,
					door = Vector3.new(out, 0.5, -16.4),
					shared = true,
				})
			end
		end
	elseif spec.bike then
		table.insert(list, {
			name = "Pillion",
			seat = "Seat_Pillion",
			root = front + Vector3.new(0, 0.2, 1.3),
			side = 1,
			door = Vector3.new(out, 0.5, 1.2),
		})
	elseif spec.air and front.X == 0 then
		-- The pilot sits in the middle; a fighter has no other seat.
		for i, z in ROWS[spec.asset] or {} do
			local name = if i == 1 then "Passenger" else `Row{i}`
			table.insert(list, {
				name = name,
				seat = "Seat_" .. name,
				root = Vector3.new(0, front.Y, z - 0.5),
				side = 1,
				door = Vector3.new(out, 0.5, z),
			})
		end
	elseif not spec.tracks then
		local right = front * Vector3.new(-1, 1, 1)
		table.insert(list, {
			name = "Passenger",
			seat = "Seat_Passenger",
			root = right,
			side = 1,
			door = Vector3.new(out, 0.5, doorZ),
		})
		local bench = BENCH[spec.asset]
		if bench then
			for _, side in { -1, 1 } do
				local name = if side < 0 then "RearLeft" else "RearRight"
				local at = Vector3.new(math.abs(front.X) * 0.92 * side, front.Y, bench - 0.5)
				table.insert(list, {
					name = name,
					seat = "Seat_" .. name,
					root = at,
					side = side,
					door = Vector3.new(out * side, 0.5, bench - 0.6),
				})
			end
		end
	end
	places[spec.id] = list
	return list
end

-- The steering wheel turned by `angle` radians (+ = to the right).
function Cabin.wheel(spec: Vehicles.VehicleSpec, angle: number): CFrame?
	local wheel = Cabin.of(spec).wheel
	return if wheel then wheel * CFrame.Angles(0, -angle, 0) else nil
end

-- A limb (2 studs long, its top at +Y) with its low end at `low`, pointing up towards `high`.
local function limb(low: Vector3, high: Vector3, out: Vector3): CFrame
	local up = (high - low).Unit
	local back = out:Cross(up)
	back = if back.Magnitude < 1e-3 then Vector3.zAxis else back.Unit
	return CFrame.fromMatrix(low + up * 0.88, up:Cross(back), up, back)
end

export type Drive = {
	angle: number, -- of the steering wheel, radians, + right
	look: number?, -- extra head yaw, radians, + right
	nod: number?, -- head pitch, + up
	sway: number?, -- body roll, radians, + right
	rest: number?, -- 0..1: the right hand is off the wheel, on the gear lever
	wave: number?, -- 0..1: the left arm rests on the window sill
}

-- Every joint of a seated driver.
function Cabin.pose(spec: Vehicles.VehicleSpec, drive: Drive): Pose
	local seat = Cabin.of(spec)
	local angle = drive.angle
	local hrp = CFrame.new(seat.root)
	-- The torso leans about the hips.
	local hips = CFrame.new(0, -1, 0)
	local torsoRel = hips * CFrame.Angles(seat.lean, 0, -(drive.sway or 0)) * hips:Inverse()
	local torso = hrp * torsoRel
	local hands: { Vector3 } = {}
	if seat.wheel then
		local turn = math.clamp(angle, -1.15, 1.15) -- further round, the hands shuffle on the rim
		for i, side in { 1, -1 } do
			local at = (if side == 1 then 0.12 else math.pi - 0.12) - turn
			hands[i] = seat.wheel * Vector3.new(math.cos(at) * RIM, 0.12, -math.sin(at) * RIM)
		end
	else
		local bar = CFrame.new(0, seat.ground + 3.75, -1.5) * CFrame.Angles(0, -angle * 0.3, 0)
		hands[1], hands[2] = bar * Vector3.new(1.15, 0, 0), bar * Vector3.new(-1.15, 0, 0)
	end
	local rest, wave = drive.rest or 0, drive.wave or 0
	if rest > 0 and seat.wheel then
		hands[1] = hands[1]:Lerp(Vector3.new(-0.05, seat.legY + 0.75, seat.root.Z - 1.25), rest)
	end
	if wave > 0 and seat.wheel then
		hands[2] = hands[2]:Lerp(seat.root + Vector3.new(-1.2, 0.45, -1.5), wave)
	end
	local arms: { CFrame } = {}
	for i, side in { 1, -1 } do
		-- The block runs from the hand back past the ribs: a bent arm with the elbow low.
		local elbow = torso
			* Vector3.new(side * (if seat.bike then 1.55 else 0.8), if seat.bike then 0.7 else 0.28, 0.1)
		arms[i] = limb(hands[i], elbow, torso.RightVector)
	end
	local legs: { CFrame } = {}
	for i, side in { 1, -1 } do
		if seat.bike then
			local hip = torso * Vector3.new(side * 0.62, -0.85, 0)
			legs[i] = limb(Vector3.new(side * 0.95, seat.ground + 1.0, 0.35), hip, Vector3.xAxis)
		else
			local x = seat.root.X + side * 0.5
			legs[i] = limb(
				Vector3.new(x, seat.legY - 0.16, seat.root.Z - 1.95),
				Vector3.new(x, seat.legY, seat.root.Z),
				Vector3.xAxis
			)
		end
	end
	local inverse = torso:Inverse()
	local head = CFrame.new(0, if seat.bike then 1.5 else 1.44, 0)
		* CFrame.Angles(
			-seat.lean + (drive.nod or 0),
			-(drive.look or 0) - math.clamp(angle * 0.22, -0.42, 0.42),
			(drive.sway or 0) * 0.6
		)
	return {
		RootJoint = torsoRel,
		Neck = head,
		["Right Shoulder"] = inverse * arms[1],
		["Left Shoulder"] = inverse * arms[2],
		["Right Hip"] = inverse * legs[1],
		["Left Hip"] = inverse * legs[2],
	}
end

-- A passenger: leaning back, hands on the lap. look: head yaw, radians, + right.
function Cabin.ride(spec: Vehicles.VehicleSpec, place: Place, look: number): Pose
	local seat = Cabin.of(spec)
	local hips = CFrame.new(0, -1, 0)
	local torsoRel = hips * CFrame.Angles(seat.lean, 0, 0) * hips:Inverse()
	local torso = CFrame.new(place.root) * torsoRel
	local pose: Pose = { RootJoint = torsoRel, Neck = CFrame.new(0, 1.5, 0) * CFrame.Angles(-seat.lean, -look, 0) }
	for _, side in { -1, 1 } do
		local name = if side < 0 then "Left" else "Right"
		local lap = place.root
			+ (
				if seat.bike
					then Vector3.new(side * 0.5, 0.2, -1.5)
					else Vector3.new(side * 0.55, seat.legY - place.root.Y + 0.62, -1.15)
			)
		pose[name .. " Shoulder"] = torso:Inverse()
			* limb(lap, torso * Vector3.new(side * 1.25, 0.75, 0.1), torso.RightVector)
		local leg = if seat.bike
			then limb(
				Vector3.new(side * 1, seat.ground + 1.5, place.root.Z - 0.5),
				torso * Vector3.new(side * 0.62, -0.85, 0),
				Vector3.xAxis
			)
			else limb(
				Vector3.new(place.root.X + side * 0.5, seat.legY - 0.16, place.root.Z - 1.95),
				Vector3.new(place.root.X + side * 0.5, seat.legY, place.root.Z),
				Vector3.xAxis
			)
		pose[name .. " Hip"] = torso:Inverse() * leg
	end
	return pose
end

-- The same pose as part positions in car space: { [part name] = CFrame }.
function Cabin.figure(spec: Vehicles.VehicleSpec): { [string]: CFrame }
	local pose = Cabin.pose(spec, { angle = 0 })
	local torso = CFrame.new(Cabin.of(spec).root) * pose.RootJoint
	return {
		Torso = torso,
		Head = torso * pose.Neck,
		["Right Arm"] = torso * pose["Right Shoulder"],
		["Left Arm"] = torso * pose["Left Shoulder"],
		["Right Leg"] = torso * pose["Right Hip"],
		["Left Leg"] = torso * pose["Left Hip"],
	}
end

return Cabin
