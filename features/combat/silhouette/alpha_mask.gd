extends RefCounted
## Full-resolution occupied source cells, merged only into exactly equivalent rectangles.

const LEAF_SIZE := 4

var bounds := Rect2()
var pixel_count := 0
var rectangles: Array[Rect2] = []
var node_bounds: Array[Rect2] = []
var node_left := PackedInt32Array()
var node_right := PackedInt32Array()
var node_start := PackedInt32Array()
var node_count := PackedInt32Array()
var order := PackedInt32Array()


static func from_image(source: Image, threshold: float = 0.5):
	var spans: Array[Rect2] = []
	if source == null or source.is_empty() or not is_finite(threshold):
		return from_rectangles(spans)
	var image := source
	if image.is_compressed():
		image = source.duplicate() as Image
		if image.decompress() != OK:
			return from_rectangles(spans)

	var previous: Dictionary[Vector2i, int] = {}
	for y in image.get_height():
		var current: Dictionary[Vector2i, int] = {}
		var left := -1
		for x in image.get_width():
			if image.get_pixel(x, y).a > threshold:
				if left < 0:
					left = x
			elif left >= 0:
				_extend_run(spans, previous, current, left, x, y)
				left = -1
		if left >= 0:
			_extend_run(spans, previous, current, left, image.get_width(), y)
		previous = current
	return from_rectangles(spans)


static func from_rectangles(source: Array[Rect2]):
	var result = new()
	var indices: Array[int] = []
	for rectangle in source:
		if not rectangle.is_finite() or not rectangle.has_area():
			continue
		indices.append(result.rectangles.size())
		result.rectangles.append(rectangle)
		result.pixel_count += roundi(rectangle.get_area())
	if not indices.is_empty():
		result._build_tree(indices)
		result.bounds = result.node_bounds[0]
	return result


static func _extend_run(spans: Array[Rect2], previous: Dictionary[Vector2i, int],
		current: Dictionary[Vector2i, int], left: int, right: int, y: int) -> void:
	var run := Vector2i(left, right - left)
	var index := spans.size()
	if previous.has(run):
		index = previous[run]
		var rectangle := spans[index]
		rectangle.size.y += 1.0
		spans[index] = rectangle
	else:
		spans.append(Rect2(left, y, run.y, 1))
	current[run] = index


func _build_tree(indices: Array[int]) -> int:
	var local_bounds := rectangles[indices[0]]
	var least_center := local_bounds.get_center()
	var greatest_center := least_center
	for index in indices:
		var rectangle := rectangles[index]
		local_bounds = local_bounds.merge(rectangle)
		var center := rectangle.get_center()
		least_center = least_center.min(center)
		greatest_center = greatest_center.max(center)
	var node := node_bounds.size()
	node_bounds.append(local_bounds)
	node_left.append(-1)
	node_right.append(-1)
	node_start.append(-1)
	node_count.append(0)
	if indices.size() <= LEAF_SIZE:
		node_start[node] = order.size()
		node_count[node] = indices.size()
		order.append_array(PackedInt32Array(indices))
	else:
		var spread := greatest_center - least_center
		# Long opaque scan lines can share an x center even when their outer bounds are wide.
		var axis := int(spread.y > spread.x)
		indices.sort_custom(func(left: int, right: int) -> bool:
			var a := rectangles[left].get_center()[axis]
			var b := rectangles[right].get_center()[axis]
			return a < b if a != b else left < right)
		var middle := indices.size() >> 1
		node_left[node] = _build_tree(indices.slice(0, middle))
		node_right[node] = _build_tree(indices.slice(middle))
	return node
