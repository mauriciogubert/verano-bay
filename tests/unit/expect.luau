--!strict
-- Tiny assertion library for the Lune test runner.

local expect = {}

local function prefix(label: string?): string
	return if label then `{label}: ` else ""
end

local function show(v: any): string
	return tostring(v)
end

function expect.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{prefix(label)}expected {show(expected)}, got {show(actual)}`, 2)
	end
end

local function deepEqual(a: any, b: any, path: string): (boolean, string?)
	if type(a) ~= "table" or type(b) ~= "table" then
		if a == b then
			return true, nil
		end
		return false, `{path}: expected {show(b)}, got {show(a)}`
	end
	for k, bv in b do
		local ok, why = deepEqual(a[k], bv, `{path}.{tostring(k)}`)
		if not ok then
			return false, why
		end
	end
	for k, av in a do
		if b[k] == nil then
			return false, `{path}.{tostring(k)}: unexpected key with value {show(av)}`
		end
	end
	return true, nil
end

function expect.deepEq(actual: any, expected: any, label: string?)
	local ok, why = deepEqual(actual, expected, "value")
	if not ok then
		error(`{prefix(label)}{why}`, 2)
	end
end

function expect.truthy(v: any, label: string?)
	if not v then
		error(`{prefix(label)}expected a truthy value, got {show(v)}`, 2)
	end
end

function expect.falsy(v: any, label: string?)
	if v then
		error(`{prefix(label)}expected a falsy value, got {show(v)}`, 2)
	end
end

function expect.errors(fn: () -> (), pattern: string?)
	local ok, err = pcall(fn)
	if ok then
		error("expected an error", 2)
	end
	if pattern then
		local msg = tostring(err)
		if not string.find(msg, pattern, 1, true) then
			error(`expected error containing {show(pattern)}, got {show(msg)}`, 2)
		end
	end
end

return expect
