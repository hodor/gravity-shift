-- Tests for main/squash.lua: the ball's soft-body shape.
local squash = require("main.squash")
local t = require("test.harness")

local function settle(b, speed, seconds)
	for _ = 1, math.floor(seconds * 60) do squash.update(b, 1 / 60, speed) end
end

t.case("a still ball is round", function()
	local b = squash.new()
	settle(b, 0, 2)
	local rx, ry = squash.radii(b, 9)
	t.ok(math.abs(rx - 9) < 0.05 and math.abs(ry - 9) < 0.05, rx .. " " .. ry)
end)

t.case("a faster ball stretches more, up to a limit", function()
	local last = -1
	for _, v in ipairs({ 0, 10, 50, 200, 1000, 1e6, 1e300 }) do
		local b = squash.new()
		settle(b, v, 3)
		t.ok(b.x >= last - 1e-9, "speed " .. v .. " stretched less")
		t.ok(b.x <= squash.MAX_STRETCH + 1e-9)
		last = b.x
	end
	t.ok(last > 0.3, "fastest stretch only " .. last)
end)

t.case("stretch keeps the ball's area", function()
	local b = squash.new()
	settle(b, 500, 3)
	local rx, ry = squash.radii(b, 9)
	t.ok(ry > rx, "not taller than wide")
	t.ok(math.abs(rx * ry - 81) < 1e-6, "area " .. rx * ry)
end)

t.case("an impact squashes harder the faster the hit, then wobbles back", function()
	local function deepest(hit)
		local b = squash.new()
		squash.impact(b, hit)
		local low = 0
		for _ = 1, 60 do
			squash.update(b, 1 / 120, 0)
			low = math.min(low, b.x)
		end
		return low, b
	end
	local soft = deepest(20)
	local hard = deepest(400)
	t.ok(soft < 0, "no squash")
	t.ok(hard < soft, "harder hit squashed less")
	t.ok(hard >= squash.MAX_SQUASH - 1e-9)
	local _, b = deepest(400)
	settle(b, 0, 3)
	t.ok(math.abs(b.x) < 0.01, "did not recover: " .. b.x)
end)

t.case("the shape stays finite for any frame time or bad input", function()
	local b = squash.new()
	squash.impact(b, 0 / 0)
	squash.impact(b, math.huge)
	squash.update(b, 0.5, 0 / 0)
	squash.update(b, 0 / 0, 10)
	squash.update(b, 2, 1e300)
	t.ok(b.x == b.x and b.v == b.v)
	local rx, ry = squash.radii(b, 9)
	t.ok(rx == rx and ry == ry and rx > 0 and ry > 0)
end)

t.case("a launch off the elastic floor stretches the ball and never squashes it", function()
	local b = squash.new()
	squash.impact(b, 200) -- a squash already under way is cancelled
	squash.launch(b, 300)
	local low, high = 0, 0
	for _ = 1, 60 do
		squash.update(b, 1 / 120, 300)
		low, high = math.min(low, b.x), math.max(high, b.x)
	end
	t.ok(high > squash.target(300), "no stretch past the moving shape: " .. high)
	t.ok(low >= -0.05, "squashed: " .. low)
end)

return t.finish()
