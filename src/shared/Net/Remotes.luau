--!strict
-- The single list of every remote in the game. Net creates one instance per entry.
-- c2s = client to server (needs args + rate limit); s2c = server to client.
-- Pure data: runs in Roblox and in Lune.

local Schema = require("./Schema")

export type RemoteDef = {
	dir: "c2s" | "s2c",
	reliable: boolean,
	args: { Schema.Rule }?,
	ratePerSec: number?,
	burst: number?,
}

local Remotes: { [string]: RemoteDef } = {
	Ping = { dir = "c2s", reliable = true, args = { { type = "string", maxLen = 32 } }, ratePerSec = 2, burst = 4 },
	Pong = { dir = "s2c", reliable = true },
	DebugAddCash = { dir = "c2s", reliable = true, args = {}, ratePerSec = 1, burst = 2 },
}

return Remotes
