extends "res://features/combat/projectile.gd"

const Comfort = preload("res://features/presentation/comfort.gd")


func _draw() -> void:
	if _impact_remaining > 0.0:
		var fade := _impact_remaining / IMPACT_DURATION
		draw_arc(_impact_offset, lerpf(14.0, 4.0, fade), 0.0, TAU, 18, Color(0.77, 0.96, 0.56, fade), 2.5, true)
		return
	draw_set_transform(VISUAL_HEIGHT, velocity.angle())
	if not Comfort.reduced_effects:
		draw_line(Vector2(-24, 0), Vector2(-4, 0), Color("a9df7580"), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	_draw_core()
