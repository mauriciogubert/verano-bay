--!strict
-- The only way game code talks across the network.
-- Server: every client-to-server call is rate limited per player, then schema-checked,
-- before its handler runs. Rejections fire Net.rejected and warn.
-- Remote names, directions and rules live in ./Remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RateLimiter = require("./RateLimiter")
local Remotes = require("./Remotes")
local Schema = require("./Schema")
local Signal = require("../Util/Signal")

local FOLDER_NAME = "Remotes"
local CLIENT_WAIT_SECONDS = 10

local Net = {}

-- Fires (player: Player, name: string, reason: string) on the server when a call is rejected.
Net.rejected = Signal.new()

-- RemoteEvent or UnreliableRemoteEvent, by name. Typed any because the two classes share these methods.
local instances: { [string]: any } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}
local serverHandlers: { [string]: (player: Player, ...any) -> () } = {}
local clientHandled: { [string]: boolean } = {}

local function fail(reason: string, name: string): never
	error(`[Net] {reason}: {name}`, 3)
end

local function getDef(name: string, dir: "c2s" | "s2c"): Remotes.RemoteDef
	local def = Remotes[name]
	if def == nil then
		fail("unknown remote", name)
	end
	if def.dir ~= dir then
		fail("wrong direction", name)
	end
	return def
end

local function getInstance(name: string): any
	local remote = instances[name]
	if remote == nil then
		fail("not initialized", name)
	end
	return remote
end

local function reject(player: Player, name: string, reason: string)
	warn(`[Net] rejected {name} from {player.Name}: {reason}`)
	Net.rejected:Fire(player, name, reason)
end

local function dispatch(name: string, def: Remotes.RemoteDef, player: Player, ...: any)
	local limiter = limiters[name]
	if not limiter:allow(tostring(player.UserId), os.clock()) then
		reject(player, name, "rate limit")
		return
	end

	local ok, reason = Schema.validate(def.args or {}, { ... }, select("#", ...))
	if not ok then
		reject(player, name, reason or "invalid arguments")
		return
	end

	local handler = serverHandlers[name]
	if handler then
		handler(player, ...)
	end
end

-- Server: creates ReplicatedStorage.Remotes with one remote per def. Call once, before Loader.run.
function Net.serverInit()
	assert(RunService:IsServer(), "[Net] serverInit must run on the server")
	assert(ReplicatedStorage:FindFirstChild(FOLDER_NAME) == nil, "[Net] serverInit called twice")

	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	for name, def in Remotes do
		local remote: any = Instance.new(if def.reliable then "RemoteEvent" else "UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
		instances[name] = remote

		if def.dir == "c2s" then
			limiters[name] = RateLimiter.new(def.ratePerSec or 1, def.burst or 1)
			remote.OnServerEvent:Connect(function(player: Player, ...: any)
				dispatch(name, def, player, ...)
			end)
		else
			-- Clients must never fire server-to-client remotes. Listening also stops Roblox
			-- queueing those calls until its queue overflows.
			remote.OnServerEvent:Connect(function(player: Player)
				reject(player, name, "wrong direction")
			end)
		end
	end

	-- Parent last so clients see the complete set at once.
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player: Player)
		local key = tostring(player.UserId)
		for _, limiter in limiters do
			limiter:forget(key)
		end
	end)
end

-- Client: finds ReplicatedStorage.Remotes. Call once, before Loader.run.
function Net.clientInit()
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, CLIENT_WAIT_SECONDS)
	if folder == nil then
		error("[Net] Remotes folder missing", 2)
	end
	for name in Remotes do
		local remote = folder:WaitForChild(name, CLIENT_WAIT_SECONDS)
		if remote == nil then
			error(`[Net] remote missing: {name}`, 2)
		end
		instances[name] = remote
	end
end

-- Server: sets the one handler for a client-to-server remote. Runs only after the rate limit and schema pass.
function Net.onServerEvent(name: string, handler: (player: Player, ...any) -> ())
	getDef(name, "c2s")
	if serverHandlers[name] then
		fail("handler already set", name)
	end
	serverHandlers[name] = handler
end

-- Server: sends a server-to-client remote to one player.
function Net.fireClient(name: string, player: Player, ...: any)
	getDef(name, "s2c")
	getInstance(name):FireClient(player, ...)
end

-- Server: sends a server-to-client remote to every player.
function Net.fireAllClients(name: string, ...: any)
	getDef(name, "s2c")
	getInstance(name):FireAllClients(...)
end

-- Client: sends a client-to-server remote.
function Net.fireServer(name: string, ...: any)
	getDef(name, "c2s")
	getInstance(name):FireServer(...)
end

-- Client: sets the one handler for a server-to-client remote.
function Net.onClientEvent(name: string, handler: (...any) -> ())
	getDef(name, "s2c")
	if clientHandled[name] then
		fail("handler already set", name)
	end
	clientHandled[name] = true
	getInstance(name).OnClientEvent:Connect(handler)
end

return Net
