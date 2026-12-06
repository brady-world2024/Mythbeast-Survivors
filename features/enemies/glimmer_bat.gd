extends "res://features/enemies/swift_fangling.gd"
## Bat movement drifts around its direct approach and commits to the existing swoop path.

var _hover := 0.0
var _glide := 0.0


func _step_ai(delta: float) -> void:
	_glide = fposmod(_glide + delta * 2.8, TAU)
	super._step_ai(delta)


func chase(offset: Vector2, stop_distance: float) -> void:
	var angle := sin(_glide) * 0.23
	super.chase(offset.rotated(angle), stop_distance)


func _animate(delta: float) -> void:
	var flap_speed := 8.5 if _stage == AttackStage.WIND_UP else 12.0
	_hover = fposmod(_hover + delta * flap_speed, TAU)
	var flap := sin(_hover)
	_body.position.y = -9.5 - flap * (2.0 if Comfort.reduced_effects else 4.0)
	_body.scale = Vector2(1.0 + flap * 0.065, 1.0 - flap * 0.08)
	_body.rotation = flap * 0.04
	if _stage == AttackStage.WIND_UP:
		var charge := 1.0 - _stage_remaining / _attack_warning()
		_body.position.y -= charge * 7.0
		_body.scale *= Vector2(1.0 + charge * 0.22, 1.0 - charge * 0.16)
	elif _stage == AttackStage.LUNGE:
		_body.position.y = -5.0
		_body.rotation = _aim.x * 0.16
		_body.scale = Vector2(1.17, 0.84)
	_shadow.scale = Vector2.ONE * (0.86 + flap * 0.04)
