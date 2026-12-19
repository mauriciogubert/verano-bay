--!strict
-- Per-key token bucket. A new key starts full (burst tokens); tokens refill at
-- ratePerSec, capped at burst; allow() spends one token when one is available.
-- Callers pass `now` (the server uses os.clock()).

type Bucket = { tokens: number, last: number }

export type RateLimiter = {
	ratePerSec: number,
	burst: number,
	buckets: { [string]: Bucket },
	allow: (self: RateLimiter, key: string, now: number) -> boolean,
	forget: (self: RateLimiter, key: string) -> (),
}

local RateLimiter = {}

local function allow(self: RateLimiter, key: string, now: number): boolean
	local bucket = self.buckets[key]
	if bucket == nil then
		bucket = { tokens = self.burst, last = now }
		self.buckets[key] = bucket
	else
		local elapsed = math.max(0, now - bucket.last)
		bucket.tokens = math.min(self.burst, bucket.tokens + elapsed * self.ratePerSec)
		bucket.last = now
	end

	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

local function forget(self: RateLimiter, key: string)
	self.buckets[key] = nil
end

function RateLimiter.new(ratePerSec: number, burst: number): RateLimiter
	return {
		ratePerSec = ratePerSec,
		burst = burst,
		buckets = {},
		allow = allow,
		forget = forget,
	}
end

return RateLimiter
