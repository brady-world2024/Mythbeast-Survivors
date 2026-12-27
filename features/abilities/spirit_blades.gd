extends "res://features/abilities/ability_effect.gd"

const Targets = preload("res://features/combat/combat_targets.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const AlphaMask = preload("res://features/combat/silhouette/alpha_mask.gd")
const Geometry = preload("res://features/combat/silhouette/silhouette_geometry.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const BLADE_ART := preload("res://assets/combat/spirit_blade.svg")
const BLADE_ART_SCALE := 0.5
# Stable torso pivot relative to the hero's feet, shared by drawing and swept contact.
const ORBIT_CENTER := Vector2(0.0, -68.0)
const MAX_SWEEP_ANGLE := PI / 90.0
const SEARCH_DEPTH := 4

class BladeSweep:
	var phase: float
	var start: float
	var finish: float
	var pose: Transform2D
	var motion: Vector2
	var swept_bounds: Rect2

static var _blade_mask: AlphaMask
var _candidate_masks: Array[AlphaMask] = []
var _angle := 0.0
var _elapsed := 0.0
var _blade_count := 0
var _radius := 0.0
var _angular_speed := 0.0
var _target_interval := 0.8
var _hit_until: Dictionary[int, float] = {}
var _angle_at_last_strike := 0.0
var _angle_since_strike := 0.0
var _sweep_basis := Transform2D.IDENTITY
var _hero_step: Dictionary


func _ready() -> void:
	if _blade_mask == null:
		_blade_mask = Silhouette.texture_mask(BLADE_ART)
	# Resolve the blades after the moving targets for the same physics step.
	process_physics_priority = 20
	_target_interval = maxf(0.05, float(definition.limits.get("target_interval", 0.8)))
	_refresh_candidate_masks()
	_refresh_sweep()


func set_rank(new_rank: int) -> void:
	super.set_rank(new_rank)
	_blade_count = clampi(roundi(value("blades")), 0, 12)
	_radius = maxf(0.0, value("radius"))
	_angular_speed = deg_to_rad(value("degrees_per_second"))
	if is_node_ready():
		_refresh_candidate_masks()
		_refresh_sweep()
	queue_redraw()


func clear_transient() -> void:
	_hit_until.clear()
	_refresh_sweep()


func _refresh_sweep() -> void:
	_angle_at_last_strike = _angle
	_angle_since_strike = 0.0


func _refresh_candidate_masks() -> void:
	_candidate_masks.clear()
	var art_radius := Vector2(BLADE_ART.get_size()).length() * BLADE_ART_SCALE * 0.5
	for depth in range(SEARCH_DEPTH + 1):
		var half_arc := (MAX_SWEEP_ANGLE * 0.5) / pow(2.0, depth)
		# Bound both rotation about the blade's center and the arc's deviation from its chord.
		var padding := (art_radius * half_arc + _radius * half_arc * half_arc * 0.5) / BLADE_ART_SCALE
		var padded: Array[Rect2] = []
		for region in _blade_mask.rectangles:
			padded.append(region.grow(padding + 0.0001))
		_candidate_masks.append(AlphaMask.from_rectangles(padded))


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	_elapsed += delta
	var angular_step := _angular_speed * delta
	_angle = fposmod(_angle + angular_step, TAU)
	_angle_since_strike = angular_step
	_strike_contacts()
	_refresh_sweep()
	queue_redraw()


func _strike_contacts() -> void:
	for id in _hit_until.keys():
		if _hit_until[id] <= _elapsed:
			_hit_until.erase(id)
	var candidates := get_tree().get_nodes_in_group(&"combat_enemies")
	if candidates.is_empty() or _blade_count == 0 or _blade_mask == null:
		return
	_sweep_basis = global_transform
	_sweep_basis.origin = Vector2.ZERO
	_hero_step = Silhouette.movement_step(health.get_parent() as Node2D)
	var sweeps := _build_sweeps()
	var damage := magic_damage(value("damage"))
	var landed := false
	for enemy: Node2D in candidates:
		var id := enemy.get_instance_id()
		var target_health := Targets.living_health(enemy)
		if target_health == null or _hit_until.has(id):
			continue
		var target := Silhouette.pose(enemy)
		if target.is_empty():
			continue
		var target_step := Silhouette.movement_step(enemy)
		var bounds: Rect2 = target.bounds
		if not target_step.is_empty():
			var current: Rect2 = target.bounds
			var offset: Vector2 = -target_step.travel
			bounds = bounds.merge(Rect2(current.position + offset, current.size))
			for segment: Dictionary in target_step.segments:
				offset += segment.travel
				bounds = bounds.merge(Rect2(current.position + offset, current.size))
		for sweep in sweeps:
			if not bounds.intersects(sweep.swept_bounds, true):
				continue
			var impact := _confirm_target(sweep, target, target_step)
			if impact.is_empty():
				continue
			var result := target_health.damage(damage, {
				"source": self, "category": &"melee", "position": impact["position"],
				"direction": sweep.motion.normalized(), "contact_confirmed": true,
				"attack_id": Engine.get_physics_frames(),
			})
			if result.accepted:
				_hit_until[id] = _elapsed + _target_interval
				landed = true
			break
	if landed:
		cast.emit()


func _build_sweeps() -> Array[BladeSweep]:
	var sweeps: Array[BladeSweep] = []
	var steps := maxi(1, ceili(absf(_angle_since_strike) / MAX_SWEEP_ANGLE))
	var cuts := PackedFloat64Array()
	for step in range(1, steps + 1):
		cuts.append(float(step) / steps)
	for segment: Dictionary in _hero_step.get("segments", []):
		if segment.end > 0.0 and segment.end < 1.0 and not cuts.has(segment.end):
			cuts.append(segment.end)
	cuts.sort()
	for index in _blade_count:
		var phase := TAU * float(index) / _blade_count + _angle_at_last_strike
		var start := 0.0
		for finish: float in cuts:
			sweeps.append(_make_sweep(phase, start, finish, 0))
			start = finish
	return sweeps


func _make_sweep(phase: float, start: float, finish: float, depth: int) -> BladeSweep:
	var sweep := BladeSweep.new()
	sweep.phase = phase
	sweep.start = start
	sweep.finish = finish
	var path_start := _center_at(phase, start)
	sweep.pose = _art_pose(phase + _angle_since_strike * (start + finish) * 0.5, path_start)
	sweep.motion = _center_at(phase, finish) - path_start
	var start_bounds := sweep.pose * _candidate_masks[depth].bounds
	sweep.swept_bounds = start_bounds.merge(Rect2(start_bounds.position + sweep.motion, start_bounds.size))
	return sweep


func _confirm_target(sweep: BladeSweep, target: Dictionary, step: Dictionary) -> Dictionary:
	var start := sweep.start
	for segment: Dictionary in step.get("segments", []):
		var cut := float(segment.end)
		if cut <= start or cut >= sweep.finish:
			continue
		var hit := _confirm_sweep(_make_sweep(sweep.phase, start, cut, 0), target, step, 0)
		if not hit.is_empty():
			return hit
		start = cut
	if start > sweep.start:
		sweep = _make_sweep(sweep.phase, start, sweep.finish, 0)
	return _confirm_sweep(sweep, target, step, 0)


func _confirm_sweep(sweep: BladeSweep, target: Dictionary, step: Dictionary, depth: int) -> Dictionary:
	var target_at_start: Transform2D = target.transform
	var offset := Silhouette.motion_offset(step, sweep.start)
	var target_travel := Silhouette.motion_offset(step, sweep.finish) - offset
	target_at_start.origin += offset
	var interval := sweep.finish - sweep.start
	var possible := Geometry.sweep(_candidate_masks[depth], sweep.pose, sweep.motion - target_travel,
		target.mask, target_at_start, true)
	if possible.is_empty():
		return {}
	var middle := (sweep.start + sweep.finish) * 0.5
	# Damage requires the original, unpadded alpha at an actual angle on the orbit.
	for time in [sweep.start + interval * float(possible.fraction), middle, sweep.finish]:
		var target_pose: Transform2D = target.transform
		target_pose.origin += Silhouette.motion_offset(step, time)
		var art := _art_pose(sweep.phase + _angle_since_strike * time, _center_at(sweep.phase, time))
		var hit := Geometry.overlap(_blade_mask, art, target.mask, target_pose)
		if not hit.is_empty():
			return hit
	if depth == SEARCH_DEPTH:
		return {}
	var over_first := _confirm_sweep(_make_sweep(sweep.phase, sweep.start, middle, depth + 1), target, step, depth + 1)
	if not over_first.is_empty():
		return over_first
	return _confirm_sweep(_make_sweep(sweep.phase, middle, sweep.finish, depth + 1), target, step, depth + 1)


func _center_at(phase: float, time: float) -> Vector2:
	return global_position + Silhouette.motion_offset(_hero_step, time) \
		+ _sweep_basis.basis_xform(_blade_center(phase + _angle_since_strike * time))


func _art_pose(angle: float, center: Vector2) -> Transform2D:
	var pose := _sweep_basis * Transform2D(angle + PI * 0.5, Vector2.ONE * BLADE_ART_SCALE, 0.0, Vector2.ZERO)
	pose.origin = center - pose.basis_xform(Vector2(BLADE_ART.get_size()) * 0.5)
	return pose


func _blade_center(angle: float) -> Vector2:
	return ORBIT_CENTER + Vector2.from_angle(angle) * _radius


func _draw() -> void:
	for index in _blade_count:
		var angle := _angle + TAU * float(index) / _blade_count
		draw_set_transform(_blade_center(angle), angle + PI * 0.5)
		if not Comfort.reduced_effects:
			draw_line(Vector2(-23, 0), Vector2(2, 0), Color("8583ed66"), 7.0, true)
		var art_size := Vector2(BLADE_ART.get_size()) * BLADE_ART_SCALE
		draw_texture_rect(BLADE_ART, Rect2(-art_size * 0.5, art_size), false)
	draw_set_transform(Vector2.ZERO)
