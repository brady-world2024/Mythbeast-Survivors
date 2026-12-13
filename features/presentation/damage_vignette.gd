extends Control
## Brief edge emphasis for accepted damage. It never receives pointer input.

const Comfort = preload("res://features/presentation/comfort.gd")
const DURATION := 0.16
const STRIPS := 8

var _remaining := 0.0
var _strength := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_process(false)


func trigger(heavy: bool) -> void:
	if Comfort.reduced_effects or not Comfort.hit_flash:
		return
	_remaining = DURATION
	_strength = 0.24 if heavy else 0.16
	set_process(true)
	queue_redraw()


func clear() -> void:
	_remaining = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_remaining = move_toward(_remaining, 0.0, delta)
	if _remaining == 0.0 or Comfort.reduced_effects or not Comfort.hit_flash:
		clear()
	else:
		queue_redraw()


func _draw() -> void:
	if _remaining <= 0.0:
		return
	var depth := minf(size.x * 0.12, 36.0)
	var thickness := depth / STRIPS
	for index in STRIPS:
		var offset := float(index) * thickness
		var fade := (1.0 - float(index) / STRIPS) * (_remaining / DURATION)
		var tint := Color(0.82, 0.19, 0.17, fade * _strength)
		draw_rect(Rect2(0.0, offset, size.x, thickness), tint)
		draw_rect(Rect2(0.0, size.y - offset - thickness, size.x, thickness), tint)
		draw_rect(Rect2(offset, depth, thickness, maxf(0.0, size.y - 2.0 * depth)), tint)
		draw_rect(Rect2(size.x - offset - thickness, depth, thickness, maxf(0.0, size.y - 2.0 * depth)), tint)
