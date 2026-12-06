extends PanelContainer

signal retry_requested

const English = preload("res://data/localization/english.gd")

@onready var _earned: Label = %Earned
@onready var _treasure_bonus: Label = %TreasureBonus
@onready var _total: Label = %Total
@onready var _message: Label = %RewardMessage
@onready var _retry: Button = %RetrySave


func _ready() -> void:
	_retry.text = tr(English.RETRY_SAVE)
	_retry.pressed.connect(retry_requested.emit)


func show_receipt(receipt: Dictionary, victory: bool) -> void:
	var status: StringName = receipt.get("status", &"invalid")
	var saved := status == &"ok" or status == &"duplicate"
	_earned.visible = saved
	var treasure := int(receipt.get("chest_essence", 0))
	_treasure_bonus.visible = saved and treasure > 0
	_total.visible = saved
	_retry.visible = not saved
	var notices := PackedStringArray()
	if saved:
		if bool(receipt.get("hard_unlocked", false)):
			notices.append(tr(English.HARD_MODE_UNLOCKED))
		for stage_name: String in receipt.get("unlocked_stage_names", PackedStringArray()):
			notices.append(tr(English.NEW_STAGE_UNLOCKED) % tr(stage_name))
	else:
		notices.append(tr(English.REWARD_SAVE_FAILED))
	_message.visible = not notices.is_empty()
	_message.text = "\n".join(notices)
	if saved:
		_earned.text = tr(English.VALUE_FORMAT) % [tr(English.STAR_ESSENCE_EARNED), str(receipt.get("earned", 0))]
		_treasure_bonus.text = tr(English.VALUE_FORMAT) % [tr(English.TREASURE_ESSENCE_EARNED), str(treasure)]
		_total.text = tr(English.VALUE_FORMAT) % [tr(English.TOTAL_STAR_ESSENCE), str(receipt.get("total", 0))]
	show()
	if saved and victory and int(receipt.get("earned", 0)) > 0:
		modulate = Color(1.0, 0.91, 0.66)
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.38)
