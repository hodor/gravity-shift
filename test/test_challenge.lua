-- Tests for main/challenge.lua: five good shifts earn a reward.
local challenge = require("main.challenge")
local t = require("test.harness")

local function start(c)
	for _ = 1, challenge.GAP do
		local r = challenge.shift(c, 0.1, nil)
		if r == "start" then return true end
	end
	return c.active
end

t.case("a challenge starts after a quiet gap of shifts", function()
	local c = challenge.new()
	local events = {}
	for k = 1, challenge.GAP do events[k] = challenge.shift(c, 0.1, nil) end
	t.eq(events[challenge.GAP], "start")
	t.eq(c.active, true)
end)

t.case("five good or perfect shifts earn the next reward", function()
	local c = challenge.new()
	t.ok(start(c))
	local got
	for k = 1, challenge.NEEDED do
		got = challenge.shift(c, k % 2 == 0 and 1 or 0.5, k % 2 == 0 and "perfect" or nil)
	end
	t.eq(type(got), "table")
	t.eq(got.ball, "iron")
	t.eq(c.active, false)
end)

t.case("a shift below good ends the challenge with no penalty", function()
	local c = challenge.new()
	start(c)
	challenge.shift(c, 1, "perfect")
	challenge.shift(c, 1, "perfect")
	t.eq(challenge.shift(c, 0.2, nil), "fail")
	t.eq(c.active, false)
	t.eq(c.next, 1) -- the same reward is still on offer
end)

t.case("a mistake ends the challenge even with a high value", function()
	local c = challenge.new()
	start(c)
	t.eq(challenge.shift(c, 0.9, "mistake"), "fail")
end)

t.case("rewards come in order, then repeat", function()
	local c = challenge.new()
	local seen = {}
	for n = 1, #challenge.REWARDS + 1 do
		start(c)
		local got
		for _ = 1, challenge.NEEDED do got = challenge.shift(c, 1, "perfect") end
		seen[n] = got.label
	end
	for n = 1, #challenge.REWARDS do t.eq(seen[n], challenge.REWARDS[n].label) end
	t.eq(seen[#challenge.REWARDS + 1], challenge.REWARDS[1].label)
end)

t.case("an elastic reward's label states the launches it gives", function()
	for _, r in ipairs(challenge.REWARDS) do
		if r.kind == "elastic" then
			t.eq(r.label, string.format("ELASTIC FLOOR: %d launches", r.charges))
		else
			t.eq(r.label, r.ball:upper() .. " BALL")
		end
	end
end)

return t.finish()
