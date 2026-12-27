class_name NumberFormat
extends RefCounted

## Formats idle game numbers into compact, warm, readable strings.

const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx"]


static func compact(value: float, decimals: int = 1) -> String:
	var sign_prefix := "-" if value < 0.0 else ""
	var abs_val := absf(value)
	if abs_val < 1000.0:
		if abs_val < 10.0 and absf(abs_val - roundf(abs_val)) > 0.05:
			return sign_prefix + String.num(abs_val, 1)
		return sign_prefix + str(int(floorf(abs_val + 0.0001)))

	var tier := 0
	while abs_val >= 1000.0 and tier < SUFFIXES.size() - 1:
		abs_val /= 1000.0
		tier += 1

	var fmt := decimals
	if abs_val >= 100.0:
		fmt = 0
	elif abs_val >= 10.0:
		fmt = min(decimals, 1)

	return sign_prefix + String.num(abs_val, fmt) + SUFFIXES[tier]


static func rate(value: float) -> String:
	if value < 10.0:
		return String.num(value, 1) + "/s"
	return compact(value, 1) + "/s"


static func duration(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	var hours := total / 3600
	var minutes := (total % 3600) / 60
	var secs := total % 60
	if hours > 0:
		if minutes > 0:
			return "%dh %dm" % [hours, minutes]
		return "%dh" % hours
	if minutes > 0:
		return "%dm" % minutes
	return "%ds" % secs
