extends Node3D
const SPEED := 6.0
const RUN_SPEED := 9.0
const ATTACK_RANGE := 3.2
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
var hud_label: Label
var message_label: Label

func _ready() -> void:
	_setup_input()
	_build_world()
	_build_player()
	_build_enemies()
	_build_hud()
	_update_hud()

func _setup_input() -> void:
	for action in ["move_forward", "move_back", "move_left", "move_right", "attack", "magic", "run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var keys := {"move_forward":[KEY_W,KEY_UP],"move_back":[KEY_S,KEY_DOWN],"move_left":[KEY_A,KEY_LEFT],"move_right":[KEY_D,KEY_RIGHT],"attack":[KEY_SPACE],"magic":[KEY_Q],"run":[KEY_SHIFT]}
	for action in keys:
		for keycode in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			InputMap.action_add_event(action, ev)

func _mat(color: Color, metallic := 0.0, roughness := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _add_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)
	return node

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025,0.07,0.16)
	sky_mat.sky_horizon_color = Color(0.24,0.38,0.48)
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55,0.65,0.82)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-28,0)
	sun.light_energy = 1.25
	add_child(sun)
	var ground := StaticBody3D.new()
	add_child(ground)
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(100,100)
	var ground_visual := MeshInstance3D.new()
	ground_visual.mesh = ground_mesh
	ground_visual.material_override = _mat(Color(0.12,0.24,0.18))
	ground.add_child(ground_visual)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(100,1,100)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground.add_child(ground_collision)
	for i in range(12):
		_add_box(self,Vector3(0,0.04,-float(i)*3.0),Vector3(3.2,0.12,2.6),Color(0.34,0.36,0.38))
	for side in [-1.0,1.0]:
		for i in range(4):
			var x: float = side*(8.0+float(i%2)*2.0)
			var z := -5.0-float(i)*10.0
			_add_box(self,Vector3(x,1.4,z),Vector3(5,2.8,5),Color(0.39,0.27,0.19))
			_add_box(self,Vector3(x,3.1,z),Vector3(5.8,0.7,5.8),Color(0.19,0.12,0.12))
	for i in range(24):
		var angle := TAU*float(i)/24.0
		var p := Vector3(cos(angle)*23.0,0,sin(angle)*23.0-12.0)
		_add_box(self,p+Vector3(0,1.5,0),Vector3(0.8,3,0.8),Color(0.25,0.14,0.08))
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 2.2
		sphere.height = 4.4
		crown.mesh = sphere
		crown.position = p+Vector3(0,4,0)
		crown.material_override = _mat(Color(0.07,0.27,0.15))
		add_child(crown)

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Aether"
	player.position = Vector3(0,0.15,5)
	add_child(player)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 2.0
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 1.0
	player.add_child(collision)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.48
	body_mesh.height = 1.8
	body.mesh = body_mesh
	body.position.y = 1.0
	body.material_override = _mat(Color(0.12,0.25,0.48),0.25)
	player.add_child(body)
	_add_box(player,Vector3(0,1.25,-0.02),Vector3(0.82,0.55,0.55),Color(0.83,0.78,0.58))
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.34
	head_mesh.height = 0.68
	head.mesh = head_mesh
	head.position = Vector3(0,2.08,0)
	head.material_override = _mat(Color(0.88,0.69,0.52))
	player.add_child(head)
	_add_box(player,Vector3(0,0.85,0.48),Vector3(0.95,1.25,0.12),Color(0.08,0.35,0.72))
	_add_box(player,Vector3(0.72,1.0,-0.25),Vector3(0.12,1.15,0.16),Color(0.7,0.82,0.96))
	_add_box(player,Vector3(0.72,0.48,-0.25),Vector3(0.42,0.12,0.2),Color(0.86,0.66,0.2))
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0,2,0)
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0,3,8.5)
	camera.rotation_degrees.x = -13
	camera.current = true
	camera_pivot.add_child(camera)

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
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = shape.radius
	mesh.height = shape.height
	visual.mesh = mesh
	visual.position.y = shape.height*0.5
	visual.material_override = _mat(Color(0.32,0.045,0.07) if not boss else Color(0.22,0.025,0.045),0.15)
	enemy.add_child(visual)
	_add_box(enemy,Vector3(0,shape.height*0.68,-0.38),Vector3(0.42,0.12,0.08),Color(1,0.15,0.04))
	enemies.append(enemy)

func _build_enemies() -> void:
	for p in [Vector3(-5,0,-12),Vector3(5,0,-18),Vector3(-8,0,-25),Vector3(8,0,-31),Vector3(0,0,-38)]:
		_spawn_enemy(p)
	_spawn_enemy(Vector3(0,0,-52),true)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18,16)
	panel.size = Vector2(310,112)
	layer.add_child(panel)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size",21)
	panel.add_child(hud_label)
	message_label = Label.new()
	message_label.text = "Aether: The Demon King's shadow has reached the village..."
	message_label.position = Vector2(340,22)
	message_label.add_theme_font_size_override("font_size",18)
	layer.add_child(message_label)
	var controls := Control.new()
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(controls)
	var a := _make_button(controls,"SWORD",Vector2(-155,-135),Vector2(125,72))
	a.button_down.connect(func(): Input.action_press("attack"))
	a.button_up.connect(func(): Input.action_release("attack"))
	var m := _make_button(controls,"MAGIC",Vector2(-295,-225),Vector2(115,68))
	m.button_down.connect(func(): Input.action_press("magic"))
	m.button_up.connect(func(): Input.action_release("magic"))
	var r := _make_button(controls,"RUN",Vector2(-300,-135),Vector2(105,68))
	r.button_down.connect(func(): Input.action_press("run"))
	r.button_up.connect(func(): Input.action_release("run"))
	var u := _make_button(controls,"▲",Vector2(125,-210),Vector2(72,65))
	u.button_down.connect(func(): Input.action_press("move_forward"))
	u.button_up.connect(func(): Input.action_release("move_forward"))
	var d := _make_button(controls,"▼",Vector2(125,-65),Vector2(72,65))
	d.button_down.connect(func(): Input.action_press("move_back"))
	d.button_up.connect(func(): Input.action_release("move_back"))
	var l := _make_button(controls,"◀",Vector2(48,-137),Vector2(72,65))
	l.button_down.connect(func(): Input.action_press("move_left"))
	l.button_up.connect(func(): Input.action_release("move_left"))
	var rr := _make_button(controls,"▶",Vector2(202,-137),Vector2(72,65))
	rr.button_down.connect(func(): Input.action_press("move_right"))
	rr.button_up.connect(func(): Input.action_release("move_right"))

func _make_button(parent: Control, caption: String, offset: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = caption
	b.size = size
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.position = offset
	b.add_theme_font_size_override("font_size",19)
	parent.add_child(b)
	return b

func _physics_process(delta: float) -> void:
	attack_cooldown = maxf(0.0,attack_cooldown-delta)
	magic_cooldown = maxf(0.0,magic_cooldown-delta)
	var input_dir := Vector2(Input.get_action_strength("move_right")-Input.get_action_strength("move_left"),Input.get_action_strength("move_back")-Input.get_action_strength("move_forward"))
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
	if direction.length()>0.05:
		player.velocity.x=direction.x*speed
		player.velocity.z=direction.z*speed
		player.rotation.y=lerp_angle(player.rotation.y,atan2(-direction.x,-direction.z),delta*10.0)
	else:
		player.velocity.x=move_toward(player.velocity.x,0,SPEED*5*delta)
		player.velocity.z=move_toward(player.velocity.z,0,SPEED*5*delta)
	if not player.is_on_floor():
		player.velocity.y-=22.0*delta
	else:
		player.velocity.y=0
	player.move_and_slide()
	if Input.is_action_just_pressed("attack") and attack_cooldown<=0:
		_sword_attack()
	if Input.is_action_just_pressed("magic") and magic_cooldown<=0 and mana>=20:
		_magic_attack()
	_update_enemies(delta)

func _sword_attack() -> void:
	attack_cooldown=0.55
	var target := _nearest_enemy(ATTACK_RANGE)
	if target:
		_damage_enemy(target,35)
		message_label.text="Aether: Sword strike!"
	else:
		message_label.text="Aether: No enemy in range."

func _magic_attack() -> void:
	magic_cooldown=1.6
	mana-=20
	var target := _nearest_enemy(11.0)
	if target:
		_damage_enemy(target,65)
		message_label.text="Aether: Azure lightning!"
	else:
		message_label.text="Aether: Magic fades into the air."
	_update_hud()

func _nearest_enemy(max_distance: float) -> CharacterBody3D:
	var best: CharacterBody3D=null
	var best_d := max_distance
	for enemy in enemies:
		if is_instance_valid(enemy):
			var d := player.global_position.distance_to(enemy.global_position)
			if d<best_d:
				best_d=d
				best=enemy
	return best

func _damage_enemy(enemy: CharacterBody3D, amount: int) -> void:
	var hp: int=int(enemy.get_meta("hp"))-amount
	enemy.set_meta("hp",hp)
	if hp<=0:
		var was_boss: bool=bool(enemy.get_meta("boss"))
		enemies.erase(enemy)
		enemy.queue_free()
		xp+=100 if was_boss else 25
		if xp>=level*100:
			xp-=level*100
			level+=1
			health=mini(100,health+20)
			mana=mini(100,mana+30)
			message_label.text="LEVEL UP! Aether is now level %d." % level
		else:
			message_label.text="Enemy defeated! +XP"
	else:
		message_label.text="Enemy hit! Remaining HP: %d" % hp
	_update_hud()

func _update_enemies(delta: float) -> void:
	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue
		var distance := enemy.global_position.distance_to(player.global_position)
		if distance<14.0 and distance>1.7:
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
		if distance<=2.0 and timer<=0:
			health=maxi(0,health-(14 if enemy.get_meta("boss") else 6))
			timer=1.2
			_update_hud()
			if health<=0:
				message_label.text="Aether has fallen. Restart the game to try again."
		enemy.set_meta("attack_timer",timer)

func _update_hud() -> void:
	if is_instance_valid(hud_label):
		hud_label.text="AETHER  |  LEVEL %d\nHP: %d / 100\nMANA: %d / 100\nXP: %d   ENEMIES: %d" % [level,health,mana,xp,enemies.size()]
