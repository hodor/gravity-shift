-- Tests for main/debris.lua: pieces of broken lines.
local debris = require("main.debris")
local t = require("test.harness")

local function finite(x) return x == x and x ~= math.huge and x ~= -math.huge end

local function seeded()
	local x = 12345
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

t.case("one broken line splits into a left and a right half", function()
	local d = debris.new(seeded())
	debris.spawn(d, 1, 300, 420, 540, 0)
	t.eq(#d.pieces, 2)
	local a, b = d.pieces[1], d.pieces[2]
	t.ok(a.x < 480 and b.x > 480, "halves not on both sides")
	t.ok(a.vx < 0 and b.vx > 0, "halves not flying outward")
end)

t.case("zero, negative and nan counts spawn nothing", function()
	local d = debris.new(seeded())
	debris.spawn(d, 0, 300, 420, 540)
	debris.spawn(d, -3, 300, 420, 540)
	debris.spawn(d, 0 / 0, 300, 420, 540)
	t.eq(#d.pieces, 0)
end)

t.case("a huge count spawns a bounded burst", function()
	local d = debris.new(seeded())
	debris.spawn(d, 2 ^ 900, 300, 420, 540, 1e12)
	t.eq(#d.pieces, 2 * debris.MAX_LINES_PER_SPAWN + debris.MAX_SPARKS)
	for _, p in ipairs(d.pieces) do
		t.ok(finite(p.vy), "vy not finite")
	end
end)

t.case("pieces never exceed MAX_PIECES", function()
	local d = debris.new(seeded())
	for _ = 1, 200 do debris.spawn(d, 1000, 300, 420, 540, 0) end
	t.eq(#d.pieces, debris.MAX_PIECES)
end)

t.case("pieces fall, fade and expire after LIFE", function()
	local d = debris.new(seeded())
	debris.spawn(d, 3, 300, 420, 540, 0)
	debris.update(d, 0.1)
	local segs = debris.segments(d)
	t.eq(#segs, #d.pieces)
	for _, s in ipairs(segs) do
		t.ok(s[5] < 1 and s[5] > 0, "alpha " .. s[5])
		for i = 1, 4 do t.ok(finite(s[i]), "segment not finite") end
	end
	for _ = 1, 10 do debris.update(d, 0.1) end
	t.eq(#d.pieces, 0)
end)

t.case("gravity pulls every piece down over time", function()
	local d = debris.new(seeded())
	debris.spawn(d, 2, 300, 420, 540, 0)
	local before = {}
	for i, p in ipairs(d.pieces) do before[i] = p.vy end
	debris.update(d, 0.05)
	for i, p in ipairs(d.pieces) do t.ok(p.vy < before[i], "piece " .. i .. " not pulled down") end
end)

return t.finish()
