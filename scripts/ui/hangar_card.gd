class_name HangarCard
extends Button
## A picture button in the Hangar: a little drawing of the plane, paper, trail or sticker, its
## name underneath, and the ribbons it needs while it is still locked.

var kind := "shape"
var id := "dart"
var title := ""
var need := 0
var locked := false
## What the plane on the card is folded from (the plane cards show the paper in use).
var paper := "notebook"

const PIC_H := 76.0


static func make(kind_: String, item: Dictionary, group: ButtonGroup) -> HangarCard:
	var c := HangarCard.new()
	c.kind = kind_
	c.id = item.id
	c.title = item.name
	c.need = item.req
	c.toggle_mode = true
	c.button_group = group
	c.focus_mode = Control.FOCUS_ALL
	c.custom_minimum_size = Vector2(142, 116)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Shrunk paper pictures stay smooth.
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(2)
		sb.bg_color = Color(1, 1, 1, 0.55)
		sb.border_color = Color(UIKit.INK, 0.35)
		match st:
			"hover": sb.bg_color = Color("#e6f0fb")
			"pressed", "hover_pressed":
				sb.bg_color = Color("#d5e6fa")
				sb.border_color = UIKit.INK
				sb.set_border_width_all(4)
			"disabled":
				sb.bg_color = Color(0.86, 0.84, 0.8, 0.35)
				sb.border_color = Color(UIKit.PENCIL, 0.2)
			"focus":
				sb.draw_center = false
				sb.border_color = UIKit.GOLD_DEEP
				sb.set_border_width_all(3)
				sb.set_expand_margin_all(3)
		c.add_theme_stylebox_override(st, sb)
	return c


func _draw() -> void:
	var fade := 0.32 if locked else 1.0
	var mid := Vector2(size.x * 0.5, 6.0 + PIC_H * 0.5)
	match kind:
		"shape": _plane(mid, 92.0, id, paper, fade)
		"paper": _plane(mid, 92.0, "dart", id, fade)
		"trail": _trail(mid, fade)
		"sticker": _sticker(mid, fade)
	var font := UIKit.ui_font()
	var text := title if not locked else "%d ribbon%s" % [need, "" if need == 1 else "s"]
	var fs := 18
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var extra := 20.0 if locked else 0.0
	var at := Vector2((size.x - w - extra) * 0.5 + extra, size.y - 13.0)
	if locked:
		_padlock(at + Vector2(-13.0, -6.0))
	elif button_pressed:
		draw_circle(Vector2(size.x - 16, 16), 10.0, UIKit.INK)
		draw_polyline(PackedVector2Array([Vector2(size.x - 21, 16), Vector2(size.x - 17, 20), Vector2(size.x - 11, 12)]), Color.WHITE, 2.5, true)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIKit.PENCIL if locked else UIKit.INK_DARK)


func _padlock(c: Vector2) -> void:
	draw_arc(c + Vector2(0, -3), 4.0, PI, TAU, 10, UIKit.PENCIL, 2.0, true)
	draw_rect(Rect2(c + Vector2(-6, -3), Vector2(12, 9)), UIKit.PENCIL)


## The real plane model drawn flat: turned to a three-quarter view, far triangles first.
func _plane(mid: Vector2, span: float, shape: String, paper_id: String, fade: float) -> void:
	var arr := PaperPlaneMesh.get_mesh(shape).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx = arr[Mesh.ARRAY_INDEX]
	var n: int = idx.size() if idx != null and idx.size() > 0 else v.size()
	var view := Basis(Vector3.RIGHT, 0.85) * Basis(Vector3.UP, -0.75) * Basis(Vector3(0, 0, 1), 0.12)
	var pts := PackedVector3Array()
	var box := Rect2()
	for i in v.size():
		var p := view * v[i]
		pts.append(p)
		box = Rect2(p.x, -p.y, 0, 0) if i == 0 else box.expand(Vector2(p.x, -p.y))
	var k := minf(span / box.size.x, (PIC_H - 8.0) / box.size.y)
	var off := mid - box.get_center() * k
	var tris := []
	var sun := Vector3(-0.35, 0.75, 0.55).normalized()
	for t in range(0, n, 3):
		var a: int = idx[t] if idx != null and idx.size() > 0 else t
		var b: int = idx[t + 1] if idx != null and idx.size() > 0 else t + 1
		var c: int = idx[t + 2] if idx != null and idx.size() > 0 else t + 2
		var normal := (pts[b] - pts[a]).cross(pts[c] - pts[a])
		if normal.length_squared() < 1e-10:
			continue
		tris.append([(pts[a].z + pts[b].z + pts[c].z) / 3.0, a, b, c, 0.72 + 0.28 * absf(normal.normalized().dot(sun))])
	tris.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var tex := TexGen.get_tex("paper" if paper_id == "notebook" else "paper_" + paper_id)
	# A soft shadow first, then the paper.
	for pass_i in 2:
		for t in tris:
			var poly := PackedVector2Array()
			var uvs := PackedVector2Array()
			var cols := PackedColorArray()
			for i in [t[1], t[2], t[3]]:
				poly.append(Vector2(pts[i].x, -pts[i].y) * k + off + (Vector2(3, 5) if pass_i == 0 else Vector2.ZERO))
				uvs.append(uv[i])
				var c: Color = col[i] * float(t[4])
				cols.append(Color(0.14, 0.2, 0.31, 0.10 * fade) if pass_i == 0 else Color(c.r, c.g, c.b, fade))
			if absf((poly[1] - poly[0]).cross(poly[2] - poly[0])) < 0.4:
				continue
			if pass_i == 0:
				draw_polygon(poly, cols)
			else:
				draw_polygon(poly, cols, uvs, tex)
				draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[0]]), Color(0.25, 0.28, 0.36, 0.18 * fade), 1.0, true)


func _trail(mid: Vector2, fade: float) -> void:
	draw_style_box(_sky(fade), Rect2(mid - Vector2(58, 33), Vector2(116, 66)))
	var last := Vector2.ZERO
	var n := 44
	for i in n + 1:
		var t := float(i) / n
		var p := mid + Vector2(lerpf(-52, 40, t), 15.0 * sin(t * 5.2 + 0.4) * (0.5 + t * 0.4))
		if i > 0:
			var c := Cosmetics.trail_color(id, clampf(t * 1.1, 0.25, 1.0), i, 0.0)
			c.a = clampf(c.a * 1.5, 0.15, 1.0) * fade
			var w := 7.0 * Cosmetics.trail_width(id) * (0.35 + 0.65 * t)
			draw_line(last, p, c, w, true)
			if id in ["gold", "confetti"] and i % 4 == 0:
				var q := p + Vector2(0, 11.0 * (1.0 if i % 8 == 0 else -1.0))
				if id == "gold":
					UIKit.draw_star(self, q, 4.5, Color(1.0, 0.86, 0.42, fade), Color(0, 0, 0, 0))
				else:
					draw_rect(Rect2(q - Vector2(2.5, 2.5), Vector2(5, 5)), Color(c.r, c.g, c.b, fade))
		last = p
	# The plane at the head of its trail.
	var d := Vector2(0.92, 0.38 * cos(5.6))
	var s := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([last + d * 15.0, last - d * 6.0 + s * 9.0, last - d * 2.0]), Color(1, 1, 1, fade))
	draw_colored_polygon(PackedVector2Array([last + d * 15.0, last - d * 2.0, last - d * 6.0 - s * 9.0]), Color(0.84, 0.88, 0.94, fade))


func _sky(fade: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.31, 0.5, 0.74, fade)
	sb.set_corner_radius_all(9)
	return sb


func _sticker(mid: Vector2, fade: float) -> void:
	if id == "none":
		draw_arc(mid, 22.0, 0, TAU, 40, Color(UIKit.PENCIL, 0.45 * fade), 3.0, true)
		draw_line(mid + Vector2(-15, 15), mid + Vector2(15, -15), Color(UIKit.PENCIL, 0.45 * fade), 3.0, true)
		return
	draw_texture_rect(TexGen.get_tex("sticker_" + id), Rect2(mid - Vector2(33, 33), Vector2(66, 66)), false, Color(1, 1, 1, fade))
