--!strict
-- Schema migration runner. Runs steps[v] for each version v below target, setting
-- data.version = v + 1 after each. Mutates in place (DataService passes a copy).
-- A save newer than the code is refused and left untouched.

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
	while version < target do
		local step = steps[version]
		if step == nil then
			return false, `no migration from version {version}`
		end
		step(data)
		version += 1
		data.version = version
	end
	return true, nil
end

return Migrations
