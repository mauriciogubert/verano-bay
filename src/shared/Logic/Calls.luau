--!strict
-- Who is on the phone with whom. One call each; it rings, is answered or is missed. Players are named by UserId.

export type Call = { a: number, b: number, talking: boolean, at: number }
export type Board = { of: { [number]: Call } }

local Calls = {}

function Calls.new(): Board
	return { of = {} }
end

-- a rings b. Returns why not, or nil.
function Calls.dial(board: Board, a: number, b: number, now: number): string?
	if a == b then
		return "That's you"
	elseif board.of[a] then
		return "You're already on the phone"
	elseif board.of[b] then
		return "The line is busy"
	end
	local call: Call = { a = a, b = b, talking = false, at = now }
	board.of[a], board.of[b] = call, call
	return nil
end

function Calls.other(call: Call, who: number): number
	return if call.a == who then call.b else call.a
end

-- The one who was rung picks up. Returns the caller.
function Calls.answer(board: Board, b: number, now: number): number?
	local call = board.of[b]
	if call == nil or call.talking or call.b ~= b then
		return nil
	end
	call.talking, call.at = true, now
	return call.a
end

-- Either side ends it (or never answers). Returns the call that was.
function Calls.hang(board: Board, who: number): Call?
	local call = board.of[who]
	if call then
		board.of[call.a], board.of[call.b] = nil, nil
	end
	return call
end

-- Calls that rang too long are over; the list of them.
function Calls.expire(board: Board, now: number, ring: number): { Call }
	local over: { Call } = {}
	for who, call in board.of do
		if who == call.a and not call.talking and now - call.at >= ring then
			table.insert(over, call)
		end
	end
	for _, call in over do
		Calls.hang(board, call.a)
	end
	return over
end

function Calls.with(board: Board, who: number): number?
	local call = board.of[who]
	return if call and call.talking then Calls.other(call, who) else nil
end

-- Whether what `from` says reaches `to`, `distance` studs away (nil: one of them is nowhere).
function Calls.hears(board: Board, from: number, to: number, distance: number?, range: number): boolean
	return from == to or Calls.with(board, from) == to or (distance ~= nil and distance <= range)
end

return Calls
