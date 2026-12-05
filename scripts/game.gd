extends Node3D

const LANES := [-2.45, 0.0, 2.45]
const SPAWN_AHEAD := 105.0
var player: Node3D
var camera: Camera3D
var hud: CanvasLayer
var score_label: Label
var coin_label: Label
var level_label: Label
var message_label: Label
var distance := 0.0
var coins := 0
var speed := 17.0
var base_speed := 17.0
var lane := 1
var target_x := 0.0
var spawn_cursor := -35.0
var spawned: Array[Node3D] = []
var game_over := false
var turbo_time := 0.0
var swipe_start := Vector2.ZERO
var touch_active := false
var rng := RandomNumberGenerator.new()
var track_segments: Array[Node3D] = []

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_track()
	_build_player()
	_build_camera()
	_build_hud()
	_spawn_initial()
	_update_hud()

func _mat(color: Color, metallic := 0.0, roughness := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _mesh(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, scale := Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = pos
	n.scale = scale
	parent.add_child(n)
	return n

func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, _mat(color), pos)

func _sphere(parent: Node3D, radius: float, color: Color, pos: Vector3, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _mesh(parent, mesh, _mat(color, 0.0, 0.3), pos, scale)

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.53, 0.79, 0.92)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.91, 1.0)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _build_track() -> void:
	var ice := _mat(Color(0.68, 0.88, 0.96), 0.18, 0.22)
	var edge := _mat(Color(0.22, 0.66, 0.84), 0.25, 0.3)
	for i in range(8):
		var segment := Node3D.new()
		segment.position.z = -float(i) * 20.0
		add_child(segment)
		var floor_mesh := BoxMesh.new()
		floor_mesh.size = Vector3(8.8, 0.35, 20.2)
		_mesh(segment, floor_mesh, ice, Vector3(0, -0.25, -10))
		for side in [-1, 1]:
			var rail := BoxMesh.new()
			rail.size = Vector3(0.18, 0.7, 20.2)
			_mesh(segment, rail, edge, Vector3(float(side) * 4.35, 0, -10))
		for j in range(4):
			_box(segment, Vector3(0.045, 0.015, 2.5), Color(0.45, 0.75, 0.87), Vector3(0, -0.065, -float(j) * 5.0 - 2.5))
		track_segments.append(segment)
	for side in [-1, 1]:
		for i in range(18):
			var tree := Node3D.new()
			tree.position = Vector3(float(side) * rng.randf_range(7.0, 13.0), 0, -float(i) * 9.0 - 3.0)
			add_child(tree)
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.12
			trunk.bottom_radius = 0.2
			trunk.height = 1.1
			_mesh(tree, trunk, _mat(Color(0.38, 0.24, 0.16)), Vector3(0, 0.55, 0))
			for k in range(3):
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.9 - float(k) * 0.17
				cone.height = 1.55
				_mesh(tree, cone, _mat(Color(0.08, 0.42, 0.48)), Vector3(0, 1.3 + float(k) * 0.78, 0))

func _build_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0, 0.12, 0)
	add_child(player)
	var sled := CylinderMesh.new()
	sled.top_radius = 1.05
	sled.bottom_radius = 1.05
	sled.height = 0.22
	sled.radial_segments = 48
	_mesh(player, sled, _mat(Color(0.82, 0.43, 0.13), 0.05, 0.36), Vector3(0, 0.2, 0))
	var cheese := CylinderMesh.new()
	cheese.top_radius = 0.96
	cheese.bottom_radius = 0.96
	cheese.height = 0.08
	cheese.radial_segments = 48
	_mesh(player, cheese, _mat(Color(1.0, 0.72, 0.24), 0.0, 0.3), Vector3(0, 0.34, 0))
	for p in [Vector2(-0.48, -0.24), Vector2(0.32, -0.4), Vector2(0.0, 0.36), Vector2(0.58, 0.22), Vector2(-0.55, 0.42)]:
		_sphere(player, 0.12, Color(0.78, 0.12, 0.12), Vector3(p.x, 0.4, p.y), Vector3(1, 0.45, 1))
	var body := CapsuleMesh.new()
	body.radius = 0.48
	body.height = 1.65
	_mesh(player, body, _mat(Color(0.035, 0.12, 0.19), 0, 0.28), Vector3(0, 1.32, 0.12), Vector3(1, 1, 0.82))
	_sphere(player, 0.37, Color(0.94, 0.94, 0.88), Vector3(0, 1.25, -0.27), Vector3(0.88, 1.15, 0.42))
	_sphere(player, 0.39, Color(0.035, 0.12, 0.19), Vector3(0, 2.03, 0), Vector3(1, 1.02, 0.92))
	_sphere(player, 0.29, Color(0.96, 0.95, 0.88), Vector3(0, 1.96, -0.31), Vector3(0.95, 0.82, 0.42))
	for side in [-1, 1]:
		_sphere(player, 0.065, Color.WHITE, Vector3(float(side) * 0.14, 2.08, -0.61))
		_sphere(player, 0.032, Color(0.02, 0.025, 0.03), Vector3(float(side) * 0.14, 2.08, -0.665))
	var beak := PrismMesh.new()
	beak.size = Vector3(0.28, 0.17, 0.32)
	_mesh(player, beak, _mat(Color(1.0, 0.48, 0.06)), Vector3(0, 1.91, -0.67))
	for side in [-1, 1]:
		var wing := CapsuleMesh.new()
		wing.radius = 0.16
		wing.height = 0.95
		var w := _mesh(player, wing, _mat(Color(0.025, 0.09, 0.15)), Vector3(float(side) * 0.47, 1.25, 0.02), Vector3(0.72, 1, 0.65))
		w.rotation_degrees.z = float(side) * -22.0
	for j in range(3):
		_sphere(player, 0.09, Color(1.0, 0.52, 0.04), Vector3(0.24, 0.56, -0.08 + float(j) * 0.12), Vector3(1.4, 0.5, 1))

func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5.4, 10.8)
	cam.rotation_degrees = Vector3(-19, 0, 0)
	cam.fov = 66
	add_child(cam)
	cam.current = true
	camera = cam

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 24)
	panel.size = Vector2(680, 112)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.12, 0.2, 0.82)
	style.corner_radius_top_left = 28
	style.corner_radius_top_right = 28
	style.corner_radius_bottom_left = 28
	style.corner_radius_bottom_right = 28
	panel.add_theme_stylebox_override("panel", style)
	hud.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	score_label = _label("DIST 0000", 27)
	coin_label = _label("COINS 0", 27)
	level_label = _label("LEVEL 1", 25)
	row.add_child(score_label)
	row.add_child(coin_label)
	row.add_child(level_label)
	message_label = _label("SWIPE TO DODGE  •  SWIPE UP TO JUMP", 22)
	message_label.position = Vector2(0, 1160)
	message_label.size = Vector2(720, 60)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_color_override("font_color", Color(0.02, 0.15, 0.25))
	hud.add_child(message_label)

func _label(value: String, size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func _spawn_initial() -> void:
	for i in range(15):
		var z := -24.0 - float(i) * 7.5
		var selected_lane := rng.randi_range(0, 2)
		if i % 5 == 1:
			_spawn_item("turbo", selected_lane, z)
		elif i % 4 == 0:
			_spawn_item("obstacle", selected_lane, z)
		else:
			for c in range(4):
				_spawn_item("coin", selected_lane, z - float(c) * 2.0)

func _spawn_item(kind: String, lane_index: int, z_pos: float) -> void:
	var item := Node3D.new()
	item.position = Vector3(LANES[lane_index], 0, z_pos)
	item.set_meta("kind", kind)
	add_child(item)
	match kind:
		"coin":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.25
			ring.outer_radius = 0.38
			ring.rings = 12
			ring.ring_segments = 24
			_mesh(item, ring, _mat(Color(1, 0.72, 0.05), 0.7, 0.2), Vector3(0, 1.15, 0))
		"turbo":
			_box(item, Vector3(1.35, 0.13, 1.5), Color(0, 0.88, 1), Vector3(0, 0.12, 0))
			for x in [-0.35, 0.0, 0.35]:
				_box(item, Vector3(0.12, 0.05, 0.7), Color.WHITE, Vector3(x, 0.22, 0))
		"obstacle":
			_box(item, Vector3(1.45, 1.25, 1.0), Color(0.92, 0.26, 0.16), Vector3(0, 0.63, 0))
			_box(item, Vector3(1.5, 0.16, 1.08), Color(1, 0.78, 0.42), Vector3(0, 1.22, 0))
		"rival":
			_sphere(item, 0.48, Color(0.16, 0.22, 0.31), Vector3(0, 1.0, 0))
			_sphere(item, 0.38, Color(0.96, 0.91, 0.8), Vector3(0, 0.98, -0.27), Vector3(0.9, 1, 0.45))
			_sphere(item, 0.34, Color(0.12, 0.19, 0.29), Vector3(0, 1.72, 0))
			var sled := CylinderMesh.new()
			sled.top_radius = 0.9
			sled.bottom_radius = 0.9
			sled.height = 0.16
			_mesh(item, sled, _mat(Color(0.15, 0.68, 0.8)), Vector3(0, 0.16, 0))
	spawned.append(item)

func _process(delta: float) -> void:
	if game_over:
		return
	distance += speed * delta
	if turbo_time > 0:
		turbo_time -= delta
		speed = base_speed * 1.55 if turbo_time > 0 else base_speed
	player.position.x = lerp(player.position.x, target_x, min(1.0, delta * 12.0))
	camera.position.x = lerp(camera.position.x, player.position.x * 0.28, delta * 2.0)
	for segment in track_segments:
		segment.position.z += speed * delta
		if segment.position.z > 20.0:
			segment.position.z -= 160.0
	for item in spawned.duplicate():
		item.position.z += speed * delta
		var kind: String = item.get_meta("kind")
		if absf(item.position.z) < 1.15 and absf(item.position.x - player.position.x) < 1.05:
			if kind == "coin":
				coins += 1
				spawned.erase(item)
				item.queue_free()
			elif kind == "turbo":
				turbo_time = 2.8
				speed = base_speed * 1.55
				spawned.erase(item)
				item.queue_free()
				message_label.text = "TURBO BOOST!"
			elif kind == "obstacle" or kind == "rival":
				if player.position.y < 0.8:
					_end_game()
		if item.position.z > 14.0:
			spawned.erase(item)
			item.queue_free()
		if kind == "coin":
			item.rotate_y(delta * 2.5)
	_spawn_ahead()
	_update_hud()

func _spawn_ahead() -> void:
	while spawn_cursor > -distance - SPAWN_AHEAD:
		spawn_cursor -= rng.randf_range(13.0, 19.0)
		var lane_index := rng.randi_range(0, 2)
		var roll := rng.randf()
		if roll < 0.12:
			_spawn_item("turbo", lane_index, spawn_cursor)
		elif roll < 0.34:
			_spawn_item("rival" if distance > 180 else "obstacle", lane_index, spawn_cursor)
		else:
			for c in range(rng.randi_range(4, 7)):
				_spawn_item("coin", lane_index, spawn_cursor - float(c) * 1.8)

func _update_hud() -> void:
	if score_label == null:
		return
	score_label.text = "DIST %04d" % int(distance)
	coin_label.text = "COINS %d" % coins
	level_label.text = "LEVEL %d" % (1 + int(distance / 350.0))

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			swipe_start = event.position
			touch_active = true
		elif touch_active:
			_handle_swipe(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			swipe_start = event.position
			touch_active = true
		elif touch_active:
			_handle_swipe(event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_LEFT or event.keycode == KEY_A:
			_change_lane(-1)
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			_change_lane(1)
		elif event.keycode == KEY_SPACE:
			_jump()
		elif game_over and event.keycode == KEY_ENTER:
			_restart()

func _handle_swipe(end_pos: Vector2) -> void:
	var delta := end_pos - swipe_start
	touch_active = false
	if game_over:
		_restart()
	elif absf(delta.x) > 35:
		_change_lane(1 if delta.x > 0 else -1)
	elif delta.y < -45:
		_jump()

func _change_lane(direction: int) -> void:
	lane = clampi(lane + direction, 0, 2)
	target_x = LANES[lane]

func _jump() -> void:
	if player.has_meta("jumping") and player.get_meta("jumping"):
		return
	player.set_meta("jumping", true)
	var tween := create_tween()
	tween.tween_property(player, "position:y", 1.55, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(player, "position:y", 0.12, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): player.set_meta("jumping", false))

func _end_game() -> void:
	game_over = true
	message_label.text = "WIPEOUT!  TAP TO RIDE AGAIN"
	message_label.add_theme_color_override("font_color", Color(0.75, 0.08, 0.06))

func _restart() -> void:
	get_tree().reload_current_scene()
