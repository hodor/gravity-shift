-- Short challenges that reward playing well.
--
-- After a quiet gap of GAP shifts, a challenge starts: the next NEEDED
-- shifts must each be GOOD or better (a shift worth at least GOOD, or a
-- perfect one). Meeting it earns the next reward in REWARDS; a shift below
-- GOOD ends it with no penalty, and the gap starts again.
local M = {}

M.NEEDED = 5
M.GAP = 4
M.GOOD = 0.35
M.REWARDS = {
	{ kind = "ball", ball = "iron", label = "IRON BALL" },
	{ kind = "ball", ball = "tungsten", label = "TUNGSTEN BALL" },
	{ kind = "elastic", charges = 3, label = "ELASTIC FLOOR: 3 launches" },
	{ kind = "ball", ball = "diamond", label = "DIAMOND BALL" },
}

function M.new()
	return { active = false, hits = 0, wait = M.GAP, next = 1 }
end

-- The reward the current or next challenge pays.
function M.reward(c)
	return M.REWARDS[(c.next - 1) % #M.REWARDS + 1]
end

-- Records one shift, worth `value` (growth.shift_value) and of `kind`
-- ("perfect", "mistake" or nil). Returns "start" when a challenge begins,
-- "hit" for a shift that counts, "fail" when one ends unmet, and the
-- reward when one is met.
function M.shift(c, value, kind)
	if not c.active then
		c.wait = c.wait - 1
		if c.wait <= 0 then
			c.active, c.hits = true, 0
			return "start"
		end
		return nil
	end
	local good = kind == "perfect" or (kind ~= "mistake" and (value or 0) >= M.GOOD)
	if not good then
		c.active, c.hits, c.wait = false, 0, M.GAP
		return "fail"
	end
	c.hits = c.hits + 1
	if c.hits >= M.NEEDED then
		local reward = M.reward(c)
		c.active, c.hits, c.wait = false, 0, M.GAP
		c.next = c.next + 1
		return reward
	end
	return "hit"
end

return M
