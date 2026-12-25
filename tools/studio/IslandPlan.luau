--!strict
-- The island plan for the studio tools in this folder. The plan itself is src/shared/Config/Island.luau
-- (ReplicatedStorage.Shared.Config.Island), shared with the game so the minimap can draw the coast roads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Island = require(ReplicatedStorage.Shared.Config.Island)

export type Sample = Island.Sample

return Island
