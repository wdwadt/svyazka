extends Node2D
const L10N := preload("res://scripts/i18n.gd")
const UITheme := preload("res://scripts/ui_theme.gd")
## Казарма: комната лобби, где отряд стоит до боя.
##
## Хост у левой стены крутит настройки, остальные видят только адрес и состав
## справа — как в Among Us, но по-нашему: койки, буржуйка, стол с картой.
## Бойцы тут ходят (без стрельбы и без верёвки), поэтому у комнаты своя,
## маленькая геометрия столкновений.
##
## Всё рисуется кодом, как и остальная игра: ни одного внешнего ассета.

const ROOM := Rect2(36.0, 84.0, 1208.0, 604.0)
const WALL := 22.0

## Геометрия лобби: стены и мебель. Формат как у арены — {"r": Rect2, "kind"}.
const BLOCKS := [
	# стены комнаты
	{"r": Rect2(36.0, 84.0, 1208.0, WALL), "kind": "wall"},
	{"r": Rect2(36.0, 666.0, 1208.0, WALL), "kind": "wall"},
	{"r": Rect2(36.0, 84.0, WALL, 604.0), "kind": "wall"},
	{"r": Rect2(1222.0, 84.0, WALL, 604.0), "kind": "wall"},
	# печка-буржуйка
	{"r": Rect2(372.0, 466.0, 96.0, 96.0), "kind": "stove"},
	# стол посередине комнаты
	{"r": Rect2(470.0, 318.0, 340.0, 104.0), "kind": "table"},
	# койки по низу: четыре места, по одеялу на бойца
	{"r": Rect2(400.0, 560.0, 220.0, 76.0), "kind": "bunk"},
	{"r": Rect2(640.0, 560.0, 220.0, 76.0), "kind": "bunk"},
	# ящики
	{"r": Rect2(806.0, 434.0, 88.0, 120.0), "kind": "crate"},
	# пирамида с винтовками
	{"r": Rect2(404.0, 104.0, 190.0, 34.0), "kind": "rack"},
]

## Где встают бойцы: двое над столом, двое под ним.
const SPAWN := [
	Vector2(468.0, 246.0),
	Vector2(700.0, 246.0),
	Vector2(560.0, 506.0),
	Vector2(744.0, 506.0),
]

const COLORS := [
	Color(0.95, 0.83, 0.35),
	Color(0.38, 0.66, 0.92),
	Color(0.88, 0.36, 0.32),
	Color(0.52, 0.80, 0.44),
]

var t := 0.0
var light_tex: Texture2D = null
var lamp_light: PointLight2D = null
var stove_light: PointLight2D = null
var window_light: PointLight2D = null


func rects() -> Array:
	var out: Array = []
	for b in BLOCKS:
		out.append(b["r"])
	return out


func spawn_points() -> Array:
	return SPAWN


func reset() -> void:
	t = 0.0


func _ready() -> void:
	light_tex = _make_light_tex()
	lamp_light = _light(Vector2(640.0, 250.0), Color(1.0, 0.84, 0.58), 0.80, 2.8)
	stove_light = _light(Vector2(420.0, 512.0), Color(1.0, 0.50, 0.16), 0.62, 1.7)
	window_light = _light(Vector2(640.0, 118.0), Color(0.52, 0.66, 1.0), 0.30, 1.8)
	queue_redraw()


func _light(pos: Vector2, col: Color, energy: float, sc: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = light_tex
	l.position = pos
	l.color = col
	l.energy = energy
	l.texture_scale = sc
	l.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(l)
	return l


func _make_light_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	return tex


func _process(delta: float) -> void:
	t += delta
	if lamp_light != null:
		lamp_light.energy = 0.78 + 0.05 * sin(t * 7.0) + 0.02 * sin(t * 23.0)
	if stove_light != null:
		stove_light.energy = 0.58 + 0.14 * sin(t * 9.0) + 0.07 * sin(t * 27.0)
	queue_redraw()


# ------------------------------------------------------------- отрисовка ---

func _draw() -> void:
	_draw_walls()
	_draw_window()
	_draw_rack()
	_draw_poster()
	_draw_bunks()
	_draw_crates()
	_draw_stove()
	_draw_table()
	_draw_lamp()
	_draw_props()
	_draw_smoke()
	_draw_dust()


## Мелочи, из которых комната становится жилой: коврик, сапоги, ведро,
## каска на столе, бляха на стене.
func _draw_props() -> void:
	# каска на столе
	draw_circle(Vector2(780.0, 352.0), 11.0, Color(0.30, 0.32, 0.26))
	draw_circle(Vector2(780.0, 352.0), 7.0, Color(0.22, 0.24, 0.20))
	# сапоги у коек
	for i in 2:
		var x := 392.0 + float(i) * 16.0
		draw_rect(Rect2(x, 520.0, 11.0, 26.0), Color(0.135, 0.110, 0.085))
		draw_rect(Rect2(x, 540.0, 16.0, 8.0), Color(0.105, 0.086, 0.066))
	# ведро у печки
	draw_rect(Rect2(486.0, 492.0, 20.0, 26.0), Color(0.245, 0.235, 0.215))
	draw_rect(Rect2(486.0, 492.0, 20.0, 4.0), Color(0.315, 0.305, 0.280))
	# бляха на стене справа от окна
	draw_rect(Rect2(726.0, 112.0, 46.0, 30.0), Color(0.42, 0.36, 0.24))
	draw_rect(Rect2(726.0, 112.0, 46.0, 30.0), Color(0.60, 0.50, 0.30), false, 2.0)
	draw_string( UITheme.font(16) , Vector2(726.0, 132.0), "7", HORIZONTAL_ALIGNMENT_CENTER,
		46.0, 16, Color(0.16, 0.13, 0.08))


## Пол и стены. Фон заливаем целиком: казарма закрывает арену, а не висит над ней.
func _draw_walls() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.030, 0.028, 0.026))
	var floor := Rect2(ROOM.position.x + WALL, ROOM.position.y + WALL,
		ROOM.size.x - WALL * 2.0, ROOM.size.y - WALL * 2.0)
	draw_rect(floor, Color(0.135, 0.104, 0.074))
	var y := floor.position.y
	var row := 0
	while y < floor.end.y:
		draw_rect(Rect2(floor.position.x, y, floor.size.x, 1.0), Color(0.15, 0.113, 0.080, 0.55))
		if row % 2 == 0:
			draw_rect(Rect2(floor.position.x, y + 1.0, floor.size.x, 9.0),
				Color(0.185, 0.142, 0.100, 0.30))
		y += 38.0
		row += 1
	var x := floor.position.x + 96.0
	while x < floor.end.x:
		draw_line(Vector2(x, floor.position.y), Vector2(x, floor.end.y),
			Color(0.085, 0.062, 0.044, 0.35), 1.0)
		x += 152.0
	var wall_col := Color(0.098, 0.104, 0.088)
	draw_rect(Rect2(ROOM.position, Vector2(ROOM.size.x, WALL)), wall_col)
	draw_rect(Rect2(ROOM.position.x, ROOM.end.y - WALL, ROOM.size.x, WALL), wall_col.darkened(0.15))
	draw_rect(Rect2(ROOM.position.x, ROOM.position.y, WALL, ROOM.size.y), wall_col.darkened(0.12))
	draw_rect(Rect2(ROOM.end.x - WALL, ROOM.position.y, WALL, ROOM.size.y), wall_col.darkened(0.12))
	# вагонка по низу стены
	draw_rect(Rect2(ROOM.position.x + WALL, ROOM.position.y + WALL,
		ROOM.size.x - WALL * 2.0, 24.0), Color(0.072, 0.076, 0.065))
	var px := ROOM.position.x + WALL
	while px < ROOM.end.x - WALL:
		draw_line(Vector2(px, ROOM.position.y + WALL), Vector2(px, ROOM.position.y + WALL + 24.0),
			Color(0.055, 0.059, 0.050, 0.9), 1.0)
		px += 34.0
	draw_rect(Rect2(floor.position.x, floor.position.y, floor.size.x, 10.0),
		Color(0.0, 0.0, 0.0, 0.22))
	# тень по краям комнаты: свет остаётся пятнами, а не заливает всё
	for i in 4:
		var a := 0.16 + float(i) * 0.06
		var inset := float(i) * 22.0
		draw_rect(Rect2(floor.position.x + inset, floor.position.y + inset,
			floor.size.x - inset * 2.0, 14.0), Color(0.0, 0.0, 0.0, a * 0.5))
		draw_rect(Rect2(floor.position.x + inset, floor.end.y - inset - 14.0,
			floor.size.x - inset * 2.0, 14.0), Color(0.0, 0.0, 0.0, a * 0.5))


func _draw_window() -> void:
	var r := Rect2(566.0, 90.0, 148.0, 56.0)
	draw_rect(r.grow(6.0), Color(0.072, 0.076, 0.068))
	draw_rect(r, Color(0.095, 0.162, 0.230))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 16.0), Color(0.050, 0.080, 0.138))
	draw_circle(Vector2(r.position.x + 108.0, r.position.y + 13.0), 6.0,
		Color(0.86, 0.88, 0.78, 0.85))
	for i in 13:
		var p := float(int(t * 46.0 + float(i) * 7.3) % 56)
		var sx := r.position.x + 7.0 + float(i) * 10.4
		var sy := r.position.y + 7.0 + p * 0.85 + float(i) * 4.0
		if sy > r.end.y - 4.0:
			sy = r.position.y + 6.0
		draw_line(Vector2(sx, sy), Vector2(sx - 1.5, sy + 5.5),
			Color(0.62, 0.72, 0.86, 0.32), 1.0)
	draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 2.0, r.position.y, 4.0, r.size.y),
		Color(0.072, 0.076, 0.068))
	draw_rect(Rect2(r.position.x, r.position.y + 24.0, r.size.x, 4.0),
		Color(0.072, 0.076, 0.068))
	draw_rect(r, Color(0.10, 0.10, 0.09), false, 2.0)


func _draw_rack() -> void:
	var base := Vector2(420.0, 136.0)
	draw_rect(Rect2(base.x, base.y + 4.0, 158.0, 6.0), Color(0.20, 0.16, 0.12))
	for i in 3:
		var x := base.x + 18.0 + float(i) * 56.0
		draw_line(Vector2(x, base.y), Vector2(x + 10.0, base.y - 34.0),
			Color(0.30, 0.26, 0.21), 3.0)
		draw_line(Vector2(x + 10.0, base.y - 34.0), Vector2(x + 16.0, base.y - 44.0),
			Color(0.18, 0.17, 0.15), 3.0)
		draw_rect(Rect2(x - 3.0, base.y - 6.0, 16.0, 6.0), Color(0.24, 0.20, 0.16))


func _draw_poster() -> void:
	var r := Rect2(806.0, 108.0, 92.0, 64.0)
	draw_rect(r, Color(0.60, 0.54, 0.40))
	draw_rect(r, Color(0.29, 0.23, 0.15), false, 2.0)
	draw_string( UITheme.font(12) , Vector2(r.position.x, r.position.y + 19.0), L10N.T("СМЕНА"),
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.24, 0.16, 0.10))
	draw_string( UITheme.font(12) , Vector2(r.position.x, r.position.y + 35.0), L10N.T("СЕМЬ"),
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.24, 0.16, 0.10))
	draw_string( UITheme.font(12) , Vector2(r.position.x, r.position.y + 51.0), L10N.T("ДНЕЙ"),
		HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.24, 0.16, 0.10))


func _draw_bunks() -> void:
	_bunk(Rect2(400.0, 560.0, 220.0, 76.0), 0, 1)
	_bunk(Rect2(640.0, 560.0, 220.0, 76.0), 2, 3)


## Койка на двоих: рама, матрас, подушка и одеяло цвета бойца.
## По одеялу сразу видно, чья койка и кто ещё не пришёл.
func _bunk(r: Rect2, slot_a: int, slot_b: int) -> void:
	draw_rect(Rect2(r.position.x, r.position.y + 10.0, r.size.x, r.size.y - 10.0),
		Color(0.205, 0.190, 0.160))
	draw_rect(Rect2(r.position.x, r.position.y + 10.0, r.size.x, r.size.y - 10.0),
		Color(0.138, 0.128, 0.108), false, 2.0)
	draw_rect(Rect2(r.position.x + 4.0, r.end.y - 10.0, 8.0, 10.0), Color(0.215, 0.196, 0.166))
	draw_rect(Rect2(r.end.x - 12.0, r.end.y - 10.0, 8.0, 10.0), Color(0.215, 0.196, 0.166))
	var half := r.size.x * 0.5
	for k in 2:
		var slot: int = slot_a if k == 0 else slot_b
		var col: Color = COLORS[slot % COLORS.size()]
		var bed := Rect2(r.position.x + 6.0 + half * float(k), r.position.y + 14.0,
			half - 12.0, r.size.y - 22.0)
		draw_rect(bed, Color(0.355, 0.340, 0.290))
		draw_rect(Rect2(bed.position.x + 4.0, bed.position.y + 2.0, 24.0, bed.size.y - 8.0),
			Color(0.470, 0.445, 0.385))
		draw_rect(Rect2(bed.position.x + 32.0, bed.position.y + 4.0,
			bed.size.x - 36.0, bed.size.y - 10.0), Color(col.r, col.g, col.b, 0.55))
		draw_rect(Rect2(bed.position.x + 32.0, bed.position.y + 4.0,
			bed.size.x - 36.0, 4.0), Color(col.r, col.g, col.b, 0.85))


func _draw_crates() -> void:
	var r := Rect2(806.0, 434.0, 88.0, 120.0)
	for i in 2:
		var cr := Rect2(r.position.x + float(i) * 4.0, r.position.y + float(i) * 60.0, 84.0, 56.0)
		draw_rect(cr, Color(0.295, 0.238, 0.160))
		draw_rect(cr, Color(0.168, 0.130, 0.090), false, 2.0)
		draw_line(cr.position, cr.end, Color(0.168, 0.130, 0.090), 2.0)
		draw_line(Vector2(cr.end.x, cr.position.y), Vector2(cr.position.x, cr.end.y),
			Color(0.168, 0.130, 0.090), 2.0)


func _draw_stove() -> void:
	var r := Rect2(372.0, 466.0, 96.0, 96.0)
	draw_rect(Rect2(r.position.x + 36.0, r.position.y - 76.0, 22.0, 80.0),
		Color(0.112, 0.112, 0.106))
	draw_rect(Rect2(r.position.x + 36.0, r.position.y - 76.0, 22.0, 80.0),
		Color(0.195, 0.195, 0.185), false, 1.0)
	draw_rect(r, Color(0.152, 0.148, 0.138))
	draw_rect(r, Color(0.072, 0.070, 0.066), false, 3.0)
	draw_rect(Rect2(r.position.x + 6.0, r.position.y + 6.0, r.size.x - 12.0, 8.0),
		Color(0.235, 0.225, 0.205))
	var door := Rect2(r.position.x + 20.0, r.position.y + 30.0, 56.0, 42.0)
	draw_rect(door, Color(0.058, 0.044, 0.034))
	var flick := 0.66 + 0.18 * sin(t * 8.0) + 0.10 * sin(t * 19.0)
	draw_rect(Rect2(door.position.x + 6.0, door.position.y + 12.0, 44.0, 24.0),
		Color(1.0, 0.52, 0.16, clampf(flick, 0.0, 1.0)))
	draw_rect(Rect2(door.position.x + 12.0, door.position.y + 18.0, 32.0, 14.0),
		Color(1.0, 0.80, 0.32, clampf(flick * 0.9, 0.0, 1.0)))
	draw_rect(door, Color(0.10, 0.10, 0.095), false, 2.0)


func _draw_table() -> void:
	var r := Rect2(470.0, 318.0, 340.0, 104.0)
	# коврик под столом: рисуем до стола, иначе он ляжет сверху
	draw_rect(Rect2(486.0, 314.0, 308.0, 112.0), Color(0.215, 0.108, 0.086, 0.55))
	draw_rect(Rect2(486.0, 314.0, 308.0, 112.0), Color(0.30, 0.17, 0.13, 0.5), false, 2.0)
	for i in 8:
		draw_rect(Rect2(496.0 + float(i) * 36.0, 314.0, 3.0, 112.0), Color(0.33, 0.19, 0.14, 0.35))
	draw_rect(Rect2(r.position.x + 8.0, r.position.y + 12.0, r.size.x, r.size.y),
		Color(0.0, 0.0, 0.0, 0.20))
	for k in 4:
		var lx := r.position.x + 10.0 if k % 2 == 0 else r.end.x - 22.0
		var ly := r.position.y + 12.0 if k < 2 else r.end.y - 12.0
		draw_rect(Rect2(lx, ly, 12.0, 34.0), Color(0.196, 0.148, 0.098))
	draw_rect(r, Color(0.285, 0.208, 0.140))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 6.0), Color(0.365, 0.268, 0.180))
	draw_rect(r, Color(0.196, 0.138, 0.090), false, 2.0)
	for i in 5:
		draw_line(Vector2(r.position.x + 6.0, r.position.y + 20.0 + float(i) * 17.0),
			Vector2(r.end.x - 6.0, r.position.y + 20.0 + float(i) * 17.0),
			Color(0.315, 0.226, 0.157, 0.42), 1.0)
	# карта под стеклом
	draw_rect(Rect2(r.position.x + 112.0, r.position.y + 34.0, 116.0, 44.0),
		Color(0.575, 0.545, 0.435, 0.85))
	draw_line(Vector2(r.position.x + 120.0, r.position.y + 44.0),
		Vector2(r.position.x + 216.0, r.position.y + 58.0), Color(0.345, 0.298, 0.220, 0.8), 1.0)
	draw_circle(Vector2(r.position.x + 52.0, r.position.y + 46.0), 11.0, Color(0.545, 0.535, 0.495))
	draw_circle(Vector2(r.position.x + 52.0, r.position.y + 46.0), 7.0, Color(0.196, 0.168, 0.138))
	draw_circle(Vector2(r.position.x + 296.0, r.position.y + 62.0), 13.0, Color(0.298, 0.288, 0.268))
	for i in 3:
		var cr := Rect2(r.position.x + 250.0 + float(i) * 9.0,
			r.position.y + 24.0 + float(i) * 3.0, 16.0, 22.0)
		draw_rect(cr, Color(0.80, 0.78, 0.70))
		draw_rect(cr, Color(0.28, 0.24, 0.18), false, 1.0)


func _draw_lamp() -> void:
	# светильник над столом: сам свет — PointLight2D, тут только арматура
	draw_line(Vector2(640.0, 106.0), Vector2(640.0, 168.0), Color(0.16, 0.16, 0.15), 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(612.0, 168.0), Vector2(668.0, 168.0),
		Vector2(654.0, 202.0), Vector2(626.0, 202.0),
	]), Color(0.298, 0.288, 0.262))
	draw_circle(Vector2(640.0, 200.0), 6.0, Color(1.0, 0.92, 0.70, 0.92))


func _draw_smoke() -> void:
	for i in 5:
		var phase := fmod(t * 0.22 + float(i) * 0.2, 1.0)
		var sx := 414.0 + sin(phase * 6.0 + float(i)) * 12.0
		var sy := 382.0 - phase * 120.0
		draw_circle(Vector2(sx, sy), 10.0 + phase * 14.0,
			Color(0.55, 0.53, 0.50, (1.0 - phase) * 0.09))


func _draw_dust() -> void:
	for i in 22:
		var seed := float(i) * 37.7
		var px := 500.0 + fmod(seed * 7.0 + t * 6.0 + sin(t * 0.7 + seed) * 24.0, 280.0)
		var py := 200.0 + fmod(seed * 11.0 + t * 2.0, 200.0)
		draw_circle(Vector2(px, py), 1.2, Color(1.0, 0.92, 0.72, 0.12))
