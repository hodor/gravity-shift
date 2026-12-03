-- Tests for main/hud.lua: the pure helpers behind the power block, the smash
-- block and the map label.
--
-- API under test (all functions are pure except rate_add, which fills `r`):
--   hud.compact(x)            short text for a number of any size: "282", "1.2K", "42K", "6.1M",
--                             "1.5B", "2.5T", then scientific "1.0e+15". Below 1000 a whole number;
--                             in K, M, B, T a mantissa under 10 shows one decimal, otherwise none.
--                             A value that rounds up to 1000 of its unit moves to the next unit
--                             ("999.6" is "1.0K", 9.996e14 is "1.0e+15"). Keeps a minus sign.
--                             NaN is "?", +inf is "infinite".
--   hud.score_pop(points)     "+" .. compact(points) for a positive number, "" for 0, negative or NaN.
--   hud.chain_label(chain)    "" for a chain under 1 or NaN, else "x" .. count .. " LINES" with the
--                             count comma-grouped below 1e6 and compact from 1e6 up.
--   hud.chain_scale(chain)    label scale: 1 for a chain under 1 or NaN, else 2 + 0.5 * log10(chain)
--                             capped at 4.
--   hud.exit_percent(broken, total)
--                             whole percent 0..100, floored, so 100 only when broken >= total. Total
--                             of 0 or less, NaN or infinite gives 0, broken under 0 or NaN gives 0.
--   hud.exit_label(broken, total)
--                             "EXIT " .. exit_percent .. "%".
--   hud.best_bar(chain, best) fraction, new_best. fraction = chain / best clamped to 0..1; a best of 0
--                             or less reads as 0, so any chain over 0 fills the bar. new_best is
--                             chain > best (equal is not a new best). NaN chain gives 0, false.
--   hud.rate_new(window_s)    a rate tracker over a window of window_s seconds.
--   hud.rate_add(r, now, lines)
--                             records `lines` broken at time `now`; lines of 0 or less or NaN are ignored.
--   hud.rate(r, now)          lines per second: the lines recorded with age now - t under window_s
--                             (an age of exactly window_s is out), divided by window_s. A window of
--                             0 or less or NaN always gives 0.
local hud = require("main.hud")
local t = require("test.harness")

local NAN = 0 / 0
local INF = math.huge

local function near(a, b)
	return type(a) == "number" and math.abs(a - b) <= 1e-9 * math.max(1, math.abs(b))
end

-- Runs fn(row) for every row and fails once, listing every row that failed.
local function each_row(rows, fn)
	local failures = {}
	for _, row in ipairs(rows) do
		local ok, err = pcall(fn, row)
		if not ok then failures[#failures + 1] = row.name .. ": " .. tostring(err) end
	end
	if #failures > 0 then error(table.concat(failures, "\n     "), 2) end
end

t.case("compact reads numbers short at every unit edge", function()
	-- Adversarial where: a value that rounds up to 1000 of its unit prints "1000K" instead of
	-- moving to "1.0M", the mantissa rounding to 10 keeps a decimal ("10.0K"), a unit edge is
	-- off by one, or the scientific fallback starts a unit late.
	each_row({
		{ name = "zero", x = 0, want = "0" },
		{ name = "one", x = 1, want = "1" },
		{ name = "plain", x = 282, want = "282" },
		{ name = "just under K", x = 999.4, want = "999" },
		{ name = "rounds up to K", x = 999.6, want = "1.0K" },
		{ name = "exactly K", x = 1000, want = "1.0K" },
		{ name = "one decimal", x = 1200, want = "1.2K" },
		{ name = "one decimal, high", x = 9800, want = "9.8K" },
		{ name = "mantissa rounds to 10", x = 9960, want = "10K" },
		{ name = "two digits", x = 42000, want = "42K" },
		{ name = "three digits", x = 282000, want = "282K" },
		{ name = "just under M", x = 999400, want = "999K" },
		{ name = "rounds up to M", x = 999600, want = "1.0M" },
		{ name = "score pop size", x = 6.1e6, want = "6.1M" },
		{ name = "billions", x = 1.5e9, want = "1.5B" },
		{ name = "trillions", x = 2.5e12, want = "2.5T" },
		{ name = "just under scientific", x = 999.4e12, want = "999T" },
		{ name = "rounds up to scientific", x = 9.996e14, want = "1.0e+15" },
		{ name = "exactly scientific", x = 1e15, want = "1.0e+15" },
		{ name = "scientific", x = 1.234e35, want = "1.2e+35" },
		{ name = "largest finite magnitude seen", x = 1e300, want = "1.0e+300" },
		{ name = "fraction below one", x = 0.4, want = "0" },
		{ name = "negative", x = -1200, want = "-1.2K" },
		{ name = "negative rounds up", x = -999.6, want = "-1.0K" },
		{ name = "NaN", x = NAN, want = "?" },
		{ name = "infinity", x = INF, want = "infinite" },
	}, function(row) t.eq(hud.compact(row.x), row.want) end)
end)

t.case("score pop is a plus sign and the compact points, empty when nothing was scored", function()
	-- Adversarial where: a zero or negative or NaN chain score pops "+0" / "+-5" / "+?", or a
	-- score that crosses a unit edge pops "+1000".
	each_row({
		{ name = "big", x = 6.1e6, want = "+6.1M" },
		{ name = "one", x = 1, want = "+1" },
		{ name = "small", x = 15, want = "+15" },
		{ name = "rounds up to K", x = 999.6, want = "+1.0K" },
		{ name = "thousands", x = 1500, want = "+1.5K" },
		{ name = "scientific", x = 1e20, want = "+1.0e+20" },
		{ name = "zero", x = 0, want = "" },
		{ name = "negative", x = -5, want = "" },
		{ name = "NaN", x = NAN, want = "" },
	}, function(row) t.eq(hud.score_pop(row.x), row.want) end)
	t.eq(type(hud.score_pop(INF)), "string", "infinite points still give text")
end)

t.case("chain label reads xN LINES, grouped, compact when huge, empty with no chain", function()
	-- Adversarial where: no chain shows "x0 LINES", thousands lose their comma grouping, the
	-- grouping runs on past a million, or an infinite chain raises.
	each_row({
		{ name = "no chain", x = 0, want = "" },
		{ name = "negative", x = -3, want = "" },
		{ name = "NaN", x = NAN, want = "" },
		{ name = "one", x = 1, want = "x1 LINES" },
		{ name = "two digits", x = 12, want = "x12 LINES" },
		{ name = "three digits", x = 999, want = "x999 LINES" },
		{ name = "first comma", x = 1000, want = "x1,000 LINES" },
		{ name = "grouped", x = 3481, want = "x3,481 LINES" },
		{ name = "just under a million", x = 999999, want = "x999,999 LINES" },
		{ name = "a million", x = 1e6, want = "x1.0M LINES" },
		{ name = "huge", x = 1e30, want = "x1.0e+30 LINES" },
	}, function(row) t.eq(hud.chain_label(row.x), row.want) end)
	t.eq(type(hud.chain_label(INF)), "string", "infinite chain still gives text")
end)

t.case("chain scale follows 2 + 0.5 * log10(chain), capped at 4, 1 with no chain", function()
	-- Adversarial where: the scale never reaches the cap or passes it, the cap lands a decade
	-- early or late, a chain under 1 gets a big size, or NaN poisons the label scale.
	each_row({
		{ name = "no chain", x = 0, want = 1 },
		{ name = "negative", x = -5, want = 1 },
		{ name = "NaN", x = NAN, want = 1 },
		{ name = "under one", x = 0.5, want = 1 },
		{ name = "one", x = 1, want = 2 },
		{ name = "ten", x = 10, want = 2.5 },
		{ name = "hundred", x = 100, want = 3 },
		{ name = "thousand", x = 1000, want = 3.5 },
		{ name = "cap reached", x = 1e4, want = 4 },
		{ name = "past the cap", x = 1e5, want = 4 },
		{ name = "huge", x = 1e300, want = 4 },
		{ name = "infinite", x = INF, want = 4 },
	}, function(row) t.ok(near(hud.chain_scale(row.x), row.want), "got " .. tostring(hud.chain_scale(row.x))) end)
	t.ok(hud.chain_scale(9999) < 4, "just under 1e4 is under the cap")
end)

t.case("chain scale never shrinks as the chain grows and stays within 1..4", function()
	-- Adversarial where: the label shrinks mid-smash (a log of the wrong base or a cap applied
	-- as a wrap), or a size outside 1..4 leaves the screen. Property: invariant-preservation
	-- (monotonic, bounded) over a geometric sweep.
	local prev = hud.chain_scale(0)
	local n = 0.25
	while n < 1e12 do
		local s = hud.chain_scale(n)
		t.ok(s >= prev, "shrank at chain " .. n .. ": " .. prev .. " -> " .. s)
		t.ok(s >= 1 and s <= 4, "out of range at chain " .. n .. ": " .. s)
		prev = s
		n = n * 1.37
	end
	t.ok(hud.chain_scale(1000) > hud.chain_scale(10), "grows between a decade and a hundredth of it")
end)

t.case("exit percent is 0 at the start, 100 only when cleared, floored and clamped", function()
	-- Adversarial where: rounding shows 100% one line before the exit, a tunnel of 0 lines
	-- divides by zero into NaN or inf, or broken past total reads over 100.
	each_row({
		{ name = "start", b = 0, n = 10, want = 0 },
		{ name = "half", b = 5, n = 10, want = 50 },
		{ name = "clear", b = 10, n = 10, want = 100 },
		{ name = "floors one third", b = 1, n = 3, want = 33 },
		{ name = "floors two thirds", b = 2, n = 3, want = 66 },
		{ name = "one line short of clear", b = 999, n = 1000, want = 99 },
		{ name = "first line of many", b = 1, n = 1000, want = 0 },
		{ name = "past total", b = 11, n = 10, want = 100 },
		{ name = "negative broken", b = -1, n = 10, want = 0 },
		{ name = "no lines", b = 0, n = 0, want = 0 },
		{ name = "broken with no lines", b = 5, n = 0, want = 0 },
		{ name = "negative total", b = 5, n = -4, want = 0 },
		{ name = "NaN broken", b = NAN, n = 10, want = 0 },
		{ name = "NaN total", b = 3, n = NAN, want = 0 },
		{ name = "infinite broken", b = INF, n = 10, want = 100 },
		{ name = "infinite total", b = 10, n = INF, want = 0 },
		{ name = "huge total", b = 7, n = 1e300, want = 0 },
	}, function(row) t.eq(hud.exit_percent(row.b, row.n), row.want) end)
end)

t.case("exit percent rises step by step from 0 to 100 over an odd-sized tunnel", function()
	-- Adversarial where: the percent steps backwards or skips past 100 early over a total that
	-- does not divide 100. Property: invariant-preservation (non-decreasing, ends 0 and 100).
	local total = 137
	local prev = hud.exit_percent(0, total)
	t.eq(prev, 0)
	for broken = 1, total do
		local p = hud.exit_percent(broken, total)
		t.ok(p >= prev, "fell at " .. broken)
		t.ok(p <= 100, "over 100 at " .. broken)
		if broken < total then t.ok(p < 100, "100 before the clear at " .. broken) end
		prev = p
	end
	t.eq(prev, 100)
end)

t.case("exit label reads EXIT nn% from the lines broken", function()
	-- Adversarial where: the label drifts from the percent (a space before %, a decimal, or the
	-- old lines fraction creeping back).
	t.eq(hud.exit_label(23, 100), "EXIT 23%")
	t.eq(hud.exit_label(0, 10), "EXIT 0%")
	t.eq(hud.exit_label(10, 10), "EXIT 100%")
	t.eq(hud.exit_label(1, 3), "EXIT 33%")
	t.eq(hud.exit_label(0, 0), "EXIT 0%")
end)

t.case("best bar fills to 1 at the best and flags NEW BEST only above it", function()
	-- Adversarial where: a chain equal to the best flags NEW BEST (off by one on > vs >=), the
	-- fraction passes 1 above the best, a first run with best 0 divides by zero, or NaN and
	-- infinite inputs leak NaN out of the bar.
	each_row({
		{ name = "no chain", c = 0, b = 10, frac = 0, new = false },
		{ name = "below", c = 5, b = 10, frac = 0.5, new = false },
		{ name = "one short", c = 9, b = 10, frac = 0.9, new = false },
		{ name = "equal is not new", c = 10, b = 10, frac = 1, new = false },
		{ name = "one over", c = 11, b = 10, frac = 1, new = true },
		{ name = "far over", c = 500, b = 10, frac = 1, new = true },
		{ name = "first chain of the run", c = 1, b = 0, frac = 1, new = true },
		{ name = "nothing yet", c = 0, b = 0, frac = 0, new = false },
		{ name = "negative best", c = 5, b = -2, frac = 1, new = true },
		{ name = "negative chain", c = -3, b = 10, frac = 0, new = false },
		{ name = "NaN chain", c = NAN, b = 10, frac = 0, new = false },
		{ name = "infinite chain", c = INF, b = 10, frac = 1, new = true },
		{ name = "huge equal", c = 1e300, b = 1e300, frac = 1, new = false },
	}, function(row)
		local frac, new = hud.best_bar(row.c, row.b)
		t.ok(near(frac, row.frac), "fraction " .. tostring(frac))
		t.eq(new, row.new, "new best")
	end)
	local frac = hud.best_bar(1, 1e300)
	t.ok(frac >= 0 and frac < 1e-290, "tiny chain against a huge best stays a tiny fraction: " .. tostring(frac))
end)

t.case("best bar fraction rises with the chain and never leaves 0..1", function()
	-- Adversarial where: the bar jumps backwards or overshoots as the chain passes the best.
	-- Property: invariant-preservation (monotonic, bounded) with new_best true exactly past best.
	local best = 37
	local prev = 0
	for chain = 0, 80 do
		local frac, new = hud.best_bar(chain, best)
		t.ok(frac >= prev and frac >= 0 and frac <= 1, "bad fraction at " .. chain .. ": " .. tostring(frac))
		t.eq(new, chain > best, "new best flag at chain " .. chain)
		prev = frac
	end
end)

t.case("rate counts lines in the window as lines per second, an age of the window is out", function()
	-- Adversarial where: the window edge is inclusive (a break exactly window_s old still
	-- counts), the divisor is the elapsed time instead of the window, or lines recorded at one
	-- instant overwrite instead of adding.
	local r = hud.rate_new(0.5)
	t.eq(hud.rate(r, 0), 0, "empty tracker")
	hud.rate_add(r, 1.0, 10)
	t.eq(hud.rate(r, 1.0), 20, "10 lines in a 0.5 s window is 20/s")
	t.eq(hud.rate(r, 1.25), 20, "still inside the window")
	t.eq(hud.rate(r, 1.5), 0, "age of exactly the window is out")
	hud.rate_add(r, 1.25, 5)
	hud.rate_add(r, 1.25, 3)
	t.eq(hud.rate(r, 1.25), 36, "10 + 5 + 3 lines over 0.5 s")
	t.eq(hud.rate(r, 1.5), 16, "the first batch aged out, the 8 at one instant stay")
	t.eq(hud.rate(r, 1.75), 0, "everything aged out")

	local wide = hud.rate_new(2)
	hud.rate_add(wide, 10, 4)
	hud.rate_add(wide, 11, 2)
	t.eq(hud.rate(wide, 11), 3, "a 2 s window divides by 2")
	t.eq(hud.rate(wide, 12), 1, "the first batch is exactly 2 s old")
	t.eq(hud.rate(wide, 13), 0, "both aged out")
end)

t.case("rate counts only new breaks after the window empties", function()
	-- Adversarial where: the tracker keeps stale breaks after a long gap, so a new chain
	-- starts with a rate inherited from the last one, or it refuses to restart once empty.
	local r = hud.rate_new(0.5)
	hud.rate_add(r, 0, 100)
	t.eq(hud.rate(r, 10), 0, "long after the break")
	hud.rate_add(r, 10, 3)
	t.eq(hud.rate(r, 10), 6, "only the new 3 lines")
	t.eq(hud.rate(r, 10.25), 6, "new breaks stay for the window")
	t.eq(hud.rate(r, 11), 0, "and age out too")
end)

t.case("rate ignores empty or malformed breaks and a degenerate window gives 0", function()
	-- Adversarial where: a zero, negative or NaN line count corrupts the sum (a negative
	-- cancels real breaks, NaN poisons every later reading), or a window of 0 divides by zero
	-- into inf or NaN.
	local r = hud.rate_new(0.5)
	hud.rate_add(r, 1, 4)
	hud.rate_add(r, 1, 0)
	hud.rate_add(r, 1, -4)
	hud.rate_add(r, 1, NAN)
	t.eq(hud.rate(r, 1), 8, "only the 4 real lines count")
	t.eq(hud.rate(r, NAN), 0, "a NaN clock reads 0")

	for _, window in ipairs({ 0, -1, NAN }) do
		local d = hud.rate_new(window)
		hud.rate_add(d, 1, 10)
		local v = hud.rate(d, 1)
		t.eq(v, 0, "window " .. tostring(window))
	end
end)
t.case("wrap breaks text at spaces into lines no wider than asked", function()
	local lines = hud.wrap("HIT ENERGY: same as a home-run baseball hit out of the park", 20)
	t.ok(#lines >= 3)
	for _, l in ipairs(lines) do t.ok(#l <= 20, "too long: " .. l) end
	t.eq(table.concat(lines, " "), "HIT ENERGY: same as a home-run baseball hit out of the park")
	t.eq(#hud.wrap("short", 20), 1)
	t.eq(#hud.wrap("", 20), 0)
	t.eq(#hud.wrap(nil, 20), 0)
	local cut = hud.wrap("abcdefghijklmnopqrstuvwxyz", 10)
	t.eq(cut[1], "abcdefghij")
	t.eq(#cut, 3)
	for _, l in ipairs(hud.wrap("a  b   c", 0)) do t.ok(#l >= 1) end
end)

t.case("the slow-mo button covers the slow-mo bar and its label, and nothing far from them", function()
	local gx, gy = 52, 215
	local function inside(x, y) return hud.slow_button_has(gx, gy, x, y) end
	t.ok(inside(gx - 22, gy - 43), "bar start")
	t.ok(inside(gx + 90, gy - 43), "bar end")
	t.ok(inside(gx, gy + 44), "label")
	t.ok(inside(gx, gy), "arrow between them")
	t.ok(not inside(gx + 400, gy), "far right")
	t.ok(not inside(gx, gy + 200), "far above")
	t.ok(not inside(gx, gy - 200), "far below")
end)

return t.finish()
