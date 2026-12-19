extends Node3D
# Main controller: XR rig, maps, match rules and input routing.

const MATCH_SECONDS := 300.0
const MAPS := {
	"stadium": {"name": "Massive Stadium", "pitch": Vector2(40, 60), "format": "11-a-side",
		"ground": Color(0.12, 0.42, 0.18), "sky": Color(0.3, 0.4, 0.55), "walls": "stands"},
	"outdoor_2027": {"name": "Outdoor 2027", "pitch": Vector2(30, 42), "format": "7-a-side",
		"ground": Color(0.2, 0.5, 0.25), "sky": Color(0.55, 0.75, 0.95), "walls": "none"},
	"sports_hall": {"name": "Indoor Sports Hall", "pitch": Vector2(18, 26), "format": "5-a-side",
		"ground": Color(0.62, 0.45, 0.25), "sky": Color(0.04, 0.04, 0.06), "walls": "hall"},
}

var origin: XROrigin3D
var camera: XRCamera3D
var controllers: Dictionary = {}   # "left"/"right" -> XRController3D (hands)
var hands: Dictionary = {}         # "left"/"right" -> glove visual
var boots: Dictionary = {}         # "left"/"right" -> Boot
var world: Node3D
var scoreboard: Label3D
var menu: MenuPanel
var player_model: PlayerModel

var map_key := "stadium"
var mode := "practice"
var playing := false
var in_match := false
var time_left := MATCH_SECONDS
var score := [0, 0]
var gloves := false
var balls: Array[Ball] = []
var held_ball: Ball = null
var held_side := ""
var last_pos: Dictionary = {}
var hand_vel: Dictionary = {}

# Lobbies are kept on this device only. Real online lobbies need a backend.
var public_lobbies: Array = []        # [{id, map, mode, map_name, format}]
var private_lobbies: Dictionary = {}  # code -> {map, mode}
var next_lobby_id := 1
var current_lobby_id := -1


func _ready() -> void:
	_start_xr()
	_build_rig()
	world = Node3D.new()
	add_child(world)
	player_model = PlayerModel.new()
	add_child(player_model)
	load_map(map_key)
	menu = MenuPanel.new()
	add_child(menu)
	menu.setup(MAPS)
	menu.start_requested.connect(_on_menu_start)
	menu.create_private_requested.connect(_on_create_private)
	menu.join_private_requested.connect(_on_join_private)
	menu.join_public_requested.connect(_on_join_public)
	menu.discover_refresh_requested.connect(_on_discover_refresh)
	_open_menu()


func _start_xr() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
	elif xr and xr.initialize():
		get_viewport().use_xr = true
	else:
		push_error("OpenXR failed to start. Is the headset connected?")


func _build_rig() -> void:
	origin = XROrigin3D.new()
	add_child(origin)
	camera = XRCamera3D.new()
	origin.add_child(camera)

	for side in ["left", "right"]:
		# Hand controller: used for the menu, gloves and grabbing.
		var hand_ctrl := XRController3D.new()
		hand_ctrl.tracker = side + "_hand"
		origin.add_child(hand_ctrl)
		hand_ctrl.button_pressed.connect(_on_button_pressed.bind(side))
		hand_ctrl.button_released.connect(_on_button_released.bind(side))
		controllers[side] = hand_ctrl

		var glove := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.05
		sphere.height = 0.1
		glove.mesh = sphere
		glove.visible = false
		hand_ctrl.add_child(glove)
		hands[side] = glove

		# Foot tracker. Quest does not expose foot trackers by default; see README.
		var foot_ctrl := XRController3D.new()
		foot_ctrl.tracker = "/user/foot/" + side
		origin.add_child(foot_ctrl)
		var boot := Boot.new()
		boot.side = side
		boot.tracker = foot_ctrl
		add_child(boot)
		boots[side] = boot


func _process(delta: float) -> void:
	_update_hands(delta)
	_update_hips()
	player_model.update_pose(camera, controllers["left"], controllers["right"])

	if menu.visible:
		var pointer: XRController3D = controllers["right"]
		menu.pointer_update(pointer, pointer.is_button_pressed("trigger_click"))

	if in_match:
		time_left = maxf(0.0, time_left - delta)
		scoreboard.text = "HOME %d  -  %d AWAY\n%d:%02d" % [
			score[0], score[1], int(time_left) / 60, int(time_left) % 60]
		if time_left <= 0.0:
			_end_match()

	_cull_balls()


func _update_hips() -> void:
	# Legs start at the hips, a little either side of the head.
	var yaw_basis := Basis(Vector3.UP, camera.global_rotation.y)
	var hip_center := camera.global_position + Vector3(0, -0.8, 0)
	boots["left"].hip = hip_center - yaw_basis.x * 0.12
	boots["right"].hip = hip_center + yaw_basis.x * 0.12


func _update_hands(delta: float) -> void:
	for side in controllers:
		var c: XRController3D = controllers[side]
		if last_pos.has(side) and delta > 0.0:
			hand_vel[side] = (c.global_position - last_pos[side]) / delta
		last_pos[side] = c.global_position
		hands[side].visible = gloves

	if is_instance_valid(held_ball):
		var hc: XRController3D = controllers[held_side]
		held_ball.global_position = hc.global_position + hc.global_transform.basis.z * -0.1


# ---------- Input ----------

func _on_button_pressed(button: String, side: String) -> void:
	if button == "menu_button":
		if menu.visible:
			menu.visible = false
		else:
			_open_menu()
		return
	if menu.visible:
		return

	match button:
		"ax_button":        # A: spawn a ball (practice only)
			if playing and mode == "practice":
				spawn_ball(_spawn_point())
		"by_button":        # B: calibrate feet
			calibrate()
		"primary_click":    # right thumbstick press: boots <-> gloves
			if side == "right":
				set_gloves(not gloves)
		"trigger_click":    # hold a trigger in gloves to grab the ball
			_try_grab(side)


func _on_button_released(button: String, side: String) -> void:
	if button == "trigger_click" and side == held_side:
		_release_ball()


func calibrate() -> void:
	var head_yaw := camera.global_rotation.y
	for side in boots:
		boots[side].calibrate(head_yaw)
	for side in controllers:
		controllers[side].trigger_haptic_pulse("haptic", 100.0, 0.5, 0.1, 0.0)


func set_gloves(on: bool) -> void:
	gloves = on
	for side in boots:
		boots[side].set_active(not on)
	if not on:
		_release_ball()


# ---------- Ball handling ----------

func spawn_ball(pos: Vector3) -> void:
	var b := Ball.new()
	world.add_child(b)
	b.global_position = pos
	b.touched.connect(_on_ball_touched.bind(b))
	balls.append(b)


func _spawn_point() -> Vector3:
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() * 2.0
	return Vector3(camera.global_position.x, 0.3, camera.global_position.z) + fwd


func _on_ball_touched(body: Node, _ball: Ball) -> void:
	# A boot hit the ball: buzz the hand on that side.
	if body is Boot:
		var c: XRController3D = controllers[body.side]
		c.trigger_haptic_pulse("haptic", 150.0, 0.8, 0.12, 0.0)


func _try_grab(side: String) -> void:
	if not gloves or is_instance_valid(held_ball):
		return
	var hc: XRController3D = controllers[side]
	for b in balls:
		if is_instance_valid(b) and b.global_position.distance_to(hc.global_position) < 0.3:
			held_ball = b
			held_side = side
			b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			b.freeze = true
			return


func _release_ball() -> void:
	if not is_instance_valid(held_ball):
		held_ball = null
		return
	var throw_vel: Vector3 = hand_vel.get(held_side, Vector3.ZERO)
	held_ball.freeze = false
	held_ball.linear_velocity = throw_vel * 1.1
	held_ball = null
	held_side = ""


func _cull_balls() -> void:
	for b in balls.duplicate():
		if not is_instance_valid(b):
			balls.erase(b)
		elif b.global_position.y < -10.0:
			balls.erase(b)
			b.queue_free()


func _on_goal(ball: Ball, team: int) -> void:
	if in_match:
		score[team] += 1
	if held_ball == ball:
		held_ball = null
	balls.erase(ball)
	ball.queue_free()
	if in_match:
		get_tree().create_timer(2.5).timeout.connect(_respawn_after_goal)


func _respawn_after_goal() -> void:
	if in_match:
		spawn_ball(Vector3(0, 0.3, 0))


# ---------- Maps ----------

func load_map(key: String) -> void:
	map_key = key
	var cfg: Dictionary = MAPS[key]
	var pitch: Vector2 = cfg.pitch
	var ground: Color = cfg.ground

	for child in world.get_children():
		child.queue_free()
	balls.clear()
	held_ball = null

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = cfg.sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	var env_node := WorldEnvironment.new()
	env_node.environment = env
	world.add_child(env_node)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, 30, 0)
	light.shadow_enabled = false   # shadows cost frame time on Quest
	world.add_child(light)

	_add_box(Vector3(0, -0.1, 0), Vector3(pitch.x + 40, 0.2, pitch.y + 40), ground)
	_build_walls(cfg.walls, pitch)

	var half := pitch.y * 0.5
	var goal_a := Goal.new()
	goal_a.position = Vector3(0, 0, -half)
	world.add_child(goal_a)
	goal_a.scored.connect(_on_goal.bind(0))
	var goal_b := Goal.new()
	goal_b.position = Vector3(0, 0, half)
	goal_b.rotation.y = PI
	world.add_child(goal_b)
	goal_b.scored.connect(_on_goal.bind(1))

	scoreboard = Label3D.new()
	scoreboard.position = Vector3(0, 3.4, 0)
	scoreboard.font_size = 96
	scoreboard.pixel_size = 0.005
	scoreboard.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	scoreboard.no_depth_test = true
	scoreboard.visible = false
	world.add_child(scoreboard)


func _build_walls(kind: String, pitch: Vector2) -> void:
	match kind:
		"stands":   # placeholder stands; replace with a modelled stadium
			for side_sign in [-1.0, 1.0]:
				for step in 5:
					var d := pitch.x * 0.5 + 4.0 + step * 2.5
					_add_box(Vector3(side_sign * d, 0.6 + step * 1.2, 0),
						Vector3(2.5, 1.2, pitch.y + 20), Color(0.35, 0.35, 0.4))
		"hall":
			var wall := Color(0.85, 0.85, 0.8)
			_add_box(Vector3(-pitch.x * 0.5 - 1, 4, 0), Vector3(0.5, 8, pitch.y + 4), wall)
			_add_box(Vector3(pitch.x * 0.5 + 1, 4, 0), Vector3(0.5, 8, pitch.y + 4), wall)
			_add_box(Vector3(0, 4, -pitch.y * 0.5 - 1), Vector3(pitch.x + 4, 8, 0.5), wall)
			_add_box(Vector3(0, 4, pitch.y * 0.5 + 1), Vector3(pitch.x + 4, 8, 0.5), wall)
			_add_box(Vector3(0, 8, 0), Vector3(pitch.x + 4, 0.5, pitch.y + 4), wall)


func _add_box(pos: Vector3, box_size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	mesh.mesh = box
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)
	world.add_child(body)


# ---------- Match ----------

func start_match(key: String, new_mode: String) -> void:
	load_map(key)
	mode = new_mode
	playing = true
	in_match = new_mode == "match"
	score = [0, 0]
	time_left = MATCH_SECONDS
	scoreboard.visible = in_match
	if in_match:
		spawn_ball(Vector3(0, 0.3, 0))
	menu.visible = false


func _end_match() -> void:
	in_match = false
	scoreboard.text = "FULL TIME\n%d - %d" % [score[0], score[1]]
	_remove_current_lobby()
	get_tree().create_timer(6.0).timeout.connect(_open_menu)


func _open_menu() -> void:
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	menu.global_position = camera.global_position + fwd * 1.8 + Vector3(0, -0.1, 0)
	menu.global_rotation = Vector3(0, camera.global_rotation.y, 0)
	menu.visible = true


# ---------- Menu callbacks ----------

func _on_menu_start(key: String, new_mode: String, is_public: bool) -> void:
	if is_public:
		_remove_current_lobby()
		current_lobby_id = next_lobby_id
		public_lobbies.append({
			"id": next_lobby_id, "map": key, "mode": new_mode,
			"map_name": MAPS[key].name, "format": MAPS[key].format,
		})
		next_lobby_id += 1
	start_match(key, new_mode)


func _remove_current_lobby() -> void:
	var gone := current_lobby_id
	public_lobbies = public_lobbies.filter(func(l): return l.id != gone)
	current_lobby_id = -1


func _on_create_private(key: String, new_mode: String) -> void:
	var code := "%06d" % randi_range(0, 999999)
	while private_lobbies.has(code):
		code = "%06d" % randi_range(0, 999999)
	private_lobbies[code] = {"map": key, "mode": new_mode}
	menu.show_code(code)


func _on_join_private(code: String) -> void:
	if not private_lobbies.has(code):
		menu.show_status("No private match with that code.")
		return
	var lobby: Dictionary = private_lobbies[code]
	menu.show_status("Joined. Loading...")
	start_match(lobby.map, lobby.mode)


func _on_join_public(index: int) -> void:
	if index < 0 or index >= public_lobbies.size():
		return
	var lobby: Dictionary = public_lobbies[index]
	start_match(lobby.map, lobby.mode)


func _on_discover_refresh() -> void:
	menu.refresh_discover(public_lobbies)
