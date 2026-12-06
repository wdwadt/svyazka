extends Control
## Интерфейс: меню, сетевой хаб, лобби, боевой HUD, письмо, карточки.

const Lore := preload("res://scripts/lore.gd")
const L10N := preload("res://scripts/i18n.gd")
const UITheme := preload("res://scripts/ui_theme.gd")

signal action(name: String, arg: String)

var game = null
var mode := "menu"

var hp := 10
var max_hp := 10
var hp_shown := 10.0
var hp_pulse := 0.0

var timer_value := 0.0
var timer_enabled := true
var objective := ""
var wave := ""

var sub_alpha := 0.0
var sub_fade := false
var sub_text := ""
var sub_color := Color(0.8, 0.8, 0.8)

var letter_body := ""
var letter_footer := ""
var letter_chars := 0.0
var letter_done := false

var t := 0.0

# меню
var title_l: Label
var tag_l: Label
var menu_hint: Label
var menu_foot: Label
# хаб
var hub_title: Label
var hub_sub: Label
var hub_hint: Label
var hub_status: Label
# подключение
var conn_title: Label
var conn_label: Label
var conn_status: Label
var ip_edit: LineEdit
# лобби-казарма: слева настройки хоста, справа адрес и состав
var lobby_title: Label
var lobby_set_title: Label
var lobby_set_btns: Array = []
var ip_caption: Label
var ip_value: Label
var ip_extra: Label
var slots_l: Label
var lobby_rows: Array = []
var lobby_head_l: Label
var lobby_hint: Label
var lobby_status: Label
var start_btn: Button
var nick_edit: LineEdit
var nick_caption: Label
var ready_btn: Button
var leave_btn: Button
var kick_btns: Array = []
var lobby_me_l: Label
var lobby_is_host := false
var lobby_settings := {}
var lobby_roster: Array = []
# бой
var obj_cap_l: Label
var obj_l: Label
var timer_l: Label
var wave_l: Label
var buff_l: Label
var name_l: Label
var line_l: Label
# письмо
var paper_title_l: Label
var paper_body_l: Label
var paper_foot_l: Label
var letter_btn: Button
# карточки
var big_l: Label
var big2_l: Label
var hint_l: Label
var retry_btn: Button
var to_menu_btn: Button

var screens := {}

# полоса главаря
var boss_l: Label
var boss_active := false
var boss_hp := 0
var boss_max := 1
var record_l: Label
var upd_menu_l: Label

# настройки
var set_title: Label
var vol_master_l: Label
var vol_sfx_l: Label
var vol_master_s: HSlider
var vol_sfx_s: HSlider
var vol_music_l: Label
var vol_music_s: HSlider
var fs_btn: Button
var upd_head: Label
var upd_ver: Label
var upd_text: Label
var upd_btn: Button
var upd_progress := -1.0
var channel_btn: Button
var lang_btn: Button

# пауза
var pause_title: Label
var pause_status: Label
var continue_btn: Button
var save_btns: Array = []
var net_l: Label
var net_alert_l: Label
var net_wait_l: Label
var net_alert_on := false
var net_alert_level := 0
var net_line_on := true
var net_btn: Button
var nicks := {}
var bar_names: Array = []
var bar_alive: Array = []
var bar_lines: Array = []
var knife_l: Label
var knife_keys_l: Label
var knife_ready := false
var knife_progress := 0.0
var eclipse_on := false
var roles_l: Label
var roles_time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["menu", "hub", "connect", "lobby", "settings", "pause", "game", "letter", "card", "bar"]:
		screens[k] = []
	_build_menu()
	_build_hub()
	_build_connect()
	_build_lobby()
	_build_settings()
	_build_pause()
	_build_game_hud()
	_build_letter()
	_build_card()
	set_mode("menu")


# ------------------------------------------------------------- построение ---

func _reg(screen: String, node: Control) -> Control:
	screens[screen].append(node)
	add_child(node)
	return node


## Перевод на границе отображения: весь код ниже остаётся русским.
func _t(s: String) -> String:
	return L10N.T(s)


var _static_texts: Array = []   # [узел, исходная строка] — для смены языка
var nick_placeholder_raw := false


func _label(screen: String, txt: String, pos: Vector2, sz: Vector2, fsz: int, col: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER, wrap := false) -> Label:
	var l := Label.new()
	l.text = _t(txt)
	_static_texts.append([l, txt])
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_font_override("font", UITheme.font(fsz))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reg(screen, l)
	return l


func _box(bg: Color, border: Color, width := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _button(screen: String, txt: String, pos: Vector2, sz: Vector2, act: String, arg := "") -> Button:
	var b := Button.new()
	b.text = _t(txt)
	_static_texts.append([b, txt])
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_font_override("font", UITheme.display(500))
	b.add_theme_color_override("font_color", Color(0.93, 0.90, 0.82))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.91, 0.63))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.84, 0.48))
	b.add_theme_color_override("font_disabled_color", Color(0.52, 0.49, 0.44))
	b.add_theme_stylebox_override("normal", _box(Color(0.105, 0.10, 0.095, 0.94), Color(0.34, 0.31, 0.26)))
	b.add_theme_stylebox_override("hover", _box(Color(0.17, 0.155, 0.13, 0.97), Color(0.86, 0.73, 0.43)))
	b.add_theme_stylebox_override("pressed", _box(Color(0.21, 0.175, 0.12, 0.98), Color(0.96, 0.84, 0.52), 2))
	b.add_theme_stylebox_override("disabled", _box(Color(0.075, 0.075, 0.075, 0.85), Color(0.20, 0.19, 0.17)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func() -> void: action.emit(act, arg))
	_reg(screen, b)
	return b


func _build_menu() -> void:
	title_l = _label("menu", Lore.TITLE, Vector2(0, 52), Vector2(1280, 110), 86, Color(0.92, 0.89, 0.81))
	tag_l = _label("menu", Lore.TAGLINE, Vector2(0, 164), Vector2(1280, 30), 22, Color(0.73, 0.69, 0.58))
	continue_btn = _button("menu", "ПРОДОЛЖИТЬ", Vector2(400, 206), Vector2(480, 50), "continue")
	continue_btn.disabled = true
	_button("menu", "НОВЫЙ СЮЖЕТ · ГЛАВА 1", Vector2(400, 262), Vector2(480, 50), "local")
	_button("menu", "ВЫЖИВАНИЕ · ВОЛНЫ БЕЗ КОНЦА", Vector2(400, 318), Vector2(480, 50), "survival")
	_button("menu", "СЕТЕВАЯ ИГРА", Vector2(400, 374), Vector2(480, 50), "hub")
	_button("menu", "НАСТРОЙКИ", Vector2(400, 430), Vector2(480, 50), "settings")
	_button("menu", "ВЫХОД", Vector2(400, 486), Vector2(480, 50), "quit")
	menu_hint = _label("menu", Lore.KEYS_HINT, Vector2(0, 556), Vector2(1280, 28), 16, Color(0.74, 0.71, 0.63))
	menu_foot = _label("menu", Lore.MENU_FOOT, Vector2(0, 586), Vector2(1280, 24), 15, Color(0.58, 0.55, 0.48))
	record_l = _label("menu", "", Vector2(0, 612), Vector2(1280, 24), 15, Color(0.85, 0.72, 0.42))
	upd_menu_l = _label("menu", "", Vector2(0, 640), Vector2(1280, 24), 15, Color(0.62, 0.78, 0.55))


func _build_hub() -> void:
	hub_title = _label("hub", "СЕТЬ", Vector2(0, 118), Vector2(1280, 76), 58, Color(0.92, 0.89, 0.81))
	hub_sub = _label("hub", Lore.HUB_SUB, Vector2(0, 200), Vector2(1280, 30), 18, Color(0.72, 0.69, 0.60))
	_button("hub", "СОЗДАТЬ ИГРУ · ХОСТ", Vector2(400, 286), Vector2(480, 66), "host")
	_button("hub", "ПОДКЛЮЧИТЬСЯ ПО IP", Vector2(400, 366), Vector2(480, 66), "connect")
	_button("hub", "НАЗАД", Vector2(400, 446), Vector2(480, 54), "menu")
	hub_hint = _label("hub", Lore.HUB_HINT, Vector2(0, 540), Vector2(1280, 26), 15, Color(0.62, 0.59, 0.51))
	hub_status = _label("hub", "", Vector2(0, 574), Vector2(1280, 28), 16, Color(0.95, 0.78, 0.42))


func _build_connect() -> void:
	conn_title = _label("connect", "ПОДКЛЮЧЕНИЕ", Vector2(0, 118), Vector2(1280, 76), 54, Color(0.92, 0.89, 0.81))
	conn_label = _label("connect", Lore.CONNECT_LABEL, Vector2(0, 226),
		Vector2(1280, 30), 18, Color(0.74, 0.71, 0.63))
	ip_edit = LineEdit.new()
	ip_edit.position = Vector2(430, 268)
	ip_edit.size = Vector2(420, 48)
	ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_edit.add_theme_font_size_override("font_size", 22)
	ip_edit.add_theme_font_override("font", UITheme.mono(22))
	ip_edit.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	ip_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.52, 0.45))
	ip_edit.add_theme_color_override("caret_color", Color(0.96, 0.86, 0.60))
	ip_edit.add_theme_stylebox_override("normal", _box(Color(0.09, 0.085, 0.08, 0.95), Color(0.36, 0.33, 0.27)))
	ip_edit.add_theme_stylebox_override("focus", _box(Color(0.11, 0.105, 0.095, 0.98), Color(0.90, 0.76, 0.45), 2))
	ip_edit.placeholder_text = "192.168.1.42"
	ip_edit.text = "127.0.0.1"
	ip_edit.text_submitted.connect(_on_ip_text_submitted)
	_reg("connect", ip_edit)
	_button("connect", "ПОДКЛЮЧИТЬСЯ", Vector2(400, 342), Vector2(480, 64), "join_submit")
	_button("connect", "НАЗАД", Vector2(400, 422), Vector2(480, 54), "hub")
	conn_status = _label("connect", "", Vector2(0, 506), Vector2(1280, 28), 16, Color(0.95, 0.78, 0.42))


func _build_lobby() -> void:
	# ЛЕВАЯ ПАНЕЛЬ — только у хоста: как играем.
	lobby_title = _label("lobby", "КАЗАРМА", Vector2(46, 116), Vector2(300, 40), 34,
		Color(0.95, 0.88, 0.72), HORIZONTAL_ALIGNMENT_LEFT)
	lobby_set_title = _label("lobby", "НАСТРОЙКИ ХОЗЯИНА", Vector2(46, 164), Vector2(300, 22), 14,
		Color(0.72, 0.66, 0.52), HORIZONTAL_ALIGNMENT_LEFT)
	for i in 4:
		var b := _button("lobby", "", Vector2(46, 190 + float(i) * 52), Vector2(300, 44),
			"lobby_cycle", ["mode", "diff", "ff", "hp"][i])
		b.add_theme_font_size_override("font_size", 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("outline_size", 0)
		lobby_set_btns.append(b)
	start_btn = _button("lobby", "НАЧАТЬ ИГРУ", Vector2(46, 408), Vector2(300, 56), "start")
	leave_btn = _button("lobby", "ВЫЙТИ В МЕНЮ", Vector2(46, 474), Vector2(300, 38), "leave")

	# ПРАВАЯ ПАНЕЛЬ — у всех: адрес, состав, готовность.
	lobby_head_l = _label("lobby", "КОМНАТА · 1/4", Vector2(918, 110), Vector2(320, 26), 20,
		Color(0.95, 0.88, 0.72), HORIZONTAL_ALIGNMENT_LEFT)
	ip_caption = _label("lobby", "АДРЕС ДЛЯ ДРУЗЕЙ", Vector2(918, 140), Vector2(320, 16), 12,
		Color(0.70, 0.66, 0.55), HORIZONTAL_ALIGNMENT_LEFT)
	ip_value = _label("lobby", "…", Vector2(918, 156), Vector2(320, 28), 22,
		Color(0.96, 0.84, 0.52), HORIZONTAL_ALIGNMENT_LEFT)
	ip_extra = _label("lobby", "", Vector2(918, 186), Vector2(320, 52), 11,
		Color(0.80, 0.72, 0.52), HORIZONTAL_ALIGNMENT_LEFT, true)
	var cp := _button("lobby", "КОПИРОВАТЬ АДРЕС", Vector2(918, 242), Vector2(320, 30), "copy_ip")
	cp.add_theme_font_size_override("font_size", 15)
	slots_l = _label("lobby", "", Vector2(918, 268), Vector2(320, 120), 14,
		Color(0.88, 0.85, 0.77), HORIZONTAL_ALIGNMENT_LEFT, true)
	ready_btn = _button("lobby", "Я ГОТОВ", Vector2(918, 412), Vector2(320, 34), "toggle_ready")
	ready_btn.add_theme_font_size_override("font_size", 18)
	for i in range(1, 4):
		var kb := _button("lobby", "КИК %d" % (i + 1), Vector2(918 + float(i - 1) * 109.0, 415),
			Vector2(102, 26), "kick", str(i))
		kb.add_theme_font_size_override("font_size", 14)
		kb.set_meta("slot", i)
		kb.visible = false
		kick_btns.append(kb)
	var lv := _button("lobby", "ВЫЙТИ", Vector2(918, 476), Vector2(320, 28), "leave")
	lv.add_theme_font_size_override("font_size", 15)
	nick_caption = _label("lobby", "ВАШ НИК", Vector2(918, 510), Vector2(320, 16), 12,
		Color(0.70, 0.66, 0.55), HORIZONTAL_ALIGNMENT_LEFT)
	nick_edit = LineEdit.new()
	nick_edit.position = Vector2(918, 526)
	nick_edit.size = Vector2(320, 32)
	nick_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	nick_edit.max_length = 12
	nick_edit.add_theme_font_size_override("font_size", 16)
	nick_edit.add_theme_font_override("font", UITheme.mono(16))
	nick_edit.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
	nick_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.52, 0.45))
	nick_edit.add_theme_color_override("caret_color", Color(0.96, 0.86, 0.60))
	nick_edit.add_theme_stylebox_override("normal",
		_box(Color(0.09, 0.085, 0.08, 0.95), Color(0.36, 0.33, 0.27)))
	nick_edit.add_theme_stylebox_override("focus",
		_box(Color(0.11, 0.105, 0.095, 0.98), Color(0.90, 0.76, 0.45), 2))
	nick_edit.placeholder_text = _t("ВАШ НИК")
	nick_placeholder_raw = true
	nick_edit.text_changed.connect(func(_t: String) -> void: action.emit("nick_changed", ""))
	nick_edit.focus_exited.connect(func() -> void: action.emit("save_settings", ""))
	_reg("lobby", nick_edit)

	# состав: четыре строки, каждая своим цветом бойца
	for i in 4:
		var row := _label("lobby", "", Vector2(918, 296 + float(i) * 27), Vector2(320, 25), 14,
			Color(0.88, 0.85, 0.77), HORIZONTAL_ALIGNMENT_LEFT)
		row.clip_text = true   # длинный ник не должен вылезать за панель
		lobby_rows.append(row)
	slots_l.visible = false

	lobby_me_l = _label("lobby", "", Vector2(918, 452), Vector2(320, 18), 13,
		Color(0.96, 0.84, 0.52), HORIZONTAL_ALIGNMENT_LEFT)
	lobby_me_l.clip_text = true
	lobby_hint = _label("lobby", "ХОДЬБА: W A S D · ГОСТИ — СТРЕЛКИ ИЛИ ГЕЙМПАД", Vector2(0, 664),
		Vector2(1280, 20), 13, Color(0.62, 0.58, 0.48))
	lobby_status = _label("lobby", "", Vector2(0, 688), Vector2(1280, 22), 15,
		Color(0.95, 0.78, 0.42))


func _build_game_hud() -> void:
	# приказ: надпись-капитель + одна строка, Oswald
	obj_cap_l = _label("game", "ПРИКАЗ", Vector2(28, 20), Vector2(420, 16), 10,
		UITheme.BRASS, HORIZONTAL_ALIGNMENT_LEFT)
	obj_l = _label("game", "", Vector2(28, 36), Vector2(760, 36), 24,
		UITheme.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	obj_l.add_theme_font_override("font", UITheme.display(600))
	# таймер и волна: моно-цифры
	timer_l = _label("game", "", Vector2(940, 6), Vector2(312, 48), 38,
		UITheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT)
	timer_l.add_theme_font_override("font", UITheme.mono(600))
	wave_l = _label("game", "", Vector2(940, 56), Vector2(312, 18), 12,
		UITheme.BRASS, HORIZONTAL_ALIGNMENT_RIGHT)
	wave_l.add_theme_font_override("font", UITheme.mono(500))
	buff_l = _label("game", "", Vector2(0, 104), Vector2(1280, 22), 13,
		UITheme.ALIVE)
	buff_l.add_theme_font_override("font", UITheme.mono(500))
	boss_l = _label("game", "", Vector2(0, 62), Vector2(1280, 24), 18,
		UITheme.DANGER)
	boss_l.add_theme_font_override("font", UITheme.display(600))
	net_l = _label("game", "", Vector2(28, 86), Vector2(760, 20), 12,
		UITheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT)
	net_l.add_theme_font_override("font", UITheme.mono(400))
	net_alert_l = _label("game", "", Vector2(250, 108), Vector2(730, 34), 24,
		UITheme.DANGER)
	net_alert_l.add_theme_font_override("font", UITheme.display(600))
	net_alert_l.add_theme_constant_override("shadow_offset_x", 3)
	net_alert_l.add_theme_constant_override("shadow_offset_y", 3)
	net_alert_l.visible = false
	net_wait_l = _label("game", "", Vector2(250, 144), Vector2(730, 20), 12,
		UITheme.BRASS)
	net_wait_l.add_theme_font_override("font", UITheme.mono(400))
	net_wait_l.visible = false
	# субтитр: имя-капитель + реплика
	name_l = _label("game", "", Vector2(58, 604), Vector2(800, 18), 11,
		UITheme.BRASS, HORIZONTAL_ALIGNMENT_LEFT)
	name_l.add_theme_font_override("font", UITheme.mono(500))
	line_l = _label("game", "", Vector2(58, 622), Vector2(820, 34), 22,
		UITheme.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	line_l.add_theme_font_override("font", UITheme.display(400))
	# легенда ролей больше не нужна: её заменил модуль умений
	roles_l = _label("game", "", Vector2(840, 120), Vector2(420, 100), 14,
		UITheme.BONE, HORIZONTAL_ALIGNMENT_RIGHT)
	roles_l.visible = false
	# подсказка про нож
	knife_l = _label("game", Lore.KNIFE_HINT, Vector2(160, 496), Vector2(960, 26), 18,
		UITheme.DANGER)
	knife_l.add_theme_font_override("font", UITheme.display(500))
	knife_keys_l = _label("game", Lore.KNIFE_KEYS, Vector2(160, 520), Vector2(960, 20), 11,
		UITheme.BRASS)
	knife_keys_l.add_theme_font_override("font", UITheme.mono(400))
	knife_l.visible = false
	knife_keys_l.visible = false
	knife_l.add_theme_constant_override("shadow_offset_x", 2)
	knife_l.add_theme_constant_override("shadow_offset_y", 2)


func _build_letter() -> void:
	paper_title_l = _label("letter", "", Vector2(214, 86), Vector2(852, 40), 24,
		Color(0.16, 0.14, 0.11), HORIZONTAL_ALIGNMENT_LEFT)
	paper_body_l = _label("letter", "", Vector2(214, 130), Vector2(852, 380), 20,
		Color(0.14, 0.12, 0.10), HORIZONTAL_ALIGNMENT_LEFT, true)
	paper_foot_l = _label("letter", "", Vector2(214, 556), Vector2(852, 32), 17,
		Color(0.38, 0.32, 0.24), HORIZONTAL_ALIGNMENT_RIGHT)
	letter_btn = _button("letter", "ДАЛЬШЕ", Vector2(540, 618), Vector2(200, 44), "advance")


func _build_settings() -> void:
	set_title = _label("settings", "НАСТРОЙКИ", Vector2(0, 78), Vector2(1280, 62), 46,
		Color(0.92, 0.89, 0.81))
	vol_master_l = _label("settings", "ОБЩАЯ ГРОМКОСТЬ", Vector2(320, 160), Vector2(640, 26), 18,
		Color(0.85, 0.82, 0.74), HORIZONTAL_ALIGNMENT_LEFT)
	vol_master_s = _slider("settings", Vector2(320, 188), Vector2(640, 24))
	vol_sfx_l = _label("settings", "ЗВУКИ БОЯ И ДОЖДЯ", Vector2(320, 224), Vector2(640, 26), 18,
		Color(0.85, 0.82, 0.74), HORIZONTAL_ALIGNMENT_LEFT)
	vol_sfx_s = _slider("settings", Vector2(320, 252), Vector2(640, 24))
	vol_music_l = _label("settings", "МУЗЫКА БОССОВ", Vector2(320, 288), Vector2(640, 26), 18,
		Color(0.85, 0.82, 0.74), HORIZONTAL_ALIGNMENT_LEFT)
	vol_music_s = _slider("settings", Vector2(320, 316), Vector2(640, 24))
	fs_btn = _button("settings", "ВО ВЕСЬ ЭКРАН: ВЫКЛ", Vector2(320, 352), Vector2(208, 46), "toggle_fs")
	fs_btn.add_theme_font_size_override("font_size", 17)
	net_btn = _button("settings", "СТРОКА СЕТИ: ВКЛ", Vector2(528, 352), Vector2(208, 46),
		"toggle_net_line")
	net_btn.add_theme_font_size_override("font_size", 17)
	lang_btn = _button("settings", "ЯЗЫК", Vector2(736, 352), Vector2(208, 46), "toggle_lang")
	lang_btn.add_theme_font_size_override("font_size", 17)

	upd_head = _label("settings", "ОБНОВЛЕНИЯ", Vector2(320, 414), Vector2(640, 24), 17,
		Color(0.66, 0.62, 0.52), HORIZONTAL_ALIGNMENT_LEFT)
	upd_ver = _label("settings", "ВЕРСИЯ 0.0.0", Vector2(320, 438), Vector2(640, 24), 17,
		Color(0.90, 0.86, 0.74), HORIZONTAL_ALIGNMENT_LEFT)
	upd_text = _label("settings", "", Vector2(320, 462), Vector2(640, 38), 15,
		Color(0.74, 0.71, 0.62), HORIZONTAL_ALIGNMENT_LEFT, true)
	upd_btn = _button("settings", "ПРОВЕРИТЬ ОБНОВЛЕНИЯ", Vector2(320, 508), Vector2(330, 50),
		"update_action")
	channel_btn = _button("settings", "КАНАЛ: СТАБИЛЬНЫЙ", Vector2(662, 508), Vector2(330, 50),
		"toggle_channel")
	_button("settings", "НАЗАД", Vector2(400, 574), Vector2(480, 48), "menu")
	vol_master_s.value_changed.connect(func(v: float) -> void: action.emit("vol_master", str(int(v))))
	vol_sfx_s.value_changed.connect(func(v: float) -> void: action.emit("vol_sfx", str(int(v))))
	vol_music_s.value_changed.connect(func(v: float) -> void: action.emit("vol_music", str(int(v))))
	vol_master_s.drag_ended.connect(func(_changed: bool) -> void: action.emit("save_settings", ""))
	vol_sfx_s.drag_ended.connect(func(_changed: bool) -> void: action.emit("save_settings", ""))
	vol_music_s.drag_ended.connect(func(_changed: bool) -> void: action.emit("save_settings", ""))


func _slider(screen: String, pos: Vector2, sz: Vector2) -> HSlider:
	var s := HSlider.new()
	s.add_theme_stylebox_override("slider",
		_box(Color(0.10, 0.12, 0.14, 0.95), Color(0.30, 0.28, 0.24), 1))
	s.add_theme_stylebox_override("grabber_area", _box(UITheme.BRASS, UITheme.BRASS, 1))
	s.add_theme_stylebox_override("grabber_area_highlight", _box(UITheme.LAMP, UITheme.LAMP, 1))
	s.position = pos
	s.size = sz
	s.min_value = 0
	s.max_value = 100
	s.step = 1
	s.value = 100
	s.focus_mode = Control.FOCUS_NONE
	_reg(screen, s)
	return s


func set_settings(master_v: int, sfx_v: int, music_v: int, fs: bool, net_line: bool) -> void:
	if is_instance_valid(vol_master_s):
		vol_master_s.set_value_no_signal(clampi(master_v, 0, 100))
		vol_sfx_s.set_value_no_signal(clampi(sfx_v, 0, 100))
		vol_music_s.set_value_no_signal(clampi(music_v, 0, 100))
		fs_btn.text = _t("ВО ВЕСЬ ЭКРАН: " + ("ВКЛ" if fs else "ВЫКЛ"))
		net_btn.text = _t("СТРОКА СЕТИ: " + ("ВКЛ" if net_line else "ВЫКЛ"))
		net_line_on = net_line
		net_l.visible = net_line_on and net_l.visible


## Текущий язык в настройках: «ЯЗЫК · DEUTSCH».
func set_language_label(code: String) -> void:
	if is_instance_valid(lang_btn):
		lang_btn.text = _t("ЯЗЫК") + " · " + L10N.name_of(code)


## Сменить язык на лету: переводим все статические подписи и перерисовываем.
func refresh_language() -> void:
	if is_instance_valid(nick_edit) and nick_placeholder_raw:
		nick_edit.placeholder_text = _t("ВАШ НИК")
	for pair in _static_texts:
		var node = pair[0]
		# пустой исходник — подпись заполняется кодом (рекорд, статусы),
		# её нельзя затирать пустотой при смене языка
		if String(pair[1]) == "":
			continue
		if is_instance_valid(node):
			node.text = _t(String(pair[1]))
	queue_redraw()


## Канал обновлений: стабильный или бета (отдельный манифест).
func set_channel(beta: bool) -> void:
	if is_instance_valid(channel_btn):
		channel_btn.text = _t("КАНАЛ: БЕТА" if beta else "КАНАЛ: СТАБИЛЬНЫЙ")


func set_menu_update(text: String) -> void:
	if is_instance_valid(upd_menu_l):
		upd_menu_l.text = _t(text)


func set_version_line(text: String) -> void:
	if is_instance_valid(upd_ver):
		upd_ver.text = _t(text)


## text — строка состояния, btn — надпись на кнопке, bar — прогресс 0..1 или <0.
func set_update(text: String, btn: String, enabled: bool, bar: float) -> void:
	if not is_instance_valid(upd_btn):
		return
	upd_text.text = _t(text)
	upd_btn.text = _t(btn)
	upd_btn.disabled = not enabled
	upd_progress = bar
	queue_redraw()


func _build_pause() -> void:
	pause_title = _label("pause", "ПАУЗА", Vector2(0, 132), Vector2(1280, 72), 54,
		Color(0.92, 0.89, 0.81))
	_button("pause", "ПРОДОЛЖИТЬ", Vector2(400, 268), Vector2(480, 54), "resume")
	save_btns.append(_button("pause", "СОХРАНИТЬ", Vector2(400, 336), Vector2(480, 54), "save"))
	save_btns.append(_button("pause", "СОХРАНИТЬ И ВЫЙТИ", Vector2(400, 404), Vector2(480, 54), "save_quit"))
	_button("pause", "В МЕНЮ", Vector2(400, 472), Vector2(480, 54), "menu")
	_button("pause", "ВЫХОД ИЗ ИГРЫ", Vector2(400, 540), Vector2(480, 54), "quit")
	pause_status = _label("pause", "", Vector2(0, 638), Vector2(1280, 20), 11,
		Color(0.75, 0.85, 0.55))


func set_pause_save(can: bool) -> void:
	for b in save_btns:
		b.visible = can
		b.disabled = not can


func set_pause_status(text: String) -> void:
	pause_status.text = _t(text)


## «Затмение»: экран темнеет в красное, пока идёт финальная фаза боя.
func set_eclipse(on: bool) -> void:
	eclipse_on = on
	queue_redraw()


## Подсказка про нож: доступна только когда полоска красная и нож ещё не брали.
func set_knife_ready(on: bool) -> void:
	knife_ready = on
	if not on:
		knife_progress = 0.0
	knife_l.visible = on and _is_game_screen()
	knife_keys_l.visible = knife_l.visible
	if on:
		var pulse := 0.7 + 0.3 * sin(t * 4.0)
		knife_l.modulate.a = pulse
	queue_redraw()


func set_knife_progress(k: float) -> void:
	knife_progress = clampf(k, 0.0, 1.0)
	queue_redraw()


## «Кто что умеет» на первых секундах боя: семь секунд и гаснет само.
func show_roles(text: String) -> void:
	# легенда заменена модулем умений; метод оставлен для совместимости вызовов
	roles_time = 0.0
	if is_instance_valid(roles_l):
		roles_l.visible = false


## Строка качества связи в бою: 0 — норма, 1 — нестабильно, 2 — пропало.
func set_net_status(text: String, level: int) -> void:
	if not is_instance_valid(net_l):
		return
	net_l.text = _t(text)
	var col := Color(0.62, 0.78, 0.60)
	if level == 1:
		col = Color(0.95, 0.80, 0.42)
	elif level >= 2:
		col = Color(0.96, 0.45, 0.34)
	net_l.add_theme_color_override("font_color", col)


## Крупное предупреждение о связи в стиле Garry's Mod: красный заголовок сверху
## по центру и строка «ждём сервер» под ним.
func set_net_alert(title: String, sub: String, level: int) -> void:
	if not is_instance_valid(net_alert_l):
		return
	net_alert_on = title != ""
	net_alert_level = level
	net_alert_l.text = _t(title)
	net_wait_l.text = _t(sub)
	var col := Color(0.95, 0.26, 0.20)
	if level <= 1:
		col = Color(0.96, 0.72, 0.30)
	elif level >= 3:
		col = Color(1.0, 0.18, 0.12)
	net_alert_l.add_theme_color_override("font_color", col)
	var in_game := _is_game_screen()
	net_alert_l.visible = net_alert_on and in_game
	net_wait_l.visible = net_alert_on and sub != "" and in_game
	if net_alert_l.visible:
		net_alert_l.modulate.a = 0.78 if level < 2 else 1.0
	queue_redraw()


func set_save_available(v: bool) -> void:
	continue_btn.disabled = not v


func _build_card() -> void:
	big_l = _label("card", "", Vector2(0, 226), Vector2(1280, 90), 54, Color(0.92, 0.88, 0.80))
	big2_l = _label("card", "", Vector2(0, 322), Vector2(1280, 150), 22, Color(0.78, 0.74, 0.66))
	retry_btn = _button("card", "ЕЩЁ РАЗ", Vector2(386, 556), Vector2(240, 56), "restart")
	to_menu_btn = _button("card", "В МЕНЮ", Vector2(654, 556), Vector2(240, 56), "menu")
	hint_l = _label("card", "", Vector2(0, 644), Vector2(1280, 30), 17, Color(0.62, 0.58, 0.50))


func _build_cards() -> void:
	pass


func show_boss(name: String, hp: int, max_hp_value: int) -> void:
	boss_active = true
	boss_hp = hp
	boss_max = maxi(1, max_hp_value)
	boss_l.text = _t(name)
	boss_l.visible = mode == "prologue" or mode == "battle" or mode == "survival" or mode == "victory"
	queue_redraw()


func set_boss_hp(hp: int) -> void:
	boss_hp = clampi(hp, 0, boss_max)
	queue_redraw()


func clear_boss() -> void:
	boss_active = false
	boss_hp = 0
	boss_l.text = ""
	boss_l.visible = false
	queue_redraw()


func set_record(n: int) -> void:
	if n > 0:
		record_l.text = _t("РЕКОРД ВЫЖИВАНИЯ: ВОЛНА %d" % n)
	else:
		record_l.text = ""


## Ники слотов: подписываем ими бойцов в бою.
## Выход в меню: в одиночной игре не должно оставаться ников и плашек
## от сетевой сессии.
func reset_net() -> void:
	nicks.clear()
	net_line_on = false
	net_alert_on = false
	if is_instance_valid(net_l):
		net_l.text = ""
		net_l.visible = false
	if is_instance_valid(net_alert_l):
		net_alert_l.text = ""
		net_alert_l.visible = false
	if is_instance_valid(net_wait_l):
		net_wait_l.text = ""
		net_wait_l.visible = false
	queue_redraw()


func set_nicks(d: Dictionary) -> void:
	nicks = d.duplicate()
	queue_redraw()


func get_nick_text() -> String:
	return nick_edit.text if is_instance_valid(nick_edit) else ""


func set_nick_text(v: String) -> void:
	if is_instance_valid(nick_edit):
		nick_edit.text = v


## Хост крутит настройки и кикает, гость видит кнопку «готов».
## В бою лобби-кнопки не показываем никогда: событие сети (переподключение,
## отвалившийся игрок) приходит и во время игры, а раньше кик всплывал посреди боя.
func set_lobby_role(is_host: bool, ready_on: bool) -> void:
	lobby_is_host = is_host
	var in_lobby: bool = mode == "lobby"
	if is_instance_valid(ready_btn):
		ready_btn.visible = in_lobby and not is_host
		ready_btn.text = _t("ГОТОВ" if ready_on else "Я ГОТОВ")
	if is_instance_valid(start_btn):
		start_btn.visible = in_lobby and is_host
	if is_instance_valid(lobby_set_title):
		lobby_set_title.visible = in_lobby and is_host
	for b in lobby_set_btns:
		b.visible = in_lobby and is_host
	for kb in kick_btns:
		kb.visible = in_lobby and is_host and _slot_taken(int(kb.get_meta("slot", 0)))
	_refresh_lobby_rows()


## Занят ли слот — по последнему составу из игры.
func _slot_taken(slot: int) -> bool:
	for i in lobby_roster.size():
		if int(lobby_roster[i].get("slot", -1)) == slot:
			return bool(lobby_roster[i].get("taken", false))
	return false


## Настройки, которые пришли из игры: подписи строк у хоста, у гостя их нет.
func set_lobby_settings(d: Dictionary, editable: bool) -> void:
	lobby_settings = d.duplicate()
	if not is_instance_valid(start_btn):
		return
	var mode_name: String = "СЮЖЕТ" if String(d.get("mode", "story")) == "story" else "ВЫЖИВАНИЕ"
	var diff_name: String = "ОБЫЧНО" if int(d.get("diff", 0)) == 0 else "ЖЁСТКО"
	var ff_name: String = "ВКЛ" if bool(d.get("ff", true)) else "ВЫКЛ"
	var hp_name: String = str(int(d.get("hp", 10)))
	var texts := [
		"РЕЖИМ: %s" % mode_name,
		"СЛОЖНОСТЬ: %s" % diff_name,
		"СВОЙ ОГОНЬ: %s" % ff_name,
		"СЕРДЕЦ У ОТРЯДА: %s" % hp_name,
	]
	for i in mini(lobby_set_btns.size(), texts.size()):
		lobby_set_btns[i].text = _t(texts[i])
		lobby_set_btns[i].disabled = not editable
	lobby_set_title.text = _t("НАСТРОЙКИ ХОЗЯИНА") if editable else ""


## Состав комнаты: список словарей {slot, text, color, taken}.
func set_lobby_info(ip_text: String, extra: String, roster: Array) -> void:
	ip_value.text = ip_text
	ip_extra.text = _t(extra)
	lobby_roster = roster.duplicate()
	_refresh_lobby_rows()


## Кто вы в комнате: «ВЫ: 2 · СИНИЙ · САПЁР».
func set_lobby_me(text: String) -> void:
	if is_instance_valid(lobby_me_l):
		lobby_me_l.text = _t(text)


func _refresh_lobby_rows() -> void:
	var occupied := 0
	for i in mini(lobby_rows.size(), lobby_roster.size()):
		var d: Dictionary = lobby_roster[i]
		var l: Label = lobby_rows[i]
		l.text = _t(String(d.get("text", "")))
		var c: Color = d.get("color", Color(0.88, 0.85, 0.77))
		var alive: bool = bool(d.get("taken", false))
		l.add_theme_color_override("font_color",
			Color(c.r, c.g, c.b, 1.0) if alive else Color(0.42, 0.40, 0.36))
		if alive:
			occupied += 1
	if is_instance_valid(lobby_head_l):
		lobby_head_l.text = _t("КОМНАТА · %d/4" % occupied)
	for kb in kick_btns:
		kb.visible = mode == "lobby" and lobby_is_host and _slot_taken(int(kb.get_meta("slot", 0)))


func set_survival(wave: int, alive: int) -> void:
	timer_l.text = _t("ВОЛНА %d" % wave)
	wave_l.text = _t("ВРАГОВ %d" % alive)


## Бар: экран между главами. Четыре сердца — у выбывших гаснут навсегда.
func show_bar(names: Array, alive: Array, lines: Array) -> void:
	bar_names = names.duplicate()
	bar_alive = alive.duplicate()
	bar_lines = lines.duplicate()
	queue_redraw()


# ------------------------------------------------------------- состояния ---

func set_mode(m: String) -> void:
	mode = m
	var screen_of := {
		"menu": "menu", "hub": "hub", "connect": "connect", "lobby": "lobby",
		"settings": "settings", "pause": "pause",
		"prologue": "game", "battle": "game", "survival": "game", "victory": "game",
		"letter": "letter", "final": "card", "defeat": "card", "bar": "bar",
	}
	var want: String = screen_of.get(m, "game")
	for key in screens:
		var vis: bool = key == want
		for n in screens[key]:
			if is_instance_valid(n):
				n.visible = vis
	# мелочи поверх групп
	if want == "game":
		name_l.visible = sub_alpha > 0.02
		line_l.visible = sub_alpha > 0.02
		wave_l.visible = m == "battle" or m == "survival"
		boss_l.visible = boss_active
		timer_l.visible = timer_enabled
		# сетевые строки живут только в бою
		net_l.visible = (m == "battle" or m == "survival" or m == "prologue") and net_line_on
		net_alert_l.visible = net_alert_on and (m == "battle" or m == "survival" or m == "prologue")
		net_wait_l.visible = net_alert_l.visible and net_wait_l.text != ""
		knife_l.visible = knife_ready
		knife_keys_l.visible = knife_ready
		roles_l.visible = false
	if want == "card":
		retry_btn.visible = can_retry
	if want == "connect":
		ip_edit.grab_focus()
		ip_edit.caret_column = ip_edit.text.length()
	queue_redraw()


var can_retry := true


func set_can_retry(v: bool) -> void:
	can_retry = v
	if mode == "final" or mode == "defeat":
		retry_btn.visible = v


func set_status(where: String, text: String) -> void:
	match where:
		"hub":
			hub_status.text = _t(text)
		"connect":
			conn_status.text = _t(text)
		"lobby":
			lobby_status.text = _t(text)


## Кнопка старта заблокирована, пока в лобби один хост: так никто случайно
## не начнёт игру из одного бойца, пока друзья ещё подключаются.
func set_lobby_count(n: int) -> void:
	if not is_instance_valid(start_btn):
		return
	start_btn.disabled = n <= 1
	if n <= 1:
		start_btn.text = _t("ЖДЁМ ИГРОКОВ")
	else:
		start_btn.text = _t("НАЧАТЬ ИГРУ · %d БОЙЦА" % n)


func focus_ip() -> void:
	ip_edit.grab_focus()
	ip_edit.caret_column = ip_edit.text.length()


func get_ip_text() -> String:
	return ip_edit.text


func _on_ip_text_submitted(txt: String) -> void:
	action.emit("join_submit", txt)


func set_hp(v: int, m: int) -> void:
	if v < hp:
		hp_pulse = 1.0
	hp = v
	max_hp = m
	if hp_shown < float(hp):
		hp_shown = float(hp)


func set_timer(v: float) -> void:
	timer_value = v
	timer_l.text = _fmt(v)


func set_timer_visible(v: bool) -> void:
	timer_enabled = v
	timer_l.visible = v and (mode == "prologue" or mode == "battle" or mode == "survival" or mode == "victory")


func set_objective(s: String) -> void:
	objective = s
	obj_l.text = _t(s)


func set_wave(s: String) -> void:
	wave = s
	wave_l.text = _t(s)


func set_buff(s: String) -> void:
	buff_l.text = _t(s)


func _is_game_screen() -> bool:
	return mode == "prologue" or mode == "battle" or mode == "survival" or mode == "victory"


## Смотрит ли кто-то в бинокль — для автотестов и отладки.
func scout_visible() -> bool:
	return game != null and bool(game.scout_on)


func set_subtitle(who: String, col: Color, txt: String) -> void:
	if txt == "":
		sub_fade = true
		return
	sub_fade = false
	sub_text = txt
	sub_color = col
	sub_alpha = 1.0
	name_l.text = _t(who)
	name_l.add_theme_color_override("font_color", col)
	line_l.text = _t(txt)
	name_l.modulate.a = 1.0
	line_l.modulate.a = 1.0
	var in_game := _is_game_screen()
	name_l.visible = in_game
	line_l.visible = in_game


func show_letter(title: String, body: String, footer: String) -> void:
	# тело храним уже переведённым: иначе печать по символам считает длину
	# русского оригинала и обрезает перевод (у de/fr он на 20–30% длиннее)
	letter_body = _t(body)
	letter_footer = _t(footer)
	letter_chars = 0.0
	letter_done = false
	paper_title_l.text = _t(title)
	paper_body_l.text = letter_body
	paper_body_l.visible_characters = 0
	paper_foot_l.text = ""
	paper_foot_l.visible = false
	letter_btn.visible = false


func skip_letter() -> void:
	letter_chars = 99999.0
	letter_done = true
	paper_body_l.visible_characters = -1
	paper_foot_l.visible = true
	paper_foot_l.text = letter_footer
	letter_btn.visible = true


func show_card(title: String, sub: String, hint: String, is_defeat := false) -> void:
	big_l.text = _t(title)
	big_l.add_theme_color_override("font_color",
		Color(0.86, 0.32, 0.28) if is_defeat else Color(0.92, 0.88, 0.80))
	big2_l.text = _t(sub)
	hint_l.text = _t(hint)


# ------------------------------------------------------------------- тик ---

func _process(delta: float) -> void:
	t += delta
	hp_shown = move_toward(hp_shown, float(hp), delta * 6.0)
	hp_pulse = maxf(0.0, hp_pulse - delta * 2.5)

	if sub_fade and sub_alpha > 0.0:
		sub_alpha = maxf(0.0, sub_alpha - delta * 3.2)
		name_l.modulate.a = sub_alpha
		line_l.modulate.a = sub_alpha
		if sub_alpha <= 0.02:
			name_l.visible = false
			line_l.visible = false

	if mode == "letter" and not letter_done:
		letter_chars += delta * 52.0
		var total := letter_body.length()
		paper_body_l.visible_characters = int(minf(letter_chars, float(total)))
		if letter_chars >= float(total) + 8.0:
			letter_done = true
			paper_foot_l.visible = true
			paper_foot_l.text = _t(Lore.LETTER_FOOTER)
			letter_btn.visible = true

	if roles_time > 0.0:
		roles_time = maxf(0.0, roles_time - delta)
		if roles_time <= 0.0:
			roles_l.visible = false
		elif roles_time < 2.0 and is_instance_valid(roles_l):
			roles_l.modulate.a = roles_time * 0.5
	queue_redraw()


func _fmt(v: float) -> String:
	var s: int = int(ceil(maxf(0.0, v)))
	return "%d:%02d" % [s / 60, s % 60]


# --------------------------------------------------------------- отрисовка ---

func _draw() -> void:
	var full := Rect2(0.0, 0.0, 1280.0, 720.0)
	if mode == "menu":
		draw_rect(full, Color(0.02, 0.02, 0.03, 0.62))
		draw_rect(Rect2(0.0, 196.0, 1280.0, 2.0), Color(0.85, 0.78, 0.62, 0.28))
	elif mode == "pause":
		# скрим и панель: боевой HUD в паузе не рисуем вообще
		draw_rect(full, UITheme.SCRIM)
		draw_rect(Rect2(360.0, 108.0, 560.0, 500.0), UITheme.PANEL)
		draw_rect(Rect2(360.0, 108.0, 560.0, 2.0), UITheme.BRASS)
		draw_rect(Rect2(360.0, 108.0, 560.0, 500.0), UITheme.GRID_LINE, false, 1.0)
	elif mode == "lobby":
		_draw_lobby_panels()
		_draw_nicks()
	elif mode == "hub" or mode == "connect" or mode == "settings":
		draw_rect(full, Color(0.02, 0.02, 0.03, 0.70))
		draw_rect(Rect2(282.0, 76.0, 716.0, 568.0), Color(0.035, 0.035, 0.04, 0.72))
		draw_rect(Rect2(282.0, 76.0, 716.0, 568.0), Color(0.45, 0.40, 0.30, 0.55), false, 1.0)
		draw_rect(Rect2(282.0, 76.0, 716.0, 3.0), Color(0.85, 0.72, 0.42, 0.55))
		if mode == "settings":
			draw_rect(Rect2(320.0, 396.0, 640.0, 1.0), Color(0.45, 0.40, 0.30, 0.45))
			if upd_progress >= 0.0:
				draw_rect(Rect2(320.0, 499.0, 672.0, 4.0), UITheme.RAISED)
				draw_rect(Rect2(320.0, 499.0, 672.0 * clampf(upd_progress, 0.0, 1.0), 4.0),
					UITheme.BRASS)
	elif mode == "letter":
		draw_rect(full, Color(0.02, 0.02, 0.03, 0.86))
		draw_rect(Rect2(186.0, 62.0, 908.0, 548.0), Color(0.0, 0.0, 0.0, 0.45))
		draw_rect(Rect2(180.0, 56.0, 920.0, 548.0), Color(0.855, 0.825, 0.735))
		draw_rect(Rect2(180.0, 56.0, 920.0, 5.0), Color(0.70, 0.64, 0.51))
		draw_rect(Rect2(180.0, 598.0, 920.0, 2.0), Color(0.70, 0.64, 0.51))
	elif mode == "final":
		draw_rect(full, Color(0.01, 0.01, 0.02, 0.93))
	elif mode == "bar":
		_draw_bar()
	elif mode == "defeat":
		draw_rect(full, Color(0.055, 0.012, 0.012, 0.82))
	else:
		_draw_scout()
		_draw_hud_bands()
		_draw_hearts()
		_draw_skills()
		_draw_boss()
		_draw_net_alert()
		_draw_knife()
		_draw_down()
		_draw_wounded()
		if eclipse_on:
			draw_rect(full, Color(0.12, 0.005, 0.0, 0.34))
			draw_rect(Rect2(0.0, 0.0, 1280.0, 5.0), Color(0.95, 0.30, 0.20, 0.5))
			draw_rect(Rect2(0.0, 715.0, 1280.0, 5.0), Color(0.95, 0.30, 0.20, 0.5))
		_draw_nicks()
		_draw_subtitle()
	if game != null and bool(game.debug_walls) and is_instance_valid(game.arena):
		for w in game.arena.WALLS:
			draw_rect(w["r"], Color(1.0, 0.0, 0.9, 0.9), false, 2.0)


## Верхняя и нижняя полосы HUD: лёгкое затемнение, чтобы подписи читались
## на любом фоне, но центр боя оставался свободным.
func _draw_hud_bands() -> void:
	for i in 12:
		var a: float = 0.42 * (1.0 - float(i) / 12.0)
		draw_rect(Rect2(0.0, float(i) * 9.0, 1280.0, 9.0),
			Color(0.024, 0.036, 0.047, a))
	draw_rect(Rect2(0.0, 0.0, 1280.0, 2.0), Color(0.024, 0.036, 0.047, 0.6))
	draw_rect(Rect2(0.0, 592.0, 1280.0, 128.0), Color(0.024, 0.036, 0.047, 0.55))
	draw_rect(Rect2(40.0, 592.0, 880.0, 2.0), UITheme.HAIRLINE)


## Модуль умений: 4 ячейки — роль, клавиша, кольцо готовности. Заменяет
## семисекундную стену текста и показывает состояние всегда, а не по таймеру.
func _draw_skills() -> void:
	if game == null or not is_instance_valid(game):
		return
	var list: Array = game.players
	if list.is_empty():
		return
	var x := 996.0
	var y := 128.0
	var w := 244.0
	var rows: int = clampi(list.size(), 1, 4)
	var h := 38.0 + float(rows) * 52.0
	draw_rect(Rect2(x, y, w, h), Color(0.039, 0.055, 0.071, 0.78))
	draw_rect(Rect2(x, y, w, h), UITheme.GRID_LINE, false, 1.0)
	draw_rect(Rect2(x, y, w, 2.0), UITheme.BRASS)
	draw_string(UITheme.mono(10), Vector2(x + 14.0, y + 18.0), _t("УМЕНИЯ"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UITheme.BRASS)
	for i in rows:
		var p = list[i]
		if not is_instance_valid(p):
			continue
		var rid := clampi(int(p.role_id), 0, 3)
		var ry := y + 30.0 + float(i) * 52.0
		var col: Color = UITheme.role_color(rid)
		draw_rect(Rect2(x + 12.0, ry + 6.0, 3.0, 36.0), col)
		draw_string(UITheme.display(500), Vector2(x + 26.0, ry + 22.0),
			_t(String(Lore.ROLES[rid])), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.BONE)
		draw_string(UITheme.mono(10), Vector2(x + 26.0, ry + 38.0),
			_t(String(Lore.ABILITY_KEYS[rid])), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UITheme.MUTED)
		var frac := _role_ready_frac(rid)
		var state := _t(String(Lore.ROLE_SHORT[rid]))
		var ready := frac >= 0.995
		var state_col: Color = UITheme.ALIVE if ready else (UITheme.BRASS if frac > 0.02 else UITheme.DIM)
		draw_string(UITheme.mono(10), Vector2(x + w - 128.0, ry + 20.0), state,
			HORIZONTAL_ALIGNMENT_RIGHT, 68.0, 10, state_col)
		var cx := x + w - 26.0
		var cy := ry + 24.0
		draw_arc(Vector2(cx, cy), 10.0, 0.0, TAU, 24, UITheme.DIM, 2.0)
		if frac > 0.02:
			draw_arc(Vector2(cx, cy), 10.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(frac, 0.0, 1.0),
				24, state_col, 2.0)


func _role_ready_frac(rid: int) -> float:
	match rid:
		0:
			return clampf(float(game.order_ready()), 0.0, 1.0)
		1:
			var hold := float(game.mine_hold_ratio())
			if hold > 0.0:
				return clampf(hold, 0.0, 1.0)
			return 1.0 if int(game.mines_left()) > 0 else 0.0
		2:
			var raise := float(game.raise_hold_ratio())
			if raise > 0.0:
				return clampf(raise, 0.0, 1.0)
			return 1.0 if game.raise_ready() else 0.0
		3:
			return 1.0
	return 0.0


## Казарма: две полупрозрачные панели поверх комнаты. Комнату рисует
## barracks.gd в мире, поэтому фон здесь не заливаем — только панели.
func _draw_lobby_panels() -> void:
	if lobby_is_host:
		draw_rect(Rect2(32.0, 100.0, 328.0, 430.0), Color(0.045, 0.042, 0.038, 0.86))
		draw_rect(Rect2(32.0, 100.0, 328.0, 2.0), Color(0.85, 0.72, 0.42, 0.55))
		draw_rect(Rect2(32.0, 100.0, 328.0, 430.0), Color(0.40, 0.35, 0.26, 0.35), false, 1.0)
	draw_rect(Rect2(906.0, 100.0, 344.0, 462.0), Color(0.045, 0.042, 0.038, 0.88))
	draw_rect(Rect2(906.0, 100.0, 344.0, 2.0), Color(0.85, 0.72, 0.42, 0.55))
	draw_rect(Rect2(906.0, 100.0, 344.0, 462.0), Color(0.40, 0.35, 0.26, 0.35), false, 1.0)
	draw_rect(Rect2(918.0, 278.0, 320.0, 1.0), Color(0.42, 0.37, 0.28, 0.45))
	draw_rect(Rect2(918.0, 406.0, 320.0, 1.0), Color(0.42, 0.37, 0.28, 0.45))
	# подпись под панелью состава: кто есть кто
	draw_string( UITheme.font(12) , Vector2(918.0, 290.0), _t("СОСТАВ"), HORIZONTAL_ALIGNMENT_LEFT,
		320.0, 12, Color(0.62, 0.58, 0.48))


## «Отряд на нуле»: один лежит, у медика пятнадцать секунд и полторы на
## подъём. Панель крупная: в этот момент смотреть больше некуда.
func _draw_down() -> void:
	if game == null or int(game.down_index) < 0:
		return
	var who := "БОЕЦ"
	var fallen = game.player_at(int(game.down_index))
	if fallen != null:
		who = String(fallen.role)
	var left: float = maxf(0.0, float(game.down_t))
	var k: float = game.down_time_ratio()
	var r := Rect2(250.0, 200.0, 730.0, 112.0)
	draw_rect(r, Color(0.06, 0.01, 0.01, 0.80))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), Color(0.95, 0.30, 0.22, 0.9))
	var blink: float = 0.65 + 0.35 * sin(t * 6.0)
	draw_string( UITheme.font(26) , Vector2(r.position.x, r.position.y + 32.0),
		_t("%s УПАЛ" % who), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26,
		Color(0.98, 0.34, 0.26, blink))
	var sub := ""
	if game.raise_ready():
		sub = "ДЕРЖИ %s — ПОДЪЁМ %d%%" % [String(Lore.ABILITY_KEYS[2]),
			int(round(game.raise_hold_ratio() * 100.0))]
	elif game.raise_near():
		sub = "РЯДОМ · ПОДЪЁМ %d%%" % int(round(game.raise_hold_ratio() * 100.0))
	else:
		sub = "ПОДОЙДИ И СТОЙ РЯДОМ · %d С" % int(ceil(left))
	draw_string( UITheme.font(18) , Vector2(r.position.x, r.position.y + 62.0),
		_t(sub), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.95, 0.82, 0.55))
	# кто возится с ним и почему у этого бойца молчит оружие
	var actor = game.player_at(int(game.raise_actor))
	if actor != null:
		draw_string( UITheme.font(14) , Vector2(r.position.x, r.position.y + 86.0),
			_t("ПОДНИМАЕТ %s · ОРУЖИЕ В СТОРОНУ" % String(actor.role)),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(0.78, 0.55, 0.44))
	var bx := r.position.x + 40.0
	var bw := r.size.x - 80.0
	draw_rect(Rect2(bx, r.end.y - 14.0, bw, 6.0), Color(0.22, 0.08, 0.06, 0.9))
	draw_rect(Rect2(bx, r.end.y - 14.0, bw * k, 6.0), Color(0.95, 0.32, 0.24, 0.95))


## Раненый (глава 4): его не поднять — его несут двое. Панель говорит,
## кто именно несёт и сколько он ещё протянет, если никто не взялся.
func _draw_wounded() -> void:
	if game == null or int(game.wounded_index) < 0:
		return
	var who := "БОЕЦ"
	var body = game.player_at(int(game.wounded_index))
	if body != null:
		who = String(body.role)
	var carried: bool = game.carry_ids.size() >= 2
	var r := Rect2(250.0, 200.0, 730.0, 112.0)
	draw_rect(r, Color(0.06, 0.03, 0.01, 0.82))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), Color(0.96, 0.55, 0.22, 0.9))
	var blink: float = 0.65 + 0.35 * sin(t * 5.0)
	draw_string( UITheme.font(26) , Vector2(r.position.x, r.position.y + 32.0),
		_t("%s РАНЕН" % who), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26,
		Color(0.98, 0.62, 0.26, blink))
	var sub := ""
	if carried:
		sub = "НЕСУТ · 55% ШАГА"
	elif game.carry_ids.size() == 1:
		sub = "ОДИН НЕ УДЕРЖИТ · НУЖЕН ВТОРОЙ · %d С" % int(ceil(float(game.wounded_t)))
	else:
		sub = "НУЖНЫ ДВОЕ · %d С" % int(ceil(float(game.wounded_t)))
	draw_string( UITheme.font(18) , Vector2(r.position.x, r.position.y + 62.0),
		_t(sub), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.95, 0.84, 0.60))
	var names: Array = []
	for i in game.carry_ids:
		var carrier = game.player_at(int(i))
		if carrier != null:
			names.append(String(carrier.role))
	if not names.is_empty():
		draw_string( UITheme.font(14) , Vector2(r.position.x, r.position.y + 86.0),
			_t("ДЕРЖАТ: %s" % " · ".join(names)),
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, Color(0.82, 0.62, 0.42))
	var k: float = game.wounded_ratio()
	var bx := r.position.x + 40.0
	var bw := r.size.x - 80.0
	draw_rect(Rect2(bx, r.end.y - 14.0, bw, 6.0), Color(0.20, 0.12, 0.05, 0.9))
	draw_rect(Rect2(bx, r.end.y - 14.0, bw * k, 6.0), Color(0.96, 0.58, 0.22, 0.95))


## Ники над бойцами: в сети видно, кто где, без всяких стрелок.
func _draw_nicks() -> void:
	if game == null or nicks.is_empty():
		return
	for p in game.players:
		if not is_instance_valid(p):
			continue
		var who: String = String(nicks.get(int(p.index), ""))
		if who == "":
			continue
		var col: Color = p.color if p.color != null else Color.WHITE
		var nx: float = clampf(p.global_position.x, 80.0, 955.0)
		draw_string(UITheme.font(13), Vector2(nx - 70.0, p.global_position.y - 30.0), who,
			HORIZONTAL_ALIGNMENT_CENTER, 140.0, 13, Color(col.r, col.g, col.b, 0.92))


## Бинокль новобранца: края экрана уходят в темноту, остаётся окно.## Экран общий на четверых, поэтому затемнение мягкое: играть не мешает.
func _draw_scout() -> void:
	if game == null or not game.scout_on:
		return
	var dark := Color(0.01, 0.012, 0.02, 0.70)
	draw_rect(Rect2(0.0, 0.0, 1280.0, 104.0), dark)
	draw_rect(Rect2(0.0, 616.0, 1280.0, 104.0), dark)
	draw_rect(Rect2(0.0, 104.0, 176.0, 512.0), dark)
	draw_rect(Rect2(1104.0, 104.0, 176.0, 512.0), dark)
	draw_arc(Vector2(640.0, 360.0), 470.0, PI * 0.86, PI * 1.14, 40,
		Color(0.55, 0.86, 0.96, 0.22), 2.0)
	draw_arc(Vector2(640.0, 360.0), 470.0, -PI * 0.14, PI * 0.14, 40,
		Color(0.55, 0.86, 0.96, 0.22), 2.0)
	var lines: PackedStringArray = String(game.scout_text).split("\n")
	var y := 136.0
	for ln in lines:
		if String(ln) != "":
			draw_string( UITheme.font(18) , Vector2(0.0, y), _t(String(ln)),
				HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 18, Color(0.74, 0.93, 0.98))
			y += 24.0


## Полоса «сколько ещё держать» под подсказкой про нож.
func _draw_knife() -> void:
	if not knife_ready:
		return
	var w := 420.0
	var x := 640.0 - w * 0.5
	var y := 552.0
	draw_rect(Rect2(x - 1.0, y - 1.0, w + 2.0, 8.0), Color(0.05, 0.02, 0.02, 0.7))
	draw_rect(Rect2(x, y, w, 6.0), Color(0.20, 0.10, 0.08, 0.9))
	if knife_progress > 0.0:
		draw_rect(Rect2(x, y, w * knife_progress, 6.0), Color(0.96, 0.42, 0.22, 0.95))


## Плашка с предупреждением о связи: тёмная полоса, красные линии и бегущий
## индикатор «ждём сервер» — как в Garry's Mod при потере соединения.
func _draw_net_alert() -> void:
	if not net_alert_on:
		return
	var y0 := 104.0
	var h := 92.0 if net_wait_l.text != "" else 62.0
	var r := Rect2(250.0, y0, 730.0, h)
	draw_rect(r, Color(0.05, 0.01, 0.01, 0.72))
	var line := Color(0.92, 0.26, 0.20, 0.90 if net_alert_level >= 2 else 0.55)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 2.0)), line)
	draw_rect(Rect2(r.position + Vector2(0.0, r.size.y - 2.0), Vector2(r.size.x, 2.0)), line)
	if net_alert_level >= 2:
		# бегущая полоса ожидания — как индикатор загрузки в GMod
		var w := 190.0
		var x := r.position.x + 4.0 + fmod(t * 300.0, r.size.x - w - 8.0)
		draw_rect(Rect2(x, r.end.y - 7.0, w, 3.0), Color(0.95, 0.45, 0.28, 0.8))


## Бар между главами: стол, четыре сердца, у выбывших погасли навсегда.
func _draw_bar() -> void:
	draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.015, 0.013, 0.012, 0.97))
	# стойка: доски и тёмная кромка
	draw_rect(Rect2(0.0, 470.0, 1280.0, 250.0), Color(0.075, 0.055, 0.038))
	draw_rect(Rect2(0.0, 470.0, 1280.0, 6.0), Color(0.16, 0.12, 0.08))
	for i in 6:
		var y: float = 486.0 + float(i) * 34.0
		draw_line(Vector2(0.0, y), Vector2(1280.0, y), Color(0.05, 0.038, 0.028, 0.9), 2.0)
	# лампа над стойкой: тёплое пятно, а не серый диск
	for i in 4:
		var rr: float = 230.0 - float(i) * 44.0
		draw_circle(Vector2(640.0, 150.0), rr, Color(0.95, 0.74, 0.36, 0.022))
	draw_string( UITheme.font(30) , Vector2(0.0, 84.0), _t("БАР"),
		HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 30, Color(0.86, 0.80, 0.64))
	var n: int = bar_names.size()
	for i in n:
		var x: float = 640.0 - float(n - 1) * 138.0 + float(i) * 276.0
		var alive: bool = i < bar_alive.size() and bool(bar_alive[i])
		var col := Color(0.88, 0.34, 0.28) if alive else Color(0.28, 0.25, 0.24)
		_heart(Vector2(x, 300.0), 26.0, col)
		if not alive:
			# погасшее сердце перечёркнуто
			draw_line(Vector2(x - 30.0, 268.0), Vector2(x + 30.0, 332.0),
				Color(0.55, 0.50, 0.44, 0.85), 3.0)
			draw_line(Vector2(x + 30.0, 268.0), Vector2(x - 30.0, 332.0),
				Color(0.55, 0.50, 0.44, 0.85), 3.0)
		var name_y: float = 366.0
		draw_string( UITheme.font(16) , Vector2(x - 130.0, name_y),
			_t(String(bar_names[i])) if i < bar_names.size() else "",
			HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16,
			Color(0.80, 0.76, 0.66) if alive else Color(0.42, 0.38, 0.34))
	var y2 := 556.0
	for ln in bar_lines:
		ln = _t(String(ln))
		draw_string( UITheme.font(18) , Vector2(0.0, y2), String(ln),
			HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 18, Color(0.82, 0.76, 0.62))
		y2 += 26.0
	draw_string( UITheme.font(16) , Vector2(0.0, 686.0), _t("ENTER — ДАЛЬШЕ"),
		HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 16, Color(0.55, 0.52, 0.44))


func _draw_boss() -> void:
	if not boss_active or boss_hp <= 0:
		return
	var w := 460.0
	var x := 640.0 - w * 0.5
	var y := 96.0
	var f: float = clampf(float(boss_hp) / float(boss_max), 0.0, 1.0)
	draw_rect(Rect2(x - 2.0, y - 2.0, w + 4.0, 16.0), Color(0.02, 0.02, 0.03, 0.75))
	draw_rect(Rect2(x, y, w, 12.0), Color(0.12, 0.06, 0.05, 0.9))
	draw_rect(Rect2(x, y, w * f, 12.0), Color(0.86, 0.26, 0.20, 0.95))
	draw_rect(Rect2(x, y, w * f, 4.0), Color(1.0, 0.55, 0.4, 0.5))
	draw_rect(Rect2(x - 2.0, y - 2.0, w + 4.0, 16.0), Color(0.55, 0.30, 0.22, 0.8), false, 1.0)


## Сердца — бирки на верёвке: счёт числом рядом, урон не масштабирует ряд.
func _draw_hearts() -> void:
	var total: int = maxi(1, max_hp)
	var filled: float = clampf(hp_shown, 0.0, float(total))
	var tag_w := 15.0
	var gap := 6.0
	var row_w := float(total) * (tag_w + gap) - gap
	var x0 := 640.0 - row_w * 0.5 - 26.0
	var y := 28.0
	for i in total:
		var x := x0 + float(i) * (tag_w + gap)
		var f: float = clampf(filled - float(i), 0.0, 1.0)
		if f <= 0.02:
			draw_rect(Rect2(x, y, tag_w, 12.0), Color(0.086, 0.098, 0.110, 0.92))
			draw_rect(Rect2(x, y, tag_w, 12.0), UITheme.DIM, false, 1.0)
			continue
		var pulse: float = 1.0 + maxf(0.0, hp_pulse) * 0.12
		var w := tag_w * pulse
		var h := 12.0 * pulse
		var yy := y - (h - 12.0) * 0.5
		draw_rect(Rect2(x, yy, w, h), UITheme.BLOOD)
		draw_rect(Rect2(x, yy, w, h), UITheme.DANGER, false, 1.0)
		# прорезь бирки
		draw_rect(Rect2(x + 3.0, yy - 2.0, w - 6.0, 2.0), UITheme.DANGER)
	var count := "%d/%d" % [clampi(int(round(filled)), 0, total), total]
	draw_string(UITheme.mono(13), Vector2(x0 + row_w + 12.0, y + 11.0), count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UITheme.BONE)


func _heart(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c + Vector2(-r * 0.45, -r * 0.18), r * 0.56, col)
	draw_circle(c + Vector2(r * 0.45, -r * 0.18), r * 0.56, col)
	var pts := PackedVector2Array([
		c + Vector2(-r * 0.97, -r * 0.02),
		c + Vector2(r * 0.97, -r * 0.02),
		c + Vector2(0.0, r * 1.12),
	])
	draw_colored_polygon(pts, col)


func _draw_subtitle() -> void:
	if game != null and game.rope_broken_t > 0.0:
		draw_string( UITheme.font(26) , Vector2(0.0, 152.0), _t("ВЕРЁВКА ПОРВАНА"),
			HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 26, Color(0.96, 0.36, 0.28))
	if sub_alpha <= 0.02 or sub_text == "":
		return
	var a := sub_alpha
	draw_rect(Rect2(40.0, 596.0, 880.0, 96.0), Color(0.024, 0.036, 0.047, 0.86 * a))
	draw_rect(Rect2(40.0, 596.0, 880.0, 96.0), UITheme.HAIRLINE * a, false, 1.0)
	draw_rect(Rect2(40.0, 596.0, 3.0, 96.0), Color(UITheme.LAMP.r, UITheme.LAMP.g,
		UITheme.LAMP.b, 0.9 * a))
