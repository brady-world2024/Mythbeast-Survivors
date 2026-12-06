extends "res://features/enemies/forest_slime.gd"
## A light scuttle presentation reuses the shared contact and elite warning behavior.

var _scuttle := 0.0
var _moving_blend := 0.0


func _animate(delta: float) -> void:
	var moving := not velocity.is_zero_approx()
	_moving_blend = move_toward(_moving_blend, float(moving), delta * 8.0)
	_scuttle = fposmod(_scuttle + delta * lerpf(3.2, 22.0, _moving_blend), TAU)
	_contact_pose = move_toward(_contact_pose, 0.0, delta * 6.0)
	var step := sin(_scuttle)
	var lift := absf(step) * lerpf(1.5, 4.5, _moving_blend)
	_body.position = Vector2(step * 1.8 * _moving_blend, -lift + _contact_pose * 2.0)
	_body.rotation = step * 0.073 * _moving_blend
	_body.scale = Vector2(1.0 + _contact_pose * 0.15, 1.0 - _contact_pose * 0.12)
	_shadow.scale = Vector2.ONE * (1.0 - 0.1 * absf(step) * _moving_blend)
