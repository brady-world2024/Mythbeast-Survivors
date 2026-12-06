extends "res://features/combat/projectile.gd"

signal enemy_hit(enemy: Node2D, origin: Vector2, damage: int)

const Comfort = preload("res://features/presentation/comfort.gd")

const VIOLET := Color("764bb1")
const LAVENDER := Color("cbb1ff")
const PALE_GOLD := Color("fff1c9")

var _visual_scale := 1.0
var _echo_visual := false


func set_visual_rank(rank: int) -> void:
	_visual_scale = 1.0 + clampi(rank - 1, 0, 4) * 0.06


func set_echo_visual() -> void:
	_echo_visual = true


func _on_impact() -> void:
	remove_from_group(&"arcane_bolts")


func _on_enemy_hit(enemy: Node2D, origin: Vector2, amount: int) -> void:
	enemy_hit.emit(enemy, origin, amount)


func _draw() -> void:
	if _impact_remaining > 0.0:
		_draw_impact()
		return
	var trail := VISUAL_HEIGHT - velocity.normalized() * 24.0
	draw_line(trail, VISUAL_HEIGHT, Color(LAVENDER, 0.42), 8.0, true)
	if not Comfort.reduced_effects:
		draw_line(trail.lerp(VISUAL_HEIGHT, 0.5), VISUAL_HEIGHT, Color(VIOLET, 0.62), 3.0, true)
		draw_circle(VISUAL_HEIGHT, 15.0 * _visual_scale, Color(LAVENDER, 0.3), true, -1.0, true)
	draw_circle(VISUAL_HEIGHT, 9.0 * _visual_scale, VIOLET, true, -1.0, true)
	draw_circle(VISUAL_HEIGHT, 6.0 * _visual_scale, Color("e3edff") if _echo_visual else LAVENDER, true, -1.0, true)
	draw_circle(VISUAL_HEIGHT + Vector2(-2, -2), 3.0, PALE_GOLD, true, -1.0, true)
	if _echo_visual and not Comfort.reduced_effects:
		var star := trail.lerp(VISUAL_HEIGHT, 0.35) + Vector2(0, -5)
		draw_line(star - Vector2(5, 0), star + Vector2(5, 0), PALE_GOLD, 1.6, true)
		draw_line(star - Vector2(0, 5), star + Vector2(0, 5), PALE_GOLD, 1.6, true)


func _draw_impact() -> void:
	var fade := _impact_remaining / IMPACT_DURATION
	var spread := lerpf(24.0, 8.0, fade) * _visual_scale
	draw_arc(VISUAL_HEIGHT, spread, 0.0, TAU, 24, Color(LAVENDER, fade), 3.0, true)
	draw_circle(VISUAL_HEIGHT, 9.0, Color(PALE_GOLD, fade), true, -1.0, true)
	if Comfort.reduced_effects:
		return
	for spark in range(4):
		var direction := Vector2.from_angle(spark * TAU / 4.0 + 0.45)
		var point := VISUAL_HEIGHT + direction * spread
		draw_line(point, point + direction * 6.0, Color(PALE_GOLD, fade), 2.5, true)
