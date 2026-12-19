-- The seven pieces of four blocks each, in their spawn orientation: cells
-- `{ x, y }` in a box of `n` × `n`, y counted down. Their order is that of
-- the colours in the tile set (draw.py): I O T S Z J L. Each piece gets its
-- four rotations, clockwise, in `rotations[1]` to `rotations[4]`.

local SHAPES = {
	{ name = "I", n = 4, cells = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } } },
	{ name = "O", n = 2, cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } },
	{ name = "T", n = 3, cells = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
	{ name = "S", n = 3, cells = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } } },
	{ name = "Z", n = 3, cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } } },
	{ name = "J", n = 3, cells = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
	{ name = "L", n = 3, cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
}

for _, shape in SHAPES do
	shape.rotations = { shape.cells }
	for r = 2, 4 do
		local turned = {}
		for _, cell in shape.rotations[r - 1] do
			table.insert(turned, { shape.n - 1 - cell[2], cell[1] })
		end
		shape.rotations[r] = turned
	end
end

-- Where a turned piece may be pushed when it does not fit where it is, tried
-- in this order; y counted down, so -1 lifts it.
local KICKS = { { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { -2, 0 }, { 2, 0 }, { -1, -1 }, { 1, -1 } }

return { shapes = SHAPES, kicks = KICKS }
