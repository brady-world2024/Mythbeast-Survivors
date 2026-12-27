extends StaticBody2D
## The painted edge and the four collision planes share the same world rectangle.

const CANOPY := preload("res://assets/environments/grove_canopy.svg")
const ROCK := preload("res://assets/environments/cavern_rim.svg")
const DEPTH := 640.0

var _field: Rect2
var _cavern := false


func set_field(field: Rect2, cavern: bool) -> void:
	_field = field
	_cavern = cavern
	$West.position.x = field.position.x
	$East.position.x = field.end.x
	$North.position.y = field.position.y
	$South.position.y = field.end.y
	queue_redraw()


func _draw() -> void:
	if not _field.has_area():
		return
	var edge := ROCK if _cavern else CANOPY
	var shade := Color("#293252") if _cavern else Color("#244c4c")
	var corners := [_field.position, Vector2(_field.end.x, _field.position.y),
		_field.end, Vector2(_field.position.x, _field.end.y)]
	for side in 4:
		var length := _field.size[side % 2]
		draw_set_transform(corners[side], side * PI * 0.5)
		draw_rect(Rect2(-DEPTH, -DEPTH, length + DEPTH * 2.0, DEPTH), shade)
	for side in 4:
		var length := _field.size[side % 2]
		draw_set_transform(corners[side], side * PI * 0.5)
		draw_texture_rect(edge, Rect2(0, -edge.get_height(), length, edge.get_height()), true)
