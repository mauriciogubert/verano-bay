--!strict
-- Music in lobbies: Halcyon Tower, First Verano Bank and the hotels (LobbyMusicController). Shops, clubs, cafes and the
-- rest have none: the owner wants music in lobbies only. Tracks are from the APM labels in Roblox's licensed library.

local Sounds = require(script.Parent)

export type Place = {
	track: string,
	at: Vector3,
	hx: number?, -- a room's half sizes; a door has none
	hz: number?,
}

local Lobbies = {}

local function track(id: number, volume: number): Sounds.Loop
	return { id = id, volume = volume, reach = "room" }
end

Lobbies.tracks = {
	pianoBar = track(1841979451, 0.8), -- Piano Bar Jazz (a)
	quartet = track(9043649692, 1.3), -- String Quartet No. 12 in F Major
	bossa = track(1842207993, 0.45), -- Riviera Bossa Nova
	luxury = track(9039862688, 0.4), -- Life Of Luxury D
	rhine = track(1845767674, 0.32), -- Rhine River Boat
} :: { [string]: Sounds.Loop }

local function room(name: string, x: number, y: number, z: number, hx: number, hz: number): Place
	return { track = name, at = Vector3.new(x, y, z), hx = hx, hz = hz }
end

local function door(name: string, x: number, y: number, z: number): Place
	return { track = name, at = Vector3.new(x, y, z) }
end

-- Read off the built map.
Lobbies.places = {
	room("pianoBar", 198, 6, 151, 38, 36), -- Halcyon Tower
	room("quartet", -198, 4, 198, 56, 42), -- First Verano Bank
	-- Hotels
	door("bossa", 1585, 5, 537),
	door("luxury", 1395, 12, -749),
	door("rhine", 1409, 11, -1935),
	door("luxury", 1233, 12, 266),
	door("bossa", 3941, 11, -281),
	door("rhine", 4593, 11, -67),
	door("bossa", 4696, 15, -2023),
	door("luxury", 5329, 15, -1753),
	door("rhine", 5637, 15, -1721),
	door("bossa", 5666, 15, -1990),
	door("luxury", 5890, 15, -1694),
	door("rhine", 6152, 15, -1873),
} :: { Place }

return Lobbies
