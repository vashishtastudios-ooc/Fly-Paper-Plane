class_name PropMeshes
extends RefCounted
## Procedural meshes for small repeated props that are drawn with MultiMeshInstance3D.
## To swap in a real model, save a scene at res://props/overrides/<kind>.tscn containing a
## MeshInstance3D; its mesh is used instead (sized to match: see the comments below).

static var _cache := {}


static func get_mesh(kind: String) -> Mesh:
	if _cache.has(kind):
		return _cache[kind]
	var mesh: Mesh = _override(kind)
	if mesh == null:
		mesh = _build(kind)
	_cache[kind] = mesh
	return mesh


## One leaf card: all four corners sit at `p`; the shader spreads them out to face the camera
## (see foliage_painterly.gdshader). `n` = the way the card is lit.
static func _leaf_card(st: SurfaceTool, p: Vector3, n: Vector3, size: float, spin: float, tint: Color) -> void:
	for c in [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]:
		st.set_normal(n)
		st.set_color(tint)
		st.set_uv(c)
		st.set_uv2(Vector2(size, spin))
		st.add_vertex(p)


## Painterly foliage: dark cores plus many leaf cards over a few round lobes ([center, radius]).
## Each card is lit partly by its lobe and partly by the whole clump, and the ones low down and
## deep inside are darker, so the clump reads as a full, fluffy crown.
static func _leafy_clump(lobes: Array, flatten: float, cards: int, card_size: float, seed_value: int, center := Vector3.ZERO) -> ArrayMesh:
	var b := MeshBuilder.new()
	var total := 0.0
	for l in lobes:
		b.sphere(Mats.get_mat("foliage"), center + l[0], Vector3(l[1], l[1] * flatten, l[1]) * 0.8, 6, 9, Color(0.5, 0.56, 0.5))
		total += l[1] * l[1]
	var mesh := b.build()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(Mats.get_mat("leaf_cards"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var golden := PI * (3.0 - sqrt(5.0))
	for l in lobes:
		var n := int(round(cards * l[1] * l[1] / total))
		for i in n:
			var y := 1.0 - 1.75 * (i + 0.5) / n
			var a := golden * i + rng.randf_range(-0.3, 0.3)
			var r := sqrt(maxf(1.0 - y * y, 0.0))
			var d := Vector3(cos(a) * r, y, sin(a) * r)
			var p: Vector3 = center + l[0] + Vector3(d.x, d.y * flatten, d.z) * float(l[1]) * rng.randf_range(0.84, 1.0)
			# Skip leaves buried inside another lobe.
			var hidden := false
			for o in lobes:
				if o != l and (p - center - o[0]).length() < float(o[1]) * 0.72:
					hidden = true
			if hidden:
				continue
			var whole := (p - center).normalized()
			var up := clampf(d.y * 0.5 + 0.5, 0.0, 1.0)
			var tone := lerpf(0.7, 1.08, up) * rng.randf_range(0.93, 1.05)
			var warm := rng.randf_range(-0.03, 0.05)
			_leaf_card(st, p, (d * 0.6 + whole * 0.4).normalized(), card_size * rng.randf_range(0.82, 1.2), rng.randf() * TAU,
				Color(tone * (1.0 + warm), tone, tone * (1.0 - warm)))
	st.commit(mesh)
	mesh.custom_aabb = mesh.get_aabb().grow(card_size * 0.6)
	return mesh


## Painterly hedge: a 1 m section (along X, 0.9 tall, 0.8 deep) of leaf cards round a dark core,
## matching the leafy trees. Long hedges are laid as several sections (Batcher).
static func _leafy_hedge() -> ArrayMesh:
	var b := MeshBuilder.new()
	b.box(Mats.get_mat("foliage"), Transform3D(Basis(), Vector3(0, 0.38, 0)), Vector3(1.0, 0.76, 0.6), Color(0.5, 0.56, 0.5), 63 - 8 - 1 - 2)
	var mesh := b.build()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(Mats.get_mat("leaf_cards"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for ix in 5:
		var x := -0.4 + ix * 0.2
		# Round the section: up the front, over the top and down the back.
		for ia in 8:
			var a := lerpf(-PI * 0.62, PI * 0.62, ia / 7.0)
			var d := Vector3(0, cos(a), sin(a))
			var p := Vector3(x + rng.randf_range(-0.08, 0.08), 0.42 + signf(d.y) * pow(absf(d.y), 0.6) * 0.38, signf(d.z) * pow(absf(d.z), 0.6) * 0.32)
			p.y = maxf(p.y, 0.14)
			var tone := lerpf(0.68, 1.06, clampf(p.y / 0.8, 0.0, 1.0)) * rng.randf_range(0.93, 1.05)
			_leaf_card(st, p, d, rng.randf_range(0.3, 0.42), rng.randf() * TAU, Color(tone, tone, tone))
	st.commit(mesh)
	mesh.custom_aabb = mesh.get_aabb().grow(0.25)
	return mesh


static func _override(kind: String) -> Mesh:
	var path := "res://props/overrides/%s.tscn" % kind
	if not ResourceLoader.exists(path):
		return null
	var inst := (load(path) as PackedScene).instantiate()
	var found: Mesh = null
	var stack: Array[Node] = [inst]
	while not stack.is_empty() and found == null:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			found = n.mesh
		stack.append_array(n.get_children())
	inst.free()
	return found


static func _build(kind: String) -> Mesh:
	var b := MeshBuilder.new()
	var white := Color.WHITE
	match kind:
		"picket":
			# 0.09 wide, 0.95 tall, pointed top, base at origin.
			var m := Mats.get_mat("solid")
			b.box(m, Transform3D(Basis(), Vector3(0, 0.42, 0)), Vector3(0.09, 0.84, 0.025), white)
			var t := 0.0125
			b.poly(m, PackedVector3Array([Vector3(-0.045, 0.84, t), Vector3(0.045, 0.84, t), Vector3(0, 0.95, t)]), white)
			b.poly(m, PackedVector3Array([Vector3(0.045, 0.84, -t), Vector3(-0.045, 0.84, -t), Vector3(0, 0.95, -t)]), white)
			b.quad(m, Vector3(0.045, 0.84, t), Vector3(0.045, 0.84, -t), Vector3(0, 0.95, -t), Vector3(0, 0.95, t), white)
			b.quad(m, Vector3(-0.045, 0.84, -t), Vector3(-0.045, 0.84, t), Vector3(0, 0.95, t), Vector3(0, 0.95, -t), white)
		"flower" when Settings.is_mobile:
			var fm3 := Mats.get_mat("foliage")
			b.sphere(fm3, Vector3(0, 0.1, 0), Vector3(0.08, 0.06, 0.08), 3, 5, white)
		"flower":
			# A small blossom clump, ~0.14 m, base at origin. Tinted by instance color.
			var fm := Mats.get_mat("foliage")
			b.sphere(fm, Vector3(0, 0.1, 0), Vector3(0.07, 0.05, 0.07), 3, 6, white)
			b.sphere(fm, Vector3(0.06, 0.08, 0.03), Vector3(0.05, 0.04, 0.05), 3, 5, white)
			b.sphere(fm, Vector3(-0.05, 0.07, -0.04), Vector3(0.05, 0.04, 0.05), 3, 5, white)
		"bush" when Mats.painterly:
			return _leafy_clump([[Vector3(0, 0, 0), 0.4], [Vector3(0.24, -0.08, 0.1), 0.27], [Vector3(-0.22, -0.09, -0.12), 0.26]], 0.85, 46, 0.34, 11, Vector3(0, 0.4, 0))
		"bush":
			# Unit bush ~1 m wide, base at origin.
			var bm := Mats.get_mat("foliage")
			b.sphere(bm, Vector3(0, 0.42, 0), Vector3(0.5, 0.42, 0.5), 5, 8, white)
			b.sphere(bm, Vector3(0.28, 0.32, 0.12), Vector3(0.32, 0.3, 0.32), 4, 7, white)
			b.sphere(bm, Vector3(-0.25, 0.3, -0.15), Vector3(0.3, 0.28, 0.3), 4, 7, white)
		"hedge" when Mats.painterly:
			return _leafy_hedge()
		"hedge":
			# 1 m long hedge segment along X, 0.8 wide, 1 m tall. Scale per instance.
			var hm := Mats.get_mat("foliage")
			b.box(hm, Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(1.0, 0.9, 0.8), white)
			for i in 3:
				b.sphere(hm, Vector3(-0.33 + i * 0.33, 0.88, 0), Vector3(0.24, 0.16, 0.42), 3, 6, white)
		"canopy_shadow":
			# Shadow stand-in for the painterly leafy canopy: kept inside the leafy core so the
			# leaves themselves stay lit, while the ground still gets a round tree shadow.
			b.sphere(Mats.get_mat("solid"), Vector3.ZERO, Vector3(0.74, 0.68, 0.74), 5, 8, white)
		"hedge_shadow":
			b.box(Mats.get_mat("solid"), Transform3D(Basis(), Vector3(0, 0.36, 0)), Vector3(1.0, 0.7, 0.56), white)
		"bush_shadow":
			b.sphere(Mats.get_mat("solid"), Vector3(0, 0.38, 0), Vector3(0.38, 0.32, 0.38), 4, 7, white)
		"canopy" when Mats.painterly:
			return _leafy_clump([[Vector3(0, 0.02, 0), 0.74], [Vector3(0.42, 0.24, 0.22), 0.46], [Vector3(-0.4, 0.2, -0.26), 0.48],
				[Vector3(0.06, 0.5, -0.12), 0.42], [Vector3(0.08, -0.2, -0.46), 0.42], [Vector3(-0.2, -0.16, 0.46), 0.42]], 0.92, 190, 0.5, 7)
		"canopy" when Settings.is_mobile:
			# Phones: the same lumpy canopy with fewer facets.
			var cm2 := Mats.get_mat("foliage")
			b.sphere(cm2, Vector3(0, 0, 0), Vector3(1.0, 0.92, 1.0), 5, 8, white)
			b.sphere(cm2, Vector3(0.45, 0.35, 0.25), Vector3(0.6, 0.55, 0.6), 3, 6, white)
			b.sphere(cm2, Vector3(-0.42, 0.28, -0.3), Vector3(0.62, 0.55, 0.62), 3, 6, white)
		"canopy":
			# Round stylized canopy, radius ~1, centered at origin. Scale per instance.
			var cm := Mats.get_mat("foliage")
			b.sphere(cm, Vector3(0, 0, 0), Vector3(0.94, 0.86, 0.94), 10, 16, white)
			b.sphere(cm, Vector3(0.45, 0.32, 0.25), Vector3(0.6, 0.55, 0.6), 9, 14, white)
			b.sphere(cm, Vector3(-0.42, 0.26, -0.3), Vector3(0.62, 0.55, 0.62), 9, 14, white)
			b.sphere(cm, Vector3(0.05, -0.25, -0.5), Vector3(0.6, 0.5, 0.6), 9, 14, white)
			b.sphere(cm, Vector3(-0.3, -0.18, 0.46), Vector3(0.58, 0.5, 0.58), 9, 14, white)
			b.sphere(cm, Vector3(0.05, 0.55, -0.08), Vector3(0.55, 0.45, 0.55), 9, 14, white)
		"conifer":
			var km := Mats.get_mat("foliage")
			# Five tiers of drooping boughs with ragged tips, darker underneath.
			for tier in 5:
				var f := tier / 4.0
				var rad := lerpf(1.0, 0.36, f)
				var y0 := lerpf(-1.0, 0.72, f)
				var y1 := y0 + lerpf(0.95, 0.8, f)
				var n := 18
				var top := Vector3(0, y1, 0)
				for k in n:
					var a0 := TAU * k / n + tier * 0.4
					var a1 := TAU * (k + 1) / n + tier * 0.4
					var r0 := rad * (1.0 if k % 2 == 0 else 0.76)
					var r1 := rad * (1.0 if (k + 1) % 2 == 0 else 0.76)
					var p0 := Vector3(sin(a0) * r0, y0 + (0.0 if k % 2 == 0 else 0.13), cos(a0) * r0)
					var p1 := Vector3(sin(a1) * r1, y0 + (0.0 if (k + 1) % 2 == 0 else 0.13), cos(a1) * r1)
					var lift := Vector3(0, rad * 0.75, 0)
					var tone := lerpf(0.86, 1.08, f) * (1.0 if k % 2 == 0 else 0.93)
					b.tri_n(km, top, p0, p1, Vector3(0, 1, 0), (p0 - Vector3(0, y0, 0) + lift).normalized(), (p1 - Vector3(0, y0, 0) + lift).normalized(), Color(tone, tone, tone))
					b.tri_n(km, Vector3(0, y0 + 0.3, 0), p1, p0, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Color(0.5, 0.55, 0.52))
		"snow_fir":
			# A fir laden with snow, about 7.4 m tall and 4 m wide, base at origin.
			var sn := Mats.get_mat("solid")
			b.cylinder(Mats.get_mat("wood"), Transform3D(), 0.26, 0.2, 1.4, 6, Color("#6f5444"), false, true)
			for tier in 5:
				var f := tier / 4.0
				var rad := lerpf(2.0, 0.72, f)
				var y0 := lerpf(0.9, 5.2, f)
				var y1 := y0 + lerpf(2.3, 2.1, f)
				var n := 14
				var tip := Vector3(0, y1, 0)
				for k in n:
					var p := []
					var q := []
					var nr := []
					for e: int in [k, k + 1]:
						var a := TAU * e / n + tier * 0.5
						var out: float = rad * (1.0 if e % 2 == 0 else 0.78)
						var d := Vector3(sin(a), 0, cos(a))
						p.append(d * out + Vector3(0, y0 + (0.0 if e % 2 == 0 else 0.22), 0))
						# Snow lies on the top two thirds of each bough, its edge scalloped.
						var sf := 0.93 if e % 2 == 0 else 0.8
						q.append(tip.lerp(p[-1], sf) + Vector3(0, 0.09, 0))
						nr.append((d + Vector3(0, 0.8, 0)).normalized())
					var green := Color("#3f6f52") if k % 2 == 0 else Color("#35614a")
					b.tri_n(sn, tip + Vector3(0, 0.07, 0), q[0], q[1], Vector3.UP, nr[0], nr[1], Color("#e3ebf6") if k % 2 == 0 else Color("#d3deee"))
					b.tri_n(sn, tip.lerp(p[0], 0.5), p[0], p[1], nr[0], nr[0], nr[1], green)
					b.tri_n(sn, tip.lerp(p[0], 0.5), p[1], tip.lerp(p[1], 0.5), nr[0], nr[1], nr[1], green)
					b.tri_n(sn, Vector3(0, y0 + 0.5, 0), p[1], p[0], Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Color("#1f3d30"))
		"trunk":
			# Height 1 (scale Y per instance), base at origin.
			b.cylinder(Mats.get_mat("wood"), Transform3D(), 0.17, 0.12, 1.0, 6, Color("#8a6a52"), false, true)
		"window":
			# 1.0 x 1.4 window centered at origin, facing +Z, 0.12 deep frame.
			var fr := Mats.get_mat("solid")
			var trim := Mats.TRIM
			var pane := Mats.get_mat("window_pane")
			var pz := 0.004
			b.tri(pane, Vector3(-0.46, -0.66, pz), Vector3(0.46, -0.66, pz), Vector3(0.46, 0.66, pz), Color.WHITE, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			b.tri(pane, Vector3(-0.46, -0.66, pz), Vector3(0.46, 0.66, pz), Vector3(-0.46, 0.66, pz), Color.WHITE, Vector2(0, 1), Vector2(1, 0), Vector2(0, 0))
			b.box(fr, Transform3D(Basis(), Vector3(0, 0.68, 0.03)), Vector3(1.08, 0.08, 0.12), trim)
			b.box(fr, Transform3D(Basis(), Vector3(0, 0.75, 0.05)), Vector3(1.24, 0.07, 0.18), trim)
			b.box(fr, Transform3D(Basis(), Vector3(0, -0.7, 0.05)), Vector3(1.2, 0.08, 0.18), trim)
			b.box(fr, Transform3D(Basis(), Vector3(-0.5, 0, 0.03)), Vector3(0.08, 1.4, 0.12), trim)
			b.box(fr, Transform3D(Basis(), Vector3(0.5, 0, 0.03)), Vector3(0.08, 1.4, 0.12), trim)
			b.box(fr, Transform3D(Basis(), Vector3(0, 0.02, 0.01)), Vector3(0.9, 0.05, 0.05), trim)
			b.box(fr, Transform3D(Basis(), Vector3(0, 0.02, 0.01)), Vector3(0.05, 1.3, 0.05), trim)
		"shutter":
			# 0.42 x 1.4 louvered shutter centered at origin, facing +Z. Tinted per instance.
			var sm := Mats.get_mat("solid")
			b.box(sm, Transform3D(), Vector3(0.42, 1.4, 0.04), white)
			for i in 7:
				b.box(sm, Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, -0.55 + i * 0.18, 0.03)), Vector3(0.34, 0.1, 0.015), white.darkened(0.12))
		"flowerbox":
			# 1.1 m box with blossoms, origin at the box bottom center, facing +Z.
			var wm := Mats.get_mat("wood")
			var fm2 := Mats.get_mat("foliage")
			b.box(wm, Transform3D(Basis(), Vector3(0, 0.1, 0)), Vector3(1.1, 0.2, 0.24), Color("#9c6b4a"))
			var rng := RandomNumberGenerator.new()
			rng.seed = 99
			b.box(fm2, Transform3D(Basis(), Vector3(0, 0.22, 0)), Vector3(1.0, 0.08, 0.18), Color("#5f8f45"))
			for i in 7:
				var c := Mats.pick(rng, Mats.FLOWER_COLORS)
				b.sphere(fm2, Vector3(-0.45 + i * 0.15, 0.3 + rng.randf() * 0.05, rng.randf_range(-0.05, 0.05)), Vector3(0.08, 0.07, 0.08), 3, 5, c)
		"grass":
			# A tuft of grass blades, ~0.45 m tall, darker at the base, tinted per instance.
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			# Two bends per blade; the bottom is close to the lawn's own green, so tufts melt into it.
			for i in 11:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.0, 0.16)
				var base := Vector3(cos(a) * r, 0, sin(a) * r)
				var out := Vector3(cos(a + rng.randf_range(-0.8, 0.8)), 0, sin(a + rng.randf_range(-0.8, 0.8)))
				var h := rng.randf_range(0.16, 0.36)
				var lean := out * h * rng.randf_range(0.2, 0.6)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.017
				var mid := base + lean * 0.35 + Vector3(0, h * 0.62, 0)
				var tip := base + lean + Vector3(0, h, 0)
				var c0 := Color(0.5, 0.62, 0.4)
				var c1 := Color(0.8, 0.9, 0.62)
				var c2 := Color(1.02, 1.06, 0.8)
				for v in [[base - side, c0], [mid - side * 0.8, c1], [base + side, c0], [base + side, c0], [mid - side * 0.8, c1], [mid + side * 0.8, c1],
						[mid - side * 0.8, c1], [tip, c2], [mid + side * 0.8, c1]]:
					st.set_color(v[1])
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
			var gm := st.commit()
			gm.surface_set_material(0, Mats.get_mat("grass_wind"))
			return gm
		"bunting_flag":
			# Triangle pennant 0.32 wide, hanging 0.4 down from the origin, in the XY plane.
			var cl := Mats.get_mat("cloth")
			b.poly(cl, PackedVector3Array([Vector3(-0.16, 0, 0), Vector3(0, -0.4, 0), Vector3(0.16, 0, 0)]), white)
		"shirt":
			# Laundry item ~0.6 wide, hanging down from the origin.
			var cl2 := Mats.get_mat("cloth")
			b.poly(cl2, PackedVector3Array([Vector3(-0.3, 0, 0), Vector3(-0.3, -0.18, 0), Vector3(-0.2, -0.2, 0), Vector3(-0.2, -0.62, 0),
				Vector3(0.2, -0.62, 0), Vector3(0.2, -0.2, 0), Vector3(0.3, -0.18, 0), Vector3(0.3, 0, 0)]), white)
		"sheet":
			var cl3 := Mats.get_mat("cloth")
			b.quad(cl3, Vector3(-0.6, -0.9, 0), Vector3(0.6, -0.9, 0), Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), white)
		"lamp":
			# Street lamp, 3.8 m tall, base at origin.
			var mm := Mats.get_mat("metal")
			var dark := Color("#2f3d36")
			b.cylinder(mm, Transform3D(), 0.14, 0.09, 0.5, 8, dark)
			b.cylinder(mm, Transform3D(Basis(), Vector3(0, 0.5, 0)), 0.06, 0.05, 3.0, 6, dark)
			b.cylinder(mm, Transform3D(Basis(), Vector3(0, 3.45, 0)), 0.12, 0.22, 0.12, 6, dark)
			b.cylinder(Mats.get_mat("window_lit"), Transform3D(Basis(), Vector3(0, 3.5, 0)), 0.15, 0.2, 0.38, 6, Color("#fff1c9"))
			b.cylinder(mm, Transform3D(Basis(), Vector3(0, 3.88, 0)), 0.26, 0.02, 0.22, 6, dark)
		"mailbox":
			var wm2 := Mats.get_mat("wood")
			var mb := Mats.get_mat("metal")
			b.box(wm2, Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(0.1, 1.0, 0.1), Color("#e8e0d0"))
			b.box(mb, Transform3D(Basis(), Vector3(0, 1.12, 0)), Vector3(0.24, 0.24, 0.48), Color("#c8423b"))
			b.cylinder(mb, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.24, -0.24)), 0.12, 0.12, 0.48, 8, Color("#c8423b"), true)
			b.box(mb, Transform3D(Basis(), Vector3(0.14, 1.26, 0.1)), Vector3(0.02, 0.2, 0.06), Color("#f2d58f"))
		"bench":
			var bw := Mats.get_mat("wood")
			var bmet := Mats.get_mat("metal")
			var iron := Color("#2f3d36")
			for x in [-0.75, 0.75]:
				b.box(bmet, Transform3D(Basis(), Vector3(x, 0.22, 0)), Vector3(0.06, 0.44, 0.45), iron)
				b.box(bmet, Transform3D(Basis(), Vector3(x, 0.65, -0.2)), Vector3(0.06, 0.5, 0.06), iron)
			for i in 3:
				b.box(bw, Transform3D(Basis(), Vector3(0, 0.46, -0.15 + i * 0.15)), Vector3(1.7, 0.04, 0.12), Color("#b07a4f"))
			for i in 2:
				b.box(bw, Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 0.65 + i * 0.16, -0.22)), Vector3(1.7, 0.1, 0.03), Color("#b07a4f"))
		"reed":
			var rm := Mats.get_mat("cloth")
			for i in 7:
				var a := TAU * i / 7.0
				var base := Vector3(cos(a), 0, sin(a)) * 0.12
				var tip := base * 2.5 + Vector3(0, 1.1 + 0.3 * sin(i * 2.1), 0)
				b.poly(rm, PackedVector3Array([base + Vector3(-0.02, 0, 0), base + Vector3(0.02, 0, 0), tip]), white)
				if i % 2 == 0:
					b.cylinder(Mats.get_mat("solid"), Transform3D(Basis(), tip - Vector3(0, 0.25, 0)), 0.03, 0.03, 0.2, 5, Color("#7a5236"), true)
		"rock":
			b.sphere(Mats.get_mat("stone"), Vector3(0, 0.25, 0), Vector3(0.6, 0.4, 0.5), 3, 6, white)
		"cobble_post":
			b.cylinder(Mats.get_mat("stone"), Transform3D(), 0.12, 0.1, 0.8, 8, Color("#d8d0c0"))
		_:
			b.box(Mats.get_mat("solid"), Transform3D(), Vector3.ONE * 0.3, Color.MAGENTA)
	return b.build()
