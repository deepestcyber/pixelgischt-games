-- Texils: pieces of four blocks fall into a well, upright in the middle of
-- the display, and rows filled go. All of it lies in the dark: the well is a
-- map of tiles, the falling piece four dark sprites. A lantern falls with the
-- piece. When the piece lands its lantern stays in it at half the strength,
-- is halved again when the next piece lands and goes out when the one after
-- lands; so the falling piece and the two landed last give light, and what
-- they lit stays on the display until the fog takes it.
--
-- The score, and the next piece, are drawn whole beside the well, always
-- seen.
--
-- Controls: "left" and "right" move the piece, held they slide it; "rotate"
-- and "rotate_ccw" turn it; "down" held lets it fall fast; "drop" drops it.

local rules = require("./rules")
local pieces = require("./pieces")

local SHAPES, KICKS = pieces.shapes, pieces.kicks
local COLUMNS, ROWS = rules.columns, rules.rows
-- Frames of the tiles beyond the pieces' colours (0 to 6).
local WALL, BACK, CLEARED = 7, 8, 9
-- Layers, bottom up.
local PIECE, PREVIEW, SCORE = 1, 2, 3
local SCORE_DIGITS = 6

-- The well with its walls is COLUMNS + 2 blocks wide and ROWS + 1 high; the
-- score and the preview beside it take about as much again on each side.
-- The scale is the largest at which that fits.
local SCALE = 0
for k = 6, 1, -1 do
	local block = pg.images["tiles_" .. k].width
	local digit = pg.images["digits_" .. k].width
	if (ROWS + 1) * block <= pg.height and (COLUMNS + 4) * block + 2 * SCORE_DIGITS * digit <= pg.width then
		SCALE = k
		break
	end
end
assert(SCALE > 0, "the display is too small for the well")
local TILES, DIGITS = "tiles_" .. SCALE, "digits_" .. SCALE
local N = pg.images[TILES].width
local DIGIT = pg.images[DIGITS]

-- Where the well lies, in cells of the map from the display's top left: its
-- left wall in column LEFT, its top row in row TOP; the inside's top left
-- cell at OX, OY.
local MAP_COLUMNS, MAP_ROWS = pg.width // N, pg.height // N
local LEFT = (MAP_COLUMNS - (COLUMNS + 2)) // 2
local TOP = (MAP_ROWS - (ROWS + 1)) // 2
local OX, OY = LEFT + 1, TOP

local map
-- The inside of the well, row by row from the top: -1 for empty, else the
-- colour's frame.
local board = {}
local bag = {}
local current -- the falling piece: kind, rot, x, y, sprites, lantern
local upcoming -- the kind of the next piece
local preview = {}
-- Lanterns of the pieces that landed last: lantern, age (pieces landed since),
-- x and y in pixels.
local landed = {}
local score, lines, level = 0, 0, 1
local score_sprites = {}
local shown_score = ""

local held = { left = false, right = false, down = false }
local slide = { dir = 0, wait = 0 }
local down_wait = 0 -- while down is held: seconds to its next step
local fall = 0 -- seconds gathered toward the next step down
local lock = { time = 0, resets = 0 }
local clearing -- rows cleared, lit before they go: rows, left (seconds)
local finished = false
local last = 0

local function cell(c, r)
	return board[r * COLUMNS + c + 1]
end

-- Whether a piece of `kind` turned `rot` fits with its box at `x`, `y`.
-- Above the well is free, so a piece may turn there.
local function fits(kind, rot, x, y)
	for _, offset in SHAPES[kind].rotations[rot] do
		local c, r = x + offset[1], y + offset[2]
		if c < 0 or c >= COLUMNS or r >= ROWS then
			return false
		end
		if r >= 0 and cell(c, r) ~= -1 then
			return false
		end
	end
	return true
end

-- The middle of a piece, in pixels.
local function middle(kind, rot, x, y)
	local sx, sy = 0, 0
	for _, offset in SHAPES[kind].rotations[rot] do
		sx += offset[1]
		sy += offset[2]
	end
	return (OX + x + sx / 4 + 0.5) * N, (OY + y + sy / 4 + 0.5) * N
end

-- Moves the falling piece's sprites and lantern to where it is.
local function place()
	local p = current
	for i, offset in SHAPES[p.kind].rotations[p.rot] do
		p.sprites[i]:move((OX + p.x + offset[1]) * N, (OY + p.y + offset[2]) * N)
	end
	local mx, my = middle(p.kind, p.rot, p.x, p.y)
	p.lantern:move(mx, my)
end

-- The next kind from a bag of all seven, shuffled, refilled when empty.
local function draw_kind()
	if #bag == 0 then
		for kind = 1, #SHAPES do
			table.insert(bag, kind)
		end
		for i = #bag, 2, -1 do
			local j = math.random(i)
			bag[i], bag[j] = bag[j], bag[i]
		end
	end
	return table.remove(bag)
end

local function show_preview()
	if not rules.preview then
		return
	end
	local shape = SHAPES[upcoming]
	-- In a box of 4 × 4 blocks, one block right of the well, two below its top.
	local bx, by = (LEFT + COLUMNS + 3) * N, (TOP + 2) * N
	local dx = (4 - shape.n) * N // 2
	for i, offset in shape.rotations[1] do
		local x, y = bx + dx + offset[1] * N, by + offset[2] * N
		if preview[i] then
			preview[i]:frame(upcoming - 1)
			preview[i]:move(x, y)
		else
			preview[i] = pg.sprite({ image = TILES, frame = upcoming - 1, layer = PREVIEW, x = x, y = y })
		end
	end
end

local function show_score()
	local text = string.format("%0" .. SCORE_DIGITS .. "d", math.min(score, 10 ^ SCORE_DIGITS - 1))
	if text ~= shown_score then
		for i = 1, SCORE_DIGITS do
			local c = string.sub(text, i, i)
			if string.sub(shown_score, i, i) ~= c then
				score_sprites[i]:frame(tonumber(c))
			end
		end
		shown_score = text
	end
	pg.set({ score = score, lines = lines, level = level })
end

-- Seconds a piece takes to fall a row at `level`.
local function gravity()
	return math.max(0.01, (0.8 - (level - 1) * 0.007) ^ (level - 1))
end

local function over()
	finished = true
	pg.over({
		text = "Score " .. score,
		list = {
			{ text = "Lines " .. lines },
			{ text = "Level " .. level },
		},
	})
end

local function spawn()
	local kind = upcoming
	upcoming = draw_kind()
	show_preview()
	local shape = SHAPES[kind]
	local x = (COLUMNS - shape.n) // 2
	-- The I lies in the second row of its box: lift it into the top row.
	local y = if shape.name == "I" then -1 else 0
	current = { kind = kind, rot = 1, x = x, y = y, sprites = {} }
	for i = 1, 4 do
		current.sprites[i] = pg.sprite({ image = TILES, frame = kind - 1, layer = PIECE, dark = true })
	end
	local mx, my = middle(kind, 1, x, y)
	current.lantern = pg.lantern({
		x = mx,
		y = my,
		spread = rules.light.spread * N,
		strength = rules.light.strength,
	})
	place()
	fall, lock.time, lock.resets = 0, 0, 0
	down_wait = rules.das
	if not fits(kind, 1, x, y) then
		over()
	end
end

local function redraw_board()
	for r = 0, ROWS - 1 do
		for c = 0, COLUMNS - 1 do
			local v = cell(c, r)
			map:set(OX + c, OY + r, if v == -1 then BACK else v)
		end
	end
end

-- The full rows, top first.
local function full_rows()
	local full = {}
	for r = 0, ROWS - 1 do
		local complete = true
		for c = 0, COLUMNS - 1 do
			if cell(c, r) == -1 then
				complete = false
				break
			end
		end
		if complete then
			table.insert(full, r)
		end
	end
	return full
end

-- Takes out the rows `full` and lets those above fall.
local function remove_rows(full)
	local kept = {}
	local gone = {}
	for _, r in full do
		gone[r] = true
	end
	for r = ROWS - 1, 0, -1 do
		if not gone[r] then
			table.insert(kept, r)
		end
	end
	local new = table.create(ROWS * COLUMNS, -1)
	for i, r in kept do
		local to = ROWS - i
		for c = 0, COLUMNS - 1 do
			new[to * COLUMNS + c + 1] = cell(c, r)
		end
	end
	board = new
	redraw_board()
end

-- The landed pieces' lanterns age by one: each halves, the oldest goes out.
local function age_lanterns()
	for i = #landed, 1, -1 do
		local l = landed[i]
		l.age += 1
		if l.age > rules.landed then
			l.lantern:remove()
			table.remove(landed, i)
		else
			l.lantern:strength(rules.light.strength / 2 ^ l.age)
		end
	end
end

-- Lanterns above rows cleared fall with what they light.
local function lower_lanterns(full)
	for _, l in landed do
		local below = 0
		for _, r in full do
			if (OY + r) * N > l.y then
				below += 1
			end
		end
		if below > 0 then
			l.y += below * N
			l.lantern:move(l.x, l.y)
		end
	end
end

local function lock_piece()
	local p = current
	local above = false
	for i, offset in SHAPES[p.kind].rotations[p.rot] do
		local c, r = p.x + offset[1], p.y + offset[2]
		if r < 0 then
			above = true
		else
			board[r * COLUMNS + c + 1] = p.kind - 1
			map:set(OX + c, OY + r, p.kind - 1)
		end
		p.sprites[i]:remove()
	end
	local mx, my = middle(p.kind, p.rot, p.x, p.y)
	table.insert(landed, { lantern = p.lantern, age = 0, x = mx, y = my })
	age_lanterns()
	current = nil
	if above then
		show_score()
		over()
		return
	end

	-- Full rows turn white and are lit for a moment before they go; the next
	-- piece comes after them (see `tick`).
	local full = full_rows()
	if #full > 0 then
		for _, r in full do
			for c = 0, COLUMNS - 1 do
				map:set(OX + c, OY + r, CLEARED)
			end
			local flash = pg.lantern({
				x = (OX + COLUMNS / 2) * N,
				y = (OY + r + 0.5) * N,
				spread = rules.flash.spread * N,
				strength = rules.flash.strength,
			})
			flash:expire(rules.flash.time)
		end
		score += rules.points[math.min(#full, #rules.points)] * level
		lines += #full
		level = math.max(level, (pg.settings.level or 1) + lines // rules.lines_per_level)
		clearing = { rows = full, left = rules.flash.time }
		show_score()
		return
	end
	show_score()
	spawn()
end

-- The rows lit as cleared go, and the next piece comes.
local function cleared()
	remove_rows(clearing.rows)
	lower_lanterns(clearing.rows)
	clearing = nil
	spawn()
end

-- Moves the falling piece by `dx`, `dy` if it fits there; says whether it did.
local function shift(dx, dy)
	local p = current
	if not fits(p.kind, p.rot, p.x + dx, p.y + dy) then
		return false
	end
	p.x += dx
	p.y += dy
	place()
	return true
end

-- A move or turn of a piece that sits restarts the time until it locks, a
-- few times.
local function moved()
	if lock.time > 0 and lock.resets < rules.lock_resets then
		lock.time = 0
		lock.resets += 1
	end
end

local function rotate(by)
	local p = current
	local rot = (p.rot - 1 + by) % 4 + 1
	for _, kick in KICKS do
		if fits(p.kind, rot, p.x + kick[1], p.y + kick[2]) then
			p.rot = rot
			p.x += kick[1]
			p.y += kick[2]
			place()
			moved()
			return
		end
	end
end

local function hard_drop()
	local rows = 0
	while shift(0, 1) do
		rows += 1
	end
	score += rows * rules.hard_points
	lock_piece()
end

local function sideways(dir)
	if shift(dir, 0) then
		moved()
	end
end

-- One row down for down pressed or held, if it fits there.
local function soft_step()
	if shift(0, 1) then
		fall = 0
		score += rules.soft_points
		show_score()
	end
end

local function press(control)
	if control == "left" or control == "right" then
		local dir = if control == "left" then -1 else 1
		held[control] = true
		slide.dir, slide.wait = dir, rules.das
		if current then
			sideways(dir)
		end
	elseif control == "down" then
		held.down = true
		down_wait = rules.das
		if current then
			soft_step()
		end
	elseif not current then
		return
	elseif control == "rotate" then
		rotate(1)
	elseif control == "rotate_ccw" then
		rotate(-1)
	elseif control == "drop" then
		hard_drop()
	end
end

local function release(control)
	if control == "left" or control == "right" then
		held[control] = false
		local other = if control == "left" then "right" else "left"
		if held[other] then
			slide.dir, slide.wait = if other == "left" then -1 else 1, rules.das
		else
			slide.dir = 0
		end
	elseif control == "down" then
		held.down = false
	end
end

local function start()
	if rules.seed then
		math.randomseed(rules.seed)
	end
	level = pg.settings.level or 1
	board = table.create(ROWS * COLUMNS, -1)

	-- Outside the well nothing; its walls and floor of stone, its inside the
	-- empty back.
	local cells = table.create(MAP_COLUMNS * MAP_ROWS, -1)
	for r = TOP, TOP + ROWS do
		for c = LEFT, LEFT + COLUMNS + 1 do
			local wall = r == TOP + ROWS or c == LEFT or c == LEFT + COLUMNS + 1
			cells[r * MAP_COLUMNS + c + 1] = if wall then WALL else BACK
		end
	end
	map = pg.map({ image = TILES, columns = MAP_COLUMNS, rows = MAP_ROWS, cells = cells })

	-- The score left of the well, its last digit a block from the wall.
	local sx = LEFT * N - N - SCORE_DIGITS * DIGIT.width
	local sy = (TOP + 2) * N
	for i = 1, SCORE_DIGITS do
		score_sprites[i] = pg.sprite({
			image = DIGITS,
			frame = 0,
			layer = SCORE,
			x = sx + (i - 1) * DIGIT.width,
			y = sy,
		})
	end
	shown_score = string.rep("0", SCORE_DIGITS)
	show_score()

	upcoming = draw_kind()
	spawn()
end

local function tick(input)
	local now = pg.time()
	local dt = now - last
	last = now
	if finished then
		return
	end
	for _, event in input do
		if event.value ~= 0 then
			press(event.control)
		else
			release(event.control)
		end
		if finished then
			return
		end
	end

	if clearing then
		clearing.left -= dt
		if clearing.left <= 0 then
			cleared()
		end
		return
	end

	if slide.dir ~= 0 then
		slide.wait -= dt
		while slide.wait <= 0 do
			sideways(slide.dir)
			slide.wait += rules.arr
		end
	end
	if held.down then
		down_wait -= dt
		while down_wait <= 0 do
			soft_step()
			down_wait += rules.soft
		end
	end

	if fits(current.kind, current.rot, current.x, current.y + 1) then
		lock.time = 0
		fall += dt
		local step = gravity()
		local steps = 0
		while fall >= step and steps < ROWS do
			fall -= step
			steps += 1
			if not shift(0, 1) then
				fall = 0
				break
			end
		end
	else
		fall = 0
		lock.time += dt
		if lock.time >= rules.lock then
			lock_piece()
		end
	end
end

return { start = start, tick = tick }
