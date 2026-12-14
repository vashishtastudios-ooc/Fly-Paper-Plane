class_name WindowBeams
extends Node3D
## Soft shafts of sunlight slanting in through the windows that face the sun (the open houses of
## flights 6 and 9, and Thimble Mews of flight 10), each ending in a warm pool of light, with
## dust motes floating in them. One mesh for every beam and one particle system for the dust.



## Beams for every prop with `sun_openings`, lit from `to_sun` (world, pointing at the sun).
static func create(props: Array, to_sun: Vector3) -> WindowBeams:
	var wb := WindowBeams.new()
	wb.name = "WindowBeams"
	var vol := SurfaceTool.new()
	vol.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pools := SurfaceTool.new()
	pools.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dust_pts := PackedVector3Array()
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var count := 0
	for p: Node3D in props:
		var xf := p.global_transform
		var to_sun_l := (p.global_basis.inverse() * to_sun).normalized()
		var light := -to_sun_l
		for o: Dictionary in p.sun_openings:
			var n: Vector3 = o.normal
			if n.dot(to_sun_l) < 0.12:
				continue
			var c: Vector3 = o.center
			var size: Vector2 = o.size * 0.92
			var floor_y: float = o.floor
			var t_max := minf(7.0, float(o.reach) / maxf(absf(light.dot(n)), 0.1))
			# The window's corners (around the wall plane), each pushed along the light to the floor
			# (or as far as the room goes).
			var ax := n.cross(Vector3.UP).normalized()
			var corners := [c - ax * size.x * 0.5 + Vector3(0, size.y * 0.5, 0), c + ax * size.x * 0.5 + Vector3(0, size.y * 0.5, 0),
				c + ax * size.x * 0.5 - Vector3(0, size.y * 0.5, 0), c - ax * size.x * 0.5 - Vector3(0, size.y * 0.5, 0)]
			var ends := []
			var t_mid := 0.0
			for q: Vector3 in corners:
				var t := t_max
				if light.y < -0.05:
					t = minf(t, maxf(0.3, (q.y - floor_y - 0.02) / -light.y))
				# Never out through the side walls of a room that gives its size.
				if o.has("room"):
					var room: AABB = o.room
					for axis in [0, 2]:
						if absf(light[axis]) > 0.01 and n[axis] == 0.0:
							var wall := room.end[axis] if light[axis] > 0.0 else room.position[axis]
							t = minf(t, maxf(0.05, (wall - q[axis]) / light[axis]))
				ends.append(q + light * t)
				t_mid += t * 0.25
			if t_mid < 0.8:
				continue
			count += 1
			# Four sides of the shaft: top, right, bottom, left.
			for k in 4:
				var a0: Vector3 = xf * corners[k]
				var a1: Vector3 = xf * corners[(k + 1) % 4]
				var b0: Vector3 = xf * ends[k]
				var b1: Vector3 = xf * ends[(k + 1) % 4]
				_quad(vol, a0, a1, b1, b0, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			# The pool of light where it lands, nudged back toward the window off the surface.
			var off := -light * 0.03
			_quad(pools, xf * (ends[0] + off), xf * (ends[1] + off), xf * (ends[2] + off), xf * (ends[3] + off),
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
			# Dust floating in the shaft.
			for k in 26:
				var u := r.randf()
				var v := r.randf()
				var w := r.randf_range(0.1, 0.9)
				var top: Vector3 = (corners[0] as Vector3).lerp(corners[1], u)
				var bot: Vector3 = (corners[3] as Vector3).lerp(corners[2], u)
				var top_e: Vector3 = (ends[0] as Vector3).lerp(ends[1], u)
				var bot_e: Vector3 = (ends[3] as Vector3).lerp(ends[2], u)
				dust_pts.append(xf * top.lerp(bot, v).lerp(top_e.lerp(bot_e, v), w))
	if count == 0:
		return wb
	var mesh := vol.commit()
	pools.commit(mesh)
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/window_beam.gdshader")
	vm.set_shader_parameter("intensity", 0.22)
	mesh.surface_set_material(0, vm)
	var pm := ShaderMaterial.new()
	pm.shader = vm.shader
	pm.set_shader_parameter("intensity", 0.5)
	pm.set_shader_parameter("is_pool", true)
	mesh.surface_set_material(1, pm)
	var mi := MeshInstance3D.new()
	mi.name = "Beams"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wb.add_child(mi)
	var aabb := mesh.get_aabb()
	wb.add_child(_make_dust(dust_pts, aabb.position, aabb.size))
	return wb


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uvs: Array) -> void:
	var n := (b - a).cross(d - a).normalized()
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uvs[i])
		st.add_vertex([a, b, c, d][i])


## Tiny warm specks drifting slowly in the light.
static func _make_dust(pts: PackedVector3Array, aabb_pos: Vector3, aabb_size: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = "Dust"
	gp.amount = mini(pts.size(), 260 if Settings.is_mobile else 600)
	gp.lifetime = 5.0
	gp.preprocess = 5.0
	gp.local_coords = false
	gp.visibility_aabb = AABB(aabb_pos, aabb_size)
	var img := Image.create(pts.size(), 1, false, Image.FORMAT_RGBF)
	for i in pts.size():
		img.set_pixel(i, 0, Color(pts[i].x, pts[i].y, pts[i].z))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.emission_point_count = pts.size()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.gravity = Vector3(0.02, 0.01, 0)
	pm.turbulence_enabled = not Settings.is_mobile
	pm.turbulence_noise_strength = 0.15
	pm.turbulence_noise_scale = 2.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.9, 0.7, 0.0))
	fade.add_point(0.3, Color(1, 0.9, 0.7, 0.9))
	fade.add_point(0.7, Color(1, 0.9, 0.7, 0.9))
	fade.set_color(fade.get_point_count() - 1, Color(1, 0.9, 0.7, 0.0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	var m := Mats.additive(Color(1.0, 0.9, 0.7, 0.9), TexGen.get_tex("soft_dot"), true)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.3
	m.distance_fade_max_distance = 1.0
	q.material = m
	gp.draw_pass_1 = q
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Specks this small are invisible from far away: don't draw them.
	gp.visibility_range_end = 40.0
	return gp
