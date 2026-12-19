class_name Boot
extends AnimatableBody3D
# A football boot driven by a foot tracker. AnimatableBody3D is kinematic: it
# pushes the ball with real momentum, so kicks feel physical.

const BOOT_SIZE := Vector3(0.11, 0.1, 0.28)   # placeholder shape; swap for a modelled boot

var side := "left"
var tracker: XRController3D
var hip := Vector3.ZERO          # where the leg starts (set by the game each frame)
var yaw_offset := 0.0
var height_offset := 0.0
var leg: MeshInstance3D


func _ready() -> void:
	sync_to_physics = true

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = BOOT_SIZE
	col.shape = shape
	add_child(col)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = BOOT_SIZE
	mesh.mesh = box
	add_child(mesh)

	leg = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.05
	cyl.height = 1.0
	leg.mesh = cyl
	leg.top_level = true   # the leg is positioned in world space
	add_child(leg)


func _physics_process(_delta: float) -> void:
	if tracker == null or not tracker.get_has_tracking_data():
		return
	var t := tracker.global_transform
	var yaw := Basis(Vector3.UP, yaw_offset)
	global_transform = Transform3D(
		yaw * t.basis.orthonormalized(),
		t.origin + Vector3(0, height_offset, 0))
	_update_leg()


func _update_leg() -> void:
	var a := hip
	var b := global_position + Vector3(0, BOOT_SIZE.y, 0)
	var length := a.distance_to(b)
	if length < 0.05:
		return
	var dir := (b - a) / length
	var up := Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var rot := Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, -PI * 0.5)
	leg.global_transform = Transform3D(rot.scaled(Vector3(1, length, 1)), (a + b) * 0.5)


# Called when the player presses B. Lines the boots up with the floor and
# with the direction the player is facing.
func calibrate(head_yaw: float) -> void:
	if tracker == null:
		return
	yaw_offset = head_yaw - tracker.global_transform.basis.get_euler().y
	height_offset = BOOT_SIZE.y * 0.5 - tracker.global_position.y


# Gloves replace the boots: hide them and stop them from touching the ball.
func set_active(on: bool) -> void:
	visible = on
	leg.visible = on
	collision_layer = 1 if on else 0
