extends Camera2D
## Pan only as the hero approaches the visible edges. The map stays in world space.

const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const EASE_DISTANCE := 20.0

var _hero: CharacterBody2D
var _play_area: Control
var _margin: Vector2


func follow(hero: CharacterBody2D, play_area: Control) -> void:
	_hero = hero
	_play_area = play_area
	# Reserve the resting body plus headroom for all facings, stride, and hit feedback.
	# The camera must not bob with individual animation frames.
	var art := Silhouette.bounds(hero)
	_margin = Vector2(art.size.x * 0.5 + 24.0, hero.global_position.y - art.position.y + 40.0)
	process_physics_priority = 100
	refresh()


func _physics_process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if not is_instance_valid(_hero) or not _play_area.get_global_rect().has_area():
		return
	var area := _play_area.get_global_rect()
	var feet := _hero.global_position * zoom + get_viewport_rect().size * 0.5
	var near := area.position + _margin * zoom - feet
	var far := feet - area.end + Vector2(_margin.x, 36.0) * zoom
	var target := Vector2(_overflow(far.x) - _overflow(near.x), _overflow(far.y) - _overflow(near.y)) / zoom
	if not global_position.is_equal_approx(target):
		global_position = target
		force_update_scroll()


func _overflow(distance: float) -> float:
	if distance >= EASE_DISTANCE:
		return distance
	var ramp := maxf(0.0, distance + EASE_DISTANCE)
	return ramp * ramp / (4.0 * EASE_DISTANCE)


func world_rect(screen: Rect2) -> Rect2:
	# Keep cosmetic shake out of spawn and placement queries.
	return Rect2(global_position + (screen.position - get_viewport_rect().size * 0.5) / zoom, screen.size / zoom)
