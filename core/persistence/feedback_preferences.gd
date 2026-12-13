extends RefCounted
## Optional presentation preferences in the existing version 2 settings object.

enum Shake { OFF, LOW, MEDIUM, HIGH }

const DEFAULTS := {"vibration": true, "screen_shake": Shake.LOW, "damage_numbers": true, "hit_flash": true}


static func normalize(value: Variant) -> Dictionary:
	var settings: Dictionary = value if value is Dictionary else {}
	var normalized := DEFAULTS.duplicate()
	for key in ["vibration", "damage_numbers", "hit_flash"]:
		var option: Variant = settings.get(key)
		if option is bool:
			normalized[key] = option
	var shake: Variant = settings.get("screen_shake")
	if shake is int or shake is float:
		var level := float(shake)
		if is_finite(level) and floorf(level) == level and level >= Shake.OFF and level <= Shake.HIGH:
			normalized["screen_shake"] = int(level)
	return normalized
