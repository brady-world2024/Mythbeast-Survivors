extends "res://features/abilities/ability_effect.gd"

const Targets = preload("res://features/combat/combat_targets.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const IMPACT_DURATION := 0.32

class Impact:
	var center: Vector2
	var radius: float
	var damage: int
	var remaining: float
	var landed := false

var _cooldown := 0.0
var _warning_duration := 0.6
var _cast_range := 275.0
var _max_active_impacts := 1
var _impacts: Array[Impact] = []


func _ready() -> void:
	_warning_duration = maxf(0.05, float(definition.limits.get("warning_duration", 0.6)))
	_cast_range = maxf(0.0, float(definition.limits.get("cast_range", 275.0)))
	_max_active_impacts = clampi(int(definition.limits.get("max_active_impacts", 1)), 1, 4)


func clear_transient() -> void:
	_impacts.clear()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	if not _impacts.is_empty():
		_advance_impacts(delta)
		queue_redraw()
	_cooldown = move_toward(_cooldown, 0.0, delta)
	if _cooldown == 0.0 and _impacts.size() < _max_active_impacts:
		_try_cast()


func _try_cast() -> void:
	var radius := value("radius")
	var enemies := get_tree().get_nodes_in_group(&"combat_enemies")
	var target := Targets.densest(enemies, global_position, _cast_range, radius)
	if target == null:
		_cooldown = 0.15
		return
	var impact := Impact.new()
	impact.center = target.global_position
	impact.radius = radius
	impact.damage = magic_damage(value("damage"))
	impact.remaining = _warning_duration
	_impacts.append(impact)
	_cooldown = maxf(0.05, value("interval"))
	queue_redraw()


func _advance_impacts(delta: float) -> void:
	for index in range(_impacts.size() - 1, -1, -1):
		var impact := _impacts[index]
		impact.remaining -= delta
		if impact.remaining > 0.0:
			continue
		if impact.landed:
			_impacts.remove_at(index)
			continue
		impact.landed = true
		impact.remaining = IMPACT_DURATION
		Targets.damage_area(get_tree().get_nodes_in_group(&"combat_enemies"), impact.center, impact.radius, impact.damage, self)
		Feedback.sound(self, &"flame")


func _draw() -> void:
	for impact in _impacts:
		var center := to_local(impact.center)
		if impact.landed:
			_draw_bloom(center, impact.radius, impact.remaining / IMPACT_DURATION)
		else:
			_draw_warning(center, impact.radius, 1.0 - impact.remaining / _warning_duration)


func _draw_warning(center: Vector2, radius: float, progress: float) -> void:
	draw_circle(center, radius, Color(1.0, 0.66, 0.39, 0.08 + 0.1 * progress), true, -1.0, true)
	draw_arc(center, radius, 0.0, TAU, 40, Color("fff2aa"), 2.3, true)
	draw_arc(center, radius - 3.8, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color("ed9367"), 2.8, true)
	var star := center + Vector2(-46, -136) * (1.0 - progress)
	if not Comfort.reduced_effects:
		draw_line(star + Vector2(-12, -26), star, Color("ffca927f"), 7.0, true)
	_draw_star(star, 10.0 + 5.0 * progress)


func _draw_bloom(center: Vector2, radius: float, fade: float) -> void:
	var spread := lerpf(radius * 0.45, radius, 1.0 - fade)
	draw_arc(center, spread, 0.0, TAU, 40, Color(1.0, 0.77, 0.48, fade), 3.5, true)
	draw_circle(center, spread * 0.62, Color(1.0, 0.73, 0.49, fade * 0.22), true, -1.0, true)
	if not Comfort.reduced_effects:
		for index in 6:
			var petal := center + Vector2.from_angle(index * TAU / 6.0) * spread * 0.8
			draw_circle(petal, 5.0 * fade, Color(1.0, 0.91, 0.6, fade), true, -1.0, true)


func _draw_star(center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	for index in 10:
		var length := radius if index % 2 == 0 else radius * 0.52
		points.append(center + Vector2.from_angle(index * TAU / 10.0 - PI * 0.5) * length)
	draw_colored_polygon(points, Color("ffe6a4"))
	points.append(points[0])
	draw_polyline(points, Color("c47757"), 2.0, true)
