--!strict
-- Client: the one place game text goes, the line at the bottom centre of the screen (drawn by CaptionController).
-- Notices, instructions, the handler's lines, "wasted" countdowns: all of them, one at a time.

local CaptionQueue = require(script.Parent.Parent.Logic.CaptionQueue)

local Caption = {}

local queue = CaptionQueue.new()

function Caption.say(text: string, seconds: number?, urgent: boolean?)
	queue:say(text, os.clock(), seconds, urgent)
end

-- A line that stays (a countdown); nil takes it back.
function Caption.hold(key: string, text: string?, rank: number?)
	queue:hold(key, text, rank)
end

function Caption.clear()
	queue:clear()
end

function Caption.current(): string?
	return queue:step(os.clock())
end

return Caption
