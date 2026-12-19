--!strict
-- Small synchronous signal. Handlers run in connect order over a snapshot taken
-- when Fire starts; a connection disconnected before its turn is skipped. Every
-- handler runs even if an earlier one errors; then Fire raises the first error.

export type Connection = {
	connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal = {
	Connect: (self: Signal, fn: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	DisconnectAll: (self: Signal) -> (),
}

type Entry = { connection: Connection, fn: (...any) -> () }

local Signal = {}

function Signal.new(): Signal
	local entries: { Entry } = {}
	local signal = {} :: Signal

	function signal:Connect(fn: (...any) -> ()): Connection
		local connection = { connected = true } :: Connection
		local entry: Entry = { connection = connection, fn = fn }

		function connection.Disconnect(_: Connection)
			if not connection.connected then
				return
			end
			connection.connected = false
			local index = table.find(entries, entry)
			if index then
				table.remove(entries, index)
			end
		end

		table.insert(entries, entry)
		return connection
	end

	function signal:Fire(...: any)
		local snapshot = table.clone(entries)
		local firstError: any = nil
		local hasError = false
		for _, entry in snapshot do
			if entry.connection.connected then
				local ok, err = pcall(entry.fn, ...)
				if not ok and not hasError then
					hasError = true
					firstError = err
				end
			end
		end
		if hasError then
			error(firstError, 0)
		end
	end

	function signal:DisconnectAll()
		for _, entry in entries do
			entry.connection.connected = false
		end
		table.clear(entries)
	end

	return signal
end

return Signal
