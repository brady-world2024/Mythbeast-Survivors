extends Button

const English = preload("res://data/localization/english.gd")

@onready var _insets: MarginContainer = $Insets
@onready var _icon: TextureRect = %AbilityIcon
@onready var _title: Label = %AbilityName
@onready var _rank: Label = %AbilityRank
@onready var _description: Label = %AbilityDescription
@onready var _detail: Label = %AbilityDetail


var _normal_style: StyleBoxFlat
var _accent_style: StyleBoxFlat
var _authored_height: float


func _ready() -> void:
	_authored_height = custom_minimum_size.y
	_insets.minimum_size_changed.connect(_fit_height)
	_fit_height()
	_normal_style = get_theme_stylebox(&"normal") as StyleBoxFlat
	if _normal_style != null:
		_accent_style = _normal_style.duplicate() as StyleBoxFlat
		_accent_style.border_color = Color("#ad8051")


func _fit_height() -> void:
	# The Button must make room for wrapped child labels while the picker owns its width.
	custom_minimum_size.y = maxf(_authored_height, _insets.get_combined_minimum_size().y)


func configure(choice: Dictionary, treasure := false) -> void:
	_icon.texture = choice.get("icon") as Texture2D
	_title.text = tr(String(choice.get("name", "")))
	var rank := int(choice.get("rank", 1))
	var badge := String(choice.get("badge", ""))
	_rank.text = badge if not badge.is_empty() else (
		tr(English.NEW_ABILITY) if rank == 1 else tr(English.ABILITY_RANK_FORMAT) % [rank, choice.get("max_rank", 1)]
	)
	_rank.get_parent().visible = not treasure
	# Preserve the authored style when a recycled card returns to a normal upgrade.
	if _accent_style != null:
		add_theme_stylebox_override(&"normal", _accent_style if treasure or not badge.is_empty() else _normal_style)
	_description.text = tr(String(choice.get("description", "")))
	_detail.text = String(choice.get("detail", ""))
	_detail.visible = not _detail.text.is_empty()
	accessibility_name = _title.text
	accessibility_description = ("%s %s" % [_description.text, _detail.text]).strip_edges()
	if not treasure:
		accessibility_description = "%s. %s" % [_rank.text, accessibility_description]
