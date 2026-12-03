-- Tests for main/entry.lua: the ball's entry into a new tunnel.
local entry = require("main.entry")
local t = require("test.harness")

local function run_until(e, seconds, dt)
	local seen = {}
	local time = 0
	while time < seconds do
		local ev = entry.update(e, dt)
		for k in pairs(ev) do seen[k] = (seen[k] or 0) + 1 end
		time = time + dt
	end
	return seen
end

t.case("burst, landed and done each happen once, in order", function()
	local e = entry.new()
	local order, time = {}, 0
	while time < 5 do
		local ev = entry.update(e, 1 / 60)
		for _, k in ipairs({ "burst", "landed" }) do
			if ev[k] then order[#order + 1] = k end
		end
		time = time + 1 / 60
	end
	t.eq(table.concat(order, ","), "burst,landed")
	local seen = run_until(entry.new(), 5, 1 / 60)
	t.eq(seen.burst, 1)
	t.eq(seen.landed, 1)
	t.ok(seen.done >= 1)
end)

t.case("one long step still reports every event", function()
	local ev = entry.update(entry.new(), 10)
	t.ok(ev.burst and ev.landed and ev.done)
end)

t.case("the ball waits under the floor only through the hold", function()
	local e = entry.new()
	t.eq(entry.holding(e), true)
	entry.update(e, entry.HOLD * 0.9)
	t.eq(entry.holding(e), true)
	entry.update(e, entry.HOLD * 0.2)
	t.eq(entry.holding(e), false)
end)

t.case("the rumble grows through the hold and stops at the burst", function()
	local e = entry.new()
	local last = -1
	for _ = 1, 20 do
		local r = entry.rumble(e)
		t.ok(r >= last and r <= 1)
		last = r
		entry.update(e, entry.HOLD / 21)
	end
	entry.update(e, entry.HOLD)
	t.eq(entry.rumble(e), 0)
end)

t.case("the camera stays on the floor until the new floor lands, then swings to the ball", function()
	local e = entry.new()
	entry.update(e, entry.HOLD + entry.RISE + entry.DROP - 0.01)
	t.eq(entry.camera_blend(e), 0)
	local last = 0
	for _ = 1, 40 do
		entry.update(e, entry.RELEASE / 30)
		local b = entry.camera_blend(e)
		t.ok(b >= last and b <= 1)
		last = b
	end
	t.eq(last, 1)
end)

t.case("the floor is whole, then gone, then falls into place", function()
	local e = entry.new()
	t.eq((entry.floor(e)), "whole")
	entry.update(e, entry.HOLD + 0.01)
	t.eq((entry.floor(e)), "gone")
	entry.update(e, entry.RISE)
	local state, above = entry.floor(e)
	t.eq(state, "falling")
	t.ok(above > 0 and above <= entry.DROP_FROM)
	local before = above
	entry.update(e, entry.DROP / 2)
	state, above = entry.floor(e)
	t.ok(above < before, "floor not coming down")
	entry.update(e, entry.DROP)
	t.eq((entry.floor(e)), "placed")
end)

t.case("zero and nan steps change nothing", function()
	local e = entry.new()
	entry.update(e, 0)
	entry.update(e, 0 / 0)
	t.eq(e.t, 0)
end)

return t.finish()
