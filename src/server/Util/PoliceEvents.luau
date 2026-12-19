--!strict
-- Signals between services that would otherwise require each other in a loop.
--   strike(cop: Player, reason: string): a cop broke a police rule (GAME_PROMPT 7.5).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

return {
	strike = Signal.new(),
}
