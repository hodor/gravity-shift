-- Tests for tools/design.lua (the forward predictor of the ball) and for the
-- staged tunnels main/levels.lua builds from it.
local fracture = require("main.fracture")
local growth = require("main.growth")
local levels = require("main.levels")
local design = require("tools.design")
local t = require("test.harness")

local GAP = growth.DEFAULT_GAP

-- The levels the staged properties are read on: every level of the first
-- stretch, the fantasy threshold, and every few levels after.
local SAMPLE = {}
for n = 1, 12 do SAMPLE[#SAMPLE + 1] = n end
for _, n in ipairs({ 15, 20, 25, 30, 39, 40, 41, 50, 60, 70, 80, 90, 100 }) do SAMPLE[#SAMPLE + 1] = n end

-- Plays tunnel tn of level n the way a player pumping every stop does, from
-- the speed the level is entered with and the one the tunnels before left.
local function walk_level(n)
	local ball = levels.expected_ball(n)
	local v = levels.entry_speed(n)
	local out = {}
	for tn = 1, levels.tunnel_count(n) do
		local names, thick = levels.layout(n, tn)
		local layout = { names = names, thick = thick, medium = levels.medium(n, tn), zones = levels.zones(n, tn, names) }
		local res = design.walk(layout, ball, v, 0, levels.CROSS_BUDGET)
		out[tn] = { res = res, names = names, thick = thick, ctx = { ball = ball, medium = layout.medium, zones = layout.zones } }
		v = res.exit and res.exit.speed or v
	end
	return out
end

local function each_sampled_tunnel(fn)
	for _, n in ipairs(SAMPLE) do
		for tn, w in ipairs(walk_level(n)) do fn(n, tn, w) end
	end
end

t.case("thickness_for inverts wall_energy for the ball's diameter, in every material", function()
	-- Adversarial where: a thickness solved for the reference 1 m ball and read
	-- by a 22 cm ball costs a different energy, so a wall aimed at E is
	-- several times too weak or too strong.
	local ball = levels.PLAIN_BALL
	for name, mat in pairs(fracture.MATERIALS) do
		if name ~= "paper" and name ~= "crate" then
			for _, e in ipairs({ 5e3, 3e5, 4e6 }) do
				local th = design.thickness_for(name, e, ball, 1e4)
				local got = design.wall_energy(name, th, ball)
				t.ok(math.abs(got / e - 1) < 0.01, string.format("%s: asked %.4g J, a %.4g m slab costs %.4g J", name, e, th, got))
			end
		end
	end
end)

t.case("a wall the held ball cannot break stops it and a perfect pumped ball breaks it", function()
	-- Adversarial where: a flight that lets the ball through a wall it hits
	-- too slowly, or a pump that never lifts the speed enough to break it.
	local ball = levels.PLAIN_BALL
	local names, thick = { "paper", "wood" }, { 0.0001, 0.06 }
	local ctx = { ball = ball, medium = growth.AIR }
	local f = design.flight(ctx, 0, 0, names, thick, GAP)
	t.eq(f.stop, "wall")
	t.eq(f.broken, 1)
	t.ok(f.arrivals[2].speed < f.arrivals[2].need, "the held ball arrives fast enough to break the wall")
	local p = design.pump(ctx, 0, 0, names, thick, 400, GAP)
	t.eq(p.stop, "wall")
	t.ok(p.height, "pumping never broke the wall")
end)

t.case("a wall the ball arrives at fast enough does not stop it", function()
	-- Adversarial where: an arrival speed that is read as the wall's need, so a
	-- ball that has just enough still stops.
	local ctx = { ball = levels.PLAIN_BALL, medium = growth.AIR }
	local f = design.flight(ctx, 0, 0, { "paper", "paper" }, { 0.0001, 0.0001 }, GAP)
	t.eq(f.stop, "exit")
	t.eq(f.broken, 2)
end)

-- Levels whose stopping walls are read: the designed levels, the first
-- generated ones and every stretch up to level 100.
local THICK_LEVELS = { 1, 2, 3, 4, 5, 10, 20, 40, 70, 100 }

-- Lines of level 1 tunnel 1 that are the house the run opens in: boards, a
-- floor slab and a roof, thin on purpose.
local HOUSE_LINES = 14

-- The stopping walls of level n as { name, thickness (m) }: the walls the
-- held ball arrives at and cannot break, from a perfectly pumped play of each
-- tunnel, the walls of a medium band apart.
local function stopping_walls(n)
	local out = {}
	for tn, w in ipairs(walk_level(n)) do
		t.ok(not w.res.stuck, string.format("level %d tunnel %d: pumping gave up", n, tn))
		-- A liquid or gas band keeps the ball from breaking a thick slab in it or
		-- just above it, so the walls there are as thick as the ball can break.
		local function in_band(s)
			for _, z in ipairs(w.ctx.zones or {}) do
				if s.height >= z.from and s.height <= z.to + 3 then return true end
			end
			return false
		end
		for _, s in ipairs(w.res.stops) do
			if s.kind == "wall" and not in_band(s) and not (n == 1 and tn == 1 and s.line <= HOUSE_LINES) then
				out[#out + 1] = { w.names[s.line], w.thick[s.line] }
			end
		end
	end
	return out
end

-- The thicknesses (m) of the stopping walls of level n, thinnest first.
local function stopping_thicknesses(n)
	local out = {}
	for i, wall in ipairs(stopping_walls(n)) do out[i] = wall[2] end
	table.sort(out)
	return out
end

t.case("every stopping wall is a slab at least as thick as its level's minimum, unless its material at the minimum is more than the ball pumps through", function()
	-- Adversarial where: a wall that stops the ball but is a thin plate, or a
	-- minimum that does not grow with the level, so late levels hold the
	-- boards of the first.
	local seen = 0
	for _, n in ipairs(THICK_LEVELS) do
		local floor_t = levels.min_thickness(n)
		local ball = levels.expected_ball(n)
		local cap = levels.slab_cap(n, ball)
		for _, wall in ipairs(stopping_walls(n)) do
			seen = seen + 1
			t.ok(wall[2] >= floor_t * 0.999 or design.wall_energy(wall[1], floor_t, ball) > cap,
				string.format("level %d: a stopping wall of %s %.4g m, minimum %.4g m", n, wall[1], wall[2], floor_t))
		end
	end
	t.ok(seen > 200, "only " .. seen .. " stopping walls checked")
end)

t.case("the minimum thickness of a stopping wall is 0.3 m in level 1 and rises to metres, never past the cap", function()
	t.ok(math.abs(levels.min_thickness(1) - 0.3) < 1e-9)
	t.ok(math.abs(levels.min_thickness(4) - 0.5) < 1e-9)
	t.ok(math.abs(levels.min_thickness(10) - 1) < 1e-9)
	t.ok(levels.min_thickness(100) >= 5, "level 100 minimum " .. levels.min_thickness(100))
	local last = 0
	for n = 1, 300 do
		local m = levels.min_thickness(n)
		t.ok(m >= last and m <= levels.MAX_THICKNESS, "level " .. n .. " minimum " .. m)
		last = m
	end
end)

t.case("the thickest stopping wall gets thicker with the level", function()
	-- Adversarial where: walls sized from the arrival energy alone, which a
	-- long stage makes large at level 5 and small at level 100.
	local prev_n
	for _, n in ipairs(THICK_LEVELS) do
		local th = stopping_thicknesses(n)
		local thickest = th[#th]
		t.ok(thickest >= levels.min_thickness(n) * 0.999, string.format("level %d thickest %.4g m, minimum %.4g m", n, thickest, levels.min_thickness(n)))
		if prev_n then
			t.ok(thickest >= levels.min_thickness(prev_n) * 0.999, string.format("level %d thickest %.4g m, level %d minimum %.4g m", n, thickest, prev_n, levels.min_thickness(prev_n)))
		end
		prev_n = n
	end
	local first, last = stopping_thicknesses(1), stopping_thicknesses(100)
	t.ok(last[#last] >= 10 * first[#first], "level 100 is not much thicker than level 1")
end)

t.case("no stretch of a tunnel runs more than 30 m in levels 1 to 4, or 60 m after, without a stop", function()
	-- Adversarial where: a stage that grows with n past the limit, or a chain
	-- the held ball flies through with no wall to stop it.
	each_sampled_tunnel(function(n, tn, w)
		local limit = n <= 4 and 30 or 60
		local longest = 0
		for _, s in ipairs(w.res.stops) do longest = math.max(longest, s.since) end
		t.ok(longest <= limit, string.format("level %d tunnel %d runs %.1f m without a stop", n, tn, longest))
	end)
end)

t.case("the held ball is stopped by the next stopping wall after every pumped break", function()
	-- Adversarial where: a break that sends the ball on through the next
	-- stopping wall, so a wall is passed with no pumping, even for a ball that
	-- hits 5 percent harder than predicted.
	each_sampled_tunnel(function(n, tn, w)
		for i, s in ipairs(w.res.stops) do
			local nxt = w.res.stops[i + 1]
			if s.after and nxt and nxt.kind == "wall" then
				local rn, rt = {}, {}
				for j = s.line + 1, #w.names do rn[#rn + 1], rt[#rt + 1] = w.names[j], w.thick[j] end
				for _, boost in ipairs({ 1, 1.05 }) do
					local f = design.flight(w.ctx, s.after.height, s.after.velocity * boost, rn, rt, GAP + s.line)
					t.eq(f.stop, "wall", string.format("level %d tunnel %d after stop %d (x%.2f)", n, tn, i, boost))
					t.ok(s.line + f.arrivals[#f.arrivals].line <= nxt.line, string.format("level %d tunnel %d: the held ball passed the stop at line %d", n, tn, nxt.line))
				end
			end
		end
	end)
end)

t.case("each level from 5 on has more stopping walls per tunnel than the level 24 before it", function()
	-- Adversarial where: stages that stay as many at every n, so a late
	-- level is no longer than an early one.
	for _, n in ipairs({ 5, 20, 40, 100 }) do
		local lo, hi = levels.get(n), levels.get(n + 24)
		for tn = 1, 3 do
			t.ok(#hi.tunnels[tn].stops > #lo.tunnels[tn].stops, string.format("level %d tunnel %d: %d stops, level %d: %d", n + 24, tn, #hi.tunnels[tn].stops, n, #lo.tunnels[tn].stops))
		end
	end
end)

return t.finish()
