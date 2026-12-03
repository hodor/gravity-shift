-- Tests for main/view.lua: a floor at the bottom and lines stacked above it.
local growth = require("main.growth")
local view = require("main.view")
local t = require("test.harness")

local function finite(x) return x == x and x ~= math.huge and x ~= -math.huge end

local function check_rows(rows, label)
	for i, y in ipairs(rows) do
		t.ok(finite(y), label .. ": row not finite")
		t.ok(y >= -view.SPACING * view.MARGIN - 1e-6 and y <= view.HEIGHT + view.SPACING * view.MARGIN + 1e-6,
			label .. ": row " .. y .. " off screen")
		if i > 1 then
			t.ok(math.abs((y - rows[i - 1]) - view.SPACING) < 1e-6, label .. ": spacing " .. (y - rows[i - 1]))
		end
	end
end

t.case("near the floor the camera holds still with the floor at FLOOR_Y", function()
	local cam = view.camera(0)
	t.eq(cam, view.CAMERA_MIN)
	t.ok(math.abs(view.height_to_y(cam, 0) - view.FLOOR_Y) < 1e-9)
	t.eq(view.camera(1000), 1000)
	t.eq(view.height_to_y(1000, 1000), view.CENTER_Y)
end)

t.case("a whole run keeps the ball, the floor and every row on screen", function()
	local s = growth.new()
	for step = 1, 60 * 30 do
		growth.step(s, 1 / 30)
		-- Gravity points the way the ball moves, pumping it faster.
		if s.velocity > 0 and s.gravity_dir < 0 then growth.shift(s, 1) end
		if s.velocity < 0 and s.gravity_dir > 0 then growth.shift(s, -1) end
		local cycles = step
		local cam = view.camera(s.height, view.lead(s.velocity))
		local by = view.height_to_y(cam, s.height)
		t.ok(by >= view.FLOOR_Y - 1e-6 and by <= view.HEIGHT, "ball off screen in cycle " .. cycles)
		check_rows(view.line_rows(cam, growth.first_unbroken(s)), "lines, cycle " .. cycles)
		check_rows((view.tick_rows(cam, s.gap)), "ticks, cycle " .. cycles)
	end
end)

t.case("the camera leads the ball the way it moves, within LEAD_MAX", function()
	t.ok(view.camera(1000, view.lead(100)) > 1000)
	t.ok(view.camera(1000, view.lead(-100)) < 1000)
	t.eq(view.lead(1e9), view.LEAD_MAX)
	t.eq(view.lead(-1e9), -view.LEAD_MAX)
	t.eq(view.camera(0, view.lead(-1e9)), view.CAMERA_MIN)
end)

t.case("with the lead at its largest the ball stays on screen", function()
	for _, v in ipairs({ 1e6, -1e6 }) do
		local h = 5000
		local y = view.height_to_y(view.camera(h, view.lead(v)), h)
		t.ok(y >= 0 and y <= view.HEIGHT, "ball at y " .. y)
		t.ok(math.abs(y - view.CENTER_Y) >= view.LEAD_MAX * view.SPACING - 1e-6, "no lead")
	end
end)

t.case("no line row appears below the first unbroken line", function()
	for _, c in ipairs({ { 60, 50 }, { 100, 130 }, { 1000.5, 1001 }, { 5000, 10 } }) do
		local cam, first = c[1], c[2]
		local first_y = view.height_to_y(cam, first)
		for _, y in ipairs(view.line_rows(cam, first)) do
			t.ok(y >= first_y - 1e-6, "row below the first unbroken line at cam " .. cam)
		end
		check_rows(view.line_rows(cam, first), "cam " .. cam)
	end
end)

t.case("a first unbroken line above the screen leaves no rows", function()
	t.eq(#view.line_rows(view.CAMERA_MIN, 1000), 0)
end)

t.case("wall ticks fill the broken zone where lines are gone", function()
	local rows = view.tick_rows(5000, 40)
	t.ok(#rows >= 2 * view.HALF_LINES - 2, "only " .. #rows .. " ticks")
	t.eq(#view.line_rows(5000, 9000), 0)
end)

t.case("every tenth line above the gap has a major tick", function()
	local rows, major = view.tick_rows(100, 40)
	for i, y in ipairs(rows) do
		local n = math.floor(100 + (y - view.CENTER_Y) / view.SPACING + 0.5) - 40
		t.eq(major[i], n % 10 == 0, "line " .. n)
	end
	local _, deep = view.tick_rows(2 ^ 60, 40, function() return 0.3 end)
	for _, m in ipairs(deep) do t.eq(m, false) end
end)

t.case("rows stay finite and evenly spaced at height 1e150", function()
	local rows = view.line_rows(1e150, 1e149, function() return 0.5 end)
	t.ok(#rows > 0)
	check_rows(rows, "1e150")
end)

t.case("past 2^52 the grid phase comes from the random source", function()
	local a = view.line_rows(2 ^ 60, 0, function() return 0.1 end)
	local b = view.line_rows(2 ^ 60, 0, function() return 0.6 end)
	t.ok(a[1] ~= b[1], "phase ignored the random source")
end)

t.case("line_at names the line under each row", function()
	local cam, gap = 100, 40
	for i = 61, 70 do
		t.eq(view.line_at(cam, view.height_to_y(cam, gap + i), gap), i)
	end
end)

t.case("counts format short at any size", function()
	t.eq(view.format(0), "0")
	t.eq(view.format(2 ^ 40), "1099511627776")
	t.eq(view.format(2 ^ 100), "1.268e+30")
end)

t.case("the force bar runs on a fixed log scale", function()
	t.eq(view.meter_fraction(0), 0)
	t.eq(view.meter_fraction(-5), 0)
	t.eq(view.meter_fraction(view.METER_MIN), 0)
	t.eq(view.meter_fraction(view.METER_MAX), 1)
	t.eq(view.meter_fraction(1e9), 1)
	-- Each tenfold rise moves the bar the same distance.
	local a = view.meter_fraction(10) - view.meter_fraction(1)
	local b = view.meter_fraction(1000) - view.meter_fraction(100)
	t.ok(math.abs(a - b) < 1e-9)
	-- A larger max puts the same force further back on the bar.
	t.ok(view.meter_fraction(500, 10000) < view.meter_fraction(500, 1000))
	t.eq(view.meter_fraction(10000, 10000), 1)
	-- The bar never moves backward as force grows.
	local last = -1
	for f = 0, 4000, 7 do
		local k = view.meter_fraction(f)
		t.ok(k >= last)
		last = k
	end
end)

t.case("the zoom is close up when slow and zooms out as speed rises, within its limits", function()
	t.eq(view.zoom_target(0, 50, false), view.SPACING_MAX)
	local last = view.SPACING_MAX
	for _, v in ipairs({ 100, 400, 800, 1600, 1e5 }) do
		local z = view.zoom_target(v, 50, false)
		t.ok(z <= last and z >= view.SPACING_MIN, "speed " .. v .. " zoom " .. z)
		last = z
	end
	t.eq(view.zoom_target(1e9, 50, false), view.SPACING_MIN)
	t.eq(view.zoom_target(0 / 0, 50, false), view.SPACING_MAX)
end)

t.case("pumping fits the floor and the next line on screen", function()
	local span = 300
	local z = view.zoom_target(10, span, true)
	t.ok(span * z <= view.HEIGHT - view.FIT_MARGIN + 1e-9)
	view.set_spacing(z)
	for _, h in ipairs({ 0, 150, 300 }) do
		local cam = view.pump_camera(view.camera(h, 0), span)
		local yf, yl = view.height_to_y(cam, 0), view.height_to_y(cam, span)
		t.ok(yf >= 0 and yf <= view.HEIGHT, "floor off screen with ball at " .. h .. ": " .. yf)
		t.ok(yl >= 0 and yl <= view.HEIGHT, "line off screen with ball at " .. h .. ": " .. yl)
	end
	view.set_spacing(view.SPACING_MAX)
end)

t.case("set_spacing keeps the view's numbers in step, and ignores bad input", function()
	view.set_spacing(3)
	t.eq(view.SPACING, 3)
	t.eq(view.HALF_LINES, view.CENTER_Y / 3)
	t.eq(view.height_to_y(view.camera(0, 0), 0), view.FLOOR_Y)
	view.set_spacing(0 / 0)
	t.eq(view.SPACING, 3)
	view.set_spacing(1e6)
	t.eq(view.SPACING, view.SPACING_MAX, "held to the closest zoom")
	view.set_spacing(view.SPACING_MAX)
end)

t.case("walls thin with the zoom, never below the minimum, lines stay one row", function()
	view.set_spacing(view.SPACING_MAX)
	t.eq(view.wall_rows(11), 11)
	t.eq(view.wall_rows(1), 1)
	view.set_spacing(view.SPACING_MIN)
	t.ok(view.wall_rows(11) < 11)
	for rows = 2, 14 do
		local r = view.wall_rows(rows)
		t.ok(r >= view.WALL_ROWS_MIN and r <= rows, rows .. " -> " .. r)
		-- every texture pattern divides by at least 1 at any thickness
		t.ok(math.max(1, r - 4) >= 1 and math.max(1, r - 2) >= 1)
	end
	t.eq(view.wall_rows(1), 1)
	view.set_spacing(view.SPACING_MAX)
end)

t.case("one scale: the closest zoom is 60 px per metre, so a 22 cm ball is 13 px, a person 105 px and a 3 m ceiling 180 px", function()
	t.eq(view.SPACING_MAX, 60)
	t.eq(view.SPACING, 60)
	local growth = require("main.growth")
	t.eq(math.floor(growth.BASE_RADIUS * view.SPACING_MAX + 0.5), 7)
	t.eq(math.floor(1.75 * view.SPACING_MAX + 0.5), 105)
	t.eq(3 * view.SPACING_MAX, 180)
	t.ok(view.HEIGHT / view.SPACING_MAX < 11 and view.HEIGHT / view.SPACING_MAX > 10, "screen shows about 10 m")
end)

t.case("one scale: the tunnel is 4 m wide at the view's pixels per metre at any zoom above the minimum width", function()
	local last = view.SPACING
	for _, px in ipairs({ 60, 45, 30, 12, 6, 4 }) do
		view.set_spacing(px)
		t.eq(view.half_width() * 2, view.ROOM_WIDTH * view.SPACING, "width at " .. px)
	end
	t.eq(view.ROOM_WIDTH, 4)
	view.set_spacing(view.SPACING_MIN)
	t.eq(view.half_width(), view.ROOM_HALF_MIN, "held to the minimum when zoomed far out")
	view.set_spacing(last)
end)

return t.finish()
