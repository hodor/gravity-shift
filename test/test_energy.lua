-- Tests for main/energy.lua and main/energy_refs.lua: the ball's energy and
-- the real or imagined thing it is compared to.
local energy = require("main.energy")
local t = require("test.harness")

local refs = energy.REFERENCES

t.case("there are at least 500 references, rising, each named once", function()
	t.ok(#refs >= 500, "only " .. #refs)
	local names, prev = {}, 0
	for i, r in ipairs(refs) do
		t.ok(r[1] > prev, "not rising at " .. i .. ": " .. r[2])
		t.ok(not names[r[2]], "named twice: " .. r[2])
		t.ok(r[3] == "real" or r[3] == "myth" or r[3] == "fiction", "kind of " .. r[2])
		names[r[2]] = true
		prev = r[1]
	end
end)

t.case("references reach from tiny to absurd energies, densely", function()
	t.ok(refs[1][1] <= 1e-6)
	t.ok(refs[#refs][1] >= 1e300)
	-- No gap wider than a factor of 10 below 1e80, nor 100 above it.
	for i = 2, #refs do
		local limit = refs[i][1] <= 1e80 and 10 or 100
		t.ok(refs[i][1] / refs[i - 1][1] <= limit, "gap before " .. refs[i][2])
	end
end)

t.case("texts are short, never a multiple, and use no long dashes", function()
	for _, r in ipairs(refs) do
		t.ok(#r[2] <= 40, "long: " .. r[2])
		t.ok(not r[2]:match("%d+x "), "multiple: " .. r[2])
		t.ok(not r[2]:find("\226\128\147") and not r[2]:find("\226\128\148"), "dash: " .. r[2])
	end
end)

t.case("a 1 m rubber ball has the mass of a sphere of rubber", function()
	t.ok(math.abs(energy.mass(1100, 0.5) - 576) < 1)
	t.ok(math.abs(energy.joules(1100, 0.5, 10) - 0.5 * energy.mass(1100, 0.5) * 100) < 1e-6)
end)

t.case("energy goes with the square of speed and ignores direction", function()
	t.eq(energy.joules(1000, 1, -20), energy.joules(1000, 1, 20))
	t.ok(math.abs(energy.joules(1000, 1, 20) / energy.joules(1000, 1, 10) - 4) < 1e-12)
end)

t.case("each reference is its own nearest, and between two the log-closer wins", function()
	for i, r in ipairs(refs) do t.eq((energy.nearest(r[1])), i) end
	for i = 2, #refs do
		local a, b = refs[i - 1][1], refs[i][1]
		t.eq((energy.nearest(a * (b / a) ^ 0.4)), i - 1)
		t.eq((energy.nearest(a * (b / a) ^ 0.6)), i)
	end
end)

t.case("past either end the end entry is shown; nothing for no energy", function()
	t.eq((energy.nearest(1e-30)), 1)
	t.eq((energy.nearest(math.huge)), #refs)
	t.eq(energy.describe(0), "")
	t.eq(energy.describe(-5), "")
	t.eq(energy.describe(0 / 0), "")
	t.eq(energy.joules(1000, 1, 0 / 0), 0)
	t.eq(energy.describe(refs[10][1]), "HIT ENERGY: same as " .. refs[10][2])
end)

t.case("the energy comparison waits for a first hit or break", function()
	t.eq(energy.has_hit(0, 0), false, "fresh start at rest")
	t.eq(energy.has_hit(nil, nil), false, "missing counts")
	t.eq(energy.has_hit(1, 0), true, "thrown back by a wall")
	t.eq(energy.has_hit(0, 1), true, "broke a line")
	t.eq(energy.has_hit(3, 40), true)
end)

t.case("the comparison names an energy and never reads as a speed", function()
	local text = energy.describe(1.45e5)
	t.ok(text:find("ENERGY", 1, true), text)
	t.ok(not text:find("as much as", 1, true), text)
end)

return t.finish()
