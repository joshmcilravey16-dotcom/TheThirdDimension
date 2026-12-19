class_name Goal
extends Node3D
# A regulation goal (7.32 m x 2.44 m) with a soft-body net and a scoring sensor.

signal scored(ball: Ball)

const WIDTH := 7.32
const HEIGHT := 2.44
const DEPTH := 2.0
const POST := 0.06
const NET_COLS := 14
const NET_ROWS := 6


func _ready() -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)

	# Front frame: two posts and a crossbar.
	_frame_bar(Vector3(-WIDTH * 0.5, HEIGHT * 0.5, 0), Vector3(POST * 2, HEIGHT, POST * 2), white)
	_frame_bar(Vector3(WIDTH * 0.5, HEIGHT * 0.5, 0), Vector3(POST * 2, HEIGHT, POST * 2), white)
	_frame_bar(Vector3(0, HEIGHT, 0), Vector3(WIDTH + POST * 2, POST * 2, POST * 2), white)
	# Roof and side struts reaching back to the net.
	for x in [-WIDTH * 0.5, WIDTH * 0.5]:
		_frame_bar(Vector3(x, HEIGHT, -DEPTH * 0.5), Vector3(POST * 2, POST * 2, DEPTH), white)
	_frame_bar(Vector3(0, HEIGHT, -DEPTH), Vector3(WIDTH, POST * 2, POST * 2), white)

	add_child(_build_net())

	# Sensor just behind the goal line, covering the net volume.
	var sensor := Area3D.new()
	sensor.position = Vector3(0, HEIGHT * 0.5, -DEPTH * 0.5)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, HEIGHT, DEPTH)
	col.shape = box
	sensor.add_child(col)
	sensor.body_entered.connect(_on_body_entered)
	add_child(sensor)


func _frame_bar(pos: Vector3, bar_size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = bar_size
	box_mesh.material = mat
	mesh.mesh = box_mesh
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bar_size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _build_net() -> SoftBody3D:
	var verts := PackedVector3Array()
	for r in NET_ROWS + 1:
		for c in NET_COLS + 1:
			verts.append(Vector3(
				lerpf(-WIDTH * 0.5, WIDTH * 0.5, float(c) / NET_COLS),
				lerpf(HEIGHT, 0.0, float(r) / NET_ROWS),
				-DEPTH))

	var indices := PackedInt32Array()
	for r in NET_ROWS:
		for c in NET_COLS:
			var i := r * (NET_COLS + 1) + c
			indices.append_array([i, i + 1, i + NET_COLS + 1, i + 1, i + NET_COLS + 2, i + NET_COLS + 1])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var net := SoftBody3D.new()
	net.mesh = mesh
	net.total_mass = 0.5
	net.linear_stiffness = 0.35
	net.simulation_precision = 6
	call_deferred("_pin_net", net)
	return net


func _pin_net(net: SoftBody3D) -> void:
	# Pin the top row and both side edges to the frame; the rest hangs and swings.
	for r in NET_ROWS + 1:
		for c in NET_COLS + 1:
			if r == 0 or c == 0 or c == NET_COLS:
				net.set_point_pinned(r * (NET_COLS + 1) + c, true)


func _on_body_entered(body: Node) -> void:
	if body is Ball and not body.has_meta("scored"):
		body.set_meta("scored", true)
		scored.emit(body)
