extends Control

## Soft hand-painted river canvas with single-finger bending, villages,
## fertile flood soil, old riverbeds, animated water streaks, and rain effects.

var _dragging_idx: int = -1
var _hover_idx: int = -1
var _anim_time: float = 0.0
var _palette: Dictionary = {}
var _speckles: Array = []
var _rain_drops: Array = []
var _ripples: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_palette = LandDefs.get_active_land()["palette"]
	_generate_grain()
	_generate_rain()


func _generate_grain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4207
	_speckles = []
	for _i in range(95):
		_speckles.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"r": rng.randf_range(1.5, 4.5),
			"a": rng.randf_range(0.03, 0.08),
			"dark": rng.randf() > 0.45,
		})


func _generate_rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1991
	_rain_drops = []
	for _i in range(42):
		_rain_drops.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"speed": rng.randf_range(0.55, 0.95),
			"len": rng.randf_range(14.0, 26.0),
		})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	var speed_scale := 0.55 if GameState.calm_mode else 1.0
	var flood_boost := 1.0 + clampf(GameState.flood_meter, 0.0, 1.0) * 0.45
	_anim_time += dt * speed_scale * flood_boost

	if GameState.flood_visual_timer > 0.0 and _ripples.size() < 8:
		if int(_anim_time * 12.0) % 2 == 0:
			_ripples.append({"t": 0.0, "seed": _anim_time})

	var next_ripples: Array = []
	for rp in _ripples:
		rp["t"] = float(rp["t"]) + dt * 0.65
		if float(rp["t"]) < 1.0:
			next_ripples.append(rp)
	_ripples = next_ripples

	if GameState.rain_visual_timer > 0.0:
		for drop in _rain_drops:
			drop["y"] = fmod(float(drop["y"]) + float(drop["speed"]) * dt, 1.0)
			drop["x"] = fmod(float(drop["x"]) - 0.12 * dt + 1.0, 1.0)

	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var rect := _get_valley_rect()
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_drag(touch.position, rect)
		else:
			_end_drag()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_update_drag(drag.position, rect)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_drag(mb.position, rect)
			else:
				_end_drag()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_idx != -1:
			_update_drag(mm.position, rect)
		else:
			_hover_idx = _find_nearest_control_point(mm.position, rect, 58.0)


func _begin_drag(pos: Vector2, rect: Rect2) -> void:
	_dragging_idx = _find_nearest_control_point(pos, rect, 92.0)
	if _dragging_idx != -1:
		var n := RiverGeometry.normalize_point(pos, rect)
		GameState.set_control_point_x(_dragging_idx, n.x)
		accept_event()


func _update_drag(pos: Vector2, rect: Rect2) -> void:
	if _dragging_idx == -1:
		return
	var n := RiverGeometry.normalize_point(pos, rect)
	GameState.set_control_point_x(_dragging_idx, n.x)
	accept_event()


func _end_drag() -> void:
	if _dragging_idx != -1:
		_dragging_idx = -1
		SaveManager.save_game()


func _find_nearest_control_point(pos: Vector2, rect: Rect2, max_dist: float) -> int:
	var best_idx := -1
	var best_dist := max_dist
	var pts := GameState.control_points
	for i in range(1, pts.size() - 1):
		var sp := Vector2(rect.position.x + pts[i].x * rect.size.x, rect.position.y + pts[i].y * rect.size.y)
		var d := sp.distance_to(pos)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


func _get_valley_rect() -> Rect2:
	return Rect2(Vector2(18.0, 12.0), Vector2(maxf(120.0, size.x - 36.0), maxf(180.0, size.y - 24.0)))


func _draw() -> void:
	var rect := _get_valley_rect()
	var w := size.x
	var h := size.y

	# 1. Soft parchment ground
	draw_rect(Rect2(Vector2.ZERO, size), _palette["ground"], true)

	# 2. Gentle hand-painted watercolor hills & contour washes
	_draw_terrain_layers(w, h)

	# 3. Mountain peaks at top source & estuary shimmer at bottom
	_draw_source_mountains(rect)
	_draw_sea_horizon(rect)

	# 4. Preserved old riverbeds from previous Rain Cycles
	_draw_old_riverbeds(rect)

	# 5. Active river spline (truncated by lengthen level)
	var full_spline := RiverGeometry.sample_spline(GameState.control_points, 12)
	var vis_frac := RiverGeometry.visible_fraction(GameState.lengthen_level, Economy.SEA_LENGTH_LEVEL)
	var active_norm := RiverGeometry.truncate_polyline(full_spline, vis_frac)
	var active_px := RiverGeometry.to_screen(active_norm, rect)
	var full_px := RiverGeometry.to_screen(full_spline, rect)

	var width_px := Economy.river_width_px(GameState.widen_level)
	var depth_ratio := clampf(float(GameState.deepen_level - 1) / 10.0, 0.0, 1.0)

	# Subtle dashed guide of the uncarved valley ahead
	_draw_future_channel_hint(full_px, active_px)

	# Flood spillover ripple wash
	if GameState.flood_visual_timer > 0.0:
		_draw_flood_wash(active_px, width_px)

	# Fertile soil washes behind banks (under river edges and villages)
	_draw_fertile_patches(full_norm_or_active(full_spline), rect, width_px)

	# Layered hand-painted riverbank + water
	_draw_river_channel(active_px, width_px, depth_ratio)

	# Animated water ribbons
	_draw_water_streaks(active_px, active_norm, width_px)

	# Source spring pool & riverhead foam
	if active_px.size() > 0:
		var head := active_px[0]
		draw_circle(head, width_px * 0.62, _palette["water_shallow"])
		draw_circle(head, width_px * 0.36, _palette["water_deep"])
		draw_circle(head + Vector2(-4, -3), width_px * 0.16, _palette["water_foam"])

	# Bank villages (mills, farms, hamlets)
	_draw_villages(full_spline, rect, width_px)

	# Subtle bend handles (one-finger drag affordance)
	_draw_control_handles(rect, vis_frac)

	# Soft rain streaks (prestige or rewarded rain blessing)
	if GameState.rain_visual_timer > 0.0:
		_draw_rain(w, h)

	# Paper-grain watercolor stipple overlay
	_draw_grain(w, h)


func full_norm_or_active(full_spline: PackedVector2Array) -> PackedVector2Array:
	return full_spline


func _draw_terrain_layers(w: float, h: float) -> void:
	# Top soft sage hillside washes
	draw_circle(Vector2(w * 0.14, h * 0.16), w * 0.42, Color(0.761, 0.816, 0.722, 0.45))
	draw_circle(Vector2(w * 0.88, h * 0.22), w * 0.44, Color(0.733, 0.796, 0.690, 0.40))
	draw_circle(Vector2(w * 0.10, h * 0.66), w * 0.36, Color(0.788, 0.824, 0.714, 0.35))
	draw_circle(Vector2(w * 0.90, h * 0.72), w * 0.38, Color(0.745, 0.800, 0.678, 0.38))

	# Gentle painted contour arcs
	var contour_col := Color(0.588, 0.635, 0.529, 0.16)
	draw_arc(Vector2(w * 0.05, h * 0.30), w * 0.34, -0.5, 1.3, 28, contour_col, 2.0, true)
	draw_arc(Vector2(w * 0.96, h * 0.48), w * 0.32, 1.7, 3.8, 28, contour_col, 2.0, true)
	draw_arc(Vector2(w * 0.12, h * 0.84), w * 0.28, -1.0, 0.9, 24, contour_col, 2.0, true)

	# Scattered watercolor pines / bushes on distant slopes
	var trees := [
		Vector2(0.11, 0.19), Vector2(0.16, 0.22), Vector2(0.84, 0.25),
		Vector2(0.89, 0.29), Vector2(0.10, 0.49), Vector2(0.87, 0.56),
		Vector2(0.14, 0.76), Vector2(0.86, 0.81), Vector2(0.22, 0.12),
		Vector2(0.78, 0.14),
	]
	for t in trees:
		var p := Vector2(t.x * w, t.y * h)
		draw_circle(p + Vector2(2, 4), 10.0, Color(0.32, 0.39, 0.28, 0.14))
		draw_circle(p, 9.5, Color(0.494, 0.608, 0.455, 0.62))
		draw_circle(p + Vector2(-2.5, -2.5), 4.8, Color(0.627, 0.725, 0.565, 0.55))


func _draw_source_mountains(rect: Rect2) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var top := rect.position.y + 8.0
	var far_left := PackedVector2Array([
		Vector2(rect.position.x - 10, top + 84),
		Vector2(cx - 115, top + 10),
		Vector2(cx - 18, top + 76),
	])
	var far_right := PackedVector2Array([
		Vector2(cx + 12, top + 78),
		Vector2(cx + 118, top + 14),
		Vector2(rect.end.x + 10, top + 88),
	])
	draw_colored_polygon(far_left, Color(0.635, 0.690, 0.635, 0.55))
	draw_colored_polygon(far_right, Color(0.588, 0.651, 0.596, 0.55))

	# Snow caps
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 142, top + 30),
		Vector2(cx - 115, top + 10),
		Vector2(cx - 88, top + 30),
	]), Color(0.96, 0.96, 0.93, 0.78))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx + 90, top + 34),
		Vector2(cx + 118, top + 14),
		Vector2(cx + 144, top + 34),
	]), Color(0.96, 0.96, 0.93, 0.78))


func _draw_sea_horizon(rect: Rect2) -> void:
	var sea_y := rect.position.y + rect.size.y * 0.965
	var ready := GameState.can_prestige()
	var alpha := 0.52 if ready else 0.24
	var sea_col := Color(0.329, 0.624, 0.686, alpha)
	draw_rect(Rect2(0.0, sea_y, size.x, size.y - sea_y + 10.0), sea_col, true)
	# Gentle wave crest
	var wave_pts := PackedVector2Array()
	for i in range(18):
		var t := float(i) / 17.0
		var wx := t * size.x
		var wy := sea_y + sin(t * TAU * 3.0 + _anim_time * 1.4) * 3.5
		wave_pts.append(Vector2(wx, wy))
	draw_polyline(wave_pts, Color(0.94, 0.98, 0.96, 0.55 if ready else 0.30), 2.5, true)


func _draw_old_riverbeds(rect: Rect2) -> void:
	var beds := GameState.old_riverbeds
	if beds.is_empty():
		return
	var start_idx := maxi(0, beds.size() - Economy.MAX_OLD_RIVERBEDS_DRAWN)
	for b_idx in range(start_idx, beds.size()):
		if not (beds[b_idx] is Array):
			continue
		var raw: Array = beds[b_idx] as Array
		var cpts: Array[Vector2] = []
		for item in raw:
			if item is Dictionary:
				cpts.append(Vector2(float(item.get("x", 0.5)), float(item.get("y", 0.5))))
		if cpts.size() < 2:
			continue
		var sampled := RiverGeometry.to_screen(RiverGeometry.sample_spline(cpts, 8), rect)
		draw_polyline(sampled, Color(0.60, 0.66, 0.58, 0.25), 24.0, true)
		draw_polyline(sampled, Color(0.49, 0.69, 0.68, 0.28), 11.0, true)


func _draw_future_channel_hint(full_px: PackedVector2Array, active_px: PackedVector2Array) -> void:
	if active_px.size() >= full_px.size():
		return
	var start := maxi(0, active_px.size() - 1)
	var step := 2
	for i in range(start, full_px.size() - 1, step):
		var a := full_px[i]
		var b := full_px[mini(i + 1, full_px.size() - 1)]
		draw_line(a, b, Color(0.48, 0.56, 0.50, 0.24), 4.0, true)


func _draw_flood_wash(active_px: PackedVector2Array, width_px: float) -> void:
	var intensity := clampf(GameState.flood_visual_timer / 3.2, 0.0, 1.0)
	var surge_w := width_px + 34.0 + (1.0 - intensity) * 44.0
	draw_polyline(active_px, Color(0.40, 0.72, 0.74, 0.26 * intensity), surge_w, true)
	for rp in _ripples:
		var t := float(rp["t"])
		var rw := width_px + 20.0 + t * 72.0
		draw_polyline(active_px, Color(0.84, 0.94, 0.93, (1.0 - t) * 0.28), rw, true)


func _draw_fertile_patches(full_spline: PackedVector2Array, rect: Rect2, width_px: float) -> void:
	for v in GameState.villages:
		if not bool(v["unlocked"]):
			continue
		var stacks := int(v["fertile_stacks"])
		if stacks <= 0:
			continue
		var info := RiverGeometry.point_and_tangent_at(full_spline, float(v["spine_t"]))
		var bank_dir := (info["normal"] as Vector2) * float(v["side"])
		var pos_norm := (info["pos"] as Vector2)
		var base := Vector2(rect.position.x + pos_norm.x * rect.size.x, rect.position.y + pos_norm.y * rect.size.y)
		var center := base + bank_dir * (width_px * 0.55 + 28.0)
		var radius := 24.0 + float(stacks) * 6.0
		draw_circle(center, radius, Color(0.427, 0.635, 0.349, 0.20 + 0.05 * float(stacks)))
		draw_circle(center + Vector2(-8, 6), radius * 0.62, Color(0.545, 0.725, 0.380, 0.18))


func _draw_river_channel(active_px: PackedVector2Array, width_px: float, depth_ratio: float) -> void:
	if active_px.size() < 2:
		return
	var outer_bank: Color = _palette["bank_outer"]
	var wet_bank: Color = _palette["bank_wet"]
	var shallow: Color = _palette["water_shallow"]
	var deep_base: Color = _palette["water_deep"]
	var deep_col := deep_base.lerp(Color(0.145, 0.349, 0.467, 1.0), depth_ratio * 0.65)

	draw_polyline(active_px, outer_bank, width_px + 20.0, true)
	draw_polyline(active_px, wet_bank, width_px + 10.0, true)
	draw_polyline(active_px, shallow, width_px + 2.0, true)
	draw_polyline(active_px, deep_col, maxf(10.0, width_px * 0.66), true)

	# Soft river mouth delta ripple
	var mouth := active_px[active_px.size() - 1]
	draw_circle(mouth, width_px * 0.54, shallow)
	draw_circle(mouth, width_px * 0.34, deep_col)


func _draw_water_streaks(active_px: PackedVector2Array, active_norm: PackedVector2Array, width_px: float) -> void:
	if active_px.size() < 3:
		return
	var streak_count := 14
	for i in range(streak_count):
		var lane := float((i % 3) - 1) * (width_px * 0.19)
		var phase := fmod(_anim_time * 0.16 + float(i) / float(streak_count), 1.0)
		var info_a := RiverGeometry.point_and_tangent_at(active_px, clampf(phase, 0.01, 0.96))
		var curvature := RiverGeometry.local_curvature_at(active_norm, phase)
		var streak_len := lerpf(0.055, 0.025, curvature)
		var info_b := RiverGeometry.point_and_tangent_at(active_px, clampf(phase + streak_len, 0.02, 0.99))

		var pa := (info_a["pos"] as Vector2) + (info_a["normal"] as Vector2) * lane
		var pb := (info_b["pos"] as Vector2) + (info_b["normal"] as Vector2) * lane
		var alpha := lerpf(0.72, 0.36, curvature)
		var foam_col := Color(0.933, 0.969, 0.957, alpha)
		draw_line(pa, pb, foam_col, lerpf(2.8, 1.8, curvature), true)


func _draw_villages(full_spline: PackedVector2Array, rect: Rect2, width_px: float) -> void:
	var font := ThemeDB.fallback_font
	for v in GameState.villages:
		if not bool(v["unlocked"]):
			continue
		var info := RiverGeometry.point_and_tangent_at(full_spline, float(v["spine_t"]))
		var pos_norm := info["pos"] as Vector2
		var bank_dir := (info["normal"] as Vector2) * float(v["side"])
		var river_edge := Vector2(rect.position.x + pos_norm.x * rect.size.x, rect.position.y + pos_norm.y * rect.size.y)
		var center := river_edge + bank_dir * (width_px * 0.56 + 34.0)
		# Keep villages neatly inside viewport bounds.
		center.x = clampf(center.x, 62.0, size.x - 62.0)

		var kind := str(v["kind"])
		var health := float(v["health"])
		var fertile := int(v["fertile_stacks"])
		var damaged := health < 0.97

		# Soft contact shadow
		draw_circle(center + Vector2(2, 6), 19.0, Color(0.28, 0.24, 0.18, 0.18))

		if kind == "mill":
			_draw_mill(center, damaged, bank_dir)
		elif kind == "farm":
			_draw_farm(center, damaged)
		else:
			_draw_hamlet(center, damaged)

		# Fertility golden leaf dots
		for f_i in range(fertile):
			var dot_p := center + Vector2(-14.0 + float(f_i) * 7.0, -24.0)
			draw_circle(dot_p, 3.0, Color(0.553, 0.729, 0.341, 0.95))

		# Recovery arc if flood-damaged
		if damaged:
			draw_arc(center, 25.0, -PI * 0.5, -PI * 0.5 + TAU * health, 20, Color(0.84, 0.55, 0.31, 0.85), 3.0, true)

		# Compact pill label
		var tag := "Mill" if kind == "mill" else ("Farm" if kind == "farm" else "Hamlet")
		var label_pos := center + Vector2(-28.0, 29.0)
		draw_rect(Rect2(label_pos + Vector2(-2.0, -11.0), Vector2(60.0, 16.0)), Color(0.95, 0.92, 0.86, 0.80), true)
		var tag_col := Color(0.18, 0.38, 0.46) if kind == "mill" else (Color(0.58, 0.40, 0.16) if kind == "farm" else Color(0.35, 0.34, 0.28))
		draw_string(font, label_pos + Vector2(6.0, 2.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 11, tag_col)


func _draw_mill(center: Vector2, damaged: bool, bank_dir: Vector2) -> void:
	var wall := Color(0.82, 0.74, 0.62) if damaged else Color(0.93, 0.88, 0.78)
	var roof := Color(0.45, 0.54, 0.62) if damaged else Color(0.30, 0.51, 0.60)
	draw_rect(Rect2(center + Vector2(-12, -8), Vector2(24, 18)), wall, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-16, -8),
		center + Vector2(0, -21),
		center + Vector2(16, -8),
	]), roof)
	# Spinning waterwheel facing the river
	var wheel_c := center - bank_dir.normalized() * 14.0 + Vector2(0, 2)
	var spin := _anim_time * (2.6 if not damaged else 1.2)
	draw_circle(wheel_c, 8.5, Color(0.43, 0.32, 0.22))
	for s in range(4):
		var a := spin + float(s) * (PI * 0.5)
		var v := Vector2(cos(a), sin(a)) * 10.0
		draw_line(wheel_c - v, wheel_c + v, Color(0.67, 0.52, 0.36), 2.2, true)


func _draw_farm(center: Vector2, damaged: bool) -> void:
	var wheat_a := Color(0.75, 0.66, 0.42) if damaged else Color(0.88, 0.74, 0.36)
	var wheat_b := Color(0.64, 0.59, 0.38) if damaged else Color(0.79, 0.65, 0.29)
	# Curved terraced wheat fields
	draw_circle(center + Vector2(-4, 6), 14.0, wheat_a)
	draw_line(center + Vector2(-15, 2), center + Vector2(7, 2), wheat_b, 2.2, true)
	draw_line(center + Vector2(-13, 8), center + Vector2(8, 8), wheat_b, 2.2, true)
	# Terracotta barn
	draw_rect(Rect2(center + Vector2(-9, -11), Vector2(18, 13)), Color(0.94, 0.90, 0.82), true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-12, -10),
		center + Vector2(0, -20),
		center + Vector2(12, -10),
	]), Color(0.77, 0.43, 0.31))


func _draw_hamlet(center: Vector2, damaged: bool) -> void:
	var wall := Color(0.84, 0.78, 0.69) if damaged else Color(0.95, 0.91, 0.84)
	var roof := Color(0.66, 0.47, 0.38) if damaged else Color(0.76, 0.47, 0.36)
	draw_rect(Rect2(center + Vector2(-13, -6), Vector2(14, 13)), wall, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-15, -6),
		center + Vector2(-6, -15),
		center + Vector2(3, -6),
	]), roof)
	draw_rect(Rect2(center + Vector2(1, -2), Vector2(13, 12)), wall, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-1, -2),
		center + Vector2(7.5, -11),
		center + Vector2(16, -2),
	]), Color(0.56, 0.63, 0.47))


func _draw_control_handles(rect: Rect2, vis_frac: float) -> void:
	var pts := GameState.control_points
	for i in range(1, pts.size() - 1):
		if pts[i].y > vis_frac + 0.08:
			continue
		var p := Vector2(rect.position.x + pts[i].x * rect.size.x, rect.position.y + pts[i].y * rect.size.y)
		var active := (i == _dragging_idx or i == _hover_idx)
		var r := 17.0 if active else 12.0
		var ring_col := Color(0.98, 0.97, 0.92, 0.95 if active else 0.62)
		var fill_col := Color(0.24, 0.56, 0.62, 0.82 if active else 0.38)
		draw_circle(p, r, fill_col)
		draw_arc(p, r, 0.0, TAU, 24, ring_col, 2.4, true)
		# Tiny horizontal bend arrows inside handle
		draw_line(p + Vector2(-6, 0), p + Vector2(6, 0), ring_col, 1.8, true)


func _draw_rain(w: float, h: float) -> void:
	var alpha := clampf(GameState.rain_visual_timer / 2.0, 0.15, 0.62)
	var col := Color(0.84, 0.94, 0.96, alpha)
	for drop in _rain_drops:
		var p := Vector2(float(drop["x"]) * w, float(drop["y"]) * h)
		var ln := float(drop["len"])
		draw_line(p, p + Vector2(-ln * 0.25, ln), col, 1.8, true)


func _draw_grain(w: float, h: float) -> void:
	for s in _speckles:
		var col := Color(0.32, 0.28, 0.20, float(s["a"])) if bool(s["dark"]) else Color(1.0, 0.98, 0.92, float(s["a"]))
		draw_circle(Vector2(float(s["x"]) * w, float(s["y"]) * h), float(s["r"]), col)
