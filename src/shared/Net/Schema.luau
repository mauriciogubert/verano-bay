--!strict
-- Remote argument schemas. Checks run in this order: argument count, missing, type,
-- NaN, infinite, integer, min, max, UTF-8, length. maxLen counts bytes.

export type Rule = {
	type: "number" | "string" | "boolean" | "Instance" | "Vector3" | "CFrame" | "EnumItem",
	optional: boolean?,
	min: number?,
	max: number?,
	integer: boolean?, -- numbers only
	maxLen: number?, -- strings only; default 200
}

local DEFAULT_MAX_LEN = 200

local Schema = {}

local function isNaN(n: number): boolean
	return n ~= n
end

local function isInfinite(n: number): boolean
	return n == math.huge or n == -math.huge
end

-- Returns "NaN", "infinite" or nil for a list of numbers.
local function badNumbers(list: { number }): string?
	for _, n in list do
		if isNaN(n) then
			return "NaN"
		end
	end
	for _, n in list do
		if isInfinite(n) then
			return "infinite"
		end
	end
	return nil
end

function Schema.validate(rules: { Rule }, args: { any }, argCount: number): (boolean, string?)
	if argCount > #rules then
		return false, `too many arguments (got {argCount}, max {#rules})`
	end

	for i, rule in rules do
		local value = args[i]
		local prefix = `arg {i}: `

		if value == nil then
			if rule.optional then
				continue
			end
			return false, prefix .. "missing"
		end

		local actual = typeof(value)
		if actual ~= rule.type then
			return false, `{prefix}expected {rule.type}, got {actual}`
		end

		if actual == "number" then
			local n = value :: number
			if isNaN(n) then
				return false, prefix .. "NaN"
			end
			if isInfinite(n) then
				return false, prefix .. "infinite"
			end
			if rule.integer and n % 1 ~= 0 then
				return false, prefix .. "not an integer"
			end
			if rule.min ~= nil and n < rule.min then
				return false, `{prefix}below min {rule.min}`
			end
			if rule.max ~= nil and n > rule.max then
				return false, `{prefix}above max {rule.max}`
			end
		elseif actual == "string" then
			local s = value :: string
			if utf8.len(s) == nil then
				return false, prefix .. "invalid UTF-8"
			end
			local maxLen = rule.maxLen or DEFAULT_MAX_LEN
			if #s > maxLen then
				return false, `{prefix}too long ({#s} > {maxLen})`
			end
		elseif actual == "Vector3" then
			local v = value :: Vector3
			local bad = badNumbers({ v.X, v.Y, v.Z })
			if bad then
				return false, prefix .. bad
			end
		elseif actual == "CFrame" then
			local bad = badNumbers({ (value :: CFrame):GetComponents() })
			if bad then
				return false, prefix .. bad
			end
		end
	end

	return true, nil
end

return Schema
