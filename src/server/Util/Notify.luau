--!strict
-- Toasts for one player or everyone (the Notify remote; HudController shows them).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local commas = require(ReplicatedStorage.Shared.Util.Commas)

local Notify = {}

export type Kind = "info" | "good" | "bad" | "heat" | "doom"

function Notify.send(player: Player, text: string, kind: Kind?)
	Net.fireClient("Notify", player, commas(text), kind or "info")
end

function Notify.all(text: string, kind: Kind?)
	Net.fireAllClients("Notify", commas(text), kind or "info")
end

return Notify
