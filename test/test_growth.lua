-- Tests for main/growth.lua: a ball between a floor and lines of different
-- strengths, with gravity the player shifts.
local growth = require("main.growth")
local fracture = require("main.fracture")
local energy = require("main.energy")
local t = require("test.harness")

local function finite(x) return x == x and x ~= math.huge and x ~= -math.huge end

local function close(actual, expected, tol, msg)
	t.ok(math.abs(actual - expected) <= tol * math.abs(expected),
		(msg and (msg .. ": ") or "") .. "expected " .. expected .. ", got " .. actual)
end

local function ball_mass(s) return energy.mass(s.ball.density, s.radius) end

-- Joules the break law asks of a ball for a wall of material `name` and thickness `thick`:
-- the material's energy; the plug costs the ball speed after the break, never energy to start it.
local function law_energy(s, name, thick)
	return fracture.energy(name, thick, 2 * s.radius)
end

-- Puts the ball a micrometre under the first unbroken line, moving at `v` toward it with gravity
-- pulling it on, and steps it through the hit. Returns the speed it hit with.
local function strike(s, v)
	s.height = growth.first_unbroken(s) - 1e-6
	s.velocity, s.gravity_dir = v, 1
	local hit = growth.impact_speed(s)
	growth.step(s, 1e-6)
	return hit
end

-- Shifts gravity the way a perfect shift does: from the bounce the ball has
-- just made, at its full hit speed.
local function turn(s, dir)
	local age = growth.rewind(s, 0.12)
	growth.shift(s, dir)
	if age then growth.step(s, age) end
end

-- Plays the pumping strategy: gravity points the way the ball is moving, so
-- it shifts up as the ball leaves the floor and down as it leaves a line.
-- Runs for `seconds`.
local function pump(s, seconds, dt)
	local time = 0
	while time < seconds do
		growth.step(s, dt)
		time = time + dt
		if s.velocity > 0 and s.gravity_dir < 0 then turn(s, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then turn(s, -1) end
	end
end

t.case("line types repeat in a fixed pattern, stronger ones rarer", function()
	t.eq(growth.type_of(1).name, "paper")
	t.eq(growth.type_of(5).name, "card")
	t.eq(growth.type_of(25).name, "wood")
	t.eq(growth.type_of(100).name, "steel")
	t.eq(growth.type_of(200).name, "steel")
	t.eq(growth.type_of(50).name, "wood")
end)

t.case("each repeating type needs more energy and more speed than the one before it", function()
	local s = growth.new()
	local last_energy, last_speed = 0, 0
	for _, i in ipairs({ 1, 5, 25, 100 }) do
		local e, v = growth.break_energy(s, i), growth.strength(s, i)
		t.ok(e > last_energy and v > last_speed, "line " .. i .. " (" .. growth.type_of(i).name .. ") needs " .. e .. " J, " .. v .. " m/s")
		last_energy, last_speed = e, v
	end
end)

t.case("gravity is 9.80665 m/s^2 unless the config sets another, and a ball falls as that gravity says", function()
	t.eq(growth.DEFAULT_GRAVITY, 9.80665)
	local s = growth.new({ gap = 40 })
	t.eq(s.gravity, 9.80665)
	t.eq(s.base_gravity, 9.80665)
	s.height, s.velocity, s.gravity_dir = 10, 0, -1
	t.ok(math.abs(growth.time_to_hit(s) - math.sqrt(2 * (10 - s.radius) / 9.80665)) < 1e-9, "fall took " .. growth.time_to_hit(s))
	local moon = growth.new({ gravity = 3.7 })
	t.eq(moon.gravity, 3.7)
	t.eq(moon.base_gravity, 3.7)
end)

t.case("break energy is the material's energy at the line's thickness, whatever the ball's mass", function()
	-- Every wall type at its material's own thickness.
	for _, tp in ipairs(growth.TYPES) do
		if growth.is_wall(tp) then
			local mat = fracture.MATERIALS[tp.name]
			t.ok(mat, tp.name .. " is a wall with no fracture material")
			local s = growth.new({ layout = { tp.name } })
			close(growth.break_energy(s, 1), law_energy(s, tp.name, mat.thickness), 1e-9, tp.name)
		end
	end
	-- A partial thickness table: lines it leaves out keep the material's thickness, and the table
	-- is indexed by absolute line, so breaking line 1 moves nothing.
	local s = growth.new({ layout = { "steel", "steel", "steel", "wood" }, thickness = { [2] = 0.08, [3] = 0.013, [4] = 0.1 } })
	local want = {
		law_energy(s, "steel", fracture.MATERIALS.steel.thickness),
		law_energy(s, "steel", 0.08),
		law_energy(s, "steel", 0.013),
		law_energy(s, "wood", 0.1),
	}
	for i = 1, 4 do close(growth.break_energy(s, i), want[i], 1e-9, "line " .. i) end
	s.broken = 1
	for i = 2, 4 do close(growth.break_energy(s, i), want[i], 1e-9, "line " .. i .. " after one break") end
	-- Ball mass is the live density and radius: a super iron ball and a big rubber ball.
	local super = growth.new({ layout = { "steel" } })
	for _ = 1, growth.MAX_STACKS do growth.become(super, "iron") end
	close(growth.break_energy(super, 1), law_energy(super, "steel", 0.05), 1e-9, "super iron")
	local big = growth.new({ layout = { "steel" }, radius = 0.8 })
	close(growth.break_energy(big, 1), law_energy(big, "steel", 0.05), 1e-9, "radius 0.8")
end)

t.case("the speed a wall needs is sqrt(2 x break energy / mass), the same at line 10 and line 10000", function()
	local layout = {}
	for i = 1, 10000 do layout[i] = "paper" end
	layout[10], layout[10000] = "steel", "steel"
	local s = growth.new({ layout = layout })
	t.eq(growth.break_energy(s, 10), growth.break_energy(s, 10000))
	t.eq(growth.strength(s, 10), growth.strength(s, 10000))
	close(growth.strength(s, 10), math.sqrt(2 * growth.break_energy(s, 10) / ball_mass(s)), 1e-9)
	-- A thicker wall costs more speed.
	local thick = growth.new({ layout = { "steel", "steel" }, thickness = { 0.08, 0.013 } })
	t.ok(growth.strength(thick, 1) > growth.strength(thick, 2))
end)

t.case("lines with no fracture material break at a fixed 8 J whatever the thickness or height", function()
	local seen = 0
	for _, tp in ipairs(growth.TYPES) do
		if not fracture.MATERIALS[tp.name] then
			seen = seen + 1
			for _, config in ipairs({ { layout = { tp.name } }, { layout = { tp.name }, thickness = { 0.3 } } }) do
				local s = growth.new(config)
				close(growth.break_energy(s, 1), 8, 1e-9, tp.name)
				close(growth.strength(s, 1), math.sqrt(16 / ball_mass(s)), 1e-9, tp.name)
			end
		end
	end
	t.ok(seen >= 2, "found only " .. seen .. " types with no material")
end)

t.case("a new ball falls with gravity down, reaching the floor within a second", function()
	local s = growth.new()
	t.ok(s.velocity <= 0)
	t.ok(growth.time_to_hit(s) < 1, "first bounce in " .. growth.time_to_hit(s) .. " s")
	t.eq(s.gravity_dir, -1)
	t.eq(s.broken, 0)
	t.ok(s.height > 0 and s.height < growth.first_unbroken(s))
end)

t.case("never shifting, the ball bounces forever and breaks nothing", function()
	local s = growth.new()
	for _ = 1, 6000 do growth.step(s, 1 / 60) end
	t.eq(s.broken, 0)
	t.ok(s.height <= s.gap + 1e-6, "rose above the gap: " .. s.height)
end)

t.case("the ball bounces off a line it cannot break, keeping its speed", function()
	local s = growth.new({ layout = { "steel" } })
	s.height = growth.first_unbroken(s) - 1
	s.velocity = growth.strength(s, 1) * 0.5
	growth.shift(s, 1)
	local hits = s.hits
	while s.hits == hits do growth.step(s, 1 / 1000) end
	t.eq(s.broken, 0)
	t.ok(s.velocity < 0, "did not bounce back")
	t.eq(s.last_event, "bounce")
end)

t.case("with gravity up, a ball under a strong line keeps bouncing on it", function()
	local s = growth.new({ layout = { "diamond" } })
	s.height = growth.first_unbroken(s) - 1
	s.velocity = 0
	growth.shift(s, 1)
	local hits = s.hits
	growth.step(s, 5)
	t.ok(s.hits - hits >= 3, "only " .. (s.hits - hits) .. " bounces in 5 s")
	t.eq(s.broken, 0)
end)

t.case("a break keeps m / (m + plug) of sqrt(v^2 - v_need^2), so a heavier ball keeps more of its speed", function()
	-- Hits well above the need and a hair above it, on a wall of a non-default thickness.
	local rubber_need = growth.strength(growth.new({ layout = { "steel" }, thickness = { 0.08 } }), 1)
	local kept = {}
	for _, name in ipairs({ "rubber", "iron", "tungsten" }) do
		for _, row in ipairs({ { "double", 2 * rubber_need }, { "hair", false } }) do
			local s = growth.new({ ball = name, layout = { "steel", "steel" }, thickness = { 0.08 } })
			local need = growth.strength(s, 1)
			local hit = strike(s, row[2] or need * 1.0001)
			local m, mp = ball_mass(s), fracture.plug_mass("steel", 0.08, 2 * s.radius)
			t.eq(s.broken, 1, name .. " " .. row[1])
			close(s.velocity, m / (m + mp) * math.sqrt(hit * hit - need * need), 1e-3, name .. " " .. row[1])
			if row[1] == "double" then kept[name] = s.velocity / hit end
		end
	end
	t.ok(kept.rubber < kept.iron and kept.iron < kept.tungsten, "rubber " .. kept.rubber .. " iron " .. kept.iron .. " tungsten " .. kept.tungsten)
end)

t.case("at equal speed an iron ball breaks a wall a rubber ball bounces off", function()
	local rubber = growth.new({ layout = { "steel", "steel" } })
	local iron = growth.new({ ball = "iron", layout = { "steel", "steel" } })
	local need_rubber, need_iron = growth.strength(rubber, 1), growth.strength(iron, 1)
	t.ok(need_iron < need_rubber, "iron needs " .. need_iron .. ", rubber " .. need_rubber)
	local v = math.sqrt(need_rubber * need_iron)
	strike(rubber, v)
	t.eq(rubber.broken, 0)
	t.ok(rubber.velocity < 0, "rubber did not bounce")
	strike(iron, v)
	t.eq(iron.broken, 1)
	t.ok(iron.velocity > 0, "iron did not go on")
end)

t.case("a hit just under the speed a wall needs bounces and wears it, just over breaks it", function()
	for _, row in ipairs({ { "steel" }, { "wood", 0.1 }, { "glass" } }) do
		local name, thick = row[1], row[2]
		local function fresh() return growth.new({ layout = { name, "paper" }, thickness = { thick } }) end
		local under, over = fresh(), fresh()
		local need = growth.strength(under, 1)
		strike(under, need * (1 - 1e-4))
		t.eq(under.broken, 0, name .. " under")
		t.eq(under.wear[1], 1, name .. " wear")
		t.ok(under.velocity < 0, name .. " did not bounce")
		close(growth.strength(under, 1), need * math.sqrt(1 - growth.TYPE_BY_NAME[name].wear), 1e-9, name .. " worn strength")
		strike(over, need * (1 + 1e-4))
		t.eq(over.broken, 1, name .. " over")
		t.ok(over.velocity > 0, name .. " stopped")
	end
end)

t.case("paper takes less than 1e-3 of a 28 m/s ball's speed per line", function()
	local s = growth.new({ layout = { "paper", "paper" } })
	local hit = strike(s, 28)
	t.eq(s.broken, 1)
	t.ok((hit - s.velocity) / hit < 1e-3, "kept " .. s.velocity .. " of " .. hit)
end)

t.case("a fast ball smashes through many weak lines in one step", function()
	local s = growth.new()
	s.height = growth.first_unbroken(s) - 1e-6
	s.velocity = growth.strength(s, 100) * 0.95 -- strong, but not enough for steel
	growth.shift(s, 1)
	growth.step(s, 0.5)
	t.ok(s.broken >= 4, "broke only " .. s.broken)
	t.ok(s.broken < 100, "broke through steel without the force for it")
end)

t.case("pumping gravity builds the speed to break lines", function()
	local s = growth.new()
	pump(s, 60, 1 / 120)
	t.ok(s.broken >= 25, "broke only " .. s.broken .. " lines in a minute of pumping")
end)

t.case("pumping breaks through a steel line", function()
	local s = growth.new()
	pump(s, 300, 1 / 120)
	t.ok(s.broken >= 100, "stuck at line " .. (s.broken + 1) .. " (" .. growth.type_of(s.broken + 1).name .. ")")
end)

-- Shifts gravity the way the ball moves, from any state, and counts the
-- crossings (floor bounces and line bounces) until the next line breaks.
local function crossings_to_break(s, dt)
	local start = s.broken
	local crossings = 0
	local floor_bounces = 0
	for _ = 1, 2e6 do
		if s.velocity == 0 and s.height <= 0 then growth.shift(s, 1) end
		local hits, event = s.hits, s.last_event
		local v_before = s.velocity
		growth.step(s, dt)
		if s.broken > start then return crossings end
		if s.hits ~= hits then crossings = crossings + 1 end
		if v_before < 0 and s.velocity > 0 then crossings = crossings + 1 end
		if s.velocity > 0 and s.gravity_dir < 0 then turn(s, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then turn(s, -1) end
	end
	return math.huge
end

t.case("a wall costs fewer crossings the higher it sits, and more the more energy it takes", function()
	local function wall_at(name, i)
		local layout = {}
		for k = 1, 10000 do layout[k] = "paper" end
		layout[i] = name
		return growth.new({ layout = layout })
	end
	local low = growth.crossings_needed(wall_at("diamond", 100), 100)
	local high = growth.crossings_needed(wall_at("diamond", 10000), 10000)
	local weaker = growth.crossings_needed(wall_at("steel", 100), 100)
	t.ok(low < math.huge and weaker < math.huge)
	t.ok(high * 5 < low, "line 10000 needs " .. high .. ", line 100 needs " .. low)
	t.ok(weaker < low, "steel needs " .. weaker .. ", diamond " .. low)
end)

t.case("from rest on the floor, every line type breaks within its bound", function()
	for _, i in ipairs({ 1, 5, 25, 100, 200, 1000 }) do
		local s = growth.new()
		s.broken = i - 1
		s.height, s.velocity, s.gravity_dir = 0, 0, -1
		local n = crossings_to_break(s, 1 / 2000)
		local bound = growth.crossings_needed(s, i)
		-- The bound counts energy gained per crossing; a wall wears only from hits that reach half
		-- its need, so a quarter more crossings are allowed.
		t.ok(n <= bound + 1 + math.ceil(bound / 4), growth.type_of(i).name .. " line " .. i .. " took " .. n .. " crossings, bound " .. bound)
	end
end)

t.case("from any state, the next line always breaks: no lock", function()
	local seed = 7
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _ = 1, 40 do
		local s = growth.new()
		s.broken = math.floor(rnd() * 400)
		local top = growth.first_unbroken(s)
		s.height = rnd() * top
		s.velocity = (rnd() * 2 - 1) * growth.strength(s, growth.next_line(s))
		s.gravity_dir = rnd() < 0.5 and -1 or 1
		local i = growth.next_line(s)
		local n = crossings_to_break(s, 1 / 1000)
		t.ok(n <= growth.crossings_needed(s, i) + 2, "line " .. i .. " took " .. n)
	end
end)

t.case("a shift anywhere in the first half of a crossing still adds speed", function()
	for _, late in ipairs({ 0, 0.1, 0.25, 0.45 }) do
		local s = growth.new({ layout = { "diamond" } })
		local L = growth.first_unbroken(s)
		local v0 = 1.5 * math.sqrt(2 * s.gravity * L) -- reaches the wall against gravity, far too slow to break it
		s.height, s.velocity, s.gravity_dir = 0, v0, -1
		-- Climb with gravity down for `late` of the gap, then shift up.
		while s.height < late * L do growth.step(s, 1 / 5000) end
		growth.shift(s, 1)
		local hits = s.hits
		while s.hits == hits do growth.step(s, 1 / 5000) end
		t.ok(math.abs(s.contact.velocity) > v0, "shift at " .. late .. " left a hit of " .. math.abs(s.contact.velocity))
	end
end)

t.case("a shift is worth most right after a bounce, nothing mid-gap, a loss past it", function()
	local s = growth.new()
	local lo, hi = growth.floor_contact(s), growth.line_contact(s)
	local L = hi - lo
	s.gravity_dir, s.velocity = -1, 50
	s.height = lo
	t.eq(growth.shift_value(s), 1)
	s.height = lo + L / 2
	t.ok(math.abs(growth.shift_value(s)) < 1e-12)
	s.height = lo + L * 0.75
	t.ok(growth.shift_value(s) < 0)
	-- Falling from the line with gravity up: same measure from the line down.
	s.gravity_dir, s.velocity, s.height = 1, -50, hi
	t.eq(growth.shift_value(s), 1)
	s.height = hi - L * 0.25
	close(growth.shift_value(s), 0.5, 1e-12)
end)

t.case("a shift is worth nothing when gravity already points along the motion", function()
	local s = growth.new()
	s.gravity_dir, s.velocity, s.height = 1, 50, 3
	t.eq(growth.shift_value(s), 0)
	s.gravity_dir, s.velocity = -1, -50
	t.eq(growth.shift_value(s), 0)
end)

t.case("the cue is positive exactly when a shift now ends the crossing faster", function()
	for _, frac in ipairs({ 0.05, 0.3, 0.7 }) do
		local s = growth.new({ layout = { "diamond" } }) -- nothing breaks it
		local L = growth.first_unbroken(s)
		local v0 = 1.5 * math.sqrt(2 * s.gravity * L)
		s.gravity_dir, s.height, s.velocity = -1, 0, v0
		while s.height < frac * L do growth.step(s, 1 / 4000) end
		local value = growth.shift_value(s)
		growth.shift(s, 1)
		local hits = s.hits
		while s.hits == hits do growth.step(s, 1 / 4000) end
		t.ok((value > 0) == (math.abs(s.contact.velocity) > v0), "at " .. frac .. " the cue said " .. value)
	end
end)

t.case("time_to_hit counts down to the next bounce", function()
	local s = growth.new()
	local t0 = growth.time_to_hit(s)
	t.ok(t0 and t0 > 0)
	growth.step(s, t0 * 0.5)
	t.ok(math.abs(growth.time_to_hit(s) - t0 * 0.5) < 1e-6)
end)

t.case("the ball never leaves the space between the floor and the next line", function()
	local s = growth.new()
	for i = 1, 30000 do
		if i % 97 == 0 then growth.shift(s) end
		growth.step(s, 1 / 240)
		t.ok(s.height >= -1e-9, "below the floor: " .. s.height)
		t.ok(s.height <= growth.first_unbroken(s) + 1e-9, "passed an unbroken line")
	end
end)

t.case("step returns the lines broken in that step", function()
	local s = growth.new()
	local sum = 0
	for _ = 1, 60 * 120 do
		sum = sum + growth.step(s, 1 / 120)
		if s.velocity > 0 and s.gravity_dir < 0 then turn(s, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then turn(s, -1) end
	end
	t.eq(sum, s.broken)
end)

t.case("one long step lands where many short steps do", function()
	local a = growth.new()
	local b = growth.new()
	for _ = 1, 100 do growth.step(a, 1 / 50) end
	growth.step(b, 2)
	t.ok(math.abs(b.height - a.height) <= 1e-6, "height " .. b.height .. " vs " .. a.height)
	t.ok(math.abs(b.velocity - a.velocity) <= 1e-6, "velocity " .. b.velocity .. " vs " .. a.velocity)
end)

t.case("a ball at the speed ceiling stays finite", function()
	local s = growth.new()
	s.velocity = growth.MAX_SPEED
	growth.shift(s, 1)
	growth.step(s, 1 / 60)
	for _, k in ipairs({ "height", "velocity", "broken" }) do
		t.ok(finite(s[k]), k .. " " .. tostring(s[k]))
	end
end)

t.case("zero, negative and nan dt change nothing", function()
	local s = growth.new()
	growth.step(s, 0.3)
	local h, v = s.height, s.velocity
	t.eq(growth.step(s, 0), 0)
	t.eq(growth.step(s, -5), 0)
	t.eq(growth.step(s, 0 / 0), 0)
	t.eq(s.height, h)
	t.eq(s.velocity, v)
end)

t.case("reset returns to the start state", function()
	local s = growth.new()
	pump(s, 20, 1 / 60)
	growth.reset(s)
	local fresh = growth.new()
	for _, key in ipairs({ "height", "velocity", "broken", "gravity_dir", "hits" }) do
		t.eq(s[key], fresh[key], key)
	end
end)

t.case("a ball rising against gravity never climbs past v^2 / 2g, breaking lines or not", function()
	local layout = {}
	for i = 1, 3000 do layout[i] = "paper" end
	for _, v0 in ipairs({ 100, 260, 700 }) do
		local s = growth.new({ layout = layout })
		s.height, s.velocity, s.gravity_dir = 0, v0, -1
		local top = 0
		for _ = 1, 4000 do
			growth.step(s, 1 / 120)
			top = math.max(top, s.height)
			if s.velocity < 0 and s.height < 1 then break end
		end
		t.ok(top <= v0 * v0 / (2 * s.gravity) + 1e-6, "v0 " .. v0 .. " rose to " .. top)
		t.ok(s.broken > 0, "broke nothing at v0 " .. v0)
	end
end)

t.case("breaking a gravity core multiplies gravity, and line strengths stay the same", function()
	local s = growth.new({ layout = { "core", "card", "paper" } })
	local g0 = s.gravity
	local card_before, paper_before = growth.strength(s, 2), growth.strength(s, 3)
	s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-6, growth.strength(s, 1) * 1.01, 1
	growth.step(s, 1e-3)
	t.eq(s.broken >= 1, true)
	t.ok(math.abs(s.gravity - g0 * growth.TYPE_BY_NAME.core.gravity) < 1e-9, "gravity " .. s.gravity)
	t.eq(growth.strength(s, 2), card_before)
	t.eq(growth.strength(s, 3), paper_before)
end)

t.case("stronger gravity makes every line cost fewer crossings, never more", function()
	local weak = growth.new({ layout = { "paper", "card", "wood", "steel" } })
	local strong = growth.new({ layout = { "paper", "card", "wood", "steel" }, gravity = weak.gravity * 5 })
	for i = 1, 4 do
		t.ok(growth.crossings_needed(strong, i) <= growth.crossings_needed(weak, i), "line " .. i)
		t.eq(growth.strength(strong, i), growth.strength(weak, i))
	end
end)

t.case("the repeating pattern never places gravity cores", function()
	for i = 1, 1000 do t.ok(growth.type_of(i).name ~= "core", "line " .. i) end
end)

t.case("impact_speed is the speed of the next hit", function()
	local seed = 5
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _ = 1, 30 do
		local s = growth.new()
		s.height = rnd() * growth.first_unbroken(s)
		s.velocity = (rnd() * 2 - 1) * 80
		s.gravity_dir = rnd() < 0.5 and -1 or 1
		local predicted = growth.impact_speed(s)
		local t_hit = growth.time_to_hit(s)
		local a = s.gravity_dir * s.gravity
		t.ok(math.abs(predicted - math.abs(s.velocity + a * t_hit)) < 1e-6, "predicted " .. predicted)
	end
end)

t.case("breaking a spring charges the floor, which throws the ball back faster", function()
	local s = growth.new({ layout = { "spring", "steel" } })
	s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-6, growth.strength(s, 1) * 1.01, -1
	growth.step(s, 1e-3)
	t.eq(s.broken, 1)
	t.eq(s.spring, growth.TYPE_BY_NAME.spring.spring)
	-- Falling onto the charged floor.
	s.height, s.velocity = 1e-3, -50
	growth.step(s, 1e-3)
	t.eq(s.last_event, "spring")
	t.ok(math.abs(s.velocity - 50 * growth.SPRING_BOOST) < 0.1, "velocity " .. s.velocity)
	t.eq(s.spring, growth.TYPE_BY_NAME.spring.spring - 1)
end)

t.case("the elastic floor runs out after its charges, then bounces as before", function()
	local s = growth.new()
	s.spring = 2
	local boosted = 0
	for _ = 1, 4 do
		s.height, s.velocity, s.gravity_dir = 1e-3, -20, -1
		growth.step(s, 1e-3)
		if s.last_event == "spring" then boosted = boosted + 1 end
	end
	t.eq(boosted, 2)
	t.eq(s.spring, 0)
	t.ok(math.abs(s.velocity - 20 * growth.BALLS.rubber.restitution) < 0.1, "plain bounce " .. s.velocity)
end)

t.case("a near-still ball on the floor keeps the floor's charge", function()
	local s = growth.new()
	s.spring = 1
	s.height, s.velocity, s.gravity_dir = 1e-4, -growth.SPRING_MIN_HIT / 2, -1
	growth.step(s, 1e-3)
	t.eq(s.spring, 1)
end)

t.case("stone, diamond and obsidian are the strongest walls, and never in the repeating pattern", function()
	local function e(name) return growth.break_energy(growth.new({ layout = { name } }), 1) end
	t.ok(e("stone") > e("steel") and e("obsidian") > e("steel") and e("diamond") > e("stone"))
	for i = 1, 1000 do
		local n = growth.type_of(i).name
		t.ok(n == "paper" or n == "card" or n == "wood" or n == "steel", "line " .. i .. " " .. n)
	end
end)

t.case("at one thickness the materials climb in break energy, and no real type beats diamond", function()
	local order = { "glass", "wood", "brick", "concrete", "obsidian", "stone", "steel", "titanium", "diamond" }
	local last = 0
	for _, name in ipairs(order) do
		local s = growth.new({ layout = { name }, thickness = { 0.2 } })
		local e = growth.break_energy(s, 1)
		t.ok(e > last, name .. " (" .. e .. " J) not above the one before it (" .. last .. " J)")
		last = e
	end
	local diamond = growth.break_energy(growth.new({ layout = { "diamond" } }), 1)
	for _, tp in ipairs(growth.TYPES) do
		if not fracture.MATERIALS[tp.name] or not fracture.MATERIALS[tp.name].fantasy then
			t.ok(growth.break_energy(growth.new({ layout = { tp.name } }), 1) <= diamond, tp.name .. " beats diamond")
		end
	end
end)

t.case("a wearing material gets weaker with every hit that fails to break it", function()
	for _, name in ipairs({ "glass", "brick", "concrete" }) do
		local s = growth.new({ layout = { name } })
		local wear = growth.TYPE_BY_NAME[name].wear
		t.ok(wear and wear > 0, name .. " has no wear")
		local full = growth.strength(s, 1)
		local last = full
		for n = 1, 4 do
			s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-6, last * 0.5, 1
			growth.step(s, 2e-3)
			t.eq(s.broken, 0)
			t.eq(s.wear[1], n)
			local now = growth.strength(s, 1)
			t.ok(math.abs(now - full * (1 - wear) ^ (n / 2)) < 1e-9, name .. " after " .. n .. " hits: " .. now)
			last = now
		end
	end
end)

t.case("a failed hit takes exactly the wall's wear share of its strength", function()
	local s = growth.new({ layout = { "steel" } })
	local full = growth.strength(s, 1)
	s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-3, full * 0.5, 1
	growth.step(s, 2e-3)
	t.ok(math.abs(growth.strength(s, 1) - full * math.sqrt(1 - growth.TYPE_BY_NAME.steel.wear)) < 1e-9)
end)

t.case("a wearing wall breaks with fewer crossings than one of equal strength that wears less", function()
	local function cost(name, thickness)
		local s = growth.new({ layout = { name }, thickness = { thickness } })
		s.height, s.velocity, s.gravity_dir = 0, 0, 1
		local n, t_ = 0, 0
		while s.broken == 0 and t_ < 600 do
			local v = s.velocity
			growth.step(s, 1 / 240)
			t_ = t_ + 1 / 240
			if (v < 0) ~= (s.velocity < 0) then n = n + 1 end
			if s.velocity > 0 and s.gravity_dir < 0 then turn(s, 1) end
			if s.velocity < 0 and s.gravity_dir > 0 then turn(s, -1) end
		end
		return n
	end
	-- Titanium thickened until it needs the speed concrete needs.
	local target = growth.strength(growth.new({ layout = { "concrete" } }), 1)
	local lo, hi = 0.01, 5
	for _ = 1, 100 do
		local mid = math.sqrt(lo * hi)
		if growth.strength(growth.new({ layout = { "titanium" }, thickness = { mid } }), 1) < target then lo = mid else hi = mid end
	end
	local thickness = math.sqrt(lo * hi)
	close(growth.strength(growth.new({ layout = { "titanium" }, thickness = { thickness } }), 1), target, 1e-6)
	t.ok(growth.TYPE_BY_NAME.concrete.wear > growth.TYPE_BY_NAME.titanium.wear)
	local wearing, lasting = cost("concrete"), cost("titanium", thickness)
	t.ok(wearing < lasting, "concrete " .. wearing .. " titanium " .. lasting)
end)

t.case("turn_height is where gravity stops the ball, and nil when gravity points along the motion", function()
	local s = growth.new()
	s.height, s.velocity, s.gravity_dir = 10, 40, -1
	t.ok(math.abs(growth.turn_height(s) - (10 + 40 * 40 / (2 * s.gravity))) < 1e-9)
	s.height, s.velocity, s.gravity_dir = 30, -8, 1
	t.ok(math.abs(growth.turn_height(s) - (30 - 64 / (2 * s.gravity))) < 1e-9)
	s.gravity_dir = -1
	t.eq(growth.turn_height(s), nil)
	s.height, s.velocity, s.gravity_dir = 10, 40, 1
	t.eq(growth.turn_height(s), nil)
end)

t.case("block_at gives the run of same-type walls a line belongs to", function()
	local s = growth.new({ layout = { "paper", "steel", "steel", "steel", "paper", "steel" } })
	local a, b = growth.block_at(s, 3)
	t.eq(a, 2); t.eq(b, 4)
	a, b = growth.block_at(s, 6)
	t.eq(a, 6); t.eq(b, 6)
	s.broken = 2
	a, b = growth.block_at(s, 3)
	t.eq(a, 3); t.eq(b, 4)
end)

t.case("breaking a wall weakens gravity a little, never below where it started", function()
	local s = growth.new({ layout = { "card", "card", "paper" } })
	s.gravity = s.base_gravity * 2
	local g = s.gravity
	s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-6, growth.strength(s, 1) * 3, 1
	growth.step(s, 1e-3)
	t.ok(s.broken >= 1)
	t.ok(math.abs(s.gravity - g * growth.BREAK_GRAVITY_LOSS ^ math.min(s.broken, 2)) < 1e-9, "gravity " .. s.gravity)
	-- Many walls at the starting gravity: it stays there.
	local w = {}
	for i = 1, 50 do w[i] = "card" end
	local s2 = growth.new({ layout = w })
	s2.height, s2.velocity, s2.gravity_dir = growth.first_unbroken(s2) - 1e-3, 1e5, 1
	growth.step(s2, 0.01)
	t.eq(s2.broken, 50)
	t.eq(s2.gravity, s2.base_gravity)
end)

t.case("breaking paper leaves gravity alone", function()
	local s = growth.new({ layout = { "paper", "paper", "paper" } })
	s.gravity = s.base_gravity * 2
	s.height, s.velocity, s.gravity_dir = growth.first_unbroken(s) - 1e-3, 500, 1
	growth.step(s, 0.01)
	t.eq(s.broken, 3)
	t.eq(s.gravity, s.base_gravity * 2)
end)

t.case("in air, a rising ball turns at the height drag and gravity allow, lower than in a vacuum", function()
	local s = growth.new({ medium = growth.AIR, gap = 40 })
	s.height, s.velocity, s.gravity_dir = 0, 25, -1
	local predicted = growth.turn_height(s)
	t.ok(predicted < 25 * 25 / (2 * s.gravity), "no lower than a vacuum")
	local top = 0
	for _ = 1, 240 * 10 do
		growth.step(s, 1 / 240)
		top = math.max(top, s.height)
		if s.velocity < 0 then break end
	end
	t.ok(s.velocity < 0, "never turned")
	t.ok(math.abs(top - predicted) < 1e-3, "rose to " .. top .. ", predicted " .. predicted)
end)

t.case("in air, pumping closes in on the top speed and never passes it", function()
	local s = growth.new({ medium = growth.AIR, layout = { "diamond" }, gap = 40 })
	local w = growth.top_speed(s)
	s.height, s.velocity, s.gravity_dir = 0, 0, 1
	local fastest = 0
	for _ = 1, 240 * 60 do
		growth.step(s, 1 / 240)
		if s.velocity > 0 and s.gravity_dir < 0 then turn(s, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then turn(s, -1) end
		fastest = math.max(fastest, math.abs(s.velocity))
		if s.broken > 0 then break end
	end
	t.ok(fastest < w, "passed the top speed: " .. fastest .. " >= " .. w)
	t.ok(fastest > 0.5 * w, "nowhere near the top speed: " .. fastest)
end)

t.case("a heavier or bigger ball has less drag and a higher top speed", function()
	local rubber = growth.new({ medium = growth.AIR })
	local iron = growth.new({ medium = growth.AIR, ball = "iron" })
	local big = growth.new({ medium = growth.AIR, radius = 2 })
	t.ok(growth.drag_k(iron) < growth.drag_k(rubber))
	t.ok(growth.top_speed(iron) > growth.top_speed(rubber))
	t.ok(growth.top_speed(big) > growth.top_speed(rubber))
	t.eq(growth.drag_k(growth.new()), 0)
	t.eq(growth.top_speed(growth.new()), math.huge)
end)

t.case("in air, time_to_hit and impact_speed agree with stepping the ball", function()
	local seed = 9
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _ = 1, 20 do
		local s = growth.new({ medium = growth.AIR })
		s.height = 1 + rnd() * (growth.first_unbroken(s) - 2)
		s.velocity = (rnd() * 2 - 1) * 120
		s.gravity_dir = rnd() < 0.5 and -1 or 1
		local t_hit, hit = growth.time_to_hit(s), growth.impact_speed(s)
		local hits, v_before = s.hits, nil
		growth.step(s, t_hit * (1 - 1e-9))
		v_before = math.abs(s.velocity)
		t.ok(math.abs(v_before - hit) < 1e-3 * math.max(1, hit), "impact " .. hit .. " vs " .. v_before)
		growth.step(s, t_hit * 2e-9 + 1e-9)
		t.ok(s.last_event ~= nil, "no hit at the predicted time")
	end
end)

t.case("in air, crossings_needed bounds pumping, and is huge for a wall above the top speed", function()
	local s = growth.new({ medium = growth.AIR, layout = { "card" } })
	t.ok(growth.crossings_needed(s, 1) < math.huge)
	local s2 = growth.new({ medium = growth.AIR, layout = { "diamond" } })
	t.eq(growth.crossings_needed(s2, 1), math.huge)
end)

-- A ball shot up through a water band from just below it, in air.
local function through_water(ball, radius, thickness, v0)
	local s = growth.new({ medium = growth.AIR, ball = ball, radius = radius,
		zones = { { from = 20, to = 20 + thickness, medium = 1000 } } })
	s.height, s.velocity, s.gravity_dir = 20 - 1e-6, v0, 1
	local t, inside = 0, nil
	while s.height < 20 + thickness and t < 5 do
		growth.step(s, 1 / 2000)
		t = t + 1 / 2000
		if s.velocity <= 0 then break end
	end
	return s
end

t.case("a water band takes a big share of the ball's speed", function()
	local s = through_water("rubber", 0.5, 2, 300)
	local kept = s.velocity / 300
	t.ok(kept > 0.3 and kept < 0.7, "kept " .. kept)
end)

t.case("a heavier ball keeps more of its speed through water", function()
	local rubber = through_water("rubber", 0.5, 2, 300)
	local iron = through_water("iron", 0.5, 2, 300)
	t.ok(iron.velocity > rubber.velocity, "iron " .. iron.velocity .. " rubber " .. rubber.velocity)
end)

t.case("in water a light ball is pushed back against gravity, a heavy one sinks", function()
	local s = growth.new({ medium = growth.AIR, zones = { { from = 0, to = 100, medium = 1000 } } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 50, 0, -1
	growth.step(s, 0.5)
	t.ok(s.height > 50, "rubber went down to " .. s.height)
	local h = growth.new({ medium = growth.AIR, ball = "tungsten", zones = { { from = 0, to = 100, medium = 1000 } } })
	h.broken = 100000
	h.height, h.velocity, h.gravity_dir = 50, 0, -1
	growth.step(h, 0.5)
	t.ok(h.height < 50, "tungsten went up to " .. h.height)
end)

t.case("the edge of a band is crossed exactly, both ways", function()
	local s = growth.new({ medium = growth.AIR, zones = { { from = 20, to = 25, medium = 1000 } } })
	s.height, s.velocity, s.gravity_dir = 10, 80, 1
	local t_hit = growth.time_to_hit(s)
	local hit = growth.impact_speed(s)
	growth.step(s, t_hit * (1 - 1e-9))
	t.ok(math.abs(math.abs(s.velocity) - hit) < 1e-3 * hit, "impact " .. hit .. " vs " .. s.velocity)
	t.eq(growth.medium_at(s, 22, 1), 1000)
	t.eq(growth.medium_at(s, 25, 1), growth.AIR)
	t.eq(growth.medium_at(s, 20, -1), growth.AIR)
end)

t.case("a diamond ball loses half the speed a break takes from another ball of its mass", function()
	for _, row in ipairs({ { "far above", 40 }, { "a hair above", 1.0001 } }) do
		local s = growth.new({ ball = "diamond", layout = { "steel", "steel" }, thickness = { 0.08 } })
		local need = growth.strength(s, 1)
		local hit = strike(s, need * row[2])
		local m, mp = ball_mass(s), fracture.plug_mass("steel", 0.08, 2 * s.radius)
		local residual = m / (m + mp) * math.sqrt(hit * hit - need * need)
		t.eq(s.broken, 1, row[1])
		close(s.velocity, hit - 0.5 * (hit - residual), 1e-5, row[1])
	end
end)

t.case("burn points are the oxidation points, and iron and tungsten also have melting points", function()
	local B = growth.BALLS
	t.eq(B.rubber.burns, 550)
	t.eq(B.iron.burns, 1100)
	t.eq(B.tungsten.burns, 1300)
	t.eq(B.diamond.burns, 1100)
	t.eq(B.iron.melts, 1811)
	t.eq(B.tungsten.melts, 3695)
	for name, ball in pairs(B) do
		t.eq(growth.new({ ball = name }).ball.burns, ball.burns, name)
	end
end)

t.case("a material change takes the new material's own top speed", function()
	local names = { "rubber", "iron", "tungsten", "diamond" }
	for _, a in ipairs(names) do
		for _, b in ipairs(names) do
			if a ~= b then
				local s = growth.new({ medium = growth.AIR, ball = a })
				growth.become(s, b)
				local fresh = growth.new({ medium = growth.AIR, ball = b })
				t.eq(s.ball.name, b)
				t.ok(math.abs(growth.top_speed(s) - growth.top_speed(fresh)) < 1e-9, a .. " -> " .. b)
			end
		end
	end
end)

t.case("the same material stacks up to five times, each stack denser", function()
	local s = growth.new({ medium = growth.AIR })
	local last = 0
	for n = 1, growth.MAX_STACKS do
		growth.become(s, "iron")
		t.eq(s.ball.name, "iron")
		t.eq(s.ball.stacks, n)
		t.ok(s.ball.density > last)
		last = s.ball.density
	end
	t.eq(growth.become(s, "iron"), nil)
	t.eq(s.ball.stacks, growth.MAX_STACKS)
	-- 5x iron is still lighter than 1x tungsten, which starts over at one stack.
	t.ok(s.ball.density < growth.BALLS.tungsten.density)
	t.eq(growth.become(s, "tungsten"), "become")
	t.eq(s.ball.stacks, 1)
end)

t.case("any other material turns the ball into 1x of it, losing its stacks", function()
	local s = growth.new({ medium = growth.AIR })
	for _ = 1, 3 do growth.become(s, "diamond") end
	t.eq(s.ball.stacks, 3)
	t.eq(growth.become(s, "tungsten"), "become")
	t.eq(s.ball.name, "tungsten")
	t.eq(s.ball.stacks, 1)
	t.eq(s.ball.density, growth.BALLS.tungsten.density)
	t.eq(growth.become(s, "iron"), "become")
	t.eq(s.ball.density, growth.BALLS.iron.density)
	t.eq(growth.become(s, "iron"), "stack")
	t.eq(s.ball.stacks, 2)
end)

t.case("picking materials never leaves extra density behind", function()
	local s = growth.new({ medium = growth.AIR })
	for _, m in ipairs({ "diamond", "tungsten", "iron", "diamond", "tungsten", "tungsten" }) do growth.become(s, m) end
	t.eq(s.ball.name, "tungsten")
	t.eq(s.ball.stacks, 2)
	t.ok(math.abs(s.ball.density - growth.BALLS.tungsten.density * (1 + growth.STACK_GAIN)) < 1e-9)
	t.eq(growth.ABSORB, nil)
end)

t.case("tungsten x5 picking one diamond becomes diamond 1, and other metals switch it again", function()
	local s = growth.new({ medium = growth.AIR })
	for _ = 1, 5 do growth.become(s, "tungsten") end
	growth.become(s, "diamond")
	t.eq(s.ball.name, "diamond")
	t.eq(s.ball.stacks, 1)
	growth.become(s, "iron")
	t.eq(s.ball.name, "iron")
	t.eq(s.ball.stacks, 1)
	t.eq(growth.is_super(s), false)
end)

t.case("every wall wears with each hit that fails to break it", function()
	for _, tp in ipairs(growth.TYPES) do
		if growth.is_wall(tp) then t.ok(tp.wear and tp.wear > 0, tp.name .. " does not wear") end
	end
end)

t.case("paper in or just above water is all but dissolved; walls are not", function()
	local s = growth.new({ medium = growth.AIR, layout = { "paper", "steel", "paper", "paper" },
		zones = { { from = growth.DEFAULT_GAP + 3, to = growth.DEFAULT_GAP + 3.5, medium = 1000 } } })
	local dry = growth.new({ medium = growth.AIR, layout = { "paper", "steel", "paper", "paper" } })
	t.eq(growth.strength(s, 1), growth.strength(dry, 1))
	t.eq(growth.strength(s, 2), growth.strength(dry, 2))
	t.ok(math.abs(growth.strength(s, 3) - growth.strength(dry, 3) * growth.DISSOLVED) < 1e-9)
	t.ok(math.abs(growth.strength(s, 4) - growth.strength(dry, 4) * growth.DISSOLVED) < 1e-9)
end)

t.case("five stacks make a super ball: it breaks at 1 / power of the plain speed and loses less, diamond most of all", function()
	local function super(name)
		local s = growth.new({ layout = { "steel", "steel" } })
		for _ = 1, growth.MAX_STACKS do growth.become(s, name) end
		return s
	end
	local plain = growth.new({ layout = { "steel" } })
	growth.become(plain, "iron")
	t.eq(growth.is_super(plain), false)
	t.eq(growth.power(plain), 1)
	local iron, diamond = super("iron"), super("diamond")
	t.ok(growth.is_super(iron) and growth.is_super(diamond))
	t.ok(growth.power(diamond) > growth.power(iron) and growth.power(iron) > 1)
	-- The break test is hit^2 x power^2 >= strength^2: a hair either side of strength / power.
	local share = {}
	for name, ball in pairs({ iron = iron, diamond = diamond }) do
		local need, power = growth.strength(ball, 1), growth.power(ball)
		local under, over = super(name), super(name)
		strike(under, need / power * (1 - 1e-4))
		t.eq(under.broken, 0, name .. " under")
		strike(over, need / power * (1 + 1e-4))
		t.eq(over.broken, 1, name .. " over")
		-- Far above the need a plain ball keeps m / (m + plug) of its speed; a super ball loses a smaller part.
		local fast = super(name)
		local v = 1000 * need
		local hit = strike(fast, v)
		local m, mp = ball_mass(fast), fracture.plug_mass("steel", 0.05, 2 * fast.radius)
		share[name] = (hit - fast.velocity) / (hit * mp / (m + mp))
	end
	t.ok(share.diamond < share.iron and share.iron < 0.99, "diamond " .. share.diamond .. " iron " .. share.iron)
	-- A plain iron ball in the same blow loses the whole Recht-Ipson share.
	local plain_fast = growth.new({ ball = "iron", layout = { "steel", "steel" } })
	local hit = strike(plain_fast, 1000 * growth.strength(plain_fast, 1))
	local m, mp = ball_mass(plain_fast), fracture.plug_mass("steel", 0.05, 2 * plain_fast.radius)
	close((hit - plain_fast.velocity) / (hit * mp / (m + mp)), 1, 1e-3)
end)

t.case("elastic charges stop at five", function()
	local s = growth.new()
	for _ = 1, 10 do growth.add_spring(s, 2) end
	t.eq(s.spring, growth.MAX_SPRING)
end)

t.case("extra gravity and mass fade back toward where they started", function()
	local s = growth.new({ medium = growth.AIR })
	s.gravity, s.radius = s.base_gravity * 4, growth.BASE_RADIUS * 3
	growth.relax(s, growth.RELAX)
	t.ok(s.gravity < s.base_gravity * 4 and s.gravity > s.base_gravity)
	t.ok(math.abs((s.gravity - s.base_gravity) / (3 * s.base_gravity) - math.exp(-1)) < 1e-9)
	for _ = 1, 100 do growth.relax(s, growth.RELAX) end
	t.ok(math.abs(s.gravity - s.base_gravity) < 1e-6)
	t.ok(math.abs(s.radius - growth.BASE_RADIUS) < 1e-6)
	-- Below the start nothing moves.
	s.gravity = s.base_gravity
	growth.relax(s, 5)
	t.eq(s.gravity, s.base_gravity)
end)

t.case("a zone's drag and its buoyancy come from different densities", function()
	-- Thin drag, but buoyed like water: a rubber ball rises against gravity.
	local s = growth.new({ medium = growth.AIR, zones = { { from = 0, to = 100, medium = 5, real = 1000, kind = "water" } } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 50, 0, -1
	growth.step(s, 0.5)
	t.ok(s.height > 50)
	t.eq(growth.zone_at(s, 50, 1).kind, "water")
end)

local function water_above(from, to)
	return { from = from, to = to, medium = 8, real = 1000, kind = "water" }
end

t.case("a slow rubber ball entering water is turned back and the water wears", function()
	local z = water_above(100, 300)
	local s = growth.new({ medium = growth.AIR, zones = { z } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 99, 30, 1
	for _ = 1, 600 do growth.step(s, 1 / 60) end
	t.ok(s.height < 300, "crossed at " .. s.height)
	t.ok((z.pushes or 0) >= 1, "never pushed back")
	t.ok(growth.lift(z) < growth.LIFT)
end)

t.case("a fast ball crosses water on its first try", function()
	local z = water_above(100, 140)
	local s = growth.new({ medium = growth.AIR, zones = { z } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 99, 400, 1
	for _ = 1, 120 do growth.step(s, 1 / 60) end
	t.ok(s.height > 140 or s.velocity > 0 and s.height > 140, "stuck at " .. s.height)
	t.eq(z.pushes or 0, 0)
end)

t.case("worn water lets the rubber ball through: lift falls below its density ratio", function()
	local z = water_above(100, 300)
	local s = growth.new({ medium = growth.AIR })
	local tries = 0
	while growth.lift(z) * 1000 / s.ball.density >= 1 - growth.MIN_PULL do
		z.pushes = (z.pushes or 0) + 1
		tries = tries + 1
		t.ok(tries < 50, "lift never wears")
	end
	t.ok(tries >= 2, "water gives way after " .. tries .. " push-backs")
end)

t.case("honey pushes back harder than water, and iron sinks in both", function()
	local function net_rise(ball, real)
		local s = growth.new({ medium = growth.AIR, ball = ball, zones = { { from = 0, to = 200, medium = 5, real = real } } })
		s.broken = 100000
		s.height, s.velocity, s.gravity_dir = 100, 0, 1
		growth.step(s, 0.5)
		return s.height - 100
	end
	t.ok(net_rise("rubber", 1420) < net_rise("rubber", 1000), "honey")
	t.ok(net_rise("rubber", 1000) < 0, "water")
	t.ok(net_rise("iron", 1000) > 0 and net_rise("iron", 1420) > 0, "iron")
end)

t.case("a ball barely reaching a liquid's surface floats there until gravity turns", function()
	local z = water_above(100, 300)
	local s = growth.new({ medium = growth.AIR, zones = { z } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 100 - 1e-6, 0.01, 1
	for _ = 1, 600 do growth.step(s, 1 / 60) end
	t.ok(math.abs(s.height - 100) < 1, "drifted to " .. s.height)
	t.ok(s.velocity == s.velocity and math.abs(s.velocity) < 1, "speed " .. s.velocity)
	growth.shift(s, -1)
	growth.step(s, 1)
	t.ok(s.height < 99, "did not fall after the shift: " .. s.height)
end)

t.case("a resting ball in water never hangs a step", function()
	local s = growth.new({ medium = growth.AIR, zones = { water_above(0, 300) } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 150, 0, 1
	local t0 = os.clock()
	for _ = 1, 600 do growth.step(s, 1 / 60) end
	t.ok(os.clock() - t0 < 1, "slow: " .. (os.clock() - t0) .. " s")
	t.ok(s.height == s.height)
end)

t.case("paper inside a liquid and just above it is all but dissolved", function()
	local layout = {}
	for i = 1, 200 do layout[i] = "paper" end
	local z = { from = growth.DEFAULT_GAP + 50, to = growth.DEFAULT_GAP + 100, medium = 8, real = 1000, kind = "water" }
	local s = growth.new({ medium = growth.AIR, layout = layout, zones = { z } })
	local dry = growth.new({ medium = growth.AIR, layout = layout })
	t.eq(growth.strength(s, 10), growth.strength(dry, 10))
	t.ok(math.abs(growth.strength(s, 75) - growth.strength(dry, 75) * growth.DISSOLVED) < 1e-9)
	t.ok(math.abs(growth.strength(s, 100 + growth.DRIP) - growth.strength(dry, 100 + growth.DRIP) * growth.DISSOLVED) < 1e-9)
	t.ok(math.abs(growth.strength(s, 150) - growth.strength(dry, 150) * growth.WET) < 1e-9)
end)

t.case("a light ball crosses a big water zone slowly, a heavy one cuts through", function()
	local function kept(ball, radius)
		local z = { from = 10, to = 210, medium = 1000 * 8 / 200, real = 1000, kind = "water" }
		local s = growth.new({ medium = growth.AIR, ball = ball, radius = radius, zones = { z }, layout = {}, gravity = 1e-3 })
		s.height, s.velocity, s.gravity_dir = 10 - 1e-6, 600, 1
		while s.height < 210 and s.velocity > 0 do growth.step(s, 1 / 500) end
		return s.velocity / 600
	end
	t.ok(kept("rubber", 0.5) < 0.15, "rubber kept " .. kept("rubber", 0.5))
	t.ok(kept("tungsten", 1) > 0.85, "tungsten kept " .. kept("tungsten", 1))
end)

t.case("acceleration is gravity in a vacuum, and drag opposes the motion", function()
	local s = growth.new()
	s.velocity, s.gravity_dir = 10, -1
	t.eq(growth.acceleration(s), -s.gravity)
	local a = growth.new({ medium = growth.AIR })
	a.broken = 100000
	a.height, a.velocity, a.gravity_dir = 50, 100, -1
	t.ok(growth.acceleration(a) < -a.gravity, "drag adds to gravity against an upward ball")
	a.velocity = -100
	t.ok(growth.acceleration(a) > -a.gravity, "drag pushes up on a falling ball")
	a.velocity = -growth.top_speed(a)
	t.ok(math.abs(growth.acceleration(a)) < 1e-6 * a.gravity, "no acceleration at top speed")
end)

t.case("in water a rubber ball accelerates against gravity", function()
	local s = growth.new({ medium = growth.AIR, zones = { { from = 0, to = 100, medium = 5, real = 1000 } } })
	s.broken = 100000
	s.height, s.velocity, s.gravity_dir = 50, 0, -1
	t.ok(growth.acceleration(s) > 0)
end)

t.case("a new ball starts at rest at a standing person's height", function()
	local s = growth.new()
	t.eq(s.height, growth.START_HEIGHT)
	t.eq(s.velocity, 0)
	t.ok(growth.START_HEIGHT > 1.6 and growth.START_HEIGHT < 1.9)
	t.eq(s.gravity_dir, -1)
	t.eq(s.gravity, growth.DEFAULT_GRAVITY)
end)

t.case("dropped from a person's height the ball hits the floor at about 21 km/h, and breaks nothing alone", function()
	local s = growth.new({ layout = { "card", "paper" } })
	local hit
	for _ = 1, 2400 do
		local v = s.velocity
		growth.step(s, 1 / 240)
		if v < 0 and s.velocity >= 0 and not hit then hit = -v end
	end
	t.ok(hit and math.abs(hit - math.sqrt(2 * s.gravity * growth.START_HEIGHT)) < 0.05 * hit, "hit " .. tostring(hit))
	t.eq(s.broken, 0)
end)

-- Drops a ball of `name` from START_HEIGHT with gravity down and returns the
-- hit speed of its first floor hit, the speed it leaves with and the height
-- of its first apex.
local function first_bounce(name)
	local s = growth.new({ ball = name })
	local hit, leave, apex = nil, nil, 0
	for _ = 1, 20000 do
		local v = s.velocity
		growth.step(s, 1 / 1000)
		if not hit and v < 0 and s.velocity >= 0 then hit, leave = -v, s.velocity end
		if hit then
			if s.velocity < 0 then break end
			apex = math.max(apex, s.height)
		end
	end
	return hit, leave, apex, s
end

t.case("every ball material has a coefficient of restitution between 0 and 1", function()
	for name, def in pairs(growth.BALLS) do
		t.ok(type(def.restitution) == "number", name .. " has no restitution")
		t.ok(def.restitution > 0 and def.restitution < 1, name .. " restitution " .. tostring(def.restitution))
	end
end)

t.case("rubber dropped from a person's height bounces to under half of it", function()
	local _, _, apex = first_bounce("rubber")
	local r, drop = growth.BASE_RADIUS, growth.START_HEIGHT - growth.BASE_RADIUS
	t.ok(apex - r > 0.3 * drop, "bounced only " .. apex - r .. " m")
	t.ok(apex - r < 0.5 * drop, "bounced to " .. apex - r .. " m of " .. drop)
end)

t.case("a floor bounce leaves with the material's restitution times the hit speed", function()
	for name, def in pairs(growth.BALLS) do
		local hit, leave = first_bounce(name)
		close(leave, def.restitution * hit, 5e-3, name)
	end
end)

t.case("iron, tungsten and diamond bounce no higher than rubber", function()
	local _, _, rubber = first_bounce("rubber")
	for _, name in ipairs({ "iron", "tungsten", "diamond" }) do
		local _, _, apex = first_bounce(name)
		t.ok(apex < rubber, name .. " bounced to " .. apex .. " m, rubber to " .. rubber .. " m")
	end
end)

t.case("a floor bounce records the full hit speed in the contact", function()
	local hit, leave, _, s = first_bounce("rubber")
	t.ok(leave < hit)
	t.ok(s.contact, "no contact")
	t.eq(s.contact.height, s.radius)
end)

t.case("a bounce off an unbreakable line keeps the ball's restitution of its speed, and a perfect shift the whole", function()
	local s = growth.new({ layout = { "diamond" } })
	s.height = growth.first_unbroken(s) - 1e-6
	s.velocity, s.gravity_dir = 40, 1
	local hit = growth.impact_speed(s)
	growth.step(s, 1e-5)
	t.eq(s.last_event, "bounce")
	close(-s.velocity, hit * growth.restitution(s), 1e-5)
	close(s.contact.velocity, -hit, 1e-5)
end)

t.case("a charged spring floor sends the ball back faster than it hit, and the charge is spent", function()
	local s = growth.new()
	s.spring = 1
	s.height, s.velocity = 1e-6, -20
	growth.step(s, 1e-5)
	t.eq(s.last_event, "spring")
	t.eq(s.spring, 0)
	close(s.velocity, 20 * growth.SPRING_BOOST, 1e-3)
	close(s.contact.velocity, s.velocity, 1e-5)
end)

t.case("a ball left alone settles to rest on the floor, and nothing breaks", function()
	for name in pairs(growth.BALLS) do
		local s = growth.new({ ball = name })
		local floor_hits = 0
		for _ = 1, 60 * 120 do
			local v = s.velocity
			growth.step(s, 1 / 120)
			if v < 0 and s.velocity >= 0 then floor_hits = floor_hits + 1 end
			t.ok(s.height >= -1e-9, name .. " below the floor: " .. s.height)
		end
		t.eq(s.velocity, 0, name)
		t.eq(s.height, s.radius, name)
		t.eq(s.broken, 0, name)
		t.ok(floor_hits >= 2 and floor_hits < 40, name .. " bounced " .. floor_hits .. " times")
	end
end)

t.case("a ball at rest on the floor rises when gravity shifts up", function()
	local s = growth.new()
	for _ = 1, 60 * 120 do growth.step(s, 1 / 120) end
	t.eq(s.velocity, 0)
	growth.shift(s, 1)
	growth.step(s, 0.5)
	t.ok(s.height > 0.5 and s.velocity > 0, "height " .. s.height .. " velocity " .. s.velocity)
end)

t.case("rewind puts the ball back on its bounce at full speed, and only while the bounce is recent", function()
	local s = growth.new()
	s.height, s.velocity = 1e-6, -50
	growth.step(s, 1e-5)
	growth.step(s, 0.05)
	t.ok(s.velocity < 0.7 * 50, "no loss to undo: " .. s.velocity)
	local age = growth.rewind(s, 0.12)
	t.ok(age and math.abs(age - 0.05) < 1e-4, "age " .. tostring(age))
	t.eq(s.height, s.radius)
	close(s.velocity, 50, 1e-5)
	t.eq(s.contact.age, 0)
	growth.step(s, 0.5)
	t.eq(growth.rewind(s, 0.12), nil)
end)

t.case("the starting ball is a 22 cm solid rubber ball of about 6.1 kg, dropped from a person's hand", function()
	local s = growth.new()
	close(s.radius * 2, 0.22, 1e-9)
	close(growth.BASE_RADIUS, 0.11, 1e-9)
	t.ok(math.abs(growth.mass(s) - 6.1) < 0.1, "mass " .. growth.mass(s))
	t.eq(s.height, 1.75)
	t.eq(s.gap, 2)
	t.eq(s.gravity, 9.80665)
end)

-- A fresh state with a wall of `name` at `thick` metres as line 1, the ball just under it.
local function under_wall(name, thick, extra)
	local cfg = { layout = { name, "paper" }, thickness = { thick }, medium = extra and extra.medium or 0 }
	local s = growth.new(cfg)
	s.height = growth.first_unbroken(s) - 0.001
	s.gravity_dir = 1
	return s
end

t.case("a ball held against a wall by gravity loses energy at each rebound and never grinds the wall down", function()
	for _, medium in ipairs({ 0, growth.AIR }) do
		local s = under_wall("stone", 0.2, { medium = medium })
		local need = growth.strength(s, 1)
		s.velocity = 0.05 * need
		for _ = 1, 20000 do growth.step(s, 1 / 120) end
		t.eq(s.broken, 0, "broke at medium " .. medium)
		t.eq(s.wear[1] or 0, 0, "tapped wear at medium " .. medium)
	end
end)

t.case("a failed hit wears a wall only when it reaches WEAR_MIN of the speed the wall needs", function()
	local need = growth.strength(under_wall("brick", 0.2), 1)
	local function wear_after(share)
		local s = under_wall("brick", 0.2)
		s.velocity = share * need
		s.height = growth.first_unbroken(s) - 1e-9
		local hit = growth.impact_speed(s)
		growth.step(s, 1e-4)
		t.eq(s.last_event, "bounce")
		t.ok(hit > 0)
		return s.wear[1] or 0
	end
	t.eq(wear_after(growth.WEAR_MIN - 0.05), 0)
	t.eq(wear_after(growth.WEAR_MIN + 0.05), 1)
end)

t.case("a ball at rest at a line with gravity up never breaks it, in a vacuum or in air", function()
	for _, medium in ipairs({ 0, growth.AIR }) do
		local s = under_wall("titanium", 0.02, { medium = medium })
		s.height = growth.first_unbroken(s)
		s.velocity = 0
		growth.step(s, 1 / 60)
		t.eq(s.broken, 0, "medium " .. medium)
	end
end)

t.case("the plug is carried on once: the break costs the wall's energy, the plug takes its momentum share after", function()
	local s = growth.new({ layout = { "stone", "paper" }, thickness = { 3 } })
	local need = growth.strength(s, 1)
	close(need, math.sqrt(2 * fracture.energy("stone", 3, 2 * s.radius) / growth.mass(s)), 1e-9)
	s.height = growth.first_unbroken(s) - 1e-6
	s.gravity_dir = 1
	s.velocity = 3 * need
	growth.step(s, 1e-5)
	t.eq(s.broken, 1)
	local m, plug = growth.mass(s), growth.plug_mass(s, 1)
	close(s.velocity, m / (m + plug) * math.sqrt(9 * need * need - need * need), 1e-3)
end)

t.case("the plug in a break is sized by the ball's own diameter", function()
	local s = growth.new({ layout = { "brick" }, thickness = { [1] = 0.05 } })
	t.eq(growth.plug_mass(s, 1), fracture.plug_mass("brick", 0.05, 2 * s.radius))
end)

t.case("no line type changes the ball's size", function()
	for _, lt in ipairs(growth.TYPES) do t.ok(not lt.grow, lt.name .. " grows the ball") end
	t.eq(growth.TYPE_BY_NAME.mass, nil)
end)

return t.finish()
