extends Area2D
## Пуля. Своя — бьёт врагов и своих. Вражеская — бьёт только бойцов.
## ghost = копия на клиенте: только летит, ничего не решает.

var squad = null
var shooter := 0
var vel := Vector2.ZERO
var life := 1.25
var ghost := false
var dead := false       # уже сработала: вторая цель в том же кадре — не наша
var from_enemy := false
var ignore_walls := false
var curve := 0.0        # радиан в секунду: пуля летит по дуге (веер «Солнца»)


func setup(p_squad, p_shooter: int, dir: Vector2, p_from_enemy := false, p_ignore_walls := false,
		p_life := 0.0, p_speed := 0.0) -> void:
	squad = p_squad
	shooter = p_shooter
	from_enemy = p_from_enemy
	ignore_walls = p_ignore_walls
	var spd: float = 520.0 if from_enemy else 920.0
	if p_speed > 0.0:
		spd = p_speed
	vel = dir.normalized() * spd
	if from_enemy:
		life = 1.6
	if p_life > 0.0:
		life = p_life


func _ready() -> void:
	if ghost:
		collision_layer = 0
		collision_mask = 0
		monitoring = false
	else:
		collision_layer = 8
		if from_enemy:
			# атаки боссов проходят сквозь мешки: укрытие от них не спасает
			collision_mask = 2 if ignore_walls else (1 | 2)
		else:
			collision_mask = 1 | 2 | 4
		monitoring = true
		var cs := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = 4.5
		cs.shape = c
		add_child(cs)
		body_entered.connect(_on_body_entered)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if curve != 0.0:
		# веер «Солнца» закручивается: каждую пулю ведёт по дуге
		vel = vel.rotated(curve * delta)
	# в воде пуля вязнет: скорость падает, а с ней и дальность
	var k: float = squad.bullet_water(global_position) if squad != null else 1.0
	position += vel * delta * k
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if ghost or squad == null or dead:
		return
	# одна пуля — одно попадание: queue_free откладывается до конца кадра,
	# и без флага пуля успевала ударить два тела сразу
	dead = true
	set_deferred("monitoring", false)
	if from_enemy:
		if body.is_in_group("walls"):
			squad._fx_impact(global_position, vel)
			queue_free()
		elif body.is_in_group("players"):
			squad.on_enemy_bullet(body, global_position)
			queue_free()
		return
	if body.is_in_group("walls"):
		squad.on_bullet_wall(global_position, vel)
		queue_free()
	elif body.is_in_group("enemies"):
		squad.on_bullet_enemy(body, global_position, vel)
		queue_free()
	elif body.is_in_group("players"):
		if int(body.index) == shooter:
			return
		squad.on_bullet_friend(body, global_position, vel)
		queue_free()


func _draw() -> void:
	var dir := vel.normalized()
	if from_enemy:
		draw_line(-dir * 22.0, Vector2.ZERO, Color(1.0, 0.45, 0.30, 0.35), 1.5)
		draw_line(-dir * 12.0, Vector2.ZERO, Color(1.0, 0.62, 0.40, 0.9), 2.5)
		draw_circle(Vector2.ZERO, 2.2, Color(1.0, 0.82, 0.55))
		return
	draw_line(-dir * 26.0, Vector2.ZERO, Color(1.0, 0.9, 0.6, 0.35), 1.5)
	draw_line(-dir * 15.0, Vector2.ZERO, Color(1.0, 0.95, 0.78, 0.9), 2.5)
	draw_circle(Vector2.ZERO, 2.2, Color(1.0, 0.98, 0.9))
