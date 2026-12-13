extends "res://features/enemies/enemy_actor.gd"
## The ranged attacker keeps distance, telegraphs a locked line and fires through the shared sweep.

const RangedEnemyDefinition = preload("res://data/definitions/ranged_enemy_definition.gd")
const Projectile = preload("res://features/combat/projectile.gd")
const CrystalShard = preload("res://features/combat/crystal_shard.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const WORLD_LAYER := 1
const BLOCKED_RETRY := 0.28
const WARNING_BORDER := Color("#67416f")
const WARNING_CORE := Color("#ffe5b7")

enum Phase { POSITIONING, WIND_UP, RECOVERY }

var _ranged: RangedEnemyDefinition
var _weapon: WeaponDefinition
var _phase := Phase.POSITIONING
var _phase_remaining := 0.0
var _until_attack := 0.0
var _facing := Vector2.RIGHT
var _warning_length := 0.0
var _obstructed := false
var _sway := 0.0


func _ready() -> void:
	super._ready()
	_ranged = definition as RangedEnemyDefinition
	if _ranged == null or _ranged.projectile_scene == null:
		set_physics_process(false)
		push_error("Ranged enemy requires a ranged definition and projectile scene.")
		return
	_weapon = WeaponDefinition.new()
	_weapon.projectile_speed = _ranged.projectile_speed
	_weapon.projectile_lifetime = _ranged.projectile_lifetime


func _step_ai(delta: float) -> void:
	_until_attack = move_toward(_until_attack, 0.0, delta)
	match _phase:
		Phase.POSITIONING:
			_position_or_warn()
		Phase.WIND_UP:
			_phase_remaining = move_toward(_phase_remaining, 0.0, delta)
			if _phase_remaining == 0.0:
				_fire()
				_phase = Phase.RECOVERY
				_phase_remaining = definition.attack_recovery
			queue_redraw()
		Phase.RECOVERY:
			_phase_remaining = move_toward(_phase_remaining, 0.0, delta)
			if _phase_remaining == 0.0:
				_phase = Phase.POSITIONING


func _position_or_warn() -> void:
	var offset := target.global_position - global_position
	var distance := offset.length()
	if _until_attack == 0.0 and distance <= definition.attack_trigger_range and distance > 1.0:
		_facing = offset.normalized()
		if _wall_hit(target.global_position).is_empty():
			_obstructed = false
			_begin_warning()
			return
		_obstructed = true
		_until_attack = BLOCKED_RETRY
	_face(offset.x)
	if _obstructed:
		chase(offset.rotated(0.7), 1.0)
	elif distance < _ranged.retreat_range:
		velocity = -offset.normalized() * effective_move_speed() * 0.68
		BodySilhouette.move_actor(self, _step_delta)
	else:
		chase(offset, _ranged.preferred_range)


func _begin_warning() -> void:
	_phase = Phase.WIND_UP
	_phase_remaining = _warning_seconds()
	var scale_factor := elite.attack_interval_multiplier if elite != null else 1.0
	_until_attack = _ranged.projectile_interval * scale_factor
	velocity = Vector2.ZERO
	_face(_facing.x * 10.0)
	_warning_length = _weapon.projectile_speed * _weapon.projectile_lifetime
	var terrain := _wall_hit(global_position + _facing * _warning_length)
	if not terrain.is_empty():
		_warning_length = (global_position + CrystalShard.DRAW_HEIGHT).distance_to(terrain.position)
	queue_redraw()


func _fire() -> void:
	var instance := _ranged.projectile_scene.instantiate()
	var shot := instance as Projectile
	if shot == null:
		instance.free()
		push_error("Ranged projectile must inherit the shared Projectile.")
		return
	var shots := projectile_parent if is_instance_valid(projectile_parent) else get_parent()
	shots.add_child(shot)
	_weapon.damage = contact_damage()
	shot.launch(global_position, _facing, _weapon)
	Feedback.sound(self, &"crystal_shard")


func _warning_seconds() -> float:
	return maxf(definition.attack_windup, elite.warning_seconds) if elite != null else definition.attack_windup


func _wall_hit(destination: Vector2) -> Dictionary:
	var height := CrystalShard.DRAW_HEIGHT
	var query := PhysicsRayQueryParameters2D.create(global_position + height, destination + height, WORLD_LAYER)
	return get_world_2d().direct_space_state.intersect_ray(query)


func _animate(delta: float) -> void:
	_sway = fposmod(_sway + delta * (8.0 if not velocity.is_zero_approx() else 2.9), TAU)
	var bob := absf(sin(_sway))
	_body.position.y = -2.5 * bob
	_body.rotation = sin(_sway) * 0.04
	_body.scale = Vector2.ONE
	if _phase == Phase.WIND_UP:
		var progress := 1.0 - _phase_remaining / _warning_seconds()
		_body.position.y -= 4.0 * progress
		_body.scale = Vector2(1.0 + progress * 0.12, 1.0 - progress * 0.08)


func _draw() -> void:
	super._draw()
	if _phase != Phase.WIND_UP or not health.is_alive():
		return
	var start := CrystalShard.DRAW_HEIGHT
	var tip := start + _facing * _warning_length
	var side := _facing.orthogonal() * 9.0
	draw_line(start, tip, Color(WARNING_BORDER, 0.68), 14.0, true)
	draw_dashed_line(start, tip, WARNING_CORE, 2.6, 9.0, true)
	if _warning_length > 22.0:
		draw_polyline(PackedVector2Array([tip - _facing * 13.0 + side, tip, tip - _facing * 13.0 - side]),
			WARNING_CORE, 2.8, true)
	draw_arc(Vector2(0, -54), 17.0, 0.0, TAU, 22, Color(WARNING_CORE, 0.86), 2.0, true)
