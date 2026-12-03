-- Tests for main/keep.lua: the ball's material and stacks, kept for good.
local keep = require("main.keep")
local growth = require("main.growth")
local t = require("test.harness")

t.case("a snapshot holds the material and its stacks", function()
	local s = growth.new()
	t.eq(keep.snapshot(s), nil, "a rubber ball keeps nothing")
	growth.become(s, "tungsten")
	growth.become(s, "tungsten")
	local k = keep.snapshot(s)
	t.eq(k.ball, "tungsten")
	t.eq(k.stacks, 2)
end)

t.case("applying a snapshot gives a fresh ball the same material, stacks and density", function()
	local a = growth.new()
	for _ = 1, 3 do growth.become(a, "diamond") end
	local b = growth.new()
	keep.apply(b, keep.snapshot(a))
	t.eq(b.ball.name, "diamond")
	t.eq(b.ball.stacks, 3)
	t.eq(b.ball.density, a.ball.density)
end)

t.case("a ball already of the kept material and stacks is left alone", function()
	local s = growth.new()
	growth.become(s, "iron")
	local before = s.ball
	keep.apply(s, { ball = "iron", stacks = 1 })
	t.eq(s.ball, before)
end)

t.case("a bad snapshot changes nothing and never raises", function()
	for _, k in ipairs({ nil, {}, { ball = "unobtainium", stacks = 2 }, { ball = "iron", stacks = 0 / 0 },
		{ ball = "iron", stacks = -3 }, { ball = "iron", stacks = 1e9 }, { ball = 5 } }) do
		local s = growth.new()
		local ok = pcall(keep.apply, s, k)
		t.ok(ok, "raised")
		t.ok(s.ball.stacks >= 1 and s.ball.stacks <= growth.MAX_STACKS)
	end
	local s = growth.new()
	keep.apply(s, { ball = "iron", stacks = 1e9 })
	t.eq(s.ball.stacks, growth.MAX_STACKS, "stacks capped")
end)

t.case("snapshots compare equal only for the same material and stacks", function()
	t.ok(keep.same({ ball = "iron", stacks = 2 }, { ball = "iron", stacks = 2 }))
	t.ok(not keep.same({ ball = "iron", stacks = 2 }, { ball = "iron", stacks = 3 }))
	t.ok(not keep.same({ ball = "iron", stacks = 2 }, nil))
	t.ok(keep.same(nil, nil))
end)

t.case("a ball of the kept material with more stacks is brought down to the kept count", function()
	local s = growth.new()
	for _ = 1, 4 do growth.become(s, "iron") end
	keep.apply(s, { ball = "iron", stacks = 2 })
	t.eq(s.ball.name, "iron")
	t.eq(s.ball.stacks, 2)
	local fresh = growth.new()
	keep.apply(fresh, { ball = "iron", stacks = 2 })
	t.eq(s.ball.density, fresh.ball.density)
end)

return t.finish()
