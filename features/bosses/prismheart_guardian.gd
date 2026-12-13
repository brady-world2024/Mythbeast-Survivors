extends "res://features/bosses/boss_actor.gd"
## The caverns guardian commits to one readable attack at a time.

enum State { DORMANT, APPROACH, LANCE_WARNING, LANCE_FLIGHT, SHARDFALL_WARNING,
	RESONANCE_WARNING, RESONANCE_WAVE, RECOVERY, TRANSFORM, DEFEATED }

const PrismheartDefinition = preload("res://data/definitions/prismheart_definition.gd")
const Projectile = preload("res://features/combat/projectile.gd")
const CrystalShard = preload("res://features/combat/crystal_shard.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const AreaCollision = preload("res://features/combat/silhouette/combat_silhouette.gd")

const PHASE_ONE := [State.LANCE_WARNING, State.SHARDFALL_WARNING]
const PHASE_TWO := [State.RESONANCE_WARNING, State.LANCE_WARNING, State.SHARDFALL_WARNING]
const SHADOW := Color("#24264961")
const EDGE := Color("#432d67")
const LANCE_TINT := Color("#ffaedf")
const SHARD_TINT := Color("#ffceba")
const WAVE_TINT := Color("#f2adeb")
const GAP_TINT := Color("#a4f7ff")
const BRIGHT := Color("#fff7e8")
const PHASE_TINT := Color("#edafff")
const FROST_TINT := Color("#b4e7fa")
const SHARD_IMPACT_TIME := 0.28
const WAVE_START := 34.0
const WALK_FOOTPRINT := 16.0
const LANCE_ART := preload("res://assets/combat/shard_core.svg")

@onready var _config := definition as PrismheartDefinition

var attack_state := State.DORMANT

var _remaining := 0.0
var _next_attack := 0
var _clock := 0.0
var _origin := Vector2.ZERO
var _lance_direction := Vector2.RIGHT
var _lance_distance := 0.0
var _lance: Projectile
var _weapon := WeaponDefinition.new()
var _cast_circle := CircleShape2D.new()
var _motion_query := PhysicsShapeQueryParameters2D.new()
var _shard_points := PackedVector2Array()
var _impact_left := 0.0
var _gap_angle := 0.0
var _wave_radius := WAVE_START
var _wave_hit := false
var _defeat_glow := 0.0
var _hit_flash: Tween


func _ready() -> void:
	super._ready()
	_motion_query.shape = _cast_circle
	_motion_query.collision_mask = WORLD_LAYER


func configure_arena(bounds: Rect2) -> void:
	var changed := not bounds.is_equal_approx(_arena_bounds)
	super.configure_arena(bounds)
	if changed and _combat_active and attack_state not in [State.APPROACH, State.TRANSFORM, State.RECOVERY]:
		_clear_attack()
		_change_state(State.RECOVERY, definition.recovery_duration)


func _begin_combat() -> void:
	_clock = 0.0
	_body.self_modulate.a = 1.0
	_change_state(State.APPROACH, definition.first_attack_delay)


func _step_combat(delta: float) -> void:
	if _impact_left > 0.0:
		_impact_left = move_toward(_impact_left, 0.0, delta)
		queue_redraw()
	_remaining = move_toward(_remaining, 0.0, delta)
	_clock += delta
	_update_pose()
	match attack_state:
		State.APPROACH:
			if _remaining == 0.0:
				_choose_attack()
			else:
				velocity = global_position.direction_to(_target.global_position) * effective_move_speed()
				AreaCollision.move_actor(self, delta)
		State.LANCE_WARNING:
			if _remaining == 0.0:
				_launch_lance()
		State.LANCE_FLIGHT:
			if not is_instance_valid(_lance) or _lance.is_queued_for_deletion():
				_change_state(State.RECOVERY, definition.recovery_duration)
		State.SHARDFALL_WARNING:
			if _remaining == 0.0:
				_resolve_shardfall()
		State.RESONANCE_WARNING:
			if _remaining == 0.0:
				_wave_radius = WAVE_START
				_wave_hit = false
				_change_state(State.RESONANCE_WAVE)
				presentation_cue.emit(&"boss_charge")
		State.RESONANCE_WAVE:
			_advance_wave(delta)
		State.RECOVERY, State.TRANSFORM:
			if _remaining == 0.0:
				var cooldown := definition.attack_cooldown
				if phase == 2:
					cooldown *= definition.phase_two_cooldown_multiplier
				_change_state(State.APPROACH, cooldown)
	if attack_state not in [State.APPROACH, State.RECOVERY]:
		queue_redraw()


func _choose_attack() -> void:
	var schedule := PHASE_TWO if phase == 2 else PHASE_ONE
	var requested: int = schedule[_next_attack % schedule.size()]
	_next_attack += 1
	match requested:
		State.LANCE_WARNING:
			if _prepare_lance():
				return
			if _prepare_shardfall():
				return
		State.SHARDFALL_WARNING:
			if _prepare_shardfall():
				return
		State.RESONANCE_WARNING:
			_prepare_resonance()
			return
	_change_state(State.APPROACH, 0.3)


func _prepare_lance() -> bool:
	_lance_direction = global_position.direction_to(_target.global_position)
	if _lance_direction.is_zero_approx() or _config.lance_projectile == null:
		return false
	_origin = global_position + _lance_direction * spawn_radius * 0.66
	var core_start := _origin + CrystalShard.DRAW_HEIGHT
	if not _ground_clear(core_start, _config.lance_radius):
		return false
	var limit := _terrain_limit(core_start, _lance_direction, _config.lance_range, _config.lance_radius)
	_lance_distance = limit
	if _lance_distance <= _config.lance_radius:
		return false
	_change_state(State.LANCE_WARNING, _config.lance_windup)
	return true


func _launch_lance() -> void:
	_lance = _config.lance_projectile.instantiate() as Projectile
	if _lance == null:
		_change_state(State.RECOVERY, definition.recovery_duration)
		return
	var body_shape := _lance.get_node("CollisionShape2D") as CollisionShape2D
	var lance_shape := CircleShape2D.new()
	lance_shape.radius = _config.lance_radius
	body_shape.shape = lance_shape
	_weapon.damage = _scaled_damage(_config.lance_damage)
	_weapon.projectile_speed = _config.lance_speed
	_weapon.projectile_lifetime = _lance_distance / _config.lance_speed
	_lance.modulate = Color(0.88, 0.91, 1.21)
	add_child(_lance)
	_lance.launch(_origin, _lance_direction, _weapon)
	_change_state(State.LANCE_FLIGHT)
	presentation_cue.emit(&"boss_charge")


func _prepare_shardfall() -> bool:
	_shard_points.clear()
	var radius := _config.shard_radius
	var field := _arena_bounds
	if not field.has_area():
		field = Rect2(global_position - Vector2(270, 480), Vector2(540, 960))
	var playable := field.grow(-radius - 5.0)
	if not playable.has_area():
		return false
	var target_point := _target.global_position.clamp(playable.position, playable.end)
	_admit_shard(target_point)
	var spacing := radius * 2.0 + 38.0
	var bearing := global_position.angle_to_point(target_point)
	for index in range(8):
		if _shard_points.size() >= _config.shard_count:
			break
		var offset := Vector2.from_angle(bearing + PI / 2.0 + TAU * float(index) / 8.0) * spacing
		_admit_shard((target_point + offset).clamp(playable.position, playable.end))
	if _shard_points.is_empty():
		return false
	_change_state(State.SHARDFALL_WARNING, _config.shard_windup)
	return true


func _admit_shard(point: Vector2) -> void:
	var spacing := _config.shard_radius * 2.0 + 18.0
	for existing in _shard_points:
		if existing.distance_squared_to(point) < spacing * spacing:
			return
	if _ground_clear(point, _config.shard_radius):
		_shard_points.append(point)


func _resolve_shardfall() -> void:
	_impact_left = SHARD_IMPACT_TIME
	_change_state(State.RECOVERY, definition.recovery_duration)
	presentation_cue.emit(&"boss_stomp")
	for point in _shard_points:
		var contact := AreaCollision.circle_contact(_target, point, _config.shard_radius)
		if contact.is_finite():
			_damage_target(_config.shard_damage, _area_context(point, contact))
			break


func _prepare_resonance() -> void:
	_origin = global_position
	var body_center := AreaCollision.bounds(_target).get_center()
	var center_offset := body_center - _target.global_position
	var offset := body_center - _origin
	_gap_angle = offset.angle()
	var angle_step := _gap_half_angle() + 0.17
	# Find a nearby walkable sector. A corner can make one side of the ring inaccessible.
	for side: float in [1.0, -1.0]:
		var trial := offset.angle() + angle_step * side
		var target := _origin + Vector2.from_angle(trial) * maxf(offset.length(), 135.0) - center_offset
		if not _ground_clear(target, WALK_FOOTPRINT):
			continue
		var step := target - _target.global_position
		if _terrain_limit(_target.global_position, step.normalized(), step.length(), WALK_FOOTPRINT) + 1.0 >= step.length():
			_gap_angle = trial
			break
	_change_state(State.RESONANCE_WARNING, _config.burst_windup)


func _advance_wave(delta: float) -> void:
	var prior := _wave_radius
	_wave_radius = minf(_config.burst_radius, _wave_radius + _config.burst_speed * delta)
	var band := _config.burst_width * 0.5
	if not _wave_hit:
		var contact := AreaCollision.ring_contact(_target, _origin, maxf(0.0, prior - band),
			_wave_radius + band, _gap_angle, _gap_half_angle())
		if contact.is_finite():
			_wave_hit = true
			_damage_target(_config.burst_damage, _area_context(_origin, contact))
	if _wave_radius >= _config.burst_radius and attack_state == State.RESONANCE_WAVE:
		_change_state(State.RECOVERY, definition.recovery_duration)


func _gap_half_angle() -> float:
	return deg_to_rad(_config.burst_gap_degrees) * 0.5


func _area_context(origin: Vector2, contact: Vector2) -> Dictionary:
	return {"source": self, "category": &"boss_impact", "direction": origin.direction_to(_target.global_position),
		"contact_confirmed": true, "position": contact}


func _ground_clear(point: Vector2, radius: float) -> bool:
	if _arena_bounds.has_area() and not _arena_bounds.grow(-radius).has_point(point):
		return false
	_cast_circle.radius = radius
	_motion_query.transform = Transform2D(0.0, point)
	_motion_query.motion = Vector2.ZERO
	return get_world_2d().direct_space_state.intersect_shape(_motion_query, 1).is_empty()


func _terrain_limit(from: Vector2, direction: Vector2, distance: float, radius: float) -> float:
	_cast_circle.radius = radius
	_motion_query.transform = Transform2D(0.0, from)
	_motion_query.motion = direction * distance
	var fractions := get_world_2d().direct_space_state.cast_motion(_motion_query)
	var clear_distance := distance if fractions.is_empty() else distance * fractions[0]
	if _arena_bounds.has_area():
		var field := _arena_bounds.grow(-radius)
		if not is_zero_approx(direction.x):
			var side := field.end.x if direction.x > 0.0 else field.position.x
			clear_distance = minf(clear_distance, (side - from.x) / direction.x)
		if not is_zero_approx(direction.y):
			var side := field.end.y if direction.y > 0.0 else field.position.y
			clear_distance = minf(clear_distance, (side - from.y) / direction.y)
	return maxf(0.0, clear_distance)


func _change_state(next: State, duration: float = 0.0) -> void:
	attack_state = next
	_remaining = duration
	velocity = Vector2.ZERO
	_update_pose()
	queue_redraw()


func _clear_attack() -> void:
	if is_instance_valid(_lance):
		_lance.hide()
		_lance.set_physics_process(false)
		_lance.queue_free()
	_lance = null
	_shard_points.clear()
	_impact_left = 0.0
	_wave_radius = WAVE_START
	_wave_hit = false
	queue_redraw()


func _begin_phase_two() -> void:
	_next_attack = 0
	_change_state(State.TRANSFORM, definition.phase_transform_duration)


func _on_damaged(_amount: int) -> void:
	if not Comfort.hit_flash:
		return
	if _hit_flash != null:
		_hit_flash.kill()
	_body.self_modulate = Color("#f7d0ff") if Comfort.reduced_effects else Color(1.25, 0.86, 1.2)
	_hit_flash = create_tween()
	_hit_flash.tween_property(_body, "self_modulate", Color.WHITE, 0.14)


func _begin_defeat() -> void:
	_change_state(State.DEFEATED)
	set_process(false)
	_defeat_glow = 1.0
	var dissolve := create_tween()
	dissolve.tween_property(_visual, "scale", Vector2(1.04, 0.9), 0.1)
	dissolve.tween_property(_visual, "scale", Vector2(0.84, 0.77), 0.33)
	dissolve.parallel().tween_property(_visual, "modulate:a", 0.0, 0.33)
	dissolve.parallel().tween_method(_set_defeat_glow, 1.0, 0.0, 0.33)
	dissolve.tween_callback(_finish_defeat)


func _set_defeat_glow(glow: float) -> void:
	_defeat_glow = glow
	queue_redraw()


func _update_body_tint() -> void:
	var base := PHASE_TINT if phase == 2 else Color.WHITE
	_body.modulate = base.lerp(FROST_TINT, 0.66) if _slow.multiplier < 1.0 else base


func _process(delta: float) -> void:
	if attack_state != State.DORMANT:
		return
	_clock += delta
	_update_pose()


func _update_pose() -> void:
	var previous := AreaCollision.capture_pose(_body)
	var step := sin(_clock * 4.0)
	var bounce := absf(step) * (4.4 if not velocity.is_zero_approx() else 1.8)
	_body.position.y = -bounce
	if attack_state == State.DORMANT:
		var arrive := clampf(_clock * 1.65, 0.0, 1.0)
		_body.self_modulate.a = lerpf(0.63, 1.0, arrive)
	_body.scale = Vector2(1.0, 1.0 + step * 0.018)
	if _combat_active:
		AreaCollision.retain_clear_pose(self, _body, previous)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.43))
	draw_circle(Vector2.ZERO, 58.0, SHADOW, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if attack_state == State.DEFEATED:
		_draw_crystals(lerpf(102.0, 52.0, _defeat_glow), _defeat_glow)
		return
	if attack_state == State.DORMANT:
		_draw_crystals(64.0, 0.7)
	if not _combat_active:
		return
	match attack_state:
		State.LANCE_WARNING:
			_draw_lance_lane()
		State.SHARDFALL_WARNING:
			_draw_shards(1.0 - _remaining / _config.shard_windup, false)
		State.RESONANCE_WARNING:
			_draw_resonance_warning()
		State.RESONANCE_WAVE:
			_draw_wave(to_local(_origin), _wave_radius, 1.0)
		State.TRANSFORM:
			var fade := _remaining / definition.phase_transform_duration
			_draw_crystals(lerpf(112.0, 50.0, fade), fade)
	if _impact_left > 0.0:
		_draw_shards(_impact_left / SHARD_IMPACT_TIME, true)


func _draw_lance_lane() -> void:
	var start := to_local(_origin + CrystalShard.DRAW_HEIGHT)
	var finish := start + _lance_direction * _lance_distance
	var mask := AreaCollision.texture_mask(LANCE_ART)
	var center := LANCE_ART.get_size() * 0.5
	draw_set_transform(start, _lance_direction.angle())
	for cell in mask.rectangles:
		var lane := Rect2(cell.position - center, cell.size + Vector2(_lance_distance, 0.0))
		draw_rect(lane, Color(LANCE_TINT, 0.38))
	for edge_y in [mask.bounds.position.y - center.y, mask.bounds.end.y - center.y]:
		var side := Vector2(0.0, edge_y)
		draw_line(side, side + Vector2(_lance_distance, 0.0), EDGE, 3.5, true)
		draw_line(side, side + Vector2(_lance_distance, 0.0), LANCE_TINT, 1.5, true)
	draw_texture(LANCE_ART, Vector2(_lance_distance, 0.0) - center, Color(LANCE_TINT, 0.8))
	draw_set_transform(Vector2.ZERO)
	var fill := 1.0 - _remaining / _config.lance_windup
	draw_line(start, start.lerp(finish, fill), BRIGHT, 2.4, true)
	var chevron := _lance_direction.orthogonal() * 4.0
	for index in range(1, 5):
		var tip := start.lerp(finish, index / 5.0)
		var rear := tip - _lance_direction * 8.0
		draw_line(rear + chevron, tip, BRIGHT, 2.0, true)
		draw_line(rear - chevron, tip, BRIGHT, 2.0, true)


func _draw_shards(progress: float, impact: bool) -> void:
	var radius := _config.shard_radius
	for point in _shard_points:
		var center := to_local(point)
		var alpha := progress if impact else 0.9
		draw_circle(center, radius, Color(SHARD_TINT, alpha * 0.26), true, -1.0, true)
		draw_arc(center, radius, 0.0, TAU, 32, Color(EDGE, alpha), 6.0, true)
		draw_arc(center, radius, 0.0, TAU, 32, Color(SHARD_TINT, alpha), 3.0, true)
		draw_arc(center, radius * (0.33 + 0.67 * progress), 0.0, TAU, 32, Color(BRIGHT, alpha * 0.83), 2.0, true)
		if impact:
			var upper := center - Vector2(0, 38.0 + 24.0 * progress)
			draw_colored_polygon(PackedVector2Array([center, upper + Vector2(9, 7),
				upper, upper - Vector2(8, -7)]), Color(BRIGHT, progress))


func _draw_resonance_warning() -> void:
	var center := to_local(_origin)
	var radius := WAVE_START + 46.0
	var progress := 1.0 - _remaining / _config.burst_windup
	_draw_wave(center, lerpf(WAVE_START, radius, progress), 0.68)
	var gap := _gap_half_angle()
	var lane := _config.burst_radius
	var left := Vector2.from_angle(_gap_angle - gap)
	var right := Vector2.from_angle(_gap_angle + gap)
	var segments := PackedVector2Array([center + left * WAVE_START])
	for index in range(13):
		segments.append(center + Vector2.from_angle(lerpf(_gap_angle - gap, _gap_angle + gap,
			index / 12.0)) * lane)
	segments.append(center + right * WAVE_START)
	draw_colored_polygon(segments, Color(GAP_TINT, 0.12))
	for d in [left, right]:
		draw_line(center + d * WAVE_START, center + d * lane, Color(EDGE, 0.68), 4.0, true)
		draw_line(center + d * WAVE_START, center + d * lane, GAP_TINT, 2.0, true)
	draw_arc(center, lane, _gap_angle - gap, _gap_angle + gap, 16, Color(GAP_TINT, 0.63), 2.5, true)


func _draw_wave(center: Vector2, radius: float, strength: float) -> void:
	var gap := _gap_half_angle()
	var first := _gap_angle + gap
	var last := _gap_angle + TAU - gap
	var width := _config.burst_width
	draw_arc(center, radius, first, last, 72, Color(EDGE, strength * 0.91), width, true)
	draw_arc(center, radius, first, last, 72, Color(WAVE_TINT, strength * 0.91), width * 0.59, true)
	draw_arc(center, radius, first, last, 72, Color(BRIGHT, strength * 0.81), 2.0, true)
	for angle in [first, last]:
		var tip := center + Vector2.from_angle(angle) * radius
		draw_circle(tip, 4.0, Color(GAP_TINT, strength), true, -1.0, true)


func _draw_crystals(radius: float, strength: float) -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(GAP_TINT, strength), 3.2, true)
	if Comfort.reduced_effects:
		return
	for index in range(6):
		var point := Vector2.from_angle(index * TAU / 6.0 + 0.3) * radius
		draw_colored_polygon(PackedVector2Array([point + Vector2(0, -7), point + Vector2(4, 0),
			point + Vector2(0, 7), point + Vector2(-4, 0)]), Color(BRIGHT, strength))
