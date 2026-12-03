-- Stopping walls: the ball each level is built for, the materials the walls
-- turn through, and that the held-up ball stops at every one of them.
local growth = require("main.growth")
local levels = require("main.levels")
local design = require("tools.design")
local t = require("test.harness")

local GAP = growth.DEFAULT_GAP

local function layout_of(n, tn)
	local names, thick = levels.layout(n, tn)
	return { names = names, thick = thick, medium = levels.medium(n, tn), zones = levels.zones(n, tn, names) }
end

-- Calls fn(n, tn, layout, stops, entry) for each tunnel of level n, `stops`
-- being the stopping walls the generator listed, `entry` the speed the
-- tunnel is entered with.
local function each_tunnel(n, fn)
	local v = levels.entry_speed(n)
	local ball = levels.expected_ball(n)
	for tn = 1, levels.tunnel_count(n) do
		local layout = layout_of(n, tn)
		fn(n, tn, layout, levels.get(n).tunnels[tn].stops, v)
		local res = design.walk(layout, ball, v, 0, levels.CROSS_BUDGET)
		v = res.exit and res.exit.speed or v
	end
end

-- Lines (set) the ball held up stops at, flying tunnel layout from speed v.
local function stop_lines(layout, ball, v)
	local res = design.walk(layout, ball, v, 0, levels.CROSS_BUDGET)
	local set = {}
	for _, s in ipairs(res.stops) do
		if s.kind == "wall" then set[s.line] = true end
	end
	return set, res
end

t.case("levels 1 and 2 are built for rubber, level 3 and 4 for iron at one stack", function()
	-- Adversarial where: the expected ball keyed on the last designed level
	-- keeps level 3 and 4 on rubber, so the 44 kg iron ball the challenge
	-- gives smashes through them.
	for n = 1, 2 do t.eq(levels.expected_ball(n).name, "rubber", "level " .. n) end
	for n = 3, 4 do
		local ball = levels.expected_ball(n)
		t.eq(ball.name, "iron", "level " .. n)
		t.eq(ball.stacks, 1, "level " .. n .. " stacks")
	end
end)

t.case("the ball a level is built for, held up, stops at every stopping wall of the level", function()
	-- Adversarial where: a wall sized for the rubber ball's energy that the
	-- iron ball (7 times the mass) breaks without being pumped, or a wall that
	-- the held ball reaches fast enough to pass.
	local checked = 0
	for _, n in ipairs({ 1, 2, 3, 4, 5, 8, 10, 20, 40 }) do
		local ball = levels.expected_ball(n)
		each_tunnel(n, function(_, tn, layout, stops, v)
			local lines = stop_lines(layout, ball, v)
			for _, s in ipairs(stops) do
				if s.held and not s.zone then
					checked = checked + 1
					t.ok(lines[s.line], string.format("level %d tunnel %d: the held %s ball does not stop at line %d (%s %.4g m)", n, tn, ball.name, s.line, s.name, s.thickness))
				end
			end
		end)
	end
	t.ok(checked > 200, "only " .. checked .. " stopping walls checked")
end)

t.case("a rubber ball held up in levels 3 and 4 is stopped before it clears a tunnel", function()
	-- Adversarial where: walls built for iron whose held 6 kg rubber ball
	-- arrives with less energy still pass it through one after another.
	local rubber = levels.PLAIN_BALL
	for n = 3, 4 do
		each_tunnel(n, function(_, tn, layout, stops, v)
			local ctx = { ball = rubber, medium = layout.medium, zones = layout.zones }
			local f = design.flight(ctx, 0, v, layout.names, layout.thick, GAP)
			t.ok(f.stop ~= "exit", string.format("level %d tunnel %d: the held rubber ball left through the last line", n, tn))
			t.ok(f.broken < #layout.names, string.format("level %d tunnel %d: the held rubber ball broke every line", n, tn))
			local first
			for _, s in ipairs(stops) do
				if s.held and not s.zone then first = first or s.line end
			end
			t.ok(first and f.broken + 1 <= first, string.format("level %d tunnel %d: the held rubber ball broke %d lines, past the first stopping wall at line %s", n, tn, f.broken, tostring(first)))
		end)
	end
end)

t.case("pumping the expected ball clears every tunnel of levels 1 to 12 and the first wall takes seconds, not minutes", function()
	-- Adversarial where: a thick slab of a strong material the pumped ball
	-- cannot break, or one that takes minutes of pumping.
	local checked = 0
	for n = 1, 12 do
		local ball = levels.expected_ball(n)
		each_tunnel(n, function(_, tn, layout, _, v)
			local res = design.walk(layout, ball, v, 0, levels.CROSS_BUDGET)
			t.ok(not res.stuck, string.format("level %d tunnel %d: pumping gave up", n, tn))
			for _, s in ipairs(res.stops) do
				if s.kind == "wall" then
					t.ok(s.seconds <= 40, string.format("level %d tunnel %d: line %d took %.0f s to clear", n, tn, s.line, s.seconds))
				end
			end
			checked = checked + 1
		end)
	end
	t.eq(checked, 36)
end)

-- Materials of the turn whose slab at the level's minimum thickness fits the
-- cap, tried at an energy any ball brings.
local function fitting_materials(n)
	local names = {}
	for _, o in ipairs(levels.slab_options(n, 1, levels.expected_ball(n))) do names[#names + 1] = o[1] end
	return names
end

t.case("from level 3 on every tunnel's stopping walls use every material whose slab fits, up to three", function()
	-- Adversarial where: the thickest slab is always the weakest material, so
	-- every stopping wall is wood although brick fits too.
	local sampled = {}
	for n = 3, 14 do sampled[#sampled + 1] = n end
	for _, n in ipairs({ 20, 30, 39, 40, 41, 55, 70, 100, 130 }) do sampled[#sampled + 1] = n end
	local multi = 0
	for _, n in ipairs(sampled) do
		local want = math.min(3, #fitting_materials(n))
		if want >= 2 then multi = multi + 1 end
		each_tunnel(n, function(_, tn, _, stops)
			local kinds, count = {}, 0
			for _, s in ipairs(stops) do
				if s.held and not s.fixed and not s.zone and not kinds[s.name] then
					kinds[s.name] = true
					count = count + 1
				end
			end
			t.ok(count >= math.max(1, want), string.format("level %d tunnel %d: %d stopping-wall materials, %d fit", n, tn, count, want))
		end)
	end
	t.ok(multi >= 5, "only " .. multi .. " sampled levels fit two materials")
end)

t.case("levels 3 and 4 hold stopping walls of wood and brick, at the level's minimum thickness or more", function()
	-- Adversarial where: the turn drops brick, or a material whose slab at the
	-- minimum is too strong to pump (stone, concrete) is drawn thin instead.
	for n = 3, 4 do
		local kinds = {}
		for tn = 1, levels.tunnel_count(n) do
			for _, s in ipairs(levels.get(n).tunnels[tn].stops) do
				if s.held and not s.zone and not s.fixed then
					kinds[s.name] = true
					t.ok(s.thickness >= levels.min_thickness(n) * 0.999, string.format("level %d: %s %.4g m is under the minimum", n, s.name, s.thickness))
				end
			end
		end
		for _, name in ipairs({ "wood", "brick" }) do
			t.ok(kinds[name], string.format("level %d has no stopping wall of %s", n, name))
		end
		t.ok(not kinds.stone and not kinds.concrete, "level " .. n .. " has a thin stone or concrete wall")
	end
end)

t.case("every stopping slab is at least the level's minimum thickness and costs the ball at most the cap, or is the wood slab of an energy over it", function()
	-- Adversarial where: a slab of stone at the level's minimum thickness
	-- (more than any pumped ball breaks), a slab thinner than the minimum, or
	-- a brick slab past the cap picked for an energy no material fits.
	local checked = 0
	for _, n in ipairs({ 1, 2, 3, 4, 5, 10, 20, 39, 40, 70, 100 }) do
		local ball = levels.expected_ball(n)
		local cap = levels.slab_cap(n, ball)
		local floor_t = levels.min_thickness(n)
		for tn = 1, levels.tunnel_count(n) do
			for _, s in ipairs(levels.get(n).tunnels[tn].stops) do
				if s.held and not s.fixed and not s.zone then
					checked = checked + 1
					local cost = design.wall_energy(s.name, s.thickness, ball)
					t.ok(cost <= cap * 1.001 or s.name == "wood", string.format("level %d tunnel %d: %s %.4g m costs %.4g J, cap %.4g J", n, tn, s.name, s.thickness, cost, cap))
					t.ok(s.thickness >= floor_t * 0.999, string.format("level %d tunnel %d: %s %.4g m is under the minimum %.4g m", n, tn, s.name, s.thickness, floor_t))
				end
			end
		end
	end
	t.ok(checked > 200, "only " .. checked .. " stopping walls checked")
end)

t.case("slab options hold the energy, rotate through materials and fall back to a wood slab past the cap", function()
	-- Adversarial where: an option thinner than the energy needs, the same
	-- material for every turn, or an empty answer for an energy above the cap.
	local ball = levels.expected_ball(3)
	local options = levels.slab_options(3, 5e4, ball)
	t.eq(#options, 2, "wood and brick fit level 3")
	local seen = {}
	for turn = 0, #options - 1 do
		local name, th = levels.slab(3, 5e4, ball, nil, turn)
		seen[name] = true
		t.ok(design.wall_energy(name, th, ball) >= 5e4 * 0.999, name .. " " .. th .. " m does not hold the energy")
		t.ok(th >= levels.min_thickness(3) * 0.999, name .. " is thinner than the minimum")
	end
	local distinct = 0
	for _ in pairs(seen) do distinct = distinct + 1 end
	t.eq(distinct, #options, "one turn per option")
	local huge = levels.slab_cap(3, ball) * 20
	t.eq(#levels.slab_options(3, huge, ball), 0)
	local name, th = levels.slab(3, huge, ball)
	t.eq(name, "wood")
	t.ok(design.wall_energy(name, th, ball) >= huge * 0.99, "the fallback slab does not hold the energy")
	t.eq(#levels.slab_options(150, 1, levels.expected_ball(150)), 0, "no material fits the cap at level 150")
end)

return t.finish()
