extends Node2D
## Visual-only discovery prop. The EventDirector owns its state.

const EventDefinition = preload("res://data/definitions/event_definition.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const INK := Color("#303553")
const CREAM := Color("#fff5d6")

var _kind: StringName
var _caverns := false
var _discovered := false
var _phase := 0.0
var _redraw_wait := 0.0
var _panels: Dictionary[Color, StyleBoxFlat] = {}


func configure(kind: StringName, world: StringName) -> void:
	_kind = kind
	_caverns = world == &"caverns"


func set_discovered(value: bool) -> void:
	_discovered = value
	queue_redraw()


func _process(delta: float) -> void:
	if Comfort.reduced_effects:
		return
	_phase = fposmod(_phase + delta * 2.25, TAU)
	_redraw_wait -= delta
	if _redraw_wait <= 0.0:
		_redraw_wait = 0.065
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 32, Color("#25314366"))
	var light := Color("#9debf2") if _caverns else Color("#e8e9a6")
	if _discovered:
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 28, light, 2.0, true)
	draw_set_transform(Vector2.ZERO)
	match _kind:
		EventDefinition.SHRINE:
			_shrine(light)
		EventDefinition.ALTAR:
			_altar()
		EventDefinition.CACHE:
			_cache()
		EventDefinition.SPIRIT:
			_spirit(light)
	if _discovered:
		var glint := Vector2(29, -48 + sin(_phase) * 2.0)
		_diamond(glint, Vector2(4, 7), CREAM)
		_diamond(Vector2(-27, -37), Vector2(3, 5), light)


func _shrine(light: Color) -> void:
	_box(Rect2(-25, -13, 50, 15), Color("#848ab5") if _caverns else Color("#899d80"), 7)
	_box(Rect2(-20, -43, 40, 37), Color("#7375a5") if _caverns else Color("#718970"), 12)
	_diamond(Vector2(0, -34), Vector2(11, 14), light)
	draw_line(Vector2(-10, -17), Vector2(10, -17), CREAM, 2.0, true)


func _altar() -> void:
	_box(Rect2(-27, -14, 54, 17), Color("#7c638e"), 6)
	_box(Rect2(-24, -29, 48, 16), Color("#9b70a4"), 6)
	draw_arc(Vector2(0, -25), 22, PI, TAU, 20, Color("#ffc593"), 2.5, true)
	_diamond(Vector2(0, -37), Vector2(9, 13), Color("#ffc593"))
	draw_line(Vector2(-15, -22), Vector2(-8, -22), CREAM, 2.0, true)
	draw_line(Vector2(8, -22), Vector2(15, -22), CREAM, 2.0, true)


func _cache() -> void:
	_box(Rect2(-23, -23, 46, 24), Color("#597fa5") if _caverns else Color("#986b52"), 7)
	_box(Rect2(-26, -32, 52, 16), Color("#86a9c4") if _caverns else Color("#ce9974"), 7)
	_diamond(Vector2(0, -15), Vector2(7, 9), Color("#ebd59b"))
	draw_circle(Vector2(0, -15), 2, INK, true, -1, true)


func _spirit(light: Color) -> void:
	var center := Vector2(0, -23 - sin(_phase) * 3.0)
	draw_circle(center, 22, INK, true, -1, true)
	draw_circle(center, 19, light, true, -1, true)
	draw_circle(center + Vector2(-6, 0), 3.0, INK, true, -1, true)
	draw_circle(center + Vector2(6, 0), 3.0, INK, true, -1, true)
	draw_arc(center + Vector2(0, 6), 3, 0.1, PI - 0.1, 8, INK, 1.5, true)
	_diamond(center + Vector2(0, -16), Vector2(4, 7), CREAM)


func _box(rect: Rect2, fill: Color, radius: int) -> void:
	var style := _panels.get(fill) as StyleBoxFlat
	if style == null:
		style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = INK
		style.set_border_width_all(2)
		style.set_corner_radius_all(radius)
		_panels[fill] = style
	draw_style_box(style, rect)


func _diamond(center: Vector2, radius: Vector2, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius.y), center + Vector2(radius.x, 0),
		center + Vector2(0, radius.y), center + Vector2(-radius.x, 0)]), fill)
