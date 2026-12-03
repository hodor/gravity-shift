-- Tests for the physics fixes of main/growth.lua: a ball resting against a line, the speed of the next
-- line hit, energy kept across a material change, the ball's diameter in the break energy, wear in
-- energy, contact at the ball's surface, the crossing length and the speed cap.
local growth = require("main.growth")
local fracture = require("main.fracture")
local t = require("test.harness")

local G = growth.DEFAULT_GRAVITY

local function close(actual, expected, tol, msg)
	t.ok(math.abs(actual - expected) <= tol * math.max(math.abs(expected), 1e-12),
		(msg and (msg .. ": ") or "") .. "expected " .. expected .. ", got " .. actual)
end

local function run_for(s, seconds, dt)
	for _ = 1, math.floor(seconds / dt) do growth.step(s, dt) end
end

local function kinetic(s) return 0.5 * growth.mass(s) * s.velocity * s.velocity end

-- A ball dropped, shifted up at once: it flies to the line and rebounds from it until it rests.
for _, medium in ipairs({ 0, growth.AIR }) do
	t.case("a ball pressed against a line rests there instead of bouncing without end (medium " .. medium .. ")", function()
		local s = growth.new({ layout = { "wood" }, thickness = { 0.012 }, medium = medium })
		growth.shift(s, 1)
		run_for(s, 10, 1 / 60)
		t.ok(s.hits < 60, "line hits in 10 s: " .. s.hits)
		t.eq(s.velocity, 0)
		close(s.height, growth.first_unbroken(s) - s.radius, 1e-9)
		t.eq(s.broken, 0)
	end)
end

t.case("a rebound below REST_SPEED off a line with gravity toward it is a rest, not a hit", function()
	local s = growth.new({ layout = { "steel" } })
	s.gravity_dir = 1
	s.height = growth.first_unbroken(s) - s.radius - 1e-9
	s.velocity = 0.1
	local hits = s.hits
	growth.step(s, 0.01)
	t.eq(s.hits, hits)
	t.eq(s.rests, 1)
	t.eq(s.velocity, 0)
	close(s.height, growth.first_unbroken(s) - s.radius, 1e-12)
end)

t.case("a slow rebound off a line with gravity pulling away is a hit and the ball falls back", function()
	local s = growth.new({ layout = { "steel" } })
	s.gravity_dir = -1
	s.height = growth.first_unbroken(s) - s.radius - 1e-9
	s.velocity = 0.1
	growth.step(s, 0.01)
	t.eq(s.hits, 1)
	t.ok(s.velocity < 0, "falls away from the line")
end)

t.case("a ball at rest against a line stays there while gravity points at it and leaves when it turns", function()
	local s = growth.new({ layout = { "steel" } })
	growth.shift(s, 1)
	run_for(s, 6, 1 / 60)
	t.eq(s.velocity, 0)
	local at = s.height
	run_for(s, 2, 1 / 60)
	t.eq(s.height, at)
	growth.shift(s, -1)
	run_for(s, 0.5, 1 / 60)
	t.ok(s.height < at and s.velocity < 0, "falls once gravity points down")
end)

t.case("the next line hit skips the floor: a ball falling to the floor under gravity down never reaches the line", function()
	local s = growth.new({ layout = { "steel" } })
	local _, _, kind = growth.next_hit(s)
	t.eq(kind, "floor")
	t.eq(growth.next_line_hit(s), nil)
end)

t.case("the next line hit is the speed at the line when the ball flies straight up under gravity up", function()
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = s.radius, 3, 1
	local _, hit = growth.next_line_hit(s)
	local reach = growth.first_unbroken(s) - 2 * s.radius
	close(hit, math.sqrt(9 + 2 * G * reach), 1e-9)
end)

t.case("the next line hit follows the ball off the floor: it keeps its restitution of the floor hit speed", function()
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = 2, -8, 1
	local reach = growth.first_unbroken(s) - 2 * s.radius
	local floor_hit2 = 64 - 2 * G * (2 - s.radius)
	local after = growth.restitution(s) ^ 2 * floor_hit2
	local t_hit, hit = growth.next_line_hit(s)
	close(hit, math.sqrt(after + 2 * G * reach), 1e-9)
	t.ok(t_hit > 0)
end)

t.case("the next line hit is nil when the ball turns back before the line", function()
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = s.radius, 2, -1
	t.eq(growth.next_line_hit(s), nil)
end)

t.case("the next line hit in a medium follows the ball to the line", function()
	local s = growth.new({ layout = { "steel" }, medium = growth.AIR })
	s.height, s.velocity, s.gravity_dir = s.radius, 3, 1
	local t_hit, hit = growth.next_line_hit(s)
	t.ok(t_hit and t_hit > 0)
	local _, direct, kind = growth.next_hit(s)
	t.eq(kind, "line")
	close(hit, direct, 1e-12)
end)

t.case("a material change keeps the ball's kinetic energy", function()
	local s = growth.new({ layout = { "steel" } })
	s.velocity = 10
	local before = kinetic(s)
	t.eq(growth.become(s, "iron"), "become")
	close(kinetic(s), before, 1e-9)
	t.ok(s.velocity < 10, "a heavier ball is slower")
end)

t.case("a stack keeps the ball's kinetic energy", function()
	local s = growth.new({ layout = { "steel" }, ball = "iron" })
	s.velocity = -7
	local before = kinetic(s)
	t.eq(growth.become(s, "iron"), "stack")
	close(kinetic(s), before, 1e-9)
	t.ok(s.velocity < 0, "direction is kept")
end)

t.case("the break energy of a line takes the ball's diameter", function()
	local small = growth.new({ layout = { "stone" }, thickness = { 0.2 }, radius = 0.11 })
	local big = growth.new({ layout = { "stone" }, thickness = { 0.2 }, radius = 0.5 })
	t.eq(growth.break_energy(small, 1), fracture.energy("stone", 0.2, 0.22))
	t.eq(growth.break_energy(big, 1), fracture.energy("stone", 0.2, 1))
	t.ok(growth.break_energy(big, 1) > growth.break_energy(small, 1))
end)

t.case("a wall's wear takes wear of its break energy per failed hit", function()
	local s = growth.new({ layout = { "steel" } })
	local wear = growth.line_type(s, 1).wear
	local full = growth.strength(s, 1)
	s.wear[1] = 1
	close(growth.strength(s, 1) ^ 2, full ^ 2 * (1 - wear), 1e-9)
	s.wear[1] = 3
	close(growth.strength(s, 1) ^ 2, full ^ 2 * (1 - wear) ^ 3, 1e-9)
end)

t.case("a crossing is the distance between the ball's surface at the floor and at the line", function()
	local s = growth.new({ layout = { "wood" } })
	-- Energy 50 g m, so the line needs a speed of sqrt(100 g).
	s.thickness[1] = 50 * G * growth.mass(s) / fracture.MATERIALS.wood.e
	local need = growth.strength(s, 1)
	close(need * need, 100 * G, 1e-9)
	local reach = growth.first_unbroken(s) - 2 * s.radius
	t.eq(growth.crossings_needed(s, 1), math.ceil(need * need / (2 * G * reach)))
end)

t.case("the ball rests on the floor with its surface touching it", function()
	local s = growth.new({ layout = { "steel" } })
	run_for(s, 8, 1 / 60)
	t.eq(s.velocity, 0)
	t.eq(s.height, s.radius)
end)

t.case("a larger ball rests higher on the floor", function()
	local s = growth.new({ layout = { "steel" }, radius = 0.5 })
	s.height = 2
	run_for(s, 10, 1 / 60)
	t.eq(s.height, 0.5)
end)

t.case("the floor hit comes when the ball's surface reaches the floor", function()
	local s = growth.new({ layout = { "steel" } })
	close(growth.time_to_hit(s), math.sqrt(2 * (growth.START_HEIGHT - s.radius) / G), 1e-9)
	local _, hit = growth.next_hit(s)
	close(hit, math.sqrt(2 * G * (growth.START_HEIGHT - s.radius)), 1e-9)
end)

t.case("a ball rebounds from a line when its surface touches it", function()
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = 2, 5, 1
	local t_hit, hit = growth.next_hit(s)
	local reach = growth.first_unbroken(s) - s.radius - 2
	close(hit, math.sqrt(25 + 2 * G * reach), 1e-9)
	growth.step(s, t_hit + 1e-6)
	t.eq(s.hits, 1)
	close(s.contact.height, growth.first_unbroken(s) - s.radius, 1e-9)
end)

t.case("a ball that breaks a line carries on", function()
	local s = growth.new({ layout = { "paper", "paper" } })
	s.height, s.velocity, s.gravity_dir = 2, 5, 1
	growth.step(s, 0.2)
	t.ok(s.broken >= 1, "broke " .. s.broken)
end)

t.case("the speed cap is the speed of light", function()
	t.eq(growth.MAX_SPEED, 2.998e8)
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = 2, 1e12, 1
	growth.step(s, 1e-12)
	t.ok(math.abs(s.velocity) <= 2.998e8)
end)

t.case("the shift value measures the gap between the ball's surfaces", function()
	local s = growth.new({ layout = { "steel" } })
	s.height, s.velocity, s.gravity_dir = s.radius, 5, -1
	close(growth.shift_value(s), 1, 1e-12)
	s.height = growth.first_unbroken(s) / 2
	t.ok(math.abs(growth.shift_value(s)) < 1e-9)
end)

return t.finish()
