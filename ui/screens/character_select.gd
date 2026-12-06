extends Control

signal back_requested
signal continue_requested
signal select_requested(id: StringName)
signal unlock_requested(id: StringName, cost: int)

const AbilityCatalog = preload("res://data/ability_catalog.gd")
const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const English = preload("res://data/localization/english.gd")

@onready var _roster: HBoxContainer = %Roster
@onready var _hero_action: Button = %HeroAction
@onready var _continue: Button = %Continue
@onready var _portrait_style := %PortraitFrame.get_theme_stylebox(&"panel").duplicate() as StyleBoxFlat

var _characters: Dictionary[StringName, CharacterDefinition] = {}
var _cards: Dictionary[StringName, Button] = {}
var _unlocked_ids: Array[StringName] = []
var _selected_id: StringName
var _preview_id: StringName
var _essence := 0
var _status: StringName


func configure(characters: Array[CharacterDefinition], unlocked_ids: Array[StringName], selected_id: StringName,
		essence: int) -> void:
	_characters.clear()
	for character in characters:
		if character != null and not character.id.is_empty() and not _characters.has(character.id):
			_characters[character.id] = character
	_preview_id = selected_id
	if is_node_ready():
		_build_roster()
	refresh(unlocked_ids, selected_id, essence)


func refresh(unlocked_ids: Array[StringName], selected_id: StringName, essence: int, status: StringName = &"") -> void:
	_unlocked_ids = unlocked_ids.duplicate()
	_selected_id = selected_id
	_essence = essence
	_status = status
	if not _characters.has(_preview_id):
		_preview_id = _characters.keys().front() if not _characters.is_empty() else &""
	if is_node_ready():
		_refresh_presentation()


func _ready() -> void:
	%Heading.text = tr(English.CHOOSE_YOUR_HERO)
	%Subtitle.text = tr(English.CHOOSE_YOUR_HERO_SUBTITLE)
	%MobilityCaption.text = tr(English.MOBILITY)
	%OffenseCaption.text = tr(English.OFFENSE)
	%StartingHeading.text = tr(English.STARTING_ABILITIES)
	%TalentCaption.text = tr(English.UNIQUE_TALENT)
	%Back.text = tr(English.BACK)
	_continue.text = tr(English.CONTINUE)
	%Back.pressed.connect(back_requested.emit)
	_hero_action.pressed.connect(_request_hero_action)
	_continue.pressed.connect(_request_continue)
	%PortraitFrame.add_theme_stylebox_override(&"panel", _portrait_style)
	_build_roster()
	_refresh_presentation()


func _build_roster() -> void:
	for child in _roster.get_children():
		_roster.remove_child(child)
		child.queue_free()
	_cards.clear()
	for character in _characters.values():
		var button := Button.new()
		button.name = String(character.id).to_pascal_case()
		button.custom_minimum_size = Vector2(82, 112)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.theme_type_variation = &"SecondaryButton"
		button.toggle_mode = true
		button.accessibility_name = tr(character.display_name)
		button.pressed.connect(_preview.bind(character.id))
		_roster.add_child(button)
		_cards[character.id] = button
		_add_roster_content(button, character)


func _add_roster_content(button: Button, character: CharacterDefinition) -> void:
	var stack := VBoxContainer.new()
	stack.name = "Content"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override(&"separation", 0)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var portrait := TextureRect.new()
	portrait.texture = character.portrait
	portrait.custom_minimum_size.y = 53
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(portrait)
	var title := Label.new()
	title.text = tr(character.display_name)
	title.theme_type_variation = &"SectionLabel"
	title.add_theme_font_size_override(&"font_size", 19)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(title)
	var status := Label.new()
	status.name = "CardStatus"
	status.theme_type_variation = &"CaptionLabel"
	status.add_theme_font_size_override(&"font_size", 14)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(status)


func _preview(id: StringName) -> void:
	if not _characters.has(id):
		return
	if _preview_id != id:
		_preview_id = id
		_status = &""
		%DetailsScroll.scroll_vertical = 0
	_refresh_presentation()


func _refresh_presentation() -> void:
	%Balance.update_balance(_essence)
	var character := _characters.get(_preview_id) as CharacterDefinition
	for id in _cards:
		var button := _cards[id]
		var roster_character := _characters[id]
		var is_selected := id == _selected_id and _is_unlocked(id)
		var state := English.HERO_SELECTED if is_selected else (English.HERO_UNLOCKED if _is_unlocked(id) else English.LOCKED)
		button.set_pressed_no_signal(id == _preview_id)
		button.get_node("Content/CardStatus").text = tr(state)
		button.accessibility_description = "%s. %s." % [tr(roster_character.title), tr(state)]
	_continue.disabled = not _can_continue()
	%DetailsCard.visible = character != null
	if character == null:
		return
	_populate_details(character)
	var unlocked := _is_unlocked(character.id)
	_hero_action.disabled = unlocked and character.id == _selected_id
	if not unlocked:
		_hero_action.text = tr(English.UNLOCK_HERO_FORMAT) % character.unlock_cost
	else:
		_hero_action.text = tr(English.HERO_SELECTED if _hero_action.disabled else English.SELECT_HERO)
	%Status.text = _status_text(character)
	%Status.visible = not %Status.text.is_empty()


func _populate_details(character: CharacterDefinition) -> void:
	%HeroName.text = tr(character.display_name)
	%HeroClass.text = tr(character.title)
	%HeroDescription.text = tr(character.description)
	%Playstyle.text = tr(character.playstyle)
	%HeroPortrait.texture = character.portrait
	%HeroHealth.text = tr(English.HERO_HP_FORMAT) % character.max_health
	%HeroMobility.text = tr(character.mobility)
	%HeroOffense.text = tr(character.offense)
	%TalentName.text = tr(character.talent_name)
	%TalentDescription.text = tr(character.talent_description)
	%StartingAbilities.text = _starting_abilities_text(character)
	_portrait_style.bg_color = Color("#fff6e5").lerp(character.accent_color, 0.19)
	_portrait_style.border_color = character.accent_color
	%HeroClass.add_theme_color_override(&"font_color", character.accent_color.darkened(0.23))


func _starting_abilities_text(character: CharacterDefinition) -> String:
	var names := PackedStringArray()
	for id in character.starting_abilities:
		var ability := AbilityCatalog.definition_for(id)
		if ability != null:
			names.append(tr(English.STARTING_ABILITY_FORMAT) % [tr(ability.display_name), character.starting_abilities[id]])
	return "\n".join(names)


func _status_text(character: CharacterDefinition) -> String:
	match _status:
		&"unaffordable":
			return tr(English.NOT_ENOUGH_ESSENCE)
		&"save_failed":
			return tr(English.HERO_PROGRESS_SAVE_FAILED)
		&"unlocked":
			return tr(English.HERO_UNLOCKED_MESSAGE) % tr(character.display_name)
		&"invalid", &"locked":
			return tr(English.HERO_UNAVAILABLE)
	return ""


func _is_unlocked(id: StringName) -> bool:
	return _unlocked_ids.has(id)


func _can_continue() -> bool:
	return _characters.has(_preview_id) and _preview_id == _selected_id and _is_unlocked(_preview_id)


func _request_continue() -> void:
	if _can_continue():
		continue_requested.emit()


func _request_hero_action() -> void:
	var character := _characters.get(_preview_id) as CharacterDefinition
	if character == null or _hero_action.disabled:
		return
	if not _is_unlocked(character.id):
		_hero_action.disabled = true
		unlock_requested.emit(character.id, character.unlock_cost)
	elif character.id != _selected_id:
		_hero_action.disabled = true
		select_requested.emit(character.id)
