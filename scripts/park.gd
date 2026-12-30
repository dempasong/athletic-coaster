extends Node3D
## 「ゆうえんちシミュレーター」
##
## ゲームではなく、遊園地を自由に歩き回って乗り物に乗るための場所。
## 観覧車・メリーゴーラウンド・ブランコ塔・ティーカップ・園内汽車・
## ジェットコースター・ゴーカートに何度でも乗れる。来園者が歩き回り、
## 昼／夕方／夜を切り替えられ、花火も上げられる。勝ち負けも制限時間もない。
##
## 操作: WASD/左スティック 移動、A ミューズさんに電話、6 健太君に電話、
##       Space/A ジャンプ、Shift/B ダッシュ、ドラッグ/右スティック カメラ、
##       E/Y 乗る・降りる、C/X 視点、V 写真、I 運行情報スマホ、J 地震、
##       N 天気、T 時間帯、F 花火、K こえマイク、
##       P 画面表示オンオフ、M 音、R 鉄道カードを出す、Home 入口へ戻る、
##       Esc/Q 閉園して終了。園内時計が24時になっても閉園する

const GRAVITY := 24.0
const RUN_SPEED := 6.4
const DASH_SPEED := 9.5
const JUMP_VELOCITY := 9.6
const SFX_RATE := 22050

var _state := "play"  # play / ride / bumper / coaster
var _elapsed := 0.0
var _autotest := false
var _day_phase := 0  # 0 day / 1 sunset / 2 night / 3 sunrise
const OPENING_MINUTES := 590.0  # 9:50
var _park_minutes := 590.0  # synced to the Mac's real local time
var _clock_offset_minutes := 0.0  # only T / sleep / reopen move it
var _analog_clocks: Array = []
var _closing := false
var _closed := false
var _date_advanced_overnight := false
var _closing_quit := false
var _closing_timer := 0.0
var _closing_announced := {}
var _closing_minutes := 1440.0  # 24:00; earlier in disaster rain
var _early_closing := false
# weather: clear / sunny / cloudy / rain / heavy / thunder / disaster
var _weather := "sunny"
var _weather_timer := 0.0
var _weather_next := 180.0
var _weather_forecast: Array[String] = []
var _clouds: Array[Node3D] = []
var _cloud_mats: Array[StandardMaterial3D] = []
var _rain: CPUParticles3D
var _puddles: Array[MeshInstance3D] = []
var _rain_player: AudioStreamPlayer
var _lightning_timer := 4.0
var _lightning_flash := 0.0
var _thunder_timer := -1.0
var _lightning_overlay: ColorRect
var _base_sky := Color(0.42, 0.7, 0.95)
var _base_fog := Color(0.7, 0.85, 0.97)
var _base_ambient := 0.72
var _base_sun_color := Color(1, 0.98, 0.94)
var _base_sun_energy := 0.95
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
var _mic_record: AudioEffectRecord
var _recording := false
var _record_t := 0.0
var _last_recording := ""
var _record_player: AudioStreamPlayer
var _recordings: Array[String] = []
var _playback_i := -1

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
var _train_steam: Array = []
var _loco_fence_panels: Array = []
var _loco_crossing_arms: Array = []
var _loco_crossing_lamps: Array = []
var _loco_crossing_active := false
var _loco_crossing_t := 0.0  # 0 = barriers up, 1 = barriers down
var _loco_crossings: Array = []  # every crossing around the ring
var _loco_depot_state := "ring"  # ring / returning / depot / leaving
var _loco_rain_suspended := false
var _loco_disaster_stopped := false
var _loco_derailed := false
var _loco_derail_timer := 0.0
var _loco_derail_cooldown := 20.0
var _loco_derail_point_passes := 0
var _loco_return_derailed := false  # once per depot-return journey
var _loco_return_for_rain := false
var _loco_trial_run := false
var _loco_trial_angle_left := 0.0
var _loco_route_q := 0.0  # metres from the north junction; negative on ring
var _loco_spur_points: Array[Vector3] = []
var _loco_spur_lengths: Array[float] = []
var _loco_spur_total := 0.0
var _loco_depot: Node3D
var _loco_depot_door: Node3D
var _loco_depot_door_amount := 0.0
var _loco_depot_announced := false
# railway outside the exit: ゆうえんち駅 (z=80) <-> まち駅 (z=138)
var _rail_cars: Array[Node3D] = []
var _rail_doors: Array[Node3D] = []
var _rail_center_z := 1946.0  # starts at まち駅, near the house
var _rail_dir := -1.0  # +1 to town, -1 to park
var _rail_state := "dwell"  # dwell / run
var _rail_timer := 0.0  # rests at まち駅 until the 快速 is back in the depot
var _rail_speed := 0.0
var _rail_at := "town"  # park / town / ""
var _rail_to_depot := false  # run from まち駅 into the depot
var _rail_from_depot := false  # run from the depot to まち駅
var _rail_in_depot := false
var _rail_board_signs: Array[Label3D] = []
# ceiling destination/operation displays + speakers at every station
var _station_ceiling_signs: Array[Dictionary] = []
var _station_announce_key := ""
var _station_announce_cooldown := 0.0
var _station_ceiling_last := ""
# Alternating diagram: only one train uses the line at a time.
# The 快速 is the first train: it dwells 2 minutes at ゆうえんち駅,
# runs to まち駅 and back into the depot. The 各駅停車 rests at
# まち駅 meanwhile and starts its duty only once the 快速 is home;
# when it returns to the depot the 快速 goes out again, and so on.
var _active_train := "limited"  # ordinary / limited
var _swap_timer := 0.0  # pause in the depot while the trains swap
var _alternating_paused := false  # autotest only: old single-train running
# second ordinary train on the depot siding (internal name: limited)
var _limited_cars: Array[Node3D] = []
var _limited_doors: Array[Node3D] = []
# depot / to_town / town_north / to_kouen_north / kouen_north /
# to_park / park / to_kouen_south / kouen_south / to_town_south /
# town_south / to_depot
var _limited_state := "park"  # first train waiting at ゆうえんち駅
var _limited_s := 1908.12  # centre distance along depot -> ゆうえんち駅 route
var _limited_speed := 0.0
var _limited_timer := 120.0  # first train dwells 2 minutes
var _first_train_ordinary := true
var _first_train_limited := true
var _limited_door_amount := 1.0
var _limited_departure_s := 0.0
var _limited_departure_announced := false
var _limited_hold_prompt_timer := 0.0
var _limited_manual := false  # player drives the second train
var _limited_dir := 1.0  # +1 northbound (s increasing), -1 southbound
var _limited_doors_open := true
var _limited_test_input := 0.0  # autotest only
var _limited_rider_offset := 0.0  # car the player boarded, along route
# double-crossover point switch: trackside panel with a route screen
# and a lever. The player can throw it while no train is approaching;
# an approaching train locks it and the interlocking sets the route
# that train needs (straight for the main-line train, crossover for
# the siding train).
var _crossover_route := "straight"  # straight / crossover
var _crossover_locked := false
var _crossover_screen: Label3D
var _crossover_lever: Node3D
var _crossover_lamps: Array[MeshInstance3D] = []
var _crossover_straight_lights: Array[MeshInstance3D] = []
var _crossover_diagonal_lights: Array[MeshInstance3D] = []
# the whole railway runs on a viaduct: track bed 6m up, platforms at 6.9m
const RAIL_ELEV := 6.0
const CROSSOVER_PANEL_POS := Vector3(5.2, RAIL_ELEV + 0.9, 1962)
# ticket gates: the player carries a railway card (and can buy tickets);
# a gate only opens when the card is touched or a ticket is used
var _has_rail_card := true
var _ticket_count := 0
var _ticket_gates: Array[Dictionary] = []
var _ticket_machines: Array[Vector3] = []
var _station_elevators: Array[Dictionary] = []
var _station_elevator_ride: Dictionary = {}
var _escalators: Array[Dictionary] = []
var _escalator_steps: Array[Dictionary] = []
var _player_card: Node3D
var _card_out := false
var _player_hose: Node3D
var _hose_out := false
var _spawn_panel: ColorRect
var _spawn_buttons: Array[Button] = []
var _spawn_spots: Array[Dictionary] = []
var _spawn_index := 0
var _spawn_selecting := false
# 西町三丁目線: a short elevated shuttle line west from ゆうえんち駅
var _nishimachi_cars: Array[Node3D] = []
var _nishimachi_boards: Array[Label3D] = []
var _nishimachi_x := -30.0
var _nishimachi_dir := -1.0
var _nishimachi_speed := 0.0
var _nishimachi_dwell := 8.0
var _nishimachi_manual := false
var _nishimachi_doors_open := true
var _nishimachi_test_input := 0.0  # autotest only
var _rail_cocks: Array[Node3D] = []
var _limited_cocks: Array[Node3D] = []
var _nishimachi_cocks: Array[Node3D] = []
var _rail_cock_pulled := false
var _limited_cock_pulled := false
var _nishimachi_cock_pulled := false
var _rail_rider_offset := 0.0  # car the player boarded, along z
# one-man driver operation by the player
var _rail_manual := false
var _rail_doors_open := true
var _rail_door_amount := 1.0
var _rail_test_input := 0.0  # autotest only: +1 accelerate, -1 brake
# skyscraper observation elevator in town
var _elevator_cabin: Node3D
var _elevator_state := "ground"  # ground / up / top / down / floor
var _elevator_y := 0.0
var _elevator_x := 34.8
var _elevator_direction := 1.0
var _elevator_stop_floor := ""  # intermediate floor requested / emergency
var _tower_floor := ""  # intermediate floor the player is walking on
var _tower_floor_root: Node3D
var _tower_floor_nodes := {}
var _country_panels: Array[Dictionary] = []
var _intro_panel: ColorRect
var _intro_label: Label
const ELEVATOR_TOP := 820.0  # deck; spire tip reaches 828m
const TOWER_FLOORS := [
	{"id": "mall", "floor": 10, "y": 30.0,
		"name": "10階 ショッピングモール"},
	{"id": "office", "floor": 30, "y": 90.0,
		"name": "30階 オフィスゾーン"},
	{"id": "former3", "floor": 40, "y": 120.0,
		"name": "40階 旧国3"},
	{"id": "former2", "floor": 60, "y": 180.0,
		"name": "60階 旧国2"},
	{"id": "restaurant", "floor": 65, "y": 195.0,
		"name": "65階 レストラン"},
	{"id": "former", "floor": 70, "y": 210.0,
		"name": "70階 旧国"},
	{"id": "international", "floor": 80, "y": 240.0,
		"name": "80階 国際センター"},
	{"id": "obscure", "floor": 90, "y": 270.0,
		"name": "90階 知られざる国々"},
	{"id": "hotel", "floor": 100, "y": 300.0,
		"name": "100階 ホテルフロア"},
]
# walking inside a train: offset along the train and across the aisle
var _train_walk_offset := 0.0
var _train_walk_x := 0.0
var _rail_toilet_doors: Array[Node3D] = []
var _limited_toilet_doors: Array[Node3D] = []
var _toilet_open := {}  # door node -> bool
var _train_walk_test := Vector2.ZERO  # autotest only
var _kenta: Dictionary = {}
var _car: Node3D
var _bike: Node3D
var _bus: Node3D
var _bus_door: MeshInstance3D
var _bus_dest_sign: Label3D
var _route_dest_sign: Label3D
var _route_dest_i := 3
var _route_bus: Node3D
var _route_t := 0.0
var _route_bus_call_pause := 0.0
var _route_front_door_a: Node3D
var _route_front_door_b: Node3D
var _route_auto_door_rear: Node3D
var _route_auto_door_front: Node3D
var _route_door_open_amount := 0.0
var _bus_lights: Array = []
var _bus_orange_lights: Array = []
var _bus_light_sets: Array = []  # per bus: lights + glowing panels
var _pending_bus_panels: Array = []  # glowing panels built before lights
var _bus_wipers: Array = []
var _wiper_t := 0.0
var _in_bus_kind := ""  # "", "bus", "route_bus": walking inside
var _plane: Node3D
var _bbq: Node3D
var _bbq_meats: Array[Node3D] = []
var _bbq_eaten := 0
var _plane_at_north := false
var _flight_t := -1.0  # >= 0 while flying to/from 北遊園地
var _flight_to_north := true
var _north_ferris: Node3D
var _north_carousel: Node3D
var _bus_driver_signs: Array = []
var _inspector_checking_kind := ""  # bus the inspector checks
var _bus_driver_maps: Array = []  # bus map by each driver seat
var _bus_hud_map_panel: ColorRect
var _bus_hud_map_sight_dot: Label
var _bus_hud_map_route_dot: Label
var _bus_hud_map_title: Label
var _bus_hud_map_segments: Array = []
var _bus_hud_map_stop_labels: Array = []
var _bus_road_route_root: Node3D
var _bus_road_route_segments := 0
var _vehicle_kind := ""  # "" / car / bike / bus / route_bus
var _vehicle_speed := 0.0
var _vehicle_test_input := Vector2.ZERO  # autotest only
var _visitor_cars: Array[Dictionary] = []
var _bike_parking_t := -1.0
var _drive_ticket_done := false
var _car_passengers: Array[int] = []
var _kenta_in_car := false  # Kenta in the front passenger seat
var _friends: Array[Dictionary] = []  # 女装君 and 小精君
var _signals: Array[Dictionary] = []
var _departures: Array[Dictionary] = []
var _bus_passengers: Array[int] = []
var _bus_stop_cooldown := 0.0
var _bus_last_stop_i := -1
var _bus_just_alighted: Array[int] = []
var _route_bus_passengers: Array[int] = []
var _route_bus_stop_cooldown := 0.0
var _route_bus_last_stop_i := -1
var _route_bus_just_alighted: Array[int] = []
var _getoff_t := 0.0
var _getoff_pressed := false
var _bus_chat_queue: Array[String] = []
var _bus_wait_assign_t := 8.0
var _bus_ticket_machines: Array[Node3D] = []
var _bus_timetable_labels: Array[Label3D] = []
var _bus_map_markers: Array = []  # per stop: [sightseeing, route] dots
var _ground_signs: Array = []  # [root, text] signs on poles from the ground
var _town_ground_count := 0  # ground slabs under the five-minute towns
var _fire_stations: Array = []  # [root, name] fire stations
var _model_shop: Node3D  # railway model shop in front of the entrance
var _model_shop_clerk_speech: Label3D
var _model_shop_layout_train: Node3D
var _model_shop_layout_t := 0.0
var _model_train_count := 0
var _player_model_train: Node3D
var _muse_holiday: Node3D  # Muse enjoying a day off in the park
var _muse_speech: Label3D
var _muse_envelope: Node3D
var _muse_model: Node3D
var _muse_cake: Node3D
var _muse_route: Array = []
var _muse_route_i := 0
var _muse_dwell := 0.0
var _in_muse_home := false
var _muse_room: Node3D
var _muse_home_char: Node3D
var _muse_home_speech: Label3D
var _muse_play_i := 0
var _muse_play_timer := 0.0
var _muse_ball: Node3D
var _muse_ball_t := -1.0
var _muse_toy_train: Node3D
var _muse_train_on := false
var _muse_home_cake: Node3D
var _muse_following := false
var _muse_zone := ""
var _muse_call_cooldown := 0.0  # A also moves left; do not spam the phone
var _muse_call_phone_t := 0.0  # smartphone shown in hand while calling
var _muse_call_pending := false  # called while riding; she comes after alighting
var _muse_umbrella: Node3D  # following Muse's umbrella, like the friends'
var _muse_holiday_umbrella: Node3D  # holiday Muse's umbrella
var _tunnel_exits := 0
var _tunnel_parking_bays := 0
var _bus_timetable_minute := -1
var _bus_timetable_delayed := ""
var _bus_at_stop := {"bus": -1, "route_bus": -1}
var _bus_departures := {}
var _bus_quake_suspended := false
var _bus_quake_resumed := false
var _shinkansen: Node3D
var _shinkansen_t := 0.0
var _shinkansen_at_town := false
var _shinkansen_dwell := 12.0
var _shinkansen_riding := false
var _shinkansen_safety_panels: Array = []
var _shinkansen_doors: Array = []  # platform screen doors, 6 per station
var _shinkansen_door_open := {80.0: 0.0, 1946.0: 0.0}
var _player_bus_tickets := 0
var _bus_dest_i := 3
const BUS_DESTS := ["ゆうえんち入口", "ゆうえんち駅", "ゆうえんちこうえん", "まち駅", "6かいだて駐車場"]
var _underground_car: Node3D
var _underground_people: Array[Node3D] = []
var _underground_t := 0.0
var _nishi_train: Node3D
var _nishi_t := 0.0
var _coupled_unit: Node3D
var _underground_cooldown := 0.0
const BUS_STOPS := [Vector3(8, 0, 66), Vector3(-18, 0, 92),
	Vector3(-30, 0, 1012), Vector3(-18, 0, 1954),
	Vector3(40, 0, 1972)]  # same order as BUS_DESTS
var _signal_timer := 0.0
const CAR_SEATS := [Vector3(-0.5, 0.55, 1.15), Vector3(0.5, 0.55, 1.15),
	Vector3(-0.5, 0.55, -0.85), Vector3(0.5, 0.55, -0.85)]
	# 4 seats like the GR Yaris: 2 front + 2 rear
var _bike_parking_from := Vector3.ZERO
var _kenta_talk_index := 0
var _kenta_room: Node3D
var _in_kenta_home := false
var _kenta_following := false
var _mansion_body: StaticBody3D
var _wash_brushes: Array = []
var _wash_foam: Array = []
var _tower_lobby: Node3D
var _in_tower_lobby := false
# level crossing midway between the stations (z=109)
var _crossing_arms: Array = []
var _crossing_lights_a: Array = []
var _crossing_lights_b: Array = []
var _crossing_amount := 0.0
var _crossing_active := false
var _crossing_bell_timer := 0.0
var _loco_bell_timer := 0.0
var _loco_bell_hi := true
var _loco_bell_count := 0
var _platform_doors: Array = []
var _emergency_buttons: Array = []
var _rail_emergency := false
var _pg_swing_pivots: Array = []
var _pg_seesaw: Node3D
var _pg_trampoline_mat: Node3D
# player's house in town
var _in_house := false
var _in_bath := false
var _bath_steam: Array = []
var _homework_active := false
var _homework_index := 0
var _homework_questions: Array = []
var _homework_choices: Array = []
var _school_announced := false
var _hotel_stage := ""
var _hotel_room_no := 1501
var _hotel_interior: Node3D
var _hotel_room: Node3D
var _hotel_room_sign: Label3D
var _derail_train := ""
var _derail_timer := 0.0
var _test_run_train := ""
var _test_run_timer := 0.0
var _derail_armed := true
var _phone_panel: ColorRect
var _phone_label: Label
var _phone_visible := false
# earthquake: shaking -> inspector checks the park -> trains run late
var _quake_stage := ""
var _evacuating := false
var _tv_news_signs: Array[Label3D] = []
var _fire_stage := ""
var _fire_timer := 0.0
var _fire_next := 900.0
var _fire_route_index := 0
var _fire_node: Node3D
var _fire_truck: Node3D
var _fire_water: Node3D
var _fire_flames: Array[Node3D] = []
var _fire_smoke: Array[Node3D] = []
var _fire_drops: Array[Node3D] = []
var _firefighters: Array[Dictionary] = []
var _evac_returning := false  # "" / shaking / inspecting / delayed
var _quake_timer := 0.0
var _quake_duration := 12.0
var _quake_next := 420.0
var _quake_intensity := "5弱"
var _quake_strength := 0.7
var _quake_delay_minutes := 25
var _quake_rumble_timer := 0.0
var _quake_inspector: Dictionary = {}
var _quake_route: Array = []
var _quake_route_index := 0
var _quake_check_timer := 0.0
var _quake_current_check := ""
var _quake_checked: Array[String] = []
var _quake_damage_node: Node3D
var _quake_damage_active := false
var _quake_damage_found := false
var _quake_banner: Label
var _house_room: Node3D
var _sleeping := false
var _sleep_timer := 0.0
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
var _toilet_stalls: Array[Dictionary] = []
var _restaurant_order_index := -1
var _snack_order_index := -1
var _snack_announced := false
var _snack_sign: Label3D
var _restaurant_food: Node3D
var _restaurant_staff_sign: Label3D

var _coasters := {}
var _coaster_kind := "coaster"
var _cart: Node3D
var _coaster_s := 0.0
var _coaster_v := 0.0
var _coaster_max_v := 0.0

var _npcs: Array[Dictionary] = []
var _janitor: Dictionary = {}
var _inspection_crew: Array[Dictionary] = []
var _inspection_sign: Label3D = null
var _inspection_lights: Array[MeshInstance3D] = []
var _inspection_active := false
var _rng := RandomNumberGenerator.new()
var _fireworks: Array[CPUParticles3D] = []
var _night_stars: Node3D
var _sun_disc: MeshInstance3D
var _santa: Node3D
var _santa_t := -1.0  # <0 idle; 0..1 while the sleigh crosses the sky
var _santa_done := false  # once per park day, just after nightfall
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
var _items_label: Label
var _player_umbrella: Node3D
var _umbrella_canopy: Node3D
var _umbrella_folded: Node3D
var _player_phone: Node3D
var _umbrella_open := false
var _umbrella_auto_closed := false
var _player_flag: Node3D
var _flag_cloth: MeshInstance3D
var _flag_mode := 0  # 0 none, 1 white, 2 red
var _pose := ""  # "", "dogeza", "guard", "oh_my_god", "aa", "good_job"
var _oh_my_god_label: Label3D
var _aa_label: Label3D
var _good_job_label: Label3D
var _good_job_thumb: Node3D
var _oh_my_god_mouth: MeshInstance3D
var _quake_selecting := false
var _quake_select_index := 4
var _quake_select_panel: ColorRect
var _quake_select_label: Label
var _login_item_text := ""
var _login_item_label: Label3D
var _login_table_panel: ColorRect
var _login_table_label: Label
var _login_table_timer := 0.0
var _login_stored := false
var _character_index := 0
var _hide_seek_active := false
var _hide_seek_hiders: Array[int] = []
var _hide_seek_found := 0
var _hide_seek_timer := 0.0
var _hide_player_active := false
var _hide_player_timer := 0.0
var _hide_seeker_spot := 0
const HIDE_SPOTS := [
	Vector3(6.5, 0, 24), Vector3(-26, 0, 38), Vector3(30, 0, 40),
	Vector3(-44, 0, 14), Vector3(38, 0, -34), Vector3(-14, 0, -38),
	Vector3(12, 0, 58), Vector3(-36, 0, 96),
]
const PLAYER_CHARACTERS := [
	{"name": "あおいぼうしの子", "shirt": Color(0.2, 0.55, 0.95),
		"pants": Color(0.25, 0.3, 0.55), "cap": true, "scale": 1.0},
	{"name": "あかいふくの子", "shirt": Color(0.92, 0.35, 0.4),
		"pants": Color(0.45, 0.3, 0.6), "cap": false, "scale": 0.95},
	{"name": "みどりのちいさい子", "shirt": Color(0.4, 0.85, 0.45),
		"pants": Color(0.95, 0.75, 0.3), "cap": true, "scale": 0.68},
	{"name": "むらさきの子", "shirt": Color(0.65, 0.45, 0.95),
		"pants": Color(0.3, 0.3, 0.45), "cap": false, "scale": 1.0},
	{"name": "サンタさん", "shirt": Color(0.85, 0.18, 0.18),
		"pants": Color(0.85, 0.18, 0.18), "cap": true, "scale": 1.05},
	{"name": "てんいんさん", "shirt": Color(0.25, 0.65, 0.6),
		"pants": Color(0.2, 0.3, 0.45), "cap": false, "scale": 1.0},
	{"name": "点検員", "shirt": Color(0.98, 0.55, 0.15),
		"pants": Color(0.18, 0.25, 0.45), "cap": false, "scale": 1.0,
		"inspector": true},
]
var _toy_box_sign: Label3D
var _login_bonus_path := "user://login_bonus.cfg"
var _christmas_gifts: Array = []
var _christmas_gift_sign: Label3D
var _christmas_gift_path := "user://christmas_gifts.cfg"
const CHRISTMAS_GIFT_ITEMS := [
	["🚂", "ミニ電車"], ["🎨", "スケッチブック"],
	["🧸", "くまのぬいぐるみ"], ["🍰", "いちごケーキ"],
	["⭐", "ほしのランプ"],
]
var _omikuji_path := "user://omikuji.cfg"
var _omikuji_sign: Label3D
var _omikuji_force_index := -1  # omikujitest only: pin the fortune drawn
const OMIKUJI_POS := Vector3(-8, 0, 33.4)  # the おみくじ box, north of the torii
const OMIKUJI_FORTUNES := [
	["大吉", "観覧車のてっぺんみたいに、いいことがいっぱい！"],
	["中吉", "たのしいことが次々くるよ"],
	["小吉", "小さなうれしいことがはじけるよ"],
	["吉", "ゆったり楽しい一年になるよ"],
	["末吉", "のんびり進めばいい景色が見えるよ"],
]
const LOGIN_ITEMS := [
	["🎈", "風船"], ["🍦", "アイス"], ["🍿", "ポップコーン"],
	["🧸", "ぬいぐるみ"], ["🚂", "ミニ電車"], ["🎡", "観覧車チケット"],
	["⭐", "金バッジ"],
]
var _former_warned := false
var _former_warned_floors := {}
var _elevator_selecting := false
var _board_block_timer := 0.0
var _elevator_select_index := 0
var _elevator_select_panel: ColorRect
var _elevator_select_label: Label
var _park_year := 2026
var _park_month := 12
var _park_day := 23
var _park_weekday := 3  # 0 Sunday .. 6 Saturday
const QUAKE_LEVELS := [
	{"name": "1", "strength": 0.12, "delay": 0, "duration": 6.0, "damage": 0.0},
	{"name": "2", "strength": 0.22, "delay": 0, "duration": 7.0, "damage": 0.0},
	{"name": "3", "strength": 0.35, "delay": 5, "duration": 8.0, "damage": 0.0},
	{"name": "4", "strength": 0.45, "delay": 15, "duration": 10.0, "damage": 0.2},
	{"name": "5弱", "strength": 0.7, "delay": 25, "duration": 12.0, "damage": 0.6},
	{"name": "5強", "strength": 1.0, "delay": 40, "duration": 14.0, "damage": 0.8},
	{"name": "6弱", "strength": 1.35, "delay": 60, "duration": 16.0, "damage": 1.0},
	{"name": "6強", "strength": 1.7, "delay": 90, "duration": 18.0, "damage": 1.0},
	{"name": "7", "strength": 2.2, "delay": 120, "duration": 22.0, "damage": 1.0},
]

const RESTAURANT_MENU := ["オムライス", "カレー", "ハンバーグ", "パフェ"]
const SNACK_MENU := ["プリン", "ショートケーキ", "オレンジジュース", "クッキー"]

const RAIL_STATIONS := [
	{"id": "park", "name": "ゆうえんち駅", "z": 80.0},
	{"id": "kouen", "name": "こうえん駅", "z": 1004.0},
	{"id": "town", "name": "まち駅", "z": 1946.0},
]

const ATTRACTIONS := [
	{"kind": "carousel", "name": "メリーゴーラウンド", "pos": Vector3(-30, 0, 18), "radius": 8.5},
	{"kind": "teacup", "name": "ティーカップ", "pos": Vector3(30, 0, 18), "radius": 8.0},
	{"kind": "swing", "name": "ブランコ塔", "pos": Vector3(34, 0, -14), "radius": 8.5},
	{"kind": "ferris", "name": "かんらんしゃ", "pos": Vector3(34, 0, -34), "radius": 8.0},
	{"kind": "coaster", "name": "ジェットコースター", "pos": Vector3(-18, 0, -31), "radius": 7.0},
	{"kind": "train", "name": "園内汽車", "pos": Vector3(0, 0, 42), "radius": 6.0},
	{"kind": "bumper", "name": "ゴーカート", "pos": Vector3(-35, 0, 43), "radius": 7.5},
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
	Engine.max_fps = 30
	camera.far = 600.0
	sun.directional_shadow_max_distance = 180.0
	_rng.seed = 20261214
	var today := Time.get_date_dict_from_system()
	_park_year = today["year"]
	_park_month = today["month"]
	_park_day = today["day"]
	_park_weekday = today["weekday"]
	_autotest = "autotest" in OS.get_cmdline_user_args() \
		or "bustest" in OS.get_cmdline_user_args() \
		or "omikujitest" in OS.get_cmdline_user_args()
	_sync_real_clock()
	# quitting runs the closing sequence first (Esc/Q or the window button)
	get_tree().auto_accept_quit = false
	_build_sfx()
	_build_park()
	_build_player()
	_build_coasters()
	_build_coaster_map_board()
	_build_npcs()
	_build_janitor()
	_build_quake_inspector()
	_build_fire()
	_quake_next = _rng.randf_range(300.0, 540.0)
	_build_weather()
	_build_hud()
	_build_spawn_map()
	_set_weather("sunny", false)
	_set_day_phase(_phase_for_minutes(_park_minutes))
	_update_analog_clocks()
	if not _autotest:
		_show_spawn_map()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	CameraServer.camera_feed_added.connect(_on_camera_feed_added)
	CameraServer.camera_feeds_updated.connect(_on_camera_feeds_updated)
	if "bustest" in OS.get_cmdline_user_args():
		_run_bus_test()
	elif "omikujitest" in OS.get_cmdline_user_args():
		_run_omikuji_test()
	elif _autotest:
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
	var biggest := maxf(size.x, maxf(size.y, size.z))
	if biggest < 0.8:
		mi.visibility_range_end = 70.0
	elif biggest < 2.0:
		mi.visibility_range_end = 150.0
	if biggest < 2.5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	if radius * 2.0 < 2.5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if radius < 0.4:
		mi.visibility_range_end = 70.0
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
	if height < 2.5 and radius < 1.25:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if radius < 0.2 and height < 1.0:
		mi.visibility_range_end = 70.0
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
	label.visibility_range_end = 220.0
	label.position = pos
	(parent if parent else self).add_child(label)
	return label


func _flat_sign(text: String, pos: Vector3, color: Color,
		parent: Node, scale := 0.5, rot_y := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 110
	label.pixel_size = 0.009 * scale
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color(1, 1, 1, 0.85)
	label.position = pos
	label.rotation.y = rot_y
	label.visibility_range_end = 160.0
	parent.add_child(label)
	return label


func _ground_sign(text: String, pos: Vector3, color: Color,
		scale := 0.62, board_color := Color(0.98, 0.98, 0.96),
		rot_y := 0.0) -> Node3D:
	# a sign board on poles that stand on the ground (pos.y is the
	# ground or platform surface), readable from both sides, so no
	# sign text floats in the air
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	var width := clampf(float(text.length()) * 0.92 * scale + 0.5,
		1.6, 9.0)
	var height := 1.15 * scale + 0.35
	var pole_xs := [0.0] if width < 3.2 else [-width / 3.0, width / 3.0]
	for pole_x in pole_xs:
		_solid_box(Vector3(pole_x, 1.2, 0), Vector3(0.16, 2.4, 0.16),
			Color(0.35, 0.38, 0.42), root)
		_box(root, Vector3(0.7, 0.12, 0.7), Vector3(pole_x, 0.06, 0),
			Color(0.55, 0.57, 0.6))
	_box(root, Vector3(width + 0.16, height + 0.16, 0.08),
		Vector3(0, 2.55, 0), color)
	_box(root, Vector3(width, height, 0.14), Vector3(0, 2.55, 0),
		board_color)
	_flat_sign(text, Vector3(0, 2.55, 0.1), color, root, scale, 0.0)
	_flat_sign(text, Vector3(0, 2.55, -0.1), color, root, scale, PI)
	_ground_signs.append([root, text])
	return root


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
	south_ground.position = Vector3(0, -0.5, 1035)
	add_child(south_ground)
	_box(south_ground, Vector3(132, 1, 1950), Vector3.ZERO, Color(0.4, 0.7, 0.42))
	var sgshape := CollisionShape3D.new()
	var sgbox := BoxShape3D.new()
	sgbox.size = Vector3(132, 1, 1950)
	sgshape.shape = sgbox
	south_ground.add_child(sgshape)
	# ground for the airport east of the park and 北遊園地 to the north
	var north_ground := StaticBody3D.new()
	north_ground.position = Vector3(60, -0.51, -140)
	add_child(north_ground)
	_box(north_ground, Vector3(270, 1, 500), Vector3.ZERO,
		Color(0.38, 0.69, 0.4))
	var ngshape := CollisionShape3D.new()
	var ngbox := BoxShape3D.new()
	ngbox.size = Vector3(270, 1, 500)
	ngshape.shape = ngbox
	north_ground.add_child(ngshape)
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
			if pos.z == 64.0 and pos.x >= -12.0 and pos.x <= 0.0:
				continue
			_solid_box(pos + Vector3(0, 0.55, 0),
				Vector3(3.9, 1.1, 0.5) if absf(pos.z) > 60 else Vector3(0.5, 1.1, 3.9),
				Color(0.3, 0.58, 0.34))
	# the south hedge jogs north around the station ramp instead of
	# cutting through it, leaving the exit path at x=0 open
	_solid_box(Vector3(-7.5, 0.55, 62.4), Vector3(12.0, 1.1, 0.5),
		Color(0.3, 0.58, 0.34))
	_solid_box(Vector3(-13.5, 0.55, 63.2), Vector3(0.5, 1.1, 1.9),
		Color(0.3, 0.58, 0.34))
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
	# the rising sun, shown in the east from 6:50
	_sun_disc = _sphere(self, 13.0, Vector3(260, -10, 0),
		Color(1.0, 0.72, 0.3), Vector3.ONE, true)
	_sun_disc.visible = false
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
	_build_athletic()
	_build_restaurant()
	_build_toilets()
	_build_map_board()
	_build_christmas_tree()
	_build_hatsumode()
	_build_santa()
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
	var gift_cfg := ConfigFile.new()
	gift_cfg.load(_christmas_gift_path)
	var opened_saved: Array = []
	if int(gift_cfg.get_value("gifts", "year", 0)) == _park_year:
		opened_saved = gift_cfg.get_value("gifts", "opened", [])
	for gi in gifts.size():
		var g: Array = gifts[gi]
		var gp := base + Vector3(float(g[0]), 0.4, float(g[1]))
		var gift_box := _box(self, Vector3(0.85, 0.8, 0.85), gp, g[2])
		var ribbon_a := _box(self, Vector3(0.9, 0.84, 0.22), gp, Color(1, 1, 1))
		var ribbon_b := _box(self, Vector3(0.22, 0.84, 0.9), gp, Color(1, 1, 1))
		var item: Array = CHRISTMAS_GIFT_ITEMS[gi]
		var item_sign := _sign("%s %s" % [item[0], item[1]],
			gp + Vector3(0, 1.15, 0), Color(0.85, 0.2, 0.25), null, 0.55)
		item_sign.visible = false
		var gift := {"pos": gp, "box": gift_box, "ribbons": [ribbon_a, ribbon_b],
			"item_sign": item_sign, "item": item, "opened": false}
		_christmas_gifts.append(gift)
		if gi in opened_saved:
			_apply_gift_opened(gift)
	_sign("メリークリスマス！", base + Vector3(4.4, 1.5, 0), Color(0.85, 0.2, 0.25))
	_christmas_gift_sign = _sign("🎁 プレゼント E/Yであける",
		base + Vector3(4.4, 0.65, 0), Color(0.85, 0.2, 0.25), null, 0.55)
	_update_gift_sign()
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


func _kadomatsu(pos: Vector3) -> void:
	# one 門松: three bamboo culms cut at different heights in a bucket,
	# pine balls around them, a straw rope band. Small collision so
	# nobody walks through it, clear of the torii opening.
	var bucket := Color(0.55, 0.4, 0.25)
	_cylinder(self, 0.42, 0.7, pos + Vector3(0, 0.35, 0), bucket, 0.36)
	_cylinder(self, 0.44, 0.13, pos + Vector3(0, 0.56, 0),
		Color(0.85, 0.72, 0.45))  # 縄巻き
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.6, 0)
	add_child(body)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.48
	cyl.height = 1.2
	shape.shape = cyl
	body.add_child(shape)
	var pine := Color(0.18, 0.5, 0.28)
	_sphere(self, 0.42, pos + Vector3(0, 0.82, 0), pine, Vector3(1, 0.8, 1))
	_sphere(self, 0.3, pos + Vector3(0.3, 0.7, 0.22), pine.lightened(0.08))
	_sphere(self, 0.3, pos + Vector3(-0.3, 0.7, -0.2), pine.darkened(0.05))
	var bamboo := Color(0.55, 0.8, 0.38)
	var culms := [[-0.24, 0.02, 2.3], [0.02, -0.16, 1.95], [0.27, 0.13, 1.62]]
	for culm in culms:
		var cx: float = culm[0]
		var cz: float = culm[1]
		var top: float = culm[2]
		_cylinder(self, 0.12, top - 0.5, pos + Vector3(cx, (top + 0.5) / 2.0, cz),
			bamboo)
		# diagonal cut: a pale slanted disc on top of each culm
		var cut := _cylinder(self, 0.125, 0.06, pos + Vector3(cx, top, cz),
			Color(0.85, 0.9, 0.6))
		cut.rotation.x = 0.55
		for node_y in [1.05, 1.5]:
			if node_y < top - 0.15:
				_cylinder(self, 0.135, 0.06, pos + Vector3(cx, node_y, cz),
					bamboo.darkened(0.15))


func _build_hatsumode() -> void:
	# Small 初詣 spot on the open grass west of the entrance path, east
	# of the Christmas tree. The spot first suggested (x=-9, z=43) is
	# inside the ぐるり森めいろ hedge (x -24..-8, z 41..54) and on the
	# visitor-car loop road (south leg z 38.5..45.5), so the torii sits
	# north of both at (-8, 36), facing the entrance: maze hedge north
	# wall z=40.65 is 4.65 m south, the loop-road paint ends at z=38.5
	# (2.05 m clear of the kadomatsu), the entrance path edge x=-3.5 is
	# 1.65 m east of the east kadomatsu, the lamp at (-6, 38) and the
	# flower bed at (-4.6, 35) stay clear, the garden train circle
	# (centre (0, 18), r=24) passes 4.3 m away, and the tree at
	# (-19, 34) is 11.2 m west. Nothing blocks the walk in.
	var base := Vector3(-8, 0, 36)
	# pale gravel apron under the whole spot (top y=0.09, above the
	# road paint it overlaps at the west edge, so no z-fighting)
	_box(self, Vector3(6.6, 0.08, 5.8), Vector3(-8, 0.05, 35.1),
		Color(0.93, 0.89, 0.8))
	var vermilion := Color(0.85, 0.2, 0.16)
	# torii pillars 2.4 m apart; collision r=0.24 leaves a 1.92 m
	# opening, far wider than the 0.72 m character
	for px in [-1.2, 1.2]:
		_cylinder(self, 0.18, 3.4, base + Vector3(px, 1.7, 0), vermilion)
		_cylinder(self, 0.3, 0.25, base + Vector3(px, 0.13, 0),
			Color(0.6, 0.6, 0.62))
		var body := StaticBody3D.new()
		body.position = base + Vector3(px, 1.7, 0)
		add_child(body)
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.24
		cyl.height = 3.4
		shape.shape = cyl
		body.add_child(shape)
	# 笠木 in two tiers + 貫 below, with a gold plaque between them
	_box(self, Vector3(4.9, 0.18, 0.5), base + Vector3(0, 3.78, 0),
		Color(0.35, 0.18, 0.14))
	_box(self, Vector3(4.6, 0.32, 0.42), base + Vector3(0, 3.53, 0), vermilion)
	_box(self, Vector3(3.6, 0.26, 0.34), base + Vector3(0, 2.72, 0), vermilion)
	_box(self, Vector3(0.5, 0.68, 0.12), base + Vector3(0, 3.13, 0.1),
		Color(0.95, 0.78, 0.3), true)
	# しめ縄 with three paper streamers under the 貫
	var rope := _cylinder(self, 0.06, 2.4, base + Vector3(0, 2.42, 0),
		Color(0.85, 0.72, 0.45))
	rope.rotation.z = PI / 2.0
	for rx in [-0.7, 0.0, 0.7]:
		_box(self, Vector3(0.16, 0.42, 0.04), base + Vector3(rx, 2.16, 0),
			Color(0.98, 0.97, 0.94))
	_sign("🎍 はつもうで", base + Vector3(0, 4.45, 0.4), Color(0.82, 0.18, 0.16))
	# 門松 flanking the torii, outside the pillars
	_kadomatsu(base + Vector3(-2.6, 0, 0))
	_kadomatsu(base + Vector3(2.6, 0, 0))
	# おみくじ box north of the torii, under a little roof
	var wood := Color(0.62, 0.44, 0.27)
	_solid_box(OMIKUJI_POS + Vector3(0, 0.75, 0), Vector3(1.5, 0.9, 0.9), wood)
	_box(self, Vector3(1.7, 0.14, 1.05), OMIKUJI_POS + Vector3(0, 1.27, 0),
		Color(0.45, 0.3, 0.18))
	_box(self, Vector3(0.7, 0.08, 0.18), OMIKUJI_POS + Vector3(0, 1.36, 0),
		Color(0.15, 0.12, 0.1))
	for px in [-0.85, 0.85]:
		_cylinder(self, 0.07, 2.2, OMIKUJI_POS + Vector3(px, 1.1, 0), wood)
	var roof := _box(self, Vector3(2.2, 0.14, 1.45),
		OMIKUJI_POS + Vector3(0, 2.28, 0), Color(0.7, 0.25, 0.2))
	roof.rotation.x = 0.12
	_sign("おみくじ", OMIKUJI_POS + Vector3(0, 1.78, 0.55),
		Color(0.82, 0.18, 0.16), null, 0.7)
	_omikuji_sign = _sign("", OMIKUJI_POS + Vector3(0, 2.85, 0.3),
		Color(0.82, 0.18, 0.16), null, 0.55)
	_update_omikuji_sign()


func _build_santa() -> void:
	# Santa's sleigh, hidden until it crosses the night sky once a day
	# (just after 19:05 park time). Pure scenery high above the tree:
	# no collision, so it can never block a route or a ride.
	_santa = Node3D.new()
	_santa.scale = Vector3.ONE * 1.35
	_santa.visible = false
	add_child(_santa)
	var red := Color(0.85, 0.16, 0.2)
	var gold := Color(1.0, 0.82, 0.3)
	# sleigh body, runners and a sack of presents (travels toward +x)
	_box(_santa, Vector3(3.4, 0.9, 1.7), Vector3(0, 0.75, 0), red)
	_box(_santa, Vector3(3.7, 0.28, 1.95), Vector3(0, 1.3, 0), gold, true)
	_box(_santa, Vector3(0.5, 1.1, 1.7), Vector3(1.75, 1.15, 0), red)
	for side in [-0.8, 0.8]:
		_box(_santa, Vector3(4.4, 0.14, 0.14), Vector3(0.2, 0.05, side), gold, true)
		for leg_x in [-1.3, 1.3]:
			_box(_santa, Vector3(0.14, 0.55, 0.14), Vector3(leg_x, 0.35, side), gold)
	_sphere(_santa, 0.85, Vector3(-1.15, 1.65, 0), Color(0.35, 0.6, 0.35),
		Vector3(1.0, 1.15, 1.0))
	_box(_santa, Vector3(0.7, 0.7, 0.7), Vector3(-0.55, 1.75, 0.45),
		Color(0.35, 0.6, 0.95))
	_box(_santa, Vector3(0.55, 0.55, 0.55), Vector3(-1.5, 2.25, -0.3),
		Color(0.95, 0.55, 0.85))
	# Santa: red suit, white beard, glowing hat trim
	_sphere(_santa, 0.62, Vector3(0.55, 1.75, 0), red, Vector3(1.0, 1.15, 1.0))
	_sphere(_santa, 0.42, Vector3(0.55, 2.75, 0), Color(0.98, 0.8, 0.66))
	_sphere(_santa, 0.4, Vector3(0.85, 2.45, 0), Color(1, 1, 1),
		Vector3(0.8, 1.2, 0.9))
	_cylinder(_santa, 0.46, 0.75, Vector3(0.45, 3.3, 0), red, 0.05)
	_sphere(_santa, 0.18, Vector3(0.45, 3.72, 0), Color(1, 1, 1),
		Vector3.ONE, true)
	for side in [-0.62, 0.62]:
		var arm := _box(_santa, Vector3(0.24, 1.05, 0.24),
			Vector3(1.05, 2.0, side), red)
		arm.rotation.z = -0.9
	# two reindeer ahead, the lead one with a glowing red nose
	for i in 2:
		var deer := Node3D.new()
		deer.position = Vector3(5.2 + i * 3.6, 0.55, -0.75 if i == 0 else 0.75)
		_santa.add_child(deer)
		var brown := Color(0.55, 0.38, 0.24)
		_sphere(deer, 0.72, Vector3.ZERO, brown, Vector3(1.45, 0.95, 0.85))
		_sphere(deer, 0.42, Vector3(1.25, 0.55, 0), brown,
			Vector3(1.25, 0.9, 0.85))
		_sphere(deer, 0.16, Vector3(1.85, 0.5, 0),
			Color(1.0, 0.2, 0.25) if i == 1 else Color(0.25, 0.18, 0.14),
			Vector3.ONE, i == 1)
		for side in [-0.3, 0.3]:
			var antler := _cylinder(deer, 0.06, 1.15,
				Vector3(1.05, 1.35, side), Color(0.85, 0.72, 0.5), 0.02)
			antler.rotation.z = 0.45
			antler.rotation.x = side * 0.8
			for leg_x in [-0.75, 0.75]:
				var leg := _box(deer, Vector3(0.18, 1.15, 0.18),
					Vector3(leg_x, -0.85, side), brown)
				leg.rotation.z = 0.55 if leg_x > 0.0 else -0.55
		_box(deer, Vector3(0.3, 0.5, 1.05), Vector3(0.55, 0.1, 0), red)
	# reins from Santa's hands to the deer, plus a trail of star sparkles
	for side in [-0.6, 0.6]:
		var rein := _box(_santa, Vector3(7.6, 0.05, 0.05),
			Vector3(5.1, 1.9, side), gold, true)
		rein.rotation.z = -0.06
	for i in 14:
		_sphere(_santa, 0.13, Vector3(-2.6 - i * 0.85,
			0.9 + sin(i * 1.7) * 0.55, sin(i * 2.3) * 0.8),
			gold, Vector3.ONE, true)


func _start_santa() -> void:
	if _santa_done or _santa_t >= 0.0:
		return
	_santa_done = true
	_santa_t = 0.0
	_santa.visible = true
	_play_sfx("chime", -4.0)
	_show_prompt("🎅 空を見て！ サンタのソリが遊園地の上を飛んでいます", 6.0)
	_update_santa(0.0)


func _update_santa(delta: float) -> void:
	if _santa_t < 0.0:
		return
	_santa_t += delta / 32.0
	if _santa_t >= 1.0:
		_santa_t = -1.0
		_santa.visible = false
		_launch_fireworks()
		_show_prompt("🎄 メリークリスマス！ ツリーの前で写真（Vキー）もどうぞ", 6.0)
		return
	# west to east over the Christmas tree (x=-19, z=34), gently bobbing
	var x := lerpf(-95.0, 95.0, _santa_t)
	_santa.position = Vector3(x, 27.0 + sin(_santa_t * TAU * 3.0) * 1.6, 30.0)
	_santa.rotation.z = sin(_santa_t * TAU * 3.0 + 0.6) * 0.05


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
		10:  # pudding
			_cylinder(_restaurant_food, 0.34, 0.34, Vector3(0, 0.32, 0),
				Color(0.98, 0.8, 0.42), 0.26)
			_cylinder(_restaurant_food, 0.35, 0.07, Vector3(0, 0.52, 0),
				Color(0.72, 0.42, 0.2), 0.3)
			_sphere(_restaurant_food, 0.12, Vector3(0, 0.66, 0),
				Color(1, 1, 1), Vector3(1, 0.7, 1))
			_sphere(_restaurant_food, 0.09, Vector3(0, 0.78, 0),
				Color(0.9, 0.2, 0.28))
		11:  # shortcake
			_cylinder(_restaurant_food, 0.38, 0.3, Vector3(0, 0.3, 0),
				Color(1, 0.96, 0.9))
			_cylinder(_restaurant_food, 0.39, 0.1, Vector3(0, 0.34, 0),
				Color(0.98, 0.72, 0.8))
			_sphere(_restaurant_food, 0.13, Vector3(0, 0.58, 0),
				Color(0.92, 0.25, 0.32), Vector3(1, 1.15, 1))
		12:  # orange juice
			_cylinder(_restaurant_food, 0.27, 0.62, Vector3(0, 0.44, 0),
				Color(0.98, 0.62, 0.18), 0.31)
			var straw := _cylinder(_restaurant_food, 0.035, 0.72,
				Vector3(0.12, 0.82, 0), Color(0.9, 0.3, 0.4))
			straw.rotation.z = -0.28
			_sphere(_restaurant_food, 0.14, Vector3(-0.3, 0.72, 0),
				Color(0.98, 0.55, 0.15), Vector3(1, 1, 0.35))
		13:  # cookies
			for cookie_pos in [Vector3(-0.22, 0.2, 0.1), Vector3(0.2, 0.2, -0.08),
					Vector3(0.02, 0.3, 0.16)]:
				_cylinder(_restaurant_food, 0.24, 0.09, cookie_pos,
					Color(0.82, 0.62, 0.38))
				_sphere(_restaurant_food, 0.045, cookie_pos + Vector3(0.08, 0.06, 0.05),
					Color(0.42, 0.26, 0.16))
				_sphere(_restaurant_food, 0.04, cookie_pos + Vector3(-0.07, 0.06, -0.04),
					Color(0.42, 0.26, 0.16))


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
	_snack_sign = _sign("🍮 おやつタイム 15:00〜16:00",
		center + Vector3(0, 3.9, 6.8), Color(0.95, 0.5, 0.25), null, 0.72)
	_snack_sign.visible = false
	for planter_x in [-6.5, 6.5]:
		_cylinder(self, 0.55, 0.55, center + Vector3(planter_x, 0.28, 6.2),
			Color(0.75, 0.45, 0.32))
		_sphere(self, 0.62, center + Vector3(planter_x, 0.85, 6.2),
			Color(0.35, 0.7, 0.4), Vector3(1, 0.75, 1))


func _build_toilets() -> void:
	# shopping-mall style toilet block east of the plaza: a men's room
	# with urinals and stalls, a women's room with stalls and a powder
	# counter, and a barrier-free multifunction room between/after them
	var center := Vector3(25, 0, 37)
	var wall := Color(0.97, 0.95, 0.9)
	var trim := Color(0.35, 0.65, 0.85)
	_box(self, Vector3(15.4, 0.16, 5.4), center + Vector3(0, 0.08, 0), Color(0.85, 0.88, 0.9))
	# back and side walls; partitions split men's / women's / multifunction
	_solid_box(center + Vector3(0, 1.8, -2.5), Vector3(15, 3.6, 0.4), wall)
	_solid_box(center + Vector3(-7.5, 1.8, 0), Vector3(0.4, 3.6, 5), wall)
	_solid_box(center + Vector3(7.5, 1.8, 0), Vector3(0.4, 3.6, 5), wall)
	for partition_x in [-2.5, 2.5]:
		_solid_box(center + Vector3(partition_x, 1.8, 0), Vector3(0.3, 3.6, 5), wall)
	# front wall with three entrances: men's, women's, multifunction
	for seg in [[-6.675, 1.65], [-2.5, 3.3], [2.575, 3.45], [6.85, 1.3]]:
		_solid_box(center + Vector3(seg[0], 1.8, 2.5), Vector3(seg[1], 3.6, 0.4), wall)
	for door_x in [-5.0, 0.0, 5.25]:
		_box(self, Vector3(2.0 if door_x > 3 else 1.7, 0.9, 0.4),
			center + Vector3(door_x, 3.15, 2.5), wall)
	# privacy screen just inside the women's entrance
	_solid_box(center + Vector3(0.9, 1.35, 1.55), Vector3(0.18, 2.7, 1.9),
		Color(0.98, 0.82, 0.88))
	# roof and signs, mall style
	_box(self, Vector3(16, 0.35, 6), center + Vector3(0, 3.8, 0), trim)
	_sign("トイレ", center + Vector3(0, 4.9, 2.8), trim)
	_sign("🚹 男性用", center + Vector3(-5.0, 3.15, 2.9), Color(0.25, 0.5, 0.95), null, 0.62)
	_sign("🚺 女性用", center + Vector3(0.0, 3.15, 2.9), Color(0.95, 0.4, 0.6), null, 0.62)
	_sign("♿ 多機能トイレ", center + Vector3(5.25, 3.15, 2.9), Color(0.2, 0.6, 0.35), null, 0.62)
	# the multifunction room keeps the sliding automatic door with lock:
	# approaching slides it open, entering closes and locks it, and
	# approaching from inside unlocks and opens it again
	var door_x := 5.25
	var door_w := 1.9
	var panel := Node3D.new()
	panel.position = center + Vector3(door_x, 0, 2.34)
	add_child(panel)
	_box(panel, Vector3(door_w, 2.5, 0.12), Vector3(0, 1.25, 0), Color(0.5, 0.85, 0.6))
	_box(panel, Vector3(door_w - 0.28, 1.05, 0.05), Vector3(0, 1.72, 0.08),
		Color(0.82, 0.94, 1.0))
	_box(panel, Vector3(0.1, 1.15, 0.06), Vector3(door_w / 2.0 - 0.18, 1.18, 0.1),
		Color(0.9, 0.92, 0.95))
	var indicator := _box(panel, Vector3(0.22, 0.22, 0.06),
		Vector3(door_w / 2.0 - 0.18, 1.95, 0.11), Color(0.3, 0.85, 0.4), true)
	_box(self, Vector3(door_w * 2.0 + 0.35, 0.16, 0.2),
		center + Vector3(door_x - door_w / 2.0, 2.62, 2.34), Color(0.55, 0.6, 0.66))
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
		"name": "多機能トイレ", "pos": center + Vector3(door_x, 0, 2.5),
		"panel": panel, "shape": shape, "indicator": indicator,
		"sensor": sensor, "status": status, "locked": false,
		"width": door_w, "closed_x": center.x + door_x,
		"open_x": center.x + door_x - door_w - 0.08,
		"open_amount": 0.0, "target_open": false,
		"min_x": center.x + 2.5, "max_x": center.x + 7.5,
		"auto_suppressed": false, "auto_buttons": auto_buttons,
	})
	# --- men's room: three urinals, two stalls, two sinks ---
	for i in 3:
		var ux := -6.6 + i * 1.15
		_box(self, Vector3(0.62, 1.05, 0.42), center + Vector3(ux, 0.95, -2.05),
			Color(0.98, 0.98, 1.0))
		_sphere(self, 0.3, center + Vector3(ux, 0.62, -1.92), Color(0.92, 0.95, 0.98),
			Vector3(1, 0.7, 0.8))
		_box(self, Vector3(0.08, 2.0, 0.55), center + Vector3(ux + 0.57, 1.0, -1.95),
			Color(0.8, 0.88, 0.94))
	_build_toilet_stall(center + Vector3(-3.55, 0, -1.35), "男性用", Color(0.45, 0.7, 0.98))
	_build_toilet_stall(center + Vector3(-3.55, 0, 0.85), "男性用", Color(0.45, 0.7, 0.98))
	for i in 2:
		_build_sink(center + Vector3(-6.9 + i * 1.5, 0, 1.55), 1.0)
	# --- women's room: three stalls, two sinks and a powder counter ---
	for i in 3:
		_build_toilet_stall(center + Vector3(-1.65 + i * 1.65, 0, -1.35),
			"女性用", Color(0.98, 0.65, 0.8))
	for i in 2:
		_build_sink(center + Vector3(-1.7 + i * 1.5, 0, 1.55), 1.0)
	_box(self, Vector3(1.7, 0.14, 0.75), center + Vector3(1.55, 0.92, 1.5),
		Color(0.98, 0.9, 0.92))
	_box(self, Vector3(1.6, 1.15, 0.08), center + Vector3(1.55, 1.85, 1.82),
		Color(0.85, 0.92, 0.98))
	_sign("パウダー", center + Vector3(1.55, 2.65, 1.75), Color(0.9, 0.45, 0.6), null, 0.42)
	for i in 2:
		_cylinder(self, 0.3, 0.12, center + Vector3(1.15 + i * 0.85, 0.5, 1.05),
			Color(0.95, 0.6, 0.7))
		_cylinder(self, 0.06, 0.5, center + Vector3(1.15 + i * 0.85, 0.25, 1.05),
			Color(0.55, 0.5, 0.55))
	# --- multifunction room: toilet with grab bars, sink, baby seat,
	# changing table and an emergency call button ---
	var mf := center + Vector3(5.25, 0, 0)
	_build_toilet_fixture(mf + Vector3(-1.15, 0, -1.55), "多機能トイレ")
	for bar_x in [-1.95, -0.35]:
		var bar := _cylinder(self, 0.05, 1.1, mf + Vector3(bar_x, 0.85, -1.55),
			Color(0.75, 0.78, 0.82))
		bar.rotation.x = PI / 2.0
	_build_sink(mf + Vector3(1.35, 0, -1.7), 1.0)
	# baby seat on the wall and a folding changing table
	_box(self, Vector3(0.75, 0.95, 0.45), mf + Vector3(1.75, 1.15, 0.4),
		Color(0.98, 0.8, 0.45))
	_sign("ベビーシート", mf + Vector3(1.75, 1.95, 0.4), Color(0.9, 0.55, 0.2), null, 0.4)
	_box(self, Vector3(1.7, 0.14, 0.85), mf + Vector3(-1.15, 0.95, 1.15),
		Color(0.85, 0.92, 0.98))
	_sign("おむつ替え", mf + Vector3(-1.15, 1.6, 1.15), Color(0.3, 0.55, 0.85), null, 0.42)
	# emergency call button beside the toilet
	_box(self, Vector3(0.44, 0.58, 0.08), mf + Vector3(-1.95, 1.35, -2.24),
		Color(0.75, 0.25, 0.2))
	_cylinder(self, 0.14, 0.08, mf + Vector3(-1.95, 1.35, -2.17),
		Color(0.95, 0.25, 0.2), -1.0, true).rotation.x = PI / 2.0
	_sign("非常呼出", mf + Vector3(-1.95, 1.85, -2.12), Color(0.85, 0.25, 0.2), null, 0.38)
	_sign("♿", mf + Vector3(1.9, 1.9, 2.9), Color(0.2, 0.6, 0.35))


func _build_sink(pos: Vector3, k: float) -> void:
	_box(self, Vector3(1.0 * k, 0.18, 0.7), pos + Vector3(0, 0.85 * k, 0),
		Color(0.98, 0.98, 1.0))
	_cylinder(self, 0.16, 0.8 * k, pos + Vector3(0, 0.4 * k, 0), Color(0.9, 0.92, 0.95))
	_box(self, Vector3(0.9 * k, 1.1 * k, 0.08), pos + Vector3(0, 1.9 * k, -0.3),
		Color(0.75, 0.9, 0.98))
	_cylinder(self, 0.045, 0.35, pos + Vector3(0, 1.12, -0.22), Color(0.7, 0.74, 0.8))


func _build_toilet_fixture(pos: Vector3, room_name: String) -> void:
	# toilet with tank, bowl water and the automatic flush button
	_box(self, Vector3(0.9, 0.75, 0.35), pos + Vector3(0, 0.85, -0.5),
		Color(0.98, 0.98, 1.0))
	_cylinder(self, 0.34, 0.45, pos + Vector3(0, 0.32, 0), Color(0.98, 0.98, 1.0))
	_sphere(self, 0.36, pos + Vector3(0, 0.58, 0.05), Color(0.92, 0.95, 0.98),
		Vector3(1, 0.45, 1.25))
	var water := Node3D.new()
	water.position = pos + Vector3(0, 0.68, 0.05)
	add_child(water)
	_cylinder(water, 0.24, 0.04, Vector3.ZERO, Color(0.45, 0.75, 0.98))
	for i in 3:
		var foam_angle := TAU * float(i) / 3.0
		_sphere(water, 0.07,
			Vector3(cos(foam_angle) * 0.15, 0.04, sin(foam_angle) * 0.15),
			Color(1, 1, 1), Vector3(1, 0.45, 1))
	var button_pos := pos + Vector3(0.82, 1.35, -0.69)
	_box(self, Vector3(0.44, 0.58, 0.08), button_pos, Color(0.2, 0.35, 0.55))
	var flush_button := _cylinder(self, 0.15, 0.08,
		button_pos + Vector3(0, 0, 0.07), Color(0.35, 0.75, 0.98), -1.0, true)
	flush_button.rotation.x = PI / 2.0
	_sign("流す", button_pos + Vector3(0, 0.48, 0.12), Color(0.2, 0.5, 0.85), null, 0.38)
	_toilet_flush_buttons.append({
		"name": room_name, "pos": button_pos, "button": flush_button,
		"water": water, "timer": 0.0, "flush_count": 0,
	})


func _build_toilet_stall(pos: Vector3, room_name: String, door_color: Color) -> void:
	# a stall with side partitions and a door left ajar so the player
	# can walk in; the toilet sits at the back of the stall
	for side in [-0.82, 0.82]:
		_solid_box(pos + Vector3(side, 1.15, -0.55), Vector3(0.1, 2.3, 1.7),
			Color(0.88, 0.9, 0.92))
	# door on a hinge at the west partition: open flat while vacant,
	# and the player can close and lock it from inside with E/Y
	var pivot := Node3D.new()
	pivot.position = pos + Vector3(-0.77, 0, 0.3)
	pivot.rotation.y = -PI / 2.0
	add_child(pivot)
	_box(pivot, Vector3(1.5, 2.15, 0.08), Vector3(0.75, 1.12, 0), door_color)
	_sphere(pivot, 0.07, Vector3(1.35, 1.1, 0.1), Color(0.85, 0.88, 0.92))
	var body := StaticBody3D.new()
	pivot.add_child(body)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.5, 2.15, 0.14)
	shape.shape = box_shape
	shape.position = Vector3(0.75, 1.12, 0)
	shape.disabled = true
	body.add_child(shape)
	var status := _sign("空き", pos + Vector3(0, 2.45, 0.42),
		Color(0.25, 0.75, 0.35), null, 0.42)
	_toilet_stalls.append({
		"room": room_name, "pos": pos, "pivot": pivot, "shape": shape,
		"status": status, "locked": false, "angle": -PI / 2.0,
	})
	_build_toilet_fixture(pos + Vector3(0, 0, -0.2), room_name)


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
	_box(self, Vector3(9, 0.35, 3.4), Vector3(0, 0.18, 45.4), Color(0.96, 0.85, 0.55))
	_build_loco_crossing(center)
	_build_loco_depot()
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
			for steam_i in 6:
				var puff := _sphere(car, 0.28, Vector3(0, 2.6, -1.25),
					Color(0.97, 0.98, 1.0, 0.55))
				_train_steam.append({"node": puff,
					"phase": float(steam_i) / 6.0})
			_box(car, Vector3(1.7, 1.5, 1.1), Vector3(0, 1.5, 1.0), Color(0.92, 0.45, 0.4))
			_box(car, Vector3(2.0, 0.16, 1.4), Vector3(0, 2.35, 1.0), Color(0.5, 0.35, 0.22))
		else:
			_box(car, Vector3(1.7, 0.9, 3.2), Vector3(0, 1.1, 0), Color(0.98, 0.94, 0.86))
			_box(car, Vector3(2.0, 0.16, 3.6), Vector3(0, 1.95, 0), car_colors[i])
			for px in [-0.8, 0.8]:
				for pz in [-1.5, 1.5]:
					_cylinder(car, 0.06, 0.9, Vector3(px, 1.5, pz), Color(0.5, 0.4, 0.3))
		for wx in [-0.45, 0.45]:
			for wz in [-1.25, 1.25]:
				var wheel := _cylinder(car, 0.36, 0.14, Vector3(wx, 0.36, wz), Color(0.25, 0.25, 0.3))
				wheel.rotation.z = PI / 2.0
		_train_cars.append(car)
	_update_train()


const LOCO_CROSSING_ANGLES := [0.0, 0.57, -0.57, PI / 2.0,
	-PI / 2.0, PI]


func _build_loco_crossing(center: Vector3) -> void:
	# Safety fences and level crossings all the way around the
	# steam locomotive ring. Fences run along both sides of the
	# whole circular track, with openings only at the six level
	# crossings: the entrance path (south), the visitor-car road
	# (south-east and south-west), the teacup path (east), the
	# carousel path (west) and the north path.
	var fence_color := Color(0.32, 0.58, 0.4, 0.55)
	for fence_r in [22.3, 25.7]:
		for i in 160:
			var a := TAU * float(i) / 160.0
			var in_opening := false
			for crossing_a in LOCO_CROSSING_ANGLES:
				var diff := absf(fmod(a - crossing_a + PI, TAU) - PI)
				if diff < 0.15:
					in_opening = true
			if in_opening:
				continue
			var pos := center + Vector3(sin(a) * fence_r, 0,
				cos(a) * fence_r)
			var panel := _solid_box(pos + Vector3(0, 0.75, 0),
				Vector3(1.05, 1.5, 0.1), fence_color)
			panel.rotation.y = a
			_loco_fence_panels.append(panel)
			var rail := _box(self, Vector3(1.05, 0.1, 0.16),
				pos + Vector3(0, 1.55, 0), Color(0.25, 0.45, 0.32))
			rail.rotation.y = a
			if i % 4 == 0:
				_cylinder(self, 0.07, 1.65, pos + Vector3(0, 0.82, 0),
					Color(0.3, 0.42, 0.34))
	for crossing_a in LOCO_CROSSING_ANGLES:
		_build_one_loco_crossing(center, crossing_a)
	_update_loco_crossing(0.0)


func _build_one_loco_crossing(center: Vector3, angle: float) -> void:
	# one level crossing, built in local space: +z is radially
	# outward, +x is the direction the locomotive travels
	var node := Node3D.new()
	node.position = center + Vector3(sin(angle) * 24.0, 0,
		cos(angle) * 24.0)
	node.rotation.y = angle
	add_child(node)
	var crossing := {"angle": angle, "t": 0.0, "active": false,
		"arms": [], "lamps": []}
	# crossing deck over the track
	_box(node, Vector3(4.6, 0.1, 6.8), Vector3(0, 0.13, 0),
		Color(0.62, 0.48, 0.34))
	for stripe_x in [-2.15, 2.15]:
		_box(node, Vector3(0.28, 0.12, 6.8), Vector3(stripe_x, 0.15, 0),
			Color(0.98, 0.85, 0.3))
	# crossing signals with flashing lamps, one on each side
	for sig in [Vector3(3.4, 0, 3.2), Vector3(-3.4, 0, -3.2)]:
		_cylinder(node, 0.09, 3.4, sig + Vector3(0, 1.7, 0),
			Color(0.35, 0.38, 0.42))
		for cross_rot in [-0.7, 0.7]:
			var cross := _box(node, Vector3(1.5, 0.24, 0.08),
				sig + Vector3(0, 3.35, 0), Color(0.98, 0.8, 0.15))
			cross.rotation.z = cross_rot
		_box(node, Vector3(1.15, 0.55, 0.18), sig + Vector3(0, 2.55, 0),
			Color(0.16, 0.17, 0.2))
		for lamp_i in 2:
			var lamp_pos: Vector3 = sig + Vector3(
				-0.3 + float(lamp_i) * 0.6, 2.55,
				0.16 if sig.z > 0.0 else -0.16)
			_sphere(node, 0.17, lamp_pos, Color(0.45, 0.12, 0.1))
			var bright := _sphere(node, 0.19, lamp_pos,
				Color(1.0, 0.18, 0.12), Vector3.ONE, true)
			bright.visible = false
			crossing["lamps"].append(bright)
			_loco_crossing_lamps.append(bright)
	# barrier arms across the path on both sides of the track
	for arm_def in [[Vector3(2.9, 0, 2.9), -1.0],
			[Vector3(-2.9, 0, -2.9), 1.0]]:
		var pivot_pos: Vector3 = arm_def[0]
		var dir := float(arm_def[1])
		_solid_box(pivot_pos + Vector3(0, 0.55, 0),
			Vector3(0.55, 1.1, 0.55), Color(0.98, 0.8, 0.15), node)
		var pivot := Node3D.new()
		pivot.position = pivot_pos + Vector3(0, 1.08, 0)
		node.add_child(pivot)
		for seg_i in 6:
			_box(pivot, Vector3(0.9, 0.16, 0.1),
				Vector3(dir * (0.45 + float(seg_i) * 0.9), 0, 0),
				Color(0.95, 0.25, 0.2) if seg_i % 2 == 0
				else Color(0.98, 0.98, 0.98))
		var arm_body := StaticBody3D.new()
		pivot.add_child(arm_body)
		var arm_shape := CollisionShape3D.new()
		var arm_box := BoxShape3D.new()
		arm_box.size = Vector3(5.4, 0.18, 0.12)
		arm_shape.shape = arm_box
		arm_shape.position = Vector3(dir * 2.7, 0, 0)
		arm_body.add_child(arm_shape)
		var arm := {"pivot": pivot, "dir": dir}
		crossing["arms"].append(arm)
		_loco_crossing_arms.append(arm)
	_sign("🚂 踏切", Vector3(5.4, 3.7, 3.4), Color(0.85, 0.25, 0.15),
		node, 0.65)
	if angle == 0.0:
		_sign("⚠️ 汽車が来たら止まってね", Vector3(-5.8, 3.3, -2.6),
			Color(0.85, 0.25, 0.15), node, 0.6)
	_loco_crossings.append(crossing)


func _update_loco_crossing(delta: float) -> void:
	# at every crossing, barriers come down and the lamps flash
	# while any part of the locomotive train is passing it
	# on the depot spur the train angle no longer means a ring
	# position, so judge by the cars' real distance there;
	# otherwise the north crossing before the depot would ring
	# the whole time the train is inside the garage
	var on_ring := _loco_depot_state == "ring" \
		or (_loco_depot_state == "returning" and _loco_route_q < 0.0) \
		or (_loco_depot_state == "leaving" and _loco_route_q <= -8.16)
	for crossing in _loco_crossings:
		var active := false
		if on_ring:
			for i in 3:
				var a := fmod(_train_angle - float(i) * 0.17
					- float(crossing["angle"]) + PI, TAU) - PI
				if a > -0.65 and a < 0.45:
					active = true
		else:
			var cpos := _loco_point(float(crossing["angle"]), 24.0)
			for car in _train_cars:
				if car.position.distance_to(cpos) < 7.0:
					active = true
		crossing["active"] = active
		crossing["t"] = move_toward(float(crossing["t"]),
			1.0 if active else 0.0, delta * 1.4)
		for arm in crossing["arms"]:
			(arm["pivot"] as Node3D).rotation.z = \
				float(arm["dir"]) * (1.0 - float(crossing["t"])) * 1.35
		for lamp_i in crossing["lamps"].size():
			(crossing["lamps"][lamp_i] as Node3D).visible = active \
				and int(_elapsed * 2.2 + float(lamp_i % 2)) % 2 == 0
	if not _loco_crossings.is_empty():
		_loco_crossing_active = bool(_loco_crossings[0]["active"])
		_loco_crossing_t = float(_loco_crossings[0]["t"])
	# crossing bell: while a crossing is active and the player is
	# near it, ring カンカン alternating two tones; louder up close,
	# silent far away so it does not ring over the whole park
	_loco_bell_timer -= delta
	var nearest := 9999.0
	for crossing in _loco_crossings:
		if _player == null:
			break
		if bool(crossing["active"]):
			var cpos := _loco_point(float(crossing["angle"]), 24.0)
			nearest = minf(nearest,
				_player.position.distance_to(cpos))
	if nearest < 55.0 and _loco_bell_timer <= 0.0 \
			and not _loco_disaster_stopped \
			and _loco_depot_state != "depot":
		_loco_bell_timer = 0.55
		_loco_bell_hi = not _loco_bell_hi
		_loco_bell_count += 1
		var vol := lerpf(-4.0, -20.0, clampf(nearest / 55.0, 0.0, 1.0))
		_play_sfx("bell_hi" if _loco_bell_hi else "bell_lo", vol)


func _loco_angle_diff(a: float, b: float) -> float:
	return absf(fmod(a - b + PI, TAU) - PI)


func _loco_point(angle: float, radius: float) -> Vector3:
	return Vector3(sin(angle) * radius, 0,
		18.0 + cos(angle) * radius)


func _loco_barriers_down(angle: float) -> bool:
	for crossing in _loco_crossings:
		if _loco_angle_diff(float(crossing["angle"]), angle) < 0.01:
			return bool(crossing["active"])
	return false


func _loco_effective_goal(pos: Vector3, goal: Vector3) -> Vector3:
	# The fences around the locomotive ring bind everyone on foot,
	# not just the player: guests, staff, Kenta and the friends may
	# only cross the ring at one of the six level crossings, and
	# they wait before the fence while its barriers are down.
	# Returns the goal itself when the straight way is legal, an
	# intermediate crossing/arc point when it is not, or pos itself
	# when the walker should wait for the locomotive to pass.
	var p := Vector2(pos.x, pos.z - 18.0)
	var g := Vector2(goal.x, goal.z - 18.0)
	var rp := p.length()
	var rg := g.length()
	if rp < 21.7 and rg < 21.7:
		return goal  # both inside the inner fence
	var seg := g - p
	var seg_len2 := seg.length_squared()
	if seg_len2 < 0.001:
		return goal
	var t_closest := clampf(-p.dot(seg) / seg_len2, 0.0, 1.0)
	if (p + seg * t_closest).length() >= 26.3:
		return goal  # the straight way never reaches the outer fence
	# where does the straight way cross the middle of the ring?
	var cross_angle := 999.0
	var b := 2.0 * p.dot(seg)
	var c := p.length_squared() - 576.0
	var disc := b * b - 4.0 * seg_len2 * c
	if disc >= 0.0:
		var sq := sqrt(disc)
		for tt in [(-b - sq) / (2.0 * seg_len2),
				(-b + sq) / (2.0 * seg_len2)]:
			if tt >= 0.0 and tt <= 1.0:
				var pt: Vector2 = p + seg * float(tt)
				cross_angle = atan2(pt.x, pt.y)
				break
	if cross_angle < 900.0:
		for ca in LOCO_CROSSING_ANGLES:
			if _loco_angle_diff(cross_angle, ca) < 0.11:
				# through the gap: wait before the fence while
				# the barriers are down, unless already inside
				# the crossing band (then clear it)
				var near_gap := _loco_angle_diff(
					atan2(p.x, p.y), ca) < 0.35
				if _loco_barriers_down(ca) and near_gap \
						and ((rp > 17.0 and rp < 21.7) \
						or (rp > 26.3 and rp < 31.0)):
					return pos
				return goal
	if rp >= 21.7 and rp <= 26.3:
		# inside the fenced band: leave through the nearest gap
		var my_angle := atan2(p.x, p.y)
		var best := 0.0
		var best_d := 999.0
		for ca in LOCO_CROSSING_ANGLES:
			var d := _loco_angle_diff(my_angle, ca)
			if d < best_d:
				best_d = d
				best = ca
		if best_d < 0.16:
			# in the gap corridor: keep going radially out/in
			return _loco_point(best, 28.5 if rg > 26.3 else 19.5)
		return _loco_point(best, 24.0)
	if rp < 21.7 and rg > 26.3:
		# inside to outside: via the crossing that costs least
		var best_ca := 0.0
		var best_cost := 1e9
		for ca in LOCO_CROSSING_ANGLES:
			var cost := pos.distance_to(_loco_point(ca, 19.5)) \
				+ _loco_point(ca, 28.5).distance_to(goal)
			if cost < best_cost:
				best_cost = cost
				best_ca = ca
		if pos.distance_to(_loco_point(best_ca, 19.5)) > 1.6 \
				and not (rp > 18.0 and _loco_angle_diff(
					atan2(p.x, p.y), best_ca) < 0.2):
			return _loco_point(best_ca, 19.5)
		if _loco_barriers_down(best_ca):
			return pos  # wait at the inner approach
		return _loco_point(best_ca, 28.5)
	if rp > 26.3 and rg < 21.7:
		# outside to inside: the same, mirrored
		var best_ca2 := 0.0
		var best_cost2 := 1e9
		for ca in LOCO_CROSSING_ANGLES:
			var cost := pos.distance_to(_loco_point(ca, 28.5)) \
				+ _loco_point(ca, 19.5).distance_to(goal)
			if cost < best_cost2:
				best_cost2 = cost
				best_ca2 = ca
		if pos.distance_to(_loco_point(best_ca2, 28.5)) > 1.6 \
				and not (rp < 30.0 and _loco_angle_diff(
					atan2(p.x, p.y), best_ca2) < 0.2):
			return _loco_point(best_ca2, 28.5)
		if _loco_barriers_down(best_ca2):
			return pos  # wait at the outer approach
		return _loco_point(best_ca2, 19.5)
	if rp > 26.3 and rg > 26.3:
		# outside to outside, but the straight way cuts across the
		# ring: walk around the outside of the fence instead
		var a_from := atan2(p.x, p.y)
		var diff := fmod(atan2(g.x, g.y) - a_from + PI, TAU) - PI
		return _loco_point(a_from + clampf(diff, -0.35, 0.35), 28.5)
	return goal


func _loco_dir(pos: Vector3, goal: Vector3,
		root: Node3D = null) -> Vector3:
	# walking direction that obeys the locomotive fences (and the
	# fountain); Vector3.ZERO means wait for the barriers to rise
	var eff := _loco_effective_goal(pos, goal)
	var d := eff - pos
	d.y = 0.0
	if d.length() < 0.05:
		return Vector3.ZERO
	return _steer_around_fountain(pos, d.normalized(), root)


func _build_loco_depot() -> void:
	# 🚂 機関車の車庫 north-west of the ring. A spur leaves the ring
	# at the north crossing (where the locomotive already heads
	# west), curves north-west and runs straight into the garage.
	var p0 := Vector3(0, 0.12, -6)
	var p1 := Vector3(-7, 0.12, -6)
	var p2 := Vector3(-7, 0.12, -14.5)
	var p3 := Vector3(-14, 0.12, -14.5)
	_loco_spur_points.clear()
	for i in 25:
		var t := float(i) / 24.0
		var u := 1.0 - t
		_loco_spur_points.append(
			u * u * u * p0 + 3.0 * u * u * t * p1
			+ 3.0 * u * t * t * p2 + t * t * t * p3)
	for straight_x in [-17.0, -20.0, -24.5]:
		_loco_spur_points.append(Vector3(straight_x, 0.12, -14.5))
	_loco_spur_lengths.clear()
	_loco_spur_total = 0.0
	for i in _loco_spur_points.size():
		if i > 0:
			_loco_spur_total += _loco_spur_points[i].distance_to(
				_loco_spur_points[i - 1])
		_loco_spur_lengths.append(_loco_spur_total)
	# spur track: sleepers and two rails following the curve
	var spur_d := 0.0
	while spur_d <= _loco_spur_total:
		var pose := _loco_spur_sample(spur_d)
		var pos: Vector3 = pose[0]
		var tangent: Vector3 = pose[1]
		var sleeper := _box(self, Vector3(0.42, 0.1, 1.5),
			pos + Vector3(0, -0.02, 0), Color(0.58, 0.44, 0.3))
		sleeper.rotation.y = atan2(-tangent.z, tangent.x)
		spur_d += 0.9
	for i in range(1, _loco_spur_points.size()):
		var a := _loco_spur_points[i - 1]
		var b := _loco_spur_points[i]
		var tangent := (b - a).normalized()
		var side := Vector3(-tangent.z, 0, tangent.x)
		for rail_side in [-0.45, 0.45]:
			var rail := _box(self,
				Vector3(a.distance_to(b) + 0.08, 0.1, 0.12),
				(a + b) * 0.5 + side * rail_side + Vector3(0, 0.06, 0),
				Color(0.6, 0.62, 0.68))
			rail.rotation.y = atan2(-tangent.z, tangent.x)
	# safety fences along the spur outside the garage, so the
	# closing-time run into the depot is fenced like the ring
	var fence_d := 4.0
	while fence_d < _loco_spur_total - 11.0:
		var pose := _loco_spur_sample(fence_d)
		var pos: Vector3 = pose[0]
		var tangent: Vector3 = pose[1]
		var side := Vector3(-tangent.z, 0, tangent.x)
		for fence_side in [-2.25, 2.25]:
			var panel := _solid_box(
				pos + side * fence_side + Vector3(0, 0.75, 0),
				Vector3(1.05, 1.5, 0.1), Color(0.32, 0.58, 0.4, 0.55))
			panel.rotation.y = atan2(-tangent.z, tangent.x)
			_loco_fence_panels.append(panel)
		fence_d += 1.05
	# the garage itself: long enough for the locomotive and both cars
	var root := Node3D.new()
	root.position = Vector3(-21, 0, -14.5)
	add_child(root)
	_loco_depot = root
	var wall := Color(0.72, 0.62, 0.5)
	var trim := Color(0.35, 0.6, 0.4)
	_solid_box(Vector3(0, 0.05, 0), Vector3(15, 0.1, 7.4),
		Color(0.78, 0.79, 0.8), root)
	_solid_box(Vector3(-7.2, 2.2, 0), Vector3(0.4, 4.4, 6.8), wall, root)
	for side_z in [-3.2, 3.2]:
		_solid_box(Vector3(0, 2.2, side_z), Vector3(14.4, 4.4, 0.4),
			wall, root)
		for win_x in [-4.5, 0.0, 4.5]:
			_box(root, Vector3(2.0, 1.2, 0.1),
				Vector3(win_x, 3.0, side_z + signf(side_z) * 0.24),
				Color(0.75, 0.9, 0.98), true)
	# east front wall either side of the doorway, with a lintel above
	for front_z in [-2.45, 2.45]:
		_solid_box(Vector3(7.2, 2.2, front_z), Vector3(0.4, 4.4, 1.9),
			wall, root)
	_solid_box(Vector3(7.2, 3.95, 0), Vector3(0.4, 0.9, 3.2), wall, root)
	_box(root, Vector3(15.4, 0.45, 7.8), Vector3(0, 4.65, 0), trim)
	_box(root, Vector3(15.4, 0.35, 0.5), Vector3(0, 4.35, -3.55), trim)
	_box(root, Vector3(15.4, 0.35, 0.5), Vector3(0, 4.35, 3.55), trim)
	_flat_sign("🚂 機関車の車庫", Vector3(7.48, 4.0, 0), trim, root, 0.72,
		PI / 2.0)
	_flat_sign("🚂 機関車の車庫", Vector3(0, 4.0, 3.48), trim, root, 0.72, 0.0)
	# shutter door that rolls up for the train and down behind it
	_loco_depot_door = Node3D.new()
	_loco_depot_door.position = Vector3(7.15, 0, 0)
	root.add_child(_loco_depot_door)
	_solid_box(Vector3(0, 1.7, 0), Vector3(0.18, 3.4, 3.2),
		Color(0.55, 0.62, 0.68), _loco_depot_door)
	for stripe_y in [0.7, 1.5, 2.3, 3.1]:
		_box(_loco_depot_door, Vector3(0.06, 0.16, 3.2),
			Vector3(0.12, stripe_y, 0), Color(0.42, 0.48, 0.54))
	# inside: shelves, coal, tools and a warm light for the night
	for shelf_z in [-2.65, 2.65]:
		_box(root, Vector3(8.0, 0.16, 0.7), Vector3(-2, 1.5, shelf_z),
			Color(0.62, 0.42, 0.26))
		for i in 5:
			_box(root, Vector3(0.8, 0.65, 0.55),
				Vector3(-5.2 + float(i) * 1.6, 1.9, shelf_z),
				[Color(0.9, 0.5, 0.35), Color(0.45, 0.65, 0.9),
				Color(0.95, 0.8, 0.35)][i % 3])
	_sphere(root, 1.15, Vector3(-5.8, 0.45, 2.35), Color(0.16, 0.16, 0.18),
		Vector3(1.25, 0.62, 1.0))
	_cylinder(root, 0.55, 1.7, Vector3(5.9, 0.85, -2.45),
		Color(0.45, 0.65, 0.85))
	_box(root, Vector3(3.2, 0.12, 1.0), Vector3(0, 4.25, 0),
		Color(1.0, 0.92, 0.7), true)
	var depot_light := OmniLight3D.new()
	depot_light.position = Vector3(0, 3.7, 0)
	depot_light.light_color = Color(1.0, 0.9, 0.72)
	depot_light.light_energy = 0.8
	depot_light.omni_range = 12.0
	depot_light.shadow_enabled = false
	root.add_child(depot_light)
	_ground_sign("🚂 機関車の車庫", Vector3(-10.5, 0, -10.8), trim, 0.58)


func _loco_spur_sample(distance: float) -> Array:
	var d := clampf(distance, 0.0, _loco_spur_total)
	for i in range(1, _loco_spur_points.size()):
		if d <= _loco_spur_lengths[i] or i == _loco_spur_points.size() - 1:
			var seg_len := maxf(_loco_spur_lengths[i]
				- _loco_spur_lengths[i - 1], 0.001)
			var t := clampf((d - _loco_spur_lengths[i - 1]) / seg_len,
				0.0, 1.0)
			var pos := _loco_spur_points[i - 1].lerp(
				_loco_spur_points[i], t)
			var tangent := (_loco_spur_points[i]
				- _loco_spur_points[i - 1]).normalized()
			return [pos, tangent]
	return [_loco_spur_points[-1], Vector3(-1, 0, 0)]


func _loco_car_pose(route_q: float) -> Array:
	# route_q is metres along the combined ring + spur path from
	# the north junction: negative is still on the ring, positive
	# is on the spur into the garage
	if route_q < 0.0:
		var a := PI + route_q / 24.0
		return [Vector3(sin(a) * 24.0, 0.12, 18 + cos(a) * 24.0),
			a - PI / 2.0]
	var pose := _loco_spur_sample(route_q)
	var tangent: Vector3 = pose[1]
	return [pose[0], atan2(-tangent.x, -tangent.z)]


func _start_loco_return() -> void:
	if _loco_derailed:
		return
	if _loco_depot_state == "depot" or _loco_depot_state == "returning":
		return
	if _loco_depot_state == "ring":
		var forward := fmod(PI - fmod(_train_angle, TAU) + TAU, TAU)
		_loco_route_q = -forward * 24.0
	_loco_depot_state = "returning"
	_loco_depot_announced = false
	_loco_return_derailed = false
	_loco_return_for_rain = _loco_rain_suspended \
		and not _closing and not _closed


func _start_loco_leaving() -> void:
	if _loco_depot_state != "depot":
		return
	_loco_depot_state = "leaving"
	_loco_route_q = _loco_spur_total
	_show_prompt("🚂 園内汽車が車庫を出発します", 4.0)
	_play_sfx("depart", -6.0)


func _loco_rain_too_strong() -> bool:
	return _weather in ["heavy", "thunder", "disaster"]


func _resume_loco_after_rain() -> void:
	if _closing or _closed or _loco_derailed:
		return
	if _loco_depot_state == "depot":
		_start_loco_leaving()
	elif _loco_depot_state == "returning":
		_loco_depot_state = "leaving"
		_show_prompt("🚂 園内汽車が車庫を出発します", 4.0)
		_play_sfx("depart", -6.0)


func _loco_depot_occupied() -> bool:
	# the garage interior and its doorway: anyone in here must
	# never be shut in by the shutter
	var spots: Array[Vector3] = []
	if _player != null:
		spots.append(_player.global_position)
	if _kenta.has("root"):
		spots.append((_kenta["root"] as Node3D).global_position)
	for friend in _friends:
		if friend.has("root"):
			spots.append((friend["root"] as Node3D).global_position)
	if _muse_following and _muse_home_char != null:
		spots.append(_muse_home_char.global_position)
	for p in spots:
		if p.x > -28.5 and p.x < -12.5 and p.z > -18.0 \
				and p.z < -11.0 and p.y < 3.0:
			return true
	return false


func _start_loco_derailment() -> void:
	if _loco_derailed or _loco_depot_state not in ["ring", "returning"]:
		return
	_loco_derailed = true
	_loco_derail_timer = 45.0
	_loco_trial_run = false
	if _state == "ride" and _ride_kind == "train":
		_finish_ride()
	_bus_chat_queue.append(
		"💬 ❌ 園内の汽車がポイントの線路で脱線しました。点検員が作業をやっています")
	_play_sfx("alert", -6.0)


func _finish_loco_derailment() -> void:
	_loco_derailed = false
	_loco_derail_cooldown = _rng.randf_range(45.0, 75.0)
	_loco_derail_point_passes = 0
	if not _quake_inspector.is_empty() \
			and String(_quake_inspector.get("bus_state", "")) == "" \
			and _quake_stage == "":
		(_quake_inspector["root"] as Node3D).position = \
			_quake_inspector["home"]
		(_quake_inspector["sign"] as Label3D).text = "🔍 点検係"
		(_quake_inspector["arm_l"] as Node3D).rotation.x = 0.0
		(_quake_inspector["arm_r"] as Node3D).rotation.x = 0.0
	_bus_chat_queue.append(
		"💬 🔍 脱線が直りました。脱線点検のためただいまより乗れなくなりました。試運転を開始します")
	_play_sfx("chime", -6.0)
	if _closing or _closed or _loco_rain_suspended \
			or (_loco_depot_state == "returning" \
				and not _loco_return_for_rain):
		if _loco_depot_state in ["ring", "leaving"]:
			_start_loco_return()
		# already returning: carry on into the depot without
		# derailing a second time on the same return journey
	else:
		_loco_trial_run = true
		_loco_trial_angle_left = TAU
		if _loco_depot_state == "returning":
			# the rain eased during the repair: back out to
			# the ring and make the empty trial lap there
			_loco_depot_state = "leaving"


func _update_loco_depot(delta: float, power: float) -> void:
	# door: opens as the train approaches / before it leaves,
	# rolls down behind it once it is inside for the night, but
	# stays open while the player or a companion is inside the
	# garage or standing in the doorway
	var door_target := 0.0
	if _loco_depot_occupied():
		door_target = 1.0
	elif _loco_depot_state == "leaving":
		door_target = 1.0
	elif _loco_depot_state == "returning" \
			and _loco_route_q > _loco_spur_total - 19.0:
		door_target = 1.0
	_loco_depot_door_amount = move_toward(_loco_depot_door_amount,
		door_target, delta * 0.55)
	if _loco_depot_door != null:
		_loco_depot_door.position.y = _loco_depot_door_amount * 3.25
	if _loco_derailed:
		_loco_derail_timer -= delta
		_update_train()
		if _loco_derail_timer <= 0.0:
			_finish_loco_derailment()
			_update_train()
		return
	if _loco_disaster_stopped:
		# disaster rain: the locomotive stops dead where it is
		_update_train()
		return
	match _loco_depot_state:
		"ring":
			var prev_angle := _train_angle
			_train_angle += delta * 0.22 * power
			if _loco_trial_run:
				_loco_trial_angle_left -= delta * 0.22 * power
				if _loco_trial_angle_left <= 0.0:
					_loco_trial_run = false
					_bus_chat_queue.append(
						"💬 ✅ 脱線点検が終わりました。正常運転に戻ります")
					_play_sfx("chime", -6.0)
			elif not _closing and not _closed \
					and not _loco_rain_suspended and power > 0.0:
				_loco_derail_cooldown -= delta
				# derailments only happen at the point where the
				# depot spur leaves the ring (angle PI, north side),
				# never on the plain curve
				var passed_point := floorf((prev_angle - PI) / TAU) \
					< floorf((_train_angle - PI) / TAU)
				if _loco_derail_cooldown <= 0.0 and passed_point:
					# the first eligible pass usually derails and
					# the second always does, so it keeps happening
					# instead of only once in a long while
					_loco_derail_point_passes += 1
					var chance: float = [0.6, 1.0][mini(
						_loco_derail_point_passes - 1, 1)]
					if _rng.randf() < chance:
						_start_loco_derailment()
		"returning":
			var prev_route_q := _loco_route_q
			var remaining := _loco_spur_total - _loco_route_q
			var speed := clampf(remaining * 0.45, 1.3, 5.6)
			_loco_route_q = minf(_loco_route_q + speed * delta,
				_loco_spur_total)
			_train_angle = PI + _loco_route_q / 24.0
			if prev_route_q < 0.0 and _loco_route_q >= 0.0 \
					and not _loco_return_derailed:
				# returning to the depot crosses the same point:
				# it derails there every return journey, then
				# carries on into the depot after the repair
				_loco_route_q = 0.0
				_train_angle = PI
				_loco_return_derailed = true
				_start_loco_derailment()
			elif not _loco_depot_announced and _loco_route_q >= 0.0:
				_loco_depot_announced = true
				_show_prompt("🚂 園内汽車は機関車の車庫へ戻ります", 5.0)
				_play_sfx("depart", -8.0)
			if _loco_route_q >= _loco_spur_total:
				_loco_depot_state = "depot"
				_show_prompt("🚂 園内汽車が車庫に入りました。おやすみなさい", 5.0)
				_play_sfx("chime", -6.0)
		"leaving":
			if _loco_depot_door_amount > 0.85:
				var travelled := _loco_spur_total - _loco_route_q
				var speed := clampf(1.6 + travelled * 0.35, 1.6, 5.3)
				_loco_route_q -= speed * delta
				_train_angle = PI + _loco_route_q / 24.0
				if _loco_route_q <= -8.16:
					_train_angle = PI + _loco_route_q / 24.0
					_loco_depot_state = "ring"
		"depot":
			pass
	_update_train()


func _update_train() -> void:
	for i in _train_cars.size():
		if _loco_depot_state == "ring":
			var a := _train_angle - float(i) * 0.17
			var radius := 24.75 if _loco_derailed else 24.0
			_train_cars[i].position = Vector3(sin(a) * radius,
				0.18 if _loco_derailed else 0.24,
				18 + cos(a) * radius)
			_train_cars[i].rotation = Vector3(0, a - PI / 2.0,
				0.18 if _loco_derailed else 0.0)
		else:
			var pose := _loco_car_pose(
				_loco_route_q - float(i) * 4.08)
			var car_pos: Vector3 = pose[0]
			car_pos.y = 0.18 if _loco_derailed else 0.24
			if _loco_derailed:
				var outward := Vector3(car_pos.x, 0,
					car_pos.z - 18.0).normalized()
				car_pos += outward * 0.75
			_train_cars[i].position = car_pos
			_train_cars[i].rotation = Vector3(0, pose[1],
				0.18 if _loco_derailed else 0.0)
	for steam in _train_steam:
		var t := fmod(_elapsed * 0.45 + float(steam["phase"]), 1.0)
		var puff := steam["node"] as Node3D
		puff.position = Vector3(sin(t * 5.0) * 0.15, 2.55 + t * 1.7,
			-1.25 + t * 0.7)
		puff.scale = Vector3.ONE * (0.7 + t * 1.3)
		puff.visible = _loco_depot_state != "depot" and not _loco_derailed


# ---------------------------------------------------------------- railway


func _build_big_plaza() -> void:
	# a huge plaza west of こうえん駅, home of the relocated park
	var center := Vector3(-38, 0, 1004)
	_box(self, Vector3(58, 0.1, 58), center + Vector3(0, 0.05, 0),
		Color(0.94, 0.88, 0.72))
	_cylinder(self, 13, 0.12, center + Vector3(0, 0.08, 0), Color(0.98, 0.92, 0.78))
	_box(self, Vector3(58, 0.12, 5), center + Vector3(0, 0.08, 0),
		Color(0.92, 0.82, 0.62))
	_box(self, Vector3(5, 0.12, 58), center + Vector3(0, 0.08, 0),
		Color(0.92, 0.82, 0.62))
	# path from the station platform to the plaza entrance
	_box(self, Vector3(16, 0.08, 6), Vector3(-6, 0.04, 1004), Color(0.92, 0.82, 0.62))
	_sign("ゆうえんちこうえん", Vector3(-9, 4.2, 1004), Color(0.25, 0.65, 0.4), null, 1.15)
	_sign("🙈 かくれんぼ さがす側 E/Y", Vector3(-20, 2.6, 1004),
		Color(0.85, 0.45, 0.25))
	_sign("🙈 かくれんぼ かくれる側 E/Y", Vector3(-14, 2.6, 1004),
		Color(0.35, 0.55, 0.85))
	for px in [-9.0]:
		for pz in [1000.5, 1007.5]:
			_cylinder(self, 0.28, 5.2, Vector3(px, 2.6, pz), Color(0.35, 0.75, 0.45))
	_box(self, Vector3(0.5, 1.1, 8.6), Vector3(-9, 5.4, 1004), Color(0.98, 0.85, 0.35))
	# hedge around the plaza with an opening at the east entrance
	for i in 15:
		var t := -66.0 + i * 4.0
		_box(self, Vector3(3.9, 1.1, 0.5), Vector3(t, 0.55, 975), Color(0.3, 0.58, 0.34))
		_box(self, Vector3(3.9, 1.1, 0.5), Vector3(t, 0.55, 1033), Color(0.3, 0.58, 0.34))
	for i in 15:
		var t := 976.0 + i * 4.0
		if t < 998.0 or t > 1010.0:
			_box(self, Vector3(0.5, 1.1, 3.9), Vector3(-67, 0.55, t), Color(0.3, 0.58, 0.34))
		if t < 998.0 or t > 1010.0:
			_box(self, Vector3(0.5, 1.1, 3.9), Vector3(-9, 0.55, t), Color(0.3, 0.58, 0.34))
	# jungle gym dome in the middle
	for i in 6:
		var a := TAU * float(i) / 6.0
		var post := _cylinder(self, 0.09, 4.6,
			center + Vector3(cos(a) * 2.2, 2.0, sin(a) * 2.2), Color(0.9, 0.45, 0.3))
		post.rotation.z = cos(a) * 0.62
		post.rotation.x = -sin(a) * 0.62
	for ring_y in [1.2, 2.4, 3.4]:
		var ring_r: float = 3.4 - ring_y * 0.55
		for i in 12:
			var a := TAU * float(i) / 12.0
			_sphere(self, 0.14, center + Vector3(cos(a) * ring_r, ring_y, sin(a) * ring_r),
				Color(0.35, 0.65, 0.9))
	# tunnel, balance beam, picnic tables, trees and lamps
	var tunnel := _cylinder(self, 1.15, 5.0, Vector3(-38, 1.0, 992), Color(0.95, 0.6, 0.3))
	tunnel.rotation.z = PI / 2.0
	_solid_box(Vector3(-38, 0.55, 1016), Vector3(7, 0.25, 0.55), Color(0.7, 0.5, 0.32))
	for bx in [-41.0, -35.0]:
		_solid_box(Vector3(bx, 0.25, 1016), Vector3(0.5, 0.5, 0.8), Color(0.55, 0.4, 0.28))
	for table_pos in [Vector3(-60, 0, 1004), Vector3(-16, 0, 1004),
			Vector3(-38, 0, 980), Vector3(-38, 0, 1028)]:
		_solid_box(table_pos + Vector3(0, 0.75, 0), Vector3(2.6, 0.16, 1.4),
			Color(0.75, 0.55, 0.35))
		for side in [-1.05, 1.05]:
			_box(self, Vector3(2.6, 0.12, 0.45), table_pos + Vector3(0, 0.45, side),
				Color(0.65, 0.47, 0.3))
	for pos in [Vector3(-62, 0, 980), Vector3(-14, 0, 980), Vector3(-62, 0, 1028),
			Vector3(-14, 0, 1028), Vector3(-62, 0, 1004), Vector3(-38, 0, 978)]:
		_tree(pos, 1.25)
	for pos in [Vector3(-52, 0, 1004), Vector3(-24, 0, 1004), Vector3(-38, 0, 988),
			Vector3(-38, 0, 1020)]:
		_lamp(pos)
	_build_playground()


func _build_playground() -> void:
	# a children's park in the four quadrants of the central plaza,
	# around the fountain: swings, slide, trampoline and seesaw
	
	for mat in [[Vector3(-54, 0.09, 988), Color(0.55, 0.8, 0.95)],
			[Vector3(-22, 0.09, 988), Color(0.98, 0.75, 0.45)],
			[Vector3(-54, 0.09, 1020), Color(0.65, 0.9, 0.6)],
			[Vector3(-22, 0.09, 1020), Color(0.95, 0.65, 0.8)]]:
		_cylinder(self, 7.5, 0.1, mat[0], mat[1])
	# swings (north-west)
	var swing_center := Vector3(-54, 0, 988)
	for sx in [-2.6, 2.6]:
		for sz in [-1.1, 1.1]:
			var leg := _cylinder(self, 0.09, 3.4,
				swing_center + Vector3(sx, 1.6, sz * 0.55), Color(0.9, 0.35, 0.35))
			leg.rotation.x = sz * 0.32
	var bar := _cylinder(self, 0.09, 5.6, swing_center + Vector3(0, 3.25, 0),
		Color(0.9, 0.35, 0.35))
	bar.rotation.z = PI / 2.0
	for i in 2:
		var pivot := Node3D.new()
		pivot.position = swing_center + Vector3(-1.3 + i * 2.6, 3.25, 0)
		add_child(pivot)
		for cx in [-0.32, 0.32]:
			_cylinder(pivot, 0.025, 2.1, Vector3(cx, -1.05, 0), Color(0.45, 0.48, 0.55))
		_box(pivot, Vector3(0.85, 0.1, 0.42), Vector3(0, -2.15, 0),
			Color(0.25, 0.55, 0.9) if i == 0 else Color(0.98, 0.75, 0.3))
		_pg_swing_pivots.append(pivot)
	# slide (north-east): stairs up the north side, chute to the south
	var slide_center := Vector3(-22, 0, 988)
	_solid_box(slide_center + Vector3(0, 2.0, -1.6), Vector3(1.7, 0.25, 1.7),
		Color(0.98, 0.65, 0.3))
	for px in [-0.75, 0.75]:
		for pz in [-2.35, -0.85]:
			_solid_box(slide_center + Vector3(px, 1.0, pz), Vector3(0.16, 2.0, 0.16),
				Color(0.3, 0.6, 0.9))
	for i in 5:
		_solid_box(slide_center + Vector3(0, 0.35 + i * 0.42, -4.3 + i * 0.42),
			Vector3(1.3, 0.16, 0.5), Color(0.98, 0.85, 0.35))
	var chute := _box(self, Vector3(1.15, 0.14, 4.6),
		slide_center + Vector3(0, 1.05, 1.15), Color(0.92, 0.3, 0.3))
	chute.rotation.x = -0.48
	for px in [-0.62, 0.62]:
		var rail := _box(self, Vector3(0.1, 0.42, 4.6),
			slide_center + Vector3(px, 1.25, 1.15), Color(0.98, 0.8, 0.3))
		rail.rotation.x = -0.48
	_box(self, Vector3(1.9, 0.16, 1.9), slide_center + Vector3(0, 3.15, -1.6),
		Color(0.9, 0.35, 0.4))
	for px in [-0.8, 0.8]:
		_cylinder(self, 0.07, 1.1, slide_center + Vector3(px, 2.65, -1.6),
			Color(0.3, 0.6, 0.9))
	# trampoline (south-west)
	var tramp_center := Vector3(-54, 0, 1020)
	_cylinder(self, 2.25, 0.55, tramp_center + Vector3(0, 0.28, 0),
		Color(0.3, 0.55, 0.9))
	_pg_trampoline_mat = _cylinder(self, 1.95, 0.16,
		tramp_center + Vector3(0, 0.62, 0), Color(0.2, 0.25, 0.4))
	_cylinder(self, 0.55, 0.18, tramp_center + Vector3(0, 0.66, 0),
		Color(0.98, 0.85, 0.3))
	# seesaw (south-east)
	var seesaw_center := Vector3(-22, 0, 1020)
	_solid_box(seesaw_center + Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.7),
		Color(0.9, 0.35, 0.35))
	_pg_seesaw = Node3D.new()
	_pg_seesaw.position = seesaw_center + Vector3(0, 0.95, 0)
	add_child(_pg_seesaw)
	_box(_pg_seesaw, Vector3(4.6, 0.16, 0.55), Vector3.ZERO, Color(0.35, 0.75, 0.45))
	for ex in [-1.95, 1.95]:
		_box(_pg_seesaw, Vector3(0.75, 0.14, 0.7), Vector3(ex, 0.15, 0),
			Color(0.98, 0.75, 0.3))
		_cylinder(_pg_seesaw, 0.05, 0.55, Vector3(ex * 0.78, 0.3, 0),
			Color(0.45, 0.48, 0.55))
	# sandbox, spring riders and hopscotch between the equipment
	_solid_box(Vector3(-22, 0.22, 1008), Vector3(3.2, 0.45, 2.2),
		Color(0.75, 0.55, 0.35))
	_box(self, Vector3(2.9, 0.2, 1.9), Vector3(-22, 0.42, 1008),
		Color(0.96, 0.86, 0.62))
	_cylinder(self, 0.28, 0.42, Vector3(-22.7, 0.68, 1007.7), Color(0.92, 0.35, 0.35))
	_sphere(self, 0.34, Vector3(-21.3, 0.62, 1008.3), Color(0.96, 0.86, 0.62),
		Vector3(1, 0.65, 1))
	for rider_pos in [Vector3(-44, 0, 1026), Vector3(-32, 0, 1026)]:
		_cylinder(self, 0.16, 0.75, rider_pos + Vector3(0, 0.38, 0),
			Color(0.45, 0.48, 0.55))
		_box(self, Vector3(1.15, 0.42, 0.45), rider_pos + Vector3(0, 0.95, 0),
			Color(0.95, 0.6, 0.3))
		_sphere(self, 0.3, rider_pos + Vector3(0.62, 1.28, 0), Color(0.95, 0.6, 0.3))
		_box(self, Vector3(0.34, 0.3, 0.1), rider_pos + Vector3(0.62, 1.62, 0),
			Color(0.9, 0.35, 0.4))
	for i in 6:
		_box(self, Vector3(0.95, 0.05, 0.95), Vector3(-44 + (i % 2) * 1.05,
			0.1, 98 + i * 1.05), Color(0.98, 0.96, 0.92))
	_bunting(Vector3(-62, 5.2, 996), Vector3(-14, 5.2, 996))
	_bunting(Vector3(-62, 5.2, 1012), Vector3(-14, 5.2, 1012))


func _playground_near() -> String:
	var p := _player.global_position
	var spots := {"pg_swing": Vector3(-54, 0, 991.2), "pg_slide": Vector3(-22, 0, 982.8),
		"pg_trampoline": Vector3(-54, 0, 1023.4), "pg_seesaw": Vector3(-22, 0, 1023.2)}
	for kind in spots:
		if Vector2(p.x - spots[kind].x, p.z - spots[kind].z).length() < 3.2:
			return kind
	return ""


func _build_station(center_z: float, station_name: String, sign_color: Color,
		building_offset := 0.0, center_ramp := false) -> void:
	# elevated station: platform west of the track (track centre x=8),
	# 36m for six cars, on concrete pillars above the ground
	var py := RAIL_ELEV + 0.9  # platform top
	_solid_box(Vector3(3.2, py - 0.45, center_z), Vector3(5.0, 0.9, 36),
		Color(0.82, 0.8, 0.76))
	_box(self, Vector3(0.5, 0.06, 36), Vector3(5.35, py + 0.03, center_z),
		Color(0.98, 0.85, 0.3))  # yellow safety line
	for pz in range(-16, 17, 8):
		for px in [1.4, 5.0]:
			_cylinder(self, 0.38, py - 0.9, Vector3(px, (py - 0.9) / 2.0, center_z + pz),
				Color(0.72, 0.72, 0.7))
	# long ramps from the ground up to the platform, on the west side
	var ramp_zs := [center_z - 15.0, center_z + 15.0]
	if center_ramp:
		ramp_zs.append(center_z)
	for end_z in ramp_zs:
		var ramp := _solid_box(Vector3(-5.3, py / 2.0 - 0.17, end_z),
			Vector3(13.9, 0.35, 3.0), Color(0.78, 0.76, 0.72))
		ramp.rotation.z = atan2(py, 12.0)
		for side in [-1.45, 1.45]:
			var rail := _solid_box(Vector3(-5.3, py / 2.0 + 0.55, end_z + side),
				Vector3(13.9, 0.9, 0.12), Color(0.45, 0.5, 0.58))
			rail.rotation.z = atan2(py, 12.0)
		for px in [-8.0, -4.0]:
			var top_y: float = (px + 11.3) / 12.0 * py
			_cylinder(self, 0.3, top_y, Vector3(px, top_y / 2.0, end_z),
				Color(0.72, 0.72, 0.7))
		_sign("駅へ ↑", Vector3(-11.8, 2.4, end_z), sign_color, null, 0.8)
		_build_ticket_gate(end_z, station_name)
	# roof on pillars
	for pz in range(-16, 17, 8):
		_cylinder(self, 0.14, 3.6, Vector3(1.4, py + 1.8, center_z + pz),
			Color(0.4, 0.45, 0.55))
		_cylinder(self, 0.14, 3.6, Vector3(5.0, py + 1.8, center_z + pz),
			Color(0.4, 0.45, 0.55))
	_box(self, Vector3(5.6, 0.25, 37), Vector3(3.2, py + 3.7, center_z), sign_color)
	_box(self, Vector3(5.8, 0.18, 37.2), Vector3(3.2, py + 3.92, center_z),
		Color(0.98, 0.96, 0.92))
	# benches, vending machine, station sign and departure board
	for bz in [-10.0, 0.0, 10.0]:
		_bench(Vector3(1.6, py, center_z + bz), PI / 2.0)
	_solid_box(Vector3(1.2, py + 1.0, center_z - 13), Vector3(1.1, 2.0, 0.8),
		Color(0.85, 0.3, 0.3))
	_box(self, Vector3(0.9, 1.1, 0.06), Vector3(1.2, py + 1.35, center_z - 12.57),
		Color(0.75, 0.9, 1.0), true)
	_sign(station_name, Vector3(3.2, py + 4.8, center_z), sign_color, null, 1.25)
	_sign("ゆうえんち線", Vector3(3.2, py + 3.15, center_z - 17.5),
		Color(0.25, 0.4, 0.65))
	var board := _sign("まちゆき", Vector3(3.2, py + 2.65, center_z - 17.5),
		Color(0.15, 0.35, 0.25))
	_rail_board_signs.append(board)
	# ceiling display hanging under the roof at the platform centre:
	# destination + operation status, with speakers either side
	for rod_x in [1.9, 4.5]:
		_cylinder(self, 0.05, 0.35, Vector3(rod_x, py + 3.42, center_z),
			Color(0.35, 0.38, 0.45))
	_box(self, Vector3(4.2, 1.4, 0.4), Vector3(3.2, py + 2.88, center_z),
		Color(0.16, 0.2, 0.3))
	for face_z in [-0.23, 0.23]:
		_box(self, Vector3(4.0, 1.25, 0.06),
			Vector3(3.2, py + 2.88, center_z + face_z),
			Color(0.85, 0.95, 1.0), true)
	var ceiling_labels: Array[Label3D] = []
	for label_z in [-0.55, 0.55]:
		var ceiling_label := _sign("🔊 " + station_name,
			Vector3(3.2, py + 2.88, center_z + label_z),
			Color(0.08, 0.25, 0.5), null, 0.2)
		ceiling_labels.append(ceiling_label)
	_station_ceiling_signs.append(
		{"name": station_name, "z": center_z, "labels": ceiling_labels})
	for spk_z in [-7.0, 7.0]:
		_cylinder(self, 0.24, 0.4, Vector3(3.2, py + 3.38, center_z + spk_z),
			Color(0.25, 0.28, 0.35))
		_sphere(self, 0.2, Vector3(3.2, py + 3.15, center_z + spk_z),
			Color(0.45, 0.5, 0.6), Vector3(1, 0.6, 1))
		_sign("🔊", Vector3(3.2, py + 2.82, center_z + spk_z),
			Color(0.2, 0.35, 0.6), null, 0.55)
	# a grand station building west of the platform: three glass
	# floors, a dome, a clock tower and a big station sign
	var bz := center_z + building_offset
	_solid_box(Vector3(-4.5, 5.5, bz), Vector3(5.0, 11.0, 12),
		Color(0.97, 0.93, 0.85))
	for floor_i in 3:
		var fy := 2.0 + floor_i * 3.2
		_box(self, Vector3(5.4, 0.3, 12.4), Vector3(-4.5, fy + 1.55, bz), sign_color)
		_box(self, Vector3(0.08, 1.9, 11.0), Vector3(-1.96, fy, bz),
			Color(0.65, 0.85, 0.98), true)
		_box(self, Vector3(0.08, 1.9, 11.0), Vector3(-7.04, fy, bz),
			Color(0.65, 0.85, 0.98), true)
		for wz in [-4.0, 0.0, 4.0]:
			_box(self, Vector3(0.1, 1.9, 0.18), Vector3(-7.06, fy, bz + wz),
				Color(0.45, 0.5, 0.58))
	_box(self, Vector3(6.2, 0.45, 13.2), Vector3(-4.5, 11.2, bz), sign_color)
	_sphere(self, 1.0, Vector3(-4.5, 11.4, bz), sign_color, Vector3(2.7, 1.5, 5.2))
	_cylinder(self, 1.05, 3.4, Vector3(-4.5, 13.4, bz), Color(0.97, 0.93, 0.85))
	_cylinder(self, 0.15, 1.6, Vector3(-4.5, 15.9, bz), sign_color, 0.02)
	var clock_face := _cylinder(self, 0.85, 0.14, Vector3(-5.62, 14.2, bz),
		Color(0.98, 0.98, 0.95))
	clock_face.rotation.z = PI / 2.0
	var station_minute := Node3D.new()
	station_minute.position = Vector3(-5.72, 14.2, bz)
	add_child(station_minute)
	_box(station_minute, Vector3(0.06, 0.62, 0.09), Vector3(0, 0.25, 0),
		Color(0.2, 0.2, 0.25))
	var station_hour := Node3D.new()
	station_hour.position = Vector3(-5.73, 14.2, bz)
	add_child(station_hour)
	_box(station_hour, Vector3(0.06, 0.46, 0.12), Vector3(0, 0.18, 0),
		Color(0.2, 0.2, 0.25))
	_analog_clocks.append({"hour": station_hour,
		"minute": station_minute, "axis": "x"})
	_sign(station_name, Vector3(-4.5, 10.1, bz), sign_color, null, 1.5)
	_sign("駅舎", Vector3(-7.3, 7.6, bz), sign_color, null, 1.0)
	for fz in [-4.5, 4.5]:
		_cylinder(self, 0.05, 2.6, Vector3(-4.5, 12.6, bz + fz), Color(0.5, 0.52, 0.58))
		_box(self, Vector3(0.05, 0.55, 1.1), Vector3(-4.5, 13.55, bz + fz + 0.55),
			sign_color)
	# entrance arch on the west face
	for az in [-1.8, 1.8]:
		_solid_box(Vector3(-7.6, 1.6, bz + az), Vector3(0.45, 3.2, 0.45), sign_color)
	_box(self, Vector3(0.5, 0.55, 4.6), Vector3(-7.6, 3.45, bz), sign_color)
	_sign("入口", Vector3(-7.9, 4.15, bz), sign_color, null, 0.8)
	# lamps along the platform (town-side lights: stay on after closing)
	for lz in range(-15, 16, 10):
		_cylinder(self, 0.07, 3.0, Vector3(0.9, py + 1.5, center_z + lz),
			Color(0.35, 0.38, 0.45))
		_sphere(self, 0.28, Vector3(0.9, py + 3.1, center_z + lz),
			Color(1.0, 0.92, 0.65), Vector3.ONE, true)
	_build_platform_doors(center_z, sign_color)
	_build_emergency_button(Vector3(1.2, py, center_z - 16.5), station_name)
	_build_station_elevator(center_z, station_name)
	var esc_z := center_z - 11.0 if building_offset == 0.0 else center_z + 8.7
	_build_escalator_stairs("x", esc_z, -9.6, 0.7)
	_build_ticket_gate(esc_z, station_name, -12.6)


func _build_ticket_gate(end_z: float, station_name: String, gx := -11.3) -> void:
	# ticket gate at the foot of each station ramp: two machines with
	# flaps between them, fences either side, and a ticket machine.
	# The flaps only open when the railway card is touched (E/Y) or a
	# bought ticket is used.
	var flaps: Array[Dictionary] = []
	for side in [-1.0, 1.0]:
		_solid_box(Vector3(gx, 0.52, end_z + side * 1.15),
			Vector3(1.7, 1.05, 0.55), Color(0.35, 0.55, 0.8))
		_box(self, Vector3(1.74, 0.14, 0.59),
			Vector3(gx, 1.1, end_z + side * 1.15), Color(0.9, 0.92, 0.95))
		_sphere(self, 0.16, Vector3(gx - 0.55, 1.22, end_z + side * 1.15),
			Color(0.3, 0.9, 0.45), Vector3(1, 0.5, 1), true)
		var pivot := Node3D.new()
		pivot.position = Vector3(gx, 0, end_z + side * 0.87)
		add_child(pivot)
		_box(pivot, Vector3(0.08, 0.85, 0.8), Vector3(0, 0.55, -side * 0.4),
			Color(0.95, 0.6, 0.25))
		var body := StaticBody3D.new()
		pivot.add_child(body)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(0.14, 0.95, 0.82)
		shape.shape = box_shape
		shape.position = Vector3(0, 0.55, -side * 0.4)
		body.add_child(shape)
		flaps.append({"pivot": pivot, "side": side, "shape": shape})
		# short fences: neighbouring gates (ramp / escalator) sit only a
		# few metres apart, and long fences would block their passages
		_solid_box(Vector3(gx, 0.55, end_z + side * 1.92),
			Vector3(0.12, 1.1, 1.0), Color(0.6, 0.65, 0.7))
	_cylinder(self, 0.06, 2.6, Vector3(gx, 1.3, end_z - 1.6), Color(0.4, 0.45, 0.52))
	_cylinder(self, 0.06, 2.6, Vector3(gx, 1.3, end_z + 1.6), Color(0.4, 0.45, 0.52))
	_sign("改札", Vector3(gx, 2.85, end_z), Color(0.2, 0.45, 0.8), null, 0.9)
	_sign("🚃 鉄道カードをタッチ E/Y", Vector3(gx, 2.25, end_z),
		Color(0.25, 0.55, 0.35), null, 0.5)
	_ticket_gates.append({"pos": Vector3(gx, 0, end_z), "flaps": flaps,
		"amount": 0.0, "timer": 0.0, "station": station_name})
	# ticket machine beside the gate
	var mx := gx + 1.6
	var mz := end_z + 2.7
	_solid_box(Vector3(mx, 0.85, mz), Vector3(0.9, 1.7, 0.65),
		Color(0.9, 0.55, 0.25))
	_box(self, Vector3(0.06, 0.7, 0.5), Vector3(mx - 0.47, 1.25, mz),
		Color(0.75, 0.95, 1.0), true)
	_box(self, Vector3(0.06, 0.18, 0.4), Vector3(mx - 0.47, 0.65, mz),
		Color(0.25, 0.25, 0.3))
	_sign("🎫 きっぷ", Vector3(mx, 2.15, mz), Color(0.85, 0.45, 0.2), null, 0.7)
	_sign("E/Yで買う", Vector3(mx, 1.78, mz), Color(0.85, 0.45, 0.2), null, 0.45)
	_ticket_machines.append(Vector3(mx, 0, mz))


func _build_station_elevator(center_z: float, station_name: String) -> void:
	# wheelchair elevator inside the station: a glass shaft beside the
	# platform, ground <-> platform. Touching the railway card (E/Y)
	# is needed to ride, just like the ticket gate.
	var py := RAIL_ELEV + 0.9
	var ex := -1.3
	var ez := center_z + 11.0
	for cx in [-0.95, 0.95]:
		for cz in [-0.95, 0.95]:
			_cylinder(self, 0.09, py + 2.4,
				Vector3(ex + cx, (py + 2.4) / 2.0, ez + cz), Color(0.4, 0.5, 0.65))
	_box(self, Vector3(2.3, 0.35, 2.3), Vector3(ex, py + 2.55, ez),
		Color(0.35, 0.55, 0.8))
	_box(self, Vector3(0.06, py + 2.2, 1.9), Vector3(ex - 0.98, (py + 2.2) / 2.0, ez),
		Color(0.65, 0.85, 0.98, 0.35), true)
	_box(self, Vector3(1.9, py + 2.2, 0.06), Vector3(ex, (py + 2.2) / 2.0, ez - 0.98),
		Color(0.65, 0.85, 0.98, 0.35), true)
	_box(self, Vector3(1.9, py + 2.2, 0.06), Vector3(ex, (py + 2.2) / 2.0, ez + 0.98),
		Color(0.65, 0.85, 0.98, 0.35), true)
	# bridge from the shaft to the platform at the top
	_solid_box(Vector3(0.15, py - 0.2, ez), Vector3(1.3, 0.4, 2.0),
		Color(0.82, 0.8, 0.76))
	var cabin := Node3D.new()
	cabin.position = Vector3(ex, 0, ez)
	add_child(cabin)
	_box(cabin, Vector3(1.8, 0.15, 1.8), Vector3(0, 0.08, 0),
		Color(0.55, 0.6, 0.68))
	_box(cabin, Vector3(1.8, 0.18, 1.8), Vector3(0, 2.35, 0),
		Color(0.35, 0.55, 0.8))
	for cx in [-0.88, 0.88]:
		_box(cabin, Vector3(0.06, 2.2, 1.8), Vector3(cx, 1.2, 0),
			Color(0.75, 0.92, 1.0, 0.4), true)
	_sign("♿ エレベーター", Vector3(ex, py + 3.25, ez),
		Color(0.2, 0.45, 0.85), null, 0.75)
	_sign("♿", Vector3(ex - 1.15, 2.9, ez), Color(0.2, 0.45, 0.85), null, 0.9)
	_station_elevators.append({"x": ex, "z": ez, "cabin": cabin,
		"y": 0.0, "station": station_name})


func _pay_for_gate() -> bool:
	# touching the railway card, or using one bought ticket
	if _has_rail_card:
		return true
	if _ticket_count > 0:
		_ticket_count -= 1
		_update_items_label()
		return true
	return false


func _station_gate_interaction() -> bool:
	# a gate or the station elevator wins over a nearby ticket
	# machine, so the machine cannot swallow the card touch
	if _state != "play" or not _station_elevator_ride.is_empty():
		return false
	var p := _player.global_position
	var best_kind := ""
	var best_dist := 1e9
	var best_gate: Dictionary = {}
	var best_elev: Dictionary = {}
	for gate in _ticket_gates:
		var dist := p.distance_to((gate["pos"] as Vector3) + Vector3(0, 1.0, 0))
		if dist < 2.7 and dist < best_dist:
			best_kind = "gate"
			best_dist = dist
			best_gate = gate
	for elev in _station_elevators:
		var dist := Vector2(p.x - float(elev["x"]),
			p.z - float(elev["z"])).length()
		if dist < 3.1 and dist < best_dist \
				and (p.y < 2.0 or p.y >= RAIL_ELEV):
			best_kind = "elevator"
			best_dist = dist
			best_elev = elev
	if best_kind == "":
		for machine in _ticket_machines:
			if p.distance_to(machine + Vector3(0, 1.0, 0)) < 2.4:
				best_kind = "machine"
				break
	if best_kind == "machine":
		_ticket_count += 1
		_update_items_label()
		_play_sfx("chime", -6.0)
		_show_prompt("🎫 切符を買いました（%d枚持っています）" % _ticket_count, 3.5)
		return true
	if best_kind == "gate":
		if _pay_for_gate():
			best_gate["timer"] = 6.0
			_play_sfx("chime", -5.0)
			_show_prompt("ピッ！ 🚃 鉄道カードで改札が開きました" if _has_rail_card
				else "🎫 切符で改札が開きました", 3.5)
		else:
			_play_sfx("lock", -5.0)
			_show_prompt("🚫 鉄道カードか切符がないと改札は通れません", 3.5)
		return true
	if best_kind == "elevator":
		if not _pay_for_gate():
			_play_sfx("lock", -5.0)
			_show_prompt("🚫 鉄道カードか切符がないとエレベーターに乗れません", 3.5)
			return true
		var py := RAIL_ELEV + 0.9
		var to_y := py if p.y < 2.0 else 0.0
		_station_elevator_ride = {"elev": best_elev, "t": 0.0,
			"from": float(best_elev["y"]), "to": to_y}
		_play_sfx("chime", -6.0)
		_show_prompt("♿ エレベーターで%sへ行きます" %
			("ホーム" if to_y > 0.0 else "1階"), 3.5)
		return true
	return false


func _update_station_gates(delta: float) -> void:
	for gate in _ticket_gates:
		gate["timer"] = maxf(float(gate["timer"]) - delta, 0.0)
		if _closing:
			# visitors touch their cards too: the gate opens as
			# each of them reaches it on the way home
			for npc in _npcs:
				var nroot := npc["root"] as Node3D
				if nroot.visible and not bool(npc["exited"]) \
						and nroot.position.distance_to(gate["pos"]) < 2.2:
					gate["timer"] = maxf(float(gate["timer"]), 2.0)
		var target := 1.0 if float(gate["timer"]) > 0.0 else 0.0
		gate["amount"] = move_toward(float(gate["amount"]), target, delta * 2.5)
		for flap in gate["flaps"]:
			var side := float(flap["side"])
			(flap["pivot"] as Node3D).rotation.y = -side * 1.3 * float(gate["amount"])
			(flap["shape"] as CollisionShape3D).disabled = float(gate["amount"]) > 0.55
	if not _station_elevator_ride.is_empty():
		var elev: Dictionary = _station_elevator_ride["elev"]
		var from_y := float(_station_elevator_ride["from"])
		var to_y := float(_station_elevator_ride["to"])
		_station_elevator_ride["t"] = float(_station_elevator_ride["t"]) + delta / 2.4
		var t := clampf(float(_station_elevator_ride["t"]), 0.0, 1.0)
		var y := lerpf(from_y, to_y, t)
		elev["y"] = y
		(elev["cabin"] as Node3D).position.y = y
		_player.global_position = Vector3(float(elev["x"]), y + 0.2, float(elev["z"]))
		_horiz = Vector3.ZERO
		_vy = 0.0
		if t >= 1.0:
			_player.global_position = Vector3(
				1.4 if to_y > 0.0 else float(elev["x"]) - 2.2,
				to_y + 0.2, float(elev["z"]))
			_station_elevator_ride = {}
			_cam_snap = true

func _build_escalator_stairs(axis: String, lane_center: float,
		from_coord: float, to_coord: float) -> void:
	# an escalator (moving steps, carries the player up) beside a
	# staircase, from the ground to the platform. axis "x": the run
	# goes along x at z=lane_center; axis "z": along z at x=lane_center.
	var py := RAIL_ELEV + 0.9
	var run := to_coord - from_coord
	var length := sqrt(run * run + py * py)
	var esc_lane := lane_center - 0.95
	var stair_lane := lane_center + 0.95
	var mid := (from_coord + to_coord) / 2.0
	var esc := {"axis": axis, "lane": esc_lane, "from": from_coord,
		"to": to_coord}
	_escalators.append(esc)
	if axis == "x":
		var base := _solid_box(Vector3(mid, py / 2.0 - 0.17, esc_lane),
			Vector3(length, 0.35, 1.3), Color(0.45, 0.5, 0.58))
		base.rotation.z = atan2(py, run)
		for side in [-0.62, 0.62]:
			var rail := _box(self, Vector3(length, 0.9, 0.12),
				Vector3(mid, py / 2.0 + 0.55, esc_lane + side),
				Color(0.35, 0.55, 0.8))
			rail.rotation.z = atan2(py, run)
		# solid slope under the steps so the capsule can climb them
		var stringer := _solid_box(Vector3(mid, py / 2.0 - 0.05, stair_lane),
			Vector3(length, 0.3, 1.7), Color(0.7, 0.68, 0.64))
		stringer.rotation.z = atan2(py, run)
	else:
		var base := _solid_box(Vector3(esc_lane, py / 2.0 - 0.17, mid),
			Vector3(1.3, 0.35, length), Color(0.45, 0.5, 0.58))
		base.rotation.x = atan2(py, absf(run))
		for side in [-0.62, 0.62]:
			var rail := _box(self, Vector3(0.12, 0.9, length),
				Vector3(esc_lane + side, py / 2.0 + 0.55, mid),
				Color(0.35, 0.55, 0.8))
			rail.rotation.x = atan2(py, absf(run))
		var stringer := _solid_box(Vector3(stair_lane, py / 2.0 - 0.05, mid),
			Vector3(1.7, 0.3, length), Color(0.7, 0.68, 0.64))
		stringer.rotation.x = atan2(py, absf(run))
	for i in 14:
		var step := _box(self,
			Vector3(0.72, 0.14, 1.1) if axis == "x" else Vector3(1.1, 0.14, 0.72),
			Vector3.ZERO, Color(0.85, 0.75, 0.3) if i % 2 == 0
			else Color(0.55, 0.58, 0.64))
		_escalator_steps.append({"node": step, "axis": axis,
			"lane": esc_lane, "from": from_coord, "to": to_coord,
			"phase": float(i) / 14.0})
	for i in 20:
		var t := (float(i) + 0.5) / 20.0
		var coord := lerpf(from_coord, to_coord, t)
		var top_y := py * float(i + 1) / 20.0
		# steps are visual only; the solid slope underneath is what
		# the player actually climbs (step risers block the capsule)
		if axis == "x":
			_box(self, Vector3(absf(run) / 20.0 + 0.06, 0.18, 1.7),
				Vector3(coord, top_y - 0.09, stair_lane),
				Color(0.82, 0.8, 0.76))
		else:
			_box(self, Vector3(1.7, 0.18, absf(run) / 20.0 + 0.06),
				Vector3(stair_lane, top_y - 0.09, coord),
				Color(0.82, 0.8, 0.76))
	var sign_pos := Vector3(from_coord - 1.2, 2.6, esc_lane) if axis == "x" \
		else Vector3(esc_lane, 2.6, from_coord + 1.2)
	_sign("エスカレーター ↑", sign_pos, Color(0.2, 0.5, 0.85), null, 0.62)
	var stair_sign_pos := Vector3(from_coord - 1.2, 2.6, stair_lane) if axis == "x" \
		else Vector3(stair_lane, 2.6, from_coord + 1.2)
	_sign("階段", stair_sign_pos, Color(0.45, 0.5, 0.58), null, 0.7)


func _update_escalators(delta: float) -> void:
	var py := RAIL_ELEV + 0.9
	for entry in _escalator_steps:
		var t := fmod(float(entry["phase"]) + _elapsed * 0.07, 1.0)
		var coord := lerpf(float(entry["from"]), float(entry["to"]), t)
		var y := lerpf(0.15, py, t)
		var node := entry["node"] as Node3D
		if entry["axis"] == "x":
			node.position = Vector3(coord, y, float(entry["lane"]))
		else:
			node.position = Vector3(float(entry["lane"]), y, coord)
	# standing on the escalator carries the player up to the platform
	if _state != "play" or _player == null:
		return
	var p := _player.global_position
	for esc in _escalators:
		var from_c := float(esc["from"])
		var to_c := float(esc["to"])
		var coord := p.x if esc["axis"] == "x" else p.z
		var lane_pos := p.z if esc["axis"] == "x" else p.x
		if absf(lane_pos - float(esc["lane"])) > 0.75:
			continue
		var lo := minf(from_c, to_c)
		var hi := maxf(from_c, to_c)
		if coord < lo - 0.3 or coord > hi:
			continue
		var t := clampf((coord - from_c) / (to_c - from_c), 0.0, 1.0)
		if absf(p.y - py * t) > 1.3:
			continue
		var dir := signf(to_c - from_c)
		var move := Vector3(dir * 1.5 * delta, py / absf(to_c - from_c)
			* 1.5 * delta, 0) if esc["axis"] == "x" else \
			Vector3(0, py / absf(to_c - from_c) * 1.5 * delta, dir * 1.5 * delta)
		_player.global_position = p + move
		break


func _near_gate_or_elevator() -> bool:
	var p := _player.global_position
	for gate in _ticket_gates:
		if p.distance_to((gate["pos"] as Vector3) + Vector3(0, 1.0, 0)) < 2.7:
			return true
	for elev in _station_elevators:
		if Vector2(p.x - float(elev["x"]), p.z - float(elev["z"])).length() < 3.1 \
				and (p.y < 2.0 or p.y >= RAIL_ELEV):
			return true
	return false


func _toggle_rail_card() -> void:
	# R key: take the railway card out (or put it away). Near a ticket
	# gate or the station elevator, taking it out touches it there.
	if _state != "play":
		return
	_card_out = not _card_out
	if _player_card != null:
		_player_card.visible = _card_out
	_play_sfx("chime", -10.0)
	if _card_out and _near_gate_or_elevator():
		_station_gate_interaction()
	else:
		_show_prompt("🚃 鉄道カードを出しました" if _card_out
			else "🚃 鉄道カードをしまいました", 2.0)

func _build_ticket_gate_z(gx: float, gz: float, station_name: String) -> void:
	# ticket gate for a passage running along z (西町三丁目線 stations)
	var flaps: Array[Dictionary] = []
	for side in [-1.0, 1.0]:
		_solid_box(Vector3(gx + side * 1.15, 0.52, gz),
			Vector3(0.55, 1.05, 1.7), Color(0.35, 0.55, 0.8))
		_box(self, Vector3(0.59, 0.14, 1.74),
			Vector3(gx + side * 1.15, 1.1, gz), Color(0.9, 0.92, 0.95))
		_sphere(self, 0.16, Vector3(gx + side * 1.15, 1.22, gz + 0.55),
			Color(0.3, 0.9, 0.45), Vector3(1, 0.5, 1), true)
		var pivot := Node3D.new()
		pivot.position = Vector3(gx + side * 0.87, 0, gz)
		add_child(pivot)
		_box(pivot, Vector3(0.8, 0.85, 0.08), Vector3(-side * 0.4, 0.55, 0),
			Color(0.95, 0.6, 0.25))
		var body := StaticBody3D.new()
		pivot.add_child(body)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(0.82, 0.95, 0.14)
		shape.shape = box_shape
		shape.position = Vector3(-side * 0.4, 0.55, 0)
		body.add_child(shape)
		flaps.append({"pivot": pivot, "side": side, "shape": shape})
		_solid_box(Vector3(gx + side * 2.9, 0.55, gz),
			Vector3(3.0, 1.1, 0.12), Color(0.6, 0.65, 0.7))
	_sign("改札", Vector3(gx, 2.85, gz), Color(0.2, 0.45, 0.8), null, 0.9)
	_sign("🚃 鉄道カードをタッチ E/Y", Vector3(gx, 2.25, gz),
		Color(0.25, 0.55, 0.35), null, 0.5)
	_ticket_gates.append({"pos": Vector3(gx, 0, gz), "flaps": flaps,
		"amount": 0.0, "timer": 0.0, "station": station_name})
	var mx := gx + 2.7
	_solid_box(Vector3(mx, 0.85, gz + 1.4), Vector3(0.65, 1.7, 0.9),
		Color(0.9, 0.55, 0.25))
	_box(self, Vector3(0.5, 0.7, 0.06), Vector3(mx, 1.25, gz + 1.87),
		Color(0.75, 0.95, 1.0), true)
	_sign("🎫 きっぷ", Vector3(mx, 2.15, gz + 1.4), Color(0.85, 0.45, 0.2), null, 0.7)
	_sign("E/Yで買う", Vector3(mx, 1.78, gz + 1.4), Color(0.85, 0.45, 0.2), null, 0.45)
	_ticket_machines.append(Vector3(mx, 0, gz + 1.4))


func _build_nishimachi_station(cx: float, station_name: String) -> void:
	var py := RAIL_ELEV + 0.9
	var line_color := Color(0.55, 0.35, 0.85)
	_solid_box(Vector3(cx, py - 0.45, 86), Vector3(24, 0.9, 5),
		Color(0.82, 0.8, 0.76))
	_box(self, Vector3(24, 0.06, 0.5), Vector3(cx, py + 0.03, 84.2),
		Color(0.98, 0.85, 0.3))
	for px in range(-10, 11, 5):
		for pz in [84.2, 87.8]:
			_cylinder(self, 0.36, py - 0.9,
				Vector3(cx + px, (py - 0.9) / 2.0, pz), Color(0.72, 0.72, 0.7))
			_cylinder(self, 0.13, 3.6, Vector3(cx + px, py + 1.8, pz),
				Color(0.4, 0.45, 0.55))
	_box(self, Vector3(25, 0.25, 5.6), Vector3(cx, py + 3.7, 86), line_color)
	_box(self, Vector3(25.2, 0.18, 5.8), Vector3(cx, py + 3.92, 86),
		Color(0.98, 0.96, 0.92))
	_sign(station_name, Vector3(cx, py + 4.8, 86), line_color, null, 1.25)
	_sign("西町三丁目線", Vector3(cx - 10.5, py + 3.0, 86), line_color, null, 0.8)
	var board := _sign("西町三丁目ゆき", Vector3(cx + 9.5, py + 2.6, 86),
		Color(0.15, 0.35, 0.25))
	_nishimachi_boards.append(board)
	for bx in [-7.0, 0.0, 7.0]:
		_bench(Vector3(cx + bx, py, 87.6), 0.0)
	_build_escalator_stairs("z", cx, 99.9, 88.5)
	_build_ticket_gate_z(cx, 103.1, station_name)


func _build_nishimachi_line() -> void:
	# 西町三丁目線: elevated shuttle from ゆうえんち駅 west to the new
	# 西町三丁目駅, with its own small town around the terminus
	var west_ground := StaticBody3D.new()
	west_ground.position = Vector3(-90, -0.5, 85)
	add_child(west_ground)
	_box(west_ground, Vector3(88, 1, 96), Vector3.ZERO, Color(0.38, 0.69, 0.39))
	var wg_shape := CollisionShape3D.new()
	var wg_box := BoxShape3D.new()
	wg_box.size = Vector3(88, 1, 96)
	wg_shape.shape = wg_box
	west_ground.add_child(wg_shape)
	_box(self, Vector3(56, 0.08, 6), Vector3(-90, 0.04, 104),
		Color(0.55, 0.56, 0.6))
	_box(self, Vector3(6, 0.08, 40), Vector3(-95, 0.04, 96),
		Color(0.55, 0.56, 0.6))
	for house in [[Vector3(-108, 0, 94), Color(0.98, 0.85, 0.7), ""],
			[Vector3(-82, 0, 110), Color(0.85, 0.92, 0.98), "パンや"],
			[Vector3(-104, 0, 112), Color(0.96, 0.85, 0.9), "ケーキや"],
			[Vector3(-76, 0, 92), Color(0.9, 0.95, 0.85), ""]]:
		var pos: Vector3 = house[0]
		_solid_box(pos + Vector3(0, 2.0, 0), Vector3(7, 4.0, 7), house[1])
		_box(self, Vector3(8.0, 0.35, 8.0), pos + Vector3(0, 4.4, 0),
			Color(0.55, 0.35, 0.85))
		_box(self, Vector3(1.3, 2.4, 0.1), pos + Vector3(0, 1.2, 3.54),
			Color(0.5, 0.35, 0.22))
		if house[2] != "":
			_sign(house[2], pos + Vector3(0, 4.0, 4.2), Color(0.7, 0.35, 0.25))
	_sign("西町三丁目", Vector3(-95, 5.5, 104), Color(0.55, 0.35, 0.85), null, 1.3)
	# hedge around the little town so nobody falls off its edge
	# south hedge, with a gap where the 西町トンネル comes out
	_solid_box(Vector3(-108.25, 0.55, 118), Vector3(20.5, 1.1, 0.5),
		Color(0.3, 0.58, 0.34))
	_solid_box(Vector3(-73.75, 0.55, 118), Vector3(24.5, 1.1, 0.5),
		Color(0.3, 0.58, 0.34))
	_solid_box(Vector3(-118, 0.55, 88), Vector3(0.5, 1.1, 60),
		Color(0.3, 0.58, 0.34))
	_solid_box(Vector3(-91, 0.55, 58), Vector3(54, 1.1, 0.5),
		Color(0.3, 0.58, 0.34))
	for tx in [-112.0, -70.0, -64.0]:
		_tree(Vector3(tx, 0, 96), 1.15)
	# viaduct deck, pillars, track and overhead wire
	_solid_box(Vector3(-65, RAIL_ELEV - 0.2, 80), Vector3(98, 0.4, 5.2),
		Color(0.74, 0.74, 0.72))
	for gz in [77.55, 82.45]:
		_box(self, Vector3(98, 1.0, 0.3), Vector3(-65, RAIL_ELEV - 0.5, gz),
			Color(0.66, 0.66, 0.64))
	for i in 5:
		var px := -108.0 + i * 20.0
		for pz in [77.9, 82.1]:
			_cylinder(self, 0.45, RAIL_ELEV - 0.4,
				Vector3(px, (RAIL_ELEV - 0.4) / 2.0, pz), Color(0.72, 0.72, 0.7))
		_box(self, Vector3(0.8, 0.5, 5.6), Vector3(px, RAIL_ELEV - 0.65, 80),
			Color(0.7, 0.7, 0.68))
	_box(self, Vector3(98, 0.16, 4.2), Vector3(-65, RAIL_ELEV + 0.08, 80),
		Color(0.62, 0.6, 0.58))
	for i in 50:
		_box(self, Vector3(0.5, 0.12, 2.6),
			Vector3(-112 + i * 2.0, RAIL_ELEV + 0.18, 80), Color(0.5, 0.38, 0.26))
	for rz in [79.25, 80.75]:
		_box(self, Vector3(98, 0.16, 0.14), Vector3(-65, RAIL_ELEV + 0.3, rz),
			Color(0.72, 0.74, 0.8))
	for i in 8:
		var px := -108.0 + i * 12.0
		_cylinder(self, 0.11, 6.2, Vector3(px, RAIL_ELEV + 3.1, 76.8),
			Color(0.45, 0.48, 0.55))
		_box(self, Vector3(0.14, 0.14, 3.6), Vector3(px, RAIL_ELEV + 5.9, 78.5),
			Color(0.45, 0.48, 0.55))
	_box(self, Vector3(98, 0.06, 0.06), Vector3(-65, RAIL_ELEV + 5.75, 80),
		Color(0.3, 0.32, 0.38))
	_solid_box(Vector3(-112.5, RAIL_ELEV + 0.7, 80), Vector3(0.5, 1.4, 2.6),
		Color(0.85, 0.35, 0.3))
	_solid_box(Vector3(-16.5, RAIL_ELEV + 0.7, 80), Vector3(0.5, 1.4, 2.6),
		Color(0.85, 0.35, 0.3))
	_sign("西町三丁目線", Vector3(-14, RAIL_ELEV + 3.2, 74),
		Color(0.55, 0.35, 0.85), null, 1.1)
	_build_nishimachi_station(-30.0, "ゆうえんち駅")
	_build_nishimachi_station(-95.0, "西町三丁目駅")
	var train := _build_white_blue_train()
	for i in 3:
		_nishimachi_cars.append(train["cars"][i])
	for i in range(3, 6):
		(train["cars"][i] as Node3D).visible = false
	for i in 3:
		_nishimachi_cocks.append(train["cocks"][i])
	_place_nishimachi_cars()


func _place_nishimachi_cars() -> void:
	for i in _nishimachi_cars.size():
		var car := _nishimachi_cars[i]
		car.position = Vector3(_nishimachi_x + (float(i) - 1.0) * 5.6,
			RAIL_ELEV + 0.18, 80)
		car.rotation.y = PI / 2.0 if _nishimachi_dir < 0.0 else -PI / 2.0
	if _state in ["nishimachi", "nishimachi_driver"] and _ride_rider != null:
		var rider_x := _nishimachi_x + (_nishimachi_dir * 5.6
			if _state == "nishimachi_driver" else 0.0)
		_ride_rider.global_position = Vector3(rider_x,
			RAIL_ELEV + 1.15, 80)
		_ride_rider.rotation.y = -PI / 2.0 if _nishimachi_dir < 0.0 else PI / 2.0
		_player.global_position = _ride_rider.global_position


func _update_nishimachi(delta: float) -> void:
	if _nishimachi_cars.is_empty():
		return
	if _nishimachi_cock_pulled:
		_nishimachi_speed = maxf(_nishimachi_speed - delta * 6.0, 0.0)
		_nishimachi_x = clampf(
			_nishimachi_x + _nishimachi_dir * _nishimachi_speed * delta,
			-95.0, -30.0)
		_nishimachi_doors_open = true
		_place_nishimachi_cars()
		for board in _nishimachi_boards:
			board.text = "⚠️ 非常用ドアコック使用中"
		return
	if _nishimachi_manual:
		# one-man operation on the 西町三丁目線, like the main line:
		# E/Y doors, W accelerate, S brake, F get off at a station
		var throttle := _nishimachi_test_input
		if Input.is_physical_key_pressed(KEY_W) \
				or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) \
				or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 1.0
		if _nishimachi_doors_open:
			throttle = minf(throttle, 0.0)
		if _quake_train_suspended() or _rail_emergency:
			throttle = minf(throttle, 0.0)
		if throttle > 0.0:
			if _nishimachi_speed <= 0.01:
				_play_sfx("depart", -10.0)
			_nishimachi_speed = minf(_nishimachi_speed + delta * 2.5, 14.0)
		elif throttle < 0.0:
			_nishimachi_speed = maxf(_nishimachi_speed - delta * 3.0, 0.0)
		else:
			_nishimachi_speed = maxf(_nishimachi_speed - delta * 0.25, 0.0)
		_nishimachi_x = clampf(
			_nishimachi_x + _nishimachi_dir * _nishimachi_speed * delta,
			-95.0, -30.0)
		if _nishimachi_x <= -95.0 or _nishimachi_x >= -30.0:
			_nishimachi_speed = 0.0
		if _nishimachi_speed <= 0.01 and _nishimachi_doors_open:
			if _nishimachi_x <= -94.0:
				_nishimachi_dir = 1.0
			elif _nishimachi_x >= -31.0:
				_nishimachi_dir = -1.0
		_place_nishimachi_cars()
		var manual_board := "西町三丁目線 運転士さんが運転中"
		for board in _nishimachi_boards:
			if board.text != manual_board:
				board.text = manual_board
		return
	var target_x := -95.0 if _nishimachi_dir < 0.0 else -30.0
	var dest_name := "西町三丁目" if _nishimachi_dir < 0.0 else "ゆうえんち"
	if _nishimachi_dwell > 0.0:
		_nishimachi_dwell -= delta
		_nishimachi_speed = 0.0
		if _nishimachi_dwell <= 0.0:
			_play_sfx("depart", -10.0)
			if _state == "nishimachi":
				_show_prompt("🚃 西町三丁目線が出発します。%sゆきです" % dest_name, 3.5)
	else:
		var remaining := absf(target_x - _nishimachi_x)
		var target_speed := clampf(remaining * 0.5, 0.8, 12.0)
		if _quake_train_suspended() or _rail_emergency:
			target_speed = 0.0
		_nishimachi_speed = move_toward(_nishimachi_speed, target_speed,
			delta * 2.5)
		_nishimachi_x += _nishimachi_dir * _nishimachi_speed * delta
		if remaining <= _nishimachi_speed * delta + 0.05:
			_nishimachi_x = target_x
			_nishimachi_speed = 0.0
			_nishimachi_dwell = 12.0
			_nishimachi_dir = -_nishimachi_dir
			_play_sfx("chime", -8.0)
			if _state == "nishimachi":
				_show_prompt("🚃 %s駅に着きました。E/Yで降りられます" %
					("西町三丁目" if target_x < -60.0 else "ゆうえんち"), 4.0)
	_place_nishimachi_cars()
	var board_text := "西町三丁目線 %sゆき %s" % [dest_name,
		"停車中" if _nishimachi_dwell > 0.0 else "接近中"]
	for board in _nishimachi_boards:
		if board.text != board_text:
			board.text = board_text


func _board_nishimachi() -> bool:
	if _state != "play" or _nishimachi_dwell <= 0.0:
		return false
	var p := _player.global_position
	if p.y < RAIL_ELEV or p.x > -15.0 or p.z < 82.5 or p.z > 90.0 \
			or absf(p.x - _nishimachi_x) > 13.0:
		return false
	var front_x := _nishimachi_x + _nishimachi_dir * 5.6
	var as_driver := absf(p.x - front_x) < 3.2
	_state = "nishimachi_driver" if as_driver else "nishimachi"
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	if as_driver:
		_nishimachi_manual = true
		_nishimachi_doors_open = true
		_nishimachi_speed = 0.0
		_show_prompt("運転士になりました！ E/Yでドアを閉めて、Wで発車です", 4.5)
	else:
		_show_prompt("🚃 西町三丁目線に乗りました", 3.5)
	_place_nishimachi_cars()
	return true


func _emergency_exit_train() -> void:
	# out of a train stopped between stations (door cock pulled):
	# step down onto the viaduct beside the train and walk from there
	var kind := _state
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	if kind == "nishimachi":
		_player.global_position = Vector3(_nishimachi_x, RAIL_ELEV + 1.1, 84.5)
	else:
		_player.global_position = Vector3(3.2, RAIL_ELEV + 1.1,
			_ride_rider.global_position.z)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("線路の横に降りました。高架の上を歩いて駅へどうぞ。電車に戻るときはドアの前でE/Y", 5.0)


func _board_stopped_train() -> bool:
	# reboard a train stopped between stations with its door cock
	# pulled, from the viaduct beside it, to reset the cock
	var p := _player.global_position
	if p.y < RAIL_ELEV:
		return false
	if _rail_cock_pulled and _rail_speed <= 0.1 and not _rail_in_depot \
			and p.x > 1.0 and p.x < 6.4 \
			and absf(p.z - _rail_center_z) <= 17.0:
		_state = "rail"
		_train_walk_offset = clampf(p.z - _rail_center_z, -14.0, 14.0)
		_train_walk_x = -0.5
	elif _limited_cock_pulled and _limited_speed <= 0.1 \
			and p.x > 1.0 and p.x < 6.4 and _limited_cars.size() > 0 \
			and absf(p.z - (_limited_cars[2] as Node3D).global_position.z) <= 17.0:
		_state = "limited"
		_train_walk_offset = clampf(
			(_limited_cars[2] as Node3D).global_position.z - p.z, -14.0, 14.0)
		_train_walk_x = -0.5
	elif _nishimachi_cock_pulled and _nishimachi_speed <= 0.1 \
			and absf(p.x - _nishimachi_x) <= 10.0 and p.z > 82.0 and p.z < 90.0:
		_state = "nishimachi"
	else:
		return false
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("電車に戻りました。非常用ドアコックの近くでE/Yを押すと戻せます", 4.0)
	return true


func _exit_nishimachi() -> void:
	_nishimachi_manual = false
	_nishimachi_dwell = maxf(_nishimachi_dwell, 6.0)
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_player.global_position = Vector3(_nishimachi_x, RAIL_ELEV + 1.1, 86)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("🚃 %s駅に着きました" %
		("西町三丁目" if _nishimachi_x < -60.0 else "ゆうえんち"), 3.0)

func _build_platform_doors(center_z: float, sign_color: Color) -> void:
	# half-height platform screen doors along the platform edge (x=5.85),
	# with an opening at every train door (6 cars x 2 doors)
	var edge_x := 5.85
	var base_y := RAIL_ELEV + 0.9
	var openings: Array = []
	for i in 6:
		var car_offset := (float(i) - 2.5) * 5.6
		for dz in [-1.25, 1.25]:
			openings.append(center_z + car_offset + dz)
	openings.sort()
	# fixed panels between the openings
	var cursor := center_z - 18.0
	for opening in openings:
		var start := float(opening) - 0.85
		if start > cursor:
			var length := start - cursor
			_solid_box(Vector3(edge_x, base_y + 0.65, cursor + length / 2.0),
				Vector3(0.14, 1.3, length), Color(0.75, 0.85, 0.92))
			_box(self, Vector3(0.2, 0.14, length),
				Vector3(edge_x, base_y + 1.36, cursor + length / 2.0), sign_color)
		cursor = float(opening) + 0.85
	if center_z + 18.0 > cursor:
		var length := center_z + 18.0 - cursor
		_solid_box(Vector3(edge_x, base_y + 0.65, cursor + length / 2.0),
			Vector3(0.14, 1.3, length), Color(0.75, 0.85, 0.92))
		_box(self, Vector3(0.2, 0.14, length),
			Vector3(edge_x, base_y + 1.36, cursor + length / 2.0), sign_color)
	# sliding panels at each opening, moving with the train doors
	for opening in openings:
		for dir in [-1.0, 1.0]:
			var panel := Node3D.new()
			panel.position = Vector3(edge_x, base_y, float(opening) + dir * 0.425)
			add_child(panel)
			_box(panel, Vector3(0.12, 1.3, 0.85), Vector3(0, 0.65, 0),
				Color(0.55, 0.75, 0.92))
			_box(panel, Vector3(0.16, 0.16, 0.85), Vector3(0, 1.36, 0),
				Color(0.98, 0.85, 0.3))
			_box(panel, Vector3(0.14, 0.5, 0.6), Vector3(0, 0.85, 0),
				Color(0.8, 0.92, 1.0), true)
			var body := StaticBody3D.new()
			panel.add_child(body)
			var shape := CollisionShape3D.new()
			var box_shape := BoxShape3D.new()
			box_shape.size = Vector3(0.16, 1.3, 0.85)
			shape.shape = box_shape
			shape.position = Vector3(0, 0.65, 0)
			body.add_child(shape)
			_platform_doors.append({"station_z": center_z, "node": panel,
				"closed_z": panel.position.z, "dir": dir})
	_sign("ホームドア", Vector3(3.2, RAIL_ELEV + 3.1, center_z + 17.5), sign_color)



func _build_emergency_button(pos: Vector3, label: String) -> void:
	_solid_box(pos + Vector3(0, 0.65, 0), Vector3(0.55, 1.3, 0.55),
		Color(0.98, 0.85, 0.25))
	_box(self, Vector3(0.62, 0.5, 0.62), pos + Vector3(0, 1.45, 0),
		Color(0.92, 0.3, 0.22))
	var button := _sphere(self, 0.2, pos + Vector3(0, 1.78, 0),
		Color(0.95, 0.18, 0.14), Vector3(1, 0.65, 1), true)
	_sign("非常停止", pos + Vector3(0, 2.35, 0), Color(0.9, 0.22, 0.16), null, 0.62)
	_emergency_buttons.append({"pos": pos, "label": label, "button": button})


func _nearest_emergency_button() -> Dictionary:
	var p := _player.global_position
	var best: Dictionary = {}
	var best_dist := 2.7
	for entry in _emergency_buttons:
		var pos: Vector3 = entry["pos"]
		var dist := p.distance_to(pos + Vector3(0, 1.0, 0))
		if dist < best_dist:
			best_dist = dist
			best = entry
	return best


func _press_emergency_button() -> bool:
	var entry := _nearest_emergency_button()
	if entry.is_empty() or _state in ["rail", "driver", "limited", "limited_driver"]:
		return false
	if not _rail_emergency:
		_rail_emergency = true
		_play_sfx("chime", -4.0)
		_show_prompt("🚨 非常停止ボタン（%s）！ 電車を止めます。もう一度押すと復旧します"
			% entry["label"], 5.0)
	elif _rail_speed > 0.05 or _limited_speed > 0.05:
		_show_prompt("🚨 電車が止まるまで待ってください", 2.5)
	else:
		_rail_emergency = false
		# resume toward the original destination: a train held between
		# stations keeps its direction and its doors stay shut, instead
		# of dwelling mid-track and departing back the way it came.
		# A train in or entering/leaving the depot keeps that movement.
		if not _rail_in_depot and not _rail_to_depot \
				and not _rail_from_depot:
			var station := _rail_nearest_station()
			if station != "":
				_rail_at = station
				_rail_state = "dwell"
				_rail_timer = maxf(_rail_timer, 3.0)
			else:
				_rail_at = ""
				_rail_state = "run"
				_rail_doors_open = false
				_rail_door_amount = 0.0
		_play_sfx("depart", -8.0)
		_show_prompt("✅ 復旧しました。電車の運転を再開します", 4.0)
	return true



func _build_town() -> void:
	# a small town around まち駅: houses, shops and a street
	_box(self, Vector3(72, 0.08, 7), Vector3(20, 0.04, 1946), Color(0.55, 0.56, 0.6))
	_box(self, Vector3(7, 0.08, 34), Vector3(-16, 0.04, 1946), Color(0.55, 0.56, 0.6))
	for i in 12:
		_box(self, Vector3(2.2, 0.1, 0.35), Vector3(-14 + i * 4.5, 0.06, 1946),
			Color(0.98, 0.96, 0.9))
	var houses := [
		[Vector3(-24, 0, 1936), Color(0.98, 0.85, 0.7), Color(0.8, 0.4, 0.35), ""],
		[Vector3(-24, 0, 1956), Color(0.85, 0.92, 0.98), Color(0.4, 0.55, 0.8), ""],
		[Vector3(-13, 0, 1920), Color(0.98, 0.92, 0.8), Color(0.55, 0.7, 0.45), "パンや"],
		[Vector3(-13, 0, 1972), Color(0.96, 0.85, 0.9), Color(0.85, 0.5, 0.65), "ケーキや"],
		[Vector3(20, 0, 1936), Color(0.9, 0.95, 0.85), Color(0.45, 0.65, 0.5), ""],
		[Vector3(20, 0, 1956), Color(0.98, 0.9, 0.75), Color(0.75, 0.5, 0.3), "ほんや"],
		[Vector3(-50, 0, 1962), Color(0.95, 0.88, 0.8), Color(0.7, 0.45, 0.4), ""],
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
	for pos in [Vector3(-21, 0, 1941), Vector3(-8, 0, 1951.5), Vector3(16, 0, 1941),
			Vector3(-28, 0, 1950), Vector3(26, 0, 1950)]:
		_tree(pos, 1.1)
	_sign("まち", Vector3(-16, 5.5, 1946), Color(0.3, 0.5, 0.7), null, 1.3)
	# street south of the station, connecting the town to the player's house
	_box(self, Vector3(52, 0.08, 6), Vector3(4, 0.04, 1966), Color(0.55, 0.56, 0.6))
	_box(self, Vector3(5, 0.08, 22), Vector3(24, 0.04, 1956), Color(0.55, 0.56, 0.6))
	_sign("じぶんのいえ →", Vector3(-8, 3.2, 1962), Color(0.8, 0.4, 0.3))
	_build_skyscraper()
	_build_school()
	_build_mansion()
	_build_hotel()
	_build_train_wash()
	_build_player_house()


func _build_train_wash() -> void:
	# train wash over both depot tracks: brushes, foam and sparkles
	# make every train that passes through shiny
	for track_x in [8.0, 16.0]:
		for gz in [1971.0, 1977.0]:
			for side in [-2.3, 2.3]:
				_box(self, Vector3(0.45, 5.6, 0.45),
					Vector3(track_x + side, RAIL_ELEV + 2.8, gz), Color(0.35, 0.6, 0.85))
			_box(self, Vector3(5.4, 0.5, 0.5), Vector3(track_x, RAIL_ELEV + 5.7, gz),
				Color(0.35, 0.6, 0.85))
		for side in [-1.85, 1.85]:
			var brush := _cylinder(self, 0.55, 4.4,
				Vector3(track_x + side, RAIL_ELEV + 2.4, 1974), Color(0.45, 0.75, 0.95))
			_wash_brushes.append(brush)
			var brush2 := _cylinder(self, 0.45, 4.4,
				Vector3(track_x + side, RAIL_ELEV + 2.4, 1976.2), Color(0.65, 0.88, 1.0))
			_wash_brushes.append(brush2)
		# foam bubbles and sparkles around the wash
		for i in 14:
			var foam := _sphere(self, 0.32,
				Vector3(track_x + (-1.6 if i % 2 == 0 else 1.6),
				RAIL_ELEV + 1.2 + (i % 5) * 0.8, 1972.5 + (i % 4) * 1.1),
				Color(0.98, 0.99, 1.0), Vector3.ONE, true)
			_wash_foam.append(foam)
	_sign("🫧 洗車場", Vector3(12, RAIL_ELEV + 7.0, 1974), Color(0.3, 0.6, 0.9), null, 1.2)
	_sign("電車ピカピカ✨", Vector3(12, RAIL_ELEV + 6.0, 1974), Color(0.95, 0.75, 0.3), null, 0.8)


func _update_train_wash(delta: float) -> void:
	var train_near := absf(_rail_center_z - 1974.0) < 24.0 \
		or (_limited_cars.size() == 6 \
		and absf((_limited_cars[2].position.z \
		+ _limited_cars[3].position.z) * 0.5 - 1974.0) < 24.0)
	for brush_v in _wash_brushes:
		var brush: Node3D = brush_v
		brush.rotation.y += delta * (6.0 if train_near else 1.2)
	for i in _wash_foam.size():
		var foam: Node3D = _wash_foam[i]
		foam.visible = train_near
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006 + i) * 0.25
		foam.scale = Vector3.ONE * pulse


func _build_hotel() -> void:
	# 15-storey hotel west of the mansion, same height as the mansion
	var base := Vector3(-58, 0, 1978)
	_box(self, Vector3(30, 0.12, 24), base + Vector3(0, 0.06, 0),
		Color(0.82, 0.88, 0.78))
	_box(self, Vector3(5, 0.08, 14), base + Vector3(0, 0.04, -13),
		Color(0.88, 0.84, 0.76))  # entrance path
	_solid_box(base + Vector3(0, 22.5, 0), Vector3(24, 45, 12),
		Color(0.96, 0.93, 0.88))
	for floor_i in 15:
		var fy := floor_i * 3.0
		_box(self, Vector3(24.4, 0.35, 12.4), base + Vector3(0, fy + 0.15, 0),
			Color(0.75, 0.55, 0.4))
		for room_i in 6:
			var rx := -10.0 + room_i * 4.0
			var lit := (floor_i * 6 + room_i) % 4 == 0
			_box(self, Vector3(2.4, 1.9, 0.1), base + Vector3(rx, fy + 1.7, -6.05),
				Color(1.0, 0.9, 0.6) if lit else Color(0.62, 0.8, 0.95), lit)
			_box(self, Vector3(3.2, 0.18, 1.4), base + Vector3(rx, fy + 0.35, -6.7),
				Color(0.85, 0.8, 0.74))
			_box(self, Vector3(3.2, 0.9, 0.12), base + Vector3(rx, fy + 0.85, -7.35),
				Color(0.7, 0.72, 0.75))
			_box(self, Vector3(2.4, 1.9, 0.1), base + Vector3(rx, fy + 1.7, 6.05),
				Color(0.62, 0.8, 0.95))
	_box(self, Vector3(25, 1.0, 13), base + Vector3(0, 45.5, 0),
		Color(0.72, 0.42, 0.35))
	_sign("🏨 ホテル ゆうえんち", base + Vector3(0, 47.5, 0),
		Color(0.85, 0.45, 0.3), null, 1.4)
	_sign("15階建て", base + Vector3(0, 46.2, -6.8), Color(0.85, 0.45, 0.3))
	# entrance canopy and glass doors on the north face
	_box(self, Vector3(10, 0.4, 4), base + Vector3(0, 4.2, -8),
		Color(0.72, 0.42, 0.35))
	for px in [-4.5, 4.5]:
		_cylinder(self, 0.25, 4.2, base + Vector3(px, 2.1, -9.6),
			Color(0.9, 0.88, 0.84))
	_box(self, Vector3(6, 3.4, 0.15), base + Vector3(0, 1.7, -6.1),
		Color(0.7, 0.88, 1.0), true)
	_sign("🏨 ホテル", base + Vector3(0, 5.2, -8), Color(0.85, 0.45, 0.3))
	_tree(base + Vector3(-14, 0, -9), 1.1)
	_tree(base + Vector3(14, 0, -9), 1.1)
	_build_hotel_interior()


func _build_hotel_interior() -> void:
	# hidden lobby + guest floor, and one reusable guest room
	var room := Node3D.new()
	room.position = Vector3(0, 0, -560)
	add_child(room)
	_hotel_interior = room
	var wall := Color(0.97, 0.93, 0.86)
	_solid_box(Vector3(0, -0.1, 0), Vector3(44, 0.2, 16), Color(0.88, 0.8, 0.68), room)
	_box(room, Vector3(20, 0.06, 6), Vector3(-10, 0.03, 0), Color(0.75, 0.35, 0.35))
	_solid_box(Vector3(0, 2.5, -8), Vector3(44, 5, 0.4), wall, room)
	_solid_box(Vector3(0, 2.5, 8), Vector3(44, 5, 0.4), wall, room)
	_solid_box(Vector3(-22, 2.5, 0), Vector3(0.4, 5, 16), wall, room)
	_solid_box(Vector3(22, 2.5, 0), Vector3(0.4, 5, 16), wall, room)
	# lobby: front desk, sofas, Christmas tree, elevator, exit
	_sign("🏨 ホテル ゆうえんち ロビー", Vector3(-12, 4.2, -7.4),
		Color(0.85, 0.45, 0.3), room, 1.1)
	_solid_box(Vector3(-12, 0.6, -5.5), Vector3(8, 1.2, 1.4),
		Color(0.55, 0.4, 0.3), room)
	_sign("フロント", Vector3(-12, 2.2, -5.5), Color(0.85, 0.5, 0.3), room)
	var clerk_parts := _build_character(room, Color(0.85, 0.4, 0.4),
		Color(0.3, 0.3, 0.4), false)
	(clerk_parts["root"] as Node3D).position = Vector3(-12, 0, -6.8)
	for sx in [-18.0, -6.0]:
		_solid_box(Vector3(sx, 0.55, 2.5), Vector3(3.4, 1.1, 1.4),
			Color(0.65, 0.45, 0.55), room)
	_cylinder(room, 0.12, 1.0, Vector3(-19.5, 0.5, -5.5), Color(0.5, 0.35, 0.25))
	for tier in 3:
		var cone := _cylinder(room, 1.5 - tier * 0.4, 1.4,
			Vector3(-19.5, 1.6 + tier * 1.1, -5.5), Color(0.25, 0.6, 0.35))
		cone.scale = Vector3(1, 1, 1)
	for oi in 12:
		_sphere(room, 0.13, Vector3(-19.5 + sin(oi * 2.4) * 1.1,
			1.3 + oi * 0.28, -5.5 + cos(oi * 2.4) * 1.1),
			[Color(1, 0.4, 0.4), Color(1, 0.85, 0.35),
			Color(0.5, 0.8, 1)][oi % 3], Vector3.ONE, true)
	_box(room, Vector3(2.4, 3.4, 0.15), Vector3(-2, 1.7, -7.7),
		Color(0.75, 0.8, 0.85), true)
	_sign("🛗 エレベーター（客室階へ）", Vector3(-2, 4.0, -7.4),
		Color(0.4, 0.55, 0.8), room)
	_box(room, Vector3(2.2, 3.2, 0.15), Vector3(-20.5, 1.6, 7.7),
		Color(0.55, 0.75, 0.9), true)
	_sign("そとへ", Vector3(-20.5, 3.8, 7.4), Color(0.4, 0.55, 0.35), room)
	# guest floor corridor with four room doors (15F)
	# solid partition: lobby and guest corridor connect only by elevator
	_solid_box(Vector3(1.5, 2.5, 0), Vector3(0.4, 5, 16), wall, room)
	_sign("15階 客室フロア", Vector3(11, 4.2, -7.4), Color(0.85, 0.45, 0.3), room, 1.1)
	_box(room, Vector3(22, 0.06, 4), Vector3(11, 0.03, 0), Color(0.45, 0.55, 0.75))
	for ri in 4:
		var rx := 4.0 + ri * 5.0
		_box(room, Vector3(1.8, 3.0, 0.15), Vector3(rx, 1.5, -7.7),
			Color(0.6, 0.42, 0.3))
		_sphere(room, 0.1, Vector3(rx + 0.6, 1.5, -7.55),
			Color(0.95, 0.8, 0.3), Vector3.ONE, true)
		_sign("%d号室" % (1501 + ri), Vector3(rx, 3.6, -7.4),
			Color(0.85, 0.5, 0.3), room)
	_box(room, Vector3(2.4, 3.4, 0.15), Vector3(20.5, 1.7, -7.7),
		Color(0.75, 0.8, 0.85), true)
	_sign("🛗 エレベーター（ロビーへ）", Vector3(20.5, 4.0, -7.4),
		Color(0.4, 0.55, 0.8), room)
	room.visible = false
	# one guest room, reused for every room number
	var guest := Node3D.new()
	guest.position = Vector3(0, 0, -600)
	add_child(guest)
	_hotel_room = guest
	_solid_box(Vector3(0, -0.1, 0), Vector3(14, 0.2, 11), Color(0.9, 0.82, 0.7), guest)
	_solid_box(Vector3(0, 2.5, -5.5), Vector3(14, 5, 0.4), wall, guest)
	_solid_box(Vector3(0, 2.5, 5.5), Vector3(14, 5, 0.4), wall, guest)
	_solid_box(Vector3(-7, 2.5, 0), Vector3(0.4, 5, 11), wall, guest)
	_solid_box(Vector3(7, 2.5, 0), Vector3(0.4, 5, 11), wall, guest)
	_hotel_room_sign = _sign("1501号室", Vector3(0, 4.2, -5.0),
		Color(0.85, 0.45, 0.3), guest, 1.1)
	for wx in [-3.5, 0.0, 3.5]:
		_box(guest, Vector3(2.6, 2.2, 0.08), Vector3(wx, 2.8, -5.25),
			Color(0.7, 0.88, 1.0), true)
	# two beds, desk, TV, sofa, bath corner, exit door
	for bx in [-4.2, -0.6]:
		_solid_box(Vector3(bx, 0.35, -2.8), Vector3(2.4, 0.7, 4.2),
			Color(0.55, 0.4, 0.28), guest)
		_box(guest, Vector3(2.2, 0.35, 4.0), Vector3(bx, 0.85, -2.8),
			Color(0.98, 0.97, 0.95))
		_box(guest, Vector3(2.25, 0.22, 2.6), Vector3(bx, 1.0, -2.1),
			Color(0.85, 0.45, 0.45))
		_box(guest, Vector3(1.6, 0.3, 0.9), Vector3(bx, 1.05, -4.4),
			Color(1.0, 0.98, 0.94))
	_solid_box(Vector3(4.8, 0.75, -4.4), Vector3(3.2, 0.18, 1.4),
		Color(0.7, 0.52, 0.36), guest)
	_solid_box(Vector3(4.8, 0.45, -3.2), Vector3(0.95, 0.9, 0.95),
		Color(0.45, 0.65, 0.9), guest)
	_solid_box(Vector3(5.6, 0.4, 0.5), Vector3(2.6, 0.8, 0.7),
		Color(0.5, 0.38, 0.28), guest)
	_box(guest, Vector3(2.4, 1.5, 0.1), Vector3(5.6, 1.8, 0.2),
		Color(0.25, 0.45, 0.7), true)
	_tv_news_signs.append(_sign("📺 ニュース", Vector3(5.6, 1.8, 0.45),
		Color(0.85, 0.2, 0.2), guest, 0.42))
	_solid_box(Vector3(2.8, 0.55, 3.4), Vector3(3.2, 1.1, 1.4),
		Color(0.65, 0.45, 0.55), guest)
	_solid_box(Vector3(-5.2, 0.5, 3.9), Vector3(3.0, 1.0, 1.7),
		Color(0.95, 0.97, 0.98), guest)
	_box(guest, Vector3(2.7, 0.15, 1.4), Vector3(-5.2, 0.95, 3.9),
		Color(0.6, 0.85, 0.98), true)
	_sign("おふろ", Vector3(-5.2, 2.0, 3.9), Color(0.35, 0.6, 0.85), guest)
	_box(guest, Vector3(1.8, 3.0, 0.15), Vector3(6.0, 1.5, 5.25),
		Color(0.6, 0.42, 0.3))
	_sign("廊下へ", Vector3(6.0, 3.6, 5.0), Color(0.4, 0.55, 0.35), guest)
	guest.visible = false


func _hotel_teleport(pos: Vector3, prompt: String) -> void:
	_player.global_position = pos
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -8.0)
	_show_prompt(prompt, 4.5)


func _toggle_hotel() -> bool:
	var p := _player.global_position
	if _hotel_stage != "" and p.z > -500.0:
		_clear_interior_state()
	if _hotel_stage == "" and p.z < -540.0 and p.z > -580.0:
		# inside the hidden hotel but stage was lost: recover as lobby
		_hotel_stage = "lobby" if p.x < 1.5 else "floor"
		_hotel_interior.visible = true
	if _hotel_stage == "lobby":
		if p.distance_to(Vector3(-20.5, 0, -552.5)) < 3.6:
			_hotel_stage = ""
			_hotel_interior.visible = false
			_hotel_teleport(Vector3(-58, 0.2, 1968.5), "ホテルのそとに出ました")
			return true
		if p.distance_to(Vector3(-2, 0, -567.5)) < 3.8:
			_hotel_stage = "floor"
			_hotel_teleport(Vector3(20.5, 0.2, -565.5),
				"🛗 15階の客室フロアです。好きな部屋に入れます")
			return true
		return false
	if _hotel_stage == "floor":
		if p.distance_to(Vector3(20.5, 0, -567.5)) < 3.8:
			_hotel_stage = "lobby"
			_hotel_teleport(Vector3(-2, 0.2, -565.5), "🛗 ロビーに戻りました")
			return true
		for ri in 4:
			var rx := 4.0 + ri * 5.0
			if p.distance_to(Vector3(rx, 0, -567.5)) < 2.6:
				_hotel_stage = "room"
				_hotel_room_no = 1501 + ri
				_hotel_room_sign.text = "%d号室" % _hotel_room_no
				_hotel_interior.visible = false
				_hotel_room.visible = true
				_hotel_teleport(Vector3(6.0, 0.2, -596.5),
					"%d号室です。ベッド・テレビ・おふろがあります" % _hotel_room_no)
				return true
		return false
	if _hotel_stage == "room":
		if p.distance_to(Vector3(6.0, 0, -594.8)) < 2.8:
			_hotel_stage = "floor"
			_hotel_room.visible = false
			_hotel_interior.visible = true
			var rx := 4.0 + (_hotel_room_no - 1501) * 5.0
			_hotel_teleport(Vector3(rx, 0.2, -565.5), "廊下に出ました")
			return true
		return false
	if _state != "play":
		return false
	if p.distance_to(Vector3(-58, 0, 1971.5)) < 4.2:
		_hotel_stage = "lobby"
		_hotel_interior.visible = true
		_hotel_teleport(Vector3(-20.5, 0.2, -554.5),
			"🏨 ホテル ゆうえんちのロビーです。エレベーターで客室階へ")
		return true
	return false


func _build_school() -> void:
	# ゆうえんち小学校 west of town; homework is handed out here
	var base := Vector3(-46, 0, 1940)
	_box(self, Vector3(34, 0.1, 26), base + Vector3(0, 0.05, 0),
		Color(0.85, 0.8, 0.68))  # schoolyard
	_box(self, Vector3(20, 0.08, 5), Vector3(-24, 0.04, 1940),
		Color(0.88, 0.84, 0.76))  # path to the town street
	_solid_box(base + Vector3(0, 5.25, 0), Vector3(24, 10.5, 11),
		Color(0.97, 0.94, 0.87))
	for floor_i in 3:
		var fy := floor_i * 3.5
		_box(self, Vector3(24.4, 0.3, 11.4), base + Vector3(0, fy + 0.15, 0),
			Color(0.75, 0.5, 0.4))
		for room_i in 6:
			var rx := -10.0 + room_i * 4.0
			_box(self, Vector3(2.6, 2.0, 0.1), base + Vector3(rx, fy + 2.0, 5.55),
				Color(0.65, 0.82, 0.95))
			_box(self, Vector3(2.6, 2.0, 0.1), base + Vector3(rx, fy + 2.0, -5.55),
				Color(0.65, 0.82, 0.95))
	_box(self, Vector3(25, 0.8, 12), base + Vector3(0, 10.9, 0),
		Color(0.6, 0.4, 0.35))
	# clock tower with a big clock
	_solid_box(base + Vector3(0, 7.5, 6.2), Vector3(4.5, 15, 2.5),
		Color(0.98, 0.9, 0.8))
	var clock_face := _cylinder(self, 1.6, 0.25, base + Vector3(0, 13.2, 7.6),
		Color(0.98, 0.98, 0.95))
	clock_face.rotation.x = PI / 2.0
	var school_minute := Node3D.new()
	school_minute.position = base + Vector3(0, 13.2, 7.78)
	add_child(school_minute)
	_box(school_minute, Vector3(0.18, 1.2, 0.1), Vector3(0, 0.5, 0),
		Color(0.2, 0.2, 0.25))
	var school_hour := Node3D.new()
	school_hour.position = base + Vector3(0, 13.2, 7.8)
	add_child(school_hour)
	_box(school_hour, Vector3(0.24, 0.9, 0.1), Vector3(0, 0.36, 0),
		Color(0.2, 0.2, 0.25))
	_analog_clocks.append({"hour": school_hour,
		"minute": school_minute, "axis": "z"})
	_box(self, Vector3(5.2, 0.6, 3.2), base + Vector3(0, 15.3, 6.2),
		Color(0.6, 0.4, 0.35))
	_sign("🏫 ゆうえんち小学校", base + Vector3(0, 16.6, 6.2),
		Color(0.35, 0.55, 0.8), null, 1.2)
	_sign("学校の時間 10:30〜15:30", base + Vector3(5.5, 4.6, 7.8),
		Color(0.85, 0.5, 0.3))
	# entrance, gate pillars and flag
	_box(self, Vector3(4.5, 3.2, 0.15), base + Vector3(0, 1.6, 7.55),
		Color(0.55, 0.75, 0.9), true)
	for px in [-6.0, 6.0]:
		_solid_box(base + Vector3(px, 1.5, 12.5), Vector3(0.8, 3.0, 0.8),
			Color(0.9, 0.85, 0.78))
	_cylinder(self, 0.08, 7.0, base + Vector3(13, 3.5, 10),
		Color(0.85, 0.85, 0.88))
	_box(self, Vector3(2.2, 1.3, 0.06), base + Vector3(14.2, 6.2, 10),
		Color(0.95, 0.95, 0.97))
	_sphere(self, 0.42, base + Vector3(14.2, 6.2, 10.06), Color(0.85, 0.3, 0.3),
		Vector3(1, 1, 0.15))
	_tree(base + Vector3(-14, 0, 10), 1.2)
	_tree(base + Vector3(14, 0, -8), 1.1)
	# teacher waiting at the entrance with today's homework
	var teacher_parts := _build_character(self, Color(0.45, 0.6, 0.9),
		Color(0.3, 0.3, 0.4), false)
	var teacher: Node3D = teacher_parts["root"]
	teacher.position = base + Vector3(3.2, 0, 9.5)
	teacher.rotation.y = PI
	_sign("先生", base + Vector3(3.2, 2.3, 9.5), Color(0.35, 0.55, 0.8))


func _school_open() -> bool:
	return _park_minutes >= 630.0 and _park_minutes < 930.0


func _pickup_homework() -> bool:
	var p := _player.global_position
	if p.distance_to(Vector3(-42.8, 0, 1949.5)) > 3.4:
		return false
	var today := _homework_today()
	var cfg := ConfigFile.new()
	cfg.load("user://homework.cfg")
	if str(cfg.get_value("homework", "done_date", "")) == today:
		_show_prompt("先生「今日の宿題はもう終わってるね。えらい！」", 4.0)
		return true
	if str(cfg.get_value("homework", "received_date", "")) == today:
		_show_prompt("先生「今日の宿題はもう渡したよ。勉強机でやってね」", 4.0)
		return true
	if not _school_open():
		_show_prompt("先生「学校の時間は10:30〜15:30だよ。その時間に来てね」", 4.5)
		return true
	cfg.set_value("homework", "received_date", today)
	cfg.save("user://homework.cfg")
	_play_sfx("chime", -6.0)
	_show_prompt("先生「はい、今日の宿題だよ📚 家の勉強机でやってね」", 5.0)
	return true


func _build_mansion() -> void:
	# a 15-storey apartment block south-west of town, facing the street
	var base := Vector3(-30, 0, 1978)
	_box(self, Vector3(30, 0.1, 20), base + Vector3(0, 0.05, 0),
		Color(0.78, 0.76, 0.72))  # grounds
	_box(self, Vector3(5, 0.08, 14), Vector3(-30, 0.04, 1965),
		Color(0.85, 0.82, 0.75))  # approach path to the street
	_mansion_body = _solid_box(base + Vector3(0, 22.5, 0), Vector3(24, 45, 12),
		Color(0.93, 0.88, 0.8))  # 15 floors, 45m
	_box(self, Vector3(25, 0.6, 13), base + Vector3(0, 45.3, 0),
		Color(0.55, 0.5, 0.48))  # roof slab
	for floor_i in 15:
		var fy := 1.5 + floor_i * 3.0
		# floor band
		_box(self, Vector3(24.2, 0.25, 12.2), base + Vector3(0, fy - 1.35, 0),
			Color(0.8, 0.72, 0.62))
		for unit in 6:
			var ux := -10.0 + unit * 4.0
			var lit := (floor_i + unit) % 4 == 0
			var win := Color(1.0, 0.9, 0.6) if lit else Color(0.65, 0.82, 0.95)
			# north balcony with sliding door and railing
			_box(self, Vector3(3.4, 0.18, 1.5), base + Vector3(ux, fy - 1.15, -6.7),
				Color(0.85, 0.82, 0.78))
			_box(self, Vector3(3.4, 0.9, 0.1), base + Vector3(ux, fy - 0.55, -7.4),
				Color(0.6, 0.68, 0.75))
			_box(self, Vector3(2.4, 2.0, 0.1), base + Vector3(ux, fy, -6.05),
				win, lit)
			# south windows
			_box(self, Vector3(1.8, 1.4, 0.1), base + Vector3(ux, fy + 0.2, 6.05),
				win, lit)
		# side windows
		for side in [-12.05, 12.05]:
			_box(self, Vector3(0.1, 1.4, 2.2), base + Vector3(side, fy + 0.2, 0),
				Color(0.65, 0.82, 0.95), floor_i % 3 == 0)
	# entrance hall, canopy and sign on the north face
	_box(self, Vector3(6, 0.3, 3.4), base + Vector3(0, 3.4, -7.2),
		Color(0.4, 0.55, 0.75))
	_box(self, Vector3(3.2, 2.8, 0.15), base + Vector3(0, 1.4, -6.1),
		Color(0.55, 0.75, 0.9), true)
	_sign("ゆうえんちマンション", base + Vector3(0, 5.2, -7.6),
		Color(0.35, 0.5, 0.75), null, 1.1)
	_sign("15階建て", base + Vector3(0, 47.2, 0), Color(0.85, 0.45, 0.25),
		null, 1.2)
	# bicycle parking and trees
	for i in 6:
		_box(self, Vector3(0.5, 1.0, 1.6), base + Vector3(14.5, 0.5, -4 + i * 1.6),
			[Color(0.85, 0.4, 0.35), Color(0.35, 0.55, 0.85),
			Color(0.45, 0.75, 0.5)][i % 3])
	_sign("🚲 駐輪場", base + Vector3(14.5, 2.2, 0), Color(0.4, 0.6, 0.45))
	for pos in [Vector3(-44, 0, 1968), Vector3(-16, 0, 1968),
			Vector3(-44, 0, 1988), Vector3(-16, 0, 1988)]:
		_tree(pos, 1.1)
	# Kenta, a friend who lives in the mansion
	var parts := _build_character(self, Color(0.95, 0.6, 0.25),
		Color(0.3, 0.45, 0.75), true)
	var kenta_root: Node3D = parts["root"]
	kenta_root.position = Vector3(-26, 0, 1969)
	_sign("健太", Vector3(0, 2.35, 0), Color(0.85, 0.45, 0.2), kenta_root, 0.7)
	_kenta = {"root": kenta_root,
		"rail_card": _make_rail_card(kenta_root, Color(0.95, 0.6, 0.25)),
		"umbrella": _make_umbrella(kenta_root, Color(0.95, 0.6, 0.25)),
		"arm_l": parts["arm_l"],
		"arm_r": parts["arm_r"], "leg_l": parts["leg_l"],
		"leg_r": parts["leg_r"], "target": Vector3(-34, 0, 1969),
		"phase": 0.0, "wait": 0.0}
	_build_kenta_home()
	_build_muse_home()


func _build_kenta_home() -> void:
	# Kenta's flat on the 11th floor (floor level 30m), hidden until entered
	_kenta_room = Node3D.new()
	_kenta_room.position = Vector3(-30, 30, 1978)
	add_child(_kenta_room)
	var room := _kenta_room
	_solid_box(Vector3(0, -0.1, 0), Vector3(12, 0.2, 8),
		Color(0.9, 0.82, 0.7), room)  # floor
	_box(room, Vector3(12, 0.2, 8), Vector3(0, 3.1, 0),
		Color(0.97, 0.95, 0.92))  # ceiling
	_solid_box(Vector3(0, 1.5, 4), Vector3(12, 3, 0.3),
		Color(0.95, 0.9, 0.82), room)  # south wall
	_solid_box(Vector3(-6, 1.5, 0), Vector3(0.3, 3, 8),
		Color(0.95, 0.9, 0.82), room)
	_solid_box(Vector3(6, 1.5, 0), Vector3(0.3, 3, 8),
		Color(0.95, 0.9, 0.82), room)
	# north wall with a wide window onto the balcony
	_solid_box(Vector3(-4.5, 1.5, -4), Vector3(3, 3, 0.3),
		Color(0.95, 0.9, 0.82), room)
	_solid_box(Vector3(4.5, 1.5, -4), Vector3(3, 3, 0.3),
		Color(0.95, 0.9, 0.82), room)
	_solid_box(Vector3(0, 2.75, -4), Vector3(6, 0.5, 0.3),
		Color(0.95, 0.9, 0.82), room)
	_box(room, Vector3(6, 2.5, 0.08), Vector3(0, 1.25, -4),
		Color(0.75, 0.88, 0.98, 0.35))
	# balcony
	_solid_box(Vector3(0, -0.1, -5.7), Vector3(10, 0.2, 3.4),
		Color(0.85, 0.82, 0.78), room)
	_solid_box(Vector3(0, 0.55, -7.3), Vector3(10, 1.1, 0.15),
		Color(0.6, 0.68, 0.75), room)
	_solid_box(Vector3(-5, 0.55, -5.7), Vector3(0.15, 1.1, 3.4),
		Color(0.6, 0.68, 0.75), room)
	_solid_box(Vector3(5, 0.55, -5.7), Vector3(0.15, 1.1, 3.4),
		Color(0.6, 0.68, 0.75), room)
	_sign("健太のへや（11かい）", Vector3(-2.5, 2.65, 3.75),
		Color(0.85, 0.45, 0.2), room, 0.45)
	_sign("🛗 E/Yで1かいへ", Vector3(4.4, 2.5, 3.75),
		Color(0.35, 0.5, 0.75), room, 0.4)
	# sofa and TV facing the window side
	_solid_box(Vector3(-3.5, 0.45, 0.5), Vector3(3.2, 0.9, 1.2),
		Color(0.45, 0.65, 0.85), room)
	_solid_box(Vector3(-3.5, 0.95, 1.05), Vector3(3.2, 1.1, 0.35),
		Color(0.4, 0.58, 0.78), room)
	_box(room, Vector3(2.4, 1.4, 0.12), Vector3(-3.5, 1.2, -3.7),
		Color(0.2, 0.3, 0.45), true)
	_tv_news_signs.append(_sign("📺 ニュース", Vector3(-3.5, 1.2, -3.45),
		Color(0.85, 0.2, 0.2), room, 0.42))
	# table and chairs
	_solid_box(Vector3(1.5, 0.75, 0.5), Vector3(2.2, 0.12, 1.4),
		Color(0.75, 0.55, 0.38), room)
	for dx in [-0.8, 0.8]:
		for dz in [-0.5, 0.5]:
			_box(room, Vector3(0.12, 0.75, 0.12),
				Vector3(1.5 + dx, 0.37, 0.5 + dz), Color(0.6, 0.45, 0.3))
	# desk, bookshelf, bed, kitchen counter, toy train
	_solid_box(Vector3(4.6, 0.75, -2.6), Vector3(2.2, 0.12, 1.0),
		Color(0.7, 0.52, 0.36), room)
	_solid_box(Vector3(-5.2, 1.1, -2.8), Vector3(1.2, 2.2, 0.6),
		Color(0.62, 0.45, 0.32), room)
	for i in 4:
		_box(room, Vector3(0.9, 0.35, 0.45), Vector3(-5.2, 0.45 + i * 0.5, -2.45),
			[Color(0.9, 0.45, 0.4), Color(0.45, 0.65, 0.9),
			Color(0.55, 0.8, 0.55), Color(0.95, 0.8, 0.4)][i])
	_solid_box(Vector3(-4.2, 0.4, 2.8), Vector3(3.0, 0.8, 1.6),
		Color(0.65, 0.8, 0.95), room)  # bed
	_box(room, Vector3(0.9, 0.25, 1.2), Vector3(-5.3, 0.9, 2.8),
		Color(0.98, 0.97, 0.95))
	_solid_box(Vector3(4.8, 0.55, 2.9), Vector3(2.2, 1.1, 1.4),
		Color(0.9, 0.92, 0.94), room)  # kitchen counter
	_box(room, Vector3(1.6, 0.35, 0.5), Vector3(0.5, 0.18, -2.6),
		Color(0.85, 0.35, 0.3))  # toy train
	_box(room, Vector3(0.7, 0.3, 0.5), Vector3(1.7, 0.15, -2.6),
		Color(0.35, 0.55, 0.85))
	_box(room, Vector3(3.6, 0.06, 2.6), Vector3(-0.5, 0.03, 0.5),
		Color(0.95, 0.75, 0.6))  # rug
	_kenta_room.visible = false


func _toggle_kenta_home() -> bool:
	var p := _player.global_position
	if _in_kenta_home:
		if p.distance_to(Vector3(-27.8, 30, 1981.5)) > 3.0:
			return false
		_in_kenta_home = false
		_kenta_room.visible = false
		if _mansion_body:
			_mansion_body.collision_layer = 1
			_mansion_body.collision_mask = 1
		_player.global_position = Vector3(-30, 0.2, 1969.5)
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		_show_prompt("🛗 エレベーターで1かいに降りました", 3.5)
		_play_sfx("chime", -6.0)
		return true
	if _state != "play":
		return false
	if absf(p.x + 30.0) > 2.2 or p.z < 1967.5 or p.z > 1971.8:
		return false
	_in_kenta_home = true
	_kenta_room.visible = true
	# Kenta's flat sits inside the mansion block, so the block's own
	# collision would eject the player; switch it off while inside
	if _mansion_body:
		_mansion_body.collision_layer = 0
		_mansion_body.collision_mask = 0
	_player.global_position = Vector3(-27.8, 30.2, 1980.8)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("🛗 エレベーターで11かいへ。健太の家に着きました！", 4.5)
	_play_sfx("chime", -6.0)
	return true


func _build_muse_home() -> void:
	# Muse's flat on the 10th floor (floor level 27m), same shape
	# as the holiday Muse; the player can visit and play together
	# west entrance door and sign on the mansion north face
	_box(self, Vector3(2.6, 2.8, 0.15), Vector3(-34.5, 1.4, 1971.9),
		Color(0.55, 0.8, 0.95), true)
	_ground_sign("🛗 10かい ミューズさん", Vector3(-34.5, 0, 1969),
		Color(0.2, 0.5, 0.9), 0.65)
	_muse_room = Node3D.new()
	_muse_room.position = Vector3(-30, 27, 1978)
	add_child(_muse_room)
	var room := _muse_room
	_solid_box(Vector3(0, -0.1, 0), Vector3(12, 0.2, 8),
		Color(0.92, 0.85, 0.72), room)
	_box(room, Vector3(12, 0.2, 8), Vector3(0, 3.1, 0),
		Color(0.97, 0.95, 0.92))
	_solid_box(Vector3(0, 1.5, 4), Vector3(12, 3, 0.3),
		Color(0.95, 0.91, 0.84), room)
	_solid_box(Vector3(-6, 1.5, 0), Vector3(0.3, 3, 8),
		Color(0.95, 0.91, 0.84), room)
	_solid_box(Vector3(6, 1.5, 0), Vector3(0.3, 3, 8),
		Color(0.95, 0.91, 0.84), room)
	_solid_box(Vector3(-4.5, 1.5, -4), Vector3(3, 3, 0.3),
		Color(0.95, 0.91, 0.84), room)
	_solid_box(Vector3(4.5, 1.5, -4), Vector3(3, 3, 0.3),
		Color(0.95, 0.91, 0.84), room)
	_solid_box(Vector3(0, 2.75, -4), Vector3(6, 0.5, 0.3),
		Color(0.95, 0.91, 0.84), room)
	_box(room, Vector3(6, 2.5, 0.08), Vector3(0, 1.25, -4),
		Color(0.75, 0.88, 0.98, 0.35))
	_solid_box(Vector3(0, -0.1, -5.7), Vector3(10, 0.2, 3.4),
		Color(0.85, 0.82, 0.78), room)
	_solid_box(Vector3(0, 0.55, -7.3), Vector3(10, 1.1, 0.15),
		Color(0.6, 0.68, 0.75), room)
	_solid_box(Vector3(-5, 0.55, -5.7), Vector3(0.15, 1.1, 3.4),
		Color(0.6, 0.68, 0.75), room)
	_solid_box(Vector3(5, 0.55, -5.7), Vector3(0.15, 1.1, 3.4),
		Color(0.6, 0.68, 0.75), room)
	_sign("ミューズさんのへや（10かい）", Vector3(-2.5, 2.65, 3.75),
		Color(0.2, 0.5, 0.9), room, 0.45)
	_sign("🛗 E/Yで1かいへ", Vector3(4.4, 2.5, 3.75),
		Color(0.35, 0.5, 0.75), room, 0.4)
	# sofa, rug, table with cake
	_solid_box(Vector3(-3.8, 0.45, 1.2), Vector3(3.2, 0.9, 1.2),
		Color(0.55, 0.78, 0.95), room)
	_solid_box(Vector3(-3.8, 0.95, 1.75), Vector3(3.2, 1.1, 0.35),
		Color(0.48, 0.7, 0.9), room)
	_box(room, Vector3(4.2, 0.06, 3.0), Vector3(-1.5, 0.03, 0.2),
		Color(0.75, 0.88, 0.98))
	_solid_box(Vector3(-1.5, 0.72, 0.2), Vector3(2.0, 0.12, 1.3),
		Color(0.78, 0.6, 0.42), room)
	for dx in [-0.8, 0.8]:
		for dz in [-0.45, 0.45]:
			_box(room, Vector3(0.12, 0.72, 0.12),
				Vector3(-1.5 + dx, 0.36, 0.2 + dz), Color(0.62, 0.47, 0.32))
	_muse_home_cake = Node3D.new()
	_muse_home_cake.position = Vector3(-1.5, 0.85, 0.2)
	room.add_child(_muse_home_cake)
	_cylinder(_muse_home_cake, 0.42, 0.3, Vector3.ZERO,
		Color(0.98, 0.9, 0.82))
	_cylinder(_muse_home_cake, 0.43, 0.1, Vector3(0, 0.18, 0),
		Color(0.98, 0.65, 0.75))
	_sphere(_muse_home_cake, 0.13, Vector3(0, 0.32, 0),
		Color(0.9, 0.25, 0.3))
	# model-train layout table on the east side
	_solid_box(Vector3(3.4, 0.72, -1.2), Vector3(3.6, 0.12, 2.4),
		Color(0.55, 0.75, 0.55), room)
	for dx in [-1.6, 1.6]:
		for dz in [-1.0, 1.0]:
			_box(room, Vector3(0.14, 0.72, 0.14),
				Vector3(3.4 + dx, 0.36, -1.2 + dz), Color(0.5, 0.42, 0.34))
	for i in 20:
		var a := TAU * float(i) / 20.0
		var tie := _box(room, Vector3(0.34, 0.04, 0.12),
			Vector3(3.4 + cos(a) * 1.35, 0.8, -1.2 + sin(a) * 0.8),
			Color(0.45, 0.38, 0.3))
		tie.rotation.y = -a
	_muse_toy_train = Node3D.new()
	_muse_toy_train.position = Vector3(4.75, 0.95, -1.2)
	room.add_child(_muse_toy_train)
	_box(_muse_toy_train, Vector3(0.72, 0.34, 0.34), Vector3.ZERO,
		Color(0.35, 0.65, 0.4))
	_box(_muse_toy_train, Vector3(0.72, 0.13, 0.36), Vector3(0, -0.06, 0),
		Color(0.95, 0.55, 0.25))
	_box(_muse_toy_train, Vector3(0.5, 0.28, 0.32), Vector3(-0.68, -0.03, 0),
		Color(0.9, 0.45, 0.35))
	# bed, bookshelf, desk
	_solid_box(Vector3(-4.2, 0.4, 3.0), Vector3(3.0, 0.8, 1.5),
		Color(0.7, 0.85, 0.98), room)
	_box(room, Vector3(0.9, 0.25, 1.1), Vector3(-5.3, 0.9, 3.0),
		Color(0.98, 0.97, 0.95))
	_solid_box(Vector3(5.2, 1.1, 2.8), Vector3(1.2, 2.2, 0.6),
		Color(0.62, 0.45, 0.32), room)
	for i in 4:
		_box(room, Vector3(0.9, 0.35, 0.45), Vector3(5.2, 0.45 + i * 0.5, 2.45),
			[Color(0.9, 0.45, 0.4), Color(0.45, 0.65, 0.9),
			Color(0.55, 0.8, 0.55), Color(0.95, 0.8, 0.4)][i])
	# Muse, same shape as the holiday Muse, waiting in the room
	var parts := _build_character(room, Color(0.45, 0.75, 0.95),
		Color(0.3, 0.35, 0.6), true)
	_muse_home_char = parts["root"]
	_muse_umbrella = _make_umbrella(_muse_home_char,
		Color(0.45, 0.75, 0.95))
	_muse_home_char.position = Vector3(0.8, 0, 1.6)
	_muse_home_char.rotation.y = PI
	_sign("ミューズさん", Vector3(0, 2.35, 0),
		Color(0.2, 0.5, 0.9), _muse_home_char, 0.75)
	_muse_home_speech = _sign("あそびに来てくれたの？ うれしい！",
		Vector3(0, 2.95, 0), Color(0.9, 0.4, 0.6), _muse_home_char, 0.6)
	_muse_ball = Node3D.new()
	add_child(_muse_ball)
	_sphere(_muse_ball, 0.24, Vector3.ZERO, Color(0.92, 0.35, 0.3))
	_sphere(_muse_ball, 0.1, Vector3(0.14, 0.16, 0.1),
		Color(0.98, 0.98, 0.96))
	_muse_ball.position = Vector3(-29.2, 28.0, 1979.1)
	_muse_ball.visible = false
	_muse_room.visible = false


func _toggle_muse_home() -> bool:
	var p := _player.global_position
	if _in_muse_home:
		if p.distance_to(Vector3(-27.8, 27, 1981.5)) > 3.0:
			return false
		_in_muse_home = false
		_muse_room.visible = false
		_muse_ball_t = -1.0
		_muse_train_on = false
		if _mansion_body:
			_mansion_body.collision_layer = 1
			_mansion_body.collision_mask = 1
		_player.global_position = Vector3(-34.5, 0.2, 1969.5)
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		if _muse_following:
			_muse_char_to_world(_player.global_position + Vector3(1.8, 0, 1.8))
			_muse_home_speech.text = "入口や公園へ行こう！"
			_show_prompt("🛗 1かいに降りました。ミューズさんと一緒です（近くでSキーで遊ぶ・Gでお別れ）", 5.0)
		else:
			_show_prompt("🛗 エレベーターで1かいに降りました", 3.5)
		_play_sfx("chime", -6.0)
		return true
	if _state != "play":
		return false
	if p.x < -36.5 or p.x > -32.5 or p.z < 1967.5 or p.z > 1971.8:
		return false
	_in_muse_home = true
	_muse_room.visible = true
	if _muse_following:
		_muse_following = false
		_muse_zone = ""
		_muse_call_pending = false
		_muse_char_to_room()
	if _mansion_body:
		_mansion_body.collision_layer = 0
		_mansion_body.collision_mask = 0
	_player.global_position = Vector3(-27.8, 27.2, 1980.8)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_muse_home_speech.text = "あそびに来てくれたの？ うれしい！"
	_show_prompt("🛗 エレベーターで10かいへ。ミューズさんのへやに着きました！近くでSキーを押すと一緒に遊べます。Gキーで入口や公園へ一緒に行けます", 5.0)
	_play_sfx("chime", -6.0)
	return true


func _muse_home_near() -> bool:
	if _muse_home_char == null or _player == null:
		return false
	if not _in_muse_home and not _muse_following:
		return false
	return _player.global_position.distance_to(
		_muse_home_char.global_position) <= 3.2


func _muse_char_to_world(pos: Vector3) -> void:
	if _muse_home_char.get_parent() != self:
		_muse_home_char.get_parent().remove_child(_muse_home_char)
		add_child(_muse_home_char)
	_muse_home_char.position = pos
	_muse_home_char.visible = true


func _muse_char_to_room() -> void:
	if _muse_home_char.get_parent() != _muse_room:
		_muse_home_char.get_parent().remove_child(_muse_home_char)
		_muse_room.add_child(_muse_home_char)
	_muse_home_char.position = Vector3(0.8, 0, 1.6)
	_muse_home_char.rotation.y = PI


func _invite_muse() -> bool:
	# G key: Muse leaves her 10th-floor room and follows the player
	# to the entrance, the park and anywhere else; G again sends her home
	if _in_muse_home and _muse_home_near() and not _muse_following:
		_muse_following = true
		_muse_play_timer = 0.0
		_muse_home_speech.text = "一緒に行く！ 入口や公園へ行こう！"
		_show_prompt("💖 ミューズさんが一緒に行きます。エレベーターで1かいへ降りましょう（Gでお別れ）", 5.0)
		_play_sfx("chime", -6.0)
		return true
	if _muse_call_pending:
		_muse_following = false
		_muse_call_pending = false
		_muse_zone = ""
		_muse_char_to_room()
		_muse_home_speech.text = "あそびに来てくれたの？ うれしい！"
		_show_prompt("🏢 ミューズさんは10かいのおへやに帰りました", 4.0)
		_play_sfx("chime", -6.0)
		return true
	if _muse_following and _muse_home_char != null \
			and _player.global_position.distance_to(
				_muse_home_char.global_position) <= 4.0:
		_muse_following = false
		_muse_zone = ""
		_muse_char_to_room()
		_muse_home_speech.text = "あそびに来てくれたの？ うれしい！"
		_show_prompt("🏢 ミューズさんは10かいのおへやに帰りました", 4.0)
		_play_sfx("chime", -6.0)
		return true
	return false


func _call_muse() -> bool:
	# A key: phone Muse. She leaves her 10th-floor room, comes to the
	# player and follows along; in a bus she takes her reserved seat.
	# A also moves the player left, so calling again while she is
	# already here is held back for a few seconds instead of spamming
	# the prompt on every leftward tap.
	if _muse_home_char == null or _player == null:
		return false
	var in_bus := _vehicle_kind in ["bus", "route_bus"] or _in_bus_kind != ""
	var dist := _player.global_position.distance_to(
		_muse_home_char.global_position)
	var already_here := _in_muse_home or _muse_call_pending \
		or (_muse_following and dist <= 4.0)
	if already_here and _muse_call_cooldown > 0.0:
		return false
	_muse_call_cooldown = 8.0
	_muse_call_phone_t = 2.5
	if _player_phone != null:
		_player_phone.visible = true
	if _in_muse_home:
		_muse_call_pending = false
		_muse_home_speech.text = "もしもし！一緒に行くよ。エレベーターで降りよう！" \
			if _muse_following else "もしもし！ここにいるよ！"
		_show_prompt("📞 ミューズさんに電話しました。一緒に出かけられます" \
			if _muse_following else
			"📞 ミューズさんに電話しました。Gキーで一緒に出かけられます", 4.0)
		_play_sfx("chime", -6.0)
		return true
	if not in_bus and (_state != "play" or _vehicle_kind != "" \
			or _sleeping or _in_bath):
		# do not drop her onto a ride or into a train: she waits and
		# comes as soon as the player is back on foot (or in a bus)
		_muse_following = true
		_muse_call_pending = true
		_muse_play_timer = 0.0
		_muse_home_speech.text = "もしもし！降りたらすぐ行くね！"
		_show_prompt("📞 ミューズさんに電話しました。降りたら来てくれます", 4.0)
		_play_sfx("chime", -6.0)
		return true
	if _muse_following and dist <= 4.0:
		_muse_home_speech.text = "もしもし！ここにいるよ！"
		_show_prompt("📞 ミューズさんに電話しました。ここにいます", 3.5)
		_play_sfx("chime", -6.0)
		return true
	_muse_following = true
	_muse_call_pending = false
	_muse_play_timer = 0.0
	_muse_zone = ""
	_muse_char_to_world(_player.global_position + Vector3(1.8, 0, 1.8))
	_update_muse_home(0.016)  # seats her in the bus / settles her zone
	_muse_home_speech.text = "もしもし！電話ありがとう、バスに乗ったよ！" \
		if in_bus else "もしもし！電話ありがとう、来たよ！"
	_show_prompt("📞 ミューズさんに電話しました。7番席に来ました" \
		if in_bus else
		"📞 ミューズさんに電話しました。来てくれました", 4.5)
	_play_sfx("chime", -6.0)
	return true


func _play_with_muse() -> bool:
	if not _muse_home_near():
		return false
	_muse_play_timer = 2.2
	var kind := _muse_play_i % 4
	_muse_play_i += 1
	match kind:
		0:
			var hands := ["✊ グー", "✌️ チョキ", "✋ パー"]
			var mine := randi() % 3
			var yours := randi() % 3
			var result := "あいこ！"
			if (mine + 1) % 3 == yours:
				result = "ミューズさんの勝ち！"
			elif (yours + 1) % 3 == mine:
				result = "あなたの勝ち！"
			_muse_home_speech.text = "じゃんけんぽん！ %s" % hands[mine]
			_show_prompt("✊✌️✋ じゃんけん！ ミューズさんは%s、あなたは%s。%s" % [
				hands[mine], hands[yours], result], 4.5)
		1:
			_muse_ball.visible = true
			_muse_ball_t = 0.0
			_muse_home_speech.text = "ボールいくよ！ キャッチしてね！"
			_show_prompt("🔴 ミューズさんとボール遊び！ ボールが行ったり来たりします", 4.0)
		2:
			_muse_train_on = not _muse_train_on
			_muse_home_speech.text = "電車模型、走らせるよ！" if _muse_train_on \
				else "電車模型、止めたよ"
			_show_prompt("🚃 ミューズさんと電車模型で遊んでいます" if _muse_train_on \
				else "🚃 電車模型を止めました", 4.0)
		_:
			_muse_home_speech.text = "ケーキ、一緒に食べよう！🍰"
			_show_prompt("🍰 ミューズさんとケーキを食べました。おいしい！", 4.0)
	_play_sfx("chime", -8.0)
	return true


func _update_muse_home(delta: float) -> void:
	if _muse_home_char == null:
		return
	_muse_call_cooldown = maxf(_muse_call_cooldown - delta, 0.0)
	if _muse_call_phone_t > 0.0:
		_muse_call_phone_t -= delta
		if _muse_call_phone_t <= 0.0 and not _phone_visible \
				and _player_phone != null:
			_player_phone.visible = false
	if _muse_call_pending:
		if _in_muse_home:
			_muse_call_pending = false
		elif _vehicle_kind in ["bus", "route_bus"] or _in_bus_kind != "":
			_muse_call_pending = false  # the bus branch below seats her
		elif _state == "play" and _vehicle_kind == "" \
				and not _sleeping and not _in_bath:
			_muse_call_pending = false
			_muse_play_timer = 2.2
			_muse_char_to_world(
				_player.global_position + Vector3(1.8, 0, 1.8))
			_muse_home_speech.text = "電話ありがとう！来たよ！"
			_show_prompt("📞 ミューズさんが来てくれました", 4.0)
			_play_sfx("chime", -6.0)
		else:
			return  # still riding: she waits instead of appearing on it
	if _muse_following and not _in_muse_home:
		if _vehicle_kind in ["car", "bike"]:
			# the car seats are taken by Kenta and the friends, so
			# she waits where she is and comes once the player is
			# back on foot, like phoning her from a train
			if _muse_zone != "vehicle_wait":
				_muse_zone = "vehicle_wait"
				_muse_home_speech.text = "降りたら行くね！"
			return
		if _vehicle_kind in ["bus", "route_bus"] or _in_bus_kind != "":
			var bus_node := _vehicle_node(
				_vehicle_kind if _vehicle_kind != "" else _in_bus_kind)
			if _muse_home_char.get_parent() != self:
				_muse_char_to_world(bus_node.position)
			_muse_home_char.position = bus_node.position \
				+ bus_node.transform.basis * _bus_seat_position(BUS_MUSE_SEAT)
			_muse_home_char.rotation.y = bus_node.rotation.y
			if _muse_zone != "bus":
				_muse_zone = "bus"
				_muse_home_speech.text = "🚌 バスに乗ったよ！"
			return
		if _muse_zone == "bus":
			_muse_zone = ""
			_muse_home_speech.text = "バスを降りたよ！"
		if _muse_home_char.get_parent() != self:
			_muse_char_to_world(_player.global_position + Vector3(1.8, 0, 1.8))
		var root := _muse_home_char
		var to_p := _player.global_position - root.position
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > 28.0 or _state != "play":
			root.position = _player.global_position + Vector3(1.8, 0, 1.8)
		elif dist > 2.2:
			var dir := _loco_dir(root.position, _player.global_position, root)
			if dir != Vector3.ZERO:
				root.position += dir * clampf(dist * 1.4, 2.0, 7.5) * delta
				root.rotation.y = lerp_angle(root.rotation.y,
					atan2(dir.x, dir.z), delta * 6.0)
			root.position.y = move_toward(root.position.y,
				_player.global_position.y, delta * 3.0)
			root.position.y += absf(sin(_elapsed * 7.0)) * 0.04
		else:
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(to_p.x, to_p.z), delta * 6.0)
			root.position.y = _player.global_position.y \
				+ absf(sin(_elapsed * 3.0)) * 0.05
		var pp := _player.global_position
		var zone := ""
		if pp.x > 8.0 and pp.x < 28.0 and pp.z > 87.0 and pp.z < 107.0:
			zone = "🚃 鉄道模型の店だ！"
		elif pp.distance_to(Vector3(50, 0, 100)) < 26.0:
			zone = "🚒 消防署だ！かっこいい！"
		elif absf(pp.x) < 22.0 and pp.z > 38.0 and pp.z < 72.0:
			zone = "🎡 入口に来たよ！"
		elif Vector2(pp.x, pp.z - 18.0).length() < 34.0:
			zone = "🎠 公園で遊ぼう！"
		elif Vector2(pp.x + 38.0, pp.z - 1004.0).length() < 42.0:
			zone = "🛝 ゆうえんちこうえんだ！"
		elif pp.z > 1900.0:
			zone = "🏘️ まちに来たよ！"
		if zone != "" and zone != _muse_zone and _muse_play_timer <= 0.0:
			_muse_home_speech.text = zone
		_muse_zone = zone
	if not _in_muse_home and not _muse_following:
		return
	var muse_pos := _muse_home_char.global_position
	var to_player := _player.global_position - muse_pos
	to_player.y = 0.0
	if to_player.length() > 0.3:
		_muse_home_char.rotation.y = atan2(to_player.x, to_player.z)
	# the idle bounce is local to her room; outdoors the follow
	# code above already set her height, and overwriting it here
	# sank her to ground level on platforms and upper floors
	if _in_muse_home:
		if _muse_play_timer > 0.0:
			_muse_home_char.position.y = absf(sin(_elapsed * 6.0)) * 0.14
		else:
			_muse_home_char.position.y = absf(sin(_elapsed * 2.0)) * 0.03
	elif _muse_play_timer > 0.0:
		_muse_home_char.position.y = _player.global_position.y \
			+ absf(sin(_elapsed * 6.0)) * 0.14
	if _muse_play_timer > 0.0:
		_muse_play_timer -= delta
	if _muse_ball_t >= 0.0:
		_muse_ball_t += delta * 0.55
		if _muse_ball_t >= 3.0:
			_muse_ball_t = -1.0
			_muse_ball.visible = false
			_muse_home_speech.text = "ボール遊び、楽しかった！"
		else:
			var leg := int(_muse_ball_t) % 2
			var t := fmod(_muse_ball_t, 1.0)
			var from := muse_pos + Vector3(0, 1.1, 0)
			var to := _player.global_position + Vector3(0, 1.1, 0)
			if leg == 1:
				var tmp := from
				from = to
				to = tmp
			var pos := from.lerp(to, t)
			pos.y += sin(t * PI) * 0.9
			_muse_ball.global_position = pos
	if _muse_train_on and _muse_toy_train != null:
		var a := _elapsed * 1.6
		_muse_toy_train.position = Vector3(3.4 + cos(a) * 1.35, 0.95,
			-1.2 + sin(a) * 0.8)
		_muse_toy_train.rotation.y = -a - PI / 2.0


func _build_skyscraper() -> void:
	# an 828m tower east of town (deck at 820m, spire tip at 828m),
	# with a glass express elevator on its west face
	var base := Vector3(50, 0, 1946)
	_box(self, Vector3(32, 0.1, 32), base + Vector3(0, 0.05, 0),
		Color(0.78, 0.76, 0.72))  # plaza
	_solid_box(base + Vector3(0, 2.0, 0), Vector3(30, 4, 30),
		Color(0.72, 0.76, 0.84))  # podium
	# tapering tiers up to the 820m deck
	for tier in [[26.0, 0.0, 200.0], [20.0, 200.0, 450.0],
			[15.0, 450.0, 650.0], [10.0, 650.0, 780.0], [6.5, 780.0, 820.0]]:
		var w: float = tier[0]
		var y0: float = tier[1]
		var y1: float = tier[2]
		_solid_box(base + Vector3(0, (y0 + y1) * 0.5, 0),
			Vector3(w, y1 - y0, w), Color(0.42, 0.6, 0.85))
	# window bands every 15m on all four faces, some lit
	for band_i in 54:
		var wy := 12.0 + band_i * 15.0
		var half := 13.05 if wy < 200.0 else 10.05 if wy < 450.0 else \
			7.55 if wy < 650.0 else 5.05 if wy < 780.0 else 3.3
		var span := half * 2.0 - 1.5
		var lit := band_i % 3 == 0
		var win := Color(1.0, 0.9, 0.6) if lit else Color(0.75, 0.88, 1.0)
		_box(self, Vector3(0.1, 4.0, span), base + Vector3(-half, wy, 0), win, lit)
		_box(self, Vector3(0.1, 4.0, span), base + Vector3(half, wy, 0), win, lit)
		_box(self, Vector3(span, 4.0, 0.1), base + Vector3(0, wy, -half), win, lit)
		_box(self, Vector3(span, 4.0, 0.1), base + Vector3(0, wy, half), win, lit)
	_box(self, Vector3(3.0, 0.3, 7.0), base + Vector3(-16.2, 4.3, 0),
		Color(0.3, 0.5, 0.85))  # entrance canopy
	_sign("まちタワー 828m", base + Vector3(-16.5, 6.2, 0),
		Color(0.2, 0.45, 0.85), null, 1.2)
	_sign("🛗 エレベーター", base + Vector3(-17.5, 3.2, 0), Color(0.85, 0.4, 0.25))
	# observation deck at 820m with guard rails
	_solid_box(base + Vector3(0, 819.8, 0), Vector3(17, 0.4, 17),
		Color(0.82, 0.8, 0.76))
	_solid_box(base + Vector3(2.5, 821.6, 0), Vector3(6, 3.2, 6),
		Color(0.72, 0.76, 0.84))  # penthouse
	_sign("てんぼうデッキ 820m", base + Vector3(0, 824.6, 0),
		Color(0.85, 0.4, 0.25), null, 1.1)
	for rail in [[Vector3(0, 820.7, -8.3), Vector3(17, 1.4, 0.25)],
			[Vector3(0, 820.7, 8.3), Vector3(17, 1.4, 0.25)],
			[Vector3(8.3, 820.7, 0), Vector3(0.25, 1.4, 17)],
			[Vector3(-8.3, 820.7, -5.5), Vector3(0.25, 1.4, 5.6)],
			[Vector3(-8.3, 820.7, 5.5), Vector3(0.25, 1.4, 5.6)]]:
		_solid_box(base + rail[0], rail[1], Color(0.55, 0.75, 0.92))
	# spire with a red beacon; its tip is exactly 828m
	_cylinder(self, 0.14, 4.8, base + Vector3(2.5, 825.6, 0),
		Color(0.45, 0.48, 0.55))
	_sphere(self, 0.4, base + Vector3(2.5, 827.6, 0), Color(0.95, 0.2, 0.18),
		Vector3.ONE, true)
	# glass elevator shaft on the west face and its cabin
	for sz in [-1.7, 1.7]:
		_box(self, Vector3(0.25, 820, 0.25), base + Vector3(-15.2, 410, sz),
			Color(0.45, 0.48, 0.55))
	_box(self, Vector3(0.08, 820, 3.4), base + Vector3(-15.35, 410, 0),
		Color(0.7, 0.88, 1.0), true)
	_elevator_cabin = Node3D.new()
	_elevator_cabin.position = Vector3(34.8, 0, 1946)
	add_child(_elevator_cabin)
	_box(_elevator_cabin, Vector3(2.6, 0.25, 3.0), Vector3(0, 0.12, 0),
		Color(0.85, 0.4, 0.3))
	_box(_elevator_cabin, Vector3(2.6, 0.25, 3.0), Vector3(0, 3.1, 0),
		Color(0.85, 0.4, 0.3))
	for cx in [-1.25, 1.25]:
		for cz in [-1.45, 1.45]:
			_box(_elevator_cabin, Vector3(0.18, 3.0, 0.18), Vector3(cx, 1.6, cz),
				Color(0.9, 0.92, 0.96))
	_box(_elevator_cabin, Vector3(0.06, 2.6, 2.9), Vector3(-1.3, 1.6, 0),
		Color(0.75, 0.9, 1.0), true)
	_box(_elevator_cabin, Vector3(2.5, 2.6, 0.06), Vector3(0, 1.6, -1.48),
		Color(0.75, 0.9, 1.0), true)
	_box(_elevator_cabin, Vector3(2.5, 2.6, 0.06), Vector3(0, 1.6, 1.48),
		Color(0.75, 0.9, 1.0), true)
	_sign("🛗", Vector3(0, 3.9, 0), Color(0.85, 0.4, 0.25), _elevator_cabin)
	_build_tower_lobby()
	_build_tower_floors()
	# horizontal rail the cabin slides along at the top
	_box(self, Vector3(11.5, 0.45, 0.6), Vector3(39.2, ELEVATOR_TOP + 3.6, 1946),
		Color(0.85, 0.45, 0.3))
	_sign("↔ 横に動くエレベーター", Vector3(39.2, ELEVATOR_TOP + 5.2, 1946),
		Color(0.85, 0.45, 0.25), null, 0.8)
	for pos in [Vector3(32, 0, 1934), Vector3(32, 0, 1958),
			Vector3(64, 0, 1934), Vector3(64, 0, 1958)]:
		_tree(pos, 1.1)

func _build_tower_lobby() -> void:
	# ground-floor lobby inside the skyscraper, shown only while inside
	_tower_lobby = Node3D.new()
	_tower_lobby.position = Vector3(50, 0, -500)
	add_child(_tower_lobby)
	var room := _tower_lobby
	_solid_box(Vector3(0, -0.1, 0), Vector3(20, 0.2, 14),
		Color(0.92, 0.9, 0.86), room)
	_box(room, Vector3(20, 0.2, 14), Vector3(0, 5.1, 0),
		Color(0.97, 0.96, 0.94))
	var wall := Color(0.9, 0.92, 0.95)
	_solid_box(Vector3(0, 2.5, -7), Vector3(20, 5, 0.4), wall, room)
	_solid_box(Vector3(0, 2.5, 7), Vector3(20, 5, 0.4), wall, room)
	_solid_box(Vector3(-10, 2.5, 0), Vector3(0.4, 5, 14), wall, room)
	_solid_box(Vector3(10, 2.5, 0), Vector3(0.4, 5, 14), wall, room)
	# tall windows on the north wall
	for wx in [-6.0, -2.0, 2.0, 6.0]:
		_box(room, Vector3(3.0, 3.8, 0.08), Vector3(wx, 2.6, -6.75),
			Color(0.7, 0.88, 1.0), true)
	_sign("まちタワー ロビー", Vector3(0, 4.5, -6.6),
		Color(0.35, 0.5, 0.8), room, 0.9)
	_sign("🛗 てんぼうデッキ・途中階", Vector3(8.6, 3.9, 0),
		Color(0.85, 0.4, 0.25), room, 0.6)
	_sign("そとへ", Vector3(-8.6, 3.4, 0), Color(0.4, 0.55, 0.35), room, 0.7)
	# elevator doors on the east wall
	for dz in [-1.6, 1.6]:
		_box(room, Vector3(0.15, 3.2, 2.6), Vector3(9.75, 1.6, dz),
			Color(0.75, 0.8, 0.85))
		_box(room, Vector3(0.18, 0.35, 0.8), Vector3(9.7, 3.55, dz),
			Color(0.95, 0.8, 0.35), true)
	# reception desk, sofas, plants, floor guide
	_solid_box(Vector3(0, 0.6, -4.2), Vector3(6.0, 1.2, 1.4),
		Color(0.55, 0.42, 0.32), room)
	_sign("うけつけ", Vector3(0, 1.9, -4.2), Color(0.5, 0.4, 0.3), room, 0.6)
	for pos in [Vector3(-5, 0.5, 2.5), Vector3(5, 0.5, 2.5)]:
		_solid_box(pos, Vector3(3.6, 1.0, 1.5), Color(0.5, 0.65, 0.85), room)
	for pos in [Vector3(-8.5, 0, -5.5), Vector3(8.5, 0, -5.5),
			Vector3(-8.5, 0, 5.5), Vector3(8.5, 0, 5.5)]:
		_cylinder(room, 0.45, 0.7, pos + Vector3(0, 0.35, 0),
			Color(0.8, 0.5, 0.35))
		_sphere(room, 0.85, pos + Vector3(0, 1.5, 0), Color(0.4, 0.75, 0.45))
	_box(room, Vector3(8, 0.06, 5), Vector3(0, 0.03, 1.5),
		Color(0.75, 0.82, 0.92))
	_tower_lobby.visible = false


func _tower_floor_data(floor_id: String) -> Dictionary:
	for floor_data in TOWER_FLOORS:
		if floor_data["id"] == floor_id:
			return floor_data
	return {}


func _build_tower_floors() -> void:
	# intermediate floors share one hidden interior set; only the floor
	# the player got off at is visible
	_tower_floor_root = Node3D.new()
	_tower_floor_root.position = Vector3(0, 0, -640)
	add_child(_tower_floor_root)
	var room := _tower_floor_root
	_solid_box(Vector3(0, -0.1, 0), Vector3(34, 0.2, 20),
		Color(0.92, 0.9, 0.86), room)
	_box(room, Vector3(34, 0.2, 20), Vector3(0, 5.6, 0),
		Color(0.97, 0.96, 0.94))
	var wall := Color(0.9, 0.92, 0.95)
	_solid_box(Vector3(0, 2.8, -10), Vector3(34, 5.6, 0.4), wall, room)
	_solid_box(Vector3(0, 2.8, 10), Vector3(34, 5.6, 0.4), wall, room)
	_solid_box(Vector3(-17, 2.8, 0), Vector3(0.4, 5.6, 20), wall, room)
	_solid_box(Vector3(17, 2.8, 0), Vector3(0.4, 5.6, 20), wall, room)
	# tall windows on the west wall, elevator doors on the east wall
	for wz in [-6.0, -2.0, 2.0, 6.0]:
		_box(room, Vector3(0.08, 4.0, 3.0), Vector3(-16.75, 2.8, wz),
			Color(0.7, 0.88, 1.0), true)
	for dz in [-1.6, 1.6]:
		_box(room, Vector3(0.15, 3.4, 2.6), Vector3(16.75, 1.7, dz),
			Color(0.75, 0.8, 0.85))
	_sign("▲ 上り てんぼうデッキへ", Vector3(16.4, 4.3, -3.2),
		Color(0.85, 0.4, 0.25), room, 0.55)
	_sign("▼ 下り 1階ロビーへ", Vector3(16.4, 4.3, 3.2),
		Color(0.3, 0.5, 0.85), room, 0.55)
	for floor_data in TOWER_FLOORS:
		var node := Node3D.new()
		room.add_child(node)
		node.visible = false
		_tower_floor_nodes[floor_data["id"]] = node
		_sign(floor_data["name"], Vector3(0, 5.0, -9.6),
			Color(0.35, 0.5, 0.8), node, 0.95)
	_build_mall_floor(_tower_floor_nodes["mall"])
	_build_office_floor(_tower_floor_nodes["office"])
	_build_former3_floor(_tower_floor_nodes["former3"])
	_build_former2_floor(_tower_floor_nodes["former2"])
	_build_restaurant_floor(_tower_floor_nodes["restaurant"])
	_build_former_floor(_tower_floor_nodes["former"])
	_build_international_floor(_tower_floor_nodes["international"])
	_build_obscure_floor(_tower_floor_nodes["obscure"])
	_build_hotel_floor(_tower_floor_nodes["hotel"])
	for floor_id in _tower_floor_nodes:
		_set_node_collision(_tower_floor_nodes[floor_id], false)
	_tower_floor_root.visible = false


func _set_node_collision(node: Node, enabled: bool) -> void:
	if node is StaticBody3D:
		(node as StaticBody3D).collision_layer = 1 if enabled else 0
		(node as StaticBody3D).collision_mask = 1 if enabled else 0
	for child in node.get_children():
		_set_node_collision(child, enabled)


func _build_mall_floor(node: Node3D) -> void:
	var shops := [
		["🧸 おもちゃや", Color(0.95, 0.55, 0.6)],
		["👕 ふくや", Color(0.5, 0.75, 0.95)],
		["📚 ほんや", Color(0.6, 0.85, 0.6)],
		["🍰 ケーキや", Color(0.98, 0.8, 0.45)],
		["🎮 ゲームや", Color(0.75, 0.65, 0.95)],
		["👟 くつや", Color(0.95, 0.7, 0.45)],
	]
	for i in shops.size():
		var north := i < 3
		var x := -11.0 + float(i % 3) * 11.0
		var z := -8.2 if north else 8.2
		_solid_box(Vector3(x, 1.1, z), Vector3(8.5, 2.2, 1.6),
			shops[i][1], node)
		_box(node, Vector3(8.5, 0.25, 2.4),
			Vector3(x, 2.9, z + (0.7 if north else -0.7)),
			Color(0.98, 0.96, 0.92))
		_sign(shops[i][0], Vector3(x, 3.7, z + (0.9 if north else -0.9)),
			Color(0.4, 0.35, 0.5), node, 0.7)
		for j in 5:
			_box(node, Vector3(0.7, 0.7, 0.7),
				Vector3(x - 3.0 + j * 1.5, 2.55, z),
				[Color(0.95, 0.5, 0.5), Color(0.5, 0.8, 0.95),
					Color(0.98, 0.85, 0.4), Color(0.6, 0.9, 0.6),
					Color(0.9, 0.65, 0.95)][j])
	_cylinder(node, 2.2, 0.5, Vector3(0, 0.25, 0), Color(0.75, 0.85, 0.95))
	_cylinder(node, 0.18, 1.6, Vector3(0, 1.1, 0), Color(0.6, 0.7, 0.8))
	_sphere(node, 0.55, Vector3(0, 2.1, 0), Color(0.7, 0.88, 1.0),
		Vector3.ONE, true)
	for pos in [Vector3(-7, 0, 0), Vector3(7, 0, 0)]:
		_solid_box(pos + Vector3(0, 0.45, 0), Vector3(3.2, 0.25, 0.9),
			Color(0.75, 0.6, 0.45), node)


func _build_office_floor(node: Node3D) -> void:
	for row in 3:
		for col in 4:
			var pos := Vector3(-12.0 + col * 6.5, 0, -6.0 + row * 5.0)
			_solid_box(pos + Vector3(0, 0.75, 0), Vector3(4.2, 0.18, 1.8),
				Color(0.92, 0.9, 0.86), node)
			for side in [-1.2, 1.2]:
				_box(node, Vector3(1.1, 0.75, 0.08),
					pos + Vector3(side, 1.45, -0.45),
					Color(0.25, 0.35, 0.55), true)
				_box(node, Vector3(0.9, 0.08, 0.4),
					pos + Vector3(side, 0.9, 0.25), Color(0.4, 0.42, 0.48))
				_cylinder(node, 0.42, 0.12, pos + Vector3(side, 0.55, 1.15),
					Color(0.35, 0.45, 0.65))
	_solid_box(Vector3(9, 0.75, 6.5), Vector3(7.0, 0.2, 2.6),
		Color(0.65, 0.5, 0.38), node)
	_sign("会議テーブル", Vector3(9, 2.2, 6.5), Color(0.4, 0.45, 0.55),
		node, 0.6)
	_box(node, Vector3(6.0, 2.6, 0.12), Vector3(-8, 2.6, 9.65),
		Color(0.98, 0.98, 0.98))
	_sign("📊 今月の目標：みんな笑顔", Vector3(-8, 3.2, 9.5),
		Color(0.35, 0.55, 0.8), node, 0.55)


func _build_restaurant_floor(node: Node3D) -> void:
	_solid_box(Vector3(0, 0.65, -8.3), Vector3(16, 1.3, 1.6),
		Color(0.6, 0.42, 0.3), node)
	_sign("🍽️ 空のレストラン", Vector3(0, 3.6, -8.6),
		Color(0.85, 0.45, 0.3), node, 0.85)
	_sign("本日のおすすめ：オムライス・パフェ", Vector3(0, 2.6, -8.6),
		Color(0.55, 0.45, 0.35), node, 0.55)
	for row in 2:
		for col in 4:
			var pos := Vector3(-12.0 + col * 7.0, 0, -2.5 + row * 6.0)
			_cylinder(node, 1.25, 0.16, pos + Vector3(0, 0.85, 0),
				Color(0.98, 0.96, 0.92))
			_cylinder(node, 0.14, 0.85, pos + Vector3(0, 0.42, 0),
				Color(0.55, 0.5, 0.45))
			for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
				var chair := pos + Vector3(cos(angle) * 1.8, 0,
					sin(angle) * 1.8)
				_solid_box(chair + Vector3(0, 0.5, 0),
					Vector3(0.75, 0.14, 0.75), Color(0.75, 0.45, 0.4), node)
				_box(node, Vector3(0.75, 0.9, 0.12),
					chair + Vector3(cos(angle) * 0.36, 1.0,
						sin(angle) * 0.36), Color(0.75, 0.45, 0.4))
			_sphere(node, 0.28, pos + Vector3(0, 1.15, 0),
				Color(0.98, 0.75, 0.4))


func _build_former2_floor(node: Node3D) -> void:
	_sign("🏛️ 旧国ミュージアム2", Vector3(0, 4.0, -9.5),
		Color(0.55, 0.45, 0.3), node, 0.85)
	_sign("⚠️ ここは今は存在しない国の紹介です", Vector3(0, 2.9, -9.5),
		Color(0.8, 0.45, 0.3), node, 0.55)
	_cylinder(node, 0.35, 1.4, Vector3(0, 0.7, 0), Color(0.5, 0.42, 0.3))
	_sphere(node, 1.7, Vector3(0, 2.8, 0), Color(0.78, 0.68, 0.5))
	for gx in [-9.0, 9.0]:
		_cylinder(node, 0.45, 4.6, Vector3(gx, 2.3, -6.5),
			Color(0.85, 0.8, 0.7))
	var former_color := Color(0.72, 0.62, 0.45)
	var former2 := [
		["🍵 セイロン", -14.0, -8.8, "🍵 セイロン\n1948年に独立したときのスリランカの国名で、首都はコロンボでした。1972年にスリランカに改名しました。セイロンティーの名前は今も残っています。"],
		["🐘 シャム王国", -11.0, -8.8, "🐘 シャム王国\n1939年までタイが名乗っていた国名で、首都はバンコクでした。シャム猫やシャム双生児の呼び名に名前が残っています。"],
		["🏺 バビロニア帝国", 11.0, -8.8, "🏺 バビロニア帝国\n紀元前18世紀ごろメソポタミアに栄えた国で、首都はバビロンでした。ハンムラビ法典で知られています。"],
		["🏺 アッシリア帝国", 14.0, -8.8, "🏺 アッシリア帝国\n紀元前7世紀ごろ中東を支配した強大な帝国で、首都はニネヴェでした。図書館に粘土板の本を集めたことで知られています。"],
		["🌺 フィジー王国", -14.0, 8.8, "🌺 フィジー王国\n1871年から1874年まで南太平洋のフィジーにあった短い王国で、カコバウ王が治めました。その後イギリス領になりました。"],
		["🌴 サモア王国", -10.5, 8.8, "🌴 サモア王国\n19世紀に南太平洋のサモア諸島にあった王国で、列強の争いの末にドイツとアメリカで分けられました。今はサモアとアメリカ領サモアになっています。"],
		["⭐ ユーゴスラビア", -7.0, 8.8, "⭐ ユーゴスラビア\n1918年から1992年までバルカン半島にあった国で、首都はベオグラードでした。やがてセルビア、クロアチア、ボスニアなどに分かれました。"],
		["👑 オーストリア＝ハンガリー帝国", -3.5, 8.8, "👑 オーストリア＝ハンガリー帝国\n1867年から1918年まで中欧にあった大きな帝国で、首都はウィーンとブダペストでした。第一次世界大戦のあとに分かれました。"],
		["🦁 アビシニア帝国", 0.0, 8.8, "🦁 アビシニア帝国\n今のエチオピアの古い呼び名で、首都はアディスアベバでした。アフリカで植民地にならなかった数少ない国の一つです。1974年に帝政が終わりました。"],
		["🌴 ダホメ王国", 3.5, 8.8, "🌴 ダホメ王国\n17〜19世紀に西アフリカにあった王国で、首都はアボメでした。今のベナンの一部です。女性だけの兵士部隊で知られています。"],
		["⭐ バーモント共和国", 7.0, 8.8, "⭐ バーモント共和国\n1777年から1791年まで今のアメリカ・バーモント州にあった独立国でした。アメリカ合衆国に14番目の州として加わりました。"],
		["🐻 カリフォルニア共和国", 10.5, 8.8, "🐻 カリフォルニア共和国\n1846年に25日間だけ存在した国で、熊の旗を掲げました。今のカリフォルニア州の旗はその熊の旗がもとになっています。"],
		["🏔️ ペルー・ボリビア連合", 14.0, 8.8, "🏔️ ペルー・ボリビア連合\n1836年から1839年までペルーとボリビアが一つになっていた国で、首都はタクナでした。3年ほどで分かれました。"],
		["🌎 リオ・デ・ラ・プラタ連合州", -14.0, -5.5, "🌎 リオ・デ・ラ・プラタ連合州\n1810年から1831年まで今のアルゼンチン周辺にあった国で、首都はブエノスアイレスでした。今のアルゼンチン、ウルグアイ、ボリビアの一部に分かれました。"],
	]
	for entry in former2:
		_country_panel(node, "旧国ミュージアム2", entry[0],
			Vector3(entry[1], 0, entry[2]), former_color, entry[3],
			"former2")



func _build_hotel_floor(node: Node3D) -> void:
	_box(node, Vector3(30, 0.06, 4.5), Vector3(0, 0.03, 0),
		Color(0.65, 0.3, 0.38))
	_solid_box(Vector3(-11, 0.65, -6.5), Vector3(8, 1.3, 1.6),
		Color(0.55, 0.42, 0.32), node)
	_sign("🏨 フロント", Vector3(-11, 2.6, -6.5), Color(0.85, 0.5, 0.3),
		node, 0.8)
	for i in 4:
		var x := -6.0 + i * 6.0
		_box(node, Vector3(2.2, 3.2, 0.18), Vector3(x, 1.6, 9.65),
			Color(0.55, 0.42, 0.32))
		_sign("%d号室" % (1001 + i), Vector3(x, 3.7, 9.5),
			Color(0.85, 0.65, 0.3), node, 0.6)
	for pos in [Vector3(-4, 0, -4), Vector3(5, 0, -4), Vector3(11, 0, 3)]:
		_solid_box(pos + Vector3(0, 0.55, 0), Vector3(3.6, 1.1, 1.5),
			Color(0.5, 0.62, 0.82), node)
	_cylinder(node, 0.14, 1.1, Vector3(13.5, 0.55, -6.5),
		Color(0.45, 0.35, 0.25))
	for tier in 3:
		_cylinder(node, 1.3 - tier * 0.32, 1.2,
			Vector3(13.5, 1.5 + tier * 0.95, -6.5), Color(0.3, 0.65, 0.4))


func _country_panel(node: Node3D, region: String, country: String,
		pos: Vector3, color: Color, intro: String,
		floor_id := "international") -> void:
	_solid_box(pos + Vector3(0, 1.15, 0), Vector3(1.7, 2.3, 0.22),
		color, node)
	_box(node, Vector3(1.45, 1.9, 0.08),
		pos + Vector3(0, 1.25, 0.14 if pos.z < 0 else -0.14),
		Color(0.98, 0.97, 0.94))
	_sign(country, pos + Vector3(0, 2.75, 0), color.darkened(0.25),
		node, 0.5)
	_country_panels.append({
		"floor": floor_id,
		"region": region, "country": country,
		"pos": pos + Vector3(0, 0, -640), "intro": intro,
	})


func _build_obscure_floor(node: Node3D) -> void:
	# 90F: countries many people have never heard of
	_box(node, Vector3(30, 0.05, 16), Vector3(0, 0.03, 0),
		Color(0.82, 0.88, 0.95))
	_sign("🗺️ あまり知られていない国々", Vector3(0, 4.15, -9.5),
		Color(0.35, 0.45, 0.75), node, 0.9)
	_sign("パネル前でE/Yを押すと紹介が読めます", Vector3(0, 3.35, -9.5),
		Color(0.5, 0.55, 0.65), node, 0.55)
	# compass rose in the middle
	_cylinder(node, 2.3, 0.12, Vector3(0, 0.08, 0), Color(0.95, 0.9, 0.75))
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var arrow := _box(node, Vector3(0.45, 0.1, 1.9),
			Vector3(sin(angle) * 1.15, 0.18, cos(angle) * 1.15),
			Color(0.85, 0.45, 0.35))
		arrow.rotation.y = angle
	_sphere(node, 0.85, Vector3(0, 2.3, 0), Color(0.4, 0.7, 0.95))
	for patch in [Vector3(-0.55, 2.6, 0.58), Vector3(0.45, 2.05, 0.62),
			Vector3(0.1, 2.85, -0.62)]:
		_sphere(node, 0.34, patch, Color(0.5, 0.82, 0.5),
			Vector3(1, 0.75, 0.45))
	_cylinder(node, 0.1, 1.5, Vector3(0, 0.9, 0), Color(0.5, 0.45, 0.4))
	var color := Color(0.55, 0.68, 0.9)
	_country_panel(node, "アジア", "🇧🇹 ブータン", Vector3(-14, 0, -8.8), color,
		"🇧🇹 ブータン\n首都はティンプーです。ヒマラヤ山脈の中にある小さな王国で、信号機がほとんどなく、交差点では警察官が手信号で車をさばくことで知られています。国の豊かさを「国民総幸福量」で測ろうとしたことでも有名です。あいさつは「クズ・ザンポ」。", "obscure")
	_country_panel(node, "アジア", "🇰🇬 キルギス", Vector3(-10.5, 0, -8.8), color,
		"🇰🇬 キルギス\n首都はビシュケクです。中央アジアの山の国で、遊牧民の丸いテント「ユルタ」や馬の文化が残っています。湖イシク・クルは山の中にあるのに、冬でも凍らないことで知られています。あいさつは「サラマトスズブ」。", "obscure")
	_country_panel(node, "アジア", "🇹🇱 東ティモール", Vector3(-7, 0, -8.8), color,
		"🇹🇱 東ティモール\n首都はディリです。2002年に独立した、世界でも新しい国の一つです。インドネシアの東、ティモール島の東半分にあります。コーヒーの生産地としても知られています。あいさつは「ボンディア」。", "obscure")
	_country_panel(node, "ヨーロッパ", "🇲🇩 モルドバ", Vector3(-3.5, 0, -8.8), color,
		"🇲🇩 モルドバ\n首都はキシナウです。ルーマニアとウクライナの間にある内陸国で、ワイン作りが盛んです。地下には何十キロも続くワインセラーがあり、世界最大級と言われています。あいさつは「ブナ・ズィウア」。", "obscure")
	_country_panel(node, "ヨーロッパ", "🇲🇪 モンテネグロ", Vector3(0, 0, -8.8), color,
		"🇲🇪 モンテネグロ\n首都はポドゴリツァです。アドリア海に面した小さな国で、「黒い山」という意味の名前を持ちます。コトル湾は山と海が重なる美しい景色で知られています。あいさつは「ズドラヴォ」。", "obscure")
	_country_panel(node, "アフリカ", "🇩🇯 ジブチ", Vector3(3.5, 0, -8.8), color,
		"🇩🇯 ジブチ\n首都はジブチ市です。アフリカの角と呼ばれる場所にある小さな国で、塩の湖アッサル湖は海面より低く、とても塩辛い水で知られています。紅海とアデン湾の入り口にあります。あいさつは「サラーム」。", "obscure")
	_country_panel(node, "アフリカ", "🇸🇿 エスワティニ", Vector3(7, 0, -8.8), color,
		"🇸🇿 エスワティニ\n首都はムババーネです。南アフリカとモザンビークに囲まれた小さな王国で、昔はスワジランドと呼ばれていました。2018年に国名がエスワティニに変わりました。あいさつは「サウボナ」。", "obscure")
	_country_panel(node, "アフリカ", "🇱🇸 レソト", Vector3(10.5, 0, -8.8), color,
		"🇱🇸 レソト\n首都はマセルです。国全体が南アフリカに囲まれていて、しかも国土のすべてが標高1000メートルより高い、世界でも珍しい山の国です。冬には雪が降ることもあります。あいさつは「ドゥメラ」。", "obscure")
	_country_panel(node, "南アメリカ", "🇸🇷 スリナム", Vector3(14, 0, -8.8), color,
		"🇸🇷 スリナム\n首都はパラマリボです。南アメリカでいちばん小さい国で、公用語はオランダ語です。国土のほとんどが熱帯雨林で、川を船で移動する村もたくさんあります。あいさつは「ハロー」。", "obscure")
	_country_panel(node, "南アメリカ", "🇬🇾 ガイアナ", Vector3(-10.5, 0, 8.8), color,
		"🇬🇾 ガイアナ\n首都はジョージタウンです。南アメリカにありますが、公用語は英語です。カイエトゥール滝は、一気に落ちる水の量が世界最大級と言われる大きな滝です。あいさつは「ハロー」。", "obscure")
	_country_panel(node, "オセアニア", "🇻🇺 バヌアツ", Vector3(-3.5, 0, 8.8), color,
		"🇻🇺 バヌアツ\n首都はポートビラです。南太平洋の島国で、世界でいちばん言葉の種類が多い国の一つと言われています。火山の島もあり、ヤスール火山では溶岩が見られます。あいさつは「ハロー」。", "obscure")
	_country_panel(node, "オセアニア", "🇸🇧 ソロモン諸島", Vector3(3.5, 0, 8.8), color,
		"🇸🇧 ソロモン諸島\n首都はホニアラです。南太平洋に約1000の島が集まった国で、海の生き物がとても豊かです。第二次世界大戦の激戦地ガダルカナル島があることでも知られています。あいさつは「ハロー」。", "obscure")
	_country_panel(node, "アジア", "🇧🇳 ブルネイ", Vector3(10.5, 0, 8.8), color,
		"🇧🇳 ブルネイ\n首都はバンダルスリブガワンです。ボルネオ島にある小さな国で、石油と天然ガスが豊かです。水の上に家が並ぶカンポン・アイールは「水の村」と呼ばれています。あいさつは「スラマット・パギ」。", "obscure")


func _build_former3_floor(node: Node3D) -> void:
	# 50F: former museum 3, Islamic dynasties and more
	_box(node, Vector3(30, 0.05, 16), Vector3(0, 0.03, 0),
		Color(0.9, 0.85, 0.74))
	_sign("🕌 旧国ミュージアム3", Vector3(0, 4.15, -9.5),
		Color(0.35, 0.55, 0.45), node, 0.9)
	_sign("⚠️ イスラム世界の王朝など、今はない国々", Vector3(0, 3.35, -9.5),
		Color(0.75, 0.35, 0.25), node, 0.6)
	# dome and minaret in the middle
	_cylinder(node, 1.6, 1.6, Vector3(0, 0.8, 0), Color(0.92, 0.88, 0.78))
	_sphere(node, 1.5, Vector3(0, 1.9, 0), Color(0.3, 0.65, 0.6),
		Vector3(1, 0.75, 1))
	_cylinder(node, 0.08, 0.9, Vector3(0, 3.2, 0), Color(0.85, 0.7, 0.3))
	_cylinder(node, 0.32, 3.6, Vector3(3.2, 1.8, 0), Color(0.92, 0.88, 0.78))
	_cylinder(node, 0.5, 0.9, Vector3(3.2, 4.0, 0), Color(0.3, 0.65, 0.6), 0.05)
	var color := Color(0.45, 0.68, 0.58)
	var dynasties := [
		["🏺 アケメネス朝", "🏺 アケメネス朝ペルシャ\n紀元前550年ごろキュロス2世が作った古代ペルシャの帝国で、首都はペルセポリスなどでした。エジプトからインドの近くまで広がりましたが、紀元前330年にアレクサンドロス大王に滅ぼされました。"],
		["🌙 ウマイヤ朝", "🌙 ウマイヤ朝\n661年から750年まであったイスラム帝国で、首都はダマスカスでした。スペインから中央アジアまで広がる大帝国になりました。"],
		["🌙 後ウマイヤ朝", "🌙 後ウマイヤ朝\n756年から1031年までスペインのアンダルスにあった国で、首都はコルドバでした。コルドバは当時ヨーロッパ最大級の都市で、図書館や水道が発達していました。"],
		["🌙 アッバース朝", "🌙 アッバース朝\n750年から1258年まであったイスラム帝国で、首都はバグダードでした。数学・天文学・医学が栄え、「千夜一夜物語」の舞台にもなりました。モンゴル軍に滅ぼされました。"],
		["🌙 ファーティマ朝", "🌙 ファーティマ朝\n909年から1171年まで北アフリカとエジプトにあった国で、カイロの町を作りました。首都はカイロでした。"],
		["⚔️ アイユーブ朝", "⚔️ アイユーブ朝\n1171年から1260年ごろまでエジプトとシリアにあった国で、英雄サラディンが作りました。十字軍と戦ったことで知られています。首都はカイロでした。"],
		["⚔️ マムルーク朝", "⚔️ マムルーク朝\n1250年から1517年までエジプトとシリアにあった国で、奴隷出身の兵士マムルークが王になりました。モンゴル軍を止めたことで知られています。首都はカイロでした。"],
		["🏹 セルジューク朝", "🏹 セルジューク朝\n11〜12世紀にペルシャからアナトリアまで広がったトルコ系の国で、首都はイスファハーンなどでした。十字軍が始まるきっかけの一つになりました。"],
		["🏔️ ガズナ朝", "🏔️ ガズナ朝\n977年から1186年までアフガニスタンのガズナを首都にした国で、インドへ何度も遠征しました。詩人や学者が集まる都でした。"],
		["📚 サーマーン朝", "📚 サーマーン朝\n819年から999年まで中央アジアにあったペルシャ系の国で、首都はブハラでした。ブハラは学問と貿易の中心として栄えました。"],
		["🦁 ブワイフ朝", "🦁 ブワイフ朝\n934年から1062年までペルシャとイラクにあった国で、バグダードを支配しました。アッバース朝のカリフを守る形で実権を持ちました。"],
		["🌹 サファヴィー朝", "🌹 サファヴィー朝\n1501年から1736年までペルシャにあった国で、首都はイスファハーンでした。今のイランのシーア派の伝統はこの時代に広がりました。"],
		["🕌 ムガル帝国", "🕌 ムガル帝国\n1526年から1858年までインドにあったイスラム帝国で、首都はデリーやアグラでした。タージ・マハルはこの時代に建てられました。"],
		["🏹 イルハン朝", "🏹 イルハン朝\n1256年から1335年までペルシャにあったモンゴル系の国で、首都はタブリーズなどでした。やがてイスラム教を受け入れました。"],
		["⭐ ティムール朝", "⭐ ティムール朝\n1370年から1507年まで中央アジアにあった国で、首都はサマルカンドでした。青いタイルの建物が並ぶ美しい都として知られています。"],
		["🏰 ナスル朝", "🏰 ナスル朝\n1232年から1492年までスペイン南部のグラナダにあったイスラム最後の国で、アルハンブラ宮殿が残っています。"],
		["🐪 ムラービト朝", "🐪 ムラービト朝\n11〜12世紀に北アフリカとスペイン南部にあった国で、マラケシュの町を作りました。サハラ砂漠の交易で栄えました。"],
		["🐪 ムワッヒド朝", "🐪 ムワッヒド朝\n12〜13世紀に北アフリカとスペイン南部にあった国で、首都はマラケシュでした。ムラービト朝のあとを受け継ぎました。"],
		["🌙 イドリース朝", "🌙 イドリース朝\n788年から974年までモロッコにあった国で、フェズの町を作りました。モロッコ最初のイスラム王朝と言われます。"],
		["🌙 サアド朝", "🌙 サアド朝\n16〜17世紀にモロッコにあった国で、首都はマラケシュでした。金や砂糖の交易で栄え、豪華な宮殿を建てました。"],
	]
	for i in dynasties.size():
		var north := i < 10
		var col := i % 10
		var x := -14.0 + col * 3.11
		_country_panel(node, "旧国ミュージアム3", dynasties[i][0],
			Vector3(x, 0, -8.8 if north else 8.8), color,
			dynasties[i][1], "former3")


func _build_former_floor(node: Node3D) -> void:
	# 70F: countries that no longer exist
	_box(node, Vector3(30, 0.05, 16), Vector3(0, 0.03, 0),
		Color(0.88, 0.84, 0.76))
	_sign("🏛️ 旧国ミュージアム", Vector3(0, 4.15, -9.5),
		Color(0.55, 0.45, 0.3), node, 0.9)
	_sign("⚠️ ここは今は存在しない国の紹介です", Vector3(0, 3.35, -9.5),
		Color(0.75, 0.35, 0.25), node, 0.6)
	# old globe on a stand, sepia continents
	_cylinder(node, 0.12, 1.4, Vector3(0, 0.7, 0), Color(0.45, 0.35, 0.25))
	_sphere(node, 1.05, Vector3(0, 2.35, 0), Color(0.85, 0.78, 0.62))
	for patch in [Vector3(-0.65, 2.7, 0.68), Vector3(0.55, 2.1, 0.75),
			Vector3(0.15, 2.95, -0.72), Vector3(-0.4, 1.95, -0.8)]:
		_sphere(node, 0.42, patch, Color(0.62, 0.5, 0.35),
			Vector3(1, 0.75, 0.45))
	var color := Color(0.72, 0.62, 0.45)
	_country_panel(node, "アジア", "🏯 琉球王国", Vector3(-14, 0, -8.8), color,
		"🏯 琉球王国\n今の沖縄県にあった王国で、首都は首里でした。中国や日本、東南アジアと貿易をして栄え、首里城が王様の住まいでした。1879年に日本の一部になりました。言葉や踊り、料理など、琉球の文化は今も沖縄に残っています。", "former")
	_country_panel(node, "アジア", "🇻🇳 南ベトナム", Vector3(-10.5, 0, -8.8), color,
		"🇻🇳 南ベトナム（ベトナム共和国）\n1955年から1975年まで、ベトナムの南半分にあった国で、首都はサイゴン（今のホーチミン）でした。ベトナム戦争のあと北と統一され、今のベトナムになりました。", "former")
	_country_panel(node, "中東", "🌙 オスマン帝国", Vector3(-7, 0, -8.8), color,
		"🌙 オスマン帝国\n今のトルコを中心に、中東からヨーロッパ、アフリカまで広がった大きな帝国で、首都はイスタンブールでした。約600年続いて、1922年に終わり、トルコ共和国になりました。", "former")
	_country_panel(node, "中東", "🦁 ペルシャ帝国", Vector3(-3.5, 0, -8.8), color,
		"🦁 ペルシャ帝国\n今のイランにあった古代の大きな帝国で、首都はペルセポリスなどでした。紀元前6世紀ごろ、世界最大級の国になりました。「ペルシャ」はイランの古い呼び名で、ペルシャ猫やペルシャじゅうたんに名前が残っています。", "former")
	_country_panel(node, "オセアニア", "🌺 ハワイ王国", Vector3(0, 0, -8.8), color,
		"🌺 ハワイ王国\n太平洋のハワイ諸島にあった王国で、首都はホノルルでした。カメハメハ大王が島々を統一しました。1898年にアメリカの一部になり、今はハワイ州です。フラやレイなど王国時代の文化が残っています。", "former")
	_country_panel(node, "オセアニア", "🌴 タヒチ王国", Vector3(3.5, 0, -8.8), color,
		"🌴 タヒチ王国\n南太平洋のタヒチ島にあった王国で、ポマレ王家が治めていました。1880年にフランスの領土になり、今はフランス領ポリネシアの一部です。真珠やバニラで知られています。", "former")
	_country_panel(node, "ヨーロッパ", "⭐ ソビエト連邦", Vector3(7, 0, -8.8), color,
		"⭐ ソビエト連邦\n1922年から1991年まであった、ロシアを中心とする大きな国で、首都はモスクワでした。世界で初めて人工衛星と宇宙飛行士を打ち上げました。1991年に15の国に分かれました。", "former")
	_country_panel(node, "ヨーロッパ", "🇩🇪 東ドイツ", Vector3(10.5, 0, -8.8), color,
		"🇩🇪 東ドイツ（ドイツ民主共和国）\n第二次世界大戦のあと、ドイツが東西に分かれたときの東側の国で、首都は東ベルリンでした。1990年に西ドイツと統一され、今のドイツになりました。ベルリンの壁がその象徴でした。", "former")
	_country_panel(node, "アフリカ", "🦓 ローデシア", Vector3(14, 0, -8.8), color,
		"🦓 ローデシア\n今のジンバブエにあった国で、首都はソールズベリー（今のハラレ）でした。1980年にジンバブエとして独立しました。名前はイギリスの政治家セシル・ローズに由来します。", "former")
	_country_panel(node, "アフリカ", "🐘 ザイール", Vector3(-10.5, 0, 8.8), color,
		"🐘 ザイール\n1971年から1997年まで、今のコンゴ民主共和国が名乗っていた国名で、首都はキンシャサでした。コンゴ川の古い呼び名「ザイール川」から名付けられました。", "former")
	_country_panel(node, "北アメリカ", "⭐ テキサス共和国", Vector3(-3.5, 0, 8.8), color,
		"⭐ テキサス共和国\n1836年から1845年まで、今のアメリカ・テキサス州にあった独立国で、首都はオースティンでした。9年ほどでアメリカに加わりました。テキサス州の旗の星は、この共和国時代から来ています。", "former")
	_country_panel(node, "北アメリカ", "⚜️ ヌーベルフランス", Vector3(3.5, 0, 8.8), color,
		"⚜️ ヌーベルフランス\n17〜18世紀にフランスが北アメリカに持っていた領地で、今のカナダ東部やアメリカ中部に広がっていました。中心はケベックでした。1763年にイギリスへ渡りましたが、ケベックには今もフランス語が残っています。", "former")
	_country_panel(node, "南アメリカ", "🌎 グランコロンビア", Vector3(10.5, 0, 8.8), color,
		"🌎 グランコロンビア\n1819年から1831年まで、今のコロンビア、ベネズエラ、エクアドル、パナマを合わせた大きな国で、首都はボゴタでした。解放者シモン・ボリバルが作りましたが、やがて分かれました。", "former")
	_country_panel(node, "南アメリカ", "☀️ インカ帝国", Vector3(14, 0, 8.8), color,
		"☀️ インカ帝国\n15〜16世紀にアンデス山脈に栄えた帝国で、首都はクスコでした。石をぴったり積む建築で知られ、マチュピチュはその遺跡です。1533年にスペインに滅ぼされました。", "former")


func _build_international_floor(node: Node3D) -> void:
	# a big globe in the middle, six region zones around it
	_cylinder(node, 1.5, 0.5, Vector3(0, 0.25, 0), Color(0.55, 0.5, 0.45))
	_cylinder(node, 0.16, 1.4, Vector3(0, 1.1, 0), Color(0.45, 0.48, 0.55))
	_sphere(node, 1.85, Vector3(0, 3.4, 0), Color(0.35, 0.65, 0.95))
	for patch in [Vector3(-1.2, 3.9, 1.25), Vector3(0.7, 4.35, 1.35),
			Vector3(1.45, 3.0, 0.95), Vector3(-0.5, 2.55, 1.55),
			Vector3(0.2, 3.6, -1.75)]:
		_sphere(node, 0.62, patch, Color(0.45, 0.8, 0.45),
			Vector3(1, 0.75, 0.45))
	_sign("🌍 国際センター", Vector3(0, 5.9, 0), Color(0.3, 0.55, 0.85),
		node, 0.9)
	var zones := [
		["アジア", Vector3(-11.5, 0, -6), Color(0.95, 0.55, 0.55)],
		["中東", Vector3(0, 0, -7), Color(0.98, 0.8, 0.4)],
		["ヨーロッパ", Vector3(11.5, 0, -6), Color(0.55, 0.7, 0.95)],
		["アフリカ", Vector3(-11.5, 0, 6), Color(0.98, 0.68, 0.38)],
		["北アメリカ", Vector3(0, 0, 7), Color(0.6, 0.88, 0.65)],
		["南アメリカ", Vector3(11.5, 0, 6), Color(0.8, 0.62, 0.95)],
	]
	for zone in zones:
		var pos: Vector3 = zone[1]
		_box(node, Vector3(9.5, 0.05, 6.5), pos + Vector3(0, 0.03, 0),
			zone[2].lightened(0.45))
		_sign(zone[0], pos + Vector3(0, 4.45, -2.6 if pos.z < 0 else 2.6),
			zone[2].darkened(0.2), node, 0.85)
	# mini landmarks, one per zone
	# Asia: torii gate and pagoda
	_box(node, Vector3(2.6, 0.28, 0.28), Vector3(-13.5, 2.5, -5),
		Color(0.9, 0.3, 0.25))
	for px in [-14.5, -12.5]:
		_cylinder(node, 0.16, 2.5, Vector3(px, 1.25, -5),
			Color(0.9, 0.3, 0.25))
	for tier in 4:
		_box(node, Vector3(1.7 - tier * 0.28, 0.22, 1.7 - tier * 0.28),
			Vector3(-9.5, 0.8 + tier * 0.72, -5), Color(0.75, 0.4, 0.32))
	# Middle East: dome and minaret
	_solid_box(Vector3(-1.6, 0.9, -6.4), Vector3(2.6, 1.8, 2.2),
		Color(0.96, 0.9, 0.78), node)
	_sphere(node, 1.25, Vector3(-1.6, 2.15, -6.4), Color(0.35, 0.75, 0.75),
		Vector3(1, 0.72, 1))
	_cylinder(node, 0.22, 3.6, Vector3(1.5, 1.8, -6.4),
		Color(0.96, 0.9, 0.78))
	_sphere(node, 0.42, Vector3(1.5, 3.85, -6.4), Color(0.35, 0.75, 0.75))
	# Europe: castle and tower
	_solid_box(Vector3(10, 1.1, -6), Vector3(3.2, 2.2, 2.0),
		Color(0.82, 0.8, 0.78), node)
	for px in [8.7, 11.3]:
		_cylinder(node, 0.55, 3.0, Vector3(px, 1.5, -6),
			Color(0.82, 0.8, 0.78))
		_cylinder(node, 0.02, 1.1, Vector3(px, 3.55, -6),
			Color(0.55, 0.45, 0.75), 0.72)
	_cylinder(node, 0.08, 3.8, Vector3(13.8, 1.9, -6),
		Color(0.55, 0.48, 0.42), 0.75)
	# Africa: acacia tree and giraffe
	_cylinder(node, 0.18, 2.4, Vector3(-13.8, 1.2, 5.4),
		Color(0.5, 0.38, 0.28))
	_sphere(node, 1.7, Vector3(-13.8, 2.85, 5.4), Color(0.55, 0.75, 0.4),
		Vector3(1.25, 0.42, 1))
	_box(node, Vector3(1.5, 0.75, 0.65), Vector3(-10.2, 1.35, 5.6),
		Color(0.98, 0.78, 0.42))
	var giraffe_neck := _box(node, Vector3(0.34, 1.9, 0.34),
		Vector3(-9.55, 2.45, 5.6), Color(0.98, 0.78, 0.42))
	giraffe_neck.rotation.z = -0.32
	_box(node, Vector3(0.72, 0.38, 0.4), Vector3(-9.15, 3.45, 5.6),
		Color(0.98, 0.78, 0.42))
	for lx in [-10.75, -9.65]:
		for lz in [5.38, 5.82]:
			_cylinder(node, 0.11, 1.05, Vector3(lx, 0.52, lz),
				Color(0.98, 0.78, 0.42))
	# North America: statue and skyscraper
	_solid_box(Vector3(-1.8, 0.5, 6.4), Vector3(1.3, 1.0, 1.3),
		Color(0.75, 0.72, 0.68), node)
	_cylinder(node, 0.42, 2.2, Vector3(-1.8, 2.1, 6.4),
		Color(0.45, 0.78, 0.68), 0.28)
	_sphere(node, 0.34, Vector3(-1.8, 3.45, 6.4), Color(0.45, 0.78, 0.68))
	_sphere(node, 0.24, Vector3(-1.15, 3.95, 6.4), Color(0.98, 0.75, 0.3),
		Vector3.ONE, true)
	_solid_box(Vector3(1.7, 1.9, 6.4), Vector3(1.5, 3.8, 1.5),
		Color(0.55, 0.68, 0.88), node)
	# South America: pyramid and Andes
	_cylinder(node, 0.02, 2.0, Vector3(10, 1.0, 6.2),
		Color(0.85, 0.72, 0.5), 1.9)
	_cylinder(node, 0.02, 2.7, Vector3(13.6, 1.35, 6.2),
		Color(0.55, 0.62, 0.7), 1.55)
	_sphere(node, 0.55, Vector3(13.6, 2.75, 6.2), Color(0.98, 0.98, 0.98),
		Vector3(1, 0.45, 1))
	_build_country_panels(node)


func _build_country_panels(node: Node3D) -> void:
	var asia := Color(0.95, 0.55, 0.55)
	var middle_east := Color(0.98, 0.8, 0.4)
	var europe := Color(0.55, 0.7, 0.95)
	var africa := Color(0.98, 0.68, 0.38)
	var north_america := Color(0.6, 0.88, 0.65)
	var south_america := Color(0.8, 0.62, 0.95)
	_country_panel(node, "アジア", "🇯🇵 日本", Vector3(-15.2, 0, -8.8), asia,
		"🇯🇵 日本\n首都は東京です。四季があり、春は桜、秋は紅葉がきれいです。富士山や新幹線、お寿司やラーメンが世界でも人気です。あいさつは「こんにちは」。")
	_country_panel(node, "アジア", "🇨🇳 中国", Vector3(-12.6, 0, -8.8), asia,
		"🇨🇳 中国\n首都は北京です。人口がとても多く、万里の長城やパンダで有名です。餃子や麺など、おいしい料理がたくさんあります。あいさつは「ニーハオ」。")
	_country_panel(node, "アジア", "🇰🇷 韓国", Vector3(-10.0, 0, -8.8), asia,
		"🇰🇷 韓国\n首都はソウルです。キムチや焼肉、K-POPやドラマが人気です。日本と近く、飛行機で短い時間で行けます。あいさつは「アンニョンハセヨ」。")
	_country_panel(node, "アジア", "🇮🇳 インド", Vector3(-7.4, 0, -8.8), asia,
		"🇮🇳 インド\n首都はニューデリーです。カレーとナン、色鮮やかなサリーで知られています。タージ・マハルは白くて大きな建物です。あいさつは「ナマステ」。")
	_country_panel(node, "アジア", "🇹🇭 タイ", Vector3(-15.2, 0, -6.2), asia,
		"🇹🇭 タイ\n首都はバンコクです。暑い国で、ゾウやきらきらしたお寺が有名です。トムヤムクンは酸っぱくて辛いスープです。あいさつは「サワディー」。")
	_country_panel(node, "中東", "🇸🇦 サウジアラビア", Vector3(-3.9, 0, -8.8),
		middle_east,
		"🇸🇦 サウジアラビア\n首都はリヤドです。広い砂漠があり、ラクダが歩く姿が見られます。石油がたくさん取れる国としても知られています。あいさつは「アッサラーム・アライクム」。")
	_country_panel(node, "中東", "🇦🇪 アラブ首長国連邦", Vector3(-1.3, 0, -8.8),
		middle_east,
		"🇦🇪 アラブ首長国連邦\n首都はアブダビ、ドバイには世界一高いビル「ブルジュ・ハリファ」があります。砂漠の真ん中に未来のような街が広がっています。")
	_country_panel(node, "中東", "🇹🇷 トルコ", Vector3(1.3, 0, -8.8), middle_east,
		"🇹🇷 トルコ\n首都はアンカラです。アジアとヨーロッパの間にあり、イスタンブールでは船で大陸を行き来できます。ケバブやトルコアイスが有名です。あいさつは「メルハバ」。")
	_country_panel(node, "中東", "🇶🇦 カタール", Vector3(3.9, 0, -8.8), middle_east,
		"🇶🇦 カタール\n首都はドーハです。小さな半島の国で、サッカーのワールドカップが開かれました。海沿いに新しい高いビルがたくさん建っています。")
	_country_panel(node, "ヨーロッパ", "🇫🇷 フランス", Vector3(7.4, 0, -8.8), europe,
		"🇫🇷 フランス\n首都はパリです。エッフェル塔や美術館、クロワッサンやチーズで有名です。芸術とファッションの国として知られています。あいさつは「ボンジュール」。")
	_country_panel(node, "ヨーロッパ", "🇩🇪 ドイツ", Vector3(10.0, 0, -8.8), europe,
		"🇩🇪 ドイツ\n首都はベルリンです。お城や森、ソーセージとプレッツェルが有名です。車や機械を作る技術も世界で知られています。あいさつは「グーテン・ターク」。")
	_country_panel(node, "ヨーロッパ", "🇮🇹 イタリア", Vector3(12.6, 0, -8.8), europe,
		"🇮🇹 イタリア\n首都はローマです。ピザやパスタ、ジェラートのふるさとです。コロッセオなど、古代ローマの建物が残っています。あいさつは「チャオ」。")
	_country_panel(node, "ヨーロッパ", "🇪🇸 スペイン", Vector3(15.2, 0, -8.8), europe,
		"🇪🇸 スペイン\n首都はマドリードです。太陽が明るく、パエリアやフラメンコで有名です。バルセロナにはサグラダ・ファミリアという大きな教会があります。あいさつは「オラ」。")
	_country_panel(node, "ヨーロッパ", "🇬🇧 イギリス", Vector3(15.2, 0, -6.2), europe,
		"🇬🇧 イギリス\n首都はロンドンです。赤い二階建てバスやビッグ・ベン、紅茶の時間が有名です。サッカーのプレミアリーグも人気です。あいさつは「ハロー」。")
	_country_panel(node, "アフリカ", "🇪🇬 エジプト", Vector3(-15.2, 0, 8.8), africa,
		"🇪🇬 エジプト\n首都はカイロです。ピラミッドとスフィンクス、ナイル川で有名です。何千年も前の文明の跡が砂漠に残っています。あいさつは「アハラン」。")
	_country_panel(node, "アフリカ", "🇰🇪 ケニア", Vector3(-12.6, 0, 8.8), africa,
		"🇰🇪 ケニア\n首都はナイロビです。サバンナではキリン、ゾウ、ライオン、シマウマが見られます。マラソンが強い選手も多い国です。あいさつは「ジャンボ」。")
	_country_panel(node, "アフリカ", "🇿🇦 南アフリカ", Vector3(-10.0, 0, 8.8), africa,
		"🇿🇦 南アフリカ\n首都はプレトリアです。テーブルマウンテンやペンギンの海岸で知られています。ラグビーもとても人気です。あいさつは「サウボナ」など、言葉がたくさんあります。")
	_country_panel(node, "アフリカ", "🇲🇦 モロッコ", Vector3(-7.4, 0, 8.8), africa,
		"🇲🇦 モロッコ\n首都はラバトです。青い街シャウエンや、砂漠のラクダの旅で有名です。ミントティーは甘くてさわやかな味です。あいさつは「サラーム」。")
	_country_panel(node, "北アメリカ", "🇺🇸 アメリカ", Vector3(-2.6, 0, 8.8),
		north_america,
		"🇺🇸 アメリカ\n首都はワシントンD.C.です。自由の女神、グランドキャニオン、映画や宇宙開発で有名です。州ごとに景色も食べ物も大きく違います。あいさつは「ハロー」。")
	_country_panel(node, "北アメリカ", "🇨🇦 カナダ", Vector3(0, 0, 8.8),
		north_america,
		"🇨🇦 カナダ\n首都はオタワです。ナイアガラの滝や大きな森、メープルシロップで有名です。冬は雪が多く、アイスホッケーが人気です。あいさつは「ハロー」「ボンジュール」。")
	_country_panel(node, "北アメリカ", "🇲🇽 メキシコ", Vector3(2.6, 0, 8.8),
		north_america,
		"🇲🇽 メキシコ\n首都はメキシコシティです。タコスやカラフルな街並み、古代のピラミッドで有名です。音楽も明るくにぎやかです。あいさつは「オラ」。")
	_country_panel(node, "南アメリカ", "🇧🇷 ブラジル", Vector3(7.4, 0, 8.8),
		south_america,
		"🇧🇷 ブラジル\n首都はブラジリアです。アマゾンの森やリオのカーニバル、サッカーで有名です。コーヒーもたくさん作られています。あいさつは「オラ」。")
	_country_panel(node, "南アメリカ", "🇦🇷 アルゼンチン", Vector3(10.0, 0, 8.8),
		south_america,
		"🇦🇷 アルゼンチン\n首都はブエノスアイレスです。タンゴや牛肉、パタゴニアの大きな自然で知られています。サッカー選手もたくさん活躍しています。あいさつは「オラ」。")
	_country_panel(node, "南アメリカ", "🇵🇪 ペルー", Vector3(12.6, 0, 8.8),
		south_america,
		"🇵🇪 ペルー\n首都はリマです。山の上の遺跡マチュピチュや、カラフルな民族衣装で有名です。じゃがいもの種類がとても多い国です。あいさつは「オラ」。")
	_country_panel(node, "南アメリカ", "🇨🇱 チリ", Vector3(15.2, 0, 8.8),
		south_america,
		"🇨🇱 チリ\n首都はサンティアゴです。南北に細長く、アンデス山脈と海に囲まれています。砂漠から氷河まで、景色が大きく変わります。あいさつは「オラ」。")


func _toggle_tower_lobby() -> bool:
	var p := _player.global_position
	if _in_tower_lobby:
		if p.distance_to(Vector3(41.5, 0, -500)) < 3.0:
			_in_tower_lobby = false
			_tower_lobby.visible = false
			_player.global_position = Vector3(32.5, 0.2, 1946)
			_horiz = Vector3.ZERO
			_vy = 0.0
			_cam_snap = true
			_show_prompt("まちタワーのそとに出ました", 2.5)
			return true
		if p.distance_to(Vector3(58.5, 0, -500)) < 3.2 \
				and _elevator_state == "ground":
			return _ride_elevator_from_lobby()
		return false
	if _state != "play" or _elevator_state != "ground":
		return false
	if absf(p.x - 33.0) > 3.5 or absf(p.z - 1946.0) > 3.5 or p.y > 3.0:
		return false
	_in_tower_lobby = true
	_tower_lobby.visible = true
	_player.global_position = Vector3(42.5, 0.2, -500)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("まちタワーのロビーです。東のエレベーターで、途中階やてんぼうデッキへ", 4.5)
	_play_sfx("chime", -6.0)
	return true


func _elevator_destinations() -> Array:
	var dests := [{"id": "ground", "name": "1階 ロビー"}]
	for floor_data in TOWER_FLOORS:
		dests.append({"id": floor_data["id"], "name": floor_data["name"]})
	dests.append({"id": "top", "name": "てんぼうデッキ（820m）"})
	return dests


func _elevator_select_text() -> String:
	var lines := "🛗 行き先を選んでください\n"
	var dests := _elevator_destinations()
	for i in dests.size():
		lines += "%s %s\n" % ["▶" if i == _elevator_select_index else "　",
			dests[i]["name"]]
	lines += "W/S：選ぶ　Enter：出発　Esc：やめる"
	return lines


func _open_elevator_selector(preselect_id: String) -> bool:
	if _quake_train_suspended():
		_show_prompt("🔍 地震の点検中です。エレベーターはまだ動けません", 4.0)
		return true
	var dests := _elevator_destinations()
	_elevator_select_index = dests.size() - 1
	for i in dests.size():
		if dests[i]["id"] == preselect_id:
			_elevator_select_index = i
	_elevator_selecting = true
	_elevator_select_label.text = _elevator_select_text()
	_elevator_select_panel.visible = true
	_play_sfx("chime", -10.0)
	return true


func _close_elevator_selector() -> void:
	_elevator_selecting = false
	if _elevator_select_panel != null:
		_elevator_select_panel.visible = false


func _confirm_elevator_selection() -> void:
	var dest: Dictionary = _elevator_destinations()[_elevator_select_index]
	_close_elevator_selector()
	# the Enter that confirmed must not also trigger a stop request
	_board_block_timer = 0.4
	_board_key_was_down = true
	var dest_id: String = dest["id"]
	if _in_tower_lobby and dest_id == "ground":
		_show_prompt("ここは1階ロビーです", 2.5)
		return
	if _tower_floor != "" and dest_id == _tower_floor:
		_show_prompt("ここは%sです" % dest["name"], 2.5)
		return
	if _elevator_state == "top" and dest_id == "top":
		_show_prompt("ここはてんぼうデッキです", 2.5)
		return
	var from_lobby := _in_tower_lobby
	var from_top := _elevator_state == "top" and _tower_floor == ""
	if from_lobby:
		_in_tower_lobby = false
		_tower_lobby.visible = false
	if _tower_floor != "":
		var dest_y := 0.0 if dest_id == "ground" else 820.0 if dest_id == "top" \
			else float(_tower_floor_data(dest_id)["y"])
		_resume_elevator_now(1.0 if dest_y > _elevator_y else -1.0)
	else:
		_state = "elevator"
		_player.visible = false
		_ride_rider.visible = true
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		if from_top:
			_elevator_state = "side_down"
			_elevator_direction = -1.0
		else:
			_elevator_state = "up"
			_elevator_direction = 1.0
	_elevator_stop_floor = dest_id if dest_id not in ["ground", "top"] else ""
	_play_sfx("chime", -6.0)
	_show_prompt("🛗 %sへ向かいます" % dest["name"], 4.0)


func _choose_elevator_destination(dest_id: String) -> bool:
	if not _elevator_selecting:
		return false
	var dests := _elevator_destinations()
	for i in dests.size():
		if dests[i]["id"] == dest_id:
			_elevator_select_index = i
			_confirm_elevator_selection()
			return true
	return false


func _ride_elevator_from_lobby() -> bool:
	return _open_elevator_selector("top")
	_in_tower_lobby = false
	_tower_lobby.visible = false
	_state = "elevator"
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	_elevator_state = "up"
	_elevator_direction = 1.0
	_elevator_stop_floor = ""
	_show_prompt("🛗 てんぼうデッキへ！ E/Yで次の途中階に止まります", 5.0)
	return true


func _elevator_near() -> String:
	var p := _player.global_position
	if _elevator_state == "ground" and p.y < 3.0 \
			and absf(p.x - 33.0) < 3.5 and absf(p.z - 1946.0) < 3.5:
		return "ground"
	if _elevator_state == "top" and p.y > 60.0 \
			and absf(p.x - 43.0) < 3.5 and absf(p.z - 1946.0) < 3.5:
		return "top"
	return ""


func _ride_elevator() -> bool:
	if _toggle_tower_lobby():
		return true
	var near := _elevator_near()
	if near != "top" or _state != "play":
		return false
	return _open_elevator_selector("ground")
	_state = "elevator"
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	if near == "ground":
		_elevator_state = "up"
		_elevator_direction = 1.0
		_elevator_stop_floor = ""
		_show_prompt("🛗 てんぼうデッキへ！ E/Yで次の途中階に止まります", 5.0)
	else:
		_elevator_state = "side_down"
		_elevator_direction = -1.0
		_elevator_stop_floor = ""
		_show_prompt("↔ 横に動いてから1階へ。E/Yで次の途中階に止まります", 5.0)
	return true


func _next_tower_floor(direction: float) -> Dictionary:
	var best: Dictionary = {}
	for floor_data in TOWER_FLOORS:
		var y := float(floor_data["y"])
		if direction > 0.0 and y > _elevator_y + 2.0:
			if best.is_empty() or y < float(best["y"]):
				best = floor_data
		elif direction < 0.0 and y < _elevator_y - 2.0:
			if best.is_empty() or y > float(best["y"]):
				best = floor_data
	return best


func _nearest_tower_floor() -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 1e9
	for floor_data in TOWER_FLOORS:
		var dist := absf(float(floor_data["y"]) - _elevator_y)
		if dist < best_dist:
			best_dist = dist
			best = floor_data
	return best


func _enter_tower_floor(floor_data: Dictionary, emergency := false) -> void:
	# warn once per former-country floor per tower visit, so going
	# to 40F after 60F/70F still shows its own warning
	if floor_data["id"] in ["former", "former2", "former3"] \
			and not emergency \
			and not _former_warned_floors.has(floor_data["id"]):
		# warning before entering the former-countries floor
		_elevator_state = "warning"
		_elevator_y = float(floor_data["y"])
		_elevator_stop_floor = floor_data["id"]
		_intro_label.text = "⚠️ 旧国注意\n\nこの先は、今は存在しない国を紹介する\n%sです。\n国名・国境・首都は、その国があった\n時代のものです。\n\nE/Y：注意を読んで入る" % floor_data["name"]
		_intro_panel.visible = true
		_show_prompt("⚠️ 旧国注意：E/Yで入ります", 6.0)
		_play_sfx("alert", -8.0)
		return
	_tower_floor = floor_data["id"]
	_elevator_state = "floor"
	_elevator_y = float(floor_data["y"])
	_elevator_x = 34.8
	_elevator_stop_floor = ""
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_tower_floor_root.visible = true
	for floor_id in _tower_floor_nodes:
		(_tower_floor_nodes[floor_id] as Node3D).visible = \
			floor_id == _tower_floor
		_set_node_collision(_tower_floor_nodes[floor_id],
			floor_id == _tower_floor)
	_player.global_position = Vector3(14.5, 0.2, -640)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = PI / 2.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	if emergency:
		_show_prompt("🛗 地震のため%sで待ってね（点検中）" \
			% floor_data["name"], 8.0)
	else:
		_show_prompt("🛗 %sに着きました" \
			% floor_data["name"], 6.0)


func _resume_elevator(direction: float) -> bool:
	var next_floor := _next_tower_floor(direction)
	var preselect := "top" if direction > 0.0 else "ground"
	if not next_floor.is_empty():
		preselect = next_floor["id"]
	return _open_elevator_selector(preselect)


func _resume_elevator_now(direction: float) -> bool:
	if _quake_train_suspended():
		_show_prompt("🔍 地震の点検中です。エレベーターはまだ動けません", 4.0)
		return true
	_tower_floor = ""
	_tower_floor_root.visible = false
	for floor_id in _tower_floor_nodes:
		_set_node_collision(_tower_floor_nodes[floor_id], false)
	if _intro_panel != null:
		_intro_panel.visible = false
	_state = "elevator"
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_elevator_direction = direction
	_elevator_stop_floor = ""
	_elevator_state = "up" if direction > 0.0 else "down"
	_play_sfx("chime", -6.0)
	_show_prompt("🛗 てんぼうデッキへ向かいます。E/Yで次の途中階に止まります" \
		if direction > 0.0 else
		"🛗 1階ロビーへ向かいます。E/Yで次の途中階に止まります", 5.0)
	return true


func _tower_floor_interaction() -> bool:
	if _elevator_state == "warning":
		_former_warned = true
		_former_warned_floors[_elevator_stop_floor] = true
		_intro_panel.visible = false
		_enter_tower_floor(_tower_floor_data(_elevator_stop_floor))
		return true
	if _intro_panel != null and _intro_panel.visible:
		_intro_panel.visible = false
		return true
	if _state == "elevator" and _elevator_state in ["up", "down"]:
		var next_floor := _next_tower_floor(_elevator_direction)
		if next_floor.is_empty():
			_show_prompt("この先に途中階はありません", 3.0)
		else:
			_elevator_stop_floor = next_floor["id"]
			_show_prompt("🛗 %sに止まります" % next_floor["name"], 4.0)
			_play_sfx("chime", -8.0)
		return true
	if _tower_floor == "" or _state != "play":
		return false
	var p := _player.global_position
	# country introduction panels in the international center
	if _tower_floor in ["international", "obscure", "former", "former2", "former3"]:
		for panel in _country_panels:
			if panel.get("floor", "international") != _tower_floor:
				continue
			var panel_pos: Vector3 = panel["pos"]
			if Vector2(p.x - panel_pos.x, p.z - panel_pos.z).length() < 2.4:
				_intro_label.text = panel["intro"] \
					+ "\n\nE/Yで閉じる"
				_intro_panel.visible = true
				_play_sfx("chime", -10.0)
				return true
	if p.x > 12.5 and absf(p.z + 640.0 + 3.2) < 2.6:
		return _resume_elevator(1.0)
	if p.x > 12.5 and absf(p.z + 640.0 - 3.2) < 2.6:
		return _resume_elevator(-1.0)
	return false


func _clear_tower_floor_state() -> void:
	_former_warned = false
	_former_warned_floors.clear()
	_tower_floor = ""
	if _tower_floor_root != null:
		_tower_floor_root.visible = false
	for floor_id in _tower_floor_nodes:
		_set_node_collision(_tower_floor_nodes[floor_id], false)
	if _intro_panel != null:
		_intro_panel.visible = false
	_elevator_stop_floor = ""


func _update_elevator(delta: float) -> void:
	if _quake_train_suspended() and _state == "elevator":
		# earthquake: go to the nearest intermediate floor and let the
		# player off there until the inspection is finished. If the
		# former-country warning is already up, the cabin is at that
		# floor: let the player off there instead of waiting in it.
		if _elevator_state == "warning":
			_enter_tower_floor(_tower_floor_data(_elevator_stop_floor), true)
			return
		if _elevator_state == "side_top":
			_elevator_state = "side_down"
			_elevator_direction = -1.0
		if _elevator_state == "side_down":
			_elevator_x = move_toward(_elevator_x, 34.8, delta * 3.2)
			if _elevator_x <= 34.8:
				_elevator_state = "down"
		elif _elevator_state in ["up", "down"]:
			var nearest := _nearest_tower_floor()
			_elevator_stop_floor = nearest["id"]
			_elevator_y = move_toward(_elevator_y, float(nearest["y"]),
				delta * 20.0)
			if absf(_elevator_y - float(nearest["y"])) < 0.05:
				_enter_tower_floor(nearest, true)
				return
	elif _elevator_state == "up":
		var target_y := ELEVATOR_TOP
		if _elevator_stop_floor != "":
			target_y = float(_tower_floor_data(_elevator_stop_floor)["y"])
		_elevator_y = move_toward(_elevator_y, target_y, delta * 45.0)
		if _elevator_y >= target_y:
			if _elevator_stop_floor != "":
				_enter_tower_floor(_tower_floor_data(_elevator_stop_floor))
				return
			_elevator_state = "side_top"
			_show_prompt("↔ エレベーターが横に動いて、てんぼうデッキへ！", 3.5)
	elif _elevator_state == "side_top":
		_elevator_x = move_toward(_elevator_x, 43.5, delta * 3.2)
		if _elevator_x >= 43.5:
			_elevator_state = "top"
			_state = "play"
			_ride_rider.visible = false
			_player.visible = true
			_player.global_position = Vector3(43.5, ELEVATOR_TOP + 0.2, 1946)
			_horiz = Vector3.ZERO
			_vy = 0.0
			_cam_snap = true
			_play_sfx("chime", -6.0)
			_show_prompt("🏙️ 高さ820mのてんぼうデッキ！ 帰りはエレベーターでE/Y", 5.0)
	elif _elevator_state == "side_down":
		_elevator_x = move_toward(_elevator_x, 34.8, delta * 3.2)
		if _elevator_x <= 34.8:
			_elevator_state = "down"
			_elevator_direction = -1.0
	elif _elevator_state == "down":
		var target_y := 0.0
		if _elevator_stop_floor != "":
			target_y = float(_tower_floor_data(_elevator_stop_floor)["y"])
		_elevator_y = move_toward(_elevator_y, target_y, delta * 45.0)
		if _elevator_y <= target_y:
			if _elevator_stop_floor != "":
				_enter_tower_floor(_tower_floor_data(_elevator_stop_floor))
				return
			_elevator_state = "ground"
			_state = "play"
			_ride_rider.visible = false
			_player.visible = true
			_in_tower_lobby = true
			_tower_lobby.visible = true
			_player.global_position = Vector3(57.5, 0.2, -500)
			_horiz = Vector3.ZERO
			_vy = 0.0
			_cam_snap = true
			_play_sfx("chime", -6.0)
			_show_prompt("1階ロビーに着きました。西の出口からそとへ出られます", 3.5)
	if _elevator_cabin != null:
		_elevator_cabin.position = Vector3(_elevator_x, _elevator_y, 1946)
	if _state == "elevator" and _ride_rider != null:
		_ride_rider.global_position = Vector3(_elevator_x, _elevator_y + 0.25, 1946)
		_ride_rider.rotation.y = -PI / 2.0
		_player.global_position = _ride_rider.global_position


func _build_player_house() -> void:
	# exterior in town, east of まち駅
	var base := Vector3(28, 0, 1928)
	_box(self, Vector3(4, 0.08, 12), Vector3(28, 0.04, 1938), Color(0.92, 0.82, 0.62))
	_solid_box(base + Vector3(0, 4.2, 0), Vector3(9, 8.4, 8), Color(0.98, 0.9, 0.78))
	_box(self, Vector3(9.3, 0.35, 8.3), base + Vector3(0, 4.35, 0), Color(0.9, 0.62, 0.45))
	_box(self, Vector3(10.2, 0.4, 9.2), base + Vector3(0, 8.6, 0), Color(0.85, 0.4, 0.35))
	_box(self, Vector3(7.5, 1.6, 6.5), base + Vector3(0, 9.4, 0), Color(0.8, 0.36, 0.32))
	for wx in [-2.6, 2.6]:
		for wy in [2.6, 6.6]:
			_box(self, Vector3(1.7, 1.7, 0.08), base + Vector3(wx, wy, 4.04),
				Color(1.0, 0.9, 0.6), true)
			_box(self, Vector3(1.9, 0.18, 0.3), base + Vector3(wx, wy - 0.95, 4.1),
				Color(0.55, 0.4, 0.28))
	_box(self, Vector3(1.6, 2.8, 0.12), base + Vector3(0, 1.4, 4.05),
		Color(0.45, 0.3, 0.2))
	_sphere(self, 0.11, base + Vector3(0.55, 1.4, 4.15), Color(0.95, 0.8, 0.3),
		Vector3.ONE, true)
	_sign("じぶんのいえ", base + Vector3(0, 4.0, 4.6), Color(0.8, 0.35, 0.25))
	# mailbox, garden flowers and a tree
	_solid_box(Vector3(25.2, 0.75, 1933.5), Vector3(0.7, 1.5, 0.5), Color(0.85, 0.3, 0.3))
	_box(self, Vector3(0.75, 0.18, 0.55), Vector3(25.2, 1.58, 1933.5), Color(0.6, 0.2, 0.2))
	for i in 8:
		var fx := 24.5 + float(i) * 1.0
		_sphere(self, 0.22, Vector3(fx, 0.3, 1933.2),
			[Color(0.95, 0.45, 0.55), Color(0.98, 0.85, 0.35),
			Color(0.9, 0.6, 0.9)][i % 3], Vector3.ONE, true)
	_tree(Vector3(34.5, 0, 1932), 1.15)
	# interior: a separate room far north, shown only while inside
	var room := Node3D.new()
	room.position = Vector3(40, 0, -420)
	add_child(room)
	_house_room = room
	_solid_box(Vector3(0, -0.1, 0), Vector3(16, 0.2, 12), Color(0.85, 0.7, 0.52), room)
	_box(room, Vector3(7, 0.06, 5), Vector3(1, 0.03, 1), Color(0.65, 0.75, 0.95))
	var wall := Color(0.97, 0.93, 0.85)
	_solid_box(Vector3(0, 2, -6), Vector3(16, 4, 0.4), wall, room)
	_solid_box(Vector3(-8, 2, 0), Vector3(0.4, 4, 12), wall, room)
	_solid_box(Vector3(8, 2, 0), Vector3(0.4, 4, 12), wall, room)
	_solid_box(Vector3(-4.5, 2, 6), Vector3(7, 4, 0.4), wall, room)
	_solid_box(Vector3(4.5, 2, 6), Vector3(7, 4, 0.4), wall, room)
	_solid_box(Vector3(0, 3.4, 6), Vector3(2, 1.2, 0.4), wall, room)
	_box(room, Vector3(1.7, 2.7, 0.12), Vector3(0, 1.35, 5.95), Color(0.45, 0.3, 0.2))
	_sign("そとへ", Vector3(0, 3.1, 5.6), Color(0.4, 0.55, 0.35), room)
	# windows with a view of the sky
	for wx in [-4.5, 4.5]:
		_box(room, Vector3(2.6, 1.8, 0.08), Vector3(wx, 2.4, -5.75),
			Color(0.7, 0.88, 1.0), true)
		_box(room, Vector3(2.8, 0.16, 0.1), Vector3(wx, 3.35, -5.72),
			Color(0.6, 0.45, 0.3))
	# bed (west side): frame, mattress, blanket and pillow
	_solid_box(Vector3(-5.6, 0.35, -3.4), Vector3(2.6, 0.7, 4.4),
		Color(0.55, 0.4, 0.28), room)
	_box(room, Vector3(2.4, 0.35, 4.2), Vector3(-5.6, 0.85, -3.4),
		Color(0.98, 0.97, 0.95))
	_box(room, Vector3(2.45, 0.22, 2.9), Vector3(-5.6, 1.0, -2.7),
		Color(0.45, 0.65, 0.95))
	_box(room, Vector3(1.7, 0.3, 0.9), Vector3(-5.6, 1.05, -5.0),
		Color(1.0, 0.98, 0.94))
	_sign("ベッド", Vector3(-5.6, 2.3, -3.4), Color(0.35, 0.5, 0.8), room)
	# table and chairs
	_solid_box(Vector3(2.5, 0.75, -1.8), Vector3(3.2, 0.18, 2.0),
		Color(0.7, 0.52, 0.36), room)
	for lx in [1.2, 3.8]:
		for lz in [-2.6, -1.0]:
			_cylinder(room, 0.09, 0.7, Vector3(lx, 0.35, lz), Color(0.55, 0.4, 0.28))
	for cx in [1.4, 3.6]:
		_solid_box(Vector3(cx, 0.45, -0.2), Vector3(0.9, 0.9, 0.9),
			Color(0.85, 0.6, 0.4), room)
	# sofa and TV (east side)
	_solid_box(Vector3(5.8, 0.55, 2.8), Vector3(3.4, 1.1, 1.4),
		Color(0.55, 0.75, 0.6), room)
	_box(room, Vector3(3.4, 1.0, 0.35), Vector3(5.8, 1.3, 3.45),
		Color(0.48, 0.68, 0.53))
	_solid_box(Vector3(5.8, 0.4, -0.6), Vector3(3.0, 0.8, 0.7),
		Color(0.5, 0.38, 0.28), room)
	_box(room, Vector3(2.8, 1.7, 0.1), Vector3(5.8, 1.9, -0.9),
		Color(0.25, 0.45, 0.7), true)
	_sign("テレビ", Vector3(5.8, 3.2, -0.9), Color(0.3, 0.45, 0.7), room)
	_tv_news_signs.append(_sign("📺 ニュース", Vector3(5.8, 1.9, -0.65),
		Color(0.85, 0.2, 0.2), room, 0.45))
	# kitchen counter and fridge (north-east)
	_solid_box(Vector3(5.5, 0.55, -5.2), Vector3(4.6, 1.1, 1.2),
		Color(0.92, 0.9, 0.86), room)
	_box(room, Vector3(1.4, 0.08, 0.9), Vector3(4.2, 1.14, -5.2),
		Color(0.7, 0.78, 0.85))
	_solid_box(Vector3(7.2, 1.1, -3.4), Vector3(1.3, 2.2, 1.3),
		Color(0.9, 0.93, 0.96), room)
	# bath and toilet corner (south-west)
	_solid_box(Vector3(-6.2, 0.5, 4.2), Vector3(3.0, 1.0, 1.7),
		Color(0.95, 0.97, 0.98), room)
	_box(room, Vector3(2.7, 0.15, 1.4), Vector3(-6.2, 0.95, 4.2),
		Color(0.6, 0.85, 0.98), true)
	_sign("おふろ", Vector3(-6.2, 2.0, 4.2), Color(0.35, 0.6, 0.85), room)
	# rubber duck and steam puffs (steam shows while soaking)
	_sphere(room, 0.22, Vector3(-5.4, 1.15, 4.2), Color(1.0, 0.85, 0.3))
	_sphere(room, 0.15, Vector3(-5.4, 1.42, 4.2), Color(1.0, 0.85, 0.3))
	_box(room, Vector3(0.22, 0.08, 0.16), Vector3(-5.4, 1.4, 3.98),
		Color(0.95, 0.55, 0.25))
	for i in 8:
		var puff := _sphere(room, 0.3,
			Vector3(-7.2 + (i % 4) * 0.7, 1.5 + (i / 4) * 0.55,
			3.9 + (i % 2) * 0.6), Color(0.98, 0.99, 1.0), Vector3.ONE, true)
		puff.visible = false
		_bath_steam.append(puff)
	# bookshelf, lamp and a picture
	_solid_box(Vector3(-7.4, 1.2, 0.5), Vector3(0.8, 2.4, 3.0),
		Color(0.6, 0.45, 0.3), room)
	for i in 6:
		_box(room, Vector3(0.5, 0.7, 0.35), Vector3(-7.35, 0.7 + (i / 3) * 0.9,
			-0.3 + (i % 3) * 0.8),
			[Color(0.9, 0.4, 0.4), Color(0.4, 0.65, 0.9),
			Color(0.5, 0.8, 0.5)][i % 3])
	_cylinder(room, 0.07, 1.7, Vector3(-3.4, 0.85, 4.6), Color(0.4, 0.42, 0.48))
	_sphere(room, 0.42, Vector3(-3.4, 1.9, 4.6), Color(1.0, 0.92, 0.65),
		Vector3.ONE, true)
	_box(room, Vector3(2.2, 1.6, 0.08), Vector3(0, 2.5, -5.75),
		Color(0.95, 0.75, 0.45), true)
	_sign("じぶんのへや", Vector3(0, 3.7, -5.5), Color(0.8, 0.45, 0.3), room)
	# staircase along the south wall, east of the front door so the
	# doorway stays clear
	for i in 16:
		var step_h := 0.25 + i * 0.25
		_box(room, Vector3(0.45, step_h, 1.9),
			Vector3(1.6 + i * 0.4, step_h * 0.5, 4.9),
			Color(0.82, 0.64, 0.44))
	# ramp collision over the steps so the player can climb smoothly
	var stair_ramp := _solid_box(Vector3(4.6, 1.55, 5.05),
		Vector3(8.2, 1.0, 1.9), Color(0.82, 0.64, 0.44), room)
	stair_ramp.rotation.z = atan2(4.0, 6.0)
	_sign("2かいへ ↑", Vector3(1.2, 2.2, 4.4), Color(0.8, 0.45, 0.3), room)
	# second floor slab, leaving the stairwell open on the south side
	_solid_box(Vector3(0, 3.9, -1), Vector3(16, 0.2, 10), Color(0.88, 0.74, 0.56), room)
	_solid_box(Vector3(-6, 3.9, 5), Vector3(4, 0.2, 2), Color(0.88, 0.74, 0.56), room)
	# guard rail along the stairwell (gap at the east landing)
	_solid_box(Vector3(-0.2, 4.55, 4.0), Vector3(7.6, 1.1, 0.18),
		Color(0.65, 0.5, 0.35), room)
	# second-floor walls and windows
	_solid_box(Vector3(0, 6, -6), Vector3(16, 4, 0.4), wall, room)
	_solid_box(Vector3(-8, 6, 0), Vector3(0.4, 4, 12), wall, room)
	_solid_box(Vector3(8, 6, 0), Vector3(0.4, 4, 12), wall, room)
	_solid_box(Vector3(0, 6, 6), Vector3(16, 4, 0.4), wall, room)
	for wx in [-4.5, 0.0, 4.5]:
		_box(room, Vector3(2.4, 1.7, 0.08), Vector3(wx, 6.4, -5.75),
			Color(0.7, 0.88, 1.0), true)
		_box(room, Vector3(2.4, 1.7, 0.08), Vector3(wx, 6.4, 5.75),
			Color(0.7, 0.88, 1.0), true)
	_sign("2かい こどもべや", Vector3(0, 7.7, -5.5), Color(0.8, 0.45, 0.3), room)
	# rug, study desk and chair
	_box(room, Vector3(7, 0.06, 5), Vector3(-1, 4.03, -1), Color(0.95, 0.75, 0.55))
	_solid_box(Vector3(-5.5, 4.75, -4.6), Vector3(3.4, 0.18, 1.6),
		Color(0.7, 0.52, 0.36), room)
	for lx in [-7.0, -4.0]:
		for lz in [-5.2, -4.0]:
			_cylinder(room, 0.09, 0.7, Vector3(lx, 4.35, lz), Color(0.55, 0.4, 0.28))
	_solid_box(Vector3(-5.5, 4.45, -3.2), Vector3(0.95, 0.9, 0.95),
		Color(0.45, 0.65, 0.9), room)
	_box(room, Vector3(1.1, 0.12, 0.8), Vector3(-6.2, 4.9, -4.6), Color(0.95, 0.95, 0.92))
	_box(room, Vector3(0.8, 0.55, 0.08), Vector3(-4.6, 5.2, -5.0),
		Color(0.3, 0.5, 0.75), true)
	_sign("べんきょう机", Vector3(-5.5, 6.1, -4.6), Color(0.35, 0.5, 0.8), room)
	# bookshelf and toy box with a toy train
	_solid_box(Vector3(7.4, 5.2, -3.0), Vector3(0.8, 2.4, 3.4),
		Color(0.6, 0.45, 0.3), room)
	for i in 9:
		_box(room, Vector3(0.5, 0.7, 0.35),
			Vector3(7.35, 4.7 + (i / 3) * 0.9, -4.0 + (i % 3) * 0.9),
			[Color(0.9, 0.4, 0.4), Color(0.4, 0.65, 0.9),
			Color(0.5, 0.8, 0.5)][i % 3])
	_solid_box(Vector3(-6.3, 4.45, 4.9), Vector3(2.6, 0.9, 1.6),
		Color(0.9, 0.6, 0.35), room)
	_toy_box_sign = _sign("おもちゃばこ E/Yでしまう",
		Vector3(-6.3, 5.6, 4.9), Color(0.85, 0.45, 0.25), room)
	_box(room, Vector3(2.2, 0.5, 0.7), Vector3(0.5, 4.35, -3.8),
		Color(0.96, 0.97, 0.98))
	_box(room, Vector3(2.24, 0.22, 0.74), Vector3(0.5, 4.25, -3.8),
		Color(0.25, 0.6, 0.9))
	for wx in [-0.7, 0.7]:
		var toy_wheel := _cylinder(room, 0.22, 0.12, Vector3(0.5 + wx, 4.2, -3.8),
			Color(0.22, 0.23, 0.28))
		toy_wheel.rotation.x = PI / 2.0
	# small second bed and a plant
	_solid_box(Vector3(-5.8, 4.35, 1.6), Vector3(2.4, 0.7, 3.8),
		Color(0.55, 0.4, 0.28), room)
	_box(room, Vector3(2.2, 0.35, 3.6), Vector3(-5.8, 4.85, 1.6),
		Color(0.98, 0.97, 0.95))
	_box(room, Vector3(2.25, 0.22, 2.4), Vector3(-5.8, 5.0, 2.1),
		Color(0.95, 0.6, 0.65))
	_cylinder(room, 0.35, 0.6, Vector3(-7.2, 4.3, 2.8), Color(0.8, 0.45, 0.3))
	_sphere(room, 0.65, Vector3(-7.2, 5.2, 2.8), Color(0.4, 0.75, 0.45))
	# second-floor ceiling with beams and a hanging lamp
	_solid_box(Vector3(0, 8.1, 0), Vector3(16, 0.2, 12),
		Color(0.97, 0.94, 0.88), room)
	for bx in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		_box(room, Vector3(0.35, 0.25, 12), Vector3(bx, 7.9, 0),
			Color(0.72, 0.55, 0.38))
	_cylinder(room, 0.05, 0.7, Vector3(-1, 7.65, -1),
		Color(0.4, 0.42, 0.48))
	_sphere(room, 0.42, Vector3(-1, 7.15, -1), Color(1.0, 0.92, 0.65),
		Vector3.ONE, true)
	room.visible = false



func _build_white_blue_train() -> Dictionary:
	# both ordinary trains are the same white and blue six-car train,
	# with a visible interior you can walk through; toilets in cars 1 and 4
	var cars: Array[Node3D] = []
	var doors: Array[Node3D] = []
	var cocks: Array[Node3D] = []
	var toilet_doors: Array[Node3D] = []
	var body := Color(0.96, 0.97, 0.98)
	var glass := Color(0.55, 0.8, 0.98, 0.35)
	for i in 6:
		var car := Node3D.new()
		add_child(car)
		# floor, roof and underframe
		_box(car, Vector3(2.8, 0.2, 5.2), Vector3(0, 1.0, 0),
			Color(0.55, 0.58, 0.65))
		_box(car, Vector3(2.6, 0.3, 5.0), Vector3(0, 3.45, 0),
			Color(0.75, 0.78, 0.84))
		_box(car, Vector3(2.5, 0.5, 4.6), Vector3(0, 0.65, 0),
			Color(0.3, 0.32, 0.38))
		# side walls: lower panel with blue stripe, window band, upper panel
		for side in [-1.38, 1.38]:
			_box(car, Vector3(0.08, 0.85, 5.2), Vector3(side, 1.52, 0), body)
			_box(car, Vector3(0.1, 0.4, 5.24), Vector3(side, 1.3, 0),
				Color(0.25, 0.6, 0.9))
			_box(car, Vector3(0.08, 0.45, 5.2), Vector3(side, 3.08, 0), body)
			for wz in [-1.9, -0.65, 0.65, 1.9]:
				_box(car, Vector3(0.05, 0.85, 0.95), Vector3(side, 2.45, wz),
					glass, true)
			for pz in [-2.55, -1.28, 0.0, 1.28, 2.55]:
				_box(car, Vector3(0.09, 0.9, 0.22), Vector3(side, 2.45, pz), body)
		# end walls with a gangway opening so you can see/walk through all 6 cars
		for ez in [-2.58, 2.58]:
			_box(car, Vector3(0.85, 2.2, 0.08), Vector3(-0.98, 2.2, ez), body)
			_box(car, Vector3(0.85, 2.2, 0.08), Vector3(0.98, 2.2, ez), body)
			_box(car, Vector3(1.15, 0.35, 0.08), Vector3(0, 3.12, ez), body)
		# long bench seats along both sides and hanging straps
		for side in [-1.02, 1.02]:
			_box(car, Vector3(0.62, 0.18, 4.4), Vector3(side, 1.55, 0),
				Color(0.35, 0.55, 0.85))
			_box(car, Vector3(0.14, 0.75, 4.4), Vector3(side * 1.28, 1.95, 0),
				Color(0.3, 0.5, 0.8))
		for sz in [-1.8, -0.6, 0.6, 1.8]:
			_cylinder(car, 0.03, 0.45, Vector3(0, 3.05, sz), Color(0.4, 0.42, 0.48))
			_sphere(car, 0.11, Vector3(0, 2.78, sz), Color(0.95, 0.8, 0.3),
				Vector3.ONE, true)
		# メリークリスマス号: red/green stripes, garland lights, wreath
		for side in [-1.42, 1.42]:
			_box(car, Vector3(0.06, 0.28, 5.24), Vector3(side, 1.02, 0),
				Color(0.85, 0.25, 0.3))
			_box(car, Vector3(0.06, 0.22, 5.24), Vector3(side, 3.28, 0),
				Color(0.25, 0.6, 0.35))
			for gz in range(-4, 5):
				_sphere(car, 0.11, Vector3(side, 3.05 - absf(gz) * 0.05,
					gz * 0.58),
					[Color(1.0, 0.35, 0.35), Color(1.0, 0.85, 0.35),
					Color(0.45, 0.9, 0.55), Color(0.5, 0.75, 1.0)][abs(gz) % 4],
					Vector3.ONE, true)
		_sign("🎄 メリークリスマス号", Vector3(-1.55, 2.45, 0),
			Color(0.85, 0.3, 0.3), car, 0.5)
		_sign("%d号車" % (i + 1), Vector3(0, 3.95, 0),
			Color(0.25, 0.5, 0.85), car, 0.55)
		_sign("%d号車" % (i + 1), Vector3(0, 3.05, 0),
			Color(0.25, 0.5, 0.85), car, 0.4)
		# toilet cubicle in cars 1 and 4 (east side, south end of the car)
		if i == 0 or i == 3:
			_box(car, Vector3(1.15, 2.1, 0.08), Vector3(0.82, 2.15, 1.15),
				Color(0.9, 0.93, 0.96))
			_box(car, Vector3(0.08, 2.1, 1.35), Vector3(0.26, 2.15, 1.85),
				Color(0.9, 0.93, 0.96))
			# toilet bowl, tank and sink inside
			_cylinder(car, 0.3, 0.45, Vector3(0.85, 1.32, 2.15),
				Color(0.97, 0.98, 1.0))
			_box(car, Vector3(0.62, 0.12, 0.62), Vector3(0.85, 1.58, 2.15),
				Color(0.97, 0.98, 1.0))
			_box(car, Vector3(0.7, 0.7, 0.25), Vector3(0.85, 1.9, 2.45),
				Color(0.93, 0.95, 0.97))
			_box(car, Vector3(0.55, 0.15, 0.45), Vector3(0.55, 1.75, 1.45),
				Color(0.93, 0.95, 0.97))
			var tdoor := Node3D.new()
			tdoor.position = Vector3(0.26, 1.1, 1.2)
			car.add_child(tdoor)
			_box(tdoor, Vector3(0.06, 2.0, 1.25), Vector3(0, 1.0, 0.62),
				Color(0.45, 0.7, 0.9))
			_sign("🚻", Vector3(0, 2.25, 0.62), Color(0.2, 0.45, 0.85), tdoor, 0.6)
			toilet_doors.append(tdoor)
			_sign("トイレ", Vector3(0.8, 3.0, 1.8), Color(0.2, 0.45, 0.85),
				car, 0.5)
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
				glass, true)
			_box(door, Vector3(0.08, 0.8, 0.45), Vector3(0, 0.35, 0.33),
				glass, true)
			door.set_meta("closed_z", dz)
			doors.append(door)
		# emergency door cock beside the doors, inside the car
		_box(car, Vector3(0.1, 0.62, 0.5), Vector3(-1.3, 2.05, 0),
			Color(0.9, 0.25, 0.2))
		var cock := Node3D.new()
		cock.position = Vector3(-1.22, 2.28, 0)
		car.add_child(cock)
		_cylinder(cock, 0.045, 0.42, Vector3(0, -0.2, 0),
			Color(0.85, 0.2, 0.15))
		_sphere(cock, 0.09, Vector3(0, -0.42, 0), Color(0.9, 0.25, 0.2))
		cocks.append(cock)
		_sign("非常用ドアコック", Vector3(-1.24, 2.62, 0),
			Color(0.85, 0.2, 0.15), car, 0.34)
		if i == 0 or i == 5:
			var end_z := -2.62 if i == 0 else 2.62
			_box(car, Vector3(2.2, 1.0, 0.08), Vector3(0, 2.5, end_z),
				Color(0.35, 0.55, 0.75, 0.5), true)
			for hx in [-0.85, 0.85]:
				_sphere(car, 0.17, Vector3(hx, 1.45, end_z),
					Color(1.0, 0.95, 0.75), Vector3.ONE, true)
			# Christmas wreath and headmark on both ends
			for wi in 10:
				var wa := wi * TAU / 10.0
				_sphere(car, 0.16, Vector3(cos(wa) * 0.55,
					2.05 + sin(wa) * 0.55, end_z * 1.02),
					Color(0.25, 0.6, 0.35), Vector3.ONE, true)
			_sphere(car, 0.18, Vector3(0, 2.05, end_z * 1.03),
				Color(0.9, 0.3, 0.3), Vector3.ONE, true)
			_sign("🎄 メリークリスマス号", Vector3(0, 3.55, end_z * 1.02),
				Color(0.85, 0.3, 0.3), car, 0.55)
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
		cars.append(car)
	return {"cars": cars, "doors": doors, "toilet_doors": toilet_doors,
		"cocks": cocks}

func _build_railway() -> void:
	# the whole line runs on a concrete viaduct 6m up: deck, pillars,
	# track and overhead wire from ゆうえんち駅 to the depot
	_solid_box(Vector3(8, RAIL_ELEV - 0.2, 1033.5), Vector3(5.2, 0.4, 1943),
		Color(0.74, 0.74, 0.72))
	for gx in [5.55, 10.45]:
		_box(self, Vector3(0.3, 1.0, 1943), Vector3(gx, RAIL_ELEV - 0.5, 1033.5),
			Color(0.66, 0.66, 0.64))
	for i in 81:
		var pz := 70.0 + i * 24.0
		if absf(pz - 124.0) < 9.0 or pz > 1922.0:
			continue  # keep the road under the viaduct and the town clear
		for px in [5.9, 10.1]:
			_cylinder(self, 0.45, RAIL_ELEV - 0.4,
				Vector3(px, (RAIL_ELEV - 0.4) / 2.0, pz), Color(0.72, 0.72, 0.7))
		_box(self, Vector3(5.6, 0.5, 0.8), Vector3(8, RAIL_ELEV - 0.65, pz),
			Color(0.7, 0.7, 0.68))
	_box(self, Vector3(4.2, 0.16, 1943), Vector3(8, RAIL_ELEV + 0.08, 1033.5),
		Color(0.62, 0.6, 0.58))
	for i in 972:
		_box(self, Vector3(2.6, 0.12, 0.5), Vector3(8, RAIL_ELEV + 0.18, 62 + i * 2.0),
			Color(0.5, 0.38, 0.26))
	for rx in [7.25, 8.75]:
		_box(self, Vector3(0.14, 0.16, 1943), Vector3(rx, RAIL_ELEV + 0.3, 1033.5),
			Color(0.72, 0.74, 0.8))
	# overhead wire poles standing on the viaduct
	for i in 159:
		var pz := 66.0 + i * 12.0
		if pz > 1956.0:
			continue  # no poles in the depot throat or inside the shed
		_cylinder(self, 0.11, 6.2, Vector3(11.2, RAIL_ELEV + 3.1, pz), Color(0.45, 0.48, 0.55))
		_box(self, Vector3(3.6, 0.14, 0.14), Vector3(9.5, RAIL_ELEV + 5.9, pz),
			Color(0.45, 0.48, 0.55))
	_box(self, Vector3(0.06, 0.06, 1943), Vector3(8, RAIL_ELEV + 5.75, 1033.5), Color(0.3, 0.32, 0.38))
	_ground_sign("高架線路", Vector3(11, 0, 72),
		Color(0.25, 0.42, 0.7), 0.62)
	_build_level_crossing()
	# long walking path to the far-away town (about 5 minutes on foot)
	_box(self, Vector3(5, 0.08, 1890), Vector3(0, 0.04, 1005),
		Color(0.92, 0.82, 0.62))
	for i in 10:
		var sign_z := 160.0 + i * 200.0
		_ground_sign("まちまで あと%dm" % int(1946 - sign_z),
			Vector3(-7.5, 0, sign_z), Color(0.2, 0.4, 0.75), 0.62)
		_tree(Vector3(-6, 0, sign_z + 40.0), 1.2)
		_tree(Vector3(14, 0, sign_z + 110.0), 1.2)
	_build_station(80.0, "ゆうえんち駅", Color(0.9, 0.4, 0.4))
	_build_station(1004.0, "こうえん駅", Color(0.3, 0.7, 0.4))
	_build_station(1946.0, "まち駅", Color(0.3, 0.55, 0.85))
	_build_big_plaza()
	_build_train_depot()
	_build_town()
	_build_vehicles()
	_build_highway()
	_build_nishimachi_tunnel()
	_build_parking()
	_build_friends()
	_build_traffic_signal()
	_build_yuuenchi_interchange()
	_build_bus()
	_build_parking_garage()
	_build_bus_stops()
	_build_bus_road_route()
	_build_parking_ramps()
	_build_front_parking()
	_build_new_towns()
	_build_fire_stations()
	_build_model_shop()
	_build_muse_holiday()
	_build_nishi_line()
	_build_route_bus()
	_build_bus_inspection()
	_build_nishimachi_line()
	_build_airports_and_north_park()
	_build_shinkansen()
	_build_bbq()
	_seed_town_visitors()
	# path from the gate to the park station concourse and platform steps
	_box(self, Vector3(10, 0.08, 6), Vector3(-1, 0.04, 65), Color(0.92, 0.82, 0.62))
	# various signs beyond the entrance, all on poles from the ground
	_ground_sign("🚏 バス停", Vector3(6.8, 0, 60),
		Color(0.15, 0.45, 0.9), 0.7)
	_ground_sign("⚠️ 横断歩道", Vector3(-6.2, 0, 70),
		Color(0.15, 0.15, 0.15), 0.62, Color(0.98, 0.8, 0.2))
	_ground_sign("🅿️ 駐車場", Vector3(6.5, 0, 76),
		Color(1, 1, 1), 0.7, Color(0.2, 0.45, 0.85))
	_ground_sign("🚉 ゆうえんち駅", Vector3(-6.8, 0, 76),
		Color(0.85, 0.3, 0.25), 0.62)
	_ground_sign("徐行", Vector3(6.2, 0, 90),
		Color(0.15, 0.15, 0.15), 0.7, Color(0.98, 0.8, 0.2))
	_ground_sign("止まれ", Vector3(-6.2, 0, 90),
		Color(1, 1, 1), 0.7, Color(0.85, 0.2, 0.2))
	_ground_sign("⚠️ 子ども注意", Vector3(-6.5, 0, 96),
		Color(0.15, 0.15, 0.15), 0.62, Color(0.98, 0.8, 0.2))
	_ground_sign("歩いて5分の町", Vector3(6.8, 0, 96),
		Color(1, 1, 1), 0.62, Color(0.25, 0.6, 0.35))
	# clear paved walkway west of the ramps/escalator to the station
	# entrance, so the stairs and slope do not block the way in
	_box(self, Vector3(3.4, 0.08, 26), Vector3(-14.2, 0.04, 70),
		Color(0.92, 0.82, 0.62))
	_box(self, Vector3(7, 0.08, 3.4), Vector3(-11, 0.04, 80),
		Color(0.92, 0.82, 0.62))
	_ground_sign("駅の入口はこっち", Vector3(-9.6, 0, 60),
		Color(0.85, 0.3, 0.25), 0.58)
	# six-car ordinary train, white with a blue stripe
	var ordinary_train := _build_white_blue_train()
	_rail_cars.append_array(ordinary_train["cars"])
	_rail_doors.append_array(ordinary_train["doors"])
	_rail_cocks.append_array(ordinary_train["cocks"])
	_rail_toilet_doors.append_array(ordinary_train["toilet_doors"])
	_place_rail_cars(0.0)


func _build_crossover_panel() -> void:
	# route indicator lights: green dots along the route that is set
	for i in 9:
		var t := float(i) / 8.0
		var straight := _sphere(self, 0.17,
			Vector3(8, RAIL_ELEV + 0.62, lerpf(1958.0, 1972.0, t)),
			Color(0.35, 0.95, 0.45), Vector3.ONE, true)
		_crossover_straight_lights.append(straight)
		var diagonal := _sphere(self, 0.17,
			Vector3(lerpf(16.0, 8.0, t), RAIL_ELEV + 0.62, lerpf(1972.0, 1958.0, t)),
			Color(1.0, 0.75, 0.25), Vector3.ONE, true)
		_crossover_diagonal_lights.append(diagonal)
	# control cabinet on the south end of the machi platform,
	# screen facing waiting passengers, overlooking the crossover
	_box(self, Vector3(3.2, 0.08, 3.6),
		CROSSOVER_PANEL_POS + Vector3(-0.4, 0.04, 0),
		Color(0.78, 0.78, 0.75))
	_solid_box(CROSSOVER_PANEL_POS + Vector3(0, 1.05, 0),
		Vector3(0.7, 2.1, 2.4), Color(0.22, 0.32, 0.48))
	_box(self, Vector3(0.08, 1.25, 1.55),
		CROSSOVER_PANEL_POS + Vector3(-0.47, 1.45, -0.32),
		Color(0.75, 0.95, 1.0), true)
	_crossover_screen = _sign("", CROSSOVER_PANEL_POS
		+ Vector3(-0.63, 1.45, -0.32), Color(0.08, 0.22, 0.42), null, 0.32)
	# lever beside the screen; it swings toward the set route
	_crossover_lever = Node3D.new()
	_crossover_lever.position = CROSSOVER_PANEL_POS + Vector3(-0.42, 0.72, 0.82)
	add_child(_crossover_lever)
	_box(_crossover_lever, Vector3(0.12, 0.85, 0.12), Vector3(0, 0.35, 0),
		Color(0.35, 0.38, 0.44))
	_sphere(_crossover_lever, 0.19, Vector3(0, 0.85, 0),
		Color(0.92, 0.25, 0.2), Vector3.ONE, true)
	_sign("スイッチ", CROSSOVER_PANEL_POS + Vector3(-0.55, 0.32, 0.82),
		Color(0.2, 0.42, 0.72), null, 0.42)
	_update_crossover_panel()


func _crossover_route_text() -> String:
	return "側線↔本線（渡り）" if _crossover_route == "crossover" \
		else "本線まっすぐ"


func _update_crossover_panel() -> void:
	if _crossover_screen != null:
		_crossover_screen.text = "両渡りポイント\n現在：%s\n%s" % [
			_crossover_route_text(),
			"🚦 電車接近中・ロック" if _crossover_locked
			else "E/Y スイッチ切り替え"]
	if _crossover_lever != null:
		_crossover_lever.rotation.x = 0.55 \
			if _crossover_route == "crossover" else -0.55
	var lamp_color := Color(1.0, 0.75, 0.25) \
		if _crossover_route == "crossover" else Color(0.4, 0.9, 0.45)
	for lamp in _crossover_lamps:
		lamp.material_override = _mat(lamp_color, true)
	for light in _crossover_straight_lights:
		light.visible = _crossover_route == "straight"
	for light in _crossover_diagonal_lights:
		light.visible = _crossover_route == "crossover"


func _set_crossover_route(route: String, announce := false) -> void:
	if _crossover_route == route:
		return
	_crossover_route = route
	_update_crossover_panel()
	_play_sfx("chime", -8.0)
	if announce:
		_show_prompt("🔀 ポイント切り替え：%s" % _crossover_route_text(), 4.0)


func _toggle_crossover_switch() -> bool:
	if _state != "play":
		return false
	var p := _player.global_position
	if p.distance_to(CROSSOVER_PANEL_POS + Vector3(0, 1.0, 0)) > 2.3:
		return false
	if _crossover_locked:
		_show_prompt("🚦 電車が近づいているので切り替えできません（ロック中）", 3.5)
		return true
	_set_crossover_route("straight" if _crossover_route == "crossover"
		else "crossover", true)
	return true


func _update_crossover() -> void:
	# interlocking: a train moving through the depot throat locks the
	# points and sets the route it needs
	var required := ""
	if _limited_speed > 0.05 and _limited_s < 48.0:
		required = "crossover"
	elif _rail_speed > 0.05 and _rail_center_z > 1938.0 \
			and (_rail_to_depot or _rail_from_depot or _rail_in_depot):
		required = "straight"
	var locked := required != ""
	if locked != _crossover_locked:
		_crossover_locked = locked
		_update_crossover_panel()
	if required != "" and _crossover_route != required:
		var near_panel := _player != null and _player.global_position \
			.distance_to(CROSSOVER_PANEL_POS) < 20.0
		_set_crossover_route(required, near_panel)


func _build_train_depot() -> void:
	# train depot south of まち駅: the elevated main line and a siding
	# at x=16 run into a tall shed, joined in front of it by a double
	# crossover, all on the viaduct deck
	_solid_box(Vector3(16, RAIL_ELEV - 0.2, 1978), Vector3(5.2, 0.4, 54),
		Color(0.74, 0.74, 0.72))
	_solid_box(Vector3(12, RAIL_ELEV - 0.2, 1965), Vector3(13.2, 0.4, 20),
		Color(0.74, 0.74, 0.72))
	for px in [6.0, 18.0]:
		_cylinder(self, 0.5, RAIL_ELEV - 0.4,
			Vector3(px, (RAIL_ELEV - 0.4) / 2.0, 1957), Color(0.72, 0.72, 0.7))
	_box(self, Vector3(13.2, 0.5, 0.8), Vector3(12, RAIL_ELEV - 0.65, 1957),
		Color(0.7, 0.7, 0.68))
	# walkway from the まち駅 platform into the depot, and platforms
	# beside both depot tracks at train-floor height
	_solid_box(Vector3(3.85, RAIL_ELEV + 0.45, 1968.5), Vector3(3.7, 0.9, 9),
		Color(0.82, 0.8, 0.76))
	_solid_box(Vector3(3.85, RAIL_ELEV + 0.45, 1989), Vector3(3.7, 0.9, 32),
		Color(0.82, 0.8, 0.76))
	_solid_box(Vector3(12, RAIL_ELEV + 0.45, 1989), Vector3(2.8, 0.9, 32),
		Color(0.82, 0.8, 0.76))
	_box(self, Vector3(4.2, 0.16, 44), Vector3(16, RAIL_ELEV + 0.08, 1973), Color(0.62, 0.6, 0.58))
	for i in 22:
		_box(self, Vector3(2.6, 0.12, 0.5), Vector3(16, RAIL_ELEV + 0.18, 1953 + i * 2.0),
			Color(0.5, 0.38, 0.26))
	for rx in [15.25, 16.75]:
		_box(self, Vector3(0.14, 0.16, 44), Vector3(rx, RAIL_ELEV + 0.3, 1973),
			Color(0.72, 0.74, 0.8))
	# double crossover (両渡りポイント / scissors crossing) in front of
	# the depot: two diagonal tracks cross in an X between the main line
	# (x=8) and the siding (x=16), from z=158 to z=172, so a train can
	# cross between the tracks in either direction
	_box(self, Vector3(11.8, 0.12, 15.5), Vector3(12, RAIL_ELEV + 0.06, 1965),
		Color(0.62, 0.6, 0.58))
	# darker diagonal track beds so the X reads clearly from the ground,
	# not only from above
	for s in [1.0, -1.0]:
		var bed := _box(self, Vector3(3.4, 0.1, 17.4),
			Vector3(12, RAIL_ELEV + 0.15, 1965), Color(0.48, 0.46, 0.44))
		bed.rotation.y = atan2(s * 8.0, 14.0)
	# long switch timbers spanning both tracks under the crossover
	for i in 9:
		_box(self, Vector3(11.4, 0.12, 0.55),
			Vector3(12, RAIL_ELEV + 0.24, 1958.5 + i * 1.625), Color(0.45, 0.34, 0.23))
	for s in [1.0, -1.0]:
		var dir := Vector2(s * 8.0, 14.0).normalized()
		var perp := Vector2(dir.y, -dir.x)
		for offset in [-0.75, 0.75]:
			var c: Vector2 = Vector2(12, 1965) + perp * float(offset)
			var rail := _box(self, Vector3(0.18, 0.18, 17.0),
				Vector3(c.x, RAIL_ELEV + 0.34, c.y), Color(0.78, 0.8, 0.86))
			rail.rotation.y = atan2(dir.x, dir.y)
	# point machines beside the four turnout ends, each with a lamp
	for mp in [Vector3(10.9, RAIL_ELEV, 1956.6), Vector3(18.45, RAIL_ELEV, 1960.6),
			Vector3(6.3, RAIL_ELEV, 1969.8), Vector3(18.45, RAIL_ELEV, 1969.8)]:
		_solid_box(mp + Vector3(0, 0.32, 0), Vector3(0.7, 0.64, 0.9),
			Color(0.35, 0.38, 0.44))
		_box(self, Vector3(0.74, 0.14, 0.94), mp + Vector3(0, 0.7, 0),
			Color(0.95, 0.75, 0.25))
		_cylinder(self, 0.05, 0.7, mp + Vector3(0, 1.05, 0),
			Color(0.4, 0.42, 0.48))
		var point_lamp := _sphere(self, 0.14, mp + Vector3(0, 1.48, 0),
			Color(0.4, 0.9, 0.45), Vector3.ONE, true)
		_crossover_lamps.append(point_lamp)
	_sign("両渡りポイント", Vector3(19.8, RAIL_ELEV + 2.4, 1965), Color(0.3, 0.5, 0.75),
		null, 0.7)
	_build_crossover_panel()
	# buffer stop at the north end of the siding stub
	_solid_box(Vector3(16, RAIL_ELEV + 0.7, 1951.5), Vector3(2.6, 1.4, 0.5),
		Color(0.85, 0.35, 0.3))
	_box(self, Vector3(2.2, 0.35, 0.2), Vector3(16, RAIL_ELEV + 1.15, 1951.85),
		Color(0.98, 0.9, 0.4))
	# shed: walls with two big openings on the north side for the tracks
	var wall := Color(0.82, 0.85, 0.88)
	var trim := Color(0.3, 0.5, 0.75)
	_solid_box(Vector3(12, 6.0, 2005), Vector3(20, 12.0, 0.4), wall)
	_solid_box(Vector3(2, 6.0, 1989), Vector3(0.4, 12.0, 32), wall)
	_solid_box(Vector3(22, 6.0, 1989), Vector3(0.4, 12.0, 32), wall)
	for seg in [[3.5, 3.0], [10.6, 1.6], [13.4, 1.6], [20.5, 3.0]]:
		_solid_box(Vector3(seg[0], 6.0, 1973), Vector3(seg[1], 12.0, 0.4), wall)
	_box(self, Vector3(4.6, 1.4, 0.4), Vector3(8, RAIL_ELEV + 5.3, 1973), wall)
	_box(self, Vector3(4.6, 1.4, 0.4), Vector3(16, RAIL_ELEV + 5.3, 1973), wall)
	_box(self, Vector3(21.5, 0.4, 33.5), Vector3(12, RAIL_ELEV + 6.2, 1989), trim)
	_sign("🚃 車庫", Vector3(12, RAIL_ELEV + 7.3, 1972.6), trim, null, 1.1)
	_sign("ゆうえんち線 車両基地", Vector3(12, RAIL_ELEV + 4.9, 1972.6), Color(0.35, 0.45, 0.6), null, 0.55)
	# buffer stops at the end of both tracks
	for bx in [8.0, 16.0]:
		_solid_box(Vector3(bx, RAIL_ELEV + 0.7, 2003.5), Vector3(2.6, 1.4, 0.5),
			Color(0.85, 0.35, 0.3))
		_box(self, Vector3(2.2, 0.35, 0.2), Vector3(bx, RAIL_ELEV + 1.15, 2003.2), Color(0.98, 0.9, 0.4))
	# second ordinary train on the siding: the same white and blue
	# six-car train as the first. It alternates duties with the first
	# train (see _update_limited).
	var limited_train := _build_white_blue_train()
	_limited_cars.append_array(limited_train["cars"])
	_limited_doors.append_array(limited_train["doors"])
	_limited_cocks.append_array(limited_train["cocks"])
	_limited_toilet_doors.append_array(limited_train["toilet_doors"])
	_place_limited_cars()
	# inspection platform, tool shelves and a wash brush gantry
	_solid_box(Vector3(19.6, RAIL_ELEV + 0.45, 1985), Vector3(1.6, 0.9, 18), Color(0.7, 0.72, 0.75))
	_sign("点検台", Vector3(19.6, RAIL_ELEV + 1.7, 1977), Color(0.4, 0.5, 0.6), null, 0.5)
	for i in 3:
		_solid_box(Vector3(3.2, 0.9, 1979 + i * 5.0), Vector3(1.2, 1.8, 3.6),
			Color(0.55, 0.6, 0.68))
		for j in 4:
			_box(self, Vector3(0.5, 0.45, 0.5),
				Vector3(3.9, 0.55 + j * 0.45, 1978 + i * 5.0 + (j % 2) * 1.4),
				[Color(0.9, 0.45, 0.4), Color(0.4, 0.65, 0.9),
				Color(0.5, 0.8, 0.5), Color(0.95, 0.8, 0.35)][j])
	_sign("部品棚", Vector3(3.2, 2.4, 1984), Color(0.4, 0.5, 0.6), null, 0.5)
	for gx in [13.9, 18.1]:
		_cylinder(self, 0.14, 5.2, Vector3(gx, RAIL_ELEV + 2.6, 1975.5), Color(0.4, 0.65, 0.85))
		_cylinder(self, 0.32, 3.6, Vector3(gx, RAIL_ELEV + 1.9, 1975.5), Color(0.45, 0.8, 0.95))
	_box(self, Vector3(4.6, 0.3, 0.3), Vector3(16, RAIL_ELEV + 5.2, 1975.5), Color(0.4, 0.65, 0.85))
	_sign("洗車", Vector3(16, RAIL_ELEV + 5.9, 1975.5), Color(0.3, 0.6, 0.85), null, 0.55)
	# path from the town street to the depot entrance
	_box(self, Vector3(4, 0.08, 10), Vector3(12, 0.04, 1968), Color(0.92, 0.82, 0.62))
	_sign("車庫 →", Vector3(12, 3.0, 1965), Color(0.3, 0.5, 0.75))


	# overnight general-inspection crew for the second ordinary train:
	# hidden by day, they appear after the 24:00 closing
	_inspection_sign = _sign("全般検査", Vector3(16, RAIL_ELEV + 5.6, 1976),
		Color(0.85, 0.45, 0.15), null, 0.7)
	for lx in [13.2, 18.8]:
		for lz in [1979.0, 1990.0]:
			_cylinder(self, 0.07, 3.4, Vector3(lx, RAIL_ELEV + 1.7, lz), Color(0.4, 0.42, 0.48))
			var lamp := _sphere(self, 0.22, Vector3(lx, RAIL_ELEV + 3.5, lz),
				Color(0.55, 0.55, 0.5), Vector3.ONE, true)
			_inspection_lights.append(lamp)
	var crew_spots := [Vector3(13.8, RAIL_ELEV, 1977.6),
		Vector3(18.4, RAIL_ELEV, 1986), Vector3(13.8, RAIL_ELEV, 1994.4)]
	for i in crew_spots.size():
		var parts := _build_character(self, Color(0.25, 0.4, 0.75),
			Color(0.3, 0.32, 0.38), false)
		var root: Node3D = parts["root"]
		root.position = crew_spots[i]
		root.rotation.y = PI / 2.0 if i != 1 else -PI / 2.0
		# helmet and a wrench
		_sphere(root, 0.36, Vector3(0, 1.98, 0), Color(0.98, 0.8, 0.25),
			Vector3(1, 0.62, 1))
		_box(root, Vector3(0.09, 0.55, 0.09), Vector3(0.55, 0.75, 0.3),
			Color(0.6, 0.62, 0.68))
		root.visible = false
		_inspection_crew.append({"root": root, "arm_l": parts["arm_l"],
			"arm_r": parts["arm_r"], "leg_l": parts["leg_l"],
			"leg_r": parts["leg_r"], "phase": float(i) * 2.1,
			"base_z": crew_spots[i].z})


func _build_level_crossing() -> void:
	# the road now passes under the viaduct; no barriers needed
	var cz := 124.0
	_box(self, Vector3(48, 0.08, 6), Vector3(4, 0.04, cz), Color(0.55, 0.56, 0.6))
	_box(self, Vector3(3.4, 0.08, 76), Vector3(-18.5, 0.04, 102),
		Color(0.92, 0.82, 0.62))
	_box(self, Vector3(5, 0.08, 42), Vector3(24, 0.04, 1936), Color(0.55, 0.56, 0.6))
	for mx in [-14.0, -8.0, -2.0, 16.0, 21.0]:
		_box(self, Vector3(2.6, 0.03, 0.28), Vector3(mx, 0.1, cz),
			Color(0.97, 0.97, 0.95))
	_sign("高架下", Vector3(-2, 3.6, cz - 4.2), Color(0.35, 0.5, 0.75))
	_sign("高架下", Vector3(18, 3.6, cz + 4.2), Color(0.35, 0.5, 0.75))
	_build_emergency_button(Vector3(-1.5, 0, cz - 4.6), "高架下")
	_build_emergency_button(Vector3(17.5, 0, cz + 4.6), "高架下")


func _update_level_crossing(_delta: float) -> void:
	# no level crossing any more: trains pass overhead on the viaduct
	_crossing_active = false


func _limited_town_s() -> float:
	# depot siding (14m) + diagonal crossover + main line to まち駅 (12m)
	return 14.0 + sqrt(8.0 * 8.0 + 14.0 * 14.0) + 12.0


func _limited_kouen_s() -> float:
	# まち駅 -> こうえん駅 is another 42m of main line
	return _limited_town_s() + 942.0


func _limited_route_length() -> float:
	# depot -> まち駅 -> ゆうえんち駅 (another 66m of main line)
	return _limited_town_s() + 1866.0


func _limited_route_frame(s: float) -> Dictionary:
	# position / heading along depot -> ゆうえんち駅; s outside the route
	# extends the siding southwards and the main line northwards, so the
	# end cars stay on their tracks while the centre is at a terminus
	var diagonal := sqrt(8.0 * 8.0 + 14.0 * 14.0)
	if s <= 14.0:
		return {"pos": Vector2(16.0, 1986.0 - s), "yaw": 0.0,
			"tangent": Vector2(0.0, -1.0)}
	if s <= 14.0 + diagonal:
		var t := (s - 14.0) / diagonal
		return {"pos": Vector2(16.0, 1972.0).lerp(Vector2(8.0, 1958.0), t),
			"yaw": atan2(8.0, 14.0),
			"tangent": Vector2(-8.0, -14.0).normalized()}
	return {"pos": Vector2(8.0, 1958.0 - (s - 14.0 - diagonal)), "yaw": 0.0,
		"tangent": Vector2(0.0, -1.0)}


func _limited_blocks_railway() -> bool:
	# the second train has the line until it is back in the depot
	return _active_train == "limited" or _limited_state != "depot"


func _limited_next_text() -> String:
	if _limited_state != "depot":
		return "運行中"
	if _active_train == "limited":
		return "まもなくまち駅へ出発"
	return "1本目が戻ったら交代して出発"


func _place_limited_cars() -> void:
	for i in _limited_cars.size():
		var offset := 14.0 - float(i) * 5.6
		var frame := _limited_route_frame(_limited_s + offset)
		var pos: Vector2 = frame["pos"]
		_limited_cars[i].position = Vector3(pos.x, RAIL_ELEV + 0.18, pos.y)
		_limited_cars[i].rotation.y = float(frame["yaw"])
	for door in _limited_doors:
		var closed_z := float(door.get_meta("closed_z"))
		door.position.z = closed_z
		door.scale.z = 1.0 - _limited_door_amount * 0.55
	if _state in ["limited", "limited_driver"] and _ride_rider != null:
		var rider_s := _limited_s + _limited_rider_offset
		var frame := _limited_route_frame(rider_s)
		var pos: Vector2 = frame["pos"]
		var tangent: Vector2 = frame["tangent"]
		var side := Vector2(-tangent.y, tangent.x) * _train_walk_x
		_ride_rider.global_position = Vector3(pos.x + side.x, RAIL_ELEV + 1.15, pos.y + side.y)
		var southbound := _limited_dir < 0.0 if _limited_manual \
			else _limited_state in ["to_kouen_south", "to_town_south", "to_depot"]
		_ride_rider.rotation.y = float(frame["yaw"]) \
			+ (0.0 if southbound else PI)
		_player.global_position = _ride_rider.global_position


func _reset_limited() -> void:
	_limited_state = "depot"
	_limited_s = 0.0
	_limited_speed = 0.0
	_limited_timer = 0.0
	_limited_door_amount = 1.0
	_limited_departure_s = 0.0
	_limited_departure_announced = false
	_limited_manual = false
	_limited_dir = 1.0
	_limited_doors_open = true
	_place_limited_cars()


func _limited_start_run(next_state: String, prompt: String) -> void:
	_limited_state = next_state
	_limited_departure_s = _limited_s
	_limited_departure_announced = false
	_play_sfx("chime", -6.0)
	_show_prompt(prompt, 5.0)


func _limited_nearest_stop() -> String:
	if absf(_limited_s) <= 2.5:
		return "depot"
	if absf(_limited_s - _limited_town_s()) <= 2.5:
		return "town"
	if absf(_limited_s - _limited_kouen_s()) <= 2.5:
		return "kouen"
	if absf(_limited_s - _limited_route_length()) <= 2.5:
		return "park"
	return ""


func _limited_driver_destination() -> Dictionary:
	if _limited_dir > 0.0:
		if _limited_s < _limited_town_s() - 0.05:
			return {"name": "まち駅", "s": _limited_town_s()}
		return {"name": "ゆうえんち駅（こうえん駅通過）", "s": _limited_route_length()}
	if _limited_s > _limited_town_s() + 0.05:
		return {"name": "まち駅", "s": _limited_town_s()}
	return {"name": "車庫", "s": 0.0}


func _limited_front_cab_near() -> bool:
	var p := _player.global_position
	match _limited_state:
		"depot":
			return p.z < 1977.5
		"town_north":
			return p.z < 1937.5
		"kouen_north":
			return p.z < 995.5
		"park":
			return p.z > 88.5
		"kouen_south":
			return p.z > 1012.5
		"town_south":
			return p.z > 1954.5
	return false


func _limited_arrive_depot_as_driver() -> void:
	if _limited_state == "depot" and _limited_s <= 0.01:
		return
	_limited_s = 0.0
	_limited_speed = 0.0
	_limited_state = "depot"
	_limited_dir = 1.0
	_play_sfx("chime", -8.0)
	if _closing:
		_active_train = "ordinary"
		_swap_timer = 0.0
		_show_prompt("🚃 車庫に止まりました。E/Yでドアを開けて、Fで降りられます", 6.0)
	else:
		_active_train = "ordinary"
		_swap_timer = 4.0
		_show_prompt("🚃 車庫に止まりました。各駅停車と交代します。E/Yでドアを開けて、Fで降りられます", 6.0)


func _update_limited_manual(delta: float) -> void:
	var door_target := 1.0 if _limited_doors_open else 0.0
	_limited_door_amount = move_toward(_limited_door_amount, door_target,
		delta * 1.4)
	var throttle := _limited_test_input
	if Input.is_physical_key_pressed(KEY_W) \
			or Input.is_physical_key_pressed(KEY_UP):
		throttle += 1.0
	if Input.is_physical_key_pressed(KEY_S) \
			or Input.is_physical_key_pressed(KEY_DOWN):
		throttle -= 1.0
	if not Input.get_connected_joypads().is_empty():
		if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3:
			throttle += 1.0
		if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.3:
			throttle -= 1.0
	if _limited_door_amount > 0.05 or _rail_emergency:
		throttle = minf(throttle, 0.0)
	if throttle > 0.0 and _limited_state == "depot" \
			and (_active_train != "limited" or _swap_timer > 0.0 \
				or not _rail_in_depot or _closing or _closed):
		throttle = 0.0
		if _limited_hold_prompt_timer <= 0.0:
			_limited_hold_prompt_timer = 4.0
			_show_prompt("🚃 各駅停車が線路を使っています。交代まで待ってね", 3.5)
	if throttle > 0.0:
		if _limited_speed <= 0.01:
			_play_sfx("depart", -8.0)
		var max_speed := _quake_speed_cap(5.0 if _limited_s < 36.0 \
			or (_limited_dir < 0.0 and _limited_s < _limited_town_s()) else 40.0)
		_limited_speed = minf(_limited_speed + delta * 3.0, max_speed)
	elif throttle < 0.0:
		var brake := 4.5 if Input.is_physical_key_pressed(KEY_SPACE) else 2.2
		_limited_speed = maxf(_limited_speed - delta * brake, 0.0)
	else:
		_limited_speed = maxf(_limited_speed - delta * 0.25, 0.0)
	_limited_s = clampf(_limited_s + _limited_dir * _limited_speed * delta,
		0.0, _limited_route_length())
	if _limited_dir < 0.0 and _limited_s <= 0.0:
		_limited_arrive_depot_as_driver()
	elif _limited_dir > 0.0 and _limited_s >= _limited_route_length():
		_limited_s = _limited_route_length()
		_limited_speed = 0.0
		_limited_state = "park"
		_limited_dir = -1.0
	elif _limited_speed > 0.01:
		if _limited_dir > 0.0:
			_limited_state = "to_town" if _limited_s < _limited_town_s() \
				else "to_kouen_north" if _limited_s < _limited_kouen_s() else "to_park"
		else:
			_limited_state = "to_kouen_south" if _limited_s > _limited_kouen_s() \
				else "to_town_south" if _limited_s > _limited_town_s() else "to_depot"
	_place_limited_cars()
	var dest := _limited_driver_destination()
	for board in _rail_board_signs:
		board.text = "快速 車庫で停車中" if _limited_state == "depot" \
			else "運転士さんが運転中（%sゆき）" % dest["name"]


func _update_limited(delta: float) -> void:
	if _limited_cock_pulled:
		_limited_speed = maxf(_limited_speed - delta * 6.0, 0.0)
		var cock_move_dir := _limited_dir if _limited_manual else \
			(1.0 if _limited_state in ["to_town", "to_kouen_north", "to_park"]
			else -1.0 if _limited_state in ["to_kouen_south",
				"to_town_south", "to_depot"] else 0.0)
		_limited_s = clampf(_limited_s + cock_move_dir * _limited_speed * delta,
			0.0, _limited_route_length())
		_limited_doors_open = true
		_limited_door_amount = move_toward(_limited_door_amount, 1.0, delta * 1.4)
		_place_limited_cars()
		for board in _rail_board_signs:
			board.text = "⚠️ 非常用ドアコック使用中"
		return
	if _derail_train == "limited":
		_limited_speed = maxf(_limited_speed - delta * 6.0, 0.0)
		_place_limited_cars()
		return
	if _quake_train_suspended():
		# earthquake: brake to a stop wherever the train is and hold it
		# there until the inspector has checked the park and the line
		_limited_speed = maxf(_limited_speed - delta * 9.0, 0.0)  # emergency brake
		var move_dir := _limited_dir if _limited_manual else \
			(1.0 if _limited_state in ["to_town", "to_kouen_north", "to_park"] \
			else -1.0 if _limited_state in ["to_kouen_south", \
				"to_town_south", "to_depot"] else 0.0)
		_limited_s = clampf(_limited_s + move_dir * _limited_speed * delta,
			0.0, _limited_route_length())
		var stopped_at_stop := _limited_speed <= 0.01 \
			and _limited_nearest_stop() != ""
		var door_target := 1.0 if stopped_at_stop else 0.0
		_limited_door_amount = move_toward(_limited_door_amount, door_target,
			delta * 1.4)
		_limited_doors_open = _limited_door_amount > 0.95
		_place_limited_cars()
		for board in _rail_board_signs:
			board.text = "❌ 地震のため運転見合わせ"
		return
	_limited_hold_prompt_timer = maxf(_limited_hold_prompt_timer - delta, 0.0)
	if _active_train == "limited" and _limited_state == "depot" \
			and not _closing and not _closed and not _alternating_paused \
			and not _rail_emergency:
		_swap_timer = maxf(_swap_timer - delta \
			* (0.4 if _quake_train_delayed() else 1.0), 0.0)
	if _limited_manual:
		_update_limited_manual(delta)
		return
	match _limited_state:
		"depot":
			_limited_speed = 0.0
			_limited_door_amount = move_toward(_limited_door_amount, 1.0,
				delta * 1.4)
			if _active_train == "limited" and _swap_timer <= 0.0 \
					and _rail_in_depot and not _closing and not _closed \
					and not _alternating_paused and not _rail_emergency:
				_limited_start_run("to_town",
					"🚃 快速が車庫を出発します。まち駅へ向かいます")
		"town_north", "kouen_north", "park", "kouen_south", "town_south":
			_limited_speed = 0.0
			_limited_door_amount = move_toward(_limited_door_amount, 1.0,
				delta * 1.4)
			if _limited_door_amount > 0.8 and not _rail_emergency:
				_limited_timer -= delta \
					* (0.45 if _quake_train_delayed() else 0.65 if _weather in ["heavy", "thunder", "disaster"] else 0.85 if _weather == "rain" else 1.0)
			if _closing:
				_limited_timer = minf(_limited_timer, 0.5)
			if _limited_timer <= 0.0 and not _rail_emergency:
				if _limited_state == "park" and _first_train_limited:
					_first_train_limited = false
					_limited_start_run("to_town_south",
						"🚃 始発の快速がゆうえんち駅を出発し、こうえん駅を通過してまち駅へ向かいます")
				elif _limited_state == "town_north" and not _closing:
					_limited_start_run("to_park",
						"🚃 快速がまち駅を出発し、こうえん駅を通過してゆうえんち駅へ向かいます")
				elif _limited_state == "kouen_north" and not _closing:
					_limited_start_run("to_park",
						"🚃 快速がこうえん駅を出発し、ゆうえんち駅へ向かいます")
				elif _limited_state == "park":
					_limited_start_run("to_town_south",
						"🚃 快速がゆうえんち駅を出発し、こうえん駅を通過してまち駅へ向かいます")
				elif _limited_state in ["kouen_north", "kouen_south"]:
					_limited_start_run("to_town_south",
						"🚃 快速がこうえん駅を出発し、まち駅へ向かいます")
				else:
					_limited_start_run("to_depot",
						"🚃 快速がまち駅を出発し、車庫へ戻ります")
		"to_town", "to_kouen_north", "to_park", "to_kouen_south", "to_town_south", "to_depot":
			var target_s := 0.0
			var zone_max := 9.0
			match _limited_state:
				"to_town":
					target_s = _limited_town_s()
					zone_max = 4.2 if _limited_s < 36.0 else 11.0
				"to_kouen_north":
					target_s = _limited_kouen_s()
					zone_max = 40.0
				"to_park":
					target_s = _limited_route_length()
					zone_max = 40.0
				"to_kouen_south":
					target_s = _limited_kouen_s()
					zone_max = 40.0
				"to_town_south":
					target_s = _limited_town_s()
					zone_max = 40.0
				"to_depot":
					target_s = 0.0
					zone_max = 4.2 if _limited_s < 36.0 else 9.0
			if _limited_door_amount > 0.0 \
					and absf(_limited_s - _limited_departure_s) < 0.01:
				_limited_door_amount = move_toward(_limited_door_amount,
					0.0, delta * 1.4)
				if _limited_door_amount <= 0.0 \
						and not _limited_departure_announced:
					_limited_departure_announced = true
					_play_sfx("depart", -6.0)
			else:
				var remaining := absf(target_s - _limited_s)
				var direction := signf(target_s - _limited_s)
				var capped_zone := _quake_speed_cap(zone_max)
				var target := 0.0 if _rail_emergency else \
					minf(capped_zone, clampf(remaining * 0.55, 0.8, capped_zone))
				var rate := 6.0 if _rail_emergency else \
					(2.0 if _limited_speed < target else 3.5)
				_limited_speed = move_toward(_limited_speed, target,
					delta * rate)
				if remaining <= _limited_speed * delta + 0.01:
					_limited_s = target_s
					_limited_speed = 0.0
					_limited_timer = (12.0 if _limited_state in \
						["to_kouen_north", "to_kouen_south"] else 8.0) \
						+ (6.0 if _quake_train_delayed() else 0.0)
					_play_sfx("chime", -6.0)
					match _limited_state:
						"to_town":
							_limited_state = "town_north"
							_show_prompt("🚃 快速がまち駅に着きました。つぎはゆうえんち駅です（こうえん駅通過）", 5.0)
						"to_kouen_north":
							_limited_state = "kouen_north"
							_show_prompt("🚃 快速がこうえん駅に着きました。つぎはゆうえんち駅です", 5.0)
						"to_park":
							_limited_state = "park"
							_show_prompt("🚃 快速がゆうえんち駅に着きました。E/Yで乗り降りできます", 5.0)
						"to_kouen_south":
							_limited_state = "kouen_south"
							_show_prompt("🚃 快速がこうえん駅に着きました。つぎはまち駅です", 5.0)
						"to_town_south":
							_limited_state = "town_south"
							_show_prompt("🚃 快速がまち駅に着きました。このあと車庫へ戻ります", 5.0)
						"to_depot":
							_limited_state = "depot"
							if _closing:
								_active_train = "ordinary"
								_swap_timer = 0.0
								_show_prompt("🚃 快速が車庫に戻りました", 5.0)
							else:
								_active_train = "ordinary"
								_swap_timer = 4.0
								_show_prompt("🚃 快速が車庫に戻りました。各駅停車と交代します", 5.0)
				else:
					_limited_s += direction * _limited_speed * delta
	_place_limited_cars()
	if _closed and _limited_state == "depot" and _rail_in_depot \
			and not _inspection_active and not _closing_quit:
		# the inspection crew starts once both trains are home
		_set_inspection(true)
	if _limited_blocks_railway():
		var board_text := "快速 交代待ち"
		match _limited_state:
			"to_town":
				board_text = "普通 まち駅ゆき"
			"town_north", "to_kouen_north":
				board_text = "普通 こうえん駅ゆき"
			"kouen_north", "to_park":
				board_text = "普通 ゆうえんち駅ゆき"
			"park", "to_kouen_south":
				board_text = "普通 こうえん駅ゆき"
			"kouen_south", "to_town_south":
				board_text = "普通 まち駅ゆき"
			"town_south", "to_depot":
				board_text = "普通 車庫ゆき"
		if _first_train_limited and _limited_state == "park":
			board_text = "始発 快速 まち駅ゆき 停車中"
		if _train_delayed():
			board_text += "・遅れ"
		for board in _rail_board_signs:
			board.text = board_text


func _limited_boarding_place() -> String:
	if _player == null or _closed:
		return ""
	var p := _player.global_position
	if p.y < RAIL_ELEV:
		return ""
	if _limited_state == "depot" and p.x > 10.3 and p.x < 14.4 \
			and p.z > 1972.0 and p.z < 2000.0:
		return "depot"
	if _limited_state in ["town_north", "town_south"] \
			and p.x > -8.0 and p.x < 6.5 \
			and p.z > 1928.0 and p.z < 1964.0:
		return "town"
	if _limited_state in ["kouen_north", "kouen_south"] \
			and p.x > -8.0 and p.x < 6.5 \
			and p.z > 986.0 and p.z < 1022.0:
		return "kouen"
	if _limited_state == "park" and p.x > -8.0 and p.x < 6.5 \
			and p.z > 62.0 and p.z < 98.0:
		return "park"
	return ""


func _limited_approaching_place() -> String:
	var p := _player.global_position
	if p.y < RAIL_ELEV or p.x <= -8.0 or p.x >= 6.5:
		return ""
	if _limited_state == "to_town" and p.z > 1928.0 and p.z < 1964.0:
		return "town"
	if _limited_state in ["to_kouen_north", "to_kouen_south"] \
			and p.z > 986.0 and p.z < 1022.0:
		return "kouen"
	if _limited_state == "to_park" and p.z > 62.0 and p.z < 92.0:
		return "park"
	if _limited_state == "to_town_south" and p.z > 1928.0 and p.z < 1964.0:
		return "town"
	return ""


func _board_limited() -> bool:
	var place := _limited_boarding_place()
	if place == "":
		return false
	if _rail_emergency:
		_show_prompt("🚨 非常停止中です。非常停止ボタンでもう一度押して復旧してね", 3.0)
		return true
	if _limited_door_amount <= 0.75:
		_show_prompt("快速のドアが開くのを待ってね", 2.5)
		return true
	var as_driver := _limited_front_cab_near()
	var center_z := 1986.0 if place == "depot" else 1946.0 if place == "town" \
		else 1004.0 if place == "kouen" else 80.0
	# ride in the car you boarded, not always the middle (4th) car
	_limited_rider_offset = clampf(center_z - _player.global_position.z,
		-14.0, 14.0)
	var nearest_car := 0.0
	for car_offset in [-14.0, -8.4, -2.8, 2.8, 8.4, 14.0]:
		if absf(car_offset - _limited_rider_offset) \
				< absf(nearest_car - _limited_rider_offset):
			nearest_car = car_offset
	_limited_rider_offset = nearest_car
	_state = "limited_driver" if as_driver else "limited"
	_train_walk_offset = _limited_rider_offset
	_train_walk_x = 0.0
	_player.visible = false
	_ride_rider.visible = true
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("chime", -6.0)
	if as_driver:
		_limited_manual = true
		_limited_dir = 1.0 if _limited_state in \
			["depot", "town_north", "kouen_north"] else -1.0
		_limited_rider_offset = _limited_dir * 14.0  # front cab
		_limited_doors_open = true
		_limited_door_amount = 1.0
		_limited_speed = 0.0
		_show_prompt("運転士になりました！ E/Yでドアを閉めて、Wで発車です", 4.5)
		_place_limited_cars()
		return true
	_place_limited_cars()
	match _limited_state:
		"depot":
			_show_prompt("🚃 快速に乗りました。%s" \
				% _limited_next_text(), 4.5)
		"town_north":
			_show_prompt("🚃 快速に乗りました。ゆうえんち駅へ向かいます（こうえん駅通過）", 4.5)
		"kouen_north":
			_show_prompt("🚃 快速に乗りました。ゆうえんち駅へ向かいます", 4.5)
		"park":
			_show_prompt("🚃 快速に乗りました。まち駅へ向かいます（こうえん駅通過）", 4.5)
		"kouen_south":
			_show_prompt("🚃 快速に乗りました。まち駅へ向かいます", 4.5)
		"town_south":
			_show_prompt("🚃 快速に乗りました。車庫へ戻ります", 4.5)
	return true


func _toggle_limited_doors() -> void:
	if _limited_speed > 0.1:
		_show_prompt("走っている間はドアを開けられません", 2.0)
		return
	if _limited_doors_open:
		_limited_doors_open = false
		_play_sfx("lock", -6.0)
		_show_prompt("ドアが閉まります。Wで発車できます", 2.5)
	else:
		var stop := _limited_nearest_stop()
		if stop == "":
			_show_prompt("駅か車庫に止まっていないのでドアを開けられません", 2.5)
			return
		_limited_doors_open = true
		if stop == "depot":
			_limited_state = "depot"
		elif stop == "town":
			_limited_state = "town_north" if _limited_dir > 0.0 else "town_south"
		elif stop == "kouen":
			_limited_state = "kouen_north" if _limited_dir > 0.0 else "kouen_south"
		else:
			_limited_state = "park"
		_play_sfx("chime", -6.0)
		var dest := _limited_driver_destination()
		var offset := absf(float(dest["s"]) - _limited_s)
		_show_prompt("ドアが開きました。Fで降りられます%s" \
			% ("（ぴったり停車！）" if offset <= 0.8 else ""), 3.0)


func _exit_limited() -> void:
	var place := _limited_state
	var was_driver := _state == "limited_driver"
	if was_driver:
		_limited_manual = false
		_limited_doors_open = true
		_limited_door_amount = 1.0
		_limited_speed = 0.0
		_limited_timer = 12.0 if place in ["kouen_north", "kouen_south"] else 8.0
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	if place == "park":
		_player.global_position = Vector3(3.2, RAIL_ELEV + 1.1, 80.0)
		_show_prompt("ゆうえんち駅に着きました", 3.0)
	elif place in ["kouen_north", "kouen_south"]:
		_player.global_position = Vector3(3.2, RAIL_ELEV + 1.1, 1004.0)
		_show_prompt("こうえん駅に着きました", 3.0)
	elif place in ["town_north", "town_south"]:
		_player.global_position = Vector3(3.2, RAIL_ELEV + 1.1, 1946)
		_show_prompt("まち駅に着きました", 3.0)
	else:
		_player.global_position = Vector3(12.5, RAIL_ELEV + 1.1, 1986)
		_show_prompt("運転おつかれさまでした。車庫です" if was_driver else "車庫に戻りました", 3.0)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true


func _place_rail_cars(door_open: float) -> void:
	for i in _rail_cars.size():
		var offset := (float(i) - 2.5) * 5.6
		_rail_cars[i].position = Vector3(8, RAIL_ELEV + 0.18, _rail_center_z + offset)
	for door in _rail_doors:
		# doors slide apart along the car when open
		var closed_z := float(door.get_meta("closed_z"))
		door.position.z = closed_z
		door.scale.z = 1.0 - door_open * 0.55
	# platform screen doors open only at the station where a train stands
	for platform_door in _platform_doors:
		var station_z := float(platform_door["station_z"])
		var at_station := absf(_rail_center_z - station_z) < 3.0 \
			and not _rail_in_depot
		var amount := door_open if at_station else 0.0
		if (station_z == 1946.0 and _limited_state in \
				["town_north", "town_south"]) \
				or (station_z == 1004.0 and _limited_state in \
					["kouen_north", "kouen_south"]) \
				or (station_z == 80.0 and _limited_state == "park"):
			amount = maxf(amount, _limited_door_amount)
		var node := platform_door["node"] as Node3D
		node.position.z = float(platform_door["closed_z"]) \
			+ float(platform_door["dir"]) * 0.82 * amount
	if _state in ["rail", "driver"] and _ride_rider != null:
		var rider_z := _rail_center_z + _rail_rider_offset
		_ride_rider.global_position = Vector3(8 + _train_walk_x, RAIL_ELEV + 1.15, rider_z)
		_ride_rider.rotation.y = 0.0 if _rail_dir > 0 else PI
		_player.global_position = _ride_rider.global_position


func _rail_station_name() -> String:
	for station in RAIL_STATIONS:
		if station["id"] == _rail_at:
			return station["name"]
	return "まち駅"


func _rail_station_z(station_id: String) -> float:
	for station in RAIL_STATIONS:
		if station["id"] == station_id:
			return float(station["z"])
	return 1946.0


func _rail_next_station() -> Dictionary:
	var best: Dictionary = {}
	var best_dist := 9999.0
	for station in RAIL_STATIONS:
		var dist := (float(station["z"]) - _rail_center_z) * _rail_dir
		if dist > 0.05 and dist < best_dist:
			best_dist = dist
			best = station
	if best.is_empty():
		best = RAIL_STATIONS[0] if _rail_dir < 0 else RAIL_STATIONS[-1]
	return best


func _rail_driver_destination() -> Dictionary:
	if _rail_in_depot:
		return {"name": "まち駅", "z": 1946.0}
	if _rail_dir > 0.0 and _rail_center_z >= 1945.95:
		return {"name": "車庫", "z": 1986.0}
	return _rail_next_station()


func _rail_arrive_depot_as_driver() -> void:
	if _rail_in_depot:
		return
	_rail_center_z = 1986.0
	_rail_speed = 0.0
	_rail_state = "dwell"
	_rail_at = ""
	_rail_to_depot = false
	_rail_from_depot = false
	_rail_in_depot = true
	_rail_dir = -1.0  # turn back: next departure is northbound
	_play_sfx("chime", -8.0)
	if _closing and _all_visitors_boarded():
		_show_prompt("🚃 車庫に止まりました。E/Yでドアを開けて、Fで降りられます", 6.0)
	elif _closing:
		_show_prompt("🚃 車庫に止まりました。お客さんを迎えに行くか、Fで降りられます", 6.0)
	else:
		_active_train = "limited"
		_swap_timer = 4.0
		_show_prompt("🚃 車庫に止まりました。もう1本と交代します。E/Yでドアを開けて、Fで降りられます", 6.0)


func _rail_nearest_station() -> String:
	for station in RAIL_STATIONS:
		if absf(_rail_center_z - float(station["z"])) <= 2.5:
			return station["id"]
	return ""


func _all_visitors_boarded() -> bool:
	for npc in _npcs:
		if not bool(npc["boarded"]):
			return false
	return true


func _start_derailment(train: String) -> void:
	if _derail_train != "" or _closing or _closed:
		return
	_derail_train = train
	_derail_timer = 10.0
	_test_run_train = ""
	var name := "各駅停車" if train == "rail" else "快速"
	_show_prompt("⚠️ %sが両渡りポイントで脱線しました！ 係員が復旧作業をしています" % name, 8.0)
	_play_sfx("chime", -4.0)


func _update_derailment(delta: float) -> void:
	# rare derailment at the double crossover, then a slow test run
	var center_z := _rail_center_z if _active_train == "ordinary" else -999.0
	var speed := _rail_speed
	if _active_train == "limited" and _limited_cars.size() == 6:
		center_z = (_limited_cars[2].position.z \
			+ _limited_cars[3].position.z) * 0.5
		speed = _limited_speed
	if absf(center_z - 1965.0) > 14.0:
		_derail_armed = true
	elif _derail_armed and speed > 3.0 and _derail_train == "" \
			and _quake_stage == "" \
			and not _autotest and not _closing and not _closed:
		_derail_armed = false
		if randf() < 0.12:
			_start_derailment("rail" if _active_train == "ordinary" else "limited")
	if _derail_train != "":
		var cars: Array = _rail_cars if _derail_train == "rail" else _limited_cars
		for car in cars:
			(car as Node3D).rotation.z = 0.16
			(car as Node3D).position.x += 0.55
		_derail_timer -= delta
		if _derail_timer <= 0.0:
			for car in cars:
				(car as Node3D).rotation.z = 0.0
			_test_run_train = _derail_train
			_test_run_timer = 0.0
			_derail_train = ""
			var name := "各駅停車" if _test_run_train == "rail" else "快速"
			_show_prompt("🔧 %sは線路に戻りました。安全確認のため試運転をします（ゆっくり走ります）" % name, 7.0)
			_play_sfx("chime", -6.0)
		return
	if _test_run_train != "":
		_test_run_timer += delta
		# test run at walking pace until the next stop, then resume service
		if _test_run_train == "rail":
			_rail_speed = minf(_rail_speed, 4.0)
		else:
			_limited_speed = minf(_limited_speed, 4.0)
		var arrived := false
		if _test_run_timer > 20.0:
			if _test_run_train == "rail":
				arrived = _rail_speed <= 0.05 \
					and (_rail_nearest_station() != "" or _rail_in_depot)
			else:
				arrived = _limited_speed <= 0.05 and _limited_state in \
					["depot", "town_north", "kouen_north", "park",
					"kouen_south", "town_south"]
		if arrived or _test_run_timer > 90.0:
			var name := "各駅停車" if _test_run_train == "rail" else "快速"
			_test_run_train = ""
			_show_prompt("✅ 試運転が終わりました。%sは通常運転に戻ります" % name, 6.0)
			_play_sfx("chime", -6.0)


func _update_railway(delta: float) -> void:
	if _rail_cock_pulled:
		_rail_speed = maxf(_rail_speed - delta * 6.0, 0.0)
		if not _rail_in_depot:
			_rail_center_z = clampf(
				_rail_center_z + _rail_dir * _rail_speed * delta, 72.0, 1986.0)
		_rail_doors_open = true
		_rail_door_amount = move_toward(_rail_door_amount, 1.0, delta * 1.6)
		_rail_state = "dwell" if _rail_speed <= 0.01 else "run"
		if _rail_speed <= 0.01 and not _rail_in_depot:
			_rail_at = _rail_nearest_station()
		_place_rail_cars(_rail_door_amount)
		for board in _rail_board_signs:
			board.text = "⚠️ 非常用ドアコック使用中"
		return
	if _derail_train == "rail":
		_rail_speed = maxf(_rail_speed - delta * 6.0, 0.0)
		_place_rail_cars(0.0)
		return
	if _quake_train_suspended():
		# earthquake: brake to a stop and hold the train until the
		# inspector has checked the park and the line
		_rail_speed = maxf(_rail_speed - delta * 9.0, 0.0)  # emergency brake
		if not _rail_in_depot:
			var move_dir := 1.0 if _rail_to_depot else \
				-1.0 if _rail_from_depot else _rail_dir
			_rail_center_z = clampf(
				_rail_center_z + move_dir * _rail_speed * delta, 72.0, 1986.0)
			if _rail_manual and _rail_dir > 0.0 and _rail_center_z >= 1986.0:
				_rail_arrive_depot_as_driver()
		var stopped_at_station := _rail_speed <= 0.01 \
			and (_rail_nearest_station() != "" or _rail_in_depot)
		var door_target := 1.0 if stopped_at_station else 0.0
		_rail_door_amount = move_toward(_rail_door_amount, door_target,
			delta * 1.6)
		_rail_doors_open = _rail_door_amount > 0.95
		if _rail_speed <= 0.01 and stopped_at_station:
			_rail_state = "dwell"
			_rail_at = _rail_nearest_station()
		_place_rail_cars(_rail_door_amount)
		for board in _rail_board_signs:
			board.text = "❌ 地震のため運転見合わせ"
		return
	if _active_train == "ordinary" and _rail_in_depot \
			and not _closing and not _closed and not _alternating_paused \
			and not _rail_emergency:
		_swap_timer = maxf(_swap_timer - delta \
			* (0.4 if _quake_train_delayed() else 1.0), 0.0)
	if _rail_emergency:
		# emergency brake: stop as fast as possible and hold the train
		_rail_speed = maxf(_rail_speed - delta * 6.0, 0.0)
		if not _rail_in_depot and (_rail_manual or (not _rail_to_depot \
				and not _rail_from_depot)):
			_rail_center_z = clampf(
				_rail_center_z + _rail_dir * _rail_speed * delta,
				72.0, 1986.0)
			if _rail_manual and _rail_dir > 0.0 and _rail_center_z >= 1986.0:
				_rail_arrive_depot_as_driver()
		var stopped_at_station := _rail_speed <= 0.01 \
			and (_rail_nearest_station() != "" or _rail_in_depot)
		var door_target := 1.0 if stopped_at_station else 0.0
		_rail_door_amount = move_toward(_rail_door_amount, door_target,
			delta * 1.6)
		_rail_doors_open = _rail_door_amount > 0.95
		_rail_state = "dwell" if _rail_speed <= 0.01 else "run"
		if _rail_speed <= 0.01 and not _rail_in_depot:
			_rail_at = _rail_nearest_station()
		_place_rail_cars(_rail_door_amount)
		for board in _rail_board_signs:
			board.text = "🚨 非常停止中"
		return
	if _rail_manual:
		# one-man operation: the player drives, works the doors and
		# makes the announcements; the alternating diagram waits
		var door_target := 1.0 if _rail_doors_open else 0.0
		_rail_door_amount = move_toward(_rail_door_amount, door_target,
			delta * 1.6)
		var throttle := _rail_test_input
		if Input.is_physical_key_pressed(KEY_W) \
				or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) \
				or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 1.0
		if not Input.get_connected_joypads().is_empty():
			if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.3:
				throttle += 1.0
			if Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.3:
				throttle -= 1.0
		if _rail_door_amount > 0.05:
			throttle = minf(throttle, 0.0)  # cannot depart with doors open
		if throttle > 0.0 and (_limited_state != "depot" \
				or (_rail_in_depot and (_active_train == "limited" \
					or (_swap_timer > 0.0 and not _closing)))):
			# the second ordinary train has the single line right now
			throttle = 0.0
			if _limited_hold_prompt_timer <= 0.0:
				_limited_hold_prompt_timer = 4.0
				_show_prompt("🚃 快速が線路を使っています。車庫に戻るまで待ってね", 3.5)
		if throttle > 0.0:
			if _rail_speed <= 0.01 and _rail_at != "":
				# departing: closing-time guests board now
				if _closing and _rail_at == "park" \
						and _all_visitors_gone():
					for npc in _npcs:
						(npc["root"] as Node3D).visible = false
						npc["boarded"] = true
				_rail_at = ""
				_play_sfx("depart", -8.0)
			var max_speed := _quake_speed_cap(5.0 if _rail_center_z > 1954.0 \
				or (_rail_dir > 0.0 and _rail_center_z > 1946.0) else 40.0)
			_rail_speed = minf(_rail_speed + delta * 3.0, max_speed)
		elif throttle < 0.0:
			var brake := 4.5 if Input.is_physical_key_pressed(KEY_SPACE) \
				else 2.2
			_rail_speed = maxf(_rail_speed - delta * brake, 0.0)
		else:
			_rail_speed = maxf(_rail_speed - delta * 0.25, 0.0)
		_rail_center_z = clampf(
			_rail_center_z + _rail_dir * _rail_speed * delta, 72.0, 1986.0)
		if _rail_dir > 0.0 and _rail_center_z >= 1986.0:
			_rail_arrive_depot_as_driver()
		elif _rail_center_z <= 72.0:
			_rail_speed = 0.0
		if _rail_in_depot and _rail_dir < 0.0 and _rail_center_z < 1985.5:
			_rail_in_depot = false
		if _rail_speed <= 0.01 and not _rail_in_depot:
			_rail_at = _rail_nearest_station()
		_rail_state = "dwell" if _rail_speed <= 0.01 else "run"
		_place_rail_cars(_rail_door_amount)
		for i in _rail_board_signs.size():
			_rail_board_signs[i].text = "各駅停車 車庫で停車中" \
				if _rail_in_depot else "各駅停車 車庫ゆき" \
				if _rail_dir > 0.0 and _rail_center_z >= 1946.0 \
				else "運転士さんが運転中"
		return
	if _rail_to_depot or _rail_from_depot:
		# depot throat: まち駅 <-> depot on the main line, slowly
		_rail_manual = false
		_rail_doors_open = false
		_rail_door_amount = move_toward(_rail_door_amount, 0.0, delta * 1.6)
		_rail_state = "run"
		_rail_at = ""
		if _rail_to_depot:
			_rail_dir = 1.0
			var remaining := 1986.0 - _rail_center_z
			if remaining <= 0.05:
				_rail_center_z = 1986.0
				_rail_speed = 0.0
				_rail_state = "dwell"
				_rail_to_depot = false
				_rail_in_depot = true
				_play_sfx("chime", -8.0)
				if _closing and _all_visitors_boarded():
					_show_prompt("🚃 電車は車庫に入りました。おやすみなさい", 6.0)
				elif _closing:
					_show_prompt("🚃 各駅停車が車庫に入りました。お客さんを迎えに行きます", 5.0)
				else:
					_active_train = "limited"
					_swap_timer = 4.0
					_show_prompt("🚃 各駅停車が車庫に入りました。快速と交代します", 5.0)
			else:
				var target_speed := clampf(remaining * 0.4, 0.8, 5.0)
				_rail_speed = move_toward(_rail_speed, target_speed,
					delta * 2.0)
				_rail_center_z += _rail_speed * delta
		else:
			_rail_dir = -1.0
			var remaining := _rail_center_z - 1946.0
			if remaining <= 0.05:
				_rail_center_z = 1946.0
				_rail_speed = 0.0
				_rail_state = "dwell"
				_rail_timer = 12.0
				_rail_from_depot = false
				_rail_at = "town"
				_play_sfx("chime", -8.0)
				_show_prompt("🚃 各駅停車がまち駅に着きました。つぎはこうえん駅です", 5.0)
			else:
				var target_speed := clampf(remaining * 0.4, 0.8, 5.0)
				_rail_speed = move_toward(_rail_speed, target_speed,
					delta * 2.0)
				_rail_center_z -= _rail_speed * delta
		_place_rail_cars(_rail_door_amount)
		for board in _rail_board_signs:
			board.text = "各駅停車 車庫ゆき" if _rail_to_depot \
				else "各駅停車 まち駅ゆき"
		return
	if _rail_in_depot:
		# waiting in the depot: doors open by day so the player can board
		# and wait for the swap; closed at night
		var door_target := 0.0 if _closed else 1.0
		# once this train has the line and the swap pause is over,
		# close the doors and leave for まち駅. At closing, the ordinary
		# train leaves once the second ordinary train is home, to collect
		# the guests at ゆうえんち駅 (unless they already boarded).
		var should_leave := false
		if _closing:
			should_leave = _limited_state == "depot" \
				and not _all_visitors_boarded()
		elif not _closed and not _alternating_paused \
				and _active_train == "ordinary" and _swap_timer <= 0.0 \
				and _limited_state == "depot":
			should_leave = true
		if should_leave:
			door_target = 0.0
		_rail_door_amount = move_toward(_rail_door_amount, door_target,
			delta * 1.6)
		_rail_doors_open = _rail_door_amount > 0.95
		_rail_state = "dwell"
		_rail_speed = 0.0
		if should_leave and _rail_door_amount <= 0.0:
			_rail_in_depot = false
			_rail_from_depot = true
			_rail_state = "run"
			_play_sfx("depart", -8.0)
			_show_prompt("🚃 各駅停車が車庫を出発します。まち駅へ向かいます", 5.0)
		_place_rail_cars(_rail_door_amount)
		for board in _rail_board_signs:
			board.text = "各駅停車 車庫で交代待ち" \
				if _active_train == "limited" else "各駅停車 まち駅ゆき"
		return
	var door_open := 0.0
	if _rail_state == "dwell":
		door_open = 1.0
		_rail_timer -= delta * (0.45 if _quake_train_delayed() else 0.65 if _weather in ["heavy", "thunder", "disaster"] else 0.85 if _weather == "rain" else 1.0)
		# during closing, wait at the park station until everyone boards
		var waiting_for_guests := _closing and _rail_at == "park" \
			and not _all_visitors_gone()
		# only one train uses the line: while the second ordinary train is
		# out, the ordinary train waits wherever it stands
		var waiting_for_limited := _limited_state != "depot"
		if _rail_timer <= 0.0 and not waiting_for_guests \
				and not waiting_for_limited:
			if _rail_at == "town" and _rail_dir > 0.0 \
					and not _alternating_paused \
					and (not _closing or _all_visitors_boarded()):
				# southbound arrival at まち駅 ends the duty: into the
				# depot, and the second ordinary train takes over
				_rail_at = ""
				_rail_to_depot = true
				_play_sfx("depart", -8.0)
				_show_prompt("🚃 まち駅に着きました。普通列車は車庫へ入り、もう1本と交代します", 5.0)
				_place_rail_cars(0.0)
				for board in _rail_board_signs:
					board.text = "各駅停車 車庫ゆき"
				return
			if _closing and _rail_at == "park":
				for npc in _npcs:
					(npc["root"] as Node3D).visible = false
					npc["boarded"] = true
			_rail_state = "run"
			if _first_train_ordinary:
				_first_train_ordinary = false
				_show_prompt("🚃 快速と交代して、各駅停車がまち駅を出発します", 5.0)
			if _rail_at == "park":
				_rail_dir = 1.0
			elif _rail_at == "town":
				_rail_dir = -1.0
			_rail_at = ""
			_play_sfx("depart", -8.0)
			if _state == "rail":
				_show_prompt("電車が出発します。つぎは%sです" %
					_rail_next_station()["name"], 3.0)
	else:
		var target_z := float(_rail_next_station()["z"])
		var remaining := absf(target_z - _rail_center_z)
		var target_speed := clampf(remaining * 0.55, 1.2,
			_quake_speed_cap(40.0))
		_rail_speed = move_toward(_rail_speed, target_speed, delta * 3.2)
		_rail_center_z += _rail_dir * _rail_speed * delta
		if remaining < 0.35 or (_rail_dir > 0 and _rail_center_z >= target_z) \
				or (_rail_dir < 0 and _rail_center_z <= target_z):
			_rail_center_z = target_z
			_rail_speed = 0.0
			_rail_state = "dwell"
			_rail_timer = 20.0 if _quake_train_delayed() else 12.0
			_rail_at = _rail_nearest_station()
			if _closing and _rail_at != "park" \
					and not _all_visitors_boarded():
				_rail_timer = 2.0
			_play_sfx("chime", -8.0)
			if _state == "rail":
				if _rail_at == "town" and _rail_dir > 0.0 \
						and not _alternating_paused:
					_show_prompt("まち駅に着きました。このあと車庫へ入ります。E/Yで降りられます", 4.0)
				else:
					_show_prompt("%sに着きました。E/Yで降りられます" %
						_rail_station_name(), 4.0)
	_place_rail_cars(door_open)
	for i in _rail_board_signs.size():
		var board := _rail_board_signs[i]
		var dest_name: String = _rail_next_station()["name"]
		if _rail_state == "dwell" and _limited_state != "depot":
			board.text = "各駅停車 休み中（快速が車庫に戻るまで）"
		elif _rail_state == "dwell" and _rail_at == "town" \
				and _rail_dir > 0.0 and not _alternating_paused \
				and (not _closing or _all_visitors_boarded()):
			board.text = "各駅停車 車庫ゆき"
		else:
			board.text = "各駅停車 %sゆき %s%s" % [dest_name,
				"停車中" if _rail_state == "dwell" else "接近中",
				"・⚠️ 遅れ" if _train_delayed() else ""]


func _rail_station_at_player() -> String:
	var p := _player.global_position
	if p.y >= RAIL_ELEV and p.x > -8.0 and p.x < 6.5:
		if p.z > 60.0 and p.z < 98.0:
			return "park"
		if p.z > 984.0 and p.z < 1024.0:
			return "kouen"
		if p.z > 1926.0 and p.z < 1966.0:
			return "town"
	return ""


func _board_railway() -> bool:
	var station := _rail_station_at_player()
	var p := _player.global_position
	var in_depot := _rail_in_depot and p.y >= RAIL_ELEV \
		and p.x > 2.0 and p.x < 6.4 and p.z > 1972.0 and p.z < 2000.0
	if station == "" and not in_depot:
		return false
	if _rail_emergency:
		# boarding now would strand the player: the button that resets
		# the emergency stop can only be pressed on foot
		_show_prompt("🚨 非常停止中です。非常停止ボタンでもう一度押して復旧してね", 3.0)
		return true
	if in_depot:
		if _rail_door_amount <= 0.75:
			_show_prompt("各駅停車のドアが開くのを待ってね", 2.5)
			return true
		var as_driver_depot := p.z < 1977.5
		_rail_rider_offset = clampf(p.z - _rail_center_z, -14.0, 14.0)
		_state = "driver" if as_driver_depot else "rail"
		_train_walk_offset = _rail_rider_offset
		_train_walk_x = 0.0
		_player.visible = false
		_ride_rider.visible = true
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		_play_sfx("chime", -6.0)
		if as_driver_depot:
			_rail_manual = true
			_rail_dir = -1.0
			_rail_rider_offset = -14.0
			_rail_doors_open = true
			_rail_door_amount = 1.0
			_rail_speed = 0.0
			_show_prompt("運転士になりました！ 交代したらE/Yでドアを閉めて、Wでまち駅へ発車です", 4.5)
		else:
			_show_prompt("🚃 各駅停車に乗りました。交代したらまち駅へ出発します", 4.0)
		_place_rail_cars(_rail_door_amount)
		return true
	if _rail_state != "dwell" or _rail_at != station:
		_show_prompt("電車はまだ来ていません。ホームで待ってね", 2.5)
		return true
	# boarding near the front cab makes you the one-man driver;
	# anywhere else you ride as a passenger. A southbound arrival at
	# まち駅 can be driven into the depot by the player.
	var effective_dir := _rail_dir
	if station == "park":
		effective_dir = 1.0
	elif station == "town" and (_alternating_paused \
			or (_closing and not _all_visitors_boarded())):
		effective_dir = -1.0
	var cab_z := _rail_center_z + effective_dir * 14.0
	var as_driver := absf(_player.global_position.z - cab_z) < 5.5
	_rail_rider_offset = clampf(_player.global_position.z - _rail_center_z,
		-14.0, 14.0)
	var nearest_rail_car := 0.0
	for car_offset in [-14.0, -8.4, -2.8, 2.8, 8.4, 14.0]:
		if absf(car_offset - _rail_rider_offset) \
				< absf(nearest_rail_car - _rail_rider_offset):
			nearest_rail_car = car_offset
	_rail_rider_offset = nearest_rail_car
	if as_driver:
		_rail_dir = effective_dir
		_rail_rider_offset = effective_dir * 14.0
	_state = "driver" if as_driver else "rail"
	_train_walk_offset = _rail_rider_offset
	_train_walk_x = 0.0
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
		if station == "town" and effective_dir > 0.0:
			_show_prompt("運転士になりました！ E/Yでドアを閉めて、Wで車庫へ入庫できます", 4.5)
		else:
			_show_prompt("運転士になりました！ E/Yでドアを閉めて、Wで発車です", 4.5)
	else:
		if station == "town" and _rail_dir > 0.0 \
				and not _alternating_paused:
			_show_prompt("6両編成の電車に乗りました。このあと車庫へ入ります", 3.5)
		else:
			_show_prompt("6両編成の電車に乗りました。つぎは%sです" %
				_rail_next_station()["name"], 3.5)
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
		if station == "" and not _rail_in_depot:
			_show_prompt("駅か車庫に止まっていないのでドアを開けられません", 2.5)
			return
		_rail_doors_open = true
		_rail_at = station
		_play_sfx("chime", -6.0)
		if _rail_in_depot:
			_show_prompt("車庫です。ドアが開きました。Fで降りられます", 3.0)
		else:
			var offset := absf(_rail_center_z - _rail_station_z(station))
			_show_prompt("%sです。%s" % [_rail_station_name(),
				"ぴったり停車！" if offset <= 0.8 else "ドアが開きました"], 3.0)


func _exit_railway() -> void:
	var was_driver := _state == "driver"
	var in_depot := _rail_in_depot
	_state = "play"
	_ride_rider.visible = false
	_player.visible = true
	_player.global_position = Vector3(3.85, RAIL_ELEV + 1.1, 1986) if in_depot \
		else Vector3(3.2, RAIL_ELEV + 1.1, _rail_center_z)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	if was_driver:
		# hand the train back to the timetable
		_rail_manual = false
		_rail_doors_open = true
		_rail_door_amount = 1.0
		_rail_state = "dwell"
		_rail_timer = 12.0
		_rail_speed = 0.0
		_show_prompt("運転おつかれさまでした。車庫です" if in_depot \
			else "運転おつかれさまでした。%sです" % _rail_station_name(), 3.0)
	elif in_depot:
		_show_prompt("車庫に着きました", 2.5)
	else:
		_show_prompt("%sに着きました" % _rail_station_name(), 2.5)


func _at_homework_desk() -> bool:
	var p := _player.global_position
	return _in_house and p.y > 3.0 \
		and p.distance_to(Vector3(34.5, 4, -424.6)) < 3.0


func _house_interaction() -> String:
	var p := _player.global_position
	if _in_house:
		# homework only claims E/Y at the desk, so the player can
		# always walk away, leave the house, and resume later
		if _homework_active and _at_homework_desk():
			return "homework"
		if _at_homework_desk():
			return "desk"
		if _in_bath:
			return "bath_out"
		if p.y < 3.0 and p.distance_to(Vector3(33.8, 0, -415.8)) < 3.0:
			return "bath"
		if p.distance_to(Vector3(34.4, 0, -423.4)) < 3.2:
			return "bed"
		if p.distance_to(Vector3(40, 0, -414.6)) < 2.6:
			return "exit"
	elif p.distance_to(Vector3(28, 0, 1933.2)) < 2.8:
		return "enter"
	return ""


func _homework_today() -> String:
	return Time.get_date_string_from_system()


func _start_homework() -> void:
	if _homework_active and not _homework_questions.is_empty():
		_show_homework_question()
		return
	var today := _homework_today()
	var cfg := ConfigFile.new()
	cfg.load("user://homework.cfg")
	if str(cfg.get_value("homework", "done_date", "")) == today:
		_show_prompt("📚 今日の宿題は終わっています。明日また新しい問題が出ます", 4.0)
		return
	if str(cfg.get_value("homework", "received_date", "")) != today:
		_show_prompt("宿題がありません。学校の時間（10:30〜15:30）に小学校の先生からもらってね", 5.0)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(today)
	_homework_questions.clear()
	for i in 3:
		var kind := rng.randi_range(0, 2)
		var a := rng.randi_range(3, 19)
		var b := rng.randi_range(2, 15)
		if kind == 0:
			_homework_questions.append(["%d + %d" % [a, b], a + b])
		elif kind == 1:
			if b > a:
				var tmp := a
				a = b
				b = tmp
			_homework_questions.append(["%d - %d" % [a, b], a - b])
		else:
			a = rng.randi_range(2, 9)
			b = rng.randi_range(2, 9)
			_homework_questions.append(["%d × %d" % [a, b], a * b])
	_homework_index = 0
	_homework_active = true
	_show_homework_question()


func _show_homework_question(prefix := "") -> void:
	if _homework_index >= _homework_questions.size():
		return
	var q: Array = _homework_questions[_homework_index]
	var answer := int(q[1])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_homework_today()) + _homework_index * 977
	var high := answer + rng.randi_range(1, 3)
	var low := answer - rng.randi_range(1, 3)
	if low < 0:
		low = high + rng.randi_range(1, 3)
	_homework_choices = [answer, high, low]
	_homework_choices.shuffle()
	_show_prompt(prefix + "📚 宿題 %d/3： %s = ?　1) %d　2) %d　3) %d（数字キーで答える）" % [
		_homework_index + 1, str(q[0]), int(_homework_choices[0]),
		int(_homework_choices[1]), int(_homework_choices[2])], 30.0)


func _answer_homework(choice: int) -> void:
	if not _homework_active or not _at_homework_desk() \
			or choice < 0 or choice >= _homework_choices.size():
		return
	var q: Array = _homework_questions[_homework_index]
	if int(_homework_choices[choice]) != int(q[1]):
		_play_sfx("chime", -14.0)
		# keep the question and choices on screen after a miss
		_show_homework_question("ちがうみたい。もう一度考えてみよう　")
		return
	_homework_index += 1
	_play_sfx("chime", -6.0)
	if _homework_index >= _homework_questions.size():
		_homework_active = false
		var cfg := ConfigFile.new()
		cfg.set_value("homework", "done_date", _homework_today())
		cfg.save("user://homework.cfg")
		_show_prompt("🎉 宿題おわり！ よくできました💮 明日また新しい問題が出ます", 5.0)
	else:
		_show_homework_question()


func _enter_house() -> void:
	_in_house = true
	if _kenta_following and not _kenta.is_empty():
		(_kenta["root"] as Node3D).position = Vector3(43.5, 0, -419)
		_show_prompt("健太「おじゃましまーす！ 2階もあるんだね」", 4.5)
	_house_room.visible = true
	_player.global_position = Vector3(40, 0.2, -417.6)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = PI
	_cam_snap = true
	_play_sfx("lock", -8.0)
	_show_prompt("じぶんのいえです。階段で2階へ行けます。ベッドで寝られます", 3.5)


func _exit_house() -> void:
	_in_house = false
	if _kenta_following and not _kenta.is_empty():
		(_kenta["root"] as Node3D).position = Vector3(29.6, 0, 1934.2)
	_house_room.visible = false
	_player.global_position = Vector3(28, 0.2, 1934.2)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = 0.0
	_cam_snap = true
	_play_sfx("lock", -8.0)
	_show_prompt("まちに出ました", 2.0)


func _sleep_in_bed() -> void:
	if _sleeping:
		return
	_sleeping = true
	_sleep_timer = 2.2
	_horiz = Vector3.ZERO
	_vy = 0.0
	_play_sfx("chime", -10.0)
	_show_prompt("💤 おやすみなさい…", 2.2)


func _wake_up() -> void:
	_sleeping = false
	if _closed or _park_minutes >= 1140.0:
		# sleep through the night and wake next morning
		var was_closed := _closed
		if _autotest and not was_closed:
			_advance_park_date()
		if was_closed:
			_reopen_park()
			# wake in bed, not at the park entrance
			_in_house = true
			_house_room.visible = true
		else:
			_move_park_clock_to_next_opening()
		_set_day_phase(0, true)
		# the alternating diagram keeps running through the night
		_player.global_position = Vector3(36.6, 0.2, -423.4)
		_show_prompt("☀️ おはようございます！ 朝9時50分です", 4.0)
	else:
		var wake_minutes := minf(_park_minutes + 120.0,
			maxf(_park_minutes, _closing_minutes - 5.0))
		_move_park_clock_by(wake_minutes - _park_minutes)
		_set_day_phase(_phase_for_minutes(_park_minutes), true)
		_player.global_position = Vector3(36.6, 0.2, -423.4)
		_show_prompt("💤 よく寝ました。今は%sです" % _clock_text(), 3.5)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_play_sfx("depart", -8.0)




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
	var center := Vector3(-35, 0, 36)
	_box(self, Vector3(20, 0.22, 18), center + Vector3(0, 0.11, 0), Color(0.55, 0.6, 0.72))
	_sign("ゴーカート", center + Vector3(0, 6.2, 0), Color(0.85, 0.4, 0.25))
	for i in 11:
		var t := -10.0 + i * 2.0
		_box(self, Vector3(1.9, 0.75, 0.4), center + Vector3(t, 0.45, -8.8), Color(0.92, 0.45, 0.4))
		_box(self, Vector3(1.9, 0.75, 0.4), center + Vector3(t, 0.45, 8.8), Color(0.92, 0.45, 0.4))
	for i in 9:
		var t := -8.0 + i * 2.0
		_box(self, Vector3(0.4, 0.75, 1.9), center + Vector3(-10.3, 0.45, t), Color(0.92, 0.45, 0.4))
		_box(self, Vector3(0.4, 0.75, 1.9), center + Vector3(10.3, 0.45, t), Color(0.92, 0.45, 0.4))
	for px in [-10.3, 10.3]:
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
	_cylinder(_parabo_disc, 1.5, 1.1, Vector3(0, 0.7, 0), Color(0.9, 0.95, 1.0))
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


func _build_athletic() -> void:
	# アスレチック in the north-west corner: stairs up to a deck,
	# a rope bridge to a taller deck, a slide back down, plus a
	# balance beam, stepping stones, monkey bars and a tunnel.
	var wood := Color(0.72, 0.52, 0.32)
	var wood_dark := Color(0.55, 0.38, 0.22)
	var rope := Color(0.85, 0.75, 0.55)
	_sign("アスレチック", Vector3(-44, 5.2, -30), Color(0.25, 0.6, 0.35), null, 1.2)
	# sand pit under everything
	_box(self, Vector3(24, 0.08, 18), Vector3(-44, 0.04, -40),
		Color(0.94, 0.85, 0.62))
	# deck 1 (west, 1.6 m) with stairs from the south
	_solid_box(Vector3(-50, 1.3, -42), Vector3(5, 0.3, 5), wood)
	for px in [-52.2, -47.8]:
		for pz in [-44.2, -39.8]:
			_cylinder(self, 0.18, 1.6, Vector3(px, 0.8, pz), wood_dark)
	for i in 5:
		_box(self, Vector3(2.2, 0.32, 0.8),
			Vector3(-50, 0.16 + i * 0.32, -36.2 - i * 0.75), wood)
	var stair_slope := _solid_box(Vector3(-50, 0.88, -37.9),
		Vector3(2.2, 0.22, 5.4), wood)
	stair_slope.rotation.x = atan2(1.6, 4.6)
	# deck 2 (east, 2.8 m), taller, with a little roof
	_solid_box(Vector3(-38, 2.65, -42), Vector3(5, 0.3, 5), wood)
	for px in [-40.2, -35.8]:
		for pz in [-44.2, -39.8]:
			_cylinder(self, 0.18, 2.8, Vector3(px, 1.4, pz), wood_dark)
	for px in [-40.2, -35.8]:
		for pz in [-44.2, -39.8]:
			_cylinder(self, 0.12, 2.2, Vector3(px, 3.9, pz), wood_dark)
	_box(self, Vector3(6.2, 0.25, 6.2), Vector3(-38, 5.1, -42),
		Color(0.85, 0.4, 0.3))
	# rope bridge between the decks: planks climbing gently east
	var bridge_deck := _solid_box(Vector3(-44, 2.02, -42),
		Vector3(7.2, 0.18, 2.2), wood)
	bridge_deck.rotation.z = atan2(1.35, 6.4)
	for i in 9:
		var t := float(i) / 8.0
		var bx := lerpf(-47.2, -40.8, t)
		var by := lerpf(1.5, 2.95, t) - sin(t * PI) * 0.35
		_box(self, Vector3(0.85, 0.14, 2.2), Vector3(bx, by, -42), wood_dark)
	for side in [-0.8, 0.8]:
		for i in 9:
			var t := float(i) / 8.0
			var bx := lerpf(-47.2, -40.8, t)
			var by := lerpf(1.5, 2.95, t) - sin(t * PI) * 0.35
			_cylinder(self, 0.035, 0.95, Vector3(bx, by + 0.5, -42 + side), rope)
	# slide down from deck 2 to the east
	var slide := _solid_box(Vector3(-32.5, 1.35, -42), Vector3(6.4, 0.22, 1.3),
		Color(0.3, 0.65, 0.9))
	slide.rotation.z = -atan2(2.8, 5.6)
	for side in [-0.62, 0.62]:
		var rail := _box(self, Vector3(6.4, 0.4, 0.12),
			Vector3(-32.5, 1.6, -42 + side), Color(0.2, 0.5, 0.8))
		rail.rotation.z = -atan2(2.8, 5.6)
	# balance beam along the south side
	_solid_box(Vector3(-44, 0.55, -33.5), Vector3(9, 0.22, 0.45), wood_dark)
	for bx in [-47.5, -44.0, -40.5]:
		_cylinder(self, 0.14, 0.5, Vector3(bx, 0.25, -33.5), wood_dark)
	# stepping stones in a zigzag
	for i in 6:
		var sx := -53.0 + i * 1.9
		var sz := -47.0 + (1.2 if i % 2 == 0 else -1.2)
		_cylinder(self, 0.62, 0.35 + (i % 3) * 0.18,
			Vector3(sx, 0.2 + (i % 3) * 0.09, sz), Color(0.62, 0.62, 0.66))
	# monkey bars (うんてい) north of deck 1
	for px in [-52.5, -47.5]:
		for pz in [-48.6, -47.4]:
			_cylinder(self, 0.09, 2.3, Vector3(px, 1.15, pz),
				Color(0.35, 0.55, 0.8))
	for i in 8:
		var bar := _cylinder(self, 0.045, 1.3,
			Vector3(-52.5 + i * 0.72, 2.3, -48.0), Color(0.35, 0.55, 0.8))
		bar.rotation.x = PI / 2.0
	# tunnel to crawl through, south-east
	for i in 5:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.95
		torus.outer_radius = 1.12
		torus.material = _mat(Color(0.95, 0.6, 0.25))
		ring.mesh = torus
		ring.position = Vector3(-36.0 + i * 0.85, 1.05, -35.5)
		ring.rotation.y = PI / 2.0
		add_child(ring)
	_sign("ゴール！", Vector3(-30.5, 2.2, -42), Color(0.85, 0.35, 0.3), null, 0.8)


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
	var cfg := ConfigFile.new()
	if cfg.load("user://player_character.cfg") == OK:
		_character_index = clampi(
			int(cfg.get_value("player", "character", 0)),
			0, PLAYER_CHARACTERS.size() - 1)
	var preset: Dictionary = PLAYER_CHARACTERS[_character_index]
	var parts := _build_player_character(preset)
	_visual = parts["root"]
	_visual.scale = Vector3.ONE * float(preset["scale"])
	_arm_l = parts["arm_l"]
	_arm_r = parts["arm_r"]
	_leg_l = parts["leg_l"]
	_leg_r = parts["leg_r"]
	_player.global_position = Vector3(28, 0.2, 1939)  # in front of the house
	_flashlight = SpotLight3D.new()
	_flashlight.position = Vector3(0, 1.7, 0)
	_flashlight.rotation_degrees = Vector3(-12, 180, 0)
	_flashlight.spot_range = 16.0
	_flashlight.spot_angle = 42.0
	_flashlight.light_energy = 2.2
	_flashlight.visible = false
	_player.add_child(_flashlight)
	# belongings: smartphone and umbrella (the umbrella is the same
	# shape and position as the visitors' umbrellas)
	_player_umbrella = Node3D.new()
	_player_umbrella.position = Vector3(0.45, 1.35, 0)
	_visual.add_child(_player_umbrella)
	_cylinder(_player_umbrella, 0.035, 1.15, Vector3(0, 0.45, 0),
		Color(0.35, 0.3, 0.28))
	_umbrella_canopy = Node3D.new()
	_player_umbrella.add_child(_umbrella_canopy)
	_sphere(_umbrella_canopy, 0.95, Vector3(0, 1.05, 0),
		Color(0.9, 0.32, 0.3), Vector3(1, 0.28, 1))
	_umbrella_canopy.visible = false
	_umbrella_folded = Node3D.new()
	_player_umbrella.add_child(_umbrella_folded)
	_cylinder(_umbrella_folded, 0.16, 1.05, Vector3(0, 0.45, 0),
		Color(0.9, 0.32, 0.3), 0.03)
	_player_phone = Node3D.new()
	_player_phone.position = Vector3(-0.5, 1.02, 0.38)
	_player_phone.rotation.x = -0.5
	_visual.add_child(_player_phone)
	_box(_player_phone, Vector3(0.34, 0.58, 0.06), Vector3.ZERO,
		Color(0.12, 0.14, 0.2))
	_box(_player_phone, Vector3(0.28, 0.5, 0.02), Vector3(0, 0, 0.04),
		Color(0.65, 0.85, 1.0), true)
	_player_phone.visible = false
	# belongings: white / red flag for joking around (H key)
	_player_flag = Node3D.new()
	_player_flag.position = Vector3(0.55, 0.95, 0.1)
	_visual.add_child(_player_flag)
	_cylinder(_player_flag, 0.03, 1.7, Vector3(0, 0.8, 0),
		Color(0.45, 0.36, 0.26))
	_flag_cloth = _box(_player_flag, Vector3(0.85, 0.55, 0.04),
		Vector3(0.45, 1.38, 0), Color(0.97, 0.97, 0.97))
	_player_flag.visible = false
	# belongings: the railway card, taken out with the R key
	_player_card = Node3D.new()
	_player_card.position = Vector3(0.58, 1.12, 0.38)
	_player_card.rotation.x = -0.45
	_visual.add_child(_player_card)
	_box(_player_card, Vector3(0.52, 0.34, 0.04), Vector3.ZERO,
		Color(0.25, 0.55, 0.9))
	_box(_player_card, Vector3(0.52, 0.1, 0.045), Vector3(0, 0.09, 0),
		Color(0.98, 0.85, 0.3))
	_sign("🚃", Vector3(0, -0.05, 0.05), Color(0.98, 0.98, 0.98),
		_player_card, 0.34)
	_player_card.visible = false
	# belongings: fire hose, taken out with the 4 key; sprays water
	_player_hose = Node3D.new()
	_player_hose.position = Vector3(0.55, 1.0, 0.25)
	_visual.add_child(_player_hose)
	var coil := _cylinder(_player_hose, 0.34, 0.22, Vector3(0, -0.25, -0.1),
		Color(0.85, 0.25, 0.2))
	coil.rotation.x = PI / 2.0
	var nozzle := _cylinder(_player_hose, 0.09, 0.55, Vector3(0, 0.05, 0.25),
		Color(0.85, 0.7, 0.25), 0.05)
	nozzle.rotation.x = PI / 2.0
	var spray := _cylinder(_player_hose, 0.55, 6.5, Vector3(0, 0.1, 3.6),
		Color(0.45, 0.75, 1.0, 0.45), 0.08)
	spray.rotation.x = PI / 2.0
	_player_hose.visible = false
	# belongings: railway model bought at the shop in front of the entrance
	_player_model_train = Node3D.new()
	_player_model_train.position = Vector3(-0.58, 0.98, 0.42)
	_visual.add_child(_player_model_train)
	_box(_player_model_train, Vector3(0.78, 0.32, 0.38), Vector3.ZERO,
		Color(0.3, 0.62, 0.38))
	_box(_player_model_train, Vector3(0.8, 0.12, 0.4), Vector3(0, -0.09, 0),
		Color(0.95, 0.55, 0.2))
	_box(_player_model_train, Vector3(0.34, 0.2, 0.34), Vector3(-0.18, 0.25, 0),
		Color(0.2, 0.35, 0.3))
	for wheel_x in [-0.26, 0.26]:
		var model_wheel := _cylinder(_player_model_train, 0.11, 0.42,
			Vector3(wheel_x, -0.22, 0), Color(0.14, 0.14, 0.17))
		model_wheel.rotation.x = PI / 2.0
	_player_model_train.visible = _model_train_count > 0
	# Oh my god pose label, shown only while posing (0 key)
	_oh_my_god_label = _sign("😱 Oh my god!", Vector3(0, 2.45, 0),
		Color(0.9, 0.22, 0.18), _visual, 0.58)
	_oh_my_god_label.visible = false
	# round open mouth, like the surprised reaction
	_oh_my_god_mouth = _sphere(_visual, 0.09, Vector3(0, 1.5, 0.3),
		Color(0.35, 0.08, 0.08), Vector3(0.75, 1.15, 0.28))
	_oh_my_god_mouth.visible = false
	# aa pose label, shown only while posing (5 key)
	_aa_label = _sign("🙌 あー！", Vector3(0, 2.55, 0),
		Color(0.95, 0.45, 0.1), _visual, 0.72)
	_aa_label.visible = false
	# good job pose label and raised thumb, shown only while posing (Y key)
	_good_job_label = _sign("👍 よくやった！", Vector3(0, 2.55, 0),
		Color(0.15, 0.6, 0.3), _visual, 0.72)
	_good_job_label.visible = false
	_good_job_thumb = Node3D.new()
	_visual.add_child(_good_job_thumb)
	_sphere(_good_job_thumb, 0.13, Vector3(0.77, 1.79, 0.15),
		Color(0.98, 0.82, 0.66))
	_cylinder(_good_job_thumb, 0.055, 0.3, Vector3(0.77, 1.98, 0.15),
		Color(0.98, 0.82, 0.66))
	_good_job_thumb.visible = false


func _build_player_character(preset: Dictionary) -> Dictionary:
	var parts := _build_character(_player, preset["shirt"],
		preset["pants"], preset["cap"])
	if bool(preset.get("inspector", false)):
		var root: Node3D = parts["root"]
		# the same yellow helmet, reflective stripes and clipboard
		# as the park's inspector, so the player character reads
		# as the 点検員 at a glance
		var helmet := _sphere(root, 0.38, Vector3(0, 1.86, 0),
			Color(0.98, 0.82, 0.2), Vector3(1, 0.62, 1))
		helmet.name = "PlayerInspectorHelmet"
		var helmet_brim := _cylinder(root, 0.44, 0.07,
			Vector3(0, 1.78, 0), Color(0.98, 0.82, 0.2))
		helmet_brim.name = "PlayerInspectorHelmetBrim"
		var stripe_upper := _box(root, Vector3(0.72, 0.12, 0.08),
			Vector3(0, 1.12, 0.31), Color(0.92, 0.95, 0.98), true)
		stripe_upper.name = "PlayerInspectorStripeUpper"
		var stripe_lower := _box(root, Vector3(0.72, 0.12, 0.08),
			Vector3(0, 0.82, 0.31), Color(0.92, 0.95, 0.98), true)
		stripe_lower.name = "PlayerInspectorStripeLower"
		var clipboard := _box(root, Vector3(0.42, 0.55, 0.06),
			Vector3(-0.55, 1.05, 0.28), Color(0.55, 0.38, 0.25))
		clipboard.name = "PlayerInspectorClipboard"
		clipboard.rotation.z = 0.15
		_box(root, Vector3(0.34, 0.44, 0.02),
			Vector3(-0.55, 1.06, 0.32), Color(0.98, 0.98, 0.95))
		var sign := _sign("🔍 点検員", Vector3(0, 2.75, 0),
			Color(0.85, 0.42, 0.12), root, 0.45)
		sign.name = "PlayerInspectorSign"
	return parts


func _cycle_character() -> void:
	_character_index = (_character_index + 1) % PLAYER_CHARACTERS.size()
	var preset: Dictionary = PLAYER_CHARACTERS[_character_index]
	var old_visual := _visual
	var parts := _build_player_character(preset)
	_visual = parts["root"]
	_visual.scale = Vector3.ONE * float(preset["scale"])
	_arm_l = parts["arm_l"]
	_arm_r = parts["arm_r"]
	_leg_l = parts["leg_l"]
	_leg_r = parts["leg_r"]
	# belongings move to the new character
	for item in [_player_umbrella, _player_phone, _player_flag, _player_card,
			_player_hose, _player_model_train, _oh_my_god_label, _aa_label,
			_good_job_label,
			_good_job_thumb, _oh_my_god_mouth,
			_login_item_label]:
		if item != null and is_instance_valid(item):
			item.reparent(_visual)
	old_visual.queue_free()
	var cfg := ConfigFile.new()
	cfg.set_value("player", "character", _character_index)
	cfg.save("user://player_character.cfg")
	_show_prompt("🧑 プレイキャラ：%s（Tabで変更）" % preset["name"], 3.5)
	_play_sfx("chime", -6.0)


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
		var umbrella := Node3D.new()
		umbrella.position = Vector3(0.45, 1.35, 0)
		umbrella.visible = false
		root.add_child(umbrella)
		_cylinder(umbrella, 0.035, 1.15, Vector3(0, 0.45, 0),
			Color(0.35, 0.3, 0.28))
		_sphere(umbrella, 0.95, Vector3(0, 1.05, 0),
			shirts[(i + 3) % shirts.size()], Vector3(1, 0.28, 1))
		_npcs.append({
			"umbrella": umbrella,
			"root": root, "arm_l": parts["arm_l"], "arm_r": parts["arm_r"],
			"leg_l": parts["leg_l"], "leg_r": parts["leg_r"],
			"target": NPC_WAYPOINTS[_rng.randi() % NPC_WAYPOINTS.size()],
			"speed": _rng.randf_range(1.5, 2.4) if child else _rng.randf_range(1.0, 1.7),
			"phase": _rng.randf() * TAU, "wait": 0.0, "area": 0,
			"walk_route": [],
			"route": [], "route_index": 0, "exited": false, "boarded": false,
		})


func _animate_npc(npc: Dictionary, delta: float, speed: float) -> void:
	npc["phase"] = float(npc["phase"]) + delta * speed * 3.4
	var swing := sin(float(npc["phase"])) * 0.6
	(npc["arm_l"] as Node3D).rotation.x = swing
	(npc["arm_r"] as Node3D).rotation.x = -2.35 \
		if _weather_rain_amount() > 0.0 else -swing
	(npc["leg_l"] as Node3D).rotation.x = -swing
	(npc["leg_r"] as Node3D).rotation.x = swing
	# keep the walker's ground height (e.g. station platform 0.9)
	# instead of resetting it to park ground every frame
	(npc["root"] as Node3D).position.y = float(npc.get("base_y", 0.0)) \
		+ absf(sin(float(npc["phase"]))) * 0.05


func _steer_around_fountain(pos: Vector3, dir: Vector3,
		root: Node3D = null) -> Vector3:
	# Only steer when the straight path would actually hit the
	# fountain, and pass close by its rim: visitors used to orbit
	# it in a wide circle even when their path missed it.
	var offset := Vector2(pos.x, pos.z - 18.0)
	var dist := offset.length()
	var heading := Vector2(dir.x, dir.z)
	var ahead := -offset.dot(heading)
	var perp := absf(offset.x * heading.y - offset.y * heading.x)
	if dist > 8.0 or dist < 0.01 or ahead <= 0.0 or perp >= 5.9:
		if root != null and root.has_meta("fountain_side"):
			root.remove_meta("fountain_side")
		return dir
	var outward := offset / dist
	var side := 0.0
	if root != null and root.has_meta("fountain_side"):
		side = float(root.get_meta("fountain_side"))
	if side == 0.0:
		var probe := Vector2(-outward.y, outward.x)
		side = 1.0 if probe.dot(heading) >= 0.0 else -1.0
		if absf(probe.dot(heading)) < 0.05:
			side = 1.0 if pos.x >= 0.0 else -1.0
		if root != null:
			root.set_meta("fountain_side", side)
	var tangent := Vector2(-outward.y, outward.x) * side
	var strength := clampf((8.0 - dist) / 2.5, 0.0, 1.0)
	var orbit := tangent + outward * clampf((6.0 - dist) / 1.5, -0.3, 1.0)
	var blended := (heading * (1.0 - strength)
		+ orbit.normalized() * strength * 1.2).normalized()
	return Vector3(blended.x, 0, blended.y)


func _avoid_fountain(root: Node3D) -> void:
	# visitors steer around the central fountain instead of walking
	# through it: push anyone inside its rim back out radially
	var offset := Vector2(root.position.x, root.position.z - 18.0)
	var dist := offset.length()
	if dist < 5.6:
		if dist < 0.01:
			offset = Vector2(0, 1)
			dist = 1.0
		var pushed := offset / dist * 5.6
		root.position.x = pushed.x
		root.position.z = 18.0 + pushed.y


func _toggle_hide_seek() -> bool:
	if _state != "play" or _closing or _closed:
		return false
	if _player.global_position.distance_to(Vector3(-14, 0, 1004)) <= 3.5:
		return _toggle_hide_player()
	if _player.global_position.distance_to(Vector3(-20, 0, 1004)) > 4.0:
		return false
	if _hide_seek_active:
		_end_hide_seek("かくれんぼをやめました")
		return true
	_hide_seek_active = true
	_hide_seek_found = 0
	_hide_seek_timer = 0.0
	_hide_seek_hiders.clear()
	var spots := HIDE_SPOTS.duplicate()
	spots.shuffle()
	for i in mini(5, _npcs.size()):
		_hide_seek_hiders.append(i)
		var npc := _npcs[i]
		(npc["root"] as Node3D).position = spots[i]
		(npc["root"] as Node3D).visible = true
		npc["wait"] = 9999.0
		npc["hidden"] = true
	_show_prompt("🙈 かくれんぼタイム！ 園内に隠れた5人を探してね（3分）", 7.0)
	_play_sfx("chime", -4.0)
	return true


func _toggle_hide_player() -> bool:
	if _hide_player_active:
		_end_hide_player("かくれんぼをやめました")
		return true
	if _hide_seek_active:
		_end_hide_seek("さがす側をやめました")
	_hide_player_active = true
	_hide_player_timer = 0.0
	_hide_seeker_spot = 0
	var seeker := _npcs[5]
	(seeker["root"] as Node3D).position = Vector3(-20, 0, 1004)
	(seeker["root"] as Node3D).visible = true
	seeker["wait"] = 9999.0
	_show_prompt("🙈 かくれる側！ 30秒で隠れてね。90秒見つからなければ勝ち", 7.0)
	_play_sfx("chime", -4.0)
	return true


func _end_hide_player(message: String) -> void:
	_hide_player_active = false
	if _npcs.size() > 5:
		_npcs[5]["wait"] = 0.0
		_npcs[5]["target"] = NPC_WAYPOINTS[
			_rng.randi() % NPC_WAYPOINTS.size()]
	_show_prompt(message, 6.0)


func _update_hide_player(delta: float) -> void:
	if not _hide_player_active or _npcs.size() <= 5:
		return
	_hide_player_timer += delta
	var seeker := _npcs[5]
	var root := seeker["root"] as Node3D
	if _hide_player_timer < 30.0:
		(npc_arms_up(seeker))
		if int(_hide_player_timer) != int(_hide_player_timer - delta):
			_show_prompt("🙈 %d… 隠れてね" % (30 - int(_hide_player_timer)), 1.2)
		return
	if _hide_player_timer > 120.0:
		_launch_fireworks()
		_end_hide_player("🎉 90秒隠れ切った！ あなたの勝ち")
		return
	var spots: Array = HIDE_SPOTS.duplicate()
	spots.append(Vector3(0, 0, 18))
	spots.append(Vector3(0, 0, 44))
	var goal: Vector3 = spots[_hide_seeker_spot % spots.size()]
	var to_goal := goal - root.position
	to_goal.y = 0.0
	if to_goal.length() < 1.5:
		_hide_seeker_spot += 1
	else:
		var dir := _loco_dir(root.position, goal, root)
		if dir != Vector3.ZERO:
			root.position += dir * 3.4 * delta
			_avoid_fountain(root)
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(dir.x, dir.z), delta * 5.0)
			_animate_npc(seeker, delta, 3.4)
	if _player.global_position.distance_to(root.position) < 4.0:
		_end_hide_player("👀 見つかった！ %d秒隠れられたよ"
			% int(_hide_player_timer - 30.0))


func npc_arms_up(npc: Dictionary) -> void:
	(npc["arm_l"] as Node3D).rotation.x = -2.6
	(npc["arm_r"] as Node3D).rotation.x = -2.6


func _end_hide_seek(message: String) -> void:
	_hide_seek_active = false
	for i in _hide_seek_hiders:
		if i < _npcs.size():
			_npcs[i]["wait"] = 0.0
			_npcs[i]["hidden"] = false
			_npcs[i]["target"] = NPC_WAYPOINTS[
				_rng.randi() % NPC_WAYPOINTS.size()]
	_hide_seek_hiders.clear()
	_show_prompt(message, 6.0)


func _update_hide_seek(delta: float) -> void:
	if not _hide_seek_active:
		return
	_hide_seek_timer += delta
	if _hide_seek_timer > 180.0:
		_end_hide_seek("⏰ 時間切れ！ %d人見つけたよ" % _hide_seek_found)
		return
	for i in _hide_seek_hiders.duplicate():
		var npc := _npcs[i]
		if not bool(npc.get("hidden", false)):
			continue
		var root := npc["root"] as Node3D
		if _player.global_position.distance_to(root.position) < 3.0:
			npc["hidden"] = false
			npc["wait"] = 0.0
			_hide_seek_found += 1
			root.position.y = 0.6
			_play_sfx("chime", -4.0)
			if _hide_seek_found >= 5:
				_launch_fireworks()
				_end_hide_seek("🎉 全員見つけた！ %d秒でした"
					% int(_hide_seek_timer))
				return
			_show_prompt("👀 見つけた！ あと%d人（%d秒）" % [
				5 - _hide_seek_found, int(_hide_seek_timer)], 4.0)


func _npc_avoid_vehicle(npc: Dictionary, delta: float) -> bool:
	# A moving car/motorcycle is coming: step aside out of its path
	# and wait there; once it has passed, normal walking resumes.
	var node: Node3D = null
	var speed := 0.0
	if _vehicle_kind != "" and absf(_vehicle_speed) >= 1.0:
		node = _vehicle_node(_vehicle_kind)
		speed = _vehicle_speed
	else:
		for vc in _visitor_cars:
			if absf(float(vc["speed"])) < 0.5:
				continue  # parked cars do not block walkers
			var vnode := vc["node"] as Node3D
			if (npc["root"] as Node3D).position.distance_to(vnode.position) < 11.0:
				node = vnode
				speed = float(vc["speed"])
				break
	if node == null:
		return false
	var root := npc["root"] as Node3D
	var to_npc := root.position - node.position
	to_npc.y = 0.0
	var dist := to_npc.length()
	if dist > 11.0:
		return false
	var forward := node.transform.basis.z * signf(speed)
	forward.y = 0.0
	forward = forward.normalized()
	var ahead := to_npc.dot(forward)
	if ahead < -2.5:
		return false  # it has already passed
	var side := Vector3(-forward.z, 0, forward.x)
	var lateral := to_npc.dot(side)
	if absf(lateral) > 3.2 and ahead > 2.0:
		return false  # already clear of the path
	var step_dir := side * (1.0 if lateral >= 0.0 else -1.0)
	root.position += step_dir * 3.4 * delta
	root.rotation.y = lerp_angle(root.rotation.y,
		atan2(-to_npc.x, -to_npc.z), delta * 6.0)
	_animate_npc(npc, delta, 3.4)
	return true


func _seed_town_visitors() -> void:
	# a few visitors start in town and at ゆうえんちこうえん, so
	# they can ride the bus to ゆうえんち入口 while the park is open
	var spots := [[13, 3, Vector3(-13, 0, 1932)],
		[14, 3, Vector3(20, 0, 1956)],
		[15, 2, Vector3(-38, 0, 1004)]]
	for spot in spots:
		if int(spot[0]) >= _npcs.size():
			continue
		var npc := _npcs[int(spot[0])]
		(npc["root"] as Node3D).position = spot[2]
		(npc["root"] as Node3D).visible = true
		npc["area"] = int(spot[1])
		npc["walk_route"] = []
		npc["bus_waiting"] = -1
		npc["base_y"] = 0.0
		var points := _area_waypoints(int(spot[1]))
		npc["target"] = points[_rng.randi() % points.size()]


func _bus_ticket_machine_pos(stop_i: int) -> Vector3:
	return BUS_STOPS[stop_i] + Vector3(1.8, 0, -1.4)


func _buy_bus_ticket(ni: int, stop_i: int, dest_i: int) -> void:
	if bool(_npcs[ni].get("bus_ticket", false)):
		return
	_npcs[ni]["bus_ticket"] = true
	_bus_chat_queue.append(
		"💬 お客さん「%sで切符を買いました（%sゆき）」" % [
			BUS_DESTS[stop_i], BUS_DESTS[dest_i]])


func _try_bus_ticket_machine() -> bool:
	if _state != "play" or _vehicle_kind != "" or _in_bus_kind != "":
		return false
	for stop_i in BUS_STOPS.size():
		if _player.global_position.distance_to(
				_bus_ticket_machine_pos(stop_i)) < 2.3:
			_player_bus_tickets += 1
			_play_sfx("chime", -5.0)
			_show_prompt("🎫 %sでバスの切符を買いました（%d枚）" % [
				BUS_DESTS[stop_i], _player_bus_tickets], 3.5)
			return true
	return false


func _assign_bus_waiter() -> bool:
	# while the park is open, a visitor in town or at the playground
	# heads for the bus stop to ride to ゆうえんち入口
	if _closing or _closed:
		return false
	var candidates: Array[int] = []
	for i in _npcs.size():
		if i in _bus_passengers or i in _route_bus_passengers \
				or i in _car_passengers:
			continue
		var npc := _npcs[i]
		if int(npc.get("area", 0)) in [2, 3, 4] \
				and int(npc.get("bus_waiting", -1)) < 0 \
				and (npc["root"] as Node3D).visible:
			candidates.append(i)
	if candidates.is_empty():
		return false
	var ni := candidates[_rng.randi() % candidates.size()]
	var npc2 := _npcs[ni]
	var stop_i := int(npc2["area"])
	var slot := 0
	for other in _npcs:
		if int(other.get("bus_waiting", -1)) == stop_i:
			slot += 1
	npc2["bus_waiting"] = stop_i
	npc2["bus_ticket"] = false
	npc2["walk_route"] = [_bus_ticket_machine_pos(stop_i)
		+ Vector3(0, 0, 0.9),
		BUS_STOPS[stop_i] + Vector3(-float(slot) * 1.2, 0, 1.5)]
	npc2["wait"] = 0.0
	return true


func _update_npcs(delta: float) -> void:
	if not _closing and not _closed:
		_bus_wait_assign_t -= delta
		if _bus_wait_assign_t <= 0.0:
			_bus_wait_assign_t = 15.0
			_assign_bus_waiter()
	for npc_i in _npcs.size():
		if npc_i in _car_passengers or npc_i in _bus_passengers \
				or npc_i in _route_bus_passengers:
			continue
		var npc := _npcs[npc_i]
		var root := npc["root"] as Node3D
		if _quake_stage == "shaking" and not _closing and not _closed:
			# visitors stop where they are and cover their heads
			(npc["arm_l"] as Node3D).rotation.x = -2.6
			(npc["arm_r"] as Node3D).rotation.x = -2.6
			(npc["leg_l"] as Node3D).rotation.x = 0.0
			(npc["leg_r"] as Node3D).rotation.x = 0.0
			continue
		if (_evacuating or _evac_returning) and not _closing and not _closed:
			_evac_move(npc, delta)
			continue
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
				if int(npc.get("bus_queue", -1)) >= 0 \
						and int(npc["route_index"]) >= route.size() - 1:
					# at their place in the bus queue: stand and
					# wait for the bus, facing the stop
					_buy_bus_ticket(npc_i, 0, 3)
					root.position = goal
					root.rotation.y = lerp_angle(root.rotation.y,
						PI / 2.0, delta * 5.0)
					(npc["arm_l"] as Node3D).rotation.x = 0.0
					(npc["arm_r"] as Node3D).rotation.x = -2.35 \
						if _weather_rain_amount() > 0.0 else 0.0
					(npc["leg_l"] as Node3D).rotation.x = 0.0
					(npc["leg_r"] as Node3D).rotation.x = 0.0
					continue
				npc["route_index"] = int(npc["route_index"]) + 1
				if int(npc["route_index"]) >= route.size():
					# reached their car/motorcycle: get in and drive home
					npc["exited"] = true
					root.visible = false
					var ride := _make_simple_car(
						Color(0.4, 0.6, 0.9)) if npc_i % 2 == 0 \
						else _make_simple_bike(Color(0.85, 0.45, 0.3))
					ride.position = root.position
					ride.rotation.y = 0.0
					_box(ride, Vector3(0.5, 0.65, 0.4),
						Vector3(-0.45, 1.15, 0.15), Color(0.6, 0.7, 0.9))
					_sphere(ride, 0.27, Vector3(-0.45, 1.72, 0.15),
						Color(0.98, 0.82, 0.68))
					_departures.append({"node": ride, "speed": 0.0})
				continue
			if _npc_avoid_vehicle(npc, delta):
				continue
			var home_dir := _loco_dir(root.position, goal, root)
			if home_dir == Vector3.ZERO:
				# wait at the crossing for the locomotive
				(npc["leg_l"] as Node3D).rotation.x = 0.0
				(npc["leg_r"] as Node3D).rotation.x = 0.0
				continue
			var home_speed := 4.2
			root.position += home_dir * home_speed * delta
			_avoid_fountain(root)
			npc["base_y"] = move_toward(
				float(npc.get("base_y", 0.0)), goal.y, delta * 3.0)
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(home_dir.x, home_dir.z), delta * 5.0)
			_animate_npc(npc, delta, home_speed)
			continue
		if int(npc.get("bus_waiting", -1)) >= 0 \
				and (npc.get("walk_route", []) as Array).is_empty():
			# waiting at the bus stop for the ride to the entrance
			root.rotation.y = lerp_angle(root.rotation.y,
				PI / 2.0, delta * 5.0)
			(npc["arm_l"] as Node3D).rotation.x = 0.0
			(npc["arm_r"] as Node3D).rotation.x = -2.35 \
				if _weather_rain_amount() > 0.0 else 0.0
			(npc["leg_l"] as Node3D).rotation.x = 0.0
			(npc["leg_r"] as Node3D).rotation.x = 0.0
			continue
		if float(npc["wait"]) > 0.0:
			npc["wait"] = float(npc["wait"]) - delta
			continue
		var walk_route: Array = npc.get("walk_route", [])
		var target: Vector3 = walk_route[0] if not walk_route.is_empty() \
			else npc["target"]
		var to_target := target - root.position
		to_target.y = 0
		if to_target.length() < 1.2:
			if not walk_route.is_empty():
				walk_route.pop_front()
				npc["walk_route"] = walk_route
				var wait_stop := int(npc.get("bus_waiting", -1))
				if wait_stop >= 0 and root.position.distance_to(
						_bus_ticket_machine_pos(wait_stop)) < 2.0:
					_buy_bus_ticket(npc_i, wait_stop, 0)
			var area_points := _area_waypoints(int(npc.get("area", 0)))
			npc["target"] = area_points[_rng.randi() % area_points.size()]
			npc["wait"] = _rng.randf_range(0.0, 3.5)
			continue
		if _npc_avoid_vehicle(npc, delta):
			continue
		var dir := _loco_dir(root.position, target, root)
		if dir == Vector3.ZERO:
			(npc["leg_l"] as Node3D).rotation.x = 0.0
			(npc["leg_r"] as Node3D).rotation.x = 0.0
			continue
		root.position += dir * float(npc["speed"]) * delta
		_avoid_fountain(root)
		root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
		_animate_npc(npc, delta, float(npc["speed"]))


func _build_janitor() -> void:
	# cleaning staff who patrols the toilets: men's room, women's room
	# and the multifunction room in turn, mopping in each, then loops
	var parts := _build_character(self, Color(0.25, 0.65, 0.6),
		Color(0.2, 0.3, 0.45), false)
	var root: Node3D = parts["root"]
	root.position = Vector3(25, 0, 42.5)
	# cap and apron so the uniform reads as staff
	_cylinder(root, 0.34, 0.16, Vector3(0, 1.98, 0), Color(0.2, 0.5, 0.48))
	_box(root, Vector3(0.55, 0.08, 0.4), Vector3(0, 1.9, 0.32), Color(0.2, 0.5, 0.48))
	_box(root, Vector3(0.72, 0.95, 0.08), Vector3(0, 0.95, 0.3), Color(0.95, 0.97, 0.95))
	# mop in the right hand
	var mop := Node3D.new()
	mop.position = Vector3(0.55, 1.05, 0.25)
	mop.rotation.z = 0.5
	root.add_child(mop)
	_cylinder(mop, 0.035, 1.5, Vector3(0, -0.35, 0), Color(0.65, 0.5, 0.35))
	_sphere(mop, 0.24, Vector3(0, -1.08, 0), Color(0.9, 0.94, 0.98), Vector3(1, 0.75, 1))
	# cleaning cart pushed ahead: bucket, bottles and a sign
	var cart := Node3D.new()
	cart.position = Vector3(0, 0, 0.95)
	root.add_child(cart)
	_box(cart, Vector3(0.85, 0.75, 0.6), Vector3(0, 0.55, 0), Color(0.95, 0.75, 0.25))
	_cylinder(cart, 0.3, 0.45, Vector3(-0.15, 1.05, 0), Color(0.4, 0.7, 0.95))
	for bx in [0.22, 0.38]:
		_cylinder(cart, 0.07, 0.34, Vector3(bx, 1.08, 0.12), Color(0.5, 0.85, 0.55))
	for wx in [-0.32, 0.32]:
		for wz in [-0.22, 0.22]:
			var wheel := _cylinder(cart, 0.13, 0.08, Vector3(wx, 0.13, wz),
				Color(0.25, 0.25, 0.3))
			wheel.rotation.z = PI / 2.0
	_sign("そうじ中", Vector3(0, 1.55, 0.32), Color(0.2, 0.55, 0.5), cart, 0.42)
	_janitor = {
		"root": root, "arm_l": parts["arm_l"], "arm_r": parts["arm_r"],
		"leg_l": parts["leg_l"], "leg_r": parts["leg_r"], "mop": mop,
		"route": [
			[Vector3(20, 0, 42.5), 0.0], [Vector3(19.6, 0, 38.6), 0.0],
			[Vector3(19.2, 0, 36.6), 6.0], [Vector3(19.6, 0, 38.6), 0.0],
			[Vector3(20, 0, 42.5), 0.0], [Vector3(25, 0, 42.5), 0.0],
			[Vector3(24.2, 0, 38.6), 0.0], [Vector3(25, 0, 36.9), 6.0],
			[Vector3(24.2, 0, 38.6), 0.0], [Vector3(25, 0, 42.5), 0.0],
			[Vector3(30.25, 0, 42.5), 0.0], [Vector3(30.25, 0, 38.6), 0.0],
			[Vector3(30.4, 0, 36.7), 6.0], [Vector3(30.25, 0, 38.6), 0.0],
			[Vector3(30.25, 0, 42.5), 2.0], [Vector3(25, 0, 42.5), 2.0],
		],
		"index": 0, "clean": 0.0, "phase": 0.0, "home": false,
	}


func _update_janitor(delta: float) -> void:
	if _janitor.is_empty():
		return
	var root := _janitor["root"] as Node3D
	if String(_janitor.get("bus_state", "")) in ["waiting", "aboard"]:
		return
	if _closing or _closed:
		# staff head home through the gate with everyone else
		if bool(_janitor["home"]):
			return
		var gate := Vector3(2.5, 0, 53)
		var to_gate := gate - root.position
		to_gate.y = 0
		if to_gate.length() < 0.8:
			_janitor["home"] = true
			root.visible = false
			return
		var home_dir := to_gate.normalized()
		root.position += home_dir * 3.4 * delta
		root.rotation.y = lerp_angle(root.rotation.y,
			atan2(home_dir.x, home_dir.z), delta * 5.0)
		_animate_npc(_janitor, delta, 3.4)
		return
	if _quake_stage == "shaking":
		(_janitor["arm_l"] as Node3D).rotation.x = -2.6
		(_janitor["arm_r"] as Node3D).rotation.x = -2.6
		return
	if _evacuating or _evac_returning:
		if _evac_move(_janitor, delta, 3.8) and _evac_returning:
			_janitor["index"] = 0
			_janitor["clean"] = 0.0
		return
	if bool(_janitor["home"]) or String(_janitor.get("bus_state", "")) == "done":
		_janitor["bus_state"] = ""
		_janitor["home"] = false
		root.visible = true
		root.position = Vector3(25, 0, 42.5)
		_janitor["index"] = 0
		_janitor["clean"] = 0.0
	if float(_janitor["clean"]) > 0.0 and root.position.z < 39.5:
		# if the player locks this room mid-clean, stop and head out
		var janitor_room := "男性用" if root.position.x < 22.5 else \
			("女性用" if root.position.x < 27.5 else "多機能トイレ")
		if _toilet_room_occupied(janitor_room):
			_janitor["clean"] = 0.0
	if float(_janitor["clean"]) > 0.0:
		# mopping on the spot: mop sweeps side to side
		_janitor["clean"] = float(_janitor["clean"]) - delta
		_janitor["phase"] = float(_janitor["phase"]) + delta * 5.0
		var sweep := sin(float(_janitor["phase"])) * 0.55
		(_janitor["mop"] as Node3D).rotation.z = 0.5 + sweep
		(_janitor["arm_r"] as Node3D).rotation.x = sweep * 0.8
		(_janitor["arm_l"] as Node3D).rotation.x = -sweep * 0.5
		root.rotation.y += sin(float(_janitor["phase"]) * 0.5) * delta * 0.6
		return
	var route: Array = _janitor["route"]
	var step: Array = route[int(_janitor["index"])]
	var goal: Vector3 = step[0]
	# never enter a room the player has locked: wait outside, and if
	# already inside when it was locked, head back out first
	var goal_room := ""
	if goal.z < 39.5:
		goal_room = "男性用" if goal.x < 22.5 else \
			("女性用" if goal.x < 27.5 else "多機能トイレ")
	if goal_room != "" and _toilet_room_occupied(goal_room):
		if root.position.z < 39.5:
			var exit_pos := Vector3(root.position.x, 0, 42.5)
			var to_exit := exit_pos - root.position
			to_exit.y = 0
			var exit_dir := to_exit.normalized()
			root.position += exit_dir * 1.7 * delta
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(exit_dir.x, exit_dir.z), delta * 5.0)
			_animate_npc(_janitor, delta, 1.7)
		return
	var to_goal := goal - root.position
	to_goal.y = 0
	if to_goal.length() < 0.45:
		_janitor["clean"] = float(step[1])
		_janitor["index"] = (int(_janitor["index"]) + 1) % route.size()
		return
	var dir := to_goal.normalized()
	root.position += dir * 1.7 * delta
	root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	_animate_npc(_janitor, delta, 1.7)
	(_janitor["mop"] as Node3D).rotation.z = 0.5


# ---------------------------------------------------------------- earthquake
func _build_fire() -> void:
	# flames and smoke over the west restaurant, fire truck from town
	_fire_node = Node3D.new()
	_fire_node.position = Vector3(-47, 4.2, 10)
	_fire_node.visible = false
	add_child(_fire_node)
	for i in 14:
		var flame := _sphere(_fire_node, _rng.randf_range(0.7, 1.3),
			Vector3(_rng.randf_range(-4.5, 4.5), _rng.randf_range(0.8, 3.2),
				_rng.randf_range(-3.0, 3.0)),
			Color(0.98, 0.45, 0.12) if i % 2 == 0 else Color(0.99, 0.75, 0.2),
			Vector3(0.8, 1.5, 0.8))
		_fire_flames.append(flame)
	for i in 8:
		var smoke := _sphere(_fire_node, _rng.randf_range(1.0, 1.8),
			Vector3(_rng.randf_range(-3.5, 3.5), 3.5 + i * 1.1,
				_rng.randf_range(-2.5, 2.5)), Color(0.35, 0.35, 0.38, 0.85))
		_fire_smoke.append(smoke)
	_sign("🔥 火事！", Vector3(0, 5.5, 0), Color(0.9, 0.25, 0.15),
		_fire_node, 1.0)
	# fire truck
	_fire_truck = Node3D.new()
	_fire_truck.visible = false
	add_child(_fire_truck)
	_box(_fire_truck, Vector3(2.4, 1.6, 5.6), Vector3(0, 1.15, -0.6),
		Color(0.9, 0.2, 0.18))
	_box(_fire_truck, Vector3(2.3, 1.5, 1.9), Vector3(0, 1.25, 3.1),
		Color(0.95, 0.3, 0.25))
	_box(_fire_truck, Vector3(2.0, 0.8, 0.1), Vector3(0, 1.55, 4.08),
		Color(0.65, 0.85, 0.98), true)
	_box(_fire_truck, Vector3(0.5, 0.35, 4.6), Vector3(0, 2.25, -0.6),
		Color(0.85, 0.85, 0.88))
	for wx in [-1.15, 1.15]:
		for wz in [-2.2, 2.6]:
			var wheel := _cylinder(_fire_truck, 0.55, 0.35,
				Vector3(wx, 0.55, wz), Color(0.15, 0.15, 0.18))
			wheel.rotation.z = PI / 2.0
	_sign("🚒 消防車", Vector3(0, 3.1, 0), Color(0.9, 0.25, 0.2),
		_fire_truck, 0.7)
	# water stream: blue spheres from truck toward the flames
	_fire_water = Node3D.new()
	_fire_water.visible = false
	add_child(_fire_water)
	for i in 16:
		var drop := _sphere(_fire_water, 0.32, Vector3.ZERO,
			Color(0.45, 0.75, 0.98))
		_fire_drops.append(drop)
	# two firefighters beside the truck
	for i in 2:
		var parts := _build_character(self, Color(0.25, 0.3, 0.55),
			Color(0.2, 0.22, 0.35), false)
		var root: Node3D = parts["root"]
		root.visible = false
		_cylinder(root, 0.36, 0.22, Vector3(0, 2.0, 0), Color(0.95, 0.8, 0.25))
		_firefighters.append({"root": root, "arm_l": parts["arm_l"],
			"arm_r": parts["arm_r"], "leg_l": parts["leg_l"],
			"leg_r": parts["leg_r"], "phase": 0.0})


func _start_fire() -> bool:
	if _fire_stage != "" or _closing or _closed:
		if _fire_stage != "":
			_show_prompt("🔥 火事の対応中です", 3.0)
		return false
	_fire_stage = "burning"
	_fire_timer = 0.0
	_fire_route_index = 0
	_fire_node.visible = true
	_fire_truck.visible = true
	_fire_truck.position = Vector3(0, 0, 1972)
	_fire_truck.rotation.y = PI
	for i in _firefighters.size():
		var root := _firefighters[i]["root"] as Node3D
		root.visible = true
		root.position = Vector3(2.0 + i * 1.6, 0, 1972)
	_bus_chat_queue.append("💬 なるべく姿勢を低くしてください")
	_start_evacuation("🔥 火事です！ 遊園地の中の人はゆうえんちこうえんに避難してください！")
	_play_sfx("alert", -4.0)
	_tv_news_update()
	return true


func _update_fire(delta: float) -> void:
	if _fire_stage == "":
		if not _autotest and not _closing and not _closed:
			_fire_next -= delta
			if _fire_next <= 0.0:
				_fire_next = _rng.randf_range(900.0, 1500.0)
				_start_fire()
		return
	_fire_timer += delta
	if _hose_out and _fire_stage != "extinguishing" \
			and _player.global_position.distance_to(
				Vector3(-47, 0, 10)) < 26.0:
		# spraying the fire with the hose puts it out much faster
		_fire_timer += delta * 3.0
	# flames flicker and smoke rises
	for i in _fire_flames.size():
		var flame := _fire_flames[i]
		var shrink := 1.0
		if _fire_stage == "extinguishing":
			shrink = clampf(1.0 - _fire_timer / 30.0, 0.15, 1.0)
		flame.scale = Vector3(1.1, 2.0, 1.1) * shrink \
			* (0.85 + 0.3 * sin(_elapsed * 9.0 + i * 1.7))
	for i in _fire_smoke.size():
		var smoke := _fire_smoke[i]
		smoke.position.y += delta * 1.6
		smoke.position.x += delta * 0.7
		if smoke.position.y > 13.0:
			smoke.position.y = 3.5
			smoke.position.x = _rng.randf_range(-3.5, 3.5)
	if _quake_banner != null:
		_quake_banner.text = "🔥 火事です！ ゆうえんちこうえんに避難中" \
			if _fire_stage == "burning" else "🚒 消防車が消火中です"
		_quake_banner.visible = true
	if _fire_stage == "burning":
		# truck drives from town through the gate to the restaurant
		var route := [Vector3(0, 0, 1940), Vector3(0, 0, 100),
			Vector3(0, 0, 62), Vector3(-12, 0, 44), Vector3(-28, 0, 26),
			Vector3(-36, 0, 16)]
		if _fire_route_index < route.size():
			var goal: Vector3 = route[_fire_route_index]
			var to_goal := goal - _fire_truck.position
			to_goal.y = 0.0
			if to_goal.length() < 1.2:
				_fire_route_index += 1
			else:
				var dir := to_goal.normalized()
				_fire_truck.position += dir * 11.0 * delta
				_fire_truck.rotation.y = lerp_angle(_fire_truck.rotation.y,
					atan2(dir.x, dir.z), delta * 4.0)
			for i in _firefighters.size():
				var root := _firefighters[i]["root"] as Node3D
				root.position = _fire_truck.position + Vector3(2.0 + i * 1.6, 0, 0)
		else:
			_fire_stage = "extinguishing"
			_fire_timer = 0.0
			_fire_water.visible = true
			_show_prompt("🚒 消防車が着きました。放水開始！", 5.0)
			_play_sfx("chime", -5.0)
			_tv_news_update()
	elif _fire_stage == "extinguishing":
		# water arc from the truck to the flames
		var from := _fire_truck.position + Vector3(0, 2.4, 0)
		var to := Vector3(-47, 5.5, 10)
		for i in _fire_drops.size():
			var t := fmod(_elapsed * 0.9 + i / float(_fire_drops.size()), 1.0)
			var pos := from.lerp(to, t)
			pos.y += sin(t * PI) * 4.0
			_fire_drops[i].position = pos
		for i in _firefighters.size():
			var ff := _firefighters[i]
			var root := ff["root"] as Node3D
			root.position = _fire_truck.position + Vector3(-2.2 + i * 1.8, 0, 2.5)
			root.rotation.y = atan2(-47.0 - root.position.x, 10.0 - root.position.z)
			(ff["arm_l"] as Node3D).rotation.x = -1.2
			(ff["arm_r"] as Node3D).rotation.x = -1.2
		if _fire_timer >= 30.0:
			_fire_stage = ""
			_fire_node.visible = false
			_fire_water.visible = false
			_fire_truck.visible = false
			for ff in _firefighters:
				(ff["root"] as Node3D).visible = false
			if _quake_banner != null and _quake_stage == "":
				_quake_banner.visible = false
			_start_evac_return()
			_show_prompt("✅ 火は消えました。消防車が帰ります", 6.0)
			_play_sfx("depart", -6.0)
			_tv_news_update()


func _build_quake_inspector() -> void:
	# safety inspector stationed by the entrance. After an earthquake
	# they jog a fixed route around the park, checking each structure
	# for anything collapsed, then report before trains resume.
	var parts := _build_character(self, Color(0.98, 0.55, 0.15),
		Color(0.18, 0.25, 0.45), false)
	var root: Node3D = parts["root"]
	root.position = Vector3(6, 0, 48)
	root.rotation.y = PI
	# yellow helmet and reflective vest stripes
	_sphere(root, 0.38, Vector3(0, 1.86, 0), Color(0.98, 0.82, 0.2),
		Vector3(1, 0.62, 1))
	_cylinder(root, 0.44, 0.07, Vector3(0, 1.78, 0), Color(0.98, 0.82, 0.2))
	_box(root, Vector3(0.72, 0.12, 0.08), Vector3(0, 1.12, 0.31),
		Color(0.92, 0.95, 0.98), true)
	_box(root, Vector3(0.72, 0.12, 0.08), Vector3(0, 0.82, 0.31),
		Color(0.92, 0.95, 0.98), true)
	# clipboard in the left hand
	var clipboard := _box(root, Vector3(0.42, 0.55, 0.06),
		Vector3(-0.55, 1.05, 0.28), Color(0.55, 0.38, 0.25))
	clipboard.rotation.z = 0.15
	_box(root, Vector3(0.34, 0.44, 0.02), Vector3(-0.55, 1.06, 0.32),
		Color(0.98, 0.98, 0.95))
	var sign := _sign("🔍 点検係", Vector3(0, 2.55, 0),
		Color(0.85, 0.42, 0.12), root, 0.45)
	_quake_inspector = {
		"root": root, "arm_l": parts["arm_l"], "arm_r": parts["arm_r"],
		"leg_l": parts["leg_l"], "leg_r": parts["leg_r"],
		"sign": sign, "phase": 0.0, "home": Vector3(6, 0, 48),
	}
	_quake_route = [
		[Vector3(0, 0, 48), "入口アーチ", 1.4],
		[Vector3(0, 0, 32), "", 0.0],
		[Vector3(4.7, 0, 31), "園内案内板", 2.2],
		[Vector3(0, 0, 27), "中央広場・噴水", 1.4],
		[Vector3(-9, 0, 24), "", 0.0],
		[Vector3(-22, 0, 18), "メリーゴーラウンド", 1.4],
		[Vector3(-9, 0, 12), "", 0.0],
		[Vector3(0, 0, 6), "", 0.0],
		[Vector3(0, 0, -14), "", 0.0],
		[Vector3(0, 0, -24), "", 0.0],
		[Vector3(-18, 0, -24), "", 0.0],
		[Vector3(-18, 0, -29.5), "ジェットコースター", 1.4],
		[Vector3(-18, 0, -24), "", 0.0],
		[Vector3(0, 0, -24), "", 0.0],
		[Vector3(17, 0, -24), "", 0.0],
		[Vector3(17, 0, -41), "", 0.0],
		[Vector3(34, 0, -41), "かんらんしゃ", 1.4],
		[Vector3(17, 0, -41), "", 0.0],
		[Vector3(17, 0, -24), "", 0.0],
		[Vector3(34, 0, -24), "", 0.0],
		[Vector3(34, 0, -14), "ブランコ塔", 1.2],
		[Vector3(34, 0, 6), "", 0.0],
		[Vector3(34, 0, 18), "ティーカップ", 1.2],
		[Vector3(34, 0, 43), "", 0.0],
		[Vector3(25, 0, 43), "トイレ", 1.4],
		[Vector3(16, 0, 43), "", 0.0],
		[Vector3(0, 0, 46), "", 0.0],
		[Vector3(0, 0, 57), "", 0.0],
		[Vector3(-13, 0, 65), "", 0.0],
		[Vector3(-11.3, 0, 65), "", 0.0],
		[Vector3(-9, 0.7, 65), "", 0.0],
		[Vector3(-5, 3.4, 65), "", 0.0],
		[Vector3(1.2, RAIL_ELEV + 0.9, 65), "", 0.0],
		[Vector3(3.2, RAIL_ELEV + 0.9, 72), "ゆうえんち駅・線路", 1.6],
		[Vector3(3.2, RAIL_ELEV + 0.9, 65), "", 0.0],
		[Vector3(1.2, RAIL_ELEV + 0.9, 65), "", 0.0],
		[Vector3(-5, 3.4, 65), "", 0.0],
		[Vector3(-9, 0.7, 65), "", 0.0],
		[Vector3(-11.3, 0, 65), "", 0.0],
		[Vector3(-13, 0, 65), "", 0.0],
		[Vector3(0, 0, 57), "", 0.0],
		[Vector3(6, 0, 48), "", 0.0],
	]
	# park information board the inspector checks (it can tilt over)
	_quake_damage_node = Node3D.new()
	_quake_damage_node.position = Vector3(6.5, 0, 31)
	_quake_damage_node.rotation.y = -0.35
	add_child(_quake_damage_node)
	for px in [-0.8, 0.8]:
		_cylinder(_quake_damage_node, 0.07, 1.6, Vector3(px, 0.8, 0),
			Color(0.45, 0.35, 0.25))
	_box(_quake_damage_node, Vector3(2.2, 1.3, 0.12), Vector3(0, 1.65, 0),
		Color(0.98, 0.94, 0.82))
	_sign("園内案内板", Vector3(0, 1.65, 0.12), Color(0.2, 0.45, 0.7),
		_quake_damage_node, 0.55)


func _evac_spot(index: int) -> Vector3:
	var col := index % 5
	var row := index / 5
	return Vector3(-46.0 + col * 4.0, 0, 996.0 + row * 4.0)


func _evac_route(from: Vector3, spot: Vector3) -> Array:
	var route := []
	if from.z < 55.0:
		route.append(Vector3(0, 0, 44))
		route.append(Vector3(0, 0, 54))
	route.append(Vector3(-1.5, 0, 65))
	route.append(Vector3(-8, 0, 104))
	route.append(Vector3(0, 0, 1004))
	route.append(Vector3(-20, 0, 1004))
	route.append(spot)
	return route


func _inside_park(pos: Vector3) -> bool:
	return absf(pos.x) <= 64.0 and absf(pos.z) <= 64.0


func _set_evac_route(person: Dictionary, spot: Vector3) -> void:
	var root := person["root"] as Node3D
	# only people inside the amusement park evacuate; everyone
	# outside it stays where they are during a fire / intensity 7
	person["evac_active"] = _inside_park(root.position)
	if bool(person["evac_active"]):
		person["evac_route"] = _evac_route(root.position, spot)
		person["evac_arrived"] = false
	else:
		person["evac_route"] = []
		person["evac_arrived"] = true
	person["evac_index"] = 0


func _start_evacuation(prompt := "🚨 震度7のため、遊園地の中の人はゆうえんちこうえんに避難してください！") -> void:
	if _evacuating:
		return
	_evacuating = true
	_evac_returning = false
	for i in _npcs.size():
		_set_evac_route(_npcs[i], _evac_spot(i))
	if not _janitor.is_empty():
		_set_evac_route(_janitor, _evac_spot(16))
	if not _kenta.is_empty():
		_set_evac_route(_kenta, _evac_spot(17))
	if not _quake_inspector.is_empty():
		_set_evac_route(_quake_inspector, _evac_spot(18))
	for friend in _friends:
		friend["evac_active"] = _inside_park(
			(friend["root"] as Node3D).position)
	if not _kenta.is_empty() and bool(_kenta.get("evac_active", false)):
		_kenta_following = false
	_show_prompt(prompt, 9.0)
	_play_sfx("alert", -5.0)


func _start_evac_return() -> void:
	if not _evacuating:
		return
	_evacuating = false
	_evac_returning = true
	for i in _npcs.size():
		var npc := _npcs[i]
		if not bool(npc.get("evac_active", false)):
			continue
		npc["evac_route"] = [Vector3(-20, 0, 1004), Vector3(-8, 0, 104),
			Vector3(-1.5, 0, 65), Vector3(0, 0, 54), Vector3(0, 0, 44),
			NPC_WAYPOINTS[i % NPC_WAYPOINTS.size()]]
		npc["evac_index"] = 0
		npc["evac_arrived"] = false
	if not _janitor.is_empty() 			and bool(_janitor.get("evac_active", false)):
		_janitor["evac_route"] = [Vector3(-20, 0, 1004), Vector3(-8, 0, 104),
			Vector3(-1.5, 0, 65), Vector3(0, 0, 54), Vector3(25, 0, 42.5)]
		_janitor["evac_index"] = 0
		_janitor["evac_arrived"] = false
	if not _kenta.is_empty() 			and bool(_kenta.get("evac_active", false)):
		_kenta["evac_route"] = [Vector3(-20, 0, 1004), Vector3(-30, 0, 1930),
			Vector3(-30, 0, 1969)]
		_kenta["evac_index"] = 0
		_kenta["evac_arrived"] = false
	if _quake_stage == "" and not _quake_inspector.is_empty() 			and bool(_quake_inspector.get("evac_active", false)):
		_quake_inspector["evac_route"] = [Vector3(-20, 0, 1004),
			Vector3(-8, 0, 104), Vector3(-1.5, 0, 65),
			Vector3(0, 0, 54), Vector3(0, 0, 44),
			_quake_inspector["home"]]
		_quake_inspector["evac_index"] = 0
		_quake_inspector["evac_arrived"] = false
	_show_prompt("✅ 安全が確認できました。避難した人はゆうえんちに戻ります", 7.0)


func _evac_move(person: Dictionary, delta: float, speed := 4.2) -> bool:
	if not bool(person.get("evac_active", true)):
		return true  # outside the park: stay put
	if not person.has("evac_route"):
		return true
	if bool(person.get("evac_arrived", false)):
		var root0 := person["root"] as Node3D
		root0.rotation.y = PI / 2.0
		(person["arm_l"] as Node3D).rotation.x = 0.0
		(person["arm_r"] as Node3D).rotation.x = 0.0
		(person["leg_l"] as Node3D).rotation.x = 0.0
		(person["leg_r"] as Node3D).rotation.x = 0.0
		return true
	var root := person["root"] as Node3D
	var route: Array = person["evac_route"]
	var goal: Vector3 = route[int(person["evac_index"])]
	var to_goal := goal - root.position
	to_goal.y = 0.0
	if to_goal.length() < 0.8:
		person["evac_index"] = int(person["evac_index"]) + 1
		if int(person["evac_index"]) >= route.size():
			person["evac_arrived"] = true
			return true
		return false
	var dir := _loco_dir(root.position, goal, root)
	if dir == Vector3.ZERO:
		(person["leg_l"] as Node3D).rotation.x = 0.0
		(person["leg_r"] as Node3D).rotation.x = 0.0
		return false
	root.position += dir * speed * delta
	_avoid_fountain(root)
	person["base_y"] = move_toward(
		float(person.get("base_y", 0.0)), goal.y, delta * 2.0)
	root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	_animate_npc(person, delta, speed)
	return false


func _evac_arrived_count() -> int:
	var count := 0
	for npc in _npcs:
		if bool(npc.get("evac_arrived", false)):
			count += 1
	return count


func _quake_train_suspended() -> bool:
	return _quake_stage in ["shaking", "inspecting"]


func _quake_train_delayed() -> bool:
	return _quake_stage == "delayed"


func _weather_delay_minutes() -> int:
	match _weather:
		"rain":
			return 3
		"heavy":
			return 10
		"thunder":
			return 15
		"disaster":
			return 25
	return 0


func _weather_train_delayed() -> bool:
	return _weather_delay_minutes() > 0


func _train_delayed() -> bool:
	return _quake_train_delayed() or _weather_train_delayed()


func _weather_speed_cap() -> float:
	match _weather:
		"rain":
			return 12.0
		"heavy":
			return 8.0
		"thunder":
			return 7.0
		"disaster":
			return 5.0
	return 99.0


func _quake_speed_cap(default_cap: float) -> float:
	var cap := minf(default_cap, _weather_speed_cap())
	return minf(cap, 5.0) if _quake_train_delayed() else cap


func _quake_attraction_factor() -> float:
	return 0.0 if _quake_train_suspended() else 1.0


func _quake_delay_text() -> String:
	if _quake_stage == "delayed":
		var left := maxi(1, int(ceil(float(_quake_delay_minutes) \
			* clampf(_quake_timer / 45.0, 0.0, 1.0))))
		return "約%d分" % left
	return "約%d分" % _quake_delay_minutes


func _tv_news_update() -> void:
	var strong := _quake_intensity in ["5強", "6弱", "6強", "7"]
	var text := "📺 ニュース"
	if _fire_stage == "burning":
		text = "📺【速報】ゆうえんちで火事\nゆうえんちこうえんに避難中"
	elif _fire_stage == "extinguishing":
		text = "📺【速報】消防車が消火中\nゆうえんちこうえんに避難中"
	if strong and _quake_stage == "shaking":
		text = "📺【速報】震度%sの地震\n電車は運転見合わせ" % _quake_intensity
	elif strong and _quake_stage == "inspecting":
		text = "📺【速報】震度%s・点検中\n%s" % [_quake_intensity,
			"ゆうえんちこうえんに避難中" if _evacuating else "電車は運転見合わせ"]
	elif strong and _quake_stage == "delayed":
		text = "📺【速報】点検完了\n電車は%s遅れ" % _quake_delay_text()
	for sign in _tv_news_signs:
		sign.text = text
		sign.visible = _fire_stage != "" or (strong and _quake_stage != "")


func _quake_banner_update() -> void:
	_tv_news_update()
	if _quake_banner == null:
		return
	match _quake_stage:
		"shaking":
			_quake_banner.text = "⚠️ 地震です！ 震度%s　頭を守ってください" \
				% _quake_intensity
			_quake_banner.visible = true
		"inspecting":
			_quake_banner.text = "🚨 ゆうえんちこうえんに避難中・点検中" if _evacuating else "🔍 地震が収まりました。点検中"
			_quake_banner.visible = true
		"delayed":
			_quake_banner.text = "🕐 電車は地震の影響で%s遅れています" \
				% _quake_delay_text()
			_quake_banner.visible = true
		_:
			_quake_banner.visible = false


func _quake_select_text() -> String:
	var lines := "⚠️ 震度を選んでください\n"
	for i in QUAKE_LEVELS.size():
		var mark := "▶" if i == _quake_select_index else "　"
		lines += "%s 震度%s%s" % [mark, QUAKE_LEVELS[i]["name"],
			"\n" if i % 3 == 2 else "　"]
	lines += "\nJキー：震度を変える\nEnter：この震度で地震を起こす\nEsc：やめる"
	return lines


func _open_quake_selector() -> void:
	if _quake_stage != "":
		_show_prompt("⚠️ 地震の対応中です。点検が終わるまで待ってね", 3.0)
		return
	if _closing or _closed:
		_show_prompt("閉園中です。地震は開園中に起きます", 3.0)
		return
	_quake_selecting = true
	_quake_select_label.text = _quake_select_text()
	_quake_select_panel.visible = true
	_play_sfx("chime", -10.0)


func _close_quake_selector() -> void:
	_quake_selecting = false
	if _quake_select_panel != null:
		_quake_select_panel.visible = false


func _start_earthquake(manual := false, force_damage := false,
		selected_index := -1) -> bool:
	if _quake_stage != "":
		if manual:
			_show_prompt("⚠️ 地震の対応中です。点検が終わるまで待ってね", 3.0)
		return false
	if _closing or _closed:
		if manual:
			_show_prompt("閉園中です。地震は開園中に起きます", 3.0)
		return false
	_quake_stage = "shaking"
	if _vehicle_kind in ["bus", "route_bus"]:
		_bus_quake_suspended = true
	if selected_index >= 0:
		var level: Dictionary = QUAKE_LEVELS[clampi(selected_index,
			0, QUAKE_LEVELS.size() - 1)]
		_quake_intensity = level["name"]
		_quake_strength = level["strength"]
		_quake_delay_minutes = level["delay"]
		_quake_duration = level["duration"]
	elif manual:
		_quake_intensity = "5弱"
		_quake_strength = 0.7
		_quake_delay_minutes = 25
		_quake_duration = 12.0
	else:
		var roll := _rng.randf()
		if roll < 0.45:
			_quake_intensity = "4"
			_quake_strength = 0.45
			_quake_delay_minutes = 15
		elif roll < 0.85:
			_quake_intensity = "5弱"
			_quake_strength = 0.7
			_quake_delay_minutes = 25
		else:
			_quake_intensity = "5強"
			_quake_strength = 1.0
			_quake_delay_minutes = 40
		_quake_duration = _rng.randf_range(10.0, 14.0)
	_quake_timer = _quake_duration
	_quake_rumble_timer = 0.0
	_quake_route_index = 0
	_quake_check_timer = 0.0
	_quake_current_check = ""
	_quake_checked.clear()
	_quake_damage_active = force_damage or _rng.randf() < (QUAKE_LEVELS[clampi(selected_index, 0, QUAKE_LEVELS.size() - 1)]["damage"] if selected_index >= 0 else 0.6)
	_quake_damage_found = false
	if _quake_damage_node != null:
		_quake_damage_node.rotation.z = 0.42 if _quake_damage_active else 0.0
	if not _quake_inspector.is_empty():
		(_quake_inspector["sign"] as Label3D).text = "🔍 点検係"
	_bgm_player.stream_paused = true
	_quake_banner_update()
	_play_sfx("alert", -4.0)
	_play_sfx("quake", -3.0)
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, clampf(_quake_strength, 0.1, 1.0), 1.0, clampf(_quake_duration * 0.15, 0.4, 3.0))
	if _state in ["rail", "driver", "limited", "limited_driver",
			"nishimachi", "nishimachi_driver"]:
		_show_prompt("⚠️ 地震です！ 震度%s。電車は急停車します。止まったらドアの横の非常用ドアコックを引いて降りてください" \
			% _quake_intensity, 8.0)
	else:
		_show_prompt("⚠️ 地震です！ 震度%s。電車と乗り物は止まります。頭を守ってください" \
			% _quake_intensity, 7.0)
	return true


func _finish_earthquake_inspection() -> void:
	_quake_stage = "delayed"
	if _bus_quake_suspended:
		_bus_quake_resumed = true
	_bus_quake_suspended = false
	_quake_timer = clampf(25.0 + _quake_delay_minutes * 0.4, 30.0, 75.0)
	_rail_timer = maxf(_rail_timer, 4.0)
	_limited_timer = maxf(_limited_timer, 4.0)
	if not _quake_inspector.is_empty():
		(_quake_inspector["sign"] as Label3D).text = "🔍 点検係"
	_quake_banner_update()
	_play_sfx("chime", -5.0)
	if _quake_damage_found:
		_show_prompt("✅ 点検完了。案内板を直しました。崩れた建物なし。電車は%s遅れで再開" \
			% _quake_delay_text(), 8.0)
	else:
		_show_prompt("✅ 点検完了。崩れたところなし。電車は%s遅れで再開" \
			% _quake_delay_text(), 8.0)


func _reset_earthquake(hide_inspector := false) -> void:
	if hide_inspector:
		_evacuating = false
		_evac_returning = false
	_quake_stage = ""
	_bus_quake_suspended = false
	_bus_quake_resumed = false
	_quake_timer = 0.0
	_quake_route_index = 0
	_quake_check_timer = 0.0
	_quake_current_check = ""
	_quake_checked.clear()
	_quake_damage_active = false
	_quake_damage_found = false
	if _quake_damage_node != null:
		_quake_damage_node.rotation.z = 0.0
	if _quake_banner != null:
		_quake_banner.visible = false
	_tv_news_update()
	if not _quake_inspector.is_empty():
		var root := _quake_inspector["root"] as Node3D
		root.position = _quake_inspector["home"]
		root.rotation.y = PI
		root.scale = Vector3.ONE
		root.visible = not hide_inspector
		(_quake_inspector["sign"] as Label3D).text = "🔍 点検係"
		(_quake_inspector["arm_l"] as Node3D).rotation.x = 0.0
		(_quake_inspector["arm_r"] as Node3D).rotation.x = 0.0
		(_quake_inspector["leg_l"] as Node3D).rotation.x = 0.0
		(_quake_inspector["leg_r"] as Node3D).rotation.x = 0.0
	if _bgm_player != null:
		_bgm_player.stream_paused = _muted


func _update_quake_inspector(delta: float) -> void:
	if _quake_inspector.is_empty():
		return
	var root := _quake_inspector["root"] as Node3D
	if String(_quake_inspector.get("bus_state", "")) in ["waiting", "aboard"]:
		return
	if _quake_stage == "shaking":
		# crouch and cover their head until the shaking stops
		root.scale = Vector3(1, 0.82, 1)
		root.position.y = -0.08
		(_quake_inspector["arm_l"] as Node3D).rotation.x = -2.6
		(_quake_inspector["arm_r"] as Node3D).rotation.x = -2.6
		return
	root.scale = Vector3.ONE
	if (_evacuating or _evac_returning) and _quake_stage != "inspecting":
		# fire evacuation, earthquake delayed stage, and the walk back
		_evac_move(_quake_inspector, delta, 5.0)
		return
	if _loco_derailed:
		var loco_pos := _train_cars[0].position
		var outward := Vector3(loco_pos.x, 0, loco_pos.z - 18.0) \
			.normalized()
		root.position = loco_pos + outward * 2.4
		root.position.y = 0.0
		root.rotation.y = atan2(-outward.x, -outward.z)
		(_quake_inspector["sign"] as Label3D).text = "🔍 脱線点検中"
		_quake_inspector["phase"] = \
			float(_quake_inspector["phase"]) + delta * 5.0
		(_quake_inspector["arm_r"] as Node3D).rotation.x = -1.15 \
			+ sin(float(_quake_inspector["phase"])) * 0.25
		(_quake_inspector["arm_l"] as Node3D).rotation.x = -0.55
		return
	if _quake_stage != "inspecting":
		return
	(_quake_inspector["sign"] as Label3D).text = "🔍 点検中"
	if _quake_check_timer > 0.0:
		_quake_check_timer -= delta
		_quake_inspector["phase"] = float(_quake_inspector["phase"]) + delta * 5.0
		(_quake_inspector["arm_r"] as Node3D).rotation.x = -1.15 \
			+ sin(float(_quake_inspector["phase"])) * 0.25
		(_quake_inspector["arm_l"] as Node3D).rotation.x = -0.55
		if _quake_current_check == "園内案内板" and _quake_damage_active \
				and _quake_damage_node != null:
			_quake_damage_node.rotation.z = move_toward(
				_quake_damage_node.rotation.z, 0.0, delta * 0.3)
		if _quake_check_timer <= 0.0 and _quake_current_check != "":
			_quake_checked.append(_quake_current_check)
			if _quake_current_check == "園内案内板" and _quake_damage_active:
				_quake_damage_active = false
				_quake_damage_found = true
				if _quake_damage_node != null:
					_quake_damage_node.rotation.z = 0.0
				_show_prompt("🔍 点検係：案内板を直しました", 4.0)
			else:
				_show_prompt("🔍 点検係：%s異常なし" \
					% _quake_current_check, 2.8)
			_quake_current_check = ""
		return
	if _quake_route_index >= _quake_route.size():
		_finish_earthquake_inspection()
		return
	var step: Array = _quake_route[_quake_route_index]
	var goal: Vector3 = step[0]
	var to_goal := goal - root.position
	to_goal.y = 0.0
	if to_goal.length() < 0.55:
		_quake_current_check = String(step[1])
		_quake_check_timer = maxf(float(step[2]), 0.01)
		_quake_route_index += 1
		if _quake_current_check == "園内案内板" and _quake_damage_active:
			_show_prompt("🔍 点検係：案内板が傾いています", 4.0)
		return
	var dir := _loco_dir(root.position, goal, root)
	if dir == Vector3.ZERO:
		return
	var speed := 7.2
	root.position += dir * speed * delta
	_quake_inspector["base_y"] = move_toward(
		float(_quake_inspector.get("base_y", 0.0)), goal.y, delta * 2.0)
	root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z),
		delta * 6.0)
	_animate_npc(_quake_inspector, delta, speed)


func _update_earthquake(delta: float) -> void:
	if _quake_stage == "":
		if not _autotest and not _closing and not _closed:
			_quake_next -= delta
			if _quake_next <= 0.0:
				_start_earthquake(false)
		return
	_quake_banner_update()
	if _quake_stage == "shaking":
		_quake_timer -= delta
		_quake_rumble_timer -= delta
		if _quake_rumble_timer <= 0.0:
			_quake_rumble_timer = 2.6
			_play_sfx("quake", -5.0)
			if not Input.get_connected_joypads().is_empty():
				Input.start_joy_vibration(0, 0.55, 0.9, 0.7)
		# both trains rattle where they stand, wherever the player is
		for i in _rail_cars.size():
			if _derail_train != "rail":
				_rail_cars[i].rotation.z = sin(_elapsed * 31.0 + i * 1.7) \
					* 0.018 * _quake_strength
		for i in _limited_cars.size():
			if _derail_train != "limited":
				_limited_cars[i].rotation.z = sin(_elapsed * 29.0 + i * 1.9) \
					* 0.018 * _quake_strength
		_update_quake_inspector(delta)
		if _quake_timer <= 0.0:
			for car in _rail_cars + _limited_cars:
				(car as Node3D).rotation.z = 0.16 \
					if (_derail_train == "rail" and car in _rail_cars) \
					or (_derail_train == "limited" and car in _limited_cars) \
					else 0.0
			_quake_stage = "inspecting"
			if _quake_intensity == "7":
				_start_evacuation()
			_quake_route_index = 0
			_quake_check_timer = 0.0
			_quake_current_check = ""
			_bgm_player.stream_paused = _muted
			_quake_banner_update()
			_play_sfx("chime", -5.0)
			_show_prompt("🔍 地震が収まりました。点検係が崩れを確認中。電車は運転見合わせ", 8.0)
		return
	if _quake_stage == "inspecting":
		_update_quake_inspector(delta)
		return
	if _quake_stage == "delayed":
		_quake_timer -= delta
		if _quake_timer <= 0.0:
			_start_evac_return()
			_reset_earthquake(false)
			_quake_next = _rng.randf_range(600.0, 900.0)
			_play_sfx("depart", -6.0)
			_show_prompt("✅ 電車は通常運転に戻りました", 5.0)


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


func _build_spawn_map() -> void:
	# start-of-game map: pick where to spawn. The schematic shows the
	# park at the top, the midpoint park/station, the town at the
	# bottom and the 西町三丁目線 branch to the west.
	_spawn_spots = [
		{"name": "🎡 ゆうえんち入口", "pos": Vector3(0, 0.2, 44),
			"map": Vector2(452, 78)},
		{"name": "🚃 ゆうえんち駅", "pos": Vector3(-15, 0.2, 80),
			"map": Vector2(400, 128)},
		{"name": "🚃 西町三丁目駅", "pos": Vector3(-95, 0.2, 108),
			"map": Vector2(145, 128)},
		{"name": "🌳 ゆうえんちこうえん", "pos": Vector3(-38, 0.2, 1022),
			"map": Vector2(282, 300)},
		{"name": "🚃 こうえん駅", "pos": Vector3(-15, 0.2, 1004),
			"map": Vector2(492, 300)},
		{"name": "🚃 まち駅", "pos": Vector3(-15, 0.2, 1946),
			"map": Vector2(428, 455)},
		{"name": "🏠 じぶんのいえ", "pos": Vector3(28, 0.2, 1939),
			"map": Vector2(600, 505)},
		{"name": "🗼 まちタワー", "pos": Vector3(42, 0.2, 1936),
			"map": Vector2(640, 428)},
		{"name": "🏨 ホテル", "pos": Vector3(-58, 0.2, 1966),
			"map": Vector2(215, 498)},
	]
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	_spawn_panel = ColorRect.new()
	_spawn_panel.color = Color(0.82, 0.93, 0.78, 0.98)
	_spawn_panel.anchor_left = 0.5
	_spawn_panel.anchor_right = 0.5
	_spawn_panel.anchor_top = 0.5
	_spawn_panel.anchor_bottom = 0.5
	_spawn_panel.offset_left = -400
	_spawn_panel.offset_right = 400
	_spawn_panel.offset_top = -300
	_spawn_panel.offset_bottom = 300
	_spawn_panel.visible = false
	layer.add_child(_spawn_panel)
	var title := Label.new()
	title.text = "🗺️ どこから はじめる？"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.12, 0.25, 0.45))
	title.position = Vector2(0, 14)
	title.size = Vector2(800, 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spawn_panel.add_child(title)
	var hint := Label.new()
	hint.text = "クリック か WASD/矢印キーで選んで Enter"
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.3, 0.35, 0.45))
	hint.position = Vector2(0, 556)
	hint.size = Vector2(800, 34)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spawn_panel.add_child(hint)
	# railway lines on the schematic
	for line in [Rect2(462, 92, 7, 376), Rect2(190, 142, 279, 7)]:
		var track := ColorRect.new()
		track.color = Color(0.45, 0.5, 0.6)
		track.position = line.position
		track.size = line.size
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spawn_panel.add_child(track)
	for i in _spawn_spots.size():
		var spot: Dictionary = _spawn_spots[i]
		var button := Button.new()
		button.text = spot["name"]
		button.add_theme_font_size_override("font_size", 21)
		button.position = (spot["map"] as Vector2) - Vector2(92, 21)
		button.size = Vector2(184, 42)
		button.pressed.connect(_choose_spawn.bind(i))
		_spawn_panel.add_child(button)
		_spawn_buttons.append(button)


func _show_spawn_map() -> void:
	_spawn_selecting = true
	_spawn_index = 6  # じぶんのいえ, the usual start
	_spawn_panel.visible = true
	_spawn_buttons[_spawn_index].grab_focus()


func _move_spawn_selection(step: int) -> void:
	_spawn_index = (_spawn_index + step + _spawn_spots.size()) \
		% _spawn_spots.size()
	_spawn_buttons[_spawn_index].grab_focus()
	_play_sfx("chime", -12.0)


func _choose_spawn(index: int) -> void:
	if not _spawn_selecting:
		return
	_spawn_selecting = false
	_spawn_panel.visible = false
	var spot: Dictionary = _spawn_spots[index]
	_teleport(spot["pos"])
	_play_sfx("chime", -6.0)
	_show_prompt("%s からはじめます" % spot["name"], 3.5)
	_claim_login_bonus()

func _bus_hud_map_point(world: Vector3) -> Vector2:
	var point := _bus_map_point(world)
	return Vector2(125.0 + point.x * 105.0,
		58.0 + (2.95 - point.y) * 118.0)


func _build_bus_hud_map(hud: CanvasLayer) -> void:
	# bus map on the outside screen while the player drives a
	# bus, so it can be checked without the driver-seat screen
	_bus_hud_map_panel = ColorRect.new()
	_bus_hud_map_panel.color = Color(0.08, 0.12, 0.22, 0.92)
	_bus_hud_map_panel.offset_left = 16
	_bus_hud_map_panel.offset_top = 108
	_bus_hud_map_panel.offset_right = 276
	_bus_hud_map_panel.offset_bottom = 478
	_bus_hud_map_panel.visible = false
	_bus_hud_map_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_bus_hud_map_panel)
	var inner := ColorRect.new()
	inner.color = Color(0.93, 0.98, 1.0, 0.98)
	inner.position = Vector2(10, 44)
	inner.size = Vector2(240, 286)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bus_hud_map_panel.add_child(inner)
	var title := Label.new()
	_bus_hud_map_title = title
	title.text = "🗺️ バスマップ"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1, 1, 1))
	title.position = Vector2(0, 4)
	title.size = Vector2(260, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bus_hud_map_panel.add_child(title)
	var points: Array[Vector2] = []
	for stop_i in BUS_STOPS.size():
		points.append(_bus_hud_map_point(BUS_STOPS[stop_i]))
	for seg_i in points.size() - 1:
		var a := points[seg_i]
		var b := points[seg_i + 1]
		var seg := ColorRect.new()
		seg.color = Color(0.2, 0.55, 0.95)
		seg.size = Vector2(a.distance_to(b), 5)
		seg.position = (a + b) * 0.5 - seg.size * 0.5
		seg.pivot_offset = seg.size * 0.5
		seg.rotation = (b - a).angle()
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bus_hud_map_panel.add_child(seg)
		_bus_hud_map_segments.append({"node": seg,
			"mid": (a + b) * 0.5, "length": a.distance_to(b)})
	var short_names := ["ゆうえんち入口", "ゆうえんち駅",
		"ゆうえんちこうえん", "まち駅", "6かいだて駐車場"]
	for stop_i in BUS_STOPS.size():
		var point := points[stop_i]
		var stop_dot := Label.new()
		stop_dot.text = "●"
		stop_dot.add_theme_font_size_override("font_size", 22)
		stop_dot.add_theme_color_override("font_color",
			Color(0.1, 0.3, 0.65))
		stop_dot.position = point - Vector2(11, 15)
		stop_dot.size = Vector2(22, 30)
		stop_dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bus_hud_map_panel.add_child(stop_dot)
		var stop_label := Label.new()
		stop_label.text = short_names[stop_i]
		stop_label.add_theme_font_size_override("font_size", 16)
		stop_label.add_theme_color_override("font_color",
			Color(0.1, 0.25, 0.55))
		stop_label.size = Vector2(150, 24)
		if point.x < 125.0:
			stop_label.position = point + Vector2(14, -12)
		else:
			stop_label.position = point + Vector2(-164, -12)
			stop_label.horizontal_alignment = \
				HORIZONTAL_ALIGNMENT_RIGHT
		_bus_hud_map_panel.add_child(stop_label)
		_bus_hud_map_stop_labels.append(stop_label)
	for legend_i in 2:
		var legend_dot := Label.new()
		legend_dot.text = "●"
		legend_dot.add_theme_font_size_override("font_size", 20)
		legend_dot.add_theme_color_override("font_color",
			Color(0.95, 0.2, 0.2) if legend_i == 0 \
			else Color(0.35, 0.65, 1.0))
		legend_dot.position = Vector2(28 + legend_i * 122, 334)
		legend_dot.size = Vector2(24, 30)
		_bus_hud_map_panel.add_child(legend_dot)
		var legend := Label.new()
		legend.text = "観光バス" if legend_i == 0 else "普通バス"
		legend.add_theme_font_size_override("font_size", 18)
		legend.add_theme_color_override("font_color", Color(1, 1, 1))
		legend.position = Vector2(54 + legend_i * 122, 336)
		legend.size = Vector2(90, 30)
		_bus_hud_map_panel.add_child(legend)
	_bus_hud_map_sight_dot = Label.new()
	_bus_hud_map_sight_dot.text = "●"
	_bus_hud_map_sight_dot.add_theme_font_size_override("font_size", 32)
	_bus_hud_map_sight_dot.add_theme_color_override("font_color",
		Color(0.95, 0.2, 0.2))
	_bus_hud_map_sight_dot.size = Vector2(32, 40)
	_bus_hud_map_sight_dot.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER
	_bus_hud_map_panel.add_child(_bus_hud_map_sight_dot)
	_bus_hud_map_route_dot = Label.new()
	_bus_hud_map_route_dot.text = "●"
	_bus_hud_map_route_dot.add_theme_font_size_override("font_size", 32)
	_bus_hud_map_route_dot.add_theme_color_override("font_color",
		Color(0.15, 0.45, 0.95))
	_bus_hud_map_route_dot.size = Vector2(32, 40)
	_bus_hud_map_route_dot.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER
	_bus_hud_map_panel.add_child(_bus_hud_map_route_dot)


func _update_bus_hud_map() -> void:
	if _bus_hud_map_panel == null:
		return
	var driving_bus := _vehicle_kind == "bus" \
		or _vehicle_kind == "route_bus"
	_bus_hud_map_panel.visible = driving_bus
	if _bus_road_route_root != null:
		_bus_road_route_root.visible = driving_bus
	if not driving_bus or _bus == null or _route_bus == null:
		return
	_bus_hud_map_sight_dot.position = \
		_bus_hud_map_point(_bus.position) - Vector2(16, 21)
	_bus_hud_map_route_dot.position = \
		_bus_hud_map_point(_route_bus.position) - Vector2(16, 21)
	if _bus_road_route_root != null:
		_bus_road_route_root.visible = driving_bus
	# thick orange route from this bus to its destination
	var bus_node := _bus if _vehicle_kind == "bus" else _route_bus
	var dest_i := _bus_dest_i if _vehicle_kind == "bus" \
		else _route_dest_i
	if _bus_hud_map_title != null:
		_bus_hud_map_title.text = "🗺️ バスマップ %sゆき" \
			% BUS_DESTS[dest_i]
	var cur_seg := 0
	for seg_i in BUS_STOPS.size() - 1:
		if bus_node.position.z > BUS_STOPS[seg_i + 1].z:
			cur_seg = seg_i + 1
	cur_seg = clampi(cur_seg, 0, BUS_STOPS.size() - 2)
	for seg_i in _bus_hud_map_segments.size():
		var seg_data: Dictionary = _bus_hud_map_segments[seg_i]
		var seg := seg_data["node"] as ColorRect
		var active := false
		if dest_i > cur_seg:
			active = seg_i >= cur_seg and seg_i < dest_i
		elif dest_i <= cur_seg:
			active = seg_i >= dest_i and seg_i <= cur_seg
		if bus_node.position.distance_to(BUS_STOPS[dest_i]) < 12.0:
			active = false
		var thickness := 11.0 if active else 5.0
		seg.color = Color(1.0, 0.55, 0.1) if active \
			else Color(0.2, 0.55, 0.95)
		seg.size = Vector2(float(seg_data["length"]), thickness)
		seg.position = (seg_data["mid"] as Vector2) - seg.size * 0.5
		seg.pivot_offset = seg.size * 0.5
	for stop_i in _bus_hud_map_stop_labels.size():
		(_bus_hud_map_stop_labels[stop_i] as Label) \
			.add_theme_color_override("font_color",
				Color(0.9, 0.35, 0.05) if stop_i == dest_i \
				else Color(0.1, 0.25, 0.55))


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	_location_label = _hud_label("ゆうえんち", 42, Color(0.12, 0.22, 0.5),
		Rect2(-450, 10, 900, 58), HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	_prompt_label = _hud_label("", 40, Color(0.85, 0.3, 0.2),
		Rect2(-600, -130, 1200, 58), HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	_controls_label = _hud_label(
		"WASD移動 Aミューズ電話 Spaceジャンプ E/Y乗降 Tabキャラ Iスマホ U傘 H旗 R鉄道カード 4ホース\n8観光バス 9普通バス Z土下座 L頭を守る 0😱 5🙌 Y👍 J震度 N天気 O火事 C視点 V写真 T時間 F花火 M音 Esc閉園",
		16, Color(0.25, 0.3, 0.4), Rect2(-620, -52, 1240, 44),
		HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	_items_label = _hud_label("持ち物：📱 スマホ　🌂 傘　🏳️ 白旗　🚩 赤旗　🚃 鉄道カード　🚒 消火ホース（4キー）", 24,
		Color(0.2, 0.3, 0.5), Rect2(16, 60, 620, 42),
		HORIZONTAL_ALIGNMENT_LEFT, 0.0, 0.0)
	_clock_label = _hud_label("12月23日（水） 🌤️ 晴れ 9:50 閉園24:00", 24,
		Color(0.12, 0.22, 0.5), Rect2(-610, 14, 580, 44),
		HORIZONTAL_ALIGNMENT_RIGHT, 1.0)
	_quake_banner = _hud_label("", 30, Color(0.85, 0.22, 0.16),
		Rect2(-600, 68, 1200, 50), HORIZONTAL_ALIGNMENT_CENTER, 0.5)
	_quake_banner.visible = false
	# smartphone with live train operation info (I key)
	_phone_panel = ColorRect.new()
	_phone_panel.color = Color(0.1, 0.12, 0.18, 0.92)
	_phone_panel.anchor_left = 1.0
	_phone_panel.anchor_right = 1.0
	_phone_panel.offset_left = -392
	_phone_panel.offset_right = -24
	_phone_panel.offset_top = 70
	_phone_panel.offset_bottom = 712
	_phone_panel.visible = false
	_phone_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_phone_panel)
	_phone_label = Label.new()
	_phone_label.add_theme_font_size_override("font_size", 20)
	_phone_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_phone_label.position = Vector2(20, 16)
	_phone_label.size = Vector2(330, 600)
	_phone_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_phone_panel.add_child(_phone_label)
	_build_bus_hud_map(hud)
	# elevator destination selector
	_elevator_select_panel = ColorRect.new()
	_elevator_select_panel.color = Color(0.1, 0.16, 0.24, 0.94)
	_elevator_select_panel.anchor_left = 0.5
	_elevator_select_panel.anchor_right = 0.5
	_elevator_select_panel.anchor_top = 0.5
	_elevator_select_panel.anchor_bottom = 0.5
	_elevator_select_panel.offset_left = -240
	_elevator_select_panel.offset_right = 240
	_elevator_select_panel.offset_top = -255
	_elevator_select_panel.offset_bottom = 255
	_elevator_select_panel.visible = false
	_elevator_select_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_elevator_select_panel)
	_elevator_select_label = Label.new()
	_elevator_select_label.add_theme_font_size_override("font_size", 24)
	_elevator_select_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_elevator_select_label.position = Vector2(24, 16)
	_elevator_select_label.size = Vector2(432, 478)
	_elevator_select_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_elevator_select_panel.add_child(_elevator_select_label)
	# earthquake intensity selector (J key)
	_quake_select_panel = ColorRect.new()
	_quake_select_panel.color = Color(0.12, 0.14, 0.22, 0.94)
	_quake_select_panel.anchor_left = 0.5
	_quake_select_panel.anchor_right = 0.5
	_quake_select_panel.anchor_top = 0.5
	_quake_select_panel.anchor_bottom = 0.5
	_quake_select_panel.offset_left = -260
	_quake_select_panel.offset_right = 260
	_quake_select_panel.offset_top = -185
	_quake_select_panel.offset_bottom = 185
	_quake_select_panel.visible = false
	_quake_select_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_quake_select_panel)
	_quake_select_label = Label.new()
	_quake_select_label.add_theme_font_size_override("font_size", 26)
	_quake_select_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_quake_select_label.position = Vector2(24, 18)
	_quake_select_label.size = Vector2(472, 334)
	_quake_select_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quake_select_panel.add_child(_quake_select_label)
	# login bonus table (7-day rotation, today's item marked)
	_login_table_panel = ColorRect.new()
	_login_table_panel.color = Color(0.98, 0.95, 0.88, 0.97)
	_login_table_panel.anchor_left = 0.5
	_login_table_panel.anchor_right = 0.5
	_login_table_panel.anchor_top = 0.5
	_login_table_panel.anchor_bottom = 0.5
	_login_table_panel.offset_left = -230
	_login_table_panel.offset_right = 230
	_login_table_panel.offset_top = -240
	_login_table_panel.offset_bottom = 240
	_login_table_panel.visible = false
	_login_table_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_login_table_panel)
	_login_table_label = Label.new()
	_login_table_label.add_theme_font_size_override("font_size", 26)
	_login_table_label.add_theme_color_override("font_color",
		Color(0.25, 0.2, 0.35))
	_login_table_label.position = Vector2(28, 20)
	_login_table_label.size = Vector2(404, 440)
	_login_table_panel.add_child(_login_table_label)
	# long country introduction panel (international center)
	_intro_panel = ColorRect.new()
	_intro_panel.color = Color(0.98, 0.97, 0.92, 0.96)
	_intro_panel.anchor_left = 0.5
	_intro_panel.anchor_right = 0.5
	_intro_panel.anchor_top = 1.0
	_intro_panel.anchor_bottom = 1.0
	_intro_panel.offset_left = -390
	_intro_panel.offset_right = 390
	_intro_panel.offset_top = -330
	_intro_panel.offset_bottom = -58
	_intro_panel.visible = false
	_intro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_intro_panel)
	_intro_label = Label.new()
	_intro_label.add_theme_font_size_override("font_size", 27)
	_intro_label.add_theme_color_override("font_color",
		Color(0.16, 0.22, 0.34))
	_intro_label.position = Vector2(28, 20)
	_intro_label.size = Vector2(724, 232)
	_intro_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_panel.add_child(_intro_label)
	_lightning_overlay = ColorRect.new()
	_lightning_overlay.color = Color(1, 1, 1, 0)
	_lightning_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lightning_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_lightning_overlay)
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
	_sfx["bell_hi"] = _tone_stream([[1567.98, 0.3]], 0.26)
	_sfx["bell_lo"] = _tone_stream([[1174.66, 0.3]], 0.26)
	_sfx["bump"] = _glide_stream(200.0, 90.0, 0.18, 0.32)
	_sfx["boom"] = _noise_stream(0.9, 0.4)
	_sfx["spooky"] = _glide_stream(620.0, 210.0, 0.9, 0.22)
	_sfx["splash"] = _noise_stream(0.7, 0.3)
	_sfx["scream"] = _glide_stream(900.0, 1500.0, 0.5, 0.16)
	_sfx["shutter"] = _noise_stream(0.08, 0.3)
	_sfx["roar"] = _glide_stream(260.0, 105.0, 0.85, 0.3)
	_sfx["boing"] = _glide_stream(300.0, 720.0, 0.22, 0.22)
	_sfx["lock"] = _tone_stream([[880.0, 0.05], [620.0, 0.08]], 0.22)
	_sfx["alert"] = _tone_stream([[880.0, 0.18], [880.0, 0.18],
		[660.0, 0.32]], 0.25)
	_sfx["quake"] = _noise_stream(3.2, 0.5)
	_sfx["thunder"] = _noise_stream(2.4, 0.65)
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
	var total_samples := 0
	for note in notes:
		total_samples += int(note[1] * SFX_RATE)
	var samples := PackedFloat32Array()
	samples.resize(total_samples)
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
		if _spawn_selecting and key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_W, KEY_UP, KEY_A, KEY_LEFT:
					_move_spawn_selection(-1)
				KEY_S, KEY_DOWN, KEY_D, KEY_RIGHT:
					_move_spawn_selection(1)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
					_choose_spawn(_spawn_index)
				KEY_ESCAPE, KEY_Q:
					_request_quit()
			return
		if _elevator_selecting and key.pressed and not key.echo:
			var dest_count := _elevator_destinations().size()
			match key.physical_keycode:
				KEY_W, KEY_UP:
					_elevator_select_index = (_elevator_select_index - 1 + dest_count) % dest_count
					_elevator_select_label.text = _elevator_select_text()
					_play_sfx("chime", -12.0)
				KEY_S, KEY_DOWN:
					_elevator_select_index = (_elevator_select_index + 1) % dest_count
					_elevator_select_label.text = _elevator_select_text()
					_play_sfx("chime", -12.0)
				KEY_ENTER, KEY_KP_ENTER:
					_confirm_elevator_selection()
				KEY_ESCAPE:
					_close_elevator_selector()
					_show_prompt("行き先選択をやめました", 2.0)
			return
		if _quake_selecting and key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_J:
					_quake_select_index = (_quake_select_index + 1) % QUAKE_LEVELS.size()
					_quake_select_label.text = _quake_select_text()
					_play_sfx("chime", -12.0)
				KEY_ENTER, KEY_KP_ENTER:
					var chosen := _quake_select_index
					_close_quake_selector()
					_start_earthquake(true, false, chosen)
				KEY_ESCAPE:
					_close_quake_selector()
					_show_prompt("震度選択をやめました", 2.0)
			return
		if key.pressed and not key.echo:
			match key.physical_keycode:
				KEY_A:
					# A key: phone Muse (holding A still moves left)
					_call_muse()
				KEY_S:
					# S key: play with Muse in her 10th-floor room
					_play_with_muse()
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
								and (_rail_nearest_station() != "" or _rail_in_depot):
							_exit_railway()
						else:
							_show_prompt("駅か車庫に止まってドアを開けると降りられます", 2.5)
					elif _state == "limited_driver":
						if _limited_speed <= 0.1 and _limited_doors_open \
								and _limited_nearest_stop() != "":
							_exit_limited()
						else:
							_show_prompt("駅か車庫に止まってドアを開けると降りられます", 2.5)
					elif _state == "nishimachi_driver":
						if _nishimachi_speed <= 0.1 and _nishimachi_doors_open \
								and (absf(_nishimachi_x + 30.0) <= 1.5
								or absf(_nishimachi_x + 95.0) <= 1.5):
							_exit_nishimachi()
						else:
							_show_prompt("駅に止まってドアを開けると降りられます", 2.5)
					elif _state == "nishimachi":
						if _nishimachi_dwell > 0.0:
							_exit_nishimachi()
						else:
							_show_prompt("駅に止まってから降りられます", 2.5)
					else:
						_launch_fireworks()
				KEY_TAB:
					_cycle_character()
				KEY_G:
					if not _invite_muse():
						_invite_kenta()
				KEY_I:
					_phone_visible = not _phone_visible
					if _phone_panel != null:
						_phone_panel.visible = _phone_visible
					if _player_phone != null:
						_player_phone.visible = _phone_visible
					_play_sfx("chime", -10.0)
				KEY_U:
					_umbrella_auto_closed = false
					_set_umbrella(not _umbrella_open, true)
				KEY_H:
					_cycle_flag()
				KEY_4:
					_hose_out = not _hose_out
					if _player_hose != null:
						_player_hose.visible = _hose_out
					_show_prompt("🚒 消火ホースを出しました" if _hose_out
						else "🚒 消火ホースをしまいました", 2.0)
					_update_items_label()
				KEY_6:
					_call_kenta()
				KEY_7:
					_cycle_current_bus_dest()
				KEY_8:
					_call_bus()
				KEY_9:
					_call_route_bus()
				KEY_SEMICOLON:
					_toggle_bbq()
				KEY_Z:
					_toggle_pose("dogeza")
				KEY_L:
					_toggle_pose("guard")
				KEY_0:
					_toggle_pose("oh_my_god")
				KEY_5:
					_toggle_pose("aa")
				KEY_Y:
					_toggle_pose("good_job")
				KEY_J:
					_open_quake_selector()
				KEY_N:
					_cycle_weather()
				KEY_O:
					_start_fire()
				KEY_1:
					_answer_homework(0)
				KEY_2:
					_answer_homework(1)
				KEY_3:
					_answer_homework(2)
				KEY_V:
					_take_photo()
				KEY_B:
					_toggle_webcam()
				KEY_K:
					_toggle_mic()
				KEY_PERIOD:
					_toggle_recording()
				KEY_COMMA:
					_play_recording()
				KEY_SLASH:
					_delete_first_recording()
				KEY_P:
					_hud_visible = not _hud_visible
					$HUD.visible = _hud_visible
				KEY_M:
					_muted = not _muted
					_bgm_player.stream_paused = _muted \
						or _quake_stage == "shaking"
					if _rain_player != null:
						_rain_player.stream_paused = _muted
					_show_prompt("音オフ" if _muted else "音オン", 1.2)
				KEY_R:
					_toggle_rail_card()
				KEY_HOME, KEY_BACKSPACE:
					if _state == "play":
						_return_to_entrance()
		elif not key.pressed and key.physical_keycode == KEY_SPACE:
			if _state == "play" and _vy > 4.0:
				_vy = 4.0
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		if _spawn_selecting and button.pressed:
			match button.button_index:
				JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT:
					_move_spawn_selection(-1)
				JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT:
					_move_spawn_selection(1)
				JOY_BUTTON_A, JOY_BUTTON_Y:
					_choose_spawn(_spawn_index)
			return
		if button.pressed:
			match button.button_index:
				JOY_BUTTON_A:
					_jump_buffer = 0.12
				JOY_BUTTON_X:
					if _vehicle_kind == "bus" or _vehicle_kind == "route_bus":
						_cycle_current_bus_dest()
					else:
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
			AudioServer.add_bus_effect(idx, AudioEffectRecord.new())
		# do not mute the mic bus: muting also silences the recording.
		# -80 dB keeps the voice out of the speaker (no howl) while
		# the record effect still captures it.
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, -80.0)
		_mic_spectrum = AudioServer.get_bus_effect_instance(idx, 0) \
			as AudioEffectSpectrumAnalyzerInstance
		if AudioServer.get_bus_effect_count(idx) > 1:
			_mic_record = AudioServer.get_bus_effect(idx, 1) \
				as AudioEffectRecord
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


func _recording_peak(stream: AudioStreamWAV) -> float:
	var peak := 0
	var bytes_per_sample := 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var step := bytes_per_sample * (2 if stream.stereo else 1)
	var i := 0
	while i + bytes_per_sample <= stream.data.size():
		var v := 0
		if bytes_per_sample == 2:
			v = absi(stream.data.decode_s16(i))
		else:
			v = absi(int(stream.data[i]) - 128) * 256
		peak = maxi(peak, v)
		i += step * 16
	return float(peak) / 32768.0


func _toggle_recording() -> void:
	if _recording:
		_recording = false
		var stream: AudioStreamWAV = null
		if _mic_record != null:
			_mic_record.set_recording_active(false)
			stream = _mic_record.get_recording()
		if stream == null or stream.data.is_empty():
			_show_prompt("🎙️ 録音できませんでした。マイクを確認してね", 3.5)
			return
		DirAccess.make_dir_recursive_absolute("user://recordings")
		var dt := Time.get_datetime_dict_from_system()
		var path := "user://recordings/voice_%04d%02d%02d_%02d%02d%02d_%d.wav" % [
			dt["year"], dt["month"], dt["day"],
			dt["hour"], dt["minute"], dt["second"],
			Time.get_ticks_msec() % 100000]
		if stream.save_to_wav(path) == OK:
			_last_recording = path
			_load_recordings()
			var peak := _recording_peak(stream)
			if peak < 0.01:
				_show_prompt("🎙️ 録音%dを保存しましたが、声がほとんど入っていません（大きさ%.2f）" % [
					_recordings.size(), peak], 5.0)
			else:
				_show_prompt("🎙️ 録音%dを保存しました（%.1f秒・声の大きさ%.2f）。,キーで全部連続再生" % [
					_recordings.size(), _record_t, peak], 4.0)
		else:
			_show_prompt("🎙️ 録音の保存に失敗しました", 3.5)
		return
	if not _mic_on:
		_toggle_mic()
	if _mic_record == null:
		_show_prompt("🎙️ 録音の準備ができませんでした", 3.5)
		return
	_mic_record.set_recording_active(true)
	_recording = true
	_record_t = 0.0
	_show_prompt("🔴 録音中… もう一度 . キーで止めて保存", 3.5)


func _load_recordings() -> void:
	_recordings.clear()
	var dir := DirAccess.open("user://recordings")
	if dir == null:
		return
	for file in dir.get_files():
		if file.ends_with(".wav"):
			_recordings.append("user://recordings/" + file)
	_recordings.sort()


func _delete_first_recording() -> void:
	_load_recordings()
	if _recordings.is_empty():
		_show_prompt("🎙️ 消す録音がありません", 2.5)
		return
	var first := _recordings[0]
	if _playback_i >= 0:
		_playback_i = -1
		if _record_player != null:
			_record_player.stop()
	var err := DirAccess.remove_absolute(first)
	_load_recordings()
	if err == OK:
		_show_prompt("🗑️ 最初の録音を消しました。残り%d件" % _recordings.size(), 3.0)
	else:
		_show_prompt("🗑️ 録音を消せませんでした", 3.0)


func _play_recording() -> void:
	# , plays every recording one after another; press again to stop
	if _playback_i >= 0:
		_playback_i = -1
		if _record_player != null:
			_record_player.stop()
		_show_prompt("⏹️ 連続再生を止めました", 2.0)
		return
	_load_recordings()
	if _recordings.is_empty():
		_show_prompt("🎙️ まだ録音がありません。.キーで録音してね", 3.0)
		return
	if _record_player == null:
		_record_player = AudioStreamPlayer.new()
		add_child(_record_player)
	_playback_i = 0
	_play_next_recording()


func _play_next_recording() -> void:
	if _playback_i < 0 or _playback_i >= _recordings.size():
		_playback_i = -1
		_show_prompt("▶️ 連続再生が終わりました（%d件）" % _recordings.size(), 3.0)
		return
	_record_player.bus = "Master"
	_record_player.volume_db = 12.0
	_record_player.stream = AudioStreamWAV.load_from_file(
		_recordings[_playback_i])
	if _record_player.stream == null:
		_playback_i += 1
		_play_next_recording()
		return
	_record_player.play()
	_show_prompt("▶️ 録音 %d/%d を再生中（,で止める）" % [
		_playback_i + 1, _recordings.size()], 3.0)


func _update_mic(delta: float) -> void:
	_mic_cooldown = maxf(_mic_cooldown - delta, 0.0)
	if _playback_i >= 0 and _record_player != null \
			and not _record_player.playing:
		_playback_i += 1
		_play_next_recording()
	if _recording:
		_record_t += delta
		if _mic_label != null:
			_mic_label.text = "🔴 録音中 %.0f秒（.で止める）" % _record_t
	elif _mic_label != null and _mic_on:
		_mic_label.text = "こえマイク（Kでオフ・.で録音）"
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
	var best_dist := 1e9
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


func _is_snack_time() -> bool:
	return _park_minutes >= 900.0 and _park_minutes < 960.0 \
		and not _closing and not _closed


func _refresh_snack_time() -> void:
	if _park_minutes < 900.0:
		_snack_announced = false
	if _snack_sign != null:
		_snack_sign.visible = _is_snack_time()
	if _park_minutes < 630.0:
		_school_announced = false
	if _school_open() and not _school_announced:
		_school_announced = true
		_show_prompt("🔔 学校の時間です（10:30〜15:30）。小学校で今日の宿題をもらえます", 5.0)
	if _is_snack_time() and not _snack_announced:
		_snack_announced = true
		if _restaurant_staff_sign != null:
			_restaurant_staff_sign.text = "おやつタイム！"
		_play_sfx("chime", -6.0)
		_show_prompt("🍮 15時です。レストランでおやつタイム！ 16時までおやつメニューです", 6.0)


func _order_restaurant() -> bool:
	if _state != "play":
		return false
	var p := _player.global_position
	# only from the customer side of the counter, inside the restaurant
	if p.x < -50.5 or p.x > -43.5 or p.z < 7.4 or p.z > 10.4:
		return false
	if _is_snack_time():
		_snack_order_index = (_snack_order_index + 1) % SNACK_MENU.size()
		_build_restaurant_food(10 + _snack_order_index)
		var snack: String = SNACK_MENU[_snack_order_index]
		if _restaurant_staff_sign != null:
			_restaurant_staff_sign.text = snack + " できたよ！"
		_play_sfx("chime")
		_show_prompt("🍮 おやつタイム: %s できたよ！ もう一度E/Yで次のおやつ" % snack, 3.0)
		return true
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


func _player_stall() -> Dictionary:
	var p := _player.global_position
	for stall in _toilet_stalls:
		var pos: Vector3 = stall["pos"]
		if absf(p.x - pos.x) < 0.85 and p.z > pos.z - 1.5 and p.z < pos.z + 0.35:
			return stall
	return {}


func _set_stall_locked(stall: Dictionary, locked: bool) -> void:
	stall["locked"] = locked
	(stall["shape"] as CollisionShape3D).disabled = not locked
	(stall["status"] as Label3D).text = "使用中" if locked else "空き"
	(stall["status"] as Label3D).modulate = Color(0.95, 0.3, 0.25) if locked \
		else Color(0.25, 0.75, 0.35)
	_play_sfx("lock")


func _unlock_all_toilets() -> void:
	# teleporting away (R key, reopening) must not leave a stall or the
	# multifunction room locked forever with nobody inside: the janitor
	# would wait outside that room for the rest of the session
	for stall in _toilet_stalls:
		if bool(stall["locked"]):
			_set_stall_locked(stall, false)
	for door in _toilet_doors:
		if bool(door["locked"]):
			door["auto_suppressed"] = false
			_set_toilet_door_locked(door, false)


func _clear_interior_state() -> void:
	# leaving by R key / reopening must not leave a stale interior
	# stage behind, or the hotel entrance and elevator stop working
	_hotel_stage = ""
	if _hotel_interior != null:
		_hotel_interior.visible = false
	if _hotel_room != null:
		_hotel_room.visible = false
	_in_house = false
	_in_bus_kind = ""
	_in_bath = false
	_in_haunted = false
	_in_tower_lobby = false
	if _in_muse_home:
		_in_muse_home = false
		if _muse_room != null:
			_muse_room.visible = false
	if _in_kenta_home:
		_in_kenta_home = false
		if _kenta_room != null:
			_kenta_room.visible = false
		if _mansion_body:
			_mansion_body.collision_layer = 1
			_mansion_body.collision_mask = 1


func _return_to_entrance() -> void:
	_clear_interior_state()
	_clear_tower_floor_state()
	if _elevator_state == "floor":
		_elevator_state = "ground"
		_elevator_y = 0.0
	if _in_muse_home:
		_in_muse_home = false
		_muse_room.visible = false
	if _in_kenta_home:
		_in_kenta_home = false
		_kenta_room.visible = false
		if _mansion_body:
			_mansion_body.collision_layer = 1
			_mansion_body.collision_mask = 1
	_unlock_all_toilets()
	_player.global_position = Vector3(0, 0.2, 44)
	_cam_yaw = 0.0
	_cam_snap = true


func _toggle_stall_lock() -> bool:
	if _state != "play":
		return false
	var stall := _player_stall()
	if stall.is_empty():
		return false
	_set_stall_locked(stall, not bool(stall["locked"]))
	_show_prompt("%sの個室を%s" % [stall["room"],
		"ロックしたよ。使用中" if bool(stall["locked"]) else "開けたよ"], 2.5)
	return true


func _update_stall_doors(delta: float) -> void:
	for stall in _toilet_stalls:
		var target := 0.0 if bool(stall["locked"]) else -PI / 2.0
		stall["angle"] = move_toward(float(stall["angle"]), target, delta * 3.5)
		(stall["pivot"] as Node3D).rotation.y = float(stall["angle"])


func _toilet_room_occupied(room_name: String) -> bool:
	# the janitor stays out while the player has a stall locked in the
	# room, or the multifunction room is locked
	if room_name == "多機能トイレ":
		return not _toilet_doors.is_empty() and bool(_toilet_doors[0]["locked"])
	for stall in _toilet_stalls:
		if stall["room"] == room_name and bool(stall["locked"]):
			return true
	return false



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


func _train_toilet_offsets() -> Array:
	# offset along the train of the toilets in cars 1 and 4
	return [-12.15, 4.65] if _state == "rail" else [12.15, -4.65]


func _near_train_toilet() -> int:
	if _state not in ["rail", "limited"]:
		return -1
	var offsets := _train_toilet_offsets()
	for i in offsets.size():
		if absf(_train_walk_offset - float(offsets[i])) < 1.3 \
				and _train_walk_x > 0.0:
			return i
	return -1


func _toggle_train_toilet() -> bool:
	var idx := _near_train_toilet()
	if idx < 0:
		return false
	var doors := _rail_toilet_doors if _state == "rail" else _limited_toilet_doors
	if idx >= doors.size():
		return false
	var door := doors[idx]
	var now_open := not bool(_toilet_open.get(door, false))
	_toilet_open[door] = now_open
	door.rotation.y = -1.9 if now_open else 0.0
	_play_sfx("chime", -8.0)
	_show_prompt("🚻 %s号車のトイレを%s" % ["1" if idx == 0 else "4",
		"開けました" if now_open else "閉めました"], 2.5)
	return true


func _update_train_walk(delta: float) -> void:
	if _state not in ["rail", "limited"]:
		return
	var input := _train_walk_test if _autotest else _read_move_input()
	# W walks toward car 1, S toward car 6, A/D across the aisle
	var along := input.y * 3.0 * delta
	if _state == "rail":
		_train_walk_offset = clampf(_train_walk_offset - along, -16.0, 16.0)
		_rail_rider_offset = _train_walk_offset
	else:
		_train_walk_offset = clampf(_train_walk_offset + along, -16.0, 16.0)
		_limited_rider_offset = _train_walk_offset
	_train_walk_x = clampf(_train_walk_x + input.x * 2.0 * delta, -0.55, 0.55)


func _kenta_near() -> bool:
	if _kenta.is_empty() or _state != "play":
		return false
	var root := _kenta["root"] as Node3D
	return _player.global_position.distance_to(root.position) < 3.2


func _talk_to_kenta() -> bool:
	# while Kenta is following, E/Y must stay free for doors, trains
	# and rides instead of starting a chat at every press
	if _kenta_following:
		return false
	if not _kenta_near():
		return false
	var lines := [
		"健太「やあ！ ここがぼくの住んでるマンションだよ。15階建て！」",
		"健太「まちタワーは828mもあるんだって。エレベーターで上まで行けるよ」",
		"健太「快速はこうえん駅を通過するから、公園に行くなら各駅停車だよ」",
		"健太「電車の1号車と4号車にはトイレがあるんだ」",
		"健太「また遊びに来てね！」",
	]
	_show_prompt(lines[_kenta_talk_index % lines.size()], 4.5)
	_kenta_talk_index += 1
	_play_sfx("chime", -8.0)
	return true


func _invite_kenta() -> void:
	if _kenta.is_empty():
		return
	if _kenta_following:
		_kenta_following = false
		_show_prompt("健太「じゃあね！ またマンションに遊びに来てね」", 4.0)
		_play_sfx("chime", -8.0)
		return
	_kenta_following = true
	_kenta["evac_active"] = false
	_kenta["evac_route"] = []
	_kenta["wait"] = 0.0
	_bike_parking_t = -1.0
	if not _kenta_near():
		(_kenta["root"] as Node3D).position = \
			_player.global_position + Vector3(2.0, 0, 2.0)
	_show_prompt("健太「いいよ！ ついて行くね」", 4.5)
	_play_sfx("chime", -6.0)


func _update_kenta(delta: float) -> void:
	if _kenta.is_empty():
		return
	var root := _kenta["root"] as Node3D
	if _bike_parking_t >= 0.0 and not _kenta_following:
		_bike_parking_t += delta / 4.0
		var t := clampf(_bike_parking_t, 0.0, 1.0)
		# the empty slot at the east end of the bike parking;
		# x=-22 is where a parked visitor bike already stands
		var goal := Vector3(-13, 0, 58.5)
		var mid := (_bike_parking_from + goal) / 2.0 + Vector3(0, 0, 14)
		var pos := _bike_parking_from.lerp(mid, t).lerp(
			mid.lerp(goal, t), t)
		var ahead := _bike_parking_from.lerp(mid, minf(t + 0.03, 1.0)).lerp(
			mid.lerp(goal, minf(t + 0.03, 1.0)), minf(t + 0.03, 1.0))
		_bike.position = pos
		if ahead.distance_to(pos) > 0.01:
			_bike.rotation.y = atan2(ahead.x - pos.x, ahead.z - pos.z)
		root.position = pos + Vector3(0, 0.75, 0)
		root.rotation.y = _bike.rotation.y
		if t >= 1.0:
			_bike_parking_t = -1.0
			_bike.rotation.y = 0.0
			root.position = goal + Vector3(1.6, 0, 0)
			_show_prompt("健太くんがバイクを駐めました", 3.0)
		return
	if _quake_stage == "shaking":
		(_kenta["arm_l"] as Node3D).rotation.x = -2.6
		(_kenta["arm_r"] as Node3D).rotation.x = -2.6
		return
	if _vehicle_kind in ["bus", "route_bus"] or _in_bus_kind != "":
		var bus_kind := _vehicle_kind if _vehicle_kind != "" else _in_bus_kind
		var bus_node := _vehicle_node(bus_kind)
		root.position = bus_node.position + bus_node.transform.basis \
			* Vector3(0.65, 0.95, 3.6 if bus_kind == "bus" else 3.35)
		root.rotation.y = bus_node.rotation.y
		return
	if _kenta_in_car and _vehicle_kind == "car":
		# in the car he stays seated, even during a fire evacuation;
		# only when he is outside does he run to the park
		# Kenta rides in the front passenger seat
		root.position = _car.position + _car.transform.basis * CAR_SEATS[1]
		root.rotation.y = _car.rotation.y
		return
	if (_evacuating or _evac_returning) and not _kenta_following:
		_evac_move(_kenta, delta, 4.0)
		return
	if _kenta_following and _vehicle_kind != "":
		# Kenta rides the other vehicle, following behind the player
		var other := _bike if _vehicle_kind == "car" else _car
		var mine := _car if _vehicle_kind == "car" else _bike
		var back := -mine.transform.basis.z
		var goal := mine.position + back * 7.0 + mine.transform.basis.x * 2.5
		goal.y = 0.0
		var to_goal := goal - other.position
		to_goal.y = 0.0
		if to_goal.length() > 1.2:
			other.position += to_goal.normalized() * minf(
				absf(_vehicle_speed) + 3.0, 16.0) * delta
			other.rotation.y = lerp_angle(other.rotation.y,
				atan2(to_goal.x, to_goal.z), delta * 4.0)
		other.position.y = _ground_height(other.position)
		root.position = other.position + Vector3(0, 0.55, 0)
		root.rotation.y = other.rotation.y
		return
	if _kenta_following:
		if _in_house:
			# inside the player's house: stand by the sofa and wave
			root.position = Vector3(43.5, 0, -419)
			var to_player := _player.global_position - root.position
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(to_player.x, to_player.z), delta * 6.0)
			_kenta["phase"] = float(_kenta["phase"]) + delta * 7.0
			(_kenta["arm_r"] as Node3D).rotation.x = -2.6 \
				+ sin(float(_kenta["phase"])) * 0.45
			return
		var target_pos := _player.global_position
		var to_player := target_pos - root.position
		to_player.y = 0
		var dist := to_player.length()
		if dist > 28.0 or _state != "play":
			root.position = target_pos + Vector3(1.6, 0, 1.6)
			return
		_kenta["base_y"] = move_toward(
			float(_kenta.get("base_y", 0.0)),
			clampf(_player.global_position.y, 0.0, RAIL_ELEV + 0.9), delta * 3.0)
		if dist > 2.2:
			var dir := _loco_dir(root.position, target_pos, root)
			if dir == Vector3.ZERO:
				root.rotation.y = lerp_angle(root.rotation.y,
					atan2(to_player.x, to_player.z), delta * 6.0)
				return
			var speed := clampf(dist * 1.4, 2.0, 7.5)
			root.position += dir * speed * delta
			root.position.y = move_toward(root.position.y,
				target_pos.y, delta * 3.0)
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(dir.x, dir.z), delta * 6.0)
			_animate_npc(_kenta, delta, speed)
		else:
			root.rotation.y = lerp_angle(root.rotation.y,
				atan2(to_player.x, to_player.z), delta * 6.0)
		return
	if _kenta_near():
		# face the player and wave
		var to_player := _player.global_position - root.position
		root.rotation.y = lerp_angle(root.rotation.y,
			atan2(to_player.x, to_player.z), delta * 6.0)
		_kenta["phase"] = float(_kenta["phase"]) + delta * 7.0
		(_kenta["arm_r"] as Node3D).rotation.x = -2.6 \
			+ sin(float(_kenta["phase"])) * 0.45
		(_kenta["arm_l"] as Node3D).rotation.x = 0.0
		return
	if float(_kenta["wait"]) > 0.0:
		_kenta["wait"] = float(_kenta["wait"]) - delta
		return
	var target: Vector3 = _kenta["target"]
	var to_target := target - root.position
	to_target.y = 0
	if to_target.length() < 0.6:
		_kenta["target"] = Vector3(-26, 0, 1969) \
			if target.x < -30.0 else Vector3(-34, 0, 1969)
		_kenta["wait"] = 2.5
		return
	var dir := to_target.normalized()
	root.position += dir * 1.5 * delta
	root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	_animate_npc(_kenta, delta, 1.5)


func _near_door_cock() -> bool:
	# cocks sit at each car centre on the platform side; the player
	# walks the aisle with _train_walk_offset / _train_walk_x
	if _train_walk_x > 0.35:
		return false
	for car_offset in [-14.0, -8.4, -2.8, 2.8, 8.4, 14.0]:
		if absf(_train_walk_offset - car_offset) < 1.7:
			return true
	return false


func _set_cock_levers(cocks: Array[Node3D], pulled: bool) -> void:
	for cock in cocks:
		cock.rotation.x = -1.15 if pulled else 0.0


func _try_door_cock() -> bool:
	# E/Y beside an emergency door cock: pull it and the doors unlock
	# and open while the train brakes to a stop. Press again beside a
	# cock once stopped to reset it. Only when the doors are closed
	# (or the cock is already pulled), so normal getting-off still works.
	if _state in ["rail", "driver"]:
		if not _rail_cock_pulled and _rail_doors_open:
			return false
		if not _near_door_cock():
			return false
		if _rail_cock_pulled:
			if _rail_speed > 0.1:
				_show_prompt("止まってからドアコックを戻してね", 2.5)
				return true
			_rail_cock_pulled = false
			_set_cock_levers(_rail_cocks, false)
			_play_sfx("chime", -8.0)
			_show_prompt("非常用ドアコックを戻しました", 3.0)
		else:
			_rail_cock_pulled = true
			_set_cock_levers(_rail_cocks, true)
			_play_sfx("lock", -4.0)
			_show_prompt("⚠️ 非常用ドアコックを引きました！ ドアが開いて電車が止まります", 5.0)
		return true
	if _state in ["limited", "limited_driver"]:
		if not _limited_cock_pulled and _limited_doors_open:
			return false
		if not _near_door_cock():
			return false
		if _limited_cock_pulled:
			if _limited_speed > 0.1:
				_show_prompt("止まってからドアコックを戻してね", 2.5)
				return true
			_limited_cock_pulled = false
			_set_cock_levers(_limited_cocks, false)
			_play_sfx("chime", -8.0)
			_show_prompt("非常用ドアコックを戻しました", 3.0)
		else:
			_limited_cock_pulled = true
			_set_cock_levers(_limited_cocks, true)
			_play_sfx("lock", -4.0)
			_show_prompt("⚠️ 非常用ドアコックを引きました！ ドアが開いて電車が止まります", 5.0)
		return true
	if _state in ["nishimachi", "nishimachi_driver"]:
		if not _nishimachi_cock_pulled and _nishimachi_doors_open \
				and _nishimachi_dwell > 0.0:
			return false
		if _nishimachi_cock_pulled:
			if _nishimachi_speed > 0.1:
				_show_prompt("止まってからドアコックを戻してね", 2.5)
				return true
			_nishimachi_cock_pulled = false
			_set_cock_levers(_nishimachi_cocks, false)
			_play_sfx("chime", -8.0)
			_show_prompt("非常用ドアコックを戻しました", 3.0)
		else:
			_nishimachi_cock_pulled = true
			_set_cock_levers(_nishimachi_cocks, true)
			_play_sfx("lock", -4.0)
			_show_prompt("⚠️ 非常用ドアコックを引きました！ ドアが開いて電車が止まります", 5.0)
		return true
	return false


func _ground_height(pos: Vector3) -> float:
	# height of whatever is under the vehicle: road, ramp, deck or
	# plain ground, so it neither floats in the air nor sinks in
	var base := maxf(_road_height(pos), 0.0)
	var from := Vector3(pos.x, maxf(pos.y, base) + 3.0, pos.z)
	var query := PhysicsRayQueryParameters3D.create(from,
		Vector3(pos.x, -2.0, pos.z))
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return base
	return maxf(float((hit["position"] as Vector3).y), base)


func _road_height(pos: Vector3) -> float:
	if absf(pos.x - 48.0) < 4.5 and pos.z > 1994.0 and pos.z < 2050.0:
		return lerpf(17.45, 0.0, (pos.z - 1994.0) / 56.0)
	# expressway deck height along x=-70 between the interchanges;
	# ramps rise over the last 90 m at each end
	var h := 0.0
	if absf(pos.x + 70.0) <= 6.5 and pos.z >= 80.0 and pos.z <= 1952.0:
		var t := clampf(minf(pos.z - 86.0, 1946.0 - pos.z) / 90.0, 0.0, 1.0)
		h = 8.0 * t
	# こうえんインター ramp: east from the deck down to the park
	if pos.x >= -72.0 and pos.x <= -24.0 and absf(pos.z - 1004.0) <= 6.5:
		h = maxf(h, 8.0 * clampf((-24.0 - pos.x) / 46.0, 0.0, 1.0))
	return h


func _build_highway() -> void:
	# 高速道路 from まちインター (z=1946) north to 西町三丁目インター
	# (z=86), elevated along x=-70, for the car and motorcycle.
	var deck_color := Color(0.42, 0.44, 0.48)
	var z := 86.0
	while z < 1946.0:
		var seg := minf(60.0, 1946.0 - z)
		var mid_z := z + seg / 2.0
		var h0 := _road_height(Vector3(-70, 0, z))
		var h1 := _road_height(Vector3(-70, 0, z + seg))
		var deck := _solid_box(Vector3(-70, (h0 + h1) / 2.0 - 0.25, mid_z),
			Vector3(12, 0.5, seg + 0.5), deck_color)
		deck.rotation.x = atan2(h1 - h0, seg)
		for side in [-5.8, 5.8]:
			var rail := _box(self, Vector3(0.35, 0.8, seg + 0.5),
				Vector3(-70 + side, (h0 + h1) / 2.0 + 0.4, mid_z),
				Color(0.75, 0.78, 0.82))
			rail.rotation.x = atan2(h1 - h0, seg)
		for lane in [-2.9, 0.0, 2.9]:
			var line := _box(self, Vector3(0.22, 0.06, seg * 0.55),
				Vector3(-70 + lane, (h0 + h1) / 2.0 + 0.04, mid_z),
				Color(0.98, 0.98, 0.95))
			line.rotation.x = atan2(h1 - h0, seg)
		if (h0 + h1) / 2.0 > 1.5:
			for px in [-74.5, -65.5]:
				_cylinder(self, 0.55, (h0 + h1) / 2.0,
					Vector3(px, (h0 + h1) / 4.0, mid_z),
					Color(0.7, 0.7, 0.68))
		z += seg
	# interchange signs and toll gates at both ends
	for end_z in [1946.0, 86.0]:
		var name := "まちインター" if end_z > 1000.0 else "西町三丁目インター"
		_sign("🛣️ 高速道路", Vector3(-70, 6.5, end_z),
			Color(0.15, 0.55, 0.3), null, 1.3)
		_sign(name, Vector3(-70, 4.6, end_z),
			Color(0.15, 0.55, 0.3), null, 1.1)
		for gx in [-73.0, -67.0]:
			_box(self, Vector3(1.4, 2.6, 1.4), Vector3(gx, 1.3, end_z),
				Color(0.9, 0.92, 0.95))
		_box(self, Vector3(9, 0.4, 2.2), Vector3(-70, 3.1, end_z),
			Color(0.15, 0.55, 0.3))
		_sign("ETC", Vector3(-70, 3.9, end_z), Color(0.15, 0.55, 0.3),
			null, 0.8)
	# こうえんインター: ramp east down to ゆうえんちこうえん
	var ramp := _solid_box(Vector3(-47, 3.75, 1004),
		Vector3(48, 0.5, 12), deck_color)
	ramp.rotation.z = -atan2(8.0, 46.0)
	for side in [-5.8, 5.8]:
		var rail := _box(self, Vector3(48, 0.8, 0.35),
			Vector3(-47, 4.4, 1004 + side), Color(0.75, 0.78, 0.82))
		rail.rotation.z = -atan2(8.0, 46.0)
	for px in [-62.0, -50.0, -38.0]:
		var ph := _road_height(Vector3(px, 0, 1004))
		for pz in [999.5, 1008.5]:
			_cylinder(self, 0.5, ph, Vector3(px, ph / 2.0, pz),
				Color(0.7, 0.7, 0.68))
	_sign("🛣️ こうえんインター", Vector3(-47, 11.5, 1004),
		Color(0.15, 0.55, 0.3), null, 1.2)
	_sign("出口 ゆうえんちこうえん", Vector3(-30, 4.5, 1004),
		Color(0.15, 0.55, 0.3), null, 0.9)
	# distance signs along the way
	for sign_z in [500.0, 1000.0, 1500.0]:
		_sign("🛣️ 西町三丁目 %dm" % int(sign_z - 86.0),
			Vector3(-63.5, 10.5, sign_z), Color(0.15, 0.55, 0.3),
			null, 0.9)
		_sign("🛣️ まち %dm" % int(1946.0 - sign_z),
			Vector3(-76.5, 10.5, sign_z), Color(0.15, 0.55, 0.3),
			null, 0.9)


func _build_nishimachi_tunnel() -> void:
	# 西町トンネル: a lit road tunnel from まち (south portal,
	# z=1958) to 西町三丁目 (north portal, z=118), along x=-92.
	# Walk, drive the car/motorcycle, or drive a bus through it.
	var x := -92.0
	var z0 := 118.0
	var z1 := 1958.0
	var length := z1 - z0
	var mid_z := (z0 + z1) / 2.0
	var asphalt := Color(0.34, 0.36, 0.4)
	var wall_color := Color(0.78, 0.8, 0.82)
	# road floor and approach roads at both ends
	_solid_box(Vector3(x, -0.25, mid_z), Vector3(12, 0.5, length), asphalt)
	_solid_box(Vector3(-79, -0.25, 1964), Vector3(42, 0.5, 12), asphalt)
	_box(self, Vector3(11, 0.08, 18), Vector3(x, 0.04, 109), asphalt)
	for lane in [-2.8, 2.8]:
		_box(self, Vector3(0.22, 0.06, length),
			Vector3(x + lane, 0.04, mid_z), Color(0.98, 0.98, 0.95))
	# walls and roof; the east wall has emergency exits so nobody
	# is trapped inside the tunnel (at the park and halfway along)
	_solid_box(Vector3(x - 5.8, 3.25, mid_z),
		Vector3(0.6, 6.5, length), wall_color)
	_box(self, Vector3(0.18, 0.5, length),
		Vector3(x - 5.8 * 0.92, 0.45, mid_z), Color(0.98, 0.78, 0.1))
	var exit_zs := [500.0, 1004.0, 1500.0]
	var seg_start := z0
	for exit_z in exit_zs + [z1 + 17.0]:
		var seg_end: float = exit_z - 17.0
		if seg_end > seg_start:
			_solid_box(Vector3(x + 5.8, 3.25, (seg_start + seg_end) / 2.0),
				Vector3(0.6, 6.5, seg_end - seg_start), wall_color)
			_box(self, Vector3(0.18, 0.5, seg_end - seg_start),
				Vector3(x + 5.8 * 0.92, 0.45, (seg_start + seg_end) / 2.0),
				Color(0.98, 0.78, 0.1))
		seg_start = exit_z + 17.0
	for exit_z in exit_zs:
		_tunnel_exits += 1
		_tunnel_parking_bays += 1
		# emergency parking bay: a widened alcove beside each
		# emergency exit, long enough for a bus to pull in
		_solid_box(Vector3(x + 8.0, -0.25, exit_z),
			Vector3(8.0, 0.5, 34.0), asphalt)
		_box(self, Vector3(8.2, 0.6, 34.0),
			Vector3(x + 8.0, 6.8, exit_z), Color(0.55, 0.58, 0.62))
		_box(self, Vector3(8.4, 0.35, 34.0),
			Vector3(x + 8.0, 7.25, exit_z), Color(0.36, 0.66, 0.4))
		for side_z in [-17.0, 17.0]:
			_solid_box(Vector3(x + 8.8, 3.25, exit_z + side_z),
				Vector3(6.0, 6.5, 0.6), wall_color)
		for back_z in [-10.25, 10.25]:
			_solid_box(Vector3(x + 11.8, 3.25, exit_z + back_z),
				Vector3(0.6, 6.5, 13.5), wall_color)
		_solid_box(Vector3(x + 11.8, 5.6, exit_z),
			Vector3(0.6, 1.8, 7.0), wall_color)
		# parking-space lines and yellow diagonal stripes
		for line_x in [x + 6.7, x + 10.3]:
			_box(self, Vector3(0.22, 0.06, 28.0),
				Vector3(line_x, 0.04, exit_z),
				Color(0.98, 0.98, 0.95))
		for line_z in [-14.0, 14.0]:
			_box(self, Vector3(3.8, 0.06, 0.22),
				Vector3(x + 8.5, 0.04, exit_z + line_z),
				Color(0.98, 0.98, 0.95))
		for stripe_z in [-10.5, -3.5, 3.5, 10.5]:
			var stripe := _box(self, Vector3(0.28, 0.07, 4.2),
				Vector3(x + 8.5, 0.045, exit_z + stripe_z),
				Color(0.98, 0.78, 0.1))
			stripe.rotation.y = 0.65
		_sign("🅿️ 非常駐車帯", Vector3(x + 10.9, 4.7, exit_z),
			Color(0.1, 0.45, 0.85), null, 1.0)
		_sign("🚨 SOS", Vector3(x + 10.9, 3.6, exit_z + 8.0),
			Color(0.9, 0.2, 0.15), null, 0.8)
		_sign("🚪 非常口", Vector3(x + 10.9, 4.4, exit_z - 8.0),
			Color(0.15, 0.6, 0.3), null, 0.9)
		_solid_box(Vector3(-76, -0.53, exit_z), Vector3(24, 1, 18),
			Color(0.39, 0.69, 0.41))
		_box(self, Vector3(18, 0.08, 5), Vector3(-71, 0.04, exit_z),
			Color(0.92, 0.82, 0.62))
		_ground_sign("🚪 トンネル非常口", Vector3(-76, 0, exit_z + 6),
			Color(0.15, 0.6, 0.3), 0.65)
	# path from the park emergency exit to the park west gate
	_box(self, Vector3(18, 0.09, 6), Vector3(-71, 0.045, 1004),
		Color(0.92, 0.82, 0.62))
	_ground_sign("🌳 ゆうえんちこうえん 西口", Vector3(-64, 0, 1013),
		Color(0.25, 0.65, 0.4), 0.65)
	_solid_box(Vector3(x, 6.8, mid_z), Vector3(12.4, 0.6, length),
		Color(0.55, 0.58, 0.62))
	_box(self, Vector3(12.6, 0.35, length), Vector3(x, 7.25, mid_z),
		Color(0.36, 0.66, 0.4))
	# ribs, ceiling lights and real lights inside
	var z := z0 + 46.0
	while z < z1:
		for side in [-5.45, 5.45]:
			_box(self, Vector3(0.35, 6.5, 0.5), Vector3(x + side, 3.25, z),
				Color(0.45, 0.62, 0.85))
		_box(self, Vector3(7.5, 0.14, 0.55), Vector3(x, 6.42, z),
			Color(1.0, 0.92, 0.68), true)
		z += 92.0
	z = z0 + 115.0
	while z < z1:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x, 5.6, z)
		lamp.light_color = Color(1.0, 0.9, 0.7)
		lamp.light_energy = 1.1
		lamp.omni_range = 26.0
		lamp.shadow_enabled = false
		add_child(lamp)
		z += 230.0
	# distance signs inside, clear of the parking bays
	for sign_z in [400.0, 900.0, 1400.0]:
		_sign("西町三丁目まで あと%dm" % int(sign_z - z0),
			Vector3(x - 4.6, 4.6, sign_z), Color(0.15, 0.45, 0.75),
			null, 0.85)
		_sign("まちまで あと%dm" % int(z1 - sign_z),
			Vector3(x + 4.6, 4.6, sign_z), Color(0.15, 0.45, 0.75),
			null, 0.85)
	# portals with signs at both ends
	for portal in [[z1, "西町三丁目へ %dm" % int(length), 1.2],
			[z0, "まちへ %dm" % int(length), -1.2]]:
		var pz: float = portal[0]
		var outward: float = portal[2]
		for side in [-6.4, 6.4]:
			_solid_box(Vector3(x + side, 3.75, pz),
				Vector3(1.6, 7.5, 1.6), Color(0.45, 0.62, 0.85))
		_box(self, Vector3(14.4, 1.5, 1.8), Vector3(x, 7.9, pz),
			Color(0.15, 0.45, 0.75))
		_sign("西町トンネル", Vector3(x, 9.3, pz + outward),
			Color(0.1, 0.35, 0.75), null, 1.35)
		_sign(portal[1], Vector3(x, 7.9, pz + outward),
			Color(1, 1, 1), null, 0.68)


func _make_simple_car(color: Color) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	_box(car, Vector3(1.9, 0.65, 4.4), Vector3(0, 0.65, 0), color)
	_box(car, Vector3(1.7, 0.6, 2.2), Vector3(0, 1.25, -0.2),
		Color(0.65, 0.85, 0.98), true)
	_box(car, Vector3(1.8, 0.12, 2.3), Vector3(0, 1.6, -0.2),
		color.darkened(0.15))
	for wx in [-0.85, 0.85]:
		for wz in [-1.45, 1.45]:
			var wheel := _cylinder(car, 0.38, 0.3,
				Vector3(wx, 0.38, wz), Color(0.15, 0.15, 0.18))
			wheel.rotation.z = PI / 2.0
	return car


func _make_simple_bike(color: Color) -> Node3D:
	var bike := Node3D.new()
	add_child(bike)
	for wz in [-0.85, 0.85]:
		var wheel := _cylinder(bike, 0.42, 0.16,
			Vector3(0, 0.42, wz), Color(0.15, 0.15, 0.18))
		wheel.rotation.z = PI / 2.0
	_box(bike, Vector3(0.32, 0.3, 1.5), Vector3(0, 0.72, 0), color)
	_box(bike, Vector3(0.4, 0.14, 0.75), Vector3(0, 0.95, -0.35),
		Color(0.2, 0.2, 0.25))
	var handle := _cylinder(bike, 0.04, 0.85, Vector3(0, 1.28, 0.62),
		Color(0.3, 0.3, 0.35))
	handle.rotation.z = PI / 2.0
	return bike


func _build_parking() -> void:
	# お客さん用駐車場 east of the entrance, バイク置き場 west of it,
	# parked visitor cars/bikes, and a couple of visitor cars
	# driving the loop road in front of the entrance.
	_box(self, Vector3(34, 0.09, 22), Vector3(30, 0.045, 68),
		Color(0.45, 0.47, 0.52))
	_ground_sign("🅿️ お客さん用駐車場", Vector3(30, 0, 54.5),
		Color(1, 1, 1), 0.85, Color(0.2, 0.45, 0.85))
	var car_colors := [Color(0.9, 0.9, 0.92), Color(0.3, 0.5, 0.9),
		Color(0.95, 0.8, 0.3), Color(0.4, 0.75, 0.45),
		Color(0.85, 0.5, 0.75), Color(0.35, 0.35, 0.4),
		Color(0.95, 0.55, 0.3), Color(0.6, 0.85, 0.9)]
	for i in 8:
		var px := 17.0 + (i % 4) * 8.5
		var pz := 62.0 if i < 4 else 74.0
		_box(self, Vector3(0.22, 0.06, 6), Vector3(px - 2.2, 0.12, pz),
			Color(0.98, 0.98, 0.95))
		var parked := _make_simple_car(car_colors[i])
		parked.position = Vector3(px, 0, pz)
		parked.rotation.y = 0.0 if i < 4 else PI
	_box(self, Vector3(96, 0.08, 7), Vector3(0, 0.04, 84),
		Color(0.5, 0.52, 0.56))
	# visitor cars with drivers: in through the entrance, around
	# the plaza inside the park, and back out to the parking lot.
	# One-way lanes (left-hand traffic) the whole way: inbound on
	# x=-1.6 / z=86, outbound on x=1.6 / z=82, and the plaza loop
	# runs west side northbound, east side southbound, so inbound
	# and outbound cars pass each other instead of driving through
	# each other on the entrance driveway.
	# paved loop road inside the park so cars visibly follow a road:
	# entrance driveway, then a rectangle around the plaza
	var road_color := Color(0.48, 0.5, 0.55)
	_box(self, Vector3(7, 0.08, 42), Vector3(0, 0.04, 65), road_color)
	_box(self, Vector3(7, 0.08, 21), Vector3(-13, 0.04, 32.5), road_color)
	_box(self, Vector3(7, 0.08, 21), Vector3(13, 0.04, 32.5), road_color)
	_box(self, Vector3(33, 0.08, 7), Vector3(0, 0.04, 25), road_color)
	_box(self, Vector3(20, 0.08, 7), Vector3(-6.5, 0.04, 42), road_color)
	_box(self, Vector3(20, 0.08, 7), Vector3(6.5, 0.04, 42), road_color)
	for dash_z in range(28, 84, 6):
		_box(self, Vector3(0.25, 0.1, 2.6), Vector3(0, 0.06, dash_z),
			Color(0.98, 0.98, 0.95))
	for dash_x in range(-12, 14, 6):
		_box(self, Vector3(2.6, 0.1, 0.25), Vector3(dash_x, 0.06, 25),
			Color(0.98, 0.98, 0.95))
	var route := [Vector3(30, 0, 86), Vector3(-1.6, 0, 86),
		Vector3(-1.6, 0, 70), Vector3(-1.6, 0, 46),
		Vector3(-13, 0, 40), Vector3(-13, 0, 25),
		Vector3(13, 0, 25), Vector3(13, 0, 40),
		Vector3(1.6, 0, 46), Vector3(1.6, 0, 70),
		Vector3(1.6, 0, 82), Vector3(30, 0, 82)]
	for i in 3:
		var vc := _make_simple_car(car_colors[i * 3 + 1])
		# driver (and sometimes a passenger) sitting in the car
		for seat_x in ([-0.45] if i == 1 else [-0.45, 0.45]):
			_box(vc, Vector3(0.5, 0.65, 0.4), Vector3(seat_x, 1.15, 0.15),
				car_colors[(i + 4) % 8])
			_sphere(vc, 0.27, Vector3(seat_x, 1.72, 0.15),
				Color(0.98, 0.82, 0.68))
		var start_i := i * 4
		vc.position = route[start_i]
		var next_pt: Vector3 = route[(start_i + 1) % route.size()]
		vc.rotation.y = atan2(next_pt.x - vc.position.x,
			next_pt.z - vc.position.z)
		_visitor_cars.append({"node": vc, "speed": 6.0,
			"cur_speed": 6.0, "home_route": route, "start_i": start_i,
			"returning": false, "parked": false,
			"route": route, "index": (start_i + 1) % route.size()})
	_box(self, Vector3(20, 0.09, 8), Vector3(-22, 0.045, 58),
		Color(0.55, 0.58, 0.62))
	_ground_sign("🏍️ バイク置き場", Vector3(-22, 0, 51.5),
		Color(1, 1, 1), 0.8, Color(0.25, 0.45, 0.85))
	for i in 5:
		var bx := -28.0 + i * 3.0
		var rack := _cylinder(self, 0.05, 1.6, Vector3(bx, 0.5, 56.5),
			Color(0.6, 0.62, 0.68))
		rack.rotation.z = PI / 2.0
		var parked_bike := _make_simple_bike(car_colors[(i + 2) % 8])
		parked_bike.position = Vector3(bx, 0, 58.5)
	# one empty slot at the east end (x=-13) for Kenta to park the
	# player's motorcycle in; the five parked bikes fill x=-28..-16
	var empty_rack := _cylinder(self, 0.05, 1.6,
		Vector3(-13, 0.5, 56.5), Color(0.6, 0.62, 0.68))
	empty_rack.rotation.z = PI / 2.0


func _send_visitor_cars_back() -> void:
	# at closing time the cars turn back to the visitor parking lot
	for i in _visitor_cars.size():
		var vc := _visitor_cars[i]
		var node := vc["node"] as Node3D
		var pos := node.position
		var points: Array = []
		if pos.z < 25.0:
			points = [Vector3(-13, 0, 25), Vector3(13, 0, 25),
				Vector3(13, 0, 40)]
		elif pos.z < 40.0 and pos.x < 0.0:
			points = [Vector3(-13, 0, 40), Vector3(13, 0, 40)]
		elif pos.z < 46.0:
			points = [Vector3(13, 0, 40)]
		if pos.z >= 46.0 and pos.z < 82.0:
			# already on the entrance road: turn around here and
			# head back out instead of driving into the park
			points = [Vector3(1.6, 0, maxf(pos.z + 8.0, 54.0)),
				Vector3(1.6, 0, 82)]
		elif pos.z < 82.0:
			points.append(Vector3(1.6, 0, 46))
			points.append(Vector3(1.6, 0, 82))
		points.append(Vector3(25.0 + float(i) * 3.0, 0, 84))
		vc["route"] = points
		vc["index"] = 0
		vc["returning"] = true
		vc["parked"] = false


func _reset_visitor_cars() -> void:
	for vc in _visitor_cars:
		var route: Array = vc["home_route"]
		var start_i := int(vc["start_i"])
		var node := vc["node"] as Node3D
		node.position = route[start_i]
		var next_pt: Vector3 = route[(start_i + 1) % route.size()]
		node.rotation.y = atan2(next_pt.x - node.position.x,
			next_pt.z - node.position.z)
		vc["route"] = route
		vc["index"] = (start_i + 1) % route.size()
		vc["returning"] = false
		vc["parked"] = false
		vc["cur_speed"] = float(vc["speed"])


func _update_visitor_cars(delta: float) -> void:
	# at closing the cars turn back to the parking lot; they stop
	# for an evacuation and an earthquake, and otherwise brake
	# for whoever is ahead of them
	if _evacuating or _evac_returning or _quake_stage == "shaking":
		return
	# substep so a low frame rate cannot make a car jump metres in
	# one frame and cut a corner into the oncoming lane
	var steps := clampi(ceili(delta * 30.0), 1, 12)
	for i in steps:
		_step_visitor_cars(delta / float(steps))


func _step_visitor_cars(delta: float) -> void:
	for vc in _visitor_cars:
		if bool(vc.get("parked", false)):
			continue
		if (_closing or _closed) and not bool(vc.get("returning", false)):
			continue
		var node := vc["node"] as Node3D
		var route: Array = vc["route"]
		var goal: Vector3 = route[int(vc["index"])]
		var to_goal := goal - node.position
		to_goal.y = 0.0
		if to_goal.length() < 1.6:
			if bool(vc.get("returning", false)) \
					and int(vc["index"]) >= route.size() - 1:
				vc["returning"] = false
				vc["parked"] = true
				vc["cur_speed"] = 0.0
			else:
				vc["index"] = (int(vc["index"]) + 1) % route.size()
			continue
		var forward := node.transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var side := Vector3(-forward.z, 0, forward.x)
		var blocked := false
		var obstacles: Array[Vector3] = []
		for other in _visitor_cars:
			if other != vc and not bool(other.get("parked", false)):
				obstacles.append((other["node"] as Node3D).position)
		if _car != null:
			obstacles.append(_car.position)
		if _bike != null:
			obstacles.append(_bike.position)
		if _player.global_position.y < 2.5:
			obstacles.append(_player.global_position)
		for obstacle in obstacles:
			var rel := obstacle - node.position
			rel.y = 0.0
			var ahead := rel.dot(forward)
			if ahead > 0.5 and ahead < 6.5 \
					and absf(rel.dot(side)) < 2.0:
				blocked = true
				break
		if not blocked:
			# stop before a locomotive crossing whose barriers are
			# down; a car already inside the crossing clears it
			var car_r := Vector2(node.position.x,
				node.position.z - 18.0).length()
			if car_r < 21.8 or car_r > 26.2:
				for crossing in _loco_crossings:
					if not bool(crossing["active"]):
						continue
					var ca := float(crossing["angle"])
					var rel3 := _loco_point(ca, 24.0) - node.position
					rel3.y = 0.0
					var ahead3 := rel3.dot(forward)
					if ahead3 > 2.5 and ahead3 < 10.0 \
							and absf(rel3.dot(side)) < 3.0:
						blocked = true
						break
		if not blocked and not bool(vc.get("returning", false)):
			for sig in _signals:
				if not bool(sig["red"]):
					continue
				var rel2: Vector3 = sig["pos"] - node.position
				rel2.y = 0.0
				var ahead2 := rel2.dot(forward)
				if ahead2 > 2.5 and ahead2 < 10.0 \
						and absf(rel2.dot(side)) < 3.5:
					blocked = true
					break
		var target_speed := 0.0 if blocked else float(vc["speed"])
		vc["cur_speed"] = move_toward(float(vc["cur_speed"]),
			target_speed, 8.0 * delta)
		var dir := to_goal.normalized()
		var target_yaw := atan2(dir.x, dir.z)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw,
			delta * 2.2 * clampf(float(vc["cur_speed"]) / 6.0, 0.0, 1.0))
		forward = node.transform.basis.z
		forward.y = 0.0
		node.position += forward.normalized() \
			* float(vc["cur_speed"]) * delta
		node.position.y = 0.0


func _make_rail_card(root: Node3D, color: Color) -> Node3D:
	# a railway card held in the right hand, like the player's
	var card := Node3D.new()
	card.position = Vector3(0.58, 1.12, 0.38)
	card.rotation.x = -0.45
	root.add_child(card)
	_box(card, Vector3(0.52, 0.34, 0.04), Vector3.ZERO, color)
	_box(card, Vector3(0.52, 0.1, 0.045), Vector3(0, 0.09, 0),
		Color(0.98, 0.85, 0.3))
	_sign("🚃", Vector3(0, -0.05, 0.05), Color(0.98, 0.98, 0.98),
		card, 0.34)
	return card


func _make_umbrella(root: Node3D, color: Color) -> Node3D:
	var umbrella := Node3D.new()
	umbrella.position = Vector3(0.45, 1.35, 0)
	umbrella.visible = false
	root.add_child(umbrella)
	_cylinder(umbrella, 0.035, 1.15, Vector3(0, 0.45, 0),
		Color(0.35, 0.3, 0.28))
	_sphere(umbrella, 0.95, Vector3(0, 1.05, 0), color,
		Vector3(1, 0.28, 1))
	return umbrella


func _build_friends() -> void:
	# two friends who follow the player and ride in the rear seats
	var specs := [
		{"name": "女装君", "shirt": Color(0.98, 0.55, 0.75),
			"pants": Color(0.95, 0.4, 0.65), "scale": 1.0,
			"pos": Vector3(4, 0, 50)},
		{"name": "小精君", "shirt": Color(0.35, 0.8, 0.45),
			"pants": Color(0.25, 0.55, 0.35), "scale": 0.72,
			"pos": Vector3(-4, 0, 50)},
	]
	for spec in specs:
		var parts := _build_character(self, spec["shirt"], spec["pants"],
			false)
		var root: Node3D = parts["root"]
		root.position = spec["pos"]
		root.scale = Vector3.ONE * float(spec["scale"])
		if spec["name"] == "女装君":
			# pink skirt, long hair and a ribbon
			var skirt := _cylinder(root, 0.55, 0.65, Vector3(0, 0.75, 0),
				Color(0.98, 0.5, 0.72), 0.28)
			_box(root, Vector3(0.62, 0.95, 0.25), Vector3(0, 1.55, -0.3),
				Color(0.35, 0.22, 0.15))
			_sphere(root, 0.16, Vector3(0.3, 2.05, 0.1),
				Color(0.95, 0.25, 0.45))
		else:
			# pointy hat and ears for the little sprite
			var hat := _cylinder(root, 0.05, 0.75, Vector3(0, 2.25, 0),
				Color(0.2, 0.65, 0.35), 0.34)
			for ex in [-0.38, 0.38]:
				var ear := _cylinder(root, 0.02, 0.4, Vector3(ex, 1.85, 0),
					Color(0.98, 0.82, 0.68), 0.09)
				ear.rotation.z = -signf(ex) * 1.1
		_sign(spec["name"], Vector3(0, 2.65, 0), Color(0.3, 0.45, 0.85),
			root, 0.55)
		parts["name"] = spec["name"]
		parts["phase"] = randf() * TAU
		parts["umbrella"] = _make_umbrella(root, spec["shirt"])
		parts["rail_card"] = _make_rail_card(root, spec["shirt"])
		_friends.append(parts)


func _update_friends(delta: float) -> void:
	for i in _friends.size():
		var friend := _friends[i]
		var root := friend["root"] as Node3D
		if (_evacuating or _evac_returning) \
				and not bool(friend.get("evac_active", true)) \
				and _vehicle_kind == "":
			continue  # outside the park: stay put
		if _vehicle_kind == "car":
			# rear seats: 女装君 left, 小精君 right
			root.position = _car.position \
				+ _car.transform.basis * CAR_SEATS[2 + i]
			root.rotation.y = _car.rotation.y
			continue
		if _vehicle_kind in ["bus", "route_bus"] or _in_bus_kind != "":
			var bus_node := _vehicle_node(
				_vehicle_kind if _vehicle_kind != "" else _in_bus_kind)
			root.position = bus_node.position + bus_node.transform.basis \
				* _bus_seat_position(BUS_FRIEND_SEATS[i])
			root.rotation.y = bus_node.rotation.y
			continue
		if _quake_stage == "shaking" and not _closing and not _closed:
			# same as the visitors: stop and cover their heads
			(friend["arm_l"] as Node3D).rotation.x = -2.6
			(friend["arm_r"] as Node3D).rotation.x = -2.6
			(friend["leg_l"] as Node3D).rotation.x = 0.0
			(friend["leg_r"] as Node3D).rotation.x = 0.0
			continue
		var back := -_visual.transform.basis.z
		var side := _visual.transform.basis.x * (1.6 if i == 0 else -1.6)
		var goal := _player.global_position + back * 2.6 + side
		goal.y = _player.global_position.y
		var to_goal := goal - root.position
		to_goal.y = 0.0
		if to_goal.length() > 30.0:
			root.position = goal
		elif to_goal.length() > 0.7:
			var fdir := _loco_dir(root.position, goal, root)
			if fdir != Vector3.ZERO:
				root.position += fdir * minf(
					to_goal.length() * 2.2, 9.0) * delta
				root.rotation.y = lerp_angle(root.rotation.y,
					atan2(fdir.x, fdir.z), delta * 6.0)
				_animate_npc(friend, delta, 4.0)
		root.position.y = goal.y


func _make_signal(pos: Vector3, offset: float) -> void:
	# one crosswalk with a vehicle signal and a pedestrian signal
	for i in 6:
		_box(self, Vector3(0.85, 0.06, 3.2),
			pos + Vector3(-3.4 + i * 1.36, 0.12, 0),
			Color(0.98, 0.98, 0.98))
	_cylinder(self, 0.09, 3.6, pos + Vector3(5.2, 1.8, -2.5),
		Color(0.35, 0.38, 0.42))
	_box(self, Vector3(0.55, 1.5, 0.4), pos + Vector3(5.2, 3.9, -2.5),
		Color(0.15, 0.16, 0.2))
	var lamps := {}
	lamps["car_red"] = _sphere(self, 0.19, pos + Vector3(5.2, 4.35, -2.72),
		Color(0.9, 0.15, 0.15), Vector3.ONE, true)
	lamps["car_yellow"] = _sphere(self, 0.19,
		pos + Vector3(5.2, 3.9, -2.72), Color(0.98, 0.8, 0.2),
		Vector3.ONE, true)
	lamps["car_green"] = _sphere(self, 0.19,
		pos + Vector3(5.2, 3.45, -2.72), Color(0.2, 0.85, 0.35),
		Vector3.ONE, true)
	_cylinder(self, 0.08, 2.6, pos + Vector3(-5.2, 1.3, 2.5),
		Color(0.35, 0.38, 0.42))
	_box(self, Vector3(0.5, 1.0, 0.35), pos + Vector3(-5.2, 2.9, 2.5),
		Color(0.15, 0.16, 0.2))
	lamps["ped_red"] = _sign("🚷", pos + Vector3(-5.2, 3.18, 2.3),
		Color(0.95, 0.25, 0.25), null, 0.5)
	lamps["ped_green"] = _sign("🚶", pos + Vector3(-5.2, 2.62, 2.3),
		Color(0.25, 0.9, 0.4), null, 0.5)
	_signals.append({"pos": pos, "lamps": lamps, "offset": offset,
		"red": false})


func _build_traffic_signal() -> void:
	# entrance plus signals inside the park around the plaza loop
	_make_signal(Vector3(0, 0, 58), 0.0)
	_make_signal(Vector3(13, 0, 32), 8.0)
	_make_signal(Vector3(-13, 0, 32), 16.0)
	_make_signal(Vector3(0, 0, 25), 4.0)


func _update_traffic_signal(delta: float) -> void:
	_signal_timer = fmod(_signal_timer + delta, 24.0)
	for sig in _signals:
		var t := fmod(_signal_timer + float(sig["offset"]), 24.0)
		# cars green 10s, yellow 2s, red 12s; pedestrians opposite
		var car_green := t < 10.0
		var car_yellow := t >= 10.0 and t < 12.0
		var car_red := t >= 12.0
		sig["red"] = car_red or car_yellow
		var lamps: Dictionary = sig["lamps"]
		(lamps["car_green"] as Node3D).visible = car_green
		(lamps["car_yellow"] as Node3D).visible = car_yellow
		(lamps["car_red"] as Node3D).visible = car_red
		(lamps["ped_green"] as Node3D).visible = car_red
		(lamps["ped_red"] as Node3D).visible = not car_red


func _update_departures(delta: float) -> void:
	for dep in _departures.duplicate():
		var node := dep["node"] as Node3D
		dep["speed"] = move_toward(float(dep["speed"]), 11.0, 6.0 * delta)
		node.position.z += float(dep["speed"]) * delta
		if node.position.z > 84.0:
			node.rotation.y = lerp_angle(node.rotation.y, PI / 2.0,
				delta * 2.0)
			node.position.x += float(dep["speed"]) * delta * 0.8
		if node.position.z > 130.0 or node.position.x > 90.0:
			node.queue_free()
			_departures.erase(dep)


func _build_yuuenchi_interchange() -> void:
	# interchange 20 m south of the park entrance gate (z=64 -> z=84):
	# an elevated crossing road with ramps, ETC gates and signs
	var deck := Color(0.5, 0.52, 0.56)
	_box(self, Vector3(64, 0.6, 9), Vector3(0, 8.0, 84), deck)
	for px in [-28.0, -14.0, 14.0, 28.0]:
		_cylinder(self, 0.7, 8.0, Vector3(px, 4.0, 84),
			Color(0.62, 0.64, 0.68))
	for side_z in [79.8, 88.2]:
		_box(self, Vector3(64, 0.7, 0.35), Vector3(0, 8.7, side_z),
			Color(0.75, 0.78, 0.82))
	for dash_x in range(-30, 32, 6):
		_box(self, Vector3(2.6, 0.1, 0.25), Vector3(dash_x, 8.36, 84),
			Color(0.98, 0.98, 0.95))
	# ramps down to the entrance road on both sides
	for ramp_x in [-20.0, 20.0]:
		var ramp := _box(self, Vector3(26, 0.5, 6),
			Vector3(ramp_x, 4.0, 84), deck)
		ramp.rotation.z = atan2(8.0, 26.0) * (1.0 if ramp_x < 0 else -1.0)
	# ETC toll gates under the deck
	for gx in [-3.2, 3.2]:
		_box(self, Vector3(1.2, 3.2, 1.2), Vector3(gx, 1.6, 84),
			Color(0.9, 0.92, 0.95))
		_box(self, Vector3(5.6, 0.35, 0.35), Vector3(0, 3.4, 84),
			Color(0.25, 0.55, 0.85))
	_sign("🛣️ ゆうえんちインター", Vector3(0, 11.5, 84),
		Color(0.2, 0.5, 0.85), null, 1.5)
	_sign("ETC", Vector3(0, 4.6, 84), Color(0.55, 0.3, 0.85), null, 1.0)
	_sign("出口 ゆうえんち", Vector3(12, 9.8, 79.6),
		Color(0.25, 0.6, 0.4), null, 0.9)


func _bus_face(parent: Node3D, pos: Vector3, side: float,
		body_color: Color, radius := 0.34) -> void:
	# a smiling locomotive face painted on the side of a Thomas bus
	_box(parent, Vector3(0.06, radius * 1.75, radius * 2.25),
		pos + Vector3(-side * 0.015, -radius * 0.12, 0), body_color)
	_box(parent, Vector3(0.07, radius * 0.55, radius * 0.38),
		pos + Vector3(side * 0.015, radius * 1.02, 0),
		Color(0.08, 0.09, 0.12))
	var face := _cylinder(parent, radius, 0.07,
		pos + Vector3(side * 0.04, radius * 0.16, 0),
		Color(0.84, 0.86, 0.88))
	face.rotation.z = PI / 2.0
	for eye_z in [-radius * 0.36, radius * 0.36]:
		_sphere(parent, radius * 0.11,
			pos + Vector3(side * 0.095, radius * 0.34, eye_z),
			Color(0.04, 0.05, 0.08), Vector3(0.45, 1.0, 1.0))
	_box(parent, Vector3(0.04, radius * 0.08, radius * 0.68),
		pos + Vector3(side * 0.095, -radius * 0.1, 0),
		Color(0.08, 0.09, 0.12))


func _bus_roof_face(parent: Node3D, pos: Vector3,
		body_color: Color) -> void:
	# the big locomotive faces painted across the sightseeing-bus roof
	_box(parent, Vector3(1.9, 0.05, 1.7), pos, body_color)
	_box(parent, Vector3(0.42, 0.07, 0.34),
		pos + Vector3(0, 0.035, 0.72), Color(0.08, 0.09, 0.12))
	_cylinder(parent, 0.78, 0.07, pos + Vector3(0, 0.045, -0.05),
		Color(0.84, 0.86, 0.88))
	for eye_x in [-0.27, 0.27]:
		_sphere(parent, 0.09, pos + Vector3(eye_x, 0.1, 0.16),
			Color(0.04, 0.05, 0.08), Vector3(1.0, 0.4, 1.0))
	_box(parent, Vector3(0.38, 0.04, 0.06),
		pos + Vector3(0, 0.1, -0.28), Color(0.08, 0.09, 0.12))


func _add_bus_lights(parent: Node3D, front_z: float) -> void:
	# warm ceiling lights inside, plus real headlights; every
	# light and glowing panel is tracked per bus so an empty bus
	# can go completely dark (see _update_bus_lights)
	var lights: Array = []
	var panels: Array = []
	for z in [2.7, 0.0, -2.7]:
		panels.append([_box(parent, Vector3(0.72, 0.06, 1.45),
			Vector3(0, 3.02, z), Color(1.0, 0.9, 0.62), true),
			Color(1.0, 0.9, 0.62)])
		var ceiling := OmniLight3D.new()
		ceiling.position = Vector3(0, 2.72, z)
		ceiling.light_color = Color(1.0, 0.88, 0.66)
		ceiling.light_energy = 0.9
		ceiling.omni_range = 5.0
		ceiling.shadow_enabled = false
		parent.add_child(ceiling)
		_bus_lights.append(ceiling)
		lights.append(ceiling)
	for x in [-0.92, 0.92]:
		panels.append([_box(parent, Vector3(0.42, 0.22, 0.08),
			Vector3(x, 0.85, front_z), Color(1.0, 0.94, 0.68), true),
			Color(1.0, 0.94, 0.68)])
		var headlight := SpotLight3D.new()
		headlight.position = Vector3(x, 0.85, front_z)
		headlight.rotation.y = PI  # bus forward is +Z
		headlight.light_color = Color(1.0, 0.93, 0.72)
		headlight.light_energy = 2.0
		headlight.spot_range = 18.0
		headlight.spot_angle = 28.0
		headlight.shadow_enabled = false
		parent.add_child(headlight)
		_bus_lights.append(headlight)
		lights.append(headlight)
		panels.append([_box(parent, Vector3(0.34, 0.2, 0.08),
			Vector3(x, 0.85, -front_z), Color(0.95, 0.16, 0.14), true),
			Color(0.95, 0.16, 0.14)])
	# two windshield wipers on pivots (they sweep in the rain
	# while somebody is aboard; see _update_bus_wipers)
	for wx in [-0.48, 0.48]:
		var pivot := Node3D.new()
		pivot.position = Vector3(wx, 1.98, front_z - 0.04)
		parent.add_child(pivot)
		_box(pivot, Vector3(0.05, 0.85, 0.04), Vector3(0, 0.42, 0),
			Color(0.05, 0.06, 0.08))
		_bus_wipers.append({"pivot": pivot, "side": signf(wx),
			"bus": parent})
	# orange lights at the left and right of both the front and rear
	for x in [-1.22, 1.22]:
		for z in [front_z + 0.02, -front_z - 0.02]:
			var orange := _box(parent, Vector3(0.24, 0.36, 0.08),
				Vector3(x, 1.2, z), Color(1.0, 0.38, 0.0), true)
			_bus_orange_lights.append(orange)
			panels.append([orange, Color(1.0, 0.38, 0.0)])
	if parent == _route_bus:
		panels.append_array(_pending_bus_panels)
		_pending_bus_panels.clear()
	_bus_light_sets.append({"kind": "bus" if parent == _bus else "route_bus",
		"lights": lights, "panels": panels, "on": true})


func _bus_seat_position(index: int) -> Vector3:
	# 25 passenger seats: six rows of four plus one at the back
	if index >= 24:
		return Vector3(0, 0.95, -3.35)
	return Vector3(-0.85 + float(index % 4) * 0.57, 0.95,
		2.55 - float(index / 4) * 0.95)


# seats 5 and 6 (second row, middle pair) belong to 女装君 and 小精君,
# seat 7 beside them belongs to ミューズさん when she comes along,
# and the rearmost seat 24 is the バス確認人席; guests take the
# other 21 of the 25 seats so nobody sits on top of anybody
const BUS_FRIEND_SEATS := [5, 6]
const BUS_MUSE_SEAT := 7
const BUS_CHECKER_SEAT := 24
const BUS_GUEST_CAPACITY := 21


func _bus_guest_seat_position(index: int) -> Vector3:
	var seat := index
	for friend_seat in BUS_FRIEND_SEATS + [BUS_MUSE_SEAT]:
		if seat >= friend_seat:
			seat += 1
	return _bus_seat_position(seat)


func _update_bus_wipers(delta: float) -> void:
	_wiper_t += delta
	var raining := _weather in ["rain", "heavy", "thunder", "disaster"]
	for wiper in _bus_wipers:
		# same occupancy rule as the bus lights, so the janitor or
		# inspector riding home alone also gets wipers in the rain
		var kind := "bus" if wiper["bus"] == _bus else "route_bus"
		var occupied := _bus_occupied(kind)
		var pivot := wiper["pivot"] as Node3D
		if raining and occupied:
			pivot.rotation.z = float(wiper["side"]) \
				* (0.55 + sin(_wiper_t * 6.0) * 0.55)
		else:
			pivot.rotation.z = float(wiper["side"]) * 0.42


func _bus_occupied(kind: String) -> bool:
	# somebody is in this bus: a guest, the player driving or
	# walking inside, or the janitor/inspector riding home
	if kind == "bus":
		if not _bus_passengers.is_empty():
			return true
	else:
		if not _route_bus_passengers.is_empty():
			return true
	if _vehicle_kind == kind or _in_bus_kind == kind:
		return true
	for person in [_janitor, _quake_inspector]:
		if not person.is_empty() \
				and String(person.get("bus_state", "")) == "aboard" \
				and String(person.get("bus_kind", "")) == kind:
			return true
	return false


func _update_bus_lights() -> void:
	# an empty bus turns all its electrics off and goes dark:
	# ceiling lights, headlights, tail and orange lights, and
	# the destination display; anyone getting in turns them on
	for light_set in _bus_light_sets:
		var kind := String(light_set["kind"])
		var on := _bus_occupied(kind)
		# the バス確認人 sits in the rearmost seat whenever the
		# bus is in use; an empty bus has nobody in it and is dark
		for driver_map in _bus_driver_maps:
			if String(driver_map["kind"]) == kind:
				(driver_map["root"] as Node3D).visible = on
		if bool(light_set["on"]) == on:
			continue
		light_set["on"] = on
		for light in light_set["lights"]:
			(light as Light3D).visible = on
		for panel in light_set["panels"]:
			var node := panel[0] as MeshInstance3D
			var color: Color = panel[1]
			node.material_override = _mat(color, true) if on \
				else _mat(Color(color.r * 0.07, color.g * 0.07,
					color.b * 0.07), false)
		var dest_sign := _bus_dest_sign if kind == "bus" \
			else _route_dest_sign
		if dest_sign != null:
			# the destination display is electric too: off = blank
			dest_sign.visible = on
		var sign_index := 0 if kind == "bus" else 1
		if sign_index < _bus_driver_signs.size():
			(_bus_driver_signs[sign_index] as Label3D).visible = on


func _update_bus_checker() -> void:
	# the 点検係 rides in the バス確認人席 and checks the bus
	# whenever a bus is in use (the player's bus first), unless
	# he is busy with an earthquake or riding home at closing
	if _quake_inspector.is_empty():
		return
	var target := ""
	if _quake_stage == "" \
			and not (bool(_quake_inspector.get("evac_active", false)) \
				and not bool(_quake_inspector.get("evac_arrived", true))) \
			and String(_quake_inspector.get("bus_state", "")) == "":
		if _vehicle_kind in ["bus", "route_bus"]:
			target = _vehicle_kind
		elif _in_bus_kind in ["bus", "route_bus"]:
			target = _in_bus_kind
		elif not _bus_passengers.is_empty():
			target = "bus"
		elif not _route_bus_passengers.is_empty():
			target = "route_bus"
	var root := _quake_inspector["root"] as Node3D
	if target == "":
		if _inspector_checking_kind != "":
			_inspector_checking_kind = ""
			root.position = _quake_inspector["home"]
			root.rotation.y = PI
			root.visible = true
			(_quake_inspector["sign"] as Label3D).text = "🔍 点検係"
			(_quake_inspector["arm_l"] as Node3D).rotation.x = 0.0
			(_quake_inspector["arm_r"] as Node3D).rotation.x = 0.0
			(_quake_inspector["leg_l"] as Node3D).rotation.x = 0.0
			(_quake_inspector["leg_r"] as Node3D).rotation.x = 0.0
		return
	var node := _bus if target == "bus" else _route_bus
	if node == null:
		return
	if _inspector_checking_kind != target:
		_inspector_checking_kind = target
		(_quake_inspector["sign"] as Label3D).text = \
			"🔍 点検係（バス確認中）"
		_show_prompt("🔍 点検係が一番後ろの席でバスを確認しています", 4.0)
	root.visible = true
	root.position = node.position + node.transform.basis \
		* _bus_seat_position(BUS_CHECKER_SEAT)
	root.rotation.y = node.rotation.y
	(_quake_inspector["arm_l"] as Node3D).rotation.x = -0.9
	(_quake_inspector["arm_r"] as Node3D).rotation.x = -0.9
	(_quake_inspector["leg_l"] as Node3D).rotation.x = -1.35
	(_quake_inspector["leg_r"] as Node3D).rotation.x = -1.35


func _update_bus_passenger_seats() -> void:
	_update_staff_bus(0.016)
	_update_bus_checker()
	_update_bus_wipers(0.016)
	_update_bus_lights()
	_update_bus_maps()
	_update_umbrella_indoors()
	_update_bus_departure_tracking()
	_update_bus_timetables()
	# seated guests stay in their seats even when the player is not
	# driving: calling a bus with guests aboard carries them along
	# instead of leaving them floating where the bus used to be
	for pair in [[_bus, _bus_passengers],
			[_route_bus, _route_bus_passengers]]:
		var node := pair[0] as Node3D
		if node == null:
			continue
		var passengers: Array = pair[1]
		for j in passengers.size():
			var proot := _npcs[passengers[j]]["root"] as Node3D
			proot.position = node.position + node.transform.basis \
				* _bus_guest_seat_position(j)
			proot.rotation.y = node.rotation.y


func _add_bus_interior(parent: Node3D, kind: String) -> void:
	# バス確認人席: the rearmost seat, purple with a gold stripe.
	# The 点検係 sits here and checks the bus while it is in use
	# (see _update_bus_checker)
	var checker_seat := _bus_seat_position(BUS_CHECKER_SEAT)
	_box(parent, Vector3(0.56, 0.22, 0.2),
		Vector3(checker_seat.x, 2.02, checker_seat.z - 0.32),
		Color(0.98, 0.78, 0.12))
	_sign("🔍 バス確認人席", Vector3(0.75, 2.92, -3.55),
		Color(0.45, 0.2, 0.75), parent, 0.42)
	# floor, aisle, dashboard, driver/front seats and steering wheel,
	# so the inside can be seen through the windows and walked in
	_box(parent, Vector3(2.45, 0.08, 8.9), Vector3(0, 0.52, 0),
		Color(0.32, 0.34, 0.38))
	_box(parent, Vector3(0.62, 0.03, 8.2), Vector3(0, 0.57, -0.2),
		Color(0.55, 0.58, 0.62))
	# inner walls below the windows, with gaps at the doors
	_box(parent, Vector3(0.06, 1.45, 8.9), Vector3(-1.24, 1.28, 0),
		Color(0.92, 0.93, 0.95))
	var wall_segments := [[-4.45, 2.0], [3.2, 4.45]] if kind == "bus" \
		else [[-4.5, -1.15], [0.25, 2.75], [3.95, 4.5]]
	for segment in wall_segments:
		var seg_len: float = segment[1] - segment[0]
		_box(parent, Vector3(0.06, 1.45, seg_len),
			Vector3(1.24, 1.28, (segment[0] + segment[1]) * 0.5),
			Color(0.92, 0.93, 0.95))
	_box(parent, Vector3(2.45, 1.45, 0.06), Vector3(0, 1.28, -4.42),
		Color(0.92, 0.93, 0.95))
	_box(parent, Vector3(2.35, 0.55, 0.55), Vector3(0, 1.35, 4.28),
		Color(0.16, 0.18, 0.22))
	for seat_x in [-0.65, 0.65]:
		_box(parent, Vector3(0.62, 1.25, 0.18),
			Vector3(seat_x, 1.72, 3.28), Color(0.18, 0.3, 0.62))
		_box(parent, Vector3(0.62, 0.18, 0.62),
			Vector3(seat_x, 1.12, 3.6), Color(0.14, 0.24, 0.5))
	var wheel := _cylinder(parent, 0.3, 0.06, Vector3(-0.65, 1.72, 3.98),
		Color(0.08, 0.09, 0.12))
	wheel.rotation.x = 1.15
	_box(parent, Vector3(0.08, 0.08, 0.45), Vector3(-0.65, 1.55, 4.12),
		Color(0.08, 0.09, 0.12))
	# bus map screen by the driver seat, on the dashboard,
	# facing the driver; it lights up only while the bus is
	# in use, like the rest of the electrics
	var driver_map := Node3D.new()
	driver_map.position = Vector3(0.22, 1.3, 4.16)
	driver_map.rotation.y = PI
	driver_map.scale = Vector3.ONE * 0.4
	parent.add_child(driver_map)
	_build_bus_map_screen(driver_map, -1)
	driver_map.visible = false
	_bus_driver_maps.append({"kind": kind, "root": driver_map})
	# handrails along the aisle
	for rail_x in [-0.42, 0.42]:
		var rail := _cylinder(parent, 0.035, 7.6,
			Vector3(rail_x, 2.85, -0.4), Color(0.98, 0.72, 0.12))
		rail.rotation.x = PI / 2.0


func _build_bus() -> void:
	# a bus the player drives, parked by the visitor parking lot
	_bus = Node3D.new()
	_bus.position = Vector3(48, 17.45, 1985)
	add_child(_bus)
	# Thomas Land sightseeing coach, after the user's toy-bus photos:
	# solid colourful roof, dark window band, painted side panels.
	_box(_bus, Vector3(2.6, 1.5, 0.08), Vector3(0, 1.25, 4.72),
		Color(0.08, 0.1, 0.14))
	_box(_bus, Vector3(2.55, 0.16, 0.09), Vector3(0, 1.18, 4.8),
		Color(0.96, 0.97, 0.98))
	for corner_x in [-1.08, 1.08]:
		_box(_bus, Vector3(0.44, 0.85, 0.09),
			Vector3(corner_x, 0.95, 4.8), Color(0.12, 0.72, 0.32))
	var panel_colors := [Color(0.98, 0.78, 0.12),
		Color(0.2, 0.72, 0.35), Color(0.15, 0.55, 0.9),
		Color(0.95, 0.55, 0.12), Color(0.96, 0.97, 0.98),
		Color(0.98, 0.62, 0.15), Color(0.96, 0.97, 0.98)]
	var face_colors := [Color(0.2, 0.72, 0.35),
		Color(0.15, 0.55, 0.9), Color(0.9, 0.25, 0.25),
		Color(0.15, 0.55, 0.9), Color(0.96, 0.97, 0.98),
		Color(0.15, 0.55, 0.9), Color(0.2, 0.72, 0.35)]
	for panel_i in 7:
		var panel_z := -3.9 + float(panel_i) * 1.3
		for wx in [-1.315, 1.315]:
			_box(_bus, Vector3(0.05, 1.28, 1.22),
				Vector3(wx, 1.18, panel_z), panel_colors[panel_i])
			if panel_i != 4:
				_bus_face(_bus, Vector3(signf(wx) * 1.36, 1.18,
					panel_z), signf(wx), face_colors[panel_i], 0.34)
	for wx in [-1.36, 1.36]:
		var side := signf(wx)
		_flat_sign("THOMAS\nLAND",
			Vector3(wx + side * 0.06, 1.25, 1.3),
			Color(0.85, 0.15, 0.2), _bus, 0.4,
			PI / 2.0 if side > 0.0 else -PI / 2.0)
	# clear windows between white pillars; the inside is visible
	for wz in [-3.9, -2.6, -1.3, 0.0, 1.3, 2.6, 3.9]:
		for wx in [-1.32, 1.32]:
			_box(_bus, Vector3(0.06, 0.92, 1.12), Vector3(wx, 2.58, wz),
				Color(0.1, 0.16, 0.22, 0.45))
	for pz in [-4.62, -3.25, -1.95, -0.65, 0.65, 1.95, 3.25, 4.62]:
		for wx in [-1.325, 1.325]:
			_box(_bus, Vector3(0.07, 1.08, 0.18), Vector3(wx, 2.58, pz),
				Color(0.08, 0.1, 0.14))
	for wx in [-1.325, 1.325]:
		_box(_bus, Vector3(0.07, 0.16, 9.5), Vector3(wx, 2.05, 0),
			Color(0.12, 0.72, 0.32))
		_box(_bus, Vector3(0.07, 0.14, 9.5), Vector3(wx, 3.08, 0),
			Color(0.96, 0.97, 0.98))
	# solid roof in the photo's colour blocks, faces painted on top
	_box(_bus, Vector3(2.7, 0.18, 1.25), Vector3(0, 3.18, 4.18),
		Color(0.98, 0.78, 0.08))
	_box(_bus, Vector3(2.7, 0.18, 2.75), Vector3(0, 3.18, 2.18),
		Color(0.96, 0.97, 0.98))
	_box(_bus, Vector3(2.7, 0.18, 1.9), Vector3(0, 3.18, -0.15),
		Color(0.15, 0.55, 0.9))
	_box(_bus, Vector3(2.7, 0.18, 1.15), Vector3(0, 3.18, -1.68),
		Color(0.96, 0.97, 0.98))
	_box(_bus, Vector3(2.7, 0.18, 1.9), Vector3(0, 3.18, -3.2),
		Color(0.98, 0.78, 0.08))
	_box(_bus, Vector3(2.7, 0.18, 0.65), Vector3(0, 3.18, -4.48),
		Color(0.15, 0.65, 0.95))
	_bus_roof_face(_bus, Vector3(0, 3.29, -0.15),
		Color(0.15, 0.55, 0.9))
	_bus_roof_face(_bus, Vector3(0, 3.29, -3.2),
		Color(0.2, 0.72, 0.35))
	_flat_sign("THOMAS LAND", Vector3(0, 3.36, -1.68),
		Color(0.85, 0.15, 0.2), _bus, 0.5).rotation.x = -PI / 2.0
	_flat_sign("THOMAS LAND", Vector3(0, 1.38, 4.88),
		Color(0.95, 0.95, 0.95), _bus, 0.3)
	# roof air-conditioner pod and vents
	_box(_bus, Vector3(1.25, 0.12, 1.55), Vector3(0, 3.32, 2.75),
		Color(0.92, 0.94, 0.96))
	for vent_x in [-0.38, 0.0, 0.38]:
		_cylinder(_bus, 0.11, 0.05, Vector3(vent_x, 3.4, 2.35),
			Color(0.78, 0.82, 0.86))
	for slot_i in 5:
		_box(_bus, Vector3(0.95, 0.04, 0.09),
			Vector3(0, 3.39, 2.95 + float(slot_i) * 0.16),
			Color(0.72, 0.76, 0.8))
	for edge_x in [-1.36, 1.36]:
		_box(_bus, Vector3(0.06, 0.14, 5.4),
			Vector3(edge_x, 3.1, 0.9), Color(0.12, 0.72, 0.32))
	# big dark windshield, black band and red front bumper
	_box(_bus, Vector3(2.38, 1.05, 0.08), Vector3(0, 2.52, 4.78),
		Color(0.1, 0.16, 0.22, 0.55))
	_box(_bus, Vector3(2.62, 0.34, 0.12), Vector3(0, 3.18, 4.79),
		Color(0.98, 0.78, 0.08))
	_box(_bus, Vector3(2.55, 0.62, 0.1), Vector3(0, 0.82, 4.79),
		Color(0.88, 0.16, 0.2))
	_box(_bus, Vector3(0.72, 0.28, 0.06), Vector3(0, 1.35, 4.82),
		Color(0.08, 0.1, 0.14))
	for hx in [-0.92, 0.92]:
		_box(_bus, Vector3(0.42, 0.18, 0.06), Vector3(hx, 0.86, 4.86),
			Color(1.0, 0.95, 0.75), true)
	# rear window and colourful tail panel
	_box(_bus, Vector3(2.15, 0.78, 0.08), Vector3(0, 2.62, -4.78),
		Color(0.1, 0.16, 0.22, 0.55))
	_box(_bus, Vector3(2.45, 1.05, 0.08), Vector3(0, 1.35, -4.79),
		Color(0.96, 0.97, 0.98))
	for tail_x in [-1.18, 1.18]:
		_box(_bus, Vector3(0.18, 0.55, 0.06),
			Vector3(tail_x, 1.25, -4.86), Color(0.9, 0.2, 0.2), true)
		_box(_bus, Vector3(0.18, 0.25, 0.06),
			Vector3(tail_x, 0.82, -4.86), Color(1.0, 0.95, 0.8), true)
	for rear_face in [[-0.62, Color(0.15, 0.55, 0.9)],
			[0.62, Color(0.2, 0.72, 0.35)]]:
		_box(_bus, Vector3(0.78, 0.82, 0.05),
			Vector3(rear_face[0], 1.35, -4.85), rear_face[1])
		var rear_disc := _cylinder(_bus, 0.3, 0.06,
			Vector3(rear_face[0], 1.42, -4.9),
			Color(0.84, 0.86, 0.88))
		rear_disc.rotation.x = PI / 2.0
		for eye_x in [-0.11, 0.11]:
			_sphere(_bus, 0.035,
				Vector3(rear_face[0] + eye_x, 1.52, -4.95),
				Color(0.04, 0.05, 0.08), Vector3(1.0, 1.0, 0.45))
	# mirrors on black arms
	for mx in [-1.52, 1.52]:
		_box(_bus, Vector3(0.42, 0.07, 0.07), Vector3(mx, 2.92, 4.62),
			Color(0.08, 0.09, 0.12))
		_box(_bus, Vector3(0.09, 0.52, 0.28),
			Vector3(mx + signf(mx) * 0.18, 2.72, 4.62),
			Color(0.08, 0.09, 0.12))
	# passenger door beside the seat next to the driver
	_bus_door = _box(_bus, Vector3(0.1, 2.3, 1.15),
		Vector3(1.34, 1.55, 2.6), Color(0.08, 0.1, 0.14))
	_box(_bus_door, Vector3(0.06, 0.95, 0.95), Vector3(0.06, 0.48, 0),
		Color(0.35, 0.55, 0.68, 0.18))
	_box(_bus_door, Vector3(0.06, 0.72, 0.95), Vector3(0.06, -0.68, 0),
		Color(0.15, 0.55, 0.9))
	_sign("ドア", Vector3(1.55, 3.0, 2.6), Color(0.3, 0.55, 0.85),
		_bus, 0.5)
	_bus_dest_sign = _flat_sign("%sゆき" % BUS_DESTS[_bus_dest_i],
		Vector3(0, 3.2, 4.88), Color(0.1, 0.2, 0.5), _bus, 0.42)
	for wz in [-3.2, 3.2]:
		for wx in [-1.25, 1.25]:
			var wheel := _cylinder(_bus, 0.55, 0.35,
				Vector3(wx, 0.55, wz), Color(0.12, 0.13, 0.16))
			wheel.rotation.z = PI / 2.0
			var hub := _cylinder(_bus, 0.27, 0.38,
				Vector3(wx, 0.55, wz), Color(0.78, 0.82, 0.86))
			hub.rotation.z = PI / 2.0
	# 25 seats: six rows of four plus one at the back
	var seat_colors := [Color(0.15, 0.55, 0.9),
		Color(0.9, 0.3, 0.3), Color(0.2, 0.72, 0.35),
		Color(0.98, 0.72, 0.12)]
	for seat_i in 25:
		var seat_pos := _bus_seat_position(seat_i)
		var seat_color: Color = Color(0.55, 0.3, 0.85) \
			if seat_i == BUS_CHECKER_SEAT \
			else seat_colors[seat_i % seat_colors.size()]
		_box(_bus, Vector3(0.52, 1.05, 0.18),
			Vector3(seat_pos.x, 1.62, seat_pos.z - 0.32), seat_color)
		_box(_bus, Vector3(0.52, 0.18, 0.58),
			Vector3(seat_pos.x, 1.15, seat_pos.z),
			seat_color.darkened(0.12))
	_add_bus_interior(_bus, "bus")
	_add_bus_lights(_bus, 4.78)
	_bus_driver_signs.append(_sign("プレイヤーが運転士です",
		Vector3(1.75, 3.68, 2.6), Color(0.08, 0.3, 0.78), _bus, 0.62))
	_sign("🚌 トーマス観光バス25席（運転士はプレイヤー） E/Y", Vector3(48, 22.0, 1985),
		Color(0.85, 0.6, 0.15), null, 0.9)


func _build_parking_garage() -> void:
	# five-storey parking garage in town; the bus starts here
	var base := Vector3(48, 0, 1985)
	for floor_i in 6:
		var y := float(floor_i) * 3.4
		_solid_box(base + Vector3(0, y + 3.2, 0),
			Vector3(26, 0.45, 20), Color(0.72, 0.74, 0.78))
		for cx in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			for cz in [-9.0, 9.0]:
				_box(self, Vector3(0.7, 3.4, 0.7),
					base + Vector3(cx, y + 1.7, cz),
					Color(0.62, 0.64, 0.68))
		_box(self, Vector3(26, 0.8, 0.3), base + Vector3(0, y + 2.8, -9.8),
			Color(0.85, 0.6, 0.25))
		_box(self, Vector3(26, 0.8, 0.3), base + Vector3(0, y + 2.8, 9.8),
			Color(0.85, 0.6, 0.25))
		_sign("%dかい" % (floor_i + 1),
			base + Vector3(-13.5, y + 1.8, 0),
			Color(0.3, 0.5, 0.85), null, 0.8)
		# a few parked cars on each floor
		for car_i in 3:
			if floor_i == 0 and car_i == 1:
				continue  # the bus space
			var parked := _make_simple_car(
				[Color(0.85, 0.4, 0.35), Color(0.35, 0.55, 0.85),
				Color(0.45, 0.75, 0.5), Color(0.95, 0.8, 0.35)][
				(floor_i + car_i) % 4])
			parked.position = base + Vector3(
				-8.0 + float(car_i) * 8.0, y + 0.45, -5.0)
	# ramps between every floor, alternating sides
	for floor_i in 5:
		var y := float(floor_i) * 3.4
		var ramp_x := 48.0 + (8.0 if floor_i % 2 == 0 else -8.0)
		var framp := _solid_box(Vector3(ramp_x, y + 1.7, 1985),
			Vector3(6, 0.45, 18), Color(0.58, 0.6, 0.65))
		framp.rotation.x = atan2(3.4, 18.0) * (1.0 if floor_i % 2 == 0 else -1.0)
		_sign("坂道 %dかい→%dかい" % [floor_i + 1, floor_i + 2],
			Vector3(ramp_x, y + 4.2, 1977),
			Color(0.3, 0.55, 0.85), null, 0.7)
	# entrance ramp and sign
	var ramp := _box(self, Vector3(8, 0.4, 14),
		base + Vector3(0, 0.2, 16), Color(0.55, 0.57, 0.62))
	_sign("🅿️ 6かいだて駐車場", base + Vector3(0, 19.5, 0),
		Color(0.25, 0.5, 0.9), null, 1.4)
	_sign("入口", base + Vector3(0, 4.2, 12),
		Color(0.3, 0.65, 0.4), null, 0.9)
	# bus-only ramp from the ground up to the fifth floor
	var bus_ramp := _solid_box(Vector3(48, 7.0, 2022),
		Vector3(7, 0.5, 56), Color(0.55, 0.6, 0.68))
	bus_ramp.rotation.x = atan2(17.45, 56.0)
	for rail_x in [44.4, 51.6]:
		var rail := _box(self, Vector3(0.35, 0.8, 56),
			Vector3(rail_x, 7.5, 2022), Color(0.95, 0.7, 0.25))
		rail.rotation.x = atan2(17.45, 56.0)
	_sign("🚌 バス専用坂道（6かいへ）", Vector3(48, 3.2, 2052),
		Color(0.85, 0.6, 0.15), null, 1.0)
	# elevator so people can reach the fifth floor (and the bus)
	_box(self, Vector3(3.4, 17.5, 3.4), Vector3(36, 8.75, 1992),
		Color(0.65, 0.8, 0.92, 0.55))
	_box(self, Vector3(2.2, 2.6, 0.25), Vector3(36, 1.3, 1990.2),
		Color(0.85, 0.88, 0.92))
	_box(self, Vector3(2.2, 2.6, 0.25), Vector3(36, 15.35, 1990.2),
		Color(0.85, 0.88, 0.92))
	_sign("🛗 エレベーター E/Y", Vector3(36, 3.6, 1990),
		Color(0.3, 0.55, 0.9), null, 0.9)
	_sign("🛗 6かい E/Y", Vector3(36, 21.0, 1990),
		Color(0.3, 0.55, 0.9), null, 0.9)


func _bus_key(bus_node: Node3D) -> String:
	return "bus" if bus_node == _bus else "route_bus"


func _mark_bus_departed(bus_node: Node3D, stop_i: int,
		scheduled_dep: int) -> void:
	_bus_departures["%s:%d" % [_bus_key(bus_node), stop_i]] = scheduled_dep


func _bus_departed_stop(bus_node: Node3D, stop_i: int,
		scheduled_dep: int) -> bool:
	return int(_bus_departures.get(
		"%s:%d" % [_bus_key(bus_node), stop_i], -1)) == scheduled_dep


func _update_bus_departure_tracking() -> void:
	# remember when a bus actually leaves a stop, so the screen
	# timetable can tell a late departure from one that has gone
	var minute := int(_park_minutes)
	for bus_node in [_bus, _route_bus]:
		if bus_node == null:
			continue
		var key := _bus_key(bus_node)
		var current := -1
		for stop_i in BUS_STOPS.size():
			if bus_node.position.distance_to(BUS_STOPS[stop_i]) < 20.0:
				current = stop_i
				break
		var previous := int(_bus_at_stop.get(key, -1))
		if previous >= 0 and current != previous and minute >= 590:
			var last_dep := 590 + int((minute - 590) / 30) * 30
			var scheduled_dep := last_dep
			if minute - last_dep > 10 and last_dep + 30 - minute <= 10:
				scheduled_dep = last_dep + 30
			_mark_bus_departed(bus_node, previous, scheduled_dep)
		_bus_at_stop[key] = current


func _bus_delay_status(stop_i: int, minute: int) -> int:
	# 0 = on time / already departed, 1 = departure is late,
	# 2 = the bus never came. The scheduled departures are
	# 9:50, then every 30 minutes, and somebody must be waiting
	# at this stop for either notice to show.
	if minute < 592 or minute > 1430:
		return 0
	var last_dep := 590 + int((minute - 590) / 30) * 30
	if minute - last_dep < 2:
		return 0
	var waiting := false
	for npc in _npcs:
		if int(npc.get("bus_waiting", -1)) == stop_i \
				or (stop_i == 0 and int(npc.get("bus_queue", -1)) >= 0):
			waiting = true
			break
	if not waiting:
		return 0
	# a bus that has already left this stop is no longer a late
	# departure here; a bus still at the stop has not departed yet
	var bus_at_stop := false
	for bus_node in [_bus, _route_bus]:
		if bus_node == null:
			continue
		if bus_node.position.distance_to(BUS_STOPS[stop_i]) < 20.0:
			bus_at_stop = true
		elif _bus_departed_stop(bus_node, stop_i, last_dep):
			return 0
	# fifteen minutes after the scheduled departure, a bus that
	# still has not reached the stop is not coming at all
	if minute - last_dep >= 15 and not bus_at_stop:
		return 2
	return 1


func _update_bus_timetables() -> void:
	var minute := int(_park_minutes)
	# an earthquake that hits while the player is driving a bus
	# suspends bus service on every screen timetable until the
	# shaking and the safety inspection are over
	if _quake_stage in ["shaking", "inspecting"] \
			and _vehicle_kind in ["bus", "route_bus"]:
		_bus_quake_suspended = true
		_bus_quake_resumed = false
	elif _quake_stage == "delayed" and _bus_quake_suspended:
		# inspection over: service has resumed, with delays
		_bus_quake_resumed = true
		_bus_quake_suspended = false
	elif _quake_stage != "delayed":
		_bus_quake_resumed = false
		if _quake_stage not in ["shaking", "inspecting"]:
			_bus_quake_suspended = false
	var quake_suspended := _bus_quake_suspended \
		and _quake_stage in ["shaking", "inspecting"]
	var quake_resumed := _bus_quake_resumed \
		and _quake_stage == "delayed"
	var delayed := ""
	for stop_i in _bus_timetable_labels.size():
		# during the restaurant fire, buses turn back at the
		# ゆうえんちこうえん stop instead of going on to the park
		delayed += "6" if stop_i == 2 \
				and _fire_stage == "extinguishing" \
			else "5" if stop_i == 2 and _fire_stage != "" \
			else "4" if quake_resumed \
			else "3" if quake_suspended \
			else str(_bus_delay_status(stop_i, minute))
	if minute == _bus_timetable_minute and delayed == _bus_timetable_delayed \
			and not _bus_timetable_labels.is_empty() \
			and _bus_timetable_labels[0].text.length() > 10:
		return
	_bus_timetable_minute = minute
	_bus_timetable_delayed = delayed
	for stop_i in _bus_timetable_labels.size():
		var lines: Array[String] = ["🚌 時刻表 %s" % BUS_DESTS[stop_i]]
		if delayed[stop_i] == "6":
			lines.append("🚒 ただいまの時間は消防車が")
			lines.append("火を消しています")
		elif delayed[stop_i] == "5":
			lines.append("⚠️ この先は火事です。")
			lines.append("折り返しをします")
		elif delayed[stop_i] == "4":
			lines.append("⚠️ バスの運転が再開されました。")
			lines.append("遅れが発生しています")
		elif delayed[stop_i] == "3":
			lines.append("❌ 地震のため運転見合わせです")
		elif delayed[stop_i] == "2":
			lines.append("⚠️ バスが来ません。")
			lines.append("次のバス停でお待ちください")
		elif delayed[stop_i] == "1":
			lines.append("⚠️ バスの出発が遅れてます")
		var shown := 0
		var dep := 590
		while dep <= 1430 and shown < 4:
			if dep >= minute:
				var dest_i := (stop_i + 1 + int((dep - 590) / 30)) % 5
				lines.append("%d:%02d %sゆき" % [dep / 60, dep % 60,
					BUS_DESTS[dest_i]])
				shown += 1
			dep += 30
		if shown == 0:
			lines.append("本日のバスは終了")
			lines.append("あす 9:50から")
		_bus_timetable_labels[stop_i].text = "\n".join(lines)


const BUS_MAP_POINTS := [Vector2(0.25, 2.85), Vector2(-0.45, 2.4),
	Vector2(-0.65, 1.95), Vector2(-0.45, 1.5), Vector2(0.55, 1.05)]


func _bus_map_point(world: Vector3) -> Vector3:
	# world position -> a point on a bus map screen. Schematic,
	# not to scale: the five stops are spread evenly down the
	# screen (north up) and a bus dot slides along the route
	# line by how far south it is
	if world.z <= BUS_STOPS[0].z:
		return Vector3(BUS_MAP_POINTS[0].x, BUS_MAP_POINTS[0].y, 0.12)
	for i in BUS_STOPS.size() - 1:
		var z_a: float = BUS_STOPS[i].z
		var z_b: float = BUS_STOPS[i + 1].z
		if world.z <= z_b:
			var t := clampf((world.z - z_a) / maxf(z_b - z_a, 1.0),
				0.0, 1.0)
			var point: Vector2 = BUS_MAP_POINTS[i].lerp(
				BUS_MAP_POINTS[i + 1], t)
			return Vector3(point.x, point.y, 0.12)
	var last: Vector2 = BUS_MAP_POINTS[BUS_MAP_POINTS.size() - 1]
	return Vector3(last.x, last.y, 0.12)


func _update_bus_maps() -> void:
	# the red and blue dots on every bus map follow the buses
	_update_bus_hud_map()
	if _bus == null or _route_bus == null:
		return
	for markers in _bus_map_markers:
		(markers[0] as Node3D).position = \
			_bus_map_point(_bus.position) + Vector3(0, 0, 0.05)
		(markers[1] as Node3D).position = \
			_bus_map_point(_route_bus.position) + Vector3(0, 0, 0.05)


func _build_bus_map_screen(map_board: Node3D, here_i: int) -> void:
	# bus map screen: the five stops, the route between them,
	# where you are (here_i, -1 inside a bus), and where both
	# buses are right now (the dots move; see _update_bus_maps)
	_box(map_board, Vector3(2.5, 3.1, 0.12), Vector3(0, 2.0, 0),
		Color(0.1, 0.14, 0.24))
	var map_glow := _box(map_board, Vector3(2.3, 2.9, 0.05),
		Vector3(0, 2.0, 0.07), Color(0.9, 0.97, 1.0))
	map_glow.material_override = _mat(Color(0.9, 0.97, 1.0), true)
	var map_title := _sign("🗺️ バスマップ", Vector3(0, 3.28, 0.38),
		Color(0.1, 0.35, 0.8), map_board, 0.42)
	map_title.outline_modulate = Color(1, 1, 1, 0.9)
	map_title.width = 1600.0
	var map_points: Array[Vector3] = []
	for other_i in BUS_STOPS.size():
		map_points.append(_bus_map_point(BUS_STOPS[other_i]))
	for seg_i in map_points.size() - 1:
		var a := map_points[seg_i]
		var b := map_points[seg_i + 1]
		var seg := _box(map_board,
			Vector3(a.distance_to(b), 0.07, 0.03),
			(a + b) * 0.5 + Vector3(0, 0, -0.02),
			Color(0.2, 0.55, 0.95), true)
		seg.rotation.z = atan2(b.y - a.y, b.x - a.x)
	var short_names := ["ゆうえんち入口", "ゆうえんち駅",
		"ゆうえんちこうえん", "まち駅", "6かいだて駐車場"]
	for other_i in BUS_STOPS.size():
		var point := map_points[other_i]
		var here := other_i == here_i
		_sphere(map_board, 0.13 if here else 0.09,
			point, Color(0.95, 0.2, 0.2) if here
			else Color(1, 1, 1), Vector3(1, 1, 0.35))
		var label_side := 1.0 if point.x < -0.2 else -1.0
		var stop_label := _sign(short_names[other_i],
			point + Vector3(label_side * 0.55, 0, 0.26),
			Color(0.85, 0.1, 0.1) if here
			else Color(0.1, 0.25, 0.55), map_board, 0.21)
		stop_label.outline_modulate = Color(1, 1, 1, 0.95)
		stop_label.width = 1600.0
		if here:
			var here_label := _sign("📍いまここ",
				point + Vector3(-label_side * 0.48, 0.05, 0.26),
				Color(0.85, 0.1, 0.1), map_board, 0.24)
			here_label.outline_modulate = Color(1, 1, 1, 0.95)
			here_label.width = 1600.0
	var legend := _sign("赤い点=観光バス 青い点=普通バス",
		Vector3(0, 0.72, 0.38), Color(0.1, 0.25, 0.55),
		map_board, 0.24)
	legend.outline_modulate = Color(1, 1, 1, 0.95)
	legend.width = 1600.0
	var sight_dot := _sphere(map_board, 0.13,
		_bus_map_point(Vector3(48, 0, 1985)) + Vector3(0, 0, 0.05),
		Color(0.95, 0.2, 0.2), Vector3(1, 1, 0.4))
	var route_dot := _sphere(map_board, 0.13,
		_bus_map_point(Vector3(12, 0, 66)) + Vector3(0, 0, 0.05),
		Color(0.15, 0.45, 0.95), Vector3(1, 1, 0.4))
	_bus_map_markers.append([sight_dot, route_dot])

func _build_bus_stops() -> void:
	# bus stops and a rotary (roundabout) south of the entrance
	var stops := [
		[Vector3(8, 0, 66), "ゆうえんち入口"],
		[Vector3(-18, 0, 92), "ゆうえんち駅"],
		[Vector3(-30, 0, 1012), "ゆうえんちこうえん"],
		[Vector3(-18, 0, 1954), "まち駅"],
		[Vector3(40, 0, 1972), "6かいだて駐車場"],
	]
	for stop_i in stops.size():
		var stop: Array = stops[stop_i]
		var pos: Vector3 = stop[0]
		_cylinder(self, 0.07, 2.8, pos + Vector3(0, 1.4, 0),
			Color(0.35, 0.38, 0.42))
		_box(self, Vector3(1.9, 1.5, 0.12), pos + Vector3(0, 2.9, 0),
			Color(0.25, 0.55, 0.9))
		_flat_sign("🚏 バス停", pos + Vector3(0, 3.25, 0.1),
			Color(1, 1, 1), self, 0.62, 0.0)
		_flat_sign("🚏 バス停", pos + Vector3(0, 3.25, -0.1),
			Color(1, 1, 1), self, 0.62, PI)
		_flat_sign(stop[1], pos + Vector3(0, 2.58, 0.1),
			Color(1, 1, 1), self, 0.45, 0.0)
		_flat_sign(stop[1], pos + Vector3(0, 2.58, -0.1),
			Color(1, 1, 1), self, 0.45, PI)
		if stop[1] == "ゆうえんち入口":
			_sign("🚌 バス待ちの列 →", pos + Vector3(-2.2, 1.7, 1.6),
				Color(0.15, 0.45, 0.9), null, 0.65)
		# ticket machine at every bus stop
		var machine := Node3D.new()
		machine.position = pos + Vector3(1.8, 0, -1.4)
		add_child(machine)
		_box(machine, Vector3(0.85, 1.55, 0.55), Vector3(0, 0.78, 0),
			Color(0.25, 0.55, 0.85))
		var screen := _box(machine, Vector3(0.6, 0.45, 0.06),
			Vector3(0, 1.18, 0.3), Color(0.75, 0.95, 1.0))
		screen.material_override = _mat(Color(0.75, 0.95, 1.0), true)
		_box(machine, Vector3(0.5, 0.08, 0.06), Vector3(0, 0.72, 0.3),
			Color(0.15, 0.2, 0.3))
		_flat_sign("🎫 切符", Vector3(0, 1.72, 0.2),
			Color(0.15, 0.45, 0.9), machine, 0.55, 0.0)
		_bus_ticket_machines.append(machine)
		# screen timetable at every bus stop
		var board := Node3D.new()
		board.position = pos + Vector3(-2.5, 0, -1.2)
		add_child(board)
		_cylinder(board, 0.06, 1.1, Vector3(0, 0.55, 0),
			Color(0.35, 0.38, 0.42))
		_box(board, Vector3(1.9, 1.5, 0.12), Vector3(0, 1.75, 0),
			Color(0.1, 0.14, 0.24))
		var glow := _box(board, Vector3(1.7, 1.3, 0.05),
			Vector3(0, 1.75, 0.07), Color(0.12, 0.3, 0.45))
		glow.material_override = _mat(Color(0.12, 0.3, 0.45), true)
		var timetable := _sign("時刻表", Vector3(0, 1.75, 0.14),
			Color(0.85, 0.97, 1.0), board, 0.34)
		timetable.outline_modulate = Color(0.05, 0.1, 0.2, 0.9)
		_bus_timetable_labels.append(timetable)
		var map_board := Node3D.new()
		map_board.position = pos + Vector3(3.1, 0, 0.9)
		add_child(map_board)
		_cylinder(map_board, 0.06, 1.0, Vector3(0, 0.5, 0),
			Color(0.35, 0.38, 0.42))
		_build_bus_map_screen(map_board, stop_i)
		# shelter bench
		_box(self, Vector3(3.2, 0.18, 1.2), pos + Vector3(0, 2.5, -1.4),
			Color(0.4, 0.6, 0.85))
		_box(self, Vector3(2.6, 0.15, 0.6), pos + Vector3(0, 0.55, -1.4),
			Color(0.65, 0.5, 0.35))
	# station-front rotaries at all three stations
	for centre in [Vector3(-28, 0, 104), Vector3(-28, 0, 1028),
			Vector3(-28, 0, 1970)]:
		for i in 24:
			var angle := TAU * float(i) / 24.0
			var seg := _box(self, Vector3(4.6, 0.09, 6.5),
				centre + Vector3(sin(angle) * 13.0, 0.045,
				cos(angle) * 13.0), Color(0.5, 0.52, 0.56))
			seg.rotation.y = angle
		_cylinder(self, 8.5, 0.35, centre + Vector3(0, 0.18, 0),
			Color(0.45, 0.75, 0.45))
		_tree(centre + Vector3(0, 0.3, 0), 1.3)
		_sign("🔄 駅前ロータリー", centre + Vector3(0, 5.2, 0),
			Color(0.3, 0.55, 0.85), null, 1.0)


func _build_bus_road_route() -> void:
	# orange bus route line on the roads, shown while driving
	# a bus: entrance -> station -> park -> town -> garage
	_bus_road_route_root = Node3D.new()
	_bus_road_route_root.visible = false
	add_child(_bus_road_route_root)
	var route_color := Color(1.0, 0.55, 0.1)
	var segments := [
		[Vector3(8, 0, 66), Vector3(0, 0, 66)],
		[Vector3(0, 0, 66), Vector3(0, 0, 1012)],
		[Vector3(0, 0, 92), Vector3(-18, 0, 92)],
		[Vector3(0, 0, 1012), Vector3(-30, 0, 1012)],
		[Vector3(0, 0, 1012), Vector3(0, 0, 1954)],
		[Vector3(0, 0, 1954), Vector3(-18, 0, 1954)],
		[Vector3(0, 0, 1954), Vector3(0, 0, 1966)],
		[Vector3(0, 0, 1966), Vector3(40, 0, 1966)],
		[Vector3(40, 0, 1966), Vector3(40, 0, 1972)],
	]
	for segment in segments:
		var a: Vector3 = segment[0]
		var b: Vector3 = segment[1]
		var length := a.distance_to(b)
		var line := _box(_bus_road_route_root,
			Vector3(0.65, 0.1, length),
			(a + b) * 0.5 + Vector3(0, 0.13, 0),
			route_color, true)
		line.rotation.y = atan2(b.x - a.x, b.z - a.z)
		_bus_road_route_segments += 1
		# chevron arrows along the route
		var arrow_count := maxi(1, int(length / 90.0))
		for arrow_i in arrow_count:
			var t := (float(arrow_i) + 0.5) / float(arrow_count)
			var centre := a.lerp(b, t) + Vector3(0, 0.16, 0)
			var heading := atan2(b.x - a.x, b.z - a.z)
			for side in [-1.0, 1.0]:
				var wing := _box(_bus_road_route_root,
					Vector3(0.45, 0.1, 2.6), centre,
					Color(1.0, 0.8, 0.2), true)
				wing.rotation.y = heading + side * 0.7
				wing.position += Vector3(
					sin(heading + side * 0.7),
					0, cos(heading + side * 0.7)) * -0.9
	for stop_i in BUS_STOPS.size():
		_sign("🚌 バスルート", BUS_STOPS[stop_i] + Vector3(0, 4.6, 0),
			Color(0.95, 0.45, 0.05), _bus_road_route_root, 0.75)


func _build_underground_bus_parking() -> void:
	# underground bus parking beside the park entrance
	var base := Vector3(34, -8, 58)
	_solid_box(base + Vector3(0, -0.25, 0), Vector3(30, 0.5, 24),
		Color(0.55, 0.57, 0.62))
	_box(self, Vector3(30, 0.5, 24), base + Vector3(0, 6.2, 0),
		Color(0.65, 0.67, 0.72))
	for cx in [-13.0, -6.5, 0.0, 6.5, 13.0]:
		for cz in [-10.0, 10.0]:
			_box(self, Vector3(0.8, 6.2, 0.8),
				base + Vector3(cx, 3.1, cz), Color(0.6, 0.62, 0.66))
	for i in 3:
		var parked := _make_simple_car(Color(0.25, 0.55, 0.9))
		parked.scale = Vector3(1.3, 1.8, 2.2)
		parked.position = base + Vector3(-9.0 + float(i) * 9.0, 0, -4)
		_sign("観光バス", base + Vector3(-9.0 + float(i) * 9.0, 3.6, 1),
			Color(0.3, 0.55, 0.9), null, 0.7)
	# ordinary cars park here too
	for i in 4:
		var parked_car := _make_simple_car(
			[Color(0.85, 0.4, 0.35), Color(0.45, 0.75, 0.5),
			Color(0.95, 0.8, 0.35), Color(0.7, 0.5, 0.9)][i])
		parked_car.position = base + Vector3(
			-11.0 + float(i) * 7.0, 0, 6)
	_sign("🚗 車も止められます", base + Vector3(0, 4.6, 10),
		Color(0.3, 0.55, 0.85), null, 0.9)
	for lamp_x in [-10.0, 0.0, 10.0]:
		_sphere(self, 0.35, base + Vector3(lamp_x, 5.7, 0),
			Color(1.0, 0.95, 0.75), Vector3.ONE, true)
	# ramp down from beside the entrance
	var ramp := _solid_box(Vector3(18, -4, 58), Vector3(14, 0.5, 7),
		Color(0.52, 0.54, 0.6))
	ramp.rotation.z = atan2(8.0, 14.0)
	# big visible entrance portal beside the park entrance
	for pz in [53.5, 62.5]:
		_box(self, Vector3(0.8, 5.2, 0.8), Vector3(11, 2.6, pz),
			Color(0.25, 0.5, 0.9))
	_box(self, Vector3(0.8, 1.1, 10.0), Vector3(11, 5.4, 58),
		Color(0.25, 0.5, 0.9))
	_sign("🚌 地下駐車場 入口", Vector3(11, 5.4, 58),
		Color(1, 1, 1), null, 1.2)
	_sign("⬇ E/Yで地下へ", Vector3(11, 4.2, 58),
		Color(0.95, 0.75, 0.25), null, 0.9)
	_box(self, Vector3(10, 0.12, 8), Vector3(13, 0.08, 58),
		Color(0.35, 0.37, 0.42))


func _update_underground(delta: float) -> void:
	# a visitor car drives down, parks, and its people get out and
	# walk up toward the entrance; then it repeats
	_underground_t += delta
	if _underground_car == null:
		_underground_car = _make_simple_car(Color(0.9, 0.55, 0.3))
		for i in 2:
			var parts := _build_character(self,
				Color(0.5, 0.7, 0.9) if i == 0 else Color(0.95, 0.6, 0.7),
				Color(0.35, 0.35, 0.5), i == 0)
			var person: Node3D = parts["root"]
			person.visible = false
			_underground_people.append(person)
	var t := fmod(_underground_t, 36.0)
	if t < 8.0:
		# drive down the ramp
		var k := t / 8.0
		_underground_car.position = Vector3(
			lerpf(10.0, 34.0, k), lerpf(0.0, -8.0, k), 58)
		_underground_car.rotation.y = PI / 2.0
		for person in _underground_people:
			person.visible = false
	elif t < 20.0:
		_underground_car.position = Vector3(34, -8, 58)
		# people get out and walk toward the ramp
		var k2 := (t - 8.0) / 12.0
		for i in _underground_people.size():
			var person := _underground_people[i]
			person.visible = true
			person.position = Vector3(
				lerpf(36.5, 14.0, k2), lerpf(-8.0, 0.0, k2),
				56.0 + float(i) * 2.0)
			person.rotation.y = -PI / 2.0
	else:
		for person in _underground_people:
			person.visible = false
		_underground_car.position = Vector3(34, -8, 58)


func _build_parking_ramps() -> void:
	# car and bus ramps at every parking lot
	var lots := [
		[Vector3(30, 0, 84), "お客さん用駐車場"],
		[Vector3(-22, 0, 72), "バイク置き場"],
		[Vector3(30, 0, 1968), "6かいだて駐車場"],
	]
	for lot in lots:
		var base: Vector3 = lot[0]
		for i in 2:
			var ramp := _solid_box(
				base + Vector3(-6.0 + float(i) * 12.0, 1.6, 10),
				Vector3(7, 0.5, 16), Color(0.52, 0.55, 0.6))
			ramp.rotation.x = atan2(3.2, 16.0)
			_sign("🚗 車用坂道" if i == 0 else "🚌 バス用坂道",
				base + Vector3(-6.0 + float(i) * 12.0, 4.6, 16),
				Color(0.3, 0.55, 0.85), null, 0.85)


func _build_front_parking() -> void:
	# parking lot right in front of the park entrance
	_box(self, Vector3(34, 0.09, 14), Vector3(-24, 0.045, 76),
		Color(0.5, 0.52, 0.56))
	for i in 6:
		_box(self, Vector3(0.25, 0.11, 6),
			Vector3(-38.0 + float(i) * 5.6, 0.06, 73),
			Color(0.98, 0.98, 0.95))
		if i < 5:
			var parked := _make_simple_car(
				[Color(0.85, 0.4, 0.35), Color(0.35, 0.55, 0.85),
				Color(0.45, 0.75, 0.5), Color(0.95, 0.8, 0.35),
				Color(0.7, 0.5, 0.9)][i])
			parked.position = Vector3(-35.2 + float(i) * 5.6, 0, 73)
			parked.rotation.y = PI
	_sign("🅿️ 入口前駐車場", Vector3(-24, 4.2, 76),
		Color(0.25, 0.5, 0.9), null, 1.1)


func _build_runway(center: Vector3, label: String) -> void:
	# a north-south runway with markings, orange edge lights and a terminal
	_box(self, Vector3(15, 0.1, 175), center + Vector3(0, 0.05, 0),
		Color(0.32, 0.34, 0.38))
	for dash_z in range(-80, 84, 16):
		_box(self, Vector3(0.5, 0.12, 7),
			center + Vector3(0, 0.07, dash_z), Color(0.98, 0.98, 0.95))
	for light_z in range(-84, 88, 14):
		for light_x in [-8.2, 8.2]:
			_sphere(self, 0.22, center + Vector3(light_x, 0.3, light_z),
				Color(1.0, 0.5, 0.05), Vector3.ONE, true)
	# terminal building and control tower beside the runway
	var terminal := center + Vector3(-20, 0, 20)
	_solid_box(terminal + Vector3(0, 3, 0), Vector3(16, 6, 10),
		Color(0.92, 0.94, 0.97))
	_box(self, Vector3(17, 0.5, 11), terminal + Vector3(0, 6.25, 0),
		Color(0.15, 0.55, 0.9))
	_box(self, Vector3(14, 2.2, 0.15), terminal + Vector3(0, 3.6, 5.05),
		Color(0.35, 0.55, 0.68, 0.35))
	_sign(label, terminal + Vector3(0, 8.2, 0), Color(0.1, 0.4, 0.85),
		null, 1.3)
	_cylinder(self, 1.1, 13, terminal + Vector3(-11, 6.5, -2),
		Color(0.85, 0.87, 0.9))
	_cylinder(self, 2.2, 2.2, terminal + Vector3(-11, 14, -2),
		Color(0.35, 0.55, 0.68, 0.45))
	_box(self, Vector3(5, 0.4, 5), terminal + Vector3(-11, 15.3, -2),
		Color(0.15, 0.55, 0.9))
	# windsock
	_cylinder(self, 0.07, 5, center + Vector3(-11, 2.5, -60),
		Color(0.4, 0.42, 0.46))
	var sock := _cylinder(self, 0.45, 2.2, center + Vector3(-9.8, 4.8, -60),
		Color(1.0, 0.5, 0.05), 0.15)
	sock.rotation.z = PI / 2.0


func _build_shinkansen() -> void:
	# 🚄 新幹線: dedicated elevated track east of the main line,
	# ゆうえんち駅 (z=80) to まち駅 (z=1946), fast and sleek
	var x := 26.0
	_box(self, Vector3(3.4, 0.5, 1900), Vector3(x, 6.0, 1013),
		Color(0.72, 0.74, 0.78))
	for rail_x in [x - 0.75, x + 0.75]:
		_box(self, Vector3(0.14, 0.14, 1900), Vector3(rail_x, 6.32, 1013),
			Color(0.45, 0.47, 0.5))
	var pz := 110.0
	while pz < 1940.0:
		_box(self, Vector3(1.2, 6.0, 1.2), Vector3(x, 3.0, pz),
			Color(0.78, 0.8, 0.84))
		pz += 92.0
	for end_z in [80.0, 1946.0]:
		# the platform itself is solid, so the player can stand
		# and walk on it (top at y=6.9, like the other stations)
		_solid_box(Vector3(x + 4.2, 6.7, end_z), Vector3(5.0, 0.4, 62),
			Color(0.85, 0.86, 0.88))
		_box(self, Vector3(0.5, 0.06, 62), Vector3(x + 2.4, 6.93, end_z),
			Color(0.98, 0.85, 0.3))  # yellow safety line
		# Safety fences all around the raised platform. The track side
		# has full-height platform screen doors, so nobody can fall
		# onto the track; the east side and both ends are fenced too.
		# The only opening is where the escalator and stairs arrive.
		var glass := Color(0.62, 0.82, 0.95, 0.42)
		var rail_blue := Color(0.1, 0.42, 0.85)
		# platform screen doors on the track side: one sliding
		# double door in front of each car, fixed glass between
		var door_x := x + 1.95
		var seg_start := -31.0
		for car_i in 6:
			var door_z := -22.5 + float(car_i) * 9.0
			var seg_len: float = (door_z - 1.15) - seg_start
			if seg_len > 0.05:
				_solid_box(Vector3(door_x, 7.95,
					end_z + seg_start + seg_len / 2.0),
					Vector3(0.16, 2.1, seg_len), glass)
			seg_start = door_z + 1.15
			var leaves: Array = []
			for leaf_side in [-1.0, 1.0]:
				var leaf := _solid_box(Vector3(door_x, 7.92,
					end_z + door_z + leaf_side * 0.57),
					Vector3(0.14, 2.04, 1.14),
					Color(0.75, 0.9, 0.98, 0.55))
				_box(leaf, Vector3(0.2, 0.22, 1.14),
					Vector3(0, 0.95, 0), rail_blue)
				_box(leaf, Vector3(0.2, 0.22, 1.14),
					Vector3(0, -0.95, 0), rail_blue)
				_box(leaf, Vector3(0.2, 2.04, 0.14),
					Vector3(0, 0, -leaf_side * 0.5), rail_blue)
				_box(leaf, Vector3(0.2, 0.3, 1.14),
					Vector3(0, 0.1, 0), Color(0.98, 0.85, 0.3))
				leaves.append(leaf)
			_shinkansen_doors.append({"end_z": end_z,
				"z": end_z + door_z, "leaves": leaves})
			_sign("%d号車" % (car_i + 1),
				Vector3(door_x + 0.35, 9.45, end_z + door_z),
				rail_blue, null, 0.55)
		var tail_len: float = 31.0 - seg_start
		if tail_len > 0.05:
			_solid_box(Vector3(door_x, 7.95,
				end_z + seg_start + tail_len / 2.0),
				Vector3(0.16, 2.1, tail_len), glass)
		_sign("🚪 ホームドア", Vector3(door_x + 0.35, 9.45, end_z + 28.5),
			rail_blue, null, 0.6)
		for fence_x in [x + 1.95, x + 6.55]:
			if fence_x > x + 3.0:
				_shinkansen_safety_panels.append(_solid_box(
					Vector3(fence_x, 7.95, end_z),
					Vector3(0.16, 2.1, 62), glass))
			_box(self, Vector3(0.24, 0.18, 62), Vector3(fence_x, 9.05, end_z),
				rail_blue)
			_box(self, Vector3(0.2, 0.16, 62), Vector3(fence_x, 8.0, end_z),
				Color(0.98, 0.85, 0.3))
			_box(self, Vector3(0.22, 0.16, 62), Vector3(fence_x, 6.98, end_z),
				rail_blue)
			for post_z in range(-31, 32, 6):
				_box(self, Vector3(0.24, 2.2, 0.24),
					Vector3(fence_x, 8.0, end_z + float(post_z)), rail_blue)
		# north end fence, plus the two south-end pieces beside the
		# escalator/stair opening
		_shinkansen_safety_panels.append(_solid_box(
			Vector3(x + 4.2, 7.95, end_z - 30.85), Vector3(5.0, 2.1, 0.16), glass))
		_box(self, Vector3(5.0, 0.18, 0.24), Vector3(x + 4.2, 9.05, end_z - 30.85),
			rail_blue)
		_shinkansen_safety_panels.append(_solid_box(
			Vector3(x + 2.15, 7.95, end_z + 30.85), Vector3(0.9, 2.1, 0.16), glass))
		_shinkansen_safety_panels.append(_solid_box(
			Vector3(x + 6.35, 7.95, end_z + 30.85), Vector3(0.7, 2.1, 0.16), glass))
		_sign("⚠️ 黄色い線の内側で待ってね", Vector3(x + 4.2, 9.35, end_z + 18.0),
			Color(0.85, 0.25, 0.15), null, 0.62)
		for ppz in range(-27, 28, 9):
			_cylinder(self, 0.38, 6.5, Vector3(x + 4.2, 3.25, end_z + ppz),
				Color(0.72, 0.72, 0.7))
		# roof on pillars over the east side of the platform
		for rpz in range(-18, 19, 9):
			_cylinder(self, 0.14, 3.6, Vector3(x + 6.2, 8.7, end_z + rpz),
				Color(0.4, 0.45, 0.55))
		_box(self, Vector3(4.6, 0.25, 40), Vector3(x + 4.6, 10.6, end_z),
			Color(0.12, 0.45, 0.9))
		_box(self, Vector3(4.8, 0.18, 40.2), Vector3(x + 4.6, 10.82, end_z),
			Color(0.98, 0.96, 0.92))
		for bz in [-14.0, 0.0, 14.0]:
			_bench(Vector3(x + 5.6, 6.9, end_z + bz), PI / 2.0)
		_sign("🚄 新幹線のりば", Vector3(x + 4.2, 11.7, end_z),
			Color(0.1, 0.4, 0.85), null, 1.0)
		_sign("🚄 新幹線 E/Yで乗る", Vector3(x + 4.2, 9.9, end_z - 24.0),
			Color(0.1, 0.4, 0.85), null, 0.8)
		# escalator and stairs from the ground at the south end
		# of the platform, so the player can walk up onto it
		_build_escalator_stairs("z", x + 4.2, end_z + 42.4, end_z + 31.0)
		# solid side rails along the whole escalator/stair slope:
		# outside both lanes and between them, so there is no gap
		# to fall through on the way up or down
		for slope_rail_x in [x + 2.55, x + 4.1, x + 6.05]:
			var slope_panel := _solid_box(
				Vector3(slope_rail_x, 4.5, end_z + 36.7),
				Vector3(0.12, 2.0, 13.8), Color(0.62, 0.82, 0.95, 0.35))
			slope_panel.rotation.x = atan2(6.9, 11.4)
			_shinkansen_safety_panels.append(slope_panel)
			var handrail := _box(self, Vector3(0.18, 0.16, 13.8),
				Vector3(slope_rail_x, 5.55, end_z + 36.7), rail_blue)
			handrail.rotation.x = atan2(6.9, 11.4)
		_sign("🚄 新幹線のりば ↑", Vector3(x + 4.2, 3.6, end_z + 45.5),
			Color(0.1, 0.4, 0.85), null, 0.9)
	_shinkansen = Node3D.new()
	_shinkansen.position = Vector3(x, 6.4, 80)
	add_child(_shinkansen)
	for car_i in 6:
		var car := Node3D.new()
		car.position = Vector3(0, 0, -22.5 + float(car_i) * 9.0)
		_shinkansen.add_child(car)
		_box(car, Vector3(2.9, 2.2, 8.7), Vector3(0, 1.55, 0),
			Color(0.97, 0.98, 1.0))
		_box(car, Vector3(2.95, 0.55, 8.7), Vector3(0, 0.95, 0),
			Color(0.12, 0.45, 0.9))
		_box(car, Vector3(2.95, 0.6, 8.7), Vector3(0, 2.05, 0),
			Color(0.16, 0.28, 0.42))
		_box(car, Vector3(2.5, 0.35, 8.7), Vector3(0, 2.82, 0),
			Color(0.9, 0.92, 0.95))
		for wheel_z in [-3.2, 3.2]:
			_box(car, Vector3(2.2, 0.7, 1.6), Vector3(0, 0.35, wheel_z),
				Color(0.2, 0.22, 0.26))
	for nose_z in [-29.5, 29.5]:
		var nose := _sphere(_shinkansen, 1.45, Vector3(0, 1.45, nose_z),
			Color(0.97, 0.98, 1.0))
		nose.scale = Vector3(1.0, 0.82, 2.6)
		var stripe := _sphere(_shinkansen, 1.47, Vector3(0, 0.95, nose_z),
			Color(0.12, 0.45, 0.9))
		stripe.scale = Vector3(1.0, 0.3, 2.6)
	_sign("🚄 新幹線", Vector3(0, 4.3, 0), Color(0.1, 0.4, 0.85),
		_shinkansen, 0.9)


func _shinkansen_end_z() -> float:
	return 1946.0 if _shinkansen_at_town else 80.0


func _try_board_shinkansen() -> bool:
	if _shinkansen == null or _shinkansen_dwell <= 0.0 \
			or _state != "play" or _vehicle_kind != "":
		return false
	# boarding is only from inside the fenced platform itself,
	# never from the ground or the track beside it
	var p := _player.global_position
	var end_z := _shinkansen_end_z()
	if p.y < 6.2 or p.x < 27.7 or p.x > 32.7 \
			or absf(p.z - end_z) > 31.0:
		return false
	_shinkansen_riding = true
	_state = "shinkansen"
	_shinkansen_dwell = minf(_shinkansen_dwell, 2.0)
	_show_prompt("🚄 新幹線に乗りました。まもなく出発します", 4.0)
	_play_sfx("chime", -6.0)
	return true


func _update_shinkansen_doors(delta: float) -> void:
	# platform doors open while the train is stopped at that
	# station, and close again before it departs
	for end_z in [80.0, 1946.0]:
		var want_open := _shinkansen != null \
			and absf(_shinkansen.position.z - end_z) < 1.0 \
			and _shinkansen_dwell > 2.2
		var t: float = move_toward(
			float(_shinkansen_door_open[end_z]),
			1.0 if want_open else 0.0, delta * 0.9)
		_shinkansen_door_open[end_z] = t
	for door in _shinkansen_doors:
		var open_t: float = float(
			_shinkansen_door_open[float(door["end_z"])])
		for leaf_i in 2:
			var leaf_side := -1.0 if leaf_i == 0 else 1.0
			(door["leaves"][leaf_i] as Node3D).position.z = \
				float(door["z"]) + leaf_side * (0.57 + open_t * 1.05)


func _update_shinkansen(delta: float) -> void:
	if _shinkansen == null:
		return
	_update_shinkansen_doors(delta)
	if _quake_stage == "shaking":
		return
	if _shinkansen_dwell > 0.0:
		_shinkansen_dwell -= delta
		if _shinkansen_dwell <= 0.0:
			_shinkansen_t = 0.0
			if _shinkansen_riding:
				_show_prompt("🚄 新幹線、出発！ %sへ" % (
					"ゆうえんち駅" if _shinkansen_at_town else "まち駅"), 4.0)
	else:
		_shinkansen_t += delta / 28.0
		var t := clampf(_shinkansen_t, 0.0, 1.0)
		var eased := t * t * (3.0 - 2.0 * t)
		var from_z := _shinkansen_end_z()
		var to_z := 80.0 if _shinkansen_at_town else 1946.0
		_shinkansen.position.z = lerpf(from_z, to_z, eased)
		if t >= 1.0:
			_shinkansen_at_town = not _shinkansen_at_town
			_shinkansen_dwell = 12.0
			if _shinkansen_riding:
				_shinkansen_riding = false
				_state = "play"
				_player.global_position = Vector3(31, 7.1,
					_shinkansen_end_z())
				_cam_snap = true
				_show_prompt("🚄 %sに着きました" % (
					"まち駅" if _shinkansen_at_town else "ゆうえんち駅"), 4.0)
	if _shinkansen_riding:
		_player.global_position = _shinkansen.position + Vector3(0, 1.1, 0)
		if not _kenta.is_empty():
			(_kenta["root"] as Node3D).position = \
				_shinkansen.position + Vector3(0.8, 1.0, -2.0)
		for fi in _friends.size():
			(_friends[fi]["root"] as Node3D).position = \
				_shinkansen.position + Vector3(-0.8 + float(fi) * 1.6, 1.0, 2.0)


func _build_airports_and_north_park() -> void:
	# ゆうえんち空港 east of the park, 北遊園地空港 and 北遊園地 north
	_build_runway(Vector3(95, 0, 15), "✈️ ゆうえんち空港")
	_build_runway(Vector3(70, 0, -300), "✈️ 北遊園地空港")
	# path from the entrance parking area to the airport terminal
	_box(self, Vector3(34, 0.08, 5), Vector3(62, 0.04, 70),
		Color(0.92, 0.82, 0.62))
	_sign("✈️ 空港・北遊園地ゆき飛行機 →", Vector3(48, 3.4, 70),
		Color(0.1, 0.4, 0.85), null, 0.9)
	# the plane: white and blue, orange wing-tip lights
	_plane = Node3D.new()
	_plane.position = Vector3(95, 1.35, 55)
	_plane.rotation.y = PI  # nose pointing north, toward 北遊園地
	add_child(_plane)
	var body := _cylinder(_plane, 1.15, 11.5, Vector3(0, 0.55, 0),
		Color(0.96, 0.97, 0.98))
	body.rotation.x = PI / 2.0
	_sphere(_plane, 1.15, Vector3(0, 0.55, 5.6), Color(0.96, 0.97, 0.98),
		Vector3(1, 1, 1.35))
	_sphere(_plane, 0.95, Vector3(0, 0.85, 5.35),
		Color(0.12, 0.2, 0.3, 0.55), Vector3(0.92, 0.62, 0.8))
	_box(_plane, Vector3(2.34, 0.42, 9.5), Vector3(0, 0.18, -0.3),
		Color(0.12, 0.5, 0.92))
	for win_z in range(-4, 5):
		for win_x in [-1.16, 1.16]:
			_sphere(_plane, 0.21, Vector3(win_x, 0.95, win_z * 1.05),
				Color(0.2, 0.4, 0.55, 0.6), Vector3(0.35, 1, 1))
	var wing := _box(_plane, Vector3(12.5, 0.18, 2.1), Vector3(0, 0.05, 0.4),
		Color(0.88, 0.9, 0.93))
	wing.rotation.y = 0.06
	for tip_x in [-6.25, 6.25]:
		_sphere(_plane, 0.26, Vector3(tip_x, 0.25, 0.4),
			Color(1.0, 0.5, 0.05), Vector3.ONE, true)
	for engine_x in [-3.4, 3.4]:
		var engine := _cylinder(_plane, 0.55, 2.0,
			Vector3(engine_x, -0.45, 0.9), Color(0.2, 0.45, 0.85))
		engine.rotation.x = PI / 2.0
		_sphere(_plane, 0.42, Vector3(engine_x, -0.45, 1.92),
			Color(0.08, 0.09, 0.12), Vector3(1, 1, 0.35))
	_box(_plane, Vector3(0.18, 2.5, 1.7), Vector3(0, 1.95, -5.4),
		Color(0.12, 0.5, 0.92))
	_box(_plane, Vector3(4.6, 0.15, 1.25), Vector3(0, 0.95, -5.55),
		Color(0.88, 0.9, 0.93))
	for wheel_pos in [Vector3(0, -0.95, 4.4), Vector3(-1.15, -0.95, -0.3),
			Vector3(1.15, -0.95, -0.3)]:
		var wheel := _cylinder(_plane, 0.42, 0.3, wheel_pos,
			Color(0.1, 0.11, 0.14))
		wheel.rotation.z = PI / 2.0
	_sign("✈️ ゆうえんち号", Vector3(0, 3.1, 0), Color(0.1, 0.4, 0.85),
		_plane, 0.8)
	_build_north_park()


func _build_north_park() -> void:
	# 北遊園地: a small northern amusement park east of its airport
	var base := Vector3(145, 0, -300)
	_box(self, Vector3(95, 0.09, 95), base + Vector3(0, 0.045, 0),
		Color(0.45, 0.74, 0.45))
	_box(self, Vector3(90, 0.1, 7), base + Vector3(0, 0.06, 0),
		Color(0.92, 0.82, 0.62))
	_box(self, Vector3(7, 0.1, 90), base + Vector3(0, 0.06, 0),
		Color(0.92, 0.82, 0.62))
	# entrance arch on the west side, facing the airport
	for arch_x in [-3.5, 3.5]:
		_cylinder(self, 0.45, 8, base + Vector3(-46, 4, arch_x),
			Color(0.9, 0.35, 0.35))
	_box(self, Vector3(1, 1.4, 10), base + Vector3(-46, 8.4, 0),
		Color(0.98, 0.78, 0.12))
	_sign("🎡 北遊園地", base + Vector3(-46, 11, 0), Color(0.85, 0.3, 0.25),
		null, 1.7)
	# ferris wheel
	var ferris_base := base + Vector3(22, 0, -24)
	for leg_x in [-4.5, 4.5]:
		var leg := _cylinder(self, 0.35, 15, ferris_base + Vector3(leg_x, 7, 0),
			Color(0.4, 0.45, 0.55))
		leg.rotation.z = signf(leg_x) * 0.3
	_north_ferris = Node3D.new()
	_north_ferris.position = ferris_base + Vector3(0, 14, 0)
	add_child(_north_ferris)
	for spoke_i in 12:
		var angle := float(spoke_i) / 12.0 * TAU
		var gondola_pos := Vector3(cos(angle), sin(angle), 0) * 11.0
		var spoke := _box(_north_ferris, Vector3(0.22, 11, 0.22),
			gondola_pos * 0.5, Color(0.75, 0.78, 0.84))
		spoke.rotation.z = angle - PI / 2.0
		_box(_north_ferris, Vector3(2.2, 2.0, 2.2), gondola_pos,
			[Color(0.95, 0.5, 0.5), Color(0.5, 0.75, 0.95),
			Color(0.98, 0.82, 0.4), Color(0.55, 0.85, 0.6)][spoke_i % 4])
	_sign("北の大観覧車", ferris_base + Vector3(0, 28.5, 0),
		Color(0.85, 0.35, 0.3), null, 1.1)
	# carousel
	var carousel_base := base + Vector3(-22, 0, 22)
	_cylinder(self, 7.5, 0.5, carousel_base + Vector3(0, 0.25, 0),
		Color(0.85, 0.6, 0.75))
	_cylinder(self, 0.5, 6.5, carousel_base + Vector3(0, 3.25, 0),
		Color(0.98, 0.82, 0.4))
	var carousel_roof := _cylinder(self, 8.2, 2.2,
		carousel_base + Vector3(0, 7.4, 0), Color(0.9, 0.35, 0.45), 0.6)
	_north_carousel = Node3D.new()
	_north_carousel.position = carousel_base
	add_child(_north_carousel)
	for horse_i in 8:
		var angle := float(horse_i) / 8.0 * TAU
		var horse_pos := Vector3(cos(angle), 0, sin(angle)) * 5.6
		_cylinder(_north_carousel, 0.07, 5.6, horse_pos + Vector3(0, 3.1, 0),
			Color(0.8, 0.82, 0.86))
		_box(_north_carousel, Vector3(1.7, 0.85, 0.65),
			horse_pos + Vector3(0, 1.7, 0),
			[Color(0.98, 0.95, 0.9), Color(0.6, 0.8, 0.98),
			Color(0.98, 0.75, 0.8), Color(0.7, 0.92, 0.7)][horse_i % 4])
	_sign("北のメリーゴーラウンド", carousel_base + Vector3(0, 10, 0),
		Color(0.85, 0.35, 0.55), null, 1.0)
	# a little roller coaster hill and loop of track
	var coaster_base := base + Vector3(20, 0, 26)
	for hill_i in 25:
		var hill_t := float(hill_i) / 24.0
		var hill_x := lerpf(-24.0, 24.0, hill_t)
		var hill_y := 2.0 + sin(hill_t * PI * 3.0) * 2.2 + sin(hill_t * PI) * 5.0
		_box(self, Vector3(2.3, 0.35, 0.8), coaster_base + Vector3(hill_x, hill_y, 0),
			Color(0.55, 0.35, 0.9))
		if hill_i % 3 == 0:
			_cylinder(self, 0.22, hill_y,
				coaster_base + Vector3(hill_x, hill_y * 0.5, 0),
				Color(0.5, 0.52, 0.58))
	_box(self, Vector3(3.2, 1.1, 1.6), coaster_base + Vector3(-14, 6.4, 0),
		Color(0.95, 0.45, 0.3))
	_sign("北のジェットコースター", coaster_base + Vector3(0, 13, 0),
		Color(0.5, 0.3, 0.85), null, 1.0)
	# fountain, trees, benches and lamps
	_cylinder(self, 5.5, 0.9, base + Vector3(0, 0.45, 0),
		Color(0.75, 0.8, 0.86))
	_cylinder(self, 4.8, 0.25, base + Vector3(0, 0.95, 0),
		Color(0.45, 0.75, 0.98))
	_cylinder(self, 0.35, 3.2, base + Vector3(0, 2.2, 0),
		Color(0.75, 0.8, 0.86))
	_sphere(self, 1.1, base + Vector3(0, 4.1, 0), Color(0.6, 0.85, 1.0),
		Vector3(1, 0.55, 1))
	for tree_pos in [Vector3(-38, 0, -38), Vector3(-38, 0, 38),
			Vector3(40, 0, -40), Vector3(42, 0, 8), Vector3(-8, 0, -40),
			Vector3(8, 0, 40), Vector3(-40, 0, -8)]:
		_tree(base + tree_pos, 1.25)
	for bench_pos in [Vector3(-9, 0, 5), Vector3(9, 0, -5),
			Vector3(-30, 0, -14), Vector3(30, 0, 14)]:
		_bench(base + bench_pos, randf() * TAU)
	for lamp_pos in [Vector3(-14, 0, -14), Vector3(14, 0, 14),
			Vector3(-14, 0, 14), Vector3(14, 0, -14)]:
		_lamp(base + lamp_pos)


func _flight_path(to_north: bool) -> Array:
	if to_north:
		return [Vector3(95, 1.35, 55), Vector3(95, 1.35, -25),
			Vector3(95, 22, -115), Vector3(86, 52, -205),
			Vector3(72, 30, -285), Vector3(70, 1.35, -352),
			Vector3(70, 1.35, -368)]
	return [Vector3(70, 1.35, -368), Vector3(82, 1.35, -352),
		Vector3(82, 1.35, -320), Vector3(78, 20, -250),
		Vector3(88, 52, -150), Vector3(95, 28, -55),
		Vector3(95, 1.35, 28), Vector3(95, 1.35, 55)]


func _start_flight() -> bool:
	if _plane == null or _state != "play" or _vehicle_kind != "" \
			or _flight_t >= 0.0:
		return false
	if _player.global_position.distance_to(_plane.position) > 9.0:
		return false
	_flight_to_north = not _plane_at_north
	_flight_t = 0.0
	_state = "flight"
	_horiz = Vector3.ZERO
	_vy = 0.0
	_show_prompt("✈️ 北遊園地ゆき飛行機が出発します。シートベルトをどうぞ" \
		if _flight_to_north else
		"✈️ ゆうえんちゆき飛行機が出発します。シートベルトをどうぞ", 5.0)
	_play_sfx("depart", -6.0)
	return true


func _update_flight(delta: float) -> void:
	if _flight_t < 0.0:
		return
	_flight_t += delta / 26.0
	var path := _flight_path(_flight_to_north)
	var t := clampf(_flight_t, 0.0, 1.0)
	var smooth := t * t * (3.0 - 2.0 * t)
	var scaled := smooth * float(path.size() - 1)
	var seg := mini(int(scaled), path.size() - 2)
	var seg_t := scaled - float(seg)
	var pos: Vector3 = (path[seg] as Vector3).lerp(path[seg + 1], seg_t)
	var ahead: Vector3 = (path[seg] as Vector3).lerp(
		path[seg + 1], minf(seg_t + 0.08, 1.0))
	_plane.position = pos
	var dir := ahead - pos
	if dir.length() > 0.01:
		_plane.rotation.y = atan2(dir.x, dir.z)
		_plane.rotation.x = clampf(-asin(clampf(
			dir.normalized().y, -1.0, 1.0)) * 0.75, -0.45, 0.45)
	# player and friends ride inside the plane
	_player.global_position = _plane.to_global(Vector3(-0.65, -0.55, 2.6))
	_visual.rotation.y = _plane.rotation.y
	if not _kenta.is_empty():
		var kenta_root := _kenta["root"] as Node3D
		kenta_root.position = _plane.to_global(Vector3(0.65, -0.55, 2.6))
		kenta_root.rotation.y = _plane.rotation.y
	for friend_i in _friends.size():
		var friend_root := _friends[friend_i]["root"] as Node3D
		friend_root.position = _plane.to_global(
			Vector3(-0.65 + float(friend_i) * 1.3, -0.55, 0.9))
		friend_root.rotation.y = _plane.rotation.y
	if _flight_t >= 1.0:
		_flight_t = -1.0
		_plane_at_north = _flight_to_north
		_state = "play"
		_plane.rotation.x = 0.0
		_player.global_position = _plane.position \
			+ _plane.transform.basis.x * 3.4 + Vector3(0, -1.15, 0)
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		_show_prompt("✈️ 北遊園地空港に着きました。東の入口から北遊園地へどうぞ" \
			if _plane_at_north else
			"✈️ ゆうえんち空港に着きました。お帰りなさい", 5.0)
		_play_sfx("chime", -8.0)


func _build_new_towns() -> void:
	# new towns about a five-minute walk away, with roads, car
	# signals and railway signals
	var towns := [
		[Vector3(300, 0, 1000), "ひがし町"],
		[Vector3(-300, 0, 1000), "にし町"],
		[Vector3(-160, 0, -400), "きた町"],
	]
	# solid ground under every town, joined to the park ground by a
	# land strip under the east-west road, so no town floats
	_solid_box(Vector3(0, -0.53, 1000), Vector3(720, 1, 40),
		Color(0.39, 0.69, 0.41))
	_town_ground_count += 1
	# land strip west to きた町, clear of the hidden interior sets
	_solid_box(Vector3(-85, -0.53, -400), Vector3(190, 1, 40),
		Color(0.39, 0.69, 0.41))
	_town_ground_count += 1
	for town in towns:
		var base: Vector3 = town[0]
		_solid_box(Vector3(base.x, -0.52, base.z), Vector3(110, 1, 110),
			Color(0.4, 0.7, 0.42))
		_town_ground_count += 1
		_box(self, Vector3(90, 0.08, 12), base + Vector3(0, 0.04, 0),
			Color(0.5, 0.52, 0.56))
		_box(self, Vector3(12, 0.08, 90), base + Vector3(0, 0.04, 0),
			Color(0.5, 0.52, 0.56))
		for dash in range(-40, 44, 8):
			_box(self, Vector3(3, 0.1, 0.3),
				base + Vector3(dash, 0.06, 0), Color(0.98, 0.98, 0.95))
			_box(self, Vector3(0.3, 0.1, 3),
				base + Vector3(0, 0.06, dash), Color(0.98, 0.98, 0.95))
		for i in 8:
			var hx := -36.0 + float(i % 4) * 24.0
			var hz := -24.0 if i < 4 else 24.0
			var hcol: Color = [Color(0.95, 0.85, 0.7),
				Color(0.8, 0.9, 0.95), Color(0.95, 0.8, 0.8),
				Color(0.85, 0.95, 0.8)][i % 4]
			_box(self, Vector3(12, 7, 10), base + Vector3(hx, 3.5, hz),
				hcol)
			var roof := _box(self, Vector3(13, 0.6, 11),
				base + Vector3(hx, 7.6, hz), Color(0.75, 0.4, 0.35))
			roof.rotation.z = 0.18
			_box(self, Vector3(2.2, 3.4, 0.3),
				base + Vector3(hx, 1.7, hz + (5.1 if hz < 0 else -5.1)),
				Color(0.45, 0.32, 0.22))
		# town name and various signs, all on poles from the ground
		_ground_sign("🏘️ " + town[1], base + Vector3(9, 0, -9),
			Color(1, 1, 1), 0.85, Color(0.3, 0.55, 0.85))
		_ground_sign("止まれ", base + Vector3(-8, 0, 8),
			Color(1, 1, 1), 0.7, Color(0.85, 0.2, 0.2))
		_ground_sign("⚠️ 横断歩道", base + Vector3(-8, 0, -8),
			Color(0.15, 0.15, 0.15), 0.62, Color(0.98, 0.8, 0.2))
		_ground_sign("徐行", base + Vector3(18, 0, 8),
			Color(0.15, 0.15, 0.15), 0.7, Color(0.98, 0.8, 0.2))
		_ground_sign("⚠️ 子ども注意", base + Vector3(-18, 0, 8),
			Color(0.15, 0.15, 0.15), 0.62, Color(0.98, 0.8, 0.2))
		_ground_sign("🅿️ 駐車場", base + Vector3(18, 0, -8),
			Color(1, 1, 1), 0.7, Color(0.2, 0.45, 0.85))
		# crosswalk stripes on all four arms of the intersection
		for stripe in range(-4, 5, 2):
			_box(self, Vector3(1, 0.1, 2.4),
				base + Vector3(stripe, 0.06, -9), Color(0.98, 0.98, 0.95))
			_box(self, Vector3(1, 0.1, 2.4),
				base + Vector3(stripe, 0.06, 9), Color(0.98, 0.98, 0.95))
			_box(self, Vector3(2.4, 0.1, 1),
				base + Vector3(-9, 0.06, stripe), Color(0.98, 0.98, 0.95))
			_box(self, Vector3(2.4, 0.1, 1),
				base + Vector3(9, 0.06, stripe), Color(0.98, 0.98, 0.95))
		_make_signal(base + Vector3(10, 0, 10), randf() * 20.0)
	# roads from the park area toward the new towns
	_box(self, Vector3(620, 0.07, 10), Vector3(0, 0.035, 1000),
		Color(0.52, 0.54, 0.58))
	_box(self, Vector3(10, 0.07, 360), Vector3(0, 0.035, -220),
		Color(0.52, 0.54, 0.58))
	_box(self, Vector3(170, 0.07, 10), Vector3(-80, 0.035, -400),
		Color(0.52, 0.54, 0.58))
	# railway signals along the line
	for sig_z in range(200, 1900, 300):
		_cylinder(self, 0.09, 4.2, Vector3(4.5, 8.1, sig_z),
			Color(0.35, 0.38, 0.42))
		_box(self, Vector3(0.5, 1.3, 0.4), Vector3(4.5, 10.6, sig_z),
			Color(0.15, 0.16, 0.2))
		_sphere(self, 0.18, Vector3(4.5, 10.95, sig_z - 0.25),
			Color(0.9, 0.2, 0.2), Vector3.ONE, true)
		_sphere(self, 0.18, Vector3(4.5, 10.3, sig_z - 0.25),
			Color(0.2, 0.9, 0.4), Vector3.ONE, true)
		_sign("鉄道信号", Vector3(4.5, 10.6, sig_z - 0.45),
			Color(0.85, 0.4, 0.3), null, 0.6)


func _build_fire_stations() -> void:
	# fire stations near the entrance front, by ゆうえんちこうえん
	# and in まち, each with a fire truck in an open garage bay
	for station in [
			[Vector3(50, 0, 100), PI, "入口前消防署"],
			[Vector3(-38, 0, 1052), PI, "こうえん消防署"],
			[Vector3(-38, 0, 1916), 0.0, "まち消防署"]]:
		_build_fire_station(station[0], station[1], station[2])


func _build_fire_station(base: Vector3, rot_y: float,
		station_name: String) -> void:
	var root := Node3D.new()
	root.position = base
	root.rotation.y = rot_y
	add_child(root)
	_fire_stations.append([root, station_name])
	var wall := Color(0.96, 0.92, 0.86)
	var red := Color(0.85, 0.22, 0.2)
	# concrete apron in front of the garage
	_solid_box(Vector3(0, 0.05, 2), Vector3(20, 0.1, 18),
		Color(0.72, 0.73, 0.75), root)
	_solid_box(Vector3(0, 0.05, -1), Vector3(16, 0.1, 10),
		Color(0.78, 0.78, 0.8), root)
	for stripe_x in [-3.5, 3.5]:
		_box(root, Vector3(5.4, 0.12, 0.5), Vector3(stripe_x, 0.07, 9.5),
			red)
	# building shell: back and side walls, front pillars and lintel
	# around two open garage bays, so the truck can be seen inside
	_solid_box(Vector3(0, 3, -6), Vector3(16, 6, 0.4), wall, root)
	for side_x in [-8.0, 8.0]:
		_solid_box(Vector3(side_x, 3, -1), Vector3(0.4, 6, 10), wall, root)
		for win_z in [-3.5, 0.5]:
			_box(root, Vector3(0.1, 1.5, 1.8),
				Vector3(side_x + signf(side_x) * 0.25, 3.8, win_z),
				Color(0.62, 0.82, 0.95), true)
	for pillar_x in [-7.0, 0.0, 7.0]:
		_solid_box(Vector3(pillar_x, 3, 4), Vector3(2, 6, 0.4), wall, root)
	_solid_box(Vector3(0, 5.1, 4), Vector3(12, 1.8, 0.4), wall, root)
	_box(root, Vector3(16.4, 0.7, 0.2), Vector3(0, 4.35, 4.25), red)
	_box(root, Vector3(17, 0.5, 11), Vector3(0, 6.25, -1),
		Color(0.62, 0.3, 0.26))
	# station sign on the front wall, name under it
	_box(root, Vector3(10, 1.3, 0.25), Vector3(0, 5.35, 4.3),
		Color(0.98, 0.98, 0.96))
	_flat_sign("🚒 消防署", Vector3(0, 5.35, 4.48), red, root, 0.95, 0.0)
	_flat_sign(station_name, Vector3(0, 4.35, 4.42),
		Color(1, 1, 1), root, 0.5, 0.0)
	# half-open shutters over both bays
	for bay_x in [-3.5, 3.5]:
		_box(root, Vector3(4.9, 1.15, 0.15), Vector3(bay_x, 3.65, 4.05),
			Color(0.78, 0.8, 0.84))
		for line_i in 3:
			_box(root, Vector3(4.9, 0.08, 0.17),
				Vector3(bay_x, 3.3 + line_i * 0.35, 4.05),
				Color(0.55, 0.57, 0.62))
	# interior: ceiling lights, lockers, hose rack, fire pole
	for light_x in [-3.5, 3.5]:
		_box(root, Vector3(2.2, 0.08, 1.0), Vector3(light_x, 5.85, -1),
			Color(1.0, 0.94, 0.75), true)
	for locker_i in 4:
		_solid_box(Vector3(4.6 + locker_i * 0.85, 1.0, -5.5),
			Vector3(0.75, 2.0, 0.5),
			Color(0.3, 0.45, 0.7) if locker_i % 2 == 0
			else Color(0.85, 0.35, 0.3), root)
	for hose_i in 3:
		var hose := _cylinder(root, 0.55, 0.3,
			Vector3(-6.5 + hose_i * 1.5, 1.6, -5.55),
			Color(0.95, 0.8, 0.35))
		hose.rotation.x = PI / 2.0
	_cylinder(root, 0.09, 5.6, Vector3(6.8, 2.8, -4.2),
		Color(0.85, 0.68, 0.3))
	# hose-drying tower beside the building, with a ladder
	_solid_box(Vector3(9.6, 6, -4), Vector3(3, 12, 3),
		Color(0.92, 0.86, 0.78), root)
	_box(root, Vector3(3.6, 0.5, 3.6), Vector3(9.6, 12.25, -4),
		Color(0.62, 0.3, 0.26))
	for win_y in [3.0, 6.0, 9.0]:
		_box(root, Vector3(1.2, 1.6, 0.1), Vector3(9.6, win_y, -2.45),
			Color(0.62, 0.82, 0.95), true)
	for rail_x in [9.15, 10.05]:
		_cylinder(root, 0.05, 11.0, Vector3(rail_x, 5.5, -2.35),
			Color(0.45, 0.48, 0.55))
	for rung_i in 16:
		_box(root, Vector3(0.9, 0.07, 0.07),
			Vector3(9.6, 0.6 + rung_i * 0.65, -2.35),
			Color(0.45, 0.48, 0.55))
	_flat_sign("ホース塔", Vector3(9.6, 10.8, -2.4), red, root, 0.5, 0.0)
	# fire truck in the left bay, facing out
	var truck := Node3D.new()
	truck.position = Vector3(-3.5, 0.1, 0)
	root.add_child(truck)
	_solid_box(Vector3(0, 0.75, 0), Vector3(2.6, 0.5, 7),
		Color(0.45, 0.12, 0.12), truck)
	_solid_box(Vector3(0, 1.95, -1.3), Vector3(2.7, 1.9, 4.4), red, truck)
	_solid_box(Vector3(0, 1.8, 2.25), Vector3(2.6, 1.7, 2.3), red, truck)
	_box(truck, Vector3(2.3, 0.85, 0.1), Vector3(0, 2.25, 3.42),
		Color(0.55, 0.78, 0.95), true)
	for side_x in [-1.36, 1.36]:
		_box(truck, Vector3(0.06, 0.45, 6.6), Vector3(side_x, 1.55, 0),
			Color(0.98, 0.98, 0.96))
		_flat_sign("消防", Vector3(side_x + signf(side_x) * 0.05, 2.2, -1.3),
			Color(1, 1, 1), truck, 0.75,
			PI / 2.0 if side_x > 0 else -PI / 2.0)
	for wheel_x in [-1.3, 1.3]:
		for wheel_z in [-2.3, 2.3]:
			var wheel := _cylinder(truck, 0.55, 0.35,
				Vector3(wheel_x, 0.55, wheel_z), Color(0.12, 0.12, 0.14))
			wheel.rotation.z = PI / 2.0
			var hub := _cylinder(truck, 0.24, 0.38,
				Vector3(wheel_x, 0.55, wheel_z), Color(0.8, 0.82, 0.85))
			hub.rotation.z = PI / 2.0
	# ladder on the truck roof
	for rail_x in [-0.5, 0.5]:
		_box(truck, Vector3(0.12, 0.12, 5.6), Vector3(rail_x, 3.1, -0.6),
			Color(0.82, 0.84, 0.88))
	for rung_i in 8:
		_box(truck, Vector3(1.1, 0.08, 0.12),
			Vector3(0, 3.1, -3.1 + rung_i * 0.72),
			Color(0.82, 0.84, 0.88))
	for lamp_x in [-0.85, 0.85]:
		_sphere(truck, 0.2, Vector3(lamp_x, 2.85, 3.3),
			Color(1.0, 0.25, 0.2), Vector3.ONE, true)
		_sphere(truck, 0.17, Vector3(lamp_x, 1.25, 3.45),
			Color(1.0, 0.95, 0.7), Vector3.ONE, true)
	# equipment in the right bay and on the apron
	for cone_pos in [Vector3(2.2, 0, 6.5), Vector3(4.8, 0, 6.5),
			Vector3(3.5, 0, 8.5)]:
		_cylinder(root, 0.32, 0.75, cone_pos + Vector3(0, 0.38, 0),
			Color(0.95, 0.5, 0.18), 0.08)
		_box(root, Vector3(0.55, 0.08, 0.55), cone_pos + Vector3(0, 0.04, 0),
			Color(0.85, 0.4, 0.15))
	var reel := _cylinder(root, 0.7, 0.45, Vector3(6.3, 0.75, 1.5),
		Color(0.95, 0.8, 0.35))
	reel.rotation.z = PI / 2.0
	_cylinder(root, 0.22, 0.85, Vector3(-7.2, 0.43, 7.5), red)
	_sphere(root, 0.28, Vector3(-7.2, 0.95, 7.5), red)
	# two firefighters on the apron
	for person_pos in [Vector3(1.8, 0, 7.8), Vector3(5.4, 0, 5.2)]:
		var parts := _build_character(root, Color(0.22, 0.3, 0.55),
			Color(0.2, 0.22, 0.35), true)
		var person: Node3D = parts["root"]
		person.position = person_pos + Vector3(0, 0.1, 0)
	# grounded sign at the apron corner
	var sign_world := base + Basis(Vector3.UP, rot_y) * Vector3(-9, 0, 8)
	_ground_sign("🚒 消防署", sign_world, red, 0.7,
		Color(0.98, 0.98, 0.96), rot_y)


func _build_model_shop() -> void:
	# 🚃 鉄道模型の店 in front of the entrance, south-east across the
	# entrance road from the visitor parking lot and west of the
	# entrance-front fire station. The shopfront faces north toward
	# the entrance; a crosswalk and forecourt lead to its door.
	var base := Vector3(18, 0, 99.5)
	var root := Node3D.new()
	root.position = base
	add_child(root)
	_model_shop = root
	var path_color := Color(0.92, 0.82, 0.62)
	_box(self, Vector3(24, 0.08, 7), Vector3(18, 0.04, 90.5), path_color)
	_box(self, Vector3(5, 0.09, 15), Vector3(18, 0.045, 84), path_color)
	for stripe_x in [15.8, 17.1, 18.4, 19.7, 21.0]:
		_box(self, Vector3(0.75, 0.1, 6.4), Vector3(stripe_x, 0.07, 84),
			Color(0.98, 0.98, 0.95))
	_ground_sign("🚃 鉄道模型の店", Vector3(27.2, 0, 90.5),
		Color(0.12, 0.38, 0.78), 0.62)
	var wall := Color(0.97, 0.94, 0.87)
	var blue := Color(0.12, 0.42, 0.82)
	var wood := Color(0.62, 0.42, 0.26)
	var glass := Color(0.62, 0.85, 0.98, 0.38)
	# floor, back and side walls
	_solid_box(Vector3(0, 0.05, 0), Vector3(15, 0.1, 12),
		Color(0.78, 0.79, 0.8), root)
	_box(root, Vector3(13.6, 0.06, 10.6), Vector3(0, 0.13, 0),
		Color(0.82, 0.68, 0.48))
	_solid_box(Vector3(0, 2.6, 5.5), Vector3(14, 5.2, 0.4), wall, root)
	for side_x in [-7.0, 7.0]:
		_solid_box(Vector3(side_x, 2.6, 0), Vector3(0.4, 5.2, 11), wall, root)
		for win_z in [-3.2, 0.0, 3.2]:
			_box(root, Vector3(0.1, 1.7, 2.0),
				Vector3(side_x + signf(side_x) * 0.24, 3.15, win_z),
				glass, true)
	# shopfront: display windows either side of a wide open doorway
	for side_x in [-4.5, 4.5]:
		_solid_box(Vector3(side_x, 0.35, -5.5), Vector3(4.2, 0.7, 0.4),
			wall, root)
		_solid_box(Vector3(side_x, 1.95, -5.5), Vector3(4.2, 2.5, 0.16),
			glass, root)
		_box(root, Vector3(4.35, 0.16, 0.24), Vector3(side_x, 3.25, -5.5), blue)
		# model trains in the window
		_box(root, Vector3(3.7, 0.16, 0.7), Vector3(side_x, 0.82, -4.85), wood)
		for i in 3:
			var wx: float = side_x - 1.15 + float(i) * 1.15
			_box(root, Vector3(0.92, 0.36, 0.42), Vector3(wx, 1.12, -4.85),
				[Color(0.92, 0.94, 0.96), Color(0.3, 0.62, 0.38),
				Color(0.9, 0.48, 0.2)][i])
			_box(root, Vector3(0.94, 0.12, 0.44), Vector3(wx, 1.02, -4.85),
				blue if i != 1 else Color(0.95, 0.55, 0.2))
	for pillar_x in [-6.8, -2.25, 2.25, 6.8]:
		_solid_box(Vector3(pillar_x, 2.6, -5.5), Vector3(0.45, 5.2, 0.45),
			wall, root)
	# sliding glass doors, held open with a 2.4 m gap to walk through
	for door_x in [-1.8, 1.8]:
		_solid_box(Vector3(door_x, 1.6, -5.5), Vector3(1.2, 3.2, 0.12),
			glass, root)
		_box(root, Vector3(0.1, 1.1, 0.08), Vector3(door_x, 1.55, -5.62), blue)
	_solid_box(Vector3(0, 4.35, -5.5), Vector3(14, 1.7, 0.4), wall, root)
	_box(root, Vector3(11.4, 1.3, 0.24), Vector3(0, 4.55, -5.78),
		Color(0.98, 0.98, 0.96))
	_flat_sign("🚃 鉄道模型の店", Vector3(0, 4.55, -5.94), blue, root, 0.92, PI)
	# striped awning over the shopfront
	for i in 14:
		var awning := _box(root, Vector3(1.0, 0.16, 1.8),
			Vector3(-6.5 + float(i), 3.42, -6.25),
			blue if i % 2 == 0 else Color(0.98, 0.98, 0.96))
		awning.rotation.x = -0.16
	# roof, with a big model train on top so it reads from the entrance
	_box(root, Vector3(15, 0.5, 12), Vector3(0, 5.45, 0), blue)
	_box(root, Vector3(4.8, 1.0, 1.25), Vector3(0, 6.25, -3.7),
		Color(0.93, 0.95, 0.97))
	_box(root, Vector3(4.85, 0.28, 1.3), Vector3(0, 6.02, -3.7), blue)
	for win_x in [-1.7, -0.6, 0.6, 1.7]:
		_box(root, Vector3(0.72, 0.42, 0.08), Vector3(win_x, 6.42, -4.36), glass, true)
	for wheel_x in [-1.65, 1.65]:
		var wheel := _cylinder(root, 0.42, 0.24, Vector3(wheel_x, 5.82, -3.7),
			Color(0.14, 0.14, 0.17))
		wheel.rotation.x = PI / 2.0
	# shelves of model trains along both side walls and the back wall
	var model_colors := [Color(0.92, 0.94, 0.96), Color(0.3, 0.62, 0.38),
		Color(0.9, 0.48, 0.2), Color(0.35, 0.55, 0.9),
		Color(0.85, 0.3, 0.3), Color(0.95, 0.78, 0.25)]
	for side_x in [-6.15, 6.15]:
		for shelf_z in [-2.6, 1.2]:
			_solid_box(Vector3(side_x, 1.25, shelf_z),
				Vector3(1.15, 2.5, 3.2), wood, root)
			for row in 3:
				var shelf_y := 0.55 + float(row) * 0.78
				_box(root, Vector3(0.14, 0.12, 3.0),
					Vector3(side_x - signf(side_x) * 0.62, shelf_y, shelf_z),
					Color(0.42, 0.28, 0.18))
				for i in 3:
					var model_z: float = shelf_z - 1.0 + float(i)
					var model_x: float = side_x - signf(side_x) * 0.68
					_box(root, Vector3(0.55, 0.36, 0.74),
						Vector3(model_x, shelf_y + 0.26, model_z),
						model_colors[(row * 3 + i
						+ (0 if side_x < 0 else 3)) % model_colors.size()])
					_box(root, Vector3(0.57, 0.11, 0.76),
						Vector3(model_x, shelf_y + 0.16, model_z), blue)
	for shelf_x in [-4.2, 0.0, 4.2]:
		_solid_box(Vector3(shelf_x, 1.4, 5.05), Vector3(3.5, 2.8, 0.7), wood, root)
		for row in 3:
			var shelf_y := 0.62 + float(row) * 0.82
			for i in 3:
				_box(root, Vector3(0.88, 0.38, 0.45),
					Vector3(shelf_x - 1.05 + float(i) * 1.05,
					shelf_y + 0.25, 4.62),
					model_colors[(row + i + int(absf(shelf_x))) % model_colors.size()])
	_flat_sign("🚄 新幹線", Vector3(-4.2, 3.55, 5.24), blue, root, 0.58, PI)
	_flat_sign("🚂 蒸気機関車", Vector3(0, 3.55, 5.24),
		Color(0.35, 0.25, 0.18), root, 0.58, PI)
	_flat_sign("🚃 通勤電車", Vector3(4.2, 3.55, 5.24),
		Color(0.2, 0.55, 0.35), root, 0.58, PI)
	_flat_sign("Nゲージ", Vector3(-5.52, 2.85, -0.7), blue, root, 0.55, PI / 2.0)
	_flat_sign("HOゲージ", Vector3(5.52, 2.85, -0.7), blue, root, 0.55, -PI / 2.0)
	# two display tables with a clear aisle between them to the counter
	for table_x in [-3.7, 3.7]:
		_solid_box(Vector3(table_x, 0.78, 0.7), Vector3(3.6, 0.22, 2.8),
			Color(0.45, 0.68, 0.42) if table_x < 0 else wood, root)
		for leg_x in [-1.55, 1.55]:
			for leg_z in [-1.15, 1.15]:
				_box(root, Vector3(0.18, 0.72, 0.18),
					Vector3(table_x + leg_x, 0.36, 0.7 + leg_z),
					Color(0.4, 0.3, 0.22))
	# oval layout track on the west table, with a train running on it
	for i in 32:
		var a := TAU * float(i) / 32.0
		var sleeper := _box(root, Vector3(0.34, 0.045, 0.13),
			Vector3(-3.7 + cos(a) * 1.45, 0.92, 0.7 + sin(a) * 0.95),
			Color(0.36, 0.28, 0.2))
		sleeper.rotation.y = -a
	_box(root, Vector3(0.9, 0.35, 0.7), Vector3(-3.7, 1.08, 0.7),
		Color(0.92, 0.85, 0.72))  # tiny station in the middle
	_box(root, Vector3(1.05, 0.14, 0.85), Vector3(-3.7, 1.32, 0.7),
		Color(0.8, 0.35, 0.3))
	_model_shop_layout_train = Node3D.new()
	root.add_child(_model_shop_layout_train)
	_box(_model_shop_layout_train, Vector3(0.38, 0.3, 1.05), Vector3.ZERO,
		Color(0.3, 0.62, 0.38))
	_box(_model_shop_layout_train, Vector3(0.4, 0.12, 1.07),
		Vector3(0, -0.08, 0), Color(0.95, 0.55, 0.2))
	_box(_model_shop_layout_train, Vector3(0.32, 0.2, 0.34),
		Vector3(0, 0.24, -0.28), Color(0.2, 0.35, 0.3))
	for wheel_z in [-0.34, 0.34]:
		var layout_wheel := _cylinder(_model_shop_layout_train, 0.11, 0.42,
			Vector3(0, -0.2, wheel_z), Color(0.14, 0.14, 0.17))
		layout_wheel.rotation.z = PI / 2.0
	# stationary models and boxes on the east table
	for i in 6:
		var mx := 2.75 + float(i % 3) * 0.95
		var mz := 0.05 + float(i / 3) * 1.25
		_box(root, Vector3(0.78, 0.36, 0.44), Vector3(mx, 1.08, mz),
			model_colors[i % model_colors.size()])
		_box(root, Vector3(0.8, 0.12, 0.46), Vector3(mx, 0.97, mz), blue)
	# counter, glass case, register and the clerk behind it
	_solid_box(Vector3(0, 0.55, 3.2), Vector3(5.2, 1.1, 1.0), wood, root)
	_box(root, Vector3(5.4, 0.16, 1.15), Vector3(0, 1.16, 3.2),
		Color(0.78, 0.6, 0.4))
	_solid_box(Vector3(-1.45, 1.48, 3.2), Vector3(2.2, 0.55, 0.75), glass, root)
	_box(root, Vector3(1.7, 0.3, 0.42), Vector3(-1.45, 1.42, 3.2),
		Color(0.92, 0.94, 0.96))
	_box(root, Vector3(1.72, 0.12, 0.44), Vector3(-1.45, 1.32, 3.2), blue)
	_box(root, Vector3(0.85, 0.62, 0.65), Vector3(1.65, 1.55, 3.25),
		Color(0.25, 0.32, 0.42))
	_box(root, Vector3(0.62, 0.36, 0.06), Vector3(1.65, 1.72, 2.9),
		Color(0.75, 0.95, 1.0), true)
	_flat_sign("E/Yで買う", Vector3(0, 1.72, 2.62),
		Color(0.85, 0.4, 0.15), root, 0.55, PI)
	var clerk_parts := _build_character(root, blue, Color(0.25, 0.3, 0.5), true)
	var clerk: Node3D = clerk_parts["root"]
	clerk.position = Vector3(0.7, 0.1, 4.25)
	clerk.rotation.y = PI
	_sign("店員さん", Vector3(0, 2.35, 0), blue, clerk, 0.62)
	_model_shop_clerk_speech = _sign("いらっしゃいませ！",
		Vector3(0, 2.9, 0), Color(0.85, 0.4, 0.2), clerk, 0.58)
	# ceiling lights so the interior reads at night too
	for light_x in [-3.5, 3.5]:
		_box(root, Vector3(2.4, 0.1, 1.0), Vector3(light_x, 5.05, 0),
			Color(1.0, 0.94, 0.75), true)
	var shop_light := OmniLight3D.new()
	shop_light.position = Vector3(0, 4.3, 0)
	shop_light.light_color = Color(1.0, 0.92, 0.76)
	shop_light.light_energy = 0.85
	shop_light.omni_range = 13.0
	shop_light.shadow_enabled = false
	root.add_child(shop_light)
	_update_model_shop(0.0)


func _update_model_shop(delta: float) -> void:
	if _model_shop_layout_train == null:
		return
	_model_shop_layout_t += delta * 0.85
	var a := _model_shop_layout_t
	_model_shop_layout_train.position = Vector3(
		-3.7 + cos(a) * 1.45, 1.13, 0.7 + sin(a) * 0.95)
	var tangent := Vector3(-sin(a) * 1.45, 0, cos(a) * 0.95)
	_model_shop_layout_train.rotation.y = atan2(tangent.x, tangent.z)


func _buy_model_train() -> bool:
	# E/Y at the counter: buy a railway model and carry it in hand
	if _state != "play" or _vehicle_kind != "" or _in_bus_kind != "":
		return false
	var p := _player.global_position
	if p.distance_to(Vector3(18, 0, 102.2)) > 2.4 or p.z > 103.0:
		return false
	var models := ["新幹線", "蒸気機関車", "通勤電車", "貨物列車"]
	var model_name: String = models[_model_train_count % models.size()]
	_model_train_count += 1
	if _player_model_train != null:
		_player_model_train.visible = true
	if _model_shop_clerk_speech != null:
		_model_shop_clerk_speech.text = "%sですね。ありがとうございます！" % model_name
	_update_items_label()
	_show_prompt("🚃 %sの鉄道模型を買いました（%d個目）" % [
		model_name, _model_train_count], 4.0)
	_play_sfx("chime", -6.0)
	return true


func _build_muse_holiday() -> void:
	# 「ミューズさんの休日」: Muse spends a day off in the park,
	# like the holiday video: allowance envelope, fire-station visit,
	# a model train, playing in the park, cake at the restaurant
	var parts := _build_character(self, Color(0.45, 0.75, 0.95),
		Color(0.3, 0.35, 0.6), true)
	_muse_holiday = parts["root"]
	_muse_holiday_umbrella = _make_umbrella(_muse_holiday,
		Color(0.95, 0.6, 0.75))
	_muse_holiday.position = Vector3(3, 0, 52)
	_sign("ミューズさん（休日中）", Vector3(0, 2.35, 0),
		Color(0.2, 0.5, 0.9), _muse_holiday, 0.75)
	_muse_speech = _sign("💌 お小遣いをもらったよ！", Vector3(0, 2.95, 0),
		Color(0.9, 0.4, 0.6), _muse_holiday, 0.65)
	# allowance envelope in hand
	_muse_envelope = Node3D.new()
	_muse_envelope.position = Vector3(0.48, 0.95, 0.38)
	_muse_holiday.add_child(_muse_envelope)
	_box(_muse_envelope, Vector3(0.52, 0.36, 0.05), Vector3.ZERO,
		Color(0.98, 0.95, 0.88))
	_box(_muse_envelope, Vector3(0.52, 0.1, 0.06), Vector3(0, 0.12, 0),
		Color(0.95, 0.6, 0.65))
	# model train bought on the way
	_muse_model = Node3D.new()
	_muse_model.position = Vector3(-0.48, 0.95, 0.38)
	_muse_holiday.add_child(_muse_model)
	_box(_muse_model, Vector3(0.62, 0.3, 0.3), Vector3.ZERO,
		Color(0.35, 0.65, 0.4))
	_box(_muse_model, Vector3(0.62, 0.12, 0.32), Vector3(0, -0.05, 0),
		Color(0.95, 0.55, 0.25))
	for wheel_x in [-0.2, 0.2]:
		var wheel := _cylinder(_muse_model, 0.09, 0.34,
			Vector3(wheel_x, -0.2, 0), Color(0.15, 0.15, 0.18))
		wheel.rotation.x = PI / 2.0
	_muse_model.visible = false
	# cake at the restaurant
	_muse_cake = Node3D.new()
	_muse_cake.position = Vector3(0.48, 1.0, 0.42)
	_muse_holiday.add_child(_muse_cake)
	_cylinder(_muse_cake, 0.3, 0.06, Vector3(0, -0.12, 0),
		Color(0.95, 0.95, 0.98))
	_cylinder(_muse_cake, 0.24, 0.22, Vector3.ZERO,
		Color(0.98, 0.9, 0.82))
	_cylinder(_muse_cake, 0.25, 0.08, Vector3(0, 0.13, 0),
		Color(0.98, 0.65, 0.75))
	_sphere(_muse_cake, 0.09, Vector3(0, 0.24, 0), Color(0.9, 0.25, 0.3))
	_muse_cake.visible = false
	# [position, dwell seconds, speech, prop: 0 envelope 1 model 2 cake]
	_muse_route = [
		[Vector3(3, 0, 52), 6.0, "💌 お小遣いをもらったよ！", 0],
		[Vector3(3, 0, 68), 0.0, "", 0],
		[Vector3(20, 0, 82), 0.0, "", 0],
		[Vector3(47, 0, 90), 7.0, "🚒 消防署見学！かっこいい！", 0],
		[Vector3(20, 0, 82), 0.0, "", 0],
		[Vector3(18, 0, 90), 0.0, "", 0],
		[Vector3(18, 0, 101.3), 7.0, "🚃 鉄道模型の店で電車の模型を買ったよ！", 1],
		[Vector3(18, 0, 90), 0.0, "", 1],
		[Vector3(3, 0, 68), 0.0, "", 1],
		[Vector3(3, 0, 52), 0.0, "", 1],
		[Vector3(0, 0, 44), 0.0, "", 1],
		[Vector3(0, 0, 34), 0.0, "", 1],
		[Vector3(7, 0, 24), 6.0, "🎡 遊園地で遊ぶよ！", 1],
		[Vector3(7, 0, 10), 0.0, "", 1],
		[Vector3(-14, 0, 10), 0.0, "", 1],
		[Vector3(-24, 0, 18), 0.0, "", 1],
		[Vector3(-36, 0, 18), 0.0, "", 1],
		[Vector3(-47, 0, 18), 8.0, "🍰 ケーキおいしい！", 2],
		[Vector3(-36, 0, 18), 0.0, "", 1],
		[Vector3(-24, 0, 18), 0.0, "", 1],
		[Vector3(-14, 0, 10), 0.0, "", 1],
		[Vector3(7, 0, 10), 0.0, "", 1],
		[Vector3(7, 0, 24), 0.0, "", 1],
		[Vector3(0, 0, 34), 0.0, "", 1],
		[Vector3(0, 0, 44), 0.0, "", 1],
		[Vector3(3, 0, 52), 6.0, "💖 今日はありがとう！", 1],
	]
	_muse_route_i = 1
	_muse_dwell = 6.0


func _update_muse_holiday(delta: float) -> void:
	if _muse_holiday == null or _muse_route.is_empty():
		return
	if _muse_dwell > 0.0:
		_muse_dwell -= delta
		_muse_holiday.position.y = absf(sin(_elapsed * 3.0)) * 0.06
		return
	_muse_holiday.position.y = 0.0
	var entry: Array = _muse_route[_muse_route_i]
	var target: Vector3 = entry[0]
	var to_target := target - _muse_holiday.position
	to_target.y = 0.0
	var dist := to_target.length()
	if dist < 0.25:
		_muse_holiday.position.x = target.x
		_muse_holiday.position.z = target.z
		_muse_dwell = float(entry[1])
		if String(entry[2]) != "":
			_muse_speech.text = String(entry[2])
		var prop := int(entry[3])
		_muse_envelope.visible = prop == 0
		_muse_model.visible = prop >= 1
		_muse_cake.visible = prop == 2
		_muse_route_i = (_muse_route_i + 1) % _muse_route.size()
		return
	var step := to_target.normalized() * minf(dist, delta * 2.4)
	_muse_holiday.position += step
	_muse_holiday.rotation.y = atan2(to_target.x, to_target.z)
	_muse_holiday.position.y = absf(sin(_elapsed * 7.0)) * 0.05


func _build_nishi_line() -> void:
	# direct service from the yuuenchi line to nishi town
	_box(self, Vector3(300, 0.5, 5), Vector3(-160, 6.0, 1004),
		Color(0.55, 0.52, 0.48))
	for rail_z in [1003.3, 1004.7]:
		_box(self, Vector3(300, 0.18, 0.18), Vector3(-160, 6.35, rail_z),
			Color(0.75, 0.78, 0.82))
	for pier_x in range(-300, 0, 30):
		_box(self, Vector3(1.6, 6.0, 3.5), Vector3(pier_x, 3.0, 1004),
			Color(0.65, 0.67, 0.72))
	# nishi town station
	_box(self, Vector3(36, 0.8, 5), Vector3(-300, 6.5, 1009),
		Color(0.72, 0.74, 0.78))
	_ground_sign("にし町駅", Vector3(-300, 6.9, 1010.5),
		Color(1, 1, 1), 0.8, Color(0.3, 0.55, 0.85))
	_ground_sign("ゆうえんち線 にし町線直通", Vector3(-160, 0, 1014),
		Color(0.8, 0.38, 0.22), 0.65)
	_nishi_train = Node3D.new()
	add_child(_nishi_train)
	for car_i in 3:
		var car := Node3D.new()
		car.position = Vector3(float(car_i) * 13.0 - 13.0, 0, 0)
		_nishi_train.add_child(car)
		_box(car, Vector3(12, 3.0, 3.0), Vector3(0, 2.2, 0),
			Color(0.95, 0.96, 0.98))
		_box(car, Vector3(12, 0.7, 3.1), Vector3(0, 1.6, 0),
			Color(0.3, 0.65, 0.45))
		_box(car, Vector3(11, 0.9, 3.1), Vector3(0, 2.9, 0),
			Color(0.25, 0.35, 0.5))
	_sign("にし町ゆき（直通）", Vector3(0, 4.6, 0),
		Color(0.3, 0.65, 0.45), _nishi_train, 0.8)
	_nishi_train.position = Vector3(-40, 6.4, 1004)
	# second three-car unit coupled at kouen station: six cars
	# between kouen and yuuenchi, detached at kouen for nishi town
	_coupled_unit = Node3D.new()
	add_child(_coupled_unit)
	for car_i in 3:
		var car2 := Node3D.new()
		car2.position = Vector3(float(car_i) * 13.0 - 13.0, 0, 0)
		_coupled_unit.add_child(car2)
		_box(car2, Vector3(12, 3.0, 3.0), Vector3(0, 2.2, 0),
			Color(0.95, 0.96, 0.98))
		_box(car2, Vector3(12, 0.7, 3.1), Vector3(0, 1.6, 0),
			Color(0.3, 0.55, 0.85))
		_box(car2, Vector3(11, 0.9, 3.1), Vector3(0, 2.9, 0),
			Color(0.25, 0.35, 0.5))
	_sign("増結3両（こうえん駅で連結）", Vector3(0, 4.6, 0),
		Color(0.3, 0.55, 0.85), _coupled_unit, 0.8)
	_coupled_unit.position = Vector3(-40, 6.4, 1012)
	_ground_sign("こうえん駅で連結・切り離し", Vector3(-40, 0, 1014),
		Color(0.8, 0.38, 0.22), 0.65)


func _update_nishi_line(delta: float) -> void:
	if _nishi_train == null:
		return
	_nishi_t += delta
	var cycle := fmod(_nishi_t, 90.0)
	var x: float
	if cycle < 35.0:
		x = lerpf(-40.0, -300.0, cycle / 35.0)
	elif cycle < 45.0:
		x = -300.0
	elif cycle < 80.0:
		x = lerpf(-300.0, -40.0, (cycle - 45.0) / 35.0)
	else:
		x = -40.0
	_nishi_train.position.x = x
	if _coupled_unit != null:
		# coupled (6 cars) east of kouen, detached and waiting at
		# kouen while the 3-car unit runs to nishi town
		if x > -80.0:
			_coupled_unit.position = Vector3(x + 40.0, 6.4, 1004)
		else:
			_coupled_unit.position = Vector3(-40, 6.4, 1012)


func _call_bus() -> void:
	# 8 key: call the Thomas sightseeing bus anywhere
	if _bus == null or _vehicle_kind == "bus" or _in_bus_kind == "bus":
		return
	var pos := _player.global_position
	var facing := -_player.global_transform.basis.z
	_bus.position = pos + facing * 7.0
	_bus.position.y = pos.y + 0.05
	_bus.rotation.y = _player.rotation.y
	_show_prompt("📱 トーマス観光バスを呼びました。ドアの前でE/Yを押すと中に入れます。ほかでE/Yを押すと運転士になれます", 4.0)
	_play_sfx("chime", -8.0)


func _call_route_bus() -> void:
	# 9 key: call the blue Thomas Town route bus anywhere. It waits
	# in front of the player for 20 seconds, then returns to its
	# bus-stop route.
	if _route_bus == null or _vehicle_kind == "route_bus" or _in_bus_kind == "route_bus":
		return
	var pos := _player.global_position
	var facing := -_player.global_transform.basis.z
	_route_bus.position = pos + facing * 7.0
	_route_bus.position.y = pos.y + 0.05
	_route_bus.rotation.y = _player.rotation.y
	_route_bus_call_pause = 20.0
	_show_prompt("📱 トーマスタウン普通バスを呼びました。ドアの前でE/Yを押すと中に入れます。ほかでE/Yを押すと運転士になれます", 4.0)
	_play_sfx("chime", -8.0)


func _call_kenta() -> void:
	# smartphone: phone Kenta and he comes to you
	if _kenta.is_empty():
		return
	_kenta_following = true
	_kenta["evac_active"] = false
	_kenta["evac_route"] = []
	_kenta["wait"] = 0.0
	_bike_parking_t = -1.0
	var pos := _player.global_position
	(_kenta["root"] as Node3D).global_position = pos + Vector3(2.0, 0.2, 2.0)
	_show_prompt("📱 健太君に電話しました。来てくれました", 3.5)
	_play_sfx("chime", -8.0)


func _build_route_bus() -> void:
	# an ordinary route bus running between the bus stops
	_route_bus = Node3D.new()
	add_child(_route_bus)
	# blue Thomas Town route bus, after the user's toy-bus photos
	_box(_route_bus, Vector3(0.06, 1.5, 9.0), Vector3(-1.315, 1.25, 0),
		Color(0.08, 0.55, 0.92))
	for segment in [[-4.5, -1.15], [0.25, 2.75], [3.95, 4.5]]:
		var seg_len: float = segment[1] - segment[0]
		_box(_route_bus, Vector3(0.06, 1.5, seg_len),
			Vector3(1.315, 1.25, (segment[0] + segment[1]) * 0.5),
			Color(0.08, 0.55, 0.92))
	_box(_route_bus, Vector3(2.7, 0.18, 9.1), Vector3(0, 3.18, 0),
		Color(0.05, 0.52, 0.95))
	# roof air-conditioner pod, hatches and vent slots
	_box(_route_bus, Vector3(1.35, 0.16, 2.1), Vector3(0, 3.34, 0.9),
		Color(0.05, 0.5, 0.92))
	for hatch_z in [-3.55, 3.55]:
		_cylinder(_route_bus, 0.34, 0.08, Vector3(0, 3.31, hatch_z),
			Color(0.08, 0.58, 0.98))
	for vent_i in 6:
		_box(_route_bus, Vector3(1.15, 0.05, 0.09),
			Vector3(0, 3.3, 2.35 + float(vent_i) * 0.18),
			Color(0.03, 0.38, 0.78))
	# clear window band with a yellow stripe above it; inside visible
	for wz in [-3.55, -2.15, -0.75, 0.65, 2.05, 3.45]:
		for wx in [-1.32, 1.32]:
			_box(_route_bus, Vector3(0.06, 0.88, 1.18),
				Vector3(wx, 2.58, wz), Color(0.1, 0.16, 0.22, 0.45))
	for pz in [-4.35, -2.85, -1.45, -0.05, 1.35, 2.75, 4.2]:
		for wx in [-1.325, 1.325]:
			_box(_route_bus, Vector3(0.07, 1.02, 0.16),
				Vector3(wx, 2.58, pz), Color(0.05, 0.42, 0.82))
	for wx in [-1.335, 1.335]:
		_box(_route_bus, Vector3(0.06, 0.18, 9.0), Vector3(wx, 3.08, 0),
			Color(0.98, 0.78, 0.1))
		_box(_route_bus, Vector3(0.06, 0.14, 9.0), Vector3(wx, 2.08, 0),
			Color(0.05, 0.42, 0.82))
	# little locomotive faces along both blue sides
	var face_colors := [Color(0.15, 0.55, 0.9),
		Color(0.9, 0.25, 0.25), Color(0.2, 0.72, 0.35),
		Color(0.55, 0.35, 0.85), Color(0.98, 0.62, 0.15)]
	for face_i in 5:
		var face_z := -3.6 + float(face_i) * 1.8
		for wx in [-1.36, 1.36]:
			if wx > 0.0 and face_i in [2, 4]:
				continue  # the two doors are on this side
			_bus_face(_route_bus, Vector3(wx, 1.18, face_z),
				signf(wx), face_colors[face_i], 0.29)
	# front destination band, windshield and wipers
	_box(_route_bus, Vector3(2.5, 0.42, 0.09), Vector3(0, 3.12, 4.55),
		Color(0.98, 0.78, 0.1))
	_flat_sign("THOMAS TOWN ♿", Vector3(0, 3.14, 4.62),
		Color(0.08, 0.3, 0.72), _route_bus, 0.44)
	_route_dest_sign = _flat_sign("%sゆき" % BUS_DESTS[_route_dest_i],
		Vector3(0, 2.78, 4.62), Color(1.0, 0.85, 0.3), _route_bus, 0.4)
	_flat_sign("ISUZU", Vector3(0, 0.62, 4.7),
		Color(0.95, 0.95, 0.95), _route_bus, 0.28)
	_box(_route_bus, Vector3(0.09, 0.95, 0.05), Vector3(0, 2.45, 4.6),
		Color(0.05, 0.42, 0.82))
	for front_face in [[-0.68, Color(0.2, 0.72, 0.35)],
			[0.0, Color(0.15, 0.55, 0.9)],
			[0.68, Color(0.9, 0.25, 0.25)]]:
		var fdisc := _cylinder(_route_bus, 0.21, 0.05,
			Vector3(front_face[0], 1.28, 4.63),
			Color(0.84, 0.86, 0.88))
		fdisc.rotation.x = PI / 2.0
		_box(_route_bus, Vector3(0.5, 0.16, 0.04),
			Vector3(front_face[0], 1.02, 4.62), front_face[1])
	_box(_route_bus, Vector3(2.35, 0.95, 0.08), Vector3(0, 2.45, 4.55),
		Color(0.1, 0.16, 0.22, 0.55))
	for wiper_x in [-0.45, 0.45]:
		var wiper := _box(_route_bus, Vector3(0.05, 0.85, 0.04),
			Vector3(wiper_x, 2.35, 4.62), Color(0.05, 0.06, 0.08))
		wiper.rotation.z = signf(wiper_x) * 0.5
	_box(_route_bus, Vector3(2.45, 0.72, 0.09), Vector3(0, 1.25, 4.56),
		Color(0.15, 0.65, 0.95))
	for hx in [-0.92, 0.92]:
		_pending_bus_panels.append([_box(_route_bus,
			Vector3(0.4, 0.2, 0.06), Vector3(hx, 0.82, 4.63),
			Color(1.0, 0.95, 0.75), true), Color(1.0, 0.95, 0.75)])
	_box(_route_bus, Vector3(0.55, 0.24, 0.05), Vector3(0, 0.62, 4.64),
		Color(0.15, 0.62, 0.35))
	# rear window and painted tail
	_box(_route_bus, Vector3(2.1, 0.72, 0.08), Vector3(0, 2.62, -4.55),
		Color(0.1, 0.16, 0.22, 0.55))
	_box(_route_bus, Vector3(2.4, 0.95, 0.08), Vector3(0, 1.32, -4.56),
		Color(0.15, 0.65, 0.95))
	for rear_face2 in [[-0.68, Color(0.9, 0.25, 0.25)],
			[0.0, Color(0.15, 0.55, 0.9)],
			[0.68, Color(0.98, 0.62, 0.15)]]:
		var rdisc := _cylinder(_route_bus, 0.21, 0.05,
			Vector3(rear_face2[0], 1.4, -4.63),
			Color(0.84, 0.86, 0.88))
		rdisc.rotation.x = PI / 2.0
		_box(_route_bus, Vector3(0.5, 0.16, 0.04),
			Vector3(rear_face2[0], 1.14, -4.62), rear_face2[1])
	for tail_x2 in [-1.12, 1.12]:
		_box(_route_bus, Vector3(0.2, 0.4, 0.06),
			Vector3(tail_x2, 1.05, -4.62), Color(0.9, 0.2, 0.2), true)
	# mirrors
	for mx in [-1.5, 1.5]:
		_box(_route_bus, Vector3(0.4, 0.07, 0.07),
			Vector3(mx, 2.88, 4.38), Color(0.08, 0.09, 0.12))
		_box(_route_bus, Vector3(0.09, 0.48, 0.26),
			Vector3(mx + signf(mx) * 0.17, 2.68, 4.38),
			Color(0.08, 0.09, 0.12))
	for wz in [-3.0, 3.0]:
		for wx in [-1.25, 1.25]:
			var wheel := _cylinder(_route_bus, 0.55, 0.35,
				Vector3(wx, 0.55, wz), Color(0.12, 0.13, 0.16))
			wheel.rotation.z = PI / 2.0
			var hub := _cylinder(_route_bus, 0.27, 0.38,
				Vector3(wx, 0.55, wz), Color(0.78, 0.82, 0.86))
			hub.rotation.z = PI / 2.0
	# two doors on the passenger side: a folding front door and
	# an automatic sliding door in the middle
	_box(_route_bus, Vector3(0.06, 2.3, 1.18), Vector3(1.335, 1.55, 3.35),
		Color(0.38, 0.34, 0.27))
	_box(_route_bus, Vector3(0.08, 0.1, 1.05), Vector3(1.37, 2.66, 3.35),
		Color(1.0, 0.9, 0.62), true)
	_box(_route_bus, Vector3(0.35, 0.12, 1.25), Vector3(1.42, 0.38, 3.35),
		Color(0.35, 0.38, 0.42))
	_route_front_door_a = Node3D.new()
	_route_front_door_a.position = Vector3(1.39, 0, 3.92)
	_route_bus.add_child(_route_front_door_a)
	_box(_route_front_door_a, Vector3(0.07, 2.2, 0.54),
		Vector3(0, 1.55, -0.28), Color(0.08, 0.55, 0.92))
	_box(_route_front_door_a, Vector3(0.08, 0.85, 0.4),
		Vector3(0, 2.05, -0.28), Color(0.35, 0.55, 0.68, 0.18))
	_box(_route_front_door_a, Vector3(0.08, 0.16, 0.54),
		Vector3(0, 0.62, -0.28), Color(0.98, 0.78, 0.1))
	_route_front_door_b = Node3D.new()
	_route_front_door_b.position = Vector3(0, 0, -0.56)
	_route_front_door_a.add_child(_route_front_door_b)
	_box(_route_front_door_b, Vector3(0.07, 2.2, 0.54),
		Vector3(0, 1.55, -0.28), Color(0.1, 0.62, 0.96))
	_box(_route_front_door_b, Vector3(0.08, 0.85, 0.4),
		Vector3(0, 2.05, -0.28), Color(0.35, 0.55, 0.68, 0.18))
	_box(_route_front_door_b, Vector3(0.08, 0.16, 0.54),
		Vector3(0, 0.62, -0.28), Color(0.98, 0.78, 0.1))
	_sign("折りたたみドア", Vector3(1.58, 3.02, 3.35),
		Color(0.08, 0.35, 0.75), _route_bus, 0.42)
	_box(_route_bus, Vector3(0.06, 2.3, 1.38), Vector3(1.335, 1.55, -0.45),
		Color(0.38, 0.34, 0.27))
	_pending_bus_panels.append([_box(_route_bus, Vector3(0.08, 0.1, 1.25),
		Vector3(1.37, 2.66, -0.45), Color(1.0, 0.9, 0.62), true),
		Color(1.0, 0.9, 0.62)])
	_box(_route_bus, Vector3(0.35, 0.12, 1.45), Vector3(1.42, 0.38, -0.45),
		Color(0.35, 0.38, 0.42))
	_route_auto_door_rear = Node3D.new()
	_route_auto_door_rear.position = Vector3(1.39, 0, -0.79)
	_route_bus.add_child(_route_auto_door_rear)
	_box(_route_auto_door_rear, Vector3(0.07, 2.2, 0.66),
		Vector3(0, 1.55, 0), Color(0.08, 0.55, 0.92))
	_box(_route_auto_door_rear, Vector3(0.08, 0.85, 0.5),
		Vector3(0, 2.05, 0), Color(0.35, 0.55, 0.68, 0.18))
	_box(_route_auto_door_rear, Vector3(0.08, 0.16, 0.66),
		Vector3(0, 0.62, 0), Color(0.98, 0.78, 0.1))
	_route_auto_door_front = Node3D.new()
	_route_auto_door_front.position = Vector3(1.39, 0, -0.11)
	_route_bus.add_child(_route_auto_door_front)
	_box(_route_auto_door_front, Vector3(0.07, 2.2, 0.66),
		Vector3(0, 1.55, 0), Color(0.1, 0.62, 0.96))
	_box(_route_auto_door_front, Vector3(0.08, 0.85, 0.5),
		Vector3(0, 2.05, 0), Color(0.35, 0.55, 0.68, 0.18))
	_box(_route_auto_door_front, Vector3(0.08, 0.16, 0.66),
		Vector3(0, 0.62, 0), Color(0.98, 0.78, 0.1))
	_sign("自動ドア", Vector3(1.58, 3.02, -0.45),
		Color(0.08, 0.35, 0.75), _route_bus, 0.42)
	# 25 seats inside, the same layout as the sightseeing bus
	var route_seat_colors := [Color(0.1, 0.45, 0.9),
		Color(0.15, 0.62, 0.96), Color(0.98, 0.72, 0.12),
		Color(0.2, 0.72, 0.35)]
	for seat_i in 25:
		var seat_pos := _bus_seat_position(seat_i)
		var seat_color: Color = Color(0.55, 0.3, 0.85) \
			if seat_i == BUS_CHECKER_SEAT \
			else route_seat_colors[seat_i % route_seat_colors.size()]
		_box(_route_bus, Vector3(0.52, 1.05, 0.18),
			Vector3(seat_pos.x, 1.62, seat_pos.z - 0.32), seat_color)
		_box(_route_bus, Vector3(0.52, 0.18, 0.58),
			Vector3(seat_pos.x, 1.15, seat_pos.z),
			seat_color.darkened(0.12))
	_add_bus_interior(_route_bus, "route_bus")
	_add_bus_lights(_route_bus, 4.64)
	_bus_driver_signs.append(_sign("プレイヤーが運転士です",
		Vector3(1.75, 3.68, 1.6), Color(0.08, 0.3, 0.78), _route_bus, 0.62))
	_route_bus.position = Vector3(12, 0.05, 66)


func _route_bus_stops() -> Array:
	return [Vector3(12, 0.05, 66), Vector3(-14, 0.05, 92),
		Vector3(-26, 0.05, 1012), Vector3(-14, 0.05, 1954),
		Vector3(44, 0.05, 1972)]


func _route_bus_doors_should_open() -> bool:
	if _vehicle_kind == "route_bus":
		if absf(_vehicle_speed) >= 0.5:
			return false
		for stop in BUS_STOPS:
			if _route_bus.position.distance_to(stop) < 12.0:
				return true
		return false
	if _route_bus_call_pause > 0.0:
		return true
	if _player != null \
			and _player.global_position.distance_to(_route_bus.position) < 7.5:
		return true
	for stop in BUS_STOPS:
		if _route_bus.position.distance_to(stop) < 12.0:
			return true
	return false


func _update_route_bus_doors(delta: float) -> void:
	if _route_front_door_a == null:
		return
	var target := 1.0 if _route_bus_doors_should_open() else 0.0
	_route_door_open_amount = move_toward(
		_route_door_open_amount, target, delta * 1.8)
	var a := _route_door_open_amount
	# front door folds up like an accordion
	_route_front_door_a.rotation.y = 1.18 * a
	_route_front_door_b.rotation.y = -2.15 * a
	# middle automatic door slides apart
	_route_auto_door_rear.position.z = -0.79 - 0.58 * a
	_route_auto_door_front.position.z = -0.11 + 0.58 * a


func _update_route_bus(delta: float) -> void:
	if _route_bus == null:
		return
	# the bus never drives itself: it only moves when the
	# player is its driver
	if _vehicle_kind != "route_bus" and _route_bus_call_pause > 0.0:
		_route_bus_call_pause = maxf(_route_bus_call_pause - delta, 0.0)
	_update_route_bus_doors(delta)


func _build_bus_inspection() -> void:
	# bus inspection depot in town
	var base := Vector3(70, 0, 1960)
	_box(self, Vector3(26, 0.1, 20), base + Vector3(0, 0.05, 0),
		Color(0.55, 0.57, 0.62))
	for px in [-12.0, 12.0]:
		for pz in [-9.0, 9.0]:
			_box(self, Vector3(0.8, 7, 0.8), base + Vector3(px, 3.5, pz),
				Color(0.6, 0.62, 0.66))
	_box(self, Vector3(27, 0.6, 21), base + Vector3(0, 7.2, 0),
		Color(0.45, 0.6, 0.8))
	_sign("🚌 バス点検場", base + Vector3(0, 8.6, 0),
		Color(0.3, 0.55, 0.85), null, 1.2)
	# a bus up on the lift being inspected
	var lifted := _make_simple_car(Color(0.25, 0.55, 0.9))
	lifted.scale = Vector3(1.3, 1.8, 2.2)
	lifted.position = base + Vector3(-5, 1.6, 0)
	_box(self, Vector3(4, 1.6, 8), base + Vector3(-5, 0.8, 0),
		Color(0.85, 0.65, 0.3))
	var waiting := _make_simple_car(Color(0.45, 0.75, 0.5))
	waiting.scale = Vector3(1.3, 1.8, 2.2)
	waiting.position = base + Vector3(6, 0, 0)
	_sign("点検中", base + Vector3(-5, 5.2, 0),
		Color(0.9, 0.55, 0.25), null, 0.8)
	for i in 3:
		var parts := _build_character(self, Color(0.3, 0.5, 0.85),
			Color(0.35, 0.35, 0.45), true)
		(parts["root"] as Node3D).position = base + Vector3(
			-8.0 + float(i) * 3.0, 0, 5.5)


func _cycle_bus_dest() -> void:
	# choose the bus destination between the entrance and the garage
	_bus_dest_i = (_bus_dest_i + 1) % BUS_DESTS.size()
	if _bus_dest_sign != null:
		_bus_dest_sign.text = "%sゆき" % BUS_DESTS[_bus_dest_i]
	_show_prompt("🚌 行き先：%sゆき（区間：ゆうえんち入口〜6かいだて駐車場）" \
		% BUS_DESTS[_bus_dest_i], 4.0)
	_play_sfx("chime", -8.0)


func _cycle_route_dest() -> void:
	# the ordinary bus chooses its destination the same way
	_route_dest_i = (_route_dest_i + 1) % BUS_DESTS.size()
	if _route_dest_sign != null:
		_route_dest_sign.text = "%sゆき" % BUS_DESTS[_route_dest_i]
	_show_prompt("🚌 普通バスの行き先：%sゆき（区間：ゆうえんち入口〜6かいだて駐車場）" \
		% BUS_DESTS[_route_dest_i], 4.0)
	_play_sfx("chime", -8.0)


func _cycle_current_bus_dest() -> void:
	if _vehicle_kind == "route_bus":
		_cycle_route_dest()
	else:
		_cycle_bus_dest()


func _build_vehicles() -> void:
	# a car and a motorcycle parked on the town street by the house;
	# E/Y to drive, WASD to drive, E/Y again to get off. When Kenta
	# is following, he rides the other one behind you.
	_car = Node3D.new()
	_car.position = Vector3(22, 0, 1942)
	_car.rotation.y = PI / 2.0
	add_child(_car)
	# GR Yaris-like: compact wide hatchback, white with black roof,
	# flared fenders, big front grille and a roof spoiler
	_box(_car, Vector3(2.15, 0.6, 4.9), Vector3(0, 0.62, 0),
		Color(0.96, 0.96, 0.97))
	_box(_car, Vector3(1.95, 0.6, 3.4), Vector3(0, 1.2, -0.25),
		Color(0.2, 0.25, 0.35), true)
	_box(_car, Vector3(2.0, 0.12, 3.5), Vector3(0, 1.55, -0.25),
		Color(0.12, 0.12, 0.14))
	# sloping hatch rear
	var hatch := _box(_car, Vector3(1.95, 0.75, 0.9), Vector3(0, 1.05, -2.15),
		Color(0.96, 0.96, 0.97))
	hatch.rotation.x = -0.45
	# wide flared fenders over the wheels
	for fx in [-1.08, 1.08]:
		for fz in [-1.65, 1.65]:
			_box(_car, Vector3(0.28, 0.55, 1.25), Vector3(fx, 0.62, fz),
				Color(0.93, 0.93, 0.95))
	# big black front grille and headlights
	_box(_car, Vector3(1.55, 0.5, 0.18), Vector3(0, 0.55, 2.48),
		Color(0.1, 0.1, 0.12))
	for hx in [-0.78, 0.78]:
		_box(_car, Vector3(0.5, 0.18, 0.15), Vector3(hx, 0.95, 2.46),
			Color(0.85, 0.92, 1.0), true)
	# roof spoiler, red GR stripe and twin exhausts
	_box(_car, Vector3(1.9, 0.09, 0.55), Vector3(0, 1.72, -2.05),
		Color(0.12, 0.12, 0.14))
	_box(_car, Vector3(2.16, 0.14, 4.92), Vector3(0, 0.34, 0),
		Color(0.85, 0.12, 0.18))
	for ex in [-0.6, 0.6]:
		var exhaust := _cylinder(_car, 0.1, 0.35, Vector3(ex, 0.38, -2.55),
			Color(0.75, 0.78, 0.82))
		exhaust.rotation.x = PI / 2.0
	_sign("GR", Vector3(0.85, 0.62, 2.6), Color(0.9, 0.15, 0.2), _car, 0.4)
	for seat in CAR_SEATS:
		_box(_car, Vector3(0.55, 0.5, 0.55), seat + Vector3(0, 0.1, -0.15),
			Color(0.35, 0.4, 0.75))
	for wx in [-0.85, 0.85]:
		for wz in [-1.65, 1.65]:
			var wheel := _cylinder(_car, 0.45, 0.38,
				Vector3(wx, 0.38, wz), Color(0.15, 0.15, 0.18))
			wheel.rotation.z = PI / 2.0
	for hx in [-0.6, 0.6]:
		_sphere(_car, 0.14, Vector3(hx, 0.75, 2.82),
			Color(1.0, 0.95, 0.7), Vector3.ONE, true)
	# driveway through the park entrance so cars can drive in
	_box(self, Vector3(6, 0.09, 34), Vector3(0, 0.045, 58),
		Color(0.5, 0.52, 0.56))
	_sign("🎫 車に乗ったままチケットが買えます", Vector3(-6.5, 2.6, 60),
		Color(0.85, 0.55, 0.2), null, 0.8)
	_sign("🚗 車も入れるよ", Vector3(5.5, 2.6, 60),
		Color(0.85, 0.3, 0.3), null, 0.8)
	_sign("🏎️ GRヤリス風スポーツカー（4人乗り） E/Y", Vector3(22, 2.6, 1942),
		Color(0.85, 0.3, 0.3), null, 0.8)
	_bike = Node3D.new()
	_bike.position = Vector3(17, 0, 1942)
	_bike.rotation.y = PI / 2.0
	add_child(_bike)
	for wz in [-0.85, 0.85]:
		var wheel := _cylinder(_bike, 0.42, 0.16,
			Vector3(0, 0.42, wz), Color(0.15, 0.15, 0.18))
		wheel.rotation.z = PI / 2.0
	_box(_bike, Vector3(0.32, 0.3, 1.5), Vector3(0, 0.72, 0),
		Color(0.25, 0.45, 0.85))
	_box(_bike, Vector3(0.4, 0.14, 0.75), Vector3(0, 0.95, -0.35),
		Color(0.2, 0.2, 0.25))
	var fork := _cylinder(_bike, 0.05, 1.0, Vector3(0, 0.85, 0.85),
		Color(0.6, 0.62, 0.68))
	fork.rotation.x = 0.5
	var handle := _cylinder(_bike, 0.04, 0.85, Vector3(0, 1.28, 0.62),
		Color(0.3, 0.3, 0.35))
	handle.rotation.z = PI / 2.0
	_sphere(_bike, 0.13, Vector3(0, 1.05, 1.05),
		Color(1.0, 0.95, 0.7), Vector3.ONE, true)
	_sign("🏍️ オートバイ E/Y", Vector3(17, 2.4, 1942),
		Color(0.25, 0.45, 0.85), null, 0.8)


func _vehicle_node(kind: String) -> Node3D:
	if kind == "car":
		return _car
	if kind == "bus":
		return _bus
	if kind == "route_bus":
		return _route_bus
	return _bike


func _bus_door_zs(kind: String) -> Array:
	return [2.6] if kind == "bus" else [3.35, -0.45]


func _nearest_bus_door() -> Dictionary:
	# the bus door the player is standing beside, if any
	var best := {}
	var best_dist := 999.0
	for kind in ["bus", "route_bus"]:
		var node := _vehicle_node(kind)
		if node == null:
			continue
		var local := node.to_local(_player.global_position)
		if local.x < 0.7 or local.x > 3.4 or absf(local.y) > 2.6:
			continue
		for door_z in _bus_door_zs(kind):
			var dist := absf(local.z - float(door_z))
			if dist < 1.15 and dist < best_dist:
				best = {"kind": kind, "door_z": float(door_z)}
				best_dist = dist
	return best


func _toggle_bus_interior() -> bool:
	# E/Y beside a bus door: step inside and walk the aisle;
	# E/Y at the door inside steps out, at the driver seat drives
	if _state != "play" or _vehicle_kind != "":
		return false
	if _in_bus_kind != "":
		var node := _vehicle_node(_in_bus_kind)
		var local := node.to_local(_player.global_position)
		if local.x < -0.15 and local.z > 3.05:
			var kind := _in_bus_kind
			_in_bus_kind = ""
			_vehicle_kind = kind
			_vehicle_speed = 0.0
			if kind == "route_bus":
				_route_bus_call_pause = 0.0
			_show_prompt("🚌 運転席に座りました。W/Sで走る・止まる A/Dで曲がる E/Yで降りる", 4.0)
			_play_sfx("chime", -10.0)
			return true
		for door_z in _bus_door_zs(_in_bus_kind):
			if local.x > 0.4 and absf(local.z - float(door_z)) < 0.85:
				_player.global_position = node.to_global(
					Vector3(2.3, 0.2, float(door_z)))
				_in_bus_kind = ""
				_horiz = Vector3.ZERO
				_vy = 0.0
				_cam_snap = true
				_show_prompt("バスから降りました", 2.0)
				return true
		_show_prompt("🚌 バスの中です。ドアのところでE/Yを押すと降りられます。運転席でE/Yを押すと運転できます", 3.5)
		return true
	var door := _nearest_bus_door()
	if door.is_empty():
		return false
	var kind: String = door["kind"]
	var node := _vehicle_node(kind)
	_in_bus_kind = kind
	_player.global_position = node.to_global(
		Vector3(0.72, 0.58, float(door["door_z"])))
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_snap = true
	_show_prompt("🚌 バスの中に入りました。通路を歩けます。ドアでE/Yを押すと降りられます", 4.0)
	_play_sfx("chime", -10.0)
	return true


func _toggle_vehicle() -> bool:
	if _state != "play":
		return false
	if _vehicle_kind != "":
		var node := _vehicle_node(_vehicle_kind)
		var was_car := _vehicle_kind == "car"
		var was_route_bus := _vehicle_kind == "route_bus"
		_player.global_position = node.position \
			+ node.transform.basis.x * 2.2 + Vector3(0, 0.2, 0)
		_vehicle_kind = ""
		if was_car:
			for i in _car_passengers:
				var npc_root := _npcs[i]["root"] as Node3D
				npc_root.position = node.position \
					+ node.transform.basis.x * 2.6 \
					+ node.transform.basis.z * randf_range(-2.0, 2.0)
				npc_root.position.y = node.position.y
			_car_passengers.clear()
			if _kenta_in_car and not _kenta.is_empty():
				var kenta_root := _kenta["root"] as Node3D
				kenta_root.position = node.position \
					- node.transform.basis.x * 2.6
				kenta_root.position.y = node.position.y
			_kenta_in_car = false
		var kenta_parks_bike := was_car and _kenta_following \
			and _bike.position.distance_to(node.position) < 20.0 \
			and node.position.x > 12.0 and node.position.x < 48.0 \
			and node.position.z > 56.0 and node.position.z < 80.0
		if kenta_parks_bike:
			# Kenta parks the motorcycle at the bike parking
			_bike_parking_t = 0.0
			_bike_parking_from = _bike.position
		_vehicle_speed = 0.0
		if was_route_bus:
			# it waits here for 20 seconds, then resumes its route
			_route_bus_call_pause = 20.0
		_show_prompt("降りました。健太くんがバイク置き場にバイクを駐めます" \
			if kenta_parks_bike else
			"降りました。普通バスは勝手に動かず、その場所に止まります" \
			if was_route_bus else "降りました",
			3.5 if kenta_parks_bike or was_route_bus else 2.0)
		return true
	var best_kind := ""
	var best_dist := 999.0
	for candidate in ["car", "bike", "bus", "route_bus"]:
		var candidate_node := _vehicle_node(candidate)
		if candidate_node == null:
			continue
		var dist := _player.global_position.distance_to(candidate_node.position)
		var radius := 7.5 if candidate == "bus" \
			or candidate == "route_bus" else 3.2
		if dist < radius and dist < best_dist:
			best_kind = candidate
			best_dist = dist
	if best_kind != "":
		var kind := best_kind
		var node := _vehicle_node(kind)
		if true:
			_vehicle_kind = kind
			_vehicle_speed = 0.0
			if kind == "car":
				_car_passengers.clear()
				_kenta_in_car = false
				if not _kenta.is_empty() and not _closing \
						and not _evacuating:
					var kenta_root := _kenta["root"] as Node3D
					_kenta_in_car = true  # Kenta always rides along
				var guest_seats := 0
				if not _closing and not _evacuating:
					for i in _npcs.size():
						if _car_passengers.size() >= guest_seats:
							break
						if bool(_npcs[i].get("exited", false)):
							continue
						var npc_root := _npcs[i]["root"] as Node3D
						if npc_root.position.distance_to(_car.position) < 18.0:
							_car_passengers.append(i)
				if _kenta_in_car or not _car_passengers.is_empty():
					_show_prompt("🚗 健太くんとお客さん%d人が乗りました（4人乗り）"
						% _car_passengers.size() if _kenta_in_car else
						"🚗 お客さん%d人が乗りました（4人乗り）"
						% _car_passengers.size(), 3.5)
			if kind == "route_bus":
				_route_bus_call_pause = 0.0
			_show_prompt(("🏎️ GRヤリス風スポーツカー（4人乗り）" if kind == "car" else "🚌 トーマス観光バス25席（運転士はプレイヤー）" if kind == "bus" else "🚌 トーマスタウン普通バス（運転士はプレイヤー）" if kind == "route_bus" else "🏍️ オートバイ")
				+ " W/Sで走る・止まる A/Dで曲がる E/Yで降りる", 4.0)
			_play_sfx("chime", -10.0)
			return true
	return false


func _area_waypoints(area: int) -> Array:
	# where visitors stroll after getting off at each bus stop,
	# so they stay in that area instead of walking straight
	# across the map toward the amusement park
	match area:
		2:  # ゆうえんちこうえん
			return [Vector3(-38, 0, 1004), Vector3(-30, 0, 1012),
				Vector3(-46, 0, 996), Vector3(-30, 0, 996),
				Vector3(-46, 0, 1012)]
		3, 4:  # まち / 6かいだて駐車場
			return [Vector3(-18, 0, 1954), Vector3(-13, 0, 1932),
				Vector3(0, 0, 1956), Vector3(20, 0, 1956),
				Vector3(-30, 0, 1969), Vector3(-46, 0, 1952),
				Vector3(36, 0, 1985)]
	return NPC_WAYPOINTS


func _bus_alight_route(stop_i: int) -> Array:
	# the sensible way to walk away from each bus stop
	match stop_i:
		0:  # ゆうえんち入口: into the park
			return [Vector3(0, 0, 57), Vector3(0, 0, 46)]
		1:  # ゆうえんち駅: along the walkway to the entrance
			return [Vector3(-14.2, 0, 80), Vector3(-14.2, 0, 66),
				Vector3(-6, 0, 57), Vector3(0, 0, 46)]
		2:  # ゆうえんちこうえん: into the playground
			return [Vector3(-30, 0, 1012), Vector3(-38, 0, 1004)]
		3:  # まち駅: into town
			return [Vector3(-18, 0, 1954), Vector3(0, 0, 1956)]
		4:  # 6かいだて駐車場: past the elevator into town
			return [Vector3(40, 0, 1972), Vector3(20, 0, 1970),
				Vector3(0, 0, 1966), Vector3(-18, 0, 1954)]
	return []


func _staff_bus_people() -> Array:
	return [[_janitor, "掃除係", Vector3(3.2, 0, 67.5), 20],
		[_quake_inspector, "点検係", Vector3(2.0, 0, 67.5), 21]]


func _start_staff_bus_home() -> void:
	for entry in _staff_bus_people():
		var person: Dictionary = entry[0]
		if person.is_empty():
			continue
		person["bus_state"] = "waiting"
		person["bus_kind"] = ""
		# the janitor's "home" is a bool, but the inspector's
		# "home" is his home position; never overwrite the latter,
		# or reopening assigns a bool to his position and the
		# Godot debugger breaks on the error
		if person.get("home") is bool:
			person["home"] = false
		(person["root"] as Node3D).visible = true


func _update_staff_bus(delta: float) -> void:
	for entry in _staff_bus_people():
		var person: Dictionary = entry[0]
		if person.is_empty():
			continue
		var root := person["root"] as Node3D
		var state := String(person.get("bus_state", ""))
		if state == "waiting":
			var goal: Vector3 = entry[2]
			var to_goal := goal - root.position
			to_goal.y = 0
			if to_goal.length() > 0.4:
				var dir := to_goal.normalized()
				root.position += dir * 3.4 * delta
				root.rotation.y = lerp_angle(root.rotation.y,
					atan2(dir.x, dir.z), delta * 5.0)
				_animate_npc(person, delta, 3.4)
			else:
				root.position = goal
				root.rotation.y = lerp_angle(root.rotation.y,
					PI / 2.0, delta * 5.0)
				(person["arm_l"] as Node3D).rotation.x = 0.0
				(person["arm_r"] as Node3D).rotation.x = 0.0
				(person["leg_l"] as Node3D).rotation.x = 0.0
				(person["leg_r"] as Node3D).rotation.x = 0.0
		elif state == "aboard":
			var bus_node := _bus if String(person.get("bus_kind", "")) == "bus" else _route_bus
			root.position = bus_node.position + bus_node.transform.basis \
				* _bus_seat_position(int(entry[3]))
			root.rotation.y = bus_node.rotation.y


func _update_bus_boarding(node: Node3D, passengers: Array[int],
		just_alighted: Array[int], dest_i: int, last_stop_i: int,
		cooldown: float, delta: float) -> Array:
	# shared by both Thomas buses: everyone waiting at the stop
	# boards, including people who arrive after the bus stopped
	# (at closing time visitors reach the stop one after another)
	cooldown = maxf(cooldown - delta, 0.0)
	var near_a_stop := false
	for stop_pos in BUS_STOPS:
		if node.position.distance_to(stop_pos) < 15.0:
			near_a_stop = true
	if not near_a_stop:
		last_stop_i = -1
		just_alighted.clear()
	if absf(_vehicle_speed) < 0.5 and cooldown <= 0.0:
		for stop_i in BUS_STOPS.size():
			var stop: Vector3 = BUS_STOPS[stop_i]
			if node.position.distance_to(stop) >= 12.0:
				continue
			var waiting: Array[int] = []
			for ni in _npcs.size():
				if ni in passengers or ni in _bus_passengers \
						or ni in _route_bus_passengers \
						or ni in just_alighted:
					continue
				var nroot := _npcs[ni]["root"] as Node3D
				if nroot.visible \
						and nroot.position.distance_to(stop) < 22.0:
					waiting.append(ni)
			var wants_here: Array[int] = []
			# arriving at the bus's destination: everyone aboard
			# gets off there, as the destination says
			var at_destination := stop_i == dest_i and stop_i != last_stop_i
			for pi in passengers:
				if at_destination or int(_npcs[pi].get("bus_dest", dest_i)) == stop_i:
					wants_here.append(pi)
			var alighting := not wants_here.is_empty() \
				or (_getoff_pressed and not passengers.is_empty())
			if stop_i == last_stop_i and waiting.is_empty() \
					and not alighting:
				break
			last_stop_i = stop_i
			var alighted: Array[int] = []
			if alighting:
				var leaving: Array[int] = wants_here.duplicate()
				if leaving.is_empty():
					leaving.append(passengers[0])
				for pi in leaving:
					var proot := _npcs[pi]["root"] as Node3D
					proot.position = stop + Vector3(2.5, 0,
						float(alighted.size() % 5) * 0.8)
					_npcs[pi]["area"] = stop_i
					_npcs[pi]["walk_route"] = _bus_alight_route(stop_i)
					_npcs[pi]["route"] = []
					_npcs[pi]["exited"] = false
					_npcs[pi]["wait"] = 0.0
					alighted.append(pi)
				for pi in leaving:
					passengers.erase(pi)
				if at_destination and not leaving.is_empty():
					_bus_chat_queue.append(
						"💬 お客さん「%sに着きました。降ります」（%d人）" % [
							BUS_DESTS[stop_i], leaving.size()])
				just_alighted.clear()
				just_alighted.append_array(alighted)
				_getoff_pressed = false
				_getoff_t = 0.0
			var boarded := 0
			var dest_counts := {}
			for ni in waiting:
				if passengers.size() >= BUS_GUEST_CAPACITY:
					break
				passengers.append(ni)
				boarded += 1
				# each passenger says where they get off: closing-time
				# riders head for town, others pick another stop
				var want := 0 if int(_npcs[ni].get("bus_waiting", -1)) >= 0 \
					else 3 if (_closing or _closed) \
					and int(_npcs[ni].get("bus_queue", -1)) >= 0 \
					else (stop_i + 1 + _rng.randi() % 4) % 5
				if want == stop_i:
					want = (stop_i + 1) % 5
				_npcs[ni]["bus_dest"] = want
				_npcs[ni]["bus_waiting"] = -1
				_buy_bus_ticket(ni, stop_i, want)
				_npcs[ni]["bus_ticket"] = false
				_npcs[ni]["bus_reminded"] = false
				dest_counts[want] = int(dest_counts.get(want, 0)) + 1
			for entry in _staff_bus_people():
				var person: Dictionary = entry[0]
				if person.is_empty():
					continue
				var proot := person["root"] as Node3D
				if stop_i == 0 and String(person.get("bus_state", "")) == "waiting" \
						and proot.position.distance_to(entry[2]) < 1.0:
					person["bus_state"] = "aboard"
					person["bus_kind"] = "bus" if node == _bus else "route_bus"
					_bus_chat_queue.append(
						"💬 %s「切符を買いました。まち駅で降ります」" % entry[1])
				elif stop_i == 3 and String(person.get("bus_state", "")) == "aboard" \
						and String(person.get("bus_kind", "")) == ("bus" if node == _bus else "route_bus"):
					person["bus_state"] = "done"
					proot.position = BUS_STOPS[3] + Vector3(2.5, 0,
						float(int(entry[3]) - 20) * 1.2)
			for want in dest_counts:
				var count := int(dest_counts[want])
				_bus_chat_queue.append(
					"💬 お客さん「%sで降ります」%s" % [BUS_DESTS[want],
						"（%d人）" % count if count > 1 else ""])
			if boarded > 0 or not alighted.is_empty():
				cooldown = 6.0
			if boarded > 0:
				_show_prompt("💬 お客さん%d人、全員乗り終わりました。出発できます" \
					% boarded, 5.0)
				_play_sfx("chime", -6.0)
			elif not alighted.is_empty():
				_show_prompt("🚌 %sに着きました。お客さんが降りました" \
					% BUS_DESTS[stop_i], 4.0)
				_play_sfx("chime", -6.0)
			break
	return [last_stop_i, cooldown]


func _bus_dest_reminders(node: Node3D, passengers: Array[int]) -> void:
	# while the player drives, passengers speak up near their stop
	if absf(_vehicle_speed) <= 2.0:
		return
	var counts := {}
	for pi in passengers:
		var want := int(_npcs[pi].get("bus_dest", -1))
		if want < 0:
			continue
		var dist := node.position.distance_to(BUS_STOPS[want])
		if dist > 140.0:
			_npcs[pi]["bus_reminded"] = false
		elif dist < 70.0 and not bool(_npcs[pi].get("bus_reminded", false)):
			_npcs[pi]["bus_reminded"] = true
			counts[want] = int(counts.get(want, 0)) + 1
	for want in counts:
		var count := int(counts[want])
		_bus_chat_queue.append(
			"💬 お客さん「%sで降ります。止まってください」%s" % [
				BUS_DESTS[want],
				"（%d人）" % count if count > 1 else ""])


func _update_vehicle(delta: float) -> void:
	var node := _vehicle_node(_vehicle_kind)
	var input := _read_move_input()
	if _autotest and _vehicle_test_input != Vector2.ZERO:
		input = _vehicle_test_input
	var max_speed := 32.0 if _vehicle_kind == "car" else 26.0 \
		if _vehicle_kind == "bus" else 22.0 \
		if _vehicle_kind == "route_bus" else 21.0
	if input.y > 0.1:
		_vehicle_speed = move_toward(_vehicle_speed, max_speed,
			(16.0 if _vehicle_kind == "car" else 6.0 \
			if _vehicle_kind == "bus" else 5.0 \
			if _vehicle_kind == "route_bus" else 9.0) * delta)
	elif input.y < -0.1:
		_vehicle_speed = move_toward(_vehicle_speed, -6.0, 11.0 * delta)
	else:
		_vehicle_speed = move_toward(_vehicle_speed, 0.0, 5.0 * delta)
	if absf(_vehicle_speed) > 0.3:
		node.rotation.y -= input.x * 1.5 * delta \
			* signf(_vehicle_speed) * clampf(absf(_vehicle_speed) / 6.0, 0.3, 1.0)
	var forward := node.transform.basis.z
	forward.y = 0.0
	node.position += forward.normalized() * _vehicle_speed * delta
	node.position.x = clampf(node.position.x, -340.0, 340.0)
	node.position.z = clampf(node.position.z, -460.0, 2060.0)
	# 西町トンネル walls stop vehicles too. The three emergency
	# parking bays are widened alcoves they can pull into, and
	# the emergency exit at the back of each bay stays usable.
	var in_tunnel_bay := false
	for bay_z in [500.0, 1004.0, 1500.0]:
		if absf(node.position.z - bay_z) <= 15.0 \
				and node.position.x > -87.6 \
				and node.position.x < -79.0:
			in_tunnel_bay = true
			node.position.x = minf(node.position.x, -82.0)
			node.position.z = clampf(node.position.z,
				bay_z - 13.5, bay_z + 13.5)
	if node.position.z > 118.0 and node.position.z < 1958.0 \
			and node.position.x > -99.0 and node.position.x < -85.0 \
			and not in_tunnel_bay \
			and absf(node.position.z - 500.0) > 3.5 \
			and absf(node.position.z - 1004.0) > 3.5 \
			and absf(node.position.z - 1500.0) > 3.5:
		node.position.x = clampf(node.position.x, -96.4, -87.6)
	node.position.y = move_toward(node.position.y,
		_ground_height(node.position), delta * 14.0)
	# drive-through ticket at the park entrance: passing the gate
	# in a car/motorcycle buys a ticket without getting out
	if node.position.z > 62.0:
		_drive_ticket_done = false
	if not _drive_ticket_done and absf(node.position.x) < 7.0 \
			and node.position.z > 48.0 and node.position.z < 56.0:
		_drive_ticket_done = true
		_ticket_count += 1
		_update_items_label()
		_play_sfx("chime", -6.0)
		_show_prompt("🎫 入口でチケットを買いました（車に乗ったまま）", 3.5)
	if _vehicle_kind == "car":
		_player.global_position = node.position \
			+ node.transform.basis * CAR_SEATS[0]
		var guest_seat0 := 2 if _kenta_in_car else 1
		for j in _car_passengers.size():
			var npc_root := _npcs[_car_passengers[j]]["root"] as Node3D
			npc_root.position = node.position \
				+ node.transform.basis * CAR_SEATS[guest_seat0 + j]
			npc_root.rotation.y = node.rotation.y
	elif _vehicle_kind == "bus":
		if _bus_door != null:
			var door_open := false
			if absf(_vehicle_speed) < 0.5:
				for stop_i in BUS_STOPS.size():
					var stop: Vector3 = BUS_STOPS[stop_i]
					if node.position.distance_to(stop) < 12.0:
						# open for people waiting here, and for
						# passengers getting off (button pressed
						# or this stop is the chosen destination)
						if not _bus_passengers.is_empty() and \
								(_getoff_pressed or stop_i == _bus_dest_i):
							door_open = true
						for ni in _npcs.size():
							if ni in _bus_passengers:
								continue
							var nroot := _npcs[ni]["root"] as Node3D
							if nroot.visible and nroot.position.distance_to(stop) < 22.0:
								door_open = true
								break
						break
			_bus_door.position.z = 1.7 if door_open else 2.6
		var boarding := _update_bus_boarding(node, _bus_passengers,
			_bus_just_alighted, _bus_dest_i, _bus_last_stop_i,
			_bus_stop_cooldown, delta)
		_bus_last_stop_i = int(boarding[0])
		_bus_stop_cooldown = float(boarding[1])
		_bus_dest_reminders(node, _bus_passengers)
		if not _bus_passengers.is_empty() and absf(_vehicle_speed) > 2.0:
			_getoff_t += delta
			if _getoff_t > 14.0:
				_getoff_t = 0.0
				_getoff_pressed = true
				_show_prompt("💬 ピンポーン！お客さんが降りますボタンを押しました。次のバス停で止まってください", 5.0)
				_play_sfx("chime", -6.0)
		for j in _bus_passengers.size():
			var proot2 := _npcs[_bus_passengers[j]]["root"] as Node3D
			proot2.position = node.position + node.transform.basis \
				* _bus_guest_seat_position(j)
			proot2.rotation.y = node.rotation.y
		# the player is the bus driver, front-left seat
		_player.global_position = node.position \
			+ node.transform.basis * Vector3(-0.65, 0.95, 3.6)
	elif _vehicle_kind == "route_bus":
		var route_boarding := _update_bus_boarding(node,
			_route_bus_passengers, _route_bus_just_alighted,
			_route_dest_i, _route_bus_last_stop_i,
			_route_bus_stop_cooldown, delta)
		_route_bus_last_stop_i = int(route_boarding[0])
		_route_bus_stop_cooldown = float(route_boarding[1])
		_bus_dest_reminders(node, _route_bus_passengers)
		if not _route_bus_passengers.is_empty() \
				and absf(_vehicle_speed) > 2.0:
			_getoff_t += delta
			if _getoff_t > 14.0:
				_getoff_t = 0.0
				_getoff_pressed = true
				_show_prompt("💬 ピンポーン！お客さんが降りますボタンを押しました。次のバス停で止まってください", 5.0)
				_play_sfx("chime", -6.0)
		for j in _route_bus_passengers.size():
			var rroot := _npcs[_route_bus_passengers[j]]["root"] as Node3D
			rroot.position = node.position + node.transform.basis \
				* _bus_guest_seat_position(j)
			rroot.rotation.y = node.rotation.y
		# the player is the route-bus driver too, front-left seat
		_player.global_position = node.position \
			+ node.transform.basis * Vector3(-0.65, 0.95, 3.35)
	else:
		_player.global_position = node.position + Vector3(0, 0.75, 0)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_visual.rotation.y = node.rotation.y


func _garage_elevator() -> bool:
	# ride to every floor of the six-storey garage, one press per floor
	var pos := _player.global_position
	if absf(pos.x - 36.0) > 3.5 or absf(pos.z - 1990.0) > 4.0:
		return false
	var floor_now := clampi(int(round(pos.y / 3.4)) + 1, 1, 6)
	var next_floor := floor_now + 1
	if next_floor > 6:
		next_floor = 1
	var y := float(next_floor - 1) * 3.4 + 0.25
	_player.global_position = Vector3(36, y, 1988)
	_show_prompt("🛗 %dかいに着きました%s" % [next_floor,
		"。観光バスがあります" if next_floor == 6 else ""], 3.0)
	_play_sfx("chime", -8.0)
	return true


func _underground_entrance() -> bool:
	var pos := _player.global_position
	if pos.y < -4.0 and absf(pos.x - 34.0) < 16.0 \
			and absf(pos.z - 58.0) < 14.0:
		_player.global_position = Vector3(8, 0.2, 58)
		_show_prompt("地上に戻りました", 2.5)
		return true
	if pos.x > 4.0 and pos.x < 20.0 and absf(pos.z - 58.0) < 9.0 \
			and pos.y > -2.0:
		_player.global_position = Vector3(24, -7.8, 58)
		_show_prompt("🚌 地下駐車場です。E/Yで地上へ戻れます", 3.5)
		_play_sfx("chime", -8.0)
		return true
	return false


func _build_bbq() -> void:
	# portable barbecue set, put out anywhere at night with ; key
	_bbq = Node3D.new()
	_bbq.visible = false
	add_child(_bbq)
	# grill body and legs
	_box(_bbq, Vector3(1.5, 0.35, 0.95), Vector3(0, 0.62, 0),
		Color(0.22, 0.22, 0.25))
	for lx in [-0.62, 0.62]:
		for lz in [-0.36, 0.36]:
			_cylinder(_bbq, 0.045, 0.55, Vector3(lx, 0.28, lz),
				Color(0.45, 0.47, 0.5))
	# glowing charcoal and grill bars
	for i in 7:
		var coal := _sphere(_bbq, 0.11,
			Vector3(-0.55 + float(i % 4) * 0.36, 0.82,
				-0.22 + float(i / 4) * 0.42),
			Color(1.0, 0.42, 0.12))
		coal.material_override = _mat(Color(1.0, 0.42, 0.12), true)
	for i in 6:
		_box(_bbq, Vector3(1.42, 0.035, 0.045),
			Vector3(0, 0.92, -0.38 + float(i) * 0.15),
			Color(0.65, 0.67, 0.7))
	# meat, corn and peppers on the grill
	_bbq_meats.clear()
	var foods := [
		[Vector3(-0.48, 0.99, -0.2), Color(0.72, 0.3, 0.22)],
		[Vector3(-0.1, 0.99, 0.12), Color(0.78, 0.36, 0.24)],
		[Vector3(0.3, 0.99, -0.18), Color(0.68, 0.28, 0.2)],
		[Vector3(0.55, 0.99, 0.2), Color(0.95, 0.78, 0.25)],
		[Vector3(-0.35, 0.99, 0.28), Color(0.3, 0.7, 0.32)],
		[Vector3(0.12, 0.99, -0.32), Color(0.85, 0.3, 0.25)],
	]
	for food in foods:
		var piece := _box(_bbq, Vector3(0.34, 0.1, 0.2),
			food[0], food[1])
		piece.rotation.y = 0.4
		_bbq_meats.append(piece)
	# warm light, smoke and a sign
	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.5, 0)
	light.light_color = Color(1.0, 0.62, 0.3)
	light.light_energy = 1.6
	light.omni_range = 7.0
	_bbq.add_child(light)
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(0, 1.05, 0)
	smoke.amount = 24
	smoke.lifetime = 2.4
	smoke.direction = Vector3(0.25, 1, 0)
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.7
	smoke.initial_velocity_max = 1.2
	smoke.scale_amount_min = 0.14
	smoke.scale_amount_max = 0.3
	smoke.color = Color(0.85, 0.87, 0.9, 0.55)
	_bbq.add_child(smoke)
	_sign("🍖 バーベキュー", Vector3(0, 2.0, 0),
		Color(0.9, 0.45, 0.2), _bbq, 0.8)
	# picnic sheet and a cooler beside the grill
	_box(_bbq, Vector3(2.6, 0.05, 2.0), Vector3(0, 0.03, 1.55),
		Color(0.85, 0.35, 0.35))
	_box(_bbq, Vector3(0.65, 0.5, 0.45), Vector3(1.15, 0.28, 0.75),
		Color(0.3, 0.6, 0.9))


func _toggle_bbq() -> void:
	if _bbq.visible:
		_bbq.visible = false
		_show_prompt("🍖 バーベキューをしまいました", 2.5)
		return
	if _day_phase != 2:
		_show_prompt("🍖 バーベキューは夜（19時〜朝6時50分）にできます", 3.5)
		return
	if _state != "play" or _vehicle_kind != "" or _in_bus_kind != "":
		_show_prompt("🍖 歩いているときにバーベキューを出せます", 3.0)
		return
	var forward := -_player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var pos := _player.global_position + forward * 1.9
	pos.y = _player.global_position.y - 0.2
	_bbq.position = pos
	_bbq.rotation.y = atan2(forward.x, forward.z)
	_bbq.visible = true
	_bbq_eaten = 0
	for piece in _bbq_meats:
		piece.visible = true
	_play_sfx("chime", -6.0)
	_show_prompt("🍖 バーベキュー開始！ 近くでE/Yを押すと食べられます（;でしまう）", 5.0)


func _eat_bbq() -> bool:
	if not _bbq.visible or _state != "play" or _vehicle_kind != "":
		return false
	if _player.global_position.distance_to(_bbq.position) > 2.6:
		return false
	for piece in _bbq_meats:
		if piece.visible:
			piece.visible = false
			_bbq_eaten += 1
			_play_sfx("chime", -4.0)
			var words := ["🍖 おいしい！", "🌽 あまい！",
				"🍖 ジューシー！", "🫑 シャキシャキ！",
				"🍖 もうひとつ！", "😋 ごちそうさま！"]
			_show_prompt(words[mini(_bbq_eaten - 1, words.size() - 1)]
				+ "（%d個目）" % _bbq_eaten, 3.0)
			return true
	# everything eaten: grill a fresh round
	for piece in _bbq_meats:
		piece.visible = true
	_bbq_eaten = 0
	_show_prompt("🍖 新しいお肉を焼きました！", 3.0)
	return true


func _board_or_exit() -> void:
	if _start_flight():
		return
	if _try_board_shinkansen():
		return
	if _eat_bbq():
		return
	if _try_bus_ticket_machine():
		return
	if _buy_model_train():
		return
	if _in_bus_kind != "" and _toggle_bus_interior():
		return
	if _garage_elevator():
		return
	if _toggle_bus_interior():
		return
	if _toggle_vehicle():
		return
	if _try_door_cock():
		return
	if _toggle_hide_seek():
		return
	if _toggle_toy_box():
		return
	if _open_christmas_gift():
		return
	if _try_omikuji():
		return
	if _toggle_hotel():
		return
	if _toggle_muse_home():
		return
	if _play_with_muse():
		return
	if _toggle_kenta_home():
		return
	if _talk_to_kenta():
		return
	if _toggle_train_toilet():
		return
	if _tower_floor_interaction():
		return
	if _ride_elevator():
		return
	if _pickup_homework():
		return
	if _toggle_crossover_switch():
		return
	if _station_gate_interaction():
		return
	var house_action := _house_interaction()
	if house_action == "enter":
		_enter_house()
		return
	if house_action == "exit":
		_exit_house()
		return
	if house_action == "bed":
		_sleep_in_bed()
		return
	if house_action == "bath":
		_in_bath = true
		_player.global_position = Vector3(33.8, 0.55, -415.8)
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		_play_sfx("chime", -8.0)
		_show_prompt("🛁 いい湯だな〜♪ E/Yでお風呂から出ます", 4.0)
		return
	if house_action == "desk":
		_start_homework()
		return
	if house_action == "homework":
		_show_homework_question()
		return
	if house_action == "bath_out":
		_in_bath = false
		_player.global_position = Vector3(36.4, 0.2, -415.8)
		_horiz = Vector3.ZERO
		_vy = 0.0
		_cam_snap = true
		_show_prompt("お風呂から出ました。さっぱり！", 2.5)
		return
	if _board_nishimachi():
		return
	if not _rail_emergency and _state == "play" \
			and _limited_boarding_place() != "" \
			and _limited_door_amount > 0.75:
		# a stopped train with open doors boards before the nearby
		# emergency button can swallow the same E/Y press
		if _board_limited():
			return
	if _press_emergency_button():
		return
	if _closed and _player.global_position.z < 64.0 and not _in_house:
		_reopen_park()
		return
	if _state == "driver":
		_toggle_rail_doors()
		return
	if _state == "limited_driver":
		_toggle_limited_doors()
		return
	if _state == "nishimachi_driver":
		if _nishimachi_speed > 0.1:
			_show_prompt("走っている間はドアを開けられません", 2.0)
		elif absf(_nishimachi_x + 30.0) > 1.5 \
				and absf(_nishimachi_x + 95.0) > 1.5:
			_show_prompt("駅に止まってからドアを開けてね", 2.0)
		else:
			_nishimachi_doors_open = not _nishimachi_doors_open
			_play_sfx("chime", -8.0)
			_show_prompt("ドアを開けました。Fで降りられます" \
				if _nishimachi_doors_open else "ドアを閉めました。Wで発車です", 3.0)
		return
	if _state == "nishimachi":
		if _nishimachi_dwell > 0.0:
			_exit_nishimachi()
		elif _nishimachi_cock_pulled and _nishimachi_speed <= 0.1:
			_emergency_exit_train()
		elif _quake_train_suspended() and _nishimachi_speed <= 0.1:
			_show_prompt("地震で止まっています。ドアの横の非常用ドアコックの近くでE/Yを引いてください", 3.5)
		else:
			_show_prompt("電車が走っています。駅に着くまで待ってね", 2.0)
		return
	if _state == "rail":
		if _rail_state == "dwell" and _rail_nearest_station() != "":
			_exit_railway()
		elif _rail_cock_pulled and _rail_speed <= 0.1:
			_emergency_exit_train()
		elif _quake_train_suspended() and _rail_speed <= 0.1:
			_show_prompt("地震で止まっています。ドアの横の非常用ドアコックの近くでE/Yを引いてください", 3.5)
		else:
			_show_prompt("電車が走っています。駅に着くまで待ってね", 2.0)
		return
	if _state == "limited":
		if _limited_state in ["depot", "town_north", "kouen_north", "park", "kouen_south", "town_south"] \
				and _limited_door_amount > 0.75:
			_exit_limited()
		elif _limited_cock_pulled and _limited_speed <= 0.1:
			_emergency_exit_train()
		elif _quake_train_suspended() and _limited_speed <= 0.1:
			_show_prompt("地震で止まっています。ドアの横の非常用ドアコックの近くでE/Yを引いてください", 3.5)
		else:
			_show_prompt("快速が走っています。着くまで待ってね", 2.0)
		return
	if _closing:
		if _board_limited():
			return
		if _board_railway():
			return
		_show_prompt("閉園中です。出口の外のゆうえんち駅へどうぞ", 2.0)
		return
	if _board_stopped_train():
		return
	if _board_limited():
		return
	if _limited_approaching_place() != "":
		_show_prompt("🚃 快速が来ます。ホームで待ってね", 3.0)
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
	# inside a locked stall, E/Y near the flush button flushes first
	var stall_now := _player_stall()
	if not stall_now.is_empty() and bool(stall_now["locked"]) \
			and _press_toilet_flush_button():
		return
	if _toggle_stall_lock():
		return
	if _press_toilet_flush_button():
		return
	if _toggle_toilet_door():
		return
	var playground_kind := _playground_near()
	if _quake_train_suspended() and (playground_kind != "" \
			or float(_nearest_attraction()["dist"]) \
				<= float(_nearest_attraction()["radius"])):
		_show_prompt("🔍 地震の点検中です。乗り物は止まっています", 3.0)
		return
	if playground_kind != "":
		_start_ride(playground_kind)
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
			if attraction["kind"] == "train" \
					and (_loco_depot_state != "ring" or _loco_derailed \
						or _loco_trial_run):
				var loco_text := "🚂 園内汽車は車庫を出発しています"
				if _loco_derailed:
					loco_text = "🚂 脱線のため、園内汽車には乗れません"
				elif _loco_trial_run:
					loco_text = "🚂 試運転中のため、園内汽車には乗れません"
				if _loco_rain_suspended:
					loco_text = "🚂 雨が強まったため、園内の機関車は運休です"
				elif _loco_depot_state == "returning":
					loco_text = "🚂 園内汽車は車庫に戻っています"
				elif _loco_depot_state == "depot":
					loco_text = "🚂 園内汽車は車庫でおやすみ中です"
				_show_prompt(loco_text, 3.5)
			else:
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
		"pg_swing":
			_ride_duration = 14.0
			_ride_return = Vector3(-54, 0.2, 91.6)
			_show_prompt("ブランコ！ E/Yでいつでも降りられます", 3.0)
		"pg_slide":
			_ride_duration = 7.0
			_ride_return = Vector3(-22, 0.2, 92.8)
			_show_prompt("すべり台！ 階段をのぼってシューッ", 3.0)
		"pg_trampoline":
			_ride_duration = 14.0
			_ride_return = Vector3(-54, 0.2, 123.8)
			_show_prompt("トランポリン！ ぴょんぴょん跳ねよう", 3.0)
		"pg_seesaw":
			_ride_duration = 14.0
			_ride_return = Vector3(-22, 0.2, 123.6)
			_show_prompt("シーソー！ ぎっこんばったん", 3.0)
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


# ---------------------------------------------------------------- weather
const WEATHER_ORDER := ["clear", "sunny", "cloudy", "rain", "heavy",
	"thunder", "disaster"]


func _weather_name(weather := "") -> String:
	match weather if weather != "" else _weather:
		"clear":
			return "☀️ 快晴"
		"sunny":
			return "🌤️ 晴れ"
		"cloudy":
			return "☁️ 曇り"
		"rain":
			return "🌧️ 雨"
		"heavy":
			return "🌧️ 大雨"
		"thunder":
			return "⛈️ 雷雨"
		"disaster":
			return "⚠️ 災害級の大雨"
	return _weather


func _weather_rain_amount() -> float:
	match _weather:
		"rain":
			return 0.3
		"heavy":
			return 0.65
		"thunder":
			return 0.85
		"disaster":
			return 1.0
	return 0.0


func _closing_text() -> String:
	var total := int(_closing_minutes)
	return "%d:%02d" % [total / 60, total % 60]


func _build_weather() -> void:
	# drifting clouds over the park and town; how many show and how dark
	# they are follows the weather
	for i in 18:
		var cloud := Node3D.new()
		cloud.position = Vector3(_rng.randf_range(-95, 95),
			_rng.randf_range(54, 76), _rng.randf_range(-75, 215))
		add_child(cloud)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1, 1, 1, 0.92)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		_cloud_mats.append(mat)
		for j in 4:
			var puff := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = _rng.randf_range(4.5, 8.0)
			mesh.height = mesh.radius * 2.0
			mesh.material = mat
			puff.mesh = mesh
			puff.position = Vector3((j - 1.5) * 5.2,
				_rng.randf_range(-0.8, 0.8), _rng.randf_range(-2.5, 2.5))
			puff.scale = Vector3(1.25, 0.34, 0.8)
			cloud.add_child(puff)
		_clouds.append(cloud)
	# rain follows the player so it falls wherever they are outdoors
	_rain = CPUParticles3D.new()
	_rain.amount = 1300
	_rain.lifetime = 1.1
	_rain.emitting = false
	_rain.local_coords = false
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(38, 1, 38)
	_rain.direction = Vector3(0.12, -1, 0.05)
	_rain.spread = 3.0
	_rain.initial_velocity_min = 24.0
	_rain.initial_velocity_max = 32.0
	_rain.gravity = Vector3.ZERO
	_rain.scale_amount_min = 0.8
	_rain.scale_amount_max = 1.25
	_rain.color = Color(0.72, 0.86, 1.0, 0.62)
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.028, 0.62, 0.028)
	rain_mesh.material = _mat(Color(0.72, 0.86, 1.0, 0.62))
	_rain.mesh = rain_mesh
	_rain.position = Vector3(0, 30, 44)
	add_child(_rain)
	# puddles appear on paths and streets while it rains
	var puddle_spots := [
		Vector3(0, 0.06, 32), Vector3(-8, 0.06, 18), Vector3(9, 0.06, 8),
		Vector3(-18, 0.06, 36), Vector3(20, 0.06, 28), Vector3(0, 0.06, 52),
		Vector3(-30, 0.06, 18), Vector3(30, 0.06, 18), Vector3(0, 0.06, -20),
		Vector3(-38, 0.06, 104), Vector3(0, 0.06, 1946), Vector3(18, 0.06, 1946),
		Vector3(-20, 0.06, 1966), Vector3(24, 0.06, 1966), Vector3(-46, 0.06, 1954),
		Vector3(28, 0.06, 1938),
	]
	for spot in puddle_spots:
		var puddle := _cylinder(self, _rng.randf_range(1.1, 2.0), 0.035,
			spot, Color(0.45, 0.65, 0.9, 0.72))
		puddle.scale.z = 0.62
		puddle.visible = false
		_puddles.append(puddle)
	_rain_player = AudioStreamPlayer.new()
	_rain_player.volume_db = -30.0
	add_child(_rain_player)


func _rain_loop_stream() -> AudioStreamWAV:
	var count := SFX_RATE * 3
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var level := 0.0
	for i in count:
		level = level * 0.72 + rng.randf_range(-1.0, 1.0) * 0.28
		samples[i] = level * 0.5
	# crossfade the ends so the loop does not click
	for i in 4000:
		var t := float(i) / 4000.0
		samples[i] = lerpf(samples[count - 4000 + i], samples[i], t)
	var stream := _wav(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	return stream


func _apply_weather_lighting() -> void:
	if _closing:
		return
	var sky := Color(0.42, 0.7, 0.95)
	var fog := Color(0.7, 0.85, 0.97)
	var factor := 1.0
	match _weather:
		"clear":
			sky = Color(0.24, 0.6, 1.0)
			fog = Color(0.62, 0.84, 1.0)
			factor = 1.12
		"cloudy":
			sky = Color(0.55, 0.62, 0.7)
			fog = Color(0.62, 0.68, 0.74)
			factor = 0.72
		"rain":
			sky = Color(0.38, 0.48, 0.6)
			fog = Color(0.5, 0.58, 0.66)
			factor = 0.6
		"heavy":
			sky = Color(0.28, 0.36, 0.48)
			fog = Color(0.42, 0.5, 0.58)
			factor = 0.5
		"thunder":
			sky = Color(0.2, 0.26, 0.38)
			fog = Color(0.34, 0.4, 0.5)
			factor = 0.44
		"disaster":
			sky = Color(0.2, 0.27, 0.38)
			fog = Color(0.34, 0.4, 0.48)
			factor = 0.46
	if _day_phase == 1:
		sky = sky.lerp(Color(0.98, 0.6, 0.4), 0.42)
		fog = fog.lerp(Color(0.95, 0.65, 0.48), 0.42)
	elif _day_phase == 2:
		sky = sky.lerp(Color(0.05, 0.08, 0.2), 0.8)
		fog = fog.lerp(Color(0.08, 0.11, 0.24), 0.8)
	elif _day_phase == 3:
		sky = sky.lerp(_base_sky, 0.85)
		fog = fog.lerp(_base_fog, 0.85)
	var env := world_env.environment
	env.background_color = sky
	env.fog_light_color = fog
	env.ambient_light_energy = _base_ambient * factor
	sun.light_energy = _base_sun_energy * factor
	sun.light_color = _base_sun_color.lerp(Color(0.75, 0.8, 0.88),
		1.0 - clampf(factor, 0.0, 1.0))
	if _night_stars != null:
		_night_stars.visible = _day_phase == 2 \
			and _weather in ["clear", "sunny"]
	if not _closed:
		var lights := 0.0
		if _day_phase == 2:
			lights = 1.0
		elif _day_phase == 1:
			lights = 0.7
		elif _day_phase == 3:
			lights = lerpf(0.9, 0.15, clampf(
				(fmod(_park_minutes, 1440.0) - 410.0) / 40.0, 0.0, 1.0))
		match _weather:
			"cloudy":
				lights = maxf(lights, 0.3)
			"rain":
				lights = maxf(lights, 0.6)
			"heavy", "thunder", "disaster":
				lights = 1.0
		_set_park_lights(lights)


func _claim_login_bonus(date_override := "") -> String:
	# one rotating item per calendar day, saved across launches
	var today := Time.get_date_dict_from_system()
	var date_key := date_override if date_override != "" else \
		"%04d-%02d-%02d" % [today["year"], today["month"], today["day"]]
	var cfg := ConfigFile.new()
	cfg.load(_login_bonus_path)
	if String(cfg.get_value("bonus", "last_date", "")) == date_key:
		_login_item_text = String(cfg.get_value("bonus", "today_item", ""))
		_login_stored = bool(cfg.get_value("bonus", "stored", false))
		_show_login_item()
		_update_items_label()
		_show_login_table(cfg, int(cfg.get_value("bonus", "total_days", 0)),
			int(cfg.get_value("bonus", "streak", 0)))
		return ""
	var total := int(cfg.get_value("bonus", "total_days", 0)) + 1
	# yesterday from today's local date at noon UTC, so launching
	# before 9am JST does not skip a day in the streak count
	var yesterday := Time.get_date_dict_from_unix_time(
		Time.get_unix_time_from_datetime_string(date_key + "T12:00:00")
		- 86400)
	var yesterday_key := "%04d-%02d-%02d" % [
		yesterday["year"], yesterday["month"], yesterday["day"]]
	var streak := int(cfg.get_value("bonus", "streak", 0)) + 1 \
		if String(cfg.get_value("bonus", "last_date", "")) == yesterday_key \
		or date_override != "" else 1
	var item: Array = LOGIN_ITEMS[(total - 1) % LOGIN_ITEMS.size()]
	_login_item_text = "%s %s" % [item[0], item[1]]
	cfg.set_value("bonus", "last_date", date_key)
	cfg.set_value("bonus", "total_days", total)
	cfg.set_value("bonus", "streak", streak)
	cfg.set_value("bonus", "today_item", _login_item_text)
	cfg.set_value("bonus", "stored", false)
	_login_stored = false
	cfg.set_value("items", String(item[1]),
		int(cfg.get_value("items", String(item[1]), 0)) + 1)
	cfg.save(_login_bonus_path)
	_show_login_item()
	_show_prompt("🎁 ログインボーナス！ %s をもらったよ（%d日目・%d日連続）"
		% [_login_item_text, total, streak], 8.0)
	_play_sfx("chime", -4.0)
	_update_items_label()
	_show_login_table(cfg, total, streak)
	return _login_item_text


func _apply_gift_opened(gift: Dictionary) -> void:
	gift["opened"] = true
	for ribbon in gift["ribbons"]:
		(ribbon as MeshInstance3D).visible = false
	var gift_box := gift["box"] as MeshInstance3D
	gift_box.scale = Vector3(1.15, 0.45, 1.15)
	gift_box.position.y = 0.18
	(gift["item_sign"] as Label3D).visible = true


func _opened_gift_count() -> int:
	var count := 0
	for gift in _christmas_gifts:
		if bool(gift["opened"]):
			count += 1
	return count


func _update_gift_sign() -> void:
	if _christmas_gift_sign == null:
		return
	var opened := _opened_gift_count()
	if opened >= _christmas_gifts.size():
		_christmas_gift_sign.text = "🎄 プレゼントはぜんぶあけたよ"
	elif opened > 0:
		_christmas_gift_sign.text = "🎁 プレゼント E/Yであける（%d/%d）" % \
			[opened, _christmas_gifts.size()]
	else:
		_christmas_gift_sign.text = "🎁 プレゼント E/Yであける"


func _open_christmas_gift() -> bool:
	# the five presents under the Christmas tree can be opened with E/Y;
	# what was inside stays shown above the box, saved for this year
	if _state != "play" or _in_house:
		return false
	var nearest: Dictionary = {}
	var nearest_dist := 2.8
	var nearest_opened: Dictionary = {}
	var nearest_opened_dist := 2.8
	for gift in _christmas_gifts:
		var dist := _player.global_position.distance_to(gift["pos"])
		if bool(gift["opened"]):
			if dist < nearest_opened_dist:
				nearest_opened = gift
				nearest_opened_dist = dist
		elif dist < nearest_dist:
			nearest = gift
			nearest_dist = dist
	if nearest.is_empty():
		nearest = nearest_opened
	if nearest.is_empty():
		return false
	var item: Array = nearest["item"]
	if bool(nearest["opened"]):
		_show_prompt("🎁 %s %sが入っていたよ（%d/%d）" % [item[0], item[1],
			_opened_gift_count(), _christmas_gifts.size()], 3.5)
		return true
	_apply_gift_opened(nearest)
	var opened_indices: Array = []
	for gi in _christmas_gifts.size():
		if bool(_christmas_gifts[gi]["opened"]):
			opened_indices.append(gi)
	var cfg := ConfigFile.new()
	cfg.set_value("gifts", "year", _park_year)
	cfg.set_value("gifts", "opened", opened_indices)
	cfg.save(_christmas_gift_path)
	_update_gift_sign()
	_play_sfx("chime", -4.0)
	if opened_indices.size() >= _christmas_gifts.size():
		_launch_fireworks()
		_show_prompt("🎄 メリークリスマス！ %s %sも入っていたよ。ぜんぶあけたね！" \
			% [item[0], item[1]], 7.0)
	else:
		_show_prompt("🎁 あけた！ %s %sが入っていたよ（%d/%d）" % [item[0],
			item[1], opened_indices.size(), _christmas_gifts.size()], 5.0)
	return true


func _omikuji_date_key(date_override := "") -> String:
	# same calendar-day key as the login bonus
	if date_override != "":
		return date_override
	var today := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [today["year"], today["month"], today["day"]]


func _update_omikuji_sign() -> void:
	if _omikuji_sign == null:
		return
	var cfg := ConfigFile.new()
	cfg.load(_omikuji_path)
	if String(cfg.get_value("omikuji", "date", "")) == _omikuji_date_key():
		_omikuji_sign.text = "🎍 きょうのおみくじ「%s」" % \
			String(cfg.get_value("omikuji", "fortune", ""))
	else:
		_omikuji_sign.text = "🎍 おみくじ E/Yでひく（1日1回）"


func _try_omikuji(date_override := "") -> bool:
	# draw today's おみくじ at the 初詣 spot; one draw per calendar day,
	# pressing again the same day just shows the same fortune. No 凶:
	# the worst result is 末吉, so it stays kind for small children.
	if _state != "play" or _in_house:
		return false
	if _player.global_position.distance_to(OMIKUJI_POS) > 2.8:
		return false
	var date_key := _omikuji_date_key(date_override)
	var cfg := ConfigFile.new()
	cfg.load(_omikuji_path)
	if String(cfg.get_value("omikuji", "date", "")) == date_key:
		var saved_index := clampi(int(cfg.get_value("omikuji", "index", 3)),
			0, OMIKUJI_FORTUNES.size() - 1)
		var saved: Array = OMIKUJI_FORTUNES[saved_index]
		_show_prompt("🎍 きょうのおみくじは「%s」だよ（明日また引けるよ）"
			% saved[0], 6.0)
		_play_sfx("chime", -8.0)
		return true
	var index := _omikuji_force_index if _omikuji_force_index >= 0 \
		else randi() % OMIKUJI_FORTUNES.size()
	index = clampi(index, 0, OMIKUJI_FORTUNES.size() - 1)
	var fortune: Array = OMIKUJI_FORTUNES[index]
	cfg.set_value("omikuji", "date", date_key)
	cfg.set_value("omikuji", "fortune", String(fortune[0]))
	cfg.set_value("omikuji", "index", index)
	cfg.save(_omikuji_path)
	_update_omikuji_sign()
	if index == 0:
		_launch_fireworks()  # 大吉 only; prompt after, so it stays readable
	_play_sfx("chime", -4.0)
	_show_prompt("🎍 おみくじ「%s」！ %s" % [fortune[0], fortune[1]], 7.0)
	return true


func _toggle_toy_box() -> bool:
	# put today's login-bonus item into the toy box in the kids' room,
	# or take it back out; the collection table shows what is inside
	if not _in_house or _state != "play":
		return false
	if _player.global_position.distance_to(
			Vector3(33.7, 4.45, -415.1)) > 3.2:
		return false
	var cfg := ConfigFile.new()
	cfg.load(_login_bonus_path)
	if _login_item_text == "":
		_show_prompt("🧸 おもちゃ箱：ログインボーナスのアイテムをしまえます", 4.0)
	else:
		_login_stored = not _login_stored
		cfg.set_value("bonus", "stored", _login_stored)
		cfg.save(_login_bonus_path)
		_show_prompt("🧸 %sをおもちゃ箱に%s" % [_login_item_text,
			"しまいました" if _login_stored else "から出しました"], 4.0)
		_play_sfx("chime", -6.0)
	if _toy_box_sign != null:
		_toy_box_sign.text = "おもちゃばこ E/Yで%s" % \
			("出す" if _login_stored else "しまう")
	_show_login_item()
	_update_items_label()
	_show_login_table(cfg, int(cfg.get_value("bonus", "total_days", 0)),
		int(cfg.get_value("bonus", "streak", 0)))
	return true


func _show_login_table(cfg: ConfigFile, total: int, streak: int) -> void:
	if _login_table_panel == null:
		return
	var today_index := (total - 1) % LOGIN_ITEMS.size() if total > 0 else -1
	var lines := ["🎁 ログインボーナス表", ""]
	for i in LOGIN_ITEMS.size():
		var item: Array = LOGIN_ITEMS[i]
		var count := int(cfg.get_value("items", String(item[1]), 0))
		lines.append("%s %d日目　%s %s　×%d" % [
			"▶" if i == today_index else "　", i + 1,
			item[0], item[1], count])
	lines.append("")
	lines.append("通算 %d日目・%d日連続" % [total, streak])
	_login_table_label.text = "\n".join(lines)
	_login_table_panel.visible = true
	_login_table_timer = 10.0


func _show_login_item() -> void:
	if _login_item_text == "" or _visual == null:
		return
	if _login_item_label == null:
		_login_item_label = Label3D.new()
		_login_item_label.position = Vector3(-0.75, 2.35, 0)
		_login_item_label.font_size = 128
		_login_item_label.pixel_size = 0.004
		_login_item_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_visual.add_child(_login_item_label)
	_login_item_label.text = _login_item_text.split(" ")[0]
	_login_item_label.visible = not _login_stored


func _update_items_label() -> void:
	if _items_label == null:
		return
	_items_label.text = "持ち物：📱 スマホ　%s 傘%s　🏳️ 白旗%s　🚩 赤旗%s　🚃 鉄道カード　🚒 消火ホース%s%s" % [
		"☂️" if _umbrella_open else "🌂",
		"（開）" if _umbrella_open else "",
		"（振っています）" if _flag_mode == 1 else "",
		"（振っています）" if _flag_mode == 2 else "",
		"（出しています）" if _hose_out else "（4キー）",
		"　🎫 切符×%d" % _ticket_count if _ticket_count > 0 else ""] \
		+ ("　🚃 鉄道模型×%d" % _model_train_count
			if _model_train_count > 0 else "") \
		+ ("　🎁 " + _login_item_text
			+ ("（おもちゃ箱）" if _login_stored else "")
			if _login_item_text != "" else "")


func _cycle_flag() -> void:
	_flag_mode = (_flag_mode + 1) % 3
	if _player_flag != null:
		_player_flag.visible = _flag_mode != 0
	if _flag_cloth != null:
		_flag_cloth.material_override = _mat(
			Color(0.97, 0.97, 0.97) if _flag_mode == 1 else Color(0.9, 0.2, 0.18))
	_update_items_label()
	match _flag_mode:
		1:
			_show_prompt("🏳️ 白旗を振っています（降参！）", 2.5)
		2:
			_show_prompt("🚩 赤旗を振っています", 2.5)
		_:
			_show_prompt("旗をしまいました", 2.0)
	_play_sfx("chime", -10.0)


func _update_pose_labels() -> void:
	# during an earthquake the player copies the visitors, so the
	# pose labels and the open mouth (no tongue) stay hidden
	var shaking := _quake_stage == "shaking" and not _closing and not _closed
	if _oh_my_god_label != null:
		_oh_my_god_label.visible = _pose == "oh_my_god" and not shaking
	if _aa_label != null:
		_aa_label.visible = _pose == "aa" and not shaking
	if _good_job_label != null:
		_good_job_label.visible = _pose == "good_job" and not shaking
	if _good_job_thumb != null:
		_good_job_thumb.visible = _pose == "good_job" and not shaking
	if _oh_my_god_mouth != null:
		_oh_my_god_mouth.visible = _pose in ["oh_my_god", "aa"] and not shaking


func _toggle_pose(pose: String) -> void:
	_pose = "" if _pose == pose else pose
	_update_pose_labels()
	match _pose:
		"dogeza":
			_show_prompt("🙇 土下座しています（Zで立つ）", 2.5)
		"guard":
			_show_prompt("🙆 頭を守っています（Lで戻る）", 2.5)
		"oh_my_god":
			_show_prompt("😱 Oh my god!（0で戻る）", 2.5)
		"aa":
			_show_prompt("🙌 あー！（5で戻る）", 2.5)
		"good_job":
			_show_prompt("👍 よくやった！（Yで戻る）", 2.5)
		_:
			_show_prompt("ポーズをやめました", 2.0)
	_play_sfx("chime", -10.0)


func _set_umbrella(open: bool, announce := false) -> void:
	_umbrella_open = open
	if _umbrella_canopy != null:
		_umbrella_canopy.visible = open
	# put away when not in use: no folded umbrella in hand
	if _umbrella_folded != null:
		_umbrella_folded.visible = false
	if _player_umbrella != null:
		_player_umbrella.visible = open
	_update_items_label()
	if announce:
		_show_prompt("☂️ 傘を開きました" if open else "🌂 傘を閉じました", 2.5)
		_play_sfx("chime", -10.0)


func _building_indoors(pos: Vector3) -> bool:
	# the railway model shop in front of the entrance
	if pos.x > 10.8 and pos.x < 25.2 and pos.z > 93.8 and pos.z < 105.2:
		return true
	# the three fire-station garages: [base x, base z, front sign]
	# the building spans x +-8 and local z -6..4; the entrance-front
	# and park stations face north (rotated PI), the town one south
	for station in [[50.0, 100.0, -1.0], [-38.0, 1052.0, -1.0],
			[-38.0, 1916.0, 1.0]]:
		var local_z: float = (pos.z - station[1]) * station[2]
		if absf(pos.x - station[0]) < 8.0 \
				and local_z > -6.0 and local_z < 4.0:
			return true
	return false


func _player_indoors() -> bool:
	if _in_bus_kind != "" or _vehicle_kind in ["bus", "route_bus", "car"]:
		return true
	if _in_house or _hotel_stage != "" or _tower_floor != "" \
			or _in_haunted or _in_muse_home or _in_kenta_home:
		return true
	if _state in ["rail", "driver", "limited", "limited_driver",
			"nishimachi", "nishimachi_driver", "shinkansen",
			"flight", "elevator"]:
		return true
	var pos := _player.global_position
	# hidden interiors and the 西町トンネル
	if pos.z < -380.0:
		return true
	if pos.z > 118.0 and pos.z < 1958.0 and pos.x > -99.0 and pos.x < -85.0:
		return true
	return _building_indoors(pos)


func _update_umbrella_indoors() -> void:
	var raining := _weather_rain_amount() > 0.0
	if _player_indoors():
		if _umbrella_open:
			_umbrella_auto_closed = true
			_set_umbrella(false)
	elif _umbrella_auto_closed:
		_umbrella_auto_closed = false
		if raining:
			_set_umbrella(true)
	# passengers and friends close theirs inside vehicles too
	for ni in _npcs.size():
		if _npcs[ni].has("umbrella"):
			(_npcs[ni]["umbrella"] as Node3D).visible = raining \
				and not ni in _bus_passengers \
				and not ni in _route_bus_passengers
	var friends_indoors := _in_bus_kind != "" \
		or _vehicle_kind in ["bus", "route_bus", "car"] \
		or _state in ["rail", "driver", "limited", "limited_driver",
			"nishimachi", "nishimachi_driver", "shinkansen",
			"flight", "elevator"] or _in_house
	if not _kenta.is_empty() and _kenta.has("umbrella"):
		(_kenta["umbrella"] as Node3D).visible = raining \
			and not friends_indoors
	for friend in _friends:
		if friend.has("umbrella"):
			(friend["umbrella"] as Node3D).visible = raining \
				and not friends_indoors
	# Muse too: following Muse closes hers in her room, in a bus
	# seat, on a train and inside the model shop / fire stations;
	# holiday Muse closes hers inside the model shop she buys in
	var muse_indoors := _in_bus_kind != "" \
		or _vehicle_kind in ["bus", "route_bus"] \
		or _state in ["rail", "driver", "limited", "limited_driver",
			"nishimachi", "nishimachi_driver", "shinkansen",
			"flight", "elevator"] or _in_house
	if _muse_umbrella != null:
		_muse_umbrella.visible = raining and _muse_following \
			and not _in_muse_home and not muse_indoors \
			and not _building_indoors(
				_muse_home_char.global_position)
	if _muse_holiday_umbrella != null:
		_muse_holiday_umbrella.visible = raining \
			and not _building_indoors(_muse_holiday.global_position)


func _set_weather(weather: String, announce := true) -> void:
	_weather = weather
	_weather_timer = 0.0
	_weather_next = _rng.randf_range(120.0, 240.0)
	_lightning_timer = _rng.randf_range(2.5, 6.0)
	var cloud_count := 7
	var cloud_color := Color(1, 1, 1, 0.92)
	match weather:
		"clear":
			cloud_count = 3
		"cloudy":
			cloud_count = 14
			cloud_color = Color(0.82, 0.85, 0.9, 0.95)
		"rain":
			cloud_count = 16
			cloud_color = Color(0.55, 0.6, 0.68, 0.97)
		"heavy":
			cloud_count = 18
			cloud_color = Color(0.42, 0.47, 0.56, 0.98)
		"thunder":
			cloud_count = 18
			cloud_color = Color(0.32, 0.36, 0.45, 0.98)
		"disaster":
			cloud_count = 18
			cloud_color = Color(0.24, 0.28, 0.37, 0.99)
	for i in _clouds.size():
		_clouds[i].visible = i < cloud_count
		_cloud_mats[i].albedo_color = cloud_color
	var rain_amount := _weather_rain_amount()
	if _rain != null:
		_rain.emitting = rain_amount > 0.0
		_rain.amount = maxi(1, int(1300.0 * rain_amount))
		_rain.direction = Vector3(0.12 + rain_amount * 0.22, -1, 0.05)
	for puddle in _puddles:
		puddle.visible = rain_amount > 0.0
		var base_scale := 0.75 + rain_amount * 0.65
		puddle.scale.x = base_scale
	for npc in _npcs:
		if npc.has("umbrella"):
			(npc["umbrella"] as Node3D).visible = rain_amount > 0.0
	if not _kenta.is_empty() and _kenta.has("umbrella"):
		(_kenta["umbrella"] as Node3D).visible = rain_amount > 0.0
	for friend in _friends:
		if friend.has("umbrella"):
			(friend["umbrella"] as Node3D).visible = rain_amount > 0.0
	_set_umbrella(rain_amount > 0.0 and not _player_indoors())
	_umbrella_auto_closed = rain_amount > 0.0 and _player_indoors()
	if _rain_player != null:
		if rain_amount > 0.0:
			if _rain_player.stream == null:
				_rain_player.stream = _rain_loop_stream()
			_rain_player.volume_db = lerpf(-30.0, -13.0, rain_amount)
			_rain_player.stream_paused = _muted
			if not _rain_player.playing:
				_rain_player.play()
		else:
			_rain_player.stop()
	_apply_weather_lighting()
	# strong rain suspends the garden locomotive: chat notice
	# and it returns to its depot until the rain eases
	if _loco_rain_too_strong() and not _loco_rain_suspended \
			and not _closing and not _closed:
		_loco_rain_suspended = true
		if _state == "ride" and _ride_kind == "train":
			_finish_ride()
		_bus_chat_queue.append(
			"💬 ❌ 雨が強まったため、園内の機関車は、運休でございます。車両基地に戻ります")
		_start_loco_return()
	elif not _loco_rain_too_strong() and _loco_rain_suspended:
		_loco_rain_suspended = false
		_resume_loco_after_rain()
	if weather == "disaster" and not _loco_disaster_stopped \
			and not _closing and not _closed:
		_loco_disaster_stopped = true
		_loco_rain_suspended = true
		if _state == "ride" and _ride_kind == "train":
			_finish_ride()
		_bus_chat_queue.append(
			"💬 ❌ 災害級の大雨のため、園内の機関車は停止しています")
	elif weather != "disaster" and _loco_disaster_stopped:
		_loco_disaster_stopped = false
		_bus_chat_queue.append(
			"💬 ⚠️ 運転再開をしました。遅れが発生しています")
		if _loco_rain_too_strong():
			_start_loco_return()
	if weather == "disaster" and not _early_closing \
			and not _closing and not _closed:
		# disaster rain: bring closing time forward and announce it
		if _park_minutes < 1020.0:
			_closing_minutes = 1080.0  # 18:00
		elif _park_minutes < 1320.0:
			_closing_minutes = ceilf((_park_minutes + 60.0) / 30.0) * 30.0
		else:
			_closing_minutes = minf(_park_minutes + 30.0, 1425.0)
		_closing_minutes = maxf(_closing_minutes, _park_minutes + 10.0)
		_early_closing = true
		_play_sfx("alert", -4.0)
		_show_prompt("⚠️ 災害級の大雨のため、本日は%sに閉園します" \
			% _closing_text(), 9.0)
	elif announce and _weather_train_delayed():
		_show_prompt("天気：%s　電車は約%d分遅れています（徐行運転）" % [
			_weather_name(), _weather_delay_minutes()], 5.0)
	elif announce:
		_show_prompt("天気：%s" % _weather_name(), 3.5)


func _cycle_weather() -> void:
	var index := WEATHER_ORDER.find(_weather)
	_weather_forecast.clear()
	_set_weather(WEATHER_ORDER[(index + 1) % WEATHER_ORDER.size()])


func _next_weather_from(current: String) -> String:
	var index := WEATHER_ORDER.find(current)
	var roll := _rng.randf()
	var step := 0
	if roll < 0.18:
		step = -2
	elif roll < 0.48:
		step = -1
	elif roll < 0.72:
		step = 1
	elif roll < 0.88:
		step = 2
	var next_index := clampi(index + step, 0, WEATHER_ORDER.size() - 1)
	if WEATHER_ORDER[next_index] == "disaster" \
			and not (current in ["heavy", "thunder"]
			and _rng.randf() < 0.3):
		next_index = WEATHER_ORDER.find("heavy")
	return WEATHER_ORDER[next_index]


func _ensure_weather_forecast() -> void:
	while _weather_forecast.size() < 3:
		var from := _weather_forecast[-1] \
			if not _weather_forecast.is_empty() else _weather
		_weather_forecast.append(_next_weather_from(from))


func _weather_forecast_text() -> String:
	_ensure_weather_forecast()
	var labels := ["このあと", "その次", "さらに"]
	var lines := ["🌦️ 天気予報　いま %s" % _weather_name()]
	var minutes := _park_minutes \
		+ maxf(_weather_next - _weather_timer, 0.0) / 60.0
	for i in _weather_forecast.size():
		var hh := (int(minutes) / 60) % 24
		var mm := int(minutes) % 60
		var day := "翌日" if minutes >= 1440.0 else ""
		lines.append("　%s %s%02d:%02dごろ %s" % [
			labels[i], day, hh, mm, _weather_name(_weather_forecast[i])])
		minutes += 3.0
	return "\n".join(lines)


func _random_weather() -> void:
	# follow the forecast shown on the smartphone
	_ensure_weather_forecast()
	_set_weather(_weather_forecast.pop_front())
	_ensure_weather_forecast()


func _reset_weather_for_new_day() -> void:
	_closing_minutes = 1440.0
	_early_closing = false
	_weather_forecast.clear()
	_set_weather("clear" if _rng.randf() < 0.4 else "sunny", false)


func _update_weather(delta: float) -> void:
	for cloud in _clouds:
		if not cloud.visible:
			continue
		cloud.position.x += delta * (1.2 + _weather_rain_amount() * 3.2)
		if cloud.position.x > 115.0:
			cloud.position.x = -115.0
	if _rain != null and _player != null:
		_rain.position = _player.global_position + Vector3(0, 26, 0)
	if _weather == "thunder" and not _closing and not _closed:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = _rng.randf_range(3.5, 8.0)
			_lightning_flash = 1.0
			_thunder_timer = _rng.randf_range(0.25, 0.8)
	if _lightning_flash > 0.0:
		_lightning_flash = maxf(_lightning_flash - delta * 5.0, 0.0)
		if _lightning_overlay != null:
			_lightning_overlay.color = Color(1, 1, 1,
				_lightning_flash * 0.38)
	if _thunder_timer >= 0.0:
		_thunder_timer -= delta
		if _thunder_timer < 0.0:
			_play_sfx("thunder", -3.0)
	if _autotest or _closing or _closed or _weather == "disaster":
		return
	_weather_timer += delta
	if _weather_timer >= _weather_next:
		_random_weather()


func _set_day_phase(phase: int, quiet := false) -> void:
	_day_phase = phase
	world_env.environment.fog_sky_affect = 0.12
	if _sun_disc != null and phase != 3:
		_sun_disc.visible = false
	match phase:
		0:
			_base_sky = Color(0.42, 0.7, 0.95)
			_base_fog = Color(0.7, 0.85, 0.97)
			_base_ambient = 0.72
			_base_sun_color = Color(1, 0.98, 0.94)
			_base_sun_energy = 0.95
			sun.rotation = Vector3(-0.9, -0.5, 0)
			if not quiet:
				_show_prompt("昼の遊園地", 1.6)
		1:
			_base_sky = Color(0.98, 0.6, 0.4)
			_base_fog = Color(0.95, 0.65, 0.48)
			_base_ambient = 0.58
			_base_sun_color = Color(1, 0.72, 0.5)
			_base_sun_energy = 0.95
			sun.rotation = Vector3(-0.32, -0.9, 0)
			if not quiet:
				_show_prompt("夕方の遊園地", 1.6)
		2:
			_base_sky = Color(0.05, 0.08, 0.2)
			_base_fog = Color(0.08, 0.11, 0.24)
			_base_ambient = 0.34
			_base_sun_color = Color(0.65, 0.75, 1.0)
			_base_sun_energy = 0.35
			sun.rotation = Vector3(-1.1, 0.6, 0)
			if not quiet:
				_show_prompt("夜の遊園地。ライトがきれいだね", 1.6)
		3:
			# sunrise from 6:50 to 7:30: sky and light brighten
			# gradually while the sun disc climbs in the east
			var t := clampf((fmod(_park_minutes, 1440.0) - 410.0) / 40.0,
				0.0, 1.0)
			_base_sky = Color(0.16, 0.18, 0.38).lerp(
				Color(0.98, 0.62, 0.38), minf(t * 1.6, 1.0)).lerp(
				Color(0.42, 0.7, 0.95), clampf((t - 0.55) / 0.45, 0.0, 1.0))
			_base_fog = Color(0.2, 0.2, 0.36).lerp(
				Color(0.95, 0.68, 0.5), t)
			_base_ambient = lerpf(0.36, 0.72, t)
			_base_sun_color = Color(1.0, 0.58, 0.3).lerp(
				Color(1, 0.98, 0.94), t)
			_base_sun_energy = lerpf(0.4, 0.95, t)
			sun.rotation = Vector3(lerpf(-0.06, -0.9, t),
				lerpf(0.95, -0.5, t), 0)
			if _sun_disc != null:
				_sun_disc.visible = true
				var base_pos := _player.global_position \
					if _player != null else Vector3.ZERO
				_sun_disc.global_position = base_pos + Vector3(260.0,
					lerpf(-6.0, 85.0, t), 0.0)
			if not quiet:
				_show_prompt("朝日が昇ってきました", 1.6)
	_apply_weather_lighting()

# ---------------------------------------------------------------- park clock / closing
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_request_quit()


func _clock_text() -> String:
	var total := int(_park_minutes) % 1440
	return "%d:%02d" % [total / 60, total % 60]


func _sync_real_clock() -> void:
	# Every clock follows the Mac's real local date and time. The
	# offset stays zero in normal play; T, sleeping and reopening
	# deliberately move the park to another time of day.
	if _autotest:
		return
	var unix := Time.get_unix_time_from_system() \
		+ _clock_offset_minutes * 60.0
	var whole := int(floor(unix))
	var tz_bias := int(Time.get_time_zone_from_system()["bias"])
	var dt := Time.get_datetime_dict_from_unix_time(
		whole + tz_bias * 60)
	_park_year = dt["year"]
	_park_month = dt["month"]
	_park_day = dt["day"]
	_park_weekday = dt["weekday"]
	_park_minutes = float(dt["hour"]) * 60.0 + float(dt["minute"]) \
		+ float(dt["second"]) / 60.0 + (unix - float(whole)) / 60.0


func _move_park_clock_by(minutes: float) -> void:
	if _autotest:
		_park_minutes = fmod(_park_minutes + minutes + 1440.0, 1440.0)
	else:
		_clock_offset_minutes += minutes
		_sync_real_clock()
	_update_analog_clocks()


func _move_park_clock_to_next_opening() -> void:
	var delta := fmod(OPENING_MINUTES - _park_minutes + 1440.0, 1440.0)
	_move_park_clock_by(delta)


func _update_analog_clocks() -> void:
	var minute_angle := fmod(_park_minutes, 60.0) / 60.0 * TAU
	var hour_angle := fmod(_park_minutes, 720.0) / 720.0 * TAU
	for clock in _analog_clocks:
		var hour_hand := clock["hour"] as Node3D
		var minute_hand := clock["minute"] as Node3D
		if clock["axis"] == "x":
			hour_hand.rotation.x = hour_angle
			minute_hand.rotation.x = minute_angle
		else:
			hour_hand.rotation.z = -hour_angle
			minute_hand.rotation.z = -minute_angle


func _phase_for_minutes(minutes: float) -> int:
	var m := fmod(minutes, 1440.0)
	if m >= 1140.0 or m < 410.0:  # 19:00 / before 6:50
		return 2
	if m < 450.0:  # 6:50-7:30, the sun rises
		return 3
	if m >= 1020.0:  # 17:00
		return 1
	return 0


func _advance_park_time() -> void:
	# T key: jump the park clock to the next part of the day
	if _closed:
		_reopen_park()
		return
	if _closing:
		return
	var next_stage := _closing_minutes
	for stage in [1020.0, 1140.0, 1410.0]:
		if stage > _park_minutes and stage < _closing_minutes:
			next_stage = stage
			break
	_move_park_clock_by(next_stage - _park_minutes)
	if next_stage >= _closing_minutes:
		_start_closing(false)
		return
	_set_day_phase(_phase_for_minutes(_park_minutes))


func _request_quit() -> void:
	if _closing:
		# pressing Esc/Q (or closing the window) during the 24:00 closing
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
	_reset_earthquake(true)
	_closing = true
	_closing_quit = quit_after
	_closing_timer = 0.0
	_start_loco_return()
	_send_visitor_cars_back()
	_start_staff_bus_home()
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
	if _state == "elevator" or _tower_floor != "":
		_clear_tower_floor_state()
		_elevator_state = "ground"
		_elevator_y = 0.0
		_elevator_x = 34.8
		_state = "play"
		_ride_rider.visible = false
		_player.visible = true
		_player.global_position = Vector3(0, 0.2, 44)
		_cam_snap = true
	if _rail_state == "dwell":
		_rail_timer = minf(_rail_timer, 2.0)
	# closing: the second ordinary train returns to the depot (shortening
	# its duty at まち駅 if it has not reached ゆうえんち駅 yet), then
	# the ordinary train collects the guests at ゆうえんち駅 and runs
	# to まち駅 and into the depot
	if _limited_state in ["town_north", "park", "town_south"]:
		_limited_timer = minf(_limited_timer, 0.5)
	_swap_timer = 0.0
	_set_day_phase(2, true)
	# switch to the gentle going-home music
	_bgm_player.stream = _closing_bgm
	_bgm_player.volume_db = -17.0
	_bgm_player.stream_paused = _muted
	_bgm_player.play()
	_play_sfx("chime", -4.0)
	_show_prompt("🔔 閉園のお時間です。帰る頃には、バスがおすすめです", 6.0)
	# send every visitor home: out of the gate to ゆうえんち駅, where
	# they wait on the platform and board the train to town
	for i in _npcs.size():
		var npc := _npcs[i]
		var root := npc["root"] as Node3D
		var lane := -3.0 + float(i % 7)
		var route: Array = []
		if root.position.z < 27.0 and absf(root.position.x) < 28.0:
			# walk around the fountain (centre z=18, rim 5.6 m):
			# never aim at a point inside it, or visitors orbit it
			var side_x := 7.5 if root.position.x >= 0.0 else -7.5
			if root.position.z < 18.0:
				route.append(Vector3(
					clampf(root.position.x, -16.0, 16.0), 0, 10))
			route.append(Vector3(side_x, 0, 18))
			route.append(Vector3(lane, 0, 27))
		elif root.position.z < 43.0:
			route.append(Vector3(lane, 0, 32))
		route.append(Vector3(lane, 0, 46))
		route.append(Vector3(lane, 0, 57))
		# then to their own car in the parking lot or motorcycle at
		# the bike parking, and drive home
		npc["bus_queue"] = -1
		if i % 4 == 3:
			# ride the bus home: line up west of the stop sign,
			# one person every 1.2 m, front of the queue at the sign
			var queue_slot := i / 4
			npc["bus_queue"] = queue_slot
			route.append(Vector3(8.0 - float(queue_slot) * 1.2, 0, 67.5))
		elif i % 4 == 1:
			# ride the train home to town from yuuenchi station
			route.append(Vector3(-14.2, 0, 72))
			route.append(Vector3(-14.2, 0, 80))
			route.append(Vector3(2, 6.9, 80))
		elif i % 2 == 0:
			var slot := i / 2
			route.append(Vector3(17.0 + float(slot % 4) * 8.5, 0,
				62.0 if slot < 4 else 74.0))
		else:
			var slot2 := i / 2
			route.append(Vector3(-28.0 + float(slot2 % 5) * 3.0, 0, 58.5))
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


func _set_inspection(active: bool) -> void:
	_inspection_active = active
	for member in _inspection_crew:
		(member["root"] as Node3D).visible = active
	if _inspection_sign != null:
		_inspection_sign.text = "🔧 全般検査中" if active else "全般検査"
	for lamp in _inspection_lights:
		var mat := lamp.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(1.0, 0.92, 0.6) if active else Color(0.55, 0.55, 0.5)
			mat.emission_enabled = active
			if active:
				mat.emission = Color(1.0, 0.9, 0.55)
				mat.emission_energy_multiplier = 2.2
	if active:
		_show_prompt("🔧 夜の車庫で快速の全般検査が始まりました", 6.0)


func _update_inspection(delta: float) -> void:
	if not _inspection_active:
		return
	for member in _inspection_crew:
		member["phase"] = float(member["phase"]) + delta * 2.4
		var root := member["root"] as Node3D
		root.position.z = float(member["base_z"]) + sin(float(member["phase"]) * 0.45) * 1.6
		var swing := sin(float(member["phase"])) * 0.7
		(member["arm_r"] as Node3D).rotation.x = -1.1 + swing
		(member["arm_l"] as Node3D).rotation.x = -0.6 - swing * 0.6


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
		if _limited_state == "depot" and _rail_in_depot:
			_set_inspection(true)
		_show_prompt("🌙 閉園しました。E/YかTで翌朝9時50分に開園", 8.0)


func _date_text() -> String:
	var names := ["日", "月", "火", "水", "木", "金", "土"]
	return "%d月%d日（%s）" % [_park_month, _park_day,
		names[clampi(_park_weekday, 0, 6)]]


func _advance_park_date() -> void:
	var days_in_month := [31, 29 if (_park_year % 4 == 0 and (_park_year % 100 != 0 or _park_year % 400 == 0)) else 28,
		31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	_park_day += 1
	_park_weekday = (_park_weekday + 1) % 7
	if _park_day > days_in_month[_park_month - 1]:
		_park_day = 1
		_park_month += 1
		if _park_month > 12:
			_park_month = 1
			_park_year += 1


func _reopen_park() -> void:
	if _autotest and not _date_advanced_overnight:
		_advance_park_date()
	_date_advanced_overnight = false
	_clear_interior_state()
	_clear_tower_floor_state()
	_elevator_state = "ground"
	_elevator_y = 0.0
	_elevator_x = 34.8
	# staff who queued for / rode the closing bus start the new
	# day at their posts, not still waiting at the bus stop
	for entry in _staff_bus_people():
		var person: Dictionary = entry[0]
		if person.is_empty():
			continue
		person["bus_state"] = ""
		person["bus_kind"] = ""
	if not _janitor.is_empty():
		_janitor["home"] = true
	_reset_weather_for_new_day()
	_reset_earthquake(false)
	_quake_next = _rng.randf_range(300.0, 540.0)
	_set_inspection(false)
	_closed = false
	_closing = false
	_closing_quit = false
	_closing_timer = 0.0
	_reset_visitor_cars()
	_closing_announced.clear()
	_snack_announced = false
	_santa_done = false
	_santa_t = -1.0
	_santa.visible = false
	_move_park_clock_to_next_opening()
	_refresh_snack_time()
	_attraction_power = 1.0
	_start_loco_leaving()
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
		npc["area"] = 0
		npc["walk_route"] = []
		npc["route"] = []
		npc["route_index"] = 0
		npc["exited"] = false
		npc["boarded"] = false
		npc["wait"] = 0.0
	_seed_town_visitors()
	_rail_manual = false
	_rail_cock_pulled = false
	_limited_cock_pulled = false
	_nishimachi_cock_pulled = false
	_set_cock_levers(_rail_cocks, false)
	_set_cock_levers(_limited_cocks, false)
	_set_cock_levers(_nishimachi_cocks, false)
	_rail_emergency = false
	_rail_doors_open = true
	_rail_door_amount = 1.0
	# next morning starts the same way: the 快速 is the first train
	# at ゆうえんち駅 (2-minute dwell) and the 各駅停車 rests at
	# まち駅 until the 快速 is back in the depot
	_rail_center_z = 1946.0
	_rail_dir = -1.0
	_rail_state = "dwell"
	_rail_timer = 0.0
	_rail_speed = 0.0
	_rail_at = "town"
	_rail_to_depot = false
	_rail_from_depot = false
	_rail_in_depot = false
	_place_rail_cars(1.0)
	_reset_limited()
	_limited_state = "park"
	_limited_s = 1908.12
	_limited_timer = 120.0
	_first_train_ordinary = true
	_first_train_limited = true
	_place_limited_cars()
	_active_train = "limited"
	_swap_timer = 0.0
	if _state == "limited":
		_state = "play"
		_ride_rider.visible = false
		_player.visible = true
	_unlock_all_toilets()
	_player.global_position = Vector3(0, 0.2, 44)
	_horiz = Vector3.ZERO
	_vy = 0.0
	_cam_yaw = 0.0
	_cam_snap = true
	_play_sfx("depart")
	_show_prompt("☀️ おはようございます！ %s 9時50分、開園です" % _date_text(), 4.0)


func _train_place_text(center_z: float) -> String:
	if center_z > 1972.0:
		return "車庫"
	if absf(center_z - 80.0) < 6.0:
		return "ゆうえんち駅"
	if absf(center_z - 1004.0) < 6.0:
		return "こうえん駅"
	if absf(center_z - 1946.0) < 6.0:
		return "まち駅"
	if center_z < 92.0:
		return "ゆうえんち駅〜こうえん駅"
	if center_z < 125.0:
		return "こうえん駅〜まち駅（高架下付近）"
	return "まち駅〜車庫（両渡りポイント付近）"


func _operation_status_text() -> String:
	if _quake_stage == "shaking" or _quake_stage == "inspecting":
		return "❌ 運転見合わせ"
	if _quake_stage == "delayed" or _weather_train_delayed():
		return "⚠️ 遅れ・徐行運転"
	if _derail_train != "":
		return "❌ 脱線・復旧作業中"
	if _test_run_train != "":
		return "🔧 試運転中・徐行"
	if _rail_emergency:
		return "🚨 非常停止中"
	if _closed:
		return "🌙 閉園中"
	return "✅ 通常運転"


func _next_train_time_text() -> String:
	# dwell timers and run times are real seconds until departure
	if _quake_train_suspended() or _rail_emergency or _derail_train != "":
		return "🕐 現在 %s・発車時刻未定" % _clock_text()
	if _closed:
		return "🕐 現在 %s・本日の運転は終了" % _clock_text()
	var minutes := -1.0
	var verb := "発車"
	if _active_train == "limited":
		if _limited_state in ["town_north", "kouen_north", "park",
				"kouen_south", "town_south"]:
			minutes = _limited_timer
		elif _limited_state == "depot":
			minutes = _swap_timer
			verb = "車庫を出発"
		else:
			verb = "到着"
	else:
		if _rail_in_depot:
			minutes = _swap_timer
			verb = "車庫を出発"
		elif _rail_state == "dwell":
			minutes = _rail_timer
		else:
			var dest := _rail_driver_destination()
			var dist := absf(float(dest["z"]) - _rail_center_z)
			minutes = dist / maxf(_rail_speed, 5.0)
			verb = "到着"
	if minutes < 0.0:
		return "🕐 現在 %s・まもなく到着" % _clock_text()
	if minutes < 1.0:
		return "🕐 現在 %s・まもなく%s" % [_clock_text(), verb]
	if minutes < 60.0:
		return "🕐 現在 %s・約%d秒後に%s" % [
			_clock_text(), int(ceil(minutes)), verb]
	return "🕐 現在 %s・約%d分後に%s" % [
		_clock_text(), int(ceil(minutes / 60.0)), verb]


func _update_station_ceiling(delta: float) -> void:
	# ceiling displays mirror the departure boards (destination) and
	# the operation smartphone (status); a change is announced from
	# the ceiling speakers when the player is at that station
	_station_announce_cooldown = maxf(
		_station_announce_cooldown - delta, 0.0)
	if _station_ceiling_signs.is_empty() or _rail_board_signs.is_empty():
		return
	var board_text := _rail_board_signs[0].text
	var status := _operation_status_text()
	var time_text := _next_train_time_text()
	# only rewrite the 3D labels when something actually changed;
	# setting Label3D text every frame is expensive
	var ceiling_key := board_text + "|" + time_text + "|" + status
	if ceiling_key != _station_ceiling_last:
		_station_ceiling_last = ceiling_key
		for entry in _station_ceiling_signs:
			for label in entry["labels"]:
				(label as Label3D).text = "🔊 %s 宇都宮線・高崎線\n%s\n%s\n%s" % [
					entry["name"], board_text, time_text, status]
	var key := board_text + "|" + status
	if key == _station_announce_key or _player == null:
		return
	var p := _player.global_position
	for entry in _station_ceiling_signs:
		if p.x > -3.0 and p.x < 8.0 \
				and absf(p.z - float(entry["z"])) < 20.0:
			if _station_announce_cooldown <= 0.0 and not _autotest:
				var announce := "🔊 まもなく、宇都宮線・高崎線、%sがまいります" % board_text
				if "停車中" in board_text or "交代待ち" in board_text \
						or "見合わせ" in board_text or "非常停止" in board_text:
					announce = "🔊 宇都宮線・高崎線、%sです" % board_text
				_show_prompt("%s。%s。%s" % [
					announce, time_text, status], 5.0)
				_play_sfx("chime", -10.0)
				_station_announce_cooldown = 8.0
			break
	_station_announce_key = key


func _clock_text_at(minutes: float) -> String:
	var total := int(minutes) % 1440
	return "%d:%02d" % [total / 60, total % 60]


func _departure_in_text(seconds: float) -> String:
	if seconds <= 1.5:
		return "まもなく出発します"
	return "%sごろ出発（あと約%d秒）" % [
		_clock_text_at(_park_minutes + seconds / 60.0),
		int(ceil(seconds))]


func _rail_departure_text() -> String:
	if _rail_cock_pulled:
		return "非常用ドアコック使用中のため出発できません"
	if _quake_train_suspended():
		return "❌ 地震のため運転見合わせ中（出発未定）"
	if _rail_emergency:
		return "非常停止中のため出発できません"
	if _rail_manual:
		return "運転士が運転中です"
	if _rail_in_depot:
		if _active_train == "ordinary":
			return "車庫から" + _departure_in_text(maxf(_swap_timer, 0.0))
		return "快速が車庫に戻ったら出発します"
	if _rail_state == "dwell":
		if _active_train != "ordinary":
			return "快速が車庫に戻ったら出発します"
		return "%sを" % _rail_station_name() + \
			_departure_in_text(maxf(_rail_timer, 0.0))
	return "%sへ走行中" % _rail_next_station()["name"]


func _limited_departure_text() -> String:
	if _limited_cock_pulled:
		return "非常用ドアコック使用中のため出発できません"
	if _quake_train_suspended():
		return "❌ 地震のため運転見合わせ中（出発未定）"
	if _rail_emergency:
		return "非常停止中のため出発できません"
	if _limited_manual:
		return "運転士が運転中です"
	match _limited_state:
		"park":
			return "ゆうえんち駅を" + \
				_departure_in_text(maxf(_limited_timer, 0.0))
		"town_north", "town_south":
			return "まち駅を" + _departure_in_text(maxf(_limited_timer, 0.0))
		"kouen_north", "kouen_south":
			return "こうえん駅を" + \
				_departure_in_text(maxf(_limited_timer, 0.0))
		"depot":
			if _active_train == "limited":
				return "車庫から" + _departure_in_text(maxf(_swap_timer, 0.0))
			return "各駅停車が車庫に戻ったら出発します"
	return "走行中"


func _nishimachi_departure_text() -> String:
	if _nishimachi_cock_pulled:
		return "非常用ドアコック使用中のため出発できません"
	if _quake_train_suspended():
		return "❌ 地震のため運転見合わせ中（出発未定）"
	if _nishimachi_manual:
		return "運転士が運転中です"
	var station := "西町三丁目駅" if _nishimachi_x < -60.0 else "ゆうえんち駅"
	if _nishimachi_dwell > 0.0:
		return "%sを" % station + \
			_departure_in_text(maxf(_nishimachi_dwell, 0.0))
	return "%sへ走行中" % ("西町三丁目駅" if _nishimachi_dir < 0.0
		else "ゆうえんち駅")
func _update_phone() -> void:
	if not _phone_visible or _phone_label == null:
		return
	var status := "✅ 通常運転"
	if _quake_stage == "shaking":
		status = "❌ 地震のため運転見合わせ（震度%s）" % _quake_intensity
	elif _quake_stage == "inspecting":
		status = "❌ 線路・園内点検のため運転見合わせ"
	elif _quake_stage == "delayed":
		status = "⚠️ 地震の影響で%s遅れています（徐行運転）" \
			% _quake_delay_text()
	elif _weather_train_delayed():
		status = "🌧️ %sの影響で約%d分遅れています（徐行運転）" % [
			_weather_name().substr(3), _weather_delay_minutes()]
	elif _derail_train != "":
		status = "❌ 脱線のため運転見合わせ（復旧作業中）"
	elif _test_run_train != "":
		status = "🔧 試運転中（安全確認のため徐行）"
	elif _rail_emergency:
		status = "🚨 非常停止中"
	elif _closed:
		status = "🌙 閉園中"
	var quake_line := ""
	if _quake_stage == "shaking":
		quake_line = "\n⚠️ 地震発生中（震度%s）" % _quake_intensity
	elif _quake_stage == "inspecting":
		quake_line = "\n🔍 点検係が園内を確認中（%dか所確認済み）" \
			% _quake_checked.size()
	elif _quake_stage == "delayed":
		quake_line = "\n✅ 園内点検完了・崩れた建物なし"
	var limited_z := 1986.0
	if _limited_cars.size() == 6:
		limited_z = (_limited_cars[2].position.z \
			+ _limited_cars[3].position.z) * 0.5
	_phone_label.text = "📱 ゆうえんち線 運行情報\n%s %s　%s%s\n天気 %s・閉園 %s%s\n%s\n\n🚃 各駅停車（メリークリスマス号）\n　%s\n　速度 %d km/h%s\n　🕐 %s\n\n🚃 快速（メリークリスマス号）\n　%s（こうえん駅通過）\n　速度 %d km/h%s\n　🕐 %s\n\n🚃 西町三丁目線\n　🕐 %s\n\n🏫 学校の時間 10:30〜15:30%s\n🎅 サンタのソリ 19:05\n\nIキーで閉じる" % [
		_date_text(), _clock_text(), status, quake_line, _weather_name(), _closing_text(),
		"（災害級の大雨で早まります）" if _early_closing else "",
		_weather_forecast_text(),
		_train_place_text(_rail_center_z), int(_rail_speed * 3.6),
		"・❌ 運転見合わせ" if _quake_train_suspended() else
		"・⚠️ 遅れ" if _train_delayed() else
		"・脱線復旧中" if _derail_train == "rail" else
		"・試運転中" if _test_run_train == "rail" else "",
		_rail_departure_text(),
		_train_place_text(limited_z), int(_limited_speed * 3.6),
		"・❌ 運転見合わせ" if _quake_train_suspended() else
		"・⚠️ 遅れ" if _train_delayed() else
		"・脱線復旧中" if _derail_train == "limited" else
		"・試運転中" if _test_run_train == "limited" else "",
		_limited_departure_text(), _nishimachi_departure_text(),
		"（いま学校の時間です）" if _school_open() else ""]


func _update_park_clock(delta: float) -> void:
	var previous_minutes := _park_minutes
	_sync_real_clock()
	_update_analog_clocks()
	_update_phone()
	if _clock_label != null:
		_clock_label.text = "%s %s 🌙 閉園中" % [_date_text(), _clock_text()] if _closed else \
			"%s %s %s 閉園%s" % [_date_text(), _weather_name(),
				_clock_text(), _closing_text()]
		_clock_label.add_theme_color_override("font_color",
			Color(0.85, 0.2, 0.15) if _early_closing and not _closed
			else Color(0.12, 0.22, 0.5))
	_update_gate(delta)
	if not _closing and not _closed and not _autotest \
			and previous_minutes > 1200.0 and _park_minutes < 240.0 \
			and _closing_minutes >= 1440.0:
		# real midnight is the 24:00 closing time
		_date_advanced_overnight = true
		_start_closing(false)
		return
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
		if _closing_timer > 300.0 or (all_boarded \
				and _gate_open_amount <= 0.0 and _closing_timer > 16.0 \
				and _rail_in_depot and _limited_state == "depot" \
				and _loco_depot_state == "depot"):
			_finish_closing()
		return
	if _closed:
		if previous_minutes < OPENING_MINUTES \
				and _park_minutes >= OPENING_MINUTES \
				and _park_minutes < 720.0:
			_reopen_park()
			return
		# the sky still changes while closed, so the 6:50 sunrise
		# can be watched before reopening
		var closed_phase := _phase_for_minutes(_park_minutes)
		if closed_phase != _day_phase or closed_phase == 3:
			_set_day_phase(closed_phase, true)
		return
	if _park_minutes >= _closing_minutes:
		_start_closing(false)
		return
	if _autotest:
		return
	# the park clock is the Mac's real clock, not an accelerated one
	_refresh_snack_time()
	for announcement in [
			[_closing_minutes - 60.0,
				"🔔 閉園1時間前です。閉園は%sです" % _closing_text()],
			[_closing_minutes - 30.0,
				"🔔 閉園30分前です。まもなく閉園します"],
			[_closing_minutes - 5.0,
				"🔔 閉園5分前です。出口へお進みください"]]:
		var at := float(announcement[0])
		if previous_minutes < at and _park_minutes >= at \
				and not _closing_announced.has(at):
			_closing_announced[at] = true
			_play_sfx("chime", -6.0)
			_show_prompt(announcement[1], 5.0)
	var phase := _phase_for_minutes(_park_minutes)
	if phase != _day_phase:
		_set_day_phase(phase, true)
		_show_prompt("朝日が昇ってきました" if phase == 3 else
			"朝になりました" if phase == 0 else
			"夕方になりました" if phase == 1 else
			"夜になりました。ライトがきれいです", 3.0)
	elif phase == 3:
		_set_day_phase(3, true)  # keep the sunrise moving
	if previous_minutes < 1145.0 and _park_minutes >= 1145.0:
		# 19:05, just after nightfall
		_start_santa()
	if _park_minutes >= _closing_minutes:
		_start_closing(false)



# ---------------------------------------------------------------- per-frame
func _process(delta: float) -> void:
	_elapsed += delta
	if _flag_mode != 0 and _player_flag != null:
		_player_flag.rotation.z = sin(_elapsed * 6.0) * 0.35
		_player_flag.rotation.y = sin(_elapsed * 4.3) * 0.3
	_update_park_clock(delta)
	_update_santa(delta)
	_update_mic(delta)
	_update_earthquake(delta)
	_update_pose_labels()
	_update_fire(delta)
	if _quake_stage != "shaking" and _quake_stage != "inspecting":
		_update_quake_inspector(delta)
	_update_weather(delta)
	_update_toilet_doors(delta)
	_update_toilet_flush_buttons(delta)
	_update_stall_doors(delta)
	_update_npcs(delta)
	_update_janitor(delta)
	_update_inspection(delta)
	var attraction_power := _attraction_power * _quake_attraction_factor()
	# attractions keep moving whether or not anyone is riding
	var carousel_speed := (0.72 if (_state == "ride" and _ride_kind == "carousel") else 0.25) * attraction_power
	_carousel_rotor.rotation.y += delta * carousel_speed
	for i in _carousel_horses.size():
		_carousel_horses[i].position.y = 0.95 + sin(_elapsed * 2.2 + i * 0.8) * 0.22
	var ferris_speed := (0.32 if (_state == "ride" and _ride_kind == "ferris") else 0.1) * attraction_power
	_ferris_angle -= delta * ferris_speed
	_ferris_wheel.rotation.z = _ferris_angle
	_update_ferris_gondolas()
	var teacup_speed := (0.85 if (_state == "ride" and _ride_kind == "teacup") else 0.3) * attraction_power
	_teacup_rotor.rotation.y += delta * teacup_speed
	for i in _teacups.size():
		_teacups[i].rotation.y += delta * (2.4 if _state == "ride" and _ride_kind == "teacup" else 0.8) * attraction_power
	var swing_spin := 0.0
	if _state == "ride" and _ride_kind == "swing":
		swing_spin = sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI)
	_swing_angle += delta * (0.35 + swing_spin * 1.15) * attraction_power
	_swing_rotor.rotation.y = -_swing_angle
	_update_swing_chairs(swing_spin)
	_update_loco_depot(delta, attraction_power)
	_update_loco_crossing(delta)
	_update_railway(delta)
	_update_limited(delta)
	_update_crossover()
	_update_station_ceiling(delta)
	_update_derailment(delta)
	_update_elevator(delta)
	_update_train_walk(delta)
	_update_kenta(delta)
	_update_friends(delta)
	_update_muse_holiday(delta)
	_update_model_shop(delta)
	_update_muse_home(delta)
	_update_bus_passenger_seats()
	_update_flight(delta)
	_update_shinkansen(delta)
	if _north_ferris != null:
		_north_ferris.rotation.z -= delta * 0.12 * attraction_power
	if _north_carousel != null:
		_north_carousel.rotation.y += delta * 0.45 * attraction_power
	_update_traffic_signal(delta)
	_update_departures(delta)
	_update_underground(delta)
	_update_nishi_line(delta)
	_update_route_bus(delta)
	_update_visitor_cars(delta)
	_update_train_wash(delta)
	for i in _bath_steam.size():
		var puff: Node3D = _bath_steam[i]
		puff.visible = _in_bath
		if _in_bath:
			var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.004 + i * 1.7) * 0.3
			puff.scale = Vector3.ONE * pulse
	_update_level_crossing(delta)
	_update_station_gates(delta)
	_update_escalators(delta)
	_update_nishimachi(delta)
	if _sleeping:
		_sleep_timer -= delta
		if _sleep_timer <= 0.0:
			_wake_up()
	var viking_amp := 0.1 * attraction_power
	if _state == "ride" and _ride_kind == "viking":
		viking_amp = (0.12 + sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI) * 0.52) * attraction_power
	_viking_angle = sin(_elapsed * 0.95) * viking_amp
	_viking_ship.rotation.z = _viking_angle
	if not (_state == "ride" and _ride_kind == "drop"):
		_drop_height = move_toward(_drop_height, 1.2, delta * 2.5)
		_drop_gondola.position.y = _drop_height
	var plane_speed := (0.85 if (_state == "ride" and _ride_kind == "plane") else 0.3) * attraction_power
	_plane_rotor.rotation.y += delta * plane_speed
	for i in _planes.size():
		_planes[i].position.y = -0.7 + sin(_elapsed * 2.0 + i * 1.05) * 0.28
		_planes[i].rotation.z = 0.38 if (_state == "ride" and _ride_kind == "plane") else 0.12
	if not (_state == "ride" and _ride_kind == "frog"):
		_frog_height = move_toward(_frog_height, 0.8, delta * 2.0)
		_frog_gondola.position.y = _frog_height
	var parabo_tilt_target := 0.08 * attraction_power
	if _state == "ride" and _ride_kind == "parabo":
		parabo_tilt_target = sin(clampf(_ride_timer / _ride_duration, 0.0, 1.0) * PI) * 0.62 * attraction_power
	_parabo_tilt.rotation.x = lerpf(_parabo_tilt.rotation.x, parabo_tilt_target, delta * 1.6)
	_parabo_disc.rotation.y += delta * (2.3 if _state == "ride" and _ride_kind == "parabo" else 0.5) * attraction_power
	_raft_angle += delta * (0.32 if _state == "ride" and _ride_kind == "river" else 0.12) * attraction_power
	_update_raft()
	_jeep_angle += delta * (0.42 if _state == "ride" and _ride_kind == "dino" else 0.16) * attraction_power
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
	if _pg_swing_pivots.size() > 1:
		_pg_swing_pivots[1].rotation.x = sin(_elapsed * 1.8 + 1.4) * 0.28
		if not (_state == "ride" and _ride_kind == "pg_swing"):
			_pg_swing_pivots[0].rotation.x = sin(_elapsed * 1.8) * 0.18
	if _pg_seesaw and not (_state == "ride" and _ride_kind == "pg_seesaw"):
		_pg_seesaw.rotation.z = sin(_elapsed * 1.3) * 0.1
	if _state == "ride" and not _quake_train_suspended():
		_update_ride(delta)
	_update_camera(delta)
	_update_hud(delta)


func _update_ride(delta: float) -> void:
	_ride_timer += delta
	match _ride_kind:
		"pg_swing":
			var swing_angle := sin(_ride_timer * 2.1) * 0.62
			_pg_swing_pivots[0].rotation.x = swing_angle
			_ride_rider.global_position = _pg_swing_pivots[0].to_global(
				Vector3(0, -2.0, 0))
			_ride_rider.rotation.y = 0.0
		"pg_slide":
			var t := _ride_timer
			if t < 3.2:
				var ratio := t / 3.2
				_ride_rider.global_position = Vector3(-22,
					lerpf(0.35, 2.25, ratio), lerpf(83.6, 86.4, ratio))
			elif t < 4.4:
				var ratio := (t - 3.2) / 1.2
				_ride_rider.global_position = Vector3(-22,
					lerpf(2.25, 0.35, ratio * ratio), lerpf(86.4, 91.6, ratio))
			else:
				_ride_rider.global_position = Vector3(-22, 0.35, 91.6)
			_ride_rider.rotation.y = 0.0
		"pg_trampoline":
			var bounce := absf(sin(_ride_timer * 3.4))
			_ride_rider.global_position = Vector3(-54, 0.75 + bounce * 2.3, 120)
			_ride_rider.rotation.y = sin(_ride_timer * 1.7) * 0.5
			if _pg_trampoline_mat:
				_pg_trampoline_mat.position.y = 0.62 - (1.0 - bounce) * 0.14
		"pg_seesaw":
			var tilt := sin(_ride_timer * 1.9) * 0.24
			_pg_seesaw.rotation.z = tilt
			_ride_rider.global_position = _pg_seesaw.to_global(Vector3(-1.95, 0.35, 0))
			_ride_rider.rotation.y = PI / 2.0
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
	if _prompt_timer <= 0.0 and not _bus_chat_queue.is_empty():
		_show_prompt(_bus_chat_queue.pop_front(), 3.5)
		_play_sfx("chime", -8.0)
	_update_hide_seek(delta)
	_update_hide_player(delta)
	_update_bus_hud_map()
	if _login_table_timer > 0.0:
		_login_table_timer -= delta
		if _login_table_timer <= 0.0 and _login_table_panel != null:
			_login_table_panel.visible = false
	if _closed:
		_location_label.text = "🌙 閉園中"
		if _prompt_timer <= 0.0:
			_prompt_label.text = "E/YかTで翌朝9時50分に開園 ・ Esc/Qで終了"
		return
	if _closing:
		_location_label.text = "🔔 閉園中… みんな帰っています"
		return
	if _state == "driver":
		var dest := _rail_driver_destination()
		var dest_z := float(dest["z"])
		var dest_name: String = dest["name"]
		_location_label.text = "🚃 運転士（ワンマン運転）%d km/h" % int(_rail_speed * 3.6)
		if _prompt_timer <= 0.0:
			if _limited_state != "depot":
				_prompt_label.text = "快速が線路を使っています。車庫に戻るまで待ってね"
			elif _rail_doors_open:
				_prompt_label.text = "車庫に停車中。E/Yでドアを閉める・Fで降りる" \
					if _rail_in_depot else "ドア開いています。E/Yで閉める・Fで降りる"
			elif _rail_speed <= 0.1 and (_rail_nearest_station() != "" or _rail_in_depot):
				_prompt_label.text = "Wで発車！ %sまで %dm" % [dest_name,
					int(absf(dest_z - _rail_center_z))]
			else:
				_prompt_label.text = "W加速・Sブレーキ。%sまで %dm" % [dest_name,
					int(absf(dest_z - _rail_center_z))]
	elif _state == "elevator":
		_location_label.text = "🛗 まちタワー エレベーター"
		if _prompt_timer <= 0.0:
			var next_floor := _next_tower_floor(_elevator_direction)
			_prompt_label.text = "高さ %dm・E/Yで%sに止まる" % [
				int(_elevator_y), next_floor["name"]] \
				if not next_floor.is_empty() else "高さ %dm" % int(_elevator_y)
	elif _state == "limited_driver":
		var dest2 := _limited_driver_destination()
		_location_label.text = "🚃 運転士（ワンマン運転）%d km/h" % int(_limited_speed * 3.6)
		if _prompt_timer <= 0.0:
			if _limited_state == "depot" and _active_train != "limited":
				_prompt_label.text = "車庫に停車中。1本目と交代したら出発できます。Fで降りられます"
			elif _limited_doors_open:
				_prompt_label.text = "ドア開いています。E/Yで閉める・Fで降りる"
			elif _limited_speed <= 0.1 and _limited_nearest_stop() != "":
				_prompt_label.text = "Wで発車！ %sまで %dm" % [dest2["name"],
					int(absf(float(dest2["s"]) - _limited_s))]
			else:
				_prompt_label.text = "W加速・Sブレーキ。%sまで %dm" % [dest2["name"],
					int(absf(float(dest2["s"]) - _limited_s))]
	elif _state == "rail":
		var car_no := clampi(int((_train_walk_offset + 16.8) / 5.6) + 1, 1, 6)
		_location_label.text = "🚃 ゆうえんち線 %d号車" % car_no
		if _near_train_toilet() >= 0 and _prompt_timer <= 0.0:
			_prompt_label.text = "E/Y トイレのドアを開ける/閉める（1・4号車にあります）"
		if _prompt_timer <= 0.0:
			if _rail_cock_pulled and _rail_speed <= 0.1:
				_prompt_label.text = "ドアが開いています。コックから少し離れてE/Yで線路の横へ降りられます"
			elif _quake_train_suspended() and _rail_speed <= 0.1 \
					and _rail_nearest_station() == "" and not _rail_in_depot:
				_prompt_label.text = "⚠️ 地震で急停車しました。ドアの横の非常用ドアコックの近くでE/Yを引いてください"
			elif _rail_in_depot:
				_prompt_label.text = "車庫に停車中。交代したらまち駅へ出発します。E/Yで降りられます"
			elif _rail_to_depot:
				_prompt_label.text = "車庫へ入っています"
			elif _rail_from_depot:
				_prompt_label.text = "まち駅へ走っています"
			elif _rail_state == "dwell" and _limited_state != "depot":
				_prompt_label.text = "快速が線路を使っているため待っています"
			else:
				_prompt_label.text = "%sに停車中。E/Yで降りられます" % _rail_station_name() \
					if _rail_state == "dwell" else \
					("%sへ走っています" % _rail_next_station()["name"])
	elif _state == "limited":
		var car_no2 := clampi(6 - int((_train_walk_offset + 16.8) / 5.6), 1, 6)
		_location_label.text = "🚃 ゆうえんち線 %d号車" % car_no2
		if _near_train_toilet() >= 0 and _prompt_timer <= 0.0:
			_prompt_label.text = "E/Y トイレのドアを開ける/閉める（1・4号車にあります）"
		if _prompt_timer <= 0.0 and _limited_cock_pulled \
				and _limited_speed <= 0.1:
			_prompt_label.text = "ドアが開いています。コックから少し離れてE/Yで線路の横へ降りられます"
		elif _prompt_timer <= 0.0 and _quake_train_suspended() \
				and _limited_speed <= 0.1 and _limited_nearest_stop() == "":
			_prompt_label.text = "⚠️ 地震で急停車しました。ドアの横の非常用ドアコックの近くでE/Yを引いてください"
		elif _prompt_timer <= 0.0:
			match _limited_state:
				"depot":
					_prompt_label.text = "車庫に停車中。%s。E/Yで降りられます" \
						% _limited_next_text()
				"to_town":
					_prompt_label.text = "まち駅へ走っています（両渡りポイント通過）"
				"town_north":
					_prompt_label.text = "まち駅に停車中。つぎはこうえん駅です。E/Yで降りられます"
				"to_kouen_north":
					_prompt_label.text = "こうえん駅へ走っています"
				"kouen_north":
					_prompt_label.text = "こうえん駅に停車中。つぎはゆうえんち駅です。E/Yで降りられます"
				"to_park":
					_prompt_label.text = "ゆうえんち駅へ走っています"
				"park":
					_prompt_label.text = "ゆうえんち駅に停車中。E/Yで降りられます"
				"to_kouen_south":
					_prompt_label.text = "こうえん駅へ走っています"
				"kouen_south":
					_prompt_label.text = "こうえん駅に停車中。つぎはまち駅です。E/Yで降りられます"
				"to_town_south":
					_prompt_label.text = "まち駅へ走っています"
				"town_south":
					_prompt_label.text = "まち駅に停車中。このあと車庫へ戻ります。E/Yで降りられます"
				"to_depot":
					_prompt_label.text = "車庫へ戻っています"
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
	elif _state == "flight":
		_location_label.text = "✈️ 北遊園地ゆき飛行機" if _flight_to_north \
			else "✈️ ゆうえんちゆき飛行機"
		if _prompt_timer <= 0.0:
			_prompt_label.text = "空を飛んでいます。窓の外を見てね"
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
		if _vehicle_kind == "bus" or _vehicle_kind == "route_bus":
			_location_label.text = "🚌 トーマス観光バス" \
				if _vehicle_kind == "bus" else "🚌 トーマスタウン普通バス"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "運転士はプレイヤーです。W/Sで走る・止まる A/Dで曲がる X/7で行き先 E/Yで降りる"
			return
		if _plane != null and _vehicle_kind == "" \
				and p.distance_to(_plane.position) < 9.0:
			_location_label.text = "✈️ 北遊園地空港" if _plane_at_north \
				else "✈️ ゆうえんち空港"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y ゆうえんちゆき飛行機に乗る" \
					if _plane_at_north else "E/Y 北遊園地ゆき飛行機に乗る"
			return
		if p.x > 95.0 and p.z < -245.0 and p.z > -355.0:
			_location_label.text = "🎡 北遊園地"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "北遊園地です。帰りの飛行機は西の北遊園地空港から"
			return
		if _in_bus_kind != "":
			_location_label.text = "🚌 トーマス観光バスの中" \
				if _in_bus_kind == "bus" else "🚌 トーマスタウン普通バスの中"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "通路を歩けます。ドアでE/Yを押すと降りられます。運転席でE/Yを押すと運転できます"
			return
		var near_door := _nearest_bus_door()
		if _vehicle_kind == "" and not near_door.is_empty():
			_location_label.text = "🚌 トーマス観光バス" \
				if near_door["kind"] == "bus" else "🚌 トーマスタウン普通バス"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y バスの中に入る"
			return
		if _vehicle_kind == "" and _bus != null \
				and p.distance_to(_bus.position) < 7.5:
			_location_label.text = "🚌 トーマス観光バス"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 運転士になる（ドアの前では中に入れます）"
			return
		if _vehicle_kind == "" and _route_bus != null \
				and p.distance_to(_route_bus.position) < 7.5:
			_location_label.text = "🚌 トーマスタウン普通バス"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 運転士になる（ドアの前では中に入れます）"
			return
		if p.x > -98.0 and p.x < -79.0 and p.z > 110.0 and p.z < 1972.0:
			var in_bay := p.x >= -86.0 and (absf(p.z - 500.0) <= 17.0 \
				or absf(p.z - 1004.0) <= 17.0 \
				or absf(p.z - 1500.0) <= 17.0)
			_location_label.text = "西町トンネル 非常駐車帯" if in_bay \
				else "西町トンネル"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "🅿️ 緊急のときはここに止めて、非常口から出られます" \
					if in_bay else \
					"西町三丁目まで あと%dm・まちまで あと%dm" % [
						int(maxf(p.z - 118.0, 0.0)),
						int(maxf(1958.0 - p.z, 0.0))]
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
		if p.distance_to(CROSSOVER_PANEL_POS + Vector3(0, 1.0, 0)) < 2.3:
			_location_label.text = "🔀 ポイント切り替え盤"
			if _prompt_timer <= 0.0:
				_prompt_label.text = \
					"🚦 電車接近中・切り替えロック（現在：%s）" \
						% _crossover_route_text() if _crossover_locked else \
					"E/Y スイッチ切り替え（現在：%s）" \
						% _crossover_route_text()
			return
		if not _nearest_emergency_button().is_empty():
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 復旧する（非常停止中）" if _rail_emergency \
					else "E/Y 非常停止ボタン（緊急時に電車を止めます）"
			if p.z > 60.0:
				_location_label.text = "非常停止ボタン"
				return
		var rail_station := _rail_station_at_player()
		var limited_place := _limited_boarding_place()
		if limited_place in ["park", "kouen", "town"]:
			rail_station = limited_place
		elif _limited_approaching_place() != "":
			rail_station = _limited_approaching_place()
		if rail_station != "":
			_location_label.text = {"park": "ゆうえんち駅", "kouen": "こうえん駅",
				"town": "まち駅"}[rail_station]
			if _prompt_timer <= 0.0:
				if _limited_boarding_place() == rail_station:
					var limited_dest := "こうえん駅ゆき" \
						if _limited_state in ["town_north", "park"] else \
						"ゆうえんち駅ゆき" if _limited_state == "kouen_north" else \
						"まち駅ゆき" if _limited_state == "kouen_south" else "車庫ゆき"
					_prompt_label.text = "E/Y 運転士として乗る（%s）" % limited_dest \
						if _limited_front_cab_near() else \
						"E/Y 快速に乗る（%s・先頭の近くで運転士になれます）" % limited_dest
				elif _rail_state == "dwell" and _rail_at == rail_station:
					var effective_dir := _rail_dir
					if rail_station == "park":
						effective_dir = 1.0
					elif rail_station == "town" and (_alternating_paused \
							or (_closing and not _all_visitors_boarded())):
						effective_dir = -1.0
					var cab_z := _rail_center_z + effective_dir * 14.0
					var can_drive := absf(p.z - cab_z) < 5.5
					_prompt_label.text = "E/Y 運転士として乗る" \
						if can_drive else \
						"E/Y 各駅停車に乗る（先頭の近くで運転士になれます）"
				elif _limited_approaching_place() == rail_station:
					_prompt_label.text = "快速が来ます。ホームで待ってね"
				elif _active_train == "limited":
					_prompt_label.text = "快速が運行中です（各駅停車は車庫で交代待ち）"
				else:
					_prompt_label.text = "普通列車を待っています（快速は車庫で交代待ち）"
			return
		if p.x > 0.0 and p.x < 24.0 and p.z > 1963.0:
			_location_label.text = "🚃 車庫（両渡りポイント）"
			if _prompt_timer <= 0.0:
				if _limited_boarding_place() == "depot":
					_prompt_label.text = "E/Y 運転士として乗る（交代したらまち駅へ）" \
						if _limited_front_cab_near() else \
						"E/Y 各駅停車に乗る（%s）" % _limited_next_text()
				elif _rail_in_depot and p.x > 4.2 and p.x < 6.4 \
						and p.z > 1972.0 and p.z < 2000.0:
					_prompt_label.text = "E/Y 運転士として乗る（交代したらまち駅へ）" \
						if p.z < 1977.5 else \
						"E/Y 各駅停車に乗る（交代したらまち駅へ出発）"
				elif _active_train == "limited":
					_prompt_label.text = "快速が運行中です。各駅停車は車庫で交代待ちです"
				else:
					_prompt_label.text = "普通列車が運行中です。快速は車庫で交代待ちです"
			return
		if _tower_floor != "":
			_location_label.text = "🏙️ まちタワー " \
				+ _tower_floor_data(_tower_floor)["name"]
			if _prompt_timer <= 0.0:
				_prompt_label.text = "国のパネル前でE/Yを押すと長めの紹介が出ます" \
					if _tower_floor in ["international", "obscure"] else \
					"エレベーター前で上り／下りを選んでE/Y"
			return
		if _hotel_stage != "":
			_location_label.text = "🏨 ホテル ゆうえんち " + \
				("ロビー" if _hotel_stage == "lobby" else \
				"15階 客室フロア" if _hotel_stage == "floor" else \
				"%d号室" % _hotel_room_no)
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y エレベーター・そとへ出る" if _hotel_stage == "lobby" else \
					"E/Y 部屋に入る・エレベーターでロビーへ" if _hotel_stage == "floor" else \
					"E/Y 廊下へ出る"
			return
		if p.distance_to(Vector3(-58, 0, 1971.5)) < 4.0:
			_location_label.text = "🏨 ホテル ゆうえんち"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y ホテルに入る"
			return
		var house_action := _house_interaction()
		if _in_house:
			_location_label.text = "じぶんのいえ 2かい" if p.y > 3.0 else "じぶんのいえ"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "📚 数字キー1・2・3で宿題に答える" if house_action == "homework" else \
					"E/Y 勉強机で宿題をする（毎日新しい問題）" if house_action == "desk" else \
					"🛁 E/Y お風呂から出る" if house_action == "bath_out" else \
					"E/Y お風呂に入る" if house_action == "bath" else \
					"E/Y ベッドで寝る" if house_action == "bed" else \
					"E/Y そとへ出る" if house_action == "exit" else \
					"階段で1階へ戻れます" if p.y > 3.0 else \
					"南の階段で2階へ行けます。ベッドで寝られます"
			return
		if house_action == "enter":
			_location_label.text = "じぶんのいえ"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y いえに入る"
			return
		if p.distance_to(Vector3(-42.8, 0, 1949.5)) < 4.0:
			_location_label.text = "🏫 ゆうえんち小学校"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 先生から今日の宿題をもらう" if _school_open() else \
					"学校の時間は10:30〜15:30です"
			return
		for machine in _ticket_machines:
			if p.distance_to(machine + Vector3(0, 1.0, 0)) < 2.4:
				_location_label.text = "🎫 券売機"
				if _prompt_timer <= 0.0:
					_prompt_label.text = "E/Y 切符を買う"
				return
		for gate in _ticket_gates:
			if p.distance_to((gate["pos"] as Vector3) + Vector3(0, 1.0, 0)) < 2.7:
				_location_label.text = "改札（%s）" % gate["station"]
				if _prompt_timer <= 0.0:
					_prompt_label.text = "E/Y 🚃 鉄道カードをタッチして通る"
				return
		for elev in _station_elevators:
			if Vector2(p.x - float(elev["x"]), p.z - float(elev["z"])).length() < 3.1 \
					and (p.y < 2.0 or p.y >= RAIL_ELEV):
				_location_label.text = "♿ エレベーター（%s）" % elev["station"]
				if _prompt_timer <= 0.0:
					_prompt_label.text = "E/Y カードをタッチして%sへ" % \
						("ホーム" if p.y < 2.0 else "1階")
				return
		if p.x < -15.0 and p.z > 68.0 and p.z < 108.0:
			_location_label.text = "🚃 西町三丁目駅" if p.x < -62.0 \
				else "🚃 ゆうえんち駅（西町三丁目線）"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y 西町三丁目線に乗る" \
					if p.y >= RAIL_ELEV and _nishimachi_dwell > 0.0 \
					else "改札でカードをタッチして、エスカレーターか階段でホームへ"
			return
		if p.y < RAIL_ELEV and p.z > 118.0 and p.z < 130.0 \
				and p.x > -4.0 and p.x < 20.0:
			_location_label.text = "高架下"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "電車は上の高架を通るよ"
			return
		if p.y > 60.0 and p.x > 40.0 and p.x < 60.0 and p.z > 1936.0 and p.z < 1956.0:
			_location_label.text = "🏙️ まちタワー てんぼうデッキ"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y エレベーターで1階へ" \
					if _elevator_near() == "top" else "景色を楽しんでね"
			return
		if _elevator_near() == "ground":
			_location_label.text = "🏙️ まちタワー"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y まちタワーの中へ入る"
			return
		if p.x > 2.0 and p.x < 23.0 and p.z > 1966.0 and p.z < 1982.0:
			_location_label.text = "🫧 洗車場"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "電車が通るとブラシと泡でピカピカになります✨"
			return
		if absf(p.x + 58.0) < 17.0 and p.z > 1960.0 and p.z < 1972.0:
			_location_label.text = "🏨 ホテル ゆうえんち（15階建て）"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "マンションと同じ15階建てのホテルです"
			return
		if _in_tower_lobby:
			_location_label.text = "🏙️ まちタワー ロビー"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "東のエレベーターでE/Y。乗っている間にE/Yで途中階に止まります"
			return
		if _in_muse_home:
			_location_label.text = "🏢 ミューズさんのへや（10かい）"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "ミューズさんの近くでSキー：一緒に遊ぶ／Gキー：入口や公園へ一緒に行く"
			return
		if _in_kenta_home:
			_location_label.text = "🏢 健太の家（11かい）"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "ベランダからまちが見えます。玄関のエレベーターでE/Yを押すと1かいへ"
			return
		if p.x > -46.0 and p.x < -14.0 and p.z > 1960.0:
			_location_label.text = "🏢 ゆうえんちマンション（15階建て）"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "E/Y エレベーターでミューズさんのへや（10かい）へ" \
					if p.x > -36.5 and p.x < -32.5 and p.z > 1967.5 and p.z < 1971.8 \
					else "E/Y エレベーターで健太の家（11かい）へ" \
					if absf(p.x + 30.0) <= 2.2 and p.z > 1967.5 and p.z < 1971.8 \
					else "E/Y 健太と話す・G じぶんのいえに誘う" if _kenta_near() and not _kenta_following else "G 健太とお別れする" if _kenta_near() \
					else "15階建てのマンションです。入口から健太の家（11かい）へ行けます"
			return
		if p.x > -67.0 and p.x < -9.0 and p.z > 975.0 and p.z < 1033.0:
			_location_label.text = "ゆうえんちこうえん"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "ブランコ・すべり台・トランポリン・シーソー・かくれんぼ"
			return
		if p.x > -30.0 and p.x < -10.0 and p.z > -19.0 and p.z < -10.0 \
				and p.y < 3.0:
			_location_label.text = "🚂 機関車の車庫"
			if _prompt_timer <= 0.0:
				match _loco_depot_state:
					"ring":
						_prompt_label.text = \
							"お客さんが帰る頃、園内汽車がここへ戻ります"
					"returning":
						_prompt_label.text = "園内汽車が車庫へ戻っています"
					"depot":
						_prompt_label.text = "園内汽車は車庫でおやすみ中です"
					_:
						_prompt_label.text = "園内汽車が車庫を出発しています"
			return
		if p.x > 8.0 and p.x < 28.0 and p.z > 80.0 and p.z < 107.0 \
				and p.y < 3.0:
			_location_label.text = "🚃 鉄道模型の店"
			if _prompt_timer <= 0.0:
				if p.distance_to(Vector3(18, 0, 102.2)) <= 2.4 \
						and p.z <= 103.0:
					_prompt_label.text = "E/Y 鉄道模型を買う"
				elif p.z >= 94.0:
					_prompt_label.text = \
						"棚の鉄道模型を見て、カウンターでE/Yを押すと買えます"
				elif p.z >= 88.0:
					_prompt_label.text = "入口は正面です"
				else:
					_prompt_label.text = \
						"横断歩道を渡ると、鉄道模型の店です"
			return
		if p.z > 140.0 and p.z <= 1926.0:
			_location_label.text = "まちへの道（あと%dm）" % int(1946 - p.z)
			if _prompt_timer <= 0.0:
				_prompt_label.text = "歩くと約5分。電車なら速いよ"
			return
		if p.z > 1926.0:
			_location_label.text = "まち"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "東にじぶんのいえと、まちタワーがあります"
			return
		if p.z > 40.0 and absf(p.x) < 9.0:
			_location_label.text = "ゆうえんち入口"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "好きな乗り物へどうぞ"
			return
		var playground_kind := _playground_near()
		if playground_kind != "":
			_location_label.text = "ゆうえんちこうえん"
			if _prompt_timer <= 0.0:
				var names := {"pg_swing": "ブランコ", "pg_slide": "すべり台",
					"pg_trampoline": "トランポリン", "pg_seesaw": "シーソー"}
				_prompt_label.text = "E/Y %sであそぶ" % names[playground_kind]
			return
		if p.x > -67.0 and p.x < -9.0 and p.z > 975.0 and p.z < 1033.0:
			_location_label.text = "ゆうえんちこうえん"
			if _prompt_timer <= 0.0:
				_prompt_label.text = "ブランコ・すべり台・トランポリン・シーソーであそべるよ"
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
			# inside the train, looking through the cars toward car 1
			target_pos = rider_pos + Vector3(0, 1.9, 3.4)
			look_pos = rider_pos + Vector3(0, 1.2, -8.0)
	elif _state == "elevator":
		var rider_pos := _ride_rider.global_position
		target_pos = rider_pos + Vector3(-14.0, 3.0, 0)
		look_pos = rider_pos + Vector3(0, 1.2, 0)
	elif _state in ["limited", "limited_driver"]:
		var rider_pos := _ride_rider.global_position
		var frame := _limited_route_frame(_limited_s)
		var tangent: Vector2 = frame["tangent"]
		var travel := Vector3(tangent.x, 0, tangent.y)
		if _limited_manual:
			if _limited_dir < 0.0:
				travel = -travel
		elif _limited_state in ["to_kouen_south", "to_town_south", "to_depot"]:
			travel = -travel
		if _first_person:
			target_pos = rider_pos + Vector3(0, 1.7, 0)
			look_pos = rider_pos + Vector3(0, 1.4, 0) + travel * 14.0
		elif _state == "limited":
			var to_car1 := Vector3(tangent.x, 0, tangent.y)
			target_pos = rider_pos + Vector3(0, 1.9, 0) - to_car1 * 3.4
			look_pos = rider_pos + Vector3(0, 1.2, 0) + to_car1 * 8.0
		else:
			target_pos = rider_pos + Vector3(-13.0, 7.0, 0) - travel * 14.0
			look_pos = rider_pos + Vector3(0, 1.2, 0) + travel * 6.0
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
			cos(_cam_yaw) * cos(_cam_pitch)) * (1.35 if _in_bus_kind != "" else 2.8 if _in_haunted or _in_house or _hotel_stage != "" or _tower_floor != "" or _in_tower_lobby or _in_kenta_home or _in_muse_home else _cam_dist)
		target_pos = _player.global_position + Vector3(0, 1.7, 0) + offset
		look_pos = _player.global_position + Vector3(0, 1.5, 0) + forward * 1.6
	if _cam_snap or _first_person:
		camera.global_position = target_pos
		_cam_snap = false
	else:
		var weight := clampf(delta * 45.0, 0.0, 1.0)
		camera.global_position = camera.global_position.lerp(target_pos, weight)
	if camera.global_position.distance_squared_to(look_pos) > 0.01:
		camera.look_at(look_pos, _cart.transform.basis.y if _state == "coaster" else Vector3.UP)
	if _quake_stage == "shaking":
		# the ground shakes wherever the player is: park, town, indoors,
		# on a ride or on a train
		var envelope := sin(PI * clampf(1.0 - _quake_timer / maxf(_quake_duration, 0.01), 0.0, 1.0))
		var amp := 0.22 * _quake_strength * envelope
		camera.global_position += Vector3(sin(_elapsed * 37.0) * amp,
			sin(_elapsed * 43.0 + 1.3) * amp * 0.55,
			cos(_elapsed * 31.0 + 0.7) * amp)
		camera.rotate_object_local(Vector3.FORWARD,
			sin(_elapsed * 29.0) * 0.035 * _quake_strength * envelope)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 4.0, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	var board_down := Input.is_physical_key_pressed(KEY_E) or Input.is_key_pressed(KEY_E) \
		or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ENTER)
	if not Input.get_connected_joypads().is_empty():
		board_down = board_down or Input.is_joy_button_pressed(0, JOY_BUTTON_Y)
	_board_block_timer = maxf(0.0, _board_block_timer - delta)
	if board_down and not _board_key_was_down and not _spawn_selecting \
			and not _elevator_selecting \
			and not _quake_selecting and _board_block_timer <= 0.0:
		_board_or_exit()
	_board_key_was_down = board_down or _elevator_selecting or _quake_selecting
	if _vehicle_kind != "":
		_update_vehicle(delta)
	elif _state == "play" and not _sleeping and not _in_bath \
			and not _spawn_selecting:
		_update_player(delta)
	elif _state == "bumper" and not _quake_train_suspended():
		_update_bumper(delta)
	elif _state == "coaster" and not _quake_train_suspended():
		_update_coaster(delta)


func _read_move_input() -> Vector2:
	if _elevator_selecting or _quake_selecting:
		return Vector2.ZERO
	var ix := 0.0
	var iz := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		ix -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		ix += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		iz += 1.0
	if (Input.is_physical_key_pressed(KEY_S) and not _muse_home_near()) \
			or Input.is_physical_key_pressed(KEY_DOWN):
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
	var speed := (DASH_SPEED if dashing else RUN_SPEED) \
		* (0.0 if _quake_stage == "shaking" else 1.0) \
		* (0.0 if _pose in ["dogeza", "oh_my_god", "aa", "good_job"]
			else 0.35 if _pose == "guard" else 1.0)
	var accel := 42.0 if _player.is_on_floor() else 14.0
	_horiz = _horiz.move_toward(wish * speed, accel * delta)
	if _player.is_on_floor():
		_coyote = 0.12
		if _vy < 0.0:
			_vy = -1.0
	if _jump_buffer > 0.0 and _quake_stage != "shaking" \
			and _in_bus_kind == "" \
			and (_player.is_on_floor() or _coyote > 0.0):
		_vy = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
		_play_sfx("jump", -12.0)
	else:
		_vy = maxf(_vy - GRAVITY * delta, -30.0)
	_player.velocity = Vector3(_horiz.x, _vy, _horiz.z)
	_player.move_and_slide()
	var p := _player.global_position
	if _in_bus_kind != "":
		# walk the aisle: seats on both sides, door steps, front cab
		var bus_node := _vehicle_node(_in_bus_kind)
		var local := bus_node.to_local(p)
		local.y = 0.58
		local.z = clampf(local.z, -3.0, 3.95)
		var near_door := false
		for door_z in _bus_door_zs(_in_bus_kind):
			if absf(local.z - float(door_z)) < 0.65:
				near_door = true
		if local.z > 3.05:
			local.x = clampf(local.x, -0.95, 0.95)
		elif near_door:
			local.x = clampf(local.x, -0.3, 1.02)
		else:
			local.x = clampf(local.x, -0.3, 0.3)
		p = bus_node.to_global(local)
		_vy = 0.0
	elif _in_kenta_home or _in_muse_home:
		p.x = clampf(p.x, -35.6, -24.4)
		p.z = clampf(p.z, 1971.0, 1981.6)
	elif _in_house:
		p.x = clampf(p.x, 32.6, 47.4)
		p.z = clampf(p.z, -425.4, -414.6)
	elif _tower_floor != "":
		p.x = clampf(p.x, -16.4, 16.4)
		p.z = clampf(p.z, -649.4, -630.6)
	elif _in_tower_lobby:
		p.x = clampf(p.x, 40.6, 59.4)
		p.z = clampf(p.z, -506.4, -493.6)
	elif _hotel_stage == "room":
		p.x = clampf(p.x, -6.4, 6.4)
		p.z = clampf(p.z, -604.9, -595.1)
	elif _hotel_stage != "":
		p.x = clampf(p.x, -21.4, 21.4)
		p.z = clampf(p.z, -567.4, -552.6)
	elif _in_haunted:
		p.x = clampf(p.x, -11.0, 11.0)
		p.z = clampf(p.z, -429.0, -411.0)
	elif p.z > 940.0 and p.z < 1060.0 and absf(p.x) > 60.0:
		# east-west road and ひがし町 / にし町 on their ground
		p.x = clampf(p.x, -358.0, 358.0)
		if absf(p.x) > 240.0:
			p.z = clampf(p.z, 948.0, 1052.0)
		else:
			p.z = clampf(p.z, 982.0, 1018.0)
	elif p.z < -330.0 and p.x > -230.0 and p.x < 80.0:
		# road west and きた町 on its ground, north of 北遊園地
		p.x = clampf(p.x, -213.0, 53.0)
		if p.x < -100.0:
			p.z = clampf(p.z, -453.0, -347.0)
		else:
			p.z = clampf(p.z, -418.0, -332.0)
	elif (p.z < -63.0 or p.x > 63.0) and p.x > -70.0:
		# airport and 北遊園地
		p.x = clampf(p.x, -65.0, 188.0)
		p.z = clampf(p.z, -368.0, 2004.0)
	else:
		p.x = clampf(p.x, -112.0 if p.z > 55.0 else -63.0, 63.0)
		p.z = clampf(p.z, -63.0, 2004.0)
		if p.x < -63.0 and p.z < 140.0 \
				and not (p.x > -98.0 and p.x < -86.0 and p.z > 110.0):
			p.x = maxf(p.x, -117.0)
			p.z = clampf(p.z, 59.0, 117.0)
	# 西町トンネル walls are solid boxes; no clamp here, so the
	# emergency exits in the east wall can actually be used
	if p.y < -2.0:
		p = Vector3(0, 0.2, 44)
	_player.global_position = p
	# animate
	var move_speed := _horiz.length()
	if wish.length() > 0.1:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(wish.x, wish.z),
			clampf(delta * 12.0, 0.0, 1.0))
	if not _player.is_on_floor():
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.6, delta * 45.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.6, delta * 45.0)
	elif move_speed > 0.6:
		_walk_phase += delta * move_speed * 1.55
		var swing := sin(_walk_phase) * 0.8
		_arm_l.rotation.x = swing
		_arm_r.rotation.x = -swing
		_leg_l.rotation.x = -swing
		_leg_r.rotation.x = swing
		_visual.position.y = absf(sin(_walk_phase)) * 0.06
	else:
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 45.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 45.0)
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 45.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 45.0)
		_visual.position.y = 0.0
	if _umbrella_open:
		_arm_r.rotation.x = -1.0  # hand on the handle, like the visitors
	if _phone_visible:
		_arm_l.rotation.x = -1.25
	if _flag_mode != 0:
		_arm_r.rotation.x = -2.7
	# poses (Z dogeza / L guard head / 0 Oh my god / 5 aa / Y good job)
	_visual.rotation.x = 0.0
	_visual.scale = Vector3.ONE
	_arm_l.rotation.z = 0.0
	_arm_r.rotation.z = 0.0
	_leg_l.rotation.z = 0.0
	_leg_r.rotation.z = 0.0
	if _pose == "dogeza":
		_visual.rotation.x = 0.95
		_visual.position.y = -0.15
		_arm_l.rotation.x = -1.5
		_arm_r.rotation.x = -1.5
		_leg_l.rotation.x = 1.4
		_leg_r.rotation.x = 1.4
	elif _pose == "oh_my_god":
		# both hands to the cheeks, leaning back in surprise
		_visual.rotation.x = -0.14
		_visual.position.y = absf(sin(_elapsed * 10.0)) * 0.035
		_arm_l.rotation.x = -0.35
		_arm_r.rotation.x = -0.35
		_arm_l.rotation.z = 2.5
		_arm_r.rotation.z = -2.5
		_leg_l.rotation.z = 0.16
		_leg_r.rotation.z = -0.16
	elif _pose == "aa":
		# both hands raised high, saying aa
		_visual.rotation.x = -0.08
		_visual.position.y = absf(sin(_elapsed * 8.0)) * 0.06
		_arm_l.rotation.x = -0.15
		_arm_r.rotation.x = -0.15
		_arm_l.rotation.z = -2.67
		_arm_r.rotation.z = 2.67
		_leg_l.rotation.z = 0.12
		_leg_r.rotation.z = -0.12
	elif _pose == "good_job":
		# right thumb up, left hand on the hip, small proud bounce
		_visual.rotation.x = 0.06
		_visual.position.y = absf(sin(_elapsed * 6.0)) * 0.04
		_arm_r.rotation.x = -0.25
		_arm_r.rotation.z = 2.54
		_arm_l.rotation.x = 0.2
		_arm_l.rotation.z = -0.41
		_leg_l.rotation.z = 0.1
		_leg_r.rotation.z = -0.1
	elif _pose == "guard":
		_visual.rotation.x = 0.35
		_visual.scale = Vector3(1, 0.78, 1)
		_arm_l.rotation.x = -0.4
		_arm_r.rotation.x = -0.4
		_arm_l.rotation.z = 2.7
		_arm_r.rotation.z = -2.7
	if _quake_stage == "shaking" and not _closing and not _closed:
		# same as the visitors: stop where you are and cover your head
		_visual.rotation.x = 0.0
		_visual.scale = Vector3.ONE
		_visual.position.y = 0.0
		_arm_l.rotation.x = -2.6
		_arm_r.rotation.x = -2.6
		_arm_l.rotation.z = 0.0
		_arm_r.rotation.z = 0.0
		_leg_l.rotation.x = 0.0
		_leg_r.rotation.x = 0.0
		_leg_l.rotation.z = 0.0
		_leg_r.rotation.z = 0.0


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
			car.position.x = clampf(car.position.x, -44.4, -25.6)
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
	# keep the alternating diagram paused until its own test below, so
	# the ordinary train simply bounces between the stations and the
	# second ordinary train stays in the depot during the other tests
	_alternating_paused = true
	await get_tree().create_timer(0.6).timeout
	if not _player.is_on_floor():
		failures.append("spawn not on floor")
	if _npcs.size() != 16:
		failures.append("npc count %d" % _npcs.size())
	if _janitor.is_empty() or (_janitor["root"] as Node3D) == null:
		failures.append("janitor missing")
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
	for waypoint in [Vector3(16, 0, 43), Vector3(20, 0, 43),
			Vector3(20, 0, 38.2), Vector3(21.45, 0, 38.7),
			Vector3(21.45, 0, 37.6), Vector3(21.45, 0, 38.6), Vector3(20, 0, 40.5),
			Vector3(20, 0, 43), Vector3(25, 0, 43),
			Vector3(25, 0, 38.2), Vector3(25, 0, 36.1),
			Vector3(25, 0, 38.6), Vector3(25, 0, 43),
			Vector3(30.2, 0, 43), Vector3(30.2, 0, 36.2),
			Vector3(30.2, 0, 43)]:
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
	# wait until the door has actually slid shut (state, not a fixed
	# sleep: at low frame rates a fixed wait can end too early)
	var door_wait := 0.0
	while float(_toilet_doors[0]["open_amount"]) > 0.1 and door_wait < 6.0:
		await get_tree().process_frame
		door_wait += get_process_delta_time()
	var walked_door: Dictionary = _toilet_doors[0]
	if bool(walked_door["locked"]) or float(walked_door["open_amount"]) > 0.1:
		failures.append("automatic toilet door did not slide shut after leaving")
	# automatic door lock: entering the room locks it without pressing E,
	# then approaching the door from inside unlocks it and lets the
	# player walk out. A manual unlock must not be overridden until the
	# player has left the room.
	_teleport(Vector3(30.2, 0.2, 37.8))
	await get_tree().create_timer(0.3).timeout
	var bf_door: Dictionary = _toilet_doors[0]
	if not bool(bf_door["locked"]):
		failures.append("multifunction toilet door did not auto-lock")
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
	var bf_flush: Dictionary = _toilet_flush_buttons[5]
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
		failures.append("multifunction toilet door did not auto-unlock")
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
		failures.append("multifunction toilet door did not manually unlock")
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
	# stall lock: player locks a women's stall and the janitor, whose
	# next goal is inside that room, must stay outside
	_teleport(Vector3(25, 0.2, 35.9))
	await get_tree().create_timer(0.2).timeout
	if not _toggle_stall_lock():
		failures.append("could not lock women's stall")
	var locked_stall := _player_stall()
	if locked_stall.is_empty() or not bool(locked_stall["locked"]):
		failures.append("women's stall is not locked")
	if not _toilet_room_occupied("女性用"):
		failures.append("occupied women's room not detected")
	var janitor_root := _janitor["root"] as Node3D
	janitor_root.position = Vector3(25, 0, 42.5)
	_janitor["index"] = 6
	_janitor["clean"] = 0.0
	await get_tree().create_timer(1.5).timeout
	if janitor_root.position.z < 39.5:
		failures.append("janitor entered locked women's room at %s" % str(janitor_root.position))
	# janitor already mopping inside when the stall is locked: he must
	# stop and leave instead of finishing the clean inside
	janitor_root.position = Vector3(24.2, 0, 36.9)
	_janitor["index"] = 8
	_janitor["clean"] = 6.0
	await get_tree().create_timer(2.5).timeout
	if janitor_root.position.z < 39.5:
		failures.append("janitor stayed inside locked women's room at %s" % str(janitor_root.position))
	# returning to the entrance (R key) while locked must not leave the
	# stall locked forever with the janitor waiting outside
	_return_to_entrance()
	if bool(locked_stall["locked"]) or _toilet_room_occupied("女性用"):
		failures.append("stall still locked after returning to entrance")
	if not _toilet_doors.is_empty():
		_set_toilet_door_locked(_toilet_doors[0], true)
		_return_to_entrance()
		if bool(_toilet_doors[0]["locked"]):
			failures.append("multifunction room still locked after returning to entrance")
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
	# 15:00 snack time: sign appears and the counter serves the snack menu
	_park_minutes = 905.0
	_refresh_snack_time()
	if not _is_snack_time() or not _snack_sign.visible or not _snack_announced:
		failures.append("snack time did not start")
	_board_or_exit()
	await get_tree().create_timer(0.2).timeout
	if _snack_order_index != 0 or _restaurant_food.get_child_count() < 4:
		failures.append("snack order failed index=%d food_children=%d" % [
			_snack_order_index, _restaurant_food.get_child_count()])
	_park_minutes = 600.0
	_refresh_snack_time()
	if _is_snack_time() or _snack_sign.visible:
		failures.append("snack time did not end")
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
	# Santa's sleigh: starts hidden, crosses over the tree, ends hidden
	if _santa.visible:
		failures.append("santa visible before start")
	_start_santa()
	_update_santa(16.0)
	if not _santa.visible or absf(_santa.position.x) > 5.0 \
			or _santa.position.y < 20.0:
		failures.append("santa not over the park mid-flight at %s"
			% str(_santa.position))
	_update_santa(20.0)
	if _santa.visible or _santa_t >= 0.0:
		failures.append("santa did not finish its flight")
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
	_rail_timer = 180.0
	_rail_speed = 0.0
	_rail_at = "park"
	_teleport(Vector3(0, 0.2, 44))
	await get_tree().create_timer(0.15).timeout
	Engine.time_scale = 2.0
	for waypoint in [Vector3(0, 0, 52), Vector3(-13, 0, 65)]:
		var gate_leg_frames := 0
		while gate_leg_frames < 60 * 20:
			var to_gate: Vector3 = waypoint - _player.global_position
			to_gate.y = 0.0
			if to_gate.length() < 0.5:
				break
			_walk_test_dir = to_gate.normalized()
			await get_tree().physics_frame
			gate_leg_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()  # touch the railway card at the ticket gate
	if _ticket_gates.is_empty() or float(_ticket_gates[0]["timer"]) <= 0.0:
		failures.append("ticket gate did not open with the railway card")
	for waypoint in [Vector3(3.2, 0, 65), Vector3(3.2, 0, 80)]:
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
	if _player.global_position.z < 75.0 or _player.global_position.y < RAIL_ELEV:
		failures.append("did not reach park station platform at %s" %
			str(_player.global_position))
	# walk to the level crossing midway to town, cross the track and back
	Engine.time_scale = 2.0
	for waypoint in [Vector3(3.2, 0, 65), Vector3(-9, 0, 65)]:
		var down_leg_frames := 0
		while down_leg_frames < 60 * 20:
			var to_down: Vector3 = waypoint - _player.global_position
			to_down.y = 0.0
			if to_down.length() < 0.5:
				break
			_walk_test_dir = to_down.normalized()
			await get_tree().physics_frame
			down_leg_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()  # touch the card again to leave through the gate
	for waypoint in [Vector3(-18.5, 0, 65),
			Vector3(-18.5, 0, 124), Vector3(20, 0, 124),
			Vector3(16.2, 0, 1928.6)]:
		var leg_frames := 0
		while leg_frames < 60 * 25:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 25:
			failures.append("level crossing walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	# emergency stop button at the crossing: stop an approaching train
	if _emergency_buttons.size() != 5:
		failures.append("emergency buttons missing count=%d" % _emergency_buttons.size())
	_rail_center_z = 112.0
	_rail_dir = 1.0
	_rail_speed = 8.0
	_rail_state = "run"
	_rail_at = ""
	_board_or_exit()
	if not _rail_emergency:
		failures.append("emergency button did not engage")
	Engine.time_scale = 3.0
	var emergency_frames := 0
	while _rail_speed > 0.01 and emergency_frames < 60 * 10:
		await get_tree().process_frame
		emergency_frames += 1
	Engine.time_scale = 1.0
	if _rail_speed > 0.01 or _rail_center_z >= 124.0:
		failures.append("emergency stop failed z=%f speed=%f" % [
			_rail_center_z, _rail_speed])
	_board_or_exit()
	if _rail_emergency:
		failures.append("emergency button did not reset")
	# after recovery the train resumes toward town with doors shut,
	# instead of dwelling mid-track and heading back to the park
	var recovery_z := _rail_center_z
	Engine.time_scale = 3.0
	var recovery_frames := 0
	while _rail_center_z <= recovery_z + 2.0 and recovery_frames < 60 * 6:
		await get_tree().process_frame
		recovery_frames += 1
	Engine.time_scale = 1.0
	if _rail_dir <= 0.0 or _rail_center_z <= recovery_z + 2.0 \
			or _rail_door_amount > 0.05:
		failures.append("emergency recovery did not resume to town z=%f->%f dir=%f doors=%f" % [
			recovery_z, _rail_center_z, _rail_dir, _rail_door_amount])
	_rail_center_z = 80.0
	_rail_dir = 1.0
	_rail_speed = 0.0
	_rail_state = "dwell"
	_rail_timer = 180.0
	_rail_at = "park"
	_place_rail_cars(1.0)
	Engine.time_scale = 2.0
	for waypoint in [Vector3(20, 0, 124), Vector3(-18.5, 0, 124),
			Vector3(-13, 0, 65)]:
		var back_leg_frames := 0
		while back_leg_frames < 60 * 25:
			var to_back: Vector3 = waypoint - _player.global_position
			to_back.y = 0.0
			if to_back.length() < 0.5:
				break
			_walk_test_dir = to_back.normalized()
			await get_tree().physics_frame
			back_leg_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()  # touch the card at the gate again
	for waypoint in [Vector3(3.2, 0, 65), Vector3(3.2, 0, 80)]:
		var leg_frames := 0
		while leg_frames < 60 * 25:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 25:
			failures.append("level crossing walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	if not _crossing_arms.is_empty():
		failures.append("level crossing barriers should be gone (viaduct)")
	if absf(_rail_cars[0].position.y - (RAIL_ELEV + 0.18)) > 0.01:
		failures.append("train is not on the viaduct y=%f" % _rail_cars[0].position.y)
	# platform doors: open at the park station where the train stands,
	# closed at the town station
	if _platform_doors.size() != 72:
		failures.append("platform doors missing count=%d" % _platform_doors.size())
	var park_door_open := false
	var town_door_closed := true
	for platform_door in _platform_doors:
		var offset := absf((platform_door["node"] as Node3D).position.z
			- float(platform_door["closed_z"]))
		if float(platform_door["station_z"]) == 80.0 and offset > 0.7:
			park_door_open = true
		if float(platform_door["station_z"]) == 1946.0 and offset > 0.1:
			town_door_closed = false
	if not park_door_open or not town_door_closed:
		failures.append("platform doors not synced park_open=%s town_closed=%s" % [
			str(park_door_open), str(town_door_closed)])
	# the train stops at こうえん駅 next door, then walk into the big plaza
	_rail_timer = 0.1
	Engine.time_scale = 2.0
	var kouen_frames := 0
	while not (_rail_state == "dwell" and _rail_at == "kouen") and kouen_frames < 60 * 30:
		await get_tree().process_frame
		kouen_frames += 1
	Engine.time_scale = 1.0
	if _rail_at != "kouen":
		failures.append("train did not stop at kouen station at=%s z=%f" % [
			_rail_at, _rail_center_z])
	_rail_timer = 180.0
	Engine.time_scale = 2.0
	var playground_legs := {
		"pg_slide": [Vector3(3.2, 0, 104), Vector3(-6, 0, 104),
			Vector3(-16, 0, 96), Vector3(-22, 0, 82.8)],
		"pg_swing": [Vector3(-38, 0, 88), Vector3(-54, 0, 91.2)],
		"pg_trampoline": [Vector3(-54, 0, 104), Vector3(-54, 0, 123.4)],
		"pg_seesaw": [Vector3(-38, 0, 120), Vector3(-22, 0, 123.2)],
	}
	for kind in playground_legs:
		for waypoint in playground_legs[kind]:
			var leg_frames := 0
			while leg_frames < 60 * 25:
				var to_wp: Vector3 = waypoint - _player.global_position
				to_wp.y = 0.0
				if to_wp.length() < 0.5:
					break
				_walk_test_dir = to_wp.normalized()
				await get_tree().physics_frame
				leg_frames += 1
			if leg_frames >= 60 * 25:
				failures.append("playground walk blocked at %s heading %s" % [
					str(_player.global_position), str(waypoint)])
				break
		_walk_test_dir = Vector3.ZERO
		_horiz = Vector3.ZERO
		_board_or_exit()
		if _state != "ride" or _ride_kind != kind:
			failures.append("playground %s did not start state=%s kind=%s" % [
				kind, _state, _ride_kind])
			continue
		await get_tree().create_timer(5.2 if kind == "pg_slide" else 1.6).timeout
		var rider_pos := _ride_rider.global_position
		if kind == "pg_slide" and rider_pos.z < 90.5:
			failures.append("playground slide did not slide down pos=%s" % str(rider_pos))
		if kind == "pg_trampoline" and rider_pos.y < 0.7:
			failures.append("playground trampoline rider too low pos=%s" % str(rider_pos))
		_board_or_exit()
		if _state != "play":
			failures.append("playground %s did not finish" % kind)
	for waypoint in [Vector3(-16, 0, 112), Vector3(-6, 0, 119),
			Vector3(3.2, 0, 119), Vector3(3.2, 0, 118)]:
		var leg_frames := 0
		while leg_frames < 60 * 25:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			leg_frames += 1
		if leg_frames >= 60 * 25:
			failures.append("walk back to kouen station blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	# board at the front cab: one-man driver operation to town
	_board_or_exit()
	if _state != "driver" or not _rail_manual:
		failures.append("did not become the train driver")
	_board_or_exit()  # close the doors
	if _rail_doors_open:
		failures.append("driver could not close the doors")
	Engine.time_scale = 3.0
	var rail_frames := 0
	var crossing_lowered := false
	while rail_frames < 60 * 120:
		var remaining := 1946.0 - _rail_center_z
		if _rail_center_z > 112.0 and _rail_center_z < 136.0 \
				and _crossing_amount > 0.85:
			crossing_lowered = true
		if remaining <= 0.4 and _rail_speed <= 0.05:
			break
		# accelerate, then brake to stop at the town station marker
		_rail_test_input = 1.0 if _rail_speed < clampf(remaining * 0.45, 0.0, 12.0) else -1.0
		await get_tree().process_frame
		rail_frames += 1
	_rail_test_input = 0.0
	Engine.time_scale = 1.0
	if absf(_rail_center_z - 1946.0) > 2.5 or _rail_speed > 0.1:
		failures.append("driver did not stop at town station z=%f speed=%f" % [
			_rail_center_z, _rail_speed])
	if not crossing_lowered:
		failures.append("level crossing barriers did not lower for the train")
	_board_or_exit()  # open the doors
	if not _rail_doors_open:
		failures.append("driver could not open the doors at town station")
	await get_tree().create_timer(0.8).timeout
	var town_door_open := false
	for platform_door in _platform_doors:
		if float(platform_door["station_z"]) == 1946.0 and absf(
				(platform_door["node"] as Node3D).position.z
				- float(platform_door["closed_z"])) > 0.7:
			town_door_open = true
	if not town_door_open:
		failures.append("town platform doors did not open with the train doors")
	# driver continues southbound into the depot, stops there, opens
	# the doors and gets off; the second train takes over
	_alternating_paused = false
	_board_or_exit()  # close the doors at town
	Engine.time_scale = 3.0
	rail_frames = 0
	while rail_frames < 60 * 120:
		if _rail_in_depot and _rail_speed <= 0.01:
			break
		var depot_remaining := 1986.0 - _rail_center_z
		_rail_test_input = 1.0 if _rail_speed < clampf(depot_remaining * 0.45, 0.0, 5.0) else -1.0
		await get_tree().process_frame
		rail_frames += 1
	_rail_test_input = 0.0
	Engine.time_scale = 1.0
	if not _rail_in_depot or absf(_rail_center_z - 1986.0) > 0.1 \
			or _active_train != "limited":
		failures.append("driver did not stop in the depot z=%f depot=%s active=%s" % [
			_rail_center_z, str(_rail_in_depot), _active_train])
	_board_or_exit()  # open the doors in the depot
	if not _rail_doors_open:
		failures.append("driver could not open the doors in the depot")
	_exit_railway()
	if _rail_manual or _state != "play" \
			or absf(_player.global_position.z - 1986.0) > 0.5:
		failures.append("driver did not get off in the depot at %s" % str(_player.global_position))
	# board again at the north cab as driver and drive back to town.
	# (test setup: second train home again, swap pause over)
	_alternating_paused = true
	_reset_limited()
	_active_train = "ordinary"
	_swap_timer = 0.0
	Engine.time_scale = 2.0
	for waypoint in [Vector3(5.2, 0, 1974)]:
		var depot_walk_frames := 0
		while depot_walk_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			depot_walk_frames += 1
		if depot_walk_frames >= 60 * 20:
			failures.append("walk to depot north cab blocked at %s" % str(_player.global_position))
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "driver" or not _rail_manual:
		failures.append("did not become driver in the depot")
	_board_or_exit()  # close the doors
	Engine.time_scale = 3.0
	rail_frames = 0
	while rail_frames < 60 * 120:
		var town_remaining := _rail_center_z - 1946.0
		if town_remaining <= 0.4 and _rail_speed <= 0.05:
			break
		_rail_test_input = 1.0 if _rail_speed < clampf(town_remaining * 0.45, 0.0, 5.0) else -1.0
		await get_tree().process_frame
		rail_frames += 1
	_rail_test_input = 0.0
	Engine.time_scale = 1.0
	if absf(_rail_center_z - 1946.0) > 2.5 or _rail_speed > 0.1 or _rail_in_depot:
		failures.append("driver did not drive from depot to town z=%f" % _rail_center_z)
	_board_or_exit()  # open the doors at town
	_exit_railway()
	if _rail_manual:
		failures.append("train did not return to timetable after driving")
	_rail_timer = 60.0
	if _state != "play" or _player.global_position.z < 1942.0:
		failures.append("did not get off at town station at %s" % str(_player.global_position))
	Engine.time_scale = 2.0
	for waypoint in [Vector3(3.2, 0, 1961), Vector3(-8, 0, 1961),
			Vector3(-8, 0, 1946), Vector3(-16, 0, 1946),
			Vector3(-8, 0, 1946), Vector3(-4, 0, 1966),
			Vector3(24, 0, 1966), Vector3(24, 0, 1936),
			Vector3(28, 0, 1936), Vector3(28, 0, 1934)]:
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
	print("AUTOTEST_CHECKPOINT # enter the player's house, sleep until ")
	# enter the player's house, sleep until morning, then leave
	_rail_timer = 900.0  # keep the return train waiting at town
	_board_or_exit()
	if not _in_house:
		failures.append("did not enter player house")
	# up the stairs, walk around the second floor, come back down
	Engine.time_scale = 2.0
	for waypoint in [Vector3(40, 0, -418), Vector3(40, 0, -414.8),
			Vector3(41.2, 0, -415.1),
			Vector3(47.4, 4, -415.1),
			Vector3(47.4, 4, -418), Vector3(43.8, 4, -420), Vector3(36, 4, -420)]:
		var stair_frames := 0
		while stair_frames < 60 * 15:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			stair_frames += 1
		if stair_frames >= 60 * 15:
			failures.append("stairs/second floor walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	if _player.global_position.y < 3.5:
		failures.append("did not reach house second floor y=%f" % _player.global_position.y)
	# homework at the study desk (daily questions)
	# school: pick up today's homework from the teacher in school hours
	var school_cfg := ConfigFile.new()
	school_cfg.set_value("homework", "done_date", "")
	school_cfg.set_value("homework", "received_date", "")
	school_cfg.save("user://homework.cfg")
	var saved_minutes := _park_minutes
	_park_minutes = 700.0
	_in_house = false
	_house_room.visible = false
	_teleport(Vector3(-42.8, 0.2, 1951.5))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	var check_cfg := ConfigFile.new()
	check_cfg.load("user://homework.cfg")
	if str(check_cfg.get_value("homework", "received_date", "")) != _homework_today():
		failures.append("did not receive homework at school")
	_park_minutes = saved_minutes
	_in_house = true
	_house_room.visible = true
	_teleport(Vector3(34.5, 4.2, -422.6))
	await get_tree().create_timer(0.15).timeout
	var hw_cfg := ConfigFile.new()
	hw_cfg.set_value("homework", "done_date", "")
	hw_cfg.set_value("homework", "received_date", _homework_today())
	hw_cfg.save("user://homework.cfg")
	_teleport(Vector3(34.5, 4.2, -422.6))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if not _homework_active:
		failures.append("homework did not start at the desk")
	if _homework_choices.size() == 3 and (_homework_choices[0] == _homework_choices[1]
			or _homework_choices[1] == _homework_choices[2]
			or _homework_choices[0] == _homework_choices[2]):
		failures.append("homework choices are not distinct")
	var hw_first_answer := int(_homework_questions[0][1])
	for hw_i in _homework_choices.size():
		if int(_homework_choices[hw_i]) != hw_first_answer:
			_answer_homework(hw_i)
			break
	if not _homework_active or _homework_index != 0 \
			or not _prompt_label.text.contains("宿題 1/3"):
		failures.append("wrong homework answer hid the question")
	_teleport(Vector3(40, 0.2, -415.6))
	await get_tree().create_timer(0.15).timeout
	if _house_interaction() != "exit":
		failures.append("homework blocks leaving the house: %s"
			% _house_interaction())
	_teleport(Vector3(34.5, 4.2, -422.6))
	await get_tree().create_timer(0.15).timeout
	var hw_guard := 0
	while _homework_active and hw_guard < 12:
		var hw_answer := int(_homework_questions[_homework_index][1])
		_answer_homework(_homework_choices.find(hw_answer))
		hw_guard += 1
	if _homework_active:
		failures.append("homework did not finish")
	for waypoint in [Vector3(43.8, 4, -420), Vector3(47.4, 4, -418),
			Vector3(47.4, 4, -415.1), Vector3(41.2, 0, -415.1), Vector3(40, 0, -414.8)]:
		var down_frames := 0
		while down_frames < 60 * 15:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			down_frames += 1
		if down_frames >= 60 * 15:
			failures.append("stairs down blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	if _player.global_position.y > 1.0:
		failures.append("did not come back downstairs y=%f" % _player.global_position.y)
	var house_frames := 0
	while house_frames < 60 * 15:
		var to_bed := Vector3(36.6, 0, -423.4) - _player.global_position
		to_bed.y = 0.0
		if to_bed.length() < 0.5:
			break
		_walk_test_dir = to_bed.normalized()
		await get_tree().physics_frame
		house_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	if _house_interaction() != "bed":
		failures.append("could not reach the bed at %s" % str(_player.global_position))
	_park_minutes = 1200.0
	_set_day_phase(2, true)
	_board_or_exit()
	if not _sleeping:
		failures.append("did not start sleeping")
	Engine.time_scale = 3.0
	var sleep_frames := 0
	while _sleeping and sleep_frames < 60 * 10:
		await get_tree().process_frame
		sleep_frames += 1
	Engine.time_scale = 1.0
	if _sleeping or _park_minutes != 600.0 or not _in_house:
		failures.append("did not wake next morning minutes=%f" % _park_minutes)
	# bath: walk to the tub, soak, get out
	Engine.time_scale = 2.0
	for waypoint in [Vector3(36.4, 0, -415.8)]:
		var bath_frames := 0
		while bath_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			bath_frames += 1
		if bath_frames >= 60 * 20:
			failures.append("walk to bath blocked at %s" % str(_player.global_position))
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if not _in_bath:
		failures.append("did not get into the bath")
	_board_or_exit()
	if _in_bath:
		failures.append("did not get out of the bath")
	_teleport(Vector3(40, 0.2, -415.6))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _in_house:
		failures.append("did not leave player house")
	# mansion: walk to the entrance, ride up to Kenta's 11F home,
	# step onto the balcony, come back down, invite Kenta (G) and
	# walk home with him following, then let him into the house
	_rail_timer = 900.0
	Engine.time_scale = 2.0
	for waypoint in [Vector3(28, 0, 1936), Vector3(24, 0, 1936),
			Vector3(24, 0, 1966), Vector3(-30, 0, 1966),
			Vector3(-30, 0, 1970)]:
		var mansion_frames := 0
		while mansion_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			mansion_frames += 1
		if mansion_frames >= 60 * 20:
			failures.append("walk to mansion blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	await get_tree().create_timer(0.4).timeout
	if not _in_kenta_home or _player.global_position.y < 29.0:
		failures.append("did not enter kenta home pos=%s" % str(_player.global_position))
	for waypoint in [Vector3(-30.7, 30, 1980.5), Vector3(-30.7, 30, 1976),
			Vector3(-30, 30, 1972.3), Vector3(-30.7, 30, 1976),
			Vector3(-30.7, 30, 1980.5), Vector3(-27.5, 30, 1980.5)]:
		var kenta_room_frames := 0
		while kenta_room_frames < 60 * 15:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			kenta_room_frames += 1
		if kenta_room_frames >= 60 * 15:
			failures.append("kenta home walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
		if waypoint == Vector3(-30, 30, 1972.3) and \
				(_player.global_position.z > 173.5 or _player.global_position.y < 29.0):
			failures.append("did not reach kenta balcony pos=%s" % str(_player.global_position))
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	await get_tree().create_timer(0.3).timeout
	if _in_kenta_home or _player.global_position.y > 1.0:
		failures.append("did not leave kenta home pos=%s" % str(_player.global_position))
	if _mansion_body and _mansion_body.collision_layer != 1:
		failures.append("mansion collision not restored after kenta home")
	var invite_frames := 0
	while not _kenta_near() and invite_frames < 60 * 20:
		var to_kenta: Vector3 = (_kenta["root"] as Node3D).position \
			- _player.global_position
		to_kenta.y = 0.0
		_walk_test_dir = to_kenta.normalized()
		await get_tree().physics_frame
		invite_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_invite_kenta()
	if not _kenta_following:
		failures.append("kenta invite did not start following")
	for waypoint in [Vector3(-30, 0, 1966), Vector3(24, 0, 1966),
			Vector3(24, 0, 1936), Vector3(28, 0, 1934)]:
		var invite_walk_frames := 0
		while invite_walk_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			invite_walk_frames += 1
		if invite_walk_frames >= 60 * 20:
			failures.append("walk home with kenta blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	_board_or_exit()
	if not _in_house:
		failures.append("E at house door with kenta following did not enter house")
	elif (_kenta["root"] as Node3D).position.distance_to(Vector3(43.5, 0, -419)) > 1.0:
		failures.append("kenta did not come inside house pos=%s" % str((_kenta["root"] as Node3D).position))
	_teleport(Vector3(40, 0.2, -415.6))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _in_house:
		failures.append("did not leave player house after kenta visit")
	_invite_kenta()
	if _kenta_following:
		failures.append("kenta goodbye did not stop following")
	# hotel: walk in, elevator to 15F, enter a guest room, come back out
	Engine.time_scale = 2.0
	for waypoint in [Vector3(28, 0, 1966), Vector3(-58, 0, 1966),
			Vector3(-58, 0, 1970.5)]:
		var hotel_frames := 0
		while hotel_frames < 60 * 30:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			hotel_frames += 1
		if hotel_frames >= 60 * 30:
			failures.append("walk to hotel blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	if _hotel_stage != "lobby":
		failures.append("did not enter hotel lobby stage=%s" % _hotel_stage)
	for waypoint in [Vector3(-12, 0, -560), Vector3(-2, 0, -565.5)]:
		var lobby_frames := 0
		while lobby_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			lobby_frames += 1
		if lobby_frames >= 60 * 20:
			failures.append("hotel lobby walk blocked at %s" % str(_player.global_position))
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	if _hotel_stage != "floor":
		failures.append("hotel elevator did not reach guest floor")
	for waypoint in [Vector3(14, 0, -560), Vector3(14, 0, -565.5)]:
		var floor_frames := 0
		while floor_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			floor_frames += 1
		if floor_frames >= 60 * 20:
			failures.append("hotel floor walk blocked at %s" % str(_player.global_position))
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	if _hotel_stage != "room" or _hotel_room_no != 1503:
		failures.append("did not enter hotel room 1503 stage=%s no=%d" % [
			_hotel_stage, _hotel_room_no])
	for waypoint in [Vector3(6.0, 0, -595.3), Vector3(0, 0, -595.3),
			Vector3(0, 0, -598), Vector3(-2.4, 0, -598),
			Vector3(-2.4, 0, -601), Vector3(-2.4, 0, -598),
			Vector3(0, 0, -598), Vector3(0, 0, -595.3),
			Vector3(6.0, 0, -595.3), Vector3(6.0, 0, -596.5)]:
		var room_frames := 0
		while room_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			room_frames += 1
		if room_frames >= 60 * 20:
			failures.append("hotel room walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	_board_or_exit()
	if _hotel_stage != "floor":
		failures.append("did not leave hotel room")
	_teleport(Vector3(20.5, 0.2, -565.5))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _hotel_stage != "lobby":
		failures.append("hotel elevator did not return to lobby")
	_teleport(Vector3(-20.5, 0.2, -554.5))
	await get_tree().create_timer(0.15).timeout
	_board_or_exit()
	if _hotel_stage != "":
		failures.append("did not leave hotel")
	_teleport(Vector3(28, 0.2, 1936))
	await get_tree().create_timer(0.15).timeout
	# derailment: recovery, then a slow test run
	_start_derailment("rail")
	if _derail_train != "rail":
		failures.append("derailment did not start")
	Engine.time_scale = 3.0
	var derail_frames := 0
	while _derail_train != "" and derail_frames < 60 * 20:
		await get_tree().physics_frame
		derail_frames += 1
	Engine.time_scale = 1.0
	if _test_run_train != "rail":
		failures.append("test run did not start after derailment")
	_test_run_train = ""
	_rail_speed = 0.0
	# earthquake: trains are suspended, the inspector walks the park
	# checking for anything collapsed, then trains run late and slow
	_phone_visible = true
	_phone_panel.visible = true
	if not _start_earthquake(true, true) or _quake_stage != "shaking":
		failures.append("earthquake did not start stage=%s" % _quake_stage)
	_update_phone()
	if not ("地震のため運転見合わせ" in _phone_label.text):
		failures.append("phone did not show earthquake suspension")
	if absf(_quake_damage_node.rotation.z) < 0.3:
		failures.append("earthquake did not tilt the information board")
	var quake_rail_z := _rail_center_z
	_rail_timer = 0.0
	_quake_timer = 0.01
	Engine.time_scale = 4.0
	var quake_frames := 0
	while _quake_stage == "shaking" and quake_frames < 60 * 10:
		await get_tree().physics_frame
		quake_frames += 1
	if _quake_stage != "inspecting":
		failures.append("earthquake did not move to inspection stage=%s" \
			% _quake_stage)
	await get_tree().create_timer(0.5).timeout
	if absf(_rail_center_z - quake_rail_z) > 0.05 or _rail_speed > 0.05:
		failures.append("train moved during earthquake suspension z=%f speed=%f" \
			% [_rail_center_z, _rail_speed])
	quake_frames = 0
	while _quake_stage == "inspecting" and quake_frames < 60 * 45:
		await get_tree().physics_frame
		quake_frames += 1
	Engine.time_scale = 1.0
	if _quake_stage != "delayed":
		failures.append("inspector did not finish the park check stage=%s checked=%d" \
			% [_quake_stage, _quake_checked.size()])
	if _quake_checked.size() < 8:
		failures.append("inspector checked too few places %d" \
			% _quake_checked.size())
	if not _quake_damage_found or absf(_quake_damage_node.rotation.z) > 0.03:
		failures.append("inspector did not repair the information board")
	_update_phone()
	if not ("遅れています" in _phone_label.text) \
			or _quake_speed_cap(40.0) > 5.01:
		failures.append("phone did not show earthquake delay")
	_quake_timer = 0.01
	quake_frames = 0
	while _quake_stage != "" and quake_frames < 60 * 10:
		await get_tree().physics_frame
		quake_frames += 1
	if _quake_stage != "" or _quake_banner.visible:
		failures.append("earthquake delay did not end stage=%s" % _quake_stage)
	_phone_visible = false
	_phone_panel.visible = false
	# skyscraper: walk to the tower, ride the elevator to the
	# rooftop deck, walk around it, ride back down
	_rail_timer = 600.0  # keep the return train waiting at town
	Engine.time_scale = 2.0
	for waypoint in [Vector3(28, 0, 1936), Vector3(24, 0, 1936),
			Vector3(24, 0, 1966), Vector3(31.5, 0, 1966), Vector3(31.5, 0, 1946)]:
		var tower_frames := 0
		while tower_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			tower_frames += 1
		if tower_frames >= 60 * 20:
			failures.append("walk to skyscraper blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	if _elevator_near() != "ground":
		failures.append("not at elevator entrance pos=%s" % str(_player.global_position))
	_board_or_exit()
	if not _in_tower_lobby:
		failures.append("did not enter tower lobby")
	Engine.time_scale = 2.0
	for waypoint in [Vector3(50, 0, -500), Vector3(58, 0, -500)]:
		var lobby_frames := 0
		while lobby_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			lobby_frames += 1
		if lobby_frames >= 60 * 20:
			failures.append("lobby walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if not _elevator_selecting or not _elevator_select_panel.visible:
		failures.append("elevator destination selector did not open")
	_choose_elevator_destination("top")
	if _state != "elevator":
		failures.append("did not board elevator")
	Engine.time_scale = 3.0
	var elevator_frames := 0
	while _elevator_state != "top" and elevator_frames < 60 * 20:
		await get_tree().process_frame
		elevator_frames += 1
	Engine.time_scale = 1.0
	if _elevator_state != "top" or _player.global_position.y < 819.0:
		failures.append("elevator did not reach rooftop y=%f" % _player.global_position.y)
	Engine.time_scale = 2.0
	for waypoint in [Vector3(44, 820, 1940), Vector3(56, 820, 1940),
			Vector3(56, 820, 1952), Vector3(44, 820, 1952), Vector3(43, 820, 1946)]:
		var deck_frames := 0
		while deck_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			deck_frames += 1
		if deck_frames >= 60 * 20 or _player.global_position.y < 819.0:
			failures.append("rooftop deck walk blocked/fell at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	if _elevator_near() != "top":
		failures.append("not at rooftop elevator pos=%s" % str(_player.global_position))
	_board_or_exit()
	_choose_elevator_destination("ground")
	Engine.time_scale = 3.0
	elevator_frames = 0
	while _elevator_state != "ground" and elevator_frames < 60 * 20:
		await get_tree().process_frame
		elevator_frames += 1
	Engine.time_scale = 1.0
	if _elevator_state != "ground" or _player.global_position.y > 3.0:
		failures.append("elevator did not return to ground y=%f" % _player.global_position.y)
	if not _in_tower_lobby:
		failures.append("elevator did not return to lobby")
	# intermediate floors: stop at the mall, earthquake stop at the
	# restaurant, international center country panel, back to the lobby
	_player.global_position = Vector3(58, 0.2, -500)
	_board_or_exit()
	_choose_elevator_destination("mall")
	if _board_block_timer <= 0.0:
		failures.append("confirm Enter could retrigger board action")
	if _state != "elevator":
		failures.append("did not board elevator for intermediate floors")
	if _elevator_stop_floor != "mall":
		failures.append("elevator stop request was not mall")
	Engine.time_scale = 3.0
	var floor_frames := 0
	while _tower_floor == "" and floor_frames < 60 * 20:
		await get_tree().process_frame
		floor_frames += 1
	Engine.time_scale = 1.0
	if _tower_floor != "mall":
		failures.append("elevator did not stop at mall floor=%s" % _tower_floor)
	Engine.time_scale = 2.0
	for waypoint in [Vector3(14, 0, -635), Vector3(0, 0, -635), Vector3(14, 0, -635), Vector3(14.5, 0, -643.2)]:
		var mall_frames := 0
		while mall_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			mall_frames += 1
		if mall_frames >= 60 * 20:
			failures.append("mall walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	_choose_elevator_destination("former3")
	if _state != "elevator":
		failures.append("did not resume elevator from mall")
	Engine.time_scale = 3.0
	floor_frames = 0
	while _elevator_y < 95.0 and _elevator_state == "up" \
			and floor_frames < 60 * 20:
		await get_tree().process_frame
		floor_frames += 1
	# start the earthquake at a known height: at low frame rates one
	# step can jump past 40F into the warning state, which used to
	# leave the cabin waiting there (now it lets the player off)
	if _elevator_state == "up":
		_elevator_y = maxf(_elevator_y, 110.0)
	_start_earthquake(true, true)
	var quake_wait := 0.0
	while _tower_floor == "" and quake_wait < 30.0:
		await get_tree().process_frame
		quake_wait += get_process_delta_time()
	Engine.time_scale = 1.0
	if _tower_floor != "former3":
		failures.append("earthquake elevator stop was %s" % _tower_floor)
	var umayyad_pos := Vector3.ZERO
	for panel in _country_panels:
		if panel["country"] == "🌙 ウマイヤ朝":
			umayyad_pos = panel["pos"]
	_player.global_position = umayyad_pos + Vector3(0, 0.2, 1.6)
	_board_or_exit()
	if not _intro_panel.visible or not ("ダマスカス" in _intro_label.text):
		failures.append("umayyad introduction did not show")
	_board_or_exit()
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	if _state != "play":
		failures.append("elevator resumed during earthquake inspection")
	_reset_earthquake(false)
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	_choose_elevator_destination("former2")
	if _elevator_stop_floor != "former2":
		failures.append("elevator destination was not former2")
	Engine.time_scale = 3.0
	var warning_wait := 0.0
	while _elevator_state != "warning" and warning_wait < 30.0:
		await get_tree().process_frame
		warning_wait += get_process_delta_time()
	Engine.time_scale = 1.0
	if _elevator_state != "warning" or not ("旧国注意" in _intro_label.text):
		failures.append("60F former-country warning did not show")
	_board_or_exit()
	if _tower_floor != "former2":
		failures.append("did not enter former2 floor %s" % _tower_floor)
	var ceylon_pos := Vector3.ZERO
	for panel in _country_panels:
		if panel["country"] == "🍵 セイロン":
			ceylon_pos = panel["pos"]
	_player.global_position = ceylon_pos + Vector3(0, 0.2, 1.6)
	_board_or_exit()
	if not _intro_panel.visible or not ("セイロンティー" in _intro_label.text):
		failures.append("ceylon introduction did not show")
	_board_or_exit()
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	_choose_elevator_destination("restaurant")
	Engine.time_scale = 3.0
	floor_frames = 0
	while _tower_floor != "restaurant" and floor_frames < 60 * 30:
		await get_tree().process_frame
		floor_frames += 1
	Engine.time_scale = 1.0
	if _tower_floor != "restaurant":
		failures.append("did not enter 65F restaurant floor %s" % _tower_floor)
	_former_warned = false
	_former_warned_floors.clear()
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	_choose_elevator_destination("former")
	if _elevator_stop_floor != "former":
		failures.append("elevator stop request was not former")
	Engine.time_scale = 3.0
	var warning_wait2 := 0.0
	while _elevator_state != "warning" and warning_wait2 < 30.0:
		await get_tree().process_frame
		warning_wait2 += get_process_delta_time()
	Engine.time_scale = 1.0
	if _elevator_state != "warning" or not _intro_panel.visible \
			or not ("旧国注意" in _intro_label.text):
		failures.append("former-country warning did not show")
	_board_or_exit()
	if _tower_floor != "former":
		failures.append("did not enter former floor %s" % _tower_floor)
	var ussr_pos := Vector3.ZERO
	for panel in _country_panels:
		if panel["country"] == "⭐ ソビエト連邦":
			ussr_pos = panel["pos"]
	_player.global_position = ussr_pos + Vector3(0, 0.2, 1.6)
	_board_or_exit()
	if not _intro_panel.visible or not ("モスクワ" in _intro_label.text):
		failures.append("ussr introduction did not show")
	_board_or_exit()
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	_choose_elevator_destination("international")
	if _elevator_stop_floor != "international":
		failures.append("elevator stop request was not international")
	Engine.time_scale = 3.0
	floor_frames = 0
	while _tower_floor == "" and floor_frames < 60 * 30:
		await get_tree().process_frame
		floor_frames += 1
	Engine.time_scale = 1.0
	if _tower_floor != "international" or _country_panels.size() < 86:
		failures.append("international center missing floor=%s panels=%d" % [
			_tower_floor, _country_panels.size()])
	var france_pos := Vector3.ZERO
	for panel in _country_panels:
		if panel["country"] == "🇫🇷 フランス":
			france_pos = panel["pos"]
	_player.global_position = france_pos + Vector3(0, 0.2, 1.6)
	_board_or_exit()
	if not _intro_panel.visible or not ("ボンジュール" in _intro_label.text):
		failures.append("france introduction did not show")
	_board_or_exit()
	# up one more stop: 90F obscure countries
	_player.global_position = Vector3(14.5, 0.2, -643.2)
	_board_or_exit()
	_choose_elevator_destination("obscure")
	if _elevator_stop_floor != "obscure":
		failures.append("elevator stop request was not obscure")
	Engine.time_scale = 3.0
	floor_frames = 0
	while _tower_floor == "" and floor_frames < 60 * 30:
		await get_tree().process_frame
		floor_frames += 1
	Engine.time_scale = 1.0
	if _tower_floor != "obscure":
		failures.append("did not reach obscure floor %s" % _tower_floor)
	var bhutan_pos := Vector3.ZERO
	for panel in _country_panels:
		if panel["country"] == "🇧🇹 ブータン":
			bhutan_pos = panel["pos"]
	_player.global_position = bhutan_pos + Vector3(0, 0.2, 1.6)
	_board_or_exit()
	if not _intro_panel.visible or not ("国民総幸福量" in _intro_label.text):
		failures.append("bhutan introduction did not show")
	_board_or_exit()
	Engine.time_scale = 2.0
	for waypoint in [Vector3(7, 0, -632.1), Vector3(0, 0, -632.1), Vector3(14.5, 0, -636.8)]:
		var intl_frames := 0
		while intl_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.6:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			intl_frames += 1
		if intl_frames >= 60 * 20:
			failures.append("international walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	_choose_elevator_destination("ground")
	if _state != "elevator":
		failures.append("did not ride elevator down from international")
	Engine.time_scale = 3.0
	floor_frames = 0
	while _elevator_state != "ground" and floor_frames < 60 * 40:
		await get_tree().process_frame
		floor_frames += 1
	Engine.time_scale = 1.0
	if _elevator_state != "ground" or not _in_tower_lobby:
		failures.append("elevator did not return to lobby from floors")
	Engine.time_scale = 2.0
	for waypoint in [Vector3(50, 0, -500), Vector3(42, 0, -500)]:
		var lobby_frames := 0
		while lobby_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			lobby_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _in_tower_lobby:
		failures.append("did not leave tower lobby")
	Engine.time_scale = 2.0
	for waypoint in [Vector3(31.5, 0, 1966), Vector3(24, 0, 1966),
			Vector3(24, 0, 1936), Vector3(28, 0, 1936), Vector3(24, 0, 1936),
			Vector3(24, 0, 1966), Vector3(-8, 0, 1966),
			Vector3(-8, 0, 1961), Vector3(3.2, 0, 1961), Vector3(3.2, 0, 1946)]:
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
			failures.append("walk back to town station blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "rail":
		failures.append("did not board return train")
	print("AUTOTEST_CHECKPOINT # walk through the train interior from c")
	# walk through the train interior from car 6 to car 1,
	# opening the toilets in cars 4 and 1 on the way
	_train_walk_offset = 14.0
	_train_walk_x = 0.55
	_train_walk_test = Vector2(0, 1)
	var walk_frames := 0
	var opened_toilets := 0
	var opened_idx := {}
	while _train_walk_offset > -14.0 and walk_frames < 60 * 30:
		var idx := _near_train_toilet()
		if idx >= 0 and not opened_idx.has(idx):
			opened_idx[idx] = true
			if _toggle_train_toilet():
				opened_toilets += 1
		await get_tree().process_frame
		walk_frames += 1
	_train_walk_test = Vector2.ZERO
	if _train_walk_offset > -13.0:
		failures.append("could not walk through train to car 1 offset=%f" % _train_walk_offset)
	if opened_toilets != 2:
		failures.append("train toilets opened=%d expected 2" % opened_toilets)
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
	# depot: walk from the town street into the shed and back out
	# crossover point switch: walk up to the panel from the town side,
	# throw the lever both ways, then check an approaching train locks it
	_teleport(Vector3(3.2, 1.1, 1956))
	await get_tree().create_timer(0.1).timeout
	var panel_frames := 0
	while panel_frames < 60 * 20:
		var to_panel := Vector3(3.2, 0, 1962) - _player.global_position
		to_panel.y = 0.0
		if to_panel.length() < 0.5:
			break
		_walk_test_dir = to_panel.normalized()
		await get_tree().physics_frame
		panel_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	if panel_frames >= 60 * 20:
		failures.append("walk to crossover panel blocked at %s"
			% str(_player.global_position))
	var saved_rail_speed := _rail_speed
	var saved_limited_speed := _limited_speed
	var saved_limited_s := _limited_s
	_rail_speed = 0.0
	_limited_speed = 0.0
	_update_crossover()
	var route_before := _crossover_route
	_board_or_exit()
	if _crossover_route == route_before:
		failures.append("crossover switch did not change route")
	if _crossover_screen == null \
			or not _crossover_screen.text.contains(_crossover_route_text()):
		failures.append("crossover screen does not show the set route")
	_board_or_exit()
	if _crossover_route != route_before:
		failures.append("crossover switch did not change back")
	_limited_s = 20.0
	_limited_speed = 2.0
	_update_crossover()
	if not _crossover_locked or _crossover_route != "crossover":
		failures.append("approaching rapid did not lock crossover route")
	_board_or_exit()
	if _crossover_route != "crossover":
		failures.append("locked crossover switch still changed route")
	_rail_speed = saved_rail_speed
	_limited_speed = saved_limited_speed
	_limited_s = saved_limited_s
	_update_crossover()
	# ceiling displays: walk under each station's display and check
	# destination + status text, including a forced emergency state
	if _station_ceiling_signs.size() != 3:
		failures.append("station ceiling signs=%d expected 3"
			% _station_ceiling_signs.size())
	_update_station_ceiling(0.0)
	for entry in _station_ceiling_signs:
		var label := (entry["labels"] as Array)[0] as Label3D
		if not label.text.contains(entry["name"]) \
				or not label.text.contains("宇都宮線・高崎線") \
				or not label.text.contains("現在") \
				or not label.text.contains("運転") \
				and not label.text.contains("停止"):
			failures.append("ceiling display at %s shows %s"
				% [entry["name"], label.text])
	for st_z in [1946.0, 1004.0, 80.0]:
		_teleport(Vector3(3.2, 1.1, st_z + 14.0))
		await get_tree().create_timer(0.1).timeout
		var ceil_frames := 0
		while ceil_frames < 60 * 15:
			var to_ceil := Vector3(3.2, 0, st_z) \
				- _player.global_position
			to_ceil.y = 0.0
			if to_ceil.length() < 0.6:
				break
			_walk_test_dir = to_ceil.normalized()
			await get_tree().physics_frame
			ceil_frames += 1
		_walk_test_dir = Vector3.ZERO
		_horiz = Vector3.ZERO
		if ceil_frames >= 60 * 15:
			failures.append("walk under ceiling display z=%.0f blocked at %s"
				% [st_z, str(_player.global_position)])
	var saved_emergency := _rail_emergency
	_rail_emergency = true
	_update_station_ceiling(0.0)
	if _station_ceiling_signs.size() == 3 and not (
			(_station_ceiling_signs[0]["labels"] as Array)[0] as Label3D
			).text.contains("非常停止"):
		failures.append("ceiling display did not show emergency stop")
	_rail_emergency = saved_emergency
	_update_station_ceiling(0.0)
	# visitors must walk around the fountain, not through it, and
	# keep platform height instead of sinking through the floor
	if not _npcs.is_empty():
		var walker := _npcs[0]
		var walker_root := walker["root"] as Node3D
		var saved_speed := float(walker["speed"])
		walker_root.position = Vector3(0, 0, 26)
		walker["target"] = Vector3(0, 0, 6)
		walker["wait"] = 0.0
		walker["base_y"] = 0.0
		walker["speed"] = 2.4
		var min_fountain := 999.0
		for step in 700:
			_update_npcs(1.0 / 60.0)
			min_fountain = minf(min_fountain, Vector2(
				walker_root.position.x,
				walker_root.position.z - 18.0).length())
		if min_fountain < 5.0:
			failures.append("visitor walked through fountain min=%.2f"
				% min_fountain)
		if walker_root.position.z > 13.0:
			failures.append("visitor did not get around fountain z=%.1f"
				% walker_root.position.z)
		walker["speed"] = saved_speed
		walker["base_y"] = 0.9
		_animate_npc(walker, 0.016, 1.0)
		if walker_root.position.y < 0.9:
			failures.append("visitor sank through station floor y=%.2f"
				% walker_root.position.y)
		walker["base_y"] = 0.0
		var evac := _evac_route(Vector3(0, 0, 44), _evac_spot(0))
		var on_platform := false
		for point in evac:
			if absf((point as Vector3).y - 0.9) < 0.01:
				on_platform = true
			if (point as Vector3).x > 0.7 and (point as Vector3).x < 5.7 \
					and (point as Vector3).z > 62.0 \
					and (point as Vector3).z < 122.0 \
					and (point as Vector3).y < 0.9:
				failures.append("evac route crosses platform at ground %s"
					% str(point))
		if not on_platform:
			failures.append("evac route never reaches platform height")
	_set_umbrella(false)
	if _player_umbrella != null and _player_umbrella.visible:
		failures.append("folded umbrella still in hand when put away")
	_set_umbrella(true)
	if _player_umbrella != null and not _player_umbrella.visible:
		failures.append("open umbrella not visible")
	_set_umbrella(false)
	_login_bonus_path = "user://login_bonus_autotest.cfg"
	DirAccess.remove_absolute(_login_bonus_path)
	var bonus1 := _claim_login_bonus("2099-01-01")
	var bonus2 := _claim_login_bonus("2099-01-01")
	var bonus3 := _claim_login_bonus("2099-01-02")
	if bonus1 == "" or bonus2 != "" or bonus3 == "" or bonus3 == bonus1:
		failures.append("login bonus wrong: %s / %s / %s"
			% [bonus1, bonus2, bonus3])
	DirAccess.remove_absolute(_login_bonus_path)
	_login_item_text = ""
	_teleport(Vector3(12, 0.2, 1965))
	await get_tree().create_timer(0.1).timeout
	for waypoint in [Vector3(12, 0, 1971), Vector3(12, 0, 1983),
			Vector3(12, 0, 1971), Vector3(12, 0, 1965)]:
		var depot_frames := 0
		while depot_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			depot_frames += 1
		if depot_frames >= 60 * 20:
			failures.append("depot walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	# alternating diagram: ordinary ゆうえんち駅 -> まち駅 -> depot,
	# swap to the second ordinary train depot -> まち駅 -> ゆうえんち駅 ->
	# まち駅 -> depot, swap back to the ordinary train
	# depot -> まち駅 -> ゆうえんち駅 -> まち駅 -> depot
	_active_train = "ordinary"
	_swap_timer = 0.0
	_alternating_paused = false
	_rail_timer = 60.0
	Engine.time_scale = 2.0
	for waypoint in [Vector3(12, 0, 1971), Vector3(12.5, 0, 1986)]:
		var limited_walk_frames := 0
		while limited_walk_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			limited_walk_frames += 1
		if limited_walk_frames >= 60 * 20:
			failures.append("walk to second ordinary train blocked at %s" \
				% str(_player.global_position))
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "limited":
		failures.append("did not board second ordinary train in depot state=%s" % _state)
	_rail_timer = 0.1
	Engine.time_scale = 4.0
	var alt_frames := 0
	var saw_crossover := false
	var ordinary_stopped_kouen := false
	while not (_limited_state == "town_north" and _rail_in_depot) \
			and alt_frames < 60 * 60:
		if _rail_at == "kouen":
			ordinary_stopped_kouen = true
		if _limited_s > 14.0 and _limited_s < 27.0 \
				and _limited_cars.size() == 6 \
				and _limited_cars[2].position.x > 9.0 \
				and _limited_cars[2].position.x < 15.0 \
				and absf(_limited_cars[2].rotation.y) > 0.4:
			saw_crossover = true
		await get_tree().process_frame
		alt_frames += 1
	Engine.time_scale = 1.0
	if _limited_state != "town_north" or not _rail_in_depot \
			or _active_train != "limited":
		failures.append("ordinary did not enter depot and swap to limited state=%s rail_depot=%s active=%s" \
			% [_limited_state, str(_rail_in_depot), _active_train])
	if not ordinary_stopped_kouen:
		failures.append("ordinary train did not stop at kouen on its duty")
	if not saw_crossover:
		failures.append("second ordinary train did not cross the double crossover")
	if _limited_cars.size() != 6 \
			or absf(_limited_cars[2].position.x - 8.0) > 0.1 \
			or absf((_limited_cars[2].position.z \
				+ _limited_cars[3].position.z) * 0.5 - 1946.0) > 0.1:
		failures.append("second ordinary train did not stop at town station")
	var limited_door_frames := 0
	while _limited_door_amount <= 0.8 and limited_door_frames < 60 * 5:
		await get_tree().process_frame
		limited_door_frames += 1
	_board_or_exit()
	if _state != "play" or absf(_player.global_position.z - 1946.0) > 0.5:
		failures.append("did not get off second ordinary train at town station")
	_board_or_exit()
	if _state != "limited":
		failures.append("did not board second ordinary train at town station")
	# rapid northbound: crossing lowers, passes kouen without stopping,
	# and continues to the park station
	Engine.time_scale = 4.0
	alt_frames = 0
	var limited_crossing_lowered := false
	var rapid_stopped_kouen := false
	while _limited_state != "park" and alt_frames < 60 * 60:
		var limited_z := (_limited_cars[2].position.z \
			+ _limited_cars[3].position.z) * 0.5 \
			if _limited_cars.size() == 6 else 0.0
		if limited_z > 112.0 and limited_z < 136.0 \
				and _crossing_amount > 0.85:
			limited_crossing_lowered = true
		if _limited_state in ["kouen_north", "kouen_south"]:
			rapid_stopped_kouen = true
		await get_tree().process_frame
		alt_frames += 1
	Engine.time_scale = 1.0
	if _limited_state != "park" or rapid_stopped_kouen:
		failures.append("rapid did not pass kouen to park state=%s stopped=%s" % [
			_limited_state, str(rapid_stopped_kouen)])
	if not limited_crossing_lowered:
		failures.append("crossing did not lower for the rapid")
	limited_door_frames = 0
	while _limited_door_amount <= 0.8 and limited_door_frames < 60 * 5:
		await get_tree().process_frame
		limited_door_frames += 1
	_board_or_exit()
	if _state != "play" or absf(_player.global_position.z - 80.0) > 0.5:
		failures.append("did not get off rapid at park station")
	# board the front car southbound as driver and drive the rapid
	# through kouen to town
	Engine.time_scale = 2.0
	for waypoint in [Vector3(3.2, 0, 91)]:
		var front_walk_frames := 0
		while front_walk_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			front_walk_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "limited_driver":
		failures.append("did not become rapid driver at park front car")
	_board_or_exit()
	Engine.time_scale = 3.0
	alt_frames = 0
	while alt_frames < 60 * 30:
		var town_remaining := _limited_s - _limited_town_s()
		if town_remaining <= 0.4 and _limited_speed <= 0.05:
			break
		_limited_test_input = 1.0 if _limited_speed < clampf(town_remaining * 0.22, 0.0, 12.0) else -1.0
		await get_tree().process_frame
		alt_frames += 1
	_limited_test_input = 0.0
	Engine.time_scale = 1.0
	if absf(_limited_s - _limited_town_s()) > 2.5:
		failures.append("rapid driver did not stop at town southbound s=%f" % _limited_s)
	_board_or_exit()
	_exit_limited()
	if _state != "play":
		failures.append("rapid driver did not get off at town southbound")
	# board the front car at town and drive into the depot
	Engine.time_scale = 2.0
	for waypoint in [Vector3(3.2, 0, 1960)]:
		var front_walk_frames := 0
		while front_walk_frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			front_walk_frames += 1
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	_board_or_exit()
	if _state != "limited_driver":
		failures.append("did not become second train driver at town southbound front car")
	_board_or_exit()
	Engine.time_scale = 3.0
	alt_frames = 0
	while alt_frames < 60 * 30:
		if _limited_state == "depot" and _limited_speed <= 0.05:
			break
		_limited_test_input = 1.0 if _limited_speed < clampf(_limited_s * 0.45, 0.0, 5.0) else -1.0
		await get_tree().process_frame
		alt_frames += 1
	_limited_test_input = 0.0
	Engine.time_scale = 1.0
	if _limited_state != "depot" or _active_train != "ordinary":
		failures.append("second train driver did not stop in depot state=%s active=%s" % [
			_limited_state, _active_train])
	_board_or_exit()
	if not _limited_doors_open:
		failures.append("second train driver could not open doors in depot")
	_exit_limited()
	if _state != "play" or _limited_manual:
		failures.append("second train driver did not get off in depot")
	# ordinary train's next duty: depot -> まち駅 -> ゆうえんち駅 ->
	# まち駅 -> depot, then the second ordinary train takes over again
	Engine.time_scale = 4.0
	alt_frames = 0
	var ordinary_left_depot := false
	while not (_rail_at == "town" and _rail_dir < 0.0) \
			and alt_frames < 60 * 60:
		if _rail_from_depot:
			ordinary_left_depot = true
		await get_tree().process_frame
		alt_frames += 1
	if not ordinary_left_depot or _rail_at != "town":
		failures.append("ordinary train did not leave depot for town at=%s" \
			% _rail_at)
	alt_frames = 0
	while not (_rail_state == "dwell" and _rail_at == "park") \
			and alt_frames < 60 * 60:
		await get_tree().process_frame
		alt_frames += 1
	if _rail_at != "park" or _limited_state != "depot":
		failures.append("ordinary train did not reach park station on its duty")
	alt_frames = 0
	while not (_rail_in_depot and _active_train == "limited") \
			and alt_frames < 60 * 90:
		await get_tree().process_frame
		alt_frames += 1
	Engine.time_scale = 1.0
	if not _rail_in_depot or _active_train != "limited":
		failures.append("ordinary train did not finish its duty in the depot active=%s" \
			% _active_train)
	# set up the closing test from the morning state
	_reset_limited()
	_active_train = "ordinary"
	_swap_timer = 0.0
	_rail_center_z = 80.0
	_rail_dir = 1.0
	_rail_state = "dwell"
	_rail_timer = 60.0
	_rail_speed = 0.0
	_rail_at = "park"
	_rail_to_depot = false
	_rail_from_depot = false
	_rail_in_depot = false
	_place_rail_cars(1.0)
	# weather: all seven kinds, rain/clouds/umbrellas, thunder, and
	# disaster rain bringing closing time forward to 18:00
	_park_minutes = 600.0
	_reset_weather_for_new_day()
	for weather in WEATHER_ORDER:
		_set_weather(weather, false)
		if _weather != weather:
			failures.append("weather did not change to %s" % weather)
		var expect_rain: bool = weather in ["rain", "heavy", "thunder",
			"disaster"]
		if _rain.emitting != expect_rain:
			failures.append("rain emitting wrong for %s" % weather)
		var visible_clouds := 0
		for cloud in _clouds:
			if cloud.visible:
				visible_clouds += 1
		if weather == "clear" and visible_clouds > 3:
			failures.append("too many clouds for clear weather %d" \
				% visible_clouds)
		if weather in ["heavy", "thunder", "disaster"] \
				and visible_clouds < 18:
			failures.append("too few clouds for %s %d" \
				% [weather, visible_clouds])
		if expect_rain and not (_npcs[0]["umbrella"] as Node3D).visible:
			failures.append("visitor umbrella hidden in %s" % weather)
		if expect_rain and not _umbrella_open:
			failures.append("player umbrella closed in %s" % weather)
		if not expect_rain and _umbrella_open:
			failures.append("player umbrella open in %s" % weather)
	_set_weather("heavy", false)
	if _weather_delay_minutes() != 10 or _quake_speed_cap(14.0) > 8.01:
		failures.append("heavy rain delay/speed cap missing")
	_phone_visible = true
	_update_phone()
	if not ("大雨の影響で約10分遅れています" in _phone_label.text):
		failures.append("phone missing heavy rain delay")
	_phone_visible = false
	if _player_phone == null or _player_umbrella == null \
			or not ("スマホ" in _items_label.text) \
			or not ("傘" in _items_label.text) \
			or not ("白旗" in _items_label.text) \
			or not ("赤旗" in _items_label.text):
		failures.append("smartphone/umbrella/flag belongings missing")
	_cycle_flag()
	if _flag_mode != 1 or not _player_flag.visible:
		failures.append("white flag did not show")
	_cycle_flag()
	if _flag_mode != 2:
		failures.append("red flag did not show")
	_cycle_flag()
	if _flag_mode != 0 or _player_flag.visible:
		failures.append("flag did not hide")
	_toggle_pose("dogeza")
	if _pose != "dogeza":
		failures.append("dogeza pose did not start")
	_toggle_pose("guard")
	if _pose != "guard":
		failures.append("guard pose did not start")
	_toggle_pose("oh_my_god")
	if _pose != "oh_my_god" or _oh_my_god_label == null \
			or not _oh_my_god_label.visible \
			or _oh_my_god_label.text != "😱 Oh my god!":
		failures.append("oh my god pose did not start")
	_toggle_pose("aa")
	if _pose != "aa" or _aa_label == null or not _aa_label.visible \
			or _aa_label.text != "🙌 あー！":
		failures.append("aa pose did not start")
	_toggle_pose("good_job")
	if _pose != "good_job" or _good_job_label == null \
			or not _good_job_label.visible or not _good_job_thumb.visible \
			or _good_job_label.text != "👍 よくやった！":
		failures.append("good job pose did not start")
	_toggle_pose("good_job")
	if _pose != "" or _oh_my_god_label.visible or _aa_label.visible \
			or _good_job_label.visible or _good_job_thumb.visible:
		failures.append("pose did not clear")
	_open_quake_selector()
	if not _quake_selecting or not _quake_select_panel.visible \
			or not ("震度7" in _quake_select_label.text):
		failures.append("quake selector did not open")
	_close_quake_selector()
	if _quake_selecting or _quake_select_panel.visible:
		failures.append("quake selector did not close")
	if not _start_earthquake(true, false, 8) or _quake_intensity != "7" \
			or _quake_delay_minutes != 120:
		failures.append("intensity 7 earthquake did not start")
	_quake_timer = 0.01
	_update_earthquake(0.05)
	if not _evacuating:
		failures.append("intensity 7 did not start evacuation")
	if _tv_news_signs.is_empty() or not _tv_news_signs[0].visible \
			or not ("速報" in _tv_news_signs[0].text):
		failures.append("tv news did not show for intensity 7")
	Engine.time_scale = 4.0
	var evac_frames := 0
	while _evac_arrived_count() < 16 and evac_frames < 60 * 60:
		await get_tree().process_frame
		evac_frames += 1
	Engine.time_scale = 1.0
	if _evac_arrived_count() < 16:
		failures.append("evacuation arrived=%d/16" % _evac_arrived_count())
	for npc in _npcs:
		var npc_pos := (npc["root"] as Node3D).position
		if npc_pos.x > -20.0 or npc_pos.z < 85.0 or npc_pos.z > 125.0:
			failures.append("evacuee not in park %s" % str(npc_pos))
			break
	_start_evac_return()
	_reset_earthquake(false)
	if not _start_fire() or _fire_stage != "burning" or not _evacuating:
		failures.append("fire did not start with evacuation")
	if _tv_news_signs.is_empty() or not ("火事" in _tv_news_signs[0].text):
		failures.append("tv news did not show fire")
	Engine.time_scale = 4.0
	var fire_frames := 0
	while _fire_stage == "burning" and fire_frames < 60 * 60:
		await get_tree().process_frame
		fire_frames += 1
	if _fire_stage != "extinguishing" or not _fire_water.visible:
		failures.append("fire truck did not start extinguishing stage=%s" % _fire_stage)
	var inspector_pos := (_quake_inspector["root"] as Node3D).position
	if inspector_pos.z < 80.0:
		failures.append("inspector did not evacuate for fire pos=%s" % str(inspector_pos))
	_fire_timer = 29.9
	fire_frames = 0
	while _fire_stage != "" and fire_frames < 60 * 20:
		await get_tree().process_frame
		fire_frames += 1
	Engine.time_scale = 1.0
	if _fire_stage != "" or _fire_node.visible:
		failures.append("fire did not go out")
	Engine.time_scale = 4.0
	var return_frames := 0
	while not bool(_quake_inspector.get("evac_arrived", false)) \
			and return_frames < 60 * 60:
		await get_tree().process_frame
		return_frames += 1
	Engine.time_scale = 1.0
	var inspector_home := (_quake_inspector["root"] as Node3D).position
	if inspector_home.distance_to(_quake_inspector["home"]) > 2.0:
		failures.append("inspector did not return after fire pos=%s" % str(inspector_home))
	_evac_returning = false
	for i in _npcs.size():
		(_npcs[i]["root"] as Node3D).position = NPC_WAYPOINTS[i % NPC_WAYPOINTS.size()]
		_npcs[i]["evac_arrived"] = true
	var date_before := _date_text()
	_advance_park_date()
	if _date_text() == date_before or not ("（" in _date_text()):
		failures.append("park date did not advance")
	_update_park_clock(0.0)
	if not (_date_text() in _clock_label.text):
		failures.append("date/weekday missing from clock")
	_set_weather("thunder", false)
	_lightning_timer = 0.01
	_update_weather(0.05)
	if _lightning_flash <= 0.0:
		failures.append("thunderstorm produced no lightning")
	_park_minutes = 600.0
	_reset_weather_for_new_day()
	_set_weather("disaster", false)
	if not _early_closing or _closing_minutes != 1080.0:
		failures.append("disaster rain did not bring closing to 18:00 %f" \
			% _closing_minutes)
	_update_park_clock(0.0)
	if not ("災害級の大雨" in _clock_label.text) \
			or not ("閉園18:00" in _clock_label.text):
		failures.append("clock did not show disaster early closing: %s" \
			% _clock_label.text)
	_park_minutes = 1079.0
	_update_park_clock(0.0)
	if _closing:
		failures.append("park closed before the early closing time")
	_park_minutes = 1080.0
	_update_park_clock(0.0)
	if not _closing:
		failures.append("park did not close at the early closing time")
	# finish this early closing, reopen, and check the next day is normal
	Engine.time_scale = 4.0
	var weather_closing_frames := 0
	while not _closed and weather_closing_frames < 60 * 60:
		await get_tree().physics_frame
		weather_closing_frames += 1
	Engine.time_scale = 1.0
	if not _closed:
		failures.append("early closing did not finish")
	_reopen_park()
	if _early_closing or _closing_minutes != 1440.0 \
			or _weather == "disaster" or _rain.emitting:
		failures.append("reopen did not reset weather/closing")
	# closing time: everyone goes home, lights go out, gate closes,
	# then the park reopens next morning
	_park_minutes = 1440.0
	_start_closing(false)
	if not _closing or _bgm_player.stream != _closing_bgm:
		failures.append("closing did not start with closing music")
	for npc in _npcs:
		if (npc["route"] as Array).is_empty():
			failures.append("visitor has no route home")
			break
	Engine.time_scale = 4.0
	var closing_frames := 0
	while not _closed and closing_frames < 60 * 60:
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
	if not _rail_in_depot or absf(_rail_center_z - 1986.0) > 0.1:
		failures.append("train did not enter the depot z=%f" % _rail_center_z)
	if not _inspection_active or _inspection_crew.is_empty() \
			or not (_inspection_crew[0]["root"] as Node3D).visible:
		failures.append("overnight general inspection did not start")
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
	if _inspection_active:
		failures.append("inspection still running after reopening")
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


func _run_bus_test() -> void:
	# targeted check of the sightseeing-bus stop rules
	var failures: Array[String] = []
	await get_tree().create_timer(0.6).timeout
	if _bus_lights.size() < 10:
		failures.append("Thomas buses do not have interior/head lights")
	if _bus_orange_lights.size() != 8:
		failures.append("buses do not have orange lights front/rear left/right")
	else:
		var orange_front := 0
		var orange_rear := 0
		var orange_left := 0
		var orange_right := 0
		for lamp in _bus_orange_lights:
			var pos := (lamp as Node3D).position
			if pos.z > 0.0:
				orange_front += 1
			else:
				orange_rear += 1
			if pos.x < 0.0:
				orange_left += 1
			else:
				orange_right += 1
		if orange_front != 4 or orange_rear != 4 \
				or orange_left != 4 or orange_right != 4:
			failures.append("orange bus lights are not at all four corners")
	if not (_kenta["rail_card"] as Node3D).visible \
			or _friends.size() != 2 \
			or not (_friends[0]["rail_card"] as Node3D).visible \
			or not (_friends[1]["rail_card"] as Node3D).visible:
		failures.append("the three friends do not hold railway cards")
	if _bus_driver_signs.size() != 2 \
			or (_bus_driver_signs[0] as Label3D).text != "プレイヤーが運転士です" \
			or (_bus_driver_signs[1] as Label3D).text != "プレイヤーが運転士です":
		failures.append("player-driver signs are missing beside the buses")
	if _bus_seat_position(0) != Vector3(-0.85, 0.95, 2.55) \
			or _bus_seat_position(23) != Vector3(0.86, 0.95, -2.2) \
			or _bus_seat_position(24) != Vector3(0, 0.95, -3.35):
		failures.append("Thomas bus does not have the 25-seat layout")
	_park_minutes = 630.0  # 10:30
	_update_analog_clocks()
	for clock in _analog_clocks:
		var hour_hand := clock["hour"] as Node3D
		var minute_hand := clock["minute"] as Node3D
		if clock["axis"] == "x":
			if absf(minute_hand.rotation.x - PI) > 0.001 \
					or absf(hour_hand.rotation.x - 630.0 / 720.0 * TAU) > 0.001:
				failures.append("station clock hands are not at 10:30")
		elif absf(minute_hand.rotation.z + PI) > 0.001 \
				or absf(hour_hand.rotation.z + 630.0 / 720.0 * TAU) > 0.001:
			failures.append("school clock hands are not at 10:30")
	_bus_dest_i = 4  # 6かいだて駐車場
	_bus.position = BUS_STOPS[4]
	_bus.rotation.y = 0.0
	_teleport(BUS_STOPS[4] + Vector3(3, 0.2, 0))
	for ni in _npcs.size():
		(_npcs[ni]["root"] as Node3D).position = Vector3(0, 0, -300)
	(_npcs[0]["root"] as Node3D).position = BUS_STOPS[4] + Vector3(2, 0, 2)
	(_npcs[1]["root"] as Node3D).position = BUS_STOPS[4] + Vector3(-2, 0, 3)
	if not _toggle_vehicle() or _vehicle_kind != "bus":
		failures.append("could not board the bus")
	_bus_stop_cooldown = 0.0
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if _bus_passengers.size() != 2:
		failures.append("garage stop boarded %d, expected the 2 waiting" \
			% _bus_passengers.size())
	if _bus_door.position.z > 2.0:
		failures.append("door did not open at the garage stop")
	for pi in _bus_passengers:
		var head_top := (_npcs[pi]["root"] as Node3D).position.y + 2.02
		if head_top > _bus.position.y + 3.09:
			failures.append("passenger head through bus roof")
	if _player.global_position.y + 2.02 > _bus.position.y + 3.09:
		failures.append("driver head through bus roof")
	# ride to the entrance, chosen as the destination: both get off
	# there and do not immediately get back on
	_bus_dest_i = 0
	for pi in _bus_passengers:
		_npcs[pi]["bus_dest"] = 0
	if not _bus_chat_queue.any(func(m): return "で降ります" in m):
		failures.append("passengers did not say where they get off: %s" \
			% str(_bus_chat_queue))
	_bus.position = BUS_STOPS[0]
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if not _bus_passengers.is_empty():
		failures.append("passengers did not get off at the destination")
	for pi in [0, 1]:
		var proot := _npcs[pi]["root"] as Node3D
		if proot.position.distance_to(BUS_STOPS[0]) > 6.0:
			failures.append("alighted passenger %d not at the stop" % pi)
	# a visitor who reaches the stop after the bus has stopped
	# still boards; the two who just got off stay off
	(_npcs[2]["root"] as Node3D).position = BUS_STOPS[0] + Vector3(3, 0, 3)
	(_npcs[2]["root"] as Node3D).visible = true
	_bus_stop_cooldown = 0.0
	_update_vehicle(0.016)
	if _bus_passengers != [2]:
		failures.append("late-arriving visitor did not board: %s" \
			% str(_bus_passengers))
	_bus_passengers.clear()
	_cycle_bus_dest()
	if _bus_dest_sign == null or _bus_dest_sign.text != "ゆうえんち駅ゆき":
		failures.append("destination sign did not update")
	# 8 calls the sightseeing bus and 9 calls the route bus, both
	# to a point 7 m in front of the player
	_toggle_vehicle()
	# people outside the park stay put during fire / intensity 7
	_teleport(Vector3(0, 0.2, 44))
	(_npcs[0]["root"] as Node3D).position = Vector3(0, 0, 1946)
	(_npcs[1]["root"] as Node3D).position = Vector3(0, 0, 44)
	(_kenta["root"] as Node3D).position = Vector3(-30, 0, 1969)
	(_friends[0]["root"] as Node3D).position = Vector3(10, 0, 1946)
	var outside_npc_pos := (_npcs[0]["root"] as Node3D).position
	var inside_npc_pos := (_npcs[1]["root"] as Node3D).position
	var outside_kenta_pos := (_kenta["root"] as Node3D).position
	var outside_friend_pos := (_friends[0]["root"] as Node3D).position
	_start_evacuation()
	for i in 60:
		_update_npcs(0.016)
		_update_kenta(0.016)
		_update_friends(0.016)
	if (_npcs[0]["root"] as Node3D).position != outside_npc_pos \
			or (_kenta["root"] as Node3D).position != outside_kenta_pos \
			or (_friends[0]["root"] as Node3D).position != outside_friend_pos:
		failures.append("people outside the park moved during evacuation")
	if (_npcs[1]["root"] as Node3D).position == inside_npc_pos:
		failures.append("people inside the park did not evacuate")
	_start_evac_return()
	for i in 60:
		_update_npcs(0.016)
		_update_kenta(0.016)
		_update_friends(0.016)
	if (_npcs[0]["root"] as Node3D).position != outside_npc_pos \
			or (_kenta["root"] as Node3D).position != outside_kenta_pos \
			or (_friends[0]["root"] as Node3D).position != outside_friend_pos:
		failures.append("people outside the park moved during evac return")
	_evacuating = false
	_evac_returning = false
	# at closing, visitor cars turn back to the parking lot
	_teleport(Vector3(20, 0.2, 44))
	(_visitor_cars[0]["node"] as Node3D).position = Vector3(-13, 0, 32)
	(_visitor_cars[0]["node"] as Node3D).rotation.y = PI
	(_visitor_cars[1]["node"] as Node3D).position = Vector3(-1.6, 0, 70)
	(_visitor_cars[1]["node"] as Node3D).rotation.y = PI
	_closing = true
	_send_visitor_cars_back()
	for i in 900:
		_update_visitor_cars(0.05)
		_update_traffic_signal(0.05)
	for car_i in [0, 1]:
		var car_pos := (_visitor_cars[car_i]["node"] as Node3D).position
		if car_pos.z < 78.0 or car_pos.x < 18.0:
			failures.append("visitor car %d did not turn back at closing pos=%s speed=%s rot=%s index=%s route=%s all=%s" \
				% [car_i, str(car_pos), str(_visitor_cars[car_i]["cur_speed"]),
				str((_visitor_cars[car_i]["node"] as Node3D).rotation.y),
				str(_visitor_cars[car_i]["index"]),
				str(_visitor_cars[car_i]["route"]),
				str(_visitor_cars.map(func(v): return (v["node"] as Node3D).position))])
	_closing = false
	_reset_visitor_cars()
	if bool(_visitor_cars[0].get("parked", false)):
		failures.append("visitor cars did not reset on reopening")
	# at closing, visitors north of the fountain walk around it
	# and out instead of circling it
	for i in _npcs.size():
		(_npcs[i]["root"] as Node3D).position = Vector3(
			-24.0 + float(i) * 3.2, 0, 2.0 + float(i % 3) * 4.0)
	_start_closing(false)
	for i in 4800:
		_train_angle += 0.05 * 0.22
		_update_loco_crossing(0.05)
		_update_npcs(0.05)
		_update_visitor_cars(0.05)
	for i in _npcs.size():
		var npc_pos := (_npcs[i]["root"] as Node3D).position
		if npc_pos.z < 43.0 and not bool(_npcs[i].get("exited", false)):
			failures.append("visitor %d stuck circling the fountain at closing pos=%s" \
				% [i, str(npc_pos)])
	# barbecue anywhere at night: day refuses, night puts it out,
	# E eats, ; puts it away
	_set_day_phase(0, true)
	_teleport(Vector3(0, 0.2, 44))
	_player.rotation.y = 0.0
	_toggle_bbq()
	if _bbq.visible:
		failures.append("barbecue came out in the daytime")
	_set_day_phase(2, true)
	_toggle_bbq()
	if not _bbq.visible or _bbq.position.distance_to(
			_player.global_position) > 2.2:
		failures.append("barbecue did not come out at night pos=%s" \
			% str(_bbq.position))
	if not _eat_bbq() or _bbq_eaten != 1:
		failures.append("could not eat the barbecue")
	_toggle_bbq()
	if _bbq.visible:
		failures.append("barbecue did not go away")
	_set_day_phase(0, true)
	# bus-bound visitors line up at the entrance stop and wait there
	for i in _npcs.size():
		if i % 4 == 3:
			var queue_pos := (_npcs[i]["root"] as Node3D).position
			var expected_x := 8.0 - float(i / 4) * 1.2
			if bool(_npcs[i].get("exited", false)) \
					or absf(queue_pos.x - expected_x) > 0.1 \
					or absf(queue_pos.z - 67.5) > 0.1:
				failures.append("visitor %d not in the bus queue pos=%s route=%s index=%s cars=%s" \
					% [i, str(queue_pos), str(_npcs[i]["route"]), str(_npcs[i]["route_index"]), str(_visitor_cars.map(func(v): return [(v["node"] as Node3D).position, v["speed"]]))])
	_closing = false
	_closed = false
	_reset_visitor_cars()
	for npc in _npcs:
		npc["route"] = []
		npc["bus_queue"] = -1
		npc["exited"] = false
		(npc["root"] as Node3D).visible = true
	# wipers sweep only in rain with somebody aboard
	if _bus_wipers.size() != 4:
		failures.append("buses have %d wipers, expected 4" % _bus_wipers.size())
	var saved_weather := _weather
	_weather = "rain"
	_bus_passengers.clear()
	_vehicle_kind = ""
	_in_bus_kind = ""
	_update_bus_wipers(0.3)
	var empty_angle: float = (_bus_wipers[0]["pivot"] as Node3D).rotation.z
	_bus_passengers.append(0)
	_update_bus_wipers(0.3)
	var aboard_angle: float = (_bus_wipers[0]["pivot"] as Node3D).rotation.z
	if absf(empty_angle - (-0.42)) > 0.01 \
			or absf(aboard_angle - empty_angle) < 0.05:
		failures.append("wipers did not sweep only with passengers: %f %f" \
			% [empty_angle, aboard_angle])
	_bus_passengers.clear()
	_weather = saved_weather
	# an empty bus goes dark; anyone aboard turns the lights on
	_route_bus_passengers.clear()
	_vehicle_kind = ""
	_in_bus_kind = ""
	_update_bus_lights()
	var dark_ok := _bus_light_sets.size() == 2
	for light_set in _bus_light_sets:
		if bool(light_set["on"]):
			dark_ok = false
		for light in light_set["lights"]:
			if (light as Light3D).visible:
				dark_ok = false
	_bus_passengers.append(0)
	_update_bus_lights()
	if not bool(_bus_light_sets[0]["on"]) \
			or bool(_bus_light_sets[1]["on"]):
		dark_ok = false
	_bus_passengers.clear()
	_in_bus_kind = "route_bus"
	_update_bus_lights()
	if bool(_bus_light_sets[0]["on"]) \
			or not bool(_bus_light_sets[1]["on"]):
		dark_ok = false
	_in_bus_kind = ""
	_update_bus_lights()
	if not dark_ok:
		failures.append("empty bus did not go dark / lights did not return")
	# umbrella closes indoors in the rain and reopens outside
	var saved_weather2 := _weather
	_weather = "rain"
	_teleport(Vector3(0, 0.2, 44))
	_in_bus_kind = ""
	_set_umbrella(true)
	_in_bus_kind = "bus"
	_update_umbrella_indoors()
	if _umbrella_open or _player_umbrella.visible:
		failures.append("umbrella stayed open inside the bus")
	_in_bus_kind = ""
	_update_umbrella_indoors()
	if not _umbrella_open:
		failures.append("umbrella did not reopen outside")
	_in_house = true
	_update_umbrella_indoors()
	if _umbrella_open:
		failures.append("umbrella stayed open inside the house")
	_in_house = false
	_update_umbrella_indoors()
	_weather = saved_weather2
	_set_umbrella(false)
	# Kenta follows even if an evacuation state was left over,
	# and G invites him from far away
	_teleport(Vector3(0, 0.2, 44))
	(_kenta["root"] as Node3D).position = Vector3(-30, 0, 1969)
	_kenta_following = false
	_evacuating = true
	_invite_kenta()
	var kenta_dist := (_kenta["root"] as Node3D).position.distance_to(
		_player.global_position)
	_teleport(Vector3(10, 0.2, 30))
	for i in 300:
		_train_angle += 0.05 * 0.22
		_update_loco_crossing(0.05)
		_update_kenta(0.05)
	var kenta_dist2 := (_kenta["root"] as Node3D).position.distance_to(
		_player.global_position)
	_evacuating = false
	if not _kenta_following or kenta_dist > 4.0 or kenta_dist2 > 3.0:
		failures.append("Kenta did not follow: %f -> %f" \
			% [kenta_dist, kenta_dist2])
	# screen timetables at all five bus stops
	_bus_timetable_minute = -1
	_park_minutes = 600.0
	_update_bus_timetables()
	if _bus_timetable_labels.size() != 5 \
			or not "時刻表" in _bus_timetable_labels[0].text \
			or not "ゆき" in _bus_timetable_labels[3].text:
		failures.append("screen timetables missing: %d" \
			% _bus_timetable_labels.size())
	# bus maps at all five stops, dots following both buses
	_bus.position = BUS_STOPS[3]
	_route_bus.position = BUS_STOPS[0]
	_update_bus_maps()
	if _bus_map_markers.size() != 7 or _bus_driver_maps.size() != 2:
		failures.append("bus maps missing: markers=%d driver=%d" \
			% [_bus_map_markers.size(), _bus_driver_maps.size()])
	else:
		var sight_y: float = (_bus_map_markers[0][0] as Node3D).position.y
		var route_y: float = (_bus_map_markers[0][1] as Node3D).position.y
		if sight_y < 1.4 or sight_y > 1.6 or route_y < 2.6:
			failures.append("bus map dots wrong: sight=%f route=%f" \
				% [sight_y, route_y])
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	_vehicle_kind = ""
	_in_bus_kind = ""
	_update_bus_lights()
	if (_bus_driver_maps[0]["root"] as Node3D).visible:
		failures.append("driver bus map lit in an empty bus")
	_in_bus_kind = "bus"
	_update_bus_lights()
	if not (_bus_driver_maps[0]["root"] as Node3D).visible:
		failures.append("driver bus map dark while the bus is in use")
	_in_bus_kind = ""
	_update_bus_lights()
	# outside-screen bus map while driving either bus
	_vehicle_kind = "bus"
	_update_bus_hud_map()
	if _bus_hud_map_panel == null or not _bus_hud_map_panel.visible \
			or _bus_hud_map_sight_dot.position.y < 200.0 \
			or _bus_hud_map_route_dot.position.y > 100.0:
		failures.append("outside-screen bus map wrong while driving")
	_vehicle_kind = "route_bus"
	_update_bus_hud_map()
	if not _bus_hud_map_panel.visible:
		failures.append("outside-screen bus map missing in route bus")
	# destination route is thick orange on the map and the
	# road route line shows while driving
	_bus.position = BUS_STOPS[0]
	_bus_dest_i = 3
	_vehicle_kind = "bus"
	_update_bus_hud_map()
	var first_seg := _bus_hud_map_segments[0]["node"] as ColorRect
	var last_seg := _bus_hud_map_segments[3]["node"] as ColorRect
	if first_seg.size.y < 10.0 or last_seg.size.y > 6.0 \
			or _bus_road_route_root == null \
			or not _bus_road_route_root.visible \
			or _bus_road_route_segments != 9:
		failures.append("bus route highlight/road line wrong")
	_vehicle_kind = ""
	_update_bus_hud_map()
	if _bus_hud_map_panel.visible or _bus_road_route_root.visible:
		failures.append("outside-screen bus map stayed after driving")
	# delayed bus notice on the screen timetable
	_npcs[13]["bus_waiting"] = 3
	_bus.position = BUS_STOPS[0]
	_route_bus.position = BUS_STOPS[0]
	_park_minutes = 625.0
	_bus_timetable_minute = -1
	_update_bus_timetables()
	if not "バスの出発が遅れてます" in _bus_timetable_labels[3].text:
		failures.append("delayed departure notice missing: %s" \
			% _bus_timetable_labels[3].text)
	_bus.position = BUS_STOPS[3]
	_update_bus_timetables()
	if not "バスの出発が遅れてます" in _bus_timetable_labels[3].text:
		failures.append("delayed departure notice vanished at the stop")
	_bus.position = BUS_STOPS[3] + Vector3(30, 0, 0)
	_mark_bus_departed(_bus, 3, 620)
	_update_bus_timetables()
	if "バスの出発が遅れてます" in _bus_timetable_labels[3].text:
		failures.append("delayed departure notice stayed after departure")
	# fifteen minutes late with no bus at the stop: it is not coming
	_bus_departures.clear()
	_bus.position = BUS_STOPS[0]
	_route_bus.position = BUS_STOPS[0]
	_park_minutes = 636.0
	_update_bus_timetables()
	if not "⚠️ バスが来ません。\n次のバス停でお待ちください" \
			in _bus_timetable_labels[3].text \
			or "バスの出発が遅れてます" in _bus_timetable_labels[3].text:
		failures.append("bus no-show notice missing: %s" \
			% _bus_timetable_labels[3].text)
	# but a bus standing at the stop has come: only its departure
	# is late, so the no-show notice must not replace that one
	_bus.position = BUS_STOPS[3]
	_update_bus_timetables()
	if not "バスの出発が遅れてます" in _bus_timetable_labels[3].text \
			or "バスが来ません" in _bus_timetable_labels[3].text:
		failures.append("no-show notice shown for a bus at the stop: %s" \
			% _bus_timetable_labels[3].text)
	_npcs[13]["bus_waiting"] = -1
	# earthquake while driving a bus: every screen timetable
	# shows the suspension notice with the warning mark
	_quake_stage = "shaking"
	_vehicle_kind = ""
	_bus_quake_suspended = false
	_update_bus_timetables()
	if "地震のため運転見合わせです" in _bus_timetable_labels[0].text:
		failures.append("quake bus notice shown before driving")
	_vehicle_kind = "bus"
	_update_bus_timetables()
	for stop_i in _bus_timetable_labels.size():
		if not "❌ 地震のため運転見合わせです" \
				in _bus_timetable_labels[stop_i].text:
			failures.append("quake bus notice missing at stop %d: %s" \
				% [stop_i, _bus_timetable_labels[stop_i].text])
	# it stays while the inspection runs, even after getting out
	_vehicle_kind = ""
	_quake_stage = "inspecting"
	_update_bus_timetables()
	if not "❌ 地震のため運転見合わせです" \
			in _bus_timetable_labels[0].text:
		failures.append("quake bus notice vanished during inspection")
	_quake_stage = "delayed"
	_update_bus_timetables()
	if "地震のため運転見合わせです" in _bus_timetable_labels[0].text:
		failures.append("quake bus notice stayed after inspection")
	for stop_i in _bus_timetable_labels.size():
		if not "⚠️ バスの運転が再開されました。\n遅れが発生しています" \
				in _bus_timetable_labels[stop_i].text:
			failures.append("bus resume notice missing at stop %d: %s" \
				% [stop_i, _bus_timetable_labels[stop_i].text])
	_quake_stage = ""
	_update_bus_timetables()
	if "バスの運転が再開されました" in _bus_timetable_labels[0].text:
		failures.append("bus resume notice stayed after delays ended")
	# train operation information uses the same marks: ❌ while
	# suspended, ⚠️ once it has resumed with a delay
	_rail_cock_pulled = false
	_quake_stage = "shaking"
	if _operation_status_text() != "❌ 運転見合わせ" \
			or not _rail_departure_text().begins_with("❌ "):
		failures.append("train suspension mark wrong: %s / %s" \
			% [_operation_status_text(), _rail_departure_text()])
	_quake_stage = "delayed"
	if _operation_status_text() != "⚠️ 遅れ・徐行運転":
		failures.append("train delay mark wrong: %s" \
			% _operation_status_text())
	_quake_stage = ""
	# restaurant fire: a chat message tells everyone to stay low
	_bus_chat_queue.clear()
	if not _start_fire() or not _bus_chat_queue.any(
			func(m): return "なるべく姿勢を低くしてください" in m):
		failures.append("restaurant fire chat missing: %s" \
			% str(_bus_chat_queue))
	_update_bus_timetables()
	if not "⚠️ この先は火事です。\n折り返しをします" \
			in _bus_timetable_labels[2].text \
			or "この先は火事です" in _bus_timetable_labels[0].text:
		failures.append("park fire turnback notice wrong: %s / %s" \
			% [_bus_timetable_labels[2].text,
				_bus_timetable_labels[0].text])
	_fire_stage = "extinguishing"
	_update_bus_timetables()
	if not "🚒 ただいまの時間は消防車が\n火を消しています" \
			in _bus_timetable_labels[2].text \
			or "この先は火事です" in _bus_timetable_labels[2].text \
			or "消防車が" in _bus_timetable_labels[0].text:
		failures.append("park extinguishing notice wrong: %s / %s" \
			% [_bus_timetable_labels[2].text,
				_bus_timetable_labels[0].text])
	_fire_stage = ""
	_update_bus_timetables()
	if "この先は火事です" in _bus_timetable_labels[2].text \
			or "火を消しています" in _bus_timetable_labels[2].text:
		failures.append("park fire notice stayed after fire")
	_fire_node.visible = false
	_fire_truck.visible = false
	for ff in _firefighters:
		(ff["root"] as Node3D).visible = false
	_evacuating = false
	_evac_returning = false
	for npc in _npcs:
		npc["evac_active"] = false
	for person in [_janitor, _kenta, _quake_inspector]:
		if not person.is_empty():
			person["evac_active"] = false
	for friend in _friends:
		friend["evac_active"] = false
	_bus_chat_queue.clear()
	# janitor and inspector queue for and ride the closing bus
	_start_staff_bus_home()
	(_janitor["root"] as Node3D).position = Vector3(25, 0, 42)
	(_quake_inspector["root"] as Node3D).position = Vector3(0, 0, 50)
	for i in 600:
		_update_staff_bus(0.05)
	_vehicle_kind = "bus"
	_vehicle_speed = 0.0
	_bus.position = BUS_STOPS[0]
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_update_vehicle(0.016)
	if String(_janitor.get("bus_state", "")) != "aboard" \
			or String(_quake_inspector.get("bus_state", "")) != "aboard":
		failures.append("staff did not board the closing bus: %s %s" % [
			String(_janitor.get("bus_state", "")),
			String(_quake_inspector.get("bus_state", ""))])
	_bus.position = BUS_STOPS[3]
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_update_vehicle(0.016)
	if String(_janitor.get("bus_state", "")) != "done" \
			or String(_quake_inspector.get("bus_state", "")) != "done":
		failures.append("staff did not get off at town")
	_vehicle_kind = ""
	_closing = false
	_closed = false
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	for npc in _npcs:
		npc["bus_waiting"] = -1
		npc["bus_queue"] = -1
		npc["walk_route"] = []
	# reopening next morning after the staff bus home must not
	# break (the inspector's home position was overwritten with
	# a bool, which stopped the game in the Godot debugger)
	_start_staff_bus_home()
	_closing = false
	_closed = true
	_reopen_park()
	if _closed or not (_quake_inspector.get("home") is Vector3) \
			or String(_janitor.get("bus_state", "")) != "" \
			or String(_quake_inspector.get("bus_state", "")) != "":
		failures.append("morning reopen after staff bus home broke")
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	for npc in _npcs:
		npc["bus_waiting"] = -1
		npc["bus_queue"] = -1
		npc["walk_route"] = []
	# at the bus destination everyone aboard gets off there
	_bus_passengers.clear()
	for pi in [0, 1, 2]:
		_bus_passengers.append(pi)
		_npcs[pi]["bus_dest"] = (pi + 1) % 5
	_bus_dest_i = 3
	_vehicle_kind = "bus"
	_vehicle_speed = 0.0
	_bus.position = BUS_STOPS[3]
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_update_vehicle(0.016)
	if 0 in _bus_passengers or 1 in _bus_passengers or 2 in _bus_passengers:
		failures.append("passengers stayed aboard at the destination: %s" \
			% str(_bus_passengers))
	_vehicle_kind = ""
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	for npc in _npcs:
		npc["bus_waiting"] = -1
		npc["bus_queue"] = -1
		npc["walk_route"] = []
	# locomotive crossing: fence panels, barriers and flashing lamps
	if _loco_fence_panels.size() < 180 or _loco_crossings.size() != 6 \
			or _loco_crossing_arms.size() != 12 \
			or _loco_crossing_lamps.size() != 24 or _train_steam.size() != 6:
		failures.append("loco crossing missing fence=%d arms=%d lamps=%d steam=%d" \
			% [_loco_fence_panels.size(), _loco_crossing_arms.size(),
			_loco_crossing_lamps.size(), _train_steam.size()])
	# locomotive front (chimney end) faces along the direction of
	# travel: east at the south crossing, north at the east side
	_loco_depot_state = "ring"
	_train_angle = 0.0
	_update_train()
	if (-_train_cars[0].global_transform.basis.z).dot(Vector3(1, 0, 0)) < 0.99:
		failures.append("locomotive does not face east at the crossing")
	_train_angle = PI / 2.0
	_update_train()
	if (-_train_cars[0].global_transform.basis.z).dot(Vector3(0, 0, -1)) < 0.99:
		failures.append("locomotive does not face north on the east side")
	_train_angle = -0.3
	_update_loco_crossing(1.0)
	if not _loco_crossing_active or _loco_crossing_t < 0.9:
		failures.append("loco crossing barriers did not come down")
	_train_angle = 2.0
	_update_loco_crossing(1.0)
	if _loco_crossing_active or _loco_crossing_t > 0.1:
		failures.append("loco crossing barriers did not go up")
	# crossing bell rings カンカン near an active crossing,
	# and stays silent when the player is far away
	_player.position = Vector3(0, 0, 46)
	_train_angle = -0.3
	_loco_bell_timer = 0.0
	_loco_bell_count = 0
	_update_loco_crossing(0.6)
	_update_loco_crossing(0.6)
	if _loco_bell_count < 2:
		failures.append("crossing bell did not ring near the crossing")
	_player.position = Vector3(0, 0, 1900)
	_loco_bell_timer = 0.0
	_loco_bell_count = 0
	_update_loco_crossing(0.6)
	if _loco_bell_count != 0:
		failures.append("crossing bell rang while the player was far")
	_player.position = Vector3(0, 0.2, 44)
	# the north crossing closes on its own when the train is there
	_train_angle = PI - 0.3
	_update_loco_crossing(1.0)
	if not bool(_loco_crossings[5]["active"]) \
			or float(_loco_crossings[5]["t"]) < 0.9 \
			or _loco_crossing_active:
		failures.append("north loco crossing did not close on its own")
	_train_angle = 0.0
	_update_loco_crossing(1.0)
	# closing time: the garden locomotive runs around to the north
	# junction, takes the spur into its garage, and comes back out
	# onto the ring when the park reopens
	if _loco_depot == null or _loco_spur_total < 20.0:
		failures.append("loco depot missing spur=%f" % _loco_spur_total)
	_train_angle = PI - 0.5
	_loco_depot_state = "ring"
	_start_loco_return()
	var depot_steps := 0
	while _loco_depot_state != "depot" and depot_steps < 400:
		_update_loco_depot(0.5, 1.0)
		depot_steps += 1
	if _loco_depot_state != "depot" \
			or _train_cars[0].position.x > -23.0 \
			or absf(_train_cars[0].position.z + 14.5) > 0.2 \
			or _train_cars[2].position.x > -14.2:
		failures.append("locomotive did not enter its garage state=%s loco=%s last=%s" % [
			_loco_depot_state, str(_train_cars[0].position),
			str(_train_cars[2].position)])
	for i in 6:
		_update_loco_depot(0.5, 1.0)
	if _loco_depot_door_amount > 0.05:
		failures.append("loco depot shutter did not close")
	# nobody gets shut inside the garage: with the player inside
	# beside the train, the shutter opens again, and it closes
	# once the player is back outside
	_player.position = Vector3(-20, 0.2, -12)
	for i in 6:
		_update_loco_depot(0.5, 1.0)
	if _loco_depot_door_amount < 0.85:
		failures.append("loco depot shutter shut the player inside")
	_player.position = Vector3(0, 0.2, 44)
	for i in 6:
		_update_loco_depot(0.5, 1.0)
	if _loco_depot_door_amount > 0.05:
		failures.append("loco depot shutter stayed open after exit")
	# with the train inside the garage, the north crossing in
	# front of the depot must not stay active or keep ringing
	_player.position = Vector3(0, 0.2, -1)
	_loco_bell_timer = 0.0
	_loco_bell_count = 0
	_update_loco_crossing(0.6)
	_update_loco_crossing(0.6)
	if bool(_loco_crossings[5]["active"]) or _loco_bell_count != 0:
		failures.append("depot-front crossing kept ringing active=%s bell=%d" \
			% [str(_loco_crossings[5]["active"]), _loco_bell_count])
	_player.position = Vector3(0, 0.2, 44)
	_start_loco_leaving()
	depot_steps = 0
	while _loco_depot_state != "ring" and depot_steps < 400:
		_update_loco_depot(0.5, 1.0)
		depot_steps += 1
	var loco_radius := Vector2(_train_cars[0].position.x,
		_train_cars[0].position.z - 18.0).length()
	if _loco_depot_state != "ring" or absf(loco_radius - 24.0) > 0.3:
		failures.append("locomotive did not leave its garage state=%s pos=%s" % [
			_loco_depot_state, str(_train_cars[0].position)])
	_train_angle = 0.0
	_update_train()
	_update_loco_crossing(1.0)
	# strong rain: chat notice, locomotive returns to its depot,
	# and it comes back out when the rain eases
	_set_weather("rain", false)
	_bus_chat_queue.clear()
	_set_weather("heavy", false)
	if not _loco_rain_suspended \
			or _loco_depot_state != "returning" \
			or not _bus_chat_queue.any(func(m): return \
				"❌ 雨が強まったため、園内の機関車は、運休でございます。車両基地に戻ります" in m):
		failures.append("loco rain suspension/chat wrong state=%s chat=%s" \
			% [_loco_depot_state, str(_bus_chat_queue)])
	# disaster rain: it stops dead where it is, then resumes
	# returning to the depot when the rain eases to heavy
	_set_weather("disaster", false)
	var stopped_q := _loco_route_q
	for i in 4:
		_update_loco_depot(0.5, 1.0)
	if not _loco_disaster_stopped or _loco_route_q != stopped_q \
			or not _bus_chat_queue.any(func(m): return \
				"災害級の大雨のため、園内の機関車は停止しています" in m):
		failures.append("loco did not stop dead in disaster rain q=%f/%f chat=%s" \
			% [_loco_route_q, stopped_q, str(_bus_chat_queue)])
	_set_weather("heavy", false)
	for i in 4:
		_update_loco_depot(0.5, 1.0)
	if _loco_disaster_stopped or _loco_route_q <= stopped_q \
			or not _bus_chat_queue.any(func(m): return \
				"⚠️ 運転再開をしました。遅れが発生しています" in m):
		failures.append("loco did not resume/chat after disaster chat=%s" \
			% str(_bus_chat_queue))
	_set_weather("sunny", false)
	if _loco_rain_suspended or _loco_depot_state != "leaving":
		failures.append("loco did not resume after rain state=%s" \
			% _loco_depot_state)
	depot_steps = 0
	while _loco_depot_state != "ring" and depot_steps < 400:
		_update_loco_depot(0.5, 1.0)
		depot_steps += 1
	if _loco_depot_state != "ring":
		failures.append("loco did not return to ring after rain")
	# wheels sit on the rails: gauge 0.9 m, bottoms at rail top
	_update_train()
	var wheel_gauge_ok := true
	for car in _train_cars:
		if absf(car.position.y - 0.24) > 0.01:
			wheel_gauge_ok = false
		for child in car.get_children():
			if child is MeshInstance3D \
					and absf(absf(child.position.x) - 0.45) < 0.01 \
					and absf(absf(child.position.z) - 1.25) < 0.01:
				pass
			elif child is MeshInstance3D \
					and absf(absf(child.position.x) - 0.7) < 0.01 \
					and absf(absf(child.position.z) - 1.25) < 0.01:
				wheel_gauge_ok = false
	if not wheel_gauge_ok:
		failures.append("loco wheels off the rails gauge/height")
	# derailment: only at the depot point (angle PI), never on
	# the plain curve; chat, train stopped and tilted, inspector
	# at work, then fixed chat and an empty trial lap
	_bus_chat_queue.clear()
	_loco_derail_cooldown = 0.0
	_train_angle = 0.0
	_update_loco_depot(0.5, 1.0)
	if _loco_derailed:
		failures.append("loco derailed away from the point")
	_loco_derail_point_passes = 2
	_train_angle = PI - 0.05
	_update_loco_depot(0.5, 1.0)
	if not _loco_derailed:
		failures.append("loco did not derail at the point")
	var derailed_angle := _train_angle
	_update_loco_depot(0.5, 1.0)
	_update_quake_inspector(0.1)
	var inspector_at_loco := (_quake_inspector["root"] as Node3D) \
		.position.distance_to(_train_cars[0].position) < 3.0
	if not _loco_derailed or _train_angle != derailed_angle \
			or not inspector_at_loco \
			or not _bus_chat_queue.any(func(m): return \
				"❌ 園内の汽車がポイントの線路で脱線しました。点検員が作業をやっています" in m):
		failures.append("loco derailment/chat/inspector wrong chat=%s" \
			% str(_bus_chat_queue))
	_loco_derail_timer = 0.05
	_update_loco_depot(0.1, 1.0)
	if _loco_derailed or not _loco_trial_run \
			or not _bus_chat_queue.any(func(m): return \
				"🔍 脱線が直りました。脱線点検のためただいまより乗れなくなりました。試運転を開始します" in m):
		failures.append("loco derailment fix/trial chat wrong chat=%s" \
			% str(_bus_chat_queue))
	_loco_trial_angle_left = 0.01
	_update_loco_depot(0.5, 1.0)
	if _loco_trial_run \
			or not _bus_chat_queue.any(func(m): return \
				"✅ 脱線点検が終わりました。正常運転に戻ります" in m):
		failures.append("loco trial run finish/chat wrong chat=%s" \
			% str(_bus_chat_queue))
	# returning to the depot derails at the point every return
	# journey, even during the normal-operation cooldown; after
	# the repair it carries on into the depot exactly once
	for return_trial in 2:
		_closing = true
		_closed = false
		_loco_rain_suspended = false
		_loco_disaster_stopped = false
		_loco_derailed = false
		_loco_trial_run = false
		_loco_depot_state = "ring"
		_train_angle = PI - 0.5
		_loco_derail_cooldown = 999.0
		_loco_derail_point_passes = 0
		_bus_chat_queue.clear()
		_start_loco_return()
		depot_steps = 0
		while not _loco_derailed \
				and _loco_depot_state != "depot" \
				and depot_steps < 400:
			_update_loco_depot(0.25, 1.0)
			depot_steps += 1
		_update_quake_inspector(0.1)
		var return_radius := Vector2(_train_cars[0].position.x,
			_train_cars[0].position.z - 18.0).length()
		if not _loco_derailed or _loco_route_q != 0.0 \
				or absf(return_radius - 24.75) > 0.05 \
				or absf(_train_cars[0].rotation.z - 0.18) > 0.01 \
				or (_quake_inspector["root"] as Node3D).position \
					.distance_to(_train_cars[0].position) >= 3.0 \
				or not _bus_chat_queue.any(func(m): return \
					"❌ 園内の汽車がポイントの線路で脱線しました。点検員が作業をやっています" in m):
			failures.append(
				"loco did not derail returning to depot trial=%d state=%s q=%f radius=%f chat=%s" \
				% [return_trial, _loco_depot_state, _loco_route_q,
					return_radius, str(_bus_chat_queue)])
		_loco_derail_timer = 0.05
		_update_loco_depot(0.1, 1.0)
		if _loco_derailed or _loco_depot_state != "returning" \
				or _loco_trial_run:
			failures.append(
				"loco return derailment repair did not resume return state=%s" \
				% _loco_depot_state)
		var second_return_derailment := false
		depot_steps = 0
		while _loco_depot_state != "depot" and depot_steps < 400:
			_update_loco_depot(0.25, 1.0)
			if _loco_derailed:
				second_return_derailment = true
				break
			depot_steps += 1
		if _loco_depot_state != "depot" or second_return_derailment:
			failures.append(
				"loco did not finish return after derailment trial=%d state=%s second=%s" \
				% [return_trial, _loco_depot_state,
					str(second_return_derailment)])
	# if the rain eases during a return-derailment repair, the
	# locomotive backs out to the ring for its trial lap instead
	_closing = false
	_closed = false
	_loco_rain_suspended = true
	_loco_disaster_stopped = false
	_loco_derailed = false
	_loco_trial_run = false
	_loco_depot_state = "ring"
	_train_angle = PI - 0.5
	_start_loco_return()
	depot_steps = 0
	while not _loco_derailed and depot_steps < 400:
		_update_loco_depot(0.25, 1.0)
		depot_steps += 1
	_loco_rain_suspended = false
	_resume_loco_after_rain()
	if not _loco_derailed or _loco_depot_state != "returning":
		failures.append("rain easing moved derailed loco state=%s" \
			% _loco_depot_state)
	_loco_derail_timer = 0.05
	_update_loco_depot(0.1, 1.0)
	if _loco_derailed or _loco_depot_state != "leaving" \
			or not _loco_trial_run:
		failures.append(
			"loco did not back out for trial after rain eased state=%s" \
			% _loco_depot_state)
	depot_steps = 0
	while _loco_depot_state != "ring" and depot_steps < 400:
		_update_loco_depot(0.25, 1.0)
		depot_steps += 1
	if _loco_depot_state != "ring" or not _loco_trial_run:
		failures.append("loco trial lap did not reach ring state=%s" \
			% _loco_depot_state)
	_loco_trial_angle_left = 0.01
	_update_loco_depot(0.5, 1.0)
	_train_angle = 0.0
	_update_train()
	# guests obey the locomotive fences: crossing the ring only at
	# a level crossing, and waiting while its barriers are down
	_closing = false
	_closed = false
	_evacuating = false
	_evac_returning = false
	_quake_stage = ""
	_bus_wait_assign_t = 9999.0
	for ni in _npcs.size():
		_npcs[ni]["wait"] = 9999.0
		_npcs[ni]["walk_route"] = []
		_npcs[ni]["bus_waiting"] = -1
		_npcs[ni]["bus_queue"] = -1
	var walker := _npcs[0]
	var walker_root := walker["root"] as Node3D
	walker["wait"] = 0.0
	walker["speed"] = 3.0
	walker["area"] = 0
	walker_root.position = Vector3(-20, 0, 18)
	walker["target"] = Vector3(28, 0, -4)
	_train_angle = 2.0
	_update_loco_crossing(1.0)
	var band_violations := 0
	var walker_min_dist := 999.0
	for step_i in 2400:
		_update_npcs(1.0 / 30.0)
		var rel := Vector2(walker_root.position.x,
			walker_root.position.z - 18.0)
		var rr := rel.length()
		if rr > 21.7 and rr < 26.3:
			var wa := atan2(rel.x, rel.y)
			var near_gap := false
			for ca in LOCO_CROSSING_ANGLES:
				if _loco_angle_diff(wa, ca) < 0.16:
					near_gap = true
			if not near_gap:
				band_violations += 1
		walker_min_dist = minf(walker_min_dist,
			walker_root.position.distance_to(Vector3(28, 0, -4)))
		if walker_min_dist < 1.5:
			break
	if band_violations > 0 or walker_min_dist >= 1.5:
		failures.append("guest crossed loco fence violations=%d dist=%.1f pos=%s" \
			% [band_violations, walker_min_dist,
			str(walker_root.position)])
	# waiting at the south crossing while the barriers are down
	walker["wait"] = 0.0
	walker_root.position = Vector3(0, 0, 38)
	walker["target"] = Vector3(0, 0, 46)
	_train_angle = -0.3
	_update_loco_crossing(1.0)
	for step_i in 90:
		_update_npcs(1.0 / 30.0)
	if walker_root.position.z >= 40.0:
		failures.append("guest entered crossing with barriers down z=%.1f" \
			% walker_root.position.z)
	_train_angle = 2.0
	_update_loco_crossing(1.0)
	var walker_max_z := walker_root.position.z
	for step_i in 240:
		_update_npcs(1.0 / 30.0)
		walker_max_z = maxf(walker_max_z, walker_root.position.z)
	if walker_max_z < 44.0:
		failures.append("guest did not cross after barriers rose z=%.1f" \
			% walker_max_z)
	for ni in _npcs.size():
		_npcs[ni]["wait"] = 0.0
	# a visitor car stops before the south-east crossing while the
	# locomotive is passing it, then drives on once it has gone
	var saved_car_pos := _car.position
	var saved_bike_pos := _bike.position
	_car.position = Vector3(60, 0, 120)
	_bike.position = Vector3(64, 0, 120)
	_teleport(Vector3(0, 0.2, 120))
	for vc_i in _visitor_cars.size():
		_visitor_cars[vc_i]["parked"] = vc_i != 0
	var vc0 := _visitor_cars[0]
	var vc0_node := vc0["node"] as Node3D
	vc0["route"] = [Vector3(13, 0, 46)]
	vc0["index"] = 0
	vc0["returning"] = false
	vc0["cur_speed"] = 6.0
	vc0_node.position = Vector3(13, 0, 32)
	vc0_node.rotation.y = 0.0
	_train_angle = 0.3
	_update_loco_crossing(1.0)
	for step_i in 120:
		_update_visitor_cars(0.05)
	if vc0_node.position.z >= 35.5 or float(vc0["cur_speed"]) > 0.5:
		failures.append("visitor car did not stop at crossing z=%.1f speed=%.1f" \
			% [vc0_node.position.z, float(vc0["cur_speed"])])
	_train_angle = 2.5
	_update_loco_crossing(1.0)
	for step_i in 160:
		_update_visitor_cars(0.05)
	if vc0_node.position.z < 41.5:
		failures.append("visitor car did not drive on z=%.1f" \
			% vc0_node.position.z)
	_reset_visitor_cars()
	_car.position = saved_car_pos
	_bike.position = saved_bike_pos
	_bus_wait_assign_t = 0.0
	walker["speed"] = 1.4
	_train_angle = 0.0
	_update_loco_crossing(1.0)
	# shinkansen runs and carries the player to town
	if _shinkansen == null:
		failures.append("shinkansen missing")
	else:
		_shinkansen_at_town = false
		_shinkansen.position = Vector3(26, 6.4, 80)
		_shinkansen_dwell = 12.0
		_state = "play"
		_vehicle_kind = ""
		if _shinkansen_safety_panels.size() != 14 \
				or _shinkansen_doors.size() != 12:
			failures.append("shinkansen safety fences missing count=%d" \
				% _shinkansen_safety_panels.size())
		# platform doors open while the train dwells here,
		# stay shut at the other station, close before departure
		for i in 10:
			_update_shinkansen_doors(0.2)
		if float(_shinkansen_door_open[80.0]) < 0.99 \
				or float(_shinkansen_door_open[1946.0]) > 0.01:
			failures.append("shinkansen platform doors did not open")
		_shinkansen_dwell = 1.0
		for i in 10:
			_update_shinkansen_doors(0.2)
		if float(_shinkansen_door_open[80.0]) > 0.01:
			failures.append("shinkansen platform doors did not close")
		_shinkansen_dwell = 12.0
		_teleport(Vector3(26, 0.2, 92))
		if _try_board_shinkansen():
			failures.append("boarded the shinkansen from the ground")
		_teleport(Vector3(30.2, 7.1, 80))
		if not _try_board_shinkansen():
			failures.append("could not board the shinkansen")
		for i in 800:
			_update_shinkansen(0.05)
		if _shinkansen_riding or not _shinkansen_at_town \
				or _player.global_position.z < 1900.0:
			failures.append("shinkansen did not arrive at town z=%f" \
				% _player.global_position.z)
		_state = "play"
		_teleport(Vector3(0, 0.2, 44))
	# voice recording can start and stop
	_toggle_recording()
	if not _recording:
		failures.append("voice recording did not start")
	_record_t = 0.5
	_toggle_recording()
	if _recording:
		failures.append("voice recording did not stop")
	if _mic_on:
		_toggle_mic()
	# several recordings, played one after another
	DirAccess.make_dir_recursive_absolute("user://recordings")
	for ri in 3:
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_8_BITS
		wav.mix_rate = 8000
		var data := PackedByteArray()
		data.resize(800)
		data.fill(128)
		wav.data = data
		wav.save_to_wav("user://recordings/test_%d.wav" % ri)
	_load_recordings()
	if _recordings.size() < 3:
		failures.append("recordings list too small: %d" % _recordings.size())
	_play_recording()
	if _playback_i != 0:
		failures.append("continuous playback did not start")
	_playback_i = _recordings.size() - 1
	if _record_player != null:
		_record_player.stop()
	_update_mic(0.016)
	if _playback_i != -1:
		failures.append("continuous playback did not finish")
	# mic bus must not be muted or recordings come out silent
	var mic_idx := AudioServer.get_bus_index("Mic")
	if mic_idx == -1 or AudioServer.is_bus_mute(mic_idx):
		failures.append("mic bus muted: recordings would be silent")
	# deleting the first recording removes the oldest one
	_load_recordings()
	var before_count := _recordings.size()
	var first_rec := _recordings[0] if before_count > 0 else ""
	_delete_first_recording()
	if before_count > 0 and (_recordings.size() != before_count - 1 \
			or FileAccess.file_exists(first_rec)):
		failures.append("first recording was not deleted")
	# recording peak detects a real voice level, silence is near zero
	var loud := AudioStreamWAV.new()
	loud.format = AudioStreamWAV.FORMAT_16_BITS
	var loud_data := PackedByteArray()
	loud_data.resize(3200)
	for li in range(0, 3200, 2):
		loud_data.encode_s16(li, 16000)
	loud.data = loud_data
	if _recording_peak(loud) < 0.4:
		failures.append("recording peak did not detect voice level")
	# tunnel walls stop the player on both sides
	_teleport(Vector3(-92, 0.2, 1000))
	_walk_test_dir = Vector3(-1, 0, 0)
	for i in 120:
		_update_player(0.05)
	if _player.global_position.x < -97.35:
		failures.append("player walked through the west tunnel wall x=%f" \
			% _player.global_position.x)
	_teleport(Vector3(-92, 0.2, 900))
	_walk_test_dir = Vector3(1, 0, 0)
	for i in 120:
		_update_player(0.05)
	_walk_test_dir = Vector3.ZERO
	if _player.global_position.x > -86.65:
		failures.append("player walked through the east tunnel wall x=%f" \
			% _player.global_position.x)
	# inside an emergency parking bay the player can walk in,
	# and the bay back wall stops them
	_teleport(Vector3(-92, 0.2, 1000))
	_walk_test_dir = Vector3(1, 0, 0)
	for i in 120:
		_update_player(0.05)
	_walk_test_dir = Vector3.ZERO
	if _player.global_position.x < -86.0 \
			or _player.global_position.x > -80.4:
		failures.append("tunnel parking bay walk wrong x=%f" \
			% _player.global_position.x)
	# while open, a town visitor waits at the stop and rides the
	# bus to ゆうえんち入口
	_closing = false
	_closed = false
	(_npcs[13]["root"] as Node3D).position = Vector3(-13, 0, 1932)
	(_npcs[13]["root"] as Node3D).visible = true
	_npcs[13]["area"] = 3
	_npcs[13]["bus_waiting"] = -1
	_npcs[13]["walk_route"] = []
	_npcs[13]["base_y"] = 0.0
	if not _assign_bus_waiter():
		failures.append("no town visitor was sent to the bus stop")
	for i in 3000:
		_update_npcs(0.05)
		if int(_npcs[13].get("bus_waiting", -1)) >= 0 \
				and (_npcs[13]["walk_route"] as Array).is_empty():
			break
	var waiter_pos := (_npcs[13]["root"] as Node3D).position
	if _bus_ticket_machines.size() != 5:
		failures.append("ticket machines at %d stops, expected 5" \
			% _bus_ticket_machines.size())
	if not _bus_chat_queue.any(func(m): return "切符を買いました" in m):
		failures.append("visitor ticket purchase was not announced: %s" \
			% str(_bus_chat_queue))
	_teleport(_bus_ticket_machine_pos(3) + Vector3(0, 0.2, 1.2))
	var tickets_before := _player_bus_tickets
	if not _try_bus_ticket_machine() \
			or _player_bus_tickets != tickets_before + 1:
		failures.append("player could not buy a bus ticket")
	if waiter_pos.distance_to(BUS_STOPS[3]) > 4.0:
		failures.append("town visitor did not reach the bus stop pos=%s" \
			% str(waiter_pos))
	_vehicle_kind = "bus"
	_vehicle_speed = 0.0
	_bus.position = BUS_STOPS[3]
	_bus_passengers.clear()
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_bus_just_alighted.clear()
	_update_vehicle(0.016)
	if not 13 in _bus_passengers or int(_npcs[13].get("bus_dest", -1)) != 0:
		failures.append("town visitor did not board for the entrance: %s dest=%s" \
			% [str(_bus_passengers), str(_npcs[13].get("bus_dest", -1))])
	_bus.position = BUS_STOPS[0]
	_bus_last_stop_i = -1
	_bus_stop_cooldown = 0.0
	_update_vehicle(0.016)
	if 13 in _bus_passengers or int(_npcs[13].get("area", -1)) != 0:
		failures.append("town visitor did not get off at the entrance")
	_vehicle_kind = ""
	_teleport(Vector3(0, 0.2, 44))
	_player.rotation.y = 0.0
	_call_bus()
	if _bus.position.distance_to(Vector3(0, 0.25, 37)) > 0.1:
		failures.append("8-key sightseeing bus did not come in front")
	_call_route_bus()
	if _route_bus.position.distance_to(Vector3(0, 0.25, 37)) > 0.1 \
			or _route_bus_call_pause != 20.0:
		failures.append("9-key route bus did not come in front")
	var called_pos := _route_bus.position
	_update_route_bus(1.0)
	if _route_bus.position != called_pos:
		failures.append("called route bus did not wait")
	if _route_door_open_amount < 0.9 \
			or _route_front_door_a.rotation.y < 1.0 \
			or _route_front_door_b.rotation.y > -1.8 \
			or _route_auto_door_front.position.z \
				- _route_auto_door_rear.position.z < 1.7:
		failures.append("route bus folding/automatic doors did not open")
	# a bus called 7 m ahead can be driven right away with E/Y
	_bus.position = Vector3(40, 0.05, 30)
	if not _toggle_vehicle() or _vehicle_kind != "route_bus":
		failures.append("called route bus could not be driven right away")
	_toggle_vehicle()
	var parked_pos := _route_bus.position
	_route_bus_call_pause = 0.01
	_update_route_bus(60.0)
	if _route_bus.position != parked_pos:
		failures.append("route bus moved by itself")
	# the player is the driver of the route bus too
	_teleport(_route_bus.position + Vector3(2.5, 0.2, 0))
	if not _toggle_vehicle() or _vehicle_kind != "route_bus":
		failures.append("could not become the route-bus driver")
	var route_before := _route_bus.position
	_vehicle_test_input = Vector2(0, 1)
	_update_vehicle(1.0)
	_vehicle_test_input = Vector2.ZERO
	if _route_bus.position.distance_to(route_before) < 1.0:
		failures.append("route bus did not drive with W input")
	var driver_seat := _route_bus.position \
		+ _route_bus.transform.basis * Vector3(-0.65, 0.95, 3.35)
	if _player.global_position.distance_to(driver_seat) > 0.1:
		failures.append("player is not in the route-bus driver seat")
	var driven_pos := _route_bus.position
	_update_route_bus(1.0)
	if _route_bus.position != driven_pos:
		failures.append("route bus drove itself while player was driver")
	if _route_door_open_amount > 0.1:
		failures.append("route bus doors did not close while driving")
	_toggle_vehicle()
	if _vehicle_kind != "" or _route_bus_call_pause != 20.0:
		failures.append("route bus did not wait after the driver got off")
	var left_pos := _route_bus.position
	_update_route_bus(60.0)
	if _route_bus.position != left_pos:
		failures.append("route bus moved by itself after the driver got off")
	# 西町トンネル: walkable at the north portal and drivable inside
	_teleport(Vector3(-92, 0.2, 130))
	_update_player(0.016)
	if _player.global_position.z < 125.0:
		failures.append("tunnel north portal is blocked by the town clamp")
	if absf(_ground_height(Vector3(-92, 0, 1000))) > 0.1:
		failures.append("tunnel road height is wrong")
	_route_bus.position = Vector3(-92, 0.05, 1900)
	_route_bus.rotation.y = PI
	_teleport(Vector3(-89.5, 0.2, 1900))
	if not _toggle_vehicle() or _vehicle_kind != "route_bus":
		failures.append("could not drive the route bus in the tunnel")
	_vehicle_test_input = Vector2(0, 1)
	_update_vehicle(1.0)
	_vehicle_test_input = Vector2.ZERO
	if _route_bus.position.z > 1899.0 or absf(_route_bus.position.y) > 0.2:
		failures.append("route bus did not drive north through the tunnel")
	# emergency parking bays: a bus can pull into the widened
	# alcove, and the bay walls stop it going farther
	_route_bus.position = Vector3(-83.5, 0.05, 1004)
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if absf(_route_bus.position.x + 83.5) > 0.1 \
			or absf(_route_bus.position.z - 1004.0) > 0.1:
		failures.append("route bus could not stay in tunnel parking bay")
	_route_bus.position = Vector3(-81.0, 0.05, 1018)
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if _route_bus.position.x > -82.0 \
			or _route_bus.position.z > 1017.5:
		failures.append("tunnel parking bay walls did not stop bus")
	if _phase_for_minutes(409.0) != 2 or _phase_for_minutes(410.0) != 3 \
			or _phase_for_minutes(449.0) != 3 \
			or _phase_for_minutes(450.0) != 0:
		failures.append("sunrise phase times are wrong")
	_park_minutes = 430.0
	_set_day_phase(3, true)
	if _sun_disc == null or not _sun_disc.visible \
			or _sun_disc.global_position.y < 20.0:
		failures.append("rising sun is not visible at 7:10")
	_set_day_phase(0, true)
	_park_minutes = 589.0
	_move_park_clock_to_next_opening()
	if _park_minutes != OPENING_MINUTES or OPENING_MINUTES != 590.0:
		failures.append("opening time is not 9:50")
	var route_dest_before := _route_dest_i
	_cycle_current_bus_dest()
	if _route_dest_i == route_dest_before or _route_dest_sign == null \
			or _route_dest_sign.text != "%sゆき" % BUS_DESTS[_route_dest_i]:
		failures.append("route bus destination did not change")
	# visitors board the ordinary Thomas Town bus too
	_route_bus.position = BUS_STOPS[0]
	_route_bus.rotation.y = 0.0
	_route_dest_i = 4
	_route_bus_last_stop_i = -1
	_route_bus_stop_cooldown = 0.0
	(_npcs[3]["root"] as Node3D).position = BUS_STOPS[0] + Vector3(2, 0, 2)
	(_npcs[3]["root"] as Node3D).visible = true
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if not 3 in _route_bus_passengers:
		failures.append("visitor did not board the ordinary bus: %s" \
			% str(_route_bus_passengers))
	# getting off in town: walk into town and stay there, not
	# straight across the map toward the amusement park
	_route_bus.position = BUS_STOPS[3]
	_route_dest_i = 3
	_npcs[3]["bus_dest"] = 3
	_route_bus_last_stop_i = -1
	_route_bus_stop_cooldown = 0.0
	_vehicle_speed = 0.0
	_update_vehicle(0.016)
	if 3 in _route_bus_passengers:
		failures.append("visitor did not get off in town")
	for i in 1200:
		_update_npcs(0.05)
	var town_pos := (_npcs[3]["root"] as Node3D).position
	if town_pos.z < 1900.0 or absf(town_pos.x) > 70.0:
		failures.append("visitor walked somewhere strange after alighting pos=%s" \
			% str(town_pos))
	_toggle_vehicle()
	# Oh my god pose: hands to the cheeks and the label shows
	_toggle_pose("oh_my_god")
	_update_player(0.016)
	if _pose != "oh_my_god" or _oh_my_god_label == null \
			or not _oh_my_god_label.visible \
			or absf(_arm_l.rotation.z - 2.5) > 0.001 \
			or absf(_arm_r.rotation.z + 2.5) > 0.001 \
			or _oh_my_god_mouth == null or not _oh_my_god_mouth.visible:
		failures.append("oh my god pose did not show")
	_toggle_pose("oh_my_god")
	if _pose != "" or _oh_my_god_label.visible \
			or _oh_my_god_mouth.visible:
		failures.append("oh my god pose did not clear")
	# aa pose: both hands raised high and the label shows
	_toggle_pose("aa")
	_update_player(0.016)
	if _pose != "aa" or _aa_label == null or not _aa_label.visible \
			or absf(_arm_l.rotation.z + 2.67) > 0.001 \
			or absf(_arm_r.rotation.z - 2.67) > 0.001 \
			or not _oh_my_god_mouth.visible:
		failures.append("aa pose did not show")
	_toggle_pose("aa")
	if _pose != "" or _aa_label.visible or _oh_my_god_mouth.visible:
		failures.append("aa pose did not clear")
	# earthquake: player and friends copy the visitors (stop, arms
	# up over the head) and the mouth/tongue stays hidden
	_toggle_pose("aa")
	_quake_stage = "shaking"
	_closing = false
	_closed = false
	_update_pose_labels()
	_walk_test_dir = Vector3(1, 0, 0)
	_horiz = Vector3.ZERO
	var friend_pos := (_friends[0]["root"] as Node3D).position
	_update_player(0.016)
	_update_friends(0.016)
	if absf(_arm_l.rotation.x + 2.6) > 0.001 \
			or absf(_arm_r.rotation.x + 2.6) > 0.001 \
			or _horiz.length() > 0.001 \
			or _aa_label.visible or _oh_my_god_mouth.visible \
			or absf((_friends[0]["arm_l"] as Node3D).rotation.x + 2.6) > 0.001 \
			or (_friends[0]["root"] as Node3D).position != friend_pos:
		failures.append("earthquake pose is not like the visitors")
	_quake_stage = ""
	_walk_test_dir = Vector3.ZERO
	_update_pose_labels()
	if not _aa_label.visible or not _oh_my_god_mouth.visible:
		failures.append("aa pose did not come back after the earthquake")
	_toggle_pose("aa")
	# good job pose: thumb up and the label shows
	_toggle_pose("good_job")
	_update_player(0.016)
	if _pose != "good_job" or _good_job_label == null \
			or not _good_job_label.visible or not _good_job_thumb.visible \
			or absf(_arm_r.rotation.z - 2.54) > 0.001:
		failures.append("good job pose did not show")
	_toggle_pose("good_job")
	if _pose != "" or _good_job_label.visible or _good_job_thumb.visible:
		failures.append("good job pose did not clear")
	_set_umbrella(true)
	if _player_umbrella.position != Vector3(0.45, 1.35, 0) \
			or not _player_umbrella.visible:
		failures.append("player umbrella is not like the visitors'")
	_set_umbrella(false)
	# walk inside both buses through their doors
	_route_bus.position = Vector3(0, 0.05, 0)
	_route_bus.rotation.y = 0.0
	_player.global_position = Vector3(2.3, 0.2, -0.45)
	if not _toggle_bus_interior() or _in_bus_kind != "route_bus":
		failures.append("could not enter the route bus")
	_walk_test_dir = Vector3(0, 0, -1)
	for i in 30:
		_update_player(0.05)
	_walk_test_dir = Vector3.ZERO
	var aisle_local := _route_bus.to_local(_player.global_position)
	if aisle_local.z > -1.2 or absf(aisle_local.x) > 0.31 \
			or absf(aisle_local.y - 0.58) > 0.01:
		failures.append("could not walk the route bus aisle")
	_player.global_position = _route_bus.to_global(Vector3(0.72, 0.58, -0.45))
	if not _toggle_bus_interior() or _in_bus_kind != "":
		failures.append("could not leave the route bus")
	_bus.position = Vector3(0, 0.05, 20)
	_bus.rotation.y = 0.0
	_player.global_position = Vector3(2.3, 0.2, 22.6)
	if not _toggle_bus_interior() or _in_bus_kind != "bus":
		failures.append("could not enter the sightseeing bus")
	_player.global_position = _bus.to_global(Vector3(-0.65, 0.58, 3.6))
	if not _toggle_bus_interior() or _vehicle_kind != "bus":
		failures.append("driver seat inside the bus did not start driving")
	_toggle_vehicle()
	# guest seats never overlap the friends' reserved seats
	var taken := {}
	for guest_i in BUS_GUEST_CAPACITY:
		taken[str(_bus_guest_seat_position(guest_i))] = true
	if taken.size() != BUS_GUEST_CAPACITY \
			or taken.has(str(_bus_seat_position(BUS_FRIEND_SEATS[0]))) \
			or taken.has(str(_bus_seat_position(BUS_FRIEND_SEATS[1]))) \
			or taken.has(str(_bus_seat_position(BUS_CHECKER_SEAT))):
		failures.append("bus guest seats overlap the reserved seats")
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	_vehicle_kind = ""
	_in_bus_kind = ""
	_quake_inspector["evac_arrived"] = true
	_update_bus_checker()
	if _inspector_checking_kind != "":
		failures.append("inspector checks an empty bus")
	_in_bus_kind = "bus"
	_update_bus_checker()
	var checker_want := _bus.position + _bus.transform.basis \
		* _bus_seat_position(BUS_CHECKER_SEAT)
	if _inspector_checking_kind != "bus" \
			or (_quake_inspector["root"] as Node3D).position \
				.distance_to(checker_want) > 0.01 \
			or not "バス確認中" in (_quake_inspector["sign"] as Label3D).text:
		failures.append("inspector not checking kind=%s stage=%s bus_state=%s evac=%s pos=%s want=%s sign=%s" % [_inspector_checking_kind, _quake_stage, String(_quake_inspector.get("bus_state", "")), str(_quake_inspector.get("evac_active", false)), str((_quake_inspector["root"] as Node3D).position), str(checker_want), (_quake_inspector["sign"] as Label3D).text])
	_in_bus_kind = ""
	_update_bus_checker()
	if _inspector_checking_kind != "" \
			or (_quake_inspector["root"] as Node3D).position \
				.distance_to(_quake_inspector["home"]) > 0.01:
		failures.append("inspector did not return to his post")
	# friends sit in their own seats while the player is inside
	_in_bus_kind = "bus"
	_update_friends(0.016)
	for fi in _friends.size():
		var want := _bus.position + _bus.transform.basis \
			* _bus_seat_position(BUS_FRIEND_SEATS[fi])
		if (_friends[fi]["root"] as Node3D).position.distance_to(want) > 0.01:
			failures.append("friend is not in their bus seat")
	_muse_following = true
	_update_muse_home(0.016)
	var muse_want := _bus.position + _bus.transform.basis \
		* _bus_seat_position(BUS_MUSE_SEAT)
	if _muse_home_char.global_position.distance_to(muse_want) > 0.01:
		failures.append("muse is not in her bus seat")
	_muse_following = false
	_muse_char_to_room()
	_in_bus_kind = ""
	# A key phone: Muse comes from her room and follows; a second
	# press while she is already here does not repeat the call
	_state = "play"
	_vehicle_kind = ""
	_in_bus_kind = ""
	_in_muse_home = false
	_sleeping = false
	_in_bath = false
	_muse_call_cooldown = 0.0
	_player.global_position = Vector3(0, 0.2, 44)
	if not _call_muse() or not _muse_following \
			or _muse_home_char.get_parent() != self \
			or _player.global_position.distance_to(
				_muse_home_char.global_position) > 3.0 \
			or not "もしもし" in _muse_home_speech.text:
		failures.append("A key phone did not bring Muse")
	if _call_muse():
		failures.append("muse phone repeated while she is already here")
	# phoning while riding a train: she waits, then comes on alighting
	_muse_following = false
	_muse_char_to_room()
	_muse_call_cooldown = 0.0
	_state = "shinkansen"
	if not _call_muse() or not _muse_call_pending \
			or _muse_home_char.get_parent() != _muse_room:
		failures.append("muse phone on a train did not wait")
	_state = "play"
	_update_muse_home(0.016)
	if _muse_call_pending or _muse_home_char.get_parent() != self \
			or _player.global_position.distance_to(
				_muse_home_char.global_position) > 3.0:
		failures.append("muse did not come after alighting")
	# phoning while in a bus seats her in her reserved seat
	_muse_following = false
	_muse_char_to_room()
	_muse_call_cooldown = 0.0
	_in_bus_kind = "bus"
	muse_want = _bus.position + _bus.transform.basis \
		* _bus_seat_position(BUS_MUSE_SEAT)
	if not _call_muse() \
			or _muse_home_char.global_position.distance_to(muse_want) > 0.01:
		failures.append("muse phone in a bus did not seat her")
	_muse_following = false
	_muse_call_pending = false
	_muse_char_to_room()
	_in_bus_kind = ""
	_muse_call_cooldown = 0.0
	_muse_call_phone_t = 0.0
	if _player_phone != null and not _phone_visible:
		_player_phone.visible = false
	# calling a bus with a guest aboard carries the guest along
	_bus_passengers = [0]
	_route_bus_passengers.clear()
	_bus.position = Vector3(0, 0.05, -40)
	_player.global_position = Vector3(10, 0.2, 30)
	_player.rotation.y = 0.0
	_call_bus()
	_update_bus_passenger_seats()
	var guest_pos := (_npcs[0]["root"] as Node3D).position
	if guest_pos.distance_to(_bus.position) > 6.0:
		failures.append("guest was left behind when the bus was called")
	_bus_passengers.clear()
	# umbrellas close on every train, including the shinkansen and
	# the 西町三丁目線 added after the indoor-umbrella rule
	var saved_weather3 := _weather
	_weather = "rain"
	_vehicle_kind = ""
	_in_bus_kind = ""
	for train_state in ["shinkansen", "nishimachi",
			"nishimachi_driver"]:
		_state = train_state
		_set_umbrella(true)
		_update_umbrella_indoors()
		if _umbrella_open or _player_umbrella.visible:
			failures.append("umbrella stayed open in state " \
				+ train_state)
		if not _kenta.is_empty() and _kenta.has("umbrella") \
				and (_kenta["umbrella"] as Node3D).visible:
			failures.append("Kenta umbrella stayed open in state " \
				+ train_state)
	_state = "play"
	_update_umbrella_indoors()
	if not _umbrella_open:
		failures.append("umbrella did not reopen after the train")
	_set_umbrella(false)
	# wipers sweep when only the janitor is aboard, like the lights
	_bus_passengers.clear()
	_route_bus_passengers.clear()
	_janitor["bus_state"] = "aboard"
	_janitor["bus_kind"] = "bus"
	_wiper_t = PI / 12.0
	_update_bus_wipers(0.0)
	var staff_angle: float = (_bus_wipers[0]["pivot"] as Node3D) \
		.rotation.z
	var empty_route_angle: float = (_bus_wipers[2]["pivot"] \
		as Node3D).rotation.z
	if absf(staff_angle) < 0.9 \
			or absf(absf(empty_route_angle) - 0.42) > 0.01:
		failures.append("wipers did not sweep for staff only: %f %f" \
			% [staff_angle, empty_route_angle])
	_janitor["bus_state"] = ""
	_janitor["bus_kind"] = ""
	_weather = saved_weather3
	# flight to 北遊園地 and back
	_vehicle_kind = ""
	_state = "play"
	_player.global_position = _plane.position + Vector3(3, -1, 0)
	if not _start_flight() or _state != "flight":
		failures.append("could not board the plane to north park")
	for i in 60:
		_update_flight(0.5)
	if not _plane_at_north or _state != "play" \
			or _player.global_position.z > -300.0:
		failures.append("flight did not arrive at north park")
	_player.global_position = _plane.position + Vector3(3, -1, 0)
	if not _start_flight():
		failures.append("could not board the return plane")
	for i in 60:
		_update_flight(0.5)
	if _plane_at_north or _state != "play" \
			or _player.global_position.z < 0.0:
		failures.append("return flight did not arrive")
	# grounded signs: entrance, the five-minute towns and the walk
	# to town all stand on poles from the ground, none floating
	if _tunnel_exits != 3:
		failures.append("tunnel emergency exits missing: %d" % _tunnel_exits)
	if _tunnel_parking_bays != 3:
		failures.append("tunnel emergency parking bays missing: %d" \
			% _tunnel_parking_bays)
	if _muse_room == null or _muse_home_char == null:
		failures.append("muse home missing")
	if _muse_holiday == null or _muse_route.size() < 15:
		failures.append("muse holiday missing")
	if _fire_stations.size() != 3:
		failures.append("fire stations missing: %d" % _fire_stations.size())
	if _model_shop == null or _model_shop_clerk_speech == null \
			or _model_shop_layout_train == null:
		failures.append("railway model shop missing")
	var muse_buys_at_shop := false
	for stop in _muse_route:
		if stop[0] == Vector3(18, 0, 101.3) \
				and "鉄道模型の店" in stop[2]:
			muse_buys_at_shop = true
	if not muse_buys_at_shop:
		failures.append("holiday Muse does not buy at the model shop")
	_state = "play"
	_vehicle_kind = ""
	_in_bus_kind = ""
	_model_train_count = 0
	_player.global_position = Vector3(18, 0.2, 101.5)
	if not _buy_model_train() or _model_train_count != 1 \
			or not _player_model_train.visible \
			or not "鉄道模型×1" in _items_label.text:
		failures.append("could not buy a railway model at the counter")
	if not _buy_model_train() or _model_train_count != 2:
		failures.append("second railway model purchase failed")
	_model_train_count = 0
	_player_model_train.visible = false
	_update_items_label()
	_player.global_position = Vector3(0, 0.2, 44)
	if _town_ground_count < 4:
		failures.append("town ground missing: %d" % _town_ground_count)
	if _ground_signs.size() < 43:
		failures.append("ground signs missing: %d" % _ground_signs.size())
	for entry in _ground_signs:
		var sign_root := entry[0] as Node3D
		if sign_root.position.y > 6.91:
			failures.append("sign floating: %s at %s" % [
				entry[1], str(sign_root.position)])
	# following Muse stays at the player's height on a platform /
	# upper floor instead of sinking to ground level, waits where
	# she is while the player drives, and comes once they get out
	_state = "play"
	_vehicle_kind = ""
	_in_bus_kind = ""
	_in_muse_home = false
	_muse_following = true
	_muse_play_timer = 0.0
	_player.global_position = Vector3(0, 12.2, 44)
	_muse_char_to_world(Vector3(1.8, 12.2, 45.8))
	_update_muse_home(0.016)
	if _muse_home_char.global_position.y < 11.0:
		failures.append("following Muse sank from a high place: %s" \
			% str(_muse_home_char.global_position))
	_player.global_position = Vector3(0, 0.2, 44)
	_muse_char_to_world(Vector3(1.8, 0.2, 45.8))
	_vehicle_kind = "car"
	_player.global_position = Vector3(120, 0.2, 44)
	_update_muse_home(0.016)
	if _muse_home_char.global_position.distance_to(
			Vector3(1.8, 0.2, 45.8)) > 0.5:
		failures.append("Muse popped up beside the car: %s" \
			% str(_muse_home_char.global_position))
	_vehicle_kind = ""
	_update_muse_home(0.016)
	if _player.global_position.distance_to(
			_muse_home_char.global_position) > 3.0:
		failures.append("Muse did not come after getting out of the car")
	# umbrellas: both Muses carry one in the rain and close it
	# inside the model shop; the player's closes there and in the
	# fire-station garage too
	var saved_weather4 := _weather
	_weather = "rain"
	_player.global_position = Vector3(0, 0.2, 44)
	_muse_char_to_world(Vector3(1.8, 0.2, 45.8))
	_muse_holiday.position = Vector3(3, 0, 52)
	_update_umbrella_indoors()
	if _muse_umbrella == null or not _muse_umbrella.visible \
			or _muse_holiday_umbrella == null \
			or not _muse_holiday_umbrella.visible:
		failures.append("Muse has no umbrella in the rain")
	_player.global_position = Vector3(18, 0.2, 101.5)
	_muse_char_to_world(Vector3(19.8, 0.2, 101.5))
	_muse_holiday.position = Vector3(18, 0, 101.3)
	_set_umbrella(true)
	_update_umbrella_indoors()
	if _umbrella_open or _muse_umbrella.visible \
			or _muse_holiday_umbrella.visible:
		failures.append("umbrella stayed open in the model shop")
	_player.global_position = Vector3(50, 0.2, 102)
	_set_umbrella(true)
	_update_umbrella_indoors()
	if _umbrella_open:
		failures.append("umbrella stayed open in the fire station")
	_weather = saved_weather4
	_set_umbrella(false)
	_umbrella_auto_closed = false
	_muse_following = false
	_muse_char_to_room()
	_muse_holiday.position = Vector3(3, 0, 52)
	_player.global_position = Vector3(0, 0.2, 44)
	# Tab character cycle includes the inspector as the seventh
	# player character, with helmet, stripes, clipboard and sign;
	# cycling past the inspector removes those accessories again
	var saved_character_index := _character_index
	_character_index = PLAYER_CHARACTERS.size() - 2
	_cycle_character()
	var inspector_sign := _visual.get_node_or_null(
		"PlayerInspectorSign") as Label3D
	if PLAYER_CHARACTERS.size() != 7 \
			or _character_index != PLAYER_CHARACTERS.size() - 1 \
			or PLAYER_CHARACTERS[_character_index]["name"] != "点検員" \
			or _visual.get_node_or_null("PlayerInspectorHelmet") == null \
			or _visual.get_node_or_null(
				"PlayerInspectorStripeUpper") == null \
			or _visual.get_node_or_null(
				"PlayerInspectorStripeLower") == null \
			or _visual.get_node_or_null(
				"PlayerInspectorClipboard") == null \
			or inspector_sign == null \
			or inspector_sign.text != "🔍 点検員":
		failures.append("inspector is not a complete player character")
	_cycle_character()
	if _character_index != 0 \
			or _visual.get_node_or_null("PlayerInspectorSign") != null:
		failures.append("inspector accessories stayed on the next character")
	while _character_index != saved_character_index:
		_cycle_character()
	if failures.is_empty():
		print("BUS_TEST_OK")
		get_tree().quit(0)
	else:
		print("BUS_TEST_FAIL ", "; ".join(failures))
		get_tree().quit(1)


func _run_omikuji_test() -> void:
	# targeted check of the 初詣 spot: walk from the entrance, through
	# the torii, draw the おみくじ with the E/Y chain, and confirm the
	# same fortune comes back on a second press the same day. Uses a
	# separate save file so the real omikuji.cfg is never touched.
	var failures: Array[String] = []
	await get_tree().create_timer(0.6).timeout
	_omikuji_path = "user://omikuji_test.cfg"
	DirAccess.remove_absolute(_omikuji_path)
	_update_omikuji_sign()
	if "まだ" in _omikuji_sign.text or "E/Y" not in _omikuji_sign.text:
		failures.append("sign before draw: %s" % _omikuji_sign.text)
	_teleport(Vector3(0, 0.2, 44))  # just inside the entrance arch
	await get_tree().create_timer(0.2).timeout
	Engine.time_scale = 2.0
	# north up the entrance path, west to the torii, through it
	# (z 38.2 -> 34.7 crosses the torii line z=36 between the pillars)
	for waypoint in [Vector3(0, 0, 38.2), Vector3(-8, 0, 38.2),
			Vector3(-8, 0, 34.7)]:
		var frames := 0
		while frames < 60 * 20:
			var to_wp: Vector3 = waypoint - _player.global_position
			to_wp.y = 0.0
			if to_wp.length() < 0.5:
				break
			_walk_test_dir = to_wp.normalized()
			await get_tree().physics_frame
			frames += 1
		if frames >= 60 * 20:
			failures.append("walk blocked at %s heading %s" % [
				str(_player.global_position), str(waypoint)])
			break
	_walk_test_dir = Vector3.ZERO
	_horiz = Vector3.ZERO
	Engine.time_scale = 1.0
	var pos := _player.global_position
	print("OMIKUJI_WALK pos=", pos)
	if pos.z > 35.2 or absf(pos.x + 8.0) > 1.0:
		failures.append("did not walk through torii to the box: %s" % str(pos))
	# first draw, pinned to 大吉: saved, sign updated, fireworks launch
	_omikuji_force_index = 0
	_board_or_exit()
	var cfg := ConfigFile.new()
	cfg.load(_omikuji_path)
	var saved_date := String(cfg.get_value("omikuji", "date", ""))
	var saved_fortune := String(cfg.get_value("omikuji", "fortune", ""))
	print("OMIKUJI_DRAW1 date=", saved_date, " fortune=", saved_fortune,
		" sign=", _omikuji_sign.text)
	if saved_date != _omikuji_date_key() or saved_fortune != "大吉":
		failures.append("first draw not saved as today/大吉")
	if "大吉" not in _omikuji_sign.text:
		failures.append("sign does not show 大吉: %s" % _omikuji_sign.text)
	var fireworks_on := false
	for fw in _fireworks:
		fireworks_on = fireworks_on or fw.emitting
	if not fireworks_on:
		failures.append("大吉 did not launch fireworks")
	# second press the same day: no redraw, even pinned to 末吉
	_omikuji_force_index = 4
	_board_or_exit()
	cfg.load(_omikuji_path)
	var second_fortune := String(cfg.get_value("omikuji", "fortune", ""))
	print("OMIKUJI_DRAW2 fortune=", second_fortune)
	if second_fortune != "大吉":
		failures.append("second press redrew the fortune: %s" % second_fortune)
	# another day draws again; 末吉 launches no fireworks
	for fw in _fireworks:
		fw.emitting = false
	if not _try_omikuji("2099-01-01"):
		failures.append("next-day draw returned false")
	cfg.load(_omikuji_path)
	var next_fortune := String(cfg.get_value("omikuji", "fortune", ""))
	fireworks_on = false
	for fw in _fireworks:
		fireworks_on = fireworks_on or fw.emitting
	print("OMIKUJI_NEXTDAY fortune=", next_fortune,
		" fireworks=", fireworks_on)
	if next_fortune != "末吉" or fireworks_on:
		failures.append("next-day 末吉 wrong or fireworks launched")
	_omikuji_force_index = -1
	DirAccess.remove_absolute(_omikuji_path)
	if failures.is_empty():
		print("OMIKUJI_TEST_OK")
		get_tree().quit(0)
	else:
		print("OMIKUJI_TEST_FAIL ", "; ".join(failures))
		get_tree().quit(1)
