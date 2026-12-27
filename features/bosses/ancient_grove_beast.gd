extends "res://features/bosses/boss_actor.gd"
## A grove guardian with interruptible, telegraphed attacks.

enum State { DORMANT, CHASE, STOMP_WARNING, CHARGE_WARNING, CHARGING, RECOVERY, TRANSFORM, DEFEATED }

const Comfort = preload("res://features/presentation/comfort.gd")
const AreaCollision = preload("res://features/combat/silhouette/combat_silhouette.gd")

const IMPACT_DURATION := 0.38
const INTRO_REVEAL_SECONDS := 0.7
const RING_TINT := Color("#ffdb7e")
const WARNING_OUTLINE := Color("#91592f")
const CHARGE_TINT := Color("#ffd374")
const PHASE_TINT := Color("#ffe1a0")
const FROST_TINT := Color("#b4e7fa")
const FACE_GLOW := Color("#fffac8")
const LEAF_GLOW := Color("#dbe9aa")
const CHARGE_OFFSET := Vector2(0.0, -7.0)
const CHARGE_SCALE := Vector2(1.1, 0.92)
const CHARGE_TILT := 0.15

var attack_state := State.DORMANT

var _state_time := 0.0
var _contact_cooldown := 0.0
var _prefer_stomp := true
var _charge_direction := Vector2.ZERO
var _charge_left := 0.0
var _charge_warning_length := 0.0
var _impact_time := 0.0
var _body_clock := 0.0
var _defeat_fade := 0.0
var _hit_flash: Tween


func _begin_combat() -> void:
	_body_clock = 0.0
	_body.self_modulate.a = 1.0
	_change_state(State.CHASE, definition.first_attack_delay)


func _step_combat(delta: float) -> void:
	if _impact_time > 0.0:
		_impact_time = move_toward(_impact_time, 0.0, delta)
		queue_redraw()
	_contact_cooldown = move_toward(_contact_cooldown, 0.0, delta)

	_state_time = move_toward(_state_time, 0.0, delta)
	_body_clock += delta
	_update_pose()
	match attack_state:
		State.CHASE:
			_chase(delta)
		State.STOMP_WARNING:
			queue_redraw()
			if _state_time == 0.0:
				_resolve_stomp()
		State.CHARGE_WARNING:
			queue_redraw()
			if _state_time == 0.0:
				_change_state(State.CHARGING)
				presentation_cue.emit(&"boss_charge")
		State.CHARGING:
			_advance_charge(delta)
		State.RECOVERY, State.TRANSFORM:
			if attack_state == State.TRANSFORM:
				queue_redraw()
			if _state_time == 0.0:
				_resume_chase()


func _chase(delta: float) -> void:
	var offset := _target.global_position - global_position
	if _state_time == 0.0:
		_choose_attack(offset)
		return
	if absf(offset.x) > 4.0 and _body.flip_h != (offset.x < 0.0):
		var previous := AreaCollision.capture_pose(_body)
		_body.flip_h = offset.x < 0.0
		AreaCollision.retain_clear_pose(self, _body, previous)
	velocity = offset.normalized() * effective_move_speed()
	var collision := AreaCollision.move_actor(self, delta)
	if definition.contact_damage > 0 and _contact_cooldown == 0.0:
		var contact := collision if collision.get("actor") == _target else AreaCollision.overlap(self, _target, true)
		if not contact.is_empty():
			_contact_cooldown = definition.contact_interval
			_damage_target(definition.contact_damage, _impact_context(contact, offset.normalized()))


func _choose_attack(offset: Vector2) -> void:
	var can_stomp := offset.length_squared() <= definition.stomp_radius * definition.stomp_radius
	if _prefer_stomp and can_stomp:
		_prefer_stomp = false
		_change_state(State.STOMP_WARNING, definition.stomp_windup)
		return
	_prefer_stomp = true
	_charge_direction = offset.normalized() if not offset.is_zero_approx() else Vector2.DOWN
	_charge_warning_length = _charge_terrain_limit()
	if _charge_warning_length <= 8.0:
		if can_stomp:
			_change_state(State.STOMP_WARNING, definition.stomp_windup)
		else:
			_change_state(State.CHASE, 0.3)
		return
	_charge_left = _charge_warning_length
	_change_state(State.CHARGE_WARNING, definition.charge_windup)


func _charge_terrain_limit() -> float:
	var path := PhysicsShapeQueryParameters2D.new()
	path.shape = _footprint
	path.transform = global_transform
	path.motion = _charge_direction * definition.charge_distance
	path.collision_mask = WORLD_LAYER
	var result := get_world_2d().direct_space_state.cast_motion(path)
	if result.is_empty():
		return definition.charge_distance
	return definition.charge_distance * result[0]


func _resolve_stomp() -> void:
	_impact_time = IMPACT_DURATION
	_change_state(State.RECOVERY, definition.recovery_duration)
	presentation_cue.emit(&"boss_stomp")
	var point := AreaCollision.circle_contact(_target, global_position, definition.stomp_radius)
	if point.is_finite():
		_damage_target(definition.stomp_damage, _impact_context({"position": point},
			global_position.direction_to(_target.global_position)))


func _advance_charge(delta: float) -> void:
	var distance := minf(_charge_left, definition.charge_speed * _slow.multiplier * delta)
	velocity = _charge_direction * definition.charge_speed * _slow.multiplier
	var contact := AreaCollision.overlap(self, _target, true)
	if not contact.is_empty():
		_change_state(State.RECOVERY, definition.recovery_duration)
		_damage_target(definition.charge_damage, _impact_context(contact, _charge_direction))
		return
	var collision := AreaCollision.move_actor(self, delta, _charge_direction * distance, false)
	_charge_left -= distance
	if collision.get("actor") != null or bool(collision.get("wall", false)) or _charge_left <= 0.01:
		_change_state(State.RECOVERY, definition.recovery_duration)
		if collision.get("actor") == _target:
			_damage_target(definition.charge_damage, _impact_context(collision, _charge_direction))


func _impact_context(hit: Dictionary, direction: Vector2) -> Dictionary:
	var context := {"source": self, "category": &"boss_impact", "direction": direction, "contact_confirmed": true}
	if hit.has("position"):
		context["position"] = hit["position"]
	return context


func _resume_chase() -> void:
	var cooldown := definition.attack_cooldown
	if phase == 2:
		cooldown *= definition.phase_two_cooldown_multiplier
	_change_state(State.CHASE, cooldown)


func _change_state(next: State, time: float = 0.0) -> void:
	attack_state = next
	_state_time = time
	velocity = Vector2.ZERO
	_update_pose()
	queue_redraw()


func _clear_attack() -> void:
	_charge_left = 0.0
	_impact_time = 0.0
	queue_redraw()


func _begin_phase_two() -> void:
	_change_state(State.TRANSFORM, definition.phase_transform_duration)


func _on_damaged(_amount: int) -> void:
	if not Comfort.hit_flash:
		return
	if _hit_flash != null:
		_hit_flash.kill()
	_body.self_modulate = Color(1.16, 1.07, 1.04) if Comfort.reduced_effects else Color(1.45, 1.21, 1.12)
	_hit_flash = create_tween()
	_hit_flash.tween_property(_body, "self_modulate", Color.WHITE, 0.15)


func _begin_defeat() -> void:
	_change_state(State.DEFEATED)
	set_process(false)
	var fade := create_tween()
	fade.tween_property(_visual, "scale", Vector2(1.05, 0.87), 0.11)
	fade.tween_property(_visual, "scale", Vector2(0.87, 0.77), 0.32)
	fade.parallel().tween_property(_visual, "modulate:a", 0.0, 0.32)
	if not Comfort.reduced_effects:
		fade.parallel().tween_method(_set_defeat_fade, 1.0, 0.0, 0.32)
	fade.tween_callback(_finish_defeat)


func _set_defeat_fade(amount: float) -> void:
	_defeat_fade = amount
	queue_redraw()


func _update_body_tint() -> void:
	var base := PHASE_TINT if phase == 2 else Color.WHITE
	_body.modulate = base.lerp(FROST_TINT, 0.68) if _slow.multiplier < 1.0 else base
	queue_redraw()


func _process(delta: float) -> void:
	if attack_state != State.DORMANT:
		return
	_body_clock += delta
	_update_pose()
	queue_redraw()


func _update_pose() -> void:
	var previous := AreaCollision.capture_pose(_body)
	var stride := sin(_body_clock * 4.4)
	var moving := not velocity.is_zero_approx()
	var bounce := absf(stride) * (6.0 if moving else 2.2)
	_body.position.y = -bounce
	_body.rotation = stride * (0.04 if moving else 0.012)
	_body.scale = Vector2(1.0, 1.0 + stride * 0.025)
	match attack_state:
		State.DORMANT:
			var arrival := _intro_progress()
			_body.position.y = lerpf(-12.0, -bounce, arrival) if not Comfort.reduced_effects else 0.0
			_body.self_modulate.a = lerpf(0.55, 1.0, arrival)
		State.STOMP_WARNING:
			var windup := 1.0 - _state_time / definition.stomp_windup
			_body.position.y = -4.0 - windup * 12.0
			_body.scale = Vector2.ONE.lerp(Vector2(0.97, 1.08), windup)
		State.CHARGE_WARNING:
			var windup := 1.0 - _state_time / definition.charge_windup
			_body.position.y = 4.0 * windup
			_body.rotation = -_charge_direction.x * windup * 0.09
			_body.scale = Vector2.ONE.lerp(Vector2(1.12, 0.83), windup)
		State.CHARGING:
			_body.position = CHARGE_OFFSET
			_body.rotation = _charge_direction.x * CHARGE_TILT
			_body.scale = CHARGE_SCALE
		State.RECOVERY:
			var settle := _state_time / definition.recovery_duration
			_body.position.y = 4.0 * settle
			_body.scale = Vector2.ONE.lerp(Vector2(1.08, 0.91), settle)
		State.TRANSFORM:
			_body.position.y = -10.0 - absf(stride) * 4.0
	if _combat_active and attack_state != State.CHARGING:
		AreaCollision.retain_clear_pose(self, _body, previous)


func _draw() -> void:
	if attack_state == State.DEFEATED:
		_draw_defeat()
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 55.0, Color(0.2, 0.3, 0.24, 0.26), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if not _combat_active and attack_state != State.DORMANT:
		return
	match attack_state:
		State.DORMANT:
			_draw_intro()
		State.STOMP_WARNING:
			_draw_stomp_warning()
		State.CHARGE_WARNING:
			_draw_charge_warning()
		State.CHARGING:
			_draw_charge_trail()
		State.TRANSFORM:
			_draw_transformation()
	if phase == 2 and attack_state != State.TRANSFORM:
		for side in [-1.0, 1.0]:
			var angle := 0.0 if side > 0.0 else PI
			draw_arc(Vector2(0, -18), 84.0, angle - 0.30, angle + 0.30, 12, Color(LEAF_GLOW, 0.56), 3.0, true)
	if _impact_time > 0.0:
		var fade := _impact_time / IMPACT_DURATION
		var radius := lerpf(definition.stomp_radius, 38.0, fade)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(RING_TINT, fade * 0.9), 6.0, true)
		if not Comfort.reduced_effects:
			draw_arc(Vector2.ZERO, radius * 0.78, 0.0, TAU, 36, Color(FACE_GLOW, fade), 2.5, true)
	if _slow.multiplier < 1.0:
		for origin in [Vector2(-47.0, -57.0), Vector2(45.0, -70.0)]:
			for spoke in range(3):
				var arm := Vector2.from_angle(spoke * PI / 3.0) * 6.5
				draw_line(origin - arm, origin + arm, FROST_TINT, 2.0, true)


func _intro_progress() -> float:
	return 1.0 if Comfort.reduced_effects else clampf(_body_clock / INTRO_REVEAL_SECONDS, 0.0, 1.0)


func _draw_intro() -> void:
	var progress := _intro_progress()
	var radius := lerpf(44.0, 68.0, progress)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(LEAF_GLOW, 0.64), 2.0, true)
	for index in range(6):
		var spoke := Vector2.from_angle(index * TAU / 6.0)
		draw_line(spoke * (radius - 6.0), spoke * (radius + 5.0), Color(FACE_GLOW, progress * 0.88), 2.5, true)


func _draw_charge_trail() -> void:
	if Comfort.reduced_effects:
		return
	var lateral := _charge_direction.orthogonal()
	for across: float in [-27.0, 0.0, 27.0]:
		var tail := -_charge_direction * 55.0 + lateral * across
		draw_line(tail, tail - _charge_direction * 26.0, Color(CHARGE_TINT, 0.59), 3.0, true)


func _draw_defeat() -> void:
	if _defeat_fade <= 0.0:
		return
	var radius := lerpf(97.0, 48.0, _defeat_fade)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(LEAF_GLOW, _defeat_fade * 0.7), 3.0, true)
	for index in range(6):
		var spoke := Vector2.from_angle(index * TAU / 6.0)
		var center := spoke * (radius + 3.0)
		var edge := spoke.orthogonal() * 3.0
		draw_colored_polygon(PackedVector2Array([center + spoke * 5.0, center + edge, center - spoke * 5.0, center - edge]),
			Color(FACE_GLOW, _defeat_fade * 0.85))


func _draw_stomp_warning() -> void:
	var radius := definition.stomp_radius
	var progress := 1.0 - _state_time / definition.stomp_windup
	draw_circle(Vector2.ZERO, radius, Color(RING_TINT, 0.23), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 60, WARNING_OUTLINE, 6.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 60, RING_TINT, 3.0, true)
	draw_arc(Vector2.ZERO, lerpf(radius * 0.4, radius, progress), 0.0, TAU, 48, Color(RING_TINT, 0.72), 2.0, true)
	for index in range(12):
		var radial := Vector2.from_angle(index * TAU / 12.0)
		draw_line(radial * (radius - 11.0), radial * (radius - 4.0), FACE_GLOW, 3.0, true)


func _draw_charge_warning() -> void:
	var forward := _charge_direction
	var perpendicular := forward.orthogonal()
	var far := forward * _charge_warning_length
	var alpha := lerpf(0.48, 1.0, 1.0 - _state_time / definition.charge_windup)
	# Show the active body pose along the route. The center guide is directional only.
	var flip := Vector2(-1.0, 1.0) if _body.flip_h else Vector2.ONE
	for step in [0.5, 1.0]:
		draw_set_transform(far * step + CHARGE_OFFSET, forward.x * CHARGE_TILT, CHARGE_SCALE * flip)
		draw_texture_rect(_body.texture, _body.get_rect(), false, Color(CHARGE_TINT, alpha * 0.18 * step))
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2.ZERO, far, WARNING_OUTLINE, 5.0, true)
	draw_line(Vector2.ZERO, far, CHARGE_TINT, 2.5, true)
	draw_line(far - perpendicular * 14.0, far + perpendicular * 14.0, WARNING_OUTLINE, 5.0, true)
	draw_line(far - perpendicular * 14.0, far + perpendicular * 14.0, FACE_GLOW, 2.5, true)
	for index in range(1, 7):
		var middle := forward * (_charge_warning_length * index / 7.0)
		var tip := middle + forward * 11.0
		draw_line(middle - perpendicular * 8.0, tip, Color(FACE_GLOW, alpha), 3.0, true)
		draw_line(tip, middle + perpendicular * 8.0, Color(FACE_GLOW, alpha), 3.0, true)


func _draw_transformation() -> void:
	var progress := 1.0 - _state_time / definition.phase_transform_duration
	var radius := lerpf(45.0, 100.0, progress)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(RING_TINT, 0.95 - progress * 0.62), 4.0, true)
	if Comfort.reduced_effects:
		return
	for index in range(8):
		var angle := TAU * index / 8.0 + progress
		var position_on_ring := Vector2.from_angle(angle) * radius * 0.77 + Vector2(0, -28 - progress * 20.0)
		var tint := Color(LEAF_GLOW, 0.95 - progress * 0.48)
		draw_line(position_on_ring - Vector2(2, 4), position_on_ring + Vector2(2, 4), tint, 3.0, true)
