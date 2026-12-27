extends Control

const DEAD_ZONE := 7.0
const TRAVEL_RADIUS := 60.0
const RING_RADIUS := 64.0
const THUMB_RADIUS := 18.0
const THUMB_TRAVEL := 42.0

@export var touch_region: Control
@export var excluded_touch_control: Control

var direction := Vector2.ZERO

var _finger := -1
var _ring_center := Vector2.ZERO


func cancel() -> void:
	if _finger == -1:
		return
	_finger = -1
	direction = Vector2.ZERO
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _finger != -1 or not is_visible_in_tree() or not event is InputEventScreenTouch:
		return
	if not event.pressed or event.canceled:
		return
	if is_instance_valid(excluded_touch_control) and excluded_touch_control.is_visible_in_tree():
		var local_point: Vector2 = excluded_touch_control.get_global_transform_with_canvas().affine_inverse() * event.position
		if Rect2(Vector2.ZERO, excluded_touch_control.size).has_point(local_point):
			return
	var region := touch_region if is_instance_valid(touch_region) else self
	var region_transform := region.get_global_transform_with_canvas()
	var region_bounds := Rect2(Vector2.ZERO, region.size)
	if not region.is_visible_in_tree() or not region_bounds.has_point(region_transform.affine_inverse() * event.position):
		return
	var to_local := get_global_transform_with_canvas().affine_inverse()
	_finger = event.index
	_ring_center = to_local * event.position
	queue_redraw()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _finger == -1:
		return
	# Continue tracking the owner before GUI input can consume its drag or release.
	if event is InputEventScreenDrag and event.index == _finger:
		var position_in_stick: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var offset := (position_in_stick - _ring_center).limit_length(TRAVEL_RADIUS)
		_ring_center = position_in_stick - offset
		var axis := offset.normalized()
		var travel := _available_travel(axis)
		var strength := clampf(inverse_lerp(DEAD_ZONE, travel, offset.length()), 0.0, 1.0)
		direction = axis * strength
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.index == _finger and (not event.pressed or event.canceled):
		cancel()
		get_viewport().set_input_as_handled()


func _available_travel(axis: Vector2) -> float:
	# Stop measuring just inside the last touchable pixel of the display.
	var travel := TRAVEL_RADIUS
	for i in 2:
		if not is_zero_approx(axis[i]):
			var edge := size[i] - 2.0 if axis[i] > 0.0 else 2.0
			travel = minf(travel, (edge - _ring_center[i]) / axis[i])
	return maxf(DEAD_ZONE + 1.0, travel)


func _draw() -> void:
	if _finger == -1:
		return
	var cream := get_theme_color(&"cream", &"GrovePalette")
	var gold := get_theme_color(&"warm_gold", &"GrovePalette")
	var pine := get_theme_color(&"pine", &"GrovePalette")
	var margin := _ring_center.min(size - _ring_center)
	var radius := clampf(minf(margin.x, margin.y) - 2.0, 30.0, RING_RADIUS)
	var thumb := _ring_center + direction * (radius * THUMB_TRAVEL / RING_RADIUS)
	draw_circle(_ring_center, radius, Color(pine, 0.49), true, -1.0, true)
	draw_circle(_ring_center, radius, Color(pine, 0.83), false, 4.0, true)
	draw_circle(_ring_center, radius - 2.0, Color(cream, 0.81), false, 2.0, true)
	for axis: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(_ring_center + axis * (radius - 11.0),
			_ring_center + axis * (radius - 5.0), Color(cream, 0.76), 2.0, true)
	draw_line(_ring_center, thumb, Color(gold, 0.72), 3.0, true)
	var thumb_radius := radius * THUMB_RADIUS / RING_RADIUS
	draw_circle(thumb + Vector2(0.0, 2.0), thumb_radius, Color(pine, 0.56), true, -1.0, true)
	draw_circle(thumb, thumb_radius, Color(gold, 0.95), true, -1.0, true)
	draw_circle(thumb, thumb_radius, Color(cream, 0.88), false, 2.0, true)
