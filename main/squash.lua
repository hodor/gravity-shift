-- The ball's shape: a soft body that stretches with speed and squashes on
-- impact, keeping its area.
--
-- The shape is one number, x, the log of the ball's vertical scale: x > 0
-- stretches it along its motion (taller, thinner), x < 0 squashes it
-- (shorter, wider). x follows a damped spring toward a target that grows
-- with the log of the speed, so a fast ball is a long streak and a slow one
-- is round. An impact flattens the ball at once, the harder the hit the
-- flatter, and the spring brings it back with a wobble.
local M = {}

M.STIFFNESS = 110   -- spring pull toward the target, per second squared
M.DAMPING = 7       -- spring damping, per second
M.STRETCH = 0.12    -- stretch per unit of log(1 + speed / SPEED_REF)
M.SPEED_REF = 20    -- lines per second at which stretch starts to show
M.MAX_STRETCH = 0.75 -- most stretch, as a log scale
M.MAX_SQUASH = -0.8  -- most squash, as a log scale
M.KICK = 3.2        -- launch stretch velocity per unit of log(1 + hit / SPEED_REF)
M.FLATTEN = 0.22    -- squash per unit of log(1 + hit / SPEED_REF) on an impact

function M.new()
	return { x = 0, v = 0 }
end

-- The stretch a ball moving at `speed` settles to.
function M.target(speed)
	speed = math.abs(speed or 0)
	if not (speed == speed) or speed == math.huge then return M.MAX_STRETCH end
	return math.min(M.MAX_STRETCH, M.STRETCH * math.log(1 + speed / M.SPEED_REF))
end

-- An impact at `hit` lines per second squashes the ball.
function M.impact(b, hit)
	hit = math.abs(hit or 0)
	if not (hit == hit) or hit == math.huge then hit = 1e12 end
	local flat = math.max(M.MAX_SQUASH, -M.FLATTEN * math.log(1 + hit / M.SPEED_REF))
	b.x = math.min(b.x, flat)
	b.v = math.min(b.v, 0)
end

-- A launch off the elastic floor at `speed`: the floor takes the impact, and
-- the ball is flung into a stretch along its new motion instead of a squash.
function M.launch(b, speed)
	speed = math.abs(speed or 0)
	if not (speed == speed) or speed == math.huge then speed = 1e12 end
	b.x = math.max(b.x, 0)
	b.v = math.max(b.v, 0) + M.KICK * 0.8 * math.log(1 + speed / M.SPEED_REF)
end

-- Advances the shape by dt seconds for a ball moving at `speed`.
function M.update(b, dt, speed)
	if not (dt > 0) then return end
	local target = M.target(speed)
	-- Small fixed steps keep the stiff spring stable at any frame time.
	local steps = math.max(1, math.ceil(dt / (1 / 240)))
	local h = dt / steps
	for _ = 1, steps do
		local a = M.STIFFNESS * (target - b.x) - M.DAMPING * b.v
		b.v = b.v + a * h
		b.x = b.x + b.v * h
		if b.x > M.MAX_STRETCH then b.x, b.v = M.MAX_STRETCH, math.min(0, b.v) end
		if b.x < M.MAX_SQUASH then b.x, b.v = M.MAX_SQUASH, math.max(0, b.v) end
	end
end

-- Horizontal and vertical radius for a ball of radius r, keeping its area.
function M.radii(b, r)
	local s = math.exp(b.x)
	return r / math.sqrt(s), r * math.sqrt(s)
end

return M
