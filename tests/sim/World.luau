--!nonstrict
-- Fake Roblox world for Lune simulation tests of engine code (Net, services, bootstraps).
-- Each World.new() is a fresh "server" or "client": a fake instance tree that mirrors
-- default.project.json, a module loader that runs the REAL source files from src/, and
-- fake services. Only the Roblox behaviour these files rely on is faked.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local World = {}

-- The engine services the simulations boot (bootServer's default).
World.PHASE0_SERVICES = { "DataService", "DebugService", "EconomyService", "PingService" }

-- A minimal signal with Connect/Fire/Wait. Handlers run synchronously, like Signal.luau.
local function newSignal()
	local signal = { _handlers = {} }
	function signal:Connect(fn)
		local connection = { Connected = true }
		function connection.Disconnect()
			connection.Connected = false
		end
		table.insert(self._handlers, { fn = fn, connection = connection })
		return connection
	end
	function signal:Fire(...)
		for _, h in table.clone(self._handlers) do
			if h.connection.Connected then
				h.fn(...)
			end
		end
	end
	function signal:Wait()
		if self.onWait then
			self.onWait()
		end
	end
	return signal
end
World.newSignal = newSignal

-- Fake instances: children are reachable as fields (like Roblox), Parent updates the tree.
local function newInstance(className: string, name: string?)
	local inst = {
		ClassName = className,
		Name = name or className,
		_children = {},
		_attrs = {},
		_attrSignals = {},
		_parent = nil,
	}
	local methods = {}
	function methods:FindFirstChild(childName)
		return self._children[childName]
	end
	function methods:WaitForChild(childName)
		return self._children[childName]
	end
	function methods:GetChildren()
		local out = {}
		for _, child in self._children do
			table.insert(out, child)
		end
		return out
	end
	function methods:IsA(class)
		return self.ClassName == class
	end
	function methods:SetAttribute(key, value)
		self._attrs[key] = value
		local signal = self._attrSignals[key]
		if signal then
			signal:Fire()
		end
	end
	function methods:GetAttribute(key)
		return self._attrs[key]
	end
	function methods:GetAttributeChangedSignal(key)
		self._attrSignals[key] = self._attrSignals[key] or newSignal()
		return self._attrSignals[key]
	end
	function methods:Destroy()
		if self._parent then
			self._parent._children[self.Name] = nil
		end
	end
	setmetatable(inst, {
		__index = function(t, key)
			if key == "Parent" then
				return rawget(t, "_parent")
			end
			local method = methods[key]
			if method then
				return method
			end
			return rawget(t, "_children")[key]
		end,
		__newindex = function(t, key, value)
			if key == "Parent" then
				local old = rawget(t, "_parent")
				if old then
					old._children[t.Name] = nil
				end
				rawset(t, "_parent", value)
				if value then
					value._children[t.Name] = t
				end
			else
				rawset(t, key, value)
			end
		end,
	})
	if className == "RemoteEvent" or className == "UnreliableRemoteEvent" then
		inst.OnServerEvent = newSignal()
		inst.OnClientEvent = newSignal()
		inst.sent = {}
		function inst.FireClient(self, player, ...)
			table.insert(self.sent, { to = player, args = { ... } })
		end
		function inst.FireAllClients(self, ...)
			table.insert(self.sent, { to = "all", args = { ... } })
		end
		function inst.FireServer(self, ...)
			table.insert(self.sent, { to = "server", args = { ... } })
		end
	elseif className == "BindableEvent" then
		inst.Event = newSignal()
		function inst.Fire(self, ...)
			self.Event:Fire(...)
		end
	end
	return inst
end
World.newInstance = newInstance

local function normalize(path: string): string
	local parts = {}
	for part in string.gmatch(path, "[^/]+") do
		if part == ".." then
			table.remove(parts)
		elseif part ~= "." then
			table.insert(parts, part)
		end
	end
	return table.concat(parts, "/")
end

local function dirOf(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or "."
end

-- Builds folders/ModuleScripts for every .luau file under dir, each node tagged with its file (and filed under it in
-- `nodes`). A folder with an init.luau is one ModuleScript that has children, as in Rojo.
local function mount(parent, dir: string, nodes: { [string]: any })
	for _, entry in fs.readDir(dir) do
		local path = `{dir}/{entry}`
		if fs.isDir(path) then
			local init = `{path}/init.luau`
			local isModule = fs.isFile(init)
			local folder = newInstance(if isModule then "ModuleScript" else "Folder", entry)
			if isModule then
				folder.__file = init
				nodes[init] = folder
			end
			folder.Parent = parent
			mount(folder, path, nodes)
		elseif entry == "init.luau" then
			continue -- its folder is the module
		elseif string.sub(entry, -5) == ".luau" and not string.find(entry, "%.server%.luau$") then
			if not string.find(entry, "%.client%.luau$") then
				local node = newInstance("ModuleScript", string.sub(entry, 1, -6))
				node.__file = path
				nodes[path] = node
				node.Parent = parent
			end
		end
	end
end

-- Fake ProfileStore 1.0.3 subset. EndSession fires OnSessionEnd synchronously and saves,
-- like the real package. Options live on World.profileStoreOptions and saves in `saved`.
local function newProfileStore(saved, options)
	local ProfileStore = { IsClosing = false }
	function ProfileStore.New(_name, template)
		local store = {}
		function store.StartSessionAsync(_self, key, params)
			if options.startDelay and options.startDelay > 0 then
				task.wait(options.startDelay)
			end
			if options.neverStarts then
				-- Keeps polling Cancel like the real store; gives up after 2 s so a test can't hang.
				local started = os.clock()
				while os.clock() - started < 2 do
					if params.Cancel and params.Cancel() then
						return nil
					end
					task.wait(0.01)
				end
				return nil
			end
			if params.Cancel and params.Cancel() and not options.ignoreCancel then
				return nil
			end
			if options.returnsNil then
				return nil
			end
			local function deepCopy(v)
				if type(v) ~= "table" then
					return v
				end
				local out = {}
				for k, x in v do
					out[k] = deepCopy(x)
				end
				return out
			end
			local profile = {
				Data = deepCopy(saved[key] or template),
				OnSessionEnd = newSignal(),
				userIds = {},
				active = true,
			}
			function profile.AddUserId(self, id)
				table.insert(self.userIds, id)
			end
			function profile.Reconcile(self)
				for k, v in template do
					if self.Data[k] == nil then
						self.Data[k] = deepCopy(v)
					end
				end
			end
			function profile.EndSession(self)
				if self.active then
					self.active = false
					saved[key] = deepCopy(self.Data)
					self.OnSessionEnd:Fire()
				end
			end
			return profile
		end
		return store
	end
	return ProfileStore
end

export type Options = {
	side: "server" | "client"?,
	studio: boolean?,
	saved: { [string]: any }?, -- persistent fake DataStore, shared across worlds to simulate restarts
	profileStore: { [string]: any }?, -- options for the fake ProfileStore
	analyticsErrors: boolean?,
	loaded: boolean?, -- client: game:IsLoaded()
	overrides: { [string]: any }?, -- file path -> module value to use instead of the real file
}

function World.new(options: Options?)
	local opts = options or {}
	local side = opts.side or "server"
	local world = { logs = {}, kicks = {}, order = {}, analytics = {}, funnels = {} }

	local function log(line)
		table.insert(world.logs, line)
	end

	-- Services
	local Players = newInstance("Players", "Players")
	Players.PlayerAdded = newSignal()
	Players.PlayerRemoving = newSignal()
	function Players.GetPlayers(self)
		local out = {}
		for _, child in self._children do
			table.insert(out, child)
		end
		return out
	end

	local nodes: { [string]: any } = {} -- file path -> its fake ModuleScript
	local ReplicatedStorage = newInstance("ReplicatedStorage", "ReplicatedStorage")
	local shared = newInstance("Folder", "Shared")
	shared.Parent = ReplicatedStorage
	mount(shared, "src/shared", nodes)

	local ServerScriptService = newInstance("ServerScriptService", "ServerScriptService")
	local server = newInstance("Folder", "Server")
	server.Parent = ServerScriptService
	mount(server, "src/server", nodes)
	local packages = newInstance("Folder", "ServerPackages")
	packages.Parent = ServerScriptService
	local psNode = newInstance("ModuleScript", "ProfileStore")
	world.saved = opts.saved or {}
	psNode.__value = newProfileStore(world.saved, opts.profileStore or {})
	psNode.Parent = packages
	world.ProfileStore = psNode.__value

	local services = {
		Players = Players,
		ReplicatedStorage = ReplicatedStorage,
		ServerScriptService = ServerScriptService,
		RunService = {
			IsServer = function()
				return side == "server"
			end,
			IsClient = function()
				return side == "client"
			end,
			IsStudio = function()
				return opts.studio ~= false
			end,
		},
		HttpService = (function()
			local n = 0
			return {
				GenerateGUID = function()
					n += 1
					return `guid-{n}`
				end,
			}
		end)(),
		AnalyticsService = {
			LogEconomyEvent = function(_self, ...)
				if opts.analyticsErrors then
					error("analytics unavailable")
				end
				table.insert(world.analytics, { ... })
			end,
			LogOnboardingFunnelStepEvent = function(_self, ...)
				table.insert(world.funnels, { "onboarding", ... })
			end,
			LogFunnelStepEvent = function(_self, ...)
				table.insert(world.funnels, { "funnel", ... })
			end,
			LogCustomEvent = function(_self, ...)
				table.insert(world.funnels, { "custom", ... })
			end,
		},
		ServerStorage = newInstance("ServerStorage", "ServerStorage"),
	}
	world.services = services
	world.Players = Players
	world.ReplicatedStorage = ReplicatedStorage
	world.ServerScriptService = ServerScriptService

	local game = { Loaded = newSignal() }
	function game.GetService(_self, name)
		return services[name] or error(`fake game has no service {name}`)
	end
	function game.IsLoaded()
		return opts.loaded ~= false
	end
	game.Loaded.onWait = function()
		table.insert(world.order, "waited for game.Loaded")
	end
	world.game = game

	-- Enum items the engine code reads: Enum.X.Y is a table with Name = "Y" for any X and Y.
	local Enum = setmetatable({}, {
		__index = function(_, enumName)
			return setmetatable({}, {
				__index = function(_, itemName)
					return { Name = itemName, EnumType = enumName }
				end,
			})
		end,
	})

	-- Module loader: one cache per world, like one Roblox server's module cache.
	local cache = {}
	local loadFile

	local function makeRequire(fromFile: string)
		return function(target)
			table.insert(world.order, "require")
			if type(target) == "string" then
				local path = normalize(dirOf(fromFile) .. "/" .. target)
				local file = if fs.isFile(path .. ".luau") then path .. ".luau" else path .. "/init.luau"
				return loadFile(file, nodes[file])
			end
			if target.__value ~= nil then
				return target.__value
			end
			if target.__file then
				return loadFile(target.__file, target)
			end
			error(`fake require: cannot resolve {tostring(target.Name)}`)
		end
	end

	local function envFor(file: string, node)
		return {
			game = game,
			script = node,
			workspace = nil,
			Enum = Enum,
			task = task,
			-- Roblox datatypes the engine and config modules use (Color3 in Config/Weapons, ...).
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			Instance = { new = newInstance },
			print = function(...)
				local parts = {}
				for _, v in { ... } do
					table.insert(parts, tostring(v))
				end
				log(table.concat(parts, " "))
			end,
			warn = function(...)
				local parts = {}
				for _, v in { ... } do
					table.insert(parts, tostring(v))
				end
				log("WARN " .. table.concat(parts, " "))
			end,
			require = makeRequire(file),
		}
	end

	function loadFile(file: string, node)
		if opts.overrides and opts.overrides[file] ~= nil then
			return opts.overrides[file]
		end
		if cache[file] == nil then
			local chunk = luau.load(fs.readFile(file), {
				debugName = file,
				environment = envFor(file, node),
				injectGlobals = true,
			})
			cache[file] = chunk()
		end
		return cache[file]
	end

	-- Requires a module by repo path, as server code would (shared cache).
	function world.require(file: string)
		local node = nil
		for _, root in { shared, server } do
			local function find(n)
				if n.__file == file then
					return n
				end
				for _, child in n._children do
					local found = find(child)
					if found then
						return found
					end
				end
				return nil
			end
			node = node or find(root)
		end
		return loadFile(file, node)
	end

	-- A SECOND module environment (like Studio's command bar): same instances, fresh module cache.
	function world.requireInFreshEnvironment(file: string)
		local saved = cache
		cache = {}
		local value = world.require(file)
		cache = saved
		return value
	end

	-- Runs a Script/LocalScript file once with this world's globals.
	function world.runScript(file: string)
		local chunk = luau.load(fs.readFile(file), {
			debugName = file,
			environment = envFor(file, { Parent = if side == "server" then server else nil }),
			injectGlobals = true,
		})
		return chunk()
	end

	function world.newPlayer(name: string, userId: number)
		local player = newInstance("Player", name)
		player.UserId = userId
		function player.Kick(self, message)
			self.kicked = message
			table.insert(world.kicks, { player = self.Name, message = message })
		end
		return player
	end

	-- Join: PlayerAdded handlers run in their own thread, as in Roblox.
	function world.join(player)
		player.Parent = Players
		task.spawn(function()
			Players.PlayerAdded:Fire(player)
		end)
	end

	-- Leave: PlayerRemoving fires while the player is still parented, then it is removed.
	function world.leave(player)
		Players.PlayerRemoving:Fire(player)
		player.Parent = nil
	end

	-- Boots the server like Main.server.luau: Net.serverInit, then Init/Start of the services.
	-- The fake world only covers what the Phase 0 engine services need, so by default only
	-- those boot (the Phase 1-4 services need Workspace, physics and the map: Studio checks).
	function world.bootServer(only: { string }?)
		local wanted = {}
		for _, name in only or World.PHASE0_SERVICES do
			wanted[name] = true
		end
		local Net = world.require("src/shared/Net/Net.luau")
		local Loader = world.require("src/shared/Util/Loader.luau")
		local entries = {}
		local names = {}
		for name in server.Services._children do
			if wanted[name] then
				table.insert(names, name)
			end
		end
		table.sort(names)
		for _, name in names do
			local node = server.Services._children[name]
			table.insert(entries, { name = name, module = loadFile(node.__file, node) })
		end
		Net.serverInit()
		Loader.run(entries, os.clock)
		world.Net = Net
		return world
	end

	function world.hasLog(line: string): boolean
		return table.find(world.logs, line) ~= nil
	end

	function world.remote(name: string)
		return ReplicatedStorage.Remotes[name]
	end

	return world
end

return World
