extends "res://features/player/talents/character_talent.gd"

const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const GUARD_SOURCE := &"rooted_courage"

var _reduction := 15.0
var _duration := 2.0
var _interval := 8.0
var _protection := 0.0
var _cooldown := 0.0


func _ready() -> void:
	_reduction = clampf(float(tuning.get("reduction_percent", 15.0)), 0.0, 100.0)
	_duration = maxf(0.0, float(tuning.get("duration", 2.0)))
	_interval = maxf(0.0, float(tuning.get("cooldown", 8.0)))
	health.damaged.connect(_on_damaged)
	z_index = 1
	set_physics_process(false)


func _on_damaged(amount: int) -> void:
	if amount <= 0 or not is_active() or _protection > 0.0 or _cooldown > 0.0 \
			or _duration <= 0.0 or _reduction <= 0.0:
		return
	if abilities.set_run_guard_bonus(GUARD_SOURCE, _reduction):
		_protection = _duration
		_cooldown = _interval
		set_physics_process(true)
		Feedback.sound(self, &"guard")
		queue_redraw()


func _on_stop() -> void:
	health.damaged.disconnect(_on_damaged)
	abilities.set_run_guard_bonus(GUARD_SOURCE, 0.0)
	_protection = 0.0
	_cooldown = 0.0


func _physics_process(delta: float) -> void:
	_cooldown = move_toward(_cooldown, 0.0, delta)
	if _protection > 0.0:
		_protection = move_toward(_protection, 0.0, delta)
		if _protection == 0.0:
			abilities.set_run_guard_bonus(GUARD_SOURCE, 0.0)
		queue_redraw()
	if _cooldown == 0.0 and _protection == 0.0:
		set_physics_process(false)


func _draw() -> void:
	if _protection <= 0.0:
		return
	var fade := minf(1.0, _protection * 3.0)
	var ground := Vector2(0, -5)
	draw_arc(ground, 29.0, 0.0, TAU, 32, Color(0.73, 0.91, 0.48, 0.7 * fade), 2.0, true)
	if not Comfort.reduced_effects:
		var opening := maxf(0.0, 1.0 - (_duration - _protection) * 3.0)
		if opening > 0.0:
			draw_arc(ground, lerpf(46.0, 29.0, opening), 0.0, TAU, 32, Color(0.67, 0.9, 0.42, opening * 0.6), 3.0, true)
		for index in 3:
			var spot := ground + Vector2.from_angle((float(index) / 3.0) * TAU) * 29.0
			draw_circle(spot, 2.8, Color(0.94, 0.94, 0.54, fade * 0.85), true, -1.0, true)
