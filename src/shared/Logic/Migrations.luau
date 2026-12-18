--!strict
-- Upgrades a save to the current schema version, one step at a time, in place.
-- steps[v] upgrades a version-v save to v + 1.

local Migrations = {}

function Migrations.migrate(
	data: { [string]: any },
	steps: { [number]: (data: { [string]: any }) -> () },
	target: number
): (boolean, string?)
	local version = data.version
	if type(version) ~= "number" then
		return false, "save has no version"
	end
	if version > target then
		return false, `save version {version} is newer than code version {target}`
	end
	while data.version < target do
		local v = data.version
		local step = steps[v]
		if step == nil then
			return false, `no migration from version {v}`
		end
		step(data)
		data.version = v + 1
	end
	return true, nil
end

return Migrations
