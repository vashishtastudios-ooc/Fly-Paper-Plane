extends Prop
## The other houses on the harbour hill, beside the clapboard ones (house.gd): "gable" (tall and
## narrow, its pointed end toward the sea), "terrace" (white-washed blocks with flat roofs people
## live on), "arcade" (arches below, a long balcony above, a pyramid roof) and "chapel" (the
## little white church with a blue dome). Origin = ground at the middle of the front; faces +Z.

@export var kind := "gable"
@export var width := 9.0
@export var wall_color := Color("#ffd98a")
@export var roof_color := Color("#b8644a")
@export var accent := Color("#2f6f8f")
@export var seed_value := 1

const DEPTH := 8.0
## Walls carry on down here, so nothing floats on the slope.
const FOOT := -1.2

## Solid boxes gathered while building, turned into colliders afterwards.
var _boxes: Array = []


func _wall(b: MeshBuilder, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color, faces := 63 - 8) -> void:
	b.box_mm(Mats.get_mat("plaster"), Vector3(x0, y0, z0), Vector3(x1, y1, z1), col, faces)
	_boxes.append(AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0)))


func _build(b: MeshBuilder) -> void:
	_boxes.clear()
	match kind:
		"terrace": _terrace(b)
		"arcade": _arcade(b)
		"chapel": _chapel(b)
		_: _gable(b)


func _gable(b: MeshBuilder) -> void:
	var hw := width * 0.5
	var top := 7.6
	var rise := width * 0.42
	_wall(b, -hw, hw, FOOT, top, -DEPTH, 0.0, wall_color)
	b.box_mm(Mats.get_mat("stone"), Vector3(-hw - 0.07, FOOT, -DEPTH - 0.07), Vector3(hw + 0.07, 0.7, 0.07), Color("#d6cdbd"), 63 - 8)
	var xf := Transform3D(Basis(), Vector3(0, top, -DEPTH * 0.5))
	for s in [-1.0, 1.0]:
		b.gable_wall(Mats.get_mat("plaster"), xf, width, rise, s * DEPTH * 0.5, s, wall_color)
	b.gable_roof(Mats.get_mat("shingle"), xf, width, DEPTH, rise, 0.4, 0.18, roof_color)
	# Painted corner stones and a band under the gable, like the old fishermen's houses.
	var solid := Mats.get_mat("solid")
	for s in [-1.0, 1.0]:
		for k in 10:
			var w := 0.55 if k % 2 == 0 else 0.35
			b.box_mm(solid, Vector3(minf(s * hw, s * (hw - w)), 0.7 + k * 0.69, 0.0), Vector3(maxf(s * hw, s * (hw - w)), 1.32 + k * 0.69, 0.05), Color("#fbf6ea"))
	b.box_mm(solid, Vector3(-hw, top - 0.14, 0.0), Vector3(hw, top + 0.06, 0.08), Color("#fbf6ea"))
	b.cylinder(solid, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, top + rise * 0.42, 0.0)), 0.55, 0.55, 0.07, 18, Color("#fbf6ea"))
	b.cylinder(Mats.get_mat("window_lit"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, top + rise * 0.42, 0.03)), 0.42, 0.42, 0.06, 18, Color("#3d5a78"))
	_door(b, -hw * 0.42, 0.7)
	_awning(b, hw * 0.42, 3.05, minf(3.2, width * 0.38))
	_chimney(b, Vector3(hw * 0.5, top + rise * 0.3, -DEPTH * 0.7), 2.8)


func _terrace(b: MeshBuilder) -> void:
	var hw := width * 0.5
	var solid := Mats.get_mat("solid")
	var step := hw * (0.15 if seed_value % 2 == 0 else -0.15)
	var up0 := -hw if step < 0.0 else step - 0.2
	var up1 := hw if step >= 0.0 else step + 0.2
	_wall(b, -hw, hw, FOOT, 3.7, -DEPTH, 0.0, wall_color)
	_wall(b, up0, up1, 3.7, 7.0, -DEPTH, -1.6, wall_color)
	b.box_mm(Mats.get_mat("paving"), Vector3(-hw + 0.2, 3.7, -DEPTH + 0.2), Vector3(hw - 0.2, 3.74, -0.2), Color("#e6c9a6"), 4)
	# Rounded-looking low walls round both roofs, with a painted cap.
	for e in [[-hw, hw, 3.7, -0.25, 0.0], [up0, up1, 7.0, -1.85, -1.6], [up0, up1, 7.0, -DEPTH, -DEPTH + 0.25]]:
		_wall(b, e[0], e[1], e[2], e[2] + 0.7, e[3], e[4], wall_color)
		b.box_mm(solid, Vector3(e[0] - 0.04, e[2] + 0.7, e[3] - 0.04), Vector3(e[1] + 0.04, e[2] + 0.8, e[4] + 0.04), accent)
	for x in [-hw, hw - 0.25]:
		_wall(b, x, x + 0.25, 3.7, 4.4, -DEPTH, 0.0, wall_color)
	for x in [up0, up1 - 0.25]:
		_wall(b, x, x + 0.25, 7.0, 7.7, -DEPTH, -1.6, wall_color)
	# The open side of the first roof: a pergola with vines and a table under it.
	var o0 := -hw if step >= 0.0 else step + 0.2
	var o1 := step - 0.2 if step >= 0.0 else hw
	var wood := Mats.get_mat("wood")
	for x in [o0 + 0.5, o1 - 0.5]:
		for z in [-0.7, -4.2]:
			b.box_mm(wood, Vector3(x - 0.07, 3.7, z - 0.07), Vector3(x + 0.07, 6.1, z + 0.07), Color("#a87a4f"))
	_boxes.append(AABB(Vector3(o0 + 0.3, 6.05, -4.5), Vector3(o1 - o0 - 0.6, 0.3, 4.0)))
	for k in 6:
		var z := -0.6 - k * 0.74
		b.box_mm(wood, Vector3(o0 + 0.2, 6.1, z - 0.05), Vector3(o1 - 0.2, 6.24, z + 0.05), Color("#a87a4f"))
	for k in 9:
		var p := Vector3(lerpf(o0 + 0.4, o1 - 0.4, fposmod(k * 0.37, 1.0)), 6.33, -0.7 - fposmod(k * 0.61, 1.0) * 3.4)
		b.sphere(Mats.get_mat("foliage"), p, Vector3(0.55, 0.22, 0.5), 4, 8, Color(TownBuilder.GREENS[k % 5]))
		if k % 2 == 0:
			b.sphere(solid, p + Vector3(0.2, 0.14, 0.15), Vector3(0.2, 0.12, 0.2), 4, 7, Color("#d9509a"))
	b.cylinder(wood, Transform3D(Basis(), Vector3((o0 + o1) * 0.5, 3.74, -2.4)), 0.5, 0.5, 0.7, 12, Color("#fbf6ea"))
	# Washing across the top roof.
	var cols := ["#fbf6ea", "#e8546a", "#6fb4e8", "#f2c14e", "#8fd0a0"]
	b.box_mm(wood, Vector3(up0 + 0.5, 9.0, -5.01), Vector3(up1 - 0.5, 9.02, -4.99), Color("#efe6d4"))
	for x in [up0 + 0.5, up1 - 0.5]:
		b.box_mm(wood, Vector3(x - 0.04, 7.0, -5.04), Vector3(x + 0.04, 9.06, -4.96), Color("#8a6a52"))
	for k in 4:
		var x := lerpf(up0 + 0.7, up1 - 1.5, k / 3.0)
		b.box_mm(Mats.get_mat("cloth"), Vector3(x, 8.05 + 0.15 * (k % 2), -5.02), Vector3(x + 0.75, 9.0, -4.98), Color(cols[(k + seed_value) % 5]))
	_door(b, hw * 0.35, 0.35)
	# Steps up the side to the first roof.
	var sx := hw if step >= 0.0 else -hw
	for k in 9:
		var y := 0.4 * (k + 1)
		b.box_mm(Mats.get_mat("plaster"), Vector3(minf(sx, sx + signf(sx) * 0.9), FOOT, -0.8 - k * 0.42), Vector3(maxf(sx, sx + signf(sx) * 0.9), y, -0.38 - k * 0.42), Color("#fbf6ea"), 63 - 8)


func _arcade(b: MeshBuilder) -> void:
	var hw := width * 0.5
	var solid := Mats.get_mat("solid")
	var cream := Color("#fbf0da")
	var fh := 3.5
	var top := 7.2
	_wall(b, -hw, hw, FOOT, top, -DEPTH, -1.7, wall_color)
	_wall(b, -hw, hw, FOOT, 0.35, -1.7, 0.0, Color("#d6cdbd"))
	_wall(b, -hw, hw, fh, fh + 0.3, -1.7, 0.0, cream, 63)
	# Arches: columns with a stepped curve between them.
	var n := 4
	var gap := width / n
	for i in n + 1:
		var x := clampf(-hw + i * gap, -hw + 0.2, hw - 0.2)
		b.cylinder(Mats.get_mat("stone"), Transform3D(Basis(), Vector3(x, 0.35, -0.22)), 0.2, 0.17, 2.0, 10, Color("#efe2c8"))
		b.box_mm(Mats.get_mat("stone"), Vector3(x - 0.24, 2.3, -0.44), Vector3(x + 0.24, 2.45, 0.0), Color("#efe2c8"))
		_boxes.append(AABB(Vector3(x - 0.2, 0.35, -0.42), Vector3(0.4, 3.15, 0.4)))
	for i in n:
		var cx := -hw + (i + 0.5) * gap
		var r := gap * 0.5 - 0.18
		var m := 8
		for k in m:
			var a0 := PI * k / m
			var a1 := PI * (k + 1) / m
			var p0 := Vector3(cx + cos(a0) * r, 2.45 + sin(a0) * r * 0.9, -0.05)
			var p1 := Vector3(cx + cos(a1) * r, 2.45 + sin(a1) * r * 0.9, -0.05)
			var t0 := Vector3(cx + gap * 0.5 * cos(a0), fh, -0.05)
			var t1 := Vector3(cx + gap * 0.5 * cos(a1), fh, -0.05)
			b.quad(Mats.get_mat("plaster"), p1, p0, t0, t1, wall_color)
			b.quad(Mats.get_mat("plaster"), p0, p1, p1 + Vector3(0, 0, -0.35), p0 + Vector3(0, 0, -0.35), cream)
	# The long balcony with an iron rail and pots.
	var iron := Color("#3b4650")
	b.box_mm(Mats.get_mat("metal"), Vector3(-hw, fh + 1.2, -0.1), Vector3(hw, fh + 1.26, -0.04), iron)
	for i in int(width / 0.3) + 1:
		var x := -hw + 0.03 + i * 0.3
		b.box_mm(Mats.get_mat("metal"), Vector3(x - 0.015, fh + 0.3, -0.085), Vector3(x + 0.015, fh + 1.2, -0.055), iron)
	_boxes.append(AABB(Vector3(-hw, fh + 0.3, -0.12), Vector3(width, 0.95, 0.12)))
	for i in 4:
		var p := Vector3(lerpf(-hw + 0.7, hw - 0.7, i / 3.0), fh + 0.3, -0.42)
		b.cylinder(solid, Transform3D(Basis(), p), 0.13, 0.19, 0.3, 9, Color("#c8703f"))
		b.sphere(Mats.get_mat("foliage"), p + Vector3(0, 0.5, 0), Vector3(0.27, 0.3, 0.27), 4, 8, Color(TownBuilder.GREENS[(i + seed_value) % 5]))
		b.sphere(solid, p + Vector3(0.08, 0.68, 0.12), Vector3(0.13, 0.1, 0.13), 4, 7, Color(Mats.FLOWER_COLORS[(i + seed_value) % 7]))
	b.box_mm(solid, Vector3(-hw - 0.1, top - 0.15, -DEPTH - 0.1), Vector3(hw + 0.1, top + 0.08, 0.1), cream)
	b.pyramid(Mats.get_mat("shingle"), Transform3D(Basis(), Vector3(0, top + 0.08, -DEPTH * 0.5)), Vector2(width + 0.9, DEPTH + 0.9), 2.5, roof_color)
	_boxes.append(AABB(Vector3(-hw - 0.4, top, -DEPTH - 0.4), Vector3(width + 0.8, 0.7, DEPTH + 0.8)))
	_boxes.append(AABB(Vector3(-hw * 0.6, top + 0.7, -DEPTH * 0.8), Vector3(width * 0.6, 0.9, DEPTH * 0.6)))
	for x in [-hw + 0.25, hw - 0.25]:
		b.cylinder(Mats.get_mat("stone"), Transform3D(Basis(), Vector3(x, fh + 0.3, -0.22)), 0.12, 0.12, top - fh - 0.45, 8, cream)
	_door(b, 0.0, 0.35, -1.7)


func _chapel(b: MeshBuilder) -> void:
	var white := Color("#fffaf0")
	var blue := Color("#3f86c8")
	var solid := Mats.get_mat("solid")
	var hw := width * 0.5
	_wall(b, -hw, hw, FOOT, 4.6, -DEPTH, 0.0, white)
	b.box_mm(solid, Vector3(-hw - 0.12, 4.5, -DEPTH - 0.12), Vector3(hw + 0.12, 4.75, 0.12), blue)
	# Dome on a drum.
	var dc := Vector3(0, 4.7, -DEPTH * 0.55)
	b.cylinder(Mats.get_mat("plaster"), Transform3D(Basis(), dc), 2.7, 2.7, 1.3, 24, white, false, true)
	b.sphere(Mats.get_mat("paint"), dc + Vector3(0, 1.3, 0), Vector3(2.8, 2.5, 2.8), 12, 28, blue)
	b.sphere(solid, dc + Vector3(0, 4.0, 0), Vector3(0.22, 0.3, 0.22), 6, 10, Color("#e8c25a"))
	_boxes.append(AABB(dc + Vector3(-2.2, 0, -2.2), Vector3(4.4, 2.9, 4.4)))
	# Bell gable over the door: two posts, an arch and the bell.
	for s in [-1.0, 1.0]:
		b.box_mm(Mats.get_mat("plaster"), Vector3(s * 0.95 - 0.3, 4.6, -0.7), Vector3(s * 0.95 + 0.3, 7.0, 0.0), white)
	b.box_mm(Mats.get_mat("plaster"), Vector3(-1.25, 7.0, -0.7), Vector3(1.25, 7.5, 0.0), white)
	b.gable_roof(Mats.get_mat("shingle"), Transform3D(Basis(), Vector3(0, 7.5, -0.35)), 2.5, 0.7, 0.8, 0.12, 0.12, blue)
	for s in [-1.0, 1.0]:
		b.gable_wall(Mats.get_mat("plaster"), Transform3D(Basis(), Vector3(0, 7.5, -0.35)), 2.5, 0.8, s * 0.35, s, white)
	b.cylinder(Mats.get_mat("metal"), Transform3D(Basis(), Vector3(0, 5.85, -0.35)), 0.42, 0.2, 0.62, 14, Color("#d9a441"), true, true)
	b.box_mm(Mats.get_mat("metal"), Vector3(-0.65, 6.5, -0.4), Vector3(0.65, 6.6, -0.3), Color("#5b4a3a"))
	_boxes.append(AABB(Vector3(-1.25, 4.6, -0.7), Vector3(2.5, 3.6, 0.7)))
	_door(b, 0.0, 0.3)
	b.cylinder(Mats.get_mat("window_lit"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 3.6, 0.0)), 0.45, 0.45, 0.05, 18, Color("#6fb4e8"))


func _door(b: MeshBuilder, x: float, y: float, z := 0.0) -> void:
	var solid := Mats.get_mat("solid")
	b.box_mm(solid, Vector3(x - 0.75, y, z), Vector3(x + 0.75, y + 2.35, z + 0.07), Color("#fbf6ea"))
	b.box_mm(solid, Vector3(x - 0.55, y, z), Vector3(x + 0.55, y + 2.15, z + 0.12), accent)
	for sx in [-0.27, 0.27]:
		b.box_mm(solid, Vector3(x + sx - 0.18, y + 0.2, z + 0.1), Vector3(x + sx + 0.18, y + 0.95, z + 0.14), accent.lightened(0.15))
		b.box_mm(Mats.get_mat("window_lit"), Vector3(x + sx - 0.18, y + 1.15, z + 0.1), Vector3(x + sx + 0.18, y + 1.9, z + 0.14), Color("#ffdf9a"))
	for s in 3:
		if z == 0.0:
			b.box_mm(Mats.get_mat("stone"), Vector3(x - 0.9, FOOT, s * 0.3), Vector3(x + 0.9, y - s * y / 3.0, s * 0.3 + 0.32), Color("#d6cdbd"), 63 - 8)


## A striped awning over a ground-floor window.
func _awning(b: MeshBuilder, x: float, y: float, w: float) -> void:
	for i in 6:
		var x0 := x - w * 0.5 + w * i / 6.0
		var x1 := x0 + w / 6.0
		var col := accent if i % 2 == 0 else Color("#fbf6ea")
		b.quad(Mats.get_mat("cloth"), Vector3(x0, y - 0.45, 1.0), Vector3(x1, y - 0.45, 1.0), Vector3(x1, y, 0.03), Vector3(x0, y, 0.03), col)
		b.quad(Mats.get_mat("cloth"), Vector3(x0, y - 0.62, 1.0), Vector3(x1, y - 0.62, 1.0), Vector3(x1, y - 0.45, 1.0), Vector3(x0, y - 0.45, 1.0), col)


func _chimney(b: MeshBuilder, p: Vector3, h: float) -> void:
	b.box_mm(Mats.get_mat("plaster"), p + Vector3(-0.42, 0, -0.42), p + Vector3(0.42, h, 0.42), wall_color.lightened(0.25))
	b.box_mm(Mats.get_mat("stone"), p + Vector3(-0.52, h, -0.52), p + Vector3(0.52, h + 0.15, 0.52), Color("#cfc6b6"))
	for s in [-0.2, 0.2]:
		b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), p + Vector3(s, h + 0.15, 0)), 0.13, 0.1, 0.4, 8, Color("#c46a48"))
	_boxes.append(AABB(p + Vector3(-0.5, 0, -0.5), Vector3(1.0, h + 0.5, 1.0)))


func _build_far(b: MeshBuilder) -> void:
	var solid := Mats.get_mat("solid")
	for a: AABB in _boxes:
		b.box_mm(solid, a.position, a.end, wall_color if kind != "chapel" else Color("#fffaf0"), 63 - 8)
	if kind == "gable":
		b.gable_roof(solid, Transform3D(Basis(), Vector3(0, 7.6, -DEPTH * 0.5)), width, DEPTH, width * 0.42, 0.4, 0.18, roof_color)
	elif kind == "arcade":
		b.pyramid(solid, Transform3D(Basis(), Vector3(0, 7.28, -DEPTH * 0.5)), Vector2(width + 0.9, DEPTH + 0.9), 2.5, roof_color)
	elif kind == "chapel":
		b.sphere(solid, Vector3(0, 6.0, -DEPTH * 0.55), Vector3(2.8, 2.5, 2.8), 6, 12, Color("#3f86c8"))


func _build_colliders() -> void:
	for a: AABB in _boxes:
		add_box("wall", a.get_center(), a.size)
	if kind == "gable":
		var hw := width * 0.5
		var rise := width * 0.42 + 0.15
		add_convex("wall", PackedVector3Array([Vector3(-hw - 0.4, 7.45, 0.3), Vector3(hw + 0.4, 7.45, 0.3), Vector3(0, 7.6 + rise, 0.3),
			Vector3(-hw - 0.4, 7.45, -DEPTH - 0.3), Vector3(hw + 0.4, 7.45, -DEPTH - 0.3), Vector3(0, 7.6 + rise, -DEPTH - 0.3)]))


## A shared window model on the wall, with shutters and now and then a flower box.
func _window(x: float, y: float, z: float, yaw := 0.0, shutters := true, flowers := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
	inst("window", xf * Transform3D(Basis(), Vector3(0, 0, 0.02)))
	if shutters:
		for s in [-0.76, 0.76]:
			inst("shutter", xf * Transform3D(Basis(), Vector3(s, 0, 0.06)), accent)
	if flowers:
		inst("flowerbox", xf * Transform3D(Basis(), Vector3(0, -0.95, 0.14)))


func _after_build() -> void:
	var hw := width * 0.5
	match kind:
		"gable":
			_window(hw * 0.42, 1.95, 0.0, 0.0, false)
			for x in [-hw * 0.45, hw * 0.45]:
				_window(x, 5.4, 0.0, 0.0, true, true)
			for s in [-1.0, 1.0]:
				for z in [-2.4, -5.6]:
					_window(s * hw, 5.4, z, s * PI * 0.5)
		"terrace":
			_window(-hw * 0.45, 1.9, 0.0, 0.0, true, true)
			var ux := hw * 0.55 if seed_value % 2 == 0 else -hw * 0.55
			_window(ux, 5.3, -1.6, 0.0, true)
			for s in [-1.0, 1.0]:
				_window(s * hw, 1.95, -5.2, s * PI * 0.5)
		"arcade":
			for x in [-hw * 0.62, 0.0, hw * 0.62]:
				_window(x, 5.35, -1.7)
			for x in [-hw * 0.6, hw * 0.6]:
				_window(x, 1.95, -1.7, 0.0, false)
			for s in [-1.0, 1.0]:
				_window(s * hw, 5.35, -4.8, s * PI * 0.5)
		"chapel":
			for s in [-1.0, 1.0]:
				for z in [-2.4, -5.6]:
					_window(s * hw, 2.5, z, s * PI * 0.5, false)
	for x in [-hw * 0.5, hw * 0.5]:
		_window(x, 1.95, -DEPTH, PI, false)
	# Bushes and flowers along the front.
	var g := RandomNumberGenerator.new()
	g.seed = seed_value * 17 + 3
	for i in 5:
		var x := lerpf(-hw, hw, i / 4.0) + g.randf_range(-0.3, 0.3)
		var s := g.randf_range(0.6, 1.0)
		if absf(x) < 1.6 or (kind == "gable" and absf(x + hw * 0.42) < 1.4) or (kind == "terrace" and absf(x - hw * 0.35) < 1.4):
			continue
		inst("bush", Transform3D(Basis(Vector3.UP, g.randf() * TAU).scaled(Vector3(s, s * 0.85, s)), Vector3(x, 0, 0.75)), Color(TownBuilder.GREENS[g.randi() % 5]) if i % 2 == 0 else Mats.pick(g, Mats.FLOWER_COLORS))
