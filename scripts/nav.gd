extends RefCounted
## Сетка проходимости и поле расстояний.
## Врагам не нужен полноценный A*: поле от игрока считается один раз на всех,
## а каждый враг просто шагает в соседнюю клетку с меньшим расстоянием.

const CELL := 32.0
const PAD := 10.0

var cols := 0
var rows := 0
var blocked := PackedByteArray()


func build(walls: Array, w: float, h: float) -> void:
	cols = int(ceil(w / CELL))
	rows = int(ceil(h / CELL))
	blocked = PackedByteArray()
	blocked.resize(cols * rows)
	for y in rows:
		for x in cols:
			var c := center(Vector2i(x, y))
			var bad := false
			for r in walls:
				if (r as Rect2).grow(PAD).has_point(c):
					bad = true
					break
			blocked[y * cols + x] = 1 if bad else 0


func center(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * CELL, (float(c.y) + 0.5) * CELL)


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows


func is_blocked(c: Vector2i) -> bool:
	if not in_bounds(c):
		return true
	return blocked[c.y * cols + c.x] == 1


func index(c: Vector2i) -> int:
	return c.y * cols + c.x


## Волна от цели по свободным клеткам. -1 = недостижимо.
func dist_field(target: Vector2) -> PackedInt32Array:
	var n := cols * rows
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var start := cell_of(target)
	if not in_bounds(start) or is_blocked(start):
		return dist
	var queue: Array = [start]
	dist[index(start)] = 0
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var d: int = dist[index(c)]
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var nc := Vector2i(c.x + dx, c.y + dy)
				if not in_bounds(nc) or is_blocked(nc):
					continue
				var ni := index(nc)
				if dist[ni] >= 0:
					continue
				dist[ni] = d + 1
				queue.append(nc)
	return dist


## Куда шагнуть из позиции, чтобы приблизиться к цели по полю.
func step_dir(field: PackedInt32Array, pos: Vector2) -> Vector2:
	if field.is_empty():
		return Vector2.ZERO
	var c := cell_of(pos)
	if not in_bounds(c):
		return Vector2.ZERO
	var best := -1
	var best_d := 1 << 30
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var nc := Vector2i(c.x + dx, c.y + dy)
			if not in_bounds(nc) or is_blocked(nc):
				continue
			var ni := index(nc)
			var d: int = field[ni]
			if d < 0:
				continue
			if dx != 0 and dy != 0:
				# не срезать угол между двумя мешками
				if field[index(Vector2i(c.x + dx, c.y))] < 0:
					continue
				if field[index(Vector2i(c.x, c.y + dy))] < 0:
					continue
			if d < best_d:
				best_d = d
				best = ni
	if best < 0:
		return Vector2.ZERO
	var target := center(Vector2i(best % cols, best / cols))
	var dir := target - pos
	if dir.length() < 1.0:
		return Vector2.ZERO
	return dir.normalized()


## Прямая видимость по клеткам: true — можно идти напрямик.
func has_los(a: Vector2, b: Vector2) -> bool:
	var dist := a.distance_to(b)
	var steps := int(ceil(dist / (CELL * 0.5)))
	if steps <= 1:
		return true
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / float(steps))
		if is_blocked(cell_of(p)):
			return false
	return true
