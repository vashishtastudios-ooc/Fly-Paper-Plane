extends Node3D
## The kid on the balcony who throws the paper plane: hoodie, school backpack, messy hair, and
## jointed arms and legs. Built from code. Faces local -Z. Call throw() to play the throw;
## `released` fires at the release point.

signal released(hand_position: Vector3)

const HOLD_ANGLE := 2.9
const WINDUP_ANGLE := 3.75
const RELEASE_ANGLE := 1.75
const FOLLOW_ANGLE := 0.9
## Seconds: wind-up, then the swing that lets go of the plane.
const WINDUP_TIME := 0.35
const SWING_TIME := 0.18
const SHOULDER := Vector3(0.21, 1.08, 0)
const ARM_LENGTH := 0.5
const HIP_Y := 0.5

@export var shirt_color := Color("#e8873a")
@export var shorts_color := Color("#3f5d8a")
@export var hair_color := Color("#6b3f22")
@export var skin_color := Color("#f1c9a5")
@export var pack_color := Color("#2f7f86")

var _arm_r: Node3D
var _arm_l: Node3D
var _elbow_r: Node3D
var _elbow_l: Node3D
var _held: MeshInstance3D
var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _eyes: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _throwing := false
var _t := 0.0
var _released := false


func _ready() -> void:
	if has_node("Model"):
		_body = get_node("Model")
	else:
		_build()
	reset()


func _build() -> void:
	var m := Mats.get_mat("solid")
	_body = Node3D.new()
	_body.name = "Model"
	add_child(_body)
	for side in [-1.0, 1.0]:
		_make_leg(m, side)
	_torso = Node3D.new()
	_torso.position = Vector3(0, HIP_Y, 0)
	_body.add_child(_torso)
	_torso.add_child(_build_torso(m))
	_torso.add_child(_build_backpack(m))
	_head = Node3D.new()
	_head.position = Vector3(0, 1.33 - HIP_Y, 0)
	_torso.add_child(_head)
	_build_head(m)
	# Arms: the pivot is at the shoulder, hanging down local -Y, with an elbow half way.
	_arm_r = _make_arm(m, 1.0)
	_arm_l = _make_arm(m, -1.0)
	_elbow_r = _arm_r.get_node("Elbow")
	_elbow_l = _arm_l.get_node("Elbow")
	_held = MeshInstance3D.new()
	_held.name = "HeldPlane"
	_held.mesh = PaperPlaneMesh.get_mesh()
	_held.scale = Vector3.ONE * 0.55
	_held.position = Vector3(0, -ARM_LENGTH * 0.5, -0.02)
	_elbow_r.add_child(_held)


## Shorts leg, bare knee, sock and trainer, with a knee joint.
func _make_leg(m: Material, side: float) -> void:
	var hip := Node3D.new()
	hip.position = Vector3(side * 0.095, HIP_Y, 0)
	_body.add_child(hip)
	var hb := MeshBuilder.new()
	hb.loft(m, [MeshBuilder.ring(Vector3(0, 0.04, 0), 0.085, 0.1), MeshBuilder.ring(Vector3(side * 0.006, -0.06, 0), 0.095, 0.105),
		MeshBuilder.ring(Vector3(side * 0.012, -0.17, 0), 0.1, 0.108), MeshBuilder.ring(Vector3(side * 0.012, -0.185, 0), 0.096, 0.104)], shorts_color)
	hb.loft(m, [MeshBuilder.ring(Vector3(0, -0.12, 0), 0.062, 0.064, 12), MeshBuilder.ring(Vector3(0, -0.24, 0), 0.054, 0.056, 12)], skin_color)
	hb.sphere(m, Vector3(0, -0.245, -0.004), Vector3(0.055, 0.052, 0.058), 6, 12, skin_color)
	hip.add_child(hb.build_instance("Thigh"))
	var knee := Node3D.new()
	knee.name = "Knee"
	knee.position = Vector3(0, -0.245, 0)
	hip.add_child(knee)
	var sock := Color("#fbf8f0")
	var shoe := Color("#d9402f")
	var kb := MeshBuilder.new()
	kb.loft(m, [MeshBuilder.ring(Vector3(0, 0.0, 0), 0.052, 0.054, 12), MeshBuilder.ring(Vector3(0, -0.06, 0.006), 0.054, 0.058, 12), MeshBuilder.ring(Vector3(0, -0.12, 0.004), 0.046, 0.05, 12)], skin_color)
	kb.loft(m, [MeshBuilder.ring(Vector3(0, -0.105, 0.004), 0.052, 0.056, 12), MeshBuilder.ring(Vector3(0, -0.125, 0.004), 0.053, 0.057, 12), MeshBuilder.ring(Vector3(0, -0.2, 0.004), 0.046, 0.052, 12)],
		sock, [Color("#e8873a"), sock])
	# Trainer: white sole, red upper, white toe cap and laces.
	var f := Vector3(0, -HIP_Y + 0.245, -0.03)
	kb.loft(m, [MeshBuilder.ring(f, 0.062, 0.125, 16, 2.6), MeshBuilder.ring(f + Vector3(0, 0.032, 0), 0.066, 0.13, 16, 2.6)], sock)
	kb.loft(m, [MeshBuilder.ring(f + Vector3(0, 0.03, 0.002), 0.061, 0.122, 16, 2.4), MeshBuilder.ring(f + Vector3(0, 0.062, 0.014), 0.057, 0.105, 16, 2.3),
		MeshBuilder.ring(f + Vector3(0, 0.092, 0.036), 0.05, 0.07, 16), MeshBuilder.ring(f + Vector3(0, 0.112, 0.036), 0.05, 0.06, 16)], shoe)
	kb.sphere(m, f + Vector3(0, 0.032, -0.088), Vector3(0.052, 0.036, 0.042), 5, 12, sock)
	for i in 2:
		kb.box(m, Transform3D(Basis(Vector3.RIGHT, 0.75), f + Vector3(0, 0.077 + i * 0.016, -0.05 + i * 0.022)), Vector3(0.056, 0.008, 0.008), sock)
	knee.add_child(kb.build_instance("Shin"))
	_hips.append(hip)
	_knees.append(knee)


func _build_torso(m: Material) -> MeshInstance3D:
	var b := MeshBuilder.new()
	var y := func(h: float, rx: float, rz: float, z := 0.0) -> PackedVector3Array:
		return MeshBuilder.ring(Vector3(0, h - HIP_Y, z), rx, rz, 18, 2.4)
	var cuff := shirt_color.darkened(0.18)
	b.loft(m, [y.call(0.47, 0.17, 0.12), y.call(0.55, 0.185, 0.135), y.call(0.62, 0.18, 0.132)], shorts_color)
	# Hoodie: ribbed hem, a round tummy and soft shoulders.
	b.loft(m, [y.call(0.585, 0.188, 0.14), y.call(0.6, 0.194, 0.146), y.call(0.635, 0.193, 0.145), y.call(0.645, 0.2, 0.152, -0.004),
		y.call(0.76, 0.203, 0.155, -0.008), y.call(0.9, 0.2, 0.146, -0.004), y.call(1.02, 0.196, 0.13), y.call(1.09, 0.172, 0.112, 0.004),
		y.call(1.135, 0.115, 0.088, 0.008), y.call(1.16, 0.075, 0.07, 0.01)], shirt_color, [cuff, cuff, cuff, shirt_color])
	# Front pocket, two cords, and a white stripe across the chest.
	b.loft(m, [y.call(0.915, 0.2035, 0.151, -0.004), y.call(0.965, 0.202, 0.1435, -0.004)], Color("#fbf0dc"), [], false)
	b.box(m, Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.71 - HIP_Y, -0.157)), Vector3(0.2, 0.11, 0.02), cuff.lightened(0.06))
	for sx in [-0.035, 0.035]:
		b.cylinder(m, Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(sx, 1.0 - HIP_Y, -0.138)), 0.007, 0.007, 0.12, 5, Color("#fbf8f0"), true, true)
	# The hood lying round the neck.
	var hood := []
	for i in 9:
		var a := -PI * 0.5 + 0.25 + (PI * 2.0 - 0.5) * i / 8.0
		var c := Vector3(cos(a) * 0.118, 1.135 - HIP_Y + maxf(sin(a), 0.0) * 0.035, sin(a) * 0.1 + 0.02)
		var out := Vector3(cos(a), 0, sin(a))
		var bas := Basis(out, Vector3(-out.z, 0, out.x), Vector3.UP)
		var fat := 0.032 + 0.022 * maxf(sin(a), 0.0)
		hood.append(MeshBuilder.ring(c, fat * 1.15, fat, 10, 2.0, bas))
	b.loft(m, hood, shirt_color.darkened(0.06))
	b.loft(m, [MeshBuilder.ring(Vector3(0, 1.12 - HIP_Y, 0.005), 0.058, 0.058, 12), MeshBuilder.ring(Vector3(0, 1.22 - HIP_Y, 0), 0.056, 0.056, 12)], skin_color)
	return b.build_instance("Torso")


func _build_backpack(m: Material) -> MeshInstance3D:
	var b := MeshBuilder.new()
	var o := Vector3(0, -HIP_Y, 0.0)
	var dark := pack_color.darkened(0.25)
	var r := func(h: float, rx: float, rz: float, z: float) -> PackedVector3Array:
		return MeshBuilder.ring(o + Vector3(0, h, z), rx, rz, 18, 3.4)
	b.loft(m, [r.call(0.66, 0.12, 0.05, 0.215), r.call(0.68, 0.145, 0.075, 0.22), r.call(0.8, 0.152, 0.085, 0.224), r.call(0.98, 0.146, 0.078, 0.22),
		r.call(1.05, 0.125, 0.062, 0.212), r.call(1.075, 0.08, 0.035, 0.205)], pack_color)
	# Front pocket with a zip, the top flap line, a grab loop and a paper-plane patch.
	b.loft(m, [r.call(0.69, 0.09, 0.03, 0.295), r.call(0.7, 0.11, 0.042, 0.298), r.call(0.82, 0.11, 0.042, 0.3), r.call(0.835, 0.09, 0.03, 0.297)], pack_color.lightened(0.1))
	b.box(m, Transform3D(Basis(), o + Vector3(0, 0.815, 0.337)), Vector3(0.18, 0.01, 0.012), Color("#f4c94f"))
	b.box(m, Transform3D(Basis(), o + Vector3(0.075, 0.795, 0.343)), Vector3(0.012, 0.035, 0.008), Color("#f4c94f"))
	b.loft(m, [r.call(0.965, 0.1505, 0.083, 0.2205), r.call(0.978, 0.15, 0.0825, 0.2203)], dark, [], false)
	b.box(m, Transform3D(Basis(), o + Vector3(0, 1.09, 0.2)), Vector3(0.05, 0.035, 0.012), dark)
	var pz := 0.3085
	var paper := Color("#fbf8f0")
	b.poly(m, PackedVector3Array([o + Vector3(-0.055, 0.895, pz), o + Vector3(0.0, 0.875, pz), o + Vector3(0.06, 0.94, pz)]), paper)
	b.poly(m, PackedVector3Array([o + Vector3(0.0, 0.875, pz), o + Vector3(0.022, 0.862, pz), o + Vector3(0.06, 0.94, pz)]), paper.darkened(0.22))
	# Straps over the shoulders.
	for sx in [-1.0, 1.0]:
		var pts := PackedVector3Array([o + Vector3(sx * 0.11, 1.03, 0.16), o + Vector3(sx * 0.115, 1.125, 0.07), o + Vector3(sx * 0.12, 1.12, -0.05),
			o + Vector3(sx * 0.13, 1.03, -0.137), o + Vector3(sx * 0.145, 0.88, -0.15), o + Vector3(sx * 0.178, 0.75, -0.1), o + Vector3(sx * 0.205, 0.71, 0.03), o + Vector3(sx * 0.14, 0.7, 0.17)])
		var rings := []
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side := d.cross(Vector3(sx, 0.0, 0.0)).normalized()
			if side.length() < 0.5:
				side = Vector3.UP
			rings.append(MeshBuilder.ring(pts[i], 0.024, 0.01, 8, 3.0, Basis(side.cross(d).normalized(), d, side)))
		b.loft(m, rings, dark)
	return b.build_instance("Backpack")


## Round head, messy hair, big eyes, brows, nose, freckles and a smile.
func _build_head(m: Material) -> void:
	var b := MeshBuilder.new()
	var h := func(y: float, rx: float, rz: float, z := 0.0) -> PackedVector3Array:
		return MeshBuilder.ring(Vector3(0, y, z), rx, rz, 20)
	b.loft(m, [h.call(-0.168, 0.05, 0.05, -0.02), h.call(-0.155, 0.09, 0.092, -0.018), h.call(-0.115, 0.138, 0.138, -0.01), h.call(-0.05, 0.172, 0.168, -0.002),
		h.call(0.02, 0.182, 0.176), h.call(0.09, 0.172, 0.17), h.call(0.14, 0.14, 0.14), h.call(0.18, 0.07, 0.07)], skin_color)
	for sx in [-1.0, 1.0]:
		b.sphere(m, Vector3(sx * 0.18, -0.012, 0.012), Vector3(0.026, 0.044, 0.034), 6, 10, skin_color)
		b.sphere(m, Vector3(sx * 0.192, -0.012, 0.004), Vector3(0.016, 0.026, 0.02), 5, 8, skin_color.lerp(Color("#d98a6a"), 0.5))
		b.sphere(m, Vector3(sx * 0.108, -0.06, -0.128), Vector3(0.03, 0.02, 0.012), 5, 10, Color("#ef9f8c"))
		b.box(m, Transform3D(Basis(Vector3.UP, sx * -0.42) * Basis(Vector3.BACK, sx * -0.12), Vector3(sx * 0.07, 0.066, -0.166)), Vector3(0.052, 0.012, 0.014), hair_color.darkened(0.2))
	b.sphere(m, Vector3(0, -0.03, -0.182), Vector3(0.02, 0.017, 0.018), 6, 10, skin_color.lerp(Color("#e8967c"), 0.35))
	# The smile: a curved row of little pieces on the face.
	for i in 7:
		var u := (i - 3) / 3.0
		var x := u * 0.05
		b.box(m, Transform3D(Basis(Vector3.UP, -u * 0.32) * Basis(Vector3.BACK, u * 0.75), Vector3(x, -0.097 + u * u * 0.022, -0.1475 + u * u * 0.007)), Vector3(0.0185, 0.011, 0.016), Color("#8e3b34"))
	# Hair: a cap that leaves the face free, plus loose locks at the fringe, sides and crown.
	var hair2 := hair_color.lightened(0.1)
	b.sphere(m, Vector3(0, 0.055, 0.028), Vector3(0.196, 0.162, 0.185), 9, 18, hair_color)
	b.sphere(m, Vector3(0, -0.02, 0.075), Vector3(0.176, 0.13, 0.13), 8, 16, hair_color)
	var locks := [
		[Vector3(-0.1, 0.125, -0.128), Vector3(-0.55, -0.5, -0.35), 0.1], [Vector3(-0.035, 0.14, -0.142), Vector3(-0.35, -0.42, -0.5), 0.11],
		[Vector3(0.035, 0.145, -0.138), Vector3(-0.2, -0.36, -0.55), 0.1], [Vector3(0.1, 0.13, -0.122), Vector3(0.5, -0.55, -0.3), 0.1],
		[Vector3(0.165, 0.05, -0.06), Vector3(0.25, -0.9, -0.2), 0.11], [Vector3(-0.165, 0.05, -0.06), Vector3(-0.25, -0.9, -0.2), 0.11],
		[Vector3(0.02, 0.2, 0.03), Vector3(0.35, 0.85, 0.35), 0.1], [Vector3(-0.045, 0.195, 0.05), Vector3(-0.45, 0.7, 0.45), 0.09], [Vector3(0.07, 0.18, 0.08), Vector3(0.6, 0.55, 0.6), 0.09],
		[Vector3(0.09, -0.1, 0.155), Vector3(0.3, -0.75, 0.45), 0.09], [Vector3(0.0, -0.115, 0.175), Vector3(0.0, -0.75, 0.55), 0.1], [Vector3(-0.09, -0.1, 0.155), Vector3(-0.3, -0.75, 0.45), 0.09],
		[Vector3(0.12, 0.06, 0.15), Vector3(0.6, -0.2, 0.6), 0.09], [Vector3(-0.12, 0.06, 0.15), Vector3(-0.6, -0.2, 0.6), 0.09]]
	for i in locks.size():
		var p: Vector3 = locks[i][0]
		var d: Vector3 = (locks[i][1] as Vector3).normalized()
		var ln: float = locks[i][2]
		var side := d.cross(p.normalized()).normalized()
		var bas := Basis(side, d, side.cross(d))
		b.loft(m, [MeshBuilder.ring(p - d * ln * 0.35, 0.034, 0.02, 8, 2.0, bas), MeshBuilder.ring(p, 0.044, 0.026, 8, 2.0, bas),
			MeshBuilder.ring(p + d * ln * 0.45 , 0.03, 0.018, 8, 2.0, bas), MeshBuilder.ring(p + d * ln * 0.85, 0.004, 0.003, 8, 2.0, bas)], hair2 if i % 2 else hair_color)
	_head.add_child(b.build_instance("Head"))
	# Eyes on their own node, so they can blink.
	_eyes = Node3D.new()
	_eyes.position = Vector3(0, 0.0, 0)
	var e := MeshBuilder.new()
	for sx in [-1.0, 1.0]:
		var bas := Basis(Vector3.UP, sx * -0.4)
		var c := Vector3(sx * 0.068, 0, -0.163)
		e.sphere(m, c, Vector3(0.03, 0.039, 0.012), 8, 14, Color("#2b1f1a"))
		e.sphere(m, c + bas * Vector3(0.009, 0.014, -0.0095), Vector3(0.01, 0.012, 0.004), 5, 8, Color.WHITE)
		e.sphere(m, c + bas * Vector3(-0.009, -0.013, -0.0095), Vector3(0.005, 0.006, 0.003), 4, 6, Color("#e8d8c8"))
	_eyes.add_child(e.build_instance("Eyes", false))
	_head.add_child(_eyes)


func _make_arm(m: Material, side: float) -> Node3D:
	var arm := Node3D.new()
	arm.position = SHOULDER * Vector3(side, 1, 1) - Vector3(0, HIP_Y, 0)
	var ab := MeshBuilder.new()
	ab.sphere(m, Vector3(-side * 0.012, -0.012, 0), Vector3(0.072, 0.07, 0.072), 7, 14, shirt_color)
	ab.loft(m, [MeshBuilder.ring(Vector3(0, -0.02, 0), 0.066, 0.068, 12), MeshBuilder.ring(Vector3(0, -0.14, 0), 0.06, 0.062, 12), MeshBuilder.ring(Vector3(0, -0.25, 0), 0.055, 0.057, 12)], shirt_color)
	arm.add_child(ab.build_instance("UpperArm"))
	var elbow := Node3D.new()
	elbow.name = "Elbow"
	elbow.position = Vector3(0, -ARM_LENGTH * 0.5, 0)
	arm.add_child(elbow)
	var fb := MeshBuilder.new()
	var cuff := shirt_color.darkened(0.18)
	fb.sphere(m, Vector3.ZERO, Vector3(0.056, 0.056, 0.058), 6, 12, shirt_color)
	fb.loft(m, [MeshBuilder.ring(Vector3(0, 0, 0), 0.055, 0.057, 12), MeshBuilder.ring(Vector3(0, -0.13, 0), 0.05, 0.052, 12), MeshBuilder.ring(Vector3(0, -0.14, 0), 0.044, 0.046, 12), MeshBuilder.ring(Vector3(0, -0.17, 0), 0.043, 0.045, 12)], shirt_color, [shirt_color, cuff, cuff])
	# Hand: palm, a thumb and a mitten of fingers.
	fb.loft(m, [MeshBuilder.ring(Vector3(0, -0.165, 0), 0.03, 0.032, 10), MeshBuilder.ring(Vector3(0, -0.2, 0), 0.034, 0.042, 10), MeshBuilder.ring(Vector3(0, -0.245, -0.004), 0.031, 0.042, 10), MeshBuilder.ring(Vector3(0, -0.275, -0.012), 0.018, 0.026, 10)], skin_color)
	fb.sphere(m, Vector3(-side * 0.022, -0.215, -0.04), Vector3(0.015, 0.03, 0.017), 5, 8, skin_color)
	elbow.add_child(fb.build_instance("Forearm"))
	_torso.add_child(arm)
	return arm


func reset() -> void:
	_throwing = false
	_released = false
	_t = 0.0
	if _held:
		_held.visible = true
	_pose_hold(0.0)


func throw() -> void:
	if _throwing:
		return
	_throwing = true
	_released = false
	_t = 0.0


func is_throwing() -> bool:
	return _throwing


func held_plane() -> MeshInstance3D:
	return _held


## World position of the held plane (the launch point).
func hand_position() -> Vector3:
	if _held:
		return _held.global_position
	return global_position + Vector3(0, 1.3, 0)


## Where the plane leaves the hand: a fixed point in front of the kid, so every throw starts from
## exactly the same place however the body moves.
func release_position() -> Vector3:
	var arm := SHOULDER + Basis.from_euler(Vector3(RELEASE_ANGLE, 0, -0.15)) * Vector3(0, -ARM_LENGTH, -0.02)
	return global_transform * (Basis(Vector3.RIGHT, -0.131) * arm)


## Bends a leg: the hip swings by `hip`, the knee folds by `knee`.
func _leg(i: int, hip: float, knee: float, spread := 0.0) -> void:
	_hips[i].rotation = Vector3(hip, 0, (0.05 + spread) * (-1.0 if i == 0 else 1.0))
	_knees[i].rotation.x = -knee


func _pose_hold(time: float) -> void:
	if _arm_r == null:
		return
	var breathe := sin(time * 2.0)
	_arm_r.rotation = Vector3(HOLD_ANGLE + breathe * 0.05, 0, -0.15)
	_elbow_r.rotation.x = 0.0
	_arm_l.rotation = Vector3(0.2 + sin(time * 1.6) * 0.05, 0, 0.16)
	_elbow_l.rotation.x = 0.55
	_held.rotation = Vector3(-HOLD_ANGLE + 0.15, 0, 0)
	_body.position = Vector3(sin(time * 0.9) * 0.012, 0, 0)
	_body.rotation = Vector3.ZERO
	_torso.rotation = Vector3(0.02 + breathe * 0.012, -0.08, sin(time * 0.9) * 0.02)
	_torso.scale = Vector3.ONE
	# Looks where the plane will go, with a glance up at it now and then.
	var glance := smoothstep(0.86, 0.97, sin(time * 0.75))
	_head.rotation = Vector3(0.03 + breathe * 0.015 + glance * 0.22, 0.08 + sin(time * 0.6) * 0.1 - glance * 0.45, -sin(time * 0.9) * 0.03)
	_leg(0, 0.12, 0.05)
	_leg(1, -0.08, 0.1)
	_blink(time)


func _blink(time: float) -> void:
	var b := fmod(time + 1.2, 3.4)
	_eyes.scale.y = 0.12 if b < 0.12 else 1.0


func _process(delta: float) -> void:
	if _arm_r == null:
		return
	_t += delta
	if not _throwing:
		_pose_hold(_t)
		return
	_blink(_t)
	var a: float
	if _t < WINDUP_TIME:
		# Leans back on the right leg, chest open, elbow folded, left arm out for balance.
		var k := smoothstep(0.0, WINDUP_TIME, _t)
		a = lerpf(HOLD_ANGLE, WINDUP_ANGLE, k)
		_elbow_r.rotation.x = -0.75 * k
		_torso.rotation = Vector3(0.02 + 0.16 * k, -0.08 - 0.4 * k, -0.05 * k)
		_arm_l.rotation = Vector3(lerpf(0.2, 1.25, k), 0, lerpf(0.16, 0.05, k))
		_elbow_l.rotation.x = lerpf(0.55, 0.15, k)
		_body.position = Vector3(0, -0.02 * k, 0.05 * k)
		_leg(0, lerpf(0.12, 0.55, k), lerpf(0.05, 0.75, k))
		_leg(1, lerpf(-0.08, -0.12, k), lerpf(0.1, 0.18, k))
		_head.rotation = Vector3(0.05, 0.08 + 0.36 * k, 0)
	elif _t < WINDUP_TIME + SWING_TIME:
		# Steps onto the left foot and whips the arm over.
		var k := (_t - WINDUP_TIME) / SWING_TIME
		a = lerpf(WINDUP_ANGLE, FOLLOW_ANGLE, k * k)
		_elbow_r.rotation.x = -0.75 * (1.0 - smoothstep(0.0, 0.75, k))
		_torso.rotation = Vector3(lerpf(0.18, -0.24, k), lerpf(-0.48, 0.3, k), 0)
		_arm_l.rotation = Vector3(lerpf(1.25, -0.5, k), 0, lerpf(0.05, 0.4, k))
		_elbow_l.rotation.x = lerpf(0.15, 0.7, k)
		_body.position = Vector3(0, -0.02 - 0.015 * sin(k * PI), lerpf(0.05, -0.09, k))
		_leg(0, lerpf(0.55, 0.3, k), lerpf(0.75, 0.2, k))
		_leg(1, lerpf(-0.12, -0.42, k), lerpf(0.18, 0.4, k))
		_head.rotation = Vector3(lerpf(0.05, 0.16, k), lerpf(0.44, -0.22, k), 0)
	else:
		# Follow-through, then a happy hop with both arms up.
		var k2 := smoothstep(0.0, 0.45, _t - WINDUP_TIME - SWING_TIME)
		var joy := smoothstep(1.0, 1.25, _t) * (1.0 - smoothstep(2.6, 3.0, _t))
		var hop := absf(sin((_t - 1.0) * 7.0)) * joy
		a = lerpf(lerpf(FOLLOW_ANGLE, 0.25, k2), 2.75, joy)
		_elbow_r.rotation.x = lerpf(0.2 * k2, 0.35, joy)
		_arm_l.rotation = Vector3(lerpf(lerpf(-0.5, 0.2, k2), 2.75, joy), 0, lerpf(0.4, 0.28, k2))
		_elbow_l.rotation.x = lerpf(lerpf(0.7, 0.4, k2), 0.35, joy)
		_torso.rotation = Vector3(lerpf(-0.24, 0.02, k2), lerpf(0.3, 0.0, k2), 0)
		_body.position = Vector3(0, hop * 0.11, lerpf(-0.09, 0.0, k2))
		_leg(0, lerpf(0.3, 0.1, k2) + hop * 0.2, lerpf(0.2, 0.06, k2) + hop * 0.5)
		_leg(1, lerpf(-0.42, -0.06, k2), lerpf(0.4, 0.08, k2) + hop * 0.4)
		_head.rotation = Vector3(lerpf(0.16, 0.12, k2), lerpf(-0.22, 0.0, k2), 0)
	_arm_r.rotation = Vector3(a, 0, -0.15)
	if not _released:
		_held.rotation = Vector3(-a + 0.15 - _elbow_r.rotation.x, 0, 0)
		# Release at the right point of the swing, even if a slow frame skipped past it.
		if _t >= WINDUP_TIME and (a <= RELEASE_ANGLE or _t >= 0.5):
			_released = true
			_held.visible = false
			released.emit(release_position())
