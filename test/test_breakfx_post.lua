-- Tests for main/breakfx.lua behaviors the material-and-threshold contract does not name:
-- hostile ranks and paper counts, play with degenerate geometry or an unknown name, the shape
-- of the fantasy look table against the fracture table, and the tier colours reaching particles.
local breakfx = require("main.breakfx")
local fracture = require("main.fracture")
local fx = require("main.fx")
local t = require("test.harness")

local NAN, INF = 0 / 0, math.huge
local MAT = fracture.MATERIALS

local function seeded()
	local x = 7
	return function()
		x = (x * 1103515245 + 12345) % 2147483648
		return x / 2147483648
	end
end

local function finite(x)
	return type(x) == "number" and x == x and x > -INF and x < INF
end

local function sorted_names(pred)
	local names = {}
	for name, m in pairs(MAT) do
		if not pred or pred(m) then names[#names + 1] = name end
	end
	table.sort(names)
	return names
end

local function repeated(r, n)
	local list = {}
	for i = 1, n do list[i] = r end
	return list
end

-- Raises one error naming every failing row of a table-driven case.
local function report(fails)
	if #fails > 0 then error(#fails .. " rows failed:\n     " .. table.concat(fails, "\n     "), 2) end
end

-- The response contract: every field finite, shake 0..1, hitstop and focus never negative,
-- a focus either off or inside its seconds, whole fireworks 0..6, and a focus never alongside
-- a hitstop. Returns what breaks it, or nil.
local function contract_breaks(i)
	for _, key in ipairs({ "shake", "hitstop", "focus", "fireworks" }) do
		if not finite(i[key]) then return key .. " is " .. tostring(i[key]) end
	end
	if i.shake < 0 or i.shake > 1 then return "shake " .. i.shake end
	if i.hitstop < 0 then return "hitstop " .. i.hitstop end
	if i.focus ~= 0 and (i.focus < breakfx.FOCUS_MIN or i.focus > breakfx.FOCUS_MAX) then
		return "focus " .. i.focus
	end
	if i.fireworks < 0 or i.fireworks > 6 or i.fireworks ~= math.floor(i.fireworks) then
		return "fireworks " .. i.fireworks
	end
	if i.focus > 0 and i.hitstop > 0 then return "focus and hitstop together" end
end

t.case("impact keeps its response inside the contract for ranks outside the table", function()
	-- Adversarial where: a rank of 0, a negative rank, one far above the top tier (24), infinity or
	-- NaN (alone, or beside a real rank) pushes shake, focus or fireworks out of range or into NaN,
	-- which would poison the camera trauma and the focus timer.
	local top = MAT.alchemical.rank
	local rows = {
		{ "rank 0", { 0 } }, { "rank -3", { -3 } }, { "rank 25", { 25 } }, { "rank 1000", { 1000 } },
		{ "rank 1e300", { 1e300 } }, { "rank inf", { INF } }, { "rank -inf", { -INF } },
		{ "rank NaN alone", { NAN } }, { "NaN first, steel after", { NAN, MAT.steel.rank } },
		{ "steel first, NaN after", { MAT.steel.rank, NAN } },
		{ "top rank among zeros", { 0, 0, top, 0 } },
	}
	local fails = {}
	for _, row in ipairs(rows) do
		local broke = contract_breaks(breakfx.impact(row[2], 0))
		if broke then fails[#fails + 1] = row[1] .. ": " .. broke end
	end
	report(fails)
end)

t.case("impact does not let rank 0 or NaN read as no wall", function()
	-- Adversarial where: strongest starts at 0, so a single wall of rank 0 (or NaN) can read as "no
	-- wall" and answer like paper alone: no shake and no stop for a wall that did break.
	for _, r in ipairs({ 0, NAN }) do
		local i = breakfx.impact({ r }, 0)
		t.ok(i.shake > 0, "shake for rank " .. tostring(r))
		t.ok(i.hitstop > 0, "hitstop for rank " .. tostring(r))
		t.eq(i.focus, 0)
	end
end)

t.case("impact answers paper counts of any size or kind with a light shake and nothing else", function()
	-- Adversarial where: a nil, zero, negative, NaN, infinite or astronomically large paper count
	-- yields a NaN or negative shake, or a shake past paper's 0.06 ceiling.
	local counts = { "nil", 0, -1, -1e9, NAN, 1, 1e300, INF }
	local fails = {}
	for k = 1, #counts do
		local count = counts[k]
		if count == "nil" then count = nil end
		local i = breakfx.impact({}, count)
		local label = "paper " .. tostring(count)
		local broke = contract_breaks(i)
		if broke then fails[#fails + 1] = label .. ": " .. broke end
		if i.shake > 0.06 then fails[#fails + 1] = label .. ": shake " .. i.shake end
		if i.hitstop ~= 0 or i.focus ~= 0 or i.fireworks ~= 0 then fails[#fails + 1] = label .. ": more than a shake" end
	end
	report(fails)
	t.eq(breakfx.impact({}, 1).shake, 0.015, "one paper line")
	t.ok(breakfx.impact({}, 2).shake > breakfx.impact({}, 1).shake, "shake grows with the count")
	t.ok(breakfx.impact({}, 1e6).shake >= breakfx.impact({}, 64).shake, "shake never falls as the count grows")
end)

t.case("impact ignores paper once a wall broke and holds every cap for a block of any size", function()
	-- Adversarial where: the paper count leaks into a wall's response (metamorphic: the same walls
	-- with 1e9 paper must answer identically), or a block of 100000 top walls overruns a cap.
	local top = MAT.alchemical.rank
	local walls = { MAT.steel.rank, MAT.card.rank }
	local plain, with_paper = breakfx.impact(walls, 0), breakfx.impact(walls, 1e9)
	for _, key in ipairs({ "shake", "hitstop", "focus", "fireworks" }) do
		t.eq(with_paper[key], plain[key], key .. " changed with paper")
	end
	for _, n in ipairs({ 1, 16, 5000, 100000 }) do
		local i = breakfx.impact(repeated(top, n), 0)
		t.eq(contract_breaks(i), nil, n .. " top walls")
		t.eq(i.shake, 1, n .. " top walls shake")
		t.ok(i.fireworks > 0 and (n == 1 or i.fireworks == 6), n .. " top walls fireworks " .. i.fireworks)
		t.ok(i.focus > 0 and i.focus <= breakfx.FOCUS_MAX and (n < 16 or i.focus == breakfx.FOCUS_MAX), n .. " top walls focus " .. i.focus)
	end
	t.eq(contract_breaks(breakfx.impact(repeated(MAT.card.rank, 100000), 0)), nil, "100000 card walls")
end)

t.case("impact grows with the strongest rank and the block size and never shrinks", function()
	-- Adversarial where: the response is not monotone (invariant-preservation): a stronger wall or
	-- one more wall that shakes less, holds the focus shorter or launches fewer rockets than before.
	local last = { shake = -1, focus = -1, fireworks = -1 }
	for r = 1, MAT.alchemical.rank + 3 do
		local i = breakfx.impact({ r }, 0)
		t.ok(i.shake >= last.shake, "shake falls at rank " .. r)
		t.ok(i.focus >= last.focus, "focus falls at rank " .. r)
		t.ok(i.fireworks >= last.fireworks, "fireworks fall at rank " .. r)
		last = i
	end
	last = { shake = -1, focus = -1, fireworks = -1 }
	for n = 1, 30 do
		local i = breakfx.impact(repeated(MAT.card.rank, n), 0)
		t.ok(i.shake >= last.shake, "shake falls at " .. n .. " walls")
		t.ok(i.focus >= last.focus, "focus falls at " .. n .. " walls")
		t.ok(i.fireworks >= last.fireworks, "fireworks fall at " .. n .. " walls")
		last = i
	end
end)

t.case("play breaks any wall shape without raising, with finite particles within the cap", function()
	-- Adversarial where: a degenerate wall (zero or negative width, a narrow wall that empties the
	-- inner brick shatter, zero or enormous rows, nil rise, a floor above the wall) or a name no
	-- branch knows raises mid-frame or spawns a NaN particle that breaks drawing.
	local shapes = {
		{ "normal", 420, 540, 300, 8, 0, 40 },
		{ "zero width", 300, 300, 300, 8, 0, 40 },
		{ "reversed", 540, 420, 300, 8, 0, 40 },
		{ "narrow, 19 px", 400, 419, 300, 4, 0, 40 },
		{ "zero rows", 420, 540, 300, 0, 0, 40 },
		{ "huge rows", 420, 540, 300, 1e9, 0, 40 },
		{ "nil rows, rise and floor", 420, 540, 300, nil, nil, nil },
		{ "huge rise", 420, 540, 300, 8, 1e12, 40 },
		{ "floor above wall", 420, 540, 300, 8, 0, 5000 },
	}
	local fails_unknown
	local names = sorted_names()
	-- A name with no break is an error that names the material.
	for _, unknown in ipairs({ "unobtainium", "" }) do
		local ok, err = pcall(breakfx.play, fx.new(seeded()), unknown, 420, 540, 300, 8, 0, 40)
		if ok or not tostring(err):find("no break for material", 1, true) then
			fails_unknown = (fails_unknown or 0) + 1
		end
	end
	t.eq(fails_unknown or 0, 0, "unknown names must raise naming the material")
	for _, extra in ipairs({ "core", "spring", "iron_ore", "tungsten_ore" }) do
		names[#names + 1] = extra
	end
	local fails = {}
	for _, name in ipairs(names) do
		for _, s in ipairs(shapes) do
			local f = fx.new(seeded())
			local ok, err = pcall(breakfx.play, f, name, s[2], s[3], s[4], s[5], s[6], s[7])
			local label = string.format("%q on %s", name, s[1])
			if not ok then
				fails[#fails + 1] = label .. " raised: " .. tostring(err)
			else
				if #f.list > fx.MAX then fails[#fails + 1] = label .. " holds " .. #f.list .. " particles" end
				for _, p in ipairs(f.list) do
					for _, key in ipairs({ "x", "y", "vx", "vy" }) do
						if p[key] ~= nil and not finite(p[key]) then
							fails[#fails + 1] = label .. " particle " .. key .. " = " .. tostring(p[key])
							break
						end
					end
				end
			end
		end
	end
	report(fails)
end)

t.case("the fantasy look table names exactly the fracture fantasy tiers, each following a real plain break", function()
	-- Adversarial where: a fantasy tier added to fracture without a look (it falls back to a bare
	-- plain name and loses its colours), a look for a tier that no longer exists, or a look whose
	-- `as` is another fantasy tier or an unknown name (one hop only, so it spawns nothing).
	local fails = {}
	for _, name in ipairs(sorted_names(function(m) return m.fantasy end)) do
		if not breakfx.FANTASY[name] then fails[#fails + 1] = name .. " has no look" end
	end
	for name, look in pairs(breakfx.FANTASY) do
		if not (MAT[name] and MAT[name].fantasy) then fails[#fails + 1] = name .. " is not a fantasy tier" end
		local base = MAT[look.as]
		if not base then
			fails[#fails + 1] = name .. " follows unknown " .. tostring(look.as)
		elseif base.fantasy or breakfx.FANTASY[look.as] then
			fails[#fails + 1] = name .. " follows fantasy " .. look.as
		end
	end
	report(fails)
end)

t.case("every fantasy look carries valid colours, and tiers on one base break differ in body colour", function()
	-- Adversarial where: a missing or out-of-range colour channel on a tier (nil w, 2.0 red) or
	-- two tiers on the same base break sharing a body colour make the tiers indistinguishable.
	local fails = {}
	local function check(name, key, c)
		if type(c) ~= "table" then
			fails[#fails + 1] = name .. "." .. key .. " missing"
			return
		end
		for _, ch in ipairs({ "x", "y", "z", "w" }) do
			local v = c[ch]
			if not (finite(v) and v >= 0 and v <= 1) then
				fails[#fails + 1] = name .. "." .. key .. "." .. ch .. " = " .. tostring(v)
			end
		end
		if c.w == 0 then fails[#fails + 1] = name .. "." .. key .. " is fully transparent" end
	end
	local by_base = {}
	for name, look in pairs(breakfx.FANTASY) do
		check(name, "c", look.c)
		check(name, "a", look.a)
		if look.hot then check(name, "hot", look.hot) end
		if look.hotter then check(name, "hotter", look.hotter) end
		for k, s in ipairs(look.sparkle or {}) do check(name, "sparkle" .. k, s) end
		if (look.hot or look.hotter) and look.as ~= "steel" and look.as ~= "titanium" then
			fails[#fails + 1] = name .. " has spark colours but follows " .. look.as
		end
		by_base[look.as] = by_base[look.as] or {}
		table.insert(by_base[look.as], name)
	end
	for base, tiers in pairs(by_base) do
		table.sort(tiers)
		for i = 1, #tiers do
			for j = i + 1, #tiers do
				local a, b = breakfx.FANTASY[tiers[i]].c, breakfx.FANTASY[tiers[j]].c
				if a.x == b.x and a.y == b.y and a.z == b.z then
					fails[#fails + 1] = tiers[i] .. " and " .. tiers[j] .. " share a body colour on " .. base
				end
			end
		end
	end
	report(fails)
end)

t.case("a fantasy tier's own colours reach its particles instead of the plain material's", function()
	-- Adversarial where: the tint lookup silently falls back to the plain colour (a misspelt key, or
	-- `look` dropped for one branch), so a tier breaks looking like its base material.
	local fails = {}
	local function used(f, colour)
		for _, p in ipairs(f.list) do
			if p.c == colour then return true end
		end
		return false
	end
	local tiers = {}
	for name in pairs(breakfx.FANTASY) do tiers[#tiers + 1] = name end
	table.sort(tiers)
	for _, name in ipairs(tiers) do
		local look = breakfx.FANTASY[name]
		local f = fx.new(seeded())
		breakfx.play(f, name, 420, 540, 300, 8, 0, 40)
		if not used(f, look.c) then fails[#fails + 1] = name .. " body colour unused" end
		if not used(f, look.a) then fails[#fails + 1] = name .. " accent colour unused" end
		if look.hot and not used(f, look.hot) then fails[#fails + 1] = name .. " hot sparks unused" end
		if look.hotter and not used(f, look.hotter) then fails[#fails + 1] = name .. " hotter sparks unused" end
		for k, s in ipairs(look.sparkle or {}) do
			if not used(f, s) then fails[#fails + 1] = name .. " sparkle " .. k .. " unused" end
		end
		if breakfx.COLORS[look.as] and used(f, breakfx.COLORS[look.as]) then
			fails[#fails + 1] = name .. " still uses the plain " .. look.as .. " body colour"
		end
	end
	report(fails)
end)

return t.finish()
