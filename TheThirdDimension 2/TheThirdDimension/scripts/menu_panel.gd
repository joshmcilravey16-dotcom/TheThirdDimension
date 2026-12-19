class_name MenuPanel
extends Node3D
# The menu opened by the 3-line button. It is drawn into a SubViewport and
# shown on a floating quad that the right controller points at.

signal start_requested(map_key: String, mode: String, is_public: bool)
signal create_private_requested(map_key: String, mode: String)
signal join_private_requested(code: String)
signal join_public_requested(index: int)
signal discover_refresh_requested

const PANEL_SIZE := Vector2(1.6, 1.0)
const TABS := ["Create Public", "Create Private", "Discover", "Store", "Locker", "Friends"]

var maps_data: Dictionary = {}
var viewport: SubViewport
var quad_body: StaticBody3D
var pages: Array[Control] = []
var selected_map := "stadium"
var selected_mode := "practice"
var summary_label: Label
var code_label: Label
var code_input: LineEdit
var status_label: Label
var start_private_btn: Button
var discover_list: VBoxContainer
var pointer_was_down := false


func setup(maps: Dictionary) -> void:
	maps_data = maps

	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 800)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = PANEL_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = mat
	quad.mesh = qm
	add_child(quad)

	quad_body = StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PANEL_SIZE.x, PANEL_SIZE.y, 0.02)
	col.shape = box
	quad_body.add_child(col)
	add_child(quad_body)

	_build_ui()
	show_tab(0)


func show_tab(i: int) -> void:
	for j in pages.size():
		pages[j].visible = (j == i)
	if i == 2:
		discover_refresh_requested.emit()


func pointer_update(ctrl: XRController3D, pressed: bool) -> void:
	var from := ctrl.global_position
	var dir := -ctrl.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 5.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider != quad_body:
		return
	var local := quad_body.to_local(hit.position)
	var uv := Vector2(local.x / PANEL_SIZE.x + 0.5, 0.5 - local.y / PANEL_SIZE.y)
	var pos := uv * Vector2(viewport.size)

	var motion := InputEventMouseMotion.new()
	motion.position = pos
	viewport.push_input(motion)
	if pressed != pointer_was_down:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		viewport.push_input(click)
		pointer_was_down = pressed


func show_code(code: String) -> void:
	code_label.text = "Code: %s" % code
	start_private_btn.visible = true
	status_label.text = "Share this code with your friend."


func show_status(text: String) -> void:
	status_label.text = text


func refresh_discover(lobbies: Array) -> void:
	for c in discover_list.get_children():
		c.queue_free()
	if lobbies.is_empty():
		discover_list.add_child(_label("No open public lobbies right now.", 28))
		return
	for i in lobbies.size():
		var lobby: Dictionary = lobbies[i]
		var kind := "Match" if lobby.mode == "match" else "Practice"
		var b := _button("%s  |  %s  |  %s" % [lobby.map_name, lobby.format, kind], 26)
		b.custom_minimum_size = Vector2(900, 70)
		b.pressed.connect(func(): join_public_requested.emit(i))
		discover_list.add_child(b)


# ---------- UI construction ----------

func _build_ui() -> void:
	var root := Control.new()
	root.size = Vector2(viewport.size)
	viewport.add_child(root)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09, 1.0)
	bg.size = Vector2(viewport.size)
	root.add_child(bg)

	var side := VBoxContainer.new()
	side.position = Vector2(30, 30)
	side.add_theme_constant_override("separation", 12)
	root.add_child(side)
	for i in TABS.size():
		var b := _button(TABS[i], 30)
		b.custom_minimum_size = Vector2(250, 96)
		b.pressed.connect(show_tab.bind(i))
		side.add_child(b)

	var content := Control.new()
	content.position = Vector2(330, 30)
	content.size = Vector2(920, 740)
	root.add_child(content)
	for i in TABS.size():
		var page := Control.new()
		page.size = content.size
		page.visible = false
		content.add_child(page)
		pages.append(page)

	_build_create_public(pages[0])
	_build_create_private(pages[1])
	_build_discover(pages[2])
	_build_coming_soon(pages[3], "Store", "Coming soon")
	_build_coming_soon(pages[4], "Locker", "Coming soon")
	_build_coming_soon(pages[5], "Friends", "Coming soon")


func _build_create_public(page: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	page.add_child(v)
	v.add_child(_label("Select your map", 40))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	for key in maps_data:
		var cfg: Dictionary = maps_data[key]
		var card := VBoxContainer.new()
		var path := "res://ui/thumbs/%s.png" % key
		if ResourceLoader.exists(path):
			var tr := TextureRect.new()
			tr.texture = load(path)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(280, 160)
			card.add_child(tr)
		else:
			var swatch := ColorRect.new()
			swatch.color = cfg.ground
			swatch.custom_minimum_size = Vector2(280, 160)
			card.add_child(swatch)
		card.add_child(_label(cfg.name, 28))
		card.add_child(_label(cfg.format, 22))
		var pick := _button("Select", 26)
		pick.pressed.connect(_select_map.bind(key))
		card.add_child(pick)
		row.add_child(card)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 20)
	v.add_child(mode_row)
	mode_row.add_child(_label("Mode:", 30))
	var practice := _button("Practice", 30)
	practice.pressed.connect(_select_mode.bind("practice"))
	mode_row.add_child(practice)
	var match_btn := _button("Match (5 min)", 30)
	match_btn.pressed.connect(_select_mode.bind("match"))
	mode_row.add_child(match_btn)

	summary_label = _label("", 26)
	v.add_child(summary_label)
	var start := _button("Start Public", 34)
	start.pressed.connect(func(): start_requested.emit(selected_map, selected_mode, true))
	v.add_child(start)
	_refresh_summary()


func _build_create_private(page: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	page.add_child(row)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 18)
	row.add_child(left)
	left.add_child(_label("Host a private match", 36))
	left.add_child(_label("Uses the map and mode from Create Public.", 22))
	var create := _button("Create code", 30)
	create.pressed.connect(func(): create_private_requested.emit(selected_map, selected_mode))
	left.add_child(create)
	code_label = _label("", 56)
	left.add_child(code_label)
	start_private_btn = _button("Start match", 30)
	start_private_btn.visible = false
	start_private_btn.pressed.connect(func(): start_requested.emit(selected_map, selected_mode, false))
	left.add_child(start_private_btn)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 18)
	row.add_child(right)
	right.add_child(_label("Join a friend", 36))
	code_input = LineEdit.new()
	code_input.editable = false
	code_input.placeholder_text = "------"
	code_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_input.custom_minimum_size = Vector2(380, 70)
	code_input.add_theme_font_size_override("font_size", 40)
	right.add_child(code_input)
	var keys := GridContainer.new()
	keys.columns = 3
	keys.add_theme_constant_override("h_separation", 10)
	keys.add_theme_constant_override("v_separation", 10)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "<", "0", "OK"]:
		var kb := _button(k, 30)
		kb.custom_minimum_size = Vector2(120, 66)
		kb.pressed.connect(_on_key.bind(k))
		keys.add_child(kb)
	right.add_child(keys)
	status_label = _label("", 24)
	right.add_child(status_label)


func _build_discover(page: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	page.add_child(v)
	v.add_child(_label("Open public lobbies", 40))
	var refresh := _button("Refresh", 30)
	refresh.pressed.connect(func(): discover_refresh_requested.emit())
	v.add_child(refresh)
	discover_list = VBoxContainer.new()
	discover_list.add_theme_constant_override("separation", 10)
	v.add_child(discover_list)


func _build_coming_soon(page: Control, title: String, body: String) -> void:
	var v := VBoxContainer.new()
	page.add_child(v)
	v.add_child(_label(title, 44))
	v.add_child(_label(body, 36))


func _select_map(key: String) -> void:
	selected_map = key
	_refresh_summary()


func _select_mode(m: String) -> void:
	selected_mode = m
	_refresh_summary()


func _refresh_summary() -> void:
	var kind := "Practice" if selected_mode == "practice" else "Match (5 min)"
	summary_label.text = "Selected: %s  |  %s" % [maps_data[selected_map].name, kind]


func _on_key(k: String) -> void:
	if k == "OK":
		join_private_requested.emit(code_input.text)
	elif k == "<":
		code_input.text = code_input.text.left(maxi(0, code_input.text.length() - 1))
	elif code_input.text.length() < 6:
		code_input.text += k


func _label(text: String, font_size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l


func _button(text: String, font_size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 80)
	b.add_theme_font_size_override("font_size", font_size)
	return b
