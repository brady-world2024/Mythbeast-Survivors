extends "res://features/abilities/ability_effect.gd"

const Targets = preload("res://features/combat/combat_targets.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const COLLISION_INTERVAL := 1.0 / 30.0
const ENEMY_LAYER := 4

var _angle := 0.0
var _elapsed := 0.0
var _collision_remaining := 0.0
var _blade_count := 0
var _radius := 0.0
var _angular_speed := 0.0
var _target_interval := 0.8
var _hit_shape := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()
var _hit_until: Dictionary[int, float] = {}


func _ready() -> void:
	_query.shape = _hit_shape
	_query.collision_mask = ENEMY_LAYER
	_hit_shape.radius = maxf(1.0, float(definition.limits.get("blade_hit_radius", 12.0)))
	_target_interval = maxf(0.05, float(definition.limits.get("target_interval", 0.8)))


func set_rank(new_rank: int) -> void:
	super.set_rank(new_rank)
	_blade_count = clampi(roundi(value("blades")), 0, 12)
	_radius = maxf(0.0, value("radius"))
	_angular_speed = deg_to_rad(value("degrees_per_second"))
	queue_redraw()


func clear_transient() -> void:
	_hit_until.clear()


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	_elapsed += delta
	_angle = fposmod(_angle + _angular_speed * delta, TAU)
	_collision_remaining -= delta
	if _collision_remaining <= 0.0:
		_collision_remaining += COLLISION_INTERVAL
		_strike_contacts()
	queue_redraw()


func _strike_contacts() -> void:
	for id in _hit_until.keys():
		if _hit_until[id] <= _elapsed:
			_hit_until.erase(id)
	var space := get_world_2d().direct_space_state
	var damage := magic_damage(value("damage"))
	var landed := false
	for index in _blade_count:
		_query.transform = Transform2D(0.0, to_global(_blade_position(index)))
		for hit in space.intersect_shape(_query, 32):
			var enemy := hit.get("collider") as Node2D
			if enemy == null or not enemy.is_in_group(&"combat_enemies"):
				continue
			var id := enemy.get_instance_id()
			var target_health := Targets.living_health(enemy)
			if _hit_until.has(id) or target_health == null:
				continue
			_hit_until[id] = _elapsed + _target_interval
			target_health.damage(damage)
			landed = true
	if landed:
		cast.emit()
		Feedback.sound(self, &"bolt_impact")


func _blade_position(index: int) -> Vector2:
	return Vector2.from_angle(_angle + TAU * float(index) / _blade_count) * _radius


func _draw() -> void:
	for index in _blade_count:
		var point := _blade_position(index)
		var angle := point.angle() + PI * 0.5
		draw_set_transform(point + Vector2(0, -10), angle)
		if not Comfort.reduced_effects:
			draw_line(Vector2(-23, 0), Vector2(2, 0), Color("8583ed66"), 7.0, true)
		var blade := PackedVector2Array([Vector2(13, 0), Vector2(4, -5), Vector2(-6, -4),
			Vector2(-8, 0), Vector2(-6, 4), Vector2(4, 5)])
		draw_colored_polygon(blade, Color("d1c6ff"))
		blade.append(blade[0])
		draw_polyline(blade, Color("6956aa"), 1.7, true)
		draw_line(Vector2(-7, -6), Vector2(-7, 6), Color("efc987"), 3.5, true)
		draw_line(Vector2(-12, 0), Vector2(-8, 0), Color("8e73d7"), 3.0, true)
	draw_set_transform(Vector2.ZERO)
