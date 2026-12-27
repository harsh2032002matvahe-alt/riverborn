extends Control

## Main portrait one-handed HUD & thumb-dock controller for Riverborn.

const RiverWorldScript = preload("res://scripts/world/river_world.gd")
const OfflineStoryModalScene = preload("res://scenes/ui/offline_story_modal.tscn")

var _river_world: Control
var _offline_modal: ColorRect
var _menu_overlay: ColorRect
var _toast_label: Label
var _toast_timer: float = 0.0
var _hint_chip: Label

# Top HUD labels
var _flow_value: Label
var _flow_rate: Label
var _silt_value: Label
var _silt_rate: Label
var _cycle_label: Label
var _flood_bar: ProgressBar
var _flood_label: Label
var _boost_badge: Label

# Row 1 action pills (bottom thumb zone)
var _calm_btn: Button
var _mend_btn: Button
var _ad_btn: Button
var _menu_btn: Button

# Prestige bar (appears when Lengthen >= SEA_LENGTH_LEVEL)
var _prestige_btn: Button

# Row 2 primary 3 upgrades
var _widen_btn: Button
var _widen_title: Label
var _widen_cost: Label
var _widen_meta: Label

var _deepen_btn: Button
var _deepen_title: Label
var _deepen_cost: Label
var _deepen_meta: Label

var _lengthen_btn: Button
var _lengthen_title: Label
var _lengthen_cost: Label
var _lengthen_meta: Label

# Menu drawer labels/buttons
var _mute_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_layout()
	_connect_signals()
	_refresh_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false


func _connect_signals() -> void:
	GameState.state_changed.connect(_refresh_ui)
	GameState.toast_requested.connect(_show_toast)
	GameState.offline_report_ready.connect(func(report: Dictionary):
		_offline_modal.call("show_report", report)
	)
	AdService.rewarded_ad_started.connect(func():
		_ad_btn.text = "Blessing..."
		_ad_btn.disabled = true
	)
	AdService.rewarded_ad_completed.connect(func(_id: String):
		_ad_btn.disabled = false
		_refresh_ui()
	)


func _build_layout() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 0)
	add_child(root_vbox)

	# 1. Top Compact HUD
	root_vbox.add_child(_build_top_hud())

	# 2. Interactive River Canvas (takes all remaining vertical space)
	var world_host := Control.new()
	world_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	world_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_host.clip_contents = true
	root_vbox.add_child(world_host)

	_river_world = RiverWorldScript.new()
	_river_world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_host.add_child(_river_world)

	# Subtle bend instruction chip over top edge of river
	_hint_chip = Label.new()
	_hint_chip.text = "Drag bends: straight → Mills · curves → Farms"
	_hint_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_chip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint_chip.offset_left = 40
	_hint_chip.offset_right = -40
	_hint_chip.offset_top = 12
	_hint_chip.offset_bottom = 46
	_hint_chip.add_theme_font_size_override("font_size", 17)
	_hint_chip.add_theme_color_override("font_color", Color(0.28, 0.27, 0.22, 0.92))
	var hint_bg := StyleBoxFlat.new()
	hint_bg.bg_color = Color(0.97, 0.95, 0.89, 0.78)
	hint_bg.set_corner_radius_all(16)
	hint_bg.content_margin_left = 12
	hint_bg.content_margin_right = 12
	hint_bg.content_margin_top = 5
	hint_bg.content_margin_bottom = 5
	_hint_chip.add_theme_stylebox_override("normal", hint_bg)
	_hint_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_host.add_child(_hint_chip)

	# Floating soft toast notification
	_toast_label = Label.new()
	_toast_label.visible = false
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_label.offset_left = 40
	_toast_label.offset_right = -40
	_toast_label.offset_top = -78
	_toast_label.offset_bottom = -16
	_toast_label.add_theme_font_size_override("font_size", 19)
	_toast_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.93))
	var toast_bg := StyleBoxFlat.new()
	toast_bg.bg_color = Color(0.22, 0.34, 0.36, 0.92)
	toast_bg.set_corner_radius_all(18)
	toast_bg.content_margin_left = 16
	toast_bg.content_margin_right = 16
	toast_bg.content_margin_top = 10
	toast_bg.content_margin_bottom = 10
	_toast_label.add_theme_stylebox_override("normal", toast_bg)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_host.add_child(_toast_label)

	# 3. Bottom One-Hand Thumb Dock
	root_vbox.add_child(_build_bottom_dock())

	# 4. Offline Story Modal & Lightweight Menu Overlay
	_offline_modal = OfflineStoryModalScene.instantiate() as ColorRect
	add_child(_offline_modal)

	_menu_overlay = _build_menu_overlay()
	add_child(_menu_overlay)


func _build_top_hud() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.957, 0.933, 0.878, 0.98)
	sb.border_color = Color(0.812, 0.753, 0.659, 0.85)
	sb.border_width_bottom = 2
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	# Currency row
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)

	# Flow box
	var flow_box := _make_currency_card(Color(0.843, 0.914, 0.910), "flow", Color(0.20, 0.49, 0.56))
	_flow_value = flow_box["value"] as Label
	_flow_rate = flow_box["rate"] as Label
	row.add_child(flow_box["node"] as Control)

	# Silt box
	var silt_box := _make_currency_card(Color(0.937, 0.886, 0.776), "silt", Color(0.60, 0.43, 0.19))
	_silt_value = silt_box["value"] as Label
	_silt_rate = silt_box["rate"] as Label
	row.add_child(silt_box["node"] as Control)

	# Flood risk + Cycle bar
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 12)
	meta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(meta_row)

	_cycle_label = Label.new()
	_cycle_label.add_theme_font_size_override("font_size", 16)
	_cycle_label.add_theme_color_override("font_color", Color(0.32, 0.31, 0.25))
	meta_row.add_child(_cycle_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(spacer)

	_boost_badge = Label.new()
	_boost_badge.visible = false
	_boost_badge.add_theme_font_size_override("font_size", 15)
	_boost_badge.add_theme_color_override("font_color", Color(0.98, 0.97, 0.93))
	var boost_sb := StyleBoxFlat.new()
	boost_sb.bg_color = Color(0.28, 0.56, 0.62)
	boost_sb.set_corner_radius_all(10)
	boost_sb.content_margin_left = 8
	boost_sb.content_margin_right = 8
	boost_sb.content_margin_top = 2
	boost_sb.content_margin_bottom = 2
	_boost_badge.add_theme_stylebox_override("normal", boost_sb)
	meta_row.add_child(_boost_badge)

	_flood_label = Label.new()
	_flood_label.add_theme_font_size_override("font_size", 15)
	_flood_label.add_theme_color_override("font_color", Color(0.35, 0.42, 0.34))
	meta_row.add_child(_flood_label)

	_flood_bar = ProgressBar.new()
	_flood_bar.custom_minimum_size = Vector2(150, 14)
	_flood_bar.show_percentage = false
	_flood_bar.min_value = 0.0
	_flood_bar.max_value = 100.0
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.84, 0.82, 0.76)
	bar_bg.set_corner_radius_all(7)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.39, 0.65, 0.64)
	bar_fill.set_corner_radius_all(7)
	_flood_bar.add_theme_stylebox_override("background", bar_bg)
	_flood_bar.add_theme_stylebox_override("fill", bar_fill)
	meta_row.add_child(_flood_bar)

	return panel


func _make_currency_card(bg: Color, icon_kind: String, fg: Color) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(h)

	var icon := IconBadge.new()
	icon.set_icon(icon_kind, fg)
	icon.custom_minimum_size = Vector2(36, 36)
	h.add_child(icon)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)

	var val_lbl := Label.new()
	val_lbl.add_theme_font_size_override("font_size", 28)
	val_lbl.add_theme_color_override("font_color", fg.darkened(0.22))
	v.add_child(val_lbl)

	var rate_lbl := Label.new()
	rate_lbl.add_theme_font_size_override("font_size", 15)
	rate_lbl.add_theme_color_override("font_color", fg)
	v.add_child(rate_lbl)

	return {"node": card, "value": val_lbl, "rate": rate_lbl}


func _build_bottom_dock() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.957, 0.933, 0.878, 0.99)
	sb.border_color = Color(0.796, 0.725, 0.620, 1.0)
	sb.border_width_top = 3
	sb.corner_radius_top_left = 26
	sb.corner_radius_top_right = 26
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	# Prestige banner button (visible when river reaches sea)
	_prestige_btn = Button.new()
	_prestige_btn.visible = false
	_prestige_btn.custom_minimum_size = Vector2(0, 68)
	_prestige_btn.text = "Become Rain — Start New Cycle (+60% + Old Bed)"
	_prestige_btn.add_theme_font_size_override("font_size", 20)
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.26, 0.54, 0.61)
	p_sb.set_corner_radius_all(18)
	_prestige_btn.add_theme_stylebox_override("normal", p_sb)
	_prestige_btn.add_theme_stylebox_override("hover", p_sb)
	_prestige_btn.add_theme_stylebox_override("pressed", p_sb)
	_prestige_btn.add_theme_color_override("font_color", Color(0.98, 0.97, 0.93))
	_prestige_btn.pressed.connect(func(): GameState.trigger_prestige())
	vbox.add_child(_prestige_btn)

	# Row 1: compact one-hand utility pills
	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 10)
	vbox.add_child(pill_row)

	_calm_btn = _make_pill_button("Calm", Color(0.84, 0.90, 0.85), Color(0.24, 0.39, 0.28))
	_calm_btn.pressed.connect(func(): GameState.toggle_calm_mode())
	pill_row.add_child(_calm_btn)

	_mend_btn = _make_pill_button("Terrace", Color(0.93, 0.87, 0.75), Color(0.49, 0.34, 0.14))
	_mend_btn.pressed.connect(func(): GameState.spend_silt_mend_or_enrich())
	pill_row.add_child(_mend_btn)

	_ad_btn = _make_pill_button("2x Rain (Ad)", Color(0.81, 0.90, 0.92), Color(0.17, 0.43, 0.50))
	_ad_btn.pressed.connect(func(): AdService.request_rewarded_ad("rain_blessing"))
	pill_row.add_child(_ad_btn)

	_menu_btn = _make_pill_button("•••", Color(0.89, 0.85, 0.78), Color(0.32, 0.29, 0.24))
	_menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_menu_btn.custom_minimum_size = Vector2(76, 56)
	_menu_btn.pressed.connect(func(): _menu_overlay.visible = true)
	pill_row.add_child(_menu_btn)

	# Row 2: Three LARGE primary upgrade buttons (Widen, Deepen, Lengthen)
	var upg_row := HBoxContainer.new()
	upg_row.add_theme_constant_override("separation", 12)
	vbox.add_child(upg_row)

	var w_pack := _make_upgrade_button("widen", "Widen", Color(0.24, 0.53, 0.60))
	_widen_btn = w_pack["btn"] as Button
	_widen_title = w_pack["title"] as Label
	_widen_cost = w_pack["cost"] as Label
	_widen_meta = w_pack["meta"] as Label
	_widen_btn.pressed.connect(func(): GameState.buy_widen())
	upg_row.add_child(_widen_btn)

	var d_pack := _make_upgrade_button("deepen", "Deepen", Color(0.21, 0.44, 0.56))
	_deepen_btn = d_pack["btn"] as Button
	_deepen_title = d_pack["title"] as Label
	_deepen_cost = d_pack["cost"] as Label
	_deepen_meta = d_pack["meta"] as Label
	_deepen_btn.pressed.connect(func(): GameState.buy_deepen())
	upg_row.add_child(_deepen_btn)

	var l_pack := _make_upgrade_button("lengthen", "Lengthen", Color(0.34, 0.54, 0.36))
	_lengthen_btn = l_pack["btn"] as Button
	_lengthen_title = l_pack["title"] as Label
	_lengthen_cost = l_pack["cost"] as Label
	_lengthen_meta = l_pack["meta"] as Label
	_lengthen_btn.pressed.connect(func(): GameState.buy_lengthen())
	upg_row.add_child(_lengthen_btn)

	return panel


func _make_pill_button(label_text: String, bg: Color, fg: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 56)
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_disabled_color", fg * Color(1, 1, 1, 0.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bg.darkened(0.14)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	var dis_sb := sb.duplicate() as StyleBoxFlat
	dis_sb.bg_color = bg.lerp(Color(0.90, 0.88, 0.83), 0.55)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	var prs_sb := sb.duplicate() as StyleBoxFlat
	prs_sb.bg_color = bg.darkened(0.10)
	btn.add_theme_stylebox_override("pressed", prs_sb)
	return btn


func _make_upgrade_button(icon_kind: String, base_title: String, accent: Color) -> Dictionary:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 128)
	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = Color(0.985, 0.969, 0.929)
	normal_sb.border_color = accent
	normal_sb.set_border_width_all(3)
	normal_sb.set_corner_radius_all(22)
	var dis_sb := StyleBoxFlat.new()
	dis_sb.bg_color = Color(0.914, 0.890, 0.835)
	dis_sb.border_color = Color(0.79, 0.76, 0.69)
	dis_sb.set_border_width_all(2)
	dis_sb.set_corner_radius_all(22)
	var press_sb := normal_sb.duplicate() as StyleBoxFlat
	press_sb.bg_color = accent.lightened(0.76)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", normal_sb)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_stylebox_override("pressed", press_sb)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)

	var icon_center := CenterContainer.new()
	icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := IconBadge.new()
	icon.set_icon(icon_kind, accent)
	icon.custom_minimum_size = Vector2(36, 36)
	icon_center.add_child(icon)
	v.add_child(icon_center)

	var title_lbl := Label.new()
	title_lbl.text = base_title
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 21)
	title_lbl.add_theme_color_override("font_color", Color(0.22, 0.21, 0.17))
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(title_lbl)

	var cost_lbl := Label.new()
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 18)
	cost_lbl.add_theme_color_override("font_color", accent.darkened(0.1))
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cost_lbl)

	var meta_lbl := Label.new()
	meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_lbl.add_theme_font_size_override("font_size", 13)
	meta_lbl.add_theme_color_override("font_color", Color(0.42, 0.39, 0.33))
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(meta_lbl)

	return {"btn": btn, "title": title_lbl, "cost": cost_lbl, "meta": meta_lbl}


func _build_menu_overlay() -> ColorRect:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.18, 0.16, 0.13, 0.45)
	bg.visible = false
	bg.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.961, 0.937, 0.882)
	sb.border_color = Color(0.753, 0.678, 0.561)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var title := Label.new()
	title.text = "Riverborn — Prototype"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.24, 0.22, 0.18))
	v.add_child(title)

	var lands_info := Label.new()
	lands_info.text = "Active Land: Highland Valley (Mountain)\nComing Next: Cedar Woods · Golden Plains · Whispering Delta\n\nMonetization: Optional rewarded ads only (no forced ads)."
	lands_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lands_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lands_info.add_theme_font_size_override("font_size", 17)
	lands_info.add_theme_color_override("font_color", Color(0.36, 0.33, 0.27))
	v.add_child(lands_info)

	_mute_btn = _make_pill_button("Sound: On", Color(0.84, 0.91, 0.90), Color(0.20, 0.43, 0.48))
	_mute_btn.pressed.connect(func():
		var m := AudioManager.toggle_mute()
		_mute_btn.text = "Sound: Muted" if m else "Sound: On"
	)
	v.add_child(_mute_btn)

	var sim_btn := _make_pill_button("Test Offline Story (+2h Away)", Color(0.93, 0.88, 0.77), Color(0.49, 0.34, 0.14))
	sim_btn.pressed.connect(func():
		bg.visible = false
		GameState.simulate_offline_seconds(7200.0)
	)
	v.add_child(sim_btn)

	var save_btn := _make_pill_button("Save Now", Color(0.85, 0.90, 0.83), Color(0.26, 0.42, 0.27))
	save_btn.pressed.connect(func():
		SaveManager.save_game()
		_show_toast("Valley progress saved.")
	)
	v.add_child(save_btn)

	var reset_btn := _make_pill_button("Reset Valley Save", Color(0.92, 0.80, 0.76), Color(0.54, 0.24, 0.20))
	reset_btn.pressed.connect(func():
		GameState.reset_save_data()
		bg.visible = false
	)
	v.add_child(reset_btn)

	var close_btn := _make_pill_button("Close", Color(0.298, 0.557, 0.620), Color(0.98, 0.97, 0.93))
	close_btn.pressed.connect(func(): bg.visible = false)
	v.add_child(close_btn)

	return bg


func _show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_label.visible = true
	_toast_timer = 3.2


func _refresh_ui() -> void:
	var rates := GameState.current_rates
	var f_rate := float(rates.get("flow_per_sec", 0.0))
	var s_rate := float(rates.get("silt_per_sec", 0.0))
	var mills := int(rates.get("mills", 0))
	var farms := int(rates.get("farms", 0))
	var damaged := GameState.damaged_village_count()
	var total_fert := int(rates.get("total_fertile", 0))

	_flow_value.text = NumberFormat.compact(GameState.flow)
	_flow_rate.text = NumberFormat.rate(f_rate)
	_silt_value.text = NumberFormat.compact(GameState.silt)
	_silt_rate.text = NumberFormat.rate(s_rate)

	_cycle_label.text = "Highland Valley · Cycle %d · %dM/%dF" % [GameState.prestige_count + 1, mills, farms]

	if GameState.is_ad_boost_active():
		_boost_badge.visible = true
		_boost_badge.text = "2x %s" % NumberFormat.duration(GameState.ad_boost_remaining)
	else:
		_boost_badge.visible = false

	# Flood risk gauge
	var pct := clampf(GameState.flood_meter * 100.0, 0.0, 100.0)
	_flood_bar.value = pct
	var ratio := float(rates.get("flood_ratio", 0.0))
	var bar_fill := _flood_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if GameState.flood_meter >= 0.72 or ratio > 1.2:
		_flood_label.text = "Flood!"
		_flood_label.add_theme_color_override("font_color", Color(0.71, 0.29, 0.22))
		if bar_fill != null:
			bar_fill.bg_color = Color(0.77, 0.35, 0.27)
	elif GameState.flood_meter >= 0.25 or ratio > 0.85:
		_flood_label.text = "Rising"
		_flood_label.add_theme_color_override("font_color", Color(0.65, 0.45, 0.16))
		if bar_fill != null:
			bar_fill.bg_color = Color(0.81, 0.62, 0.27)
	else:
		_flood_label.text = "Calm"
		_flood_label.add_theme_color_override("font_color", Color(0.32, 0.46, 0.35))
		if bar_fill != null:
			bar_fill.bg_color = Color(0.39, 0.65, 0.64)

	# Row 1 pills
	_calm_btn.text = "Resume Flow" if GameState.calm_mode else "Calm Water"
	var mend_cost := Economy.mend_silt_cost(damaged, total_fert)
	_mend_btn.text = ("%s (%s S)" % ["Mend" if damaged > 0 else "Terrace", NumberFormat.compact(mend_cost)])
	_mend_btn.disabled = GameState.silt < mend_cost

	if not AdService.is_busy():
		_ad_btn.text = "2x Rain (Ad)"

	# Prestige banner
	_prestige_btn.visible = GameState.can_prestige()
	if GameState.can_prestige():
		_prestige_btn.text = "Become Rain — Cycle %d (+60%% + Old Bed)" % (GameState.prestige_count + 2)

	# Row 2 primary 3 upgrades
	var w_cost := Economy.widen_cost(GameState.widen_level)
	_widen_title.text = "Widen Lv.%d" % GameState.widen_level
	_widen_cost.text = "%s Flow" % NumberFormat.compact(w_cost)
	_widen_meta.text = "+Cap & Flow"
	_widen_btn.disabled = GameState.flow < w_cost

	var d_cost := Economy.deepen_cost(GameState.deepen_level)
	_deepen_title.text = "Deepen Lv.%d" % GameState.deepen_level
	_deepen_cost.text = "%s Flow" % NumberFormat.compact(d_cost)
	_deepen_meta.text = "%.1fm · +Cap" % Economy.river_depth_m(GameState.deepen_level)
	_deepen_btn.disabled = GameState.flow < d_cost

	var l_cost := Economy.lengthen_cost(GameState.lengthen_level)
	_lengthen_title.text = "Lengthen Lv.%d" % GameState.lengthen_level
	_lengthen_cost.text = "%s Flow" % NumberFormat.compact(l_cost)
	if GameState.lengthen_level >= Economy.SEA_LENGTH_LEVEL:
		_lengthen_meta.text = "Sea reached!"
	else:
		_lengthen_meta.text = "Sea %d/%d" % [GameState.lengthen_level, Economy.SEA_LENGTH_LEVEL]
	_lengthen_btn.disabled = GameState.flow < l_cost
