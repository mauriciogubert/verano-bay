--!strict
-- Service/controller lifecycle. Calls every Init in order, then every Start in
-- order, as module:Init() / module:Start(). Start must not yield; services spawn
-- their own threads. Reads clock() once before and once after each call.

export type Lifecycle = { Init: ((self: any) -> ())?, Start: ((self: any) -> ())? }
export type Entry = { name: string, module: Lifecycle }
export type Timing = { name: string, initSeconds: number, startSeconds: number }

local Loader = {}

local function call(entry: Entry, phase: "Init" | "Start", clock: () -> number): number
	local fn = entry.module[phase]
	if fn == nil then
		return 0
	end
	local before = clock()
	local ok, err = pcall(fn, entry.module)
	local after = clock()
	if not ok then
		error(`{entry.name}.{phase} failed: {err}`, 0)
	end
	return after - before
end

function Loader.run(entries: { Entry }, clock: () -> number): { Timing }
	local timings: { Timing } = {}
	for i, entry in entries do
		timings[i] = { name = entry.name, initSeconds = call(entry, "Init", clock), startSeconds = 0 }
	end
	for i, entry in entries do
		timings[i].startSeconds = call(entry, "Start", clock)
	end
	return timings
end

return Loader
