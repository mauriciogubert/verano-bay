--!strict
-- What the one line of text at the bottom of the screen says, pure. Lines wait for each other; a line gives way a
-- little earlier when others wait. Held lines (countdowns) show whenever nothing else does.

export type Line = { text: string, seconds: number, urgent: boolean }

local CaptionQueue = {}
CaptionQueue.__index = CaptionQueue

local MOST = 4 -- lines waiting
local LEAST = 1.7 -- seconds a line keeps when others wait
local LEAST_URGENT = 0.7 -- and before an urgent one

export type Queue = typeof(setmetatable(
	{} :: {
		waiting: { Line },
		current: Line?,
		since: number,
		held: { [string]: { text: string, rank: number } },
	},
	CaptionQueue
))

function CaptionQueue.new(): Queue
	return setmetatable({ waiting = {}, current = nil, since = 0, held = {} }, CaptionQueue) :: any
end

-- Time to read a line.
function CaptionQueue.seconds(text: string): number
	return math.clamp(1.6 + #text * 0.055, 2.4, 6.5)
end

function CaptionQueue.say(self: Queue, text: string, now: number, seconds: number?, urgent: boolean?)
	if text == "" then
		return
	end
	local line = { text = text, seconds = seconds or CaptionQueue.seconds(text), urgent = urgent == true }
	local current = self.current
	if current ~= nil and current.text == text then
		self.since = now
		return
	end
	for _, other in self.waiting do
		if other.text == text then
			return
		end
	end
	if line.urgent then
		table.insert(self.waiting, 1, line)
	else
		table.insert(self.waiting, line)
	end
	while #self.waiting > MOST do
		local drop = 1
		for i, other in self.waiting do
			if not other.urgent then
				drop = i
				break
			end
		end
		table.remove(self.waiting, drop)
	end
end

-- A line that stays until it is taken back (text = nil). The highest rank shows.
function CaptionQueue.hold(self: Queue, key: string, text: string?, rank: number?)
	self.held[key] = if text ~= nil then { text = text, rank = rank or 0 } else nil
end

function CaptionQueue.clear(self: Queue)
	table.clear(self.waiting)
	self.current = nil
end

-- The text to show now, or nil.
function CaptionQueue.step(self: Queue, now: number): string?
	local current = self.current
	local nextLine = self.waiting[1]
	if current ~= nil then
		local age = now - self.since
		local least = if nextLine == nil then current.seconds elseif nextLine.urgent then LEAST_URGENT else LEAST
		if age >= math.min(least, current.seconds) then
			current = nil
		end
	end
	if current == nil and nextLine ~= nil then
		current = table.remove(self.waiting, 1)
		self.since = now
	end
	self.current = current
	if current ~= nil then
		return current.text
	end
	local best: { text: string, rank: number }? = nil
	for _, line in self.held do
		if best == nil or line.rank > best.rank then
			best = line
		end
	end
	return if best ~= nil then best.text else nil
end

return CaptionQueue
