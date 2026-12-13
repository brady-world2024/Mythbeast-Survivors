extends "res://features/enemies/enemy_actor.gd"

var _contact_cooldown := 0.0
var _contact_windup := 0.0
var _bounce_phase := 0.0
var _hop_strength := 0.0
var _contact_pose := 0.0


func _step_ai(delta: float) -> void:
	_contact_cooldown = move_toward(_contact_cooldown, 0.0, delta)
	var offset := target.global_position - global_position
	if _contact_windup > 0.0:
		_contact_windup = move_toward(_contact_windup, 0.0, delta)
		var contact := contact_with_player()
		if offset.length_squared() > definition.contact_range * definition.contact_range and contact.is_empty():
			_contact_windup = 0.0
		elif _contact_windup == 0.0:
			_contact_hit(contact)
		queue_redraw()
		return
	var movement := chase(offset, 0.0)
	if _contact_cooldown == 0.0:
		var contact := contact_with_player(movement)
		if contact.is_empty():
			return
		if elite != null and elite.warning_seconds > 0.0:
			_contact_windup = elite.warning_seconds
			velocity = Vector2.ZERO
			queue_redraw()
		else:
			_contact_hit(contact)


func _contact_hit(contact: Dictionary) -> void:
	_contact_cooldown = definition.contact_interval
	_contact_pose = 1.0
	if not contact.is_empty():
		_apply_player_hit(contact.position, &"melee")


func _draw() -> void:
	super._draw()
	if _contact_windup > 0.0 and health.is_alive():
		var progress := 1.0 - _contact_windup / elite.warning_seconds
		draw_circle(Vector2.ZERO, definition.contact_range, Color("#f6b874", 0.23 + progress * 0.20), true, -1.0, true)
		draw_arc(Vector2.ZERO, definition.contact_range, 0.0, TAU, 36, Color("#9c563d"), 3.0, true)


func _animate(delta: float) -> void:
	var speed_ratio := 0.0
	if not velocity.is_zero_approx():
		speed_ratio = minf(velocity.length() / definition.move_speed, 1.0)
	_hop_strength = move_toward(_hop_strength, speed_ratio, 8.0 * delta)
	_contact_pose = move_toward(_contact_pose, 0.0, 5.0 * delta)
	_bounce_phase = fposmod(_bounce_phase + delta * lerpf(0.8, 2.2, _hop_strength), 1.0)
	var lift := sin(PI * _bounce_phase)
	var squash := 0.07 - 0.14 * lift + 0.13 * _contact_pose
	_body.position.y = -lift * lerpf(2.0, 8.0, _hop_strength)
	_body.scale = Vector2(1.0 + squash, 1.0 - squash)
	_shadow.scale = Vector2.ONE * (1.0 - 0.12 * lift * _hop_strength)
