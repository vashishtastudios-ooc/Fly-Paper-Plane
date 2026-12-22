class_name Snowfall
extends GPUParticles3D
## Soft flakes drifting down around the camera. They hang in the world, so at speed they stream
## past the plane.


func _ready() -> void:
	name = "Snowfall"
	amount = 260 if Settings.is_mobile else 900
	lifetime = 5.0
	preprocess = 5.0
	local_coords = false
	visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 13, 34)
	pm.direction = Vector3(0.5, -1.0, 0.1)
	pm.spread = 18.0
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 1.7
	pm.gravity = Vector3(0.05, -0.12, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.12, Color(1, 1, 1, 0.95))
	fade.add_point(0.85, Color(1, 1, 1, 0.95))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var m := Mats.soft_alpha(Color(1, 1, 1, 0.9), TexGen.get_tex("soft_dot"), true)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 0.8
	m.distance_fade_max_distance = 2.5
	q.material = m
	draw_pass_1 = q


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# Ahead of the camera: that is where the plane is going.
		var f := -cam.global_basis.z
		global_position = cam.global_position + f * 24.0 + Vector3(0, 4.0, 0)
