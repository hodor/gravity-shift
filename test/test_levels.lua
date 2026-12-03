-- Tests for main/levels.lua and layouts in main/growth.lua.
--
-- levels.layout(n, tn, rnd) returns the line names and, second, a parallel
-- list of thicknesses in metres: thickness[i] belongs to names[i].
local fracture = require("main.fracture")
local growth = require("main.growth")
local levels = require("main.levels")
local run = require("main.run")
local t = require("test.harness")

local LAST_LEVEL = 100

-- Whether levels.layout carries a thickness list at all, read once on level 1
-- so a layout without one fails the cases that need it before any later level
-- is built.
local HAS_THICKNESS = (function()
	local names, thick = levels.layout(1, 1)
	return type(thick) == "table" and #thick == #names
end)()

local function need_thickness()
	t.ok(HAS_THICKNESS, "levels.layout returns no thickness list parallel to the names")
end

-- levels.layout(n, tn, rnd) with the thickness list required.
local function layout_of(n, tn, rnd)
	need_thickness()
	local names, thick = levels.layout(n, tn, rnd)
	t.ok(type(thick) == "table", "level " .. n .. " tunnel " .. tn .. " returns no thickness list")
	return names, thick
end

-- Calls fn(n, tn, names, thick) for each tunnel of levels first..last.
local function each_tunnel(first, last, fn)
	need_thickness()
	for n = first, last do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = layout_of(n, tn)
			fn(n, tn, names, thick)
		end
	end
end

-- A wall in the level designer's sense: a line that is only in the way, not a
-- crate (a slat wall of a few hundred joules that sits in paper runs).
local function is_real_wall(name)
	local lt = growth.TYPE_BY_NAME[name]
	return lt ~= nil and growth.is_wall(lt) and not lt.crate
end

-- A fresh plain-rubber state for a tunnel, as the game builds it.
local function fresh(n, tn, names, thick)
	return growth.new({
		layout = names,
		thickness = thick,
		medium = levels.medium(n, tn),
		zones = levels.zones(n, tn, names),
	})
end

-- Total lines of level n over its tunnels.
local function level_length(n)
	local total = 0
	each_tunnel(n, n, function(_, _, names) total = total + #names end)
	return total
end

-- Joules of the strongest line of level n for the level's expected ball, from the fracture table.
local function strongest_energy(n)
	local best = 0
	each_tunnel(n, n, function(_, _, names, thick)
		for i, name in ipairs(names) do
			best = math.max(best, fracture.energy(name, thick[i], 2 * levels.expected_ball(n).radius))
		end
	end)
	return best
end

t.case("every line of levels 1 to 100 has a known type and a positive thickness", function()
	-- Adversarial where: the thickness list is parallel to the names; a list
	-- one entry short (or a zero or NaN entry) gives growth a nil or empty slab
	-- that breaks at the fixed 8 J and turns a wall into paper.
	each_tunnel(1, LAST_LEVEL, function(n, tn, names, thick)
		local where = "level " .. n .. " tunnel " .. tn
		t.ok(type(thick) == "table", where .. ": no thickness list")
		t.eq(#thick, #names, where .. ": thickness count")
		for i, name in ipairs(names) do
			t.ok(growth.TYPE_BY_NAME[name], where .. " line " .. i .. ": " .. tostring(name))
			t.ok(type(thick[i]) == "number" and thick[i] > 0 and thick[i] < math.huge, where .. " line " .. i .. " thickness " .. tostring(thick[i]))
		end
	end)
end)

-- Plausible thickness in metres of one slab of each real material: a sheet of
-- paper, a plank, a brick wall, a steel plate, up to tens of metres of
-- masonry or timber for a massive wall.
local THICKNESS_RANGE = {
	paper = { 5e-5, 0.01 }, card = { 0.001, 0.05 }, crate = { 0.005, 0.1 }, glass = { 0.002, 0.1 },
	wood = { 0.005, 100 }, brick = { 0.05, 100 }, steel = { 0.02, 100 }, concrete = { 0.02, 100 },
	stone = { 0.02, 100 }, titanium = { 0.02, 100 }, obsidian = { 0.05, 100 }, diamond = { 0.02, 100 },
}
local FANTASY_RANGE = { 0.001, 100 }

t.case("in levels 1 to 4 no steel, titanium, stone, concrete, obsidian or diamond wall is thinner than 2 cm", function()
	-- Adversarial where: a wall named for armour that is a few millimetres of foil reads as a metal
	-- wall and is one a child could tear; the 4 mm titanium sheets a player broke at 10 km/h.
	local armour = { steel = true, titanium = true, stone = true, concrete = true, obsidian = true, diamond = true }
	local seen = 0
	each_tunnel(1, 4, function(n, tn, names, thick)
		for i, name in ipairs(names) do
			if armour[name] then
				seen = seen + 1
				t.ok(thick[i] >= 0.02, string.format("level %d tunnel %d line %d: %s at %.4g m", n, tn, i, name, thick[i]))
			end
		end
	end)
	t.ok(seen > 0, "no armour wall in levels 1 to 4")
end)

t.case("every wall is a physical slab: its thickness is one a real object of that material has", function()
	-- Adversarial where: pricing a wall by inflating its thickness (a metre of
	-- card, a 3 cm brick) or shrinking it (a hair of steel) makes the numbers
	-- work but the slab drawn at that thickness is no object anyone knows.
	local lines = 0
	each_tunnel(1, LAST_LEVEL, function(n, tn, names, thick)
		for i, name in ipairs(names) do
			local range = THICKNESS_RANGE[name] or (fracture.MATERIALS[name] and fracture.MATERIALS[name].fantasy and FANTASY_RANGE)
			t.ok(range, "level " .. n .. " tunnel " .. tn .. " line " .. i .. ": no physical range for " .. name)
			lines = lines + 1
			t.ok(thick[i] >= range[1] and thick[i] <= range[2],
				string.format("level %d tunnel %d line %d: %s at %.4g m, outside %.4g to %.4g m", n, tn, i, name, thick[i], range[1], range[2]))
		end
	end)
	t.ok(lines > 1000, "only " .. lines .. " lines checked")
end)

-- Holds gravity up from a fresh state for `seconds` and returns the state.
local function hold_gravity_up(n, tn, names, thick, seconds)
	local s = fresh(n, tn, names, thick)
	growth.shift(s, 1)
	for _ = 1, math.floor(seconds * 60) do growth.step(s, 1 / 60) end
	return s
end

t.case("holding gravity up from the start never clears a tunnel: the ball stops at a wall", function()
	-- Adversarial where: with Earth gravity and the real break law a ball
	-- reaches 569 km/h in air, so a tunnel with no wall that physically stops
	-- it lets a single held shift break everything ("no game"). The ball rises
	-- on its own energy only, so after 30 s the tunnel is not cleared and its
	-- last wall still stands.
	local levels_to_check = { 1, 2, 3, 4, 5, 10, 20, 39, 40, 41, 70, 100 }
	local tunnels = 0
	for _, n in ipairs(levels_to_check) do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = layout_of(n, tn)
			local s = hold_gravity_up(n, tn, names, thick, 30)
			tunnels = tunnels + 1
			local last_wall = 0
			for i, name in ipairs(names) do
				if is_real_wall(name) then last_wall = i end
			end
			local where = "level " .. n .. " tunnel " .. tn
			t.ok(last_wall > 0, where .. " has no wall")
			t.eq(growth.cleared(s), false, where .. " cleared by holding gravity up")
			t.ok(s.broken < last_wall, where .. " lost its last wall (line " .. last_wall .. ") to a held shift")
		end
	end
	t.ok(tunnels >= 30, "only " .. tunnels .. " tunnels held")
end)

t.case("fantasy walls appear from level 40 and never before", function()
	-- Adversarial where: an off-by-one at FANTASY_FROM (fantasy at 39, or none
	-- at 40), or a level past 40 whose ladder step falls between two walls.
	for n = 1, LAST_LEVEL do
		local fantasy = 0
		each_tunnel(n, n, function(_, _, names)
			for _, name in ipairs(names) do
				local mat = fracture.MATERIALS[name]
				if mat and mat.fantasy then fantasy = fantasy + 1 end
			end
		end)
		if n < 40 then
			t.eq(fantasy, 0, "level " .. n .. " holds fantasy walls")
		else
			t.ok(fantasy >= 1, "level " .. n .. " holds no fantasy wall")
		end
	end
end)

t.case("the level's length rises with n from level 4 on, past 100 too, and the strongest wall of later stretches is stronger", function()
	-- Adversarial where: a generator that repeats a design, or clamps its
	-- smash length at a cap (a plateau at some n), or wraps back after level
	-- 100 breaks monotone progress. A wall is as strong as the ball that
	-- arrives at it, so the strongest wall is compared across stretches of
	-- levels and not from one level to the next.
	local lengths = { [4] = level_length(4) }
	local strongest = {}
	for n = 4, 130 do
		strongest[n] = strongest_energy(n)
		lengths[n] = level_length(n)
		-- A level gains a stage every twelve levels and its stages lengthen with
		-- n, so a level is longer than the one ten before it.
		if lengths[n - 10] then
			t.ok(lengths[n] > lengths[n - 10], string.format("level %d has %d lines, level %d had %d", n, lengths[n], n - 10, lengths[n - 10]))
		end
	end
	for _, pair in ipairs({ { 4, 40 }, { 20, 70 }, { 40, 130 } }) do
		t.ok(strongest[pair[2]] > strongest[pair[1]], string.format("level %d strongest wall %.4g J not above level %d's %.4g J", pair[2], strongest[pair[2]], pair[1], strongest[pair[1]]))
	end
end)

t.case("a layout sets each line's type, and nothing lies past its end", function()
	local s = growth.new({ layout = { "paper", "steel", "card" } })
	t.eq(growth.line_type(s, 1).name, "paper")
	t.eq(growth.line_type(s, 2).name, "steel")
	t.eq(growth.line_type(s, 3).name, "card")
	t.eq(growth.line_type(s, 4), nil)
	t.eq(growth.cleared(s), false)
	s.broken = 3
	t.eq(growth.cleared(s), true)
end)

t.case("an unknown type name in a layout is refused", function()
	local ok = pcall(growth.new, { layout = { "paper", "jelly" } })
	t.eq(ok, false)
end)

t.case("once cleared, the ball flies free and comes back down", function()
	local s = growth.new({ layout = { "paper" } })
	s.broken = 1
	s.height, s.velocity = 0, 100
	growth.shift(s, -1)
	growth.step(s, 3)
	t.ok(s.height > growth.first_unbroken(s), "stopped at a line that is not there")
	local floor_hits = 0
	for _ = 1, 1200 do
		local v = s.velocity
		growth.step(s, 1 / 60)
		if v < 0 and s.velocity > 0 then floor_hits = floor_hits + 1 end
	end
	t.ok(floor_hits >= 1, "never came back down")
end)

-- Whether line i of tunnel tn in level n is paper soaked by a liquid zone,
-- which a liquid's push-back can make the ball pump for.
local function soaked(n, tn, i)
	local layout = levels.layout(n, tn)
	local probe = growth.new({ layout = layout, medium = levels.medium(n, tn), zones = levels.zones(n, tn, layout) })
	return growth.wet(probe, probe.gap + i) ~= nil
end
local sim_time, sim_pumped, sim_run = run.simulate(1, 1 / 240, 1200)

t.case("pumping well clears level 1 with the plain ball, no items", function()
	t.ok(sim_time, "level 1 not finished in 1200 s")
	t.ok(sim_time >= 15 and sim_time <= 400, "finished in " .. tostring(sim_time) .. " s")
end)

t.case("in level 1 the ball pumps only against walls and liquids, never dry paper", function()
	for _, r in ipairs(sim_pumped) do
		t.ok(r.type ~= "paper" or r.line == 1 or soaked(1, r.tunnel, r.line), "tunnel " .. r.tunnel .. " stopped at paper line " .. r.line)
	end
end)

t.case("level 1 has a chain of at least 8 walls and papers broken in one flight, and none past 40 lines", function()
	-- Adversarial where: stopping walls so close together that no flight ever breaks
	-- more than a line or two (no chain to enjoy), or so far apart that the ball
	-- runs free (a chain of hundreds of lines).
	t.ok(sim_run.best_chain >= 8, "longest chain only " .. sim_run.best_chain)
	t.ok(sim_run.best_chain <= 40, "longest chain " .. sim_run.best_chain)
end)

t.case("jitter moves paper only: the walls, their order and their thicknesses stay", function()
	-- Adversarial where: jitter that shifts a wall's thickness with its line
	-- (a parallel list not re-aligned after paper is added or removed) gives a
	-- wall the slab of a paper line, or pairs card with a steel's thickness.
	local function walls_of(names, thick)
		local out = {}
		for i, name in ipairs(names) do
			if name ~= "paper" then out[#out + 1] = string.format("%s@%.9g", name, thick[i]) end
		end
		return table.concat(out, ",")
	end
	local seed = 3
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local plain, plain_thick = layout_of(1, 2)
	local varied, varied_thick = layout_of(1, 2, rnd)
	t.ok(#plain ~= #varied, "same length with jitter")
	t.eq(#varied_thick, #varied, "jittered thickness count")
	t.eq(walls_of(varied, varied_thick), walls_of(plain, plain_thick))
	for _, n in ipairs({ 2, 4, 10, 60 }) do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = layout_of(n, tn)
			local jn, jt = layout_of(n, tn, rnd)
			t.eq(#jt, #jn, "level " .. n .. " tunnel " .. tn .. " jittered thickness count")
			t.eq(walls_of(jn, jt), walls_of(names, thick), "level " .. n .. " tunnel " .. tn)
		end
	end
end)

t.case("a varied level 1 still finishes, pumping only against walls", function()
	local seed = 11
	local function rnd()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local time, pumped = run.simulate(1, 1 / 120, 1200, rnd)
	t.ok(time, "not finished")
	for _, r in ipairs(pumped) do
		t.ok(r.type ~= "paper" or r.line == 1 or soaked(1, r.tunnel, r.line), "stopped at paper line " .. r.line .. " in tunnel " .. r.tunnel)
	end
end)

t.case("level 1 opens in a house: the first line is the room's ceiling about 3 m up, then floors and a roof a few metres apart", function()
	-- Adversarial where: the first obstacle stands tens of metres up (the old
	-- gap of 40 empty lines), or the floors above it are spread far apart, so
	-- a ball gathers speed over empty air before it meets anything.
	t.eq(growth.DEFAULT_GAP, 2)
	local names, thick = levels.layout(1, 1)
	t.eq(names[1], "wood")
	t.ok(thick[1] <= 0.05, "ceiling boards " .. thick[1] .. " m thick")
	local walls, last = 0, 0
	for i = 1, 14 do
		if is_real_wall(names[i]) then
			walls = walls + 1
			t.ok(i - last <= 4, "line " .. i .. " is more than 3 m above the wall before it")
			last = i
		end
	end
	t.ok(walls >= 6, "only " .. walls .. " walls in the first 14 lines")
end)

-- Longest run of lines that are not real walls, from the floor to the first
-- wall or between two walls.
local function empty_stretch(names)
	local best, run_len = 0, 0
	for _, name in ipairs(names) do
		if is_real_wall(name) then run_len = 0 else run_len = run_len + 1 end
		best = math.max(best, run_len)
	end
	return best
end

t.case("in levels 1 to 4 no stretch between two walls passes 30 m in tunnel 1 of level 1 and 60 m elsewhere, jitter included", function()
	-- Adversarial where: a ball gains speed over every metre of empty run, so
	-- long gaps between walls (especially at the start) let it reach them fast.
	for n = 1, 4 do
		for tn = 1, levels.tunnel_count(n) do
			local bound = (n == 1 and tn == 1) and 30 or 60
			for _, rnd in ipairs({ false, function() return 0.999999 end }) do
				local names = levels.layout(n, tn, rnd or nil)
				local gap = empty_stretch(names)
				t.ok(gap <= bound, string.format("level %d tunnel %d: %d m with no wall, bound %d", n, tn, gap, bound))
			end
		end
	end
end)

t.case("the plain-ball levels clear with the plain ball and no items, each level carrying speed into the next", function()
	local carry, g_last = nil, 0
	for n = 1, levels.LAST_PLAIN do
		local time, pumped, r = run.simulate(n, 1 / 240, 3000, nil, carry)
		t.ok(time, "level " .. n .. " not finished")
		t.ok(time and time >= 10 and time <= 2500, "level " .. n .. " took " .. tostring(time))
		for _, p in ipairs(pumped) do
			-- Paper soaked by a medium zone may take pumping; dry paper never does.
			local layout = levels.layout(n, p.tunnel)
			local probe = growth.new({ layout = layout, medium = levels.medium(n, p.tunnel), zones = levels.zones(n, p.tunnel, layout) })
			local soaked = growth.wet(probe, probe.gap + p.line)
			-- Level 1 is sized so even the plain ball smashes every paper run in
			-- one flight; later levels expect items, and without them the ball
			-- may stop in a long run and pump through the rest.
			t.ok(n > 1 or p.type ~= "paper" or soaked or p.line == 1, "level " .. n .. " stopped at dry paper line " .. p.line)
		end
		g_last = math.max(g_last, r.state.gravity)
		carry = r.exit
	end
end)

t.case("there are at least four levels, each of three tunnels or more", function()
	t.ok(#levels.LEVELS >= 4)
	for n = 1, #levels.LEVELS do t.ok(levels.tunnel_count(n) >= 3, "level " .. n) end
end)

t.case("no level holds bonus lines: bonuses come only as items", function()
	each_tunnel(1, LAST_LEVEL, function(n, tn, names)
		for _, name in ipairs(names) do
			local lt = growth.TYPE_BY_NAME[name]
			t.ok(name == "paper" or growth.is_wall(lt), "level " .. n .. " tunnel " .. tn .. " has " .. name)
		end
	end)
end)

t.case("no wall is out of reach of the plain ball: wear brings every one within its top speed", function()
	local check = require("tools.check_levels")
	local walls = 0
	check.walk(function(n, tn, i, name, hits)
		walls = walls + 1
		t.ok(hits < math.huge, string.format("level %d tunnel %d line %d %s is out of reach", n, tn, i, name))
	end)
	t.ok(walls > 20, "only " .. walls .. " walls checked")
end)

t.case("every tunnel is filled with air unless it names its own medium", function()
	need_thickness()
	for n = 1, LAST_LEVEL do
		for tn = 1, levels.tunnel_count(n) do
			t.ok(levels.medium(n, tn) > 0, "level " .. n .. " tunnel " .. tn)
		end
	end
end)

-- Wall lines and crate lines of a layout that sit inside zone z (heights from
-- z.from to z.to, line i at growth.DEFAULT_GAP + i).
local function zone_contents(names, z)
	local walls, crates = 0, 0
	for i, name in ipairs(names) do
		local h = growth.DEFAULT_GAP + i
		if h >= z.from and h <= z.to then
			if name == "crate" then crates = crates + 1 elseif is_real_wall(name) then walls = walls + 1 end
		end
	end
	return walls, crates
end

t.case("every medium zone lies inside its tunnel and holds at least one wall and one crate", function()
	-- Adversarial where: a zone placed after the last wall (the old rule) or
	-- built from paper alone gives liquid that no wall tests; a zone running
	-- past the exit is a band the ball never meets.
	local bands = 0
	each_tunnel(1, LAST_LEVEL, function(n, tn, names)
		for _, z in ipairs(levels.zones(n, tn, names) or {}) do
			bands = bands + 1
			local where = "level " .. n .. " tunnel " .. tn .. " " .. tostring(z.kind) .. " zone " .. z.from .. "-" .. z.to
			t.ok(z.from > growth.DEFAULT_GAP and z.to <= growth.DEFAULT_GAP + #names, where .. " lies outside the tunnel")
			local walls, crates = zone_contents(names, z)
			t.ok(walls >= 1, where .. " holds no wall")
			t.ok(crates >= 1, where .. " holds no crate")
		end
	end)
	t.ok(bands >= 15, "only " .. bands .. " medium zones")
end)

t.case("level 1 tunnel 2 has a wall inside its water zone", function()
	-- Adversarial where: the water of level 1 sits in a paper-only stretch, so
	-- the lesson of a liquid pushing the ball back against a wall is lost.
	local names = levels.layout(1, 2)
	local found
	for _, z in ipairs(levels.zones(1, 2, names) or {}) do
		if z.kind == "water" then
			found = true
			local walls = zone_contents(names, z)
			t.ok(walls >= 1, "level 1 tunnel 2 water zone holds no wall")
		end
	end
	t.ok(found, "level 1 tunnel 2 has no water zone")
end)

t.case("every level from 10 on holds a massive wall a metre thick or more", function()
	-- Adversarial where: massive walls placed only in some levels, or built as
	-- crates (which are not walls) or paper, leaves a level with no wall that
	-- fills the tunnel.
	for n = 10, LAST_LEVEL do
		local massive = 0
		each_tunnel(n, n, function(_, _, names, thick)
			for i, name in ipairs(names) do
				if is_real_wall(name) and thick[i] >= 1 then massive = massive + 1 end
			end
		end)
		t.ok(massive >= 1, "level " .. n .. " holds no massive wall")
	end
end)

t.case("the levels never end: every level to 150 exists with its tunnels and a layout", function()
	-- Adversarial where: the generator ends at a table (100 or the designed
	-- four), or a level past 100 has no tunnels, no name or an empty layout.
	local names, thick = layout_of(150, 1)
	t.ok(#names > 0 and #thick == #names, "level 150 tunnel 1 has no lines")
	for n = 1, 150 do
		local L = levels.get(n)
		t.ok(L and L.name, "no level " .. n)
		t.ok(levels.tunnel_count(n) >= 3, "level " .. n .. " has " .. tostring(levels.tunnel_count(n)) .. " tunnels")
	end
end)

t.case("no wall of the endless levels is out of reach of the ball they are sized for", function()
	local check = require("tools.check_levels")
	local walls = 0
	check.walk(function(n, tn, i, name, hits)
		walls = walls + 1
		t.ok(hits < math.huge, string.format("level %d tunnel %d line %d %s is out of reach", n, tn, i, name))
	end, #levels.LEVELS + 9)
	t.ok(walls > 60)
end)

t.case("crates never touch another crate, and none sits in the opening lines of level 1", function()
	local crates = 0
	each_tunnel(1, LAST_LEVEL, function(n, tn, layout)
		for i, name in ipairs(layout) do
			if name == "crate" then
				crates = crates + 1
				t.eq(layout[i - 1] ~= "crate" and layout[i + 1] ~= "crate", true, "level " .. n .. " tunnel " .. tn .. " crate " .. i .. " touches another")
			end
		end
	end)
	t.ok(crates >= 20, "only " .. crates .. " crates")
	local l = levels.layout(1, 1)
	for i = 1, 40 do t.ok(l[i] ~= "crate", "crate in the opening lines at " .. i) end
end)

-- The last level whose content the level-content cases walk.
local CONTENT_LAST = 130

-- Calls fn(n, tn, names, thick) for each tunnel of levels 1..CONTENT_LAST, with
-- the layout as built with no jitter.
local function each_content_tunnel(fn)
	for n = 1, CONTENT_LAST do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = layout_of(n, tn)
			fn(n, tn, names, thick)
		end
	end
end

t.case("crates are a rare reward: at most one in twenty of the lines that are not paper, in every tunnel", function()
	-- Adversarial where: a crate laid every few lines of paper (the old rule: one
	-- every 12 lines inside a medium) leaves a screen of paper and crates.
	local crates_seen = 0
	each_content_tunnel(function(n, tn, names)
		local crates, other = 0, 0
		for _, name in ipairs(names) do
			if name == "crate" then crates = crates + 1 elseif name ~= "paper" then other = other + 1 end
		end
		crates_seen = crates_seen + crates
		t.ok(crates >= 1, "level " .. n .. " tunnel " .. tn .. " holds no crate")
		t.ok(crates * 20 <= crates + other, string.format("level %d tunnel %d: %d crates among %d lines that are not paper", n, tn, crates, crates + other))
	end)
	t.ok(crates_seen >= 300, "only " .. crates_seen .. " crates")
end)

t.case("every level holds at least three distinct wall materials", function()
	-- Adversarial where: a level built from two or three materials looks the
	-- same from the first wall to the last. Real materials stay in the pools past
	-- level 40 beside the fantasy ones.
	for n = 1, CONTENT_LAST do
		local seen, count = {}, 0
		each_tunnel(n, n, function(_, _, names)
			for _, name in ipairs(names) do
				if is_real_wall(name) and not seen[name] then
					seen[name] = true
					count = count + 1
				end
			end
		end)
		t.ok(count >= 3, "level " .. n .. " holds only " .. count .. " wall materials")
	end
end)

-- The longest run of lines that are not real walls (paper and crates), over
-- the whole layout, the entry and the exit included.
local function longest_gap(names)
	local best, run = 0, 0
	for _, name in ipairs(names) do
		if is_real_wall(name) then run = 0 else run = run + 1 end
		best = math.max(best, run)
	end
	return best
end

local MAX_GAP = 150

t.case("something is always coming: no run of paper and crates between walls passes 150 lines, jitter included", function()
	-- Adversarial where: one long paper run (a final smash of paper alone, a
	-- zone of paper) with jitter stretching it 15% past the nominal length
	-- leaves the screen empty.
	local function high() return 0.999999 end
	local function low() return 0 end
	for n = 1, CONTENT_LAST do
		for tn = 1, levels.tunnel_count(n) do
			for _, rnd in ipairs({ false, high, low }) do
				local names = levels.layout(n, tn, rnd or nil)
				local gap = longest_gap(names)
				t.ok(gap <= MAX_GAP, string.format("level %d tunnel %d%s: %d lines with no wall", n, tn, rnd == high and " (jitter high)" or rnd == low and " (jitter low)" or "", gap))
			end
		end
	end
end)

t.case("a tunnel ends on a wall: the medium zone is followed by the last wall within two lines", function()
	-- Adversarial where: a tunnel that ends in a run of paper lets the ball
	-- leave at the speed it gathered on the way, and into the next tunnel.
	for n = 1, CONTENT_LAST do
		for tn = 1, levels.tunnel_count(n) do
			local names = layout_of(n, tn)
			local zones = levels.zones(n, tn, names)
			local last_wall = 0
			for i = 1, #names do
				if is_real_wall(names[i]) then last_wall = i end
			end
			local where = "level " .. n .. " tunnel " .. tn
			t.ok(#names - last_wall == 0, where .. ": " .. (#names - last_wall) .. " lines after the last wall")
			t.ok(zones and #zones >= 1 and zones[#zones].to - growth.DEFAULT_GAP >= #names - 3, where .. ": the last wall does not stand just above the zone")
		end
	end
end)

t.case("every tunnel holds many walls of varied materials and thicknesses", function()
	-- Adversarial where: a tunnel of a dozen identical plates, or of walls that
	-- differ by material alone, is the same wall again and again.
	for n = 1, CONTENT_LAST do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = layout_of(n, tn)
			local walls, kinds, mats = 0, {}, {}
			local distinct = 0
			for i, name in ipairs(names) do
				if is_real_wall(name) then
					walls = walls + 1
					if not mats[name] then mats[name] = true end
					local key = name .. string.format("%.4g", thick[i])
					if not kinds[key] then
						kinds[key] = true
						distinct = distinct + 1
					end
				end
			end
			local where = "level " .. n .. " tunnel " .. tn
			t.ok(walls >= 24, where .. " holds only " .. walls .. " wall lines")
			t.ok(distinct >= 8, where .. " holds only " .. distinct .. " different walls")
			local m = 0
			for _ in pairs(mats) do m = m + 1 end
			t.ok(m >= 2, where .. " holds only " .. m .. " materials")
		end
	end
end)

t.case("every level holds a stack: three or more walls in a row, of at least two materials", function()
	-- Adversarial where: stacks of one material (a thick slab split in lines),
	-- or walls always separated by paper, never make the ball break through
	-- several different walls without a breath.
	for n = 1, CONTENT_LAST do
		local found = false
		each_tunnel(n, n, function(_, _, names)
			local i = 1
			while i <= #names do
				if is_real_wall(names[i]) then
					local j = i
					local mats = {}
					local count = 0
					while j <= #names and is_real_wall(names[j]) do
						mats[names[j]] = true
						count = count + 1
						j = j + 1
					end
					local m = 0
					for _ in pairs(mats) do m = m + 1 end
					if count >= 3 and m >= 2 then found = true end
					i = j
				else
					i = i + 1
				end
			end
		end)
		t.ok(found, "level " .. n .. " holds no stack of walls")
	end
end)

-- The kept-ball snapshot (main/keep.lua) of a ball of levels.expected_ball.
local function kept_of(ball)
	if ball.name == "rubber" then return nil end
	return { ball = ball.name, stacks = ball.stacks }
end

t.case("perfect pumping clears levels 1 to 4 with every ball, the plain ball the first two", function()
	-- Adversarial where: a block sized for the plain ball alone locks a heavier
	-- one (thicker plug, the same wall), or a heavy ball's walls loop forever.
	local balls = { { "rubber", 1 } }
	for _, name in ipairs({ "iron", "tungsten", "diamond" }) do
		balls[#balls + 1] = { name, 1 }
		balls[#balls + 1] = { name, 4 }
	end
	for _, b in ipairs(balls) do
		local kept = b[1] ~= "rubber" and { ball = b[1], stacks = b[2] } or nil
		for n = 1, (b[1] == "rubber" and levels.LAST_PLAIN or #levels.LEVELS) do
			local time = run.simulate(n, 1 / 120, 2500, nil, nil, kept)
			local where = b[1] .. " x" .. b[2] .. " level " .. n
			t.ok(time, where .. " not finished in 2500 s")
		end
	end
end)

t.case("perfect pumping clears generated levels with the ball they are sized for", function()
	for _, n in ipairs({ 5, 10, 20, 40, 41, 70, 100 }) do
		local ball = levels.expected_ball(n)
		local time = run.simulate(n, 1 / 120, 2500, nil, nil, kept_of(ball))
		local where = "level " .. n .. " with " .. ball.name .. " x" .. ball.stacks
		t.ok(time, where .. " not finished in 2500 s")
	end
end)

-- A crate is a 15 mm slat wall: 535 J at that thickness against glass's 374 J and card's 8 J, so
-- "lighter than every wall" no longer holds under the fracture law and is not asserted.
t.case("a soaked crate goes soft like paper", function()
	local layout = {}
	for i = 1, 200 do layout[i] = i == 75 and "crate" or "paper" end
	local z = { from = growth.DEFAULT_GAP + 50, to = growth.DEFAULT_GAP + 100, medium = 8, real = 1000, kind = "water" }
	local wet = growth.new({ medium = growth.AIR, layout = layout, zones = { z } })
	local dry = growth.new({ medium = growth.AIR, layout = layout })
	t.ok(growth.strength(wet, 75) < growth.strength(dry, 75))
end)

return t.finish()
