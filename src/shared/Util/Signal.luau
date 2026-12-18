--!strict
-- Minimal synchronous signal.
-- Handlers run in connect order over a snapshot taken when Fire starts.
-- A connection disconnected before its turn is skipped. Every handler runs even if
-- an earlier one errors; after all have run, Fire raises the first error.
-- Pure module: runs in Roblox and in Lune.

local Connection = {}
Connection.__index = Connection

export type Connection = typeof(setmetatable(
	{} :: { Connected: boolean, _signal: any, _fn: (...any) -> () },
	Connection
))

local Signal = {}
Signal.__index = Signal

export type Signal = typeof(setmetatable({} :: { _handlers: { Connection } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal.Connect(self: Signal, fn: (...any) -> ()): Connection
	local connection = setmetatable({ Connected = true, _signal = self, _fn = fn }, Connection)
	table.insert(self._handlers, connection)
	return connection
end

function Connection.Disconnect(self: Connection)
	if not self.Connected then
		return
	end
	self.Connected = false
	local handlers = (self._signal :: Signal)._handlers
	local index = table.find(handlers, self)
	if index then
		table.remove(handlers, index)
	end
end

function Signal.Fire(self: Signal, ...: any)
	local snapshot = table.clone(self._handlers)
	local firstError: any = nil
	for _, connection in snapshot do
		if connection.Connected then
			local ok, err = pcall(connection._fn, ...)
			if not ok and firstError == nil then
				firstError = err
			end
		end
	end
	if firstError ~= nil then
		error(firstError, 0)
	end
end

function Signal.DisconnectAll(self: Signal)
	for _, connection in self._handlers do
		connection.Connected = false
	end
	table.clear(self._handlers)
end

return Signal
