extends RefCounted
## Единые токены оформления «Связки» (1.4.0): палитра, шрифты, сетка.
##
## Смысл: у игры больше нет 367 случайных цветов и одного системного шрифта.
## HUD и меню берут цвета и шрифты отсюда, поэтому экраны выглядят как одна
## система. Палитра проверена по контрасту: текст на фоне >= 4.5:1, опасность
## не путается с латунью, роли дополнительно различаются формой и клавишей.

# --- фон и поверхности -------------------------------------------------------
const BG := Color("#0F151B")          # графит, самый тёмный
const PANEL := Color(0.059, 0.082, 0.106, 0.94)
const PANEL_SOFT := Color(0.039, 0.055, 0.071, 0.90)
const RAISED := Color(0.114, 0.137, 0.157, 0.94)
const GROUND := Color("#221F18")      # земля окопа
const SWAMP := Color("#1A2A2C")

# --- текст ------------------------------------------------------------------
const BONE := Color("#E9E3D3")        # основной текст
const MUTED := Color("#8B8980")       # вторичный
const DIM := Color("#5C5A54")

# --- акценты ----------------------------------------------------------------
const BRASS := Color("#C8A24A")
const LAMP := Color("#F0B24A")        # свет/внимание
const DANGER := Color("#E0533E")      # опасность/кровь на экране
const BLOOD := Color("#8A1F1C")       # только кровь/сердца
const ALIVE := Color("#86A85C")       # готов/жив
const PAPER := Color("#D7CCA8")       # бумага писем
const INK := Color("#26221A")         # чернила на бумаге

# --- прозрачности -----------------------------------------------------------
const GRID_LINE := Color(0.784, 0.635, 0.290, 0.35)
const HAIRLINE := Color(0.784, 0.635, 0.290, 0.18)
const SCRIM := Color(0.020, 0.030, 0.040, 0.78)

# --- шрифты -----------------------------------------------------------------
const DISPLAY_PATH := "res://assets/fonts/Oswald-Variable.ttf"
const MONO_REGULAR := "res://assets/fonts/IBMPlexMono-Regular.ttf"
const MONO_SEMIBOLD := "res://assets/fonts/IBMPlexMono-SemiBold.ttf"

static var _display_base: FontFile
static var _mono_regular: FontFile
static var _mono_semibold: FontFile
static var _display_cache: Dictionary = {}


static var _tried := false

static func _ensure() -> void:
	if _display_base != null or _tried:
		return
	_tried = true
	_display_base = load(DISPLAY_PATH)
	if _display_base == null:
		# импорт не сделан: падать в шрифт движка, но не пытаться снова каждый кадр
		push_warning("UITheme: шрифты не импортированы, fallback")
		_display_base = ThemeDB.fallback_font
	_mono_regular = load(MONO_REGULAR)
	if _mono_regular == null:
		_mono_regular = ThemeDB.fallback_font
	_mono_semibold = load(MONO_SEMIBOLD)
	if _mono_semibold == null:
		_mono_semibold = ThemeDB.fallback_font


## Oswald нужного веса. Вес 400 — текст, 500–600 — заголовки и цифры.
static func display(weight := 500) -> Font:
	_ensure()
	var w := clampi(int(round(float(weight) / 50.0)) * 50, 200, 700)
	if _display_cache.has(w):
		return _display_cache[w]
	if w == 400:
		_display_cache[w] = _display_base
		return _display_base
	var v := FontVariation.new()
	v.base_font = _display_base
	v.variation_opentype = {"wght": float(w)}
	_display_cache[w] = v
	return v


static func mono(weight := 400) -> Font:
	_ensure()
	return _mono_semibold if int(weight) >= 500 else _mono_regular


## Шрифт по размеру: мелкие подписи — моно, всё крупнее — Oswald.
static func font(px: int, weight := 0) -> Font:
	if px <= 13:
		return mono(500 if weight >= 500 else 400)
	return display(600 if weight >= 600 else (500 if weight >= 500 else 400))


## Цвет роли бойца: жёлтый/синий/красный/зелёный в военной гамме.
static func role_color(rid: int) -> Color:
	var colors := [
		Color("#E8C45E"),  # сержант
		Color("#5E96C4"),  # сапёр
		Color("#C85A48"),  # медик
		Color("#86A85C"),  # новобранец
	]
	return colors[clampi(rid, 0, colors.size() - 1)]


## Полупрозрачная линия-разделитель в панелях.
static func rule(d: CanvasItem, from: Vector2, to: Vector2,
		col := HAIRLINE, width := 1.0) -> void:
	d.draw_line(from, to, col, width)
