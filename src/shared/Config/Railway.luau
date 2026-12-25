--!strict
-- The railway: one closed loop round the island, driven anticlockwise as the map is drawn (east along the rail
-- corridor, up the east coast, back over the north, down the west). Logic/TrackPath turns POINTS into the curve,
-- tools/studio/BuildRailway builds the track, viaducts and ramps along it, and TrainService runs the train.

local Railway = {}

-- Control points { x, y, z } of the closed curve, about 360 studs apart; y is the ground beside the rails. The curve
-- is pulled towards them rather than through them, and is dead straight where four in a row are in line: that is the
-- rail corridor south of Downtown (z = -1372), kept level so that its stations and crossings stay as they were.
Railway.POINTS = {
	{ -2160, 0.4, -1374 },
	{ -1930, 0.4, -1372 },
	{ -1700, 0.4, -1372 },
	{ -1400, 0.4, -1372 },
	{ -900, 0.4, -1372 },
	{ -400, 0.4, -1372 },
	{ 100, 0.4, -1372 },
	{ 600, 0.4, -1372 },
	{ 1100, 0.4, -1372 },
	{ 1600, 0.4, -1372 },
	{ 2100, 0.4, -1372 },
	{ 2600, 0.4, -1372 },
	{ 3000, 0.4, -1372 },
	{ 3300, 0.4, -1373 },
	{ 3678, 5.8, -1386 },
	{ 4143, 17.6, -1411 },
	{ 4596, 26.8, -1332 },
	{ 4749, 32.3, -1341 },
	{ 4978, 35.9, -1460 },
	{ 5391, 20.2, -1202 },
	{ 5802, 23.7, -1398 },
	{ 6239, 35, -1430 },
	{ 6650, 45.3, -1366 },
	{ 7016, 56.6, -889 },
	{ 7242, 62.1, -915 },
	{ 7378, 63.6, -851 },
	{ 7448, 59, -764 },
	{ 7773, 52.3, -699 },
	{ 7940, 40.9, -363 },
	{ 8053, 30.8, -18 },
	{ 8132, 19.2, 345 },
	{ 8183, 34.5, 707 },
	{ 8076, 24.2, 1059 },
	{ 7839, 12.9, 1344 },
	{ 7536, 8.6, 1564 },
	{ 7231, 7, 1785 },
	{ 6941, 13.1, 2022 },
	{ 6664, 16.6, 2262 },
	{ 6282, 14.5, 2299 },
	{ 5922, 10.6, 2430 },
	{ 5586, 15.2, 2624 },
	{ 5312, 13, 2904 },
	{ 5043, 14.9, 3196 },
	{ 4771, 30.5, 3475 },
	{ 4497, 10.5, 3755 },
	{ 4206, 27.6, 4015 },
	{ 3893, 24.4, 4240 },
	{ 3533, 11.5, 4377 },
	{ 3157, 18.5, 4477 },
	{ 2777, 4.2, 4507 },
	{ 2421, 12.8, 4385 },
	{ 2066, 14.3, 4272 },
	{ 1703, 9.8, 4343 },
	{ 1383, 20.6, 4506 },
	{ 1041, 30.1, 4636 },
	{ 676, 42, 4561 },
	{ 337, 38.2, 4418 },
	{ -15, 29.6, 4322 },
	{ -384, 23, 4387 },
	{ -762, 10.9, 4392 },
	{ -1143, 12.7, 4369 },
	{ -1521, 12, 4276 },
	{ -1832, 12, 4038 },
	{ -2107, 12.1, 3761 },
	{ -2378, 12, 3472 },
	{ -2689, 14.8, 3234 },
	{ -3069, 18.1, 3125 },
	{ -3457, 20.1, 3134 },
	{ -3848, 17.1, 3129 },
	{ -4199, 20.9, 2953 },
	{ -4456, 34.6, 2647 },
	{ -4441, 35.2, 2259 },
	{ -4435, 26.9, 1860 },
	{ -4253, 14.7, 1513 },
	{ -4073, 11.1, 1164 },
	{ -3932, 12.9, 792 },
	{ -3857, 12, 408 },
	{ -3718, 12, 46 },
	{ -3603, 12, -340 },
	{ -3491, 12.1, -726 },
	{ -3337, 11.9, -1085 },
	{ -3154, 12.6, -1428 },
	{ -2893, 11.4, -1711 },
	{ -2506, 14.2, -1818 },
}

Railway.SPEED = 55
Railway.ACCEL = 9
Railway.STOP_SECONDS = 14
Railway.MAX_BANK = 2.5 -- degrees the track leans into the tightest curves

-- Where the middle of the train stops: { x, z }.
Railway.STATIONS = { { -1510, -1372 }, { 2850, -1372 } }

-- The train: every car is one physical body, its middle this far ahead of the vault car's along the track.
Railway.CARS = {
	{ name = "Loco", at = 120 },
	{ name = "FlatA", at = 60 },
	{ name = "Vault", at = 0 },
	{ name = "FlatB", at = -60 },
	{ name = "Caboose", at = -120 },
}
Railway.CAR_LENGTH = 60
Railway.DECK = 5.6 -- top of a car's floor above the ground beside the rails
Railway.HALF_WIDTH = 8

-- Level crossings that have no stop line in the road graph (City.CROSSINGS lists the two that do): the middle of the
-- crossing, the way the street runs there, and the spot in each lane where traffic waits while a train is near.
Railway.CROSSINGS = {
	{ at = { -1946, -1372 }, along = { 0.59, -0.81 }, stops = { { -1957, 0, -1344 }, { -1922, 0, -1405 } } },
	{ at = { 3168, -1373 }, along = { 0, 1 }, stops = { { 3176, 0, -1346 }, { 3160, 0, -1400 } } },
}
Railway.CROSSING_CLEAR = 330 -- the train's middle within this distance closes a crossing

return Railway
