class_name PlayerModel
extends Node3D
# Placeholder player body built from primitives. This is an original kit, not
# the VRFS model. Replace the primitives with a modelled character later.

var jersey_color := Color(0.8, 0.1, 0.1)
var shorts_color := Color(0.95, 0.95, 0.95)
var skin_color := Color(0.85, 0.66, 0.5)
var hair_color := Color(0.15, 0.1, 0.07)

var head: MeshInstance3D
var hair: MeshInstance3D
var torso: MeshInstance3D
var hips: MeshInstance3D
var arm_left: MeshInstance3D
var arm_right: MeshInstance3D
var arm_mesh: CylinderMesh


func _ready() -> void:
	head = _part(_sphere(0.11), skin_color)
	hair = _part(_sphere(0.118), hair_color)
	torso = _part(_capsule(0.17, 0.5), jersey_color)
	hips = _part(_cylinder(0.16, 0.22), shorts_color)
	arm_mesh = CylinderMesh.new()
	arm_mesh.top_radius = 0.045
	arm_mesh.bottom_radius = 0.04
	arm_mesh.height = 1.0
	arm_left = _part(arm_mesh, jersey_color)
	arm_right = _part(arm_mesh, jersey_color)


# Called every frame by game.gd. The body stands where the player stands,
# turns with the headset, and its arms reach to the hand controllers.
func update_pose(cam: Node3D, left_hand: Node3D, right_hand: Node3D) -> void:
	var yaw := cam.global_rotation.y
	var right_dir := Basis(Vector3.UP, yaw).x
	var base := Vector3(cam.global_position.x, 0.0, cam.global_position.z)
	var eye := cam.global_position

	global_transform = Transform3D(Basis(Vector3.UP, yaw), base)

	head.global_position = eye - Vector3(0, 0.08, 0)
	hair.global_position = eye - Vector3(0, 0.06, 0)
	torso.global_position = Vector3(base.x, eye.y - 0.42, base.z)
	hips.global_position = Vector3(base.x, eye.y - 0.8, base.z)

	var shoulder_l := eye + right_dir * -0.2 + Vector3(0, -0.22, 0)
	var shoulder_r := eye + right_dir * 0.2 + Vector3(0, -0.22, 0)
	_segment(arm_left, shoulder_l, left_hand.global_position)
	_segment(arm_right, shoulder_r, right_hand.global_position)


# ---------- helpers ----------

func _part(mesh: Mesh, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	mi.top_level = true   # positioned in world space
	add_child(mi)
	return mi


func _sphere(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	return m


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	return m


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	return m


# Stretches a unit-height cylinder from point a to point b.
func _segment(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var dir := (b - a) / length
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var rot := Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5)
	mi.global_transform = Transform3D(rot.scaled(Vector3(1, length, 1)), (a + b) * 0.5)
