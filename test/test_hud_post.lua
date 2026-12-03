-- Post-build tests for main/hud.lua: edges the implementation introduced (unit
-- rollover through the mantissa rounding, the comma grouping handoff to the
-- compact form, the tracker's pruning on add).
local hud = require("main.hud")
local t = require("test.harness")

local NAN = 0 / 0

-- Runs fn(row) for every row and fails once, listing every row that failed.
local function each_row(rows, fn)
	local failures = {}
	for _, row in ipairs(rows) do
		local ok, err = pcall(fn, row)
		if not ok then failures[#failures + 1] = row.name .. ": " .. tostring(err) end
	end
	if #failures > 0 then error(table.concat(failures, "\n     "), 2) end
end

t.case("compact rolls over at the rounding edge of every unit and keeps signs honest", function()
	-- Adversarial where: the mantissa rounding to 10 keeps its decimal in M, B or T ("10.0M"),
	-- a value one step under the rollover rounds up with it, a negative that rounds to zero
	-- prints "-0", or a value just under 1e15 prints a three-digit mantissa instead of scientific.
	each_row({
		{ name = "K edge", x = 9950, want = "10K" },
		{ name = "K just under edge", x = 9949, want = "9.9K" },
		{ name = "K hundred", x = 99999, want = "100K" },
		{ name = "K to M", x = 999500, want = "1.0M" },
		{ name = "K last", x = 999499, want = "999K" },
		{ name = "M ten", x = 9.96e6, want = "10M" },
		{ name = "M just under ten", x = 9.94e6, want = "9.9M" },
		{ name = "M to B", x = 999500000, want = "1.0B" },
		{ name = "B ten", x = 9.96e9, want = "10B" },
		{ name = "B to T", x = 999500000000, want = "1.0T" },
		{ name = "T ten", x = 9.96e12, want = "10T" },
		{ name = "fraction under 1e15", x = 999999999999999.9, want = "1.0e+15" },
		{ name = "negative zero", x = -0, want = "0" },
		{ name = "negative that rounds to zero", x = -0.4, want = "0" },
		{ name = "negative half", x = -0.5, want = "0" },
		{ name = "negative rollover", x = -9950, want = "-10K" },
		{ name = "negative scientific", x = -1.234e35, want = "-1.2e+35" },
	}, function(row) t.eq(hud.compact(row.x), row.want) end)
end)

t.case("compact never prints a four-digit unit and mirrors its sign over a wide sweep", function()
	-- Adversarial where: some value between unit edges prints "1000K"-style text, or negating
	-- the input changes more than the sign. Property: metamorphic, compact(-x) is "-" ..
	-- compact(x) except when the text is "0".
	local x = 0.3
	while x < 1e18 do
		local text = hud.compact(x)
		t.ok(not text:find("1000", 1, true), "four digits at " .. string.format("%.17g", x) .. ": " .. text)
		local want = text == "0" and "0" or "-" .. text
		t.eq(hud.compact(-x), want, "mirror at " .. string.format("%.17g", x))
		x = x * 1.0137
	end
end)

t.case("chain label hands over from comma grouping to compact exactly at 999999.5", function()
	-- Adversarial where: a chain that rounds to 1,000,000 prints "x1,000,000" instead of
	-- "x1.0M", a fractional chain truncates instead of rounding, or the group split leaves a
	-- leading comma or an uneven group.
	each_row({
		{ name = "fraction rounds up", x = 1.5, want = "x2 LINES" },
		{ name = "fraction rounds down", x = 2.4, want = "x2 LINES" },
		{ name = "rounds into thousands", x = 999.5, want = "x1,000 LINES" },
		{ name = "ten thousand", x = 10000, want = "x10,000 LINES" },
		{ name = "hundred thousand", x = 100000, want = "x100,000 LINES" },
		{ name = "just under the handoff", x = 999999.4, want = "x999,999 LINES" },
		{ name = "at the handoff", x = 999999.5, want = "x1.0M LINES" },
		{ name = "a million", x = 1e6, want = "x1.0M LINES" },
		{ name = "ten million", x = 1.0e7, want = "x10M LINES" },
	}, function(row) t.eq(hud.chain_label(row.x), row.want) end)
end)

t.case("chain label under a million is the integer with a comma every three digits", function()
	-- Adversarial where: a digit-count that is a multiple of three grows a leading comma, or
	-- a group loses a digit. Property: differential against a reference grouping of the
	-- integer written with string.format.
	local function reference(n)
		local s = string.format("%d", n)
		local parts = {}
		while #s > 3 do
			table.insert(parts, 1, s:sub(-3))
			s = s:sub(1, -4)
		end
		table.insert(parts, 1, s)
		return "x" .. table.concat(parts, ",") .. " LINES"
	end
	local n = 1
	while n < 1000000 do
		t.eq(hud.chain_label(n), reference(n), "chain " .. n)
		n = n + (n < 5000 and 1 or 997)
	end
	for _, edge in ipairs({ 99, 100, 999, 1000, 9999, 10000, 99999, 100000, 999999 }) do
		t.eq(hud.chain_label(edge), reference(edge), "edge " .. edge)
	end
end)

t.case("chain scale is continuous across the chain range and reaches its cap on the decade", function()
	-- Adversarial where: the label size jumps between neighbouring chain lengths (a cap or
	-- a log applied in steps), or the cap is reached a line early or late. Property:
	-- invariant-preservation, no step between n and n + 1 above 0.5 * log10(2).
	local limit = 0.5 * math.log10(2) + 1e-12
	for n = 1, 20000 do
		local a, b = hud.chain_scale(n), hud.chain_scale(n + 1)
		t.ok(b - a <= limit, "jump at " .. n .. ": " .. a .. " -> " .. b)
		t.ok(b >= a, "shrank at " .. n)
		t.ok(a >= 2 and a <= 4, "out of 2..4 at " .. n)
	end
	t.ok(hud.chain_scale(9999) < 4, "one under the decade is under the cap")
	t.eq(hud.chain_scale(10000), 4, "the decade reaches the cap")
	t.eq(hud.chain_scale(10001), 4, "one over stays on the cap")
	t.eq(hud.chain_scale(NAN), 1, "NaN falls back to 1")
end)

t.case("rate tracker stays small over a long run and still reads the steady rate", function()
	-- Adversarial where: breaks older than the window are never forgotten, so the tracker
	-- grows with the length of the run and every reading walks the whole history; or pruning
	-- drops a break still inside the window. Clock steps are powers of two so ages are exact.
	local r = hud.rate_new(1)
	for i = 1, 100000 do hud.rate_add(r, i * 0.25, 1) end
	t.ok(#r.at <= 5, "times kept: " .. #r.at)
	t.eq(#r.lines, #r.at, "times and counts stay paired")
	t.eq(hud.rate(r, 100000 * 0.25), 4, "four breaks in the last second")
end)

t.case("rate add prunes a whole burst at the window edge and the reading agrees", function()
	-- Adversarial where: the prune cutoff differs from the reading cutoff by one comparison
	-- (>= versus >), so a break exactly one window old is kept in memory but not read, or read
	-- but forgotten; or a burst at one instant leaves a remnant.
	local r = hud.rate_new(1)
	for _ = 1, 1000 do hud.rate_add(r, 0, 1) end
	t.eq(#r.at, 1000, "a burst at one instant is all kept")
	t.eq(hud.rate(r, 0.5), 1000, "and all read")
	hud.rate_add(r, 1, 7)
	t.eq(#r.at, 1, "an add one window later forgets the whole burst")
	t.eq(hud.rate(r, 1), 7, "only the new 7 lines read")
	hud.rate_add(r, 1.5, 3)
	t.eq(#r.at, 2, "the 7 is 0.5 s old and stays")
	t.eq(hud.rate(r, 1.5), 10, "7 + 3 over a 1 s window")
end)

return t.finish()
