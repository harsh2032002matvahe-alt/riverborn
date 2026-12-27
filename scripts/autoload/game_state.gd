extends Node

## Central simulation state for Riverborn (Autoload: GameState).

signal state_changed
signal flood_occurred(summary: Dictionary)
signal village_unlocked(village_name: String)
signal prestige_triggered(cycle_number: int)
signal offline_report_ready(report: Dictionary)
signal toast_requested(message: String)

const SAVE_VERSION := 1
const AUTO_SAVE_INTERVAL := 10.0

var flow: float = 0.0
var silt: float = 0.0

var widen_level: int = 1
var deepen_level: int = 1
var lengthen_level: int = 1

var prestige_count: int = 0
var flood_meter: float = 0.0
var total_floods: int = 0
var calm_mode: bool = false

var ad_boost_remaining: float = 0.0
var last_save_unix: float = 0.0

var control_points: Array[Vector2] = []
var old_riverbeds: Array = []  # Array of Array of {x, y} normalized points
var villages: Array = []       # Array of Dictionary village states

var current_rates: Dictionary = {}
var flood_visual_timer: float = 0.0
var rain_visual_timer: float = 0.0

var _autosave_accum: float = 0.0
var _ui_emit_accum: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	_init_default_state()
	# SaveManager loads after autoloads are ready (deferred so all singletons exist).
	call_deferred("_boot_load")


func _boot_load() -> void:
	if SaveManager.has_save():
		var loaded := SaveManager.load_game()
		if not loaded.is_empty():
			apply_save_dict(loaded)
			_process_offline_elapsed(Time.get_unix_time_from_system())
	else:
		last_save_unix = Time.get_unix_time_from_system()
	_initialized = true
	recompute_geometry_and_rates()
	state_changed.emit()


func _init_default_state() -> void:
	flow = 10.0
	silt = 0.0
	widen_level = 1
	deepen_level = 1
	lengthen_level = 1
	prestige_count = 0
	flood_meter = 0.0
	total_floods = 0
	calm_mode = false
	ad_boost_remaining = 0.0
	last_save_unix = Time.get_unix_time_from_system()
	control_points = RiverGeometry.default_control_points(0.0)
	old_riverbeds = []
	_init_villages()
	recompute_geometry_and_rates()


func _init_villages() -> void:
	var land := LandDefs.get_active_land()
	var names: Array = land.get("village_names", [])
	villages = []
	# Evenly spaced along the river spine with alternating bank sides.
	var slots: Array[float] = [0.22, 0.34, 0.46, 0.57, 0.68, 0.79, 0.89]
	for i in range(slots.size()):
		var v_name := str(names[i]) if i < names.size() else "Settlement %d" % (i + 1)
		var side := -1.0 if (i % 2 == 0) else 1.0
		villages.append({
			"id": i,
			"name": v_name,
			"spine_t": slots[i],
			"side": side,
			"unlocked": i == 0,
			"kind": "hamlet",
			"label": "Calm Hamlet",
			"curvature": 0.32,
			"flow_factor": 1.10,
			"silt_factor": 1.15,
			"speed_factor": 1.0,
			"health": 1.0,
			"fertile_stacks": 0,
		})


func _process(delta: float) -> void:
	if not _initialized:
		return

	var dt := minf(delta, 0.5)

	if ad_boost_remaining > 0.0:
		ad_boost_remaining = maxf(0.0, ad_boost_remaining - dt)

	if flood_visual_timer > 0.0:
		flood_visual_timer = maxf(0.0, flood_visual_timer - dt)

	if rain_visual_timer > 0.0:
		rain_visual_timer = maxf(0.0, rain_visual_timer - dt)

	# Village recovery after flood damage
	var healed_any := false
	for v in villages:
		if bool(v["unlocked"]) and float(v["health"]) < 1.0:
			v["health"] = minf(1.0, float(v["health"]) + 0.018 * dt)
			healed_any = true
	if healed_any:
		recompute_rates_only()

	var f_rate := float(current_rates.get("flow_per_sec", 0.0))
	var s_rate := float(current_rates.get("silt_per_sec", 0.0))
	flow += f_rate * dt
	silt += s_rate * dt

	# Flood pressure & event trigger
	var ratio := float(current_rates.get("flood_ratio", 0.0))
	flood_meter = clampf(flood_meter + Economy.flood_meter_delta(ratio, dt), 0.0, 1.0)
	if flood_meter >= 1.0:
		_trigger_flood()

	_ui_emit_accum += dt
	if _ui_emit_accum >= 0.15:
		_ui_emit_accum = 0.0
		state_changed.emit()

	_autosave_accum += dt
	if _autosave_accum >= AUTO_SAVE_INTERVAL:
		_autosave_accum = 0.0
		SaveManager.save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _initialized:
			SaveManager.save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if _initialized and last_save_unix > 0.0:
			_process_offline_elapsed(Time.get_unix_time_from_system())
			recompute_geometry_and_rates()
			state_changed.emit()


func is_ad_boost_active() -> bool:
	return ad_boost_remaining > 0.0


func can_prestige() -> bool:
	return lengthen_level >= Economy.SEA_LENGTH_LEVEL


func damaged_village_count() -> int:
	var count := 0
	for v in villages:
		if bool(v["unlocked"]) and float(v["health"]) < 0.99:
			count += 1
	return count


func buy_widen() -> bool:
	var cost := Economy.widen_cost(widen_level)
	if flow < cost:
		return false
	flow -= cost
	widen_level += 1
	AudioManager.play_droplet(1.0)
	recompute_geometry_and_rates()
	SaveManager.save_game()
	state_changed.emit()
	return true


func buy_deepen() -> bool:
	var cost := Economy.deepen_cost(deepen_level)
	if flow < cost:
		return false
	flow -= cost
	deepen_level += 1
	AudioManager.play_droplet(0.86)
	recompute_geometry_and_rates()
	SaveManager.save_game()
	state_changed.emit()
	return true


func buy_lengthen() -> bool:
	var cost := Economy.lengthen_cost(lengthen_level)
	if flow < cost:
		return false
	flow -= cost
	var prev_unlocked := Economy.active_village_count(lengthen_level)
	lengthen_level += 1
	var new_unlocked := Economy.active_village_count(lengthen_level)
	_sync_village_unlocks()
	AudioManager.play_droplet(1.16)

	if new_unlocked > prev_unlocked and new_unlocked - 1 < villages.size():
		var v_name := str(villages[new_unlocked - 1]["name"])
		village_unlocked.emit(v_name)
		toast_requested.emit("New village on the banks: %s!" % v_name)
	elif lengthen_level == Economy.SEA_LENGTH_LEVEL:
		toast_requested.emit("You reached the sea! Become Rain to begin anew.")

	recompute_geometry_and_rates()
	SaveManager.save_game()
	state_changed.emit()
	return true


func spend_silt_mend_or_enrich() -> bool:
	var damaged := damaged_village_count()
	var total_fert := int(current_rates.get("total_fertile", 0))
	var cost := Economy.mend_silt_cost(damaged, total_fert)
	if silt < cost:
		return false

	silt -= cost
	if damaged > 0:
		for v in villages:
			if bool(v["unlocked"]):
				v["health"] = 1.0
		toast_requested.emit("Villages mended with fresh river silt.")
	else:
		# Enrich the lowest-fertility unlocked village.
		var target_idx := -1
		var lowest_f := 999
		for i in range(villages.size()):
			var v: Dictionary = villages[i]
			if bool(v["unlocked"]) and int(v["fertile_stacks"]) < Economy.MAX_FERTILE_STACKS:
				var fs := int(v["fertile_stacks"])
				if fs < lowest_f:
					lowest_f = fs
					target_idx = i
		if target_idx == -1:
			silt += cost
			toast_requested.emit("All banks are already richly terraced!")
			return false
		villages[target_idx]["fertile_stacks"] = int(villages[target_idx]["fertile_stacks"]) + 1
		toast_requested.emit("%s terraced! Rich soil boosts yield." % str(villages[target_idx]["name"]))

	AudioManager.play_droplet(1.30)
	recompute_rates_only()
	SaveManager.save_game()
	state_changed.emit()
	return true


func toggle_calm_mode() -> void:
	calm_mode = not calm_mode
	AudioManager.play_droplet(0.75 if calm_mode else 1.05)
	recompute_rates_only()
	SaveManager.save_game()
	state_changed.emit()


func grant_ad_boost() -> void:
	ad_boost_remaining = maxf(ad_boost_remaining, 0.0) + Economy.AD_BOOST_DURATION_SECONDS
	rain_visual_timer = 4.0
	AudioManager.play_chime()
	toast_requested.emit("Rain Blessing active: 2x Flow for +%s!" % NumberFormat.duration(Economy.AD_BOOST_DURATION_SECONDS))
	recompute_rates_only()
	SaveManager.save_game()
	state_changed.emit()


func set_control_point_x(index: int, normalized_x: float) -> void:
	if index <= 0 or index >= control_points.size() - 1:
		return
	var clamped_x := clampf(normalized_x, RiverGeometry.MIN_CONTROL_X, RiverGeometry.MAX_CONTROL_X)
	control_points[index] = Vector2(clamped_x, control_points[index].y)
	recompute_geometry_and_rates()
	state_changed.emit()


func trigger_prestige() -> bool:
	if not can_prestige():
		return false

	# Preserve current river spine as an old riverbed on the map.
	var bed_copy: Array = []
	for pt in control_points:
		bed_copy.append({"x": pt.x, "y": pt.y})
	old_riverbeds.append(bed_copy)

	prestige_count += 1
	widen_level = 1
	deepen_level = 1
	lengthen_level = 1
	flood_meter = 0.0
	calm_mode = false
	flow = Economy.prestige_starting_flow(prestige_count)
	silt = Economy.prestige_starting_silt(prestige_count)

	var seed_offset := sin(float(prestige_count) * 1.7)
	control_points = RiverGeometry.default_control_points(seed_offset)
	_init_villages()
	rain_visual_timer = 5.5

	AudioManager.play_chime()
	recompute_geometry_and_rates()
	SaveManager.save_game()
	prestige_triggered.emit(prestige_count)
	toast_requested.emit("Cycle %d begins! Old riverbed grants +15%% forever." % (prestige_count + 1))
	state_changed.emit()
	return true


func simulate_offline_seconds(seconds: float) -> void:
	var fake_last := Time.get_unix_time_from_system() - seconds
	last_save_unix = fake_last
	_process_offline_elapsed(Time.get_unix_time_from_system())
	recompute_geometry_and_rates()
	SaveManager.save_game()
	state_changed.emit()


func reset_save_data() -> void:
	SaveManager.delete_save()
	_init_default_state()
	SaveManager.save_game()
	toast_requested.emit("Valley restored to a quiet spring.")
	state_changed.emit()


func _sync_village_unlocks() -> void:
	var count := Economy.active_village_count(lengthen_level)
	for i in range(villages.size()):
		villages[i]["unlocked"] = i < count


func recompute_geometry_and_rates() -> void:
	_sync_village_unlocks()
	var spline := RiverGeometry.sample_spline(control_points, 12)
	for v in villages:
		var t := float(v["spine_t"])
		var k := RiverGeometry.local_curvature_at(spline, t)
		var shape := Economy.classify_shape(k)
		v["curvature"] = k
		v["kind"] = shape["kind"]
		v["label"] = shape["label"]
		v["flow_factor"] = shape["flow_factor"]
		v["silt_factor"] = shape["silt_factor"]
		v["speed_factor"] = shape["speed_factor"]
	recompute_rates_only()


func recompute_rates_only() -> void:
	current_rates = Economy.compute_rates(
		widen_level,
		deepen_level,
		lengthen_level,
		villages,
		prestige_count,
		old_riverbeds.size(),
		calm_mode,
		is_ad_boost_active()
	)


func _trigger_flood() -> void:
	flood_meter = 0.15
	total_floods += 1
	flood_visual_timer = 3.2

	var unlocked_indices: Array[int] = []
	for i in range(villages.size()):
		if bool(villages[i]["unlocked"]):
			villages[i]["health"] = maxf(0.35, float(villages[i]["health"]) - 0.45)
			unlocked_indices.append(i)

	var fertile_added := 0
	if unlocked_indices.size() > 0:
		unlocked_indices.shuffle()
		var patches_to_add := mini(2, unlocked_indices.size())
		for k in range(patches_to_add):
			var idx := unlocked_indices[k]
			var fs := int(villages[idx]["fertile_stacks"])
			if fs < Economy.MAX_FERTILE_STACKS:
				villages[idx]["fertile_stacks"] = fs + 1
				fertile_added += 1

	var bonus_silt := maxf(4.0, float(current_rates.get("silt_per_sec", 0.5)) * 18.0)
	silt += bonus_silt
	recompute_rates_only()

	var summary := {
		"fertile_added": fertile_added,
		"bonus_silt": bonus_silt,
	}
	AudioManager.play_flood_wash()
	flood_occurred.emit(summary)
	if fertile_added > 0:
		toast_requested.emit("Flood crest! +%s Silt & +%d fertile bank patch%s." % [
			NumberFormat.compact(bonus_silt),
			fertile_added,
			"" if fertile_added == 1 else "es",
		])
	else:
		toast_requested.emit("Flood crest! +%s Silt washed ashore." % NumberFormat.compact(bonus_silt))
	SaveManager.save_game()
	state_changed.emit()


func _process_offline_elapsed(now_unix: float) -> void:
	if last_save_unix <= 0.0:
		last_save_unix = now_unix
		return
	var raw_elapsed := maxf(0.0, now_unix - last_save_unix)
	last_save_unix = now_unix

	if raw_elapsed < Economy.MIN_OFFLINE_STORY_SECONDS:
		return

	var capped := raw_elapsed > Economy.MAX_OFFLINE_SECONDS
	var elapsed := minf(raw_elapsed, Economy.MAX_OFFLINE_SECONDS)

	recompute_geometry_and_rates()
	var base_flow_rate := float(current_rates.get("flow_per_sec_base_no_ad", 1.0))
	var silt_rate := float(current_rates.get("silt_per_sec", 0.2))
	var ratio := float(current_rates.get("flood_ratio", 0.0))

	# Split boost overlap fairly across offline seconds.
	var boosted_sec := minf(elapsed, maxf(0.0, ad_boost_remaining))
	var normal_sec := maxf(0.0, elapsed - boosted_sec)
	ad_boost_remaining = maxf(0.0, ad_boost_remaining - elapsed)

	var flow_gained := (base_flow_rate * normal_sec + base_flow_rate * Economy.AD_BOOST_MULTIPLIER * boosted_sec) * Economy.OFFLINE_EFFICIENCY
	var silt_gained := silt_rate * elapsed * Economy.OFFLINE_EFFICIENCY

	var floods := Economy.estimate_offline_floods(ratio, elapsed)
	var fertile_added := 0
	if floods > 0:
		total_floods += floods
		for f_i in range(floods):
			for v in villages:
				if bool(v["unlocked"]) and int(v["fertile_stacks"]) < Economy.MAX_FERTILE_STACKS:
					v["fertile_stacks"] = int(v["fertile_stacks"]) + 1
					fertile_added += 1
					break
		var flood_silt := maxf(5.0, silt_rate * 16.0) * float(floods)
		silt_gained += flood_silt

	flow += flow_gained
	silt += silt_gained
	recompute_rates_only()

	var report := {
		"elapsed_seconds": elapsed,
		"capped": capped,
		"flow_gained": flow_gained,
		"silt_gained": silt_gained,
		"floods": floods,
		"fertile_added": fertile_added,
		"mills": int(current_rates.get("mills", 0)),
		"farms": int(current_rates.get("farms", 0)),
	}
	offline_report_ready.emit(report)


func to_save_dict() -> Dictionary:
	var pts: Array = []
	for p in control_points:
		pts.append({"x": p.x, "y": p.y})

	var village_data: Array = []
	for v in villages:
		village_data.append({
			"id": int(v["id"]),
			"health": float(v["health"]),
			"fertile_stacks": int(v["fertile_stacks"]),
		})

	last_save_unix = Time.get_unix_time_from_system()
	return {
		"version": SAVE_VERSION,
		"last_save_unix": last_save_unix,
		"flow": flow,
		"silt": silt,
		"widen_level": widen_level,
		"deepen_level": deepen_level,
		"lengthen_level": lengthen_level,
		"prestige_count": prestige_count,
		"flood_meter": flood_meter,
		"total_floods": total_floods,
		"calm_mode": calm_mode,
		"ad_boost_remaining": ad_boost_remaining,
		"control_points": pts,
		"old_riverbeds": old_riverbeds,
		"villages": village_data,
	}


func apply_save_dict(data: Dictionary) -> void:
	flow = maxf(0.0, float(data.get("flow", 10.0)))
	silt = maxf(0.0, float(data.get("silt", 0.0)))
	widen_level = max(1, int(data.get("widen_level", 1)))
	deepen_level = max(1, int(data.get("deepen_level", 1)))
	lengthen_level = max(1, int(data.get("lengthen_level", 1)))
	prestige_count = max(0, int(data.get("prestige_count", 0)))
	flood_meter = clampf(float(data.get("flood_meter", 0.0)), 0.0, 0.99)
	total_floods = max(0, int(data.get("total_floods", 0)))
	calm_mode = bool(data.get("calm_mode", false))
	ad_boost_remaining = maxf(0.0, float(data.get("ad_boost_remaining", 0.0)))
	last_save_unix = float(data.get("last_save_unix", Time.get_unix_time_from_system()))

	var loaded_pts: Variant = data.get("control_points", [])
	if loaded_pts is Array and (loaded_pts as Array).size() >= 3:
		control_points = []
		for item in loaded_pts as Array:
			if item is Dictionary:
				control_points.append(Vector2(float(item.get("x", 0.5)), float(item.get("y", 0.5))))
	else:
		control_points = RiverGeometry.default_control_points(0.0)

	var loaded_beds: Variant = data.get("old_riverbeds", [])
	old_riverbeds = loaded_beds as Array if loaded_beds is Array else []

	_init_villages()
	var loaded_villages: Variant = data.get("villages", [])
	if loaded_villages is Array:
		for item in loaded_villages as Array:
			if item is Dictionary:
				var idx := int(item.get("id", -1))
				if idx >= 0 and idx < villages.size():
					villages[idx]["health"] = clampf(float(item.get("health", 1.0)), 0.35, 1.0)
					villages[idx]["fertile_stacks"] = clampi(int(item.get("fertile_stacks", 0)), 0, Economy.MAX_FERTILE_STACKS)
