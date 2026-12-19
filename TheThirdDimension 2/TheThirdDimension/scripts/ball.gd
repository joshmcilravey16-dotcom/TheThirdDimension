class_name Ball
extends RigidBody3D
# A football. Heavier than a real one (0.43 kg) so it feels solid to kick.

signal touched(body: Node)

const RADIUS := 0.11


func _ready() -> void:
	mass = 0.9
	linear_damp = 0.12
	angular_damp = 0.5
	contact_monitor = true
	max_contacts_reported = 4

	var mat := PhysicsMaterial.new()
	mat.bounce = 0.5
	mat.friction = 0.6
	physics_material_override = mat

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	col.shape = sphere
	add_child(col)

	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	mi.mesh = mesh   # swap for a textured football model later
	add_child(mi)

	body_entered.connect(func(b: Node) -> void: touched.emit(b))
