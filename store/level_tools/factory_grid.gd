extends Node
## Writes how much room there is in the factory at each place at the moment the plane gets there.
## Args: --start=s --end=s --v=cruise --out=file --up=launch height
func arg(n: String, d: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="): return float(a.get_slice("=", 1))
	return d
func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	var s0 := arg("start", 1.0); var s1 := arg("end", 383.0); var vc := arg("v", 14.0)
	var t0 := Time.get_ticks_msec()
	var b := FactoryBuilder.new()
	b.build_on_ready = false
	add_child(b)
	await b.build()
	print("built in ", Time.get_ticks_msec() - t0, " ms, machines ", b.machines.size())
	var n := int((s1 - s0) / 2.0) + 1
	var layers := []
	var t := 0.0; var s := s0; var v := 10.0; var boost := 0.0
	var P := PlanePhysics()
	v = P[0] + P[1]; boost = P[1]
	for i in n:
		var target := s0 + i * 2.0
		while s < target:
			var dt := 1.0 / 240.0
			var sl := (FactoryTerrain.floor_y(s + 3.0) - FactoryTerrain.floor_y(s - 3.0)) / 6.0
			v = lerpf(v, vc - 0.2 * 9.8 * sin(atan(sl)), 1.0 - exp(-1.4 * dt))
			var left := lerpf(boost, 0.0, 1.0 - exp(-P[2] * dt)); v -= boost - left; boost = left
			s += v * cos(atan(sl)) * 0.993 * dt; t += dt
		var c := FactoryTerrain.centre(target); var fl := FactoryTerrain.floor_y(target)
		# Machines near here: their parts at three moments.
		var parts := []
		for m in b.machines:
			if absf(target - float(m.s)) > float(m.reach) + 1.0: continue
			for dt2: float in ([-0.15, 0.0, 0.15] if m.fn != null else [0.0]):
				var xf: Transform3D = (m.fn as Callable).call(maxf(0.0, t + dt2)) if m.fn != null else Transform3D()
				for q in m.parts:
					var g: Transform3D = (xf * (q[1] as Transform3D)).affine_inverse()
					var z: Vector3 = q[2]
					parts.append([q[0], [g.basis.x.x, g.basis.y.x, g.basis.z.x, g.basis.x.y, g.basis.y.y, g.basis.z.y, g.basis.x.z, g.basis.y.z, g.basis.z.z, g.origin.x, g.origin.y, g.origin.z], [z.x, z.y, z.z], m.kind, m.s])
		var room: Array = FactoryTerrain.ROOMS[FactoryTerrain.room_index(target)]
		layers.append({"s": target, "t": t, "c": c, "f": fl, "room": room, "parts": parts})
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(layers))
	f.close()
	print("grid done, t end ", t, " in ", Time.get_ticks_msec() - t0, " ms")
	get_tree().quit()
func PlanePhysics() -> Array:
	var p = load("res://scenes/plane/plane.tscn").instantiate()
	var r := [p.launch_speed, p.throw_boost, p.throw_fade]
	p.free()
	return r
