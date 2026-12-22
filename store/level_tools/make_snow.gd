extends SceneTree
## Writes levels/snow_1..4.tres from SnowTerrain's racing line, and prints a flight estimate.
const T := preload("res://scripts/town/snow_terrain.gd")
func along(s0: float, s1: float, step := 9.0) -> Array:
	var out := []
	var s := s0
	while s < s1 - 0.1:
		out.append(T.line_at(s)); s += step
	return out
## Smooth points through [s, u, up] keys.
func keys(k: Array) -> Array:
	var c := Curve3D.new(); c.bake_interval = 0.5
	for i in k.size():
		var q: Array = k[i]
		c.add_point(T.at(q[0], q[1], q[2]))
	for i in range(1, k.size() - 1):
		var t := (c.get_point_position(i + 1) - c.get_point_position(i - 1)) / 6.0
		c.set_point_in(i, -t); c.set_point_out(i, t)
	var out := []
	var n := int(c.get_baked_length() / 8.0)
	for i in n + 1: out.append(c.sample_baked(c.get_baked_length() * i / n, true))
	return out
func save(file: String, pts: Array, props: Dictionary) -> void:
	var d := LevelData.new()
	var c := Curve3D.new()
	for p in pts: c.add_point((p as Vector3).snapped(Vector3.ONE * 0.01))
	d.map = "snow"; d.route = c; d.top_speed = 27.0; d.gate_spacing = 26.0; d.gate_radius = 2.0; d.air = 0.7; d.platform_kind = "roof"
	for k in props: d.set(k, props[k])
	# Estimate: speed along the route from the energy balance.
	var cc := Curve3D.new(); cc.bake_interval = 0.5
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0
		cc.add_point(pts[i], -t, t)
	var L := cc.get_baked_length(); var v := 13.0; var time := 0.0; var o := 0.0
	var vmin := 99.0; var vmax := 0.0; var clr := 99.0; var clr_s := 0.0; var steep := 0.0; var steep_s := 0.0; var rmin := 999.0; var rs := 0.0; var load_max := 0.0
	while o < L - 1.0:
		var a := cc.sample_baked(o, true); var b := cc.sample_baked(o + 1.0, true)
		v = sqrt(maxf(6.0, v * v + 2.0 * (9.8 * (a.y - b.y) - 0.0075 * 0.7 * v * v - 9.8 * 0.25 / v))); v = minf(v, 27.0)
		time += 1.0 / v; vmin = minf(vmin, v); vmax = maxf(vmax, v)
		var h := a.y - T.ground_height(a.x, a.z)
		if o > 8.0 and o < L - 25.0 and h < clr: clr = h; clr_s = -a.z
		var sl := (a.y - b.y) / maxf(0.01, Vector2(a.x - b.x, a.z - b.z).length())
		if sl > steep: steep = sl; steep_s = -a.z
		if o > 6.0 and o < L - 7.0:
			var p := cc.sample_baked(o - 5.0, true); var q := cc.sample_baked(o + 5.0, true)
			var h0 := atan2(a.x - p.x, a.z - p.z); var h1 := atan2(q.x - a.x, q.z - a.z)
			var bend := absf(wrapf(h1 - h0, -PI, PI)) / 5.0 * v / minf(1.71, 1.14 * clampf(v / 9.0, 0.6, 1.5))
			if bend > load_max: load_max = bend; rs = -a.z
		o += 1.0
	d.par_time = snappedf(time * 1.12, 1.0)
	print("%s: %d m, %.0f s, v %.1f..%.1f avg %.1f, clearance %.1f at s=%.0f, steepest %.2f at s=%.0f, hardest turn %.0f%% at s=%.0f" % [file, L, time, vmin, vmax, L / time, clr, clr_s, steep, steep_s, load_max * 100.0, rs])
	ResourceSaver.save(d, "res://levels/%s.tres" % file)
func _init() -> void:
	var gusts := []
	for s in [1030.0, 1064.0, 1098.0, 1132.0]:
		gusts.append({"x": T.centre(s), "z": -s, "radius": 20.0, "dx": T.centre(s + 5) - T.centre(s - 5), "dz": -10.0, "strength": 4.0, "top": 22.0})
	var smoke := func(s: float, u: float, str: float) -> Dictionary: return {"x": T.centre(s) + u, "z": -s, "radius": 4.5, "strength": str, "top": T.floor_y(s) + 13.0, "style": "smoke"}
	var top := T.at(0.0)
	var start := {"platform_position": top, "platform_yaw": 0.0, "aim_point": T.at(30.0, 0, 0)}
	# 1: First Tracks
	var p1 := along(1.2, 800.0) + keys([[800, 0, 3.6], [822, 3, 4.8], [845, 6.5, 5.0], [866, 10.5, 4.2], [880, 13.2, 2.7], [892, 15, 1.0]])
	var a1 := start.duplicate(); a1.merge({"level_name": "First Tracks", "short_goal": "Slalom down the summit, leap the great ledge and slip through the snow tunnel to the ski lodge.",
		"goal_text": "Fresh snow, first plane of the day! Carve between the flags, sail off the ski jump, duck the fallen firs and shoot through the timber tunnel. The lodge has saved you a spot on the sun deck.",
		"pad_position": T.at(892, 15, 0.75), "pad_radius": 3.4, "pad_name": "Lodge sun deck", "small_gate_radius": 1.6, "small_gate_boxes": [box(700, 792)] as Array[AABB],
		"bonus_stars": PackedVector3Array([T.at(420, 0, 9.5), T.at(746, 3.4, 4.4)])})
	save("snow_1", p1, a1)
	# 2: The Ice Gorge
	var b := T.at(906, 23.5, 7.4)
	var p2 := keys([[907.6, 22.3, 9.0], [922, 15.5, 9.0], [942, 8, 9.4], [964, 2.6, 8.6], [985, 0.2, 8.0], [1006, 0, 7.4]]) + along(1015.0, 1466.0) + keys([[1466, 0, 2.7], [1490, 2.4, 2.1], [1514, -1.8, 1.4], [1536, -2, 0.3]])
	save("snow_2", p2, {"level_name": "The Ice Gorge", "platform_position": b, "platform_yaw": 0.0, "aim_point": T.at(930, 12, 0), "short_goal": "Dive into the frozen gorge, weave the ice cave and tip over the waterfall to the lake.",
		"goal_text": "The wind howls down the gorge, and it's going your way! Under one ice arch, over the next, round the pillars of the crystal cave, beneath the rope bridge, then straight over the frozen waterfall. The skaters have cleared a circle for you.",
		"pad_position": T.at(1536, -2, 0.05), "pad_radius": 3.4, "pad_name": "Skating circle", "small_gate_radius": 1.6, "small_gate_boxes": [box(1172, 1296)] as Array[AABB], "wind_zones": gusts,
		"has_bonus_ring": true, "bonus_ring_position": T.at(1086, -3.4, 5.4), "bonus_ring_axis": Vector3(sin(T.yaw(1086.0)) * -1.0, 0, -cos(T.yaw(1086.0))), "bonus_ring_radius": 1.3, "bonus_ring_message": "Under all three arches! +500",
		"bonus_stars": PackedVector3Array([T.at(1232, 0.0, 9.0), T.at(1345, -2.0, 3.0)])})
	# 3: Twinkle Town (dusk)
	var cp := T.at(1396, 15.5); cp.y = maxf(T.ground_height(cp.x, cp.z), T.floor_y(1396.0) + 10.0) + 0.6
	var e := T.line_at(1505.0)
	var p3 := [cp + Vector3(-1.0, 1.35, -1.6)]
	for q in [[1408.0, 0.05], [1420.0, 0.15], [1432.0, 0.28], [1444.0, 0.42], [1456.0, 0.57], [1468.0, 0.71], [1480.0, 0.84], [1492.0, 0.945]]:
		p3.append(Vector3(lerpf(cp.x - 1.0, e.x, smoothstep(-0.1, 1.05, (q[0] - 1397.0) / 108.0)), lerpf(cp.y + 1.35, e.y, q[1]), -q[0]))
	p3 = p3 + along(1505.0, 1815.0) + keys([[1815, 0.6, 4.0], [1830, 2.6, 2.4], [1846, 4, 0.4]])
	save("snow_3", p3, {"level_name": "Twinkle Town", "platform_position": cp, "platform_yaw": 0.4, "aim_point": T.at(1430, 6, 0), "time_of_day": "dusk", "gate_style": "lantern", "gate_spacing": 22.0,
		"short_goal": "Drop off the cliff at dusk, skim the frozen lake and glide in under the village lights.",
		"goal_text": "Every window is glowing and the big tree has just been lit. Tip off the cable-car platform, skim between the fishing huts, then follow the fairy lights down the village street to the cocoa stand.",
		"pad_position": T.at(1846, 4, 0.05), "pad_radius": 3.0, "pad_name": "Cocoa stand", "thermals": [smoke.call(1664.0, 0.0, 2.6), smoke.call(1762.0, 0.0, 2.2)],
		"bonus_stars": PackedVector3Array([T.at(1506, 0.0, 1.0), T.at(1716, 0.0, 9.0)])})
	# 4: Avalanche Express
	var p4 := along(1.2, 1850.0) + [T.line_at(1850.0), T.at(1866, 0, 0.35)]
	var a4 := start.duplicate(); a4.merge({"level_name": "Avalanche Express", "short_goal": "The whole mountain, top to bottom, with an avalanche on your tail.",
		"goal_text": "Summit to village in one breath! The slope lets go behind you, so keep your nose down and race for the tunnel. Then the gorge, the ice cave, the frozen waterfall, the lake and the twinkling street, all the way to the great tree.",
		"pad_position": T.at(1866, 0, 0.05), "pad_radius": 3.4, "pad_name": "The great tree", "small_gate_radius": 1.6, "small_gate_boxes": [box(700, 792), box(1172, 1296)] as Array[AABB], "wind_zones": gusts, "decor": "avalanche",
		"thermals": [smoke.call(1664.0, 0.0, 2.4), smoke.call(1762.0, 0.0, 2.2)],
		"bonus_stars": PackedVector3Array([T.at(420, 0, 9.5), T.at(608, 6.0, 2.6), T.at(1252, 0.6, 8.0), T.at(1506, 0.0, 1.0)])})
	save("snow_4", p4, a4)
	quit()
func box(s0: float, s1: float) -> AABB:
	return AABB(Vector3(-80, T.floor_y(s1) - 5.0, -s1), Vector3(160, T.floor_y(s0) - T.floor_y(s1) + 25.0, s1 - s0))
