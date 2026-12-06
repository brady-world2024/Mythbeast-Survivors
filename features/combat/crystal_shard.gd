extends "res://features/combat/projectile.gd"
## Enemy shots use the shared sweep and the hero's accepted-hit path.

const Player = preload("res://features/player/player.gd")
const SPARK := Color("#ffedd0")
const EDGE := Color("#634574")
const FACET := Color("#e989ad")
const DRAW_HEIGHT := Vector2(0.0, -15.0)

var _facing := Vector2.RIGHT


func launch(origin: Vector2, direction: Vector2, weapon: WeaponDefinition) -> void:
	super.launch(origin, direction, weapon)
	_facing = velocity.normalized()


func _damage_target(actor: Node2D) -> void:
	if actor is Player:
		actor.receive_damage(_damage)


func _draw() -> void:
	if _impact_remaining > 0.0:
		var fade := _impact_remaining / IMPACT_DURATION
		draw_arc(DRAW_HEIGHT, lerpf(21.0, 9.0, fade), 0.0, TAU, 18, Color(SPARK, fade), 2.2, true)
		return
	var side := _facing.orthogonal()
	var tip := DRAW_HEIGHT + _facing * 14.0
	var left := DRAW_HEIGHT + side * 6.0
	var back := DRAW_HEIGHT - _facing * 10.0
	var right := DRAW_HEIGHT - side * 6.0
	draw_line(DRAW_HEIGHT - _facing * 28.0, back, Color(FACET, 0.65), 4.0, true)
	draw_colored_polygon(PackedVector2Array([tip, left, back, right]), FACET)
	draw_polyline(PackedVector2Array([tip, left, back, right, tip]), EDGE, 2.2, true)
	draw_colored_polygon(PackedVector2Array([tip, right, DRAW_HEIGHT]), SPARK)
