extends Node3D
## A simple stylized townsperson strolling back and forth between two points.

@export var point_a := Vector3.ZERO
@export var point_b := Vector3(0, 0, -20)
@export var shirt_color := Color("#2f6f8f")
@export var phase := 0.0
@export var walk_speed := 1.1

var _body: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _t := 0.0


func _ready() -> void:
	var skin: Color = [Color("#f1c9a5"), Color("#d9a27a"), Color("#a8714f"), Color("#7a4f35")][int(phase * 97.0) % 4]
	var hair: Color = [Color("#3a2a20"), Color("#8a5a2a"), Color("#d9b26a"), Color("#1f1a18"), Color("#b0b0b0")][int(phase * 53.0) % 5]
	_body = Node3D.new()
	add_child(_body)
	var b := MeshBuilder.new()
	var m := Mats.get_mat("solid")
	var trousers: Color = [Color("#3d4a5c"), Color("#6b5a48"), Color("#4a5a4a"), Color("#5a3f52")][int(phase * 31.0) % 4]
	var coat := shirt_color
	var dark := coat.darkened(0.25)
	# Coat with a belt and buttons, scarf, round head with a face, and hair or a hat.
	b.loft(m, [MeshBuilder.ring(Vector3(0, 0.74, 0), 0.215, 0.165, 14, 2.3), MeshBuilder.ring(Vector3(0, 0.98, 0), 0.185, 0.14, 14, 2.3), MeshBuilder.ring(Vector3(0, 1.2, 0), 0.2, 0.15, 14, 2.3),
		MeshBuilder.ring(Vector3(0, 1.38, 0), 0.205, 0.135, 14, 2.3), MeshBuilder.ring(Vector3(0, 1.46, 0), 0.12, 0.1, 14), MeshBuilder.ring(Vector3(0, 1.49, 0), 0.07, 0.07, 14)], coat)
	b.loft(m, [MeshBuilder.ring(Vector3(0, 0.96, 0), 0.193, 0.148, 14, 2.3), MeshBuilder.ring(Vector3(0, 1.01, 0), 0.193, 0.148, 14, 2.3)], dark, [], false)
	for y in [1.1, 1.2, 1.3]:
		b.sphere(m, Vector3(0, y, -0.15), Vector3(0.014, 0.014, 0.01), 4, 6, Color("#f4e6c8"))
	b.loft(m, [MeshBuilder.ring(Vector3(0, 1.43, 0), 0.105, 0.1, 12), MeshBuilder.ring(Vector3(0, 1.47, 0), 0.12, 0.115, 12), MeshBuilder.ring(Vector3(0, 1.52, 0), 0.09, 0.085, 12)], Color(Mats.FLOWER_COLORS[int(phase * 71.0) % 4]))
	b.sphere(m, Vector3(0, 1.64, 0), Vector3(0.142, 0.158, 0.142), 8, 14, skin)
	b.sphere(m, Vector3(0, 1.62, -0.142), Vector3(0.018, 0.02, 0.02), 4, 7, skin.darkened(0.06))
	for sx in [-1.0, 1.0]:
		b.sphere(m, Vector3(sx * 0.05, 1.655, -0.13), Vector3(0.014, 0.019, 0.008), 4, 7, Color("#2b1f1a"))
	b.box(m, Transform3D(Basis(), Vector3(0, 1.575, -0.128)), Vector3(0.05, 0.01, 0.01), Color("#8e3b34"))
	b.sphere(m, Vector3(0, 1.69, 0.03), Vector3(0.156, 0.135, 0.146), 7, 14, hair)
	if int(phase * 13.0) % 2 == 0:
		b.loft(m, [MeshBuilder.ring(Vector3(0, 1.725, 0.0), 0.235, 0.235, 16), MeshBuilder.ring(Vector3(0, 1.745, 0.0), 0.235, 0.235, 16)], dark)
		b.loft(m, [MeshBuilder.ring(Vector3(0, 1.74, 0.0), 0.158, 0.158, 16), MeshBuilder.ring(Vector3(0, 1.85, 0.0), 0.14, 0.14, 16), MeshBuilder.ring(Vector3(0, 1.87, 0.0), 0.1, 0.1, 16)], dark)
	_body.add_child(b.build_instance("Torso"))
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.09, 0.86, 0)
		var lb := MeshBuilder.new()
		lb.loft(m, [MeshBuilder.ring(Vector3(0, 0, 0), 0.085, 0.09, 10), MeshBuilder.ring(Vector3(0, -0.4, 0), 0.07, 0.075, 10), MeshBuilder.ring(Vector3(0, -0.78, 0), 0.058, 0.065, 10)], trousers)
		lb.loft(m, [MeshBuilder.ring(Vector3(0, -0.85, -0.04), 0.055, 0.115, 12, 2.6), MeshBuilder.ring(Vector3(0, -0.8, -0.03), 0.052, 0.1, 12, 2.4), MeshBuilder.ring(Vector3(0, -0.74, 0.0), 0.045, 0.055, 12)], Color("#4a2f22"))
		leg.add_child(lb.build_instance("Leg"))
		_body.add_child(leg)
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.235, 1.38, 0)
		var ab := MeshBuilder.new()
		ab.loft(m, [MeshBuilder.ring(Vector3(-side * 0.02, 0.04, 0), 0.045, 0.05, 10), MeshBuilder.ring(Vector3(0, -0.02, 0), 0.066, 0.07, 10), MeshBuilder.ring(Vector3(side * 0.01, -0.3, 0), 0.055, 0.058, 10), MeshBuilder.ring(Vector3(side * 0.005, -0.53, -0.02), 0.05, 0.053, 10)], coat.darkened(0.06))
		ab.sphere(m, Vector3(0, -0.57, -0.02), Vector3(0.042, 0.055, 0.048), 5, 9, skin)
		# Some carry a shopping basket.
		if side > 0.0 and int(phase * 17.0) % 2 == 1:
			ab.loft(Mats.get_mat("wood"), [MeshBuilder.ring(Vector3(0.02, -0.84, -0.02), 0.09, 0.14, 12, 3.0), MeshBuilder.ring(Vector3(0.02, -0.7, -0.02), 0.11, 0.17, 12, 3.0)], Color("#c9975a"))
			ab.tube(m, PackedVector3Array([Vector3(0.02, -0.7, -0.17), Vector3(0.01, -0.58, -0.08), Vector3(0.01, -0.58, 0.04), Vector3(0.02, -0.7, 0.13)]), 0.012, 5, Color("#a5754c"))
			ab.sphere(m, Vector3(0.02, -0.69, -0.08), Vector3(0.05, 0.045, 0.05), 5, 8, Color("#e04a3a"))
			ab.sphere(m, Vector3(0.03, -0.69, 0.04), Vector3(0.05, 0.045, 0.05), 5, 8, Color("#e8b03a"))
		arm.add_child(ab.build_instance("Arm"))
		_body.add_child(arm)
		_arms.append(arm)
	_t = phase


func _process(delta: float) -> void:
	var length := point_a.distance_to(point_b)
	if length < 0.1:
		return
	_t += delta * walk_speed / length
	var u := fmod(_t, 2.0)
	var forward := u < 1.0
	var t := u if forward else 2.0 - u
	position = point_a.lerp(point_b, t)
	var dir := (point_b - point_a).normalized() * (1.0 if forward else -1.0)
	dir.y = 0.0
	if dir.length() > 0.01:
		basis = Basis.looking_at(dir.normalized(), Vector3.UP)
	var stride := sin(_t * length / walk_speed * 6.0 * walk_speed)
	_legs[0].rotation.x = stride * 0.5
	_legs[1].rotation.x = -stride * 0.5
	_arms[0].rotation.x = -stride * 0.4
	_arms[1].rotation.x = stride * 0.4
	_body.position.y = absf(stride) * 0.04
