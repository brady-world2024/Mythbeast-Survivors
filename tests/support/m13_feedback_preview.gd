extends SceneTree
## Captures actual Settings and deliberately staged resolved-hit feedback in an isolated app.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Health := preload("res://features/combat/health.gd")
const Enemy := preload("res://features/enemies/enemy_actor.gd")
const Golem := preload("res://features/enemies/moss_golem.tscn")

var _app: Node
var _folder: String
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		printerr("Pass an absolute output directory and use a renderer.")
		quit(2)
		return
	_folder = args[0]
	if not _check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "The capture directory is available"):
		quit(2)
		return
	_app = Fixture.instantiate()
	root.add_child(_app)
	await _frames(6)
	var settings := _app.find_child("Settings", true, false) as Button
	settings.pressed.emit()
	await _frames(6)
	var shake := _app.find_child("ScreenShake", true, false) as OptionButton
	_check(shake != null and shake.selected == 1 and shake.item_count == 4, "The visible Settings selector offers all shake levels")
	await _capture("m13-feedback-settings")
	var back := _app.find_child("Back", true, false) as Button
	back.pressed.emit()
	await _frames(6)
	if _check(bool(_app.call("_start_run", &"whispering_grove", &"normal", &"aster")), "Aster starts the real Grove"):
		await _combat()
	print("Feedback preview: %d checks, %d failures" % [_checks, _failures])
	_app.call("request_quit", int(_failures > 0))


func _combat() -> void:
	var arena := _app.get("_screen") as Node2D
	arena.get_node("%WaveSpawner").call("stop")
	var hero := arena.get_node("%Player") as Node2D
	var health := hero.get_node("Health") as Health
	var enemy := Golem.instantiate() as Enemy
	enemy.position = hero.position + Vector2(120, 20)
	enemy.target = hero
	var entities := arena.get_node("%Entities")
	entities.add_child(enemy)
	enemy.set_physics_process(false)
	arena.call("_track_enemy_reward", enemy)
	enemy.health.damage(11, {"category": &"heavy_magic", "position": enemy.global_position + Vector2(0, -40)})
	_check(bool(hero.call("receive_damage", 76)), "The staged injury was accepted by the actual player damage path")
	await _frames(4)
	var hud := arena.get_node("%HUD")
	var hp := hud.get_node("%Health") as ProgressBar
	var trail := hud.get_node("%HealthTrail") as ProgressBar
	_check(hp.value == 24.0 and trail.value > hp.value, "Immediate low HP and the delayed trail are separately visible")
	await _capture("m13-feedback-impact")
	for frame in range(40):
		await physics_frame
	_check(health.heal(50) == 50 and hp.value == 74.0, "Healing applies through actual Health and updates the HUD")
	await _frames(3)
	await _capture("m13-feedback-healing")


func _capture(stem: String) -> void:
	await RenderingServer.frame_post_draw
	var screen := root.get_texture().get_image()
	_check(screen != null and screen.save_png(_folder.path_join(stem + ".png")) == OK, "Rendered " + stem)


func _frames(amount: int) -> void:
	for frame in amount:
		await process_frame


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
	return condition
