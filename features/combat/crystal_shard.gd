extends "res://features/combat/projectile.gd"
## Enemy shots use the shared sweep and the hero's accepted-hit path.

const Player = preload("res://features/player/player.gd")
const SPARK := Color("#ffedd0")
const FACET := Color("#e989ad")
const DRAW_HEIGHT := Vector2(0.0, -15.0)
var core_scale := 1.0

var _facing := Vector2.RIGHT


func launch(origin: Vector2, direction: Vector2, weapon: WeaponDefinition) -> void:
	super.launch(origin, direction, weapon)
	_facing = velocity.normalized()


func _damage_target(actor: Node2D, point: Vector2, direction: Vector2) -> bool:
	return actor is Player and actor.receive_damage(_damage, _hit_context(point, direction))


func _target_group() -> StringName:
	return &"player_hurtboxes"


func _core_pose() -> Transform2D:
	return Transform2D(velocity.angle(), Vector2.ONE * core_scale, 0.0, DRAW_HEIGHT)


func _draw() -> void:
	if _impact_remaining > 0.0:
		var fade := _impact_remaining / IMPACT_DURATION
		draw_arc(_impact_offset, lerpf(21.0, 9.0, fade), 0.0, TAU, 18, Color(SPARK, fade), 2.2, true)
		return
	var back := DRAW_HEIGHT - _facing * 10.0
	draw_line(DRAW_HEIGHT - _facing * 28.0, back, Color(FACET, 0.65), 4.0, true)
	_draw_core()
