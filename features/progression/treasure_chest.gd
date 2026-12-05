extends Node2D
## Authored pickup radius with one guarded, proximity-based collection.

signal collected

const Health = preload("res://features/combat/health.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const FOOTPRINT := 34.0
const TOP_CLEARANCE := 37.0
const GOLD := Color("#ffe197")

@export_range(1.0, 90.0, 1.0) var pickup_radius := 33.0

var _player: Node2D
var _health: Health
var _collected := false
var _opening := 0.0
var _body_style: StyleBoxFlat
var _lid_style: StyleBoxFlat


func setup(player: Node2D, health: Health) -> void:
	_player = player
	_health = health


func _ready() -> void:
	_body_style = _trimmed_box(Color("#af704d"))
	_lid_style = _trimmed_box(Color("#e6a563"))


func _physics_process(_delta: float) -> void:
	if _collected or not is_instance_valid(_player) or not is_instance_valid(_health) or not _health.is_alive():
		return
	if global_position.distance_squared_to(_player.global_position) <= pickup_radius * pickup_radius:
		_collect()


func _collect() -> void:
	_collected = true
	set_physics_process(false)
	remove_from_group(&"treasure_chests")
	if Comfort.reduced_effects:
		queue_free()
	else:
		var opening := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		opening.tween_method(_animate_opening, 0.0, 1.0, 0.23).set_trans(Tween.TRANS_QUAD)
		opening.tween_callback(queue_free)
	collected.emit()


func _animate_opening(value: float) -> void:
	_opening = value
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.43))
	draw_circle(Vector2.ZERO, 24.0, Color("#203d3b5c"), true, -1.0, true)
	draw_arc(Vector2.ZERO, pickup_radius, 0.0, TAU, 32, Color("#ffdf8db8"), 1.5, true)
	draw_set_transform(Vector2.ZERO)
	draw_style_box(_body_style, Rect2(-20.0, -20.0, 40.0, 21.0))
	draw_style_box(_lid_style, Rect2(-21.0, -29.0 - 11.0 * _opening, 42.0, 15.0))
	draw_circle(Vector2(0.0, -15.0), 6.0, GOLD, true, -1.0, true)
	draw_circle(Vector2(0.0, -15.0), 3.0, Color("#c879f0"), true, -1.0, true)
	for offset in [-1.0, 1.0]:
		var point := Vector2(offset * (17.0 + _opening * 7.0), -32.0 - _opening * 16.0)
		var spark := Color(GOLD, 1.0 - _opening * 0.75)
		draw_line(point + Vector2(-3.0, 0.0), point + Vector2(3.0, 0.0), spark, 1.5, true)
		draw_line(point + Vector2(0.0, -4.0), point + Vector2(0.0, 4.0), spark, 1.5, true)


func _trimmed_box(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = GOLD
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	return style
