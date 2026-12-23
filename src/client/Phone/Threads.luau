--!strict
-- The conversations on the phone: who wrote what, what is unread. They last as long as the session.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local commas = require(ReplicatedStorage.Shared.Util.Commas)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type Message = {
	text: string,
	mine: boolean?,
	time: string,
	at: Vector3?, -- a place that comes with it
	label: string?,
	job: string?, -- or a robbery
	offer: boolean?, -- yes or no?
}
export type Thread = { id: string, name: string, icon: Art.Icon, list: { Message }, unread: number, last: number }

local WHO = {
	moss = { "Anonymous", Art.apps.handler },
	rico = { "Rico", Art.apps.jobs },
	gil = { "Gil, mechanic", Art.apps.mechanic },
	bank = { "BuckUp", Art.apps.bank },
	tow = { "Tow Bros", Art.apps.delivery },
	mom = { "Mom", Art.apps.contacts },
} :: { [string]: { any } }
local MOST = 40

local Threads = {}
Threads.changed = Signal.new() -- (id, message)

local all: { [string]: Thread } = {}

local function clock(): string
	local minutes = math.floor(Lighting.ClockTime * 60)
	local h, m = minutes // 60 % 24, minutes % 60
	return string.format("%d:%02d", if h % 12 == 0 then 12 else h % 12, m)
end

function Threads.add(id: string, text: string, extra: any?)
	local who = WHO[id]
	local t = all[id]
	if t == nil then
		t = { id = id, name = who[1], icon = who[2], list = {}, unread = 0, last = 0 }
		all[id] = t
	end
	local message: Message = { text = commas(text), time = clock() }
	for k, v in extra or {} do
		(message :: any)[k] = v
	end
	table.insert(t.list, message)
	if #t.list > MOST then
		table.remove(t.list, 1)
	end
	t.last = os.clock()
	if not message.mine then
		t.unread += 1
	end
	Threads.changed:Fire(id, message)
end

function Threads.get(id: string): Thread?
	return all[id]
end

function Threads.read(id: string)
	local t = all[id]
	if t and t.unread > 0 then
		t.unread = 0
	end
end

-- The latest first.
function Threads.all(): { Thread }
	local list = {}
	for _, t in all do
		table.insert(list, t)
	end
	table.sort(list, function(a, b)
		return a.last > b.last
	end)
	return list
end

function Threads.unread(): number
	local n = 0
	for _, t in all do
		n += t.unread
	end
	return n
end

return Threads
