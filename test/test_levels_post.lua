-- Post-build cases for main/levels.lua: what the generator's own code paths
-- introduce - repeatable layouts, bad level numbers, the stage cap, the
-- level cache, zone walls the plain ball must be able to break, and the
-- energy of the walls the generator sizes.
local fracture = require("main.fracture")
local growth = require("main.growth")
local levels = require("main.levels")
local t = require("test.harness")

local function is_real_wall(name)
	local lt = growth.TYPE_BY_NAME[name]
	return lt ~= nil and growth.is_wall(lt) and not lt.crate
end

-- Flattens a layout into one comparable string.
local function signature(names, thick)
	local out = {}
	for i, name in ipairs(names) do out[i] = name .. ":" .. string.format("%.17g", thick[i]) end
	return table.concat(out, ",")
end

-- The walls of a layout in order, as "name:thickness" (paper and crates left out).
local function walls_of(names, thick)
	local out = {}
	for i, name in ipairs(names) do
		if is_real_wall(name) then out[#out + 1] = name .. ":" .. string.format("%.17g", thick[i]) end
	end
	return table.concat(out, ",")
end

-- A deterministic random function: the same seed gives the same sequence.
local function lcg(seed)
	local x = seed
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

t.case("a generated level is the same every time it is asked for, and a varied layout never disturbs it", function()
	-- Adversarial where: a generator that reads math.random or the clock, or a
	-- layout that varies paper runs in the shared cached beats, gives two
	-- players (or two asks) different levels, and a walls-and-thicknesses
	-- proof made on one layout would not hold for the next.
	for _, n in ipairs({ 5, 39, 40, 41, 100, 137, 289 }) do
		local fresh = levels.generate(n)
		for tn = 1, levels.tunnel_count(n) do
			local a1, a2 = levels.layout(n, tn)
			local before = signature(a1, a2)
			-- A varied layout built in between.
			levels.layout(n, tn, lcg(n * 7 + tn))
			local b1, b2 = levels.layout(n, tn)
			t.eq(signature(b1, b2), before, "level " .. n .. " tunnel " .. tn .. " changed after a varied layout")
			local c1, c2 = levels.layout(n, tn, lcg(99))
			local d1, d2 = levels.layout(n, tn, lcg(99))
			t.eq(signature(c1, c2), signature(d1, d2), "level " .. n .. " tunnel " .. tn .. " differs for one random sequence")
			local bf, bg = fresh.tunnels[tn].beats, levels.get(n).tunnels[tn].beats
			t.eq(#bf, #bg, "generate(" .. n .. ") differs from get in beat count")
			for i = 1, #bf do
				t.eq(bf[i][1] .. ":" .. bf[i][2], bg[i][1] .. ":" .. bg[i][2], "beat " .. i .. " of generate(" .. n .. ")")
			end
		end
	end
end)

t.case("jitter at both ends of its range moves paper only: the generated walls and their thicknesses never change", function()
	-- Adversarial where: jitter applied to a wall's count or thickness, or to
	-- a zone, at an extreme of the random function (0 and just below 1) breaks
	-- the energy each wall was sized for.
	for _, n in ipairs({ 5, 40, 100, 150 }) do
		for tn = 1, levels.tunnel_count(n) do
			local base = walls_of(levels.layout(n, tn))
			t.eq(walls_of(levels.layout(n, tn, function() return 0 end)), base, "level " .. n .. " tunnel " .. tn .. " walls moved at random = 0")
			t.eq(walls_of(levels.layout(n, tn, function() return 0.999999 end)), base, "level " .. n .. " tunnel " .. tn .. " walls moved at random near 1")
		end
	end
end)

-- Lines of tunnel tn of level n, with `rnd` as the jitter.
local function tunnel_length(n, tn, rnd)
	return #levels.layout(n, tn, rnd)
end

t.case("tunnels stop gaining stages past STAGE_CAP: their length is the same far beyond it, with or without jitter", function()
	-- Adversarial where: a stage count that keeps growing with n, so a level
	-- past a few hundred is thousands of lines long and takes minutes to
	-- build, or a cap that bends the length of one tunnel only.
	for tn = 1, 3 do
		local at_cap = tunnel_length(levels.STAGE_CAP, tn)
		local far = tunnel_length(1e6, tn)
		t.ok(far < 3 * at_cap, string.format("tunnel %d: %d lines at level 1e6, %d at the cap", tn, far, at_cap))
		t.ok(tunnel_length(1e6, tn, function() return 0.999999 end) <= far, "jitter lengthened tunnel " .. tn)
	end
	t.ok(tunnel_length(levels.STAGE_CAP - 60, 3) < tunnel_length(levels.STAGE_CAP, 3), "a level 60 below the cap is not shorter than the cap's")
end)

t.case("a huge level number gives a finite, bounded layout of positive thicknesses", function()
	-- Adversarial where: the energy scale grows by a fixed ratio per level, so
	-- at n = 1e6 it overflows to infinity; a thickness search fed infinity
	-- gives NaN or a layout with no end, and the level never loads.
	for _, n in ipairs({ 500, 5000, 1e6 }) do
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = levels.layout(n, tn)
			t.ok(#names > 0 and #names < 40000, "level " .. n .. " tunnel " .. tn .. " has " .. #names .. " lines")
			for i, th in ipairs(thick) do
				t.ok(th == th and th > 0 and th < math.huge, "level " .. n .. " tunnel " .. tn .. " line " .. i .. " has thickness " .. tostring(th))
			end
		end
	end
end)

t.case("a level number that is not a whole number from 1 up is refused or gives a valid level", function()
	-- Adversarial where: 0, a negative, a fraction or NaN reaching the
	-- generator unchecked either loads a level built from a negative energy
	-- scale or dies on an internal nil index, with no hint of which level was
	-- asked for.
	local rows = {
		{ name = "zero", n = 0 }, { name = "minus one", n = -1 }, { name = "half", n = 0.5 },
		{ name = "fraction past designed", n = 5.5 }, { name = "NaN", n = 0 / 0 }, { name = "infinity", n = math.huge },
	}
	for _, row in ipairs(rows) do
		local ok, err = pcall(function()
			local names, thick = levels.layout(row.n, 1)
			for i, name in ipairs(names) do
				t.ok(growth.TYPE_BY_NAME[name] and thick[i] > 0, "line " .. i .. " is not a known type with a positive thickness")
			end
			-- A level that loads must also hold up under a held shift.
			local s = growth.new({ layout = names, thickness = thick, medium = levels.medium(row.n, 1), zones = levels.zones(row.n, 1, names) })
			growth.shift(s, 1)
			for _ = 1, 60 * 30 do growth.step(s, 1 / 60) end
			t.eq(growth.cleared(s), false, "cleared by a held shift")
		end)
		if not ok then
			t.ok(tostring(err):find("level", 1, true), row.name .. " fails with an error that does not name the level: " .. tostring(err))
		end
	end
end)

t.case("asking for many distinct levels does not keep every one in memory", function()
	-- Adversarial where: a cache that stores every level ever asked for grows
	-- by the size of a level (about 19 KB) per ask, so a run through hundreds
	-- of endless levels, or a tool walking thousands, holds all of them.
	collectgarbage()
	collectgarbage()
	local before = collectgarbage("count")
	for n = 2001, 2060 do levels.get(n) end
	collectgarbage()
	collectgarbage()
	local grown_kb = collectgarbage("count") - before
	t.ok(grown_kb < 2048, string.format("60 levels kept %.0f KB of memory", grown_kb))
	-- The levels asked for are still correct afterwards.
	t.eq(levels.tunnel_count(2001), 3)
end)

t.case("a generated level's stopping walls are slabs of a material that holds them, at their real thickness", function()
	-- Adversarial where: the thickness drawn for a wall is not the one that
	-- costs the energy it is said to hold (a rounded or clamped thickness),
	-- or a material is used that cannot hold the energy within the cap.
	local design = require("tools.design")
	local checked = 0
	for _, n in ipairs({ 5, 10, 25, 40, 70, 100, 130 }) do
		local ball = levels.expected_ball(n)
		for tn = 1, levels.tunnel_count(n) do
			for _, s in ipairs(levels.get(n).tunnels[tn].stops) do
				if s.held and not s.fixed and not s.zone then
					checked = checked + 1
					local cost = design.wall_energy(s.name, s.thickness, ball)
					t.ok(math.abs(cost / s.energy - 1) < 0.01, string.format("level %d tunnel %d %s %.4g m costs %.4g J, listed %.4g J", n, tn, s.name, s.thickness, cost, s.energy))
					local listed = false
					for _, o in ipairs(levels.slab_options(n, s.energy * 0.97, ball)) do
						if o[1] == s.name then listed = true end
					end
					t.ok(listed or s.name == "wood", string.format("level %d tunnel %d: %s is no slab option for %.4g J", n, tn, s.name, s.energy))
				end
			end
		end
	end
	t.ok(checked > 150, "only " .. checked .. " stopping walls checked")
end)

t.case("the expected ball never gets weaker as levels rise, and past the ladder it stays the strongest", function()
	-- Adversarial where: a ladder not sorted by air energy (5x iron against 1x
	-- tungsten) or a search that restarts at a level gives a later level a
	-- weaker expected ball than an earlier one, and zone walls sized for the
	-- weaker ball lock the stronger ball's level.
	local last = levels.air_energy(levels.expected_ball(levels.LAST_DESIGNED + 1))
	for n = levels.LAST_DESIGNED + 1, 3000 do
		local e = levels.air_energy(levels.expected_ball(n))
		t.ok(e >= last, "level " .. n .. " expects a weaker ball than level " .. (n - 1))
		last = e
	end
	t.eq(levels.expected_ball(levels.LAST_PLAIN).name, "rubber", "the last plain level is sized for the plain ball")
	t.eq(levels.expected_ball(levels.LAST_PLAIN + 1).name, "iron", "the next level is sized for iron")
	t.eq(levels.expected_ball(1e6).name, "tungsten")
	t.eq(levels.expected_ball(1e6).stacks, growth.MAX_STACKS)
end)

t.case("the walls in and just above every liquid or gas zone break under perfect pumping, entered at the speed the tunnel before leaves it", function()
	-- Adversarial where: a zone wall sized from the zone's top energy with a
	-- liquid whose lift turns the ball back every time (a rubber ball in honey
	-- or water) is a wall the ball can never reach; the lift's wear must let it
	-- through.
	local design = require("tools.design")
	local zones, stops = 0, 0
	for n = 1, 100 do
		local ball = levels.expected_ball(n)
		local v = levels.entry_speed(n)
		for tn = 1, levels.tunnel_count(n) do
			local names, thick = levels.layout(n, tn)
			local zs = levels.zones(n, tn, names)
			local res = design.walk({ names = names, thick = thick, medium = levels.medium(n, tn), zones = zs }, ball, v, 0, levels.CROSS_BUDGET)
			t.ok(not res.stuck, string.format("level %d tunnel %d: pumping gave up", n, tn))
			for _, z in ipairs(zs or {}) do
				zones = zones + 1
				for _, s in ipairs(res.stops) do
					if s.height >= z.from and s.height <= z.to + 3 then
						stops = stops + 1
						t.ok(s.crossings ~= nil, string.format("level %d tunnel %d %s zone wall at line %d was never broken", n, tn, tostring(z.kind), s.line))
					end
				end
			end
			v = res.exit and res.exit.speed or v
		end
	end
	t.ok(zones >= 30, "only " .. zones .. " zones checked")
	t.ok(stops >= 30, "only " .. stops .. " stops in zones checked")
end)

return t.finish()
