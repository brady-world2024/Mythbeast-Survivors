extends SceneTree
## Production attack paths must admit actual artwork at a circle or sector edge.

const HERO := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const MOSS_GOLEM := preload("res://features/enemies/moss_golem.tscn")
const GROVE_BOSS := preload("res://features/bosses/ancient_grove_beast.tscn")
const PRISMHEART := preload("res://features/bosses/prismheart_guardian.tscn")
const Targets := preload("res://features/combat/combat_targets.gd")
const Silhouette := preload("res://features/combat/silhouette/combat_silhouette.gd")
const Player := preload("res://features/player/player.gd")
const Grove := preload("res://features/bosses/ancient_grove_beast.gd")
const Prismheart := preload("res://features/bosses/prismheart_guardian.gd")
const Hazard := preload("res://features/levels/hazards/timed_hazard.gd")
const HazardDefinition := preload("res://data/definitions/hazard_definition.gd")
const BLADE_CENTER := Vector2(70.0, -68.0)

var _world: Node2D
var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_area_and_pulse()
	_check_chase_witness()
	_check_golem_witness()
	_check_grove_stomp()
	_check_prismheart_attacks()
	await _check_spirit_blade()
	_check_blade_sweeps()
	print("Silhouette attacks smoke: %d checks, %d failures" % [_checks, _failed])
	quit(int(_failed > 0))


func _check_area_and_pulse() -> void:
	_make_world()
	var enemy := SLIME.instantiate() as Node2D
	enemy.position = Vector2(130.0, 0.0)
	_world.add_child(enemy)
	var enemy_body := enemy.get_node("Visual/Body") as Sprite2D
	var enemy_edge := _top_pixel(enemy_body)
	var enemies: Array[Node] = [enemy]
	var circle_hits: Array[Vector2] = []
	enemy.get_node("Health").damage_resolved.connect(
		func(result): circle_hits.append(result.context.get("position", Vector2.INF)))
	_check(enemy_edge.distance_to(enemy.global_position) > 3.0, "The evaluated enemy pixel is away from its anchor")
	_check(Targets.damage_area(enemies, enemy_edge, 3.0, 4) == 1
		and enemy.get_node("Health").get("current") == 26,
		"A real area attack damages occupied artwork even with the enemy anchor outside")
	_check(circle_hits.size() == 1 and circle_hits[0].distance_to(enemy_edge) < 3.0,
		"Area feedback records a point inside both the disk and target artwork")
	_check(Targets.damage_area(enemies, enemy_edge + Vector2(0.0, -10.0), 2.0, 4) == 0,
		"A circle clear of the uppermost occupied pixel is a miss")

	var hero := _make_hero()
	var hero_edge := _top_pixel(_hero_body(hero))
	var crystal := Hazard.new()
	var definition := HazardDefinition.new()
	definition.radius = 7.0
	crystal.position = hero_edge
	crystal.configure(definition, 0.0)
	_world.add_child(crystal)
	var random := RandomNumberGenerator.new()
	crystal.advance(0.01, true, hero, random)
	_check(crystal.state == Hazard.State.WARNING and hero.health.current == 100,
		"The hazard remains harmless during warning even over real artwork")
	crystal.advance(definition.warning_duration, true, hero, random)
	_check(crystal.state == Hazard.State.RECOVERY and hero.health.current == 92,
		"The hazard matches its visible circle against the hero's visible artwork")
	crystal.advance(0.1, true, hero, random)
	_check(hero.health.current == 92, "The accepted hazard hit cannot repeat in recovery")


func _check_chase_witness() -> void:
	_make_world()
	var hero := _make_hero()
	hero.position = Vector2(352.8112793, 332.1325684)
	var slime := SLIME.instantiate() as Node2D
	slime.position = Vector2(291.8112793, 356.2696533)
	_world.add_child(slime)
	slime.set("target", hero)
	var image := Image.create_empty(50, 75, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	var hero_art := _hero_body(hero)
	var slime_art := slime.get_node("Visual/Body") as Sprite2D
	for art in [hero_art, slime_art]:
		art.texture = texture
		art.offset = Vector2.ZERO
	hero_art.position = Vector2.ZERO
	hero_art.scale = Vector2.ONE
	slime_art.position = Vector2(2.395190239, 1.513230324)
	slime_art.scale = Vector2(0.938213408, 1.021854281)
	slime_art.rotation = 0.093923576
	slime.set("_step_delta", 0.5)
	var points: Array[Vector2] = []
	hero.health.damage_resolved.connect(
		func(result): points.append(result.context.get("position", Vector2.INF)))
	slime.call("_step_ai", 1.0 / 60.0)
	_check(hero.health.current == 92 and points.size() == 1
		and points[0].distance_to(Vector2(327.8113, 319.1971)) < 0.01,
		"Chase damage preserves the confirmed sweep contact after rounding the body position")


func _check_golem_witness() -> void:
	_make_world()
	var hero := _make_hero()
	var body := _hero_body(hero)
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	body.texture = ImageTexture.create_from_image(image)
	body.offset = Vector2.ZERO
	body.position = Vector2(0.0, -110.0)
	body.scale = Vector2.ONE
	var golem := MOSS_GOLEM.instantiate() as Node2D
	golem.position = body.position
	_world.add_child(golem)
	golem.set("target", hero)
	var contacts: Array[Vector2] = []
	hero.health.damage_resolved.connect(
		func(result): contacts.append(result.context.get("position", Vector2.INF)))
	golem.call("_resolve_slam")
	_check(hero.health.current == 86 and contacts == [body.global_position],
		"Moss Golem reports the occupied slam contact rather than the hero's feet outside the disk")


func _check_grove_stomp() -> void:
	_make_world()
	var hero := _make_hero()
	var boss := GROVE_BOSS.instantiate() as Grove
	var edge := _top_pixel(_hero_body(hero))
	boss.position = edge + Vector2(0.0, -80.0)
	_world.add_child(boss)
	boss.start(hero)
	_check(boss.position.distance_to(hero.position) > boss.definition.stomp_radius,
		"The stomp fixture leaves the hero anchor beyond its warning")
	boss._resolve_stomp()
	_check(hero.health.current == 82 and boss.attack_state == Grove.State.RECOVERY,
		"Grove Stomp applies damage to visible artwork inside the warning, once at impact")


func _check_prismheart_attacks() -> void:
	_make_world()
	var hero := _make_hero()
	var boss := PRISMHEART.instantiate() as Prismheart
	boss.position = Vector2(-170.0, -170.0)
	_world.add_child(boss)
	boss.start(hero)
	var hero_edge := _top_pixel(_hero_body(hero))
	boss._shard_points = PackedVector2Array([hero_edge, hero_edge + Vector2(2, 0)])
	boss._resolve_shardfall()
	_check(hero.health.current == 88 and boss.attack_state == Prismheart.State.RECOVERY,
		"One Shardfall impact applies one hit to the visible hero beyond the old anchor test")

	_make_world()
	hero = _make_hero()
	hero.position = Vector2(100, 0)
	var body := _hero_body(hero)
	var test_image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	test_image.fill(Color.WHITE)
	body.texture = ImageTexture.create_from_image(test_image)
	body.offset = Vector2.ZERO
	body.scale = Vector2.ONE
	body.position = Vector2(0, 28)
	boss = PRISMHEART.instantiate() as Prismheart
	boss.definition = boss.definition.duplicate()
	boss.definition.set("burst_gap_degrees", 15.0)
	_world.add_child(boss)
	boss.start(hero)
	boss._origin = Vector2.ZERO
	boss._gap_angle = 0.0
	boss._wave_radius = 90.0
	boss.attack_state = Prismheart.State.RESONANCE_WAVE
	var wave_hits: Array[Vector2] = []
	hero.health.damage_resolved.connect(
		func(result): wave_hits.append(result.context.get("position", Vector2.INF)))
	boss._advance_wave(0.10)
	_check(hero.health.current == 84 and boss._wave_hit,
		"The swept ring hits occupied artwork extending outside its safe sector even if the feet are inside")
	_check(wave_hits.size() == 1 and wave_hits[0].is_finite() and wave_hits[0].y >= 20.0
		and absf(wave_hits[0].angle()) > boss._gap_half_angle(),
		"The expanding ring reports contact on the occupied segment outside the gap")
	boss._advance_wave(0.05)
	_check(hero.health.current == 84, "A cast of the expanding ring can apply damage once")


func _make_world() -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	root.add_child(_world)


func _check_spirit_blade() -> void:
	_make_world()
	var hero := _make_hero()
	hero.basic_attack.set_physics_process(false)
	hero.abilities.apply_upgrade(&"spirit_blades")
	var blades := hero.abilities.effect_for(&"spirit_blades")
	blades.set_physics_process(false)
	var transparent_gap := _spawn_dot(BLADE_CENTER + Vector2(0, 18))
	var visible_blade := _spawn_dot(BLADE_CENTER)
	await physics_frame
	await physics_frame
	blades.set("_angle", 0.0)
	if blades.has_method("_refresh_sweep"):
		blades.call("_refresh_sweep")
	blades.call("_strike_contacts")
	_check(transparent_gap.get_node("Health").get("current") == 30,
		"The old nearby orbit proxy cannot hurt artwork below the blade's visible tip")
	_check(visible_blade.get_node("Health").get("current") == 22,
		"The visible blade strikes a tiny target at its actual drawn position")
	blades.call("_strike_contacts")
	_check(visible_blade.get_node("Health").get("current") == 22,
		"The accepted blade contact starts a per-target cooldown")


func _check_blade_sweeps() -> void:
	_make_world()
	var hero := _make_hero()
	hero.abilities.apply_upgrade(&"spirit_blades")
	var blades := hero.abilities.effect_for(&"spirit_blades")
	var arc_hit := _spawn_dot(BLADE_CENTER)
	var orbit_proxy_miss := _spawn_dot(BLADE_CENTER + Vector2(9, 0))
	blades.set("_angle", -0.4)
	blades.call("_refresh_sweep")
	blades.call("_strike_contacts")
	_check(arc_hit.get_node("Health").get("current") == 30,
		"The target is outside the first blade pose before sweeping the arc")
	blades.call("_physics_process", 0.8 / PI)
	_check(arc_hit.get_node("Health").get("current") == 22,
		"The moving blade hits between two endpoint poses clear of the target")
	_check(orbit_proxy_miss.get_node("Health").get("current") == 30,
		"A nearby target beyond the curved blade envelope stays unharmed")

	arc_hit.free()
	orbit_proxy_miss.free()
	var crossing := _spawn_dot(BLADE_CENTER + Vector2(0, 40)) as CharacterBody2D
	var motion := Silhouette.move_actor(crossing, 1.0 / 60.0, Vector2(0.0, -80.0), false)
	blades.set("_angle", 0.0)
	blades.call("_refresh_sweep")
	blades.call("_strike_contacts")
	_check(motion.travel.is_equal_approx(Vector2(0.0, -80.0)) and crossing.get_node("Health").get("current") == 22,
		"Relative movement confirms a target crossing the visible blade between endpoint poses")
	crossing.free()

	# This path turns before passing the blade. Its start-to-finish chord would cross the art.
	var sliding := _spawn_dot(BLADE_CENTER + Vector2(30, -40))
	sliding.set_meta(&"combat_silhouette_step", {
		"frame": Engine.get_physics_frames(), "travel": Vector2(60.0, -80.0),
		"segments": [{"end": 0.5, "travel": Vector2(60.0, 0.0)},
			{"end": 1.0, "travel": Vector2(0.0, -80.0)}],
	})
	blades.call("_strike_contacts")
	_check(sliding.get_node("Health").get("current") == 30,
		"The blade cannot hit a chord across the corner of the target movement path")


func _spawn_dot(at: Vector2) -> Node2D:
	var enemy := SLIME.instantiate() as Node2D
	enemy.position = at
	_world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.set_process(false)
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var body := enemy.get_node("Visual/Body") as Sprite2D
	body.texture = ImageTexture.create_from_image(image)
	body.offset = Vector2.ZERO
	body.position = Vector2.ZERO
	body.scale = Vector2.ONE
	return enemy


func _make_hero() -> Player:
	var hero := HERO.instantiate() as Player
	_world.add_child(hero)
	return hero


func _hero_body(hero: Player) -> Sprite2D:
	return hero.get_node("VisualAnchor").get_child(0).get_node("Body") as Sprite2D


func _top_pixel(body: Sprite2D) -> Vector2:
	var image := body.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var rect := body.get_rect()
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				var center := Vector2(x + 0.5, y + 0.5) * rect.size / Vector2(image.get_size())
				return body.to_global(rect.position + center)
	return body.global_position


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failed += 1
		printerr(message)
