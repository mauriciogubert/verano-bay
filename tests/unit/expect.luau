--!strict
-- Assertion helpers for the unit tests. tests/studio/expect.luau is the same file for the Studio runner.

local expect = {}

local function fail(label: string?, message: string): never
	if label then
		error(`{label}: {message}`, 3)
	end
	error(message, 3)
end

function expect.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		fail(label, `expected {tostring(expected)}, got {tostring(actual)}`)
	end
end

local function deepEqual(a: any, b: any, path: string): (boolean, string?)
	if type(a) ~= "table" or type(b) ~= "table" then
		if a == b or (a ~= a and b ~= b) then
			return true, nil
		end
		return false, `{path}: expected {tostring(b)}, got {tostring(a)}`
	end
	for k, v in b do
		local ok, msg = deepEqual(a[k], v, `{path}.{tostring(k)}`)
		if not ok then
			return false, msg
		end
	end
	for k in a do
		if b[k] == nil then
			return false, `{path}.{tostring(k)}: unexpected key`
		end
	end
	return true, nil
end

function expect.deepEq(actual: any, expected: any, label: string?)
	local ok, msg = deepEqual(actual, expected, "value")
	if not ok then
		fail(label, msg :: string)
	end
end

function expect.truthy(v: any, label: string?)
	if not v then
		fail(label, `expected truthy, got {tostring(v)}`)
	end
end

function expect.falsy(v: any, label: string?)
	if v then
		fail(label, `expected falsy, got {tostring(v)}`)
	end
end

function expect.errors(fn: () -> (), pattern: string?)
	local ok, err = pcall(fn)
	if ok then
		error("expected an error", 2)
	end
	if pattern ~= nil then
		local msg = tostring(err)
		if string.find(msg, pattern, 1, true) == nil then
			error(`expected error containing "{pattern}", got "{msg}"`, 2)
		end
	end
end

return expect
