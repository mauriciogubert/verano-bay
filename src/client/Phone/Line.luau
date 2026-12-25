--!strict
-- The phone line: ringing, talking, over; and who was missed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Feed = require(script.Parent.Feed)

local Line = {}
Line.changed = Signal.new()
Line.state = "idle" -- "idle" | "ringing" | "incoming" | "talking"
Line.id = 0
Line.name = ""
Line.why = ""
Line.since = 0
Line.missed = {} :: { { id: number, name: string } }

Feed.on("call", function(p: any)
	if p.state == "over" then
		if p.why == "Missed call" then
			table.insert(Line.missed, 1, { id = p.id, name = p.name })
		end
		Line.state, Line.why = "idle", p.why or ""
		if p.name ~= "" then
			Line.name, Line.id = p.name, p.id
		end
	else
		Line.state, Line.id, Line.name, Line.why, Line.since = p.state, p.id, p.name, "", os.clock()
	end
	Line.changed:Fire()
end)

function Line.dial(id: number, name: string)
	Line.id, Line.name = id, name
	Net.fireServer("CallDial", id)
end
function Line.answer(yes: boolean)
	Net.fireServer("CallAnswer", yes)
end
function Line.hang()
	Net.fireServer("CallEnd")
end

return Line
