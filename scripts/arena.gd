extends Node2D
const UITheme := preload("res://scripts/ui_theme.gd")
## Мир: грязь, окопы, мешки, колючая проволока, дождь, тела и верёвка.

const W := 1280.0
const H := 720.0

const WALLS := [
	{"r": Rect2(0.0, 0.0, 1280.0, 30.0), "kind": "border"},
	{"r": Rect2(0.0, 690.0, 1280.0, 30.0), "kind": "border"},
	{"r": Rect2(0.0, 0.0, 30.0, 720.0), "kind": "border"},
	{"r": Rect2(1250.0, 0.0, 30.0, 720.0), "kind": "border"},
	{"r": Rect2(150.0, 196.0, 380.0, 32.0), "kind": "bags"},
	{"r": Rect2(750.0, 196.0, 380.0, 32.0), "kind": "bags"},
	{"r": Rect2(150.0, 492.0, 300.0, 32.0), "kind": "bags"},
	{"r": Rect2(830.0, 492.0, 300.0, 32.0), "kind": "bags"},
	{"r": Rect2(520.0, 306.0, 54.0, 54.0), "kind": "crate"},
	{"r": Rect2(706.0, 306.0, 54.0, 54.0), "kind": "crate"},
	{"r": Rect2(404.0, 352.0, 30.0, 128.0), "kind": "bags"},
	{"r": Rect2(846.0, 352.0, 30.0, 128.0), "kind": "bags"},
]

## Затопленные окопы (глава 4 «Дождь»): в воде шаг медленнее, пуля вязнет.
const WATER := [
	{"p": Vector2(330.0, 300.0), "r": 132.0},
	{"p": Vector2(640.0, 392.0), "r": 148.0},
	{"p": Vector2(950.0, 300.0), "r": 128.0},
	{"p": Vector2(250.0, 600.0), "r": 118.0},
	{"p": Vector2(700.0, 612.0), "r": 138.0},
	{"p": Vector2(1104.0, 520.0), "r": 106.0},
]

var game = null
## 0 — обычная арена, 1 — только земля в кэш, 2 — только стены в кэш
var bake_mode := 0
## Лобби: вместо мешков — стены и мебель казармы, а бойцы не стреляют.
var lobby_on := false
var lobby_rects: Array = []
var decals: Array = []
var mud: Array = []
var craters: Array = []
var puddles: Array = []
var planks: Array = []
var posts: Array = []
var specks: Array = []
var t := 0.0
var flash := 0.0
var marker_on := false
var marker_pos := Vector2.ZERO
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 424242
	_generate()
	if bake_mode == 0:
		_build_walls()
	queue_redraw()


func _process(delta: float) -> void:
	if bake_mode != 0:
		return
	t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 2.2)
	queue_redraw()


func _generate() -> void:
	var cols := [
		Color(0.192, 0.182, 0.162),
		Color(0.142, 0.137, 0.128),
		Color(0.216, 0.198, 0.168),
		Color(0.124, 0.120, 0.114),
	]
	var earthy := [
		Color(0.135, 0.124, 0.100, 0.70),
		Color(0.104, 0.098, 0.082, 0.75),
		Color(0.165, 0.147, 0.112, 0.58),
		Color(0.086, 0.082, 0.072, 0.80),
	]
	for i in 26:
		mud.append({
			"p": Vector2(rng.randf_range(40.0, W - 40.0), rng.randf_range(40.0, H - 40.0)),
			"r": rng.randf_range(46.0, 130.0),
			"c": earthy[i % earthy.size()],
		})
	for i in 8:
		craters.append({
			"p": Vector2(rng.randf_range(130.0, W - 130.0), rng.randf_range(120.0, H - 120.0)),
			"r": rng.randf_range(24.0, 58.0),
		})
	for i in 8:
		puddles.append({
			"p": Vector2(rng.randf_range(140.0, W - 140.0), rng.randf_range(140.0, H - 140.0)),
			"r": rng.randf_range(26.0, 58.0),
		})
	for i in 26:
		var y := rng.randf_range(38.0, 86.0) if i % 2 == 0 else rng.randf_range(636.0, 682.0)
		planks.append({
			"r": Rect2(rng.randf_range(40.0, W - 160.0), y, rng.randf_range(50.0, 130.0), 6.0),
		})
	for i in 10:
		var x := rng.randf_range(170.0, W - 170.0)
		posts.append(Vector2(x, rng.randf_range(478.0, 700.0)))
	for i in 260:
		specks.append({
			"p": Vector2(rng.randf_range(30.0, W - 30.0), rng.randf_range(30.0, H - 30.0)),
			"r": rng.randf_range(0.8, 2.4),
			"c": Color(0.21, 0.19, 0.16, 0.5) if i % 3 == 0 else Color(0.09, 0.086, 0.08, 0.55),
		})


func _build_walls() -> void:
	for w in WALLS:
		var r: Rect2 = w["r"]
		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("walls")
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		body.add_child(cs)
		body.position = r.position + r.size * 0.5
		add_child(body)


# ------------------------------------------------------------- состояния ---

func wall_rects() -> Array:
	var out: Array = []
	for w in WALLS:
		out.append(w["r"])
	return out


## Точка внутри какого-нибудь прямоугольника столкновений (стены/мебель).
func inside_walls(pos: Vector2, pad := 0.0) -> bool:
	for w in active_rects():
		var r: Rect2 = w["r"] if w is Dictionary else w
		if r.grow(pad).has_point(pos):
			return true
	return false


## Переключить столкновения на геометрию казармы: тела стен арены гаснут,
## а выталкивание считает по мебели комнаты.
func set_lobby_mode(on: bool, rects: Array = []) -> void:
	lobby_on = on
	if on and not rects.is_empty():
		lobby_rects = rects.duplicate()
	for b in get_tree().get_nodes_in_group("walls"):
		if b is StaticBody2D and is_ancestor_of(b):
			(b as StaticBody2D).collision_layer = 0 if on else 1
	queue_redraw()


## Прямоугольники, по которым сейчас выталкиваем тела: арена или казарма.
func active_rects() -> Array:
	if lobby_on and not lobby_rects.is_empty():
		return lobby_rects
	return WALLS


## Жёсткая гарантия «в мешках никого нет».
##
## move_and_slide обычно сам не пускает в стены, но позицию может перетереть
## что-то ещё: снапшот от хоста (реплика), отброс, переноска раненого, телепорт
## на старте главы, конец перелезания у верхолаза. Один такой кадр — и боец
## стоит внутри стены, а дальше «ходит сквозь». Поэтому после физики тело
## выталкивается из прямоугольников принудительно.
##
## Возвращает исправленную точку; при отсутствии пересечений — ту же самую.
func resolve_walls(pos: Vector2, radius: float) -> Vector2:
	var p := Vector2(clampf(pos.x, radius, W - radius), clampf(pos.y, radius, H - radius))
	for _pass in 3:
		var moved := false
		for w in active_rects():
			var r: Rect2 = w["r"] if w is Dictionary else w
			var closest := Vector2(
				clampf(p.x, r.position.x, r.end.x),
				clampf(p.y, r.position.y, r.end.y))
			var d: Vector2 = p - closest
			var dist: float = d.length()
			if dist > 0.0001:
				# центр снаружи: если задевает кругом — отодвигаем ровно на радиус
				if dist < radius:
					p = closest + d / dist * radius
					moved = true
				continue
			# центр внутри прямоугольника: выходим через ближайшую сторону
			var left: float = p.x - r.position.x
			var right: float = r.end.x - p.x
			var top: float = p.y - r.position.y
			var bottom: float = r.end.y - p.y
			var m: float = minf(minf(left, right), minf(top, bottom))
			if is_equal_approx(m, left):
				p.x = r.position.x - radius
			elif is_equal_approx(m, right):
				p.x = r.end.x + radius
			elif is_equal_approx(m, top):
				p.y = r.position.y - radius
			else:
				p.y = r.end.y + radius
			moved = true
		if not moved:
			break
	return p


func reset() -> void:
	decals.clear()


func set_marker(p: Vector2, on: bool) -> void:
	marker_pos = p
	marker_on = on


func add_blood(p: Vector2, dir: Vector2) -> void:
	for i in 3:
		decals.append({
			"kind": "blood",
			"p": p + Vector2(rng.randf_range(-10.0, 10.0), rng.randf_range(-8.0, 8.0)) + dir * rng.randf_range(2.0, 16.0),
			"r": rng.randf_range(3.5, 8.0),
		})
	_trim()


func add_impact(p: Vector2, _dir: Vector2) -> void:
	for i in 2:
		decals.append({
			"kind": "blood",
			"p": p + Vector2(rng.randf_range(-4.0, 4.0), rng.randf_range(-4.0, 4.0)),
			"r": rng.randf_range(1.5, 3.0),
		})
	_trim()


func add_corpse(p: Vector2, dir: Vector2) -> void:
	decals.append({"kind": "corpse", "p": p, "rot": dir.angle() + rng.randf_range(-0.35, 0.35)})
	add_blood(p, dir * 0.5)
	_trim()


func _trim() -> void:
	while decals.size() > 70:
		decals.pop_front()


# ------------------------------------------------------------ отрисовка ---

func _draw() -> void:
	if bake_mode == 1:
		_draw_ground()
		return
	if bake_mode == 2:
		for w in WALLS:
			_draw_wall(w)
		return
	_draw_decals()
	_draw_rope()

	if game != null:
		_draw_water()
		_draw_strikes()
		_draw_rings()
		_draw_beams()
		_draw_order()
		_draw_mines()

	if game != null:
		_draw_down_ring()
		_draw_scout()

	if game != null:
		_draw_enemy_mines()

	if marker_on:
		_draw_marker()

	_draw_rain()

	if flash > 0.01:
		draw_rect(Rect2(0.0, 0.0, W, H), Color(1.0, 0.96, 0.88, 0.30 * flash))
	if not lobby_on:
		_draw_vignette()


## Земля, грязь и лужи: это рисуется один раз в кэш и больше не пересчитывается.
## Земля: тёмная мокрая глина, воронки с подсвеченным краем, доски, лужи.
## Рисуется один раз в кэш; рантайм-слой (виньетка, дождь) — поверх.
func _draw_ground() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), Color(0.098, 0.095, 0.082))
	# широкие пятна грязи, чуть сплюснутые — читаются как рельеф, а не круги
	for m in mud:
		draw_set_transform(m["p"], 0.0, Vector2(1.0, 0.66))
		draw_circle(Vector2.ZERO, m["r"], m["c"])
		draw_set_transform(Vector2.ZERO)
	# воронки: тёмная чаша, светлый гребень сверху-слева, тень снизу
	for c in craters:
		var p: Vector2 = c["p"]
		var r: float = c["r"]
		draw_set_transform(p, 0.0, Vector2(1.0, 0.62))
		draw_circle(Vector2.ZERO, r, Color(0.045, 0.043, 0.038, 0.92))
		draw_circle(Vector2.ZERO, r * 0.72, Color(0.030, 0.029, 0.026, 0.95))
		draw_arc(Vector2.ZERO, r * 0.92, PI * 1.02, PI * 1.92, 26,
			Color(0.37, 0.33, 0.25, 0.60), 3.0)
		draw_arc(Vector2.ZERO, r * 0.95, PI * 0.08, PI * 0.72, 18,
			Color(0.02, 0.02, 0.02, 0.55), 3.0)
		draw_set_transform(Vector2.ZERO)
	# доски: тёмное дерево с продольной щепой
	for pl in planks:
		var r: Rect2 = pl["r"]
		draw_rect(r, Color(0.176, 0.132, 0.086, 0.85))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1.0),
			Color(0.29, 0.23, 0.15, 0.5))
		draw_line(Vector2(r.position.x + 4.0, r.position.y + 4.0),
			Vector2(r.end.x - 6.0, r.position.y + 4.0), Color(0.11, 0.085, 0.06, 0.7), 1.0)
	# столбы: тень, ствол, светлая кромка
	for p in posts:
		draw_rect(Rect2(p.x + 2.0, p.y - 16.0, 5.0, 20.0), Color(0.02, 0.02, 0.02, 0.5))
		draw_rect(Rect2(p.x, p.y - 18.0, 5.0, 20.0), Color(0.155, 0.115, 0.075))
		draw_rect(Rect2(p.x, p.y - 18.0, 2.0, 20.0), Color(0.255, 0.195, 0.125))
	# мелкий мусор
	for s in specks:
		draw_circle(s["p"], s["r"], s["c"])
	# лужи: холодная вода, блик сверху, полоса отражения
	for p in puddles:
		var pp: Vector2 = p["p"]
		var pr: float = p["r"]
		draw_set_transform(pp, 0.0, Vector2(1.0, 0.34))
		draw_circle(Vector2.ZERO, pr, Color(0.060, 0.080, 0.095, 0.92))
		draw_arc(Vector2.ZERO, pr * 0.90, PI * 1.02, PI * 1.62, 20,
			Color(0.62, 0.72, 0.78, 0.35), 2.0)
		draw_rect(Rect2(-pr * 0.55, -pr * 0.10, pr * 0.5, 2.0),
			Color(0.78, 0.66, 0.40, 0.18))
		draw_set_transform(Vector2.ZERO)

## Метки навесных ударов: кольцо сжимается к моменту попадания.
## Пока снаряд летит, из-под земли видно, куда он упадёт — уйти можно.
func _draw_strikes() -> void:
	var list: Array = game.strikes
	for s in list:
		var pos: Vector2 = s["pos"]
		var rr: float = float(s["r"])
		var total: float = maxf(0.01, float(s["total"]))
		var left: float = clampf(float(s["left"]), 0.0, total)
		var k: float = 1.0 - left / total  # 0 — только заявлено, 1 — падает
		draw_circle(pos, rr, Color(0.90, 0.28, 0.18, 0.10 + 0.16 * k))
		draw_arc(pos, rr, 0.0, TAU, 26, Color(1.0, 0.42, 0.28, 0.45 + 0.45 * k), 2.5)
		draw_arc(pos, rr * (1.0 - k) + 6.0, 0.0, TAU, 22, Color(1.0, 0.62, 0.35, 0.55), 2.0)
		# крестик, чтобы было видно центр
		var c := 9.0 + 5.0 * k
		draw_line(pos + Vector2(-c, 0.0), pos + Vector2(c, 0.0), Color(1.0, 0.78, 0.5, 0.6), 1.5)
		draw_line(pos + Vector2(0.0, -c), pos + Vector2(0.0, c), Color(1.0, 0.78, 0.5, 0.6), 1.5)


## Затопленные окопы: тёмная вода, блики и дождевые круги. Видно только в главе 4.
func _draw_water() -> void:
	if game == null or int(game.chapter) != 4:
		return
	for wi in WATER.size():
		var w: Dictionary = WATER[wi]
		var p: Vector2 = w["p"]
		var r: float = w["r"]
		# вода — не идеальный круг: три наложенных пятна с общим краем
		var a: float = float(wi) * 1.7
		draw_circle(p, r, Color(0.105, 0.135, 0.145, 0.45))
		draw_set_transform(p + Vector2(cos(a), sin(a)) * r * 0.22, 0.0, Vector2(1.0, 0.82))
		draw_circle(Vector2.ZERO, r * 0.86, Color(0.100, 0.130, 0.140, 0.42))
		draw_set_transform(p + Vector2(cos(a + 2.2), sin(a + 2.2)) * r * 0.30, 0.0, Vector2(1.0, 0.70))
		draw_circle(Vector2.ZERO, r * 0.62, Color(0.115, 0.145, 0.155, 0.40))
		draw_set_transform(Vector2.ZERO)
		# светлая кромка только с одной стороны
		draw_arc(p, r * 0.96, PI * 1.05 + a * 0.2, PI * 1.65 + a * 0.2, 24,
			Color(0.40, 0.48, 0.48, 0.30), 3.0)
		# отражение света: узкая полоса и блик
		draw_arc(p, r * 0.62, PI * 1.05, PI * 1.55, 18,
			Color(0.66, 0.76, 0.82, 0.20), 3.0)
		for i in 2:
			var k: float = float(i) / 2.0
			var rr: float = r * (0.38 + 0.48 * k)
			var a0: float = t * 0.35 + float(i) * 2.1
			draw_arc(p, rr, a0, a0 + 1.2, 14, Color(0.60, 0.72, 0.78, 0.12), 1.5)
		# капли
		for i in 3:
			var ph: float = fposmod(t * 1.5 + float(i) * 0.7, 1.0)
			var off := Vector2.from_angle(float(i) * 2.3 + p.x) * r * 0.5
			draw_circle(p + off, 1.5 + ph * 5.0, Color(0.72, 0.82, 0.88, 0.20 * (1.0 - ph)))
			draw_arc(p + off, 2.0 + ph * 9.0, 0.0, TAU, 14,
				Color(0.72, 0.82, 0.88, 0.10 * (1.0 - ph)), 1.0)

## Кольца-эхо: подсказка пунктиром, потом толстая живая полоса.
func _draw_rings() -> void:
	for ring in game.rings:
		var c: Vector2 = ring["c"]
		var t: float = float(ring["t"])
		var warn: float = maxf(0.01, float(ring["warn"]))
		if t < warn:
			var a: float = 0.22 + 0.30 * (0.5 + 0.5 * sin(t * 20.0))
			draw_arc(c, float(ring["rmin"]), 0.0, TAU, 44, Color(0.95, 0.42, 0.32, a), 1.5)
			draw_arc(c, float(ring["rmax"]), 0.0, TAU, 44, Color(0.95, 0.42, 0.32, a), 1.5)
			continue
		var r: float = float(ring["r"])
		draw_arc(c, r, 0.0, TAU, 64, Color(1.0, 0.40, 0.26, 0.18), 13.0)
		draw_arc(c, r, 0.0, TAU, 64, Color(1.0, 0.66, 0.38, 0.80), 2.5)


## Лучи «Солнца»: подсказка тонкой линией, потом яркий луч, который ходит по дуге.
func _draw_beams() -> void:
	for beam in game.beams:
		var from: Vector2 = beam["f"]
		var t: float = float(beam["t"])
		var warn: float = maxf(0.01, float(beam["warn"]))
		var half: float = float(beam["w"]) * 0.5
		var dir: Vector2 = Vector2.from_angle(float(beam["a"]))
		var far: Vector2 = from + dir * 1500.0
		if t < warn:
			var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(t * 22.0))
			draw_line(from, far, Color(1.0, 0.45, 0.30, a), 1.5)
			continue
		# сам луч: широкая мягкая полоса и яркий центр
		var side: Vector2 = dir.orthogonal() * half
		draw_line(from + side, far + side, Color(1.0, 0.35, 0.22, 0.20), 2.0)
		draw_line(from - side, far - side, Color(1.0, 0.35, 0.22, 0.20), 2.0)
		draw_line(from, far, Color(1.0, 0.45, 0.28, 0.22), half * 2.0)
		draw_line(from, far, Color(1.0, 0.72, 0.42, 0.85), 3.0)


## Круг приказа сержанта: пунктир по краю, дуга «сколько ещё жить» и шеврон.
func _draw_order() -> void:
	if game == null or float(game.order_t) <= 0.0:
		return
	var c: Vector2 = game.order_pos
	var r: float = game.order_radius()
	var k: float = game.order_life_ratio()
	var pulse: float = 0.5 + 0.5 * sin(t * 7.0)
	draw_circle(c, r, Color(0.95, 0.80, 0.32, 0.045 + 0.025 * pulse))
	var seg := 36
	for i in seg:
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = a0 + TAU / float(seg) * 0.55
		draw_arc(c, r, a0, a1, 6, Color(0.96, 0.82, 0.34, 0.45 + 0.25 * pulse), 2.0)
	draw_arc(c, r - 8.0, -PI * 0.5, -PI * 0.5 + TAU * k, 48,
		Color(0.98, 0.86, 0.42, 0.85), 2.5)
	# шеврон в центре: «здесь стоим»
	draw_line(c + Vector2(-11.0, 7.0), c + Vector2(0.0, -7.0), Color(0.98, 0.88, 0.46, 0.75), 3.0)
	draw_line(c + Vector2(11.0, 7.0), c + Vector2(0.0, -7.0), Color(0.98, 0.88, 0.46, 0.75), 3.0)


## Мины сапёра: тёмный диск, мигающий глазок и радиус взрыва в бинокль.
func _draw_mines() -> void:
	if game == null:
		return
	for m in game.mines:
		var p: Vector2 = m["pos"]
		var armed: bool = float(m["arm"]) <= 0.0
		var blink: float = 0.5 + 0.5 * sin(t * (9.0 if armed else 3.0))
		draw_circle(p, 11.0, Color(0.10, 0.12, 0.13, 0.96))
		draw_arc(p, 11.0, 0.0, TAU, 20, Color(0.52, 0.57, 0.60, 0.95), 2.0)
		draw_arc(p, 7.0, 0.0, TAU, 16, Color(0.36, 0.40, 0.42, 0.85), 1.0)
		# три рожка и мигающий глазок: мину видно с первого взгляда
		for i in 3:
			var a: float = TAU * float(i) / 3.0 + 0.4
			draw_line(p + Vector2.from_angle(a) * 10.0, p + Vector2.from_angle(a) * 15.0,
				Color(0.46, 0.44, 0.40, 0.7), 2.0)
		draw_circle(p, 3.4, Color(0.96, 0.30, 0.22, (0.35 + 0.65 * blink) if armed else 0.25))
		if game.scout_on:
			draw_arc(p, 90.0, 0.0, TAU, 30, Color(0.55, 0.86, 0.96, 0.25), 1.0)


## Упавший боец: кольцо подъёма и пунктир от медика, если тот ещё далеко.
func _draw_down_ring() -> void:
	if game == null or int(game.down_index) < 0:
		return
	var fallen = game.player_at(int(game.down_index))
	if fallen == null:
		return
	var p: Vector2 = fallen.global_position
	draw_arc(p, 34.0, 0.0, TAU, 30, Color(0.95, 0.35, 0.28, 0.55), 2.0)
	var k: float = game.raise_hold_ratio()
	if k > 0.0:
		draw_arc(p, 34.0, -PI * 0.5, -PI * 0.5 + TAU * k, 30,
			Color(0.98, 0.62, 0.34, 0.95), 4.0)
	var m_i: int = game.medic_index()
	var medic = game.player_at(m_i)
	if medic != null and not game.raise_ready():
		var a: Vector2 = medic.global_position
		var steps := 9
		for i in steps:
			if i % 2 == 1:
				continue
			var p0: Vector2 = a.lerp(p, float(i) / float(steps))
			var p1: Vector2 = a.lerp(p, float(i + 1) / float(steps))
			draw_line(p0, p1, Color(0.95, 0.55, 0.40, 0.35), 2.0)


## Бинокль: врагов видно прямо сквозь мешки — силуэты поверх всего.
func _draw_scout() -> void:
	if game == null or not game.scout_on:
		return
	for e in game.enemies:
		if not is_instance_valid(e):
			continue
		var p: Vector2 = e.global_position
		var r: float = float(e.radius) + 6.0
		draw_arc(p, r, 0.0, TAU, 22, Color(0.96, 0.92, 0.60, 0.60), 2.0)
		draw_circle(p, 3.0, Color(0.98, 0.94, 0.66, 0.85))


func _draw_decals() -> void:
	for d in decals:
		if d["kind"] == "blood":
			draw_circle(d["p"], d["r"], Color(0.20, 0.045, 0.040, 0.78))
			draw_circle(d["p"] + Vector2(2.0, 1.0), d["r"] * 0.55,
				Color(0.13, 0.026, 0.024, 0.65))
		else:
			draw_set_transform(d["p"], d["rot"], Vector2(1.0, 0.62))
			draw_circle(Vector2.ZERO, 16.0, Color(0.10, 0.093, 0.092))
			draw_circle(Vector2(6.0, -5.0), 6.0, Color(0.13, 0.12, 0.12))
			draw_arc(Vector2(6.0, -5.0), 7.5, PI, TAU, 10, Color(0.24, 0.22, 0.21), 2.5)
			draw_set_transform(Vector2.ZERO)


func _draw_rope() -> void:
	if game == null:
		return
	var ps: Array = game.players
	if ps.size() < 2:
		return
	for i in range(ps.size() - 1):
		var a = ps[i]
		var b = ps[i + 1]
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var pa: Vector2 = a.global_position
		var pb: Vector2 = b.global_position
		var d: float = pa.distance_to(pb)
		var soft: float = game.rope_soft()
		var hard: float = game.rope_hard()
		var strain: float = clampf((d - soft) / maxf(1.0, hard - soft), 0.0, 1.0)
		if game.rope_broken_t > 0.0:
			# порванная верёвка: два обрывка, натянутых каждый к своему
			var mid := pa.lerp(pb, 0.5)
			draw_line(pa, pa.lerp(mid, 0.45), Color(0.52, 0.12, 0.10, 0.95), 2.8)
			draw_line(pb, pb.lerp(mid, 0.45), Color(0.52, 0.12, 0.10, 0.95), 2.8)
			continue
		var col := Color(0.74, 0.67, 0.52).lerp(Color(0.96, 0.36, 0.24), strain)
		var sag: float = maxf(0.0, 16.0 - d * 0.03) * (1.0 - strain)
		var pts := PackedVector2Array()
		var n := 12
		for k in n:
			var f := float(k) / float(n - 1)
			var p := pa.lerp(pb, f)
			p.y += sin(f * PI) * sag
			pts.append(p)
		draw_polyline(pts, Color(0.02, 0.02, 0.02, 0.65), 5.0, true)
		draw_polyline(pts, col, 2.6, true)


func _draw_wall(w: Dictionary) -> void:
	var r: Rect2 = w["r"]
	var kind: String = w["kind"]
	if kind == "border":
		# тёмный бруствер: глубокая тень, кромка земли, колючая проволока
		draw_rect(r, Color(0.062, 0.061, 0.054))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.0),
			Color(0.128, 0.122, 0.100))
		draw_rect(Rect2(r.position.x, r.position.y + 5.0, r.size.x, 6.0),
			Color(0.088, 0.084, 0.068))
		if r.size.x > 600.0:
			var y: float = r.position.y + 20.0 if r.position.y < 40.0 else r.position.y + 14.0
			var x: float = r.position.x + 10.0
			# столбики и два ряда проволоки
			while x < r.position.x + r.size.x - 10.0:
				draw_rect(Rect2(x, y - 9.0, 2.0, 16.0), Color(0.20, 0.19, 0.165))
				x += 22.0
			x = r.position.x + 10.0
			while x < r.position.x + r.size.x - 26.0:
				draw_line(Vector2(x, y - 6.0), Vector2(x + 22.0, y - 6.0),
					Color(0.28, 0.27, 0.245, 0.85), 1.0)
				draw_line(Vector2(x, y + 2.0), Vector2(x + 22.0, y + 2.0),
					Color(0.24, 0.23, 0.21, 0.85), 1.0)
				draw_line(Vector2(x + 11.0, y - 8.0), Vector2(x + 11.0, y + 5.0),
					Color(0.28, 0.27, 0.245, 0.8), 1.0)
				x += 22.0
	elif kind == "crate":
		var body := Color(0.305, 0.225, 0.140)
		draw_rect(r.grow(3.0), Color(0.02, 0.02, 0.02, 0.6))
		draw_rect(r, body)
		# тёмная металлическая кромка
		draw_rect(r, Color(0.10, 0.10, 0.095), false, 2.0)
		for i in 3:
			var yy := r.position.y + 10.0 + float(i) * 13.0
			draw_line(Vector2(r.position.x + 3.0, yy), Vector2(r.end.x - 3.0, yy),
				Color(0.21, 0.15, 0.09, 0.8), 1.0)
			draw_line(Vector2(r.position.x + 3.0, yy + 1.5), Vector2(r.end.x - 3.0, yy + 1.5),
				Color(0.37, 0.28, 0.18, 0.45), 1.0)
		draw_line(Vector2(r.position.x + 6.0, r.position.y + 6.0),
			Vector2(r.end.x - 6.0, r.end.y - 6.0), Color(0.14, 0.10, 0.06, 0.55), 1.5)
		draw_rect(Rect2(r.position.x + 7.0, r.position.y + 6.0, 13.0, 7.0),
			Color(0.50, 0.40, 0.21, 0.55))
		draw_string(UITheme.mono(8), Vector2(r.position.x + 9.0, r.position.y + 13.0),
			"7", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.10, 0.09, 0.06, 0.9))
	else:
		_draw_sandbags(r)

func _draw_sandbags(r: Rect2) -> void:
	var vertical: bool = r.size.y > r.size.x
	var length: float = r.size.y if vertical else r.size.x
	var thick: float = r.size.x if vertical else r.size.y
	var rows := 2 if thick > 40.0 else 1
	var body := Color(0.408, 0.372, 0.278)
	draw_rect(Rect2(r.position.x, r.end.y - 4.0, r.size.x, 6.0),
		Color(0.02, 0.02, 0.02, 0.45))
	draw_rect(r, body)
	# мягкий объём: светлая верхняя треть, тёмный низ
	if vertical:
		draw_rect(Rect2(r.position.x, r.position.y, 5.0, r.size.y), body.lightened(0.22))
		draw_rect(Rect2(r.end.x - 7.0, r.position.y, 7.0, r.size.y), body.darkened(0.38))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.0), body.lightened(0.12))
	else:
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.0), body.lightened(0.22))
		draw_rect(Rect2(r.position.x, r.end.y - 7.0, r.size.x, 7.0), body.darkened(0.38))
		draw_rect(Rect2(r.position.x, r.position.y, 5.0, r.size.y), body.lightened(0.10))
	# мешки: дуги сверху с подсветкой и тень между рядами
	var rad: float = minf(14.0, thick * 0.36)
	var k := 0
	while 16.0 + float(k) * 30.0 < length - 8.0:
		var p: float = 16.0 + float(k) * 30.0
		if vertical:
			var x0 := r.position.x + thick * 0.5
			draw_arc(Vector2(x0, r.position.y + p), rad, PI * 0.70, PI * 1.30, 10,
				body.lightened(0.16), 2.0)
			draw_arc(Vector2(x0, r.position.y + p), rad * 0.92, PI * 1.25, PI * 1.75, 8,
				body.darkened(0.30), 1.5)
		else:
			var y0 := r.position.y + 5.0
			draw_arc(Vector2(r.position.x + p, y0), rad, PI * 1.20, PI * 1.80, 10,
				body.lightened(0.16), 2.0)
			draw_arc(Vector2(r.position.x + p, y0), rad * 0.70, PI * 1.60, PI * 2.00, 6,
				body.darkened(0.16), 1.0)
		k += 1
	# швы между рядами
	var lane: float = thick / float(rows)
	for row in rows:
		var off: float = float(row) * lane
		var t2: float = 12.0 + (0.0 if row % 2 == 0 else 13.0)
		while t2 < length - 8.0:
			if vertical:
				draw_line(Vector2(r.position.x + off + 3.0, r.position.y + t2),
					Vector2(r.position.x + off + lane - 3.0, r.position.y + t2),
					body.darkened(0.22), 2.0)
			else:
				draw_line(Vector2(r.position.x + t2, r.position.y + off + 3.0),
					Vector2(r.position.x + t2, r.position.y + off + lane - 3.0),
					body.darkened(0.34), 2.0)
			t2 += 26.0
	if rows > 1:
		if vertical:
			draw_line(Vector2(r.position.x + lane, r.position.y + 5.0),
				Vector2(r.position.x + lane, r.end.y - 5.0), body.darkened(0.18), 2.0)
		else:
			draw_line(Vector2(r.position.x + 5.0, r.position.y + lane),
				Vector2(r.end.x - 5.0, r.position.y + lane), body.darkened(0.26), 2.0)

## Вражеские мины (глава 5): видно только раскрытые — их нашёл сапёр или
## подсветил бинокль. Остальные лежат в земле и ждут.
func _draw_enemy_mines() -> void:
	if game == null or not game.field_on:
		return
	for m in game.enemy_mines:
		if not m["show"]:
			continue
		var p: Vector2 = m["pos"]
		var pulse: float = 0.5 + 0.5 * sin(t * 6.0 + p.x * 0.05)
		draw_circle(p, 11.0, Color(0.10, 0.09, 0.07, 0.92))
		draw_arc(p, 11.0, 0.0, TAU, 20, Color(0.76, 0.32, 0.20, 0.95), 2.0)
		for i in 4:
			var a: float = TAU * float(i) / 4.0 + 0.4
			draw_line(p + Vector2.from_angle(a) * 10.0, p + Vector2.from_angle(a) * 15.0,
				Color(0.76, 0.36, 0.22, 0.75), 2.0)
		draw_circle(p, 3.2, Color(0.96, 0.32, 0.22, 0.35 + 0.6 * pulse))
		draw_arc(p, 70.0, 0.0, TAU, 26, Color(0.95, 0.35, 0.25, 0.08 + 0.10 * pulse), 1.5)


func _draw_marker() -> void:
	var pulse: float = 0.5 + 0.5 * sin(t * 2.6)
	draw_circle(marker_pos, 64.0, Color(0.94, 0.72, 0.36, 0.05 + pulse * 0.03))
	draw_circle(marker_pos, 38.0, Color(0.94, 0.72, 0.36, 0.07 + pulse * 0.04))
	draw_circle(marker_pos, 20.0, Color(0.96, 0.80, 0.48, 0.10 + pulse * 0.05))
	draw_arc(marker_pos, 26.0, 0.0, TAU, 40, Color(0.94, 0.78, 0.46, 0.60), 2.0, true)
	# обрезанная верёвка на земле
	draw_line(marker_pos + Vector2(-30.0, 8.0), marker_pos + Vector2(-8.0, -2.0), Color(0.62, 0.55, 0.42), 3.0)
	draw_line(marker_pos + Vector2(8.0, 3.0), marker_pos + Vector2(30.0, -7.0), Color(0.62, 0.55, 0.42), 3.0)
	# метка сверху
	var top := marker_pos + Vector2(0.0, -40.0 - pulse * 3.0)
	draw_colored_polygon(PackedVector2Array([
		top + Vector2(0.0, -9.0), top + Vector2(8.0, 0.0), top + Vector2(0.0, 9.0), top + Vector2(-8.0, 0.0),
	]), Color(0.96, 0.90, 0.68, 0.85))


## Дождь тремя слоями: редкие длинные струи, средний слой и быстрая морось.
## Раньше было 100 одинаковых линий — теперь глубина без лишней цены.
func _draw_rain() -> void:
	for i in 46:
		var speed: float = 540.0 + float(i % 5) * 30.0
		var y: float = fposmod(float(i) * 151.0 + t * speed, H + 80.0) - 40.0
		var x: float = fposmod(float(i) * 197.3 + y * 0.20, W + 120.0) - 60.0
		draw_line(Vector2(x, y), Vector2(x + 5.0, y + 22.0),
			Color(0.70, 0.76, 0.82, 0.10), 1.0)
	for i in 52:
		var speed: float = 720.0 + float(i % 7) * 55.0
		var y: float = fposmod(float(i) * 113.0 + t * speed, H + 70.0) - 35.0
		var x: float = fposmod(float(i) * 167.7 + y * 0.18, W + 100.0) - 50.0
		draw_line(Vector2(x, y), Vector2(x + 3.0, y + 13.0),
			Color(0.74, 0.79, 0.85, 0.14), 1.0)
	for i in 26:
		var speed: float = 980.0 + float(i % 4) * 70.0
		var y: float = fposmod(float(i) * 233.0 + t * speed, H + 60.0) - 30.0
		var x: float = fposmod(float(i) * 271.1 + y * 0.22, W + 90.0) - 45.0
		draw_line(Vector2(x, y), Vector2(x + 2.0, y + 9.0),
			Color(0.80, 0.85, 0.90, 0.18), 1.0)



## Виньетка рантайма: затемняет кромки кадра и низ, центр боя остаётся
## читаемым. Рисуется поверх мира, но под HUD.
func _draw_vignette() -> void:
	for i in 18:
		var k: float = float(i) / 18.0
		var a: float = 0.20 * (1.0 - k) * (1.0 - k)
		var inset: float = float(i) * 4.0
		draw_rect(Rect2(inset, inset, W - inset * 2.0, H - inset * 2.0),
			Color(0.0, 0.0, 0.0, a), false, 8.0)
	draw_rect(Rect2(0.0, 640.0, W, 80.0), Color(0.02, 0.025, 0.03, 0.10))
	draw_rect(Rect2(0.0, 0.0, W, 26.0), Color(0.02, 0.025, 0.03, 0.14))
