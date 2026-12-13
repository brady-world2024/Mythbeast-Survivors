extends SceneTree

const FACADE := "res://features/combat/silhouette/combat_silhouette.gd"
const HERO = preload("res://features/player/player.tscn")
const SLIME = preload("res://features/enemies/forest_slime.tscn")
const BOLT = preload("res://features/combat/arcane_bolt.tscn")
const SHARD = preload("res://features/combat/crystal_shard.tscn")
const Weapon = preload("res://data/definitions/weapon_definition.gd")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var holder := Node2D.new()
	root.add_child(holder)
	var hero := HERO.instantiate() as CharacterBody2D
	var enemy := SLIME.instantiate() as CharacterBody2D
	hero.position = Vector2(0, 80)
	enemy.position = Vector2(100, 0)
	holder.add_child(hero)
	holder.add_child(enemy)
	hero.set_physics_process(false)
	hero.get_node("BasicAttack").set_physics_process(false)
	enemy.set_physics_process(false)
	enemy.set("target", hero)
	var health = enemy.get_node("Health")
	var initial: int = health.current
	await physics_frame
	var bolt := BOLT.instantiate() as CharacterBody2D
	var weapon := Weapon.new()
	weapon.damage = 5
	weapon.projectile_speed = 14000.0
	weapon.projectile_lifetime = 0.20
	holder.add_child(bolt)
	bolt.call("launch", Vector2(-25, 0), Vector2.RIGHT, weapon)
	await physics_frame
	await physics_frame
	_check(health.current == initial - 5, "A fast bolt strikes the visible slime once")
	_check(not bool(enemy.call("damage_player")), "A body hit request with separated drawn art must be rejected")
	if _check(ResourceLoader.exists(FACADE), "A shipped runtime facade exposes exact sprite poses"):
		await _check_runtime(load(FACADE), hero, enemy, holder)
		_check_rendered_frames(load(FACADE), holder)
		_check_partial_flight(load(FACADE), holder)
		await _check_wall_occlusion(holder)
	holder.queue_free()
	await process_frame
	print("Silhouette runtime smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_runtime(facade: Script, hero: CharacterBody2D, enemy: CharacterBody2D, holder: Node2D) -> void:
	var before: Rect2 = facade.bounds(hero)
	_check(before.has_area() and before.position.y + 70.0 < hero.position.y, "The occupied bounds include the actual hero artwork above its feet")
	enemy.position = Vector2(155, hero.position.y)
	await physics_frame
	var motion: Dictionary = facade.move_actor(hero, 1.0 / 60.0, Vector2(400, 0), false)
	_check(motion.get("actor") == enemy and hero.position.x > 0.0 and hero.position.x < enemy.position.x,
		"A continuous body sweep prevents crossing a solid silhouette")
	_check(facade.overlap(hero, enemy).is_empty() and not facade.overlap(hero, enemy, true).is_empty(),
		"The blocked hero is at silhouette boundary contact without positive penetration")
	var retreat: Dictionary = facade.move_actor(hero, 1.0 / 60.0, Vector2(-25, 0), false)
	_check(retreat.travel.x < -24.0, "The hero can immediately retreat from boundary contact")
	var hero_art := hero.get_node("VisualAnchor").get_child(0)
	hero_art.call("set_motion", Vector2(-1, 0), 1.0)
	var side: Rect2 = facade.bounds(hero)
	_check(side.has_area() and not side.size.is_equal_approx(before.size), "Directional artwork changes the registered silhouette")

	# Exercise a live near miss whose old ground-position circle would stop the shot.
	enemy.position = Vector2(90, 0)
	var enemy_art := enemy.get_node("Visual/Body") as Sprite2D
	enemy_art.position.y = -78.0
	var health = enemy.get_node("Health")
	var old: int = health.current
	var shot := BOLT.instantiate() as CharacterBody2D
	var weapon := Weapon.new()
	weapon.damage = 4
	weapon.projectile_speed = 14000.0
	weapon.projectile_lifetime = 0.15
	holder.add_child(shot)
	shot.call("launch", Vector2(-25, -5), Vector2.RIGHT, weapon)
	await physics_frame
	await physics_frame
	_check(health.current == old, "The fast flight through transparent space remains a genuine near miss")


func _check_rendered_frames(facade: Script, holder: Node2D) -> void:
	var source := Image.create_empty(8, 4, false, Image.FORMAT_RGBA8)
	source.fill(Color.TRANSPARENT)
	source.set_pixel(0, 1, Color.WHITE)
	source.fill_rect(Rect2i(6, 2, 2, 2), Color.WHITE)
	var texture := ImageTexture.create_from_image(source)
	var actor := CharacterBody2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.hframes = 2
	sprite.offset = Vector2(2, 5)
	actor.position = Vector2(20, 40)
	actor.scale = Vector2(2, 3)
	actor.add_child(sprite)
	holder.add_child(actor)
	facade.bind(actor, sprite)
	_check(facade.bounds(actor) == Rect2(24, 58, 2, 3), "Frame zero excludes transparent columns under its parent scale and offset")
	sprite.frame = 1
	_check(facade.bounds(actor) == Rect2(28, 61, 4, 6), "Changing the visible sheet frame immediately changes the current occupied cells")
	sprite.flip_h = true
	sprite.flip_v = true
	_check(facade.bounds(actor) == Rect2(24, 55, 4, 6), "Both mirrored axes follow the displayed Sprite2D frame")
	sprite.queue_free()
	var animation := AnimatedSprite2D.new()
	var library := SpriteFrames.new()
	var cropped := AtlasTexture.new()
	cropped.atlas = texture
	cropped.region = Rect2(4, 0, 4, 4)
	cropped.margin = Rect2(1, 2, 3, 2)
	library.add_frame(&"default", cropped)
	animation.sprite_frames = library
	animation.centered = false
	actor.add_child(animation)
	facade.bind(actor, animation)
	_check(facade.bounds(actor) == Rect2(26, 52, 4, 6), "Trimmed atlas frames preserve transparent margins in AnimatedSprite2D")


func _check_partial_flight(facade: Script, holder: Node2D) -> void:
	var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var actor := CharacterBody2D.new()
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.centered = false
	actor.position = Vector2(8, -2)
	actor.add_child(sprite)
	holder.add_child(actor)
	facade.bind(actor, sprite)
	actor.set_meta(&"combat_silhouette_step", {
		"frame": Engine.get_physics_frames(), "travel": Vector2(0, -8),
		"segments": [{"end": 1.0, "travel": Vector2(0, -8)}],
	})
	var mask: RefCounted = facade.texture_mask(sprite.texture)
	var flight := Vector2(12, 0)
	var full: Dictionary = facade.sweep_shape(mask, Transform2D.IDENTITY, flight, actor, false, true)
	var short: Dictionary = facade.sweep_shape(mask, Transform2D.IDENTITY, flight, actor, false, true, 0.25)
	_check(not full.is_empty(), "A living projectile contacts the target when it crosses the flight path")
	_check(short.is_empty(), "A projectile expiring early cannot hit a target's later movement")


func _check_wall_occlusion(holder: Node2D) -> void:
	var setup := Node2D.new()
	setup.position.y = 500.0
	holder.add_child(setup)
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var footprint := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 200)
	footprint.shape = rect
	wall.add_child(footprint)
	setup.add_child(wall)
	var hero := HERO.instantiate() as CharacterBody2D
	hero.position.x = 18.0
	setup.add_child(hero)
	hero.set_physics_process(false)
	hero.get_node("BasicAttack").set_physics_process(false)
	var art := hero.get("_body_art") as Sprite2D
	var source := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	source.fill(Color.WHITE)
	art.texture = ImageTexture.create_from_image(source)
	art.offset = Vector2.ZERO
	art.position = Vector2(-13, -15)
	art.scale = Vector2.ONE
	var health = hero.get_node("Health")
	var initial: int = health.current
	await physics_frame
	await physics_frame
	var weapon := Weapon.new()
	weapon.damage = 10
	weapon.projectile_speed = 5000.0
	weapon.projectile_lifetime = 0.2
	var shard := SHARD.instantiate() as CharacterBody2D
	setup.add_child(shard)
	shard.call("launch", setup.to_global(Vector2(-50, 0)), Vector2.RIGHT, weapon)
	await physics_frame
	await physics_frame
	_check(health.current == initial and shard.velocity.is_zero_approx() and shard.position.x < -2.0,
		"A thin World wall intercepts the visible shard tip before an occupied target immediately behind it")
	wall.free()
	shard.free()
	hero.set("_invulnerability_remaining", 0.0)
	health.configure(initial)
	await physics_frame
	shard = SHARD.instantiate() as CharacterBody2D
	setup.add_child(shard)
	shard.call("launch", setup.to_global(Vector2(-50, 0)), Vector2.RIGHT, weapon)
	await physics_frame
	await physics_frame
	_check(health.current == initial - 10, "Opening the same flight path permits the exact tip hit")
	setup.free()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(message)
	return condition
