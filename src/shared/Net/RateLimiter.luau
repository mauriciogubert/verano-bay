--!strict
-- Token bucket per key (usually a player's UserId as a string).
-- A new key starts full. Tokens refill at ratePerSec, capped at burst.
-- Pure module: the caller passes the clock, so it runs in Roblox and in Lune.

type Bucket = { tokens: number, last: number }

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: { _rate: number, _burst: number, _buckets: { [string]: Bucket } },
	RateLimiter
))

function RateLimiter.new(ratePerSec: number, burst: number): RateLimiter
	return setmetatable({ _rate = ratePerSec, _burst = burst, _buckets = {} }, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: string, now: number): boolean
	local bucket = self._buckets[key]
	if bucket == nil then
		bucket = { tokens = self._burst, last = now }
		self._buckets[key] = bucket
	else
		local elapsed = math.max(0, now - bucket.last)
		bucket.tokens = math.min(self._burst, bucket.tokens + elapsed * self._rate)
		bucket.last = now
	end

	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.forget(self: RateLimiter, key: string)
	self._buckets[key] = nil
end

return RateLimiter
