-- Tests for main/figures.lua: line drawings of familiar things at true size.
local figures = require("main.figures")
local t = require("test.harness")

local function extent(segs)
	local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
	for _, s in ipairs(segs) do
		x0, x1 = math.min(x0, s[1], s[3]), math.max(x1, s[1], s[3])
		y0, y1 = math.min(y0, s[2], s[4]), math.max(y1, s[2], s[4])
	end
	return x0, x1, y0, y1
end

t.case("a person stands on the given point and is PERSON_HEIGHT metres tall at any scale", function()
	for _, px in ipairs({ 1.2, 6, 18, 100 }) do
		local segs = figures.person(200, 50, px)
		t.ok(#segs >= 6, "too few lines")
		local _, _, y0, y1 = extent(segs)
		t.ok(math.abs(y0 - 50) < 1e-9, "feet at " .. y0)
		t.ok(math.abs((y1 - y0) - figures.PERSON_HEIGHT * px) < 1e-6 * px, "height " .. (y1 - y0))
	end
	t.ok(figures.PERSON_HEIGHT > 1.6 and figures.PERSON_HEIGHT < 1.9)
end)

t.case("a person is narrower than tall and centred on x", function()
	local x0, x1, y0, y1 = extent(figures.person(300, 0, 10))
	t.ok(x1 - x0 < (y1 - y0) / 2)
	t.ok(math.abs((x0 + x1) / 2 - 300) < 1e-6)
end)

t.case("a zero, negative, endless or missing scale draws nothing", function()
	for _, px in ipairs({ 0, -3, 0 / 0, math.huge }) do
		t.eq(#figures.person(0, 0, px), 0, tostring(px))
	end
	t.eq(#figures.person(0, 0, nil), 0, "nil")
end)

t.case("a person reaching for a point has an arm ending at that point", function()
	local hx, hy = 260, 80
	local segs = figures.person(200, 0, 40, hx, hy)
	local found = false
	for _, sg in ipairs(segs) do
		if math.abs(sg[3] - hx) < 1e-9 and math.abs(sg[4] - hy) < 1e-9 then found = true end
	end
	t.ok(found, "no arm reaches the hand point")
	t.eq(#segs, #figures.person(200, 0, 40))
end)

t.case("the dev look keeps the body and adds a top hat above the head", function()
	local px = 60
	local plain = figures.person(200, 50, px)
	local dev = figures.person(200, 50, px, nil, nil, "dev")
	t.ok(#dev > #plain + 20, "dev adds too few lines: " .. #dev)
	for k, sg in ipairs(plain) do
		for i = 1, 4 do t.ok(math.abs(sg[i] - dev[k][i]) < 1e-9, "body line " .. k .. " moved") end
	end
	local x0, x1, y0, y1 = extent(dev)
	t.ok(math.abs(y0 - 50) < 1e-9, "feet at " .. y0)
	local top = 50 + figures.PERSON_HEIGHT * px
	t.ok(y1 > top + 0.2 * px, "hat does not rise above the head: " .. (y1 - top))
	t.ok(y1 < top + 0.6 * px, "hat is taller than 0.6 m")
	t.ok(x1 - x0 < figures.PERSON_HEIGHT * px, "dev person wider than tall")
	local coloured = 0
	for _, sg in ipairs(dev) do
		for i = 1, 4 do t.ok(sg[i] == sg[i] and math.abs(sg[i]) < math.huge, "bad coordinate") end
		if sg[5] then
			coloured = coloured + 1
			t.eq(#sg[5], 3)
			for i = 1, 3 do t.ok(sg[5][i] >= 0 and sg[5][i] <= 1, "colour out of range") end
		end
	end
	t.ok(coloured > 20, "dev look has too few coloured lines")
	for _, sg in ipairs(plain) do t.eq(sg[5], nil) end
end)

t.case("the dev arm still reaches the hand point, and an unknown look is plain", function()
	local segs = figures.person(200, 0, 40, 260, 80, "dev")
	local found = false
	for _, sg in ipairs(segs) do
		if math.abs(sg[3] - 260) < 1e-9 and math.abs(sg[4] - 80) < 1e-9 then found = true end
	end
	t.ok(found, "no arm reaches the hand point")
	t.eq(#figures.person(200, 0, 40, nil, nil, "pirate"), #figures.person(200, 0, 40))
	t.eq(#figures.person(200, 0, 0, nil, nil, "dev"), 0)
end)

t.case("every look keeps the body where plain draws it and adds an outfit in colour", function()
	local plain = figures.person(300, 20, 50)
	for _, look in ipairs(figures.LOOKS) do
		local segs = figures.person(300, 20, 50, nil, nil, look)
		for k, sg in ipairs(plain) do
			for i = 1, 4 do t.ok(math.abs(sg[i] - segs[k][i]) < 1e-9, look .. " moved body line " .. k) end
		end
		if look ~= "plain" then
			t.ok(#segs >= #plain + 8, look .. " adds too few lines")
			local x0, x1, y0, y1 = extent(segs)
			t.ok(y0 >= 20 - 1e-9, look .. " goes below the feet")
			t.ok(y1 - 20 < 1.6 * figures.PERSON_HEIGHT * 50, look .. " is too tall")
			t.ok(x1 - x0 < figures.PERSON_HEIGHT * 50, look .. " is too wide")
		end
		for _, sg in ipairs(segs) do
			for i = 1, 4 do t.ok(sg[i] == sg[i] and math.abs(sg[i]) < math.huge, look .. " bad coordinate") end
		end
	end
end)

t.case("level 1 is plain and each level passed brings a new funny look, going round", function()
	t.eq(figures.look_for_level(1), "plain")
	local seen = {}
	for n = 2, #figures.LOOKS do
		local look = figures.look_for_level(n)
		t.ok(look ~= "plain", "level " .. n .. " is plain")
		t.ok(look ~= figures.look_for_level(n - 1), "level " .. n .. " repeats the look before")
		seen[look] = true
	end
	for k = 2, #figures.LOOKS do t.ok(seen[figures.LOOKS[k]], figures.LOOKS[k] .. " never handed out") end
	t.eq(figures.look_for_level(#figures.LOOKS + 1), figures.look_for_level(2))
	for _, n in ipairs({ 0, -5, 0 / 0, nil, "x" }) do t.eq(figures.look_for_level(n), "plain", tostring(n)) end
	t.ok(figures.look_for_level(math.huge) ~= "plain")
	t.ok(figures.look_for_level(1e15) ~= "plain")
end)

return t.finish()
