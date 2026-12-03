-- Tests for main/fx.lua: sparks, wall chunks and rings.
local fx = require("main.fx")
local t = require("test.harness")

local function seeded()
	local x = 777
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

local C = { x = 1, y = 0.5, z = 0.2, w = 1 }

local function finite(x) return x == x and x ~= math.huge and x ~= -math.huge end

t.case("sparks spawn the count asked for, and nothing for zero, negative or nan", function()
	local f = fx.new(seeded())
	fx.sparks(f, 100, 100, 12, C, 100, 200)
	t.eq(#f.list, 12)
	fx.sparks(f, 100, 100, 0, C, 100, 200)
	fx.sparks(f, 100, 100, -4, C, 100, 200)
	fx.sparks(f, 100, 100, 0 / 0, C, 100, 200)
	t.eq(#f.list, 12)
end)

t.case("sparks with a direction fly within its spread", function()
	local f = fx.new(seeded())
	fx.sparks(f, 0, 0, 50, C, 100, 200, math.pi / 2, 0.3)
	for _, p in ipairs(f.list) do
		local a = math.atan2(p.vy, p.vx)
		t.ok(math.abs(a - math.pi / 2) <= 0.3 + 1e-9, "angle " .. a)
	end
end)

t.case("a shattered wall breaks into chunks across its whole width, flying outward", function()
	local f = fx.new(seeded())
	fx.shatter(f, 400, 560, 300, 9, C, C, 0)
	t.ok(#f.list >= 6, "only " .. #f.list .. " chunks")
	local min_x, max_x = math.huge, -math.huge
	for _, p in ipairs(f.list) do
		t.eq(p.kind, "chunk")
		min_x, max_x = math.min(min_x, p.x), math.max(max_x, p.x)
		if p.x < 470 then t.ok(p.vx < 0, "left chunk flies right") end
		if p.x > 490 then t.ok(p.vx > 0, "right chunk flies left") end
	end
	t.ok(min_x < 420 and max_x > 540, "chunks do not span the wall")
end)

t.case("a wall with no width shatters into nothing", function()
	local f = fx.new(seeded())
	fx.shatter(f, 400, 400, 300, 9, C)
	fx.shatter(f, 0 / 0, 400, 300, 9, C)
	t.eq(#f.list, 0)
end)

t.case("particles fade out and are gone after their life", function()
	local f = fx.new(seeded())
	fx.sparks(f, 480, 300, 20, C, 100, 300)
	fx.shatter(f, 400, 560, 300, 9, C)
	fx.ring(f, 480, 300, 10, 80, C, 0.4)
	for _ = 1, 200 do fx.update(f, 1 / 60) end
	t.eq(#f.list, 0)
end)

t.case("a zero or nan step moves nothing", function()
	local f = fx.new(seeded())
	fx.sparks(f, 480, 300, 5, C, 100, 300)
	local x = f.list[1].x
	fx.update(f, 0)
	fx.update(f, 0 / 0)
	t.eq(f.list[1].x, x)
	t.eq(f.list[1].age, 0)
end)

t.case("the total is capped, dropping the oldest", function()
	local f = fx.new(seeded())
	for _ = 1, 20 do fx.sparks(f, 0, 0, 100, C, 10, 20) end
	t.eq(#f.list, fx.MAX)
end)

t.case("draw gives finite segments for every kind", function()
	local f = fx.new(seeded())
	fx.sparks(f, 480, 300, 10, C, 100, 300)
	fx.shatter(f, 400, 560, 300, 9, C)
	fx.ring(f, 480, 300, 10, 80, C, 0.4)
	fx.firework(f, 480, 300, { C }, 5, 0.5)
	fx.update(f, 0.05)
	local n = 0
	fx.draw(f, function(x1, y1, x2, y2)
		n = n + 1
		t.ok(finite(x1) and finite(y1) and finite(x2) and finite(y2), "segment not finite")
	end)
	t.ok(n > 40, "only " .. n .. " segments")
end)

t.case("a ring grows from r0 toward r1", function()
	local f = fx.new(seeded())
	fx.ring(f, 0, 0, 10, 100, C, 1)
	local function radius()
		local r = 0
		fx.draw(f, function(x1, y1) r = math.max(r, math.sqrt(x1 * x1 + y1 * y1)) end)
		return r
	end
	local r0 = radius()
	fx.update(f, 0.5)
	t.ok(radius() > r0 + 30)
end)

t.case("a firework climbs, then bursts into sparks of every colour", function()
	local f = fx.new(seeded())
	local red, blue = { x = 1, y = 0, z = 0, w = 1 }, { x = 0, y = 0, z = 1, w = 1 }
	fx.firework(f, 480, 100, { red, blue }, 10, 0.4)
	t.eq(#f.list, 1)
	local y0 = f.list[1].y
	fx.update(f, 0.1)
	t.ok(f.list[1].y > y0, "rocket not climbing")
	for _ = 1, 30 do fx.update(f, 0.02) end
	local reds, blues = 0, 0
	for _, p in ipairs(f.list) do
		if p.kind == "spark" and p.c == red then reds = reds + 1 end
		if p.kind == "spark" and p.c == blue then blues = blues + 1 end
	end
	t.eq(reds, 10)
	t.eq(blues, 10)
end)

t.case("a chunk with a floor bounces off it and loses speed", function()
	local f = fx.new(seeded())
	fx.shatter(f, 400, 560, 50, 6, C)
	local p = f.list[1]
	p.floor, p.bounce, p.vy, p.y = 40, 0.5, -400, 45
	fx.update(f, 0.02)
	t.ok(p.y >= 40, "fell through the floor")
	t.ok(p.vy > 0 and p.vy < 400, "vy " .. p.vy)
end)

t.case("shift moves every particle and its floor with the world", function()
	local f = fx.new(seeded())
	fx.shatter(f, 400, 560, 300, 6, C)
	f.list[1].floor = 40
	local y1 = f.list[1].y
	fx.shift(f, -120)
	t.eq(f.list[1].y, y1 - 120)
	t.eq(f.list[1].floor, -80)
	fx.shift(f, 0 / 0)
	t.eq(f.list[1].y, y1 - 120)
end)

t.case("particles far off screen are dropped", function()
	local f = fx.new(seeded())
	fx.sparks(f, 480, 300, 10, C, 10, 20)
	fx.shift(f, 5000)
	fx.update(f, 0.01)
	t.eq(#f.list, 0)
end)

return t.finish()
