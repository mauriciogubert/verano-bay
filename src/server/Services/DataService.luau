--!strict
--[[
	Loads, migrates and saves each player's SaveData with ProfileStore (session-locked, autosaving).

	ProfileStore 1.0.3 API used here — names checked against the package's docs/api.md:
	  ProfileStore.New(storeName, template)                  create the store
	  store:StartSessionAsync(key, { Cancel = fn })          start a session with a cancel condition
	  profile:AddUserId(userId)                              associate the UserId (GDPR erasure)
	  profile:Reconcile()                                    fill missing keys from the template
	  profile.OnSessionEnd                                   session-end event
	  profile:EndSession()                                   end the session (final save)
	  profile.Data                                           the saved table
	  ProfileStore.IsClosing                                 true while the server shuts down
	Only these names are used.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore)
local Data = require(ReplicatedStorage.Shared.Config.Data)
local DefaultData = require(ReplicatedStorage.Shared.Logic.DefaultData)
local MigrationSteps = require(ReplicatedStorage.Shared.Logic.MigrationSteps)
local Migrations = require(ReplicatedStorage.Shared.Logic.Migrations)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local KICK_OUT_OF_DATE = "This server is out of date. Please rejoin."
local KICK_SESSION_ENDED = "Your save was opened somewhere else. Please rejoin."
local KICK_LOAD_FAILED = "We couldn't load your save. Please rejoin."

local DataService = {}

-- Fires (player: Player, data: Types.SaveData) once the player's save is loaded and ready.
DataService.Loaded = Signal.new()

local store: any = nil
-- Active profiles only. An entry is removed before we end a session ourselves, so
-- OnSessionEnd can tell an expected end (player left) from an unexpected one.
local profiles: { [Player]: any } = {}

local function isInGame(player: Player): boolean
	return player.Parent == Players
end

local function loadPlayer(player: Player)
	local profile = store:StartSessionAsync(tostring(player.UserId), {
		Cancel = function()
			return not isInGame(player)
		end,
	})

	if profile == nil then
		if isInGame(player) then
			player:Kick(KICK_LOAD_FAILED)
		end
		return
	end

	-- Left while the session was starting: release it, never fire Loaded.
	if not isInGame(player) then
		profile:EndSession()
		return
	end

	local ok, err = Migrations.migrate(profile.Data, MigrationSteps, Data.schemaVersion)
	if not ok then
		warn(`[Data] could not migrate {player.Name}: {err}`)
		player:Kick(KICK_OUT_OF_DATE)
		profile:EndSession()
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	DefaultData.initNew(profile.Data, os.time(), HttpService:GenerateGUID(false))

	profile.OnSessionEnd:Connect(function()
		local unexpected = profiles[player] == profile
		profiles[player] = nil
		if unexpected and isInGame(player) and not ProfileStore.IsClosing then
			player:Kick(KICK_SESSION_ENDED)
		end
	end)

	profiles[player] = profile
	local data: Types.SaveData = profile.Data
	print(`[Data] loaded {player.Name} v{data.version} cash={data.cash}`)
	DataService.Loaded:Fire(player, data)
end

function DataService:Init()
	-- Cast: ProfileStore's generic wants a JSON-shaped type; SaveData is plain data but the checker can't prove it.
	store = ProfileStore.New(Data.storeName, DefaultData.template() :: any)
end

function DataService:Start()
	Players.PlayerAdded:Connect(loadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		local profile = profiles[player]
		profiles[player] = nil
		if profile ~= nil then
			profile:EndSession()
		end
	end)
end

-- nil until the player's save has loaded.
function DataService:GetData(player: Player): Types.SaveData?
	local profile = profiles[player]
	return if profile ~= nil then profile.Data else nil
end

-- Studio only: ends a session as if another server had taken it (Task 9 session-stolen check).
function DataService:_endSessionForTest(player: Player)
	assert(RunService:IsStudio(), "[Data] _endSessionForTest is Studio-only")
	local profile = profiles[player]
	if profile ~= nil then
		profile:EndSession()
	end
end

return DataService
