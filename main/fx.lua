-- Particles and effects in screen pixels: sparks, wall chunks, rings.
--
-- A spark is a short streak drawn along its velocity. A chunk is a piece of a
-- broken wall: a small rectangle in the wall's colours that spins and falls.
-- A ring is a circle growing from r0 to r1 over its life, fading as it grows.
-- A rocket flies up and, when its life ends, bursts into sparks of its
-- colours: a firework. Chunks may bounce off a floor line (p.floor) with
-- p.bounce of their speed.
-- Every particle has a colour, a life in seconds and an age; it fades out
-- over its life. The total is capped at MAX, dropping the oldest first.
local M = {}

M.MAX = 500
M.GRAVITY = -1100 -- pixels per second squared, for sparks and chunks
M.DRAG = 1.5      -- share of a spark's speed lost per second

function M.new(random)
	return { list = {}, random = random or math.random }
end

local function rand(f, lo, hi)
	return lo + (hi - lo) * f.random()
end

local function ok(x)
	return x == x and x ~= math.huge and x ~= -math.huge
end

local function add(f, p)
	if not (ok(p.x) and ok(p.y)) then return end
	local list = f.list
	if #list >= M.MAX then table.remove(list, 1) end
	list[#list + 1] = p
end

-- n sparks from (x, y) in colour c, at speeds from lo to hi pixels per
-- second. With dir (radians), they spread `spread` radians around it;
-- without, they fly every way. gravity scales how much they fall (default 1).
function M.sparks(f, x, y, n, c, lo, hi, dir, spread, life, gravity)
	n = math.floor(n or 0)
	if not (n >= 1) then return end
	for _ = 1, math.min(n, 200) do
		local a = dir and dir + rand(f, -1, 1) * (spread or 0.5) or rand(f, 0, 6.2832)
		local v = rand(f, lo, hi)
		add(f, {
			kind = "spark", x = x, y = y, vx = math.cos(a) * v, vy = math.sin(a) * v,
			c = c, life = (life or 0.5) * rand(f, 0.6, 1.2), age = 0, g = gravity or 1,
		})
	end
end

-- A wall of `rows` pixel rows at screen height y, from x1 to x2, breaks into
-- chunks of its colour c, with some in its detail colour d. The chunks fly
-- outward from the middle and up with `rise` pixels per second.
function M.shatter(f, x1, x2, y, rows, c, d, rise)
	if not (x2 > x1) then return end
	rows = math.max(2, rows or 2)
	local mid = (x1 + x2) / 2
	local pieces = math.max(6, math.min(18, math.floor((x2 - x1) / 12)))
	local w = (x2 - x1) / pieces
	for k = 0, pieces - 1 do
		local cx = x1 + w * (k + 0.5)
		local side = cx < mid and -1 or 1
		local out = (cx - mid) / ((x2 - x1) / 2)
		add(f, {
			kind = "chunk", x = cx, y = y + rows / 2,
			vx = out * rand(f, 250, 650) + side * rand(f, 20, 80),
			vy = (rise or 0) + rand(f, 150, 520),
			w = w * rand(f, 0.6, 1), h = rows * rand(f, 0.5, 1),
			angle = rand(f, -0.3, 0.3), spin = side * rand(f, 3, 12),
			c = (d and f.random() < 0.3) and d or c, life = rand(f, 1.0, 1.6), age = 0, g = 1,
		})
	end
end

-- A firework from (x, y): a rocket that climbs for about `fuse` seconds,
-- then bursts into `count` sparks of each of its colours.
function M.firework(f, x, y, colors, count, fuse)
	if not (colors and #colors > 0) then return end
	add(f, {
		kind = "rocket", x = x, y = y, vx = rand(f, -120, 120), vy = rand(f, 650, 900),
		c = colors[1], colors = colors, count = count or 14,
		life = (fuse or 0.5) * rand(f, 0.8, 1.2), age = 0, g = 0.6,
	})
end

-- A ring at (x, y) growing from r0 to r1 pixels over life seconds.
function M.ring(f, x, y, r0, r1, c, life, width)
	add(f, { kind = "ring", x = x, y = y, r0 = r0, r1 = r1, c = c, life = life or 0.4, age = 0, width = width or 2 })
end

-- Moves every particle dy pixels up the screen, so particles stay with the
-- world when the camera moves.
function M.shift(f, dy)
	if not (dy == dy) or dy == 0 then return end
	for _, p in ipairs(f.list) do
		p.y = p.y + dy
		if p.floor then p.floor = p.floor + dy end
	end
end

-- Moves every particle by dt seconds and drops the expired ones.
function M.update(f, dt)
	if not (dt > 0) then return end
	local bursts
	local kept = {}
	for _, p in ipairs(f.list) do
		p.age = p.age + dt
		if p.kind ~= "ring" then
			if p.kind == "spark" then
				local keep = math.max(0, 1 - M.DRAG * dt)
				p.vx, p.vy = p.vx * keep, p.vy * keep
			end
			p.vy = p.vy + M.GRAVITY * p.g * dt
			p.x = p.x + p.vx * dt
			p.y = p.y + p.vy * dt
			if p.spin then p.angle = p.angle + p.spin * dt end
			if p.floor and p.y < p.floor and p.vy < 0 then
				p.y = p.floor
				p.vy = -p.vy * (p.bounce or 0.4)
				p.vx = p.vx * 0.7
				if p.spin then p.spin = p.spin * 0.6 end
			end
		end
		if p.age < p.life and p.y > -200 and p.y < 1200 then
			kept[#kept + 1] = p
		elseif p.kind == "rocket" and p.age >= p.life then
			bursts = bursts or {}
			bursts[#bursts + 1] = p
		end
	end
	f.list = kept
	for _, r in ipairs(bursts or {}) do
		for k, c in ipairs(r.colors) do
			M.sparks(f, r.x, r.y, r.count, c, 150, 420, nil, nil, 0.9, 0.35)
		end
		M.ring(f, r.x, r.y, 4, 60, r.colors[1], 0.35)
	end
end

-- Calls line(x1, y1, x2, y2, color) for every segment of every particle.
function M.draw(f, line)
	for _, p in ipairs(f.list) do
		local fade = 1 - p.age / p.life
		local c = vmath and vmath.vector4(p.c.x, p.c.y, p.c.z, (p.c.w or 1) * fade) or p.c
		if p.kind == "spark" or p.kind == "rocket" then
			local s = 0.025
			line(p.x, p.y, p.x - p.vx * s, p.y - p.vy * s, c)
		elseif p.kind == "chunk" then
			local ca, sa = math.cos(p.angle), math.sin(p.angle)
			local hw = p.w / 2
			for r = -p.h / 2, p.h / 2, math.max(2, p.h / 3) do
				local ox, oy = -sa * r, ca * r
				line(p.x - ca * hw + ox, p.y - sa * hw + oy, p.x + ca * hw + ox, p.y + sa * hw + oy, c)
			end
		else
			local k = p.age / p.life
			local r = p.r0 + (p.r1 - p.r0) * (1 - (1 - k) ^ 2)
			local n = 32
			for w = 0, p.width - 1 do
				for i = 0, n - 1 do
					local a1, a2 = i / n * 6.2832, (i + 1) / n * 6.2832
					line(p.x + (r + w) * math.cos(a1), p.y + (r + w) * math.sin(a1),
						p.x + (r + w) * math.cos(a2), p.y + (r + w) * math.sin(a2), c)
				end
			end
		end
	end
end

return M
