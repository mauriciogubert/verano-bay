--!strict
--[[
	DataService: loads and saves player profiles with ProfileStore.

	ProfileStore API used (read from the header of ServerScriptService.ServerPackages.ProfileStore,
	loleris's official module, Creator Store asset 109379033046155). Only these names are used:
		ProfileStore.New(store_name, template)                       -- create the store
		store:StartSessionAsync(profile_key, { Cancel = fn -> bool }) -- start a session with a cancel condition; Profile or nil
		profile:AddUserId(user_id)                                    -- add a user ID (GDPR)
		profile:Reconcile()                                           -- fill missing keys from the template
		profile.OnSessionEnd:Connect(fn)                              -- session-end event
		profile:EndSession()                                          -- end a session
		profile.Data                                                  -- the saved table
		ProfileStore.IsClosing                                        -- true once the server is shutting down

	In an unpublished place, or with Studio API access off, ProfileStore prints
	"Roblox API services unavailable - data will not be saved" and uses its mock store.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore: any = require(ServerScriptService.ServerPackages.ProfileStore)

local Shared = ReplicatedStorage.Shared
local DataConfig = require(Shared.Config.Data)
local DefaultData = require(Shared.Logic.DefaultData)
local MigrationSteps = require(Shared.Logic.MigrationSteps)
local Migrations = require(Shared.Logic.Migrations)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

local KICK_OUT_OF_DATE = "This server is out of date. Please rejoin."
local KICK_STOLEN = "Your save was opened somewhere else. Please rejoin."
local KICK_LOAD_FAILED = "We couldn't load your save. Please rejoin."

local DataService = {}

-- Fires (player: Player, data: Types.SaveData) once a player's save is ready.
DataService.Loaded = Signal.new()

local store: any = nil
local profiles: { [Player]: any } = {}
local expectedEnd: { [Player]: boolean } = {}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function isInGame(player: Player): boolean
	return player.Parent == Players
end

local function kick(player: Player, message: string)
	if isInGame(player) then
		player:Kick(message)
	end
end

-- Ends a live session we chose to end, so OnSessionEnd (connected, and it clears the flag) doesn't
-- treat it as stolen. Early exits before OnSessionEnd is connected call profile:EndSession() directly.
local function endExpected(player: Player, profile: any)
	expectedEnd[player] = true
	profile:EndSession()
end

local function loadPlayer(player: Player)
	local started = os.clock()

	local okStart, profileOrErr = pcall(function()
		return store:StartSessionAsync(tostring(player.UserId), {
			Cancel = function(): boolean
				return not isInGame(player) or os.clock() - started > DataConfig.loadTimeoutSeconds
			end,
		})
	end)
	if not okStart then
		warn(`[Data] session start failed for {player.Name}: {profileOrErr}`)
		kick(player, KICK_LOAD_FAILED)
		return
	end

	local profile = profileOrErr
	if profile == nil then
		-- Cancelled because the player left, timed out, or the server is closing.
		if isInGame(player) and not ProfileStore.IsClosing then
			warn(`[Data] no session for {player.Name} after {math.round(os.clock() - started)} s`)
			kick(player, KICK_LOAD_FAILED)
		end
		return
	end

	if not isInGame(player) then
		-- Left while the session was starting: end it without firing Loaded.
		profile:EndSession()
		return
	end

	-- Migrate a copy, so a failed or refused migration leaves the save untouched.
	local copy = deepCopy(profile.Data)
	local okRun, migrated, reason = pcall(Migrations.migrate, copy, MigrationSteps, DataConfig.schemaVersion)
	if not okRun then
		warn(`[Data] migration error for {player.Name}: {migrated}`)
		profile:EndSession()
		kick(player, KICK_LOAD_FAILED)
		return
	end
	if not migrated then
		warn(`[Data] cannot migrate {player.Name}: {reason}`)
		profile:EndSession()
		kick(player, KICK_OUT_OF_DATE)
		return
	end

	local okSetup, setupErr = pcall(function()
		profile.Data = copy
		profile:AddUserId(player.UserId)
		profile:Reconcile()
		DefaultData.initNew(profile.Data, os.time(), HttpService:GenerateGUID(false))
	end)
	if not okSetup then
		warn(`[Data] setup error for {player.Name}: {setupErr}`)
		profile:EndSession()
		kick(player, KICK_LOAD_FAILED)
		return
	end

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		local wasExpected = expectedEnd[player] == true
		expectedEnd[player] = nil
		if not wasExpected and not ProfileStore.IsClosing then
			kick(player, KICK_STOLEN)
		end
	end)

	profiles[player] = profile
	local data: Types.SaveData = profile.Data
	print(`[Data] loaded {player.Name} v{data.version} cash={data.cash}`)

	local okFire, fireErr = pcall(DataService.Loaded.Fire, DataService.Loaded, player, data)
	if not okFire then
		warn(`[Data] Loaded listener failed for {player.Name}: {fireErr}`)
	end
end

function DataService:GetData(player: Player): Types.SaveData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Studio-only: ends the session as if another server took it (the session-stolen check).
function DataService:_endSessionForTest(player: Player)
	if not RunService:IsStudio() then
		error("[Data] _endSessionForTest is Studio-only")
	end
	local profile = profiles[player]
	if profile == nil then
		error(`[Data] no session for {player.Name}`)
	end
	profile:EndSession()
end

function DataService:Init()
	store = ProfileStore.New(DataConfig.storeName, DefaultData.template())

	-- Studio's command bar gets its own copy of every module, so the live session is
	-- reached through this instance: ServerScriptService.Server.DebugEndSession:Fire(player)
	if RunService:IsStudio() then
		local hook = Instance.new("BindableEvent")
		hook.Name = "DebugEndSession"
		hook.Event:Connect(function(player: Player)
			DataService:_endSessionForTest(player)
		end)
		hook.Parent = ServerScriptService:WaitForChild("Server")
	end
end

function DataService:Start()
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(loadPlayer, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local profile = profiles[player]
		profiles[player] = nil
		if profile ~= nil then
			endExpected(player, profile)
		end
	end)
end

return DataService
