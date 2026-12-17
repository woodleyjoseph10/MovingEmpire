--!strict
-- Token-bucket rate limiter keyed by an id (usually Player.UserId). Pure apart from the clock,
-- which can be injected for tests.

export type RateLimiter = {
	allow: (self: RateLimiter, key: number) -> boolean,
	remove: (self: RateLimiter, key: number) -> (),
}

type Bucket = { tokens: number, updatedAt: number }

local RateLimiter = {}

function RateLimiter.new(capacity: number, refillPerSecond: number, clock: (() -> number)?): RateLimiter
	assert(capacity >= 1, "capacity must be at least 1")
	assert(refillPerSecond > 0, "refillPerSecond must be positive")
	local now = clock or os.clock
	local buckets: { [number]: Bucket } = {}

	return {
		allow = function(_self: RateLimiter, key: number): boolean
			local t = now()
			local bucket = buckets[key]
			if bucket == nil then
				bucket = { tokens = capacity, updatedAt = t }
				buckets[key] = bucket
			else
				local elapsed = math.max(0, t - bucket.updatedAt)
				bucket.tokens = math.min(capacity, bucket.tokens + elapsed * refillPerSecond)
				bucket.updatedAt = t
			end
			if bucket.tokens >= 1 then
				bucket.tokens -= 1
				return true
			end
			return false
		end,

		remove = function(_self: RateLimiter, key: number)
			buckets[key] = nil
		end,
	}
end

return RateLimiter
