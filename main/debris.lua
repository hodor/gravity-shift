-- Pieces of broken lines flying out of the tunnel, in screen pixels.
--
-- Each broken line splits into a left and a right half that spin outward and
-- fall under gravity. One frame spawns at most MAX_LINES_PER_SPAWN lines'
-- worth of pieces, plus a few small sparks that grow with the log of the count,
-- so a frame breaking a million lines reads as a burst without a million pieces.
local M = {}

M.MAX_LINES_PER_SPAWN = 5
M.MAX_SPARKS = 8
M.MAX_PIECES = 240
M.GRAVITY = -1400 -- pixels per second squared
M.LIFE = 0.7      -- seconds

function M.new(random)
	return { pieces = {}, random = random or math.random }
end

local function rand(d, lo, hi)
	return lo + (hi - lo) * d.random()
end

local function add(d, piece)
	local pieces = d.pieces
	if #pieces >= M.MAX_PIECES then table.remove(pieces, 1) end
	pieces[#pieces + 1] = piece
end

-- Spawns pieces for `count` lines broken at screen height y, between the
-- tunnel walls at x = left and x = right. rise is how fast, in pixels per
-- second, the broken lines were moving up the screen.
function M.spawn(d, count, y, left, right, rise)
	if not (count >= 1) then return end
	rise = rise or 0
	local mid = (left + right) / 2
	local quarter = (right - left) / 4
	local lines = math.min(count, M.MAX_LINES_PER_SPAWN)
	for i = 1, lines do
		local py = y + (i - 1) * 3
		for side = -1, 1, 2 do
			add(d, {
				x = mid + side * quarter, y = py,
				vx = side * rand(d, 120, 340), vy = rise * 0.3 + rand(d, 80, 320),
				angle = 0, spin = side * rand(d, 4, 14),
				half_len = quarter, age = 0,
			})
		end
	end
	local sparks = math.min(M.MAX_SPARKS, math.floor(math.log(count) / math.log(2)))
	for _ = 1, sparks do
		local side = d.random() < 0.5 and -1 or 1
		add(d, {
			x = mid + rand(d, -quarter, quarter), y = y,
			vx = side * rand(d, 200, 600), vy = rise * 0.3 + rand(d, 100, 500),
			angle = rand(d, 0, 6.283), spin = side * rand(d, 8, 20),
			half_len = quarter * 0.25, age = 0,
		})
	end
end

-- Moves every piece by dt seconds and drops the expired ones.
function M.update(d, dt)
	local kept = {}
	for _, p in ipairs(d.pieces) do
		p.age = p.age + dt
		p.vy = p.vy + M.GRAVITY * dt
		p.x = p.x + p.vx * dt
		p.y = p.y + p.vy * dt
		p.angle = p.angle + p.spin * dt
		if p.age < M.LIFE and p.y > -100 then kept[#kept + 1] = p end
	end
	d.pieces = kept
end

-- Each piece as a segment {x1, y1, x2, y2, alpha}, alpha fading with age.
function M.segments(d)
	local out = {}
	for _, p in ipairs(d.pieces) do
		local c, s = math.cos(p.angle) * p.half_len, math.sin(p.angle) * p.half_len
		out[#out + 1] = { p.x - c, p.y - s, p.x + c, p.y + s, 1 - p.age / M.LIFE }
	end
	return out
end

return M
