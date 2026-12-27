extends ColorRect

## Warm parchment story modal shown when returning from offline idle time.

signal closed

var _title_label: Label
var _body_label: Label
var _flow_pill: Label
var _silt_pill: Label
var _flood_pill: Label
var _ok_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.18, 0.16, 0.13, 0.48)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(610, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.961, 0.937, 0.882, 1.0)
	style.border_color = Color(0.753, 0.678, 0.561, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(26)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 28
	style.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	card.add_child(vbox)

	var eyebrow := Label.new()
	eyebrow.text = "RIVER CHRONICLE"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 16)
	eyebrow.add_theme_color_override("font_color", Color(0.32, 0.53, 0.58))
	vbox.add_child(eyebrow)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_size_override("font_size", 28)
	_title_label.add_theme_color_override("font_color", Color(0.24, 0.22, 0.18))
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.add_theme_font_size_override("font_size", 21)
	_body_label.add_theme_color_override("font_color", Color(0.31, 0.29, 0.24))
	vbox.add_child(_body_label)

	var pills := HBoxContainer.new()
	pills.alignment = BoxContainer.ALIGNMENT_CENTER
	pills.add_theme_constant_override("separation", 12)
	vbox.add_child(pills)

	_flow_pill = _make_pill(Color(0.84, 0.92, 0.92), Color(0.18, 0.43, 0.50))
	_silt_pill = _make_pill(Color(0.94, 0.89, 0.78), Color(0.55, 0.39, 0.18))
	_flood_pill = _make_pill(Color(0.86, 0.90, 0.81), Color(0.31, 0.46, 0.27))
	pills.add_child(_flow_pill)
	pills.add_child(_silt_pill)
	pills.add_child(_flood_pill)

	_ok_btn = Button.new()
	_ok_btn.text = "Return to the Banks"
	_ok_btn.custom_minimum_size = Vector2(0, 74)
	_ok_btn.add_theme_font_size_override("font_size", 24)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.298, 0.557, 0.620)
	btn_style.set_corner_radius_all(20)
	_ok_btn.add_theme_stylebox_override("normal", btn_style)
	var btn_press := btn_style.duplicate() as StyleBoxFlat
	btn_press.bg_color = Color(0.23, 0.45, 0.51)
	_ok_btn.add_theme_stylebox_override("pressed", btn_press)
	_ok_btn.add_theme_stylebox_override("hover", btn_style)
	_ok_btn.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	_ok_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	vbox.add_child(_ok_btn)


func _make_pill(bg: Color, fg: Color) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", fg)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl


func show_report(report: Dictionary) -> void:
	var story := StoryGenerator.build_story(report)
	_title_label.text = str(story["title"])
	_body_label.text = str(story["body"])
	_flow_pill.text = str(story["flow_text"])
	_silt_pill.text = str(story["silt_text"])
	_flood_pill.text = str(story["flood_text"])
	visible = true
