-- Tests for main/fracture.lua: the wall-material table and its break-energy law.
--
-- API assumed (the research names no field names; these are the plan's own words):
--   fracture.MATERIALS[name] = {
--     law       = "plug" | "power",   -- plug: E = pi tau t^2.5 sqrt(D - t) below D/2, (pi/2) D t^2 tau above
--     density   = kg/m^3,             -- slab density, used by plug_mass
--     wear      = 0..1,               -- strength lost per failed hit
--     thickness = metres,             -- default wall thickness
--     fantasy   = boolean,
--     rank      = number,             -- presentation order, ascending with break energy
--   }
--   fracture.energy(name, t)        -> joules a 1 m ball must bring to break a wall of thickness t (m)
--   fracture.plug_mass(name, t)     -> kg of the plug the ball pushes out
--   fracture.thickness_for(name, E) -> thickness (m) whose energy is E, rounded to two significant digits
-- `name` is the key into MATERIALS ("paper", ..., "dragonscale", "skyiron", "worldtree", ...).
-- Reference ball diameter D = 1 m; tunnel span 4 m, so glass, wood and crate carry the span ratio 4 / 6.7 = 0.597.
local fracture = require("main.fracture")
local t = require("test.harness")

local REAL = { "paper", "card", "crate", "glass", "wood", "brick", "steel", "concrete", "stone",
	"titanium", "obsidian", "diamond" }
local FANTASY = { "mythril", "orichalcum", "kryptonite", "adamantine", "beskar", "dragonscale",
	"skyiron", "aether", "vibranium", "worldtree", "alchemical", "adamantium" }
local ALL = {}
for _, n in ipairs(REAL) do ALL[#ALL + 1] = n end
for _, n in ipairs(FANTASY) do ALL[#ALL + 1] = n end

local SPAN = 4 / 6.7

local function rel(a, b)
	return math.abs(a - b) / math.abs(b)
end

local function finite(x)
	return x == x and x > -math.huge and x < math.huge
end

local function round2(x)
	return tonumber(string.format("%.1e", x))
end

-- Collects every failing row of a table-driven case, then raises one error naming them all.
local function report(fails)
	if #fails > 0 then error(#fails .. " rows failed:\n     " .. table.concat(fails, "\n     "), 2) end
end

t.case("every research material and fantasy tier exists with its flags, law, wear and default thickness", function()
	-- Adversarial where: a missing tier, a fantasy flag on a real material (or the reverse), a wrong
	-- law for a material the research gives to NDRC or flexure, or a wear that lets a wall stay
	-- unbreakable all change gameplay silently; the table is the only place any of it is stated.
	local M = fracture.MATERIALS
	local fails = {}
	local fantasy_count, real_count = 0, 0
	for name, m in pairs(M) do
		if m.fantasy then fantasy_count = fantasy_count + 1 else real_count = real_count + 1 end
	end
	if fantasy_count ~= 12 then fails[#fails + 1] = "fantasy count " .. fantasy_count end
	if real_count ~= 12 then fails[#fails + 1] = "real count " .. real_count end

	local law = { paper = "power", card = "power", crate = "power", glass = "power", wood = "power",
		brick = "plug", steel = "plug", concrete = "power", stone = "power", titanium = "plug",
		obsidian = "power", diamond = "plug" }
	local wear = { paper = 0.3, card = 0.15, crate = 0.3, glass = 0.4, wood = 0.15, brick = 0.3,
		steel = 0.12, concrete = 0.3, stone = 0.12, titanium = 0.1, obsidian = 0.1, diamond = 0.08 }
	local thick = { paper = 0.0001, card = 0.004, crate = 0.015, glass = 0.006, wood = 0.038,
		brick = 0.11, steel = 0.05, concrete = 0.3, stone = 0.3, titanium = 0.05, obsidian = 0.3,
		diamond = 0.2 }
	local density = { steel = 7850, concrete = 2400, diamond = 3510, mythril = 3900, orichalcum = 8400,
		adamantine = 6000, dragonscale = 2500, skyiron = 8000, aether = 2650, worldtree = 900,
		alchemical = 19300, beskar = 7800, kryptonite = 4000, vibranium = 10000, adamantium = 12000 }
	for _, name in ipairs(REAL) do
		local m = M[name]
		if not m then
			fails[#fails + 1] = name .. " missing"
		else
			if m.fantasy then fails[#fails + 1] = name .. " flagged fantasy" end
			if m.law ~= law[name] then fails[#fails + 1] = name .. " law " .. tostring(m.law) end
			if m.wear ~= wear[name] then fails[#fails + 1] = name .. " wear " .. tostring(m.wear) end
			if not m.thickness or rel(m.thickness, thick[name]) > 1e-9 then
				fails[#fails + 1] = name .. " thickness " .. tostring(m.thickness)
			end
			if density[name] and m.density ~= density[name] then
				fails[#fails + 1] = name .. " density " .. tostring(m.density)
			end
		end
	end
	for _, name in ipairs(FANTASY) do
		local m = M[name]
		if not m then
			fails[#fails + 1] = name .. " missing"
		else
			if m.fantasy ~= true then fails[#fails + 1] = name .. " not flagged fantasy" end
			if m.law ~= "plug" then fails[#fails + 1] = name .. " law " .. tostring(m.law) end
			if not (m.wear and m.wear >= 0.05 and m.wear <= 0.08) then
				fails[#fails + 1] = name .. " wear " .. tostring(m.wear)
			end
			if not (m.thickness and m.thickness > 0) then fails[#fails + 1] = name .. " thickness" end
			if m.density ~= density[name] then fails[#fails + 1] = name .. " density " .. tostring(m.density) end
		end
	end
	report(fails)
end)

t.case("energy matches the research table within 5% at every sourced thickness", function()
	-- Adversarial where: a wrong exponent, tau, or a span factor applied to the wrong material (or
	-- forgotten on glass, wood, crate) shifts a row by far more than 5% while still looking monotonic.
	-- Rows are (material, thickness m, joules); flexure rows carry the 0.597 span factor, paper, card,
	-- brick and every plug or NDRC row do not.
	local rows = {
		{ "paper", 0.0001, 1.5 },
		{ "card", 0.004, 8 }, { "card", 0.1, 200 }, { "card", 1, 2.0e3 },
		{ "crate", 0.015, 60 * SPAN }, { "crate", 0.05, 3.7e2 * SPAN }, { "crate", 0.2, 2.9e3 * SPAN },
		{ "glass", 0.006, 42 * SPAN }, { "glass", 0.05, 3.5e2 * SPAN }, { "glass", 1, 7.0e3 * SPAN },
		{ "wood", 0.038, 4.2e3 * SPAN }, { "wood", 0.1, 1.1e4 * SPAN }, { "wood", 1, 1.1e5 * SPAN },
		{ "brick", 0.11, 2.0e4 }, { "brick", 0.05, 2.9e3 }, { "brick", 0.2, 8.5e4 }, { "brick", 1, 2.7e6 },
		{ "steel", 0.05, 4.9e5 }, { "steel", 0.1, 2.7e6 }, { "steel", 0.2, 1.4e7 },
		{ "steel", 0.5, 1.1e8 }, { "steel", 1, 4.5e8 },
		{ "concrete", 0.3, 7.5e6 }, { "concrete", 0.05, 1.3e5 }, { "concrete", 0.2, 3.0e6 },
		{ "concrete", 0.5, 2.4e7 }, { "concrete", 1, 1.2e8 },
		{ "stone", 0.3, 1.8e7 }, { "stone", 0.05, 3.1e5 }, { "stone", 1, 2.8e8 },
		{ "titanium", 0.05, 9.8e5 }, { "titanium", 0.2, 2.9e7 }, { "titanium", 1, 9.0e8 },
		{ "obsidian", 0.3, 1.6e7 }, { "obsidian", 0.05, 2.8e5 }, { "obsidian", 1, 2.5e8 },
		{ "diamond", 0.2, 5.0e7 }, { "diamond", 0.05, 1.7e6 }, { "diamond", 1, 1.6e9 },
		{ "mythril", 0.2, 6.0e7 }, { "mythril", 1, 1.9e9 },
		{ "orichalcum", 0.2, 1.2e8 }, { "orichalcum", 1, 3.8e9 },
		{ "adamantine", 0.2, 2.5e8 }, { "adamantine", 1, 7.9e9 },
		{ "dragonscale", 0.2, 5.0e8 }, { "dragonscale", 1, 1.6e10 },
		{ "skyiron", 0.2, 1.0e9 }, { "skyiron", 1, 3.1e10 },
		{ "aether", 0.2, 2.0e9 }, { "aether", 1, 6.3e10 },
		{ "worldtree", 0.2, 5.0e9 }, { "worldtree", 1, 1.6e11 },
		{ "alchemical", 0.2, 2.0e10 }, { "alchemical", 1, 6.3e11 },
		{ "beskar", 0.2, 7.5e8 }, { "beskar", 1, 2.4e10 },
		{ "kryptonite", 0.2, 4.0e8 }, { "kryptonite", 1, 1.3e10 },
		{ "vibranium", 0.2, 3.0e9 }, { "vibranium", 1, 9.4e10 },
		{ "adamantium", 0.2, 1.3e10 }, { "adamantium", 1, 3.9e11 },
	}
	local fails = {}
	for _, r in ipairs(rows) do
		local got = fracture.energy(r[1], r[2])
		if not finite(got) or rel(got, r[3]) > 0.05 then
			fails[#fails + 1] = string.format("%s at %g m: expected %.3g J, got %.3g J", r[1], r[2], r[3], got)
		end
	end
	report(fails)
end)

t.case("energy rises strictly with thickness for every material, across both sides of D/2", function()
	-- Adversarial where: a branch switch at t = D/2 that drops the energy (wrong constant on one
	-- side) or a law whose exponent turns negative breaks the invariant that a thicker wall costs
	-- more, which the generator's inversion relies on.
	local grid = {}
	local x = 1e-4
	while x < 10 do
		grid[#grid + 1] = x
		x = x * 1.05
	end
	grid[#grid + 1] = 0.4999
	grid[#grid + 1] = 0.5
	grid[#grid + 1] = 0.5001
	table.sort(grid)
	local fails = {}
	for _, name in ipairs(ALL) do
		local prev, prev_t = fracture.energy(name, grid[1]), grid[1]
		for i = 2, #grid do
			local e = fracture.energy(name, grid[i])
			if not (e > prev) then
				fails[#fails + 1] = string.format("%s: E(%g)=%.6g not above E(%g)=%.6g", name, grid[i], e, prev_t, prev)
				break
			end
			prev, prev_t = e, grid[i]
		end
	end
	report(fails)
end)

t.case("plug-law energy is continuous at t = D/2", function()
	-- Adversarial where: the thin branch (sphere chord) and the thick branch (full-diameter shear)
	-- disagree by a constant at D/2, leaving a step that a wall of exactly 0.5 m would fall into.
	local fails = {}
	for _, name in ipairs(ALL) do
		if fracture.MATERIALS[name].law == "plug" then
			local lo = fracture.energy(name, 0.5 * (1 - 1e-9))
			local mid = fracture.energy(name, 0.5)
			local hi = fracture.energy(name, 0.5 * (1 + 1e-9))
			if rel(lo, hi) > 1e-6 or rel(mid, hi) > 1e-6 or rel(lo, mid) > 1e-6 then
				fails[#fails + 1] = string.format("%s: below %.9g, at %.9g, above %.9g", name, lo, mid, hi)
			end
		end
	end
	t.ok(#fails == 0 and fracture.MATERIALS.steel.law == "plug", "steel must be a plug-law material")
	report(fails)
end)

t.case("thickness_for inverts energy to two significant digits on both plug branches", function()
	-- Adversarial where: an inverse that handles only the t < D/2 branch, forgets the span factor of
	-- flexure materials, or rounds to the wrong digit gives the generator a wall that is not the
	-- energy it asked for. Rows with two-digit thicknesses must come back exactly; rows with a
	-- third digit must round to the nearest two-digit value (0.0374 -> 0.037, 0.0376 -> 0.038).
	local exact = { 0.012, 0.05, 0.11, 0.2, 0.45, 0.5, 0.55, 0.9, 1.5, 2.2 }
	local rounded = { { 0.0374, 0.037 }, { 0.0376, 0.038 }, { 0.2449, 0.24 }, { 0.2451, 0.25 },
		{ 0.5049, 0.5 }, { 0.5051, 0.51 } }
	local fails = {}
	for _, name in ipairs(ALL) do
		for _, tt in ipairs(exact) do
			local got = fracture.thickness_for(name, fracture.energy(name, tt))
			if not finite(got) or rel(got, tt) > 1e-9 then
				fails[#fails + 1] = string.format("%s: t=%g came back %.12g", name, tt, got)
			end
		end
		for _, r in ipairs(rounded) do
			local got = fracture.thickness_for(name, fracture.energy(name, r[1]))
			if not finite(got) or rel(got, r[2]) > 1e-9 then
				fails[#fails + 1] = string.format("%s: t=%g expected %g, got %.12g", name, r[1], r[2], got)
			end
		end
	end
	report(fails)
end)

t.case("thickness_for always answers with at most two significant digits, even for energies off the table", function()
	-- Adversarial where: an inverse that returns the raw root (3.14159...) rather than the rounded
	-- value breaks the generator's promise of readable wall thicknesses; the energies are not
	-- produced by energy(), so no round trip hides the missing rounding.
	local energies = { 3.3e-2, 7.7, 123, 4567, 8.9e4, 3.14159e6, 2.718e8, 5.5555e10, 1.2345e12 }
	local fails = {}
	for _, name in ipairs(ALL) do
		for _, e in ipairs(energies) do
			local got = fracture.thickness_for(name, e)
			if not finite(got) or not (got > 0) or got ~= round2(got) then
				fails[#fails + 1] = string.format("%s: E=%g gave %.12g", name, e, got)
			end
		end
	end
	report(fails)
end)

t.case("at 0.2 m the break energies follow the research order, every fantasy tier above diamond", function()
	-- Adversarial where: a constant that puts obsidian above titanium (the old force-order
	-- inversion) or a fantasy tier below diamond makes the ladder non-monotone at one thickness.
	-- wood < brick is not asserted: with the 0.597 span factor wood is 1.3e4 J against brick 8.5e4 J, below it.
	local e = {}
	for _, name in ipairs(ALL) do e[name] = fracture.energy(name, 0.2) end
	local chain = { "wood", "concrete", "obsidian", "stone", "steel", "titanium", "diamond" }
	local fails = {}
	for i = 1, #chain - 1 do
		if not (e[chain[i]] < e[chain[i + 1]]) then
			fails[#fails + 1] = string.format("%s %.4g not below %s %.4g", chain[i], e[chain[i]], chain[i + 1], e[chain[i + 1]])
		end
	end
	if not (e.brick < e.concrete) then fails[#fails + 1] = "brick not below concrete" end
	if not (e.brick < e.obsidian) then fails[#fails + 1] = "brick not below obsidian" end
	for _, name in ipairs(FANTASY) do
		if not (e[name] > e.diamond) then
			fails[#fails + 1] = string.format("%s %.4g not above diamond %.4g", name, e[name], e.diamond)
		end
	end
	report(fails)
end)

t.case("rank order equals break-energy order at 0.2 m, with distinct ranks", function()
	-- Adversarial where: a hand-typed rank that disagrees with the energies (a tier inserted in the
	-- wrong place) makes the effects, the map width and the hitstop scale against the wrong ladder.
	-- Paper is left out: its law at 0.2 m is outside the research table.
	local names = {}
	for _, name in ipairs(ALL) do
		if name ~= "paper" then names[#names + 1] = name end
	end
	local e = {}
	for _, name in ipairs(names) do e[name] = fracture.energy(name, 0.2) end
	table.sort(names, function(a, b) return e[a] < e[b] end)
	local fails = {}
	for i = 1, #names - 1 do
		local a, b = names[i], names[i + 1]
		local ra, rb = fracture.MATERIALS[a].rank, fracture.MATERIALS[b].rank
		if type(ra) ~= "number" or type(rb) ~= "number" or not (ra < rb) then
			fails[#fails + 1] = string.format("%s (%.4g J, rank %s) vs %s (%.4g J, rank %s)", a, e[a], tostring(ra), b, e[b], tostring(rb))
		end
	end
	report(fails)
end)

t.case("no NaN or infinity from energy, plug_mass or thickness_for at extreme thickness and energy", function()
	-- Adversarial where: sqrt(D - t) with t past D (NaN for a 1000 m wall), t^a at 1e-6 flushing to
	-- zero energy, or an inverse of a huge energy overflowing, would poison every comparison the
	-- break test makes with the number.
	local fails = {}
	for _, name in ipairs(ALL) do
		for _, tt in ipairs({ 1e-6, 1e3 }) do
			local e = fracture.energy(name, tt)
			local m = fracture.plug_mass(name, tt)
			if not finite(e) or not (e > 0) then fails[#fails + 1] = string.format("%s energy(%g)=%s", name, tt, tostring(e)) end
			if not finite(m) or not (m >= 0) then fails[#fails + 1] = string.format("%s plug_mass(%g)=%s", name, tt, tostring(m)) end
		end
		for _, en in ipairs({ 1e-30, 1e300 }) do
			local th = fracture.thickness_for(name, en)
			if not finite(th) or not (th > 0) then fails[#fails + 1] = string.format("%s thickness_for(%g)=%s", name, en, tostring(th)) end
		end
	end
	report(fails)
end)

t.case("plug_mass is the slab density times the plug cylinder of the sphere's chord", function()
	-- Adversarial where: a plug mass that ignores the chord (uses the full ball cross-section below
	-- D/2) or the density makes a wall's share of the ball's speed wrong, so heavy walls feel as
	-- light as thin ones; the research anchors are steel 0.05 m 59 kg, concrete 0.3 m 475 kg,
	-- diamond 0.2 m 353 kg. Past D/2 the chord is the full diameter and the mass stays continuous.
	local anchors = { { "steel", 0.05, 59 }, { "concrete", 0.3, 475 }, { "diamond", 0.2, 353 } }
	local fails = {}
	for _, a in ipairs(anchors) do
		local got = fracture.plug_mass(a[1], a[2])
		if not finite(got) or rel(got, a[3]) > 0.05 then
			fails[#fails + 1] = string.format("%s at %g m: expected %g kg, got %.4g", a[1], a[2], a[3], got)
		end
	end
	for _, name in ipairs(ALL) do
		local m = fracture.MATERIALS[name]
		if m.law == "plug" then
			for _, tt in ipairs({ 0.03, 0.2, 0.5, 0.8, 2 }) do
				local chord = tt <= 0.5 and 2 * math.sqrt(tt * (1 - tt)) or 1
				local want = m.density * (math.pi / 4) * chord * chord * tt
				local got = fracture.plug_mass(name, tt)
				if not finite(got) or rel(got, want) > 0.02 then
					fails[#fails + 1] = string.format("%s at %g m: expected %.4g kg, got %.4g", name, tt, want, got)
				end
			end
		end
	end
	local steel = fracture.plug_mass("steel", 0.5 * (1 - 1e-9))
	if rel(steel, fracture.plug_mass("steel", 0.5 * (1 + 1e-9))) > 1e-6 then
		fails[#fails + 1] = "steel plug mass jumps at D/2"
	end
	report(fails)
end)

return t.finish()
