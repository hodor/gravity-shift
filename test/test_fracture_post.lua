-- Tests for main/fracture.lua behaviors the table-and-law contract does not name: invalid
-- arguments, the fantasy ladder at every thickness, the sanity of table values, rank as a
-- permutation, and the inverse at the ends of its range.
local fracture = require("main.fracture")
local t = require("test.harness")

local NAMES = {}
for name in pairs(fracture.MATERIALS) do NAMES[#NAMES + 1] = name end
table.sort(NAMES)

local function rel(a, b)
	return math.abs(a - b) / math.abs(b)
end

local function finite(x)
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

-- Collects every failing row of a table-driven case, then raises one error naming them all.
local function report(fails)
	if #fails > 0 then error(#fails .. " rows failed:\n     " .. table.concat(fails, "\n     "), 2) end
end

-- A call either raises or returns a number that `ok_value` accepts.
local function raises_or(ok_value, fn, ...)
	local ok, v = pcall(fn, ...)
	if not ok then return true end
	return ok_value(v), v
end

t.case("a name outside the table raises from every entry point instead of returning a number", function()
	-- Adversarial where: a typo in a level's material name that falls through to a default
	-- material, or to NaN, builds a wall of the wrong strength silently; only a raise surfaces it.
	local fails = {}
	local entry = { energy = fracture.energy, plug_mass = fracture.plug_mass,
		thickness_for = fracture.thickness_for }
	for _, bad in ipairs({ "unobtainium", "", "Steel", "rank", "MATERIALS" }) do
		for fname, fn in pairs(entry) do
			local ok, v = pcall(fn, bad, 1)
			if ok then fails[#fails + 1] = string.format("%s(%q) returned %s", fname, bad, tostring(v)) end
		end
	end
	report(fails)
end)

t.case("zero thickness breaks for free and a negative thickness never yields NaN or negative joules or kilograms", function()
	-- Adversarial where: t^a with a negative t is NaN for the 1.5 and 2.274 exponents and a negative
	-- energy for the linear ones (paper at -0.1 m reads -1500 J), so a wall whose thickness a
	-- generator under-ran compares true against any ball and breaks, or poisons every comparison.
	-- t = 0 sits on the boundary: exactly zero energy and mass.
	local fails = {}
	local nonneg = function(v) return finite(v) and v >= 0 end
	for _, name in ipairs(NAMES) do
		if fracture.energy(name, 0) ~= 0 then fails[#fails + 1] = name .. " energy(0) ~= 0" end
		if fracture.plug_mass(name, 0) ~= 0 then fails[#fails + 1] = name .. " plug_mass(0) ~= 0" end
		for _, tt in ipairs({ -1e-9, -0.1, -0.5, -3 }) do
			local ok, v = raises_or(nonneg, fracture.energy, name, tt)
			if not ok then fails[#fails + 1] = string.format("%s energy(%g)=%s", name, tt, tostring(v)) end
			ok, v = raises_or(nonneg, fracture.plug_mass, name, tt)
			if not ok then fails[#fails + 1] = string.format("%s plug_mass(%g)=%s", name, tt, tostring(v)) end
		end
	end
	report(fails)
end)

t.case("thickness_for of zero or negative energy answers a positive finite thickness or raises, never NaN", function()
	-- Adversarial where: (E / e) ^ (1 / a) with a negative E is NaN for the non-linear power
	-- materials (crate, concrete, stone, obsidian) and math.max / math.min do not clamp NaN, so the
	-- generator receives a thickness that fails every comparison. E = 0 sits on the boundary and
	-- clamps to a positive thickness for every material.
	local fails = {}
	local positive = function(v) return finite(v) and v > 0 end
	for _, name in ipairs(NAMES) do
		local at_zero = fracture.thickness_for(name, 0)
		if not positive(at_zero) then fails[#fails + 1] = string.format("%s thickness_for(0)=%s", name, tostring(at_zero)) end
		for _, e in ipairs({ -1e-12, -5, -1e9 }) do
			local ok, v = raises_or(positive, fracture.thickness_for, name, e)
			if not ok then fails[#fails + 1] = string.format("%s thickness_for(%g)=%s", name, e, tostring(v)) end
		end
	end
	report(fails)
end)

t.case("fantasy tiers rise in strength from rank to rank at every wall thickness", function()
	-- Adversarial where: a fantasy tier whose shear strength sits out of rank order (a tier typed
	-- below its neighbour) passes the 0.2 m ordering but would invert on another wall; the plug
	-- law is linear in strength at a fixed thickness, so the ladder must hold at every thickness
	-- on both sides of D/2, and every tier must sit above diamond at its own default thickness.
	local fantasy = {}
	for _, name in ipairs(NAMES) do
		if fracture.MATERIALS[name].fantasy then fantasy[#fantasy + 1] = name end
	end
	table.sort(fantasy, function(a, b) return fracture.MATERIALS[a].rank < fracture.MATERIALS[b].rank end)
	local fails = {}
	if #fantasy ~= 12 then fails[#fails + 1] = "fantasy count " .. #fantasy end
	for _, tt in ipairs({ 0.01, 0.2, 0.4999, 0.5, 0.5001, 1, 3 }) do
		for i = 1, #fantasy - 1 do
			local a, b = fantasy[i], fantasy[i + 1]
			local ea, eb = fracture.energy(a, tt), fracture.energy(b, tt)
			if not (ea < eb) then
				fails[#fails + 1] = string.format("at %g m %s %.4g J not below %s %.4g J", tt, a, ea, b, eb)
			end
		end
	end
	local diamond_e = fracture.energy("diamond", fracture.MATERIALS.diamond.thickness)
	for _, name in ipairs(fantasy) do
		local m = fracture.MATERIALS[name]
		if not (fracture.energy(name, m.thickness) > diamond_e) then
			fails[#fails + 1] = name .. " default wall not above diamond default wall"
		end
	end
	report(fails)
end)

t.case("every material carries a density, wear and default thickness inside physical ranges", function()
	-- Adversarial where: a density typed in g/cm^3 (7.85), a wear typed as a percentage (30), a
	-- wear of 0 that never weakens a wall, or a thickness typed in millimetres (110) changes
	-- drag, hit count and wall size by orders of magnitude without breaking any other test.
	local fails = {}
	for _, name in ipairs(NAMES) do
		local m = fracture.MATERIALS[name]
		if not (finite(m.density) and m.density >= 100 and m.density <= 25000) then
			fails[#fails + 1] = name .. " density " .. tostring(m.density)
		end
		if not (finite(m.wear) and m.wear > 0 and m.wear < 1) then
			fails[#fails + 1] = name .. " wear " .. tostring(m.wear)
		end
		if not (finite(m.thickness) and m.thickness >= 1e-4 and m.thickness <= 1) then
			fails[#fails + 1] = name .. " thickness " .. tostring(m.thickness)
		end
		if m.law ~= "plug" and m.law ~= "power" then fails[#fails + 1] = name .. " law " .. tostring(m.law) end
		if type(m.fantasy) ~= "boolean" then fails[#fails + 1] = name .. " fantasy flag " .. tostring(m.fantasy) end
	end
	report(fails)
end)

t.case("ranks are the integers 1 to 24, each used once, with paper first", function()
	-- Adversarial where: paper is excluded from the energy sort, so an off-by-one in its slot
	-- duplicates a rank (paper and the weakest other material both 1) or leaves a gap, and every
	-- consumer that indexes a ladder of effects by rank reads the wrong entry or nil.
	local fails = {}
	local seen = {}
	if #NAMES ~= 24 then fails[#fails + 1] = "material count " .. #NAMES end
	for _, name in ipairs(NAMES) do
		local r = fracture.MATERIALS[name].rank
		if type(r) ~= "number" or r ~= math.floor(r) or r < 1 or r > 24 then
			fails[#fails + 1] = name .. " rank " .. tostring(r)
		elseif seen[r] then
			fails[#fails + 1] = string.format("rank %d on both %s and %s", r, seen[r], name)
		else
			seen[r] = name
		end
	end
	for r = 1, 24 do
		if not seen[r] then fails[#fails + 1] = "no material at rank " .. r end
	end
	if fracture.MATERIALS.paper.rank ~= 1 then
		fails[#fails + 1] = "paper rank " .. tostring(fracture.MATERIALS.paper.rank)
	end
	report(fails)
end)

t.case("thickness_for returns each material's own default thickness from its break energy", function()
	-- Adversarial where: the default thicknesses run from 0.1 mm (paper) to 0.3 m, which the
	-- pre-existing round-trip rows (0.012 m and up) never reach; a clamp or bisection bound that
	-- loses the tiny walls makes the generator miss the hand-authored levels' own walls.
	local fails = {}
	for _, name in ipairs(NAMES) do
		local m = fracture.MATERIALS[name]
		local got = fracture.thickness_for(name, fracture.energy(name, m.thickness))
		if not finite(got) or rel(got, m.thickness) > 1e-9 then
			fails[#fails + 1] = string.format("%s: default %g came back %.12g", name, m.thickness, got)
		end
	end
	report(fails)
end)

t.case("thickness_for answers a shrinking positive thickness for energies below paper's smallest", function()
	-- Adversarial where: the inverse of an energy under 1.5 J (a speck of paper) clamps to the
	-- lower search bound or returns 0, so two different tiny energies collapse into one wall;
	-- distinct energies below paper's default must still give distinct, shrinking, positive walls.
	local paper = fracture.MATERIALS.paper
	local paper_e = fracture.energy("paper", paper.thickness)
	local fails = {}
	local prev
	for _, factor in ipairs({ 0.99, 0.5, 0.1, 1e-3, 1e-6 }) do
		local got = fracture.thickness_for("paper", paper_e * factor)
		if not finite(got) or not (got > 0) or not (got < paper.thickness) then
			fails[#fails + 1] = string.format("energy x%g gave %s", factor, tostring(got))
		elseif prev and not (got < prev) then
			fails[#fails + 1] = string.format("energy x%g gave %g, not below %g", factor, got, prev)
		end
		prev = got
	end
	for _, name in ipairs(NAMES) do
		local got = fracture.thickness_for(name, 1e-3)
		if not finite(got) or not (got > 0) then
			fails[#fails + 1] = string.format("%s thickness_for(1e-3)=%s", name, tostring(got))
		end
	end
	report(fails)
end)

t.case("thickness_for is continuous across the plug branch switch at the energy of a D/2 wall", function()
	-- Adversarial where: the inverse picks the thin (bisection) or thick (closed form) branch by
	-- comparing E to the energy at D/2; an energy a hair on either side of that value must still
	-- give a wall of about 0.5 m, not a wall off by a branch constant.
	local fails = {}
	for _, name in ipairs(NAMES) do
		if fracture.MATERIALS[name].law == "plug" then
			local e = fracture.energy(name, 0.5)
			for _, k in ipairs({ 1 - 1e-6, 1, 1 + 1e-6 }) do
				local got = fracture.thickness_for(name, e * k)
				if not finite(got) or rel(got, 0.5) > 0.021 then
					fails[#fails + 1] = string.format("%s at E x %.7g gave %g", name, k, got)
				end
			end
		end
	end
	report(fails)
end)

t.case("the plug a ball pushes out follows the ball's own size", function()
	-- A 22 cm ball through 5 cm of brick pushes out a plug of its own chord, far
	-- lighter than a 1 m ball's.
	local small = fracture.plug_mass("brick", 0.05, 0.22)
	local big = fracture.plug_mass("brick", 0.05, 1)
	t.ok(small < big / 4, "small " .. small .. " big " .. big)
	t.eq(fracture.plug_mass("brick", 0.05), big, "the reference ball is 1 m")
	local chord = 2 * math.sqrt(0.05 * (0.22 - 0.05))
	t.ok(math.abs(small - fracture.MATERIALS.brick.density * math.pi / 4 * chord * chord * 0.05) < 1e-9)
	t.ok(fracture.plug_mass("brick", 0.5, 0.22) > 0)
end)

return t.finish()
