class_name ChimneySmoke
extends GPUParticles3D
## Soft puffs of smoke rising from chimney tops and drifting off on the wind, all chimneys in one
## particle system (one draw call).

const WIND := Vector3(0.94, 0.0, 0.33)


## Smoke from each of `tops` (world positions; the node stays at the origin).
static func create(tops: PackedVector3Array) -> ChimneySmoke:
	var gp := ChimneySmoke.new()
	gp.name = "ChimneySmoke"
	var per := 9 if Settings.is_mobile else 14
	gp.amount = maxi(1, tops.size() * per)
	gp.lifetime = 6.0
	gp.preprocess = 6.0
	gp.local_coords = false
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var img := Image.create(maxi(1, tops.size()), 1, false, Image.FORMAT_RGBF)
	for i in tops.size():
		var p := tops[i]
		img.set_pixel(i, 0, Color(p.x, p.y, p.z))
		lo = lo.min(p)
		hi = hi.max(p)
	gp.visibility_aabb = AABB(lo - Vector3(8, 2, 8), hi - lo + Vector3(24, 14, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	pm.emission_point_texture = ImageTexture.create_from_image(img)
	pm.emission_point_count = tops.size()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	# Rises slowly and leans away on the breeze.
	pm.gravity = WIND * 0.35 + Vector3(0, 0.12, 0)
	pm.damping_min = 0.05
	pm.damping_max = 0.15
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.angular_velocity_min = -20.0
	pm.angular_velocity_max = 20.0
	pm.scale_min = 0.8
	pm.scale_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.12, Color(1, 1, 1, 0.7))
	fade.add_point(0.5, Color(1, 1, 1, 0.45))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	var m := Mats.soft_alpha(Color("#f1ede6"), TexGen.get_tex("soft_dot"), true, true)
	m.disable_receive_shadows = true
	q.material = m
	gp.draw_pass_1 = q
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gp
