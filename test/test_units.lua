-- Tests for main/units.lua: speeds and accelerations in readable units.
local units = require("main.units")
local t = require("test.harness")

t.case("each speed range picks its unit", function()
	t.eq(units.speed(0.5), "50.0 cm/s")
	t.eq(units.speed(0), "0.00 cm/s")
	t.eq(units.speed(10), "36.0 km/h")
	t.eq(units.speed(-10), "36.0 km/h")
	t.eq(units.speed(1000), "1.00 km/s")
	t.eq(units.speed(units.C), "1.00 c")
	t.eq(units.speed(units.C * 1e10), "1.00e+10 c")
end)

t.case("speeds at each unit's edge switch to the next unit", function()
	t.ok(units.speed(0.9999):find("cm/s"))
	t.ok(units.speed(1):find("km/h"))
	t.ok(units.speed(1000 / 3.6 - 1e-6):find("km/h"))
	t.ok(units.speed(1000 / 3.6):find("km/s"))
	t.ok(units.speed(0.01 * units.C):find(" c$"))
end)

t.case("bad and endless inputs read without errors", function()
	t.eq(units.speed(0 / 0), "?")
	t.eq(units.speed(math.huge), "infinite")
	t.eq(units.speed(nil), "0.00 cm/s")
	t.eq(units.accel(0 / 0), "?")
	t.eq(units.accel(-math.huge), "infinite")
end)

t.case("an acceleration also reads in g", function()
	t.eq(units.accel(units.G), "9.81 m/s2 (1.00 g)")
	t.eq(units.accel(-2 * units.G), "19.6 m/s2 (2.00 g)")
	t.eq(units.accel(9806.65), "9.81 km/s2 (1000 g)")
	t.ok(units.accel(1e300):find("e%+"))
end)

local PREFIXES = { "kJ", "MJ", "GJ", "TJ", "PJ", "EJ", "ZJ", "YJ", "RJ", "QJ" }

t.case("energy reads in joules, then one SI prefix per thousand", function()
	-- Adversarial where: a prefix table off by one step, or a missing prefix, reads the
	-- right number with the wrong unit. Each prefix is hit at its exact lower edge
	-- (1e3, 1e6 ... 1e30) and one step below it, where the previous unit takes over.
	t.eq(units.energy(0), "0.00 J")
	t.eq(units.energy(0.5), "0.50 J")
	t.eq(units.energy(15), "15.0 J")
	t.eq(units.energy(150), "150 J")
	for i, p in ipairs(PREFIXES) do
		local edge = tonumber("1e" .. 3 * i)
		t.eq(units.energy(edge), "1.00 " .. p, "lower edge of " .. p)
		local below = tonumber("999e" .. 3 * (i - 1))
		t.eq(units.energy(below), "999 " .. (i == 1 and "J" or PREFIXES[i - 1]), "just under " .. p)
	end
	t.eq(units.energy(2.5e3), "2.50 kJ")
	t.eq(units.energy(12.5e3), "12.5 kJ")
	t.eq(units.energy(123e3), "123 kJ")
	t.eq(units.energy(2.5e12), "2.50 TJ")
end)

t.case("a value a hair under a prefix edge keeps the smaller unit", function()
	-- Adversarial where: a unit chosen with `<=` or a rounded log10 flips to the next
	-- prefix just before its edge; the check pins the unit, not the rounded digits.
	t.ok(units.energy(1e3 * (1 - 1e-9)):find(" J$"))
	for i = 1, #PREFIXES do
		local edge = tonumber("1e" .. 3 * (i + 1))
		local label = PREFIXES[i]
		t.ok(units.energy(edge * (1 - 1e-9)):find(label .. "$"), "just under " .. edge)
	end
end)

t.case("energy past 1 QJ reads in scientific joules", function()
	-- Adversarial where: the scientific fallback begins one step early or late (1e33 is
	-- its first value), a prefix past Q is invented, or very large exponents (3 digits)
	-- are mangled.
	t.eq(units.energy(1e30), "1.00 QJ")
	t.eq(units.energy(9.99e32), "999 QJ")
	t.eq(units.energy(1e33), "1.00e+33 J")
	t.eq(units.energy(1.234e35), "1.23e+35 J")
	t.eq(units.energy(1e300), "1.00e+300 J")
end)

t.case("energy ignores sign and reads bad inputs without errors", function()
	-- Adversarial where: a negative value falls below every threshold and reads as joules,
	-- or NaN (which fails every comparison) falls through to a prefix or the scientific
	-- branch instead of "?".
	t.eq(units.energy(-1e6), "1.00 MJ")
	t.eq(units.energy(-999), "999 J")
	t.eq(units.energy(-1e33), "1.00e+33 J")
	t.eq(units.energy(0 / 0), "?")
	t.eq(units.energy(math.huge), "infinite")
	t.eq(units.energy(-math.huge), "infinite")
end)

t.case("energy just under a unit edge never reads as 1000 of the smaller unit", function()
	-- Adversarial where: the unit is chosen from the raw value but the digits come from
	-- the rounded mantissa, so a value that rounds up to 1000 prints "1000 J" (or kJ ...
	-- QJ) instead of promoting to the next unit.
	local rows = {
		{ "joules", 999.9999 },
		{ "joules, rounds at .5", 999.5 },
		{ "kilojoules", 999999.9 },
		{ "last prefix before scientific", 9.999e32 },
		{ "one ulp under 1e33", 1e33 * (1 - 1e-16) },
	}
	for _, row in ipairs(rows) do
		local text = units.energy(row[2])
		t.ok(not text:find("^1000 "), row[1] .. " read as " .. text)
	end
end)

t.case("digits are picked from the rounded value at each decimal-band edge", function()
	-- Adversarial where: the decimals are chosen from the raw value, so 99.99 prints
	-- "100.0" and 9.9999 prints "10.00" (four digits where three are meant).
	t.eq(units.energy(99.99), "100 J")
	t.eq(units.energy(9.9999), "10.0 J")
	t.eq(units.energy(99.94), "99.9 J")
	t.eq(units.energy(9.994), "9.99 J")
	t.eq(units.energy(99990), "100 kJ")
	t.eq(units.energy(9999.9), "10.0 kJ")
	t.eq(units.speed(0.099999), "10.0 cm/s")
end)

t.case("speed and acceleration never read 1000 of the smaller unit", function()
	-- Adversarial where: the unit switches on the raw value but the digits are rounded,
	-- so 999.9 km/h prints "1000 km/h" and 999.9 m/s2 prints "1000 m/s2".
	t.eq(units.speed(999.9 / 3.6), "999 km/h")
	t.eq(units.speed(999.5 / 3.6), "999 km/h")
	t.eq(units.speed(1000 / 3.6), "0.28 km/s")
	t.eq(units.accel(999.9), "999 m/s2 (102 g)")
	t.eq(units.accel(999.5), "999 m/s2 (102 g)")
	t.eq(units.accel(1000), "1.00 km/s2 (102 g)")
end)

t.case("energy reads tiny, signed-zero, missing and non-number inputs", function()
	-- Adversarial where: values far below a joule or a negative zero reach the formatter
	-- with a sign or exponent ("-0.00 J", "1.00e-300 J"), a missing value errors, or a
	-- non-number type is silently coerced to a value.
	t.eq(units.energy(1e-300), "0.00 J")
	t.eq(units.energy(5e-324), "0.00 J")
	t.eq(units.energy(-0), "0.00 J")
	t.eq(units.energy(nil), "0.00 J")
	t.eq(units.energy(1.7976931348623157e308), "1.80e+308 J")
	t.ok(not pcall(units.energy, {}), "a table is rejected")
end)

return t.finish()
