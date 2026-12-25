--!strict
-- A car's modifications, pure: reading, checking, pricing, and what the tuning does to its spec. A car carries them as
-- the attribute "Mods" (JSON); a save keeps the same table in ownedCars[guid].mods.

local HttpService = game:GetService("HttpService")

local Config = require("../Config/CarMods")
local Vehicles = require("../Config/Vehicles")

export type Mods = {
	paint: string,
	finish: string,
	wheels: string,
	rims: string,
	tint: string,
	neon: string,
	spoiler: string,
	engine: number,
	brakes: number,
	tires: number,
	armor: number,
}

local CarMods = {}

local LISTS: { [string]: { any } } = {
	paint = Config.paints,
	finish = Config.finishes,
	wheels = Config.wheels,
	rims = Config.rims,
	tint = Config.tints,
	neon = Config.neons,
	spoiler = Config.spoilers,
}
local LEVELS = { engine = true, brakes = true, tires = true, armor = true } :: { [string]: boolean }
CarMods.lists = LISTS
CarMods.levels = LEVELS

function CarMods.find(kind: string, id: string): any
	for _, entry in LISTS[kind] or {} do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

-- Anything (a save, a decoded attribute) into a complete, valid table.
function CarMods.clean(raw: any): Mods
	local out: any = {}
	local from: any = if type(raw) == "table" then raw else {}
	for kind in LISTS do
		local id = from[kind]
		out[kind] = if type(id) == "string" and CarMods.find(kind, id) then id else "Stock"
	end
	for kind in LEVELS do
		local n = from[kind]
		out[kind] = if type(n) == "number" and n == n then math.clamp(math.floor(n), 0, 3) else 0
	end
	return out
end

function CarMods.isStock(mods: Mods): boolean
	for _, value in mods :: any do
		if value ~= "Stock" and value ~= 0 then
			return false
		end
	end
	return true
end

function CarMods.encode(mods: Mods): string
	return HttpService:JSONEncode(mods)
end

function CarMods.decode(text: any): Mods
	local ok, raw = false, nil
	if type(text) == "string" and text ~= "" then
		ok, raw = pcall(HttpService.JSONDecode, HttpService, text)
	end
	return CarMods.clean(if ok then raw else nil)
end

-- A copy with one thing changed; nil when there is no such thing.
function CarMods.with(mods: Mods, kind: string, value: any): Mods?
	local out: any = table.clone(mods :: any)
	if LISTS[kind] then
		if type(value) ~= "string" or CarMods.find(kind, value) == nil then
			return nil
		end
		out[kind] = value
	elseif LEVELS[kind] then
		local n = tonumber(value)
		if n == nil or n ~= math.floor(n) or n < 0 or n > 3 then
			return nil
		end
		out[kind] = n
	else
		return nil
	end
	return out
end

function CarMods.worth(spec: Vehicles.VehicleSpec): number
	return if spec.price > 0 then spec.price else 20000
end

local function round(n: number): number
	return math.max(50, math.round(n / 50) * 50)
end

-- What changing one thing costs on this car.
function CarMods.price(spec: Vehicles.VehicleSpec, kind: string, value: any): number
	local factor = math.clamp((CarMods.worth(spec) / 40000) ^ 0.5, 0.6, 3)
	if LEVELS[kind] then
		for _, t in Config.tuning do
			if t.id == kind then
				return if value == 0 then 0 else round(t.price[value] * factor)
			end
		end
	end
	local entry = CarMods.find(kind, value)
	if entry == nil then
		return 0
	end
	local own = if kind == "paint"
		then Config.paintPrice
		elseif kind == "rims" then Config.rimPrice
		elseif kind == "neon" then (if value == "Stock" then 100 else Config.neonPrice)
		else entry.price
	return round(own * factor)
end

function CarMods.repairPrice(spec: Vehicles.VehicleSpec, missing: number): number
	return round(
		Config.repairPrice * math.clamp(missing, 0.1, 1) * math.clamp((CarMods.worth(spec) / 40000) ^ 0.7, 0.5, 5)
	)
end

function CarMods.trackerPrice(spec: Vehicles.VehicleSpec): number
	return round(math.max(Config.trackerLeast, CarMods.worth(spec) * Config.trackerShare))
end

function CarMods.registerPrice(spec: Vehicles.VehicleSpec): number
	return round(math.max(Config.registerLeast, CarMods.worth(spec) * Config.registerShare))
end

-- "hotwire" or "key", and whether somebody is watching where it goes.
function CarMods.security(spec: Vehicles.VehicleSpec): (string, boolean)
	local worth = CarMods.worth(spec)
	return if worth >= Config.keyPrice or spec.class == "Electric" then "key" else "hotwire",
		worth >= Config.trackerPrice
end

-- The spec with its tuning. The same table when there is none.
function CarMods.tune(spec: Vehicles.VehicleSpec, mods: Mods): Vehicles.VehicleSpec
	if mods.engine + mods.brakes + mods.tires + mods.armor == 0 then
		return spec
	end
	local g = Config.gain
	local out = table.clone(spec)
	local power = 1 + g.power * mods.engine
	out.torqueCurve = {}
	for i, p in spec.torqueCurve do
		out.torqueCurve[i] = { rpm = p.rpm, torque = p.torque * power }
	end
	out.topSpeed = math.round(spec.topSpeed * (1 + g.top * mods.engine))
	out.brakeDecel = spec.brakeDecel * (1 + g.brakes * mods.brakes)
	local grip = 1 + g.grip * mods.tires
	out.grip = { front = spec.grip.front * grip, rear = spec.grip.rear * grip, handbrakeRear = spec.grip.handbrakeRear }
	out.health = math.round(spec.health * (1 + g.health * mods.armor))
	return out
end

-- The spec of a car in the world, tuning included.
function CarMods.specOf(model: Instance): Vehicles.VehicleSpec?
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	return if spec then CarMods.tune(spec, CarMods.decode(model:GetAttribute("Mods"))) else nil
end

return CarMods
