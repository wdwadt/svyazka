extends CharacterBody2D
## Враги. Пять типов с разным поведением:
##   walker  — идёт напрямик, бьёт в упор
##   runner  — быстрый, ведёт цель на упреждение и рыскает
##   shooter — держит дистанцию 190–330 px, стреляет только с прямой видимостью
##   brute   — толстый и медленный, бьёт лапой по площади после замаха
##   diver   — прыгает рывком на 300 px
##   boss    — главарь: марш, подкрепления, залп с проходом или топот
##   boss_ray— «Солнце»: красное ядро, пули-лучи во все стороны
## ghost = копия на клиенте: только едет к цели из снапшота.
##
## ИИ держится на трёх вещах: цель выбирается с учётом того, сколько врагов уже
## сидит на бойце (толпа не липнет к одному), враги расталкивают друг друга,
## а если застряли на полторы секунды — обходят сбоку.

const SPAWN_TIME := 0.55
const SAFE_RELEASE := 155.0

const TYPES := {
	"walker": {"hp": 2, "speed": 52.0, "radius": 14.0},
	"runner": {"hp": 1, "speed": 124.0, "radius": 13.0},
	"shooter": {"hp": 2, "speed": 40.0, "radius": 14.0},
	"brute": {"hp": 6, "speed": 34.0, "radius": 19.0},
	"diver": {"hp": 1, "speed": 62.0, "radius": 13.0},
	"climber": {"hp": 2, "speed": 44.0, "radius": 13.0},
	"officer": {"hp": 3, "speed": 46.0, "radius": 15.0},
	"mortar": {"hp": 4, "speed": 26.0, "radius": 16.0},
	"boss": {"hp": 46, "speed": 30.0, "radius": 30.0},
	"boss_ray": {"hp": 40, "speed": 16.0, "radius": 22.0},
}

const CLIMB_TIME := 2.0
const CLIMB_DIST := 80.0

const SLAM_WIND := 0.45
const SLAM_RADIUS := 125.0
const SLAM_COOLDOWN := 5.0

var squad = null
var kind := "walker"
var hp := 2
var max_hp := 2
var speed := 52.0
var radius := 14.0
var spawn_t := SPAWN_TIME
var holding := false
var flash := 0.0
var t := 0.0
var bob := 0.0
var look := Vector2.DOWN
var target = null
var muzzle := 0.0
var summon_cd := 7.0

var ghost := false
var has_net := false
var net_target := Vector2.ZERO
var net_id := 0
var net_buf: Array = []

var fire_cd := 1.6
var dash_state := "idle"      # idle | wind | dash
var dash_t := 1.0
var dash_dir := Vector2.ZERO

const ATK_TELEGRAPH := 1.5
var atk_state := "idle"       # idle | telegraph | eclipse
var atk_timer := 4.5
var atk_kind := "volley"      # volley | stomp | mortar | fan | rot | spiral | double
var safe_angle := 0.0
var safe_half := 0.45
var atk_cycle := 0
const ECLIPSE_TIME := 5.0
const RAY_PHASE2_HP := 0.5     # с половины здоровья — вторая фаза
const RAY_FAN_TIME := 10.0     # веер стреляет десять секунд подряд
const RAY_FAN_STEP := 0.3      # очередь каждые 0.3 с — плотно
const RAY_FAN_N := 12          # пуль в очереди
const RAY_FAN_SPEED := 310.0   # медленнее обычной пули: линии остаются заполнены
const RAY_FAN_BULLET_LIFE := 2.4
const RAY_FAN_WINDUP := 1.0    # секунда предупреждения: линии уже видны
var eclipse_t := 0.0
var ray_cycle := 0
var fan_fire := 0.0
var fan_phase := 0.0
var fan_spin := 0.55
var rings_tick := 0.0
var ray_dark := false

# --- ИИ: стрелки, стойка, антизастревание ---
var strafe_sign := 1.0
var strafe_t := 1.8
var target_bias := 1.0
var retarget_t := 0.0
var check_pos := Vector2.ZERO
var check_t := 0.0
var stuck_n := 0
var wander := Vector2.ZERO
var wander_t := 0.0

# --- громила: замах лапой по площади ---
var slam_state := "idle"      # idle | wind | recover
var slam_t := 0.0
var slam_cd := 2.0

# --- бегун: рывок сквозь огонь ---
var rush_state := "idle"      # idle | wind | rush
var rush_t := 0.0
var rush_cd := 1.0
var rush_dir := Vector2.ZERO
var invuln_t := 0.0           # на время прыжка нырка пули его не берут
var blind_t := 0.0            # сколько секунд стрелок не видит цели

# --- верхолаз: лезет через мешки ---
var climb_state := "idle"     # idle | climb
var climb_t := 0.0
var climb_cd := 0.0
var climb_from := Vector2.ZERO
var climb_entered := false   # уже внутри мешков: перелез или ещё лезет

# --- «язык»: офицер, который сдаётся и идёт сам ---
var captive := false          # сдался и идёт под конвоем
var captive_goal := Vector2.ZERO
var captive_speed := 0.0      # 0 — конвой встал, никто не держит


## Кратчайшая разница углов, чтобы не тянуть Godot-функции.
static func ang_diff(a: float, b: float) -> float:
	return fposmod(a - b + PI, TAU) - PI


func _ready() -> void:
	var cfg: Dictionary = TYPES.get(kind, TYPES["walker"])
	hp = int(cfg["hp"])
	max_hp = hp
	speed = float(cfg["speed"])
	radius = float(cfg["radius"])
	fire_cd = randf_range(0.8, 1.8)
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	target_bias = randf_range(0.7, 1.3)
	retarget_t = randf_range(0.0, 1.2)
	slam_cd = randf_range(1.0, 2.5)
	rush_cd = randf_range(0.8, 2.4)
	check_pos = global_position

	if ghost:
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = 4
		collision_mask = 1
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = radius
		cs.shape = sh
		add_child(cs)
	add_to_group("enemies")
	queue_redraw()


func _physics_process(delta: float) -> void:
	t += delta
	flash = maxf(0.0, flash - delta * 4.0)
	muzzle = maxf(0.0, muzzle - delta)
	invuln_t = maxf(0.0, invuln_t - delta)

	if ghost:
		if has_net:
			_tick_ghost()
		bob = sin(t * 9.0) * 2.0
		queue_redraw()
		return

	if spawn_t > 0.0:
		# ждём, пока отойдут: враг не должен вылезти под бойцом
		var near: bool = squad != null and squad._min_player_dist(global_position) < SAFE_RELEASE
		holding = near
		if not near:
			spawn_t -= delta
		velocity = Vector2.ZERO
		queue_redraw()
		return
	if squad == null:
		return
	if captive:
		_tick_captive(delta)
		return

	var p = target
	retarget_t -= delta
	# лежачего бить нельзя: раньше враги липли к нему и живые оставались
	# почти бессмертными, потому что урон по лежачему не считается
	if is_instance_valid(p) and (p.downed or not p.visible):
		p = null
		target = null
	if not is_instance_valid(p) or retarget_t <= 0.0:
		# думаем в свой момент, а не все в одном кадре: иначе толпа
		# синхронно перескакивает с бойца на бойца и дёргается
		retarget_t = randf_range(0.9, 1.9)
		p = _pick_target()
		target = p
	if p == null:
		# без живой цели не замираем в позе удара: доигрываем/сбрасываем
		# автоматы, иначе после подъёма прилетает удар без замаха
		_idle_tick(delta)
		velocity = Vector2.ZERO
		queue_redraw()
		return
	var to: Vector2 = p.global_position - global_position
	var d: float = to.length()
	if d > 0.01:
		look = to / d

	strafe_t -= delta
	if strafe_t <= 0.0:
		strafe_t = randf_range(1.4, 2.6)
		strafe_sign = -strafe_sign
	slam_cd = maxf(0.0, slam_cd - delta)
	wander_t = maxf(0.0, wander_t - delta)
	_tick_stuck(delta)

	var dir := Vector2.ZERO
	var fast := false
	match kind:
		"runner":
			dir = _runner_step(p, d, delta)
			fast = rush_state == "rush"
		"shooter":
			dir = _shooter_step(p, d, delta)
		"brute":
			dir = _brute_step(p, d, delta)
		"diver":
			dir = _diver_step(p, d, delta)
			fast = dash_state == "dash"
		"climber":
			dir = _climber_step(p, d, delta)
		"mortar":
			dir = _mortar_step(p, d, delta)
		"boss":
			if atk_state == "idle":
				dir = _nav_dir(p, look)
				summon_cd -= delta
				if summon_cd <= 0.0:
					summon_cd = 7.0
					squad.spawn_boss_minions(global_position)
					play_summon()
				atk_timer -= delta
				if atk_timer <= 0.0:
					_begin_attack()
			else:
				dir = Vector2.ZERO
				atk_timer -= delta
				if atk_timer <= 0.0:
					_finish_attack()
		"boss_ray":
			# второй босс: красное ядро, «жёлтые лучи» — это его пули.
			# Фаза 1 — атаки строго по очереди, фаза 2 — сразу вместе.
			var ratio: float = float(hp) / float(maxi(1, max_hp))
			var phase_two: bool = ratio <= RAY_PHASE2_HP
			if phase_two and not ray_dark and squad != null:
				ray_dark = true
				squad.begin_eclipse()
			if atk_state != "idle":
				atk_timer -= delta
				dir = look.orthogonal() * strafe_sign * 0.35
				if atk_state == "fan":
					# сами линии прицела крутятся, а пули летят ровно по ним
					fan_phase += fan_spin * delta
					fan_fire -= delta
					if fan_fire <= 0.0:
						fan_fire = RAY_FAN_STEP
						_spawn_fan_burst()
					if atk_timer <= 0.0:
						atk_state = "idle"
						atk_timer = 1.6 if not phase_two else 0.9
				else:
					# rings / beam / pull: ждём конца телеграфа, всё уже заявлено
					if atk_timer <= 0.0:
						atk_state = "idle"
						atk_timer = 1.4 if not phase_two else 0.8
				if phase_two and atk_state == "fan":
					rings_tick -= delta
					if rings_tick <= 0.0:
						rings_tick = 3.2
						if squad != null:
							squad.spawn_ring_sweep(4, 0.8)
			else:
				if d > 340.0:
					dir = _nav_dir(p, look)
				elif d < 240.0:
					dir = -look
				else:
					dir = look.orthogonal() * strafe_sign * 0.7
				atk_timer -= delta
				if atk_timer <= 0.0:
					_ray_next_attack(phase_two)
		_:
			dir = _nav_dir(p, look)

	# расталкивание и обход затора: без этого враги сбиваются в одну точку.
	# во время рывка и лазанья не толкаемся — иначе движение срывается в сторону
	if fast or (kind == "climber" and climb_state == "climb"):
		var spd := 470.0
		if kind == "diver":
			spd = 620.0
		elif kind == "climber":
			spd = 72.0  # через мешки лезет медленно и уязвим — это его окно
		velocity = dir.normalized() * spd
	else:
		var push := _separation()
		if wander_t > 0.0:
			dir = (dir.normalized() * 0.35 + wander).normalized()
		if dir.length() > 0.01:
			dir = (dir.normalized() + push * 1.2).normalized()
		else:
			dir = push * 0.7
		velocity = velocity.lerp(dir * speed, clampf(delta * 7.0, 0.0, 1.0))
	move_and_slide()
	_fix_walls()
	bob = sin(t * 9.0) * 2.0
	if d < radius + 13.0:
		squad.on_player_hit(self, p)
	queue_redraw()


## Верхолаз во время лазанья нарочно идёт сквозь мешки — его не трогаем.
## Остальных после физики выталкиваем: рывок бегуна и отброс иногда успевают
## проскочить тридцать пикселей мешков за кадр.
func _fix_walls() -> void:
	if kind == "climber" and climb_state == "climb":
		return
	if squad != null and squad.has_method("fix_walls"):
		global_position = squad.fix_walls(global_position, radius)


## Цель выбирается не строго по расстоянию: за каждого врага, который уже сидит
## на бойце, цель получает штраф. Поэтому отряд окружают, а не сбиваются в кучу.
## Копия на клиенте: тот же буфер, что и у бойцов, — ровное движение.
func net_push(pos: Vector2) -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	net_buf.append({"t": now, "p": pos})
	while net_buf.size() > 10:
		net_buf.pop_front()
	has_net = true


func _tick_ghost() -> void:
	if net_buf.is_empty():
		global_position = net_target
		return
	if net_buf.size() == 1:
		global_position = net_buf[0]["p"]
		return
	var rt: float = Time.get_ticks_msec() * 0.001 - 0.09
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
	if global_position.distance_to(target) > 2.0:
		look = (target - global_position).normalized()
	global_position = target


func _pick_target():
	if squad == null:
		return null
	var best = null
	var bs := -1.0e20
	for pl in squad.players:
		if not is_instance_valid(pl):
			continue
		if pl.downed or not pl.visible or pl.is_queued_for_deletion():
			continue
		# бесхозный боец (гость отвалился, слот в grace) — не цель
		if squad.has_method("_fighter_active") and not squad._fighter_active(pl):
			continue
		var dd: float = global_position.distance_to(pl.global_position)
		var crowd: int = int(squad.threat.get(pl.index, 0))
		# у каждого свой вес штрафа за толпу: иначе все враги переключаются
		# синхронно и распределение дёргается туда-сюда каждый кадр
		var score: float = -dd - 95.0 * float(crowd) * target_bias
		if pl == target:
			score += 180.0  # гистерезис: не дёргаемся между равными целями
		if score > bs:
			bs = score
			best = pl
	return best


## Мягкое расталкивание: враги не занимают одну и ту же точку.
func _separation() -> Vector2:
	var push := Vector2.ZERO
	if squad == null:
		return push
	for other in squad.enemies:
		if other == self or not is_instance_valid(other) or other.ghost:
			continue
		var gap: Vector2 = global_position - other.global_position
		var dd: float = gap.length()
		var want_dist: float = radius + float(other.radius) + 10.0
		if dd < 0.5:
			push += Vector2.RIGHT.rotated(float(get_instance_id() % 628) * 0.01) * 0.8
		elif dd < want_dist:
			push += gap / dd * (1.0 - dd / want_dist)
	return push


## Застрял на месте — обходи сбоку, а не бодай угол.
func _tick_stuck(delta: float) -> void:
	check_t += delta
	if check_t < 0.5:
		return
	check_t = 0.0
	var moved: float = global_position.distance_to(check_pos)
	check_pos = global_position
	if slam_state != "idle" or dash_state != "idle":
		stuck_n = 0
		return
	if moved < 6.0:
		stuck_n += 1
		if stuck_n >= 3:
			stuck_n = 0
			wander = Vector2.from_angle(randf() * TAU)
			wander_t = 0.9
	else:
		stuck_n = 0


## Верхолаз: не обходит мешки, а лезет через них напрямик.
## Пока лезет — ползёт медленно и уязвим, зато оказывается за укрытием,
## где его не ждут. Это прямой ответ на «встали за мешками и стоим».
func _climber_step(p, d: float, delta: float) -> Vector2:
	var straight: Vector2 = (p.global_position - global_position)
	straight = straight.normalized() if straight.length() > 0.01 else look
	if climb_state == "climb":
		climb_t -= delta
		var inside: bool = squad != null and squad.in_walls(global_position)
		if inside:
			climb_entered = true
		# кончаем лазанье, как только вышли из мешков: иначе он «лезет»
		# ещё полторы секунды в чистом поле. Таймеры — только страховка
		# (чтобы не застрять внутри, если что-то пошло не так)
		var moved: float = global_position.distance_to(climb_from)
		if (climb_entered and not inside) or climb_t <= 0.0 or moved >= CLIMB_DIST:
			climb_state = "idle"
			climb_entered = false
			collision_mask = 1
			climb_cd = 0.35
		return straight
	climb_cd = maxf(0.0, climb_cd - delta)
	# лезем только если прямо по курсу реальная преграда.
	# раньше триггером был «не вижу цели», и верхолаз «лез» посреди чистого поля
	if squad != null and climb_cd <= 0.0:
		# начинаем лезть, когда мешки уже вплотную: при большом запасе
		# он «лез» полсекунды на чистом поле
		if test_move(global_transform, straight * (radius + 4.0)):
			climb_state = "climb"
			climb_t = CLIMB_TIME
			climb_cd = CLIMB_TIME + 0.5
			climb_from = global_position
			climb_entered = false
			collision_mask = 0
			squad.play_sfx("radio")
	return straight


## Сдавшийся офицер: руки за спиной, не стреляет и не бьёт, идёт к метке сам.
## Пока его держат (captive_speed > 0), он идёт; никто рядом — стоит и ждёт шанса.
func _tick_captive(delta: float) -> void:
	muzzle = 0.0
	var to: Vector2 = captive_goal - global_position
	var d: float = to.length()
	if d > 26.0 and captive_speed > 0.0:
		var dir: Vector2 = to / d
		if squad != null and not squad.nav_los(global_position, captive_goal):
			var nd: Vector2 = squad.captive_dir(global_position)
			if nd != Vector2.ZERO:
				dir = nd
		look = dir
		velocity = velocity.lerp(dir * captive_speed, clampf(delta * 6.0, 0.0, 1.0))
	else:
		velocity = velocity.lerp(Vector2.ZERO, clampf(delta * 9.0, 0.0, 1.0))
		if d > 26.0:
			look = to / d
	move_and_slide()
	_fix_walls()
	# сдавшийся семенит: по походке видно, что его ведут, а не он идёт
	bob = sin(t * 13.0) * 1.4 + 2.0
	queue_redraw()


## Ведёт цель не по прямой, а вокруг мешков — своё поле расстояний у каждого.
func _nav_dir(p, fallback: Vector2) -> Vector2:
	if squad != null and not squad.nav_los(global_position, p.global_position):
		var nd: Vector2 = squad.nav_dir_for(p, global_position)
		if nd != Vector2.ZERO:
			return nd
	return fallback


## Бегун: ведёт цель на упреждение, а раз в пару секунд идёт на прорыв.
## Рывок быстрый, но НЕ неуязвимый: прорывается за счёт скорости, а не брони.
func _runner_step(p, d: float, delta: float) -> Vector2:
	match rush_state:
		"wind":
			rush_t -= delta
			if rush_t <= 0.0:
				rush_state = "rush"
				rush_t = 0.42
				var aim: Vector2 = p.global_position
				if p is CharacterBody2D:
					aim += (p as CharacterBody2D).velocity * 0.25
				rush_dir = (aim - global_position).normalized()
				if squad != null:
					squad.play_sfx("radio")
			return Vector2.ZERO
		"rush":
			rush_t -= delta
			if rush_t <= 0.0:
				rush_state = "idle"
				rush_cd = randf_range(2.2, 3.6)
			return rush_dir
		_:
			rush_cd = maxf(0.0, rush_cd - delta)
			if rush_cd <= 0.0 and d > 130.0 and d < 470.0:
				rush_state = "wind"
				rush_t = 0.26
				return Vector2.ZERO
			return _run_track(p)


## Обычное движение бегуна: по навигации, а напрямик — только с обзором.
func _run_track(p) -> Vector2:
	var dir := Vector2.ZERO
	if squad != null and not squad.nav_los(global_position, p.global_position):
		dir = squad.nav_dir_for(p, global_position)
	if dir == Vector2.ZERO:
		var to: Vector2 = p.global_position - global_position
		dir = to.normalized() if to.length() > 0.01 else look
	dir = (dir + dir.orthogonal() * sin(t * 7.0) * 0.45).normalized()
	return dir


## Стрелок: стреляет только когда видит бойца, в полосе — смещается по кругу.
## Если цель закрыта мешками дольше двух секунд — кидает гранату по навесу.
func _shooter_step(p, d: float, delta: float) -> Vector2:
	fire_cd -= delta
	var los: bool = squad != null and squad.nav_los(global_position, p.global_position)
	if los:
		blind_t = 0.0
	else:
		blind_t += delta
		if blind_t > 2.0 and fire_cd <= 0.0 and d > 140.0 and d < 540.0:
			blind_t = 0.0
			fire_cd = 7.0
			muzzle = 0.08
			squad.add_strike(p.global_position, 1.15, 58.0)
			return Vector2.ZERO
	if not los or d > 330.0:
		return _nav_dir(p, look)
	if d < 190.0:
		return -look
	if fire_cd <= 0.0:
		fire_cd = 1.7
		muzzle = 0.08
		squad.spawn_enemy_bullet(global_position + look * 22.0, look)
		return Vector2.ZERO
	return look.orthogonal() * strafe_sign


## Громила: подходит и бьёт лапой по площади. Замах видно, уйти можно.
func _brute_step(p, d: float, delta: float) -> Vector2:
	match slam_state:
		"wind":
			slam_t -= delta
			if slam_t <= 0.0:
				_do_slam()
			return Vector2.ZERO
		"recover":
			slam_t -= delta
			if slam_t <= 0.0:
				slam_state = "idle"
			return Vector2.ZERO
		_:
			if d < SLAM_RADIUS * 0.78 and slam_cd <= 0.0:
				slam_state = "wind"
				slam_t = SLAM_WIND
				return Vector2.ZERO
			return _nav_dir(p, look)


func _do_slam() -> void:
	slam_state = "recover"
	slam_t = 0.8
	slam_cd = SLAM_COOLDOWN
	if squad == null:
		return
	squad.play_sfx("squad_hit")
	squad.shake = maxf(squad.shake, 13.0)
	var hit := false
	for pl in squad.players:
		if not is_instance_valid(pl) or pl.downed:
			continue
		if pl.global_position.distance_to(global_position) < SLAM_RADIUS:
			hit = true
			pl.hurt_flash = 1.0
			if pl.invuln <= 0.0:
				pl.knock = (pl.global_position - global_position).normalized() * 520.0
	if hit:
		# один замах — одно сердце: раньше on_player_hit звался на каждого
		# бойца в радиусе, и удар снимал 3–4 сердца за раз
		squad.damage(1, "slam")


## Миномётчик: держит дистанцию и кладёт три снаряда по площадям.
## Прямой видимости ему не нужно — он бьёт по навесной, как и положено.
func _mortar_step(_p, d: float, delta: float) -> Vector2:
	fire_cd -= delta
	if d > 560.0:
		return _nav_dir(_p, look)
	if d < 380.0:
		return -look
	if fire_cd <= 0.0:
		fire_cd = 6.0
		muzzle = 0.1
		if squad != null:
			squad.mortar_salvo(global_position)
		return Vector2.ZERO
	return look.orthogonal() * strafe_sign * 0.45


func _diver_step(p, d: float, delta: float) -> Vector2:
	match dash_state:
		"wind":
			dash_t -= delta
			if dash_t <= 0.0:
				dash_state = "dash"
				dash_t = 0.22
				dash_dir = look
				invuln_t = 0.3   # прыжок сквозь огонь: в полёте его не достать
			return Vector2.ZERO
		"dash":
			dash_t -= delta
			if dash_t <= 0.0:
				dash_state = "idle"
				dash_t = 1.3
			return dash_dir
		_:
			dash_t -= delta
			var los: bool = squad != null and squad.nav_los(global_position, p.global_position)
			if dash_t <= 0.0 and d < 360.0 and los:
				dash_state = "wind"
				dash_t = 0.35
				return Vector2.ZERO
			return _nav_dir(p, look)


func take_hit(dmg: int, dir: Vector2) -> void:
	if captive:
		# пленного не расстреливают: он уже сдался
		flash = 0.6
		if squad != null:
			squad.play_sfx("deflect")
			squad._fx_impact(global_position + dir * radius, dir)
		return
	if invuln_t > 0.0:
		# идёт на прорыв: пуля не берёт, только звенит
		flash = 1.0
		if squad != null:
			squad.play_sfx("deflect")
			squad._fx_impact(global_position + dir * radius, dir)
		return
	if kind == "officer":
		# «язык» не умирает от избыточного урона: даже с улучшениями он
		# должен сдаться, иначе глава 3 становится непроходимой
		hp = 1
		flash = 1.0
		if squad != null:
			squad.play_sfx("enemy_hit")
			squad._fx_blood(global_position, dir)
			squad.on_officer_surrenders(self)
		return
	hp -= dmg
	flash = 1.0
	if squad != null:
		squad.play_sfx("enemy_hit")
		squad._fx_blood(global_position, dir)
	if hp <= 0:
		if squad != null:
			squad.on_enemy_killed(self)
		else:
			queue_free()


func look_direction() -> Vector2:
	return look.normalized() if look.length() > 0.01 else Vector2.RIGHT


func play_summon() -> void:
	if squad != null:
		squad.play_sfx("artillery")


func _begin_attack() -> void:
	# выбор атаки по обстановке: вплотную — топот, за укрытием — навесной залп,
	# иначе залп с проходом. Проход НЕ туда, где отряд стоит: надо успеть сместиться.
	var near := false
	var sees_center := true
	if squad != null:
		var c: Vector2 = squad.squad_center()
		near = c.distance_to(global_position) < 235.0
		sees_center = squad.nav_los(global_position, c)
	atk_cycle += 1
	if near:
		atk_kind = "stomp"
	elif not sees_center or atk_cycle % 3 == 0:
		atk_kind = "mortar"
		if squad != null:
			for pl in squad.players:
				if not is_instance_valid(pl) or pl.downed:
					continue
				if squad.has_method("_fighter_active") and not squad._fighter_active(pl):
					continue
				squad.add_strike(pl.global_position, ATK_TELEGRAPH * 0.9, 72.0)
	else:
		atk_kind = "volley"
		safe_half = 0.35
		if squad != null:
			var base: float = (squad.squad_center() - global_position).angle()
			safe_angle = base + (1.0 if randf() < 0.5 else -1.0) * randf_range(0.45, 0.8)
	atk_state = "telegraph"
	atk_timer = ATK_TELEGRAPH
	if squad != null:
		squad.play_sfx("radio")


func _finish_attack() -> void:
	if atk_kind == "volley":
		_fire_volley()
	elif atk_kind == "stomp":
		_fire_stomp()
	# навесной залп уже заявлен маркерами и падает сам, здесь добивать нечего
	atk_state = "idle"
	atk_timer = randf_range(4.5, 6.5)


func _fire_volley() -> void:
	if squad == null:
		return
	var n := 22
	for i in n:
		var a := TAU * float(i) / float(n)
		if absf(ang_diff(a, safe_angle)) < safe_half:
			continue
		var dir := Vector2.from_angle(a)
		squad.spawn_enemy_bullet(global_position + dir * (radius + 10.0), dir, true)
	squad.play_sfx("shot")
	squad.boss_volley_result(global_position, safe_angle, safe_half)


func _fire_stomp() -> void:
	if squad == null:
		return
	squad.boss_stomp(global_position, 285.0)


## «Солнце»: фаза 1 — по одной атаке за раз, фаза 2 — комбинации.
func _ray_next_attack(phase_two: bool) -> void:
	ray_cycle += 1
	if atk_state == "idle" and squad == null:
		return
	match ray_cycle % (4 if phase_two else 3):
		0:
			_begin_fan()
		1:
			_begin_rings(phase_two)
		2:
			_begin_beam()
		_:
			_begin_pull()


## Веер-вихрь: десять секунд непрерывной очереди. За секунду до первой очереди
## на земле уже видны линии прицела, и они вращаются.
func _begin_fan() -> void:
	atk_state = "fan"
	atk_timer = RAY_FAN_TIME
	fan_fire = RAY_FAN_WINDUP
	fan_phase = randf() * TAU
	fan_spin = randf_range(0.9, 1.25) * (1.0 if randf() < 0.5 else -1.0)
	if squad != null:
		squad.play_sfx("radio")


func _spawn_fan_burst() -> void:
	if squad == null:
		return
	for i in RAY_FAN_N:
		var a: float = fan_phase + TAU * float(i) / float(RAY_FAN_N)
		var dir2 := Vector2.from_angle(a)
		# ровно по линиям прицела: никакой боковой кривизны
		squad.spawn_enemy_bullet(global_position + dir2 * (radius + 6.0), dir2, true,
			0.0, RAY_FAN_BULLET_LIFE, RAY_FAN_SPEED)
	squad.play_sfx("shot")


## Кольца по всей карте: подсказки, потом дышащие полосы.
func _begin_rings(phase_two: bool) -> void:
	atk_state = "rings"
	atk_timer = 0.9
	if squad == null:
		return
	squad.play_sfx("radio")
	squad.spawn_ring_sweep(6 if not phase_two else 9, 0.85)


## Луч: сначала линия-подсказка, потом он проходит по дуге.
func _begin_beam() -> void:
	atk_state = "beam"
	atk_timer = 0.9
	if squad == null:
		return
	squad.play_sfx("radio")
	var to_center: Vector2 = squad.squad_center() - global_position
	var base := to_center.angle() - 0.9
	squad.add_beam(global_position, base, 1.8, 26.0, 1.9, 0.9)


## Гравитация: тянет отряд к ядру, потом рвёт по площади.
func _begin_pull() -> void:
	atk_state = "pull"
	atk_timer = 0.4
	if squad == null:
		return
	squad.play_sfx("radio")
	squad.add_pull(global_position, 260.0, 1.6, 120.0)


## Целей нет (последний боец упал): тикаем таймеры и сбрасываем позы атак,
## чтобы враги не застывали в замахе и не били сразу после подъёма.
func _idle_tick(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	slam_cd = maxf(0.0, slam_cd - delta)
	rush_cd = maxf(0.0, rush_cd - delta)
	retarget_t = minf(retarget_t, 0.35)
	if slam_state != "idle":
		slam_state = "idle"
		slam_t = 0.0
	if rush_state != "idle":
		rush_state = "idle"
		rush_t = 0.0
	if dash_state != "idle":
		dash_state = "idle"
		dash_t = 0.0
	if atk_state != "idle":
		atk_state = "idle"
		atk_timer = randf_range(1.0, 2.0)
	if kind == "climber" and climb_state == "climb":
		climb_state = "idle"
		climb_t = 0.0
		collision_mask = 1


## Силуэт врага сверху. Локальные координаты: +X — направление взгляда.
## Тип читается без цвета: шип, капюшон, длинный ствол, кувалда, крюк, когти.
func _draw_figure(kind: String, body: Color, eye: Color, gun_len: float) -> void:
	var s: float = radius / 14.0
	var dark: Color = body.darkened(0.38)
	var light: Color = body.lightened(0.22)
	var helm: Color = body.lightened(0.08)
	var helm_l: Color = body.lightened(0.42)
	var steel := Color(0.10, 0.10, 0.12)
	# ноги
	draw_circle(Vector2(-16.0, -6.0) * s, 3.6 * s, dark)
	draw_circle(Vector2(-16.0, 6.0) * s, 3.6 * s, dark)
	# корпус
	draw_rect(Rect2(Vector2(-20.0, -12.0) * s, Vector2(26.0, 24.0) * s), body)
	draw_circle(Vector2(-20.0, 0.0) * s, 12.0 * s, body)
	draw_circle(Vector2(6.0, 0.0) * s, 12.0 * s, body)
	draw_arc(Vector2.ZERO, 14.6 * s, PI * 1.03, PI * 1.52, 12, light, 2.0)
	# плечи
	draw_circle(Vector2(-2.0, -13.0) * s, 6.0 * s, body)
	draw_circle(Vector2(-2.0, 13.0) * s, 6.0 * s, body)
	# каска / голова
	draw_circle(Vector2(9.0, 0.0) * s, 10.0 * s, helm)
	draw_arc(Vector2(9.0, 0.0) * s, 9.2 * s, PI * 1.03, PI * 1.86, 12, helm_l, 2.0)
	draw_line(Vector2(-1.0, -8.6) * s, Vector2(-1.0, 8.6) * s, dark, 1.4)

	match kind:
		"walker":
			draw_line(Vector2(9.0, -7.0) * s, Vector2(9.0, -16.0) * s, steel, 2.4)
			draw_line(Vector2(9.0, -14.0) * s, Vector2(9.0, -18.5) * s, light, 1.3)
			draw_line(Vector2(6.0, 9.0) * s, Vector2(6.0 + gun_len, 9.0) * s, steel, 3.2)
			draw_rect(Rect2(Vector2(6.0 + gun_len - 8.0, 7.0) * s, Vector2(9.0, 4.0) * s),
				Color(0.15, 0.15, 0.17))
		"runner":
			draw_line(Vector2(2.0, -10.0) * s, Vector2(15.0, -4.0) * s, steel, 2.4)
			draw_line(Vector2(8.0, 8.0) * s, Vector2(8.0 + gun_len + 12.0, 9.5) * s,
				Color(0.62, 0.62, 0.58), 2.0)
		"shooter":
			draw_rect(Rect2(Vector2(10.0, -3.0) * s, Vector2(8.0, 3.0) * s), eye)
			draw_line(Vector2(4.0, 9.0) * s, Vector2(4.0 + gun_len, 9.0) * s, steel, 3.4)
			draw_line(Vector2(4.0 + gun_len - 10.0, 9.0) * s,
				Vector2(4.0 + gun_len - 10.0, 17.0) * s, Color(0.30, 0.30, 0.34), 1.5)
		"brute":
			# каска-тарелка, наглазники, кувалда
			draw_rect(Rect2(Vector2(1.0, -13.0) * s, Vector2(18.0, 26.0) * s), helm)
			draw_circle(Vector2(1.0, -13.0) * s, 4.5 * s, helm)
			draw_circle(Vector2(1.0, 13.0) * s, 4.5 * s, helm)
			draw_line(Vector2(8.0, -6.0) * s, Vector2(17.0, -6.0) * s, eye, 3.0)
			draw_line(Vector2(8.0, 6.0) * s, Vector2(17.0, 6.0) * s, eye, 3.0)
			draw_line(Vector2(-6.0, 9.0) * s, Vector2(-16.0, 24.0) * s, Color(0.32, 0.22, 0.14), 5.0)
			draw_rect(Rect2(Vector2(-20.0, 20.0) * s, Vector2(10.0, 9.0) * s),
				Color(0.16, 0.16, 0.18))
		"diver":
			draw_arc(Vector2(9.0, 0.0) * s, 11.0 * s, PI * 1.05, PI * 1.95, 12,
				Color(0.10, 0.10, 0.11), 4.0)
			draw_line(Vector2(6.0, 9.0) * s, Vector2(6.0 + gun_len + 8.0, 9.0) * s,
				Color(0.58, 0.58, 0.55), 2.2)
			draw_arc(Vector2(6.0 + gun_len + 10.0, 9.0) * s, 5.0 * s, 0.0, PI, 10, Color(0.58, 0.58, 0.55), 2.0)
			draw_circle(Vector2(14.0, 2.0) * s, 1.8 * s, eye)
		"climber":
			for k in [-1.0, 1.0]:
				draw_line(Vector2(4.0, k * 4.0) * s, Vector2(4.0 + gun_len + 10.0, k * 12.0) * s,
					Color(0.60, 0.60, 0.58), 2.0)
				for j in [-2.0, 2.0]:
					draw_line(Vector2(4.0 + gun_len + 10.0, k * 12.0) * s,
						Vector2(4.0 + gun_len + 8.0 + j, k * 12.0 + 5.0) * s,
						Color(0.60, 0.60, 0.58), 1.8)
			draw_circle(Vector2(14.0, 0.0) * s, 1.8 * s, eye)
		"officer":
			# фуражка, погоны, белые перчатки и сабля
			draw_colored_polygon(PackedVector2Array([Vector2(6.0, -10.0) * s, Vector2(20.0, -6.0) * s,
				Vector2(20.0, 6.0) * s, Vector2(6.0, 10.0) * s]), Color(0.34, 0.30, 0.22))
			draw_line(Vector2(8.0, -6.0) * s, Vector2(20.0, 0.0) * s, Color(0.78, 0.64, 0.34), 2.4)
			draw_line(Vector2(20.0, -4.0) * s, Vector2(25.0, 0.0) * s, steel, 2.2)
			draw_circle(Vector2(-6.0, -15.0) * s, 2.6 * s, Color(0.91, 0.89, 0.83))
			draw_circle(Vector2(-6.0, 15.0) * s, 2.6 * s, Color(0.91, 0.89, 0.83))
			draw_line(Vector2(2.0, 12.0) * s, Vector2(20.0 + gun_len * 0.4, 18.0) * s,
				Color(0.82, 0.82, 0.78), 1.8)
		"mortar":
			# плита-каска, труба за спиной, мины на поясе
			draw_rect(Rect2(Vector2(1.0, -15.0) * s, Vector2(16.0, 30.0) * s), helm)
			draw_circle(Vector2(1.0, -15.0) * s, 5.0 * s, helm)
			draw_circle(Vector2(1.0, 15.0) * s, 5.0 * s, helm)
			draw_line(Vector2(-8.0, -6.0) * s, Vector2(-24.0, -22.0) * s, Color(0.16, 0.16, 0.16), 6.0)
			draw_circle(Vector2(-24.0, -22.0) * s, 3.2 * s, Color(0.13, 0.13, 0.13))
			draw_rect(Rect2(Vector2(-18.0, 12.0) * s, Vector2(7.0, 7.0) * s), Color(0.42, 0.39, 0.28))
			draw_rect(Rect2(Vector2(-9.0, 12.0) * s, Vector2(7.0, 7.0) * s), Color(0.42, 0.39, 0.28))
		"boss":
			# противогаз, шинель, молот
			draw_colored_polygon(PackedVector2Array([Vector2(-24.0, 6.0) * s, Vector2(-16.0, -18.0) * s,
				Vector2(8.0, -20.0) * s, Vector2(18.0, -8.0) * s, Vector2(18.0, 8.0) * s,
				Vector2(6.0, 20.0) * s, Vector2(-18.0, 18.0) * s]), body)
			draw_circle(Vector2(-10.0, -15.0) * s, 6.5 * s, body)
			draw_circle(Vector2(-10.0, 15.0) * s, 6.5 * s, body)
			draw_circle(Vector2(12.0, 0.0) * s, 10.0 * s, Color(0.12, 0.12, 0.13))
			draw_circle(Vector2(16.0, -5.0) * s, 3.4 * s, Color(0.05, 0.05, 0.06))
			draw_circle(Vector2(16.0, 5.0) * s, 3.4 * s, Color(0.05, 0.05, 0.06))
			draw_arc(Vector2(16.0, -5.0) * s, 3.4 * s, 0.0, TAU, 12, eye, 1.6)
			draw_arc(Vector2(16.0, 5.0) * s, 3.4 * s, 0.0, TAU, 12, eye, 1.6)
			draw_circle(Vector2(20.0, 0.0) * s, 3.0 * s, gray(0.28))
			draw_line(Vector2(-10.0, 12.0) * s, Vector2(-22.0, 26.0) * s, Color(0.30, 0.20, 0.13), 6.0)
			draw_rect(Rect2(Vector2(-28.0, 22.0) * s, Vector2(12.0, 10.0) * s), Color(0.13, 0.13, 0.15))
		"boss_ray":
			# багровая фигура с копьём и антенной
			draw_colored_polygon(PackedVector2Array([Vector2(-22.0, 5.0) * s, Vector2(-14.0, -16.0) * s,
				Vector2(6.0, -18.0) * s, Vector2(16.0, -7.0) * s, Vector2(16.0, 7.0) * s,
				Vector2(4.0, 18.0) * s, Vector2(-16.0, 16.0) * s]), body)
			draw_circle(Vector2(-8.0, -14.0) * s, 6.0 * s, body)
			draw_circle(Vector2(-8.0, 14.0) * s, 6.0 * s, body)
			draw_circle(Vector2(11.0, 0.0) * s, 9.0 * s, Color(0.14, 0.06, 0.06))
			draw_arc(Vector2(11.0, 0.0) * s, 8.2 * s, PI * 1.02, PI * 1.86, 12, body.lightened(0.35), 2.2)
			draw_circle(Vector2(15.0, 0.0) * s, 3.6 * s, eye)
			draw_line(Vector2(16.0, 0.0) * s, Vector2(16.0 + gun_len + 26.0, 0.0) * s,
				Color(0.52, 0.14, 0.13), 4.0)
			draw_circle(Vector2(16.0 + gun_len + 26.0, 0.0) * s, 4.5 * s, eye)
			draw_line(Vector2(6.0, -16.0) * s, Vector2(4.0, -26.0) * s, body.lightened(0.4), 2.0)

func gray(v: float) -> Color:
	return Color(v, v, v)


func _draw() -> void:
	if spawn_t > 0.0 and not ghost:
		var k: float = clampf(1.0 - spawn_t / SPAWN_TIME, 0.0, 1.0)
		# воронка и предупреждающее кольцо: видно, откуда лезет
		draw_circle(Vector2.ZERO, 26.0 * k + 5.0, Color(0.02, 0.02, 0.02, 0.55))
		draw_arc(Vector2.ZERO, 34.0 - k * 14.0, 0.0, TAU, 26,
			Color(0.80, 0.45, 0.26, 0.45 + 0.45 * k), 2.0)
		draw_arc(Vector2.ZERO, 12.0 + k * 5.0, 0.0, TAU, 16,
			Color(0.88, 0.58, 0.36, 0.75), 2.0)
		if holding:
			var pulse: float = 0.5 + 0.5 * sin(t * 12.0)
			draw_arc(Vector2.ZERO, 44.0 + pulse * 4.0, 0.0, TAU, 30,
				Color(0.95, 0.55, 0.30, 0.55), 2.0)
		return

	var body := Color(0.135, 0.125, 0.13)
	var eye := Color(0.85, 0.80, 0.68, 0.9)
	var gun := 23.0
	var crouch := 0.0
	match kind:
		"runner":
			body = Color(0.185, 0.12, 0.12)
			gun = 20.0
		"shooter":
			body = Color(0.115, 0.135, 0.145)
			eye = Color(0.98, 0.78, 0.38)
			gun = 31.0
		"brute":
			body = Color(0.10, 0.10, 0.11)
			eye = Color(0.92, 0.36, 0.30)
			gun = 0.0
		"diver":
			body = Color(0.155, 0.145, 0.165)
			eye = Color(0.72, 0.95, 0.85)
			gun = 14.0
			crouch = 3.0
		"climber":
			body = Color(0.10, 0.115, 0.14)
			eye = Color(0.55, 0.86, 0.95)
			gun = 15.0
		"boss":
			body = Color(0.085, 0.075, 0.08)
			eye = Color(0.98, 0.35, 0.25)
			gun = 0.0
		"boss_ray":
			body = Color(0.62, 0.12, 0.12)
			eye = Color(0.98, 0.85, 0.3)
			gun = 0.0
		"officer":
			# «язык»: светлее прочих, с фуражкой и погонами — его видно издалека
			body = Color(0.205, 0.19, 0.16)
			eye = Color(0.99, 0.88, 0.52)
			gun = 0.0 if captive else 27.0
		"mortar":
			# миномётчик: каска-тарелка и труба за спиной
			body = Color(0.115, 0.125, 0.115)
			eye = Color(0.95, 0.55, 0.35)
			gun = 0.0

	# громила: замах лапой — видно, куда и когда ударит
	if kind == "brute" and slam_state != "idle":
		var k3: float = 1.0
		if slam_state == "wind":
			k3 = clampf(1.0 - slam_t / SLAM_WIND, 0.0, 1.0)
		draw_circle(Vector2.ZERO, SLAM_RADIUS, Color(0.95, 0.35, 0.25, 0.05 + 0.10 * k3))
		draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 40,
			Color(1.0, 0.42, 0.30, 0.30 + 0.45 * k3), 3.0)
		draw_arc(Vector2.ZERO, SLAM_RADIUS * k3, 0.0, TAU, 32,
			Color(1.0, 0.55, 0.35, 0.35), 2.0)

	# второй босс — красное ядро; «лучи» — это его пули
	if kind == "boss_ray":
		var k2 := 1.0
		if atk_state == "fan":
			# линии прицела: видно и куда стреляет, и что рисунок ползёт
			var charge: float = 1.0 - clampf(fan_fire / maxf(0.05, RAY_FAN_STEP), 0.0, 1.0)
			var alpha: float = 0.10 + 0.38 * charge
			for i in RAY_FAN_N:
				var la: float = fan_phase + TAU * float(i) / float(RAY_FAN_N)
				var ld := Vector2.from_angle(la)
				draw_line(ld * (radius + 4.0), ld * 360.0, Color(1.0, 0.34, 0.22, alpha), 1.5)
			draw_circle(Vector2.ZERO, radius + 12.0 + 6.0 * charge, Color(0.95, 0.35, 0.2, 0.06 + 0.08 * charge))
		elif atk_state == "eclipse":
			# затмение: ядро пульсирует, вокруг гудит тёмное кольцо
			var k4: float = 0.5 + 0.5 * sin(t * 9.0)
			draw_circle(Vector2.ZERO, radius + 26.0 + 10.0 * k4, Color(0.95, 0.28, 0.16, 0.10 + 0.10 * k4))
			draw_arc(Vector2.ZERO, radius + 30.0, 0.0, TAU, 30, Color(1.0, 0.34, 0.20, 0.45 + 0.3 * k4), 2.0)
		elif atk_state == "telegraph":
			k2 = clampf(1.0 - atk_timer / 0.9, 0.0, 1.0)
			draw_circle(Vector2.ZERO, radius + 8.0 + 8.0 * k2, Color(0.98, 0.85, 0.3, 0.08 + 0.12 * k2))
			for i in 8:
				var a2: float = TAU * float(i) / 8.0 + t
				draw_line(Vector2.from_angle(a2) * (radius + 4.0),
					Vector2.from_angle(a2) * (radius + 18.0 + 12.0 * k2),
					Color(0.98, 0.88, 0.35, 0.45 + 0.45 * k2), 3.0)
		var core_ang: float = look.angle() if look.length() > 0.05 else PI * 0.5
		draw_set_transform(Vector2(0.0, bob), core_ang)
		_draw_figure("boss_ray", body, eye, 0.0)
		draw_set_transform(Vector2.ZERO)
		if flash > 0.0:
			draw_circle(Vector2.ZERO, radius + 3.0, Color(1.0, 1.0, 1.0, 0.4 * flash))
		return

	if kind == "boss":
		# красная аура главаря
		var pulse2: float = 0.5 + 0.5 * sin(t * 3.0)
		draw_circle(Vector2.ZERO, radius + 10.0 + pulse2 * 4.0, Color(0.85, 0.22, 0.18, 0.10))
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 30, Color(0.95, 0.35, 0.25, 0.35 + pulse2 * 0.2), 2.0)
		if atk_state == "telegraph":
			var k: float = clampf(1.0 - atk_timer / ATK_TELEGRAPH, 0.0, 1.0)
			if atk_kind == "stomp":
				draw_circle(Vector2.ZERO, 285.0, Color(0.95, 0.30, 0.20, 0.05 + 0.10 * k))
				draw_arc(Vector2.ZERO, 285.0, 0.0, TAU, 56, Color(1.0, 0.45, 0.30, 0.35 + 0.4 * k), 3.0)
				draw_arc(Vector2.ZERO, 285.0 * k, 0.0, TAU, 48, Color(1.0, 0.58, 0.36, 0.28), 2.0)
			elif atk_kind == "volley":
				# зелёный коридор и проход: сюда надо встать всем вместе
				var a0: float = safe_angle - safe_half
				var a1: float = safe_angle + safe_half
				draw_line(Vector2.ZERO, Vector2.from_angle(a0) * 320.0, Color(0.55, 0.95, 0.55, 0.18), 2.0)
				draw_line(Vector2.ZERO, Vector2.from_angle(a1) * 320.0, Color(0.55, 0.95, 0.55, 0.18), 2.0)
				draw_arc(Vector2.ZERO, 150.0, a0, a1, 20,
					Color(0.55, 0.95, 0.55, 0.55 + 0.35 * k), 6.0)
				draw_arc(Vector2.ZERO, radius + 14.0, 0.0, TAU, 30,
					Color(0.95, 0.55, 0.25, 0.35 + 0.4 * k), 2.0)
			else:
				# навесной залп: босс просто «зовёт» артиллерию, метки на земле
				draw_circle(Vector2.ZERO, radius + 16.0 + 10.0 * k, Color(0.95, 0.55, 0.20, 0.06 + 0.10 * k))
				draw_arc(Vector2.ZERO, radius + 22.0, 0.0, TAU, 26,
					Color(1.0, 0.70, 0.30, 0.30 + 0.45 * k), 2.0)

	var cy: float = bob + crouch
	if kind == "brute" and slam_state == "wind":
		cy += 3.0
	if kind == "climber" and climb_state == "climb" and climb_entered:
		cy -= 22.0 + sin(t * 20.0) * 2.5
	# тень
	var sh: float = radius if kind != "brute" and kind != "boss" and kind != "boss_ray" else radius * 1.3
	draw_set_transform(Vector2(0.0, radius * 0.75), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, sh, Color(0.0, 0.0, 0.0, 0.42))
	draw_set_transform(Vector2.ZERO)
	if kind == "climber" and climb_state == "climb" and climb_entered:
		draw_line(Vector2.ZERO, Vector2(0.0, -radius - 34.0), Color(0.62, 0.60, 0.52, 0.6), 1.5)
		for sgn in [-1.0, 1.0]:
			draw_circle(Vector2(sgn * radius * 0.8, cy - radius * 0.9), 2.8,
				Color(0.72, 0.86, 0.90, 0.9))
	# силуэт: поворот по направлению на цель
	var ang: float = look.angle() if look.length() > 0.05 else PI * 0.5
	draw_set_transform(Vector2(0.0, cy), ang)
	_draw_figure(kind, body, eye, gun)
	draw_set_transform(Vector2.ZERO)

	if captive:
		# руки за спиной и белая тряпка: сразу видно, что его ведут, а не он воюет
		var sway: float = sin(t * 13.0) * 1.2
		draw_line(Vector2(-radius * 0.3, cy + 2.0), Vector2(-radius * 0.1, cy + 8.0 + sway),
			Color(0.36, 0.33, 0.30, 0.9), 2.0)
		draw_line(Vector2(radius * 0.3, cy + 2.0), Vector2(radius * 0.1, cy + 8.0 + sway),
			Color(0.36, 0.33, 0.30, 0.9), 2.0)
		draw_rect(Rect2(-3.0, cy - radius * 1.5, 6.0, 5.0), Color(0.92, 0.90, 0.84, 0.9))
	if kind == "runner" and rush_state == "wind":
		draw_line(Vector2.ZERO, look * 46.0, Color(0.95, 0.45, 0.35, 0.55), 2.0)
		draw_arc(Vector2.ZERO, radius + 7.0, 0.0, TAU, 18, Color(0.95, 0.55, 0.40, 0.6), 2.0)
	if kind == "mortar":
		draw_arc(Vector2(0.0, cy - radius * 0.4), radius * 1.35, PI * 1.15, PI * 1.7, 14,
			Color(0.95, 0.55, 0.30, 0.20 + 0.22 * (0.5 + 0.5 * sin(t * 4.0))), 2.0)
	if dash_state == "wind" and kind == "diver":
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 20, Color(0.75, 0.95, 0.85, 0.6), 2.0)
	if muzzle > 0.0 and kind == "shooter":
		draw_circle(look * (radius + 12.0), 5.0, Color(1.0, 0.85, 0.5, 0.9))
	# неуязвимый рывок: яркое кольцо, чтобы было видно, почему пули не берут
	if invuln_t > 0.0:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 22, Color(0.80, 0.95, 1.0, 0.7), 2.5)
		draw_arc(Vector2.ZERO, radius + 9.0, 0.0, TAU, 18, Color(0.65, 0.85, 1.0, 0.35), 1.5)
	# замах на рывок: линия, куда он пойдёт
	if kind == "runner" and rush_state == "wind":
		draw_line(Vector2.ZERO, look * 46.0, Color(0.95, 0.45, 0.35, 0.55), 2.0)
		draw_arc(Vector2.ZERO, radius + 7.0, 0.0, TAU, 18, Color(0.95, 0.55, 0.40, 0.6), 2.0)
	# верхолаз на стене: светлое кольцо, чтобы было видно, что он открыт
	if kind == "climber" and climb_state == "climb" and climb_entered:
		draw_arc(Vector2(0.0, cy), radius + 6.0, 0.0, TAU, 20, Color(0.75, 0.92, 1.0, 0.55), 2.0)
	if flash > 0.0:
		draw_circle(Vector2(0.0, cy), radius + 2.0, Color(1.0, 1.0, 1.0, 0.35 * flash))
