--!strict
-- Music inside buildings (MusicController): every place on the map one can walk into, and the doors of the hotels. Shop
-- fronts without a room behind them have none. Tracks are from the APM labels in Roblox's licensed library.

local Sounds = require(script.Parent)

export type Kind = { tracks: { string }, level: number? }

local Music = {}

local function track(id: number, volume: number): Sounds.Loop
	return { id = id, volume = volume, reach = "room" }
end

Music.tracks = {
	quartetOne = track(9043649692, 1.3), -- String Quartet No. 12 in F Major
	rhine = track(1845767674, 0.32), -- Rhine River Boat
	promenade = track(9044701629, 0.45), -- Romantic Promenade
	lovebirds = track(9044699766, 0.5), -- Lovebirds
	casinoDeluxe = track(1841100452, 0.45), -- Casino Deluxe
	pianoLounge = track(1841984324, 1.6), -- Piano Bar Jazz (b)
	latinCasino = track(1839281938, 0.55), -- Latin Casino
	policeCar = track(1842266817, 0.65), -- Police Car
	newFashion = track(9042580356, 1), -- New Fashion
	sassy = track(9044702520, 0.65), -- So Sassy
	luxury = track(9039862688, 0.4), -- Life Of Luxury D
	showroom = track(1842281627, 1), -- Showroom
	freight = track(1842306201, 2), -- Freight Train Trampin'
	daybreak = track(1840237603, 0.75), -- Daybreak
	country = track(9040038353, 0.45), -- Old Time Country Roads
	bossa = track(1842207993, 0.45), -- Riviera Bossa Nova
	quartetTwo = track(9043645333, 1.3), -- String Quartet No. 21 in D Major
	relax = track(9044702839, 0.55), -- Time To Relax
	carChase = track(1842305147, 0.75), -- Police Car Chase
	anarchy = track(9046266804, 0.9), -- Anarchy Rules E
	edmBanger = track(1847693278, 0.75), -- Edm Banger A
	pianoSixty = track(1841988384, 0.8), -- Piano Bar Jazz (a 60)
	pianoBar = track(1841979451, 0.8), -- Piano Bar Jazz (a)
} :: { [string]: Sounds.Loop }

-- What each kind of place plays, one after the other through its list of places.
Music.kinds = {
	bank = { tracks = { "quartetOne" } },
	barber = { tracks = { "rhine", "promenade", "lovebirds" } },
	casinoFloor = { tracks = { "casinoDeluxe" } },
	casinoLounge = { tracks = { "pianoLounge" } },
	casinoStage = { tracks = { "latinCasino" } },
	chopGarage = { tracks = { "policeCar" } },
	clothesShop = { tracks = { "newFashion", "sassy", "luxury" } },
	dealership = { tracks = { "showroom" } },
	gunShop = { tracks = { "freight", "daybreak", "country" } },
	hangar = { tracks = { "daybreak" }, level = 0.6 },
	hotel = { tracks = { "bossa", "luxury", "rhine" } },
	jeweler = { tracks = { "quartetTwo" } },
	marina = { tracks = { "luxury" } },
	mart = { tracks = { "lovebirds", "rhine", "relax" } },
	modGarage = { tracks = { "carChase", "anarchy", "policeCar" }, level = 0.8 },
	police = { tracks = { "relax", "promenade" }, level = 0.5 },
	roofClub = { tracks = { "edmBanger" } },
	safehouse = { tracks = { "pianoSixty", "relax", "bossa", "daybreak" }, level = 0.6 },
	towerLobby = { tracks = { "pianoBar" } },
} :: { [string]: Kind }

-- Read off the built map: x y z, then for a room half its x, half its z and its yaw. A door has only x y z.
Music.places = {
	bank = [[
-198 4 198 56 42 0
]],
	barber = [[
-1654 6 -2026 22 19 24; 6148 9 -2124 22 19 -6; 2551 7 -546 22 19 -74; 3240 7 77 22 19 106; 4458 6 697 22 19 -159;
846 6 -1605 22 19 177; -666 7 1651 22 19 -180; 1062 7 1651 22 19 -180
]],
	casinoFloor = [[
1585 5 386 62 42 0
]],
	casinoLounge = [[
1508 5 396 20 34 0
]],
	casinoStage = [[
1662 5 396 20 34 0
]],
	chopGarage = [[
-1600 5 -960 38 27 0
]],
	clothesShop = [[
1928 6 246 28 19 106; -1997 6 639 28 19 -86; -109 6 -1510 28 19 -2; 2892 7 -657 28 19 -74; 3541 7 301 28 19 -74;
-1405 6 -1602 28 19 -156; 5010 9 -2240 28 19 -6; 4075 6 -130 28 19 -23; 1298 6 -1919 28 19 -6; -133 7 1779 28 19 0
]],
	dealership = [[
-990 5 -584 40 34 0
]],
	gunShop = [[
4347 6 742 28 19 -156; -1078 6 -2199 28 19 114; -380 15 -3353 28 19 2; 1251 6 -576 28 19 90; 2269 7 194 28 19 16;
-1827 6 -333 28 19 0; -973 7 1917 28 19 -180; 1620 6 -2092 28 19 -102; 3564 7 367 28 19 -74; -2425 9 1255 28 19 -70;
5218 9 -2057 28 19 174; 263 7 2181 28 19 -180
]],
	hangar = [[
-1480 5 583 76 52 0
]],
	hotel = [[
1585 5 537; 6152 15 -1873; 4696 15 -2023; 5666 15 -1990; 5329 15 -1753; 5637 15 -1721; 5890 15 -1694; 1395 12 -749;
4593 11 -67; 1409 11 -1935; 1233 12 266; 3941 11 -281
]],
	jeweler = [[
198 4 -198 43 33 0
]],
	marina = [[
1580 5 -414 72 52 0
]],
	mart = [[
2516 4 -251 35 25 16; 3357 4 70 35 25 16; -2178 4 -1110 35 25 0
]],
	modGarage = [[
-207 5 -1265 11 15 180; -121 5 -2672 11 15 -180; 2624 4 -1190 11 15 -166; 3913 4 -174 11 15 -13; 1265 5 -920 11 15 90;
2953 5 17 11 15 16; 1197 4 -1922 11 15 -9; -1381 5 -1265 11 15 180; 1328 4 -2040 11 15 174; -722 5 2321 11 15 0;
326 4 -1454 11 15 -90; -1876 5 -1265 11 15 180; 2466 5 905 11 15 16; -1653 5 1391 11 15 -9; -217 5 -2672 11 15 -180;
3820 4 -190 11 15 -7; 466 4 -1428 11 15 90; -550 4 -1847 11 15 106; 2356 4 -1145 11 15 -174; 734 4 -1941 11 15 16;
-906 5 -1265 11 15 180; -538 4 -1592 11 15 -31; 2741 4 1752 11 15 49; 2607 4 -864 11 15 100; 71 5 -2672 11 15 -180;
-1265 5 -326 11 15 -90; -25 5 -2672 11 15 -180; 1947 4 -995 11 15 -4; 1599 4 -1179 11 15 171; 3489 5 -406 11 15 106;
2437 4 2053 11 15 40; 3099 4 -1316 11 15 -87; 585 5 -1265 11 15 180; -296 4 -1653 11 15 170; 2807 4 1681 11 15 45;
-1405 5 -715 11 15 0
]],
	police = [[
-594 5 594 34 30 0; 654 6 1800 43 30 0; 2025 6 -442 43 30 16; -2474 6 -866 43 30 -180; -1479 5 -1754 43 30 24;
5245 8 -2188 43 30 -5; 4492 16 1978 43 30 -94; 1592 5 -1879 43 30 -81; -2571 12 -3104 43 30 168;
-1949 13 2423 43 30 0
]],
	roofClub = [[
198 366 198 72 72 0
]],
	safehouse = [[
2191 7 -1515 24 20 179; 572 7 -1499 24 20 -1; -252 16 -3355 24 20 -1; 6308 11 -1789 24 20 -96; 4847 7 -748 24 20 91;
-759 8 -2029 24 20 -66; 3065 8 359 24 20 16; -1873 7 803 24 20 92; 1030 8 1254 24 20 0; -1254 8 -1022 24 20 -90;
-2970 8 -696 24 20 0; 4530 18 1872 24 20 -98; 3206 8 681 24 20 16; -1254 8 2156 24 20 -90
]],
	towerLobby = [[
198 6 151 38 36 0
]],
} :: { [string]: string }

export type Place = {
	track: string,
	level: number,
	x: number,
	y: number,
	z: number,
	hx: number?,
	hz: number?,
	yaw: number, -- degrees
}

-- All of them as a list.
function Music.list(): { Place }
	local list: { Place } = {}
	for name, text in Music.places do
		local kind = Music.kinds[name]
		local count = 0
		for entry in string.gmatch(text, "[^;\n]+") do
			local n: { number } = {}
			for word in string.gmatch(entry, "%S+") do
				table.insert(n, tonumber(word) :: number)
			end
			count += 1
			table.insert(list, {
				track = kind.tracks[(count - 1) % #kind.tracks + 1],
				level = kind.level or 1,
				x = n[1],
				y = n[2],
				z = n[3],
				hx = n[4],
				hz = n[5],
				yaw = n[6] or 0,
			})
		end
	end
	return list
end

return Music
