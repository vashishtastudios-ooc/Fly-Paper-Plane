extends Node3D
## City traffic: little cars, taxis and a red bus driving up and down the streets. Every lane is
## one steady stream (nobody ever overtakes), and each car slips out of sight behind the last
## block before it starts again. They are solid: a plane that dives into the street can hit one.

const CAR := preload("res://props/car.gd")
const COLORS := ["#c8423b", "#a9c9db", "#f2d58f", "#6d8fd6", "#b9d6a8", "#f5f0e5", "#e8774a"]

## Each: {x, dir (1 = toward +Z), speed, count, bus (bool)}.
var lanes: Array = []
var z_from := 150.0
var z_to := -290.0

var _cars: Array = []
var _t := 0.0
static var _meshes := {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var k := 0
	for lane in lanes:
		var span := z_from - z_to
		for i in int(lane.count):
			var kind := "car%d" % (k * 3 % COLORS.size())
			if k % 4 == 1:
				kind = "taxi"
			elif lane.get("bus", false) and i == 0:
				kind = "bus"
			k += 1
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			body.collision_layer = 1
			body.collision_mask = 0
			body.set_meta("kind", "car")
			var size := Vector3(1.7, 1.5, 4.2) if kind != "bus" else Vector3(2.4, 2.9, 8.6)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = size
			cs.shape = bs
			cs.position.y = size.y * 0.5 + 0.1
			body.add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh(kind)
			mi.visibility_range_end = 190.0
			body.add_child(mi)
			body.rotation.y = 0.0 if lane.dir > 0.0 else PI
			add_child(body)
			_cars.append([body, lane, span * (i + 0.35 * sin(k * 2.7)) / int(lane.count), span])
	_place()


func _physics_process(delta: float) -> void:
	_t += delta
	_place()


func _place() -> void:
	for c in _cars:
		var lane: Dictionary = c[1]
		var along := fposmod(c[2] + _t * float(lane.speed), c[3])
		var z: float = z_to + along if lane.dir > 0.0 else z_from - along
		(c[0] as Node3D).position = Vector3(lane.x, 0.02, z)


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var b := MeshBuilder.new()
	if kind == "bus":
		_bus(b)
	else:
		var car: Node = CAR.new()
		car.body_color = Color("#f2b632") if kind == "taxi" else Color(COLORS[int(kind.substr(3))])
		car._build(b)
		car.free()
		if kind == "taxi":
			# A lit sign on the roof and a checked stripe.
			b.box_at(Mats.get_mat("glow"), Vector3(0, 1.7, -0.19), Vector3(0.62, 0.17, 0.2), Color("#fff3c4"))
			for sx in [-1.0, 1.0]:
				for i in 10:
					b.box_at(Mats.get_mat("solid"), Vector3(sx * 0.862, 0.6 + 0.05 * (i % 2), -1.3 + i * 0.28), Vector3(0.012, 0.05, 0.28), Color("#2b2a2c"))
	_meshes[kind] = b.build()
	return _meshes[kind]


## A round-nosed red town bus, a cream band under the windows.
static func _bus(b: MeshBuilder) -> void:
	var paint := Mats.get_mat("metal")
	var red := Color("#c8423b")
	var cream := Color("#f6eeda")
	var along := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP)
	var body := []
	for r in [[-4.3, 1.0, 0.86], [-4.2, 1.14, 0.98], [-3.9, 1.18, 1.02], [3.8, 1.18, 1.02], [4.15, 1.13, 0.98], [4.3, 1.0, 0.84]]:
		body.append(MeshBuilder.ring(Vector3(0, 1.4, r[0]), r[1], r[2], 24, 5.0, along))
	b.loft(paint, body, red)
	b.loft(paint, [MeshBuilder.ring(Vector3(0, 2.4, 0), 1.08, 4.1, 28, 6.0), MeshBuilder.ring(Vector3(0, 2.56, 0), 0.95, 3.9, 28, 6.0), MeshBuilder.ring(Vector3(0, 2.6, 0), 0.6, 3.4, 28, 5.0)], cream)
	for sx in [-1.0, 1.0]:
		b.box_at(paint, Vector3(sx * 1.185, 1.12, 0.0), Vector3(0.02, 0.14, 7.6), cream)
		for i in 6:
			b.box_at(Mats.get_mat("window_lit"), Vector3(sx * 1.18, 1.75, -3.0 + i * 1.2), Vector3(0.03, 0.72, 0.98), Color("#8fb3cf"))
		for z in [-2.6, 2.7]:
			var across := Basis(Vector3.BACK, -PI * 0.5)
			b.cylinder(Mats.get_mat("solid"), Transform3D(across, Vector3(minf(sx * 0.95, sx * 1.22), 0.42, z)), 0.42, 0.42, 0.27, 16, Color("#252325"), true, true)
			b.sphere(paint, Vector3(sx * 1.22, 0.42, z), Vector3(0.04, 0.2, 0.2), 5, 12, Color("#dfe3e6"))
		b.sphere(Mats.get_mat("window_lit"), Vector3(sx * 0.75, 0.85, 4.24), Vector3(0.17, 0.17, 0.08), 6, 12, Color("#fff4d6"))
		b.sphere(Mats.get_mat("glow"), Vector3(sx * 0.8, 0.85, -4.24), Vector3(0.09, 0.09, 0.05), 5, 10, Color("#e05a4a"))
	b.box_at(Mats.get_mat("window_lit"), Vector3(0, 1.72, 4.25), Vector3(1.8, 0.8, 0.06), Color("#8fb3cf"))
	b.box_at(Mats.get_mat("window_lit"), Vector3(0, 1.78, -4.25), Vector3(1.5, 0.6, 0.06), Color("#8fb3cf"))
	b.box_at(Mats.get_mat("glow"), Vector3(0, 2.28, 4.2), Vector3(1.2, 0.2, 0.08), Color("#ffe7a8"))
	b.box_at(paint, Vector3(0, 0.5, 4.32), Vector3(2.1, 0.12, 0.08), Color("#dfe3e6"))
