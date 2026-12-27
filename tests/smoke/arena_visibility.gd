extends SceneTree
## Keep the camera, the boss intro and reward placement aligned at every screen corner.

const Grove := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const Caverns := preload("res://features/levels/crystal_caverns/crystal_caverns.tscn")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const Arena = preload("res://features/levels/whispering_grove/whispering_grove.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for window in [Vector2i(432, 768), Vector2i(432, 960), Vector2i(640, 800)]:
		root.size = window
		for scene in [Grove, Caverns]:
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
				await _check_site(scene, corner)
	print("Arena visibility smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_site(scene: PackedScene, corner: Vector2) -> void:
	var arena := scene.instantiate() as Arena
	root.add_child(arena)
	arena._spawner.stop()
	await _settle()
	var field := arena._spawn_bounds()
	var hero := arena._player
	hero.position = corner * (field.size * 0.5 - Vector2(17, 17))
	await _settle()
	var label := "%s %s %s" % [arena.name, root.size, corner]
	var safe := arena._movement_area.get_global_rect()
	var projected := arena.get_canvas_transform()
	_check(safe.encloses(projected * Silhouette.bounds(hero)) and arena._spawn_bounds().is_equal_approx(field),
		label + " keeps the hero visible without shifting the arena")
	_check(safe.encloses(projected * arena._chest_drop_bounds()), label + " keeps new drops in the visible field")
	if corner == Vector2.ZERO:
		_check_approaches(arena, label)
	arena._timeline.advance(180.0)
	await _settle()
	if _check(is_instance_valid(arena._boss), label + " has a legal boss entry"):
		for phase in ["intro", "fight"]:
			safe = arena._movement_area.get_global_rect()
			projected = arena.get_canvas_transform()
			_check(safe.encloses(projected * Silhouette.bounds(arena._boss))
				and safe.encloses(projected * Silhouette.bounds(hero)),
				label + " shows both combatants during " + phase)
			if phase == "intro":
				arena._timeline.advance(2.4)
				await _settle()
	arena.free()


func _check_approaches(arena: Arena, label: String) -> void:
	var hero := Silhouette.bounds(arena._player)
	var spawner := arena._spawner
	spawner.seed_spawns(53)
	var clear := true
	for trial in 32:
		var point := spawner._find_spawn_position(23.0)
		var closest := point.clamp(hero.position, hero.end)
		clear = clear and point.is_finite() and point.distance_to(closest) >= spawner.minimum_spawn_distance
	_check(clear, label + " leaves reaction room beside the whole hero, including the head")


func _settle() -> void:
	for frame in 5:
		await physics_frame


func _check(ok: bool, message: String) -> bool:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(message)
	return ok
