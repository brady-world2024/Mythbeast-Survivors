extends RefCounted
## Collision in world space for unions of transformed occupied source cells.

const AlphaMask := preload("res://features/combat/silhouette/alpha_mask.gd")
const EPSILON := 0.00001
const MIN_DETERMINANT := 0.000000000001
const MIN_MOTION := 0.000000000001


static func overlap(mask_a: AlphaMask, transform_a: Transform2D, mask_b: AlphaMask,
		transform_b: Transform2D, include_touch: bool = false) -> Dictionary:
	return sweep(mask_a, transform_a, Vector2.ZERO, mask_b, transform_b, include_touch)


static func intersects(mask_a: AlphaMask, transform_a: Transform2D, mask_b: AlphaMask,
		transform_b: Transform2D, include_touch: bool = false) -> bool:
	return not _query(mask_a, transform_a, Vector2.ZERO, mask_b, transform_b,
		include_touch, false, true).is_empty()


static func sweep(mask_a: AlphaMask, transform_a: Transform2D, motion: Vector2,
		mask_b: AlphaMask, transform_b: Transform2D, include_touch: bool = false,
		ignore_initial_component: bool = false) -> Dictionary:
	return _query(mask_a, transform_a, motion, mask_b, transform_b,
		include_touch, ignore_initial_component, false)


static func _query(mask_a: AlphaMask, transform_a: Transform2D, motion: Vector2, mask_b: AlphaMask,
		transform_b: Transform2D, include_touch: bool, ignore_initial_component: bool,
		boolean_only: bool) -> Dictionary:
	if not _usable(mask_a, transform_a) or not _usable(mask_b, transform_b) or not motion.is_finite():
		return {}
	var world_a: Rect2 = transform_a * mask_a.bounds
	var world_b: Rect2 = transform_b * mask_b.bounds
	if not GeometryMath._allows_bounds(world_a, world_b, motion, EPSILON * Vector2.ONE):
		return {}
	var search := SweepSearch.new(transform_a, transform_b, motion, include_touch)
	return search.find(mask_a, mask_b, ignore_initial_component, boolean_only)


static func circle(mask: AlphaMask, transform: Transform2D, center: Vector2,
		radius: float, include_touch: bool = false) -> bool:
	return circle_contact(mask, transform, center, radius, include_touch).is_finite()


static func circle_contact(mask: AlphaMask, transform: Transform2D, center: Vector2,
		radius: float, include_touch: bool = false) -> Vector2:
	if not _usable(mask, transform) or not center.is_finite() or not is_finite(radius) or radius < 0.0:
		return Vector2.INF
	var limit := radius + EPSILON if include_touch else radius - EPSILON
	if limit < 0.0:
		return Vector2.INF
	# Test in circle-centered world space to retain accurate distance under a skewed mask.
	var pose := transform
	pose.origin -= center
	var limit_squared := limit * limit
	var pending: Array[int] = [0]
	while not pending.is_empty():
		var node: int = pending.pop_back()
		if _aabb_distance_squared(pose * mask.node_bounds[node]) > limit_squared:
			continue
		var left := mask.node_left[node]
		if left >= 0:
			pending.append(left)
			pending.append(mask.node_right[node])
			continue
		var first := mask.node_start[node]
		for index in range(first, first + mask.node_count[node]):
			var rectangle := mask.rectangles[mask.order[index]]
			var point := _closest_point(GeometryMath._corners(rectangle, pose))
			if point.length_squared() <= limit_squared:
				return point + center
	return Vector2.INF


static func ring_sector(mask: AlphaMask, transform: Transform2D, center: Vector2,
		inner: float, outer: float, gap_angle: float, gap_half_angle: float) -> bool:
	return ring_sector_contact(mask, transform, center, inner, outer, gap_angle, gap_half_angle).is_finite()


static func ring_sector_contact(mask: AlphaMask, transform: Transform2D, center: Vector2,
		inner: float, outer: float, gap_angle: float, gap_half_angle: float) -> Vector2:
	if not _usable(mask, transform) or not center.is_finite() or not is_finite(inner) \
		or not is_finite(outer) or not is_finite(gap_angle) or not is_finite(gap_half_angle) \
		or inner < 0.0 or outer - inner <= EPSILON or gap_half_angle >= PI:
		return Vector2.INF
	var pose := transform
	pose.origin -= center
	var gap := maxf(0.0, gap_half_angle)
	var inner_limit := pow(inner + EPSILON, 2.0) if inner > 0.0 else -1.0
	var outer_limit := pow(outer - EPSILON, 2.0)
	var first_ray := Vector2.from_angle(gap_angle + gap)
	var last_ray := Vector2.from_angle(gap_angle - gap)
	var middle_ray := -Vector2.from_angle(gap_angle)
	var pending: Array[int] = [0]
	while not pending.is_empty():
		var node: int = pending.pop_back()
		var limits: Rect2 = pose * mask.node_bounds[node]
		if _aabb_distance_squared(limits) >= outer_limit or _aabb_farthest_squared(limits) <= inner_limit:
			continue
		var left := mask.node_left[node]
		if left >= 0:
			pending.append(left)
			pending.append(mask.node_right[node])
			continue
		var first := mask.node_start[node]
		for index in range(first, first + mask.node_count[node]):
			var region := GeometryMath._corners(mask.rectangles[mask.order[index]], pose)
			if gap == 0.0:
				var point := _annulus_contact(region, inner_limit, outer_limit)
				if point.is_finite():
					return point + center
			else:
				# Split the allowed angular sector into convex wedges of at most 180 degrees.
				var first_half := _clip_sector(_clip_sector(region, first_ray, true), middle_ray, false)
				var point := _annulus_contact(first_half, inner_limit, outer_limit)
				if point.is_finite():
					return point + center
				var second_half := _clip_sector(_clip_sector(region, middle_ray, true), last_ray, false)
				point = _annulus_contact(second_half, inner_limit, outer_limit)
				if point.is_finite():
					return point + center
	return Vector2.INF


static func _usable(mask: AlphaMask, pose: Transform2D) -> bool:
	return mask != null and not mask.node_bounds.is_empty() and pose.is_finite() \
		and absf(pose.determinant()) >= MIN_DETERMINANT


static func _aabb_distance_squared(rectangle: Rect2) -> float:
	return Vector2.ZERO.clamp(rectangle.position, rectangle.end).length_squared()


static func _aabb_farthest_squared(rectangle: Rect2) -> float:
	var edge := rectangle.position.abs().max(rectangle.end.abs())
	return edge.length_squared()


static func _closest_point(points: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	var best_squared := INF
	var positive := false
	var negative := false
	for index in points.size():
		var start := points[index]
		var end := points[(index + 1) % points.size()]
		var edge := end - start
		var side := edge.cross(-start)
		positive = positive or side > 0.0
		negative = negative or side < 0.0
		var denom := edge.length_squared()
		var along := clampf(-start.dot(edge) / denom, 0.0, 1.0) if denom > 0.0 else 0.0
		var candidate := start + edge * along
		var distance_squared := candidate.length_squared()
		if distance_squared < best_squared:
			best = candidate
			best_squared = distance_squared
	return best if positive and negative else Vector2.ZERO


static func _annulus_contact(points: PackedVector2Array, inner: float, outer: float) -> Vector2:
	if points.size() < 3:
		return Vector2.INF
	var twice_area := 0.0
	for index in range(1, points.size() - 1):
		twice_area += (points[index] - points[0]).cross(points[index + 1] - points[0])
	if absf(twice_area) <= EPSILON * EPSILON:
		return Vector2.INF
	var nearest := _closest_point(points)
	var near_distance := nearest.length_squared()
	if near_distance >= outer:
		return Vector2.INF
	if near_distance > inner:
		return nearest
	var furthest := points[0]
	for corner in points:
		if corner.length_squared() > furthest.length_squared():
			furthest = corner
	if furthest.length_squared() <= inner:
		return Vector2.INF
	# The convex clipped cell contains the segment from its nearest to its furthest point.
	var distance := (inner + minf(furthest.length_squared(), outer)) * 0.5
	var displacement := furthest - nearest
	var length_squared := displacement.length_squared()
	var projection := nearest.dot(displacement)
	var fraction := (sqrt(projection * projection + length_squared * (distance - near_distance)) - projection) / length_squared
	return nearest.lerp(furthest, clampf(fraction, 0.0, 1.0))


static func _clip_sector(points: PackedVector2Array, ray: Vector2, keep_left: bool) -> PackedVector2Array:
	if points.is_empty():
		return points
	var normal := Vector2(-ray.y, ray.x)
	if not keep_left:
		normal = -normal
	return GeometryMath._clip_plane(points, normal, 0.0)


class GeometryMath:
	static func _allows_bounds(a: Rect2, b: Rect2, motion: Vector2, epsilon: Vector2) -> bool:
		var end_a := Rect2(a.position + motion, a.size)
		var swept := a.merge(end_a)
		return swept.position.x <= b.end.x + epsilon.x and swept.end.x >= b.position.x - epsilon.x \
			and swept.position.y <= b.end.y + epsilon.y and swept.end.y >= b.position.y - epsilon.y


	static func _corners(rect: Rect2, pose: Transform2D) -> PackedVector2Array:
		return PackedVector2Array([pose * rect.position, pose * Vector2(rect.end.x, rect.position.y),
			pose * rect.end, pose * Vector2(rect.position.x, rect.end.y)])


	static func _clip_plane(points: PackedVector2Array, axis: Vector2, plane: float,
			epsilon: float = 0.0) -> PackedVector2Array:
		if points.is_empty():
			return points
		var result := PackedVector2Array()
		var previous := points[-1]
		var before := axis.dot(previous) - plane
		for point in points:
			var distance := axis.dot(point) - plane
			if (before >= -epsilon) != (distance >= -epsilon):
				var fraction := clampf(before / (before - distance), 0.0, 1.0)
				result.append(previous.lerp(point, fraction))
			if distance >= -epsilon:
				result.append(point)
			previous = point
			before = distance
		return result


class SweepSearch:
	var _relative: Transform2D
	var _target_pose: Transform2D
	var _travel: Vector2
	var _include_touch: bool
	var _axes := PackedVector2Array()
	var _normals := PackedVector2Array()
	var _a_radius := PackedVector2Array()
	var _b_radius := PackedVector2Array()
	var _time_scale := PackedFloat64Array()
	var _entry_axes := PackedVector2Array()
	var _depth_scale := PackedFloat64Array()
	var _tolerance := PackedFloat64Array()
	var _bounds_tolerance: Vector2
	var _moving: bool
	var _world_distance: float
	var _contact_normal := Vector2.ZERO
	var _contact_initial := false
	var _contact_exit := 0.0

	func _init(transform_a: Transform2D, transform_b: Transform2D, motion: Vector2,
			include_touch: bool) -> void:
		var inv := transform_b.affine_inverse()
		_relative = inv * transform_a
		_target_pose = transform_b
		_travel = inv.basis_xform(motion)
		_include_touch = include_touch
		_world_distance = motion.length()
		_moving = _world_distance > MIN_MOTION
		_axes.append(Vector2.RIGHT)
		_axes.append(Vector2.DOWN)
		_add_axis(Vector2(-_relative.x.y, _relative.x.x).normalized())
		_add_axis(Vector2(-_relative.y.y, _relative.y.x).normalized())
		for axis in _axes:
			var world := Vector2(axis.dot(inv.x), axis.dot(inv.y))
			var length := world.length()
			_normals.append(world / length)
			_tolerance.append(EPSILON * length)
			_depth_scale.append(1.0 / length)
			_a_radius.append(Vector2(absf(axis.dot(_relative.x)), absf(axis.dot(_relative.y))))
			_b_radius.append(axis.abs())
			var speed := axis.dot(_travel)
			_time_scale.append(1.0 / speed if absf(speed) > MIN_MOTION else 0.0)
			_entry_axes.append(_normals[-1] * (-1.0 if speed > 0.0 else 1.0))
		_bounds_tolerance = Vector2(_tolerance[0], _tolerance[1])

	func find(mask_a: AlphaMask, mask_b: AlphaMask, ignore_initial_component: bool,
			boolean_only: bool) -> Dictionary:
		var best := INF
		var best_pair := Vector2i(-1, -1)
		var best_axis := Vector2.ZERO
		var best_overlap := false
		var intervals: Array[Dictionary] = []
		var initial_component := false
		var initial_frontier := 0.0
		var time_tolerance := EPSILON / _world_distance if _moving else 0.0
		var pending: Array[Vector2i] = [Vector2i.ZERO]
		# The same sweep expands every node and leaf until we find an earlier hit.
		var offset := _travel.min(Vector2.ZERO) - _bounds_tolerance
		var padding := _travel.abs() + 2.0 * _bounds_tolerance
		while not pending.is_empty():
			var pair: Vector2i = pending.pop_back()
			var a_box := _relative * mask_a.node_bounds[pair.x]
			var b_box := mask_b.node_bounds[pair.y]
			if not Rect2(a_box.position + offset, a_box.size + padding).intersects(b_box, true):
				continue
			var left_a := mask_a.node_left[pair.x]
			var left_b := mask_b.node_left[pair.y]
			if left_a >= 0 and (left_b < 0 or a_box.get_area() >= b_box.get_area()):
				pending.append(Vector2i(mask_a.node_right[pair.x], pair.y))
				pending.append(Vector2i(left_a, pair.y))
			elif left_b >= 0:
				pending.append(Vector2i(pair.x, mask_b.node_right[pair.y]))
				pending.append(Vector2i(pair.x, left_b))
			else:
				var first_a := mask_a.node_start[pair.x]
				var first_b := mask_b.node_start[pair.y]
				for ia in range(first_a, first_a + mask_a.node_count[pair.x]):
					var index_a := mask_a.order[ia]
					var a := mask_a.rectangles[index_a]
					var candidate_a := _relative * a
					var swept := Rect2(candidate_a.position + offset, candidate_a.size + padding)
					if not swept.intersects(b_box, true):
						continue
					for ib in range(first_b, first_b + mask_b.node_count[pair.y]):
						var index_b := mask_b.order[ib]
						var b := mask_b.rectangles[index_b]
						if not swept.intersects(b, true):
							continue
						if boolean_only:
							if _static_contact(a, b):
								return {"contact": true}
							continue
						var fraction := _rect_contact(a, b)
						if not is_finite(fraction) or fraction > best:
							continue
						var indices := Vector2i(index_a, index_b)
						if ignore_initial_component and _moving:
							initial_component = initial_component or _contact_initial
							# An uninterrupted chain covering the tick rules out a disconnected re-entry.
							if initial_component and fraction <= initial_frontier + time_tolerance:
								initial_frontier = maxf(initial_frontier, _contact_exit)
								if initial_frontier >= 1.0:
									return {}
							intervals.append({"start": fraction, "end": _contact_exit,
								"cells": indices, "normal": _contact_normal, "initial": _contact_initial})
							continue
						if fraction == best and ((best_overlap and not _contact_initial) \
							or (best_overlap == _contact_initial and indices >= best_pair)):
							continue
						best = fraction
						var travel := _travel * best
						offset = travel.min(Vector2.ZERO) - _bounds_tolerance
						padding = travel.abs() + 2.0 * _bounds_tolerance
						best_pair = indices
						best_overlap = _contact_initial
						best_axis = _contact_normal
						if not _moving or (best == 0.0 and best_overlap):
							return _result(a, b, best, best_axis, best_overlap)
		if ignore_initial_component and _moving:
			return _after_initial(mask_a, mask_b, intervals, initial_component)
		if best_pair.x < 0:
			return {}
		return _result(mask_a.rectangles[best_pair.x], mask_b.rectangles[best_pair.y],
			best, best_axis, best_overlap)

	func _static_contact(a: Rect2, b: Rect2) -> bool:
		var offset := b.get_center() - _relative * a.get_center()
		var half_a := a.size * 0.5
		var half_b := b.size * 0.5
		for index in _axes.size():
			var depth := _a_radius[index].dot(half_a) + _b_radius[index].dot(half_b) - absf(_axes[index].dot(offset))
			var tolerance := _tolerance[index]
			if depth < -tolerance if _include_touch else depth <= tolerance:
				return false
		return true

	func _after_initial(mask_a: AlphaMask, mask_b: AlphaMask, intervals: Array[Dictionary],
			initial_component: bool) -> Dictionary:
		# Only recovery queries collect intervals. Their connected union starts at the legacy overlap.
		intervals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.start < b.start if a.start != b.start else a.cells < b.cells)
		var occupied_until := 0.0
		var time_tolerance := EPSILON / _world_distance
		for hit in intervals:
			if not initial_component or hit.start > occupied_until + time_tolerance:
				return _result(mask_a.rectangles[hit.cells.x], mask_b.rectangles[hit.cells.y],
					hit.start, hit.normal, hit.initial)
			occupied_until = maxf(occupied_until, hit.end)
		return {}

	func _add_axis(axis: Vector2) -> void:
		for prior in _axes:
			if absf(prior.cross(axis)) <= MIN_MOTION:
				return
		_axes.append(axis)

	func _rect_contact(a: Rect2, b: Rect2) -> float:
		var offset := b.get_center() - _relative * a.get_center()
		var half_a := a.size * 0.5
		var half_b := b.size * 0.5
		var enter := -INF
		var leave := INF
		var tolerant_enter := -INF
		var tolerant_leave := INF
		var smallest_depth := INF
		var entry_axis := Vector2.ZERO
		var initial_axis := Vector2.ZERO
		var initial_overlap := true
		for index in _axes.size():
			var signed_distance := _axes[index].dot(offset)
			var extent := _a_radius[index].dot(half_a) + _b_radius[index].dot(half_b)
			var tolerance := _tolerance[index]
			var depth := extent - absf(signed_distance)
			initial_overlap = initial_overlap and depth > tolerance
			var world_depth := depth * _depth_scale[index]
			if world_depth < smallest_depth:
				smallest_depth = world_depth
				initial_axis = _normals[index] * (-1.0 if signed_distance >= 0.0 else 1.0)

			var effective_extent := extent + tolerance if _include_touch else extent - tolerance
			var scale := _time_scale[index]
			if scale == 0.0:
				if absf(signed_distance) > effective_extent \
					or (not _include_touch and absf(signed_distance) >= effective_extent):
					return INF
				continue
			var middle := signed_distance * scale
			var exact_range := extent * absf(scale)
			var accepted_range := effective_extent * absf(scale)
			var axis_enter := middle - exact_range
			if axis_enter > enter:
				enter = axis_enter
				entry_axis = _entry_axes[index]
			leave = minf(leave, middle + exact_range)
			tolerant_enter = maxf(tolerant_enter, middle - accepted_range)
			tolerant_leave = minf(tolerant_leave, middle + accepted_range)
			if tolerant_enter > tolerant_leave:
				return INF
		var first := maxf(0.0, tolerant_enter)
		var last := minf(1.0, tolerant_leave)
		if first > last or (not _include_touch and first >= last):
			return INF
		_contact_initial = initial_overlap
		_contact_normal = initial_axis if initial_overlap or enter < 0.0 else entry_axis
		_contact_exit = clampf(leave, 0.0, 1.0)
		return clampf(enter, 0.0, 1.0)

	func _result(a: Rect2, b: Rect2, fraction: float, normal: Vector2, initial: bool) -> Dictionary:
		var pose := _relative
		pose.origin += _travel * fraction
		var corners := GeometryMath._corners(a, pose)
		var region := GeometryMath._clip_plane(corners, Vector2.RIGHT, b.position.x, _bounds_tolerance.x)
		region = GeometryMath._clip_plane(region, Vector2.LEFT, -b.end.x, _bounds_tolerance.x)
		region = GeometryMath._clip_plane(region, Vector2.DOWN, b.position.y, _bounds_tolerance.y)
		region = GeometryMath._clip_plane(region, Vector2.UP, -b.end.y, _bounds_tolerance.y)
		var position := Vector2.ZERO
		if not region.is_empty():
			for point in region:
				position += point
			position /= region.size()
		else:
			# Only a tolerance-edge contact can reach here. Report the closest actual feature.
			var nearest := INF
			for corner in corners:
				var boundary_point := corner.clamp(b.position, b.end)
				var distance := corner.distance_squared_to(boundary_point)
				if distance < nearest:
					nearest = distance
					position = boundary_point
		return {"fraction": fraction, "normal": normal, "position": _target_pose * position,
			"starting_overlap": initial, "cell_a": a, "cell_b": b}
