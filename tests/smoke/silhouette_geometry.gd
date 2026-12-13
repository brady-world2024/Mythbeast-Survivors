extends SceneTree
## Independent reference uses source pixels, convex clipping and Minkowski hulls.

const MASK_SCRIPT := "res://features/combat/silhouette/alpha_mask.gd"
const GEOMETRY_SCRIPT := "res://features/combat/silhouette/silhouette_geometry.gd"
const REFERENCE_EPSILON := 0.00001

var _mask: Script
var _geometry: Script
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _check(ResourceLoader.exists(MASK_SCRIPT) and ResourceLoader.exists(GEOMETRY_SCRIPT),
			"The exact mask and geometry modules exist"):
		_mask = load(MASK_SCRIPT)
		_geometry = load(GEOMETRY_SCRIPT)
		if _check(_mask != null and _mask.can_instantiate() and _geometry != null and _geometry.can_instantiate(),
				"The geometry modules compile"):
			_check_masks()
			_check_motion()
			_check_initial_escape()
			_check_areas()
			_check_randomized_reference()
	print("Silhouette geometry smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_masks() -> void:
	var frame := _image(["xxxxx", "x...x", "x...x", "x...x", "xxxxx"])
	var mask = _mask.from_image(frame)
	var single = _mask.from_image(_image(["x"]))
	_check(mask.bounds == Rect2(0, 0, 5, 5) and mask.pixel_count == 16,
		"Lossless runs retain source bounds and occupied count")
	_check(_geometry.overlap(mask, Transform2D.IDENTITY, single, _at(2, 2)).is_empty(),
		"Overlapping broad bounds with a transparent internal hole remain a miss")
	_check(not _geometry.overlap(mask, Transform2D.IDENTITY, single, _at(0.5, 1.5)).is_empty(),
		"Fractional overlap with an occupied boundary row is detected")
	_check(_geometry.overlap(single, _at(-4, -3), single, _at(-3, -3)).is_empty()
		and not _geometry.overlap(single, _at(-4, -3), single, _at(-3, -3), true).is_empty(),
		"Boundary contact qualifies only under the explicit touch rule")
	_check(_geometry.overlap(single, Transform2D.IDENTITY, single, _at(1.0002, 0), true).is_empty()
		and not _geometry.overlap(single, Transform2D.IDENTITY, single, _at(0.9998, 0)).is_empty(),
		"A small positive gap stays a miss and a small positive overlap hits")

	var pieces = _mask.from_image(_image(["x...x", "x....", "x...."]))
	_check(_geometry.overlap(pieces, Transform2D.IDENTITY, single, _at(2, 1)).is_empty()
		and not _geometry.overlap(pieces, Transform2D.IDENTITY, single, _at(4, 0)).is_empty(),
		"Concavities and disconnected one-pixel details remain distinct")

	var alpha := Image.create_empty(3, 1, false, Image.FORMAT_RGBA8)
	alpha.set_pixel(0, 0, Color(1, 1, 1, 127.0 / 255.0))
	alpha.set_pixel(1, 0, Color(1, 1, 1, 128.0 / 255.0))
	alpha.set_pixel(2, 0, Color(1, 1, 1, 1.0))
	var thresholded = _mask.from_image(alpha)
	_check(thresholded.bounds == Rect2(1, 0, 2, 1) and thresholded.pixel_count == 2,
		"Alpha occupancy uses strict greater-than, not nonzero alpha")
	var custom = _mask.from_image(alpha, 0.75)
	_check(custom.bounds == Rect2(2, 0, 1, 1) and custom.pixel_count == 1,
		"An authored alpha threshold controls source occupation")
	var equal_alpha = _mask.from_image(alpha, alpha.get_pixel(1, 0).a)
	_check(equal_alpha.pixel_count == 1, "A pixel equal to the threshold remains transparent")
	var empty = _mask.from_image(_image(["...", "..."]))
	_check(empty.bounds == Rect2() and _geometry.overlap(empty, Transform2D.IDENTITY, single, Transform2D.IDENTITY).is_empty(),
		"A completely transparent frame has no colliding cells")
	_check(not _geometry.intersects(single, Transform2D.IDENTITY, single, _at(1, 0))
		and _geometry.intersects(single, Transform2D.IDENTITY, single, _at(1, 0), true),
		"Boolean pose queries preserve touch and interior boundaries")


func _check_motion() -> void:
	var single = _mask.from_image(_image(["x"]))
	var target = _mask.from_image(_image(["xx", "xx", "xx"]))
	var hit: Dictionary = _geometry.sweep(single, _at(-40, 0.5), Vector2(100, 0), target, Transform2D.IDENTITY)
	_check(not hit.is_empty() and absf(hit.get("fraction", -1.0) - 0.39) < 0.00001
		and hit.get("normal", Vector2.ZERO).is_equal_approx(Vector2.LEFT),
		"Continuous linear sweep returns earliest true touch even when both endpoints miss")
	_check(not hit.is_empty() and absf(hit.get("position", Vector2.INF).x) <= 0.00005,
		"Reported impact lies on the real shared contact plane")
	_check(_geometry.sweep(single, _at(-40, -1.002), Vector2(100, 0), target, Transform2D.IDENTITY).is_empty(),
		"A fast projectile with a thin positive separation is rejected")
	var touching_only: Dictionary = _geometry.sweep(single, _at(-40, -1.0), Vector2(100, 0), target, Transform2D.IDENTITY)
	_check(touching_only.is_empty()
		and not _geometry.sweep(single, _at(-40, -1.0), Vector2(100, 0), target, Transform2D.IDENTITY, true).is_empty(),
		"An edge-only tangent sweep counts for contact but cannot authorize sprite damage")
	var across_hole = _mask.from_image(_image(["x....x", "......", "......", "x....x"]))
	_check(_geometry.sweep(single, _at(-10, 1.25), Vector2(25, 0), across_hole, Transform2D.IDENTITY).is_empty(),
		"A projectile can cross the complete broad shape through transparent pixels")
	var starting: Dictionary = _geometry.sweep(single, _at(0.25, 0.25), Vector2(-10, 0), target, Transform2D.IDENTITY)
	_check(not starting.is_empty() and starting.get("fraction", 1.0) == 0.0
		and starting.get("starting_overlap", false), "The sweep identifies a positive starting overlap")
	_check(_geometry.sweep(single, _at(-1, 0.5), Vector2.LEFT * 10.0, target, Transform2D.IDENTITY).is_empty()
		and _geometry.sweep(single, _at(-1, 0.5), Vector2.DOWN * 10.0, target, Transform2D.IDENTITY).is_empty(),
		"A true starting boundary permits departing and tangent movement")
	var staged = _mask.from_image(_image(["x..", "...", "..x"]))
	var eventual: Dictionary = _geometry.sweep(single, _at(0, 1), Vector2.DOWN * 3.0, staged, _at(-1, 0))
	_check(eventual.is_empty(), "Moving through a transparent channel does not bind at an early boundary")
	eventual = _geometry.sweep(single, _at(0, 1), Vector2.DOWN * 3.0, staged, Transform2D.IDENTITY)
	_check(eventual.is_empty(), "A moving silhouette may graze a second disconnected opaque cell")
	var tandem = _mask.from_image(_image(["x..", "...", "...", "x.."]))
	eventual = _geometry.sweep(single, _at(0, 1), Vector2.DOWN * 3.0, tandem, Transform2D.IDENTITY)
	_check(not eventual.is_empty() and absf(eventual.fraction - 1.0 / 3.0) < 0.00001 and not eventual.starting_overlap,
		"A later solid face still blocks when leaving the boundary of another component")
	var rotated := Transform2D(0.47, Vector2(-2.0, 1.1), 0.12, Vector2(6, 10))
	var skimming: Dictionary = _geometry.sweep(single, rotated, Vector2(0, -32), target, _at(5, -5))
	_check(not skimming.is_empty() and skimming.get("fraction", 1.0) > 0.0 and skimming.get("fraction", 0.0) < 1.0,
		"A rotated, mirrored projectile uses its actual extents across the sweep")


func _check_areas() -> void:
	var single = _mask.from_image(_image(["x"]))
	_check(_geometry.circle(single, _at(1.99, 0), Vector2.ZERO, 2.0)
		and not _geometry.circle(single, _at(2.01, 0), Vector2.ZERO, 2.0),
		"A circle tests a real occupied edge, independent of the target center")
	_check(not _geometry.circle(single, _at(2.0, 0), Vector2.ZERO, 2.0)
		and _geometry.circle(single, _at(2.0, 0), Vector2.ZERO, 2.0, true),
		"An area uses declared boundary semantics")
	_check(not _geometry.ring_sector(single, _at(6, 0), Vector2.ZERO, 5.0, 8.0, 0.0, PI / 6.0)
		and _geometry.ring_sector(single, _at(-6, 0), Vector2.ZERO, 5.0, 8.0, 0.0, PI / 6.0),
		"An open angular sector excludes the complete silhouette inside the gap")
	_check(not _geometry.ring_sector(single, _at(0, 0), Vector2.ZERO, 5.0, 8.0, 0.0, 0.0)
		and not _geometry.ring_sector(single, _at(9, 0), Vector2.ZERO, 5.0, 8.0, 0.0, 0.0)
		and _geometry.ring_sector(single, _at(3, 4), Vector2.ZERO, 5.0, 8.0, 0.0, 0.0),
		"An annulus keeps both its inner and outer transparent space")


func _check_initial_escape() -> void:
	var supported := false
	for method in _geometry.get_script_method_list():
		if method.name == &"sweep" and method.args.size() >= 7:
			supported = true
	if not _check(supported, "An exact sweep supports recovering from only its initial overlap component"):
		return
	var single = _mask.from_image(_image(["x"]))
	var target = _mask.from_image(_image(["x.........x....x"]))
	var starts: Dictionary = _geometry.sweep(single, _at(10.2, 0.25), Vector2(8, 0), target, Transform2D.IDENTITY)
	_check(starts.get("starting_overlap", false), "The normal sweep identifies the initial invalid overlap")
	var later: Dictionary = _geometry.sweep(single, _at(10.2, 0.25), Vector2(8, 0), target,
		Transform2D.IDENTITY, false, true)
	_check(not later.is_empty() and absf(later.fraction - 0.475) < 0.00001
		and absf(later.position.x - 15.0) < 0.00005 and not later.starting_overlap,
		"Escaping an initial overlap still stops at a later separate occupied part of that target")
	_check(_geometry.sweep(single, _at(10.2, 0.25), Vector2(2, 0), target,
		Transform2D.IDENTITY, false, true).is_empty(), "A clean departure ignores only the valid initial component")
	var regions: Array[Rect2] = [Rect2(0, 0, 1, 1), Rect2(1, 0, 1, 1), Rect2(2, 0, 1, 1)]
	var linked = _mask.from_rectangles(regions)
	_check(_geometry.sweep(single, _at(0.25, 0), Vector2(2, 0), linked,
		Transform2D.IDENTITY, false, true).is_empty(), "Linked contact intervals form one uninterrupted initial component")
	var full = _mask.from_image(_image(["xxxxx"]))
	var entry: Dictionary = _geometry.sweep(single, _at(-3, 0.25), Vector2(10, 0), full,
		Transform2D.IDENTITY, false, true)
	_check(not entry.is_empty() and absf(entry.fraction - 0.2) < 0.00001,
		"Recovery mode still honors the earliest contact when there was no initial overlap")


func _check_randomized_reference() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 132541
	for index in 100:
		var left := _random_image(rng)
		var right := _random_image(rng)
		var mask_a = _mask.from_image(left)
		var mask_b = _mask.from_image(right)
		var xform_a := _random_transform(rng)
		var xform_b := _random_transform(rng)
		var oracle := _reference_overlap(left, xform_a, right, xform_b)
		var actual: bool = not _geometry.overlap(mask_a, xform_a, mask_b, xform_b).is_empty()
		_check(oracle == actual, "Optimized transformed occupancy agrees with cell clipping, case %d" % index)
		_check(oracle == _geometry.intersects(mask_a, xform_a, mask_b, xform_b),
			"Boolean transformed occupancy agrees with cell clipping, case %d" % index)

		var motion := Vector2(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))
		var expected := _reference_sweep(left, xform_a, motion, right, xform_b)
		var result: Dictionary = _geometry.sweep(mask_a, xform_a, motion, mask_b, xform_b)
		var detected := not result.is_empty()
		_check(detected == is_finite(expected) and (not detected or absf(result.fraction - expected) < 0.00015),
			"Optimized continuous sweep agrees with per-cell Minkowski hull, case %d (%s / %s)" % [
				index, result.get("fraction", INF), expected,
			])


func _reference_overlap(a: Image, ta: Transform2D, b: Image, tb: Transform2D) -> bool:
	for cell_a in _cells(a, ta):
		for cell_b in _cells(b, tb):
			var overlap := PackedVector2Array(cell_a)
			for index in cell_b.size():
				var edge := cell_b[(index + 1) % cell_b.size()] - cell_b[index]
				overlap = _clip(overlap, cell_b[index], edge)
			if _area(overlap) > REFERENCE_EPSILON:
				return true
	return false


func _reference_sweep(a: Image, ta: Transform2D, motion: Vector2, b: Image, tb: Transform2D) -> float:
	var best := INF
	for cell_a in _cells(a, ta):
		for cell_b in _cells(b, tb):
			var difference := PackedVector2Array()
			for q in cell_b:
				for r in cell_a:
					difference.append(q - r)
			var hull := Geometry2D.convex_hull(difference)
			if _area(hull) < 0.0:
				hull.reverse()
			var lo := 0.0
			var hi := 1.0
			for index in hull.size() - 1:
				var point := hull[index]
				var edge := hull[index + 1] - point
				var intercept := edge.cross(-point)
				var rate := edge.cross(motion)
				if absf(rate) <= REFERENCE_EPSILON:
					if intercept <= REFERENCE_EPSILON:
						hi = -1.0
					continue
				var crossing := -intercept / rate
				if rate > 0.0:
					lo = maxf(lo, crossing)
				else:
					hi = minf(hi, crossing)
			if hi - lo > REFERENCE_EPSILON:
				best = minf(best, lo)
	return best


func _clip(points: PackedVector2Array, point: Vector2, edge: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	if points.is_empty():
		return result
	var last := points[-1]
	var last_distance := edge.cross(last - point)
	for next in points:
		var distance := edge.cross(next - point)
		if (distance < 0.0) != (last_distance < 0.0):
			result.append(last.lerp(next, last_distance / (last_distance - distance)))
		if distance >= 0.0:
			result.append(next)
		last = next
		last_distance = distance
	return result


func _area(points: PackedVector2Array) -> float:
	var area := 0.0
	for index in points.size():
		area += points[index].cross(points[(index + 1) % points.size()])
	return area * 0.5


func _cells(source: Image, pose: Transform2D) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	for y in source.get_height():
		for x in source.get_width():
			if source.get_pixel(x, y).a <= 0.5:
				continue
			var point := Vector2(x, y)
			var polygon := PackedVector2Array([pose * point, pose * (point + Vector2.RIGHT),
				pose * (point + Vector2.ONE), pose * (point + Vector2.DOWN)])
			if _area(polygon) < 0.0:
				polygon.reverse()
			result.append(polygon)
	return result


func _random_image(rng: RandomNumberGenerator) -> Image:
	var source := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for y in 4:
		for x in 4:
			if rng.randf() < 0.38:
				source.set_pixel(x, y, Color.WHITE)
	return source


func _random_transform(rng: RandomNumberGenerator) -> Transform2D:
	var scale := Vector2(rng.randf_range(0.45, 1.8), rng.randf_range(0.45, 1.8))
	scale.x *= -1.0 if rng.randf() < 0.35 else 1.0
	scale.y *= -1.0 if rng.randf() < 0.35 else 1.0
	return Transform2D(rng.randf_range(-PI, PI), scale, rng.randf_range(-0.35, 0.35),
		Vector2(rng.randf_range(-4.5, 4.5), rng.randf_range(-4.5, 4.5)))


func _image(lines: Array[String]) -> Image:
	var result := Image.create_empty(lines[0].length(), lines.size(), false, Image.FORMAT_RGBA8)
	for y in lines.size():
		for x in lines[y].length():
			if lines[y][x] == "x":
				result.set_pixel(x, y, Color.WHITE)
	return result


func _at(x: float, y: float) -> Transform2D:
	return Transform2D(0.0, Vector2(x, y))


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(description)
	return condition
