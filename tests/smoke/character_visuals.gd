extends SceneTree

const Roster = preload("res://data/character_roster.gd")
const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const Player = preload("res://features/player/player.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var portraits: Array[Texture2D] = []
	var side_textures: Array[Texture2D] = []
	var rear_textures: Array[Texture2D] = []
	var outcomes: Array[Texture2D] = []
	for character in Roster.new().characters():
		var world := Node2D.new()
		root.add_child(world)
		var hero := PLAYER.instantiate() as Player
		if not _check(hero.configure_run(character), "%s can use the shared Player scene" % character.display_name):
			hero.free()
			world.free()
			continue
		world.add_child(hero)
		var anchor := hero.get_node("VisualAnchor")
		var visual := anchor.get_child(0)
		var body := visual.get_node("Body") as Sprite2D
		var expression := body.get_node("Expression") as Sprite2D
		_check(anchor.get_child_count() == 1 and visual.get_node("Shadow") is Sprite2D,
			"%s instantiates one visual with a grounded shadow" % character.display_name)
		_check(body.texture == character.portrait and body.texture.get_size() == Vector2(244, 300),
			"%s's portrait uses the matching front art and shared scale" % character.display_name)
		_check(not portraits.has(body.texture) and not side_textures.has(visual.side_texture)
			and not rear_textures.has(visual.back_texture) and not outcomes.has(expression.texture),
			"%s has a distinct set of directional and outcome art" % character.display_name)
		portraits.append(body.texture)
		side_textures.append(visual.side_texture)
		rear_textures.append(visual.back_texture)
		outcomes.append(expression.texture)

		visual.set_motion(Vector2.RIGHT, 1.0)
		_check(body.texture == visual.side_texture and not body.flip_h, "Right uses the side sprite")
		visual.set_motion(Vector2.LEFT, 1.0)
		_check(body.texture == visual.side_texture and body.flip_h, "Left mirrors the side sprite")
		visual.set_motion(Vector2.UP, 1.0)
		_check(body.texture == visual.back_texture and not body.flip_h, "Up uses the back sprite")
		visual.set_motion(Vector2.DOWN, 1.0)
		_check(body.texture == character.portrait and not body.flip_h, "Down restores the front sprite")

		await _check_attack_feedback(hero, visual, world, character)
		_check(not hero.receive_damage(2, {"contact_confirmed": false})
			and hero._invulnerability_remaining == 0.0, "A missed attack never starts the invulnerability window")
		hero.receive_damage(2)
		_check(float(visual.get("_hit_remaining")) > 0.0, "Applied player damage starts the hit reaction")
		_check(body.material is ShaderMaterial, "Accepted damage starts a body-aligned protection outline")
		hero.set_physics_process(false)
		hero._physics_process(0.2)
		_check(body.material is ShaderMaterial and not hero.receive_damage(2),
			"The outline persists after the damage flash and while damage is rejected")
		Comfort.hit_flash = false
		hero._physics_process(0.01)
		_check(body.material == null and not hero.receive_damage(2), "Hit Flash settings hide the outline without removing protection")
		Comfort.hit_flash = true
		hero._physics_process(0.3)
		_check(body.material == null and hero.receive_damage(2), "The outline expires with invulnerability")
		hero.play_result(character.id != &"bram")
		_check(expression.visible and expression.hframes == 2 and expression.frame == (0 if character.id == &"bram" else 1),
			"%s selects the matching outcome expression" % character.display_name)
		world.free()
	print("Character visuals smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_attack_feedback(hero: Player, visual: Node, world: Node2D, character: CharacterDefinition) -> void:
	var effects := Node2D.new()
	world.add_child(effects)
	hero.basic_attack.set("projectile_parent", effects)
	hero.abilities.projectile_parent = effects
	var target := SLIME.instantiate() as CharacterBody2D
	target.position = Vector2(70.0 if character.id == &"bram" else 139.0, 0.0)
	world.add_child(target)
	target.set_physics_process(false)
	for tick in range(1, 12):
		await physics_frame
		if float(visual.get("_cast_remaining")) > 0.0:
			_check(true, "%s's starter attack animates the shared visual" % character.display_name)
			return
	_check(false, "%s's starter attack animates the shared visual" % character.display_name)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
