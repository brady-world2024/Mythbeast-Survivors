extends Button

@onready var _content: MarginContainer = $SafePadding

var _minimum_height: float


func _ready() -> void:
	_minimum_height = custom_minimum_size.y
	_content.minimum_size_changed.connect(_fit_content)


func _fit_content() -> void:
	custom_minimum_size.y = maxf(_minimum_height, _content.get_combined_minimum_size().y)


func configure(title: String, status: String, reason: String, illustration: Texture2D, playable: bool) -> void:
	%StageTitle.text = title
	%StageStatus.text = status
	%StageReason.text = reason
	%StageReason.visible = not reason.is_empty()
	%Illustration.texture = illustration
	%Illustration.modulate = Color.WHITE if playable else Color(0.83, 0.83, 0.91)
	disabled = not playable
	accessibility_name = title
	accessibility_description = "%s %s" % [status, reason]
