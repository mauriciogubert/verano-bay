--!strict
-- The garages you drive into: their shutters, what the car buyer behind the gold one pays, and how a color is named.
-- Studs, seconds, dollars. The rules are in Logic/Garage; the buildings come from tools/studio/BuildSafeGarages and
-- BuildGarages.

return {
	shutter = {
		reach = 46, -- a driven car opens it from here
		lead = 0.7, -- and this many seconds of its speed sooner
		most = 100,
		aside = 5, -- how far beside the opening still counts, right at the door
		spread = 0.3, -- and how much more per stud away from it
		foot = 13, -- somebody walking up
		seconds = 0.9, -- up or down
		linger = 1.2, -- it stays up this long once nobody needs it
	},
	stop = 2.5, -- studs/s: slower than this a car stands
	stand = 0.5, -- for this long, before anything happens to it
	lip = 4.5, -- the middle of the car has to be this far inside the marked floor

	sale = {
		base = 200,
		share = 0.03, -- of what the car is worth
		most = 250000, -- a dearer car brings no more than one of these
		work = 9000, -- what a taxi or a van counts for
		wreck = 0.5, -- of the price, for a car with nothing left
		tracked = 0.7, -- with its tracker still in
		back = 0.5, -- of what an owned car cost, on top of what a stolen one brings
	},
	-- Rico's order: the right car in the right color.
	job = { times = 2, extra = 900 },
	matchEvery = 45, -- seconds between two ordered cars put into the traffic near the player

	tagRange = 90, -- a price tag is drawn from here
	claimRange = 13,
}
