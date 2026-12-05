extends Node3D
## Leaves and petals blowing past on the breeze, and drifting golden light motes, all following
## the active camera. They drift along the same wind the trees sway in.

## The wind (as in shaders/foliage.gdshader).
const WIND := Vector3(0.94, 0.0, 0.33)
var _leaves: GPUParticles3D
var _petals: GPUParticles3D
var _motes: GPUParticles3D


func _ready() -> void:
	var mobile := Settings.is_mobile
	# Leaves: green, yellow and orange, tumbling along the wind in gusts.
	_leaves = _blower("Leaves", 90 if mobile else 230, Vector2(0.24, 0.3), 1.0,
		[Color("#7fae55"), Color("#a8c45a"), Color("#f2c14e"), Color("#e8873a"), Color("#d9603b")])
	add_child(_leaves)
	# Petals: small pink and white ones, lighter, so they float and swirl more.
	_petals = _blower("Petals", 50 if mobile else 130, Vector2(0.13, 0.15), 0.6,
		[Color("#ffb3cf"), Color("#fff2f6"), Color("#ff8fb8"), Color("#ffd6e4")])
	add_child(_petals)

	_motes = GPUParticles3D.new()
	_motes.name = "Motes"
	_motes.amount = 50 if Settings.is_mobile else 120
	_motes.lifetime = 7.0
	_motes.preprocess = 7.0
	_motes.local_coords = false
	_motes.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var mm := ParticleProcessMaterial.new()
	mm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mm.emission_box_extents = Vector3(18, 7, 18)
	mm.direction = Vector3(0, 1, 0)
	mm.spread = 180.0
	mm.initial_velocity_min = 0.05
	mm.initial_velocity_max = 0.25
	mm.gravity = Vector3(0.1, 0.05, 0)
	mm.scale_min = 0.5
	mm.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 0.85, 0.55, 0.0))
	fade.add_point(0.3, Color(1, 0.85, 0.55, 0.8))
	fade.add_point(0.7, Color(1, 0.85, 0.55, 0.8))
	fade.set_color(fade.get_point_count() - 1, Color(1, 0.85, 0.55, 0.0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	mm.color_ramp = ft
	_motes.process_material = mm
	var mq := QuadMesh.new()
	mq.size = Vector2(0.08, 0.08)
	var mote_mat := Mats.additive(Color(1.0, 0.85, 0.55, 0.9), TexGen.get_tex("soft_dot"), true)
	mote_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mote_mat.distance_fade_min_distance = 1.0
	mote_mat.distance_fade_max_distance = 3.0
	mq.material = mote_mat
	_motes.draw_pass_1 = mq
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var p := cam.global_position
		# The blowers sit ahead of the camera and a little upwind, so what they release streams
		# across the view (the plane flies into it).
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		_leaves.global_position = p + fwd * 9.0 - WIND * 4.0 + Vector3(0, 1.5, 0)
		_petals.global_position = p + fwd * 7.0 - WIND * 3.0 + Vector3(0, 1.0, 0)
		_motes.global_position = p


## Things blowing along the wind: `weight` 1 = leaves, lighter ones fall slower and swirl more.
func _blower(node_name: String, amount: int, size: Vector2, weight: float, cols: Array) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = node_name
	gp.amount = amount
	gp.lifetime = 6.0
	gp.preprocess = 6.0
	gp.local_coords = false
	gp.visibility_aabb = AABB(Vector3(-45, -30, -45), Vector3(90, 60, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(13, 5, 13)
	pm.direction = WIND + Vector3(0, -0.15, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.6
	pm.gravity = WIND * 0.25 + Vector3(0, -0.45 * weight, 0)
	pm.damping_min = 0.1
	pm.damping_max = 0.3
	pm.angular_velocity_min = -220.0
	pm.angular_velocity_max = 220.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.turbulence_enabled = not Settings.is_mobile
	pm.turbulence_noise_strength = 1.6 / weight
	pm.turbulence_noise_scale = 5.0
	pm.turbulence_noise_speed = Vector3(0.6, 0.2, 0.2)
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array()
	grad.colors = PackedColorArray()
	for k in cols.size():
		grad.add_point(float(k) / maxf(1.0, cols.size() - 1.0), cols[k])
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_initial_ramp = gt
	# Grow in and shrink away at the ends of their lives (no popping).
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.0))
	sc.add_point(Vector2(0.08, 1.0))
	sc.add_point(Vector2(0.88, 1.0))
	sc.add_point(Vector2(1.0, 0.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = TexGen.get_tex("leaf")
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lm.alpha_scissor_threshold = 0.5
	lm.vertex_color_use_as_albedo = true
	lm.vertex_color_is_srgb = true
	lm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	lm.distance_fade_min_distance = 1.2
	lm.distance_fade_max_distance = 3.0
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	lm.billboard_keep_scale = true
	q.material = lm
	gp.draw_pass_1 = q
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gp
