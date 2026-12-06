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

## Лежит на нуле сердец, ждёт медика. Сеттер сам убирает коллизию:
## по лежачему не должны попадать пули и молоты, иначе враги «бьют труп».
var downed := false:
	set(value):
		downed = value
		if value:
			knock = Vector2.ZERO
			velocity = Vector2.ZERO
		if is_inside_tree():
			collision_layer = 0 if value else 2
		queue_redraw()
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

	# на клиенте лежачая реплика всё равно едет по снапшотам (глава 4: тело тащат)
	if ctl == "replica":
		_tick_replica(delta)
		if downed:
			velocity = Vector2.ZERO
			_fix_walls()
		queue_redraw()
		return

	# лежачий не двигается и не стреляет: его дело — ждать медика
	if downed:
		velocity = velocity.lerp(Vector2.ZERO, clampf(delta * 8.0, 0.0, 1.0))
		_fix_walls()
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

	# силуэт сверху: корпус и каска повёрнуты по направлению взгляда
	var raising: bool = squad != null and squad.raising_now(index)
	var ang: float = aim_dir.angle() if aim_dir.length() > 0.05 else PI * 0.5
	draw_set_transform(Vector2(0.0, bob), ang)
	_draw_silhouette()
	draw_set_transform(Vector2.ZERO)
	# винтовка рисуется отдельно: при подъёме опущена в землю
	var gun_ang: float = ang + (PI * 0.42 if raising else 0.0)
	draw_set_transform(Vector2(0.0, bob), gun_ang)
	draw_line(Vector2(7.0, 0.0), Vector2(27.0, 0.0), Color(0.12, 0.12, 0.14), 3.2)
	draw_rect(Rect2(24.0, -2.2, 8.0, 4.4), Color(0.17, 0.17, 0.19))
	draw_line(Vector2(2.0, 0.0), Vector2(10.0, 0.0), Color(0.45, 0.32, 0.19), 4.2)
	draw_set_transform(Vector2.ZERO)
	if muzzle > 0.0 and not raising:
		var muzzle_pos: Vector2 = Vector2(0.0, bob) + Vector2.from_angle(gun_ang) * 33.0
		draw_circle(muzzle_pos, 7.0, Color(1.0, 0.88, 0.55, 0.85))
		draw_circle(muzzle_pos, 3.0, Color(1.0, 0.98, 0.8))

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


## Силуэт бойца сверху. Локальные координаты: +X — направление взгляда.
## Роль читается без цвета: фуражка, ранец с миной, белая сумка, бинокль.
func _draw_silhouette() -> void:
	var uni := Color(0.345, 0.33, 0.27)
	var uni_d := Color(0.20, 0.195, 0.165)
	var uni_l := Color(0.53, 0.50, 0.405)
	var helm := Color(0.29, 0.28, 0.24)
	var helm_l := Color(0.62, 0.59, 0.48)
	var pack := Color(0.25, 0.245, 0.20)
	# ноги
	draw_circle(Vector2(-14.0, -6.5), 3.4, uni_d)
	draw_circle(Vector2(-14.0, 6.5), 3.4, uni_d)
	# корпус-капсула и свет сверху-слева
	draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.0, 1.0))
	draw_rect(Rect2(-20.0, -14.0, 30.0, 28.0), Color(0.05, 0.048, 0.045))
	draw_circle(Vector2(-20.0, 0.0), 14.0, Color(0.05, 0.048, 0.045))
	draw_circle(Vector2(10.0, 0.0), 14.0, Color(0.05, 0.048, 0.045))
	draw_rect(Rect2(-18.0, -12.0, 26.0, 24.0), uni)
	draw_circle(Vector2(-18.0, 0.0), 12.0, uni)
	draw_circle(Vector2(8.0, 0.0), 12.0, uni)
	draw_arc(Vector2.ZERO, 14.6, PI * 1.02, PI * 1.56, 14, uni_l, 2.4)
	# скатка за спиной
	draw_rect(Rect2(-25.0, -8.0, 8.0, 16.0), pack)
	draw_rect(Rect2(-25.0, -8.0, 2.0, 16.0), uni_l)
	# плечи и руки
	draw_circle(Vector2(-2.0, -13.5), 6.2, uni)
	draw_circle(Vector2(-2.0, 13.5), 6.2, uni)
	draw_circle(Vector2(12.0, -8.0), 4.0, uni_l)
	draw_circle(Vector2(12.0, 8.0), 4.0, uni_l)
	# ремень цвета роли
	draw_line(Vector2(-6.0, -11.0), Vector2(8.0, 10.0), color, 2.4)
	# каска
	draw_circle(Vector2(9.0, 0.0), 10.0, helm)
	draw_arc(Vector2(9.0, 0.0), 9.2, PI * 1.02, PI * 1.88, 14, helm_l, 2.4)
	draw_line(Vector2(-1.0, -8.6), Vector2(-1.0, 8.6), uni_d, 1.6)
	match role_id:
		0:
			# фуражка с козырьком и погоны
			draw_colored_polygon(PackedVector2Array([Vector2(9.0, -10.0), Vector2(21.0, -6.0),
				Vector2(21.0, 6.0), Vector2(9.0, 10.0)]), helm)
			draw_line(Vector2(19.0, -6.5), Vector2(19.0, 6.5), Color(0.10, 0.10, 0.09), 2.2)
			draw_line(Vector2(21.0, -5.0), Vector2(26.0, -2.0), Color(0.10, 0.10, 0.09), 2.6)
			draw_rect(Rect2(9.0, -11.0, 12.0, 3.0), color)
			draw_rect(Rect2(-12.0, -17.0, 9.0, 3.0), color)
			draw_rect(Rect2(-12.0, 14.0, 9.0, 3.0), color)
		1:
			# ранец с миной и кусачками
			draw_rect(Rect2(-26.0, -9.0, 9.0, 18.0), Color(0.20, 0.20, 0.17))
			draw_rect(Rect2(-24.0, -4.0, 6.0, 8.0), Color(0.08, 0.08, 0.08))
			draw_circle(Vector2(-22.0, -14.0), 3.4, Color(0.10, 0.10, 0.10))
			draw_arc(Vector2(-22.0, -14.0), 4.8, PI * 0.15, PI * 0.85, 10, Color(0.40, 0.38, 0.28), 1.6)
		2:
			# белая сумка с крестом и повязка на руке
			draw_rect(Rect2(-14.0, 12.0, 17.0, 15.0), Color(0.84, 0.81, 0.72))
			draw_rect(Rect2(-14.0, 12.0, 17.0, 15.0), Color(0.47, 0.44, 0.36), false, 1.2)
			draw_line(Vector2(-9.0, 19.0), Vector2(-2.0, 19.0), Color(0.59, 0.14, 0.12), 2.4)
			draw_line(Vector2(-5.5, 15.5), Vector2(-5.5, 22.5), Color(0.59, 0.14, 0.12), 2.4)
			draw_rect(Rect2(-4.0, -14.5, 15.0, 3.2), Color(0.84, 0.81, 0.72))
		3:
			# бинокль на груди и пилотка
			draw_circle(Vector2(19.0, -4.0), 3.5, Color(0.09, 0.09, 0.10))
			draw_circle(Vector2(19.0, 4.0), 3.5, Color(0.09, 0.09, 0.10))
			draw_arc(Vector2(19.0, -4.0), 3.5, 0.0, TAU, 12, Color(0.55, 0.47, 0.29), 1.0)
			draw_arc(Vector2(19.0, 4.0), 3.5, 0.0, TAU, 12, Color(0.55, 0.47, 0.29), 1.0)
			draw_line(Vector2(19.0, -1.0), Vector2(19.0, 1.0), Color(0.10, 0.10, 0.10), 3.0)
			draw_rect(Rect2(1.0, -12.0, 12.0, 3.2), uni_l)


## Лежачий боец: тело плашмя, лужа и красный крест над ним.
func _draw_down() -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	draw_set_transform(Vector2(0.0, 6.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 18.0, Color(0.0, 0.0, 0.0, 0.45))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(3.0, 5.0), 15.0, Color(0.26, 0.05, 0.045, 0.38))
	# тело плашмя: вытянутый силуэт и откатившаяся каска
	var uni := Color(0.285, 0.27, 0.225)
	var uni_d := Color(0.16, 0.155, 0.13)
	draw_set_transform(Vector2(2.0, 2.0), PI * 0.5, Vector2(1.0, 0.62))
	draw_rect(Rect2(-20.0, -10.0, 34.0, 20.0), uni)
	draw_circle(Vector2(-20.0, 0.0), 10.0, uni)
	draw_circle(Vector2(14.0, 0.0), 10.0, uni)
	draw_circle(Vector2(-2.0, -11.0), 5.0, uni)
	draw_circle(Vector2(-2.0, 11.0), 5.0, uni)
	draw_line(Vector2(-8.0, -9.0), Vector2(8.0, 9.0), color, 2.2)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(-20.0, 13.0), 6.4, Color(0.235, 0.23, 0.20))
	draw_arc(Vector2(-20.0, 13.0), 5.8, PI * 1.02, PI * 1.72, 10, Color(0.45, 0.43, 0.35), 2.0)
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