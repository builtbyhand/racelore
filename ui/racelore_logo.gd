class_name RaceloreLogo
extends Control
## Procedural G2-squircle Sunset Circuit logo rendered purely in code + shader (no image files).

const LOGO_SHADER: Shader = preload("res://shaders/g2_logo.gdshader")


func _ready() -> void:
	custom_minimum_size = Vector2(116.0, 116.0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = LOGO_SHADER
	bg.material = sm
	add_child(bg)

	var fg := _LogoForeground.new()
	fg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fg)


class _LogoForeground:
	extends Control

	func _draw() -> void:
		var s: float = minf(size.x, size.y)
		if s <= 4.0:
			return
		var cx: float = size.x * 0.5
		var cy: float = size.y * 0.5
		var safe: float = s * 0.34

		# Dashed gold center lines
		for i: int in range(1, 5):
			var t0: float = pow(float(i) / 5.0, 1.5)
			var t1: float = pow((float(i) + 0.52) / 5.0, 1.5)
			var y0: float = s * 0.52 + t0 * (s * 0.45)
			var y1: float = s * 0.52 + t1 * (s * 0.45)
			var hw0: float = s * (0.005 + t0 * 0.014)
			var hw1: float = s * (0.005 + t1 * 0.014)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - hw0, y0), Vector2(cx + hw0, y0),
				Vector2(cx + hw1, y1), Vector2(cx - hw1, y1),
			]), Color(0.98, 0.80, 0.08))

		# Checkered start gantry
		var gx: float = safe * 0.68
		var gy_top: float = cy - safe * 0.56
		var gy_bot: float = cy + safe * 0.02
		var pw: float = safe * 0.055
		draw_rect(Rect2(cx - gx, gy_top, pw, gy_bot - gy_top), Color(0.75, 0.82, 0.90))
		draw_rect(Rect2(cx + gx - pw, gy_top, pw, gy_bot - gy_top), Color(0.75, 0.82, 0.90))
		var bw: float = gx * 2.0
		var bh: float = safe * 0.12
		draw_rect(Rect2(cx - gx - 1.0, gy_top - 1.0, bw + 2.0, bh + 2.0), Color(0.04, 0.06, 0.10))
		var cells: int = 10
		var cw: float = bw / float(cells)
		for ci: int in cells:
			draw_rect(Rect2(cx - gx + float(ci) * cw, gy_top, cw, bh * 0.5), Color.WHITE if ci % 2 == 0 else Color(0.06, 0.09, 0.16))
			draw_rect(Rect2(cx - gx + float(ci) * cw, gy_top + bh * 0.5, cw, bh * 0.5), Color.WHITE if ci % 2 == 1 else Color(0.06, 0.09, 0.16))

		# Sculpted Buggy Kart (inside 66% adaptive safe zone)
		var ky: float = cy + safe * 0.15
		draw_circle(Vector2(cx, ky + safe * 0.30), safe * 0.48, Color(0.0, 0.0, 0.0, 0.35))

		# Suspension A-arms
		for side: float in [-1.0, 1.0]:
			draw_line(Vector2(cx + side * safe * 0.32, ky + safe * 0.03), Vector2(cx + side * safe * 0.56, ky + safe * 0.06), Color(0.45, 0.53, 0.64), maxf(1.5, safe * 0.045))
			draw_line(Vector2(cx + side * safe * 0.32, ky + safe * 0.15), Vector2(cx + side * safe * 0.56, ky + safe * 0.13), Color(0.45, 0.53, 0.64), maxf(1.5, safe * 0.045))

		# Wide treaded tires + molded fenders
		for side: float in [-1.0, 1.0]:
			var tx: float = cx + side * safe * 0.62
			var ty: float = ky + safe * 0.06
			var tw: float = safe * 0.27
			var th: float = safe * 0.44
			draw_rect(Rect2(tx - tw * 0.5, ty - th * 0.5, tw, th), Color(0.09, 0.12, 0.18))
			draw_rect(Rect2(tx - tw * 0.44, ty - th * 0.46, tw * 0.88, th * 0.14), Color(0.28, 0.34, 0.42))
			draw_rect(Rect2(tx - tw * 0.54, ty - th * 0.56, tw * 1.08, th * 0.14), Color(0.05, 0.08, 0.14))

		# Yellow-gold tubular roll cage
		draw_polyline(PackedVector2Array([
			Vector2(cx - safe * 0.32, ky - safe * 0.08),
			Vector2(cx - safe * 0.20, ky - safe * 0.45),
			Vector2(cx + safe * 0.20, ky - safe * 0.45),
			Vector2(cx + safe * 0.32, ky - safe * 0.08),
		]), Color(0.98, 0.82, 0.12), maxf(2.0, safe * 0.08), true)

		# Driver helmet & dark visor
		draw_circle(Vector2(cx, ky - safe * 0.24), safe * 0.135, Color(0.92, 0.38, 0.08))
		draw_rect(Rect2(cx - safe * 0.09, ky - safe * 0.25, safe * 0.18, safe * 0.06), Color(0.06, 0.10, 0.18))

		# Glossy orange Buggy nose shell + white racing stripes
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - safe * 0.44, ky - safe * 0.12),
			Vector2(cx + safe * 0.44, ky - safe * 0.12),
			Vector2(cx + safe * 0.40, ky + safe * 0.24),
			Vector2(cx - safe * 0.40, ky + safe * 0.24),
		]), Color(0.96, 0.46, 0.10))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - safe * 0.13, ky - safe * 0.12), Vector2(cx - safe * 0.045, ky - safe * 0.12),
			Vector2(cx - safe * 0.065, ky + safe * 0.18), Vector2(cx - safe * 0.16, ky + safe * 0.18),
		]), Color(1.0, 1.0, 1.0, 0.92))
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx + safe * 0.045, ky - safe * 0.12), Vector2(cx + safe * 0.13, ky - safe * 0.12),
			Vector2(cx + safe * 0.16, ky + safe * 0.18), Vector2(cx + safe * 0.065, ky + safe * 0.18),
		]), Color(1.0, 1.0, 1.0, 0.92))

		# Chrome front bumper
		draw_rect(Rect2(cx - safe * 0.42, ky + safe * 0.19, safe * 0.84, safe * 0.09), Color(0.84, 0.89, 0.95))

		# Glowing glass headlights
		for side: float in [-1.0, 1.0]:
			var lp := Vector2(cx + side * safe * 0.27, ky + safe * 0.04)
			draw_circle(lp, safe * 0.12, Color(0.49, 0.83, 0.99, 0.38))
			draw_circle(lp, safe * 0.08, Color(0.85, 0.96, 1.0))
