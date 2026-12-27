class_name IconBadge
extends Control

## Simple hand-painted vector icons drawn procedurally for Riverborn UI buttons.

@export var icon_kind: String = "flow"
@export var icon_color: Color = Color(0.22, 0.49, 0.56, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(36, 36)


func set_icon(kind: String, color: Color) -> void:
	icon_kind = kind
	icon_color = color
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.36
	var stroke := maxf(2.4, r * 0.22)

	match icon_kind:
		"flow":
			var pts := PackedVector2Array([
				c + Vector2(-r, -r * 0.25),
				c + Vector2(-r * 0.35, -r * 0.6),
				c + Vector2(r * 0.35, r * 0.1),
				c + Vector2(r, -r * 0.25),
			])
			draw_polyline(pts, icon_color, stroke, true)
			var pts2 := PackedVector2Array([
				c + Vector2(-r * 0.85, r * 0.45),
				c + Vector2(-r * 0.2, r * 0.1),
				c + Vector2(r * 0.45, r * 0.72),
				c + Vector2(r * 0.9, r * 0.38),
			])
			draw_polyline(pts2, icon_color.lightened(0.18), stroke * 0.85, true)
		"silt":
			draw_circle(c + Vector2(-r * 0.35, r * 0.2), r * 0.48, icon_color)
			draw_circle(c + Vector2(r * 0.38, r * 0.15), r * 0.40, icon_color.darkened(0.12))
			draw_circle(c + Vector2(0.0, -r * 0.35), r * 0.34, icon_color.lightened(0.18))
		"widen":
			draw_line(c + Vector2(-r * 0.95, 0), c + Vector2(r * 0.95, 0), icon_color, stroke, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.45, -r * 0.48),
				c + Vector2(-r * 0.95, 0),
				c + Vector2(-r * 0.45, r * 0.48),
			]), icon_color, stroke, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.45, -r * 0.48),
				c + Vector2(r * 0.95, 0),
				c + Vector2(r * 0.45, r * 0.48),
			]), icon_color, stroke, true)
		"deepen":
			draw_line(c + Vector2(-r * 0.8, -r * 0.45), c + Vector2(r * 0.8, -r * 0.45), icon_color.lightened(0.25), stroke, true)
			draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, r * 0.82), icon_color, stroke, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.52, r * 0.32),
				c + Vector2(0, r * 0.85),
				c + Vector2(r * 0.52, r * 0.32),
			]), icon_color, stroke, true)
		"lengthen":
			var curve := PackedVector2Array([
				c + Vector2(-r * 0.45, -r * 0.85),
				c + Vector2(-r * 0.55, -r * 0.25),
				c + Vector2(r * 0.55, r * 0.25),
				c + Vector2(r * 0.25, r * 0.88),
			])
			draw_polyline(curve, icon_color, stroke, true)
			draw_circle(curve[0], r * 0.24, icon_color)
			draw_circle(curve[3], r * 0.26, icon_color.lightened(0.15))
		"rain":
			draw_circle(c + Vector2(-r * 0.32, -r * 0.15), r * 0.42, icon_color)
			draw_circle(c + Vector2(r * 0.28, -r * 0.10), r * 0.38, icon_color)
			draw_circle(c + Vector2(0.0, -r * 0.38), r * 0.38, icon_color)
			draw_line(c + Vector2(-r * 0.35, r * 0.45), c + Vector2(-r * 0.50, r * 0.85), icon_color, stroke * 0.8, true)
			draw_line(c + Vector2(r * 0.05, r * 0.45), c + Vector2(-r * 0.10, r * 0.85), icon_color, stroke * 0.8, true)
			draw_line(c + Vector2(r * 0.42, r * 0.45), c + Vector2(r * 0.27, r * 0.85), icon_color, stroke * 0.8, true)
		_:
			draw_circle(c, r * 0.55, icon_color)
