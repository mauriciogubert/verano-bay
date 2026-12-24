--!strict
-- The sounds of the phone, the menus, the shops, the item wheel, prompts, doors, shutters and police duty. Played by
-- Util/Sfx from the client's controllers. The title of each recording is behind it.

local Sounds = require(script.Parent)

local Interface = {}

-- The phone in the hand.
Interface.phoneOut = {
	layers = {
		{ id = 9119690055, volume = 1.4, from = 0.16, to = 0.6 }, -- Swish 6 (SFX)
		{ id = 9118138375, volume = 1.4, from = 0, to = 0.1, delay = 0.2 }, -- Relay Clicks 7 (SFX), the unlock
	},
	seconds = 0.5,
} :: Sounds.Profile
Interface.phoneAway = {
	layers = {
		{ id = 9119690055, volume = 1.1, pitch = 0.8, from = 0.16, to = 0.6 }, -- Swish 6 (SFX)
		{ id = 9118138008, volume = 1.1, pitch = 0.8, from = 0, to = 0.1, delay = 0.16 }, -- Relay Clicks 3 (SFX)
	},
	seconds = 0.6,
} :: Sounds.Profile
Interface.tap = {
	layers = {
		{ id = 9118138918, volume = 1.1, pitch = 1.35, from = 0, to = 0.12 }, -- Relay Clicks 17 (SFX)
	},
	seconds = 0.15,
	voices = 3,
} :: Sounds.Profile
Interface.key = {
	layers = {
		{ id = 9113872276, volume = 2.6, from = 0.1, to = 0.24 }, -- Computer Keyboard 49 (SFX)
		{ id = 9113875346, volume = 3, from = 0.3, to = 0.55 }, -- Computer Keyboard 10 (SFX)
		{ id = 9113875336, volume = 3.4, from = 0.36, to = 0.56 }, -- Computer Keyboard 9 (SFX)
	},
	seconds = 0.35,
	jitter = 0.06,
	voices = 4,
	pick = true,
} :: Sounds.Profile
Interface.sent = {
	layers = {
		{ id = 9113749927, volume = 6, from = 0.12, to = 0.88 }, -- Cell Phone Pressing Buttons On Keypad 1 (SFX)
	},
	seconds = 0.85,
} :: Sounds.Profile

-- What comes in.
Interface.message = {
	layers = {
		{ id = 9113867249, volume = 1.2, from = 0, to = 0.34 }, -- Computer Beeps And Tones Synth Hits Bright 2 (SFX)
		-- Computer Beeps And Tones Synth Hits Bright 2 (SFX)
		{ id = 9113867249, volume = 1, pitch = 1.33, from = 0, to = 0.34, delay = 0.13 },
	},
	seconds = 0.45,
	jitter = 0,
} :: Sounds.Profile
Interface.messageSoft = {
	layers = {
		-- Computer Beeps And Tones Synth Hits Bright 2 (SFX)
		{ id = 9113867249, volume = 0.6, pitch = 1.33, from = 0, to = 0.34 },
	},
	seconds = 0.35,
	jitter = 0,
} :: Sounds.Profile
Interface.job = {
	layers = {
		{ id = 9114302015, volume = 1.8, from = 0.14, to = 0.9 }, -- Elevator Bell Synth Chimes 9 (SFX)
		{ id = 9114302015, volume = 1.6, pitch = 1.26, from = 0.14, to = 0.9, delay = 0.2 }, -- the same, higher
	},
	seconds = 0.9,
	jitter = 0,
} :: Sounds.Profile
Interface.police = {
	layers = {
		{ id = 9120458059, volume = 2.4, from = 0.64, to = 1.1 }, -- Walkie Talkie 5 (SFX)
		-- Police Radio Dispatcher Many Officers 28 (SFX)
		{ id = 9117798635, volume = 1.8, from = 0.54, to = 1.48, delay = 0.3 },
	},
	seconds = 1.3,
} :: Sounds.Profile
Interface.money = {
	layers = {
		{ id = 9113728756, volume = 0.6, from = 0, to = 0.66 }, -- Cash Register 5 (SFX)
	},
	seconds = 0.75,
} :: Sounds.Profile
Interface.notice = {
	layers = {
		{ id = 9113399926, volume = 1.6, from = 0, to = 0.1 }, -- Beeps Simple Multiple Variations 5 (SFX)
		-- Beeps Simple Multiple Variations 5 (SFX)
		{ id = 9113399926, volume = 1.6, pitch = 1.3, from = 0, to = 0.1, delay = 0.12 },
	},
	seconds = 0.25,
	jitter = 0,
} :: Sounds.Profile

-- Calls.
Interface.ring = {
	id = 9117306635, -- Phone Ring Electronic Soft 4 (SFX)
	volume = 2,
	from = 0.12,
} :: Sounds.Loop
Interface.ringBack = {
	id = 9113752437, -- Cell Phone Ring Through Receiver 5 (SFX)
	volume = 1.2,
} :: Sounds.Loop
Interface.callConnect = {
	layers = {
		{ id = 9113880400, volume = 3, from = 0, to = 0.16 }, -- Computer Keyboard Beep 1 (SFX)
		{ id = 9113880400, volume = 3, pitch = 1.4, from = 0, to = 0.16, delay = 0.14 }, -- the same, higher
	},
	seconds = 0.35,
	jitter = 0,
} :: Sounds.Profile
Interface.callEnd = {
	layers = {
		{ id = 9113400139, volume = 2, pitch = 0.8, from = 0, to = 0.08 }, -- Beeps Simple Multiple Variations 8 (SFX)
		-- Beeps Simple Multiple Variations 8 (SFX)
		{ id = 9113400139, volume = 2, pitch = 0.6, from = 0, to = 0.08, delay = 0.18 },
	},
	seconds = 0.4,
	jitter = 0,
} :: Sounds.Profile

-- Apps.
Interface.camera = {
	layers = {
		{ id = 9117733988, volume = 0.8, from = 0.04, to = 1.7 }, -- Polaroid Camera 2 (SFX)
	},
	seconds = 1.75,
} :: Sounds.Profile
Interface.marker = {
	layers = {
		-- Computer Beeps And Tones Synth Hits Bright 1 (SFX)
		{ id = 9113867159, volume = 2.4, pitch = 1.4, from = 0, to = 0.18 },
	},
	seconds = 0.2,
	jitter = 0,
} :: Sounds.Profile
Interface.markerOff = {
	layers = {
		-- Computer Beeps And Tones Synth Hits Bright 1 (SFX)
		{ id = 9113867159, volume = 1.8, pitch = 0.85, from = 0, to = 0.18 },
	},
	seconds = 0.3,
	jitter = 0,
} :: Sounds.Profile
Interface.arrived = {
	layers = {
		{ id = 9114301680, volume = 1.6, pitch = 1.15, from = 0.14, to = 0.9 }, -- Elevator Bell Synth Chimes 3 (SFX)
	},
	seconds = 0.75,
	jitter = 0,
} :: Sounds.Profile
Interface.transfer = {
	layers = {
		{ id = 9113867368, volume = 1.3, from = 0, to = 0.32 }, -- Computer Beeps And Tones Synth Hits Bright 6 (SFX)
		{ id = 9113726390, volume = 2.2, from = 0, to = 0.1, delay = 0.2 }, -- Cash Drop 3 (SFX)
	},
	seconds = 0.4,
} :: Sounds.Profile
Interface.copying = {
	layers = {
		{ id = 9113880475, volume = 2.4, from = 0, to = 0.14 }, -- Computer Keyboard Beep 3 (SFX)
	},
	seconds = 0.2,
	jitter = 0,
} :: Sounds.Profile
Interface.copied = {
	layers = {
		{ id = 9126155704, volume = 4.5, from = 0, to = 1.74 }, -- Varied Tones And Pitches Computer Beeps Tuni (SFX)
	},
	seconds = 1.8,
	jitter = 0,
} :: Sounds.Profile

-- The item wheel.
Interface.wheelOpen = {
	layers = {
		{ id = 9119690055, volume = 1.8, pitch = 1.25, from = 0.16, to = 0.6 }, -- Swish 6 (SFX)
	},
	seconds = 0.45,
} :: Sounds.Profile
Interface.wheelClose = {
	layers = {
		{ id = 9119690055, volume = 1.1, pitch = 0.9, from = 0.16, to = 0.6 }, -- Swish 6 (SFX)
	},
	seconds = 0.55,
} :: Sounds.Profile
Interface.wheelTick = {
	layers = {
		{ id = 9118138194, volume = 0.55, pitch = 1.6, from = 0, to = 0.08 }, -- Relay Clicks 5 (SFX)
	},
	seconds = 0.1,
	voices = 3,
} :: Sounds.Profile
Interface.pickUp = {
	layers = {
		{ id = 9116642150, volume = 1.9, from = 0.06, to = 0.24 }, -- Metal Handling 4 (SFX)
	},
	seconds = 0.25,
} :: Sounds.Profile
Interface.putDown = {
	layers = {
		{ id = 9116642150, volume = 2.2, pitch = 0.75, from = 0.06, to = 0.24 }, -- Metal Handling 4 (SFX)
	},
	seconds = 0.3,
} :: Sounds.Profile
Interface.drop = {
	layers = {
		{ id = 9114700558, volume = 0.6, pitch = 1.1, from = 0.1, to = 0.45 }, -- Gun Drop 1 (SFX)
	},
	seconds = 0.4,
} :: Sounds.Profile

-- Counters, shops and the armory.
Interface.shopOpen = {
	layers = {
		{ id = 9119643158, volume = 3, from = 0, to = 2 }, -- Store Entry Bell 3 (SFX)
	},
	seconds = 2.05,
} :: Sounds.Profile
Interface.shopClose = {
	layers = {
		{ id = 9119690055, volume = 1, pitch = 0.75, from = 0.16, to = 0.6 }, -- Swish 6 (SFX)
	},
	seconds = 0.65,
} :: Sounds.Profile
Interface.lockerOpen = {
	layers = {
		{ id = 9116742928, volume = 2, from = 0.2, to = 1.6 }, -- Metal Lockers 5 (SFX)
	},
	seconds = 1.5,
} :: Sounds.Profile
Interface.buy = {
	layers = {
		{ id = 9113728042, volume = 0.7, from = 1.2, to = 1.76 }, -- Cash Register 1 (SFX)
	},
	seconds = 0.7,
} :: Sounds.Profile
Interface.denied = {
	layers = {
		{ id = 9113087384, volume = 1.8, pitch = 0.8, from = 0.4, to = 0.75 }, -- Alarm Buzzer 5 (SFX)
	},
	seconds = 0.5,
	jitter = 0,
	voices = 1,
} :: Sounds.Profile
Interface.equip = {
	layers = {
		{ id = 9113104176, volume = 0.8, from = 0.3, to = 0.45 }, -- Ammo Magazine 1 (SFX)
	},
	seconds = 0.5,
} :: Sounds.Profile
Interface.cloth = {
	layers = {
		{ id = 9120205039, volume = 4.5, pitch = 1.15, from = 0.32, to = 1.1 }, -- Towel Movement 2 (SFX)
		{ id = 9113250877, volume = 1.8, from = 0.02, to = 0.8 }, -- Bag Grab Quick 3 (SFX)
	},
	seconds = 0.85,
} :: Sounds.Profile
Interface.armor = {
	layers = {
		{ id = 9113422436, volume = 2.8, from = 0.24, to = 1.02 }, -- Belt Buckle Handle 1 (SFX)
		{ id = 9120205039, volume = 3.5, from = 0.32, to = 0.9 }, -- Towel Movement 2 (SFX)
	},
	seconds = 0.85,
} :: Sounds.Profile
Interface.scissors = {
	layers = {
		{ id = 9125399390, volume = 6, from = 0, to = 0.14 }, -- Blueprint Shears Large Scissors Short Snaps (SFX)
		{ id = 9125399390, volume = 5, pitch = 1.1, from = 0, to = 0.14, delay = 0.24 }, -- the same again
	},
	seconds = 0.45,
} :: Sounds.Profile
Interface.keys = {
	layers = {
		{ id = 9116170825, volume = 5, from = 0, to = 0.8 }, -- Keys Grab Set Down 14 (SFX)
	},
	seconds = 0.85,
} :: Sounds.Profile

-- The mod shop.
Interface.preview = {
	layers = {
		{ id = 9116322127, volume = 2.4, from = 0, to = 0.1 }, -- Locking Wrench 20 (SFX)
	},
	seconds = 0.15,
	voices = 2,
} :: Sounds.Profile
Interface.spray = {
	layers = {
		{ id = 9114437277, volume = 1.4, pitch = 1.2, from = 0, to = 0.8 }, -- Fire Extinguisher 2 (SFX)
		{ id = 9114437277, volume = 1.2, pitch = 1.3, from = 0, to = 1.2, delay = 0.8 }, -- the same, a second coat
	},
	seconds = 1.8,
} :: Sounds.Profile
Interface.wheels = {
	layers = {
		{ id = 9113078567, volume = 5.5, from = 0.52, to = 2.32 }, -- Air Wrench 2 (SFX)
	},
	seconds = 1.85,
} :: Sounds.Profile
Interface.tune = {
	layers = {
		{ id = 9118045851, volume = 3, from = 0.18, to = 1.6 }, -- Ratchet Wrench Gear Winding 10 (SFX)
		{ id = 9117696786, volume = 3.5, from = 0.26, to = 1.5, delay = 1 }, -- Pneumatic Drill Short On Off 2 (SFX)
	},
	seconds = 2.3,
} :: Sounds.Profile
Interface.repair = {
	layers = {
		{ id = 9113070913, volume = 2.6, from = 0.34, to = 1.6 }, -- Air Hammer 1 (SFX)
		{ id = 9118045838, volume = 5, from = 0.16, to = 1.3, delay = 1.1 }, -- Ratchet Wrench Gear Winding 9 (SFX)
	},
	seconds = 2.3,
} :: Sounds.Profile

-- Hold-E and key prompts.
Interface.promptShow = {
	layers = {
		{ id = 9118138693, volume = 0.55, pitch = 1.8, from = 0, to = 0.1 }, -- Relay Clicks 15 (SFX)
	},
	seconds = 0.15,
	voices = 2,
} :: Sounds.Profile
Interface.promptPress = {
	layers = {
		{ id = 9118138684, volume = 1.4, from = 0, to = 0.1 }, -- Relay Clicks 14 (SFX)
	},
	seconds = 0.15,
} :: Sounds.Profile
Interface.hold = {
	id = 9118045862, -- Ratchet Wrench Gear Winding 8 (SFX)
	volume = 1.6,
	pitch = 1.2,
	from = 0.14,
	to = 3.6,
} :: Sounds.Loop
Interface.holdDone = {
	layers = {
		{ id = 9116728377, volume = 1.4, from = 0, to = 0.4 }, -- Metal Latches 1 (SFX)
	},
	seconds = 0.45,
} :: Sounds.Profile

-- Safehouse doors and windows, heard where they are.
Interface.doorOpen = {
	layers = {
		{ id = 9114433195, volume = 1.8, from = 0.22, to = 0.6 }, -- Fire Door Latch Open And Close 2 (SFX)
		-- Wood Strain Stress Metal Creaking Squeaking (SFX)
		{ id = 9126282061, volume = 0.9, pitch = 1.5, from = 0.7, to = 1.4, delay = 0.08 },
	},
	seconds = 0.6,
	reach = "near",
} :: Sounds.Profile
Interface.doorClose = {
	layers = {
		-- Wood Strain Stress Metal Creaking Squeaking (SFX)
		{ id = 9126282061, volume = 0.8, pitch = 1.6, from = 1.6, to = 2.2 },
		-- Wood Drops Impacts On Garage Door Clattering (SFX)
		{ id = 9126253532, volume = 2.6, pitch = 0.8, from = 0, to = 0.12, delay = 0.42 },
		-- Fire Door Latch Open And Close 8 (SFX)
		{ id = 9114433556, volume = 3.5, from = 0.1, to = 0.86, delay = 0.44 },
	},
	seconds = 1.25,
	reach = "near",
} :: Sounds.Profile
Interface.lock = {
	layers = {
		{ id = 9116728376, volume = 2.4, pitch = 1.1, from = 0, to = 0.5 }, -- Metal Latches 2 (SFX)
	},
	seconds = 0.55,
	reach = "near",
} :: Sounds.Profile
Interface.unlock = {
	layers = {
		{ id = 9116728376, volume = 2, pitch = 0.85, from = 0, to = 0.5 }, -- Metal Latches 2 (SFX)
		{ id = 9114433371, volume = 3, from = 0.1, to = 0.3, delay = 0.2 }, -- Fire Door Latch Open And Close 3 (SFX)
	},
	seconds = 0.65,
	reach = "near",
} :: Sounds.Profile
Interface.shatter = {
	layers = {
		{ id = 9114591515, volume = 1.1, from = 1.06, to = 1.9 }, -- Glass Breaks 2 (SFX)
		{ id = 9114591552, volume = 1.5, from = 1.46, to = 2.8, delay = 0.05 }, -- Glass Breaks 3 (SFX)
	},
	seconds = 1.5,
	reach = "street",
	jitter = 0.08,
} :: Sounds.Profile
Interface.mend = {
	layers = {
		{ id = 9114614373, volume = 3, from = 0.02, to = 0.16 }, -- Glass Slide 8 (SFX)
		{ id = 9114596112, volume = 2, pitch = 0.9, from = 0.16, to = 0.3, delay = 0.25 }, -- Glass Clinks 11 (SFX)
	},
	seconds = 0.5,
	reach = "near",
} :: Sounds.Profile

-- Garage shutters.
Interface.shutter = {
	id = 9119208088, -- Sliding Metal Door 1 (SFX)
	volume = 2.4,
	pitch = 1.25,
	from = 1.2,
	to = 4.6,
	reach = "street",
} :: Sounds.Loop
Interface.shutterShut = {
	layers = {
		{ id = 9116632786, volume = 0.9, pitch = 0.7, from = 0.02, to = 0.6 }, -- Metal Gate Slam 2 (SFX)
	},
	seconds = 0.9,
	reach = "street",
} :: Sounds.Profile
Interface.shutterOpen = {
	layers = {
		{ id = 9116632772, volume = 1, pitch = 0.8, from = 0.02, to = 0.3 }, -- Metal Gate Slam 1 (SFX)
	},
	seconds = 0.4,
	reach = "street",
} :: Sounds.Profile

-- Cars with a price on them, and police duty.
Interface.priceTag = {
	layers = {
		-- Door Chime Various Two Three Note Melodies 1 (SFX)
		{ id = 9125493268, volume = 2.2, pitch = 1.2, from = 0.1, to = 1.55 },
	},
	seconds = 1.3,
	reach = "near",
	jitter = 0,
} :: Sounds.Profile
Interface.claimed = {
	layers = {
		{ id = 9113728042, volume = 1.5, from = 1.2, to = 1.76 }, -- Cash Register 1 (SFX)
		{ id = 9116170825, volume = 5, from = 0, to = 0.8, delay = 0.6 }, -- Keys Grab Set Down 14 (SFX)
	},
	seconds = 1.45,
	reach = "near",
} :: Sounds.Profile
Interface.sold = {
	layers = {
		{ id = 9113728639, volume = 1.5, from = 0, to = 1.12 }, -- Cash Register 2 (SFX)
		{ id = 9113726620, volume = 1.6, from = 0.16, to = 0.45, delay = 0.55 }, -- Cash Drop 7 (SFX)
	},
	seconds = 1.2,
	reach = "near",
} :: Sounds.Profile
Interface.dutyOn = {
	layers = {
		{ id = 9120456245, volume = 3.5, from = 0.74, to = 1.52 }, -- Walkie Talkie 2 (SFX)
		-- Police Radio Dispatcher Many Officers 2 (SFX)
		{ id = 9117796078, volume = 2.4, from = 0.52, to = 2.08, delay = 0.5 },
	},
	seconds = 2.15,
} :: Sounds.Profile
Interface.dutyOff = {
	layers = {
		{ id = 9120458059, volume = 2.6, from = 0.64, to = 1.1 }, -- Walkie Talkie 5 (SFX)
		-- Beeps Simple Multiple Variations 8 (SFX)
		{ id = 9113400139, volume = 1.6, pitch = 0.7, from = 0, to = 0.08, delay = 0.45 },
	},
	seconds = 0.65,
} :: Sounds.Profile

-- Money going up and down, for the HUD.
Interface.moneyUp = {
	layers = {
		{ id = 9113726512, volume = 0.55, from = 0.02, to = 0.12 }, -- Cash Drop 6 (SFX)
		{ id = 9113726379, volume = 0.6, from = 0, to = 0.28, delay = 0.09 }, -- Cash Drop 1 (SFX)
	},
	seconds = 0.4,
} :: Sounds.Profile
Interface.moneyDown = {
	layers = {
		{ id = 9113726510, volume = 0.9, pitch = 0.85, from = 0.08, to = 0.34 }, -- Cash Drop 4 (SFX)
	},
	seconds = 0.35,
} :: Sounds.Profile

return Interface
