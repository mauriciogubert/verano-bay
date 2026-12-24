--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local Sounds = (require :: any)((Shared :: any).Config.Sounds)
	local Weapons = (require :: any)((Shared :: any).Config.Weapons)
	local Vehicles = (require :: any)((Shared :: any).Config.Vehicles)
	local areas: { [string]: any } = {
		Guns = (require :: any)((Shared :: any).Config.Sounds.Guns),
		Engines = (require :: any)((Shared :: any).Config.Sounds.Engines),
		Birds = (require :: any)((Shared :: any).Config.Sounds.Birds),
		Music = (require :: any)((Shared :: any).Config.Sounds.Music),
	}

	-- Calls `visit` for every profile (has layers) and every loop (has an id and a volume) in the area modules.
	local function each(visit: (sound: any, path: string, isProfile: boolean) -> ())
		local seen: { [any]: boolean } = {}
		local function walk(t: any, path: string)
			if type(t) ~= "table" or seen[t] then
				return
			end
			seen[t] = true
			if type(t.layers) == "table" then
				visit(t, path, true)
			elseif type(t.id) == "number" and type(t.volume) == "number" then
				visit(t, path, false)
			else
				for k, v in t do
					walk(v, `{path}.{k}`)
				end
			end
		end
		for name, area in areas do
			walk(area, name)
		end
	end

	-- What is wrong with a recording's entry, or nil.
	local function fault(r: any): string?
		if type(r.id) ~= "number" or r.id < 1 or r.id % 1 ~= 0 then
			return "id"
		elseif type(r.volume) ~= "number" or r.volume <= 0 or r.volume > 10 then
			return "volume"
		elseif r.pitch ~= nil and (r.pitch < 0.1 or r.pitch > 5) then
			return "pitch"
		elseif r.from ~= nil and r.to ~= nil and r.from >= r.to then
			return "from and to"
		end
		return nil
	end

	local tests: { [string]: () -> () } = {}

	tests["every recording has a usable id, volume, pitch and cut"] = function()
		local bad, count = {}, 0
		each(function(sound, path, isProfile)
			for i, r in if isProfile then sound.layers else { sound } do
				count += 1
				local why = fault(r)
				if why then
					table.insert(bad, `{path} {i}: {why}`)
				end
			end
		end)
		expect.eq(table.concat(bad, ", "), "")
		expect.truthy(count > 100)
	end

	tests["every sound has a known reach and a full equaliser"] = function()
		local bad = {}
		each(function(sound, path)
			if sound.reach ~= nil and Sounds.reach[sound.reach] == nil then
				table.insert(bad, `{path}: reach {sound.reach}`)
			end
			if sound.eq ~= nil and #sound.eq ~= 3 then
				table.insert(bad, `{path}: eq`)
			end
		end)
		expect.eq(table.concat(bad, ", "), "")
	end

	tests["a profile is in use for at least as long as its layers play"] = function()
		local bad = {}
		each(function(sound, path, isProfile)
			if not isProfile then
				return
			end
			if #sound.layers == 0 or type(sound.seconds) ~= "number" then
				table.insert(bad, `{path}: empty`)
				return
			end
			for _, layer in sound.layers do
				if layer.to then
					local length = (layer.to - (layer.from or 0)) / (layer.pitch or 1) + (layer.delay or 0)
					if length > sound.seconds + 0.06 then
						table.insert(bad, `{path}: {length}`)
					end
				end
			end
		end)
		expect.eq(table.concat(bad, ", "), "")
	end

	tests["every gun has a shot and every vehicle an engine of its own"] = function()
		local missing, mixes = {}, {}
		local function add(name: string, mix: string)
			if mixes[mix] then
				table.insert(missing, `{name} sounds like {mixes[mix]}`)
			end
			mixes[mix] = name
		end
		for id, def in Weapons.list do
			local shot = areas.Guns.shot[id]
			if shot then
				local parts = {}
				for _, l in shot.layers do
					table.insert(parts, `{l.id}/{l.pitch or 1}`)
				end
				add(id, table.concat(parts, " "))
			elseif def.class ~= "grenade" then
				table.insert(missing, id)
			end
		end
		for id, spec in Vehicles do
			if type(spec) == "table" and spec.redline then
				local engine = areas.Engines.vehicles[id]
				if engine then
					local low, high = engine.low, engine.high
					add(id, `{low.id}/{high.id}/{engine.lowPitch[1]}/{table.concat(low.eq, ",")}`)
				else
					table.insert(missing, id)
				end
			end
		end
		expect.eq(table.concat(missing, ", "), "")
	end

	tests["a bird chirps only now and then"] = function()
		expect.truthy(areas.Birds.wait.Min >= 20)
		expect.truthy(areas.Birds.wait.Max > areas.Birds.wait.Min)
	end

	tests["every place with music has a track and a position"] = function()
		local Music = areas.Music
		local list = Music.list()
		expect.truthy(#list > 100)
		for name in Music.places do
			expect.truthy(Music.kinds[name], name)
		end
		for i, place in list do
			expect.truthy(Music.tracks[place.track], `place {i}`)
			expect.truthy(place.x and place.y and place.z, `place {i}`)
			expect.eq(place.hx == nil, place.hz == nil, `place {i}`)
		end
	end

	tests["there are no footstep sounds"] = function()
		each(function(_, path)
			local name = string.lower(path)
			expect.falsy(string.find(name, "footstep") or string.find(name, "step_") or string.find(name, "%.steps?$"))
		end)
	end

	tests["loudness only falls with distance and ends at nothing"] = function()
		for name, curve in Sounds.reach do
			local distances = {}
			for d in curve do
				table.insert(distances, d)
			end
			table.sort(distances)
			expect.eq(distances[1], 0)
			for i = 2, #distances do
				expect.truthy(curve[distances[i]] < curve[distances[i - 1]], name)
			end
			expect.eq(curve[distances[#distances]], 0)
		end
	end

	return tests
end
