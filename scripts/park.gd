extends Node3D
## 「ゆうえんちシミュレーター」
##
## ゲームではなく、遊園地を自由に歩き回って乗り物に乗るための場所。
## 観覧車・メリーゴーラウンド・ブランコ塔・ティーカップ・園内汽車・
## ジェットコースター・ゴーカートに何度でも乗れる。来園者が歩き回り、
## 昼／夕方／夜を切り替えられ、花火も上げられる。勝ち負けも制限時間もない。
##
## 操作: WASD/左スティック 移動、Space/A ジャンプ、Shift/B ダッシュ、
##       ドラッグ/右スティック カメラ、E/Y 乗る・降りる、C/X 視点、V 写真、
##       T 時間帯、F 花火、K こえマイク、P 画面表示オンオフ、M 音、R 入口へ戻る、
##       Esc/Q 閉園して終了。園内時計が22時になっても閉園する

const GRAVITY := 24.0
const RUN_SPEED := 6.4
const DASH_SPEED := 9.5
const JUMP_VELOCITY := 9.6
const SFX_RATE := 22050

var _state := "play"  # play / ride / bumper / coaster
var _elapsed := 0.0
var _autotest := false
var _day_phase := 0  # 0 day / 1 sunset / 2 night
var _park_minutes := 600.0  # park clock, starts at 10:00; 1 game minute / second
var _closing := false
var _closed := false
var _closing_quit := false
var _closing_timer := 0.0
var _closing_announced := {}
var _attraction_power := 1.0
var _park_lights: Array[MeshInstance3D] = []
var _gate_left: Node3D
var _gate_right: Node3D
var _gate_shapes: Array[CollisionShape3D] = []
var _gate_open_amount := 1.0
var _gate_target_open := true
var _closed_sign: Label3D
var _hud_visible := true
var _photo_busy := false
var _photo_flash: ColorRect
var _photo_preview: TextureRect
var _photo_preview_timer := 0.0
var _webcam_layer: CanvasLayer
var _webcam_view: TextureRect
var _webcam_caption: Label
var _webcam_feed: CameraFeed
var _webcam_on := false
var _webcam_waiting := false
var _muted := false
var _mic_on := false
var _mic_player: AudioStreamPlayer
var _mic_spectrum: AudioEffectSpectrumAnalyzerInstance
var _mic_level := 0.0
var _mic_cooldown := 0.0
var _mic_meter_bg: ColorRect
var _mic_meter_fill: ColorRect
var _mic_label: Label

var _player: CharacterBody3D
var _visual: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _horiz := Vector3.ZERO
var _vy := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _walk_phase := 0.0
var _cam_yaw := 0.0
var _cam_pitch := 0.4
var _cam_dist := 8.5
var _cam_snap := true
var _first_person := false

var _ride_kind := ""
var _ride_timer := 0.0
var _ride_duration := 0.0
var _ride_return := Vector3.ZERO
var _ride_rider: Node3D
var _carousel_rotor: Node3D
var _carousel_horses: Array[Node3D] = []
var _ferris_wheel: Node3D
var _ferris_gondolas: Array[Node3D] = []
var _ferris_angle := 0.0
var _ride_gondola := 0
var _swing_rotor: Node3D
var _swing_chairs: Array[Node3D] = []
var _swing_angle := 0.0
var _teacup_rotor: Node3D
var _teacups: Array[Node3D] = []
var _train_angle := 0.0
var _train_cars: Array[Node3D] = []
# railway outside the exit: ゆうえんち駅 (z=80) <-> まち駅 (z=138)
var _rail_cars: Array[Node3D] = []
var _rail_doors: Array[Node3D] = []
var _rail_center_z := 80.0
var _rail_dir := 1.0  # +1 to town, -1 to park
var _rail_state := "dwell"  # dwell / run
var _rail_timer := 6.0
var _rail_speed := 0.0
var _rail_at := "park"  # park / town / ""
var _rail_board_signs: Array[Label3D] = []
# one-man driver operation by the player
var _rail_manual := false
var _rail_doors_open := true
var _rail_door_amount := 1.0
var _rail_test_input := 0.0  # autotest only: +1 accelerate, -1 brake
var _bumper_car: Node3D
var _bumper_npcs: Array[Dictionary] = []
var _bumper_heading := 0.0
var _bumper_speed := 0.0
var _bumper_test_input := Vector2.ZERO
var _walk_test_dir := Vector3.ZERO
var _viking_ship: Node3D
var _viking_angle := 0.0
var _drop_gondola: Node3D
var _drop_height := 1.2
var _plane_rotor: Node3D
var _planes: Array[Node3D] = []
var _slide_curve := Curve3D.new()
var _slide_length := 0.0
var _slide_s := 0.0
var _slide_v := 0.0
var _splash: CPUParticles3D
var _in_haunted := false
var _haunted_room: Node3D
var _ghosts: Array[Node3D] = []
var _flashlight: SpotLight3D
var _frog_gondola: Node3D
var _frog_height := 0.8
var _parabo_tilt: Node3D
var _parabo_disc: Node3D
var _raft: Node3D
var _raft_angle := 0.0
var _river_splash: CPUParticles3D
var _jeep: Node3D
var _jeep_angle := 0.0
var _dino_heads: Array[Node3D] = []
var _maze_orbs: Array[Node3D] = []
var _maze_collected := 0
var _maze_wins := 0
var _escape_keys: Array[Node3D] = []
var _escape_collected := 0
var _escape_active := false
var _escape_time := 0.0
var _escape_best := 0.0
var _escape_wins := 0
var _escape_gate: StaticBody3D
var _board_key_was_down := false
var _toilet_doors: Array[Dictionary] = []
var _toilet_flush_buttons: Array[Dictionary] = []
var _restaurant_order_index := -1
var _restaurant_food: Node3D
var _restaurant_staff_sign: Label3D

var _coasters := {}
var _coaster_kind := "coaster"
var _cart: Node3D
var _coaster_s := 0.0
var _coaster_v := 0.0
var _coaster_max_v := 0.0

var _npcs: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _fireworks: Array[CPUParticles3D] = []
var _night_stars: Node3D
var _fountain: CPUParticles3D

var _mats: Dictionary = {}
var _sfx: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next := 0
var _bgm_player: AudioStreamPlayer
var _normal_bgm: AudioStreamWAV
var _closing_bgm: AudioStreamWAV
var _clock_label: Label

@onready var camera: Camera3D = $Camera3D
@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
var _location_label: Label
var _prompt_label: Label
var _controls_label: Label

const RESTAURANT_MENU := ["オムライス", "カレー", "ハンバーグ", "パフェ"]

const ATTRACTIONS := [
	{"kind": "carousel", "name": "メリーゴーラウンド", "pos": Vector3(-30, 0, 18), "radius": 8.5},
	{"kind": "teacup", "name": "ティーカップ", "pos": Vector3(30, 0, 18), "radius": 8.0},
	{"kind": "swing", "name": "ブランコ塔", "pos": Vector3(34, 0, -14), "radius": 8.5},
	{"kind": "ferris", "name": "かんらんしゃ", "pos": Vector3(34, 0, -34), "radius": 8.0},
	{"kind": "coaster", "name": "ジェットコースター", "pos": Vector3(-18, 0, -31), "radius": 7.0},
	{"kind": "train", "name": "園内汽車", "pos": Vector3(0, 0, 42), "radius": 6.0},
	{"kind": "bumper", "name": "ゴーカート", "pos": Vector3(-32, 0, 43), "radius": 7.5},
	{"kind": "viking", "name": "バイキング", "pos": Vector3(0, 0, -36), "radius": 8.0},
	{"kind": "drop", "name": "フリーフォール", "pos": Vector3(50, 0, -24), "radius": 7.5},
	{"kind": "plane", "name": "スカイプレーン", "pos": Vector3(44, 0, 6), "radius": 7.5},
	{"kind": "slide", "name": "ウォータースライダー", "pos": Vector3(42, 0, 31), "radius": 7.5},
	{"kind": "haunted", "name": "お化け屋敷", "pos": Vector3(34, 0, 40), "radius": 7.0},
	{"kind": "frog", "name": "フロッグホッパー", "pos": Vector3(-50, 0, 34), "radius": 7.0},
	{"kind": "parabo", "name": "パラボ！", "pos": Vector3(17, 0, -36), "radius": 7.5},
	{"kind": "river", "name": "リバーアドベンチャー", "pos": Vector3(-44, 0, -8), "radius": 7.5},
	{"kind": "dino", "name": "ディノワールド", "pos": Vector3(2, 0, -15), "radius": 7.5},
	{"kind": "maze", "name": "ぐるり森めいろ", "pos": Vector3(-16, 0, 47), "radius": 8.0},
	{"kind": "escape", "name": "脱出迷路", "pos": Vector3(-43, 0, 56), "radius": 6.0},
	{"kind": "big", "name": "ビッグコースター", "pos": Vector3(13, 0, 52), "radius": 6.5},
	{"kind": "long", "name": "ロングコースター", "pos": Vector3(-38, 0, 58), "radius": 6.0},
]


func _ready() -> void:
	_rng.seed = 20261214
	_autotest = "autotest" in OS.get_cmdline_user_args()
	# quitting runs the closing sequence first (Esc/Q or the window button)
	get_tree().auto_accept_quit = false
	_build_sfx()
	_build_park()
	_build_player()
	_build_coasters()
	_build_coaster_map_board()
	_build_npcs()
	_build_hud()
	_set_day_phase(0)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	CameraServer.camera_feed_added.connect(_on_camera_feed_added)
	CameraServer.camera_feeds_updated.connect(_on_camera_feeds_updated)
	if _autotest:
		_run_autotest()


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	_show_prompt("コントローラー接続: " + Input.get_joy_name(device) if connected
		else "コントローラーが切れました", 2.5)


# ---------------------------------------------------------------- helpers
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
		m.emission_energy_multiplier = 0.8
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
		color: Color, top_radius := -1.0, emissive := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = _mat(color, emissive)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _solid_box(pos: Vector3, size: Vector3, color: Color, parent: Node = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	(parent if parent else self).add_child(body)
	_box(body, size, Vector3.ZERO, color)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _sign(text: String, pos: Vector3, color := Color(0.12, 0.2, 0.45), parent: Node = null,
		scale := 1.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 110
	label.pixel_size = 0.009 * scale
	label.modulate = color
	label.outline_size = 18
	label.outline_modulate = Color(1, 1, 1, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = pos
	(parent if parent else self).add_child(label)
	return label


func _balloons(pos: Vector3) -> void:
	_cylinder(self, 0.05, 2.6, pos + Vector3(0, 1.3, 0), Color(0.5, 0.5, 0.55))
	var colors := [Color(0.95, 0.35, 0.4), Color(0.35, 0.65, 0.95),
		Color(0.98, 0.8, 0.25), Color(0.55, 0.85, 0.45), Color(0.85, 0.5, 0.9)]
	for i in colors.size():
		var offset := Vector3(sin(i * 2.4) * 0.45, 2.9 + (i % 3) * 0.42, cos(i * 2.4) * 0.45)
		_sphere(self, 0.42, pos + offset, colors[i], Vector3(0.9, 1.1, 0.9))


func _booth(pos: Vector3, label: String, roof_color: Color) -> void:
	_solid_box(pos + Vector3(0, 1.1, 0), Vector3(3.6, 2.2, 2.6), Color(0.98, 0.94, 0.86))
	_box(self, Vector3(3.8, 0.25, 0.7), pos + Vector3(0, 1.35, 1.5), Color(0.75, 0.5, 0.3))
	for i in 6:
		_box(self, Vector3(0.66, 0.16, 3.2), pos + Vector3(-1.65 + i * 0.66, 2.55, 0),
			roof_color if i % 2 == 0 else Color(1, 1, 1))
	_sign(label, pos + Vector3(0, 3.7, 0.6), Color(0.8, 0.35, 0.2))


func _bunting(a: Vector3, b: Vector3) -> void:
	var colors := [Color(0.95, 0.4, 0.4), Color(0.98, 0.8, 0.25),
		Color(0.4, 0.75, 0.95), Color(0.55, 0.85, 0.5), Color(0.9, 0.55, 0.85)]
	for i in 13:
		var t := float(i) / 12.0
		var pos := a.lerp(b, t)
		pos.y -= sin(t * PI) * 0.9
		var flag := _box(self, Vector3(0.45, 0.58, 0.05), pos, colors[i % colors.size()])
		flag.rotation.y = atan2(b.x - a.x, b.z - a.z)


func _lamp(pos: Vector3) -> void:
	_cylinder(self, 0.07, 3.2, pos + Vector3(0, 1.6, 0), Color(0.35, 0.38, 0.45))
	var globe := _sphere(self, 0.32, pos + Vector3(0, 3.35, 0),
		Color(1.0, 0.92, 0.65), Vector3.ONE, true)
	globe.set_meta("light_color", Color(1.0, 0.92, 0.65))
	_park_lights.append(globe)


func _build_entrance_gate() -> void:
	# two barred gates under the entrance arch; they slide in from the
	# sides when the park closes
	for side in [-1.0, 1.0]:
		var gate := Node3D.new()
		gate.position = Vector3(side * 6.9, 0, 52)
		add_child(gate)
		var frame := Color(0.35, 0.5, 0.72)
		for i in 9:
			_cylinder(gate, 0.055, 3.1, Vector3(-2.0 + i * 0.5, 1.65, 0), frame)
		for y in [0.35, 1.65, 3.05]:
			_box(gate, Vector3(4.4, 0.16, 0.14), Vector3(0, y, 0), frame)
		_sphere(gate, 0.2, Vector3(-side * 2.05, 3.35, 0),
			Color(1.0, 0.82, 0.3), Vector3.ONE, true)
		var body := StaticBody3D.new()
		gate.add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.4, 3.2, 0.25)
		shape.shape = box
		shape.position = Vector3(0, 1.65, 0)
		shape.disabled = true
		body.add_child(shape)
		_gate_shapes.append(shape)
		if side < 0:
			_gate_left = gate
		else:
			_gate_right = gate
	_closed_sign = _sign("閉園中", Vector3(0, 3.9, 51.3), Color(0.85, 0.25, 0.25))
	_closed_sign.visible = false


func _tree(pos: Vector3, scale := 1.0) -> void:
	_cylinder(self, 0.22 * scale, 1.6 * scale, pos + Vector3(0, 0.8 * scale, 0),
		Color(0.45, 0.3, 0.18))
	_sphere(self, 1.5 * scale, pos + Vector3(0, 2.7 * scale, 0), Color(0.28, 0.62, 0.32))
	_sphere(self, 1.0 * scale, pos + Vector3(0.8 * scale, 2.1 * scale, 0.3),
		Color(0.35, 0.7, 0.36))


func _bench(pos: Vector3, yaw: float) -> void:
	var bench := Node3D.new()
	bench.position = pos
	bench.rotation.y = yaw
	add_child(bench)
	_box(bench, Vector3(2.2, 0.14, 0.6), Vector3(0, 0.55, 0), Color(0.65, 0.45, 0.28))
	_box(bench, Vector3(2.2, 0.55, 0.12), Vector3(0, 0.95, -0.3), Color(0.65, 0.45, 0.28))
	for lx in [-0.9, 0.9]:
		_box(bench, Vector3(0.14, 0.55, 0.55), Vector3(lx, 0.27, 0), Color(0.4, 0.4, 0.45))


func _build_character(parent: Node, shirt: Color, pants := Color(0.25, 0.3, 0.55),
		cap := true) -> Dictionary:
	var root := Node3D.new()
	parent.add_child(root)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.34
	capsule.height = 0.95
	capsule.material = _mat(shirt)
	body.mesh = capsule
	body.position = Vector3(0, 0.95, 0)
	root.add_child(body)
	_sphere(root, 0.32, Vector3(0, 1.68, 0), Color(0.98, 0.82, 0.66))
	if cap:
		_sphere(root, 0.35, Vector3(0, 1.8, -0.03), Color(0.9, 0.25, 0.25), Vector3(1, 0.62, 1))
		_box(root, Vector3(0.5, 0.07, 0.34), Vector3(0, 1.76, 0.36), Color(0.9, 0.25, 0.25))
	else:
		_sphere(root, 0.34, Vector3(0, 1.78, -0.04), Color(0.3, 0.2, 0.14), Vector3(1, 0.7, 1))
	_sphere(root, 0.045, Vector3(-0.11, 1.7, 0.29), Color(0.1, 0.1, 0.12))
	_sphere(root, 0.045, Vector3(0.11, 1.7, 0.29), Color(0.1, 0.1, 0.12))
	var limbs := {"root": root}
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.42 * side, 1.28, 0)
		root.add_child(arm)
		_box(arm, Vector3(0.17, 0.62, 0.17), Vector3(0, -0.28, 0), shirt.darkened(0.1))
		_sphere(arm, 0.11, Vector3(0, -0.62, 0), Color(0.98, 0.82, 0.66))
		var leg := Node3D.new()
		leg.position = Vector3(0.17 * side, 0.58, 0)
		root.add_child(leg)
		_box(leg, Vector3(0.2, 0.55, 0.2), Vector3(0, -0.26, 0), pants)
		_box(leg, Vector3(0.22, 0.12, 0.34), Vector3(0, -0.53, 0.06), Color(0.95, 0.95, 0.95))
		limbs["arm_l" if side < 0 else "arm_r"] = arm
		limbs["leg_l" if side < 0 else "leg_r"] = leg
	return limbs


# ---------------------------------------------------------------- park layout
func _build_park() -> void:
	# ground + paths + plaza
	var ground := StaticBody3D.new()
	ground.position = Vector3(0, -0.5, 0)
	add_child(ground)
	_box(ground, Vector3(132, 1, 132), Vector3.ZERO, Color(0.36, 0.68, 0.38))
	var gshape := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(132, 1, 132)
	gshape.shape = gbox
	ground.add_child(gshape)
	# outside the exit: station, railway and town to the south
	var south_ground := StaticBody3D.new()
	south_ground.position = Vector3(0, -0.5, 116)
	add_child(south_ground)
	_box(south_ground, Vector3(132, 1, 104), Vector3.ZERO, Color(0.4, 0.7, 0.42))
	var sgshape := CollisionShape3D.new()
	var sgbox := BoxShape3D.new()
	sgbox.size = Vector3(132, 1, 104)
	sgshape.shape = sgbox
	south_ground.add_child(sgshape)
	var path_color := Color(0.92, 0.82, 0.62)
	_box(self, Vector3(7, 0.08, 112), Vector3(0, 0.04, 0), path_color)
	_box(self, Vector3(7, 0.08, 30), Vector3(0, 0.04, 67), path_color)  # exit to station
	_box(self, Vector3(96, 0.08, 7), Vector3(0, 0.04, 18), path_color)
	_box(self, Vector3(112, 0.08, 6), Vector3(4, 0.04, -24), path_color)
	# branch paths so every attraction is reachable by a path
	_box(self, Vector3(34, 0.08, 5), Vector3(17, 0.04, 43), path_color)     # south-east: haunted / slide
	# the maze hedge (x -24..-8, z 41..54) blocks a straight south path, so
	# the kart and the maze entrance are reached around its south side
	_box(self, Vector3(45, 0.08, 5), Vector3(-20.5, 0.04, 56), path_color)  # south: mazes
	_box(self, Vector3(5, 0.08, 13), Vector3(-43, 0.04, 52), path_color)    # escape maze entrance / exit
	_box(self, Vector3(5, 0.08, 12), Vector3(-32, 0.04, 51), path_color)    # kart boarding
	_box(self, Vector3(5, 0.08, 67), Vector3(34, 0.04, 9.5), path_color)    # east: swing / teacup / haunted
	_box(self, Vector3(9, 0.08, 5), Vector3(38.5, 0.04, 28), path_color)    # slide tower
	_box(self, Vector3(50, 0.08, 5), Vector3(25, 0.04, 6), path_color)      # sky plane
	_box(self, Vector3(50, 0.08, 5), Vector3(-25, 0.04, 25), path_color)    # frog hopper
	_box(self, Vector3(50, 0.08, 5), Vector3(-25, 0.04, -8), path_color)    # river
	_box(self, Vector3(34, 0.08, 5), Vector3(17, 0.04, -41), path_color)    # parabo / ferris
	_box(self, Vector3(5, 0.08, 8), Vector3(-18, 0.04, -28), path_color)    # coaster station
	_box(self, Vector3(5, 0.08, 13), Vector3(16, 0.04, 49), path_color)     # big coaster station
	_box(self, Vector3(5, 0.08, 6), Vector3(-38, 0.04, 58), path_color)     # long coaster station
	_box(self, Vector3(15, 0.08, 4), Vector3(25, 0.04, 41.5), path_color)   # toilets
	_box(self, Vector3(18, 0.08, 7), Vector3(-47, 0.04, 18), path_color)   # restaurant front
	_box(self, Vector3(5, 0.08, 10), Vector3(-57, 0.04, 14), path_color)   # restaurant west exit
	_cylinder(self, 13, 0.1, Vector3(0, 0.05, 18), Color(0.98, 0.9, 0.76))
	# flower beds along the main path
	var flower_colors := [Color(0.95, 0.45, 0.55), Color(0.98, 0.85, 0.35),
		Color(0.9, 0.6, 0.9), Color(0.98, 0.6, 0.35)]
	for i in 28:
		var side := -1.0 if i % 2 == 0 else 1.0
		var fz := 48.0 - float(i / 2) * 6.5
		_sphere(self, 0.32, Vector3(side * 4.6, 0.28, fz), flower_colors[i % 4],
			Vector3(1.3, 0.7, 1.3))
		_sphere(self, 0.5, Vector3(side * 4.6, 0.16, fz), Color(0.3, 0.62, 0.34),
			Vector3(1.4, 0.5, 1.4))
	# perimeter fence + hedge
	for i in 33:
		var t := -64.0 + i * 4.0
		for pos in [Vector3(t, 0, -64), Vector3(t, 0, 64), Vector3(-64, 0, t), Vector3(64, 0, t)]:
			# opening in the south hedge for the exit path and the railway
			if pos.z == 64.0 and pos.x >= -4.0 and pos.x <= 12.0:
				continue
			_box(self, Vector3(3.9, 1.1, 0.5) if absf(pos.z) > 60 else Vector3(0.5, 1.1, 3.9),
				pos + Vector3(0, 0.55, 0), Color(0.3, 0.58, 0.34))
	# entrance arch
	for px in [-4.6, 4.6]:
		_cylinder(self, 0.32, 6.4, Vector3(px, 3.2, 52), Color(0.9, 0.35, 0.4))
	_box(self, Vector3(10.6, 1.3, 0.6), Vector3(0, 6.5, 52), Color(0.98, 0.8, 0.3))
	_sign("ゆうえんち", Vector3(0, 6.55, 51.2), Color(0.8, 0.25, 0.3))
	_bunting(Vector3(-4.6, 6.0, 52), Vector3(-14, 5.2, 40))
	_bunting(Vector3(4.6, 6.0, 52), Vector3(14, 5.2, 40))
	_balloons(Vector3(-5.6, 0, 50))
	_balloons(Vector3(5.6, 0, 50))
	_booth(Vector3(9, 0, 46), "チケット", Color(0.4, 0.65, 0.95))
	_build_entrance_gate()
	# central fountain
	_cylinder(self, 4.6, 0.8, Vector3(0, 0.4, 18), Color(0.85, 0.88, 0.92))
	_cylinder(self, 4.1, 0.85, Vector3(0, 0.45, 18), Color(0.45, 0.75, 0.95))
	_cylinder(self, 0.35, 2.2, Vector3(0, 1.4, 18), Color(0.85, 0.88, 0.92))
	_sphere(self, 0.55, Vector3(0, 2.7, 18), Color(0.98, 0.82, 0.35), Vector3.ONE, true)
	var fountain_body := StaticBody3D.new()
	fountain_body.position = Vector3(0, 0.5, 18)
	add_child(fountain_body)
	var fshape := CollisionShape3D.new()
	var fcyl := CylinderShape3D.new()
	fcyl.radius = 4.6
	fcyl.height = 1.0
	fshape.shape = fcyl
	fountain_body.add_child(fshape)
	_fountain = CPUParticles3D.new()
	_fountain.amount = 140
	_fountain.lifetime = 1.15
	_fountain.direction = Vector3(0, 1, 0)
	_fountain.spread = 26.0
	_fountain.initial_velocity_min = 4.5
	_fountain.initial_velocity_max = 6.0
	_fountain.gravity = Vector3(0, -9.5, 0)
	_fountain.scale_amount_min = 0.04
	_fountain.scale_amount_max = 0.08
	_fountain.color = Color(0.75, 0.9, 1.0, 0.85)
	_fountain.position = Vector3(0, 2.6, 18)
	add_child(_fountain)
	for i in 6:
		var a := TAU * float(i) / 6.0
		_bench(Vector3(cos(a) * 8.5, 0, 18 + sin(a) * 8.5), -a + PI / 2.0)
		_lamp(Vector3(cos(a + 0.5) * 11.5, 0, 18 + sin(a + 0.5) * 11.5))
	# food booths + balloons + lamps around the plaza
	_booth(Vector3(-13, 0, 30), "ポップコーン", Color(0.92, 0.35, 0.35))
	_booth(Vector3(13, 0, 30), "わたあめ", Color(0.95, 0.6, 0.8))
	_booth(Vector3(-13, 0, 4), "アイス", Color(0.5, 0.8, 0.9))
	_booth(Vector3(13, 0, 4), "チュロス", Color(0.98, 0.65, 0.3))
	_balloons(Vector3(-9, 0, 26))
	_balloons(Vector3(9, 0, 10))
	_balloons(Vector3(-20, 0, -24))
	_balloons(Vector3(22, 0, -24))
	for pos in [Vector3(-6, 0, 38), Vector3(6, 0, 38), Vector3(-6, 0, -8),
			Vector3(6, 0, -8), Vector3(-24, 0, 18), Vector3(24, 0, 18),
			Vector3(-6, 0, -30), Vector3(20, 0, -30)]:
		_lamp(pos)
	# trees and a pond
	for pos in [Vector3(-60, 0, 40), Vector3(52, 0, 52), Vector3(-59, 0, 2),
			Vector3(56, 0, 34), Vector3(-56, 0, -34), Vector3(56, 0, -56),
			Vector3(-10, 0, 56), Vector3(8, 0, 59), Vector3(-46, 0, -52),
			Vector3(8, 0, -52), Vector3(-52, 0, -8), Vector3(52, 0, -2)]:
		_tree(pos, _rng.randf_range(1.0, 1.5))
	_cylinder(self, 7.5, 0.12, Vector3(48, 0.06, 46), Color(0.45, 0.75, 0.95))
	for i in 3:
		var duck := Node3D.new()
		duck.position = Vector3(46 + i * 2.2, 0.22, 44 + (i % 2) * 2.5)
		add_child(duck)
		_sphere(duck, 0.42, Vector3.ZERO, Color(1, 1, 1), Vector3(1.25, 0.8, 0.9))
		_sphere(duck, 0.26, Vector3(0.45, 0.32, 0), Color(1, 1, 1))
		_box(duck, Vector3(0.3, 0.1, 0.24), Vector3(0.75, 0.28, 0), Color(0.98, 0.65, 0.25))
	# night stars (shown after dark)
	_night_stars = Node3D.new()
	add_child(_night_stars)
	for i in 90:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(60.0, 110.0)
		_sphere(_night_stars, 0.35, Vector3(cos(a) * r, _rng.randf_range(45.0, 85.0), sin(a) * r),
			Color(1, 1, 0.92), Vector3.ONE, true)
	_night_stars.visible = false
	# fireworks emitters over the plaza
	var fw_colors := [Color(1.0, 0.55, 0.45), Color(0.55, 0.8, 1.0), Color(1.0, 0.85, 0.4)]
	for i in 3:
		var fw := CPUParticles3D.new()
		fw.amount = 180
		fw.lifetime = 2.0
		fw.one_shot = true
		fw.explosiveness = 1.0
		fw.emitting = false
		fw.direction = Vector3(0, 1, 0)
		fw.spread = 180.0
		fw.initial_velocity_min = 7.0
		fw.initial_velocity_max = 13.0
		fw.gravity = Vector3(0, -4.5, 0)
		fw.scale_amount_min = 0.07
		fw.scale_amount_max = 0.13
		fw.color = fw_colors[i]
		fw.position = Vector3((i - 1) * 16.0, 38.0 + (i % 2) * 5.0, -6)
		add_child(fw)
		_fireworks.append(fw)
	_build_carousel()
	_build_teacups()
	_build_swing()
	_build_ferris()
	_build_train()
	_build_bumper()
	_build_viking()
	_build_drop_tower()
	_build_planes()
	_build_slide()
	_build_haunted()
	_build_frog()
	_build_parabo()
	_build_river()
	_build_dino()
	_build_maze()
	_build_escape_maze()
	_build_restaurant()
	_build_toilets()
	_build_map_board()
	_build_christmas_tree()
	_build_railway()
	var rider_parts := _build_character(self, Color(0.2, 0.55, 0.95))
	_ride_rider = rider_parts["root"]
	_ride_rider.visible = false



func _build_christmas_tree() -> void:
	# Big Christmas tree on the open grass north-west of the entrance,
	# clear of the maze hedge (z>=41) and every path, so visitors can walk
	# right up to it for a photo (V) without it blocking any route.
	var base := Vector3(-19, 0, 34)
	# trunk + collision (radius 1.5: close enough for photos, no clipping)
	_cylinder(self, 0.45, 1.6, base + Vector3(0, 0.8, 0), Color(0.45, 0.3, 0.18))
	var body := StaticBody3D.new()
	body.position = base + Vector3(0, 1.0, 0)
	add_child(body)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.5
	cyl.height = 2.0
	shape.shape = cyl
	body.add_child(shape)
	# three green tiers (cones via tapered cylinders)
	var tiers := [[3.4, 3.6, 3.1], [2.6, 3.2, 5.6], [1.7, 3.0, 8.0]]
	for i in tiers.size():
		var t: Array = tiers[i]
		_cylinder(self, float(t[0]), float(t[1]), base + Vector3(0, float(t[2]), 0),
			Color(0.16, 0.48, 0.26).lightened(0.06 * i), 0.25)
	# spiral of glowing ornaments + gold garland dots up the tree
	var orn := [Color(0.95, 0.25, 0.3), Color(1.0, 0.8, 0.25), Color(0.35, 0.65, 1.0),
		Color(0.95, 0.55, 0.85), Color(0.6, 0.95, 0.7)]
	for i in 90:
		var f := float(i) / 89.0
		var y := 1.9 + f * 7.2
		var r := lerpf(3.15, 0.55, f)
		var a := f * TAU * 5.0
		var ornament := _sphere(self, 0.17, base + Vector3(cos(a) * r, y, sin(a) * r),
			orn[i % orn.size()], Vector3.ONE, true)
		ornament.set_meta("light_color", orn[i % orn.size()])
		_park_lights.append(ornament)
	for i in 60:
		var f := float(i) / 59.0
		var y := 2.3 + f * 6.8
		var r := lerpf(3.0, 0.5, f)
		var a := f * TAU * 5.0 + 0.55
		var garland := _sphere(self, 0.09, base + Vector3(cos(a) * r, y, sin(a) * r),
			Color(1.0, 0.88, 0.45), Vector3.ONE, true)
		garland.set_meta("light_color", Color(1.0, 0.88, 0.45))
		_park_lights.append(garland)
	# star on top: glowing core with crossed bars
	var star := base + Vector3(0, 10.1, 0)
	var star_core := _sphere(self, 0.42, star, Color(1.0, 0.85, 0.3), Vector3.ONE, true)
	star_core.set_meta("light_color", Color(1.0, 0.85, 0.3))
	_park_lights.append(star_core)
	_box(self, Vector3(1.7, 0.28, 0.28), star, Color(1.0, 0.85, 0.3), true)
	_box(self, Vector3(0.28, 1.7, 0.28), star, Color(1.0, 0.85, 0.3), true)
	_box(self, Vector3(0.28, 0.28, 1.7), star, Color(1.0, 0.85, 0.3), true)
	# presents around the base
	var gifts := [[2.6, 1.4, Color(0.9, 0.3, 0.35)], [-2.4, 1.8, Color(0.35, 0.6, 0.95)],
		[1.2, 2.9, Color(0.55, 0.8, 0.45)], [-1.6, -2.6, Color(0.9, 0.6, 0.85)],
		[2.9, -1.2, Color(0.98, 0.75, 0.3)]]
	for g in gifts:
		var gp := base + Vector3(float(g[0]), 0.4, float(g[1]))
		_box(self, Vector3(0.85, 0.8, 0.85), gp, g[2])
		_box(self, Vector3(0.9, 0.84, 0.22), gp, Color(1, 1, 1))
		_box(self, Vector3(0.22, 0.84, 0.9), gp, Color(1, 1, 1))
	_sign("メリークリスマス！", base + Vector3(4.4, 1.5, 0), Color(0.85, 0.2, 0.25))
	# illumination along the entrance arch top
	for i in 15:
		var x := -4.9 + float(i) * 0.7
		var arch_light := _sphere(self, 0.16, Vector3(x, 7.35, 52),
			orn[i % orn.size()], Vector3.ONE, true)
		arch_light.set_meta("light_color", orn[i % orn.size()])
		_park_lights.append(arch_light)
	for px in [-4.6, 4.6]:
		for i in 6:
			var post_light := _sphere(self, 0.14,
				Vector3(px, 0.8 + float(i) * 1.0, 52.35),
				orn[(i + (0 if px < 0 else 2)) % orn.size()], Vector3.ONE, true)
			post_light.set_meta("light_color",
				orn[(i + (0 if px < 0 else 2)) % orn.size()])
			_park_lights.append(post_light)


func _build_restaurant_table(pos: Vector3, umbrella := false,
		side_chairs_only := false) -> void:
	var wood := Color(0.62, 0.42, 0.26)
	_solid_box(pos + Vector3(0, 0.38, 0), Vector3(1.5, 0.76, 1.5), wood)
	_cylinder(self, 1.05, 0.14, pos + Vector3(0, 0.82, 0), Color(0.98, 0.94, 0.86))
	_cylinder(self, 0.34, 0.05, pos + Vector3(0, 0.92, 0), Color(1, 1, 1))
	_sphere(self, 0.23, pos + Vector3(0, 0.99, 0), Color(0.95, 0.62, 0.3),
		Vector3(1, 0.45, 1))
	var chair_offsets := [Vector3(1.45, 0, 0), Vector3(-1.45, 0, 0)]
	if not side_chairs_only:
		chair_offsets.append(Vector3(0, 0, 1.45))
		chair_offsets.append(Vector3(0, 0, -1.45))
	for offset in chair_offsets:
		_box(self, Vector3(0.62, 0.12, 0.62), pos + offset + Vector3(0, 0.48, 0),
			Color(0.88, 0.45, 0.35))
		var back_size := Vector3(0.12, 0.75, 0.62) if absf(offset.x) > 0.1 \
			else Vector3(0.62, 0.75, 0.12)
		_box(self, back_size, pos + offset * 1.18 + Vector3(0, 0.82, 0),
			Color(0.78, 0.38, 0.3))
		_cylinder(self, 0.07, 0.48, pos + offset + Vector3(0, 0.24, 0),
			Color(0.45, 0.32, 0.22))
	if umbrella:
		_cylinder(self, 0.06, 2.5, pos + Vector3(0, 1.25, 0), Color(0.55, 0.42, 0.3))
		_cylinder(self, 1.65, 0.55, pos + Vector3(0, 2.65, 0),
			Color(0.92, 0.42, 0.35), 0.12)


func _build_restaurant_food(index: int) -> void:
	if _restaurant_food == null:
		return
	for child in _restaurant_food.get_children():
		child.queue_free()
	_box(_restaurant_food, Vector3(1.5, 0.08, 1.0), Vector3(0, 0.04, 0),
		Color(0.62, 0.42, 0.26))
	if index < 0:
		_sign("注文してね", Vector3(0, 0.62, 0), Color(0.88, 0.38, 0.28),
			_restaurant_food, 0.42)
		return
	_cylinder(_restaurant_food, 0.48, 0.07, Vector3(0, 0.12, 0), Color(1, 1, 1))
	match index:
		0:  # omurice
			_sphere(_restaurant_food, 0.36, Vector3(0, 0.24, 0),
				Color(0.98, 0.78, 0.28), Vector3(1.15, 0.55, 0.8))
			_box(_restaurant_food, Vector3(0.55, 0.05, 0.12), Vector3(0, 0.42, 0),
				Color(0.9, 0.25, 0.22))
		1:  # curry rice
			_sphere(_restaurant_food, 0.3, Vector3(-0.18, 0.22, 0),
				Color(1, 1, 0.96), Vector3(1, 0.5, 1))
			_sphere(_restaurant_food, 0.32, Vector3(0.2, 0.22, 0),
				Color(0.62, 0.36, 0.18), Vector3(1, 0.45, 1))
		2:  # hamburger steak
			_sphere(_restaurant_food, 0.34, Vector3(0, 0.24, 0),
				Color(0.48, 0.28, 0.18), Vector3(1.15, 0.55, 0.85))
			_sphere(_restaurant_food, 0.11, Vector3(-0.34, 0.24, 0.24),
				Color(0.45, 0.78, 0.4))
			_sphere(_restaurant_food, 0.1, Vector3(0.36, 0.24, -0.22),
				Color(0.92, 0.35, 0.3))
		3:  # parfait
			_cylinder(_restaurant_food, 0.28, 0.55, Vector3(0, 0.38, 0),
				Color(0.75, 0.9, 0.98, 0.55), 0.36)
			_sphere(_restaurant_food, 0.3, Vector3(0, 0.72, 0),
				Color(0.98, 0.72, 0.82), Vector3(1, 0.75, 1))
			_sphere(_restaurant_food, 0.24, Vector3(0, 0.94, 0),
				Color(1, 1, 1), Vector3(1, 0.75, 1))
			_sphere(_restaurant_food, 0.11, Vector3(0, 1.16, 0),
				Color(0.9, 0.2, 0.28))


func _build_restaurant() -> void:
	# west-side restaurant facing the main east-west path: south entrance,
	# counter and tables inside, terrace in front and a west exit back to
	# the path, so the player can walk through instead of hitting a dead end
	var center := Vector3(-47, 0, 10)
	var wall := Color(0.98, 0.9, 0.76)
	var trim := Color(0.88, 0.38, 0.28)
	var wood := Color(0.62, 0.42, 0.26)
	# floor, checker tiles and terrace deck
	_box(self, Vector3(16.4, 0.08, 10.4), center + Vector3(0, 0.04, 0),
		Color(0.96, 0.9, 0.8))
	for i in 8:
		for j in 5:
			if (i + j) % 2 == 0:
				_box(self, Vector3(1.9, 0.03, 1.9),
					center + Vector3(-7 + i * 2, 0.095, -4 + j * 2),
					Color(0.95, 0.78, 0.62))
	_box(self, Vector3(17, 0.1, 3.6), center + Vector3(0, 0.05, 6.8),
		Color(0.78, 0.58, 0.4))
	# back and east walls; west wall has an exit opening
	_solid_box(center + Vector3(0, 2.1, -5), Vector3(16, 4.2, 0.4), wall)
	_solid_box(center + Vector3(8, 2.1, 0), Vector3(0.4, 4.2, 10), wall)
	_solid_box(center + Vector3(-8, 2.1, -2), Vector3(0.4, 4.2, 6), wall)
	_solid_box(center + Vector3(-8, 2.1, 4.2), Vector3(0.4, 4.2, 1.6), wall)
	_solid_box(center + Vector3(-8, 3.7, 2.2), Vector3(0.4, 1.0, 2.4), wall)
	var exit_door := _box(self, Vector3(0.12, 2.9, 1.15),
		center + Vector3(-8.45, 1.45, 0.65), Color(0.45, 0.72, 0.5))
	exit_door.rotation.y = -0.65
	_sign("出口", center + Vector3(-8.55, 3.55, 2.2), Color(0.25, 0.65, 0.35),
		null, 0.55)
	# front wall: solid ends, glass windows and a wide central entrance
	for side in [-1.0, 1.0]:
		_solid_box(center + Vector3(side * 6, 2.1, 5), Vector3(4, 4.2, 0.4), wall)
		_solid_box(center + Vector3(side * 2.8, 0.5, 5), Vector3(2.4, 1.0, 0.4), wall)
		_solid_box(center + Vector3(side * 2.8, 2.1, 5), Vector3(2.4, 2.2, 0.12),
			Color(0.65, 0.85, 0.95, 0.45))
		_box(self, Vector3(0.18, 3.2, 0.5), center + Vector3(side * 1.65, 1.6, 5), trim)
		_box(self, Vector3(0.18, 3.2, 0.5), center + Vector3(side * 4.05, 1.6, 5), trim)
	_solid_box(center + Vector3(0, 3.7, 5), Vector3(8, 1.0, 0.4), wall)
	# decorative side windows
	for window_pos in [Vector3(-8.25, 2.2, -2), Vector3(8.25, 2.2, -2),
			Vector3(8.25, 2.2, 2)]:
		_box(self, Vector3(0.1, 1.7, 2.3), center + window_pos, trim)
		_box(self, Vector3(0.12, 1.45, 2.05), center + window_pos,
			Color(0.65, 0.85, 0.95, 0.7))
	# roof, sign and striped awning
	_box(self, Vector3(17, 0.35, 11), center + Vector3(0, 4.4, 0), trim)
	_box(self, Vector3(7.5, 1.2, 0.25), center + Vector3(0, 5.25, 4.6),
		Color(1, 0.97, 0.9))
	_sign("レストラン", center + Vector3(0, 5.3, 4.95), trim)
	for i in 10:
		var stripe := _box(self, Vector3(1.55, 0.12, 2.2),
			center + Vector3(-7.2 + i * 1.6, 3.55, 6.0),
			trim if i % 2 == 0 else Color(1, 1, 1))
		stripe.rotation.x = 0.28
	# counter, kitchen shelves, stove, fridge and cake case
	_solid_box(center + Vector3(0, 0.55, -3), Vector3(10, 1.1, 1.2), wood)
	_box(self, Vector3(10.4, 0.16, 1.5), center + Vector3(0, 1.18, -3),
		Color(1, 0.96, 0.88))
	_box(self, Vector3(10.1, 0.28, 0.08), center + Vector3(0, 0.82, -2.36), trim)
	for shelf_y in [2.25, 2.85]:
		_box(self, Vector3(3.0, 0.1, 0.45), center + Vector3(-6.3, shelf_y, -4.55), wood)
		for i in 3:
			_cylinder(self, 0.16, 0.34,
				center + Vector3(-7.2 + i * 0.9, shelf_y + 0.22, -4.55),
				[Color(0.92, 0.45, 0.4), Color(0.45, 0.7, 0.95),
					Color(0.98, 0.8, 0.35), Color(0.55, 0.85, 0.55),
					Color(0.9, 0.6, 0.85)][i])
	_solid_box(center + Vector3(-6.2, 0.5, -4.25), Vector3(1.8, 1.0, 1.0),
		Color(0.72, 0.75, 0.8))
	_cylinder(self, 0.42, 0.35, center + Vector3(-6.2, 1.18, -4.25),
		Color(0.45, 0.48, 0.55))
	_solid_box(center + Vector3(6.4, 1.15, -4.2), Vector3(1.5, 2.3, 1.0),
		Color(0.88, 0.92, 0.95))
	_box(self, Vector3(0.08, 0.8, 0.08), center + Vector3(5.85, 1.35, -3.68),
		Color(0.55, 0.6, 0.65))
	_box(self, Vector3(2.2, 0.75, 0.9), center + Vector3(3.6, 1.62, -3),
		Color(0.75, 0.9, 0.98, 0.45))
	for i in 3:
		_sphere(self, 0.28, center + Vector3(2.95 + i * 0.65, 1.45, -3),
			[Color(0.98, 0.72, 0.82), Color(0.98, 0.85, 0.45),
				Color(0.65, 0.45, 0.3)][i], Vector3(1, 0.65, 1))
	_box(self, Vector3(0.85, 0.55, 0.65), center + Vector3(-3.8, 1.53, -3),
		Color(0.35, 0.38, 0.45))
	_box(self, Vector3(0.7, 0.45, 0.08), center + Vector3(-3.8, 1.95, -3.25),
		Color(0.65, 0.9, 0.95), true)
	# menu board on the back wall
	_box(self, Vector3(8.6, 1.3, 0.14), center + Vector3(0, 3.35, -4.72),
		Color(0.2, 0.42, 0.34))
	for i in RESTAURANT_MENU.size():
		_sign(RESTAURANT_MENU[i], center + Vector3(-3.3 + i * 2.2, 3.35, -4.5),
			Color(1, 0.94, 0.72), null, 0.42)
	_restaurant_staff_sign = _sign("いらっしゃいませ",
		center + Vector3(0, 2.35, -3.7), trim, null, 0.55)
	_restaurant_food = Node3D.new()
	_restaurant_food.position = center + Vector3(0, 1.26, -3)
	add_child(_restaurant_food)
	_build_restaurant_food(-1)
	# staff behind the counter
	var staff := _build_character(self, Color(0.95, 0.45, 0.35),
		Color(0.35, 0.3, 0.45), false)
	var staff_root: Node3D = staff["root"]
	staff_root.position = center + Vector3(-1.6, 0, -4.05)
	_box(staff_root, Vector3(0.55, 0.75, 0.08), Vector3(0, 0.95, 0.36),
		Color(1, 1, 1))
	_cylinder(staff_root, 0.34, 0.28, Vector3(0, 2.02, 0), Color(1, 1, 1))
	_sphere(staff_root, 0.36, Vector3(0, 2.18, 0), Color(1, 1, 1),
		Vector3(1, 0.65, 1))
	# dining tables inside and umbrella tables on the terrace
	for table_pos in [center + Vector3(-4, 0, 0.2), center + Vector3(4, 0, 0.2),
			center + Vector3(-4, 0, 2.7), center + Vector3(4, 0, 2.7)]:
		_build_restaurant_table(table_pos, false, true)
	for table_pos in [center + Vector3(-5, 0, 7.3), center + Vector3(5, 0, 7.3)]:
		_build_restaurant_table(table_pos, true)
	# seated customers
	var customer := _build_character(self, Color(0.5, 0.75, 0.95),
		Color(0.35, 0.35, 0.5), false)
	var customer_root: Node3D = customer["root"]
	customer_root.position = center + Vector3(5.45, 0.5, 0.2)
	customer_root.rotation.y = -PI / 2.0
	(customer["leg_l"] as Node3D).rotation.x = -1.3
	(customer["leg_r"] as Node3D).rotation.x = -1.3
	var terrace_customer := _build_character(self, Color(0.98, 0.8, 0.4),
		Color(0.4, 0.35, 0.55), true)
	var terrace_root: Node3D = terrace_customer["root"]
	terrace_root.position = center + Vector3(-5, 0.5, 5.85)
	(terrace_customer["leg_l"] as Node3D).rotation.x = -1.3
	(terrace_customer["leg_r"] as Node3D).rotation.x = -1.3
	# menu stand and planters by the entrance, clear of the doorway
	var menu_stand := _solid_box(center + Vector3(5.8, 0.95, 6.2),
		Vector3(1.4, 1.9, 0.14), Color(0.25, 0.45, 0.38))
	menu_stand.rotation.y = -0.25
	_sign("メニュー", center + Vector3(5.8, 1.62, 6.45), Color(1, 0.94, 0.72),
		null, 0.5)
	for planter_x in [-6.5, 6.5]:
		_cylinder(self, 0.55, 0.55, center + Vector3(planter_x, 0.28, 6.2),
			Color(0.75, 0.45, 0.32))
		_sphere(self, 0.62, center + Vector3(planter_x, 0.85, 6.2),
			Color(0.35, 0.7, 0.4), Vector3(1, 0.75, 1))


func _build_toilets() -> void:
	# toilet block east of the plaza: men's, women's, kids' and a wider
	# barrier-free room with grab bars, all step-free from the path
	var center := Vector3(25, 0, 37)
	var wall := Color(0.96, 0.93, 0.85)
	var trim := Color(0.35, 0.65, 0.85)
	_box(self, Vector3(15.4, 0.16, 5.4), center + Vector3(0, 0.08, 0), Color(0.85, 0.88, 0.9))
	# back and side walls, partitions (barrier-free room is the widest)
	_solid_box(center + Vector3(0, 1.8, -2.5), Vector3(15, 3.6, 0.4), wall)
	_solid_box(center + Vector3(-7.5, 1.8, 0), Vector3(0.4, 3.6, 5), wall)
	_solid_box(center + Vector3(7.5, 1.8, 0), Vector3(0.4, 3.6, 5), wall)
	for partition_x in [-4.0, -0.5, 3.0]:
		_solid_box(center + Vector3(partition_x, 1.8, 0), Vector3(0.3, 3.6, 5), wall)
	# front wall with four door openings
	for seg in [[-6.95, 1.1], [-4.0, 2.2], [-0.5, 2.2], [3.1, 2.4], [6.85, 1.3]]:
		_solid_box(center + Vector3(seg[0], 1.8, 2.5), Vector3(seg[1], 3.6, 0.4), wall)
	for door_x in [-5.75, -2.25, 1.25, 5.25]:
		_box(self, Vector3(2.0 if door_x > 3 else 1.5, 0.9, 0.4),
			center + Vector3(door_x, 3.15, 2.5), wall)
	# roof and signs
	_box(self, Vector3(16, 0.35, 6), center + Vector3(0, 3.8, 0), trim)
	_sign("トイレ", center + Vector3(0, 4.9, 2.8), trim)
	_sign("男トイレ", center + Vector3(-5.75, 3.15, 2.9), Color(0.25, 0.5, 0.95), null, 0.62)
	_sign("女トイレ", center + Vector3(-2.25, 3.15, 2.9), Color(0.95, 0.4, 0.6), null, 0.62)
	_sign("キッズトイレ", center + Vector3(1.25, 3.15, 2.9), Color(0.95, 0.6, 0.2), null, 0.62)
	_sign("バリアフリートイレ", center + Vector3(5.25, 3.15, 2.9), Color(0.2, 0.6, 0.35), null, 0.62)
	# sliding automatic doors with locks: approaching from outside slides
	# the panel sideways, entering a room closes and locks it, and
	# approaching from inside unlocks and slides it open again. E/Y still
	# works manually; the indicator and sign switch between 空き (green)
	# and 使用中 (red)
	for door_def in [["男トイレ", -5.75, 1.3, Color(0.45, 0.7, 0.98), -7.5, -4.0],
			["女トイレ", -2.25, 1.3, Color(0.98, 0.65, 0.8), -4.0, -0.5],
			["キッズトイレ", 1.25, 1.3, Color(0.98, 0.8, 0.35), -0.5, 3.0],
			["バリアフリートイレ", 5.25, 1.9, Color(0.5, 0.85, 0.6), 3.0, 7.5]]:
		var door_name: String = door_def[0]
		var door_x: float = door_def[1]
		var door_w: float = door_def[2]
		# the panel sits just inside the front wall and slides left along
		# a rail, like a shop automatic door
		var panel := Node3D.new()
		panel.position = center + Vector3(door_x, 0, 2.34)
		add_child(panel)
		_box(panel, Vector3(door_w, 2.5, 0.12), Vector3(0, 1.25, 0), door_def[3])
		_box(panel, Vector3(door_w - 0.28, 1.05, 0.05), Vector3(0, 1.72, 0.08),
			Color(0.82, 0.94, 1.0))
		_box(panel, Vector3(0.1, 1.15, 0.06), Vector3(door_w / 2.0 - 0.18, 1.18, 0.1),
			Color(0.9, 0.92, 0.95))
		var indicator := _box(panel, Vector3(0.22, 0.22, 0.06),
			Vector3(door_w / 2.0 - 0.18, 1.95, 0.11), Color(0.3, 0.85, 0.4), true)
		# rail and sensor above the doorway
		_box(self, Vector3(door_w * 2.0 + 0.35, 0.16, 0.2),
			center + Vector3(door_x - door_w / 2.0, 2.62, 2.34),
			Color(0.55, 0.6, 0.66))
		var sensor := _box(self, Vector3(0.34, 0.16, 0.12),
			center + Vector3(door_x, 2.62, 2.5), Color(0.3, 0.85, 0.4), true)
		var body := StaticBody3D.new()
		panel.add_child(body)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(door_w, 2.5, 0.16)
		shape.shape = box_shape
		shape.position = Vector3(0, 1.25, 0)
		shape.disabled = true
		body.add_child(shape)
		var status := _sign("空き", center + Vector3(door_x, 2.78, 2.9),
			Color(0.25, 0.75, 0.35), null, 0.5)
		# automatic-door buttons beside the door, outside and inside
		var auto_buttons: Array[MeshInstance3D] = []
		for panel_z in [2.78, 2.22]:
			_box(self, Vector3(0.42, 0.62, 0.08),
				center + Vector3(door_x + door_w / 2.0 + 0.45, 1.25, panel_z),
				Color(0.2, 0.35, 0.55))
			var auto_button := _cylinder(self, 0.14, 0.08,
				center + Vector3(door_x + door_w / 2.0 + 0.45, 1.25,
					panel_z + (0.06 if panel_z > 2.5 else -0.06)),
				Color(0.3, 0.85, 0.4), -1.0, true)
			auto_button.rotation.x = PI / 2.0
			auto_buttons.append(auto_button)
			_sign("自動", center + Vector3(door_x + door_w / 2.0 + 0.45, 1.72,
				panel_z + (0.12 if panel_z > 2.5 else -0.12)),
				Color(0.2, 0.45, 0.75), null, 0.34)
		_toilet_doors.append({
			"name": door_name, "pos": center + Vector3(door_x, 0, 2.5),
			"panel": panel, "shape": shape, "indicator": indicator,
			"sensor": sensor, "status": status, "locked": false,
			"width": door_w, "closed_x": center.x + door_x,
			"open_x": center.x + door_x - door_w - 0.08,
			"open_amount": 0.0, "target_open": false,
			"min_x": center.x + float(door_def[4]),
			"max_x": center.x + float(door_def[5]),
			"auto_suppressed": false, "auto_buttons": auto_buttons,
		})
	# fixtures in each room: toilet, automatic flush button, sink and
	# mirror (kids' are smaller)
	for room_def in [["男トイレ", -5.75, 1.0], ["女トイレ", -2.25, 1.0],
			["キッズトイレ", 1.25, 0.72], ["バリアフリートイレ", 5.25, 1.0]]:
		var room := center + Vector3(room_def[1], 0, 0)
		var k: float = room_def[2]
		_box(self, Vector3(0.9 * k, 0.75 * k, 0.35), room + Vector3(-0.7, 0.85 * k, -2.05),
			Color(0.98, 0.98, 1.0))
		_cylinder(self, 0.34 * k, 0.45 * k, room + Vector3(-0.7, 0.32 * k, -1.55),
			Color(0.98, 0.98, 1.0))
		_sphere(self, 0.36 * k, room + Vector3(-0.7, 0.58 * k, -1.5), Color(0.92, 0.95, 0.98),
			Vector3(1, 0.45, 1.25))
		# water in the bowl; it spins while flushing
		var water := Node3D.new()
		water.position = room + Vector3(-0.7, 0.68 * k, -1.5)
		add_child(water)
		_cylinder(water, 0.24 * k, 0.04, Vector3.ZERO, Color(0.45, 0.75, 0.98))
		for i in 3:
			var foam_angle := TAU * float(i) / 3.0
			_sphere(water, 0.07 * k,
				Vector3(cos(foam_angle) * 0.15 * k, 0.04, sin(foam_angle) * 0.15 * k),
				Color(1, 1, 1), Vector3(1, 0.45, 1))
		# automatic flush button on the back wall beside the toilet
		var button_pos := room + Vector3(0.12, 1.35, -2.24)
		_box(self, Vector3(0.44, 0.58, 0.08), button_pos, Color(0.2, 0.35, 0.55))
		var flush_button := _cylinder(self, 0.15, 0.08,
			button_pos + Vector3(0, 0, 0.07), Color(0.35, 0.75, 0.98), -1.0, true)
		flush_button.rotation.x = PI / 2.0
		_sign("流す", button_pos + Vector3(0, 0.48, 0.12),
			Color(0.2, 0.5, 0.85), null, 0.38)
		_toilet_flush_buttons.append({
			"name": room_def[0], "pos": button_pos, "button": flush_button,
			"water": water, "timer": 0.0, "flush_count": 0,
		})
		_box(self, Vector3(1.0 * k, 0.18, 0.7), room + Vector3(0.85, 0.85 * k, -1.95),
			Color(0.98, 0.98, 1.0))
		_cylinder(self, 0.16, 0.8 * k, room + Vector3(0.85, 0.4 * k, -1.95),
			Color(0.9, 0.92, 0.95))
		_box(self, Vector3(0.9 * k, 1.1 * k, 0.08), room + Vector3(0.85, 1.9 * k, -2.25),
			Color(0.75, 0.9, 0.98))
	# step stool in the kids' room
	_box(self, Vector3(0.8, 0.28, 0.6), center + Vector3(2.1, 0.14, -1.2),
		Color(0.98, 0.8, 0.35))
	# grab bars beside the barrier-free toilet
	var bf := center + Vector3(5.25, 0, 0)
	for bar_x in [-1.45, 0.05]:
		var bar := _cylinder(self, 0.05, 1.1, bf + Vector3(bar_x, 0.85, -1.55),
			Color(0.75, 0.78, 0.82))
		bar.rotation.x = PI / 2.0
	_sign("♿", bf + Vector3(1.6, 1.9, 2.9), Color(0.2, 0.6, 0.35))

func _build_map_board() -> void:
	# park map signboard by the entrance, facing arriving visitors
	var base := Vector3(8.5, 0, 39)
	for px in [-2.6, 2.6]:
		_cylinder(self, 0.14, 2.4, base + Vector3(px, 1.2, 0), Color(0.45, 0.32, 0.2))
	_box(self, Vector3(6.4, 4.8, 0.22), base + Vector3(0, 3.1, 0), Color(0.35, 0.55, 0.35))
	_box(self, Vector3(6.0, 4.4, 0.1), base + Vector3(0, 3.1, 0.12), Color(0.55, 0.78, 0.5))
	_sign("ゆうえんちマップ", base + Vector3(0, 6.1, 0.3), Color(0.15, 0.4, 0.2))
	# world x[-62,62] z[-52,52] -> board face; north is up
	var paths := [
		[0, 0, 7, 112], [0, 18, 96, 7], [4, -24, 112, 6], [17, 43, 34, 5],
		[-20.5, 56, 45, 5], [-43, 52, 5, 13], [-32, 51, 5, 12],
		[34, 9.5, 5, 67], [38.5, 28, 9, 5], [25, 6, 50, 5], [-25, 25, 50, 5],
		[-25, -8, 50, 5], [17, -41, 34, 5], [-18, -28, 5, 8],
		[16, 49, 5, 13], [-38, 58, 5, 6], [25, 41.5, 15, 4],
		[-47, 18, 18, 7], [-57, 14, 5, 10],
	]
	for pa in paths:
		var bx: float = base.x + float(pa[0]) / 62.0 * 2.8
		var by: float = 3.1 - float(pa[1]) / 52.0 * 2.0
		_box(self, Vector3(float(pa[2]) / 62.0 * 2.8, float(pa[3]) / 52.0 * 2.0, 0.06),
			Vector3(bx, by, base.z + 0.2), Color(0.95, 0.87, 0.66))
	# plaza circle + pond
	_cylinder(self, 0.62, 0.06, Vector3(base.x, 3.1 - 18.0 / 52.0 * 2.0, base.z + 0.2),
		Color(0.95, 0.87, 0.66)).rotation.x = PI / 2.0
	_cylinder(self, 0.42, 0.06, Vector3(base.x + 48.0 / 62.0 * 2.8,
		3.1 - 47.0 / 52.0 * 2.0, base.z + 0.2), Color(0.45, 0.7, 0.95)).rotation.x = PI / 2.0
	var spots := [
		[-30, 18, Color(0.9, 0.4, 0.6)], [30, 18, Color(0.3, 0.6, 0.95)],
		[34, -14, Color(0.95, 0.55, 0.2)], [34, -40, Color(0.4, 0.6, 0.95)],
		[-32, 36, Color(0.95, 0.5, 0.2)], [0, -42, Color(0.6, 0.4, 0.9)],
		[53, -24, Color(0.3, 0.75, 0.9)], [50, 6, Color(0.98, 0.8, 0.25)],
		[42, 28, Color(0.3, 0.65, 0.95)], [34, 46, Color(0.5, 0.35, 0.8)],
		[-50, 30, Color(0.35, 0.75, 0.35)], [17, -43, Color(0.95, 0.4, 0.65)],
		[-50, -8, Color(0.3, 0.7, 0.9)], [2, -24, Color(0.4, 0.75, 0.4)],
		[-24, 41, Color(0.3, 0.65, 0.35)], [-18, -31, Color(0.92, 0.3, 0.3)],
		[-53, 52, Color(0.98, 0.62, 0.2)], [16, 54, Color(0.62, 0.35, 0.95)],
		[-38, 56, Color(0.2, 0.75, 0.72)], [25, 37, Color(0.95, 0.95, 0.98)],
		[-47, 10, Color(0.95, 0.5, 0.25)],
	]
	for sp in spots:
		_sphere(self, 0.13, Vector3(base.x + float(sp[0]) / 62.0 * 2.8,
			3.1 - float(sp[1]) / 52.0 * 2.0, base.z + 0.24), sp[2], Vector3(1, 1, 0.4), true)
	# you are here
	_sphere(self, 0.2, Vector3(base.x, 3.1 - 44.0 / 52.0 * 2.0, base.z + 0.26),
		Color(0.95, 0.2, 0.2), Vector3(1, 1, 0.4), true)
	_sign("いまここ", base + Vector3(0, 0.55, 0.3), Color(0.9, 0.2, 0.2))


func _build_coaster_map_board() -> void:
	# coaster route map south of the maze, facing the south path;
	# the three routes are drawn from the actual track curves
	var root := Node3D.new()
	root.position = Vector3(-20, 0, 60)
	root.rotation.y = PI
	add_child(root)
	for px in [-2.6, 2.6]:
		_cylinder(root, 0.14, 2.4, Vector3(px, 1.2, 0), Color(0.45, 0.32, 0.2))
	_box(root, Vector3(6.4, 4.8, 0.22), Vector3(0, 3.1, 0), Color(0.3, 0.35, 0.6))
	_box(root, Vector3(6.0, 4.4, 0.1), Vector3(0, 3.1, 0.12), Color(0.92, 0.95, 0.9))
	_sign("コースターマップ", Vector3(0, 6.1, 0.3), Color(0.3, 0.3, 0.75), root)
	# world x[-64,64] z[-64,64] -> board face; north is up
	var routes := [
		["coaster", Color(0.9, 0.25, 0.25), Vector3(-18, 0, -31)],
		["big", Color(0.62, 0.35, 0.95), Vector3(16, 0, 54)],
		["long", Color(0.15, 0.7, 0.68), Vector3(-38, 0, 58.5)],
	]
	for r in routes.size():
		var coaster: Dictionary = _coasters[routes[r][0]]
		var curve: Curve3D = coaster["curve"]
		var length: float = coaster["length"]
		var layer := 0.24 + r * 0.05
		var prev := Vector2.ZERO
		var steps := int(length / 4.0)
		for i in steps + 1:
			var pos := curve.sample_baked(length * float(i) / float(steps))
			var mapped := Vector2(pos.x / 64.0 * 2.8, 3.35 - pos.z / 64.0 * 1.7)
			if i > 0:
				var mid := (prev + mapped) / 2.0
				var seg := _box(root, Vector3(prev.distance_to(mapped) + 0.05, 0.08, 0.05),
					Vector3(mid.x, mid.y, layer), routes[r][1], true)
				seg.rotation.z = (mapped - prev).angle()
			prev = mapped
		# station marker
		var station: Vector3 = routes[r][2]
		_sphere(root, 0.17, Vector3(station.x / 64.0 * 2.8,
			3.35 - station.z / 64.0 * 1.7, layer + 0.04),
			Color(1.0, 0.85, 0.25), Vector3(1, 1, 0.4), true)
	# you are here (park entrance)
	_sphere(root, 0.15, Vector3(0, 3.35 - 44.0 / 64.0 * 1.7, 0.42),
		Color(0.95, 0.2, 0.2), Vector3(1, 1, 0.4), true)
	_sign("赤 %dm" % int(_coasters["coaster"]["length"]),
		Vector3(-2.1, 1.05, 0.45), Color(0.9, 0.25, 0.25), root, 0.55)
	_sign("紫 高さ36m", Vector3(0, 1.05, 0.45), Color(0.62, 0.35, 0.95), root, 0.55)
	_sign("青緑 %dm" % int(_coasters["long"]["length"]),
		Vector3(2.1, 1.05, 0.45), Color(0.15, 0.7, 0.68), root, 0.55)

func _build_carousel() -> void:
	var center := Vector3(-30, 0, 18)
	_cylinder(self, 7.6, 0.35, center + Vector3(0, 0.18, 0), Color(0.92, 0.5, 0.65))
	_cylinder(self, 0.5, 5.2, center + Vector3(0, 2.8, 0), Color(0.98, 0.82, 0.35))
	_sign("メリーゴーラウンド", center + Vector3(0, 8.6, 0), Color(0.85, 0.3, 0.5))
	_balloons(center + Vector3(8.6, 0, 5))
	_carousel_rotor = Node3D.new()
	_carousel_rotor.position = center + Vector3(0, 0.35, 0)
	add_child(_carousel_rotor)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.3
	cone.bottom_radius = 8.4
	cone.height = 2.6
	cone.material = _mat(Color(0.92, 0.4, 0.5))
	roof.mesh = cone
	roof.position = Vector3(0, 6.2, 0)
	_carousel_rotor.add_child(roof)
	for i in 16:
		var a := TAU * float(i) / 16.0
		_sphere(_carousel_rotor, 0.26, Vector3(cos(a) * 8.1, 5.05, sin(a) * 8.1),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	_sphere(_carousel_rotor, 0.6, Vector3(0, 7.8, 0), Color(0.98, 0.82, 0.3), Vector3.ONE, true)
	var horse_colors := [Color(0.98, 0.95, 0.92), Color(0.65, 0.45, 0.3),
		Color(0.95, 0.75, 0.8), Color(0.55, 0.7, 0.95), Color(0.98, 0.85, 0.55),
		Color(0.7, 0.9, 0.75), Color(0.9, 0.65, 0.9), Color(0.98, 0.7, 0.5)]
	for i in 8:
		var a := TAU * float(i) / 8.0
		var horse := Node3D.new()
		horse.position = Vector3(cos(a) * 5.0, 0.95, sin(a) * 5.0)
		horse.rotation.y = -a
		_carousel_rotor.add_child(horse)
		_cylinder(horse, 0.06, 4.6, Vector3(0, 1.6, 0), Color(0.85, 0.7, 0.3))
		_box(horse, Vector3(1.6, 0.66, 0.58), Vector3.ZERO, horse_colors[i])
		var head := _box(horse, Vector3(0.66, 0.44, 0.42), Vector3(0.92, 0.45, 0), horse_colors[i])
		head.rotation.z = -0.5
		_box(horse, Vector3(0.55, 0.18, 0.64), Vector3(-0.05, 0.42, 0), Color(0.9, 0.35, 0.4))
		for lx in [-0.58, 0.58]:
			for lz in [-0.19, 0.19]:
				_box(horse, Vector3(0.17, 0.75, 0.17), Vector3(lx, -0.65, lz), horse_colors[i])
		_box(horse, Vector3(0.48, 0.16, 0.16), Vector3(-0.95, 0.28, 0), Color(0.4, 0.3, 0.2))
		_carousel_horses.append(horse)


func _build_teacups() -> void:
	var center := Vector3(30, 0, 18)
	_cylinder(self, 7.2, 0.35, center + Vector3(0, 0.18, 0), Color(0.55, 0.75, 0.95))
	_sign("ティーカップ", center + Vector3(0, 6.4, 0), Color(0.3, 0.55, 0.9))
	_cylinder(self, 0.4, 3.6, center + Vector3(0, 2.0, 0), Color(0.98, 0.82, 0.35))
	_sphere(self, 1.15, center + Vector3(0, 4.2, 0), Color(0.95, 0.55, 0.65))
	_teacup_rotor = Node3D.new()
	_teacup_rotor.position = center + Vector3(0, 0.35, 0)
	add_child(_teacup_rotor)
	var cup_colors := [Color(0.95, 0.5, 0.55), Color(0.5, 0.75, 0.95),
		Color(0.98, 0.82, 0.4), Color(0.6, 0.88, 0.6), Color(0.88, 0.65, 0.92),
		Color(0.98, 0.68, 0.42)]
	for i in 6:
		var a := TAU * float(i) / 6.0
		var cup := Node3D.new()
		cup.position = Vector3(cos(a) * 4.4, 0.55, sin(a) * 4.4)
		_teacup_rotor.add_child(cup)
		_cylinder(cup, 1.25, 0.95, Vector3.ZERO, cup_colors[i], 1.45)
		_cylinder(cup, 1.5, 0.14, Vector3(0, -0.52, 0), Color(0.98, 0.95, 0.9))
		_sphere(cup, 0.34, Vector3(0, 0.62, 0), Color(0.98, 0.82, 0.35), Vector3.ONE, true)
		var handle := _box(cup, Vector3(0.16, 0.7, 0.16), Vector3(1.5, 0.05, 0), cup_colors[i])
		handle.rotation.z = 0.35
		_teacups.append(cup)


func _build_swing() -> void:
	var center := Vector3(34, 0, -14)
	_cylinder(self, 7.8, 0.3, center + Vector3(0, 0.15, 0), Color(0.98, 0.8, 0.55))
	_sign("ブランコ塔", center + Vector3(0, 13.6, 0), Color(0.9, 0.5, 0.2))
	_cylinder(self, 0.55, 10.5, center + Vector3(0, 5.25, 0), Color(0.95, 0.6, 0.35))
	_swing_rotor = Node3D.new()
	_swing_rotor.position = center + Vector3(0, 10.2, 0)
	add_child(_swing_rotor)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.3
	cone.bottom_radius = 5.6
	cone.height = 2.0
	cone.material = _mat(Color(0.98, 0.65, 0.3))
	roof.mesh = cone
	roof.position = Vector3(0, 1.5, 0)
	_swing_rotor.add_child(roof)
	_cylinder(_swing_rotor, 4.6, 0.35, Vector3(0, -0.2, 0), Color(0.9, 0.5, 0.3))
	for i in 10:
		var a := TAU * float(i) / 10.0
		_sphere(_swing_rotor, 0.24, Vector3(cos(a) * 5.4, 0.62, sin(a) * 5.4),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
		var chair := Node3D.new()
		add_child(chair)
		_box(chair, Vector3(0.85, 0.14, 0.7), Vector3.ZERO, Color(0.9, 0.4, 0.45))
		_box(chair, Vector3(0.85, 0.8, 0.12), Vector3(0, 0.42, -0.32), Color(0.9, 0.4, 0.45))
		for cx in [-0.36, 0.36]:
			_cylinder(chair, 0.03, 4.6, Vector3(cx, 2.3, 0), Color(0.55, 0.55, 0.6))
		_swing_chairs.append(chair)
	_update_swing_chairs(0.0)


func _update_swing_chairs(spin_speed: float) -> void:
	# chairs fly outward as the tower spins faster
	var radius := 4.6 + spin_speed * 2.6
	var height := 5.6 + spin_speed * 2.2
	for i in _swing_chairs.size():
		var a := _swing_angle + TAU * float(i) / _swing_chairs.size()
		_swing_chairs[i].position = Vector3(34 + cos(a) * radius, height, -14 + sin(a) * radius)
		_swing_chairs[i].rotation.y = -a + PI / 2.0


func _build_ferris() -> void:
	var center := Vector3(34, 15.5, -40)
	_box(self, Vector3(16, 0.4, 8), Vector3(34, 0.2, -36), Color(0.97, 0.72, 0.8))
	_sign("かんらんしゃ", Vector3(34, 31.5, -40), Color(0.3, 0.5, 0.9))
	for leg_x in [26.5, 41.5]:
		var leg := _cylinder(self, 0.4, 17.5, Vector3((leg_x + 34.0) / 2.0, 7.6, -40),
			Color(0.45, 0.55, 0.75))
		leg.rotation.z = atan2(34.0 - leg_x, 15.0)
	_ferris_wheel = Node3D.new()
	_ferris_wheel.position = center
	add_child(_ferris_wheel)
	for rim_z in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 12.8
		torus.outer_radius = 13.2
		torus.material = _mat(Color(0.95, 0.55, 0.6))
		rim.mesh = torus
		rim.rotation.x = PI / 2.0
		rim.position.z = rim_z
		_ferris_wheel.add_child(rim)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var spoke := _cylinder(_ferris_wheel, 0.1, 26.0, Vector3.ZERO, Color(0.85, 0.88, 0.92))
		spoke.rotation.z = a + PI / 2.0
		_sphere(_ferris_wheel, 0.32, Vector3(cos(a) * 13.0, sin(a) * 13.0, 1.1),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	_sphere(_ferris_wheel, 1.0, Vector3(0, 0, 1.1), Color(0.98, 0.82, 0.3), Vector3.ONE, true)
	var cabin_colors := [Color(0.95, 0.45, 0.45), Color(0.45, 0.7, 0.95),
		Color(0.98, 0.82, 0.35), Color(0.55, 0.85, 0.55), Color(0.9, 0.6, 0.9),
		Color(0.98, 0.65, 0.35), Color(0.5, 0.85, 0.85), Color(0.95, 0.75, 0.8)]
	for i in 8:
		var cabin := Node3D.new()
		add_child(cabin)
		_cylinder(cabin, 0.07, 1.0, Vector3(0, 0.95, 0), Color(0.5, 0.5, 0.55))
		_box(cabin, Vector3(2.0, 1.8, 2.0), Vector3(0, -0.4, 0), cabin_colors[i])
		_box(cabin, Vector3(1.8, 0.85, 2.04), Vector3(0, 0.05, 0), Color(0.75, 0.9, 0.98))
		var cabin_roof := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.18
		cone.bottom_radius = 1.6
		cone.height = 0.8
		cone.material = _mat(Color(0.98, 0.95, 0.9))
		cabin_roof.mesh = cone
		cabin_roof.position = Vector3(0, 0.9, 0)
		cabin.add_child(cabin_roof)
		_ferris_gondolas.append(cabin)
	_update_ferris_gondolas()


func _update_ferris_gondolas() -> void:
	for i in _ferris_gondolas.size():
		var a := _ferris_angle + TAU * float(i) / 8.0
		_ferris_gondolas[i].position = Vector3(34 + cos(a) * 13.0,
			15.5 + sin(a) * 13.0 - 1.45, -40)


func _build_train() -> void:
	# circular track around the plaza
	var center := Vector3(0, 0, 18)
	for i in 48:
		var a := TAU * float(i) / 48.0
		var sleeper := _box(self, Vector3(1.5, 0.1, 0.42),
			center + Vector3(sin(a) * 24.0, 0.1, cos(a) * 24.0), Color(0.58, 0.44, 0.3))
		sleeper.rotation.y = a
	for rail_r in [23.55, 24.45]:
		var rail := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = rail_r - 0.06
		torus.outer_radius = rail_r + 0.06
		torus.material = _mat(Color(0.6, 0.62, 0.68))
		rail.mesh = torus
		rail.position = center + Vector3(0, 0.18, 0)
		add_child(rail)
	_box(self, Vector3(9, 0.35, 3.4), Vector3(0, 0.18, 44.6), Color(0.96, 0.85, 0.55))
	_sign("園内汽車", Vector3(0, 4.6, 45.5), Color(0.35, 0.6, 0.4))
	# locomotive + two passenger cars
	var car_colors := [Color(0.35, 0.65, 0.4), Color(0.95, 0.6, 0.35), Color(0.5, 0.7, 0.95)]
	for i in 3:
		var car := Node3D.new()
		add_child(car)
		_box(car, Vector3(1.7, 0.5, 3.4), Vector3(0, 0.55, 0), car_colors[i])
		if i == 0:
			var boiler := _cylinder(car, 0.55, 1.9, Vector3(0, 1.15, -0.55), Color(0.3, 0.55, 0.38))
			boiler.rotation.x = PI / 2.0
			_cylinder(car, 0.2, 0.9, Vector3(0, 1.95, -1.25), Color(0.35, 0.35, 0.4))
			_box(car, Vector3(1.7, 1.5, 1.1), Vector3(0, 1.5, 1.0), Color(0.92, 0.45, 0.4))
			_box(car, Vector3(2.0, 0.16, 1.4), Vector3(0, 2.35, 1.0), Color(0.5, 0.35, 0.22))
		else:
			_box(car, Vector3(1.7, 0.9, 3.2), Vector3(0, 1.1, 0), Color(0.98, 0.94, 0.86))
			_box(car, Vector3(2.0, 0.16, 3.6), Vector3(0, 1.95, 0), car_colors[i])
			for px in [-0.8, 0.8]:
				for pz in [-1.5, 1.5]:
					_cylinder(car, 0.06, 0.9, Vector3(px, 1.5, pz), Color(0.5, 0.4, 0.3))
		for wx in [-0.7, 0.7]:
			for wz in [-1.25, 1.25]:
				var wheel := _cylinder(car, 0.36, 0.14, Vector3(wx, 0.36, wz), Color(0.25, 0.25, 0.3))
				wheel.rotation.z = PI / 2.0
		_train_cars.append(car)
	_update_train()


func _update_train() -> void:
	for i in _train_cars.size():
		var a := _train_angle - float(i) * 0.17
		var pos := Vector3(sin(a) * 24.0, 0.12, 18 + cos(a) * 24.0)
		_train_cars[i].position = pos
		_train_cars[i].rotation.y = a + PI


# ---------------------------------------------------------------- railway
func _build_station(center_z: float, station_name: String, sign_color: Color) -> void:
	# platform west of the track (track centre x=8), 36m for six cars
	_solid_box(Vector3(3.2, 0.45, center_z), Vector3(5.0, 0.9, 36),
		Color(0.82, 0.8, 0.76))
	_box(self, Vector3(0.5, 0.06, 36), Vector3(5.35, 0.93, center_z),
		Color(0.98, 0.85, 0.3))  # yellow safety line
	# ramps up to the platform at both ends, on the west side
	for end_z in [center_z - 15.0, center_z + 15.0]:
		var ramp := _solid_box(Vector3(-0.75, 0.28, end_z),
			Vector3(3.6, 0.35, 3.0), Color(0.78, 0.76, 0.72))
		ramp.rotation.z = atan2(0.9, 3.2)
		for i in 4:
			_box(self, Vector3(0.18, 0.05, 3.0),
				Vector3(-1.9 + i * 0.8, 0.22 + i * 0.225, end_z),
				Color(0.65, 0.63, 0.6))
	# roof on pillars
	for pz in range(-16, 17, 8):
		_cylinder(self, 0.14, 3.6, Vector3(1.4, 2.7, center_z + pz),
			Color(0.4, 0.45, 0.55))
		_cylinder(self, 0.14, 3.6, Vector3(5.0, 2.7, center_z + pz),
			Color(0.4, 0.45, 0.55))
	_box(self, Vector3(5.6, 0.25, 37), Vector3(3.2, 4.6, center_z), sign_color)
	_box(self, Vector3(5.8, 0.18, 37.2), Vector3(3.2, 4.82, center_z),
		Color(0.98, 0.96, 0.92))
	# benches, vending machine, station sign and departure board
	for bz in [-10.0, 0.0, 10.0]:
		_bench(Vector3(1.6, 0.9, center_z + bz), PI / 2.0)
	_solid_box(Vector3(1.2, 1.9, center_z - 13), Vector3(1.1, 2.0, 0.8),
		Color(0.85, 0.3, 0.3))
	_box(self, Vector3(0.9, 1.1, 0.06), Vector3(1.2, 2.25, center_z - 12.57),
		Color(0.75, 0.9, 1.0), true)
	_sign(station_name, Vector3(3.2, 5.7, center_z), sign_color, null, 1.25)
	_sign("ゆうえんち線", Vector3(3.2, 4.05, center_z - 17.5),
		Color(0.25, 0.4, 0.65))
	var board := _sign("まちゆき", Vector3(3.2, 3.55, center_z - 17.5),
		Color(0.15, 0.35, 0.25))
	_rail_board_signs.append(board)
	# station building west of the platform
	_solid_box(Vector3(-4.5, 1.8, center_z), Vector3(5.0, 3.6, 12),
		Color(0.97, 0.93, 0.85))
	_box(self, Vector3(5.8, 0.35, 13), Vector3(-4.5, 3.8, center_z), sign_color)
	for wz in [-4.0, 0.0, 4.0]:
		_box(self, Vector3(0.08, 1.5, 2.2), Vector3(-1.96, 2.0, center_z + wz),
			Color(0.65, 0.85, 0.98), true)
	_sign(station_name, Vector3(-4.5, 4.6, center_z), sign_color)
	# lamps along the platform (town-side lights: stay on after closing)
	for lz in range(-15, 16, 10):
		_cylinder(self, 0.07, 3.0, Vector3(0.9, 2.4, center_z + lz),
			Color(0.35, 0.38, 0.45))
		_sphere(self, 0.28, Vector3(0.9, 4.0, center_z + lz),
			Color(1.0, 0.92, 0.65), Vector3.ONE, true)


func _build_town() -> void:
	# a small town around まち駅: houses, shops and a street
	_box(self, Vector3(56, 0.08, 7), Vector3(-8, 0.04, 138), Color(0.55, 0.56, 0.6))
	_box(self, Vector3(7, 0.08, 34), Vector3(-16, 0.04, 138), Color(0.55, 0.56, 0.6))
	for i in 12:
		_box(self, Vector3(2.2, 0.1, 0.35), Vector3(-34 + i * 4.5, 0.06, 138),
			Color(0.98, 0.96, 0.9))
	var houses := [
		[Vector3(-24, 0, 128), Color(0.98, 0.85, 0.7), Color(0.8, 0.4, 0.35), ""],
		[Vector3(-24, 0, 148), Color(0.85, 0.92, 0.98), Color(0.4, 0.55, 0.8), ""],
		[Vector3(-13, 0, 126), Color(0.98, 0.92, 0.8), Color(0.55, 0.7, 0.45), "パンや"],
		[Vector3(-13, 0, 150), Color(0.96, 0.85, 0.9), Color(0.85, 0.5, 0.65), "ケーキや"],
		[Vector3(20, 0, 128), Color(0.9, 0.95, 0.85), Color(0.45, 0.65, 0.5), ""],
		[Vector3(20, 0, 148), Color(0.98, 0.9, 0.75), Color(0.75, 0.5, 0.3), "ほんや"],
		[Vector3(30, 0, 138), Color(0.88, 0.9, 0.98), Color(0.5, 0.5, 0.75), ""],
		[Vector3(-32, 0, 138), Color(0.95, 0.88, 0.8), Color(0.7, 0.45, 0.4), ""],
	]
	for house in houses:
		var pos: Vector3 = house[0]
		_solid_box(pos + Vector3(0, 2.0, 0), Vector3(7, 4.0, 7), house[1])
		var roof := _box(self, Vector3(8.0, 0.35, 8.0), pos + Vector3(0, 4.4, 0),
			house[2])
		roof.rotation.z = 0.0
		_box(self, Vector3(6.0, 1.4, 6.0), pos + Vector3(0, 4.9, 0), house[2])
		for wx in [-1.8, 1.8]:
			_box(self, Vector3(1.4, 1.4, 0.08), pos + Vector3(wx, 2.4, 3.54),
				Color(1.0, 0.9, 0.6), true)
		_box(self, Vector3(1.3, 2.4, 0.1), pos + Vector3(0, 1.2, 3.54),
			Color(0.5, 0.35, 0.22))
		if house[3] != "":
			_sign(house[3], pos + Vector3(0, 4.0, 4.2), Color(0.7, 0.35, 0.25))
	for pos in [Vector3(-20, 0, 136), Vector3(-8, 0, 140), Vector3(16, 0, 136),
			Vector3(-28, 0, 142), Vector3(26, 0, 142)]:
		_tree(pos, 1.1)
	_sign("まち", Vector3(-16, 5.5, 138), Color(0.3, 0.5, 0.7), null, 1.3)


func _build_railway() -> void:
	# track from outside the exit (z=62) through both stations to z=162
	_box(self, Vector3(4.2, 0.16, 104), Vector3(8, 0.08, 112),
		Color(0.62, 0.6, 0.58))
	for i in 52:
		_box(self, Vector3(2.6, 0.12, 0.5), Vector3(8, 0.18, 62 + i * 2.0),
			Color(0.5, 0.38, 0.26))
	for rx in [7.25, 8.75]:
		_box(self, Vector3(0.14, 0.16, 104), Vector3(rx, 0.3, 112),
			Color(0.72, 0.74, 0.8))
	# overhead wire poles
	for i in 9:
		var pz := 66.0 + i * 12.0
		_cylinder(self, 0.11, 6.2, Vector3(11.2, 3.1, pz), Color(0.45, 0.48, 0.55))
		_box(self, Vector3(3.6, 0.14, 0.14), Vector3(9.5, 5.9, pz),
			Color(0.45, 0.48, 0.55))
	_box(self, Vector3(0.06, 0.06, 104), Vector3(8, 5.75, 112), Color(0.3, 0.32, 0.38))
	# level-crossing signs where the exit path meets the station
	for cx in [5.6, 10.4]:
		_cylinder(self, 0.07, 2.8, Vector3(cx, 1.4, 64), Color(0.4, 0.42, 0.48))
		_sphere(self, 0.17, Vector3(cx, 2.85, 64), Color(0.95, 0.3, 0.25),
			Vector3.ONE, true)
	_build_station(80.0, "ゆうえんち駅", Color(0.9, 0.4, 0.4))
	_build_station(138.0, "まち駅", Color(0.3, 0.55, 0.85))
	_build_town()
	# path from the gate to the park station concourse and platform steps
	_box(self, Vector3(10, 0.08, 6), Vector3(-1, 0.04, 65), Color(0.92, 0.82, 0.62))
	_sign("ゆうえんち駅 →", Vector3(0, 3.2, 58), Color(0.85, 0.35, 0.3))
	# six-car train
	for i in 6:
		var car := Node3D.new()
		add_child(car)
		var body_color := Color(0.96, 0.97, 0.98)
		_box(car, Vector3(2.8, 2.5, 5.2), Vector3(0, 2.05, 0), body_color)
		_box(car, Vector3(2.86, 0.55, 5.24), Vector3(0, 1.25, 0),
			Color(0.25, 0.6, 0.9))
		_box(car, Vector3(2.6, 0.3, 5.0), Vector3(0, 3.45, 0),
			Color(0.75, 0.78, 0.84))
		_box(car, Vector3(2.5, 0.5, 4.6), Vector3(0, 0.65, 0),
			Color(0.3, 0.32, 0.38))
		# windows on both sides
		for side in [-1.42, 1.42]:
			for wz in [-1.9, -0.65, 0.65, 1.9]:
				_box(car, Vector3(0.06, 0.85, 0.95), Vector3(side, 2.45, wz),
					Color(0.55, 0.8, 0.98), true)
		# sliding doors on the platform side (west)
		for dz in [-1.25, 1.25]:
			var door := Node3D.new()
			door.position = Vector3(-1.43, 1.85, dz)
			car.add_child(door)
			_box(door, Vector3(0.07, 2.0, 0.62), Vector3(0, 0, -0.33),
				Color(0.85, 0.88, 0.92))
			_box(door, Vector3(0.07, 2.0, 0.62), Vector3(0, 0, 0.33),
				Color(0.85, 0.88, 0.92))
			_box(door, Vector3(0.08, 0.8, 0.45), Vector3(0, 0.35, -0.33),
				Color(0.55, 0.8, 0.98), true)
			_box(door, Vector3(0.08, 0.8, 0.45), Vector3(0, 0.35, 0.33),
				Color(0.55, 0.8, 0.98), true)
			door.set_meta("closed_z", dz)
			_rail_doors.append(door)
		# cab ends on the first and last cars
		if i == 0 or i == 5:
			var end_z := -2.62 if i == 0 else 2.62
			_box(car, Vector3(2.2, 1.0, 0.08), Vector3(0, 2.5, end_z),
				Color(0.35, 0.55, 0.75), true)
			for hx in [-0.85, 0.85]:
				_sphere(car, 0.17, Vector3(hx, 1.45, end_z),
					Color(1.0, 0.95, 0.75), Vector3.ONE, true)
		# pantograph on cars 2 and 5
		if i == 1 or i == 4:
			_box(car, Vector3(1.5, 0.1, 0.5), Vector3(0, 4.35, 0),
				Color(0.35, 0.37, 0.42))
			for px in [-0.6, 0.6]:
				var arm := _box(car, Vector3(0.08, 1.0, 0.08),
					Vector3(px, 3.95, 0), Color(0.35, 0.37, 0.42))
				arm.rotation.z = 0.5 if px < 0 else -0.5
		for wx in [-0.75, 0.75]:
			for wz in [-1.8, 1.8]:
				var wheel := _cylinder(car, 0.42, 0.16, Vector3(wx, 0.42, wz),
					Color(0.22, 0.23, 0.28))
				wheel.rotation.z = PI / 2.0
		_sign("%d号車" % (i + 1), Vector3(0, 3.95, 0), Color(0.25, 0.5, 0.85),
			car, 0.55)
		_rail_cars.append(car)
	_place_rail_cars(0.0)


func _place_rail_cars(door_open: float) -> void:
	for i in _rail_cars.size():
		var offset := (float(i) - 2.5) * 5.6
		_rail_cars[i].position = Vector3(8, 0.18, _rail_center_z + offset)
	for door in _rail_doors:
		# doors slide apart along the car when open
		var closed_z := float(door.get_meta("closed_z"))
		door.position.z = closed_z
		door.scale.z = 1.0 - door_open * 0.55
	if _state in ["rail", "driver"] and _ride_rider != null:
		var rider_z := _rail_center_z
		if _state == "driver":
			rider_z += _rail_dir * 14.0  # in the front cab
		_ride_rider.global_position = Vector3(8, 1.15, rider_z)
		_ride_rider.rotation.y = 0.0 if _rail_dir > 0 else PI
		_player.global_position = _ride_rider.global_position


func _rail_station_name() -> String:
	return "ゆうえんち駅" if _rail_at == "park" else "まち駅"


func _rail_nearest_station() -> String:
	if absf(_rail_center_z - 80.0) <= 2.5:
		return "park"
	if absf(_rail_center_z - 138.0) <= 2.5:
		return "town"
	return ""


func _update_railway(delta: float) -> void:
	if _rail_manual:
		# one-man operation: the player drives, works the doors and
		# makes the announcements; the timetable is suspended
		var door_target := 1.0 if _rail_doors_open else 0.0
		_rail_door_amount = move_toward(_rail_door_amount, door_target, delta * 1.6)
		var throttle := _rail_test_input
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 1.0
		if not Input.get_connected_joypads().is_empty():
			if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3:
				throttle += 1.0
			if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.3:
				throttle -= 1.0
		if _rail_door_amount > 0.05:
			throttle = minf(throttle, 0.0)  # cannot depart with doors open
		if throttle > 0.0:
			if _rail_speed <= 0.01 and _rail_at != "":
				# departing: closing-time guests board now
				if _closing and _rail_at == "park" and _all_visitors_gone():
					for npc in _npcs:
						(npc["root"] as Node3D).visible = false
						npc["boarded"] = true
				_rail_at = ""
				_play_sfx("depart", -8.0)
			_rail_speed = minf(_rail_speed + delta * 1.5, 14.0)
		elif throttle < 0.0:
			var brake := 4.5 if Input.is_physical_key_pressed(KEY_SPACE) else 2.2
			_rail_speed = maxf(_rail_speed - delta * brake, 0.0)
		else:
			_rail_speed = maxf(_rail_speed - delta * 0.25, 0.0)
		_rail_center_z = clampf(_rail_center_z + _rail_dir * _rail_speed * delta,
			72.0, 146.0)
		if _rail_center_z <= 72.0 or _rail_center_z >= 146.0:
			_rail_speed = 0.0
		if _rail_speed <= 0.01:
			_rail_at = _rail_nearest_station()
		_rail_state = "dwell" if _rail_speed <= 0.01 else "run"
		_place_rail_cars(_rail_door_amount)
		for i in _rail_board_signs.size():
			_rail_board_signs[i].text = "運転士さんが運転中"
		return
	var door_open := 0.0
	if _rail_state == "dwell":
		door_open = 1.0
		_rail_timer -= delta
		# during closing, wait at the park station until everyone boards
		var waiting_for_guests := _closing and _rail_at == "park" \
			and not _all_visitors_gone()
		if _rail_timer <= 0.0 and not waiting_for_guests:
			if _closing and _rail_at == "park":
				for npc in _npcs:
					(npc["root"] as Node3D).visible = false
					npc["boarded"] = true
			_rail_state = "run"
			_rail_dir = 1.0 if _rail_at == "park" else -1.0
			_rail_at = ""
			_play_sfx("depart", -8.0)
			if _state == "rail":
				_show_prompt("電車が出発します。%sへ" %
					("まち駅" if _rail_dir > 0 else "ゆうえんち駅"), 3.0)
	else:
		var target_z := 138.0 if _rail_dir > 0 else 80.0
		var remaining := absf(target_z - _rail_center_z)
		var target_speed := clampf(remaining * 0.55, 1.2, 11.0)
		_rail_speed = move_toward(_rail_speed, target_speed, delta * 3.2)
		_rail_center_z += _rail_dir * _rail_speed * delta
		if remaining < 0.35:
			_rail_center_z = target_z
			_rail_speed = 0.0
			_rail_state = "dwell"
			_rail_timer = 7.0
			_rail_at = "town" if _rail_dir > 0 else "park"
			_play_sfx("chime", -8.0)
			if _state == "rail":
				_show_prompt("%sに着きました。E/Yで降りられます" %
					_rail_station_name(), 4.0)
	_place_rail_cars(door_open)
	for i in _rail_board_signs.size():
		var board := _rail_board_signs[i]
		if _rail_state == "dwell":
			board.text = "まちゆき 停車中" if i == 0 else "ゆうえんちゆき 停車中"
		else:
			board.text = "まちゆき 接近中" if _rail_dir > 0 else "ゆうえんちゆき 接近中"


func _rail_station_at_player() -> String:
	var p := _player.global_position
	if p.x > -2.0 and p.x < 6.5:
		if p.z > 60.0 and p.z < 100.0:
			return "park"
		if p.z > 118.0 and p.z < 158.0:
			return "town"
	return ""


func _board_railway() -> bool:
	var station := _rail_station_at_player()
	if station == "":
		return false
	if _rail_state != "dwell" or _rail_at != station:
		_show_prompt("電車はまだ来ていません。ホームで待ってね", 2.5)
		return true
	# boarding near the front cab makes you the one-man driver;
	# anywhere else you ride as a passenger
	_rail_dir = 1.0 if station == "park" else -1.0
	var cab_z := _rail_center_z + _rail_dir * 14.0
	var as_driver := absf(_player.global_position.z - cab_z) < 5.5
	_state = "driver" if as_driver else "rail"
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	if as_driver:
		_rail_manual = true
		_rail_doors_open = true
		_rail_door_amount = 1.0
		_rail_speed = 0.0
		_show_prompt("運転士になりました！ E/Yでドアを閉めて、Wで発車です", 4.5)
	else:
		_show_prompt("6両編成の電車に乗りました。%sへ行きます" %
			("まち駅" if station == "park" else "ゆうえんち駅"), 3.5)
	return true


func _toggle_rail_doors() -> void:
	if _rail_speed > 0.1:
		_show_prompt("走っている間はドアを開けられません", 2.0)
		return
	if _rail_doors_open:
		if _closing and _rail_at == "park" and not _all_visitors_gone():
			_show_prompt("お客さんがまだ来ています。待ってあげてね", 2.5)
			return
		_rail_doors_open = false
		_play_sfx("lock", -6.0)
		_show_prompt("ドアが閉まります。Wで発車できます", 2.5)
	else:
		var station := _rail_nearest_station()
		if station == "":
			_show_prompt("駅に止まっていないのでドアを開けられません", 2.5)
			return
		_rail_doors_open = true
		_rail_at = station
		_play_sfx("chime", -6.0)
		var offset := absf(_rail_center_z - (80.0 if station == "park" else 138.0))
		_show_prompt("%sです。%s" % [_rail_station_name(),
			"ぴったり停車！" if offset <= 0.8 else "ドアが開きました"], 3.0)


func _exit_railway() -> void:
	var was_driver := _state == "driver"
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_player.global_position = Vector3(3.2, 1.1, _rail_center_z)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	if was_driver:
		# hand the train back to the timetable
		_rail_manual = false
		_rail_doors_open = true
		_rail_door_amount = 1.0
		_rail_state = "dwell"
		_rail_timer = 7.0
		_rail_speed = 0.0
		_show_prompt("運転おつかれさまでした。%sです" % _rail_station_name(), 3.0)
	else:
		_show_prompt("%sに着きました" % _rail_station_name(), 2.5)



func _make_bumper_car(color: Color) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	_box(car, Vector3(1.5, 0.45, 2.3), Vector3(0, 0.42, 0), Color(0.25, 0.25, 0.3))
	_box(car, Vector3(1.3, 0.5, 2.0), Vector3(0, 0.72, 0), color)
	_box(car, Vector3(1.1, 0.65, 0.35), Vector3(0, 1.05, 0.72), color.darkened(0.15))
	var driver := _build_character(car, color.lightened(0.25), Color(0.3, 0.3, 0.4), false)
	(driver["root"] as Node3D).position = Vector3(0, 0.62, 0.35)
	(driver["root"] as Node3D).rotation.y = PI
	(driver["leg_l"] as Node3D).rotation.x = -1.3
	(driver["leg_r"] as Node3D).rotation.x = -1.3
	return car


func _build_bumper() -> void:
	var center := Vector3(-32, 0, 36)
	_box(self, Vector3(26, 0.22, 18), center + Vector3(0, 0.11, 0), Color(0.55, 0.6, 0.72))
	_sign("ゴーカート", center + Vector3(0, 6.2, 0), Color(0.85, 0.4, 0.25))
	for i in 13:
		var t := -12.0 + i * 2.0
		_box(self, Vector3(1.9, 0.75, 0.4), center + Vector3(t, 0.45, -8.8), Color(0.92, 0.45, 0.4))
		_box(self, Vector3(1.9, 0.75, 0.4), center + Vector3(t, 0.45, 8.8), Color(0.92, 0.45, 0.4))
	for i in 9:
		var t := -8.0 + i * 2.0
		_box(self, Vector3(0.4, 0.75, 1.9), center + Vector3(-12.8, 0.45, t), Color(0.92, 0.45, 0.4))
		_box(self, Vector3(0.4, 0.75, 1.9), center + Vector3(12.8, 0.45, t), Color(0.92, 0.45, 0.4))
	for px in [-12.8, 12.8]:
		for pz in [-8.8, 8.8]:
			_cylinder(self, 0.16, 4.6, center + Vector3(px, 2.3, pz), Color(0.5, 0.5, 0.58))
			_sphere(self, 0.3, center + Vector3(px, 4.75, pz), Color(1.0, 0.9, 0.55),
				Vector3.ONE, true)
	_bumper_car = _make_bumper_car(Color(0.92, 0.35, 0.35))
	_bumper_car.position = center + Vector3(0, 0.22, 4)
	_bumper_heading = PI
	var npc_colors := [Color(0.4, 0.65, 0.95), Color(0.98, 0.8, 0.3), Color(0.55, 0.85, 0.55)]
	for i in 3:
		var car := _make_bumper_car(npc_colors[i])
		car.position = center + Vector3(-7.0 + i * 7.0, 0.22, -4.0 + (i % 2) * 3.0)
		_bumper_npcs.append({"node": car, "heading": _rng.randf() * TAU,
			"speed": _rng.randf_range(2.2, 3.4), "turn": _rng.randf_range(-0.7, 0.7)})


# ---------------------------------------------------------------- more rides
func _build_viking() -> void:
	var center := Vector3(0, 0, -42)
	_box(self, Vector3(22, 0.35, 9), center + Vector3(0, 0.18, 0), Color(0.75, 0.62, 0.45))
	_sign("バイキング", center + Vector3(0, 15.5, 0), Color(0.55, 0.35, 0.2))
	for side_z in [-3.6, 3.6]:
		for leg_x in [-7.5, 7.5]:
			var leg := _cylinder(self, 0.35, 13.5, center + Vector3(leg_x / 2.0, 5.6, side_z),
				Color(0.5, 0.38, 0.25))
			leg.rotation.z = atan2(-leg_x, 11.0)
	_cylinder(self, 0.34, 8.4, center + Vector3(0, 11.2, 0), Color(0.5, 0.38, 0.25)).rotation.x = PI / 2.0
	for cap_z in [-4.2, 4.2]:
		_sphere(self, 0.52, center + Vector3(0, 11.2, cap_z), Color(0.85, 0.4, 0.35))
	_viking_ship = Node3D.new()
	_viking_ship.position = center + Vector3(0, 11.2, 0)
	add_child(_viking_ship)
	for arm_x in [-4.5, 4.5]:
		_box(_viking_ship, Vector3(0.6, 8.6, 0.6), Vector3(arm_x, -4.2, -2.6), Color(0.5, 0.38, 0.25))
		_box(_viking_ship, Vector3(0.6, 8.6, 0.6), Vector3(arm_x, -4.2, 2.6), Color(0.5, 0.38, 0.25))
	_box(_viking_ship, Vector3(15, 1.1, 4.6), Vector3(0, -8.6, 0), Color(0.62, 0.42, 0.26))
	_box(_viking_ship, Vector3(15.4, 0.5, 5.0), Vector3(0, -7.95, 0), Color(0.78, 0.55, 0.34))
	for end_x in [-7.6, 7.6]:
		var prow := _box(_viking_ship, Vector3(2.4, 1.6, 3.6), Vector3(end_x, -7.9, 0),
			Color(0.55, 0.36, 0.22))
		prow.rotation.z = 0.55 * signf(end_x)
		_sphere(_viking_ship, 0.55, Vector3(end_x + signf(end_x) * 1.1, -6.9, 0),
			Color(0.9, 0.45, 0.3))
	for row in 5:
		_box(_viking_ship, Vector3(1.1, 0.85, 4.2), Vector3(-4.8 + row * 2.4, -7.5, 0),
			Color(0.85, 0.4, 0.38))
	_cylinder(_viking_ship, 0.14, 5.5, Vector3(0, -5.4, 0), Color(0.5, 0.38, 0.25))
	_box(_viking_ship, Vector3(2.6, 1.7, 0.12), Vector3(0.2, -3.6, 0), Color(0.95, 0.92, 0.85))
	_box(_viking_ship, Vector3(2.6, 0.5, 0.14), Vector3(0.2, -3.6, 0), Color(0.9, 0.35, 0.35))
	for i in 4:
		var npc := _build_character(_viking_ship,
			[Color(0.95, 0.6, 0.5), Color(0.5, 0.75, 0.95), Color(0.98, 0.82, 0.4),
			Color(0.6, 0.88, 0.6)][i], Color(0.35, 0.35, 0.5), false)
		var root: Node3D = npc["root"]
		root.position = Vector3(-3.6 + i * 2.4, -7.35, -1.1 if i % 2 == 0 else 1.1)
		root.rotation.y = PI / 2.0
		(npc["leg_l"] as Node3D).rotation.x = -1.3
		(npc["leg_r"] as Node3D).rotation.x = -1.3


func _build_drop_tower() -> void:
	var center := Vector3(53, 0, -24)
	_cylinder(self, 6.5, 0.35, center + Vector3(0, 0.18, 0), Color(0.85, 0.6, 0.75))
	_sign("フリーフォール", center + Vector3(0, 32.5, 0), Color(0.75, 0.35, 0.65))
	_cylinder(self, 1.15, 29.0, center + Vector3(0, 14.5, 0), Color(0.6, 0.5, 0.78))
	_cylinder(self, 2.6, 1.6, center + Vector3(0, 29.6, 0), Color(0.92, 0.5, 0.7))
	_sphere(self, 0.7, center + Vector3(0, 31.0, 0), Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	for i in 10:
		var a := TAU * float(i) / 10.0
		_sphere(self, 0.24, center + Vector3(cos(a) * 2.55, 28.7, sin(a) * 2.55),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	for i in 7:
		_sphere(self, 0.2, center + Vector3(0, 4.0 + i * 3.6, 1.25),
			Color(1.0, 0.75, 0.5), Vector3.ONE, true)
	_drop_gondola = Node3D.new()
	_drop_gondola.position = center + Vector3(0, _drop_height, 0)
	add_child(_drop_gondola)
	_cylinder(_drop_gondola, 3.1, 0.45, Vector3(0, 0, 0), Color(0.92, 0.5, 0.7))
	_cylinder(_drop_gondola, 3.25, 0.35, Vector3(0, 2.5, 0), Color(0.98, 0.82, 0.4))
	for i in 8:
		var a := TAU * float(i) / 8.0
		var seat := _box(_drop_gondola, Vector3(0.95, 1.15, 0.4),
			Vector3(cos(a) * 2.55, 0.85, sin(a) * 2.55), Color(0.45, 0.55, 0.85))
		seat.rotation.y = -a + PI / 2.0
		_cylinder(_drop_gondola, 0.06, 2.5, Vector3(cos(a) * 3.05, 1.25, sin(a) * 3.05),
			Color(0.55, 0.55, 0.6))


func _build_planes() -> void:
	var center := Vector3(50, 0, 6)
	_cylinder(self, 8.6, 0.3, center + Vector3(0, 0.15, 0), Color(0.7, 0.85, 0.95))
	_sign("スカイプレーン", center + Vector3(0, 12.5, 0), Color(0.3, 0.55, 0.9))
	_cylinder(self, 0.6, 7.5, center + Vector3(0, 3.75, 0), Color(0.55, 0.65, 0.85))
	_sphere(self, 1.0, center + Vector3(0, 7.9, 0), Color(0.98, 0.82, 0.35), Vector3.ONE, true)
	_plane_rotor = Node3D.new()
	_plane_rotor.position = center + Vector3(0, 7.2, 0)
	add_child(_plane_rotor)
	var plane_colors := [Color(0.92, 0.4, 0.4), Color(0.45, 0.7, 0.95),
		Color(0.98, 0.82, 0.35), Color(0.55, 0.85, 0.55), Color(0.9, 0.6, 0.9),
		Color(0.98, 0.65, 0.35)]
	for i in 6:
		var a := TAU * float(i) / 6.0
		var arm := _box(_plane_rotor, Vector3(7.2, 0.22, 0.3),
			Vector3(cos(a) * 3.6, 0, sin(a) * 3.6), Color(0.7, 0.75, 0.85))
		arm.rotation.y = -a
		var plane := Node3D.new()
		plane.position = Vector3(cos(a) * 7.2, -0.7, sin(a) * 7.2)
		plane.rotation.y = -a
		_plane_rotor.add_child(plane)
		var fuselage := _cylinder(plane, 0.52, 2.7, Vector3.ZERO, plane_colors[i])
		fuselage.rotation.z = PI / 2.0
		_box(plane, Vector3(0.85, 0.12, 3.1), Vector3(0.15, -0.1, 0), plane_colors[i].lightened(0.2))
		_box(plane, Vector3(0.6, 0.7, 0.12), Vector3(-1.25, 0.42, 0), plane_colors[i])
		_box(plane, Vector3(0.5, 0.1, 1.4), Vector3(-1.3, 0.05, 0), plane_colors[i].lightened(0.2))
		_sphere(plane, 0.42, Vector3(0.25, 0.5, 0), Color(0.75, 0.9, 0.98), Vector3(1.25, 0.75, 0.9))
		var prop := _box(plane, Vector3(0.08, 1.7, 0.22), Vector3(1.45, 0, 0), Color(0.35, 0.3, 0.25))
		prop.rotation.x = 0.6
		_planes.append(plane)


func _build_slide() -> void:
	_sign("ウォータースライダー", Vector3(42, 15.5, 28), Color(0.25, 0.6, 0.9))
	# tower with stairs look
	for px in [-1.8, 1.8]:
		for pz in [-1.8, 1.8]:
			_cylinder(self, 0.22, 11.0, Vector3(42 + px, 5.5, 28 + pz), Color(0.55, 0.65, 0.8))
	_box(self, Vector3(5.2, 0.4, 5.2), Vector3(42, 11.1, 28), Color(0.5, 0.78, 0.95))
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 4.2
	cone.height = 1.8
	cone.material = _mat(Color(0.95, 0.6, 0.35))
	roof.mesh = cone
	roof.position = Vector3(42, 13.6, 28)
	add_child(roof)
	for i in 9:
		_box(self, Vector3(2.2, 0.22, 0.85), Vector3(38.6, 1.1 + i * 1.18, 24.5 + i * 0.42),
			Color(0.85, 0.7, 0.5))
	var points: Array[Vector3] = [
		Vector3(42, 11.3, 28), Vector3(47, 8.6, 33), Vector3(43.5, 5.6, 39),
		Vector3(47, 2.8, 43.5), Vector3(48, 0.7, 47),
	]
	for i in points.size():
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var dir := (next - prev).normalized()
		var handle := minf(points[i].distance_to(prev), points[i].distance_to(next)) * 0.36
		_slide_curve.add_point(points[i], -dir * handle, dir * handle)
	_slide_curve.bake_interval = 0.25
	_slide_length = _slide_curve.get_baked_length()
	var s := 0.0
	while s < _slide_length:
		var pos := _slide_curve.sample_baked(s)
		var ahead := _slide_curve.sample_baked(minf(s + 0.7, _slide_length))
		var tangent := (ahead - pos).normalized()
		var right := tangent.cross(Vector3.UP).normalized()
		if right.length() < 0.1:
			right = Vector3.RIGHT
		var up := right.cross(tangent).normalized()
		var basis := Basis(right, up, -tangent)
		var chute := _box(self, Vector3(1.7, 0.16, 1.35), pos, Color(0.4, 0.75, 0.98))
		chute.transform.basis = basis
		for side in [-0.82, 0.82]:
			var wall := _box(self, Vector3(0.14, 0.55, 1.35), pos + right * side + up * 0.25,
				Color(0.3, 0.62, 0.92))
			wall.transform.basis = basis
		if int(s * 2.0) % 7 == 0 and pos.y > 1.6:
			_cylinder(self, 0.16, pos.y, Vector3(pos.x, pos.y / 2.0, pos.z),
				Color(0.6, 0.68, 0.8))
		s += 1.15
	_splash = CPUParticles3D.new()
	_splash.amount = 130
	_splash.lifetime = 0.9
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.emitting = false
	_splash.direction = Vector3(0, 1, 0)
	_splash.spread = 38.0
	_splash.initial_velocity_min = 4.0
	_splash.initial_velocity_max = 7.5
	_splash.gravity = Vector3(0, -10, 0)
	_splash.scale_amount_min = 0.05
	_splash.scale_amount_max = 0.1
	_splash.color = Color(0.8, 0.93, 1.0, 0.9)
	_splash.position = Vector3(48, 0.5, 47)
	add_child(_splash)


func _build_haunted() -> void:
	# facade in the park; the interior is a separate room far north
	var facade := Vector3(34, 0, 46)
	_solid_box(facade + Vector3(0, 3.4, 2.5), Vector3(11, 6.8, 5), Color(0.42, 0.36, 0.52))
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.4
	cone.bottom_radius = 8.2
	cone.height = 3.4
	cone.material = _mat(Color(0.3, 0.26, 0.42))
	roof.mesh = cone
	roof.position = facade + Vector3(0, 8.5, 2.5)
	add_child(roof)
	_box(self, Vector3(2.2, 3.6, 0.3), facade + Vector3(0, 1.8, -0.1), Color(0.22, 0.18, 0.3))
	for wx in [-3.4, 3.4]:
		_box(self, Vector3(1.5, 1.9, 0.18), facade + Vector3(wx, 4.2, -0.05),
			Color(1.0, 0.78, 0.4), true)
	_sign("お化け屋敷", facade + Vector3(0, 7.6, -0.6), Color(0.55, 0.45, 0.85))
	_balloons(facade + Vector3(-6.4, 0, -1.5))
	# interior room far away and hidden until the player goes in
	var root := Node3D.new()
	add_child(root)
	_haunted_room = root
	root.visible = false
	var room := Vector3(0, 0, -420)
	_solid_box(room + Vector3(0, -0.15, 0), Vector3(24, 0.3, 20), Color(0.32, 0.27, 0.4), root)
	_box(root, Vector3(24, 0.3, 20), room + Vector3(0, 7.2, 0), Color(0.24, 0.2, 0.32))
	_solid_box(room + Vector3(0, 3.5, -10), Vector3(24, 7, 0.6), Color(0.36, 0.3, 0.46), root)
	_solid_box(room + Vector3(0, 3.5, 10), Vector3(24, 7, 0.6), Color(0.36, 0.3, 0.46), root)
	_solid_box(room + Vector3(-12, 3.5, 0), Vector3(0.6, 7, 20), Color(0.36, 0.3, 0.46), root)
	_solid_box(room + Vector3(12, 3.5, 0), Vector3(0.6, 7, 20), Color(0.36, 0.3, 0.46), root)
	# S-route: partition walls with gaps on alternating sides, exit at the far end
	_solid_box(room + Vector3(-5, 3.5, 2), Vector3(14, 7, 0.6), Color(0.4, 0.34, 0.52), root)
	_solid_box(room + Vector3(5, 3.5, -4), Vector3(14, 7, 0.6), Color(0.4, 0.34, 0.52), root)
	_sign("でぐち →", room + Vector3(8, 4.6, -9.4), Color(0.8, 0.9, 0.7), root)
	_box(root, Vector3(2.2, 3.6, 0.3), room + Vector3(8, 1.8, -9.6), Color(0.5, 0.75, 0.55), true)
	_sign("こっち →", room + Vector3(6, 3.4, 1.4), Color(0.85, 0.8, 0.95), root)
	_sign("← こっち", room + Vector3(-6, 3.4, -4.6), Color(0.85, 0.8, 0.95), root)
	# coffins, pumpkins, portraits, cobwebs
	for i in 4:
		var coffin := _box(root, Vector3(1.3, 0.7, 2.7),
			room + Vector3(-8.5 + i * 1.9, 0.35, -7.5), Color(0.4, 0.3, 0.22))
		coffin.rotation.y = 0.12 * (i - 1)
		_box(root, Vector3(1.0, 0.18, 2.2), room + Vector3(-8.5 + i * 1.9, 0.78, -7.5),
			Color(0.5, 0.38, 0.27))
	for i in 5:
		var pumpkin_pos := room + Vector3(-9.0 + i * 4.5, 0.45, 7.8)
		_sphere(root, 0.55, pumpkin_pos, Color(0.95, 0.55, 0.2), Vector3(1, 0.85, 1), true)
		_sphere(root, 0.13, pumpkin_pos + Vector3(-0.2, 0.12, -0.48), Color(0.15, 0.1, 0.08))
		_sphere(root, 0.13, pumpkin_pos + Vector3(0.2, 0.12, -0.48), Color(0.15, 0.1, 0.08))
	for i in 3:
		_box(root, Vector3(2.0, 2.6, 0.16), room + Vector3(-6.0 + i * 6.0, 3.9, -9.6),
			Color(0.55, 0.42, 0.25))
		_box(root, Vector3(1.6, 2.2, 0.18), room + Vector3(-6.0 + i * 6.0, 3.9, -9.58),
			Color(0.65, 0.7, 0.8))
		_sphere(root, 0.42, room + Vector3(-6.0 + i * 6.0, 4.35, -9.45), Color(0.92, 0.88, 0.8))
	for i in 4:
		var web := _box(root, Vector3(3.2, 3.2, 0.04),
			room + Vector3(-10.5 + (i % 2) * 21.0, 5.6, -8.5 + (i / 2) * 17.0),
			Color(1, 1, 1, 0.28))
		web.rotation.z = 0.6
	for i in 5:
		var ghost := Node3D.new()
		ghost.position = room + Vector3(-7.0 + i * 3.5, 2.6 + (i % 3) * 0.7, -4.0 + (i % 2) * 6.0)
		root.add_child(ghost)
		_sphere(ghost, 0.62, Vector3(0, 0.45, 0), Color(0.96, 0.97, 1.0, 0.92), Vector3(1, 1.1, 1), true)
		_cylinder(ghost, 0.62, 1.15, Vector3(0, -0.45, 0), Color(0.96, 0.97, 1.0, 0.88), 0.3, true)
		_sphere(ghost, 0.11, Vector3(-0.22, 0.58, 0.55), Color(0.12, 0.12, 0.2))
		_sphere(ghost, 0.11, Vector3(0.22, 0.58, 0.55), Color(0.12, 0.12, 0.2))
		_sphere(ghost, 0.14, Vector3(0, 0.22, 0.58), Color(0.12, 0.12, 0.2), Vector3(0.8, 1.25, 0.5))
		ghost.set_meta("base", ghost.position)
		_ghosts.append(ghost)


# ---------------------------------------------------------------- Nasu-style rides
func _build_frog() -> void:
	var center := Vector3(-50, 0, 30)
	_cylinder(self, 5.6, 0.3, center + Vector3(0, 0.15, 0), Color(0.75, 0.9, 0.65))
	_sign("フロッグホッパー", center + Vector3(0, 13.2, 0), Color(0.35, 0.7, 0.35))
	_box(self, Vector3(1.6, 10.5, 1.6), center + Vector3(0, 5.25, -1.2), Color(0.98, 0.82, 0.35))
	_box(self, Vector3(1.7, 10.5, 0.5), center + Vector3(0, 5.25, -0.25), Color(0.45, 0.7, 0.95))
	# frog statue on top
	var frog := Node3D.new()
	frog.position = center + Vector3(0, 11.1, -0.6)
	add_child(frog)
	_sphere(frog, 1.25, Vector3.ZERO, Color(0.45, 0.82, 0.42), Vector3(1.15, 0.9, 1.0))
	_sphere(frog, 0.85, Vector3(0, -0.35, 0.75), Color(0.9, 0.96, 0.8), Vector3(1.0, 0.75, 0.6))
	for ex in [-0.62, 0.62]:
		_sphere(frog, 0.34, Vector3(ex, 0.95, 0.55), Color(0.45, 0.82, 0.42))
		_sphere(frog, 0.2, Vector3(ex, 1.02, 0.8), Color(1, 1, 1))
		_sphere(frog, 0.1, Vector3(ex, 1.02, 0.98), Color(0.12, 0.12, 0.16))
	_frog_gondola = Node3D.new()
	_frog_gondola.position = center + Vector3(0, _frog_height, 0.9)
	add_child(_frog_gondola)
	_box(_frog_gondola, Vector3(4.6, 0.4, 1.7), Vector3(0, 0, 0), Color(0.45, 0.7, 0.95))
	_box(_frog_gondola, Vector3(4.6, 1.15, 0.35), Vector3(0, 0.75, -0.7), Color(0.98, 0.82, 0.35))
	_cylinder(_frog_gondola, 0.09, 4.3, Vector3(0, 0.95, 0.62), Color(0.4, 0.75, 0.4)).rotation.z = PI / 2.0
	for i in 4:
		_sphere(_frog_gondola, 0.3, Vector3(-1.65 + i * 1.1, 0.42, 0.88),
			Color(0.5, 0.85, 0.45), Vector3(1.1, 0.85, 0.55))


func _build_parabo() -> void:
	var center := Vector3(17, 0, -43)
	_cylinder(self, 8.2, 0.3, center + Vector3(0, 0.15, 0), Color(0.92, 0.75, 0.85))
	_sign("パラボ！", center + Vector3(0, 13.5, 0), Color(0.9, 0.4, 0.65))
	_cylinder(self, 1.0, 3.2, center + Vector3(0, 1.6, 0), Color(0.6, 0.55, 0.75))
	_parabo_tilt = Node3D.new()
	_parabo_tilt.position = center + Vector3(0, 3.4, 0)
	add_child(_parabo_tilt)
	_parabo_disc = Node3D.new()
	_parabo_tilt.add_child(_parabo_disc)
	_cylinder(_parabo_disc, 6.4, 0.45, Vector3.ZERO, Color(0.95, 0.55, 0.75))
	_cylinder(_parabo_disc, 1.5, 1.1, Vector3(0, 0.7, 0), Color(0.98, 0.85, 0.4))
	_sphere(_parabo_disc, 0.65, Vector3(0, 1.65, 0), Color(1.0, 0.9, 0.55), Vector3.ONE, true)
	var seat_colors := [Color(0.92, 0.45, 0.45), Color(0.45, 0.7, 0.95),
		Color(0.98, 0.85, 0.4), Color(0.55, 0.85, 0.55)]
	for i in 12:
		var a := TAU * float(i) / 12.0
		var seat := _box(_parabo_disc, Vector3(1.05, 1.15, 0.45),
			Vector3(cos(a) * 5.55, 0.8, sin(a) * 5.55), seat_colors[i % 4])
		seat.rotation.y = -a + PI / 2.0
		_sphere(_parabo_disc, 0.2, Vector3(cos(a) * 6.35, 0.45, sin(a) * 6.35),
			Color(1.0, 0.9, 0.55), Vector3.ONE, true)


func _build_river() -> void:
	var center := Vector3(-50, 0, -8)
	_sign("リバーアドベンチャー", center + Vector3(0, 9.5, 0), Color(0.3, 0.6, 0.9))
	# oval channel: water ring segments with rocky banks
	for i in 36:
		var a := TAU * float(i) / 36.0
		var pos := center + Vector3(cos(a) * 6.4, 0.32, sin(a) * 10.5)
		var seg := _box(self, Vector3(3.4, 0.5, 2.5), pos, Color(0.35, 0.72, 0.95))
		seg.rotation.y = -a
		if i % 3 == 0:
			_sphere(self, _rng.randf_range(0.55, 0.95),
				center + Vector3(cos(a) * 8.6, 0.45, sin(a) * 12.6),
				Color(0.55, 0.58, 0.62), Vector3(1.15, 0.8, 1.0))
			_sphere(self, _rng.randf_range(0.45, 0.75),
				center + Vector3(cos(a) * 4.1, 0.4, sin(a) * 8.2),
				Color(0.62, 0.65, 0.68), Vector3(1.1, 0.75, 1.0))
	_cylinder(self, 4.3, 0.35, center + Vector3(0, 0.18, 0), Color(0.5, 0.78, 0.5))
	_sphere(self, 1.15, center + Vector3(0, 0.75, -3), Color(0.42, 0.74, 0.42))
	_sphere(self, 0.9, center + Vector3(-1.5, 0.6, 4), Color(0.48, 0.8, 0.46))
	# waterfall arch over the north end
	for px in [-3.2, 3.2]:
		_sphere(self, 1.5, center + Vector3(px, 1.4, -10.5), Color(0.52, 0.55, 0.6),
			Vector3(1.0, 1.5, 1.0))
	_box(self, Vector3(8.2, 1.1, 2.2), center + Vector3(0, 3.9, -10.5), Color(0.58, 0.6, 0.64))
	var falls := _box(self, Vector3(4.6, 3.6, 0.35), center + Vector3(0, 1.9, -10.5),
		Color(0.75, 0.9, 1.0, 0.75), true)
	falls.rotation.x = 0.06
	_river_splash = CPUParticles3D.new()
	_river_splash.amount = 90
	_river_splash.lifetime = 0.8
	_river_splash.emitting = true
	_river_splash.direction = Vector3(0, 1, 0)
	_river_splash.spread = 42.0
	_river_splash.initial_velocity_min = 2.5
	_river_splash.initial_velocity_max = 5.0
	_river_splash.gravity = Vector3(0, -9, 0)
	_river_splash.scale_amount_min = 0.05
	_river_splash.scale_amount_max = 0.1
	_river_splash.color = Color(0.85, 0.95, 1.0, 0.9)
	_river_splash.position = center + Vector3(0, 0.6, -10.5)
	add_child(_river_splash)
	# round raft
	_raft = Node3D.new()
	add_child(_raft)
	_cylinder(_raft, 1.85, 0.65, Vector3(0, 0.35, 0), Color(0.95, 0.62, 0.3))
	_cylinder(_raft, 1.55, 0.3, Vector3(0, 0.72, 0), Color(0.6, 0.45, 0.32))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var seat := _box(_raft, Vector3(0.8, 0.75, 0.35),
			Vector3(cos(a) * 1.25, 0.95, sin(a) * 1.25), Color(0.9, 0.4, 0.38))
		seat.rotation.y = -a + PI / 2.0
	_update_raft()


func _update_raft() -> void:
	var center := Vector3(-50, 0, -8)
	_raft.position = center + Vector3(cos(_raft_angle) * 6.4,
		0.45 + sin(_elapsed * 2.6) * 0.09, sin(_raft_angle) * 10.5)
	_raft.rotation.y = _elapsed * 0.55
	_raft.rotation.x = sin(_elapsed * 2.2) * 0.05
	_raft.rotation.z = cos(_elapsed * 1.9) * 0.05


func _make_dino(pos: Vector3, body_color: Color, scale_factor: float, yaw: float) -> void:
	var dino := Node3D.new()
	dino.position = pos
	dino.rotation.y = yaw
	dino.scale = Vector3.ONE * scale_factor
	add_child(dino)
	_sphere(dino, 1.35, Vector3(0, 1.9, 0), body_color, Vector3(1.55, 1.0, 0.95))
	for lx in [-1.05, 1.05]:
		for lz in [-0.62, 0.62]:
			_cylinder(dino, 0.34, 1.7, Vector3(lx, 0.85, lz), body_color.darkened(0.08))
	var tail := _cylinder(dino, 0.16, 3.4, Vector3(-3.1, 2.15, 0), body_color, 0.55)
	tail.rotation.z = 1.25
	var neck := Node3D.new()
	neck.position = Vector3(1.75, 2.55, 0)
	dino.add_child(neck)
	var neck_mesh := _cylinder(neck, 0.42, 2.3, Vector3(0.65, 0.95, 0), body_color, 0.55)
	neck_mesh.rotation.z = -0.62
	_sphere(neck, 0.62, Vector3(1.55, 1.95, 0), body_color, Vector3(1.45, 0.85, 0.8))
	_box(neck, Vector3(0.95, 0.22, 0.55), Vector3(2.15, 1.68, 0), body_color.darkened(0.12))
	for ez in [-0.42, 0.42]:
		_sphere(neck, 0.11, Vector3(1.75, 2.18, ez), Color(0.1, 0.1, 0.12))
	for i in 5:
		_sphere(dino, 0.3, Vector3(-1.5 + i * 0.75, 3.12 - absf(i - 2) * 0.16, 0),
			body_color.lightened(0.22), Vector3(0.7, 1.15, 0.35))
	_dino_heads.append(neck)


func _build_dino() -> void:
	var center := Vector3(2, 0, -24)
	_sign("ディノワールド", center + Vector3(0, 10.5, -8.5), Color(0.45, 0.68, 0.35))
	for i in 40:
		var a := TAU * float(i) / 40.0
		var pos := center + Vector3(cos(a) * 13.5, 0.12, sin(a) * 7.0)
		var seg := _box(self, Vector3(2.6, 0.22, 1.7), pos, Color(0.72, 0.6, 0.45))
		seg.rotation.y = -a
	_make_dino(center + Vector3(-4, 0, 0), Color(0.5, 0.75, 0.45), 1.05, 0.5)
	_make_dino(center + Vector3(5.5, 0, -1), Color(0.85, 0.62, 0.4), 0.8, -2.4)
	_make_dino(center + Vector3(-9, 0, -11.5), Color(0.55, 0.68, 0.85), 1.25, 1.1)
	_make_dino(center + Vector3(11, 0, 10.5), Color(0.8, 0.55, 0.7), 0.65, -0.8)
	_tree(center + Vector3(-1, 0, 2.5))
	_tree(center + Vector3(8.5, 0, 3.5))
	_jeep = Node3D.new()
	add_child(_jeep)
	_box(_jeep, Vector3(1.9, 0.65, 3.1), Vector3(0, 0.62, 0), Color(0.55, 0.68, 0.4))
	_box(_jeep, Vector3(1.75, 0.55, 1.15), Vector3(0, 1.05, -0.95), Color(0.48, 0.6, 0.36))
	_box(_jeep, Vector3(1.7, 0.75, 0.16), Vector3(0, 1.35, -0.42), Color(0.75, 0.9, 0.98))
	_box(_jeep, Vector3(1.8, 0.5, 0.9), Vector3(0, 1.0, 0.95), Color(0.85, 0.7, 0.45))
	for wx in [-0.95, 0.95]:
		for wz in [-1.05, 1.05]:
			var wheel := _cylinder(_jeep, 0.42, 0.3, Vector3(wx, 0.42, wz), Color(0.18, 0.18, 0.2))
			wheel.rotation.z = PI / 2.0
	_update_jeep()


func _update_jeep() -> void:
	var center := Vector3(2, 0, -24)
	var pos := center + Vector3(cos(_jeep_angle) * 13.5, 0.22, sin(_jeep_angle) * 7.0)
	var ahead := center + Vector3(cos(_jeep_angle + 0.08) * 13.5, 0.22,
		sin(_jeep_angle + 0.08) * 7.0)
	_jeep.position = pos
	_jeep.rotation.y = atan2(ahead.x - pos.x, ahead.z - pos.z)


func _build_maze() -> void:
	var origin := Vector3(-24, 0, 41)
	_sign("ぐるり森めいろ", origin + Vector3(8, 6.2, 13.5), Color(0.35, 0.65, 0.38))
	_box(self, Vector3(17.5, 0.18, 14.5), origin + Vector3(8, 0.09, 6.5), Color(0.88, 0.8, 0.62))
	var hedge := Color(0.32, 0.62, 0.34)
	# hedge walls on a 4m grid; gaps form the route
	var walls := [
		[0, 0, 16, 0], [0, 13, 5, 13], [7, 13, 16, 13],
		[0, 0, 0, 13], [16, 0, 16, 13],
		[0, 4, 12, 4], [4, 8, 16, 8],
		[12, 8, 12, 13], [4, 0, 4, 2.0],
	]
	for wall in walls:
		var x1: float = wall[0]
		var z1: float = wall[1]
		var x2: float = wall[2]
		var z2: float = wall[3]
		var size := Vector3(absf(x2 - x1) + 0.7, 2.3, absf(z2 - z1) + 0.7)
		_solid_box(origin + Vector3((x1 + x2) / 2.0, 1.15, (z1 + z2) / 2.0), size, hedge)
	for orb_pos in [Vector3(2, 1.1, 11), Vector3(14, 1.1, 6), Vector3(2, 1.1, 2)]:
		var orb := Node3D.new()
		orb.position = origin + orb_pos
		add_child(orb)
		_sphere(orb, 0.42, Vector3.ZERO, Color(1.0, 0.85, 0.35), Vector3.ONE, true)
		_sphere(orb, 0.2, Vector3(0, 0.62, 0), Color(1.0, 0.95, 0.7), Vector3.ONE, true)
		orb.set_meta("base_y", orb.position.y)
		_maze_orbs.append(orb)
	_balloons(origin + Vector3(8, 0, 14.5))


func _build_escape_maze() -> void:
	# A proper escape maze in the south-west corner: enter on the east side,
	# find three golden keys in dead ends, and the exit gate (also east, but
	# at the north end) opens. 7x7 cells on a 2m grid; the clear corridor
	# width is 2.0 - 0.55 = 1.45m, comfortably wider than the 0.72m capsule.
	var origin := Vector3(-60, 0, 45)
	var cfg := ConfigFile.new()
	if cfg.load("user://park_escape.cfg") == OK:
		_escape_best = float(cfg.get_value("escape", "best", 0.0))
	# checkerboard floor
	for cx in 7:
		for cz in 7:
			_box(self, Vector3(1.94, 0.12, 1.94),
				origin + Vector3(cx * 2.0 + 1.0, 0.06, cz * 2.0 + 1.0),
				Color(0.96, 0.9, 0.76) if (cx + cz) % 2 == 0 else Color(0.72, 0.86, 0.82))
	# passages between cells; every other grid line is a wall
	var passage_list := [
		[0, 0, 1, 0], [1, 0, 2, 0], [3, 0, 4, 0], [4, 0, 5, 0], [5, 0, 6, 0],
		[2, 1, 3, 1], [3, 1, 4, 1], [4, 1, 5, 1],
		[0, 2, 1, 2], [2, 2, 3, 2], [4, 2, 5, 2],
		[0, 3, 1, 3], [1, 3, 2, 3], [3, 3, 4, 3], [5, 3, 6, 3],
		[0, 4, 1, 4], [2, 4, 3, 4], [4, 4, 5, 4],
		[1, 5, 2, 5], [3, 5, 4, 5], [5, 5, 6, 5],
		[1, 6, 2, 6], [2, 6, 3, 6], [3, 6, 4, 6], [5, 6, 6, 6],
		[0, 0, 0, 1], [2, 0, 2, 1], [3, 0, 3, 1], [6, 0, 6, 1],
		[0, 1, 0, 2], [1, 1, 1, 2], [4, 1, 4, 2], [5, 1, 5, 2],
		[1, 2, 1, 3], [3, 2, 3, 3], [5, 2, 5, 3], [6, 2, 6, 3],
		[2, 3, 2, 4], [4, 3, 4, 4], [6, 3, 6, 4],
		[1, 4, 1, 5], [3, 4, 3, 5], [5, 4, 5, 5], [6, 4, 6, 5],
		[0, 4, 0, 5], [0, 5, 0, 6], [2, 5, 2, 6], [4, 5, 4, 6], [5, 5, 5, 6],
	]
	var passages := {}
	for pa in passage_list:
		passages["%d,%d-%d,%d" % [pa[0], pa[1], pa[2], pa[3]]] = true
		passages["%d,%d-%d,%d" % [pa[2], pa[3], pa[0], pa[1]]] = true
	var wall_colors := [Color(0.82, 0.5, 0.38), Color(0.9, 0.76, 0.56)]
	for gx in 8:
		for cz in 7:
			var blocked := gx == 0 or gx == 7 or not passages.has("%d,%d-%d,%d" % [gx - 1, cz, gx, cz])
			if gx == 7 and (cz == 1 or cz == 5):
				blocked = false  # exit (north) and entrance (south) openings
			if blocked:
				var pos := origin + Vector3(gx * 2.0, 1.9, cz * 2.0 + 1.0)
				_solid_box(pos, Vector3(0.55, 3.8, 2.55), wall_colors[(gx + cz) % 2])
				_box(self, Vector3(0.72, 0.28, 2.62), pos + Vector3(0, 2.02, 0), Color(0.25, 0.62, 0.6))
	for gz in 8:
		for cx in 7:
			var blocked := gz == 0 or gz == 7 or not passages.has("%d,%d-%d,%d" % [cx, gz - 1, cx, gz])
			if blocked:
				var pos := origin + Vector3(cx * 2.0 + 1.0, 1.9, gz * 2.0)
				_solid_box(pos, Vector3(2.55, 3.8, 0.55), wall_colors[(cx + gz) % 2])
				_box(self, Vector3(2.62, 0.28, 0.72), pos + Vector3(0, 2.02, 0), Color(0.25, 0.62, 0.6))
	# corner towers with cone roofs
	for corner in [Vector3(-60, 0, 45), Vector3(-60, 0, 59), Vector3(-46, 0, 45), Vector3(-46, 0, 59)]:
		_cylinder(self, 1.05, 5.0, corner + Vector3(0, 2.5, 0), Color(0.78, 0.46, 0.36))
		var roof := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.15
		cone.bottom_radius = 1.45
		cone.height = 1.7
		cone.material = _mat(Color(0.25, 0.62, 0.6))
		roof.mesh = cone
		roof.position = corner + Vector3(0, 5.85, 0)
		add_child(roof)
		_sphere(self, 0.24, corner + Vector3(0, 6.85, 0), Color(1.0, 0.85, 0.35), Vector3.ONE, true)
	# entrance and exit arches on the east side, facing the branch path
	for arch_z in [56.0, 48.0]:
		for pz in [arch_z - 1.25, arch_z + 1.25]:
			_cylinder(self, 0.22, 4.6, Vector3(-45.7, 2.3, pz), Color(0.25, 0.62, 0.6))
			_sphere(self, 0.3, Vector3(-45.7, 4.75, pz), Color(1.0, 0.85, 0.35), Vector3.ONE, true)
		_box(self, Vector3(0.45, 0.5, 3.1), Vector3(-45.7, 4.55, arch_z), Color(0.98, 0.8, 0.3))
	_sign("脱出迷路", Vector3(-45.4, 6.3, 52), Color(0.85, 0.42, 0.18))
	_sign("入口", Vector3(-45.2, 5.35, 56), Color(0.2, 0.55, 0.3))
	_sign("出口", Vector3(-45.2, 5.35, 48), Color(0.85, 0.3, 0.25))
	_sign("でぐち", Vector3(-47.2, 4.5, 48), Color(0.85, 0.3, 0.25))
	_balloons(Vector3(-44.2, 0, 59))
	# exit gate: barred door in the exit opening; slides into the floor
	# once all three keys are collected
	_escape_gate = _solid_box(Vector3(-46, 1.9, 48), Vector3(0.35, 3.8, 1.9), Color(0.45, 0.32, 0.2))
	for bz in [-0.6, 0.0, 0.6]:
		_box(_escape_gate, Vector3(0.16, 3.5, 0.16), Vector3(0.24, 0, bz), Color(1.0, 0.82, 0.3), true)
	for by in [-1.2, 0.0, 1.2]:
		_box(_escape_gate, Vector3(0.16, 0.18, 1.8), Vector3(0.24, by, 0), Color(1.0, 0.82, 0.3), true)
	_sphere(_escape_gate, 0.3, Vector3(0.35, 0, 0), Color(1.0, 0.85, 0.35), Vector3.ONE, true)
	# three golden keys in dead ends: south-east, north-west, south-west
	for key_pos in [Vector3(-47, 1.15, 58), Vector3(-59, 1.15, 46), Vector3(-59, 1.15, 58)]:
		var key := Node3D.new()
		key.position = key_pos
		add_child(key)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.27
		torus.outer_radius = 0.43
		torus.material = _mat(Color(1.0, 0.82, 0.25), true)
		ring.mesh = torus
		ring.rotation.x = PI / 2.0
		ring.position = Vector3(-0.45, 0, 0)
		key.add_child(ring)
		_box(key, Vector3(0.95, 0.16, 0.16), Vector3(0.28, 0, 0), Color(1.0, 0.82, 0.25), true)
		_box(key, Vector3(0.16, 0.42, 0.16), Vector3(0.62, -0.26, 0), Color(1.0, 0.82, 0.25), true)
		_box(key, Vector3(0.16, 0.3, 0.16), Vector3(0.32, -0.2, 0), Color(1.0, 0.82, 0.25), true)
		key.set_meta("base_y", key_pos.y)
		_escape_keys.append(key)


# ---------------------------------------------------------------- coasters
func _build_coasters() -> void:
	# The original coaster in the north-west.
	_build_coaster_track("coaster", "ジェットコースター", Vector3(-18, 0, -31),
		Vector3(-18, 0.6, -29.5), -2.5, [
			Vector3(-18, 1.2, -34), Vector3(-30, 3.0, -37), Vector3(-40, 12.0, -43),
			Vector3(-48, 16.0, -35), Vector3(-48, 5.0, -22), Vector3(-40, 3.0, -12),
			Vector3(-28, 9.5, -10), Vector3(-16, 3.2, -14), Vector3(-6, 8.5, -20),
			Vector3(-2, 3.2, -28), Vector3(-8, 1.5, -33.5), Vector3(-18, 1.2, -34),
		], Vector3(-48, 16, -35), Color(0.85, 0.3, 0.3), Color(0.95, 0.55, 0.15),
		Color(0.9, 0.3, 0.25), 1, 6.0, 34.0, 16.0)
	# Big coaster: a 36m lift hill in the south-east corner, big drops and
	# hills around the east and north edges, then back through the middle
	# of the park above the other attractions. Three-car train.
	_build_coaster_track("big", "ビッグコースター", Vector3(16, 0, 54),
		Vector3(13, 0.6, 51), 2.5, [
			Vector3(16, 1.2, 57), Vector3(30, 6, 58), Vector3(44, 20, 58),
			Vector3(55, 36, 53), Vector3(59, 16, 38), Vector3(59, 4, 22),
			Vector3(59, 20, 2), Vector3(59, 5, -18), Vector3(57, 22, -38),
			Vector3(48, 28, -54), Vector3(34, 10, -57), Vector3(18, 22, -57),
			Vector3(2, 8, -56), Vector3(-14, 16, -53), Vector3(-10, 8, -40),
			Vector3(8, 14, -28), Vector3(16, 6, -10), Vector3(20, 15, 8),
			Vector3(15, 6, 28), Vector3(17, 3, 44), Vector3(16, 1.2, 57),
		], Vector3(55, 36, 53), Color(0.62, 0.35, 0.95), Color(0.55, 0.35, 0.95),
		Color(0.98, 0.82, 0.3), 3, 7.0, 30.0, 26.0)
	# Long coaster: a gentle sightseeing loop right around the outside of
	# the park, station on the south side. Two-car train.
	_build_coaster_track("long", "ロングコースター", Vector3(-38, 0, 58.5),
		Vector3(-38, 0.6, 57), 2.0, [
			Vector3(-38, 1.2, 61), Vector3(-16, 5, 61), Vector3(8, 12, 61),
			Vector3(32, 7, 61), Vector3(52, 11, 58), Vector3(61.5, 7, 38),
			Vector3(61.5, 11, 14), Vector3(61.5, 7, -12), Vector3(61.5, 12, -36),
			Vector3(54, 8, -58), Vector3(32, 12, -61.5), Vector3(8, 8, -61.5),
			Vector3(-18, 12, -61.5), Vector3(-42, 8, -58), Vector3(-61.5, 12, -38),
			Vector3(-62.5, 8, -12), Vector3(-61.5, 12, 14), Vector3(-62.5, 8, 38),
			Vector3(-62.5, 6, 52), Vector3(-54, 4, 61.5), Vector3(-38, 1.2, 61),
		], Vector3(8, 12, 61), Color(0.2, 0.75, 0.72), Color(0.25, 0.75, 0.7),
		Color(0.98, 0.9, 0.55), 2, 6.0, 18.0, 30.0)
	_cart = _coasters["coaster"]["carts"][0]


func _build_coaster_track(kind: String, coaster_name: String, station: Vector3,
		return_pos: Vector3, roof_offset: float, points: Array, lift_top: Vector3,
		rail_color: Color, cart_color: Color, seat_color: Color, car_count: int,
		lift_speed: float, max_speed: float, brake_length: float) -> void:
	_box(self, Vector3(12, 0.5, 7), station + Vector3(0, 0.25, 0), Color(0.96, 0.85, 0.55))
	_sign(coaster_name, station + Vector3(0, 7.4, 0), rail_color)
	for px in [-5.0, 5.0]:
		_cylinder(self, 0.22, 5.2, station + Vector3(px, 2.6, roof_offset), rail_color)
	_box(self, Vector3(12.5, 0.35, 4.6), station + Vector3(0, 5.35, roof_offset), rail_color)
	_balloons(station + Vector3(6.8, 0, 0))
	var curve := Curve3D.new()
	for i in points.size():
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var dir := (next - prev).normalized()
		var handle := minf(points[i].distance_to(prev), points[i].distance_to(next)) * 0.36
		curve.add_point(points[i], -dir * handle, dir * handle)
	curve.bake_interval = 0.25
	var track_length := curve.get_baked_length()
	var coaster := {
		"name": coaster_name, "curve": curve, "length": track_length,
		"lift": curve.get_closest_offset(lift_top),
		"brake": track_length - brake_length,
		"ups": [], "carts": [], "bank": 0.0, "return": return_pos,
		"lift_speed": lift_speed, "max_speed": max_speed,
	}
	_coasters[kind] = coaster
	# parallel-transport up vectors so the cart stays upright on the track
	var ups: Array[Vector3] = []
	var up := Vector3.UP
	var prev_tangent := _coaster_tangent(coaster, 0.0)
	var s := 0.0
	while s <= track_length:
		var tangent := _coaster_tangent(coaster, s)
		if prev_tangent.length() > 0.5 and tangent.length() > 0.5:
			up = (Quaternion(prev_tangent, tangent) * up).normalized()
		up = (up - tangent * up.dot(tangent)).normalized()
		ups.append(up)
		prev_tangent = tangent
		s += 1.0
	coaster["ups"] = ups
	# sleepers, rails and supports
	s = 0.0
	var support_count := 0
	while s < track_length:
		var frame := _coaster_frame(coaster, s)
		var pos: Vector3 = frame["pos"]
		var tangent: Vector3 = frame["tangent"]
		var fup: Vector3 = frame["up"]
		var right: Vector3 = tangent.cross(fup).normalized()
		var basis := Basis(right, fup, -tangent)
		var sleeper := _box(self, Vector3(1.8, 0.12, 0.45), pos - fup * 0.12,
			Color(0.58, 0.44, 0.3))
		sleeper.transform.basis = basis
		for side in [-0.58, 0.58]:
			var rail := _box(self, Vector3(0.1, 0.14, 1.75),
				pos + right * side + fup * 0.02, rail_color)
			rail.transform.basis = basis
		support_count += 1
		if support_count % 8 == 0 and pos.y > 2.2:
			_cylinder(self, 0.22, pos.y, Vector3(pos.x, pos.y / 2.0 - 0.2, pos.z),
				Color(0.55, 0.58, 0.65))
		s += 1.6
	for i in car_count:
		coaster["carts"].append(_build_coaster_cart(cart_color, seat_color, i == 0))
	_place_coaster_carts(coaster, 0.0)


func _build_coaster_cart(cart_color: Color, seat_color: Color, with_rider: bool) -> Node3D:
	var cart := Node3D.new()
	add_child(cart)
	_box(cart, Vector3(1.5, 0.55, 2.3), Vector3(0, 0.42, 0), cart_color)
	_box(cart, Vector3(1.34, 0.5, 0.5), Vector3(0, 0.78, -0.95), seat_color)
	_box(cart, Vector3(1.34, 0.85, 0.32), Vector3(0, 0.85, 0.95), seat_color)
	for wx in [-0.58, 0.58]:
		for wz in [-0.8, 0.8]:
			var wheel := _cylinder(cart, 0.24, 0.14, Vector3(wx, 0.05, wz), Color(0.2, 0.2, 0.24))
			wheel.rotation.z = PI / 2.0
	if with_rider:
		var rider := _build_character(cart, Color(0.2, 0.55, 0.95))
		var rider_root: Node3D = rider["root"]
		rider_root.position = Vector3(0, 0.42, 0.35)
		rider_root.rotation.y = PI
		(rider["leg_l"] as Node3D).rotation.x = -1.35
		(rider["leg_r"] as Node3D).rotation.x = -1.35
	return cart


func _active_coaster() -> Dictionary:
	return _coasters[_coaster_kind]


func _coaster_tangent(coaster: Dictionary, s: float) -> Vector3:
	var curve: Curve3D = coaster["curve"]
	var length: float = coaster["length"]
	var a := curve.sample_baked(clampf(s, 0.0, length))
	var b := curve.sample_baked(clampf(s + 0.6, 0.0, length))
	if a.distance_squared_to(b) < 0.0001:
		b = a
		a = curve.sample_baked(clampf(s - 0.6, 0.0, length))
	return (b - a).normalized()


func _coaster_frame(coaster: Dictionary, s: float) -> Dictionary:
	var curve: Curve3D = coaster["curve"]
	var length: float = coaster["length"]
	var pos := curve.sample_baked(clampf(s, 0.0, length))
	var tangent := _coaster_tangent(coaster, s)
	var ups: Array = coaster["ups"]
	var up := Vector3.UP
	if not ups.is_empty():
		up = ups[clampi(int(round(s)), 0, ups.size() - 1)]
	up = up - tangent * up.dot(tangent)
	if up.length() < 0.05:
		up = Vector3.UP - tangent * tangent.y
	return {"pos": pos, "tangent": tangent, "up": up.normalized()}


func _place_coaster_carts(coaster: Dictionary, s: float) -> Dictionary:
	var length: float = coaster["length"]
	var frame := _coaster_frame(coaster, s)
	var tangent: Vector3 = frame["tangent"]
	var ahead := _coaster_tangent(coaster, minf(s + 7.0, length))
	var bank_target := clampf(tangent.cross(ahead).y * 1.8, -0.45, 0.45)
	coaster["bank"] = lerpf(float(coaster["bank"]), bank_target, 0.06)
	var carts: Array = coaster["carts"]
	for i in carts.size():
		var car_s := fposmod(s - i * 3.4, length)
		var car_frame := _coaster_frame(coaster, car_s)
		var car_tangent: Vector3 = car_frame["tangent"]
		var rolled_up: Vector3 = (car_frame["up"] as Vector3).rotated(
			car_tangent, float(coaster["bank"])).normalized()
		var right := car_tangent.cross(rolled_up).normalized()
		(carts[i] as Node3D).transform = Transform3D(
			Basis(right, rolled_up, -car_tangent),
			(car_frame["pos"] as Vector3) + rolled_up * 0.18)
		if i == 0:
			frame["up"] = rolled_up
	return frame


# ---------------------------------------------------------------- people
func _build_player() -> void:
	_player = CharacterBody3D.new()
	_player.floor_snap_length = 0.45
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
	_player.global_position = Vector3(0, 0.2, 44)
	_flashlight = SpotLight3D.new()
	_flashlight.position = Vector3(0, 1.7, 0)
	_flashlight.rotation_degrees = Vector3(-12, 180, 0)
	_flashlight.spot_range = 16.0
	_flashlight.spot_angle = 42.0
	_flashlight.light_energy = 2.2
	_flashlight.visible = false
	_player.add_child(_flashlight)


const NPC_WAYPOINTS := [
	Vector3(0, 0, 46), Vector3(0, 0, 32), Vector3(-9, 0, 24), Vector3(9, 0, 24),
	Vector3(-20, 0, 18), Vector3(20, 0, 18), Vector3(0, 0, 6), Vector3(0, 0, -14),
	Vector3(-16, 0, -24), Vector3(18, 0, -24), Vector3(28, 0, -4), Vector3(-28, 0, 2),
	Vector3(-9, 0, 12), Vector3(9, 0, 12), Vector3(0, 0, -30),
]


func _build_npcs() -> void:
	var shirts := [Color(0.95, 0.55, 0.5), Color(0.5, 0.75, 0.95), Color(0.98, 0.82, 0.4),
		Color(0.6, 0.88, 0.6), Color(0.88, 0.65, 0.92), Color(0.98, 0.68, 0.42),
		Color(0.55, 0.85, 0.85), Color(0.95, 0.75, 0.8)]
	for i in 16:
		var child := i % 4 == 3
		var parts := _build_character(self, shirts[i % shirts.size()],
			Color(0.35, 0.35, 0.5), i % 3 == 0)
		var root: Node3D = parts["root"]
		root.scale = Vector3.ONE * (0.68 if child else _rng.randf_range(0.92, 1.02))
		var start: Vector3 = NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()]
		root.position = start + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
		if i % 5 == 2:
			_balloons(root.position + Vector3(0.7, 0.4, 0))
		_npcs.append({
			"root": root, "arm_l": parts["arm_l"], "arm_r": parts["arm_r"],
			"leg_l": parts["leg_l"], "leg_r": parts["leg_r"],
			"target": NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()],
			"speed": _rng.randf_range(1.5, 2.4) if child else _rng.randf_range(1.0, 1.7),
			"phase": _rng.randf() * TAU, "wait": 0.0,
			"route": [], "route_index": 0, "exited": false, "boarded": false,
		})


func _animate_npc(npc: Dictionary, delta: float, speed: float) -> void:
	npc["phase"] = float(npc["phase"]) + delta * speed * 3.4
	var swing := sin(float(npc["phase"])) * 0.6
	(npc["arm_l"] as Node3D).rotation.x = swing
	(npc["arm_r"] as Node3D).rotation.x = -swing
	(npc["leg_l"] as Node3D).rotation.x = -swing
	(npc["leg_r"] as Node3D).rotation.x = swing
	(npc["root"] as Node3D).position.y = absf(sin(float(npc["phase"]))) * 0.05


func _update_npcs(delta: float) -> void:
	for npc in _npcs:
		var root := npc["root"] as Node3D
		if _closing or _closed:
			# everyone heads for the entrance gate and goes home
			if bool(npc["exited"]):
				continue
			var route: Array = npc["route"]
			if route.is_empty():
				continue
			var goal: Vector3 = route[int(npc["route_index"])]
			var to_goal := goal - root.position
			to_goal.y = 0
			if to_goal.length() < 0.8:
				npc["route_index"] = int(npc["route_index"]) + 1
				if int(npc["route_index"]) >= route.size():
					# arrived at the station platform; wait there for
					# the train instead of vanishing
					npc["exited"] = true
					root.rotation.y = PI / 2.0
				continue
			var home_dir := to_goal.normalized()
			var home_speed := 4.2
			root.position += home_dir * home_speed * delta
			root.position.y = move_toward(root.position.y, goal.y, delta * 1.2)
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(home_dir.x, home_dir.z), delta * 5.0)
			_animate_npc(npc, delta, home_speed)
			continue
		if float(npc["wait"]) > 0.0:
			npc["wait"] = float(npc["wait"]) - delta
			continue
		var target: Vector3 = npc["target"]
		var to_target := target - root.position
		to_target.y = 0
		if to_target.length() < 1.2:
			npc["target"] = NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()]
			npc["wait"] = _rng.randf_range(0.0, 3.5)
			continue
		var dir := to_target.normalized()
		root.position += dir * float(npc["speed"]) * delta
		root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
		_animate_npc(npc, delta, float(npc["speed"]))


# ---------------------------------------------------------------- HUD / audio
func _hud_label(text: String, size: int, color: Color, rect: Rect2,
		align := HORIZONTAL_ALIGNMENT_LEFT, anchor := 0.0, anchor_top := 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	label.add_theme_constant_override("outline_size", 10)
	label.anchor_left = anchor
	label.anchor_right = anchor
	label.anchor_top = anchor_top
	label.anchor_bottom = anchor_top
	label.offset_left = rect.position.x
	label.offset_top = rect.position.y
	label.offset_right = rect.position.x + rect.size.x
	label.offset_bottom = rect.position.y + rect.size.y
	label.horizontal_alignment = align
	$HUD.add_child(label)
	return label


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	_location_label = _hud_label("ゆうえんち", 42, Color(0.12, 0.22, 0.5),
		Rect2(-450, 10, 900, 58), HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	_prompt_label = _hud_label("", 40, Color(0.85, 0.3, 0.2),
		Rect2(-600, -130, 1200, 58), HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	_controls_label = _hud_label(
		"WASD/左スティック 移動 ・ Space/A ジャンプ ・ E/Y 乗る・降りる ・ C/X 視点 ・ V 写真 ・ B じぶんカメラ ・ K こえ ・ T 時間帯 ・ F 花火 ・ M 音 ・ Esc/Q 閉園",
		22, Color(0.25, 0.3, 0.4), Rect2(-620, -44, 1240, 36),
		HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	_clock_label = _hud_label("🕙 10:00　閉園 22:00", 30, Color(0.12, 0.22, 0.5),
		Rect2(-330, 14, 300, 44), HORIZONTAL_ALIGNMENT_RIGHT, 1.0)
	_photo_flash = ColorRect.new()
	_photo_flash.color = Color(1, 1, 1, 0)
	_photo_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_photo_flash)
	_photo_preview = TextureRect.new()
	_photo_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_photo_preview.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_photo_preview.position = Vector2(-356, -256)
	_photo_preview.size = Vector2(320, 200)
	_photo_preview.visible = false
	_photo_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_photo_preview)
	# Real-camera inset on its own layer, so photos (which hide the HUD)
	# still include your face in the corner.
	_webcam_layer = CanvasLayer.new()
	_webcam_layer.layer = 2
	_webcam_layer.visible = false
	add_child(_webcam_layer)
	var frame := ColorRect.new()
	frame.color = Color(0.1, 0.1, 0.15, 0.9)
	frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	frame.position = Vector2(16, -252)
	frame.size = Vector2(336, 236)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_webcam_layer.add_child(frame)
	_webcam_view = TextureRect.new()
	_webcam_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_webcam_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_webcam_view.flip_h = true
	_webcam_view.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_webcam_view.position = Vector2(24, -244)
	_webcam_view.size = Vector2(320, 200)
	_webcam_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_webcam_layer.add_child(_webcam_view)
	_webcam_caption = Label.new()
	_webcam_caption.text = "じぶんカメラ（Bでオフ）"
	_webcam_caption.add_theme_font_size_override("font_size", 20)
	_webcam_caption.add_theme_color_override("font_color", Color.WHITE)
	_webcam_caption.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_webcam_caption.position = Vector2(24, -42)
	_webcam_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_webcam_layer.add_child(_webcam_caption)
	# Voice meter (top-left), shown while the mic is on. On the HUD layer
	# so it stays out of photos.
	_mic_label = Label.new()
	_mic_label.text = "こえマイク（Kでオフ）"
	_mic_label.add_theme_font_size_override("font_size", 20)
	_mic_label.add_theme_color_override("font_color", Color(0.12, 0.22, 0.5))
	_mic_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	_mic_label.add_theme_constant_override("outline_size", 8)
	_mic_label.position = Vector2(24, 14)
	_mic_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mic_label.visible = false
	hud.add_child(_mic_label)
	_mic_meter_bg = ColorRect.new()
	_mic_meter_bg.color = Color(0.1, 0.1, 0.15, 0.75)
	_mic_meter_bg.position = Vector2(24, 44)
	_mic_meter_bg.size = Vector2(260, 26)
	_mic_meter_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mic_meter_bg.visible = false
	hud.add_child(_mic_meter_bg)
	_mic_meter_fill = ColorRect.new()
	_mic_meter_fill.color = Color(0.35, 0.85, 0.4)
	_mic_meter_fill.position = Vector2(28, 48)
	_mic_meter_fill.size = Vector2(0, 18)
	_mic_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mic_meter_fill.visible = false
	hud.add_child(_mic_meter_fill)


var _prompt_timer := 0.0


func _show_prompt(text: String, seconds := 2.0) -> void:
	_prompt_label.text = text
	_prompt_timer = seconds


func _build_sfx() -> void:
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_sfx_players.append(player)
	_sfx["jump"] = _glide_stream(380.0, 760.0, 0.16, 0.2)
	_sfx["depart"] = _tone_stream([[392.0, 0.12], [523.25, 0.12], [659.25, 0.3]], 0.24)
	_sfx["chime"] = _tone_stream([[1318.5, 0.09], [1760.0, 0.2]], 0.2)
	_sfx["bump"] = _glide_stream(200.0, 90.0, 0.18, 0.32)
	_sfx["boom"] = _noise_stream(0.9, 0.4)
	_sfx["spooky"] = _glide_stream(620.0, 210.0, 0.9, 0.22)
	_sfx["splash"] = _noise_stream(0.7, 0.3)
	_sfx["scream"] = _glide_stream(900.0, 1500.0, 0.5, 0.16)
	_sfx["shutter"] = _noise_stream(0.08, 0.3)
	_sfx["roar"] = _glide_stream(260.0, 105.0, 0.85, 0.3)
	_sfx["boing"] = _glide_stream(300.0, 720.0, 0.22, 0.22)
	_sfx["lock"] = _tone_stream([[880.0, 0.05], [620.0, 0.08]], 0.22)
	_sfx["slide"] = _glide_stream(520.0, 340.0, 0.28, 0.12)
	_sfx["flush"] = _noise_stream(1.4, 0.3)
	_normal_bgm = _music_stream(false)
	_closing_bgm = _music_stream(true)
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.stream = _normal_bgm
	_bgm_player.volume_db = -19.0
	add_child(_bgm_player)
	_bgm_player.play()


func _play_sfx(sfx_name: String, volume_db := -6.0) -> void:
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
	var idx := 0
	for note in notes:
		var freq: float = note[0]
		var count := int(note[1] * SFX_RATE)
		for i in count:
			var lt := float(i) / SFX_RATE
			samples[idx] = sin(TAU * freq * float(idx) / SFX_RATE) * volume * exp(-lt * 6.0)
			idx += 1
	return _wav(samples)


func _glide_stream(from_hz: float, to_hz: float, dur: float, volume: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var count := int(dur * SFX_RATE)
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var ratio := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, ratio) / SFX_RATE
		samples[i] = sin(phase) * volume * sin(PI * ratio)
	return _wav(samples)


func _noise_stream(dur: float, volume: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var count := int(dur * SFX_RATE)
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var level := 0.0
	for i in count:
		level = level * 0.82 + rng.randf_range(-1.0, 1.0) * 0.18
		samples[i] = level * volume * exp(-float(i) / count * 3.5)
	return _wav(samples)


func _music_stream(closing: bool) -> AudioStreamWAV:
	# closing music: a slower, gentler "see you tomorrow" melody
	var beat := 0.68 if closing else 0.42
	var melody := [
		[76, 2], [74, 1], [72, 1], [74, 2], [69, 2],
		[72, 2], [71, 1], [69, 1], [67, 3], [0, 1],
		[76, 2], [74, 1], [72, 1], [74, 2], [77, 2],
		[76, 2], [74, 1], [72, 1], [72, 4], [0, 2],
	] if closing else [
		[72, 1], [76, 1], [79, 1], [76, 1], [81, 1], [79, 1], [76, 1], [72, 1],
		[77, 1], [81, 1], [79, 1], [76, 1], [74, 1], [76, 1], [72, 2],
		[72, 1], [76, 1], [79, 1], [76, 1], [81, 1], [79, 1], [76, 1], [72, 1],
		[74, 1], [79, 1], [76, 1], [74, 1], [72, 3], [0, 1],
	]
	var bass := [48, 43, 45, 43, 41, 43, 48, 43] if closing \
		else [48, 55, 53, 55, 48, 55, 50, 55]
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
			var env := exp(-float(i) / SFX_RATE * 3.2)
			var value := 0.0
			if freq > 0.0:
				value += (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)) * 0.16 * env
			var beat_index := int(t / beat)
			var bass_freq := 440.0 * pow(2.0,
				(float(bass[beat_index % bass.size()]) - 69.0) / 12.0)
			value += sin(TAU * bass_freq * t) * 0.13 * exp(-fmod(t, beat) * 5.0)
			samples[idx] = value
			idx += 1
	var stream := _wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = samples.size()
	return stream


# ---------------------------------------------------------------- input
func _stick_deadzone(v: Vector2) -> Vector2:
	var length := v.length()
	if length < 0.18:
		return Vector2.ZERO
	return v.normalized() * clampf((length - 0.18) / 0.82, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) != 0:
			_cam_yaw -= motion.relative.x * 0.005
			_cam_pitch = clampf(_cam_pitch + motion.relative.y * 0.004, 0.05, 1.15)
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.8, 6.0, 15.0)
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.8, 6.0, 15.0)
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_SPACE:
					_jump_buffer = 0.12
				KEY_C:
					_first_person = not _first_person
					_cam_snap = true
				KEY_T:
					_advance_park_time()
				KEY_ESCAPE, KEY_Q:
					_request_quit()
				KEY_F:
					if _state == "driver":
						if _rail_speed <= 0.1 and _rail_doors_open \
								and _rail_nearest_station() != "":
							_exit_railway()
						else:
							_show_prompt("駅に止まってドアを開けると降りられます", 2.5)
					else:
						_launch_fireworks()
				KEY_V:
					_take_photo()
				KEY_B:
					_toggle_webcam()
				KEY_K:
					_toggle_mic()
				KEY_P:
					_hud_visible = not _hud_visible
					$HUD.visible = _hud_visible
				KEY_M:
					_muted = not _muted
					_bgm_player.stream_paused = _muted
					_show_prompt("音オフ" if _muted else "音オン", 1.2)
				KEY_R:
					if _state == "play":
						_player.global_position = Vector3(0, 0.2, 44)
						_cam_yaw = 0.0
						_cam_snap = true
		elif not key.pressed and key.physical_keycode == KEY_SPACE:
			if _state == "play" and _vy > 4.0:
				_vy = 4.0
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if button.pressed:
			match button.button_index:
				JOY_BUTTON_A:
					_jump_buffer = 0.12
				JOY_BUTTON_X:
					_first_person = not _first_person
					_cam_snap = true
				JOY_BUTTON_LEFT_SHOULDER:
					_advance_park_time()
				JOY_BUTTON_GUIDE:
					_request_quit()
				JOY_BUTTON_RIGHT_SHOULDER:
					_launch_fireworks()
				JOY_BUTTON_BACK:
					_take_photo()
				JOY_BUTTON_START:
					_toggle_mic()
		elif button.button_index == JOY_BUTTON_A:
			if _state == "play" and _vy > 4.0:
				_vy = 4.0



## Voice mic (the speakerphone by the desk): K toggles listening. The
## meter shows how loud the room is; a shout or a clap launches
## fireworks and makes the character hop. The mic bus is muted so the
## voice never comes back out of the speaker (no feedback howl).
func _toggle_mic() -> void:
	if _mic_on:
		_mic_on = false
		if _mic_player != null:
			_mic_player.stop()
		_mic_label.visible = false
		_mic_meter_bg.visible = false
		_mic_meter_fill.visible = false
		_show_prompt("こえマイク オフ", 1.5)
		return
	if _mic_spectrum == null:
		var idx := AudioServer.get_bus_index("Mic")
		if idx == -1:
			idx = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, "Mic")
			AudioServer.add_bus_effect(idx, AudioEffectSpectrumAnalyzer.new())
			AudioServer.set_bus_mute(idx, true)
		_mic_spectrum = AudioServer.get_bus_effect_instance(idx, 0) \
			as AudioEffectSpectrumAnalyzerInstance
		# Prefer the desk speakerphone when it is connected.
		for dev in AudioServer.get_input_device_list():
			if "Jabra" in dev:
				AudioServer.set_input_device(dev)
				break
		_mic_player = AudioStreamPlayer.new()
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = "Mic"
		add_child(_mic_player)
	_mic_player.play()
	_mic_on = true
	_mic_level = 0.0
	_mic_cooldown = 0.0
	_mic_label.visible = true
	_mic_meter_bg.visible = true
	_mic_meter_fill.visible = true
	_show_prompt("こえマイク オン！ 大きな声や手をたたくと花火が上がるよ", 3.5)
	print("MIC_ON ", AudioServer.get_input_device())


func _update_mic(delta: float) -> void:
	_mic_cooldown = maxf(_mic_cooldown - delta, 0.0)
	if not _mic_on or _mic_spectrum == null:
		return
	var magnitude := _mic_spectrum.get_magnitude_for_frequency_range(
		80.0, 4000.0).length()
	var db := linear_to_db(maxf(magnitude, 0.0001))
	var level := clampf((db + 55.0) / 40.0, 0.0, 1.0)
	_mic_react(level, delta)


## Split out so the autotest can drive it without a real microphone.
func _mic_react(level: float, delta: float) -> void:
	_mic_level = maxf(level, _mic_level - delta * 1.8)
	if _mic_meter_fill != null:
		_mic_meter_fill.size.x = 252.0 * _mic_level
		_mic_meter_fill.color = Color(0.35, 0.85, 0.4).lerp(
			Color(0.95, 0.3, 0.25), _mic_level)
	if level > 0.82 and _mic_cooldown <= 0.0:
		_mic_cooldown = 2.5
		_launch_fireworks()
		_show_prompt("わー！ 大きな声で花火が上がった！", 2.5)
		if _state == "play" and _player != null and _player.is_on_floor():
			_vy = maxf(_vy, 6.5)


## Photo camera: hide the HUD for one frame, save the viewport as a PNG
## into the Pictures folder (falling back to user://photos), then flash
## and show a small preview. Works on foot, on rides and first-person.
func _take_photo() -> void:
	if _photo_busy:
		return
	_photo_busy = true
	var hud := $HUD as CanvasLayer
	hud.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	hud.visible = _hud_visible
	_photo_busy = false
	if image == null or image.is_empty():
		_show_prompt("写真が撮れなかった…", 2.0)
		return
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var filename := "yuuenchi_%s.png" % stamp
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	var path := ""
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder.path_join("yuuenchi"))
		path = folder.path_join("yuuenchi").path_join(filename)
		if image.save_png(path) != OK:
			path = ""
	if path == "":
		DirAccess.make_dir_recursive_absolute("user://photos")
		path = "user://photos/" + filename
		if image.save_png(path) != OK:
			_show_prompt("写真を保存できなかった…", 2.0)
			return
	_play_sfx("shutter")
	_photo_flash.color = Color(1, 1, 1, 0.85)
	_photo_preview.texture = ImageTexture.create_from_image(image)
	_photo_preview.visible = true
	_photo_preview_timer = 3.0
	_show_prompt("写真を保存したよ！ %s" % filename, 3.0)
	print("PHOTO_SAVED ", path)



## Real camera in the room (webcam / iPhone Continuity Camera) shown as
## a small inset. Godot's CameraServer supports this on macOS. Pressing
## V then takes a photo with your face in the corner.
func _toggle_webcam() -> void:
	if _webcam_on or _webcam_waiting:
		_webcam_on = false
		_webcam_waiting = false
		_webcam_layer.visible = false
		if _webcam_feed != null:
			_webcam_feed.set_active(false)
		_show_prompt("じぶんカメラ オフ", 1.5)
		return
	_webcam_waiting = true
	CameraServer.set_monitoring_feeds(true)
	_show_prompt("カメラを探してるよ…", 5.0)
	# Feed enumeration is asynchronous: on macOS the list can still be
	# empty 0.6s after monitoring starts, which used to read as
	# "camera not found". Keep listening (camera_feeds_updated /
	# camera_feed_added) and poll for up to ~5 seconds instead.
	for i in 10:
		if not _webcam_waiting or _webcam_on:
			return
		if _start_webcam_feed():
			return
		await get_tree().create_timer(0.5).timeout
	if _webcam_waiting and not _webcam_on:
		_webcam_waiting = false
		_show_prompt("カメラが見つからないよ。Photo Boothで映るかと、システム設定のカメラ許可（Godot）を確認してね", 5.0)
		print("WEBCAM_NOT_FOUND")


func _on_camera_feed_added(_id: int) -> void:
	if _webcam_waiting and not _webcam_on:
		_start_webcam_feed()


func _on_camera_feeds_updated() -> void:
	if _webcam_waiting and not _webcam_on:
		_start_webcam_feed()


func _start_webcam_feed() -> bool:
	if _webcam_on:
		return true
	var feeds := CameraServer.feeds()
	if feeds.is_empty():
		return false
	_webcam_feed = feeds[0]
	_webcam_feed.set_active(true)
	var tex := CameraTexture.new()
	tex.camera_feed_id = _webcam_feed.get_id()
	tex.which_feed = CameraServer.FEED_RGBA_IMAGE
	_webcam_view.texture = tex
	_webcam_caption.text = "じぶんカメラ: %s（Bでオフ）" % _webcam_feed.get_name()
	_webcam_layer.visible = true
	_webcam_on = true
	_webcam_waiting = false
	_show_prompt("じぶんカメラ オン！ Vキーで一緒に写真が撮れるよ", 3.0)
	print("WEBCAM_ON ", _webcam_feed.get_name(),
		" datatype=", _webcam_feed.get_datatype(),
		" formats=", _webcam_feed.get_formats().size())
	return true


func _nearest_attraction() -> Dictionary:
	var p := _player.global_position
	var best: Dictionary = {}
	var best_dist := 999.0
	for attraction in ATTRACTIONS:
		var dist := Vector2(p.x - attraction["pos"].x, p.z - attraction["pos"].z).length()
		if dist < best_dist:
			best_dist = dist
			best = attraction.duplicate()
	best["dist"] = best_dist
	return best


func _nearest_toilet_door() -> Dictionary:
	var p := _player.global_position
	var best: Dictionary = {}
	var best_dist := 2.6
	for door in _toilet_doors:
		var dist := Vector2(p.x - door["pos"].x, p.z - door["pos"].z).length()
		if dist < best_dist:
			best_dist = dist
			best = door
	return best


func _order_restaurant() -> bool:
	if _state != "play":
		return false
	var p := _player.global_position
	# only from the customer side of the counter, inside the restaurant
	if p.x < -50.5 or p.x > -43.5 or p.z < 7.4 or p.z > 10.4:
		return false
	_restaurant_order_index = (_restaurant_order_index + 1) % RESTAURANT_MENU.size()
	_build_restaurant_food(_restaurant_order_index)
	var item: String = RESTAURANT_MENU[_restaurant_order_index]
	if _restaurant_staff_sign != null:
		_restaurant_staff_sign.text = item + " できたよ！"
	_play_sfx("chime")
	_show_prompt("レストラン: %s できたよ！ もう一度E/Yで次のメニュー" % item, 3.0)
	return true


func _set_toilet_door_open(door: Dictionary, open: bool) -> void:
	if bool(door["target_open"]) == open:
		return
	door["target_open"] = open
	_play_sfx("slide", -12.0)


func _set_toilet_door_locked(door: Dictionary, locked: bool) -> void:
	door["locked"] = locked
	_set_toilet_door_open(door, not locked)
	if not locked:
		(door["shape"] as CollisionShape3D).disabled = true
	var lamp := Color(0.95, 0.3, 0.25) if locked else Color(0.3, 0.85, 0.4)
	(door["indicator"] as MeshInstance3D).material_override = _mat(lamp, true)
	(door["sensor"] as MeshInstance3D).material_override = _mat(lamp, true)
	(door["status"] as Label3D).text = "使用中" if locked else "空き"
	(door["status"] as Label3D).modulate = Color(0.95, 0.3, 0.25) if locked \
		else Color(0.25, 0.75, 0.35)
	for auto_button in door.get("auto_buttons", []):
		(auto_button as MeshInstance3D).material_override = _mat(lamp, true)
	_play_sfx("lock")


func _nearest_toilet_flush_button() -> Dictionary:
	var p := _player.global_position
	var best: Dictionary = {}
	var best_dist := 2.4
	for flush in _toilet_flush_buttons:
		var pos: Vector3 = flush["pos"]
		var dist := Vector2(p.x - pos.x, p.z - pos.z).length()
		if dist < best_dist:
			best_dist = dist
			best = flush
	return best


func _press_toilet_flush_button() -> bool:
	if _state != "play":
		return false
	var flush := _nearest_toilet_flush_button()
	if flush.is_empty():
		return false
	flush["timer"] = 2.0
	flush["flush_count"] = int(flush["flush_count"]) + 1
	(flush["button"] as MeshInstance3D).material_override = _mat(
		Color(0.25, 0.95, 0.75), true)
	_play_sfx("flush")
	_show_prompt("%sの自動ボタンで水を流したよ" % flush["name"], 2.5)
	return true


func _update_toilet_flush_buttons(delta: float) -> void:
	for flush in _toilet_flush_buttons:
		if float(flush["timer"]) <= 0.0:
			continue
		flush["timer"] = maxf(0.0, float(flush["timer"]) - delta)
		var water := flush["water"] as Node3D
		water.rotation.y += delta * 14.0
		var pulse := 1.0 + sin(_elapsed * 18.0) * 0.12
		water.scale = Vector3(pulse, 1.0, pulse)
		if float(flush["timer"]) <= 0.0:
			water.scale = Vector3.ONE
			(flush["button"] as MeshInstance3D).material_override = _mat(
				Color(0.35, 0.75, 0.98), true)


func _toggle_toilet_door() -> bool:
	if _state != "play":
		return false
	var door := _nearest_toilet_door()
	if door.is_empty():
		return false
	var inside := _player.global_position.z < 39.5
	if bool(door["locked"]):
		if not inside:
			_play_sfx("bump")
			_show_prompt("%sは使用中だよ" % door["name"], 2.0)
			return true
		# a manual unlock stays unlocked until the player leaves the room,
		# so the automatic lock does not immediately close it again
		door["auto_suppressed"] = true
		_set_toilet_door_locked(door, false)
		_show_prompt("%sのロックを開けたよ" % door["name"], 2.0)
		return true
	if not inside:
		_set_toilet_door_open(door, true)
		_show_prompt("%sの自動ドアが開いたよ" % door["name"], 2.0)
		return true
	if _player.global_position.z > 38.8:
		_show_prompt("ドアから少し離れてね", 1.5)
		return true
	door["auto_suppressed"] = false
	_set_toilet_door_locked(door, true)
	_show_prompt("%sをロックしたよ。ドアに近づくと自動で開くよ" % door["name"], 2.5)
	return true


func _update_toilet_doors(delta: float) -> void:
	var p := _player.global_position if _player != null else Vector3.ZERO
	for door in _toilet_doors:
		# slide the panel sideways; it only blocks the doorway once a
		# locked door has nearly finished closing
		var target_amount := 1.0 if bool(door["target_open"]) else 0.0
		var speed := 2.3 if bool(door["target_open"]) else 1.7
		door["open_amount"] = move_toward(float(door["open_amount"]),
			target_amount, delta * speed)
		var panel := door["panel"] as Node3D
		panel.position.x = lerpf(float(door["closed_x"]), float(door["open_x"]),
			float(door["open_amount"]))
		(door["shape"] as CollisionShape3D).disabled = not bool(door["locked"]) \
			or float(door["open_amount"]) > 0.18
		if _state != "play" or _in_haunted:
			continue
		var door_pos: Vector3 = door["pos"]
		var half_w := float(door["width"]) / 2.0
		var in_room := p.z > 34.3 and p.z < 39.5 \
			and p.x >= float(door["min_x"]) and p.x <= float(door["max_x"])
		var near_outside := p.z >= 39.5 and p.z < 42.3 \
			and absf(p.x - door_pos.x) < half_w + 0.8
		var in_doorway := p.z > 38.5 and p.z < 40.5 \
			and absf(p.x - door_pos.x) < half_w + 0.45
		if bool(door["locked"]):
			if in_room and p.z > 38.8 and absf(p.x - door_pos.x) < half_w + 0.8:
				_set_toilet_door_locked(door, false)
				_show_prompt("%sの自動ドアが開いたよ" % door["name"], 2.0)
			else:
				_set_toilet_door_open(door, false)
			continue
		if not in_room:
			door["auto_suppressed"] = false
			_set_toilet_door_open(door, near_outside or in_doorway)
		elif not bool(door["auto_suppressed"]) and p.z < 38.7 and not in_doorway:
			# far enough inside that the closing panel cannot catch the player
			_set_toilet_door_locked(door, true)
			_show_prompt("%sを自動でロックしたよ。ドアに近づくと開くよ" %
				door["name"], 2.5)
		else:
			# unlocked inside: a manual unlock stays open until the player
			# leaves; otherwise stay open near the doorway and slide shut
			# when the player moves away
			_set_toilet_door_open(door, bool(door["auto_suppressed"]) \
				or in_doorway or p.z > 38.55)


func _board_or_exit() -> void:
	if _closed:
		_reopen_park()
		return
	if _state == "driver":
		_toggle_rail_doors()
		return
	if _state == "rail":
		if _rail_state == "dwell":
			_exit_railway()
		else:
			_show_prompt("電車が走っています。駅に着くまで待ってね", 2.0)
		return
	if _closing:
		if _board_railway():
			return
		_show_prompt("閉園中です。出口の外のゆうえんち駅へどうぞ", 2.0)
		return
	if _board_railway():
		return
	if _escape_active and _player.global_position.x < -45.6 and _player.global_position.x > -60.4 \
			and _player.global_position.z > 44.6 and _player.global_position.z < 59.4:
		_show_prompt("金色のカギ %d/3。3つ集めると出口の門が開くよ" % _escape_collected, 2.5)
		return
	if _in_haunted:
		if _player.global_position.distance_to(Vector3(8, 0, -429)) < 4.0:
			_in_haunted = false
			_haunted_room.visible = false
			_flashlight.visible = false
			_player.global_position = Vector3(34, 0.2, 42)
			_cam_yaw = PI
			_cam_snap = true
			_play_sfx("chime")
			_show_prompt("お化け屋敷から出てきた！", 2.0)
		else:
			_show_prompt("でぐちは奥の緑のドアだよ", 2.0)
		return
	if _state == "ride" or _state == "bumper":
		_finish_ride()
		return
	if _state != "play":
		return
	if _order_restaurant():
		return
	if _press_toilet_flush_button():
		return
	if _toggle_toilet_door():
		return
	var attraction := _nearest_attraction()
	if float(attraction["dist"]) > float(attraction["radius"]):
		return
	match attraction["kind"]:
		"maze":
			_play_sfx("chime")
			_show_prompt("ぐるり森めいろ！ 光るパワーを3つ集めてね", 3.0)
		"escape":
			_start_escape()
		"haunted":
			_in_haunted = true
			_haunted_room.visible = true
			_player.global_position = Vector3(0, 0.2, -413.8)
			_cam_yaw = 0.0
			_cam_snap = true
			_flashlight.visible = true
			_play_sfx("spooky")
			_show_prompt("お化け屋敷… 奥へ進んでね。でぐちは一番奥の緑のドア", 3.5)
		"coaster", "big", "long":
			_start_coaster(attraction["kind"])
		"bumper":
			_state = "bumper"
			_player.visible = false
			_bumper_speed = 0.0
			_cam_snap = true
			_play_sfx("depart")
			_show_prompt("ゴーカート！ WASD/スティックで運転、E/Yで降りる", 3.0)
		_:
			_start_ride(attraction["kind"])


func _format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [total / 60, total % 60]


func _reset_escape() -> void:
	_escape_collected = 0
	_escape_time = 0.0
	_escape_active = false
	for key in _escape_keys:
		key.visible = true
	if _escape_gate:
		_escape_gate.position.y = 1.9


func _start_escape() -> void:
	_reset_escape()
	_escape_active = true
	_player.global_position = Vector3(-47.2, 0.2, 56)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = PI / 2.0
	_cam_snap = true
	_play_sfx("depart")
	var best_text := "（ベスト %s）" % _format_time(_escape_best) if _escape_best > 0.0 else ""
	_show_prompt("脱出迷路スタート！ 金色のカギを3つ集めて出口へ%s" % best_text, 3.5)


func _update_escape(delta: float) -> void:
	var p := _player.global_position
	var inside := _state == "play" and p.x > -60.4 and p.x < -45.6 and p.z > 44.6 and p.z < 59.4
	if inside and not _escape_active:
		_escape_active = true
		if _escape_collected == 0:
			_escape_time = 0.0
		_show_prompt("脱出迷路！ 金色のカギを3つ集めて出口へ", 3.0)
	if _escape_active and inside:
		_escape_time += delta
	for i in _escape_keys.size():
		var key := _escape_keys[i]
		key.position.y = float(key.get_meta("base_y")) + sin(_elapsed * 2.6 + i * 2.1) * 0.16
		key.rotation.y += delta * 2.4
		if key.visible and inside and _escape_active and p.distance_to(key.position) < 1.4:
			key.visible = false
			_escape_collected += 1
			_play_sfx("chime")
			if _escape_collected >= 3:
				_show_prompt("カギが3つそろった！ 出口の門が開いたよ", 3.5)
			else:
				_show_prompt("金色のカギ %d/3" % _escape_collected, 2.0)
	if _escape_gate:
		var gate_target := -2.15 if _escape_collected >= 3 else 1.9  # fully below floor, no lip to trip on
		_escape_gate.position.y = move_toward(_escape_gate.position.y, gate_target, delta * 2.4)
	if not _escape_active or _state != "play":
		return
	if _escape_collected >= 3 and p.x >= -45.6 and p.z > 46.8 and p.z < 49.2:
		# escaped through the exit gate
		var clear_time := _escape_time
		_escape_wins += 1
		var is_best := _escape_best <= 0.0 or clear_time < _escape_best
		if is_best:
			_escape_best = clear_time
			var cfg := ConfigFile.new()
			cfg.set_value("escape", "best", _escape_best)
			cfg.save("user://park_escape.cfg")
		_reset_escape()
		_play_sfx("depart")
		_launch_fireworks()
		_show_prompt("脱出成功！ タイム %s%s" % [_format_time(clear_time),
			"（ベスト更新！）" if is_best else "（ベスト %s）" % _format_time(_escape_best)], 4.0)
	elif not inside and p.x >= -45.6 and p.z > 54.8 and p.z < 57.2:
		# walked back out of the entrance; keep progress, pause the timer
		_escape_active = false
		_show_prompt("入口に戻ったよ。E/Yで最初から、歩いて入れば続きから", 3.0)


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
	match kind:
		"carousel":
			_ride_duration = 16.0
			_ride_return = Vector3(-21.5, 0.2, 18)
			_show_prompt("メリーゴーラウンド！ E/Yでいつでも降りられます", 3.0)
		"teacup":
			_ride_duration = 16.0
			_ride_return = Vector3(21.5, 0.2, 18)
			_show_prompt("ティーカップ！ ぐるぐる回るよ", 3.0)
		"swing":
			_ride_duration = 18.0
			_ride_return = Vector3(34, 0.2, -4.5)
			_show_prompt("ブランコ塔！ だんだん高くなるよ", 3.0)
		"ferris":
			_ride_duration = TAU / 0.32
			var best := 0
			var best_y := 999.0
			for i in _ferris_gondolas.size():
				if _ferris_gondolas[i].position.y < best_y:
					best_y = _ferris_gondolas[i].position.y
					best = i
			_ride_gondola = best
			_ride_return = Vector3(34, 0.6, -33.5)
			_show_prompt("かんらんしゃ！ ゆっくり景色を楽しんでね", 3.0)
		"viking":
			_ride_duration = 18.0
			_ride_return = Vector3(0, 0.2, -35.5)
			_show_prompt("バイキング！ 大きく揺れるよ", 3.0)
		"drop":
			_ride_duration = 14.0
			_ride_return = Vector3(47.5, 0.2, -24)
			_show_prompt("フリーフォール！ 上まで行ったら落ちるよ", 3.0)
		"plane":
			_ride_duration = 16.0
			_ride_return = Vector3(43.5, 0.2, 6)
			_show_prompt("スカイプレーン！ 空を飛ぶよ", 3.0)
		"slide":
			_ride_duration = 30.0
			_slide_s = 0.0
			_slide_v = 3.0
			_ride_return = Vector3(43.5, 0.2, 44)
			_show_prompt("ウォータースライダー！ 池にドボン", 3.0)
		"frog":
			_ride_duration = 14.0
			_ride_return = Vector3(-50, 0.2, 35.5)
			_show_prompt("フロッグホッパー！ ぴょんぴょん跳ねるよ", 3.0)
		"parabo":
			_ride_duration = 16.0
			_ride_return = Vector3(17, 0.2, -35.5)
			_show_prompt("パラボ！ 傾いてぐるぐる回るよ", 3.0)
		"river":
			_ride_duration = 22.0
			_ride_return = Vector3(-43, 0.2, -8)
			_show_prompt("リバーアドベンチャー！ 滝に注意", 3.0)
		"dino":
			_ride_duration = 20.0
			_ride_return = Vector3(2, 0.2, -15.5)
			_play_sfx("roar")
			_show_prompt("ディノワールド！ 恐竜を探検だ", 3.0)
		"train":
			_ride_duration = 34.0
			_ride_return = Vector3(0, 0.2, 44.6)
			_show_prompt("園内汽車、出発！ 園内を一周します", 3.0)


func _finish_ride() -> void:
	var was_bumper := _state == "bumper"
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_player.global_position = Vector3(-32, 0.2, 47.5) if was_bumper else _ride_return
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime")
	_show_prompt("たのしかったね！", 2.0)


func _start_coaster(kind := "coaster") -> void:
	_coaster_kind = kind
	var coaster := _active_coaster()
	_cart = coaster["carts"][0]
	_state = "coaster"
	_coaster_s = 0.0
	_coaster_v = 3.0
	_coaster_max_v = 0.0
	_place_coaster_carts(coaster, 0.0)
	_player.visible = false
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("depart")
	_show_prompt("%s出発！ 全長%dm" % [coaster["name"], int(coaster["length"])], 2.5)


func _finish_coaster() -> void:
	var coaster := _active_coaster()
	_state = "play"
	_player.visible = true
	_player.global_position = coaster["return"]
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime")
	_show_prompt("%s制覇！ 最高速度%dkm/h" % [coaster["name"], int(_coaster_max_v * 3.6)], 3.0)


func _launch_fireworks() -> void:
	for fw in _fireworks:
		fw.restart()
	_play_sfx("boom", -3.0)
	if _day_phase == 0:
		_show_prompt("花火！ 夜（Tキー）だともっときれいだよ", 2.5)


func _set_day_phase(phase: int, quiet := false) -> void:
	_day_phase = phase
	var env := world_env.environment
	env.fog_sky_affect = 0.12
	match phase:
		0:
			env.background_color = Color(0.42, 0.7, 0.95)
			env.fog_light_color = Color(0.7, 0.85, 0.97)
			env.ambient_light_energy = 0.72
			sun.light_color = Color(1, 0.98, 0.94)
			sun.light_energy = 0.95
			sun.rotation = Vector3(-0.9, -0.5, 0)
			_night_stars.visible = false
			if not quiet:
				_show_prompt("昼の遊園地", 1.6)
		1:
			env.background_color = Color(0.98, 0.6, 0.4)
			env.fog_light_color = Color(0.95, 0.65, 0.48)
			env.ambient_light_energy = 0.58
			sun.light_color = Color(1, 0.72, 0.5)
			sun.light_energy = 0.95
			sun.rotation = Vector3(-0.32, -0.9, 0)
			_night_stars.visible = false
			if not quiet:
				_show_prompt("夕方の遊園地", 1.6)
		2:
			env.background_color = Color(0.05, 0.08, 0.2)
			env.fog_light_color = Color(0.08, 0.11, 0.24)
			env.ambient_light_energy = 0.34
			sun.light_color = Color(0.65, 0.75, 1.0)
			sun.light_energy = 0.35
			sun.rotation = Vector3(-1.1, 0.6, 0)
			_night_stars.visible = true
			if not quiet:
				_show_prompt("夜の遊園地。ライトがきれいだね", 1.6)

# ---------------------------------------------------------------- park clock / closing
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()


func _clock_text() -> String:
	var total := int(_park_minutes)
	return "%d:%02d" % [total / 60, total % 60]


func _phase_for_minutes(minutes: float) -> int:
	if minutes >= 1140.0:  # 19:00
		return 2
	if minutes >= 1020.0:  # 17:00
		return 1
	return 0


func _advance_park_time() -> void:
	# T key: jump the park clock to the next part of the day
	if _closed:
		_reopen_park()
		return
	if _closing:
		return
	if _park_minutes < 1020.0:
		_park_minutes = 1020.0
	elif _park_minutes < 1140.0:
		_park_minutes = 1140.0
	elif _park_minutes < 1290.0:
		_park_minutes = 1290.0  # 21:30, closing announcement soon
	else:
		_park_minutes = 1320.0
		_start_closing(false)
		return
	_set_day_phase(_phase_for_minutes(_park_minutes))


func _request_quit() -> void:
	if _closing:
		# pressing Esc/Q (or closing the window) during the 22:00 closing
		# sequence skips the rest and quits, instead of only finishing it
		_closing_quit = true
		_finish_closing()
		return
	if _closed:
		get_tree().quit()
		return
	_start_closing(true)


func _start_closing(quit_after: bool) -> void:
	if _closing or _closed:
		return
	_closing = true
	_closing_quit = quit_after
	_closing_timer = 0.0
	_park_minutes = maxf(_park_minutes, 1320.0)
	# let the player off anything they are riding / out of interiors
	if _state == "ride" or _state == "bumper":
		_finish_ride()
	elif _state == "coaster":
		_finish_coaster()
	if _in_haunted:
		_in_haunted = false
		_haunted_room.visible = false
		_flashlight.visible = false
		_player.global_position = Vector3(34, 0.2, 42)
		_cam_snap = true
	_escape_active = false
	if _rail_state == "dwell":
		_rail_timer = minf(_rail_timer, 2.0)
	_set_day_phase(2, true)
	# switch to the gentle going-home music
	_bgm_player.stream = _closing_bgm
	_bgm_player.volume_db = -17.0
	_bgm_player.stream_paused = _muted
	_bgm_player.play()
	_play_sfx("chime", -4.0)
	_show_prompt("🔔 閉園のお時間です。みなさま、出口へどうぞ", 6.0)
	# send every visitor home: out of the gate to ゆうえんち駅, where
	# they wait on the platform and board the train to town
	for i in _npcs.size():
		var npc := _npcs[i]
		var root := npc["root"] as Node3D
		var lane := -3.0 + float(i % 7)
		var route: Array = []
		if root.position.z < 18.0:
			route.append(Vector3(clampf(root.position.x, -28.0, 28.0), 0, 18))
			route.append(Vector3(lane, 0, 18))
		elif root.position.z < 43.0:
			route.append(Vector3(lane, 0, 32))
		route.append(Vector3(lane, 0, 46))
		route.append(Vector3(lane, 0, 57))
		route.append(Vector3(0, 0, 65))
		route.append(Vector3(3.2, 0.9, 68))
		route.append(Vector3(3.2, 0.9, 68.0 + float(i) * 1.55))
		npc["route"] = route
		npc["route_index"] = 0
		npc["exited"] = false
		npc["boarded"] = false
		npc["wait"] = 0.0
		root.visible = true


func _set_park_lights(fraction_on: float) -> void:
	var lit := int(round(_park_lights.size() * fraction_on))
	for i in _park_lights.size():
		var light := _park_lights[i]
		var color: Color = light.get_meta("light_color")
		light.material_override = _mat(color, true) if i < lit \
			else _mat(color.darkened(0.72), false)


func _update_gate(delta: float) -> void:
	var target := 1.0 if _gate_target_open else 0.0
	_gate_open_amount = move_toward(_gate_open_amount, target, delta * 0.22)
	if _gate_left != null:
		_gate_left.position.x = lerpf(-2.2, -6.9, _gate_open_amount)
		_gate_right.position.x = lerpf(2.2, 6.9, _gate_open_amount)
	for shape in _gate_shapes:
		shape.disabled = _gate_open_amount > 0.25


func _all_visitors_gone() -> bool:
	for npc in _npcs:
		if not bool(npc["exited"]):
			return false
	return true


func _finish_closing() -> void:
	_closing = false
	_closed = true
	_attraction_power = 0.0
	_gate_target_open = false
	_gate_open_amount = 0.0
	_update_gate(0.0)
	_set_park_lights(0.0)
	_fountain.emitting = false
	var env := world_env.environment
	env.ambient_light_energy = 0.08
	sun.light_energy = 0.05
	_closed_sign.visible = true
	if _closing_quit:
		get_tree().quit()
	else:
		_show_prompt("🌙 閉園しました。E/YかTで翌朝10時に開園", 8.0)


func _reopen_park() -> void:
	_closed = false
	_closing = false
	_closing_quit = false
	_closing_timer = 0.0
	_closing_announced.clear()
	_park_minutes = 600.0
	_attraction_power = 1.0
	_gate_target_open = true
	_closed_sign.visible = false
	_set_park_lights(1.0)
	_fountain.emitting = true
	_set_day_phase(0, true)
	_bgm_player.stream = _normal_bgm
	_bgm_player.volume_db = -19.0
	_bgm_player.stream_paused = _muted
	_bgm_player.play()
	for npc in _npcs:
		var root := npc["root"] as Node3D
		var start: Vector3 = NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()]
		root.position = start + Vector3(_rng.randf_range(-2, 2), 0,
			_rng.randf_range(-2, 2))
		root.visible = true
		npc["target"] = NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()]
		npc["route"] = []
		npc["route_index"] = 0
		npc["exited"] = false
		npc["boarded"] = false
		npc["wait"] = 0.0
	_rail_manual = false
	_rail_doors_open = true
	_rail_door_amount = 1.0
	_rail_center_z = 80.0
	_rail_dir = 1.0
	_rail_state = "dwell"
	_rail_timer = 7.0
	_rail_speed = 0.0
	_rail_at = "park"
	_place_rail_cars(1.0)
	_player.global_position = Vector3(0, 0.2, 44)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = 0.0
	_cam_snap = true
	_play_sfx("depart")
	_show_prompt("☀️ おはようございます！ 10時、開園です", 4.0)


func _update_park_clock(delta: float) -> void:
	if _clock_label != null:
		_clock_label.text = "🌙 閉園中" if _closed else \
			"🕙 %s　閉園 22:00" % _clock_text()
	_update_gate(delta)
	if _closing:
		_closing_timer += delta
		# attractions wind down, then the lights go out in stages
		_attraction_power = move_toward(_attraction_power, 0.0, delta / 8.0)
		var env := world_env.environment
		var dim := clampf((_closing_timer - 6.0) / 12.0, 0.0, 1.0)
		env.ambient_light_energy = lerpf(0.34, 0.08, dim)
		sun.light_energy = lerpf(0.35, 0.05, dim)
		if _closing_timer > 8.0 and not _closing_announced.has("lights1"):
			_closing_announced["lights1"] = true
			_set_park_lights(0.45)
			_show_prompt("園内の照明を落としています", 4.0)
		if _closing_timer > 14.0 and not _closing_announced.has("lights2"):
			_closing_announced["lights2"] = true
			_set_park_lights(0.0)
			_fountain.emitting = false
		var all_out := true
		var all_boarded := true
		for npc in _npcs:
			if (npc["root"] as Node3D).position.z < 54.0 and not bool(npc["exited"]):
				all_out = false
			if not bool(npc["boarded"]):
				all_boarded = false
		if (all_out or _closing_timer > 34.0) \
				and not _closing_announced.has("gate"):
			_closing_announced["gate"] = true
			_gate_target_open = false
			_play_sfx("lock", -5.0)
			_show_prompt("門を閉めます。みなさまは駅から電車でお帰りください", 5.0)
		if _closing_timer > 60.0 or (all_boarded \
				and _gate_open_amount <= 0.0 and _closing_timer > 16.0):
			_finish_closing()
		return
	if _closed or _autotest:
		return
	# one park minute per real second: 10:00 -> 22:00 in twelve minutes
	_park_minutes += delta
	for announcement in [[1260.0, "21時です。閉園は22時です"],
			[1290.0, "🔔 21時30分です。まもなく閉園します"],
			[1315.0, "🔔 21時55分です。出口へお進みください"]]:
		var at := float(announcement[0])
		if _park_minutes >= at and not _closing_announced.has(at):
			_closing_announced[at] = true
			_play_sfx("chime", -6.0)
			_show_prompt(announcement[1], 5.0)
	var phase := _phase_for_minutes(_park_minutes)
	if phase != _day_phase:
		_set_day_phase(phase, true)
		_show_prompt("夕方になりました" if phase == 1 else "夜になりました。ライトがきれいです", 3.0)
	if _park_minutes >= 1320.0:
		_start_closing(false)



# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
	_elapsed += delta
	_update_park_clock(delta)
	_update_mic(delta)
	_update_toilet_doors(delta)
	_update_toilet_flush_buttons(delta)
	_update_npcs(delta)
	# attractions keep moving whether or not anyone is riding
	var carousel_speed := (0.72 if (_state == "ride" and _ride_kind == "carousel") else 0.25) * _attraction_power
	_carousel_rotor.rotation.y += delta * carousel_speed
	for i in _carousel_horses.size():
		_carousel_horses[i].position.y = 0.95 + sin(_elapsed * 2.2 + i * 0.8) * 0.22
	var ferris_speed := (0.32 if (_state == "ride" and _ride_kind == "ferris") else 0.1) * _attraction_power
	_ferris_angle -= delta * ferris_speed
	_ferris_wheel.rotation.z = _ferris_angle
	_update_ferris_gondolas()
	var teacup_speed := (0.85 if (_state == "ride" and _ride_kind == "teacup") else 0.3) * _attraction_power
	_teacup_rotor.rotation.y += delta * teacup_speed
	for i in _teacups.size():
		_teacups[i].rotation.y += delta * (2.4 if _state == "ride" and _ride_kind == "teacup" else 0.8) * _attraction_power
	var swing_spin := 0.0
	if _state == "ride" and _ride_kind == "swing":
		swing_spin = sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI)
	_swing_angle += delta * (0.35 + swing_spin * 1.15) * _attraction_power
	_swing_rotor.rotation.y = -_swing_angle
	_update_swing_chairs(swing_spin)
	_train_angle += delta * 0.22 * _attraction_power
	_update_train()
	_update_railway(delta)
	var viking_amp := 0.1 * _attraction_power
	if _state == "ride" and _ride_kind == "viking":
		viking_amp = 0.12 + sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI) * 0.52
	_viking_angle = sin(_elapsed * 0.95) * viking_amp
	_viking_ship.rotation.z = _viking_angle
	if not (_state == "ride" and _ride_kind == "drop"):
		_drop_height = move_toward(_drop_height, 1.2, delta * 2.5)
		_drop_gondola.position.y = _drop_height
	var plane_speed := (0.85 if (_state == "ride" and _ride_kind == "plane") else 0.3) * _attraction_power
	_plane_rotor.rotation.y += delta * plane_speed
	for i in _planes.size():
		_planes[i].position.y = -0.7 + sin(_elapsed * 2.0 + i * 1.05) * 0.28
		_planes[i].rotation.z = 0.38 if (_state == "ride" and _ride_kind == "plane") else 0.12
	if not (_state == "ride" and _ride_kind == "frog"):
		_frog_height = move_toward(_frog_height, 0.8, delta * 2.0)
		_frog_gondola.position.y = _frog_height
	var parabo_tilt_target := 0.08
	if _state == "ride" and _ride_kind == "parabo":
		parabo_tilt_target = sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI) * 0.62
	_parabo_tilt.rotation.x = lerpf(_parabo_tilt.rotation.x, parabo_tilt_target, delta * 1.6)
	_parabo_disc.rotation.y += delta * (2.3 if _state == "ride" and _ride_kind == "parabo" else 0.5) * _attraction_power
	_raft_angle += delta * (0.32 if _state == "ride" and _ride_kind == "river" else 0.12) * _attraction_power
	_update_raft()
	_jeep_angle += delta * (0.42 if _state == "ride" and _ride_kind == "dino" else 0.16) * _attraction_power
	_update_jeep()
	for i in _dino_heads.size():
		_dino_heads[i].rotation.z = sin(_elapsed * 0.9 + i * 1.6) * 0.14
		_dino_heads[i].rotation.y = sin(_elapsed * 0.55 + i * 2.2) * 0.3
	for i in _maze_orbs.size():
		var orb := _maze_orbs[i]
		orb.position.y = float(orb.get_meta("base_y")) + sin(_elapsed * 2.4 + i * 2.0) * 0.18
		orb.rotation.y += delta * 2.0
		if orb.visible and _state == "play" and not _in_haunted \
				and _player.global_position.distance_to(orb.position) < 1.5:
			orb.visible = false
			_maze_collected += 1
			_play_sfx("chime")
			if _maze_collected >= 3:
				_maze_collected = 0
				_maze_wins += 1
				for other in _maze_orbs:
					other.visible = true
				_play_sfx("depart")
				_show_prompt("パワー3つ集まった！ カードバトル勝利だ！", 3.5)
			else:
				_show_prompt("ぐるりパワー %d/3" % _maze_collected, 2.0)
	_update_escape(delta)
	for i in _ghosts.size():
		var base: Vector3 = _ghosts[i].get_meta("base")
		_ghosts[i].position = base + Vector3(sin(_elapsed * 0.6 + i * 1.7) * 1.3,
			sin(_elapsed * 1.6 + i * 2.1) * 0.35, cos(_elapsed * 0.45 + i) * 0.9)
		_ghosts[i].rotation.y = sin(_elapsed * 0.8 + i) * 0.7
	if _state == "ride":
		_update_ride(delta)
	_update_camera(delta)
	_update_hud(delta)


func _update_ride(delta: float) -> void:
	_ride_timer += delta
	match _ride_kind:
		"carousel":
			var a := _carousel_rotor.rotation.y
			_ride_rider.global_position = Vector3(-30 + cos(a) * 5.0,
				1.62 + sin(_elapsed * 2.2) * 0.22, 18 - sin(a) * 5.0)
			_ride_rider.rotation.y = -a + PI / 2.0
		"teacup":
			var a := _teacup_rotor.rotation.y
			_ride_rider.global_position = Vector3(30 + cos(a) * 4.4, 1.05, 18 - sin(a) * 4.4)
			_ride_rider.rotation.y = -a - _teacups[0].rotation.y
		"swing":
			_ride_rider.global_position = _swing_chairs[0].position + Vector3(0, 0.12, 0)
			_ride_rider.rotation.y = _swing_chairs[0].rotation.y
		"ferris":
			_ride_rider.global_position = _ferris_gondolas[_ride_gondola].position + Vector3(0, -0.7, 0)
			_ride_rider.rotation.y = 0.0
		"viking":
			_ride_rider.global_position = _viking_ship.to_global(Vector3(2.4, -7.0, 1.1))
			_ride_rider.rotation.y = PI / 2.0
		"drop":
			var t := _ride_timer
			if t < 6.0:
				_drop_height = lerpf(1.2, 24.5, t / 6.0)
			elif t < 8.0:
				_drop_height = 24.5
				if t > 7.6 and _ride_timer - delta <= 7.6:
					_play_sfx("scream")
			elif t < 9.15:
				var ratio := (t - 8.0) / 1.15
				_drop_height = lerpf(24.5, 1.6, ratio * ratio)
			elif t < 11.0:
				_drop_height = 1.6 + sin((t - 9.15) * 6.0) * 0.35 * (11.0 - t) / 1.85
			else:
				_drop_height = 1.2
			_drop_gondola.position.y = _drop_height
			var seat_angle := 0.6
			_ride_rider.global_position = Vector3(53 + cos(seat_angle) * 2.55,
				_drop_height + 0.55, -24 + sin(seat_angle) * 2.55)
			_ride_rider.rotation.y = -seat_angle + PI / 2.0
		"plane":
			var plane := _planes[0]
			_ride_rider.global_position = plane.global_position + Vector3(0, 0.45, 0)
			_ride_rider.rotation.y = _plane_rotor.rotation.y + PI / 2.0
		"slide":
			var pos := _slide_curve.sample_baked(_slide_s)
			var ahead := _slide_curve.sample_baked(minf(_slide_s + 0.7, _slide_length))
			var tangent := (ahead - pos).normalized()
			_slide_v = clampf(_slide_v + (-19.0 * tangent.y) * delta, 3.5, 13.0)
			_slide_s += _slide_v * delta
			_ride_rider.global_position = pos + Vector3(0, 0.35, 0)
			_ride_rider.rotation.y = atan2(tangent.x, tangent.z)
			if _slide_s >= _slide_length - 0.3:
				_splash.restart()
				_play_sfx("splash")
				_finish_ride()
				return
		"frog":
			var t := _ride_timer
			if t < 3.0:
				_frog_height = lerpf(0.8, 7.6, t / 3.0)
			elif t < 11.0:
				_frog_height = 4.1 + absf(sin((t - 3.0) * 2.35)) * 3.5
			else:
				_frog_height = lerpf(4.1, 0.8, (t - 11.0) / 3.0)
			_frog_gondola.position.y = _frog_height
			_ride_rider.global_position = _frog_gondola.position + Vector3(0.6, 0.35, 0)
			_ride_rider.rotation.y = 0.0
		"parabo":
			_ride_rider.global_position = _parabo_disc.to_global(Vector3(5.55, 1.05, 0))
			_ride_rider.rotation.y = -_parabo_disc.rotation.y
		"river":
			_ride_rider.global_position = _raft.position + Vector3(0.8, 1.05, 0.4)
			_ride_rider.rotation.y = _raft.rotation.y
		"dino":
			_ride_rider.global_position = _jeep.position + Vector3(0, 1.15, 0).rotated(
				Vector3.UP, _jeep.rotation.y) + Vector3(0, 0, 0.8).rotated(Vector3.UP, _jeep.rotation.y)
			_ride_rider.rotation.y = _jeep.rotation.y + PI
		"train":
			var car := _train_cars[1]
			_ride_rider.global_position = car.position + Vector3(0, 1.15, 0)
			_ride_rider.rotation.y = car.rotation.y + PI
	if _ride_timer >= _ride_duration:
		_finish_ride()


func _update_hud(delta: float) -> void:
	if _photo_flash != null and _photo_flash.color.a > 0.0:
		_photo_flash.color.a = maxf(0.0, _photo_flash.color.a - delta * 3.0)
	if _photo_preview_timer > 0.0:
		_photo_preview_timer -= delta
		if _photo_preview_timer <= 0.0:
			_photo_preview.visible = false
	if _prompt_timer > 0.0:
		_prompt_timer -= delta
		if _prompt_timer <= 0.0:
			_prompt_label.text = ""
	if _closed:
		_location_label.text = "🌙 閉園中"
		if _prompt_timer <= 0.0:
			_prompt_label.text = "E/YかTで翌朝10時に開園 ・ Esc/Qで終了"
		return
	if _closing:
		_location_label.text = "🔔 閉園中… みんな帰っています"
		return
	if _state == "driver":
		var dest_z := 138.0 if _rail_dir > 0 else 80.0
		var dest_name := "まち駅" if _rail_dir > 0 else "ゆうえんち駅"
		_location_label.text = "🚃 運転士（ワンマン運転）%d km/h" % int(_rail_speed * 3.6)
		if _prompt_timer <= 0.0:
			if _rail_doors_open:
				_prompt_label.text = "ドア開いています。E/Yで閉める・Fで降りる"
			elif _rail_speed <= 0.1 and _rail_nearest_station() != "":
				_prompt_label.text = "Wで発車！ %sまで %dm" % [dest_name,
					int(absf(dest_z - _rail_center_z))]
			else:
				_prompt_label.text = "W加速・Sブレーキ。%sまで %dm" % [dest_name,
					int(absf(dest_z - _rail_center_z))]
	elif _state == "rail":
		_location_label.text = "🚃 ゆうえんち線（6両編成）"
		if _prompt_timer <= 0.0:
			_prompt_label.text = "%sに停車中。E/Yで降りられます" % _rail_station_name() \
				if _rail_state == "dwell" else \
				("%sへ走っています" % ("まち駅" if _rail_dir > 0 else "ゆうえんち駅"))
	elif _state == "ride":
		var names := {"carousel": "メリーゴーラウンド", "teacup": "ティーカップ",
			"swing": "ブランコ塔", "ferris": "かんらんしゃ", "train": "園内汽車",
			"viking": "バイキング", "drop": "フリーフォール",
			"plane": "スカイプレーン", "slide": "ウォータースライダー",
			"frog": "フロッグホッパー", "parabo": "パラボ！",
			"river": "リバーアドベンチャー", "dino": "ディノワールド"}
		_location_label.text = names.get(_ride_kind, "ゆうえんち")
	elif _state == "coaster":
		_location_label.text = "%s %d km/h" % [_active_coaster()["name"], int(_coaster_v * 3.6)]
	elif _state == "bumper":
		_location_label.text = "ゴーカート"
	else:
		var p := _player.global_position
		if _escape_active and p.x > -60.4 and p.x < -45.6 and p.z > 44.6 and p.z < 59.4:
			_location_label.text = "脱出迷路 🔑%d/3 %s" % [_escape_collected, _format_time(_escape_time)]
			if _prompt_timer <= 0.0:
				_prompt_label.text = "出口の門が開いた！ 東側の出口へ" if _escape_collected >= 3 \
					else "金色のカギを3つ集めよう"
			return
		if _in_haunted:
			_location_label.text = "お化け屋敷"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "でぐちは緑のドア（E/Y）"
			return
		var flush_button := _nearest_toilet_flush_button()
		if not flush_button.is_empty():
			_location_label.text = flush_button["name"]
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 自動ボタンで水を流す"
			return
		var toilet_door := _nearest_toilet_door()
		if not toilet_door.is_empty():
			_location_label.text = toilet_door["name"]
			if _prompt_timer <= 0.0:
				if bool(toilet_door["locked"]):
					_prompt_label.text = "ドアに近づくと自動ドアが開くよ（E/Yでも開く）" \
						if p.z < 39.5 else "使用中だよ"
				elif p.z < 39.5:
					_prompt_label.text = "奥に入ると自動ドアが閉まってロックするよ"
				else:
					_prompt_label.text = "近づくと自動ドアが開くよ"
			return
		if p.x > -55.5 and p.x < -38.5 and p.z > 4.5 and p.z < 18.8:
			_location_label.text = "レストラン"
			if _prompt_timer <= 0.0:
				if p.z >= 15.0:
					_prompt_label.text = "中に入ってカウンターで注文できるよ"
				elif p.x >= -50.5 and p.x <= -43.5 and p.z >= 7.4 and p.z <= 10.4:
					_prompt_label.text = "E/Y 注文する"
				else:
					_prompt_label.text = "カウンターでE/Yを押すと注文できるよ"
			return
		var rail_station := _rail_station_at_player()
		if rail_station != "":
			_location_label.text = "ゆうえんち駅" if rail_station == "park" else "まち駅"
			if _prompt_timer <= 0.0:
				if _rail_state == "dwell" and _rail_at == rail_station:
					var cab_z := _rail_center_z + (14.0 if rail_station == "park" else -14.0)
					_prompt_label.text = "E/Y 運転士として乗る" \
						if absf(p.z - cab_z) < 5.5 else \
						"E/Y 電車に乗る（先頭の近くで運転士になれます）"
				else:
					_prompt_label.text = "電車を待っています"
			return
		if p.z > 118.0:
			_location_label.text = "まち"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "まち駅から電車でゆうえんちへ戻れます"
			return
		if p.z > 40.0 and absf(p.x) < 9.0:
			_location_label.text = "ゆうえんち入口"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "好きな乗り物へどうぞ"
			return
		var attraction := _nearest_attraction()
		if float(attraction["dist"]) < float(attraction["radius"]):
			_location_label.text = attraction["name"]
			if _prompt_timer <= 0.0:
				if attraction["kind"] in ["escape", "haunted"]:
					_prompt_label.text = "E/Y %sに入る" % attraction["name"]
				elif attraction["kind"] == "maze":
					_prompt_label.text = "E/Y %sの説明" % attraction["name"]
				else:
					_prompt_label.text = "E/Y %sに乗る" % attraction["name"]
		elif float(attraction["dist"]) < 20.0:
			_location_label.text = attraction["name"] + "の近く"
			if _prompt_timer <= 0.0:
				_prompt_label.text = ""
		else:
			_location_label.text = "ゆうえんち"
			if _prompt_timer <= 0.0:
				_prompt_label.text = ""


func _update_camera(delta: float) -> void:
	var target_pos: Vector3
	var look_pos: Vector3
	var target_fov := 70.0
	if _state == "coaster":
		var frame := _coaster_frame(_active_coaster(), _coaster_s)
		var pos: Vector3 = frame["pos"]
		var tangent: Vector3 = frame["tangent"]
		var up: Vector3 = _cart.transform.basis.y
		target_fov = 70.0 + clampf((_coaster_v - 10.0) * 0.9, 0.0, 20.0)
		if _first_person:
			target_pos = pos + up * 1.9
			look_pos = pos + up * 1.6 + tangent * 12.0
		else:
			# sit behind the whole train so trailing cars do not block the view
			var car_count: int = _active_coaster()["carts"].size()
			var behind := _coaster_frame(_active_coaster(),
				maxf(_coaster_s - 9.0 - (car_count - 1) * 3.4, 0.0))
			target_pos = (behind["pos"] as Vector3) + (behind["up"] as Vector3) * (3.2 + (car_count - 1) * 0.8)
			look_pos = pos + tangent * 5.0 + up * 0.8
	elif _state in ["rail", "driver"]:
		var rider_pos := _ride_rider.global_position
		if _first_person or _state == "driver":
			# driver's view from the cab (C toggles to the side view)
			if _state == "driver" and not _first_person:
				target_pos = rider_pos + Vector3(-9.0, 4.5, -_rail_dir * 10.0)
				look_pos = rider_pos + Vector3(0, 1.0, _rail_dir * 8.0)
			else:
				target_pos = rider_pos + Vector3(0, 1.7, 0)
				look_pos = rider_pos + Vector3(0, 1.4, _rail_dir * 14.0)
		else:
			target_pos = rider_pos + Vector3(-13.0, 7.0, -_rail_dir * 16.0)
			look_pos = rider_pos + Vector3(0, 1.2, _rail_dir * 6.0)
	elif _state == "ride" and not _first_person:
		var center := Vector3.ZERO
		var radius := 14.0
		var height := 6.0
		match _ride_kind:
			"carousel":
				center = Vector3(-30, 2.5, 18)
			"teacup":
				center = Vector3(30, 2.0, 18)
				radius = 12.0
			"swing":
				center = Vector3(34, 6.5, -14)
				radius = 17.0
				height = 8.0
			"ferris":
				center = Vector3(34, 15.0, -40)
				radius = 27.0
				height = 17.0
			"viking":
				center = Vector3(0, 5.5, -42)
				radius = 21.0
				height = 8.0
			"drop":
				center = Vector3(53, 14.0, -24)
				radius = 29.0
				height = 18.0
			"plane":
				center = Vector3(50, 6.5, 6)
				radius = 17.0
				height = 9.0
			"slide":
				center = _ride_rider.global_position
				radius = 12.0
				height = center.y + 5.0
			"frog":
				center = Vector3(-50, 5.5, 30)
				radius = 16.0
				height = 7.5
			"parabo":
				center = Vector3(17, 5.0, -43)
				radius = 19.0
				height = 10.0
			"river":
				center = _ride_rider.global_position
				radius = 13.0
				height = center.y + 6.0
			"dino":
				center = _ride_rider.global_position
				radius = 13.0
				height = center.y + 5.5
			"train":
				center = _ride_rider.global_position
				radius = 11.0
				height = center.y + 4.5
		var orbit := _elapsed * 0.22
		target_pos = Vector3(center.x + sin(orbit) * radius, height,
			center.z + cos(orbit) * radius)
		look_pos = center if _ride_kind not in ["train", "slide", "river", "dino"] else center + Vector3(0, 0.8, 0)
	elif _state == "bumper" and not _first_person:
		var back := Vector3(sin(_bumper_heading), 0, cos(_bumper_heading))
		target_pos = _bumper_car.position + back * 8.5 + Vector3(0, 4.2, 0)
		look_pos = _bumper_car.position - back * 4.0 + Vector3(0, 1.0, 0)
	elif _first_person:
		var focus := _ride_rider.global_position if _state == "ride" else _player.global_position
		var forward := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
		target_pos = focus + Vector3(0, 1.72, 0)
		look_pos = target_pos + forward * 8.0 + Vector3(0, -_cam_pitch * 3.0, 0)
	else:
		if not Input.get_connected_joypads().is_empty() and _state == "play":
			var look := _stick_deadzone(Vector2(
				Input.get_joy_axis(0, JOY_AXIS_RIGHT_X),
				Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)))
			if look != Vector2.ZERO:
				_cam_yaw -= look.x * delta * 2.4
				_cam_pitch = clampf(_cam_pitch + look.y * delta * 1.7, 0.05, 1.15)
		var forward := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
		var offset := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch),
			cos(_cam_yaw) * cos(_cam_pitch)) * (2.8 if _in_haunted else _cam_dist)
		target_pos = _player.global_position + Vector3(0, 1.7, 0) + offset
		look_pos = _player.global_position + Vector3(0, 1.5, 0) + forward * 1.6
	if _cam_snap or _first_person:
		camera.global_position = target_pos
		_cam_snap = false
	else:
		var weight := clampf(delta * 8.0, 0.0, 1.0)
		camera.global_position = camera.global_position.lerp(target_pos, weight)
	if camera.global_position.distance_squared_to(look_pos) > 0.01:
		camera.look_at(look_pos, _cart.transform.basis.y if _state == "coaster" else Vector3.UP)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 4.0, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	var board_down := Input.is_physical_key_pressed(KEY_E) or Input.is_key_pressed(KEY_E) \
		or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ENTER)
	if not Input.get_connected_joypads().is_empty():
		board_down = board_down or Input.is_joy_button_pressed(0, JOY_BUTTON_Y)
	if board_down and not _board_key_was_down:
		_board_or_exit()
	_board_key_was_down = board_down
	if _state == "play":
		_update_player(delta)
	elif _state == "bumper":
		_update_bumper(delta)
	elif _state == "coaster":
		_update_coaster(delta)


func _read_move_input() -> Vector2:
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
	return Vector2(clampf(ix, -1.0, 1.0), clampf(iz, -1.0, 1.0))


func _update_player(delta: float) -> void:
	_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	var input := _read_move_input()
	var forward := Vector3(-sin(_cam_yaw), 0, -cos(_cam_yaw))
	var right := Vector3(cos(_cam_yaw), 0, -sin(_cam_yaw))
	var wish := right * input.x + forward * input.y
	if _autotest and _walk_test_dir != Vector3.ZERO:
		wish = _walk_test_dir
	if wish.length() > 1.0:
		wish = wish.normalized()
	var dashing := Input.is_physical_key_pressed(KEY_SHIFT)
	if not Input.get_connected_joypads().is_empty():
		dashing = dashing or Input.is_joy_button_pressed(0, JOY_BUTTON_B) \
			or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.35
	var speed := DASH_SPEED if dashing else RUN_SPEED
	var accel := 42.0 if _player.is_on_floor() else 14.0
	_horiz = _horiz.move_toward(wish * speed, accel * delta)
	if _player.is_on_floor():
		_coyote = 0.12
		if _vy < 0.0:
			_vy = -1.0
	if _jump_buffer > 0.0 and (_player.is_on_floor() or _coyote > 0.0):
		_vy = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		_play_sfx("jump", -12.0)
	else:
		_vy = maxf(_vy - GRAVITY * delta, -30.0)
	_player.velocity = Vector3(_horiz.x, _vy, _horiz.z)
	_player.move_and_slide()
	var p := _player.global_position
	if _in_haunted:
		p.x = clampf(p.x, -11.0, 11.0)
		p.z = clampf(p.z, -429.0, -411.0)
	else:
		p.x = clampf(p.x, -61.0, 61.0)
		p.z = clampf(p.z, -61.0, 164.0)
	if p.y < -2.0:
		p = Vector3(0, 0.2, 44)
	_player.global_position = p
	# animate
	var move_speed := _horiz.length()
	if wish.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(wish.x, wish.z),
			clampf(delta * 12.0, 0.0, 1.0))
	if not _player.is_on_floor():
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.6, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.6, delta * 8.0)
	elif move_speed > 0.6:
		_walk_phase += delta * move_speed * 1.55
		var swing := sin(_walk_phase) * 0.8
		_arm_l.rotation.x = swing
		_arm_r.rotation.x = -swing
		_leg_l.rotation.x = -swing
		_leg_r.rotation.x = swing
		_visual.position.y = absf(sin(_walk_phase)) * 0.06
	else:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 8.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_visual.position.y = 0.0


func _update_bumper(delta: float) -> void:
	var input := _bumper_test_input if _autotest else _read_move_input()
	_bumper_speed = move_toward(_bumper_speed, input.y * 8.5, 14.0 * delta)
	_bumper_heading -= input.x * delta * 1.9 * (1.0 if _bumper_speed >= 0.0 else -1.0)
	var dir := Vector3(-sin(_bumper_heading), 0, -cos(_bumper_heading))
	_bumper_car.position += dir * _bumper_speed * delta
	_bumper_car.rotation.y = _bumper_heading + PI
	# arena walls
	var p := _bumper_car.position
	var hit_wall := false
	if p.x < -43.4 or p.x > -20.6:
		p.x = clampf(p.x, -43.4, -20.6)
		hit_wall = true
	if p.z < 28.6 or p.z > 43.4:
		p.z = clampf(p.z, 28.6, 43.4)
		hit_wall = true
	if hit_wall and absf(_bumper_speed) > 2.0:
		_bumper_speed = -_bumper_speed * 0.35
		_play_sfx("bump")
		Input.start_joy_vibration(0, 0.4, 0.7, 0.15)
	_bumper_car.position = p
	# npc cars wander and bounce off walls and the player
	for npc in _bumper_npcs:
		var car := npc["node"] as Node3D
		npc["heading"] = float(npc["heading"]) + float(npc["turn"]) * delta
		var npc_dir := Vector3(-sin(float(npc["heading"])), 0, -cos(float(npc["heading"])))
		car.position += npc_dir * float(npc["speed"]) * delta
		car.rotation.y = float(npc["heading"]) + PI
		if car.position.x < -43.4 or car.position.x > -20.6:
			car.position.x = clampf(car.position.x, -43.4, -20.6)
			npc["heading"] = -float(npc["heading"])
			npc["turn"] = _rng.randf_range(-0.7, 0.7)
		if car.position.z < 28.6 or car.position.z > 43.4:
			car.position.z = clampf(car.position.z, 28.6, 43.4)
			npc["heading"] = PI - float(npc["heading"])
			npc["turn"] = _rng.randf_range(-0.7, 0.7)
		if car.position.distance_to(_bumper_car.position) < 2.1:
			var push := (car.position - _bumper_car.position)
			push.y = 0
			car.position += push.normalized() * 0.35
			_bumper_speed *= 0.45
			_play_sfx("bump")
			Input.start_joy_vibration(0, 0.45, 0.8, 0.18)
			_show_prompt("ぶつかった！", 1.0)


func _update_coaster(delta: float) -> void:
	var coaster := _active_coaster()
	var frame := _coaster_frame(coaster, _coaster_s)
	var tangent: Vector3 = frame["tangent"]
	if _coaster_s < float(coaster["lift"]):
		_coaster_v = move_toward(_coaster_v, float(coaster["lift_speed"]), 4.5 * delta)
	elif _coaster_s > float(coaster["brake"]):
		_coaster_v = move_toward(_coaster_v, 4.5, 10.0 * delta)
	else:
		_coaster_v += (-21.0 * tangent.y - 0.004 * _coaster_v * absf(_coaster_v)) * delta
		_coaster_v = clampf(_coaster_v, 5.5, float(coaster["max_speed"]))
	_coaster_s += _coaster_v * delta
	_coaster_max_v = maxf(_coaster_max_v, _coaster_v)
	_place_coaster_carts(coaster, _coaster_s)
	if _coaster_s >= float(coaster["length"]) - 0.4:
		_finish_coaster()


# ---------------------------------------------------------------- autotest
func _teleport(pos: Vector3) -> void:
	_player.global_position = pos
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true


func _run_autotest() -> void:
	var failures: Array[String] = []
	await get_tree().create_timer(0.6).timeout
	if not _player.is_on_floor():
		failures.append("spawn not on floor")
	if _npcs.size() != 16:
		failures.append("npc count %d" % _npcs.size())
	# Walk audit: from the entrance spawn, on foot along the paths to the
	# boarding prompt of every one of the 20 attractions. Teleporting to a
	# ride once hid missing paths and impassable gaps, so each leg starts
	# back at the entrance (like the R key) and must be walked with
	# collision; the leg passes only if the nearest-attraction prompt at
	# the end is that attraction and within its boarding radius.
	var north := [Vector3(0, 0, 30), Vector3(7, 0, 24), Vector3(7, 0, 12),
		Vector3(0, 0, 6)]
	var walk_legs := {
		"train": [Vector3(0, 0, 44.6)],
		"bumper": [Vector3(0, 0, 56), Vector3(-32, 0, 56), Vector3(-32, 0, 46)],
		"maze": [Vector3(0, 0, 56), Vector3(-18, 0, 56), Vector3(-18, 0, 52)],
		"escape": [Vector3(0, 0, 56), Vector3(-43, 0, 56)],
		"big": [Vector3(16, 0, 43), Vector3(13, 0, 52)],
		"long": [Vector3(0, 0, 56), Vector3(-38, 0, 56), Vector3(-38, 0, 58)],
		"frog": [Vector3(0, 0, 25), Vector3(-30, 0, 25), Vector3(-50, 0, 25),
			Vector3(-50, 0, 35.5)],
		"carousel": [Vector3(0, 0, 25), Vector3(-22, 0, 25), Vector3(-22, 0, 18)],
		"teacup": [Vector3(0, 0, 25), Vector3(22, 0, 25), Vector3(22, 0, 18)],
		"haunted": [Vector3(16, 0, 43), Vector3(34, 0, 43), Vector3(34, 0, 41)],
		"slide": [Vector3(16, 0, 43), Vector3(34, 0, 43), Vector3(34, 0, 28),
			Vector3(42, 0, 28)],
		"plane": north + [Vector3(25, 0, 6), Vector3(38, 0, 6)],
		"swing": north + [Vector3(25, 0, 6), Vector3(34, 0, 6), Vector3(34, 0, -6)],
		"river": north + [Vector3(0, 0, -8), Vector3(-25, 0, -8), Vector3(-43, 0, -8)],
		"dino": north + [Vector3(0, 0, -8), Vector3(0, 0, -15)],
		"coaster": north + [Vector3(0, 0, -24), Vector3(-18, 0, -24),
			Vector3(-18, 0, -29.5)],
		"viking": north + [Vector3(0, 0, -24), Vector3(0, 0, -29)],
		"parabo": north + [Vector3(0, 0, -24), Vector3(17, 0, -24),
			Vector3(17, 0, -41)],
		"ferris": north + [Vector3(0, 0, -24), Vector3(17, 0, -24),
			Vector3(17, 0, -41), Vector3(34, 0, -41)],
		"drop": north + [Vector3(0, 0, -24), Vector3(30, 0, -24),
			Vector3(47.5, 0, -24)],
	}
	Engine.time_scale = 4.0
	for kind in walk_legs:
		_teleport(Vector3(0, 0.2, 44))
		await get_tree().create_timer(0.1).timeout
		var leg_ok := true
		for waypoint in walk_legs[kind]:
			var leg_frames := 0
			while leg_frames < 60 * 30:
				var to_wp: Vector3 = waypoint - _player.global_position
				to_wp.y = 0.0
				if to_wp.length() < 0.5:
					break
				_walk_test_dir = to_wp.normalized()
				await get_tree().physics_frame
				leg_frames += 1
			if leg_frames >= 60 * 30:
				failures.append("walk to %s blocked at %s heading %s" % [
					kind, str(_player.global_position), str(waypoint)])
				leg_ok = false
				break
		_walk_test_dir = Vector3.ZERO
		if leg_ok:
			var nearest := _nearest_attraction()
			if nearest["kind"] != kind or float(nearest["dist"]) > float(nearest["radius"]):
				failures.append("walk to %s ended at prompt %s dist %.1f" % [
					kind, nearest["kind"], float(nearest["dist"])])
	# toilets: walk from the entrance into the barrier-free room and out
	_teleport(Vector3(0, 0.2, 44))
	await get_tree().create_timer(0.1).timeout
	for waypoint in [Vector3(16, 0, 43), Vector3(30.2, 0, 43),
			Vector3(30.2, 0, 36.2), Vector3(30.2, 0, 43)]:
		var toilet_frames := 0
		while toilet_frames < 60 * 30:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			toilet_frames += 1
		if toilet_frames >= 60 * 30:
			failures.append("toilet walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	await get_tree().create_timer(0.8).timeout
	var walked_door: Dictionary = _toilet_doors[3]
	if bool(walked_door["locked"]) or float(walked_door["open_amount"]) > 0.1:
		failures.append("automatic toilet door did not slide shut after leaving")
	# automatic door lock: entering the room locks it without pressing E,
	# then approaching the door from inside unlocks it and lets the
	# player walk out. A manual unlock must not be overridden until the
	# player has left the room.
	_teleport(Vector3(30.2, 0.2, 37.8))
	await get_tree().create_timer(0.3).timeout
	var bf_door: Dictionary = _toilet_doors[3]
	if not bool(bf_door["locked"]):
		failures.append("barrier-free toilet door did not auto-lock")
	if (bf_door["status"] as Label3D).text != "使用中":
		failures.append("auto-locked toilet sign is not 使用中")
	await get_tree().create_timer(0.8).timeout
	if float(bf_door["open_amount"]) > 0.1 \
			or absf((bf_door["panel"] as Node3D).position.x - float(bf_door["closed_x"])) > 0.05:
		failures.append("locked automatic toilet door panel is not closed")
	# automatic flush button: walk to it inside the locked room and press E
	_walk_test_dir = Vector3(0, 0, -1)
	for i in 45:
		await get_tree().physics_frame
	_walk_test_dir = Vector3.ZERO
	_board_or_exit()
	var bf_flush: Dictionary = _toilet_flush_buttons[3]
	if int(bf_flush["flush_count"]) != 1 or float(bf_flush["timer"]) <= 0.0:
		failures.append("toilet automatic flush button did not flush count=%d timer=%f" % [
			int(bf_flush["flush_count"]), float(bf_flush["timer"])])
	await get_tree().create_timer(0.8).timeout
	_walk_test_dir = Vector3(0, 0, 1)
	var max_open_amount := 0.0
	for i in 45:
		await get_tree().physics_frame
		max_open_amount = maxf(max_open_amount, float(bf_door["open_amount"]))
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	max_open_amount = maxf(max_open_amount, float(bf_door["open_amount"]))
	if bool(bf_door["locked"]):
		failures.append("barrier-free toilet door did not auto-unlock")
	if max_open_amount < 0.9:
		failures.append("automatic toilet door did not slide open for exit amount=%.2f target=%s at %s" % [
			max_open_amount, str(bf_door["target_open"]),
			str(_player.global_position)])
	_walk_test_dir = Vector3(0, 0, 1)
	for i in 90:
		await get_tree().physics_frame
	_walk_test_dir = Vector3.ZERO
	if _player.global_position.z < 41.0:
		failures.append("could not leave toilet after auto-unlock at %s" % str(_player.global_position))
	_teleport(Vector3(30.2, 0.2, 37.8))
	await get_tree().create_timer(0.3).timeout
	_board_or_exit()
	if bool(bf_door["locked"]):
		failures.append("barrier-free toilet door did not manually unlock")
	await get_tree().create_timer(0.8).timeout
	if bool(bf_door["locked"]):
		failures.append("manual toilet unlock was overridden by auto-lock")
	if float(bf_door["open_amount"]) < 0.9:
		failures.append("manual toilet unlock did not slide the door open")
	_walk_test_dir = Vector3(0, 0, 1)
	for i in 120:
		await get_tree().physics_frame
	_walk_test_dir = Vector3.ZERO
	if _player.global_position.z < 41.0:
		failures.append("could not leave toilet after manual unlock at %s" % str(_player.global_position))
	# restaurant: walk from the entrance along the paths, in the south door
	# to the counter, order, then leave through the west exit and come back
	# around to the front. No teleporting inside: the doorway, aisle and
	# exit gaps all have to fit the player capsule.
	_teleport(Vector3(0, 0.2, 44))
	await get_tree().create_timer(0.1).timeout
	for waypoint in [Vector3(0, 0, 25), Vector3(-47, 0, 25),
			Vector3(-47, 0, 18), Vector3(-47, 0, 12), Vector3(-47, 0, 8.8)]:
		var restaurant_frames := 0
		while restaurant_frames < 60 * 30:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			restaurant_frames += 1
		if restaurant_frames >= 60 * 30:
			failures.append("restaurant walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_board_or_exit()
	await get_tree().create_timer(0.2).timeout
	if _restaurant_order_index != 0 or _restaurant_food.get_child_count() < 3:
		failures.append("restaurant order failed index=%d food_children=%d" % [
			_restaurant_order_index, _restaurant_food.get_child_count()])
	for waypoint in [Vector3(-47, 0, 11.45), Vector3(-53.5, 0, 11.45),
			Vector3(-53.5, 0, 12.2), Vector3(-57, 0, 12.2),
			Vector3(-57, 0, 19.6), Vector3(-47, 0, 19.6), Vector3(-47, 0, 18)]:
		var exit_frames := 0
		while exit_frames < 60 * 30:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			exit_frames += 1
		if exit_frames >= 60 * 30:
			failures.append("restaurant exit blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	if _player.global_position.x < -50.0 or _player.global_position.z < 16.0:
		failures.append("restaurant exit did not reach the front at %s" %
			str(_player.global_position))
	Engine.time_scale = 1.0
	# every ride boards and finishes
	for spot in [Vector3(-22, 0.2, 18), Vector3(22, 0.2, 18),
			Vector3(34, 0.2, -6), Vector3(34, 0.2, -33.5), Vector3(0, 0.2, 44.6),
			Vector3(0, 0.2, -35.5), Vector3(47.5, 0.2, -24), Vector3(43.5, 0.2, 6),
			Vector3(42, 0.2, 34), Vector3(-50, 0.2, 35.5), Vector3(17, 0.2, -35.5),
			Vector3(-43, 0.2, -8), Vector3(2, 0.2, -15.5)]:
		_teleport(spot)
		await get_tree().create_timer(0.15).timeout
		_board_or_exit()
		if _state != "ride":
			failures.append("ride did not start at %s" % str(spot))
			continue
		_ride_duration = 0.25
		await get_tree().create_timer(0.55).timeout
		if _state != "play":
			failures.append("ride did not finish at %s" % str(spot))
	# E key polling boards and exits
	_teleport(Vector3(-22, 0.2, 18))
	await get_tree().create_timer(0.15).timeout
	var press := InputEventKey.new()
	press.physical_keycode = KEY_E
	press.keycode = KEY_E
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().create_timer(0.25).timeout
	if _state != "ride":
		failures.append("E key did not board (state=%s)" % _state)
	var release := InputEventKey.new()
	release.physical_keycode = KEY_E
	release.keycode = KEY_E
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().create_timer(0.2).timeout
	Input.parse_input_event(press)
	await get_tree().create_timer(0.25).timeout
	if _state != "play":
		failures.append("E key did not exit (state=%s)" % _state)
	Input.parse_input_event(release)
	await get_tree().create_timer(0.15).timeout
	# maze: walk the whole route on foot (no teleport) and collect all 3 orbs.
	# Teleporting to an orb once hid an impassable 0.7m gap, so this must
	# prove every leg is actually walkable with the player capsule.
	_maze_collected = 0
	for orb in _maze_orbs:
		orb.visible = true
	_teleport(Vector3(-18, 0.2, 57))
	await get_tree().create_timer(0.2).timeout
	Engine.time_scale = 2.5
	var maze_route := [
		Vector3(-18, 0, 52), Vector3(-22, 0, 52),  # in, west to orb 1
		Vector3(-22, 0, 47), Vector3(-10, 0, 47),  # north gap, east to orb 2
		Vector3(-10, 0, 44), Vector3(-22, 0, 44),  # east gap, west corridor
		Vector3(-22, 0, 43),  # orb 3
	]
	for waypoint in maze_route:
		var leg_frames := 0
		while leg_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.45:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 20:
			failures.append("maze leg to %s blocked at %s" % [str(waypoint), str(_player.global_position)])
			break
	_walk_test_dir = Vector3.ZERO
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.3).timeout
	# collecting the 3rd orb wins, resets the counter and respawns all orbs
	# (the respawned orb underfoot may immediately re-collect, so check wins)
	if _maze_wins < 1:
		failures.append("maze walk did not collect all 3 orbs (collected=%d)" % _maze_collected)
	# haunted house enter + exit
	_teleport(Vector3(34, 0.2, 41))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if not _in_haunted:
		failures.append("haunted house did not enter")
	await get_tree().create_timer(0.15).timeout
	Engine.time_scale = 2.5
	for waypoint in [Vector3(8, 0, -412.5), Vector3(8, 0, -421),
			Vector3(-8, 0, -421), Vector3(-8, 0, -427.5), Vector3(7.5, 0, -427.5)]:
		var leg_frames := 0
		while leg_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.45:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 20:
			failures.append("haunted leg to %s blocked at %s" % [str(waypoint), str(_player.global_position)])
			break
	_walk_test_dir = Vector3.ZERO
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _in_haunted:
		failures.append("haunted house did not exit")
	# escape maze: start at the entrance, walk the whole route on foot,
	# collect all 3 keys and leave through the exit gate
	_escape_wins = 0
	_teleport(Vector3(-43, 0.2, 56))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if not _escape_active:
		failures.append("escape maze did not start")
	Engine.time_scale = 3.0
	var escape_route := [
		Vector3(-49, 0, 56), Vector3(-49, 0, 58), Vector3(-47, 0, 58),
		Vector3(-49, 0, 58), Vector3(-49, 0, 56), Vector3(-47, 0, 56),
		Vector3(-47, 0, 54), Vector3(-47, 0, 52),
		Vector3(-49, 0, 52), Vector3(-49, 0, 50), Vector3(-51, 0, 50),
		Vector3(-51, 0, 48), Vector3(-53, 0, 48), Vector3(-55, 0, 48),
		Vector3(-55, 0, 46), Vector3(-57, 0, 46), Vector3(-59, 0, 46),
		Vector3(-59, 0, 48), Vector3(-59, 0, 50), Vector3(-57, 0, 50),
		Vector3(-57, 0, 52), Vector3(-55, 0, 52), Vector3(-55, 0, 54),
		Vector3(-53, 0, 54), Vector3(-53, 0, 56), Vector3(-51, 0, 56),
		Vector3(-51, 0, 58), Vector3(-53, 0, 58), Vector3(-55, 0, 58),
		Vector3(-55, 0, 56), Vector3(-57, 0, 56), Vector3(-57, 0, 54),
		Vector3(-59, 0, 54), Vector3(-59, 0, 56), Vector3(-59, 0, 58),
		Vector3(-59, 0, 56), Vector3(-59, 0, 54), Vector3(-57, 0, 54),
		Vector3(-57, 0, 56), Vector3(-55, 0, 56), Vector3(-55, 0, 58),
		Vector3(-53, 0, 58), Vector3(-51, 0, 58), Vector3(-51, 0, 56),
		Vector3(-53, 0, 56), Vector3(-53, 0, 54), Vector3(-55, 0, 54),
		Vector3(-55, 0, 52), Vector3(-57, 0, 52), Vector3(-57, 0, 50),
		Vector3(-59, 0, 50), Vector3(-59, 0, 48), Vector3(-59, 0, 46),
		Vector3(-57, 0, 46), Vector3(-55, 0, 46), Vector3(-55, 0, 48),
		Vector3(-53, 0, 48), Vector3(-53, 0, 46), Vector3(-51, 0, 46),
		Vector3(-49, 0, 46), Vector3(-47, 0, 46), Vector3(-47, 0, 48),
		Vector3(-43, 0, 48),
	]
	for waypoint in escape_route:
		var leg_frames := 0
		while leg_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.45:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 20:
			failures.append("escape leg to %s blocked at %s" % [str(waypoint), str(_player.global_position)])
			break
	_walk_test_dir = Vector3.ZERO
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.3).timeout
	if _escape_wins < 1:
		failures.append("escape maze walk did not escape (keys=%d active=%s pos=%s)" % [
			_escape_collected, str(_escape_active), str(_player.global_position)])
	# bumper car drives
	_teleport(Vector3(-32, 0.2, 46))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _state != "bumper":
		failures.append("bumper did not start")
	_bumper_test_input = Vector2(0, 1)
	var bumper_start := _bumper_car.position
	await get_tree().create_timer(0.8).timeout
	if _bumper_car.position.distance_to(bumper_start) < 1.5:
		failures.append("bumper car did not move")
	_bumper_test_input = Vector2.ZERO
	_board_or_exit()
	if _state != "play":
		failures.append("bumper did not exit")
	# all three coasters: full ride from boarding to the station
	for coaster_test in [
			["coaster", Vector3(-18, 0.2, -29.5), 17.0],
			["big", Vector3(13, 0.2, 52), 24.0],
			["long", Vector3(-38, 0.2, 58), 12.0]]:
		_teleport(coaster_test[1])
		await get_tree().create_timer(0.15).timeout
		_board_or_exit()
		if _state != "coaster" or _coaster_kind != coaster_test[0]:
			failures.append("%s coaster did not start (state=%s kind=%s)" % [
				coaster_test[0], _state, _coaster_kind])
			continue
		Engine.time_scale = 4.0
		var frames := 0
		while _state == "coaster" and frames < 60 * 90:
			await get_tree().process_frame
			frames += 1
		Engine.time_scale = 1.0
		if _state == "coaster":
			failures.append("%s coaster never finished" % coaster_test[0])
		if _coaster_max_v < float(coaster_test[2]):
			failures.append("%s coaster too slow max_v=%f" % [coaster_test[0], _coaster_max_v])
	if float(_coasters["long"]["length"]) < 420.0:
		failures.append("long coaster too short length=%f" % float(_coasters["long"]["length"]))
	if float(_coasters["big"]["length"]) < 300.0:
		failures.append("big coaster too short length=%f" % float(_coasters["big"]["length"]))
	# day cycle + fireworks
	_set_day_phase(2)
	if not _night_stars.visible:
		failures.append("night stars not visible")
	_set_day_phase(0)
	_launch_fireworks()
	# voice mic reaction, driven with a fake shout (no real mic headless)
	_mic_cooldown = 0.0
	_mic_react(0.95, 0.016)
	if _mic_level < 0.9 or _mic_meter_fill.size.x < 200.0:
		failures.append("mic meter did not react level=%f" % _mic_level)
	if _mic_cooldown <= 0.0:
		failures.append("mic shout did not launch fireworks")
	_mic_react(0.1, 0.016)
	if _mic_cooldown < 2.4:
		failures.append("mic cooldown reset by quiet sound")
	_take_photo()
	await get_tree().create_timer(0.6).timeout
	if _photo_preview.texture == null and DisplayServer.get_name() != "headless":
		failures.append("photo preview empty")
	# railway: walk out of the exit to ゆうえんち駅, ride the six-car
	# train to まち駅, walk into town, then ride back
	if _rail_cars.size() != 6:
		failures.append("railway train is not six cars (%d)" % _rail_cars.size())
	_rail_center_z = 80.0
	_rail_dir = 1.0
	_rail_state = "dwell"
	_rail_timer = 60.0
	_rail_speed = 0.0
	_rail_at = "park"
	_teleport(Vector3(0, 0.2, 44))
	await get_tree().create_timer(0.15).timeout
	Engine.time_scale = 2.0
	for waypoint in [Vector3(0, 0, 52), Vector3(-2.5, 0, 65),
			Vector3(3.2, 0, 65), Vector3(3.2, 0, 94)]:
		var leg_frames := 0
		while leg_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 20:
			failures.append("walk to park station blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	if _player.global_position.z < 90.0 or _player.global_position.y < 0.7:
		failures.append("did not reach park station platform at %s" %
			str(_player.global_position))
	# board at the front cab: one-man driver operation to town
	_board_or_exit()
	if _state != "driver" or not _rail_manual:
		failures.append("did not become the train driver")
	_board_or_exit()  # close the doors
	if _rail_doors_open:
		failures.append("driver could not close the doors")
	Engine.time_scale = 3.0
	var rail_frames := 0
	while rail_frames < 60 * 25:
		var remaining := 138.0 - _rail_center_z
		if remaining <= 0.4 and _rail_speed <= 0.05:
			break
		# accelerate, then brake to stop at the town station marker
		_rail_test_input = 1.0 if _rail_speed < clampf(remaining * 0.45, 0.0, 12.0) else -1.0
		await get_tree().process_frame
		rail_frames += 1
	_rail_test_input = 0.0
	Engine.time_scale = 1.0
	if absf(_rail_center_z - 138.0) > 2.5 or _rail_speed > 0.1:
		failures.append("driver did not stop at town station z=%f speed=%f" % [
			_rail_center_z, _rail_speed])
	_board_or_exit()  # open the doors
	if not _rail_doors_open:
		failures.append("driver could not open the doors at town station")
	_exit_railway()
	if _rail_manual:
		failures.append("train did not return to timetable after driving")
	_rail_timer = 60.0
	if _state != "play" or _player.global_position.z < 134.0:
		failures.append("did not get off at town station at %s" %
			str(_player.global_position))
	Engine.time_scale = 2.0
	for waypoint in [Vector3(3.2, 0, 153), Vector3(-8, 0, 153),
			Vector3(-8, 0, 138), Vector3(-16, 0, 138),
			Vector3(-8, 0, 138), Vector3(-8, 0, 153),
			Vector3(3.2, 0, 153), Vector3(3.2, 0, 138)]:
		var leg_frames := 0
		while leg_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 20:
			failures.append("town walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "rail":
		failures.append("did not board return train")
	_rail_timer = 0.1
	Engine.time_scale = 4.0
	rail_frames = 0
	while not (_rail_state == "dwell" and _rail_at == "park") and rail_frames < 60 * 20:
		await get_tree().process_frame
		rail_frames += 1
	Engine.time_scale = 1.0
	if _rail_at != "park":
		failures.append("train did not return to park station")
	_rail_timer = 60.0
	_board_or_exit()
	if _state != "play":
		failures.append("did not get off at park station")
	# closing time: everyone goes home, lights go out, gate closes,
	# then the park reopens next morning
	_park_minutes = 1320.0
	_start_closing(false)
	if not _closing or _bgm_player.stream != _closing_bgm:
		failures.append("closing did not start with closing music")
	for npc in _npcs:
		if (npc["route"] as Array).is_empty():
			failures.append("visitor has no route home")
			break
	Engine.time_scale = 4.0
	var closing_frames := 0
	while not _closed and closing_frames < 60 * 35:
		await get_tree().process_frame
		closing_frames += 1
	Engine.time_scale = 1.0
	if not _closed:
		var exited_count := 0
		var boarded_count := 0
		for npc in _npcs:
			if bool(npc["exited"]):
				exited_count += 1
			if bool(npc["boarded"]):
				boarded_count += 1
		failures.append("park did not finish closing timer=%f exited=%d boarded=%d rail=%s/%s z=%f" % [
			_closing_timer, exited_count, boarded_count, _rail_state, _rail_at,
			_rail_center_z])
	if not _all_visitors_gone():
		failures.append("visitors did not all go home")
	if _gate_open_amount > 0.01 or _gate_shapes[0].disabled:
		failures.append("entrance gate did not close")
	if _attraction_power > 0.01 or not _closed_sign.visible:
		failures.append("attractions or closed sign not off")
	var first_light_mat := _park_lights[0].material_override as StandardMaterial3D
	if first_light_mat == null or first_light_mat.emission_enabled:
		failures.append("park lights did not go out")
	_teleport(Vector3(0, 0.2, 48))
	await get_tree().create_timer(0.15).timeout
	_walk_test_dir = Vector3(0, 0, 1)
	for i in 120:
		await get_tree().physics_frame
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	if _player.global_position.z > 51.7:
		failures.append("closed gate let the player through z=%f" % _player.global_position.z)
	_board_or_exit()
	if _closed or _park_minutes != 600.0 or _bgm_player.stream != _normal_bgm:
		failures.append("park did not reopen next morning")
	Engine.time_scale = 4.0
	await get_tree().create_timer(5.0).timeout
	Engine.time_scale = 1.0
	if _gate_open_amount < 0.9:
		failures.append("entrance gate did not reopen")
	for npc in _npcs:
		if not (npc["root"] as Node3D).visible:
			failures.append("visitors did not come back at opening")
			break
	if failures.is_empty():
		print("PARK_AUTOTEST_OK coasters=%d/%d/%dm npcs=%d" % [int(_coasters["coaster"]["length"]), int(_coasters["big"]["length"]), int(_coasters["long"]["length"]), _npcs.size()])
		get_tree().quit(0)
	else:
		print("PARK_AUTOTEST_FAIL ", "; ".join(failures))
		get_tree().quit(1)
