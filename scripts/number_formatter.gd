class_name NumberFormatter
extends RefCounted


static func format(value: float) -> String:
	var magnitude: float = absf(value)
	if magnitude >= 1_000_000_000_000.0:
		return _short(value / 1_000_000_000_000.0) + "T"
	if magnitude >= 1_000_000_000.0:
		return _short(value / 1_000_000_000.0) + "B"
	if magnitude >= 1_000_000.0:
		return _short(value / 1_000_000.0) + "M"
	if magnitude >= 1_000.0:
		return _short(value / 1_000.0) + "K"
	return _short(value)


static func _short(value: float) -> String:
	return ("%.1f" % value).trim_suffix(".0")
