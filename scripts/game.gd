extends Node3D

const SPEED := 4.2
const RUN_SPEED := 6.2
const ATTACK_RANGE := 3.4

var player: CharacterBody3D
var camera_pivot: Node3D
var camera: Camera3D
var enemies: Array[CharacterBody3D] = []
var health := 100
var mana := 100
var xp := 0
var level := 1
var attack_cooldown := 0.0
var magic_cooldown := 0.0
var dodge_cooldown := 0.0
var move_touch := Vector2.ZERO
var hud_label: Label
var message_label: Label
var quest_label: Label
var touch_joystick: VirtualJoystick
var sword_pivot: Node3D
var settings_panel: PanelContainer
var camera_sensitivity := 0.0022
var move_sensitivity := 1.0
var camera_touch_index := -1
var hero_animator: AnimationPlayer
var hero_animation_state := ""

class VirtualJoystick extends Control:
	signal moved(value: Vector2)
	var value := Vector2.ZERO
	var active := false
	var touch_index := -1
	const OUTER_RADIUS := 72.0
	const KNOB_RADIUS := 27.0
	const DEAD_ZONE := 0.12
	func _ready() -> void:
		custom_minimum_size = Vector2(176, 176)
		size = Vector2(176, 176)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and not active:
				active = true
				touch_index = event.index
				_update_value(event.position)
			elif not event.pressed and active and event.index == touch_index:
				_reset()
		elif event is InputEventScreenDrag and active and event.index == touch_index:
			_update_value(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			active = event.pressed
			if active:
				_update_value(event.position)
			else:
				_reset()
		elif event is InputEventMouseMotion and active and touch_index == -1:
			_update_value(event.position)
	func _reset() -> void:
		active = false
		touch_index = -1
		value = Vector2.ZERO
		moved.emit(value)
		queue_redraw()
	func _update_value(point: Vector2) -> void:
		var center := size * 0.5
		var offset := point - center
		var distance := offset.length()
		var raw := offset / OUTER_RADIUS
		if distance > OUTER_RADIUS:
			raw = offset.normalized()
		var magnitude := clampf(raw.length(), 0.0, 1.0)
		if magnitude < DEAD_ZONE:
			value = Vector2.ZERO
		else:
			var scaled := (magnitude - DEAD_ZONE) / (1.0 - DEAD_ZONE)
			value = raw.normalized() * scaled
		moved.emit(value)
		queue_redraw()
	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, OUTER_RADIUS, Color(0.015,0.045,0.11,0.72))
		draw_arc(center, OUTER_RADIUS, 0.0, TAU, 72, Color(0.35,0.72,1.0,0.9), 4.0, true)
		draw_arc(center, OUTER_RADIUS * DEAD_ZONE, 0.0, TAU, 48, Color(0.45,0.65,0.82,0.28), 2.0, true)
		draw_circle(center + value * (OUTER_RADIUS - KNOB_RADIUS), KNOB_RADIUS, Color(0.12,0.48,0.92,0.98))
		draw_arc(center + value * (OUTER_RADIUS - KNOB_RADIUS), KNOB_RADIUS, 0.0, TAU, 48, Color(0.82,0.95,1.0), 3.0, true)

func _ready() -> void:
	_load_settings()
	_setup_input()
	_build_world()
	_build_player()
	_build_enemies()
	_build_hud()
	_update_hud()

func _setup_input() -> void:
	for action in ["move_forward","move_back","move_left","move_right","attack","magic","run","jump","dodge"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var keys := {"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"attack":[KEY_SPACE],"magic":[KEY_Q],"run":[KEY_SHIFT],"jump":[KEY_E],"dodge":[KEY_CTRL]}
	for action in keys:
		for keycode in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			InputMap.action_add_event(action,ev)

func _mat(color: Color, metallic := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, rotation := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.rotation_degrees = rotation
	node.material_override = _mat(color,0.12,0.78)
	parent.add_child(node)
	return node

func _sphere(parent: Node3D, pos: Vector3, scale: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.scale = scale
	node.material_override = _mat(color)
	parent.add_child(node)
	return node

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)
	return node

func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035,0.10,0.25)
	sky_mat.sky_horizon_color = Color(0.62,0.76,0.92)
	sky_mat.ground_bottom_color = Color(0.10,0.15,0.20)
	sky_mat.ground_horizon_color = Color(0.48,0.58,0.62)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58,0.70,0.92)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.48,0.64,0.78)
	env.fog_density = 0.006
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-32,0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	# Large meadow, winding stone road and a reflective blue river.
	var ground := StaticBody3D.new()
	add_child(ground)
	var ground_visual := MeshInstance3D.new()
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(180,0.24,180)
	ground_visual.mesh = ground_mesh
	ground_visual.position.y = -0.12
	ground_visual.material_override = _mat(Color(0.16,0.34,0.20))
	ground.add_child(ground_visual)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(180,1,180)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground.add_child(ground_collision)

	# Rolling hills and a distant ring of dramatic mountains.
	for i in range(18):
		var angle := TAU * float(i) / 18.0
		var p := Vector3(cos(angle)*58.0,-2.0,sin(angle)*58.0-20.0)
		_sphere(self,p,Vector3(17.0,10.0,13.0),Color(0.16,0.31,0.25))
	for i in range(13):
		var x := -76.0 + float(i)*12.5
		var height := 17.0 + float((i*7)%5)*4.0
		var mountain := _sphere(self,Vector3(x,height*0.38,-78.0-float(i%3)*8.0),Vector3(13.0,height,10.0),Color(0.24,0.34,0.43))
		mountain.rotation_degrees.z = float((i%3)-1)*7.0
		_sphere(self,Vector3(x,height*0.82,-78.0-float(i%3)*8.0),Vector3(5.0,5.0,4.0),Color(0.72,0.80,0.87))

	# Main stone path toward the village.
	for i in range(22):
		var z := 8.0 - float(i)*4.0
		_box(self,Vector3(0,0.035,z),Vector3(4.8,0.10,3.6),Color(0.39,0.43,0.47),Vector3(0,0,0))
		for side in [-1.0,1.0]:
			_box(self,Vector3(side*2.0,0.09,z),Vector3(0.08,0.06,3.3),Color(0.62,0.66,0.68))

	# River and waterfalls in the far valley.
	var water := _box(self,Vector3(24,0.02,-31),Vector3(11,0.06,112),Color(0.04,0.36,0.58))
	water.material_override = _mat(Color(0.05,0.42,0.68),0.45,0.18)
	for i in range(5):
		_box(self,Vector3(19.0+float(i)*2.2,0.06,-70),Vector3(1.5,0.1,6),Color(0.35,0.78,0.92))

	# Large stone entrance arch framing the village road.
	for side in [-1.0,1.0]:
		_box(self,Vector3(side*5.1,2.25,-5.0),Vector3(0.85,4.5,0.95),Color(0.42,0.47,0.55))
		_box(self,Vector3(side*5.1,4.65,-5.0),Vector3(1.35,0.35,1.4),Color(0.20,0.34,0.55))
		_box(self,Vector3(side*5.1,5.05,-5.0),Vector3(1.05,0.45,1.1),Color(0.55,0.68,0.82))
		_cylinder(self,Vector3(side*5.1,5.55,-5.0),0.18,0.65,Color(0.22,0.68,1.0))
	_box(self,Vector3(0,4.55,-5.0),Vector3(9.5,0.65,1.0),Color(0.30,0.39,0.55))
	_box(self,Vector3(0,4.92,-5.0),Vector3(8.8,0.12,1.1),Color(0.72,0.80,0.91))
	# Fantasy village with timber houses, blue roofs, lanterns and a gate.
	for i in range(7):
		var side := -1.0 if i%2==0 else 1.0
		var x := side*(9.0+float(i%3)*3.0)
		var z := -8.0-float(i)*8.5
		_add_house_collision(Vector3(x,0,z),Vector3(5.4,2.7,5.0))
		_box(self,Vector3(x,1.35,z),Vector3(5.4,2.7,5.0),Color(0.58,0.43,0.29))
		_box(self,Vector3(x-1.35,3.18,z),Vector3(3.35,0.38,6.1),Color(0.08,0.20,0.38),Vector3(0,0,-25))
		_box(self,Vector3(x+1.35,3.18,z),Vector3(3.35,0.38,6.1),Color(0.08,0.20,0.38),Vector3(0,0,25))
		_box(self,Vector3(x,3.86,z),Vector3(0.35,0.18,6.2),Color(0.12,0.29,0.52))
		_box(self,Vector3(x,1.2,z-2.56),Vector3(1.0,1.8,0.12),Color(0.18,0.11,0.08))
		_box(self,Vector3(x-1.5,1.8,z-2.62),Vector3(0.65,0.65,0.08),Color(0.38,0.72,0.92))
		_cylinder(self,Vector3(x+2.2,1.1,z-3.0),0.12,1.7,Color(0.24,0.17,0.11))
		_sphere(self,Vector3(x+2.2,2.0,z-3.0),Vector3(0.22,0.22,0.22),Color(1.0,0.73,0.28))

	# Tall castle spires on the far horizon.
	for i in range(5):
		var x := -13.0+float(i)*6.5
		var h := 13.0+float((i*3)%4)*4.0
		_box(self,Vector3(x,h*0.5,-92),Vector3(4.0,h,4.0),Color(0.40,0.48,0.62))
		_box(self,Vector3(x,h+1.0,-92),Vector3(5.5,1.2,5.5),Color(0.15,0.26,0.48))
		var spire := MeshInstance3D.new()
		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.0
		cone_mesh.bottom_radius = 2.0
		cone_mesh.height = 5.0
		spire.mesh = cone_mesh
		spire.position = Vector3(x,h+4.0,-92)
		spire.material_override = _mat(Color(0.12,0.22,0.42))
		add_child(spire)

	# Forest framing the playable area.
	for i in range(54):
		var angle := TAU*float(i)/54.0
		var radius := 30.0+float(i%4)*3.0
		var p := Vector3(cos(angle)*radius,0,sin(angle)*radius-24.0)
		_cylinder(self,p+Vector3(0,2.0,0),0.34,4.0,Color(0.22,0.12,0.07))
		_sphere(self,p+Vector3(0,5.0,0),Vector3(2.3,3.0,2.3),Color(0.07,0.27,0.15))
		_sphere(self,p+Vector3(0,6.4,0),Vector3(1.8,2.0,1.8),Color(0.10,0.36,0.20))

	# Stone lanterns and glowing crystals near the road.
	for z in [-8.0,-20.0,-32.0,-44.0]:
		for side in [-1.0,1.0]:
			_box(self,Vector3(side*4.4,0.65,z),Vector3(0.55,1.3,0.55),Color(0.32,0.37,0.43))
			_box(self,Vector3(side*4.4,1.38,z),Vector3(0.9,0.18,0.9),Color(0.20,0.27,0.37))
			_sphere(self,Vector3(side*4.4,1.65,z),Vector3(0.18,0.28,0.18),Color(0.24,0.72,1.0))

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Aether"
	player.position = Vector3(0,0.08,5)
	add_child(player)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.65
	collision.shape = capsule
	collision.position.y = 1.32
	player.add_child(collision)

	var model: PackedScene = load("res://assets/Aether_Rigged.glb")
	if model == null:
		model = load("res://assets/Anime_RPG_Hero.glb")
	if model:
		var hero := model.instantiate() as Node3D
		hero.name = "Aether_Rigged_3D_Model"
		player.add_child(hero)
		_align_model_feet_to_ground(hero)
		hero_animator = _find_animation_player(hero)
		_play_hero_animation(["idle","stand","breathing"])
	else:
		_sphere(player,Vector3(0,1.5,0),Vector3(0.45,0.8,0.35),Color(0.08,0.25,0.55))

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0,2.15,0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0,2.75,5.6)
	camera.rotation_degrees.x = -19
	camera.fov = 64
	camera.current = true
	camera_pivot.add_child(camera)
	camera_pivot.rotation.y = 0.0
	_build_sword()

func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null

func _play_hero_animation(preferred_words: Array[String]) -> void:
	if not is_instance_valid(hero_animator):
		return
	var names := hero_animator.get_animation_list()
	for word in preferred_words:
		for animation_name in names:
			if String(animation_name).to_lower().contains(word):
				if hero_animation_state != String(animation_name):
					hero_animator.play(animation_name)
					hero_animation_state = String(animation_name)
				return
	if not names.is_empty() and hero_animation_state != String(names[0]):
		hero_animator.play(names[0])
		hero_animation_state = String(names[0])

func _align_model_feet_to_ground(root: Node3D) -> void:
	# Calculate the imported GLB's lowest visible point and align it to ground level.
	var found := false
	var bounds := AABB()
	var inverse_root := root.global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_node := current as MeshInstance3D
			if mesh_node.mesh:
				var local_box := mesh_node.get_aabb()
				var relative := inverse_root * mesh_node.global_transform
				for ix in range(2):
					for iy in range(2):
						for iz in range(2):
							var corner := local_box.position + Vector3(local_box.size.x * ix, local_box.size.y * iy, local_box.size.z * iz)
							var point := relative * corner
							if not found:
								bounds = AABB(point, Vector3.ZERO)
								found = true
							else:
								bounds = bounds.expand(point)
		for child in current.get_children():
			stack.append(child)
	if found:
		root.position.y -= bounds.position.y

func _spawn_enemy(pos: Vector3, boss := false) -> void:
	var enemy := CharacterBody3D.new()
	enemy.position = pos
	enemy.set_meta("hp",180 if boss else 70)
	enemy.set_meta("boss",boss)
	enemy.set_meta("attack_timer",0.0)
	enemy.set_meta("phase",randf_range(0.0,TAU))
	add_child(enemy)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.62 if boss else 0.46
	shape.height = 2.45 if boss else 1.9
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = shape.height*0.5
	enemy.add_child(collision)
	if boss:
		_build_ashguard_brute(enemy)
	else:
		_build_frostfang(enemy)
	enemies.append(enemy)

func _build_frostfang(enemy: Node3D) -> void:
	var hide := Color(0.045,0.11,0.19)
	var armor := Color(0.12,0.31,0.43)
	var ice := Color(0.22,0.82,1.0)
	_sphere(enemy,Vector3(0,0.92,0.05),Vector3(0.48,0.43,0.82),hide)
	_sphere(enemy,Vector3(0,1.25,-0.48),Vector3(0.38,0.36,0.42),armor)
	_sphere(enemy,Vector3(0,1.32,-0.78),Vector3(0.28,0.22,0.26),hide)
	for side in [-1.0,1.0]:
		var leg := _cylinder(enemy,Vector3(side*0.30,0.36,-0.30),0.13,0.68,hide)
		leg.rotation_degrees.z = side*13.0
		_sphere(enemy,Vector3(side*0.30,0.10,-0.47),Vector3(0.19,0.11,0.25),armor)
		var horn := _cylinder(enemy,Vector3(side*0.22,1.72,-0.43),0.085,0.58,ice)
		horn.rotation_degrees.z = side*28.0
		_sphere(enemy,Vector3(side*0.15,1.37,-0.99),Vector3(0.055,0.055,0.035),Color(0.15,1.0,1.0))
	for i in range(4):
		var spike := _cylinder(enemy,Vector3(0,1.40-float(i)*0.12,0.12+float(i)*0.30),0.10,0.34,ice)
		spike.rotation_degrees.x = 90
		spike.rotation_degrees.z = 90
	_sphere(enemy,Vector3(0,0.95,0.90),Vector3(0.12,0.13,0.65),armor)

func _build_ashguard_brute(enemy: Node3D) -> void:
	var obsidian := Color(0.075,0.045,0.075)
	var armor := Color(0.25,0.075,0.09)
	var lava := Color(1.0,0.22,0.035)
	_sphere(enemy,Vector3(0,1.35,0),Vector3(0.72,0.78,0.48),obsidian)
	_sphere(enemy,Vector3(0,2.05,-0.08),Vector3(0.48,0.48,0.42),armor)
	_sphere(enemy,Vector3(0,2.0,-0.45),Vector3(0.31,0.22,0.10),lava)
	for side in [-1.0,1.0]:
		_sphere(enemy,Vector3(side*0.54,1.85,0),Vector3(0.34,0.40,0.40),armor)
		var arm := _cylinder(enemy,Vector3(side*0.73,1.23,-0.05),0.19,0.86,obsidian)
		arm.rotation_degrees.z = side*18.0
		_sphere(enemy,Vector3(side*0.78,0.80,-0.12),Vector3(0.24,0.20,0.25),armor)
		var leg := _cylinder(enemy,Vector3(side*0.30,0.35,0.02),0.20,0.72,obsidian)
		leg.rotation_degrees.z = side*5.0
		var horn := _cylinder(enemy,Vector3(side*0.30,2.48,-0.08),0.13,0.70,armor)
		horn.rotation_degrees.z = side*25.0
		_sphere(enemy,Vector3(side*0.16,2.08,-0.51),Vector3(0.07,0.06,0.035),lava)
	for i in range(3):
		_box(enemy,Vector3(0,1.20+float(i)*0.22,-0.47),Vector3(0.12,0.09,0.06),lava)
	_sphere(enemy,Vector3(0,1.52,0.47),Vector3(0.14,0.14,0.52),armor)

func _build_enemies() -> void:
	_spawn_enemy(Vector3(-6,0,-13))
	_spawn_enemy(Vector3(6,0,-19))
	_spawn_enemy(Vector3(-10,0,-28))
	_spawn_enemy(Vector3(10,0,-37))
	_spawn_enemy(Vector3(0,0,-46))
	_spawn_enemy(Vector3(0,0,-59),true)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18,16)
	panel.custom_minimum_size = Vector2(255,104)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015,0.035,0.09,0.82)
	panel_style.border_color = Color(0.20,0.64,1.0,0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel",panel_style)
	layer.add_child(panel)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size",17)
	hud_label.add_theme_color_override("font_color",Color(0.86,0.95,1))
	panel.add_child(hud_label)

	quest_label = Label.new()
	quest_label.text = "MAIN QUEST\nReach the village • Defeat the Demon Army"
	quest_label.position = Vector2(0,16)
	quest_label.anchor_left = 1.0
	quest_label.anchor_right = 1.0
	quest_label.offset_left = -340
	quest_label.offset_right = -18
	quest_label.add_theme_font_size_override("font_size",15)
	quest_label.add_theme_color_override("font_color",Color(0.88,0.94,1))
	quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layer.add_child(quest_label)

	message_label = Label.new()
	message_label.text = "AETHER • THE CHOSEN HERO"
	message_label.position = Vector2(0,132)
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.offset_left = -210
	message_label.offset_right = 210
	message_label.add_theme_font_size_override("font_size",18)
	message_label.add_theme_color_override("font_color",Color(0.55,0.84,1))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(message_label)

	var controls := Control.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(controls)
	touch_joystick = VirtualJoystick.new()
	touch_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	touch_joystick.position = Vector2(24,-202)
	touch_joystick.size = Vector2(176,176)
	touch_joystick.moved.connect(func(v: Vector2): move_touch = v)
	controls.add_child(touch_joystick)

	_add_action_button(controls,"ATK",Vector2(-112,-118),Color(0.12,0.35,0.78),"attack")
	_add_action_button(controls,"MAGIC",Vector2(-220,-202),Color(0.32,0.16,0.72),"magic")
	_add_action_button(controls,"DODGE",Vector2(-220,-94),Color(0.12,0.45,0.58),"dodge")
	_add_action_button(controls,"JUMP",Vector2(-112,-220),Color(0.10,0.48,0.40),"jump")
	_add_action_button(controls,"RUN",Vector2(-326,-112),Color(0.24,0.30,0.42),"run")
	_build_settings(layer)

func _add_action_button(parent: Control, caption: String, offset: Vector2, color: Color, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = Vector2(88,72)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.position = offset
	button.add_theme_font_size_override("font_size",15)
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.12)
	style.border_color = color.lightened(0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	button.add_theme_stylebox_override("normal",style)
	button.add_theme_stylebox_override("pressed",style)
	button.button_down.connect(func(): Input.action_press(action))
	button.button_up.connect(func(): Input.action_release(action))
	parent.add_child(button)

func _input(event: InputEvent) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x > viewport_size.x * 0.42 and event.position.y < viewport_size.y * 0.76:
			camera_touch_index = event.index
		elif not event.pressed and event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_index:
		var scale_factor := 0.004 * camera_sensitivity
		camera_pivot.rotation.y -= event.relative.x * scale_factor
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * scale_factor * 0.65, -0.72, -0.10)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_pivot.rotation.y -= event.relative.x * 0.006 * camera_sensitivity * 450.0
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.004 * camera_sensitivity * 450.0, -0.72, -0.10)

func _physics_process(delta: float) -> void:
	attack_cooldown=maxf(0.0,attack_cooldown-delta)
	magic_cooldown=maxf(0.0,magic_cooldown-delta)
	dodge_cooldown=maxf(0.0,dodge_cooldown-delta)
	var keys := Vector2(Input.get_action_strength("move_right")-Input.get_action_strength("move_left"),Input.get_action_strength("move_back")-Input.get_action_strength("move_forward"))
	var input_dir := Vector2(move_touch.x*move_sensitivity+keys.x,move_touch.y*move_sensitivity+keys.y)
	if input_dir.length()>1.0:
		input_dir=input_dir.normalized()
	var forward := -camera_pivot.global_basis.z
	forward.y=0
	forward=forward.normalized()
	var right := camera_pivot.global_basis.x
	right.y=0
	right=right.normalized()
	var direction := (right*input_dir.x+forward*(-input_dir.y)).normalized()
	var speed := RUN_SPEED if Input.is_action_pressed("run") else SPEED
	if Input.is_action_just_pressed("dodge") and dodge_cooldown<=0.0 and direction.length()>0.1:
		dodge_cooldown=1.0
		player.velocity.x=direction.x*10.0
		player.velocity.z=direction.z*10.0
	elif direction.length()>0.05:
		player.velocity.x=direction.x*speed
		player.velocity.z=direction.z*speed
		player.rotation.y=lerp_angle(player.rotation.y,atan2(-direction.x,-direction.z),delta*10.0)
		_play_hero_animation(["run","walk"])
	else:
		player.velocity.x=move_toward(player.velocity.x,0,SPEED*5*delta)
		player.velocity.z=move_toward(player.velocity.z,0,SPEED*5*delta)
		_play_hero_animation(["idle","stand","breathing"])
	if Input.is_action_just_pressed("jump") and player.is_on_floor():
		player.velocity.y=8.0
	if not player.is_on_floor():
		player.velocity.y-=22.0*delta
	else:
		player.velocity.y=maxf(0.0,player.velocity.y)
	player.move_and_slide()
	if Input.is_action_just_pressed("attack") and attack_cooldown<=0.0:
		_sword_attack()
	if Input.is_action_just_pressed("magic") and magic_cooldown<=0.0 and mana>=20:
		_magic_attack()
	_update_enemies(delta)

func _sword_attack() -> void:
	attack_cooldown=0.55
	_play_sword_swing()
	var target := _nearest_enemy(ATTACK_RANGE)
	if target:
		_damage_enemy(target,35)
		message_label.text="Aether • Azure sword strike!"
	else:
		message_label.text="No enemy in sword range."

func _magic_attack() -> void:
	magic_cooldown=1.6
	mana-=20
	var target := _nearest_enemy(12.0)
	if target:
		_magic_visual(target.global_position)
		_damage_enemy(target,65)
		message_label.text="Aether • Thunder Strike!"
	else:
		_magic_visual(player.global_position - player.global_basis.z*5.0)
		message_label.text="Magic energy released!"
	_update_hud()

func _nearest_enemy(max_distance: float) -> CharacterBody3D:
	var best: CharacterBody3D=null
	var best_distance := max_distance
	for enemy in enemies:
		if is_instance_valid(enemy):
			var distance := player.global_position.distance_to(enemy.global_position)
			var to_enemy := (enemy.global_position-player.global_position).normalized()
			var facing_dot := (-player.global_basis.z).dot(to_enemy)
			if distance<best_distance and facing_dot>-0.15:
				best_distance=distance
				best=enemy
	return best

func _damage_enemy(enemy: CharacterBody3D, amount: int) -> void:
	var hp: int=int(enemy.get_meta("hp"))-amount
	enemy.set_meta("hp",hp)
	_enemy_hit_effect(enemy)
	if hp<=0:
		var boss: bool=bool(enemy.get_meta("boss"))
		enemies.erase(enemy)
		enemy.queue_free()
		xp+=100 if boss else 25
		if xp>=level*100:
			xp-=level*100
			level+=1
			health=mini(100,health+20)
			mana=mini(100,mana+30)
			message_label.text="LEVEL UP • Aether is now level %d!" % level
		else:
			message_label.text="Enemy defeated • XP gained!"
	else:
		message_label.text="Enemy hit • HP remaining: %d" % hp
	_update_hud()

func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance := enemy.global_position.distance_to(player.global_position)
		if distance<16.0 and distance>1.8:
			var dir := (player.global_position-enemy.global_position).normalized()
			enemy.velocity.x=dir.x*(1.65 if not enemy.get_meta("boss") else 2.0)
			enemy.velocity.z=dir.z*(2.2 if not enemy.get_meta("boss") else 2.8)
			enemy.rotation.y=atan2(-dir.x,-dir.z)
		else:
			enemy.velocity.x=move_toward(enemy.velocity.x,0,8*delta)
			enemy.velocity.z=move_toward(enemy.velocity.z,0,8*delta)
		if not enemy.is_on_floor():
			enemy.velocity.y-=22.0*delta
		else:
			enemy.velocity.y=0
		enemy.move_and_slide()
		var timer := float(enemy.get_meta("attack_timer"))-delta
		if distance<=2.1 and timer<=0.0:
			_enemy_attack_visual(enemy)
			health=maxi(0,health-(14 if enemy.get_meta("boss") else 6))
			timer=1.2
			_update_hud()
			if health<=0:
				message_label.text="Aether has fallen • Restart to try again."
		enemy.set_meta("attack_timer",timer)

func _update_hud() -> void:
	if is_instance_valid(hud_label):
		hud_label.text="AETHER  •  LEVEL %d\nHP  %d / 100\nMP  %d / 100\nXP  %d  •  ENEMIES %d" % [level,health,mana,xp,enemies.size()]


func _add_house_collision(pos: Vector3, dimensions: Vector3) -> void:
	# Split wall colliders leave an actual doorway in the front wall.
	var body := StaticBody3D.new()
	body.name = "HouseSolidCollision"
	body.position = pos
	add_child(body)
	var wall := 0.22
	var door_width := 1.25
	var front_z := -dimensions.z * 0.5
	var segments := [
		[Vector3(0,dimensions.y*0.5,dimensions.z*0.5),Vector3(dimensions.x,dimensions.y,wall)],
		[Vector3(-dimensions.x*0.5,dimensions.y*0.5,0),Vector3(wall,dimensions.y,dimensions.z)],
		[Vector3(dimensions.x*0.5,dimensions.y*0.5,0),Vector3(wall,dimensions.y,dimensions.z)],
		[Vector3(-(dimensions.x+door_width)*0.25,dimensions.y*0.5,front_z),Vector3((dimensions.x-door_width)*0.5,dimensions.y,wall)],
		[Vector3((dimensions.x+door_width)*0.25,dimensions.y*0.5,front_z),Vector3((dimensions.x-door_width)*0.5,dimensions.y,wall)]
	]
	for segment in segments:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = segment[1]
		shape_node.shape = shape
		shape_node.position = segment[0]
		body.add_child(shape_node)

func _build_sword() -> void:
	sword_pivot = Node3D.new()
	sword_pivot.name = "AzureSwordPivot"
	sword_pivot.position = Vector3(0.48,1.42,-0.10)
	sword_pivot.rotation_degrees = Vector3(0,0,-12)
	player.add_child(sword_pivot)
	var grip := _cylinder(sword_pivot,Vector3(0,0.0,0),0.055,0.34,Color(0.08,0.10,0.18))
	grip.rotation_degrees.z = 90
	_box(sword_pivot,Vector3(0,0.20,0),Vector3(0.38,0.07,0.09),Color(0.72,0.82,0.96))
	var blade := _box(sword_pivot,Vector3(0,0.83,0),Vector3(0.14,1.15,0.055),Color(0.30,0.82,1.0))
	var blade_mat := _mat(Color(0.30,0.82,1.0),0.8,0.16)
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.05,0.42,1.0)
	blade_mat.emission_energy_multiplier = 1.8
	blade.material_override = blade_mat
	_box(sword_pivot,Vector3(0,1.38,0),Vector3(0.22,0.10,0.075),Color(0.80,0.90,1.0))

func _play_sword_swing() -> void:
	if not is_instance_valid(sword_pivot):
		return
	var swing := create_tween()
	swing.tween_property(sword_pivot,"rotation:z",-1.25,0.08).from(0.75)
	swing.tween_property(sword_pivot,"rotation:z",0.95,0.16)
	swing.tween_property(sword_pivot,"rotation:z",0.0,0.12)
	var slash := MeshInstance3D.new()
	var slash_mesh := SphereMesh.new()
	slash_mesh.radius = 1.0
	slash_mesh.height = 0.16
	slash.mesh = slash_mesh
	slash.scale = Vector3(1.35,0.07,0.12)
	slash.position = Vector3(0,1.45,-1.0)
	slash.rotation_degrees.z = -28
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.25,0.78,1.0,0.88)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.emission_enabled = true
	glow.emission = Color(0.10,0.55,1.0)
	glow.emission_energy_multiplier = 3.0
	slash.material_override = glow
	player.add_child(slash)
	var fade := create_tween()
	fade.tween_property(slash,"scale",Vector3(1.8,0.015,0.06),0.22)
	fade.tween_callback(slash.queue_free)

func _enemy_hit_effect(enemy: CharacterBody3D) -> void:
	enemy.velocity += (enemy.global_position-player.global_position).normalized()*3.5
	for child in enemy.get_children():
		if child is MeshInstance3D:
			var mesh := child as MeshInstance3D
			var original = mesh.material_override
			var flash := StandardMaterial3D.new()
			flash.albedo_color = Color(1.0,0.72,0.48)
			flash.emission_enabled = true
			flash.emission = Color(1.0,0.18,0.04)
			flash.emission_energy_multiplier = 2.2
			mesh.material_override = flash
			get_tree().create_timer(0.13).timeout.connect(func():
				if is_instance_valid(mesh):
					mesh.material_override = original
			)

func _build_settings(layer: CanvasLayer) -> void:
	var open_button := Button.new()
	open_button.text = "⚙"
	open_button.position = Vector2(-72,18)
	open_button.anchor_left = 1.0
	open_button.anchor_right = 1.0
	open_button.size = Vector2(54,52)
	open_button.add_theme_font_size_override("font_size",25)
	layer.add_child(open_button)
	settings_panel = PanelContainer.new()
	settings_panel.position = Vector2(-300,82)
	settings_panel.anchor_left = 1.0
	settings_panel.anchor_right = 1.0
	settings_panel.size = Vector2(282,220)
	settings_panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015,0.035,0.09,0.96)
	style.border_color = Color(0.22,0.65,1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	settings_panel.add_theme_stylebox_override("panel",style)
	layer.add_child(settings_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	settings_panel.add_child(col)
	var heading := Label.new()
	heading.text = "GAME SETTINGS"
	heading.add_theme_font_size_override("font_size",18)
	col.add_child(heading)
	var cam_label := Label.new()
	cam_label.text = "Camera sensitivity"
	col.add_child(cam_label)
	var cam_slider := HSlider.new()
	cam_slider.min_value = 0.5
	cam_slider.max_value = 2.5
	cam_slider.step = 0.05
	cam_slider.value = camera_sensitivity
	cam_slider.value_changed.connect(func(v: float):
		camera_sensitivity = v
		cam_label.text = "Camera sensitivity: %.0f%%" % (v*100.0)
		_save_settings()
	)
	col.add_child(cam_slider)
	var move_label := Label.new()
	move_label.text = "Joystick sensitivity"
	col.add_child(move_label)
	var move_slider := HSlider.new()
	move_slider.min_value = 0.5
	move_slider.max_value = 1.5
	move_slider.step = 0.05
	move_slider.value = move_sensitivity
	move_slider.value_changed.connect(func(v: float):
		move_sensitivity = v
		move_label.text = "Joystick sensitivity: %.0f%%" % (v*100.0)
		_save_settings()
	)
	col.add_child(move_slider)
	var reset := Button.new()
	reset.text = "Reset settings"
	reset.pressed.connect(func():
		camera_sensitivity = 1.0
		move_sensitivity = 1.0
		cam_slider.value = camera_sensitivity
		move_slider.value = move_sensitivity
		_save_settings()
	)
	col.add_child(reset)
	open_button.pressed.connect(func(): settings_panel.visible = not settings_panel.visible)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		var saved_camera := float(cfg.get_value("controls","camera",1.0))
		var saved_move := float(cfg.get_value("controls","joystick",1.0))
		camera_sensitivity = 1.0 if saved_camera < 0.1 else clampf(saved_camera,0.5,2.5)
		move_sensitivity = 1.0 if saved_move < 0.1 else clampf(saved_move,0.5,1.5)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls","camera",camera_sensitivity)
	cfg.set_value("controls","joystick",move_sensitivity)
	cfg.save("user://settings.cfg")


func _magic_visual(target_position: Vector3) -> void:
	var orb := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.42
	mesh.height = 0.84
	orb.mesh = mesh
	orb.position = target_position + Vector3(0,1.0,0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12,0.62,1.0,0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.04,0.36,1.0)
	mat.emission_energy_multiplier = 4.0
	orb.material_override = mat
	add_child(orb)
	var tw := create_tween()
	tw.tween_property(orb,"scale",Vector3(2.4,2.4,2.4),0.24)
	tw.parallel().tween_property(orb,"position",orb.position+Vector3(0,1.0,0),0.24)
	tw.tween_callback(orb.queue_free)

func _enemy_attack_visual(enemy: CharacterBody3D) -> void:
	var arc := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 0.18
	arc.mesh = mesh
	arc.scale = Vector3(0.85,0.07,0.10)
	arc.position = enemy.global_position + Vector3(0,1.15,0) + (player.global_position-enemy.global_position).normalized()*0.85
	arc.look_at(player.global_position+Vector3(0,1,0),Vector3.UP)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0,0.12,0.08,0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(1.0,0.03,0.01)
	mat.emission_energy_multiplier = 2.5
	arc.material_override = mat
	add_child(arc)
	var tw := create_tween()
	tw.tween_property(arc,"scale",Vector3(1.6,0.01,0.05),0.2)
	tw.tween_callback(arc.queue_free)
