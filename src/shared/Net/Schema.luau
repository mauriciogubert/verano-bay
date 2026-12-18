--!strict
-- Validates the arguments of a client-to-server remote call against a list of rules.
-- Pure module: runs in Roblox and in Lune.

export type Rule = {
	type: "number" | "string" | "boolean" | "Instance" | "Vector3" | "CFrame" | "EnumItem",
	optional: boolean?,
	min: number?, -- numbers only
	max: number?, -- numbers only
	integer: boolean?, -- numbers only
	maxLen: number?, -- strings only, in bytes; default 200
}

local DEFAULT_MAX_LEN = 200

-- "NaN" or "infinite" for the first bad value (all NaN checks before infinity checks), else nil.
local function nonFinite(values: { number }): string?
	for _, n in values do
		if n ~= n then
			return "NaN"
		end
	end
	for _, n in values do
		if n == math.huge or n == -math.huge then
			return "infinite"
		end
	end
	return nil
end

local Schema = {}

-- Callers pass argCount = select("#", ...) so trailing nils still count.
-- Check order: argument count, missing, type, NaN, infinite, integer, min, max, UTF-8, length.
-- Vector3 and CFrame values get the NaN and infinite checks on every component.
function Schema.validate(rules: { Rule }, args: { any }, argCount: number): (boolean, string?)
	if argCount > #rules then
		return false, `too many arguments (got {argCount}, max {#rules})`
	end

	for i, rule in rules do
		local v = args[i]

		if v == nil then
			if rule.optional then
				continue
			end
			return false, `arg {i}: missing`
		end

		local actual = typeof(v)
		if actual ~= rule.type then
			return false, `arg {i}: expected {rule.type}, got {actual}`
		end

		if rule.type == "number" then
			local n = v :: number
			local bad = nonFinite({ n })
			if bad then
				return false, `arg {i}: {bad}`
			end
			if rule.integer and math.floor(n) ~= n then
				return false, `arg {i}: not an integer`
			end
			if rule.min ~= nil and n < rule.min then
				return false, `arg {i}: below min {rule.min}`
			end
			if rule.max ~= nil and n > rule.max then
				return false, `arg {i}: above max {rule.max}`
			end
		elseif rule.type == "Vector3" then
			local vector = v :: Vector3
			local bad = nonFinite({ vector.X, vector.Y, vector.Z })
			if bad then
				return false, `arg {i}: {bad}`
			end
		elseif rule.type == "CFrame" then
			local bad = nonFinite({ (v :: CFrame):GetComponents() })
			if bad then
				return false, `arg {i}: {bad}`
			end
		elseif rule.type == "string" then
			local s = v :: string
			if utf8.len(s) == nil then
				return false, `arg {i}: invalid UTF-8`
			end
			local maxLen = rule.maxLen or DEFAULT_MAX_LEN
			if #s > maxLen then
				return false, `arg {i}: too long ({#s} > {maxLen})`
			end
		end
	end

	return true, nil
end

return Schema
