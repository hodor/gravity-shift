-- Tests for the run's handling of contact at the ball's surface and of a ball that rests against a line.
local growth = require("main.growth")
local run = require("main.run")
local t = require("test.harness")

t.case("a ball entering a new tunnel starts with its surface on the floor", function()
	local r = run.new(1)
	local s = r.state
	s.radius = 0.3
	local nxt = run.carry(s)
	nxt.velocity = 5
	local r2 = run.new(1, nil, nxt)
	t.eq(r2.state.height, 0.3)
end)

t.case("a ball that comes to rest against a line ends the chain", function()
	local r = run.new(1)
	local s = r.state
	s.layout = { growth.TYPE_BY_NAME.steel }
	s.thickness = {}
	r.chain = 3
	s.gravity_dir = 1
	s.height = growth.first_unbroken(s) - s.radius - 1e-9
	s.velocity = 0.1
	local events = run.step(r, 0.01)
	t.eq(events.chain_ended, 3)
	t.eq(r.chain, 0)
end)

return t.finish()
