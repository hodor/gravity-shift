-- Tests for main/run.lua: score chains and moving between tunnels.
local growth = require("main.growth")
local levels = require("main.levels")
local run = require("main.run")

-- A run of level 1 whose first twelve lines are plain paper, so a case can
-- set the ball up in open air; level 1 itself opens with the ceiling of a house.
local function plain_run()
	local r = run.new(1)
	for i = 1, 12 do
		r.state.layout[i] = growth.TYPE_BY_NAME.paper
		r.state.thickness[i] = nil
	end
	return r
end
local t = require("test.harness")

t.case("a chain of n lines scores n * (n + 1) / 2", function()
	t.eq(run.chain_points(0, 1), 1)
	t.eq(run.chain_points(0, 4), 10)
	t.eq(run.chain_points(4, 6), 11) -- 5 + 6
	t.eq(run.chain_points(0, 1000), 500500)
end)

t.case("a run starts in tunnel 1 with no score", function()
	local r = plain_run()
	t.eq(r.tunnel, 1)
	t.eq(r.score, 0)
	t.eq(r.chain, 0)
	t.eq(r.done, false)
end)

t.case("lines broken in one flight grow one chain and score it", function()
	local r = plain_run()
	local s = r.state
	s.height = growth.first_unbroken(s) - 1e-6
	s.velocity = growth.strength(s, 10) * 1.5 -- through the 10 paper lines, short of the card
	growth.shift(s, 1)
	local points = 0
	while r.state.broken < 10 do points = points + run.step(r, 1 / 240).points end
	t.eq(r.chain, 10)
	t.eq(r.score, run.chain_points(0, 10))
	t.eq(points, r.score)
end)

-- Adversarial where: the chain survives a bounce because the wall used as unbreakable is breakable under the energy law.
t.case("a bounce off an unbreakable line ends the chain", function()
	local r = plain_run()
	local s = r.state
	-- Ten paper lines, then a steel wall ten metres thick that no speed in air reaches.
	s.layout[11] = growth.TYPE_BY_NAME.steel
	s.thickness[11] = 10
	t.ok(growth.strength(s, 11) > 1e4, "wall is not out of reach: " .. growth.strength(s, 11))
	s.height = growth.first_unbroken(s) - 1e-6
	s.velocity = 30
	growth.shift(s, 1)
	local ended
	for _ = 1, 600 do
		local e = run.step(r, 1 / 120)
		if e.chain_ended then ended = e.chain_ended; break end
	end
	t.eq(ended, 10)
	t.eq(r.chain, 0)
end)

t.case("clearing a tunnel and flying past it moves to the next tunnel at the same speed", function()
	local r = plain_run()
	local s = r.state
	s.broken = #s.layout
	s.height = growth.first_unbroken(s) - 1 + run.EXIT_LINES - 1
	s.velocity = 60 -- under the ball's top speed in air, so drag does not slow it
	s.gravity_dir = 1
	local e = run.step(r, 0.1)
	t.eq(e.tunnel_changed, true)
	t.eq(r.tunnel, 2)
	t.eq(r.state.broken, 0)
	t.ok(r.state.height == r.state.radius and r.state.velocity > 60 and r.state.velocity < 62,
		"entered at " .. r.state.velocity)
end)

t.case("the score carries across tunnels", function()
	local r = plain_run()
	r.score = 1234
	local s = r.state
	s.broken = #s.layout
	s.height = growth.first_unbroken(s) - 1 + run.EXIT_LINES - 1
	s.velocity, s.gravity_dir = 100, 1
	run.step(r, 0.1)
	t.eq(r.score, 1234)
end)

t.case("leaving the last tunnel finishes the run", function()
	local r = plain_run()
	r.tunnel = levels.tunnel_count(1)
	r.state = growth.new({ layout = levels.layout(1, r.tunnel) })
	local s = r.state
	s.broken = #s.layout
	s.height = growth.first_unbroken(s) - 1 + run.EXIT_LINES - 1
	s.velocity, s.gravity_dir = 100, 1
	local e = run.step(r, 0.1)
	t.eq(e.done, true)
	t.eq(r.done, true)
end)

-- Puts the run's ball past the exit of its cleared tunnel, moving up.
local function at_exit(r, speed, dir, gravity)
	local s = r.state
	s.broken = #s.layout
	s.height = growth.first_unbroken(s) - 1 + run.EXIT_LINES + 0.5
	s.velocity, s.gravity_dir, s.gravity = speed, dir, gravity
end

t.case("a new tunnel keeps the gravity the player set, its way and its strength", function()
	for _, dir in ipairs({ -1, 1 }) do
		local r = plain_run()
		at_exit(r, 200, dir, 37)
		local events = run.step(r, 1e-4)
		t.eq(events.tunnel_changed, true)
		t.eq(r.state.gravity_dir, dir)
		-- Extra gravity fades toward the base over the step, a hair under 37.
		t.ok(math.abs(r.state.gravity - 37) < 1e-2, "gravity " .. r.state.gravity)
	end
end)

t.case("entering a tunnel with gravity down, the ball rises no higher than gravity allows", function()
	local r = plain_run()
	-- 20 m/s lifts the ball 20 m at most; the tunnel's first wall is its ceiling 3 m up, which stops it.
	at_exit(r, 20, -1, growth.DEFAULT_GRAVITY)
	run.step(r, 1e-4)
	local s, top, last_v = r.state, 0, r.state.velocity
	for _ = 1, 3000 do
		run.step(r, 1 / 120)
		-- Gravity pulls down the whole way, so the climb only ever slows.
		if r.state.velocity > 0 and last_v > 0 then
			t.ok(r.state.velocity <= last_v + 1e-9, "sped up while rising: " .. r.state.velocity)
		end
		last_v = r.state.velocity
		top = math.max(top, r.state.height)
		if r.state.velocity < 0 and r.state.height < 1 then break end
	end
	t.eq(r.tunnel, 2)
	t.ok(top > 2 and top <= 20 * 20 / (2 * s.gravity) + 1e-6, "rose to " .. top)
end)

t.case("breaking a gravity core reports it", function()
	local r = plain_run()
	local s = r.state
	s.layout[s.broken + 1] = growth.TYPE_BY_NAME.core
	s.height = growth.first_unbroken(s) - 1e-3
	s.velocity, s.gravity_dir = growth.strength(s, s.broken + 1) * 1.01, 1
	local events = run.step(r, 0.05)
	t.eq(events.gravity_up, true)
end)

t.case("a late shift or a shift along the motion is a mistake that weakens gravity a bit", function()
	local r = plain_run()
	local s = r.state
	s.gravity = s.base_gravity * 2
	local L = growth.first_unbroken(s)
	-- Past the middle of the climb, gravity still down.
	s.height, s.velocity, s.gravity_dir = L * 0.8, 10, -1
	local g = s.gravity
	local _, kind = run.shift(r)
	t.eq(kind, "mistake")
	t.ok(math.abs(s.gravity - g * run.MISTAKE_LOSS) < 1e-9)
	-- Gravity already along the motion (up while rising).
	s.height, s.velocity, s.gravity_dir = L * 0.2, 10, 1
	g = s.gravity
	_, kind = run.shift(r)
	t.eq(kind, "mistake")
	t.ok(s.gravity < g)
end)

-- Adversarial where: a mistake multiplies past Earth's gravity, or clamps to a stale base, when the 0.98 factor lands just under it.
t.case("mistakes never take gravity below Earth's", function()
	t.eq(growth.DEFAULT_GRAVITY, 9.80665)
	-- Each row starts at a strength; every mistake after it stays at or above 9.80665.
	-- 1.01 x Earth is the boundary case: one mistake's 0.98 factor lands under it.
	local starts = { 3 * growth.DEFAULT_GRAVITY, 1.01 * growth.DEFAULT_GRAVITY, growth.DEFAULT_GRAVITY }
	for _, start in ipairs(starts) do
		local r = plain_run()
		local s = r.state
		t.eq(s.base_gravity, 9.80665)
		s.gravity = start
		for n = 1, 200 do
			s.height, s.velocity, s.gravity_dir = 5, 10, 1 -- gravity already along the motion
			local _, kind = run.shift(r)
			t.eq(kind, "mistake", "shift " .. n .. " from " .. start)
			t.ok(s.gravity >= 9.80665, "gravity " .. s.gravity .. " after " .. n .. " from " .. start)
		end
		t.eq(s.gravity, 9.80665, "settled from " .. start)
	end
end)

t.case("an OK shift leaves gravity's strength alone", function()
	local r = plain_run()
	local s = r.state
	local L = growth.first_unbroken(s)
	s.height, s.velocity, s.gravity_dir = L * 0.3, 10, -1
	local g = s.gravity
	local value, kind = run.shift(r)
	t.ok(value > 0 and value < run.PERFECT, "value " .. value)
	t.eq(kind, nil)
	t.eq(s.gravity, g)
end)

t.case("shifting up toward the exit of a cleared tunnel is no mistake", function()
	local r = plain_run()
	local s = r.state
	s.broken = #s.layout
	s.height, s.velocity, s.gravity_dir = 10, 5, -1
	local _, kind = run.shift(r)
	t.ok(kind ~= "mistake")
end)

t.case("a new level carries the ball's power: speed, gravity and spring charges", function()
	local carry = { velocity = 321, gravity = 55, gravity_dir = -1, spring = 2 }
	local r = run.new(2, nil, carry)
	t.eq(r.state.velocity, 321)
	t.eq(r.state.gravity, 55)
	t.eq(r.state.gravity_dir, -1)
	t.eq(r.state.spring, 2)
	t.eq(r.state.height, r.state.radius)
end)

t.case("spring events: charged when a spring breaks, used when the floor throws the ball", function()
	local r = plain_run()
	local s = r.state
	s.layout[s.broken + 1] = growth.TYPE_BY_NAME.spring
	s.height = growth.first_unbroken(s) - 1e-3
	s.velocity, s.gravity_dir = growth.strength(s, s.broken + 1) * 1.01, 1
	t.eq(run.step(r, 0.05).spring_charged, true)
	s.height, s.velocity, s.gravity_dir = 1e-3, -40, -1
	t.eq(run.step(r, 1e-3).spring_used, true)
end)

-- The layout of a state as type names, to build a matching state.
local function names(s)
	local out = {}
	for i, lt in ipairs(s.layout) do out[i] = lt.name end
	return out
end

-- A ball just after a floor bounce, rising with gravity still down, in a
-- tunnel whose first line is far away.
local function just_bounced(age)
	local r = plain_run()
	local s = r.state
	s.height, s.velocity, s.gravity_dir = 1e-6, -6, -1
	run.step(r, 2e-6) -- bounce off the floor
	run.step(r, age)
	return r, s
end

-- Adversarial where: a perfect shift keeps a gain factor above 1, or resets boosted gravity, instead of leaving the strength as it was.
t.case("a perfect shift is graded perfect and leaves gravity's strength alone", function()
	t.eq(run.PERFECT_GAIN, 1)
	-- Each row builds a state where the shift is perfect and the strength to compare with.
	local rows = {
		{ "at the floor", function()
			local r = plain_run()
			local s = r.state
			s.height, s.velocity, s.gravity_dir = 0.01, 30, -1 -- just bounced off the floor
			return r, s.gravity
		end },
		{ "with core-boosted gravity", function()
			local r = plain_run()
			local s = r.state
			s.gravity = s.base_gravity * 2.5
			s.height, s.velocity, s.gravity_dir = 0.01, 30, -1
			return r, s.gravity
		end },
		{ "a moment after a bounce", function()
			local r = just_bounced(0.08)
			r.state.gravity = r.state.base_gravity * 1.7
			return r, r.state.gravity
		end },
	}
	for _, row in ipairs(rows) do
		local r, g = row[2]()
		local s = r.state
		local value, kind = run.shift(r)
		t.eq(kind, "perfect", row[1])
		t.ok(value >= run.PERFECT, row[1] .. ": value " .. value)
		t.eq(s.gravity, g, row[1])
		t.eq(s.gravity_dir, 1, row[1])
	end
end)

-- Adversarial where: a held perfect shift scales gravity when it lands, on top of the fade the elapsed time already causes.
t.case("a perfect shift held for the bounce leaves gravity to fade back by time alone", function()
	local r = plain_run()
	local s = r.state
	s.gap = 40 -- the first wall is out of reach of the bounce: nothing breaks and takes gravity
	s.gravity = s.base_gravity * 2.5
	local g0, base = s.gravity, s.base_gravity
	s.height, s.velocity, s.gravity_dir = 3, -60, -1 -- falling, about to bounce
	local _, kind = run.shift(r)
	t.eq(kind, "perfect")
	local elapsed = 0.3
	run.step(r, elapsed)
	t.eq(s.gravity_dir, 1)
	local faded = base + (g0 - base) * math.exp(-elapsed / growth.RELAX)
	t.ok(math.abs(s.gravity - faded) < 1e-6, "gravity " .. s.gravity .. " vs faded " .. faded)
end)

t.case("a shift a moment after a bounce counts as made at the bounce: perfect", function()
	local r, s = just_bounced(0.08)
	t.ok(s.contact and math.abs(s.contact.age - 0.08) < 1e-4, "no contact record")
	local value, kind = run.shift(r)
	t.eq(kind, "perfect")
	-- Reference: the same ball shifted exactly at the bounce.
	local ref = growth.new({ layout = names(s), medium = s.medium })
	ref.height, ref.velocity, ref.gravity_dir = ref.radius, 6, 1
	ref.gravity = s.gravity
	growth.step(ref, 0.08 + 2e-6 - 1e-6 / 60)
	t.ok(math.abs(s.height - ref.height) < 1e-4, "height " .. s.height .. " vs " .. ref.height)
	t.ok(math.abs(s.velocity - ref.velocity) < 1e-3, "velocity " .. s.velocity .. " vs " .. ref.velocity)
	t.eq(s.gravity_dir, 1)
end)

t.case("a shift past the grace time after a bounce is graded by where the ball is", function()
	local r, s = just_bounced(run.GRACE + 0.3)
	local value, kind = run.shift(r)
	t.ok(kind ~= "perfect" or value >= run.PERFECT)
	t.eq(s.gravity_dir, 1)
end)

t.case("a shift a moment before a bounce is held and applied at the bounce", function()
	local r = plain_run()
	local s = r.state
	s.height, s.velocity, s.gravity_dir = 3, -60, -1 -- falling, gravity along the motion
	local t_hit = growth.time_to_hit(s)
	t.ok(t_hit < run.GRACE, "hit not within grace: " .. t_hit)
	local _, kind = run.shift(r)
	t.eq(kind, "perfect")
	t.eq(s.gravity_dir, -1) -- held until the bounce
	run.step(r, t_hit + 0.05)
	t.eq(s.gravity_dir, 1)
	-- Reference: bounce, then shift exactly at the bounce.
	local ref = growth.new({ layout = names(s), medium = s.medium })
	ref.height, ref.velocity, ref.gravity_dir = 3, -60, -1
	growth.step(ref, t_hit)
	ref.height, ref.velocity = 0, ref.contact.velocity -- the bounce at its full hit speed
	growth.shift(ref, 1)
	ref.gravity = s.gravity
	growth.step(ref, 0.05)
	t.ok(math.abs(s.velocity - ref.velocity) < 1e-3, "velocity " .. s.velocity .. " vs " .. ref.velocity)
end)

t.case("a press going up through a line that breaks turns gravity at once and is not graded perfect", function()
	local r = plain_run()
	local s = r.state
	s.height = growth.first_unbroken(s) - 2
	s.velocity, s.gravity_dir = 30, 1 -- paper needs 0.07 m/s; the line is 0.07 s away, inside the grace time
	t.ok(growth.time_to_hit(s) < run.GRACE, "line not within grace: " .. growth.time_to_hit(s))
	local _, kind = run.shift(r)
	t.ok(kind ~= "perfect", "graded " .. tostring(kind))
	t.eq(s.gravity_dir, -1) -- turned at once, not held
	t.eq(r.held, nil)
	run.step(r, 0.2)
	t.ok(s.broken >= 1)
	t.eq(s.gravity_dir, -1)
end)

t.case("a press going up into a wall that will bounce it is held and the bounce turns gravity: perfect", function()
	local r = plain_run()
	local s = r.state
	s.layout[11] = growth.TYPE_BY_NAME.steel
	s.thickness[11] = 10
	s.broken = 10
	s.height = growth.first_unbroken(s) - 2
	s.velocity, s.gravity_dir = 30, 1
	t.ok(growth.time_to_hit(s) < run.GRACE, "wall not within grace: " .. growth.time_to_hit(s))
	local _, kind = run.shift(r)
	t.eq(kind, "perfect")
	t.eq(s.gravity_dir, 1) -- held until the bounce
	run.step(r, 0.2)
	t.eq(s.broken, 10)
	t.eq(s.gravity_dir, -1)
	t.ok(s.velocity < 0, "did not bounce")
end)

t.case("a press with no line left ahead turns gravity at once", function()
	local r = plain_run()
	local s = r.state
	s.broken = #s.layout
	s.height, s.velocity, s.gravity_dir = 5, 30, 1
	local _, kind = run.shift(r)
	t.ok(kind ~= "perfect", "graded " .. tostring(kind))
	t.eq(s.gravity_dir, -1)
	t.eq(r.held, nil)
end)

t.case("a shift along the motion far from any bounce is still a mistake", function()
	local r = plain_run()
	local s = r.state
	s.height, s.velocity, s.gravity_dir = 20, -5, -1
	t.ok(growth.time_to_hit(s) > run.GRACE)
	local _, kind = run.shift(r)
	t.eq(kind, "mistake")
end)

t.case("a cleared level takes no shifts, points gravity at the exit and keeps the exit power", function()
	local r = plain_run()
	local s = r.state
	r.tunnel = levels.tunnel_count(1)
	s.broken = #s.layout
	s.height = growth.first_unbroken(s) - 1 + run.EXIT_LINES + 0.5
	s.velocity, s.gravity_dir, s.gravity = 333, -1, s.base_gravity * 3
	local events = run.step(r, 1e-4)
	t.eq(events.done, true)
	t.eq(s.gravity_dir, 1)
	local _, kind = run.shift(r)
	t.eq(kind, nil)
	t.eq(s.gravity_dir, 1)
	-- The exit power is what the ball had at the exit, with gravity reset.
	t.ok(math.abs(r.exit.velocity - 333) < 1)
	t.eq(r.exit.gravity, nil)
	for _ = 1, 100 do run.step(r, 0.05) end
	t.ok(math.abs(r.exit.velocity - 333) < 1, "exit power grew after the clear")
	local nxt = run.new(2, nil, r.exit)
	t.eq(nxt.state.gravity, nxt.state.base_gravity)
end)

t.case("the ball's last material carries into the next tunnel and level", function()
	local r = plain_run()
	growth.become(r.state, "tungsten")
	growth.become(r.state, "diamond")
	growth.become(r.state, "iron")
	local c = run.carry(r.state)
	local nxt = run.new(2, nil, c)
	t.eq(nxt.state.ball.name, "iron")
	t.eq(nxt.state.ball.density, r.state.ball.density)
end)

t.case("stacks and a super ball carry into the next tunnel and level", function()
	local r = plain_run()
	for _ = 1, growth.MAX_STACKS do growth.become(r.state, "diamond") end
	t.ok(growth.is_super(r.state))
	for _, c in ipairs({ run.carry(r.state), run.level_carry(r.state) }) do
		local nxt = run.new(2, nil, c)
		t.eq(nxt.state.ball.stacks, growth.MAX_STACKS)
		t.ok(growth.is_super(nxt.state), "super lost")
		growth.become(nxt.state, "diamond")
		t.eq(nxt.state.ball.stacks, growth.MAX_STACKS)
	end
end)

t.case("a ball material and its stacks carry into the next level", function()
	local r = plain_run()
	growth.become(r.state, "tungsten")
	growth.become(r.state, "tungsten")
	run.carry(r.state)
	local nxt = run.new(2, nil, run.level_carry(r.state))
	t.eq(nxt.state.ball.name, "tungsten")
	t.eq(nxt.state.ball.stacks, 2)
	t.eq(nxt.state.ball.density, r.state.ball.density)
end)

-- Runs `fn` with levels.layout answering names and a thickness list for every
-- tunnel, then puts the real one back.
local function with_thickness(thick_of, fn)
	local real = levels.layout
	levels.layout = function(level, tunnel)
		local names = real(level, tunnel)
		if not thick_of then return names end
		local thick = {}
		for i = 1, #names do thick[i] = thick_of(i) end
		return names, thick
	end
	local ok, err = pcall(fn)
	levels.layout = real
	if not ok then error(err, 0) end
end

-- Adversarial where: the thickness list from levels.layout is dropped at a tunnel change or a run start, leaving every wall at its default thickness.
t.case("a new tunnel gets the thickness list levels.layout returns beside the names", function()
	with_thickness(function(i) return 0.5 + i * 0.25 end, function()
		local r = run.new(1)
		-- A fresh run: line 1 is 0.75 m, line 7 is 2.25 m, not the material's own.
		t.eq(growth.line_thickness(r.state, 1), 0.75)
		t.eq(growth.line_thickness(r.state, 7), 2.25)
		at_exit(r, 20, -1, growth.DEFAULT_GRAVITY)
		t.eq(run.step(r, 1e-4).tunnel_changed, true)
		t.eq(r.tunnel, 2)
		t.eq(growth.line_thickness(r.state, 1), 0.75)
		t.eq(growth.line_thickness(r.state, 7), 2.25)
		t.eq(growth.line_thickness(r.state, #r.state.layout), 0.5 + #r.state.layout * 0.25)
	end)
end)

-- Adversarial where: a layout that returns only names breaks the tunnel change or zeroes thicknesses instead of using the material's own.
t.case("a layout without thicknesses leaves every line at its material's own thickness", function()
	with_thickness(nil, function()
		local r = plain_run()
		at_exit(r, 20, -1, growth.DEFAULT_GRAVITY)
		run.step(r, 1e-4)
		t.eq(r.tunnel, 2)
		t.eq(growth.line_thickness(r.state, 1), require("main.fracture").MATERIALS[r.state.layout[1].name].thickness)
	end)
end)

-- Adversarial where: a tunnel exit rebuilds the ball from its name and density alone, losing melts and burns.
t.case("the ball's melting and burning points carry through a tunnel exit and into the next level", function()
	local r = plain_run()
	growth.become(r.state, "tungsten")
	local ball = growth.BALLS.tungsten
	t.eq(ball.melts, 3695) -- not rubber's 650
	at_exit(r, 20, -1, growth.DEFAULT_GRAVITY)
	t.eq(run.step(r, 1e-4).tunnel_changed, true)
	t.eq(r.state.ball.name, "tungsten")
	t.eq(r.state.ball.melts, 3695)
	t.eq(r.state.ball.burns, 1300)
	for _, c in ipairs({ run.carry(r.state), run.level_carry(r.state) }) do
		local nxt = run.new(2, nil, c)
		t.eq(nxt.state.ball.melts, 3695)
		t.eq(nxt.state.ball.burns, 1300)
	end
end)

-- Adversarial where: a tunnel change resets the base gravity to Earth's while keeping the player's gravity.
t.case("a new tunnel keeps the base gravity its run started with", function()
	local r = plain_run()
	local s = r.state
	s.base_gravity = 15
	s.gravity = 15
	at_exit(r, 20, -1, 15)
	t.eq(run.step(r, 1e-4).tunnel_changed, true)
	t.eq(r.state.base_gravity, 15)
	t.eq(r.state.gravity, 15)
end)

-- The balls a wall of the first levels, which a pumped rubber ball can break,
-- still stops when held up: a heavier one gathers more energy over a few
-- metres than any such wall takes (see test_design).
t.case("holding gravity up never clears a tunnel with the plain, iron or diamond ball", function()
	local keep = require("main.keep")
	for _, ball in ipairs({ "rubber", "iron", "diamond" }) do
		for _, stacks in ipairs({ 1 }) do
			for level = 1, 4 do
				local snap = ball ~= "rubber" and { ball = ball, stacks = stacks } or nil
				local r = run.new(level, function() return 0.5 end, nil, snap)
				local start = r.tunnel
				growth.shift(r.state, 1)
				local t0 = 0
				while t0 < 60 and r.tunnel == start and not r.done do
					run.step(r, 1 / 120); t0 = t0 + 1 / 120
					if r.state.gravity_dir < 0 then growth.shift(r.state, 1) end
				end
				t.ok(r.tunnel == start and not r.done,
					string.format("%s x%d cleared level %d tunnel %d by holding gravity up", ball, stacks, level, start))
			end
		end
	end
end)

t.case("a run started with a kept ball has that ball from its first tunnel", function()
	local r = run.new(1, nil, nil, { ball = "tungsten", stacks = 2 })
	t.eq(r.state.ball.name, "tungsten")
	t.eq(r.state.ball.stacks, 2)
end)

t.case("a shift past the grace time after a floor bounce keeps the bounce's loss", function()
	local r, s = just_bounced(run.GRACE + 0.3)
	local age = s.contact.age
	local lossless = s.contact.velocity - s.gravity * age
	t.ok(s.velocity < lossless - 1, "no loss: " .. s.velocity .. " vs " .. lossless)
	run.shift(r)
	t.ok(s.velocity < lossless - 1, "shift restored speed: " .. s.velocity .. " vs " .. lossless)
end)

t.case("a shift within the grace time after a floor bounce keeps the full hit speed", function()
	local r, s = just_bounced(0.08)
	local full = s.contact.velocity
	t.ok(s.velocity < full - s.gravity * 0.08 - 1, "no loss yet: " .. s.velocity)
	run.shift(r)
	t.ok(math.abs(s.velocity - (full - 0)) < s.gravity * 0.08 + 1e-3 and s.velocity > full - s.gravity * 0.09,
		"velocity " .. s.velocity .. " vs " .. full)
end)

-- Plays the player: a perfect shift at every bounce, in steps of dt.
local function pump_with_shifts(r, seconds, dt)
	local s = r.state
	for _ = 1, math.floor(seconds / dt) do
		run.step(r, dt)
		if r.done then return end
		if s.velocity > 0 and s.gravity_dir < 0 then run.shift(r) end
		if s.velocity < 0 and s.gravity_dir > 0 then run.shift(r) end
	end
end

t.case("pumping with a shift at every bounce keeps growing the speed and breaks lines", function()
	local r = plain_run()
	pump_with_shifts(r, 60, 1 / 120)
	-- A tunnel is short enough to clear within the minute: its lines count as broken once the run moves on.
	t.ok(r.tunnel > 1 or r.state.broken >= 10, "broke only " .. r.state.broken .. " lines in a minute of pumping")
end)

t.case("a ball bounced and never shifted loses speed bounce after bounce", function()
	local r = plain_run()
	local s = r.state
	local peak = 0
	for _ = 1, 20 * 120 do
		run.step(r, 1 / 120)
		peak = math.max(peak, s.height)
	end
	t.ok(peak <= growth.START_HEIGHT + 1e-6, "rose to " .. peak)
	t.eq(s.broken, 0)
	t.eq(s.velocity, 0)
end)

t.case("the pumping simulation clears level 1", function()
	local time = run.simulate(1, 1 / 120, 1200)
	t.ok(time, "level 1 not cleared")
end)

return t.finish()
