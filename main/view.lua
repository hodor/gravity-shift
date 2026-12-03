-- Maps the growth model's heights (Lua doubles of any size) to screen pixels.
--
-- Height 0 is the floor and lines stack upward, SPACING pixels apart at every
-- height: SPACING is the pixels per metre of everything drawn, the ball, the
-- person, the walls and the room's width alike. SPACING is the zoom:
-- set_spacing changes it, from SPACING_MAX close up down to SPACING_MIN zoomed
-- out. The camera follows the ball, keeping it at the screen's centre once
-- it is above CAMERA_MIN; below that the camera holds still with the floor
-- near the bottom of the screen. Only screen-sized numbers leave this module,
-- so the engine's 32-bit vectors never hold a huge coordinate.
local M = {}

M.WIDTH = 960
M.HEIGHT = 640
M.CENTER_X = 480
M.CENTER_Y = 320
M.FLOOR_Y = 40 -- screen y of the floor while the camera holds still
M.SPACING = 60 -- pixels between neighbouring lines: pixels per metre
M.SPACING_MAX = 60 -- closest zoom: a 22 cm ball is 13 px, a 1.75 m person 105 px, a 3 m ceiling 180 px up
M.SPACING_MIN = 1.2
M.SPEED_PIXELS = 2400 -- the zoom keeps a fast ball moving at most this many pixels per second
M.FIT_MARGIN = 140    -- pixels left over when the zoom fits the floor and the next line
M.MARGIN = 1   -- extra lines drawn past each screen edge
M.EXACT_LIMIT = 2 ^ 52 -- past this, doubles cannot hold the fraction of a height
M.MAJOR_EVERY = 10     -- every this many lines, the wall tick is a major one

-- Lines from the screen's centre to the top and to the bottom screen edge.
M.HALF_LINES = M.CENTER_Y / M.SPACING

-- The lowest height the camera centres on.
M.CAMERA_MIN = (M.CENTER_Y - M.FLOOR_Y) / M.SPACING

-- The camera leads the ball: it looks ahead the way the ball moves, up to
-- LEAD_MAX lines, so what the ball is about to hit is on screen sooner.
M.LEAD_PER_SPEED = 0.25 -- lines of lead per line/s of speed
M.LEAD_MAX = M.HALF_LINES * 0.55

-- Sets the zoom: pixels between neighbouring lines, and what follows from it.
function M.set_spacing(px)
	if not (px == px) then return end
	px = math.max(M.SPACING_MIN, math.min(M.SPACING_MAX, px))
	M.SPACING = px
	M.HALF_LINES = M.CENTER_Y / px
	M.CAMERA_MIN = (M.CENTER_Y - M.FLOOR_Y) / px
	M.LEAD_MAX = M.HALF_LINES * 0.55
end

-- The tunnel is a room's width across, in metres, drawn at SPACING pixels
-- per metre but never narrower than ROOM_HALF_MIN pixels each side of its
-- centre, so it stays visible zoomed far out.
M.ROOM_WIDTH = 4
M.ROOM_HALF_MIN = 6

-- Pixels from the tunnel's centre to each of its walls.
function M.half_width()
	return math.max(M.ROOM_HALF_MIN, M.ROOM_WIDTH / 2 * M.SPACING)
end

-- Pixel thickness of a wall drawn `rows` thick at the closest zoom, scaled
-- with the zoom: never under WALL_ROWS_MIN, and a one-row line stays one row.
M.WALL_ROWS_MIN = 2
function M.wall_rows(rows)
	if rows <= 1 then return rows end
	return math.max(M.WALL_ROWS_MIN, math.floor(rows * M.SPACING / M.SPACING_MAX + 0.5))
end

-- The zoom to aim for. A ball bouncing between the floor and the next line
-- (pumping) sees both on screen; a fast ball is zoomed out so it moves at
-- most SPEED_PIXELS a second on screen. span is the height of the next line.
function M.zoom_target(speed, span, pumping)
	local px = M.SPACING_MAX
	speed = math.abs(speed or 0)
	if speed > 0 and speed == speed then px = math.min(px, M.SPEED_PIXELS / speed) end
	if pumping and span and span > 0 then
		px = math.min(px, (M.HEIGHT - M.FIT_MARGIN) / span)
	end
	return math.max(M.SPACING_MIN, math.min(M.SPACING_MAX, px))
end

-- Height shown at the screen's centre while pumping in a span of `span`
-- lines: the ball's camera height, held where the floor and the next line
-- both stay on screen.
function M.pump_camera(cam, span)
	local top = span + (M.FIT_MARGIN / 2) / M.SPACING - M.HALF_LINES
	return math.max(M.CAMERA_MIN, math.min(cam, math.max(M.CAMERA_MIN, top)))
end

-- Lead, in lines, for a ball moving at `velocity`.
function M.lead(velocity)
	local l = velocity * M.LEAD_PER_SPEED
	if l > M.LEAD_MAX then return M.LEAD_MAX end
	if l < -M.LEAD_MAX then return -M.LEAD_MAX end
	return l
end

-- Height shown at the screen's centre while the ball is at `height`, with
-- `lead` lines of look-ahead (0 when omitted).
function M.camera(height, lead)
	local c = height + (lead or 0)
	if c < M.CAMERA_MIN then return M.CAMERA_MIN end
	return c
end

-- Screen y of a height, for a view centred on cam.
function M.height_to_y(cam, height)
	return M.CENTER_Y + (height - cam) * M.SPACING
end

-- Where the line grid sits relative to the screen's centre: the fraction of a
-- line between the centre and the line below it. random is called past
-- EXACT_LIMIT, where the grid's true phase is lost and the lines read as motion.
function M.phase(cam, random)
	if cam >= M.EXACT_LIMIT then return (random or math.random)() end
	return cam - math.floor(cam)
end

-- Screen y of every whole-numbered height from `from` upward that is on
-- screen, bottom to top.
local function rows_from(cam, from, random)
	local lo = -M.HALF_LINES - M.MARGIN -- heights of the screen edges, relative to cam
	local hi = M.HALF_LINES + M.MARGIN
	local first = from - cam
	local rows = {}
	if first > hi then return rows end
	local rel
	if first >= lo then
		rel = first
	else
		local frac = M.phase(cam, random)
		rel = math.ceil(lo + frac) - frac
	end
	while rel <= hi do
		rows[#rows + 1] = M.CENTER_Y + rel * M.SPACING
		rel = rel + 1
	end
	return rows
end

-- Screen y of every unbroken line on screen, from the first unbroken line at
-- height `first_unbroken` upward.
function M.line_rows(cam, first_unbroken, random)
	return rows_from(cam, first_unbroken, random)
end

-- Wall ticks at every line on screen, broken or not, from the first line at
-- height gap + 1 upward, so motion stays visible where the lines are gone.
-- Returns screen y values and, for each, whether it is a major tick. Past
-- EXACT_LIMIT no tick is major, since heights there are not whole.
function M.tick_rows(cam, gap, random)
	local rows = rows_from(cam, gap + 1, random)
	local major = {}
	for i, y in ipairs(rows) do
		local n = M.line_at(cam, y, gap)
		major[i] = cam < M.EXACT_LIMIT and n % M.MAJOR_EVERY == 0
	end
	return rows, major
end

-- Index of the line drawn at screen row y, for lines starting above `gap`.
-- Exact while cam is below EXACT_LIMIT.
function M.line_at(cam, y, gap)
	return math.floor(cam + (y - M.CENTER_Y) / M.SPACING + 0.5) - gap
end

-- Force at the two ends of the force bar when a run starts. The bar uses a
-- log scale, so each tenfold rise in force moves it the same distance.
M.METER_MIN = 1
M.METER_MAX = 1000

-- How far along the force bar a force sits, 0 at METER_MIN or below and 1 at
-- max (METER_MAX when not given) or above.
function M.meter_fraction(force, max)
	max = max or M.METER_MAX
	if force <= M.METER_MIN then return 0 end
	return math.min(1, math.log(force / M.METER_MIN) / math.log(max / M.METER_MIN))
end

-- Short text for a count of any size.
function M.format(n)
	if n < 1e15 then return string.format("%.0f", n) end
	return string.format("%.3e", n)
end

return M
