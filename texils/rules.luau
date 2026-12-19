-- The numbers that make the game. Sizes in blocks, times in seconds.
return {
	columns = 10, -- the well's inside
	rows = 20,
	-- The falling piece's lantern. When the piece lands its lantern stays in it
	-- and is halved, and halved again when the next one lands; when the one
	-- after lands, it goes out. So three lanterns burn at most.
	light = { spread = 1, strength = 4 },
	landed = 2, -- how many landed pieces keep their light
	-- Rows cleared turn white and are lit this long before they go and the
	-- next piece comes.
	flash = { spread = 1.5, strength = 6, time = 0.6 },
	das = 0.17, -- left or right held: before the piece starts to slide
	arr = 0.05, -- then, between steps
	soft = 0.08, -- down: a row at each press; held, after `das`, a row this often
	lock = 0.5, -- a piece that sits lies this long before it locks
	lock_resets = 15, -- moves that restart the lock's time, at most, per piece
	lines_per_level = 10,
	points = { 100, 300, 500, 800 }, -- for 1 to 4 rows at once, times the level
	soft_points = 1, -- for each row a piece falls with down held
	hard_points = 2, -- for each row a piece drops
	preview = true, -- the next piece shown, always seen, beside the well
	seed = nil, -- a number for the same pieces every time, for tests
}
