extends "res://features/combat/projectile.gd"

const Comfort = preload("res://features/presentation/comfort.gd")


func _draw() -> void:
	if _impact_remaining > 0.0:
		var fade := _impact_remaining / IMPACT_DURATION
		draw_arc(VISUAL_HEIGHT, lerpf(14.0, 4.0, fade), 0.0, TAU, 18, Color(0.77, 0.96, 0.56, fade), 2.5, true)
		return
	draw_set_transform(VISUAL_HEIGHT, velocity.angle())
	if not Comfort.reduced_effects:
		draw_line(Vector2(-24, 0), Vector2(-4, 0), Color("a9df7580"), 4.0, true)
	var leaf := PackedVector2Array([Vector2(12, 0), Vector2(1, -5), Vector2(-8, -3),
		Vector2(-11, 0), Vector2(-8, 3), Vector2(1, 5)])
	draw_colored_polygon(leaf, Color("a3df75"))
	leaf.append(leaf[0])
	draw_polyline(leaf, Color("487e5c"), 1.8, true)
	draw_line(Vector2(-8, 0), Vector2(7, 0), Color("eafaad"), 1.3, true)
	draw_set_transform(Vector2.ZERO)
