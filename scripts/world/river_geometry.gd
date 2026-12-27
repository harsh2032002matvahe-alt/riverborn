class_name RiverGeometry
extends RefCounted

## Pure spline and curvature math for the interactive river path.
## Control points are stored in normalized valley space:
##   x in [0.14, 0.86] (horizontal valley bend)
##   y in [0.06, 0.95] (source at top to basin at bottom)

const MIN_CONTROL_X := 0.14
const MAX_CONTROL_X := 0.86
const CURVATURE_NORM_RAD := 0.55


static func default_control_points(seed_offset: float = 0.0) -> Array[Vector2]:
	var pts: Array[Vector2] = [
		Vector2(clampf(0.50 + seed_offset * 0.08, 0.30, 0.70), 0.05),
		Vector2(clampf(0.36 - seed_offset * 0.06, 0.20, 0.80), 0.20),
		Vector2(clampf(0.66 + seed_offset * 0.05, 0.20, 0.80), 0.36),
		Vector2(clampf(0.34 - seed_offset * 0.04, 0.20, 0.80), 0.53),
		Vector2(clampf(0.62 + seed_offset * 0.05, 0.20, 0.80), 0.70),
		Vector2(clampf(0.46 - seed_offset * 0.05, 0.22, 0.78), 0.85),
		Vector2(clampf(0.52 + seed_offset * 0.03, 0.30, 0.70), 0.96),
	]
	return pts


static func visible_fraction(lengthen_level: int, sea_level: int) -> float:
	var t := float(max(0, lengthen_level - 1)) / float(max(1, sea_level - 1))
	return clampf(0.34 + t * 0.66, 0.34, 1.0)


static func catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


static func sample_spline(control_points: Array[Vector2], samples_per_segment: int = 10) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := control_points.size()
	if n < 2:
		return out

	for i in range(n - 1):
		var p0 := control_points[max(0, i - 1)]
		var p1 := control_points[i]
		var p2 := control_points[i + 1]
		var p3 := control_points[min(n - 1, i + 2)]
		var steps := samples_per_segment
		for s in range(steps):
			var t := float(s) / float(steps)
			out.append(catmull_rom(p0, p1, p2, p3, t))
	out.append(control_points[n - 1])
	return out


static func truncate_polyline(points: PackedVector2Array, fraction: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.size() < 2:
		return out
	var frac := clampf(fraction, 0.05, 1.0)
	var total_len := polyline_length(points)
	var target_len := total_len * frac
	var acc := 0.0
	out.append(points[0])
	for i in range(1, points.size()):
		var prev := points[i - 1]
		var curr := points[i]
		var seg := prev.distance_to(curr)
		if acc + seg >= target_len:
			var remain := target_len - acc
			var ratio := 0.0 if seg <= 0.0001 else remain / seg
			out.append(prev.lerp(curr, ratio))
			break
		out.append(curr)
		acc += seg
	return out


static func polyline_length(points: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


static func point_and_tangent_at(points: PackedVector2Array, norm_t: float) -> Dictionary:
	if points.size() < 2:
		return {"pos": Vector2(0.5, 0.5), "tangent": Vector2.DOWN, "normal": Vector2.RIGHT}
	var total := polyline_length(points)
	var target := clampf(norm_t, 0.0, 1.0) * total
	var acc := 0.0
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var seg := a.distance_to(b)
		if acc + seg >= target or i == points.size() - 1:
			var ratio := 0.0 if seg <= 0.0001 else clampf((target - acc) / seg, 0.0, 1.0)
			var tangent := (b - a).normalized()
			if tangent.length_squared() < 0.0001:
				tangent = Vector2.DOWN
			var normal := Vector2(-tangent.y, tangent.x)
			return {"pos": a.lerp(b, ratio), "tangent": tangent, "normal": normal}
		acc += seg
	var last_t := (points[points.size() - 1] - points[points.size() - 2]).normalized()
	return {"pos": points[points.size() - 1], "tangent": last_t, "normal": Vector2(-last_t.y, last_t.x)}


static func local_curvature_at(points: PackedVector2Array, norm_t: float, window_t: float = 0.065) -> float:
	## Measures turning angle across a short river span, normalized to [0, 1].
	var t_a := clampf(norm_t - window_t, 0.02, 0.96)
	var t_m := clampf(norm_t, 0.03, 0.97)
	var t_b := clampf(norm_t + window_t, 0.04, 0.98)

	var d1 := point_and_tangent_at(points, t_a)["tangent"] as Vector2
	var dm := point_and_tangent_at(points, t_m)["tangent"] as Vector2
	var d2 := point_and_tangent_at(points, t_b)["tangent"] as Vector2

	var angle_1 := absf(d1.angle_to(dm))
	var angle_2 := absf(dm.angle_to(d2))
	var angle_span := absf(d1.angle_to(d2))
	var combined := maxf(angle_1 + angle_2, angle_span)
	return clampf(combined / CURVATURE_NORM_RAD, 0.0, 1.0)


static func to_screen(points: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in range(points.size()):
		out[i] = Vector2(rect.position.x + points[i].x * rect.size.x, rect.position.y + points[i].y * rect.size.y)
	return out


static func normalize_point(screen_pos: Vector2, rect: Rect2) -> Vector2:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return Vector2(0.5, 0.5)
	return Vector2(
		(screen_pos.x - rect.position.x) / rect.size.x,
		(screen_pos.y - rect.position.y) / rect.size.y
	)
