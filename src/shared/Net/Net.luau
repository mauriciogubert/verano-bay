--!strict
-- Net: the only way game code touches remotes.
-- Server: listens on every remote. A c2s message is rate-limited (key = UserId),
-- then schema-checked, before its handler runs; with no handler it is dropped.
-- A client firing an s2c remote is rejected as "wrong direction".
-- Misuse errors read "[Net] <reason>: <name>".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RateLimiter = require("./RateLimiter")
local Remotes = require("./Remotes")
local Schema = require("./Schema")
local Signal = require("../Util/Signal")

local REMOTES_FOLDER = "Remotes"
local CLIENT_WAIT_SECONDS = 10

local Net = {}

-- Fires (player: Player, name: string, reason: string) on every rejection.
Net.rejected = Signal.new()

local remotes: { [string]: any } = {} -- RemoteEvent | UnreliableRemoteEvent
local serverHandlers: { [string]: (Player, ...any) -> () } = {}
local clientHandlerSet: { [string]: boolean } = {}
local initialized = false

local function misuse(reason: string, name: string): never
	error(`[Net] {reason}: {name}`, 3)
end

local function getDef(name: string, dir: "c2s" | "s2c"): Remotes.RemoteDef
	local def = Remotes[name]
	if def == nil then
		misuse("unknown remote", name)
	end
	if def.dir ~= dir then
		misuse("wrong direction", name)
	end
	if not initialized then
		misuse("not initialized", name)
	end
	return def
end

local function reject(player: Player, name: string, reason: string)
	warn(`[Net] rejected {name} from {player.Name}: {reason}`)
	local ok, err = pcall(Net.rejected.Fire, Net.rejected, player, name, reason)
	if not ok then
		warn(`[Net] rejected listener failed: {err}`)
	end
end

-- Server ----------------------------------------------------------------------

function Net.serverInit()
	assert(RunService:IsServer(), "[Net] serverInit must run on the server")
	if initialized then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = REMOTES_FOLDER

	local limiters: { RateLimiter.RateLimiter } = {}

	for name, def in Remotes do
		local remote: any = if def.reliable then Instance.new("RemoteEvent") else Instance.new("UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote

		if def.dir == "c2s" then
			local limiter = RateLimiter.new(def.ratePerSec :: number, def.burst :: number)
			table.insert(limiters, limiter)
			local rules = def.args or {}

			remote.OnServerEvent:Connect(function(player: Player, ...: any)
				if not limiter:allow(tostring(player.UserId), os.clock()) then
					reject(player, name, "rate limit")
					return
				end
				local ok, reason = Schema.validate(rules, { ... }, select("#", ...))
				if not ok then
					reject(player, name, reason :: string)
					return
				end
				local handler = serverHandlers[name]
				if handler then
					handler(player, ...)
				end
			end)
		else
			remote.OnServerEvent:Connect(function(player: Player)
				reject(player, name, "wrong direction")
			end)
		end
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local key = tostring(player.UserId)
		for _, limiter in limiters do
			limiter:forget(key)
		end
	end)

	folder.Parent = ReplicatedStorage
	initialized = true
end

function Net.onServerEvent(name: string, handler: (player: Player, ...any) -> ())
	getDef(name, "c2s")
	if serverHandlers[name] ~= nil then
		misuse("handler already set", name)
	end
	serverHandlers[name] = handler
end

function Net.fireClient(name: string, player: Player, ...: any)
	getDef(name, "s2c")
	remotes[name]:FireClient(player, ...)
end

function Net.fireAllClients(name: string, ...: any)
	getDef(name, "s2c")
	remotes[name]:FireAllClients(...)
end

-- Client ----------------------------------------------------------------------

function Net.clientInit()
	assert(RunService:IsClient(), "[Net] clientInit must run on the client")
	if initialized then
		return
	end

	local folder = ReplicatedStorage:WaitForChild(REMOTES_FOLDER, CLIENT_WAIT_SECONDS)
	if folder == nil then
		error("[Net] Remotes folder missing")
	end

	for name in Remotes do
		local remote = (folder :: Instance):WaitForChild(name, CLIENT_WAIT_SECONDS)
		if remote == nil then
			error(`[Net] remote missing: {name}`)
		end
		remotes[name] = remote
	end

	initialized = true
end

function Net.fireServer(name: string, ...: any)
	getDef(name, "c2s")
	remotes[name]:FireServer(...)
end

function Net.onClientEvent(name: string, handler: (...any) -> ())
	getDef(name, "s2c")
	if clientHandlerSet[name] then
		misuse("handler already set", name)
	end
	clientHandlerSet[name] = true
	remotes[name].OnClientEvent:Connect(handler)
end

return Net
