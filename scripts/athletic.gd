extends Node3D
## 「アスレチック＆ジェットコースター」v1
##
## 前半はジャンプ・動く床・回転バー・一本橋（振り子ハンマー）・落ちる床の
## アスレチック。バウンド台で上がった先がジェットコースター乗り場で、
## 巻き上げ → 大落下 → バンクターン → 宙返りループ → ブレーキ、と続く。
## コースターの速度は高さから決まる（下るほど速い）ので、落下の爽快感が
## そのまま出る。落ちたらチェックポイントから。タイムと星12個が記録要素。
##
## 操作: WASD/矢印 移動、Space ジャンプ、Shift ダッシュ、
##       ドラッグ カメラ、E コースターに乗る、C 視点切替、R 最初から
##       コントローラー: 左スティック/十字キー 移動、A ジャンプ、
##       B/RT ダッシュ、右スティック カメラ、Y 乗る、X 視点、Start 最初から

const GRAVITY := 24.0
const RUN_SPEED := 7.2
const DASH_SPEED := 10.5
const JUMP_VELOCITY := 10.2
const SFX_RATE := 22050

var _state := "select"  # select / play / ride / coaster / finished
var _easy := true
var _easy_helpers: Array[StaticBody3D] = []
var _select_easy := true
var _select_panel: PanelContainer
var _select_buttons: Array[Button] = []
var _select_stick_cooldown := 0.0
var _time := 0.0
var _falls := 0
var _stars_got := 0
var _best_times := {"easy": 0.0, "normal": 0.0}
var _message_timer := 0.0
var _autotest := false

# player
var _player: CharacterBody3D
var _visual: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _dust: CPUParticles3D
var _horiz := Vector3.ZERO
var _vy := 0.0
var _knock := Vector3.ZERO
var _knock_cooldown := 0.0
var _knockbacks := 0
var _coyote := 0.0
var _air_jumps := 0
var _jump_buffer := 0.0
var _walk_phase := 0.0
var _squash := 0.0
var _was_on_floor := true
var _respawn := Vector3(0, 0.2, 3)
var _cam_yaw := 0.0
var _cam_pitch := 0.42
var _cam_dist := 10.5
var _cam_snap := true

# course gimmicks
var _moving_platform: AnimatableBody3D
var _sweeper: Node3D
var _sweeper_angle := 0.0
var _pendulum: Node3D
var _pendulum_angle := 0.0
var _tiles: Array[Dictionary] = []
var _tiles_fallen := 0
var _checkpoints: Array[Dictionary] = []
var _stars: Array[Dictionary] = []
var _elapsed := 0.0

# coaster
var _curve := Curve3D.new()
var _track_length := 0.0
var _lift_end_s := 0.0
var _brake_start_s := 0.0
var _frame_ups: Array[Vector3] = []
var _frame_step := 1.0
var _cart: Node3D
var _cart_arm_l: Node3D
var _cart_arm_r: Node3D
var _coaster_s := 0.0
var _coaster_v := 0.0
var _coaster_max_v := 0.0
var _coaster_min_up := 1.0
var _coaster_bank := 0.0
var _first_person := false
var _wind: CPUParticles3D

var _bounce_pads: Array[Dictionary] = []
var _carousel_rotor: Node3D
var _carousel_horses: Array[Node3D] = []
var _ferris_wheel: Node3D
var _ferris_gondolas: Array[Node3D] = []
var _ferris_angle := 0.0
var _ride_kind := ""
var _ride_timer := 0.0
var _ride_duration := 0.0
var _ride_gondola := 0
var _ride_rider: Node3D
var _ride_return := Vector3.ZERO
var _confetti: Array[CPUParticles3D] = []
var _bgm_player: AudioStreamPlayer
var _muted := false

var _mats: Dictionary = {}
var _sfx: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0

@onready var camera: Camera3D = $Camera3D
var _objective_label: Label
var _timer_label: Label
var _stars_label: Label
var _message_label: Label
var _speed_label: Label


func _ready() -> void:
	_autotest = "autotest" in OS.get_cmdline_user_args()
	_load_records()
	_build_sfx()
	_build_world()
	_build_player()
	_build_coaster()
	_build_hud()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if _autotest:
		_apply_difficulty(false)
		_run_autotest()
	else:
		_apply_difficulty(_easy)
		_show_select()
		if not Input.get_connected_joypads().is_empty():
			_show_message("コントローラー接続中: " + Input.get_joy_name(0), 2.5)


# ---------------------------------------------------------------- materials
func _mat(color: Color, emissive := false) -> StandardMaterial3D:
	var key := str(color) + ("e" if emissive else "")
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.7
	_mats[key] = m
	return m


func _box(parent: Node, size: Vector3, pos: Vector3, color: Color,
		emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color, emissive)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node, radius: float, pos: Vector3, color: Color,
		scale := Vector3.ONE, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.material = _mat(color, emissive)
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


func _cylinder(parent: Node, radius: float, height: float, pos: Vector3,
		color: Color, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## A floating platform whose walkable top is at top_y.
func _platform(x: float, z: float, top_y: float, sx: float, sz: float,
		color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = Vector3(x, top_y - 0.5, z)
	add_child(body)
	_box(body, Vector3(sx, 0.88, sz), Vector3(0, -0.06, 0), color.darkened(0.18))
	_box(body, Vector3(sx + 0.16, 0.14, sz + 0.16), Vector3(0, 0.43, 0), color)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(sx, 1.0, sz)
	shape.shape = box
	body.add_child(shape)
	return body


func _sign(text: String, pos: Vector3, color := Color(0.12, 0.2, 0.45)) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 110
	label.pixel_size = 0.009
	label.modulate = color
	label.outline_size = 18
	label.outline_modulate = Color(1, 1, 1, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = pos
	add_child(label)


func _checkpoint(pos: Vector3, trigger: Vector3, label: String) -> void:
	var pole := _cylinder(self, 0.07, 3.0, pos + Vector3(2.2, 1.5, 0), Color(0.9, 0.9, 0.92))
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = Color(0.75, 0.75, 0.78)
	var flag := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.15, 0.65, 0.06)
	mesh.material = flag_mat
	flag.mesh = mesh
	flag.position = pos + Vector3(2.82, 2.62, 0)
	add_child(flag)
	_checkpoints.append({
		"pos": pos, "trigger": trigger, "label": label,
		"flag_mat": flag_mat, "done": false,
	})


func _star(pos: Vector3) -> void:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var gold := Color(1.0, 0.78, 0.15)
	_box(node, Vector3(0.85, 0.85, 0.18), Vector3.ZERO, gold, true)
	var rotated := _box(node, Vector3(0.85, 0.85, 0.18), Vector3.ZERO, gold, true)
	rotated.rotation.z = PI / 4.0
	_sphere(node, 0.2, Vector3.ZERO, Color(1.0, 0.9, 0.4), Vector3.ONE, true)
	_stars.append({"node": node, "pos": pos, "taken": false})


func _tree(x: float, top_y: float, z: float) -> void:
	_cylinder(self, 0.16, 1.1, Vector3(x, top_y + 0.55, z), Color(0.45, 0.3, 0.18))
	_sphere(self, 0.95, Vector3(x, top_y + 1.75, z), Color(0.25, 0.62, 0.3))
	_sphere(self, 0.65, Vector3(x + 0.55, top_y + 1.35, z + 0.2), Color(0.32, 0.7, 0.34))


# ---------------------------------------------------------------- world
func _build_world() -> void:
	# sea far below + drifting clouds + distant green islands (no collision)
	_box(self, Vector3(420, 0.5, 420), Vector3(20, -8.2, -130), Color(0.2, 0.55, 0.85, 0.92))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i in 26:
		var cx := rng.randf_range(-70.0, 120.0)
		var cz := rng.randf_range(-280.0, 40.0)
		var cy := rng.randf_range(30.0, 46.0)
		var cloud := Node3D.new()
		cloud.position = Vector3(cx, cy, cz)
		add_child(cloud)
		for j in 3:
			_sphere(cloud, rng.randf_range(1.6, 3.2),
				Vector3(j * 2.2 - 2.2, rng.randf_range(-0.3, 0.3), 0),
				Color(1, 1, 1, 0.92), Vector3(1.4, 0.45, 1.0), true)
	for i in 10:
		var ix := rng.randf_range(-60.0, 110.0)
		var iz := rng.randf_range(-260.0, 10.0)
		if absf(ix) < 16.0 and iz > -150.0:
			ix += 34.0
		_cylinder(self, rng.randf_range(4.0, 8.0), 5.0, Vector3(ix, -7.5, iz),
			Color(0.22, 0.55, 0.3), 2.0)

	var green := Color(0.42, 0.78, 0.42)
	var sand := Color(0.96, 0.85, 0.55)
	var blue := Color(0.35, 0.6, 0.95)
	var purple := Color(0.62, 0.45, 0.9)
	var orange := Color(0.98, 0.6, 0.25)
	var pink := Color(0.97, 0.55, 0.7)

	# start + jump platforms
	_platform(0, 0, 0.0, 10, 12, green)
	_tree(-3.6, 0.0, 3.5)
	_tree(3.8, 0.0, -3.0)
	_sign("スタート！", Vector3(-3.4, 3.2, 1))
	_sign("ジャンプ！", Vector3(0, 3.2, -12))
	_platform(0, -11, 0.5, 4, 4, sand)
	_platform(-3, -17, 1.0, 4, 4, sand)
	_platform(2, -23, 1.5, 4, 4, sand)
	_platform(0, -29, 2.0, 9, 8, green)
	_checkpoint(Vector3(0, 2.2, -29), Vector3(0, 2.0, -29), "チェックポイント！")

	# moving platform over the void
	_sign("うごく床", Vector3(0, 5.6, -38))
	_moving_platform = AnimatableBody3D.new()
	_moving_platform.sync_to_physics = true
	_moving_platform.position = Vector3(0, 1.5, -38)
	add_child(_moving_platform)
	_box(_moving_platform, Vector3(4.2, 0.88, 4.2), Vector3(0, -0.06, 0), blue.darkened(0.18))
	_box(_moving_platform, Vector3(4.36, 0.14, 4.36), Vector3(0, 0.43, 0), blue)
	var mp_shape := CollisionShape3D.new()
	var mp_box := BoxShape3D.new()
	mp_box.size = Vector3(4.2, 1.0, 4.2)
	mp_shape.shape = mp_box
	_moving_platform.add_child(mp_shape)
	_platform(0, -45, 2.0, 10, 8, green)
	_checkpoint(Vector3(0, 2.2, -45), Vector3(0, 2.0, -45), "チェックポイント！")

	# rotating sweeper bar
	_sign("回転バー", Vector3(0, 6.0, -58))
	_platform(0, -58, 2.0, 12, 12, purple)
	_cylinder(self, 0.55, 1.6, Vector3(0, 2.8, -58), Color(0.3, 0.3, 0.38))
	_sweeper = Node3D.new()
	_sweeper.position = Vector3(0, 2.55, -58)
	add_child(_sweeper)
	_box(_sweeper, Vector3(10.6, 0.5, 0.5), Vector3.ZERO, Color(0.92, 0.25, 0.25))
	for sx in [-4.4, -2.2, 2.2, 4.4]:
		_box(_sweeper, Vector3(0.9, 0.56, 0.56), Vector3(sx, 0, 0), Color(1, 1, 1))
	_sphere(_sweeper, 0.55, Vector3.ZERO, Color(0.98, 0.8, 0.2))

	# narrow beam + pendulum hammer
	_platform(0, -67, 2.5, 7, 4, green)
	_checkpoint(Vector3(0, 2.7, -67), Vector3(0, 2.5, -67), "チェックポイント！")
	_sign("一本橋", Vector3(0, 6.4, -72))
	_platform(0, -77, 2.5, 1.5, 16, orange)
	for px in [-3.2, 3.2]:
		_cylinder(self, 0.18, 12.0, Vector3(px, 3.5, -77), Color(0.4, 0.42, 0.5))
	var crossbar := _cylinder(self, 0.16, 7.0, Vector3(0, 9.5, -77), Color(0.4, 0.42, 0.5))
	crossbar.rotation.z = PI / 2.0
	_pendulum = Node3D.new()
	_pendulum.position = Vector3(0, 9.5, -77)
	add_child(_pendulum)
	_cylinder(_pendulum, 0.09, 5.6, Vector3(0, -2.8, 0), Color(0.3, 0.3, 0.36))
	_box(_pendulum, Vector3(1.7, 1.7, 1.7), Vector3(0, -6.0, 0), Color(0.92, 0.35, 0.3))
	_box(_pendulum, Vector3(1.78, 0.4, 1.78), Vector3(0, -6.0, 0), Color(1, 1, 1))
	_platform(0, -89, 2.5, 9, 8, green)
	_checkpoint(Vector3(0, 2.7, -89), Vector3(0, 2.5, -89), "チェックポイント！")

	# falling tiles
	_sign("落ちる床", Vector3(0, 6.6, -98))
	for row in 4:
		for col in [-3.0, 0.0, 3.0]:
			var tile := _platform(col, -97.0 - row * 4.0, 3.0, 2.8, 2.8, pink)
			_tiles.append({"body": tile, "state": "idle", "timer": 0.0,
				"pos": Vector3(col, 3.0, -97.0 - row * 4.0)})
	_platform(0, -115, 3.0, 10, 8, green)
	_checkpoint(Vector3(0, 3.2, -113), Vector3(0, 3.0, -113), "チェックポイント！")

	# bounce pad up to the coaster station
	_sign("バウンド！", Vector3(0, 6.8, -116))
	_cylinder(self, 1.35, 0.4, Vector3(0, 3.2, -116), Color(0.95, 0.3, 0.45))
	_cylinder(self, 1.0, 0.46, Vector3(0, 3.23, -116), Color(1, 1, 1))
	_bounce_pads.append({"pos": Vector3(0, 3.0, -116), "radius": 1.35, "vy": 23.0})
	# entrance trampoline, just for fun
	_cylinder(self, 1.15, 0.35, Vector3(6.3, 0.18, -2.8), Color(0.3, 0.7, 0.95))
	_cylinder(self, 0.85, 0.4, Vector3(6.3, 0.2, -2.8), Color(1, 1, 1))
	_bounce_pads.append({"pos": Vector3(6.3, 0.0, -2.8), "radius": 1.15, "vy": 14.5})
	_platform(0, -129, 8.0, 13, 12, sand)
	_tree(-5.2, 8.0, -125)
	_checkpoint(Vector3(-3, 8.2, -127), Vector3(0, 8.0, -127), "のりばに到着！")
	_sign("ジェットコースター のりば", Vector3(0, 13.2, -133), Color(0.75, 0.2, 0.25))
	_sign("Eキーで乗る", Vector3(0, 11.6, -133))
	for px in [-5.5, 5.5]:
		_cylinder(self, 0.2, 5.0, Vector3(px, 10.5, -134), Color(0.75, 0.3, 0.3))
	_box(self, Vector3(12.5, 0.35, 4.5), Vector3(0, 13.1, -134), Color(0.85, 0.35, 0.3))
	# safety railing at the back of the station
	var rail := StaticBody3D.new()
	rail.position = Vector3(0, 9.0, -134.8)
	add_child(rail)
	_box(rail, Vector3(13, 2.0, 0.3), Vector3.ZERO, Color(0.85, 0.35, 0.3, 0.55))
	var rail_shape := CollisionShape3D.new()
	var rail_box := BoxShape3D.new()
	rail_box.size = Vector3(13, 2.0, 0.3)
	rail_shape.shape = rail_box
	rail.add_child(rail_shape)

	# coaster exit + final sprint to the goal (z = -237 lane)
	_platform(79, -237, 8.0, 15, 11, sand)
	_tree(74.5, 8.0, -241)
	_checkpoint(Vector3(79, 8.2, -233.5), Vector3(79, 8.0, -233.5), "コースター制覇！")
	_sign("ゴールは目の前！", Vector3(88, 12.4, -237))
	_platform(90, -237, 8.0, 4, 4, orange)
	_platform(98, -237, 8.0, 11, 11, green)
	_tree(101.5, 8.0, -241)
	for pz in [-240.0, -234.0]:
		_cylinder(self, 0.22, 5.2, Vector3(100, 10.6, pz), Color(0.9, 0.3, 0.3))
	_box(self, Vector3(0.4, 1.1, 7.0), Vector3(100, 13.2, -237), Color(0.95, 0.75, 0.2))
	_sign("GOAL", Vector3(100, 14.6, -237), Color(0.8, 0.55, 0.05))

	# stars: some on the safe line, some where only the brave go
	_build_easy_helpers()
	for p in [
		Vector3(0, 1.8, -3), Vector3(-1.5, 2.6, -20), Vector3(0, 3.8, -38),
		Vector3(0, 4.2, -58), Vector3(0, 4.4, -77), Vector3(3, 4.4, -105),
		Vector3(0, 11.5, -121), Vector3(0, 10.2, -127),
		Vector3(0, 14.9, -195), Vector3(18, 9.4, -229),
		Vector3(47, 17.6, -233), Vector3(90, 9.8, -237),
	]:
		_star(p)
	_build_amusement_park()
	_star(Vector3(-9.2, 2.1, -2))   # carousel orbit
	_star(Vector3(17, 26.6, -136))  # ferris wheel top
	_star(Vector3(6.3, 5.6, -2.8))   # above the trampoline


# ---------------------------------------------------------------- amusement park
func _balloons(pos: Vector3) -> void:
	_cylinder(self, 0.05, 2.6, pos + Vector3(0, 1.3, 0), Color(0.5, 0.5, 0.55))
	var colors := [Color(0.95, 0.35, 0.4), Color(0.35, 0.65, 0.95),
		Color(0.98, 0.8, 0.25), Color(0.55, 0.85, 0.45), Color(0.85, 0.5, 0.9)]
	for i in colors.size():
		var offset := Vector3(sin(i * 2.4) * 0.45, 2.9 + (i % 3) * 0.42, cos(i * 2.4) * 0.45)
		_sphere(self, 0.42, pos + offset, colors[i], Vector3(0.9, 1.1, 0.9))


func _booth(pos: Vector3, label: String, roof_color: Color) -> void:
	_box(self, Vector3(3.4, 2.2, 2.4), pos + Vector3(0, 1.1, 0), Color(0.98, 0.94, 0.86))
	_box(self, Vector3(3.6, 0.25, 0.7), pos + Vector3(0, 1.35, 1.35), Color(0.75, 0.5, 0.3))
	for i in 6:
		_box(self, Vector3(0.62, 0.16, 3.0),
			pos + Vector3(-1.55 + i * 0.62, 2.55, 0),
			roof_color if i % 2 == 0 else Color(1, 1, 1))
	_sign(label, pos + Vector3(0, 3.6, 0.6), Color(0.8, 0.35, 0.2))


func _bunting(a: Vector3, b: Vector3) -> void:
	var colors := [Color(0.95, 0.4, 0.4), Color(0.98, 0.8, 0.25),
		Color(0.4, 0.75, 0.95), Color(0.55, 0.85, 0.5), Color(0.9, 0.55, 0.85)]
	for i in 11:
		var t := float(i) / 10.0
		var pos := a.lerp(b, t)
		pos.y -= sin(t * PI) * 0.8
		var flag := _box(self, Vector3(0.42, 0.55, 0.05), pos, colors[i % colors.size()])
		flag.rotation.z = sin(t * PI) * 0.2
		flag.rotation.y = atan2(b.x - a.x, b.z - a.z)


func _lamp(pos: Vector3) -> void:
	_cylinder(self, 0.07, 3.0, pos + Vector3(0, 1.5, 0), Color(0.35, 0.38, 0.45))
	_sphere(self, 0.3, pos + Vector3(0, 3.15, 0), Color(1.0, 0.92, 0.65), Vector3.ONE, true)


func _build_amusement_park() -> void:
	var pink := Color(0.97, 0.55, 0.7)
	var sand := Color(0.96, 0.85, 0.55)
	# entrance arch + bunting + balloons
	for px in [-4.2, 4.2]:
		_cylinder(self, 0.28, 5.6, Vector3(px, 2.8, -5.4), Color(0.9, 0.35, 0.4))
	_box(self, Vector3(9.6, 1.1, 0.5), Vector3(0, 5.6, -5.4), Color(0.98, 0.8, 0.3))
	_sign("ゆうえんち", Vector3(0, 5.65, -4.7), Color(0.8, 0.25, 0.3))
	_balloons(Vector3(-4.8, 0, 4.4))
	_balloons(Vector3(4.8, 0, -4.6))
	_bunting(Vector3(-4.2, 5.2, -5.4), Vector3(-11, 5.6, -2))
	_bunting(Vector3(4.2, 5.2, -5.4), Vector3(8, 4.4, -4))
	_lamp(Vector3(-4.4, 0, -5))
	_lamp(Vector3(4.4, 0, 1))
	# popcorn booth east of the entrance
	_platform(8.5, 1, 0.0, 7, 9, sand)
	_booth(Vector3(9.5, 0, 2.5), "ポップコーン", Color(0.92, 0.35, 0.35))
	_balloons(Vector3(6.2, 0, -2.6))
	# booth + balloons at the coaster station and goal
	_booth(Vector3(-4.6, 8, -124.5), "わたあめ", Color(0.95, 0.6, 0.8))
	_balloons(Vector3(5.6, 8, -126))
	_bunting(Vector3(-5.5, 12.6, -134), Vector3(5.5, 12.6, -134))
	_balloons(Vector3(94.5, 8, -233.5))
	_balloons(Vector3(102, 8, -240))
	_bunting(Vector3(95, 12.5, -241), Vector3(100, 13.4, -237))
	_lamp(Vector3(93.5, 8, -241))
	# goal confetti + fireworks (fired on finish)
	for i in 3:
		var confetti := CPUParticles3D.new()
		confetti.amount = 90
		confetti.lifetime = 2.2
		confetti.one_shot = true
		confetti.explosiveness = 0.9
		confetti.emitting = false
		confetti.direction = Vector3(0, 1, 0)
		confetti.spread = 42.0
		confetti.initial_velocity_min = 7.0
		confetti.initial_velocity_max = 12.0
		confetti.gravity = Vector3(0, -7, 0)
		confetti.scale_amount_min = 0.05
		confetti.scale_amount_max = 0.1
		confetti.color = [Color(0.95, 0.4, 0.4), Color(0.4, 0.75, 0.95),
			Color(0.98, 0.85, 0.3)][i]
		confetti.position = Vector3(100, 9.5, -237 + (i - 1) * 2.5)
		add_child(confetti)
		_confetti.append(confetti)
	var fireworks := CPUParticles3D.new()
	fireworks.amount = 160
	fireworks.lifetime = 1.8
	fireworks.one_shot = true
	fireworks.explosiveness = 1.0
	fireworks.emitting = false
	fireworks.direction = Vector3(0, 1, 0)
	fireworks.spread = 180.0
	fireworks.initial_velocity_min = 6.0
	fireworks.initial_velocity_max = 11.0
	fireworks.gravity = Vector3(0, -4, 0)
	fireworks.scale_amount_min = 0.06
	fireworks.scale_amount_max = 0.12
	fireworks.color = Color(1.0, 0.75, 0.35)
	fireworks.position = Vector3(100, 24, -237)
	add_child(fireworks)
	_confetti.append(fireworks)
	_build_carousel()
	_build_ferris_wheel()
	var rider_parts := _build_character(self, Color(0.2, 0.55, 0.95))
	_ride_rider = rider_parts["root"]
	_ride_rider.visible = false


func _build_carousel() -> void:
	_platform(-6.5, -2, 0.0, 4, 3.6, Color(0.96, 0.85, 0.55))
	_platform(-13, -2, 0.0, 12, 12, Color(0.97, 0.72, 0.8))
	_cylinder(self, 5.6, 0.35, Vector3(-13, 0.18, -2), Color(0.92, 0.5, 0.65))
	_cylinder(self, 0.45, 4.6, Vector3(-13, 2.5, -2), Color(0.98, 0.82, 0.35))
	_sign("メリーゴーラウンド", Vector3(-13, 7.6, -2), Color(0.85, 0.3, 0.5))
	_balloons(Vector3(-18.2, 0, 2.8))
	_carousel_rotor = Node3D.new()
	_carousel_rotor.position = Vector3(-13, 0.35, -2)
	add_child(_carousel_rotor)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 6.3
	cone.height = 2.1
	cone.material = _mat(Color(0.92, 0.4, 0.5))
	roof.mesh = cone
	roof.position = Vector3(0, 5.4, 0)
	_carousel_rotor.add_child(roof)
	for i in 12:
		var a := TAU * float(i) / 12.0
		_sphere(_carousel_rotor, 0.22, Vector3(cos(a) * 6.1, 4.45, sin(a) * 6.1),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	_sphere(_carousel_rotor, 0.5, Vector3(0, 6.7, 0), Color(0.98, 0.82, 0.3), Vector3.ONE, true)
	var horse_colors := [Color(0.98, 0.95, 0.92), Color(0.65, 0.45, 0.3),
		Color(0.95, 0.75, 0.8), Color(0.55, 0.7, 0.95), Color(0.98, 0.85, 0.55),
		Color(0.7, 0.9, 0.75)]
	for i in 6:
		var a := TAU * float(i) / 6.0
		var horse := Node3D.new()
		horse.position = Vector3(cos(a) * 3.8, 0.85, sin(a) * 3.8)
		horse.rotation.y = -a
		_carousel_rotor.add_child(horse)
		_cylinder(horse, 0.06, 4.0, Vector3(0, 1.4, 0), Color(0.85, 0.7, 0.3))
		_box(horse, Vector3(1.5, 0.62, 0.55), Vector3.ZERO, horse_colors[i])
		var head := _box(horse, Vector3(0.62, 0.42, 0.4), Vector3(0.85, 0.42, 0), horse_colors[i])
		head.rotation.z = -0.5
		_box(horse, Vector3(0.5, 0.18, 0.6), Vector3(-0.05, 0.4, 0), Color(0.9, 0.35, 0.4))
		for lx in [-0.55, 0.55]:
			for lz in [-0.18, 0.18]:
				_box(horse, Vector3(0.16, 0.7, 0.16), Vector3(lx, -0.6, lz), horse_colors[i])
		_box(horse, Vector3(0.45, 0.16, 0.16), Vector3(-0.9, 0.25, 0), Color(0.4, 0.3, 0.2))
		_carousel_horses.append(horse)


func _build_ferris_wheel() -> void:
	_platform(16, -129, 8.0, 21, 6, Color(0.96, 0.85, 0.55))
	_platform(17, -134, 8.0, 7, 5, Color(0.97, 0.72, 0.8))
	_sign("かんらんしゃ", Vector3(17, 30.5, -136), Color(0.3, 0.5, 0.9))
	var center := Vector3(17, 18.6, -136)
	for leg_x in [11.5, 22.5]:
		var leg := _cylinder(self, 0.32, 12.5, Vector3((leg_x + 17.0) / 2.0, 13.2, -136),
			Color(0.45, 0.55, 0.75))
		leg.rotation.z = atan2(17.0 - leg_x, 10.6)
	_ferris_wheel = Node3D.new()
	_ferris_wheel.position = center
	add_child(_ferris_wheel)
	for rim_z in [-0.85, 0.85]:
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 8.82
		torus.outer_radius = 9.18
		torus.material = _mat(Color(0.95, 0.55, 0.6))
		rim.mesh = torus
		rim.rotation.x = PI / 2.0
		rim.position.z = rim_z
		_ferris_wheel.add_child(rim)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var spoke := _cylinder(_ferris_wheel, 0.09, 18.0, Vector3.ZERO, Color(0.85, 0.88, 0.92))
		spoke.rotation.z = a + PI / 2.0
		_sphere(_ferris_wheel, 0.26, Vector3(cos(a) * 9.0, sin(a) * 9.0, 0.95),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	_sphere(_ferris_wheel, 0.8, Vector3(0, 0, 0.95), Color(0.98, 0.82, 0.3), Vector3.ONE, true)
	var cabin_colors := [Color(0.95, 0.45, 0.45), Color(0.45, 0.7, 0.95),
		Color(0.98, 0.82, 0.35), Color(0.55, 0.85, 0.55), Color(0.9, 0.6, 0.9),
		Color(0.98, 0.65, 0.35), Color(0.5, 0.85, 0.85), Color(0.95, 0.75, 0.8)]
	for i in 8:
		var cabin := Node3D.new()
		add_child(cabin)
		_cylinder(cabin, 0.06, 0.9, Vector3(0, 0.85, 0), Color(0.5, 0.5, 0.55))
		_box(cabin, Vector3(1.7, 1.5, 1.7), Vector3(0, -0.35, 0), cabin_colors[i])
		_box(cabin, Vector3(1.5, 0.7, 1.74), Vector3(0, 0.05, 0), Color(0.75, 0.9, 0.98))
		var cabin_roof := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.15
		cone.bottom_radius = 1.35
		cone.height = 0.7
		cone.material = _mat(Color(0.98, 0.95, 0.9))
		cabin_roof.mesh = cone
		cabin_roof.position = Vector3(0, 0.75, 0)
		cabin.add_child(cabin_roof)
		_ferris_gondolas.append(cabin)
	_update_ferris_gondolas()


func _update_ferris_gondolas() -> void:
	for i in _ferris_gondolas.size():
		var a := _ferris_angle + TAU * float(i) / 8.0
		_ferris_gondolas[i].position = Vector3(17 + cos(a) * 9.0, 18.6 + sin(a) * 9.0 - 1.15, -136)


## Extra bridges, rails and a wider beam that only exist on やさしい.
## They are toggled by collision layer + visibility, so ふつう is untouched.
func _easy_platform(x: float, z: float, top_y: float, sx: float, sz: float,
		color: Color) -> void:
	_easy_helpers.append(_platform(x, z, top_y, sx, sz, color))


func _easy_rail(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	_box(body, size, Vector3.ZERO, Color(0.95, 0.75, 0.3, 0.75))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_easy_helpers.append(body)


func _build_easy_helpers() -> void:
	var sand := Color(0.98, 0.88, 0.62)
	# stepping stones across the jump gaps
	_easy_platform(0, -8.5, 0.25, 3.2, 3.2, sand)
	_easy_platform(-1.5, -14, 0.75, 3.2, 3.2, sand)
	_easy_platform(-0.5, -20, 1.25, 3.2, 3.2, sand)
	_easy_platform(1, -26, 1.75, 3.2, 3.2, sand)
	# docks either side of the moving platform
	_easy_platform(0, -34.5, 2.0, 6, 3, sand)
	_easy_platform(0, -42, 2.0, 6, 3, sand)
	# guard rails around the sweeper arena (entry/exit stay open)
	_easy_rail(Vector3(-5.9, 2.55, -58), Vector3(0.25, 1.1, 12))
	_easy_rail(Vector3(5.9, 2.55, -58), Vector3(0.25, 1.1, 12))
	# a wide version of the beam with side rails
	_easy_platform(0, -77, 2.52, 3.4, 16, Color(0.99, 0.72, 0.42))
	_easy_rail(Vector3(-1.65, 3.05, -77), Vector3(0.22, 1.0, 16))
	_easy_rail(Vector3(1.65, 3.05, -77), Vector3(0.22, 1.0, 16))
	# side rails over the falling tiles
	_easy_rail(Vector3(-4.9, 3.55, -103), Vector3(0.22, 1.1, 17))
	_easy_rail(Vector3(4.9, 3.55, -103), Vector3(0.22, 1.1, 17))
	# bridge over the final jump
	_easy_platform(90, -237, 8.0, 7, 3.4, sand)
	# extra checkpoints that only count on やさしい
	_checkpoint(Vector3(0, 2.2, -53), Vector3(0, 2.0, -53), "チェックポイント！")
	_checkpoints[-1]["easy_only"] = true
	_checkpoint(Vector3(0, 3.2, -103), Vector3(0, 3.0, -103), "チェックポイント！")
	_checkpoints[-1]["easy_only"] = true


func _apply_difficulty(easy: bool) -> void:
	_easy = easy
	_select_easy = easy
	for helper in _easy_helpers:
		helper.visible = easy
		helper.collision_layer = 1 if easy else 0
	_moving_platform.scale = Vector3(1.35, 1.0, 1.35) if easy else Vector3.ONE
	if _select_panel:
		_select_panel.visible = false
	_save_records()
	_reset_run()


func _show_select() -> void:
	_reset_run()
	_state = "select"
	_select_easy = _easy
	_select_panel.visible = true
	_message_label.text = ""
	_refresh_select_buttons()


func _refresh_select_buttons() -> void:
	for i in _select_buttons.size():
		var selected := (i == 0) == _select_easy
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.35, 0.75, 0.4) if selected else Color(0.88, 0.9, 0.94)
		style.corner_radius_top_left = 16
		style.corner_radius_top_right = 16
		style.corner_radius_bottom_left = 16
		style.corner_radius_bottom_right = 16
		_select_buttons[i].add_theme_stylebox_override("normal", style)
		_select_buttons[i].add_theme_stylebox_override("hover", style)
		_select_buttons[i].add_theme_stylebox_override("pressed", style)
		_select_buttons[i].add_theme_color_override("font_color",
			Color(1, 1, 1) if selected else Color(0.3, 0.35, 0.45))
		_select_buttons[i].add_theme_color_override("font_hover_color",
			Color(1, 1, 1) if selected else Color(0.3, 0.35, 0.45))
		_select_buttons[i].text = ("▶ " if selected else "　") + \
			("やさしい（2段ジャンプ・幅広・ゆっくり）" if i == 0 else "ふつう")


func _confirm_select() -> void:
	_select_panel.visible = false
	_apply_difficulty(_select_easy)
	_play_sfx("depart")


# ---------------------------------------------------------------- player
func _build_character(parent: Node, shirt: Color) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	# body + head + cap (faces +Z)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 0.95
	capsule.material = _mat(shirt)
	body.mesh = capsule
	body.position = Vector3(0, 0.95, 0)
	root.add_child(body)
	_sphere(root, 0.32, Vector3(0, 1.68, 0), Color(0.98, 0.82, 0.66))
	_sphere(root, 0.35, Vector3(0, 1.8, -0.03), Color(0.9, 0.25, 0.25), Vector3(1, 0.62, 1))
	_box(root, Vector3(0.5, 0.07, 0.34), Vector3(0, 1.76, 0.36), Color(0.9, 0.25, 0.25))
	_sphere(root, 0.045, Vector3(-0.11, 1.7, 0.29), Color(0.1, 0.1, 0.12))
	_sphere(root, 0.045, Vector3(0.11, 1.7, 0.29), Color(0.1, 0.1, 0.12))
	var limbs := {}
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.42 * side, 1.28, 0)
		root.add_child(arm)
		_box(arm, Vector3(0.17, 0.62, 0.17), Vector3(0, -0.28, 0), shirt.darkened(0.1))
		_sphere(arm, 0.11, Vector3(0, -0.62, 0), Color(0.98, 0.82, 0.66))
		var leg := Node3D.new()
		leg.position = Vector3(0.17 * side, 0.58, 0)
		root.add_child(leg)
		_box(leg, Vector3(0.2, 0.55, 0.2), Vector3(0, -0.26, 0), Color(0.25, 0.3, 0.55))
		_box(leg, Vector3(0.22, 0.12, 0.34), Vector3(0, -0.53, 0.06), Color(0.95, 0.95, 0.95))
		limbs["arm_l" if side < 0 else "arm_r"] = arm
		limbs["leg_l" if side < 0 else "leg_r"] = leg
	limbs["root"] = root
	return limbs


func _build_player() -> void:
	_player = CharacterBody3D.new()
	_player.floor_snap_length = 0.45
	_player.floor_max_angle = deg_to_rad(50.0)
	add_child(_player)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.85, 0)
	_player.add_child(shape)
	var parts := _build_character(_player, Color(0.2, 0.55, 0.95))
	_visual = parts["root"]
	_arm_l = parts["arm_l"]
	_arm_r = parts["arm_r"]
	_leg_l = parts["leg_l"]
	_leg_r = parts["leg_r"]
	_dust = CPUParticles3D.new()
	_dust.amount = 18
	_dust.lifetime = 0.45
	_dust.emitting = false
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 55.0
	_dust.initial_velocity_min = 0.6
	_dust.initial_velocity_max = 1.6
	_dust.gravity = Vector3(0, -1.5, 0)
	_dust.scale_amount_min = 0.05
	_dust.scale_amount_max = 0.11
	_dust.color = Color(1, 1, 1, 0.55)
	_dust.position = Vector3(0, 0.12, 0)
	_player.add_child(_dust)


# ---------------------------------------------------------------- coaster
func _build_coaster() -> void:
	var points: Array[Vector3] = [
		Vector3(0, 8.6, -133), Vector3(0, 10.0, -145), Vector3(0, 18.0, -160),
		Vector3(0, 26.0, -173),  # crest
		Vector3(0, 20.0, -187), Vector3(0, 7.0, -203),  # big drop
		Vector3(6, 6.0, -219), Vector3(18, 8.0, -229),  # banked turn
		Vector3(30, 15.0, -231), Vector3(38, 7.2, -233),  # hill, then loop entry
		Vector3(47, 7.0, -233), Vector3(52, 9.0, -233), Vector3(53, 13.0, -233),
		Vector3(52, 17.0, -233), Vector3(47, 19.0, -233), Vector3(42, 17.0, -233),
		Vector3(41, 13.0, -233), Vector3(42, 9.0, -233), Vector3(47, 7.0, -233),
		Vector3(58, 7.5, -235), Vector3(66, 8.0, -237), Vector3(76, 8.0, -237),
	]
	for i in points.size():
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var dir := (next - prev).normalized()
		var handle := minf(points[i].distance_to(prev), points[i].distance_to(next)) * 0.36
		_curve.add_point(points[i], -dir * handle, dir * handle)
	_curve.bake_interval = 0.25
	_track_length = _curve.get_baked_length()
	_lift_end_s = _curve.get_closest_offset(Vector3(0, 26, -173))
	_brake_start_s = _track_length - 20.0

	# parallel-transport frames so the loop rolls smoothly instead of flipping
	var up := Vector3.UP
	var prev_tangent := _tangent_at(0.0)
	var s := 0.0
	while s <= _track_length:
		var tangent := _tangent_at(s)
		if prev_tangent.length() > 0.5 and tangent.length() > 0.5:
			var rot := Quaternion(prev_tangent, tangent)
			up = (rot * up).normalized()
		up = (up - tangent * up.dot(tangent)).normalized()
		_frame_ups.append(up)
		prev_tangent = tangent
		s += _frame_step

	# sleepers, rails, supports
	var rail_color := Color(0.85, 0.3, 0.3)
	var sleeper_color := Color(0.58, 0.44, 0.3)
	s = 0.0
	var support_count := 0
	while s < _track_length:
		var frame := _frame_at(s)
		var pos: Vector3 = frame["pos"]
		var tangent: Vector3 = frame["tangent"]
		var fup: Vector3 = frame["up"]
		var right: Vector3 = tangent.cross(fup).normalized()
		var basis := Basis(right, fup, -tangent)
		var sleeper := _box(self, Vector3(1.8, 0.12, 0.45), pos - fup * 0.12, sleeper_color)
		sleeper.transform.basis = basis
		for side in [-0.58, 0.58]:
			var rail := _box(self, Vector3(0.1, 0.14, 1.75),
				pos + right * side + fup * 0.02, rail_color)
			rail.transform.basis = basis
		support_count += 1
		if support_count % 6 == 0 and fup.y > 0.6 and pos.y > -4.0:
			var height := pos.y + 8.0
			_cylinder(self, 0.2, height, Vector3(pos.x, pos.y - height / 2.0 - 0.2, pos.z),
				Color(0.55, 0.58, 0.65))
		s += 1.6

	# cart with the rider, arms ready to go up
	_cart = Node3D.new()
	add_child(_cart)
	_box(_cart, Vector3(1.5, 0.55, 2.3), Vector3(0, 0.42, 0), Color(0.95, 0.55, 0.15))
	_box(_cart, Vector3(1.34, 0.5, 0.5), Vector3(0, 0.78, -0.95), Color(0.9, 0.3, 0.25))
	_box(_cart, Vector3(1.34, 0.85, 0.32), Vector3(0, 0.85, 0.95), Color(0.9, 0.3, 0.25))
	for wx in [-0.58, 0.58]:
		for wz in [-0.8, 0.8]:
			var wheel := _cylinder(_cart, 0.24, 0.14, Vector3(wx, 0.05, wz), Color(0.2, 0.2, 0.24))
			wheel.rotation.z = PI / 2.0
	var rider := _build_character(_cart, Color(0.2, 0.55, 0.95))
	var rider_root: Node3D = rider["root"]
	rider_root.position = Vector3(0, 0.42, 0.35)
	rider_root.rotation.y = PI  # face -Z, the direction of travel
	_cart_arm_l = rider["arm_l"]
	_cart_arm_r = rider["arm_r"]
	var leg_l: Node3D = rider["leg_l"]
	var leg_r: Node3D = rider["leg_r"]
	leg_l.rotation.x = -1.35
	leg_r.rotation.x = -1.35
	_wind = CPUParticles3D.new()
	_wind.amount = 40
	_wind.lifetime = 0.35
	_wind.emitting = false
	_wind.local_coords = false
	_wind.direction = Vector3(0, 0, 1)
	_wind.spread = 24.0
	_wind.initial_velocity_min = 14.0
	_wind.initial_velocity_max = 22.0
	_wind.gravity = Vector3.ZERO
	_wind.scale_amount_min = 0.03
	_wind.scale_amount_max = 0.07
	_wind.color = Color(1, 1, 1, 0.7)
	_wind.position = Vector3(0, 1.4, -1.6)
	_cart.add_child(_wind)
	_place_cart(0.0)


func _tangent_at(s: float) -> Vector3:
	var a := _curve.sample_baked(clampf(s, 0.0, _track_length))
	var b := _curve.sample_baked(clampf(s + 0.6, 0.0, _track_length))
	if a.distance_squared_to(b) < 0.0001:
		b = a
		a = _curve.sample_baked(clampf(s - 0.6, 0.0, _track_length))
	return (b - a).normalized()


func _frame_at(s: float) -> Dictionary:
	var pos := _curve.sample_baked(clampf(s, 0.0, _track_length))
	var tangent := _tangent_at(s)
	var idx := clampi(int(round(s / _frame_step)), 0, _frame_ups.size() - 1)
	var up: Vector3 = _frame_ups[idx]
	up = (up - tangent * up.dot(tangent))
	if up.length() < 0.05:
		up = Vector3.UP - tangent * tangent.y
	up = up.normalized()
	return {"pos": pos, "tangent": tangent, "up": up}


func _place_cart(s: float) -> Dictionary:
	var frame := _frame_at(s)
	var pos: Vector3 = frame["pos"]
	var tangent: Vector3 = frame["tangent"]
	var up: Vector3 = frame["up"]
	# bank into horizontal turns (not while upside down in the loop)
	var ahead_tangent := _tangent_at(minf(s + 7.0, _track_length))
	var turn := tangent.cross(ahead_tangent).y
	var bank_target := clampf(turn * 1.8, -0.45, 0.45) * clampf(up.y, 0.0, 1.0)
	_coaster_bank = lerpf(_coaster_bank, bank_target, 0.06)
	var rolled_up := up.rotated(tangent, _coaster_bank).normalized()
	var right := tangent.cross(rolled_up).normalized()
	_cart.transform = Transform3D(Basis(right, rolled_up, -tangent), pos + rolled_up * 0.18)
	frame["up"] = rolled_up
	frame["right"] = right
	return frame


# ---------------------------------------------------------------- HUD / sfx
func _hud_label(text: String, size: int, color: Color, rect: Rect2,
		align := HORIZONTAL_ALIGNMENT_LEFT, anchor_right := 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	label.add_theme_constant_override("outline_size", 10)
	label.anchor_left = anchor_right
	label.anchor_right = anchor_right
	label.offset_left = rect.position.x
	label.offset_top = rect.position.y
	label.offset_right = rect.position.x + rect.size.x
	label.offset_bottom = rect.position.y + rect.size.y
	label.horizontal_alignment = align
	$HUD.add_child(label) if has_node("HUD") else add_child(label)
	return label


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	_objective_label = _hud_label("", 40, Color(0.12, 0.22, 0.5),
		Rect2(-450, 10, 900, 56), HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	_timer_label = _hud_label("", 34, Color(0.15, 0.2, 0.3), Rect2(20, 14, 420, 50))
	_stars_label = _hud_label("", 38, Color(0.8, 0.55, 0.05),
		Rect2(-340, 12, 320, 54), HORIZONTAL_ALIGNMENT_RIGHT, 1.0)
	_message_label = _hud_label("", 44, Color(0.85, 0.3, 0.2),
		Rect2(-550, -170, 1100, 64), HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	_message_label.anchor_top = 1.0
	_message_label.anchor_bottom = 1.0
	_speed_label = _hud_label("", 64, Color(0.85, 0.25, 0.2),
		Rect2(-340, 84, 320, 80), HORIZONTAL_ALIGNMENT_RIGHT, 1.0)
	var controls := _hud_label(
		"WASD/左スティック 移動 ・ Space/A ジャンプ ・ Shift/B ダッシュ ・ E/Y 乗る ・ C/X 視点 ・ R/Start 最初から",
		22, Color(0.25, 0.3, 0.4), Rect2(-620, -44, 1240, 36),
		HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	controls.anchor_top = 1.0
	controls.anchor_bottom = 1.0
	_select_panel = PanelContainer.new()
	_select_panel.anchor_left = 0.5
	_select_panel.anchor_top = 0.5
	_select_panel.anchor_right = 0.5
	_select_panel.anchor_bottom = 0.5
	_select_panel.offset_left = -340
	_select_panel.offset_top = -190
	_select_panel.offset_right = 340
	_select_panel.offset_bottom = 190
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(1, 1, 1, 0.92)
	panel_style.corner_radius_top_left = 24
	panel_style.corner_radius_top_right = 24
	panel_style.corner_radius_bottom_left = 24
	panel_style.corner_radius_bottom_right = 24
	panel_style.content_margin_left = 36
	panel_style.content_margin_right = 36
	panel_style.content_margin_top = 28
	panel_style.content_margin_bottom = 28
	_select_panel.add_theme_stylebox_override("panel", panel_style)
	hud.add_child(_select_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	_select_panel.add_child(vbox)
	var title := Label.new()
	title.text = "アスレチック＆ジェットコースター"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.12, 0.22, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	for i in 2:
		var button := Button.new()
		button.custom_minimum_size = Vector2(560, 72)
		button.add_theme_font_size_override("font_size", 30)
		var easy_choice := i == 0
		button.pressed.connect(func() -> void:
			_select_easy = easy_choice
			_confirm_select())
		vbox.add_child(button)
		_select_buttons.append(button)
	var hint := Label.new()
	hint.text = "十字キー／スティックで選んで A ・ 1/2キー ・ クリック"
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(0.35, 0.4, 0.5))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)
	_select_panel.visible = false


func _build_sfx() -> void:
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_players.append(player)
	_sfx["jump"] = _glide_stream(380.0, 760.0, 0.16, 0.22)
	_sfx["star"] = _tone_stream([[1318.5, 0.09], [1760.0, 0.2]], 0.24)
	_sfx["checkpoint"] = _tone_stream([[659.25, 0.1], [987.77, 0.22]], 0.24)
	_sfx["bounce"] = _glide_stream(220.0, 880.0, 0.32, 0.3)
	_sfx["hit"] = _glide_stream(320.0, 140.0, 0.22, 0.3)
	_sfx["fall"] = _glide_stream(700.0, 240.0, 0.4, 0.2)
	_sfx["fanfare"] = _tone_stream(
		[[523.25, 0.14], [659.25, 0.14], [783.99, 0.14], [1046.5, 0.55]], 0.3)
	_sfx["depart"] = _tone_stream([[392.0, 0.12], [523.25, 0.12], [659.25, 0.3]], 0.26)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.stream = _music_stream()
	_bgm_player.volume_db = -19.0
	add_child(_bgm_player)
	_bgm_player.play()


## A cheerful calliope-style loop, synthesized like the sound effects.
func _music_stream() -> AudioStreamWAV:
	var beat := 0.42
	# [midi note, beats]; 0 = rest. Two phrases, then a variation.
	var melody := [
		[72, 1], [76, 1], [79, 1], [76, 1], [81, 1], [79, 1], [76, 1], [72, 1],
		[77, 1], [81, 1], [79, 1], [76, 1], [74, 1], [76, 1], [72, 2],
		[72, 1], [76, 1], [79, 1], [76, 1], [81, 1], [79, 1], [76, 1], [72, 1],
		[74, 1], [79, 1], [76, 1], [74, 1], [72, 3], [0, 1],
	]
	var bass := [48, 55, 53, 55, 48, 55, 50, 55]
	var total_beats := 0.0
	for note in melody:
		total_beats += note[1]
	var samples := PackedFloat32Array()
	samples.resize(int(total_beats * beat * SFX_RATE))
	var idx := 0
	for note in melody:
		var count := int(note[1] * beat * SFX_RATE)
		var freq := 440.0 * pow(2.0, (float(note[0]) - 69.0) / 12.0) if note[0] > 0 else 0.0
		for i in count:
			var t := float(idx) / SFX_RATE
			var lt := float(i) / SFX_RATE
			var env := exp(-lt * 3.2)
			var value := 0.0
			if freq > 0.0:
				value += (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)) * 0.16 * env
			var beat_index := int(t / beat)
			var bass_freq := 440.0 * pow(2.0, (float(bass[beat_index % bass.size()]) - 69.0) / 12.0)
			var bass_env := exp(-fmod(t, beat) * 5.0)
			value += sin(TAU * bass_freq * t) * 0.13 * bass_env
			samples[idx] = value
			idx += 1
	var stream := _wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = samples.size()
	return stream


func _play_sfx(sfx_name: String, volume_db := -5.0) -> void:
	if _muted or not _sfx.has(sfx_name):
		return
	var player := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_players.size()
	player.stream = _sfx[sfx_name]
	player.volume_db = volume_db
	player.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SFX_RATE
	stream.data = data
	return stream


func _tone_stream(notes: Array, volume: float) -> AudioStreamWAV:
	var total := 0.0
	for note in notes:
		total += note[1]
	var samples := PackedFloat32Array()
	samples.resize(int(total * SFX_RATE))
	var t := 0.0
	var idx := 0
	for note in notes:
		var freq: float = note[0]
		var dur: float = note[1]
		var count := int(dur * SFX_RATE)
		for i in count:
			var lt := float(i) / SFX_RATE
			var env := exp(-lt * 6.0)
			samples[idx] = sin(TAU * freq * (t + lt)) * volume * env
			idx += 1
		t += dur
	return _wav(samples)


func _glide_stream(from_hz: float, to_hz: float, dur: float, volume: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var count := int(dur * SFX_RATE)
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var ratio := float(i) / count
		var freq := lerpf(from_hz, to_hz, ratio)
		phase += TAU * freq / SFX_RATE
		samples[i] = sin(phase) * volume * sin(PI * ratio)
	return _wav(samples)


# ---------------------------------------------------------------- run state
func _best_key() -> String:
	return "easy" if _easy else "normal"


func _load_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://athletic_records.cfg") == OK:
		_best_times["normal"] = float(cfg.get_value("records", "best_time", 0.0))
		_best_times["easy"] = float(cfg.get_value("records", "best_time_easy", 0.0))
		_easy = bool(cfg.get_value("records", "easy", true))


func _save_records() -> void:
	if _autotest:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_time", _best_times["normal"])
	cfg.set_value("records", "best_time_easy", _best_times["easy"])
	cfg.set_value("records", "easy", _easy)
	cfg.save("user://athletic_records.cfg")


func _reset_run() -> void:
	_state = "play"
	_elapsed = 0.0
	_time = 0.0
	_falls = 0
	_stars_got = 0
	_respawn = Vector3(0, 0.2, 3)
	_coaster_s = 0.0
	_coaster_v = 0.0
	_coaster_max_v = 0.0
	_coaster_min_up = 1.0
	_coaster_bank = 0.0
	_first_person = false
	_cam_yaw = 0.0
	_cam_pitch = 0.42
	_cam_snap = true
	_player.visible = true
	if _ride_rider:
		_ride_rider.visible = false
	_player.global_position = _respawn
	_horiz = Vector3.ZERO
	_vy = 0.0
	_knock = Vector3.ZERO
	_place_cart(0.0)
	for star in _stars:
		star["taken"] = false
		(star["node"] as Node3D).visible = true
	for tile in _tiles:
		tile["state"] = "idle"
		tile["timer"] = 0.0
		var body := tile["body"] as StaticBody3D
		body.visible = true
		body.collision_layer = 1
	for cp in _checkpoints:
		cp["done"] = false
		(cp["flag_mat"] as StandardMaterial3D).albedo_color = Color(0.75, 0.75, 0.78)
	_show_message("やさしい：空中でもう一度ジャンプで2段ジャンプ！" if _easy
		else "ゴールまで走り抜けよう！", 2.5)
	_update_hud()


func _show_message(text: String, seconds := 2.0) -> void:
	_message_label.text = text
	_message_timer = seconds


func _format_time(t: float) -> String:
	var minutes := int(t) / 60
	var seconds := t - minutes * 60.0
	return "%d:%05.2f" % [minutes, seconds]


func _update_hud() -> void:
	var best := ""
	var best_time: float = _best_times[_best_key()]
	if best_time > 0.0:
		best = "ベスト " + _format_time(best_time) + " / "
	_timer_label.text = ("やさしい " if _easy else "ふつう ") + _format_time(_time) \
		+ "\n" + best + "落下 %d回" % _falls
	_stars_label.text = "★ %d / %d" % [_stars_got, _stars.size()]
	if _state == "select":
		_objective_label.text = "ステージをえらんでね"
		_speed_label.text = ""
	elif _state == "coaster":
		_objective_label.text = "ジェットコースター！"
		_speed_label.text = "%d km/h" % int(_coaster_v * 3.6)
	elif _state == "finished":
		_objective_label.text = "ゴール！"
		_speed_label.text = ""
	elif _state == "ride":
		_objective_label.text = "メリーゴーラウンド" if _ride_kind == "carousel" else "かんらんしゃ"
		_speed_label.text = ""
	else:
		_speed_label.text = ""
		var p := _player.global_position
		if _near_carousel(p):
			_objective_label.text = "E/Y メリーゴーラウンドに乗る"
			return
		if _near_ferris(p):
			_objective_label.text = "E/Y かんらんしゃに乗る"
			return
		if p.x > 60.0:
			_objective_label.text = "最後のジャンプでゴールへ！"
		elif p.z > -33.0:
			_objective_label.text = "ジャンプで進もう"
		elif p.z > -52.0:
			_objective_label.text = "動く床に乗って渡ろう"
		elif p.z > -65.0:
			_objective_label.text = "回転バーをよけよう"
		elif p.z > -86.0:
			_objective_label.text = "一本橋を渡ろう（ハンマー注意）"
		elif p.z > -111.0:
			_objective_label.text = "落ちる床を素早く渡ろう"
		elif p.z > -122.0:
			_objective_label.text = "バウンド台で乗り場へ！"
		else:
			_objective_label.text = "カートのそばで Eキー"


func _input(event: InputEvent) -> void:
	if _state == "select":
		if event is InputEventKey:
			var select_key := event as InputEventKey
			if select_key.pressed and not select_key.echo:
				match select_key.physical_keycode:
					KEY_1:
						_select_easy = true
						_confirm_select()
					KEY_2:
						_select_easy = false
						_confirm_select()
					KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S:
						_select_easy = not _select_easy
						_refresh_select_buttons()
					KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
						_confirm_select()
		if event is InputEventJoypadButton:
			var select_button := event as InputEventJoypadButton
			if select_button.pressed:
				match select_button.button_index:
					JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, \
					JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
						_select_easy = not _select_easy
						_refresh_select_buttons()
					JOY_BUTTON_A, JOY_BUTTON_START:
						_confirm_select()
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) != 0:
			_cam_yaw -= motion.relative.x * 0.005
			_cam_pitch = clampf(_cam_pitch + motion.relative.y * 0.004, 0.08, 1.15)
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.8, 7.0, 14.0)
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.8, 7.0, 14.0)
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_SPACE:
					_jump_buffer = 0.12
				KEY_E:
					_try_board()
				KEY_C:
					if _state == "coaster":
						_first_person = not _first_person
						_cam_snap = true
				KEY_R:
					_reset_run()
				KEY_ESCAPE:
					_show_select()
				KEY_M:
					_muted = not _muted
					_bgm_player.stream_paused = _muted
					_show_message("音オフ" if _muted else "音オン", 1.2)
		elif not key.pressed and key.physical_keycode == KEY_SPACE:
			if _state == "play" and _vy > 4.0:
				_vy = 4.0  # short hop when released early
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.pressed:
			match button.button_index:
				JOY_BUTTON_A:
					_jump_buffer = 0.12
				JOY_BUTTON_Y:
					_try_board()
				JOY_BUTTON_X:
					if _state == "coaster":
						_first_person = not _first_person
						_cam_snap = true
				JOY_BUTTON_START:
					_reset_run()
				JOY_BUTTON_BACK:
					_show_select()
		elif button.button_index == JOY_BUTTON_A:
			if _state == "play" and _vy > 4.0:
				_vy = 4.0


func _near_carousel(p: Vector3) -> bool:
	return Vector2(p.x + 13.0, p.z + 2.0).length() < 6.5 and p.y < 2.5


func _near_ferris(p: Vector3) -> bool:
	return Vector2(p.x - 17.0, p.z + 133.0).length() < 5.0 and p.y > 6.5


func _try_board() -> void:
	if _state != "play":
		return
	var p := _player.global_position
	if _near_carousel(p):
		_start_ride("carousel")
	elif _near_ferris(p):
		_start_ride("ferris")
	elif absf(p.x) < 5.0 and p.z < -122.0 and p.z > -136.0 and p.y > 6.5:
		_start_coaster()


func _start_ride(kind: String) -> void:
	_state = "ride"
	_ride_kind = kind
	_ride_timer = 0.0
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("depart")
	if kind == "carousel":
		_ride_duration = 14.0
		_ride_return = Vector3(-6.5, 0.2, -2)
		_show_message("メリーゴーラウンド！", 2.5)
	else:
		_ride_duration = TAU / 0.4
		# board whichever gondola is nearest the bottom right now
		var best := 0
		var best_y := 999.0
		for i in _ferris_gondolas.size():
			if _ferris_gondolas[i].position.y < best_y:
				best_y = _ferris_gondolas[i].position.y
				best = i
		_ride_gondola = best
		_ride_return = Vector3(17, 8.2, -132.5)
		_show_message("かんらんしゃ！ てっぺんの星を取ろう", 2.5)


func _finish_ride() -> void:
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_player.global_position = _ride_return
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("checkpoint")
	_show_message("たのしかったね！", 2.0)


func _update_ride(delta: float) -> void:
	_ride_timer += delta
	if _ride_kind == "carousel":
		var a := _carousel_rotor.rotation.y
		var horse_pos := Vector3(-13 + cos(a) * 3.8, 1.28 + sin(_elapsed * 2.2) * 0.22,
			-2 - sin(a) * 3.8)
		_ride_rider.global_position = horse_pos
		_ride_rider.rotation.y = -a + PI / 2.0
	else:
		_ride_rider.global_position = _ferris_gondolas[_ride_gondola].position + Vector3(0, -0.55, 0)
		_ride_rider.rotation.y = 0.0
	if _ride_timer >= _ride_duration:
		_finish_ride()


func _start_coaster() -> void:
	_state = "coaster"
	_coaster_s = 0.0
	_coaster_v = 3.0
	_coaster_max_v = 0.0
	_coaster_min_up = 1.0
	_player.visible = false
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("depart")
	_show_message("出発進行！ Cキーで視点切替", 2.5)


func _finish_coaster() -> void:
	_state = "play"
	_player.visible = true
	_player.global_position = Vector3(79, 8.2, -233.5)
	_respawn = Vector3(79, 8.2, -233.5)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = -PI / 2.0  # face east toward the goal
	_cam_snap = true
	_wind.emitting = false
	_show_message("コースター制覇！ ゴールは目の前", 2.5)
	_play_sfx("checkpoint")


func _finish_run() -> void:
	_state = "finished"
	_play_sfx("fanfare")
	for emitter in _confetti:
		emitter.restart()
	var record := ""
	var best_time: float = _best_times[_best_key()]
	if not _autotest and (best_time <= 0.0 or _time < best_time):
		_best_times[_best_key()] = _time
		_save_records()
		record = " 新記録！"
	_show_message("ゴール！ %s ★%d/%d 落下%d回%s（Rキーでもう一度）" % [
		_format_time(_time), _stars_got, _stars.size(), _falls, record], 12.0)


func _respawn_player() -> void:
	_falls += 1
	for tile in _tiles:  # never respawn onto a missing tile
		tile["state"] = "idle"
		tile["timer"] = 0.0
		var body := tile["body"] as StaticBody3D
		body.visible = true
		body.collision_layer = 1
	_player.global_position = _respawn
	_horiz = Vector3.ZERO
	_vy = 0.0
	_knock = Vector3.ZERO
	_cam_snap = true
	_play_sfx("fall")
	_show_message("落ちちゃった！ チェックポイントから", 1.6)


# ---------------------------------------------------------------- per-frame
func _stick_deadzone(v: Vector2) -> Vector2:
	var length := v.length()
	if length < 0.18:
		return Vector2.ZERO
	return v.normalized() * clampf((length - 0.18) / 0.82, 0.0, 1.0)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		_show_message("コントローラー接続: " + Input.get_joy_name(device), 2.5)
	else:
		_show_message("コントローラーが切れました", 2.5)


func _process(delta: float) -> void:
	_elapsed += delta
	if not Input.get_connected_joypads().is_empty():
		var look := _stick_deadzone(Vector2(
			Input.get_joy_axis(0, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)))
		if look != Vector2.ZERO:
			_cam_yaw -= look.x * delta * 2.4
			_cam_pitch = clampf(_cam_pitch + look.y * delta * 1.7, 0.08, 1.15)
	if _state == "play" or _state == "coaster":
		_time += delta
	_select_stick_cooldown = maxf(_select_stick_cooldown - delta, 0.0)
	if _state == "select" and _select_stick_cooldown <= 0.0 \
			and not Input.get_connected_joypads().is_empty():
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.65:
			_select_easy = not _select_easy
			_select_stick_cooldown = 0.35
			_refresh_select_buttons()
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			_message_label.text = ""
	var carousel_speed := 0.72 if (_state == "ride" and _ride_kind == "carousel") else 0.25
	_carousel_rotor.rotation.y += delta * carousel_speed
	for i in _carousel_horses.size():
		_carousel_horses[i].position.y = 0.85 + sin(_elapsed * 2.2 + i * 1.05) * 0.22
	var ferris_speed := 0.4 if (_state == "ride" and _ride_kind == "ferris") else 0.12
	_ferris_angle -= delta * ferris_speed
	_ferris_wheel.rotation.z = _ferris_angle
	_update_ferris_gondolas()
	if _state == "ride":
		_update_ride(delta)
	for star in _stars:
		if not star["taken"]:
			var node := star["node"] as Node3D
			node.rotation.y += delta * 2.4
			node.position.y = (star["pos"] as Vector3).y + sin(_elapsed * 2.2) * 0.14
	_update_camera(delta)
	_update_hud()


func _update_camera(delta: float) -> void:
	var target_pos: Vector3
	var look_pos: Vector3
	var target_fov := 70.0
	if _state == "ride" and _ride_kind == "carousel":
		var orbit := _elapsed * 0.35
		target_pos = Vector3(-13 + sin(orbit) * 12.5, 5.5, -2 + cos(orbit) * 12.5)
		look_pos = _ride_rider.global_position + Vector3(0, 0.8, 0)
	elif _state == "ride":
		var orbit := 0.7 + sin(_elapsed * 0.18) * 0.35
		target_pos = Vector3(17 + sin(orbit) * 24.0, 19.0, -136 + cos(orbit) * 24.0)
		look_pos = Vector3(17, 18.0, -136)
	elif _state == "coaster":
		var frame := _frame_at(_coaster_s)
		var pos: Vector3 = frame["pos"]
		var tangent: Vector3 = frame["tangent"]
		var up: Vector3 = _cart.transform.basis.y
		target_fov = 70.0 + clampf((_coaster_v - 10.0) * 0.9, 0.0, 22.0)
		if _first_person:
			target_pos = pos + up * 1.85
			look_pos = pos + up * 1.6 + tangent * 12.0
		else:
			# trail along the track itself, so the loop never puts the
			# camera inside the rails
			var chase := lerpf(8.0, 10.5, clampf(up.y, 0.0, 1.0))
			var behind := _frame_at(maxf(_coaster_s - chase, 0.0))
			target_pos = (behind["pos"] as Vector3) + (behind["up"] as Vector3) * 2.6
			look_pos = pos + tangent * 5.0 + up * 0.8
	else:
		var forward := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
		var offset := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch),
			cos(_cam_yaw) * cos(_cam_pitch)) * _cam_dist
		target_pos = _player.global_position + Vector3(0, 1.7, 0) + offset
		look_pos = _player.global_position + Vector3(0, 1.5, 0) + forward * 1.6
		if _horiz.length() > 9.0:
			target_fov = 76.0
	if _cam_snap or _first_person:
		camera.global_position = target_pos
		_cam_snap = false
	else:
		var weight := clampf(delta * (12.0 if _state == "coaster" else 10.0), 0.0, 1.0)
		camera.global_position = camera.global_position.lerp(target_pos, weight)
	if camera.global_position.distance_squared_to(look_pos) > 0.01:
		camera.look_at(look_pos, _cart.transform.basis.y if _state == "coaster" else Vector3.UP)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 4.0, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	# gimmicks keep moving in every state
	_moving_platform.position.x = sin(_elapsed * (0.4 if _easy else 0.6)) * (3.6 if _easy else 4.2)
	_sweeper_angle += delta * (0.5 if _easy else 0.85)
	_sweeper.rotation.y = -_sweeper_angle
	_pendulum_angle = sin(_elapsed * (0.85 if _easy else 1.15)) * (0.6 if _easy else 0.75)
	_pendulum.rotation.z = _pendulum_angle
	_update_tiles(delta)
	if _state == "coaster":
		_update_coaster(delta)
	elif _state == "play":
		_update_player(delta)
	_check_pickups()


func _update_player(delta: float) -> void:
	_knock_cooldown = maxf(_knock_cooldown - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	var ix := 0.0
	var iz := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		ix -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		ix += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		iz += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		iz -= 1.0
	if not Input.get_connected_joypads().is_empty():
		var stick := _stick_deadzone(Vector2(
			Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)))
		ix += stick.x
		iz -= stick.y
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT):
			ix -= 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT):
			ix += 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP):
			iz += 1.0
		if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN):
			iz -= 1.0
	var forward := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	var right := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw))
	var wish := right * ix + forward * iz
	if wish.length() > 1.0:
		wish = wish.normalized()
	var dashing := Input.is_physical_key_pressed(KEY_SHIFT)
	if not Input.get_connected_joypads().is_empty():
		dashing = dashing or Input.is_joy_button_pressed(0, JOY_BUTTON_B) \
			or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER) \
			or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35
	var speed := DASH_SPEED if dashing else RUN_SPEED
	var accel := 42.0 if _player.is_on_floor() else 14.0
	_horiz = _horiz.move_toward(wish * speed, accel * delta)
	if _player.is_on_floor():
		_coyote = 0.12
		_air_jumps = 1 if _easy else 0
		if _vy < 0.0:
			_vy = -1.0
	if _jump_buffer > 0.0 and (_player.is_on_floor() or _coyote > 0.0):
		_vy = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		_squash = -0.25
		_play_sfx("jump", -10.0)
	elif _jump_buffer > 0.0 and _air_jumps > 0:
		# やさしい only: one extra jump in mid-air to recover from a fall
		_air_jumps -= 1
		_vy = 9.4
		_jump_buffer = 0.0
		_squash = -0.3
		_dust.restart()
		_play_sfx("jump", -6.0)
	else:
		_vy = maxf(_vy - GRAVITY * delta, -32.0)
	_knock = _knock.move_toward(Vector3.ZERO, 26.0 * delta)
	var prev_vy := _vy
	_player.velocity = Vector3(_horiz.x + _knock.x, _vy, _horiz.z + _knock.z)
	_player.move_and_slide()
	if _player.is_on_floor() and not _was_on_floor and prev_vy < -9.0:
		_squash = 0.3
	_was_on_floor = _player.is_on_floor()
	_animate_character(delta, wish)
	_check_hazards()
	if _player.global_position.y < -4.0:
		_respawn_player()


func _animate_character(delta: float, wish: Vector3) -> void:
	var speed := _horiz.length()
	if wish.length() > 0.1:
		var target_yaw := atan2(wish.x, wish.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw,
			clampf(delta * 12.0, 0.0, 1.0))
	_squash = move_toward(_squash, 0.0, delta * 2.2)
	_visual.scale = Vector3(1.0 + _squash * 0.5, 1.0 - _squash, 1.0 + _squash * 0.5)
	if not _player.is_on_floor():
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.6, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.6, delta * 8.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.5, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.4, delta * 8.0)
	elif speed > 0.6:
		_walk_phase += delta * speed * 1.55
		var swing := sin(_walk_phase) * 0.85
		_arm_l.rotation.x = swing
		_arm_r.rotation.x = -swing
		_leg_l.rotation.x = -swing
		_leg_r.rotation.x = swing
		_visual.position.y = absf(sin(_walk_phase)) * 0.07
	else:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 8.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_visual.position.y = 0.0
	_dust.emitting = _player.is_on_floor() and speed > 6.0


func _knock_player(direction: Vector3, power: float, up_velocity: float, text: String) -> void:
	if _knock_cooldown > 0.0:
		return
	_knock_cooldown = 0.8
	_knockbacks += 1
	_knock = direction.normalized() * power
	_vy = up_velocity
	Input.start_joy_vibration(0, 0.45, 0.8, 0.2)
	_play_sfx("hit")
	_show_message(text, 1.4)


func _check_hazards() -> void:
	var p := _player.global_position
	# sweeper bar: distance from the rotating segment
	var center := Vector3(0, 2.0, -58)
	var dir := Vector3(cos(_sweeper_angle), 0, sin(_sweeper_angle))
	var rel := Vector3(p.x - center.x, 0, p.z - center.z)
	var along := clampf(rel.dot(dir), -5.3, 5.3)
	var closest := center + dir * along
	if Vector2(p.x - closest.x, p.z - closest.z).length() < 0.8 \
			and p.y > 1.7 and p.y < 3.3 and absf(along) > 0.9:
		var bar_velocity := Vector3(rel.z, 0, -rel.x).normalized()
		_knock_player(bar_velocity, 5.5 if _easy else 7.5, 3.5 if _easy else 4.5, "バーに当たった！")
	# pendulum hammer
	var hammer := Vector3(0, 9.5, -77) + Vector3(0, -6.0, 0).rotated(Vector3(0, 0, 1), _pendulum_angle)
	if p.distance_to(hammer + Vector3(0, -0.6, 0)) < 1.7:
		var swing_dir := signf(cos(_elapsed * (0.85 if _easy else 1.15)))
		_knock_player(Vector3(swing_dir, 0, 0), 5.0 if _easy else 7.0, 3.0 if _easy else 3.5, "ハンマーに当たった！")
	# bounce pads / trampoline
	for pad in _bounce_pads:
		var pad_pos: Vector3 = pad["pos"]
		if Vector2(p.x - pad_pos.x, p.z - pad_pos.z).length() < float(pad["radius"]) \
				and p.y > pad_pos.y - 0.4 and p.y < pad_pos.y + 1.4 and _vy <= 2.0:
			_vy = float(pad["vy"])
			_squash = -0.35
			Input.start_joy_vibration(0, 0.25, 0.45, 0.15)
			_play_sfx("bounce")
			_show_message("とんだ！", 1.2)
	# falling tiles: standing on one starts its countdown
	for tile in _tiles:
		if tile["state"] == "idle":
			var tp: Vector3 = tile["pos"]
			if absf(p.x - tp.x) < 1.45 and absf(p.z - tp.z) < 1.45 \
					and absf(p.y - tp.y) < 0.6 and _player.is_on_floor():
				tile["state"] = "shaking"
				tile["timer"] = 2.0 if _easy else 1.0


func _update_tiles(delta: float) -> void:
	for tile in _tiles:
		var body := tile["body"] as StaticBody3D
		match tile["state"]:
			"shaking":
				tile["timer"] = float(tile["timer"]) - delta
				body.position.x = (tile["pos"] as Vector3).x + sin(_elapsed * 60.0) * 0.03
				if float(tile["timer"]) <= 0.0:
					tile["state"] = "gone"
					tile["timer"] = 3.0
					body.visible = false
					body.collision_layer = 0
					_tiles_fallen += 1
			"gone":
				tile["timer"] = float(tile["timer"]) - delta
				if float(tile["timer"]) <= 0.0:
					tile["state"] = "idle"
					body.visible = true
					body.collision_layer = 1
					body.position.x = (tile["pos"] as Vector3).x


func _check_pickups() -> void:
	var focus := _player.global_position
	if _state == "coaster":
		focus = _cart.global_position
	elif _state == "ride":
		focus = _ride_rider.global_position
	for star in _stars:
		if not star["taken"] and focus.distance_to(star["pos"]) < (2.7 if _easy else 2.2):
			star["taken"] = true
			(star["node"] as Node3D).visible = false
			_stars_got += 1
			_play_sfx("star")
			_show_message("★ ゲット！ %d/%d" % [_stars_got, _stars.size()], 1.4)
	if _state != "play":
		return
	var p := _player.global_position
	for cp in _checkpoints:
		if cp.get("easy_only", false) and not _easy:
			continue
		if not cp["done"]:
			var trigger: Vector3 = cp["trigger"]
			if Vector2(p.x - trigger.x, p.z - trigger.z).length() < 4.6 \
					and absf(p.y - trigger.y) < 3.0:
				cp["done"] = true
				_respawn = cp["pos"]
				(cp["flag_mat"] as StandardMaterial3D).albedo_color = Color(0.3, 0.85, 0.4)
				_play_sfx("checkpoint")
				_show_message(cp["label"], 1.6)
	if p.x > 98.6 and absf(p.z + 237.0) < 3.4 and p.y > 6.5 and p.y < 10.5:
		_finish_run()


func _update_coaster(delta: float) -> void:
	var frame := _frame_at(_coaster_s)
	var tangent: Vector3 = frame["tangent"]
	if _coaster_s < _lift_end_s:
		_coaster_v = move_toward(_coaster_v, 6.5, 4.5 * delta)  # chain lift
	elif _coaster_s > _brake_start_s:
		_coaster_v = move_toward(_coaster_v, 5.0, 11.0 * delta)  # brake run
	else:
		# gravity along the track: the drop is what makes it fast
		_coaster_v += (-22.0 * tangent.y - 0.004 * _coaster_v * absf(_coaster_v)) * delta
		_coaster_v = clampf(_coaster_v, 6.0, 36.0)
	_coaster_s += _coaster_v * delta
	_coaster_max_v = maxf(_coaster_max_v, _coaster_v)
	var placed := _place_cart(_coaster_s)
	_coaster_min_up = minf(_coaster_min_up, (placed["up"] as Vector3).y)
	# arms up when it's fast or dropping
	var arms_up := _coaster_v > 15.0 or tangent.y < -0.25
	var target := -2.9 if arms_up else -0.5
	_cart_arm_l.rotation.x = lerpf(_cart_arm_l.rotation.x, target, delta * 5.0)
	_cart_arm_r.rotation.x = lerpf(_cart_arm_r.rotation.x, target, delta * 5.0)
	_wind.emitting = _coaster_v > 17.0
	_wind.direction = -tangent
	if _coaster_s >= _track_length - 0.4:
		_finish_coaster()


# ---------------------------------------------------------------- autotest
func _teleport(pos: Vector3) -> void:
	_player.global_position = pos
	_horiz = Vector3.ZERO
	_vy = 0.0
	_knock = Vector3.ZERO
	_cam_snap = true


func _run_autotest() -> void:
	var failures: Array[String] = []
	if _stick_deadzone(Vector2(0.1, 0.05)) != Vector2.ZERO:
		failures.append("stick deadzone failed")
	if _stick_deadzone(Vector2(1, 0)).x < 0.99:
		failures.append("stick full tilt failed")
	_apply_difficulty(true)
	await get_tree().create_timer(0.6).timeout
	if not _player.is_on_floor():
		failures.append("spawn not on floor")
	if not _easy_helpers[0].visible or _easy_helpers[0].collision_layer == 0:
		failures.append("easy helpers not active")
	_jump_buffer = 0.12
	await get_tree().create_timer(0.45).timeout
	_vy = -3.0  # falling, then recover with the second jump
	_jump_buffer = 0.12
	await get_tree().create_timer(0.12).timeout
	if _vy < 5.0:
		failures.append("easy double jump failed vy=%f" % _vy)
	await get_tree().create_timer(1.0).timeout
	_apply_difficulty(false)
	await get_tree().create_timer(0.6).timeout
	if _easy_helpers[0].visible:
		failures.append("easy helpers still visible on normal")
	_jump_buffer = 0.12
	await get_tree().create_timer(0.35).timeout
	if _player.global_position.y < 0.7:
		failures.append("jump too low y=%f" % _player.global_position.y)
	await get_tree().create_timer(0.8).timeout
	# ride the moving platform
	_teleport(_moving_platform.global_position + Vector3(0, 0.6, 0))
	await get_tree().create_timer(1.2).timeout
	if absf(_player.global_position.x - _moving_platform.global_position.x) > 1.6:
		failures.append("moving platform did not carry player")
	# sweeper must knock the player
	_teleport(Vector3(3.2, 2.2, -58))
	var waited := 0.0
	while _knockbacks == 0 and waited < 4.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	if _knockbacks == 0:
		failures.append("sweeper never knocked player")
	# falling tile must drop
	_teleport(Vector3(0, 3.2, -101))
	await get_tree().create_timer(1.3).timeout
	if _tiles_fallen == 0:
		failures.append("falling tile never fell")
	# bounce pad must launch toward the station
	_teleport(Vector3(0, 3.2, -116))
	var peak := 0.0
	for i in 40:
		await get_tree().create_timer(0.05).timeout
		peak = maxf(peak, _player.global_position.y)
	if peak < 9.0:
		failures.append("bounce peak too low %f" % peak)
	# full coaster ride at 4x speed
	_teleport(Vector3(0, 8.2, -127))
	await get_tree().create_timer(0.2).timeout
	var y_button := InputEventJoypadButton.new()
	y_button.button_index = JOY_BUTTON_Y
	y_button.pressed = true
	_input(y_button)
	if _state != "coaster":
		failures.append("joypad Y did not board coaster")
		_start_coaster()
	Engine.time_scale = 4.0
	var frames := 0
	while _state == "coaster" and frames < 60 * 90:
		await get_tree().process_frame
		frames += 1
	Engine.time_scale = 1.0
	if _state == "coaster":
		failures.append("coaster never finished")
	if _coaster_max_v < 24.0:
		failures.append("coaster too slow max_v=%f" % _coaster_max_v)
	if _coaster_min_up > -0.5:
		failures.append("loop never inverted min_up=%f" % _coaster_min_up)
	for star_index in [8, 9, 10]:  # drop / turn / loop stars
		var star_pos: Vector3 = _stars[star_index]["pos"]
		var min_dist := 999.0
		var sample_s := 0.0
		while sample_s < _track_length:
			min_dist = minf(min_dist, _curve.sample_baked(sample_s).distance_to(star_pos))
			sample_s += 0.5
		print("STAR_REACH index=%d min_dist=%.2f" % [star_index, min_dist])
		if min_dist > 1.8:
			failures.append("coaster star %d unreachable min_dist=%.2f" % [star_index, min_dist])
	# amusement rides: board, ride, get off again
	if _stars.size() != 15:
		failures.append("star count %d != 15" % _stars.size())
	_teleport(Vector3(-9, 0.2, -2))
	await get_tree().create_timer(0.2).timeout
	_try_board()
	if _state != "ride" or _ride_kind != "carousel":
		failures.append("carousel did not start")
	_ride_duration = 0.3
	await get_tree().create_timer(0.6).timeout
	if _state != "play":
		failures.append("carousel did not finish")
	_teleport(Vector3(17, 8.2, -132.5))
	await get_tree().create_timer(0.2).timeout
	_try_board()
	if _state != "ride" or _ride_kind != "ferris":
		failures.append("ferris did not start")
	_ride_duration = 0.3
	await get_tree().create_timer(0.6).timeout
	if _state != "play":
		failures.append("ferris did not finish")
	# goal
	_teleport(Vector3(99.5, 8.2, -237))
	await get_tree().create_timer(0.4).timeout
	if _state != "finished":
		failures.append("goal did not finish run")
	if failures.is_empty():
		print("ATHLETIC_AUTOTEST_OK max_v=%.1f km/h=%.0f min_up=%.2f stars=%d falls=%d" % [
			_coaster_max_v, _coaster_max_v * 3.6, _coaster_min_up, _stars_got, _falls])
		get_tree().quit(0)
	else:
		print("ATHLETIC_AUTOTEST_FAIL ", "; ".join(failures))
		get_tree().quit(1)
