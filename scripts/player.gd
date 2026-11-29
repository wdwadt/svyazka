extends CharacterBody2D
## Боец связки. Три режима управления:
##   local      — своя клавиатура (локальный кооп)
##   net_remote — хост крутит бойца по вводу, пришедшему от клиента
##   replica    — клиент только рисует то, что прислал хост
##
## Роль (role_id) даёт одну кнопку: приказ, мина, подъём или бинокль.

const SPEED := 196.0
const ACCEL := 20.0
const FIRE_COOLDOWN := 0.27
const RADIUS := 16.0

var index := 0
var squad = null
var color := Color.WHITE
var role := ""
var role_id := 0
var move_keys: Array = [KEY_W, KEY_A, KEY_S, KEY_D]
var fire_key: int = KEY_E
var ability_key: int = KEY_Z
var pad := -1              # id геймпада (−1 — играем с клавиатуры)

var ctl := "local"
var net_move := Vector2.ZERO
var net_fire := false
var net_hold := false     # медик с клиента держит клавишу подъёма
var net_pos := Vector2.ZERO
var net_aim := Vector2.UP
var has_net := false
var net_buf: Array = []      # [{t, p, a}] — последние снапшоты, рендер идёт с задержкой

const NET_DELAY := 0.09      # на столько отстаём от хоста: это и есть сглаживание

var aim_dir := Vector2.UP
var cooldown := 0.0
var muzzle := 0.0
var hurt_flash := 0.0
var invuln := 0.0
var ff_guard := 0.0
var rope_pull := Vector2.ZERO
var knock := Vector2.ZERO
var walk := 0.0
var input_enabled := false

var downed := false       # лежит на нуле сердец, ждёт медика
var pulse_t := 0.0        # красный пульс после подъёма
var lantern: PointLight2D = null      # конус фонаря (ночь, глава 3)
var lantern_glow: PointLight2D = null


func setup(p_index: int, p_color: Color, p_role: String, p_move: Array, p_fire: int, p_squad) -> void:
	index = p_index
	color = p_color
	role = p_role
	move_keys = p_move
	fire_key = p_fire
	squad = p_squad


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	add_to_group("players")
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = RADIUS
	cs.shape = sh
	add_child(cs)
	queue_redraw()


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	muzzle = maxf(0.0, muzzle - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	invuln = maxf(0.0, invuln - delta)
	ff_guard = maxf(0.0, ff_guard - delta)
	pulse_t = maxf(0.0, pulse_t - delta)

	# лежачий не двигается и не стреляет: его дело — ждать медика
	if downed:
		velocity = velocity.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		_fix_walls()
		queue_redraw()
		return

	if ctl == "replica":
		_tick_replica(delta)
		queue_redraw()
		return

	var dir := Vector2.ZERO
	var fire := false
	if ctl == "net_remote":
		dir = net_move
		fire = net_fire and input_enabled
	elif input_enabled:
		if Input.is_physical_key_pressed(move_keys[0]):
			dir.y -= 1.0
		if Input.is_physical_key_pressed(move_keys[2]):
			dir.y += 1.0
		if Input.is_physical_key_pressed(move_keys[1]):
			dir.x -= 1.0
		if Input.is_physical_key_pressed(move_keys[3]):
			dir.x += 1.0
		fire = Input.is_physical_key_pressed(fire_key)

	if dir.length_squared() > 0.0:
		dir = dir.normalized()
		aim_dir = dir
		var walk_before := walk
		walk += delta * 11.0
		# шаг на каждый полупериод походки: слышно, что отряд идёт
		if squad != null and ctl != "replica" \
				and int(walk_before / PI) != int(walk / PI):
			squad.play_sfx("step")

	var move_speed: float = SPEED
	if squad != null:
		move_speed = squad.player_speed(index)
	var wish: Vector2 = dir * move_speed
	if squad != null:
		wish = squad.rope_constrain(index, wish)
		wish += rope_pull * 0.22
	wish += knock
	knock = knock.lerp(Vector2.ZERO, clampf(delta * 6.0, 0.0, 1.0))
	velocity = velocity.lerp(wish, clampf(ACCEL * delta, 0.0, 1.0))
	move_and_slide()
	_fix_walls()

	if fire and cooldown <= 0.0:
		_shoot()
	queue_redraw()


## Хост прислал снапшот: кладём в буфер, а не гоняемся за ним напрямую.
func net_push(pos: Vector2, aim: Vector2) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	net_buf.append({"t": now, "p": pos, "a": aim})
	while net_buf.size() > 10:
		net_buf.pop_front()
	has_net = true


## Линейная интерполяция между двумя снапшотами: движение ровное и без дёрганья.
func _tick_replica(delta: float) -> void:
	if net_buf.is_empty():
		return
	if net_buf.size() == 1:
		global_position = net_buf[0]["p"]
		return
	var rt: float = Time.get_ticks_msec() * 0.001 - NET_DELAY
	var a: Dictionary = net_buf[net_buf.size() - 2]
	var b: Dictionary = net_buf[net_buf.size() - 1]
	for i in range(net_buf.size() - 1):
		if float(net_buf[i]["t"]) <= rt and float(net_buf[i + 1]["t"]) >= rt:
			a = net_buf[i]
			b = net_buf[i + 1]
			break
	var span: float = maxf(0.001, float(b["t"]) - float(a["t"]))
	var k: float = clampf((rt - float(a["t"])) / span, 0.0, 1.0)
	var target: Vector2 = (a["p"] as Vector2).lerp(b["p"], k)
	if global_position.distance_to(target) > 0.08:
		walk += delta * 11.0
	global_position = target
	var aim_t: Vector2 = (a["a"] as Vector2).lerp(b["a"], k)
	if aim_t.length() > 0.01:
		aim_dir = aim_t.normalized()
	_fix_walls()


## Гарантия «боец не в мешках»: физика обычно справляется, но реплика ставит
## позицию из снапшота напрямую, а отброс и переноска могут перетереть её.
func _fix_walls() -> void:
	if squad != null and squad.has_method("fix_walls"):
		global_position = squad.fix_walls(global_position, RADIUS)


func _shoot() -> void:
	# руки заняты: пока поднимаешь своего, стрелять нечем
	if squad != null and not squad.can_shoot(index):
		return
	cooldown = squad.fire_cooldown(index) if squad != null else FIRE_COOLDOWN
	muzzle = 0.07
	if squad != null:
		squad.spawn_bullet(index, global_position + aim_dir * 24.0, aim_dir)


func _draw() -> void:
	if downed:
		_draw_down()
		return
	var bob := sin(walk) * 1.2

	# тень
	draw_set_transform(Vector2(0.0, 9.0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 14.0, Color(0.0, 0.0, 0.0, 0.42))
	draw_set_transform(Vector2.ZERO)

	# цветное кольцо у ног — чтобы своих было видно мгновенно
	draw_arc(Vector2(0.0, 9.0), 19.0, 0.0, TAU, 22, Color(color.r, color.g, color.b, 0.22), 2.0)

	# тело
	draw_circle(Vector2(0.0, bob), RADIUS, Color(0.185, 0.18, 0.185))
	draw_arc(Vector2(0.0, bob), RADIUS - 0.5, 0.0, TAU, 28, color.darkened(0.3), 2.0)
	draw_arc(Vector2(0.0, bob), RADIUS - 1.0, PI * 1.12, PI * 1.88, 14, Color(0.88, 0.85, 0.74, 0.4), 2.0)

	# цветной акцент — полоса на шинели
	draw_rect(Rect2(-4.0, 2.0 + bob, 8.0, 7.0), color.darkened(0.1))

	# каска
	draw_arc(Vector2(0.0, bob - 1.0), RADIUS + 1.0, PI * 1.02, TAU - 0.02, 18, color, 4.0)
	draw_line(Vector2(-RADIUS - 1.0, bob - 1.0), Vector2(RADIUS + 1.0, bob - 1.0), color.darkened(0.25), 2.0)

	# ствол: у того, кто поднимает своего, он опущен в землю
	var raising: bool = squad != null and squad.raising_now(index)
	var gun_dir: Vector2 = aim_dir.rotated(PI * 0.42) if raising else aim_dir
	var gun: Vector2 = gun_dir * (14.0 if raising else 26.0)
	draw_line(aim_dir * 9.0 + Vector2(0.0, bob), gun + Vector2(0.0, bob), Color(0.22, 0.22, 0.24), 3.0)
	if muzzle > 0.0 and not raising:
		draw_circle(gun + Vector2(0.0, bob), 7.0, Color(1.0, 0.88, 0.55, 0.85))
		draw_circle(gun + Vector2(0.0, bob), 3.0, Color(1.0, 0.98, 0.8))

	# очки по цвету
	var side := aim_dir.orthogonal()
	draw_circle(aim_dir * 6.0 + side * 3.0 + Vector2(0.0, bob), 1.8, color.lightened(0.55))
	draw_circle(aim_dir * 6.0 - side * 3.0 + Vector2(0.0, bob), 1.8, color.lightened(0.55))

	if hurt_flash > 0.0:
		draw_circle(Vector2(0.0, bob), RADIUS + 2.0, Color(1.0, 0.25, 0.2, 0.35 * hurt_flash))
	if invuln > 0.0:
		draw_arc(Vector2(0.0, bob), RADIUS + 5.0, 0.0, TAU, 24, Color(1.0, 0.9, 0.85, 0.25), 1.0)

	# после подъёма пять секунд горит красный пульс: видно, кого только что спасли
	if pulse_t > 0.0:
		var pa: float = clampf(pulse_t / 5.0, 0.0, 1.0)
		var beat := 0.55 + 0.45 * sin(pulse_t * 9.0)
		draw_arc(Vector2(0.0, bob), RADIUS + 6.0, 0.0, TAU, 26,
			Color(0.98, 0.30, 0.24, 0.55 * pa * beat), 2.5)
		draw_circle(Vector2(0.0, bob), RADIUS + 1.0, Color(0.98, 0.26, 0.22, 0.07 * pa))

	_draw_role(Vector2(0.0, 24.0))
	if squad != null:
		_draw_ability(bob)

	# нож: когда полоска красная, вокруг всех бойцов тлеет красный ободок,
	# а у того, кто зажал клавишу, растёт кольцо-таймер
	if squad != null:
		if squad.knife_held_by(index):
			var k: float = squad.knife_hold_ratio()
			draw_arc(Vector2(0.0, bob), RADIUS + 10.0, -PI * 0.5, -PI * 0.5 + TAU * k, 28,
				Color(0.98, 0.42, 0.22, 0.95), 3.0)
		elif squad.knife_ready_now():
			var pulse := 0.45 + 0.35 * sin(squad.get_knife_time() * 4.0)
			draw_arc(Vector2(0.0, bob), RADIUS + 8.0, 0.0, TAU, 24,
				Color(0.92, 0.32, 0.22, 0.22 * pulse), 1.5)


## Лежачий боец: тело плашмя, лужа и красный крест над ним.
func _draw_down() -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 18.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(3.0, 5.0), 14.0, Color(0.30, 0.06, 0.05, 0.40))
	draw_set_transform(Vector2.ZERO, PI * 0.5, Vector2(1.0, 0.54))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.17, 0.165, 0.17))
	draw_arc(Vector2.ZERO, RADIUS - 0.5, 0.0, TAU, 26, color.darkened(0.38), 2.0)
	draw_set_transform(Vector2.ZERO)
	var c := Vector2(0.0, -28.0 - pulse * 4.0)
	draw_line(c + Vector2(-6.0, 0.0), c + Vector2(6.0, 0.0), Color(0.95, 0.33, 0.26, 0.95), 3.0)
	draw_line(c + Vector2(0.0, -6.0), c + Vector2(0.0, 6.0), Color(0.95, 0.33, 0.26, 0.95), 3.0)


## Значок роли у ног: шеврон, мина, крест, бинокль.
func _draw_role(at: Vector2) -> void:
	var col := color.lightened(0.18)
	col.a = 0.8
	match role_id:
		0:
			draw_line(at + Vector2(-4.5, 2.5), at + Vector2(0.0, -2.5), col, 2.0)
			draw_line(at + Vector2(4.5, 2.5), at + Vector2(0.0, -2.5), col, 2.0)
		1:
			draw_circle(at, 3.4, col)
			draw_arc(at, 5.4, 0.0, TAU, 14, col, 1.0)
		2:
			draw_line(at + Vector2(-3.6, 0.0), at + Vector2(3.6, 0.0), col, 2.0)
			draw_line(at + Vector2(0.0, -3.6), at + Vector2(0.0, 3.6), col, 2.0)
		3:
			draw_circle(at + Vector2(-3.2, 0.0), 2.9, col)
			draw_circle(at + Vector2(3.2, 0.0), 2.9, col)


## Готовность роли под ногами: кольцо перезарядки приказа, кольцо установки
## мины и точки мин, кольцо подъёма у медика.
func _draw_ability(bob: float) -> void:
	match role_id:
		0:
			var k: float = squad.order_ready()
			if k < 1.0:
				draw_arc(Vector2(0.0, bob), RADIUS + 16.0, -PI * 0.5,
					-PI * 0.5 + TAU * k, 26, Color(0.96, 0.80, 0.30, 0.40), 2.0)
			elif squad.order_t > 0.0:
				draw_arc(Vector2(0.0, bob), RADIUS + 16.0, 0.0, TAU, 26,
					Color(0.96, 0.84, 0.36, 0.32), 1.5)
		1:
			if squad.mine_held_by(index):
				draw_arc(Vector2(0.0, bob), RADIUS + 11.0, -PI * 0.5,
					-PI * 0.5 + TAU * squad.mine_hold_ratio(), 26,
					Color(0.55, 0.86, 0.96, 0.95), 3.0)
			for i in 2:
				var c := Vector2(-7.0 + float(i) * 14.0, 32.0)
				if i < squad.mines.size():
					draw_circle(c, 2.6, Color(0.55, 0.86, 0.96, 0.9))
				else:
					draw_arc(c, 2.6, 0.0, TAU, 10, Color(0.55, 0.86, 0.96, 0.30), 1.0)
		2:
			if squad.raise_hold > 0.0:
				draw_arc(Vector2(0.0, bob), RADIUS + 11.0, -PI * 0.5,
					-PI * 0.5 + TAU * squad.raise_hold_ratio(), 26,
					Color(0.95, 0.45, 0.40, 0.95), 3.0)