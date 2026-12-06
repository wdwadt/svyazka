extends Node2D
## «Связка»: прототип пролога и первой главы.
## Один запас жизни на четверых, одна верёвка, фиксированная камера.
##
## Сеть: хост авторитетен, клиенты — тонкие клиенты.
## Клиент шлёт только свой ввод, хост шлёт снапшоты (30 Гц) и события.

const Lore := preload("res://scripts/lore.gd")
const L10N := preload("res://scripts/i18n.gd")
const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const BulletScript := preload("res://scripts/bullet.gd")
const ArenaScript := preload("res://scripts/arena.gd")
const BarracksScript := preload("res://scripts/barracks.gd")
const HudScript := preload("res://scripts/hud.gd")
const NavScript := preload("res://scripts/nav.gd")
const LootScript := preload("res://scripts/loot.gd")
const UpdaterScript := preload("res://scripts/updater.gd")

const MAX_HP := 10
const BATTLE_LENGTH := 75.0
const ROPE_SOFT := 190.0
const ROPE_HARD := 285.0
const ROPE_PULL := 780.0
const MARKER_POS := Vector2(640.0, 140.0)
const MIN_SPAWN_DIST := 320.0

const NET_PORT := 7777
const NET_MAX := 4
const SNAPSHOT_HZ := 30.0
const GRACE_TIME := 30.0   # сколько хост держит место за отвалившимся
const INPUT_HZ := 30.0
## Позиции в казарме шлём двадцать раз в секунду: там никто не стреляет.
const LOBBY_HZ := 20.0

# --- нож: главная механика, один остаётся ради остальных ---
const KNIFE_HP := 2          # красная полоска
const KNIFE_HOLD := 1.1      # сколько держать клавишу
const KNIFE_HEAL := 3        # сколько получают оставшиеся

# --- роли отряда: одна кнопка, одна обязанность ---
const ROLE_SERGEANT := 0
const ROLE_SAPPER := 1
const ROLE_MEDIC := 2
const ROLE_ROOKIE := 3

const ORDER_RADIUS := 150.0
const ORDER_TIME := 3.0
const ORDER_COOLDOWN := 9.0
const ORDER_FIRE := 0.8      # перезарядка в круге: −20% = +25% скорострельности
const ORDER_SLOW := 0.55     # шаг вне круга, пока приказ жив
const ORDER_GRACE := 0.5     # первые полсекунды не наказываем — успевают зайти

const MINE_HOLD := 0.6       # сколько держать, чтобы поставить
const MINE_ARM := 0.5        # дольше этого — и она уже взведена
const MINE_LIFE := 20.0
const MINE_TRIGGER := 30.0
const MINE_BLAST := 90.0
const MINE_DAMAGE := 2
const MINE_MAX := 2

const RAISE_DIST := 74.0        # медик: поднимает с дистанции и быстро
const RAISE_HOLD := 1.6
const RAISE_DIST_ANY := 46.0    # остальные: только стоя рядом и медленно
const RAISE_HOLD_ANY := 4.0
const DOWN_TIME := 15.0         # сколько отряд живёт на нуле
const DOWN_STEP := 3.0          # каждое следующее падение короче на столько
const DOWN_TIME_MIN := 6.0
const DOWN_HEAL := 2            # сколько возвращает подъём
const DOWN_INVULN := 1.5
const PULSE_TIME := 5.0         # красный пульс у поднятого

# --- глава 3 «Язык»: ночь, фонари, пленный ---
const NIGHT_COLOR := Color(0.30, 0.33, 0.44)
const LANTERN_SCALE := 4.6       # во сколько раз растянуть конус фонаря
const LANTERN_ENERGY := 1.2
const CAPTIVE_WALK := 84.0       # скорость пленного под конвоем
const CAPTIVE_KEEP := 130.0      # ближе этого — считается, что держат
const CAPTIVE_ARRIVE := 78.0     # у метки — глава пройдена
const CAPTIVE_ROLL := 5.0        # раз в пять секунд проверяем побег
const CAPTIVE_ESCAPE := 0.3      # и с шансом 30%, если держит один
const OFFICER_RESPAWN := 9.0     # убили «языка» — подождём следующего
const ESCORT_WAVE := 14.0        # подкрепление, пока ведём пленного

# --- глава 4 «Дождь»: вода, отход, раненый ---
const WATER_SLOW := 0.65         # шаг в воде
const WATER_BULLET := 0.7        # пуля в воде вязнет: минус 30% скорости
const CARRY_KEEP := 112.0        # носилки: двое в этом радиусе от раненого
const CARRY_SLOW := 0.55         # скорость носильщиков
const WOUNDED_TIME := 26.0       # сколько раненый протянет без носилок
const WOUNDED_SAVE := 150.0      # у метки он спасён
const RETREAT_AT := 58.0         # когда открывается отход
const CHASE_WAVE := 8.0          # подкрепление при отходе
const EXIT_RADIUS := 115.0       # все у метки — глава пройдена

# --- глава 5 «Поле»: минное поле и миномёты ---
const MINE_COUNT := 12           # мин на поле
const MINE_REVEAL := 168.0       # сапёр видит метку с этого расстояния
const MINE_SCOUT := 250.0        # в бинокль видно дальше, чем сапёром
const MINE_TRIP := 24.0          # наступил — взрыв
const MINE_BOOM_DAMAGE := 2
const MORTAR_SALVO := 3          # снарядов в залпе
const FIELD_AT := 42.0           # когда открывается переход через поле
const FIELD_WAVE := 10.0         # подкрепление, пока идём через поле

const START_POS := [
	Vector2(500.0, 524.0),
	Vector2(580.0, 524.0),
	Vector2(660.0, 524.0),
	Vector2(740.0, 524.0),
]
const KEYS := [
	{"move": [KEY_W, KEY_A, KEY_S, KEY_D], "fire": KEY_E, "knife": KEY_Q, "ability": KEY_Z},
	{"move": [KEY_T, KEY_F, KEY_G, KEY_H], "fire": KEY_R, "knife": KEY_Y, "ability": KEY_V},
	{"move": [KEY_I, KEY_J, KEY_K, KEY_L], "fire": KEY_O, "knife": KEY_U, "ability": KEY_M},
	{"move": [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT], "fire": KEY_SHIFT, "knife": KEY_CTRL,
		"ability": KEY_SPACE},
]
const WAVES := [
	{"at": 0.0, "walker": 3, "runner": 0, "shooter": 0, "brute": 0, "diver": 0, "climber": 0, "bark": "w1"},
	{"at": 24.0, "walker": 3, "runner": 1, "shooter": 1, "brute": 0, "diver": 0, "climber": 1, "bark": "w2"},
	{"at": 48.0, "walker": 4, "runner": 1, "shooter": 2, "brute": 1, "diver": 2, "climber": 2, "bark": "w3"},
]
const ENEMY_KINDS := ["walker", "runner", "shooter", "brute", "diver", "climber", "officer",
	"mortar", "boss", "boss_ray"]

## Глава 2 «Затмение»: те же враги, но плотнее и злее.
const WAVES_CH2 := [
	{"at": 0.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 0, "diver": 1, "climber": 1, "bark": "c1"},
	{"at": 22.0, "walker": 4, "runner": 2, "shooter": 3, "brute": 1, "diver": 2, "climber": 2, "bark": "c2"},
	{"at": 44.0, "walker": 5, "runner": 3, "shooter": 3, "brute": 2, "diver": 3, "climber": 2, "bark": "c3"},
]

## Глава 3 «Язык»: ночь. Волны пореже — в темноте и так неуютно.
const WAVES_CH3 := [
	{"at": 0.0, "walker": 3, "runner": 1, "shooter": 1, "brute": 0, "diver": 1, "climber": 0, "bark": "n1"},
	{"at": 22.0, "walker": 3, "runner": 2, "shooter": 2, "brute": 0, "diver": 1, "climber": 1, "bark": "n2"},
	{"at": 44.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 1, "diver": 2, "climber": 1, "bark": "n3"},
]

## Глава 4 «Дождь»: держим брод, потом отходим. Вода делает своё дело.
const WAVES_CH4 := [
	{"at": 0.0, "walker": 4, "runner": 1, "shooter": 1, "brute": 0, "diver": 1, "climber": 0, "bark": "r1"},
	{"at": 20.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 1, "diver": 1, "climber": 1, "bark": "r2"},
	{"at": 40.0, "walker": 5, "runner": 2, "shooter": 2, "brute": 1, "diver": 2, "climber": 2, "bark": "r3"},
]

## Глава 5 «Поле»: передовая, потом минное поле под миномётным огнём.
const WAVES_CH5 := [
	{"at": 0.0, "walker": 3, "runner": 1, "shooter": 1, "brute": 0, "diver": 1, "climber": 0, "bark": "f1"},
	{"at": 20.0, "walker": 3, "runner": 2, "shooter": 2, "brute": 0, "diver": 1, "climber": 1, "bark": "f2"},
]

## Глава 6 «Контрудар»: самый плотный бой, в конце — вал.
const WAVES_CH6 := [
	{"at": 0.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 1, "diver": 1, "climber": 1, "bark": "k1"},
	{"at": 18.0, "walker": 5, "runner": 3, "shooter": 3, "brute": 1, "diver": 2, "climber": 2, "bark": "k2"},
	{"at": 36.0, "walker": 5, "runner": 3, "shooter": 3, "brute": 2, "diver": 3, "climber": 2, "bark": "k3"},
]
## Глава 7 «Смена»: приказ «держать до последнего» и три исхода.
const WAVES_CH7 := [
	{"at": 0.0, "walker": 3, "runner": 1, "shooter": 1, "brute": 0, "diver": 1, "climber": 1, "bark": "s1"},
	{"at": 14.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 1, "diver": 1, "climber": 1, "bark": "s2"},
	{"at": 28.0, "walker": 4, "runner": 2, "shooter": 2, "brute": 1, "diver": 2, "climber": 2, "bark": "s3"},
	{"at": 44.0, "walker": 5, "runner": 3, "shooter": 3, "brute": 1, "diver": 2, "climber": 2, "bark": "s4"},
]
const HOLD_TIME := 70.0          # столько держим линию
const EXIT_AT := 35.0            # с этого момента можно уйти тихо
const CH7_WAVE := 12.0           # подкрепление всё время

const SURGE_AT := 54.0           # контрнаступление: всё сразу
const SURGE_COUNT := 12          # сколько лезет в валу
const SPAWNS := [
	Vector2(72.0, 120.0), Vector2(72.0, 330.0), Vector2(72.0, 560.0),
	Vector2(1208.0, 120.0), Vector2(1208.0, 330.0), Vector2(1208.0, 560.0),
	Vector2(330.0, 72.0), Vector2(640.0, 72.0), Vector2(950.0, 72.0),
	Vector2(300.0, 648.0), Vector2(640.0, 650.0), Vector2(960.0, 648.0),
]

const M_MENU := "menu"
const M_HUB := "hub"
const M_CONNECT := "connect"
const M_LOBBY := "lobby"
const M_SETTINGS := "settings"
const M_PAUSE := "pause"
const M_PROLOGUE := "prologue"
const M_BATTLE := "battle"
const M_SURVIVAL := "survival"
const M_VICTORY := "victory"
const M_LETTER := "letter"
const M_BAR := "bar"
const M_FINAL := "final"
const M_DEFEAT := "defeat"

const RECORD_PATH := "user://record.cfg"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://save.cfg"
const MUSIC_DB := -3.0

var state := M_MENU
var canvas: CanvasLayer
var hud = null
var world: Node2D
var arena = null
var barracks = null
var ground_spr: Sprite2D = null
var walls_spr: Sprite2D = null
var vig: Sprite2D = null
## Настройки хоста в казарме: уходят клиентам и применяются на старте боя.
var lobby_set := {"mode": "story", "diff": 0, "ff": true, "hp": 10}
var lobby_acc := 0.0
## Отладка: рисовать прямоугольники столкновений поверх мешков.
var debug_walls := false
var shot_walls_mode := false
var squad_node: Node2D
var enemy_node: Node2D
var bullet_node: Node2D
var loot_node: Node2D
var players: Array = []
var enemies: Array = []
var enemy_proxies := {}
var sfx := {}
var rain_player: AudioStreamPlayer
var music := {}
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
var music_cur: AudioStreamPlayer = null
var music_active := ""
var music_tween: Tween = null
var thunder_cd := 0.0
var threat := {}          # индекс бойца -> сколько врагов на него нацелилось
var strikes: Array = []   # навесные снаряды: точка, радиус, сколько ещё лететь
var rings: Array = []     # кольца-эхо «Солнца»
var beams: Array = []     # лучи, которые ходят по арене
var pull := {}            # гравитация: тянет отряд в одну точку, потом рвёт
var eclipse_on := false
var eclipse_broadcast_off := false
var nav = null
var nav_fields := {}
var nav_timer := 0.0
var loot_proxies := {}
var loot_seq := 0
var ammo_timer := 0.0
var letters := 0
var enemy_shots := 0

var hp := MAX_HP
var max_hp := MAX_HP
var battle_elapsed := 0.0
var wave_index := 0
var victory_delay := 0.0
var prologue_reached := false
var prologue_wait := 0.0
var current_objective := ""
var current_wave := ""
var last_stats := ""
var mode := "story"
var chapter := 1

var up := {"fire": 0, "damage": 0, "speed": 0, "rope": 0, "hp": 0, "stub": 0}
var stub_ready := false
var boss = null
var boss_spawned := false
var boss_label := "ГЛАВАРЬ"
var rope_broken_t := 0.0
var survival_wave := 0
var survival_rest := 0.0
var record_wave := 0
var vol_master := 100
var vol_sfx := 85
var vol_music := 85
var show_net_line := true
var beta_channel := false
var forced_lang := ""   # --lang xx: язык на один запуск (тесты, скриншоты)
var fullscreen := false
var sfx_bus := 0
var paused := false
var pause_overlay := false
var state_before_pause := M_BATTLE

var radio_queue: Array = []
var radio_line: Array = []
var radio_time := 0.0

var stats := {"shots": 0, "friendly": 0, "kills": 0, "knife": 0}
var flags := {"ff": false, "low": false, "crit": false, "kill": false}

# --- нож ---
var knife_used := false
var knife_hold := 0.0
var knife_holder := -1
var knife_flash := 0.0
var sacrificed := -1          # индекс того, кто остался
var sacrificed_name := ""

# роли отряда
var order_pos := Vector2.ZERO
var order_t := 0.0            # сколько приказу ещё жить
var order_cd := 0.0           # когда сержант сможет снова
var order_age := 0.0          # сколько приказу уже лет (для льготных полсекунды)
var mines: Array = []         # [{pos, arm, life}]
var mine_seq := 0
var mine_hold := 0.0
var mine_holder := -1
var raise_hold := 0.0         # 0..1: сколько уже поднимают
var down_index := -1          # кто лежит на нуле
var down_t := 0.0
var down_total := DOWN_TIME   # сколько длится текущее падение
var downs_this_run := 0       # каждое следующее падение короче
var raise_actor := -1         # кто сейчас поднимает (он не стреляет)
var scout_on := false         # новобранец смотрит в бинокль
var scout_text := ""
var order_prev := false       # приказ сажается по свежему нажатию
var mine_barked := false      # первую мину комментируем, дальше молчим
var scout_barked := false
var debug_scout := false      # только для автотестов и скриншотов
var debug_hold := false       # то же для медика: считается, что клавиша зажата

# ночь и пленный (глава 3)
var night := false
var canvas_mod: CanvasModulate
var shot_light: PointLight2D
var marker_light: PointLight2D
var shot_light_t := 0.0
var lantern_tex: ImageTexture
var glow_tex: ImageTexture
var captive_enemy = null      # текущий «язык»: сдался или ещё бегает
var escort_on := false        # он уже под конвоем
var captive_roll := CAPTIVE_ROLL
var escort_wave := ESCORT_WAVE
var officer_respawn := 0.0
var nav_marker_field := PackedInt32Array()

# раненый и отход (глава 4)
var wounded_index := -1       # кого несут
var wounded_t := 0.0          # сколько он ещё протянет без носилок
var carry_ids: Array = []     # кто именно несёт (двое)
var retreat := false          # отход открыт
var retreat_t := 0.0
var chase_t := CHASE_WAVE
var chapter4_brought := false
var chapter4_lost := false

# минное поле (глава 5)
var enemy_mines: Array = []   # [{pos, seen, show}]
var field_on := false         # поле активно: мины заряжены
var field_t := 0.0
var field_wave_t := FIELD_WAVE
var mortar_barked := false
var scout_holder := -1        # кто держит бинокль (он в это время не стреляет)

# глава 6 «Контрудар» и бар
var surge_on := false         # вал пошёл
var fallen_slots: Array = []  # кто выбыл насовсем (0..3)
var exit_open := false        # в главе 7 открыт тихий уход
var ch7_wave := CH7_WAVE
var ending := ""              # leave | stand | knife

var shake := 0.0
var lightning := 8.0

# --- сеть ---
var net_mode := "off"        # off | host | client
var my_slot := 0
var my_uid := ""
var slot_peer := {}          # slot -> peer_id (только у хоста)
var peer_uid := {}           # peer_id -> uid клиента
var uid_slot := {}           # uid клиента -> slot
var net_squad := 4
var net_started := false
var my_nick := ""
var slot_nick := {}          # слот -> ник (у хоста и у клиентов)
var slot_ready := {}         # слот -> готов
var slot_grace := {}         # слот -> сколько ещё держим место после обрыва
var grace_slot := {}         # uid -> слот, который за ним держим
var host_ip := ""            # адрес последнего хоста (для переподключения)
var reconnecting := false
var reconnect_t := 0.0
var reconnect_try := 0.0
var snap_acc := 0.0
var input_acc := 0.0
var enemy_id := 0
var client_status := ""
var connecting := false
var connect_timer := 0.0

# --- качество связи на клиенте ---
var snap_gap := 0.0          # сколько секунд назад пришёл последний снапшот
var net_rtt := 0.0           # пинг до хоста, мс
var net_ping_t := 0.0
var net_recv := 0            # принято снапшотов в текущем окне
var net_expect := 0.0        # ожидалось по частоте
var net_loss := 0.0          # доля потерь 0..1
var loss_window := 0.0
var net_warn := 0            # 0 всё хорошо, 1 нестабильно, 2 пропало, 3 хост молчит

# --- отладка ---
var shot_mode := false
var smoke_mode := false
var selftest_mode := false
var campaign_mode := false
var host_test := false
var join_test := ""
var shot_client := false
var update_check_mode := false
var parse_test_mode := false
var audio_test_mode := false

# --- обновления ---
var version := "0.0.0"
var update = null
var update_auto_checked := false
## Абсолютный дедлайн переподключения: повторные попытки не дают новых 30 с.
var reconnect_until := 0.0
## Номер снапшота: клиент не применяет старый/повторный пакет.
var snap_seq := 0
var last_snap_seq := -1
## Эпоха забега: хост увеличивает её на каждом start_run, клиент по ней
## сбрасывает номер снапшота, если вернулся уже в другой забег.
var run_epoch := 0
var snap_epoch := -1
var snap_dropped := 0


func _ready() -> void:
	# обновление уже скачано: этот процесс — новый бинарник, он меняет старый
	if UpdaterScript.apply_pending():
		get_tree().quit()
		return
	randomize()
	my_uid = "%d-%d" % [randi(), Time.get_ticks_usec()]
	version = String(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	UpdaterScript.cleanup_after_apply(version)
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var a: String = args[i]
		if a == "--smoke":
			smoke_mode = true
		elif a == "--shot":
			shot_mode = true
		elif a == "--selftest":
			selftest_mode = true
		elif a == "--campaign-test":
			campaign_mode = true
		elif a == "--host-test":
			host_test = true
		elif a == "--update-check":
			update_check_mode = true
		elif a == "--parse-test":
			parse_test_mode = true
		elif a == "--audio-test":
			audio_test_mode = true
		elif a == "--lang" and i + 1 < args.size():
			forced_lang = String(args[i + 1]).to_lower().substr(0, 2)
		elif a == "--debug-walls":
			debug_walls = true
		elif a == "--shot-walls":
			shot_walls_mode = true
		elif a == "--join-test" and i + 1 < args.size():
			join_test = String(args[i + 1])
		elif a == "--join-shot" and i + 1 < args.size():
			join_test = String(args[i + 1])
			shot_client = true
	_audio_init()
	_stage_init()
	update = UpdaterScript.new()
	update.set_version(version)
	update.changed.connect(_on_update_changed)
	add_child(update)
	update.resume_pending()
	_load_record()
	_load_settings()
	_apply_settings()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	if update_check_mode:
		_update_check_sequence()
	elif audio_test_mode:
		_audio_test_sequence()
	elif parse_test_mode:
		_parse_test_sequence()
	elif host_test:
		_host_test_sequence()
	elif join_test != "":
		_join_test_sequence()
	elif campaign_mode:
		_campaign_test()
	elif selftest_mode:
		_selftest()
	elif shot_walls_mode:
		_walls_shot()
	elif shot_mode:
		_shot_sequence()
	elif smoke_mode:
		_smoke_sequence()
	else:
		_to_menu()


func _exit_tree() -> void:
	var mp := multiplayer
	for sig_name in ["peer_connected", "peer_disconnected", "connected_to_server",
			"connection_failed", "server_disconnected"]:
		var cb: Callable
		match sig_name:
			"peer_connected":
				cb = Callable(self, "_on_peer_connected")
			"peer_disconnected":
				cb = Callable(self, "_on_peer_disconnected")
			"connected_to_server":
				cb = Callable(self, "_on_connected_to_server")
			"connection_failed":
				cb = Callable(self, "_on_connection_failed")
			"server_disconnected":
				cb = Callable(self, "_on_server_disconnected")
		if mp.has_signal(sig_name) and mp.is_connected(sig_name, cb):
			mp.disconnect(sig_name, cb)


# ---------------------------------------------------------------- сцена ---

func _stage_init() -> void:
	canvas = CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)
	hud = HudScript.new()
	hud.game = self
	canvas.add_child(hud)
	hud.action.connect(_on_hud_action)

	world = Node2D.new()
	world.name = "World"
	add_child(world)

	# земля и стены не меняются — печём их в две текстуры один раз.
	# Это главная оптимизация: арена рисовала по ~600 примитивов каждый кадр.
	ground_spr = Sprite2D.new()
	ground_spr.texture = _bake_layer(1)
	# ВАЖНО: SubViewport отдаёт текстуру уже в экранной ориентации.
	# Раньше стоял flip_v = true, и весь кэш арены рисовался зеркально по Y:
	# мешки на экране оказывались не там, где лежит их столкновение.
	ground_spr.flip_v = false
	ground_spr.centered = false
	world.add_child(ground_spr)

	arena = ArenaScript.new()
	arena.game = self
	world.add_child(arena)

	walls_spr = Sprite2D.new()
	walls_spr.texture = _bake_layer(2)
	walls_spr.flip_v = false
	walls_spr.centered = false
	world.add_child(walls_spr)

	# казарма — комната лобби: выше арены и её кэша, но ниже бойцов
	barracks = BarracksScript.new()
	barracks.visible = false
	world.add_child(barracks)

	nav = NavScript.new()
	nav.build(arena.wall_rects(), 1280.0, 720.0)

	squad_node = Node2D.new()
	squad_node.name = "Squad"
	world.add_child(squad_node)

	enemy_node = Node2D.new()
	enemy_node.name = "Enemies"
	world.add_child(enemy_node)

	bullet_node = Node2D.new()
	bullet_node.name = "Bullets"
	world.add_child(bullet_node)

	loot_node = Node2D.new()
	loot_node.name = "Loot"
	world.add_child(loot_node)

	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.0))
	grad.set_color(1, Color(0, 0, 0, 0.70))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	vig = Sprite2D.new()
	vig.texture = tex
	vig.position = Vector2(640, 360)
	vig.scale = Vector2(5.2, 5.2)
	vig.z_index = 5
	world.add_child(vig)

	var gg := Gradient.new()
	gg.set_color(0, Color(1.0, 0.52, 0.20, 0.22))
	gg.set_color(1, Color(1.0, 0.40, 0.12, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = gg
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	gtex.width = 256
	gtex.height = 256
	var glow := Sprite2D.new()
	glow.texture = gtex
	glow.position = Vector2(640, -30)
	glow.scale = Vector2(4.6, 2.0)
	glow.z_index = 1
	world.add_child(glow)

	# ночь: CanvasModulate гасит весь мир, фонари бойцов и вспышки выстрелов
	# вырезают из темноты то, что нужно видеть
	canvas_mod = CanvasModulate.new()
	canvas_mod.color = Color.WHITE
	world.add_child(canvas_mod)
	lantern_tex = _make_cone_texture()
	glow_tex = _make_glow_texture()
	shot_light = PointLight2D.new()
	shot_light.texture = glow_tex
	shot_light.color = Color(1.0, 0.86, 0.58)
	shot_light.texture_scale = 1.1
	shot_light.energy = 0.0
	shot_light.visible = false
	world.add_child(shot_light)
	# метка, к которой ведут «языка»: ночью её надо видеть издалека
	marker_light = PointLight2D.new()
	marker_light.texture = glow_tex
	marker_light.color = Color(1.0, 0.92, 0.62)
	marker_light.texture_scale = 1.5
	marker_light.energy = 0.9
	marker_light.position = MARKER_POS
	marker_light.visible = false
	world.add_child(marker_light)


## Конус фонаря: ярко по центру вниз, гаснет к краям и к самому фонарю.
## Ноль внешних ассетов — картинка считается тут же.
func _make_cone_texture() -> ImageTexture:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var half := deg_to_rad(42.0)
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a := 0.0
			if r <= 1.0:
				var ang := atan2(u, v)   # 0 — вниз по +Y
				var cone := 1.0 - smoothstep(half * 0.45, half, absf(ang))
				var fall := 1.0 - smoothstep(0.35, 1.0, r)
				var core := smoothstep(0.01, 0.16, r)
				a = cone * fall * core
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## Мягкое пятно: вспышка выстрела и подсветка под бойцом.
func _make_glow_texture() -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a: float = 0.0 if r > 1.0 else (1.0 - smoothstep(0.0, 1.0, r))
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


## Однократная отрисовка слоя арены в текстуру: 1 — земля, 2 — стены.
func _bake_layer(mode: int) -> Texture2D:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.disable_3d = true
	add_child(view)
	var baked = ArenaScript.new()
	baked.bake_mode = mode
	view.add_child(baked)
	baked.set_process(false)
	return view.get_texture()


func _audio_init() -> void:
	# отдельная шина для боя, чтобы громкость боя и эмбиента крутились раздельно
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	sfx_bus = AudioServer.get_bus_index("SFX")
	# эхо: окоп же. Немного реверберации на всём боевом, но без каши из выстрелов
	if sfx_bus >= 0 and AudioServer.get_bus_effect_count(sfx_bus) == 0:
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.55
		rev.damping = 0.55
		rev.wet = 0.16
		rev.dry = 1.0
		rev.spread = 0.6
		rev.predelay_msec = 28.0
		AudioServer.add_bus_effect(sfx_bus, rev)
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		var mi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(mi, "Music")
		AudioServer.set_bus_send(mi, "Master")
	var defs := {
		"shot": ["res://assets/sfx/shot.wav", -6.0, 8],
		"shot2": ["res://assets/sfx/shot2.wav", -6.0, 8],
		"shot3": ["res://assets/sfx/shot3.wav", -6.0, 8],
		"deflect": ["res://assets/sfx/deflect.wav", -9.0, 4],
		"friendly": ["res://assets/sfx/friendly.wav", -4.0, 3],
		"enemy_hit": ["res://assets/sfx/enemy_hit.wav", -11.0, 8],
		"enemy_die": ["res://assets/sfx/enemy_die.wav", -8.0, 5],
		"squad_hit": ["res://assets/sfx/squad_hit.wav", -4.0, 3],
		"radio": ["res://assets/sfx/radio.wav", -14.0, 2],
		"heart": ["res://assets/sfx/heartbeat.wav", -10.0, 1],
		"artillery": ["res://assets/sfx/artillery.wav", -9.0, 2],
		"thunder": ["res://assets/sfx/thunder.wav", -17.0, 1],
		"boss_roar": ["res://assets/sfx/boss_roar.wav", -8.0, 1],
		"knife": ["res://assets/sfx/knife.wav", -5.0, 1],
		"step": ["res://assets/sfx/step.wav", -19.0, 4],
		"breath": ["res://assets/sfx/breath.wav", -13.0, 1],
	}
	for key in defs:
		var path: String = defs[key][0]
		if not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.volume_db = defs[key][1]
		p.max_polyphony = defs[key][2]
		p.bus = "SFX"
		add_child(p)
		sfx[key] = p

	# дождь: длинная стерео-петля, поэтому OGG и бесшовный loop
	var rain_path := "res://assets/sfx/rain.ogg"
	if ResourceLoader.exists(rain_path):
		var rain_stream: AudioStream = load(rain_path)
		if rain_stream is AudioStreamOggVorbis:
			(rain_stream as AudioStreamOggVorbis).loop = true
		elif rain_stream is AudioStreamWAV:
			var w := rain_stream as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		rain_player = AudioStreamPlayer.new()
		rain_player.stream = rain_stream
		rain_player.volume_db = -13.0
		rain_player.bus = "SFX"
		add_child(rain_player)
		rain_player.play()

	_music_init()


## Музыка боссов: две темы, перекрёстное затухание между двумя плеерами.
func _music_init() -> void:
	for nm in ["boss_1", "boss_2", "calm"]:
		var path := "res://assets/music/%s.ogg" % nm
		if not ResourceLoader.exists(path):
			continue
		var s: AudioStream = load(path)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		music[nm] = s
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		if i == 0:
			music_a = p
		else:
			music_b = p


func _music_start(track: String) -> void:
	if not music.has(track) or music_active == track:
		return
	var incoming: AudioStreamPlayer = music_b if music_cur == music_a else music_a
	var outgoing: AudioStreamPlayer = music_cur
	music_active = track
	incoming.stream = music[track]
	incoming.volume_db = -60.0
	incoming.play()
	if music_tween != null and music_tween.is_valid():
		music_tween.kill()
	music_tween = create_tween()
	music_tween.tween_property(incoming, "volume_db", MUSIC_DB, 1.8)
	if is_instance_valid(outgoing) and outgoing.playing:
		music_tween.parallel().tween_property(outgoing, "volume_db", -60.0, 1.2)
		music_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(outgoing):
				outgoing.stop())
	music_cur = incoming


func _music_stop(fade := 1.5) -> void:
	music_active = ""
	if not is_instance_valid(music_cur) or not music_cur.playing:
		return
	var p := music_cur
	if music_tween != null and music_tween.is_valid():
		music_tween.kill()
	music_tween = create_tween()
	music_tween.tween_property(p, "volume_db", -60.0, fade)
	music_tween.tween_callback(func() -> void:
		if is_instance_valid(p):
			p.stop())


func play_sfx(name: String) -> void:
	var key := name
	if name == "shot":
		# три записи выстрела — длинная очередь не звучит одной кнопкой
		key = ["shot", "shot2", "shot3"].pick_random()
	if sfx.has(key):
		var p: AudioStreamPlayer = sfx[key]
		p.play()


func _quit_game() -> void:
	for key in sfx:
		if is_instance_valid(sfx[key]):
			sfx[key].stop()
	if is_instance_valid(rain_player):
		rain_player.stop()
	get_tree().quit()


# ------------------------------------------------------------ сеть: старт ---

func host_game(port := NET_PORT) -> void:
	if net_mode != "off":
		return
	reconnecting = false
	reconnect_t = 0.0
	reconnect_try = 0.0
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, NET_MAX - 1)
	if err != OK:
		hud.set_status("hub", "ПОРТ %d ЗАНЯТ · ЗАКРОЙТЕ ДРУГУЮ КОПИЮ СВЯЗКИ" % port)
		print("NET: порт занят, хост не поднялся")
		return
	multiplayer.multiplayer_peer = peer
	net_mode = "host"
	my_slot = 0
	slot_peer.clear()
	peer_uid.clear()
	uid_slot.clear()
	slot_nick[0] = my_nick if my_nick != "" else "ХОСТ"
	slot_ready[0] = true
	_lobby_defaults()
	_enter_lobby()
	print("NET: хост слушает порт ", port, " ip ", _lan_ip())


func join_game(ip: String) -> void:
	if net_mode != "off":
		return
	reconnecting = false
	reconnect_t = 0.0
	reconnect_try = 0.0
	var clean := ip.strip_edges()
	if clean.contains(":"):
		clean = clean.split(":")[0]
	if clean == "":
		hud.set_status("connect", "ВПИШИТЕ IP ХОСТА")
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean, NET_PORT)
	if err != OK:
		hud.set_status("connect", "НЕ СМОГ ПОДКЛЮЧИТЬСЯ К %s" % ip)
		return
	multiplayer.multiplayer_peer = peer
	net_mode = "client"
	host_ip = clean
	my_slot = -1
	connecting = true
	connect_timer = 0.0
	state = M_CONNECT
	hud.set_mode(M_CONNECT)
	slot_nick[my_slot] = my_nick
	hud.set_status("connect", "ПОДКЛЮЧАЕМСЯ К %s…" % clean)
	print("NET: клиент стучится в ", clean)


func leave_net() -> void:
	if net_mode == "off":
		return
	net_mode = "off"
	net_started = false
	connecting = false
	reconnecting = false
	reconnect_t = 0.0
	reconnect_try = 0.0
	hud.set_net_alert("", "", 0)
	slot_peer.clear()
	peer_uid.clear()
	uid_slot.clear()
	slot_nick.clear()
	slot_ready.clear()
	slot_grace.clear()
	grace_slot.clear()
	my_slot = 0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_to_menu()


func _on_peer_connected(id: int) -> void:
	if net_mode != "host":
		return
	# слот выдаём не здесь, а когда клиент представится (srv_hello):
	# так один компьютер не займёт два места повторным подключением
	if state != M_LOBBY:
		cli_event.rpc_id(id, "busy", {})
		print("NET: поздний гость ", id, " state ", state)
		# не рвём сразу: за это время он может представиться и вернуться
		# на своё прежнее место (переподключение). Рвём только если так
		# и не получил слот
		await get_tree().create_timer(0.8).timeout
		if multiplayer.multiplayer_peer == null or net_mode != "host":
			return
		if peer_uid.has(id):
			print("NET: гость ", id, " успел вернуться на своё место")
			return
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _on_peer_disconnected(id: int) -> void:
	if net_mode != "host":
		return
	if peer_uid.has(id):
		var uid = peer_uid[id]
		if uid_slot.has(uid):
			var slot: int = uid_slot[uid]
			var dropped = player_at(int(slot))
			if dropped != null:
				dropped.net_move = Vector2.ZERO
				dropped.net_fire = false
				dropped.net_hold = false
			slot_peer.erase(slot)
			slot_ready.erase(slot)
			if net_started:
				# бой идёт: место за ним держим, он ещё может вернуться
				grace_slot[uid] = slot
				slot_grace[slot] = GRACE_TIME
				print("NET: ", uid, " отвалился, слот ", slot, " держим ", GRACE_TIME, " с")
			else:
				uid_slot.erase(uid)
				slot_nick.erase(slot)
				_lobby_refresh_vis()
		peer_uid.erase(id)
	_broadcast_nicks()
	_refresh_lobby()
	print("NET: отключился peer ", id, " игроков ", 1 + slot_peer.size())


## Время, которое хост держит место за отвалившимся клиентом.
func _tick_grace(delta: float) -> void:
	if slot_grace.is_empty():
		return
	for slot in slot_grace.keys():
		var left: float = float(slot_grace[slot]) - delta
		if left <= 0.0:
			slot_grace.erase(slot)
			for u in grace_slot.keys():
				if int(grace_slot[u]) == int(slot):
					grace_slot.erase(u)
					uid_slot.erase(u)
			slot_nick.erase(slot)
			slot_ready.erase(slot)
			# одна точка выбытия: тело уходит из мира, players и снапшота,
			# клиенты получают gone, ИИ больше не считает его живым
			var ghost = player_at(int(slot))
			if ghost != null:
				if state == M_LOBBY:
					players.erase(ghost)
					ghost.queue_free()
					nav_fields.clear()
				else:
					_gone_player(ghost)
			_lobby_refresh_vis()
			print("NET: слот ", slot, " освобождён после ожидания")
			_broadcast_nicks()
			_refresh_lobby()
		else:
			slot_grace[slot] = left


func _clean_nick(n: String) -> String:
	var s := String(n).strip_edges()
	if s.length() > 12:
		s = s.substr(0, 12)
	return s


## Рассылаем ники и готовность всем: клиентам они нужны для лобби и подписей.
func _broadcast_nicks() -> void:
	if net_mode != "host":
		return
	_broadcast("nicks", {"n": slot_nick, "r": slot_ready})


## Клиент сообщает, что готов (или передумал).
## Гость сменил ник: без этого хост не знал нового, а «место по нику»
## после перезапуска игры не находило человека.
@rpc("any_peer", "call_remote", "reliable")
func srv_nick(nick: String) -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_uid.has(id):
		return
	var uid = peer_uid[id]
	if not uid_slot.has(uid):
		return
	slot_nick[int(uid_slot[uid])] = _clean_nick(nick)
	_broadcast_nicks()
	_refresh_lobby()


@rpc("any_peer", "call_remote", "reliable")
func srv_ready(on: bool) -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_uid.has(id):
		return
	var uid = peer_uid[id]
	if not uid_slot.has(uid):
		return
	slot_ready[int(uid_slot[uid])] = on
	_broadcast_nicks()
	_refresh_lobby()


## Хост выгоняет гостя: слот сразу свободен.
func _kick_slot(slot: int) -> void:
	if net_mode != "host" or slot <= 0:
		return
	var id: int = int(slot_peer.get(slot, -1))
	if id > 0 and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		print("NET: кик слота ", slot)
	return


## Свободное место в комнате: занятые и придержанные слоты не отдаём.
func _next_free_slot() -> int:
	for s in range(1, NET_MAX):
		if not slot_peer.has(s) and not slot_grace.has(s):
			return s
	return -1


## Слот, занятый тем же ником: человек перезашёл, у него новый uid,
## но место и роль должны остаться его.
func _nick_slot(nick: String) -> int:
	if nick == "":
		return -1
	for s in slot_peer.keys():
		if int(s) >= 1 and String(slot_nick.get(s, "")) == nick:
			return int(s)
	return -1


## То же, но место придержано после обрыва (grace).
func _nick_grace_slot(nick: String) -> int:
	if nick == "":
		return -1
	for s in slot_grace.keys():
		if slot_peer.has(s):
			continue
		if String(slot_nick.get(s, "")) == nick:
			return int(s)
	return -1


## Отдать слот этому пиру и разослать ему состояние комнаты.
func _take_slot(id: int, uid: String, slot: int, nick: String) -> void:
	for u in grace_slot.keys():
		if int(grace_slot[u]) == slot:
			grace_slot.erase(u)
			uid_slot.erase(u)
	slot_grace.erase(slot)
	slot_peer[slot] = id
	peer_uid[id] = uid
	uid_slot[uid] = slot
	slot_nick[slot] = nick
	slot_ready[slot] = false
	cli_event.rpc_id(id, "assign", {"slot": slot, "started": net_started})
	cli_event.rpc_id(id, "nicks", {"n": slot_nick, "r": slot_ready})
	cli_event.rpc_id(id, "lobby_set", lobby_set)
	_lobby_refresh_vis()
	if net_started:
		cli_snapshot.rpc_id(id, _build_snapshot())
		if field_on:
			var flat := PackedFloat32Array()
			for m in enemy_mines:
				flat.append(m["pos"].x)
				flat.append(m["pos"].y)
			cli_event.rpc_id(id, "field", {"n": enemy_mines.size(), "d": flat})
	_refresh_lobby()
	print("NET: клиент ", uid, " peer ", id, " слот ", slot, " игроков ", 1 + slot_peer.size())


@rpc("any_peer", "call_remote", "reliable")
func srv_hello(uid: String, nick := "") -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if peer_uid.has(id):
		return  # этот пир уже представлялся
	# вернувшийся клиент: место за ним держат ещё grace-секунды
	if uid_slot.has(uid) and grace_slot.has(uid):
		var back_slot: int = int(uid_slot[uid])
		print("NET: клиент ", uid, " вернулся в слот ", back_slot)
		_take_slot(id, uid, back_slot, _clean_nick(nick))
		return
	if state != M_LOBBY:
		cli_event.rpc_id(id, "busy", {})
		return
	if uid_slot.has(uid):
		# тот же компьютер стучится второй раз — второй слот ему не положен
		print("NET: дубль клиента ", uid, " — отключаю peer ", id)
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	# человек перезашёл с новым uid: узнаём его по нику и отдаём прежнее
	# место — иначе он «переезжает» на другую роль посреди вечера
	var nick_clean := _clean_nick(nick)
	var by_nick := _nick_slot(nick_clean)
	if by_nick > 0:
		var old_id := int(slot_peer.get(by_nick, 0))
		if old_id != 0 and multiplayer.get_peers().has(old_id):
			# такой ник уже занят живым игроком — новый получает свободное место
			by_nick = -1
	if by_nick > 0:
		var old_id2 := int(slot_peer.get(by_nick, 0))
		if old_id2 != 0 and old_id2 != id:
			peer_uid.erase(old_id2)
			print("NET: ник ", nick_clean, " перезашёл, старую связь ", old_id2, " отпускаю")
			if multiplayer.multiplayer_peer != null:
				multiplayer.multiplayer_peer.disconnect_peer(old_id2)
		_take_slot(id, uid, by_nick, nick_clean)
		return
	var back_nick := _nick_grace_slot(nick_clean)
	if back_nick > 0:
		print("NET: ник ", nick_clean, " вернулся на придержанное место ", back_nick)
		_take_slot(id, uid, back_nick, nick_clean)
		return
	var slot := _next_free_slot()
	if slot < 0:
		cli_event.rpc_id(id, "busy", {})
		if multiplayer.multiplayer_peer != null:
			multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	_take_slot(id, uid, slot, nick_clean)


func _reset_snapshot_seq() -> void:
	snap_seq = 0
	last_snap_seq = -1
	snap_epoch = -1


func _on_connected_to_server() -> void:
	if net_mode != "client":
		return
	connecting = false
	_reset_snapshot_seq()
	if reconnecting:
		# это попытка вернуться: не сбрасываем дедлайн, ждём assign от хоста
		hud.set_status("connect", "ПЕРЕПОДКЛЮЧАЕМСЯ · ЖДЁМ ОТВЕТ ХОСТА")
	else:
		hud.set_net_alert("", "", 0)
		hud.set_status("connect", "ПОДКЛЮЧЕНО · ЖДЁМ, КОГДА ХОСТ НАЧНЁТ")
	srv_hello.rpc_id(1, my_uid, my_nick)
	print("NET: подключение состоялось, представился как ", my_uid)

func _reconnect_deadline() -> float:
	return maxf(0.0, reconnect_until - Time.get_ticks_msec() * 0.001)


func _on_connection_failed() -> void:
	if net_mode != "client":
		return
	if reconnecting:
		# это была одна из попыток вернуться: не выкидываем в меню,
		# пусть таймер реконнекта решит, когда сдаться
		connecting = false
		return
	connecting = false
	net_mode = "off"
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	state = M_CONNECT
	hud.set_mode(M_CONNECT)
	hud.set_status("connect", "НЕ ПОДКЛЮЧИЛОСЬ · ПРОВЕРЬТЕ IP, БРАНДМАУЭР И RADMIN VPN")
	print("NET: не удалось подключиться")


## Хост молчит дольше девяти секунд — говорим об этом прямо, а не крутим вечно.
func _connect_watchdog(delta: float) -> void:
	if reconnecting:
		return
	if not connecting:
		return
	connect_timer += delta
	if connect_timer < 9.0:
		hud.set_status("connect", "ПОДКЛЮЧАЕМСЯ… %d С" % int(connect_timer))
		return
	connecting = false
	net_mode = "off"
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	hud.set_status("connect", "ХОСТ НЕ ОТВЕЧАЕТ · ПОРТ 7777/UDP · БРАНДМАУЭР · АДРЕС RADMIN VPN")
	print("NET: таймаут подключения")


func _on_server_disconnected() -> void:
	if net_mode != "client":
		return
	if state == M_LETTER or state == M_FINAL or state == M_DEFEAT \
			or state == M_VICTORY or state == M_BAR:
		# забег уже кончился: хост просто закрыл игру, реконнект не нужен
		net_mode = "off"
		net_started = false
		reconnecting = false
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		_to_menu()
		hud.set_status("hub", "ХОСТ ЗАКРЫЛ ИГРУ")
		return
	if net_started and host_ip != "":
		# бой шёл: не сдаёмся сразу — хост держит наше место ещё 30 секунд.
		# Дедлайн ставим один раз: повторные обрывы внутри окна не продлевают его.
		var now := Time.get_ticks_msec() * 0.001
		if not reconnecting or reconnect_until <= now:
			reconnect_until = now + GRACE_TIME
		reconnecting = true
		reconnect_t = _reconnect_deadline()
		reconnect_try = 0.0
		connecting = false
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		print("NET: связь пропала, пробуем вернуться к ", host_ip)
		return
	net_mode = "off"
	net_started = false
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_to_menu()
	hud.set_status("hub", "ХОСТ ОТКЛЮЧИЛСЯ")
	print("NET: хост отвалился")


## Переподключение: раз в 2.5 с стучимся к тому же хосту, всего 30 секунд.
func _tick_reconnect(delta: float) -> void:
	if not reconnecting:
		return
	reconnect_t = _reconnect_deadline()
	reconnect_try -= delta
	if reconnect_t <= 0.0:
		reconnecting = false
		reconnect_until = 0.0
		net_mode = "off"
		net_started = false
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		hud.set_net_alert("", "", 0)
		_to_menu()
		hud.set_status("hub", "ХОСТ НЕ ВЕРНУЛСЯ · 30 СЕКУНД ИСТЕКЛИ")
		print("NET: хост не вернулся")
		return
	hud.set_net_alert("ПЕРЕПОДКЛЮЧЕНИЕ", "ждём хост · %d с" % int(ceil(reconnect_t)), 2)
	if reconnect_try <= 0.0:
		reconnect_try = 2.5
		_attempt_reconnect()


func _attempt_reconnect() -> void:
	if host_ip == "":
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_ip, NET_PORT)
	if err != OK:
		return
	multiplayer.multiplayer_peer = peer
	net_mode = "client"
	connecting = true
	connect_timer = 0.0
	print("NET: попытка вернуться к ", host_ip)


# ------------------------------------------------------------ лобби и IP ---

func _is_private_172(a: String) -> bool:
	var parts := a.split(".")
	if parts.size() < 2 or parts[0] != "172":
		return false
	var second := int(parts[1])
	return second >= 16 and second <= 31


func _lan_ip() -> String:
	var fallback := ""
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or _is_private_172(a):
			return a
		if fallback == "":
			fallback = a
	return fallback


func _radmin_ip() -> String:
	for a in IP.get_local_addresses():
		if not a.contains(":") and a.begins_with("26."):
			return a
	return ""


func _other_private_ips(skip_a: String, skip_b: String) -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a == skip_a or a == skip_b:
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or _is_private_172(a):
			out.append(a)
	return out


func _lobby_primary() -> String:
	var lan := _lan_ip()
	if lan != "":
		return "%s:%d" % [lan, NET_PORT]
	var rad := _radmin_ip()
	if rad != "":
		return "%s:%d" % [rad, NET_PORT]
	return "НЕТ СЕТИ"


func _lobby_extra() -> String:
	var lan := _lan_ip()
	var rad := _radmin_ip()
	var lines: Array = []
	if rad != "" and rad != lan:
		lines.append("RADMIN VPN: %s:%d — для игры через интернет" % [rad, NET_PORT])
	elif rad != "":
		lines.append("адрес выше — это Radmin VPN, он годится и через интернет")
	else:
		lines.append("Radmin VPN не видно · через интернет нужен открытый 7777/UDP")
	var others := _other_private_ips(lan, rad)
	if not others.is_empty():
		lines.append("ещё адреса: " + " · ".join(others))
	return "\n".join(lines)


func _slots_text() -> String:
	var taken := slot_peer.duplicate()
	var lines: Array = []
	for i in NET_MAX:
		var who := "ПУСТО"
		if i == 0:
			who = "ВЫ · ХОСТ"
		elif slot_grace.has(i):
			who = "ЖДЁМ %d С" % int(ceil(float(slot_grace[i])))
		elif taken.has(i):
			var nick_a: String = String(slot_nick.get(i, ""))
			who = _raw(nick_a) if nick_a != "" else "ПОДКЛЮЧЁН"
			if bool(slot_ready.get(i, false)):
				who += " · " + L10N.T("ГОТОВ")
		lines.append("%d · %s · %s · %s — %s" % [i + 1, Lore.COLOR_NAMES[i],
			Lore.ROLES[i], Lore.ABILITY_KEYS[i], who])
	return "\n".join(lines)


func _refresh_lobby() -> void:
	var n: int = _lobby_count()
	hud.set_nick_text(my_nick)
	hud.set_nicks(slot_nick)
	hud.set_lobby_info(_lobby_primary(), _lobby_extra(), _lobby_roster())
	hud.set_lobby_count(n)
	hud.set_lobby_role(net_mode == "host", bool(slot_ready.get(my_slot, false)))
	hud.set_lobby_settings(lobby_set, net_mode == "host")
	hud.set_lobby_me(_lobby_me_line())
	_lobby_refresh_vis()
	var st := "ДАЙТЕ ДРУЗЬЯМ АДРЕС СПРАВА · ЖДЁМ"
	if n > 1:
		st = "МОЖНО НАЧИНАТЬ · БОЙЦОВ %d" % n
	if net_mode == "client":
		st = "ЖДЁМ, КОГДА ХОСТ НАЧНЁТ"
	hud.set_status("lobby", st)


# ------------------------------------------------------- казарма (лобби) ---

func _lobby_defaults() -> void:
	lobby_set = {"mode": "story", "diff": 0, "ff": true, "hp": MAX_HP}


func _lobby_count() -> int:
	var n := 1
	for s in range(1, NET_MAX):
		if net_mode == "host":
			if slot_peer.has(s) or slot_grace.has(s):
				n += 1
		elif slot_nick.has(s):
			n += 1
	return clampi(n, 1, NET_MAX)


func _lobby_slot_taken(slot: int) -> bool:
	if slot == 0:
		return true
	if net_mode == "host":
		return slot_peer.has(slot) or slot_grace.has(slot)
	return slot_nick.has(slot)


## Строки состава для правой панели: цвет бойца, роль, ник и готовность.
## Кто вы в этом забеге: место, цвет и роль. Без этой строки игрок узнаёт
## свою роль только в бою — и удивляется, что стал медиком.
func _lobby_me_line() -> String:
	if my_slot < 0 or my_slot >= NET_MAX:
		return ""
	return L10N.T("ВЫ") + ": %d · %s · %s" % [my_slot + 1, Lore.COLOR_NAMES[my_slot], Lore.ROLES[my_slot]]


## Ник игрока не переводится: L10N.T сохраняет сегменты в маркерах.
func _raw(s: String) -> String:
	return "\uE000" + s + "\uE001"


func _lobby_roster() -> Array:
	var out: Array = []
	for i in NET_MAX:
		var d := {"text": "", "color": Lore.COLORS[i], "taken": false, "slot": i}
		if _lobby_slot_taken(i):
			var nick := String(slot_nick.get(i, ""))
			if nick == "":
				nick = "ХОСТ" if i == 0 else "БОЕЦ"
			# цвет строки и так цвет бойца, поэтому название цвета не пишем:
			# иначе строка не влезала в панель и уезжала за экран
			var marks := ""
			if i == 0:
				marks += " H"           # хост (глиф ★ нет в шрифте)
			if bool(slot_ready.get(i, false)) and i != 0:
				marks += " +"           # готов (глиф ✓ нет в шрифте)
			var lead := ">" if i == my_slot else " "
			d["text"] = "%s%d %s — %s%s" % [lead, i + 1, Lore.ROLES[i], _raw(nick), marks]
			d["taken"] = true
		else:
			d["text"] = "  %d · СВОБОДНО" % (i + 1)
		out.append(d)
	return out


## Вход в казарму: бойцы на ногах, арена спрятана, ходьба включена.
func _enter_lobby() -> void:
	state = M_LOBBY
	_music_start("calm")
	_lobby_spawn()
	_lobby_apply_visuals(true)
	hud.set_mode(M_LOBBY)
	_refresh_lobby()


func _lobby_apply_visuals(on: bool) -> void:
	if is_instance_valid(arena):
		var rects: Array = barracks.rects() if (on and barracks != null) else []
		arena.set_lobby_mode(on, rects)
		arena.visible = not on
	if ground_spr != null:
		ground_spr.visible = not on
	if walls_spr != null:
		walls_spr.visible = not on
	if vig != null:
		vig.visible = not on
	if barracks != null:
		barracks.visible = on
		if on:
			barracks.reset()


func _lobby_spawn_pos(i: int) -> Vector2:
	if barracks != null:
		var pts: Array = barracks.spawn_points()
		if i < pts.size():
			return pts[i]
	return Vector2(560.0 + float(i) * 60.0, 480.0)


func _lobby_spawn() -> void:
	for p in players:
		if is_instance_valid(p):
			p.queue_free()
	players.clear()
	for i in NET_MAX:
		var p = PlayerScript.new()
		p.name = "L%d" % (i + 1)
		p.setup(i, Lore.COLORS[i], Lore.ROLES[i], KEYS[i]["move"], KEYS[i]["fire"], self)
		p.role_id = i
		p.ability_key = int(KEYS[i]["ability"])
		if net_mode == "host":
			p.ctl = "local" if i == 0 else "net_remote"
			p.move_keys = KEYS[0]["move"]
			p.fire_key = KEYS[0]["fire"]
		else:
			p.ctl = "replica"
		squad_node.add_child(p)
		p.global_position = _lobby_spawn_pos(i)
		p.input_enabled = true
		_add_lantern(p)
		players.append(p)
	_lobby_refresh_vis()


## Кого показывать в комнате: свои места видны, свободные — пустуют.
func _lobby_refresh_vis() -> void:
	if state != M_LOBBY:
		return
	for p in players:
		if not is_instance_valid(p):
			continue
		var taken := _lobby_slot_taken(int(p.index))
		p.visible = taken
		p.input_enabled = taken
		p.downed = false
		if not taken:
			p.global_position = _lobby_spawn_pos(int(p.index))


## Хост: настройки крутятся кликом по строке. Клиент только читает.
func _lobby_cycle(key: String) -> void:
	if net_mode != "host" or state != M_LOBBY:
		return
	match key:
		"mode":
			lobby_set["mode"] = "survival" if String(lobby_set["mode"]) == "story" else "story"
		"diff":
			lobby_set["diff"] = (int(lobby_set["diff"]) + 1) % 2
		"ff":
			lobby_set["ff"] = not bool(lobby_set["ff"])
		"hp":
			lobby_set["hp"] = 12 if int(lobby_set["hp"]) == 10 else 10
	_lobby_after_set()


func _lobby_after_set() -> void:
	hud.set_lobby_settings(lobby_set, net_mode == "host")
	_broadcast("lobby_set", lobby_set)


func _apply_lobby_settings(d: Dictionary) -> void:
	if d.is_empty():
		return
	lobby_set = {
		"mode": String(d.get("mode", "story")),
		"diff": int(d.get("diff", 0)),
		"ff": bool(d.get("ff", true)),
		"hp": int(d.get("hp", MAX_HP)),
	}
	hud.set_lobby_settings(lobby_set, net_mode == "host")


func _toggle_ready_local() -> void:
	if net_mode != "client" or my_slot <= 0:
		return
	var on := not bool(slot_ready.get(my_slot, false))
	srv_ready.rpc_id(1, on)
	slot_ready[my_slot] = on
	_refresh_lobby()


## Раз в кадр: клиент шлёт ввод, хост рассылает позиции стоящих в комнате.
func _lobby_tick(delta: float) -> void:
	if state != M_LOBBY:
		return
	lobby_acc += delta
	if net_mode == "client":
		if my_slot < 0:
			return
		if lobby_acc >= 1.0 / INPUT_HZ:
			lobby_acc = 0.0
			_send_local_input()
		return
	if lobby_acc >= 1.0 / LOBBY_HZ:
		lobby_acc = 0.0
		_send_lobby_positions()


func _send_lobby_positions() -> void:
	if net_mode != "host" or not _has_clients():
		return
	var out := PackedFloat32Array()
	for p in players:
		if is_instance_valid(p) and p.visible:
			out.append_array(PackedFloat32Array([p.global_position.x, p.global_position.y,
				p.aim_dir.x, p.aim_dir.y]))
		else:
			out.append_array(PackedFloat32Array([0.0, 0.0, 0.0, 1.0]))
	cli_lobby_pos.rpc(out)


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		vol_master = int(cf.get_value("video", "volume_master", 100))
		vol_sfx = int(cf.get_value("video", "volume_sfx", 85))
		vol_music = int(cf.get_value("video", "volume_music", 85))
		show_net_line = bool(cf.get_value("video", "net_line", true))
		beta_channel = bool(cf.get_value("update", "beta", false))
		my_nick = _clean_nick(String(cf.get_value("net", "nick", "")))
		fullscreen = bool(cf.get_value("video", "fullscreen", false))
	var lang_code := String(cf.get_value("video", "lang", "")).strip_edges()
	if forced_lang != "":
		lang_code = forced_lang
	if lang_code == "":
		lang_code = "ru"   # первый запуск: язык автора, дальше — кнопка в настройках
	L10N.set_lang(lang_code)
	if is_instance_valid(hud):
		hud.refresh_language()
		hud.set_language_label(L10N.lang)
		hud.set_record(record_wave)
		hud.set_save_available(_has_save())


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("video", "volume_master", vol_master)
	cf.set_value("video", "volume_sfx", vol_sfx)
	cf.set_value("video", "volume_music", vol_music)
	cf.set_value("video", "net_line", show_net_line)
	cf.set_value("update", "beta", beta_channel)
	cf.set_value("net", "nick", my_nick)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("video", "lang", L10N.lang)
	cf.save(SETTINGS_PATH)


func _apply_settings() -> void:
	var lg := maxf(0.001, float(vol_master) / 100.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(lg))
	if sfx_bus >= 0:
		AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(maxf(0.001, float(vol_sfx) / 100.0)))
	var music_bus := AudioServer.get_bus_index("Music")
	if music_bus >= 0:
		AudioServer.set_bus_volume_db(music_bus,
			linear_to_db(maxf(0.001, float(vol_music) / 100.0)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen
		else DisplayServer.WINDOW_MODE_WINDOWED)
	if is_instance_valid(hud):
		hud.set_settings(vol_master, vol_sfx, vol_music, fullscreen, show_net_line)
		hud.set_channel(beta_channel)
		hud.set_language_label(L10N.lang)
	if update != null:
		update.set_beta(beta_channel)


# ------------------------------------------------------------ обновления ---

func _on_update_changed() -> void:
	_refresh_update_hud()


func _refresh_update_hud() -> void:
	if not is_instance_valid(hud) or update == null:
		return
	hud.set_version_line("ВЕРСИЯ %s" % version)
	var text: String = update.status
	var btn := "ПРОВЕРИТЬ ОБНОВЛЕНИЯ"
	var can := true
	var bar := -1.0
	match update.state:
		"idle":
			text = "СВЕРЯЕМСЯ С ОБЛАКОМ ПРИ ЗАПУСКЕ"
		"checking":
			btn = "ПРОВЕРКА…"
			can = false
		"uptodate":
			btn = "ПРОВЕРИТЬ ЕЩЁ РАЗ"
		"available":
			text = "ДОСТУПНА ВЕРСИЯ %s · %s" % [update.latest, update.notes.to_upper()]
			btn = "СКАЧАТЬ И ОБНОВИТЬ"
		"downloading":
			btn = "СКАЧИВАЕМ…"
			can = false
			bar = update.progress
		"unpacking":
			btn = "…"
			can = false
		"ready":
			if update.manual_dir:
				# папка игры только для чтения: сами заменить файл не сможем,
				# поэтому честно показываем, куда скачалось
				text = update.status
				btn = "ОТКРЫТЬ ПАПКУ ОБНОВЛЕНИЯ"
			else:
				text = "ОБНОВЛЕНИЕ ГОТОВО · НУЖЕН ПЕРЕЗАПУСК"
				btn = "ПЕРЕЗАПУСТИТЬ И ОБНОВИТЬ"
		"error":
			btn = "ПОВТОРИТЬ"
	hud.set_update(text, btn, can, bar)
	var menu_hint := ""
	if update.state == "available":
		menu_hint = "В ОБЛАКЕ ВЕРСИЯ %s · НАСТРОЙКИ -> ПРОВЕРИТЬ ОБНОВЛЕНИЯ" % update.latest
	elif update.state == "ready":
		menu_hint = "ОБНОВЛЕНИЕ СКАЧАНО · НАСТРОЙКИ → ПЕРЕЗАПУСТИТЬ И ОБНОВИТЬ"
	hud.set_menu_update(menu_hint)


func _auto_check_updates() -> void:
	if update_auto_checked or update == null:
		return
	if update.state != "idle":
		return
	update_auto_checked = true
	update.set_beta(beta_channel)
	update.check()


func _update_action() -> void:
	if update == null:
		return
	match update.state:
		"ready":
			if update.manual_dir:
				var where := ProjectSettings.globalize_path("user://").path_join("_update")
				OS.shell_open(where)
				hud.set_update("РУЧНАЯ ЗАМЕНА · ПАПКА " + where, "ОТКРЫТЬ ПАПКУ ОБНОВЛЕНИЯ",
					true, -1.0)
				return
			if update.restart_to_apply():
				print("UPDATE: перезапуск на новую версию ", update.latest)
				_quit_game()
		"available":
			update.download()
		"downloading", "unpacking", "checking":
			pass
		_:
			update.check()


## Отладочная проверка звука: играет музыку и шлёт выстрелы, потом пишет в лог,
## реально ли что-то доходит до шин. Запускать в окне, не в --headless.
func _audio_test_sequence() -> void:
	_music_start("boss_1")
	await get_tree().create_timer(2.4).timeout
	var mb := AudioServer.get_bus_index("Music")
	var peak_music := AudioServer.get_bus_peak_volume_left_db(mb, 0)
	var rain_ok: bool = is_instance_valid(rain_player) and rain_player.playing
	play_sfx("shot")
	play_sfx("thunder")
	await get_tree().create_timer(0.25).timeout
	var peak_master := AudioServer.get_bus_peak_volume_left_db(0, 0)
	var line := "AUDIO music_peak_db=%.1f master_peak_db=%.1f rain_playing=%s music=%s" % [
		peak_music, peak_master, str(rain_ok), music_active,
	]
	print(line)
	var f := FileAccess.open("user://audio.log", FileAccess.WRITE)
	if f != null:
		f.store_line(line)
		f.close()
	_quit_game()


## Отладочный разбор манифеста из файла рядом с бинарником (для проверки в сборке).
func _parse_test_sequence() -> void:
	var sample := OS.get_executable_path().get_base_dir().path_join("manifest_sample.bin")
	print("PARSE-TEST: файл ", sample, " есть=", FileAccess.file_exists(sample))
	if FileAccess.file_exists(sample):
		var raw := FileAccess.get_file_as_bytes(sample)
		var txt := raw.get_string_from_utf8()
		var m := UpdaterScript.parse_manifest(txt)
		print("PARSE-TEST: байт=", raw.size(), " ", UpdaterScript._diag(txt, m))
		print("PARSE-TEST: version=", m.get("version", "НЕТ"), " drive=", m.get("drive_id", "НЕТ"))
	_quit_game()


## Отладочный прогон: `-- --update-check` (только сверка) и `-- --update-download`
## (сверка + скачивание + распаковка). Нужен, чтобы проверять сеть без рук.
func _update_check_sequence() -> void:
	var do_download := OS.get_cmdline_user_args().has("--update-download")
	# тест бета-канала без правки настроек: --update-check --beta
	if OS.get_cmdline_user_args().has("--beta"):
		beta_channel = true
	update.set_beta(beta_channel)
	print("UPDATE-TEST: старт, установлена ", version, ", download=", do_download,
		", канал=", ("бета" if beta_channel else "стабильный"))
	update.check()
	var waited := 0.0
	# ждём дольше, чем таймаут манифеста плюс повтор: на холодную первый
	# запрос к Docs идёт 20-25 с, и проверка не должна сдаваться раньше
	while update.state == "checking" and waited < 70.0:
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	print("UPDATE-TEST: state=", update.state, " latest=", update.latest,
		" size=", update.zip_size, " notes=", update.notes)
	if do_download and update.state == "available":
		update.download()
		var t := 0.0
		while update.state == "downloading" and t < 240.0:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
		print("UPDATE-TEST: после загрузки state=", update.state, " байт=", update.got)
		var u := 0.0
		while update.state == "unpacking" and u < 180.0:
			await get_tree().create_timer(0.3).timeout
			u += 0.3
		await get_tree().create_timer(0.6).timeout
		print("UPDATE-TEST: финал state=", update.state, " status=", update.status,
			" manual=", update.manual_dir)
	print("UPDATE-TEST: DONE")
	_quit_game()


# --------------------------------------------------------------- пауза ---

func _pause_game() -> void:
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return
	if net_mode != "off":
		# в сети мир не останавливаем: у остальных игра идёт. Это только экран.
		pause_overlay = true
		hud.set_mode(M_PAUSE)
		hud.set_pause_save(false)
		hud.set_pause_status("В СЕТИ ИГРА НЕ ОСТАНАВЛИВАЕТСЯ · ВЫХОД = ВЫЙТИ ИЗ ИГРЫ")
		return
	if paused:
		return
	paused = true
	state_before_pause = state
	state = M_PAUSE
	world.process_mode = Node.PROCESS_MODE_DISABLED
	_set_players_active(false)
	hud.set_mode(M_PAUSE)
	hud.set_pause_save(true)
	hud.set_pause_status("")


func _resume_game() -> void:
	if pause_overlay:
		pause_overlay = false
		hud.set_mode(state)
		return
	if not paused:
		return
	paused = false
	world.process_mode = Node.PROCESS_MODE_INHERIT
	_set_players_active(true)
	state = state_before_pause
	hud.set_mode(state)


## Снять любые «паузы»: и остановку мира, и экран поверх игры.
## Нужно при выходе в меню и при старте нового забега, иначе мир остаётся
## выключенным и игра выглядит зависшей (меню при этом живые).
func _clear_pause() -> void:
	paused = false
	pause_overlay = false
	if is_instance_valid(world):
		world.process_mode = Node.PROCESS_MODE_INHERIT


func _has_save() -> bool:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return false
	return bool(cf.get_value("run", "valid", false))


func _save_checkpoint() -> void:
	var cf := ConfigFile.new()
	cf.set_value("run", "valid", true)
	cf.set_value("run", "mode", mode)
	cf.set_value("run", "chapter", chapter)
	cf.set_value("run", "squad", players.size())
	cf.set_value("run", "hp", hp)
	cf.set_value("run", "max_hp", max_hp)
	cf.set_value("run", "up", up.duplicate())
	cf.set_value("run", "wave_index", wave_index)
	cf.set_value("run", "battle_elapsed", battle_elapsed)
	cf.set_value("run", "survival_wave", survival_wave)
	cf.save(SAVE_PATH)
	hud.set_save_available(true)
	hud.set_pause_status("СОХРАНЕНО")
	print("SAVE: контрольная точка, hp ", hp, " волна ", wave_index, " режим ", mode)


## Сохранение — контрольная точка на начало текущего боя: враги и пули не пишутся.
func _continue_from_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	if paused:
		paused = false
	var m := String(cf.get_value("run", "mode", "story"))
	var squad_n := int(cf.get_value("run", "squad", 4))
	start_run(squad_n, m)
	radio_queue.clear()
	radio_line = []
	hp = int(cf.get_value("run", "hp", MAX_HP))
	max_hp = int(cf.get_value("run", "max_hp", MAX_HP))
	var saved_up = cf.get_value("run", "up", {})
	if saved_up is Dictionary:
		for k in up:
			up[k] = int(saved_up.get(k, 0))
	# глава, на которой остановились: возвращаемся в её начало, а не в первый день
	var saved_ch: int = int(cf.get_value("run", "chapter", 1))
	if m != "survival" and saved_ch > 1:
		_start_chapter_by_number(saved_ch)
	if m == "survival":
		survival_wave = maxi(0, int(cf.get_value("run", "survival_wave", 1)) - 1)
		survival_rest = 1.2
		state = M_SURVIVAL
		hud.set_mode(M_SURVIVAL)
	else:
		battle_elapsed = float(cf.get_value("run", "battle_elapsed", 0.0))
		wave_index = int(cf.get_value("run", "wave_index", 0))
		arena.set_marker(MARKER_POS, false)
		current_objective = "ДЕРЖАТЬ ЛИНИЮ"
		hud.set_objective(current_objective)
		state = M_BATTLE
		hud.set_mode(M_BATTLE)
	world.process_mode = Node.PROCESS_MODE_INHERIT
	_set_players_active(true)
	hud.set_hp(hp, max_hp)
	hud.set_timer_visible(m != "survival")
	_update_buff_hud()
	print("LOAD: продолжаем с hp ", hp, " волна ", wave_index, " режим ", m)


func _on_hud_action(name: String, arg: String) -> void:
	match name:
		"local":
			start_run(-1, "story")
		"survival":
			start_run(-1, "survival")
		"continue":
			if _has_save():
				_continue_from_save()
		"resume":
			_resume_game()
		"save":
			if net_mode == "off":
				_save_checkpoint()
		"save_quit":
			if net_mode == "off":
				_save_checkpoint()
			leave_net()
			_to_menu()
		"settings":
			state = M_SETTINGS
			hud.set_mode(M_SETTINGS)
			hud.set_settings(vol_master, vol_sfx, vol_music, fullscreen, show_net_line)
			_refresh_update_hud()
		"update_action":
			_update_action()
		"toggle_fs":
			fullscreen = not fullscreen
			_save_settings()
			_apply_settings()
		"toggle_net_line":
			show_net_line = not show_net_line
			_save_settings()
			_apply_settings()
		"toggle_lang":
			var lang_code: String = L10N.next()
			L10N.set_lang(lang_code)
			_save_settings()
			if is_instance_valid(hud):
				hud.refresh_language()
				hud.set_language_label(L10N.lang)
				hud.set_record(record_wave)
				_refresh_update_hud()
				if state == M_LOBBY:
					_refresh_lobby()
				elif state == M_BATTLE or state == M_PROLOGUE or state == M_SURVIVAL:
					hud.set_objective(current_objective)
					hud.set_wave(current_wave)
			_apply_settings()
			print("L10N: language switched to ", L10N.lang)
		"toggle_channel":
			beta_channel = not beta_channel
			if update != null:
				update.set_beta(beta_channel)
				update.state = "idle"
				update.status = ""
			update_auto_checked = false
			_save_settings()
			_apply_settings()
			_refresh_update_hud()
		"nick_changed":
			my_nick = _clean_nick(hud.get_nick_text())
			_save_settings()
			if net_mode == "client" and my_slot >= 0:
				slot_nick[my_slot] = my_nick
				srv_nick.rpc_id(1, my_nick)
				_refresh_lobby()
			elif net_mode == "host":
				slot_nick[0] = my_nick if my_nick != "" else "ХОСТ"
				_broadcast_nicks()
				_refresh_lobby()
		"toggle_ready":
			_toggle_ready_local()
		"kick":
			if net_mode == "host":
				_kick_slot(int(arg))
		"lobby_cycle":
			_lobby_cycle(arg)
		"vol_master":
			vol_master = int(arg)
			_apply_settings()
		"vol_sfx":
			vol_sfx = int(arg)
			_apply_settings()
		"vol_music":
			vol_music = int(arg)
			_apply_settings()
		"save_settings":
			_save_settings()
		"hub":
			_clear_pause()
			state = M_HUB
			hud.set_mode(M_HUB)
		"menu":
			leave_net()
			_to_menu()
		"host":
			host_game()
		"connect":
			_clear_pause()
			state = M_CONNECT
			hud.set_mode(M_CONNECT)
			hud.set_status("connect", "")
		"join_submit":
			var ip := arg.strip_edges()
			if ip == "":
				ip = hud.get_ip_text().strip_edges()
			if ip != "":
				join_game(ip)
		"copy_ip":
			var ip := _lan_ip()
			if ip != "":
				DisplayServer.clipboard_set(ip)
				hud.set_status("lobby", "IP СКОПИРОВАН · ПОРТ 7777 ДОБАВЛЯЕТСЯ САМ")
		"start":
			if net_mode != "client":
				start_run()
		"leave":
			leave_net()
			_to_menu()
		"advance":
			if net_mode == "client":
				srv_advance.rpc_id(1)
			else:
				_show_final()
		"restart":
			if net_mode != "client":
				start_run(-1, mode)
		"quit":
			_quit_game()


# --------------------------------------------------------------- RPC слой ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func srv_input(move: Vector2, fire: bool) -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_uid.has(id):
		return
	var uid = peer_uid[id]
	if not uid_slot.has(uid):
		return
	var slot: int = uid_slot[uid]
	var p = player_at(slot)
	if is_instance_valid(p):
		p.net_move = move
		p.net_fire = fire


@rpc("any_peer", "call_remote", "reliable")
func srv_advance() -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if id != 0 and (not peer_uid.has(id) or not uid_slot.has(peer_uid[id])):
		return  # пир без места не двигает сюжет
	if state == M_LETTER:
		_show_final()
	elif state == M_BAR:
		_start_chapter_seven()


@rpc("authority", "call_remote", "unreliable")
func cli_snapshot(d: Dictionary) -> void:
	_apply_snapshot(d)


## Казарма: хост присылает, где кто стоит. По четыре числа на бойца.
@rpc("authority", "call_remote", "unreliable")
func cli_lobby_pos(ps: PackedFloat32Array) -> void:
	if net_mode != "client":
		return
	var rows := mini(ps.size() / 4, players.size())
	for i in rows:
		var p = players[i]
		if not is_instance_valid(p):
			continue
		var b := i * 4
		var pos := Vector2(ps[b], ps[b + 1])
		if pos == Vector2.ZERO:
			continue
		p.net_push(pos, Vector2(ps[b + 2], ps[b + 3]))


@rpc("authority", "call_remote", "reliable")
func cli_event(kind: String, d: Dictionary) -> void:
	_apply_event(kind, d)


## Клиент раз в секунду меряет пинг: хост отвечает тем же числом.
@rpc("any_peer", "call_remote", "unreliable")
func srv_ping(t: int) -> void:
	if net_mode != "host":
		return
	var sender := multiplayer.get_remote_sender_id()
	if not peer_uid.has(sender):
		return
	cli_pong.rpc_id(sender, t)


@rpc("authority", "call_remote", "unreliable")
func cli_pong(t: int) -> void:
	net_rtt = float(Time.get_ticks_msec() - t)


## Клиент просит нож. Хост проверяет, что просит именно за своего бойца.
@rpc("any_peer", "call_remote", "reliable")
func srv_knife(index: int) -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_uid.has(id):
		return
	var uid = peer_uid[id]
	if not uid_slot.has(uid):
		return
	if int(uid_slot[uid]) != index:
		print("KNIFE: чужой слот, отказ")
		return
	_apply_knife(index)


## Клиент просит ролевое умение. Хост проверяет слот, роль и дистанцию.
## Подъём хост считает сам — от клиента нужно только «клавиша зажата».
@rpc("any_peer", "call_remote", "reliable")
func srv_role(kind: String, on := false) -> void:
	if net_mode != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_uid.has(id):
		return
	var uid = peer_uid[id]
	if not uid_slot.has(uid):
		return
	var slot: int = uid_slot[uid]
	var p = player_at(slot)
	if p == null or p.downed:
		return
	match kind:
		"order":
			place_order(slot)
		"mine":
			place_mine(slot)
		"hold":
			p.net_hold = on


## Диагностика связи и предупреждения игроку: «мир замер» должен быть
## объяснён словами, а не выглядеть зависанием игры.
func _tick_net_health(delta: float) -> void:
	if net_mode != "client" or not net_started:
		if net_warn != 0:
			net_warn = 0
			hud.set_net_status("", 0)
			hud.set_net_alert("", "", 0)
		return
	snap_gap += delta
	net_expect += SNAPSHOT_HZ * delta
	loss_window += delta
	net_ping_t -= delta
	if net_ping_t <= 0.0:
		net_ping_t = 1.0
		srv_ping.rpc_id(1, Time.get_ticks_msec())
	if loss_window >= 2.0:
		net_loss = clampf(1.0 - float(net_recv) / maxf(1.0, net_expect), 0.0, 1.0)
		net_recv = 0
		net_expect = 0.0
		loss_window = 0.0
	var level := 0
	var title := ""
	var sub := ""
	if snap_gap > 6.0:
		level = 3
		title = "СЕРВЕР НЕ ОТВЕЧАЕТ"
		sub = "ждём сервер %s · ESC — в меню" % _dots()
	elif snap_gap > 2.0:
		level = 2
		title = "ПОТЕРЯ СВЯЗИ С СЕРВЕРОМ!"
		sub = "ждём сервер %s · %d с" % [_dots(), int(snap_gap)]
	elif snap_gap > 0.55 or net_loss > 0.12:
		level = 1
		title = "СВЯЗЬ НЕСТАБИЛЬНАЯ"
		sub = "потери %d%% · мир может рывками" % int(net_loss * 100.0)
	var text := "СЕТЬ: %d МС · ПОТЕРИ %d%%" % [int(net_rtt), int(net_loss * 100.0)]
	if level == 0 and net_loss < 0.01 and net_rtt < 1.0:
		text = ""  # ещё не набрали статистику — не мигаем нулями
	hud.set_net_status(text if show_net_line else "", level)
	hud.set_net_alert(title, sub, level)
	if level >= 2 and level != net_warn:
		_log_net("уровень %d: последний снапшот %.1f с назад, потери %d%%, пинг %d мс, состояние %s"
			% [level, snap_gap, int(net_loss * 100.0), int(net_rtt), state])
	net_warn = level


## Точки-многоточие «ждём сервер…», как в консоли.
func _dots() -> String:
	var n := int(Time.get_ticks_msec() / 350) % 4
	return "…" + ".".repeat(n)


## Журнал сетевых проблем: если у друга «зависает», по этому файлу видно почему.
func _log_net(line: String) -> void:
	var stamp := Time.get_datetime_string_from_system(false, true)
	var f := FileAccess.open("user://net.log", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open("user://net.log", FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("[%s] %s" % [stamp, line])
	f.close()


## Старт боя уходит только владельцам слотов: пир без места не должен
## начинать бой зрителем с my_slot = -1.
func _broadcast_start(n: int) -> void:
	if net_mode != "host" or multiplayer.multiplayer_peer == null:
		return
	var payload := {"size": n, "mode": mode, "set": lobby_set}
	for slot in slot_peer.keys():
		var pid := int(slot_peer[slot])
		if pid != 0:
			cli_event.rpc_id(pid, "start", payload)


## Перед стартом убираем дырки в слотах: иначе тела создаются по количеству,
## а не по занятым местам, и гость со слотом 2 остаётся без бойца
func _compact_slots() -> void:
	if net_mode != "host":
		return
	var old_slots: Array = []
	var seen := {}
	for s in slot_peer.keys():
		seen[int(s)] = true
	for s in slot_grace.keys():
		seen[int(s)] = true
	var keys: Array = seen.keys()
	keys.sort()
	for s in keys:
		old_slots.append(int(s))
	if old_slots.is_empty() or int(old_slots[0]) != 0:
		old_slots.push_front(0)
	var need := false
	for i in old_slots.size():
		if int(old_slots[i]) != i:
			need = true
			break
	if not need:
		return
	var old_peer := slot_peer.duplicate()
	var old_nick := slot_nick.duplicate()
	var old_ready := slot_ready.duplicate()
	var uid_of_peer := {}
	for pid in peer_uid.keys():
		uid_of_peer[int(pid)] = String(peer_uid[pid])
	var old_grace := slot_grace.duplicate()
	var old_grace_slot := grace_slot.duplicate()
	slot_peer.clear()
	peer_uid.clear()
	uid_slot.clear()
	slot_nick.clear()
	slot_ready.clear()
	slot_grace.clear()
	grace_slot.clear()
	slot_peer[0] = 0
	slot_nick[0] = my_nick if my_nick != "" else "ХОСТ"
	slot_ready[0] = true
	uid_slot[my_uid] = 0
	for i in range(old_slots.size()):
		var old_slot := int(old_slots[i])
		if i == 0:
			continue  # хост уже стоит на нуле
		var pid := int(old_peer.get(old_slot, 0))
		var uid := String(uid_of_peer.get(pid, ""))
		# придержанное место без пира: тело не создаём, но grace переносим
		if pid == 0 and old_grace.has(old_slot):
			slot_grace[i] = float(old_grace[old_slot])
			for u2 in old_grace_slot.keys():
				if int(old_grace_slot[u2]) == old_slot:
					grace_slot[u2] = i
			continue
		slot_peer[i] = pid
		slot_nick[i] = String(old_nick.get(old_slot, ""))
		slot_ready[i] = bool(old_ready.get(old_slot, false))
		if pid != 0:
			peer_uid[pid] = uid
		if uid != "":
			uid_slot[uid] = i
		# придержанные места едут вместе со слотами
		if old_grace.has(old_slot):
			slot_grace[i] = float(old_grace[old_slot])
		for u in old_grace_slot.keys():
			if int(old_grace_slot[u]) == old_slot:
				grace_slot[u] = i
	for slot in slot_peer.keys():
		var pid := int(slot_peer[slot])
		if pid == 0 or multiplayer.multiplayer_peer == null:
			continue
		cli_event.rpc_id(pid, "assign", {"slot": int(slot), "started": net_started})
		cli_event.rpc_id(pid, "nicks", {"n": slot_nick, "r": slot_ready})
	_refresh_lobby()
	print("NET: слоты выровнены перед стартом: ", slot_peer.keys())


func _broadcast(kind: String, d: Dictionary) -> void:
	if net_mode != "host":
		return
	if multiplayer.multiplayer_peer == null:
		return
	if multiplayer.get_peers().is_empty():
		return
	cli_event.rpc(kind, d)


func _has_clients() -> bool:
	return net_mode == "host" and multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty()


func _squad_size() -> int:
	if net_mode == "host":
		# в slot_peer может лежать и слот хоста (0) — не считаем его дважды
		var clients := 0
		for s in slot_peer.keys():
			if int(s) != 0 and int(slot_peer[s]) != 0:
				clients += 1
		return clampi(1 + clients, 1, NET_MAX)
	if net_mode == "client":
		return net_squad
	return 4


func _build_snapshot() -> Dictionary:
	# Плоские массивы вместо массивов массивов: у Variant в пакете свой заголовок,
	# и снапшот с десятком врагов упирался в MTU ENet — часть пакетов терялась
	# и клиент видел «замерший» мир. Плоский float-массив режет размер втрое.
	var psf := PackedFloat32Array()
	for p in players:
		if is_instance_valid(p):
			# седьмое число — флаги: 1 — лежит, 2 — красный пульс после подъёма
			var bits := 0.0
			if p.downed:
				bits += 1.0
			if p.pulse_t > 0.0:
				bits += 2.0
			# первым идёт номер бойца: после ножа и потерь строки снапшота
			# нельзя раскладывать по позиции в массиве
			psf.append_array(PackedFloat32Array([
				float(p.index),
				p.global_position.x, p.global_position.y,
				p.aim_dir.x, p.aim_dir.y,
				p.hurt_flash, p.muzzle, bits,
			]))
	var esf := PackedFloat32Array()
	for e in enemies:
		if is_instance_valid(e):
			esf.append_array(PackedFloat32Array([
				float(e.net_id), e.global_position.x, e.global_position.y,
				float(ENEMY_KINDS.find(e.kind)), e.flash,
				1.0 if e.captive else 0.0,
			]))
	var msf := PackedFloat32Array()
	for m in mines:
		msf.append_array(PackedFloat32Array([
			float(m["pos"].x), float(m["pos"].y), float(m["life"]), float(m["arm"]),
		]))
	snap_seq += 1
	return {
		"v": 5,
		"sq": snap_seq,
		"ep": run_epoch,
		"hp": hp,
		"maxhp": max_hp,
		"ch": chapter,
		"mk": 1 if (is_instance_valid(arena) and arena.marker_on) else 0,
		"t": maxf(0.0, BATTLE_LENGTH - battle_elapsed),
		"st": state,
		"obj": current_objective,
		"wv": current_wave,
		"sw": survival_wave,
		"al": enemies.size(),
		"ammo": ammo_timer,
		"rope": rope_broken_t,
		"bhp": boss.hp if is_instance_valid(boss) else 0,
		"bmax": boss.max_hp if is_instance_valid(boss) else 0,
		"bname": boss_label if is_instance_valid(boss) else "",
		"bkind": String(boss.kind) if is_instance_valid(boss) else "",
		"ox": order_pos.x,
		"oy": order_pos.y,
		"ot": order_t,
		"mn": msf,
		"dn": down_index,
		"dt": down_t,
		"dtt": down_total,
		"rm": raise_hold,
		"ra": raise_actor,
		"wd": wounded_index,
		"wt": wounded_t,
		"c1": int(carry_ids[0]) if carry_ids.size() > 0 else -1,
		"c2": int(carry_ids[1]) if carry_ids.size() > 1 else -1,
		"p": psf,
		"e": esf,
	}


func _apply_snapshot(d: Dictionary) -> void:
	if net_mode != "client" or not net_started:
		return
	# защита от битого пакета: лучше пропустить снапшот, чем уронить весь кадр
	if not d.has("hp") or not d.has("st"):
		_log_net("битый снапшот: нет hp/st, ключи " + str(d.keys()))
		return
	# эпоха забега: если хост перезапустил забег, клиент сбрасывает счётчик,
	# иначе после реконнекта (last_snap_seq с прошлого забега) все новые
	# снапшоты отбрасывались бы до конца забега
	var ep := int(d.get("ep", 0))
	if snap_epoch < 0 or ep > snap_epoch:
		snap_epoch = ep
		last_snap_seq = -1
	elif ep < snap_epoch:
		snap_dropped += 1
		return
	# номер пакета: старый или повторный снапшот не должен откатывать
	# hp/chapter/state (потеря переупорядоченных unreliable-пакетов)
	var sq := int(d.get("sq", -1))
	if sq >= 0 and last_snap_seq >= 0 and sq <= last_snap_seq:
		snap_dropped += 1
		return
	if sq >= 0:
		last_snap_seq = sq
	snap_gap = 0.0
	net_recv += 1
	hp = int(d["hp"])
	max_hp = int(d.get("maxhp", MAX_HP))
	hud.set_hp(hp, max_hp)
	var ammo := float(d.get("ammo", 0.0))
	if absf(ammo - ammo_timer) > 0.05:
		ammo_timer = ammo
		_update_buff_hud()
	rope_broken_t = float(d.get("rope", 0.0))
	var bmax := int(d.get("bmax", 0))
	if bmax > 0:
		if not hud.boss_active:
			hud.show_boss(String(d.get("bname", "ГЛАВАРЬ")), int(d["bhp"]), bmax)
		else:
			hud.set_boss_hp(int(d["bhp"]))
		# клиент не знает, кто вышел: тему выбираем по типу из снапшота
		var bkind := String(d.get("bkind", "boss"))
		_music_start("boss_2" if bkind == "boss_ray" else "boss_1")
	elif hud.boss_active:
		hud.clear_boss()
		_music_stop(2.2)
	var ch_now := int(d.get("ch", chapter))
	if ch_now != chapter:
		# хост начал новую сцену: снаряды и лучи прошлой к нам уже не относятся
		chapter = ch_now
		_clear_combat_leftovers(false)
		_set_night(ch_now == 3)
	var st := String(d["st"])
	if st != state:
		_client_enter_state(st)
	if st == M_SURVIVAL:
		hud.set_survival(int(d.get("sw", 0)), int(d.get("al", 0)))
	if st == M_BATTLE:
		hud.set_timer(float(d["t"]))
	var obj := String(d["obj"])
	if obj != current_objective:
		current_objective = obj
		hud.set_objective(obj)
	var wv := String(d["wv"])
	if wv != current_wave:
		current_wave = wv
		hud.set_wave(wv)
	var ps: PackedFloat32Array = d.get("p", PackedFloat32Array())
	# по 8 чисел на бойца: первое — его номер (index), а не позиция в массиве.
	# После ножа и потерь в главе 4 массив у хоста короче, чем у клиента,
	# и раскладка по позиции привязывала движения к чужим телам
	var rows := int(ps.size() / 8)
	for i in rows:
		var b := i * 8
		var p = player_at(int(ps[b]))
		if is_instance_valid(p):
			p.net_pos = Vector2(ps[b + 1], ps[b + 2])
			p.net_aim = Vector2(ps[b + 3], ps[b + 4])
			p.net_push(p.net_pos, p.net_aim)
			p.hurt_flash = ps[b + 5]
			p.muzzle = ps[b + 6]
			var bits := int(ps[b + 7])
			p.downed = (bits & 1) != 0
			p.pulse_t = PULSE_TIME if (bits & 2) != 0 else 0.0
			p.has_net = true
	# приказ, мины и «отряд на нуле» тоже живут в снапшоте: клиенту не нужно
	# повторять логику, он просто показывает то же, что и хост
	order_pos = Vector2(float(d.get("ox", 0.0)), float(d.get("oy", 0.0)))
	order_t = float(d.get("ot", 0.0))
	var mn: PackedFloat32Array = d.get("mn", PackedFloat32Array())
	mines.clear()
	for r in range(int(mn.size() / 4)):
		mines.append({"pos": Vector2(mn[r * 4], mn[r * 4 + 1]), "life": mn[r * 4 + 2],
			"arm": mn[r * 4 + 3]})
	down_index = int(d.get("dn", -1))
	down_t = float(d.get("dt", 0.0))
	down_total = float(d.get("dtt", DOWN_TIME))
	raise_hold = float(d.get("rm", 0.0))
	raise_actor = int(d.get("ra", -1))
	wounded_index = int(d.get("wd", -1))
	wounded_t = float(d.get("wt", 0.0))
	var c1 := int(d.get("c1", -1))
	var c2 := int(d.get("c2", -1))
	carry_ids = []
	if c1 >= 0:
		carry_ids.append(c1)
	if c2 >= 0:
		carry_ids.append(c2)
	# глава и метка: ночь клиент включает сам, как только узнал номер главы
	var mk := int(d.get("mk", 0)) > 0
	if is_instance_valid(arena) and arena.marker_on != mk:
		arena.set_marker(MARKER_POS, mk)
		if is_instance_valid(marker_light):
			marker_light.visible = mk and night
	_apply_enemies(d.get("e", PackedFloat32Array()))


func _apply_enemies(list: PackedFloat32Array) -> void:
	var seen := {}
	for r in range(int(list.size() / 6)):
		var b := r * 6
		var id := int(list[b])
		seen[id] = true
		var e = enemy_proxies.get(id)
		if e == null or not is_instance_valid(e):
			e = EnemyScript.new()
			e.squad = self
			e.kind = ENEMY_KINDS[clampi(int(list[b + 3]), 0, ENEMY_KINDS.size() - 1)]
			e.ghost = true
			enemy_node.add_child(e)
			enemy_proxies[id] = e
		e.net_target = Vector2(list[b + 1], list[b + 2])
		e.net_push(e.net_target)
		e.flash = list[b + 4]
		e.captive = list[b + 5] > 0.5
		if not e.has_net:
			e.global_position = e.net_target
			e.has_net = true
	for id in enemy_proxies.keys():
		if not seen.has(id):
			var dead = enemy_proxies[id]
			if is_instance_valid(dead):
				dead.queue_free()
			enemy_proxies.erase(id)


func _apply_event(kind: String, d: Dictionary) -> void:
	match kind:
		"assign":
			my_slot = int(d["slot"])
			_reset_snapshot_seq()
			reconnecting = false
			reconnect_until = 0.0
			reconnect_t = 0.0
			net_started = bool(d.get("started", net_started))
			hud.set_net_alert("", "", 0)
			hud.set_status("connect", "")
			if net_started:
				# вернулись в идущий бой: казарма тут не нужна, иначе гость
				# остаётся в комнате без арены до конца сессии
				_lobby_apply_visuals(false)
				hud.set_mode(state)
			else:
				_enter_lobby()
		"start":
			net_squad = int(d["size"])
			net_started = true
			_apply_lobby_settings(d.get("set", {}))
			start_run(net_squad, String(d.get("mode", "story")))
			print("NET: игра началась, бойцов ", net_squad, ", мой слот ", my_slot)
		"lobby_set":
			_apply_lobby_settings(d)
		"fire":
			_spawn_bullet_node(int(d["i"]), Vector2(float(d["x"]), float(d["y"])),
				Vector2(float(d["dx"]), float(d["dy"])), true)
		"efire":
			_spawn_bullet_node(-1, Vector2(float(d["x"]), float(d["y"])),
				Vector2(float(d["dx"]), float(d["dy"])), true, true, false,
				float(d.get("c", 0.0)), float(d.get("l", 0.0)), float(d.get("sp", 0.0)))
			_flash_shot(Vector2(float(d["x"]), float(d["y"])))
		"loot":
			_spawn_loot_ghost(int(d["id"]), String(d["k"]),
				Vector2(float(d["x"]), float(d["y"])), String(d.get("u", "")))
		"loot_taken":
			var lid := int(d["id"])
			if loot_proxies.has(lid):
				var lp = loot_proxies[lid]
				if is_instance_valid(lp):
					lp.queue_free()
				loot_proxies.erase(lid)
		"fx":
			_apply_fx(String(d["k"]), Vector2(float(d["x"]), float(d["y"])),
				Vector2(float(d["dx"]), float(d["dy"])))
		"strike":
			# клиент рисует маркер и взрыв, урон считает только хост
			strikes.append({"pos": Vector2(float(d["x"]), float(d["y"])),
				"r": float(d["r"]), "left": float(d["d"]), "total": maxf(0.05, float(d["d"]))})
		"knife":
			_client_knife(int(d["i"]), String(d.get("n", "")))
		"ring":
			rings.append({"c": Vector2(float(d["x"]), float(d["y"])),
				"r": float(d["r"]), "v": float(d["s"]), "dir": float(d["d"]),
				"rmin": float(d["a"]), "rmax": float(d["b"]), "t": 0.0,
				"warn": float(d["w"]), "life": float(d["l"])})
		"beam":
			beams.append({"f": Vector2(float(d["x"]), float(d["y"])), "a": float(d["a"]),
				"a0": float(d["a"]), "sweep": float(d["s"]), "w": float(d["w"]),
				"t": 0.0, "life": float(d["l"]), "warn": float(d["n"])})
		"pull":
			pull = {"c": Vector2(float(d["x"]), float(d["y"])), "s": float(d["s"]),
				"left": float(d["d"]), "r": float(d["r"])}
		"eclipse":
			if bool(d.get("on", true)):
				begin_eclipse()
			else:
				end_eclipse()
		"radio":
			hud.set_subtitle(String(d["n"]), d["c"], String(d["t"]))
		"boom":
			if is_instance_valid(arena):
				arena.flash = maxf(arena.flash, 0.75)
				arena.add_impact(Vector2(float(d["x"]), float(d["y"])), Vector2.UP)
			shake = maxf(shake, 11.0)
			play_sfx("artillery")
		"down":
			shake = maxf(shake, 14.0)
			play_sfx("squad_hit")
		"raise":
			shake = maxf(shake, 6.0)
			play_sfx("heart")
		"nicks":
			slot_nick = d.get("n", {})
			slot_ready = d.get("r", {})
			_refresh_lobby()
			hud.set_nicks(slot_nick)
		"gone":
			# хост вывел бойца из отряда (нож, ранение): убираем и у себя.
			# Иначе строки снапшота и тела разъезжаются до конца забега
			var gone_idx := int(d.get("i", -1))
			var gone = player_at(gone_idx)
			if gone != null:
				players.erase(gone)
				gone.queue_free()
				nav_fields.clear()
			if gone_idx >= 0 and not fallen_slots.has(gone_idx):
				fallen_slots.append(gone_idx)
		"field_clear":
			field_on = false
			enemy_mines.clear()
		"results":
			# хост прислал итоги забега: у гостей финал/письмо/поражение
			# должны быть такими же, а не обезличенными
			last_stats = String(d.get("stats", last_stats))
			letters = int(d.get("letters", letters))
			ending = String(d.get("ending", ending))
			chapter4_lost = bool(d.get("lost", chapter4_lost))
			chapter4_brought = bool(d.get("brought", chapter4_brought))
			match state:
				M_LETTER:
					_client_enter_state(M_LETTER)
				M_FINAL:
					hud.show_card(Lore.FINAL_TITLE, _final_sub(), Lore.FINAL_HINT, false)
				M_DEFEAT:
					hud.show_card(Lore.DEFEAT_TITLE, Lore.DEFEAT_SUB + "\n\n" + last_stats,
						Lore.DEFEAT_HINT, true)
		"bar":
			fallen_slots = []
			for i in d.get("f", []):
				fallen_slots.append(int(i))
			_start_bar()
		"field":
			# клиенту нужна раскладка: рисует он её сам, а взрывы считает хост
			field_on = true
			enemy_mines.clear()
			var d2: PackedFloat32Array = d.get("d", PackedFloat32Array())
			for r in range(int(d2.size() / 2)):
				enemy_mines.append({"pos": Vector2(d2[r * 2], d2[r * 2 + 1]),
					"seen": false, "show": false})
		"busy":
			if reconnecting:
				hud.set_status("connect", "ХОСТ ЗАНЯТ · ЖДЁМ %d С" % int(ceil(_reconnect_deadline())))
			else:
				hud.set_status("connect", "ИГРА УЖЕ ИДЁТ · ПОПРОСИТЕ ХОСТА НАЧАТЬ ЗАНОВО")


func _apply_fx(kind: String, pos: Vector2, dir: Vector2) -> void:
	match kind:
		"blood":
			arena.add_blood(pos, dir)
			play_sfx("friendly")
		"impact":
			arena.add_impact(pos, dir)
		"corpse":
			arena.add_corpse(pos, dir)
			play_sfx("enemy_die")


func _client_enter_state(st: String) -> void:
	pause_overlay = false
	if st == M_PROLOGUE or st == M_BATTLE or st == M_SURVIVAL:
		# страховка: в бою всегда арена, даже если до этого была казарма
		_lobby_apply_visuals(false)
	state = st
	hud.set_can_retry(false)
	hud.set_mode(st)
	match st:
		M_LETTER:
			var body: String = L10N.T(Lore.LETTER_BODY)
			if chapter4_lost:
				body += "\n\n" + L10N.T(Lore.LETTER_LOST)
			elif chapter4_brought:
				body += "\n\n" + L10N.T(Lore.LETTER_BROUGHT)
			hud.show_letter(Lore.LETTER_TITLE, body,
				last_stats + "\n" + Lore.LETTER_FOOTER)
		M_FINAL:
			hud.show_card(Lore.FINAL_TITLE, Lore.FINAL_SUB, Lore.FINAL_HINT, false)
		M_BAR:
			_start_bar()
		M_DEFEAT:
			hud.show_card(Lore.DEFEAT_TITLE, Lore.DEFEAT_SUB + "\n\n" + last_stats,
				Lore.DEFEAT_HINT, true)


# --------------------------------------------------------------- режимы ---

func _to_menu() -> void:
	_music_start("calm")
	_clear_pause()
	_lobby_apply_visuals(false)
	_lobby_defaults()
	if net_mode == "off" and is_instance_valid(hud):
		hud.reset_net()
	state = M_MENU
	_clear_run()
	arena.reset()
	hud.set_hp(MAX_HP, MAX_HP)
	hud.set_mode(M_MENU)
	hud.set_subtitle("", Color.WHITE, "")
	_refresh_update_hud()
	if not shot_mode and not smoke_mode and not selftest_mode:
		_auto_check_updates()


func start_run(squad := -1, p_mode := "story") -> void:
	_reset_snapshot_seq()
	run_epoch += 1
	if net_mode == "host":
		_compact_slots()
	var n: int = _squad_size() if squad < 0 else squad
	if state == M_LOBBY:
		if net_mode == "host":
			p_mode = String(lobby_set.get("mode", "story"))
		_lobby_apply_visuals(false)
	_music_stop(0.8)
	mode = p_mode
	_clear_pause()
	_clear_run()
	up = {"fire": 0, "damage": 0, "speed": 0, "rope": 0, "hp": 0, "stub": 0}
	stub_ready = false
	boss = null
	boss_spawned = false
	chapter = 1
	max_hp = int(lobby_set.get("hp", MAX_HP))
	hp = max_hp
	stats = {"shots": 0, "friendly": 0, "kills": 0, "knife": 0}
	fallen_slots.clear()
	flags = {"ff": false, "low": false, "crit": false, "kill": false}
	ammo_timer = 0.0
	letters = 0
	enemy_shots = 0
	_update_buff_hud()
	battle_elapsed = 0.0
	wave_index = 0
	prologue_reached = false
	prologue_wait = 0.0
	arena.reset()
	_spawn_players(n)
	if is_instance_valid(hud):
		hud.show_roles(roles_line())
	current_wave = ""
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	hud.set_wave("")
	if mode == "survival":
		arena.set_marker(MARKER_POS, false)
		_begin_survival()
	else:
		arena.set_marker(MARKER_POS, true)
		state = M_PROLOGUE
		_set_players_active(true)
		current_objective = "ДОЙТИ ДО СТАРОЙ ВЕРЁВКИ — ВСЕЙ СВЯЗКОЙ"
		hud.set_objective(current_objective)
		hud.set_mode(M_PROLOGUE)
		_say(Lore.PROLOGUE)
	if net_mode == "host":
		# у хоста этот флаг тоже нужен: по нему решается, держать ли место
		# за отвалившимся гостём и показывать ли «ИГРА ИДЁТ»
		net_started = true
		_broadcast_start(n)
	print("RUN: бойцов ", n, " режим ", net_mode, " / ", mode)


func _begin_battle() -> void:
	state = M_BATTLE
	battle_elapsed = 0.0
	wave_index = 0
	_set_players_active(true)
	current_objective = "ДЕРЖАТЬ ЛИНИЮ"
	hud.set_mode(M_BATTLE)
	hud.set_objective(current_objective)


func _win() -> void:
	state = M_VICTORY
	victory_delay = 2.2
	# бой кончился — упавший встаёт сам: поднимать его больше не от кого
	if down_index >= 0:
		var fallen = player_at(down_index)
		if fallen != null:
			fallen.downed = false
			fallen.pulse_t = 0.0
		down_index = -1
		down_t = 0.0
	for e in enemies:
		if is_instance_valid(e):
			arena.add_corpse(e.global_position, Vector2.RIGHT)
			e.queue_free()
	enemies.clear()
	arena.flash = 0.9
	shake = 8.0
	play_sfx("artillery")
	_music_stop(2.5)
	current_objective = "ОТБИТЫ"
	current_wave = ""
	hud.set_objective(current_objective)
	hud.set_wave("")
	_say_priority(Lore.WIN_LINES)


func _open_letter() -> void:
	# если остался новобранец, письмо некому читать: сразу финальная карточка
	if sacrificed == 3:
		_show_final()
		return
	_music_start("calm")
	state = M_LETTER
	_set_players_active(false)
	last_stats = _stats_line()
	hud.set_mode(M_LETTER)
	# переводим по частям: склейка письма и приписки не является ключом
	var body: String = L10N.T(Lore.LETTER_BODY)
	if chapter4_lost:
		body += "\n\n" + L10N.T(Lore.LETTER_LOST)
	elif chapter4_brought:
		body += "\n\n" + L10N.T(Lore.LETTER_BROUGHT)
	if net_mode == "host":
		_broadcast("results", {"stats": last_stats, "letters": letters,
			"lost": chapter4_lost, "brought": chapter4_brought})
	hud.show_letter(Lore.LETTER_TITLE, body, last_stats + "\n" + Lore.LETTER_FOOTER)


func _show_final() -> void:
	state = M_FINAL
	hud.set_can_retry(net_mode != "client")
	hud.set_mode(M_FINAL)
	if net_mode == "host":
		_broadcast("results", {"stats": last_stats, "letters": letters,
			"ending": ending, "sub": _final_sub(),
			"lost": chapter4_lost, "brought": chapter4_brought})
	hud.show_card(Lore.FINAL_TITLE, _final_sub(), Lore.FINAL_HINT, false)


## Финал собирается из исхода главы 7 и из того, сколько писем дочитали.
func _final_sub() -> String:
	var lines: Array = []
	match ending:
		"leave":
			lines.append("ВЫ УШЛИ ДО СМЕНЫ")
			lines.append("Приказ нарушен. Смена пришла на пустой окоп.")
		"stand":
			lines.append("СМЕНА ПРИШЛА")
			lines.append("Вас нашли стоящими. Всех, кого нашли.")
		"knife":
			lines.append("ОДИН ОСТАЛСЯ")
			lines.append("%s держал верёвку до конца." % sacrificed_name)
		_:
			lines.append(Lore.FINAL_SUB)
	if letters > 0:
		lines.append("")
		lines.append("Писем прочитано: %d." % letters)
	if fallen_slots.has(3):
		lines.append("")
		lines.append(Lore.KNIFE_LETTER_LOST + ".")
	return "\n".join(lines)


func _lose() -> void:
	_music_stop(1.2)
	state = M_DEFEAT
	down_index = -1
	down_t = 0.0
	raise_hold = 0.0
	raise_actor = -1
	wounded_index = -1
	wounded_t = 0.0
	carry_ids = []
	_clear_combat_leftovers()
	_set_players_active(false)
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	arena.flash = 0.6
	shake = 16.0
	play_sfx("squad_hit")
	last_stats = _stats_line()
	if mode == "survival":
		last_stats += "\nВОЛН ПРОЙДЕНО: %d · РЕКОРД: %d" % [maxi(0, survival_wave - 1), record_wave]
	if net_mode == "host":
		_broadcast("results", {"stats": last_stats, "letters": letters,
			"ending": ending, "lost": chapter4_lost, "brought": chapter4_brought})
	hud.set_can_retry(net_mode != "client")
	hud.set_mode(M_DEFEAT)
	hud.show_card(Lore.DEFEAT_TITLE, Lore.DEFEAT_SUB + "\n\n" + last_stats, Lore.DEFEAT_HINT, true)


func _stats_line() -> String:
	var s := "ИТОГИ: выстрелов %d · по своим %d · убито %d · писем %d" % [
		stats["shots"], stats["friendly"], stats["kills"], letters,
	]
	if sacrificed >= 0:
		s += "\nОСТАЛСЯ %s — ОСТАЛЬНЫЕ ЖИВЫ" % sacrificed_name
	if int(stats.get("knife", 0)) > 0:
		s += "\nРЕЗАЛИ ВЕРЁВКУ: %d" % int(stats["knife"])
	return s


# ------------------------------------------------------------------ нож ---

## Нож доступен только на красной полоске, пока никто не остался.
func _knife_available() -> bool:
	if knife_used or players.size() < 2:
		return false
	# в последней главе нож — не спасение, а выбор: он доступен всегда
	if chapter == 7:
		return state == M_BATTLE and ending == ""
	if hp > KNIFE_HP:
		return false
	return state == M_PROLOGUE or state == M_BATTLE or state == M_SURVIVAL


## Ритуал: зажать свою клавишу ножа на 1.1 с. Не кнопка стрельбы —
## иначе нож срабатывал бы случайно в самом разгаре боя.
func _tick_knife(delta: float) -> void:
	knife_flash = maxf(0.0, knife_flash - delta)
	var ready := _knife_available()
	hud.set_knife_ready(ready)
	if not ready:
		knife_hold = 0.0
		knife_holder = -1
		hud.set_knife_progress(0.0)
		return
	var holder := -1
	if net_mode == "client":
		if my_slot >= 0 and _held(my_slot, "knife"):
			holder = my_slot
	else:
		for p in players:
			if not is_instance_valid(p) or not p.input_enabled:
				continue
			if p.ctl != "local":
				continue
			if _held(p.index, "knife"):
				holder = p.index
	if holder < 0:
		knife_hold = 0.0
		knife_holder = -1
		hud.set_knife_progress(0.0)
		return
	if holder != knife_holder:
		knife_hold = 0.0
	knife_holder = holder
	knife_hold += delta
	hud.set_knife_progress(knife_hold / KNIFE_HOLD)
	if knife_hold >= KNIFE_HOLD:
		knife_hold = 0.0
		_knife_cut(holder)


func _knife_cut(index: int) -> void:
	if not _knife_available():
		return
	if net_mode == "client":
		srv_knife.rpc_id(1, index)
		return
	_apply_knife(index)


## Для отрисовки бойца: сколько уже держит (0..1) и доступен ли нож вообще.
func knife_hold_ratio() -> float:
	return clampf(knife_hold / KNIFE_HOLD, 0.0, 1.0)


func knife_ready_now() -> bool:
	return _knife_available()


func knife_held_by(index: int) -> bool:
	return knife_holder >= 0 and knife_holder == index and knife_hold > 0.0


## Время для пульсации подсказки (у бойца нет своего таймера кадра).
func get_knife_time() -> float:
	return Time.get_ticks_msec() * 0.001


## Хост и одиночная игра: один уходит, остальные получают три сердца.
func _apply_knife(index: int) -> void:
	if state == M_LOBBY:
		return
	if knife_used:
		return
	var victim = null
	for p in players:
		if is_instance_valid(p) and p.index == index:
			victim = p
	if victim == null:
		return
	knife_used = true
	knife_holder = -1
	knife_hold = 0.0
	sacrificed = index
	sacrificed_name = String(Lore.NAMES[clampi(index, 0, Lore.NAMES.size() - 1)])
	stats["knife"] = int(stats.get("knife", 0)) + 1
	if not fallen_slots.has(index):
		fallen_slots.append(index)
	hp = mini(max_hp, hp + KNIFE_HEAL)
	knife_flash = 1.0
	shake = maxf(shake, 18.0)
	arena.flash = maxf(arena.flash, 0.5)
	play_sfx("knife")
	# нож разрешает и «отряд на нуле»: один остался — остальных хватает сил
	# поднять. Если остался сам упавший, поднимать уже некого.
	if down_index >= 0:
		var fallen = player_at(down_index)
		down_index = -1
		down_t = 0.0
		raise_hold = 0.0
		if fallen != null and fallen != victim:
			fallen.downed = false
			fallen.invuln = DOWN_INVULN
			fallen.pulse_t = PULSE_TIME
	arena.add_corpse(victim.global_position, victim.aim_dir)
	_gone_player(victim)
	hud.set_hp(hp, max_hp)
	hud.set_knife_ready(false)
	_say_priority(Lore.KNIFE_LINES)
	if net_mode == "host":
		_broadcast("knife", {"i": index, "n": sacrificed_name})
	if chapter == 7:
		_ending("knife")
	print("KNIFE: остался ", sacrificed_name, " · hp ", hp, " · бойцов ", players.size())


## Клиент: повторяем то же самое визуально, урон и жизни придут снапшотом.
func _client_knife(index: int, who: String) -> void:
	if knife_used:
		return
	knife_used = true
	sacrificed = index
	sacrificed_name = who
	stats["knife"] = int(stats.get("knife", 0)) + 1
	if not fallen_slots.has(index):
		fallen_slots.append(index)
	knife_flash = 1.0
	shake = maxf(shake, 18.0)
	arena.flash = maxf(arena.flash, 0.5)
	play_sfx("knife")
	if down_index >= 0:
		var fallen = player_at(down_index)
		down_index = -1
		down_t = 0.0
		if fallen != null and fallen.index != index:
			fallen.downed = false
			fallen.invuln = DOWN_INVULN
			fallen.pulse_t = PULSE_TIME
	for p in players.duplicate():
		if is_instance_valid(p) and p.index == index:
			arena.add_corpse(p.global_position, p.aim_dir)
			players.erase(p)
			p.queue_free()
	nav_fields.clear()
	hud.set_knife_ready(false)
	print("KNIFE (client): остался ", who)


# ------------------------------------------------------------------ роли ---
## Четыре роли вместо четырёх одинаковых бойцов (v0.10.0). Всё, что ниже,
## считается только на хосте: клиент просит умение, хост его применяет.

func player_at(index: int):
	for p in players:
		if is_instance_valid(p) and p.index == index:
			return p
	return null


## Ввод бойца: клавиша или кнопка геймпада, смотря чем он играет.
func _held(index: int, what: String) -> bool:
	var p = player_at(index)
	if p == null or not p.input_enabled or p.downed:
		return false
	if p.pad >= 0:
		match what:
			"fire":
				return Input.is_joy_button_pressed(p.pad, JOY_BUTTON_A) \
					or Input.is_joy_button_pressed(p.pad, JOY_BUTTON_RIGHT_SHOULDER)
			"knife":
				return Input.is_joy_button_pressed(p.pad, JOY_BUTTON_B)
			"ability":
				return Input.is_joy_button_pressed(p.pad, JOY_BUTTON_X) \
					or Input.is_joy_button_pressed(p.pad, JOY_BUTTON_Y)
		return false
	return Input.is_physical_key_pressed(_key_of(index, what))


func _key_of(index: int, what: String) -> int:
	return int(KEYS[clampi(index, 0, KEYS.size() - 1)][what])


func medic_index() -> int:
	for p in players:
		if is_instance_valid(p) and p.role_id == ROLE_MEDIC:
			return p.index
	return -1


## Медик вообще есть в отряде: без него падение на нуле — сразу поражение.
func _medic_present() -> bool:
	return medic_index() >= 0


# --- сержант: приказ ---

## Круг сажается в точку, а не ездит за сержантом: приказ — это место.
func place_order(index: int) -> void:
	if state == M_LOBBY:
		return
	if net_mode == "client":
		srv_role.rpc_id(1, "order")
		return
	var p = player_at(index)
	if p == null or p.downed or p.role_id != ROLE_SERGEANT:
		return
	if order_cd > 0.0:
		return
	order_pos = p.global_position
	order_t = ORDER_TIME
	order_age = 0.0
	order_cd = ORDER_COOLDOWN
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.14)
	play_sfx("radio")
	_say_bark(Lore.ORDER_LINES)
	print("ROLE: приказ в ", order_pos)


func in_order(pos: Vector2) -> bool:
	return order_t > 0.0 and order_pos.distance_to(pos) <= ORDER_RADIUS


func order_fire_mul(index: int) -> float:
	var p = player_at(index)
	if p == null or order_t <= 0.0 or p.downed:
		return 1.0
	return ORDER_FIRE if in_order(p.global_position) else 1.0


## Вне круга шаг тяжелее — но только после льготных полсекунды, иначе приказ
## превращался бы в наказание за то, что сержант нажал его не вовремя.
func order_slow_mul(index: int) -> float:
	var p = player_at(index)
	if p == null or order_t <= 0.0 or order_age < ORDER_GRACE or p.downed:
		return 1.0
	return 1.0 if in_order(p.global_position) else ORDER_SLOW


# мелочи для отрисовки: константы наружу не выставляем
func order_radius() -> float:
	return ORDER_RADIUS


func order_ready() -> float:
	return 1.0 - clampf(order_cd / ORDER_COOLDOWN, 0.0, 1.0)


func order_life_ratio() -> float:
	return clampf(order_t / ORDER_TIME, 0.0, 1.0)


func down_time_ratio() -> float:
	return clampf(down_t / maxf(0.01, down_total), 0.0, 1.0)


func wounded_ratio() -> float:
	return clampf(wounded_t / WOUNDED_TIME, 0.0, 1.0)


## Строка «кто что умеет» для HUD и лобби.
func roles_line() -> String:
	var lines: Array = []
	for p in players:
		if not is_instance_valid(p):
			continue
		var rid: int = clampi(p.role_id, 0, Lore.ROLES.size() - 1)
		lines.append("%s · %s — %s" % [String(Lore.ROLES[rid]),
			String(Lore.ABILITY_KEYS[rid]), String(Lore.ROLE_SHORT[rid])])
	return "\n".join(lines)


# --- сапёр: мина ---

func place_mine(index: int) -> void:
	if state == M_LOBBY:
		return
	if net_mode == "client":
		srv_role.rpc_id(1, "mine")
		return
	var p = player_at(index)
	if p == null or p.downed or p.role_id != ROLE_SAPPER:
		return
	if mines.size() >= MINE_MAX:
		_say_bark(Lore.MINE_FULL)
		return
	mines.append({"pos": p.global_position, "arm": MINE_ARM, "life": MINE_LIFE})
	play_sfx("radio")
	if not mine_barked:
		mine_barked = true
		_say_bark(Lore.MINE_LINES)
	print("ROLE: мина ", mines.size(), "/", MINE_MAX, " в ", p.global_position)


func _tick_mines(delta: float) -> void:
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return
	if mines.is_empty():
		return
	for m in mines.duplicate():
		m["life"] = float(m["life"]) - delta
		m["arm"] = maxf(0.0, float(m["arm"]) - delta)
		if float(m["life"]) <= 0.0:
			mines.erase(m)
			continue
		# на клиенте мины — картинка: жизнь и взвод приходят снапшотом
		if net_mode == "client" or float(m["arm"]) > 0.0:
			continue
		for e in enemies:
			if not is_instance_valid(e) or e.spawn_t > 0.0:
				continue
			if e.global_position.distance_to(m["pos"]) <= MINE_TRIGGER + float(e.radius):
				explode_mine(m)
				break


func explode_mine(m: Dictionary) -> void:
	var pos: Vector2 = m["pos"]
	mines.erase(m)
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.75)
		arena.add_impact(pos, Vector2.UP)
	shake = maxf(shake, 11.0)
	play_sfx("artillery")
	for e in enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(pos) <= MINE_BLAST:
			e.take_hit(MINE_DAMAGE, (e.global_position - pos).normalized() * 26.0)
	if net_mode == "host":
		_broadcast("boom", {"x": pos.x, "y": pos.y})


## Сколько мин ещё можно поставить (для кольца готовности в HUD).
func mines_left() -> int:
	return maxi(0, MINE_MAX - mines.size())


func mine_hold_ratio() -> float:
	return clampf(mine_hold / MINE_HOLD, 0.0, 1.0)


func mine_held_by(index: int) -> bool:
	return mine_holder >= 0 and mine_holder == index and mine_hold > 0.0


# --- медик: подъём ---

# --- подъём: медик быстрый, остальные тоже могут ---

## Медик просит подъём: у себя — клавиша, у клиента — флаг из сети.
func _wants_raise(medic) -> bool:
	if debug_hold:
		return true
	if not is_instance_valid(medic) or medic.downed or not medic.input_enabled:
		return false
	if medic.ctl == "local":
		return _held(medic.index, "ability")
	if medic.ctl == "net_remote":
		return bool(medic.net_hold)
	return false


## Отряд на нуле не проигрывает сразу: один падает, и есть время его поднять.
## Падает тот, кого достали (если источник известен), иначе — кто отошёл дальше
## всех. Медик не защищён: поднять теперь может любой, поэтому тупика нет.
func _go_down(victim := -1) -> void:
	if chapter == 4:
		_go_wounded(victim)
		return
	var fallen = player_at(victim) if victim >= 0 else _pick_down_victim()
	if fallen == null or fallen.downed:
		fallen = _pick_down_victim()
	if fallen == null:
		_lose()
		return
	downs_this_run += 1
	down_total = maxf(DOWN_TIME_MIN, DOWN_TIME - DOWN_STEP * float(downs_this_run - 1))
	fallen.downed = true
	fallen.invuln = 0.0
	fallen.velocity = Vector2.ZERO
	down_index = fallen.index
	down_t = down_total
	hp = 0
	hud.set_hp(hp, max_hp)
	hud.set_knife_ready(false)
	shake = maxf(shake, 14.0)
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.5)
	play_sfx("squad_hit")
	_say_priority(Lore.DOWN_LINES if _medic_present() else Lore.DOWN_LINES_ANY)
	if net_mode == "host":
		_broadcast("down", {"i": fallen.index})
	print("DOWN: упал ", fallen.role, " · подъём идут ", _raise_helpers(),
		" · на ", int(down_total), " с")


## Кого оторвало от связки: максимум расстояния до ближайшего своего.
func _pick_down_victim():
	var best = null
	var best_d := -1.0
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		var near := 1.0e9
		for q in players:
			if q == p or not is_instance_valid(q):
				continue
			near = minf(near, p.global_position.distance_to(q.global_position))
		if near > best_d:
			best_d = near
			best = p
	return best


## Кто именно сейчас возится с упавшим: медик с клавишей — первый в очереди,
## иначе ближайший свой вплотную. Пока он поднимает, он не стреляет.
func _raise_actor() -> int:
	if down_index < 0:
		return -1
	var fallen = player_at(down_index)
	if fallen == null:
		return -1
	var medic = player_at(medic_index())
	if medic != null and not medic.downed \
			and medic.global_position.distance_to(fallen.global_position) <= RAISE_DIST \
			and _wants_raise(medic):
		return medic.index
	var best := -1
	var best_d := RAISE_DIST_ANY + 0.01
	for p in players:
		if not is_instance_valid(p) or p.downed:
			continue
		var d: float = p.global_position.distance_to(fallen.global_position)
		if d <= best_d:
			best_d = d
			best = p.index
	return best


## Руки заняты: этот боец сейчас поднимает и стрелять не может.
func raising_now(index: int) -> bool:
	return down_index >= 0 and raise_actor == index


## Для стрельбы: хост просто не выпускает пулю у того, кто поднимает или
## смотрит в бинокль — руки заняты в обоих случаях.
func can_shoot(index: int) -> bool:
	if state == M_LOBBY:
		return false
	return not raising_now(index) and not scouting_now(index)


func scouting_now(index: int) -> bool:
	return scout_on and scout_holder == index


## Сколько своих рядом с упавшим (для реплики и подсказки).
func _raise_helpers() -> int:
	if down_index < 0:
		return 0
	var fallen = player_at(down_index)
	if fallen == null:
		return 0
	var n := 0
	for p in players:
		if is_instance_valid(p) and not p.downed \
				and p.global_position.distance_to(fallen.global_position) <= RAISE_DIST_ANY:
			n += 1
	return n


## Быстрый подъём: медик с зажатой клавишей и в 74 px.
func raise_ready() -> bool:
	if down_index < 0:
		return false
	var medic = player_at(medic_index())
	var fallen = player_at(down_index)
	if medic == null or fallen == null or medic.downed:
		return false
	if medic.global_position.distance_to(fallen.global_position) > RAISE_DIST:
		return false
	return _wants_raise(medic)


## Медленный подъём: любой свой стоит рядом (46 px). Работает и без медика.
func raise_near() -> bool:
	return _raise_helpers() > 0


## Сколько уже поднимают (0..1) — рисуют арена и HUD.
func raise_hold_ratio() -> float:
	return clampf(raise_hold, 0.0, 1.0)


func do_raise() -> void:
	if net_mode == "client":
		return
	if down_index < 0:
		return
	var fallen = player_at(down_index)
	if fallen == null:
		raise_hold = 0.0
		down_index = -1
		return
	fallen.downed = false
	fallen.invuln = DOWN_INVULN
	fallen.pulse_t = PULSE_TIME
	fallen.knock = Vector2.ZERO
	fallen.velocity = Vector2.ZERO
	down_index = -1
	down_t = 0.0
	raise_hold = 0.0
	raise_actor = -1
	hp = mini(max_hp, DOWN_HEAL)
	hud.set_hp(hp, max_hp)
	play_sfx("heart")
	shake = maxf(shake, 6.0)
	_say_priority(Lore.RAISE_LINES if _medic_present() else Lore.RAISE_LINES_ANY)
	if net_mode == "host":
		_broadcast("raise", {"i": fallen.index})
	print("RAISE: поднят ", fallen.role, " · hp ", hp)


func _tick_down(delta: float) -> void:
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return
	if down_index < 0:
		raise_actor = -1
		return
	if net_mode == "client":
		return  # остаток времени, актёр и прогресс приходят снапшотом
	var prev_actor := int(raise_actor)
	raise_actor = _raise_actor()
	if raise_actor < 0 or raise_actor != prev_actor:
		# ушли или сменили помощника — прогресс сбрасывается
		raise_hold = 0.0
	down_t = maxf(0.0, down_t - delta)
	if down_t <= 0.0:
		down_index = -1
		raise_hold = 0.0
		raise_actor = -1
		_lose()
		return
	# подъём: медик ускоряет, но и без него дело идёт
	if raise_actor >= 0:
		if raise_actor == medic_index() and raise_ready():
			raise_hold += delta / RAISE_HOLD
		else:
			raise_hold += delta / RAISE_HOLD_ANY
	if raise_hold >= 1.0:
		do_raise()


# --- новобранец: бинокль ---

func _scout_active() -> bool:
	scout_holder = -1
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return false
	if debug_scout:
		for p in players:
			if is_instance_valid(p) and p.role_id == ROLE_ROOKIE:
				scout_holder = p.index
				return true
		return false
	if net_mode == "client":
		if my_slot < 0 or my_slot >= KEYS.size():
			return false
		var me = player_at(my_slot)
		if me == null or me.role_id != ROLE_ROOKIE or me.downed or not me.input_enabled:
			return false
		if _held(my_slot, "ability"):
			scout_holder = my_slot
			return true
		return false
	for p in players:
		if not is_instance_valid(p) or p.role_id != ROLE_ROOKIE:
			continue
		if p.downed or not p.input_enabled:
			continue
		if p.ctl == "local" and _held(p.index, "ability"):
			scout_holder = p.index
			return true
		if p.ctl == "net_remote" and bool(p.net_hold):
			scout_holder = p.index
			return true
	return false


func _scout_text() -> String:
	var lines: Array = ["БИНОКЛЬ · ВРАГИ СКВОЗЬ МЕШКИ"]
	if state == M_BATTLE:
		var waves := _waves()
		if wave_index < waves.size():
			var row: Dictionary = waves[wave_index]
			var cnt := 0
			for k in ["walker", "runner", "shooter", "brute", "diver", "climber"]:
				cnt += int(row.get(k, 0))
			var left: float = maxf(0.0, float(row["at"]) - battle_elapsed)
			lines.append("ВОЛНА %d/%d · %d ВРАГОВ · %d С" % [
				wave_index + 1, waves.size(), cnt, int(ceil(left))])
		elif not boss_spawned:
			lines.append("ВОЛНЫ КОНЧИЛИСЬ · ДАЛЬШЕ ГЛАВАРЬ")
	var waiting := 0
	for e in enemies:
		if is_instance_valid(e) and e.spawn_t > 0.0:
			waiting += 1
	if waiting > 0:
		lines.append("НА ПОДХОДЕ: %d" % waiting)
	return "\n".join(lines)


# --- общий тик ролей ---

func _tick_roles(delta: float) -> void:
	order_cd = maxf(0.0, order_cd - delta)
	if order_t > 0.0:
		order_t = maxf(0.0, order_t - delta)
		order_age += delta
	scout_on = _scout_active()
	scout_text = _scout_text() if scout_on else ""
	if scout_on and not scout_barked:
		scout_barked = true
		_say_bark(Lore.SCOUT_LINES)
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		mine_hold = 0.0
		mine_holder = -1
		raise_hold = 0.0
		return

	var mine_by := -1
	var order_by := -1
	if net_mode == "client":
		# клиент-медик сообщает хосту, что клавиша зажата: подъём считает хост
		if my_slot >= 0:
			var me = player_at(my_slot)
			if me != null:
				var want: bool = me.input_enabled and not me.downed \
					and Input.is_physical_key_pressed(_key_of(my_slot, "ability"))
				if want != bool(me.net_hold):
					me.net_hold = want
					srv_role.rpc_id(1, "hold", want)
				if want:
					match me.role_id:
						ROLE_SERGEANT:
							order_by = my_slot
						ROLE_SAPPER:
							mine_by = my_slot
	else:
		for p in players:
			if not is_instance_valid(p) or not p.input_enabled or p.downed or p.ctl != "local":
				continue
			if not _held(p.index, "ability"):
				continue
			match p.role_id:
				ROLE_SERGEANT:
					order_by = p.index
				ROLE_SAPPER:
					mine_by = p.index

	# приказ — по свежему нажатию, иначе он сажался бы сам каждые девять секунд
	if order_by >= 0 and not order_prev:
		place_order(order_by)
	order_prev = order_by >= 0

	# мина — зажать
	if mine_by != mine_holder:
		mine_hold = 0.0
	mine_holder = mine_by
	if mine_by >= 0:
		mine_hold += delta
		if mine_hold >= MINE_HOLD:
			mine_hold = 0.0
			place_mine(mine_by)


# ------------------------------------------------------- прокачка и режимы ---

func _load_record() -> void:
	var cf := ConfigFile.new()
	if cf.load(RECORD_PATH) == OK:
		record_wave = int(cf.get_value("survival", "best", 0))
	hud.set_record(record_wave)


func _save_record() -> void:
	var cf := ConfigFile.new()
	cf.set_value("survival", "best", record_wave)
	cf.save(RECORD_PATH)


func fire_cooldown(index := -1) -> float:
	var cd := 0.27 * pow(0.75, float(up["fire"]))
	if ammo_timer > 0.0:
		cd *= 0.6
	if index >= 0:
		cd *= order_fire_mul(index)
	return cd


func bullet_damage() -> int:
	return 1 + int(up["damage"])


## Стоит ли точка внутри стен: нужно верхолазу, чтобы понять, что он
## уже перелез и анимация больше не нужна.
func in_walls(pos: Vector2) -> bool:
	return is_instance_valid(arena) and arena.inside_walls(pos, 2.0)


## Жёсткая гарантия, что боец не окажется внутри мешков: см. arena.resolve_walls.
func fix_walls(pos: Vector2, radius: float) -> Vector2:
	if not is_instance_valid(arena):
		return pos
	return arena.resolve_walls(pos, radius)


func player_speed(index := -1) -> float:
	var sp := 196.0 * (1.0 + 0.12 * float(up["speed"]))
	if index >= 0:
		sp *= order_slow_mul(index)
		sp *= water_slow_mul(index)
		sp *= carry_slow_mul(index)
	return sp


## Вода по колено: в затопленном окопе шаг тяжелее (глава 4).
func water_slow_mul(index: int) -> float:
	if chapter != 4:
		return 1.0
	var p = player_at(index)
	if p == null:
		return 1.0
	return WATER_SLOW if in_water(p.global_position) else 1.0


## Двое несут — они и идут медленнее всех.
func carry_slow_mul(index: int) -> float:
	if wounded_index < 0:
		return 1.0
	return CARRY_SLOW if carry_ids.has(index) else 1.0


func in_water(pos: Vector2) -> bool:
	if chapter != 4:
		return false
	for w in arena.WATER:
		if pos.distance_to(w["p"]) <= float(w["r"]):
			return true
	return false


## Пуля в воде вязнет: скорость падает, а значит и дальность.
func bullet_water(pos: Vector2) -> float:
	return WATER_BULLET if in_water(pos) else 1.0


func rope_soft() -> float:
	return ROPE_SOFT * (1.0 + 0.25 * float(up["rope"]))


func rope_hard() -> float:
	return ROPE_HARD * (1.0 + 0.25 * float(up["rope"]))


func _spawn_boss(hp_total: int, label: String, kind := "boss") -> void:
	if boss_spawned:
		return
	boss_spawned = true
	boss_label = label
	# главарь выходит перед отрядом, а не в углу: его атаки должны быть рядом
	var c := squad_center()
	var towards := (Vector2(640.0, 360.0) - c)
	if towards.length() < 1.0:
		towards = Vector2.DOWN
	var pos := c + towards.normalized() * 300.0
	pos.x = clampf(pos.x, 90.0, 1190.0)
	pos.y = clampf(pos.y, 90.0, 630.0)
	_spawn_enemy(kind, pos)
	var e = enemies.back()
	e.hp = hp_total
	e.max_hp = hp_total
	e.radius = 30.0
	boss = e
	arena.flash = 0.8
	shake = 12.0
	play_sfx("boss_roar")
	# своя тема на каждого босса: у «Солнца» пульс лучами, у главаря марш
	_music_start("boss_2" if kind == "boss_ray" else "boss_1")
	hud.show_boss(label, hp_total, hp_total)
	_say_priority([[0, "Вот и главарь. Не подпускайте его к верёвке."]])
	print("BOSS: ", label, " hp ", hp_total)


func spawn_boss_minions(pos: Vector2) -> void:
	for i in 2:
		var off := Vector2(-70.0 + 140.0 * float(i), 0.0)
		var at := pos + off
		at.x = clampf(at.x, 45.0, 1235.0)
		at.y = clampf(at.y, 45.0, 675.0)
		_spawn_enemy("walker", at)
	arena.flash = maxf(arena.flash, 0.35)


func squad_center() -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for p in players:
		if is_instance_valid(p) and not p.downed and _fighter_active(p):
			c += p.global_position
			n += 1
	if n == 0:
		return Vector2(640.0, 400.0)
	return c / float(n)


## Игроки должны стоять в проходе залпа. Кто не успел — рвём верёвку.
func boss_volley_result(pos: Vector2, safe_angle: float, safe_half: float) -> void:
	var outside := 0
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		var a: float = (p.global_position - pos).angle()
		if absf(EnemyScript.ang_diff(a, safe_angle)) > safe_half:
			outside += 1
	if outside > 0:
		_rupture(outside)


func boss_stomp(pos: Vector2, radius: float) -> void:
	arena.flash = 0.9
	shake = maxf(shake, 22.0)
	play_sfx("artillery")
	play_sfx("squad_hit")
	_say_bark([[0, "Топот! Отходим!"]])
	var hit := false
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		if p.global_position.distance_to(pos) < radius:
			p.hurt_flash = 1.0
			if p.invuln <= 0.0:
				hit = true
				p.knock = (p.global_position - pos).normalized() * 540.0
	if hit:
		damage(2, "stomp")


func _rupture(outside: int) -> void:
	rope_broken_t = 2.6
	shake = maxf(shake, 16.0)
	arena.flash = 0.8
	play_sfx("squad_hit")
	_say_priority([[0, "Верёвку порвало! Сходимся!"], [1, "Держи конец, держи!"]])
	damage(mini(3, outside), "rupture")


func apply_upgrade(id: String) -> void:
	up[id] = int(up.get(id, 0)) + 1
	match id:
		"hp":
			max_hp = mini(MAX_HP + 8, max_hp + 2)
			hp = mini(max_hp, hp + 1)
			hud.set_hp(hp, max_hp)
		"stub":
			stub_ready = true
	print("UPGRADE: ", id, " -> ", up[id])


func _begin_survival() -> void:
	state = M_SURVIVAL
	survival_wave = 0
	survival_rest = 1.2
	_set_players_active(true)
	hud.set_mode(M_SURVIVAL)
	current_objective = "ДЕРЖАТЬСЯ"
	current_wave = ""
	hud.set_objective(current_objective)
	hud.set_survival(0, 0)


func _tick_survival(delta: float) -> void:
	hud.set_survival(survival_wave, enemies.size())
	if not enemies.is_empty():
		return
	if survival_rest > 0.0:
		survival_rest -= delta
		if survival_rest <= 0.0:
			_next_survival_wave()
		return
	if survival_wave == 0:
		_next_survival_wave()
	else:
		# волна выбита: передышка, потом следующая (главарь каждые пять волн)
		survival_rest = 4.0


func _next_survival_wave() -> void:
	survival_wave += 1
	if survival_wave > record_wave:
		record_wave = survival_wave
		_save_record()
		hud.set_record(record_wave)
	var n := survival_wave
	var counts := {
		"walker": mini(10, 2 + n),
		"runner": mini(4, int(n / 2)),
		"shooter": mini(4, int(n / 3)),
		"brute": mini(2, int(n / 5)),
		"diver": mini(4, int(n / 4)),
		"climber": mini(3, int((n - 1) / 3)),
	}
	var used: Array = []
	for k in ENEMY_KINDS:
		for i in int(counts.get(k, 0)):
			_spawn_enemy(k, _take_spawn(used))
	if int(up["stub"]) > 0:
		stub_ready = true
	# каждые пять волн — главарь, с него падает предмет-улучшение.
	# Чётные пятёрки — «солнце» с лучами, нечётные — мясной главарь.
	if survival_wave % 5 == 0:
		boss_spawned = false
		var tier: int = survival_wave / 5
		if tier % 2 == 1:
			_spawn_boss(28 + survival_wave * 7, "ГЛАВАРЬ · ВОЛНА %d" % survival_wave)
		else:
			_spawn_boss(24 + survival_wave * 6, "СОЛНЦЕ · ВОЛНА %d" % survival_wave, "boss_ray")
	hud.set_survival(survival_wave, enemies.size())
	play_sfx("artillery")
	if survival_wave % 3 == 1:
		_say_bark(Lore.SURVIVAL_BARKS[randi() % Lore.SURVIVAL_BARKS.size()])
	print("SURVIVAL: волна ", survival_wave, " врагов ", enemies.size())


func _set_players_active(v: bool) -> void:
	for p in players:
		if is_instance_valid(p):
			p.input_enabled = v


func _clear_run() -> void:
	strikes.clear()
	rings.clear()
	beams.clear()
	pull = {}
	_set_night(false)
	captive_enemy = null
	escort_on = false
	captive_roll = CAPTIVE_ROLL
	escort_wave = ESCORT_WAVE
	officer_respawn = 0.0
	nav_marker_field = PackedInt32Array()
	wounded_index = -1
	wounded_t = 0.0
	carry_ids = []
	retreat = false
	retreat_t = 0.0
	chase_t = CHASE_WAVE
	chapter4_brought = false
	chapter4_lost = false
	enemy_mines.clear()
	field_on = false
	field_t = 0.0
	field_wave_t = FIELD_WAVE
	mortar_barked = false
	scout_holder = -1
	if eclipse_on:
		end_eclipse()
	knife_used = false
	knife_hold = 0.0
	knife_holder = -1
	knife_flash = 0.0
	sacrificed = -1
	sacrificed_name = ""
	order_pos = Vector2.ZERO
	order_t = 0.0
	order_cd = 0.0
	order_age = 0.0
	order_prev = false
	mines.clear()
	mine_hold = 0.0
	mine_holder = -1
	raise_hold = 0.0
	raise_actor = -1
	down_index = -1
	down_t = 0.0
	down_total = DOWN_TIME
	downs_this_run = 0
	scout_on = false
	scout_text = ""
	mine_barked = false
	scout_barked = false
	hud.set_knife_ready(false)
	for p in players:
		if is_instance_valid(p):
			p.queue_free()
	players.clear()
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	for id in enemy_proxies.keys():
		var g = enemy_proxies[id]
		if is_instance_valid(g):
			g.queue_free()
	enemy_proxies.clear()
	for id in loot_proxies.keys():
		var lo = loot_proxies[id]
		if is_instance_valid(lo):
			lo.queue_free()
	loot_proxies.clear()
	if is_instance_valid(loot_node):
		for l in loot_node.get_children():
			l.queue_free()
	if is_instance_valid(bullet_node):
		for b in bullet_node.get_children():
			b.queue_free()
	radio_queue.clear()
	radio_line = []
	radio_time = 0.0
	boss = null
	boss_spawned = false
	if is_instance_valid(hud):
		hud.clear_boss()
	if is_instance_valid(arena):
		arena.reset()
	if is_instance_valid(hud):
		hud.set_subtitle("", Color.WHITE, "")


## Новая глава начинается с начала окопа. Без этого глава 5 сразу
## закрывалась бы, если отряд остался у метки выхода главы 4.
func _place_squad_at_start() -> void:
	var spots: Array = START_POS
	for i in players.size():
		var p = players[i]
		if not is_instance_valid(p):
			continue
		p.global_position = spots[i % spots.size()]
		p.velocity = Vector2.ZERO
		p.knock = Vector2.ZERO
		p.downed = false
	nav_fields.clear()


func _spawn_players(n: int) -> void:
	for i in clampi(n, 1, NET_MAX):
		var p = PlayerScript.new()
		p.name = "P%d" % (i + 1)
		p.setup(i, Lore.COLORS[i], Lore.ROLES[i], KEYS[i]["move"], KEYS[i]["fire"], self)
		p.role_id = i
		p.ability_key = int(KEYS[i]["ability"])
		# геймпады раздаём по порядку; кому не хватило — играет с клавиатуры
		var pads := Input.get_connected_joypads()
		if net_mode == "off" and i < pads.size():
			p.pad = pads[i]
		elif net_mode == "client" and i == my_slot and not pads.is_empty():
			p.pad = pads[0]
		if net_mode == "host":
			if i == 0:
				p.ctl = "local"
			else:
				p.ctl = "net_remote"
			p.move_keys = KEYS[0]["move"]
			p.fire_key = KEYS[0]["fire"]
		elif net_mode == "client":
			p.ctl = "replica"
		else:
			p.ctl = "local"
		squad_node.add_child(p)
		p.global_position = START_POS[i]
		_add_lantern(p)
		players.append(p)


## Фонарь и мягкая подсветка под ногами: ночью это единственный свет,
## который есть у отряда.
func _add_lantern(p) -> void:
	if not is_instance_valid(p):
		return
	var lantern := PointLight2D.new()
	lantern.texture = lantern_tex
	lantern.texture_scale = LANTERN_SCALE
	lantern.energy = LANTERN_ENERGY
	lantern.color = Color(1.0, 0.94, 0.78)
	lantern.visible = night
	p.add_child(lantern)
	p.lantern = lantern
	var soft := PointLight2D.new()
	soft.texture = glow_tex
	soft.texture_scale = 0.95
	soft.energy = 0.38
	soft.color = Color(0.88, 0.86, 0.74)
	soft.visible = night
	p.add_child(soft)
	p.lantern_glow = soft


# ------------------------------------------------------------- ночь ---

func _set_night(on: bool) -> void:
	night = on
	if is_instance_valid(canvas_mod):
		canvas_mod.color = NIGHT_COLOR if on else Color.WHITE
	if is_instance_valid(shot_light):
		shot_light.visible = on
		shot_light.energy = 0.0
	shot_light_t = 0.0
	for p in players:
		if not is_instance_valid(p):
			continue
		if p.lantern != null:
			p.lantern.visible = on
		if p.lantern_glow != null:
			p.lantern_glow.visible = on
	if is_instance_valid(marker_light):
		marker_light.visible = on and is_instance_valid(arena) and arena.marker_on


func _tick_night(delta: float) -> void:
	if not night:
		return
	for p in players:
		if is_instance_valid(p) and p.lantern != null:
			# фонарь смотрит туда же, куда ствол: конус = направление взгляда
			p.lantern.rotation = p.aim_dir.angle() - PI * 0.5
	if shot_light_t > 0.0:
		shot_light_t = maxf(0.0, shot_light_t - delta)
		if is_instance_valid(shot_light):
			shot_light.energy = shot_light_t * 16.0


## Вспышка выстрела в темноте: по ней видно, откуда стреляют.
func _flash_shot(pos: Vector2) -> void:
	if not night or not is_instance_valid(shot_light):
		return
	shot_light.global_position = pos
	shot_light_t = 0.1
	shot_light.energy = 1.7


# ---------------------------------------------------------------- кадры ---

func _process(delta: float) -> void:
	if paused:
		# пауза в одиночной игре: мир выключен — и боевые таймеры тоже.
		# Иначе отряд на нуле проигрывал забег, пока игрок смотрит меню паузы
		_tick_shake(delta)
		_tick_ambient(delta)
		return
	_tick_shake(delta)
	_tick_ambient(delta)
	_tick_buffs(delta)
	_tick_strikes(delta)
	_tick_rings(delta)
	_tick_beams(delta)
	_tick_pull(delta)
	_tick_night(delta)
	if field_on:
		_tick_field_visual()
	if state == M_PROLOGUE or state == M_BATTLE or state == M_SURVIVAL:
		_tick_knife(delta)
	_tick_roles(delta)
	_tick_mines(delta)
	_tick_down(delta)
	_tick_wounded(delta)
	rope_broken_t = maxf(0.0, rope_broken_t - delta)

	if state == M_LOBBY:
		_lobby_tick(delta)
	if net_mode == "host":
		_tick_grace(delta)
	if net_mode == "client":
		_tick_reconnect(delta)
		_connect_watchdog(delta)
		_tick_net_health(delta)
		if net_started:
			input_acc += delta
			if input_acc >= 1.0 / INPUT_HZ:
				input_acc = 0.0
				_send_local_input()
		return

	if net_mode == "host" and _has_clients() and state != M_LOBBY:
		snap_acc += delta
		if snap_acc >= 1.0 / SNAPSHOT_HZ:
			snap_acc = 0.0
			cli_snapshot.rpc(_build_snapshot())

	_tick_radio(delta)
	if state == M_PROLOGUE:
		_tick_prologue(delta)
	elif state == M_BATTLE:
		_tick_battle(delta)
	elif state == M_SURVIVAL:
		_tick_survival(delta)
	elif state == M_VICTORY:
		victory_delay -= delta
		if victory_delay <= 0.0 and _radio_idle():
			_open_letter()


func _physics_process(delta: float) -> void:
	if net_mode == "client":
		return
	_update_rope()
	_tick_nav(delta)
	_tick_threat()


## Кто на кого нацелен: враги разбирают бойцов поровну, а не липнут к одному.
## Считаем раз в кадр по прошлым целям — врагам хватает с задержкой в кадр.
func _tick_threat() -> void:
	threat.clear()
	for e in enemies:
		if not is_instance_valid(e) or e.ghost:
			continue
		var tgt = e.target
		if is_instance_valid(tgt) and not tgt.downed and tgt.visible:
			threat[tgt.index] = int(threat.get(tgt.index, 0)) + 1


## Поле расстояний пересчитываем пачкой на всех: врагам оно общее.
func _tick_nav(delta: float) -> void:
	if nav == null:
		return
	nav_timer -= delta
	if nav_timer > 0.0:
		return
	nav_timer = 0.35
	nav_fields.clear()
	for p in players:
		if is_instance_valid(p):
			nav_fields[p.index] = nav.dist_field(p.global_position)


func _send_local_input() -> void:
	if net_mode != "client" or my_slot < 0:
		return
	var in_battle := state == M_PROLOGUE or state == M_BATTLE or state == M_SURVIVAL
	if not in_battle and state != M_LOBBY:
		return
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	# геймпад: в казарме просто ходим, в бою ещё и стреляем
	for pad_id in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(pad_id, JOY_AXIS_LEFT_Y))
		if v.length() > 0.35:
			dir += v
			break
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_LEFT):
			dir.x -= 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_RIGHT):
			dir.x += 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_UP):
			dir.y -= 1.0
		if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_DPAD_DOWN):
			dir.y += 1.0
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	var fire := in_battle and Input.is_physical_key_pressed(KEY_E)
	if in_battle:
		# гости на геймпаде: A/RB — огонь, как у локальных бойцов
		for pad_id in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(pad_id, JOY_BUTTON_A) \
					or Input.is_joy_button_pressed(pad_id, JOY_BUTTON_RIGHT_SHOULDER):
				fire = true
				break
	srv_input.rpc_id(1, dir, fire)


func _tick_prologue(delta: float) -> void:
	if not prologue_reached:
		# боец без владельца (гость отвалился) не должен держать пролог
		var ok := false
		for p in players:
			if not _fighter_active(p):
				continue
			ok = true
			if p.global_position.distance_to(MARKER_POS) > 84.0:
				ok = false
				break
		if ok:
			prologue_reached = true
			prologue_wait = 3.0
			arena.set_marker(MARKER_POS, false)
			current_objective = "ДЕРЖАТЬ ЛИНИЮ"
			hud.set_objective(current_objective)
			_say(Lore.AT_MARKER)
	else:
		prologue_wait -= delta
		if prologue_wait <= 0.0:
			_begin_battle()


func _tick_battle(delta: float) -> void:
	if chapter == 3:
		_tick_chapter_three(delta)
		return
	if chapter == 4:
		_tick_chapter_four(delta)
		return
	if chapter == 5:
		_tick_chapter_five(delta)
		return
	if chapter == 6:
		_tick_chapter_six(delta)
		return
	if chapter == 7:
		_tick_chapter_seven(delta)
		return
	battle_elapsed += delta
	var left: float = maxf(0.0, BATTLE_LENGTH - battle_elapsed)
	hud.set_timer(left)
	var waves := _waves()
	while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
		_spawn_wave(waves[wave_index], wave_index)
		wave_index += 1
	# глава кончается не по таймеру, а когда убит главарь в конце волн
	if not boss_spawned and wave_index >= waves.size() and enemies.is_empty():
		current_wave = ""
		hud.set_wave("")
		hud.set_timer_visible(false)
		if chapter == 2:
			_say_priority(Lore.CH2_WAVE3)
			_spawn_boss(54, "СОЛНЦЕ · ГЛАВА 2", "boss_ray")
		else:
			_spawn_boss(46, "ГЛАВАРЬ · ГЛАВА 1")
	elif left <= 0.0 and not boss_spawned:
		# страховка: время вышло, а волны почему-то живы — всё равно выпускаем босса
		if chapter == 2:
			_spawn_boss(54, "СОЛНЦЕ · ГЛАВА 2", "boss_ray")
		else:
			_spawn_boss(46, "ГЛАВАРЬ · ГЛАВА 1")


func _hud_set_timer(left: float) -> void:
	hud.set_timer(left)


# --------------------------------------------------------- глава 3 «Язык» ---

## Ночь, три волны, потом «язык»: его нельзя убить, его надо довести до метки.
func _start_chapter_three() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	chapter = 3
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	escort_on = false
	captive_enemy = null
	captive_roll = CAPTIVE_ROLL
	escort_wave = ESCORT_WAVE
	officer_respawn = 0.0
	if nav != null:
		nav_marker_field = nav.dist_field(MARKER_POS)
	hp = mini(max_hp, hp + 2)
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ТРЕТИЙ ДЕНЬ · ВЗЯТЬ ЯЗЫКА"
	hud.set_objective(current_objective)
	_set_night(true)
	arena.set_marker(MARKER_POS, false)
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH3_INTRO)
	print("CHAPTER: 3 (ночь), hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _tick_chapter_three(delta: float) -> void:
	if not escort_on:
		battle_elapsed += delta
		hud.set_timer(maxf(0.0, BATTLE_LENGTH - battle_elapsed))
		var waves := _waves()
		while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
			_spawn_wave(waves[wave_index], wave_index)
			wave_index += 1
		if captive_enemy == null and wave_index >= waves.size() and enemies.is_empty():
			officer_respawn -= delta
			if officer_respawn <= 0.0:
				_spawn_officer()
			return
		if wave_index >= waves.size() and captive_enemy == null:
			# «языка» убили: следующий подойдёт, глава не встаёт намертво
			officer_respawn -= delta
			if officer_respawn <= 0.0:
				_spawn_officer()
		return

	if captive_enemy == null or not is_instance_valid(captive_enemy):
		captive_enemy = null
		officer_respawn -= delta
		if officer_respawn <= 0.0:
			_spawn_officer()
		return
	if captive_enemy.captive:
		_tick_captive(delta)
	# пока ведём — подкрепления, чтобы дорога не была прогулкой
	escort_wave -= delta
	if escort_wave <= 0.0:
		escort_wave = ESCORT_WAVE
		_spawn_pack()


## Пленный идёт сам, но только пока кто-то держит: один конвой — шанс вырваться.
func _tick_captive(delta: float) -> void:
	var e = captive_enemy
	if e == null or not is_instance_valid(e):
		return
	var guards := 0
	for p in players:
		if is_instance_valid(p) and not p.downed \
				and p.global_position.distance_to(e.global_position) <= CAPTIVE_KEEP:
			guards += 1
	e.captive_goal = MARKER_POS
	e.captive_speed = CAPTIVE_WALK if guards >= 1 else 0.0
	captive_roll -= delta
	if captive_roll <= 0.0:
		captive_roll = CAPTIVE_ROLL
		if guards < 2 and randf() < CAPTIVE_ESCAPE:
			_escape_captive()
			return
	if e.global_position.distance_to(MARKER_POS) <= CAPTIVE_ARRIVE:
		_captive_arrived()


func _spawn_officer() -> void:
	var used: Array = []
	var at := _take_spawn(used)
	_spawn_enemy("officer", at)
	var e = enemies.back()
	e.hp = 3
	e.max_hp = 3
	captive_enemy = e
	officer_respawn = 0.0
	for i in 2:
		_spawn_enemy("shooter", _take_spawn(used))
	play_sfx("radio")
	if not escort_on:
		_say_priority(Lore.CH3_OFFICER)
	# шорох и вспышка в темноте: видно, откуда он вышел
	if night and is_instance_valid(shot_light):
		shot_light.global_position = at
		shot_light_t = 0.7
		shot_light.energy = 1.3
	print("OFFICER: на поле в ", at)


## Вызывается врагом, когда офицеру осталось одно сердце: он бросает оружие.
func on_officer_surrenders(e) -> void:
	if chapter != 3 or not is_instance_valid(e) or e.captive:
		return
	e.captive = true
	e.hp = 1
	e.speed = 0.0
	e.captive_speed = 0.0
	e.captive_goal = MARKER_POS
	e.target = null
	captive_enemy = e
	captive_roll = CAPTIVE_ROLL
	escort_on = true
	escort_wave = ESCORT_WAVE
	current_objective = "ДОВЕСТИ ЯЗЫКА ДО МЕТКИ"
	hud.set_objective(current_objective)
	hud.set_timer_visible(false)
	current_wave = ""
	hud.set_wave("")
	arena.set_marker(MARKER_POS, true)
	if is_instance_valid(marker_light):
		marker_light.visible = night
	play_sfx("radio")
	shake = maxf(shake, 6.0)
	_say_priority(Lore.CH3_CAPTURED)
	print("OFFICER: сдался · escort")


func _escape_captive() -> void:
	var e = captive_enemy
	if e == null or not is_instance_valid(e):
		return
	e.captive = false
	e.hp = 2
	e.speed = 96.0
	e.captive_speed = 0.0
	e.invuln_t = 0.0
	e.retarget_t = 0.0
	captive_roll = CAPTIVE_ROLL
	current_objective = "ОН ВЫРВАЛСЯ · ВЗЯТЬ СНОВА"
	hud.set_objective(current_objective)
	play_sfx("radio")
	shake = maxf(shake, 9.0)
	_say_priority(Lore.CH3_ESCAPED)
	print("OFFICER: вырвался")


func _captive_arrived() -> void:
	var e = captive_enemy
	if e != null and is_instance_valid(e):
		e.captive_speed = 0.0
	captive_enemy = null
	escort_on = false
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	_say_priority(Lore.CH3_ARRIVED)
	print("OFFICER: доставлен, глава 3 пройдена")
	_start_chapter_four()


## Подкрепление во время конвоя: пара ходоков и бегун, без объявления волны.
func _spawn_pack() -> void:
	var used: Array = []
	for i in 2:
		_spawn_enemy("walker", _take_spawn(used))
	_spawn_enemy("runner", _take_spawn(used))
	play_sfx("artillery")


## Куда идти пленному: поле расстояний до метки считается один раз.
func captive_dir(pos: Vector2) -> Vector2:
	if nav == null or nav_marker_field.is_empty():
		var d := MARKER_POS - pos
		return d.normalized() if d.length() > 0.01 else Vector2.ZERO
	return nav.step_dir(nav_marker_field, pos)


# --------------------------------------------------------- глава 4 «Дождь» ---

## Затопленный окоп: держим брод, потом отходим. Раненого несут двое —
## или не несут, и тогда он остаётся здесь.
func _start_chapter_four() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	_place_squad_at_start()
	chapter = 4
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	retreat = false
	retreat_t = 0.0
	chase_t = CHASE_WAVE
	wounded_index = -1
	wounded_t = 0.0
	carry_ids = []
	chapter4_brought = false
	chapter4_lost = false
	_set_night(false)
	hp = mini(max_hp, hp + 2)
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ЧЕТВЁРТЫЙ ДЕНЬ · ДЕРЖАТЬ БРОД"
	hud.set_objective(current_objective)
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH4_INTRO)
	print("CHAPTER: 4 (дождь), hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _tick_chapter_four(delta: float) -> void:
	if not retreat:
		battle_elapsed += delta
		hud.set_timer(maxf(0.0, BATTLE_LENGTH - battle_elapsed))
		var waves := _waves()
		while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
			_spawn_wave(waves[wave_index], wave_index)
			wave_index += 1
		if battle_elapsed >= RETREAT_AT or (wave_index >= waves.size() and enemies.is_empty()):
			_begin_retreat()
		return
	retreat_t += delta
	chase_t -= delta
	if chase_t <= 0.0:
		chase_t = CHASE_WAVE
		_spawn_pack()
	if _squad_at_exit():
		_four_done()


func _begin_retreat() -> void:
	retreat = true
	retreat_t = 0.0
	chase_t = CHASE_WAVE
	battle_elapsed = 0.0
	hud.set_timer_visible(false)
	current_wave = ""
	hud.set_wave("")
	_update_ch4_objective()
	arena.set_marker(MARKER_POS, true)
	play_sfx("artillery")
	shake = maxf(shake, 7.0)
	_say_priority(Lore.CH4_RETREAT)
	print("CH4: отход открыт")


func _update_ch4_objective() -> void:
	if wounded_index >= 0:
		current_objective = "НЕСИТЕ ЕГО К МЕТКЕ — ВДВОЁМ"
	elif retreat:
		current_objective = "ОТХОД · К МЕТКЕ"
	else:
		current_objective = "ДЕРЖАТЬ БРОД"
	hud.set_objective(current_objective)


## Все живые у метки (и раненый, если он есть, тоже).
func _squad_at_exit() -> bool:
	var alive := 0
	for p in players:
		if not _fighter_active(p) or p.downed:
			continue
		alive += 1
		if p.global_position.distance_to(MARKER_POS) > EXIT_RADIUS:
			return false
	if alive < 1:
		return false
	if wounded_index >= 0:
		var body = player_at(wounded_index)
		if body == null or body.global_position.distance_to(MARKER_POS) > WOUNDED_SAVE:
			return false
	return true


func _four_done() -> void:
	if wounded_index >= 0:
		_wounded_saved()
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	_say_priority(Lore.CH4_DONE)
	print("CH4: отошли")
	_start_chapter_five()


# --- раненый: не поднять, только вынести ---

func _go_wounded(victim := -1) -> void:
	var fallen = player_at(victim) if victim >= 0 else _pick_down_victim()
	if fallen == null or fallen.downed:
		fallen = _pick_down_victim()
	if fallen == null:
		_lose()
		return
	if wounded_index >= 0:
		# двоих не вынести: второй остаётся, где лёг.
		# hp обязательно возвращаем хотя бы до одного сердца: иначе следующий
		# же удар уносил ещё одного, и отряд стирался по одному без поражения
		fallen.downed = true
		fallen.velocity = Vector2.ZERO
		arena.add_corpse(fallen.global_position, fallen.aim_dir)
		_gone_player(fallen)
		hp = maxi(1, hp)
		hud.set_hp(hp, max_hp)
		shake = maxf(shake, 12.0)
		play_sfx("squad_hit")
		_say_priority(Lore.CH4_SECOND_LOSS)
		print("WOUNDED: второй уже не встанет")
		if _active_fighters() <= 0:
			_lose()
		return
	fallen.downed = true
	fallen.invuln = 0.0
	fallen.velocity = Vector2.ZERO
	wounded_index = fallen.index
	wounded_t = WOUNDED_TIME
	carry_ids = []
	hp = maxi(1, hp)
	hud.set_hp(hp, max_hp)
	hud.set_knife_ready(false)
	shake = maxf(shake, 14.0)
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.45)
	play_sfx("squad_hit")
	_say_priority(Lore.CH4_WOUNDED)
	_update_ch4_objective()
	print("WOUNDED: ", fallen.role, " ранен, нужны двое")


## Носилки: двое ближайших поднимают его и идут медленнее. Никто не держит —
## отсчёт идёт, и он не встанет.
func _tick_wounded(delta: float) -> void:
	if net_mode == "client":
		return
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return
	if wounded_index < 0:
		return
	var body = player_at(wounded_index)
	if body == null or not is_instance_valid(body):
		wounded_index = -1
		carry_ids = []
		return
	var near: Array = []
	for p in players:
		if not is_instance_valid(p) or p.downed:
			continue
		var d: float = p.global_position.distance_to(body.global_position)
		if d <= CARRY_KEEP:
			near.append({"i": p.index, "d": d})
	near.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	if near.size() >= 2:
		carry_ids = [int(near[0]["i"]), int(near[1]["i"])]
		var a = player_at(carry_ids[0])
		var b = player_at(carry_ids[1])
		if a != null and b != null:
			var mid: Vector2 = (a.global_position + b.global_position) * 0.5
			body.global_position = body.global_position.lerp(mid, clampf(delta * 4.0, 0.0, 1.0))
	else:
		if near.size() == 1:
			carry_ids = [int(near[0]["i"])]
		else:
			carry_ids = []
		wounded_t -= delta
	if wounded_t <= 0.0:
		_wounded_dies()
		return
	if retreat and body.global_position.distance_to(MARKER_POS) <= WOUNDED_SAVE:
		_wounded_saved()


## Боец выбывает из отряда (нож, ранение в главе 4). Одна точка выхода:
## тут же чистим навигацию, уведомляем клиентов и проверяем, что отряд не пуст.
func _gone_player(p) -> void:
	if p == null or not is_instance_valid(p):
		return
	var idx := int(p.index)
	if not fallen_slots.has(idx):
		fallen_slots.append(idx)
	if players.has(p):
		players.erase(p)
	p.queue_free()
	nav_fields.clear()
	threat.erase(idx)
	if net_mode == "host":
		_broadcast("gone", {"i": idx})
	if _active_fighters() <= 0:
		_lose()


## Сколько бойцов реально в игре: у хоста запасной (без пира) не считается,
## иначе пролог ждёт замороженное тело никем не управляемого бойца.
func _fighter_active(p) -> bool:
	if not is_instance_valid(p):
		return false
	if net_mode == "off":
		return true
	if net_mode == "host":
		if int(p.index) == 0:
			return true
		return slot_peer.has(int(p.index)) or slot_grace.has(int(p.index))
	return true


func _active_fighters() -> int:
	var n := 0
	for p in players:
		if _fighter_active(p):
			n += 1
	return n


## Перед новой сценой отряд не должен оставаться «на нуле»: либо поднимаем
## упавшего, либо (если живых нет) честно проигрываем. Возвращает false,
## если сцену начинать уже нельзя.
func _resolve_downed_for_transition() -> bool:
	if _active_fighters() <= 0:
		_lose()
		return false
	if down_index >= 0:
		var fallen = player_at(down_index)
		down_index = -1
		down_t = 0.0
		raise_hold = 0.0
		raise_actor = -1
		if fallen != null and is_instance_valid(fallen):
			fallen.downed = false
			fallen.invuln = DOWN_INVULN
			fallen.pulse_t = PULSE_TIME
		hp = maxi(1, hp)
		hud.set_hp(hp, max_hp)
	return true


## Всё, что прилетело из прошлой сцены и может ударить в новой: снаряды,
## кольца, лучи, притяжение, ловушки, мины поля и «затмение».
func _clear_combat_leftovers(wipe_enemies := true) -> void:
	strikes.clear()
	rings.clear()
	beams.clear()
	pull = {}
	mines.clear()
	enemy_mines.clear()
	field_on = false
	# умения ролей не переезжают в следующую главу
	order_t = 0.0
	order_cd = 0.0
	order_age = 0.0
	mine_hold = 0.0
	mine_holder = -1
	knife_hold = 0.0
	raise_hold = 0.0
	raise_actor = -1
	if is_instance_valid(bullet_node):
		for b in bullet_node.get_children():
			if is_instance_valid(b):
				b.queue_free()
	if eclipse_on:
		end_eclipse()
	if wipe_enemies:
		for e in enemies:
			if is_instance_valid(e):
				e.queue_free()
		enemies.clear()
		for id in enemy_proxies.keys():
			var g = enemy_proxies[id]
			if is_instance_valid(g):
				g.queue_free()
		enemy_proxies.clear()
		boss = null
		boss_spawned = false


func _wounded_dies() -> void:
	var body = player_at(wounded_index)
	wounded_index = -1
	carry_ids = []
	chapter4_lost = true
	if body != null and is_instance_valid(body):
		arena.add_corpse(body.global_position, body.aim_dir)
		_gone_player(body)
	if _active_fighters() <= 0:
		_lose()
	shake = maxf(shake, 12.0)
	_update_ch4_objective()
	_say_priority(Lore.CH4_LOST)
	print("WOUNDED: не дождался — отряд ушёл без него")


func _wounded_saved() -> void:
	var body = player_at(wounded_index)
	wounded_index = -1
	carry_ids = []
	chapter4_brought = true
	if body != null and is_instance_valid(body):
		body.downed = false
		body.invuln = DOWN_INVULN
		body.pulse_t = PULSE_TIME
		body.knock = Vector2.ZERO
		body.velocity = Vector2.ZERO
	hp = mini(max_hp, maxi(hp, 2))
	hud.set_hp(hp, max_hp)
	play_sfx("heart")
	_say_priority(Lore.CH4_SAVED)
	print("WOUNDED: вынесли")


# ---------------------------------------------------------- глава 5 «Поле» ---

## Передовая, потом поле: мины видит только сапёр (и то вблизи), а миномёты
## бьют по площадям без всякой видимости.
func _start_chapter_five() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	_place_squad_at_start()
	chapter = 5
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	field_on = false
	field_t = 0.0
	field_wave_t = FIELD_WAVE
	mortar_barked = false
	enemy_mines.clear()
	wounded_index = -1
	carry_ids = []
	_set_night(false)
	hp = mini(max_hp, hp + 2)
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ПЯТЫЙ ДЕНЬ · ЗАЧИСТИТЬ ПЕРЕДОВУЮ"
	hud.set_objective(current_objective)
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH5_INTRO)
	print("CHAPTER: 5 (поле), hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _tick_chapter_five(delta: float) -> void:
	if not field_on:
		battle_elapsed += delta
		hud.set_timer(maxf(0.0, BATTLE_LENGTH - battle_elapsed))
		var waves := _waves()
		while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
			_spawn_wave(waves[wave_index], wave_index)
			wave_index += 1
		if battle_elapsed >= FIELD_AT or (wave_index >= waves.size() and enemies.is_empty()):
			_begin_field()
		return
	field_t += delta
	_tick_field(delta)
	field_wave_t -= delta
	if field_wave_t <= 0.0:
		field_wave_t = FIELD_WAVE
		_spawn_pack()
	if _squad_at_exit():
		_five_done()


func _begin_field() -> void:
	field_on = true
	field_t = 0.0
	field_wave_t = FIELD_WAVE
	battle_elapsed = 0.0
	hud.set_timer_visible(false)
	current_wave = ""
	hud.set_wave("")
	current_objective = "МИННОЕ ПОЛЕ · САПЁР ВПЕРЁД"
	hud.set_objective(current_objective)
	arena.set_marker(MARKER_POS, true)
	_place_enemy_mines()
	# два миномётчика на той стороне поля
	for i in 2:
		_spawn_enemy("mortar", _take_spawn([]))
	_say_priority(Lore.CH5_FIELD)
	play_sfx("artillery")
	shake = maxf(shake, 8.0)
	if net_mode == "host":
		var flat := PackedFloat32Array()
		for m in enemy_mines:
			flat.append_array(PackedFloat32Array([float(m["pos"].x), float(m["pos"].y)]))
		_broadcast("field", {"n": enemy_mines.size(), "d": flat})
	print("CH5: поле открыто, мин ", enemy_mines.size())


func _point_in_wall(p: Vector2, pad: float) -> bool:
	for w in arena.WALLS:
		var r: Rect2 = w["r"]
		if r.grow(pad).has_point(p):
			return true
	return false


func _place_enemy_mines() -> void:
	enemy_mines.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tries := 0
	while enemy_mines.size() < MINE_COUNT and tries < 600:
		tries += 1
		var p := Vector2(rng.randf_range(70.0, 1210.0), rng.randf_range(220.0, 520.0))
		if _point_in_wall(p, 30.0):
			continue
		var too_close := false
		# под самим бойцом мина рванула бы сразу и без предупреждения
		for pl in players:
			if is_instance_valid(pl) and p.distance_to(pl.global_position) < 70.0:
				too_close = true
				break
		if too_close:
			continue
		for m in enemy_mines:
			if p.distance_to(m["pos"]) < 96.0:
				too_close = true
				break
		if too_close:
			continue
		enemy_mines.append({"pos": p, "seen": false, "show": false})


## Мины: сапёр видит вблизи и запоминает, бинокль видит дальше.
## Наступил — взрыв на два сердца по всему отряду.
func _tick_field(delta: float) -> void:
	delta = delta
	if not field_on:
		return
	_tick_field_visual()
	if net_mode == "client":
		return
	for m in enemy_mines.duplicate():
		var pos: Vector2 = m["pos"]
		for p in players:
			if not is_instance_valid(p) or p.downed:
				continue
			if p.global_position.distance_to(pos) <= MINE_TRIP:
				_explode_enemy_mine(m, p)
				break


## Видимость мин считают обе стороны: это чистая картинка.
func _tick_field_visual() -> void:
	var scout = player_at(scout_holder)
	for m in enemy_mines:
		var pos: Vector2 = m["pos"]
		if not m["seen"]:
			for p in players:
				if is_instance_valid(p) and p.role_id == ROLE_SAPPER and not p.downed \
						and p.global_position.distance_to(pos) <= MINE_REVEAL:
					m["seen"] = true
					break
		var show: bool = m["seen"]
		if not show and scout_on and scout != null:
			show = scout.global_position.distance_to(pos) <= MINE_SCOUT
		m["show"] = show


func _explode_enemy_mine(m: Dictionary, victim) -> void:
	var pos: Vector2 = m["pos"]
	enemy_mines.erase(m)
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.8)
		arena.add_impact(pos, Vector2.UP)
	shake = maxf(shake, 16.0)
	play_sfx("artillery")
	if is_instance_valid(victim) and victim.invuln <= 0.0:
		victim.knock = (victim.global_position - pos).normalized() * 430.0
		damage(MINE_BOOM_DAMAGE, "mine", victim.index)
	_say_bark(Lore.CH5_MINE_STEP)


## Залп миномёта: три снаряда по площадям, без всякой видимости.
func mortar_salvo(_from: Vector2) -> void:
	if players.is_empty():
		return
	var living: Array = []
	for p in players:
		if is_instance_valid(p) and not p.downed and _fighter_active(p):
			living.append(p)
	var base: Vector2 = squad_center()
	for i in MORTAR_SALVO:
		var tgt = living[randi() % living.size()] if not living.is_empty() else null
		var at: Vector2 = base if tgt == null else tgt.global_position
		at += Vector2(randf_range(-70.0, 70.0), randf_range(-70.0, 70.0))
		at.x = clampf(at.x, 60.0, 1220.0)
		at.y = clampf(at.y, 60.0, 660.0)
		add_strike(at, 1.25 + float(i) * 0.42, 64.0)
	play_sfx("artillery")
	if not mortar_barked:
		mortar_barked = true
		_say_priority(Lore.CH5_MORTAR)


func _five_done() -> void:
	field_on = false
	enemy_mines.clear()
	if net_mode == "host":
		# у клиента поле иначе остаётся навсегда: мины рисуются, взрывов нет
		_broadcast("field_clear", {})
	arena.set_marker(MARKER_POS, false)
	_say_priority(Lore.CH5_DONE)
	print("CH5: поле перешли")
	_start_chapter_six()


# --------------------------------------------------- глава 6 «Контрудар» ---

## Самый плотный бой: три волны, потом вал. Кто до него дошёл — тот и герой.
func _start_chapter_six() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	chapter = 6
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	surge_on = false
	exit_open = false
	ch7_wave = CH7_WAVE
	ending = ""
	field_on = false
	enemy_mines.clear()
	wounded_index = -1
	carry_ids = []
	_set_night(false)
	hp = mini(max_hp, hp + 3)
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ШЕСТОЙ ДЕНЬ · ДЕРЖАТЬСЯ"
	hud.set_objective(current_objective)
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH6_INTRO)
	print("CHAPTER: 6 (контрудар), hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _tick_chapter_six(delta: float) -> void:
	if not surge_on:
		battle_elapsed += delta
		hud.set_timer(maxf(0.0, BATTLE_LENGTH - battle_elapsed))
		var waves := _waves()
		while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
			_spawn_wave(waves[wave_index], wave_index)
			wave_index += 1
		if battle_elapsed >= SURGE_AT:
			_begin_surge()
		return
	if enemies.is_empty():
		_six_done()


## Вал: всё, что у них осталось, идёт одновременно. Держаться больше нечем.
func _begin_surge() -> void:
	surge_on = true
	current_wave = ""
	hud.set_wave("")
	hud.set_timer_visible(false)
	current_objective = "КОНТРУДАР · ВЫСТОЯТЬ"
	hud.set_objective(current_objective)
	var kinds := ["walker", "walker", "runner", "shooter", "diver", "climber",
		"walker", "brute", "runner", "shooter", "diver", "walker"]
	var used: Array = []
	for i in mini(SURGE_COUNT, kinds.size()):
		_spawn_enemy(kinds[i], _take_spawn(used))
		if i % 3 == 2:
			used.clear()
	arena.flash = maxf(arena.flash, 0.5)
	shake = maxf(shake, 10.0)
	play_sfx("artillery")
	_say_priority(Lore.CH6_SURGE)
	print("CH6: вал, врагов ", enemies.size())


func _six_done() -> void:
	surge_on = false
	_say_priority(Lore.CH6_DONE)
	print("CH6: контрудар отбит")
	_start_bar()


# ------------------------------------------------------------------ бар ---

# ------------------------------------------------- глава 7 «Смена» ---

## Приказ «держать до последнего». Дальше не бой, а выбор:
## уйти тихо, остаться стоять или резать верёвку.
func _start_chapter_seven() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	chapter = 7
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	exit_open = false
	ch7_wave = CH7_WAVE
	ending = ""
	surge_on = false
	field_on = false
	enemy_mines.clear()
	wounded_index = -1
	carry_ids = []
	_set_night(false)
	hp = mini(max_hp, hp + 3)
	hud.set_hp(hp, max_hp)
	hud.set_timer(HOLD_TIME)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "СЕДЬМОЙ ДЕНЬ · ДЕРЖАТЬ ДО ПОСЛЕДНЕГО"
	hud.set_objective(current_objective)
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH7_INTRO)
	print("CHAPTER: 7 (смена), hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _tick_chapter_seven(delta: float) -> void:
	if ending != "":
		return
	battle_elapsed += delta
	var left: float = maxf(0.0, HOLD_TIME - battle_elapsed)
	hud.set_timer(left)
	var waves := _waves()
	while wave_index < waves.size() and battle_elapsed >= float(waves[wave_index]["at"]):
		_spawn_wave(waves[wave_index], wave_index)
		wave_index += 1
	ch7_wave -= delta
	if ch7_wave <= 0.0:
		ch7_wave = CH7_WAVE
		_spawn_pack()
	if not exit_open and battle_elapsed >= EXIT_AT:
		_open_exit()
	if exit_open and _squad_at_exit():
		_ending("leave")
		return
	if left <= 0.0:
		_ending("stand")


## С этого момента приказ можно нарушить: в проволоке есть проход.
func _open_exit() -> void:
	exit_open = true
	arena.set_marker(MARKER_POS, true)
	hud.set_timer_visible(false)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ВЫЙТИ ТИХО — ИЛИ СТОЯТЬ ДО СМЕНЫ"
	hud.set_objective(current_objective)
	_say_priority(Lore.CH7_EXIT)
	print("CH7: проход открыт")


func _ending(kind: String) -> void:
	if ending != "":
		return
	ending = kind
	exit_open = false
	arena.set_marker(MARKER_POS, false)
	if is_instance_valid(marker_light):
		marker_light.visible = false
	hud.set_timer_visible(false)
	shake = maxf(shake, 8.0)
	match kind:
		"leave":
			current_objective = "УШЛИ ТИХО"
			_say_priority(Lore.CH7_LEAVE)
		"stand":
			current_objective = "СТОЯЛИ ДО КОНЦА"
			_say_priority(Lore.CH7_STAND)
		"knife":
			current_objective = "ОДИН ОСТАЛСЯ"
			_say_priority(Lore.CH7_KNIFE)
	hud.set_objective(current_objective)
	print("ENDING: ", kind)
	_win()


## Бар между главами: четыре сердца, у выбывших гаснут навсегда.
## Здесь же голос тех, кого уже нет — из их писем.
func _start_bar() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	_music_start("calm")
	state = M_BAR
	var names: Array = []
	var alive: Array = []
	for i in mini(Lore.NAMES.size(), 4):
		names.append(String(Lore.NAMES[i]))
		alive.append(not fallen_slots.has(i))
	hud.set_mode(M_BAR)
	hud.show_bar(names, alive, _bar_lines())
	if net_mode == "host":
		_broadcast("bar", {"f": fallen_slots.duplicate()})
	elif net_mode == "off":
		_music_stop(2.0)
		play_sfx("radio")
	print("BAR: осталось ", alive.count(true), " из ", alive.size(),
		" · резали верёвку ", stats.get("knife", 0))


func _bar_lines() -> Array:
	var lines: Array = []
	if fallen_slots.is_empty():
		lines.append("Все четверо сидят. Пока все.")
	else:
		for i in fallen_slots:
			lines.append("Сердце %d — погасло." % (int(i) + 1))
	if stats.get("knife", 0) > 0:
		lines.append("Верёвку резали %d раз(а)." % int(stats["knife"]))
	if fallen_slots.has(3):
		lines.append(Lore.KNIFE_LETTER_LOST + ".")
	return lines


func _bar_done() -> void:
	if net_mode == "client":
		srv_advance.rpc_id(1)
		return
	_start_chapter_seven()


func _waves() -> Array:
	if chapter == 7:
		return WAVES_CH7
	if chapter == 6:
		return WAVES_CH6
	if chapter == 5:
		return WAVES_CH5
	if chapter == 4:
		return WAVES_CH4
	if chapter == 3:
		return WAVES_CH3
	return WAVES_CH2 if chapter == 2 else WAVES


## Глава 1 кончилась: не победа, а следующий день. Мир и верёвка те же.
## Прыжок в начало главы по номеру: так «ПРОДОЛЖИТЬ» не гоняет первые дни заново.
func _start_chapter_by_number(n: int) -> void:
	match n:
		2: _start_chapter_two()
		3: _start_chapter_three()
		4: _start_chapter_four()
		5: _start_chapter_five()
		6: _start_chapter_six()
		7: _start_chapter_seven()
	print("LOAD: глава ", chapter, " с начала")


## Автосейв на входе в главу: иначе «продолжить» показывало бы прошлый день.
func _autosave_chapter() -> void:
	if net_mode != "off" or mode == "survival":
		return
	_save_checkpoint()


func _start_chapter_two() -> void:
	if not _resolve_downed_for_transition():
		return
	_clear_combat_leftovers()
	chapter = 2
	wave_index = 0
	battle_elapsed = 0.0
	boss_spawned = false
	boss_label = ""
	hp = mini(max_hp, hp + 2)
	hud.set_hp(hp, max_hp)
	hud.set_timer(BATTLE_LENGTH)
	hud.set_timer_visible(true)
	current_wave = ""
	hud.set_wave("")
	current_objective = "ВТОРОЙ ДЕНЬ · ДЕРЖАТЬ ЛИНИЮ"
	hud.set_objective(current_objective)
	state = M_BATTLE
	hud.set_mode(M_BATTLE)
	_say_priority(Lore.CH2_INTRO)
	print("CHAPTER: 2, hp ", hp, " бойцов ", players.size())
	_autosave_chapter()


func _spawn_wave(w: Dictionary, idx: int) -> void:
	current_wave = "ВОЛНА %d / %d" % [idx + 1, _waves().size()]
	hud.set_wave(current_wave)
	var used: Array = []
	for k in ENEMY_KINDS:
		for i in int(w.get(k, 0)):
			_spawn_enemy(k, _take_spawn(used))
	match String(w["bark"]):
		"w1":
			_say_bark(Lore.WAVE1)
		"w2":
			_say_bark(Lore.WAVE2)
		"w3":
			_say_bark(Lore.WAVE3)
		"c1":
			_say_bark(Lore.CH2_WAVE1)
		"c2":
			_say_bark(Lore.CH2_WAVE2)
		"n1":
			_say_bark(Lore.CH3_WAVE1)
		"n2":
			_say_bark(Lore.CH3_WAVE2)
		"n3":
			_say_bark(Lore.CH3_WAVE3)
		"r1":
			_say_bark(Lore.CH4_WAVE1)
		"r2":
			_say_bark(Lore.CH4_WAVE2)
		"r3":
			_say_bark(Lore.CH4_WAVE3)
		"f1":
			_say_bark(Lore.CH5_WAVE1)
		"f2":
			_say_bark(Lore.CH5_WAVE2)
		"k1":
			_say_bark(Lore.CH6_WAVE1)
		"k2":
			_say_bark(Lore.CH6_WAVE2)
		"k3":
			_say_bark(Lore.CH6_WAVE3)
		"s1":
			_say_bark(Lore.CH7_WAVE1)
		"s2":
			_say_bark(Lore.CH7_WAVE2)
		"s3":
			_say_bark(Lore.CH7_WAVE3)
		"s4":
			_say_bark(Lore.CH7_WAVE4)


## Враги лезут только туда, где никого нет: точка ближе 280 px к бойцу не годится.
func _take_spawn(used: Array) -> Vector2:
	var pos := _pick_spawn(used)
	used.append(pos)
	return pos


## Точка ближе 320 px к бойцу не годится. Если свободных не осталось —
## берём самую дальнюю из всех: случайная точка без проверки = спавн в отряде.
func _pick_spawn(used: Array) -> Vector2:
	var best := SPAWNS[0]
	var best_score := -1.0
	var farthest := SPAWNS[0]
	var farthest_score := -1.0
	for s in SPAWNS:
		var d := _min_player_dist(s)
		if d > farthest_score:
			farthest_score = d
			farthest = s
		if used.has(s):
			continue
		if d > best_score:
			best_score = d
			best = s
		if d >= MIN_SPAWN_DIST:
			return s
	if best_score >= 0.0 and best_score >= farthest_score:
		return best
	return farthest


func _min_player_dist(p: Vector2) -> float:
	var m := 1.0e9
	for pl in players:
		if is_instance_valid(pl):
			m = minf(m, p.distance_to(pl.global_position))
	return m


func _spawn_enemy(kind: String, pos: Vector2) -> void:
	var e = EnemyScript.new()
	e.squad = self
	e.kind = kind
	e.net_id = enemy_id
	enemy_id += 1
	enemy_node.add_child(e)
	e.global_position = pos
	if int(lobby_set.get("diff", 0)) > 0:
		# «жёстко»: каждый враг держит на одно сердце больше
		e.hp += 1
		e.max_hp = e.hp
	enemies.append(e)


func _tick_radio(delta: float) -> void:
	if radio_line.is_empty():
		if radio_queue.is_empty():
			return
		radio_line = radio_queue.pop_front()
		var who: int = clampi(int(radio_line[0]), 0, Lore.NAMES.size() - 1)
		var txt := String(radio_line[1])
		radio_time = clampf(1.2 + float(txt.length()) * 0.044, 2.0, 6.2)
		hud.set_subtitle(Lore.NAMES[who], Lore.COLORS[who], txt)
		_broadcast("radio", {"n": Lore.NAMES[who], "c": Lore.COLORS[who], "t": txt})
		play_sfx("radio")
		return
	radio_time -= delta
	if radio_time <= 0.0:
		radio_line = []
		hud.set_subtitle("", Color.WHITE, "")
		_broadcast("radio", {"n": "", "c": Color.WHITE, "t": ""})


func _radio_idle() -> bool:
	return radio_line.is_empty() and radio_queue.is_empty()


func _say(lines: Array) -> void:
	if net_mode == "client":
		return
	for line in lines:
		radio_queue.append(line)


## Важное перебивает очередь, чтобы не копились болтовня и паника.
func _say_priority(lines: Array) -> void:
	if net_mode == "client":
		return
	radio_queue.clear()
	radio_line = []
	radio_time = 0.0
	for line in lines:
		radio_queue.append(line)


func _say_bark(lines: Array) -> void:
	if radio_queue.size() > 2:
		return
	_say(lines)


func _tick_shake(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 26.0)
	if is_instance_valid(world):
		world.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake
	if is_instance_valid(boss):
		hud.set_boss_hp(boss.hp)


## На последних сердцах слышно, как отряд дышит: это часть атмосферы.
var breath_cd := 0.0


func _tick_ambient(delta: float) -> void:
	if hp <= 2 and (state == M_BATTLE or state == M_SURVIVAL or state == M_PROLOGUE):
		breath_cd -= delta
		if breath_cd <= 0.0:
			breath_cd = 1.35
			play_sfx("breath")
	lightning -= delta
	if lightning <= 0.0:
		lightning = randf_range(9.0, 17.0)
		if is_instance_valid(arena):
			arena.flash = maxf(arena.flash, 0.5)
		play_sfx("artillery")
	# редкий гром: сначала вспышка, через секунду раскат — так believable
	thunder_cd -= delta
	if thunder_cd <= 0.0:
		thunder_cd = randf_range(17.0, 38.0)
		if state == M_BATTLE or state == M_SURVIVAL or state == M_PROLOGUE:
			if is_instance_valid(arena):
				arena.flash = maxf(arena.flash, 0.75)
			play_sfx("thunder")
	if hp <= 2 and state == M_BATTLE:
		if not sfx.has("heart") or not sfx["heart"].playing:
			play_sfx("heart")


# ---------------------------------------------------------- игровые ходы ---

## Верёвка: за мягким пределом тянет, за жёстким — не пускает.
func _update_rope() -> void:
	if state == M_LOBBY:
		for p in players:
			if is_instance_valid(p):
				p.rope_pull = Vector2.ZERO
		return
	for p in players:
		if is_instance_valid(p):
			p.rope_pull = Vector2.ZERO
	if rope_broken_t > 0.0:
		return
	for i in range(players.size() - 1):
		var a = players[i]
		var b = players[i + 1]
		if not is_instance_valid(a) or not is_instance_valid(b):
			continue
		var delta_pos: Vector2 = b.global_position - a.global_position
		var d: float = delta_pos.length()
		var soft := rope_soft()
		var hard := rope_hard()
		if d > soft:
			var dir: Vector2 = delta_pos / d
			var stretch: float = clampf((d - soft) / maxf(1.0, hard - soft), 0.0, 1.5)
			var pull: float = ROPE_PULL * stretch * stretch
			a.rope_pull += dir * pull
			b.rope_pull -= dir * pull


func rope_constrain(i: int, vel: Vector2) -> Vector2:
	if state == M_LOBBY:
		return vel
	if rope_broken_t > 0.0:
		return vel
	if i < 0 or i >= players.size():
		return vel
	var p = player_at(i)
	if p == null:
		return vel
	# соседи — по фактическому массиву: после ножа и потерь в главе 4
	# индекс бойца и его позиция в players уже не совпадают
	var pi: int = players.find(p)
	if pi < 0:
		return vel
	for j in [pi - 1, pi + 1]:
		if j < 0 or j >= players.size():
			continue
		var q = players[j]
		if not is_instance_valid(q):
			continue
		var d: float = p.global_position.distance_to(q.global_position)
		if d > rope_hard():
			var away: Vector2 = (p.global_position - q.global_position).normalized()
			var outward: float = vel.dot(away)
			if outward > 0.0:
				vel -= away * outward
	return vel


func nearest_player(pos: Vector2):
	var best = null
	var bd := 1.0e20
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		var d: float = p.global_position.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = p
	return best


func nav_dir_for(player, pos: Vector2) -> Vector2:
	if nav == null or not is_instance_valid(player):
		return Vector2.ZERO
	var f: PackedInt32Array = nav_fields.get(player.index, PackedInt32Array())
	if f.is_empty():
		return Vector2.ZERO
	return nav.step_dir(f, pos)


func nav_los(a: Vector2, b: Vector2) -> bool:
	if nav == null:
		return true
	return nav.has_los(a, b)


func spawn_bullet(index: int, pos: Vector2, dir: Vector2) -> void:
	_spawn_bullet_node(index, pos, dir, false, false)
	_flash_shot(pos)
	_broadcast("fire", {"i": index, "x": pos.x, "y": pos.y, "dx": dir.x, "dy": dir.y})


func spawn_enemy_bullet(pos: Vector2, dir: Vector2, ignore_walls := false, curve := 0.0,
		life := 0.0, speed := 0.0) -> void:
	_spawn_bullet_node(-1, pos, dir, false, true, ignore_walls, curve, life, speed)
	enemy_shots += 1
	_flash_shot(pos)
	_broadcast("efire", {"x": pos.x, "y": pos.y, "dx": dir.x, "dy": dir.y,
		"c": curve, "l": life, "sp": speed})


func _spawn_bullet_node(index: int, pos: Vector2, dir: Vector2, ghost: bool,
		from_enemy := false, ignore_walls := false, curve := 0.0, life := 0.0,
		speed := 0.0) -> void:
	var b = BulletScript.new()
	b.setup(self, index, dir, from_enemy, ignore_walls, life, speed)
	b.ghost = ghost
	b.curve = curve
	bullet_node.add_child(b)
	b.global_position = pos
	play_sfx("shot")
	if not ghost and not from_enemy:
		stats["shots"] += 1


func _fx_blood(pos: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(arena):
		return
	arena.add_blood(pos, dir)
	_broadcast("fx", {"k": "blood", "x": pos.x, "y": pos.y, "dx": dir.x, "dy": dir.y})


func _fx_impact(pos: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(arena):
		return
	arena.add_impact(pos, dir)
	_broadcast("fx", {"k": "impact", "x": pos.x, "y": pos.y, "dx": dir.x, "dy": dir.y})


func _fx_corpse(pos: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(arena):
		return
	arena.add_corpse(pos, dir)
	_broadcast("fx", {"k": "corpse", "x": pos.x, "y": pos.y, "dx": dir.x, "dy": dir.y})


func on_bullet_wall(pos: Vector2, dir: Vector2) -> void:
	_fx_impact(pos, dir)
	play_sfx("enemy_hit")


# ------------------------------------------------- навесные удары (мины) ---

## Кольцо-эхо «Солнца»: тонкая полоса, которая расширяется и сжимается.
## Сначала красная подсказка (warn), потом настоящее кольцо бьёт при пересечении.
func add_ring(center: Vector2, r_min: float, r_max: float, speed: float,
		start_r: float, ring_dir: float, warn := 0.9, life := 6.0) -> void:
	rings.append({
		"c": center, "r": start_r, "v": speed, "dir": ring_dir,
		"rmin": r_min, "rmax": r_max, "t": 0.0, "warn": warn, "life": life,
	})
	if net_mode == "host":
		_broadcast("ring", {"x": center.x, "y": center.y, "a": r_min, "b": r_max,
			"s": speed, "r": start_r, "d": ring_dir, "w": warn, "l": life})


func _tick_rings(delta: float) -> void:
	if rings.is_empty():
		return
	var rest: Array = []
	for ring in rings:
		ring["t"] = float(ring["t"]) + delta
		ring["life"] = float(ring["life"]) - delta
		if float(ring["life"]) <= 0.0:
			continue
		if float(ring["t"]) < float(ring["warn"]):
			rest.append(ring)   # пока только подсказка
			continue
		var r: float = float(ring["r"]) + float(ring["v"]) * float(ring["dir"]) * delta
		# «дыхание»: дошло до границы — пошло обратно
		if r >= float(ring["rmax"]):
			ring["dir"] = -1.0
			r = float(ring["rmax"])
		elif r <= float(ring["rmin"]):
			ring["dir"] = 1.0
			r = float(ring["rmin"])
		ring["r"] = r
		if net_mode != "client":
			_ring_damage(ring)
		rest.append(ring)
	rings = rest


func _ring_damage(ring: Dictionary) -> void:
	var c: Vector2 = ring["c"]
	var r: float = float(ring["r"])
	var band := 13.0
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		if p.invuln > 0.0:
			continue
		var d: float = p.global_position.distance_to(c)
		if absf(d - r) > band:
			continue
		p.invuln = 0.55
		p.hurt_flash = 1.0
		var away: Vector2 = (p.global_position - c).normalized()
		p.knock = away * 250.0
		play_sfx("friendly")
		_fx_impact(p.global_position, away)
		damage(1, "ring", p.index)


## «Затмение»: главарь объявляет финальную фазу — темнеет, звучат кольца.
func begin_eclipse() -> void:
	eclipse_on = true
	hud.set_eclipse(true)
	if net_mode == "host":
		_broadcast("eclipse", {"on": true})
	arena.flash = maxf(arena.flash, 0.6)
	play_sfx("radio")
	_say_priority(Lore.ECLIPSE_LINES)


func end_eclipse() -> void:
	eclipse_on = false
	hud.set_eclipse(false)
	if net_mode == "host" and not eclipse_broadcast_off:
		eclipse_broadcast_off = true
		_broadcast("eclipse", {"on": false})
		eclipse_broadcast_off = false


## Залп колец «по всей карте»: несколько колец в разных точках, с разбегом по времени.
func spawn_ring_sweep(count: int, warn_base := 0.75) -> void:
	for i in count:
		var at := Vector2(randf_range(150.0, 1130.0), randf_range(130.0, 590.0))
		var r_min := randf_range(55.0, 120.0)
		var r_max := randf_range(190.0, 330.0)
		var speed := randf_range(85.0, 145.0)
		var start_at := r_min if randf() < 0.5 else r_max
		var ring_dir := 1.0 if start_at <= r_min + 1.0 else -1.0
		add_ring(at, r_min, r_max, speed, start_at, ring_dir,
			warn_base + float(i) * 0.08, 7.5)


# ------------------------------------------------------------ лучи и тяга ---

## Луч: сначала тонкая линия-подсказка, потом настоящий луч проходит дугу.
func add_beam(from: Vector2, angle: float, sweep: float, width: float, life: float,
		warn := 0.9) -> void:
	beams.append({"f": from, "a": angle, "a0": angle, "sweep": sweep,
		"w": width, "t": 0.0, "life": life, "warn": warn})
	if net_mode == "host":
		_broadcast("beam", {"x": from.x, "y": from.y, "a": angle, "s": sweep,
			"w": width, "l": life, "n": warn})


func _tick_beams(delta: float) -> void:
	if beams.is_empty():
		return
	var rest: Array = []
	for beam in beams:
		beam["t"] = float(beam["t"]) + delta
		beam["life"] = float(beam["life"]) - delta
		if float(beam["life"]) <= 0.0:
			continue
		var warn: float = float(beam["warn"])
		if float(beam["t"]) >= warn:
			var k: float = clampf((float(beam["t"]) - warn) / maxf(0.01, float(beam["life"])), 0.0, 1.0)
			beam["a"] = float(beam["a0"]) + float(beam["sweep"]) * k
			if net_mode != "client":
				_beam_damage(beam)
		rest.append(beam)
	beams = rest


func _beam_damage(beam: Dictionary) -> void:
	var from: Vector2 = beam["f"]
	var dir: Vector2 = Vector2.from_angle(float(beam["a"]))
	var half: float = float(beam["w"]) * 0.5
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		if p.invuln > 0.0:
			continue
		var to: Vector2 = p.global_position - from
		var along: float = to.dot(dir)
		if along < 0.0 or along > 1500.0:
			continue
		var perp: float = absf(to.cross(dir))
		if perp > half:
			continue
		p.invuln = 0.5
		p.hurt_flash = 1.0
		p.knock = dir.orthogonal() * 220.0
		play_sfx("friendly")
		_fx_impact(p.global_position, dir)
		damage(1, "beam", p.index)


## Тяга: тянет всех к одной точке, потом разрыв (урон по площади).
func add_pull(center: Vector2, strength: float, duration: float, blast_radius: float) -> void:
	pull = {"c": center, "s": strength, "left": duration, "r": blast_radius}
	if net_mode == "host":
		_broadcast("pull", {"x": center.x, "y": center.y, "s": strength,
			"d": duration, "r": blast_radius})


func _tick_pull(delta: float) -> void:
	if pull.is_empty():
		return
	pull["left"] = float(pull["left"]) - delta
	var c: Vector2 = pull["c"]
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		var to: Vector2 = c - p.global_position
		if to.length() > 1.0:
			p.knock += to.normalized() * float(pull["s"]) * delta
	if float(pull["left"]) > 0.0:
		return
	var blast: float = float(pull["r"])
	pull = {}
	if net_mode == "client":
		play_sfx("artillery")
		arena.flash = maxf(arena.flash, 0.5)
		return
	_explode_strike({"pos": c, "r": blast})
## Снаряд летит по навесу и падает в точку: стены его не останавливают.
## Заявка видна маркером на земле, поэтому уйти всегда можно — но стоять нельзя.
func add_strike(pos: Vector2, delay: float, radius: float) -> void:
	strikes.append({"pos": pos, "r": radius, "left": delay, "total": maxf(0.05, delay)})
	if net_mode == "host":
		_broadcast("strike", {"x": pos.x, "y": pos.y, "d": delay, "r": radius})


func _tick_strikes(delta: float) -> void:
	if strikes.is_empty():
		return
	var rest: Array = []
	for s in strikes:
		s["left"] = float(s["left"]) - delta
		if float(s["left"]) > 0.0:
			rest.append(s)
			continue
		_explode_strike(s)
	strikes = rest


func _explode_strike(s: Dictionary) -> void:
	var pos: Vector2 = s["pos"]
	var rr: float = float(s["r"])
	arena.flash = maxf(arena.flash, 0.4)
	shake = maxf(shake, 10.0)
	play_sfx("artillery")
	_fx_impact(pos, Vector2.ZERO)
	arena.add_impact(pos, Vector2.ZERO)
	if net_mode == "client":
		return  # урон считает хост
	for p in players:
		if not is_instance_valid(p) or p.downed or not _fighter_active(p):
			continue
		if p.global_position.distance_to(pos) > rr or p.invuln > 0.0:
			continue
		p.invuln = 0.7
		p.hurt_flash = 1.0
		p.knock = (p.global_position - pos).normalized() * 300.0
		damage(1, "strike", p.index)


func on_bullet_enemy(enemy, pos: Vector2, dir: Vector2) -> void:
	if is_instance_valid(enemy):
		enemy.take_hit(bullet_damage(), dir)


func on_bullet_friend(body, pos: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(body):
		return
	# хост может выключить дружеский огонь в казарме
	if not bool(lobby_set.get("ff", true)):
		_fx_impact(pos, dir)
		return
	if body.ff_guard > 0.0 or body.downed:
		_fx_impact(pos, dir)
		return
	body.ff_guard = 1.4
	body.hurt_flash = 1.0
	stats["friendly"] += 1
	_fx_blood(pos, dir)
	play_sfx("friendly")
	damage(1, "friendly", body.index if is_instance_valid(body) else -1)
	if not flags["ff"]:
		flags["ff"] = true
		_say_priority(Lore.FF_LINES)


func on_player_hit(_enemy, player) -> void:
	if not is_instance_valid(player):
		return
	if player.downed or player.invuln > 0.0:
		return
	player.invuln = 1.0
	player.hurt_flash = 1.0
	var kind := ""
	if is_instance_valid(_enemy):
		kind = String(_enemy.kind)
	if kind == "brute" or kind == "boss":
		# тяжёлые отбрасывают
		player.knock = (player.global_position - _enemy.global_position).normalized() * 460.0
		shake = maxf(shake, 7.0)
	_fx_impact(player.global_position, Vector2.ZERO)
	damage(1, "enemy", player.index)


func on_enemy_bullet(player, pos: Vector2) -> void:
	if not is_instance_valid(player) or player.invuln > 0.0:
		return
	# лежачий — не цель: пуля даёт искру и летит дальше, без урона и вспышки
	if player.downed:
		_fx_impact(pos, Vector2.ZERO)
		return
	player.invuln = 0.6
	player.hurt_flash = 1.0
	_fx_impact(pos, Vector2.ZERO)
	play_sfx("friendly")
	damage(1, "bullet", player.index)


func on_enemy_killed(e) -> void:
	stats["kills"] += 1
	enemies.erase(e)
	_fx_corpse(e.global_position, e.look_direction())
	play_sfx("enemy_die")
	if String(e.kind).begins_with("boss"):
		_on_boss_killed(e)
		e.queue_free()
		return
	# «языка» убили: глава не встаёт намертво, следующий выйдет из темноты
	if e == captive_enemy:
		captive_enemy = null
		if chapter == 3:
			officer_respawn = OFFICER_RESPAWN
			var was_escort: bool = escort_on
			current_objective = "ЯЗЫК УБИТ · ЖДЁМ СЛЕДУЮЩЕГО" if not was_escort else "ЯЗЫК УБИТ · ЕГО ПРИДЁТСЯ ЗАМЕНИТЬ"
			hud.set_objective(current_objective)
			hud.set_timer_visible(not was_escort)
		_say_priority(Lore.CH3_KILLED)
	var chance := 0.16
	match String(e.kind):
		"shooter":
			chance = 0.26
		"brute":
			chance = 1.0
		"runner":
			chance = 0.14
		"climber":
			chance = 0.2
		"diver":
			chance = 0.12
	if randf() < chance:
		_spawn_loot(_roll_loot(), e.global_position)
	if not flags["kill"]:
		flags["kill"] = true
		_say_bark(Lore.FIRST_KILL)
	e.queue_free()


func _roll_upgrade_id() -> String:
	var ids: Array = ["fire", "damage", "speed", "rope", "hp", "stub"]
	if max_hp >= MAX_HP + 8:
		ids.erase("hp")
	return String(ids.pick_random())


func _on_boss_killed(e) -> void:
	if boss == e:
		boss = null
	boss_spawned = false
	if eclipse_on:
		end_eclipse()
	hud.clear_boss()
	arena.flash = 1.0
	shake = 14.0
	play_sfx("artillery")
	_music_stop(2.2)
	# с главаря гарантированно падает предмет-улучшение
	_spawn_loot("upgrade", e.global_position + Vector2(0.0, 30.0), _roll_upgrade_id())
	_spawn_loot("medkit", e.global_position + Vector2(-46.0, 12.0))
	_say_priority([[0, "Всё. Он лёг."], [1, "С него сняли приказ. И ещё что-то."]])
	print("BOSS: убит, глава ", chapter, " режим ", mode)
	if mode != "survival":
		if chapter == 1:
			# глава 1 — это ещё не победа: впереди второй день
			_start_chapter_two()
		elif chapter == 2:
			# «Солнце» погасло — и наступила ночь, за языком
			_start_chapter_three()
		else:
			_win()


func _roll_loot() -> String:
	var r := randf()
	if r < 0.40:
		return "medkit"
	if r < 0.70:
		return "ammo"
	if r < 0.82:
		return "grenade"
	return "letter"


func _spawn_loot(kind: String, pos: Vector2, up_id := "") -> void:
	loot_seq += 1
	var l = LootScript.new()
	l.squad = self
	l.kind = kind
	l.up_id = up_id
	l.net_id = loot_seq
	loot_node.add_child(l)
	l.global_position = pos
	loot_proxies[loot_seq] = l
	_broadcast("loot", {"id": loot_seq, "k": kind, "x": pos.x, "y": pos.y, "u": up_id})


func _spawn_loot_ghost(id: int, kind: String, pos: Vector2, up_id := "") -> void:
	var l = LootScript.new()
	l.squad = self
	l.kind = kind
	l.up_id = up_id
	l.net_id = id
	l.ghost = true
	loot_node.add_child(l)
	l.global_position = pos
	loot_proxies[id] = l


func take_loot(loot) -> void:
	if not is_instance_valid(loot) or loot.taken:
		return
	loot.taken = true
	pickup(String(loot.kind), loot.global_position, String(loot.up_id))
	_broadcast("loot_taken", {"id": loot.net_id})
	loot_proxies.erase(loot.net_id)
	loot.queue_free()


func pickup(kind: String, pos: Vector2, up_id := "") -> void:
	match kind:
		"medkit":
			play_sfx("heart")
			if hp < max_hp:
				hp = mini(max_hp, hp + 1)
				hud.set_hp(hp, max_hp)
				_say_bark([[2, "Бинт. Один на всех, как всегда."]])
		"upgrade":
			var id := up_id
			if id == "":
				id = _roll_upgrade_id()
			apply_upgrade(id)
			play_sfx("heart")
			_say_bark([[2, "Трофей. %s." % String(Lore.UPGRADE_NAMES.get(id, "новое снаряжение")).capitalize()]])
		"ammo":
			ammo_timer = 15.0
			play_sfx("radio")
			_update_buff_hud()
			_say_bark([[3, "Патроны! Настоящие!"], [0, "Не кричи. Дели на всех."]])
		"grenade":
			play_sfx("artillery")
			_say_bark([[1, "Граната. Я её не держал, она сама."]])
			_detonate(pos)
		"letter":
			letters += 1
			play_sfx("radio")
			_say_priority([[1, "Письмо. Чужое, но целое. Заберём — отдадим."]])


## Граната летит сама в ближайшего врага: отдельной кнопки в игре нет.
func _detonate(pos: Vector2) -> void:
	var best_pos := Vector2.ZERO
	var best_d := 1.0e9
	for e in enemies:
		if not is_instance_valid(e):
			continue
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best_pos = e.global_position
	if best_d > 420.0:
		return
	arena.flash = 1.0
	shake = maxf(shake, 12.0)
	play_sfx("squad_hit")
	for e in enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(best_pos) < 95.0:
			e.take_hit(2, (e.global_position - best_pos).normalized() * 20.0)


func _update_buff_hud() -> void:
	if ammo_timer > 0.0:
		hud.set_buff("ПАТРОНЫ · %d с" % int(ceil(ammo_timer)))
	else:
		hud.set_buff("")


func _tick_buffs(delta: float) -> void:
	if net_mode == "client":
		return
	if ammo_timer > 0.0:
		ammo_timer = maxf(0.0, ammo_timer - delta)
		_update_buff_hud()


func damage(amount: int, _source: String = "", victim := -1) -> void:
	if net_mode == "client":
		return
	if state != M_PROLOGUE and state != M_BATTLE and state != M_SURVIVAL:
		return
	# отряд уже на нуле и держится на последнем вдохе: пока идёт отсчёт,
	# урон не считается — иначе поднять не успевали бы никогда
	if down_index >= 0:
		return
	# лежачего нельзя добить: удар по телу не снимает hp и не запускает
	# «второго не встанет» в главе 4 (там down_index не выставляется)
	if victim >= 0:
		var hit_body = player_at(int(victim))
		if hit_body != null and hit_body.downed:
			return
	if stub_ready and amount > 0:
		# «упрямство» съедает первый удар волны
		stub_ready = false
		shake = maxf(shake, 6.0)
		play_sfx("radio")
		_say_bark([[2, "Стоять. Этот — мой."]])
		return
	hp = maxi(0, hp - amount)
	shake = maxf(shake, 9.0)
	if is_instance_valid(arena):
		arena.flash = maxf(arena.flash, 0.45)
	play_sfx("squad_hit")
	play_sfx("heart")
	hud.set_hp(hp, max_hp)
	if hp <= 4 and not flags["low"]:
		flags["low"] = true
		_say_priority(Lore.LOW_HP)
	if hp <= 2 and not flags["crit"]:
		flags["crit"] = true
		_say_priority(Lore.CRIT_HP)
	if hp <= 0:
		_go_down(victim)


# ----------------------------------------------------------------- ввод ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and not event.echo:
		var jb := event as InputEventJoypadButton
		var in_battle: bool = state == M_PROLOGUE or state == M_BATTLE or state == M_SURVIVAL
		if in_battle and not pause_overlay:
			# в бою A — огонь, B — нож: это кнопки бойца, а не меню.
			# Пауза с пада — только START
			if jb.button_index == JOY_BUTTON_START:
				_pause_game()
			return
		if jb.button_index == JOY_BUTTON_START or jb.button_index == JOY_BUTTON_A:
			_menu_confirm()
			return
		if jb.button_index == JOY_BUTTON_B:
			_menu_back()
			return
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
		_toggle_fullscreen()
		return
	if k.keycode == KEY_ESCAPE:
		match state:
			M_MENU:
				_quit_game()
			M_HUB:
				_to_menu()
			M_SETTINGS:
				_save_settings()
				_to_menu()
			M_PAUSE:
				_resume_game()
			M_PROLOGUE, M_BATTLE, M_SURVIVAL:
				if pause_overlay:
					_resume_game()
				else:
					_pause_game()
			M_CONNECT:
				leave_net()
				state = M_HUB
				hud.set_mode(M_HUB)
			M_LOBBY:
				leave_net()
				_to_menu()
			_:
				leave_net()
				_to_menu()
		return
	if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		match state:
			M_MENU:
				start_run()
			M_LOBBY:
				if net_mode == "client":
					_toggle_ready_local()
				elif _lobby_count() > 1:
					start_run()
			M_LETTER:
				if hud.letter_done:
					if net_mode == "client":
						srv_advance.rpc_id(1)
					else:
						_show_final()
				else:
					hud.skip_letter()
			M_BAR:
				_bar_done()
			M_FINAL, M_DEFEAT:
				if net_mode != "client":
					start_run(-1, mode)


## Старт/дальше с геймпада — то же, что Enter.
func _menu_confirm() -> void:
	match state:
		M_MENU, M_LOBBY:
			if state == M_MENU:
				start_run()
			elif net_mode == "client":
				_toggle_ready_local()
			elif _lobby_count() > 1:
				start_run()
		M_LETTER:
			if hud.letter_done:
				_show_final()
			else:
				hud.skip_letter()
		M_FINAL, M_DEFEAT:
			if net_mode != "client":
				start_run(-1, mode)
		M_BAR:
			_bar_done()
		M_PROLOGUE, M_BATTLE, M_SURVIVAL:
			if pause_overlay:
				_resume_game()
			else:
				_pause_game()


## Назад с геймпада — то же, что Esc.
func _menu_back() -> void:
	match state:
		M_HUB:
			_to_menu()
		M_SETTINGS:
			_save_settings()
			_to_menu()
		M_PAUSE:
			_resume_game()
		M_PROLOGUE, M_BATTLE, M_SURVIVAL:
			if pause_overlay:
				_resume_game()
			else:
				_pause_game()
		M_CONNECT:
			leave_net()
			state = M_HUB
			hud.set_mode(M_HUB)
		M_LOBBY:
			leave_net()
			_to_menu()
		_:
			leave_net()
			_to_menu()


func _toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	_save_settings()
	_apply_settings()


# ---------------------------------------------------------------- отладка ---

func _host_test_sequence() -> void:
	host_game()
	if net_mode != "host":
		print("HOST: не поднялся (порт занят)")
		_quit_game()
		return
	# казарма: гость ходит до старта боя
	var lobby_before: Vector2 = players[1].global_position if players.size() > 1 else Vector2.ZERO
	if players.size() > 1:
		players[1].net_move = Vector2.RIGHT
	await get_tree().create_timer(1.2).timeout
	if players.size() > 1:
		players[1].net_move = Vector2.ZERO
	var lobby_after: Vector2 = players[1].global_position if players.size() > 1 else Vector2.ZERO
	print("HOST ЛОББИ: state=", state, " бойцов ", players.size(),
		" сдвиг бойца гостя=", int(lobby_before.distance_to(lobby_after)),
		" настройки ", lobby_set)
	await get_tree().create_timer(3.8).timeout
	print("HOST: клиентов ", slot_peer.size(), " стартую на ", _squad_size())
	start_run()
	await get_tree().create_timer(0.5).timeout
	_begin_battle()
	_spawn_wave(WAVES[0], 0)
	var p1 = players[1] if players.size() > 1 else null
	var before: Vector2 = p1.global_position if p1 != null else Vector2.ZERO
	await get_tree().create_timer(3.0).timeout
	var after: Vector2 = p1.global_position if p1 != null else Vector2.ZERO
	print("HOST: hp=", hp, " enemies=", enemies.size(),
		" сдвиг бойца клиента=", int(before.distance_to(after)))
	for p in players:
		spawn_bullet(p.index, p.global_position + Vector2.UP * 30.0, Vector2.UP)
	damage(1, "test")
	await get_tree().create_timer(6.0).timeout
	print("HOST: финал hp=", hp, " enemies=", enemies.size(), " state=", state,
		" мин=", mines.size(), " приказ=", snappedf(order_t, 0.1))
	print("HOST DONE")
	_quit_game()


func _join_test_sequence() -> void:
	join_game(join_test)
	var lobby_guard := 0
	while state != M_LOBBY and lobby_guard < 40:
		lobby_guard += 1
		await get_tree().create_timer(0.25).timeout
	var lobby_pos0: Vector2 = Vector2.ZERO
	if my_slot >= 0 and my_slot < players.size():
		lobby_pos0 = players[my_slot].global_position
	# в казарме двигаемся до старта: хост должен прислать нашу позицию обратно
	for i in 24:
		srv_input.rpc_id(1, Vector2.RIGHT, false)
		await get_tree().create_timer(0.05).timeout
	await get_tree().create_timer(0.3).timeout
	var lobby_moved := 0.0
	if my_slot >= 0 and my_slot < players.size():
		lobby_moved = lobby_pos0.distance_to(players[my_slot].global_position)
	print("CLIENT ЛОББИ: state=", state, " слот ", my_slot, " бойцов ", players.size(),
		" сдвиг=", int(lobby_moved), " настройки ", lobby_set)
	var guard := 0
	while not net_started and guard < 40:
		guard += 1
		await get_tree().create_timer(0.25).timeout
	print("CLIENT: started=", net_started, " squad=", net_squad, " slot=", my_slot,
		" players=", players.size(), " state=", state)
	await get_tree().create_timer(0.6).timeout
	# жмём «вправо» полторы секунды — проверяем, что ввод доезжает до хоста
	for i in 30:
		srv_input.rpc_id(1, Vector2.RIGHT, false)
		await get_tree().create_timer(0.05).timeout
	await get_tree().create_timer(0.4).timeout
	# сапёр с клиента ставит мину: проверяем полный круг
	# клиент → хост → снапшот → клиент
	if my_slot >= 0 and my_slot < players.size() and int(players[my_slot].role_id) == ROLE_SAPPER:
		srv_role.rpc_id(1, "mine")
		await get_tree().create_timer(0.7).timeout
	print("CLIENT: hp=", hp, " enemies=", enemy_proxies.size(), " state=", state,
		" мин=", mines.size(), " obj=", current_objective)
	if shot_client:
		await _save_shot("08_client.png")
	await get_tree().create_timer(1.5).timeout
	print("CLIENT: hp_after=", hp, " state=", state, " enemies=", enemy_proxies.size(),
		" моя позиция=", int(players[1].global_position.x) if players.size() > 1 else -1)
	print("CLIENT DONE")
	_quit_game()


## Автопрогон всей кампании: пролог → семь глав → письмо → финал.
## Это замена «пройти два часа вчетвером»: плеер-человек не нужен, но и
## геймплей здесь не проверяется — только связность глав и переходы.
func _campaign_test() -> void:
	print("CAMPAIGN: старт, бойцов 4")
	start_run(4, "story")
	await _frames(4)
	var ok := true
	# пролог: доходим до метки
	for p in players:
		p.global_position = MARKER_POS
	await get_tree().create_timer(3.6).timeout
	print("CAMPAIGN: пролог → ", state, " глава ", chapter)
	ok = ok and state == M_BATTLE and chapter == 1

	# глава 1: главарь
	boss_spawned = false
	_spawn_boss(10, "ТЕСТ-1")
	await _frames(3)
	boss.hp = 1
	on_enemy_killed(boss)
	await _frames(4)
	print("CAMPAIGN: глава 1 → глава ", chapter)
	ok = ok and chapter == 2

	# глава 2: «Солнце»
	boss_spawned = false
	_spawn_boss(10, "ТЕСТ-2", "boss_ray")
	await _frames(3)
	boss.hp = 1
	on_enemy_killed(boss)
	await _frames(4)
	print("CAMPAIGN: глава 2 → глава ", chapter, " ночь=", night)
	ok = ok and chapter == 3 and night

	# глава 3: «язык» доставлен
	_spawn_officer()
	await _frames(3)
	var off = captive_enemy
	if off != null and is_instance_valid(off):
		off.take_hit(2, Vector2.RIGHT)
	await _frames(3)
	if off != null and is_instance_valid(off):
		off.global_position = MARKER_POS
	await _frames(8)
	print("CAMPAIGN: глава 3 → глава ", chapter)
	ok = ok and chapter == 4

	# глава 4: отход всем живым
	_begin_retreat()
	for p in players:
		p.global_position = MARKER_POS
	await _frames(10)
	print("CAMPAIGN: глава 4 → глава ", chapter)
	ok = ok and chapter == 5

	# глава 5: поле перешли
	_begin_field()
	await _frames(4)
	for p in players:
		p.global_position = MARKER_POS
	await _frames(10)
	print("CAMPAIGN: глава 5 → глава ", chapter)
	ok = ok and chapter == 6

	# глава 6: вал выбит → бар
	battle_elapsed = SURGE_AT
	await _frames(4)
	enemies.clear()
	await _frames(6)
	print("CAMPAIGN: глава 6 → ", state, " (бар)")
	ok = ok and state == M_BAR
	_bar_done()
	await _frames(4)
	print("CAMPAIGN: бар → глава ", chapter)
	ok = ok and chapter == 7

	# глава 7: достояли до смены (отходим от метки, иначе это будет «уйти тихо»)
	for p in players:
		p.global_position = Vector2(640.0, 620.0)
	enemies.clear()
	await _frames(3)
	battle_elapsed = HOLD_TIME - 0.05
	await get_tree().create_timer(0.4).timeout
	ok = ok and ending == "stand"
	# ждём письмо (оно открывается после короткой паузы и болтовни в рации)
	var guard := 0
	while state != M_LETTER and state != M_FINAL and guard < 60:
		guard += 1
		await get_tree().create_timer(0.25).timeout
	print("CAMPAIGN: письмо state=", state, " исход=", ending)
	ok = ok and (state == M_LETTER or state == M_FINAL)
	if state == M_LETTER:
		hud.skip_letter()
		_show_final()
	await _frames(4)
	ok = ok and state == M_FINAL
	var fin: String = _final_sub()
	var text_ok: bool = "СМЕНА ПРИШЛА" in fin
	print("CAMPAIGN: текст финала = ", text_ok, " · ", fin.replace("\n", " / "))
	print("CAMPAIGN ", "OK" if (ok and text_ok) else "FAIL")
	_quit_game()


func _selftest() -> void:
	start_run()
	_begin_battle()
	await get_tree().create_timer(0.4).timeout
	print("TEST: start hp=", hp, " state=", state)

	var e = EnemyScript.new()
	e.squad = self
	e.kind = "walker"
	enemy_node.add_child(e)
	e.global_position = Vector2(900.0, 420.0)
	e.spawn_t = 0.0
	enemies.append(e)
	await _frames(3)
	spawn_bullet(0, Vector2(900.0, 480.0), Vector2.UP)
	await _frames(4)
	spawn_bullet(0, Vector2(900.0, 480.0), Vector2.UP)
	await _frames(40)
	print("TEST: kill kills=", stats["kills"], " enemies=", enemies.size(), " expect kills 1")

	var hp_before: int = hp
	spawn_bullet(0, players[1].global_position + Vector2(0.0, 60.0), Vector2.UP)
	await _frames(30)
	print("TEST: ff friendly=", stats["friendly"], " hp=", hp, " expect 1 / ", hp_before - 1)

	var e2 = EnemyScript.new()
	e2.squad = self
	e2.kind = "walker"
	enemy_node.add_child(e2)
	e2.global_position = players[2].global_position
	e2.spawn_t = 0.0
	enemies.append(e2)
	await get_tree().create_timer(0.7).timeout
	players[2].invuln = 0.0
	var hp2: int = hp
	await get_tree().create_timer(0.25).timeout
	print("TEST: contact hp drop=", hp2 - hp, " expect 1")
	await get_tree().create_timer(1.1).timeout
	print("TEST: contact again drop=", hp2 - hp, " expect 2")
	e2.queue_free()
	enemies.erase(e2)

	players[0].global_position = Vector2(280.0, 240.0)
	players[1].global_position = Vector2(980.0, 240.0)
	players[2].global_position = Vector2(980.0, 620.0)
	players[3].global_position = Vector2(260.0, 620.0)
	await get_tree().physics_frame
	var d0: float = players[0].global_position.distance_to(players[1].global_position)
	await get_tree().create_timer(1.6).timeout
	var d1: float = players[0].global_position.distance_to(players[1].global_position)
	print("TEST: rope d0=", int(d0), " d1=", int(d1), " expect d1 < 300")

	start_run()
	var before: String = state
	for p in players:
		p.global_position = MARKER_POS
	await get_tree().create_timer(0.3).timeout
	var reached: bool = prologue_reached
	await get_tree().create_timer(3.4).timeout
	print("TEST: marker state_before=", before, " reached=", reached, " state_after=", state, " expect prologue/true/battle")

	# на нуле с медиком отряд не проигрывает сразу: один падает, идёт отсчёт
	damage(10, "test")
	await get_tree().create_timer(0.2).timeout
	var down_ok: bool = down_index >= 0 and state == M_BATTLE
	down_t = 0.05
	await get_tree().create_timer(0.3).timeout
	print("TEST: wipe падение=", down_ok, " state=", state, " hp=", hp,
		" expect true/defeat/0")

	# точки спавна не должны появляться в отряде
	start_run()
	_begin_battle()
	for i in players.size():
		players[i].global_position = MARKER_POS + Vector2(-40.0 + float(i) * 27.0, 30.0)
	await _frames(2)
	_spawn_wave(WAVES[0], 0)
	await _frames(2)
	var mind := 1.0e9
	for en in enemies:
		if is_instance_valid(en):
			mind = minf(mind, _min_player_dist(en.global_position))
	print("TEST: spawn min dist=", int(mind), " expect >= 320")

	# все точки заняты (волна из десяти) — спавн всё равно не в отряде
	var forced := _pick_spawn(SPAWNS.duplicate())
	print("TEST: spawn exhausted dist=", int(_min_player_dist(forced)), " expect >= 200")

	# спавн не выпускает врага под бойцом, а ждёт
	start_run()
	_begin_battle()
	await _frames(2)
	var held = EnemyScript.new()
	held.squad = self
	held.kind = "walker"
	enemy_node.add_child(held)
	held.global_position = players[0].global_position
	enemies.append(held)
	await get_tree().create_timer(0.9).timeout
	var still_waiting: bool = held.spawn_t > 0.0 and held.holding
	held.global_position = Vector2(900.0, 420.0)
	await get_tree().create_timer(0.9).timeout
	print("TEST: spawn hold близко=", still_waiting, " отпустило=", held.spawn_t <= 0.0,
		" expect true/true")
	held.queue_free()
	enemies.erase(held)

	# навигация: враг за мешками обязан обойти их, а не тереться в стену
	start_run()
	hp = 40
	await _frames(3)
	var pv = players[0]
	pv.global_position = Vector2(640.0, 600.0)
	for p in players:
		if p != pv:
			p.global_position = Vector2(620.0 + float(p.index) * 22.0, 600.0)
	await _frames(3)
	var walker = EnemyScript.new()
	walker.squad = self
	walker.kind = "walker"
	enemy_node.add_child(walker)
	walker.global_position = Vector2(300.0, 150.0)
	walker.spawn_t = 0.0
	enemies.append(walker)
	var start_pos: Vector2 = walker.global_position
	await get_tree().create_timer(9.0).timeout
	var end_pos: Vector2 = walker.global_position if is_instance_valid(walker) else Vector2.ZERO
	var got_around: bool = end_pos.y > 260.0 or end_pos.x > 540.0
	print("TEST: nav from ", start_pos, " to ", end_pos, " вокруг=", got_around,
		" expect true")
	walker.queue_free()
	enemies.erase(walker)

	# новые враги и лут
	start_run()
	hp = 40
	await _frames(3)
	var brute_e = EnemyScript.new()
	brute_e.squad = self
	brute_e.kind = "brute"
	enemy_node.add_child(brute_e)
	brute_e.global_position = Vector2(980.0, 420.0)
	brute_e.spawn_t = 0.0
	enemies.append(brute_e)
	await _frames(2)
	print("TEST: brute hp=", brute_e.hp, " expect 6")
	brute_e.queue_free()
	enemies.erase(brute_e)

	var shooter_e = EnemyScript.new()
	shooter_e.squad = self
	shooter_e.kind = "shooter"
	enemy_node.add_child(shooter_e)
	shooter_e.global_position = Vector2(640.0, 290.0)
	shooter_e.spawn_t = 0.0
	enemies.append(shooter_e)
	await get_tree().create_timer(2.4).timeout
	print("TEST: shooter shots=", enemy_shots, " expect >= 1")
	shooter_e.queue_free()
	enemies.erase(shooter_e)

	hp = 8
	_spawn_loot("medkit", players[0].global_position)
	await _frames(6)
	print("TEST: loot medkit hp=", hp, " expect 9")

	_spawn_loot("ammo", players[0].global_position)
	await _frames(6)
	var ammo_ok: bool = ammo_timer > 10.0 and fire_cooldown() <= 0.25
	print("TEST: loot ammo взят=", ammo_ok, " expect true")

	var kills_before: int = stats["kills"]
	for i in 3:
		var mob = EnemyScript.new()
		mob.squad = self
		mob.kind = "walker"
		enemy_node.add_child(mob)
		mob.global_position = Vector2(860.0 + float(i) * 12.0, 200.0)
		mob.spawn_t = 0.0
		enemies.append(mob)
	await _frames(3)
	_detonate(Vector2(866.0, 210.0))
	await _frames(4)
	print("TEST: grenade kills=", stats["kills"] - kills_before, " expect 3")

	# главарь: спавн, полоса, смерть и предмет-улучшение
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	_spawn_boss(20, "ТЕСТ")
	await _frames(3)
	print("TEST: boss spawned=", boss_spawned, " hp=", boss.hp, " hud=", hud.boss_active,
		" expect true/20/true")
	var loot_before: int = loot_proxies.size()
	var up_before: int = 0
	for k in up:
		up_before += int(up[k])
	boss.hp = 1
	on_bullet_enemy(boss, boss.global_position, Vector2.RIGHT)
	await _frames(8)
	print("TEST: boss dead loot=", loot_proxies.size() - loot_before, " глава=", chapter,
		" state=", state, " expect 2/2/battle")
	for id in loot_proxies.keys():
		var l = loot_proxies[id]
		if is_instance_valid(l) and String(l.kind) == "upgrade":
			take_loot(l)
			break
	await _frames(3)
	var up_after: int = 0
	for k in up:
		up_after += int(up[k])
	print("TEST: boss loot upgrade=", up_after - up_before, " expect 1")

	# атаки главаря: залп с проходом и разрыв верёвки, если не встали в проход
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	_spawn_boss(60, "ТЕСТ")
	await _frames(3)
	for p in players:
		p.global_position = boss.global_position + Vector2(0.0, 190.0)
	await _frames(2)
	var shots_before: int = enemy_shots
	boss.safe_angle = PI * 0.5
	boss.safe_half = 0.45
	boss._fire_volley()
	await _frames(3)
	print("TEST: volley в проходе shots=", enemy_shots - shots_before,
		" верёвка цела=", rope_broken_t <= 0.0, " expect >0 / true")
	players[0].global_position = boss.global_position + Vector2(0.0, -190.0)
	await _frames(2)
	var hp_volley_before: int = hp
	boss._fire_volley()
	await _frames(3)
	print("TEST: volley мимо прохода разрыв=", rope_broken_t > 0.0,
		" урон=", hp_volley_before - hp, " expect true / >0")

	# второй босс — «солнце»: красное ядро, стреляет лучами-пулями во все стороны
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	boss_spawned = false
	_spawn_boss(40, "СОЛНЦЕ · ТЕСТ", "boss_ray")
	await _frames(3)
	print("TEST: ray boss kind=", boss.kind, " hp=", boss.hp, " expect boss_ray/40")
	var rays_before: int = enemy_shots
	boss._spawn_fan_burst()
	await _frames(4)
	print("TEST: ray volley shots=", enemy_shots - rays_before, " expect 12")

	# атаки боссов игнорируют стены, обычные пули врагов — нет
	start_run(-1, "story")
	_begin_battle()
	hp = 40
	await _frames(3)
	var behind = players[0]
	behind.global_position = Vector2(300.0, 268.0)
	for p in players:
		if p != behind:
			p.global_position = Vector2(300.0 + float(p.index) * 24.0, 268.0)
	await _frames(3)
	var wall_pos := Vector2(300.0, 150.0)
	var hp_wall: int = hp
	spawn_enemy_bullet(wall_pos, Vector2.DOWN, false)
	await get_tree().create_timer(0.5).timeout
	var normal_stopped: bool = hp == hp_wall
	spawn_enemy_bullet(wall_pos, Vector2.DOWN, true)
	await get_tree().create_timer(0.5).timeout
	print("TEST: пуля через мешок обычная не прошла=", normal_stopped,
		" босс попал=", hp_wall - hp, " expect true / >0")

	# топот босса: большой радиус и −2, а не −1
	start_run(-1, "story")
	_begin_battle()
	hp = 30
	await _frames(3)
	boss_spawned = false
	_spawn_boss(60, "ТЕСТ")
	await _frames(3)
	for p in players:
		p.global_position = boss.global_position + Vector2(200.0, 0.0)
	await _frames(2)
	var stomp_hp: int = hp
	boss_stomp(boss.global_position, 285.0)
	await _frames(3)
	print("TEST: stomp урон=", stomp_hp - hp, " expect 2")
	players[0].global_position = boss.global_position + Vector2(700.0, 0.0)
	for p in players:
		p.global_position = boss.global_position + Vector2(700.0, 0.0)
	await _frames(2)
	var far_hp: int = hp
	boss_stomp(boss.global_position, 285.0)
	await _frames(2)
	print("TEST: stomp далеко урон=", far_hp - hp, " expect 0")

	# сохранение и продолжение с контрольной точки
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 6
	apply_upgrade("fire")
	_save_checkpoint()
	var saved_ok := _has_save()
	start_run(-1, "story")
	await _frames(2)
	_continue_from_save()
	await _frames(3)
	print("TEST: save=", saved_ok, " load hp=", hp, " fire=", int(up["fire"]),
		" state=", state, " expect true/6/1/battle")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	hud.set_save_available(false)

	# выживание: главарь на пятой волне
	start_run(-1, "survival")
	survival_wave = 4
	_next_survival_wave()
	await _frames(3)
	print("TEST: survival wave5=", survival_wave, " boss=", boss_spawned,
		" expect 5/true")


	# выживание: волна → передышка → следующая волна
	start_run(-1, "survival")
	await get_tree().create_timer(1.7).timeout
	print("TEST: survival wave=", survival_wave, " enemies=", enemies.size(),
		" state=", state, " expect 1 / >0 / survival")
	for mob in enemies.duplicate():
		if is_instance_valid(mob):
			mob.queue_free()
	enemies.clear()
	await get_tree().create_timer(5.2).timeout
	print("TEST: survival next wave=", survival_wave, " enemies=", enemies.size(),
		" state=", state, " expect 2 / >0 / survival")

	# ИИ: враги расталкивают друг друга, а не сбиваются в одну точку
	start_run(-1, "story")
	_begin_battle()
	hp = 40
	await _frames(3)
	for i in 6:
		_spawn_enemy("walker", Vector2(340.0, 210.0) + Vector2(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0)))
	await get_tree().create_timer(4.0).timeout
	var min_pair := 9999.0
	var close_pairs := 0
	for i in enemies.size():
		for j in range(i + 1, enemies.size()):
			var ea = enemies[i]
			var eb = enemies[j]
			if is_instance_valid(ea) and is_instance_valid(eb):
				var dd: float = ea.global_position.distance_to(eb.global_position)
				min_pair = minf(min_pair, dd)
				if dd < 18.0:
					close_pairs += 1
	# шесть ходоков на одном пятачке всё равно толкаются: проверяем, что не
	# стоят друг в друге (радиус 14), а не идеальную дистанцию
	print("TEST: separation min pair=", roundi(min_pair), " близких пар=", close_pairs,
		" expect > 12 / <= 2")

	# ИИ: цели распределяются по отряду
	start_run(-1, "story")
	_begin_battle()
	hp = 40
	await _frames(3)
	for i in players.size():
		players[i].global_position = Vector2(300.0 + 220.0 * float(i), 560.0)
	for i in 8:
		_spawn_enemy("walker", Vector2(640.0, 150.0) + Vector2(randf_range(-80.0, 80.0), randf_range(-30.0, 30.0)))
	await get_tree().create_timer(2.0).timeout
	var used := {}
	for mob in enemies:
		if is_instance_valid(mob) and is_instance_valid(mob.target):
			used[mob.target.index] = true
	var max_crowd := 0
	for kk in threat:
		max_crowd = maxi(max_crowd, int(threat[kk]))
	print("TEST: target spread целей=", used.size(), " макс на одном=", max_crowd,
		" врагов=", enemies.size(), " expect >= 2 / <= 5")

	# ИИ: стрелок не бьёт сквозь мешки (линия видимости закрыта)
	start_run(-1, "story")
	_begin_battle()
	hp = 40
	await _frames(3)
	for p in players:
		p.global_position = Vector2(300.0 + float(p.index) * 22.0, 268.0)
	var blind = EnemyScript.new()
	blind.squad = self
	blind.kind = "shooter"
	enemy_node.add_child(blind)
	blind.global_position = Vector2(300.0, 120.0)
	blind.spawn_t = 0.0
	blind.fire_cd = 0.0
	enemies.append(blind)
	var los_blocked: bool = not nav_los(blind.global_position, players[0].global_position)
	enemy_shots = 0
	await get_tree().create_timer(0.7).timeout
	print("TEST: shooter без обзора выстрелов=", enemy_shots, " заслон=", los_blocked, " expect 0 / true")
	blind.queue_free()
	enemies.erase(blind)

	# ИИ: громила бьёт лапой по площади после замаха
	start_run(-1, "story")
	_begin_battle()
	hp = 40
	await _frames(3)
	var slammer = EnemyScript.new()
	slammer.squad = self
	slammer.kind = "brute"
	enemy_node.add_child(slammer)
	slammer.global_position = players[0].global_position + Vector2(72.0, 0.0)
	slammer.spawn_t = 0.0
	slammer.slam_cd = 0.0
	enemies.append(slammer)
	await get_tree().create_timer(1.9).timeout
	print("TEST: brute slam hp=", hp, " (было 40) expect < 40")
	slammer.queue_free()
	enemies.erase(slammer)

	# музыка и звук: темы боссов на месте, включаются на выходе босса
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	boss_spawned = false
	_spawn_boss(20, "ТЕСТ")
	await _frames(4)
	print("TEST: music tracks=", music.has("boss_1"), "/", music.has("boss_2"),
		" играет=", music_active, " дождь=", ResourceLoader.exists("res://assets/sfx/rain.ogg"),
		" expect true/true/boss_1/true")
	boss.hp = 0
	on_enemy_killed(boss)

	# прорыв: бегун на рывке обычная цель, нырок в прыжке — неуязвим
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 40
	var sprinter = EnemyScript.new()
	sprinter.squad = self
	sprinter.kind = "runner"
	enemy_node.add_child(sprinter)
	sprinter.global_position = players[0].global_position + Vector2(220.0, 0.0)
	sprinter.spawn_t = 0.0
	enemies.append(sprinter)
	sprinter.rush_state = "rush"
	sprinter.rush_t = 0.4
	sprinter.rush_dir = Vector2.LEFT
	var rush_hp0: int = sprinter.hp
	sprinter.take_hit(1, Vector2.RIGHT)
	print("TEST: рывок бегуна уязвим=", sprinter.hp < rush_hp0, " expect true")
	enemies.erase(sprinter)
	var jumper = EnemyScript.new()
	jumper.squad = self
	jumper.kind = "diver"
	enemy_node.add_child(jumper)
	jumper.global_position = players[0].global_position + Vector2(220.0, 40.0)
	jumper.spawn_t = 0.0
	enemies.append(jumper)
	jumper.dash_state = "dash"
	jumper.dash_t = 0.3
	jumper.dash_dir = Vector2.LEFT
	jumper.invuln_t = 0.3
	var jump_hp0: int = jumper.hp
	jumper.take_hit(2, Vector2.RIGHT)
	print("TEST: прыжок нырка неуязвим=", jumper.hp == jump_hp0, " expect true")
	enemies.erase(jumper)

	# верхолаз: лезет через мешки, а не обходит
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 40
	for p in players:
		p.global_position = Vector2(300.0 + float(p.index) * 22.0, 268.0)
	var wall_ok: bool = not nav_los(Vector2(300.0, 110.0), Vector2(300.0, 268.0))
	var climber = EnemyScript.new()
	climber.squad = self
	climber.kind = "climber"
	enemy_node.add_child(climber)
	climber.global_position = Vector2(300.0, 104.0)
	climber.spawn_t = 0.0
	enemies.append(climber)
	await get_tree().create_timer(3.4).timeout
	var crossed: bool = climber.global_position.y > 230.0
	print("TEST: верхолаз перелез=", crossed, " заслон=", wall_ok,
		" y=", roundi(climber.global_position.y), " expect true/true")
	climber.queue_free()
	enemies.erase(climber)

	# навесной удар: падает в метку, мешки ему не мешают
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 40
	var mark: Vector2 = players[0].global_position
	add_strike(mark, 0.35, 70.0)
	await get_tree().create_timer(0.75).timeout
	print("TEST: strike hp=", hp, " (было 40) expect < 40")

	# залп главаря: проход не туда, где стоит отряд
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	boss_spawned = false
	_spawn_boss(20, "ТЕСТ")
	await _frames(2)
	var min_off := 99.0
	var volleys := 0
	for i in 10:
		boss.atk_state = "idle"
		boss.atk_cycle = 1
		boss._begin_attack()
		if String(boss.atk_kind) == "volley":
			volleys += 1
			var base_a: float = (squad_center() - boss.global_position).angle()
			min_off = minf(min_off, absf(EnemyScript.ang_diff(float(boss.safe_angle), base_a)))
		boss.atk_state = "idle"
	strikes.clear()
	print("TEST: volley проход от отряда=", snappedf(min_off, 0.01), " залпов=", volleys,
		" expect > 0.4")

	# дыра: пауза → «в меню» → новая игра оставляла мир выключенным
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	_pause_game()
	await _frames(2)
	var world_was_off: bool = world.process_mode == Node.PROCESS_MODE_DISABLED
	_on_hud_action("menu", "")
	await _frames(2)
	start_run(-1, "story")
	await _frames(3)
	print("TEST: пауза→меню→старт мир ожил=", world.process_mode == Node.PROCESS_MODE_INHERIT,
		" (после паузы был выключен=", world_was_off, ") expect true/true")

	# нож: на красной полоске один остаётся, остальные получают +3
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	var squad_before: int = players.size()
	hp = 2
	var knife_ok: bool = _knife_available()
	_apply_knife(1)
	await _frames(3)
	print("TEST: нож доступен=", knife_ok, " бойцов ", squad_before, "→", players.size(),
		" hp=", hp, " остался=", sacrificed_name, " expect true/4→3/5")

	# нож не предлагается на полной полоске и не срабатывает второй раз
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 9
	var knife_full: bool = not _knife_available()
	hp = 1
	_apply_knife(0)
	var knife_twice: bool = not _knife_available()
	var letters_left: bool = sacrificed == 0
	print("TEST: нож при полной полоске=", knife_full, " второй раз=", knife_twice,
		" жертва учтена=", letters_left, " expect true/true/true")
	start_run(-1, "story")
	await _frames(2)

	# роли: сержант сажает круг, внутри огонь быстрее, снаружи шаг тяжелее
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0   # чтобы верёвка не подтащила «внешнего» в круг
	order_cd = 0.0
	order_t = 0.0
	for p in players:
		p.global_position = Vector2(540.0, 420.0)
	await _frames(2)
	place_order(0)
	var cd_in: float = fire_cooldown(0)
	players[1].global_position = Vector2(540.0 + 210.0, 420.0)
	await get_tree().create_timer(0.7).timeout
	var sp_in: float = player_speed(0)
	var sp_out: float = player_speed(1)
	print("TEST: приказ перезарядка_в_круге=", snappedf(cd_in, 0.001),
		" шаг_в_круге=", int(sp_in), " шаг_снаружи=", int(sp_out),
		" expect 0.216 / 196 / 107")

	# сапёр: мина взводится и снимает ходоку два сердца
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0
	mines.clear()
	players[1].global_position = Vector2(640.0, 460.0)
	place_mine(1)
	var mine_ok: bool = mines.size() == 1
	await get_tree().create_timer(MINE_ARM + 0.05).timeout
	var kills0: int = stats["kills"]
	var e_m = EnemyScript.new()
	e_m.squad = self
	e_m.kind = "walker"
	enemy_node.add_child(e_m)
	# враг появляется уже на мине: проверяем подрыв, а не дорогу до неё
	e_m.global_position = Vector2(640.0, 466.0)
	e_m.spawn_t = 0.0
	enemies.append(e_m)
	await get_tree().create_timer(0.6).timeout
	print("TEST: мина поставлена=", mine_ok, " убила=", stats["kills"] - kills0,
		" осталось=", mines.size(), " expect true/1/0")

	# медик: отряд на нуле — падает тот, кого достали; медик поднимает быстро
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.global_position = Vector2(600.0 + float(p.index) * 30.0, 420.0)
		p.invuln = 60.0   # проверяем подъём, а не урон от набежавших врагов
	await _frames(2)
	hp = 1
	damage(1, "test", 0)
	await _frames(2)
	var went_down: bool = down_index == 0 and state == M_BATTLE
	var fallen = player_at(down_index)
	var fallen_role: int = fallen.role_id if fallen != null else -1
	players[2].global_position = fallen.global_position + Vector2(18.0, 0.0)
	await _frames(2)
	var slow_only: bool = not raise_ready()
	debug_hold = true
	await _frames(2)
	var can_raise: bool = raise_ready()
	await get_tree().create_timer(1.9).timeout
	debug_hold = false
	print("TEST: падение=", went_down, " упал_слот=", fallen_role,
		" без_клавиши=", slow_only, " подъём=", can_raise, " hp=", hp,
		" лежит=", fallen.downed, " expect true/0/true/true/2/false")

	# кто поднимает — в это время не стреляет (пуля не выходит вообще)
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.global_position = Vector2(600.0 + float(p.index) * 30.0, 420.0)
	await _frames(2)
	hp = 1
	damage(1, "test", 0)
	await _frames(2)
	var fallen_r = player_at(down_index)
	var carrier = players[2]
	carrier.global_position = fallen_r.global_position + Vector2(20.0, 0.0)
	await _frames(3)
	var busy: bool = not can_shoot(2) and can_shoot(1)
	var bullets_before: int = bullet_node.get_child_count()
	carrier.muzzle = 0.0
	carrier._shoot()
	await _frames(3)
	var no_shot: bool = bullet_node.get_child_count() == bullets_before \
		and carrier.muzzle <= 0.0
	print("TEST: руки_заняты нельзя_стрелять=", busy, " пуля_не_вышла=", no_shot,
		" expect true/true")

	# клиент-медик: клавиша приходит флагом по сети, а не с моей клавиатуры
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.global_position = Vector2(600.0 + float(p.index) * 28.0, 420.0)
	await _frames(2)
	var net_medic = players[2]
	net_medic.ctl = "net_remote"
	hp = 1
	damage(1, "test", 0)
	await _frames(2)
	var fallen2 = player_at(down_index)
	net_medic.global_position = fallen2.global_position + Vector2(20.0, 0.0)
	await _frames(2)
	var no_flag: bool = not raise_ready()
	net_medic.net_hold = true
	await _frames(2)
	print("TEST: медик_из_сети без_флага=", no_flag, " с_флагом=", raise_ready(),
		" expect true/true")
	net_medic.net_hold = false

	# медика нет (двое за столом): падение тоже работает, поднять можно стоя рядом
	start_run(2, "story")
	_begin_battle()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.global_position = Vector2(620.0 + float(p.index) * 40.0, 430.0)
		p.invuln = 60.0
	await _frames(2)
	hp = 1
	damage(1, "test", 1)
	await _frames(2)
	var solo_down: bool = down_index >= 0 and state == M_BATTLE
	var no_medic: bool = medic_index() < 0
	var solo_fallen = player_at(down_index)
	var buddy = players[1] if down_index == 0 else players[0]
	buddy.global_position = solo_fallen.global_position + Vector2(28.0, 0.0)
	var near: bool = raise_near()
	await get_tree().create_timer(4.4).timeout
	print("TEST: без_медика падение=", solo_down, " медика_нет=", no_medic,
		" рядом=", near, " поднят=", not solo_fallen.downed, " hp=", hp,
		" expect true/true/true/true/2")

	# новобранец: бинокль включает наблюдение и показывает счёт до волны
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	var scout_off: bool = not _scout_active()
	debug_scout = true
	await _frames(3)
	print("TEST: бинокль без_клавиши=", scout_off, " включился=", scout_on,
		" текст=", scout_text != "", " hud=", hud.scout_visible(),
		" expect true/true/true/true")
	debug_scout = false
	await _frames(2)

	# глава 3: ночь, офицер сдаётся, пленного ведут вдвоём, без конвоя — убегает
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_three()
	await _frames(3)
	var night_ok: bool = night and chapter == 3
	_spawn_officer()
	await _frames(3)
	var officer = captive_enemy
	var hostile_ok: bool = officer != null and not officer.captive
	if officer != null and is_instance_valid(officer):
		officer.take_hit(2, Vector2.RIGHT)
	await _frames(3)
	var surrendered: bool = officer != null and officer.captive and officer.hp == 1
	var marks: bool = is_instance_valid(arena) and arena.marker_on
	for pl in players:
		pl.global_position = officer.global_position + Vector2(50.0 + float(pl.index) * 12.0, 0.0)
		pl.invuln = 60.0
	await _frames(3)
	var walking: bool = officer.captive_speed > 0.0
	var stayed := true
	for i in 8:
		captive_roll = 0.0
		await _frames(2)
		if not officer.captive:
			stayed = false
	for pl in players:
		pl.global_position = Vector2(120.0, 642.0)
	await _frames(3)
	var stalled: bool = officer.captive_speed == 0.0
	var escaped := false
	for i in 60:
		if not officer.captive:
			escaped = true
			break
		captive_roll = 0.0
		await _frames(2)
	print("TEST: глава3 ночь=", night_ok, " офицер_враг=", hostile_ok,
		" сдался=", surrendered, " метка=", marks, " ведут=", walking,
		" двое_держат=", stayed, " один_не_держит=", stalled, " вырвался=", escaped,
		" expect true/true/true/true/true/true/true/true")

	# убили «языка» — подойдёт следующий, глава не встаёт намертво
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_three()
	await _frames(3)
	_spawn_officer()
	await _frames(2)
	var lost = captive_enemy
	if lost != null and is_instance_valid(lost):
		lost.take_hit(9, Vector2.RIGHT)
	await _frames(3)
	# офицер не умирает от урона: он сдаётся, поэтому глава не встаёт намертво
	var surrendered_again: bool = captive_enemy != null and is_instance_valid(captive_enemy) \
		and bool(captive_enemy.captive)
	print("TEST: язык сдался, а не умер=", surrendered_again, " expect true")

	# довели до метки — глава пройдена
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_three()
	await _frames(3)
	_spawn_officer()
	await _frames(2)
	var brought = captive_enemy
	if brought != null and is_instance_valid(brought):
		brought.take_hit(2, Vector2.RIGHT)
	await _frames(3)
	if brought != null and is_instance_valid(brought):
		brought.global_position = MARKER_POS
	await _frames(8)
	print("TEST: довели до метки chapter=", chapter, " expect 4")
	_set_night(false)

	# глава 4: вода замедляет бойца и вяжет пулю
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_four()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
	var dry: float = player_speed(0)
	players[0].global_position = arena.WATER[0]["p"]
	await _frames(2)
	var wet: float = player_speed(0)
	var wet_k: float = bullet_water(players[0].global_position)
	players[0].global_position = Vector2(100.0, 400.0)
	await _frames(2)
	var dry_k: float = bullet_water(players[0].global_position)
	print("TEST: вода шаг_сухо=", int(dry), " шаг_в_воде=", int(wet),
		" пуля_в_воде=", snappedf(wet_k, 0.01), " пуля_на_суше=", snappedf(dry_k, 0.01),
		" expect 196/127/0.7/1")

	# раненый: не поднять, а вынести вдвоём; один держит — не удержит
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_four()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.invuln = 60.0
	enemies.clear()
	hp = 1
	damage(1, "test", 0)
	await _frames(3)
	var wounded_ok: bool = wounded_index == 0 and hp == 1 and state == M_BATTLE
	players[1].global_position = player_at(0).global_position + Vector2(40.0, 0.0)
	players[2].global_position = Vector2(1120.0, 640.0)
	players[3].global_position = Vector2(1160.0, 640.0)
	await _frames(3)
	var one_carry: bool = carry_ids.size() == 1
	var t0: float = wounded_t
	await get_tree().create_timer(0.5).timeout
	var ticks: bool = wounded_t < t0
	players[2].global_position = player_at(0).global_position + Vector2(-40.0, 0.0)
	await _frames(3)
	var two_carry: bool = carry_ids.size() == 2
	var slow_ok: bool = carry_ids.size() == 2 and player_speed(int(carry_ids[0])) < 196.0
	print("TEST: раненый ранен=", wounded_ok, " один_не_несёт=", one_carry,
		" отсчёт_идёт=", ticks, " двое_несут=", two_carry, " медленнее=", slow_ok,
		" expect true/true/true/true/true")

	# донесли до метки — он встаёт, глава закрыта
	_begin_retreat()
	for p in players:
		p.global_position = MARKER_POS
	await _frames(10)
	var stood: bool = true
	var saved_body = player_at(0)
	if saved_body != null:
		stood = not saved_body.downed
	print("TEST: вынесли brought=", chapter4_brought, " встал=", stood, " chapter=", chapter,
		" expect true/true/5")

	# не донесли — он остаётся в воде, и письмо это скажет
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_four()
	await _frames(3)
	rope_broken_t = 10.0
	for p in players:
		p.invuln = 60.0
	enemies.clear()
	hp = 1
	damage(1, "test", 1)
	await _frames(3)
	var before_n: int = players.size()
	# никто не взялся — значит, бросили: отойдём и подождём
	for p in players:
		if not p.downed:
			p.global_position = Vector2(1180.0, 660.0)
	await _frames(2)
	wounded_t = 0.05
	await get_tree().create_timer(0.35).timeout
	print("TEST: бросили ушёл_из_отряда=", players.size() == before_n - 1,
		" флаг=", chapter4_lost, " state=", state, " expect true/true/battle")
	_set_night(false)

	# глава 5: мины видит сапёр и бинокль, миномёт кладёт три снаряда
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_five()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
		enemies.clear()
	_begin_field()
	await _frames(3)
	# раскладку для теста ставим руками: случайные мины рядом с бойцами
	# взрывались бы прямо во время проверки
	enemy_mines = [
		{"pos": Vector2(300.0, 300.0), "seen": false, "show": false},
		{"pos": Vector2(640.0, 300.0), "seen": false, "show": false},
		{"pos": Vector2(980.0, 300.0), "seen": false, "show": false},
	]
	var placed: int = enemy_mines.size()
	enemies.clear()
	for p in players:
		p.global_position = Vector2(1150.0, 660.0)
	await _frames(3)
	var hidden: bool = not bool(enemy_mines[0]["show"])
	# сапёр подошёл — увидел первую
	players[1].global_position = Vector2(340.0, 300.0)
	await _frames(3)
	var sapper_sees: bool = bool(enemy_mines[0]["show"])
	# бинокль показывает дальше, чем сапёр (208 px — сапёру уже не видно)
	players[1].global_position = Vector2(1150.0, 660.0)
	players[3].global_position = Vector2(640.0, 92.0)
	debug_scout = true
	await _frames(4)
	var scout_sees: bool = bool(enemy_mines[1]["show"])
	var scout_no_shoot: bool = not can_shoot(3)
	debug_scout = false
	# наступил — минус два сердца
	var hp_before_mine: int = hp
	players[2].global_position = Vector2(980.0, 300.0)
	await _frames(4)
	var mine_hit: bool = hp_before_mine - hp == MINE_BOOM_DAMAGE and enemy_mines.size() == placed - 1
	# миномёт: три снаряда в залпе
	strikes.clear()
	mortar_salvo(Vector2(100.0, 100.0))
	var salvo: int = strikes.size()
	strikes.clear()
	print("TEST: поле мин=", placed, " скрыто=", hidden, " сапёр_видит=", sapper_sees,
		" бинокль_видит=", scout_sees, " бинокль_не_стреляет=", scout_no_shoot,
		" подрыв=", mine_hit, " залп=", salvo,
		" expect 3/true/true/true/true/true/3")

	# поле перешли — глава пройдена
	for p in players:
		p.global_position = MARKER_POS
	await _frames(8)
	print("TEST: поле перешли chapter=", chapter, " expect 6")
	_set_night(false)

	# глава 6: вал двенадцати, потом бар с погасшими сердцами
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_six()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
	battle_elapsed = SURGE_AT
	await _frames(4)
	var surge_ok: bool = surge_on and enemies.size() >= SURGE_COUNT
	enemies.clear()
	await _frames(4)
	var bar_ok: bool = state == M_BAR
	var knife_before: int = int(stats.get("knife", 0))
	hp = 1
	_apply_knife(1)
	await _frames(3)
	_start_bar()
	await _frames(2)
	var slot_off: bool = hud.bar_alive.size() > 1 and not bool(hud.bar_alive[1])
	var counted: bool = int(stats.get("knife", 0)) == knife_before + 1
	_bar_done()
	await _frames(3)
	print("TEST: глава6 вал=", surge_ok, " бар=", bar_ok, " сердце_погасло=", slot_off,
		" счётчик=", counted, " после_бара=", state, " chapter=", chapter,
		" expect true/true/true/true/battle/7")

	# глава 7: проход открывается, и три исхода на выбор
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_seven()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
	enemies.clear()
	var ch7_ok: bool = chapter == 7 and not exit_open
	battle_elapsed = EXIT_AT
	await _frames(4)
	var exit_ok: bool = exit_open and is_instance_valid(arena) and arena.marker_on
	for p in players:
		p.global_position = MARKER_POS
	await _frames(10)
	print("TEST: смена начало=", ch7_ok, " проход=", exit_ok, " исход=", ending,
		" state=", state, " expect true/true/leave/victory")

	# стояли до смены — другой исход
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_seven()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
	enemies.clear()
	battle_elapsed = HOLD_TIME - 0.05
	await get_tree().create_timer(0.35).timeout
	print("TEST: смена стояли=", ending, " expect stand")

	# нож в последней главе доступен на полной полоске и даёт третий исход
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_seven()
	await _frames(3)
	for p in players:
		p.invuln = 60.0
	enemies.clear()
	var knife_final: bool = _knife_available()
	hp = max_hp
	_apply_knife(1)
	await _frames(4)
	var sub_txt: String = _final_sub()
	print("TEST: смена нож=", knife_final, " исход=", ending, " финал=",
		"ОДИН ОСТАЛСЯ" in sub_txt, " expect true/knife/true")

	# сеть: ник, лобби, место за отвалившимся и интерполяция
	var nick_ok: bool = _clean_nick("  Вася_ОченьДлинныйНик  ") == "Вася_ОченьДл"
	my_nick = "КЕР"
	slot_peer[2] = 42
	slot_nick[2] = "ПЕТЯ"
	slot_ready[2] = true
	var slots_txt: String = _slots_text()
	var nick_in_slots: bool = "ПЕТЯ" in slots_txt and "ГОТОВ" in slots_txt
	net_mode = "host"
	net_started = true
	peer_uid[42] = "uid-test"
	uid_slot["uid-test"] = 2
	_on_peer_disconnected(42)
	var grace_kept: bool = slot_grace.has(2) and uid_slot.has("uid-test") and not slot_peer.has(2)
	_tick_grace(GRACE_TIME + 0.1)
	var grace_gone: bool = not slot_grace.has(2) and not uid_slot.has("uid-test")
	net_mode = "off"
	net_started = false
	slot_nick.clear()
	slot_ready.clear()
	peer_uid.clear()
	uid_slot.clear()

	start_run(-1, "story")
	await _frames(3)
	var rep = players[1]
	rep.ctl = "replica"
	rep.net_push(Vector2(300.0, 300.0), Vector2.UP)
	await _frames(3)
	var single_ok: bool = rep.global_position.distance_to(Vector2(300.0, 300.0)) < 8.0
	rep.net_push(Vector2(340.0, 300.0), Vector2.UP)
	# ждём сходимости, а не фиксированные 0.3 с: таймер и физика идут вразнобой,
	# и тест то проходил, то нет в зависимости от кадра
	var net_wait := 0.0
	while net_wait < 1.0 and rep.global_position.distance_to(Vector2(340.0, 300.0)) >= 2.0:
		await get_tree().create_timer(0.05).timeout
		net_wait += 0.05
	var followed: bool = rep.global_position.distance_to(Vector2(340.0, 300.0)) < 2.0
	var buf_ok: bool = rep.net_buf.size() == 2
	print("TEST: сеть ник=", nick_ok, " лобби=", nick_in_slots, " место_держат=", grace_kept,
		" освободили=", grace_gone, " буфер=", buf_ok, " догнал=", followed, " в ", int(rep.global_position.x),
		" expect true/true/true/true/true/true")

	# места в лобби: придержанное место не отдаём, а своего человека узнаём по нику,
	# иначе перезашедший игрок получает другую роль посреди вечера
	slot_peer = {1: 111}
	slot_grace = {2: 12.0}
	slot_nick = {1: "СНЕЖОК", 2: "КУКА"}
	var slot_free: int = _next_free_slot()
	var slot_by_nick: int = _nick_slot("СНЕЖОК")
	var slot_grace_nick: int = _nick_grace_slot("КУКА")
	var slot_unknown: int = _nick_grace_slot("ЧУЖОЙ")
	slot_peer = {}
	slot_grace = {}
	slot_nick = {}
	var slots_ok: bool = slot_free == 3 and slot_by_nick == 1 \
		and slot_grace_nick == 2 and slot_unknown == -1
	print("TEST: места свободное=", slot_free, " по_нику=", slot_by_nick,
		" придержанное=", slot_grace_nick, " чужой=", slot_unknown, " expect 3/1/2/-1")
	
	# верхолаз: лазанье кончается, когда вышел из мешков, а не через две секунды
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	for pl in players:
		pl.global_position = Vector2(1120.0, 620.0)
		pl.invuln = 999.0
	players[0].global_position = Vector2(300.0, 470.0)
	var climb_e = EnemyScript.new()
	climb_e.squad = self
	climb_e.kind = "climber"
	enemy_node.add_child(climb_e)
	climb_e.global_position = Vector2(300.0, 570.0)
	climb_e.spawn_t = 0.0
	enemies.append(climb_e)
	var climb_outside := 0
	var climb_seen := false
	for i in 240:
		await get_tree().physics_frame
		if not is_instance_valid(climb_e):
			break
		if String(climb_e.climb_state) == "climb":
			climb_seen = true
			# поза лазанья включается только внутри мешков: вне их — это баг
			if bool(climb_e.climb_entered) and not in_walls(climb_e.global_position):
				climb_outside += 1
	var climb_ok: bool = climb_seen and climb_outside <= 2
	print("TEST: верхолаз лез_через_мешки=", climb_seen, " кадров_позы_в_поле=",
		climb_outside, " expect true/<=2")
	if is_instance_valid(climb_e):
		climb_e.queue_free()
		enemies.erase(climb_e)
	
		# полировка: глава в сохранении, новые звуки, ввод без геймпада
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_three()
	await _frames(3)
	_save_checkpoint()
	var saved_ch: int = chapter
	_to_menu()
	await _frames(2)
	_continue_from_save()
	await _frames(3)
	var chapter_ok: bool = chapter == saved_ch and saved_ch == 3
	var sound_ok: bool = sfx.has("step") and sfx.has("breath") and music.has("calm")
	var pads_n: int = Input.get_connected_joypads().size()
	var pads_ok: bool = pads_n > 0 or players[0].pad == -1
	var held_off: bool = not _held(0, "knife")
	print("TEST: полировка глава_в_сейве=", chapter_ok, " звуки=", sound_ok,
		" падов=", pads_n, " пады_не_мешают=", pads_ok, " ввод_тишина=", held_off,
		" expect true/true/0/true/true")

	# кольца-эхо «Солнца»: пересечение полосы снимает жизнь
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 6
	for p in players:
		p.global_position = Vector2(640.0, 490.0)
	add_ring(Vector2(640.0, 400.0), 40.0, 300.0, 400.0, 40.0, 1.0, 0.05)
	await get_tree().create_timer(0.7).timeout
	print("TEST: кольцо hp=", hp, " (было 6) expect < 6")

	# «Солнце»: веер-вихрь десять секунд подряд, кольца по всей карте
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 6
	enemy_shots = 0
	boss_spawned = false
	_spawn_boss(54, "СОЛНЦЕ · ТЕСТ", "boss_ray")
	await _frames(2)
	boss.spawn_t = 0.0
	boss._begin_fan()
	await get_tree().create_timer(1.4).timeout
	print("TEST: веер выстрелов=", enemy_shots, " состояние=", boss.atk_state,
		" expect >0 / fan")
	boss._begin_rings(false)
	await _frames(4)
	print("TEST: колец на карте=", rings.size(), " expect >= 6")
	boss.hp = int(boss.max_hp / 2)
	await get_tree().create_timer(0.3).timeout
	print("TEST: вторая фаза тёмная=", eclipse_on, " expect true")
	rings.clear()

	# луч: полоса по игроку снимает жизнь
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 6
	for p in players:
		p.global_position = Vector2(640.0, 400.0)
	add_beam(Vector2(400.0, 400.0), 0.0, 0.0, 26.0, 1.0, 0.15)
	await get_tree().create_timer(0.6).timeout
	print("TEST: луч hp=", hp, " (было 6) expect < 6")
	beams.clear()

	# гравитация: тянет к ядру и рвёт по площади
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = 6
	for p in players:
		p.global_position = Vector2(640.0, 480.0)
	add_pull(Vector2(640.0, 480.0), 260.0, 0.35, 120.0)
	await get_tree().create_timer(0.8).timeout
	print("TEST: гравитация hp=", hp, " (было 6) expect < 6")

	# глава 2: смерть главаря не победа, а следующий день
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	boss_spawned = false
	_spawn_boss(10, "ТЕСТ")
	await _frames(2)
	boss.hp = 1
	on_enemy_killed(boss)
	await _frames(3)
	print("TEST: после главаря chapter=", chapter, " state=", state,
		" объектив=", current_objective, " expect 2/battle")

	# глава 2: смерть «Солнца» — не финал, а ночь за языком
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	chapter = 2
	boss_spawned = false
	_spawn_boss(54, "СОЛНЦЕ · ТЕСТ", "boss_ray")
	await _frames(2)
	boss.hp = 1
	on_enemy_killed(boss)
	await _frames(3)
	print("TEST: солнце убито → chapter=", chapter, " state=", state, " ночь=", night,
		" expect 3/battle/true")
	_set_night(false)

	# версии и манифест обновлений
	var U = UpdaterScript
	var cmp_ok: bool = U.vcmp("0.10.0", "0.9.9") == 1 and U.vcmp("0.5.0", "0.5.0") == 0 \
		and U.vcmp("0.4.9", "0.5.0") == -1 and U.vcmp("1.0", "1.0.0") == 0
	var man := U.parse_manifest("\ufeffversion=0.6.0\r\ndrive_id=abc123\r\nsize=100\r\n# коммент\r\nnotes=тест\n")
	var man_ok: bool = String(man.get("version", "")) == "0.6.0" \
		and String(man.get("drive_id", "")) == "abc123" \
		and int(String(man.get("size", "0"))) == 100 \
		and String(man.get("notes", "")) == "тест"
	print("TEST: vcmp=", cmp_ok, " manifest=", man_ok, " ver=", version, " expect true/true")
	var pending_now := U.pending()
	print("TEST: pending update=", not pending_now.is_empty(), " (пусто — норм)")

	# стены: боец и враг не должны оказаться внутри мешков ни при каком раскладе —
	# ни после реплики из снапшота, ни после отброса, ни после телепорта
	var wall_rect := Rect2(150.0, 492.0, 300.0, 32.0)
	var fixed: Vector2 = arena.resolve_walls(Vector2(300.0, 508.0), 16.0)
	var push_ok: bool = not wall_rect.has_point(fixed) and absf(fixed.x - 300.0) < 1.0
	
	var pw = player_at(0)
	pw.invuln = 999.0
	pw.ctl = "net_remote"
	pw.input_enabled = true
	pw.global_position = Vector2(300.0, 508.0)
	await _frames(6)
	var out_of_wall: bool = not wall_rect.has_point(pw.global_position)
	
	pw.global_position = Vector2(300.0, 600.0)
	pw.net_move = Vector2.UP
	pw.knock = Vector2(0.0, -3200.0)
	await _frames(45)
	var knock_blocked: bool = pw.global_position.y >= 523.0
	
	var wall_climber = EnemyScript.new()
	wall_climber.squad = self
	wall_climber.kind = "climber"
	enemy_node.add_child(wall_climber)
	wall_climber.global_position = Vector2(300.0, 508.0)
	wall_climber.spawn_t = 0.0
	wall_climber.climb_cd = 10.0  # не начинать лазанье: проверяем именно выталкивание
	enemies.append(wall_climber)
	await _frames(6)
	var climber_out: bool = not wall_rect.has_point(wall_climber.global_position)
	wall_climber.queue_free()
	enemies.erase(wall_climber)
	print("TEST: стены выталкивают=", push_ok, " боец=", out_of_wall,
		" отброс=", knock_blocked, " враг=", climber_out, " expect true/true/true/true")
	
	# лобби: событие сети приходит и в бою, а кнопки кика раньше всплывали посреди боя
	hud.set_mode(M_BATTLE)
	hud.set_lobby_role(true, false)
	var kick_in_battle := false
	for kb in hud.kick_btns:
		if kb.visible:
			kick_in_battle = true
	var lobby_hidden: bool = not kick_in_battle and not hud.ready_btn.visible
	hud.set_mode(M_LOBBY)
	var test_roster := [
		{"text": "1", "taken": true, "slot": 0, "color": Color.WHITE},
		{"text": "2", "taken": true, "slot": 1, "color": Color.WHITE},
		{"text": "3", "taken": false, "slot": 2, "color": Color.WHITE},
		{"text": "4", "taken": false, "slot": 3, "color": Color.WHITE},
	]
	hud.set_lobby_info("127.0.0.1:7777", "", test_roster)
	hud.set_lobby_role(true, false)
	var kick_in_lobby := false
	for kb in hud.kick_btns:
		if int(kb.get_meta("slot", 0)) == 1 and kb.visible:
			kick_in_lobby = true
	hud.set_mode(state)
	hud.set_lobby_role(net_mode == "host", bool(slot_ready.get(my_slot, false)))
	print("TEST: кик в бою скрыт=", lobby_hidden, " в лобби виден=", kick_in_lobby,
		" expect true/true")
	
		# кэш арены не должен зеркалиться по Y: иначе мешки на экране стоят не там,
	# где лежит их столкновение — и кажется, что сквозь них ходишь
	var baked_ok: bool = not ground_spr.flip_v and not walls_spr.flip_v
	print("TEST: кэш арены не зеркалится=", baked_ok, " expect true")
	
	# враги не должны липнуть к лежачему: иначе живые остаются почти бессмертными
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	hp = max_hp
	var hostage = player_at(0)
	var living = player_at(1)
	hostage.global_position = Vector2(300.0, 600.0)
	hostage.downed = true
	living.global_position = Vector2(420.0, 560.0)
	living.invuln = 0.0
	var bait = EnemyScript.new()
	bait.squad = self
	bait.kind = "walker"
	enemy_node.add_child(bait)
	bait.global_position = Vector2(420.0, 500.0)
	bait.spawn_t = 0.0
	enemies.append(bait)
	var hp_before_bait: int = hp
	await get_tree().create_timer(3.5).timeout
	# инвариант: враг не держит целью лежачего (и вообще выбрал живого)
	var tgt = bait.target
	var target_ok: bool = is_instance_valid(tgt) and not tgt.downed and tgt.visible
	var living_hurt: bool = hp < hp_before_bait
	print("TEST: враг не целится в лежачего=", target_ok, " урон по отряду=",
		living_hurt, " expect true/true")
	bait.queue_free()
	enemies.erase(bait)
	hostage.downed = false
	# лежачего не бьют: ни молот, ни пуля; и он выпадает из коллизий
	hostage.downed = true
	living.global_position = Vector2(120.0, 160.0)
	var slam_brute = EnemyScript.new()
	slam_brute.squad = self
	slam_brute.kind = "brute"
	enemy_node.add_child(slam_brute)
	slam_brute.global_position = hostage.global_position + Vector2(20.0, 0.0)
	slam_brute.spawn_t = 0.0
	enemies.append(slam_brute)
	await _frames(2)
	hostage.hurt_flash = 0.0
	hostage.invuln = 0.0
	slam_brute._do_slam()
	on_enemy_bullet(hostage, hostage.global_position)
	await _frames(1)
	var downed_safe: bool = hostage.hurt_flash <= 0.01 and hostage.invuln <= 0.01
	var layer_down: bool = hostage.collision_layer == 0
	slam_brute.queue_free()
	enemies.erase(slam_brute)
	# урон по телу лежачего не снимает hp (глава 4: down_index не выставляется)
	hostage.downed = true
	var hp_before_body: int = hp
	damage(1, "test", hostage.index)
	var body_safe: bool = hp == hp_before_body
	# кольцо и миномётный залп не бьют лежачего
	hostage.hurt_flash = 0.0
	_ring_damage({"c": hostage.global_position, "r": 0.0})
	var ring_safe: bool = hostage.hurt_flash <= 0.01
	mortar_salvo(Vector2.ZERO)
	var mortar_safe := true
	for st in strikes:
		if (st["pos"] as Vector2).distance_to(hostage.global_position) < 50.0:
			mortar_safe = false
	strikes.clear()
	hostage.downed = false
	var layer_up: bool = hostage.collision_layer == 2
	print("TEST: лежачего не бьют молотом/пулей=", downed_safe,
		" слой лежа/встал=", layer_down, "/", layer_up,
		" урон_тела/кольцо/миномёт=", body_safe, "/", ring_safe, "/", mortar_safe,
		" expect true/true/true/true/true/true")
	
		# пауза: мир выключен — и таймеры боя тоже стоят
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	_go_down()
	var dt_before: float = down_t
	_pause_game()
	await get_tree().create_timer(1.0).timeout
	var pause_ok: bool = state == M_PAUSE and absf(down_t - dt_before) < 0.05
	_resume_game()
	print("TEST: пауза таймеры стоят=", pause_ok, " expect true")
	
	# глава 4: второй ноль не стирает отряд по одному и не оставляет hp=0
	_start_chapter_four()
	await _frames(2)
	hp = 0
	wounded_index = -1
	var squad4_before: int = players.size()
	_go_wounded()
	_go_wounded()
	var wounded4_ok: bool = hp >= 1 and players.size() == squad4_before - 1 \
		and _active_fighters() >= 1 and wounded_index >= 0
	print("TEST: глава4 второй ноль hp=", hp, " бойцов ", players.size(),
		" живых ", _active_fighters(), " expect hp>=1 / -1 боец")
	
	# переход главы: упавший поднимается, снаряды прошлой сцены стираются
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	_go_down()
	var was_down: int = down_index
	strikes.append({"pos": Vector2(640.0, 300.0), "r": 90.0, "left": 5.0, "total": 5.0})
	rings.append({"c": Vector2(640.0, 300.0), "r": 60.0, "v": 100.0, "dir": 1.0,
		"rmin": 30.0, "rmax": 200.0, "t": 0.0, "warn": 0.5, "life": 3.0})
	_start_chapter_two()
	await _frames(2)
	var transition_ok: bool = down_index == -1 and strikes.is_empty() and rings.is_empty()
	if was_down >= 0:
		var raised = player_at(was_down)
		transition_ok = transition_ok and raised != null and not raised.downed
	print("TEST: переход главы подъём=", down_index == -1, " чисто=",
		strikes.is_empty() and rings.is_empty(), " expect true/true")
	
	# снапшот несёт номер бойца: после ножа строки не съезжают
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	_apply_knife(1)
	await _frames(2)
	var snap: Dictionary = _build_snapshot()
	var sp: PackedFloat32Array = snap.get("p", PackedFloat32Array())
	var snap_idx_ok: bool = sp.size() >= 8 and int(sp[0]) == 0 \
		and (sp.size() < 16 or int(sp[8]) == 2)
	print("TEST: снапшот с номерами бойцов=", snap_idx_ok, " бойцов ", players.size(),
		" expect true")
	var sn_a: Dictionary = _build_snapshot()
	var sn_b: Dictionary = _build_snapshot()
	print("TEST: снапшот нумеруется=",
		int(sn_b.get("sq", 0)) == int(sn_a.get("sq", 0)) + 1,
		" эпоха стабильна=", int(sn_a.get("ep", -1)) == int(sn_b.get("ep", -2)),
		" expect true/true")
	
	# мины поля не появляются под бойцами
	start_run(-1, "story")
	await _frames(3)
	for i in players.size():
		players[i].global_position = Vector2(300.0 + float(i) * 40.0, 420.0)
	_place_enemy_mines()
	var mine_place_ok := true
	for m in enemy_mines:
		for pl in players:
			if m["pos"].distance_to(pl.global_position) < 60.0:
				mine_place_ok = false
	print("TEST: мины не под бойцами=", mine_place_ok, " мин ", enemy_mines.size(),
		" expect true")
	enemy_mines.clear()
	
		# локализация: каждый перевод загружается и переводит реальные строки
	var lang_ok := true
	var lang_report: Array = []
	for pair in L10N.LANGS:
		var code := String(pair[0])
		if code == "ru":
			continue
		var loaded: bool = L10N.set_lang(code)
		var translated: String = L10N.T("НАСТРОЙКИ")
		var count: int = L10N.table.size()
		lang_report.append("%s=%d" % [code, count])
		if not loaded or count < 100 or translated == "НАСТРОЙКИ":
			lang_ok = false
			print("L10N FAIL: ", code, " loaded=", loaded, " count=", count,
				" translated=", translated)
	L10N.set_lang("ru")
	# смена языка на лету: статические подписи HUD перерисовываются
	var hud_ok := true
	if is_instance_valid(hud):
		L10N.set_lang("en")
		hud.refresh_language()
		if hud.letter_btn.text != "NEXT":
			hud_ok = false
		L10N.set_lang("ru")
		hud.refresh_language()
	print("TEST: translations loaded=", lang_ok, " (", ", ".join(lang_report),
		") hot switch=", hud_ok, " expect true/true")

	# офицер сдаётся даже при избыточном уроне (улучшения «урон» его не убивают)
	start_run(-1, "story")
	await _frames(3)
	_start_chapter_three()
	await _frames(2)
	_spawn_officer()
	await _frames(2)
	var officer_ok := false
	if is_instance_valid(captive_enemy):
		captive_enemy.take_hit(5, Vector2.RIGHT)
		await _frames(2)
		officer_ok = is_instance_valid(captive_enemy) and captive_enemy.captive
	print("TEST: офицер сдаётся при уроне 5=", officer_ok, " expect true")

	# переход 3→4: упавший поднят, бой вычищен, отряд в начале окопа
	start_run(-1, "story")
	await _frames(3)
	_start_chapter_three()
	await _frames(2)
	_go_down()
	var down_before: int = down_index
	var old_enemies: Array = enemies.duplicate()
	_start_chapter_four()
	await _frames(2)
	var place_ok := true
	for p in players:
		if is_instance_valid(p) and p.global_position.x > 900.0:
			place_ok = false
	# новая глава сразу спавнит свои волны, поэтому проверяем не пустоту,
	# а что старые враги вычищены и подъём/снаряды разрешены
	var old_alive := 0
	for oe in old_enemies:
		if is_instance_valid(oe):
			old_alive += 1
	var trans_ok := down_index == -1 and old_alive == 0 and place_ok \
			and strikes.is_empty() and mines.is_empty()
	_start_chapter_five()
	await _frames(2)
	var place5_ok := true
	for p in players:
		if is_instance_valid(p) and p.global_position.x > 900.0:
			place5_ok = false
	print("TEST: переход 3→4 подъём/чистка=", trans_ok, " 4→5 старт с начала=", place5_ok,
		" (был down ", down_before, " старых врагов осталось ", old_alive,
		" strikes ", strikes.size(), " mines ", mines.size(), ") expect true/true")

	# выбывшие в главе 4 попадают в список павших (бар и финал)
	start_run(-1, "story")
	await _frames(3)
	_start_chapter_four()
	await _frames(2)
	hp = 0
	_go_wounded()
	_go_wounded()
	var fallen_ok: bool = fallen_slots.size() >= 1
	print("TEST: потери главы 4 в павших=", fallen_ok, " записей ", fallen_slots.size(),
		" expect true")

	# прогресс подъёма не копится, когда рядом никого
	start_run(-1, "story")
	await _frames(3)
	_begin_battle()
	await _frames(2)
	_go_down()
	raise_hold = 0.7
	_tick_down(0.1)
	var hold_ok: bool = raise_hold < 0.05
	print("TEST: прогресс подъёма сбрасывается=", hold_ok, " hold=", raise_hold, " expect true")

	# локализация не портит ники и предпочитает длинный шаблон
	L10N.set_lang("en")
	var nickline: String = L10N.T("▸1 СЕРЖАНТ — ВЫШКА★")
	var versionline: String = L10N.T("ДОСТУПНА ВЕРСИЯ 1.3.0 · заметка")
	var i18n_ok: bool = nickline.contains("ВЫШКА") and not nickline.contains("YOUШКА") \
			and versionline.contains("VERSION") and not versionline.contains("ВЕРСИЯ")
	L10N.set_lang("ru")
	print("TEST: локаль не портит ники=", nickline, " | шаблон версии=", versionline,
		" expect true")
	var nick_kept: String = L10N.T("БОЕЦ: " + _raw("СНЕЖОК"))
	print("TEST: ник в маркерах не переводится=", nick_kept.contains("СНЕЖОК"),
		" expect true")
	L10N.set_lang("en")
	if is_instance_valid(hud):
		hud.refresh_language()
	var ph_ok: bool = is_instance_valid(hud.nick_edit) \
		and hud.nick_edit.placeholder_text == L10N.T("ВАШ НИК")
	L10N.set_lang("ru")
	if is_instance_valid(hud):
		hud.refresh_language()
	print("TEST: плейсхолдер ника переводится=", ph_ok, " expect true")

	# платформа: Linux-ветки проверяются подменой — Linux-бинарник на Windows
	# не запустить, но выбор архива, имён файлов и сравнение путей проверить надо
	update.win_id = "winid"
	update.win_size = 111
	update.win_sha = "aa"
	update.linux_id = "linid"
	update.linux_size = 222
	update.linux_sha = "bb"
	var win_pack: Dictionary = update._own_pack()
	var plat_win: bool = String(win_pack.get("id", "")) == "winid" \
		and int(win_pack.get("size", 0)) == 111 and U._new_bin_name() == "Svyazka.new.exe" \
		and U._default_bin_name() == "Svyazka.exe"
	U.os_override = "Linux"
	var lin_pack: Dictionary = update._own_pack()
	var plat_lin: bool = String(lin_pack.get("id", "")) == "linid" \
		and int(lin_pack.get("size", 0)) == 222 and String(lin_pack.get("sha", "")) == "bb" \
		and U._new_bin_name() == "Svyazka.new" and U._default_bin_name() == "Svyazka.x86_64" \
		and U._is_binary_name("Svyazka.x86_64", "Svyazka.x86_64") \
		and not U._same_path("/home/Я/Svyazka.x86_64", "/home/я/Svyazka.x86_64")
	U.os_override = "Windows"
	var plat_paths: bool = U.is_windows() \
		and U._same_path("C:\\Игры\\Svyazka.exe", "c:/игры/svyazka.exe")
	U.os_override = ""
	print("TEST: платформа win=", plat_win, " linux=", plat_lin, " пути=", plat_paths,
		" expect true/true/true")

	print("SELFTEST DONE")
	_quit_game()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _smoke_sequence() -> void:
	print("SMOKE: start")
	start_run()
	_begin_battle()
	await get_tree().create_timer(0.6).timeout
	for p in players:
		spawn_bullet(p.index, p.global_position + Vector2.UP * 30.0, Vector2.UP)
	await get_tree().create_timer(0.5).timeout
	damage(2, "test")
	battle_elapsed = 26.0
	await get_tree().create_timer(0.4).timeout
	print("SMOKE: hp=", hp, " players=", players.size(), " enemies=", enemies.size(), " state=", state)
	battle_elapsed = BATTLE_LENGTH - 0.2
	await get_tree().create_timer(0.8).timeout
	print("SMOKE: after battle state=", state, " radio_q=", radio_queue.size())
	var guard := 0
	while state != M_LETTER and guard < 60:
		guard += 1
		await get_tree().create_timer(0.5).timeout
	print("SMOKE: letter state=", state, " done=", hud.letter_done)
	hud.skip_letter()
	print("SMOKE: letter_skipped done=", hud.letter_done)
	_show_final()
	print("SMOKE: final state=", state)
	start_run()
	damage(9, "test")
	damage(1, "test")
	print("SMOKE: down state=", state, " hp=", hp, " лежит=", down_index)
	down_t = 0.01
	await get_tree().create_timer(0.3).timeout
	print("SMOKE: defeat state=", state, " hp=", hp)
	await get_tree().create_timer(0.4).timeout
	print("SMOKE OK")
	_quit_game()


## Отладка: один кадр боя с прямоугольниками стен поверх мешков.
func _walls_shot() -> void:
	await _wait_frames(12)
	start_run()
	await _wait_frames(4)
	_begin_battle()
	for i in players.size():
		players[i].global_position = Vector2(300.0 + float(i) * 42.0, 560.0)
	await _wait_frames(8)
	await _save_shot("_walls_debug.png")
	print("SHOT-WALLS DONE")
	_quit_game()


func _shot_sequence() -> void:
	await _wait_frames(25)
	_to_menu()
	await _wait_frames(6)
	await _save_shot("01_menu.png")

	state = M_SETTINGS
	hud.set_mode(M_SETTINGS)
	hud.set_settings(vol_master, vol_sfx, vol_music, fullscreen, show_net_line)
	_refresh_update_hud()
	await _wait_frames(4)
	await _save_shot("01b_settings.png")

	# как выглядит настройки, когда в облаке лежит новая версия идёт загрузка
	update.latest = "0.6.0"
	update.notes = "новый босс и правки"
	update.state = "available"
	update.status = "ДОСТУПНА 0.6.0 · НОВЫЙ БОСС И ПРАВКИ"
	_refresh_update_hud()
	await _wait_frames(3)
	await _save_shot("01c_update.png")

	update.state = "downloading"
	update.set_process(false)  # чтобы _process не перебил демонстрационные числа
	update.progress = 0.42
	update.status = "СКАЧИВАЕМ 42% · 15.4 ИЗ 36.6 МБ"
	_refresh_update_hud()
	await _wait_frames(3)
	await _save_shot("01d_update_progress.png")
	update.set_process(true)
	update.state = "idle"
	update.status = ""
	update.progress = 0.0
	_refresh_update_hud()

	state = M_HUB
	hud.set_mode(M_HUB)
	await _wait_frames(4)
	await _save_shot("02_hub.png")

	state = M_CONNECT
	hud.set_mode(M_CONNECT)
	await _wait_frames(4)
	await _save_shot("03_connect.png")

	host_game()
	await _wait_frames(4)
	# для картинки: в комнате трое (третий слот пустует), все в живых позах
	slot_peer[1] = 9901
	slot_peer[2] = 9902
	slot_nick[1] = "СНЕЖОК"
	slot_nick[2] = "КУКА"
	slot_ready[1] = true
	_refresh_lobby()
	if players.size() >= 3:
		players[0].global_position = Vector2(560.0, 300.0)
		players[0].aim_dir = Vector2.RIGHT
		players[1].global_position = Vector2(742.0, 334.0)
		players[1].aim_dir = Vector2.LEFT
		players[2].global_position = Vector2(486.0, 470.0)
		players[2].aim_dir = Vector2.UP
	await _wait_frames(8)
	await _save_shot("04_lobby.png")
	leave_net()

	start_run()
	await _wait_frames(4)
	for i in players.size():
		players[i].global_position = MARKER_POS + Vector2(-96.0 + float(i) * 64.0, 168.0 + float(i % 2) * 10.0)
	current_objective = "ДОЙТИ ДО СТАРОЙ ВЕРЁВКИ — ВСЕЙ СВЯЗКОЙ"
	hud.set_objective(current_objective)
	_say(Lore.PROLOGUE)
	await get_tree().create_timer(0.8).timeout
	await _save_shot("05_prologue.png")

	_begin_battle()
	hud.set_timer(61.0)
	current_wave = "ВОЛНА 2 / 3"
	hud.set_wave(current_wave)
	var spots := [Vector2(430.0, 330.0), Vector2(640.0, 290.0), Vector2(850.0, 350.0), Vector2(300.0, 470.0), Vector2(990.0, 430.0)]
	var kinds := ["walker", "shooter", "runner", "brute", "diver"]
	for i in spots.size():
		_spawn_enemy(kinds[i], spots[i])
	for en in enemies:
		if is_instance_valid(en):
			en.spawn_t = 0.0
	_spawn_loot("medkit", Vector2(520.0, 436.0))
	_spawn_loot("ammo", Vector2(700.0, 430.0))
	_spawn_loot("letter", Vector2(608.0, 470.0))
	arena.add_corpse(Vector2(560.0, 400.0), Vector2.RIGHT)
	arena.add_corpse(Vector2(780.0, 430.0), Vector2.LEFT)
	damage(3, "shot")
	# бегун на рывке: кольцо неуязвимости и линия замаха
	for en in enemies:
		if is_instance_valid(en) and String(en.kind) == "runner":
			en.global_position = players[0].global_position + Vector2(255.0, -46.0)
			en.rush_state = "rush"
			en.rush_t = 0.6
			en.rush_dir = (players[0].global_position - en.global_position).normalized()
			en.invuln_t = 0.6
	await get_tree().create_timer(0.18).timeout
	await _save_shot("06c_rush.png")
	await get_tree().create_timer(1.1).timeout
	for p in players:
		spawn_bullet(p.index, p.global_position + p.aim_dir * 26.0, p.aim_dir)
	await _wait_frames(6)
	await _save_shot("06_battle.png")

	# нож: красная полоска и подсказка «кто-то может остаться»
	hp = 2
	hud.set_hp(hp, max_hp)
	await _wait_frames(4)
	await _save_shot("06f_knife.png")
	hp = 8
	hud.set_hp(hp, max_hp)
	await _wait_frames(2)

	# как выглядит потеря связи — рисуем без реальной сети
	var saved_net := net_mode
	net_mode = "client"
	net_started = true
	net_ping_t = 30.0
	snap_gap = 3.4
	net_loss = 0.31
	net_rtt = 140.0
	_tick_net_health(0.0)
	await _wait_frames(3)
	await _save_shot("06d_net_lost.png")
	snap_gap = 7.5
	_tick_net_health(0.0)
	await _wait_frames(3)
	await _save_shot("06e_net_dead.png")
	net_mode = saved_net
	net_started = false
	snap_gap = 0.0
	net_loss = 0.0
	net_warn = 0
	hud.set_net_status("", 0)
	hud.set_net_alert("", "", 0)
	await _wait_frames(2)

	# пауза с сохранением
	_pause_game()
	await _wait_frames(4)
	await _save_shot("06b_pause.png")
	_resume_game()
	await _wait_frames(2)

	# главарь в конце главы: показываем телеграф залпа и сам залп
	hp = max_hp
	hud.set_hp(hp, max_hp)
	_spawn_boss(46, "ГЛАВАРЬ · ГЛАВА 1")
	await get_tree().create_timer(0.3).timeout
	boss.atk_kind = "volley"
	boss.atk_state = "telegraph"
	boss.atk_timer = 0.8
	boss.safe_half = 0.45
	# проход смещён от отряда: так он и выглядит в игре
	boss.safe_angle = (squad_center() - boss.global_position).angle() + 0.6
	await get_tree().create_timer(0.3).timeout
	await _save_shot("07_boss.png")
	boss._fire_volley()
	await get_tree().create_timer(0.35).timeout
	await _save_shot("07b_volley.png")
	boss.atk_state = "idle"

	# навесной залп: метки под бойцами (стены его не останавливают)
	hp = 8
	hud.set_hp(hp, max_hp)
	for pl in players:
		pl.invuln = 3.0  # в демонстрации не умираем, показываем только метки
	for i in 3:
		if i < players.size():
			add_strike(players[i].global_position, 1.1, 72.0)
	await get_tree().create_timer(0.5).timeout
	await _save_shot("07c_mortar.png")
	strikes.clear()
	for pl in players:
		pl.invuln = 0.0

	# верхолаз лезет через мешки
	var hill = EnemyScript.new()
	hill.squad = self
	hill.kind = "climber"
	enemy_node.add_child(hill)
	hill.global_position = Vector2(330.0, 158.0)
	hill.spawn_t = 0.0
	hill.climb_state = "climb"
	hill.climb_t = 2.0
	hill.climb_from = hill.global_position
	hill.collision_mask = 0
	enemies.append(hill)
	await get_tree().create_timer(0.35).timeout
	await _save_shot("07d_climb.png")
	hill.queue_free()
	enemies.erase(hill)

	# глава 2: «Солнце», кольца-эхо и затмение
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	chapter = 2
	boss_spawned = false
	_spawn_boss(54, "СОЛНЦЕ · ГЛАВА 2", "boss_ray")
	await _frames(2)
	boss.global_position = Vector2(640.0, 470.0)
	boss.spawn_t = 0.0
	hp = max_hp
	hud.set_hp(hp, max_hp)
	rope_broken_t = 0.0
	for pl in players:
		pl.invuln = 60.0  # в демонстрации не падаем: показываем только веер
	boss._begin_fan()
	await get_tree().create_timer(0.7).timeout
	await _save_shot("08b_ray_aim.png")
	await get_tree().create_timer(1.5).timeout
	await _save_shot("08b_ray_fan.png")
	hp = max_hp
	hud.set_hp(hp, max_hp)
	boss.hp = int(boss.max_hp / 2)
	boss._begin_rings(true)
	await get_tree().create_timer(1.8).timeout
	await _save_shot("08c_eclipse.png")
	for pl in players:
		pl.invuln = 0.0
	rings.clear()
	beams.clear()
	chapter = 1
	await get_tree().create_timer(0.2).timeout

	# роли отряда: приказ сержанта, мины сапёра, падение и подъём, бинокль
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	rope_broken_t = 0.0
	for i in players.size():
		players[i].invuln = 6.0
		players[i].global_position = Vector2(600.0 + float(i) * 40.0, 470.0)
	await _frames(2)
	order_cd = 0.0
	place_order(0)
	for i in 3:
		var mob = EnemyScript.new()
		mob.squad = self
		mob.kind = "walker"
		enemy_node.add_child(mob)
		mob.global_position = Vector2(500.0 + float(i) * 150.0, 320.0)
		mob.spawn_t = 0.0
		enemies.append(mob)
	await get_tree().create_timer(0.55).timeout
	await _save_shot("13a_order.png")

	mines.clear()
	players[1].global_position = Vector2(510.0, 545.0)
	place_mine(1)
	players[1].global_position = Vector2(770.0, 545.0)
	place_mine(1)
	players[1].global_position = Vector2(640.0, 470.0)
	await get_tree().create_timer(0.62).timeout
	await _save_shot("13b_mine.png")

	rope_broken_t = 0.0
	hp = 1
	hud.set_hp(hp, max_hp)
	damage(1, "shot", 0)
	await _frames(2)
	var fallen_shot = player_at(down_index)
	players[2].global_position = fallen_shot.global_position + Vector2(230.0, 0.0)
	await get_tree().create_timer(1.5).timeout
	players[2].global_position = fallen_shot.global_position + Vector2(56.0, 0.0)
	debug_hold = true
	await get_tree().create_timer(0.7).timeout
	await _save_shot("13c_down.png")
	debug_hold = false

	debug_scout = true
	await get_tree().create_timer(0.45).timeout
	await _save_shot("13d_scout.png")
	debug_scout = false
	down_index = -1
	down_t = 0.0
	for pl in players:
		pl.downed = false
	hp = max_hp
	hud.set_hp(hp, max_hp)
	mines.clear()

	# глава 3: ночь, фонари, «язык» под конвоем
	start_run(-1, "story")
	_begin_battle()
	await _frames(3)
	_start_chapter_three()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	for i in players.size():
		players[i].global_position = Vector2(560.0 + float(i) * 52.0, 470.0)
		# конусы в разные стороны: видно, что свет у каждого свой
		players[i].aim_dir = Vector2.from_angle(-PI * 0.5 + float(i - 1) * 0.45)
		players[i].invuln = 9.0
	await _frames(2)
	for i in 2:
		_spawn_enemy("walker", Vector2(360.0 + float(i) * 130.0, 300.0))
	for i in 2:
		_spawn_enemy("shooter", Vector2(760.0 + float(i) * 96.0, 246.0))
	await get_tree().create_timer(0.95).timeout
	await _save_shot("14a_night.png")

	_spawn_officer()
	await _frames(2)
	if captive_enemy != null and is_instance_valid(captive_enemy):
		captive_enemy.global_position = Vector2(640.0, 400.0)
		captive_enemy.spawn_t = 0.0
		on_officer_surrenders(captive_enemy)
		captive_enemy.captive_speed = CAPTIVE_WALK
	await get_tree().create_timer(0.6).timeout
	await _save_shot("14b_captive.png")
	_set_night(false)

	# глава 4: вода, отход и раненый, которого несут двое
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_four()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	for i in players.size():
		players[i].global_position = Vector2(520.0 + float(i) * 60.0, 470.0)
		players[i].aim_dir = Vector2.UP
		players[i].invuln = 9.0
	for i in 2:
		_spawn_enemy("walker", Vector2(420.0 + float(i) * 320.0, 300.0))
	await get_tree().create_timer(0.9).timeout
	await _save_shot("15a_water.png")

	rope_broken_t = 0.0
	enemies.clear()
	hp = 1
	hud.set_hp(hp, max_hp)
	damage(1, "shot", 1)
	await _frames(3)
	players[0].global_position = player_at(1).global_position + Vector2(46.0, 0.0)
	players[2].global_position = player_at(1).global_position + Vector2(-46.0, 6.0)
	players[3].global_position = player_at(1).global_position + Vector2(0.0, -58.0)
	await get_tree().create_timer(0.55).timeout
	await _save_shot("15b_carry.png")
	chapter4_lost = false
	chapter4_brought = false
	wounded_index = -1
	carry_ids = []
	hp = max_hp
	hud.set_hp(hp, max_hp)

	# глава 5: минное поле и миномётный залп
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_five()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	for i in players.size():
		players[i].global_position = Vector2(420.0 + float(i) * 66.0, 560.0)
		players[i].aim_dir = Vector2.UP
		players[i].invuln = 9.0
	_begin_field()
	enemy_mines = [
		{"pos": Vector2(372.0, 424.0), "seen": true, "show": true},
		{"pos": Vector2(520.0, 380.0), "seen": true, "show": true},
		{"pos": Vector2(700.0, 402.0), "seen": true, "show": true},
		{"pos": Vector2(858.0, 360.0), "seen": true, "show": true},
	]
	await get_tree().create_timer(0.5).timeout
	await _save_shot("16a_field.png")

	for i in 3:
		add_strike(Vector2(430.0 + float(i) * 220.0, 512.0), 1.05 + float(i) * 0.3, 64.0)
	await get_tree().create_timer(0.4).timeout
	await _save_shot("16b_mortar.png")
	strikes.clear()
	field_on = false
	enemy_mines.clear()

	# глава 6: вал и бар, где одно сердце уже погасло
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_six()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	for i in players.size():
		players[i].global_position = Vector2(556.0 + float(i) * 56.0, 520.0)
		players[i].aim_dir = Vector2.UP
		players[i].invuln = 9.0
	for i in 8:
		_spawn_enemy("walker", Vector2(300.0 + float(i % 4) * 220.0, 250.0 + float(i / 4) * 96.0))
	for i in 2:
		_spawn_enemy("brute", Vector2(470.0 + float(i) * 340.0, 188.0))
	await get_tree().create_timer(0.9).timeout
	await _save_shot("17a_surge.png")

	fallen_slots = [1]
	stats["knife"] = 1
	_start_bar()
	await get_tree().create_timer(0.4).timeout
	await _save_shot("17b_bar.png")
	_to_menu()
	await _frames(3)

	# глава 7: приказ, открытый проход и финал из писем
	start_run(-1, "story")
	_begin_battle()
	_start_chapter_seven()
	await _frames(3)
	hp = max_hp
	hud.set_hp(hp, max_hp)
	for i in players.size():
		players[i].global_position = Vector2(556.0 + float(i) * 56.0, 486.0)
		players[i].aim_dir = Vector2.UP
		players[i].invuln = 9.0
	for i in 6:
		_spawn_enemy("walker", Vector2(300.0 + float(i % 3) * 300.0, 246.0 + float(i / 3) * 92.0))
	battle_elapsed = EXIT_AT
	await get_tree().create_timer(0.85).timeout
	await _save_shot("18a_shift.png")

	ending = "knife"
	sacrificed_name = "САПЁР КЕР"
	letters = 3
	fallen_slots = [1]
	_show_final()
	await get_tree().create_timer(0.4).timeout
	await _save_shot("18b_final_knife.png")
	_to_menu()
	await _frames(3)

	# выживание
	start_run(-1, "survival")
	await get_tree().create_timer(1.7).timeout
	for en in enemies:
		if is_instance_valid(en):
			en.spawn_t = 0.0
	_say_priority(Lore.FF_LINES)
	await get_tree().create_timer(0.5).timeout
	await _save_shot("08_survival.png")

	_say_priority(Lore.FF_LINES)
	await get_tree().create_timer(0.5).timeout
	await _save_shot("09_radio.png")

	hud.show_letter(Lore.LETTER_TITLE, Lore.LETTER_BODY, _stats_line() + "\n" + Lore.LETTER_FOOTER)
	hud.set_mode(M_LETTER)
	state = M_LETTER
	hud.skip_letter()
	await get_tree().create_timer(0.3).timeout
	await _save_shot("10_letter.png")

	hud.set_can_retry(true)
	hud.show_card(Lore.FINAL_TITLE, Lore.FINAL_SUB, Lore.FINAL_HINT, false)
	hud.set_mode(M_FINAL)
	state = M_FINAL
	await get_tree().create_timer(0.3).timeout
	await _save_shot("11_final.png")

	hud.set_can_retry(true)
	hud.show_card(Lore.DEFEAT_TITLE, Lore.DEFEAT_SUB + "\n\n" + _stats_line(), Lore.DEFEAT_HINT, true)
	hud.set_mode(M_DEFEAT)
	state = M_DEFEAT
	await get_tree().create_timer(0.3).timeout
	await _save_shot("12_defeat.png")
	_quit_game()


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save_shot(rel: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir + "/" + rel)
	print("SHOT ", rel, " ", img.get_size())
