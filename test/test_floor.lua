-- Tests for the walls below the floor (SPEC-008): the floor is line -1, the
-- first of a stack of lines below, and the ball breaks and bounces off a line
-- below with the same rule as a line above. An elastic charge protects the
-- surface gravity points at.
local growth = require("main.growth")
local fracture = require("main.fracture")
local t = require("test.harness")

local function near(a, b, msg)
	t.ok(math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b)), (msg or "") .. ": " .. a .. " vs " .. b)
end

-- A tunnel with `above` lines above and `below` lines below, the ball just
-- above the floor, falling at `speed` with gravity down.
local function falling(below, speed, thickness)
	local s = growth.new({ layout = { "wood", "wood" }, below = below, thickness = thickness })
	s.height = growth.floor_contact(s) + 1e-9
	s.velocity = -speed
	s.gravity_dir = -1
	return s
end

-- The same tunnel, the ball just under line 1, rising at `speed` with gravity up.
local function rising(layout, speed, thickness)
	local s = growth.new({ layout = layout, below = { "concrete" }, thickness = thickness })
	s.height = growth.line_contact(s) - 1e-9
	s.velocity = speed
	s.gravity_dir = 1
	return s
end

t.case("with no lines below, the floor never breaks", function()
	local s = growth.new({ layout = { "wood" } })
	s.height = growth.floor_contact(s) + 1e-9
	s.velocity = -1e6
	growth.step(s, 1e-7)
	t.ok(s.velocity > 0, "the ball should bounce")
	t.eq(s.broken_below, 0)
	t.eq(growth.strength(s, -1), math.huge)
end)

t.case("the floor is line -1: its need comes from its slab's break energy", function()
	local s = growth.new({ layout = { "wood" }, below = { "concrete" }, thickness = { [-1] = 0.3 } })
	t.eq(growth.line_type(s, -1).name, "concrete")
	t.eq(growth.line_thickness(s, -1), 0.3)
	local e = fracture.energy("concrete", 0.3, 2 * s.radius)
	near(growth.break_energy(s, -1), e, "energy")
	near(growth.strength(s, -1), math.sqrt(2 * e / growth.mass(s)), "need")
end)

t.case("a line below needs the same speed as the same line above", function()
	local s = growth.new({ layout = { "brick" }, below = { "brick" }, thickness = { [1] = 0.2, [-1] = 0.2 } })
	near(growth.strength(s, -1), growth.strength(s, 1), "need")
end)

t.case("a hit under the floor's need bounces off it like the floor", function()
	local th = { [-1] = 0.3 }
	local need = growth.strength(falling({ "concrete" }, 0, th), -1)
	local s = falling({ "concrete" }, need * 0.98, th)
	growth.step(s, 1e-7)
	t.eq(s.broken_below, 0, "broke under its need")
	t.ok(s.velocity > 0, "should bounce up")
	t.eq(s.last_event, "floor")
end)

t.case("breaking the floor costs the ball what breaking a line above costs it", function()
	local th = { [1] = 0.3, [-1] = 0.3 }
	local need = growth.strength(falling({ "concrete" }, 0, th), -1)
	local down = falling({ "concrete", "concrete" }, need * 1.5, th)
	local n = growth.step(down, 1e-9)
	t.eq(down.broken_below, 1)
	t.eq(n, 1, "step counts the line broken below")
	t.eq(down.last_event, "break")
	t.ok(down.velocity < 0, "the ball keeps falling through")
	local up = rising({ "concrete", "concrete" }, need * 1.5, th)
	growth.step(up, 1e-9)
	t.eq(up.broken, 1)
	near(-down.velocity, up.velocity, "speed left after the break")
end)

t.case("past the broken floor, the next line below is one metre lower", function()
	local th = { [-1] = 0.05 }
	local s = falling({ "concrete", "concrete" }, 0, th)
	local before = growth.floor_contact(s)
	s.velocity = -growth.strength(s, -1) * 2
	growth.step(s, 1e-9)
	t.eq(s.broken_below, 1)
	near(growth.floor_contact(s), before - 1, "floor contact")
end)

t.case("failed hits wear a line below as they wear a line above", function()
	local th = { [1] = 0.3, [-1] = 0.3 }
	local s = falling({ "wood" }, 0, th)
	local need = growth.strength(s, -1)
	s.velocity = -need * 0.8
	growth.step(s, 1e-9)
	local up = rising({ "wood" }, need * 0.8, th)
	growth.step(up, 1e-9)
	t.eq(s.wear[-1], up.wear[1], "wear")
	t.ok(s.wear[-1] == 1, "the floor should wear")
	near(growth.strength(s, -1), growth.strength(up, 1), "worn need")
end)

t.case("with an elastic charge, the floor gravity points at never breaks", function()
	local s = falling({ "concrete" }, 1e5, { [-1] = 0.01 })
	growth.add_spring(s, 1)
	growth.step(s, 1e-9)
	t.eq(s.broken_below, 0)
	t.eq(s.springs, 1, "the elastic floor should throw the ball")
	t.ok(s.velocity > 0)
end)

t.case("with an elastic charge and gravity up, the ceiling never breaks", function()
	local s = rising({ "wood" }, 1e5)
	growth.add_spring(s, 1)
	growth.step(s, 1e-9)
	t.eq(s.broken, 0)
	t.eq(s.springs, 1, "the elastic ceiling should throw the ball")
	t.ok(s.velocity < 0)
	near(-s.velocity, 1e5 * growth.SPRING_BOOST, "thrown at the elastic boost")
end)

t.case("the elastic protects only the surface gravity points at", function()
	local s = falling({ "concrete" }, 1e5, { [-1] = 0.01 })
	s.gravity_dir = 1
	growth.add_spring(s, 1)
	growth.step(s, 1e-9)
	t.eq(s.broken_below, 1, "the floor should break with gravity up")
	t.eq(s.spring, 1, "the charge stays")
end)

t.case("a rising ball never breaks the floor", function()
	local s = falling({ "concrete" }, 0, { [-1] = 0.01 })
	s.velocity = 50
	growth.step(s, 1e-3)
	t.eq(s.broken_below, 0)
end)

t.case("past the last line below there is no floor and the ball falls on", function()
	local s = falling({ "paper" }, 50)
	growth.step(s, 1e-9)
	t.eq(s.broken_below, 1)
	t.ok(growth.cleared_below(s))
	t.eq(growth.floor_contact(s), nil)
	local h = s.height
	growth.step(s, 1)
	t.ok(s.height < h - 40, "the ball should keep falling")
end)

t.case("next_hit and the shift's worth see the floor below", function()
	local s = falling({ "concrete", "concrete" }, 0, { [-1] = 0.01 })
	s.velocity = -growth.strength(s, -1) * 2
	growth.step(s, 1e-9)
	s.height = growth.floor_contact(s) + 0.5
	s.velocity = -1
	local dt, hit, kind = growth.next_hit(s)
	t.eq(kind, "floor")
	t.ok(dt and dt > 0 and hit > 1)
end)

return t.finish()
