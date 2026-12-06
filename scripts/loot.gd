extends Node2D
## Лут: лежит на земле. Подбор считает хост, у клиента — только картинка.

var squad = null
var kind := "medkit"
var up_id := ""
var life := 20.0
var ghost := false
var net_id := 0
var taken := false
var t := 0.0


func _ready() -> void:
	if kind == "upgrade":
		life = 90.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	t += delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if not ghost and squad != null and not taken:
		var reach := 34.0 if kind == "upgrade" else 27.0
		for p in squad.players:
			if not is_instance_valid(p) or p.downed:
				continue
			if squad.has_method("_fighter_active") and not squad._fighter_active(p):
				continue
			if p.global_position.distance_to(global_position) < reach:
				squad.take_loot(self)
				return
	queue_redraw()


func _draw() -> void:
	var a := 1.0
	if life < 4.0:
		a = 0.35 + 0.65 * absf(sin(t * 9.0))

	draw_set_transform(Vector2(0.0, 8.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 12.0, Color(0.0, 0.0, 0.0, 0.4 * a))
	draw_set_transform(Vector2.ZERO)

	var col := Color(0.86, 0.86, 0.80, a)
	match kind:
		"ammo":
			col = Color(0.82, 0.68, 0.32, a)
		"grenade":
			col = Color(0.48, 0.62, 0.38, a)
		"letter":
			col = Color(0.90, 0.88, 0.78, a)
		"upgrade":
			col = Color(0.98, 0.82, 0.42, a)
			# трофей с главаря светится заметно сильнее обычного лута
			var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
			draw_circle(Vector2.ZERO, 22.0 + pulse * 4.0, Color(0.98, 0.78, 0.40, 0.12))
			draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 24, Color(0.98, 0.82, 0.45, 0.55), 2.0)

	draw_rect(Rect2(-9.0, -7.0, 18.0, 14.0), col.darkened(0.62))
	draw_rect(Rect2(-9.0, -7.0, 18.0, 14.0), col, false, 1.5)
	match kind:
		"upgrade":
			# ромб — «предмет с босса»
			var pts := PackedVector2Array([
				Vector2(0.0, -6.0), Vector2(6.0, 0.0), Vector2(0.0, 6.0), Vector2(-6.0, 0.0),
			])
			draw_colored_polygon(pts, col)
		"medkit":
			draw_rect(Rect2(-1.8, -4.5, 3.6, 9.0), col)
			draw_rect(Rect2(-4.5, -1.8, 9.0, 3.6), col)
		"ammo":
			for i in 3:
				draw_rect(Rect2(-6.0 + float(i) * 4.0, -4.0, 2.2, 8.0), col)
		"grenade":
			draw_circle(Vector2(0.0, 0.0), 4.5, col)
			draw_line(Vector2(0.0, -5.0), Vector2(3.5, -8.0), col, 1.5)
		"letter":
			draw_rect(Rect2(-7.0, -5.0, 14.0, 10.0), col)
			draw_line(Vector2(-7.0, -5.0), Vector2(0.0, 1.0), col.darkened(0.55), 1.2)
			draw_line(Vector2(7.0, -5.0), Vector2(0.0, 1.0), col.darkened(0.55), 1.2)

	draw_arc(Vector2.ZERO, 13.0, PI * 1.1, PI * 1.7, 10, Color(1.0, 0.95, 0.8, 0.18 * a), 1.5)
