class_name GardenBits
extends RefCounted
## Small things people leave in their front gardens on Linden Lane: a bird bath, a wheelbarrow of
## flowers, a kennel, a toy wagon and ball, a picnic table, raised beds, a leaf pile and rake.
## Each has a simple collider. Placed with its own random numbers, so the rest of the town keeps
## its layout, and only where no flight route passes.

const KINDS := ["bath", "barrow", "kennel", "wagon", "table", "beds", "leaves", "bike"]
## Half size (x, z) and height of each, for the collider and the route check.
const SIZES := {"bath": Vector3(0.4, 1.0, 0.4), "barrow": Vector3(0.45, 0.75, 0.8), "kennel": Vector3(0.6, 1.15, 0.7), "wagon": Vector3(0.7, 0.5, 0.45),
	"table": Vector3(1.0, 0.78, 0.9), "beds": Vector3(1.1, 0.4, 0.55), "leaves": Vector3(0.7, 0.45, 0.7), "bike": Vector3(0.75, 0.85, 0.25)}


static func build(town: TownBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var builders := {}
	var k := 0
	for slot in town._house_slots():
		var side: float = slot.side
		for n in 2:
			var kind: String = KINDS[k % KINDS.size()]
			k += 3 if n == 0 else 2
			for tries in 6:
				var p := Vector3(side * rng.randf_range(10.4, 14.0), 0.0, float(slot.z) + (rng.randf_range(1.2, 5.4) if n == 0 else rng.randf_range(-5.4, -1.2)) * (1.0 if side > 0 else 1.0))
				var s: Vector3 = SIZES[kind]
				if _taken(town, p, maxf(s.x, s.z) + 0.3, s.y):
					continue
				var chunk := int(floor(p.z / 80.0))
				if not builders.has(chunk):
					builders[chunk] = MeshBuilder.new()
				var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5) + (PI * 0.5 if side < 0 else -PI * 0.5)), p)
				_make(builders[chunk], town, kind, xf, rng)
				town._static_box("wall", p + Vector3(0, s.y * 0.5, 0), Vector3(s.x * 2.0, s.y, s.z * 2.0) * 0.9, xf.basis.get_euler().y)
				break
	for c in builders:
		var mi: MeshInstance3D = builders[c].build_instance("GardenBits_%d" % c, true)
		mi.visibility_range_end = 130.0
		town.add_child(mi)


static func _taken(town: TownBuilder, p: Vector3, r: float, top: float) -> bool:
	if town._blocks_route(p, top, r) or town._blocks_late(p, top, r):
		return true
	for t in town.trees:
		if Vector2(t.pos.x - p.x, t.pos.z - p.z).length() < r + 0.6:
			return true
	# The front paths and the friend's mat by the bus stop.
	for slot in town._house_slots():
		if signf(slot.side) == signf(p.x) and absf(p.z - (float(slot.z) + 2.6)) < r + 0.8:
			return true
	return Vector2(p.x - 12.5, p.z + 78.0).length() < 5.0


static func _make(b: MeshBuilder, town: TownBuilder, kind: String, xf: Transform3D, rng: RandomNumberGenerator) -> void:
	var solid := Mats.get_mat("solid")
	var wood := Mats.get_mat("wood")
	var stone := Mats.get_mat("stone")
	var metal := Mats.get_mat("metal")
	var leaf := Mats.get_mat("foliage")
	var bx := func(m: Material, c: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> void:
		b.box(m, xf * Transform3D(Basis.from_euler(rot), c), s, col)
	var cy := func(m: Material, c: Vector3, r0: float, r1: float, h: float, col: Color, rot := Vector3.ZERO, n := 12) -> void:
		b.cylinder(m, xf * Transform3D(Basis.from_euler(rot), c), r0, r1, h, n, col, true, true)
	match kind:
		"bath":
			var col := Color("#d9d2c4")
			cy.call(stone, Vector3.ZERO, 0.26, 0.2, 0.1, col)
			cy.call(stone, Vector3(0, 0.1, 0), 0.12, 0.09, 0.62, col)
			cy.call(stone, Vector3(0, 0.72, 0), 0.14, 0.4, 0.16, col, Vector3.ZERO, 16)
			b.cylinder(Mats.get_mat("glass"), xf * Transform3D(Basis(), Vector3(0, 0.87, 0)), 0.34, 0.34, 0.015, 16, Color("#8fc6dc"), true)
			b.sphere(solid, xf * Vector3(0.36, 0.96, 0), Vector3(0.05, 0.05, 0.07), 5, 8, Color("#4f7fb5"))
			b.sphere(solid, xf * Vector3(0.36, 1.02, 0.05), Vector3(0.035, 0.035, 0.035), 4, 7, Color("#4f7fb5"))
		"barrow":
			var red := Color("#4f8a5b")
			for sx in [-1.0, 1.0]:
				bx.call(wood, Vector3(sx * 0.24, 0.42, 0.15), Vector3(0.05, 0.05, 1.5), Color("#a5754c"), Vector3(-0.12, 0, 0))
				bx.call(wood, Vector3(sx * 0.24, 0.2, 0.32), Vector3(0.05, 0.4, 0.05), Color("#a5754c"))
			b.loft(metal, [MeshBuilder.ring(Vector3(0, 0.38, -0.12), 0.22, 0.3, 16, 4.0), MeshBuilder.ring(Vector3(0, 0.66, -0.12), 0.36, 0.46, 16, 4.0)], red, [], true, xf)
			cy.call(solid, Vector3(-0.05, 0.17, -0.62), 0.17, 0.17, 0.1, Color("#2c2a2c"), Vector3(0, 0, -PI * 0.5))
			for i in 9:
				b.sphere(leaf, xf * Vector3(rng.randf_range(-0.24, 0.24), 0.7 + rng.randf() * 0.1, -0.12 + rng.randf_range(-0.32, 0.32)), Vector3(0.12, 0.1, 0.12), 4, 7, Color("#5f8f45") if i % 3 == 0 else Mats.pick(rng, Mats.FLOWER_COLORS))
		"kennel":
			var wall := Color("#e6b45a")
			bx.call(wood, Vector3(0, 0.38, 0), Vector3(0.9, 0.76, 1.1), wall)
			b.gable_wall(wood, xf * Transform3D(Basis(), Vector3(0, 0.76, 0)), 0.9, 0.34, 0.55, 1.0, wall)
			b.gable_wall(wood, xf * Transform3D(Basis(), Vector3(0, 0.76, 0)), 0.9, 0.34, -0.55, -1.0, wall)
			b.gable_roof(Mats.get_mat("shingle"), xf * Transform3D(Basis(), Vector3(0, 0.76, 0)), 0.9, 1.1, 0.34, 0.12, 0.05, Color("#b8503c"))
			bx.call(solid, Vector3(0, 0.28, 0.552), Vector3(0.4, 0.5, 0.01), Color("#2f221c"))
			cy.call(solid, Vector3(0, 0.52, 0.546), 0.2, 0.2, 0.012, Color("#2f221c"), Vector3(PI * 0.5, 0, 0))
			cy.call(metal, Vector3(0.62, 0.0, 0.62), 0.15, 0.12, 0.09, Color("#4f7fb5"))
		"wagon":
			bx.call(metal, Vector3(0, 0.3, 0), Vector3(0.95, 0.06, 0.5), Color("#d9402f"))
			for sx in [-1.0, 1.0]:
				bx.call(metal, Vector3(sx * 0.46, 0.4, 0), Vector3(0.03, 0.18, 0.5), Color("#d9402f"))
				bx.call(metal, Vector3(0, 0.4, sx * 0.24), Vector3(0.95, 0.18, 0.03), Color("#d9402f"))
				for sz in [-1.0, 1.0]:
					cy.call(solid, Vector3(sx * 0.32, 0.13, sz * 0.27 - 0.03), 0.13, 0.13, 0.06, Color("#2c2a2c"), Vector3(PI * 0.5, 0, 0))
			bx.call(metal, Vector3(0.66, 0.46, 0), Vector3(0.5, 0.03, 0.03), Color("#e9e4da"), Vector3(0, 0, 0.75))
			b.sphere(solid, xf * Vector3(-0.15, 0.5, 0.02), Vector3(0.17, 0.17, 0.17), 8, 12, Color("#f4c94f"))
			b.sphere(solid, xf * Vector3(0.2, 0.43, -0.05), Vector3(0.1, 0.1, 0.1), 6, 10, Color("#4f9fb5"))
			b.sphere(solid, xf * Vector3(-0.85, 0.16, 0.5), Vector3(0.16, 0.16, 0.16), 8, 12, Color("#e8546a"))
		"table":
			var wc := Color("#b98457")
			for i in 4:
				bx.call(wood, Vector3(0, 0.74, -0.3 + i * 0.2), Vector3(1.7, 0.05, 0.18), wc)
			for sz in [-1.0, 1.0]:
				bx.call(wood, Vector3(0, 0.44, sz * 0.72), Vector3(1.7, 0.05, 0.26), wc)
				for sx in [-1.0, 1.0]:
					bx.call(wood, Vector3(sx * 0.6, 0.37, sz * 0.42), Vector3(0.07, 0.86, 0.09), wc.darkened(0.15), Vector3(-sz * 0.5, 0, 0))
			bx.call(Mats.get_mat("blanket"), Vector3(0.1, 0.772, 0), Vector3(0.7, 0.012, 0.86), Color.WHITE)
			cy.call(solid, Vector3(0.2, 0.775, 0.1), 0.07, 0.09, 0.2, Color("#f5e3c0"))
			b.sphere(solid, xf * Vector3(-0.05, 0.83, -0.1), Vector3(0.06, 0.06, 0.06), 5, 8, Color("#c8423b"))
			b.sphere(solid, xf * Vector3(0.03, 0.83, -0.18), Vector3(0.06, 0.06, 0.06), 5, 8, Color("#e0a13a"))
		"beds":
			for sz in [-1.0, 1.0]:
				bx.call(wood, Vector3(0, 0.13, sz * 0.45), Vector3(2.0, 0.26, 0.07), Color("#a5754c"))
			for sx in [-1.0, 1.0]:
				bx.call(wood, Vector3(sx * 1.0, 0.13, 0), Vector3(0.07, 0.26, 0.97), Color("#a5754c"))
			bx.call(solid, Vector3(0, 0.1, 0), Vector3(1.94, 0.2, 0.86), Color("#5a3f2c"))
			for i in 5:
				for j in 2:
					var c := Vector3(-0.76 + i * 0.38, 0.28, -0.2 + j * 0.4)
					b.sphere(leaf, xf * c, Vector3(0.16, 0.13, 0.16), 5, 8, Color("#7fae55") if j == 0 else Color("#5d8f43"))
					if j == 1:
						b.sphere(solid, xf * (c + Vector3(0.08, 0.06, 0.08)), Vector3(0.055, 0.055, 0.055), 5, 8, Color("#e04a3a"))
		"leaves":
			for i in 16:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 0.6
				b.sphere(leaf, xf * Vector3(cos(a) * r, 0.05 + (0.6 - r) * 0.45, sin(a) * r), Vector3(0.24, 0.12, 0.24), 4, 6, Mats.pick(rng, TownBuilder.AUTUMN))
			cy.call(wood, Vector3(0.45, 0.1, 0.35), 0.018, 0.018, 1.45, Color("#c9a27e"), Vector3(0.35, 0, 0.5), 6)
		"bike":
			var col := Mats.pick(rng, Mats.DOOR_COLORS)
			for sx in [-0.45, 0.45]:
				var pts := PackedVector3Array()
				for i in 17:
					pts.append(xf * Vector3(sx + cos(TAU * i / 16.0) * 0.27, 0.29 + sin(TAU * i / 16.0) * 0.27, 0))
				b.tube(solid, pts, 0.022, 5, Color("#2c2a2c"))
				for i in 4:
					bx.call(metal, Vector3(sx, 0.29, 0), Vector3(0.52, 0.008, 0.008), Color("#dfe3e6"), Vector3(0, 0, PI * i / 4.0))
			for seg in [[Vector3(-0.45, 0.29, 0), Vector3(-0.2, 0.66, 0)], [Vector3(-0.2, 0.66, 0), Vector3(0.32, 0.7, 0)], [Vector3(-0.05, 0.27, 0), Vector3(0.32, 0.66, 0)], [Vector3(-0.05, 0.27, 0), Vector3(-0.22, 0.74, 0)],
					[Vector3(-0.45, 0.29, 0), Vector3(-0.05, 0.27, 0)], [Vector3(0.45, 0.29, 0), Vector3(0.3, 0.84, 0)]]:
				b.tube(metal, PackedVector3Array([xf * seg[0], xf * seg[1]]), 0.02, 5, col)
			b.tube(metal, PackedVector3Array([xf * Vector3(0.24, 0.86, -0.22), xf * Vector3(0.32, 0.84, 0), xf * Vector3(0.24, 0.86, 0.22)]), 0.016, 5, Color("#dfe3e6"))
			b.sphere(solid, xf * Vector3(-0.23, 0.76, 0), Vector3(0.13, 0.035, 0.07), 5, 8, Color("#5a3a26"))
			bx.call(wood, Vector3(0.52, 0.68, 0), Vector3(0.2, 0.18, 0.26), Color("#c9975a"))
