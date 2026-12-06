extends Node2D
## Static painted ground with a small set of optional ambient motes.

const Comfort = preload("res://features/presentation/comfort.gd")
const MOTE_POINTS := [
	Vector2(-177, -340), Vector2(150, -280), Vector2(-226, -167),
	Vector2(223, -44), Vector2(-211, 98), Vector2(213, 262),
	Vector2(-168, 340), Vector2(97, 413),
]
const MOTE_COLOR := Color("#d9f9ee")
const MOTE_REDRAW := 1.0 / 15.0

@onready var _painting: Sprite2D = $PaintedCavern

var _phase := 0.0
var _redraw_elapsed := 0.0
var _motes_visible := true


func _ready() -> void:
	_motes_visible = not Comfort.reduced_effects


func cover_view(bounds: Rect2) -> void:
	var shift := (bounds.get_center() - _painting.global_position).abs()
	var coverage := (bounds.size + 2.0 * (shift + Vector2(4.0, 4.0))) / _painting.texture.get_size()
	_painting.scale = Vector2.ONE * maxf(1.0, maxf(coverage.x, coverage.y))


func _process(delta: float) -> void:
	var visible_now := not Comfort.reduced_effects
	if visible_now != _motes_visible:
		_motes_visible = visible_now
		queue_redraw()
	if not _motes_visible:
		return
	_phase = fposmod(_phase + delta * 0.7, TAU)
	_redraw_elapsed += delta
	if _redraw_elapsed >= MOTE_REDRAW:
		_redraw_elapsed = fposmod(_redraw_elapsed, MOTE_REDRAW)
		queue_redraw()


func _draw() -> void:
	if not _motes_visible:
		return
	for index in MOTE_POINTS.size():
		var phase := _phase + index * 1.8
		var point: Vector2 = MOTE_POINTS[index] + Vector2(cos(phase) * 8.0, sin(phase) * 12.0)
		var tint := Color(MOTE_COLOR, 0.6 + sin(phase + 0.7) * 0.22)
		draw_line(point - Vector2(3, 0), point + Vector2(3, 0), tint, 1.2, true)
		draw_line(point - Vector2(0, 3), point + Vector2(0, 3), tint, 1.2, true)
