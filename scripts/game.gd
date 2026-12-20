extends Node3D

const SPEED := 6.0
const RUN_SPEED := 9.0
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

class VirtualJoystick extends Control:
	signal moved(value: Vector2)
	var value := Vector2.ZERO
	var active := false
	func _ready() -> void:
		custom_minimum_size = Vector2(166, 166)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			active = event.pressed
			if active:
				_update_value(event.position)
			else:
				value = Vector2.ZERO
				moved.emit(value)
				queue_redraw()
		elif event is InputEventScreenDrag:
			_update_value(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			active = event.pressed
			if active:
				_update_value(event.position)
			else:
				value = Vector2.ZERO
				moved.emit(value)
				queue_redraw()
		elif event is InputEventMouseMotion and active:
			_update_value(event.position)
	func _update_value(point: Vector2) -> void:
		var center := size * 0.5
		value = (point - center) / 54.0
		if value.length() > 1.0:
			value = value.normalized()
		moved.emit(value)
		queue_redraw()
	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 72.0, Color(0.025,0.06,0.13,0.56))
		draw_arc(center, 72.0, 0.0, TAU, 64, Color(0.35,0.72,1.0,0.8), 4.0, true)
		draw_circle(center + value * 48.0, 27.0, Color(0.18,0.55,0.95,0.92))
		draw_arc(center + value * 48.0, 27.0, 0.0, TAU, 48, Color(0.8,0.94,1.0), 3.0, true)

func _ready() -> void:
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
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(180,180)
	ground_visual.mesh = ground_mesh
	ground_visual.material_override = _mat(Color(0.12,0.30,0.19))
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

	# Fantasy village with timber houses, blue roofs, lanterns and a gate.
	for i in range(7):
		var side := -1.0 if i%2==0 else 1.0
		var x := side*(9.0+float(i%3)*3.0)
		var z := -8.0-float(i)*8.5
		_box(self,Vector3(x,1.35,z),Vector3(5.4,2.7,5.0),Color(0.58,0.43,0.29))
		_box(self,Vector3(x,2.95,z),Vector3(6.1,0.45,5.8),Color(0.08,0.20,0.38),Vector3(0,0,0))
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

	var model: PackedScene = load("res://assets/Aether.glb")
	if model:
		var hero := model.instantiate()
		hero.name = "Aether_Original_3D_Model"
		player.add_child(hero)
	else:
		_sphere(player,Vector3(0,1.5,0),Vector3(0.45,0.8,0.35),Color(0.08,0.25,0.55))

	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0,2.15,0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0,3.2,8.0)
	camera.rotation_degrees.x = -17
	camera.fov = 70
	camera.current = true
	camera_pivot.add_child(camera)
	camera_pivot.rotation.y = 0.0

func _spawn_enemy(pos: Vector3, boss := false) -> void:
	var enemy := CharacterBody3D.new()
	enemy.position = pos
	enemy.set_meta("hp",180 if boss else 55)
	enemy.set_meta("boss",boss)
	enemy.set_meta("attack_timer",0.0)
	add_child(enemy)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.55 if boss else 0.4
	shape.height = 2.3 if boss else 1.7
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = shape.height*0.5
	enemy.add_child(collision)
	_sphere(enemy,Vector3(0,shape.height*0.55,0),Vector3(0.52,0.85,0.42),Color(0.28,0.035,0.07))
	_sphere(enemy,Vector3(0,shape.height*0.95,-0.05),Vector3(0.38,0.38,0.34),Color(0.15,0.025,0.045))
	for x in [-0.18,0.18]:
		_sphere(enemy,Vector3(x,shape.height*0.98,-0.34),Vector3(0.06,0.045,0.025),Color(1,0.08,0.02))
	enemies.append(enemy)

func _build_enemies() -> void:
	for p in [Vector3(-6,0,-13),Vector3(6,0,-19),Vector3(-10,0,-28),Vector3(10,0,-37),Vector3(0,0,-46)]:
		_spawn_enemy(p)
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
	touch_joystick.position = Vector2(28,-190)
	touch_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	touch_joystick.moved.connect(func(v: Vector2): move_touch = v)
	controls.add_child(touch_joystick)

	_add_action_button(controls,"ATK",Vector2(-112,-118),Color(0.12,0.35,0.78),"attack")
	_add_action_button(controls,"MAGIC",Vector2(-220,-202),Color(0.32,0.16,0.72),"magic")
	_add_action_button(controls,"DODGE",Vector2(-220,-94),Color(0.12,0.45,0.58),"dodge")
	_add_action_button(controls,"JUMP",Vector2(-112,-220),Color(0.10,0.48,0.40),"jump")
	_add_action_button(controls,"RUN",Vector2(-326,-112),Color(0.24,0.30,0.42),"run")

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
	if event is InputEventScreenDrag:
		var width := get_viewport().get_visible_rect().size.x
		if event.position.x > width*0.38:
			camera_pivot.rotation.y -= event.relative.x*0.008
			camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.004,-0.65,-0.08)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_pivot.rotation.y -= event.relative.x*0.008
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.004,-0.65,-0.08)

func _physics_process(delta: float) -> void:
	attack_cooldown=maxf(0.0,attack_cooldown-delta)
	magic_cooldown=maxf(0.0,magic_cooldown-delta)
	dodge_cooldown=maxf(0.0,dodge_cooldown-delta)
	var keys := Vector2(Input.get_action_strength("move_right")-Input.get_action_strength("move_left"),Input.get_action_strength("move_back")-Input.get_action_strength("move_forward"))
	var input_dir := Vector2(move_touch.x+keys.x,move_touch.y+keys.y)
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
		player.velocity.x=direction.x*15.0
		player.velocity.z=direction.z*15.0
	elif direction.length()>0.05:
		player.velocity.x=direction.x*speed
		player.velocity.z=direction.z*speed
		player.rotation.y=lerp_angle(player.rotation.y,atan2(-direction.x,-direction.z),delta*10.0)
	else:
		player.velocity.x=move_toward(player.velocity.x,0,SPEED*5*delta)
		player.velocity.z=move_toward(player.velocity.z,0,SPEED*5*delta)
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
		_damage_enemy(target,65)
		message_label.text="Aether • Thunder Strike!"
	else:
		message_label.text="Magic energy released!"
	_update_hud()

func _nearest_enemy(max_distance: float) -> CharacterBody3D:
	var best: CharacterBody3D=null
	var best_distance := max_distance
	for enemy in enemies:
		if is_instance_valid(enemy):
			var distance := player.global_position.distance_to(enemy.global_position)
			if distance<best_distance:
				best_distance=distance
				best=enemy
	return best

func _damage_enemy(enemy: CharacterBody3D, amount: int) -> void:
	var hp: int=int(enemy.get_meta("hp"))-amount
	enemy.set_meta("hp",hp)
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
			enemy.velocity.x=dir.x*(2.2 if not enemy.get_meta("boss") else 2.8)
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
			health=maxi(0,health-(14 if enemy.get_meta("boss") else 6))
			timer=1.2
			_update_hud()
			if health<=0:
				message_label.text="Aether has fallen • Restart to try again."
		enemy.set_meta("attack_timer",timer)

func _update_hud() -> void:
	if is_instance_valid(hud_label):
		hud_label.text="AETHER  •  LEVEL %d\nHP  %d / 100\nMP  %d / 100\nXP  %d  •  ENEMIES %d" % [level,health,mana,xp,enemies.size()]
