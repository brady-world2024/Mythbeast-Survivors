extends "res://features/abilities/ability_effect.gd"

const Comfort = preload("res://features/presentation/comfort.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const OFFSET := Vector2(34, -39)
const HEAL_GLOW_DURATION := 0.5

var _companion_position := Vector2.ZERO
var _bob := 0.0
var _heal_remaining := 1.0
var _heal_glow := 0.0


func _ready() -> void:
	_companion_position = global_position + OFFSET


func clear_transient() -> void:
	_heal_glow = 0.0
	queue_redraw()


func companion_position() -> Vector2:
	return _companion_position


func _physics_process(delta: float) -> void:
	if not health.is_alive():
		return
	var target := global_position + OFFSET
	_companion_position = target if target.distance_squared_to(_companion_position) > 120.0 * 120.0 \
		else _companion_position.lerp(target, 1.0 - exp(-8.0 * delta))
	_bob = fposmod(_bob + delta * 3.5, TAU)
	_heal_glow = move_toward(_heal_glow, 0.0, delta)
	_heal_remaining = move_toward(_heal_remaining, 0.0, delta / maxf(0.5, value("interval")))
	if _heal_remaining == 0.0:
		_heal_remaining = 1.0
		_try_heal()
	queue_redraw()


func _try_heal() -> void:
	if health.current >= health.maximum:
		return
	var before := health.current
	health.heal(roundi(value("heal")))
	if health.current > before:
		_heal_glow = HEAL_GLOW_DURATION
		Feedback.sound(self, &"xp_pickup")


func _draw() -> void:
	var hover := 0.0 if Comfort.reduced_effects else sin(_bob) * 3.0
	var center := to_local(_companion_position) + Vector2(0, hover)
	if not Comfort.reduced_effects:
		draw_circle(center, 16.0, Color("aadd9660"), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var wing := center + Vector2(side * 9.3, -0.8)
		draw_circle(wing, 5.0, Color("dbeeb6"), true, -1.0, true)
		draw_circle(wing, 5.0, Color("62987b"), false, 1.2, true)
	draw_circle(center, 9.0, Color("95cca5"), true, -1.0, true)
	draw_circle(center, 9.0, Color("567e6a"), false, 1.4, true)
	draw_circle(center + Vector2(0, -2), 7.0, Color("d6ebb2"), true, -1.0, true)
	draw_circle(center + Vector2(-3, 0), 1.3, Color("42595b"), true, -1.0, true)
	draw_circle(center + Vector2(3, 0), 1.3, Color("42595b"), true, -1.0, true)
	draw_arc(center + Vector2(0, 2.1), 2.0, 0.2, PI - 0.2, 8, Color("526a59"), 1.2, true)
	draw_circle(center + Vector2(0, -9), 3.0, Color("ffe8a0"), true, -1.0, true)
	if _heal_glow > 0.0:
		_draw_heal(center, _heal_glow / HEAL_GLOW_DURATION)


func _draw_heal(center: Vector2, fade: float) -> void:
	var tint := Color(0.83, 1.0, 0.63, fade)
	var radius := lerpf(43.0, 19.0, fade)
	draw_arc(Vector2(0, -15), radius, 0.0, TAU, 30, tint, 2.5, true)
	var sparkle := center + Vector2(0, lerpf(-29.0, -14.0, fade))
	draw_line(sparkle - Vector2(5, 0), sparkle + Vector2(5, 0), tint, 2.1, true)
	draw_line(sparkle - Vector2(0, 5), sparkle + Vector2(0, 5), tint, 2.1, true)
