--!strict
-- One function per schema bump: steps[v] upgrades a version-v save to v + 1.
-- Schema version 1 has no steps. Each new step needs a Lune test that upgrades a sample old save.

local steps: { [number]: (data: { [string]: any }) -> () } = {}

return steps
