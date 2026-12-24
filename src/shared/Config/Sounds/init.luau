--!strict
-- What every sound is made of. A profile is one sound: a few recordings (layers) played together, each at its own
-- pitch and volume. The profiles are in the modules under this one, by area; Util/Sfx plays them.
--   Every recording comes from Roblox's licensed library (Pro Sound Effects, and APM labels for music). Never add one
--   that a player uploaded or that sounds lifted from another game.
--   There are no footstep sounds: the owner had them removed. Do not add any.

export type Layer = {
	id: number, -- the recording
	volume: number, -- 0 to 10; 1 plays it as recorded
	pitch: number?, -- playback speed, 1 when missing
	from: number?, -- seconds: where it starts in the recording
	to: number?, -- seconds: where it stops in the recording
	delay: number?, -- seconds after the others
}

-- Gain in decibels for the lows, mids and highs.
export type Eq = { number }

export type Profile = {
	layers: { Layer },
	seconds: number, -- how long the voice is in use, the longest layer included
	reach: string?, -- how far it carries: a key of `reach`; "near" when missing
	eq: Eq?,
	jitter: number?, -- each play is up to this much higher or lower; 0.03 when missing
	voices: number?, -- at most this many at once; 6 when missing
	pick: boolean?, -- plays one layer at random instead of all together
}

export type Loop = {
	id: number,
	volume: number,
	pitch: number?,
	from: number?, -- seconds: the part that repeats
	to: number?,
	reach: string?,
	eq: Eq?,
}

local Sounds = {}

-- Loudness by distance in studs, for each reach.
Sounds.reach = {
	close = { [0] = 1, [5] = 0.75, [14] = 0.25, [30] = 0 }, -- hands, clothes, small switches
	near = { [0] = 1, [10] = 0.8, [30] = 0.35, [70] = 0.08, [110] = 0 }, -- doors, voices, impacts
	room = { [0] = 1, [22] = 0.8, [45] = 0.3, [75] = 0 }, -- music and machines in a building
	street = { [0] = 1, [15] = 0.8, [60] = 0.35, [150] = 0.09, [260] = 0 }, -- cars, crowds, shutters
	loud = { [0] = 1, [25] = 0.85, [100] = 0.45, [280] = 0.13, [600] = 0 }, -- guns, crashes, sirens
	far = { [0] = 1, [60] = 0.9, [300] = 0.45, [900] = 0.12, [1800] = 0 }, -- explosions, train horn, helicopter
} :: { [string]: { [number]: number } }

return Sounds
