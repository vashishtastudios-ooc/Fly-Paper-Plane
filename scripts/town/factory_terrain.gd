class_name FactoryTerrain
extends RefCounted
## The Toy Factory's floor plan: a row of machine halls joined by short passages and two chutes,
## all along one straight run. `s` is metres down the run (= -z), `u` metres right of the axis.

const HALF_BODY := 0.2
## [name, from s, to s, middle u, half width, height, floor at start, floor at end]
const ROOMS := [
	["dock", -8.0, 124.0, 0.0, 8.0, 10.0, 0.0, 0.0],
	["pass", 124.0, 132.0, 2.5, 3.6, 7.0, 0.0, 0.0],
	["press", 132.0, 250.0, 4.0, 7.6, 10.0, 0.0, 0.0],
	["pass", 250.0, 260.0, 2.0, 3.6, 7.0, 0.0, 0.0],
	["clock", 260.0, 394.0, 0.0, 7.6, 10.5, 0.0, 0.0],
	["chute", 394.0, 424.0, 0.0, 3.8, 7.0, 0.0, -9.0],
	["paint", 424.0, 536.0, -4.0, 8.0, 10.0, -9.0, -9.0],
	["pass", 536.0, 546.0, -2.0, 3.6, 7.0, -9.0, -9.0],
	["robot", 546.0, 668.0, 0.0, 8.0, 10.0, -9.0, -9.0],
	["pass", 668.0, 678.0, 2.0, 3.6, 7.0, -9.0, -9.0],
	["belts", 678.0, 800.0, 4.0, 8.0, 10.0, -9.0, -9.0],
	["chute", 800.0, 832.0, 1.0, 3.8, 7.0, -9.0, -18.0],
	["duct", 832.0, 930.0, 0.0, 5.2, 10.4, -18.0, -18.0],
	["pass", 930.0, 940.0, -1.0, 3.6, 7.0, -18.0, -18.0],
	["laser", 940.0, 1062.0, -3.0, 7.6, 9.5, -18.0, -18.0],
	["pass", 1062.0, 1072.0, -1.0, 3.6, 7.0, -18.0, -18.0],
	["gift", 1072.0, 1182.0, 0.0, 8.6, 11.0, -18.0, -18.0],
]


static func room_index(s: float) -> int:
	for i in ROOMS.size():
		if s < ROOMS[i][2]:
			return i
	return ROOMS.size() - 1


static func room(id: String) -> Array:
	for r in ROOMS:
		if r[0] == id:
			return r
	return ROOMS[0]


static func floor_y(s: float) -> float:
	var r: Array = ROOMS[room_index(s)]
	return lerpf(r[6], r[7], clampf((s - r[1]) / (r[2] - r[1]), 0.0, 1.0))


static func centre(s: float) -> float:
	return ROOMS[room_index(s)][3]


static func ground_height(_x: float, z: float) -> float:
	return floor_y(-z)


## A point `u` metres right of the room's middle and `up` above its floor.
static func at(s: float, u := 0.0, up := 0.0) -> Vector3:
	return Vector3(centre(s) + u, floor_y(s) + up, -s)


static func out_of_bounds(p: Vector3) -> bool:
	var s := -p.z
	var r: Array = ROOMS[room_index(s)]
	return s < -9.0 or s > 1183.0 or absf(p.x - r[3]) > r[4] + 2.0 or p.y > floor_y(s) + r[5] + 3.0


## Keeps the camera inside the room it is in.
static func keep_inside(p: Vector3) -> Vector3:
	var s := clampf(-p.z, -7.4, 1181.0)
	p.z = -s
	var r: Array = ROOMS[room_index(s)]
	p.x = clampf(p.x, r[3] - r[4] + 0.5, r[3] + r[4] - 0.5)
	p.y = clampf(p.y, floor_y(s) + 0.45, floor_y(s) + r[5] - 0.6)
	return p
