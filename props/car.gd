extends Prop
## Small rounded vintage car. Origin = ground center, facing local +Z.

@export var body_color := Color("#a9c9db")


func _build(b: MeshBuilder) -> void:
	var paint := Mats.get_mat("metal")
	var c := body_color
	var trim := Color("#f5f0e5")
	var chrome := Color("#dfe3e6")
	var along := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)
	# Rounded body, skinned over cross-sections from the tail to the nose.
	var body := []
	for r in [[-2.02, 0.62, 0.5, 0.12], [-1.98, 0.62, 0.68, 0.22], [-1.8, 0.63, 0.79, 0.29], [-1.4, 0.64, 0.84, 0.32], [-0.6, 0.64, 0.85, 0.33],
			[0.6, 0.64, 0.85, 0.33], [1.3, 0.625, 0.83, 0.315], [1.75, 0.61, 0.78, 0.28], [1.98, 0.59, 0.66, 0.2], [2.03, 0.58, 0.48, 0.1]]:
		body.append(MeshBuilder.ring(Vector3(0, r[1], r[0]), r[2], r[3], 24, 3.6, along))
	b.loft(paint, body, c)
	# A pale stripe along each side, door lines and handles.
	for sx in [-1.0, 1.0]:
		b.box_at(paint, Vector3(sx * 0.848, 0.6, 0.0), Vector3(0.02, 0.05, 3.1), trim)
		for dz in [0.42, -0.5]:
			b.box_at(paint, Vector3(sx * 0.846, 0.72, dz), Vector3(0.014, 0.4, 0.018), c.darkened(0.35))
		b.box_at(paint, Vector3(sx * 0.855, 0.8, -0.32), Vector3(0.03, 0.03, 0.14), chrome)
		b.box_at(paint, Vector3(sx * 0.86, 1.02, 0.55), Vector3(0.14, 0.09, 0.05), chrome)
	# Glass cabin with pillars and a soft cream roof.
	var glass := Color("#4a6a86")
	b.loft(Mats.get_mat("glass"), [MeshBuilder.ring(Vector3(0, 0.93, -0.12), 0.74, 0.92, 24, 4.0), MeshBuilder.ring(Vector3(0, 1.25, -0.16), 0.69, 0.78, 24, 4.0), MeshBuilder.ring(Vector3(0, 1.5, -0.19), 0.64, 0.63, 24, 4.0)], glass)
	for sx in [-1.0, 1.0]:
		for p in [[0.62, 0.36], [-0.86, -0.7], [-0.14, -0.18]]:
			var a := Vector3(sx * (0.7 if absf(p[0]) > 0.3 else 0.745), 0.92, p[0])
			var e := Vector3(sx * (0.6 if absf(p[0]) > 0.3 else 0.645), 1.52, p[1])
			var d := (e - a).normalized()
			var side := d.cross(Vector3.BACK).normalized()
			b.box(paint, Transform3D(Basis(side, d, side.cross(d)), (a + e) * 0.5), Vector3(0.05, a.distance_to(e), 0.07), trim)
	b.loft(paint, [MeshBuilder.ring(Vector3(0, 1.49, -0.19), 0.67, 0.67, 24, 3.6), MeshBuilder.ring(Vector3(0, 1.54, -0.19), 0.68, 0.68, 24, 3.6), MeshBuilder.ring(Vector3(0, 1.59, -0.19), 0.6, 0.6, 24, 3.4), MeshBuilder.ring(Vector3(0, 1.62, -0.19), 0.4, 0.4, 24, 3.0)], trim)
	# Wheels under round arches, with cream walls and shiny caps.
	var across := Basis(Vector3.BACK, -PI * 0.5)
	for sx in [-1.0, 1.0]:
		for sz in [-1.2, 1.2]:
			var hub := Vector3(sx * 0.7, 0.32, sz)
			var out: float = sx
			b.cylinder(Mats.get_mat("solid"), Transform3D(across, Vector3(minf(hub.x, hub.x + out * 0.17), 0.36, sz)), 0.39, 0.39, 0.17, 16, Color("#2c2a2c"), true, true)
			b.cylinder(Mats.get_mat("solid"), Transform3D(across, Vector3(minf(hub.x, hub.x + out * 0.2), 0.32, sz)), 0.32, 0.32, 0.2, 16, Color("#252325"), true, true)
			b.cylinder(Mats.get_mat("solid"), Transform3D(across, Vector3(minf(hub.x + out * 0.2, hub.x + out * 0.21), 0.32, sz)), 0.23, 0.23, 0.01, 16, trim, true)
			b.sphere(paint, Vector3(hub.x + out * 0.205, 0.32, sz), Vector3(0.035, 0.15, 0.15), 6, 12, chrome)
	# Bumpers, grille, lights and number plates.
	for sz in [-1.0, 1.0]:
		b.cylinder(paint, Transform3D(across, Vector3(-0.78, 0.4, sz * 2.02)), 0.055, 0.055, 1.56, 8, chrome, true, true)
		b.box_at(Mats.get_mat("solid"), Vector3(0, 0.52, sz * 2.055), Vector3(0.36, 0.1, 0.02), trim)
	for k in 3:
		b.box_at(paint, Vector3(0, 0.64 + k * 0.045, 2.025 - k * 0.012), Vector3(0.5 - k * 0.06, 0.018, 0.03), chrome)
	for sx in [-0.52, 0.52]:
		b.sphere(paint, Vector3(sx, 0.67, 1.93), Vector3(0.135, 0.135, 0.09), 6, 14, chrome)
		b.sphere(Mats.get_mat("window_lit"), Vector3(sx, 0.67, 1.965), Vector3(0.11, 0.11, 0.075), 6, 14, Color("#fff4d6"))
		b.sphere(Mats.get_mat("glow"), Vector3(sx, 0.68, -1.97), Vector3(0.075, 0.055, 0.04), 5, 10, Color("#e05a4a"))
	# Some cars carry a roof rack with a suitcase and a rolled blanket.
	if int(body_color.r * 255.0) % 2 == 1:
		for rz in [-0.5, 0.1]:
			b.box_at(paint, Vector3(0, 1.65, rz), Vector3(1.1, 0.03, 0.04), chrome)
		b.box_at(Mats.get_mat("wood"), Vector3(-0.16, 1.76, -0.2), Vector3(0.62, 0.2, 0.5), Color("#a8683f"))
		b.box_at(Mats.get_mat("solid"), Vector3(-0.16, 1.77, -0.2), Vector3(0.05, 0.215, 0.515), Color("#e0b24a"))
		b.cylinder(Mats.get_mat("cloth"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.32, 1.76, -0.5)), 0.1, 0.1, 0.6, 10, Color("#c8423b"), true, true)


func _build_colliders() -> void:
	add_box("car", Vector3(0, 0.63, 0), Vector3(1.7, 0.66, 4.2))
	add_box("car", Vector3(0, 1.28, -0.2), Vector3(1.4, 0.64, 1.4))
	if int(body_color.r * 255.0) % 2 == 1:
		add_box("car", Vector3(0, 1.76, -0.2), Vector3(0.96, 0.22, 0.6))


func _draw_distance() -> float:
	return 160.0
