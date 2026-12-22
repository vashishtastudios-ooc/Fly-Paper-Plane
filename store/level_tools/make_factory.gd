extends SceneTree
## Writes levels/factory_1..4.tres from the planned ways through the machines (plan_factory.py).
const F := preload("res://scripts/town/factory_terrain.gd")
const PLANS := "F:/ppp_look/g%d"
func save(i: int, start: Vector3, props: Dictionary) -> void:
	var plan: Array = JSON.parse_string(FileAccess.get_file_as_string(PLANS % i + "_p.json"))
	var more: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANS % i + "_h.json"))
	var d := LevelData.new()
	for k in props: d.set(k, props[k])
	var pts: Array[Vector3] = []
	var pos := func(q: Array) -> Vector3: return Vector3(q[1], float(q[2]) + float(q[6]), -float(q[0]))
	for k in plan.size():
		if k % 3 == 0 and k < plan.size() - 2: pts.append(pos.call(plan[k]))
	pts.append(Vector3(d.pad_position.x, d.pad_position.y + 0.3, d.pad_position.z))
	var c := Curve3D.new()
	for p in pts: c.add_point(p.snapped(Vector3.ONE * 0.01))
	d.map = "factory"; d.route = c; d.gate_radius = 1.5; d.platform_kind = "roof"
	d.platform_position = start; d.platform_yaw = 0.0; d.aim_point = start + Vector3(0, 0, -30)
	# A ring a little before each machine, on the way through it.
	var gates := PackedVector3Array(); var last: float = float(plan[0][0]) + 10.0
	for h: float in more.hazards:
		var s := h - 4.0
		if s - last < 9.0: continue
		last = s
		var j := int((s - float(plan[0][0])) / 2.0)
		if j < 1 or j > plan.size() - 7: continue
		gates.append(pos.call(plan[j]))
	d.gate_points = gates
	var st := PackedVector3Array()
	for q in more.stars: st.append(Vector3(q[1], F.floor_y(q[0]) + float(q[2]), -float(q[0])))
	d.bonus_stars = st
	var pace := PackedFloat32Array()
	for k in plan.size():
		if k % 5 == 0: pace.append(snappedf(plan[k][3], 0.01))
	pace.append(pace[-1] + 10.0 / d.cruise)
	d.pace = pace
	d.par_time = snappedf(float(plan[-1][3]) * 1.08, 1.0)
	print("factory_%d: %.0f m, %.0f s, rings %d, stars %d, par %.0f" % [i, float(plan[-1][0]) - float(plan[0][0]), plan[-1][3], gates.size(), st.size(), d.par_time])
	ResourceSaver.save(d, "res://levels/factory_%d.tres" % i)
func _init() -> void:
	save(1, F.at(1.0, 0.0, 3.2), {"cruise": 14.0, "level_name": "Clocking On", "short_goal": "Slip through the shutters, dodge the stamping presses and thread the giant clock wheels.",
		"goal_text": "The Toy Factory never stops, so you'll have to be quick! Every ring shows a gap that is open right now. Duck the shutters, dash between the stamping presses and pick a hole in the turning wheels. A toy wagon is waiting to catch you.",
		"pad_position": F.at(383.0, 0.0, 0.55), "pad_radius": 2.9, "pad_name": "Toy wagon"})
	save(2, F.at(391.0), {"cruise": 15.0, "level_name": "Assembly Line", "short_goal": "Down the chute, past the paint fountains and the robots, and over the busy belts.",
		"goal_text": "Whoosh, down the chute! Paint buckets swing, paint fountains spout and the robots are juggling giant toys. Then hop the packing belts, bears, ducks and all, and drop into the box of soft wrapping.",
		"pad_position": F.at(790.0, 0.0, 0.48), "pad_radius": 3.4, "pad_name": "Wrapping box"})
	save(3, F.at(797.0), {"cruise": 16.0, "time_of_day": "dusk", "gate_style": "lantern", "level_name": "Night Shift", "short_goal": "Between the fan blades, through the moving lasers and into the giant present.",
		"goal_text": "The lights are out and the alarm is on. Slip between the blades of six great fans, find the window in the laser beams, and don't let the wrapping machine squeeze you. The biggest present in the hall is open, just for you.",
		"pad_position": F.at(1164.0, 0.0, 0.48), "pad_radius": 3.4, "pad_name": "Giant present"})
	save(4, F.at(1.0, 0.0, 3.2), {"cruise": 17.0, "level_name": "Rush Order", "short_goal": "The whole factory, every machine, faster than ever. Good luck!",
		"goal_text": "One plane, eight halls, and the order leaves in a minute! Presses, wheels, paint, robots, belts, fans, lasers and gift wrap, all at top speed. Nobody in the factory thinks it can be done.",
		"pad_position": F.at(1164.0, 0.0, 0.48), "pad_radius": 3.4, "pad_name": "Giant present"})
	quit()
