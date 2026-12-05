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
var slide_time := 0.0
var camera_shake := 0.0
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

func _box(parent: Node3D, size: Vector3, surface: Variant, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material: Material
	if surface is Material:
		material = surface
	else:
		material = _mat(surface as Color)
	return _mesh(parent, mesh, material, pos)

func _sphere(parent: Node3D, radius: float, color: Color, pos: Vector3, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _mesh(parent, mesh, _mat(color, 0.0, 0.3), pos, scale)

func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.48, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.88, 0.98)
	sky_mat.ground_bottom_color = Color(0.35, 0.55, 0.68)
	sky_mat.ground_horizon_color = Color(0.82, 0.91, 0.98)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.background_sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.86, 0.96)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = 0.035
	add_child(sun)
	_build_distant_mountains()
func _build_track() -> void:
	var ice := _mat(Color(0.77, 0.91, 0.98), 0.22, 0.16)
	var ice_glow := _mat(Color(0.24, 0.72, 0.91), 0.3, 0.2)
	var snow := _mat(Color(0.94, 0.97, 1.0), 0.0, 0.92)
	var dark_wood := _mat(Color(0.34, 0.20, 0.13), 0.0, 0.82)
	for i in range(8):
		var segment := Node3D.new()
		segment.position.z = -float(i) * 20.0
		add_child(segment)
		var floor_mesh := BoxMesh.new()
		floor_mesh.size = Vector3(8.8, 0.42, 20.2)
		_mesh(segment, floor_mesh, ice, Vector3(0, -0.25, -10))
		var shine := BoxMesh.new()
		shine.size = Vector3(7.9, 0.018, 19.8)
		_mesh(segment, shine, _mat(Color(0.88, 0.97, 1.0, 0.78), 0.12, 0.12), Vector3(0, -0.025, -10))
		for side in [-1, 1]:
			var rail := BoxMesh.new()
			rail.size = Vector3(0.22, 0.82, 20.2)
			_mesh(segment, rail, ice_glow, Vector3(float(side) * 4.35, 0.02, -10))
			var bank := SphereMesh.new()
			bank.radius = 1.0
			bank.height = 1.0
			_mesh(segment, bank, snow, Vector3(float(side) * 5.15, -0.08, -10), Vector3(1.25, 0.55, 10.5))
		for j in range(5):
			var seam := BoxMesh.new()
			seam.size = Vector3(0.035, 0.012, 2.2)
			_mesh(segment, seam, _mat(Color(0.48, 0.76, 0.88), 0.0, 0.3), Vector3(0, -0.012, -float(j) * 4.0 - 1.0))
		for side in [-1, 1]:
			_make_snow_pine(segment, float(side) * 7.1, -3.0, 1.05 + float(i % 3) * 0.12)
			_make_snow_pine(segment, float(side) * 10.0, -13.0, 1.25)
			_make_snow_rock(segment, float(side) * 5.8, -7.5, 0.85 + float(i % 2) * 0.25)
			for fence_i in range(3):
				_box(segment, Vector3(0.12, 0.85, 0.12), dark_wood, Vector3(float(side) * 7.0, 0.4, -float(fence_i) * 1.0 - 14.0))
			_box(segment, Vector3(0.12, 0.12, 3.0), dark_wood, Vector3(float(side) * 7.0, 0.75, -15.0))
		track_segments.append(segment)
	_build_snowfall()
func _make_snow_pine(parent: Node3D, x: float, z: float, scale_factor: float) -> void:
	var tree := Node3D.new()
	tree.position = Vector3(x, 0, z)
	tree.scale = Vector3.ONE * scale_factor
	parent.add_child(tree)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.2
	trunk.height = 1.35
	_mesh(tree, trunk, _mat(Color(0.34, 0.19, 0.12), 0.0, 0.9), Vector3(0, 0.67, 0))
	for k in range(4):
		var tier := float(k)
		var green := CylinderMesh.new()
		green.top_radius = 0.0
		green.bottom_radius = 1.0 - tier * 0.13
		green.height = 1.75
		_mesh(tree, green, _mat(Color(0.035 + tier * 0.012, 0.24 + tier * 0.035, 0.32 + tier * 0.025), 0.0, 0.82), Vector3(0, 1.25 + tier * 0.68, 0))
		var snow_cap := CylinderMesh.new()
		snow_cap.top_radius = 0.0
		snow_cap.bottom_radius = 0.82 - tier * 0.12
		snow_cap.height = 0.48
		_mesh(tree, snow_cap, _mat(Color(0.94, 0.98, 1.0), 0.0, 0.95), Vector3(0, 1.72 + tier * 0.68, 0))

func _make_snow_rock(parent: Node3D, x: float, z: float, scale_factor: float) -> void:
	var rock := Node3D.new()
	rock.position = Vector3(x, 0, z)
	rock.rotation.y = rng.randf_range(-PI, PI)
	rock.scale = Vector3(scale_factor, scale_factor * 0.8, scale_factor)
	parent.add_child(rock)
	_sphere(rock, 0.9, Color(0.43, 0.56, 0.66), Vector3(0, 0.48, 0), Vector3(1.15, 0.85, 0.9))
	_sphere(rock, 0.78, Color(0.96, 0.985, 1.0), Vector3(0, 0.91, -0.04), Vector3(1.1, 0.28, 0.92))

func _build_distant_mountains() -> void:
	for side in [-1, 1]:
		for i in range(5):
			var mountain := Node3D.new()
			mountain.position = Vector3(float(side) * (18.0 + float(i) * 5.0), -1.2, -28.0 - float(i) * 18.0)
			mountain.rotation.z = rng.randf_range(-0.08, 0.08)
			add_child(mountain)
			_sphere(mountain, 1.0, Color(0.38, 0.58, 0.73), Vector3.ZERO, Vector3(5.5, 8.0 + float(i % 3), 2.0))
			_sphere(mountain, 1.0, Color(0.92, 0.97, 1.0), Vector3(0, 4.0, -0.05), Vector3(3.2, 2.0, 2.1))

func _build_snowfall() -> void:
	var flakes := CPUParticles3D.new()
	flakes.amount = 180
	flakes.lifetime = 5.0
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = Vector3(10.0, 5.0, 22.0)
	flakes.direction = Vector3(-0.08, -1.0, -0.15)
	flakes.spread = 18.0
	flakes.gravity = Vector3(0.0, -0.18, -0.4)
	flakes.initial_velocity_min = 1.2
	flakes.initial_velocity_max = 2.8
	flakes.scale_amount_min = 0.035
	flakes.scale_amount_max = 0.075
	var flake_mesh := SphereMesh.new()
	flake_mesh.radius = 0.045
	flake_mesh.height = 0.09
	flake_mesh.material = _mat(Color(1.0, 1.0, 1.0, 0.88), 0.0, 0.2)
	flakes.mesh = flake_mesh
	flakes.position = Vector3(0, 5.0, -8.0)
	add_child(flakes)

func _asset_scene(path: String) -> PackedScene:
	if ResourceLoader.exists(path):
		var resource = load(path)
		if resource is PackedScene:
			return resource
	return null

func _add_penguin_asset(parent: Node3D, scale_factor: float, tint_scarf: Color) -> void:
	var penguin_scene := _asset_scene("res://assets/penguin.glb")
	if penguin_scene != null:
		var model := penguin_scene.instantiate() as Node3D
		model.scale = Vector3.ONE * scale_factor
		model.position = Vector3(0, 0.43, 0)
		parent.add_child(model)
		return
	_build_penguin_model(parent, tint_scarf, Color(0.98, 0.88, 0.72), scale_factor)

func _build_player() -> void:
	player = Node3D.new()
	player.position = Vector3(0, 0.12, 0)
	add_child(player)
	_build_pizza_sled(player, Color(0.82, 0.16, 0.12), Color(1.0, 0.72, 0.24))
	_add_penguin_asset(player, 1.0, Color(0.90, 0.12, 0.16))

func _build_pizza_sled(parent: Node3D, rim_color: Color, cheese_color: Color) -> void:
	var pizza_scene := _asset_scene("res://assets/pizza.glb")
	if pizza_scene != null:
		var pizza_model := pizza_scene.instantiate() as Node3D
		pizza_model.scale = Vector3(7.0, 7.0, 7.0)
		pizza_model.position = Vector3(0, 0.30, 0)
		parent.add_child(pizza_model)
		return
	var base := CylinderMesh.new()
	base.top_radius = 1.08
	base.bottom_radius = 1.08
	base.height = 0.22
	base.radial_segments = 64
	_mesh(parent, base, _mat(rim_color, 0.08, 0.28), Vector3(0, 0.2, 0))
	var cheese := CylinderMesh.new()
	cheese.top_radius = 0.99
	cheese.bottom_radius = 0.99
	cheese.height = 0.075
	cheese.radial_segments = 64
	_mesh(parent, cheese, _mat(cheese_color, 0.0, 0.32), Vector3(0, 0.34, 0))
	var crust := TorusMesh.new()
	crust.inner_radius = 0.91
	crust.outer_radius = 1.02
	crust.rings = 16
	crust.ring_segments = 64
	_mesh(parent, crust, _mat(Color(0.72, 0.30, 0.08), 0.0, 0.48), Vector3(0, 0.39, 0))
	for p in [Vector2(-0.48, -0.24), Vector2(0.32, -0.4), Vector2(0.0, 0.36), Vector2(0.58, 0.22), Vector2(-0.55, 0.42), Vector2(0.12, -0.12)]:
		_sphere(parent, 0.12, Color(0.78, 0.12, 0.12), Vector3(p.x, 0.405, p.y), Vector3(1, 0.45, 1))

func _build_penguin_model(parent: Node3D, scarf_color: Color, hat_color: Color, scale_factor: float) -> void:
	var penguin := Node3D.new()
	penguin.scale = Vector3.ONE * scale_factor
	parent.add_child(penguin)
	var dark := _mat(Color(0.025, 0.085, 0.14), 0.0, 0.3)
	var belly := Color(0.96, 0.95, 0.88)
	_sphere(penguin, 0.57, Color(0.025, 0.085, 0.14), Vector3(0, 1.27, 0.08), Vector3(0.88, 1.22, 0.78))
	_sphere(penguin, 0.39, belly, Vector3(0, 1.23, -0.29), Vector3(0.91, 1.12, 0.42))
	_sphere(penguin, 0.43, Color(0.025, 0.085, 0.14), Vector3(0, 2.04, -0.02), Vector3(1.0, 1.02, 0.92))
	_sphere(penguin, 0.31, belly, Vector3(0, 1.98, -0.33), Vector3(0.96, 0.83, 0.4))
	for side in [-1, 1]:
		_sphere(penguin, 0.09, Color.WHITE, Vector3(float(side) * 0.155, 2.12, -0.625))
		_sphere(penguin, 0.043, Color(0.015, 0.02, 0.03), Vector3(float(side) * 0.155, 2.12, -0.666))
		_sphere(penguin, 0.018, Color.WHITE, Vector3(float(side) * 0.17, 2.145, -0.701))
	var beak := PrismMesh.new()
	beak.size = Vector3(0.30, 0.18, 0.32)
	_mesh(penguin, beak, _mat(Color(1.0, 0.43, 0.035), 0.0, 0.32), Vector3(0, 1.94, -0.72))
	for side in [-1, 1]:
		var wing := CapsuleMesh.new()
		wing.radius = 0.17
		wing.height = 0.95
		var w := _mesh(penguin, wing, dark, Vector3(float(side) * 0.49, 1.28, 0.02), Vector3(0.72, 1.0, 0.68))
		w.rotation_degrees.z = float(side) * -24.0
		_sphere(penguin, 0.16, Color(1.0, 0.48, 0.035), Vector3(float(side) * 0.22, 0.52, -0.22), Vector3(1.3, 0.48, 1.0))
	var scarf := TorusMesh.new()
	scarf.inner_radius = 0.34
	scarf.outer_radius = 0.47
	scarf.rings = 16
	scarf.ring_segments = 32
	_mesh(penguin, scarf, _mat(scarf_color, 0.0, 0.55), Vector3(0, 1.69, 0.02))
	var scarf_tail := CapsuleMesh.new()
	scarf_tail.radius = 0.10
	scarf_tail.height = 0.72
	var tail := _mesh(penguin, scarf_tail, _mat(scarf_color), Vector3(0.34, 1.48, -0.02), Vector3(0.8, 1.0, 0.7))
	tail.rotation_degrees.z = -22.0
	var hat_brim := CylinderMesh.new()
	hat_brim.top_radius = 0.46
	hat_brim.bottom_radius = 0.46
	hat_brim.height = 0.12
	hat_brim.radial_segments = 32
	_mesh(penguin, hat_brim, _mat(hat_color), Vector3(0, 2.43, 0.0))
	var hat_top := CylinderMesh.new()
	hat_top.top_radius = 0.30
	hat_top.bottom_radius = 0.38
	hat_top.height = 0.48
	hat_top.radial_segments = 32
	_mesh(penguin, hat_top, _mat(hat_color), Vector3(0, 2.70, 0.04))
	_sphere(penguin, 0.13, Color.WHITE, Vector3(0, 2.98, 0.04))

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
	message_label = _label("SWIPE LEFT / RIGHT TO DODGE  •  UP JUMP  •  DOWN SLIDE", 22)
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
			var obstacle_kind := rng.randi_range(0, 2)
			if obstacle_kind == 0:
				_box(item, Vector3(1.45, 1.25, 1.0), Color(0.92, 0.26, 0.16), Vector3(0, 0.63, 0))
				_box(item, Vector3(1.5, 0.16, 1.08), Color(1, 0.78, 0.42), Vector3(0, 1.22, 0))
			elif obstacle_kind == 1:
				_box(item, Vector3(1.35, 0.8, 0.9), Color(0.16, 0.48, 0.68), Vector3(0, 0.4, 0))
				_box(item, Vector3(1.42, 0.12, 0.96), Color(0.78, 0.94, 1.0), Vector3(0, 0.82, 0))
			else:
				_box(item, Vector3(1.5, 0.22, 0.9), Color(0.98, 0.48, 0.12), Vector3(0, 0.14, 0))
				for stripe_x in [-0.48, -0.16, 0.16, 0.48]:
					_box(item, Vector3(0.12, 0.04, 0.94), Color(1.0, 0.88, 0.52), Vector3(stripe_x, 0.27, 0))
		"gate":
			_box(item, Vector3(0.18, 1.75, 0.22), Color(0.12, 0.38, 0.58), Vector3(-0.66, 1.45, 0))
			_box(item, Vector3(0.18, 1.75, 0.22), Color(0.12, 0.38, 0.58), Vector3(0.66, 1.45, 0))
			_box(item, Vector3(1.5, 0.22, 0.24), Color(0.16, 0.62, 0.82), Vector3(0, 2.18, 0))
		"rival":
			_build_pizza_sled(item, Color(0.08, 0.42, 0.82), Color(0.98, 0.78, 0.28))
			var rival_colors := [Color(0.10, 0.72, 0.48), Color(0.18, 0.48, 0.92), Color(0.72, 0.22, 0.82)]
			var rival_index := rng.randi_range(0, rival_colors.size() - 1)
			_add_penguin_asset(item, 0.78, rival_colors[rival_index])
	spawned.append(item)

func _process(delta: float) -> void:
	if game_over:
		return
	distance += speed * delta
	if turbo_time > 0:
		turbo_time -= delta
		speed = base_speed * 1.55 if turbo_time > 0 else base_speed
	if slide_time > 0:
		slide_time -= delta
		if slide_time <= 0:
			player.scale.y = 1.0
	player.position.x = lerp(player.position.x, target_x, min(1.0, delta * 12.0))
	player.rotation.z = lerp(player.rotation.z, -(target_x - player.position.x) * 0.12, delta * 8.0)
	camera.position.x = lerp(camera.position.x, player.position.x * 0.28, delta * 2.0)
	if camera_shake > 0:
		camera_shake = maxf(0.0, camera_shake - delta * 2.8)
		camera.position.y = 5.4 + rng.randf_range(-camera_shake, camera_shake)
	else:
		camera.position.y = lerpf(camera.position.y, 5.4, delta * 8.0)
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
				if player.position.y < 0.8 and slide_time <= 0:
					camera_shake = 0.22
					_end_game()
			elif kind == "gate":
				if slide_time <= 0:
					camera_shake = 0.22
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
		elif roll < 0.22:
			_spawn_item("gate", lane_index, spawn_cursor)
		elif roll < 0.40:
			_spawn_item("rival" if distance > 180 else "obstacle", lane_index, spawn_cursor)
		else:
			for c in range(rng.randi_range(4, 7)):
				_spawn_item("coin", lane_index, spawn_cursor - float(c) * 1.8)

func _update_hud() -> void:
	if score_label == null:
		return
	score_label.text = "DIST %04d" % int(distance)
	coin_label.text = "COINS %d" % coins
	var current_level := 1 + int(distance / 350.0)
	level_label.text = "LEVEL %d" % current_level
	if current_level > 1 and int(distance) % 350 < 2:
		message_label.text = "LEVEL %d  •  FASTER ICE!" % current_level
		base_speed = 17.0 + float(current_level - 1) * 1.15
		if turbo_time <= 0:
			speed = base_speed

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
	elif delta.y > 45:
		_slide()

func _change_lane(direction: int) -> void:
	lane = clampi(lane + direction, 0, 2)
	target_x = LANES[lane]

func _slide() -> void:
	if player.has_meta("jumping") and player.get_meta("jumping"):
		return
	slide_time = 0.72
	player.scale.y = 0.62
	message_label.text = "NICE SLIDE!"

func _jump() -> void:
	if slide_time > 0:
		return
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
