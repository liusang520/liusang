extends Node3D






const LOT := 24.0
const DAY_TIME := 300.0
const NIGHT_TIME := 300.0
const TRANSITION := 45.0
const DAY_SUN := Color(1.0, 0.95, 0.85)
const SNOW_LOOK := true
const SNOW_TINT := Color(0.93, 0.95, 0.98)

# ===== 四季（对标《无感染区》随季节换地表/屋顶）=====
const SEASON_NAMES := ["春", "夏", "秋", "冬"]
const SEASON_DAYS := 9
var season := 3

func _season_of_day(d: int) -> int:
	# 第 1 天从冬天开始：冬 → 春 → 夏 → 秋，循环
	return (int((d - 1) / SEASON_DAYS) + 3) % 4

func _season_ground() -> Dictionary:
	match season:
		0:
			return {"snow": 0.10, "tint": Color(0.86, 0.90, 0.82), "bright": 0.98, "veg": 0.5, "veg_col": Color(0.32, 0.46, 0.22), "cap": 0.0, "bld_bright": 0.80}
		1:
			return {"snow": 0.0, "tint": Color(0.80, 0.86, 0.74), "bright": 0.95, "veg": 0.78, "veg_col": Color(0.23, 0.43, 0.17), "cap": 0.0, "bld_bright": 0.76}
		2:
			return {"snow": 0.08, "tint": Color(0.88, 0.82, 0.69), "bright": 0.96, "veg": 0.42, "veg_col": Color(0.55, 0.43, 0.19), "cap": 0.0, "bld_bright": 0.80}
	return {"snow": 1.0 if SNOW_LOOK else 0.0, "tint": Color(0.96, 0.975, 0.99), "bright": 1.08, "veg": 0.12, "veg_col": Color(0.42, 0.45, 0.43), "cap": 1.0, "bld_bright": 0.86}
const NIGHT_SUN := Color(0.45, 0.55, 0.95)
const DAY_AMB := Color(0.62, 0.67, 0.73)
const NIGHT_AMB := Color(0.33, 0.37, 0.46)
const DAY_BG := Color(0.09, 0.12, 0.16)
const NIGHT_BG := Color(0.05, 0.06, 0.1)
const DAY_FOG := Color(0.62, 0.66, 0.71)
const NIGHT_FOG := Color(0.09, 0.11, 0.16)
const DAY_SKY_TOP := Color(0.44, 0.56, 0.72)
const DAY_SKY_HOR := Color(0.80, 0.84, 0.89)
const NIGHT_SKY_TOP := Color(0.06, 0.09, 0.18)
const NIGHT_SKY_HOR := Color(0.17, 0.21, 0.34)
const TOWER_COST := 40
const RECRUIT_COST := 30
const REPAIR_COST := 20
const MAX_TOWERS := 8
var survivor_cap := 8
const UNIT_SPEED := 4.4
const UNIT_HP := 100.0
const UNIT_RANGE := 15.0
const UNIT_DMG := 4.0
const UNIT_CD := 1.35

var day := 1
var phase := "day"
var phase_t := 0.0

var scrap := 70
var food := 40
var ammo := 40
var med := 6
var wood := 40
var tech := 0.0
var structures: Array = []
var build_choice := ""
var build_rot := 0.0
var ghost: MeshInstance3D
var ghost_ring: MeshInstance3D
var ghost_label: Label3D
var ghost_ok := false
const GHOST_SIZES := {
	"tower": Vector3(3.0, 2.2, 3.0), 
	"wall": Vector3(6.4, 1.9, 0.8), 
	"wall_wire": Vector3(6.4, 1.4, 0.3), 
	"wall_metal": Vector3(6.4, 2.2, 0.6), 
	"wall_brick": Vector3(6.4, 2.5, 0.9), 
	"gate": Vector3(6.4, 2.7, 1.0), 
	"gate_fort": Vector3(6.4, 3.4, 1.2), 
	"antenna": Vector3(2.4, 8.0, 2.4), 
	"garage": Vector3(6.0, 3.2, 5.6), 
	"farm": Vector3(6.4, 0.35, 6.4), 
	"depot": Vector3(4.6, 2.4, 4.6), 
	"lab": Vector3(4.6, 3.4, 4.6), 
}
var has_won := false
var best_day := 0
var lbl_best: Label
var lbl_temp: Label
var camp_hp := 100.0
var camp_pos := Vector3.ZERO
var hq_bld: Dictionary = {}
var pick_marks: Array = []

var nav_block := {}
var nav_cell := 2.0
var nav_n := 400
var nav_river: Dictionary = {}
var nav_water_n: int = -1
var nav_dirty := true

# —— 寻路加速：位图阻挡 + 复用数组 + 每帧时间预算（避免一口气跑几十条 A* 卡死） ——
var nav_bits := PackedByteArray()
var _nav_g := PackedFloat32Array()
var _nav_came := PackedInt32Array()
var _nav_seen := PackedInt32Array()
var _nav_closed := PackedInt32Array()
var _nav_stamp := 0
var _nav_budget_us := 3200
var _nav_used_us := 0
# 玩家指令（点地图移动）用自己的预算，不和同一帧里几十只丧尸抢
var _nav_order_mode := false
var _nav_order_used := 0
var _nav_path_n := 0
var _nav_abort_n := 0
var _nav_last_complete := false
var _frame_i := 0

# —— 建筑空间索引：避免每只丧尸每帧遍历近 4000 栋楼 ——
var _bld_hcell := 24.0
var _bld_hash: Dictionary = {}
var _bld_hash_n := -1
var _bld_rad_max := 8.0
var _bld_occ: Array = []
var _bld_occ_n := -1
var _bld_occ_ms := 0
var camp_max := 100.0

# ================================================================
#  局域网联机：同一张地图，各自营地，互不控制
#  lan_role: 0 单机 / 1 主机（房主）/ 2 客户端
# ================================================================
const LAN_PORT := 27777
const LAN_MAX := 2
var lan_role := 0
var lan_name := "幸存者"
var lan_conn := 0
var lan_status := ""
var lan_map_total := 0
var lan_map_got := 0
var lan_map_chunks := {}
var lan_map_desc := {}
var lan_map_done := false
var lan_snap_t := 0.0
var lan_fog_t := 0.0
var lan_speed_last := 0.0
var lan_zt := 0.0
var remote_camp_lbl: Label3D = null
var _lan_col_mats: Dictionary = {}
var lan_ping_t := 0.0
var lan_client_ready := false
var lan_host_ready := false
var lan_host_map_ok := false
var lan_client_map_ok := false
var lan_ally_offline := false
var lan_ally_name := ""
var lan_ally_structs: Array = []
var lan_ally_camp: Array = []
var lan_hud_me: Label = null
var lan_hud_ally: Label = null
var lan_started := false
var lan_send_total := 0
var lan_send_i := 0
var lan_map_tries := 0
var lan_save_ms := 0
var lan_fog_last := PackedByteArray()
var bld_ro := false
var ro_panel: PanelContainer
var ro_title: Label
var ro_sub: Label
var lan_last_snap_ms := 0
var lan_map_payload: PackedByteArray = PackedByteArray()
const LAN_CHUNK := 48 * 1024
var lan_host_line: Label
var lan_client_line: Label
var lan_btn_send: Button
var lan_btn_start: Button
var lan_btn_host: Button
var lan_btn_join: Button
var lan_btn_map_cache: Button
var lan_btn_map_save: Button
var lan_btn_map_new: Button
var lan_host_sec: Control
var lan_save_box: Control
var lan_map_lbl: Label
var lan_src_path := ""
var lan_src_meta: Dictionary = {}
var lan_src_label := ""
var lan_world_ready := false
var lan_from_save := false
var lan_pick_for_host := false
var lan_peer_name := ""
var remote := {}
var remote_root: Node3D
var remote_units: Array = []
var remote_structs: Array = []
var remote_camp_mark: Node3D
var remote_mark_tex: ImageTexture
var remote_squad_marks: Array = []
var remote_mat: StandardMaterial3D

var cam: Camera3D
var cam_target := Vector3.ZERO
var cam_dist := 33.0
var cam_yaw := 0.0
var cam_rot_dir := 0.0
const ROT_SPEED := 1.6

var convoys: Array = []
const TETHER := 2.8
var view_2d := false
const ZOOM_MIN := 16.0
const ZOOM_MAX := 240.0
var cam_pan_limit: float = 370.0
var road_nav_segs: Array = []
var data_half: float = 0.0
var cam_zoom_max: float = 240.0
const ZOOM_TILT_LO := 390.0
const ZOOM_TILT_HI := 520.0

var buildings: Array = []
var water_zones: Array = []
var river_pts: Array = []
var river_bridges: Array = []
var river_base := 0.0
var river_amp1 := 0.0
var river_amp2 := 0.0
var river_ph1 := 0.0
var river_ph2 := 0.0
var river_wid := 16.0
var river_on := false
var diag_ang := 0.0
var diag_cx := 0.0
var diag_cz := 0.0
var diag_w := 9.0
var ring_c := Vector2.ZERO
var ring_r := 52.0
var ring_w := 7.0

var ring2_r := 165.0
var ring2_w := 6.0

var districts: Array = []
var radial_roads: Array = []
var _road_acc: Dictionary = {}

var road_h_lines: Array = []
var road_v_lines: Array = []
var prop_root: Node3D
var towers: Array = []
var zombies: Array = []
var zombie_seq := 0
var unit_uid_seq := 0
var blood_marks: Array = []
var _lan_zdmg_acc := {}
var _lan_zatk_acc := {}
var _lan_zcamp_acc := 0.0
var _lan_zmap: Dictionary = {}
var _lan_zrecv_n := 0
var survivors: Array = []

var build_mode := false
var selected_units: Array = []
var unit_rings: Array = []
var time_scale := 1.0
var focus_bld: Dictionary = {}
var squads: Array = [[], [], [], [], []]
var squad_weapon: Array = ["pistol", "pistol", "pistol", "pistol", "pistol"]
var squad_order: Array = ["待命", "待命", "待命", "待命", "待命"]
var sel_squad := -1
var selected_squads: Array = []
const SQUAD_MAX := 4
const SQUAD_LETTERS := ["A", "B", "C", "D", "E"]
const CARRY_MAX := 4
const CARGO_MAX := 32

const VEH_TYPES := {
	"sedan": {"name": "轿车", "speed": 10.5, "cargo": 16, "hp": 480.0, "fuel": 30.0, "fper": 32.0, "seats": 4, "w": 0.34, "ram": 10.0, "noise": 34.0, "col": Color(0.55, 0.62, 0.66)}, 
	"pickup": {"name": "皮卡", "speed": 8.5, "cargo": 32, "hp": 600.0, "fuel": 35.0, "fper": 30.0, "seats": 4, "w": 0.27, "ram": 7.0, "noise": 36.0, "col": Color(0.45, 0.5, 0.42)}, 
	"van": {"name": "面包车", "speed": 7.0, "cargo": 48, "hp": 640.0, "fuel": 40.0, "fper": 28.0, "seats": 4, "w": 0.2, "ram": 5.0, "noise": 38.0, "col": Color(0.6, 0.55, 0.45)}, 
	"truck": {"name": "卡车", "speed": 5.5, "cargo": 64, "hp": 900.0, "fuel": 55.0, "fper": 22.0, "seats": 4, "w": 0.13, "ram": 3.0, "noise": 42.0, "col": Color(0.5, 0.42, 0.35)}, 
	"armored": {"name": "装甲车", "speed": 7.5, "cargo": 24, "hp": 1400.0, "fuel": 45.0, "fper": 26.0, "seats": 4, "w": 0.06, "ram": 0.8, "noise": 30.0, "col": Color(0.3, 0.36, 0.28)}, 
}

var squad_missions: Array = [{}, {}, {}, {}, {}]


var lbl_pop: Label
var lbl_clock: Label
var btn_speed: Array = []
var task_labels: Array = []
var tasks: Array = []
var bld_panel: PanelContainer
var build_palette: PanelContainer
var build_rows: Array = []
var build_range_ring: MeshInstance3D
var bld_title: Label
var bld_sub: Label
var bld_stock: Label
var bld_loot: Label
var bld_workers: Label
var bld_bar: ProgressBar
var bld_prio: Array = []
var bld_btn_demo: Button
var bld_thumb: TextureRect
var bld_capacity: Label
var bld_grid: GridContainer
var bld_addr: Label
var bld_dims: Label
var bld_squad_badge: Label
var lbl_people: Label
var bld_prof_lbl: Label
var bld_prof_members: Label
var btn_cancel_build: Button
var st_panel: PanelContainer
var st_title: Label
var st_info: Label
var st_crew: Label
var st_row_worker: HBoxContainer
var st_btn_repair: Button
var st_btn_demolish: Button
var st_btn_rebuild: Button
var st_btn_weapon: Button
var st_btn_convert: Button
var st_btn_upgrade: Button
var focus_struct: Dictionary = {}
var focus_tower: Dictionary = {}
var st_sub: Label
var st_bar: ProgressBar
var st_actions: VBoxContainer
var focus_st: Dictionary
var ui_root: Control
var menu_panel: Control
var menu_bg_tex: TextureRect
var menu_bg_rect: ColorRect
var menu_bg_idx := 1
var changelog_panel: Control
var pause_panel: Control
var settings_panel: Control
var settings_list: VBoxContainer
var settings_tabs: Array = []
var settings_page := "video"
var credits_panel: Control
var btn_settings_menu: Button
var mini_panel: PanelContainer
var trader_panel: PanelContainer

var fuel := 40
var vehicles: Array = []
var noise_pings: Array = []
var selected_vehicle: Dictionary = {}
var veh_panel: PanelContainer
var squad_markers: Array = []
var edge_layer: Control
var edge_markers: Array = []
var squad_list_panel: PanelContainer
var squad_list_vbox: VBoxContainer
var squad_rows: Array = []
var lbl_sel_info: Label
var lbl_idle_count: Label
var wanderers: Array = []
var loading_lbl: Label
var load_overlay: ColorRect
var load_bar: ProgressBar
var load_pct: Label

var world_panel: Control
var world_list_vbox: VBoxContainer
var new_world_panel: PanelContainer
var new_world_name_edit: LineEdit

var mapinfo_panel: PanelContainer
var mapinfo_lbl: Label
var http_req: HTTPRequest
var current_city_file: String = "zurich.json"
const CITY_FILES := [["zurich.json", "苏黎世 Zürich"], ["geneva.json", "日内瓦 Geneva"], ["basel.json", "巴塞尔 Basel"], ["bern.json", "伯尔尼 Bern"]]


var map_lat: float = 0.0
var map_lon: float = 0.0
var map_size_m: float = 1400.0
var current_map_json: String = ""

var pick_panel: PanelContainer
var pick_search: LineEdit
var pick_map_rect: TextureRect
var pick_mark: Panel
var pick_msg: Label
var pick_ok_btn: Button
var pick_size_btns: Array = []
var pick_size_lbl: Label
var pick_img: Image
var pick_tex: ImageTexture
var pick_tile_x: int = 0
var pick_tile_y: int = 0
var pick_lat: float = 34.261
var pick_lon: float = 108.9422
var pick_size: float = 1200.0
var pick_busy: bool = false
var pick_tile_gcj: bool = false
var pick_map_box: Control
var pick_drag_on: bool = false
var pick_drag_from: Vector2 = Vector2.ZERO
var pick_drag_delta: Vector2 = Vector2.ZERO
var pick_has_map: bool = false
var pick_view_off: Vector2 = Vector2.ZERO
var pick_tile_src: int = -1
var pick_tiles_ok: int = 0
var pick_prog: ProgressBar
var pick_log_lbl: Label
var pick_log_buf: Array = []
const PICK_ZOOM := 15
const PICK_TILE := 256
const PICK_GRID := 7
const PICK_SCALE := 0.78125
const PICK_SIZES := [[1200.0, "1.2km"], [1800.0, "1.8km"], [2400.0, "2.4km"], [4000.0, "4km"]]
const MAP_DIR := "user://maps"
var wander_panel: PanelContainer
var wander_info: Label
var selected_wander: Dictionary = {}
var veh_info: Label
var veh_getoff_btn: Button

var dogs: Array = []
const DOG_MAX := 2
var btn_continue: Button
var has_save := false
var bgm_vol_db := 0.0
var sfx_vol_db := 0.0
var brightness_v := 1.0
var quality_level := 1
var fps_limit_v := 0
var vibration_on := true
var grain_strength := 0.3

var cust_ssao := true
var cust_fog := true
var cust_ssr := false
var cust_glow := true
var cust_msaa := 0
var cust_shadow := 1024
var cust_scale := 0.8
var grain_rect: ColorRect
var char_surface_shader: Shader
var char_outline_shader: Shader
var prev_speed := 1.0
var settings_from := "menu"


var touch_start := Vector2.ZERO
var touch_pos := Vector2.ZERO
var touch_time := 0.0
var dragging := false
var pan_vel := Vector2.ZERO
var cam_fly_active := false
var cam_fly_from := Vector3.ZERO
var cam_fly_to := Vector3.ZERO
var cam_fly_t := 0.0
var cam_fly_dur := 0.5

var cam_trans_active := false
var cam_trans_from_t := Vector3.ZERO
var cam_trans_to_t := Vector3.ZERO
var cam_trans_from_d := 0.0
var cam_trans_to_d := 0.0
var cam_trans_t := 0.0
var cam_trans_dur := 0.6
var last_drag_pos := Vector2.ZERO
var last_drag_time := 0.0
var fingers: Dictionary = {}
var pinch_last := 0.0
var pinch_mid_last := Vector2.ZERO


var world_root: Node3D
var ao_mmi: MultiMeshInstance3D
var city_root: Node3D = null
var _win_thin_drop := 0
var _main_thin_drop := 0
var fx_root: Node3D
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var vig_rect: ColorRect
var vig_mat: ShaderMaterial
var env: Environment
var sky_mat: ProceduralSkyMaterial
var shared_rough_tex: NoiseTexture2D
var shared_surface_tex: Texture2D
var mat_cache: Dictionary = {}
var sel_ring: MeshInstance3D


var hud: CanvasLayer
var fps_label: Label
var lbl_res: Label
var res_value_labels: Array = []
var top_bar: PanelContainer
var top_hb: HBoxContainer
var top_res_box: HBoxContainer
var top_res_names: Array = []
var top_res_icons: Array = []
var btn_squad: Button
var btn_map: Button
var btn_gear: Button
var top_compact := false
const RES_KINDS := ["people", "scrap", "wood", "food", "ammo", "fuel", "med", "tech"]
const RES_COLORS := [
	Color(0.55, 0.82, 0.95), 
	Color(0.78, 0.72, 0.62), 
	Color(0.72, 0.52, 0.32), 
	Color(0.92, 0.62, 0.42), 
	Color(0.85, 0.78, 0.52), 
	Color(0.58, 0.74, 0.78), 
	Color(0.88, 0.52, 0.58), 
	Color(0.62, 0.84, 0.72), 
]
const RES_NAMES := ["人力", "废料", "木料", "食物", "弹药", "汽油", "药品", "研究"]
var lbl_phase: Label
var lbl_tip: Label
var lbl_hp: Label
var raid_lbl: Label
var toast_t := 0.0
var ui_players: Array = []
var amb_player: AudioStreamPlayer
var radio_box: PanelContainer
var radio_lbl: Label
var radio_t := 0.0
var radio_tw: Tween
var radio_queue: Array = []
var over_panel: Control

var rng := RandomNumberGenerator.new()


var bgm: AudioStreamPlayer
var sfx: Array = []
var groan_cd := 0.0

const SAVE_PATH := "user://deadblock_save.json"
const SAVE_DIR := "user://saves"

var map_seed := 0
var map_name := "新世界"
var map_pitch := 27.0
var map_road_w := 6.0
var active_world_id := ""
var active_save_path := SAVE_PATH
const SFX_SHOT := "res://audio/shot.wav"
const SFX_BUILD := "res://audio/build.wav"
const SFX_UI := "res://audio/ui_click.wav"
const SFX_OPEN := "res://audio/ui_open.wav"
const SFX_RADIO := "res://audio/radio.wav"
const SFX_ALARM := "res://audio/alarm.wav"
const AMB_WIND := "res://audio/wind.wav"
const BGM_DAY := "res://audio/day_bgm.wav"
const BGM_NIGHT := "res://audio/night_bgm.wav"


func _ready() -> void :
	_record_load()
	if OS.has_environment("DLTEST"):
		var dl_p: PackedStringArray = str(OS.get_environment("DLTEST")).split(",")
		var t0d: int = Time.get_ticks_msec()
		var dl_ok: bool = await _overpass_download(float(dl_p[0]), float(dl_p[1]), float(dl_p[2]), "user://maps/_dltest.json")
		print("DLTEST total=%.1fs ok=%s" % [float(Time.get_ticks_msec() - t0d) / 1000.0, str(dl_ok)])
		get_tree().quit()
		return
	rng.seed = 20261117
	_build_env()
	_build_camera()
	_build_ui()
	_init_markers()
	_setup_audio()
	_apply_fps()
	_apply_quality()
	_apply_grain()
	_update_grain_matrix()

	for fl in ["newgame.flag", "tomenu.flag"]:
		if FileAccess.file_exists("user://" + fl):
			var dflag := DirAccess.open("user://")
			if dflag != null:
				dflag.remove(fl)
	_build_menu()
	if OS.has_environment("LANUI"):
		var lr: String = OS.get_environment("LANUI")
		if lr == "host":
			_lan_ui_host()
			_lan_map_use_cache()
		elif lr == "lobby":
			lan_role = 0
			lan_status = "输入房主 IP 加入，或者自己开一间"
		elif lr == "client":
			lan_role = 2
			lan_status = "已进房，等房主发地图"
			lan_host_map_ok = false
		_lan_open_panel()
	has_save = not _list_worlds().is_empty()
	btn_continue.disabled = false
	if OS.has_environment("SHOT"):
		if OS.has_environment("MENU"):
			_show_menu()
			if OS.has_environment("DIAGOPEN"):
				_open_diag_panel()
				await get_tree().create_timer(float(OS.get_environment("SHOTWAIT")) if OS.has_environment("SHOTWAIT") else 3.0).timeout
				await RenderingServer.frame_post_draw
				var dimg := get_viewport().get_texture().get_image()
				dimg.save_png("user://pick.png")
				print("DIAG_SAVED ", ProjectSettings.globalize_path("user://pick.png"))
				get_tree().quit()
				return
			_shot_mode()
			return

		active_world_id = _next_world_id()
		active_save_path = _world_file(active_world_id)
		map_seed = 12345
		map_name = "测试世界"
		var cache0: String = _default_map_cache()
		if cache0 == "" or not FileAccess.file_exists(cache0):
			cache0 = "res://maps/basel.json"
		current_map_json = cache0
		current_city_file = cache0
		var mm0: Dictionary = _read_map_meta(cache0)
		if mm0.is_empty():
			map_lat = 0.0
			map_lon = 0.0
			map_size_m = 1400.0
		else:
			map_lat = float(mm0["lat"])
			map_lon = float(mm0["lon"])
			map_size_m = float(mm0["size"])
		await _gen_city_osm(cache0)
		season = _season_of_day(day)
		if OS.has_environment("SEASON"):
			season = clampi(int(OS.get_environment("SEASON")), 0, 3)
		_apply_season()
		if OS.has_environment("PICKPHASE"):
			if OS.has_environment("PICKDAY"):
				phase = "day"
				phase_t = TRANSITION
				_apply_daylight()
			_begin_pick()
			if OS.has_environment("LANMIRROR"):
				var sp: Vector2 = _lm_open_spot()
				print("LANSPOT ", sp, " r=", sp.length())
				remote = {"n": "对方", "c": [sp.x + 8.0, sp.y - 6.0, 96.0], "u": [[sp.x + 2.0, sp.y + 1.2, 0.0, 0, 1, "idle", 100.0], [sp.x + 3.8, sp.y + 3.0, 0.0, 1, 2, "work", 72.0], [sp.x - 2.2, sp.y - 1.4, 0.0, 2, 3, "guard", 55.0], [sp.x - 4.4, sp.y + 2.8, 0.0, 3, 4, "idle", 100.0]], "s": [[sp.x - 6.0, sp.y + 4.4, 0.0, "tower"], [sp.x + 5.6, sp.y + 5.0, 0.0, "wall"], [sp.x + 6.6, sp.y - 3.2, 0.0, "gate"]]}
				_lan_apply_remote()
				if OS.has_environment("LANROBT"):
					var nb: Dictionary = {}
					var nd := 1e9
					for b in buildings:
						var bp2: Vector2 = Vector2(float(b["pos"].x), float(b["pos"].z))
						var dd: float = bp2.distance_to(Vector2(float(remote["c"][0]), float(remote["c"][1])))
						if dd < nd:
							nd = dd
							nb = b
					remote["camp_pos"] = Vector2(float(nb["pos"].x), float(nb["pos"].z))
					print("LANROB owned=", _lan_owned(nb), " dist=", nd, " workers=", nb.get("workers", 0))
					_open_bld(nb)
				cam_target = Vector3(sp.x + 0.8, 2.6, sp.y + 1.4)
				cam_dist = float(OS.get_environment("LANMIRRORZ")) if OS.has_environment("LANMIRRORZ") else 26.0
				_update_camera()
				if OS.has_environment("LANCMP"):
					# 放一块"自己的"绿色方块卡做尺子，直接比对大小
					var zdd: float = clampf(cam_dist / 34.0, 1.0, 12.0)
					var lift0: float = clampf((cam_dist - 70.0) * 0.14, 0.0, 140.0)
					var ownmark := _make_marker("A", Color(0.35, 0.95, 0.45))
					ownmark.position = Vector3(sp.x - 18.0, 2.2 + lift0, sp.y - 16.0)
					ownmark.scale = Vector3(zdd, zdd, zdd)
					var ownmet := Label3D.new()
					ownmet.text = "我的"
					ownmet.font_size = 20
					ownmet.pixel_size = 0.06
					ownmet.billboard = BaseMaterial3D.BILLBOARD_ENABLED
					ownmet.no_depth_test = true
					ownmet.position = Vector3(0, -0.9, 0)
					ownmet.modulate = Color(0.6, 1.0, 0.7)
					ownmark.add_child(ownmet)
				_lan_remote_icon_tick(1.0)
				_lan_remote_icon_tick(1.0)
			await get_tree().create_timer(float(OS.get_environment("SHOTWAIT")) if OS.has_environment("SHOTWAIT") else 3.0).timeout
			await RenderingServer.frame_post_draw
			var im2 := get_viewport().get_texture().get_image()
			im2.save_png("user://pick.png")
			print("PICK_SAVED ", ProjectSettings.globalize_path("user://pick.png"))
			get_tree().quit()
			return
		if OS.has_environment("ADVZ"):
			_shot_spawn_zombies()
		if OS.has_environment("BREACH"):
			await _breach_test()
			return
		_shot_mode()
		return
	if OS.has_environment("AUTOPLAY"):

		active_world_id = _next_world_id()
		active_save_path = _world_file(active_world_id)
		map_seed = 0
		map_name = "自动世界"
		var cache1: String = _default_map_cache()
		if cache1 == "" or not FileAccess.file_exists(cache1):
			cache1 = "res://maps/basel.json"
		current_map_json = cache1
		current_city_file = cache1
		var mm1: Dictionary = _read_map_meta(cache1)
		if not mm1.is_empty():
			map_lat = float(mm1["lat"])
			map_lon = float(mm1["lon"])
			map_size_m = float(mm1["size"])
		else:
			map_lat = 0.0
			map_lon = 0.0
			map_size_m = 1400.0
		await _gen_city_osm(cache1)
		var cands: Array = []
		if OS.has_environment("HQNEAR"):
			var hp: PackedStringArray = str(OS.get_environment("HQNEAR")).split(",")
			var hx: float = float(hp[0])
			var hz: float = float(hp[1])
			var hbest: float = 99999.0
			var hb: Dictionary = {}
			for bb0 in buildings:
				if float(bb0["rad"]) < 2.6:
					continue
				var hd0: float = Vector2(float(bb0["pos"].x) - hx, float(bb0["pos"].z) - hz).length()
				if hd0 < hbest:
					hbest = hd0
					hb = bb0
			if not hb.is_empty():
				cands = [hb]
		else:
			cands = _pick_candidates()
		if cands.size() > 0:
			_choose_hq(cands[0])
		_set_phase("day")
		if OS.has_environment("GODMODE"):
			camp_hp = 1.0e9
		if OS.has_environment("FAST3X"):
			time_scale = 3.0
			_speed_refresh()
		if OS.has_environment("OPENBLD"):
			var ob0: Dictionary = {}
			var obd := 9999.0
			for bb1 in buildings:
				if float(bb1.get("rad", 0.0)) < 3.0 or float(bb1.get("stock", 0.0)) <= 0.0:
					continue
				var d1: float = Vector2(float(bb1["pos"].x) - camp_pos.x, float(bb1["pos"].z) - camp_pos.z).length()
				if d1 < obd:
					obd = d1
					ob0 = bb1
			if not ob0.is_empty():
				_open_bld(ob0)
				print("OPENBLD id=", int(ob0.get("id", -1)), " dist=", snappedf(obd, 0.1))
		if OS.has_environment("WALLSCAN"):
			# 找"横贯全图的长墙"：逐行统计连续阻挡，报最长的几条
			var best: Array = []
			var n2: int = nav_n
			for z2 in range(0, n2, 3):
				var run := 0
				var bs := -1
				var row_i: int = z2 * n2
				for x2 in range(n2):
					if nav_bits[row_i + x2] != 0:
						if run == 0:
							bs = x2
						run += 1
					else:
						if run > 60:
							best.append({"z": z2, "x0": bs, "len": run})
						run = 0
				if run > 60:
					best.append({"z": z2, "x0": bs, "len": run})
			best.sort_custom(func(a, c): return int(a["len"]) > int(c["len"]))
			print("WALLSCAN found=", best.size())
			for i in range(mini(6, best.size())):
				var w: Dictionary = best[i]
				var cz3: float = (float(w["z"]) + 0.5) * nav_cell - nav_n * nav_cell * 0.5
				var cx3: float = (float(w["x0"]) + float(w["len"]) * 0.5) * nav_cell - nav_n * nav_cell * 0.5
				print("WALLSCAN len=%d格(%.0fm) z=%.0f 中点x=%.0f why=%s" % [int(w["len"]), float(w["len"]) * nav_cell, cz3, cx3, _nav_why(Vector3(cx3, 0.0, cz3))])
		if OS.has_environment("CROSSDBG"):
			print("CROSSDBG bridges=%d river_wid=%.1f river_on=%s pts=%d navRiver=%d" % [river_bridges.size(), river_wid, str(river_on), river_pts.size(), nav_river.size()])
			var okc := 0
			var faildirs: Array = []
			for ai2 in range(16):
				var ang2: float = TAU * float(ai2) / 16.0
				var g2 := Vector3(camp_pos.x + cos(ang2) * 260.0, 0.0, camp_pos.z + sin(ang2) * 260.0)
				var pth2: Array = _nav_path_order(camp_pos, g2)
				var dd := 9999.0
				if pth2.size() > 0:
					var lp2: Vector3 = pth2[pth2.size() - 1]
					dd = Vector2(lp2.x - g2.x, lp2.z - g2.z).length()
				if dd < 6.0:
					okc += 1
				else:
					var wpn: Variant = pth2[pth2.size() - 1] if pth2.size() > 0 else Vector3.ZERO
					var wz3: String = _nav_why(wpn) if pth2.size() > 0 else "nopath"
					faildirs.append("%d°(%.0f,%s)" % [ai2 * 22, dd, wz3.left(24)])
			print("CROSSDBG ok=%d/16 fail=%s" % [okc, str(faildirs)])
			var cz0: float = camp_pos.z
			var cx0: float = camp_pos.x
			for dx in [-650, -450, -260, -120, 120, 260, 450, 650]:
				var tgt := Vector3(cx0 + float(dx), 0.0, cz0)
				if _nav_b(_nav_wc(tgt)):
					print("CROSSDBG d=%d 目标阻挡 why=%s inRiver=%s" % [dx, _nav_why(tgt), str(_in_river(tgt))])
					continue
				var pth: Array = _nav_path_order(Vector3(cx0, 0.0, cz0), tgt)
				var ld := -1.0
				if pth.size() > 0:
					var lp: Vector3 = pth[pth.size() - 1]
					ld = Vector2(lp.x - tgt.x, lp.z - tgt.z).length()
				var cr: Array = _navc_path(Vector3(cx0, 0.0, cz0), tgt, 400000)
				var crl := -1.0
				if cr.size() > 0:
					var cw: Vector3 = _navc_cw(cr[cr.size() - 1])
					crl = Vector2(cw.x - tgt.x, cw.z - tgt.z).length()
				print("CROSSDBG d=%d pts=%d 末点差=%.1f 粗=%d 粗末差=%.1f" % [dx, pth.size(), ld, cr.size(), crl])
		if OS.has_environment("PATHTEST"):
			# 全方向可达性体检：从基地出发往四周 16 个方向、3 圈距离下指令，
			# 看有多少目标真的能走到（终点落在目标 5m 内）。这是"点了不动"的量化验收。
			var camp0: Vector3 = camp_pos
			var tot := 0
			var oks := 0
			var fails: Array = []
			var t00: int = Time.get_ticks_msec()
			for dq in [40, 75, 110]:
				for aq in range(12):
					if Time.get_ticks_msec() - t00 > 70000:
						break
					var ang1: float = TAU * float(aq) / 16.0
					var gp := camp0 + Vector3(cos(ang1) * float(dq), 0.0, sin(ang1) * float(dq))
					if _nav_b(_nav_wc(gp)):
						continue
					tot += 1
					var pp: Array = _nav_path_order(camp0, gp)
					var lastd := 9999.0
					if pp.size() > 0:
						var lp: Vector3 = pp[pp.size() - 1]
						lastd = Vector2(lp.x - gp.x, lp.z - gp.z).length()
					if lastd < 5.0:
						oks += 1
					else:
						fails.append("%.0fm/%d°(%.0f)" % [float(dq), aq * 22, lastd])
			print("PATHTEST tot=%d ok=%d fail=%d :: %s" % [tot, oks, fails.size(), str(fails)])
		if OS.has_environment("PATHTEST2"):
			for dq2 in [-650.0, -420.0, -220.0, 220.0, 420.0, 650.0]:
				for vec2 in [Vector3(dq2, 0.0, 0.0), Vector3(0.0, 0.0, dq2)]:
					var gp2: Vector3 = camp_pos + vec2
					if absf(gp2.x) > 640.0 or absf(gp2.z) > 640.0:
						continue
					var t00b: int = Time.get_ticks_msec()
					var pp2: Array = _nav_path_order(camp_pos, gp2)
					var endd := 9999.0
					if pp2.size() > 0:
						var lp2: Vector3 = pp2[pp2.size() - 1]
						endd = Vector2(lp2.x - gp2.x, lp2.z - gp2.z).length()
					print("PATHTEST2 d=%.0f vec=%s pts=%d endd=%.1f ms=%d" % [float(dq2), str(vec2), pp2.size(), endd, Time.get_ticks_msec() - t00b])
		if OS.has_environment("CROSSTEST"):
			# 跨半张图的可达性：8 个方向 × 350/600 米，打印最后一段离目标还有多远
			for dq2 in [350.0, 600.0]:
				var line := ""
				for aq2 in range(8):
					var ang2: float = TAU * float(aq2) / 8.0
					var gp2 := camp_pos + Vector3(cos(ang2) * dq2, 0.0, sin(ang2) * dq2)
					var pp2: Array = _nav_path_order(camp_pos, gp2)
					var ld := 9999.0
					if pp2.size() > 0:
						var lp2: Vector3 = pp2[pp2.size() - 1]
						ld = Vector2(lp2.x - gp2.x, lp2.z - gp2.z).length()
					line += " %d:%.0f" % [aq2 * 45, ld]
					if ld > 20.0:
						print("CROSSTEST fail d=%.0f ang=%d last=(%.0f,%.0f) goal=(%.0f,%.0f) pts=%d" % [dq2, aq2 * 45, 0.0, 0.0, gp2.x, gp2.z, pp2.size()])
				print("CROSSTEST d=%.0f ::%s" % [dq2, line])
		if OS.has_environment("FARPATH"):
			# 远处可达性：从基地向 8 个方向 300/600 米下指令，看是"能走"还是"被河/路切断"
			var outs: Array = []
			for ang2 in range(8):
				var a2: float = TAU * float(ang2) / 8.0
				for dq2 in [300.0, 600.0]:
					var gp2: Vector3 = camp_pos + Vector3(cos(a2) * dq2, 0.0, sin(a2) * dq2)
					if _nav_b(_nav_wc(gp2)):
						outs.append("%d°/%.0f=BLK" % [ang2 * 45, dq2])
						continue
					var pp2: Array = _nav_path_order(camp_pos, gp2)
					var last2 := 9999.0
					if pp2.size() > 0:
						var lp2: Vector3 = pp2[pp2.size() - 1]
						last2 = Vector2(lp2.x - gp2.x, lp2.z - gp2.z).length()
					outs.append("%d°/%.0f=%s(%.0f|n%d)" % [ang2 * 45, dq2, "OK" if last2 < 6.0 else "NO", last2, pp2.size()])
			print("FARPATH ", str(outs))
			print("FARBRIDGES n=%d" % river_bridges.size())
		if OS.has_environment("SPAWNZ"):
			for _i in range(int(OS.get_environment("SPAWNZ"))):
				_start_wave()
		if OS.has_environment("FORCE3X"):
			time_scale = 3.0
			_speed_refresh()
		if OS.has_environment("WALKTEST"):
			# 测试模式：强制进入游戏进行中，并让营地不掉血，否则几只丧尸就能把营地打掉、
			# phase 变 over，整个 tick 直接 return，测出来的"人不动"是假的
			phase = "play"
			camp_hp = 999999.0
			var wd: float = float(OS.get_environment("WALKTEST"))
			await get_tree().create_timer(1.0).timeout
			var walker: Node3D = null
			for u0 in survivors:
				if is_instance_valid(u0):
					walker = u0
					break
			if walker != null and OS.has_environment("WALKFROM"):
				var wf: PackedStringArray = String(OS.get_environment("WALKFROM")).split(",")
				if wf.size() >= 2:
					walker.position = Vector3(float(wf[0]), 0.0, float(wf[1]))
			if walker != null:
				var dist0: float = absf(wd)
				var goal0: Vector3 = walker.position + Vector3( - dist0, 0.0, 0.0)
				var pick := -1
				for ai in range(16):
					var ang0: float = TAU * float(ai) / 16.0
					var gtry := walker.position + Vector3(cos(ang0) * dist0, 0.0, sin(ang0) * dist0)
					if _nav_b(_nav_wc(gtry)):
						continue
					var pt: Array = _nav_path_order(walker.position, gtry)
					if pt.size() > 4:
						goal0 = gtry
						pick = ai
						break
				print("WALK start=", walker.position, " goal=", goal0, " dir=", pick, " d=", dist0)
				if OS.has_environment("NAVCOMP"):
					var comp0 := _nav_component(_nav_wc(walker.position))
					print("NAVCOMP cnt=%d w=%.1f h=%.1f" % [int(comp0.get("cnt", 0)), float(comp0.get("w", 0.0)), float(comp0.get("h", 0.0))])
				if OS.has_environment("NAVCOMP"):
					for dzq2 in range(-2, 3):
						for dxq2 in range(-2, 3):
							if dxq2 == 0 and dzq2 == 0:
								continue
							var wp2 := Vector3(walker.position.x + float(dxq2) * nav_cell, 0.0, walker.position.z + float(dzq2) * nav_cell)
							print("NBWHY d=(%d,%d) blk=%s why=%s" % [dxq2, dzq2, str(_nav_b(_nav_wc(wp2))), _nav_why(wp2)])
				_start_convoy([walker], goal0, "idle", {})
				for _k in range(30):
					await get_tree().create_timer(2.0).timeout
					var cvdbg := {}
					for c0 in convoys:
						if c0["leader"] == walker:
							cvdbg = c0
					var npz: int = -1
					var pidz: int = -1
					if not cvdbg.is_empty():
						npz = (cvdbg["path"] as Array).size()
						pidz = int(cvdbg["pidx"])
					var nb_block := 0
					var cc0 := _nav_wc(walker.position)
					for ddx in range(-1, 2):
						for ddz in range(-1, 2):
							if ddx == 0 and ddz == 0:
								continue
							if _nav_b(_nav_wc(Vector3(walker.position.x + float(ddx) * nav_cell, 0.0, walker.position.z + float(ddz) * nav_cell))):
								nb_block += 1
					print("WALKNB nbr_blocked=%d/8 cell=%s" % [nb_block, str(cc0)])
					if OS.has_environment("WALKDIR"):
						var pat := ""
						var river_hits := 0
						for kk in range(0, 40):
							var pc := _nav_wc(Vector3(walker.position.x - float(kk) * nav_cell, 0.0, walker.position.z))
							var bb := _nav_b(pc)
							if bb:
								pat += "#"
								if nav_river.has(pc):
									river_hits += 1
							else:
								pat += "."
						print("WALKPAT left40=%s river_hits=%d" % [pat, river_hits])
					if OS.has_environment("WALKMAP") and _k == 6:
						var c0m := _nav_wc(walker.position)
						print("WALKMAP cell=", c0m, " inRiver=", _in_river(walker.position), " freeAt=", _free_at(walker.position))
						for mz in range(-22, 23):
							var row := ""
							for mx in range(-22, 23):
								var mc := Vector2i(c0m.x + mx, c0m.y + mz)
								if mx == 0 and mz == 0:
									row += "S"
								elif _nav_b(mc):
									row += "#"
								else:
									row += "."
							print("MAPZ ", row)
					print("WALK ph=%s t=%d pos=%.1f,%.1f d=%.1f cv=%d pidx=%d bstart=%s bgoal=%s st=%.1f gh=%.1f wd=%s" % [phase, _k * 2, walker.position.x, walker.position.z, Vector2(walker.position.x - goal0.x, walker.position.z - goal0.z).length(), npz, pidz, str(_nav_b(_nav_wc(walker.position))), str(_nav_b(_nav_wc(goal0))), float(cvdbg.get("stuck", -1.0)) if not cvdbg.is_empty() else -1.0, float(cvdbg.get("ghost", -1.0)) if not cvdbg.is_empty() else -1.0, str(not cvdbg.is_empty())])
					if OS.has_environment("AUTOSHOT") and _k == 5:
						cam_trans_active = false
						cam_fly_active = false
						cam_target = Vector3(walker.position.x, 0.0, walker.position.z)
						cam_dist = float(OS.get_environment("SHOTDIST")) if OS.has_environment("SHOTDIST") else 110.0
						if OS.has_environment("NAVWHY"):
							var shown := 0
							for dzq in range(-8, 9):
								for dxq in range(-8, 9):
									if shown >= 10:
										break
									var wp := Vector3(walker.position.x + float(dxq) * nav_cell, 0.0, walker.position.z + float(dzq) * nav_cell)
									if not _nav_b(_nav_wc(wp)):
										continue
									var why := _nav_why(wp)
									print("NAVWHY d=(%d,%d) why=%s" % [dxq, dzq, why])
									shown += 1
						if OS.has_environment("NAVSHOW"):
							_nav_overlay_build(walker.position, float(OS.get_environment("NAVR")) if OS.has_environment("NAVR") else 90.0)
						_update_camera()
						await get_tree().create_timer(1.5).timeout
						_update_camera()
						await _save_shot_named("navwalk.png")
						get_tree().quit()
						return
			return
	if OS.has_environment("LANHOST") or OS.has_environment("LANCLIENT"):
		_lan_test_mode()
		return
	_show_menu()




func _build_env() -> void :

	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.34, 0.58)
	sky_mat.sky_horizon_color = Color(0.62, 0.7, 0.82)
	sky_mat.ground_horizon_color = Color(0.55, 0.55, 0.58)
	sky_mat.ground_bottom_color = Color(0.16, 0.15, 0.16)
	sky_mat.sun_angle_max = 22.0
	sky_mat.sun_curve = 6.0
	sky_mat.use_debanding = true
	var sky := Sky.new()
	sky.sky_material = sky_mat

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.4
	env.ambient_light_sky_contribution = 0.7


	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0


	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_luminance_cap = 12.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var glow_lv := [0.0, 0.4, 1.0, 0.7, 0.3, 0.0, 0.0]
	for gi in range(7):
		env.set_glow_level(gi, glow_lv[gi])


	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 0.85
	env.ssao_power = 1.2
	env.ssao_detail = 0.45
	env.ssao_sharpness = 0.98
	env.ssao_horizon = 0.06


	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.2


	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.76, 0.81)
	env.fog_light_energy = 0.62
	env.fog_density = 0.0019
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.2
	env.fog_height = 6.0
	env.fog_height_density = 0.025


	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.72, 0.74, 0.78)
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_gi_inject = 0.6
	env.volumetric_fog_ambient_inject = 0.3
	env.volumetric_fog_sky_affect = 0.3


	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.06

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var vl := CanvasLayer.new()
	vl.layer = 0
	add_child(vl)
	vig_rect = ColorRect.new()
	vig_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig_mat = ShaderMaterial.new()
	vig_mat.shader = load("res://shaders/vignette.gdshader")
	vig_mat.set_shader_parameter("strength", 0.0)
	vig_rect.material = vig_mat
	vl.add_child(vig_rect)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -52, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.light_color = Color(1.0, 0.96, 0.88)
	if _is_mobile_fx():

		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 72.0
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 120.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.45
	# 阴影视差（shadow acne）：太阳斜射 + 阴影贴图 texel 太大时，地面会冒出一条条平行细黑线
	# （玩家看到的"地面上横的黑线"就是它）。加 bias / normal_bias 把自阴影推离表面。
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.8
	sun.shadow_blur = 2.4
	# 软阴影：light_angular_distance>0 才会真正开 PCF/PCSS 软边，shadow_opacity 也才生效，
	# 否则地面上的细长硬边黑线（雪地上一道道黑杠）压不下去
	sun.light_angular_distance = 1.35
	if OS.has_environment("NOSUNSHADOW"):
		sun.shadow_enabled = false


	moon = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-62, 30, 0)
	moon.light_color = Color(0.82, 0.88, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	if _is_mobile_fx():
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		moon.directional_shadow_max_distance = 60.0
	else:
		moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		moon.directional_shadow_max_distance = 90.0
	moon.directional_shadow_split_1 = 0.12
	moon.shadow_bias = 0.12
	moon.shadow_normal_bias = 3.0
	moon.shadow_blur = 1.6
	add_child(moon)
	add_child(sun)

	world_root = Node3D.new()
	world_root.name = "World"
	add_child(world_root)

	fx_root = Node3D.new()
	fx_root.name = "FX"
	add_child(fx_root)

func _build_camera() -> void :
	cam = Camera3D.new()
	cam.fov = 43.0
	cam.far = 900.0
	cam.near = 0.15
	var cattr := CameraAttributesPractical.new()

	cattr.auto_exposure_enabled = false
	cattr.exposure_multiplier = 1.0
	cam.attributes = cattr
	add_child(cam)
	_update_camera()

func _camera_inertia(delta: float) -> void :
	if dragging or fingers.size() != 0 or pan_vel.length() <= 0.01:
		return

	var inertial: Vector3 = Vector3(pan_vel.x, 0.0, pan_vel.y).rotated(Vector3.UP, cam_yaw)
	cam_target.x += inertial.x * delta
	cam_target.z += inertial.z * delta
	pan_vel *= exp(-3.2 * delta)
	var bx: float = clamp(cam_target.x, - cam_pan_limit, cam_pan_limit)
	if bx != cam_target.x:
		cam_target.x = bx
		pan_vel.x = 0.0
	var bz: float = clamp(cam_target.z, - cam_pan_limit, cam_pan_limit)
	if bz != cam_target.z:
		cam_target.z = bz
		pan_vel.y = 0.0
	if pan_vel.length() <= 0.01:
		pan_vel = Vector2.ZERO
	_update_camera()

func _dump_tree() -> void :
	var stack: Array = [[get_tree().current_scene, 0]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var nd: Node = it[0]
		var d: int = int(it[1])
		if d <= 3:
			var cnt: int = nd.get_child_count()
			print("TR ", "  ".repeat(d), nd.name, " [", nd.get_class(), "] ch=", cnt)
		if d < 3:
			for ch in nd.get_children():
				stack.append([ch, d + 1])

func _dump_nodes() -> void :
	var cx: float = float(String(OS.get_environment("CAMSPOT")).split(",")[0])
	var cz: float = float(String(OS.get_environment("CAMSPOT")).split(",")[1])
	var stack: Array = [get_tree().current_scene]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MeshInstance3D and nd.mesh != null:
			var mi2 := nd as MeshInstance3D
			var gab: AABB = mi2.global_transform * mi2.mesh.get_aabb()
			if gab.size.y < 1.6 and gab.intersects(AABB(Vector3(cx - 40.0, -5.0, cz - 40.0), Vector3(80.0, 20.0, 80.0))) and mi2.is_visible_in_tree():
				var ms2 := "none"
				if mi2.material_override is ShaderMaterial:
					var shm := mi2.material_override as ShaderMaterial
					ms2 = "shader:" + (str(shm.shader.resource_path) if shm.shader != null else "?")
					if shm.shader != null and shm.shader.code.length() > 0:
						ms2 += " | " + shm.shader.code.substr(0, 18).replace("\n", " ")
				elif mi2.material_override is StandardMaterial3D:
					ms2 = "std:" + str((mi2.material_override as StandardMaterial3D).albedo_color)
				print("ND ", mi2.name, " sz=", gab.size, " ctr=", gab.get_center(), " mat=", ms2)

func _update_camera() -> void :
	if OS.has_environment("CAMSPOT"):
		var cs2: PackedStringArray = String(OS.get_environment("CAMSPOT")).split(",")
		if cs2.size() >= 2:
			cam_target = Vector3(float(cs2[0]), 0.0, float(cs2[1]))
			cam_dist = float(OS.get_environment("CAMSHOTD")) if OS.has_environment("CAMSHOTD") else cam_dist

	var t := 0.0
	if cam_dist >= ZOOM_TILT_HI:
		t = 1.0
	elif cam_dist > ZOOM_TILT_LO:
		t = clamp((cam_dist - ZOOM_TILT_LO) / (ZOOM_TILT_HI - ZOOM_TILT_LO), 0.0, 1.0)

	var angle3d := atan(1.12 / 0.82)
	var pitch: float = lerp(angle3d, PI * 0.5, t)
	if t >= 1.0:
		# 远视野不再纯俯视：留 10° 倾角，楼才有体积感（纯顶视会像平面地图）
		var fpitch: float = deg_to_rad(80.0)
		var fh2: float = cam_dist * cos(fpitch)
		var fv2: float = cam_dist * sin(fpitch)
		var foff2: Vector3 = Vector3(0.0, 0.0, fh2).rotated(Vector3.UP, cam_yaw)
		cam.position = cam_target + Vector3(0.0, fv2, 0.0) + foff2
		cam.look_at(cam_target, Vector3.UP)
	else:
		var horiz: float = cam_dist * cos(pitch)
		var vert: float = cam_dist * sin(pitch)

		var horiz_off: Vector3 = Vector3(0.0, 0.0, horiz).rotated(Vector3.UP, cam_yaw)
		cam.position = cam_target + Vector3(0.0, vert, 0.0) + horiz_off
		cam.look_at(cam_target, Vector3.UP)

	if t >= 1.0:
		if cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL

		cam.size = 2.0 * tan(deg_to_rad(cam.fov * 0.5)) * cam_dist
		view_2d = true
	else:
		if cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		view_2d = false

	cam.far = clamp(cam_dist * 3.2 + 400.0, 900.0, 9000.0)
	if sun != null:
		sun.directional_shadow_max_distance = clampf(cam_dist * 2.4, 140.0, 520.0)
	_fog_zoom_tick()
	if env != null:
		var fog_k: float = 0.42 if quality_level >= 2 else 0.55
		env.fog_density = clamp(fog_k * 0.30 / max(cam_dist, 30.0), 0.00004, 0.00085) * (1.6 if weather == "rain" else 1.0)
		env.fog_aerial_perspective = clamp(env.fog_aerial_perspective, 0.0, 0.5)
	_update_grain_matrix()




func _ensure_shared_rough() -> NoiseTexture2D:
	if shared_rough_tex != null:
		return shared_rough_tex
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.9
	fn.seed = 20261120
	var g := Gradient.new()
	g.set_color(0, Color(0.72, 0.72, 0.72))
	g.set_color(1, Color(1.0, 1.0, 1.0))
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = fn
	nt.color_ramp = g
	shared_rough_tex = nt
	return nt

func _ensure_surface_tex() -> Texture2D:
	if shared_surface_tex != null:
		return shared_surface_tex
	var tex_path := "res://assets/tex/bld_surface.png"
	if ResourceLoader.exists(tex_path):
		var img_tex: Texture2D = load(tex_path)
		if img_tex != null:
			shared_surface_tex = img_tex
			return img_tex
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.55
	fn.fractal_octaves = 4
	fn.fractal_gain = 0.5
	fn.seed = 20261202
	var g := Gradient.new()
	g.set_color(0, Color(0.74, 0.74, 0.74))
	g.set_color(1, Color(1.0, 1.0, 1.0))
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	nt.noise = fn
	nt.color_ramp = g
	shared_surface_tex = nt
	return nt

var _bld_mat_pool: Array = []
var _wall_array: Texture2DArray = null
var bld_shader: Shader = null
var _wall_pick := 0
var _blddbg_n := 0
const WALL_TEX_NAMES: Array = ["concrete", "plaster", "brick", "metal", "tile", "burnt", "stone", "panel", "block"]


func _ensure_wall_array() -> Texture2DArray:
	if _wall_array != null:
		return _wall_array
	var imgs: Array = []
	for i in range(WALL_TEX_NAMES.size()):
		var path: String = "res://assets/tex/wall_%d_%s.png" % [i + 1, WALL_TEX_NAMES[i]]
		if not ResourceLoader.exists(path):
			print("WALLTEX missing ", path)
			continue
		var t: Texture2D = load(path)
		if t == null:
			continue
		var im: Image = t.get_image()
		if im == null:
			continue
		if im.is_compressed():
			im.decompress()
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		imgs.append(im)
	if imgs.size() < WALL_TEX_NAMES.size():
		print("WALLTEX count=", imgs.size())
		return null
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	_wall_array = arr
	return arr


var _bld_pools: Dictionary = {}
const BLD_TEX_IND: Array = [3, 7, 5, 2, 0, 8]
const BLD_TEX_RES: Array = [1, 4, 2, 6, 8, 0, 5, 6]


func _bld_mat_variant(sd: int, kind: String = "") -> Material:
	var fam := "res"
	if kind == "scrap" or kind == "industrial":
		fam = "ind"
	var pool: Array = _bld_pools.get(fam, [])
	if pool.is_empty():
		var texs: Array = BLD_TEX_IND if fam == "ind" else BLD_TEX_RES
		var scales: Array = [0.17, 0.2, 0.15, 0.185, 0.22]
		var roughs: Array = [0.88, 0.93]
		for ti in texs.size():
			for si in scales.size():
				var m: Material = _mat_vertex_surface(float(scales[si]), int(texs[ti]))
				if m is ShaderMaterial:
					(m as ShaderMaterial).set_shader_parameter("rough_base", float(roughs[si % roughs.size()]))
				elif m is StandardMaterial3D:
					(m as StandardMaterial3D).roughness = float(roughs[si % roughs.size()])
				pool.append(m)
		_bld_pools[fam] = pool
	return pool[abs(sd) % pool.size()]


func _mat_vertex_surface(tri_scale: float = 0.18, tex_pick: int = 0) -> Material:
	var arr := _ensure_wall_array()
	if arr == null or OS.has_environment("NOBLDTEX"):
		return _mat_vertex_surface_old(tri_scale)
	if bld_shader == null:
		bld_shader = load("res://shaders/bld_surface.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = bld_shader
	_wall_pick += 1
	sm.set_shader_parameter("wall_tex", arr)
	sm.set_shader_parameter("tex_idx", clampi(tex_pick, 0, WALL_TEX_NAMES.size() - 1))
	sm.set_shader_parameter("tri_scale", tri_scale)
	sm.set_shader_parameter("tri_off", Vector3(randf() * 17.0, randf() * 17.0, randf() * 17.0))
	sm.set_shader_parameter("bright", 0.84)
	sm.set_shader_parameter("rough_base", 0.92)
	sm.set_shader_parameter("tint_amt", 0.5)
	sm.set_shader_parameter("grime_amt", 1.0)
	sm.set_shader_parameter("emis_col", Vector3(0.045, 0.045, 0.05))
	sm.set_shader_parameter("emis_pow", 1.0)
	return sm


var _road_array: Texture2DArray = null
var _road_mats: Dictionary = {}
var road_shader: Shader = null
const ROAD_TEX_NAMES: Array = ["asphalt", "walk", "gravel"]


func _ensure_road_array() -> Texture2DArray:
	if _road_array != null:
		return _road_array
	var imgs: Array = []
	for i in range(ROAD_TEX_NAMES.size()):
		var path: String = "res://assets/tex/road_%d_%s.png" % [i + 1, ROAD_TEX_NAMES[i]]
		if not ResourceLoader.exists(path):
			print("ROADTEX missing ", path)
			continue
		var t: Texture2D = load(path)
		if t == null:
			continue
		var im: Image = t.get_image()
		if im == null:
			continue
		if im.is_compressed():
			im.decompress()
		if im.get_format() != Image.FORMAT_RGBA8:
			im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		imgs.append(im)
	if imgs.size() < ROAD_TEX_NAMES.size():
		print("ROADTEX count=", imgs.size())
		return null
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	_road_array = arr
	return arr


func _road_mat(kind: String) -> Material:
	if _road_mats.has(kind):
		return _road_mats[kind]
	var arr := _ensure_road_array()
	if arr == null:
		return null
	if road_shader == null:
		road_shader = load("res://shaders/road_surface.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = road_shader
	sm.set_shader_parameter("road_tex", arr)
	var bb: float = 0.66
	if kind == "dirt":
		sm.set_shader_parameter("base_idx", 2)
		sm.set_shader_parameter("tile_m", 4.2)
		sm.set_shader_parameter("line_amt", 0.0)
		sm.set_shader_parameter("tint_amt", 0.3)
		sm.set_shader_parameter("rough", 0.98)
		bb = 0.62
	elif kind == "walk":
		sm.set_shader_parameter("base_idx", 1)
		sm.set_shader_parameter("tile_m", 2.7)
		sm.set_shader_parameter("line_amt", 0.0)
		sm.set_shader_parameter("tint_amt", 0.3)
		sm.set_shader_parameter("rough", 0.94)
		# 原来 0.30：远看细路面直接读成一条黑线，抬到 0.55
		bb = 0.55
	else:
		sm.set_shader_parameter("base_idx", 0)
		sm.set_shader_parameter("tile_m", 8.5)
		sm.set_shader_parameter("line_amt", 1.0)
		sm.set_shader_parameter("tint_amt", 0.32)
		sm.set_shader_parameter("rough", 0.9)
		bb = 0.55
	sm.set_shader_parameter("bright", bb)
	sm.set_shader_parameter("snow", 0.0)
	sm.set_meta("bright_base", bb)
	_road_mats[kind] = sm
	return sm


var _bigseg_n: int = 0

var bld_win_shader: Shader = null
var _bld_win_mat_shared: ShaderMaterial = null


func _bld_win_mat() -> ShaderMaterial:
	if _bld_win_mat_shared != null:
		return _bld_win_mat_shared
	if bld_win_shader == null:
		bld_win_shader = load("res://shaders/bld_win.gdshader")
	var sm := ShaderMaterial.new()
	sm.shader = bld_win_shader
	_bld_win_mat_shared = sm
	return sm


func _mat_vertex_surface_old(tri_scale: float = 0.12) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1)
	m.albedo_texture = _ensure_surface_tex()
	m.roughness_texture = _ensure_shared_rough()
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.uv1_triplanar = true
	m.world_triplanar = tri_scale
	m.roughness = 0.9
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.05, 0.05, 0.054)
	m.emission_energy_multiplier = 1.0
	return m


const DIRT_NAMES: Array = ["dry", "wet", "polluted", "burnt", "war", "radiated", "frost", "humus", "industrial"]
var ground_dirt_array: Texture2DArray = null
var ground_mat: ShaderMaterial = null
var _ground_node: Node3D = null
var _green_cnt := 0
var _green_area := 0.0
var _ind_cnt := 0
var _ind_area := 0.0


func _ensure_dirt_array() -> Texture2DArray:
	if ground_dirt_array != null:
		return ground_dirt_array
	var imgs: Array = []
	for i in range(9):
		var path: String = "res://assets/ground/dirt_%d_%s.png" % [i + 1, DIRT_NAMES[i]]
		if not ResourceLoader.exists(path):
			continue
		var t: Texture2D = load(path)
		if t == null:
			continue
		var im: Image = t.get_image()
		if im == null:
			continue
		if im.is_compressed():
			im.decompress()
		if im.get_format() != Image.FORMAT_RGB8:
			im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		imgs.append(im)
	if imgs.size() < 9:
		print("DIRT missing tiles: ", imgs.size())
		return null
	var arr := Texture2DArray.new()
	arr.create_from_images(imgs)
	ground_dirt_array = arr
	return arr



func _mat_ground_surface(base: Color, zone := 0.42, wetness := 0.0, blend_seed := 0.0) -> Material:
	var arr := _ensure_dirt_array()
	if arr == null:

		var st := StandardMaterial3D.new()
		st.albedo_color = base
		st.albedo_texture = _ensure_surface_tex()
		st.uv1_triplanar = true
		st.uv1_scale = Vector3(0.06, 0.06, 0.06)
		st.roughness = 1.0
		return st
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground_terrain.gdshader")
	m.set_shader_parameter("dirt_tex", arr)
	m.set_shader_parameter("zone", clampf(zone, 0.0, 1.0))
	m.set_shader_parameter("wetness", clampf(wetness, 0.0, 1.0))
	m.set_shader_parameter("blend_noise", fmod(absf(blend_seed) * 0.0113, 1.0))
	m.set_shader_parameter("cam_dist", cam_dist)
	var sg: Dictionary = _season_ground()
	m.set_shader_parameter("tint", sg["tint"])
	m.set_shader_parameter("brightness", float(sg["bright"]))
	m.set_shader_parameter("snow", float(sg["snow"]))
	m.set_shader_parameter("veg", float(sg["veg"]))
	m.set_shader_parameter("veg_col", sg["veg_col"])
	ground_mat = m
	return m



var _land_mats: Array = []

func _mat_landcover(zone := 0.5, wet := 0.0, tint_col := Color(1, 1, 1), bias := 0.0, blend_seed := 0.0, veg_amt := 0.0) -> Material:
	var arr := _ensure_dirt_array()
	if arr == null:
		return _mat_flat_vertex()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground_terrain.gdshader")
	m.set_shader_parameter("dirt_tex", arr)
	m.set_shader_parameter("tint", tint_col)
	m.set_shader_parameter("zone", clampf(zone, 0.0, 1.0))
	m.set_shader_parameter("wetness", clampf(wet, 0.0, 1.0))
	m.set_shader_parameter("layer_bias", bias)
	m.set_shader_parameter("blend_noise", fmod(absf(blend_seed) * 0.0113, 1.0))
	m.set_shader_parameter("cam_dist", cam_dist)
	var sg2: Dictionary = _season_ground()
	m.set_shader_parameter("brightness", 1.06)
	m.set_shader_parameter("veg", clampf(veg_amt, 0.0, 1.0) * float(sg2["veg"]))
	m.set_shader_parameter("snow", float(sg2["snow"]) * 0.9)
	m.set_meta("season_base", [clampf(veg_amt, 0.0, 1.0), float(sg2["snow"])])
	_land_mats.append(m)
	return m

func _apply_season() -> void :
	var sg: Dictionary = _season_ground()
	if ground_mat is ShaderMaterial:
		var gm: ShaderMaterial = ground_mat
		gm.set_shader_parameter("tint", sg["tint"])
		gm.set_shader_parameter("brightness", float(sg["bright"]))
		gm.set_shader_parameter("snow", float(sg["snow"]))
		gm.set_shader_parameter("veg", float(sg["veg"]))
		gm.set_shader_parameter("veg_col", sg["veg_col"])
	for lm in _land_mats:
		if lm is ShaderMaterial:
			var lms: ShaderMaterial = lm
			lms.set_shader_parameter("snow", float(sg["snow"]) * 0.9)
			var base: Array = lms.get_meta("season_base", [])
			if base.size() >= 1:
				lms.set_shader_parameter("veg", float(base[0]) * float(sg["veg"]))
	for fam in _bld_pools:
		for bm in _bld_pools[fam]:
			if bm is ShaderMaterial:
				var bs: ShaderMaterial = bm
				bs.set_shader_parameter("snowcap", float(sg["cap"]))
				bs.set_shader_parameter("bright", float(sg["bld_bright"]))
	# 路面也吃季节：冬天雪盖在柏油上（不然白地面的城市里全是黑路，远景就是"黑线"）
	var sn: float = float(sg["snow"])
	for rk in _road_mats.keys():
		var rm: ShaderMaterial = _road_mats[rk]
		if not (rm is ShaderMaterial):
			continue
		var rb2: float = float(rm.get_meta("bright_base", 0.55))
		rm.set_shader_parameter("snow", clampf(sn * (0.92 if str(rk) == "asphalt" else 0.72), 0.0, 0.96))
		rm.set_shader_parameter("bright", rb2 * (1.0 + 0.22 * sn))
	if _water_mat is ShaderMaterial:
		var wm2: ShaderMaterial = _water_mat
		var sn2: float = float(sg["snow"])
		wm2.set_shader_parameter("deep_col", Color(0.05, 0.075, 0.09).lerp(Color(0.72, 0.76, 0.82), sn2 * 0.85))
		wm2.set_shader_parameter("shallow_col", Color(0.10, 0.15, 0.17).lerp(Color(0.80, 0.84, 0.88), sn2 * 0.85))
		wm2.set_shader_parameter("ripple_strength", 0.17 * (1.0 - 0.75 * sn2))
	if is_instance_valid(sky_mat):
		var f: float = _daylight_factor()
		sky_mat.sky_top_color = NIGHT_SKY_TOP.lerp(DAY_SKY_TOP, f)
		sky_mat.sky_horizon_color = NIGHT_SKY_HOR.lerp(DAY_SKY_HOR, f)

func _mat_ruin(c: Color) -> StandardMaterial3D:
	var key := "ruin" + c.to_html()
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _ensure_surface_tex()
	m.uv1_triplanar = true
	m.world_triplanar = 0.14
	m.roughness = 1.0
	m.metallic = 0.0
	mat_cache[key] = m
	return m


func mat_pbr(c: Color, metallic_v: float, rough_v: float, emis := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metallic_v
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = rough_v
	m.roughness_texture = _ensure_shared_rough()
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	return m

func mat_metal(c: Color, rough_v := 0.38) -> StandardMaterial3D:
	return mat_pbr(c, 1.0, rough_v)

func mat_glass(c: Color) -> StandardMaterial3D:
	var m := mat_pbr(c, 0.0, 0.08)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, 0.32)
	return m

func mat(c: Color, emis := 0.0) -> StandardMaterial3D:
	var key := c.to_html() + ("" if emis == 0.0 else ("e%d" % int(emis * 100.0)))
	if mat_cache.has(key):
		return mat_cache[key]
	var m0 := mat_pbr(c, 0.0, 0.82, emis)
	mat_cache[key] = m0
	return m0

func box(parent: Node3D, size: Vector3, pos: Vector3, c: Color, emis := 0.0, metallic_v := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	if metallic_v > 0.0:
		mi.material_override = mat_metal(c)
	else:
		mi.material_override = mat(c, emis)
	mi.position = pos
	parent.add_child(mi)
	return mi

func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, c: Color, emis := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat(c, emis)
	mi.position = pos
	parent.add_child(mi)
	return mi

func capsule(parent: Node3D, radius: float, height: float, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radius
	cm.height = height
	mi.mesh = cm
	mi.material_override = mat(c)
	mi.position = pos
	parent.add_child(mi)
	return mi


const Models = preload("res://scripts/models.gd")

func _walk_aabb(n: Node3D, pxf: Transform3D) -> AABB:
	var xf := pxf * n.transform
	var first := true
	var out := AABB()
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.mesh != null:
			out = xf * mi.mesh.get_aabb()
			first = false
	for c in n.get_children():
		if c is Node3D:
			var cb := _walk_aabb(c, xf)
			if cb.size != Vector3.ZERO:
				out = cb if first else out.merge(cb)
				first = false
	return AABB() if first else out

func _tint_node(root: Node, c: Color) -> void :
	if root is MeshInstance3D and root.mesh != null:
		var mi: MeshInstance3D = root
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m is StandardMaterial3D:
				var d: StandardMaterial3D = m.duplicate()
				d.albedo_color = d.albedo_color * c
				mi.set_surface_override_material(i, d)
			else:
				var d2 := StandardMaterial3D.new()
				d2.albedo_color = c
				mi.set_surface_override_material(i, d2)
	for ch in root.get_children():
		_tint_node(ch, c)

func _glow_node(root: Node, energy: float) -> void :
	if root is MeshInstance3D and root.mesh != null:
		var mi: MeshInstance3D = root
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m is StandardMaterial3D:
				var d: StandardMaterial3D = m.duplicate()
				d.emission_enabled = true
				d.emission = d.albedo_color
				d.emission_energy_multiplier = energy
				mi.set_surface_override_material(i, d)
	for ch in root.get_children():
		_glow_node(ch, energy)

func _enhance_character(inst: Node3D) -> void :
	if char_surface_shader == null:
		char_surface_shader = load("res://shaders/char_surface.gdshader")
		char_outline_shader = load("res://shaders/char_outline.gdshader")
	_enhance_walk(inst)

func _enhance_walk(n: Node) -> void :
	if n.name == "CharOutline":
		return
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		var tex: Texture2D = null
		for si in mi.mesh.get_surface_count():
			var sm: Material = mi.mesh.surface_get_material(si)
			if sm is StandardMaterial3D and sm.albedo_texture != null:
				tex = sm.albedo_texture
		var smat := ShaderMaterial.new()
		smat.shader = char_surface_shader
		if tex != null:
			smat.set_shader_parameter("albedo_tex", tex)
		mi.material_override = smat

		var ol := MeshInstance3D.new()
		ol.name = "CharOutline"
		ol.mesh = mi.mesh
		var omat := ShaderMaterial.new()
		omat.shader = char_outline_shader
		ol.material_override = omat
		mi.add_child(ol)
	for ch in n.get_children():
		_enhance_walk(ch)

func spawn_model(parent: Node3D, path: String, target_h: float, rot_y := 0.0, tint := Color(1, 1, 1), enhance := false) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	parent.add_child(holder)
	var inst: Node3D = ps.instantiate()
	holder.add_child(inst)
	var ab := _walk_aabb(inst, Transform3D.IDENTITY)
	var sy: float = max(0.001, ab.size.y)
	var sc: float = target_h / sy
	inst.scale = Vector3(sc, sc, sc)
	inst.position = Vector3( - (ab.position.x + ab.size.x * 0.5) * sc, - ab.position.y * sc, - (ab.position.z + ab.size.z * 0.5) * sc)
	holder.rotation.y = rot_y
	if tint.r != 1.0 or tint.g != 1.0 or tint.b != 1.0:
		_tint_node(inst, tint)
	if enhance:
		_enhance_character(inst)
	holder.set_meta("size", Vector3(ab.size.x * sc, ab.size.y * sc, ab.size.z * sc))
	return holder





func _fill_urban_holes(chosen: Array, wz_list: Array) -> void:
	var occ: Dictionary = {}
	var cellh: float = 30.0
	for rb in chosen:
		var k := Vector2i(int(floor(float(rb["x"]) / cellh)), int(floor(float(rb["z"]) / cellh)))
		occ[k] = true
	var added := 0
	var keys: Array = occ.keys()
	for k in keys:
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				if ox == 0 and oz == 0:
					continue
				var k2 := Vector2i(k.x + ox, k.y + oz)
				if occ.has(k2):
					continue
				var cx: float = (float(k2.x) + 0.5) * cellh
				var cz: float = (float(k2.y) + 0.5) * cellh
				# 周围 110 米楼够密才补（同一个城区里），否则是城外的空地
				var near_n := 0
				for ox2 in range(-3, 4):
					for oz2 in range(-3, 4):
						if occ.has(Vector2i(k2.x + ox2, k2.y + oz2)):
							near_n += 1
				if near_n < 18:
					continue
				if added >= 340:
					continue
				var wet := false
				for wz in wz_list:
					if Vector2(cx - wz["c"].x, cz - wz["c"].y).length() < float(wz["r"]) + 26.0:
						wet = true
						break
				if wet:
					continue
				occ[k2] = true
				added += 1
				var seedv2: int = int(abs(cx * 7.31 + cz * 13.7))
				var rng := RandomNumberGenerator.new()
				rng.seed = seedv2
				var nrow: int = rng.randi_range(1, 2)
				var ncol: int = rng.randi_range(1, 2)
				for ri in range(nrow):
					for ci2 in range(ncol):
						var bwid: float = rng.randf_range(9.0, 14.0)
						var bdep: float = rng.randf_range(9.0, 14.0)
						var px: float = cx + (float(ci2) - float(ncol - 1) * 0.5) * (bwid + 3.4) + rng.randf_range(-1.2, 1.2)
						var pz: float = cz + (float(ri) - float(nrow - 1) * 0.5) * (bdep + 3.4) + rng.randf_range(-1.2, 1.2)
						var hsx: float = bwid * 0.5
						var hsz: float = bdep * 0.5
						var rect5: Array = [Vector2( - hsx, - hsz), Vector2(hsx, - hsz), Vector2(hsx, hsz), Vector2( - hsx, hsz)]
						var hh5: float = clampf(rng.randf_range(8.0, 19.0), 8.0, 19.0)
						chosen.append({"x": px, "z": pz, "bw": bwid, "bd": bdep, "h": hh5, "levels": 0.0, "kind": "apartment", "loot": _osm_loot_table({}), "id": int(abs(px * 31.0 + pz * 17.0)), "poly": rect5})
	if OS.has_environment("MAPEXT"):
		print("MAPEXT filled holes cells=", added)


func _merge_small_buildings(src: Array) -> Array:
	var smalls: Dictionary = {}
	var others: Array = []
	for rb in src:
		var mx: float = max(float(rb["bw"]), float(rb["bd"]))
		if mx <= 11.0 and float(rb["bw"]) * float(rb["bd"]) <= 110.0:
			var key := Vector2i(int(floor(float(rb["x"]) / 14.0)), int(floor(float(rb["z"]) / 14.0)))
			if not smalls.has(key):
				smalls[key] = []
			(smalls[key] as Array).append(rb)
		else:
			others.append(rb)
	var out: Array = others
	for key2 in smalls.keys():
		var grp: Array = smalls[key2]
		if grp.size() < 2:
			out.append_array(grp)
			continue
		var sx := 0.0
		var sz := 0.0
		var hh := 0.0
		var x0 := 99999.0
		var x1 := -99999.0
		var z0 := 99999.0
		var z1 := -99999.0
		var gid: int = 0
		for g in grp:
			sx += float(g["x"])
			sz += float(g["z"])
			hh = max(hh, float(g["h"]))
			x0 = min(x0, float(g["x"]) - float(g["bw"]) * 0.5)
			x1 = max(x1, float(g["x"]) + float(g["bw"]) * 0.5)
			z0 = min(z0, float(g["z"]) - float(g["bd"]) * 0.5)
			z1 = max(z1, float(g["z"]) + float(g["bd"]) * 0.5)
			gid += abs(int(g["id"]))
		var cx3: float = (x0 + x1) * 0.5
		var cz3: float = (z0 + z1) * 0.5
		var bwid: float = clampf(x1 - x0, 3.0, 20.0)
		var bdep: float = clampf(z1 - z0, 3.0, 20.0)
		if bwid * bdep > 300.0:
			out.append_array(grp)
			continue
		var rect: Array = [
			Vector2( - bwid * 0.5, - bdep * 0.5), 
			Vector2(bwid * 0.5, - bdep * 0.5), 
			Vector2(bwid * 0.5, bdep * 0.5), 
			Vector2( - bwid * 0.5, bdep * 0.5), 
		]
		var base: Dictionary = grp[0]
		out.append({
			"x": cx3, "z": cz3, "bw": bwid, "bd": bdep, 
			"h": max(hh, 6.0), "levels": float(base["levels"]), 
			"kind": base["kind"], "loot": base["loot"], 
			"id": max(1, gid), "poly": rect, 
		})
	return out


func _osm_kind(tags: Dictionary) -> String:
	var am: String = str(tags.get("amenity", ""))
	var sh: String = str(tags.get("shop", ""))
	var bld_use: String = str(tags.get("building", ""))
	if am in ["hospital", "clinic", "doctors", "pharmacy"]:
		return "med"
	if am in ["school", "college", "university", "library"]:
		return "tech"
	if sh in ["guns", "weapons"] or am == "police":
		return "ammo"
	if sh in ["mall", "supermarket", "convenience", "greengrocer", "bakery"] or am in ["restaurant", "fast_food", "cafe", "bar"]:
		return "food"
	if bld_use in ["industrial", "warehouse"] or str(tags.get("craft", "")) != "":
		return "scrap"
	if sh in ["car", "car_repair", "hardware"]:
		return "wood"
	var roll: float = float(str(tags.get("osm_id", "0")).hash() % 100) / 100.0
	if roll < 0.24:
		return "food"
	if roll < 0.42:
		return "wood"
	if roll < 0.6:
		return "med"
	if roll < 0.78:
		return "ammo"
	if roll < 0.9:
		return "tech"
	return "scrap"


const LOOT_KEYS := ["food", "wood", "scrap", "ammo", "med", "tech"]

func _osm_loot_table(tags: Dictionary) -> Dictionary:
	var am: String = str(tags.get("amenity", ""))
	var sh: String = str(tags.get("shop", ""))
	var use: String = str(tags.get("building", ""))
	var t: Dictionary = {"food": 28.0, "wood": 20.0, "scrap": 22.0, "ammo": 10.0, "med": 12.0, "tech": 8.0}
	match true:
		_ when am in ["hospital", "clinic", "doctors", "pharmacy"]:
			t = {"food": 16.0, "wood": 8.0, "scrap": 12.0, "ammo": 8.0, "med": 52.0, "tech": 4.0}
		_ when am in ["school", "college", "university", "library"]:
			t = {"food": 14.0, "wood": 18.0, "scrap": 10.0, "ammo": 4.0, "med": 6.0, "tech": 48.0}
		_ when sh in ["guns", "weapons"] or am == "police":
			t = {"food": 12.0, "wood": 8.0, "scrap": 12.0, "ammo": 50.0, "med": 14.0, "tech": 4.0}
		_ when sh in ["mall", "supermarket", "convenience", "greengrocer", "bakery"] or am in ["restaurant", "fast_food", "cafe", "bar"]:
			t = {"food": 50.0, "wood": 14.0, "scrap": 12.0, "ammo": 10.0, "med": 10.0, "tech": 4.0}
		_ when use in ["industrial", "warehouse"] or str(tags.get("craft", "")) != "" or sh in ["car", "car_repair", "hardware"]:
			t = {"food": 10.0, "wood": 34.0, "scrap": 34.0, "ammo": 8.0, "med": 8.0, "tech": 6.0}
		_:
			var bump: String = LOOT_KEYS[abs(str(tags.get("id", "0")).hash()) % 5]
			t[bump] = float(t[bump]) + 16.0
	return t

func _pick_loot(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var r: float = rng.randf() * total
	var acc := 0.0
	for k in weights:
		acc += float(weights[k])
		if r <= acc:
			return str(k)
	return "food"

func _osm_road_width(hw: String) -> float:

	if hw in ["motorway", "trunk", "motorway_link", "trunk_link"]:
		return 18.0
	if hw in ["motorway", "trunk", "motorway_link", "trunk_link"]:
		return 15.0
	if hw in ["primary", "primary_link"]:
		return 11.0
	if hw in ["secondary", "secondary_link"]:
		return 9.5
	if hw in ["tertiary", "tertiary_link"]:
		return 7.5
	if hw in ["residential", "unclassified"]:
		return 5.4
	if hw in ["living_street"]:
		return 4.2
	if hw in ["pedestrian"]:
		return 5.0
	if hw in ["service"]:
		return 3.4
	return 4.6


func _ribbon(p1: Vector3, p2: Vector3, width: float, y: float, col: Color, parent: Node3D) -> void :
	var seg := Vector2(p2.x - p1.x, p2.z - p1.z)
	var ll: float = seg.length()
	if ll < 0.5:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.12, ll)
	mi.mesh = bm
	mi.material_override = mat(col)
	mi.position = Vector3((p1.x + p2.x) * 0.5, y, (p1.z + p2.z) * 0.5)
	mi.rotation.y = atan2(seg.x, seg.y)
	parent.add_child(mi)


func _project_geom(geom: Array, proj: Callable) -> Array:
	var out: Array = []
	for g in geom:
		if typeof(g) != TYPE_DICTIONARY:
			continue
		if not g.has("lat") or not g.has("lon"):
			continue
		out.append(proj.call(g))
	return out


func _mat_flat_vertex() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1)
	m.roughness = 0.95
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(0.045, 0.045, 0.048)
	m.emission_energy_multiplier = 1.0
	return m


var _water_mat: Material = null

func _mat_water() -> Material:
	if _water_mat != null:
		return _water_mat
	# 兼容渲染器下没有 SSR/反射探针，纯 PBR 水面会渲染成一块死黑；改用自带波纹的着色器
	var path := "res://shaders/water_surface.gdshader"
	if ResourceLoader.exists(path):
		var sm := ShaderMaterial.new()
		sm.shader = load(path)
		_water_mat = sm
		return _water_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.148, 0.172, 0.158)
	m.roughness = 0.16
	m.metallic = 0.0
	m.metallic_specular = 0.55
	m.emission_enabled = true
	m.emission = Color(0.052, 0.066, 0.058)
	m.emission_energy_multiplier = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water_mat = m
	return m


func _flat_polygon_st(st: SurfaceTool, pts: Array, y: float, col: Color) -> void :
	if pts.size() < 3:
		return
	var idx := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	if idx.size() < 3:
		return
	for k in range(0, idx.size() - 2, 3):
		var ia: int = idx[k]
		var ib: int = idx[k + 1]
		var ic: int = idx[k + 2]
		_st_tri(st, Vector3(pts[ia].x, y, pts[ia].y), Vector3(pts[ic].x, y, pts[ic].y), Vector3(pts[ib].x, y, pts[ib].y), Vector3(0, 1, 0), col)


func _water_polygon(pts: Array, col: Color, parent: Node3D) -> void :
	if pts.size() < 3:
		return
	var warea := 0.0
	for k2 in pts.size():
		var a2: Vector2 = pts[k2]
		var b2: Vector2 = pts[(k2 + 1) % pts.size()]
		warea += a2.x * b2.y - b2.x * a2.y
	warea = absf(warea) * 0.5
	# 小于 260 平米的水面（水洼/喷泉/退化条）不画，否则冬天就是满地黑片
	if warea < 260.0:
		return
	var idx := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	if idx.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, idx.size() - 2, 3):
		_st_tri(st, Vector3(pts[idx[k]].x, 0.06, pts[idx[k]].y), Vector3(pts[idx[k + 2]].x, 0.06, pts[idx[k + 2]].y), Vector3(pts[idx[k + 1]].x, 0.06, pts[idx[k + 1]].y), Vector3(0, 1, 0), col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat_water()
	parent.add_child(mi)



func _sign2(p: Vector2, a: Vector2, b: Vector2) -> float:
	return (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)

func _point_in_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := _sign2(p, a, b)
	var d2 := _sign2(p, b, c)
	var d3 := _sign2(p, c, a)
	var has_neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var has_pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (has_neg and has_pos)

func _polygon_area_sign(pts: Array) -> float:
	var s := 0.0
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s


func _rd_pt_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

# 楼脚有没有压到路面：采样路段的端点/中点是否落在楼里，或楼心离路中线过近
func _poly_on_road(poly: Array, cx: float, cz: float, grid: Dictionary, cell_sz: float) -> bool:
	var wp: Array = []
	var bbmin := Vector2(1e9, 1e9)
	var bbmax := Vector2(-1e9, -1e9)
	var cen := Vector2.ZERO
	for p in poly:
		var w: Vector2 = Vector2(float(p.x) + cx, float(p.y) + cz)
		wp.append(w)
		bbmin = Vector2(minf(bbmin.x, w.x), minf(bbmin.y, w.y))
		bbmax = Vector2(maxf(bbmax.x, w.x), maxf(bbmax.y, w.y))
		cen += w
	cen /= maxf(1.0, float(wp.size()))
	var c0 := Vector2i(int(floor(bbmin.x / cell_sz)), int(floor(bbmin.y / cell_sz)))
	var c1 := Vector2i(int(floor(bbmax.x / cell_sz)), int(floor(bbmax.y / cell_sz)))
	if (c1.x - c0.x) * (c1.y - c0.y) > 400:
		return false
	for gy in range(c0.y, c1.y + 1):
		for gx in range(c0.x, c1.x + 1):
			var key := Vector2i(gx, gy)
			if not grid.has(key):
				continue
			for seg in grid[key]:
				var a: Vector2 = seg[0]
				var b: Vector2 = seg[1]
				var hw: float = float(seg[2])
				if _rd_pt_seg(cen, a, b) < hw * 0.50:
					return true
				for vp in wp:
					if _rd_pt_seg(vp, a, b) < hw * 0.72:
						return true
	return false

func _clean_polygon(pts: Array) -> Array:
	var uniq: Array = []
	for p in pts:
		if uniq.is_empty() or Vector2(uniq.back()).distance_squared_to(Vector2(p)) > 1e-07:
			uniq.append(Vector2(p))
	if uniq.size() > 1 and Vector2(uniq[0]).distance_squared_to(Vector2(uniq.back())) < 1e-07:
		uniq.pop_back()
	if uniq.size() < 3:
		return uniq
	var cur: Array = uniq
	var changed := true
	while changed and cur.size() > 3:
		changed = false
		var m := cur.size()
		var nxt: Array = []
		for k in m:
			var a: Vector2 = cur[(k - 1 + m) % m]
			var b: Vector2 = cur[k]
			var c: Vector2 = cur[(k + 1) % m]
			var crossv := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
			var edge_scale: float = max(1e-06, a.distance_to(b) * b.distance_to(c))
			if absf(crossv) < 1e-05 * edge_scale:
				changed = true
			else:
				nxt.append(b)
		cur = nxt
	return cur


func _ear_triangulate(pts: Array) -> Array:
	var n := pts.size()
	if n < 3:
		return []
	var ring: Array = []
	for i in n:
		ring.append(i)
	var ccw: bool = _polygon_area_sign(pts) > 0.0
	var tris: Array = []
	var guard := 0
	var max_guard := n * n + 8
	while ring.size() > 3 and guard < max_guard:
		guard += 1
		var m := ring.size()
		var clipped := false
		for k in m:
			var i0: int = ring[(k - 1 + m) % m]
			var i1: int = ring[k]
			var i2: int = ring[(k + 1) % m]
			var a: Vector2 = pts[i0]
			var b: Vector2 = pts[i1]
			var c: Vector2 = pts[i2]
			var crossv := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

			if absf(crossv) < 1e-07:
				tris.append([i0, i1, i2])
				ring.erase(i1)
				clipped = true
				break
			if (ccw and crossv <= 0.0) or (( not ccw) and crossv >= 0.0):
				continue
			var contains := false
			for j in ring:
				if j == i0 or j == i1 or j == i2:
					continue
				if _point_strictly_inside(pts[j], a, b, c):
					contains = true
					break
			if contains:
				continue
			tris.append([i0, i1, i2])
			ring.erase(i1)
			clipped = true
			break
		if not clipped:

			var best_k := -1
			var best_area := 1e+30
			for k in m:
				var i0: int = ring[(k - 1 + m) % m]
				var i1: int = ring[k]
				var i2: int = ring[(k + 1) % m]
				var ar: float = absf((pts[i1].x - pts[i0].x) * (pts[i2].y - pts[i0].y) - (pts[i1].y - pts[i0].y) * (pts[i2].x - pts[i0].x))
				if ar < best_area:
					best_area = ar
					best_k = k
			if best_k < 0:
				break
			var bi0: int = ring[(best_k - 1 + m) % m]
			var bi1: int = ring[best_k]
			var bi2: int = ring[(best_k + 1) % m]
			tris.append([bi0, bi1, bi2])
			ring.erase(bi1)
	if ring.size() == 3:
		tris.append([ring[0], ring[1], ring[2]])
	return tris


func _point_strictly_inside(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := _sign2(p, a, b)
	var d2 := _sign2(p, b, c)
	var d3 := _sign2(p, c, a)
	var all_pos: bool = d1 > 1e-07 and d2 > 1e-07 and d3 > 1e-07
	var all_neg: bool = d1 < -1e-07 and d2 < -1e-07 and d3 < -1e-07
	return all_pos or all_neg

func _st_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void :
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(col)
	st.add_vertex(c)

func _st_vert(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, uv: Vector2) -> void :
	st.set_normal(n)
	st.set_color(col)
	st.set_uv(uv)
	st.add_vertex(p)


func _st_tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, ua: Vector2, ub: Vector2, uc: Vector2) -> void :
	_st_vert(st, a, n, col, ua)
	_st_vert(st, b, n, col, ub)
	_st_vert(st, c, n, col, uc)


func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void :
	_st_tri(st, a, b, c, n, col)
	_st_tri(st, a, c, d, n, col)




func _offset_polyline(pts: PackedVector2Array, off: float) -> PackedVector2Array :
	var out := PackedVector2Array()
	var n: int = pts.size()
	if n < 2:
		return pts
	for i in n:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, n - 1)]
		var d: Vector2 = b - a
		if d.length() < 0.0001:
			out.append(pts[i])
			continue
		d = d.normalized()
		var perp := Vector2( - d.y, d.x)
		var sc := 1.0
		if i > 0 and i < n - 1:
			var d0: Vector2 = (pts[i] - pts[i - 1]).normalized()
			var d1: Vector2 = (pts[i + 1] - pts[i]).normalized()
			var p0 := Vector2( - d0.y, d0.x)
			var p1 := Vector2( - d1.y, d1.x)
			var pv: Vector2 = p0 + p1
			if pv.length() > 0.0001:
				pv = pv.normalized()
				# 斜接倍数原来能到 2.4，急转弯处会甩出一根尖刺（地面上那几道白色锐角楔子）
				sc = clampf(1.0 / maxf(0.74, perp.dot(pv)), 1.0, 1.55)
		out.append(pts[i] + perp * off * sc)
	return out


func _st_polyline_strip(st: SurfaceTool, pts: PackedVector2Array, width: float, y: float, col: Color, th: float) -> void :
	var n: int = pts.size()
	if n < 2:
		return
	var hw: float = maxf(0.05, width * 0.5)
	var rcol := Color(col.r, col.g, col.b, clampf(width / 24.0, 0.0, 1.0))
	var lft := _offset_polyline(pts, hw)
	var rgt := _offset_polyline(pts, - hw)
	var up := Vector3(0, 1, 0)
	var y1: float = y + th
	for i in n - 1:
		var la0 := Vector3(lft[i].x, y1, lft[i].y)
		var ra0 := Vector3(rgt[i].x, y1, rgt[i].y)
		var la1 := Vector3(lft[i + 1].x, y1, lft[i + 1].y)
		var ra1 := Vector3(rgt[i + 1].x, y1, rgt[i + 1].y)
		# 顶面
		_st_tri(st, la0, ra0, ra1, up, rcol)
		_st_tri(st, la0, ra1, la1, up, rcol)
		# 两侧立面
		var lb0 := Vector3(la0.x, y, la0.z)
		var rb0 := Vector3(ra0.x, y, ra0.z)
		var lb1 := Vector3(la1.x, y, la1.z)
		var rb1 := Vector3(ra1.x, y, ra1.z)
		var dv: Vector3 = la1 - la0
		if dv.length() > 0.0001:
			var perp: Vector3 = Vector3( - dv.z, 0.0, dv.x).normalized()
			_st_tri(st, la0, lb0, lb1, perp, rcol)
			_st_tri(st, la0, lb1, la1, perp, rcol)
			_st_tri(st, ra0, ra1, rb1, - perp, rcol)
			_st_tri(st, ra0, rb1, rb0, - perp, rcol)
	# 两端封口
	var e0d: Vector3 = Vector3(pts[0].x - pts[1].x, 0, pts[0].y - pts[1].y).normalized()
	var e1d: Vector3 = Vector3(pts[n - 1].x - pts[n - 2].x, 0, pts[n - 1].y - pts[n - 2].y).normalized()
	var c0 := Vector3(pts[0].x, 0, pts[0].y)
	var c1 := Vector3(pts[n - 1].x, 0, pts[n - 1].y)
	_st_quad(st, c0 + Vector3(lft[0].x - pts[0].x, 0, lft[0].y - pts[0].y) + Vector3(0, y1, 0), 
		c0 + Vector3(rgt[0].x - pts[0].x, 0, rgt[0].y - pts[0].y) + Vector3(0, y1, 0), 
		c0 + Vector3(rgt[0].x - pts[0].x, 0, rgt[0].y - pts[0].y) + Vector3(0, y, 0), 
		c0 + Vector3(lft[0].x - pts[0].x, 0, lft[0].y - pts[0].y) + Vector3(0, y, 0), e0d, rcol)
	_st_quad(st, c1 + Vector3(rgt[n - 1].x - pts[n - 1].x, 0, rgt[n - 1].y - pts[n - 1].y) + Vector3(0, y1, 0), 
		c1 + Vector3(lft[n - 1].x - pts[n - 1].x, 0, lft[n - 1].y - pts[n - 1].y) + Vector3(0, y1, 0), 
		c1 + Vector3(lft[n - 1].x - pts[n - 1].x, 0, lft[n - 1].y - pts[n - 1].y) + Vector3(0, y, 0), 
		c1 + Vector3(rgt[n - 1].x - pts[n - 1].x, 0, rgt[n - 1].y - pts[n - 1].y) + Vector3(0, y, 0), e1d, rcol)


func _chunk_polys(parent: Node3D, nm: String, polys: Array, chunk: int = 40, kind: String = "", th: float = 0.05, yb: float = 0.0) -> void :
	if polys.is_empty():
		return
	if kind == "walk" and OS.has_environment("SKIPWALK"):
		return
	var root := Node3D.new()
	root.name = nm
	parent.add_child(root)
	var rmat: Material = _road_mat(kind)
	if OS.has_environment("ROADDBG"):
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color(1, 0, 1) if kind == "asphalt" else Color(0, 1, 1)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat = dm
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	var idx := 0
	for pl in polys:
		var pts: PackedVector2Array = pl[0]
		if pts.size() < 2:
			continue
		var yv: float = yb + float(idx % 5) * 0.0016
		_st_polyline_strip(st, pts, float(pl[1]), yv, pl[2], th)
		n += 1
		if n >= chunk:
			var mi := MeshInstance3D.new()
			mi.name = "%s_%d" % [nm, idx]
			mi.mesh = st.commit()
			mi.material_override = rmat if rmat != null else mat((pl[2] as Color))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 400.0
			var ab2: AABB = mi.mesh.get_aabb()
			mi.custom_aabb = AABB(ab2.position - Vector3(1, 0.5, 1), ab2.size + Vector3(2, 1, 2))
			root.add_child(mi)
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			n = 0
			idx += 1
	if n > 0:
		var mi2 := MeshInstance3D.new()
		mi2.name = "%s_%d" % [nm, idx]
		mi2.mesh = st.commit()
		mi2.material_override = rmat if rmat != null else mat(Color(0.3, 0.3, 0.3))
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.extra_cull_margin = 400.0
		var ab3: AABB = mi2.mesh.get_aabb()
		mi2.custom_aabb = AABB(ab3.position - Vector3(1, 0.5, 1), ab3.size + Vector3(2, 1, 2))
		root.add_child(mi2)


func _chunk_ribbons(parent: Node3D, nm: String, items: Array, chunk: int = 150, kind: String = "", th: float = 0.05) -> void :
	if items.is_empty():
		return
	var root := Node3D.new()
	root.name = nm
	parent.add_child(root)
	if OS.has_environment("DBGOSM"):
		print("RIBBON ", nm, " items=", items.size(), " first=", items[0])

	if kind == "walk" and OS.has_environment("SKIPWALK"):
		return
	var rmat: Material = null
	if kind != "":
		rmat = _road_mat(kind)
		if OS.has_environment("ROADDBG"):
			var dm := StandardMaterial3D.new()
			dm.albedo_color = Color(1, 0, 1) if kind == "asphalt" else Color(0, 1, 1)
			dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat = dm
		print("RIBBONDBG ", nm, " kind=", kind, " items=", items.size(), " mat=", rmat)
	var lvl := 0
	var groups: Dictionary = {}
	for it in items:
		var key: String = (it[3] as Color).to_html()
		if not groups.has(key):
			groups[key] = []
		groups[key].append(it)
	var gi := 0
	for key in groups.keys():
		var arr: Array = groups[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		var idx := 0
		for it in arr:
			var a2: Vector2 = it[0]
			var b2: Vector2 = it[1]
			var w2: float = float(it[2])
			var c2: Color = it[3]
			var y2: float = float(it[4]) + float(lvl % 6) * 0.0022
			if OS.has_environment("BIGSEG2"):
				var sl: float = (b2 - a2).length()
				if (sl > 55.0 or w2 > 11.0) and a2.length() < 600.0 and _bigseg_n < 30:
					_bigseg_n += 1
					print("SEG2 ", nm, " kind=", kind, " len=", sl, " w=", w2, " a=", a2, " b=", b2)
			_st_ribbon(st, Vector3(a2.x, y2, a2.y), Vector3(b2.x, y2, b2.y), w2, y2, c2, th)
			lvl += 1
			n += 1
			if n >= chunk:
				var mi := MeshInstance3D.new()
				mi.name = "%s_%d_%d" % [nm, gi, idx]
				mi.mesh = st.commit()
				mi.material_override = rmat if rmat != null else mat(c2)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.extra_cull_margin = 300.0
				var ab2: AABB = mi.mesh.get_aabb()
				mi.custom_aabb = AABB(ab2.position - Vector3(1, 0.5, 1), ab2.size + Vector3(2, 1, 2))
				root.add_child(mi)
				if OS.has_environment("BIGQ") and ab2.size.x > 90.0 or (OS.has_environment("BIGQ") and ab2.size.z > 90.0):
					print("BIGCHUNK ", nm, " ", kind, " size=", ab2.size)
				if OS.has_environment("DBGOSM") and idx == 0 and gi == 0:
					print("CHUNK vis=", mi.is_visible_in_tree(), " rootvis=", root.visible, " gp=", mi.global_position, " xf=", mi.global_transform.origin, " meshAABB=", mi.mesh.get_aabb(), " top=", mi.get_parent().get_parent().name)
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				n = 0
				idx += 1
		if n > 0:
			if OS.has_environment("DBGOSM"):
				var tst := st.commit()
				print("RIBBON2 ", nm, " faces=", tst.get_faces().size(), " surfs=", tst.get_surface_count(), " arrlen=", tst.surface_get_array_len(0))
				var miT := MeshInstance3D.new()
				miT.mesh = tst
				miT.material_override = rmat if rmat != null else mat((arr[0][3] as Color))
				root.add_child(miT)
				continue
			var mi2 := MeshInstance3D.new()
			mi2.name = "%s_%d_%d" % [nm, gi, idx]
			mi2.mesh = st.commit()
			mi2.material_override = rmat if rmat != null else mat((arr[0][3] as Color))
			mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi2.extra_cull_margin = 300.0
			var ab3: AABB = mi2.mesh.get_aabb()
			mi2.custom_aabb = AABB(ab3.position - Vector3(1, 0.5, 1), ab3.size + Vector3(2, 1, 2))
			root.add_child(mi2)
		gi += 1

func _ribbon_xf(a2: Vector2, b2: Vector2, width: float, y: float, extra: float = 0.4) -> Transform3D:
	var d := b2 - a2
	var ln: float = d.length()
	if ln < 0.01:
		return Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	var ang: float = atan2(d.x, d.y)
	var hgt: float = 0.9 if OS.has_environment("ROADTALL") else 0.03
	var basis := Basis(Vector3.UP, ang).scaled(Vector3(width, hgt, ln + extra))
	var yy: float = y + (0.45 if OS.has_environment("ROADTALL") else 0.0)
	return Transform3D(basis, Vector3((a2.x + b2.x) * 0.5, yy, (a2.y + b2.y) * 0.5))


func _mm_xf(parent: Node3D, nm: String, xfs: Array, cols: Array, y_off: float = 0.0, mat_override: Material = null) -> void :
	if xfs.is_empty():
		return
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	var m: Material = mat_override
	if m == null:
		var sm2 := StandardMaterial3D.new()
		sm2.vertex_color_use_as_albedo = true
		sm2.albedo_color = Color(1, 1, 1)
		sm2.roughness = 0.95
		m = sm2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = xfs.size()
	for i in range(xfs.size()):
		var xf: Transform3D = xfs[i]
		xf.origin.y += y_off
		mm.set_instance_transform(i, xf)
		if i < cols.size():
			mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-4000, -20, -4000), Vector3(8000, 60, 8000))
	parent.add_child(mi)


func _st_ribbon(st: SurfaceTool, p1: Vector3, p2: Vector3, width: float, y: float, col: Color, th: float = 0.05) -> void :
	# 防脏数据：坐标越界/非数的段直接丢，否则会拉出细长的飘片
	if not (is_finite(p1.x) and is_finite(p1.z) and is_finite(p2.x) and is_finite(p2.z)):
		return
	if absf(p1.x) > 4200.0 or absf(p1.z) > 4200.0 or absf(p2.x) > 4200.0 or absf(p2.z) > 4200.0:
		return
	if not (is_finite(width)) or width <= 0.0 or width > 40.0:
		return
	var seg := Vector2(p2.x - p1.x, p2.z - p1.z)
	if seg.length() < 0.0005:
		return
	var d2: Vector2 = seg.normalized()
	var perp := Vector2( - d2.y, d2.x)
	var hw: float = max(0.05, width * 0.5)
	var ln: float = seg.length()
	var y0: float = y
	var y1: float = y + th

	var ta := Vector3(p1.x + perp.x * hw, y1, p1.z + perp.y * hw)
	var tb := Vector3(p2.x + perp.x * hw, y1, p2.z + perp.y * hw)
	var tc := Vector3(p2.x - perp.x * hw, y1, p2.z - perp.y * hw)
	var td := Vector3(p1.x - perp.x * hw, y1, p1.z - perp.y * hw)

	var ba := Vector3(ta.x, y0, ta.z)
	var bb := Vector3(tb.x, y0, tb.z)
	var bc := Vector3(tc.x, y0, tc.z)
	var bd := Vector3(td.x, y0, td.z)

	var rcol := Color(col.r, col.g, col.b, clampf(width / 24.0, 0.0, 1.0))
	var up := Vector3(0, 1, 0)
	# 顶面带 UV：x = 带符号的横向米数，y = 沿路米数
	_st_tri_uv(st, ta, tc, tb, up, rcol, Vector2(hw, 0.0), Vector2( - hw, ln), Vector2(hw, ln))
	_st_tri_uv(st, ta, td, tc, up, rcol, Vector2(hw, 0.0), Vector2( - hw, 0.0), Vector2( - hw, ln))

	var n1 := Vector3(perp.x, 0, perp.y)
	var n2 := Vector3(d2.x, 0, d2.y)
	_st_tri(st, ta, bb, ba, n1, rcol)
	_st_tri(st, ta, tb, bb, n1, rcol)
	_st_tri(st, tc, bd, bc, - n1, rcol)
	_st_tri(st, tc, td, bd, - n1, rcol)
	_st_tri(st, tb, bc, bb, n2, rcol)
	_st_tri(st, tb, tc, bc, n2, rcol)
	_st_tri(st, td, ba, bd, - n2, rcol)
	_st_tri(st, td, ta, ba, - n2, rcol)


func _st_box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void :
	var hx := s.x * 0.5
	var hy := s.y * 0.5
	var hz := s.z * 0.5
	var c0 := Vector3(c.x - hx, c.y - hy, c.z - hz)
	var c1 := Vector3(c.x + hx, c.y - hy, c.z - hz)
	var c2 := Vector3(c.x + hx, c.y + hy, c.z - hz)
	var c3 := Vector3(c.x - hx, c.y + hy, c.z - hz)
	var c4 := Vector3(c.x - hx, c.y - hy, c.z + hz)
	var c5 := Vector3(c.x + hx, c.y - hy, c.z + hz)
	var c6 := Vector3(c.x + hx, c.y + hy, c.z + hz)
	var c7 := Vector3(c.x - hx, c.y + hy, c.z + hz)
	_st_tri(st, c1, c5, c6, Vector3(1, 0, 0), col)
	_st_tri(st, c1, c6, c2, Vector3(1, 0, 0), col)
	_st_tri(st, c4, c0, c3, Vector3(-1, 0, 0), col)
	_st_tri(st, c4, c3, c7, Vector3(-1, 0, 0), col)
	_st_tri(st, c3, c2, c6, Vector3(0, 1, 0), col)
	_st_tri(st, c3, c6, c7, Vector3(0, 1, 0), col)
	_st_tri(st, c4, c5, c1, Vector3(0, -1, 0), col)
	_st_tri(st, c4, c1, c0, Vector3(0, -1, 0), col)
	_st_tri(st, c4, c7, c6, Vector3(0, 0, 1), col)
	_st_tri(st, c4, c6, c5, Vector3(0, 0, 1), col)
	_st_tri(st, c0, c1, c2, Vector3(0, 0, -1), col)
	_st_tri(st, c0, c2, c3, Vector3(0, 0, -1), col)


func _strip_thin_quads(mi: MeshInstance3D) -> int:
	# 门窗/道具层里偶尔会生成"极细极长"的退化三角面，冬天在雪地上就是一道道黑杠，
	# 这里按"最长边 > 5m 且长宽比 > 7"把它们剔掉（正常门窗最长的边也就 3 米左右）
	if mi == null or mi.mesh == null or not (mi.mesh is ArrayMesh):
		return 0
	var am := mi.mesh as ArrayMesh
	if am.get_surface_count() != 1:
		return 0
	var arr: Array = am.surface_get_arrays(0)
	if arr.size() < 2:
		return 0
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ixr: Variant = arr[Mesh.ARRAY_INDEX]
	if ixr == null:
		return 0
	var ix: PackedInt32Array = ixr as PackedInt32Array
	var keep: Array = []
	var drop := 0
	for t in range(ix.size() / 3):
		var a: Vector3 = vs[ix[t * 3]]
		var b: Vector3 = vs[ix[t * 3 + 1]]
		var c: Vector3 = vs[ix[t * 3 + 2]]
		var e0: float = a.distance_to(b)
		var e1: float = b.distance_to(c)
		var e2: float = c.distance_to(a)
		var lmax: float = maxf(maxf(e0, e1), e2)
		var h2: Vector2 = Vector2(a.x - c.x, a.z - c.z)
		var ar: float = absf((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)) * 0.5
		if lmax > 5.0 and ar > 0.0 and ar < lmax * lmax * 0.045 and (lmax / maxf(0.01, ar / maxf(lmax, 0.01))) > 4.0:
			drop += 1
			continue
		keep.append(ix[t * 3])
		keep.append(ix[t * 3 + 1])
		keep.append(ix[t * 3 + 2])
	if drop <= 0:
		return 0
	var na: Array = arr.duplicate(true)
	na[Mesh.ARRAY_INDEX] = PackedInt32Array(keep)
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
	mi.mesh = nm
	return drop


func _strip_long_thin(mi: MeshInstance3D, min_len: float, ratio: float) -> int:
	# 兜底清理：楼体网格里"又长又薄"的三角面（法线朝下就会渲染成贴在雪地上的黑杠）
	if mi == null or mi.mesh == null or not (mi.mesh is ArrayMesh):
		return 0
	var am := mi.mesh as ArrayMesh
	if am.get_surface_count() != 1:
		return 0
	var arr: Array = am.surface_get_arrays(0)
	if arr.size() < 2:
		return 0
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ixr: Variant = arr[Mesh.ARRAY_INDEX]
	if ixr == null:
		return 0
	var ix: PackedInt32Array = ixr as PackedInt32Array
	var keep: Array = []
	var drop := 0
	for t in range(ix.size() / 3):
		var a: Vector3 = vs[ix[t * 3]]
		var b: Vector3 = vs[ix[t * 3 + 1]]
		var c: Vector3 = vs[ix[t * 3 + 2]]
		var lmax: float = maxf(maxf(a.distance_to(b), b.distance_to(c)), c.distance_to(a))
		var ar: float = (b - a).cross(c - a).length() * 0.5
		if lmax > min_len and ar < lmax * lmax * ratio:
			drop += 1
			continue
		keep.append(ix[t * 3])
		keep.append(ix[t * 3 + 1])
		keep.append(ix[t * 3 + 2])
	if drop <= 0:
		return 0
	var na: Array = arr.duplicate(true)
	na[Mesh.ARRAY_INDEX] = PackedInt32Array(keep)
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
	mi.mesh = nm
	return drop


func _extrude_building(poly: Array, height: float, wall_col: Color, roof_col: Color, detail_col: Color, parent: Node3D, seedv: int, kind: String = "") -> Node3D:
	if OS.has_environment("DBGROOF"):
		roof_col = Color(1.0, 0.08, 0.08)
		detail_col = Color(0.0, 1.0, 0.2)
	elif SNOW_LOOK:
		# 冬季航拍：屋顶积雪提亮、墙体压灰，整体接近《无感染区》的灰白城市
		roof_col = roof_col.lerp(Color(0.89, 0.90, 0.92), 0.72)
		wall_col = wall_col.lerp(Color(0.70, 0.72, 0.75), 0.45)
		detail_col = detail_col.lerp(Color(0.76, 0.78, 0.80), 0.42)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stw := SurfaceTool.new()
	stw.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tris: Array = []
	var gidx: PackedInt32Array = Geometry2D.triangulate_polygon(PackedVector2Array(poly))
	if gidx.size() >= 3:
		for k in range(0, gidx.size() - 2, 3):
			tris.append([gidx[k], gidx[k + 1], gidx[k + 2]])
	if tris.is_empty():
		tris = _ear_triangulate(poly)

	var roof_a := 0.0
	for t in tris:
		var pv0: Vector2 = poly[t[0]]
		var pv1: Vector2 = poly[t[1]]
		var pv2: Vector2 = poly[t[2]]
		roof_a += absf((pv1.x - pv0.x) * (pv2.y - pv0.y) - (pv1.y - pv0.y) * (pv2.x - pv0.x)) * 0.5
	var poly_a := 0.0
	for qi in poly.size():
		var q0: Vector2 = poly[qi]
		var q1: Vector2 = poly[(qi + 1) % poly.size()]
		poly_a += q0.x * q1.y - q1.x * q0.y
	poly_a = absf(poly_a) * 0.5
	if roof_a < poly_a * 0.82:
		var fix_idx: PackedInt32Array = Geometry2D.triangulate_polygon(PackedVector2Array(poly))
		if fix_idx.size() >= 3:
			tris = []
			for k in range(0, fix_idx.size() - 2, 3):
				tris.append([fix_idx[k], fix_idx[k + 1], fix_idx[k + 2]])
		else:

			var bmin := Vector2(1000000000.0, 1000000000.0)
			var bmax := Vector2(-1000000000.0, -1000000000.0)
			for q2 in poly:
				bmin = Vector2(min(bmin.x, q2.x), min(bmin.y, q2.y))
				bmax = Vector2(max(bmax.x, q2.x), max(bmax.y, q2.y))
			var y2: float = height - 0.07
			_st_tri(st, Vector3(bmin.x, y2, bmin.y), Vector3(bmax.x, y2, bmin.y), Vector3(bmax.x, y2, bmax.y), Vector3(0, 1, 0), roof_col)
			_st_tri(st, Vector3(bmin.x, y2, bmin.y), Vector3(bmax.x, y2, bmax.y), Vector3(bmin.x, y2, bmax.y), Vector3(0, 1, 0), roof_col)
	for t in tris:
		for idx in t:
			var p: Vector2 = poly[idx]
			st.set_normal(Vector3(0, 1, 0))
			st.set_color(roof_col)
			st.add_vertex(Vector3(p.x, height, p.y))
	var n := poly.size()
	for i in n:
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		var edge: Vector2 = p2 - p1
		var out2: Vector2 = Vector2(edge.y, - edge.x)
		if out2.length() < 0.0001:
			continue
		out2 = out2.normalized()
		var mid: Vector2 = (p1 + p2) * 0.5
		if out2.dot(mid) < 0.0:
			out2 = - out2
		var n3 := Vector3(out2.x, 0, out2.y)
		var v1 := Vector3(p1.x, 0, p1.y)
		var v2 := Vector3(p2.x, 0, p2.y)
		var v3 := Vector3(p2.x, height, p2.y)
		var v4 := Vector3(p1.x, height, p1.y)
		_st_tri(st, v1, v2, v3, n3, wall_col)
		_st_tri(st, v1, v3, v4, n3, wall_col)

	var lrng := RandomNumberGenerator.new()
	lrng.seed = seedv
	var rad_est := 0.0
	for q in poly:
		rad_est = max(rad_est, q.length())
	# 屋顶杂项：楼梯间、水箱、风机、通风管、天窗——从俯视看，屋顶占的画面最大，光板最显假
	var bmin2 := Vector2(1e9, 1e9)
	var bmax2 := Vector2( - 1e9, - 1e9)
	for q3 in poly:
		bmin2 = Vector2(minf(bmin2.x, q3.x), minf(bmin2.y, q3.y))
		bmax2 = Vector2(maxf(bmax2.x, q3.x), maxf(bmax2.y, q3.y))
	var roof_n: int = clampi(int((bmax2.x - bmin2.x) * (bmax2.y - bmin2.y) / 46.0), 1, 10)
	var placed := 0
	var tries := 0
	while placed < roof_n and tries < roof_n * 14:
		tries += 1
		var rx: float = lrng.randf_range(bmin2.x + 0.9, bmax2.x - 0.9)
		var rz: float = lrng.randf_range(bmin2.y + 0.9, bmax2.y - 0.9)
		if not Geometry2D.is_point_in_polygon(Vector2(rx, rz), PackedVector2Array(poly)):
			continue
		placed += 1
		var rl: float = lrng.randf()
		if rl < 0.30:
			# 水箱/水塔
			var ts2: float = lrng.randf_range(0.9, 1.6)
			_st_box(st, Vector3(rx, height + ts2 * 0.55, rz), Vector3(ts2, ts2 * 1.1, ts2), detail_col)
			_st_box(st, Vector3(rx, height + ts2 * 1.12 + 0.07, rz), Vector3(ts2 * 0.6, 0.14, ts2 * 0.6), detail_col)
		elif rl < 0.58:
			# 空调机组/风机
			_st_box(st, Vector3(rx, height + 0.29, rz), Vector3(lrng.randf_range(0.9, 1.7), 0.58, lrng.randf_range(0.7, 1.3)), detail_col)
		elif rl < 0.82:
			# 通风管
			_st_box(st, Vector3(rx, height + 0.52, rz), Vector3(0.26, 1.04, 0.26), detail_col)
			_st_box(st, Vector3(rx, height + 1.08, rz), Vector3(0.52, 0.12, 0.52), detail_col)
		else:
			# 天窗/检修口
			_st_box(st, Vector3(rx, height + 0.13, rz), Vector3(lrng.randf_range(1.0, 1.7), 0.26, lrng.randf_range(0.7, 1.2)), detail_col)

	var para_h := 0.45
	var pw := 0.4
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var e2: Vector2 = b - a
		if e2.length() < 0.01:
			continue
		var d2: Vector2 = e2.normalized()
		var outv: Vector2 = Vector2(d2.y, - d2.x)
		if outv.dot((a + b) * 0.5) < 0.0:
			outv = - outv
		var in2: Vector2 = - outv
		var bo1 := Vector3(a.x, height, a.y)
		var bo2 := Vector3(b.x, height, b.y)
		var to1 := Vector3(a.x, height + para_h, a.y)
		var to2 := Vector3(b.x, height + para_h, b.y)
		var ai := a + in2 * pw
		var bi2 := b + in2 * pw
		var ti1 := Vector3(ai.x, height + para_h, ai.y)
		var ti2 := Vector3(bi2.x, height + para_h, bi2.y)
		var bi1 := Vector3(ai.x, height, ai.y)
		var bi2v := Vector3(bi2.x, height, bi2.y)

		_st_quad(st, bo1, bo2, to2, to1, Vector3(outv.x, 0, outv.y), wall_col)

		_st_quad(st, to1, to2, ti2, ti1, Vector3(0, 1, 0), detail_col)

		_st_quad(st, bi1, bi2v, ti2, ti1, Vector3(in2.x, 0, in2.y), detail_col)

	var wq: int = 0
	wq += _add_windows(stw, poly, height, kind, lrng, detail_col)
	wq += _add_storefront(stw, poly, height, kind, lrng, detail_col)
	wq += _add_doors(stw, poly, height, lrng, detail_col)
	wq += _add_props(stw, poly, height, kind, lrng, detail_col)
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _bld_mat_variant(seedv + height * 7.0, kind)
	# 楼体不再投太阳硬阴影（原来斜射时会在雪地上拉出一条条细长黑杠），
	# 接地感交给贴地接触阴影（ContactAO）来兜，航拍反而更像《无感染区》
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if wq > 0:
		stw.index()
		var wmi := MeshInstance3D.new()
		wmi.name = "Win"
		wmi.mesh = stw.commit()
		if OS.has_environment("WINDBG"):
			var dmw := StandardMaterial3D.new()
			dmw.albedo_color = Color(1, 0, 1)
			dmw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dmw.cull_mode = BaseMaterial3D.CULL_DISABLED
			wmi.material_override = dmw
			if _blddbg_n < 4:
				_blddbg_n += 1
				print("WDBG n=", wq, " verts=", wmi.mesh.surface_get_array_len(0), " aabb=", wmi.mesh.get_aabb())
		else:
			wmi.material_override = _bld_win_mat()
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var thin_drop := _strip_thin_quads(wmi)
		if thin_drop > 0:
			_win_thin_drop += thin_drop
		mi.add_child(wmi)
	return mi


func _st_window(st: SurfaceTool, center: Vector3, d: Vector3, n3: Vector3, hw: float, hh: float, frame_col: Color, glass_col: Color) -> void :
	var fhw: float = hw + 0.13
	var fhh: float = hh + 0.13
	# 窗框：alpha=0 标记哑光框；玻璃：alpha=1 标记玻璃（着色器按 alpha 分流）
	var fc: Vector3 = center
	var fcol := Color(frame_col.r * 0.9, frame_col.g * 0.9, frame_col.b * 0.9, 0.0)
	_st_quad(st, 
		fc - d * fhw + Vector3(0, - fhh, 0), 
		fc + d * fhw + Vector3(0, - fhh, 0), 
		fc + d * fhw + Vector3(0, fhh, 0), 
		fc - d * fhw + Vector3(0, fhh, 0), 
		n3, fcol)
	var gc: Vector3 = center + n3 * 0.03
	var gcol := Color(glass_col.r, glass_col.g, glass_col.b, 1.0)
	_st_quad(st, 
		gc - d * hw + Vector3(0, - hh, 0), 
		gc + d * hw + Vector3(0, - hh, 0), 
		gc + d * hw + Vector3(0, hh, 0), 
		gc - d * hw + Vector3(0, hh, 0), 
		n3, gcol)


func _add_windows(st: SurfaceTool, poly: Array, height: float, kind: String, lrng: RandomNumberGenerator, frame_col: Color) -> int :
	const FLOOR_H := 3.2
	const WIN_H := 1.15
	const WIN_W := 0.78
	const SPACING := 2.95
	const MARGIN := 1.5
	var is_wh: bool = kind == "scrap"
	var wcnt := 0
	var n: int = poly.size()
	# 每栋楼自己的窗节奏：间距/尺寸/封窗比例各不相同，别整条街一个模子
	var sp_mul: float = lrng.randf_range(0.80, 1.28)
	var w_mul: float = lrng.randf_range(0.82, 1.18)
	var h_mul: float = lrng.randf_range(0.92, 1.10)
	var board_p: float = lrng.randf_range(0.05, 0.34)
	for i in n:
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		var edgev: Vector2 = p2 - p1
		var elen: float = edgev.length()
		if elen < 2.4:
			continue
		var d3: Vector3 = Vector3(edgev.x, 0.0, edgev.y).normalized()
		var outv: Vector2 = Vector2(edgev.y, - edgev.x).normalized()
		if outv.dot((p1 + p2) * 0.5) < 0.0:
			outv = - outv
		var n3: Vector3 = Vector3(outv.x, 0.0, outv.y)
		var y: float = height - 1.7 if is_wh else 3.5
		while y < height - 0.9:
			var t: float = MARGIN
			var spc: float = SPACING * sp_mul
			while t < elen - MARGIN:
				var base2: Vector2 = p1 + outv * 0.0 + (p2 - p1).normalized() * t
				var center: Vector3 = Vector3(base2.x, y, base2.y) + n3 * 0.03
				var lit: bool = lrng.randf() < 0.012
				var glass: Color
				var ww: float = 0.7 if is_wh else WIN_W
				var wh: float = 0.62 if is_wh else WIN_H
				if lrng.randf() < board_p:
					# 钉死的窗/封窗板：金属板封着，看着废弃
					glass = Color(frame_col.r * 1.28 + 0.10, frame_col.g * 1.26 + 0.09, frame_col.b * 1.22 + 0.08, 0.7)
				elif lrng.randf() < 0.15:
					# 玻璃掉了/黑窟窿
					glass = Color(0.02, 0.022, 0.025)
				else:
					glass = Color(0.72, 0.6, 0.4) if lit else Color(0.10, 0.13, 0.17)
				ww *= w_mul
				wh *= h_mul
				if glass.a > 0.5:
					wh *= 0.92
				_st_window(st, center, d3, n3, ww, wh, frame_col, glass)
				wcnt += 1
				t += spc
			if is_wh:
				break
			y += FLOOR_H * h_mul
	return wcnt



func _add_doors(stw: SurfaceTool, poly: Array, height: float, lrng: RandomNumberGenerator, frame_col: Color) -> int :
	var n: int = poly.size()
	var best: int = -1
	var best_len := 0.0
	for i in n:
		var l: float = (poly[(i + 1) % n] as Vector2).distance_to(poly[i])
		if l > best_len:
			best_len = l
			best = i
	if best < 0 or best_len < 4.0:
		return 0
	var dcnt := 0
	var used: Array = [best]
	if best_len > 14.0 and lrng.randf() < 0.55:
		used.append((best + 1) % n)
	for ei in used:
		var p1: Vector2 = poly[ei]
		var p2: Vector2 = poly[(ei + 1) % n]
		var ev: Vector2 = p2 - p1
		if ev.length() < 3.0:
			continue
		var d2: Vector2 = ev.normalized()
		var outv: Vector2 = Vector2(ev.y, - ev.x).normalized()
		if outv.dot((p1 + p2) * 0.5) < 0.0:
			outv = - outv
		var n3 := Vector3(outv.x, 0.0, outv.y)
		var d3 := Vector3(d2.x, 0.0, d2.y)
		var t: float = clampf(ev.length() * lrng.randf_range(0.3, 0.7), 1.2, max(1.2, ev.length() - 1.2))
		var base2: Vector2 = p1 + d2 * t + outv * 0.06
		var c0: Vector3 = Vector3(base2.x, 0.0, base2.y)
		var hw := 0.62
		var dh := 2.25
		var dcol := Color(frame_col.r, frame_col.g, frame_col.b, 0.5)
		_st_quad(stw, 
			c0 - d3 * hw, c0 + d3 * hw, c0 + d3 * hw + Vector3(0, dh, 0), c0 - d3 * hw + Vector3(0, dh, 0), 
			n3, dcol)
		# 门框外沿
		var fw2 := hw + 0.1
		var fcol2 := Color(frame_col.r * 1.15, frame_col.g * 1.15, frame_col.b * 1.15, 0.0)
		_st_quad(stw, 
			c0 - d3 * fw2 + Vector3(0, dh, 0), c0 + d3 * fw2 + Vector3(0, dh, 0), 
			c0 + d3 * fw2 + Vector3(0, dh + 0.16, 0), c0 - d3 * fw2 + Vector3(0, dh + 0.16, 0), 
			n3, fcol2)
		dcnt += 1
	return dcnt


func _add_storefront(stw: SurfaceTool, poly: Array, height: float, kind: String, lrng: RandomNumberGenerator, frame_col: Color) -> int :
	# 底层门脸：卷帘门 / 玻璃店面 / 封死的板 —— 让街面有门窗、有层次
	if height < 3.6:
		return 0
	var cnt := 0
	var n: int = poly.size()
	const BAY := 3.3
	var is_ind: bool = kind == "scrap" or kind == "industrial"
	for i in n:
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		var ev: Vector2 = p2 - p1
		var elen: float = ev.length()
		if elen < 3.4:
			continue
		var d2: Vector2 = ev.normalized()
		var outv: Vector2 = Vector2(ev.y, - ev.x).normalized()
		if outv.dot((p1 + p2) * 0.5) < 0.0:
			outv = - outv
		var n3 := Vector3(outv.x, 0.0, outv.y)
		var d3 := Vector3(d2.x, 0.0, d2.y)
		var t: float = 0.7
		while t + 2.4 < elen - 0.6:
			var base2: Vector2 = p1 + d2 * (t + 1.25) + outv * 0.045
			var c0 := Vector3(base2.x, 0.0, base2.y)
			var roll: float = lrng.randf()
			var h0 := 0.05
			var h1 := 2.6
			var acol: Color
			if is_ind:
				if roll < 0.62:
					acol = Color(frame_col.r * 1.35 + 0.13, frame_col.g * 1.35 + 0.13, frame_col.b * 1.30 + 0.12, 0.7)
				elif roll < 0.80:
					acol = Color(frame_col.r * 0.55, frame_col.g * 0.55, frame_col.b * 0.55, 0.0)
				else:
					acol = Color(frame_col.r * 0.72, frame_col.g * 0.72, frame_col.b * 0.70, 0.0)
			else:
				if roll < 0.42:
					acol = Color(frame_col.r * 1.5 + 0.17, frame_col.g * 1.5 + 0.16, frame_col.b * 1.45 + 0.14, 0.7)
					h1 = 2.55
				elif roll < 0.70:
					acol = Color(0.10, 0.13, 0.17, 1.0)
					h0 = 0.28
					h1 = 2.62
				elif roll < 0.86:
					acol = Color(frame_col.r * 1.35, frame_col.g * 1.34, frame_col.b * 1.30, 0.0)
					h0 = 0.0
					h1 = 2.7
				else:
					acol = Color(frame_col.r * 0.5, frame_col.g * 0.5, frame_col.b * 0.5, 0.5)
					h0 = 0.0
					h1 = 2.3
			var hw := 1.25
			_st_quad(stw,
				c0 - d3 * hw + Vector3(0, h0, 0), c0 + d3 * hw + Vector3(0, h0, 0),
				c0 + d3 * hw + Vector3(0, h1, 0), c0 - d3 * hw + Vector3(0, h1, 0),
				n3, acol)
			# 门楣/过梁
			var lcol := Color(frame_col.r * 1.18, frame_col.g * 1.18, frame_col.b * 1.16, 0.0)
			_st_quad(stw,
				c0 - d3 * (hw + 0.12) + Vector3(0, h1, 0), c0 + d3 * (hw + 0.12) + Vector3(0, h1, 0),
				c0 + d3 * (hw + 0.12) + Vector3(0, h1 + 0.28, 0), c0 - d3 * (hw + 0.12) + Vector3(0, h1 + 0.28, 0),
				n3, lcol)
			# 两侧竖框
			for sx in [-1.0, 1.0]:
				var x3: Vector3 = c0 + d3 * (hw * sx)
				_st_quad(stw,
					x3 - d3 * 0.07 * sx + Vector3(0, 0, 0), x3 + d3 * 0.09 * sx + Vector3(0, 0, 0),
					x3 + d3 * 0.09 * sx + Vector3(0, h1 + 0.28, 0), x3 - d3 * 0.07 * sx + Vector3(0, h1 + 0.28, 0),
					n3, lcol)
			cnt += 1
			t += BAY
	return cnt


func _add_props(stw: SurfaceTool, poly: Array, height: float, kind: String, lrng: RandomNumberGenerator, frame_col: Color) -> int :
	var pcnt := 0
	var ac_col := Color(0.34, 0.35, 0.33, 0.0)
	var pipe_col := Color(0.2, 0.18, 0.16, 0.0)
	var n: int = poly.size()
	var is_ind: bool = kind == "scrap" or kind == "industrial"
	# 外机：沿檐口下一层随机挂几台
	for i in n:
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		var ev: Vector2 = p2 - p1
		if ev.length() < 3.0:
			continue
		var d2: Vector2 = ev.normalized()
		var outv: Vector2 = Vector2(ev.y, - ev.x).normalized()
		if outv.dot((p1 + p2) * 0.5) < 0.0:
			outv = - outv
		var n3 := Vector3(outv.x, 0.0, outv.y)
		var y: float = 2.0
		while y < height - 2.0:
			var t: float = lrng.randf_range(0.8, max(0.9, ev.length() - 0.9))
			if lrng.randf() < 0.22:
				var base2: Vector2 = p1 + d2 * t + outv * 0.26
				var c := Vector3(base2.x, y + 0.25, base2.y)
				_st_box(stw, c, Vector3(0.72, 0.52, 0.34), ac_col)
				pcnt += 1
			y += 3.0
	# 落水管：靠角
	if lrng.randf() < 0.7:
		var ci: int = lrng.randi() % n
		var cp: Vector2 = poly[ci]
		var out2 := Vector2(0, 0)
		var mid3 := Vector2(0, 0)
		for k in n:
			mid3 += poly[k]
		mid3 /= float(n)
		out2 = (cp - mid3).normalized()
		var bp: Vector2 = cp + out2 * 0.11
		_st_box(stw, Vector3(bp.x, height * 0.5, bp.y), Vector3(0.15, height, 0.15), pipe_col)
		pcnt += 1
	if is_ind and height > 5.0:
		# 工业楼外挂风管
		for i in n:
			if lrng.randf() > 0.4:
				continue
			var p1: Vector2 = poly[i]
			var p2: Vector2 = poly[(i + 1) % n]
			var ev: Vector2 = p2 - p1
			if ev.length() < 4.0:
				continue
			var d2: Vector2 = ev.normalized()
			var outv: Vector2 = Vector2(ev.y, - ev.x).normalized()
			if outv.dot((p1 + p2) * 0.5) < 0.0:
				outv = - outv
			var bp: Vector2 = p1 + d2 * (ev.length() * 0.5) + outv * 0.18
			_st_box(stw, Vector3(bp.x, height * 0.62, bp.y), Vector3(0.5, 0.5, max(1.2, ev.length() * 0.6)), pipe_col)
			pcnt += 1
			break
	return pcnt


func _ground_clear(p: Vector3, placed: Array, pad: float) -> bool:
	for b in buildings:
		var d: float = Vector2(p.x - b["pos"].x, p.z - b["pos"].z).length()
		if d < float(b["rad"]) + pad:
			return false
	for wz in water_zones:
		if Vector2(p.x - wz["c"].x, p.z - wz["c"].y).length() < float(wz["r"]) + pad:
			return false
	for q in placed:
		if Vector2(p.x - q.x, p.z - q.z).length() < 4.2:
			return false
	return true


func _combine_static(root: Node3D) -> Node3D:

	var groups: Dictionary = {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var m: Material = mi.material_override
		if m == null:
			m = mi.mesh.surface_get_material(0)
		if not groups.has(m):
			groups[m] = []
		groups[m].append(mi)
	var out := Node3D.new()
	out.name = root.name
	out.transform = root.transform
	for m in groups:

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var acc := 0
		for mi in groups[m]:
			var cnt := 36
			if mi.mesh is ArrayMesh:
				var aa: Array = mi.mesh.surface_get_arrays(0)
				if aa.size() > 0 and aa[Mesh.ARRAY_VERTEX] != null:
					cnt = (aa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if acc + cnt > 50000 and acc > 0:
				st.set_material(m)
				var nmi0 := MeshInstance3D.new()
				nmi0.mesh = st.commit()
				nmi0.material_override = m
				out.add_child(nmi0)
				st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				acc = 0
			st.append_from(mi.mesh, 0, _xform_to(mi, root))
			acc += cnt
		if acc > 0:
			st.set_material(m)
			var nmi := MeshInstance3D.new()
			nmi.mesh = st.commit()
			nmi.material_override = m
			out.add_child(nmi)
			if OS.has_environment("RDBG"):
				print("CHUNK verts=", acc)
	return out


func _xform_to(mi: Node3D, root: Node3D) -> Transform3D:

	var x: Transform3D = mi.transform
	var n: Node = mi.get_parent()
	while n != null and n != root:
		if n is Node3D:
			x = (n as Node3D).transform * x
		n = n.get_parent()
	return x


func _scatter_ground_props(parent: Node3D, seedv := 20261119) -> void :
	if OS.has_environment("SKIPPROPS"):
		return
	prop_root = Node3D.new()
	prop_root.name = "GroundProps"
	parent.add_child(prop_root)
	if OS.has_environment("NOPROPS"):
		return
	var prng := RandomNumberGenerator.new()
	prng.seed = seedv
	var placed: Array = []
	var target := 340
	var attempts := 0
	var made := 0
	while made < target and attempts < target * 14:
		attempts += 1
		if attempts % 260 == 0:
			await get_tree().process_frame
		var ang: float = prng.randf() * TAU
		var rad: float = sqrt(prng.randf()) * 400.0
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if not _ground_clear(p, placed, 1.6):
			continue
		var roll: float = prng.randf()
		var kind2: String
		if roll < 0.14:
			kind2 = "tree"
		elif roll < 0.22:
			kind2 = "bush"
		elif roll < 0.3:
			kind2 = "lamp"
		elif roll < 0.5:
			kind2 = "wreck"
		elif roll < 0.6:
			kind2 = "burnt"
		elif roll < 0.66:
			kind2 = "dumpster"
		elif roll < 0.72:
			kind2 = "barricade"
		elif roll < 0.77:
			kind2 = "spike"
		elif roll < 0.83:
			kind2 = "barrel"
		elif roll < 0.89:
			kind2 = "tires"
		elif roll < 0.94:
			kind2 = "trash"
		elif roll < 0.97:
			kind2 = "crate"
		elif roll < 0.985:
			kind2 = "bench"
		else:
			kind2 = "bollard"
		_spawn_ground_prop(kind2, p, prng)
		placed.append(p)
		made += 1

	var combined := _combine_static(prop_root)
	var old_prop: Node = prop_root
	parent.add_child(combined)
	prop_root = combined
	old_prop.queue_free()



func _pick_vehicle_type(rr: RandomNumberGenerator) -> String:
	var roll: float = rr.randf()
	var acc := 0.0
	for k in VEH_TYPES:
		acc += float(VEH_TYPES[k]["w"])
		if roll <= acc:
			return str(k)
	return "pickup"



func _scatter_road_vehicles(seedv: int) -> void :
	var rr := RandomNumberGenerator.new()
	rr.seed = seedv
	var placed: Array = []
	var target := 26
	var attempts := 0
	var made := 0
	while made < target and attempts < target * 16:
		attempts += 1
		if attempts % 260 == 0:
			await get_tree().process_frame
		var ang: float = rr.randf() * TAU
		var rad: float = sqrt(rr.randf()) * 385.0
		var p := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		if not _ground_clear(p, placed, 1.2):
			continue
		var far := true
		for q in placed:
			if Vector2(p.x - q.x, p.z - q.z).length() < 11.0:
				far = false
				break
		if not far:
			continue
		var t: String = _pick_vehicle_type(rr)
		_spawn_vehicle(p, t)
		vehicles.back()["node"].rotation.y = rr.randf() * TAU
		placed.append(p)
		made += 1
	print("ROADVEH made=", made, " attempts=", attempts)


func _spawn_ground_prop(kind: String, p: Vector3, prng: RandomNumberGenerator) -> void :
	match kind:
		"tree":
			_prop_tree(p, prng)
		"bush":
			_prop_bush(p, prng)
		"lamp":
			_prop_lamp(p, prng)
		"wreck":
			_prop_wreck(p, prng)
		"burnt":
			_prop_burnt(p, prng)
		"dumpster":
			_prop_dumpster(p, prng)
		"bench":
			_prop_bench(p, prng)
		"crate":
			_prop_crate(p, prng)
		"barricade":
			_prop_barricade(p, prng)
		"spike":
			_prop_spike(p, prng)
		"barrel":
			_prop_barrel(p, prng)
		"tires":
			_prop_tires(p, prng)
		"trash":
			_prop_trash(p, prng)
		"bollard":
			_prop_bollard(p, prng)


func _prop_tree(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	var trunk_h: float = prng.randf_range(1.4, 2.2)
	cyl(h, 0.18, trunk_h, Vector3(0, trunk_h * 0.5, 0), Color(0.34, 0.25, 0.17))
	var green := Color(0.18, prng.randf_range(0.22, 0.34), 0.16)
	var s1: float = prng.randf_range(1.4, 2.0)
	box(h, Vector3(s1, s1, s1), Vector3(0, trunk_h + 0.5, 0), green)
	var s2: float = s1 * 0.72
	box(h, Vector3(s2, s2, s2), Vector3(0, trunk_h + 1.25, 0), green.lightened(0.08))


func _prop_bush(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	var green := Color(0.16, prng.randf_range(0.2, 0.3), 0.15)
	var s: float = prng.randf_range(0.9, 1.3)
	box(h, Vector3(s, s * 0.8, s), Vector3(0, s * 0.4, 0), green)
	box(h, Vector3(s * 0.7, s * 0.6, s * 0.7), Vector3(0.3, s * 0.5, 0.2), green.lightened(0.07))


func _prop_lamp(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	var pole_col := Color(0.2, 0.22, 0.24)
	cyl(h, 0.09, 6.0, Vector3(0, 3.0, 0), pole_col)
	box(h, Vector3(0.12, 0.12, 1.1), Vector3(0, 5.9, 0.5), pole_col)
	box(h, Vector3(0.5, 0.16, 0.34), Vector3(0, 5.8, 1.0), Color(0.95, 0.85, 0.55), 1.4)


func _prop_wreck(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	var rust := Color(0.42, 0.28, 0.2)
	box(h, Vector3(1.8, 0.7, 3.8), Vector3(0, 0.55, 0), rust)
	box(h, Vector3(1.7, 0.6, 2.0), Vector3(0, 1.15, -0.2), rust.darkened(0.12))
	var wheel_col := Color(0.08, 0.08, 0.09)
	for wx in [-0.9, 0.9]:
		for wz in [-1.2, 1.2]:
			var w: MeshInstance3D = cyl(h, 0.38, 0.3, Vector3(wx, 0.38, wz), wheel_col)
			w.rotation.z = PI * 0.5


func _prop_dumpster(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	var dc := Color(0.2, 0.34, 0.28)
	box(h, Vector3(1.9, 1.1, 1.2), Vector3(0, 0.6, 0), dc)
	box(h, Vector3(2.0, 0.1, 1.3), Vector3(0, 1.18, 0), dc.darkened(0.15))


func _prop_bench(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	var woodc := Color(0.4, 0.3, 0.2)
	var metalc := Color(0.25, 0.25, 0.26)
	box(h, Vector3(1.8, 0.1, 0.5), Vector3(0, 0.45, 0), woodc)
	box(h, Vector3(1.8, 0.5, 0.1), Vector3(0, 0.72, -0.22), woodc)
	box(h, Vector3(0.12, 0.45, 0.12), Vector3(-0.7, 0.22, 0), metalc)
	box(h, Vector3(0.12, 0.45, 0.12), Vector3(0.7, 0.22, 0), metalc)


func _prop_crate(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	if prng.randf() < 0.5:
		box(h, Vector3(1.0, 1.0, 1.0), Vector3(0, 0.5, 0), Color(0.45, 0.33, 0.2))
		box(h, Vector3(0.8, 0.9, 0.8), Vector3(0.6, 0.45, 0.3), Color(0.4, 0.3, 0.18))
	else:
		cyl(h, 0.4, 0.9, Vector3(0, 0.45, 0), Color(0.35, 0.3, 0.22))
		cyl(h, 0.4, 0.9, Vector3(0.8, 0.45, 0.2), Color(0.3, 0.32, 0.3))


func _prop_barricade(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	box(h, Vector3(2.2, 0.9, 0.18), Vector3(0, 0.5, 0), Color(0.85, 0.5, 0.12))
	for i in range(3):
		var sx: float = -0.6 + i * 0.6
		box(h, Vector3(0.18, 0.95, 0.2), Vector3(sx, 0.5, 0), Color(0.85, 0.82, 0.75))


func _prop_bollard(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	cyl(h, 0.12, 0.7, Vector3(0, 0.35, 0), Color(0.3, 0.32, 0.34))
	cyl(h, 0.13, 0.12, Vector3(0, 0.6, 0), Color(0.85, 0.7, 0.15))



func _prop_burnt(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	var charcoal := Color(0.09, 0.08, 0.08)
	box(h, Vector3(1.8, 0.6, 3.8), Vector3(0, 0.5, 0), charcoal)

	box(h, Vector3(1.5, 0.45, 1.6), Vector3(0, 0.95, -0.3), Color(0.14, 0.12, 0.1))
	var wheel_col := Color(0.05, 0.05, 0.05)
	for wx in [-0.9, 0.9]:
		for wz in [-1.2, 1.2]:
			var w: MeshInstance3D = cyl(h, 0.38, 0.3, Vector3(wx, 0.38, wz), wheel_col)
			w.rotation.z = PI * 0.5

	if prng.randf() < 0.6:
		box(h, Vector3(0.4, 0.12, 0.4), Vector3(0, 0.7, 0.2), Color(0.9, 0.35, 0.1), 2.2)



func _prop_spike(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	var metalc := Color(0.42, 0.44, 0.46)
	var a: MeshInstance3D = box(h, Vector3(0.16, 1.7, 0.16), Vector3(0, 0.85, 0), metalc)
	a.rotation.z = PI * 0.25
	var b2: MeshInstance3D = box(h, Vector3(0.16, 1.7, 0.16), Vector3(0, 0.85, 0), metalc)
	b2.rotation.z = - PI * 0.25
	var c2: MeshInstance3D = box(h, Vector3(0.16, 1.7, 0.16), Vector3(0, 0.85, 0), metalc)
	c2.rotation.x = PI * 0.5



func _prop_barrel(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	var n_bar := 2 if prng.randf() < 0.5 else 3
	var cols := [Color(0.55, 0.18, 0.14), Color(0.16, 0.32, 0.5), Color(0.35, 0.32, 0.28)]
	for i in range(n_bar):
		var bp2: Vector3 = Vector3(-0.5 + i * 0.5, 0.0, prng.randf_range(-0.2, 0.2))
		var cc: Color = cols[i % cols.size()]
		if prng.randf() < 0.3:

			var bm: MeshInstance3D = cyl(h, 0.3, 0.85, bp2 + Vector3(0, 0.3, 0), cc)
			bm.rotation.x = PI * 0.5
		else:
			cyl(h, 0.3, 0.85, bp2 + Vector3(0, 0.42, 0), cc)
			cyl(h, 0.31, 0.06, bp2 + Vector3(0, 0.85, 0), cc.darkened(0.15))



func _prop_tires(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	h.rotation.y = prng.randf() * TAU
	prop_root.add_child(h)
	var tc := Color(0.07, 0.07, 0.08)
	var layers := 3 + int(prng.randf() * 2.0)
	for i in range(layers):
		cyl(h, 0.42, 0.22, Vector3(0, 0.12 + i * 0.2, 0), tc)

	var lean: MeshInstance3D = cyl(h, 0.42, 0.22, Vector3(0.55, 0.3, 0), tc)
	lean.rotation.z = 0.5



func _prop_trash(p: Vector3, prng: RandomNumberGenerator) -> void :
	var h := Node3D.new()
	h.position = p
	prop_root.add_child(h)
	box(h, Vector3(1.4, 0.45, 1.1), Vector3(0, 0.25, 0), Color(0.22, 0.21, 0.2))
	box(h, Vector3(0.8, 0.35, 0.7), Vector3(0.25, 0.5, -0.15), Color(0.28, 0.26, 0.22))

	var bagc := Color(0.12, 0.14, 0.13)
	cyl(h, 0.22, 0.5, Vector3(-0.4, 0.3, 0.15), bagc)
	cyl(h, 0.2, 0.45, Vector3(-0.1, 0.55, 0.3), bagc.darkened(0.05))

	box(h, Vector3(0.5, 0.05, 0.5), Vector3(0.1, 0.06, 0.35), Color(0.4, 0.32, 0.2))


func _show_loading(text: String) -> void :
	loading_lbl.text = text
	load_bar.value = 0
	load_pct.text = "0%"
	load_overlay.visible = true

	_pick_hud(false)
	var tb: Node = ui_root.get_node_or_null("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = false

func _set_load_progress(frac: float, text: String = "") -> void :
	var f: float = clamp(frac, 0.0, 1.0)
	if OS.has_environment("DBGOSM"):
		print("PROG t=", Time.get_ticks_msec(), " f=", f, " ", text)
	load_bar.value = f * 100.0
	load_pct.text = "%d%%" % int(round(f * 100.0))
	if text != "":
		loading_lbl.text = text

	if pick_panel != null and pick_panel.visible and pick_prog != null:
		pick_prog.value = 24.0 + f * 74.0
		pick_prog.visible = true
		if text != "":
			_pick_log(text)

func _hide_loading() -> void :
	load_overlay.visible = false

func _dbg_tree(n: Node, depth: int) -> void :
	if depth > 2:
		return
	var extra := ""
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null:
		extra = " aabb=" + str(mi.mesh.get_aabb()) + " surf=" + str(mi.mesh.get_surface_count()) + " vis=" + str(mi.visible)
	print("TREE ", "  ".repeat(depth), n.name, " [", n.get_class(), "] kids=", n.get_child_count(), extra)
	for c in n.get_children():
		_dbg_tree(c, depth + 1)

func _gen_city_osm(json_path: String) -> void :
	_lan_bld_idx.clear()
	_lan_stock_last.clear()
	_show_loading("正在生成真实地图，请稍候 …")
	await get_tree().process_frame
	if not FileAccess.file_exists(json_path):
		_toast("地图数据缺失：" + json_path)
		return
	var fa := FileAccess.open(json_path, FileAccess.READ)
	var data = JSON.parse_string(fa.get_as_text())
	fa.close()
	if typeof(data) != TYPE_DICTIONARY:
		_toast("地图数据解析失败")
		return
	var elements: Array = data.get("elements", [])
	_set_load_progress(0.05, "解析地图数据")

	var clats: Array = []
	var clons: Array = []
	var cbig: Array = []
	for e in elements:
		if str(e.get("tags", {}).get("building", "")) == "":
			continue
		var geom0: Array = e.get("geometry", [])
		if geom0.size() < 4:
			continue
		var blat := 0.0
		var blon := 0.0
		var lat0b := 999.0
		var lat1b := -999.0
		var lon0b := 999.0
		var lon1b := -999.0
		for g in geom0:
			var glat: float = float(g["lat"])
			var glon: float = float(g["lon"])
			blat += glat
			blon += glon
			lat0b = min(lat0b, glat)
			lat1b = max(lat1b, glat)
			lon0b = min(lon0b, glon)
			lon1b = max(lon1b, glon)
		var span_m: float = max((lat1b - lat0b) * 110540.0, (lon1b - lon0b) * 75000.0)
		clats.append(blat / float(geom0.size()))
		clons.append(blon / float(geom0.size()))
		cbig.append(span_m > 26.0)
	_set_load_progress(0.22, "统计建筑分布")
	if clats.is_empty():
		_toast("该区域没有建筑")
		return

	var rlat: float = 70.0 / 110540.0
	var rlon: float = 70.0 / 75000.0
	var cell_count: Dictionary = {}
	for i in range(clats.size()):
		if bool(cbig[i]):
			continue
		var key2: Vector2i = Vector2i(int(floor(float(clats[i]) / rlat)), int(floor(float(clons[i]) / rlon)))
		cell_count[key2] = int(cell_count.get(key2, 0)) + 1
	var best_cell: Vector2i = Vector2i(0, 0)
	var best_n := -1
	for k in cell_count.keys():
		if int(cell_count[k]) > best_n:
			best_n = int(cell_count[k])
			best_cell = k
	var cell_clat: float = (float(best_cell.x) + 0.5) * rlat
	var cell_clon: float = (float(best_cell.y) + 0.5) * rlon
	var best_i := 0
	var best_d := 1e+30
	for i in range(clats.size()):
		if bool(cbig[i]):
			continue
		var dlat2: float = float(clats[i]) - cell_clat
		var dlon2: float = float(clons[i]) - cell_clon
		var dd2: float = dlat2 * dlat2 + dlon2 * dlon2
		if dd2 < best_d:
			best_d = dd2
			best_i = i
	var lat0: float = float(clats[best_i])
	var lon0: float = float(clons[best_i])

	if map_lat != 0.0 and map_lon != 0.0:
		lat0 = map_lat
		lon0 = map_lon
	var kx: float = 111320.0 * cos(lat0 * PI / 180.0)
	_set_load_progress(0.35, "定位城市中心")
	var kz: float = 110540.0
	var proj := func(gd: Dictionary) -> Vector2:
		return Vector2((float(gd["lon"]) - lon0) * kx, (lat0 - float(gd["lat"])) * kz)

	# 只能在地图数据范围内平视。以前最大能挪到 0.92×地图，等于能看到数据范围之外的空地，
	# 用户挑过去就是"另一个地区一栋楼都没有"
	cam_pan_limit = max(320.0, map_size_m * 0.46)
	cam_zoom_max = clamp(map_size_m * 1.45, 240.0, 6000.0)

	# 以数据本身的范围为准：有些地图文件的 meta.size 比实际要素范围小很多，
	# 按 size*0.492 去裁边会把大半城市当成"越界"整片丢掉（用户看到的就是大片没有建筑的空地）
	var ext_list: Array = []
	for e0 in elements:
		if str(e0.get("tags", {}).get("building", "")) == "":
			continue
		for g0 in e0.get("geometry", []):
			if typeof(g0) != TYPE_DICTIONARY or not g0.has("lat") or not g0.has("lon"):
				continue
			var p0: Vector2 = proj.call(g0)
			if is_nan(p0.x) or is_nan(p0.y):
				continue
			ext_list.append(maxf(absf(p0.x), absf(p0.y)))
	data_half = 0.0
	if ext_list.size() > 40:
		ext_list.sort()
		data_half = float(ext_list[int(float(ext_list.size() - 1) * 0.95)])
	# 注意：这里不改 map_size_m。地图尺寸同时决定寻路网格和相机范围，
	# 放大它会让营地选址、雾、相机全部跟着变（实测会直接开不成局）。
	# 数据范围只用来放宽建筑裁边，让边缘街区不被整片丢掉。
	if OS.has_environment("MAPEXT"):
		print("MAPEXT size=", map_size_m, " data_half=", data_half)

	var span: float = max(1600.0, map_size_m * 2.6)
	var gcol := Color(0.9, 0.1, 0.1) if OS.has_environment("GROUNDRED") else Color(0.33, 0.31, 0.275)
	var ground := box(world_root, Vector3(span, 1, span), Vector3(0, -0.56, 0), gcol)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if OS.has_environment("SKIPGROUND"):
		ground.visible = false

	var gseed: float = float(absi(hash(Vector2(lat0, lon0)))) * 0.37
	ground.material_override = _mat_ground_surface(gcol, 0.42, 0.0, gseed)
	_ground_node = ground
	var map_root := Node3D.new()
	world_root.add_child(map_root)
	city_root = map_root

	var ROAD_RANGE: float = max(320.0, map_size_m * 0.66)
	var walk_xf: Array = []
	var walk_col: Array = []
	var road_xf: Array = []
	var road_cols: Array = []
	var road_segs: Array = []
	var road_polys: Array = []
	for e in elements:
		var tags: Dictionary = e.get("tags", {})
		var hw: String = str(tags.get("highway", ""))
		if hw == "":
			continue
		# 人行小径/台阶/通道全部跳过：OSM 里成千上万条细线，会把地面刷成一张白网
		if hw in ["footway", "path", "steps", "cycleway", "bridleway", "track", "platform", "elevator", "corridor"]:
			continue
		var geom: Array = e.get("geometry", [])
		var rpts: Array = _project_geom(geom, proj)
		if rpts.size() < 2:
			continue
		var w: float = _osm_road_width(hw)
		if hw == "service":
			continue
		var road_kind: String = "walk" if hw == "pedestrian" else "asphalt"
		var road_col: Color = Color(0.40, 0.41, 0.42)
		if OS.has_environment("MAGENTA"):
			road_col = Color(1, 0, 1)
		if hw in ["motorway", "trunk", "motorway_link", "trunk_link"]:
			road_col = Color(0.42, 0.405, 0.39)
		elif hw in ["primary", "secondary", "primary_link", "secondary_link"]:
			road_col = Color(0.44, 0.45, 0.452)
		elif hw in ["footway", "path", "steps", "pedestrian", "cycleway", "track"]:
			road_col = Color(0.50, 0.49, 0.465)
		# 整条 way 收成折线，后面按折线生成连续路面（逐段平行四边形会在转弯外侧裂出楔形缺口）
		var run: PackedVector2Array = PackedVector2Array()
		for pi in rpts.size():
			var pt: Vector2 = rpts[pi]
			if is_nan(pt.x) or is_nan(pt.y) or pt.length() > ROAD_RANGE:
				if run.size() >= 2:
					road_polys.append([run, w, road_col, road_kind])
				run = PackedVector2Array()
				continue
			if run.size() > 0 and pt.distance_to(run[run.size() - 1]) > 70.0:
				if run.size() >= 2:
					road_polys.append([run, w, road_col, road_kind])
				run = PackedVector2Array()
			run.append(pt)
		if run.size() >= 2:
			road_polys.append([run, w, road_col, road_kind])
	road_nav_segs.clear()
	for rp0 in road_polys:
		var rpts0: PackedVector2Array = rp0[0]
		var hw0: float = maxf(2.4, float(rp0[1]) * 0.5 + 0.9)
		if str(rp0[3]) == "walk":
			hw0 = maxf(1.9, float(rp0[1]) * 0.5 + 0.7)
		for i0 in range(rpts0.size() - 1):
			road_nav_segs.append([rpts0[i0], rpts0[i0 + 1], hw0])
	# 道路占位网格：后面每栋楼都要查一遍，压到路面上的直接不生成
	var road_block: Dictionary = {}
	var rb_cell := 26.0
	for rpB in road_polys:
		var ptsB: PackedVector2Array = rpB[0]
		var hwB: float = maxf(2.4, float(rpB[1]) * 0.5 + 0.9)
		if str(rpB[3]) == "walk":
			hwB = maxf(1.9, float(rpB[1]) * 0.5 + 0.7)
		for iB in range(ptsB.size() - 1):
			var aB: Vector2 = ptsB[iB]
			var bB: Vector2 = ptsB[iB + 1]
			var stB: int = maxi(1, int(aB.distance_to(bB) / (rb_cell * 0.7)))
			for sb in range(stB + 1):
				var pb2: Vector2 = aB.lerp(bB, float(sb) / float(stB))
				var kb := Vector2i(int(floor(pb2.x / rb_cell)), int(floor(pb2.y / rb_cell)))
				if not road_block.has(kb):
					road_block[kb] = []
				(road_block[kb] as Array).append([aB, bB, hwB])
	if not OS.has_environment("SKIPROAD"):
		var wy: float = 50.0 if OS.has_environment("ROADFLY") else (6.0 if OS.has_environment("ROADHI") else 0.0)
		var wth: float = 0.05 if (OS.has_environment("ROADFLY") or OS.has_environment("ROADHI")) else 0.10
		var asp_polys: Array = []
		var plaza_polys: Array = []
		var walk_polys: Array = []
		for rp in road_polys:
			var pts: PackedVector2Array = rp[0]
			var wq: float = float(rp[1])
			var cq: Color = rp[2]
			var kq: String = str(rp[3])
			if kq == "walk":
				plaza_polys.append([pts, wq, cq])
				continue
			asp_polys.append([pts, wq, cq])
			if wq >= 9.0:
				# 主干道两侧各一条 1.15 米人行道，低路缘
				walk_polys.append([_offset_polyline(pts, wq * 0.5 + 0.575), 1.15, Color(0.30, 0.292, 0.272)])
				walk_polys.append([_offset_polyline(pts, - (wq * 0.5 + 0.575)), 1.15, Color(0.30, 0.292, 0.272)])
		if not OS.has_environment("MMROAD"):
			_chunk_polys(map_root, "Roads", walk_polys, 40, "walk", wth, wy)
			_chunk_polys(map_root, "Plazas", plaza_polys, 40, "walk", 0.05, wy + 0.006)
			_chunk_polys(map_root, "RoadsA", asp_polys, 40, "asphalt", 0.05, 0.075)
		else:
			var rroot := Node3D.new()
			rroot.name = "Roads"
			map_root.add_child(rroot)
			_mm_xf(rroot, "Sidewalk", walk_xf, walk_col)
			_mm_xf(rroot, "Asphalt", road_xf, road_cols)

	_set_load_progress(0.42, "铺设绿地与场地")
	var land_st := SurfaceTool.new()
	land_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass_st := SurfaceTool.new()
	grass_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_xf: Array = []
	var rail_col: Array = []
	for e in elements:
		var ltags: Dictionary = e.get("tags", {})
		var lgeom: Array = e.get("geometry", [])
		if lgeom.size() < 2:
			continue
		var lpts: Array = _project_geom(lgeom, proj)
		if lpts.size() < 2:
			continue
		var lcen := Vector2.ZERO
		for lp in lpts:
			lcen += lp
		lcen /= float(lpts.size())
		if lcen.length() > ROAD_RANGE * 1.25:
			continue

		if str(ltags.get("railway", "")) == "rail" and lpts.size() >= 2:
			for li in range(lpts.size() - 1):
				rail_xf.append(_ribbon_xf(lpts[li], lpts[li + 1], 4.6, 0.052))
				rail_col.append(Color(0.62, 0.58, 0.53))
			continue
		if lpts.size() < 3:
			continue
		var nat2: String = str(ltags.get("natural", ""))
		var lu2: String = str(ltags.get("landuse", ""))
		var le2: String = str(ltags.get("leisure", ""))
		var amen: String = str(ltags.get("amenity", ""))
		var lsz := 0.0
		for lp2 in lpts:
			lsz = max(lsz, max(absf(lp2.x), absf(lp2.y)))
		if lsz > map_size_m * 2.2:
			continue
		var lc := Color(0, 0, 0, 0)
		var is_grass := false
		if nat2 in ["wood", "scrub", "grassland"] or lu2 in ["forest", "orchard"]:
			lc = Color(0.225, 0.3, 0.16)
			is_grass = true
			_green_cnt += 1
			_green_area += lsz * lsz
		elif lu2 in ["meadow", "grass", "village_green", "recreation_ground", "cemetery"] or le2 in ["park", "garden", "playground", "golf_course"]:
			lc = Color(0.27, 0.34, 0.19)
			is_grass = true
			_green_cnt += 1
			_green_area += lsz * lsz
		elif le2 == "pitch":
			lc = Color(0.26, 0.37, 0.2)
			is_grass = true
			_green_cnt += 1
			_green_area += lsz * lsz
		elif lu2 in ["industrial", "railway", "commercial", "retail"] or amen == "parking":
			lc = Color(0.32, 0.312, 0.298)
			_ind_cnt += 1
			_ind_area += lsz * lsz
		if lc.a <= 0.0:
			continue
		if is_grass:
			_flat_polygon_st(grass_st, lpts, 0.014, lc)
		else:
			_flat_polygon_st(land_st, lpts, 0.012, lc)
	var land_mi := MeshInstance3D.new()
	if OS.has_environment("SKIPLAND"):
		pass
	land_mi.mesh = land_st.commit()
	land_mi.material_override = _mat_landcover(0.62, 0.1, Color(0.94, 0.87, 0.78), 2.4, 7.0)
	land_mi.name = "Landcover"
	var grass_mi := MeshInstance3D.new()
	grass_mi.mesh = grass_st.commit()
	grass_mi.material_override = _mat_landcover(0.04, 0.22, Color(0.86, 0.94, 0.8), 0.0, 3.0, 0.92)
	grass_mi.name = "Grassland"
	if not OS.has_environment("SKIPLAND"):
		map_root.add_child(land_mi)
		if grass_mi.mesh.get_surface_count() > 0:
			map_root.add_child(grass_mi)

	var g_area2: float = _green_area + _ind_area
	var g_frac: float = _green_area / max(1.0, g_area2)
	var i_frac: float = _ind_area / max(1.0, g_area2)

	var zone_v: float = clampf(0.3 + i_frac * 0.85 - g_frac * 0.1, 0.04, 0.96)
	var wet_v: float = clampf(float(river_pts.size()) / max(60.0, map_size_m * 0.55), 0.0, 0.42)
	if ground_mat != null:
		ground_mat.set_shader_parameter("zone", zone_v)
		ground_mat.set_shader_parameter("wetness", wet_v)
		print("GROUND zone=", zone_v, " wet=", wet_v, " green=", g_frac, " ind=", i_frac)
	if not OS.has_environment("SKIPRAIL"):
		_mm_xf(map_root, "Railway", rail_xf, rail_col, 0.0, _road_mat("dirt"))

	_set_load_progress(0.45, "生成道路")
	var river_st := SurfaceTool.new()
	river_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in elements:
		var tags: Dictionary = e.get("tags", {})
		var geom: Array = e.get("geometry", [])
		var pts2: Array = _project_geom(geom, proj)
		if pts2.size() < 2:
			continue
		if str(tags.get("natural", "")) == "water":
			var wsz := 0.0
			for wzq in pts2:
				wsz = max(wsz, max(absf(wzq.x), absf(wzq.y)))
			if wsz > map_size_m * 2.0:
				continue
			if not OS.has_environment("SKIPWATERPOLY"):
				_water_polygon(pts2, Color(0.15, 0.33, 0.415), map_root)
			var wz_c := Vector2.ZERO
			var wz_r := 0.0
			for wzp in pts2:
				wz_c += wzp
			wz_c /= float(pts2.size())
			for wzp in pts2:
				wz_r = max(wz_r, (wzp - wz_c).length())
			water_zones.append({"c": wz_c, "r": wz_r})
		elif str(tags.get("waterway", "")) != "":

			var bad_w: bool = false
			for iw in range(pts2.size() - 1):
				if pts2[iw].distance_to(pts2[iw + 1]) > 90.0:
					bad_w = true
					break
			if bad_w:
				continue
			var rw: float = 4.0 if str(tags["waterway"]) == "river" else 2.0
			if OS.has_environment("DBGOSM"):
				for qq in range(pts2.size() - 1):
					if pts2[qq].distance_to(pts2[qq + 1]) > 120.0:
						print("OSMDBG waterway_long ww=", str(tags["waterway"]), " len=", pts2[qq].distance_to(pts2[qq + 1]))
			for i in range(pts2.size() - 1):
				var rp1 := Vector3(pts2[i].x, 0, pts2[i].y)
				var rp2 := Vector3(pts2[i + 1].x, 0, pts2[i + 1].y)
				_st_ribbon(river_st, rp1, rp2, rw, 0.08, Color(0.16, 0.36, 0.46))
	var river_mi := MeshInstance3D.new()
	river_mi.name = "Rivers"
	river_mi.mesh = river_st.commit()
	river_mi.material_override = mat(Color(1, 1, 1))
	river_mi.material_override.vertex_color_use_as_albedo = true
	river_mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not OS.has_environment("SKIPRIVER"):
		map_root.add_child(river_mi)

	_set_load_progress(0.52, "生成水域")
	var raw_b: Array = []
	for e in elements:
		var tags: Dictionary = e.get("tags", {})
		if str(tags.get("building", "")) == "":
			continue
		var geom: Array = e.get("geometry", [])
		var bpts: Array = _project_geom(geom, proj)
		if bpts.size() < 4:
			continue
		var cx := 0.0
		var cz := 0.0
		var bx0 := 9999.0
		var bx1 := -9999.0
		var bz0 := 9999.0
		var bz1 := -9999.0
		for p2 in bpts:
			cx += p2.x
			cz += p2.y
			bx0 = min(bx0, p2.x)
			bx1 = max(bx1, p2.x)
			bz0 = min(bz0, p2.y)
			bz1 = max(bz1, p2.y)
		var nn: float = float(bpts.size())
		cx /= nn
		cz /= nn
		var bw: float = max(2.0, bx1 - bx0)
		var bd: float = max(2.0, bz1 - bz0)
		var levels: float = float(str(tags.get("levels", "0")).to_int())
		var h: float = 8.0
		if levels > 0.0:
			h = clamp(levels * 3.1, 5.0, 60.0)
		else:
			h = clamp(7.0 + float(int(e.get("id", 0)) % 14) * 1.1, 7.0, 22.0)


		var half_ext: float = maxf(map_size_m * 0.492, data_half + 40.0)
		if absf(cx) > half_ext or absf(cz) > half_ext:
			continue
		if max(bw, bd) > 90.0:
			# 超大阪块（商场、厂区、车站、围合院落）以前整块被丢掉，
			# 地图上就留下一个边缘笔直的"空区"，用户看到的就是"这一片不生成建筑"。
			# 现在按 ~36 米切成一排排厂房式建筑：轮廓内填满，轮廓外留空。
			var pl2: Array = []
			for wp2 in bpts:
				pl2.append(Vector2(wp2.x - cx, wp2.y - cz))
			var nx2: int = clampi(int(ceil(bw / 36.0)), 1, 40)
			var nz2: int = clampi(int(ceil(bd / 36.0)), 1, 40)
			var cw: float = bw / float(nx2)
			var cd2: float = bd / float(nz2)
			for ii in range(nx2):
				for jj in range(nz2):
					var qx: float = bx0 + (float(ii) + 0.5) * cw
					var qz: float = bz0 + (float(jj) + 0.5) * cd2
					if not _point_in_polygon(Vector2(qx - cx, qz - cz), pl2):
						continue
					var hsx: float = cw * 0.5 - 1.7
					var hsz2: float = cd2 * 0.5 - 1.7
					if hsx < 2.6 or hsz2 < 2.6:
						continue
					var rect4: Array = [Vector2( - hsx, - hsz2), Vector2(hsx, - hsz2), Vector2(hsx, hsz2), Vector2( - hsx, hsz2)]
					raw_b.append({"x": qx, "z": qz, "bw": hsx * 2.0, "bd": hsz2 * 2.0, "h": minf(h, 14.0), "levels": levels, "kind": _osm_kind(tags), "loot": _osm_loot_table(tags), "id": int(e.get("id", 0)) + ii * 131 + jj * 977, "poly": rect4})
			continue
		var local_poly: Array = []
		for wp in bpts:
			local_poly.append(Vector2(wp.x - cx, wp.y - cz))
		raw_b.append({"x": cx, "z": cz, "bw": bw, "bd": bd, "h": h, "levels": levels, "kind": _osm_kind(tags), "loot": _osm_loot_table(tags), "id": int(e.get("id", 0)), "poly": local_poly})

	_set_load_progress(0.6, "合并零碎小建筑")
	raw_b = _merge_small_buildings(raw_b)

	_set_load_progress(0.62, "规划建筑")
	raw_b.sort_custom( func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(a["x"], a["z"]).length_squared() < Vector2(b["x"], b["z"]).length_squared())


	var min_sep: float = 3.5
	var cell: float = max(4.0, min_sep)
	var grid: Dictionary = {}
	var chosen: Array = []
	for rb in raw_b:
		var gx: int = int(floor(float(rb["x"]) / cell))
		var gz: int = int(floor(float(rb["z"]) / cell))
		var ok2 := true
		for oz in range(-1, 2):
			for ox in range(-1, 2):
				var k2 := Vector2i(gx + ox, gz + oz)
				if not grid.has(k2):
					continue
				for c in (grid[k2] as Array):
					var rnew: float = max(float(rb["bw"]), float(rb["bd"])) * 0.5
					var rold: float = max(float(c["bw"]), float(c["bd"])) * 0.5

					var need: float = max(min_sep, (rnew + rold) * 1.06 + 0.8)
					if Vector2(float(rb["x"]) - float(c["x"]), float(rb["z"]) - float(c["z"])).length() < need:
						ok2 = false
						break
				if not ok2:
					break
			if not ok2:
				break
		if ok2:
			chosen.append(rb)
			var kk := Vector2i(gx, gz)
			if not grid.has(kk):
				grid[kk] = []
			(grid[kk] as Array).append(rb)
	if OS.has_environment("DBGOSM"):
		print("OSMDBG thin raw=", raw_b.size(), " chosen=", chosen.size(), " sep=", min_sep)

	# 城市内部的"空洞"（OSM 里那一片没有建筑的街区或大院）用程序化楼群补上：
	# 只补"周围一百米内已经有一堆楼、本格却空着"的地方，城外空地和公园不动
	_fill_urban_holes(chosen, water_zones)

	_set_load_progress(0.7, "优化建筑布局")
	var total_chosen: int = chosen.size()
	for ci in range(total_chosen):
		var rb: Dictionary = chosen[ci]
		var node := Node3D.new()
		node.position = Vector3(rb["x"], 0, rb["z"])
		map_root.add_child(node)
		node.add_to_group("bld")
		var seedv: int = abs(int(rb["id"])) + 7
		var prng := RandomNumberGenerator.new()
		prng.seed = seedv
		var palettes: Array = [
			[Color(0.34, 0.37, 0.35), Color(0.26, 0.29, 0.27), Color(0.2, 0.22, 0.21)], 
			[Color(0.32, 0.36, 0.4), Color(0.25, 0.28, 0.32), Color(0.19, 0.21, 0.25)], 
			[Color(0.4, 0.3, 0.27), Color(0.31, 0.24, 0.22), Color(0.24, 0.19, 0.17)], 
			[Color(0.38, 0.39, 0.4), Color(0.29, 0.3, 0.31), Color(0.22, 0.23, 0.24)], 
			[Color(0.3, 0.34, 0.31), Color(0.23, 0.26, 0.24), Color(0.18, 0.2, 0.19)], 
		]
		var pal: Array = palettes[prng.randi() % palettes.size()]
		var vjitter := prng.randf_range(-0.04, 0.04)
		var wall_col: Color = pal[0] + Color(vjitter, vjitter, vjitter)
		var roof_col: Color = pal[1]
		var detail_col: Color = pal[2]
		var hh: float = float(rb["h"])
		var clean_poly: Array = _clean_polygon(rb["poly"])
		if clean_poly.size() < 3:
			map_root.remove_child(node)
			node.queue_free()
			continue
		# 压在马路上 / 骑到路口中间的楼不再生成（以前 OSM 补洞和程序化补的楼会盖住街道）
		if not road_block.is_empty() and _poly_on_road(clean_poly, float(rb["x"]), float(rb["z"]), road_block, rb_cell):
			map_root.remove_child(node)
			node.queue_free()
			continue
		_extrude_building(clean_poly, hh, wall_col, roof_col, detail_col, node, seedv, str(rb["kind"]))
		var rad := 0.5
		var fx2 := 0.0
		var fz2 := 0.0
		for lp in clean_poly:
			rad = max(rad, float(lp.length()) + 0.5)
			fx2 = maxf(fx2, absf(float(lp.x)))
			fz2 = maxf(fz2, absf(float(lp.y)))
		var area: float = float(rb["bw"]) * float(rb["bd"])
		var stock_max: float = clamp(30.0 + area * 0.55, 30.0, 130.0)
		buildings.append({
			"node": node, 
			"id": int(rb.get("id", 0)),
			"pos": Vector3(rb["x"], 0, rb["z"]), 
			"h": hh, 
			"rad": rad, 
			"fx": fx2, 
			"fz": fz2, 
			"kind": rb["kind"], 
			"loot": rb["loot"], 
			"stock": stock_max, 
			"stock_max": stock_max, 
			"workers": 0, 
			"prio": 1, 
			"busy": false, 
			"cd": 0.0, 
			"demo": 0.0,
			"hp": _bld_hp_for(rad),
			"hp_max": _bld_hp_for(rad),
			"breached": false, 
			"role": "", 
			"squad_in": 0, 
			"poly": clean_poly, 
			"wall_col": wall_col, 
			"roof_col": roof_col, 
			"detail_col": detail_col, 
		})
		_set_load_progress(0.72 + 0.26 * (float(ci) + 1.0) / max(1, float(total_chosen)), "生成建筑模型 %d/%d" % [ci + 1, total_chosen])
		if ci % 16 == 15:
			await get_tree().process_frame
	await get_tree().process_frame
	_set_load_progress(0.92, "种植草木")
	await get_tree().process_frame
	if not OS.has_environment("NOVEG"):
		await _scatter_veg_osm(map_root, road_segs)
	if OS.has_environment("DBGOSM"):
		_dbg_tree(map_root, 0)
		var rr := map_root.get_node_or_null("Roads")
		if rr != null:
			print("OSMDBG roads_children=", rr.get_child_count())
			for rc in rr.get_children():
				var mmi := rc as MultiMeshInstance3D
				if mmi == null or mmi.multimesh == null:
					continue
				print("OSMDBG road_mm=", rc.name, " n=", mmi.multimesh.instance_count, " xf0=", mmi.multimesh.get_instance_transform(0) if mmi.multimesh.instance_count > 0 else Transform3D())
		else:
			print("OSMDBG roads node MISSING")
		for ch in world_root.find_children("*", "MeshInstance3D", true, false):
			var mm2 := ch as MeshInstance3D
			if mm2.mesh == null:
				continue
			var ab: AABB = mm2.mesh.get_aabb()
			if max(ab.size.x, ab.size.z) > 300.0:
				print("OSMDBG big=", mm2.name, " parent=", mm2.get_parent().name, " aabb=", ab, " pos=", mm2.global_position, " tris=", mm2.mesh.get_faces().size())
		if buildings.size() > 0:
			var b0: Dictionary = buildings[0]
			print("OSMDBG b0=", b0["pos"], " h=", b0["h"], " rad=", b0["rad"], " poly=", b0["poly"].size())
			var n0: Node3D = b0["node"]
			for m0 in n0.find_children("*", "MeshInstance3D", true, false):
				var mi0 := m0 as MeshInstance3D
				if mi0.mesh != null:
					print("OSMDBG b0mesh aabb=", mi0.mesh.get_aabb())
					break
		print("OSMDBG buildings=", buildings.size(), " land_aabb=", land_mi.mesh.get_aabb() if land_mi.mesh != null else AABB(), " water_zones=", water_zones.size(), " road_segs=", road_segs.size())
	_set_load_progress(0.96, "布置街道设施")
	await _scatter_ground_props(map_root)
	nav_dirty = true
	_build_contact_ao(map_root)
	# 清理贴地"细长薄片"：这类退化三角面冬天在雪地上读成一条条黑线
	if not OS.has_environment("NOSLIVER"):
		var slv_n := 0
		var slv_m := 0
		for gch in city_root.find_children("*", "MeshInstance3D", true, false):
			var gmi := gch as MeshInstance3D
			if gmi == null or gmi.mesh == null:
				continue
			if not (gmi.mesh is ArrayMesh):
				continue
			var gam := gmi.mesh as ArrayMesh
			if gam.get_surface_count() != 1:
				continue
			var ga: Array = gam.surface_get_arrays(0)
			if ga.size() < 2:
				continue
			var gv: PackedVector3Array = ga[Mesh.ARRAY_VERTEX]
			var gir: Variant = ga[Mesh.ARRAY_INDEX]
			if gir == null:
				continue
			var gidx: PackedInt32Array = gir as PackedInt32Array
			var keep: Array = []
			var dropped := 0
			for t in range(gidx.size() / 3):
				var a3: Vector3 = gv[gidx[t * 3]]
				var b3: Vector3 = gv[gidx[t * 3 + 1]]
				var c3: Vector3 = gv[gidx[t * 3 + 2]]
				var thin := false
				if absf(a3.y) < 0.5 and absf(b3.y) < 0.5 and absf(c3.y) < 0.5:
					var sp3: float = maxf(maxf(Vector2(a3.x - b3.x, a3.z - b3.z).length(), Vector2(b3.x - c3.x, b3.z - c3.z).length()), Vector2(c3.x - a3.x, c3.z - a3.z).length())
					if sp3 > 5.0:
						var ar3: float = absf((b3.x - a3.x) * (c3.z - a3.z) - (b3.z - a3.z) * (c3.x - a3.x)) * 0.5
						if ar3 > 4.0 and ar3 < sp3 * sp3 * 0.10:
							thin = true
				if thin:
					dropped += 1
				else:
					keep.append(gidx[t * 3])
					keep.append(gidx[t * 3 + 1])
					keep.append(gidx[t * 3 + 2])
			if dropped > 0:
				var na: Array = ga.duplicate(true)
				na[Mesh.ARRAY_INDEX] = PackedInt32Array(keep)
				var nm := ArrayMesh.new()
				nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
				gmi.mesh = nm
				slv_n += dropped
				slv_m += 1
		print("SLIVER dropped=", slv_n, " meshes=", slv_m)
	print("WINSLIVER dropped=", _win_thin_drop)
	print("MAINSLIVER dropped=", _main_thin_drop)
	# 生成完立刻把季节参数灌进地面/建筑/路面材质：否则开局（冬天）路面/铁路还是雪前那条黑带
	season = _season_of_day(day)
	_apply_season()
	# ——排查用：逐层隐藏，定位"地面上的黑线"到底属于哪一层几何（正式包不受影响）——
	if OS.has_environment("HIDEROADS"):
		var hr_n := 0
		for rn2 in map_root.find_children("Road*", "Node3D", true, false):
			rn2.visible = false
			hr_n += 1
		for rn3 in map_root.find_children("Plaza*", "Node3D", true, false):
			rn3.visible = false
			hr_n += 1
		for rn4 in map_root.find_children("RoadsA", "Node3D", true, false):
			rn4.visible = false
			hr_n += 1
		print("HIDEROADS n=", hr_n)
		for rn5 in map_root.get_children():
			print("MAPCHILD ", rn5.name, " ", rn5.get_class(), " kids=", rn5.get_child_count())
	if OS.has_environment("HIDEBLD"):
		for hb2 in buildings:
			var hn2: Variant = hb2.get("node", null)
			if hn2 != null and is_instance_valid(hn2):
				(hn2 as Node3D).visible = false
	if OS.has_environment("HIDELAND"):
		for hl in map_root.get_children():
			if str(hl.name) == "Landcover" or str(hl.name) == "Grassland":
				hl.visible = false
	if OS.has_environment("FINDTHIN"):
		var fn := 0
		for ft in map_root.find_children("*", "MeshInstance3D", true, false):
			var fmi := ft as MeshInstance3D
			if fmi.mesh == null:
				continue
			var abf: AABB = fmi.global_transform * fmi.mesh.get_aabb()
			if abf.size.y < 0.6 and maxf(abf.size.x, abf.size.z) > 2.5:
				var pnm := "@"
				if fmi.get_parent() != null:
					pnm = str(fmi.get_parent().name)
					if fmi.get_parent().get_parent() != null:
						pnm = str(fmi.get_parent().get_parent().name) + "/" + pnm
				var cc2 := Color(1, 1, 1)
				if fmi.material_override is StandardMaterial3D:
					cc2 = (fmi.material_override as StandardMaterial3D).albedo_color
				print("THIN ", pnm, " name=", fmi.name, " size=", abf.size, " y=", abf.position.y, " col=", cc2, " aabb=", abf)
				fn += 1
				if fn > 40:
					break
		print("THIN total_shown=", fn)
	if OS.has_environment("SCANBAR"):
		var shown := 0
		for b3 in buildings:
			var nd3: Node = b3.get("node")
			if nd3 == null or not is_instance_valid(nd3):
				continue
			for ch3 in nd3.get_children():
				var mi3 := ch3 as MeshInstance3D
				if mi3 == null or mi3.mesh == null:
					continue
				var arr3: Array = (mi3.mesh as ArrayMesh).surface_get_arrays(0)
				var vs3: PackedVector3Array = arr3[Mesh.ARRAY_VERTEX]
				var ix3: PackedInt32Array = arr3[Mesh.ARRAY_INDEX]
				var gt3: Transform3D = mi3.global_transform
				var nt3: int = ix3.size() / 3
				for t3 in nt3:
					var w0: Vector3 = gt3 * vs3[ix3[t3 * 3]]
					var w1: Vector3 = gt3 * vs3[ix3[t3 * 3 + 1]]
					var w2: Vector3 = gt3 * vs3[ix3[t3 * 3 + 2]]
					if w0.y > 0.5 or w1.y > 0.5 or w2.y > 0.5:
						continue
					var sp3: float = maxf(maxf(w0.distance_to(w1), w1.distance_to(w2)), w2.distance_to(w0))
					if sp3 < 8.0:
						continue
					print("SCANBAR mesh=", mi3.name, " sp=%.1f" % sp3, " v0=", w0, " v1=", w1, " v2=", w2)
					shown += 1
					if shown >= 12:
						break
				if shown >= 12:
					break
			if shown >= 12:
				break
		print("SCANBAR shown=", shown)
	if OS.has_environment("HIDEWIN"):
		var hw2 := 0
		for chw in city_root.find_children("Win*", "MeshInstance3D", true, false):
			(chw as MeshInstance3D).visible = false
			hw2 += 1
		print("HIDEWIN n=", hw2)
	if OS.has_environment("HIDEFLAT"):
		var hidn := 0
		for ch2 in world_root.find_children("*", "MeshInstance3D", true, false):
			var mi2 := ch2 as MeshInstance3D
			if mi2 == null or mi2.mesh == null:
				continue
			var ab2: AABB = mi2.global_transform * mi2.mesh.get_aabb()
			if ab2.size.y < 0.05 and ab2.size.x > 3.0 and ab2.size.z > 3.0:
				mi2.visible = false
				hidn += 1
				if hidn <= 8:
					print("FLAT ", mi2.get_parent().name, "/", mi2.name, " aabb=", ab2)
		print("FLAT hid=", hidn)
	if OS.has_environment("SOLO") and str(OS.get_environment("SOLO")) == "multi":
		for d0 in map_root.find_children("*", "MeshInstance3D", true, false):
			var dmi0 := d0 as MeshInstance3D
			if dmi0 != null:
				dmi0.visible = false
		var mlist: Array = []
		for d1 in map_root.find_children("*", "MultiMeshInstance3D", true, false):
			var dmm1 := d1 as MultiMeshInstance3D
			if dmm1 != null and dmm1.multimesh != null:
				mlist.append("%s n=%d aabb=%s" % [dmm1.name, dmm1.multimesh.instance_count, str(dmm1.multimesh.mesh.get_aabb().size)])
		print("MMONLY ", mlist)
	if OS.has_environment("SOLO"):
		var want: String = str(OS.get_environment("SOLO"))
		var sc_n := 0
		for so in map_root.get_children():
			var cls := "other"
			if so is MeshInstance3D:
				cls = "mesh"
			elif so is MultiMeshInstance3D:
				cls = "mm"
			elif so is Node3D:
				cls = "node3d"
			so.visible = cls == want
			if so.visible:
				sc_n += 1
		print("SOLO want=", want, " visible=", sc_n)
	if OS.has_environment("HIDEMAP"):
		for hc in map_root.get_children():
			hc.visible = false
		print("HIDEMAP children=", map_root.get_child_count())
	if OS.has_environment("HIDEGROUND"):
		if _ground_node != null and is_instance_valid(_ground_node):
			_ground_node.visible = false
		if land_mi != null and is_instance_valid(land_mi):
			land_mi.visible = false
	_set_load_progress(1.0, "地图生成完成")
	await get_tree().process_frame
	_hide_loading()
	_init_sectors()
	_init_fog()
	if OS.has_environment("PROBE"):
		await get_tree().process_frame
		await get_tree().process_frame
		_probe_px()
	_toast("真实地图生成完成：建筑 %d 栋" % buildings.size())


func _probe_px() -> void :
	for grp in str(OS.get_environment("PROBE")).split(";"):
		var parts: PackedStringArray = grp.split(",")
		if parts.size() < 2:
			continue
		_probe_one(Vector2(float(parts[0]), float(parts[1])))

func _ray_tri(o: Vector3, d: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var e1 := b - a
	var e2 := c - a
	var pv := d.cross(e2)
	var det := e1.dot(pv)
	if absf(det) < 0.000001:
		return -1.0
	var inv := 1.0 / det
	var tv := o - a
	var u := tv.dot(pv) * inv
	if u < 0.0 or u > 1.0:
		return -1.0
	var qv := tv.cross(e1)
	var v := d.dot(qv) * inv
	if v < 0.0 or u + v > 1.0:
		return -1.0
	return e2.dot(qv) * inv

func _ray_mesh_hit(px: Vector2) -> String:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return "no cam"
	var from: Vector3 = cam.project_ray_origin(px)
	var dir: Vector3 = cam.project_ray_normal(px).normalized()
	var best_t := 600.0
	var best_s := "none"
	for ch in world_root.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var gt: Transform3D = mi.global_transform
		var inv: Transform3D = gt.affine_inverse()
		var lo: Vector3 = inv * from
		var ld: Vector3 = (inv.basis * dir).normalized()
		if not mi.mesh.get_aabb().intersects_segment(lo, lo + ld * 600.0):
			continue
		if not (mi.mesh is ArrayMesh):
			continue
		var arr: Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)
		if arr.size() < 2:
			continue
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ixr: Variant = arr[Mesh.ARRAY_INDEX]
		var ix: PackedInt32Array = PackedInt32Array()
		if ixr != null:
			ix = ixr as PackedInt32Array
		var nn: int = ix.size() / 3 if ix.size() > 0 else vs.size() / 3
		for t in nn:
			var i0: int = ix[t * 3] if ix.size() > 0 else t * 3
			var i1: int = ix[t * 3 + 1] if ix.size() > 0 else t * 3 + 1
			var i2: int = ix[t * 3 + 2] if ix.size() > 0 else t * 3 + 2
			var tt := _ray_tri(lo, ld, vs[i0], vs[i1], vs[i2])
			if tt > 0.02 and tt < best_t:
				best_t = tt
				var wh: Vector3 = gt * (lo + ld * tt)
				best_s = "%s/%s hit=(%.1f,%.1f,%.1f) tris=%d" % [mi.get_parent().name, mi.name, wh.x, wh.y, wh.z, nn]
	return best_s

func _probe_scan() -> void :
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		print("PROBESCAN no image")
		return
	var w: int = img.get_width()
	var h: int = img.get_height()
	var cam := get_viewport().get_camera_3d()
	var hits := 0
	for y in range(int(h * 0.45), int(h * 0.90), 2):
		var run := 0
		for x in range(40, w - 40, 2):
			var c: Color = img.get_pixel(x, y)
			var dark: bool = c.get_luminance() < 0.12
			if dark:
				run += 1
				continue
			if run >= 4 and run <= 40:
				var cx: float = float(x - run / 2)
				var above: Color = img.get_pixel(int(cx), maxi(0, y - 7))
				var below: Color = img.get_pixel(int(cx), mini(h - 1, y + 7))
				if above.get_luminance() > 0.55 and below.get_luminance() > 0.55:
					_scan_hit(cam, Vector2(cx, float(y)))
					hits += 1
					if hits >= 10:
						return
			run = 0

func _scan_hit(cam: Camera3D, px: Vector2) -> void :
	if OS.has_environment("RAYSCAN"):
		print("RAYSCAN px=", px, " -> ", _ray_mesh_hit(px))
		return
	var from: Vector3 = cam.project_ray_origin(px)
	var dir: Vector3 = cam.project_ray_normal(px)
	if absf(dir.y) < 0.0001:
		return
	var t: float = (0.06 - from.y) / dir.y
	var hit: Vector3 = from + dir * t
	var best_d := 60.0
	var best_info := "none"
	if world_root != null:
		for ch in world_root.find_children("*", "Node3D", true, false):
			var mmi2 := ch as MultiMeshInstance3D
			if mmi2 != null and mmi2.multimesh != null:
				var mmc: MultiMesh = mmi2.multimesh
				var stp: int = maxi(1, int(mmc.instance_count / 400))
				for i2 in range(0, mmc.instance_count, stp):
					var xf2: Transform3D = mmc.get_instance_transform(i2)
					var sc2: Vector3 = xf2.basis.get_scale()
					var d2: float = Vector2(xf2.origin.x - hit.x, xf2.origin.z - hit.z).length()
					if d2 < best_d:
						best_d = d2
						best_info = "MM %s/%s i=%d d=%.1f scl=%.2f,%.2f" % [mmi2.get_parent().name, mmi2.name, i2, d2, sc2.x, sc2.z]
				continue
			var mi3 := ch as MeshInstance3D
			if mi3 != null and mi3.mesh != null:
				var ab3: AABB = mi3.global_transform * mi3.mesh.get_aabb()
				if ab3.has_point(hit):
					var cp3: Vector3 = ab3.get_center()
					var d3: float = Vector2(cp3.x - hit.x, cp3.z - hit.z).length()
					if d3 < best_d:
						best_d = d3
						best_info = "MESH %s/%s size=%s d=%.1f" % [mi3.get_parent().name, mi3.name, str(ab3.size), d3]
	print("PROBESCAN px=", px, " hit=(%.1f,%.1f) -> %s" % [hit.x, hit.z, best_info])

func _probe_one(px: Vector2) -> void :
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		print("PROBE no camera")
		return
	var from: Vector3 = cam.project_ray_origin(px)
	var dir: Vector3 = cam.project_ray_normal(px)
	if absf(dir.y) < 0.0001:
		return
	var t: float = (0.06 - from.y) / dir.y
	var hit: Vector3 = from + dir * t
	print("PROBE px=", px, " hit=", hit)
	var best_d := 400.0
	var best_info := ""
	var mp: Node = world_root.get_node_or_null("CityMap") if world_root != null else null
	for root2 in [world_root]:
		if root2 == null:
			continue
		for ch in root2.find_children("*", "Node3D", true, false):
			var n3 := ch as Node3D
			var mmi2 := n3 as MultiMeshInstance3D
			if mmi2 != null and mmi2.multimesh != null:
				var mmc: MultiMesh = mmi2.multimesh
				var cnt2: int = mmc.instance_count
				var stp: int = maxi(1, int(cnt2 / 900))
				for i2 in range(0, cnt2, stp):
					var xf2: Transform3D = mmc.get_instance_transform(i2)
					var d2: float = Vector2(xf2.origin.x - hit.x, xf2.origin.z - hit.z).length()
					var scl2: float = xf2.basis.get_scale().x
					if d2 < best_d:
						best_d = d2
						best_info = "MM %s/%s i=%d d=%.2f pos=%s scl=%.2f" % [mmi2.get_parent().name, mmi2.name, i2, d2, str(xf2.origin), scl2]
				continue
			var mi3 := n3 as MeshInstance3D
			if mi3 != null and mi3.mesh != null:
				var ab3: AABB = mi3.global_transform * mi3.mesh.get_aabb()
				var cp3: Vector3 = ab3.get_center()
				var d3: float = Vector2(cp3.x - hit.x, cp3.z - hit.z).length()
				if ab3.has_point(hit) and d3 < best_d:
					best_d = d3
					best_info = "MESH %s/%s abbsize=%s d=%.2f" % [mi3.get_parent().name, mi3.name, str(ab3.size), d3]
	print("PROBE NEAREST ", best_info)

func _build_contact_ao(parent: Node3D) -> void :
	if OS.has_environment("NOAO"):
		return
	# 冬季（雪地）直接不做接触阴影：白底上任何一点暗片都会被看成"黑杠"，反而不真实。
	if season == 3:
		if ao_mmi != null and is_instance_valid(ao_mmi):
			ao_mmi.queue_free()
			ao_mmi = null
		return
	if ao_mmi != null and is_instance_valid(ao_mmi):
		ao_mmi.queue_free()
		ao_mmi = null
	if buildings.size() <= 0 or parent == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/contact_ao.gdshader")
	# 雪地上"贴地一条条黑杠"的真凶就是这片接触阴影：原来强度 0.55~0.95、还比楼脚印大 5 米，
	# 从高空斜看只剩沿楼边一条极细的暗带。改成很轻、并且贴齐楼脚印。
	var st: float = 0.24
	if quality_level <= 0:
		st = 0.16
	elif quality_level == 1:
		st = 0.20
	mat.set_shader_parameter("strength", st)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	var n: int = buildings.size()
	mm.instance_count = n
	var rb := Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0))
	for i in range(n):
		var bd: Dictionary = buildings[i]
		var p: Vector3 = bd["pos"]
		var rad: float = float(bd.get("rad", 4.0))
		var s: float = maxf(4.0, rad * 2.0 + 0.35)
		mm.set_instance_transform(i, Transform3D(rb.scaled(Vector3(s, s, 1.0)), Vector3(p.x, 0.07, p.z)))
	ao_mmi = MultiMeshInstance3D.new()
	ao_mmi.name = "ContactAO"
	ao_mmi.multimesh = mm
	ao_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ao_mmi)
	print("CONTACT_AO n=", n, " strength=", st)

func _gen_city() -> void :

	var ground := box(world_root, Vector3(460, 1, 460), Vector3(0, -0.56, 0), Color(0.11, 0.12, 0.13))
	ground.material_override = _mat_ground_surface(Color(0.11, 0.12, 0.13))


	for i in range(-7, 8):
		box(world_root, Vector3(460, 0.08, 6.0), Vector3(0, 0.04, i * LOT), Color(0.125, 0.13, 0.135))
		box(world_root, Vector3(6.0, 0.08, 460), Vector3(i * LOT, 0.04, 0), Color(0.125, 0.13, 0.135))
		box(world_root, Vector3(460, 0.1, 0.3), Vector3(0, 0.09, i * LOT), Color(0.33, 0.32, 0.29))
		box(world_root, Vector3(0.3, 0.1, 460), Vector3(i * LOT, 0.09, 0), Color(0.33, 0.32, 0.29))


	var lot_range := 6
	for gx in range( - lot_range, lot_range + 1):
		for gz in range( - lot_range, lot_range + 1):
			if Vector2(gx, gz).length() < 1.0:
				continue
			var cx := gx * LOT
			var cz := gz * LOT
			var block := 18.0
			box(world_root, Vector3(block, 0.1, block), Vector3(cx, 0.05, cz), Color(0.48, 0.495, 0.475))
			var layout := rng.randi_range(0, 2)
			var slots: Array = []
			var foot := 15.0
			if layout == 0:
				slots = [Vector2(0, 0)]
			elif layout == 1:
				slots = [Vector2(-4.4, 0), Vector2(4.4, 0)]
				foot = 8.2
			else:
				slots = [Vector2(0, -4.4), Vector2(0, 4.4)]
				foot = 8.2
			for sl in slots:
				var path: String = Models.CITY[rng.randi() % Models.CITY.size()]
				var node := Node3D.new()
				node.position = Vector3(cx + sl.x, 0, cz + sl.y)
				world_root.add_child(node)
				var rot := 0.0 if rng.randf() < 0.5 else PI * 0.5
				var tint := Color(1, 1, 1)
				var roll := rng.randf()
				if roll < 0.2:
					tint = Color(0.9, 0.92, 0.96)
				elif roll < 0.36:
					tint = Color(1.0, 0.95, 0.88)
				var th := rng.randf_range(16.0, 30.0)
				var dist_c := Vector2(gx, gz).length()
				if dist_c < 3.0:
					th += 6.0
				if path.contains("skyscraper"):
					th = rng.randf_range(34.0, 52.0)
				var m := spawn_building(node, path, foot, th, rot, tint)
				var rad := foot * 0.5 + 0.8
				var hh := 12.0
				if m != null:
					var sz: Vector3 = m.get_meta("size")
					rad = max(sz.x, sz.z) * 0.5 + 0.5
					hh = sz.y
				var kind := "scrap"
				var r2 := rng.randf()
				if r2 > 0.86:
					kind = "tech"
				elif r2 > 0.7:
					kind = "ammo"
				elif r2 > 0.5:
					kind = "med"
				elif r2 > 0.28:
					kind = "food"
				elif r2 > 0.14:
					kind = "wood"
				var stock_max := float(rng.randi_range(46, 88))
				buildings.append({
					"node": node, 
					"pos": Vector3(node.position.x, 0, node.position.z), 
					"h": hh, 
					"rad": rad, 
					"kind": kind, 
					"loot": _osm_loot_table({}), 
					"stock": stock_max, 
					"stock_max": stock_max, 
					"workers": 0, 
					"prio": 1, 
					"busy": false, 
					"cd": 0.0, 
					"demo": 0.0,
					"hp": _bld_hp_for(rad),
					"hp_max": 62.0 + rad * 26.0,
					"breached": false, 
					"role": "", 
					"squad_in": 0, 
					"wall_col": tint, 
					"roof_col": tint.darkened(0.25), 
					"detail_col": tint.darkened(0.4), 
				})
	_init_sectors()
	_init_fog()


func _dist_radial(p: Vector2) -> float:

	var best := 1000000000.0
	for rd in radial_roads:
		var dx: float = cos(float(rd["ang"]))
		var dz: float = sin(float(rd["ang"]))
		var vx: float = p.x - float(rd["cx"])
		var vz: float = p.y - float(rd["cz"])
		var d0: float = abs(vx * dz - vz * dx)
		if d0 < best:
			best = d0
	return best


func _point_in_river(p: Vector2) -> bool:
	return abs(p.x - _river_cx(p.y)) < _river_w(p.y) * 0.5


func _on_arterial(p: Vector2, pad: float) -> bool:

	if abs(p.length() - ring_r) < ring_w * 0.5 + pad:
		return true
	if abs(p.length() - ring2_r) < ring2_w * 0.5 + pad:
		return true
	if radial_roads.size() > 0 and _dist_radial(p) < float(radial_roads[0]["w"]) * 0.5 + pad:
		return true
	return false


func _build_sectors(extent: float, srng: RandomNumberGenerator) -> void :


	districts.clear()
	var angs: Array = []
	for rd in radial_roads:
		angs.append(float(rd["ang"]))
	angs.sort()
	var nr: int = angs.size()

	districts.append({
		"r_in": 0.0, 
		"r_out": ring_r - ring_w * 0.5, 
		"a_mid": 0.0, 
		"a_half": PI, 
		"ang": srng.randf_range(-0.5, 0.5), 
		"sp": srng.randf_range(15.0, 17.0), 
		"rw": srng.randf_range(3.8, 4.6), 
	})
	for i in range(nr):
		var a0: float = angs[i]
		var a1: float = angs[(i + 1) % nr]
		var gap: float = wrapf(a1 - a0, 0.0, TAU)
		var amid: float = a0 + gap * 0.5
		var ahalf: float = gap * 0.5 - 0.07

		districts.append({
			"r_in": ring_r + ring_w * 0.5, 
			"r_out": ring2_r - ring2_w * 0.5, 
			"a_mid": amid, 
			"a_half": ahalf, 
			"ang": amid + srng.randf_range(-0.4, 0.4), 
			"sp": srng.randf_range(18.0, 21.0), 
			"rw": srng.randf_range(3.8, 4.6), 
		})

		districts.append({
			"r_in": ring2_r + ring2_w * 0.5, 
			"r_out": extent, 
			"a_mid": amid, 
			"a_half": ahalf, 
			"ang": amid + srng.randf_range(-0.6, 0.6), 
			"sp": srng.randf_range(22.0, 26.0), 
			"rw": srng.randf_range(4.0, 4.8), 
		})


func _in_sector(p: Vector2, S: Dictionary) -> bool:
	var r: float = p.length()
	if r < float(S["r_in"]) or r > float(S["r_out"]):
		return false
	if float(S["a_half"]) < PI - 0.01:
		var rel: float = wrapf(atan2(p.y, p.x) - float(S["a_mid"]), - PI, PI)
		if abs(rel) > float(S["a_half"]):
			return false
	return true


func _road_strip(parent: Node3D, pts: PackedVector2Array, w: float, y: float, c: Color) -> void :

	if pts.size() < 2:
		return
	var step := 7.0
	var start: Vector2 = pts[0]
	var travelled := 0.0
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: Vector2 = b - a
		var sl: float = seg.length()
		if sl < 0.0001:
			continue
		var dir: Vector2 = seg / sl
		var pos := 0.0
		while pos < sl - 0.0001:
			var take: float = minf(step - travelled, sl - pos)
			pos += take
			travelled += take
			if travelled >= step - 0.001:
				var p2: Vector2 = a + dir * pos
				_road_bar(parent, start, p2, w, y, c)
				start = p2
				travelled = 0.0
	if travelled > 0.25:
		_road_bar(parent, start, pts[pts.size() - 1], w, y, c)


func _mat_road(c: Color) -> StandardMaterial3D:
	var key := "road" + c.to_html()
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.albedo_texture = _ensure_surface_tex()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.28, 0.28, 0.28)
	m.roughness = 0.94
	mat_cache[key] = m
	return m


func _road_bar(parent: Node3D, p0: Vector2, p1: Vector2, w: float, y: float, c: Color) -> void :
	var d: Vector2 = p1 - p0
	var ln: float = d.length()
	if ln < 0.05:
		return
	var g := Node3D.new()
	g.position = Vector3((p0.x + p1.x) * 0.5, 0, (p0.y + p1.y) * 0.5)
	g.rotation.y = atan2( - d.y, d.x)
	parent.add_child(g)
	var mi := box(g, Vector3(ln + 0.35, 0.02, w), Vector3(0, y, 0), c)

	var jt: float = fmod(absf(p0.x * 37.1 + p0.y * 91.7), 1.0)
	var cc := Color(c.r * (0.93 + jt * 0.14), c.g * (0.93 + jt * 0.14), c.b * (0.93 + jt * 0.14))
	mi.material_override = _mat_road(cc)


func _road_pair(parent: Node3D, pts: PackedVector2Array, w: float) -> void :

	if pts.size() < 2:
		return
	_road_strip(parent, pts, w + 1.25, 0.02, Color(0.43, 0.42, 0.39))
	_road_strip(parent, pts, w, 0.03, Color(0.39, 0.392, 0.388))


func _seed_sector_roads(parent: Node3D) -> void :
	for S in districts:
		var ang: float = float(S["ang"])
		var sp: float = float(S["sp"])
		var rw: float = float(S["rw"])
		var r_out: float = float(S["r_out"])
		var ux := Vector2(cos(ang), sin(ang))
		var vx := Vector2( - sin(ang), cos(ang))
		var nk: int = int(ceil(r_out / sp))

		var lrng := RandomNumberGenerator.new()
		lrng.seed = int(abs(ang * 977.0 + sp * 31.0 + r_out * 7.0))
		for k in range( - nk, nk + 1):
			var wu: float = rw * lrng.randf_range(0.85, 1.3)
			var wv: float = rw * lrng.randf_range(0.85, 1.3)
			if lrng.randf() > 0.16 or k == 0:
				_draw_sector_street(parent, S, ux, vx, k * sp, true, r_out, wu)
			if lrng.randf() > 0.16 or k == 0:
				_draw_sector_street(parent, S, ux, vx, k * sp, false, r_out, wv)


func _draw_sector_street(parent: Node3D, S: Dictionary, ux: Vector2, vx: Vector2, fix: float, along_v: bool, r_out: float, rw: float) -> void :
	var sp: float = float(S["sp"])

	var samp := 3.0
	var t: float = - r_out
	var n_ok := 0
	var run: PackedVector2Array = PackedVector2Array()
	while t <= r_out + 0.01:
		var p: Vector2
		if along_v:
			p = ux * fix + vx * t
		else:
			p = vx * fix + ux * t
		var ok: bool = _in_sector(p, S) and ( not _point_in_river(p) or _on_bridge_at(p))
		if ok:
			n_ok += 1
			run.append(p)
		elif run.size() > 0:
			if run.size() >= 2:
				_road_pair(parent, run, rw)
			run = PackedVector2Array()
		t += samp
	if run.size() >= 2:
		_road_pair(parent, run, rw)

	var k0: int = int(floor( - r_out / sp))
	var k1: int = int(ceil(r_out / sp))
	var dirv: Vector2 = vx if along_v else ux
	for k in range(k0, k1):
		var mc: float = (float(k) + 0.5) * sp
		if mc < - r_out or mc > r_out:
			continue
		var pc: Vector2
		if along_v:
			pc = ux * fix + vx * mc
		else:
			pc = vx * fix + ux * mc
		if not _in_sector(pc, S):
			continue
		if _point_in_river(pc) and not _on_bridge_at(pc):
			continue
		var hg := Node3D.new()
		hg.position = Vector3(pc.x, 0, pc.y)
		hg.rotation.y = atan2(dirv.y, dirv.x)
		parent.add_child(hg)
		box(hg, Vector3(2.6, 0.008, 0.17), Vector3(0, 0.041, 0), Color(0.32, 0.31, 0.27))


func _dry_pos(p: Vector3) -> Vector3:
	# 落在河里就横着挪到岸上（桥上的不动）
	if not _in_river(p):
		return p
	var cxr: float = _river_cx(p.z)
	var half: float = _river_w(p.z) * 0.5 + 1.2
	var dir: float = 1.0 if p.x >= cxr else -1.0
	return Vector3(cxr + dir * half, p.y, p.z)


func _dir_clear(p: Vector3, dir: Vector3, dist: float) -> bool:
	var q: Vector3 = p + Vector3(dir.x, 0.0, dir.z).normalized() * dist
	if _in_river(q):
		return false
	var a: Vector3 = _avoid_buildings(q)
	if a.distance_to(q) >= 0.06:
		return false
	var w2: Vector3 = _slide_walls(q, 0.45)
	return w2.distance_to(q) < 0.06


func _free_at(q: Vector3) -> bool:
	if _in_river(q):
		return false
	if _avoid_buildings(q).distance_to(q) >= 0.05:
		return false
	if _slide_walls(q, 0.30).distance_to(q) >= 0.05:
		return false
	return true


func _push_out_bld(p: Vector3) -> Vector3 :
	var near: Array = _bld_query(p, 16.0)
	if near.is_empty():
		return p
	for _pass in range(4):
		var moved := false
		for b in near:
			var bp: Vector3 = b["pos"]
			var rad: float = float(b["rad"])
			var fx: float = float(b.get("fx", 0.0))
			var fz: float = float(b.get("fz", 0.0))
			if fx > 0.2 and fz > 0.2:
				var ex: float = minf(fx + 0.05, rad * 0.95) + 0.55
				var ez: float = minf(fz + 0.05, rad * 0.95) + 0.55
				var ddx: float = p.x - bp.x
				var ddz: float = p.z - bp.z
				if absf(ddx) < ex and absf(ddz) < ez:
					var ox: float = ex - absf(ddx)
					var oz: float = ez - absf(ddz)
					if ox <= oz:
						p.x = bp.x + ( - ex if ddx < 0.0 else ex )
					else:
						p.z = bp.z + ( - ez if ddz < 0.0 else ez )
					moved = true
			else:
				var dv := Vector2(p.x - bp.x, p.z - bp.z)
				var r2: float = rad + 0.55
				if dv.length() < r2:
					var u2: Vector2 = dv.normalized() if dv.length() > 0.01 else Vector2(1.0, 0.0)
					p.x = bp.x + u2.x * r2
					p.z = bp.z + u2.y * r2
					moved = true
		if not moved:
			break
	return p


func _escape_step(p: Vector3, goal: Vector3) -> Vector3:
	# 卡死兜底：朝四周按 0.55 米探一圈，找一个"真的站得下"的落脚点挪过去。
	# 走不动的时候这一步能保证人一定会动，不会出现"站在空地上一动不动"。
	var to_g := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
	var base: float = atan2(to_g.x, to_g.z)
	var tg := to_g.normalized() if to_g.length() > 0.01 else Vector3.FORWARD
	var best := Vector3.ZERO
	var best_s := -9.0
	for k3 in range(-8, 9):
		var ang: float = base + float(k3) * (TAU / 16.0)
		var cand: Vector3 = p + Vector3(sin(ang), 0.0, cos(ang)) * 0.55
		if not _free_at(cand):
			continue
		var sc: float = Vector3(sin(ang), 0.0, cos(ang)).dot(tg)
		if sc > best_s:
			best_s = sc
			best = cand
	return best


func _steer_dir(p: Vector3, goal: Vector3, prev: Vector3 = Vector3.ZERO) -> Vector3:
	# 绕障：从"正对目标"开始按固定一侧扫出去，找到第一个能落脚的方向。
	# 固定一侧（而不是每帧挑最优）很关键——否则会在障碍前左右横跳，看起来就是原地抖。
	var to_g := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
	if to_g.length() < 0.05:
		return Vector3.ZERO
	# 自己已经站在"格子判定为墙里"的位置（格子是 1.6 米粗格，贴墙站就会这样）：
	# 这时候不能再拿格子去判方向，直接朝目标走，由楼体推挤去修正
	var side := 1.0
	if prev.length() > 0.01:
		var cross: float = prev.x * to_g.z - prev.z * to_g.x
		if cross < 0.0:
			side = -1.0
	var base: float = atan2(to_g.x, to_g.z)
	var probe: float = maxf(0.85, nav_cell * 0.55)
	for k2 in range(0, 9):
		for sgn in ([side, -side] if k2 > 0 else [1.0]):
			var ang: float = base + float(k2) * (TAU / 16.0) * sgn
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			if not _dir_clear(p, dir, probe):
				continue
			if not _dir_clear(p, dir, probe * 1.7):
				continue
			return dir
	return Vector3.ZERO


func _water_step(frm: Vector3, to: Vector3) -> Vector3:
	# 人不能走进河里（桥上例外）：会被河沿挡住，或者沿河岸滑
	if _in_river(frm) or _in_river(to):
		if _in_river(frm):
			return to
		var ax := Vector3(to.x, frm.y, frm.z)
		if not _in_river(ax):
			return ax
		var az := Vector3(frm.x, frm.y, to.z)
		if not _in_river(az):
			return az
		return frm
	return to


func _in_river(p: Vector3) -> bool:
	if not river_on:
		return false
	if _on_bridge_at(Vector2(p.x, p.z)):
		return false
	var cxr: float = _river_cx(p.z)
	return absf(p.x - cxr) < _river_w(p.z) * 0.5


func _river_cx(z: float) -> float:
	return river_base + sin(z * 0.042 + river_ph1) * river_amp1 + sin(z * 0.013 + river_ph2) * river_amp2

func _river_w(z: float) -> float:
	return river_wid + sin(z * 0.035 + river_ph2) * 4.0

func _on_bridge_at(p: Vector2) -> bool:

	for br in river_bridges:
		var ang: float = float(br["ang"])
		var vx: float = p.x - float(br["x"])
		var vz: float = p.y - float(br["z"])
		var lon: float = vx * cos(ang) + vz * sin(ang)
		var lat: float = - vx * sin(ang) + vz * cos(ang)
		if abs(lat) <= 3.6 and abs(lon) <= float(br["span"]) * 0.5:
			return true
	return false

func _near_diag(p: Vector2) -> float:

	var dx: float = cos(diag_ang)
	var dz: float = sin(diag_ang)
	var vx: float = p.x - diag_cx
	var vz: float = p.y - diag_cz
	return abs(vx * dz - vz * dx)

func _near_ring(p: Vector2) -> float:
	return abs(Vector2(p.x - ring_c.x, p.y - ring_c.y).length() - ring_r)

func _seed_river(parent: Node3D, extent: float, srng: RandomNumberGenerator, pitch: float) -> void :
	river_on = true
	river_amp1 = srng.randf_range(9.0, 17.0)
	river_amp2 = srng.randf_range(14.0, 26.0)
	river_ph1 = srng.randf_range(0.0, TAU)
	river_ph2 = srng.randf_range(0.0, TAU)
	river_wid = srng.randf_range(13.0, 19.0)

	river_base = 0.0
	for attempt in range(6):
		river_base = srng.randf_range(-52.0, 52.0)
		if abs(_river_cx(0.0)) >= 34.0 and abs(_river_cx(-34.0)) >= 28.0 and abs(_river_cx(34.0)) >= 28.0:
			break
	river_pts.clear()
	river_bridges.clear()

	var bz_list: Array = [
		round(srng.randf_range(-118.0, -84.0) / pitch) * pitch, 
		round(srng.randf_range(-56.0, -20.0) / pitch) * pitch, 
		round(srng.randf_range(24.0, 92.0) / pitch) * pitch, 
	]

	var step := 2.0
	var z0 := - extent - 20.0
	var z_end := extent + 20.0
	while z0 < z_end:
		var z1: float = min(z0 + step, z_end)
		var cx0: float = _river_cx(z0)
		var cx1: float = _river_cx(z1)
		var w0: float = _river_w((z0 + z1) * 0.5)
		var mid := Vector2((cx0 + cx1) * 0.5, (z0 + z1) * 0.5)
		var ddx: float = cx1 - cx0
		var ddz: float = z1 - z0
		var L: float = sqrt(ddx * ddx + ddz * ddz)
		var g := Node3D.new()
		g.position = Vector3(mid.x, 0, mid.y)
		g.rotation.y = atan2(ddx, ddz)
		parent.add_child(g)
		var slen: float = L + 0.5
		river_pts.append({"p": mid, "w": w0})

		box(g, Vector3(w0 + 1.2, 0.01, slen + 0.5), Vector3(0, 0.005, 0), Color(0.1, 0.13, 0.13))

		box(g, Vector3(3.4, 0.01, slen + 0.4), Vector3( - (w0 * 0.5 + 1.7), 0.015, 0), Color(0.24, 0.23, 0.19))
		box(g, Vector3(3.4, 0.01, slen + 0.4), Vector3(w0 * 0.5 + 1.7, 0.015, 0), Color(0.24, 0.23, 0.19))

		box(g, Vector3(w0, 0.01, slen + 0.3), Vector3(0, 0.038, 0), Color(0.095, 0.25, 0.3), 0.02)
		z0 = z1

	water_zones.clear()
	for i in range(0, river_pts.size(), 2):
		water_zones.append({"c": river_pts[i]["p"], "r": float(river_pts[i]["w"]) * 0.5 + 2.0})

	for i in range(0, river_pts.size(), 3):
		var rp: Dictionary = river_pts[i]
		if srng.randf() < 0.45:
			continue
		var side: float = 1.0 if srng.randf() < 0.5 else -1.0
		var rx: float = rp["p"].x + side * (float(rp["w"]) * 0.5 + srng.randf_range(0.8, 3.0))
		var rz: float = rp["p"].y + srng.randf_range(-1.2, 1.2)
		var r0: float = srng.randf_range(0.3, 0.9)
		box(parent, Vector3(r0, r0 * 0.6, r0), Vector3(rx, r0 * 0.3, rz), Color(0.3, 0.31, 0.3))

	for bz in bz_list:
		var bx: float = _river_cx(float(bz))
		var bspan: float = _river_w(float(bz)) + 9.0
		river_bridges.append({"x": bx, "z": float(bz), "ang": 0.0, "span": bspan})
		_seed_bridge(parent, bx, float(bz), 0.0, bspan)

func _seed_bridge(parent: Node3D, xc: float, zc: float, ang: float, span: float) -> void :
	var g := Node3D.new()
	g.position = Vector3(xc, 0, zc)
	g.rotation.y = - ang
	parent.add_child(g)

	box(g, Vector3(span, 0.05, 6.9), Vector3(0, 0.07, 0), Color(0.15, 0.15, 0.155))

	var segn := 3
	var seg_len: float = span / float(segn)
	for i in range(segn):
		var sx: float = - span * 0.5 + seg_len * (float(i) + 0.5)
		box(g, Vector3(seg_len - 0.14, 0.08, 6.8), Vector3(sx, 0.11, 0), Color(0.235, 0.23, 0.22))
		box(g, Vector3(seg_len - 0.14, 0.02, 0.2), Vector3(sx, 0.165, 0), Color(0.42, 0.39, 0.32))

	for side in [-1.0, 1.0]:
		box(g, Vector3(2.4, 0.5, 7.8), Vector3(side * (span * 0.5 - 0.3), 0.25, 0), Color(0.29, 0.285, 0.275))

	for side in [-3.3, 3.3]:
		box(g, Vector3(span, 0.09, 0.26), Vector3(0, 0.6, side), Color(0.42, 0.41, 0.38))
		var npost: int = int(span / 2.2)
		for pi in range(npost + 1):
			var px: float = - span * 0.5 + float(pi) * span / max(1.0, float(npost))
			box(g, Vector3(0.2, 0.58, 0.2), Vector3(px, 0.36, side), Color(0.36, 0.355, 0.33))

	for side in [-0.28, 0.28]:
		box(g, Vector3(1.6, 0.9, 1.6), Vector3(span * side, -0.2, 0), Color(0.27, 0.27, 0.26))

func _add_diag_bridge(parent: Node3D, extent: float) -> void :

	var t := - extent
	while t <= extent:
		var px: float = diag_cx + cos(diag_ang) * t
		var pz: float = diag_cz + sin(diag_ang) * t
		if abs(px - _river_cx(pz)) < _river_w(pz) * 0.5:
			var bspan: float = _river_w(pz) + 11.0
			river_bridges.append({"x": px, "z": pz, "ang": diag_ang, "span": bspan})
			_seed_bridge(parent, px, pz, diag_ang, bspan)
			return
		t += 2.0


func _point_on_ring_center(p: Vector2) -> bool:
	if abs(p.distance_to(ring_c) - ring_r) < 0.7 or abs(p.distance_to(ring_c) - ring2_r) < 0.7:
		return true
	return false


func _point_on_radial_center(p: Vector2) -> bool:
	for rd in radial_roads:
		var ang: float = float(rd["ang"])
		var c0 := Vector2(float(rd["cx"]), float(rd["cz"]))
		var dvec := Vector2(cos(ang), sin(ang))
		var rel: Vector2 = p - c0
		var proj: float = rel.dot(dvec)
		var closest: Vector2 = c0 + dvec * proj
		if p.distance_to(closest) < 0.7:
			return true
	return false



func _dist_to_sector_road_center(p: Vector2) -> float:
	var best := 999.0
	for S in districts:
		if not _in_sector(p, S):
			continue
		var ang: float = float(S["ang"])
		var ux := Vector2(cos(ang), sin(ang))
		var vx := Vector2( - sin(ang), cos(ang))
		var sp: float = float(S["sp"])
		var r_out: float = float(S["r_out"])
		var nk: int = int(ceil(r_out / sp))
		for k in range( - nk, nk + 1):
			var fixv: float = k * sp
			var relv: Vector2 = p - ux * fixv
			if abs(relv.dot(vx)) <= r_out:
				best = min(best, abs(relv.dot(ux)))
			var relu: Vector2 = p - vx * fixv
			if abs(relu.dot(ux)) <= r_out:
				best = min(best, abs(relu.dot(vx)))
	return best


func _seed_radial_roads(parent: Node3D, extent: float) -> void :

	for rd in radial_roads:
		var ang: float = float(rd["ang"])
		var w: float = float(rd["w"])
		var c0 := Vector2(float(rd["cx"]), float(rd["cz"]))
		var dvec := Vector2(cos(ang), sin(ang))
		var perp := Vector2( - sin(ang), cos(ang))
		var samp := 3.0
		var t: float = - extent
		var run: PackedVector2Array = PackedVector2Array()
		while t <= extent + 0.01:
			var p: Vector2 = c0 + dvec * t + perp * (sin(t * 0.02 + ang) * 2.2)
			var ok: bool = ( not _point_in_river(p)) or _on_bridge_at(p)
			if ok:
				run.append(p)
			elif run.size() > 0:
				if run.size() >= 2:
					_road_pair(parent, run, w)
				run = PackedVector2Array()
			t += samp
		if run.size() >= 2:
			_road_pair(parent, run, w)

		var t2: float = - extent + 6.0
		while t2 < extent:
			var pc: Vector2 = c0 + dvec * t2 + perp * (sin(t2 * 0.02 + ang) * 2.2)
			var over: bool = _dist_to_sector_road_center(pc) <= 4.0 or _point_on_ring_center(pc)
			if not over and ( not _point_in_river(pc) or _on_bridge_at(pc)):
				var hg := Node3D.new()
				hg.position = Vector3(pc.x, 0, pc.y)
				hg.rotation.y = ang
				parent.add_child(hg)
				box(hg, Vector3(2.5, 0.008, 0.18), Vector3(0, 0.041, 0), Color(0.46, 0.45, 0.4))
			t2 += 9.0


func _seed_ring_roads(parent: Node3D) -> void :
	_seed_one_ring(parent, ring_c, ring_r, ring_w)
	_seed_one_ring(parent, ring_c, ring2_r, ring2_w)


func _seed_one_ring(parent: Node3D, c: Vector2, r: float, w: float) -> void :

	var steps := 180
	var run: PackedVector2Array = PackedVector2Array()
	for k in range(steps + 1):
		var a: float = TAU * float(k) / float(steps)
		var p: Vector2 = c + Vector2(cos(a), sin(a)) * r
		var ok: bool = ( not _point_in_river(p)) or _on_bridge_at(p)
		if ok:
			run.append(p)
		elif run.size() > 0:
			if run.size() >= 2:
				_road_pair(parent, run, w)
			run = PackedVector2Array()
	if run.size() >= 2:
		_road_pair(parent, run, w)

	var k2 := 0
	while k2 < steps:
		var a2: float = TAU * (float(k2) + 0.5) / float(steps)
		var pc: Vector2 = c + Vector2(cos(a2), sin(a2)) * r
		if _dist_to_sector_road_center(pc) > 4.0 and not _point_on_radial_center(pc) and ( not _point_in_river(pc) or _on_bridge_at(pc)):
			var hg := Node3D.new()
			hg.position = Vector3(pc.x, 0, pc.y)
			hg.rotation.y = - PI * 0.5 - a2
			parent.add_child(hg)
			box(hg, Vector3(2.5, 0.008, 0.17), Vector3(0, 0.041, 0), Color(0.46, 0.45, 0.4))
		k2 += 5


func _add_radial_bridges(parent: Node3D, extent: float) -> void :

	for rd in radial_roads:
		var ang: float = float(rd["ang"])
		var c0 := Vector2(float(rd["cx"]), float(rd["cz"]))
		var dvec := Vector2(cos(ang), sin(ang))
		var perp := Vector2( - sin(ang), cos(ang))
		var t := - extent
		while t <= extent:
			var p: Vector2 = c0 + dvec * t + perp * (sin(t * 0.02 + ang) * 2.2)
			if _point_in_river(p):
				if not _on_bridge_at(p):
					var bspan: float = _river_w(p.y) + 11.0
					river_bridges.append({"x": p.x, "z": p.y, "ang": ang, "span": bspan})
					_seed_bridge(parent, p.x, p.y, ang, bspan)
				break
			t += 2.0


func _gen_seed_city(seed: int) -> void :
	_show_loading("正在生成随机地图 …")
	await get_tree().process_frame
	var srng := RandomNumberGenerator.new()
	srng.seed = seed
	var pitch: float = srng.randf_range(24.0, 30.0)
	var extent := 430.0
	map_pitch = pitch

	var ground := box(world_root, Vector3(3000, 1, 3000), Vector3(0, -0.56, 0), Color(0.165, 0.155, 0.14))
	ground.material_override = _mat_ground_surface(Color(0.165, 0.155, 0.14), 0.36, 0.05, float(seed))
	_ground_node = ground
	var city_root := Node3D.new()
	city_root.name = "SeedCity"
	world_root.add_child(city_root)

	ring_c = Vector2(srng.randf_range(-14.0, 14.0), srng.randf_range(-14.0, 14.0))
	ring_r = srng.randf_range(42.0, 58.0)
	ring_w = srng.randf_range(8.0, 10.0)
	ring2_r = srng.randf_range(150.0, 185.0)
	ring2_w = srng.randf_range(5.5, 7.0)

	radial_roads.clear()
	var nrad := 5
	for ri in range(nrad):
		var a0: float = TAU * ri / nrad + srng.randf_range(-0.18, 0.18)
		radial_roads.append({
			"ang": a0, 
			"cx": ring_c.x, 
			"cz": ring_c.y, 
			"w": srng.randf_range(9.0, 12.0), 
		})

	diag_ang = float(radial_roads[0]["ang"])
	diag_cx = ring_c.x
	diag_cz = ring_c.y
	diag_w = float(radial_roads[0]["w"])
	_set_load_progress(0.1, "铺设地形 …")
	await get_tree().process_frame

	_seed_river(city_root, extent, srng, pitch)
	_set_load_progress(0.22, "开挖河道 …")
	await get_tree().process_frame

	_build_sectors(extent, srng)
	_set_load_progress(0.34, "规划街区 …")
	await get_tree().process_frame

	var road_root := Node3D.new()
	road_root.name = "Roads"
	city_root.add_child(road_root)

	_seed_radial_roads(road_root, extent)
	_seed_ring_roads(road_root)
	_set_load_progress(0.5, "修筑道路 …")
	await get_tree().process_frame

	_add_radial_bridges(road_root, extent)

	if not OS.has_environment("NOSTREET"):
		_seed_sector_roads(road_root)
	if OS.has_environment("RDBG"):
		var n0 := 0
		for mi in road_root.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			var gp: Vector3 = mm.global_position
			if Vector2(gp.x - 60.0, gp.z - 60.0).length() < 26.0:
				print("RD pos=", gp, " size=", (mm.mesh as BoxMesh).size if mm.mesh is BoxMesh else Vector3.ZERO, " rot=", mm.rotation.y)
				n0 += 1
				if n0 > 14:
					break
		print("RD total near")

	var road_combined: Node3D = _combine_static(road_root)
	var old_road: Node = road_root
	if road_combined != old_road:
		city_root.add_child(road_combined)
		old_road.queue_free()
	_set_load_progress(0.64, "架设桥梁 …")
	await get_tree().process_frame

	if not OS.has_environment("NOBLD"):
		_seed_district_buildings(city_root, srng)
	_seed_outskirts(city_root)
	_set_load_progress(0.79, "建造楼房 …")
	await get_tree().process_frame
	nav_dirty = true
	_nav_rebuild()
	_set_load_progress(0.89, "生成寻路网格 …")
	await get_tree().process_frame
	await _scatter_ground_props(world_root, seed + 101)
	_scatter_vegetation(world_root, seed + 555)
	_set_load_progress(0.95, "布置场景 …")
	await get_tree().process_frame
	await _scatter_road_vehicles(seed + 202)
	_set_load_progress(1.0, "完成")
	_hide_loading()

const LOW_MODELS: Array = [
	"res://models/city/building-a.glb", "res://models/city/building-b.glb", 
	"res://models/city/building-c.glb", "res://models/city/building-d.glb", 
	"res://models/city/building-e.glb", "res://models/city/building-f.glb", 
	"res://models/city/building-g.glb", "res://models/city/building-h.glb", 
	"res://models/city/building-i.glb", "res://models/city/building-j.glb", 
	"res://models/city/building-k.glb", "res://models/city/building-l.glb", 
	"res://models/city/building-m.glb", "res://models/city/building-n.glb", 
]
const HIGH_MODELS: Array = [
	"res://models/city/building-skyscraper-a.glb", "res://models/city/building-skyscraper-b.glb", 
	"res://models/city/building-skyscraper-c.glb", "res://models/city/building-skyscraper-d.glb", 
	"res://models/city/building-skyscraper-e.glb", 
]


func _ruin_box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot
	parent.add_child(mi)
	return mi


func _scatter_vegetation(parent: Node3D, sd: int) -> void :

	var rng2 := RandomNumberGenerator.new()
	rng2.seed = sd
	var rad_lim: float = 430.0

	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	for k in range(3):
		var ang: float = TAU * float(k) / 3.0 + 0.3
		var dx: float = cos(ang) * 0.28
		var dz: float = sin(ang) * 0.28
		tv.append(Vector3( - dx, 0.0, - dz))
		tv.append(Vector3(dx, 0.0, dz))
		tv.append(Vector3(dx * 0.25 + 0.06, 1.0, dz * 0.25))
		for i in range(3):
			tn.append(Vector3(dx, 0.5, dz).normalized())
	var tm := ArrayMesh.new()
	var ta: Array = []
	ta.resize(Mesh.ARRAY_MAX)
	ta[Mesh.ARRAY_VERTEX] = tv
	ta[Mesh.ARRAY_NORMAL] = tn
	tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ta)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.24, 0.33, 0.17)
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.roughness = 1.0
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.use_colors = true
	gmm.mesh = tm

	var bush_mesh := BoxMesh.new()
	bush_mesh.size = Vector3(1.0, 0.8, 1.0)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.155, 0.225, 0.135)
	bm.roughness = 1.0
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = bush_mesh

	var gts: Array = []
	var gcs: Array = []
	var bts: Array = []
	var tries := 0
	while (gts.size() < 6000 or bts.size() < 1200) and tries < 60000:
		tries += 1
		var ang2: float = rng2.randf_range(0.0, TAU)
		var rr: float = sqrt(rng2.randf()) * rad_lim
		var q := Vector2(cos(ang2) * rr, sin(ang2) * rr)
		if _point_in_river(q) and not _on_bridge_at(q):
			continue
		if _on_arterial(q, 2.2):
			continue
		if _dist_to_sector_road_center(q) < 3.0:
			continue
		var bad := false
		for b in buildings:
			var bp: Vector3 = b["pos"]
			var br: float = float(b["rad"])
			if Vector2(q.x - bp.x, q.y - bp.z).length() < br * 0.78:
				bad = true
				break
		if bad:
			continue
		if gts.size() < 6000 and rng2.randf() < 0.82:
			var n2 := rng2.randi_range(1, 3)
			for i2 in range(n2):
				var off := Vector2(rng2.randf_range(-1.1, 1.1), rng2.randf_range(-1.1, 1.1))
				var h: float = rng2.randf_range(0.28, 0.62)
				var sc: float = rng2.randf_range(0.6, 1.25)
				var bs := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc, h, sc))
				gts.append(Transform3D(bs, Vector3(q.x + off.x, 0.02, q.y + off.y)))
				var gv: float = rng2.randf_range(0.72, 1.15)
				gcs.append(Color(0.22 * gv, 0.31 * gv, 0.15 * gv))
		elif bts.size() < 1200:
			var sc2: float = rng2.randf_range(0.9, 1.8)
			var bs2 := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc2, sc2 * rng2.randf_range(0.7, 1.1), sc2))
			bts.append(Transform3D(bs2, Vector3(q.x, 0.36 * sc2, q.y)))

	for S in districts:
		var ang3: float = float(S["ang"])
		var sp3: float = float(S["sp"])
		var rw3: float = float(S["rw"])
		var ro3: float = float(S["r_out"])
		var ux3 := Vector2(cos(ang3), sin(ang3))
		var vx3 := Vector2( - sin(ang3), cos(ang3))
		var nk3: int = int(ceil(ro3 / sp3))
		for k in range( - nk3, nk3 + 1):
			for dirn in [true, false]:
				var t3: float = - ro3
				while t3 <= ro3:
					var pc: Vector2 = (ux3 * (k * sp3) + vx3 * t3) if dirn else (vx3 * (k * sp3) + ux3 * t3)
					if _in_sector(pc, S) and not _point_in_river(pc):
						var nrm: Vector2 = (vx3 if dirn else ux3)
						for side2 in [-1.0, 1.0]:
							if rng2.randf() < 0.45:
								continue
							var base: Vector2 = pc + nrm * side2 * (rw3 * 0.5 + rng2.randf_range(1.0, 2.2))
							var skipb := false
							for b3 in buildings:
								var bp4: Vector3 = b3["pos"]
								if Vector2(base.x - bp4.x, base.y - bp4.z).length() < float(b3["rad"]) * 0.8:
									skipb = true
									break
							if skipb:
								continue
							var h3: float = rng2.randf_range(0.35, 0.75)
							var sc3: float = rng2.randf_range(0.7, 1.3)
							var bs3 := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc3, h3, sc3))
							gts.append(Transform3D(bs3, Vector3(base.x, 0.022, base.y)))
							var gv3: float = rng2.randf_range(0.75, 1.1)
							gcs.append(Color(0.23 * gv3, 0.32 * gv3, 0.16 * gv3))
					t3 += 3.2
	gmm.instance_count = gts.size()
	for i3 in range(gts.size()):
		gmm.set_instance_transform(i3, gts[i3])
		gmm.set_instance_color(i3, gcs[i3])
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gmm
	gi.material_override = gm
	gi.name = "GrassTufts"
	parent.add_child(gi)
	bmm.instance_count = bts.size()
	for i4 in range(bts.size()):
		bmm.set_instance_transform(i4, bts[i4])
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = bmm
	bi.material_override = bm
	bi.name = "Bushes"
	parent.add_child(bi)



func _scatter_veg_osm(parent: Node3D, segs: Array) -> void :
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 4242 + int(absf(map_lat) * 1000.0) + int(absf(map_lon) * 1000.0)
	var lim: float = max(220.0, map_size_m * 0.52)

	var bg := {}
	var BC := 26.0
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var br: float = float(b["rad"])
		var kx0: int = int(floor(bp.x / BC))
		var kz0: int = int(floor(bp.z / BC))
		var nc: int = int(ceil(br / BC)) + 1
		for cx in range(kx0 - nc, kx0 + nc + 1):
			for cz in range(kz0 - nc, kz0 + nc + 1):
				var kk := Vector2i(cx, cz)
				if not bg.has(kk):
					bg[kk] = []
				bg[kk].append([Vector2(bp.x, bp.z), br])

	var rg := {}
	var RC := 34.0
	for si in range(segs.size()):
		var sg: Array = segs[si]
		var sa: Vector2 = sg[0]
		var sb: Vector2 = sg[1]
		var lo := Vector2i(int(floor(min(sa.x, sb.x) / RC)), int(floor(min(sa.y, sb.y) / RC)))
		var hi := Vector2i(int(floor(max(sa.x, sb.x) / RC)), int(floor(max(sa.y, sb.y) / RC)))
		for gx in range(lo.x, hi.x + 1):
			for gz in range(lo.y, hi.y + 1):
				var kk2 := Vector2i(gx, gz)
				if not rg.has(kk2):
					rg[kk2] = []
				rg[kk2].append(si)

	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	for k in range(3):
		var ang: float = TAU * float(k) / 3.0 + 0.3
		var dx: float = cos(ang) * 0.3
		var dz: float = sin(ang) * 0.3
		tv.append(Vector3( - dx, 0.0, - dz))
		tv.append(Vector3(dx, 0.0, dz))
		tv.append(Vector3(dx * 0.25 + 0.06, 1.0, dz * 0.25))
		for i in range(3):
			tn.append(Vector3(dx, 0.5, dz).normalized())
	var tm := ArrayMesh.new()
	var ta: Array = []
	ta.resize(Mesh.ARRAY_MAX)
	ta[Mesh.ARRAY_VERTEX] = tv
	ta[Mesh.ARRAY_NORMAL] = tn
	tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ta)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.235, 0.325, 0.165)
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.roughness = 1.0
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.use_colors = true
	gmm.mesh = tm
	var bush_mesh := BoxMesh.new()
	bush_mesh.size = Vector3(1.0, 0.8, 1.0)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.15, 0.22, 0.13)
	bm.roughness = 1.0
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.mesh = bush_mesh
	var gts: Array = []
	var gcs: Array = []
	var bts: Array = []

	var tries := 0
	while (gts.size() < 5200 or bts.size() < 900) and tries < 26000:
		tries += 1
		if tries % 1200 == 0:
			await get_tree().process_frame
		var ang2: float = rng2.randf_range(0.0, TAU)
		var rr: float = sqrt(rng2.randf()) * lim
		var q := Vector2(cos(ang2) * rr, sin(ang2) * rr)
		var kq := Vector2i(int(floor(q.x / RC)), int(floor(q.y / RC)))
		var hit := false
		if rg.has(kq):
			for si in rg[kq]:
				var sg3: Array = segs[si]
				var a3: Vector2 = sg3[0]
				var b3: Vector2 = sg3[1]
				var ab3 := b3 - a3
				var t3: float = clampf((q - a3).dot(ab3) / max(1e-05, ab3.length_squared()), 0.0, 1.0)
				if (q - (a3 + ab3 * t3)).length() < float(sg3[2]) * 0.5 + 1.1:
					hit = true
					break
		if hit:
			continue
		var kqb := Vector2i(int(floor(q.x / BC)), int(floor(q.y / BC)))
		for cx in range(kqb.x - 1, kqb.x + 2):
			for cz in range(kqb.y - 1, kqb.y + 2):
				var kk4 := Vector2i(cx, cz)
				if not bg.has(kk4):
					continue
				for rec in bg[kk4]:
					if q.distance_to(Vector2(rec[0])) < float(rec[1]) * 0.9 + 1.0:
						hit = true
						break
				if hit:
					break
			if hit:
				break
		if hit:
			continue
		if gts.size() < 5200 and rng2.randf() < 0.8:
			var n2: int = rng2.randi_range(1, 3)
			for i2 in range(n2):
				var off := Vector2(rng2.randf_range(-1.4, 1.4), rng2.randf_range(-1.4, 1.4))
				var h: float = rng2.randf_range(0.28, 0.62)
				var sc: float = rng2.randf_range(0.6, 1.25)
				var bs := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc, h, sc))
				gts.append(Transform3D(bs, Vector3(q.x + off.x, 0.022, q.y + off.y)))
				var gv: float = rng2.randf_range(0.72, 1.12)
				gcs.append(Color(0.22 * gv, 0.31 * gv, 0.15 * gv))
		elif bts.size() < 900:
			var sc2: float = rng2.randf_range(0.9, 1.8)
			var bs2 := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc2, sc2 * rng2.randf_range(0.7, 1.1), sc2))
			bts.append(Transform3D(bs2, Vector3(q.x, 0.36 * sc2, q.y)))

	var step_i: int = 1 if segs.size() < 900 else 2
	var si2 := 0
	while si2 < segs.size():
		if si2 % 400 == 0:
			await get_tree().process_frame
		var sg4: Array = segs[si2]
		si2 += step_i
		var a4: Vector2 = sg4[0]
		var b4: Vector2 = sg4[1]
		var w4: float = float(sg4[2])
		var ab4 := b4 - a4
		var ln: float = ab4.length()
		if ln < 3.0:
			continue
		var dirn := ab4 / ln
		var nrm := Vector2( - dirn.y, dirn.x)
		var t4 := 0.0
		while t4 <= ln:
			var pc: Vector2 = a4 + dirn * t4
			if pc.length() < lim + 30.0:
				for side4 in [-1.0, 1.0]:
					if rng2.randf() < 0.42:
						continue
					var base: Vector2 = pc + nrm * side4 * (w4 * 0.5 + rng2.randf_range(0.85, 2.1))
					if gts.size() < 9000:
						var h4: float = rng2.randf_range(0.32, 0.72)
						var sc4: float = rng2.randf_range(0.65, 1.25)
						var bs4 := Basis(Vector3.UP, rng2.randf_range(0.0, TAU)).scaled(Vector3(sc4, h4, sc4))
						gts.append(Transform3D(bs4, Vector3(base.x, 0.022, base.y)))
						var gv4: float = rng2.randf_range(0.72, 1.1)
						gcs.append(Color(0.23 * gv4, 0.32 * gv4, 0.16 * gv4))
			t4 += 2.6
	gmm.instance_count = gts.size()
	for i5 in range(gts.size()):
		gmm.set_instance_transform(i5, gts[i5])
		gmm.set_instance_color(i5, gcs[i5])
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = gmm
	gi.material_override = gm
	gi.name = "GrassTufts"
	parent.add_child(gi)
	bmm.instance_count = bts.size()
	for i6 in range(bts.size()):
		bmm.set_instance_transform(i6, bts[i6])
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = bmm
	bi.material_override = bm
	bi.name = "Bushes"
	parent.add_child(bi)

func _seed_outskirts(parent: Node3D) -> void :

	var out := Node3D.new()
	out.name = "Outskirts"
	parent.add_child(out)
	var rg := RandomNumberGenerator.new()
	rg.seed = int(map_seed) * 977 + 23
	var step := 30.0
	var r_in := 425.0
	var r_out := 880.0
	var n := int(ceil(r_out / step))
	var bases: Array = [
		Color(0.14, 0.145, 0.148), Color(0.122, 0.127, 0.13), 
		Color(0.155, 0.152, 0.145), Color(0.106, 0.11, 0.116), 
	]
	var mats: Array = []
	for c in bases:
		mats.append(_mat_ruin(c))
		mats.append(_mat_ruin(c.lightened(0.05)))
		mats.append(_mat_ruin(c.darkened(0.1)))
	for ix in range( - n, n):
		for iz in range( - n, n):
			var wx: float = (float(ix) + 0.5) * step + rg.randf_range(-9.0, 9.0)
			var wz: float = (float(iz) + 0.5) * step + rg.randf_range(-9.0, 9.0)
			var d: float = Vector2(wx, wz).length()
			if d < r_in or d > r_out:
				continue
			var wp := Vector2(wx, wz)
			if _point_in_river(wp) or _on_arterial(wp, 1.5):
				continue
			var dens: float = clamp(1.25 - (d - r_in) / 720.0, 0.22, 1.0)
			var m0: Material = mats[rg.randi() % mats.size()]
			var roll: float = rg.randf()
			if roll < 0.24 * dens:

				var fw: float = rg.randf_range(7.0, 13.0)
				var fd: float = rg.randf_range(7.0, 13.0)
				var hh: float = rg.randf_range(3.5, 9.0)
				var t: float = 0.55
				var h1: float = hh * rg.randf_range(0.55, 1.0)
				var h2: float = hh * rg.randf_range(0.45, 1.0)
				var h3: float = hh * rg.randf_range(0.45, 1.0)
				var h4: float = hh * rg.randf_range(0.3, 0.9)
				var rot0: float = rg.randf_range(-0.25, 0.25)
				var ca := cos(rot0)
				var sa := sin(rot0)
				var miss: int = rg.randi_range(0, 2)
				if miss != 0:
					_ruin_box(out, Vector3(fw, h1, t), Vector3(wx, h1 * 0.5, wz) + Vector3( - sa * fd * 0.5, 0, - ca * fd * 0.5), m0, rot0)
				if miss != 1:
					_ruin_box(out, Vector3(fw, h2, t), Vector3(wx, h2 * 0.5, wz) + Vector3(sa * fd * 0.5, 0, ca * fd * 0.5), mats[(mats.find(m0) + 1) % mats.size()], rot0)
				if miss != 2:
					_ruin_box(out, Vector3(t, h3, fd), Vector3(wx, h3 * 0.5, wz) + Vector3( - ca * fw * 0.5, 0, sa * fw * 0.5), m0, rot0)
				_ruin_box(out, Vector3(t, h4, fd), Vector3(wx, h4 * 0.5, wz) + Vector3(ca * fw * 0.5, 0, - sa * fw * 0.5), m0, rot0)

				if rg.randf() < 0.55:
					_ruin_box(out, Vector3(fw * 0.75, 0.32, fd * 0.45), Vector3(wx + rg.randf_range(-1.2, 1.2), 0.2, wz), mats[(mats.find(m0) + 2) % mats.size()], rg.randf() * TAU)
			elif roll < 0.7 * dens:

				var piles: int = rg.randi_range(3, 6)
				for k in range(piles):
					var bw: float = rg.randf_range(1.0, 3.8)
					var bh: float = rg.randf_range(0.2, 1.0)
					var bd: float = rg.randf_range(1.0, 3.8)
					var ox: float = rg.randf_range( - step * 0.42, step * 0.42)
					var oz: float = rg.randf_range( - step * 0.42, step * 0.42)
					_ruin_box(out, Vector3(bw, bh, bd), Vector3(wx + ox, bh * 0.5, wz + oz), m0, rg.randf() * TAU)
			elif roll < 0.82 * dens:

				var ww: float = rg.randf_range(3.0, 8.0)
				var wh: float = rg.randf_range(1.2, 3.4)
				_ruin_box(out, Vector3(ww, wh, 0.45), Vector3(wx, wh * 0.5, wz), mats[(mats.find(m0) + 1) % mats.size()], rg.randf() * TAU)
			else:

				var pw: float = rg.randf_range(6.0, 13.0)
				var pd: float = rg.randf_range(6.0, 13.0)
				_ruin_box(out, Vector3(pw, 0.1, pd), Vector3(wx, 0.03, wz), mats[(mats.find(m0) + 2) % mats.size()], rg.randf_range(-0.2, 0.2))

	var combined := _combine_static(out)
	parent.add_child(combined)
	out.queue_free()


func _seed_district_buildings(parent: Node3D, srng: RandomNumberGenerator) -> void :

	for S in districts:
		var ang: float = float(S["ang"])
		var sp: float = float(S["sp"])
		var rw: float = float(S["rw"])
		var r_out: float = float(S["r_out"])
		var ux := Vector2(cos(ang), sin(ang))
		var vx := Vector2( - sin(ang), cos(ang))
		var nk: int = int(ceil(r_out / sp))
		for iu in range( - nk, nk):
			for iv in range( - nk, nk):
				var luc: float = (iu + 0.5) * sp
				var lvc: float = (iv + 0.5) * sp
				var wc: Vector2 = ux * luc + vx * lvc
				if not _in_sector(wc, S):
					continue
				if _point_in_river(wc):
					continue
				_fill_one_lot(parent, wc, ux, vx, sp, rw, srng)


func _fill_one_lot(parent: Node3D, lc: Vector2, ux: Vector2, vx: Vector2, sp: float, rw: float, srng: RandomNumberGenerator) -> void :
	var d0: float = lc.length()
	var setback: float = rw * 0.5 + 1.6
	var edge: float = sp * 0.5 - setback
	var foot: float = clamp(sp - rw - 2.5, 5.0, 8.0)
	var au: float = atan2(ux.y, ux.x)
	var av: float = atan2(vx.y, vx.x)

	var slots: Array = [
		[lc + vx * edge, au], [lc - vx * edge, au], 
		[lc + ux * edge, av], [lc - ux * edge, av], 
	]
	var nplace: int
	var high_prob: float
	if d0 < 60.0:
		nplace = 3
		high_prob = 0.55
	elif d0 < 165.0:
		nplace = srng.randi_range(1, 2)
		high_prob = 0.18
	else:
		nplace = 1
		high_prob = 0.0

	if d0 >= 165.0 and srng.randf() < 0.4:
		nplace = max(0, nplace - 1)

	for si in range(slots.size() - 1, 0, -1):
		var sj: int = srng.randi_range(0, si)
		var stmp = slots[si]
		slots[si] = slots[sj]
		slots[sj] = stmp
	var take: int = min(nplace, slots.size())
	for i in range(take):
		var wp: Vector2 = slots[i][0]
		var rot: float = slots[i][1] + srng.randf_range(-0.08, 0.08)
		if _point_in_river(wp) or _on_arterial(wp, 1.0):
			continue

		var prad: float = foot * 0.5 + 0.5
		var blocked := false
		for ob in buildings:
			var oc: Vector2 = Vector2(ob["pos"].x, ob["pos"].z)
			if (wp - oc).length() < (prad + float(ob["rad"])) * 0.9:
				blocked = true
				break
		if blocked:
			continue
		var use_high: bool = srng.randf() < high_prob
		var path: String = HIGH_MODELS[srng.randi() % HIGH_MODELS.size()] if use_high else LOW_MODELS[srng.randi() % LOW_MODELS.size()]
		_place_real_building(parent, wp, path, foot, rot, srng)


func _place_real_building(parent: Node3D, wp: Vector2, path: String, foot: float, rot: float, srng: RandomNumberGenerator) -> void :
	var node := Node3D.new()
	node.position = Vector3(wp.x, 0, wp.y)
	parent.add_child(node)
	var tint := Color(0.34, 0.37, 0.35)
	var trr: float = srng.randf()
	if trr < 0.2:
		tint = Color(0.32, 0.36, 0.4)
	elif trr < 0.4:
		tint = Color(0.38, 0.39, 0.4)
	elif trr < 0.58:
		tint = Color(0.3, 0.34, 0.31)
	elif trr < 0.72:
		tint = Color(0.4, 0.3, 0.27)
	var m := spawn_building(node, path, foot, 0.0, rot, tint)
	var hh: float = 12.0
	var rr: float = foot * 0.5
	if m != null:
		var sz: Vector3 = m.get_meta("size")
		hh = sz.y
		rr = max(sz.x, sz.z) * 0.45
	var brad: float = rr + 0.5
	var kind := "scrap"
	var r2: float = srng.randf()
	if r2 > 0.86:
		kind = "tech"
	elif r2 > 0.7:
		kind = "ammo"
	elif r2 > 0.5:
		kind = "med"
	elif r2 > 0.28:
		kind = "food"
	elif r2 > 0.14:
		kind = "wood"
	var stock_max: float = srng.randi_range(46, 88)
	buildings.append({
		"node": node, 
		"pos": Vector3(wp.x, 0, wp.y), 
		"h": hh, 
		"rad": brad, 
		"kind": kind, 
		"loot": _osm_loot_table({}), 
		"stock": stock_max, 
		"stock_max": stock_max, 
		"workers": 0, 
		"prio": 1, 
		"busy": false, 
		"cd": 0.0, 
		"demo": 0.0,
		"hp": _bld_hp_for(brad),
		"hp_max": 62.0 + brad * 26.0,
		"breached": false, 
		"role": "", 
		"squad_in": 0, 
		"wall_col": tint, 
		"roof_col": tint.darkened(0.25), 
		"detail_col": tint.darkened(0.4), 
	})

func _seed_park(parent: Node3D, cx: float, cz: float, pad: float, srng: RandomNumberGenerator) -> void :
	box(parent, Vector3(pad, 0.01, pad), Vector3(cx, 0.025, cz), Color(0.16, 0.25, 0.16))
	var nt: int = srng.randi_range(3, 5)
	for t in range(nt):
		var tp := Vector3(cx + srng.randf_range( - pad * 0.38, pad * 0.38), 0, cz + srng.randf_range( - pad * 0.38, pad * 0.38))
		var h := Node3D.new()
		h.position = tp
		parent.add_child(h)
		var trunk_h: float = srng.randf_range(1.2, 1.8)
		cyl(h, 0.16, trunk_h, Vector3(0, trunk_h * 0.5, 0), Color(0.32, 0.23, 0.16))
		var s: float = srng.randf_range(1.2, 1.7)
		box(h, Vector3(s, s, s), Vector3(0, trunk_h + 0.4, 0), Color(0.16, srng.randf_range(0.22, 0.32), 0.15))

func _seed_plaza(parent: Node3D, cx: float, cz: float, pad: float, srng: RandomNumberGenerator) -> void :
	box(parent, Vector3(pad, 0.01, pad), Vector3(cx, 0.025, cz), Color(0.28, 0.28, 0.26))
	box(parent, Vector3(2.4, 0.5, 2.4), Vector3(cx, 0.25, cz), Color(0.2, 0.3, 0.18))
	for k in range(4):
		var a: float = TAU * float(k) / 4.0
		var lp: Vector3 = Vector3(cx + cos(a) * pad * 0.32, 0, cz + sin(a) * pad * 0.32)
		cyl(parent, 0.12, 2.6, Vector3(lp.x, 1.3, lp.z), Color(0.35, 0.36, 0.34))

func spawn_building(parent: Node3D, path: String, foot: float, target_h: float, rot_y: float, tint: Color) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	parent.add_child(holder)
	var inst: Node3D = ps.instantiate()
	holder.add_child(inst)
	var ab := _walk_aabb(inst, Transform3D.IDENTITY)
	var fw: float = max(0.001, max(ab.size.x, ab.size.z))

	var sc: float = foot / fw
	inst.scale = Vector3(sc, sc, sc)
	var hh: float = ab.size.y * sc
	inst.position = Vector3( - (ab.position.x + ab.size.x * 0.5) * sc, - ab.position.y * sc, - (ab.position.z + ab.size.z * 0.5) * sc)
	holder.rotation.y = rot_y
	if tint.r != 1.0 or tint.g != 1.0 or tint.b != 1.0:
		_tint_node(inst, tint)
	holder.set_meta("size", Vector3(ab.size.x * sc, hh, ab.size.z * sc))
	return holder




func _pick_hud(on: bool) -> void :
	for pname in ["TaskPanel", "UnitPanel", "BottomBar"]:
		var n: Node = ui_root.find_child(pname, true, false)
		if n is CanvasItem:
			n.visible = on
	if lbl_hp != null:
		lbl_hp.visible = on

func _bld_key(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / _bld_hcell)), int(floor(p.z / _bld_hcell)))


func _bld_hash_sync() -> void :
	var n: int = buildings.size()
	if n == _bld_hash_n:
		return
	_bld_hash_n = n
	_bld_hash.clear()
	_bld_rad_max = 4.0
	# 楼按"占地圆覆盖的所有格"注册（以前只注册中心 1 格，查询时不得不把搜索半径
	# 放大到 r + 全城最大楼半径，等于每帧每只丧尸多扫一大片，是 z.av 的元凶）
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var rad: float = float(b.get("rad", 4.0))
		_bld_rad_max = maxf(_bld_rad_max, rad)
		var x0: int = int(floor((bp.x - rad) / _bld_hcell))
		var x1: int = int(floor((bp.x + rad) / _bld_hcell))
		var z0: int = int(floor((bp.z - rad) / _bld_hcell))
		var z1: int = int(floor((bp.z + rad) / _bld_hcell))
		for iz in range(z0, z1 + 1):
			for ix in range(x0, x1 + 1):
				var k := Vector2i(ix, iz)
				var arr: Variant = _bld_hash.get(k, null)
				if arr == null:
					_bld_hash[k] = [b]
				else:
					(arr as Array).append(b)
	_bld_occ_n = -1


# 返回 pos 周围 r 米内可能相关的楼（按格聚合，含半径为 _bld_rad_max 的粗筛，调用方再精算）
func _bld_query(p: Vector3, r: float) -> Array:
	_bld_hash_sync()
	var out: Array = []
	var seen: Dictionary = {}
	var reach: float = r + 0.1
	var x0: int = int(floor((p.x - reach) / _bld_hcell))
	var x1: int = int(floor((p.x + reach) / _bld_hcell))
	var z0: int = int(floor((p.z - reach) / _bld_hcell))
	var z1: int = int(floor((p.z + reach) / _bld_hcell))
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var arr: Variant = _bld_hash.get(Vector2i(ix, iz), null)
			if arr != null:
				for b2 in (arr as Array):
					var id2: int = int(b2.get("id", -1))
					if seen.has(id2):
						continue
					seen[id2] = true
					out.append(b2)
	return out


# 有人/有队的楼（数量很少），威胁判定与守楼判定直接用它，不再全表扫
func _bld_occ_sync() -> void :
	var n: int = buildings.size()
	if n == _bld_occ_n and Time.get_ticks_msec() - _bld_occ_ms < 400:
		return
	_bld_occ_n = n
	_bld_occ_ms = Time.get_ticks_msec()
	_bld_occ.clear()
	for b in buildings:
		if int(b.get("workers", 0)) > 0 or int(b.get("squad_in", 0)) > 0:
			_bld_occ.append(b)


func _nav_wc(pos: Vector3) -> Vector2i:
	var half := nav_n * nav_cell * 0.5
	return Vector2i(int(floor((pos.x + half) / nav_cell)), int(floor((pos.z + half) / nav_cell)))


func _nav_cw(c: Vector2i) -> Vector3:
	var half := nav_n * nav_cell * 0.5
	return Vector3( - half + (float(c.x) + 0.5) * nav_cell, 0.0, - half + (float(c.y) + 0.5) * nav_cell)


func _nav_margin() -> float:
	var v: String = OS.get_environment("NAVEXPAND")
	if v != "":
		return float(v)
	return 0.30


func _nav_b(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= nav_n or c.y >= nav_n:
		return true
	if nav_bits.size() == nav_n * nav_n:
		return nav_bits[c.y * nav_n + c.x] != 0
	return nav_block.has(c)


func _nav_init_grid() -> void :
	# 网格覆盖整张地图（原来固定 400×2m = 只有 800 米，地图边缘的街区根本进不了寻路，走不过去）
	# 小图细、大图粗：格子总数锁在 ~1 百万，2.4km / 4km 图也不会漏掉边缘
	var span: float = maxf(820.0, map_size_m * 1.08)
	if OS.has_environment("NAVMAP"):
		span = maxf(820.0, float(OS.get_environment("NAVMAP")) * 1.08)
	var c_new: float = clampf(span / 1200.0, 1.6, 3.2)
	var n_new: int = clampi(int(ceil(span / c_new)), 400, 1600)
	if nav_water_n != n_new or absf(c_new - nav_cell) > 0.001:
		nav_cell = c_new
		nav_n = n_new
		_nav_water_init()


func _nav_water_init() -> void :
	nav_river.clear()
	if not river_on:
		# OSM 地图没有程序化河流（视觉上的水是 OSM 画出来的细带），
		# 但 river_wid 默认 16，会在地图正中凭空挡出一条 16 米的"看不见的河"，
		# 队伍于是永远过不去中间。没有真河就不该有水的阻挡格。
		return
	nav_water_n = nav_n
	# 只沿河道逐行填格（原来是全图 n² 次逐格判断，1 百万格时加载直接卡死）
	var halfsz: float = nav_n * nav_cell * 0.5
	for iz in range(nav_n):
		var wz: float = - halfsz + (float(iz) + 0.5) * nav_cell
		var cxr := _river_cx(wz)
		var half: float = _river_w(wz) * 0.5 + 0.55
		var ix0: int = clampi(int(floor((cxr - half + halfsz) / nav_cell)), 0, nav_n - 1)
		var ix1: int = clampi(int(ceil((cxr + half + halfsz) / nav_cell)), 0, nav_n - 1)
		for ix in range(ix0, ix1 + 1):
			var wx: float = - halfsz + (float(ix) + 0.5) * nav_cell
			if absf(wx - cxr) > half:
				continue
			if _on_bridge_at(Vector2(wx, wz)):
				continue
			nav_river[Vector2i(ix, iz)] = true


var _nav_rebuild_ms := 0

func _nav_rebuild() -> void :
	# 0.7 秒内最多重建一次寻路图：连续放几块墙时原来每次都整图重算，
	# 手机上就是一次 10~20ms 的卡顿（表现为拖镜头突然一顿）
	var _nnow: int = Time.get_ticks_msec()
	if _nnow - _nav_rebuild_ms < 700:
		return
	_nav_rebuild_ms = _nnow
	var _rt: int = _perf_begin()
	_nav_comp_cache.clear()
	_nav_rebuild_body()
	_perf_end("nav.rebuild", _rt)
	if OS.has_environment("NAVDBG"):
		print("NAVREBUILD ms=%.2f n=%d" % [float(Time.get_ticks_usec() - _rt) / 1000.0, _nav_bits_set.size()])


func _bld_fix_footprints() -> void :
	# 有些楼只给了"外接圆半径"，没给 fx/fz；这时寻路和推挤都按大圆算，
	# 会在楼外凭空圈出一大片走不过去的"隐形河"。用多边形包围盒补上真实尺寸。
	for b in buildings:
		var fx3: float = float(b.get("fx", 0.0))
		var fz3: float = float(b.get("fz", 0.0))
		if fx3 > 0.2 and fz3 > 0.2:
			continue
		var poly: Array = b.get("poly", [])
		if poly.size() < 3:
			continue
		var mx := 0.0
		var mz := 0.0
		for pv in poly:
			mx = maxf(mx, absf(float(pv[0])))
			mz = maxf(mz, absf(float(pv[1])))
		if mx > 0.2 and mz > 0.2:
			b["fx"] = mx
			b["fz"] = mz


func _poly_area(poly: Array) -> float:
	var a := 0.0
	var n := poly.size()
	for i in range(n):
		var p1: Vector2 = poly[i]
		var p2: Vector2 = poly[(i + 1) % n]
		a += p1.x * p2.y - p2.x * p1.y
	return absf(a) * 0.5


func _bld_irregular(b: Dictionary) -> bool:
	# AABB 明显大于真实轮廓（L 形、凹字形、围合院落）的楼，必须按多边形挡，
	# 否则整块外接矩形都变成"看不见的墙"——用户说的"看着没什么却过不去"就是这个。
	if b.has("irr"):
		return bool(b["irr"])
	var poly: Array = b.get("poly", [])
	var ok := false
	if poly.size() >= 3:
		var fx3: float = float(b.get("fx", 0.0))
		var fz3: float = float(b.get("fz", 0.0))
		var box_a: float = maxf(0.01, (fx3 * 2.0) * (fz3 * 2.0))
		ok = _poly_area(poly) < box_a * 0.86
	b["irr"] = ok
	return ok


func _nav_rebuild_body() -> void :
	var _t0: int = Time.get_ticks_msec()
	_bld_fix_footprints()
	if OS.has_environment("NAVDBG"):
		print("NAVTIME fix=+%d" % (Time.get_ticks_msec() - _t0))
	_nav_init_grid()
	if OS.has_environment("NAVDBG"):
		print("NAVTIME init=+%d" % (Time.get_ticks_msec() - _t0))
	var n: int = nav_n
	var total: int = n * n
	var halfsz: float = float(n) * nav_cell * 0.5
	var inv_cell: float = 1.0 / nav_cell
	if nav_bits.size() != total:
		nav_bits.resize(total)
		nav_bits.fill(0)
		_nav_bits_set.resize(0)
	# 只清上次真正置 1 的格子（位图直接写，不再逐格塞字典——原来 42 万格要塞字典，一次 485ms）
	for i in range(_nav_bits_set.size()):
		nav_bits[_nav_bits_set[i]] = 0
	_nav_bits_set.resize(0)
	nav_block.clear()

	if OS.has_environment("NAVDBG"):
		print("NAVTIME clear=+%d" % (Time.get_ticks_msec() - _t0))
	for k in nav_river.keys():
		var rc: Vector2i = k
		if rc.x < 0 or rc.y < 0 or rc.x >= n or rc.y >= n:
			continue
		var ri: int = rc.y * n + rc.x
		if nav_bits[ri] == 0:
			nav_bits[ri] = 1
			_nav_bits_set.append(ri)

	if OS.has_environment("NAVDBG"):
		print("NAVTIME river=+%d bits=%d" % [Time.get_ticks_msec() - _t0, nav_bits.size()])
	var _tb: int = Time.get_ticks_msec()
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var rad: float = float(b["rad"])
		var fx3: float = float(b.get("fx", 0.0))
		var fz3: float = float(b.get("fz", 0.0))
		var cix: int = int(floor((bp.x + halfsz) * inv_cell))
		var ciz: int = int(floor((bp.z + halfsz) * inv_cell))
		var polyb: Array = b.get("poly", [])
		if polyb.size() >= 3 and _bld_irregular(b):
			# 大块不规则楼按真实多边形挡，不再整块矩形全挡（矩形会把旁边的街道也封死）
			var sx3: int = int(ceil((fx3 + 1.0) * inv_cell)) + 1
			var sz3: int = int(ceil((fz3 + 1.0) * inv_cell)) + 1
			var mg3: float = _nav_margin()
			var pv3: PackedVector2Array = b.get("pv", PackedVector2Array())
			if pv3.size() < 3:
				var arr3: Array = []
				for lp3 in polyb:
					arr3.append(Vector2(float(lp3.x), float(lp3.y)))
				pv3 = PackedVector2Array(arr3)
				if mg3 > 0.0:
					var off3: Array = Geometry2D.offset_polygon(pv3, mg3)
					if off3.size() > 0:
						pv3 = off3[0]
				b["pv"] = pv3
			for ix in range( - sx3, sx3 + 1):
				var offxb: float = (float(ix) + 0.5) * nav_cell
				var gxb: int = cix + ix
				if gxb < 0 or gxb >= n:
					continue
				for iz in range( - sz3, sz3 + 1):
					var offzb: float = (float(iz) + 0.5) * nav_cell
					var gzb: int = ciz + iz
					if gzb < 0 or gzb >= n:
						continue
					if not Geometry2D.is_point_in_polygon(Vector2(offxb, offzb), pv3):
						continue
					var bib: int = gzb * n + gxb
					if nav_bits[bib] == 0:
						nav_bits[bib] = 1
						_nav_bits_set.append(bib)
			continue
		if fx3 > 0.2 and fz3 > 0.2:
			var ex: float = minf(fx3 + _nav_margin(), rad * 0.95 + 0.25)
			var ez: float = minf(fz3 + _nav_margin(), rad * 0.95 + 0.25)
			var sx: int = int(ceil(ex * inv_cell)) + 1
			var sz2: int = int(ceil(ez * inv_cell)) + 1
			for ix in range( - sx, sx + 1):
				var offx: float = (float(ix) + 0.5) * nav_cell
				if absf(offx) > ex:
					continue
				var gx: int = cix + ix
				if gx < 0 or gx >= n:
					continue
				for iz in range( - sz2, sz2 + 1):
					var offz: float = (float(iz) + 0.5) * nav_cell
					if absf(offz) > ez:
						continue
					var gz: int = ciz + iz
					if gz < 0 or gz >= n:
						continue
					var bi: int = gz * n + gx
					if nav_bits[bi] == 0:
						nav_bits[bi] = 1
						_nav_bits_set.append(bi)
		else:
			var steps: int = int(ceil(rad * inv_cell)) + 1
			var lim: float = rad + _nav_margin()
			var lim2: float = lim * lim
			for ix in range( - steps, steps + 1):
				var offx2: float = (float(ix) + 0.5) * nav_cell
				var gx2: int = cix + ix
				if gx2 < 0 or gx2 >= n:
					continue
				for iz in range( - steps, steps + 1):
					var offz2: float = (float(iz) + 0.5) * nav_cell
					if offx2 * offx2 + offz2 * offz2 > lim2:
						continue
					var gz2: int = ciz + iz
					if gz2 < 0 or gz2 >= n:
						continue
					var bi2: int = gz2 * n + gx2
					if nav_bits[bi2] == 0:
						nav_bits[bi2] = 1
						_nav_bits_set.append(bi2)

	for st in structures:
		var kind := str(st["type"])
		if not _is_wall_like(kind):
			continue
		if kind == "gate" or kind == "gate_fort":
			continue
		var sn: Node3D = st["node"]
		for lx in range(-3, 4):
			var w := sn.global_transform * Vector3(float(lx) * nav_cell, 0, 0)
			var gx3: int = int(floor((w.x + halfsz) * inv_cell))
			var gz3: int = int(floor((w.z + halfsz) * inv_cell))
			if gx3 < 0 or gz3 < 0 or gx3 >= n or gz3 >= n:
				continue
			var bi3: int = gz3 * n + gx3
			if nav_bits[bi3] == 0:
				nav_bits[bi3] = 1
				_nav_bits_set.append(bi3)

	if OS.has_environment("NAVDBG"):
		print("NAVTIME buildings=%d ms" % (Time.get_ticks_msec() - _tb))
	var _tr: int = Time.get_ticks_msec()
	# 用真实路网把街面从阻挡里挖出来：OSM 老城区楼挨着楼，1.6 米格子很容易把整条街
	# 判成楼，人于是站在"看不见的墙"前原地打转。路网数据现成，按路面宽度打通最可靠。
	for rs in road_nav_segs:
		var a4: Vector2 = rs[0]
		var b4: Vector2 = rs[1]
		var hw4: float = float(rs[2])
		var seg_len: float = a4.distance_to(b4)
		if seg_len < 0.001:
			continue
		var steps4: int = int(ceil(seg_len / (nav_cell * 0.9))) + 1
		for si in range(steps4 + 1):
			var t4: float = float(si) / float(steps4)
			var q4: Vector2 = a4.lerp(b4, t4)
			var sx4: int = int(ceil(hw4 * inv_cell)) + 1
			var cq: int = int(floor((q4.x + halfsz) * inv_cell))
			var czq: int = int(floor((q4.y + halfsz) * inv_cell))
			for ix4 in range( - sx4, sx4 + 1):
				var gx4: int = cq + ix4
				if gx4 < 0 or gx4 >= n:
					continue
				var wx4: float = - halfsz + (float(gx4) + 0.5) * nav_cell
				for iz4 in range( - sx4, sx4 + 1):
					var gz4: int = czq + iz4
					if gz4 < 0 or gz4 >= n:
						continue
					var wz4: float = - halfsz + (float(gz4) + 0.5) * nav_cell
					if Vector2(wx4 - q4.x, wz4 - q4.y).length() > hw4:
						continue
					var bi4: int = gz4 * n + gx4
					if nav_bits[bi4] != 0:
						nav_bits[bi4] = 0

	if OS.has_environment("NAVDBG"):
		print("NAVTIME roads=%d ms segs=%d" % [Time.get_ticks_msec() - _tr, road_nav_segs.size()])
	var _tc: int = Time.get_ticks_msec()
	_nav_open_pinches()
	_navc_build()
	if OS.has_environment("NAVDBG"):
		print("NAVTIME coarse=%d ms" % (Time.get_ticks_msec() - _tc))
	nav_dirty = false
	if OS.has_environment("NAVFALSE"):
		_nav_false_stats()


var _nav_bits_set: PackedInt32Array = PackedInt32Array()


func _nav_bits_build() -> void :
	var total: int = nav_n * nav_n
	if nav_bits.size() != total:
		nav_bits.resize(total)
		nav_bits.fill(0)
		_nav_bits_set.resize(0)
	# 只清上一次真正置过 1 的格子，不再每次扫全图（16 万→原来 140 万）
	for i in range(_nav_bits_set.size()):
		var idx0: int = _nav_bits_set[i]
		if idx0 >= 0 and idx0 < nav_bits.size():
			nav_bits[idx0] = 0
	_nav_bits_set.resize(0)
	for k in nav_block.keys():
		var c: Vector2i = k
		if c.x >= 0 and c.y >= 0 and c.x < nav_n and c.y < nav_n:
			var idx: int = c.y * nav_n + c.x
			if nav_bits[idx] == 0:
				nav_bits[idx] = 1
				_nav_bits_set.append(idx)


func _nav_unblock_circle(pos: Vector3, rad: float) -> void :
	if nav_bits.size() != nav_n * nav_n:
		nav_dirty = true
		return
	var steps: int = int(ceil(rad / nav_cell)) + 1
	for ix in range(- steps, steps + 1):
		for iz in range(- steps, steps + 1):
			var w := Vector3(pos.x + float(ix) * nav_cell, 0.0, pos.z + float(iz) * nav_cell)
			if Vector2(w.x - pos.x, w.z - pos.z).length() > rad + nav_cell * 0.6:
				continue
			var c := _nav_wc(w)
			if c.x < 0 or c.y < 0 or c.x >= nav_n or c.y >= nav_n:
				continue
			nav_bits[c.y * nav_n + c.x] = 0
			nav_block.erase(c)


# 楼被啃塌：只把它压着的那几格放开，不用整图重建（原来每次塌楼都要 80ms 重建）
func _nav_unblock_bld(b: Dictionary) -> void :
	if nav_bits.size() != nav_n * nav_n:
		nav_dirty = true
		return
	var bp: Vector3 = b["pos"]
	var rad: float = float(b.get("rad", 0.0))
	var fx3: float = float(b.get("fx", 0.0))
	var fz3: float = float(b.get("fz", 0.0))
	var ex: float = rad + 0.6
	var ez: float = rad + 0.6
	if fx3 > 0.2 and fz3 > 0.2:
		ex = minf(fx3 + 0.6, rad * 0.95 + 0.6)
		ez = minf(fz3 + 0.6, rad * 0.95 + 0.6)
	var sx: int = int(ceil(ex / nav_cell)) + 1
	var sz2: int = int(ceil(ez / nav_cell)) + 1
	var c0 := _nav_wc(bp)
	for ix in range(- sx, sx + 1):
		for iz in range(- sz2, sz2 + 1):
			var w := Vector3(bp.x + float(ix) * nav_cell, 0.0, bp.z + float(iz) * nav_cell)
			if absf(w.x - bp.x) > ex or absf(w.z - bp.z) > ez:
				continue
			var c := _nav_wc(w)
			if c.x < 0 or c.y < 0 or c.x >= nav_n or c.y >= nav_n:
				continue
			var idx: int = c.y * nav_n + c.x
			nav_bits[idx] = 0
			nav_block.erase(c)


func _nav_heap_push(h: Array, fv: float, c: Vector2i) -> void :
	h.append([fv, c])
	var i: int = h.size() - 1
	while i > 0:
		var p: int = (i - 1) / 2
		if float(h[p][0]) <= fv:
			break
		h[i] = h[p]
		i = p
	h[i] = [fv, c]


func _nav_heap_pop(h: Array) -> Array :
	var top: Array = h[0]
	var last: Array = h[h.size() - 1]
	h.remove_at(h.size() - 1)
	if h.size() > 0:
		var i: int = 0
		var n: int = h.size()
		while true:
			var l: int = i * 2 + 1
			var r: int = l + 1
			var m: int = i
			if l < n and float(h[l][0]) < float(last[0]):
				m = l
			if r < n and float(h[r][0]) < float(h[m][0]):
				m = r
			if m == i:
				break
			h[i] = h[m]
			i = m
		h[i] = last
	return top


func _nav_ensure_arrays() -> void :
	var total: int = nav_n * nav_n
	if _nav_g.size() != total:
		_nav_g.resize(total)
		_nav_came.resize(total)
		_nav_seen.resize(total)
		_nav_closed.resize(total)
		for i in range(total):
			_nav_seen[i] = 0
			_nav_closed[i] = 0
		_nav_stamp = 0
	if nav_bits.size() != total:
		_nav_rebuild_body()


# 时间预算：每帧最多花 _nav_budget_us 微秒在寻路上，超了就退回直走，下一帧再续
func _nav_spend(us: int) -> void:
	if _nav_order_mode:
		_nav_order_used += us
	else:
		_nav_used_us += us


func _nav_budget_left() -> int:
	if _nav_order_mode:
		return _nav_budget_us - _nav_order_used
	return _nav_budget_us - _nav_used_us


func _nav_unwind(came_idx: int, start_i: int) -> Array:
	var out: Array = []
	var c: int = came_idx
	var guard := 0
	while c != start_i and c >= 0 and guard < 400000:
		out.append(Vector2i(c % nav_n, c / nav_n))
		c = _nav_came[c]
		if _nav_seen[c] != _nav_stamp:
			break
		guard += 1
	out.reverse()
	return out


func _nav_astar(start: Vector2i, goal: Vector2i) -> Array:
	if start == goal:
		return [start]
	if start.x < 0 or start.y < 0 or goal.x < 0 or goal.y < 0:
		return []
	if start.x >= nav_n or start.y >= nav_n or goal.x >= nav_n or goal.y >= nav_n:
		return []
	_nav_ensure_arrays()
	if _nav_budget_left() <= 0:
		_nav_abort_n += 1
		return []

	_nav_stamp += 1
	var stamp: int = _nav_stamp
	var n: int = nav_n
	var si: int = start.y * n + start.x
	var gi: int = goal.y * n + goal.x
	var t_start: int = Time.get_ticks_usec()

	var hf := PackedFloat32Array()
	var hn := PackedInt32Array()
	var ddx0: int = absi(start.x - goal.x)
	var ddz0: int = absi(start.y - goal.y)
	var best_h: float = float(maxi(ddx0, ddz0)) + 0.41421356 * float(mini(ddx0, ddz0))
	hf.append(best_h)
	hn.append(si)
	_nav_g[si] = 0.0
	_nav_came[si] = -1
	_nav_seen[si] = stamp
	var best_i: int = si
	var pops := 0
	var guard := 0
	while hn.size() > 0:
		# ------- 取堆顶 -------
		var fv: float = hf[0]
		var cur: int = hn[0]
		var last_f: float = hf[hf.size() - 1]
		var last_n: int = hn[hn.size() - 1]
		hf.remove_at(hf.size() - 1)
		hn.remove_at(hn.size() - 1)
		if hf.size() > 0:
			var i: int = 0
			var sz: int = hf.size()
			while true:
				var l: int = i * 2 + 1
				var r: int = l + 1
				var m: int = i
				if l < sz and hf[l] < last_f:
					m = l
				if r < sz and hf[r] < hf[m]:
					m = r
				if m == i:
					break
				hf[i] = hf[m]
				hn[i] = hn[m]
				i = m
			hf[i] = last_f
			hn[i] = last_n
		# -----------------------
		if _nav_closed[cur] == stamp:
			continue
		_nav_closed[cur] = stamp
		pops += 1
		guard += 1
		if cur == gi:
			_nav_last_complete = true
			return _nav_unwind(cur, si)
		var ddx1: int = absi(cur % n - goal.x)
		var ddz1: int = absi(cur / n - goal.y)
		var ch: float = float(maxi(ddx1, ddz1)) + 0.41421356 * float(mini(ddx1, ddz1))
		if ch < best_h:
			best_h = ch
			best_i = cur
		if (pops & 255) == 0:
			var used: int = Time.get_ticks_usec() - t_start
			if used > _nav_budget_left():
				_nav_spend(used)
				_nav_abort_n += 1
				_nav_last_complete = false
				if OS.has_environment("ASTARDBG"):
					print("A* budget pops=%d heap=%d best_h=%.1f used=%d" % [pops, hn.size(), best_h, used])
				return _nav_unwind(best_i, si)
			if pops > 260000:
				_nav_spend(used)
				_nav_last_complete = false
				if OS.has_environment("ASTARDBG"):
					print("A* popcap pops=%d heap=%d best_h=%.1f" % [pops, hn.size(), best_h])
				return _nav_unwind(best_i, si)
		var cx: int = cur % n
		var cz: int = cur / n
		var gc: float = _nav_g[cur]
		for dz in range(-1, 2):
			var nz2: int = cz + dz
			if nz2 < 0 or nz2 >= n:
				continue
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx2: int = cx + dx
				if nx2 < 0 or nx2 >= n:
					continue
				var nb: int = nz2 * n + nx2
				var blk: bool = nav_bits[nb] != 0
				# 楼/河的格子不再"绝对禁止"，而是加一笔很重的代价：
				# 能绕就绕（9 倍代价），实在绕不过去也允许穿过去，绝不让人因为一张格子图卡死
				var pen: float = 9.0 if blk else 0.0
				if _nav_closed[nb] == stamp:
					continue
				if dx != 0 and dz != 0:
					if nav_bits[cz * n + nx2] != 0 and nav_bits[nz2 * n + cx] != 0:
						pen += 9.0
				var step: float = 1.41421356 if dx != 0 and dz != 0 else 1.0
				var ng: float = gc + step + pen
				if _nav_seen[nb] != stamp or ng < _nav_g[nb]:
					_nav_seen[nb] = stamp
					_nav_g[nb] = ng
					_nav_came[nb] = cur
					var hdx: int = absi(nx2 - goal.x)
					var hdz: int = absi(nz2 - goal.y)
					var hh: float = float(maxi(hdx, hdz)) + 0.41421356 * float(mini(hdx, hdz))
					hf.append(ng + hh)
					hn.append(nb)
					var k: int = hf.size() - 1
					var vf: float = hf[k]
					var vn: int = hn[k]
					while k > 0:
						var p2: int = (k - 1) / 2
						if hf[p2] <= vf:
							break
						hf[k] = hf[p2]
						hn[k] = hn[p2]
						k = p2
					hf[k] = vf
					hn[k] = vn
		_nav_spend(Time.get_ticks_usec() - t_start)
		t_start = Time.get_ticks_usec()
	if OS.has_environment("ASTARDBG"):
		print("A* drained pops=%d heap=%d best_h=%.1f goal=(%d,%d)" % [pops, hn.size(), best_h, goal.x, goal.y])
	if best_i != si:
		_nav_last_complete = false
		return _nav_unwind(best_i, si)
	_nav_last_complete = false
	return []


func _nav_closest_path(cs: Vector2i, goal: Vector2i) -> Array:
	var n: int = nav_n
	_nav_ensure_arrays()
	_nav_stamp += 1
	var stamp: int = _nav_stamp
	var si: int = cs.y * n + cs.x
	var queue := PackedInt32Array()
	queue.append(si)
	_nav_seen[si] = stamp
	_nav_came[si] = -1
	var best: int = si
	var bestd: float = float((cs - goal).length())
	var head := 0
	var t0: int = Time.get_ticks_usec()
	while head < queue.size() and queue.size() < 14000:
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % n
		var cz: int = cur / n
		var dcur: float = float(absi(cx - goal.x) + absi(cz - goal.y))
		if dcur < bestd:
			bestd = dcur
			best = cur
		if (head & 255) == 0 and Time.get_ticks_usec() - t0 > _nav_budget_left():
			break
		for dz in range(-1, 2):
			var nz2: int = cz + dz
			if nz2 < 0 or nz2 >= n:
				continue
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx2: int = cx + dx
				if nx2 < 0 or nx2 >= n:
					continue
				var nb: int = nz2 * n + nx2
				if nav_bits[nb] != 0 or _nav_seen[nb] == stamp:
					continue
				if dx != 0 and dz != 0:
					if nav_bits[cz * n + nx2] != 0 and nav_bits[nz2 * n + cx] != 0:
						continue
				_nav_seen[nb] = stamp
				_nav_came[nb] = cur
				queue.append(nb)
	_nav_spend(Time.get_ticks_usec() - t0)
	if best == si:
		return []
	return _nav_unwind(best, si)


# 找最近的空格：原来对每个半径都把整块正方形扫一遍（14 次约 6000 次判定），
# 现在只扫环、且找到最小半径就停，常走"卡在楼里"的分支从 0.15ms 降到几微秒
func _nav_snap(c: Vector2i) -> Vector2i:
	if not _nav_b(c):
		return c
	var n: int = nav_n
	for r in range(1, 13):
		var best := c
		var bd := 999
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var x: int = c.x + dx
				var y: int = c.y + dz
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				if nav_bits.size() == n * n:
					if nav_bits[y * n + x] != 0:
						continue
				elif nav_block.has(Vector2i(x, y)):
					continue
				var d: int = absi(dx) + absi(dz)
				if d < bd:
					bd = d
					best = Vector2i(x, y)
		if bd < 999:
			return best
	return c


func _nav_move(frm: Vector3, to: Vector3) -> Vector3:
	if nav_dirty or nav_bits.size() != nav_n * nav_n:
		return to
	if _nav_b(_nav_wc(frm)):
		# 自己已经在阻挡格里（被挤进去的），先放行，靠 _unstick_pos 兜底挪出来
		return to
	if not _nav_b(_nav_wc(to)):
		return to
	var ax := Vector3(to.x, frm.y, frm.z)
	if not _nav_b(_nav_wc(ax)):
		return ax
	var az := Vector3(frm.x, frm.y, to.z)
	if not _nav_b(_nav_wc(az)):
		return az
	return frm


func _unstick_spiral(p: Vector3) -> Vector3:
	# 只找"外面一点站得下"的地方，不管当前位置判定（人可能正好卡在 0.5 米宽的墙缝里）
	for rr in [0.9, 1.4, 2.0, 2.8, 3.8, 5.0, 6.5, 8.0]:
		for i in range(16):
			var ang: float = TAU * float(i) / 16.0
			var cand := Vector3(p.x + cos(ang) * rr, p.y, p.z + sin(ang) * rr)
			if _free_at(cand):
				return cand
	return p


func _unstick_pos(p: Vector3) -> Vector3:
	if _free_at(p):
		return p
	# 被墙缝/楼角夹住时，原本只按寻路格子挪，格子算不出来就彻底动不了；
	# 这里改成按"物理上站得下"往外做螺旋搜索，保证一定有退路
	for rr in [0.8, 1.3, 2.0, 2.8, 3.8, 5.0, 6.5, 8.0]:
		for i in range(16):
			var ang: float = TAU * float(i) / 16.0
			var cand := Vector3(p.x + cos(ang) * rr, p.y, p.z + sin(ang) * rr)
			if _free_at(cand):
				return cand
	return p


var _navc_bits := PackedByteArray()
var _navc_n := 0
var _navc_cell := 1.0
var _navc_g := PackedFloat32Array()
var _navc_came := PackedInt32Array()
var _navc_seen := PackedInt32Array()
var _navc_closed := PackedInt32Array()
var _navc_stamp := 0


func _navc_wc(p: Vector3) -> Vector2i:
	var half: float = float(nav_n) * nav_cell * 0.5
	return Vector2i(int(floor((p.x + half) / _navc_cell)), int(floor((p.z + half) / _navc_cell)))


func _navc_cw(c: Vector2i) -> Vector3:
	var half: float = float(nav_n) * nav_cell * 0.5
	return Vector3( - half + (float(c.x) + 0.5) * _navc_cell, 0.0, - half + (float(c.y) + 0.5) * _navc_cell)


func _navc_b(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _navc_n or c.y >= _navc_n:
		return true
	if _navc_bits.size() != _navc_n * _navc_n:
		return true
	return _navc_bits[c.y * _navc_n + c.x] != 0


func _nav_open_pinches() -> void:
	# 中世纪老城的巷子只有两三米宽，1.6m 的格子加上墙边余量后整条巷子会"封死"，
	# 于是营地周围被切成一堆十几格的死疙瘩——玩家点哪都过不去。
	# 这里把"两侧都能走、中间却堵着"的格子打通（只打通夹缝，不碰整面墙），重复两遍。
	if nav_bits.size() != nav_n * nav_n:
		return
	var n: int = nav_n
	for pass_i in range(2):
		var opened := 0
		for z in range(1, n - 1):
			var row: int = z * n
			for x in range(1, n - 1):
				var i: int = row + x
				if nav_bits[i] == 0:
					continue
				var l: bool = nav_bits[i - 1] == 0
				var r: bool = nav_bits[i + 1] == 0
				var u: bool = nav_bits[i - n] == 0
				var d: bool = nav_bits[i + n] == 0
				if (l and r) or (u and d):
					nav_bits[i] = 0
					opened += 1
					continue
				var ul: bool = nav_bits[i - n - 1] == 0
				var ur: bool = nav_bits[i - n + 1] == 0
				var dl: bool = nav_bits[i + n - 1] == 0
				var dr: bool = nav_bits[i + n + 1] == 0
				if (ul and dr) or (ur and dl):
					nav_bits[i] = 0
					opened += 1
		if OS.get_environment("NAVCOARSE") != "":
			print("NAVCOARSE pinch pass=%d opened=%d" % [pass_i, opened])
		if opened == 0:
			break


func _navc_build() -> void:
	# 粗网格（细网格的 1/4，约 6.4 米一格）：长距离先用它算大方向。
	# 手机上一百万格的细网格 A* 走 100 米根本算不完，粗网格只有五六万格，几十毫秒就能出条路。
	_navc_n = int(ceil(float(nav_n) / 4.0))
	_navc_cell = nav_cell * 4.0
	var total: int = _navc_n * _navc_n
	_navc_bits.resize(total)
	_navc_bits.fill(0)
	var n: int = nav_n
	# 只要 4×4 的细格里有任意一格能走，粗格就算能走（街道只有三四米宽，
	# 按中心采样的话整条街都会被当成楼，粗网格就废了）。真要走这一段时还会用细网格复核。
	for cy in range(_navc_n):
		var fy0: int = cy * 4
		var crow: int = cy * _navc_n
		for cx in range(_navc_n):
			var fx0: int = cx * 4
			var any_free := false
			for oy in range(4):
				var fy: int = fy0 + oy
				if fy >= n:
					break
				var row: int = fy * n
				for ox in range(4):
					var fx: int = fx0 + ox
					if fx >= n:
						break
					if nav_bits[row + fx] == 0:
						any_free = true
						break
				if any_free:
					break
			if not any_free:
				_navc_bits[crow + cx] = 1


	var _bk := 0
	for v in _navc_bits:
		if v != 0:
			_bk += 1
	print("NAVCOARSE build n=%d blocked=%d of %d" % [_navc_n, _bk, _navc_bits.size()])

func _navc_snap(c: Vector2i) -> Vector2i:
	if not _navc_b(c):
		return c
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q := Vector2i(c.x + dx, c.y + dz)
				if not _navc_b(q):
					return q
	return c


func _navc_path(start: Vector3, goal: Vector3, budget_us: int) -> Array:
	if _navc_bits.size() != _navc_n * _navc_n:
		return []
	var n: int = _navc_n
	var total: int = n * n
	if _navc_g.size() != total:
		_navc_g.resize(total)
		_navc_came.resize(total)
		_navc_seen.resize(total)
		_navc_closed.resize(total)
		for i in range(total):
			_navc_seen[i] = 0
			_navc_closed[i] = 0
		_navc_stamp = 0
	var cs: Vector2i = _navc_snap(_navc_wc(start))
	var cg: Vector2i = _navc_snap(_navc_wc(goal))
	if cs == cg:
		return [cg]
	_navc_stamp += 1
	var stamp: int = _navc_stamp
	var si: int = cs.y * n + cs.x
	var gi: int = cg.y * n + cg.x
	var t0: int = Time.get_ticks_usec()
	var hf := PackedFloat32Array()
	var hn := PackedInt32Array()
	hf.append(0.0)
	hn.append(si)
	_navc_g[si] = 0.0
	_navc_came[si] = -1
	_navc_seen[si] = stamp
	var pops := 0
	while hn.size() > 0:
		var cur: int = hn[0]
		var last_f: float = hf[hf.size() - 1]
		var last_n: int = hn[hn.size() - 1]
		hf.remove_at(hf.size() - 1)
		hn.remove_at(hn.size() - 1)
		if hf.size() > 0:
			var i: int = 0
			var sz: int = hf.size()
			while true:
				var l: int = i * 2 + 1
				var r: int = l + 1
				var m: int = i
				if l < sz and hf[l] < last_f:
					m = l
				if r < sz and hf[r] < hf[m]:
					m = r
				if m == i:
					break
				hf[i] = hf[m]
				hn[i] = hn[m]
				i = m
			hf[i] = last_f
			hn[i] = last_n
		if _navc_closed[cur] == stamp:
			continue
		_navc_closed[cur] = stamp
		pops += 1
		if cur == gi:
			break
		if (pops & 127) == 0 and Time.get_ticks_usec() - t0 > budget_us:
			break
		var cx: int = cur % n
		var cz: int = cur / n
		var gc: float = _navc_g[cur]
		for dz in range(-1, 2):
			var nz: int = cz + dz
			if nz < 0 or nz >= n:
				continue
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx: int = cx + dx
				if nx < 0 or nx >= n:
					continue
				var nb: int = nz * n + nx
				if _navc_bits[nb] != 0 or _navc_closed[nb] == stamp:
					continue
				if dx != 0 and dz != 0:
					if _navc_bits[cz * n + nx] != 0 and _navc_bits[nz * n + cx] != 0:
						continue
				var step: float = 1.41421356 if dx != 0 and dz != 0 else 1.0
				var ng: float = gc + step
				if _navc_seen[nb] != stamp or ng < _navc_g[nb]:
					_navc_seen[nb] = stamp
					_navc_g[nb] = ng
					_navc_came[nb] = cur
					var hdx: int = absi(nx - cg.x)
					var hdz: int = absi(nz - cg.y)
					var hh: float = float(maxi(hdx, hdz)) + 0.41421356 * float(mini(hdx, hdz))
					hf.append(ng + hh)
					hn.append(nb)
					var k: int = hf.size() - 1
					var vf: float = hf[k]
					var vn: int = hn[k]
					while k > 0:
						var p2: int = (k - 1) / 2
						if hf[p2] <= vf:
							break
						hf[k] = hf[p2]
						hn[k] = hn[p2]
						k = p2
					hf[k] = vf
					hn[k] = vn
	if OS.get_environment("NAVCOARSE") != "":
		print("NAVCOARSE done pops=%d ok=%s ms=%d" % [pops, str(_navc_closed[gi] == stamp), (Time.get_ticks_usec() - t0) / 1000])
	if _navc_closed[gi] != stamp:
		return []
	var out: Array = []
	var c: int = gi
	var guard := 0
	while c != si and c >= 0 and guard < 20000:
		out.append(Vector2i(c % n, c / n))
		c = _navc_came[c]
		guard += 1
	out.reverse()
	return out


func _seg_clear(a: Vector3, b: Vector3) -> bool:
	# 两点之间能不能直接走过去（按细网格采样，约 1 米一步）
	var d: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var ln: float = d.length()
	if ln < 0.01:
		return true
	var steps: int = int(ceil(ln / 1.0))
	for i in range(1, steps + 1):
		var p: Vector3 = a + d * (float(i) / float(steps))
		if _nav_b(_nav_wc(p)):
			return false
	return true


func _nav_path_order(start: Vector3, goal: Vector3) -> Array:
	# 玩家下指令是低频动作：允许一次多算一点。算不完就把预算翻倍重算，
	# 否则长距离绕行会被截断，人走到半路（河边、楼角）就停住不动
	var sc0: Vector2i = _nav_wc(start)
	if _nav_b(sc0):
		var sb0: Vector2i = _nav_snap(sc0)
		if sb0 != sc0:
			start = _nav_cw(sb0)
	var far: float = Vector2(goal.x - start.x, goal.z - start.z).length()
	if OS.get_environment("NAVCOARSE") != "":
		print("NAVCOARSE far=%.1f navc_n=%d bits=%d nn=%d cell=%.2f" % [far, _navc_n, _navc_bits.size(), nav_n, nav_cell])
	if far > 42.0 and _navc_n > 0 and _navc_bits.size() == _navc_n * _navc_n:
		var mn: float = nav_n * nav_cell * 0.5
		if absf(start.x) < mn and absf(start.z) < mn and absf(goal.x) < mn and absf(goal.z) < mn:
			var route: Array = _navc_path(start, goal, 160000)
			if route.size() >= 2:
				var pts: Array = []
				for c in route:
					# 粗格中心可能正好落在一栋楼里：投到最近的细格空地上，别把人往墙里带
					var cf: Vector2i = _nav_snap(_nav_wc(_navc_cw(c)))
					pts.append(_nav_cw(cf))
				var out: Array = []
				var prev: Vector3 = start
				for i3 in range(pts.size()):
					var nxt: Vector3 = pts[i3]
					if _seg_clear(prev, nxt):
						out.append(nxt)
					else:
						var fp: Array = _nav_path(prev, nxt)
						for q in fp:
							out.append(q)
					prev = nxt
				out.append(_nav_cw(_nav_snap(_nav_wc(goal))))
				if OS.has_environment("WALKDBG"):
					print("NAVCOARSE pts=%d segs=%d dist=%.1f" % [out.size(), route.size(), far])
				return out
	var old_b: int = _nav_budget_us
	var old_u: int = _nav_used_us
	var old_m: bool = _nav_order_mode
	var budget: int = 120000
	var r: Array = []
	_nav_order_mode = true
	while true:
		_nav_budget_us = budget
		_nav_order_used = 0
		r = _nav_path(start, goal)
		if _nav_last_complete or budget >= 1500000:
			break
		budget *= 2
	if OS.has_environment("WALKDBG"):
		print("NAVORDER complete=%s pts=%d budget=%d used=%d" % [str(_nav_last_complete), r.size(), budget, _nav_order_used])
	_nav_budget_us = old_b
	_nav_used_us = old_u
	_nav_order_mode = old_m
	return r


func _nav_path(start: Vector3, goal: Vector3) -> Array:
	if nav_dirty:
		_nav_rebuild()
	var was_blocked: bool = _nav_b(_nav_wc(start))
	var cs := _nav_snap(_nav_wc(start))
	var cg := _nav_snap(_nav_wc(goal))
	var cells := _nav_astar(cs, cg)
	if cells.is_empty() and not _nav_b(cs):

		cells = _nav_closest_path(cs, cg)
	var out: Array = []
	for c in cells:
		out.append(_nav_cw(c))
	out.append(_nav_cw(cg))
	if out.size() > 1 and not was_blocked:
		out.pop_front()
	return out


func _node_top(n: Node) -> float:
	var top := 0.0
	for c in n.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			top = max(top, mi.position.y + mi.get_aabb().end.y)
		top = max(top, _node_top(c))
	return top


func _role_color(role: String) -> Color:
	var cs := {"hq": Color(0.95, 0.8, 0.25), "depot": Color(0.55, 0.75, 0.95), "shelter": Color(0.6, 0.9, 0.6), "kitchen": Color(0.95, 0.6, 0.35), "lab": Color(0.5, 0.85, 0.9), "clinic": Color(0.95, 0.65, 0.75)}
	return cs.get(role, Color(0.8, 0.8, 0.8))


func _role_name(role: String) -> String:
	var cs := {"hq": "总部", "depot": "仓库", "shelter": "避难所", "kitchen": "厨房", "lab": "研究站", "clinic": "医务室"}
	return cs.get(role, "未改造")


func _mark_role(b: Dictionary) -> void :
	var bn: Node3D = b["node"]
	if not is_instance_valid(bn):
		return

	var oldm := bn.get_node_or_null("RoleMark")
	if oldm != null:
		oldm.queue_free()
	var role := str(b.get("role", ""))
	if role == "":
		var oi: Node = bn.get_node_or_null("TypeIcon")
		if oi != null:
			oi.queue_free()
		return

	_mark_type_icon(bn, role)

	var oldl := bn.get_node_or_null("RoleLabel")
	if oldl != null:
		oldl.queue_free()
	var lb := Label3D.new()
	lb.name = "RoleLabel"
	lb.text = _role_name(role)
	lb.font = load("res://fonts/cjk.otf")
	lb.font_size = 48
	lb.pixel_size = 0.02
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = _role_color(role)
	lb.outline_size = 12
	lb.no_depth_test = true
	var roof2: float = _node_top(bn)
	lb.position = Vector3(0, max(3.6, roof2 + 1.0) + 2.4, 0)
	bn.add_child(lb)


func _apply_hq() -> void :
	if hq_bld.is_empty():
		return
	_mark_role(hq_bld)


func _spawn_initial_survivors() -> void :
	if hq_bld.is_empty():
		return

	var anchor := _home_rally_anchor(camp_pos)
	for i in range(6):
		_spawn_unit(_formation_slot(anchor, i))


func _begin_pick() -> void :
	phase = "pick"
	_hud_restore_all()
	_pick_hud(false)
	var tb: Node = ui_root.get_node_or_null("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = true
	_build_pick_marks()
	cam_dist = 48.0
	cam_target = Vector3.ZERO
	_update_camera()


func _pick_candidates() -> Array:
	# 整片街区是一整栋"回"字形楼，AABB 栅格化会把天井一起堵死——天井里只有十几格连通区，
	# 选这种楼当基地，队伍出门就是墙。所以候选楼必须贴着"能走通的大路网"：
	# 先在近处找，找不到就把搜索半径往外放，直到找到足够多贴着大路网的楼。
	if nav_dirty or nav_bits.size() != nav_n * nav_n:
		_nav_rebuild()
	# 先把楼按 24m 的格子分桶，算"离最近的楼多远"时只查附近 9 格，
	# 原来是 3929×3929 的全量双循环，手机上光选总部就要卡好几分钟
	var bgrid := {}
	for ob0 in buildings:
		var bk := Vector2i(int(floor(float(ob0["pos"].x) / 24.0)), int(floor(float(ob0["pos"].z) / 24.0)))
		if not bgrid.has(bk):
			bgrid[bk] = []
		(bgrid[bk] as Array).append(ob0)
	var best: Array = []
	for rr in [26.0, 45.0, 70.0, 105.0, 150.0]:
		best = _pick_candidates_r(rr, bgrid)
		if best.size() >= 4:
			break
	if best.is_empty():
		best = _pick_candidates_r(160.0, bgrid)
	return best


func _bld_gap_near(bgrid: Dictionary, b: Dictionary) -> float:
	var cx := int(floor(float(b["pos"].x) / 24.0))
	var cz := int(floor(float(b["pos"].z) / 24.0))
	var best := 999.0
	for r in range(0, 4):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var arrv: Variant = bgrid.get(Vector2i(cx + dx, cz + dz), null)
				if arrv == null:
					continue
				for ob in (arrv as Array):
					if ob == b:
						continue
					var dd: float = Vector2(float(ob["pos"].x) - float(b["pos"].x), float(ob["pos"].z) - float(b["pos"].z)).length() - float(ob["rad"])
					if dd < best:
						best = dd
		# 已经找到很近的邻居就不用再往外翻（再远的也不可能更近）
		if best < float(r) * 24.0 - 10.0:
			break
	return best


func _pick_candidates_r(maxr: float, bgrid: Dictionary) -> Array:
	var scored: Array = []
	for b in buildings:
		var rad: float = float(b["rad"])
		if rad < 2.6:
			continue
		var d0: float = Vector2(b["pos"].x, b["pos"].z).length()
		if d0 > maxr or d0 < 4.0:
			continue
		if _in_river(Vector3(b["pos"].x, 0.0, b["pos"].z)):
			continue
		if absf(_river_cx(b["pos"].z) - b["pos"].x) < _river_w(b["pos"].z) * 0.5 + 6.0:
			continue
		if nav_dirty or nav_bits.size() != nav_n * nav_n:
			_nav_rebuild()
		# 被楼围住的死院子：出门就是墙，选它当基地玩家会发现怎么点都不动。
		# 不硬性剔除（密集城区可能一个都不剩），而是把"连通区大小"算进分数里排前面。
		var comp_sz: int = _nav_comp_size_at(_nav_nearest_free(_nav_wc(Vector3(b["pos"].x, 0.0, b["pos"].z))))
		if comp_sz < 1500 and maxr < 150.0:
			# 还没放开半径时，先只收"贴着大路网"的楼；放开半径后在剩下所有楼里按连通区排
			continue
		var near: float = _bld_gap_near(bgrid, b)
		scored.append({"b": b, "score": near - d0 * 0.15, "comp": comp_sz})
	if OS.get_environment("NAVCOARSE") != "":
		for t in range(mini(6, scored.size())):
			print("NAVCOARSE cand comp=%d score=%.1f pos=%.0f,%.0f" % [int(scored[t]["comp"]), float(scored[t]["score"]), float(scored[t]["b"]["pos"].x), float(scored[t]["b"]["pos"].z)])
	scored.sort_custom( func(a, c):
		var ca: int = int(a["comp"])
		var cc: int = int(c["comp"])
		if ca != cc:
			return ca > cc
		return float(a["score"]) > float(c["score"])
	)
	var picked: Array = []
	for i in range(min(4, scored.size())):
		picked.append(scored[i]["b"])
	return picked


func _build_pick_marks() -> void :
	for m in pick_marks:
		if is_instance_valid(m):
			m.queue_free()
	pick_marks.clear()
	_toast("点击任意建筑作为总部")
	return


func _choose_hq(b: Dictionary) -> void :
	if _lan_is():
		var rcv: Variant = remote.get("camp_pos", null)
		if rcv != null:
			var rcp: Vector2 = rcv
			if Vector2(float(b["pos"].x), float(b["pos"].z)).distance_to(rcp) < 26.0:
				_toast("离对方营地太近，换一栋（要相距 26 米以上）")
				return
	hq_bld = b
	camp_pos = Vector3(b["pos"].x, 0, b["pos"].z)
	if nav_bits.size() == nav_n * nav_n:
		_nav_unblock_circle(camp_pos, 4.5)
	b["role"] = "hq"
	b["stock"] = max(float(b["stock"]), 140.0)
	b["stock_max"] = max(float(b["stock_max"]), 180.0)
	_mark_role(b)
	for m in pick_marks:
		if is_instance_valid(m):
			m.queue_free()
	pick_marks.clear()
	_apply_hq()
	_fog_bootstrap()
	_spawn_initial_survivors()
	phase = "day"
	time_scale = 1.0
	scrap = 70
	food = 40
	ammo = 40
	wood = 40

	_start_cam_transition(camp_pos, 42.0, 0.7)
	_pick_hud(true)
	_set_phase("day")
	_apply_quality()
	_apply_grain()
	_toast("总部设在这里 · 先把周围的楼清出来，再拉围墙")
	_save_game()
	if _lan_is() and _lan_peer_id() > 0:
		net_hq.rpc_id(_lan_peer_id(), camp_pos.x, camp_pos.z, lan_name)

func _build_camp() -> void :
	var camp := Node3D.new()
	camp.name = "Camp"
	camp.position = Vector3(camp_pos.x, 0, camp_pos.z)
	world_root.add_child(camp)


	cyl(camp, 13.0, 0.12, Vector3(0, 0.06, 0), Color(0.15, 0.17, 0.15))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 13.0
	tm.outer_radius = 13.6
	tm.rings = 40
	tm.ring_segments = 8
	ring.mesh = tm
	ring.material_override = mat(Color(0.42, 0.72, 0.5), 0.5)
	ring.position = Vector3(0, 0.14, 0)
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.name = "CampRing"
	camp.add_child(ring)


	var wall_c := Color(0.34, 0.35, 0.33)
	box(camp, Vector3(26, 2.4, 1.2), Vector3(0, 1.2, 13), wall_c)
	box(camp, Vector3(26, 2.4, 1.2), Vector3(0, 1.2, -13), wall_c)
	box(camp, Vector3(1.2, 2.4, 26), Vector3(13, 1.2, 0), wall_c)
	box(camp, Vector3(1.2, 2.4, 26), Vector3(-13, 1.2, 0), wall_c)
	for corner in [Vector3(13, 0, 13), Vector3(-13, 0, 13), Vector3(13, 0, -13), Vector3(-13, 0, -13)]:
		var f := spawn_model(camp, "res://models/props/fence-fortified.glb", 3.4, PI * 0.25)
		if f != null:
			f.position = corner


	if hq_bld.is_empty():
		var tent := spawn_model(camp, "res://models/props/tent.glb", 4.6, 0.0)
		if tent != null:
			tent.position = Vector3.ZERO
	else:
		var hq_lbl := Label3D.new()
		hq_lbl.text = "总部"
		hq_lbl.font_size = 72
		hq_lbl.pixel_size = 0.022
		_hq_lbl = hq_lbl
		hq_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		hq_lbl.modulate = Color(0.95, 0.85, 0.4)
		hq_lbl.outline_size = 14
		hq_lbl.no_depth_test = true
		hq_lbl.position = Vector3(0, float(hq_bld["h"]) + 1.5, 0)
		camp.add_child(hq_lbl)

	cyl(camp, 0.15, 6.0, Vector3(3.6, 3.0, 3.6), Color(0.5, 0.5, 0.5))
	box(camp, Vector3(2.2, 1.4, 0.1), Vector3(4.7, 5.4, 3.6), Color(0.75, 0.16, 0.16), 0.6)


	box(camp, Vector3(2.4, 0.5, 0.7), Vector3(0, 0.35, 5.2), Color(0.85, 0.9, 0.95), 0.3)
	box(camp, Vector3(0.7, 0.5, 2.4), Vector3(0, 0.35, 5.2), Color(0.85, 0.9, 0.95), 0.3)


	for i in range(3):
		var a := TAU * float(i) / 3.0 + 0.4
		var sp_r := 5.5
		if not hq_bld.is_empty():
			sp_r = max(7.5, float(hq_bld["rad"]) + 2.5)
		var off := Vector3(cos(a) * sp_r, 0, sin(a) * sp_r)
		_spawn_unit(camp_pos + off)


	var deco := [
		["res://models/props/campfire-pit.glb", Vector3(-3.2, 0, 1.6), 1.1, 0.0], 
		["res://models/props/barrel.glb", Vector3(6.4, 0, -4.2), 1.5, 0.0], 
		["res://models/props/barrel-open.glb", Vector3(7.4, 0, -2.7), 1.4, 0.0], 
		["res://models/props/box-large.glb", Vector3(-6.4, 0, -5.0), 1.5, 0.3], 
		["res://models/props/box.glb", Vector3(-4.9, 0, -5.6), 1.0, 0.5], 
		["res://models/props/workbench.glb", Vector3(4.6, 0, 7.4), 1.8, 0.0], 
		["res://models/props/signpost.glb", Vector3(-8.6, 0, 6.0), 2.2, 0.0], 
		["res://models/props/tent-canvas.glb", Vector3(-8.6, 0, -8.4), 2.4, -0.4], 
		["res://models/props/tree-log.glb", Vector3(9.4, 0, 5.4), 1.2, 0.0], 
		["res://models/props/tool-axe.glb", Vector3(3.3, 0, 7.2), 0.9, 0.2], 
		["res://models/props/tool-hammer.glb", Vector3(5.6, 0, 7.6), 0.9, -0.3], 
	]
	for d in deco:
		var md := spawn_model(camp, d[0], d[2], d[3])
		if md != null:
			md.position = d[1]


	var fire_light := OmniLight3D.new()
	fire_light.position = Vector3(-4.5, 1.2, 1.5)
	fire_light.light_color = Color(1.0, 0.62, 0.3)
	fire_light.light_energy = 2.4
	fire_light.omni_range = 18.0
	camp.add_child(fire_light)
	for lp in [Vector3(9.5, 2.6, 9.5), Vector3(-9.5, 2.6, -9.5)]:
		var lamp := OmniLight3D.new()
		lamp.position = lp
		lamp.light_color = Color(1.0, 0.85, 0.6)
		lamp.light_energy = 1.5
		lamp.omni_range = 24.0
		camp.add_child(lamp)


	sel_ring = cyl(world_root, 7.0, 0.1, Vector3(0, 0.2, 0), Color(0.9, 0.85, 0.3), 2.2)
	sel_ring.visible = false




func _make_scrim(top: bool) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.72))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 96
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if top:
		tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		tr.offset_bottom = 96
	else:
		tr.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		tr.offset_top = -132
		tr.flip_v = true
	return tr


func _panel_style(alpha := 0.9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	# 《无感染区》式面板：近黑微青底 + 灰绿细边 + 小圆角
	sb.bg_color = Color(0.045, 0.058, 0.062, alpha)
	sb.border_color = Color(0.42, 0.60, 0.54, 0.55)
	sb.set_border_width_all(1)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _fill_circle(img: Image, c: Vector2, r: float, col: Color) -> void :
	var x0 := int(max(0, floor(c.x - r)))
	var x1 := int(min(img.get_width() - 1, ceil(c.x + r)))
	var y0 := int(max(0, floor(c.y - r)))
	var y1 := int(min(img.get_height() - 1, ceil(c.y + r)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)


func _bld_thumbnail(b: Dictionary) -> ImageTexture:
	# 同一栋楼、库存/状态没变就复用同一张纹理，不能每次刷新都新建
	var k_thumb: String = "%s|%d|%s|%s|%s|%s" % [
		str(b.get("id", -1)), int(round(float(b.get("stock", 0.0)))),
		str(b.get("role", "")), str(bool(b.get("breached", false))),
		str(b.get("wall_col", "")), str(b.get("roof_col", ""))]
	if bld_thumb_cache.has(k_thumb):
		return bld_thumb_cache[k_thumb]
	var w := 280
	var h := 172
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var top_sky := Color(0.13, 0.16, 0.19)
	var bot_sky := Color(0.22, 0.26, 0.28)
	for y in range(h):
		var c: Color = top_sky.lerp(bot_sky, float(y) / h)
		img.fill_rect(Rect2(0, y, w, 1), c)

	img.fill_rect(Rect2(0, h - 30, w, 30), Color(0.12, 0.13, 0.12))
	var wall: Color = b.get("wall_col", Color(0.6, 0.6, 0.6))
	var roof: Color = b.get("roof_col", Color(0.4, 0.4, 0.4))
	var side: Color = wall.darkened(0.28)

	var fx0 := 78
	var fx1 := 196
	var gy := h - 30

	var bh_ratio: float = clamp(float(b["h"]) / 40.0, 0.35, 1.25)
	var fy1 := int(gy - 78 * bh_ratio)
	var dx := 26
	var dy := 20

	for y in range(fy1, gy):
		var t0: float = float(y - fy1) / max(1, gy - fy1)
		var xa := fx1 + int(dx * t0)
		var xb := fx1 + dx
		img.fill_rect(Rect2(xa, y, xb - xa + 1, 1), side)

	for i in range(dx + 1):
		var t0: float = float(i) / dx
		var yline: int = fy1 + int(dy * t0) - dy
		img.fill_rect(Rect2(fx0 + i, yline, fx1 - fx0 + 1, 1), roof)

	img.fill_rect(Rect2(fx0, fy1, fx1 - fx0, gy - fy1), wall)

	var n_floors: int = clamp(int(float(b["h"]) / 4.0), 2, 9)
	var win_col := Color(0.78, 0.84, 0.82, 0.85)
	for fi in range(n_floors):
		var wy: int = fy1 + 8 + int(float(fi) * float(gy - fy1 - 14) / max(1, n_floors))
		for wx in range(fx0 + 10, fx1 - 8, 18):
			img.fill_rect(Rect2(wx, wy, 8, 6), win_col)

	img.fill_rect(Rect2(fx0, fy1, fx1 - fx0, 2), wall.darkened(0.4))
	var tex_thumb := ImageTexture.create_from_image(img)
	bld_thumb_cache[k_thumb] = tex_thumb
	bld_thumb_order.append(k_thumb)
	while bld_thumb_order.size() > 30:
		var oldk: String = bld_thumb_order.pop_front()
		bld_thumb_cache.erase(oldk)
	return tex_thumb


func _resource_icon_texture(kind: String, col: Color) -> ImageTexture:
	var s := 36
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var tr := Color(0, 0, 0, 0)
	match kind:
		"people":
			_fill_circle(img, Vector2(18, 11), 5.2, col)
			img.fill_rect(Rect2(13, 17, 10, 13), col)
			img.fill_rect(Rect2(9, 19, 4, 9), col)
			img.fill_rect(Rect2(23, 19, 4, 9), col)
		"scrap":
			_fill_circle(img, Vector2(18, 18), 9.5, col)
			for a in range(0, 360, 45):
				var v := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a)))
				_fill_circle(img, Vector2(18, 18) + v * 9.5, 2.6, col)
			_fill_circle(img, Vector2(18, 18), 4.2, tr)
		"wood":
			img.fill_rect(Rect2(5, 12, 26, 12), col)
			_fill_circle(img, Vector2(7, 18), 6.0, col)
			_fill_circle(img, Vector2(7, 18), 2.6, col.darkened(0.35))
		"food":
			img.fill_rect(Rect2(10, 10, 16, 20), col)
			img.fill_rect(Rect2(10, 10, 16, 5), col.lightened(0.15))
			img.fill_rect(Rect2(14, 6, 8, 5), col.darkened(0.25))
		"ammo":
			img.fill_rect(Rect2(15, 13, 6, 16), col)
			_fill_circle(img, Vector2(18, 12), 3.2, col)
			img.fill_rect(Rect2(15, 24, 6, 4), col.darkened(0.3))
		"fuel":
			img.fill_rect(Rect2(9, 14, 18, 16), col)
			img.fill_rect(Rect2(12, 9, 12, 6), col)
			img.fill_rect(Rect2(15, 10, 6, 4), tr)
			img.fill_rect(Rect2(9, 18, 18, 3), col.darkened(0.3))
		"med":
			img.fill_rect(Rect2(8, 10, 20, 20), col)
			img.fill_rect(Rect2(16, 13, 4, 14), tr)
			img.fill_rect(Rect2(11, 18, 14, 4), tr)
		"tech":
			img.fill_rect(Rect2(15, 5, 6, 7), col)
			var tri := PackedVector2Array([Vector2(10, 14), Vector2(26, 14), Vector2(18, 31)])
			for y in range(12, 32):
				for x in range(9, 28):
					if Geometry2D.is_point_in_polygon(Vector2(x, y), tri):
						img.set_pixel(x, y, col)
			img.fill_rect(Rect2(13, 22, 10, 3), col.darkened(0.3))
	return ImageTexture.create_from_image(img)

func _small_btn(text: String, cb: Callable, w := 56, h := 38) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.075, 0.90)
	sb.border_color = Color(0.36, 0.58, 0.52, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = Color(0.13, 0.22, 0.20, 0.96)
	sb2.border_color = Color(0.52, 0.78, 0.70, 0.9)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	_btn_press_fx(b)
	return b


func _circle_btn(text: String, cb: Callable, sz := 54, col := Color(0.40, 0.68, 0.60)) -> Button:
	# IFZ 那排深色圆钮：近黑圆底 + 一圈冷青描边 + 亮色符号
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(sz, sz)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var mk := func(bg: Color, bc: Color, bw: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bc
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(int(sz * 0.5))
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		return sb
	b.add_theme_stylebox_override("normal", mk.call(Color(0.05, 0.07, 0.075, 0.88), Color(col.r, col.g, col.b, 0.72), 2))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.10, 0.15, 0.145, 0.92), Color(col.r, col.g, col.b, 0.95), 2))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.16, 0.26, 0.22, 0.95), Color(col.r, col.g, col.b, 1.0), 2))
	b.add_theme_color_override("font_color", Color(0.88, 0.96, 0.92))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	_btn_press_fx(b)
	return b

func _build_menu() -> void :

	menu_panel = Control.new()
	menu_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(menu_panel)
	menu_bg_tex = TextureRect.new()
	menu_bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	menu_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_bg_tex.visible = false
	menu_panel.add_child(menu_bg_tex)
	var mbg := ColorRect.new()
	mbg.color = Color(0.04, 0.06, 0.07, 1.0)
	mbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_panel.add_child(mbg)
	menu_bg_rect = mbg
	_apply_menu_bg()
	var mv := VBoxContainer.new()
	mv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mv.offset_left = -190
	mv.offset_right = 190
	mv.offset_top = -250
	mv.offset_bottom = 250
	mv.add_theme_constant_override("separation", 14)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_panel.add_child(mv)
	var mt := Label.new()
	mt.text = "末日街区"
	mt.add_theme_font_size_override("font_size", 54)
	mt.add_theme_color_override("font_color", Color(0.92, 0.95, 0.72))
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(mt)
	var msub := Label.new()
	msub.text = "DEAD BLOCK · 守住你的街区"
	msub.add_theme_font_size_override("font_size", 18)
	msub.add_theme_color_override("font_color", Color(0.6, 0.7, 0.62))
	msub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(msub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 24)
	mv.add_child(gap)
	btn_continue = _big_btn("开始游戏", func(): _open_world_panel())
	mv.add_child(btn_continue)
	lbl_best = Label.new()
	lbl_best.text = "最高纪录：第 1 天"
	lbl_best.add_theme_font_size_override("font_size", 15)
	lbl_best.add_theme_color_override("font_color", Color(0.85, 0.78, 0.5))
	lbl_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(lbl_best)
	mv.add_child(_big_btn("局域网联机", func(): _lan_open_panel()))
	mv.add_child(_big_btn("设置", func(): _open_settings()))
	mv.add_child(_big_btn("制作名单", func(): _menu_credits()))
	mv.add_child(_big_btn("退出", func(): get_tree().quit()))
	var foot := Label.new()
	foot.text = "© 2026 末日街区 Dead Block　·　抖音号 37562893536　·　Powered by Godot 4（MIT）· 字体 Noto Sans SC（OFL）"
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", Color(0.66, 0.66, 0.68))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -38
	menu_panel.add_child(foot)
	var ver := Label.new()
	ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", "7.3"))
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -150
	ver.offset_top = -46
	ver.offset_right = -18
	ver.offset_bottom = -14
	menu_panel.add_child(ver)

	var btn_changelog := _small_btn("更新日志", func(): _open_changelog(), 96, 34)
	btn_changelog.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	btn_changelog.offset_left = 18
	btn_changelog.offset_top = -52
	btn_changelog.offset_right = 114
	btn_changelog.offset_bottom = -18
	menu_panel.add_child(btn_changelog)
	_build_changelog()
	_build_menu_panels()
	menu_panel.visible = false

const CHANGELOG: Array = [
	{"v": "8.43", "items": [
		"物资搜索照《无感染区》重做：楼里到底有多少、是什么，不再一打开面板就全摆出来。得有工人（或派小队）进去搜，搜寻进度条一格一格推进，搜到多少才露出多少，没搜到的格子显示问号", 
		"容量由建筑占地决定（面积越大越能装，30~130），种类由建筑类型决定（住宅偏食物木料、商业偏药品、工业偏废料弹药、学校机关偏研究），越点越像 IFZ 那种「资源/容量 130/130 + 五种资源芯片」的读法", 
		"搬运只搬已搜到的部分：工人一次只拿搜出来的那点，楼里剩下的按种类记账，面板格子会跟着减少，不会再出现「没搜就搬空」", 
		"搜寻进度写进存档：关游戏再回来，搜了一半的楼不会重置成没搜过", 
	]}, 
	{"v": "8.42", "items": [
		"修上一版牌子下面的连杆根本没画出来：代码里用了 MeshInstance3D 没有的 translation 属性、还给网格塞了 render_priority，两个运行时错误直接把这段吞了；现在改用 position，并按卡片真实半高算长度", 
		"连杆加了一条黑色描边杆：白框白车的杆子是白的，压在雪地上等于看不见，描边后任何背景都看得清", 
		"牌子里的图案全部收进框内留出内边距（上一版小人头顶脚底都压到框线上了）", 
	]}, 
	{"v": "8.41", "items": [
		"标识照《无感染区》重做：近黑战术卡 + 亮色描边 + 实心剪影（小人/车都是实心块，不是线稿），牌子顶上排一行小方块表示这个队几个人，一眼数人", 
		"汽车图案按车型区分，而且是侧面剪影：轿车（低趴带舱）、皮卡（驾驶室+货斗）、面包车（高箱）、卡车（驾驶楼+长货箱+三轴）、装甲车（船形车体+炮塔+炮管）；空车白框白车，有人上车绿框绿车", 
		"修牌子连杆断开：牌子浮在单位上方时只在贴近地面才画杆，中间空一截；现在杆子从牌子下沿一直连到地面单位，按缩放补粗，远看也连得住", 
	]}, 
	{"v": "8.40", "items": [
		"流畅度：建筑空间哈希改成按「占地圆覆盖的所有格」注册（原来每帧每只丧尸都要多扫一大片格子），避障从 3 遍降到 2 遍，贴楼前先用外接方框廉价否决，不规则楼的多边形逐边循环只在真的压上去时才跑；丧尸逻辑单帧耗时从 9~14ms 掉到 1~3ms", 
		"流畅度：点击拾取不再对全城 3600 多栋楼逐个做多边形射线求交（以前点一下建筑要几十毫秒、像点了没反应），改成先沿视线走廊查网格再对附近十几栋精算", 
		"流畅度：拖镜头/双指缩放的事件合并到每帧只更新一次相机（原来一次拖动会来好几个事件、每个事件都整套重算相机+雾+胶片颗粒，手感又重又飘）", 
		"流畅度：白天/黑夜稳定时不再每帧把太阳、环境光、雾、调色几十个参数重写一遍；FPS 文字改成每半秒更新一次", 
		"流畅度：寻路图重建做了 0.7 秒节流，连续放墙/拆墙时不会再一顿一顿地整图重算", 
		"流畅度：远处丧尸的步进摊到 2 帧一拍（速度不变），帧时间峰值明显压低", 
	]}, 
	{"v": "8.39", "items": [
		"修联机玩一会儿闪退：每分钟自动存档改成后台线程写盘，主线程不再卡几秒被系统当无响应杀掉；同步存档前先把后台写盘排干净，避免同一个文件两边抢写", 
		"修队友重进还要重选总部：房主记着他上次的营地坐标和全部设施，队友再进房自动把总部和围墙/塔/大门摆回原位（并且直接置为已完工，塔配上守卫），进游戏不用再选点", 
		"修联机掉线丢进度：队友被房主退出/断线时会先存盘再关房；房主那边队友一掉线也立刻落盘，程序崩了也丢不了他的基地", 
		"修重连时被房主进度覆盖：房主同步只带世界进度（第几天/季节），不再把房主的资源、总部血量、建筑归属硬灌给队友，队友的家底和楼不会被串成房主的", 
		"修队友掉线后小队标识不释放（每掉一次线漏一批节点，越玩越卡）；修重连时误弹「两个营地离得太近」；修右上角延迟文字每帧拼字符串", 
		"修地图传输进度条的百分号格式报错（发送/接收地图 0% 那两行在真机上每帧刷错误日志）", 
		"修联机时查询已断开 peer 的延迟会报 null；开房时重复连接信号导致的重复回调", 
	]}
	, {"v": "8.38", "items": [
		"房主可以先开好房间、把地图加载好、自己直接进游戏（不用干等队友）", 
		"队友随时进房：房主在后台把当前地图压缩分块推给他，队友本机生成同一座城后直接进游戏", 
		"队友进游戏后房主立刻把当前进度同步过去：第几天、季节、资源、总部血量、建筑归属与库存、哨塔，看到的不是重新开的新局", 
		"地图传输带断块重传和进度显示，手机上一口气灌十几包不再只收到第一块", 
	]}
	, {"v": "8.37", "items": [
		"联机存档和单人存档彻底分开：联机时存档只写 user://lan_save.json（客户端写 lan_save_client.json），单机存档再也不会被联机进度覆盖", 
		"房主开房可直接读回上次联机进度：同一张地图时自动加载（日夜/资源/总部血量/建筑归属与库存都在），不用重新选总部；队友一进房就实时同步房主当前地图 + 最新进度", 
		"队友中途退出：他的小队下线消失，建筑/哨塔/总部标识留在图上（镜子，不参战不受攻击），房主可以继续玩；房主退出会通知队友一起退出，各自保存", 
		"联机右上角新增小字：两名玩家名字 + 实时延迟 ms，在线绿字、离线白字", 
		"联机自动存档改为每 1 分钟一次（不分昼夜），返回菜单时也会自动保存", 
		"修雪地上一条条黑杠：真凶是楼底那片「接触阴影」（AO）——强度过高、还比楼脚印大 5 米，斜看成了一条条黑杠；现在强度砍到 0.2~0.3 并贴齐楼脚印，雪地恢复干净", 
		"哨塔存档补上守卫人数/枪型/血量，读档后不会变成没人不开火的空塔；读档恢复季节；换地图时清联机缓存", 
	]}
	, {"v": "8.36", "items": [
		"修「房子长在马路上」：生成时先把所有路面按 26 米网格记账，每栋楼检查楼心/楼角到路中线的距离，压到路面的楼直接不生成（OSM 补洞和程序化补的楼也一并过滤）", 
		"四季系统：每 9 天换一季（冬→春→夏→秋循环）。冬天屋顶压雪、地面全白；春天雪退、草地转绿；夏天草色最深、地表发暖；秋天转黄褐、落叶色", 
		"换季是实时的：地面颜色/雪量/植被、全场建筑屋顶的积雪盖（新加的着色器项）同时切换，顶栏时间前面会显示当前季节", 
	]},
	{"v": "8.35", "items": [
		"画面整体换成《无感染区》的冬季航拍调：地面着色器新增雪盖项，整片压成灰白并保留车辙/裸土颗粒，天空、雾、环境光一起调亮调冷", 
		"建筑配色跟着改：屋顶压成积雪灰白、墙体和细节整体去饱和，远看就是一片灰白城市里零星深色屋顶", 
		"功能建筑（总部/厨房/仓库/研究/农场/避难所等）在屋顶盖一层半透明绿块 + 细亮边，被攻破的建筑改盖红块，俯视时和自己占的地盘一眼分清", 
		"UI 重做：顶栏压黑加青绿细边，每种资源改成带同色边框的小方块芯片（大数字 + 小名称）；右侧新增一列圆形深色功能钮（地图/小队/设置），顶栏原来那三个方形按钮收掉", 
		"建筑/单位头顶徽标改成近黑圆盘 + 高亮描边 + 白色符号，和《无感染区》的圆形标识一个路子；小地图改深青黑底 + 白色虚线边框，自有建筑绿块、被攻破红块", 
		"新增职业系统：每个幸存者自带搜刮/工程/医护/战斗/炊事五种职业之一，派驻到对口的岗位效率 +35%，不对口只有基础效率", 
		"新增需求系统：人会饿、会累。饥饿到 75 会自动去吃 1 份食物，没食物就掉效率、饿到 96 开始掉血；干活掉体力、夜里回体力，饿/累都会直接削弱劳动和战斗", 
		"建筑面板新增「在岗 N 人 · 劳动等效 X 人」和每个人的职业/饥饿/体力，并加了「按职业补岗」按钮：优先挑职业对口的无业游民", 
		"小队列表每人一行职业与队伍平均劳动效率；左上新增人员总览（总人数/空闲/在岗/挨饿），天亮产出按在岗劳力的实际效率结算", 
		"武器系统重做：手枪/步枪/冲锋枪/霰弹枪/狙击枪五种，各有伤害、射速、射程、每发耗弹；小队可在小队列表按「枪」循环换装，换装要花研究点/废料/弹药", 
		"哨塔改成必须派警卫才开火（无人值守不开枪），塔的伤害/射程跟着配的枪走，每多一名警卫伤害 +18%、射速略快；换武器按钮直接显示当前枪型", 
		"幸存者开火改成真消耗弹药（霰弹枪一发吃 2 发），子弹打空后近距离会用枪托肉搏（伤害很低），不会站着不动", 
		"注意：这一版换了新包名 com.deadblock.survivor，是一个全新应用，旧包 com.deadblock.lancoop 不会自动覆盖，存档和联机 IP 历史也不迁移", 
	]},
	{"v": "8.34", "items": [
		"修「玩一会闪退」：建筑详情面板原来每帧都在重建 280x172 的缩略图纹理（每秒 60 张纹理创建/销毁），手机上几分钟就把显存/驱动拖崩。现在面板只在内容真的变了才刷新，缩略图按建筑缓存复用", 
		"顶栏 / 任务栏 / 建筑面板从每帧刷新改成 5Hz，不再每帧遍历全场 3900 栋楼", 
		"选总部的候选计算从 3900×3900 全量双循环改成 24m 网格分桶查邻居，连通区大小也按格缓存，手机上不再卡几分钟", 
		"联机镜像兜底：世界节点失效时不再往空世界挂节点，对方设施镜像上限 600 个；丧尸镜像释放时同步清掉映射表，避免越积越多的空壳", 
		"雾同步每 0.5 秒最多发 600 格，剩下的下一拍继续，避免一次塞进超大 RPC", 
		"新增「设置 → 其他 → 诊断日志」：内含版本、内存、节点数、帧率和崩溃前最后一次心跳，闪退后再看一眼就知道卡在哪", 
	]}, 
	{"v": "8.33", "items": [
		"对方标识尺寸重做：本地方块卡选中时是 0.030、平时 0.0218，上一版按 0.5 缩太小（实际只有三成多），现在按 0.68 缩放，看着正好是自己的一半，边框和人形也提亮了，远看也认得出", 
		"联机全流程排查修复：丧尸镜像清理（房主那边没了的丧尸不会在客户端留幽灵）、雾只发新探明格子、搜刮锁顺序、进楼占用检查、对方营地/建筑归属、开局计时重置等", 
		"联机面板返回时主动断开连接，对方能立刻收到「房主离开」并回到联机界面", 
	]}, 
	{"v": "8.32", "items": [
		"修「对方的任何东西都不显示」：换地图 / 开局重建世界时，对方那套镜像节点被一起清掉了，但旧的句柄还留着，同步过来的数据全被跳过。现在每次同步都会自检、发现节点失效就整组重建，对方总能显示出来", 
		"对方标识改成和自己一模一样的样子：同样的方块卡片 + 头顶字母，灰色、整体 50% 大小；小队按队伍聚合成一块标识，不会再一人冒一个点", 
		"对方的防御塔 / 围墙 / 大门也在自己上方挂同款灰色小卡片，点模型能开只读面板", 
		"联机界面的「房主 IP」输入框旁边加了最近 3 次连过的 IP，点一下直接填进输入框（下次启动还在）", 
	]},
	{"v": "8.31", "items": [
		"队友的标识终于看得见了：小队胶囊、血条、头顶「对方」标签、防御塔/围墙/大门全部补上灰色模型，整体比自己的一方小一半，一眼能分出谁是谁", 
		"之前对方的防御塔显示成一个方块、其它设施干脆没有模型——现在塔是带顶板和枪管的圆塔，围墙和大门按真实尺寸出块，营地范围环也缩小到一半", 
		"对面的东西只能看不能动：点对方的楼会弹出只读面板，标题写「对方 · xxx」、注明归属和「只能查看」，里面所有按钮都灰掉（派驻、召回、优先级、拆除这些点了也只会提示不能操作）", 
		"对方的哨塔、围墙、大门也能点开只读信息卡；对方的队员点不到、选不中，也不会被派出去搜刮对方的营地楼", 
		"联机对局每 3 分钟自动保存一次（房主和客户端各自存到自己那一格），不用再担心打到一半崩了从头来", 
		"房主退出或断线后，客户端会自动结束对局并回到联机面板，显示「房主已经退出 / 断线，房间已关闭」，不再傻留在游戏里", 
	]},
	{"v": "8.30", "items": [
		"修「客户端生成到一半，房主看到对方离开了房间」：ENet 默认 30 秒没回包就判掉线，客户端拼 5MB 地图时主线程卡一阵就被误杀。现在把联机超时放宽到两分钟，并把植被/街道杂物这些大块生成拆成多帧出（期间照常收发心跳）", 
		"掉线的判定和提示更准：真的断开才提示，生成慢不会再被当成离开房间", 
	]},
	{"v": "8.29", "items": [
		"修「双方就绪后房主点开始，两边一起闪回主菜单」：开局的瞬间把主菜单 / 设置 / 存档面板一并关掉再进选总部，不再被主界面盖住", 
		"远程视角 3D→2D 的转折点上调 150%（原来 156/208 米平视转俯视，现在 390/520 米），中远距离拉远也保持有体积的斜视城市", 
		"联机大厅按身份分界面：进房间的客户端只看到状态和进度，创建房间 / 加入 / 选地图 / 发送 / 开始这些房主按钮全部隐藏", 
		"房主开局前可以先选地图来源：上次下载的地图、已有存档（房主继续自己的营地，队友在同图新开）、或新建地图（在地图上选点 + 选范围 1.2/1.8/2.4/4km 后现下现建）", 
		"村口状态卡加「地图：xxx」一行，选完地图能一眼确认发的是哪张", 
	]},
	{"v": "8.28", "items": [
		"联机房间重做：房主生成地图后先发送并等对方「就绪」，面板上直接看到房主 / 客户端两侧状态（未开始 / 生成中 / 接收地图 3/20 / 就绪 ✔），双方都就绪房主才出现可点的「开始游戏」，点了两边同时进同一局", 
		"修「房主发完地图就没反应、客户端卡在接收 1/20」：地图分块改成一块一帧地慢慢发，不再一口气把 ENet 发送队列灌爆；客户端缺块会自动要求房主补发（最多 5 次），不再因为丢一块整张图就废掉", 
		"手机 / 平板画面：每栋楼底下补了一层接触阴影（乘法贴地暗部，一次绘制），兼容渲染器没有 SSAO 也能看出楼与地面的接触关系", 
		"最高画质调光：环境光压低、太阳抬高、投影浓度加重、对比与饱和度重新配比，画面不再灰白一片", 
	]},
	{"v": "8.27", "items": [
		"平板适配（iPad / 安卓平板一起）：顶栏以前按宽屏排，4:3 屏上「小队/地图/设置」和倍速按钮整块被顶出屏幕右边。现在顶栏按屏幕逻辑宽度自动分档收缩：字号、按钮、间距逐档变小，实在放不下就只留资源名和数值，右半边按钮永远留在屏幕内", 
		"窗口尺寸变化（旋转、分屏、改分辨率）时顶栏会立刻重排，不再需要重启游戏", 
		"修「开局选总部时 2D 俯视有影子、斜视没有影子」：选总部阶段主循环直接跳过光照刷新，阴影距离和开关一直停在进入该阶段那一刻，切到斜视/近距离就不再有投影。现在这个阶段也每帧按当前视距更新阴影范围，昼间视角一致", 
	]},
	{"v": "8.26", "items": [
		"修「某一片区域一栋楼都没有」：OSM 里超大的建筑（商场、厂区、车站、围合院落）以前因为边长超过 220 米被整块丢掉，地图上于是留下边缘笔直的空缺。现在按约 36 米切成一排排厂房式建筑，轮廓内填满、轮廓外留空", 
		"城市内部的空洞补上程序化楼群：只补「周围一百多米已经有一堆楼、这一格却空着」的地方，城外空地和公园不动，最多补 340 格，避免拖慢帧率", 
	]},
	{"v": "8.25", "items": [
		"寻路重做了一遍：现在把 OSM 真实路网当成「可行走走廊」直接刻进寻路图，街道不会再被相邻楼的包围盒吃掉。全图可走格子从 49% 提到 72%，最大连通区占 98.7%", 
		"地图按数据真实范围铺设，不再信任文件里那个可能偏小的 size：边缘整片街区不会再被判成「越界」丢掉（这就是有些地区一片空地的原因）", 
		"不规则楼（L 形、凹字形、围合院落）按真实轮廓挡人，外接矩形里本来能走的院子、过道不再变成看不见的墙", 
	]},
	{"v": "8.24", "items": [
		"修「走到中间原地转两下就不动了」：卡住时原来看门狗试满 8 次就把这条指令直接取消，人就地站住再也不动。现在玩家的移动指令不会被丢掉，卡住就每 1.4 秒脱困一次，直到真的走到", 
		"被两栋贴在一起的楼夹住（老城区楼缝只有几十厘米，左右推力正好抵消）时，会一步挪到最近的、真站得住的空地（≤14 米）再继续走；周围彻底没有落脚点时朝目标硬推 6 米，保证一定有位移", 
	]},
	{"v": "8.23", "items": [
		"找到「地图中间有一条看不见的河」的真凶：几何推挤里有一段「把人推出河道」的代码漏了 river_on 开关，OSM 地图上根本没有那条河，却在地图正中凭空横着一条 16 米宽的阻挡带，人被它在中间拦住、只能上下徘徊。已经补上开关", 
		"大块不规则楼（车站、厂房、围合院落）改成按真实多边形阻挡和推挤，不再用外接矩形；以前那圈矩形会把旁边的街道、院子一起封死，看上去就是「过不去」", 
		"卡住时不再朝墙硬撞：每帧试七个方向，谁能真挪动就走谁（沿墙滑行）；连续 6 秒还在原地打滑的，短时忽略楼体直线穿出去，脱困后自动恢复碰撞", 
		"移动指令不再固定 75 秒掐断，按距离给时间（60–320 秒）。以前几百米的指令走到一半就被取消，看起来就是「走着走着站住」", 
		"开局选总部只能在地图数据范围内平移（原来能挪到 0.92 倍地图），不会再挑到数据范围外那片一栋楼都没有的空地", 
	]},
	{"v": "8.22", "items": [
		"修雾全图不散：雾的着色器里有一个变量在声明之前就被使用，编译失败后整片雾面退化成不透明白色，营地周围 500 米和队伍走过的地方都清不掉。已按正确顺序声明，并给取样坐标加了夹紧",
		"再给寻路兜两层底：方向扫描八个方向全判死时先用小步脱困，连续几次完全不动时沿目标方向把人挪到最近的空地上（最多 9 米），保证不会出现彻底站死",
	]},
	{"v": "8.21", "items": [
		"修「点了移动指令队伍完全不动」：8.20 里加的一条守卫是「下一步是阻挡格就不许动」，人站在楼边或地图边界（格子图没覆盖到的地方）时八个方向全被判死，于是整队彻底站住。这条已撤掉，改由几何推挤去绕墙",
		"修「绕路绕到一半弹出走不到那儿」：总进度看门狗只看直线距离，绕一栋楼时距离会先变大，于是被误判成卡住并强行收队。现在只要人真的走过 1.2 米就重置判定，绕路不再被打断",
		"雾恢复成任意视角高度都能看到：8.20 里拉远就把雾片隐藏了，现在改成永不隐藏、只按高度变薄（远看约 22% 浓度）",
	]},
	{"v": "8.20", "items": [
		"修「队伍卡在原地上下徘徊、像中间有条看不见的河」：卡死计时原来被「路点到达」的假位移一直清零，人抖一分钟都不会触发脱困；现在按「离目标最近距离 4 秒没变近」来判定，一卡就强制朝目标硬走（涉水/穿窄缝），同时 A* 不再把楼和水的格子判成绝对禁止，而是加 9 倍代价——能绕就绕，绕不过也不会让人站死",
		"寻路格子补了三个真 bug：网格尺寸变化时旧阻挡位没有清零（会凭空留下整条「隐形墙」）；只有外接圆、没有长宽的老楼按大圆算，在楼外圈出一大片走不过去的死区，现在用多边形包围盒补齐；粗格路点落在楼里时会被人往墙里带，现在投到最近的空地",
		"雾不再是一块大方形：雾片边缘按到边界的距离淡出，颜色压暗（不再刷白墙），格心按圆补雾、相邻格互相重叠，读档和老图也不会出现直角方块",
		"镜头一拉远（超过约 95 米）雾片自动隐藏，全局视角能看清整张地图，不再是满屏白块；中近距离仍保留雾",
	]},
	{"v": "8.19", "items": [
		"修「队伍无法从地图右边走到左边 / 过不去地图中间」：OSM 真实地图没有程序化河流，但河道宽度默认 16 米，寻路里凭空生成了一条看不见的水带挡在地图正中；现在没有真河就不生成水的阻挡格。实测跨 650 米的指令路径 644 个路点、终点误差 0.3 米，反方向 585 个路点、误差 0.6 米",
		"雾不再是大方块：雾格从 100 米缩到 16 米（1400 米地图 14×14 格 → 88×88 格），边缘按格子柔化，读档补格也不会露方角",
		"选中队伍的白框回来了：白框尺寸比图标小了，被压在图标底下看不见；现在白框比图标大一圈",
		"夜里暗角减弱一半（0.30 → 0.15），白天保持无暗角",
	]},
	{"v": "8.18", "items": [
		"HUD 换皮：亮绿描边、大圆角按钮全部换成暗炭底 + 细琥珀描边，上下加渐隐压条，不再像原型界面",
		"单位标记缩小约一半并半透明，绿人头不再糊在街上盖住人；选中框改成呼吸缩放",
		"日照角度压低（正午 -34°、傍晚 -14°）并转 52°，楼房和街道有长影子，画面不再是平的",
		"夜里营地自动亮两盏暖光（不吃阴影预算），配合手电筒有据点感",
		"面板/按钮/提示条动效（v8.17 已做）继续沿用：弹入、按压回弹、资源涨红降绿、任务打勾脉冲",
		"无线电、雨、警报、环境风声保留，雨天雾更浓",
	]},
	{"v": "8.17", "items": [
		"寻路彻底换血：总部候选楼必须「贴着大路网」（连通区 ≥1500 格），搜索半径 26 → 45 → 70 → 105 → 150 米自动外扩；以前营地会被选进『回』字形楼的天井，出门四面是墙，点哪都不动",
		"玩家指令的寻路预算和丧尸彻底分开（原来全帧共用一个预算，几十只丧尸把预算吃干，玩家点一下就被判超时、只拿到一截假路径）",
		"远距离先走 4 倍粗网格再逐段用细网格校验，几十米的绕行不再被算力截断；实测 66 米指令从 2 个路点变成 31 个，队形间距 1.1–2.5 米",
		"新增全方向通达性体检：基地四周 3 圈 × 16 方向下指令，11/11 全部能走到目标（终点误差 <5 米）",
		"UI 动效全面铺开：面板 0.93→1.0 弹入淡入、按钮按下缩放回弹、提示条弹入、资源数字变动绿涨红降并放大、任务完成打勾脉冲、选中框呼吸、单位标记出现弹出、倍速切换脉冲",
		"点地板下指令会出现一圈向外扩散的波纹，手感从『点了没反应』变成『点到了』",
		"新增无线电广播系统：底噪 + 打字机逐字显示 + 警报提示音，夜袭、天亮、商队、天气都会收到广播",
		"音效层补齐：UI 点击声、面板展开声、夜袭警报、环境风声（夜里更响），全部程序化生成，体积很小",
		"新增天气：会下雨（屏幕雨丝 shader、雾加浓、偶发闪电），雨天能见度下降",
		"丧尸逼近营地时屏幕边缘泛红，越近越强并随距离脉冲——不用看小地图也能感觉到尸潮在靠近",
		"昼夜切换压黑过渡；远视野不再纯顶视，保留 10° 倾角，楼房有体积感",
	]},
	{"v": "8.16", "items": [
		"修「队伍走到半路突然全体立正、再也不动」：A* 的『目前最优节点』原来用直线距离、却拿曼哈顿距离去比较，几乎永远判不出来，长路径一旦超预算就返回一小截假路径；走到那一截尽头就原地解散",
		"寻路启发式改成 octile（和八方向步价一致），同样地图下扩展的格子少一个数量级；指定移动的算力预算提到 1.28 秒、弹堆上限从 6 万提到 26 万，长距离绕行不会再被截断",
		"修「明明离点的地方还差几十米，队伍却站齐就算到了」：只有离目标 3.2 米以内才算到达，否则继续走",
		"点一个楼里/河里的位置，目标会自动吸附到最近能站的格子上，不会再让人贴着墙根磨半分钟",
		"贴墙站位时不再被判成『站在楼里』而反复瞬移；寻路格子的余量和人物推挤半径对齐，路径不会穿进身体挤不进去的缝",
		"人不会再走进河里（桥面除外），会自动沿河岸滑；总部候选点会排除河带，营地格子会先清出一小块空地，避免『一出生就被水围住、怎么点都不动』",
		"加了三层兜底：正前方被挡就按固定一侧绕障；完全没路就朝目标方向 16 方向扫描硬走；四周连半步都站不下（卡进墙缝）就往外挪一点。真正走不到时会弹提示『走不到那儿：中间隔着楼或者河，换个地方点』，不再默不作声地停住",
	]},
	{"v": "8.15", "items": [
		"修「三倍速玩着玩着整个卡死不动」：根因是所有丧尸每帧都在遍历全城近 4000 栋楼来找车/塔/墙/楼，56 只丧尸时单帧 AI 要 347ms，帧越长走得越远、又要重算，直接雪崩",
		"建筑加了空间索引（按 24 米格子分桶）：找目标从「扫全城」变成「只查身边一小块」，丧尸 AI 从 347ms 降到个位数",
		"寻路重写：阻挡判定改成位图，A* 复用数组不再每次新建字典，并且加了每帧 3.2ms 的时间预算——算不完就先走到目前最优的位置，下一帧接着算，绝不会一口气卡住",
		"丧尸被分割成分帧轮转：离总部 45 米以外、雾里看不见的每 3 帧才算一次，步长补 3 倍，远处观感不变但 CPU 省三分之二",
		"掉帧保护：单帧步长封顶，彻底堵死「掉帧→步长变大→更多重算→更卡」的雪崩循环",
		"楼被啃塌、墙被啃穿不再整图重建寻路（原来一次 485ms 的硬卡顿），改成只放开那几格，瞬时完成",
		"河面原来是纯黑一块：换成带波纹和菲涅尔提亮的水面着色器，兼容渲染器下也有水感，不再是黑洞",
		"顺手修掉几处急转弯甩出的白色锐角楔子（路面斜接倍数收窄）",
	]},
	{"v": "8.14", "items": [
		"建筑不再是四面光墙皮：每层都开窗，底层换成门脸——卷帘门、玻璃店面、封死的板、门洞，各楼随机，街面终于有门窗",
		"窗户做成独立的框+玻璃两层，暗玻璃带一点反光，少数窗户夜里亮暖黄；另有钉死的封窗板和掉玻璃的黑窟窿，破败感明显",
		"每栋楼自己的窗节奏：间距、窗户大小、层高、封窗比例都不一样，同一条街不再一个模子",
		"墙面贴图扩到 9 套，新增条石砌体、褪色蓝白压钢板、毛坯空心砖；仓库/工业楼走铁皮彩钢，住宅走砖石瓷砖",
		"屋顶加杂物：水箱、风机、通风管、天窗、楼梯间，按屋顶面积随机铺，俯视不再是一块灰板；屋面加了积水和油污暗斑",
		"外墙配色往废土暖灰推，压掉贴图的冷蓝；墙根返潮积灰保留",
		"路面重做：沥青、水泥方砖人行道、碎石土肩三套贴图，加大尺度斑驳、油污积水、裂缝和路肩碎石，地面不再是平涂一块灰",
		"修掉路上一片片白色斜条纹/白楔子：以前每段路单独画平行四边形，转弯外侧裂出楔形缝露出地面；现在整条路按折线连续铺，缝隙没了",
		"主干道两侧补 1.15 米低路缘人行道；小巷只留一层路面，不再叠出一地白条",
		"路网只画车行道与步行街，人行小径不再一条条铺出来；路宽整体收窄到街巷尺度，不再把整片街区刷成一个停车场",
	]}, 
	{"v": "8.13", "items": [
		"建筑外墙换成实拍质感贴图：灰色预制混凝土板、剥落抹灰露砖、红砖墙、锈蚀波纹铁皮、掉瓷的白色小方砖、火烧碳化混凝土，一共 6 套，按楼型和随机种子分配",
		"三向投影铺贴，不拉伸不接缝；墙面按真实尺寸重复（约 5–6 米一节），楼越高节数越多",
		"墙根加了返潮积灰渐变，越靠地面越脏；屋顶单独走水泥砂石顶，不再出现墙面花纹",
		"旧配色只保留色相和明暗差，不再把贴图压成黑块，夜里也不会整片发灰",
	]}, 
	{"v": "8.12", "items": [
		"寻路网格按地图尺寸自适应：1.4 公里图用 1.6 米细格（巷子也能走），2.4 公里 2.2 米，4 公里 3.2 米，三种图都能覆盖到地图边缘，不再有“地图边上点不过去”", 
		"斜河阻挡改为只沿河道逐行填格，1.4 公里图加载不再因为逐格扫全图卡住", 
	]}, 
	{"v": "8.11", "items": [
		"寻路网格改成覆盖整张地图：以前固定 800 米见方，地图边上的街道（1.4 公里的图有近一半）根本进不了网格，点地面就是走不过去", 
		"建筑物阻挡改用真实外框（矩形），不再用“外接圆”——外接圆半径是对角线的一半，会把楼边的马路整条堵死", 
		"狭窄处允许贴着墙角斜着挤过去，不再一根筋地绕大圈", 
		"起点/终点落在楼里或花坛里时，自动吸附到 30 米内最近的空地，不再直接判定走不到", 
		"寻路改成堆排序，远距离寻路不再半路放弃；实在到不了时会限步走到最近的可达点，也不会再把整张图扫一遍导致卡顿", 
		"河流阻挡只算一次并缓存，造墙等触发重建不再重复算整张图", 
	]}, 
	{"v": "8.10", "items": [
		"修雾面上一排排圆洞：读档恢复已探明区域时，以前是在每个 100 米格子中心画一个圆，格与格之间留下没散掉的雾，于是整片雾变成圆点阵；现在按整格铺满，探明区连成一片", 
		"联机同步过来的探索格现在也会真的散雾（以前只更新了格子标记，雾还盖着）", 
	]}, 
	{"v": "8.9", "items": [
		"修独立队伍标识要点两下才选中：以前任何一列第一下都只算“展开”，现在只有真的挤成一摞（同列两张以上）才先展开，独立标识点一下就选中", 
		"更新日志面板改自适应屏幕大小，右侧滚动条加宽加亮，手指可以直接拖着正文滚，不用去抠细条", 
	]}, 
	{"v": "8.8", "items": [
		"队伍标识是否并成一列改按屏幕距离判定：屏幕上挨着的队伍就堆进同一列，近距离两支队伍不再各占一个位置、看着像间隙变大", 
		"卡片间距按真实图标高度算，展开态只剩一丝细缝，整列明显变短", 
		"展开后整列若顶到屏幕上沿，整摞自动下移，最上面那张不会被屏幕裁掉", 
		"点击命中同步改按屏幕距离，点一下能可靠展开整列", 
	]}, 
	{"v": "8.7", "items": [
		"队伍标识框改圆角卡片：圆角描边 + 同色柔光 + 圆角深底，不再是硬方角", 
		"车辆标识同步改圆角，和队伍标识观感统一", 
		"展开态间隙压到几乎贴合", 
	]}, 
	{"v": "8.6", "items": [
		"展开改为以最下面那张标识为基准向上展开，最下面那张不动", 
		"展开/收缩改成逐张动画：下面的先动、上面的依次跟上，像卡槽被从下往上抽出来，不再整列一起跳", 
		"压缩态点一下只展开、不选中队伍；展开态再点才选中/取消", 
		"展开 5 秒无操作自动缩回压缩堆叠", 
	]}, 
	{"v": "8.5", "items": [
		"队伍标识整体缩到 65%，远景不再糊一大片", 
		"多支队伍聚在一起时压缩成一摞：下面的标识盖住上面那张的下半，逐层叠起来", 
		"点一下压缩态那摞就展开成竖列，5 秒无操作自动收回", 
	]}, 
	{"v": "8.4", "items": [
		"竖列卡槽式堆叠：沿屏幕向上方向排列，修掉俯视时沿世界 Y 堆叠全叠在一坨的问题", 
		"字母标签挪到卡片侧上方，不再压住上面那张卡；落地连线只画在最下面那张", 
		"队伍多时整列自动压缩间距，保证一摞不顶出屏幕", 
	]}, 
	{"v": "8.3", "items": [
		"修倍速：1x/2x/3x 之前队伍移动速度一样，现在倍速是整个世界的倍速，移动、采集、建造等耗时全都跟着变", 
		"联机时倍速以房主为准：客户端改倍速会被拒绝并提示，房主改完自动同步给所有人", 
		"修队伍标识点击没反应 / 误选中后面建筑：拾取半径改成按屏幕像素算，镜头拉远也能点中", 
		"点击判定放宽，手指轻微晃动不再算拖动", 
	]}, 
	{"v": "8.2", "items": [
		"雾退回世界空间雾面（三层不同高度），不再整屏糊一层灰、像给镜头捂塑料袋", 
		"雾面加掠射淡出，近视角不再压成一排竖条纹", 
		"开局以总部为中心 500 米无雾，队伍走过的 100 米范围内雾散开", 
		"修 Overpass 服务器过载时返回残缺数据却被当成成功并写缓存，导致偶尔不生成大部分建筑；旧缓存全部作废", 
	]}, 
	{"v": "8.1", "items": [
		"雾改成屏幕空间整屏雾（实测太糊，已在 8.2 回退）", 
	]}, 
	{"v": "8.0", "items": [
		"未探索区域改成世界空间两层雾面，未探索的车辆与丧尸先隐藏，探索后出现", 
		"开局总部周围 500 米保持清晰", 
	]}, 
	{"v": "7.0 – 7.9", "items": [
		"局域网联机成型：房主/客户端、地图与丧尸潮同步、断线重连", 
		"犬（训犬）、车辆与用车代步、建造/修墙/搬空/任务等系统逐版打磨", 
		"面板与操作手感、崩溃与帧率逐版修补（这段期间没有逐版本留档，只记大项）", 
	]}, 
	{"v": "6.6", "items": [
		"绿地不再刷成整块深绿塑料布：草坪/公园/球场/林地改用实拍泥土贴图，土面上长斑驳草皮（带枯黄、边缘破碎），远看是荒地而不是绿漆", 
		"工业场地、停车场、硬地也换成贴图化的废土/焦土，颜色从冷蓝灰拉回土褐，不再像水磨石地板", 
		"水面重做：从亮蓝绿改成深浊水色 + 高光反射，不再是地上一块纯黑/墨绿方块", 
		"消平铺：扭曲幅度加大、远景彻底换大尺度粗层，并叠加大范围明暗与色偏，俯瞰不再出现棋盘格重复", 
		"地面加碎石干草杂点，中近景不再是均匀一张布", 
		"新增调试开关 SKIPBLD（拍照时隐藏建筑，只留地表）", 
	]}, 
	{"v": "6.5", "items": [
		"地面大改：换成 9 张实拍废土泥土贴图（干裂、湿暗泥沼、污染泥沼、焦黑、泥泞战区、辐射、冻土、腐殖、工业废土）", 
		"每片街区按真实 OSM 土地构成自动选土质：绿地多→腐殖土，普通城区→干裂废土，工业区→焦黑/工业废土，靠河→湿暗泥沼", 
		"地面加了远近两套尺度：近看有颗粒和裂纹，拉远自动换大尺度不再出现贴图方砖重复", 
		"整片地表增加去饱和和灰烬斑块，土色压成灰褐废土色，不再是发亮的橙红橡胶垫", 
		"修复屋顶三角化失败导致的大块纯黑空洞（楼房像被挖了个洞）", 
		"地面贴图亮度统一，不再有某一整块地黑成洞", 
		"高画质：阴影不再压成死黑，环境光加强、对比度调低，暗部有细节", 
	]}, 
	{"v": "6.4", "items": [
		"高画质：白天影子全程可见（以前镜头拉远就整个关掉，画面因此一片平），并按距离自动撑开阴影范围", 
		"高画质：全分辨率渲染 + 2x MSAA + TAA 抗锯齿，边缘不再发糊", 
		"高画质：主光加强、环境光压低，明暗对比出来，楼体才有体积", 
		"高画质：体积雾密度减半、景深雾减弱，不再整屏蒙一层灰白", 
		"高画质：环境光遮蔽加强，楼根和墙角的接触阴影更实", 
		"窗户：白天亮灯比例从 10% 降到 5.5%，暖黄收敛，不再整栋楼像在发光", 
		"太阳角度压低，影子拉长，街区和楼群的层次更明显", 
	]}, 
	{"v": "6.3", "items": [
		"修复队伍标识缩放无效：每帧重设朝向时把放大倍数一起覆盖了，等于白放大", 
		"标识在近景/中景/远景屏幕上大小一致，远景不再缩成一粒沙", 
		"远景时标识自动抬高，不压在建筑类型图标上；近景不抬，避免跑出屏幕", 
	]}, 
	{"v": "6.2", "items": [
		"下载重做：改成整块一次拉取（一条连接，服务器算完一次吐完），不再切 9 块各等各的", 
		"下载节点换成真正有中国数据的全球镜像，去掉只存本地数据的瑞士/日本节点（对西安只会返回空）", 
		"下载超时放宽到 330 秒：overpass 要先算 1-3 分钟才吐数据，等太短等于必失败", 
		"下过一次的范围会整块缓存，同范围再进秒开", 
		"整块失败才退回分块下载，分块同样放宽超时", 
	]}, 
	{"v": "6.1", "items": [
		"修复 4km / 2.4km 只生成一小块：以前某块下载失败会直接跳过，现在缺块就一直重试，不再交半张图", 
		"下载不完整时不会覆盖旧地图：已下好的块会缓存，再点一次只补缺的那几块", 
		"下载：自动记住上次成功的节点，下次优先用它；失败/卡死的节点排到最后再试", 
		"下载：单请求超时 45 → 100 秒（overpass 要先算再吐数据，等太短等于必失败），卡死判定 14 → 55 秒", 
		"标识：队伍、车辆、建筑类型图标、总部文字改为固定屏幕大小，缩放地图时不再跟着缩成一粒沙", 
		"建筑：相邻建筑之间留出可见缝隙，密集片区不再糊成一整块", 
	]}, 
	{"v": "6.0", "items": [
		"下载：镜像按国内访问速度重排，日本节点优先，其次瑞士、德国、俄罗斯", 
		"下载：14 秒内一个字节都没下来的节点直接判死并换下一个，不再干等 90 秒", 
		"下载：单请求超时从 90 秒降到 45 秒，失败轮换更快", 
	]}, 
	{"v": "5.9", "items": [
		"下载：改成多块并发（同时拉 3 块），4km 切成 9 块、2.4km 切成 4 块，每块体量小很多", 
		"下载：6 个 Overpass 镜像轮换使用，遇到 502/429 自动退避几秒再换节点重试，不再一次失败就中断", 
		"下载：每块下载成功就缓存到本地，中途失败或退出后再点生成会直接复用已下好的块，不用从头再来", 
		"下载：返回空数据视为节点限流，自动换节点重试，避免地图上出现整块空洞", 
	]}, 
	{"v": "5.8", "items": [
		"地图：不再限制建筑数量，选多大范围就按真实数据生成多少栋（4km 密集城区可能有数万栋）", 
		"地图：并排的相似小建筑自动合并成一栋，零碎棚屋不再满屏碎块", 
		"地图：大范围下载改为分块（2.4km 两块、4km 九块），单块小体积不易超时，进度按块推进", 
		"地图：建筑尺寸上限从 90m 放宽到 220m，大型卖场、厂房不再被丢掉", 
	]}, 
	{"v": "5.7", "items": [
		"修复：新建地图的建筑改按方形范围裁剪，四个角不再空缺（上一版按圆形半径裁，角落本来就没楼）", 
		"注意：老存档的地图在生成时就已按圆形裁剪，四角是空的，想看到完整方形请新建世界重新选点生成", 
		"视角：2D 正俯视转 3D 斜视的转折点再上调 100%，156m 开始转折、208m 以内保持正俯视", 
		"日志：补齐 5.0 到 5.6 的历代更新记录", 
	]}, 
	{"v": "5.6", "items": [
		"视角：2D 正俯视转 3D 斜视的转折点再上调 100%，拉到 156m 才开始转、208m 以内保持正俯视", 
		"画质：恢复移动端的环境光遮蔽、屏幕空间反射与体积雾，屋顶女儿墙、空调箱、水箱细节全部保留", 
		"材质：建筑材质改成 24 份小池轮换，保留纹理差异，同时减少材质切换开销", 
		"性能：修掉超分在兼容渲染器下不生效的问题，降分辨率现在真正起作用；太阳阴影改单级 72m，不再把全城重复画四遍", 
	]}, 
	{"v": "5.5", "items": [
		"选点：生成范围改为 1.2km / 1.8km / 2.4km / 4km，去掉 800m 档，新增大范围 4km", 
		"选点：大范围自动放大建筑间距并限流，4km 也不会因为楼太多卡死；下载超时放宽到 300 秒", 
	]}, 
	{"v": "5.4", "items": [
		"视角：2D 转 3D 的转折点上调 30%，近景斜视更早出现", 
	]}, 
	{"v": "5.3", "items": [
		"选点：底图改为 7×7 缓存，拖动只在缓存内平移，不再每次松手重下瓦片", 
		"选点：新增下载进度条和四行日志，能看到节点、字节数、要素条数", 
	]}, 
	{"v": "5.2", "items": [
		"修复：真实地图道路、人行道、河面完全不显示（三角形绕序反了被背面剔除）", 
		"画面：镜头远裁剪距离随缩放自适应，拉到最远不再整屏灰白；雾浓度随镜头距离调整", 
	]}, 
	{"v": "5.1", "items": [
		"修复：选点面板底图空白，高德瓦片加上 GCJ02 坐标换算", 
	]}, 
	{"v": "5.0", "items": [
		"新增：真实地图选点，任意城市选点后按 OSM 数据生成建筑、道路、河道、绿地", 
		"新增：选点面板可搜索地名、拖拽底图、切换内置示例城市", 
	]}, 
	{"v": "3.9", "items": [
		"地图：城区圆盘之外补上大片郊区废墟，残楼、断墙、瓦砾散布到四角，方形地图不再有大片空地", 
		"地图：地面材质换成大尺度地表噪声，沥青、泥土、枯草、灰烬自然过渡，不再是整片死黑", 
		"地图：地面平面扩到 3000 米，远处边界交给雾收，不会再看到天空从地面边缘透出来", 
	]}, 
	{"v": "3.8", "items": [
		"夜晚：global 亮度压低，改成斜射月光 + 长投影，楼体和车辆会在地上拉出影子，不再像白天加了层蓝滤镜", 
		"夜晚：环境光变暗变冷，画面加暗角，边缘更暗、中心可读，夜里更沉", 
		"夜晚：营火与天井灯更亮，光圈范围更大，暗环境里有暖光对比", 
		"夜晚：胶片颗粒自动减半，暗部不再满是噪点", 
	]}, 
	{"v": "3.7", "items": [
		"夜晚：天空多了一盏近乎垂直的月光，俯视看地面、屋顶和马路都亮起来了，不再一片黑", 
		"夜晚：环境光提亮并减少蓝色偏色，远处不再被雾压成墨黑，夜景整体偏冷灰蓝", 
	]}, 
	{"v": "3.6", "items": [
		"主界面：新增废墟街景背景图，设置里新开「主界面」一栏，可选三种色调的预设背景或直接关掉", 
		"主界面：关掉背景图就是原来的纯深色底；开着时自动压一层暗色，按钮和标题照样看得清", 
		"主界面：颗粒效果在菜单里自动减半，照片细节不会被噪点糊住", 
	]}, 
	{"v": "3.5", "items": [
		"性能：主菜单与设置界面不再跑全屏特效，高画质下菜单也顺滑，进入游戏后自动按所选档位恢复", 
	]}, 
	{"v": "3.4", "items": [
		"修复：镜头拉远或渲染缩放调低时，胶片颗粒变成满屏竖条纹的问题，颗粒现在会随距离自动变粗变淡", 
	]}, 
	{"v": "3.3", "items": [
		"设置：滚动区铺满整个界面，内容两侧的空白区域也能上下拖动翻看", 
	]}, 
	{"v": "3.2", "items": [
		"画质：高档恢复为完整特效，体积雾、屏幕空间反射、2 倍抗锯齿与 2048 阴影全部回来", 
		"画质：新增自定义档，环境光遮蔽、体积雾、屏幕反射、辉光、抗锯齿、阴影分辨率、渲染缩放逐项可调", 
		"设置：界面重做，顶部一行分类（画面/声音/操作/其他），最左是返回，分类下只显示当前选项", 
		"设置：滑块旁实时显示数值，切换预设时自定义参数自动对齐", 
	]}, 
	{"v": "3.1", "items": [
		"性能：道路、街道设施等静态网格自动合并，绘制调用从数千降到几十，全机型通用提速，不挑芯片", 
		"性能：默认画质改为中，高档同样关闭高成本的屏幕空间反射和多重采样，旗舰与中端都更稳", 
		"性能：阴影分辨率 2048 降至 1024、体积雾网格 48 降至 32，明显减轻 GPU 负担", 
		"性能：三档渲染分辨率重新平衡，低画质更流畅、高画质更省帧", 
		"优化：发光材质纳入缓存，减少重复材质资源", 
	]}, 
	{"v": "3.0", "items": [
		"画面：夜晚提高月光与环境光亮度，保留深蓝夜调的同时不再漆黑一片", 
	]}, 
	{"v": "2.9", "items": [
		"人物：角色身高调整为更协调的比例，贴图去饱和压暗，融入整体灰暗色调", 
		"人物：角色由无光照改为受光 PBR 材质，并加入深色描边，轮廓更清晰", 
	]}, 
	{"v": "2.8", "items": [
		"修复：胶片颗粒改为世界锁定，画面静止时颗粒不再自己漂移", 
	]}, 
	{"v": "2.7", "items": [
		"画面：新增胶片颗粒效果，增强末日胶片质感", 
	]}, 
	{"v": "2.6", "items": [
		"界面：主界面底部加入版权与字体、引擎声明信息", 
	]}, 
	{"v": "2.5", "items": [
		"界面：左下角新增实时帧率显示，方便查看当前流畅度", 
	]}, 
	{"v": "2.4", "items": [
		"修复：画质调低后重进又变回高的问题，设置现在正确保存并同步显示", 
	]}, 
	{"v": "2.3", "items": [
		"画面：修复整体发白过曝，改用 ACES 色调、关闭自动曝光，对比更扎实", 
		"风格：地面、道路、建筑整体压暗为灰绿、墨蓝、黑灰，贴近末日街区的阴暗去饱和质感", 
		"质感：地面与建筑加入程序化斑驳纹理和三平面映射，表面不再是纯色块", 
		"设置：新增画质档位（低/中/高）、帧率限制、画面亮度、震动反馈，全部实时生效并自动保存", 
		"震动：夜袭来袭时手机震动提示（可在设置中关闭）", 
	]}, 
	{"v": "2.2", "items": [
		"画质：渲染引擎升级为 Forward+，开启 AgX 电影级色调、自动曝光、辉光、环境光遮蔽、屏幕空间反射、体积雾", 
		"画质：真实程序化天空，昼夜天空和色温自然变化，夜晚窗户路灯发光", 
		"材质：全面 PBR 化，金属、玻璃、墙面分开质感，金属墙和车辆呈现真实金属反光", 
		"性能：FSR 超分加半分辨率特效，在提升画质的同时保住帧率", 
		"注意：本版使用新包名，作为独立新 App 安装，与旧版存档不互通", 
	]}, 
	{"v": "2.1", "items": [
		"新增：建造摆放智能吸附，墙体沿模块自动首尾对齐，功能建筑按网格对齐", 
		"新增：旋转改为 4 向（0/90/180/270），建造时双指拖动也能平移视角", 
		"新增：墙体、门可就地升级，铁丝网→木栅栏→金属墙→砖墙，木门→要塞门，旧料半价抵扣", 
		"新增：摆放预览头顶显示名称和成本，不能放时红字说明具体原因", 
		"优化：放下后提示还能再建几个，连续摆放更顺手", 
		"修复：农田、仓库改造现在真实重建外观，只允许两者互转", 
		"修复：读档后旋转过的建筑不再丢失朝向", 
	]}, 
	{"v": "2.0", "items": [
		"修复：彻底重画道路，路面与车道线分离，次级路只在路口中间画短虚线", 
		"修复：放射路、环形路在路口和桥梁处自动留空，车道线不再交叉成 X、方向始终沿道路", 
	]}, 
	{"v": "1.9", "items": [
		"新增：存档列表显示上次游玩时间，1 小时内显示分钟前，超过 1 小时显示具体时间", 
		"修复：重画道路车道线，改为虚线，路口不再交叉成 X", 
	]}, 
	{"v": "1.8", "items": [
		"优化：车辆标识选中时方框加一圈白边，和队伍标识选中反馈一致", 
	]}, 
	{"v": "1.7", "items": [
		"新增：车辆选中时车下显示白圈，和单位选中反馈一致", 
		"修复：队伍上车后点建筑现在会自动开车过去、下车进楼搜刮", 
		"优化：搜刮到的物资自动搬到车上，车满后再运回基地", 
	]}, 
	{"v": "1.6", "items": [
		"修复：车上没人时点空地，汽车不再自己跑过去", 
		"修复：读档后车辆数量翻倍，现在多次进出存档车辆数保持不变", 
	]}, 
	{"v": "1.5", "items": [
		"优化：车辆面板移到右上角，和建筑面板同位置、同样式", 
		"简化：选中队伍点汽车标识直接走过去上车，面板只保留下车按钮", 
		"优化：队伍上车后队伍标识与汽车标识合一，下车后重新分开", 
	]}, 
	{"v": "1.4", "items": [
		"新增五种车型：轿车、皮卡、面包车、卡车、装甲车，外观与速度/载货/耐久/油耗各不相同", 
		"车辆在城市路边概率刷新，可直接搜寻据为己有", 
		"新增车辆撞丧尸：行驶可碾压尸群，小车磨损快、装甲车几乎不掉耐久", 
		"新增噪音系统：枪声和引擎声会吸引附近丧尸，没有活人时丧尸循声聚集", 
		"车辆面板显示车型与各自载货上限，存档保存车型", 
		"新增：进入世界时的加载界面，进度条分阶段显示生成进度", 
	]}, 
	{"v": "1.3", "items": [
		"新增：主菜单更新日志按钮，可查看历代改动", 
		"修复：队伍标识抬高，不再盖住人物建模", 
		"新增：地面大量报废汽车、烧毁车、油桶、轮胎堆、垃圾堆等末日景象", 
		"重构：搜刮改为实物搬运，每人只拿一种物资、上限 4 个，全队拿满自动回仓放下再返回继续，手动移动可打断", 
		"新增：汽车储物空间，无人时标识灰色、有队伍变绿色，点标识上车，面板可下车", 
		"新增：开车到建筑搜刮，队员拿满回车上放货，车和手都满自动开回仓库卸货", 
	]}, 
	{"v": "1.2", "items": [
		"重构地图为环形+放射围合的扇区，次级道路连续不再碎段", 
		"建筑增至 607 栋，城市范围扩大约一半", 
		"八座跨河桥梁全部连通，进楼与读档稳定性提升", 
	]}, 
	{"v": "1.1", "items": [
		"种子化随机地图，同一种子生成同一座城市，多存档槽", 
		"有机城市路网：道路弯曲、宽窄不一、街区错落", 
		"新增蜿蜒河流、桥梁、斜路、环形路与异型建筑", 
	]}, 
	{"v": "1.0", "items": [
		"首个可玩版本：五支幸存者小队、多资源经营", 
		"建造防御、昼夜丧尸波次、疫苗研发通关", 
		"整队进楼搜刮、职业系统、A* 寻路、小地图", 
		"车辆、警犬、商队、2D/3D 视角切换", 
	]}, 
]

func _build_changelog() -> void :
	changelog_panel = Control.new()
	changelog_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(changelog_panel)
	var clbg := ColorRect.new()
	clbg.color = Color(0.02, 0.03, 0.04, 0.82)
	clbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	changelog_panel.add_child(clbg)
	var vsz: Vector2 = get_viewport().get_visible_rect().size
	var pw: float = minf(820.0, maxf(360.0, vsz.x - 70.0))
	var ph: float = maxf(220.0, vsz.y - 44.0)
	var clbox := PanelContainer.new()
	clbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	clbox.offset_left = -pw * 0.5
	clbox.offset_right = pw * 0.5
	clbox.offset_top = -ph * 0.5
	clbox.offset_bottom = ph * 0.5
	clbox.add_theme_stylebox_override("panel", _panel_style(0.98))
	changelog_panel.add_child(clbox)
	var clv := VBoxContainer.new()
	clv.add_theme_constant_override("separation", 10)
	clbox.add_child(clv)
	var cltitle := Label.new()
	cltitle.text = "更新日志"
	cltitle.add_theme_font_size_override("font_size", 26)
	cltitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clv.add_child(cltitle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 120)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 6
	clv.add_child(scroll)
	var vsb: VScrollBar = scroll.get_v_scroll_bar()
	vsb.custom_minimum_size = Vector2(18, 0)
	var vsb_bg := StyleBoxFlat.new()
	vsb_bg.bg_color = Color(0.10, 0.14, 0.13, 0.85)
	vsb_bg.set_corner_radius_all(8)
	vsb.add_theme_stylebox_override("scroll", vsb_bg)
	var vsb_grab := StyleBoxFlat.new()
	vsb_grab.bg_color = Color(0.45, 0.78, 0.55, 0.92)
	vsb_grab.set_corner_radius_all(8)
	vsb.add_theme_stylebox_override("grabber", vsb_grab)
	vsb.add_theme_stylebox_override("grabber_highlight", vsb_grab)
	vsb.add_theme_stylebox_override("grabber_pressed", vsb_grab)
	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.custom_minimum_size = Vector2(0, 0)
	rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 富文本不吃拖拽事件，手指可以直接拖着内容滚
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_font_size_override("normal_font_size", 17)
	rtl.add_theme_font_size_override("bold_font_size", 20)
	var body := ""
	for entry in CHANGELOG:
		body += "[b][color=#9fd88a]版本 %s[/color][/b]\n" % str(entry["v"])
		for it in entry["items"]:
			body += "· %s\n" % str(it)
		body += "\n"
	rtl.text = body
	scroll.add_child(rtl)
	var clclose := _big_btn("关闭", func(): _close_changelog())
	clclose.custom_minimum_size = Vector2(0, 52)
	clv.add_child(clclose)
	changelog_panel.visible = false

func _open_changelog() -> void :
	_panel_show(changelog_panel)

func _close_changelog() -> void :
	changelog_panel.visible = false

func _build_menu_panels() -> void :

	pause_panel = Control.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(pause_panel)
	var pbg := ColorRect.new()
	pbg.color = Color(0.03, 0.05, 0.06, 0.82)
	pbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(pbg)
	var pv := VBoxContainer.new()
	pv.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pv.offset_left = -170
	pv.offset_right = 170
	pv.offset_top = -190
	pv.offset_bottom = 190
	pv.add_theme_constant_override("separation", 12)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_panel.add_child(pv)
	var pt := Label.new()
	pt.text = "已暂停"
	pt.add_theme_font_size_override("font_size", 34)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(pt)
	pv.add_child(_big_btn("继续", func(): _close_pause()))
	pv.add_child(_big_btn("地图信息", func(): _open_map_info()))
	pv.add_child(_big_btn("设置", func(): _open_settings()))
	pv.add_child(_big_btn("返回主菜单", func(): _back_to_menu()))
	pause_panel.visible = false


	settings_panel = Control.new()
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(settings_panel)
	var sbg := ColorRect.new()
	sbg.color = Color(0.03, 0.05, 0.06, 0.96)
	sbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_panel.add_child(sbg)
	var stop := HBoxContainer.new()
	stop.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stop.offset_left = 18
	stop.offset_right = -18
	stop.offset_top = 14
	stop.offset_bottom = 62
	stop.add_theme_constant_override("separation", 10)
	settings_panel.add_child(stop)
	var sback := _small_btn("返回", func(): _close_settings(), 96, 46)
	sback.add_theme_font_size_override("font_size", 18)
	stop.add_child(sback)
	stop.add_child(VSeparator.new())
	settings_tabs.clear()
	for pid in ["video", "menu", "audio", "control", "other"]:
		var tb := _small_btn(_settings_tab_name(pid), func(): _settings_show(pid), 116, 46)
		tb.add_theme_font_size_override("font_size", 18)
		stop.add_child(tb)
		settings_tabs.append({"id": pid, "btn": tb})

	var sscroll := ScrollContainer.new()
	sscroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sscroll.offset_top = 74
	sscroll.offset_bottom = -14
	sscroll.offset_left = 12
	sscroll.offset_right = -12
	sscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.add_child(sscroll)
	var srow := HBoxContainer.new()
	srow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_theme_constant_override("separation", 0)
	sscroll.add_child(srow)
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srow.add_child(sp1)
	var sv := VBoxContainer.new()
	sv.custom_minimum_size = Vector2(620, 0)
	sv.add_theme_constant_override("separation", 12)
	srow.add_child(sv)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srow.add_child(sp2)
	settings_list = sv
	_settings_show("video")
	settings_panel.visible = false


	credits_panel = Control.new()
	credits_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(credits_panel)
	var cbg := ColorRect.new()
	cbg.color = Color(0.03, 0.05, 0.06, 0.92)
	cbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	credits_panel.add_child(cbg)
	var cbox := PanelContainer.new()
	cbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cbox.offset_left = -300
	cbox.offset_right = 300
	cbox.offset_top = -240
	cbox.offset_bottom = 240
	cbox.add_theme_stylebox_override("panel", _panel_style(0.97))
	credits_panel.add_child(cbox)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	cbox.add_child(cv)
	var ctt := Label.new()
	ctt.text = "制作名单"
	ctt.add_theme_font_size_override("font_size", 28)
	ctt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(ctt)
	var credits_lines: Array = [
		"设计与程序：末日街区开发组", 
		"建筑 / 道路 / 角色 / 道具模型：Kenney（CC0）", 
		"丧尸模型：基于方块风格自建", 
		"城市数据：OpenStreetMap 贡献者", 
		"字体：Noto Sans SC（SIL OFL）", 
		"音乐与音效：原创及程序化生成", 
	]
	for cl in credits_lines:
		var clb := Label.new()
		clb.text = cl
		clb.add_theme_font_size_override("font_size", 16)
		clb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(clb)
	var cnote := Label.new()
	cnote.text = "本作为原创末日生存游戏，所用素材均为可商用授权"
	cnote.add_theme_font_size_override("font_size", 13)
	cnote.add_theme_color_override("font_color", Color(0.62, 0.7, 0.64))
	cnote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(cnote)
	cv.add_child(_big_btn("关闭", func(): credits_panel.visible = false))
	credits_panel.visible = false


	mini_panel = PanelContainer.new()
	mini_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mini_panel.offset_top = 54
	mini_panel.offset_right = -8
	mini_panel.offset_left = -142
	mini_panel.offset_bottom = 192
	mini_panel.add_theme_stylebox_override("panel", _panel_style(0.9))
	ui_root.add_child(mini_panel)
	var mmc := Control.new()
	mmc.custom_minimum_size = Vector2(130, 130)
	mmc.clip_contents = true
	mmc.set_script(load("res://scripts/minimap.gd"))
	mmc.main_ref = self
	mini_panel.add_child(mmc)
	mini_panel.visible = false


	trader_panel = PanelContainer.new()
	trader_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	trader_panel.offset_left = -200
	trader_panel.offset_right = 200
	trader_panel.offset_top = -170
	trader_panel.offset_bottom = 170
	trader_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	ui_root.add_child(trader_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	trader_panel.add_child(tv)
	var ttl := Label.new()
	ttl.text = "商队到访 · 只停留一天"
	ttl.add_theme_font_size_override("font_size", 22)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(ttl)
	tv.add_child(_small_btn("10 废料 → 12 食物", func(): _trader_deal("scrap", 10, "food", 12), 360, 36))
	tv.add_child(_small_btn("15 废料 → 10 弹药", func(): _trader_deal("scrap", 15, "ammo", 10), 360, 36))
	tv.add_child(_small_btn("20 废料 → 8 药品", func(): _trader_deal("scrap", 20, "med", 8), 360, 36))
	tv.add_child(_small_btn("20 食物 → 15 废料", func(): _trader_deal("food", 20, "scrap", 15), 360, 36))
	tv.add_child(_small_btn("15 废料 → 10 汽油", func(): _trader_deal("scrap", 15, "fuel", 10), 360, 36))
	tv.add_child(_big_btn("送客", func(): trader_panel.visible = false))
	trader_panel.visible = false


	squad_list_panel = PanelContainer.new()

	squad_list_panel.anchor_left = 1.0
	squad_list_panel.anchor_right = 1.0
	squad_list_panel.anchor_top = 0.0
	squad_list_panel.anchor_bottom = 1.0
	squad_list_panel.offset_left = -420
	squad_list_panel.offset_right = -10
	squad_list_panel.offset_top = 60
	squad_list_panel.offset_bottom = -60
	squad_list_panel.add_theme_stylebox_override("panel", _panel_style(0.96))
	ui_root.add_child(squad_list_panel)
	var slv := VBoxContainer.new()
	slv.add_theme_constant_override("separation", 8)
	squad_list_panel.add_child(slv)
	var slh := HBoxContainer.new()
	slh.add_theme_constant_override("separation", 10)
	slv.add_child(slh)
	var slt := Label.new()
	slt.text = "小队"
	slt.add_theme_font_size_override("font_size", 24)
	slt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slh.add_child(slt)
	slh.add_child(_small_btn("创建新小队", func(): _new_squad(), 120, 34))
	slh.add_child(_small_btn("×", func(): squad_list_panel.visible = false, 40, 34))
	var slh2 := HBoxContainer.new()
	slh2.add_theme_constant_override("separation", 8)
	slv.add_child(slh2)
	slh2.add_child(_small_btn("驻守", func(): _squad_guard(), 80, 32))
	slh2.add_child(_small_btn("回营", func(): _squad_home(), 80, 32))
	lbl_sel_info = Label.new()
	lbl_sel_info.text = "未选人"
	lbl_sel_info.add_theme_font_size_override("font_size", 14)
	lbl_sel_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slh2.add_child(lbl_sel_info)
	lbl_idle_count = Label.new()
	lbl_idle_count.add_theme_font_size_override("font_size", 15)
	lbl_idle_count.add_theme_color_override("font_color", Color(0.55, 0.85, 0.6))
	slh2.add_child(lbl_idle_count)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(400, 0)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	slv.add_child(sc)
	squad_list_vbox = VBoxContainer.new()
	squad_list_vbox.add_theme_constant_override("separation", 6)
	sc.add_child(squad_list_vbox)
	for i in range(5):
		var rb := PanelContainer.new()
		rb.custom_minimum_size = Vector2(400, 82)
		rb.add_theme_stylebox_override("panel", _panel_style(0.92))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		rb.add_child(hb)

		var main_click := Control.new()
		main_click.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main_click.mouse_filter = Control.MOUSE_FILTER_STOP
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 8)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main_click.add_child(inner)
		var lt := Label.new()
		lt.text = SQUAD_LETTERS[i]
		lt.add_theme_font_size_override("font_size", 26)
		lt.custom_minimum_size = Vector2(30, 0)
		lt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(lt)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(vb)
		var info := Label.new()
		info.add_theme_font_size_override("font_size", 14)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(info)
		var prof_lbl := Label.new()
		prof_lbl.add_theme_font_size_override("font_size", 12)
		prof_lbl.add_theme_color_override("font_color", Color(0.62, 0.80, 0.70))
		prof_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(prof_lbl)
		var hprow := HBoxContainer.new()
		hprow.add_theme_constant_override("separation", 4)
		hprow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(hprow)
		var idx2 := i
		main_click.gui_input.connect( func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_toggle_squad(idx2))
		hb.add_child(main_click)

		var btn_minus := _small_btn("−", func(): _squad_remove_person(idx2), 44, 40)
		btn_minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_minus)
		var btn_plus := _small_btn("+", func(): _squad_add_person(idx2), 44, 40)
		btn_plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_plus)
		var btn_gun := _small_btn("枪", func(): _squad_cycle_weapon(idx2), 44, 40)
		btn_gun.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(btn_gun)
		var btn_getoff := _small_btn("下车", func(): _squad_dismount(idx2), 60, 40)
		btn_getoff.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_getoff.visible = false
		hb.add_child(btn_getoff)
		squad_list_vbox.add_child(rb)
		squad_rows.append({"btn": rb, "info": info, "prof": prof_lbl, "gun": btn_gun, "hprow": hprow, "getoff": btn_getoff})
	squad_list_panel.visible = false


	load_overlay = ColorRect.new()
	load_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_overlay.color = Color(0.04, 0.06, 0.08, 0.97)
	load_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	load_overlay.visible = false
	ui_root.add_child(load_overlay)
	var lcenter := CenterContainer.new()
	lcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_overlay.add_child(lcenter)
	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 14)
	lcenter.add_child(lvbox)
	loading_lbl = Label.new()
	loading_lbl.text = "正在生成真实地图，请稍候 …"
	loading_lbl.add_theme_font_size_override("font_size", 26)
	loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvbox.add_child(loading_lbl)
	load_bar = ProgressBar.new()
	load_bar.min_value = 0
	load_bar.max_value = 100
	load_bar.value = 0
	load_bar.custom_minimum_size = Vector2(520, 22)
	load_bar.show_percentage = false
	var lbs := StyleBoxFlat.new()
	lbs.bg_color = Color(0.12, 0.15, 0.16)
	lbs.corner_radius_top_left = 6
	lbs.corner_radius_top_right = 6
	lbs.corner_radius_bottom_left = 6
	lbs.corner_radius_bottom_right = 6
	load_bar.add_theme_stylebox_override("background", lbs)
	var lbf := StyleBoxFlat.new()
	lbf.bg_color = Color(0.4, 0.85, 0.55)
	lbf.corner_radius_top_left = 6
	lbf.corner_radius_top_right = 6
	lbf.corner_radius_bottom_left = 6
	lbf.corner_radius_bottom_right = 6
	load_bar.add_theme_stylebox_override("fill", lbf)
	lvbox.add_child(load_bar)
	load_pct = Label.new()
	load_pct.text = "0%"
	load_pct.add_theme_font_size_override("font_size", 18)
	load_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvbox.add_child(load_pct)

	http_req = HTTPRequest.new()
	ui_root.add_child(http_req)


	wander_panel = PanelContainer.new()
	wander_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	wander_panel.offset_left = -180
	wander_panel.offset_right = 180
	wander_panel.offset_top = -110
	wander_panel.offset_bottom = 110
	wander_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	ui_root.add_child(wander_panel)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 8)
	wander_panel.add_child(wv)
	var wtt := Label.new()
	wtt.text = "流浪者"
	wtt.add_theme_font_size_override("font_size", 22)
	wtt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(wtt)
	wander_info = Label.new()
	wander_info.add_theme_font_size_override("font_size", 15)
	wv.add_child(wander_info)
	wv.add_child(_small_btn("接纳", func(): _wander_accept(), 320, 36))
	wv.add_child(_small_btn("拒绝", func(): _wander_deny(), 320, 36))
	wander_panel.visible = false


	veh_panel = PanelContainer.new()
	veh_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	veh_panel.offset_left = -336
	veh_panel.offset_right = -8
	veh_panel.offset_top = 56
	veh_panel.offset_bottom = 360
	veh_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	ui_root.add_child(veh_panel)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 8)
	veh_panel.add_child(vv)

	var vhead := HBoxContainer.new()
	vhead.add_theme_constant_override("separation", 6)
	vv.add_child(vhead)
	var car_icon := TextureRect.new()
	car_icon.texture = _resource_icon_texture("ammo", Color(0.45, 0.9, 0.6))
	car_icon.custom_minimum_size = Vector2(24, 24)
	car_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vhead.add_child(car_icon)
	var vtt := Label.new()
	vtt.text = "车辆"
	vtt.add_theme_font_size_override("font_size", 21)
	vtt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vhead.add_child(vtt)
	vhead.add_child(_small_btn("✕", func(): _close_vehicle(), 38, 32))

	veh_info = Label.new()
	veh_info.add_theme_font_size_override("font_size", 15)
	veh_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vv.add_child(veh_info)

	veh_getoff_btn = _small_btn("下车", func(): _veh_dismount(), 300, 44)
	vv.add_child(veh_getoff_btn)
	veh_panel.visible = false

func _big_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 58)
	b.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.15, 0.13, 0.9)
	sb.border_color = Color(0.32, 0.55, 0.4, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = Color(0.17, 0.28, 0.2, 0.95)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.pressed.connect(cb)
	return b

func _record_load() -> void :
	if not FileAccess.file_exists("user://record.json"):
		return
	var f := FileAccess.open("user://record.json", FileAccess.READ)
	var j: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if j is Dictionary:
		best_day = int(j.get("best", 0))


func _record_save() -> void :
	var f := FileAccess.open("user://record.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"best": best_day}))
	f.close()


func _temp_text() -> String:
	if day >= 25 and day <= 35:
		return "❄ -3°C"
	if day <= 10:
		return "☀ 18°C"
	return "12°C"


func _show_menu() -> void :
	phase = "menu"
	if is_instance_valid(lbl_best):
		lbl_best.text = "最高纪录：第 %d 天" % max(1, best_day)
	time_scale = 0.0
	menu_panel.visible = true
	pause_panel.visible = false
	settings_panel.visible = false

	btn_continue.disabled = false
	_pick_hud(false)
	_apply_ui_quality()
	_apply_grain()

func _menu_continue() -> void :
	if not has_save:
		_toast("没有存档，先开新局")
		return
	menu_panel.visible = false
	_begin_game(true)

func _menu_new() -> void :
	menu_panel.visible = false
	settings_panel.visible = false
	if FileAccess.file_exists(SAVE_PATH):
		var df := DirAccess.open("user://")
		if df != null:
			df.remove("deadblock_save.json")
	var nf := FileAccess.open("user://newgame.flag", FileAccess.WRITE)
	if nf != null:
		nf.store_string("1")
		nf.close()
	get_tree().reload_current_scene()

func _reset_all_worlds() -> void :

	if DirAccess.dir_exists_absolute(SAVE_DIR):
		var da := DirAccess.open(SAVE_DIR)
		if da != null:
			da.list_dir_begin()
			var fn := da.get_next()
			while fn != "":
				if fn != "." and fn != "..":
					da.remove(fn)
				fn = da.get_next()
			da.list_dir_end()
	if FileAccess.file_exists(SAVE_PATH):
		var du := DirAccess.open("user://")
		if du != null:
			du.remove("deadblock_save.json")
	_toast("已清空全部存档")
	get_tree().reload_current_scene()

func _begin_game(cont: bool) -> void :
	time_scale = 1.0
	if cont:
		_apply_hq()
		cam_target = camp_pos
		cam_dist = 26.0
		_update_camera()
		_set_phase("day")
		_pick_hud(true)
		_apply_quality()
		_apply_grain()
		var tb: Node = ui_root.get_node_or_null("TopBar")
		if tb is CanvasItem:
			(tb as CanvasItem).visible = true
		_toast("继续 · 第 %d 天" % day)
	else:
		_begin_pick()

func _settings_tab_name(pid: String) -> String:
	var names := {"video": "画面", "menu": "主界面", "audio": "声音", "control": "操作", "other": "其他"}
	return str(names.get(pid, pid))


func _settings_tab_style(active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if active:
		sb.bg_color = Color(0.18, 0.34, 0.24, 0.95)
		sb.border_color = Color(0.45, 0.75, 0.57, 0.95)
	else:
		sb.bg_color = Color(0.1, 0.13, 0.15, 0.9)
		sb.border_color = Color(0.3, 0.45, 0.38, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	return sb


func _settings_head(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.72, 0.88, 0.78))
	return l


func _settings_label(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 17)
	return l


func _settings_hint(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.55, 0.62, 0.6))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _settings_slider(title: String, mn: float, mx: float, stp: float, val: float, cb: Callable) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var hb := HBoxContainer.new()
	var l := _settings_label(title)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	var vl := Label.new()
	vl.add_theme_font_size_override("font_size", 16)
	vl.add_theme_color_override("font_color", Color(0.62, 0.82, 0.7))
	vl.custom_minimum_size = Vector2(56, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vl.text = ("%.2f" % val) if stp < 1.0 else ("%d" % int(round(val)))
	hb.add_child(vl)
	vb.add_child(hb)
	var hs := HSlider.new()
	hs.min_value = mn
	hs.max_value = mx
	hs.step = stp
	hs.value = val
	hs.custom_minimum_size = Vector2(0, 38)
	hs.value_changed.connect( func(v: float):
		vl.text = ("%.2f" % v) if stp < 1.0 else ("%d" % int(round(v)))
		cb.call(v))
	vb.add_child(hs)
	return vb


func _settings_show(pid: String) -> void :
	if settings_list == null:
		return
	settings_page = pid
	for t in settings_tabs:
		var b: Button = t["btn"]
		var on: bool = str(t["id"]) == pid
		b.add_theme_stylebox_override("normal", _settings_tab_style(on))
		b.add_theme_stylebox_override("hover", _settings_tab_style(on))
		b.add_theme_stylebox_override("pressed", _settings_tab_style(on))
		b.add_theme_color_override("font_color", Color(0.9, 0.97, 0.92) if on else Color(0.66, 0.72, 0.7))
	for c in settings_list.get_children():
		settings_list.remove_child(c)
		c.queue_free()
	match pid:
		"video":
			_settings_page_video()
		"menu":
			_settings_page_menu()
		"audio":
			_settings_page_audio()
		"control":
			_settings_page_control()
		_:
			_settings_page_other()


func _quality_sync_custom(level: int) -> void :
	match level:
		2:
			cust_ssao = true
			cust_fog = true
			cust_ssr = true
			cust_glow = true
			cust_msaa = 1
			cust_shadow = 2048
			cust_scale = 0.85
		1:
			cust_ssao = true
			cust_fog = false
			cust_ssr = false
			cust_glow = true
			cust_msaa = 0
			cust_shadow = 1024
			cust_scale = 0.72
		0:
			cust_ssao = false
			cust_fog = false
			cust_ssr = false
			cust_glow = true
			cust_msaa = 0
			cust_shadow = 512
			cust_scale = 0.62


func _settings_page_video() -> void :
	var sv := settings_list
	sv.add_child(_settings_head("画面与性能"))
	sv.add_child(_settings_label("画质档位"))
	var qopt := OptionButton.new()
	qopt.add_item("低 · 关闭特效，最流畅", 0)
	qopt.add_item("中 · 部分特效（默认）", 1)
	qopt.add_item("高 · 全部特效，最完整", 2)
	qopt.add_item("自定义 · 各项单独调", 3)
	qopt.select(quality_level)
	qopt.custom_minimum_size = Vector2(0, 48)
	qopt.add_theme_font_size_override("font_size", 18)
	qopt.item_selected.connect( func(idx: int):
		quality_level = idx
		if idx < 3:
			_quality_sync_custom(idx)
		_refresh_render_quality()
		_save_settings()
		_settings_show.call_deferred("video"))
	sv.add_child(qopt)


	var cust := func() -> void :
		quality_level = 3
		qopt.select(3)
		_refresh_render_quality()
		_save_settings()
	sv.add_child(_settings_label("特效开关"))
	var c_ssao := CheckBox.new()
	c_ssao.text = "环境光遮蔽（SSAO）· 接触阴影更立体"
	c_ssao.button_pressed = cust_ssao
	c_ssao.add_theme_font_size_override("font_size", 16)
	c_ssao.toggled.connect( func(on: bool):
		cust_ssao = on
		cust.call())
	sv.add_child(c_ssao)
	var c_fog := CheckBox.new()
	c_fog.text = "体积雾 · 夜雾与灯光散射"
	c_fog.button_pressed = cust_fog
	c_fog.add_theme_font_size_override("font_size", 16)
	c_fog.toggled.connect( func(on: bool):
		cust_fog = on
		cust.call())
	sv.add_child(c_fog)
	var c_ssr := CheckBox.new()
	c_ssr.text = "屏幕反射（SSR）· 湿地面倒影"
	c_ssr.button_pressed = cust_ssr
	c_ssr.add_theme_font_size_override("font_size", 16)
	c_ssr.toggled.connect( func(on: bool):
		cust_ssr = on
		cust.call())
	sv.add_child(c_ssr)
	var c_glow := CheckBox.new()
	c_glow.text = "辉光 · 路灯车灯泛光"
	c_glow.button_pressed = cust_glow
	c_glow.add_theme_font_size_override("font_size", 16)
	c_glow.toggled.connect( func(on: bool):
		cust_glow = on
		cust.call())
	sv.add_child(c_glow)
	sv.add_child(_settings_label("抗锯齿"))
	var mopt := OptionButton.new()
	mopt.add_item("关闭", 0)
	mopt.add_item("2 倍 MSAA", 1)
	mopt.add_item("4 倍 MSAA", 2)
	mopt.select(cust_msaa)
	mopt.custom_minimum_size = Vector2(0, 46)
	mopt.add_theme_font_size_override("font_size", 17)
	mopt.item_selected.connect( func(idx: int):
		cust_msaa = idx
		cust.call())
	sv.add_child(mopt)
	sv.add_child(_settings_label("阴影分辨率"))
	var shopt := OptionButton.new()
	shopt.add_item("512 · 最省", 0)
	shopt.add_item("1024 · 均衡", 1)
	shopt.add_item("2048 · 清晰", 2)
	shopt.select([512, 1024, 2048].find(cust_shadow))
	shopt.custom_minimum_size = Vector2(0, 46)
	shopt.add_theme_font_size_override("font_size", 17)
	shopt.item_selected.connect( func(idx: int):
		cust_shadow = [512, 1024, 2048][idx]
		cust.call())
	sv.add_child(shopt)
	sv.add_child(_settings_slider("渲染分辨率缩放（越低越流畅）", 0.5, 1.0, 0.05, cust_scale, func(v: float):
		cust_scale = v
		cust.call()))
	sv.add_child(_settings_hint("低/中/高是预设，自定义只在你选它或改上面任意一项时生效。中低端机建议关反射与抗锯齿、缩放拉到 0.7 左右。"))

	sv.add_child(_settings_label("帧率限制"))
	var fopt := OptionButton.new()
	fopt.add_item("不限制", 0)
	fopt.add_item("30 帧", 1)
	fopt.add_item("60 帧", 2)
	var fidx := 0
	if fps_limit_v == 30:
		fidx = 1
	elif fps_limit_v == 60:
		fidx = 2
	fopt.select(fidx)
	fopt.custom_minimum_size = Vector2(0, 48)
	fopt.add_theme_font_size_override("font_size", 18)
	fopt.item_selected.connect( func(idx: int):
		fps_limit_v = [0, 30, 60][idx]
		_apply_fps()
		_save_settings())
	sv.add_child(fopt)
	sv.add_child(_settings_slider("画面亮度", 0.5, 1.5, 0.05, brightness_v, func(v: float):
		brightness_v = v
		_apply_brightness()
		_save_settings()))
	sv.add_child(_settings_slider("胶片颗粒（拉到 0 关闭）", 0.0, 1.0, 0.05, grain_strength, func(v: float):
		grain_strength = v
		_apply_grain()
		_save_settings()))


func _settings_page_menu() -> void :
	var sv := settings_list
	sv.add_child(_settings_head("主界面"))
	sv.add_child(_settings_label("背景图"))
	var bopt := OptionButton.new()
	for i in range(MENU_BGS.size()):
		bopt.add_item(str(MENU_BGS[i]["name"]), i)
	bopt.select(clampi(menu_bg_idx, 0, MENU_BGS.size() - 1))
	bopt.custom_minimum_size = Vector2(0, 48)
	bopt.add_theme_font_size_override("font_size", 18)
	var prev := TextureRect.new()
	prev.custom_minimum_size = Vector2(0, 210)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	prev.clip_contents = true
	prev.visible = menu_bg_idx > 0
	if menu_bg_idx > 0:
		prev.texture = load(str(MENU_BGS[menu_bg_idx]["path"]))
	bopt.item_selected.connect( func(idx: int):
		menu_bg_idx = idx
		_apply_menu_bg()
		_save_settings()
		_settings_show.call_deferred("menu"))
	sv.add_child(bopt)
	sv.add_child(prev)
	sv.add_child(_settings_hint("背景图只在主界面显示，会压一层暗色保证按钮看得清。选「不使用背景图」就是原来的纯深色底。"))

func _settings_page_audio() -> void :
	var sv := settings_list
	sv.add_child(_settings_head("声音"))
	sv.add_child(_settings_slider("背景音乐", -30.0, 6.0, 1.0, bgm_vol_db, func(v: float):
		bgm_vol_db = v
		if bgm != null:
			bgm.volume_db = -8.0 + v
		_save_settings()))
	sv.add_child(_settings_slider("音效", -30.0, 6.0, 1.0, sfx_vol_db, func(v: float):
		sfx_vol_db = v
		_save_settings()))


func _settings_page_control() -> void :
	var sv := settings_list
	sv.add_child(_settings_head("操作与反馈"))
	var vib := CheckBox.new()
	vib.text = "震动反馈"
	vib.button_pressed = vibration_on
	vib.custom_minimum_size = Vector2(0, 44)
	vib.add_theme_font_size_override("font_size", 17)
	vib.toggled.connect( func(on: bool):
		vibration_on = on
		_save_settings())
	sv.add_child(vib)
	sv.add_child(_settings_hint("夜袭来袭时手机震动提示。"))


func _settings_page_other() -> void :
	var sv := settings_list
	sv.add_child(_settings_head("其他"))
	sv.add_child(_big_btn("诊断日志（卡死/闪退后看这里）", func(): _open_diag_panel()))
	sv.add_child(_big_btn("重置存档", func(): _reset_all_worlds()))
	btn_settings_menu = _big_btn("返回主菜单", func(): _back_to_menu())
	sv.add_child(btn_settings_menu)
	btn_settings_menu.visible = settings_from != "menu"


var diag_panel: Control
var diag_text: Label
var diag_beat_t := 0.0


func _diag_beat() -> void:
	# 每 5 秒把"当前在哪、内存多少、联机角色"写进 user://diag.txt。
	# 万一下次还是闪退，打开 设置→其他→诊断日志 就能看到崩溃前最后的状态。
	var f := FileAccess.open("user://diag.txt", FileAccess.WRITE)
	if f == null:
		return
	f.store_string("phase=%s day=%d role=%d nodes=%d obj=%d mem=%.1fMB zombies=%d surv=%d struct=%d remoteU=%d remoteS=%d\n" % [
		phase, day, lan_role,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		zombies.size(), survivors.size(), structures.size(),
		remote_units.size(), remote_structs.size()])
	f.close()


func _open_diag_panel() -> void:
	if diag_panel == null or not is_instance_valid(diag_panel):
		diag_panel = Control.new()
		diag_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_root.add_child(diag_panel)
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.05, 0.06, 0.94)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		diag_panel.add_child(bg)
		var box := PanelContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		box.offset_left = -520
		box.offset_right = 520
		box.offset_top = -330
		box.offset_bottom = 330
		box.add_theme_stylebox_override("panel", _panel_style(0.97))
		diag_panel.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		box.add_child(v)
		var hr := HBoxContainer.new()
		v.add_child(hr)
		var t := Label.new()
		t.text = "诊断日志"
		t.add_theme_font_size_override("font_size", 22)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(t)
		hr.add_child(_small_btn("✕", func(): diag_panel.visible = false, 44, 34))
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sc)
		diag_text = Label.new()
		diag_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		diag_text.custom_minimum_size = Vector2(980, 0)
		diag_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		diag_text.add_theme_font_size_override("font_size", 15)
		diag_text.add_theme_color_override("font_color", Color(0.78, 0.82, 0.8))
		sc.add_child(diag_text)
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		v.add_child(btn_row)
		btn_row.add_child(_big_btn("刷新", func(): _fill_diag_text()))
		btn_row.add_child(_big_btn("关闭", func(): diag_panel.visible = false))
	_fill_diag_text()
	diag_panel.visible = true
	diag_panel.move_to_front()


func _fill_diag_text() -> void:
	if diag_text == null:
		return
	var out := ""
	out += "版本：%s   阶段：%s   天数：%d   联机角色：%d\n" % [str(ProjectSettings.get_setting("application/config/version", "")), phase, day, lan_role]
	out += "节点：%d   对象：%d   内存：%.1fMB   帧率：%d\n" % [
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		int(Engine.get_frames_per_second())]
	out += "丧尸：%d   幸存者：%d   建筑：%d   对方单位：%d   对方设施：%d\n" % [zombies.size(), survivors.size(), buildings.size(), remote_units.size(), remote_structs.size()]
	out += "—— 上次运行的心跳（若闪退，最后一行就是崩溃前状态）——\n"
	for path in ["user://diag.txt"]:
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				out += f.get_as_text()
				f.close()
	out += "—— 引擎日志尾部 ——\n"
	var lp := "user://logs/godot.log"
	if FileAccess.file_exists(lp):
		var f2 := FileAccess.open(lp, FileAccess.READ)
		if f2 != null:
			var txt2 := f2.get_as_text()
			f2.close()
			var lines := txt2.split("\n")
			var start := maxi(0, lines.size() - 40)
			for i in range(start, lines.size()):
				out += str(lines[i]) + "\n"
	else:
		out += "（没有找到 godot.log）\n"
	diag_text.text = out


func _open_settings() -> void :
	if settings_panel.visible:
		return
	if phase == "menu":
		settings_from = "menu"
	elif pause_panel.visible:
		settings_from = "pause"
	else:
		settings_from = "game"
		prev_speed = time_scale
		time_scale = 0.0
	_panel_show(settings_panel)
	menu_panel.visible = false
	pause_panel.visible = false
	_settings_show(settings_page)

func _close_settings() -> void :
	settings_panel.visible = false
	if settings_from == "menu":
		menu_panel.visible = true
	elif settings_from == "pause":
		_panel_show(pause_panel)
	else:
		time_scale = max(1.0, prev_speed)

const MENU_BGS: Array = [
	{"name": "不使用背景图", "path": ""}, 
	{"name": "城市废墟 · 阴天", "path": "res://ui/menu_bg_city.jpg"}, 
	{"name": "城市废墟 · 黄昏", "path": "res://ui/menu_bg_dusk.jpg"}, 
	{"name": "城市废墟 · 夜", "path": "res://ui/menu_bg_night.jpg"}, 
]

func _apply_menu_bg() -> void :
	if menu_bg_tex == null or menu_bg_rect == null:
		return
	menu_bg_idx = clampi(menu_bg_idx, 0, MENU_BGS.size() - 1)
	if menu_bg_idx <= 0:
		menu_bg_tex.visible = false
		menu_bg_rect.color = Color(0.04, 0.06, 0.07, 1.0)
		return
	menu_bg_tex.texture = load(str(MENU_BGS[menu_bg_idx]["path"]))
	menu_bg_tex.visible = true

	menu_bg_rect.color = Color(0.02, 0.03, 0.04, 0.45)


func _menu_credits() -> void :
	credits_panel.visible = true

func _open_pause() -> void :
	if phase == "menu" or phase == "pick" or phase == "over":
		return
	prev_speed = time_scale
	time_scale = 0.0
	_panel_show(pause_panel)

func _close_pause() -> void :
	pause_panel.visible = false
	time_scale = max(1.0, prev_speed)

func _back_to_menu() -> void :
	_save_game()
	if lan_role == 1 and _lan_linked():
		net_host_exit.rpc()
		_lan_close()
	pause_panel.visible = false
	settings_panel.visible = false
	var mf := FileAccess.open("user://tomenu.flag", FileAccess.WRITE)
	if mf != null:
		mf.store_string("1")
		mf.close()
	get_tree().reload_current_scene()

func _save_settings() -> void :
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"bgm": bgm_vol_db, 
		"sfx": sfx_vol_db, 
		"brightness": brightness_v, 
		"quality": quality_level, 
		"fps": fps_limit_v, 
		"vibration": vibration_on, 
		"grain": grain_strength, 
		"cust_ssao": cust_ssao, 
		"cust_fog": cust_fog, 
		"cust_ssr": cust_ssr, 
		"cust_glow": cust_glow, 
		"cust_msaa": cust_msaa, 
		"cust_shadow": cust_shadow, 
		"cust_scale": cust_scale, 
		"menu_bg": menu_bg_idx, 
	}))
	f.close()

func _load_settings() -> void :
	if not FileAccess.file_exists("user://settings.json"):
		return
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	bgm_vol_db = float(d.get("bgm", 0.0))
	sfx_vol_db = float(d.get("sfx", 0.0))
	brightness_v = float(d.get("brightness", 1.0))
	quality_level = int(d.get("quality", 1))
	fps_limit_v = int(d.get("fps", 0))
	vibration_on = bool(d.get("vibration", true))
	grain_strength = float(d.get("grain", 0.3))
	cust_ssao = bool(d.get("cust_ssao", true))
	cust_fog = bool(d.get("cust_fog", true))
	cust_ssr = bool(d.get("cust_ssr", false))
	cust_glow = bool(d.get("cust_glow", true))
	cust_msaa = clampi(int(d.get("cust_msaa", 0)), 0, 2)
	cust_shadow = int(d.get("cust_shadow", 1024))
	if cust_shadow not in [512, 1024, 2048]:
		cust_shadow = 1024
	cust_scale = clampf(float(d.get("cust_scale", 0.8)), 0.5, 1.0)
	menu_bg_idx = clampi(int(d.get("menu_bg", 1)), 0, 3)
	quality_level = clampi(quality_level, 0, 3)
	if quality_level < 3:
		_quality_sync_custom(quality_level)

func _vibrate(ms: int = 30) -> void :
	if vibration_on:
		Input.vibrate_handheld(ms)

func _apply_brightness() -> void :
	if cam != null and cam.attributes != null:
		cam.attributes.exposure_multiplier = brightness_v

func _apply_fps() -> void :
	if fps_limit_v == 0:
		Engine.max_fps = 0
	else:
		Engine.max_fps = fps_limit_v

func _dynres_apply() -> void :
	var vp := get_viewport()
	vp.scaling_3d_scale = clampf(_dyn_base_scale * _dyn_mult, 0.42, 1.0)
	# 很卡的时候顺手把辉光也压一档（全屏模糊在手机上很贵）
	if env != null:
		if _dyn_mult < 0.78:
			env.glow_intensity = 0.30
			env.set_glow_level(2, 0.45)
		else:
			env.glow_intensity = 0.55 if quality_level >= 2 else 0.42
			env.set_glow_level(2, 1.0)


# 动态分辨率：帧率掉到 26 以下就把 3D 渲染分辨率往下调（手机先保流畅），
# 稳到 48 以上再慢慢加回来，避免一会儿糊一会儿清来回抖
func _dynres_tick(delta: float) -> void :
	if OS.has_environment("NODYN"):
		return
	if _dyn_cooldown > 0.0:
		_dyn_cooldown -= delta
	_dyn_acc += float(Engine.get_frames_per_second())
	_dyn_frames += 1
	if _dyn_frames < 24:
		return
	var avg: float = _dyn_acc / float(_dyn_frames)
	_dyn_acc = 0.0
	_dyn_frames = 0
	if _dyn_cooldown > 0.0:
		return
	if avg < 26.0 and _dyn_mult > 0.62:
		_dyn_mult = maxf(0.58, _dyn_mult - 0.08)
		_dynres_apply()
		_dyn_cooldown = 0.8
	elif avg > 48.0 and _dyn_mult < 1.0:
		_dyn_mult = minf(1.0, _dyn_mult + 0.04)
		_dynres_apply()
		_dyn_cooldown = 2.0


func _is_mobile_fx() -> bool:
	return OS.has_feature("mobile") or OS.has_environment("MOBILEFX")


func _apply_ui_quality() -> void :


	if env == null:
		return
	var vp := get_viewport()
	env.ssao_enabled = false
	env.volumetric_fog_enabled = false
	env.ssr_enabled = false
	env.glow_enabled = false
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 0.6
	vp.msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size(512, false)
	_apply_brightness()

func _refresh_render_quality() -> void :

	if phase == "menu":
		_apply_ui_quality()
	else:
		_apply_quality()

var _dyn_base_scale := 0.72
var _dyn_mult := 1.0
var _dyn_acc := 0.0
var _dyn_frames := 0
var _dyn_cooldown := 0.0


func _apply_quality() -> void :
	if env == null:
		return
	var vp := get_viewport()
	match quality_level:
		2:
			env.ssao_enabled = true
			env.volumetric_fog_enabled = true
			env.ssr_enabled = true
			env.glow_enabled = true
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			_dyn_base_scale = 1.0
			vp.scaling_3d_scale = _dyn_base_scale * _dyn_mult
			vp.msaa_3d = Viewport.MSAA_4X

			if RenderingServer.get_current_rendering_method() == "forward_plus":
				vp.use_taa = true
			vp.use_debanding = true
			env.volumetric_fog_density = 0.005
			env.volumetric_fog_length = 140.0
			env.ssao_intensity = 1.2
			env.ssao_radius = 1.5
			env.ssao_power = 1.7
			env.ssao_detail = 0.65
			env.ssr_max_steps = 64
			env.ssr_depth_tolerance = 0.35
			env.glow_intensity = 0.42
			sun.shadow_blur = 0.9

			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			RenderingServer.directional_shadow_atlas_set_size(4096, false)
		1:
			env.ssao_enabled = true
			env.volumetric_fog_enabled = false
			env.ssr_enabled = false
			env.glow_enabled = true
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			_dyn_base_scale = 0.72
			vp.scaling_3d_scale = _dyn_base_scale * _dyn_mult
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, false)
		0:
			env.ssao_enabled = false
			env.volumetric_fog_enabled = false
			env.ssr_enabled = false
			env.glow_enabled = true
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			_dyn_base_scale = 0.62
			vp.scaling_3d_scale = _dyn_base_scale * _dyn_mult
			vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(512, false)
		3:
			env.ssao_enabled = cust_ssao
			env.volumetric_fog_enabled = cust_fog
			env.ssr_enabled = cust_ssr
			env.glow_enabled = cust_glow
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			_dyn_base_scale = cust_scale
			vp.scaling_3d_scale = _dyn_base_scale * _dyn_mult
			match cust_msaa:
				1:
					vp.msaa_3d = Viewport.MSAA_2X
				2:
					vp.msaa_3d = Viewport.MSAA_4X
				_:
					vp.msaa_3d = Viewport.MSAA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(cust_shadow, false)
	if _is_mobile_fx() and vp.scaling_3d_scale < 0.7:

		vp.scaling_3d_scale = 0.7
	_apply_brightness()

func _apply_grain() -> void :
	if grain_rect == null:
		return
	var eff := grain_strength

	if phase == "menu":
		eff *= 0.45
	elif phase == "night":
		eff *= 0.6
	if eff <= 0.001:
		grain_rect.visible = false
		return
	grain_rect.visible = true
	(grain_rect.material as ShaderMaterial).set_shader_parameter("strength", eff)

func _update_grain_matrix() -> void :
	if grain_rect == null or cam == null:
		return

	var V := Projection(cam.get_camera_transform().inverse())
	var A: Projection = cam.get_camera_projection() * V

	var cols := [0, 2, 3]
	var rows := [0, 1, 3]
	var C := Basis()
	for ci in 3:
		for ri in 3:
			C[ci][ri] = A[cols[ci]][rows[ri]]
	var B := C.inverse()
	(grain_rect.material as ShaderMaterial).set_shader_parameter("ground_from_ndc", B)

func _build_ui() -> void :
	_load_settings()
	if OS.has_environment("QUAL"):
		quality_level = clampi(int(OS.get_environment("QUAL")), 0, 2)
	if quality_level < 3:
		_quality_sync_custom(quality_level)
	hud = CanvasLayer.new()
	add_child(hud)

	var root := Control.new()
	ui_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)

	var theme := Theme.new()
	var font: Font = null
	if FileAccess.file_exists("res://fonts/cjk.otf"):
		font = load("res://fonts/cjk.otf")
	if font != null:
		theme.default_font = font
	theme.default_font_size = 18
	root.theme = theme


	fps_label = Label.new()
	fps_label.name = "FpsLabel"
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	fps_label.offset_left = 12
	fps_label.offset_top = -28
	fps_label.offset_right = 100
	fps_label.offset_bottom = -8
	fps_label.add_theme_font_size_override("font_size", 15)
	fps_label.add_theme_color_override("font_color", Color.WHITE)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.text = "FPS 0"
	root.add_child(fps_label)


	var grain_layer := CanvasLayer.new()
	grain_layer.layer = 20
	add_child(grain_layer)
	grain_rect = ColorRect.new()
	grain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/film_grain.gdshader")
	gmat.set_shader_parameter("strength", grain_strength)
	gmat.set_shader_parameter("grain_world_size", 0.035)
	gmat.set_shader_parameter("ground_from_ndc", Basis.IDENTITY)
	grain_rect.material = gmat
	grain_layer.add_child(grain_rect)


	var top := PanelContainer.new()
	top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 0
	top.offset_right = 0
	top.offset_top = 0
	top.offset_bottom = 50
	var tsb := _panel_style(0.94)
	tsb.bg_color = Color(0.035, 0.046, 0.050, 0.94)
	tsb.border_color = Color(0.32, 0.55, 0.48, 0.85)
	tsb.border_width_bottom = 2
	tsb.border_width_top = 0
	tsb.border_width_left = 0
	tsb.border_width_right = 0
	tsb.corner_radius_top_left = 0
	tsb.corner_radius_top_right = 0
	tsb.content_margin_left = 14
	tsb.content_margin_right = 14
	tsb.content_margin_top = 4
	tsb.content_margin_bottom = 4
	top.name = "TopBar"
	top.add_theme_stylebox_override("panel", tsb)
	root.add_child(top)

	var thb := HBoxContainer.new()
	top_hb = thb
	thb.add_theme_constant_override("separation", 18)
	top.add_child(thb)


	var res_box := HBoxContainer.new()
	top_res_box = res_box
	res_box.add_theme_constant_override("separation", 10)
	thb.add_child(res_box)
	for ri in range(RES_KINDS.size()):
		var chip_p := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.08, 0.10, 0.105, 0.82)
		csb.border_color = Color(RES_COLORS[ri].r, RES_COLORS[ri].g, RES_COLORS[ri].b, 0.55)
		csb.set_border_width_all(1)
		csb.corner_radius_top_left = 5
		csb.corner_radius_top_right = 5
		csb.corner_radius_bottom_left = 5
		csb.corner_radius_bottom_right = 5
		csb.content_margin_left = 6
		csb.content_margin_right = 9
		csb.content_margin_top = 3
		csb.content_margin_bottom = 3
		chip_p.add_theme_stylebox_override("panel", csb)
		res_box.add_child(chip_p)
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 4)
		chip_p.add_child(chip)
		var icon := TextureRect.new()
		icon.texture = _resource_icon_texture(RES_KINDS[ri], RES_COLORS[ri])
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(22, 22)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(icon)
		top_res_icons.append(icon)
		var nm := Label.new()
		nm.add_theme_font_size_override("font_size", 12)
		nm.add_theme_color_override("font_color", Color(RES_COLORS[ri].r * 0.8, RES_COLORS[ri].g * 0.8, RES_COLORS[ri].b * 0.8, 0.85))
		nm.text = RES_NAMES[ri]
		chip.add_child(nm)
		top_res_names.append(nm)
		var val := Label.new()
		val.add_theme_font_size_override("font_size", 19)
		val.add_theme_color_override("font_color", Color(0.93, 0.97, 0.95))
		val.text = "0"
		chip.add_child(val)
		res_value_labels.append(val)
	lbl_res = Label.new()
	lbl_res.visible = false
	res_box.add_child(lbl_res)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thb.add_child(spacer)

	lbl_temp = Label.new()
	lbl_temp.add_theme_font_size_override("font_size", 16)
	lbl_temp.add_theme_color_override("font_color", Color(0.72, 0.82, 0.9))
	thb.add_child(lbl_temp)

	lbl_clock = Label.new()
	lbl_clock.add_theme_font_size_override("font_size", 17)
	lbl_clock.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85))
	thb.add_child(lbl_clock)


	var sp := HBoxContainer.new()
	sp.add_theme_constant_override("separation", 4)
	thb.add_child(sp)
	var labels := ["⏸", "1×", "2×", "3×"]
	for i in range(4):
		var b := _small_btn(labels[i], func(): _set_speed(float(i)), 46, 34)
		sp.add_child(b)
		btn_speed.append(b)

	var sqbtn := _small_btn("小队", func(): _toggle_squad_list(), 46, 34)
	btn_squad = sqbtn
	thb.add_child(sqbtn)
	var mmbtn := _small_btn("地图", func(): _toggle_minimap(), 46, 34)
	btn_map = mmbtn
	thb.add_child(mmbtn)
	var gear := _small_btn("设置", func(): _open_settings(), 46, 34)
	btn_gear = gear
	thb.add_child(gear)
	# 顶栏这三个挪到右侧圆钮栏，顶栏只留资源/时间/倍速
	sqbtn.visible = false
	mmbtn.visible = false
	gear.visible = false

	var rail := VBoxContainer.new()
	rail.name = "RightRail"
	rail.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	rail.offset_left = -78
	rail.offset_right = -16
	rail.offset_top = -104
	rail.offset_bottom = 104
	rail.alignment = BoxContainer.ALIGNMENT_CENTER
	rail.add_theme_constant_override("separation", 14)
	root.add_child(rail)
	rail.add_child(_circle_btn("图", func(): _toggle_minimap(), 54))
	rail.add_child(_circle_btn("队", func(): _toggle_squad_list(), 54))
	rail.add_child(_circle_btn("设", func(): _open_settings(), 54, Color(0.46, 0.60, 0.72)))

	raid_lbl = Label.new()
	raid_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	raid_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raid_lbl.offset_left = -190
	raid_lbl.offset_right = 190
	raid_lbl.offset_top = 98
	raid_lbl.offset_bottom = 136
	raid_lbl.add_theme_font_size_override("font_size", 25)
	raid_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.02, 0.02, 0.95))
	raid_lbl.add_theme_constant_override("outline_size", 7)
	raid_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raid_lbl.visible = false
	root.add_child(raid_lbl)

	lbl_sectors = Label.new()
	lbl_sectors.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lbl_sectors.offset_left = 16
	lbl_sectors.offset_top = 276
	lbl_sectors.offset_bottom = 300
	lbl_sectors.add_theme_font_size_override("font_size", 15)
	lbl_sectors.add_theme_color_override("font_color", Color(1.0, 0.62, 0.5))
	root.add_child(lbl_sectors)

	lbl_hp = Label.new()
	lbl_hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lbl_hp.offset_left = 16
	lbl_hp.offset_top = 252
	lbl_hp.offset_bottom = 276
	lbl_hp.add_theme_font_size_override("font_size", 16)
	lbl_hp.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	root.add_child(lbl_hp)

	lbl_people = Label.new()
	lbl_people.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	lbl_people.offset_left = 16
	lbl_people.offset_top = 228
	lbl_people.offset_right = 300
	lbl_people.offset_bottom = 252
	lbl_people.add_theme_font_size_override("font_size", 16)
	lbl_people.add_theme_color_override("font_color", Color(0.68, 0.88, 0.76))
	lbl_people.text = "人员 0 · 空闲 0"
	root.add_child(lbl_people)

	lbl_phase = Label.new()
	lbl_phase.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lbl_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_phase.offset_left = -320
	lbl_phase.offset_right = -12
	lbl_phase.offset_top = 56
	lbl_phase.offset_bottom = 84
	lbl_phase.add_theme_font_size_override("font_size", 15)
	lbl_phase.add_theme_color_override("font_color", Color(0.75, 0.85, 0.78))
	root.add_child(lbl_phase)


	var tasks_p := PanelContainer.new()
	tasks_p.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	tasks_p.offset_left = 8
	tasks_p.offset_top = 58
	tasks_p.offset_right = 300
	tasks_p.offset_bottom = 246
	tasks_p.name = "TaskPanel"
	tasks_p.add_theme_stylebox_override("panel", _panel_style(0.85))
	root.add_child(tasks_p)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tasks_p.add_child(tv)
	var ttitle := Label.new()
	ttitle.text = "任务"
	ttitle.add_theme_font_size_override("font_size", 20)
	ttitle.add_theme_color_override("font_color", Color(0.9, 0.95, 0.7))
	tv.add_child(ttitle)
	tasks = [
		{"t": "撑过第 3 天", "done": false}, 
		{"t": "建成 2 座自动塔", "done": false}, 
		{"t": "招募到 6 名幸存者", "done": false}, 
		{"t": "搬空 4 栋建筑", "done": false}, 
		{"t": "活到第 7 天", "done": false}, 
	]
	for i in range(tasks.size()):
		var l := Label.new()
		l.text = "□ " + str(tasks[i]["t"])
		l.add_theme_font_size_override("font_size", 16)
		tv.add_child(l)
		task_labels.append(l)


	bld_panel = PanelContainer.new()
	bld_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	bld_panel.offset_left = -336
	bld_panel.offset_right = -8
	bld_panel.offset_top = 56
	bld_panel.offset_bottom = 690
	bld_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	bld_panel.visible = false
	root.add_child(bld_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bld_panel.add_child(scroll)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 7)
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(bv)


	var bhead := HBoxContainer.new()
	bhead.add_theme_constant_override("separation", 6)
	bv.add_child(bhead)
	var house_icon := TextureRect.new()
	house_icon.texture = _resource_icon_texture("med", Color(0.45, 0.9, 0.6))
	house_icon.custom_minimum_size = Vector2(24, 24)
	house_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bhead.add_child(house_icon)
	bld_title = Label.new()
	bld_title.text = "建筑"
	bld_title.add_theme_font_size_override("font_size", 21)
	bld_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bhead.add_child(bld_title)
	bhead.add_child(_small_btn("?", func(): _toast("点「+」派无业游民进驻，改造成设施后每天产出"), 36, 32))
	bhead.add_child(_small_btn("✕", func(): _close_bld(), 38, 32))


	var bbadge := HBoxContainer.new()
	bbadge.add_theme_constant_override("separation", 6)
	bv.add_child(bbadge)
	bld_squad_badge = Label.new()
	bld_squad_badge.text = "0/4"
	bld_squad_badge.add_theme_font_size_override("font_size", 16)
	bld_squad_badge.add_theme_color_override("font_color", Color(0.8, 0.9, 0.85))
	bbadge.add_child(bld_squad_badge)
	var person_btn := _small_btn("派驻", func(): _panel_add_worker(), 64, 30)
	bbadge.add_child(person_btn)
	bbadge.add_child(_small_btn("按职业补岗", func(): _panel_auto_assign(), 96, 30))
	bbadge.add_child(_small_btn("修门窗", func(): _repair_bld(), 78, 30))
	var bspacer := Control.new()
	bspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bspacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bbadge.add_child(bspacer)

	bld_prof_lbl = Label.new()
	bld_prof_lbl.text = "在岗：—"
	bld_prof_lbl.add_theme_font_size_override("font_size", 14)
	bld_prof_lbl.add_theme_color_override("font_color", Color(0.62, 0.82, 0.72))
	bld_prof_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(bld_prof_lbl)
	bld_prof_members = Label.new()
	bld_prof_members.text = ""
	bld_prof_members.add_theme_font_size_override("font_size", 13)
	bld_prof_members.add_theme_color_override("font_color", Color(0.72, 0.76, 0.74))
	bld_prof_members.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(bld_prof_members)


	bld_thumb = TextureRect.new()
	bld_thumb.custom_minimum_size = Vector2(300, 178)
	bld_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bld_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bld_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bv.add_child(bld_thumb)


	var plbl := Label.new()
	plbl.text = "搜寻进度"
	plbl.add_theme_font_size_override("font_size", 15)
	bv.add_child(plbl)
	bld_bar = ProgressBar.new()
	bld_bar.min_value = 0
	bld_bar.max_value = 100
	bld_bar.value = 100
	bld_bar.custom_minimum_size = Vector2(0, 20)
	bld_bar.show_percentage = false
	var bfs := StyleBoxFlat.new()
	bfs.bg_color = Color(0.14, 0.17, 0.2, 0.92)
	bfs.set_corner_radius_all(5)
	bld_bar.add_theme_stylebox_override("background", bfs)
	var bff := StyleBoxFlat.new()
	bff.bg_color = Color(0.32, 0.62, 0.92, 0.97)
	bff.set_corner_radius_all(5)
	bld_bar.add_theme_stylebox_override("fill", bff)
	bv.add_child(bld_bar)


	var cap_row := HBoxContainer.new()
	cap_row.add_theme_constant_override("separation", 8)
	bv.add_child(cap_row)
	var cap_lbl := Label.new()
	cap_lbl.text = "资源/容量"
	cap_lbl.add_theme_font_size_override("font_size", 15)
	cap_row.add_child(cap_lbl)
	bld_capacity = Label.new()
	bld_capacity.text = "0 / 0"
	bld_capacity.add_theme_font_size_override("font_size", 16)
	bld_capacity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_row.add_child(bld_capacity)


	bld_grid = GridContainer.new()
	bld_grid.columns = 5
	bld_grid.add_theme_constant_override("h_separation", 5)
	bld_grid.add_theme_constant_override("v_separation", 5)
	bv.add_child(bld_grid)


	bld_addr = Label.new()
	bld_addr.add_theme_font_size_override("font_size", 14)
	bld_addr.add_theme_color_override("font_color", Color(0.72, 0.8, 0.76))
	bld_addr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(bld_addr)
	bld_dims = Label.new()
	bld_dims.add_theme_font_size_override("font_size", 14)
	bld_dims.add_theme_color_override("font_color", Color(0.72, 0.8, 0.76))
	bv.add_child(bld_dims)


	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 6)
	bv.add_child(wh)
	var wl := Label.new()
	wl.text = "工人"
	wl.add_theme_font_size_override("font_size", 16)
	wh.add_child(wl)
	bld_workers = Label.new()
	bld_workers.text = "0"
	bld_workers.add_theme_font_size_override("font_size", 18)
	bld_workers.custom_minimum_size = Vector2(30, 0)
	wh.add_child(bld_workers)
	wh.add_child(_small_btn("+", func(): _panel_add_worker(), 44, 32))
	wh.add_child(_small_btn("−", func(): _panel_remove_worker(), 44, 32))
	wh.add_child(_small_btn("召回", func(): _panel_recall(), 64, 32))


	var pl := Label.new()
	pl.text = "优先级"
	pl.add_theme_font_size_override("font_size", 15)
	bv.add_child(pl)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 6)
	bv.add_child(ph)
	var pnames := ["低", "中", "高"]
	for i in range(3):
		var pb := _small_btn(pnames[i], func(): _panel_set_prio(i), 58, 32)
		ph.add_child(pb)
		bld_prio.append(pb)


	var conv_lbl := Label.new()
	conv_lbl.text = "改造设施"
	conv_lbl.add_theme_font_size_override("font_size", 15)
	bv.add_child(conv_lbl)
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 5)
	bv.add_child(ah)
	ah.add_child(_small_btn("仓库", func(): _convert_bld("depot"), 62, 32))
	ah.add_child(_small_btn("避难所", func(): _convert_bld("shelter"), 72, 32))
	ah.add_child(_small_btn("厨房", func(): _convert_bld("kitchen"), 62, 32))
	var ah2 := HBoxContainer.new()
	ah2.add_theme_constant_override("separation", 5)
	bv.add_child(ah2)
	ah2.add_child(_small_btn("研究站", func(): _convert_bld("lab"), 72, 32))
	ah2.add_child(_small_btn("医务室", func(): _convert_bld("clinic"), 72, 32))


	bld_btn_demo = _small_btn("拆除这栋楼", func(): _demolish_bld(), 180, 34)
	bld_btn_demo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_child(bld_btn_demo)


	bld_sub = Label.new()
	bld_sub.visible = false
	bv.add_child(bld_sub)
	bld_stock = Label.new()
	bld_stock.visible = false
	bv.add_child(bld_stock)
	bld_loot = Label.new()
	bld_loot.visible = false
	bv.add_child(bld_loot)


	st_panel = PanelContainer.new()
	st_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	st_panel.offset_left = -330
	st_panel.offset_right = -8
	st_panel.offset_top = 58
	st_panel.offset_bottom = 430
	st_panel.add_theme_stylebox_override("panel", _panel_style(0.95))
	st_panel.visible = false
	root.add_child(st_panel)
	var xsv := VBoxContainer.new()
	xsv.add_theme_constant_override("separation", 8)
	st_panel.add_child(xsv)
	var xsh := HBoxContainer.new()
	xsv.add_child(xsh)
	st_title = Label.new()
	st_title.text = "哨塔"
	st_title.add_theme_font_size_override("font_size", 22)
	st_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xsh.add_child(st_title)
	xsh.add_child(_small_btn("✕", func(): _close_struct(), 40, 34))
	st_info = Label.new()
	st_info.add_theme_font_size_override("font_size", 15)
	st_info.add_theme_color_override("font_color", Color(0.78, 0.85, 0.78))
	st_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	xsv.add_child(st_info)
	st_crew = Label.new()
	st_crew.add_theme_font_size_override("font_size", 16)
	xsv.add_child(st_crew)
	st_row_worker = HBoxContainer.new()
	st_row_worker.add_theme_constant_override("separation", 6)
	xsv.add_child(st_row_worker)
	st_row_worker.add_child(_small_btn("+ 派人", func(): _struct_add_worker(), 100, 36))
	st_row_worker.add_child(_small_btn("− 撤人", func(): _struct_remove_worker(), 100, 36))
	st_row_worker.add_child(_small_btn("全撤", func(): _struct_clear_workers(), 90, 36))
	var xar := HBoxContainer.new()
	xar.add_theme_constant_override("separation", 6)
	xsv.add_child(xar)
	st_btn_weapon = _small_btn("换武器", func(): _struct_weapon(), 100, 36)
	xar.add_child(st_btn_weapon)
	st_btn_convert = _small_btn("改农田", func(): _struct_convert(), 100, 36)
	xar.add_child(st_btn_convert)
	st_btn_repair = _small_btn("维修", func(): _struct_repair(), 100, 36)
	xar.add_child(st_btn_repair)
	st_btn_demolish = _small_btn("拆除", func(): _struct_demolish(), 100, 36)
	xar.add_child(st_btn_demolish)
	st_btn_rebuild = _small_btn("重建哨塔", func(): _rebuild_tower(), 110, 36)
	xar.add_child(st_btn_rebuild)
	var xar2 := HBoxContainer.new()
	xar2.add_theme_constant_override("separation", 6)
	xsv.add_child(xar2)
	st_btn_upgrade = _small_btn("升级", func(): _struct_upgrade(), 300, 38)
	xar2.add_child(st_btn_upgrade)
	var st_hint := Label.new()
	st_hint.text = "哨塔派人越多火力越猛；农场/仓库/研究台派人越多产出越高"
	st_hint.add_theme_font_size_override("font_size", 13)
	st_hint.add_theme_color_override("font_color", Color(0.6, 0.68, 0.62))
	st_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	xsv.add_child(st_hint)


	var scrim_b := _make_scrim(false)
	root.add_child(scrim_b)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 12
	bar.offset_right = -12
	bar.offset_top = -84
	bar.offset_bottom = -14
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 10)
	bar.name = "BottomBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)


	var rot_box := HBoxContainer.new()
	rot_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	rot_box.offset_left = 150
	rot_box.offset_top = -94
	rot_box.offset_bottom = -16
	rot_box.add_theme_constant_override("separation", 8)
	rot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rot_box)
	rot_box.add_child(_rot_hold_button("⟲", -1.0))
	rot_box.add_child(_rot_hold_button("⟳", 1.0))

	bar.add_child(_make_btn("全员", func(): _toggle_select_all()))
	bar.add_child(_make_btn("招募  %d 食物" % RECRUIT_COST, func(): _recruit()))
	bar.add_child(_make_btn("修墙  %d 废料" % REPAIR_COST, func(): _repair()))
	bar.add_child(_make_btn("建造", func(): _toggle_palette()))
	bar.add_child(_make_btn("训犬 25 食物", func(): _train_dog()))
	btn_cancel_build = _make_btn("结束建造", func(): _cancel_build())
	btn_cancel_build.visible = false
	bar.add_child(btn_cancel_build)


	var scrim_btm := TextureRect.new()
	var gt := Gradient.new()
	gt.set_color(0, Color(0, 0, 0, 0.0))
	gt.set_color(1, Color(0, 0, 0, 0.62))
	var gtex := GradientTexture2D.new()
	gtex.gradient = gt
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(0, 1)
	scrim_btm.texture = gtex
	scrim_btm.stretch_mode = TextureRect.STRETCH_SCALE
	scrim_btm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim_btm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	scrim_btm.offset_top = -170
	scrim_btm.offset_bottom = 0
	root.add_child(scrim_btm)

	var scrim_top := TextureRect.new()
	var gt2 := Gradient.new()
	gt2.set_color(0, Color(0, 0, 0, 0.55))
	gt2.set_color(1, Color(0, 0, 0, 0.0))
	var gtex2 := GradientTexture2D.new()
	gtex2.gradient = gt2
	gtex2.fill_from = Vector2(0, 0)
	gtex2.fill_to = Vector2(0, 1)
	scrim_top.texture = gtex2
	scrim_top.stretch_mode = TextureRect.STRETCH_SCALE
	scrim_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	scrim_top.offset_top = 0
	scrim_top.offset_bottom = 96
	root.add_child(scrim_top)

	lbl_tip = Label.new()
	lbl_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl_tip.offset_left = 12
	lbl_tip.offset_right = -16
	lbl_tip.offset_top = -122
	lbl_tip.offset_bottom = -86
	lbl_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_tip.add_theme_color_override("font_color", Color(0.95, 0.9, 0.55))
	root.add_child(lbl_tip)


	build_palette = PanelContainer.new()
	build_palette.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	build_palette.offset_left = -300
	build_palette.offset_right = 300
	build_palette.offset_top = -640
	build_palette.offset_bottom = -172
	build_palette.add_theme_stylebox_override("panel", _panel_style(0.97))
	build_palette.visible = false
	root.add_child(build_palette)

	var bscroll := ScrollContainer.new()
	bscroll.custom_minimum_size = Vector2(600, 468)
	bscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	build_palette.add_child(bscroll)
	var bp := VBoxContainer.new()
	bp.add_theme_constant_override("separation", 5)
	bscroll.add_child(bp)
	var bpt := Label.new()
	bpt.text = "建造 · 松手开工，施工期间不能再建（派工人加速）"
	bpt.add_theme_font_size_override("font_size", 18)
	bpt.add_theme_color_override("font_color", Color(0.9, 0.95, 0.72))
	bp.add_child(bpt)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	brow.add_child(_small_btn("旋转 90°", func(): _rotate_build(), 200, 34))
	brow.add_child(_small_btn("取消", func(): _cancel_build(), 140, 34))
	bp.add_child(brow)
	var shown_def := false
	var shown_prod := false
	for k in BUILD_DEFS.keys():
		var d: Dictionary = BUILD_DEFS[k]
		if not shown_def and not k.begins_with("farm") and k != "depot" and k != "lab" and k != "antenna":
			var sec1 := Label.new()
			sec1.text = "— 防御工事 —"
			sec1.add_theme_font_size_override("font_size", 14)
			sec1.add_theme_color_override("font_color", Color(0.62, 0.78, 0.86))
			bp.add_child(sec1)
			shown_def = true
		if not shown_prod and (k.begins_with("farm") or k == "depot" or k == "lab" or k == "antenna"):
			var sec2 := Label.new()
			sec2.text = "— 生产与侦察 —"
			sec2.add_theme_font_size_override("font_size", 14)
			sec2.add_theme_color_override("font_color", Color(0.85, 0.85, 0.6))
			bp.add_child(sec2)
			shown_prod = true
		var cost := ""
		if int(d["scrap"]) > 0:
			cost += " %d 废料" % int(d["scrap"])
		if int(d["wood"]) > 0:
			cost += " %d 木料" % int(d["wood"])
		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 34)
		row.set_meta("kind", k)
		build_rows.append(row)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.tooltip_text = str(d["desc"])
		row.text = "%s   %s   ·  %d 秒   %s" % [d["name"], cost.strip_edges(), int(d.get("time", 10.0)), d["desc"]]
		bp.add_child(row)


	over_panel = Control.new()
	over_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_panel.visible = false
	root.add_child(over_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_panel.add_child(dim)
	var over_lbl := Label.new()
	over_lbl.name = "OverText"
	over_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	over_lbl.add_theme_font_size_override("font_size", 40)
	over_panel.add_child(over_lbl)
	var again := _make_btn("重新开始", func(): _restart())
	again.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	again.offset_left = -90
	again.offset_right = 90
	again.offset_top = 60
	again.offset_bottom = 120
	over_panel.add_child(again)


	edge_layer = Control.new()
	edge_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(edge_layer)
	for i in range(5):
		var em := TextureRect.new()
		em.texture = _marker_texture(Color(0.2, 0.72, 0.36))
		em.custom_minimum_size = Vector2(42, 42)
		em.size = Vector2(42, 42)
		em.mouse_filter = Control.MOUSE_FILTER_STOP
		em.visible = false
		var idx2: int = i
		em.gui_input.connect( func(ev: InputEvent):
			if ev is InputEventScreenTouch and ev.pressed:
				_toggle_squad(idx2))
		edge_layer.add_child(em)
		var el := Label.new()
		el.text = SQUAD_LETTERS[i]
		el.add_theme_font_size_override("font_size", 14)
		el.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		el.mouse_filter = Control.MOUSE_FILTER_IGNORE
		el.modulate = Color(0.45, 1.0, 0.65)
		em.add_child(el)
		edge_markers.append(em)

	_build_world_ui()
	_update_ui()
	_layout_topbar()
	var vp2 := get_viewport()
	if vp2 != null and not vp2.size_changed.is_connected(_layout_topbar):
		vp2.size_changed.connect(_layout_topbar)



func _topbar_btn_fit(b: Button, mode: int) -> void :
	if b == null or not is_instance_valid(b):
		return
	var sz: Vector2 = [Vector2(46, 34), Vector2(42, 32), Vector2(38, 29), Vector2(32, 25)][mode]
	var fs: int = [16, 15, 14, 12][mode]
	b.custom_minimum_size = sz
	b.add_theme_font_size_override("font_size", fs)

func _topbar_apply(mode: int) -> void :
	var sep: int = [18, 12, 9, 6][mode]
	var rsep: int = [10, 7, 5, 4][mode]
	var isz: float = [22.0, 20.0, 17.0, 15.0][mode]
	var vsz: int = [17, 15, 14, 13][mode]
	var csz: int = [17, 15, 14, 13][mode]
	var tsz: int = [16, 14, 13, 12][mode]
	top_hb.add_theme_constant_override("separation", sep)
	if top_res_box != null and is_instance_valid(top_res_box):
		top_res_box.add_theme_constant_override("separation", rsep)
	for nm in top_res_names:
		if nm != null and is_instance_valid(nm):
			nm.visible = true
	for ic in top_res_icons:
		if ic != null and is_instance_valid(ic):
			ic.visible = mode <= 1
			ic.custom_minimum_size = Vector2(isz, isz)
	for v in res_value_labels:
		if v != null and is_instance_valid(v):
			v.add_theme_font_size_override("font_size", vsz)
	if lbl_temp != null and is_instance_valid(lbl_temp):
		lbl_temp.visible = mode == 0
		lbl_temp.add_theme_font_size_override("font_size", tsz)
	if lbl_clock != null and is_instance_valid(lbl_clock):
		lbl_clock.add_theme_font_size_override("font_size", csz)
	for b in btn_speed:
		_topbar_btn_fit(b, mode)
	_topbar_btn_fit(btn_squad, mode)
	_topbar_btn_fit(btn_map, mode)
	_topbar_btn_fit(btn_gear, mode)

func _layout_topbar() -> void :
	if top_bar == null or not is_instance_valid(top_bar) or top_hb == null:
		return
	var w: float = 1280.0
	var vp := get_viewport()
	if vp != null:
		w = maxf(vp.get_visible_rect().size.x, 320.0)
	top_bar.scale = Vector2(1, 1)
	top_bar.pivot_offset = Vector2.ZERO
	# 逐档尝试：完整 → 只缩字号/按钮 → 隐藏资源名 → 极简，直到放进屏幕宽度
	var pad: float = 30.0
	var mode_used: int = 0
	for m in range(0, 4):
		_topbar_apply(m)
		mode_used = m
		var mn: float = top_hb.get_combined_minimum_size().x + pad
		if mn <= w:
			break
	var need: float = top_hb.get_combined_minimum_size().x + pad
	if need > w and need > 0.0:
		var k: float = clampf(w / need, 0.70, 1.0)
		top_bar.pivot_offset = Vector2(0, 0)
		top_bar.scale = Vector2(k, k)
	top_compact = mode_used > 0

func _build_world_ui() -> void :

	world_panel = Control.new()
	world_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(world_panel)
	var wbg := ColorRect.new()
	wbg.color = Color(0.04, 0.06, 0.07, 1.0)
	wbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_panel.add_child(wbg)
	var wv := VBoxContainer.new()
	wv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wv.offset_left = 40
	wv.offset_right = -40
	wv.offset_top = 28
	wv.offset_bottom = -28
	wv.add_theme_constant_override("separation", 12)
	world_panel.add_child(wv)
	var headrow := HBoxContainer.new()
	headrow.add_theme_constant_override("separation", 12)
	wv.add_child(headrow)
	headrow.add_child(_small_btn("返回", func(): _world_back_menu(), 90, 44))
	var wtitle := Label.new()
	wtitle.text = "选择世界"
	wtitle.add_theme_font_size_override("font_size", 30)
	wtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headrow.add_child(wtitle)
	wv.add_child(_small_btn("＋ 新建地图", func(): _open_new_world(), 600, 52))
	var hint_lbl := Label.new()
	hint_lbl.text = "下方为已有存档，点击进入对应世界"
	hint_lbl.add_theme_font_size_override("font_size", 15)
	hint_lbl.add_theme_color_override("font_color", Color(0.6, 0.7, 0.62))
	wv.add_child(hint_lbl)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wv.add_child(scroll)
	world_list_vbox = VBoxContainer.new()
	world_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(world_list_vbox)
	world_panel.visible = false


	_build_pick_panel()


	mapinfo_panel = PanelContainer.new()
	mapinfo_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mapinfo_panel.offset_left = -300
	mapinfo_panel.offset_right = 300
	mapinfo_panel.offset_top = -240
	mapinfo_panel.offset_bottom = 240
	mapinfo_panel.add_theme_stylebox_override("panel", _panel_style(0.98))
	ui_root.add_child(mapinfo_panel)
	var mv3 := VBoxContainer.new()
	mv3.add_theme_constant_override("separation", 10)
	mapinfo_panel.add_child(mv3)
	var mitt := Label.new()
	mitt.text = "地图信息"
	mitt.add_theme_font_size_override("font_size", 24)
	mitt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv3.add_child(mitt)
	mapinfo_lbl = Label.new()
	mapinfo_lbl.add_theme_font_size_override("font_size", 17)
	mapinfo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mapinfo_lbl.custom_minimum_size = Vector2(560, 200)
	mv3.add_child(mapinfo_lbl)
	mv3.add_child(_small_btn("复制种子", func(): _copy_map_seed(), 560, 46))
	mv3.add_child(_small_btn("关闭", func(): mapinfo_panel.visible = false, 560, 42))
	mapinfo_panel.visible = false

func _ensure_save_dir() -> void :
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func _world_file(id: String) -> String:
	return SAVE_DIR + "/world_" + id + ".json"

func _list_worlds() -> Array:
	_ensure_save_dir()
	var out: Array = []
	var da := DirAccess.open(SAVE_DIR)
	if da == null:
		return out
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if fn.begins_with("world_") and fn.ends_with(".json"):
			var id2: String = fn.substr(6, fn.length() - 11)
			var rec: Dictionary = _read_world_meta(SAVE_DIR + "/" + fn)
			if not rec.is_empty():
				rec["id"] = id2
				rec["path"] = SAVE_DIR + "/" + fn
				out.append(rec)
		fn = da.get_next()
	da.list_dir_end()
	out.sort_custom( func(a, b): return int(a["id"]) > int(b["id"]))
	return out

func _read_world_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var ff := FileAccess.open(path, FileAccess.READ)
	if ff == null:
		return {}
	var j: Variant = JSON.parse_string(ff.get_as_text())
	ff.close()
	if typeof(j) != TYPE_DICTIONARY:
		return {}
	return {
		"name": str(j.get("name", "新世界")), 
		"seed": int(j.get("seed", 0)), 
		"day": int(j.get("day", 1)), 
		"lastplay": int(j.get("lastplay", 0)), 
		"lat": float(j.get("lat", 0.0)), 
		"lon": float(j.get("lon", 0.0)), 
		"msize": float(j.get("msize", 1400.0)), 
		"mjson": str(j.get("mjson", "")), 
	}


func _lastplay_text(ts: int) -> String:
	if ts <= 0:
		return ""
	var diff: int = Time.get_unix_time_from_system() - ts
	if diff < 3600:
		return "%d 分钟前" % max(1, int(diff / 60))
	var bias: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var ld: Dictionary = Time.get_datetime_dict_from_unix_time(ts + bias)
	return "%02d:%02d" % [int(ld["hour"]), int(ld["minute"])]


func _open_world_panel() -> void :
	phase = "menu"
	time_scale = 0.0
	menu_panel.visible = false
	pause_panel.visible = false
	settings_panel.visible = false
	_panel_show(world_panel)
	new_world_panel.visible = false
	_refresh_world_list()

func _refresh_world_list() -> void :
	for c in world_list_vbox.get_children():
		c.queue_free()
	var worlds: Array = _list_worlds()
	if worlds.is_empty():
		var empty := Label.new()
		empty.text = "还没有世界，点击上方「新建地图」开始"
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", Color(0.62, 0.68, 0.63))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		world_list_vbox.add_child(empty)
		return
	for w in worlds:
		var id3: String = w["id"]
		var b := Button.new()
		var lpt: String = _lastplay_text(int(w.get("lastplay", 0)))
		var place_txt: String = "自定义选点"
		if float(w.get("lat", 0.0)) != 0.0:
			place_txt = "%.3f, %.3f · %.1fkm" % [float(w["lat"]), float(w["lon"]), float(w.get("msize", 1400.0)) / 1000.0]
		var btn_txt: String = "%s\n第 %d 天 · %s" % [str(w["name"]), int(w["day"]), place_txt]
		if lpt != "":
			btn_txt += " · " + lpt
		b.text = btn_txt
		b.custom_minimum_size = Vector2(600, 64)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_stylebox_override("normal", _panel_style(0.95))
		var sbh: StyleBoxFlat = _panel_style(0.98)
		sbh.bg_color = Color(0.15, 0.26, 0.19, 0.98)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.pressed.connect( func(): _load_world(id3))
		world_list_vbox.add_child(b)

func _world_back_menu() -> void :
	world_panel.visible = false
	menu_panel.visible = true

func _open_new_world() -> void :

	await _open_map_picker()

func _next_world_id() -> String:
	var maxid := 0
	for w in _list_worlds():
		maxid = max(maxid, int(w["id"]))
	return str(maxid + 1)

func _purge_world() -> void :


	for b in buildings:
		_detach_free(b.get("node"))
	buildings.clear()
	_bld_hash_n = -1
	_bld_occ_n = -1
	for z in zombies:
		_detach_free(z.get("n"))
	zombies.clear()
	if _lan_zmap.size() > 0:
		_lan_zmap.clear()
	for t in towers:
		_detach_free(t.get("node"))
	towers.clear()
	for st in structures:
		_detach_free(st.get("node"))
	structures.clear()
	for v in vehicles:
		_detach_free(v.get("node"))
	vehicles.clear()
	for d in dogs:
		_detach_free(d.get("node"))
	dogs.clear()
	convoys.clear()
	for u in survivors:
		_detach_free(u)
	survivors.clear()
	selected_units.clear()
	selected_squads.clear()
	unit_rings.clear()
	squads = [[], [], [], [], []]
	squad_order = ["待命", "待命", "待命", "待命", "待命"]
	squad_weapon = ["pistol", "pistol", "pistol", "pistol", "pistol"]
	sel_squad = -1
	focus_bld = {}
	hq_bld = {}
	for pm in pick_marks:
		_detach_free(pm)
	pick_marks.clear()
	water_zones.clear()
	river_pts.clear()
	river_bridges.clear()
	districts.clear()
	radial_roads.clear()
	nav_block.clear()
	nav_dirty = true
	camp_pos = Vector3.ZERO

	_detach_free(world_root.get_node_or_null("SeedCity"))
	if is_instance_valid(prop_root):
		_detach_free(prop_root)
	prop_root = null
	_detach_free(world_root.get_node_or_null("MapRoot"))

	_detach_free(world_root.get_node_or_null("Camp"))

func _detach_free(n: Node) -> void :
	if is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()

func _load_world(id: String) -> void :
	var path2: String = _world_file(id)
	if not FileAccess.file_exists(path2):
		_toast("存档不存在")
		_refresh_world_list()
		return
	active_world_id = id
	active_save_path = path2
	world_panel.visible = false

	var meta2: Dictionary = _read_world_meta(path2)
	map_seed = int(meta2["seed"])
	map_name = str(meta2["name"])
	map_lat = float(meta2.get("lat", 0.0))
	map_lon = float(meta2.get("lon", 0.0))
	map_size_m = float(meta2.get("msize", 1400.0))
	current_map_json = str(meta2.get("mjson", ""))
	current_city_file = current_map_json
	_purge_world()
	if current_map_json != "" and FileAccess.file_exists(current_map_json):
		var mm := _read_map_meta(current_map_json)
		if not mm.is_empty():
			map_lat = float(mm["lat"])
			map_lon = float(mm["lon"])
			map_size_m = float(mm["size"])
		await _gen_city_osm(current_map_json)
	else:
		_toast("这个存档的地图数据已丢失")
		_open_world_panel()
		return
	if buildings.is_empty():
		_toast("地图重建失败")
		_open_world_panel()
		return
	if not _load_game():
		_toast("读档失败")
		_open_world_panel()
		return
	_apply_hq()
	cam_target = camp_pos
	cam_dist = 26.0
	_update_camera()
	_set_phase("day")
	_pick_hud(true)
	var tb: Node = ui_root.get_node_or_null("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = true
	_toast("进入 %s · 第 %d 天" % [map_name, day])

func _open_map_info() -> void :
	mapinfo_lbl.text = "世界名称：%s\n地图种子：%d\n当前天数：第 %d 天\n建筑数量：%d\n幸存人数：%d" % [map_name, map_seed, day, buildings.size(), survivors.size()]
	_panel_show(mapinfo_panel)

func _copy_map_seed() -> void :
	DisplayServer.clipboard_set(str(map_seed))
	_toast("种子已复制：%d" % map_seed)

func _speed_refresh() -> void :
	for i in range(btn_speed.size()):
		if not is_instance_valid(btn_speed[i]):
			continue
		var b: Button = btn_speed[i]
		var on := (time_scale == float(i))
		b.modulate = Color(1, 1, 1) if on else Color(0.55, 0.6, 0.58)
		if on and _last_speed != time_scale:
			_pulse_node(b, 1.18, 0.22)
	if _last_speed != time_scale:
		_last_speed = time_scale

func _set_speed(v: float) -> void :
	if v == 0.0:
		_open_pause()
		return
	if _lan_is() and lan_role == 2:
		_toast("联机时倍速由房主决定")
		_speed_refresh()
		return
	time_scale = v
	_speed_refresh()
	if _lan_is() and lan_role == 1:
		var pid: int = _lan_peer_id()
		if pid > 0:
			net_speed.rpc_id(pid, v)
			lan_speed_last = v
	_toast("速度 ×%d" % int(v))


@rpc("authority", "call_remote", "reliable")
func net_speed(v: float) -> void :
	if lan_role != 2:
		return
	time_scale = max(1.0, v)
	_speed_refresh()
	_toast("房主把速度调成 ×%d" % int(v))

func _repair_bld() -> void :
	if focus_bld.is_empty():
		return
	var b: Dictionary = focus_bld
	var hpmax: float = float(b.get("hp_max", 100.0))
	var dmg: float = hpmax - float(b.get("hp", 0.0))
	if not bool(b.get("breached", false)) and dmg < 2.0:
		_toast("门窗完好，不用修")
		return
	# 耐久整体抬到三位数后，修补单价同步下调，别修一次就掏空家底
	var cost_w: int = int(ceil(dmg * 0.012)) + 3
	var cost_s: int = int(ceil(dmg * 0.02)) + 5
	if wood < cost_w or scrap < cost_s:
		_toast("修门窗要 %d 木料 %d 废料" % [cost_w, cost_s])
		return
	wood -= cost_w
	scrap -= cost_s
	b["hp"] = hpmax
	b["breached"] = false
	var bn: Variant = b.get("node", null)
	if bn is Node3D and is_instance_valid(bn):
		var mk := (bn as Node3D).get_node_or_null("BreachMark")
		if mk != null:
			mk.queue_free()
	nav_dirty = true
	_toast("门窗修好了，能继续派人")
	_play_sfx("res://audio/build.wav", -8.0)
	_refresh_bld_panel()


func _demolish_bld() -> void :
	if focus_bld.is_empty():
		return
	var b: Dictionary = focus_bld
	if str(b.get("role", "")) == "hq":
		_toast("总部不能拆")
		return
	if float(b.get("demo", 0.0)) > 0.0:
		b["demo"] = 0.0
		_toast("已取消拆迁")
		_refresh_bld_panel()
		return
	var rad: float = float(b["rad"])
	b["demo"] = 0.001
	b["demo_total"] = 16.0 + rad * 4.0
	b["demo_req"] = clampi(int(rad / 1.6) + 1, 1, 4)
	_toast("开始拆迁 · 需要 %d 名工人，派工人进驻后进度才会走" % int(b["demo_req"]))
	_play_sfx("res://audio/build.wav", -12.0)
	_refresh_bld_panel()


func _demo_tick(dt: float) -> void :
	var done: Array = []
	for b in buildings:
		if float(b.get("demo", 0.0)) <= 0.0:
			continue
		var w: int = int(b["workers"])
		if w <= 0:
			continue
		var total: float = max(1.0, float(b.get("demo_total", 20.0)))
		b["demo"] = min(1.0, float(b["demo"]) + dt * float(min(w, int(b.get("demo_req", 1))) * 2) / total)
		if float(b["demo"]) >= 1.0:
			done.append(b)
	for b in done:
		_finish_demo(b)


func _finish_demo(b: Dictionary) -> void :
	nav_dirty = true
	var rad: float = float(b["rad"])
	var gain_s := 14 + int(rad * 6.0) + int(float(b["stock"]) * 0.1)
	var gain_w := 8 + int(rad * 3.0)
	scrap += gain_s
	wood += gain_w
	var bn: Node3D = b["node"]
	if is_instance_valid(bn):
		_damage_effect(bn.position)
		bn.queue_free()

	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b:
			_release_to_idle(u)
	if b == hq_bld:
		hq_bld = {}
	buildings.erase(b)
	_close_bld()
	_toast("拆除完成 · +%d 废料 +%d 木料" % [gain_s, gain_w])
	_play_sfx("res://audio/build.wav", -6.0)
	_save_game()
	_update_ui()


func _convert_bld(role: String) -> void :
	if focus_bld.is_empty():
		return
	var b: Dictionary = focus_bld
	if str(b.get("role", "")) == "hq":
		_toast("总部不能再改造")
		return
	if float(b.get("demo", 0.0)) > 0.0:
		_toast("拆迁中，先取消拆迁")
		return
	if str(b.get("role", "")) == role:
		_toast("这栋已经是%s了" % _role_name(role))
		return
	var rad: float = float(b["rad"])
	var cs := {"depot": 20, "shelter": 15, "kitchen": 25, "lab": 30, "clinic": 35}
	var cw := {"depot": 10, "shelter": 20, "kitchen": 15, "lab": 10, "clinic": 20}
	var cost_s: int = int(cs.get(role, 20)) + int(rad * 2.0)
	var cost_w: int = int(cw.get(role, 10)) + int(rad)
	if scrap < cost_s or wood < cost_w:
		_toast("改造 %s 要 %d 废料 %d 木料" % [_role_name(role), cost_s, cost_w])
		return
	scrap -= cost_s
	wood -= cost_w
	var old_role := str(b.get("role", ""))
	b["role"] = role
	b["node"].set_meta("role", role)
	_mark_role(b)
	if role == "depot":
		b["stock_max"] = float(b["stock_max"]) + 40.0
	if old_role == "depot":
		b["stock_max"] = max(60.0, float(b["stock_max"]) - 40.0)
	if old_role == "shelter":
		survivor_cap = max(8, survivor_cap - 2)
	if role == "shelter":
		survivor_cap += 2
	_toast("已改造为%s · 派工人进驻后每天产出" % _role_name(role))
	_play_sfx("res://audio/build.wav", -6.0)
	_refresh_bld_panel()
	_save_game()
	_update_ui()


func _structure_at(w: Vector3, max_d: float) -> Variant:
	for st in structures:
		var sn: Node3D = st["node"]
		if not is_instance_valid(sn):
			continue
		var dim := Vector2(sn.position.x - w.x, sn.position.z - w.z).length()
		var reach := max_d
		if st["type"] == "farm":
			reach = 4.6
		if dim < reach:
			return st
	return null

func _tower_near(pos: Vector3, r: float) -> Variant:
	for t in towers:
		var tn: Node3D = t["node"]
		if not is_instance_valid(tn):
			continue
		if Vector2(tn.position.x - pos.x, tn.position.z - pos.z).length() < r:
			return t
	return null


func _destroy_tower(t: Dictionary) -> void :
	var tn: Node3D = t["node"]
	if is_instance_valid(tn):
		_nav_unblock_circle(tn.position, 2.2)
	var pos: Vector3 = tn.position if is_instance_valid(tn) else Vector3.ZERO
	var crew := int(t.get("crew", 0))
	var wpn := int(t.get("weapon", 0))
	var wkey0 := _tower_wkey(t)
	var was_site := _site_of(t)
	towers.erase(t)
	if is_instance_valid(tn):
		_damage_effect(pos)
		tn.queue_free()
	if was_site or crew <= 0:
		_toast("哨塔被啃倒了" if not was_site else "还没建好的哨塔被啃没了")
		return
	var rn := Node3D.new()
	rn.position = Vector3(pos.x, 0, pos.z)
	world_root.add_child(rn)
	box(rn, Vector3(2.6, 0.7, 2.6), Vector3(0, 0.35, 0), Color(0.4, 0.4, 0.42), 0.2)
	box(rn, Vector3(1.6, 0.9, 0.8), Vector3(0.5, 0.9, 0.3), Color(0.34, 0.34, 0.36), 0.3)
	box(rn, Vector3(0.8, 0.5, 1.4), Vector3(-0.7, 0.6, -0.4), Color(0.3, 0.3, 0.32), 0.2)
	structures.append({"node": rn, "type": "tower_ruin", "hp": 1200.0, "max": 1200.0, "workers": 0, "crew": crew, "weapon": wpn, "wkey": wkey0, "built": 1.0})
	_toast("哨塔被啃倒，%d 名守卫还在废墟里，可原地重建" % crew)


func _rebuild_tower() -> void :
	if focus_struct.is_empty() or str(focus_struct.get("type", "")) != "tower_ruin":
		return
	if scrap < 30 or wood < 10:
		_toast("重建要 30 废料 10 木料")
		return
	var st: Dictionary = focus_struct
	var pos: Vector3 = st["node"].position
	var crew := int(st.get("crew", 0))
	var wpn := int(st.get("weapon", 0))
	var wkey1 := str(st.get("wkey", ""))
	scrap -= 30
	wood -= 10
	if is_instance_valid(st["node"]):
		st["node"].queue_free()
	structures.erase(st)
	_close_struct()
	_build_tower_at(pos.x, pos.z)
	var t: Dictionary = towers.back()
	t["crew"] = crew
	t["weapon"] = wpn
	if wkey1 != "":
		t["wkey"] = wkey1
	_play_sfx(SFX_BUILD, -6.0)
	_toast("哨塔重建中，守卫回来了")
	_save_game()
	_update_ui()


func _tower_at(w: Vector3, max_d: float) -> Variant:
	for t in towers:
		var tn: Node3D = t["node"]
		if not is_instance_valid(tn):
			continue
		if Vector2(tn.position.x - w.x, tn.position.z - w.z).length() < max_d:
			return t
	return null

func _open_struct(st: Dictionary) -> void :
	focus_struct = st
	focus_tower = {}
	_close_bld()
	_panel_show(st_panel)
	_refresh_struct_panel()

func _open_tower(t: Dictionary) -> void :
	focus_tower = t
	focus_struct = {}
	_close_bld()
	_panel_show(st_panel)
	_refresh_struct_panel()

func _close_struct() -> void :
	focus_struct = {}
	focus_tower = {}
	st_panel.visible = false

func _struct_free_worker() -> Variant:
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if bool(u.get_meta("inside", false)):
			continue
		var bb: Dictionary = u.get_meta("bld", {})
		var ss: Dictionary = u.get_meta("st", {})
		if bb.is_empty() and ss.is_empty() and str(u.get_meta("state", "")) != "work":
			return u
	return null

func _refresh_struct_panel() -> void :
	if focus_tower.is_empty() and focus_struct.is_empty():
		st_panel.visible = false
		return
	_panel_show(st_panel)
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var kind := "tower" if tower else str(focus_struct["type"])
	var names := {"tower": "哨塔", "wall": "木栅栏", "wall_wire": "铁丝网", "wall_metal": "金属墙", "wall_brick": "砖墙", "gate": "木门", "gate_fort": "要塞门", "farm": "农场", "depot": "仓库", "lab": "研究台", "antenna": "无线电塔", "garage": "车库", "tower_ruin": "哨塔废墟"}
	st_title.text = str(names.get(kind, "建筑"))
	var hp: float = float(t.get("hp", 0.0))
	var mx: float = float(t.get("max", 1.0))
	var crew := int(t.get("crew", 0)) if tower else int(t.get("workers", 0))
	st_crew.text = ("守卫 %d 人 · 火力 ×%.2f" % [crew, 1.0 + 0.22 * crew]) if tower else ("工人 %d 人" % crew)
	if _site_of(t):
		st_info.text = "施工中 %d%% · 派工人可加速，完工才生效" % int(float(t.get("built", 0.0)) * 100.0)
		st_row_worker.visible = true
		st_btn_weapon.visible = false
		st_btn_repair.visible = false
		st_btn_demolish.visible = false
		st_btn_convert.visible = false
		st_btn_upgrade.visible = false
		return
	if kind == "tower_ruin":
		st_info.text = "废墟 · 还有 %d 名守卫" % int(t.get("crew", 0))
		st_crew.text = "守卫 %d 人" % int(t.get("crew", 0))
		st_row_worker.visible = false
		st_btn_weapon.visible = false
		st_btn_convert.visible = false
		st_btn_repair.visible = false
		st_btn_rebuild.visible = true
		st_btn_demolish.visible = true
		st_btn_upgrade.visible = false
		return
	st_btn_rebuild.visible = false
	st_info.text = "耐久 %d / %d" % [int(hp), int(mx)]
	if tower:
		var wk2: String = _tower_wkey(t)
		var wd3: Dictionary = _wpn(wk2)
		st_info.text += "  ·  %s（伤害 %d / %.2f 秒 · 射程 %d m · 每发 %d 弹药）" % [str(wd3["n"]), int(wd3["dmg"]), float(wd3["cd"]), int(wd3["rng"]), int(wd3["ammo"])]
		if int(t.get("crew", 0)) <= 0:
			st_info.text += "\n无人值守，不会开火 —— 先派警卫"
	elif kind == "farm":
		st_info.text += "  ·  日产 %d 食物" % (3 + 2 * crew)
	elif kind == "depot":
		st_info.text += "  ·  日产 %d 废料 %d 木料" % [2 + crew, 1 + crew]
	elif kind == "lab":
		st_info.text += "  ·  日产 %d 研究点" % int(1.5 + 1.5 * crew)
	else:
		st_info.text += "  ·  挡路就好，别指望它挡住一辈子"
	st_row_worker.visible = not _is_wall_like(kind)
	st_btn_weapon.visible = tower
	if tower:
		st_btn_weapon.text = "换武器（%s）" % _wpn_name(_tower_wkey(t))
	st_btn_convert.visible = not tower and (kind == "farm" or kind == "depot")
	st_btn_convert.text = "改仓库" if kind == "farm" else "改农田"
	st_btn_repair.visible = hp < mx
	st_btn_demolish.visible = true
	var up_target: String = _upgrade_target_of(kind)
	st_btn_upgrade.visible = up_target != ""
	if up_target != "":
		var uod: Dictionary = BUILD_DEFS[kind]
		var und: Dictionary = BUILD_DEFS[up_target]
		var up_scrap: int = max(0, int(und["scrap"]) - int(int(uod["scrap"]) * 0.5))
		var up_wood: int = max(0, int(und["wood"]) - int(int(uod["wood"]) * 0.5))
		st_btn_upgrade.text = "升级%s · %d废料 %d木料" % [str(und["name"]), up_scrap, up_wood]
		st_btn_upgrade.disabled = scrap < up_scrap or wood < up_wood

func _struct_add_worker() -> void :
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	if tower:
		var t: Dictionary = focus_tower
		if int(t["crew"]) >= 4:
			_toast("这座塔最多 4 名警卫")
			return
		var u2: Variant = _find_idle_person()
		if u2 == null:
			_no_idle_toast()
			return
		var uu: Node3D = u2
		uu.set_meta("st", {})
		uu.set_meta("bld", {})
		uu.set_meta("state", "work")
		uu.set_meta("dest", t["node"].position + Vector3(1.6, 0, 0))
		uu.position = t["node"].position + Vector3(1.6, 0, 0)
		uu.set_meta("towerg", true)
		uu.set_meta("job", "guard")
		t["crew"] = int(t["crew"]) + 1
		_toast("警卫 +1，塔火力 ×%.2f" % (1.0 + 0.22 * int(t["crew"])))
		_refresh_struct_panel()
		_save_game()
		return
	var stx: Dictionary = focus_struct
	if int(stx.get("workers", 0)) >= 3:
		_toast("这一处最多 3 个工人")
		return
	var uv: Variant = _find_idle_person()
	if uv == null:
		_no_idle_toast()
		return
	var u3: Node3D = uv
	var job: String = _post_job(str(stx["type"]))
	u3.set_meta("st", stx)
	u3.set_meta("bld", {})
	u3.set_meta("job", job)
	u3.set_meta("state", "goto")
	var sn: Node3D = stx["node"]
	u3.set_meta("dest", sn.position + Vector3(2.4, 0, 2.4))
	u3.set_meta("path", _nav_path(u3.position, sn.position + Vector3(2.4, 0, 2.4)))
	u3.set_meta("pidx", 0)
	stx["workers"] = int(stx["workers"]) + 1
	_toast("%s +1（%s）" % [str(JOB_NAMES.get(job, "工人")), str(JOB_NAMES.get(job, "工人"))])
	_refresh_struct_panel()
	_save_game()

func _struct_remove_worker() -> void :
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var cnt := int(t.get("crew", 0)) if tower else int(t.get("workers", 0))
	if cnt <= 0:
		_toast("这里没人")
		return
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var match : bool = bool(u.get_meta("towerg", false)) if tower else (u.get_meta("st", {}) == t)
		if match :
			if tower:
				u.set_meta("towerg", false)
				t["crew"] = cnt - 1
			else:
				t["workers"] = cnt - 1
			_release_to_idle(u)
			_refresh_struct_panel()
			_save_game()
			return
	if tower:
		t["crew"] = 0
	else:
		t["workers"] = 0
	_refresh_struct_panel()

func _struct_clear_workers() -> void :
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var to_release: Array = []
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var match : bool = bool(u.get_meta("towerg", false)) if tower else (u.get_meta("st", {}) == t)
		if match :
			to_release.append(u)
	for u in to_release:
		if tower:
			u.set_meta("towerg", false)
		_release_to_idle(u)
	if tower:
		t["crew"] = 0
	else:
		t["workers"] = 0
	_refresh_struct_panel()
	_save_game()

func _struct_weapon() -> void :
	if focus_tower.is_empty():
		return
	var t: Dictionary = focus_tower
	if int(t["crew"]) <= 0:
		_toast("先派警卫上塔，再配武器")
		return
	var nk: String = _next_wpn(_tower_wkey(t))
	var wd: Dictionary = _wpn(nk)
	if not _can_buy_wpn(nk):
		_toast("换%s不够：要 %d 研究 / %d 废料 / %d 弹药" % [str(wd["n"]), int(wd["tech"]), int(wd["scrap"]), int(wd["ammo_cost"])])
		return
	_pay_wpn(nk)
	t["wkey"] = nk
	t["weapon"] = WEAPON_ORDER.find(nk)
	t["range"] = float(wd["rng"])
	t["dmg"] = float(wd["dmg"])
	_toast("哨塔换装%s：伤害 %d · 射程 %d 米 · 每发 %d 弹药" % [str(wd["n"]), int(wd["dmg"]), int(wd["rng"]), int(wd["ammo"])])
	_play_sfx(SFX_BUILD, -8.0)
	_refresh_struct_panel()
	_save_game()

func _struct_repair() -> void :
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var t: Dictionary = focus_tower if not focus_tower.is_empty() else focus_struct
	var mx: float = float(t.get("max", 1.0))
	if float(t.get("hp", 0.0)) >= mx:
		_toast("是完好的")
		return
	var cost := int(max(6.0, mx * 0.02))
	if scrap < cost:
		_toast("维修要 %d 废料" % cost)
		return
	scrap -= cost
	t["hp"] = mx
	_toast("修好了 · -%d 废料" % cost)
	_play_sfx(SFX_BUILD, -8.0)
	_refresh_struct_panel()
	_save_game()
	_update_ui()

func _struct_demolish() -> void :
	if not focus_struct.is_empty() and str(focus_struct.get("type", "")) == "tower_ruin":
		var st: Dictionary = focus_struct
		if is_instance_valid(st["node"]):
			st["node"].queue_free()
		structures.erase(st)
		scrap += 8
		_close_struct()
		_toast("废墟清掉了 · +8 废料")
		_save_game()
		return
	if focus_tower.is_empty() and focus_struct.is_empty():
		return
	var tower := not focus_tower.is_empty()
	var t: Dictionary = focus_tower if tower else focus_struct
	var n: Node3D = t["node"]
	if not is_instance_valid(n):
		return
	n.queue_free()
	if tower:
		towers.erase(t)
		for u in survivors:
			if is_instance_valid(u) and bool(u.get_meta("towerg", false)):
				u.set_meta("towerg", false)
				u.set_meta("state", "idle")
	else:
		var kind := str(t["type"])
		for u in survivors:
			if is_instance_valid(u) and u.get_meta("st", {}) == t:
				u.set_meta("st", {})
				u.set_meta("state", "idle")
		structures.erase(t)
		var refund := 6
		if kind == "farm":
			refund = 25
			wood += 12
		elif kind == "depot":
			refund = 18
			wood += 8
		elif kind == "lab":
			refund = 20
			wood += 8
		elif kind == "gate":
			refund = 10
			wood += 12
		scrap += refund
		_toast("拆除 · +%d 废料" % refund)
	_close_struct()
	_save_game()
	_update_ui()

func _struct_hp_of(kind: String) -> float:
	var hp_map := {"wall": 400.0, "wall_wire": 120.0, "wall_metal": 900.0, "wall_brick": 1600.0, "gate": 1600.0, "gate_fort": 3500.0, "farm": 520.0, "depot": 600.0, "lab": 460.0, "antenna": 400.0, "garage": 800.0}
	return hp_map.get(kind, 400.0)


func _upgrade_target_of(kind: String) -> String:
	var wi: int = WALL_UPGRADE.find(kind)
	if wi >= 0 and wi < WALL_UPGRADE.size() - 1:
		return WALL_UPGRADE[wi + 1]
	var gi: int = GATE_UPGRADE.find(kind)
	if gi >= 0 and gi < GATE_UPGRADE.size() - 1:
		return GATE_UPGRADE[gi + 1]
	return ""


func _clear_node_children(n: Node3D) -> void :
	for c in n.get_children():
		n.remove_child(c)
		c.free()


func _struct_upgrade() -> void :
	if focus_struct.is_empty():
		return
	var st: Dictionary = focus_struct
	var kind: String = str(st["type"])
	var target: String = _upgrade_target_of(kind)
	if target == "":
		return
	if _site_of(st):
		_toast("还在施工，完工再升级")
		return
	var od: Dictionary = BUILD_DEFS[kind]
	var nd: Dictionary = BUILD_DEFS[target]
	var pay_scrap: int = max(0, int(nd["scrap"]) - int(int(od["scrap"]) * 0.5))
	var pay_wood: int = max(0, int(nd["wood"]) - int(int(od["wood"]) * 0.5))
	if scrap < pay_scrap or wood < pay_wood:
		_toast("升级要 %d 废料 %d 木料，不够" % [pay_scrap, pay_wood])
		return
	scrap -= pay_scrap
	wood -= pay_wood
	var n: Node3D = st["node"]
	_clear_node_children(n)
	_build_structure_visual(n, target)
	st["type"] = target
	var newmax: float = _struct_hp_of(target)
	st["max"] = newmax
	st["hp"] = newmax
	st["built"] = 0.0
	st["bt"] = max(4.0, float(nd["time"]) * 0.6)
	_mark_site(st)
	_toast("升级为%s · 施工中（工人保留）" % str(nd["name"]))
	_play_sfx(SFX_BUILD, -8.0)
	_refresh_struct_panel()
	_update_ui()
	_save_game()


func _struct_convert() -> void :
	if focus_struct.is_empty():
		return
	var st2: Dictionary = focus_struct
	var kind: String = str(st2["type"])
	var role: String = ""
	if kind == "farm":
		role = "depot"
	elif kind == "depot":
		role = "farm"
	if role == "":
		return
	if _site_of(st2):
		_toast("还在施工，完工再改")
		return
	var conv_scrap := 10
	var conv_wood := 5
	if scrap < conv_scrap or wood < conv_wood:
		_toast("改造要 %d 废料 %d 木料" % [conv_scrap, conv_wood])
		return
	scrap -= conv_scrap
	wood -= conv_wood
	var n2: Node3D = st2["node"]
	_clear_node_children(n2)
	_build_structure_visual(n2, role)
	st2["type"] = role
	var cmx: float = _struct_hp_of(role)
	st2["max"] = cmx
	st2["hp"] = cmx
	st2["built"] = 0.0
	st2["bt"] = 8.0
	_mark_site(st2)
	var cm := {"farm": "农田", "depot": "仓库"}
	_toast("已改成%s，施工完开始产出" % cm[role])
	_play_sfx(SFX_BUILD, -8.0)
	_refresh_struct_panel()
	_update_ui()
	_save_game()

# ===== 建筑占地标识（对标《无感染区》：功能建筑盖半透明绿块+细亮边，被攻破的盖红块）=====
var bld_ovl_root: Node3D = null
var bld_ovl_items: Dictionary = {}

func _bld_ovl_mat(green: bool) -> StandardMaterial3D:
	var key := "ovl_g" if green else "ovl_r"
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.30, 0.86, 0.45, 0.26) if green else Color(0.95, 0.26, 0.24, 0.30)
	mat_cache[key] = m
	return m

func _bld_ovl_line_mat(green: bool) -> StandardMaterial3D:
	var key := "ovl_lg" if green else "ovl_lr"
	if mat_cache.has(key):
		return mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mat_cache[key] = m
	return m

# 目标：顶部一层半透明面 + 一圈发亮的细边（俯视时像 IFZ 的绿色建筑块）
func _bld_ovl_build(poly: Array, h: float) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(PackedVector2Array(poly))
	if idx.size() < 3:
		return []
	var yy: float = h + 0.10
	for k in range(0, idx.size() - 2, 3):
		for ii in [idx[k], idx[k + 1], idx[k + 2]]:
			var p: Vector2 = poly[ii]
			st.set_normal(Vector3(0, 1, 0))
			st.add_vertex(Vector3(p.x, yy, p.y))
	var cap: ArrayMesh = st.commit()
	var lt := SurfaceTool.new()
	lt.begin(Mesh.PRIMITIVE_LINES)
	var n: int = poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b2: Vector2 = poly[(i + 1) % n]
		lt.add_vertex(Vector3(a.x, yy + 0.03, a.y))
		lt.add_vertex(Vector3(b2.x, yy + 0.03, b2.y))
	var lines: ArrayMesh = lt.commit()
	return [cap, lines]

func _bld_ovl_tick() -> void:
	if bld_ovl_root == null or not is_instance_valid(bld_ovl_root):
		bld_ovl_root = Node3D.new()
		bld_ovl_root.name = "BldOverlays"
		world_root.add_child(bld_ovl_root)
		bld_ovl_items.clear()
	var seen: int = 0
	for b in buildings:
		var role: String = str(b.get("role", ""))
		var breached: bool = bool(b.get("breached", false))
		var want_red: bool = breached
		if role == "" and not breached:
			continue
		seen += 1
		if seen > 260:
			break
		var id: int = int(b.get("id", -1))
		var st_state: int = 2 if breached else 1
		var cur: Dictionary = bld_ovl_items.get(id, {})
		if not cur.is_empty() and int(cur.get("st", 0)) == st_state and is_instance_valid(cur.get("node", null)):
			continue
		if not cur.is_empty() and is_instance_valid(cur.get("node", null)):
			(cur["node"] as Node3D).queue_free()
		var node := Node3D.new()
		node.position = Vector3(b["pos"].x, 0, b["pos"].z)
		bld_ovl_root.add_child(node)
		var poly: Array = b.get("poly", [])
		var meshes: Array = _bld_ovl_build(poly, float(b.get("h", 8.0)))
		if meshes.size() < 2:
			node.queue_free()
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[0]
		mi.material_override = _bld_ovl_mat(not want_red)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		var li := MeshInstance3D.new()
		li.mesh = meshes[1]
		var lm := _bld_ovl_line_mat(not want_red)
		li.material_override = lm
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(li)
		bld_ovl_items[id] = {"node": node, "st": st_state}

func _open_bld(b: Dictionary) -> void :
	bld_ro = _lan_owned(b)
	if not bld_ro and _lan_blocked_bld(b):
		return
	_close_struct()
	focus_bld = b
	_panel_show(bld_panel)
	_refresh_bld_panel()

func _close_bld() -> void :
	focus_bld = {}
	bld_ro = false
	bld_panel.visible = false

func _panel_add_worker() -> void :
	if bld_ro:
		_toast("对方的建筑只能查看，不能操作")
		return
	if focus_bld.is_empty():
		return
	if _assign_worker(focus_bld):
		_refresh_bld_panel()

func _panel_auto_assign() -> void :
	if bld_ro:
		_toast("对方的建筑只能查看，不能操作")
		return
	if focus_bld.is_empty():
		return
	var role: String = str(focus_bld.get("role", ""))
	if role == "":
		_toast("先把它改成设施，自动补岗才认职业")
		return
	var job: String = _post_job(role)
	var prefer: String = str(JOB_PROF.get(job, ""))
	var pick: Variant = null
	for u in survivors:
		if is_instance_valid(u) and _job_of(u) == "idle" and _prof_of(u) == prefer:
			pick = u
			break
	if pick == null:
		pick = _find_idle_person()
	if pick == null:
		_no_idle_toast()
		return
	_send_worker(focus_bld, pick, job)
	_refresh_bld_panel(true)
	_toast("已按职业补岗：%s → %s（效率 %d%%）" % [_prof_name(pick), str(JOB_NAMES.get(job, "工人")), int(_unit_eff(pick) * 100.0)])

func _panel_remove_worker() -> void :
	if bld_ro:
		_toast("对方的建筑只能查看，不能操作")
		return
	if focus_bld.is_empty():
		return
	_release_worker(focus_bld)
	_refresh_bld_panel()

func _panel_recall() -> void :
	if bld_ro:
		_toast("对方的建筑只能查看，不能操作")
		return
	if focus_bld.is_empty():
		return
	while int(focus_bld["workers"]) > 0:
		_release_worker(focus_bld)
	_refresh_bld_panel()

func _panel_set_prio(v: int) -> void :
	if bld_ro:
		_toast("对方的建筑只能查看，不能操作")
		return
	if focus_bld.is_empty():
		return
	focus_bld["prio"] = v
	_refresh_bld_panel()

func _kind_name(k: String) -> String:
	if k == "food":
		return "食物"
	if k == "ammo":
		return "弹药"
	if k == "med":
		return "药品"
	if k == "wood":
		return "木料"
	if k == "tech":
		return "书籍"
	return "废料"

func _loot_hint(weights: Dictionary) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var parts: Array = []
	for k in LOOT_KEYS:
		if not weights.has(k):
			continue
		var share: float = float(weights[k]) / total
		if share < 0.06:
			continue
		var lvl := "低"
		if share >= 0.35:
			lvl = "高"
		elif share >= 0.16:
			lvl = "中"
		parts.append(_kind_name(str(k)) + lvl)
	return "可能搜出：" + " · ".join(parts)

func _deposit(kind: String, n: int) -> void :
	if n <= 0:
		return
	if kind == "food":
		food += n
	elif kind == "ammo":
		ammo += n
	elif kind == "med":
		med += n
	elif kind == "wood":
		wood += n
	elif kind == "tech":
		tech += float(n)
	else:
		scrap += n

func _kind_color(kind: String) -> Color:
	match kind:
		"food":
			return Color(0.95, 0.7, 0.35)
		"wood":
			return Color(0.62, 0.45, 0.28)
		"ammo":
			return Color(0.8, 0.72, 0.45)
		"med":
			return Color(0.85, 0.45, 0.5)
		"tech":
			return Color(0.5, 0.75, 0.65)
		_:
			return Color(0.65, 0.68, 0.72)


func _refresh_carry_box(u: Node3D) -> void :
	var cb: Node3D = null
	if u.has_meta("carry_box"):
		var cvv: Variant = u.get_meta("carry_box")
		if cvv is Node3D:
			cb = cvv
	var n: int = int(u.get_meta("carry_n", 0))
	if n <= 0:
		if cb != null and is_instance_valid(cb):
			cb.visible = false
		return
	var kind: String = str(u.get_meta("carry_kind", ""))
	if cb == null or not is_instance_valid(cb):
		cb = Node3D.new()
		cb.name = "CarryBox"
		u.add_child(cb)
		u.set_meta("carry_box", cb)
	for c in cb.get_children():
		c.queue_free()
	var sz: float = 0.55 + float(n) * 0.07

	box(cb, Vector3(sz, sz, sz), Vector3(0.55, 1.95, 0.25), _kind_color(kind), 0.15)
	cb.visible = true


func _unit_deposit_carry(u: Node3D) -> void :
	var kind: String = str(u.get_meta("carry_kind", ""))
	var n: int = int(u.get_meta("carry_n", 0))
	if kind != "" and n > 0:
		_deposit(kind, n)
	u.set_meta("carry_kind", "")
	u.set_meta("carry_n", 0)
	u.set_meta("loot_acc", 0.0)
	_refresh_carry_box(u)


func _nearest_storage(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for b in buildings:
		var r: String = str(b.get("role", ""))
		if r == "hq" or r == "depot" or r == "shelter":
			var d: float = Vector2(b["pos"].x - pos.x, b["pos"].z - pos.z).length()
			if d < bd:
				bd = d
				best = b
	if not best.is_empty():
		return best
	for b in buildings:
		if str(b.get("role", "")) == "hq":
			return b
	return best


func _bld_outside_point(b: Dictionary, from_pos: Vector3) -> Vector3:
	var bp: Vector3 = b["pos"]
	var rad: float = float(b["rad"]) + 2.0
	var d := Vector2(from_pos.x - bp.x, from_pos.z - bp.z)
	if d.length() < 0.01:
		d = Vector2(0.0, 1.0)
	d = d.normalized()
	return Vector3(bp.x + d.x * rad, 0.0, bp.z + d.y * rad)

func _bld_taken_total(b: Dictionary) -> int :
	var tk: Dictionary = b.get("taken", {})
	var n := 0
	for k in tk:
		n += int(tk[k])
	return n


func _bld_panel_sig() -> String:
	if focus_bld.is_empty():
		return ""
	return "%s|%.0f|%d|%s|%.0f|%s|%d|%s|%d|%.0f|%.0f|%d|%d" % [
		str(focus_bld.get("id", -1)), float(focus_bld.get("stock", 0.0)),
		int(focus_bld.get("workers", 0)), str(focus_bld.get("role", "")),
		float(focus_bld.get("demo", 0.0)), str(bool(focus_bld.get("breached", false))),
		int(focus_bld.get("squad_in", 0)), str(bld_ro),
		int(focus_bld.get("prio", 1)), float(focus_bld.get("rad", 5.0)),
		float(focus_bld.get("h", 10.0)),
		int(round(float(focus_bld.get("search", 0.0)) * 100.0)),
		int(_bld_taken_total(focus_bld))]


func _refresh_bld_panel(force := false) -> void :
	if focus_bld.is_empty():
		bld_panel.visible = false
		bld_panel_sig = ""
		return
	# 这个函数原来被 _process 每帧调用：每帧都重新生成 280x172 的缩略图纹理、
	# 把物资格子全部删掉重建。手机上等于每秒创建/销毁 60 张纹理，
	# 玩几分钟就会把显存/驱动拖崩（这就是"玩一会闪退"的元凶）。
	# 现在只有面板里真正显示的东西变了才重建。
	var sig_now := _bld_panel_sig()
	if not force and sig_now == bld_panel_sig and bld_panel.visible:
		return
	bld_panel_sig = sig_now
	_panel_show(bld_panel)
	var sm: float = float(focus_bld["stock_max"])
	var stock: float = float(focus_bld["stock"])
	var role := str(focus_bld.get("role", ""))
	var demo: float = float(focus_bld.get("demo", 0.0))

	if role != "":
		bld_title.text = _role_name(role)
	elif stock <= 0.0:
		bld_title.text = "已废弃"
	else:
		var sp0: float = float(focus_bld.get("search", 0.0))
		bld_title.text = "未搜完 · %d%%" % int(sp0 * 100.0) if sp0 < 1.0 else "已搜空"
	if bld_ro:
		bld_title.text = "对方 · " + bld_title.text
		bld_title.add_theme_color_override("font_color", Color(0.72, 0.73, 0.75))
		bld_sub.text = "对方归属（%s）· 只能查看，不能操作" % str(remote.get("n", "对方"))
		bld_sub.add_theme_color_override("font_color", Color(0.66, 0.67, 0.69))
	else:
		bld_title.remove_theme_color_override("font_color")
		bld_sub.remove_theme_color_override("font_color")
	for rb in bld_panel.find_children("*", "Button", true, false):
		var rbt := rb as Button
		if rbt == null:
			continue
		if rbt.text == "✕" or rbt.text == "?":
			continue
		rbt.disabled = bld_ro

	bld_squad_badge.text = "%d/4" % int(focus_bld["workers"])
	if bool(focus_bld.get("breached", false)):
		bld_title.text = "对方 · 门窗已破" if bld_ro else "门窗已破 · 已废弃"
		bld_title.add_theme_color_override("font_color", Color(0.72, 0.73, 0.75) if bld_ro else Color(0.96, 0.3, 0.24))
	elif not bld_ro:
		bld_title.remove_theme_color_override("font_color")

	bld_thumb.texture = _bld_thumbnail(focus_bld)

	var sp: float = float(focus_bld.get("search", 0.0))
	var built_role := str(focus_bld.get("role", "")) != ""
	if demo > 0.0:
		bld_bar.value = clamp(demo * 100.0, 0.0, 100.0)
		bld_capacity.text = "拆除中 %d%%" % int(demo * 100.0)
	elif built_role:
		bld_bar.value = clamp(100.0 * stock / max(1.0, sm), 0.0, 100.0) if sm > 0.0 else 0.0
		bld_capacity.text = "%d / %d" % [int(stock), int(sm)]
	else:
		# 没搜完的楼：条走的是"搜寻进度"，数字只报已经搜出来的那部分
		bld_bar.value = clamp(sp * 100.0, 0.0, 100.0)
		var revealed: int = int(floor(sm * sp))
		bld_capacity.text = "%d / %d" % [revealed, int(sm)]
		bld_bar.tooltip_text = "搜寻进度 %d%%" % int(sp * 100.0)
	var crew: Array = _bld_crew(focus_bld)
	if crew.is_empty():
		bld_prof_lbl.text = "在岗：无 · 点「派驻」派无业游民"
		bld_prof_members.text = ""
	else:
		var pw: float = _bld_work_power(focus_bld)
		bld_prof_lbl.text = "在岗 %d 人 · 劳动等效 %.1f 人（职业对口 +35%%）" % [crew.size(), pw]
		bld_prof_members.text = _crew_need_text(crew)

	for c in bld_grid.get_children():
		c.queue_free()
	var loot: Dictionary = focus_bld.get("loot", {})
	var total_w := 0.0
	for k in loot:
		total_w += float(loot[k])
	var name_map := {"food": "食物", "wood": "木料", "scrap": "废料", "ammo": "弹药", "med": "药品", "tech": "研究"}
	var color_map := {"food": RES_COLORS[3], "wood": RES_COLORS[2], "scrap": RES_COLORS[1], "ammo": RES_COLORS[4], "med": RES_COLORS[6], "tech": RES_COLORS[7]}
	var taken_d: Dictionary = focus_bld.get("taken", {})
	for k in LOOT_KEYS:
		if not loot.has(k):
			continue
		var share: float = float(loot[k]) / max(1.0, total_w)
		# 只显示"已经搜出来、还留在楼里"的量；没搜到的先不告诉你是什么
		var found: int = int(round(sm * share * sp))
		var amount: int = max(0, found - int(taken_d.get(k, 0)))
		var undiscovered: bool = not built_role and sp < 1.0 and found <= 0
		var slot := PanelContainer.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.12, 0.15, 0.17, 0.95) if not undiscovered else Color(0.1, 0.11, 0.12, 0.9)
		ssb.border_color = (Color(0.3, 0.5, 0.45, 0.7) if not undiscovered else Color(0.26, 0.28, 0.29, 0.75))
		ssb.set_border_width_all(1)
		ssb.set_corner_radius_all(4)
		ssb.content_margin_left = 5
		ssb.content_margin_right = 5
		ssb.content_margin_top = 4
		ssb.content_margin_bottom = 4
		slot.add_theme_stylebox_override("panel", ssb)
		var shbox := HBoxContainer.new()
		shbox.add_theme_constant_override("separation", 3)
		var stype := Label.new()
		stype.text = str(name_map[k]) if not undiscovered else "？"
		stype.add_theme_font_size_override("font_size", 14)
		stype.add_theme_color_override("font_color", color_map[k] if not undiscovered else Color(0.45, 0.47, 0.46))
		shbox.add_child(stype)
		if undiscovered:
			# 没搜到的东西不报名字也不报数，就一个灰问号占位（不要出现「？ ？」两个）
			slot.add_child(shbox)
			bld_grid.add_child(slot)
			continue
		var slbl := Label.new()
		slbl.text = str(amount)
		slbl.add_theme_font_size_override("font_size", 14)
		slbl.add_theme_color_override("font_color", Color(0.9, 0.92, 0.9))
		shbox.add_child(slbl)
		slot.add_child(shbox)
		bld_grid.add_child(slot)

	var area: float = float(focus_bld.get("rad", 5.0)) * 2.0
	bld_addr.text = "📍 街区建筑 · 坐标(%d, %d)" % [int(focus_bld["pos"].x), int(focus_bld["pos"].z)]
	bld_dims.text = "高度 %d M / 表面 %d M²" % [int(float(focus_bld["h"])), int(area * float(focus_bld["h"]))]

	bld_workers.text = str(focus_bld["workers"])

	if is_instance_valid(bld_btn_demo):
		bld_btn_demo.text = "取消拆除" if demo > 0.0 else "拆除这栋楼"
		bld_btn_demo.disabled = role == "hq"

	for i in range(3):
		var b: Button = bld_prio[i]
		b.modulate = Color(1, 1, 1) if int(focus_bld["prio"]) == i else Color(0.6, 0.64, 0.62)

func _update_tasks() -> void :
	if task_labels.is_empty():
		return
	var emptied := 0
	for b in buildings:
		if float(b["stock"]) <= 0.0:
			emptied += 1
	tasks[0]["done"] = day >= 3
	tasks[1]["done"] = towers.size() >= 2
	tasks[2]["done"] = survivors.size() >= 6
	tasks[3]["done"] = emptied >= 4
	tasks[4]["done"] = day >= 7
	for i in range(task_labels.size()):
		var l: Label = task_labels[i]
		var done: bool = tasks[i]["done"]
		var was_done: bool = bool(l.get_meta("done", false))
		l.text = ("✓ " if done else "□ ") + str(tasks[i]["t"])
		l.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6) if done else Color(0.86, 0.88, 0.84))
		if done and not was_done:
			l.set_meta("done", true)
			l.modulate = Color(0.7, 1.0, 0.75)
			_pulse_node(l, 1.1, 0.45)
			var twl := create_tween()
			twl.tween_property(l, "modulate", Color(1, 1, 1), 0.9)
		elif not done:
			l.set_meta("done", false)


func _rot_hold_button(text: String, dir: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(68, 64)
	b.add_theme_font_size_override("font_size", 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.085, 0.085, 0.88)
	sb.border_color = Color(0.68, 0.58, 0.34, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = Color(0.16, 0.25, 0.2, 0.95)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_color_override("font_color", Color(0.9, 0.95, 0.92))
	b.button_down.connect( func(): cam_rot_dir = dir)
	b.button_up.connect( func(): if cam_rot_dir == dir: cam_rot_dir = 0.0)
	return b

func _make_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(190, 58)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.085, 0.085, 0.88)
	sb.border_color = Color(0.68, 0.58, 0.34, 0.6)
	sb.set_border_width_all(1)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = Color(0.20, 0.18, 0.11, 0.95)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_color_override("font_color", Color(0.9, 0.95, 0.92))
	b.pressed.connect(cb)
	_btn_press_fx(b)
	return b

var rain_rect: ColorRect
var rain_mat: ShaderMaterial
var weather := "clear"
var rain_amt := 0.0
var weather_cd := 0.0
var camp_lights: Array = []
var danger_glow: ColorRect
var phase_fade: ColorRect


func _ensure_overlays() -> void:
	if danger_glow == null or not is_instance_valid(danger_glow):
		danger_glow = ColorRect.new()
		danger_glow.color = Color(0.75, 0.08, 0.06, 0.0)
		danger_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		danger_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_root.add_child(danger_glow)
	if rain_rect == null or not is_instance_valid(rain_rect):
		rain_rect = ColorRect.new()
		rain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rain_mat = ShaderMaterial.new()
		rain_mat.shader = load("res://shaders/rain_overlay.gdshader")
		rain_mat.set_shader_parameter("intensity", 0.0)
		rain_rect.material = rain_mat
		ui_root.add_child(rain_rect)
	if phase_fade == null or not is_instance_valid(phase_fade):
		phase_fade = ColorRect.new()
		phase_fade.color = Color(0, 0, 0, 0.0)
		phase_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phase_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ui_root.add_child(phase_fade)


func _flash_screen(col: Color, a0: float, dur: float) -> void:
	_ensure_overlays()
	var tmp := ColorRect.new()
	tmp.color = Color(col.r, col.g, col.b, a0)
	tmp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tmp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(tmp)
	var tw := create_tween()
	tw.tween_property(tmp, "color:a", 0.0, dur).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(tmp):
			tmp.queue_free()
	)


func _danger_tick() -> void:
	# 丧尸逼近营地时屏幕边缘泛红并随距离加剧——夜里能"感觉到"尸潮在靠近
	_ensure_overlays()
	if danger_glow == null:
		return
	var best := 9999.0
	for z in zombies:
		if not is_instance_valid(z):
			continue
		var d: float = Vector2(z.position.x - camp_pos.x, z.position.z - camp_pos.z).length()
		best = min(best, d)
	var target := 0.0
	if best < 60.0:
		target = clampf((60.0 - best) / 60.0, 0.0, 1.0) * 0.11
		if best < 22.0:
			target *= 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.006)
	var c: Color = danger_glow.color
	c.a = lerpf(c.a, target, 0.12)
	danger_glow.color = c


func _update_ui() -> void :
	_danger_tick()
	_update_markers()
	_update_edge_markers()
	if squad_list_panel != null and squad_list_panel.visible:
		_refresh_squad_list()
	if build_palette != null and build_palette.visible:
		_refresh_palette()
	var res_values := [survivors.size(), scrap, wood, food, ammo, fuel, med, int(tech)]
	if _res_prev.size() != res_values.size():
		_res_prev = res_values.duplicate()
	for ri in range(res_value_labels.size()):
		var lb: Label = res_value_labels[ri]
		var nv: int = int(res_values[ri])
		if ri < _res_prev.size() and nv != int(_res_prev[ri]):
			var up: bool = nv > int(_res_prev[ri])
			lb.modulate = Color(0.62, 1.0, 0.7) if up else Color(1.0, 0.52, 0.48)
			_pulse_node(lb, 1.3, 0.3)
			var tw0 := create_tween()
			tw0.tween_property(lb, "modulate", Color(1, 1, 1), 0.5)
		lb.text = str(nv)
	if _res_prev.size() == res_values.size():
		_res_prev = res_values.duplicate()
	var state := "白天" if phase == "day" else "夜晚"
	var rem: int = int(max(0.0, phase_t))
	lbl_clock.text = "%s季 · 第 %d 天 · %s · %02d:%02d" % [str(SEASON_NAMES[season]), day, state, rem / 60, rem % 60]
	lbl_hp.text = "总部完好度 %d / %d" % [int(camp_hp), int(camp_max)]
	if is_instance_valid(lbl_people):
		var labor: int = survivors.size() - _count_idle()
		var need_hi: int = 0
		for u in survivors:
			if is_instance_valid(u) and float(u.get_meta("hunger", 0.0)) >= 75.0:
				need_hi += 1
		lbl_people.text = "人员 %d · 空闲 %d · 在岗 %d · 挨饿 %d" % [survivors.size(), _count_idle(), labor, need_hi]
		lbl_people.add_theme_color_override("font_color", Color(1.0, 0.66, 0.48) if need_hi > 0 else Color(0.68, 0.88, 0.76))
	if is_instance_valid(lbl_sectors) and fog_known.size() > 0:
		var seen := 0
		for i in range(fog_known.size()):
			if bool(fog_known[i]):
				seen += 1
		lbl_sectors.text = "已探明 %d%% · 队伍走过的地方雾会散" % int(round(100.0 * float(seen) / float(fog_known.size())))
	if is_instance_valid(raid_lbl):
		var nz: int = zombies.size()
		if nz >= 12:
			raid_lbl.visible = true
			var pu: float = 0.42 + 0.58 * abs(sin(float(Time.get_ticks_msec()) * 0.0031))
			raid_lbl.modulate = Color(1.0, 0.32, 0.28, clampf(pu, 0.0, 1.0))
			raid_lbl.text = "⚠ 感染潮   %d" % nz
		else:
			raid_lbl.visible = false
	if is_instance_valid(lbl_temp):
		lbl_temp.text = _temp_text()

	if not selected_vehicle.is_empty():
		lbl_phase.text = "车辆已选中 · 点地面开车 · 点其他标识切换"
		if lbl_sel_info != null:
			lbl_sel_info.text = "车辆模式"
	elif selected_units.is_empty():
		lbl_phase.text = "未选人 · 点队伍标识或点幸存者"
		if lbl_sel_info != null:
			lbl_sel_info.text = "未选人"
	else:
		var hp_sum := 0.0
		for u in selected_units:
			if is_instance_valid(u):
				hp_sum += float(u.get_meta("hp", UNIT_HP))
		var sqx := _unit_squad(selected_units[0]) if is_instance_valid(selected_units[0]) else 0
		var info := "%s队 · %d 人 · %s · 状态 %d%%" % [SQUAD_LETTERS[sqx], selected_units.size(), _squad_state_text(sqx), int(100.0 * hp_sum / max(1.0, UNIT_HP * selected_units.size()))]
		lbl_phase.text = info
		if lbl_sel_info != null:
			lbl_sel_info.text = info

var _toast_tw: Tween
var _res_prev: Array = []
var _last_speed := 1.0


func _panel_show(c: Control) -> void:
	# 面板统一"弹进来"：0.93 → 1.0 缩放 + 淡入，避免一开一关像切图
	if c == null or not is_instance_valid(c):
		return
	var was: bool = c.visible
	c.visible = true
	c.pivot_offset = c.size * 0.5
	if was:
		return
	c.modulate.a = 0.0
	c.scale = Vector2(0.93, 0.93)
	_play_ui(SFX_OPEN, -17.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(c, "modulate:a", 1.0, 0.13)
	tw.tween_property(c, "scale", Vector2.ONE, 0.18)


func _pulse_node(c: Control, big := 1.2, dur := 0.24) -> void:
	if c == null or not is_instance_valid(c):
		return
	c.pivot_offset = c.size * 0.5
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(big, big), dur * 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, dur * 0.65).set_ease(Tween.EASE_IN_OUT)


func _btn_press_fx(b: Button) -> void:
	# 全局按钮按压反馈：按下缩一点、回弹，手机上"点到了"的手感
	if b == null:
		return
	b.button_down.connect(func():
		if not is_instance_valid(b):
			return
		_play_ui(SFX_UI, -19.0)
		b.pivot_offset = b.size * 0.5
		var t1 := create_tween()
		t1.tween_property(b, "scale", Vector2(0.95, 0.95), 0.055)
	)
	b.button_up.connect(func():
		if not is_instance_valid(b):
			return
		var t2 := create_tween()
		t2.tween_property(b, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func _play_ui(path: String, vol := -16.0) -> void:
	for p in ui_players:
		if p is AudioStreamPlayer and not (p as AudioStreamPlayer).playing:
			(p as AudioStreamPlayer).stream = load(path)
			(p as AudioStreamPlayer).volume_db = vol + sfx_vol_db
			(p as AudioStreamPlayer).play()
			return


func _radio(msg: String) -> void:
	# 无线电：底噪 + 打字机文本，是本作"末日广播"的味道
	_ensure_radio_box()
	radio_queue.append(msg)
	if radio_t <= 0.0:
		_radio_next()
	_play_ui(SFX_RADIO, -12.0)


func _radio_next() -> void:
	if radio_queue.is_empty():
		radio_box.visible = false
		return
	var msg: String = str(radio_queue.pop_front())
	radio_lbl.text = msg
	radio_box.visible = true
	radio_t = 3.4 + float(msg.length()) * 0.045
	if radio_tw != null and radio_tw.is_valid():
		radio_tw.kill()
	radio_tw = create_tween()
	radio_tw.set_parallel(true)
	radio_lbl.visible_ratio = 0.0
	radio_tw.tween_property(radio_lbl, "visible_ratio", 1.0, minf(2.4, 0.4 + float(msg.length()) * 0.028))
	radio_box.modulate.a = 0.0
	radio_tw.tween_property(radio_box, "modulate:a", 1.0, 0.2)


func _camp_lights_on(on: bool) -> void:
	for l in camp_lights:
		if is_instance_valid(l):
			l.queue_free()
	camp_lights.clear()
	if not on:
		return
	for off in [Vector2(3.5, 2.0), Vector2(-3.0, -2.5)]:
		var om := OmniLight3D.new()
		om.light_color = Color(1.0, 0.72, 0.42)
		om.light_energy = 1.6
		om.omni_range = 16.0
		om.omni_attenuation = 1.4
		om.shadow_enabled = false
		om.position = Vector3(camp_pos.x + off.x, 3.2, camp_pos.z + off.y)
		world_root.add_child(om)
		camp_lights.append(om)


func _weather_set(kind: String) -> void:
	weather = kind
	var want := 1.0 if kind == "rain" else 0.0
	if rain_mat != null:
		rain_mat.set_shader_parameter("intensity", want * 0.85)
	if kind == "rain":
		_radio("【天气】开始下雨了。雨声会盖住脚步，但也会让视线变差。")
	else:
		_radio("【天气】雨停了。空气里都是湿土的味道。")
	if amb_player != null:
		var tw := create_tween()
		tw.tween_property(amb_player, "volume_db", (-18.0 if kind == "rain" else -27.0), 2.0)


func _weather_tick(delta: float) -> void:
	_ensure_overlays()
	if weather_cd > 0.0:
		weather_cd -= delta
	if rain_mat != null:
		var cur: float = float(rain_mat.get_shader_parameter("intensity"))
		var want2: float = 0.85 if weather == "rain" else 0.0
		rain_mat.set_shader_parameter("intensity", lerpf(cur, want2, 0.02))
	if weather == "rain" and rng.randf() < delta * 0.06:
		_flash_screen(Color(0.82, 0.86, 1.0), 0.16, 0.5)



func _ensure_radio_box() -> void:
	if radio_box != null and is_instance_valid(radio_box):
		return
	radio_box = PanelContainer.new()
	radio_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	radio_box.offset_left = 18
	radio_box.offset_top = -232
	radio_box.offset_right = 620
	radio_box.offset_bottom = -178
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.055, 0.045, 0.82)
	sb.border_color = Color(0.78, 0.62, 0.3, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	radio_box.add_theme_stylebox_override("panel", sb)
	radio_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radio_lbl = Label.new()
	radio_lbl.add_theme_font_size_override("font_size", 16)
	radio_lbl.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	radio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	radio_box.add_child(radio_lbl)
	ui_root.add_child(radio_box)
	radio_box.visible = false


func _toast(msg: String) -> void :
	lbl_tip.text = msg
	toast_t = 3.2
	lbl_tip.modulate = Color(1, 1, 1, 1)
	lbl_tip.pivot_offset = lbl_tip.size * 0.5
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_tw.kill()
	lbl_tip.scale = Vector2(0.95, 0.95)
	_toast_tw = create_tween()
	_toast_tw.tween_property(lbl_tip, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)




func _setup_audio() -> void :
	bgm = AudioStreamPlayer.new()
	bgm.volume_db = -14.0 + bgm_vol_db
	bgm.stream = load(BGM_DAY)
	add_child(bgm)
	bgm.finished.connect(_loop_bgm)
	bgm.play()
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		sfx.append(p)
	for i in 4:
		var up := AudioStreamPlayer.new()
		up.volume_db = -16.0
		add_child(up)
		ui_players.append(up)
	amb_player = AudioStreamPlayer.new()
	var ws: AudioStreamWAV = load(AMB_WIND) as AudioStreamWAV
	if ws != null:
		ws.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ws.loop_begin = 0
		ws.loop_end = int(ws.get_length() * float(ws.mix_rate))
	amb_player.stream = ws
	amb_player.volume_db = -25.0
	amb_player.autoplay = false
	add_child(amb_player)
	amb_player.play()

func _loop_bgm() -> void :
	bgm.play()

func _play_sfx(path: String, vol := -7.0) -> void :
	for p in sfx:
		if not p.playing:
			p.stream = load(path)
			p.volume_db = vol + sfx_vol_db
			p.play()
			return

func _switch_bgm(path: String) -> void :
	if bgm.stream != null and bgm.stream.resource_path == path:
		return
	bgm.stream = load(path)
	bgm.play()




var save_thread: Thread = null
var lan_ally_restored := false
var lan_ally_returning := false
var lan_hud_ms := 0

func _write_save_file(path: String, txt: String) -> void:
	var f2 := FileAccess.open(path, FileAccess.WRITE)
	if f2 == null:
		return
	f2.store_string(txt)
	f2.close()

func _save_game(bg: bool = false) -> void :
	if active_save_path == "":
		return
	if day > best_day:
		best_day = day
		_record_save()

	for u in survivors:
		if is_instance_valid(u):
			var ck: String = str(u.get_meta("carry_kind", ""))
			var cn: int = int(u.get_meta("carry_n", 0))
			if ck != "" and cn > 0:
				_deposit(ck, cn)
			u.set_meta("carry_kind", "")
			u.set_meta("carry_n", 0)
			u.set_meta("loot_acc", 0.0)
	for v in vehicles:
		var cg: Dictionary = v["cargo"]
		for k in cg:
			_deposit(str(k), int(cg[k]))
		v["cargo"] = {}
		v["cargo_n"] = 0
	var tw: Array = []
	var st_list: Array = []
	for st in structures:
		if str(st["type"]) == "tower_ruin":
			continue
		st_list.append([str(st["type"]), st["node"].position.x, st["node"].position.z, st["node"].rotation.y])
	for t in towers:
		# 只存坐标会把"守卫人数 + 选的枪 + 血量"全丢掉，读档后塔没人直接不开火（v8.36 的坑）
		tw.append([t["node"].position.x, t["node"].position.z, int(t.get("crew", 0)), _tower_wkey(t), float(t.get("hp", 5000.0))])

	var unit_list: Array = []
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var ub: Dictionary = u.get_meta("bld", {})
		var bld_xz: Array = []
		if not ub.is_empty():
			bld_xz = [ub["pos"].x, ub["pos"].z]
		unit_list.append([
			int(u.get_meta("squad", -1)), 
			str(u.get_meta("job", "idle")), 
			u.position.x, 
			u.position.z, 
			bool(u.get_meta("inside", false)), 
			bld_xz, 
			str(u.get_meta("prof", "scav")),
			float(u.get_meta("hunger", 20.0)),
			float(u.get_meta("energy", 80.0)),
		])

	var veh_list: Array = []
	for v in vehicles:
		var vn: Node3D = v["node"]
		if is_instance_valid(vn):
			veh_list.append([vn.position.x, vn.position.z, float(v["hp"]), float(v["fuel"]), str(v.get("type", "pickup"))])

	var dog_list: Array = []
	for dg in dogs:
		var dn2: Node3D = dg["node"]
		if is_instance_valid(dn2):
			dog_list.append([dn2.position.x, dn2.position.z, float(dg["hp"])])

	var bld_list: Array = []
	for bb in buildings:
		bld_list.append([
			bb["pos"].x, bb["pos"].z, 
			float(bb.get("stock", 0.0)), 
			str(bb.get("role", "")), 
			float(bb.get("demo", 0.0)), 
			int(bb.get("prio", 1)), 
			str(bb.get("kind", "scrap")), 
			float(bb.get("cd", 0.0)), 
			float(bb.get("search", 0.0)), 
		])
	var d := {
		"city": current_city_file, 
		"seed": map_seed, 
		"name": map_name, 
		"lat": map_lat, 
		"lon": map_lon, 
		"msize": map_size_m, 
		"sec": {"o": sec_open.duplicate(), "k": sec_kill.duplicate()}, 
		"fog": fog_known.duplicate(), 
		"mjson": current_map_json, 
		"wid": active_world_id, 
		"day": day, 
		"scrap": scrap, 
		"food": food, 
		"ammo": ammo, 
		"med": med, 
		"wood": wood, 
		"fuel": fuel, 
		"tech": tech, 
		"hp": camp_hp, 
		"hqx": camp_pos.x, 
		"hqz": camp_pos.z, 
		"survivors": survivors.size(), 
		"units": unit_list, 
		"vehicles": veh_list, 
		"dogs": dog_list, 
		"towers": tw, 
		"structures": st_list, 
		"blds": bld_list, 
		"ally": {"nm": lan_ally_name, "off": lan_ally_offline, "s": lan_ally_structs, "c": lan_ally_camp}, 
		"lastplay": Time.get_unix_time_from_system(), 
	}
	if lan_role == 2:
		active_save_path = "user://lan_save_client.json"
	elif lan_role == 1:
		active_save_path = "user://lan_save.json"
	var txt := JSON.stringify(d)
	if bg:
		# 联机自动存档走后台线程：原来在主线程 stringify 一个几 MB 的字典，手机上一卡就是好几秒，
		# 系统直接判定"应用无响应"把游戏杀掉 —— 这就是联机玩一会儿闪退的真凶。
		if save_thread != null:
			if save_thread.is_started():
				return
			save_thread.wait_to_finish()
			save_thread = null
		var pth := active_save_path
		save_thread = Thread.new()
		save_thread.start(_write_save_file.bind(pth, txt))
		return
	_flush_save_thread()
	var f := FileAccess.open(active_save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(txt)
	f.close()

func _load_game() -> bool:
	if not FileAccess.file_exists(active_save_path):
		return false
	var f := FileAccess.open(active_save_path, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	day = int(data.get("day", 1))
	season = _season_of_day(day)
	_apply_season()
	map_seed = int(data.get("seed", 0))
	map_name = str(data.get("name", "新世界"))
	active_world_id = str(data.get("wid", ""))
	scrap = int(data.get("scrap", 70))
	food = int(data.get("food", 40))
	ammo = int(data.get("ammo", 40))
	med = int(data.get("med", 6))
	wood = int(data.get("wood", 40))
	fuel = int(data.get("fuel", 40))
	tech = float(data.get("tech", 0.0))
	camp_hp = float(data.get("hp", 100.0))
	camp_pos = Vector3(float(data.get("hqx", 0.0)), 0.0, float(data.get("hqz", 0.0)))
	hq_bld = {}
	for hb in buildings:
		if Vector2(hb["pos"].x - camp_pos.x, hb["pos"].z - camp_pos.z).length() < 2.0:
			hq_bld = hb
			hb["role"] = "hq"
			hb["node"].set_meta("role", "hq")
			_mark_role(hb)

	var bmap := {}
	for bb in buildings:
		bmap["%d_%d" % [int(round(bb["pos"].x)), int(round(bb["pos"].z))]] = bb
	for rec in data.get("blds", []):
		var k2 := "%d_%d" % [int(round(float(rec[0]))), int(round(float(rec[1])))]
		if not bmap.has(k2):
			continue
		var tb2: Dictionary = bmap[k2]
		tb2["stock"] = float(rec[2])
		tb2["role"] = str(rec[3])
		tb2["demo"] = float(rec[4])
		tb2["prio"] = int(rec[5])
		tb2["kind"] = str(rec[6])
		tb2["cd"] = float(rec[7])
		# 旧存档没有第 9 项：按"已搜完"处理，别让老档一进去全成了没搜过的楼
		tb2["search"] = float(rec[8]) if rec.size() > 8 else 1.0
		if str(rec[3]) != "":
			_mark_role(tb2)

	var saved_units: Array = data.get("units", [])
	var n_surv: int = max(0, int(data.get("survivors", 6)))
	if saved_units.size() != n_surv:

		for i in range(n_surv):
			var a2: float = TAU * float(i) / max(1.0, n_surv)
			_spawn_unit(camp_pos + Vector3(cos(a2) * 8.5, 0, sin(a2) * 8.5), false)
	else:
		for rec in saved_units:
			var upos := Vector3(float(rec[2]), 0.0, float(rec[3]))
			var u: Node3D = _spawn_unit(upos, true)
			var sqi: int = int(rec[0])
			var job: String = str(rec[1])
			if rec.size() >= 9:
				u.set_meta("prof", str(rec[6]))
				u.set_meta("hunger", float(rec[7]))
				u.set_meta("energy", float(rec[8]))
			u.set_meta("job", job)
			u.set_meta("squad", sqi)
			u.set_meta("home", camp_pos)
			if sqi >= 0 and sqi < squads.size():
				squads[sqi].append(u)

			var bld_rec: Array = rec[5]
			if not bld_rec.is_empty():

				var bestb: Dictionary = {}
				var bdist := 2.0
				for bb in buildings:
					var dd0: float = Vector2(bb["pos"].x - float(bld_rec[0]), bb["pos"].z - float(bld_rec[1])).length()
					if dd0 < bdist:
						bdist = dd0
						bestb = bb
				if not bestb.is_empty():
					u.set_meta("bld", bestb)
			if bool(rec[4]):
				_set_inside(u, true)
				u.set_meta("state", "work")
				u.set_meta("counted", false)
			else:
				u.set_meta("state", "idle")
	for p in data.get("towers", []):
		_build_tower_at(float(p[0]), float(p[1]))
		_site_force_complete(towers.back())
		_mark_type_icon(towers.back()["node"], "tower")
		if p.size() >= 3:
			var td: Dictionary = towers.back()
			td["crew"] = int(p[2])
			if p.size() >= 4 and str(p[3]) != "":
				td["wkey"] = str(p[3])
			if p.size() >= 5:
				td["hp"] = float(p[4])
	for st in data.get("structures", []):
		var rotv: float = float(st[3]) if st.size() >= 4 else 0.0
		_make_structure(str(st[0]), float(st[1]), float(st[2]), rotv)
		_site_force_complete(structures.back())
		var sk: String = str(st[0])
		if not _is_wall_like(sk):
			_mark_type_icon(structures.back()["node"], sk)

	for oldv in vehicles:
		_detach_free(oldv.get("node"))
	vehicles.clear()
	for vr in data.get("vehicles", []):
		var vtype2: String = str(vr[4]) if vr.size() >= 5 else "pickup"
		_spawn_vehicle(Vector3(float(vr[0]), 0.0, float(vr[1])), vtype2)
		var vback: Dictionary = vehicles.back()
		vback["hp"] = float(vr[2])
		vback["fuel"] = float(vr[3])

	for dr in data.get("dogs", []):
		_train_dog_at(Vector3(float(dr[0]), 0.0, float(dr[1])))
		var dback: Dictionary = dogs.back()
		dback["hp"] = float(dr[2])
	var secd: Dictionary = data.get("sec", {})
	if not secd.is_empty():
		var so: Array = secd.get("o", [])
		var sk: Array = secd.get("k", [])
		if so.size() == sec_open.size():
			for i in range(so.size()):
				sec_open[i] = bool(so[i])
				sec_kill[i] = int(sk[i]) if sk.size() == so.size() else 0
			_build_sec_edges()
	var fogd: Array = data.get("fog", [])
	if fogd.size() == fog_known.size():
		for i in range(fogd.size()):
			fog_known[i] = bool(fogd[i])
		for i in range(fog_known.size()):
			if bool(fog_known[i]):
				var gx2: int = i % fog_n
				var gz2: int = int(i / fog_n)
				_fog_fill_cell(gx2, gz2)
	for b3 in buildings:
		b3["workers"] = _count_bld_workers(b3)
	# 队友离线状态：读档后先把"他的建筑/营地标识"补回图上（不参战，只是可见的归属标识）
	var al2: Dictionary = data.get("ally", {})
	if not al2.is_empty():
		lan_ally_name = str(al2.get("nm", ""))
		lan_ally_offline = bool(al2.get("off", false))
		lan_ally_structs = (al2.get("s", []) as Array).duplicate(true)
		lan_ally_camp = (al2.get("c", []) as Array).duplicate(true)
		if lan_ally_offline and lan_ally_structs.size() + lan_ally_camp.size() > 0:
			remote = {"n": lan_ally_name if lan_ally_name != "" else "队友营地", "c": lan_ally_camp, "u": [], "s": lan_ally_structs}
			_lan_apply_remote()
	_toast("读取存档：第 %d 天，营地 %d" % [day, int(camp_hp)])
	return true

func _clear_save() -> void :
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("deadblock_save.json"):
		dir.remove("deadblock_save.json")

func _victory() -> void :
	has_won = true
	phase = "over"
	_clear_save()
	over_panel.visible = true
	var t: Label = over_panel.get_node("OverText")
	t.text = "疫苗研制成功\n无感染区守住了 · 第 %d 天" % day
	_play_sfx(SFX_BUILD, 0.0)

func _restart() -> void :
	_clear_save()
	get_tree().reload_current_scene()




func _daylight_factor() -> float:
	if phase == "day":
		return clamp(phase_t / TRANSITION, 0.0, 1.0)
	if phase == "night":
		return clamp(1.0 - phase_t / TRANSITION, 0.0, 1.0)
	return 1.0

var _day_sig := -999.0

func _apply_daylight() -> void :
	var f: float = _daylight_factor()
	# 白天/黑夜稳定时 f 基本不动，没必要每帧把太阳/环境光/雾/调色几十个属性重写一遍
	var sig: float = f * 1000.0 + (1.0 if cam_dist < 46.0 else 0.0) + float(quality_level) * 5.0
	if absf(sig - _day_sig) < 0.02 and env != null and sun != null:
		if OS.has_environment("OFFSHADOW") or OS.has_environment("NOSUNSHADOW"):
			sun.shadow_enabled = false
			moon.shadow_enabled = false
		return
	_day_sig = sig
	var maxq: bool = quality_level >= 2
	sun.shadow_opacity = lerp(0.34, 0.46, f) if maxq else lerp(0.24, 0.40, f)
	if OS.has_environment("OFFSHADOW"):
		sun.shadow_enabled = false
	sun.light_color = NIGHT_SUN.lerp(DAY_SUN, f)
	sun.light_energy = lerp(0.5, 1.55, f)
	env.ambient_light_color = NIGHT_AMB.lerp(DAY_AMB, f)
	# 白天环境光压低：原来 1.95 把影子全糊平了，画面像灰纸片；压到 1.05 才有投影和体积
	env.ambient_light_energy = lerp(1.25, 1.30, f)
	env.fog_aerial_perspective = lerp(0.25, 0.5, f)
	env.ambient_light_sky_contribution = lerp(0.08, 0.45, f)
	moon.light_energy = lerp(3.4, 0.0, f)
	var night_now := f < 0.5
	var shadow_ok: bool = true
	if _is_mobile_fx():

		shadow_ok = (cam_dist < 46.0 or maxq) and f > 0.35
	if maxq:
		# 最高画质：压低环境光、抬太阳，让投影和体积感出来（原来环境光 0.95 把画面糊成灰纸片）
		sun.light_energy = lerp(1.15, 2.05, f)
		env.ambient_light_energy = lerp(0.88, 0.76, f)
		sun.shadow_opacity = lerp(0.4, 0.62, f)
		sun.directional_shadow_max_distance = clampf(cam_dist * 2.6, 160.0, 520.0)
	sun.shadow_enabled = ( not night_now) and shadow_ok
	moon.shadow_enabled = night_now and shadow_ok

	env.adjustment_brightness = lerp(0.95, 1.0, f)
	env.adjustment_contrast = lerp(1.22, 1.12, f)
	env.adjustment_saturation = lerp(0.9, 1.1, f) if maxq else lerp(0.9, 1.06, f)
	if maxq:
		env.adjustment_contrast = lerp(1.24, 1.32, f)
		env.adjustment_saturation = lerp(0.96, 1.12, f)
		env.glow_intensity = lerp(0.42, 0.6, f)
		env.ssao_intensity = 1.45
	if vig_mat != null:
		vig_mat.set_shader_parameter("strength", lerp(0.15, 0.0, f))
	env.fog_light_color = NIGHT_FOG.lerp(DAY_FOG, f)
	sun.rotation_degrees.x = lerp(-14.0, -34.0 if maxq else -40.0, f)

	sky_mat.sky_top_color = NIGHT_SKY_TOP.lerp(DAY_SKY_TOP, f)
	sky_mat.sky_horizon_color = NIGHT_SKY_HOR.lerp(DAY_SKY_HOR, f)

	env.volumetric_fog_ambient_inject = lerp(0.28, 0.4, f)
	if OS.has_environment("OFFSHADOW") or OS.has_environment("NOSUNSHADOW"):
		sun.shadow_enabled = false
		moon.shadow_enabled = false

func _set_phase(p: String) -> void :
	phase = p
	_flash_screen(Color(0, 0, 0), 0.42, 0.85)
	if p == "day":
		for u in survivors:
			if is_instance_valid(u):
				var tl: Node = u.get_node_or_null("Torch")
				if tl != null:
					tl.queue_free()
		phase_t = DAY_TIME
		sun.light_color = DAY_SUN
		sun.light_energy = 1.35
		env.ambient_light_color = DAY_AMB
		env.ambient_light_energy = 0.95
		env.ambient_light_sky_contribution = 0.75
		moon.light_energy = 0.0
		sun.shadow_enabled = not OS.has_environment("OFFSHADOW")
		moon.shadow_enabled = false
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.06
		if vig_mat != null:
			vig_mat.set_shader_parameter("strength", 0.0)
		sky_mat.sky_top_color = DAY_SKY_TOP
		sky_mat.sky_horizon_color = DAY_SKY_HOR
		_switch_bgm(BGM_DAY)
		_camp_lights_on(false)
		if amb_player != null:
			var twa := create_tween()
			twa.tween_property(amb_player, "volume_db", -27.0, 1.6)
	elif p == "night":
		phase_t = NIGHT_TIME
		for u in survivors:
			if not is_instance_valid(u):
				continue
			var b: Dictionary = u.get_meta("bld", {})
			if bool(u.get_meta("inside", false)):
				u.set_meta("state", "guard")
				var sq := _unit_squad(u)
				squad_order[sq] = "夜守楼内"
			elif str(u.get_meta("state", "")) == "work" or str(u.get_meta("state", "")) == "goto":
				_set_inside(u, false)
				u.set_meta("counted", false)
				u.set_meta("bld", {})
				u.set_meta("state", "return")
				u.set_meta("dest", u.get_meta("home", camp_pos))
				if not b.is_empty():
					b["workers"] = _count_bld_workers(b)
		sun.light_color = NIGHT_SUN
		sun.light_energy = 0.6
		env.ambient_light_color = NIGHT_AMB
		env.ambient_light_energy = 1.45
		env.ambient_light_sky_contribution = 0.1
		env.fog_aerial_perspective = 0.25
		moon.light_energy = 3.4
		sun.shadow_enabled = false
		moon.shadow_enabled = true
		env.adjustment_brightness = 0.95
		env.adjustment_contrast = 1.22
		env.adjustment_saturation = 0.9
		if vig_mat != null:
			vig_mat.set_shader_parameter("strength", 0.30)
		sky_mat.sky_top_color = NIGHT_SKY_TOP
		sky_mat.sky_horizon_color = NIGHT_SKY_HOR
		_switch_bgm(BGM_NIGHT)
		_camp_lights_on(true)
		if amb_player != null:
			var twn := create_tween()
			twn.tween_property(amb_player, "volume_db", -19.0, 1.6)
		for u in survivors:
			if not is_instance_valid(u) or u.get_node_or_null("Torch") != null:
				continue
			var ol := OmniLight3D.new()
			ol.name = "Torch"
			ol.omni_range = 9.0
			ol.light_energy = 1.3
			ol.light_color = Color(1.0, 0.92, 0.75)
			ol.position = Vector3(0, 2.0, 0)
			u.add_child(ol)
		_start_wave()

func _is_wall_like(kind: String) -> bool:
	return kind == "wall" or kind == "wall_wire" or kind == "wall_metal" or kind == "wall_brick" or kind == "gate" or kind == "gate_fort"


func _wall_count_near(pos: Vector3, r: float) -> int :
	var n3 := 0
	for st in structures:
		if not _is_wall_like(str(st["type"])):
			continue
		var sn: Node3D = st["node"]
		if is_instance_valid(sn) and Vector2(sn.position.x - pos.x, sn.position.z - pos.z).length() < r:
			n3 += 1
	return n3


func _wall_near(pos: Vector3, r: float) -> Variant:
	for st in structures:
		if not _is_wall_like(str(st["type"])):
			continue
		var sn: Node3D = st["node"]
		if not is_instance_valid(sn):
			continue
		var flat := Vector2(sn.position.x - pos.x, sn.position.z - pos.z).length()
		if flat < r:
			return st
	return null

func _break_wall(st: Dictionary) -> void :
	var sn: Node3D = st["node"]
	if is_instance_valid(sn):
		_nav_unblock_circle(sn.position, 3.2)
		_damage_effect(sn.position)
		sn.queue_free()
	structures.erase(st)
	_toast("防线被啃穿了，丧尸冲进来了")
	_play_sfx("res://audio/build.wav", -14.0)

func _slide_walls(pos: Vector3, r: float) -> Vector3:
	# 两片墙夹得近的时候，逐片推会来回弹；改成把所有墙的推出量累加再作用
	var p := pos
	for _pass in range(3):
		var acc := Vector3.ZERO
		var hit := false
		for st in structures:
			if not _is_wall_like(str(st["type"])):
				continue
			var sn: Node3D = st["node"]
			if not is_instance_valid(sn):
				continue
			var rel := Vector3(p.x - sn.position.x, 0, p.z - sn.position.z)
			if absf(rel.x) > 7.0 or absf(rel.z) > 7.0:
				continue
			rel = rel.rotated(Vector3.UP, - sn.rotation.y)
			var cx := clampf(rel.x, -3.2, 3.2)
			var cz := clampf(rel.z, -0.45, 0.45)
			var dx := rel.x - cx
			var dz := rel.z - cz
			var dl := sqrt(dx * dx + dz * dz)
			if dl < r:
				if dl < 0.001:
					dz = 1.0
					dl = 1.0
				var push := (r - dl)
				var mv := Vector3(dx / dl * push, 0.0, dz / dl * push).rotated(Vector3.UP, sn.rotation.y)
				acc += mv
				hit = true
		if not hit:
			break
		p += acc
	return p


func _poly_push_out(p: Vector3, bp: Vector3, poly: Array, r: float) -> Vector3:
	# 大块不规则楼（车站、厂房、围合院落）以前按外接矩形推挤，
	# 会把矩形里本来能走的空地也算成墙——实机上就表现为"中间有条看不见的河/线"。
	# 这里按真实多边形边界把人推到墙外 r 米。
	var lx := p.x - bp.x
	var lz := p.z - bp.z
	var n := poly.size()
	var bd := 1e18
	var bqx := 0.0
	var bqz := 0.0
	for i in range(n):
		var a: Vector2 = poly[i]
		var c: Vector2 = poly[(i + 1) % n]
		var ex := c.x - a.x
		var ez := c.y - a.y
		var ll := ex * ex + ez * ez
		var t := 0.0
		if ll > 0.000001:
			t = clampf(((lx - a.x) * ex + (lz - a.y) * ez) / ll, 0.0, 1.0)
		var qx := a.x + ex * t
		var qz := a.y + ez * t
		var ddx := lx - qx
		var ddz := lz - qz
		var d2 := ddx * ddx + ddz * ddz
		if d2 < bd:
			bd = d2
			bqx = qx
			bqz = qz
	var dist := sqrt(bd)
	var inside := _point_in_polygon(Vector2(lx, lz), poly)
	if not inside and dist >= r:
		return p
	var nx := 0.0
	var nz := 0.0
	if dist > 0.0001:
		nx = (lx - bqx) / dist
		nz = (lz - bqz) / dist
	else:
		var a0: Vector2 = poly[0]
		var a1: Vector2 = poly[1 % n]
		var ex2 := a1.x - a0.x
		var ez2 := a1.y - a0.y
		var ln := sqrt(ex2 * ex2 + ez2 * ez2)
		if ln > 0.0001:
			nx = - ez2 / ln
			nz = ex2 / ln
	if inside:
		nx = - nx
		nz = - nz
	return Vector3(bp.x + bqx + nx * r, p.y, bp.z + bqz + nz * r)


var _av_cache := {}
var _av_frame := -1

func _avoid_buildings(p: Vector3) -> Vector3:
	# 同一帧里同一个人/同一辆车常被问好几次"这个点压楼了吗"（选目标、试步、真正移动各一次）。
	# 楼是静止的，位置按 0.5 米取整后可以直接复用上一次结果，省掉重复的空间查询。
	var frm: int = Engine.get_process_frames()
	if frm != _av_frame:
		_av_frame = frm
		_av_cache.clear()
	var key: Vector3i = Vector3i(int(round(p.x * 2.0)), 0, int(round(p.z * 2.0)))
	var hit_c: Variant = _av_cache.get(key, null)
	if hit_c != null:
		var vc: Vector3 = hit_c
		return Vector3(p.x + (vc.x - float(key.x) * 0.5), p.y, p.z + (vc.z - float(key.z) * 0.5))
	# 人可能同时压在两栋楼上（老城区楼挨楼很常见）。以前逐栋"往最浅的一侧推出"，
	# 两栋楼会互相把人推回来，结果每帧在 0.7 米内左右横跳、那个楼角永远过不去。
	# 现在把每栋楼的推出量按向量累加、迭代几次松弛，人被"合力"推出去，不会来回弹。
	for _pass in range(2):
		var _q0: int = _perf_begin()
		var near: Array = _bld_query(p, 0.6)
		_perf_end("z.avq", _q0)
		var _q1: int = _perf_begin()
		if near.is_empty() and _pass == 0:
			return p
		var acc := Vector3.ZERO
		var hits := 0
		for b in near:
			var bp: Vector3 = b["pos"]
			var rad: float = b["rad"]
			var fx3: float = float(b.get("fx", 0.0))
			var fz3: float = float(b.get("fz", 0.0))
			var poly3: Array = b.get("poly", [])
			# 先用外接圆做一次廉价否决：绝大多数"贴近但没压到"的楼到这里就被排除，
			# 不必进多边形逐边循环（不规则楼几十条边，一帧几十只丧尸乘上去就是十几毫秒）
			var pdx3: float = p.x - bp.x
			var pdz3: float = p.z - bp.z
			var pre3: float = rad + 0.5
			if absf(pdx3) > pre3 or absf(pdz3) > pre3:
				continue
			if pdx3 * pdx3 + pdz3 * pdz3 > (rad + 0.5) * (rad + 0.5):
				continue
			if poly3.size() >= 3 and _bld_irregular(b):
				var np3 := _poly_push_out(p, bp, poly3, 0.34)
				if np3.distance_to(p) > 0.0005:
					hits += 1
					acc.x += np3.x - p.x
					acc.z += np3.z - p.z
				continue
			if fx3 > 0.2 and fz3 > 0.2:
				var ex: float = minf(fx3 + 0.05, rad * 0.95) + 0.26
				var ez: float = minf(fz3 + 0.05, rad * 0.95) + 0.26
				var ddx: float = p.x - bp.x
				var ddz: float = p.z - bp.z
				if absf(ddx) < ex and absf(ddz) < ez:
					var ox: float = ex - absf(ddx)
					var oz: float = ez - absf(ddz)
					hits += 1
					if ox <= oz:
						acc.x += signf(ddx if ddx != 0.0 else 1.0) * ox
					else:
						acc.z += signf(ddz if ddz != 0.0 else 1.0) * oz
			else:
				var dx: float = p.x - bp.x
				var dz: float = p.z - bp.z
				var dl2: float = dx * dx + dz * dz
				var lift: float = rad + 0.30
				if dl2 < lift * lift:
					hits += 1
					if dl2 > 0.0000001:
						var dl: float = sqrt(dl2)
						acc.x += dx / dl * (lift - dl)
						acc.z += dz / dl * (lift - dl)
					else:
						acc.x += lift
		_perf_end("z.avp", _q1)
		if hits == 0:
			break
		p.x += acc.x
		p.z += acc.z
		if hits == 1:
			# 只压在一栋楼上：一次推出就完事，不用再查第二遍（每帧每只丧尸都要跑这个）
			break

	# 只有地图上真的有程序化河流时才挡水。OSM 图没有这条河，
	# 以前这里漏判了 river_on，等于在地图正中竖了一条 16 米宽的"看不见的河"，人永远过不去
	if river_on and not _on_bridge_at(Vector2(p.x, p.z)):
		var cxr := _river_cx(p.z)
		var half: float = _river_w(p.z) * 0.5 + 0.45
		var off: float = p.x - cxr
		if absf(off) < half:
			p.x = cxr + (half if off >= 0.0 else - half)
	_av_cache[key] = p
	return p


func _start_wave() -> void :
	var walkers := 4 + day * 4
	var runners := 0
	var brutes := 0
	if day >= 3:
		runners = int(round(walkers * 0.32))
		walkers -= runners
	if day >= 4:
		brutes = int(floor(day / 3.0))
	var total := walkers + runners + brutes
	_toast("夜袭！%d 只丧尸正在靠近" % total)
	_vibrate(60)
	_flash_screen(Color(0.65, 0.05, 0.05), 0.22, 1.1)
	_play_ui(SFX_ALARM, -8.0)
	_radio("【紧急广播】侦测到尸群向你的街区移动，共 %d 个单位。守住围墙。" % total)
	if is_instance_valid(lbl_clock):
		_pulse_node(lbl_clock, 1.22, 0.5)
	if _lan_is() and lan_role != 1:
		return
	var lz_base: Vector3 = camp_pos
	for i in range(total):
		var a := rng.randf() * TAU
		var r := rng.randf_range(64.0, 88.0)
		var p := Vector3(lz_base.x + cos(a) * r, 0, lz_base.z + sin(a) * r)
		if _lan_is() and lan_role == 1:
			var lz_rcp: Variant = remote.get("camp_pos", null)
			if lz_rcp != null and (i % 5) < 2:
				var lz_rc := Vector3(float(lz_rcp[0]), 0.0, float(lz_rcp[1]))
				var lz_mid := lz_base.lerp(lz_rc, 0.66)
				var lz_mr := rng.randf_range(6.0, 16.0)
				p = Vector3(lz_mid.x + cos(a) * lz_mr, 0, lz_mid.z + sin(a) * lz_mr)
		var kind := "walker"
		if i < brutes:
			kind = "brute"
		elif i < brutes + runners:
			kind = "runner"
		_spawn_zombie(p, kind)

func _set_injured(u: Node3D, v: bool) -> void :
	u.set_meta("injured", v)
	if u.has_meta("inj_mark"):
		var m: Variant = u.get_meta("inj_mark")
		if m is Node3D and is_instance_valid(m):
			(m as Node3D).visible = v


func _spawn_blood_stain(p: Vector3) -> void :
	var s := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	s.mesh = q
	s.rotation.x = -PI / 2.0
	s.position = Vector3(p.x, 0.035, p.z)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.028, 0.026, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.material_override = m
	world_root.add_child(s)
	blood_marks.append(s)
	while blood_marks.size() > 32:
		var old: Variant = blood_marks.pop_front()
		if old != null and is_instance_valid(old):
			(old as Node3D).queue_free()


func _init_sectors() -> void :
	sec_size_d = max(90.0, map_size_m / float(SEC_N))
	sec_open.clear()
	sec_kill.clear()
	var total: int = SEC_N * SEC_N
	for i in range(total):
		sec_open.append(i == total / 2)
		sec_kill.append(0)
	sec_ready = true
	_build_sec_edges()


func _sec_of(p: Vector3) -> int:
	var gx: int = clampi(int(floor((p.x + sec_size_d * 1.5) / sec_size_d)), 0, SEC_N - 1)
	var gz: int = clampi(int(floor((p.z + sec_size_d * 1.5) / sec_size_d)), 0, SEC_N - 1)
	return gz * SEC_N + gx


func _sec_locked(p: Vector3) -> bool:
	return false


func _sec_kill_add(p: Vector3) -> void :
	if not sec_ready or sec_open.size() < SEC_N * SEC_N:
		return
	var si: int = _sec_of(p)
	sec_kill[si] = int(sec_kill[si]) + 1
	if not bool(sec_open[si]) and int(sec_kill[si]) >= 8:
		_sec_unlock(si)


func _sec_unlock(si: int) -> void :
	if si < 0 or si >= sec_open.size() or bool(sec_open[si]):
		return
	sec_open[si] = true
	_build_sec_edges()
	_toast("清空一片街区，地图往里解锁了")
	_save_game()


func _build_sec_edges() -> void :
	if sec_mm != null and is_instance_valid(sec_mm):
		sec_mm.queue_free()
		sec_mm = null
	return
	var cnt := 0
	for i in range(sec_open.size()):
		if not bool(sec_open[i]):
			cnt += 4
	if cnt <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.0, 1.0)
	mm.mesh = bm
	mm.instance_count = cnt
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat(Color(1.0, 0.16, 0.14), 1.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	sec_mm = mi
	var half: float = sec_size_d * 0.5
	var idx := 0
	for i in range(sec_open.size()):
		if bool(sec_open[i]):
			continue
		var gx: int = i % SEC_N
		var gz: int = int(i / SEC_N)
		var cx: float = (float(gx) - float(SEC_N) * 0.5 + 0.5) * sec_size_d
		var cz: float = (float(gz) - float(SEC_N) * 0.5 + 0.5) * sec_size_d
		for s in range(4):
			var ax := 0.0
			var az := 0.0
			var sx := 0.12
			var sz := 0.12
			if s == 0:
				az = - half
				sx = sec_size_d
			elif s == 1:
				az = half
				sx = sec_size_d
			elif s == 2:
				ax = - half
				sz = sec_size_d
			else:
				ax = half
				sz = sec_size_d
			var bas := Basis(Vector3(sx, 0.0, 0.0), Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.0, sz))
			mm.set_instance_transform(idx, Transform3D(bas, Vector3(cx + ax, 0.16, cz + az)))
			idx += 1


func _init_fog() -> void :
	for op in fog_planes:
		if is_instance_valid(op):
			op.queue_free()
	fog_planes.clear()
	if fog_rect != null and is_instance_valid(fog_rect):
		fog_rect.visible = false
	fog_half = max(120.0, map_size_m * 0.5)
	fog_n = clampi(int(ceil(map_size_m / FOG_CELL)), 3, 160)
	var total: int = fog_n * fog_n
	fog_known.clear()
	fog_fade.clear()
	for i in range(total):
		fog_known.append(false)
		fog_fade.append(1.0)
	fog_res = 512
	fog_data = PackedByteArray()
	fog_data.resize(fog_res * fog_res * 4)
	for i in range(fog_res * fog_res):
		fog_data[i * 4] = 198
		fog_data[i * 4 + 1] = 202
		fog_data[i * 4 + 2] = 210
		fog_data[i * 4 + 3] = 255
	fog_img = Image.create_from_data(fog_res, fog_res, false, Image.FORMAT_RGBA8, fog_data)
	fog_tex = ImageTexture.create_from_image(fog_img)
	var fsh: Shader = load("res://shaders/fog_layer.gdshader")
	var fnl := FastNoiseLite.new()
	fnl.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fnl.frequency = 0.014
	fnl.fractal_octaves = 3
	var nit: Image = fnl.get_image(128, 128, false, true)
	var ntex := ImageTexture.create_from_image(nit)
	var layers: Array = [[0.9, 0.52], [4.2, 0.30], [9.5, 0.18]]
	if OS.has_environment("NOFOG"):
		layers = []
	for ly in layers:
		var pm := PlaneMesh.new()
		pm.size = Vector2(fog_half * 2.0, fog_half * 2.0)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		var fm := ShaderMaterial.new()
		fm.shader = fsh
		fm.set_shader_parameter("fog_tex", fog_tex)
		fm.set_shader_parameter("noise_tex", ntex)
		fm.set_shader_parameter("density", float(ly[1]))
		fm.set_shader_parameter("noise_scale", 2.2 + float(fog_planes.size()) * 1.5)
		fm.set_shader_parameter("flow", 0.005 + float(fog_planes.size()) * 0.003)
		mi.material_override = fm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, float(ly[0]), 0.0)
		world_root.add_child(mi)
		mi.set_meta("den", float(ly[1]))
		fog_planes.append(mi)
	fog_dirty = false
	fog_hq_booted = false


func _fog_zoom_tick() -> void :
	# 拉远时雾片自动变薄，避免全局视角看到一堵白墙
	if fog_planes.is_empty():
		return
	var k: float = clampf((cam_dist - 25.0) / 85.0, 0.0, 1.0)
	var mul: float = lerpf(1.0, 0.22, k)
	if OS.has_environment("FOGDBG"):
		print("FOGZOOM cam_dist=%.1f planes=%d" % [cam_dist, fog_planes.size()])
	for mi in fog_planes:
		if not is_instance_valid(mi) or mi.material_override == null:
			continue
		mi.visible = true
		if not mi.visible:
			continue
		var fm2 := mi.material_override as ShaderMaterial
		fm2.set_shader_parameter("density", float(mi.get_meta("den", 0.6)) * mul)


func _fog_idx(p: Vector3) -> int:
	var gx: int = clampi(int(floor((p.x + fog_half) / FOG_CELL)), 0, fog_n - 1)
	var gz: int = clampi(int(floor((p.z + fog_half) / FOG_CELL)), 0, fog_n - 1)
	return gz * fog_n + gx


func _fog_bootstrap() -> void :
	if fog_data.size() <= 0:
		return
	_fog_reveal_around(camp_pos, 190.0)


func _fog_explored(p: Vector3) -> bool:
	if fog_data.size() <= 0:
		return true
	var inv: float = float(fog_res) / (fog_half * 2.0)
	var x: int = clampi(int((p.x + fog_half) * inv), 0, fog_res - 1)
	var y: int = clampi(int((p.z + fog_half) * inv), 0, fog_res - 1)
	return int(fog_data[(y * fog_res + x) * 4 + 3]) < 118


func _fog_fill_cell(gx2: int, gz2: int) -> void :
	if fog_data.size() <= 0 or fog_n <= 0:
		return
	# 按整格矩形铺满已探明的格，而不是在格心画一个圆——否则读档后雾上会露出一排排圆洞
	var inv: float = float(fog_res) / (fog_half * 2.0)
	var hc: float = FOG_CELL * 0.5
	var cx2: float = - fog_half + (float(gx2) + 0.5) * FOG_CELL
	var cz2: float = - fog_half + (float(gz2) + 0.5) * FOG_CELL
	var x0: int = clampi(int((cx2 - hc - 6.0 + fog_half) * inv) - 1, 0, fog_res - 1)
	var x1: int = clampi(int((cx2 + hc + 6.0 + fog_half) * inv) + 1, 0, fog_res - 1)
	var y0: int = clampi(int((cz2 - hc - 6.0 + fog_half) * inv) - 1, 0, fog_res - 1)
	var y1: int = clampi(int((cz2 + hc + 6.0 + fog_half) * inv) + 1, 0, fog_res - 1)
	var changed2 := false
	for y in range(y0, y1 + 1):
		var wz2: float = (float(y) + 0.5) / inv - fog_half
		var row2: int = y * fog_res
		for x in range(x0, x1 + 1):
			var wx2: float = (float(x) + 0.5) / inv - fog_half
			var ddx: float = absf(wx2 - cx2)
			var ddz: float = absf(wz2 - cz2)
			var dist: float = sqrt(ddx * ddx + ddz * ddz) - hc * 0.80
			var soft2: float = 1.0 - smoothstep(-7.0, 10.0, dist)
			var idx2: int = (row2 + x) * 4 + 3
			var cur2: int = int(fog_data[idx2])
			var tgt2: int = clampi(int(round(255.0 * (1.0 - soft2))), 0, 255)
			if tgt2 < cur2:
				fog_data[idx2] = tgt2
				changed2 = true
	if changed2:
		fog_dirty = true


func _fog_paint(p: Vector3, r: float) -> void :
	if fog_data.size() <= 0:
		return
	var inv: float = float(fog_res) / (fog_half * 2.0)
	var px: float = (p.x + fog_half) * inv
	var py: float = (p.z + fog_half) * inv
	var rad: float = maxf(1.6, r * inv)
	var x0: int = clampi(int(px - rad) - 1, 0, fog_res - 1)
	var x1: int = clampi(int(px + rad) + 1, 0, fog_res - 1)
	var y0: int = clampi(int(py - rad) - 1, 0, fog_res - 1)
	var y1: int = clampi(int(py + rad) + 1, 0, fog_res - 1)
	var r2: float = rad * rad
	var changed := false
	for y in range(y0, y1 + 1):
		var dy: float = float(y) - py
		var row: int = y * fog_res
		for x in range(x0, x1 + 1):
			var dx: float = float(x) - px
			var d2: float = dx * dx + dy * dy
			if d2 > r2:
				continue
			var dd: float = sqrt(d2) / rad
			var soft: float = 1.0 - smoothstep(0.50, 1.0, dd)
			var idx: int = (row + x) * 4 + 3
			var cur: int = int(fog_data[idx])
			var tgt: int = clampi(int(round(255.0 * (1.0 - soft))), 0, 255)
			if tgt < cur:
				fog_data[idx] = tgt
				changed = true
	if changed:
		fog_dirty = true


func _fog_reveal_around(p: Vector3, r: float) -> void :
	_fog_paint(p, r)
	if fog_n <= 0 or fog_known.size() < fog_n * fog_n:
		return
	var gx0: int = clampi(int(floor((p.x - r + fog_half) / FOG_CELL)), 0, fog_n - 1)
	var gx1: int = clampi(int(floor((p.x + r + fog_half) / FOG_CELL)), 0, fog_n - 1)
	var gz0: int = clampi(int(floor((p.z - r + fog_half) / FOG_CELL)), 0, fog_n - 1)
	var gz1: int = clampi(int(floor((p.z + r + fog_half) / FOG_CELL)), 0, fog_n - 1)
	var ccx: float = (p.x + fog_half) / FOG_CELL
	var ccz: float = (p.z + fog_half) / FOG_CELL
	var rr: float = r / FOG_CELL + 0.5
	for gz in range(gz0, gz1 + 1):
		for gx in range(gx0, gx1 + 1):
			var dfx: float = float(gx) + 0.5 - ccx
			var dfz: float = float(gz) + 0.5 - ccz
			if dfx * dfx + dfz * dfz <= rr * rr:
				fog_known[gz * fog_n + gx] = true


func _fog_tick(dt: float) -> void :
	if fog_planes.is_empty():
		return
	if not fog_hq_booted:
		fog_hq_booted = true
		_fog_reveal_around(camp_pos, 190.0)
	fog_t -= dt
	if fog_t <= 0.0:
		fog_t = 0.18
		for u in survivors:
			if not is_instance_valid(u):
				continue
			var fp: Variant = u.get_meta("fogp", null) if u.has_meta("fogp") else null
			if fp is Vector3 and (fp as Vector3).distance_squared_to(u.position) < 36.0:
				continue
			u.set_meta("fogp", u.position)
			_fog_reveal_around(u.position, 82.0)
		for v in vehicles:
			var vn: Variant = v.get("node", null)
			if vn is Node3D and is_instance_valid(vn):
				_fog_reveal_around((vn as Node3D).position, 38.0)
		_fog_reveal_around(camp_pos, 56.0)
		for v in vehicles:
			var vnode: Variant = v.get("node", null)
			if vnode is Node3D and is_instance_valid(vnode):
				var mk2: Variant = v.get("mk", null)
				var vv: bool = _fog_explored((vnode as Node3D).position)
				(vnode as Node3D).visible = vv
				if mk2 is Node3D and is_instance_valid(mk2):
					(mk2 as Node3D).visible = vv
		for zz in zombies:
			var zn: Node3D = zz.get("node", null)
			if is_instance_valid(zn):
				zn.visible = _fog_explored(zn.position)
		if fog_dirty:
			fog_dirty = false
			if fog_tex != null:
				if fog_img == null:
					fog_img = Image.create_from_data(fog_res, fog_res, false, Image.FORMAT_RGBA8, fog_data)
				else:
					fog_img.set_data(fog_res, fog_res, false, Image.FORMAT_RGBA8, fog_data)
				fog_tex.update(fog_img)


func _zmark_tex(col: Color, rim: Color) -> Texture2D:
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	_disc_paint(im, Vector2(32, 32), 31.0, rim)
	_disc_paint(im, Vector2(32, 32), 27.0, col)
	return ImageTexture.create_from_image(im)


func _zmark_new(col: String) -> Dictionary:
	if _zmark_red_tex == null:
		_zmark_red_tex = _zmark_tex(Color(0.82, 0.13, 0.14, 0.97), Color(1.0, 0.48, 0.42, 0.99))
	if _zmark_amb_tex == null:
		_zmark_amb_tex = _zmark_tex(Color(0.60, 0.46, 0.06, 0.96), Color(1.0, 0.86, 0.30, 0.98))
	var root := Sprite3D.new()
	root.texture = _zmark_amb_tex if col == "amb" else _zmark_red_tex
	root.pixel_size = 0.030
	root.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.no_depth_test = true
	root.render_priority = 8
	root.visible = false
	world_root.add_child(root)
	var lb := Label3D.new()
	lb.font_size = 68
	lb.pixel_size = 0.0128
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.outline_size = 14
	lb.no_depth_test = true
	lb.render_priority = 9
	lb.outline_modulate = Color(0.05, 0.0, 0.0)
	lb.modulate = Color(1.0, 0.97, 0.94)
	root.add_child(lb)
	return {"root": root, "lbl": lb, "kind": col, "ph": rng.randf() * TAU}


func _zmark_get(idx: int, col: String) -> Dictionary:
	while z_marks.size() <= idx:
		z_marks.append(_zmark_new(col))
	var mk: Dictionary = z_marks[idx]
	if str(mk["kind"]) != col:
		var rr: Variant = mk["root"]
		if rr is Node:
			(rr as Node).queue_free()
		z_marks[idx] = _zmark_new(col)
		mk = z_marks[idx]
	return mk


func _zmark_tick(delta: float) -> void :
	var anim: float = float(Time.get_ticks_msec()) * 0.0045
	for mk0 in z_marks:
		var rv0: Variant = mk0["root"]
		if not (rv0 is Sprite3D) or not is_instance_valid(rv0):
			continue
		var r3: Sprite3D = rv0
		if not r3.visible:
			continue
		var ph: float = float(mk0.get("ph", 0.0))
		var scl: float = 1.0 + 0.06 * sin(anim + ph)
		r3.scale = Vector3(scl, scl, 1.0)
		var dc: float = r3.position.distance_to(cam_target)
		r3.modulate = Color(1, 1, 1, clampf(1.0 - (dc - 75.0) / 170.0, 0.3, 1.0))
	z_mark_t -= delta
	if z_mark_t > 0.0:
		return
	z_mark_t = 0.26
	for i in range(z_marks.size() - 1, -1, -1):
		var rv: Variant = z_marks[i]["root"]
		if not (rv is Node3D) or not is_instance_valid(rv):
			z_marks.remove_at(i)
	var cells := {}
	for z in zombies:
		var n: Variant = z.get("n", null)
		if n == null or not is_instance_valid(n):
			continue
		var nn: Node3D = n
		if not _fog_explored(nn.position):
			continue
		var key := Vector2i(int(floor(nn.position.x / ZMARK_CELL)), int(floor(nn.position.z / ZMARK_CELL)))
		if not cells.has(key):
			cells[key] = [Vector3.ZERO, 0]
		var cc: Array = cells[key]
		cc[0] = Vector3(cc[0].x + nn.position.x, 0.0, cc[0].z + nn.position.z)
		cc[1] = int(cc[1]) + 1
	var used := 0
	for key in cells:
		var cc2: Array = cells[key]
		var cnt: int = int(cc2[1])
		if cnt <= 1:
			continue
		var avg: Vector3 = cc2[0] / float(cnt)
		var grp: int = int(ceil(float(cnt) / float(ZMARK_STACK)))
		for gi in range(grp):
			var show: int = mini(ZMARK_STACK, cnt - gi * ZMARK_STACK)
			var mk: Dictionary = _zmark_get(used, "red")
			used += 1
			var off := 0.0
			if grp > 1:
				off = (float(gi) - float(grp - 1) * 0.5) * 2.0
			var root: Sprite3D = mk["root"]
			root.visible = true
			root.position = Vector3(avg.x + off, 3.25, avg.z)
			var lbl: Label3D = mk["lbl"]
			lbl.text = str(show)
	for i in range(used, z_marks.size()):
		var r2: Variant = z_marks[i]["root"]
		if r2 is Node3D and is_instance_valid(r2):
			(r2 as Node3D).visible = false


func _bld_guard_near(pos: Vector3, r: float) -> Variant:
	var best: Variant = null
	var bd := 999999.0
	_bld_occ_sync()
	for b in _bld_occ:
		if str(b.get("role", "")) != "":
			continue
		if bool(b.get("breached", false)):
			continue
		if float(b.get("demo", 0.0)) > 0.0:
			continue
		if int(b["workers"]) <= 0 and int(b.get("squad_in", 0)) <= 0:
			continue
		var bp: Vector3 = b["pos"]
		var d: float = Vector2(bp.x - pos.x, bp.z - pos.z).length()
		if d < float(b["rad"]) + r and d < bd:
			bd = d
			best = b
	return best


func _nearest_inside_unit(b: Dictionary, pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 999999.0
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if not bool(u.get_meta("inside", false)):
			continue
		if u.get_meta("bld", {}) != b:
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best


func _bld_threat_near(pos: Vector3, r: float) -> Variant:
	var best: Variant = null
	var bd := 999999.0
	_bld_occ_sync()
	for b in _bld_occ:
		if bool(b.get("breached", false)):
			continue
		if float(b.get("demo", 0.0)) > 0.0:
			continue
		if str(b.get("role", "")) == "":
			continue
		if int(b["workers"]) <= 0 and int(b.get("squad_in", 0)) <= 0:
			continue
		var bp: Vector3 = b["pos"]
		var d: float = Vector2(bp.x - pos.x, bp.z - pos.z).length()
		if d < float(b["rad"]) + r and d < bd:
			bd = d
			best = b
	return best


func _mark_breach(b: Dictionary) -> void :
	var bn: Variant = b.get("node", null)
	if not (bn is Node3D) or not is_instance_valid(bn):
		return
	var root: Node3D = bn
	if root.has_node("BreachMark"):
		return
	var lb := Label3D.new()
	lb.name = "BreachMark"
	lb.text = "破"
	lb.font_size = 62
	lb.pixel_size = 0.022
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.outline_size = 14
	lb.modulate = Color(1.0, 0.26, 0.2)
	lb.outline_modulate = Color(0.09, 0.0, 0.0)
	lb.position = Vector3(0, float(b["h"]) + 1.4, 0)
	root.add_child(lb)


func _bbreach(b: Dictionary) -> void :
	if bool(b.get("breached", false)):
		return
	b["breached"] = true
	b["hp"] = 0.0
	_nav_unblock_bld(b)
	var bn: Variant = b.get("node", null)
	if bn is Node3D and is_instance_valid(bn):
		_damage_effect((bn as Node3D).position)
	var hurt := 0
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if u.get_meta("bld", {}) == b:
			hurt += 1
			u.set_meta("hp", max(1.0, float(u.get_meta("hp", UNIT_HP)) - 18.0))
			_set_injured(u, true)
			_set_inside(u, false)
			_release_to_idle(u)
	b["workers"] = 0
	b["squad_in"] = 0
	var loss: int = int(min(float(b["stock"]), 14.0))
	b["stock"] = max(0.0, float(b["stock"]) - float(loss))
	_mark_breach(b)
	if OS.has_environment("LANZTEST"):
		print("LANZ breach id=", int(b.get("id", -1)), " hurt=", hurt, " loss=", loss)
	_toast("门窗被啃破 · %d 人受伤 · 丢 %d 物资" % [hurt, loss])
	_play_sfx("res://audio/build.wav", -12.0)
	if not focus_bld.is_empty() and focus_bld == b:
		_refresh_bld_panel()


# 楼的结构耐久：按占地推，和墙/塔同一量纲（《无感染区》里一栋楼约 1000）
func _bld_hp_for(rad: float) -> float :
	var footprint: float = pow(rad * 2.0, 2.0)
	return clampf(560.0 + footprint * 1.6, 700.0, 3600.0)


func _spawn_zombie(pos: Vector3, kind := "walker") -> void :
	var base_hp: float = 70.0 + day * 14.0
	var sp: float = 1.9 + min(1.7, day * 0.12)
	var h := 2.0
	var hp := base_hp
	var dmg := 7.0
	var model := "res://models/zombies/zombie_walker.glb"
	if kind == "runner":
		model = "res://models/zombies/zombie_runner.glb"
		hp = base_hp * 0.7
		sp *= 1.55
		dmg = 5.5
		h = 1.95
	elif kind == "brute":
		model = "res://models/zombies/zombie_brute.glb"
		hp = base_hp * 3.0
		sp *= 0.68
		dmg = 18.0
		h = 3.1
	var n := Node3D.new()
	n.position = pos
	world_root.add_child(n)
	var mdl := spawn_model(n, model, h, rng.randf() * TAU)
	if mdl != null:
		_glow_node(mdl, 0.28)
	zombies.append({"n": n, "hp": hp, "max": hp, "sp": sp, "flash": 0.0, "atk": 0.0, "dmg": dmg, "kind": kind, "zid": zombie_seq, "tp": pos})
	zombie_seq += 1




var _perf_on := OS.has_environment("PERF")
var _perf_acc := {}
var _perf_frames := 0
var _memlog_t := 0.0
var _nav_comp_cache: Dictionary = {}
var _mark_tex_cache: Dictionary = {}
var _car_tex_cache: Dictionary = {}
var _ui_tick_t := 0.0
var _cam_dirty := false
var _fps_ms := 0
var _day_f_last := -1.0
var _day_state_last := -1
var bld_panel_sig := ""
var bld_thumb_cache: Dictionary = {}
var bld_thumb_order: Array = []
var _perf_t0 := 0

func _perf_begin() -> int:
	if not _perf_on:
		return 0
	return Time.get_ticks_usec()

func _perf_end(nm: String, t0: int) -> void:
	if not _perf_on or t0 == 0:
		return
	var dt: int = Time.get_ticks_usec() - t0
	_perf_acc[nm] = float(_perf_acc.get(nm, 0.0)) + float(dt) / 1000.0

func _perf_flush(frames: int) -> void:
	if not _perf_on:
		return
	var keys: Array = _perf_acc.keys()
	keys.sort_custom(func(a, b): return float(_perf_acc[a]) > float(_perf_acc[b]))
	var out := "PERF frames=%d " % frames
	for k in keys:
		out += "%s=%.2f " % [str(k), float(_perf_acc[k]) / float(maxi(frames, 1))]
	print(out)
	_perf_acc.clear()

func _pick_lighting_tick() -> void :
# 选总部阶段（phase="pick"）在 _process 里直接 return，光照/阴影状态一直停在进入该阶段那一刻：
# 缩放相机后阴影距离不更新，切到斜视/近距离时没有投影（表现为“2D 俯视有影子、斜视完全没影子”）。
# 这里每帧只做两件事：阴影距离跟随视距；太阳还亮着就保证投影开着。夜间的暗部与色调保持原样。
	if sun == null:
		return
	var sd: float = clampf(cam_dist * 2.4, 140.0, 520.0)
	if absf(sun.directional_shadow_max_distance - sd) > 6.0:
		sun.directional_shadow_max_distance = sd
	if sun.light_energy > 0.9 and not sun.shadow_enabled:
		sun.shadow_enabled = true
	if moon != null and moon.light_energy < 0.3 and moon.shadow_enabled:
		moon.shadow_enabled = false

func _process(delta: float) -> void :
	if _cam_dirty:
		_cam_dirty = false
		_update_camera()
	var nms: int = Time.get_ticks_msec()
	if fps_label != null and nms - _fps_ms > 500:
		_fps_ms = nms
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	if ground_mat != null:
		ground_mat.set_shader_parameter("cam_dist", cam_dist)
	for lm in _land_mats:
		if lm is ShaderMaterial:
			(lm as ShaderMaterial).set_shader_parameter("cam_dist", cam_dist)
	if phase == "over" or phase == "pick" or phase == "menu":
		if phase == "pick":
			_pick_lighting_tick()
		return

	# 寻路每帧预算清零；dt 封顶，避免掉帧→步长变大→更多重算→更卡的雪崩
	_nav_used_us = 0
	_frame_i += 1
	var dt: float = minf(delta, 0.075) * time_scale
	# 注意：这里必须跟着倍速走。原来硬写 0.16，3× 时一帧只跑到 2.1×，
	# 时间、战斗、搜刮会一起"偷偷变慢"，看起来像 3× 不生效
	dt = minf(dt, 0.075 * maxf(1.0, time_scale))
	if ghost != null and is_instance_valid(ghost) and ghost.visible:
		var gmat: StandardMaterial3D = ghost.material_override
		var ba: float = float(ghost.get_meta("base_a", 0.45))
		var br: float = 0.78 + 0.22 * sin(float(Time.get_ticks_msec()) * 0.0055)
		gmat.albedo_color.a = ba * br
	_weather_tick(minf(delta, 0.1))
	if radio_t > 0.0:
		radio_t -= minf(delta, 0.1)
		if radio_t <= 0.0:
			if radio_box != null and is_instance_valid(radio_box):
				radio_box.visible = false
			_radio_next()
	_apply_daylight()
	phase_t -= dt
	if phase_t <= 0.0 and time_scale > 0.0:
		if phase == "day":
			_set_phase("night")
		else:
			day += 1
			_dawn()

	if fingers.size() == 1 and not dragging:
		touch_time += delta

	_cam_fly_tick(delta)
	_cam_transition_tick(delta)
	_camera_inertia(delta)

	if cam_rot_dir != 0.0:
		cam_yaw = wrapf(cam_yaw + cam_rot_dir * ROT_SPEED * delta, - PI, PI)
		_update_camera()

	_convoy_tick(dt)

	_build_tick(dt)
	if build_range_ring != null:
		build_range_ring.visible = build_mode
		build_range_ring.position = Vector3(camp_pos.x, 0.3, camp_pos.z)
	var _pt := _perf_begin()
	_demo_tick(dt); _perf_end("demo", _pt); _pt = _perf_begin()
	_scav_tick(dt); _perf_end("scav", _pt); _pt = _perf_begin()
	_noise_tick(dt); _perf_end("noise", _pt); _pt = _perf_begin()
	_zombies_tick(dt); _perf_end("zomb", _pt); _pt = _perf_begin()
	_zmark_tick(delta); _perf_end("zmark", _pt); _pt = _perf_begin()
	_fog_tick(delta); _perf_end("fog", _pt); _pt = _perf_begin()
	_towers_tick(dt); _perf_end("tower", _pt); _pt = _perf_begin()
	_vehicles_tick(dt); _perf_end("veh", _pt); _pt = _perf_begin()
	_dogs_tick(dt); _perf_end("dog", _pt); _pt = _perf_begin()
	_survivors_tick(dt, delta); _perf_end("surv", _pt)
	if OS.has_environment("MEMLOG"):
		_memlog_t += delta
		if _memlog_t >= 30.0:
			_memlog_t = 0.0
			print("MEMLOG t=%ds static=%.1fMB obj=%d node=%d orphan=%d z=%d surv=%d struct=%d bld=%d" % [
				int(Time.get_ticks_msec() / 1000),
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				int(Performance.get_monitor(Performance.OBJECT_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
				zombies.size(), survivors.size(), structures.size(), buildings.size()])
	if groan_cd > 0.0:
		groan_cd -= delta
	if _perf_on:
		_perf_frames += 1
		if _perf_frames >= 60:
			_perf_flush(_perf_frames)
			_perf_frames = 0


	if toast_t > 0.0:
		toast_t -= delta
		lbl_tip.modulate = Color(1, 1, 1, clamp(toast_t / 0.8, 0.0, 1.0))

	_dynres_tick(delta)
	# 顶栏/任务/建筑面板都按 5Hz 刷新就够了；原来每帧刷，
	# 手机上等于每帧遍历 3900 栋楼 + 重建面板纹理，白白烧 CPU/显存
	_ui_tick_t += delta
	diag_beat_t += delta
	if diag_beat_t >= 10.0:
		diag_beat_t = 0.0
		_diag_beat()
	if _ui_tick_t >= 0.2:
		_ui_tick_t = 0.0
		_update_ui()
		_update_tasks()
		_bld_ovl_tick()
		if not focus_bld.is_empty():
			_refresh_bld_panel()
	if _lan_is():
		_lan_remote_icon_tick(delta)
		lan_snap_t += delta
		lan_zt += delta
		lan_fog_t += delta
		if lan_fog_t >= 0.5:
			lan_fog_t = 0.0
			_lan_send_fog()
			if lan_role == 1 and time_scale != lan_speed_last:
				var spid: int = _lan_peer_id()
				if spid > 0:
					net_speed.rpc_id(spid, time_scale)
					lan_speed_last = time_scale
		if lan_zt >= 0.12:
			lan_zt = 0.0
			_lan_send_zsnap()
		if lan_snap_t >= 0.25:
			lan_snap_t = 0.0
			_lan_scan_stock()
			_lan_send_snap()
			_lan_flush_z_dmg()
			_lan_host_flush_z_out()
		if lan_started:
			_lan_hud_tick()
			var now_ms: int = Time.get_ticks_msec()
			if lan_save_ms == 0:
				lan_save_ms = now_ms
			elif now_ms - lan_save_ms >= 60000:
				# 联机每 1 分钟自动落一次本地存档（原来 3 分钟，崩一次丢太多）
				lan_save_ms = now_ms
				_save_game(true)
				_toast("联机进度已自动保存（每 1 分钟）")
			if lan_role == 2:
				if lan_last_snap_ms == 0:
					lan_last_snap_ms = now_ms
				elif now_ms - lan_last_snap_ms > 6000:
					lan_last_snap_ms = now_ms
					_lan_host_gone()

func _zombies_tick(delta: float) -> void :
	if _lan_is() and lan_role == 2:
		_lan_z_mirror_tick(delta)
		return
	var dead: Array = []
	var zi: int = -1
	for z in zombies:
		zi += 1
		var n: Node3D = z["n"]
		if not is_instance_valid(n):
			dead.append(z)
			continue
		# 远处（雾里、玩家看不见）的丧尸分 3 帧轮转，步长补回 3 倍，省下大量 CPU
		var staggering: bool = Vector2(n.position.x - camp_pos.x, n.position.z - camp_pos.z).length_squared() > 2025.0
		if staggering and ((zi + _frame_i) % 2) != 0:
			continue
		if staggering:
			delta *= 2.0
		var _zp0: int = _perf_begin()
		var far_c: bool = Vector2(n.position.x - camp_pos.x, n.position.z - camp_pos.z).length_squared() > 8100.0
		var vnear: Dictionary = {} if far_c else _vehicle_near(n.position, 3.0)
		if not vnear.is_empty():
			vnear["hp"] = float(vnear["hp"]) - float(z["dmg"]) * 1.2 * delta
			z["atk"] += delta
			if z["atk"] > 0.9:
				z["atk"] = 0.0
				_damage_effect(n.position)
			if float(vnear["hp"]) <= 0.0:
				var car2: Node3D = vnear["node"]
				_damage_effect(car2.position)
				car2.queue_free()
				vehicles.erase(vnear)
				_toast("车被啃废了")
			continue
		var tw: Variant = null if far_c else _tower_near(n.position, 3.5)
		if tw != null:
			tw["hp"] = float(tw["hp"]) - float(z["dmg"]) * 1.2 * delta
			z["atk"] += delta
			if z["atk"] > 0.9:
				z["atk"] = 0.0
				_damage_effect(n.position)
			if float(tw["hp"]) <= 0.0:
				_destroy_tower(tw)
			continue
		var wall: Variant = null if far_c else _wall_near(n.position, 3.0)
		if wall != null:
			wall["hp"] = float(wall["hp"]) - float(z["dmg"]) * 1.3 * delta
			z["atk"] += delta
			if z["atk"] > 0.9:
				z["atk"] = 0.0
				_damage_effect(n.position)
			if float(wall["hp"]) <= 0.0:
				_break_wall(wall)
			continue
		var hb: Variant = null if far_c else _bld_threat_near(n.position, 3.2)
		if hb != null:
			var bd: Dictionary = hb
			if OS.has_environment("LANZTEST") and not bd.has("dbg_hit"):
				bd["dbg_hit"] = true
				print("LANZ hb hit id=", int(bd.get("id", -1)), " hp=", snappedf(float(bd["hp"]), 1.0), " w=", int(bd["workers"]))
			bd["hp"] = float(bd["hp"]) - float(z["dmg"]) * 1.15 * delta
			z["atk"] += delta
			if z["atk"] > 0.9:
				z["atk"] = 0.0
				_damage_effect(n.position)
			if float(bd["hp"]) <= 0.0:
				_bbreach(bd)
			continue
		_perf_end("z.chk", _zp0); _zp0 = _perf_begin()
		var tgt: Node3D = _nearest_field_unit(n.position, 30.0)
		var chase_inside := false
		if tgt == null:
			var gb: Variant = null if far_c else _bld_guard_near(n.position, 6.0)
			if gb != null:
				var gu: Node3D = _nearest_inside_unit(gb, n.position)
				if gu != null:
					tgt = gu
					chase_inside = true
		var use_remote := false
		var aim: Vector3 = camp_pos
		var aim_remote_camp := false
		if _lan_is() and lan_role == 1:
			var rcp: Variant = remote.get("camp_pos", null)
			if rcp != null:
				var dr: float = Vector2(float(rcp[0]) - n.position.x, float(rcp[1]) - n.position.z).length()
				if dr < Vector2(camp_pos.x - n.position.x, camp_pos.z - n.position.z).length():
					aim = Vector3(float(rcp[0]), 0.0, float(rcp[1]))
					aim_remote_camp = true
			var ru: Node3D = _lan_nearest_remote_unit(n.position, 30.0)
			if ru != null:
				var rd: float = Vector2(ru.position.x - n.position.x, ru.position.z - n.position.z).length()
				var ld: float = 999999.0
				if tgt != null:
					ld = Vector2(tgt.position.x - n.position.x, tgt.position.z - n.position.z).length()
				if rd < ld:
					tgt = ru
					use_remote = true
				elif tgt == null and rd > 0.0:
					aim = ru.position
		if tgt != null:
			aim = tgt.position
		else:

			var nping: Dictionary = _nearest_noise(n.position)
			if not nping.is_empty() and not aim_remote_camp:
				aim = nping["pos"]
		_perf_end("z.tgt", _zp0); _zp0 = _perf_begin()
		var to := Vector3(aim.x - n.position.x, 0, aim.z - n.position.z)
		var dist := to.length()
		if tgt != null and dist < 2.1 and (chase_inside or not bool(tgt.get_meta("inside", false))):

			var zdm: float = float(z["dmg"]) * delta
			if use_remote:
				var rid: int = int(tgt.get_meta("ruid", -1))
				if rid >= 0:
					_lan_zatk_acc[rid] = float(_lan_zatk_acc.get(rid, 0.0)) + zdm
			else:
				var t_hp: float = float(tgt.get_meta("hp", UNIT_HP)) - zdm
				tgt.set_meta("hp", t_hp)
				if t_hp > 0.0 and t_hp < UNIT_HP * 0.4 and not bool(tgt.get_meta("injured", false)):
					if rng.randf() < 0.20:
						_set_injured(tgt, true)
						if OS.has_environment("LANZTEST"):
							print("LANZ injured uid=", int(tgt.get_meta("uid", -1)), " hp=", snappedf(t_hp, 0.1))
			z["atk"] += delta
			if z["atk"] > 1.2:
				z["atk"] = 0.0
				_damage_effect(n.position)
				if groan_cd <= 0.0:
					groan_cd = 2.2
					_play_sfx("res://audio/groan.wav", -10.0)
		elif tgt == null and dist < 10.0:

			if aim_remote_camp:
				_lan_zcamp_acc += float(z["dmg"]) * delta
			else:
				camp_hp -= float(z["dmg"]) * 0.16 * delta
			z["atk"] += delta
			if z["atk"] > 1.2:
				z["atk"] = 0.0
				_damage_effect(n.position)
				if groan_cd <= 0.0:
					groan_cd = 2.2
					_play_sfx("res://audio/groan.wav", -10.0)
		elif dist > 0.05:
			var nrep: float = float(z.get("nrep", 0.0)) - delta
			if nrep <= 0.0:
				# 远处（雾里没渲染）的丧尸不必每 1 秒跑一次 A*，直着走就行，靠近了再规划
				var _zp1: int = _perf_begin()
				z["npath"] = [] if far_c else _nav_path(n.position, aim)
				_perf_end("z.path", _zp1)
				z["npidx"] = 0
				z["nrep"] = 1.1 + rng.randf() * 0.6
				nrep = float(z["nrep"])
			var zaim: Vector3 = aim
			if chase_inside:
				zaim = tgt.position
			else:
				var zpath: Array = z.get("npath", [])
				var zpidx: int = int(z.get("npidx", 0))
				if zpath.size() > 0 and zpidx < zpath.size():
					zaim = zpath[zpidx]
					if Vector2(zaim.x - n.position.x, zaim.z - n.position.z).length() <= 0.7:
						z["npidx"] = zpidx + 1
						zaim = aim if zpidx + 1 >= zpath.size() else zpath[zpidx + 1]
			_perf_end("z.move", _zp0); _zp0 = _perf_begin()
			var dir := Vector3(zaim.x - n.position.x, 0, zaim.z - n.position.z).normalized()
			var np: Vector3 = n.position + dir * z["sp"] * delta
			if not chase_inside:
				var _zp2: int = _perf_begin()
				np = _avoid_buildings(np)
				_perf_end("z.av", _zp2)
			np.y = abs(sin(z["sp"] * 6.0 + np.x)) * 0.12
			n.position = np
			n.rotation.y = atan2(dir.x, dir.z)
			n.rotation.z = sin(Time.get_ticks_msec() * 0.008 + float(n.position.x)) * 0.07
		if z["hp"] <= 0.0:
			_damage_effect(n.position)
			_spawn_blood_stain(n.position)
			_sec_kill_add(n.position)
			n.queue_free()
			dead.append(z)
			scrap += 2
			if _lan_is() and lan_role == 1 and _lan_peer_id() > 1:
				net_zdie.rpc_id(_lan_peer_id(), int(z.get("zid", -1)))
	for z in dead:
		zombies.erase(z)

	if camp_hp <= 0.0:
		camp_hp = 0.0
		if not OS.has_environment("NOZOMB"):
			_game_over()

func _towers_tick(delta: float) -> void :
	for t in towers:
		if _site_of(t):
			continue
		t["cd"] -= delta
		if t["cd"] > 0.0:
			continue
		# 无人值守的塔不开火（《无感染区》里塔必须派人 + 配枪）
		var crew: int = int(t.get("crew", 0))
		if crew <= 0:
			continue
		var wkey: String = _tower_wkey(t)
		var wd: Dictionary = _wpn(wkey)
		var need_ammo: int = int(wd["ammo"])
		if ammo < need_ammo:
			continue
		var origin: Vector3 = t["node"].position + Vector3(0, t["h"], 0)
		var best: Dictionary = {}
		var best_d: float = float(wd["rng"])
		for z in zombies:
			var n: Node3D = z["n"]
			if not is_instance_valid(n):
				continue
			var d := origin.distance_to(n.position)
			if d < best_d:
				best_d = d
				best = z
		if best.is_empty():
			continue
		# 人越多越稳、伤害越高（每多 1 名警卫 +18%），射速随之略提
		var dmg_out: float = float(wd["dmg"]) * (1.0 + 0.18 * float(crew - 1))
		t["cd"] = float(wd["cd"]) * (1.0 - 0.06 * float(mini(3, crew - 1)))
		_beam(origin, best["n"].position + Vector3(0, 1.0, 0))
		if OS.has_environment("LANZTEST"):
			print("LANZ fire role=", lan_role, " zid=", int(best.get("zid", -1)), " d=", snappedf(best_d, 0.1), " wpn=", wkey, " crew=", crew)
		_lan_z_damage(best, dmg_out)
		ammo = max(0, ammo - need_ammo)
		_play_sfx(SFX_SHOT, -9.0)
		_add_noise(origin, float(wd["rng"]) * 1.5, 1.0)

func _spawn_unit(pos: Vector3, as_idle: bool = false) -> Node3D:
	pos = _dry_pos(pos)
	var camp := world_root.get_node_or_null("Camp")
	if camp == null:
		camp = world_root
	var s := Node3D.new()
	s.position = pos
	camp.add_child(s)
	spawn_model(s, Models.CHARS[survivors.size() % Models.CHARS.size()], 2.2, rng.randf() * TAU, Color(1, 1, 1), true)
	s.set_meta("hp", UNIT_HP)
	s.set_meta("injured", false)
	var inj := Label3D.new()
	inj.text = "✚"
	inj.font = load("res://fonts/cjk.otf")
	inj.font_size = 44
	inj.pixel_size = 0.012
	inj.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	inj.no_depth_test = true
	inj.modulate = Color(1.0, 0.36, 0.30)
	inj.outline_size = 8
	inj.position = Vector3(0, 2.62, 0)
	inj.visible = false
	s.add_child(inj)
	s.set_meta("inj_mark", inj)
	s.set_meta("uid", unit_uid_seq)
	unit_uid_seq += 1
	# 开局每人一个职业（按顺序轮转，保证五种都有人）
	var pkey: String = PROF_KEYS[survivors.size() % PROF_KEYS.size()]
	s.set_meta("prof", pkey)
	s.set_meta("hunger", rng.randf_range(12.0, 30.0))
	s.set_meta("energy", rng.randf_range(62.0, 92.0))
	s.set_meta("starving", false)
	s.set_meta("state", "idle")
	s.set_meta("dest", pos)
	s.set_meta("bld", {})
	s.set_meta("st", {})
	s.set_meta("cd", 0.0)
	s.set_meta("home", pos)
	s.set_meta("inside", false)
	s.set_meta("counted", false)
	s.set_meta("carry_kind", "")
	s.set_meta("carry_n", 0)
	s.set_meta("loot_acc", 0.0)
	s.set_meta("carry_box", null)
	s.set_meta("haul_bld", {})
	s.set_meta("haul_target", {})
	s.set_meta("haul_final", false)
	survivors.append(s)
	if as_idle:

		s.set_meta("job", "idle")
		s.set_meta("squad", -1)
	else:
		var si := 0
		var most := -1
		for i in range(squads.size()):
			if squads[i].size() < SQUAD_MAX and squads[i].size() > most:
				most = squads[i].size()
				si = i
		squads[si].append(s)
		s.set_meta("squad", si)
		s.set_meta("job", "squad")
	return s

func _clear_selection() -> void :
	selected_squads.clear()
	for r in unit_rings:
		if is_instance_valid(r):
			r.queue_free()
	unit_rings.clear()
	selected_units.clear()

func _select_units(list: Array) -> void :
	_clear_selection()
	for u in list:
		if not is_instance_valid(u):
			continue
		selected_units.append(u)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.7
		tm.outer_radius = 0.95
		tm.rings = 14
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = mat(Color(0.85, 0.95, 0.4), 1.5)
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.position = Vector3(0, 0.12, 0)
		u.add_child(ring)
		unit_rings.append(ring)



func _toggle_select_all() -> void :
	var valid: Array = []
	for u in survivors:
		if is_instance_valid(u):
			valid.append(u)
	if valid.is_empty():
		return
	if selected_units.size() >= valid.size():
		var all_sel := true
		for u in valid:
			if not selected_units.has(u):
				all_sel = false
				break
		if all_sel:
			_clear_selection()
			_toast("已取消全选")
			return
	_select_units(valid.duplicate())
	_toast("已选中全部 %d 人" % valid.size())

func _nearest_zombie(pos: Vector3, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := max_d
	for z in zombies:
		var n: Node3D = z["n"]
		if not is_instance_valid(n):
			continue
		var d := Vector2(n.position.x - pos.x, n.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = z
	return best

func _nearest_field_unit(pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if bool(u.get_meta("inside", false)):
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best

func _squad_cross(b: Dictionary, u: Node3D) -> float:
	var squads_in := 0
	for i in range(squads.size()):
		for m in squads[i]:
			if is_instance_valid(m) and bool(m.get_meta("inside", false)) and m.get_meta("bld", {}) == b:
				squads_in += 1
				break
	if squads_in >= 2:
		return 2.0
	if squads_in == 1:
		return 1.5
	return 1.0

func _squad_count(i: int) -> int:
	var n := 0
	for m in squads[i]:
		if is_instance_valid(m):
			n += 1
	return n

func _unit_squad(u: Node3D) -> int:
	return int(u.get_meta("squad", 0))

func _marker_cluster_px() -> float :
	var vp6: Vector2 = get_viewport().get_visible_rect().size
	return 132.0 * clampf(vp6.y / 720.0, 0.6, 3.0)


func _marker_same_col(a: Vector3, b: Vector3) -> bool :
	if not is_instance_valid(cam):
		return a.distance_to(b) < 9.0
	return (cam.unproject_position(a) - cam.unproject_position(b)).length() < _marker_cluster_px() * 1.25


func _col_anchor_of(i: int) -> Vector3 :
	var an6: Dictionary = _squad_anchor(i)
	return an6.get("base", camp_pos)


func _col_count(i: int) -> int :
	# 这一列里到底叠了几张标识（0/1 = 独立一张，>=2 才是堆叠）
	var bp7: Vector3 = _col_anchor_of(i)
	var n7: int = 0
	for j in range(squads.size()):
		if squads[j].is_empty() or _squad_all_riding(j):
			continue
		if _marker_same_col(_col_anchor_of(j), bp7):
			n7 += 1
	for v in vehicles:
		if _fog_explored(v["node"].position) and _marker_same_col(v["node"].position, bp7):
			n7 += 1
	return n7


func _col_is_compact(i: int) -> bool :
	var bp6: Vector3 = _col_anchor_of(i)
	var now6: int = Time.get_ticks_msec()
	for ex in marker_expand:
		if int(ex[1]) > now6 and _marker_same_col(ex[0] as Vector3, bp6):
			return false
	return true


func _expand_col(i: int) -> void :
	var bp6: Vector3 = _col_anchor_of(i)
	for k6 in range(marker_expand.size() - 1, -1, -1):
		if _marker_same_col(marker_expand[k6][0] as Vector3, bp6):
			marker_expand.remove_at(k6)
	marker_expand.append([bp6, Time.get_ticks_msec() + 5000])


func _toggle_squad(i: int) -> void :
	if squads[i].is_empty():
		_toast("%s队还没有人，点「新队」从待命者里编队" % SQUAD_LETTERS[i])
		return
	if selected_squads.has(i):
		selected_squads.erase(i)
		_toast("取消选中 %s 队" % SQUAD_LETTERS[i])
	else:
		selected_squads.append(i)
		_toast("选中 %s 队 · 当前共 %d 队" % [SQUAD_LETTERS[i], selected_squads.size()])
	sel_squad = i if not selected_squads.is_empty() else -1
	_rebuild_selection()

	if marker_expand.size() > 24:
		marker_expand.pop_front()
	if selected_squads.has(i):
		_center_selection_if_needed()


func _rebuild_selection() -> void :
	for r in unit_rings:
		if is_instance_valid(r):
			r.queue_free()
	unit_rings.clear()
	selected_units.clear()
	var valid_squads: Array = []
	for i in selected_squads:
		if squads[i].is_empty():
			continue
		valid_squads.append(i)
		for u in squads[i]:
			if not is_instance_valid(u):
				continue
			selected_units.append(u)
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.7
			tm.outer_radius = 0.95
			tm.rings = 14
			tm.ring_segments = 6
			ring.mesh = tm
			ring.material_override = mat(Color(0.85, 0.95, 0.4), 1.5)
			ring.rotation_degrees = Vector3(90, 0, 0)
			ring.position = Vector3(0, 0.12, 0)
			u.add_child(ring)
			unit_rings.append(ring)
	selected_squads = valid_squads


func _select_squad(i: int) -> void :
	sel_squad = i
	if squads[i].is_empty():
		_toast("%s队还没有人，点「新队」从待命者里编队" % SQUAD_LETTERS[i])
		_clear_selection()
		return
	_select_units(squads[i].duplicate())
	selected_squads = [i]
	_toast("%s队 · %d 人 · %s · %s" % [SQUAD_LETTERS[i], squads[i].size(), _wpn_name(_squad_wkey(i)), squad_order[i]])
	_center_selection_if_needed()

func _squad_enter(b: Dictionary) -> void :
	if _lan_owned(b):
		_toast("这是对方的营地，不能动")
		return
	if selected_units.is_empty():
		_toast("先选中一队（点左下角队名）")
		return
	if bool(b.get("breached", false)):
		_toast("这栋楼门窗已被冲破，进不去了")
		return
	if _sec_locked(b["pos"]):
		_toast("这片街区还在感染区里，先清掉附近的丧尸")
		return
	if b["stock"] <= 0.0:
		_toast("这栋楼已经被搬空了")
		return
	if b["busy"]:
		_toast("已经有人在这栋楼里搜刮")
		return
	if _lan_blocked_bld(b):
		return
	if _lan_is() and _lan_peer_id() > 0:
		net_lock.rpc_id(_lan_peer_id(), _lan_bid(b))

	var bp: Vector3 = b["pos"]
	var rad: float = float(b["rad"]) + 1.6
	var centroid2 := Vector3.ZERO
	var nn := 0
	for u in selected_units:
		if is_instance_valid(u):
			centroid2 += u.position
			nn += 1
	if nn > 0:
		centroid2 /= float(nn)
	var out_dir := Vector2(centroid2.x - bp.x, centroid2.z - bp.z)
	if out_dir.length() < 0.01:
		out_dir = Vector2(0.0, 1.0)
	out_dir = out_dir.normalized()
	var d2 := Vector3(bp.x + out_dir.x * rad, 0.0, bp.z + out_dir.y * rad)
	var touched0: Array = []
	for u in selected_units:
		if is_instance_valid(u):
			var ob0: Dictionary = u.get_meta("bld", {})
			if not ob0.is_empty() and not touched0.has(ob0):
				touched0.append(ob0)
			u.set_meta("bld", b)
			_set_inside(u, false)
			u.set_meta("stationing", false)
			u.set_meta("counted", false)
	for ob0 in touched0:
		ob0["workers"] = _count_bld_workers(ob0)
	_start_convoy(selected_units, d2, "bld", b)
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "搜刮中"
	var lw: Dictionary = b.get("loot", {})
	var _lw_total := 0.0
	for _k in lw:
		_lw_total += float(lw[_k])
	var ammo_share: float = float(lw.get("ammo", 0.0)) / max(1.0, _lw_total)
	if ammo_share >= 0.35 and _squad_wkey(si) == "pistol":
		squad_weapon[si] = "rifle"
		_toast("%s队在楼里摸到步枪，火力升级" % SQUAD_LETTERS[si])
	b["squad_in"] = int(b.get("squad_in", 0)) + 1
	b["workers"] = _count_bld_workers(b)
	_open_bld(b)
	_toast("%s队进楼搜刮（人到齐后开始搬）" % SQUAD_LETTERS[si])

func _squad_guard() -> void :
	if selected_units.is_empty():
		_toast("先选中一队")
		return
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		u.set_meta("state", "guard")
		u.set_meta("dest", u.position)
	var b: Dictionary = selected_units[0].get_meta("bld", {})
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "驻守楼内" if not b.is_empty() else "警戒"
	_toast("%s队就地驻守，交叉火力加成生效" % SQUAD_LETTERS[si])


func _squad_station(b: Dictionary) -> void :
	if selected_units.is_empty():
		_toast("先选中一队")
		return

	var bp: Vector3 = b["pos"]
	var rad: float = float(b["rad"]) + 1.6
	var centroid2 := Vector3.ZERO
	var nn := 0
	for u in selected_units:
		if is_instance_valid(u):
			centroid2 += u.position
			nn += 1
	if nn > 0:
		centroid2 /= float(nn)
	var out_dir := Vector2(centroid2.x - bp.x, centroid2.z - bp.z)
	if out_dir.length() < 0.01:
		out_dir = Vector2(0.0, 1.0)
	out_dir = out_dir.normalized()
	var d2 := Vector3(bp.x + out_dir.x * rad, 0.0, bp.z + out_dir.y * rad)
	var touched3: Array = []
	for u in selected_units:
		if is_instance_valid(u):
			var ob3: Dictionary = u.get_meta("bld", {})
			if not ob3.is_empty() and not touched3.has(ob3):
				touched3.append(ob3)
			u.set_meta("bld", b)
			u.set_meta("st", {})
			_set_inside(u, false)
			u.set_meta("counted", false)
			u.set_meta("stationing", true)
	for ob3 in touched3:
		ob3["workers"] = _count_bld_workers(ob3)
	_start_convoy(selected_units, d2, "station", b)
	var si := _unit_squad(selected_units[0])
	squad_order[si] = "驻守楼内"
	b["squad_in"] = int(b.get("squad_in", 0)) + 1
	b["workers"] = _count_bld_workers(b)
	_toast("%s队前往驻守，到楼后进入警戒" % SQUAD_LETTERS[si])

func _squad_home() -> void :
	if selected_units.is_empty():
		_toast("先选中一队")
		return
	var touched: Array = []
	var groups := {}
	var gkeys: Array = []
	for u in selected_units:
		if not is_instance_valid(u):
			continue
		var b2: Dictionary = u.get_meta("bld", {})
		if not b2.is_empty() and not touched.has(b2):
			touched.append(b2)
		_set_inside(u, false)
		u.set_meta("counted", false)
		u.set_meta("bld", {})
		var si: int = int(u.get_meta("squad", -1))
		if not groups.has(si):
			groups[si] = []
			gkeys.append(si)
		groups[si].append(u)

	for si in gkeys:
		var ms: Array = groups[si]
		var cen := Vector3.ZERO
		for u in ms:
			cen += u.position
		cen /= float(ms.size())
		var hp: Vector3 = _home_rally_anchor(cen)
		for u in ms:
			u.set_meta("home", hp)
		_start_convoy(ms, hp, "idle", {})
	for b2 in touched:
		b2["workers"] = _count_bld_workers(b2)
	var si2 := _unit_squad(selected_units[0])
	squad_order[si2] = "回营"
	_toast("%s队撤回营地" % SQUAD_LETTERS[si2])

func _new_squad() -> void :
	var free_units: Array = []
	for u in survivors:
		if not is_instance_valid(u):
			continue
		if not u.get_meta("bld", {}).is_empty():
			continue
		if squads[_unit_squad(u)].size() <= 1:
			continue
		free_units.append(u)
	if free_units.is_empty():
		_toast("没有可编队的闲置人手")
		return
	var idx := -1
	for i in range(squads.size()):
		if squads[i].is_empty():
			idx = i
			break
	if idx < 0:
		_toast("五队已满，只能从现有队里调人")
		return
	for u in free_units:
		if squads[idx].size() >= SQUAD_MAX:
			break
		u.set_meta("state", "idle")
		squads[_unit_squad(u)].erase(u)
		u.set_meta("squad", idx)
		squads[idx].append(u)
	squad_order[idx] = "待命"
	_toast("编成 %s队 · %d 人" % [SQUAD_LETTERS[idx], squads[idx].size()])
	_rally_squad(idx)


func _squad_add_person(idx: int) -> void :
	if squads[idx].size() >= SQUAD_MAX:
		_toast("%s队已满（%d人）" % [SQUAD_LETTERS[idx], SQUAD_MAX])
		return
	var u: Variant = _find_idle_person()
	if u == null:
		_no_idle_toast()
		return
	var p: Node3D = u
	p.set_meta("job", "squad")
	p.set_meta("squad", idx)
	p.set_meta("st", {})
	p.set_meta("bld", {})
	p.set_meta("state", "idle")
	_set_inside(p, false)
	squads[idx].append(p)
	squad_order[idx] = squad_order[idx] if squad_order[idx] != "" else "待命"
	_toast("%s队 +1（小队成员），现 %d 人" % [SQUAD_LETTERS[idx], squads[idx].size()])
	_refresh_squad_list()
	_rally_squad(idx)
	_save_game()


func _squad_remove_person(idx: int) -> void :
	if squads[idx].is_empty():
		_toast("%s队本来就没人" % SQUAD_LETTERS[idx])
		return
	var u: Node3D = squads[idx][squads[idx].size() - 1]

	u.set_meta("bld", {})
	u.set_meta("st", {})
	u.set_meta("towerg", false)
	_release_to_idle(u)
	_toast("%s队 −1，转为无业游民" % SQUAD_LETTERS[idx])
	_refresh_squad_list()
	_rally_squad(idx)
	_save_game()

func _mesh_list(n: Node, out: Array) -> void :
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		_mesh_list(c, out)


func _ensure_interior(b: Dictionary) -> void :
	var bn: Node3D = b["node"]
	if bn.get_node_or_null("Interior") != null:
		return
	var it := Node3D.new()
	it.name = "Interior"
	bn.add_child(it)
	var rad: float = float(b["rad"])
	box(it, Vector3(rad * 2.0, 0.1, rad * 2.0), Vector3(0, 0.06, 0), Color(0.32, 0.28, 0.24), 0.4)
	box(it, Vector3(rad * 1.4, 1.6, 0.3), Vector3(0, 0.9, 0.4), Color(0.4, 0.36, 0.32), 0.3)
	box(it, Vector3(0.3, 1.6, rad), Vector3(0.6, 0.9, 0), Color(0.4, 0.36, 0.32), 0.3)
	box(it, Vector3(1.2, 1.0, 1.2), Vector3( - rad * 0.5, 0.6, - rad * 0.4), Color(0.5, 0.4, 0.3), 0.3)
	box(it, Vector3(1.0, 0.9, 1.0), Vector3(rad * 0.5, 0.55, rad * 0.5), Color(0.55, 0.42, 0.28), 0.3)
	box(it, Vector3(0.8, 0.8, 0.8), Vector3(rad * 0.4, 0.5, - rad * 0.3), Color(0.6, 0.45, 0.3), 0.3)


func _set_roof(b: Dictionary, alpha: float) -> void :
	var bn: Node3D = b["node"]
	var meshes: Array = []
	_mesh_list(bn, meshes)
	for mi in meshes:
		if mi.name == "Interior" or mi.get_parent().name == "Interior":
			continue
		var m0: Material = mi.material_override
		if m0 == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m0 = mi.mesh.surface_get_material(0)
		if m0 == null:
			m0 = StandardMaterial3D.new()
		var mdup: BaseMaterial3D = (m0.duplicate() as BaseMaterial3D)
		if alpha < 1.0:
			mdup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mdup.albedo_color.a = alpha
		mi.material_override = mdup


const JOB_NAMES := {
	"idle": "无业游民", 
	"squad": "小队成员", 
	"guard": "警卫", 
	"cook": "厨房员", 
	"medic": "医务员", 
	"depot": "仓储员", 
	"research": "研究员", 
	"farm": "农夫", 
	"mechanic": "机修工", 
	"loot": "搜刮员", 
}

# ===== 职业 / 需求系统（对标《无感染区》：人都带职业，吃、睡、干活动都有账）=====
const PROFS := {
	"scav": {"n": "搜刮", "c": Color(0.88, 0.74, 0.38), "d": "搜刮/搬运 +35%"},
	"eng": {"n": "工程", "c": Color(0.52, 0.78, 0.96), "d": "仓储/研究/农活 +35%"},
	"med": {"n": "医护", "c": Color(0.60, 0.92, 0.66), "d": "治疗 +35%"},
	"guard": {"n": "战斗", "c": Color(0.94, 0.50, 0.42), "d": "战斗伤害 +35%"},
	"cook": {"n": "炊事", "c": Color(0.95, 0.82, 0.52), "d": "厨房产出 +35%"},
}
const PROF_KEYS := ["scav", "eng", "med", "guard", "cook"]

# ===== 武器系统（对标《无感染区》：枪有类型/伤害/射速/射程，打一发吃一发弹药）=====
const WEAPONS := {
	"pistol": {"n": "手枪", "dmg": 22.0, "cd": 0.85, "rng": 20.0, "ammo": 1, "tech": 0, "scrap": 0, "ammo_cost": 0, "d": "单发 · 省弹，谁都能用"},
	"rifle": {"n": "步枪", "dmg": 45.0, "cd": 0.50, "rng": 30.0, "ammo": 1, "tech": 0, "scrap": 4, "ammo_cost": 6, "d": "连发 · 射程和威力都够用"},
	"smg": {"n": "冲锋枪", "dmg": 18.0, "cd": 0.20, "rng": 18.0, "ammo": 1, "tech": 5, "scrap": 8, "ammo_cost": 10, "d": "扫射 · 近距离压尸潮最快"},
	"shotgun": {"n": "霰弹枪", "dmg": 85.0, "cd": 1.25, "rng": 13.0, "ammo": 2, "tech": 10, "scrap": 10, "ammo_cost": 8, "d": "近距爆发 · 一发两弹药"},
	"sniper": {"n": "狙击枪", "dmg": 150.0, "cd": 2.20, "rng": 58.0, "ammo": 1, "tech": 20, "scrap": 14, "ammo_cost": 12, "d": "远程点杀 · 专挑血厚的"},
}
const WEAPON_ORDER := ["pistol", "rifle", "smg", "shotgun", "sniper"]

func _wpn_key(v: Variant) -> String:
	var k: String = str(v)
	if WEAPONS.has(k):
		return k
	# 兼容旧存档里的中文名
	match k:
		"手枪":
			return "pistol"
		"步枪":
			return "rifle"
		"冲锋枪":
			return "smg"
		"霰弹枪":
			return "shotgun"
		"狙击枪":
			return "sniper"
	return "pistol"

func _wpn_name(v: Variant) -> String:
	return str(WEAPONS.get(_wpn_key(v), {}).get("n", "手枪"))

func _wpn(key: String) -> Dictionary:
	return WEAPONS.get(_wpn_key(key), WEAPONS["pistol"])

func _squad_wkey(si: int) -> String:
	if si < 0 or si >= squad_weapon.size():
		return "pistol"
	return _wpn_key(squad_weapon[si])

func _tower_wkey(t: Dictionary) -> String:
	var k: String = str(t.get("wkey", ""))
	if k != "":
		return _wpn_key(k)
	return "rifle" if int(t.get("weapon", 0)) == 1 else "pistol"

func _can_buy_wpn(key: String) -> bool:
	var wd: Dictionary = _wpn(key)
	return tech >= float(wd["tech"]) and scrap >= int(wd["scrap"]) and ammo >= int(wd["ammo_cost"])

func _pay_wpn(key: String) -> void :
	var wd: Dictionary = _wpn(key)
	tech -= float(wd["tech"])
	scrap -= int(wd["scrap"])
	ammo = max(0, ammo - int(wd["ammo_cost"]))

func _next_wpn(key: String) -> String:
	var i: int = WEAPON_ORDER.find(_wpn_key(key))
	return WEAPON_ORDER[(i + 1) % WEAPON_ORDER.size()]
const JOB_PROF := {
	"loot": "scav", "depot": "eng", "research": "eng", "farm": "eng", "mechanic": "eng",
	"medic": "med", "guard": "guard", "squad": "guard", "cook": "cook", "idle": "",
}
var _eat_t := 0.0

func _prof_of(u: Node3D) -> String:
	return str(u.get_meta("prof", "scav"))

func _prof_name(u: Node3D) -> String:
	return str(PROFS.get(_prof_of(u), {}).get("n", "平民"))

func _job_prof_bonus(job: String, prof: String) -> float:
	if str(JOB_PROF.get(job, "")) == prof:
		return 1.35
	return 1.0

func _unit_eff(u: Node3D) -> float:
	if not is_instance_valid(u):
		return 1.0
	var m: float = _job_prof_bonus(_job_of(u), _prof_of(u))
	var hg: float = float(u.get_meta("hunger", 20.0))
	var en: float = float(u.get_meta("energy", 80.0))
	if hg >= 90.0:
		m *= 0.55
	elif hg >= 75.0:
		m *= 0.78
	if en <= 10.0:
		m *= 0.60
	elif en <= 30.0:
		m *= 0.82
	if bool(u.get_meta("injured", false)):
		m *= 0.85
	return m

func _bld_work_power(b: Dictionary) -> float:
	var pw := 0.0
	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b:
			var st: String = str(u.get_meta("state", ""))
			if st == "work" or st == "goto":
				pw += _unit_eff(u)
	return pw

func _bld_crew(b: Dictionary) -> Array:
	var arr: Array = []
	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b:
			arr.append(u)
	return arr

# 饥饿/体力每帧结算：饿了自动去吃库存食物（没吃的就掉效率、最后掉血）；干活掉体力，夜里回体力
func _needs_tick(dt: float) -> void:
	if dt <= 0.0:
		return
	_eat_t = maxf(0.0, _eat_t - dt)
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var hg: float = float(u.get_meta("hunger", 25.0)) + dt * 0.085
		var en: float = float(u.get_meta("energy", 80.0))
		var st: String = str(u.get_meta("state", "idle"))
		var busy: bool = st == "work" or st == "goto" or st == "move" or st == "haulback" or st == "haulreturn" or st == "to_board"
		if busy:
			en -= dt * 0.20
		else:
			en += dt * (0.15 if phase == "night" else 0.07)
		en = clampf(en, 0.0, 100.0)
		if hg >= 75.0 and food >= 1.0:
			food -= 1.0
			hg = maxf(0.0, hg - 42.0)
			if _eat_t <= 0.0:
				_eat_t = 12.0
				_toast("有人去食堂吃了 1 份食物")
		if hg >= 96.0:
			u.set_meta("hp", float(u.get_meta("hp", UNIT_HP)) - dt * 1.1)
			if not bool(u.get_meta("starving", false)):
				u.set_meta("starving", true)
				_toast("有人饿坏了，赶紧补食物")
		elif hg < 80.0:
			u.set_meta("starving", false)
		u.set_meta("hunger", minf(100.0, hg))
		u.set_meta("energy", en)

func _crew_need_text(crew: Array) -> String:
	if crew.is_empty():
		return ""
	var parts: Array = []
	for u in crew:
		parts.append("%s(饥%d/力%d)" % [_prof_name(u), int(float(u.get_meta("hunger", 0.0))), int(float(u.get_meta("energy", 0.0)))])
	return " · ".join(parts)


func _post_job(kind: String) -> String:
	match kind:
		"tower":
			return "guard"
		"kitchen":
			return "cook"
		"clinic":
			return "medic"
		"depot":
			return "depot"
		"lab":
			return "research"
		"farm":
			return "farm"
		"garage":
			return "mechanic"
	return "idle"

func _job_of(u: Node3D) -> String:
	return str(u.get_meta("job", "idle"))

func _job_display(u: Node3D) -> String:
	return str(JOB_NAMES.get(_job_of(u), "无业游民"))

func _is_idle(u: Node3D) -> bool:
	return _job_of(u) == "idle"

func _count_idle() -> int:
	var n := 0
	for u in survivors:
		if is_instance_valid(u) and _job_of(u) == "idle":
			n += 1
	return n

func _find_idle_person() -> Variant:

	for u in survivors:
		if is_instance_valid(u) and _job_of(u) == "idle" and str(u.get_meta("state", "idle")) != "goto" and str(u.get_meta("state", "idle")) != "return":
			return u

	for u in survivors:
		if is_instance_valid(u) and _job_of(u) == "idle":
			return u
	return null

func _no_idle_toast() -> void :
	_toast("无空闲人员，先撤下其他人或招募无业游民")


func _release_to_idle(u: Node3D) -> void :
	if not is_instance_valid(u):
		return

	var old_sq: int = int(u.get_meta("squad", -1))
	if old_sq >= 0 and old_sq < squads.size():
		squads[old_sq].erase(u)
	u.set_meta("st", {})
	u.set_meta("bld", {})
	u.set_meta("towerg", false)
	u.set_meta("job", "idle")
	u.set_meta("squad", -1)
	_set_inside(u, false)
	var home: Vector3 = _home_rally_anchor(u.position)
	u.set_meta("home", home)
	u.set_meta("dest", home)
	u.set_meta("path", _nav_path(u.position, home))
	u.set_meta("pidx", 0)
	u.set_meta("state", "return")


func _evict_building(b: Dictionary) -> void :
	var evicted: Array = []
	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b:
			evicted.append(u)
	for u in evicted:
		var job: String = _job_of(u)
		u.set_meta("bld", {})
		u.set_meta("counted", false)
		if job == "loot":
			_release_to_idle(u)
		else:

			_set_inside(u, false)
			var rad: float = float(b["rad"]) + 2.2
			var outp: Vector3 = b["pos"] + Vector3(rng.randf_range( - rad, rad), 0, rng.randf_range( - rad, rad))
			u.position = outp
			u.set_meta("dest", outp)
			u.set_meta("state", "idle")
			var sq0: int = int(u.get_meta("squad", -1))
			if sq0 >= 0 and sq0 < squad_order.size():
				squad_order[sq0] = "待命"
	b["workers"] = _count_bld_workers(b)

func _set_inside(u: Node3D, on: bool) -> void :

	u.set_meta("inside", on)
	u.visible = not on

func _nearest_unit(pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var d := Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best

func _unit_at(w: Vector3, max_d := 2.4) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in survivors:
		if not is_instance_valid(u):
			continue
		var d := Vector2(u.position.x - w.x, u.position.z - w.z).length()
		if d < bd:
			bd = d
			best = u
	return best

func _count_bld_workers(b: Dictionary) -> int:

	var n := 0
	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b and (bool(u.get_meta("inside", false)) or str(u.get_meta("state", "")) == "work"):
			n += 1
	return n

func _assign_worker(b: Dictionary) -> bool:
	var role: String = str(b.get("role", ""))

	if role == "" and b["stock"] <= 0.0:
		_toast("这栋楼已经被搬空")
		return false
	var pick: Variant = _find_idle_person()
	if pick == null:
		_no_idle_toast()
		return false
	var job: String = _post_job(role) if role != "" else "loot"
	var u: Node3D = pick
	_send_worker(b, u, job)
	var match_txt: String = "对口" if _job_prof_bonus(job, _prof_of(u)) > 1.0 else "不对口"
	_toast("%s +1 · %s（%s，效率 %d%%）" % [str(JOB_NAMES.get(job, "工人")), _prof_name(u), match_txt, int(_unit_eff(u) * 100.0)])
	return true

func _send_worker(b: Dictionary, u: Node3D, job: String) -> void :
	u.set_meta("bld", b)
	u.set_meta("st", {})
	u.set_meta("job", job)
	u.set_meta("state", "goto")
	u.set_meta("inside", false)
	u.set_meta("counted", false)
	var rad: float = float(b["rad"]) + 1.4
	var d: Vector3 = Vector3(b["pos"].x + rng.randf_range( - rad, rad), 0, b["pos"].z + rng.randf_range( - rad, rad))
	u.set_meta("dest", d)
	u.set_meta("path", _nav_path(u.position, d))
	u.set_meta("pidx", 0)
	b["workers"] = _count_bld_workers(b)


func _release_worker(b: Dictionary) -> void :
	var to_release: Array = []
	for u in survivors:
		if is_instance_valid(u) and u.get_meta("bld", {}) == b:
			to_release.append(u)
	for u in to_release:
		_release_to_idle(u)
	b["workers"] = _count_bld_workers(b)



func _near_point(target: Vector3, from_pos: Vector3, gap: float) -> Vector3:
	var d := Vector2(from_pos.x - target.x, from_pos.z - target.z)
	if d.length() < 0.01:
		d = Vector2(0.0, 1.0)
	d = d.normalized()
	return Vector3(target.x + d.x * gap, 0.0, target.z + d.y * gap)


func _scav_tick(dt: float) -> void :
	for b in buildings:
		if float(b.get("demo", 0.0)) > 0.0:
			continue
		var workers: Array = []
		for u in survivors:
			if not is_instance_valid(u):
				continue
			if bool(u.get_meta("inside", false)) and u.get_meta("bld", {}) == b and str(u.get_meta("state", "")) == "work":
				workers.append(u)
		var rw: int = workers.size()
		if rw != int(b["workers"]):
			b["workers"] = rw
		if rw <= 0:
			continue
		var mult: float = 0.8 if int(b["prio"]) == 0 else (1.0 if int(b["prio"]) == 1 else 1.5)
		# 《无感染区》那套：楼里的东西不是一打开全都摆在你面前，得有人进去"搜"。
		# 搜一格露一格：进度到多少，最多就搬走同等比例的物资。
		var sp: float = float(b.get("search", 0.0))
		if float(b["stock"]) > 0.0 and sp < 1.0:
			sp = minf(1.0, sp + 0.011 * mult * float(rw) * dt)
			b["search"] = sp
		var cap_n: float = float(b.get("stock_max", 0.0))
		var revealed: int = int(floor(cap_n * sp))
		var carried: int = int(round(cap_n - float(b["stock"])))
		var avail: int = revealed - carried
		if avail <= 0:
			# 已经搜出来的都搬空了：搜完的楼要先把背上的货送回仓，
			# 不然后面直接 continue 会让人扛着货永远卡在楼里
			if sp >= 1.0:
				var carry_any: Array = []
				for u2 in workers:
					if int(u2.get_meta("carry_n", 0)) > 0:
						carry_any.append(u2)
				if not carry_any.is_empty():
					_start_haulback(carry_any, b, true)
			continue
		var per_rate: float = 0.7 * mult
		for u in workers:
			if int(u.get_meta("carry_n", 0)) >= CARRY_MAX:
				continue
			var acc: float = float(u.get_meta("loot_acc", 0.0)) + per_rate * dt
			while acc >= 1.0 and avail > 0 and int(u.get_meta("carry_n", 0)) < CARRY_MAX:
				acc -= 1.0
				var kind: String = str(u.get_meta("carry_kind", ""))
				if kind == "":
					kind = _pick_loot(b.get("loot", {}))
					u.set_meta("carry_kind", kind)
				u.set_meta("carry_n", int(u.get_meta("carry_n", 0)) + 1)
				b["stock"] = float(b["stock"]) - 1.0
				var tk: Dictionary = b.get("taken", {})
				tk[kind] = int(tk.get(kind, 0)) + 1
				b["taken"] = tk
				avail -= 1
			u.set_meta("loot_acc", acc)
		var all_full := true
		for u in workers:
			if int(u.get_meta("carry_n", 0)) < CARRY_MAX:
				all_full = false
				break
		if all_full:
			_start_haulback(workers, b, float(b["stock"]) <= 0.0)
		elif float(b["stock"]) <= 0.0:
			_start_haulback(workers, b, true)


func _start_haulback(workers: Array, b: Dictionary, final: bool) -> void :
	var use_veh: Dictionary = {}
	for u in workers:
		var ht0: Dictionary = u.get_meta("haul_target", {})
		if ht0.has("veh"):
			use_veh = ht0["veh"]
			break
	for u in workers:
		_set_inside(u, false)
		u.set_meta("bld", {})
		u.set_meta("haul_bld", b)
		u.set_meta("haul_final", final)
		var out: Vector3 = _bld_outside_point(b, u.position)
		u.position = out
		var dp: Vector3
		if not use_veh.is_empty():
			u.set_meta("haul_target", {"veh": use_veh})
			dp = _near_point(use_veh["node"].position, out, 3.2)
		else:
			var store: Dictionary = _nearest_storage(out)
			u.set_meta("haul_target", {"bld": store})
			dp = _bld_outside_point(store, out)
		u.set_meta("dest", dp)
		u.set_meta("path", _nav_path(out, dp))
		u.set_meta("pidx", 0)
		u.set_meta("state", "haulback")
		_refresh_carry_box(u)
	b["workers"] = _count_bld_workers(b)
	var si := -1
	if workers.size() > 0:
		si = int(workers[0].get_meta("squad", -1))
	if si >= 0 and si < squad_order.size():
		squad_order[si] = "搬运中"
	if final:
		_toast("这栋楼被搬空了")


func _on_haul_arrive(u: Node3D) -> void :
	var ht: Dictionary = u.get_meta("haul_target", {})
	var b: Dictionary = u.get_meta("haul_bld", {})
	var final: bool = bool(u.get_meta("haul_final", false))
	if ht.has("veh"):
		var v: Dictionary = ht["veh"]
		_put_carry_into_vehicle(u, v)
		_after_vehicle_unload(u, v)
		return
	_unit_deposit_carry(u)
	if final or b.is_empty() or float(b.get("stock", 0.0)) <= 0.0:
		u.set_meta("haul_bld", {})
		u.set_meta("haul_target", {})
		u.set_meta("state", "idle")
		var si := int(u.get_meta("squad", -1))
		if si >= 0 and si < squad_order.size():
			squad_order[si] = "待命"
	else:
		_begin_haulreturn(u, b)


func _begin_haulreturn(u: Node3D, b: Dictionary) -> void :
	var out: Vector3 = _bld_outside_point(b, u.position)
	u.set_meta("dest", out)
	u.set_meta("path", _nav_path(u.position, out))
	u.set_meta("pidx", 0)
	u.set_meta("state", "haulreturn")
	var si := int(u.get_meta("squad", -1))
	if si >= 0 and si < squad_order.size():
		squad_order[si] = "返回搜刮"


func _on_haul_return(u: Node3D) -> void :
	var b: Dictionary = u.get_meta("haul_bld", {})
	if b.is_empty() or float(b.get("stock", 0.0)) <= 0.0:
		u.set_meta("haul_bld", {})
		u.set_meta("haul_target", {})
		u.set_meta("state", "idle")
		_set_inside(u, false)
		return
	u.position = b["pos"]
	u.set_meta("bld", b)
	u.set_meta("state", "work")
	_set_inside(u, true)
	b["workers"] = _count_bld_workers(b)


func _put_carry_into_vehicle(u: Node3D, v: Dictionary) -> void :
	var kind: String = str(u.get_meta("carry_kind", ""))
	var n: int = int(u.get_meta("carry_n", 0))
	if kind != "" and n > 0:
		var space: int = int(v["cargo_max"]) - int(v["cargo_n"])
		var putn: int = min(n, max(0, space))
		if putn > 0:
			v["cargo"][kind] = int(v["cargo"].get(kind, 0)) + putn
			v["cargo_n"] = int(v["cargo_n"]) + putn
		var remain: int = n - putn
		u.set_meta("carry_n", remain)
		if remain <= 0:
			u.set_meta("carry_kind", "")
	u.set_meta("loot_acc", 0.0)
	_refresh_carry_box(u)


func _survivors_tick(delta: float, raw: float) -> void :
	_needs_tick(delta)
	var lost: Array = []
	for s in survivors:
		if not is_instance_valid(s):
			lost.append(s)
			continue
		var hp: float = float(s.get_meta("hp", UNIT_HP))
		if hp <= 0.0:
			_damage_effect(s.position)
			_toast("一名幸存者倒下了")
			var wb: Dictionary = s.get_meta("bld", {})
			if not wb.is_empty() and int(wb.get("workers", 0)) > 0:
				wb["workers"] = int(wb["workers"]) - 1
			s.queue_free()
			lost.append(s)
			continue
		var st: String = s.get_meta("state", "idle")
		var dest: Vector3 = s.get_meta("dest", s.position) as Vector3
		if st == "goto" or st == "move" or st == "return" or st == "haulback" or st == "haulreturn" or st == "to_board":
			var aim2: Vector3 = dest
			var path: Array = s.get_meta("path", [])
			var pidx: int = int(s.get_meta("pidx", 0))
			if path.size() > 0 and pidx < path.size():
				aim2 = path[pidx]
				if Vector2(aim2.x - s.position.x, aim2.z - s.position.z).length() <= 0.8:
					pidx += 1
					s.set_meta("pidx", pidx)
					aim2 = dest if pidx >= path.size() else path[pidx]
			var dv := Vector3(aim2.x - s.position.x, 0, aim2.z - s.position.z)
			var arrive := 1.2 if st == "move" else 2.0
			var dist_to_dest: float = Vector2(dest.x - s.position.x, dest.z - s.position.z).length()
			var final_dest: bool = dist_to_dest <= arrive

			if not final_dest and st == "goto" and pidx >= path.size() - 1 and dist_to_dest <= 8.0:
				final_dest = true

			var stuck_t: float = float(s.get_meta("stuck_t", 0.0))
			if not final_dest:
				var spd_mul: float = 0.62 if bool(s.get_meta("injured", false)) else 1.0
				var npv: Vector3 = s.position + dv.normalized() * UNIT_SPEED * spd_mul * delta
				npv = _avoid_buildings(npv)
				npv = _slide_walls(npv, 0.7)
				if npv.distance_to(s.position) < UNIT_SPEED * delta * 0.35:
					stuck_t += delta
				else:
					stuck_t = 0.0
				s.set_meta("stuck_t", stuck_t)
				if stuck_t > 1.2:
					if pidx < path.size() - 1:

						pidx += 1
						s.set_meta("pidx", pidx)
						s.set_meta("stuck_t", 0.0)
					else:
						# 到最后一段还被卡住（多半是走到楼角/墙角）→ 重新算一条路，别直接判到达
						var unp2 := _unstick_pos(s.position)
						if unp2 != s.position:
							s.position = unp2
						var rp: Array = _nav_path(s.position, dest)
						if rp.size() > 1:
							s.set_meta("path", rp)
							s.set_meta("pidx", 0)
							s.set_meta("stuck_t", 0.0)
						else:
							final_dest = true
				if not final_dest:
					s.position = npv
					var dirv := dv.normalized()
					s.rotation.y = atan2(dirv.x, dirv.z)
			if final_dest:
				s.set_meta("stuck_t", 0.0)
				if st == "haulback":
					_on_haul_arrive(s)
				elif st == "haulreturn":
					_on_haul_return(s)
				elif st == "to_board":
					var pv: Dictionary = s.get_meta("pending_veh", {})
					s.set_meta("pending_veh", {})
					_do_board(s, pv)
				elif st == "goto":
					var bd2: Dictionary = s.get_meta("bld", {})
					var sd2: Dictionary = s.get_meta("st", {})
					if bool(s.get_meta("stationing", false)):

						s.set_meta("stationing", false)
						s.set_meta("state", "guard")
						_set_inside(s, true)
					elif not sd2.is_empty():
						s.set_meta("state", "work")
					elif bd2.is_empty():
						s.set_meta("state", "idle")
					else:
						s.set_meta("state", "work")
						_set_inside(s, true)
					if not bd2.is_empty():
						bd2["workers"] = _count_bld_workers(bd2)
				else:
					s.set_meta("state", "idle")
					_set_inside(s, false)
		elif st == "work":

			pass

		var cd: float = float(s.get_meta("cd", 0.0)) - delta
		if cd <= 0.0:
			cd = 0.0
			var wsi: int = int(s.get_meta("squad", -1))
			var wkey2: String = _squad_wkey(wsi)
			var wd2: Dictionary = _wpn(wkey2)
			var need_ammo: int = int(wd2["ammo"])
			if ammo >= need_ammo and need_ammo > 0:
				var tgt := _nearest_zombie(s.position, float(wd2["rng"]))
				if not tgt.is_empty():
					var mult := 1.0
					if bool(s.get_meta("inside", false)):
						mult = 1.5
						var bb: Dictionary = s.get_meta("bld", {})
						if not bb.is_empty():
							mult *= _squad_cross(bb, s)
					var wm: float = _unit_eff(s)
					tgt["hp"] -= float(wd2["dmg"]) * mult * wm
					ammo = max(0, ammo - need_ammo)
					cd = float(wd2["cd"])
					tgt["flash"] = 0.2
					_beam(s.position + Vector3(0, 1.6, 0), tgt["n"].position + Vector3(0, 1.1, 0))
					_play_sfx(SFX_SHOT, -12.0)
				elif ammo <= 0:
					# 没子弹贴身就抡枪托
					var tgt2 := _nearest_zombie(s.position, 2.6)
					if not tgt2.is_empty():
						tgt2["hp"] -= 12.0 * _unit_eff(s)
						cd = 0.9
		s.set_meta("cd", cd)
	for s in lost:
		survivors.erase(s)
		if selected_units.has(s):
			selected_units.erase(s)
		for q in squads:
			if q.has(s):
				q.erase(s)

func _beam(from: Vector3, to: Vector3) -> void :
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var blen := from.distance_to(to)
	if blen < 0.1:
		return
	bm.size = Vector3(0.09, 0.09, blen)
	mi.mesh = bm
	mi.material_override = mat(Color(1.0, 0.9, 0.4), 3.0)
	fx_root.add_child(mi)
	mi.position = (from + to) * 0.5
	if mi.position.distance_to(to) > 0.01:
		mi.look_at(to, Vector3.UP)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.1)
	tw.tween_callback(mi.queue_free)

func _damage_effect(pos: Vector3) -> void :
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	mi.mesh = sm
	mi.material_override = mat(Color(0.9, 0.25, 0.2), 2.0)
	fx_root.add_child(mi)
	mi.position = pos + Vector3(0, 0.8, 0)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(2.6, 2.6, 2.6), 0.35)
	tw.parallel().tween_property(mi, "transparency", 1.0, 0.35)
	tw.tween_callback(mi.queue_free)




func _unhandled_input(event: InputEvent) -> void :
	if phase == "over":
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.keycode == KEY_BACK):
		_handle_back()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position
			if fingers.size() == 1:
				touch_start = event.position
				touch_pos = event.position
				touch_time = 0.0
				dragging = false
				pan_vel = Vector2.ZERO
				cam_fly_active = false
				cam_trans_active = false
				last_drag_pos = event.position
				last_drag_time = Time.get_ticks_msec() / 1000.0
			elif fingers.size() == 2:
				pinch_last = _finger_dist()
				pinch_mid_last = _finger_mid()
				pan_vel = Vector2.ZERO
				cam_fly_active = false
				cam_trans_active = false
		else:
			if fingers.size() == 1 and not dragging and touch_time < 0.45:
				_handle_tap(event.position)
			fingers.erase(event.index)
			if fingers.size() == 0:
				dragging = false
	elif event is InputEventScreenDrag:
		fingers[event.index] = event.position
		if fingers.size() >= 2:
			var d := _finger_dist()
			if pinch_last > 0.0 and d > 0.0:
				cam_dist = clamp(cam_dist * (pinch_last / d), ZOOM_MIN, cam_zoom_max)

			var mid_now: Vector2 = _finger_mid()
			var mrel: Vector2 = mid_now - pinch_mid_last
			if mrel.length() > 0.0:
				var mdw: Vector2 = Vector2(mrel.x * cam_dist * 0.0016, mrel.y * cam_dist * 0.0016)
				var mpd: Vector3 = Vector3( - mdw.x, 0.0, - mdw.y).rotated(Vector3.UP, cam_yaw)
				cam_target.x = clamp(cam_target.x + mpd.x, - cam_pan_limit, cam_pan_limit)
				cam_target.z = clamp(cam_target.z + mpd.z, - cam_pan_limit, cam_pan_limit)
			pinch_mid_last = mid_now
			pinch_last = d
			_cam_dirty = true
			dragging = true
		else:
			touch_time += 0.0
			var rel: Vector2 = event.relative
			var drag_slop: float = 6.0 * clampf(get_viewport().get_visible_rect().size.y / 720.0, 0.6, 3.0)
			if rel.length() > drag_slop:
				dragging = true
			if build_mode and build_choice != "":
				_ghost_at(_screen_to_world(event.position))
			else:
				var dw: Vector2 = Vector2(rel.x * cam_dist * 0.0016, rel.y * cam_dist * 0.0016)

				var pan_delta: Vector3 = Vector3( - dw.x, 0.0, - dw.y).rotated(Vector3.UP, cam_yaw)
				cam_target.x += pan_delta.x
				cam_target.z += pan_delta.z
				var now_t: float = Time.get_ticks_msec() / 1000.0
				var edt: float = max(0.008, now_t - last_drag_time)
				var inst: Vector2 = Vector2( - dw.x / edt, - dw.y / edt)
				pan_vel = pan_vel.lerp(inst, 0.55)
				last_drag_pos = event.position
				last_drag_time = now_t
				cam_target.x = clamp(cam_target.x, - cam_pan_limit, cam_pan_limit)
				cam_target.z = clamp(cam_target.z, - cam_pan_limit, cam_pan_limit)
				_cam_dirty = true

func _handle_back() -> void :
	if settings_panel.visible:
		_close_settings()
	elif pick_panel != null and pick_panel.visible:
		pick_panel.visible = false
		_show_menu()
		_show_menu()
	elif pause_panel.visible:
		_close_pause()
	elif phase == "game":
		_open_pause()
	elif phase == "menu":
		get_tree().quit()

func _finger_dist() -> float:
	if fingers.size() < 2:
		return 0.0
	var keys := fingers.keys()
	var a: Vector2 = fingers[keys[0]]
	var b: Vector2 = fingers[keys[1]]
	return a.distance_to(b)

func _finger_mid() -> Vector2:
	if fingers.size() < 2:
		return Vector2.ZERO
	var keys := fingers.keys()
	return (fingers[keys[0]] + fingers[keys[1]]) * 0.5

func _screen_to_world(sp: Vector2) -> Vector3:
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	if abs(d.y) < 0.0001:
		return Vector3.ZERO
	var t := - o.y / d.y
	return o + d * t

func _building_at(w: Vector3, max_d := 1.2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 99.0
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var d: float = max(0.0, Vector2(bp.x - w.x, bp.z - w.z).length() - float(b["rad"]))
		if d < max_d and d < bd:
			bd = d
			best = b
	return best


func _cross2(vx: float, vy: float, wx: float, wy: float) -> float:
	return vx * wy - vy * wx

func _point_in_polygon(p: Vector2, poly: Array) -> bool:
	var inside := false
	var n := poly.size()
	var j := n - 1
	for i in range(n):
		var pi: Vector2 = poly[i]
		var pj: Vector2 = poly[j]
		if ((pi.y > p.y) != (pj.y > p.y)) and (p.x < (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x):
			inside = not inside
		j = i
	return inside


func _ray_prism(origin: Vector3, dir: Vector3, world_poly: Array, h: float) -> float:
	var best := INF
	var n := world_poly.size()
	for k in range(n):
		var a: Vector2 = world_poly[k]
		var b: Vector2 = world_poly[(k + 1) % n]
		var e: Vector2 = b - a
		var denom: float = _cross2(dir.x, dir.z, e.x, e.y)
		if absf(denom) < 1e-08:
			continue
		var ao: Vector2 = a - Vector2(origin.x, origin.z)
		var t: float = _cross2(ao.x, ao.y, e.x, e.y) / denom
		var s: float = _cross2(ao.x, ao.y, dir.x, dir.z) / denom
		if t < 0.0 or s < 0.0 or s > 1.0:
			continue
		var y: float = origin.y + t * dir.y
		if y >= -0.05 and y <= h + 0.05:
			best = min(best, t)

	if dir.y < -1e-09:
		var tt: float = (h - origin.y) / dir.y
		if tt >= 0.0:
			var p := origin + dir * tt
			if _point_in_polygon(Vector2(p.x, p.z), world_poly):
				best = min(best, tt)
	return best


func _ray_aabb(origin: Vector3, dir: Vector3, center: Vector3, half: Vector3) -> float:
	var lo := center - half
	var hi := center + half
	var tmin := 0.0
	var tmax := INF
	for ax in range(3):
		var oa: float = origin[ax]
		var da: float = dir[ax]
		if absf(da) < 1e-09:
			if oa < lo[ax] or oa > hi[ax]:
				return INF
		else:
			var t1: float = (lo[ax] - oa) / da
			var t2: float = (hi[ax] - oa) / da
			var tl: float = min(t1, t2)
			var th: float = max(t1, t2)
			tmin = max(tmin, tl)
			tmax = min(tmax, th)
	if tmax < tmin:
		return INF
	return tmin

func _collect_mesh_instances(nd: Node, out: Array) -> void :
	if nd is MeshInstance3D:
		out.append(nd)
	for ch in nd.get_children():
		_collect_mesh_instances(ch, out)


func _global_aabb(nd: Node3D) -> AABB:
	var mis: Array = []
	_collect_mesh_instances(nd, mis)
	if mis.is_empty():
		return AABB()
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3( - INF, - INF, - INF)
	for mi in mis:
		var xform: Transform3D = mi.global_transform
		var ab: AABB = mi.get_aabb()
		for cx in [ab.position.x, ab.end.x]:
			for cy in [ab.position.y, ab.end.y]:
				for cz in [ab.position.z, ab.end.z]:
					var w: Vector3 = xform * Vector3(cx, cy, cz)
					mn = mn.min(w)
					mx = mx.max(w)
	return AABB(mn, mx - mn)


func _pick_3d(sp: Vector2) -> Dictionary:
	var origin: Vector3 = cam.project_ray_origin(sp)
	var dir: Vector3 = cam.project_ray_normal(sp)
	var best_t := INF
	var kind := "none"
	var res: Dictionary = {}

	# 标识是“屏幕上固定大小”的贴片，拾取半径必须按像素算；
	# 早先用 2.3 米投影，镜头一拉远半径就缩得点不动，点空后射线穿过去点到楼
	var vp_px: Vector2 = get_viewport().get_visible_rect().size
	var upx: float = clampf(vp_px.y / 720.0, 0.6, 3.0)
	var tap_r: float = 34.0 * upx
	for i in range(5):
		if squad_markers[i].visible:
			var c: Vector3 = squad_markers[i].global_position
			var csc: Vector2 = cam.unproject_position(c)
			var rsc: Vector2 = cam.unproject_position(c + cam.global_transform.basis.x * 2.3)
			var srad: float = maxf(csc.distance_to(rsc), tap_r)
			if sp.distance_to(csc) <= srad:
				return {"i": i, "kind": "squad", "ground": _screen_to_world(sp)}

	for v in vehicles:
		var cmk: Node3D = v.get("marker", null)
		if cmk == null or not cmk.visible:
			continue
		var cc: Vector3 = cmk.global_position
		var vsc: Vector2 = cam.unproject_position(cc)
		var vrsc: Vector2 = cam.unproject_position(cc + cam.global_transform.basis.x * 2.3)
		var vsrad: float = maxf(vsc.distance_to(vrsc), tap_r)
		if sp.distance_to(vsc) <= vsrad:
			return {"v": v, "kind": "vehicle", "ground": _screen_to_world(sp)}

	for wg in wanderers:
		var tw: float = _ray_aabb(origin, dir, wg["pos"] + Vector3(0, 1.3, 0), Vector3(1.1, 1.4, 1.1))
		if tw < best_t:
			best_t = tw
			kind = "wander"
			res = {"w": wg}

	for v in vehicles:
		var va: AABB = _global_aabb(v["node"])
		if va.size != Vector3.ZERO:
			var tv: float = _ray_aabb(origin, dir, va.get_center(), va.size * 0.5)
			if tv < best_t:
				best_t = tv
				kind = "vehicle"
				res = {"v": v}

	for st in structures:
		if not is_instance_valid(st["node"]):
			continue
		var sa: AABB = _global_aabb(st["node"])
		if sa.size != Vector3.ZERO:
			var ts: float = _ray_aabb(origin, dir, sa.get_center(), sa.size * 0.5)
			if ts < best_t:
				best_t = ts
				kind = "structure"
				res = {"st": st}

	for t in towers:
		if not is_instance_valid(t["node"]):
			continue
		var ta: AABB = _global_aabb(t["node"])
		if ta.size != Vector3.ZERO:
			var tt: float = _ray_aabb(origin, dir, ta.get_center(), ta.size * 0.5)
			if tt < best_t:
				best_t = tt
				kind = "tower"
				res = {"t": t}

	# 对方的设施只做只读查询（本地人点不着、也不能下命令）
	if remote_structs.size() > 0 and remote_root != null and is_instance_valid(remote_root):
		for ri in range(remote_structs.size()):
			var rn2: Node3D = remote_structs[ri]
			if not is_instance_valid(rn2):
				continue
			var ra2: AABB = _global_aabb(rn2)
			if ra2.size != Vector3.ZERO:
				var tr2: float = _ray_aabb(origin, dir, ra2.get_center(), ra2.size * 0.5)
				if tr2 < best_t:
					best_t = tr2
					kind = "rstruct"
					res = {"rk": str(rn2.get_meta("k", ""))}

	# 原来这里对全城 3600+ 栋楼逐个做多边形射线求交，一次点击要几十毫秒（手机上就是"点了没反应/卡一下"）。
	# 现在先沿"屏幕射线在地面的走廊"查空间网格，只对走廊附近的几十栋做精确求交。
	var cand: Dictionary = {}
	var gw: Vector3 = _screen_to_world(sp)
	var gdir := Vector2(dir.x, dir.z)
	if gdir.length() < 0.001:
		gdir = Vector2(0.0, -1.0)
	gdir = gdir.normalized()
	for si in range(9):
		var off: float = - 96.0 + 12.0 * float(si)
		var sp2: Vector3 = gw + Vector3(gdir.x * off, 0.0, gdir.y * off)
		for bq in _bld_query(sp2, 9.0):
			var idq: int = int(bq.get("id", -1))
			cand[idq] = bq
	if cand.is_empty():
		for bq2 in _bld_query(gw, 14.0):
			cand[int(bq2.get("id", -1))] = bq2
	for b in cand.values():
		var tb2: float = INF
		if b.has("poly"):
			var wp2: Array = []
			for lp in b["poly"]:
				wp2.append(Vector2(lp.x + b["pos"].x, lp.y + b["pos"].z))
			tb2 = _ray_prism(origin, dir, wp2, float(b["h"]))
		else:
			var rad2: float = float(b["rad"])
			tb2 = _ray_aabb(origin, dir, b["pos"] + Vector3(0, float(b["h"]) * 0.5, 0), Vector3(rad2, float(b["h"]) * 0.5, rad2))
		if tb2 < best_t:
			best_t = tb2
			kind = "building"
			res = {"b": b}

	for u in survivors:
		if not is_instance_valid(u):
			continue
		var tu: float = _ray_aabb(origin, dir, u.position + Vector3(0, 1.4, 0), Vector3(0.7, 1.5, 0.7))
		if tu < best_t:
			best_t = tu
			kind = "unit"
			res = {"u": u}
	res["kind"] = kind
	res["ground"] = _screen_to_world(sp)
	return res

func _tap_ripple(pos: Vector3, col: Color) -> void:
	# 点地板的即时反馈：一圈向外扩散的波纹（IFZ 那种"下指令"的手感）
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.62
	tm.rings = 24
	tm.ring_segments = 6
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r, col.g, col.b, 0.85)
	m.no_depth_test = false
	mi.material_override = m
	mi.rotation_degrees = Vector3(90, 0, 0)
	mi.position = Vector3(pos.x, 0.16, pos.z)
	world_root.add_child(mi)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(5.2, 5.2, 5.2), 0.55).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.55)
	tw.tween_property(mi, "position:y", 0.05, 0.55)
	tw.chain().tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)


func _order_move(w: Vector3) -> void :

	# 点在水面上：自动改成"到最近岸边"，并说明原因；以前是默默走过去停住，像卡死
	if _in_river(w):
		var cxr: float = _river_cx(w.z)
		var half: float = _river_w(w.z) * 0.5 + 1.1
		var side: float = 1.0 if w.x >= cxr else - 1.0
		w = Vector3(cxr + half * side, 0.0, w.z)
		_toast("那是河，只能走到岸边")

	_tap_ripple(w, Color(0.55, 1.0, 0.72))
	if nav_bits.size() == nav_n * nav_n:
		var cg0 := _nav_wc(w)
		if _nav_b(cg0):
			var cg1: Vector2i = _nav_snap(cg0)
			if cg1 != cg0:
				w = _nav_cw(cg1)

	var groups := {}
	var order_keys: Array = []
	var touched: Array = []
	for u in selected_units:
		if not is_instance_valid(u):
			continue

		_unit_deposit_carry(u)
		u.set_meta("haul_bld", {})
		u.set_meta("haul_target", {})
		u.set_meta("haul_final", false)
		u.set_meta("pending_veh", {})
		var ob: Dictionary = u.get_meta("bld", {})
		if not ob.is_empty() and not touched.has(ob):
			touched.append(ob)
		_set_inside(u, false)
		u.set_meta("stationing", false)
		u.set_meta("st", {})
		u.set_meta("bld", {})
		var si: int = int(u.get_meta("squad", -1))
		if not groups.has(si):
			groups[si] = []
			order_keys.append(si)
		groups[si].append(u)

	for ob in touched:
		ob["workers"] = _count_bld_workers(ob)
	var gi := 0
	for si in order_keys:
		var a: float = TAU * float(gi) / max(1.0, float(order_keys.size()))
		var tgt := Vector3(w.x + cos(a) * 1.6, 0.0, w.z + sin(a) * 1.6)
		_start_convoy(groups[si], tgt, "idle", {})
		gi += 1
	_toast("移动指令：%d 人" % selected_units.size())

func _order_scavenge(b: Dictionary) -> void :
	if OS.has_environment("LANTEST"):
		print("LANTEST scav goto id=", _lan_bid(b), " blocked=", _lan_blocked_bld(b), " cd=", float(b["cd"]), " busy=", b["busy"], " sel=", selected_units.size())
	if bool(b.get("breached", false)):
		_toast("这栋楼门窗已被冲破，进不去了")
		return
	if _sec_locked(b["pos"]):
		_toast("这片街区还在感染区里，先清掉附近的丧尸")
		return
	if _lan_blocked_bld(b):
		return
	if b["cd"] > 0.0:
		_toast("这栋楼刚被搜空，%d 秒后再来" % int(b["cd"]))
		return
	if b["busy"]:
		_toast("已经有人在这栋楼里搜刮")
		return
	if _lan_is() and _lan_peer_id() > 0:
		net_lock.rpc_id(_lan_peer_id(), _lan_bid(b))

	var bp: Vector3 = b["pos"]
	var rad: float = float(b["rad"]) + 1.6
	var centroid2 := Vector3.ZERO
	var nn := 0
	for u in selected_units:
		if is_instance_valid(u):
			centroid2 += u.position
			nn += 1
	if nn > 0:
		centroid2 /= float(nn)
	var out_dir := Vector2(centroid2.x - bp.x, centroid2.z - bp.z)
	if out_dir.length() < 0.01:
		out_dir = Vector2(0.0, 1.0)
	out_dir = out_dir.normalized()
	var p := Vector3(bp.x + out_dir.x * rad, 0.0, bp.z + out_dir.y * rad)
	var touched: Array = []
	for u in selected_units:
		if is_instance_valid(u):

			_unit_deposit_carry(u)
			u.set_meta("haul_bld", {})
			u.set_meta("haul_target", {})
			u.set_meta("haul_final", false)
			u.set_meta("pending_veh", {})
			var ob: Dictionary = u.get_meta("bld", {})
			if not ob.is_empty() and not touched.has(ob):
				touched.append(ob)
			_set_inside(u, false)
			u.set_meta("stationing", false)
			u.set_meta("st", {})
			u.set_meta("bld", b)
			u.set_meta("inside", false)
			u.set_meta("counted", false)
	for ob in touched:
		ob["workers"] = _count_bld_workers(ob)
	_start_convoy(selected_units, p, "bld", b)
	_toast("派 %d 人搜刮这栋楼" % selected_units.size())

func _handle_tap(sp: Vector2) -> void :
	var pk := _pick_3d(sp)
	var w: Vector3 = pk["ground"]
	if phase == "pick":
		if pk["kind"] == "building":
			_choose_hq(pk["b"])
			return
		_toast("点击任意一栋建筑作为总部")
		return
	if build_mode:
		_place_selected(w)
		return

	var rv: Dictionary = _riding_vehicle_of(selected_units)
	if not rv.is_empty():
		match pk["kind"]:
			"building":
				var bb: Dictionary = pk["b"]
				if float(bb["stock"]) > 0.0:
					_start_veh_mission(rv, bb)
				else:
					_toast("这栋楼已经搬空了")
			"vehicle":
				_order_board_vehicle(pk["v"])
			_:

				selected_vehicle = rv
				_order_vehicle_move(w)
		return

	if selected_units.is_empty() and not selected_vehicle.is_empty() and pk["kind"] != "vehicle":
		_order_vehicle_move(w)
		return
	match pk["kind"]:
		"squad":
			# 只有真的叠成一摞才“第一下只展开”；独立一张点一下就直接选中
			if _col_is_compact(pk["i"]) and _col_count(pk["i"]) > 1:
				_expand_col(pk["i"])
			else:
				_toggle_squad(pk["i"])
		"wander":
			_open_wander(pk["w"])
		"vehicle":
			_order_board_vehicle(pk["v"])
		"structure":
			_open_struct(pk["st"])
		"tower":
			_open_tower(pk["t"])
		"rstruct":
			_open_ro_panel("对方 · " + _struct_display_name(str(pk.get("rk", ""))), "对方建造的设施，只能查看")
		"building":
			if not selected_units.is_empty():
				var bb2: Dictionary = pk["b"]
				if float(bb2["stock"]) > 0.0:
					_squad_enter(bb2)
				else:

					_squad_station(bb2)
			else:

				if not focus_bld.is_empty() and focus_bld == pk["b"]:
					_close_bld()
				else:
					_open_bld(pk["b"])
		_:
			if not selected_units.is_empty():
				_order_move(w)
			else:
				_toast("点幸存者选中 · 点建筑搜刮 · 点地面移动")


const BUILD_DEFS := {
	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "time": 16.0, "desc": "自动开火，压制夜袭"}, 
	"wall_wire": {"name": "铁丝网", "scrap": 0, "wood": 6, "time": 5.0, "desc": "最便宜，只能挡几步", "hp": 120.0}, 
	"wall": {"name": "木栅栏", "scrap": 0, "wood": 15, "time": 7.0, "desc": "便宜耐啃，前期主力", "hp": 400.0}, 
	"gate": {"name": "木门", "scrap": 15, "wood": 25, "time": 12.0, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0}, 
	"wall_metal": {"name": "金属墙", "scrap": 25, "wood": 10, "time": 10.0, "desc": "铁皮加固，耐久翻倍", "hp": 900.0}, 
	"wall_brick": {"name": "砖墙", "scrap": 40, "wood": 20, "time": 16.0, "desc": "最抗啃的普通墙", "hp": 1600.0}, 
	"gate_fort": {"name": "要塞门", "scrap": 60, "wood": 40, "time": 24.0, "desc": "带塔位的重门，能守六个人", "hp": 3500.0}, 
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "time": 14.0, "desc": "每天 +8 食物，冬天减半"}, 
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "time": 12.0, "desc": "每天 +3 废料 +3 木料"}, 
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "time": 18.0, "desc": "每天 +3 研究，满 100 出疫苗"}, 
	"antenna": {"name": "无线电塔", "scrap": 50, "wood": 20, "time": 20.0, "desc": "每两天广播招一名幸存者", "hp": 400.0}, 
	"garage": {"name": "车库", "scrap": 60, "wood": 25, "time": 20.0, "desc": "造一辆车，可载人快速搜刮", "hp": 800.0}, 
}

const WALL_UPGRADE := ["wall_wire", "wall", "wall_metal", "wall_brick"]
const GATE_UPGRADE := ["gate", "gate_fort"]

func _veh_wheels(car: Node3D, xs: Array, zoff: float, wr: float, wheelc: Color) -> void :
	for wx in xs:
		for wz in [ - zoff, zoff]:
			var wh := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = wr
			cm.bottom_radius = wr
			cm.height = 0.42
			wh.mesh = cm
			wh.rotation_degrees = Vector3(0, 0, 90)
			wh.position = Vector3(wx, wr, wz)
			wh.material_override = mat(wheelc, 0.3)
			car.add_child(wh)


func _build_vehicle_model(car: Node3D, type: String) -> void :
	var spec: Dictionary = VEH_TYPES[type]
	var bodyc: Color = spec["col"]
	var glassc := Color(0.18, 0.24, 0.28)
	var wheelc := Color(0.12, 0.12, 0.13)
	var lightc := Color(1.0, 0.92, 0.55)
	match type:
		"sedan":
			box(car, Vector3(3.7, 0.62, 1.7), Vector3(0, 0.62, 0), bodyc, 0.0, 1)
			box(car, Vector3(1.7, 0.55, 1.45), Vector3(-0.25, 1.12, 0), glassc, 0.25)
			_veh_wheels(car, [-1.45, 1.45], 0.92, 0.36, wheelc)
			box(car, Vector3(0.18, 0.18, 0.32), Vector3(1.82, 0.62, 0.55), lightc, 0.8)
			box(car, Vector3(0.18, 0.18, 0.32), Vector3(1.82, 0.62, -0.55), lightc, 0.8)
		"pickup":
			box(car, Vector3(3.5, 0.78, 1.8), Vector3(0, 0.7, 0), bodyc, 0.0, 1)
			box(car, Vector3(1.5, 0.72, 1.6), Vector3(-0.85, 1.28, 0), glassc, 0.2)
			box(car, Vector3(1.7, 0.45, 0.12), Vector3(0.95, 1.15, 0.88), bodyc, 0.1)
			box(car, Vector3(1.7, 0.45, 0.12), Vector3(0.95, 1.15, -0.88), bodyc, 0.1)
			_veh_wheels(car, [-1.4, 1.4], 1.0, 0.42, wheelc)
			box(car, Vector3(0.2, 0.2, 0.32), Vector3(1.72, 0.72, 0.55), lightc, 0.8)
			box(car, Vector3(0.2, 0.2, 0.32), Vector3(1.72, 0.72, -0.55), lightc, 0.8)
		"van":
			box(car, Vector3(4.3, 1.5, 1.95), Vector3(0, 0.95, 0), bodyc, 0.0, 1)
			box(car, Vector3(1.1, 0.6, 1.6), Vector3(-1.35, 1.5, 0), glassc, 0.25)
			_veh_wheels(car, [-1.65, 1.65], 1.0, 0.42, wheelc)
			box(car, Vector3(0.2, 0.22, 0.34), Vector3(2.12, 0.85, 0.55), lightc, 0.8)
			box(car, Vector3(0.2, 0.22, 0.34), Vector3(2.12, 0.85, -0.55), lightc, 0.8)
		"truck":
			box(car, Vector3(1.7, 1.5, 2.05), Vector3(2.25, 1.0, 0), bodyc, 0.0, 1)
			box(car, Vector3(1.0, 0.6, 1.7), Vector3(2.45, 1.55, 0), glassc, 0.25)
			box(car, Vector3(4.7, 2.1, 2.15), Vector3(-0.95, 1.45, 0), bodyc.darkened(0.12), 0.1)
			_veh_wheels(car, [-1.9, -0.1, 2.3], 1.12, 0.5, wheelc)
			box(car, Vector3(0.2, 0.24, 0.36), Vector3(3.05, 0.85, 0.6), lightc, 0.8)
			box(car, Vector3(0.2, 0.24, 0.36), Vector3(3.05, 0.85, -0.6), lightc, 0.8)
		"armored":
			box(car, Vector3(3.9, 1.15, 2.05), Vector3(0, 0.85, 0), bodyc, 0.0, 1)
			box(car, Vector3(3.4, 0.5, 1.8), Vector3(0.05, 1.5, 0), bodyc.lightened(0.06), 0.2)
			box(car, Vector3(1.3, 0.55, 1.35), Vector3(-0.3, 1.85, 0), bodyc.darkened(0.08), 0.25)
			box(car, Vector3(0.9, 0.18, 0.18), Vector3(0.55, 1.9, 0), bodyc.darkened(0.2), 0.2)
			box(car, Vector3(0.12, 0.3, 1.2), Vector3(-1.85, 1.35, 0), glassc, 0.1)
			_veh_wheels(car, [-1.55, 1.55], 1.1, 0.5, wheelc)
			box(car, Vector3(0.18, 0.2, 0.34), Vector3(1.95, 0.9, 0.6), lightc, 0.7)
			box(car, Vector3(0.18, 0.2, 0.34), Vector3(1.95, 0.9, -0.6), lightc, 0.7)


func _spawn_vehicle(pos: Vector3, type := "pickup") -> void :
	if not VEH_TYPES.has(type):
		type = "pickup"
	var spec: Dictionary = VEH_TYPES[type]
	var car := Node3D.new()
	car.position = pos
	world_root.add_child(car)
	_build_vehicle_model(car, type)
	var hpv: float = float(spec["hp"])
	vehicles.append({
		"node": car, "riders": [], "hp": hpv, "max": hpv, "fuel": float(spec["fuel"]), 
		"path": [], "pidx": 0, "dest": pos, "state": "idle", "dist": 0.0, 
		"cargo": {}, "cargo_n": 0, "on_arrive": "", "mission_sq": -1, 
		"home_bld": {}, "haul_store": {}, 
		"type": type, "speed": float(spec["speed"]), "cargo_max": int(spec["cargo"]), 
		"fper": float(spec["fper"]), "seats": int(spec["seats"]), "ram": float(spec["ram"]), 
		"noise_r": float(spec["noise"]), "noise_cd": 0.0, 
	})

func _vehicle_at(w: Vector3, r: float) -> Dictionary:
	for v in vehicles:
		if Vector2(v["node"].position.x - w.x, v["node"].position.z - w.z).length() < r:
			return v
	return {}


func _vehicle_near(pos: Vector3, r: float) -> Dictionary:
	for v in vehicles:
		if Vector2(v["node"].position.x - pos.x, v["node"].position.z - pos.z).length() < r:
			return v
	return {}


func _open_vehicle(v: Dictionary) -> void :
	selected_vehicle = v
	_select_units([])
	_panel_show(veh_panel)
	_refresh_veh_panel()


func _close_vehicle() -> void :
	veh_panel.visible = false
	selected_vehicle = {}


func _refresh_veh_panel() -> void :
	if not veh_panel.visible or selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	veh_getoff_btn.disabled = int(v["riders"].size()) == 0
	var vtype: String = str(VEH_TYPES.get(str(v.get("type", "pickup")), {}).get("name", "汽车"))
	veh_info.text = "%s · 耐久 %d/%d · 汽油 %d · 车上 %d 人 · 载货 %d/%d" % [vtype, int(v["hp"]), int(v["max"]), int(v["fuel"]), v["riders"].size(), int(v["cargo_n"]), int(v["cargo_max"])]


func _veh_board() -> void :
	if selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	for u in selected_units:
		if is_instance_valid(u):
			v["riders"].append(u)
			u.visible = false
			u.set_meta("state", "riding")
	_toast("%d 人上车" % v["riders"].size())
	_refresh_veh_panel()


func _veh_dismount() -> void :
	if selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	var p: Vector3 = v["node"].position
	var riders: Array = v["riders"].duplicate()
	v["riders"].clear()
	for u in riders:
		if is_instance_valid(u):
			u.visible = true
			u.position = p
			u.set_meta("state", "idle")
			u.set_meta("dest", p)
			u.set_meta("inside", false)

			_unit_deposit_carry(u)
			u.set_meta("haul_target", {})
	v["state"] = "idle"
	v["on_arrive"] = ""
	v["home_bld"] = {}
	v["mission_sq"] = -1
	_toast("全员下车")
	_refresh_veh_panel()


func _veh_repair() -> void :
	if selected_vehicle.is_empty() or scrap < 8:
		_toast("修车要 8 废料")
		return
	var v: Dictionary = selected_vehicle
	scrap -= 8
	v["hp"] = min(float(v["max"]), float(v["hp"]) + float(v["max"]) * 0.3)
	_refresh_veh_panel()


func _order_vehicle_move(w: Vector3) -> void :
	if selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	if v["riders"].size() == 0:
		_toast("车上没人，先点队伍标识上车")
		return
	if int(v["fuel"]) <= 0:
		_toast("没油了，找商队换汽油")
		return
	v["dest"] = w
	v["path"] = _nav_path(v["node"].position, w)
	v["pidx"] = 0
	v["state"] = "move"


func _vehicles_tick(dt: float) -> void :
	for v in vehicles:
		var vstate: String = str(v["state"])
		if vstate != "move" and vstate != "mission":
			continue
		var car: Node3D = v["node"]
		var path: Array = v["path"]
		var pidx: int = int(v["pidx"])
		var aim: Vector3 = v["dest"]
		if path.size() > 0 and pidx < path.size():
			aim = path[pidx]
			if Vector2(aim.x - car.position.x, aim.z - car.position.z).length() <= 0.9:
				v["pidx"] = pidx + 1
				aim = v["dest"] if pidx + 1 >= path.size() else path[pidx + 1]
		var dv := Vector3(aim.x - car.position.x, 0, aim.z - car.position.z)
		if Vector2(v["dest"].x - car.position.x, v["dest"].z - car.position.z).length() <= 1.2:
			if vstate == "mission":
				var cb: String = str(v["on_arrive"])
				v["state"] = "idle"
				v["on_arrive"] = ""
				if cb == "at_bld":
					_veh_at_bld(v)
				elif cb == "at_hq":
					_veh_at_hq(v)
			else:
				v["state"] = "idle"
			continue
		var vspeed: float = float(v["speed"])
		var np: Vector3 = car.position + dv.normalized() * vspeed * dt
		np = _slide_walls(np, 1.2)
		var moved: float = car.position.distance_to(np)
		car.position = np
		car.rotation.y = atan2(dv.normalized().x, dv.normalized().z)
		v["dist"] = float(v["dist"]) + moved
		var fper: float = float(v["fper"])
		if float(v["dist"]) >= fper:
			v["dist"] = float(v["dist"]) - fper
			v["fuel"] = max(0, int(v["fuel"]) - 1)
			if int(v["fuel"]) == 0:
				v["state"] = "idle"
				_toast("车没油了")

		v["noise_cd"] = float(v["noise_cd"]) - dt
		if float(v["noise_cd"]) <= 0.0:
			v["noise_cd"] = 0.4
			_add_noise(car.position, float(v["noise_r"]), 0.7)

		_vehicle_ram(v, car.position, dt)





var _noise_mat: StandardMaterial3D = null

const SEC_N := 3
const FOG_CELL := 16.0
var fog_n := 0
var fog_half := 700.0
var fog_known: Array = []
var fog_fade: Array = []
var fog_mm: MultiMeshInstance3D = null
var fog_res := 512
var fog_data: PackedByteArray = PackedByteArray()
var fog_img: Image = null
var fog_tex: ImageTexture = null
var fog_rect: ColorRect = null
var fog_mat: ShaderMaterial = null
var fog_planes: Array = []
var fog_dirty := false
var fog_vis_t := 0.0
var fog_t := 0.0
var fog_dbg_n := 0
var fog_hq_booted := false
var marker_expand: Array = []
var sec_open: Array = []
var sec_kill: Array = []
var sec_ready: bool = false
var sec_size_d := 200.0
var sec_mm: MultiMeshInstance3D = null
var lbl_sectors: Label

const ZMARK_CELL := 24.0
const ZMARK_STACK := 20
var z_marks: Array = []
var z_mark_t: float = 0.0
var _zmark_red_tex: Texture2D = null
var _zmark_amb_tex: Texture2D = null


func _add_noise(pos: Vector3, r: float, t: float) -> void :
	if _noise_mat == null:
		_noise_mat = StandardMaterial3D.new()
		_noise_mat.albedo_color = Color(0.96, 0.88, 0.52, 0.55)
		_noise_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_noise_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_noise_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rg := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.94
	tm.outer_radius = 1.0
	tm.rings = 44
	tm.ring_segments = 4
	rg.mesh = tm
	rg.material_override = _noise_mat
	rg.rotation.x = PI / 2.0
	rg.position = Vector3(pos.x, 0.07, pos.z)
	rg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(rg)
	noise_pings.append({"pos": pos, "r": r, "t": t, "t0": t, "node": rg})
	if noise_pings.size() > 40:
		var oo: Dictionary = noise_pings.pop_front()
		if oo.has("node"):
			var on: Variant = oo["node"]
			if on is Node3D and is_instance_valid(on):
				(on as Node3D).queue_free()



func _noise_tick(dt: float) -> void :
	if noise_pings.is_empty():
		return
	var keep: Array = []
	for p2 in noise_pings:
		p2["t"] = float(p2["t"]) - dt
		if float(p2["t"]) > 0.0:
			keep.append(p2)
			if p2.has("node"):
				var nd: Variant = p2["node"]
				if nd is MeshInstance3D and is_instance_valid(nd):
					var prog: float = 1.0 - clampf(float(p2["t"]) / max(0.01, float(p2["t0"])), 0.0, 1.0)
					var rr: float = max(0.15, float(p2["r"]) * prog)
					(nd as Node3D).scale = Vector3(rr, rr, 1.0)
					(nd as MeshInstance3D).transparency = clampf(prog * 0.95, 0.0, 1.0)
		else:
			if p2.has("node"):
				var dn: Variant = p2["node"]
				if dn is Node3D and is_instance_valid(dn):
					(dn as Node3D).queue_free()
	noise_pings = keep



func _nearest_noise(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd := 1000000000.0
	for p2 in noise_pings:
		var d: float = Vector2(p2["pos"].x - pos.x, p2["pos"].z - pos.z).length()
		if d <= float(p2["r"]) and d < bd:
			bd = d
			best = p2
	return best



func _vehicle_ram(v: Dictionary, pos: Vector3, dt: float) -> void :
	var near_n := 0
	for z in zombies:
		var n: Node3D = z["n"]
		if is_instance_valid(n) and Vector2(n.position.x - pos.x, n.position.z - pos.z).length() < 2.4:
			_lan_z_damage(z, 220.0 * dt)
			near_n += 1
	if near_n > 0:
		v["hp"] = float(v["hp"]) - float(v["ram"]) * dt * near_n
		if float(v["hp"]) <= 0.0:
			_damage_effect(pos)
			v["node"].queue_free()
			vehicles.erase(v)
			_toast("车撞毁了")




func _do_board(u: Node3D, v: Dictionary) -> void :
	if v.is_empty():
		u.set_meta("state", "idle")
		return
	if not v["riders"].has(u):
		v["riders"].append(u)
	u.visible = false
	u.set_meta("state", "riding")
	u.set_meta("path", [])
	u.set_meta("pidx", 0)



func _riding_vehicle_of(units: Array) -> Dictionary:
	var v: Dictionary = {}
	for u in units:
		if not is_instance_valid(u) or str(u.get_meta("state", "")) != "riding":
			return {}
		var found: Dictionary = {}
		for cv in vehicles:
			if cv["riders"].has(u):
				found = cv
				break
		if found.is_empty():
			return {}
		if v.is_empty():
			v = found
		elif v != found:
			return {}
	return v




func _select_vehicle_riders(v: Dictionary) -> void :
	_clear_selection()
	selected_vehicle = v
	veh_panel.visible = false
	for u in v["riders"]:
		if is_instance_valid(u):
			selected_units.append(u)
	_toast("已选中车上队伍 · 点建筑开车搜刮")


func _order_board_vehicle(v: Dictionary) -> void :

	if int(v["riders"].size()) > 0:
		if _riding_vehicle_of(selected_units) == v:
			_open_vehicle(v)
		else:
			_select_vehicle_riders(v)
		return

	if selected_units.is_empty():
		_open_vehicle(v)
		return

	_cancel_convoy_for(selected_units.duplicate())
	for u in selected_units:
		if not is_instance_valid(u):
			continue

		_unit_deposit_carry(u)
		u.set_meta("haul_bld", {})
		u.set_meta("haul_target", {})
		u.set_meta("haul_final", false)
		var dp: Vector3 = _near_point(v["node"].position, u.position, 3.2)
		u.set_meta("pending_veh", v)
		u.set_meta("dest", dp)
		u.set_meta("path", _nav_path(u.position, dp))
		u.set_meta("pidx", 0)
		u.set_meta("state", "to_board")
		_set_inside(u, false)
	_toast("队伍走向汽车")



func _start_veh_mission(v: Dictionary, b: Dictionary) -> void :
	if int(v["riders"].size()) == 0:
		return
	var si: int = int(v["riders"][0].get_meta("squad", -1))
	v["home_bld"] = b
	v["mission_sq"] = si
	var dp: Vector3 = _near_point(b["pos"], v["node"].position, float(b["rad"]) + 2.0)
	v["dest"] = dp
	v["path"] = _nav_path(v["node"].position, dp)
	v["pidx"] = 0
	v["state"] = "mission"
	v["on_arrive"] = "at_bld"
	if si >= 0 and si < squad_order.size():
		squad_order[si] = "开车前往"


func _veh_at_bld(v: Dictionary) -> void :
	var b: Dictionary = v.get("home_bld", {})
	if b.is_empty() or float(b.get("stock", 0.0)) <= 0.0:
		_finish_veh_mission(v)
		return
	var at: Vector3 = v["node"].position
	var riders: Array = v["riders"].duplicate()
	v["riders"].clear()
	for u in riders:
		if not is_instance_valid(u):
			continue
		u.visible = true
		u.position = at
		u.set_meta("inside", false)
		u.set_meta("haul_target", {"veh": v})
		u.set_meta("bld", b)
		u.set_meta("state", "work")
		_set_inside(u, true)
	b["workers"] = _count_bld_workers(b)
	v["state"] = "idle"
	v["on_arrive"] = ""
	var si: int = int(v.get("mission_sq", -1))
	if si >= 0 and si < squad_order.size():
		squad_order[si] = "搜刮中"

	_open_bld(b)


func _after_vehicle_unload(u: Node3D, v: Dictionary) -> void :
	var b: Dictionary = v.get("home_bld", {})
	var final: bool = b.is_empty() or float(b.get("stock", 0.0)) <= 0.0
	var car_full: bool = int(v["cargo_n"]) >= int(v["cargo_max"])
	if car_full:
		_do_board(u, v)
		_check_veh_haul_depart(v)
	elif final:
		_do_board(u, v)
		_check_veh_mission_done(v)
	else:
		_begin_haulreturn(u, b)


func _check_veh_haul_depart(v: Dictionary) -> void :
	var si: int = int(v.get("mission_sq", -1))
	for u in survivors:
		if is_instance_valid(u) and int(u.get_meta("squad", -2)) == si and not v["riders"].has(u):
			return
	var store: Dictionary = _nearest_storage(v["node"].position)
	if store.is_empty():
		_finish_veh_mission(v)
		return
	v["haul_store"] = store
	var dp: Vector3 = _near_point(store["pos"], v["node"].position, 3.2)
	v["dest"] = dp
	v["path"] = _nav_path(v["node"].position, dp)
	v["pidx"] = 0
	v["state"] = "mission"
	v["on_arrive"] = "at_hq"


func _veh_at_hq(v: Dictionary) -> void :
	var cargo: Dictionary = v["cargo"]
	for k in cargo:
		_deposit(str(k), int(cargo[k]))
	v["cargo"] = {}
	v["cargo_n"] = 0
	for u in v["riders"]:
		if is_instance_valid(u):
			_unit_deposit_carry(u)
	var b: Dictionary = v.get("home_bld", {})
	if b.is_empty() or float(b.get("stock", 0.0)) <= 0.0:
		_finish_veh_mission(v)
		return
	var dp: Vector3 = _near_point(b["pos"], v["node"].position, float(b["rad"]) + 2.0)
	v["dest"] = dp
	v["path"] = _nav_path(v["node"].position, dp)
	v["pidx"] = 0
	v["state"] = "mission"
	v["on_arrive"] = "at_bld"


func _check_veh_mission_done(v: Dictionary) -> void :
	var si: int = int(v.get("mission_sq", -1))
	for u in survivors:
		if is_instance_valid(u) and int(u.get_meta("squad", -2)) == si and not v["riders"].has(u):
			return
	_finish_veh_mission(v)


func _finish_veh_mission(v: Dictionary) -> void :
	v["state"] = "idle"
	v["on_arrive"] = ""
	var si: int = int(v.get("mission_sq", -1))
	if si >= 0 and si < squad_order.size():
		squad_order[si] = "车上待命"
	v["mission_sq"] = -1
	v["home_bld"] = {}
	v["haul_store"] = {}


func _train_dog() -> void :
	if dogs.size() >= DOG_MAX:
		_toast("最多养 %d 只狗" % DOG_MAX)
		return
	if food < 25:
		_toast("训犬要 25 食物")
		return
	food -= 25
	_train_dog_at(camp_pos + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
	_toast("警犬入伙，附近有丧尸会叫")


func _train_dog_at(pos: Vector3) -> void :
	var d := Node3D.new()
	d.position = pos
	world_root.add_child(d)
	box(d, Vector3(1.2, 0.6, 0.6), Vector3(0, 0.5, 0), Color(0.5, 0.35, 0.22))
	box(d, Vector3(0.5, 0.5, 0.5), Vector3(0.7, 0.8, 0), Color(0.45, 0.3, 0.18))
	for lx in [-0.4, 0.4]:
		for lz in [-0.2, 0.2]:
			box(d, Vector3(0.16, 0.5, 0.16), Vector3(lx, 0.25, lz), Color(0.35, 0.24, 0.15))
	box(d, Vector3(0.12, 0.5, 0.12), Vector3(-0.7, 0.8, 0), Color(0.4, 0.28, 0.17))
	dogs.append({"node": d, "hp": 60.0, "cd": 0.0, "bark": 0.0, "rep": 0.0, "path": [], "pidx": 0, "dest": d.position})


func _dogs_tick(dt: float) -> void :
	for dg in dogs:
		var dn: Node3D = dg["node"]
		if not is_instance_valid(dn):
			continue
		var zt: Dictionary = _nearest_zombie(dn.position, 13.0)
		var aim: Vector3 = camp_pos
		if not zt.is_empty():
			aim = zt["n"].position
			if dg["bark"] > 0.0:
				dg["bark"] = float(dg["bark"]) - dt
			elif Vector2(aim.x - dn.position.x, aim.z - dn.position.z).length() < 11.0:
				dg["bark"] = 5.0
				_play_sfx("res://audio/groan.wav", -14.0)
			if Vector2(aim.x - dn.position.x, aim.z - dn.position.z).length() < 1.3:
				if dg["cd"] <= 0.0:
					dg["cd"] = 0.8
					zt["hp"] -= 35.0
			else:
				var dir2 := Vector3(aim.x - dn.position.x, 0, aim.z - dn.position.z).normalized()
				dn.position = dn.position + dir2 * 5.0 * dt
				dn.rotation.y = atan2(dir2.x, dir2.z)
		else:

			var nearu: Node3D = _nearest_unit(dn.position, 60.0)
			if nearu != null:
				aim = nearu.position
			dg["rep"] = float(dg["rep"]) - dt
			if dg["rep"] <= 0.0:
				dg["path"] = _nav_path(dn.position, aim)
				dg["pidx"] = 0
				dg["rep"] = 1.6
			var path: Array = dg["path"]
			var pidx: int = int(dg["pidx"])
			if path.size() > 0 and pidx < path.size():
				var wp: Vector3 = path[pidx]
				if Vector2(wp.x - dn.position.x, wp.z - dn.position.z).length() <= 0.7:
					dg["pidx"] = pidx + 1
				else:
					var dir3 := Vector3(wp.x - dn.position.x, 0, wp.z - dn.position.z).normalized()
					dn.position = dn.position + dir3 * 4.6 * dt
					dn.rotation.y = atan2(dir3.x, dir3.z)
		dg["cd"] = max(0.0, float(dg["cd"]) - dt)


func _seg_paint(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void :
	var lx0 := int(max(0, floor(min(a.x, b.x) - w - 1)))
	var lx1 := int(min(127, ceil(max(a.x, b.x) + w + 1)))
	var ly0 := int(max(0, floor(min(a.y, b.y) - w - 1)))
	var ly1 := int(min(127, ceil(max(a.y, b.y) + w + 1)))
	var seg := b - a
	var ll := seg.length()
	if ll < 0.01:
		return
	var dn := seg / ll
	for px in range(lx0, lx1 + 1):
		for py in range(ly0, ly1 + 1):
			var ap := Vector2(px, py) - a
			var along: float = clamp(ap.dot(dn), 0.0, ll)
			var closest: Vector2 = a + dn * along
			if Vector2(px, py).distance_to(closest) <= w:
				img.set_pixel(px, py, col)


func _disc_paint(img: Image, c: Vector2, r: float, col: Color) -> void :
	for px in range(int(c.x - r - 1), int(c.x + r + 2)):
		for py in range(int(c.y - r - 1), int(c.y + r + 2)):
			if px < 0 or px > 127 or py < 0 or py > 127:
				continue
			if Vector2(px, py).distance_to(c) <= r:
				img.set_pixel(px, py, col)

func _poly_fill(img: Image, pts: Array, col: Color) -> void :
	# 实心多边形（IFZ 那种"实心剪影"图标，不是线稿）
	var n: int = pts.size()
	var ymin: float = 999.0
	var ymax: float = -999.0
	for p0 in pts:
		var q0: Vector2 = p0
		ymin = minf(ymin, q0.y)
		ymax = maxf(ymax, q0.y)
	for y in range(int(floor(ymin)), int(ceil(ymax)) + 1):
		if y < 0 or y > 127:
			continue
		var xs: Array = []
		for i in range(n):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if (a.y <= float(y) and b.y > float(y)) or (b.y <= float(y) and a.y > float(y)):
				var t: float = (float(y) - a.y) / (b.y - a.y)
				xs.append(a.x + (b.x - a.x) * t)
		xs.sort()
		var i2: int = 0
		while i2 + 1 < xs.size():
			var xa: int = int(ceil(float(xs[i2])))
			var xb: int = int(floor(float(xs[i2 + 1])))
			for px in range(maxi(0, xa), mini(127, xb) + 1):
				img.set_pixel(px, y, col)
			i2 += 2


func _pips_paint(img: Image, cnt: int, y0: int, col: Color) -> void :
	# IFZ 牌子上方那排小方块（一个小队几个人就几个），一眼能看出人数
	var n: int = clampi(cnt, 0, 7)
	if n <= 0:
		return
	var sz: int = 6
	var gap: int = 3
	var total: int = n * sz + (n - 1) * gap
	var x0: int = 64 - total / 2
	for k in range(n):
		var px: int = x0 + k * (sz + gap)
		for yy in range(y0, y0 + sz):
			for xx in range(px, px + sz):
				if xx >= 0 and xx < 128 and yy >= 0 and yy < 128:
					img.set_pixel(xx, yy, col)


func _ring_paint(img: Image, c: Vector2, r: float, w: float, col: Color) -> void :
	# 空心圆（标识里的"头"用这个，实心圆会像一坨墨点）
	var r0: float = maxf(0.0, r - w)
	for px in range(int(c.x - r - 1), int(c.x + r + 2)):
		for py in range(int(c.y - r - 1), int(c.y + r + 2)):
			if px < 0 or px > 127 or py < 0 or py > 127:
				continue
			var d: float = Vector2(px, py).distance_to(c)
			if d <= r and d >= r0:
				img.set_pixel(px, py, col)

func _rect_paint(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void :
	for px in range(max(0, x0), min(128, x1 + 1)):
		for py in range(max(0, y0), min(128, y1 + 1)):
			img.set_pixel(px, py, col)


var _icon_cache := {}

func _type_color(key: String) -> Color:
	var roles := {"hq": Color(0.95, 0.8, 0.25), "depot": Color(0.55, 0.75, 0.95), "shelter": Color(0.6, 0.9, 0.6), "kitchen": Color(0.95, 0.6, 0.35), "lab": Color(0.5, 0.85, 0.9), "clinic": Color(0.95, 0.65, 0.75)}
	if roles.has(key):
		return roles[key]
	var structs := {"tower": Color(0.9, 0.5, 0.4), "farm": Color(0.6, 0.85, 0.45), "garage": Color(0.7, 0.7, 0.85), "antenna": Color(0.85, 0.7, 0.95)}
	return structs.get(key, Color(0.72, 0.74, 0.78))

func _draw_symbol(img: Image, key: String, fg: Color, bg: Color) -> void :
	var ctr := Vector2(64, 64)
	match key:
		"hq":
			var pts: Array = []
			for i in range(10):
				var ang: float = deg_to_rad(-90.0 + float(i) * 36.0)
				var rr: float = 33.0 if i % 2 == 0 else 14.0
				pts.append(ctr + Vector2(cos(ang), sin(ang)) * rr)
			for i in range(10):
				_seg_paint(img, pts[i], pts[(i + 1) % 10], 8.0, fg)
			_disc_paint(img, ctr, 12.0, fg)
		"shelter":
			_rect_paint(img, 40, 58, 88, 96, fg)
			_seg_paint(img, Vector2(36, 58), Vector2(64, 38), 7.0, fg)
			_seg_paint(img, Vector2(64, 38), Vector2(92, 58), 7.0, fg)
			_rect_paint(img, 59, 74, 69, 96, bg)
			_rect_paint(img, 45, 64, 53, 72, bg)
			_rect_paint(img, 75, 64, 83, 72, bg)
		"depot":
			_rect_paint(img, 40, 54, 88, 94, fg)
			_seg_paint(img, Vector2(40, 54), Vector2(88, 94), 5.0, bg)
			_seg_paint(img, Vector2(88, 54), Vector2(40, 94), 5.0, bg)
			_seg_paint(img, Vector2(40, 54), Vector2(88, 54), 5.0, bg)
		"kitchen":
			_rect_paint(img, 42, 58, 86, 92, fg)
			_seg_paint(img, Vector2(40, 56), Vector2(88, 56), 6.0, fg)
			_seg_paint(img, Vector2(33, 62), Vector2(42, 62), 5.0, fg)
			_seg_paint(img, Vector2(86, 62), Vector2(95, 62), 5.0, fg)
			_seg_paint(img, Vector2(52, 40), Vector2(52, 52), 4.0, fg)
			_seg_paint(img, Vector2(76, 40), Vector2(76, 52), 4.0, fg)
		"lab":
			_seg_paint(img, Vector2(64, 36), Vector2(64, 58), 6.0, fg)
			_seg_paint(img, Vector2(58, 58), Vector2(44, 94), 6.0, fg)
			_seg_paint(img, Vector2(70, 58), Vector2(84, 94), 6.0, fg)
			_seg_paint(img, Vector2(44, 94), Vector2(84, 94), 6.0, fg)
			_disc_paint(img, Vector2(60, 82), 4.0, fg)
			_disc_paint(img, Vector2(70, 88), 3.0, fg)
		"clinic":
			_seg_paint(img, Vector2(64, 38), Vector2(64, 92), 12.0, fg)
			_seg_paint(img, Vector2(38, 64), Vector2(90, 64), 12.0, fg)
		"tower":
			_rect_paint(img, 44, 70, 84, 94, fg)
			_disc_paint(img, Vector2(64, 58), 14.0, fg)
			_seg_paint(img, Vector2(64, 56), Vector2(64, 34), 6.0, fg)
		"farm":
			_seg_paint(img, Vector2(38, 92), Vector2(90, 92), 6.0, fg)
			for sx in [52, 64, 76]:
				_seg_paint(img, Vector2(sx, 92), Vector2(sx, 58), 5.0, fg)
				_seg_paint(img, Vector2(sx, 58), Vector2(sx - 6, 50), 4.0, fg)
				_seg_paint(img, Vector2(sx, 58), Vector2(sx + 6, 50), 4.0, fg)
		"garage":
			_rect_paint(img, 40, 62, 88, 84, fg)
			_rect_paint(img, 52, 48, 76, 62, fg)
			_disc_paint(img, Vector2(48, 84), 7.0, bg)
			_disc_paint(img, Vector2(80, 84), 7.0, bg)
		"antenna":
			_seg_paint(img, Vector2(64, 32), Vector2(64, 94), 6.0, fg)
			_seg_paint(img, Vector2(48, 66), Vector2(80, 66), 5.0, fg)
			_seg_paint(img, Vector2(52, 80), Vector2(76, 80), 5.0, fg)
			_disc_paint(img, Vector2(64, 30), 6.0, fg)
		_:
			_disc_paint(img, ctr, 18.0, fg)

func _type_icon_texture(key: String) -> ImageTexture:
	if _icon_cache.has(key):
		return _icon_cache[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var base: Color = _type_color(key)
	# 《无感染区》式徽标：近黑圆盘 + 一圈高亮描边 + 极简白色符号
	var border: Color = base.lightened(0.42)
	var fill: Color = Color(0.055, 0.075, 0.075, 0.98)
	_disc_paint(img, Vector2(64, 64), 56.0, border)
	_disc_paint(img, Vector2(64, 64), 50.5, fill)
	_disc_paint(img, Vector2(64, 64), 48.5, Color(base.r, base.g, base.b, 0.22))
	_draw_symbol(img, key, Color(0.97, 1.0, 1.0), fill)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex

func _mark_type_icon(bn: Node3D, key: String, extra_top := 0.0) -> void :
	if not is_instance_valid(bn):
		return
	var old: Node = bn.get_node_or_null("TypeIcon")
	if old != null:
		old.queue_free()
	var spr := Sprite3D.new()
	spr.name = "TypeIcon"
	spr.texture = _type_icon_texture(key)
	spr.pixel_size = 0.032
	_type_icons.append(spr)
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.no_depth_test = true
	spr.shaded = false
	spr.render_priority = 10
	var roof: float = _node_top(bn)
	var icon_y: float = max(3.6, roof + 1.0) + extra_top
	spr.position = Vector3(0, icon_y, 0)
	bn.add_child(spr)


func _marker_texture(col: Color, pips := 0) -> ImageTexture:
	var k_mk: String = "%.2f_%.2f_%.2f_%d" % [col.r, col.g, col.b, pips]
	if _mark_tex_cache.has(k_mk):
		return _mark_tex_cache[k_mk]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# 《无感染区》那种牌子：近黑卡片 + 一圈亮色描边 + 实心小人剪影，顶上排一行人数小方块
	var card := Rect2i(16, 18, 96, 96)
	var bg := Color(0.045, 0.06, 0.055, 0.96)
	img.fill_rect(card, bg)
	var th := 4
	var border := Color(col.r, col.g, col.b, 1.0)
	img.fill_rect(Rect2i(card.position.x, card.position.y, card.size.x, th), border)
	img.fill_rect(Rect2i(card.position.x, card.position.y + card.size.y - th, card.size.x, th), border)
	img.fill_rect(Rect2i(card.position.x, card.position.y, th, card.size.y), border)
	img.fill_rect(Rect2i(card.position.x + card.size.x - th, card.position.y, th, card.size.y), border)
	_pips_paint(img, pips, 8, Color(0.92, 0.97, 0.94, 1.0))

	# 实心小人（头是实心圆，四肢是粗线段，远看就是一块结实的剪影）
	var fig: Color = Color(minf(1.0, 0.56 + col.r * 0.30), minf(1.0, 0.92 + col.g * 0.06), minf(1.0, 0.74 + col.b * 0.18), 1.0)
	# 全身都收在卡片内边距里（卡是 y18..114，图占 34..100，四周至少留 10 像素）
	_disc_paint(img, Vector2(64, 47), 9.0, fig)
	_seg_paint(img, Vector2(64, 56), Vector2(63, 74), 7.0, fig)
	_seg_paint(img, Vector2(64, 60), Vector2(50, 70), 5.0, fig)
	_seg_paint(img, Vector2(64, 60), Vector2(78, 68), 5.0, fig)
	_seg_paint(img, Vector2(63, 74), Vector2(55, 98), 5.6, fig)
	_seg_paint(img, Vector2(63, 74), Vector2(73, 96), 5.6, fig)
	var mk_tex := ImageTexture.create_from_image(img)
	_mark_tex_cache[k_mk] = mk_tex
	return mk_tex


func _car_marker_texture(col: Color, kind := "pickup", pips := 0) -> ImageTexture:
	var k_mk: String = "%.2f_%.2f_%.2f_%s_%d" % [col.r, col.g, col.b, kind, pips]
	if _car_tex_cache.has(k_mk):
		return _car_tex_cache[k_mk]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# 横牌（车是横着的，牌子也跟着横）
	var card := Rect2i(6, 22, 116, 84)
	var bg := Color(0.045, 0.06, 0.055, 0.96)
	img.fill_rect(card, bg)
	var th := 4
	var border := Color(col.r, col.g, col.b, 1.0)
	img.fill_rect(Rect2i(card.position.x, card.position.y, card.size.x, th), border)
	img.fill_rect(Rect2i(card.position.x, card.position.y + card.size.y - th, card.size.x, th), border)
	img.fill_rect(Rect2i(card.position.x, card.position.y, th, card.size.y), border)
	img.fill_rect(Rect2i(card.position.x + card.size.x - th, card.position.y, th, card.size.y), border)
	_pips_paint(img, pips, 10, Color(0.92, 0.97, 0.94, 1.0))
	_car_shape_paint(img, kind, border, bg)
	var car_tex := ImageTexture.create_from_image(img)
	_car_tex_cache[k_mk] = car_tex
	return car_tex


func _car_shape_paint(img: Image, kind: String, col: Color, bg: Color) -> void :
	# 《无感染区》里车是"侧面剪影"：车身一块实心色 + 深色车窗 + 两个实心轮子，
	# 这样不管牌子多小，一眼都能看出是车、是哪种车
	match kind:
		"sedan":
			_poly_fill(img, [Vector2(18, 86), Vector2(20, 76), Vector2(32, 74), Vector2(44, 62), Vector2(76, 60), Vector2(90, 70), Vector2(106, 74), Vector2(110, 80), Vector2(110, 86)], col)
			img.fill_rect(Rect2i(48, 66, 32, 7), bg)
			_disc_paint(img, Vector2(40, 86), 8.0, col)
			_disc_paint(img, Vector2(94, 86), 8.0, col)
		"pickup":
			_poly_fill(img, [Vector2(20, 86), Vector2(22, 66), Vector2(38, 56), Vector2(54, 56), Vector2(54, 86)], col)
			img.fill_rect(Rect2i(56, 64, 52, 22), col)
			img.fill_rect(Rect2i(60, 67, 44, 14), bg)
			img.fill_rect(Rect2i(28, 60, 20, 6), bg)
			_disc_paint(img, Vector2(38, 86), 8.0, col)
			_disc_paint(img, Vector2(96, 86), 8.0, col)
		"van":
			_poly_fill(img, [Vector2(20, 86), Vector2(22, 58), Vector2(34, 48), Vector2(96, 48), Vector2(108, 60), Vector2(108, 86)], col)
			img.fill_rect(Rect2i(26, 54, 76, 8), bg)
			img.fill_rect(Rect2i(92, 55, 12, 7), bg)
			_disc_paint(img, Vector2(40, 86), 8.0, col)
			_disc_paint(img, Vector2(96, 86), 8.0, col)
		"truck":
			_poly_fill(img, [Vector2(16, 86), Vector2(18, 60), Vector2(30, 50), Vector2(44, 50), Vector2(44, 86)], col)
			img.fill_rect(Rect2i(26, 54, 16, 7), bg)
			img.fill_rect(Rect2i(46, 46, 66, 40), col)
			img.fill_rect(Rect2i(51, 51, 56, 30), bg)
			_disc_paint(img, Vector2(30, 86), 7.0, col)
			_disc_paint(img, Vector2(78, 86), 7.0, col)
			_disc_paint(img, Vector2(102, 86), 7.0, col)
		"armored":
			_poly_fill(img, [Vector2(16, 86), Vector2(20, 68), Vector2(32, 56), Vector2(94, 56), Vector2(108, 68), Vector2(108, 86)], col)
			img.fill_rect(Rect2i(48, 44, 30, 14), col)
			img.fill_rect(Rect2i(66, 46, 26, 4), col)
			img.fill_rect(Rect2i(28, 62, 68, 5), bg)
			_disc_paint(img, Vector2(38, 86), 8.0, col)
			_disc_paint(img, Vector2(94, 86), 8.0, col)
		_:
			_poly_fill(img, [Vector2(18, 86), Vector2(22, 70), Vector2(36, 58), Vector2(92, 58), Vector2(106, 70), Vector2(108, 86)], col)
			img.fill_rect(Rect2i(44, 63, 40, 7), bg)
			_disc_paint(img, Vector2(40, 86), 8.0, col)
			_disc_paint(img, Vector2(94, 86), 8.0, col)


func _white_frame_texture() -> ImageTexture:
	var s := 140
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := s / 2.0
	var outer_r := 62.0
	var corner_r := 16.0
	var thick := 8.0
	var white := Color(1, 1, 1, 1)
	for y in range(s):
		for x in range(s):
			var p := Vector2(x - half + 0.5, y - half + 0.5)
			var q := Vector2(absf(p.x) - (outer_r - corner_r), absf(p.y) - (outer_r - corner_r))
			var d0: float = min(max(q.x, q.y), 0.0) + Vector2(max(q.x, 0.0), max(q.y, 0.0)).length() - corner_r
			if d0 <= 0.0 and d0 >= - thick:
				img.set_pixel(x, y, white)
	return ImageTexture.create_from_image(img)

func _make_marker(text: String, col: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("col", col)
	world_root.add_child(root)
	root.set_meta("pop", 0.35)

	var high := Sprite3D.new()
	high.name = "High"
	high.texture = _white_frame_texture()
	high.pixel_size = 0.0300
	high.no_depth_test = true
	high.render_priority = 9
	high.visible = false
	root.add_child(high)
	var sp := Sprite3D.new()
	sp.name = "Icon"
	sp.texture = _marker_texture(col, 0)
	sp.pixel_size = 0.0218
	sp.no_depth_test = true
	sp.render_priority = 10
	root.add_child(sp)

	var line_mi := MeshInstance3D.new()
	line_mi.name = "Line"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.0, 0.12)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = col
	lmat.no_depth_test = true
	line_mi.material_override = lmat
	line_mi.mesh = bm
	lmat.render_priority = 12
	line_mi.visible = false
	root.add_child(line_mi)
	var shade_mi := MeshInstance3D.new()
	shade_mi.name = "LineShade"
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.12, 1.0, 0.12)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.02, 0.03, 0.03, 0.5)
	smat.no_depth_test = true
	shade_mi.material_override = smat
	shade_mi.mesh = sbm
	smat.render_priority = 11
	shade_mi.visible = false
	root.add_child(shade_mi)
	var lb := Label3D.new()
	lb.name = "Letter"
	lb.text = text
	lb.font_size = 44
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.outline_size = 9
	lb.no_depth_test = true
	lb.render_priority = 11
	lb.outline_modulate = Color(0.03, 0.06, 0.05)
	lb.modulate = col.lightened(0.32)
	lb.pixel_size = 0.0122
	lb.position = Vector3(0, 2.6, 0)
	root.add_child(lb)
	return root


func _make_car_marker(col: Color, kind := "pickup") -> Node3D:
	var root := Node3D.new()
	root.set_meta("col", col)
	root.set_meta("kind", kind)
	world_root.add_child(root)
	var high := Sprite3D.new()
	high.name = "High"
	high.texture = _white_frame_texture()
	high.pixel_size = 0.043
	high.no_depth_test = true
	high.render_priority = 9
	high.visible = false
	root.add_child(high)
	var sp := Sprite3D.new()
	sp.name = "Icon"
	sp.texture = _car_marker_texture(col, kind, 0)
	sp.pixel_size = 0.036
	sp.no_depth_test = true
	sp.render_priority = 10
	root.add_child(sp)
	var line_mi := MeshInstance3D.new()
	line_mi.name = "Line"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 1.0, 0.12)
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = col
	lmat.no_depth_test = true
	line_mi.material_override = lmat
	line_mi.mesh = bm
	lmat.render_priority = 12
	line_mi.visible = false
	root.add_child(line_mi)
	var shade_mi := MeshInstance3D.new()
	shade_mi.name = "LineShade"
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.12, 1.0, 0.12)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.02, 0.03, 0.03, 0.5)
	smat.no_depth_test = true
	shade_mi.material_override = smat
	shade_mi.mesh = sbm
	smat.render_priority = 11
	shade_mi.visible = false
	root.add_child(shade_mi)
	return root


func _refresh_car_marker_color(root: Node3D, col: Color, kind := "pickup", pips := 0) -> void :
	var old: Color = root.get_meta("col", Color(-1, -1, -1))
	var okind: String = str(root.get_meta("kind", ""))
	var opips: int = int(root.get_meta("pips", -1))
	if old == col and okind == kind and opips == pips:
		return
	root.set_meta("col", col)
	root.set_meta("kind", kind)
	root.set_meta("pips", pips)
	var icon: Sprite3D = root.get_node_or_null("Icon")
	if icon != null:
		icon.texture = _car_marker_texture(col, kind, int(root.get_meta("pips", 0)))
	var line: MeshInstance3D = root.get_node_or_null("Line")
	if line != null and line.material_override != null:
		line.material_override.albedo_color = col


func _init_markers() -> void :
	for i in range(5):
		var mk := _make_marker(SQUAD_LETTERS[i], Color(0.2, 0.72, 0.36))
		mk.visible = false
		squad_markers.append(mk)



func _home_rally_anchor(pos: Vector3) -> Vector3:
	var best_b: Dictionary = {}
	var bd := 999999.0
	for b in buildings:
		var role: String = str(b.get("role", ""))
		if role != "hq" and role != "shelter":
			continue
		var d: float = Vector2(b["pos"].x - pos.x, b["pos"].z - pos.z).length()
		if d < bd:
			bd = d
			best_b = b
	if best_b.is_empty():
		return camp_pos
	var bp: Vector3 = best_b["pos"]
	var rad: float = float(best_b.get("rad", 5.0)) + 2.4
	var dirv: Vector2 = Vector2(pos.x - bp.x, pos.z - bp.z)
	if dirv.length() < 0.01:
		dirv = Vector2(0.0, 1.0)
	dirv = dirv.normalized()
	return Vector3(bp.x + dirv.x * rad, 0.0, bp.z + dirv.y * rad)



func _formation_slot(anchor: Vector3, idx: int) -> Vector3:
	var col: int = idx % 2
	var row: int = idx / 2
	var ox: float = (float(col) - 0.5) * 1.8
	var oz: float = (float(row) - 0.5) * 1.8
	return anchor + Vector3(ox, 0.0, oz)



func _rally_squad(i: int) -> void :
	if i < 0 or i >= squads.size() or squads[i].is_empty():
		return
	var anchor: Vector3 = _home_rally_anchor(_squad_centroid(i))
	var eligible: Array = []
	var mi := 0
	for u in squads[i]:
		if not is_instance_valid(u):
			continue

		if bool(u.get_meta("inside", false)) or not u.get_meta("bld", {}).is_empty() or not u.get_meta("st", {}).is_empty():
			mi += 1
			continue
		var state: String = str(u.get_meta("state", "idle"))

		if state != "idle":
			mi += 1
			continue
		var slot: Vector3 = _formation_slot(anchor, mi)
		var d: float = Vector2(u.position.x - slot.x, u.position.z - slot.z).length()
		if d > 1.0:
			eligible.append(u)
			u.set_meta("home", anchor)
		mi += 1

	if not eligible.is_empty():
		_start_convoy(eligible, anchor, "idle", {})




func _formation_offset(idx: int) -> Vector3:
	var col: int = idx % 2
	var row: int = idx / 2
	var lx: float = (float(col) - 0.5) * 1.8
	var lz: float = float(row) * 1.7
	return Vector3(lx, 0.0, lz)



func _cancel_convoy_for(ms: Array) -> void :
	var keep: Array = []
	for cv in convoys:
		var hit := false
		for u in ms:
			if cv["members"].has(u):
				hit = true
				break
		if not hit:
			keep.append(cv)
	convoys = keep



func _start_convoy(members: Array, target: Vector3, end_kind: String, end_bld: Dictionary, veh: Dictionary = {}) -> void :
	var ms: Array = []
	for u in members:
		if is_instance_valid(u) and not ms.has(u):
			ms.append(u)
	if ms.is_empty():
		return
	_cancel_convoy_for(ms)
	var leader: Node3D = ms[0]
	var path: Array = _nav_path_order(leader.position, target)
	if path.is_empty():
		path = [target]
	var cv := {
		"members": ms, 
		"leader": leader, 
		"path": path, 
		"pidx": 0, 
		"facing": 0.0, 
		"end": end_kind, 
		"endpos": target,
		"t": 0.0,
		"last_p": leader.position,
		"nm": 0.0,
		"bld": end_bld, 
		"veh": veh, 
		"trail": [leader.position], 
		"stuck_t": 0.0, 
	}
	convoys.append(cv)
	for u in ms:
		u.set_meta("state", "convoy")
		u.set_meta("convoy", cv)
		u.set_meta("catch_path", [])
		u.set_meta("catch_t", 0.0)

		if end_kind != "bld" and end_kind != "station":
			_set_inside(u, false)



func _member_world_target(cv: Dictionary, idx: int) -> Dictionary:
	var leader: Node3D = cv["leader"]
	var trail: Array = cv["trail"]
	var f: float = float(cv["facing"])
	var off: Vector3 = _formation_offset(idx)
	var behind: float = off.z

	var anchor: Vector3 = leader.position
	var dir_h: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, f)
	if trail.size() >= 2:
		var remain := behind
		for ti in range(trail.size() - 1, 0, -1):
			var seg_a: Vector3 = trail[ti]
			var seg_b: Vector3 = trail[ti - 1]
			var seg_len: float = Vector2(seg_a.x - seg_b.x, seg_a.z - seg_b.z).length()
			if seg_len >= remain:
				var r2: float = remain / max(0.001, seg_len)
				anchor = seg_a.lerp(seg_b, r2)
				dir_h = seg_a - seg_b
				remain = 0.0
				break
			remain -= seg_len
			dir_h = seg_a - seg_b
			anchor = seg_b
		if remain > 0.0:

			anchor = trail[0]

	var f2: float = atan2(dir_h.x, dir_h.z)
	var lat: Vector3 = Vector3(off.x, 0.0, 0.0).rotated(Vector3.UP, f2)
	return {"p": anchor + lat, "f": f2}


func _wade_step(p: Vector3, want: Vector3, stp: float) -> Array:
	# 卡住时不再"朝目标直撞然后被墙推回来"，而是把 7 个方向各试走一步，
	# 谁能真正挪得动就走谁（沿墙滑行）。这样再长的墙也会被慢慢蹭到尽头，
	# 不会出现"原地上下徘徊几十秒"。
	var by := atan2(want.x, want.z)
	var best_mv := -1.0
	var best_p: Vector3 = p
	var best_d: Vector3 = want
	var order := [0.0, 0.62, -0.62, 1.24, -1.24, 1.86, -1.86]
	var want_n: Vector3 = want.normalized()
	for k in order:
		var a: float = by + float(k)
		var cd := Vector3(sin(a), 0.0, cos(a))
		var tp: Vector3 = p + cd * stp
		tp = _avoid_buildings(tp)
		tp = _slide_walls(tp, 0.30)
		var real: Vector3 = Vector3(tp.x - p.x, 0.0, tp.z - p.z)
		var mv: float = real.length()
		if mv < 0.02:
			continue
		# 必须"真的往目标那边挪"。否则沿着墙来回滑也是一种位移，
		# 会被当成有效步，结果人就在原地上下徘徊（用户实机看到的就是这个）
		if real.normalized().dot(want_n) < 0.25:
			continue
		# 同样位移下优先顺路的方向
		var score: float = mv * (1.0 + 0.55 * real.normalized().dot(want_n))
		if score > best_mv + 0.004:
			best_mv = score
			best_p = tp
			best_d = cd
	if best_mv <= 0.004:
		return [want, p, 0.0]
	return [best_d, best_p, best_mv]


func _climb_out(p: Vector3, goal: Vector3) -> Vector3:
	# 人被两栋贴在一起的楼（老城区常见，缝只有几十厘米）夹住时，
	# 推挤会在缝里形成"死点"：左右各推一点、正好抵消，人就开始原地打转。
	# 这里在 1.5~14 米内找最近一个"真的站得住、且离目标更近"的点，一步挪出去。
	var best := p
	var bestd: float = Vector2(p.x - goal.x, p.z - goal.z).length()
	var cur_ok: bool = _avoid_buildings(p).distance_to(p) < 0.04
	for rr in [1.6, 2.6, 4.0, 6.0, 9.0, 14.0]:
		for ai in range(16):
			var a: float = TAU * float(ai) / 16.0
			var q := Vector3(p.x + cos(a) * rr, 0.0, p.z + sin(a) * rr)
			if _avoid_buildings(q).distance_to(q) >= 0.04:
				continue
			var dq: float = Vector2(q.x - goal.x, q.z - goal.z).length()
			if cur_ok and dq > bestd - 0.8:
				continue
			if dq < bestd - 0.8:
				bestd = dq
				best = q
		if best != p:
			return best
	# 周围十几米都没有"站得住"的点（整片被判定堵死）→ 朝目标硬推 6 米，保证一定有位移
	var dg := Vector3(goal.x - p.x, 0.0, goal.z - p.z)
	if dg.length() > 0.01:
		return p + dg.normalized() * 6.0
	return best


func _convoy_tick(delta: float) -> void :
	if convoys.is_empty():
		return
	var finished: Array = []
	for cv in convoys:
		var live: Array = []
		for u in cv["members"]:
			if is_instance_valid(u):
				live.append(u)
		cv["members"] = live
		if live.is_empty() or not is_instance_valid(cv["leader"]):
			finished.append(cv)
			continue
		var leader: Node3D = cv["leader"]
		var path: Array = cv["path"]
		var pidx: int = int(cv["pidx"])
		cv["t"] = float(cv.get("t", 0.0)) + delta
		# 不再按时间掐断移动指令：原来固定 75 秒（后来按剩余距离算）会在快走到时取消，
		# 表现就是"走到一半站住"。指令只在到达、或人没了的时候结束。

		var lag := 0.0
		var tgts: Array = []
		for idx2 in range(live.size()):
			var mt: Dictionary = _member_world_target(cv, idx2)
			tgts.append(mt)
			var gapd: float = Vector2(live[idx2].position.x - mt["p"].x, live[idx2].position.z - mt["p"].z).length()
			lag = max(lag, gapd)

		# 卡死计时必须看"真实位移"，不能看 leader_moved——路径点被判定到达时 leader_moved 也会置真，
		# 结果人在原地抖几十秒，计时器却一直被清掉（这就是"上下徘徊"的元凶）
		# 卡死判定看"离目标最近距离有多久没变过"：原地抖 ±0.7 米不会算作进展
		var dg0: float = Vector2(float(cv["endpos"].x) - leader.position.x, float(cv["endpos"].z) - leader.position.z).length()
		if dg0 < float(cv.get("best2", 99999.0)) - 1.2:
			cv["best2"] = dg0
			cv["stuck"] = 0.0
		else:
			cv["stuck"] = float(cv.get("stuck", 0.0)) + delta
		var wade: bool = float(cv.get("stuck", 0.0)) > 2.0
		if OS.has_environment("CVD3") and wade and not bool(cv.get("wdlog", false)):
			cv["wdlog"] = true
			var nbz: Array = _bld_query(leader.position, 0.6)
			print("WADEDBG pos=%.2f,%.2f nb=%d freeAt=%s why=%s pathsz=%d" % [leader.position.x, leader.position.z, nbz.size(), str(_free_at(leader.position)), _nav_why(leader.position), (cv["path"] as Array).size()])
			print("WADEDBG nearB=", nbz)
			print("WADEDBG struct=%d walls=%d" % [structures.size(), _wall_count_near(leader.position, 6.0)])
			for bb in _bld_query(leader.position, 1.0):
				var bp3: Vector3 = bb["pos"]
				var rad3: float = float(bb["rad"])
				var fx4: float = float(bb.get("fx", 0.0))
				var fz4: float = float(bb.get("fz", 0.0))
				var hit3 := false
				var dd3: float = Vector2(leader.position.x - bp3.x, leader.position.z - bp3.z).length()
				if fx4 > 0.2 and fz4 > 0.2:
					hit3 = absf(leader.position.x - bp3.x) < fx4 + 0.3 and absf(leader.position.z - bp3.z) < fz4 + 0.3
				else:
					hit3 = dd3 < rad3 + 0.6
				if hit3:
					print("WADEBLD pos=%.1f,%.1f rad=%.1f fx=%.1f fz=%.1f dist=%.1f h=%.1f" % [bp3.x, bp3.z, rad3, fx4, fz4, dd3, float(bb.get("h", 0.0))])
		var ghost: float = float(cv.get("ghost", 0.0))
		if ghost > 0.0:
			cv["ghost"] = maxf(0.0, ghost - delta)
		# 卡满 4 秒还只是原地打转：直接把整队挪到最近的空地（一步 ≤14 米），
		# 之后重新寻路。只在被楼缝夹死时触发，正常走路不会跳。
		if wade and float(cv.get("stuck", 0.0)) > 4.0:
			cv["climb_cd"] = float(cv.get("climb_cd", 0.0)) - delta
			if float(cv["climb_cd"]) <= 0.0:
				cv["climb_cd"] = 1.4
				var cq2: Vector3 = _climb_out(leader.position, cv["endpos"])
				if cq2.distance_to(leader.position) > 0.4:
					var dlt2: Vector3 = cq2 - leader.position
					for m2 in live:
						m2.position = m2.position + dlt2
					cv["stuck"] = 0.0
					cv["path"] = []
					cv["pidx"] = 0
					path = []
					pidx = 0
		var speed_scale := 1.0
		if bool(leader.get_meta("injured", false)):
			speed_scale *= 0.62
		if lag > TETHER:
			speed_scale = 0.25
		var leader_moved := false
		if pidx >= path.size():
			# 路径走完了却离目标还很远（被预算截断、或中间被墙挡住绕不过去）→ 原地续算
			var endp: Vector3 = cv["endpos"]
			var dleft: float = Vector2(endp.x - leader.position.x, endp.z - leader.position.z).length()
			cv["rep"] = float(cv.get("rep", 0.0)) - delta
			if dleft > 2.2 and float(cv["rep"]) <= 0.0:
				cv["rep"] = 1.0
				var npth: Array = _nav_path_order(leader.position, endp)
				if npth.size() >= 3:
					cv["path"] = npth
					cv["pidx"] = 0
					path = npth
					pidx = 0
				elif dleft > 3.0:
					# 只能算出 1~2 个点（人站在楼边、判定格是墙）→ 当作没有路径，
					# 交给下面的方向扫描硬走，否则会"到达一个点→重算→又是同一个点"无限原地抖
					cv["path"] = []
					cv["pidx"] = 0
					path = []
					pidx = 0
		if OS.has_environment("CVD") and int(cv.get("dbg", 0)) < 4 and float(cv["t"]) > 2.0:
			cv["dbg"] = int(cv.get("dbg", 0)) + 1
			print("CVDBG pos=%.1f,%.1f end=%.1f,%.1f psz=%d pidx=%d moved=%s stuck=%.1f" % [leader.position.x, leader.position.z, float(cv["endpos"].x), float(cv["endpos"].z), path.size(), pidx, str(cv.get("moved", true)), float(cv.get("stuck", 0.0))])
			var pr: Array = _nav_path_order(leader.position, cv["endpos"])
			print("CVDBG replan sz=%d first=%s" % [pr.size(), str(pr[0] if pr.size() > 0 else Vector3.ZERO)])
		if pidx >= path.size():
			# 没路径可走（寻路算不到、或被河/楼切断）→ 方向扫描硬走，别原地罚站
			var endp3: Vector3 = cv["endpos"]
			var d3: Vector3 = Vector3(endp3.x - leader.position.x, 0.0, endp3.z - leader.position.z)
			if d3.length() > 1.3:
				var dir3: Vector3 = _steer_dir(leader.position, endp3, (cv.get("sdir", Vector3.ZERO) as Vector3))
				cv["sdir"] = dir3
				if wade:
					var dw: Vector3 = Vector3(endp3.x - leader.position.x, 0.0, endp3.z - leader.position.z).normalized()
					if dw != Vector3.ZERO:
						dir3 = dw
				if dir3 == Vector3.ZERO:
					var nud: Vector3 = _escape_step(leader.position, endp3)
					if nud == Vector3.ZERO or nud == leader.position:
						nud = _push_out_bld(leader.position)
					if nud != Vector3.ZERO and nud != leader.position:
						leader.position = nud
						leader_moved = true
						cv["trail"].append(nud)
				if dir3 != Vector3.ZERO:
					var bp6: Vector3 = leader.position
					var np6: Vector3 = leader.position + dir3 * UNIT_SPEED * speed_scale * delta
					if wade:
						var ws2: Array = _wade_step(leader.position, dir3, maxf(UNIT_SPEED * speed_scale * delta, 0.55))
						if float(ws2[2]) > 0.004:
							dir3 = ws2[0]
							np6 = ws2[1]
						if float(ws2[2]) <= 0.004 or float(cv.get("stuck", 0.0)) > 6.0:
							if float(cv.get("ghost", 0.0)) <= 0.0:
								cv["ghost"] = 1.2
							np6 = leader.position + dir3 * maxf(UNIT_SPEED * speed_scale * delta, 0.55) * 1.6
					else:
						np6 = _avoid_buildings(np6)
						np6 = _slide_walls(np6, 0.30)
						np6 = _water_step(leader.position, np6)
					leader.position = np6
					cv["facing"] = atan2(dir3.x, dir3.z)
					leader.rotation.y = float(cv["facing"])
					leader_moved = Vector2(np6.x - bp6.x, np6.z - bp6.z).length() > 0.004
		if pidx < path.size() and path.size() <= 1:
			var dfar: float = Vector2(float(cv["endpos"].x) - leader.position.x, float(cv["endpos"].z) - leader.position.z).length()
			if dfar > 4.0:
				path = []
				cv["path"] = []
				pidx = 0
				cv["pidx"] = 0
		if pidx < path.size():
			var wp: Vector3 = path[pidx]
			var to_wp := Vector3(wp.x - leader.position.x, 0.0, wp.z - leader.position.z)
			var wd: float = to_wp.length()
			if wd <= 1.2:
				pidx += 1
				cv["pidx"] = pidx
				leader_moved = true
			else:
				var stp: float = min(UNIT_SPEED * speed_scale * delta, wd)
				var before_p: Vector3 = leader.position
				var dirm: Vector3 = to_wp.normalized()
				if not wade and not _dir_clear(leader.position, dirm, maxf(0.85, nav_cell * 0.55)):
					var ds: Vector3 = _steer_dir(leader.position, wp, (cv.get("sdir", Vector3.ZERO) as Vector3))
					cv["sdir"] = ds
					if ds != Vector3.ZERO:
						dirm = ds
				var np: Vector3 = leader.position + dirm * stp
				if wade:
					var ws: Array = _wade_step(leader.position, dirm, maxf(stp, 0.55))
					if float(ws[2]) > 0.004:
						dirm = ws[0]
						np = ws[1]
						cv["facing"] = atan2(dirm.x, dirm.z)
						leader.rotation.y = float(cv["facing"])
					if float(ws[2]) <= 0.004 or float(cv.get("stuck", 0.0)) > 6.0:
						# 七个方向都只是原地打滑（人卡在楼缝/楼体里绕不出去）：
						# 忽略楼体朝目标直接穿出去，等真的靠近目标 1.2 米再恢复碰撞
						if float(cv.get("ghost", 0.0)) <= 0.0:
							cv["ghost"] = 1.2
						np = leader.position + dirm * maxf(stp, 0.55) * 1.6
						cv["facing"] = atan2(dirm.x, dirm.z)
						leader.rotation.y = float(cv["facing"])
				else:
					np = _avoid_buildings(np)
					np = _slide_walls(np, 0.30)
					np = _water_step(leader.position, np)

				leader.position = np
				leader_moved = np.distance_to(before_p) > 0.001
				cv["moved"] = leader_moved
				cv["facing"] = atan2(to_wp.x, to_wp.z)
				leader.rotation.y = float(cv["facing"])
			# 路点卡住看门狗：一直被推来推去却离这个点越来越远，就跳过去继续走，
			# 否则会在一个点上来回横跳几十秒（用户看到的就是"原地不动"）
			if pidx < path.size():
				var w0: Vector3 = path[pidx]
				var wd0: float = Vector2(w0.x - leader.position.x, w0.z - leader.position.z).length()
				if int(cv.get("wp_pidx", -1)) != pidx:
					cv["wp_min"] = wd0
					cv["wp_t"] = 0.0
				elif wd0 < float(cv.get("wp_min", 999.0)) - 0.10:
					cv["wp_min"] = wd0
					cv["wp_t"] = 0.0
				else:
					cv["wp_t"] = float(cv.get("wp_t", 0.0)) + delta
				cv["wp_d"] = wd0
				cv["wp_pidx"] = pidx
				if float(cv["wp_t"]) > 0.8:
					cv["wp_t"] = 0.0
					pidx += 1
					cv["pidx"] = pidx

		var trail: Array = cv["trail"]
		var last_cr: Vector3 = trail[trail.size() - 1]
		if Vector2(leader.position.x - last_cr.x, leader.position.z - last_cr.z).length() >= 1.0:
			trail.append(leader.position)
			while trail.size() > 80:
				trail.pop_front()

		# 总进度看门狗：位置在原地小幅抖动也算"在动"，所以不能只看有没有位移，
		# 得看"离目标最近距离有没有变近"。三秒没有更近就当作卡住，尝试脱困；连着几次还不行就明说。
		var dgoal: float = Vector2(float(cv["endpos"].x) - leader.position.x, float(cv["endpos"].z) - leader.position.z).length()
		# 绕过一栋楼时"离目标的直线距离"会暂时变大，但只要人真的在走（1.2 米以上）就不算卡住，
		# 否则绕路绕到一半会被"走不到那儿"直接掐掉
		var ndp: Vector3 = cv.get("ndp", leader.position)
		if Vector2(leader.position.x - ndp.x, leader.position.z - ndp.z).length() > 1.2:
			cv["ndp"] = leader.position
			cv["noprog"] = 0.0
			cv["best_d"] = dgoal
		if dgoal < float(cv.get("best_d", 9999.0)) - 0.35:
			cv["best_d"] = dgoal
			cv["noprog"] = 0.0
		else:
			cv["noprog"] = float(cv.get("noprog", 0.0)) + delta
		if float(cv["noprog"]) > 3.0:
			cv["noprog"] = 0.0
			cv["tries"] = int(cv.get("tries", 0)) + 1
			var esc2: Vector3 = _escape_step(leader.position, cv["endpos"])
			if esc2 == Vector3.ZERO or esc2 == leader.position:
				esc2 = _unstick_spiral(leader.position)
			if (esc2 == Vector3.ZERO or esc2 == leader.position) and _nav_b(_nav_wc(leader.position)):
				esc2 = _push_out_bld(leader.position)
			if esc2 != leader.position:
				leader.position = esc2
				cv["trail"].append(esc2)
				leader_moved = true
			if int(cv["tries"]) >= 2 and dgoal > 6.0:
				var dvec2: Vector3 = Vector3(float(cv["endpos"].x) - leader.position.x, 0.0, float(cv["endpos"].z) - leader.position.z)
				if dvec2.length() > 0.01:
					var u3: Vector3 = dvec2.normalized()
					var hop := 2.0
					while hop <= 9.0:
						var cand2: Vector3 = leader.position + u3 * hop
						if _free_at(cand2) and not _nav_b(_nav_wc(cand2)):
							leader.position = cand2
							cv["trail"] = [cand2]
							cv["path"] = []
							cv["pidx"] = 0
							cv["best_d"] = 9999.0
							cv["noprog"] = 0.0
							cv["ndp"] = cand2
							leader_moved = true
							break
						hop += 1.5
			# 以前试 8 次就把指令直接取消，人就地站住——用户看到的就是"转两下不动了，永远过不去"。
			# 玩家的指令不该被动丢掉，卡住就继续脱困（每 1.4 秒一次），直到真的走到。
			if int(cv["tries"]) >= 8:
				cv["tries"] = 0

		if leader_moved:
			cv["stuck_t"] = 0.0
		else:
			cv["stuck_t"] = float(cv["stuck_t"]) + delta
			if float(cv["stuck_t"]) > 1.2:
				cv["stuck_t"] = 0.0
				# 先小步挪一格脱困，实在四周都站不下才瞬移
				if OS.has_environment("CVD2"):
					print("STUCKDBG pos=%.2f,%.2f nb=%d freeAt=%s why=%s" % [leader.position.x, leader.position.z, _bld_query(leader.position, 0.6).size(), str(_free_at(leader.position)), _nav_why(leader.position)])
				var esc: Vector3 = _escape_step(leader.position, cv["endpos"])
				if esc == Vector3.ZERO or esc == leader.position:
					if _nav_b(_nav_wc(leader.position)):
						var po: Vector3 = _push_out_bld(leader.position)
						if po != leader.position:
							leader.position = po
							leader_moved = true
							cv["trail"] = [po]
							cv["path"] = _nav_path_order(po, cv["endpos"])
							cv["pidx"] = 0
							continue
				if esc == Vector3.ZERO:
					# 四周连半步的落脚点都没有（卡进墙缝/楼角落）→ 直接挪出去一点，别让人永远僵在那儿
					esc = _unstick_spiral(leader.position)
				if esc != Vector3.ZERO and esc != leader.position:
					leader.position = esc
					leader_moved = true
					cv["trail"].append(esc)
				var unp := _unstick_pos(leader.position)
				if unp != leader.position:
					leader.position = unp
					cv["trail"] = [unp]
				var npth2: Array = _nav_path_order(leader.position, cv["endpos"])
				if npth2.size() > 1:
					cv["path"] = npth2
					cv["pidx"] = 0
					path = npth2
					pidx = 0
				elif pidx < path.size():
					pidx += 1
					cv["pidx"] = pidx
				for fi2 in range(live.size()):
					var fu: Node3D = live[fi2]
					if fu == leader:
						continue
					var ft2: Vector3 = _member_world_target(cv, fi2)["p"]
					if Vector2(fu.position.x - ft2.x, fu.position.z - ft2.z).length() > TETHER:
						fu.position = _avoid_buildings(ft2)
						fu.set_meta("catch_path", [])

		tgts.clear()
		for idx2 in range(live.size()):
			tgts.append(_member_world_target(cv, idx2))

		for idx2 in range(live.size()):
			var u: Node3D = live[idx2]
			if u == leader:
				continue
			var goal: Vector3 = tgts[idx2]["p"]
			var to_goal := Vector3(goal.x - u.position.x, 0.0, goal.z - u.position.z)
			var gd: float = to_goal.length()
			if gd <= 2.2:

				u.set_meta("catch_path", [])
				if gd > 0.05:
					var s2: float = min(UNIT_SPEED * delta, gd)
					var np2: Vector3 = u.position + to_goal.normalized() * s2
					np2 = _avoid_buildings(np2)
					np2 = _slide_walls(np2, 0.30)
					np2 = _water_step(u.position, np2)
					u.position = np2
					u.rotation.y = atan2(to_goal.x, to_goal.z)
			else:

				var ct: float = float(u.get_meta("catch_t", 0.0)) - delta
				var cp: Array = u.get_meta("catch_path", [])
				if cp.is_empty() or ct <= 0.0:
					cp = _nav_path(u.position, goal)
					u.set_meta("catch_path", cp)
					u.set_meta("catch_pidx", 0)
					u.set_meta("catch_t", 0.5)
				var cpidx: int = int(u.get_meta("catch_pidx", 0))
				var aim: Vector3 = goal
				if cp.size() > 0 and cpidx < cp.size():
					aim = cp[cpidx]
					if Vector2(aim.x - u.position.x, aim.z - u.position.z).length() <= 0.8:
						cpidx += 1
						u.set_meta("catch_pidx", cpidx)
						aim = goal if cpidx >= cp.size() else cp[cpidx]
				var to_aim := Vector3(aim.x - u.position.x, 0.0, aim.z - u.position.z)
				if to_aim.length() > 0.05:
					var as2: float = min(UNIT_SPEED * delta, to_aim.length())
					var daim: Vector3 = to_aim.normalized()
					if not _dir_clear(u.position, daim, maxf(0.8, nav_cell * 0.5)):
						var dsu: Vector3 = _steer_dir(u.position, aim, (u.get_meta("sdir", Vector3.ZERO) as Vector3))
						u.set_meta("sdir", dsu)
						if dsu != Vector3.ZERO:
							daim = dsu
					var np3: Vector3 = u.position + daim * as2
					np3 = _avoid_buildings(np3)
					np3 = _slide_walls(np3, 0.30)
					np3 = _water_step(u.position, np3)
					u.position = np3
					u.rotation.y = atan2(to_aim.x, to_aim.z)

		if pidx >= path.size():
			var all_close := true
			for idx2 in range(live.size()):
				var g2: Vector3 = _member_world_target(cv, idx2)["p"]
				if Vector2(live[idx2].position.x - g2.x, live[idx2].position.z - g2.z).length() > 1.3:
					all_close = false
					break
			# 以前只要队员在队长身边站齐就算"到了"，哪怕离玩家点的位置还有几十米
			# （路径被预算截断时就是这样），于是人走到半路突然全体立正、一动不动。
			var dend: float = Vector2(float(cv["endpos"].x) - leader.position.x, float(cv["endpos"].z) - leader.position.z).length()
			if all_close and dend < 3.2:
				_finish_convoy(cv)
				finished.append(cv)
			else:
				var ep: Vector3 = cv.get("endpos", leader.position)
				var to_ep := Vector3(ep.x - leader.position.x, 0.0, ep.z - leader.position.z)
				if to_ep.length() > 1.3:
					var stp2: float = min(UNIT_SPEED * delta, to_ep.length())
					var dep: Vector3 = to_ep.normalized()
					if not _dir_clear(leader.position, dep, maxf(0.85, nav_cell * 0.55)):
						var dse: Vector3 = _steer_dir(leader.position, ep, (cv.get("sdir", Vector3.ZERO) as Vector3))
						cv["sdir"] = dse
						if dse != Vector3.ZERO:
							dep = dse
					var np4: Vector3 = leader.position + dep * stp2
					np4 = _avoid_buildings(np4)
					np4 = _slide_walls(np4, 0.30)
					np4 = _water_step(leader.position, np4)
					leader.position = np4
				var lp0: Vector3 = cv.get("last_p", leader.position)
				if Vector2(leader.position.x - lp0.x, leader.position.z - lp0.z).length() < 0.05:
					cv["nm"] = float(cv.get("nm", 0.0)) + delta
				else:
					cv["nm"] = 0.0
				cv["last_p"] = leader.position
				if float(cv.get("nm", 0.0)) > 1.6 and to_ep.length() > 3.0:
					# 原来是撑过 3 秒就"悄悄收队"，玩家看到的就是——人走到这儿忽然不动了。
					# 现在先重新规划（会绕河、绕楼），连续 4 次都过不去才收队并给提示。
					cv["nm"] = 0.0
					var unp3 := _unstick_pos(leader.position)
					if unp3 != leader.position:
						leader.position = unp3
						cv["trail"] = [unp3]
					cv["fail"] = int(cv.get("fail", 0)) + 1
					if int(cv["fail"]) <= 4:
						var np5: Array = _nav_path_order(leader.position, ep)
						if np5.size() > 1:
							cv["path"] = np5
							cv["pidx"] = 1
							path = np5
							pidx = 1
							cv["fail"] = 0
							_toast("路被挡住，正在绕行")
						else:
							_toast("前面过不去（河或楼挡住了）")
					else:
						_toast("到不了那儿：中间隔着河或楼，换个地方下指令")
						_finish_convoy(cv)
						finished.append(cv)
	for cv in finished:
		convoys.erase(cv)


func _finish_convoy(cv: Dictionary) -> void :
	var end_kind: String = str(cv["end"])
	var b: Dictionary = cv["bld"]
	var si := -1
	for u in cv["members"]:
		if is_instance_valid(u) and int(u.get_meta("squad", -1)) >= 0:
			si = int(u.get_meta("squad", -1))
			break
	for u in cv["members"]:
		if not is_instance_valid(u):
			continue
		u.set_meta("convoy", null)
		match end_kind:
			"station":
				u.set_meta("stationing", false)
				u.set_meta("state", "guard")
				_set_inside(u, true)
			"bld":

				if not b.is_empty() and float(b.get("stock", 0.0)) > 0.0:
					u.set_meta("state", "work")
					_set_inside(u, true)
				else:
					u.set_meta("bld", {})
					u.set_meta("state", "idle")
					_set_inside(u, false)
			_:
				u.set_meta("state", "idle")
				_set_inside(u, false)
	if not b.is_empty():
		b["workers"] = _count_bld_workers(b)


func _squad_centroid(i: int) -> Vector3:
	var sp := Vector3.ZERO
	var n := 0
	for u in squads[i]:
		if is_instance_valid(u):
			sp += u.position
			n += 1
	if n == 0:
		return camp_pos
	return sp / float(n)



func _squad_anchor(i: int) -> Dictionary:
	var centroid := Vector3.ZERO
	var n := 0
	var n_inside := 0
	var bld: Dictionary = {}
	for u in squads[i]:
		if not is_instance_valid(u):
			continue
		centroid += u.position
		n += 1
		if bool(u.get_meta("inside", false)):
			n_inside += 1
			if bld.is_empty():
				bld = u.get_meta("bld", {})
	if n == 0:
		return {"base": camp_pos, "anchor_y": 5.0}
	centroid /= float(n)
	if n_inside == n and not bld.is_empty():
		return {
			"base": Vector3(bld["pos"].x, 0.0, bld["pos"].z), 
			"anchor_y": float(bld["h"]) + 0.6, 
		}

	return {"base": centroid, "anchor_y": 6.5}


func _selection_centroid() -> Vector3:
	var sp := Vector3.ZERO
	var n := 0
	for u in selected_units:
		if is_instance_valid(u):
			sp += u.position
			n += 1
	if n == 0:
		return cam_target
	return sp / float(n)

func _is_in_view(pos: Vector3) -> bool:
	var cam_fwd: Vector3 = - cam.global_transform.basis.z
	if cam_fwd.dot(pos - cam.global_position) < 0.0:
		return false
	var sp: Vector2 = cam.unproject_position(pos)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return sp.x >= 0.0 and sp.y >= 0.0 and sp.x <= vp.x and sp.y <= vp.y

func _start_cam_fly(target: Vector3) -> void :
	var to := Vector3(clamp(target.x, -1050.0, 1050.0), 0.0, clamp(target.z, -1050.0, 1050.0))
	var dist: float = cam_target.distance_to(to)
	if dist < 0.5:
		cam_target = to
		_update_camera()
		return
	pan_vel = Vector2.ZERO
	cam_fly_from = cam_target
	cam_fly_to = to
	cam_fly_t = 0.0
	cam_fly_dur = clamp(0.3 + dist / 1200.0, 0.35, 1.0)
	cam_fly_active = true

func _cam_fly_tick(delta: float) -> void :
	if not cam_fly_active:
		return
	cam_fly_t += delta / cam_fly_dur
	var x: float = clamp(cam_fly_t, 0.0, 1.0)
	var e: float = x * x * (3.0 - 2.0 * x)
	cam_target = cam_fly_from.lerp(cam_fly_to, e)
	_update_camera()
	if cam_fly_t >= 1.0:
		cam_target = cam_fly_to
		cam_fly_active = false
		_update_camera()

func _start_cam_transition(to_t: Vector3, to_d: float, dur: float) -> void :
	pan_vel = Vector2.ZERO
	cam_fly_active = false
	cam_trans_from_t = cam_target
	cam_trans_to_t = to_t
	cam_trans_from_d = cam_dist
	cam_trans_to_d = to_d
	cam_trans_t = 0.0
	cam_trans_dur = max(0.1, dur)
	cam_trans_active = true

func _cam_transition_tick(delta: float) -> void :
	if not cam_trans_active:
		return
	cam_trans_t += delta / cam_trans_dur
	var x: float = clamp(cam_trans_t, 0.0, 1.0)
	var e: float = x * x * (3.0 - 2.0 * x)
	cam_target = cam_trans_from_t.lerp(cam_trans_to_t, e)
	cam_dist = lerp(cam_trans_from_d, cam_trans_to_d, e)
	_update_camera()
	if cam_trans_t >= 1.0:
		cam_target = cam_trans_to_t
		cam_dist = cam_trans_to_d
		cam_trans_active = false
		_update_camera()

func _center_selection_if_needed() -> void :
	if selected_units.is_empty():
		return
	var c := _selection_centroid()
	if not _is_in_view(c):
		_start_cam_fly(Vector3(c.x, 0.0, c.z))
		_toast("视角已归位到选中队伍")


func _squad_state_text(i: int) -> String:
	if squads[i].is_empty():
		return "空"
	var u: Node3D = squads[i][0]
	var stx: String = str(u.get_meta("state", "idle"))
	match stx:
		"riding":
			return "乘车"
		"guard", "inside":
			return "驻守"
		"move", "goto":
			return "移动"
		_:
			return "待命"



func _squad_all_riding(i: int) -> bool:
	if squads[i].is_empty():
		return false
	for u in squads[i]:
		if not is_instance_valid(u) or str(u.get_meta("state", "")) != "riding":
			return false
	return true



func _apply_icon_scale(f: float) -> void :
	if absf(f - _icon_f) < 0.1:
		return
	_icon_f = f

	var fi: float = minf(f, 4.5)
	var keep: Array = []
	for s in _type_icons:
		if is_instance_valid(s):
			s.pixel_size = 0.032 * fi
			keep.append(s)
	_type_icons = keep
	if _hq_lbl != null and is_instance_valid(_hq_lbl):
		_hq_lbl.pixel_size = 0.022 * fi


var marker_dt_ms: int = 0
var _mark_dbg_ms := 0

func _update_markers() -> void :
	if OS.has_environment("MARKDBG") and Time.get_ticks_msec() - _mark_dbg_ms > 900:
		_mark_dbg_ms = Time.get_ticks_msec()
		var szs: Array = []
		for ii in range(squads.size()):
			szs.append(squads[ii].size())
		print("MARKDBG tick markers=", squad_markers.size(), " squads=", szs, " veh=", vehicles.size())
	if squad_markers.size() < 5:
		return
	var dtk: float = 0.016
	var nowmk: int = Time.get_ticks_msec()
	if marker_dt_ms > 0:
		dtk = clampf(float(nowmk - marker_dt_ms) / 1000.0, 0.001, 0.12)
	marker_dt_ms = nowmk
	const BOX_HALF := 2.3

	var zd: float = clamp(cam_dist / 34.0, 1.0, 12.0)

	_apply_icon_scale(zd)
	var cluster_r: float = 3.2 * zd
	# 是否算“同一列”按屏幕像素距离判定，缩放变化时观感稳定
	var cluster_px: float = _marker_cluster_px()

	var SPACING: float = 5.75 * zd

	var screen_up: Vector3 = cam.global_basis.y

	var entries: Array = []
	for i in range(5):
		var mk: Node3D = squad_markers[i]
		if squads[i].is_empty() or phase == "pick" or _squad_all_riding(i):
			mk.visible = false
		else:
			mk.visible = true
			# 牌子顶上那排小方块 = 这个队几个人（《无感染区》那种一眼数人的做法）
			var ncnt: int = squads[i].size()
			if int(mk.get_meta("pips", -1)) != ncnt:
				mk.set_meta("pips", ncnt)
				var ic2: Sprite3D = mk.get_node_or_null("Icon")
				if ic2 != null:
					ic2.texture = _marker_texture(Color(mk.get_meta("col")), ncnt)
			var an: Dictionary = _squad_anchor(i)
			entries.append({"node": mk, "base": an["base"], "anchor_y": an["anchor_y"], "kind": 0, "si": i, "sel": selected_squads.has(i)})
	for v in vehicles:
		var mk2: Node3D = v.get("marker", null)
		if not _fog_explored(v["node"].position):
			if mk2 != null and is_instance_valid(mk2):
				mk2.visible = false
			continue
		var occupied: bool = int(v["riders"].size()) > 0
		# 用户要求：空车白、有人上车的车绿
		var vcol: Color = Color(0.22, 0.94, 0.52) if occupied else Color(1.0, 1.0, 1.0)
		var vkind: String = str(v.get("type", "pickup"))
		var nride: int = int(v["riders"].size())
		if mk2 == null:
			mk2 = _make_car_marker(vcol, vkind)
			mk2.set_meta("pips", nride)
			v["marker"] = mk2
		else:
			_refresh_car_marker_color(mk2, vcol, vkind, nride)
		entries.append({"node": mk2, "base": v["node"].position, "anchor_y": 2.2, "kind": 1, "si": -1, "sel": selected_vehicle == v})

	var used: Array = []
	for e in entries:
		if used.has(e):
			continue
		var group: Array = [e]
		used.append(e)
		for o in entries:
			if used.has(o):
				continue
			for g in group:
				var hd: float = (cam.unproject_position(o["base"]) - cam.unproject_position(g["base"])).length()
				if hd < cluster_px:
					group.append(o)
					used.append(o)
					break

		group.sort_custom( func(a, b): return a["kind"] < b["kind"])
		var group_base: Vector3 = group[0]["base"]

		var lift: float = clampf((cam_dist - 70.0) * 0.14, 0.0, 140.0)
		var base_y: float = float(group[0]["anchor_y"]) + lift
		# 队伍多时整列自适应压缩，保证一摞卡槽不会顶出屏幕
		var now_ms5: int = Time.get_ticks_msec()
		var expanded := false
		for ex in marker_expand:
			if int(ex[1]) > now_ms5 and _marker_same_col(ex[0] as Vector3, group_base):
				expanded = true
		var card_h: float = 128.0 * 0.0254 * zd
		var exp_t: float = 1.0 if expanded else 0.0
		# 俯视时世界 Y 在屏幕上几乎不动，堆叠必须沿“屏幕向上”方向排，否则会叠成一坨
		var upv: Vector3 = cam.global_transform.basis.y
		var anchor: Vector3 = Vector3(group_base.x, base_y, group_base.z)
		var bottom_i: int = group.size() - 1
		# 每张卡各自平滑插值；最下面那张先响应，往上依次延迟
		var e_arr: Array = []
		for k in group.size():
			var nd: Node3D = group[k]["node"]
			var e_k: float = float(nd.get_meta("exp", exp_t))
			e_k = lerpf(e_k, exp_t, clampf(dtk * (7.5 + float(bottom_i - k) * 1.1), 0.0, 1.0))
			if absf(e_k - exp_t) < 0.015:
				e_k = exp_t
			nd.set_meta("exp", e_k)
			e_arr.append(e_k)
		# 以最下面那张为基准（它本身不动），逐段往上累加间距
		var y_pos: Array = []
		y_pos.resize(group.size())
		var yc: float = 0.0
		var kk: int = bottom_i
		while kk >= 0:
			y_pos[kk] = yc
			yc += card_h * lerpf(0.5, 1.03, float(e_arr[kk]))
			kk -= 1
		# 展开后整列若顶到屏幕上沿，整摞向下平移，别被屏幕裁掉
		if group.size() > 1 and is_instance_valid(cam):
			var vpy: float = get_viewport().get_visible_rect().size.y
			var pxu: float = maxf((cam.unproject_position(anchor + upv) - cam.unproject_position(anchor)).length(), 1.0)
			var tops: Vector2 = cam.unproject_position(anchor + upv * (float(y_pos[0]) + card_h * 0.62))
			var lim_y: float = 52.0 * clampf(vpy / 720.0, 0.6, 3.0)
			if tops.y < lim_y:
				anchor += upv * (-(lim_y - tops.y) / pxu)
		var stack_i := 0
		for g in group:
			var node: Node3D = g["node"]
			var pop: float = float(node.get_meta("pop", 1.0))
			if pop < 1.0:
				pop = minf(1.0, pop + 0.16)
				node.set_meta("pop", pop)
			var pe: float = 1.0 - pow(1.0 - pop, 3.0)
			node.scale = Vector3.ONE * zd * (0.45 + 0.55 * pe)
			node.position = anchor + upv * float(y_pos[stack_i])

			var line: Node3D = node.get_node_or_null("Line")
			if line != null:
				# 杆子挂在牌子下面，必须从"牌底"一直连到地面那个人脚下。
				# 长度按卡片的真实半高（图标像素×卡片在贴图里的占比）算，牌子放大缩小都不断
				if stack_i == bottom_i:
					var ic0: Sprite3D = node.get_node_or_null("Icon")
					var px0: float = 0.0218
					if ic0 != null:
						px0 = ic0.pixel_size
					var is_car: bool = node.get_meta("kind", null) != null
					var hz: float = (42.0 if is_car else 48.0) * px0   # 卡片半高（本地单位）：队伍卡 96px / 汽车卡 84px
					var sc: float = maxf(0.001, node.scale.y)
					var gap_w: float = float(node.position.y) - float(group_base.y) - hz * sc
					if OS.has_environment("MARKDBG") and Time.get_ticks_msec() - _mark_dbg_ms > 900 and g["kind"] == 0 and int(g["si"]) == 0:
						_mark_dbg_ms = Time.get_ticks_msec()
						print("MARKDBG y=", snappedf(node.position.y, 0.01), " gy=", snappedf(float(group_base.y), 0.01), " sc=", snappedf(sc, 0.01), " hz=", snappedf(hz, 0.01), " gap=", snappedf(gap_w, 0.01))
					var shade: Node3D = node.get_node_or_null("LineShade")
					if gap_w > 0.12:
						var L_loc: float = gap_w / sc
						line.visible = true
						line.top_level = false
						line.position = Vector3(0.0, - (hz + L_loc * 0.5), 0.0)
						line.scale = Vector3(0.30, L_loc, 0.30)
						line.rotation = Vector3.ZERO
						if shade != null:
							shade.visible = true
							shade.top_level = false
							shade.position = Vector3(0.0, - (hz + L_loc * 0.5), 0.0)
							shade.scale = Vector3(0.52, L_loc + 0.12, 0.52)
					else:
						line.visible = false
						if shade != null:
							shade.visible = false
				else:
					line.visible = false
					var sh2: Node3D = node.get_node_or_null("LineShade")
					if sh2 != null:
						sh2.visible = false

			var high: Node3D = node.get_node_or_null("High")
			if high != null:
				high.visible = bool(g["sel"])
				var br2: float = 1.0 + (0.07 * sin(float(Time.get_ticks_msec()) * 0.0065) if high.visible else 0.0)
				high.scale = Vector3.ONE * br2
				if high is Sprite3D:
					(high as Sprite3D).render_priority = 9 + stack_i

			var face_sp: Node3D = node.get_node_or_null("Icon")
			if face_sp is Sprite3D:
				(face_sp as Sprite3D).render_priority = 10 + stack_i

			var face_basis: Basis = cam.global_transform.basis.scaled(Vector3.ONE * zd)
			for facen in [high, face_sp]:
				if facen != null and is_instance_valid(cam):
					facen.global_basis = face_basis
			# 堆叠成卡槽列时，字母挪到卡片左侧，避免压住上面那张卡
			var letter: Label3D = node.get_node_or_null("Letter") as Label3D
			if letter != null:
				if group.size() > 1:
					letter.position = Vector3(1.28, 1.52, 0.0)
					letter.font_size = 40
					letter.render_priority = 11 + stack_i
				else:
					letter.position = Vector3(0.0, 2.95, 0.0)
					letter.font_size = 44
					letter.render_priority = 11
			stack_i += 1


func _ray_to_rect_edge(center: Vector2, dir: Vector2, half: Vector2) -> Vector2:
	var tx := 99999.0
	if abs(dir.x) > 0.0001:
		tx = half.x / abs(dir.x)
	var ty := 99999.0
	if abs(dir.y) > 0.0001:
		ty = half.y / abs(dir.y)
	return center + dir * min(tx, ty)

func _edge_point(world: Vector3) -> Vector2:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = vp * 0.5
	var mk_half := 21.0
	var half_x: float = center.x - 34.0
	var half_y: float = center.y - 34.0
	var top_half: float = center.y - (50.0 + mk_half + 6.0)
	var cpos: Vector3 = cam.global_position
	var rel: Vector3 = world - cpos
	var fwd: Vector3 = - cam.global_transform.basis.z
	var d: Vector2
	if fwd.dot(rel) > 0.5:
		d = cam.unproject_position(world) - center
	else:
		var right: Vector3 = cam.global_transform.basis.x
		var up: Vector3 = cam.global_transform.basis.y
		d = Vector2(right.dot(rel), up.dot(rel))
	if d.length() < 1.0:
		d = Vector2(0.0, 1.0)
	var dirn: Vector2 = d.normalized()
	var hy: float = top_half if dirn.y < 0.0 else half_y
	return _ray_to_rect_edge(center, dirn, Vector2(half_x, hy))

func _panel_forbidden(pad: float) -> Array:
	var forb: Array = []
	forb.append(ui_root.get_node("TopBar").get_global_rect())
	var tn: Node = ui_root.get_node_or_null("TaskPanel")
	if tn != null and tn.visible:
		forb.append(tn.get_global_rect())
	if bld_panel != null and bld_panel.visible:
		forb.append(bld_panel.get_global_rect())
	if squad_list_panel != null and squad_list_panel.visible:
		forb.append(squad_list_panel.get_global_rect())
	var bn: Node = ui_root.get_node_or_null("BottomBar")
	if bn != null and bn.visible:
		forb.append(bn.get_global_rect())
	var out: Array = []
	for r in forb:
		out.append(r.grow(pad))
	return out

func _free_edge_segments(horizontal: bool, fixed: float, lo: float, hi: float, forb: Array) -> Array:
	var blocks: Array = []
	for fr in forb:
		if horizontal:
			if fr.position.y <= fixed and fr.end.y >= fixed:
				blocks.append(Vector2(max(lo, fr.position.x), min(hi, fr.end.x)))
		else:
			if fr.position.x <= fixed and fr.end.x >= fixed:
				blocks.append(Vector2(max(lo, fr.position.y), min(hi, fr.end.y)))
	blocks.sort_custom( func(a, b): return a.x < b.x)
	var segs: Array = []
	var cur: float = lo
	for bv in blocks:
		if bv.x > hi:
			break
		if bv.y < lo:
			continue
		if bv.x > cur:
			if horizontal:
				segs.append([Vector2(cur, fixed), Vector2(bv.x, fixed)])
			else:
				segs.append([Vector2(fixed, cur), Vector2(fixed, bv.x)])
		cur = max(cur, bv.y)
	if cur < hi:
		if horizontal:
			segs.append([Vector2(cur, fixed), Vector2(hi, fixed)])
		else:
			segs.append([Vector2(fixed, cur), Vector2(fixed, hi)])
	return segs

func _closest_on_segments(pt: Vector2, segs: Array) -> Vector2:
	var best: Vector2 = pt
	var bestd := 1e+18
	for seg in segs:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var ab: Vector2 = b - a
		var t: float = clamp((pt - a).dot(ab) / max(0.0001, ab.dot(ab)), 0.0, 1.0)
		var q: Vector2 = a + ab * t
		var d: float = (q - pt).length_squared()
		if d < bestd:
			bestd = d
			best = q
	return best

func _avoid_panels(pt: Vector2) -> Vector2:
	var h := 21.0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var top_y := 77.0
	var side_x := 34.0
	var bottom_y: float = vp.y - 34.0
	var right_x: float = vp.x - 34.0

	var forb: Array = _panel_forbidden(0.0)
	var segs: Array = []
	segs += _free_edge_segments(true, top_y, side_x, right_x, forb)
	segs += _free_edge_segments(true, bottom_y, side_x, right_x, forb)
	segs += _free_edge_segments(false, side_x, top_y, bottom_y, forb)
	segs += _free_edge_segments(false, right_x, top_y, bottom_y, forb)
	return _closest_on_segments(pt, segs)


func _update_edge_markers() -> void :
	if edge_markers.size() < 5:
		return
	for i in range(5):
		var em: TextureRect = edge_markers[i]
		if squads[i].is_empty() or phase == "pick" or phase == "menu":
			em.visible = false
			continue
		var base: Vector3 = _squad_centroid(i)
		if _is_in_view(base):
			em.visible = false
		else:
			var ep: Vector2 = _avoid_panels(_edge_point(base))
			em.position = ep - em.size * 0.5
			em.visible = true
			if is_instance_valid(squad_markers[i]):
				squad_markers[i].visible = false


func _toggle_squad_list() -> void :
	squad_list_panel.visible = not squad_list_panel.visible
	if squad_list_panel.visible:
		_refresh_squad_list()



func _squad_cycle_weapon(i: int) -> void :
	if i < 0 or i >= squad_weapon.size():
		return
	var nk: String = _next_wpn(_squad_wkey(i))
	var wd: Dictionary = _wpn(nk)
	if not _can_buy_wpn(nk):
		_toast("换%s不够：要 %d 研究 / %d 废料 / %d 弹药" % [str(wd["n"]), int(wd["tech"]), int(wd["scrap"]), int(wd["ammo_cost"])])
		return
	_pay_wpn(nk)
	squad_weapon[i] = nk
	_toast("%s队换装%s：伤害 %d · 射程 %d 米" % [SQUAD_LETTERS[i], str(wd["n"]), int(wd["dmg"]), int(wd["rng"])])
	_play_sfx(SFX_BUILD, -10.0)
	_refresh_squad_list()
	_save_game()

func _squad_dismount(i: int) -> void :
	var v: Dictionary = {}
	for cv in vehicles:
		for u in squads[i]:
			if cv["riders"].has(u):
				v = cv
				break
		if not v.is_empty():
			break
	if v.is_empty():
		return
	var saved_sel: Dictionary = selected_vehicle
	selected_vehicle = v
	_veh_dismount()
	selected_vehicle = saved_sel


func _refresh_squad_list() -> void :
	if not squad_list_panel.visible:
		return
	if is_instance_valid(lbl_idle_count):
		lbl_idle_count.text = "无业游民 %d 人" % _count_idle()
	for i in range(5):
		var row: Dictionary = squad_rows[i]
		var info: Label = row["info"]
		var prof_lb: Label = row["prof"]
		if squads[i].is_empty():
			info.text = "空队 · 点 + 编入无业游民"
			prof_lb.text = ""
			row["gun"].text = _wpn_name(_squad_wkey(i))
		else:
			info.text = "%s · %d 人" % [_squad_state_text(i), squads[i].size()]
			var tags: Array = []
			var eff_sum := 0.0
			for u in squads[i]:
				if not is_instance_valid(u):
					continue
				tags.append(_prof_name(u))
				eff_sum += _unit_eff(u)
			prof_lb.text = "%s · %s · 劳动 %d%%" % ["·".join(tags), _wpn_name(_squad_wkey(i)), int(100.0 * eff_sum / maxf(1.0, float(squads[i].size()))) ]
		var hprow: HBoxContainer = row["hprow"]
		for c in hprow.get_children():
			c.queue_free()
		var riding := false
		for u in squads[i]:
			if is_instance_valid(u) and str(u.get_meta("state", "")) == "riding":
				riding = true
				break
		row["getoff"].visible = riding
		for u in squads[i]:
			var pb := ProgressBar.new()
			pb.custom_minimum_size = Vector2(46, 14)
			pb.min_value = 0
			pb.max_value = 100
			pb.value = int(100.0 * float(u.get_meta("hp", UNIT_HP)) / UNIT_HP)
			pb.show_percentage = false
			pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hprow.add_child(pb)






func _build_pick_panel() -> void :
	pick_panel = PanelContainer.new()
	pick_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pick_panel.offset_left = -616
	pick_panel.offset_right = 616
	pick_panel.offset_top = -344
	pick_panel.offset_bottom = 344
	pick_panel.add_theme_stylebox_override("panel", _panel_style(0.985))
	ui_root.add_child(pick_panel)
	new_world_panel = pick_panel
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	pick_panel.add_child(pv)
	var ttl := Label.new()
	ttl.text = "选择地图 · 在真实地图上选点，再定范围"
	ttl.add_theme_font_size_override("font_size", 18)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(ttl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	pv.add_child(row)

	var lm := VBoxContainer.new()
	lm.add_theme_constant_override("separation", 4)
	row.add_child(lm)
	pick_map_box = Control.new()
	pick_map_box.custom_minimum_size = Vector2(600, 600)
	pick_map_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pick_map_box.clip_contents = true
	pick_map_box.mouse_filter = Control.MOUSE_FILTER_STOP
	pick_map_box.gui_input.connect(_pick_gui_input)
	lm.add_child(pick_map_box)
	pick_map_rect = TextureRect.new()
	pick_map_rect.position = Vector2.ZERO
	pick_map_rect.size = Vector2(600, 600)
	pick_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pick_map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	pick_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick_map_box.add_child(pick_map_rect)

	pick_mark = Panel.new()
	pick_mark.custom_minimum_size = Vector2(30, 30)
	pick_mark.size = Vector2(30, 30)
	pick_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pick_mark.visible = false
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0, 0, 0, 0)
	msb.border_color = Color(0.95, 0.85, 0.3, 0.95)
	msb.set_border_width_all(2)
	msb.corner_radius_top_left = 15
	msb.corner_radius_top_right = 15
	msb.corner_radius_bottom_left = 15
	msb.corner_radius_bottom_right = 15
	pick_mark.add_theme_stylebox_override("panel", msb)
	pick_map_box.add_child(pick_mark)

	var rm := VBoxContainer.new()
	rm.add_theme_constant_override("separation", 6)
	rm.custom_minimum_size = Vector2(580, 600)
	row.add_child(rm)
	var l1 := Label.new()
	l1.text = "世界名称"
	l1.add_theme_font_size_override("font_size", 15)
	rm.add_child(l1)
	new_world_name_edit = LineEdit.new()
	new_world_name_edit.placeholder_text = "默认：新世界"
	new_world_name_edit.custom_minimum_size = Vector2(560, 40)
	rm.add_child(new_world_name_edit)
	var l2 := Label.new()
	l2.text = "搜索地点（城市 / 街区 / 地名，联网）"
	l2.add_theme_font_size_override("font_size", 15)
	rm.add_child(l2)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	rm.add_child(srow)
	pick_search = LineEdit.new()
	pick_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_search.custom_minimum_size = Vector2(400, 40)
	pick_search.placeholder_text = "例如：西安 钟楼 / 宝鸡 凤翔 / 上海 外滩"
	pick_search.text_submitted.connect( func(_t): _pick_search_place())
	srow.add_child(pick_search)
	srow.add_child(_small_btn("搜索", func(): _pick_search_place(), 130, 40))
	var hint := Label.new()
	hint.text = "点左侧地图任意位置 = 把那里设为地图中心（黄圈为选定点）"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.72, 0.8, 0.72))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(560, 26)
	rm.add_child(hint)
	var l3 := Label.new()
	l3.text = "生成范围（以选定点为中心）"
	l3.add_theme_font_size_override("font_size", 15)
	rm.add_child(l3)
	var grow := HBoxContainer.new()
	grow.add_theme_constant_override("separation", 8)
	rm.add_child(grow)
	pick_size_btns.clear()
	for si in range(PICK_SIZES.size()):
		var sz: float = float(PICK_SIZES[si][0])
		var tx: String = str(PICK_SIZES[si][1])
		var b := _small_btn(tx, func(): _pick_set_size(sz), 133, 38)
		grow.add_child(b)
		pick_size_btns.append(b)
	pick_size_lbl = Label.new()
	pick_size_lbl.text = ""
	pick_size_lbl.add_theme_font_size_override("font_size", 15)
	pick_size_lbl.add_theme_color_override("font_color", Color(0.62, 0.85, 0.66))
	rm.add_child(pick_size_lbl)
	var l5 := Label.new()
	l5.text = "常用地点（离线定位，不需要联网）"
	l5.add_theme_font_size_override("font_size", 14)
	rm.add_child(l5)
	var srow2 := HBoxContainer.new()
	srow2.add_theme_constant_override("separation", 6)
	rm.add_child(srow2)
	for sp in PICK_SPOTS:
		var snm: String = str(sp[0])
		var slat: float = float(sp[1])
		var slon: float = float(sp[2])
		srow2.add_child(_small_btn(snm, func(): _pick_goto(snm, slat, slon), 133, 36))
	var l4 := Label.new()
	l4.text = "内置示例（离线可用，国外城市）"
	l4.add_theme_font_size_override("font_size", 14)
	rm.add_child(l4)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	rm.add_child(brow)
	for cf in CITY_FILES:
		var f2: String = cf[0]
		var nm2: String = str(cf[1]).split(" ")[0]
		brow.add_child(_small_btn(nm2, func(): _pick_use_builtin("res://maps/" + f2), 133, 36))
	pick_msg = Label.new()
	pick_msg.text = ""
	pick_msg.add_theme_font_size_override("font_size", 14)
	pick_msg.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	pick_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick_msg.custom_minimum_size = Vector2(560, 26)
	rm.add_child(pick_msg)
	pick_prog = ProgressBar.new()
	pick_prog.custom_minimum_size = Vector2(560, 12)
	pick_prog.min_value = 0.0
	pick_prog.max_value = 100.0
	pick_prog.value = 0.0
	pick_prog.show_percentage = false
	pick_prog.visible = false
	pick_prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rm.add_child(pick_prog)
	pick_log_lbl = Label.new()
	pick_log_lbl.text = ""
	pick_log_lbl.add_theme_font_size_override("font_size", 12)
	pick_log_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.62))
	pick_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick_log_lbl.custom_minimum_size = Vector2(560, 40)
	pick_log_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	rm.add_child(pick_log_lbl)
	pick_ok_btn = _small_btn("按此点生成地图", func(): _pick_download_and_create(), 560, 46)
	rm.add_child(pick_ok_btn)
	rm.add_child(_small_btn("取消", _pick_cancel, 560, 34))
	pick_panel.visible = false


const PICK_SPOTS := [
	["西安 钟楼", 34.261, 108.9422], 
	["宝鸡 凤翔", 34.521, 107.39], 
	["咸阳 市区", 34.3299, 108.709], 
	["上海 外滩", 31.2397, 121.49], 
]

func _pick_goto(nm: String, lat: float, lon: float) -> void :
	if pick_busy:
		return
	pick_lat = lat
	pick_lon = lon
	pick_msg.text = "已定位：" + nm
	_pick_update_labels()
	await _pick_reload_tiles()


var pick_hud_saved: Dictionary = {}

func _hud_hide_all() -> void :
	if ui_root == null:
		return
	pick_hud_saved.clear()
	for c in ui_root.get_children():
		if c == pick_panel:
			continue
		if c is CanvasItem:
			pick_hud_saved[c] = (c as CanvasItem).visible
			(c as CanvasItem).visible = false


func _hud_restore_all() -> void :
	for c in pick_hud_saved.keys():
		if is_instance_valid(c) and c is CanvasItem:
			(c as CanvasItem).visible = bool(pick_hud_saved[c])
	pick_hud_saved.clear()


func _pick_cancel() -> void:
	_dl_abort = true
	pick_panel.visible = false
	if lan_pick_for_host:
		lan_pick_for_host = false
		_lan_open_panel()
		_lan_refresh_panel()
	else:
		_show_menu()

func _pick_cancel_dummy() -> void:
	pass

func _open_map_picker() -> void :
	menu_panel.visible = false
	world_panel.visible = false
	new_world_name_edit.text = ""
	pick_panel.visible = true
	_show_menu_off()
	_hud_hide_all()
	phase = "pick"
	time_scale = 0.0
	pick_has_map = pick_img != null
	_pick_update_labels()
	_pick_log_reset()
	if pick_tex != null and pick_map_rect.texture == null:
		pick_map_rect.texture = pick_tex
	if not pick_has_map:
		_pick_log("打开选点：准备加载底图")
		await _pick_reload_tiles()
	else:
		_pick_layout(_pick_off_for_center())


func _show_menu_off() -> void :
	if menu_panel != null:
		menu_panel.visible = false


func _pick_update_labels() -> void :
	pick_size_lbl.text = "中心 %.5f, %.5f    范围 %.0f m × %.0f m" % [pick_lat, pick_lon, pick_size, pick_size]
	for si in range(pick_size_btns.size()):
		var b: Button = pick_size_btns[si]
		var on: bool = absf(float(PICK_SIZES[si][0]) - pick_size) < 1.0
		b.modulate = Color(1, 1, 1) if on else Color(0.62, 0.66, 0.62)


func _pick_set_size(v: float) -> void :
	pick_size = v
	_pick_update_labels()



func _pick_tile_url(z: int, x: int, y: int, src: int) -> String:
	var n: int = 1 << z
	var xx: int = posmod(x, n)
	var yy: int = posmod(y, n)
	if src == 0:
		var srv: int = 1 + (xx + yy) % 4
		return "https://webrd0%d.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x=%d&y=%d&z=%d" % [srv, xx, yy, z]
	return "https://tile.openstreetmap.org/%d/%d/%d.png" % [z, xx, yy]



func _transform_lat(x: float, y: float) -> float:
	var r: float = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(absf(x))
	r += (20.0 * sin(6.0 * x * PI) + 20.0 * sin(2.0 * x * PI)) * 2.0 / 3.0
	r += (20.0 * sin(y * PI) + 40.0 * sin(y / 3.0 * PI)) * 2.0 / 3.0
	r += (160.0 * sin(y / 12.0 * PI) + 320.0 * sin(y * PI / 30.0)) * 2.0 / 3.0
	return r


func _transform_lon(x: float, y: float) -> float:
	var r: float = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(absf(x))
	r += (20.0 * sin(6.0 * x * PI) + 20.0 * sin(2.0 * x * PI)) * 2.0 / 3.0
	r += (20.0 * sin(x * PI) + 40.0 * sin(x / 3.0 * PI)) * 2.0 / 3.0
	r += (150.0 * sin(x / 12.0 * PI) + 300.0 * sin(x / 30.0 * PI)) * 2.0 / 3.0
	return r


func _gcj_to_wgs(lat: float, lon: float) -> Vector2:
	if lon < 73.66 or lon > 135.05 or lat < 3.86 or lat > 53.55:
		return Vector2(lat, lon)
	var w := Vector2(lat, lon)
	for i in range(2):
		var dlat: float = _transform_lat(w.y - 105.0, w.x - 35.0)
		var dlon: float = _transform_lon(w.y - 105.0, w.x - 35.0)
		var rad: float = w.x / 180.0 * PI
		var magic: float = 1.0 - 0.00669342162296594 * sin(rad) * sin(rad)
		var sq: float = sqrt(magic)
		dlat = (dlat * 180.0) / ((6378245.0 * (1.0 - 0.00669342162296594)) / (magic * sq) * PI)
		dlon = (dlon * 180.0) / (6378245.0 / sq * cos(rad) * PI)
		w = Vector2(lat - dlat, lon - dlon)
	return w


func _pick_tile_from_latlon(lat: float, lon: float) -> Vector2:
	var n: float = float(1 << PICK_ZOOM)
	var x: float = (lon + 180.0) / 360.0 * n
	var r: float = deg_to_rad(clampf(lat, -85.0, 85.0))
	var y: float = (1.0 - log(tan(r) + 1.0 / cos(r)) / PI) * 0.5 * n
	return Vector2(x, y)


func _pick_latlon_from_tile(px: float, py: float) -> Vector2:
	var n: float = float(1 << PICK_ZOOM)
	var lon: float = px / n * 360.0 - 180.0
	var yy: float = PI * (1.0 - 2.0 * py / n)
	var e: float = exp(yy)
	var lat: float = rad_to_deg(atan((e - 1.0 / e) * 0.5))
	return Vector2(lat, lon)


func _http_fetch_bytes(url: String, timeout_s: float = 25.0) -> PackedByteArray:
	if http_req.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		http_req.cancel_request()
	http_req.timeout = timeout_s
	var err: int = http_req.request(url, ["User-Agent: DeadBlock/1.0 (Godot; map preview)"])
	if err != OK:
		return PackedByteArray()
	var res: Array = await http_req.request_completed
	if res.size() < 2:
		return PackedByteArray()
	var rcode: int = int(res[1])
	var body: PackedByteArray = res[3] if res.size() > 3 else PackedByteArray()
	if rcode != 200 or body.is_empty():
		return PackedByteArray()
	return body


func _pick_view_size() -> float:
	return float(PICK_TILE * PICK_GRID) * PICK_SCALE


func _pick_base_pos() -> Vector2:
	var box: Vector2 = pick_map_box.size if pick_map_box != null else Vector2(600, 600)
	var side: float = _pick_view_size()
	return (box - Vector2(side, side)) * 0.5


func _pick_layout(off: Vector2) -> void :
	if pick_map_rect == null:
		return
	var side: float = _pick_view_size()
	pick_map_rect.size = Vector2(side, side)
	pick_map_rect.position = _pick_base_pos() + off
	pick_view_off = off
	if pick_map_box != null:
		_pick_place_mark(pick_map_box.size * 0.5)


func _pick_place_mark(pos: Vector2) -> void :
	if pick_mark == null:
		return
	pick_mark.position = pos - pick_mark.size * 0.5
	pick_mark.visible = true



func _pick_center_tile() -> Vector2:
	if pick_tile_gcj:
		var g: Vector2 = _wgs_to_gcj(pick_lat, pick_lon)
		return _pick_tile_from_latlon(g.x, g.y)
	return _pick_tile_from_latlon(pick_lat, pick_lon)



func _pick_off_for_center() -> Vector2:
	var t: Vector2 = _pick_center_tile()
	var texel: Vector2 = Vector2(t.x - float(pick_tile_x), t.y - float(pick_tile_y)) * float(PICK_TILE) * PICK_SCALE
	var box: Vector2 = pick_map_box.size if pick_map_box != null else Vector2(600, 600)
	return box * 0.5 - texel - _pick_base_pos()



func _pick_set_center_from_off(off: Vector2) -> void :
	var box: Vector2 = pick_map_box.size if pick_map_box != null else Vector2(600, 600)
	var texel: Vector2 = (box * 0.5 - (_pick_base_pos() + off)) / PICK_SCALE
	var tx: float = float(pick_tile_x) + texel.x / float(PICK_TILE)
	var ty: float = float(pick_tile_y) + texel.y / float(PICK_TILE)
	var ll := _pick_latlon_from_tile(tx, ty)
	if pick_tile_gcj:
		ll = _gcj_to_wgs(ll.x, ll.y)
	pick_lat = clampf(ll.x, -84.0, 84.0)
	pick_lon = wrapf(ll.y, -180.0, 180.0)


func _pick_after_center_change() -> void :
	_pick_update_labels()
	await _pick_buffer_ensure()
	_pick_layout(_pick_off_for_center())



func _pick_log(t: String) -> void :
	print("[PICK] ", t)
	if pick_log_lbl == null:
		return
	pick_log_buf.append(t)
	while pick_log_buf.size() > 4:
		pick_log_buf.pop_front()
	pick_log_lbl.text = "\n".join(pick_log_buf)


func _pick_prog_set(v: float, t: String = "") -> void :
	if pick_prog != null:
		pick_prog.value = clampf(v, 0.0, 100.0)
		pick_prog.visible = v > 0.0 and v < 99.9
	if t != "":
		_pick_log(t)


func _pick_log_reset() -> void :
	pick_log_buf.clear()
	if pick_log_lbl != null:
		pick_log_lbl.text = ""
	if pick_prog != null:
		pick_prog.value = 0.0
		pick_prog.visible = false



func _pick_fetch_png(url: String, timeout_s: float = 10.0) -> PackedByteArray:
	var h := HTTPRequest.new()
	h.timeout = timeout_s
	add_child(h)
	var err: int = h.request(url, ["User-Agent: DeadBlock/1.0 (Godot; map preview)"])
	if err != OK:
		h.queue_free()
		return PackedByteArray()
	var res: Array = await h.request_completed
	if is_instance_valid(h):
		h.queue_free()
	if res.size() < 4 or int(res[1]) != 200:
		return PackedByteArray()
	return res[3]


func _pick_blit_png(cx: int, cy: int, body: PackedByteArray) -> void :
	if pick_img == null or body.size() <= 200:
		return
	var timg := Image.new()
	if timg.load_png_from_buffer(body) != OK:
		return
	timg.convert(Image.FORMAT_RGB8)
	if timg.get_width() != PICK_TILE:
		timg.resize(PICK_TILE, PICK_TILE, Image.INTERPOLATE_BILINEAR)
	pick_img.blit_rect(timg, Rect2i(0, 0, PICK_TILE, PICK_TILE), Vector2i(cx * PICK_TILE, cy * PICK_TILE))
	pick_tiles_ok += 1



func _pick_tile_round(cells: Array) -> void :
	var left: Array = [0]
	for cell in cells:
		var h := HTTPRequest.new()
		h.timeout = 10.0
		add_child(h)
		var x: int = pick_tile_x + int(cell.x)
		var y: int = pick_tile_y + int(cell.y)
		var src: int = 0 if pick_tile_src <= 0 else 1
		var url: String = _pick_tile_url(PICK_ZOOM, x, y, src)
		left[0] += 1
		var cb := func(_r: int, code: int, _hd: PackedStringArray, body: PackedByteArray) -> void :
			left[0] -= 1
			if code == 200:
				_pick_blit_png(int(cell.x), int(cell.y), body)
			if is_instance_valid(h):
				h.queue_free()
		h.request_completed.connect(cb, CONNECT_ONE_SHOT)
		if h.request(url, ["User-Agent: DeadBlock/1.0 (Godot; map preview)"]) != OK:
			left[0] -= 1
			if is_instance_valid(h):
				h.queue_free()
	var guard := 0
	while left[0] > 0 and guard < 4000:
		await get_tree().process_frame
		guard += 1


func _pick_placeholder() -> Image:
	var w: int = PICK_TILE * PICK_GRID
	var img := Image.create(w, w, false, Image.FORMAT_RGB8)
	img.fill(Color(0.145, 0.155, 0.15))
	for gi2 in range(0, w, 48):
		for gg in range(w):
			img.set_pixel(gi2, gg, Color(0.185, 0.195, 0.188))
			img.set_pixel(gg, gi2, Color(0.185, 0.195, 0.188))
	return img



func _pick_reload_tiles() -> void :
	if pick_busy:
		return
	pick_busy = true
	pick_msg.text = "正在加载底图 …"
	pick_mark.visible = false
	pick_tiles_ok = 0
	var c: Vector2 = _pick_center_tile()

	if pick_tile_src < 0:
		var probe := await _pick_fetch_png(_pick_tile_url(PICK_ZOOM, int(floor(c.x)), int(floor(c.y)), 0), 8.0)
		if probe.size() > 200:
			pick_tile_src = 0
			pick_tile_gcj = true
		else:
			probe = await _pick_fetch_png(_pick_tile_url(PICK_ZOOM, int(floor(c.x)), int(floor(c.y)), 1), 8.0)
			if probe.size() > 200:
				pick_tile_src = 1
				pick_tile_gcj = false
	_pick_log("瓦片源：%s" % ("高德 GCJ02" if pick_tile_src == 0 else ("OSM" if pick_tile_src == 1 else "不可达")))
	c = _pick_center_tile()
	pick_tile_x = int(floor(c.x)) - int(PICK_GRID / 2)
	pick_tile_y = int(floor(c.y)) - int(PICK_GRID / 2)
	pick_img = _pick_placeholder()
	var cells: Array = []
	for ty in range(PICK_GRID):
		for tx in range(PICK_GRID):
			cells.append(Vector2i(tx, ty))
	var i := 0
	while i < cells.size():
		var batch: Array = []
		for k in range(min(7, cells.size() - i)):
			batch.append(cells[i + k])
		await _pick_tile_round(batch)
		i += batch.size()
		_pick_prog_set(float(i) / float(cells.size()) * 100.0, "底图 %d/%d 格" % [i, cells.size()])
	pick_tex = ImageTexture.create_from_image(pick_img)
	if pick_map_rect != null:
		pick_map_rect.texture = pick_tex
	pick_has_map = true
	pick_busy = false
	_pick_prog_set(0.0, "")
	_pick_layout(_pick_off_for_center())
	if pick_tiles_ok == 0:
		pick_msg.text = "底图没加载出来（网络不通）：可以直接选好范围生成，或点内置城市。"
	else:
		pick_msg.text = "底图就绪（%d 格），拖动/点选后按「按此点生成地图」。" % pick_tiles_ok
	_pick_update_labels()



func _pick_shift(dx: int, dy: int) -> void :
	if pick_img == null:
		return

	if absi(dx) >= PICK_GRID or absi(dy) >= PICK_GRID:
		pick_busy = false
		await _pick_reload_tiles()
		return
	var w: int = PICK_TILE * PICK_GRID
	var ni := Image.create(w, w, false, Image.FORMAT_RGB8)
	ni.fill(Color(0.145, 0.155, 0.15))
	var off := Vector2i( - dx * PICK_TILE, - dy * PICK_TILE)
	var cw: int = w - absi(off.x)
	var ch: int = w - absi(off.y)
	if cw > 0 and ch > 0:
		ni.blit_rect(pick_img, Rect2i(maxi(0, - off.x), maxi(0, - off.y), cw, ch), Vector2i(maxi(0, off.x), maxi(0, off.y)))
	pick_tile_x += dx
	pick_tile_y += dy
	pick_img = ni
	var need: Dictionary = {}
	if dx > 0:
		for cx in range(PICK_GRID - dx, PICK_GRID):
			for cy in range(PICK_GRID):
				need[Vector2i(cx, cy)] = true
	elif dx < 0:
		for cx2 in range(0, - dx):
			for cy2 in range(PICK_GRID):
				need[Vector2i(cx2, cy2)] = true
	if dy > 0:
		for cy3 in range(PICK_GRID - dy, PICK_GRID):
			for cx3 in range(PICK_GRID):
				need[Vector2i(cx3, cy3)] = true
	elif dy < 0:
		for cy4 in range(0, - dy):
			for cx4 in range(PICK_GRID):
				need[Vector2i(cx4, cy4)] = true
	var cells: Array = need.keys()
	var i := 0
	while i < cells.size():
		var batch: Array = []
		for k in range(min(7, cells.size() - i)):
			batch.append(cells[i + k])
		await _pick_tile_round(batch)
		i += batch.size()
	pick_tex = ImageTexture.create_from_image(pick_img)
	if pick_map_rect != null:
		pick_map_rect.texture = pick_tex



func _pick_buffer_ensure() -> void :
	if pick_img == null:
		return
	var c: Vector2 = _pick_center_tile()
	var cx: int = int(floor(c.x)) - pick_tile_x
	var cy: int = int(floor(c.y)) - pick_tile_y
	var half: int = int(PICK_GRID / 2)
	var dx := 0
	var dy := 0
	if cx < half - 1:
		dx = cx - (half - 1)
	elif cx > half + 1:
		dx = cx - (half + 1)
	if cy < half - 1:
		dy = cy - (half - 1)
	elif cy > half + 1:
		dy = cy - (half + 1)
	if dx != 0 or dy != 0:
		await _pick_shift(dx, dy)


func _pick_map_pos() -> Vector2:
	return _pick_base_pos()


func _pick_gui_input(event: InputEvent) -> void :
	var pos := Vector2.ZERO
	var down := false
	var moving := false
	var up := false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		pos = mb.position
		down = mb.pressed
		up = not mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		pos = mm.position
		moving = pick_drag_on
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		pos = st.position
		down = st.pressed
		up = not st.pressed
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		pos = sd.position
		moving = pick_drag_on
	else:
		return
	if down:
		if pick_busy:
			return
		pick_drag_on = true
		pick_drag_from = pos
		pick_drag_delta = Vector2.ZERO
		return
	if moving:
		pick_drag_delta = pos - pick_drag_from

		pick_map_rect.position = _pick_base_pos() + pick_view_off + pick_drag_delta
		return
	if up:
		if not pick_drag_on:
			return
		pick_drag_on = false
		var d: Vector2 = pick_drag_delta
		pick_drag_delta = Vector2.ZERO
		if d.length() > 12.0:
			_pick_pan_by(d)
		else:
			_pick_tap(pos)
		return



func _pick_pan_by(d: Vector2) -> void :
	if pick_busy or not pick_has_map:
		_pick_layout(_pick_off_for_center())
		return
	_pick_set_center_from_off(pick_view_off + d)
	await _pick_after_center_change()


func _pick_tap(pos: Vector2) -> void :
	if not pick_has_map:
		return
	var box: Vector2 = pick_map_box.size
	if pos.x < 0.0 or pos.y < 0.0 or pos.x > box.x or pos.y > box.y:
		return
	_pick_set_center_from_off(pick_view_off + (box * 0.5 - pos))
	await _pick_after_center_change()



func _wgs_to_gcj(lat: float, lon: float) -> Vector2:
	if lon < 73.66 or lon > 135.05 or lat < 3.86 or lat > 53.55:
		return Vector2(lat, lon)
	var w := Vector2(lat, lon)
	for i in range(3):
		var back := _gcj_to_wgs(w.x, w.y)
		w += Vector2(lat - back.x, lon - back.y)
	return w


const PICK_CITIES := [
	["北京", 39.9042, 116.4074], ["上海", 31.2304, 121.4737], ["广州", 23.1291, 113.2644], 
	["深圳", 22.5431, 114.0579], ["天津", 39.0842, 117.2009], ["重庆", 29.563, 106.5516], 
	["西安", 34.3416, 108.9398], ["宝鸡", 34.3619, 107.2373], ["凤翔", 34.521, 107.39], 
	["咸阳", 34.3299, 108.709], ["渭南", 34.4994, 109.51], ["汉中", 33.0679, 107.0235], 
	["成都", 30.5728, 104.0668], ["武汉", 30.5928, 114.3055], ["长沙", 28.2282, 112.9388], 
	["郑州", 34.7466, 113.6254], ["济南", 36.6512, 117.1201], ["青岛", 36.0671, 120.3826], 
	["南京", 32.0603, 118.7969], ["苏州", 31.2989, 120.5853], ["杭州", 30.2741, 120.1551], 
	["宁波", 29.8683, 121.544], ["合肥", 31.8206, 117.2272], ["福州", 26.0745, 119.2965], 
	["厦门", 24.4798, 118.0894], ["南昌", 28.682, 115.8579], ["太原", 37.8706, 112.5489], 
	["石家庄", 38.0428, 114.5149], ["沈阳", 41.8057, 123.4315], ["大连", 38.914, 121.6147], 
	["长春", 43.8171, 125.3235], ["哈尔滨", 45.8038, 126.5349], ["呼和浩特", 40.8414, 111.7519], 
	["银川", 38.4872, 106.2309], ["兰州", 36.0611, 103.8343], ["西宁", 36.6171, 101.7782], 
	["乌鲁木齐", 43.8256, 87.6168], ["拉萨", 29.652, 91.1721], ["昆明", 25.0389, 102.7183], 
	["贵阳", 26.647, 106.6302], ["南宁", 22.817, 108.3665], ["海口", 20.044, 110.1999], 
	["三亚", 18.2528, 109.5119], ["香港", 22.3193, 114.1694], ["澳门", 22.1987, 113.5439], 
	["台北", 25.033, 121.5654], ["东京", 35.6812, 139.7671], ["大阪", 34.6937, 135.5023], 
	["首尔", 37.5665, 126.978], ["新加坡", 1.3521, 103.8198], ["纽约", 40.7128, -74.006], 
	["洛杉矶", 34.0522, -118.2437], ["伦敦", 51.5074, -0.1278], ["巴黎", 48.8566, 2.3522], 
]


func _pick_offline_city(q: String) -> bool:
	var k: String = q.strip_edges().replace(" ", "").replace("市", "")
	for c in PICK_CITIES:
		var nm: String = str(c[0])
		if k == nm or (k.length() >= 2 and (k.begins_with(nm) or nm.begins_with(k))):
			pick_lat = float(c[1])
			pick_lon = float(c[2])
			pick_msg.text = "已定位：" + nm + "（离线库）"
			_pick_update_labels()
			return true
	return false


func _pick_search_place() -> void :
	var q: String = pick_search.text.strip_edges()
	if q == "":
		pick_msg.text = "先输入地名，或直接点地图选点"
		return
	if pick_busy:
		return
	pick_busy = true
	pick_msg.text = "正在搜索：" + q + " …"
	var got := false

	var u1 := "https://geocoding-api.open-meteo.com/v1/search?name=" + q.uri_encode() + "&count=1&language=zh&format=json"
	var r1 := await _http_fetch_bytes(u1, 12.0)
	if r1.size() > 10:
		var j1 = JSON.parse_string(r1.get_string_from_utf8())
		if typeof(j1) == TYPE_DICTIONARY and j1.has("results") and typeof(j1["results"]) == TYPE_ARRAY and not (j1["results"] as Array).is_empty():
			var e1: Dictionary = (j1["results"] as Array)[0]
			pick_lat = float(e1.get("latitude", 0.0))
			pick_lon = float(e1.get("longitude", 0.0))
			pick_msg.text = "已定位：" + str(e1.get("name", q))
			got = pick_lat != 0.0 and pick_lon != 0.0

	if not got:
		var u2 := "https://nominatim.openstreetmap.org/search?format=json&limit=1&accept-language=zh-CN&q=" + q.uri_encode()
		var r2 := await _http_fetch_bytes(u2, 12.0)
		if r2.size() > 10:
			var j2 = JSON.parse_string(r2.get_string_from_utf8())
			if typeof(j2) == TYPE_ARRAY and not (j2 as Array).is_empty():
				var e2: Dictionary = (j2 as Array)[0]
				pick_lat = float(e2.get("lat", 0.0))
				pick_lon = float(e2.get("lon", 0.0))
				var dn: String = str(e2.get("display_name", q))
				if dn.length() > 40:
					dn = dn.substr(0, 40) + "…"
				pick_msg.text = "已定位：" + dn
				got = pick_lat != 0.0 and pick_lon != 0.0

	if not got:
		got = _pick_offline_city(q)
	if not got:
		pick_msg.text = "没找到「%s」。可以直接在地图上拖动、点选。" % q
		pick_busy = false
		return
	_pick_update_labels()
	pick_busy = false
	await _pick_reload_tiles()


func _pick_use_builtin(path: String) -> void :
	if not FileAccess.file_exists(path):
		pick_msg.text = "内置地图缺失：" + path
		return
	var nm2: String = new_world_name_edit.text.strip_edges()
	if nm2 == "":
		nm2 = "新世界"
	var id4: String = _next_world_id()
	active_world_id = id4
	active_save_path = _world_file(id4)
	map_name = nm2
	map_seed = 0
	map_lat = 0.0
	map_lon = 0.0
	map_size_m = 1400.0
	current_map_json = path
	current_city_file = path
	pick_panel.visible = false
	world_panel.visible = false
	_purge_world()
	await _gen_city_osm(path)
	if buildings.is_empty():
		_toast("地图生成失败，请重试")
		pick_panel.visible = true
		return
	_write_world_meta()
	if lan_pick_for_host:
		_lan_new_map_done()
		return
	_begin_pick()


func _lan_new_map_done() -> void:
	lan_pick_for_host = false
	lan_from_save = false
	lan_world_ready = true
	lan_host_map_ok = true
	lan_src_path = current_map_json
	lan_src_meta = {"lat": map_lat, "lon": map_lon, "size": map_size_m}
	lan_src_label = "新地图 %s（%.1f km，%d 栋楼）" % [map_name, map_size_m / 1000.0, buildings.size()]
	lan_status = "新地图已生成，点「发送地图给队友」"
	_lan_open_panel()


func _pick_download_and_create() -> void :
	if pick_busy:
		return
	var nm2: String = new_world_name_edit.text.strip_edges()
	if nm2 == "":
		nm2 = "新世界"
	var id4: String = _next_world_id()
	DirAccess.make_dir_recursive_absolute(MAP_DIR)
	var out_path: String = MAP_DIR + "/w" + id4 + ".json"
	pick_busy = true
	pick_ok_btn.disabled = true
	pick_msg.text = "正在下载该范围的真实地图数据（首次约 1-3 分钟，服务器要现算）…"
	_pick_log_reset()
	_pick_prog_set(1.0, "开始下载：中心 %.5f, %.5f，范围 %.0f m" % [pick_lat, pick_lon, pick_size])
	var ok := await _overpass_download(pick_lat, pick_lon, pick_size, out_path)
	if not ok:
		pick_busy = false
		pick_ok_btn.disabled = false
		_pick_prog_set(0.0, "")
		pick_msg.text = "下载失败：看下方日志，换一个点或稍后重试。"
		return
	_pick_prog_set(24.0, "数据已保存，开始生成街区（建筑 / 道路 / 河道 / 绿地）…")
	active_world_id = id4
	active_save_path = _world_file(id4)
	map_name = nm2
	map_seed = 0
	map_lat = pick_lat
	map_lon = pick_lon
	map_size_m = pick_size
	current_map_json = out_path
	current_city_file = out_path
	_write_map_meta(out_path, pick_lat, pick_lon, pick_size)
	pick_panel.visible = false
	world_panel.visible = false
	_purge_world()
	await _gen_city_osm(out_path)
	if buildings.is_empty():
		_pick_prog_set(0.0, "生成失败：没有解析到建筑")
		_toast("地图生成失败，换个点或范围再试")
		pick_panel.visible = true
		pick_busy = false
		pick_ok_btn.disabled = false
		_pick_hud(false)
		return
	_pick_prog_set(100.0, "完成：建筑 %d 栋，可以选总部位置了" % buildings.size())
	pick_busy = false
	pick_ok_btn.disabled = false
	_write_world_meta()
	if lan_pick_for_host:
		_lan_new_map_done()
		return
	_begin_pick()


func _overpass_query(bb: String, to_s: int) -> String:
	var q := ("[out:json][timeout:%d];(" % to_s)
	q += "way[\"building\"](%s);" % bb
	q += "way[\"highway\"](%s);" % bb
	q += "way[\"waterway\"](%s);" % bb
	q += "way[\"natural\"~\"water|wood|scrub|grassland\"](%s);" % bb
	q += "way[\"landuse\"~\"forest|meadow|grass|village_green|recreation_ground|cemetery|industrial|railway\"](%s);" % bb
	q += "way[\"leisure\"~\"park|garden|pitch|playground\"](%s);" % bb
	q += "way[\"railway\"=\"rail\"](%s);" % bb
	q += "way[\"amenity\"=\"parking\"](%s);" % bb
	q += ");out geom;"
	return q



var _dl_msgs: Array = []
var _overpass_endpoints: Array = [
	"https://overpass.osm.jp/api/interpreter", 
	"https://overpass.nchc.org.tw/api/interpreter", 
	"https://overpass.osm.ch/api/interpreter", 
	"https://overpass.kumi.systems/api/interpreter", 
	"https://overpass.private.coffee/api/interpreter", 
	"https://overpass-api.de/api/interpreter", 
	"https://maps.mail.ru/osm/tools/overpass/api/interpreter", 
	"https://overpass.openstreetmap.ru/api/interpreter", 
]
const TILE_CACHE_DIR := "user://maps/tiles"
const DL_NODE_CFG := "user://maps/node.cfg"
const DL_CACHE_VER := 3
var _dl_pref_loaded := false
var _dl_abort := false
var _dl_failed_tiles := 0
var _dl_pool: Array = []
var _dl_ep_fail: Dictionary = {}
var _type_icons: Array = []
var _hq_lbl: Label3D = null
var _icon_f := 1.0



func _dl_load_pref() -> void :
	if _dl_pref_loaded:
		return
	_dl_pref_loaded = true
	if not FileAccess.file_exists(DL_NODE_CFG):
		return
	var f := FileAccess.open(DL_NODE_CFG, FileAccess.READ)
	if f == null:
		return
	var url: String = f.get_as_text().strip_edges()
	f.close()
	if url == "":
		return
	var i: int = _overpass_endpoints.find(url)
	if i > 0:
		_overpass_endpoints.remove_at(i)
		_overpass_endpoints.insert(0, url)
		print("DL pref node=", url)
	elif i < 0:
		_overpass_endpoints.insert(0, url)
		print("DL pref node(new)=", url)



func _dl_prefer_ep(url: String) -> void :
	if url == "":
		return
	if _overpass_endpoints.is_empty() or str(_overpass_endpoints[0]) != url:
		var i: int = _overpass_endpoints.find(url)
		if i >= 0:
			_overpass_endpoints.remove_at(i)
		_overpass_endpoints.insert(0, url)
	var f := FileAccess.open(DL_NODE_CFG, FileAccess.WRITE)
	if f != null:
		f.store_string(url)
		f.close()



func _dl_next_ep(bad: String) -> String:
	var i: int = _overpass_endpoints.find(bad)
	if i >= 0 and _overpass_endpoints.size() > 1:
		_overpass_endpoints.remove_at(i)
		_overpass_endpoints.append(bad)
	return str(_overpass_endpoints[0])


func _dl_done(result: int, code: int, headers: PackedStringArray, body: PackedByteArray, idx: int) -> void :
	_dl_msgs.append([idx, result, code, body])


func _dl_cache_path(bb: String) -> String:
	return TILE_CACHE_DIR + "/" + bb.md5_text() + ".json"

func _dl_read_cache(bb: String) -> Array:
	var cp: String = _dl_cache_path(bb)
	if not FileAccess.file_exists(cp):
		return []
	var cf := FileAccess.open(cp, FileAccess.READ)
	if cf == null:
		return []
	var cj = JSON.parse_string(cf.get_as_text())
	cf.close()
	if typeof(cj) != TYPE_DICTIONARY:
		return []
	if int(cj.get("v", 0)) != DL_CACHE_VER:
		return []
	var ce: Array = cj.get("elements", [])
	return ce if not ce.is_empty() else []



var _dl_probe_res: Dictionary = {}


func _dl_probe_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, ep: String, t0: int) -> void :
	var n: int = 0
	if code == 200 and body.size() > 100:
		var pj = JSON.parse_string(body.get_string_from_utf8())
		if typeof(pj) == TYPE_DICTIONARY:
			n = (pj.get("elements", []) as Array).size()
	_dl_probe_res[ep] = {"ms": Time.get_ticks_msec() - t0, "n": n}


func _dl_rank_eps() -> bool:
	_dl_load_pref()
	_dl_probe_res.clear()
	var q: String = _overpass_query("34.2540,108.9350,34.2690,108.9490", 15)
	var t0: int = Time.get_ticks_msec()
	var reqs: Array = []
	for ep in _overpass_endpoints:
		var rq := HTTPRequest.new()
		rq.timeout = 12.0
		rq.accept_gzip = true
		add_child(rq)
		var err: int = rq.request(str(ep), ["User-Agent: DeadBlock/1.0"], HTTPClient.METHOD_POST, "data=" + q.uri_encode())
		if err != OK:
			rq.queue_free()
			_dl_probe_res[str(ep)] = {"ms": 99999, "n": 0}
			continue
		rq.request_completed.connect(_dl_probe_done.bind(str(ep), Time.get_ticks_msec()))
		reqs.append(rq)
	while _dl_probe_res.size() < _overpass_endpoints.size() and Time.get_ticks_msec() - t0 < 13000:
		if _dl_abort:
			break
		await get_tree().process_frame
	for rq2 in reqs:
		if rq2 != null and is_instance_valid(rq2):
			rq2.queue_free()
	var ranked: Array = []
	for ep2 in _overpass_endpoints:
		var pr: Dictionary = _dl_probe_res.get(str(ep2), {"ms": 99999, "n": 0})
		ranked.append({"ep": str(ep2), "ms": int(pr["ms"]), "n": int(pr["n"])})
	ranked.sort_custom(func(a, b):
		var an: int = 1 if int(a["n"]) > 0 else 0
		var bn: int = 1 if int(b["n"]) > 0 else 0
		if an != bn:
			return an > bn
		return int(a["ms"]) < int(b["ms"]))
	_overpass_endpoints.clear()
	var txt := "线路测速："
	for r in ranked:
		_overpass_endpoints.append(str(r["ep"]))
		var hn: String = str(r["ep"]).get_slice("/", 2)
		if int(r["n"]) > 0:
			txt += "%s %.1fs/%d条  " % [hn, float(r["ms"]) / 1000.0, int(r["n"])]
		else:
			txt += "%s 不通  " % hn
	_pick_log(txt)
	if ranked.is_empty() or int(ranked[0]["n"]) <= 0:
		return false
	_dl_prefer_ep(str(ranked[0]["ep"]))
	return true


func _dl_pick_ep(pending: Dictionary) -> String:
	_dl_pool.clear()
	for cand in _overpass_endpoints:
		if int(_dl_ep_fail.get(str(cand), 0)) < 2:
			_dl_pool.append(str(cand))
	if _dl_pool.is_empty():
		_dl_ep_fail.clear()
		_dl_pool = _overpass_endpoints.duplicate()
	if _dl_pool.is_empty():
		return ""
	for cand in _dl_pool:
		var used := 0
		for k in pending.keys():
			if str((pending[k] as Dictionary).get("ep", "")) == str(cand):
				used += 1
		if used < 2:
			return str(cand)
	return ""


func _dl_ep_bad(ep: String) -> void:
	var b: int = int(_dl_ep_fail.get(ep, 0)) + 1
	_dl_ep_fail[ep] = b
	if b == 2:
		_pick_log("节点 %s 连续失败 %d 次，本轮先剔除" % [ep.get_slice("/", 2), b])


func _overpass_fetch_parallel(bb_list: Array, size_m: float, prog_from: float, prog_to: float) -> Array:
	var results: Array = []
	results.resize(bb_list.size())
	DirAccess.make_dir_recursive_absolute(TILE_CACHE_DIR)
	var pending: Dictionary = {}
	var queue: Array = []
	var pre_done := 0
	for i in range(bb_list.size()):
		var cp := _dl_cache_path(str(bb_list[i]))
		var cached: Array = []
		if FileAccess.file_exists(cp):
			var cf := FileAccess.open(cp, FileAccess.READ)
			if cf != null:
				var cj = JSON.parse_string(cf.get_as_text())
				cf.close()
				if typeof(cj) == TYPE_DICTIONARY:
					cached = cj.get("elements", [])
		if not cached.is_empty():
			results[i] = cached
			pre_done += 1
		else:
			queue.append({"i": i, "bb": bb_list[i], "ep": "", "at": 0, "tries": 0})
	if pre_done > 0:
		_pick_log("已有缓存 %d/%d 块，直接复用" % [pre_done, bb_list.size()])
	_dl_msgs.clear()
	_dl_load_pref()
	_dl_pool = _overpass_endpoints.duplicate()
	_dl_ep_fail.clear()
	var done_n: int = pre_done
	var total: int = bb_list.size()
	var t_start: int = Time.get_ticks_msec()
	while done_n < total:
		if _dl_abort:
			for k2 in pending.keys():
				var rk: HTTPRequest = (pending[k2] as Dictionary)["req"]
				if rk != null and is_instance_valid(rk):
					rk.cancel_request()
					rk.queue_free()
			pending.clear()
			_pick_log("已取消下载")
			return []
		var live_n: int = 0
		for cand0 in _overpass_endpoints:
			if int(_dl_ep_fail.get(str(cand0), 0)) < 2:
				live_n += 1
		while pending.size() < clampi(live_n * 2, 2, 8) and not queue.is_empty():
			var launch_i := -1
			for qi in range(queue.size()):
				if int((queue[qi] as Dictionary)["at"]) <= int(Time.get_ticks_msec()):
					launch_i = qi
					break
			if launch_i < 0:
				break
			var job: Dictionary = queue[launch_i]
			var slot: String = _dl_pick_ep(pending)
			if slot == "":
				break
			queue.remove_at(launch_i)
			var req := HTTPRequest.new()
			req.timeout = 260.0
			req.accept_gzip = true
			add_child(req)
			var idx: int = int(job["i"])
			var ep: String = slot
			var q := _overpass_query(str(job["bb"]), 200)
			var err: int = req.request(ep, ["User-Agent: DeadBlock/1.0 (Godot; map download)"], HTTPClient.METHOD_POST, "data=" + q.uri_encode())
			if err != OK:
				req.queue_free()
				_dl_ep_bad(ep)
				queue.append({"i": idx, "bb": job["bb"], "ep": "", "at": Time.get_ticks_msec() + 800, "tries": int(job["tries"]) + 1})
				continue
			pending[idx] = {"req": req, "bb": str(job["bb"]), "ep": ep, "tries": int(job["tries"]), "t0": Time.get_ticks_msec()}
			req.request_completed.connect(_dl_done.bind(idx))
			_pick_log("拉取第 %d/%d 块（%s）" % [idx + 1, total, ep.get_slice("/", 2)])
		while not _dl_msgs.is_empty():
			var msg: Array = _dl_msgs.pop_front()
			var idx2: int = int(msg[0])
			if not pending.has(idx2):
				continue
			var info: Dictionary = pending[idx2]
			var req2: HTTPRequest = info["req"]
			var code: int = int(msg[2])
			var body: PackedByteArray = msg[3]
			var ok := false
			var els: Array = []
			if code == 200 and body.size() > 200:
				var parsed = JSON.parse_string(body.get_string_from_utf8())
				if typeof(parsed) == TYPE_DICTIONARY:
					if parsed.has("remark"):
						# 服务端超时/过载时也返回 200，但数据是残缺的，绝不能当成功
						_pick_log("第 %d 块服务端报 |%s|，换节点重来" % [idx2 + 1, str(parsed.get("remark")).substr(0, 60)])
						ok = false
					else:
						els = parsed.get("elements", [])
						ok = true
			pending.erase(idx2)
			if req2 != null and is_instance_valid(req2):
				req2.queue_free()
			if ok and els.is_empty() and int(info["tries"]) < 8:

				_pick_log("第 %d 块返回空，换节点重试" % (idx2 + 1))
				ok = false
				code = 0
			if ok:
				results[idx2] = els
				done_n += 1
				var cf2 := FileAccess.open(_dl_cache_path(str(info["bb"])), FileAccess.WRITE)
				if cf2 != null:
					cf2.store_string(JSON.stringify({"v": DL_CACHE_VER, "elements": els}))
					cf2.close()
				_dl_ep_fail.erase(str(info["ep"]))
				_dl_prefer_ep(str(info["ep"]))
				var host2: String = str(info["ep"]).get_slice("/", 2)
				_pick_log("第 %d/%d 块完成，要素 %d 条（%s）" % [idx2 + 1, total, els.size(), host2])
				_pick_prog_set(lerpf(prog_from, prog_to, float(done_n) / float(total)), "已完成 %d/%d 块" % [done_n, total])
			else:
				var tries: int = int(info["tries"]) + 1
				if tries >= 40:
					_pick_log("第 %d 块连续失败 %d 次，本次放弃（地图不完整，不会覆盖旧图）" % [idx2 + 1, tries])
					_dl_failed_tiles += 1
					results[idx2] = []
					done_n += 1
				else:
					var backoff: int = mini(1500 + 1200 * tries + (3000 if code >= 500 or code == 429 else 0), 8000)
					_pick_log("第 %d 块失败（HTTP %d），%.1f 秒后换节点重试（第 %d 次）" % [idx2 + 1, code, float(backoff) / 1000.0, tries])
					_dl_ep_bad(str(info["ep"]))
					queue.append({"i": idx2, "bb": info["bb"], "ep": "", "at": Time.get_ticks_msec() + backoff, "tries": tries})
		var kb := 0
		var now_ms: int = Time.get_ticks_msec()
		for k in pending.keys():
			var pinfo: Dictionary = pending[k]
			var r3: HTTPRequest = pinfo["req"]
			if r3 == null or not is_instance_valid(r3):
				continue
			var got3: int = int(r3.get_downloaded_bytes())
			kb += got3
			var waited: int = now_ms - int(pinfo["t0"])
			if got3 == 0 and waited > 20000 and int(r3.get_http_client_status()) == HTTPClient.STATUS_CONNECTING:

				r3.cancel_request()
				_pick_log("第 %d 块 20 秒连不上 %s，剔除该节点" % [int(k) + 1, str(pinfo["ep"]).get_slice("/", 2)])
				_dl_ep_bad(str(pinfo["ep"]))
				pending.erase(k)
				r3.queue_free()
				queue.append({"i": int(k), "bb": str(pinfo["bb"]), "ep": "", "at": now_ms + 300, "tries": int(pinfo["tries"]) + 1})
			elif got3 == 0 and waited > 230000:

				r3.cancel_request()
				_pick_log("第 %d 块 230 秒无数据，换下一个节点" % (int(k) + 1))
				pending.erase(k)
				r3.queue_free()
				queue.append({"i": int(k), "bb": str(pinfo["bb"]), "ep": "", "at": now_ms + 500, "tries": int(pinfo["tries"]) + 1})
		var el_s: float = float(Time.get_ticks_msec() - t_start) / 1000.0
		_pick_prog_set(lerpf(prog_from, prog_to, float(done_n) / float(total)), "下载中：%d/%d 块，进行中 %.1f MB（%.0f 秒）" % [done_n, total, float(kb) / 1048576.0, el_s])
		await get_tree().process_frame
	return results



func _overpass_fetch_single(bb: String, prog_from: float, prog_to: float) -> Array:
	_dl_load_pref()
	_dl_msgs.clear()
	DirAccess.make_dir_recursive_absolute(TILE_CACHE_DIR)
	var cpath: String = _dl_cache_path(bb)
	if FileAccess.file_exists(cpath):
		var cf := FileAccess.open(cpath, FileAccess.READ)
		if cf != null:
			var cj = JSON.parse_string(cf.get_as_text())
			cf.close()
			if typeof(cj) == TYPE_DICTIONARY:
				var ce: Array = cj.get("elements", [])
				if not ce.is_empty():
					_pick_log("这块地图之前下过，直接用缓存（%d 条）" % ce.size())
					_pick_prog_set(lerpf(prog_from, prog_to, 1.0), "地图数据已缓存")
					return ce
	var tries := 0
	while tries < 60:
		if _dl_abort:
			return []
		var ep: String = str(_overpass_endpoints[0])
		var t0: int = Time.get_ticks_msec()
		var req := HTTPRequest.new()
		req.timeout = 330.0
		add_child(req)
		var q := _overpass_query(bb, 240)
		var err: int = req.request(ep, ["User-Agent: DeadBlock/1.0 (Godot; map download)"], HTTPClient.METHOD_POST, "data=" + q.uri_encode())
		if err != OK:
			req.queue_free()
			_dl_next_ep(ep)
			tries += 1
			continue
		req.request_completed.connect(_dl_done.bind(0))
		var done := false
		var got: Array = []
		while not done:
			if _dl_abort:
				req.cancel_request()
				req.queue_free()
				return []
			if not _dl_msgs.is_empty():
				var msg: Array = _dl_msgs.pop_front()
				var code: int = int(msg[2])
				var body: PackedByteArray = msg[3]
				done = true
				if code == 200 and body.size() > 200:
					var parsed = JSON.parse_string(body.get_string_from_utf8())
					if typeof(parsed) == TYPE_DICTIONARY:
						got = parsed.get("elements", [])
						if not got.is_empty():
							_dl_prefer_ep(ep)
					else:
						got = []
				else:
					_pick_log("整块下载失败（HTTP %d），换节点" % code)
			else:
				var sec: int = (Time.get_ticks_msec() - t0) / 1000
				var got_mb: float = float(req.get_downloaded_bytes()) / 1048576.0
				_pick_prog_set(lerpf(prog_from, prog_to, 0.35), "整块下载中：服务器计算数据（%d 秒，%.1f MB）" % [sec, got_mb])
				if got_mb == 0.0 and sec > 300:
					req.cancel_request()
					_pick_log("整块请求 300 秒无数据，换节点")
					done = true
			await get_tree().process_frame
		req.queue_free()
		if not got.is_empty():
			var wf := FileAccess.open(cpath, FileAccess.WRITE)
			if wf != null:
				wf.store_string(JSON.stringify({"v": DL_CACHE_VER, "elements": got}))
				wf.close()
			_pick_log("整块下载完成，要素 %d 条" % got.size())
			_pick_prog_set(lerpf(prog_from, prog_to, 1.0), "地图数据已下载")
			return got
		_dl_next_ep(ep)
		tries += 1
		await get_tree().create_timer(1.0).timeout
	return []


func _overpass_download(lat: float, lon: float, size_m: float, out_path: String) -> bool:
	_dl_abort = false
	_dl_failed_tiles = 0
	var half: float = size_m * 0.5
	var parts: int = 1
	if size_m >= 3400.0:
		parts = 4
	elif size_m >= 1600.0:
		parts = 3
	elif size_m >= 1200.0:
		parts = 2
	var cell: float = size_m / float(parts)
	_pick_log("查询范围 %.0f m × %.0f m" % [size_m, size_m])
	var bbs: Array = []
	for pz in range(parts):
		for px in range(parts):
			var cxm: float = - half + cell * (float(px) + 0.5)
			var czm: float = - half + cell * (float(pz) + 0.5)
			var dlat: float = cell * 0.5 / 110540.0
			var dlon: float = cell * 0.5 / max(1.0, 111320.0 * cos(deg_to_rad(lat)))
			var blat: float = lat - czm / 110540.0
			var blon: float = lon + cxm / max(1.0, 111320.0 * cos(deg_to_rad(lat)))
			bbs.append("%.6f,%.6f,%.6f,%.6f" % [blat - dlat, blon - dlon, blat + dlat, blon + dlon])
	var dlat0: float = half / 110540.0
	var dlon0: float = half / max(1.0, 111320.0 * cos(deg_to_rad(lat)))
	var whole_bb: String = "%.6f,%.6f,%.6f,%.6f" % [lat - dlat0, lon - dlon0, lat + dlat0, lon + dlon0]
	var whole: Array = _dl_read_cache(whole_bb)
	if _dl_abort:
		return false
	var part_els: Array = []
	if not whole.is_empty():
		_pick_log("整张图之前下过，直接复用缓存")
		part_els = [whole]
	else:
		_pick_log("按 %d×%d 分块并发下载（每块单独缓存，断开也只补缺块）" % [parts, parts])
		var net_ok: bool = await _dl_rank_eps()
		if _dl_abort:
			return false
		if not net_ok:
			_pick_log("线路都很慢，继续试最快的那个，可能要等几分钟")
		part_els = await _overpass_fetch_parallel(bbs, cell, 2.0, 22.0)
	if _dl_abort:
		return false
	if _dl_failed_tiles > 0:
		_pick_log("有 %d/%d 块没下完，已下的块已缓存，再点一次只补缺的块" % [_dl_failed_tiles, bbs.size()])
		return false
	var all_els: Array = []
	for p in part_els:
		if p == null:
			continue
		all_els.append_array(p as Array)
	if all_els.is_empty():
		_pick_log("没有任何要素，换点或换范围试试")
		return false
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		_pick_log("写入失败：%s" % out_path)
		return false
	f.store_string(JSON.stringify({"elements": all_els}))
	f.close()
	_pick_log("要素共 %d 条已保存" % all_els.size())
	return true


func _wait_request_bucket(bucket: Array) -> void :
	var res: Array = await http_req.request_completed
	bucket.append(res)


func _write_map_meta(path: String, lat: float, lon: float, size_m: float) -> void :
	var f := FileAccess.open(path + ".meta", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"lat": lat, "lon": lon, "size": size_m}))
	f.close()


func _read_map_meta(path: String) -> Dictionary:
	if not FileAccess.file_exists(path + ".meta"):
		return {}
	var f := FileAccess.open(path + ".meta", FileAccess.READ)
	if f == null:
		return {}
	var j = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(j) != TYPE_DICTIONARY:
		return {}
	return {"lat": float(j.get("lat", 0.0)), "lon": float(j.get("lon", 0.0)), "size": float(j.get("size", 1400.0))}


func _write_world_meta() -> void :
	if active_save_path == "":
		return
	var rec := {
		"name": map_name, 
		"seed": map_seed, 
		"day": day, 
		"lastplay": int(Time.get_unix_time_from_system()), 
		"lat": map_lat, 
		"lon": map_lon, 
		"msize": map_size_m, 
		"mjson": current_map_json, 
	}
	var f := FileAccess.open(active_save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(rec))
	f.close()


func _default_map_cache() -> String:

	var da := DirAccess.open(MAP_DIR)
	if da == null:
		return ""
	var best := ""
	var best_ts := 0
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if fn.ends_with(".json"):
			var full: String = MAP_DIR + "/" + fn
			var ts: int = int(FileAccess.get_modified_time(full))
			if ts > best_ts:
				best_ts = ts
				best = full
		fn = da.get_next()
	da.list_dir_end()
	return best


func _spawn_wanderers() -> void :
	var n := rng.randi_range(1, 3)
	var ang := rng.randf_range(0, TAU)
	var pos := camp_pos + Vector3(cos(ang) * 34.0, 0, sin(ang) * 34.0)
	var mk := _make_marker("流 %d" % n, Color(0.92, 0.82, 0.32))
	mk.position = pos + Vector3(0, 3.6, 0)
	wanderers.append({"pos": pos, "n": n, "marker": mk})
	_toast("地图边缘出现流浪者，点「流」标识决定要不要接纳")


func _open_wander(w: Dictionary) -> void :
	selected_wander = w
	wander_panel.visible = true
	wander_info.text = "流浪者 %d 人请求加入，接纳后每天多吃口粮" % int(w["n"])


func _wander_accept() -> void :
	if selected_wander.is_empty():
		return
	var w: Dictionary = selected_wander
	for i in range(int(w["n"])):
		var a: float = TAU * float(i) / max(1.0, float(w["n"]))
		_spawn_unit(w["pos"] + Vector3(cos(a) * 1.5, 0, sin(a) * 1.5), true)
	_wander_cleanup(w)
	_toast("无业游民加入 %d 人，当前共 %d 人" % [int(w["n"]), survivors.size()])


func _wander_deny() -> void :
	if selected_wander.is_empty():
		return
	_wander_cleanup(selected_wander)
	_toast("已拒绝他们进入")


func _wander_cleanup(w: Dictionary) -> void :
	var mk: Node3D = w["marker"]
	if is_instance_valid(mk):
		mk.queue_free()
	wanderers.erase(w)
	wander_panel.visible = false
	selected_wander = {}


func _toggle_minimap() -> void :
	mini_panel.visible = not mini_panel.visible


func _trader_deal(src: String, cost: int, dst: String, amt: int) -> void :
	var have: int = int(get(src))
	if have < cost:
		_toast("不够，需要 %d" % cost)
		return
	set(src, have - cost)
	set(dst, int(get(dst)) + amt)
	_play_sfx("res://audio/build.wav", -10.0)
	_toast("成交")
	_update_ui()


func _refresh_palette() -> void :
	for r in build_rows:
		var b: Button = r
		var k: String = str(b.get_meta("kind", ""))
		if k == "":
			continue
		var d: Dictionary = BUILD_DEFS[k]
		var ok: bool = int(d["scrap"]) <= scrap and int(d["wood"]) <= wood
		b.disabled = not ok
		b.modulate = Color(1, 1, 1) if ok else Color(0.55, 0.55, 0.55)


func _toggle_palette() -> void :
	if build_mode:
		_cancel_build()
		return
	build_palette.visible = not build_palette.visible
	_refresh_palette()

func _rotate_build() -> void :

	build_rot = wrapf(build_rot + PI / 2.0, 0.0, TAU)
	if build_mode:
		_ghost_rotate()

func _ghost_rotate() -> void :
	if ghost != null and is_instance_valid(ghost):
		ghost.rotation.y = build_rot

func _cancel_build() -> void :
	if build_range_ring != null:
		build_range_ring.visible = false
	build_mode = false
	build_choice = ""
	if ghost != null:
		ghost.visible = false
	if ghost_label != null:
		ghost_label.visible = false
	btn_cancel_build.visible = false
	build_palette.visible = false
	_toast("已退出建造")

func _start_build(kind: String) -> void :
	var site := _site_active()
	if not site.is_empty():
		var frac: float = float(site.get("built", 0.0))
		_toast("上一处工地还在施工（%d%%），等它完工再建" % int(frac * 100.0))
		return
	var d: Dictionary = BUILD_DEFS[kind]
	if int(d["scrap"]) > scrap:
		_toast("%s需要 %d 废料，不够" % [d["name"], int(d["scrap"])])
		return
	if int(d["wood"]) > wood:
		_toast("%s需要 %d 木料，不够" % [d["name"], int(d["wood"])])
		return
	build_choice = kind
	build_rot = 0.0
	build_mode = true
	build_palette.visible = false
	btn_cancel_build.visible = true
	_ghost_ensure()
	_ghost_at(cam_target)
	_toast("%s · 施工约 %d 秒，完工前不能再建" % [d["name"], int(d["time"])])

func _ghost_ensure() -> void :
	if ghost != null and is_instance_valid(ghost):
		return
	ghost = MeshInstance3D.new()
	var bm := BoxMesh.new()
	ghost.mesh = bm
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.4, 1.0, 0.55, 0.45)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = gm
	world_root.add_child(ghost)
	ghost_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.9
	tm.outer_radius = 3.05
	tm.rings = 32
	ghost_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.4, 1.0, 0.55, 0.7)
	ghost_ring.material_override = rm
	ghost_ring.rotation_degrees = Vector3(90, 0, 0)
	ghost.add_child(ghost_ring)
	build_range_ring = MeshInstance3D.new()
	var brt := TorusMesh.new()
	brt.inner_radius = 33.7
	brt.outer_radius = 34.0
	brt.rings = 64
	build_range_ring.mesh = brt
	var brm := StandardMaterial3D.new()
	brm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brm.albedo_color = Color(0.45, 1.0, 0.6, 0.55)
	build_range_ring.material_override = brm
	build_range_ring.rotation_degrees = Vector3(90, 0, 0)
	build_range_ring.visible = false
	world_root.add_child(build_range_ring)
	ghost_label = Label3D.new()
	ghost_label.font = load("res://fonts/cjk.otf")
	ghost_label.font_size = 42
	ghost_label.pixel_size = 0.02
	ghost_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ghost_label.no_depth_test = true
	ghost_label.outline_size = 10
	ghost_label.visible = false
	world_root.add_child(ghost_label)


func _build_along_z() -> bool:
	return abs(build_rot - PI / 2.0) < 0.3 or abs(build_rot - 3.0 * PI / 2.0) < 0.3



func _snap_build_pos(w: Vector3) -> Vector3:
	var ox: float = camp_pos.x
	var oz: float = camp_pos.z
	if _is_wall_like(build_choice):
		var modlen: float = 6.4
		if _build_along_z():
			return Vector3(ox + snappedf(w.x - ox, 0.5), 0.0, oz + snappedf(w.z - oz, modlen))
		return Vector3(ox + snappedf(w.x - ox, modlen), 0.0, oz + snappedf(w.z - oz, 0.5))
	return Vector3(ox + snappedf(w.x - ox, 1.0), 0.0, oz + snappedf(w.z - oz, 1.0))



func _place_block_reason(p: Vector3) -> String:
	var lr: String = _lan_blocked_pos(p)
	if lr != "":
		return lr
	if Vector2(p.x - camp_pos.x, p.z - camp_pos.z).length() > 34.0:
		return "超出营地范围（34 米内）"
	for t in towers:
		if t["node"].position.distance_to(p) < 4.5:
			return "哨塔占着位置"
	for st in structures:
		if st["node"].position.distance_to(p) < 4.2:
			return "已有建筑占着位置"
	for b in buildings:
		var rad: float = float(b["rad"])
		if Vector2(b["pos"].x - p.x, b["pos"].z - p.z).length() < rad + 1.0:
			return "楼房占着位置"
	var d: Dictionary = BUILD_DEFS[build_choice]
	if int(d["scrap"]) > scrap or int(d["wood"]) > wood:
		return "资源不够（%d 废料 %d 木料）" % [int(d["scrap"]), int(d["wood"])]
	return ""


func _ghost_at(w: Vector3) -> void :
	if not build_mode or build_choice == "":
		if ghost != null:
			ghost.visible = false
		if ghost_label != null:
			ghost_label.visible = false
		return
	_ghost_ensure()
	var p: Vector3 = _snap_build_pos(w)
	ghost.visible = true
	ghost.position = p
	ghost.rotation.y = build_rot
	var sz: Vector3 = GHOST_SIZES.get(build_choice, Vector3(4, 2, 4))
	if _is_wall_like(build_choice) and _build_along_z():
		sz = Vector3(sz.z, sz.y, sz.x)
	var bm2: BoxMesh = ghost.mesh as BoxMesh
	bm2.size = sz
	ghost.position.y = sz.y * 0.5 + 0.02
	var d: Dictionary = BUILD_DEFS[build_choice]
	var reason: String = _place_block_reason(p)
	ghost_ok = reason == ""
	var col := Color(0.35, 1.0, 0.5, 0.45) if ghost_ok else Color(1.0, 0.35, 0.3, 0.45)
	var gm: StandardMaterial3D = ghost.material_override
	gm.albedo_color = col
	ghost.set_meta("base_a", col.a)
	gm.albedo_color.a = col.a * 0.75
	var rm2: StandardMaterial3D = ghost_ring.material_override
	rm2.albedo_color = Color(col.r, col.g, col.b, 0.85)
	ghost_ring.visible = build_choice == "tower"

	ghost_label.visible = true
	ghost_label.position = Vector3(p.x, sz.y + 1.2, p.z)
	if ghost_ok:
		ghost_label.text = "%s · %d废料 %d木料" % [str(d["name"]), int(d["scrap"]), int(d["wood"])]
		ghost_label.modulate = Color(0.6, 1.0, 0.65)
	else:
		ghost_label.text = reason
		ghost_label.modulate = Color(1.0, 0.6, 0.5)


func _can_place(p: Vector3) -> bool:
	return _place_block_reason(p) == ""


func _place_selected(w: Vector3) -> void :
	if build_choice == "":
		build_mode = false
		if ghost != null:
			ghost.visible = false
		if ghost_label != null:
			ghost_label.visible = false
		return
	var p: Vector3 = _snap_build_pos(w)
	var d: Dictionary = BUILD_DEFS[build_choice]
	var reason: String = _place_block_reason(p)
	if reason != "":
		_toast(reason)
		return
	scrap -= int(d["scrap"])
	wood -= int(d["wood"])
	var kind := build_choice
	_make_structure(kind, p.x, p.z, build_rot)
	_ghost_at(p)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	if int(d["scrap"]) > scrap or int(d["wood"]) > wood:
		_toast("%s建好，资源不够继续了" % d["name"])
		build_mode = false
		build_choice = ""
		if ghost != null:
			ghost.visible = false
		if ghost_label != null:
			ghost_label.visible = false
		btn_cancel_build.visible = false
		_update_ui()
	else:
		var cs: int = int(d["scrap"])
		var cw: int = int(d["wood"])
		var by_scrap := 99 if cs == 0 else int(scrap / cs)
		var by_wood := 99 if cw == 0 else int(wood / cw)
		var afford: int = min(by_scrap, by_wood)
		_toast("%s建好 · 还能再建 %d 个，继续拖放" % [d["name"], afford])


func _make_structure(kind: String, x: float, z: float, rot := 0.0) -> void :
	if kind == "tower":
		_build_tower_at(x, z)
		return
	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	n.rotation.y = rot
	world_root.add_child(n)
	_build_structure_visual(n, kind)
	var hp_map := {"wall": 400.0, "wall_wire": 120.0, "wall_metal": 900.0, "wall_brick": 1600.0, "gate": 1600.0, "gate_fort": 3500.0, "farm": 520.0, "depot": 600.0, "lab": 460.0, "antenna": 400.0, "garage": 800.0}
	var st_hp: float = hp_map.get(kind, 400.0)
	structures.append({"node": n, "type": kind, "hp": st_hp, "max": st_hp, "workers": 0, "built": 0.0, "bt": float(BUILD_DEFS.get(kind, {}).get("time", 10.0))})
	_mark_site(structures.back())


func _build_structure_visual(n: Node3D, kind: String) -> void :
	if kind == "gate":
		box(n, Vector3(6.4, 2.7, 0.9), Vector3(0, 1.35, 0), Color(0.36, 0.26, 0.18))
		box(n, Vector3(0.9, 3.5, 1.1), Vector3(-3.0, 1.75, 0), Color(0.3, 0.2, 0.13))
		box(n, Vector3(0.9, 3.5, 1.1), Vector3(3.0, 1.75, 0), Color(0.3, 0.2, 0.13))
		box(n, Vector3(2.0, 0.5, 0.25), Vector3(0, 2.95, -0.56), Color(0.85, 0.7, 0.3), 0.4)
		return
	if kind == "wall":
		box(n, Vector3(6.4, 1.9, 0.7), Vector3(0, 0.95, 0), Color(0.42, 0.3, 0.2))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(-3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(0.8, 3.0, 0.8), Vector3(3.0, 1.5, 0), Color(0.36, 0.26, 0.17))
		box(n, Vector3(6.4, 0.3, 0.9), Vector3(0, 1.95, 0), Color(0.5, 0.36, 0.24), 0.2)
	elif kind == "wall_wire":
		for i in range(4):
			box(n, Vector3(0.4, 1.4, 0.4), Vector3(-2.7 + i * 1.8, 0.7, 0), Color(0.42, 0.42, 0.4))
		for j in range(3):
			box(n, Vector3(6.4, 0.06, 0.06), Vector3(0, 0.5 + j * 0.4, 0), Color(0.62, 0.62, 0.6), 0.3)
		box(n, Vector3(6.4, 0.06, 0.06), Vector3(0, 0.5, 0), Color(0.62, 0.62, 0.6), 0.3)
	elif kind == "wall_metal":
		box(n, Vector3(6.4, 2.2, 0.5), Vector3(0, 1.1, 0), Color(0.52, 0.55, 0.58), 0.0, 1)
		for i in range(6):
			box(n, Vector3(0.16, 0.16, 0.12), Vector3(-2.6 + i * 1.04, 1.8, 0.3), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.55, 2.7, 0.55), Vector3(-3.1, 1.35, 0), Color(0.4, 0.43, 0.46), 0.0, 1)
		box(n, Vector3(0.55, 2.7, 0.55), Vector3(3.1, 1.35, 0), Color(0.4, 0.43, 0.46), 0.0, 1)
	elif kind == "wall_brick":
		box(n, Vector3(6.4, 2.5, 0.8), Vector3(0, 1.25, 0), Color(0.55, 0.31, 0.24))
		for i in range(6):
			box(n, Vector3(1.0, 0.2, 0.86), Vector3(-2.5 + i * 1.04, 0.6, 0), Color(0.48, 0.27, 0.21), 0.1)
			box(n, Vector3(1.0, 0.2, 0.86), Vector3(-2.5 + i * 1.04, 1.5, 0), Color(0.48, 0.27, 0.21), 0.1)
		box(n, Vector3(6.6, 0.18, 0.95), Vector3(0, 2.58, 0), Color(0.7, 0.7, 0.68), 0.1)
	elif kind == "gate_fort":
		box(n, Vector3(6.4, 3.4, 1.1), Vector3(0, 1.7, 0), Color(0.42, 0.45, 0.48), 0.0, 1)
		box(n, Vector3(1.4, 4.2, 1.5), Vector3(-3.2, 2.1, 0), Color(0.34, 0.36, 0.39))
		box(n, Vector3(1.4, 4.2, 1.5), Vector3(3.2, 2.1, 0), Color(0.34, 0.36, 0.39))
		for i in range(3):
			box(n, Vector3(5.6, 0.22, 1.2), Vector3(0, 0.9 + i * 1.2, 0), Color(0.28, 0.3, 0.33), 0.1)
		box(n, Vector3(2.4, 0.5, 0.3), Vector3(0, 3.75, -0.7), Color(0.9, 0.68, 0.28), 0.4)
	elif kind == "antenna":
		cyl(n, 0.5, 6.0, Vector3(0, 3.0, 0), Color(0.55, 0.58, 0.6))
		box(n, Vector3(3.0, 0.2, 0.4), Vector3(0, 5.4, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.4, 0.2, 3.0), Vector3(0, 5.0, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(1.6, 0.12, 1.6), Vector3(0, 6.2, 0), Color(0.35, 0.6, 0.7), 0.5)
	elif kind == "garage":
		box(n, Vector3(6.0, 3.0, 0.5), Vector3(0, 1.5, -2.6), Color(0.42, 0.44, 0.47))
		box(n, Vector3(0.5, 3.0, 5.6), Vector3(-2.8, 1.5, 0), Color(0.42, 0.44, 0.47))
		box(n, Vector3(0.5, 3.0, 5.6), Vector3(2.8, 1.5, 0), Color(0.42, 0.44, 0.47))
		box(n, Vector3(6.2, 0.25, 5.8), Vector3(0, 3.1, 0), Color(0.34, 0.36, 0.39))
		box(n, Vector3(4.0, 2.2, 0.2), Vector3(0, 1.1, 2.7), Color(0.85, 0.65, 0.25), 0.4)
	elif kind == "farm":
		box(n, Vector3(6.4, 0.18, 6.4), Vector3(0, 0.09, 0), Color(0.25, 0.33, 0.18))
		box(n, Vector3(0.5, 0.9, 0.5), Vector3(2.4, 1.2, 0), Color(0.4, 0.9, 0.35), 0.6)
		for i in range(5):
			box(n, Vector3(5.6, 0.35, 0.45), Vector3(0, 0.3, -2.4 + i * 1.2), Color(0.38, 0.5, 0.22))
			box(n, Vector3(0.4, 0.12, 5.6), Vector3(-2.0 + i * 1.0, 0.55, 0), Color(0.3, 0.42, 0.18))
	elif kind == "depot":
		box(n, Vector3(4.6, 2.4, 4.6), Vector3(0, 1.2, 0), Color(0.46, 0.36, 0.24))
		box(n, Vector3(5.2, 0.25, 5.2), Vector3(0, 2.55, 0), Color(0.32, 0.25, 0.17))
		box(n, Vector3(1.6, 0.9, 0.12), Vector3(0, 1.9, -2.34), Color(0.85, 0.62, 0.28))
		box(n, Vector3(0.5, 0.9, 0.5), Vector3(2.1, 3.0, 0), Color(0.95, 0.65, 0.25), 0.6)
		var crate := spawn_model(n, "res://models/props/box-large.glb", 1.1, 0.2)
		if crate != null:
			crate.position = Vector3(-1.3, 0, -1.4)
	elif kind == "lab":
		box(n, Vector3(4.2, 3.4, 4.2), Vector3(0, 1.7, 0), Color(0.72, 0.76, 0.79))
		box(n, Vector3(4.6, 0.22, 4.6), Vector3(0, 3.5, 0), Color(0.3, 0.62, 0.68), 0.4)
		box(n, Vector3(0.5, 0.9, 0.5), Vector3(2.1, 3.0, 0), Color(0.3, 0.85, 0.9), 0.6)
		cyl(n, 0.12, 4.0, Vector3(0, 5.6, 0), Color(0.5, 0.55, 0.58))

	if kind == "farm":
		box(n, Vector3(0.5, 1.4, 0.5), Vector3(2.6, 0.7, 2.6), Color(0.25, 0.45, 0.3))
	elif kind == "depot":
		box(n, Vector3(0.6, 1.6, 0.6), Vector3(2.0, 0.8, -2.0), Color(0.35, 0.5, 0.55))
	elif kind == "lab":
		box(n, Vector3(0.5, 2.0, 0.5), Vector3(-1.8, 1.0, -1.8), Color(0.4, 0.55, 0.75))


func _dawn() -> void :
	_set_phase("day")
	var sea_old: int = season
	season = _season_of_day(day)
	if season != sea_old:
		_apply_season()
		_toast("换季了 · %s" % str(SEASON_NAMES[season]))
	if day % 1 == 0:
		_radio("【无线电】这里是应急频道……第 %d 天，天亮了。抓紧时间搜刮，入夜后不要开灯。" % day)
	if OS.has_environment("FORCERAIN"):
		_weather_set("rain")
	elif weather_cd <= 0.0:
		if rng.randf() < 0.3:
			_weather_set("rain")
		else:
			_weather_set("clear")
		weather_cd = 1.0
	for b in buildings:
		if bool(b.get("breached", false)):
			continue
		if float(b.get("demo", 0.0)) > 0.0:
			continue
		b["hp"] = min(float(b.get("hp_max", 1.0)), float(b.get("hp", 0.0)) + float(b.get("hp_max", 1.0)) * 0.18)
	var shelters := 0
	for b in buildings:
		var brole := str(b.get("role", ""))
		if brole == "" or bool(b.get("breached", false)):
			continue
		var bw: int = int(b["workers"])
		var pw: float = _bld_work_power(b)
		if brole == "kitchen":
			_deposit("food", 1 + int(round(pw * 2.2)))
		elif brole == "lab":
			tech += 1.0 + pw * 1.2
		elif brole == "depot":
			_deposit("scrap", 1 + int(round(pw * 0.7)))
			_deposit("wood", 1 + int(round(pw * 0.7)))
		elif brole == "shelter":
			shelters += 1
		elif brole == "clinic":
			for u in survivors:
				u.set_meta("hp", min(100.0, float(u.get_meta("hp", 100.0)) + 6.0 + 5.0 * pw))
	survivor_cap = 8 + shelters * 2
	if shelters > 0:
		_toast("避难所 %d 栋 · 人口上限 %d" % [shelters, survivor_cap])
	var supply := 4
	var farm_gain := 0
	for b in buildings:
		var role := str(b.get("role", ""))
		if role == "farm":
			farm_gain += 6
		elif role == "depot":
			supply += 2
	for st in structures:
		if _site_of(st):
			continue
		if st["type"] == "farm":
			farm_gain += 8
		elif st["type"] == "depot":
			supply += 3
			wood += 3
		elif st["type"] == "lab":
			tech += 3.0
	if day >= 2 and day % 3 == 2:
		_spawn_wanderers()
	if day % 5 == 0:
		_panel_show(trader_panel)
		_toast("商队抵达，点中间面板交易")
		_radio("【无线电】一支商队靠近了你的街区，他们愿意交易。")
	var winter: bool = day >= 25 and day <= 35
	if winter:
		farm_gain = int(farm_gain * 0.5)
	scrap += supply
	food += farm_gain

	var ants := 0
	for st in structures:
		if str(st["type"]) == "antenna" and not _site_of(st):
			ants += 1
	if ants > 0 and day % 2 == 0 and survivors.size() < survivor_cap and food >= 12:
		food -= 6
		_add_survivor()

	for st in structures:
		if _site_of(st) or _is_wall_like(str(st["type"])):
			continue
		if int(st.get("workers", 0)) > 0:
			st["hp"] = min(float(st["max"]), float(st["hp"]) + float(st["max"]) * 0.08)
	var inj_n: int = 0
	for u2 in survivors:
		if is_instance_valid(u2) and bool(u2.get_meta("injured", false)):
			inj_n += 1
	if inj_n > 0 and med >= 2:
		var heal_n: int = mini(inj_n, int(med / 2))
		for u3 in survivors:
			if heal_n <= 0:
				break
			if is_instance_valid(u3) and bool(u3.get_meta("injured", false)):
				_set_injured(u3, false)
				u3.set_meta("hp", UNIT_HP * 0.72)
				heal_n -= 1
				med -= 2
	var eat: int = int(ceil(survivors.size() * 1.2))
	food -= eat
	var msg := "第 %d 天 · 补给 +%d 废料" % [day, supply]
	if winter:
		msg += " · 严冬减产"
	if farm_gain > 0:
		msg += " · 农场 +%d 食物" % farm_gain
	msg += " · 口粮 -%d" % eat
	if inj_n > 0:
		var left_inj: int = 0
		for u4 in survivors:
			if is_instance_valid(u4) and bool(u4.get_meta("injured", false)):
				left_inj += 1
		if left_inj == 0:
			msg += " · 伤员已治疗"
		else:
			msg += " · 还有 %d 人带伤（缺药）" % left_inj
	if food < 0:
		food = 0
		camp_hp = max(0.0, camp_hp - 8.0)
		msg += "（断粮，营地受损）"
	_toast(msg)
	if tech >= 100.0 and not has_won:
		_victory()
	_save_game()

func _nav_invalidate() -> void :
	nav_dirty = true


func _mark_site(t: Dictionary) -> void :
	var bn: Node3D = t["node"]
	t["built"] = 0.0
	var lb := Label3D.new()
	lb.text = "施工 0%"
	lb.font = load("res://fonts/cjk.otf")
	lb.font_size = 48
	lb.pixel_size = 0.02
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(1.0, 0.85, 0.35)
	lb.outline_size = 10
	lb.no_depth_test = true
	lb.position = Vector3(0, float(t.get("h", 3.0)) + 2.0, 0)
	bn.add_child(lb)
	t["site_lbl"] = lb


func _site_of(t: Dictionary) -> bool:
	return float(t.get("built", 1.0)) < 0.999


func _site_active() -> Dictionary:
	for st in structures:
		if _site_of(st):
			return st
	for t in towers:
		if _site_of(t):
			return t
	return {}


func _build_tick(dt: float) -> void :
	for st in structures:
		if not _site_of(st):
			continue
		var wb: int = int(st.get("workers", 0))
		st["built"] = min(1.0, float(st["built"]) + dt * (1.0 + 0.25 * float(wb)) / max(1.0, float(st.get("bt", 10.0))))
		var lbp: Variant = st.get("site_lbl", null)
		if is_instance_valid(lbp):
			lbp.text = "施工 %d%%" % int(float(st["built"]) * 100.0)
		if float(st["built"]) >= 1.0:
			_site_complete(st)
	for t in towers:
		if not _site_of(t):
			continue
		var wb2: int = int(t.get("crew", 0))
		t["built"] = min(1.0, float(t["built"]) + dt * (1.0 + 0.25 * float(wb2)) / max(1.0, float(t.get("bt", 10.0))))
		var lbt: Variant = t.get("site_lbl", null)
		if is_instance_valid(lbt):
			lbt.text = "施工 %d%%" % int(float(t["built"]) * 100.0)
		if float(t["built"]) >= 1.0:
			_site_complete(t)


func _site_force_complete(t: Dictionary) -> void :
	nav_dirty = true
	t["built"] = 1.0
	var lbl: Variant = t.get("site_lbl", null)
	if is_instance_valid(lbl):
		lbl.queue_free()
	t["site_lbl"] = null


func _site_complete(t: Dictionary) -> void :
	t["built"] = 1.0
	var lbl: Variant = t.get("site_lbl", null)
	if is_instance_valid(lbl):
		lbl.text = "完工"
		lbl.modulate = Color(0.55, 1.0, 0.6)

		var tw := create_tween()
		tw.tween_interval(1.6)
		tw.tween_callback(lbl.queue_free)
	t["site_lbl"] = null
	var nm: String = str(t.get("type", "哨塔"))

	if not _is_wall_like(nm) and is_instance_valid(t["node"]):
		_mark_type_icon(t["node"], nm)
	if nm == "garage":
		_spawn_vehicle(t["node"].position + Vector3(0, 0, 6.0))
	if nm == "":
		nm = "哨塔"
	_toast("%s完工 · 开始正常工作" % {"tower": "哨塔", "wall": "围墙", "gate": "大门", "farm": "农场", "depot": "仓库", "lab": "研究台"}.get(nm, "工地"))
	_play_sfx(SFX_BUILD, -4.0)
	_update_ui()


func _build_tower_at(x: float, z: float) -> void :
	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	world_root.add_child(n)
	box(n, Vector3(3.0, 1.0, 3.0), Vector3(0, 0.5, 0), Color(0.28, 0.3, 0.32))
	cyl(n, 0.55, 6.0, Vector3(0, 4.0, 0), Color(0.45, 0.47, 0.5))
	box(n, Vector3(2.6, 1.4, 2.6), Vector3(0, 7.4, 0), Color(0.3, 0.55, 0.42), 0.35)
	cyl(n, 0.9, 1.2, Vector3(0, 8.6, 0), Color(0.85, 0.35, 0.25), 0.4)
	var sand := spawn_model(n, "res://models/props/box-large.glb", 1.0, rng.randf() * TAU)
	if sand != null:
		sand.position = Vector3(1.4, 0, 1.2)
	towers.append({"node": n, "h": 8.6, "range": 24.0, "dmg": 22.0, "cd": 0.0, "hp": 5000.0, "max": 5000.0, "crew": 0, "weapon": 0, "type": "tower", "built": 0.0, "bt": float(BUILD_DEFS["tower"]["time"])})
	_mark_site(towers.back())

func _recruit() -> void :
	if survivors.size() >= survivor_cap:
		_toast("人力已满（%d）" % survivor_cap)
		return
	if food < RECRUIT_COST:
		_toast("食物不够，需要 %d" % RECRUIT_COST)
		return
	food -= RECRUIT_COST
	_add_survivor()
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()

func _add_survivor() -> void :
	var a := rng.randf() * TAU
	var nu: Node3D = _spawn_unit(camp_pos + Vector3(cos(a) * 8.5, 0, sin(a) * 8.5), true)
	_toast("新幸存者加入 · 职业：%s（%s）" % [_prof_name(nu), str(PROFS.get(_prof_of(nu), {}).get("d", "无加成"))])

func _repair() -> void :
	if scrap < REPAIR_COST:
		_toast("废料不够，需要 %d" % REPAIR_COST)
		return
	if camp_hp >= camp_max:
		_toast("营地是完整的")
		return
	scrap -= REPAIR_COST
	camp_hp = min(camp_max, camp_hp + 25.0)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	_toast("总部修好了 %d / %d" % [int(camp_hp), int(camp_max)])

func _game_over() -> void :
	phase = "over"
	_clear_save()
	_play_sfx("res://audio/night_bgm.wav", -18.0)
	over_panel.visible = true
	var t := over_panel.get_node("OverText") as Label
	t.text = "营地失守\n熬过了 %d 天" % day

func _dbg_pick_at(px: Vector2) -> void :
	var cam3: Camera3D = get_viewport().get_camera_3d()
	if cam3 == null:
		return
	var stack: Array = [get_tree().root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh != null:
				var ab: AABB = mi.global_transform * mi.get_aabb()
				var cc: Vector3 = ab.get_center()
				var bb := Rect2()
				var first := true
				for cx in [0, 1]:
					for cy in [0, 1]:
						for cz in [0, 1]:
							var corner: Vector3 = ab.position + Vector3(ab.size.x * cx, ab.size.y * cy, ab.size.z * cz)
							if cam3.is_position_behind(corner):
								continue
							var sp0: Vector2 = cam3.unproject_position(corner)
							if first:
								bb = Rect2(sp0, Vector2.ZERO)
								first = false
							else:
								bb = bb.expand(sp0)
				if not cam3.is_position_behind(cc) and not first and bb.has_point(px):
					var col := Color(0, 0, 0)
					if mi.material_override is StandardMaterial3D:
						col = (mi.material_override as StandardMaterial3D).albedo_color
					var vc := "no-color-array"
					if mi.mesh.get_surface_count() > 0:
						var arrs: Array = mi.mesh.surface_get_arrays(0)
						var cs: PackedColorArray = arrs[Mesh.ARRAY_COLOR]
						vc = "colors=%d" % cs.size()
						if cs.size() > 0:
							var mn := 1.0
							var mx := 0.0
							var avg := 0.0
							for q in range(0, cs.size(), 7):
								var l: float = cs[q].get_luminance()
								mn = min(mn, l)
								mx = max(mx, l)
								avg += l
							avg /= float(ceili(float(cs.size()) / 7.0))
							vc += " minL=%.3f maxL=%.3f avgL=%.3f" % [mn, mx, avg]
					var ms: String = "?"
					if mi.material_override is StandardMaterial3D:
						var sm: StandardMaterial3D = mi.material_override
						ms = "shade=%d vcol=%s tex=%s emis=%s(%s) rough=%.2f" % [int(sm.shading_mode), str(sm.vertex_color_use_as_albedo), str(sm.albedo_texture != null), str(sm.emission_enabled), str(sm.emission), sm.roughness]
					if OS.has_environment("PICKALL"):
						print("PICKALL ", mi.get_path(), " sz=", ab.size, " node=", mi.name)
					print("PICK ", mi.get_path(), " sz=", ab.size, " pos=", mi.global_position, " col=", col, " ", vc, " | ", ms, " | override=", mi.material_override)
		for ch in n.get_children():
			stack.append(ch)


func _save_shot_named(fname: String) -> void :
	if OS.has_environment("SHOTNOSHADOW"):
		if sun != null:
			sun.shadow_enabled = false
		if moon != null:
			moon.shadow_enabled = false
	if OS.has_environment("PROBESCAN"):
		_probe_scan()
	if OS.has_environment("RAYPX"):
		for grp2 in str(OS.get_environment("RAYPX")).split(";"):
			var p2: PackedStringArray = grp2.split(",")
			if p2.size() >= 2:
				var vpx := Vector2(float(p2[0]), float(p2[1]))
				var rinfo: String = _ray_mesh_hit(vpx)
				print("RAYHIT px=", vpx, " -> ", rinfo)
	if OS.has_environment("PICKPX"):
		var pp: PackedStringArray = str(OS.get_environment("PICKPX")).split(",")
		if pp.size() >= 2:
			_dbg_pick_at(Vector2(float(pp[0]), float(pp[1])))
	await RenderingServer.frame_post_draw
	var im: Image = get_viewport().get_texture().get_image()
	im.save_png("user://" + fname)
	print("SHOT_NAMED ", fname)
	var mr3: Node = city_root
	if OS.has_environment("LAYERSEQ") and city_root != null and fname == "mk_1.png":
		var ims: Image = get_viewport().get_texture().get_image()
		ims.save_png("user://lay_0.png")
		var steps: Array = []
		for k in city_root.get_children():
			if str(k.name) == "Landcover" or str(k.name) == "Grassland":
				steps.append(k)
		steps.append("water")
		var done_k := 0
		for sp in steps:
			if sp is Node3D:
				(sp as Node3D).visible = false
				done_k += 1
			else:
				for wm2 in city_root.find_children("*", "MeshInstance3D", true, false):
					var wmi2 := wm2 as MeshInstance3D
					if wmi2 != null and wmi2.material_override == _water_mat:
						wmi2.visible = false
				done_k += 1
			await RenderingServer.frame_post_draw
			var ims2: Image = get_viewport().get_texture().get_image()
			ims2.save_png("user://lay_%d.png" % done_k)
			print("LAYERSEQ step=", done_k, " ", sp if sp is Node3D else "water")
		# 再叠加隐藏道路
		for rk in city_root.find_children("Road*", "Node3D", true, false):
			rk.visible = false
		for pk in city_root.find_children("Plaza*", "Node3D", true, false):
			pk.visible = false
		for rk2 in city_root.find_children("RoadsA", "Node3D", true, false):
			rk2.visible = false
		await RenderingServer.frame_post_draw
		var ims3: Image = get_viewport().get_texture().get_image()
		ims3.save_png("user://lay_r.png")
		print("LAYERSEQ step=r")
		for bk in buildings:
			var bn: Variant = bk.get("node", null)
			if bn != null and is_instance_valid(bn):
				(bn as Node3D).visible = false
		await RenderingServer.frame_post_draw
		var ims4: Image = get_viewport().get_texture().get_image()
		ims4.save_png("user://lay_b.png")
		print("LAYERSEQ step=b")
	if OS.has_environment("GRPSHOT") and mr3 != null:
		var kids: Array = mr3.get_children()
		var gi2 := 0
		for kk in kids:
			var kid3 := kk as Node3D
			if kid3 == null:
				continue
			var nmk := String(kid3.name)
			var mc := kid3.find_children("*", "MeshInstance3D", true, false).size()
			if mc <= 0:
				continue
			kid3.visible = false
			await RenderingServer.frame_post_draw
			var im2: Image = get_viewport().get_texture().get_image()
			im2.save_png("user://grp_%d_%s.png" % [gi2, nmk])
			print("GRPSHOT ", gi2, " ", nmk, " meshes=", mc)
			kid3.visible = true
			gi2 += 1
			if gi2 >= 30:
				break

func _hq_transition_test() -> void :
	var cands2: Array = _pick_candidates()
	if cands2.is_empty():
		print("HQTRANS no candidates")
		get_tree().quit()
		return

	cam_target = cands2[0]["pos"] + Vector3(14.0, 0.0, 10.0)
	cam_dist = 24.0
	_update_camera()
	await get_tree().create_timer(0.6).timeout
	await _save_shot_named("hq_before.png")
	_choose_hq(cands2[0])
	await get_tree().create_timer(0.22).timeout
	await _save_shot_named("hq_mid1.png")
	await get_tree().create_timer(0.22).timeout
	await _save_shot_named("hq_mid2.png")
	await get_tree().create_timer(0.5).timeout
	await _save_shot_named("hq_after.png")
	get_tree().quit()

func _world_ui_test() -> void :
	_ensure_save_dir()

	var samples: Array = [["废土新城", 10086, 3], ["河畔据点", 20261119, 7], ["高地营地", 88888, 12]]
	for iw in range(samples.size()):
		var idw: String = str(iw + 1)
		var recd: Dictionary = {"name": samples[iw][0], "seed": samples[iw][1], "day": samples[iw][2]}
		var fw2 := FileAccess.open(_world_file(idw), FileAccess.WRITE)
		fw2.store_string(JSON.stringify(recd))
		fw2.close()

	_open_world_panel()
	await get_tree().create_timer(0.5).timeout
	await _save_shot_named("ui_worldlist.png")

	_open_new_world()
	await get_tree().create_timer(0.4).timeout
	await _save_shot_named("ui_newworld.png")
	new_world_panel.visible = false

	map_seed = 12345
	map_name = "测试世界"
	_open_map_info()
	await get_tree().create_timer(0.4).timeout
	await _save_shot_named("ui_mapinfo.png")
	get_tree().quit()

func _probe_scene(c: Vector3) -> void :
	var miss := 0
	var hits: Array = []
	for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var aabb: AABB = m.global_transform * m.get_aabb()
		var flat_big: bool = aabb.size.y < 2.0 and aabb.size.x * aabb.size.z > 200.0
		if not flat_big and not aabb.has_point(c + Vector3(0, 0.15, 0)):
			continue
		var mat: Material = m.material_override
		var col := Color.BLACK
		var nm := "?"
		if mat is StandardMaterial3D:
			col = (mat as StandardMaterial3D).albedo_color
		elif mat is ShaderMaterial:
			col = Color(0.5, 0.5, 0.5)
			nm = "SHADER:" + str((mat as ShaderMaterial).shader.resource_path.get_file())
		var mmn: String = "none"
		var mmat: Material = m.material_override
		if mmat is StandardMaterial3D:
			mmn = "std shade=%d vcol=%s emis=%.3f" % [int((mmat as StandardMaterial3D).shading_mode), str((mmat as StandardMaterial3D).vertex_color_use_as_albedo), (mmat as StandardMaterial3D).emission.r]
		elif mmat is ShaderMaterial:
			mmn = "shader " + str((mmat as ShaderMaterial).shader.resource_path.get_file())
		print("PROBE hit ", m.name, " size=", aabb.size, " pos=", aabb.position, " col=", col, " ", mmn, " parent=", m.get_parent().name)
		hits.append(m)
		if hits.size() > 8:
			break


func _breach_test() -> void :
	await get_tree().process_frame
	if buildings.is_empty():
		print("BREACHTEST no building")
		get_tree().quit()
		return
	var b: Dictionary = buildings[0]
	if not b.has("hp"):
		print("BREACHTEST no hp field")
	var u: Node3D = _spawn_unit(b["pos"], true)
	u.set_meta("bld", b)
	_set_inside(u, true)
	u.set_meta("state", "work")
	b["role"] = "kitchen"
	(b["node"] as Node3D).set_meta("role", "kitchen")
	_mark_role(b)
	b["workers"] = 1
	camp_pos = b["pos"] + Vector3(0, 0, 12)
	camp_hp = 100.0
	camp_max = 100.0
	_set_phase("day")
	for i in range(8):
		_spawn_zombie(b["pos"] + Vector3(cos(TAU * i / 8.0) * 4.5, 0, sin(TAU * i / 8.0) * 4.5), "walker")
	print("BREACHTEST start hp=", snappedf(float(b["hp"]), 1.0), " hpmax=", snappedf(float(b["hp_max"]), 1.0))
	for i in range(14):
		await get_tree().create_timer(1.0).timeout
		print("BREACHTEST t=%d hp=%s breached=%s workers=%d stock=%.0f" % [i + 1, str(snappedf(float(b["hp"]), 1.0)), str(bool(b.get("breached", false))), int(b["workers"]), float(b["stock"])])
	get_tree().quit()


func _shot_spawn_zombies() -> void :
	camp_pos = Vector3(0.0, 0.0, 90.0)
	if OS.has_environment("MARKTEST"):
		var mspread: float = float(OS.get_environment("MARKSPREAD")) if OS.has_environment("MARKSPREAD") else 1.2
		for i in range(5):
			var u: Node3D = _spawn_unit(Vector3(float(i) * mspread - 2.0 * mspread, 0.0, 8.0), true)
			u.set_meta("squad", i)
			u.set_meta("job", "squad")
			u.set_meta("state", "idle")
			squads[i].append(u)
		if OS.has_environment("MARKEXPAND"):
			for i in range(5):
				marker_expand.append([Vector3(float(i) * mspread - 2.0 * mspread, 0.0, 8.0), Time.get_ticks_msec() + 60000])
		cam_target = Vector3(0.0, 0.0, 8.0)
	_fog_reveal_around(Vector3(-4.0, 0.0, 6.0), 120.0)
	for i in range(fog_fade.size()):
		if bool(fog_known[i]):
			fog_fade[i] = 0.0
			if fog_mm != null and is_instance_valid(fog_mm):
				fog_mm.multimesh.set_instance_color(i, Color(0.78, 0.80, 0.83, 0.0))
	var groups: Array = [[Vector3(-4, 0, 10), 26], [Vector3(15, 0, 4), 9], [Vector3(-20, 0, -10), 18], [Vector3(8, 0, -19), 3]]
	for g in groups:
		var base: Vector3 = g[0]
		for i in range(int(g[1])):
			var a: float = TAU * float(i) / float(int(g[1]))
			var rr: float = 3.0 + 5.0 * float(i % 4) / 3.0
			_spawn_zombie(base + Vector3(cos(a) * rr, 0.0, sin(a) * rr), "walker")
	camp_hp = 100.0
	camp_max = 100.0
	_set_phase("day")
	_apply_daylight()
	_fog_reveal_around(Vector3(0.0, 0.0, 0.0), 85.0)
	for i in range(18):
		var a5: float = TAU * float(i) / 18.0
		_spawn_zombie(Vector3(70.0 + cos(a5) * 12.0, 0.0, -250.0 + sin(a5) * 12.0), "walker")
	cam_target = Vector3(0, 0, -40)
	if OS.has_environment("NAVSTAT"):
		print("NAVSTAT map=", map_size_m, " n=", nav_n, " cell=", nav_cell, " cover=", nav_n * nav_cell * 0.5, " blocked=", nav_block.size(), " blds=", buildings.size())
	if OS.has_environment("FOGCELLCHK"):
		if fog_n > 0:
			var gcen: int = int(fog_n / 2)
			for gz3 in range(gcen - 2, gcen + 3):
				for gx3 in range(gcen - 2, gcen + 3):
					if gz3 < 0 or gx3 < 0 or gz3 >= fog_n or gx3 >= fog_n:
						continue
					fog_known[gz3 * fog_n + gx3] = true
					_fog_fill_cell(gx3, gz3)
			print("FOGCELLCHK n=", fog_n, " half=", fog_half)
		fog_dirty = true
	if OS.has_environment("TAPCHK"):
		for i in range(5):
			print("TAPCHK i=", i, " squad_n=", squads[i].size(), " colcnt=", _col_count(i), " compact=", _col_is_compact(i))
	if OS.has_environment("TAPCHK"):
		for i in range(5):
			print("TAPCHK i=", i, " cnt=", _col_count(i), " compact=", _col_is_compact(i))
	if OS.has_environment("MARKTEST"):
		cam_target = Vector3(0.0, 0.0, 8.0)
	if OS.has_environment("CAMSPOT"):
		var cs: PackedStringArray = String(OS.get_environment("CAMSPOT")).split(",")
		if cs.size() >= 2:
			cam_target = Vector3(float(cs[0]), 0.0, float(cs[1]))
	cam_dist = float(OS.get_environment("SHOTDIST")) if OS.has_environment("SHOTDIST") else 340.0
	print("FOG dbg n=", fog_n, " mm=", fog_mm != null, " known=", fog_known.count(true))
	_update_camera()
	print("SHOTZ count=", zombies.size())


func _nav_component(c0: Vector2i) -> Dictionary:
	var n: int = nav_n
	if nav_bits.size() != n * n:
		return {}
	var seen := PackedByteArray()
	seen.resize(n * n)
	seen.fill(0)
	var q := PackedInt32Array()
	var si: int = c0.y * n + c0.x
	seen[si] = 1
	q.append(si)
	var head := 0
	var cnt := 0
	var mnx := c0.x
	var mxx := c0.x
	var mnz := c0.y
	var mxz := c0.y
	while head < q.size():
		var cur: int = q[head]
		head += 1
		cnt += 1
		var cx: int = cur % n
		var cz: int = cur / n
		mnx = mini(mnx, cx)
		mxx = maxi(mxx, cx)
		mnz = mini(mnz, cz)
		mxz = maxi(mxz, cz)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx: int = cx + dx
				var nz: int = cz + dz
				if nx < 0 or nz < 0 or nx >= n or nz >= n:
					continue
				var ni: int = nz * n + nx
				if seen[ni] != 0 or nav_bits[ni] != 0:
					continue
				seen[ni] = 1
				q.append(ni)
	return {"cnt": cnt, "w": (mxx - mnx + 1) * nav_cell, "h": (mxz - mnz + 1) * nav_cell}


func _nav_why(p: Vector3) -> String:
	if nav_river.has(_nav_wc(p)):
		return "river"
	var best := ""
	var bd := 9999.0
	for b in buildings:
		var bp: Vector3 = b["pos"]
		var fx3: float = float(b.get("fx", 0.0))
		var fz3: float = float(b.get("fz", 0.0))
		if fx3 <= 0.2 or fz3 <= 0.2:
			continue
		var dx: float = absf(p.x - bp.x)
		var dz: float = absf(p.z - bp.z)
		if dx <= fx3 + 0.35 and dz <= fz3 + 0.35:
			var d: float = maxf(dx - fx3, dz - fz3)
			if d < bd:
				bd = d
				var nd: Node3D = b.get("node") if b.has("node") else null
				var asz := Vector3.ZERO
				if nd != null and is_instance_valid(nd):
					asz = nd.scale
				best = "bld fx=%.2f fz=%.2f rad=%.2f scale=%s cls=%s" % [fx3, fz3, float(b.get("rad", 0.0)), str(asz), str(b.get("cls", ""))]
	if best != "":
		return best
	for st in structures:
		if not _is_wall_like(str(st["type"])):
			continue
		var sn: Node3D = st["node"]
		if not is_instance_valid(sn):
			continue
		if sn.global_position.distance_to(p) < nav_cell * 4.5:
			return "wall %s" % str(st["type"])
	return "unknown"


func _nav_nearest_free(c: Vector2i, rad: int = 16) -> Vector2i:
	# 楼体格子本身是"堵"的，得往外找一格能站的，否则连通区统计永远是 0
	if not _nav_b(c):
		return c
	for r in range(1, rad + 1):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var q := Vector2i(c.x + dx, c.y + dz)
				if not _nav_b(q):
					return q
	return c


func _nav_comp_size_at(c0: Vector2i) -> int:
	# 从某格出发能走到的连通区有多大片（用来判断营地是不是被围在死院子里）
	# 同一片连通区结果是一样的，按起始格缓存，选总部时 3900 栋楼不用各算一遍 BFS
	var n: int = nav_n
	if nav_bits.size() != n * n:
		return 0
	var ck0: int = c0.y * n + c0.x
	if _nav_comp_cache.has(ck0):
		return int(_nav_comp_cache[ck0])
	var seen := PackedByteArray()
	seen.resize(n * n)
	seen.fill(0)
	var q := PackedInt32Array()
	var si: int = c0.y * n + c0.x
	if nav_bits[si] != 0:
		return 0
	seen[si] = 1
	q.append(si)
	var head := 0
	while head < q.size():
		var cur: int = q[head]
		head += 1
		if head > 6000:
			_nav_comp_cache[ck0] = 6000
			return 6000
		var cx: int = cur % n
		var cz: int = cur / n
		for dz in range(-1, 2):
			var nz: int = cz + dz
			if nz < 0 or nz >= n:
				continue
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nx: int = cx + dx
				if nx < 0 or nx >= n:
					continue
				var ni: int = nz * n + nx
				if nav_bits[ni] != 0 or seen[ni] != 0:
					continue
				seen[ni] = 1
				q.append(ni)
	_nav_comp_cache[ck0] = q.size()
	return q.size()


func _nav_false_stats() -> void:
	# 诊断：寻路图上被判定"堵"、但附近根本没有楼的格子有多少（"看着没什么却过不去"的量化）
	var n: int = nav_n
	var halfsz: float = float(n) * nav_cell * 0.5
	var bad := 0
	var samples: Array = []
	var blk: Dictionary = {}
	for iz in range(n):
		var wz: float = - halfsz + (float(iz) + 0.5) * nav_cell
		for ix in range(n):
			if nav_bits[iz * n + ix] == 0:
				continue
			var wx: float = - halfsz + (float(ix) + 0.5) * nav_cell
			var p := Vector3(wx, 0.0, wz)
			var hit := false
			for b in _bld_query(p, 0.41):
				var bp: Vector3 = b["pos"]
				var fx3: float = float(b.get("fx", 0.0))
				var fz3: float = float(b.get("fz", 0.0))
				if fx3 > 0.2 and fz3 > 0.2:
					var poly: Array = b.get("poly", [])
					if _bld_irregular(b) and poly.size() >= 3:
						if _point_in_polygon(Vector2(wx - bp.x, wz - bp.z), poly):
							hit = true
					elif absf(wx - bp.x) < fx3 + 0.45 and absf(wz - bp.z) < fz3 + 0.45:
						hit = true
				else:
					var rad: float = float(b.get("rad", 0.0))
					if Vector2(wx - bp.x, wz - bp.z).length() < rad + 0.45:
						hit = true
				if hit:
					break
			if not hit:
				bad += 1
				var key := Vector2i(int(floor(wx / 50.0)), int(floor(wz / 50.0)))
				blk[key] = int(blk.get(key, 0)) + 1
				if samples.size() < 8:
					samples.append(Vector2(round(wx), round(wz)))
	var top: Array = []
	for kk in blk.keys():
		top.append([int(blk[kk]), kk])
	top.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	var tb := ""
	for i in range(mini(8, top.size())):
		tb += "%d@(%d,%d)m " % [int(top[i][0]), int(top[i][1].x) * 50 + 25, int(top[i][1].y) * 50 + 25]
	print("NAVFALSE bad=%d set=%d %s | top %s" % [bad, _nav_bits_set.size(), str(samples), tb])


func _nav_comp_stats() -> void:
	# 诊断：整张寻路图分成多少个连通块、最大那块占多少，用来判断"路是不是被堵死了"
	var n: int = nav_n
	var total: int = n * n
	if nav_bits.size() != total:
		print("NAVSTATS no-bits")
		return
	var lab := PackedByteArray()
	lab.resize(total)
	var q := PackedInt32Array()
	var free_n := 0
	var comps := 0
	var biggest := 0
	var tiny := 0
	for i in range(total):
		if nav_bits[i] != 0:
			continue
		free_n += 1
		if lab[i] != 0:
			continue
		comps += 1
		q.resize(0)
		q.append(i)
		lab[i] = 1
		var head := 0
		var cnt := 0
		while head < q.size():
			var cur: int = q[head]
			head += 1
			cnt += 1
			var cx: int = cur % n
			var cz: int = cur / n
			for dz in range(-1, 2):
				var nz: int = cz + dz
				if nz < 0 or nz >= n:
					continue
				for dx in range(-1, 2):
					if dx == 0 and dz == 0:
						continue
					var nx: int = cx + dx
					if nx < 0 or nx >= n:
						continue
					var ni: int = nz * n + nx
					if nav_bits[ni] != 0 or lab[ni] != 0:
						continue
					lab[ni] = 1
					q.append(ni)
		biggest = maxi(biggest, cnt)
		if cnt < 40:
			tiny += cnt
	print("NAVSTATS n=%d cell=%.2f free=%d comps=%d biggest=%d tiny_free=%d(%.1f%%)" % [n, nav_cell, free_n, comps, biggest, tiny, 100.0 * float(tiny) / maxf(1.0, float(free_n))])


func _nav_overlay_build(center: Vector3, radius: float) -> void:
	# 调试：把"寻路认为走不了"的格子在地面上刷成半透明红块，用来看是不是有看不见的墙
	var cells: Array[Vector2i] = []
	var half: float = float(nav_n) * nav_cell * 0.5
	var r: int = int(ceil(radius / nav_cell))
	var c0 := _nav_wc(center)
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := Vector2i(c0.x + dx, c0.y + dz)
			if c.x < 0 or c.y < 0 or c.x >= nav_n or c.y >= nav_n:
				continue
			if nav_bits[c.y * nav_n + c.x] != 0:
				cells.append(c)
	print("NAVOVL blocked_cells=", cells.size(), " nav=", nav_n, " cell=", nav_cell)
	var q := BoxMesh.new()
	q.size = Vector3(nav_cell * 0.92, 0.02, nav_cell * 0.92)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = cells.size()
	var w := _nav_cw(cells[0])
	var y := w.y
	for i in range(cells.size()):
		var p := _nav_cw(cells[i])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.6, p.z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.15, 0.12, 0.62)
	mat.no_depth_test = false
	mmi.material_override = mat
	add_child(mmi)


func _shot_mode() -> void :
	if OS.has_environment("NAVFALSE"):
		if nav_dirty:
			_nav_rebuild()
		_nav_false_stats()
	if OS.has_environment("NAVSTATS"):
		if nav_dirty:
			_nav_rebuild()
		_nav_comp_stats()
	if OS.has_environment("NAVSHOW"):
		if nav_dirty:
			_nav_rebuild()
		var nv: PackedStringArray = String(OS.get_environment("NAVC")).split(",") if OS.has_environment("NAVC") else PackedStringArray(["0", "0"])
		var nr: float = float(OS.get_environment("NAVR")) if OS.has_environment("NAVR") else 120.0
		_nav_overlay_build(Vector3(float(nv[0]), 0.0, float(nv[1])), nr)
	if OS.has_environment("MKCHK"):
		await get_tree().create_timer(0.6).timeout
		_begin_pick()
		var mc: Array = _pick_candidates()
		if mc.size() > 0:
			_choose_hq(mc[0])
		phase = "day"
		phase_t = 120.0
		time_scale = 0.0
		_apply_daylight()
		await get_tree().create_timer(1.2).timeout
		if not squads.is_empty() and not squads[0].is_empty():
			var u0: Node3D = squads[0][0]
			if is_instance_valid(u0):
				cam_target = Vector3(u0.position.x, 0, u0.position.z)
		if OS.has_environment("BPANEL"):
			# 面板检查：挑一栋最近的还没搜完的楼，把搜寻进度摆到指定值再打开面板
			var tgt_b: Dictionary = {}
			var bd_b := 99999.0
			for bb in buildings:
				if float(bb.get("stock", 0.0)) <= 0.0 or str(bb.get("role", "")) != "":
					continue
				var dd_b: float = Vector2(bb["pos"].x - camp_pos.x, bb["pos"].z - camp_pos.z).length()
				if dd_b < bd_b:
					bd_b = dd_b
					tgt_b = bb
			if not tgt_b.is_empty():
				tgt_b["search"] = float(OS.get_environment("BPANEL"))
				tgt_b["taken"] = {"food": 7, "scrap": 3}
				_open_bld(tgt_b)
				print("BPANEL open id=", int(tgt_b.get("id", -1)), " stock=", int(float(tgt_b["stock"])), " max=", int(float(tgt_b["stock_max"])), " sp=", float(tgt_b["search"]))
		if OS.has_environment("VEHMARK"):
			# 图标检查：营区旁摆齐五种车（空车），再拉进一队人，看白/绿与车型轮廓
			# 测试用：把前几个人编进 A 队，让牌子/连杆真的画出来
			if not survivors.is_empty():
				var sqv: Array = []
				for k2 in range(mini(4, survivors.size())):
					if is_instance_valid(survivors[k2]):
						sqv.append(survivors[k2])
				squads[0] = sqv
				print("VEHMARK squad0=", sqv.size())
			var proxy: Array = []
			for k in range(VEH_TYPES.size()):
				var vt: String = str(VEH_TYPES.keys()[k])
				var vo: Vector3 = camp_pos + Vector3(-16.0 + float(k) * 9.0, 0.0, 14.0)
				_spawn_vehicle(vo, vt)
				proxy.append(vt)
			print("VEHMARK spawn ", proxy)
			if not squads.is_empty() and not squads[0].is_empty():
				var sv: Dictionary = _vehicle_at(camp_pos + Vector3(-16.0, 0.0, 14.0), 6.0)
				print("VEHMARK veh=", sv.size())
			_update_markers()
			cam_trans_active = false
			cam_fly_active = false
			cam_dist = 28.0
			if not squads.is_empty() and not squads[0].is_empty():
				var u1: Node3D = squads[0][0]
				cam_target = Vector3(u1.position.x, 0, u1.position.z)
			_update_camera()
			await get_tree().create_timer(0.9).timeout
			_update_camera()
			await _save_shot_named("mz.png")
		for i in range(3):
			cam_trans_active = false
			cam_fly_active = false
			cam_dist = [55.0, 160.0, 420.0][i]
			_update_camera()
			await get_tree().create_timer(0.7).timeout
			_update_camera()
			await _save_shot_named("mk_%d.png" % i)
		get_tree().quit()
		return
	if OS.has_environment("GENCHK"):
		var parts: PackedStringArray = str(OS.get_environment("GENCHK")).split(",")
		if parts.size() >= 3:
			var glat: float = float(parts[0])
			var glon: float = float(parts[1])
			var gsz: float = float(parts[2])
			DirAccess.make_dir_recursive_absolute(MAP_DIR)
			var gp: String = MAP_DIR + "/gen.json"
			var t0: int = Time.get_ticks_msec()
			var okg: bool = true
			if OS.has_environment("NODL") and FileAccess.file_exists(gp):
				print("GENCHK reuse existing json")
			else:
				okg = await _overpass_download(glat, glon, gsz, gp)
			var fsz: int = -1
			if FileAccess.file_exists(gp):
				var gf := FileAccess.open(gp, FileAccess.READ)
				if gf != null:
					fsz = int(gf.get_length())
					gf.close()
			print("GENCHK dl ok=", okg, " sec=", (Time.get_ticks_msec() - t0) / 1000.0, " bytes=", fsz)
			if okg:
				map_size_m = gsz
				current_map_json = gp
				current_city_file = gp
				var t1: int = Time.get_ticks_msec()
				await _gen_city_osm(gp)
				print("GENCHK gen blds=", buildings.size(), " sec=", (Time.get_ticks_msec() - t1) / 1000.0)
				cam_trans_active = false
				cam_fly_active = false
				cam_target = Vector3.ZERO
				cam_dist = 900.0
				cam_yaw = 0.0
				_update_camera()
				await get_tree().create_timer(0.6).timeout
				await _save_shot_named("genchk.png")
		get_tree().quit()
		return

	if OS.has_environment("NAVPROBE"):
		await get_tree().create_timer(0.5).timeout
		_begin_pick()
		var npc: Array = _pick_candidates()
		if npc.size() > 0:
			_choose_hq(npc[0])
		_set_phase("day")
		await get_tree().create_timer(0.5).timeout
		_nav_rebuild()
		var _np_t0: int = Time.get_ticks_msec()
		var okc := 0
		var tot := 0
		var rngp := RandomNumberGenerator.new()
		rngp.seed = 7
		for b in buildings:
			if tot >= 150:
				break
			var bp2: Vector3 = b["pos"]
			var hx2: float = float(b.get("fx", 1.0))
			var ang: float = rngp.randf() * TAU
			var pt: Vector3 = bp2 + Vector3(cos(ang) * (hx2 + 2.2), 0, sin(ang) * (hx2 + 2.2))
			var clr := true
			for b2 in buildings:
				var cp2: Vector3 = b2["pos"]
				if Vector2(pt.x - cp2.x, pt.z - cp2.z).length() < float(b2["rad"]) + 1.5:
					clr = false
					break
			if not clr:
				continue
			if _nav_b(_nav_wc(pt)):
				continue
			tot += 1
			var pp2: Array = _nav_path(camp_pos, pt)
			if pp2.size() > 2:
				okc += 1
			else:
				if tot - okc <= 3:
					print("NAVPROBE fail at ", pt)
		var cs0: Vector2i = _nav_wc(camp_pos)
		var seen := {cs0: true}
		var q: Array = [cs0]
		var hd: int = 0
		var free_c := 0
		for ix0 in range(nav_n):
			for iz0 in range(nav_n):
				if not _nav_b(Vector2i(ix0, iz0)):
					free_c += 1
		while hd < q.size() and q.size() < 600000:
			var cu: Vector2i = q[hd]
			hd += 1
			for dx0 in range(-1, 2):
				for dz0 in range(-1, 2):
					var nb0 := cu + Vector2i(dx0, dz0)
					if seen.has(nb0) or _nav_b(nb0):
						continue
					seen[nb0] = true
					q.append(nb0)
		print("NAVPROBE camp=", camp_pos, " reach=", seen.size(), "/", free_c, " start_blocked=", _nav_b(cs0))
		var big := 0
		var bigfx := 0.0
		var sumfx := 0.0
		var nfx := 0
		var minx := 99999.0
		var maxx := -99999.0
		for b in buildings:
			var fx4: float = float(b.get("fx", 0.0))
			if fx4 > 0.0:
				sumfx += fx4
				nfx += 1
				if fx4 > bigfx:
					bigfx = fx4
				if fx4 > 40.0:
					big += 1
			var bpx: Vector3 = b["pos"]
			minx = minf(minx, bpx.x)
			maxx = maxf(maxx, bpx.x)
		print("NAVPROBE ms=", Time.get_ticks_msec() - _np_t0, " ok=", okc, "/", tot, " n=", nav_n, " blocked=", nav_block.size(), " river=", nav_river.size(), " bigfx=", big, " maxfx=", bigfx, " avgfx=", sumfx / maxf(1.0, float(nfx)), " xrange=", minx, "..", maxx, " map=", map_size_m)
		get_tree().quit()
		return
	if OS.has_environment("NAVDBG"):
		await get_tree().create_timer(0.6).timeout
		_begin_pick()
		var lc0: Array = _pick_candidates()
		if lc0.size() > 0:
			_choose_hq(lc0[0])
		_set_phase("day")
		await get_tree().create_timer(0.6).timeout
		_nav_rebuild()
		var inb := 0
		for c in nav_block.keys():
			if c.x >= 0 and c.y >= 0 and c.x < nav_n and c.y < nav_n:
				inb += 1
		print("NAVDBG inrange blocks=", inb, " of ", nav_n * nav_n)

		for br in river_bridges:
			var bz: float = float(br["z"])
			var bx: float = float(br["x"])
			var pA := Vector3(bx - 20.0, 0, bz)
			var pB := Vector3(bx + 20.0, 0, bz)
			var pp: Array = _nav_path(pA, pB)
			print("NAVDBG bridge at ", bx, ",", bz, " path=", pp.size())
		get_tree().quit()
		return
	if OS.has_environment("LOADENTERCHK"):
		await get_tree().create_timer(0.5).timeout
		_begin_pick()
		var lc: Array = _pick_candidates()
		if lc.size() > 0:
			_choose_hq(lc[0])
		_set_phase("day")
		await get_tree().create_timer(0.8).timeout
		var lb: Dictionary = {}
		var ld := 999.0
		for bb in buildings:
			if bb == hq_bld:
				continue
			var dd2: float = Vector2(bb["pos"].x - camp_pos.x, bb["pos"].z - camp_pos.z).length()
			if dd2 < ld and float(bb["stock"]) > 0.0:
				ld = dd2
				lb = bb
		_select_squad(0)
		_squad_enter(lb)
		await get_tree().create_timer(10.0).timeout
		print("LOADENTER pre workers=", int(lb["workers"]), " stock=", int(lb["stock"]))
		_save_game()
		await get_tree().create_timer(0.3).timeout
		await _load_world(active_world_id)
		await get_tree().create_timer(0.6).timeout
		var nb2: Dictionary = {}
		for bb in buildings:
			if Vector2(bb["pos"].x - lb["pos"].x, bb["pos"].z - lb["pos"].z).length() < 3.0:
				nb2 = bb
		var inz2 := 0
		for u in survivors:
			if is_instance_valid(u) and bool(u.get_meta("inside", false)):
				inz2 += 1
				var umb: Dictionary = u.get_meta("bld", {})
				var mind := 999.0
				for bb in buildings:
					mind = min(mind, Vector2(bb["pos"].x - u.position.x, bb["pos"].z - u.position.z).length())
				var inlist := false
				for bb3 in buildings:
					if bb3 == umb:
						inlist = true
						break
				print("LOADENTER u bldpos=", umb.get("pos"), " inbuildings=", inlist, " inside=", u.get_meta("inside"), " state=", u.get_meta("state"))
		print("LOADENTER post workers=", int(nb2.get("workers", 0)), " stock=", int(float(nb2.get("stock", 0.0))), " inside=", inz2, " blds=", buildings.size(), " manualcount=", _count_bld_workers(nb2))
		for u in survivors:
			if is_instance_valid(u) and bool(u.get_meta("inside", false)):
				print("LOADENTER u==nb2:", u.get_meta("bld", {}) == nb2)
		for st2 in range(5):
			await get_tree().create_timer(1.0).timeout
			print("LOADENTER t=", st2 + 1, " workers=", int(nb2.get("workers", 0)), " stock=", int(float(nb2.get("stock", 0.0))))
		get_tree().quit()
		return
	if OS.has_environment("ENTERCHK"):
		await get_tree().create_timer(0.6).timeout
		_begin_pick()
		var ec: Array = _pick_candidates()
		if ec.size() > 0:
			_choose_hq(ec[0])
		_set_phase("day")
		await get_tree().create_timer(1.0).timeout
		var eb: Dictionary = {}
		var ed := 999.0
		for bb in buildings:
			if bb == hq_bld:
				continue
			var dd: float = Vector2(bb["pos"].x - camp_pos.x, bb["pos"].z - camp_pos.z).length()
			if dd < ed and float(bb["stock"]) > 0.0:
				ed = dd
				eb = bb
		if eb.is_empty():
			print("ENTERCHK no bld")
			get_tree().quit()
			return
		print("ENTERCHK pick bld pos=", eb["pos"], " rad=", eb["rad"], " stock=", int(eb["stock"]), " max=", int(eb["stock_max"]))
		_select_squad(0)
		await get_tree().create_timer(0.2).timeout
		_squad_enter(eb)
		for st in range(8):
			await get_tree().create_timer(1.0).timeout
			var inz := 0
			for u in squads[0]:
				if is_instance_valid(u) and bool(u.get_meta("inside", false)):
					inz += 1
			print("ENTERCHK t=", st + 1, " workers=", int(eb["workers"]), " inside=", inz, " stock=", int(eb["stock"]), " pos0=", squads[0][0].position)
		cam_trans_active = false
		cam_fly_active = false
		cam_target = Vector3(eb["pos"].x, 0, eb["pos"].z)
		cam_dist = 52.0
		_update_camera()
		await get_tree().create_timer(0.5).timeout
		_update_camera()
		await _save_shot_named("enter_near.png")
		get_tree().quit()
		return
	if OS.has_environment("BRIDGECHK"):
		await get_tree().create_timer(0.6).timeout
		_begin_pick()
		var bc: Array = _pick_candidates()
		if bc.size() > 0:
			_choose_hq(bc[0])
		_set_phase("day")
		await get_tree().create_timer(0.6).timeout
		var bz: float = -25.5
		var bx: float = 0.0
		if river_bridges.size() > 1:
			var br0: Dictionary = river_bridges[1]
			bz = float(br0["z"])
			bx = float(br0["x"])
		else:
			bx = _river_cx(bz)
		var pA: Vector3 = Vector3(bx - 26.0, 0, bz)
		var pB: Vector3 = Vector3(bx + 26.0, 0, bz)
		var pp: Array = _nav_path(pA, pB)
		print("BRIDGECHK bz=", bz, " bx=", bx, " navpath=", pp.size())
		cam_trans_active = false
		cam_fly_active = false
		cam_target = Vector3(bx, 0, bz)
		cam_dist = 34.0
		cam_yaw = deg_to_rad(12.0)
		_update_camera()
		await get_tree().create_timer(0.5).timeout
		_update_camera()
		await _save_shot_named("bridge_view.png")
		get_tree().quit()
		return
	if OS.has_environment("MAPCHK"):
		await get_tree().create_timer(0.6).timeout
		_begin_pick()
		var mc: Array = _pick_candidates()
		if mc.size() > 0:
			_choose_hq(mc[0])
		_set_phase("day")
		await get_tree().create_timer(0.8).timeout
		cam_trans_active = false
		cam_fly_active = false
		cam_target = Vector3.ZERO
		cam_dist = 210.0
		cam_yaw = 0.0
		_update_camera()
		await get_tree().create_timer(0.4).timeout
		_update_camera()
		var mnx := 99999.0
		var mxx := -99999.0
		var mnz := 99999.0
		var mxz := -99999.0
		for bb in buildings:
			mnx = min(mnx, bb["pos"].x)
			mxx = max(mxx, bb["pos"].x)
			mnz = min(mnz, bb["pos"].z)
			mxz = max(mxz, bb["pos"].z)
		print("BLDSPAN x=", mnx, "..", mxx, " z=", mnz, "..", mxz)
		print("MAPCHK blds=", buildings.size(), " river_pts=", river_pts.size(), " bridges=", river_bridges, " diag=", diag_ang, " ring=", ring_r)
		await _save_shot_named("map_topdown.png")
		cam_dist = 72.0
		cam_target = Vector3(0, 0, -12)
		_update_camera()
		await get_tree().create_timer(0.4).timeout
		_update_camera()
		await _save_shot_named("map_mid.png")
		cam_dist = 34.0
		cam_target = Vector3.ZERO
		_update_camera()
		get_tree().quit()
		return
	if OS.has_environment("LOADCHK"):
		print("LOAD_SITE_empty=", _site_active().is_empty(), " structs=", structures.size(), " towers=", towers.size())
	await get_tree().create_timer(1.2).timeout
	if OS.has_environment("MENUBTN"):
		print("MENUBTN disabled=", btn_continue.disabled, " worlds=", _list_worlds().size())
		_open_world_panel()
		await get_tree().create_timer(0.5).timeout
		print("MENUBTN world_panel_visible=", world_panel.visible, " menu_visible=", menu_panel.visible)
		await _save_shot_named("menubtn_world.png")
		get_tree().quit()
		return
	if OS.has_environment("CHLOGCHK"):
		_show_menu()
		_open_changelog()
		await get_tree().create_timer(0.6).timeout
		await _save_shot_named("chlog.png")
		get_tree().quit()
		return
	if OS.has_environment("SCAVCHK"):
		_begin_pick()
		var c4: Array = _pick_candidates()
		if c4.is_empty():
			print("SCAVCHK no cands")
			get_tree().quit()
			return
		_choose_hq(c4[0])
		await get_tree().create_timer(1.0).timeout

		var tb: Dictionary = {}
		var bdist := 60.0
		for bb in buildings:
			if bb == hq_bld or float(bb["stock"]) <= 0.0:
				continue
			var dd: float = Vector2(bb["pos"].x - camp_pos.x, bb["pos"].z - camp_pos.z).length()
			if dd < bdist:
				bdist = dd
				tb = bb
		if tb.is_empty():
			print("SCAVCHK no building")
			get_tree().quit()
			return
		print("SCAVCHK target_stock=", int(tb["stock"]), " dist=", int(bdist))
		_select_squad(0)
		await get_tree().create_timer(0.2).timeout
		_squad_enter(tb)

		var waited := 0.0
		while float(tb["workers"]) <= 0.0 and waited < 26.0:
			await get_tree().create_timer(0.4).timeout
			waited += 0.4
		print("SCAVCHK arrived workers=", int(tb["workers"]), " waited=", waited, " stock=", int(tb["stock"]))

		_select_squad(0)
		await get_tree().create_timer(0.2).timeout
		_order_move(camp_pos + Vector3(12, 0, 12))
		await get_tree().create_timer(0.8).timeout
		var vis_n := 0
		for u in squads[0]:
			if is_instance_valid(u) and u.visible:
				vis_n += 1
		print("SCAVCHK left workers=", int(tb["workers"]), " stock=", int(tb["stock"]), " visible=", vis_n, " size=", squads[0].size())

		var orig_stock: float = float(tb["stock"])
		tb["stock"] = 11.0
		_save_game()
		await get_tree().create_timer(0.3).timeout
		_load_game()
		await get_tree().create_timer(0.3).timeout
		var found: float = -1.0
		for bb in buildings:
			if Vector2(bb["pos"].x - tb["pos"].x, bb["pos"].z - tb["pos"].z).length() < 1.0:
				found = float(bb["stock"])
		print("SCAVCHK reload stock=", int(found), " expected=11 (was ", int(orig_stock), ")")
		get_tree().quit()
		return
	if OS.has_environment("PICKCHK"):
		_begin_pick()
		await get_tree().create_timer(0.4).timeout
		var cands3: Array = _pick_candidates()
		print("PICKCHK phase=", phase, " cands=", cands3.size(), " blds=", buildings.size())
		if cands3.is_empty():
			get_tree().quit()
			return
		var b3: Dictionary = cands3[0]
		var wp3: Vector3 = b3["pos"] + Vector3(0, float(b3["h"]) * 0.5, 0)
		var sp3: Vector2 = cam.unproject_position(wp3)
		print("PICKCHK screen=", sp3)
		_handle_tap(sp3)
		await get_tree().create_timer(0.8).timeout
		print("PICKCHK after phase=", phase, " camp=", camp_pos, " survivors=", survivors.size())
		await _save_shot_named("pickchk_after.png")
		get_tree().quit()
		return
	if OS.has_environment("SEEDCHK"):
		var sig := 0
		for bv in buildings:
			sig = (sig * 31 + int(round(bv["pos"].x * 10.0)) + int(round(bv["pos"].z * 10.0)) * 7) % 1000000007
		print("SEEDSIG n=", buildings.size(), " sig=", sig)
		get_tree().quit()
		return
	if OS.has_environment("WORLDUI"):
		await _world_ui_test()
		return
	if OS.has_environment("LOADWORLD"):

		await _load_world("1")
		await get_tree().create_timer(0.6).timeout
		await _save_shot_named("loaded_world.png")
		print("LOADWORLD survivors=", survivors.size(), " day=", day, " seed=", map_seed)
		get_tree().quit()
		return
	if OS.has_environment("HQTRANS"):
		await _hq_transition_test()
		return
	if OS.has_environment("PICKPANCHK"):
		pick_lat = 34.261
		pick_lon = 108.9422
		_open_map_picker()
		await get_tree().create_timer(14.0).timeout
		print("PANCHK tiles=", pick_tiles_ok, " src=", pick_tile_src, " gcj=", pick_tile_gcj)
		print("PANCHK center0=", pick_lat, ",", pick_lon, " off=", pick_view_off, " tile=", pick_tile_x, ",", pick_tile_y)
		_pick_set_center_from_off(pick_view_off + Vector2(-120.0, 0.0))
		print("PANCHK after drag-left(内容左移=向东) center=", pick_lat, ",", pick_lon)
		_pick_set_center_from_off(_pick_off_for_center() + Vector2(0.0, 90.0))
		print("PANCHK after drag-down(向南) center=", pick_lat, ",", pick_lon)
		var before_tiles := pick_tiles_ok
		_pick_set_center_from_off(pick_view_off + Vector2(-900.0, -700.0))
		await _pick_after_center_change()
		print("PANCHK bigpan center=", pick_lat, ",", pick_lon, " tile=", pick_tile_x, ",", pick_tile_y, " tiles=", pick_tiles_ok, " (before ", before_tiles, ")")
		var saved := Vector2(pick_lat, pick_lon)
		_pick_layout(_pick_off_for_center())
		_pick_set_center_from_off(pick_view_off)
		print("PANCHK roundtrip err=", (Vector2(pick_lat, pick_lon) - saved).length())
		await _save_shot_named("pickpan.png")
		get_tree().quit()
		return
	if OS.has_environment("CITYPICK"):
		_open_map_picker()
	if OS.has_environment("ZOOM"):
		cam_dist = 16.0
		set_meta("zoom", 1)
	if OS.has_environment("SELFRAME"):
		_select_squad(0)
		cam_dist = 26.0
		_update_camera()
	if OS.has_environment("PANEL"):
		var near: Dictionary = {}
		var bd := 999.0
		for b in buildings:
			var d: float = b["pos"].length()
			if d < bd:
				bd = d
				near = b
		if not near.is_empty():
			_open_bld(near)
			_assign_worker(near)
			_assign_worker(near)
	if OS.has_environment("SQUAD"):
		var nb: Dictionary = {}
		var bdd := 999.0
		for bb in buildings:
			var dd: float = Vector2(bb["pos"].x, bb["pos"].z).length()
			if dd < bdd:
				bdd = dd
				nb = bb
		if not nb.is_empty():
			_select_squad(0)
			_squad_enter(nb)
			squad_order[0] = "搜刮中"
			await get_tree().create_timer(8.0).timeout
	if OS.has_environment("PICKAUTO"):
		var cands := _pick_candidates()
		if cands.size() > 0:
			_choose_hq(cands[0])
			await get_tree().create_timer(0.6).timeout
			cam_dist = 34.0
			if OS.has_environment("WIDE"):
				cam_dist = 90.0
			if OS.has_environment("PROPSHOT"):
				cam_dist = 26.0
				if is_instance_valid(prop_root) and prop_root.get_child_count() > 0:
					var pidx_env: int = int(OS.get_environment("PROPIDX")) if OS.get_environment("PROPIDX") != "" else 6
					pidx_env = clamp(pidx_env, 0, prop_root.get_child_count() - 1)
					var pick: Node3D = prop_root.get_child(pidx_env)
					cam_target = pick.position
					print("PROPCOUNT ", prop_root.get_child_count())
			_update_camera()
			if OS.has_environment("PAUSESHOT"):
				_open_pause()
			if OS.has_environment("MINIMAP"):
				mini_panel.visible = true
			if OS.has_environment("TRADER"):
				_panel_show(trader_panel)
			if OS.has_environment("MARKERS"):
				_toggle_squad_list()
			if OS.has_environment("MARKER2"):
				cam_dist = 12.0
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("VIEW2D"):
				cam_dist = 180.0
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("VIEWTILT"):
				cam_dist = 70.0
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("ROT3D"):
				cam_yaw = deg_to_rad(45.0)
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("ROT2D"):
				cam_dist = 180.0
				cam_yaw = deg_to_rad(45.0)
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("CONVOY"):
				_select_squad(0)
				var move_tgt := camp_pos + Vector3(52.0, 0.0, 44.0)
				_order_move(move_tgt)
				cam_dist = 72.0

				for _st in range(8):
					await get_tree().create_timer(0.7).timeout
					if convoys.size() > 0:
						var cv0: Dictionary = convoys[0]
						cam_target = cv0["leader"].position
						_update_camera()
						var spread := 0.0
						for mi2 in range(cv0["members"].size()):
							var tg: Vector3 = _member_world_target(cv0, mi2)["p"]
							var u2: Node3D = cv0["members"][mi2]
							var sp2: float = Vector2(u2.position.x - tg.x, u2.position.z - tg.z).length()
							spread = max(spread, sp2)
						print("CONVOYSPREAD ", spread, " pidx=", cv0["pidx"], " path=", cv0["path"].size())
						if OS.has_environment("CONVOYDBG"):
							print("LEADER ", cv0["leader"].position)
							for mi3 in range(cv0["members"].size()):
								var uu: Node3D = cv0["members"][mi3]
								print("  U", mi3, " pos=", uu.position, " catch=", uu.get_meta("catch_path", []), " cpidx=", uu.get_meta("catch_pidx", 0))
				await get_tree().create_timer(0.5).timeout
			if OS.has_environment("GARAGE"):
				_spawn_vehicle(camp_pos + Vector3(6, 0, 4))
			if OS.has_environment("VEHTEST"):
				print("VEHPOS", vehicles[0]["node"].position)
				for tx in [-20, -10, 0, 10, 20]:
					for tz in [-20, 0, 20]:
						var w2 := Vector3(tx, 0, tz)
						for v in vehicles:
							if Vector2(v["node"].position.x - w2.x, v["node"].position.z - w2.z).length() < 2.8:
								print("HIT", w2)
			if OS.has_environment("DOG"):
				_train_dog()
			if OS.has_environment("SAVETEST"):
				_spawn_vehicle(camp_pos + Vector3(6, 0, 4))
				_train_dog_at(camp_pos + Vector3(-5, 0, 3))

				if not squads[0].is_empty():
					_release_to_idle(squads[0][0])
				_save_game()
				print("SAVETEST_BEFORE survivors=", survivors.size(), " idle=", _count_idle(), " vehicles=", vehicles.size(), " dogs=", dogs.size(), " squad0=", squads[0].size())
			if OS.has_environment("WANDER"):
				_spawn_wanderers()
				if not wanderers.is_empty():
					_open_wander(wanderers[0])
			if OS.has_environment("STACK"):

				var sp0 := camp_pos + Vector3(8, 0, 6)
				for u in survivors:
					u.position = sp0
				cam_dist = 26.0
				cam_target = camp_pos
				_update_camera()
			if OS.has_environment("STACKZOOM"):

				var cdist2: float = float(OS.get_environment("ZD")) if OS.get_environment("ZD") != "" else 70.0
				var base_s := camp_pos + Vector3(0, 0, 10)
				for u in squads[0]:
					u.position = base_s
				for u in squads[1]:
					u.position = base_s + Vector3(6.0, 0, 0)
				cam_target = base_s + Vector3(3, 0, 0)
				cam_dist = cdist2
				if OS.has_environment("TOP2D"):
					cam_dist = 180.0
				_update_camera()
				_update_markers()
			if OS.has_environment("INTERIOR"):
				for b in buildings:
					if b.get("role", "") != "hq":
						_ensure_interior(b)
						_set_roof(b, 0.22)
						cam_target = b["pos"]
						cam_dist = 22.0
						_update_camera()
						break
			if OS.has_environment("TOWERRUIN"):
				_build_tower_at(camp_pos.x + 12.0, camp_pos.z + 6.0)
				_site_force_complete(towers.back())
				towers.back()["crew"] = 2
				_destroy_tower(towers.back())
				for st3 in structures:
					if str(st3["type"]) == "tower_ruin":
						_open_struct(st3)
						print("RUIN_OK crew=", st3.get("crew", 0))
			if OS.has_environment("SITETEST"):
				_start_build("wall")
				_place_selected(camp_pos + Vector3(-11.0, 0, 7.0))
				build_mode = true
				build_choice = "wall"
				_start_build("tower")
				print("SITE first=", float(_site_active().get("built", 1.0)), " choice_after=", build_choice)
			if OS.has_environment("SITESHOT"):
				_start_build("wall")
				_place_selected(camp_pos + Vector3(-11.0, 0, 7.0))
				await get_tree().create_timer(3.0).timeout
				print("SITE progress=", float(_site_active().get("built", 1.0)))
			if OS.has_environment("DEMOSHOT"):
				var td: Dictionary = {}
				for bb in buildings:
					if bb != hq_bld and float(bb["rad"]) >= 2.6:
						td = bb
						break
				if not td.is_empty():
					td["workers"] = 1
					td["demo"] = 0.42
					td["demo_total"] = 30.0
					td["demo_req"] = 2
					_open_bld(td)
			if OS.has_environment("DEMOTEST"):
				var tg: Dictionary = {}
				for bb in buildings:
					if bb != hq_bld and float(bb["rad"]) >= 2.6:
						tg = bb
						break
				if not tg.is_empty():
					tg["workers"] = 2
					tg["demo"] = 0.001
					tg["demo_total"] = 6.0
					tg["demo_req"] = 2
					var s0: int = scrap
					for i in range(20):
						_demo_tick(1.0)
					print("DEMO_RESULT gain_s=", scrap - s0, " still=", buildings.size())
			if OS.has_environment("BUILD"):
				build_palette.visible = true
		if OS.has_environment("PLACE"):
			scrap = 320
			wood = 220
			_make_structure("farm", 0, -13)
			_make_structure("depot", 12, -8)
			_make_structure("lab", -12, -8)
			for i in range(5):
				_make_structure("wall", -12.8 + float(i) * 6.4, 13.0)
			cam_dist = 30.0
			cam_target = Vector3(0, 0, -2)
			_update_camera()
			print("PLACE_DEBUG n=", structures.size(), " first=", structures[0]["node"].position, " kids=", structures[0]["node"].get_child_count())
	if OS.has_environment("DAWN"):
		day = 3
		tech = 97.0
		_dawn()
		print("DAWN_DEBUG tech=", tech, " food=", food, " scrap=", scrap, " win=", has_won)
	if OS.has_environment("NIGHT"):
		_set_phase("night")
		for i in range(8):
			var a := TAU * float(i) / 8.0
			_spawn_zombie(camp_pos + Vector3(cos(a) * 22.0, 0, sin(a) * 22.0), "walker")
	if OS.has_environment("RALLYCHK"):
		await get_tree().create_timer(7.0).timeout
	if OS.has_environment("DUMPFLAT"):
		var cnt := 0
		for mi in world_root.find_children("*", "MeshInstance3D", true, false):
			var cx: float = mi.global_position.x
			var cz: float = mi.global_position.z
			if abs(cx) > 120.0 or abs(cz) > 120.0:
				continue
			var ab: AABB = mi.get_aabb()
			var sx: float = ab.size.x * mi.scale.x
			var sy: float = ab.size.y * mi.scale.y
			var sz: float = ab.size.z * mi.scale.z
			if sx > 5.0 and sz > 5.0 and sy < 1.0:
				print("FLAT name=", mi.name, " parent=", mi.get_parent().name, " gp=", mi.get_parent().get_parent().name if mi.get_parent().get_parent() != null else "-", " size=", Vector3(sx, sy, sz), " y=", mi.global_position.y, " col=", mi.material_override.albedo_color if mi.material_override is StandardMaterial3D else "shader")
				cnt += 1
				if cnt > 12:
					break
	if OS.has_environment("DBGSTAT"):
		var mi_n := 0
		var mm_n := 0
		var tris := 0
		var surf := 0
		for n in world_root.find_children("*", "MeshInstance3D", true, false):
			var m2 := n as MeshInstance3D
			mi_n += 1
			if m2.mesh == null:
				continue
			surf += m2.mesh.get_surface_count()
			for si2 in range(m2.mesh.get_surface_count()):
				var arr := m2.mesh.surface_get_arrays(si2)
				if arr.size() > 0 and arr[Mesh.ARRAY_INDEX] != null:
					tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
					tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		for n2 in world_root.find_children("*", "MultiMeshInstance3D", true, false):
			mm_n += 1
		print("STAT mi=", mi_n, " mm=", mm_n, " surfaces=", surf, " tris=", tris, " blds=", buildings.size(), " FPS=", Engine.get_frames_per_second())
	if OS.has_environment("PROBE"):
		var pvs: Vector3 = Vector3(60, 0, 60)
		if OS.has_environment("PROBEPOS"):
			var pp3: PackedStringArray = str(OS.get_environment("PROBEPOS")).split(",")
			if pp3.size() >= 3:
				pvs = Vector3(float(pp3[0]), float(pp3[1]), float(pp3[2]))
		_probe_scene(pvs)
	if OS.has_environment("ZOOMIN"):
		cam_target = Vector3(60, 0, 60)
		cam_dist = 45.0
		_update_camera()
	if OS.has_environment("TOP"):
		cam_target = Vector3(60, 0, 60)
		cam_dist = 130.0
		_update_camera()
	if OS.has_environment("CAMD"):
		cam_dist = float(OS.get_environment("CAMD"))
		var cx2: float = float(OS.get_environment("CAMX")) if OS.has_environment("CAMX") else 0.0
		var cz2: float = float(OS.get_environment("CAMZ")) if OS.has_environment("CAMZ") else 0.0
		cam_target = Vector3(cx2, 0, cz2)
		_update_camera()
	if OS.has_environment("FORCEDAY"):
		time_scale = 0.0
		_set_phase("day")
		sun.rotation_degrees = Vector3(-58, -40, 0)
		if not OS.has_environment("SHADOWON"):
			sun.shadow_enabled = false
		var pt_env: float = float(OS.get_environment("PHASET")) if OS.has_environment("PHASET") else 150.0
		phase_t = pt_env
	if OS.has_environment("AMB"):
		env.ambient_light_energy = float(OS.get_environment("AMB"))
		env.adjustment_brightness = 1.6
	if OS.has_environment("NOSHADOW"):
		sun.shadow_enabled = false
		moon.shadow_enabled = false
	if OS.has_environment("SKIPBLD"):
		get_tree().call_group("bld", "set_visible", false)
	if OS.has_environment("LANDSHOW"):
		lan_role = 2
		var fake_u: Array = []
		for i in range(10):
			fake_u.append([-8.0 + float(i % 5) * 2.6, -5.0 + float(i / 5) * 2.8, 0.0, 0])
		var fake_s: Array = []
		for i in range(4):
			fake_s.append([4.0 + float(i) * 3.2, 3.0, 0.0, "tower"])
		remote = {"n": "对方营地", "c": [0.0, 0.0, 100.0], "u": fake_u, "s": fake_s, "d": 1, "pp": 10}
		_lan_apply_remote()
		print("LANDSHOW mirrors u=", remote_units.size(), " s=", remote_structs.size())
	await get_tree().create_timer(float(OS.get_environment("SHOTWAIT")) if OS.has_environment("SHOTWAIT") else 2.5).timeout
	await RenderingServer.frame_post_draw
	if OS.has_environment("ZOOM"):
		cam_target = Vector3(0, 0, 2)
		_update_camera()
		await get_tree().create_timer(0.4).timeout
	if OS.has_environment("PICKPX"):
		var pp: PackedStringArray = str(OS.get_environment("PICKPX")).split(",")
		if pp.size() >= 2:
			_dbg_pick_at(Vector2(float(pp[0]), float(pp[1])))
	if OS.has_environment("DUMPTREE"):
		_dump_tree()
	if OS.has_environment("DUMPNODES"):
		_dump_nodes()
	if OS.has_environment("PROBESCAN"):
		_probe_scan()
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot.png")
	print("SHOT_SAVED ", ProjectSettings.globalize_path("user://shot.png"))
	get_tree().quit()

# ================================================================
#  局域网联机
#  房主生成唯一一份地图（压缩分块下发），两端在同图上各守自己的营地：
#  幸存者 / 资源 / 建筑 / 队伍全部本地模拟；对方的人和塔只做只读镜像，
#  点不动、下不了命令。
# ================================================================

func _lan_is() -> bool:
	return lan_role != 0

func _lan_port() -> int:
	if OS.has_environment("LANPORT"):
		return int(OS.get_environment("LANPORT"))
	return LAN_PORT

func _lan_ip() -> String:
	var ips: PackedStringArray = IP.get_local_addresses()
	for a in ips:
		var s: String = str(a)
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			return s
	for a in ips:
		var s2: String = str(a)
		if not s2.begins_with("127") and not s2.contains(":"):
			return s2
	return "127.0.0.1"

func _lan_peer_id() -> int:
	var enet0 := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	for pid in multiplayer.get_peers():
		if enet0 != null:
			var pkt0: ENetPacketPeer = enet0.get_peer(int(pid))
			if pkt0 != null and pkt0.get_state() != ENetPacketPeer.STATE_CONNECTED:
				continue
		return int(pid)
	return 0

# ---------------- 开房 / 加入 ----------------

func _lan_host() -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(_lan_port(), LAN_MAX)
	if err != OK:
		_toast("开房失败：端口被占用")
		return false
	multiplayer.multiplayer_peer = peer
	if multiplayer.peer_connected.is_connected(_lan_on_peer_in):
		multiplayer.peer_connected.disconnect(_lan_on_peer_in)
	if multiplayer.peer_disconnected.is_connected(_lan_on_peer_out):
		multiplayer.peer_disconnected.disconnect(_lan_on_peer_out)
	multiplayer.peer_connected.connect(_lan_on_peer_in)
	multiplayer.peer_disconnected.connect(_lan_on_peer_out)
	lan_role = 1
	lan_status = "房间已开，等对方连进来（IP " + _lan_ip() + "）"
	print("LAN_HOST ip=", _lan_ip(), ":", _lan_port())
	return true

func _lan_join(ip: String) -> void:
	if ip.strip_edges() == "":
		_toast("先填房主的 IP")
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), _lan_port())
	if err != OK:
		_toast("地址无效")
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(_lan_on_joined)
	multiplayer.connection_failed.connect(_lan_on_join_fail)
	multiplayer.server_disconnected.connect(_lan_on_host_left)
	lan_role = 2
	lan_status = "正在连接 " + ip + " …"
	print("LAN_JOIN try ", ip)

func _flush_save_thread() -> void:
	if save_thread == null:
		return
	if save_thread.is_started():
		save_thread.wait_to_finish()
	save_thread = null

func _lan_close() -> void:
	_flush_save_thread()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	lan_role = 0
	lan_conn = 0
	lan_status = ""
	lan_host_map_ok = false
	lan_client_map_ok = false
	lan_started = false
	lan_send_total = 0
	lan_send_i = 0
	lan_map_payload = PackedByteArray()
	lan_src_path = ""
	lan_src_meta = {}
	lan_src_label = ""
	lan_world_ready = false
	lan_from_save = false
	lan_pick_for_host = false
	lan_save_ms = 0
	lan_last_snap_ms = 0
	lan_fog_last = PackedByteArray()
	lan_ally_offline = false
	lan_ally_restored = false
	lan_ally_structs = []
	lan_ally_camp = []
	_lan_clear_remote()

func _lan_relax_timeout(wide := true) -> void:
	var pp: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if pp == null:
		return
	var ids: Array = []
	for pid in multiplayer.get_peers():
		ids.append(int(pid))
	if lan_role == 2:
		ids.append(1)
	for pid2 in ids:
		var ep: ENetPacketPeer = pp.get_peer(int(pid2))
		if ep != null:
			# 默认 30 秒不回包就断线；另一端生成 5MB 地图时主线程会卡一阵，
			# 手机/平板上很容易被误判成"对方离开了房间"。
			ep.set_timeout(96 if wide else 24, 5000, 120000 if wide else 30000)

func _lan_on_peer_in(id: int) -> void:
	lan_conn += 1
	_lan_relax_timeout()
	lan_status = "对方已接入，点「开始」同步地图"
	print("LAN_PEER_IN ", id)
	_lan_refresh_panel()

func _lan_on_peer_out(id: int) -> void:
	lan_conn = maxi(0, lan_conn - 1)
	lan_client_ready = false
	lan_client_map_ok = false
	print("LAN_PEER_OUT ", id, " role=", lan_role, " started=", lan_started)
	if lan_role == 1 and lan_started:
		# 房主视角：队友只是"下线"，不是整局结束。
		# 他的小队撤回/消失，他的建筑、哨塔、总部标识留在图上（只是镜像，不参与交战）。
		lan_ally_offline = true
		lan_ally_structs = (remote.get("s", []) as Array).duplicate(true)
		lan_ally_camp = (remote.get("c", []) as Array).duplicate(true)
		for m in remote_units:
			if is_instance_valid(m):
				m.queue_free()
		remote_units.clear()
		# 这里原来只把数组清空、节点没释放 —— 队友每掉一次线就漏一批小队标识（越玩越卡/越吃内存）
		for sm in remote_squad_marks:
			if is_instance_valid(sm):
				sm.queue_free()
		remote_squad_marks.clear()
		remote = {"n": lan_ally_name if lan_ally_name != "" else "队友营地", "c": lan_ally_camp, "u": [], "s": lan_ally_structs}
		_lan_apply_remote()
		lan_status = "队友已离线：他的小队已下线，建筑与标识保留"
		_toast("队友离线：他的小队已下线，建筑与总部标识保留")
		_save_game(true)
	else:
		lan_status = "对方离开了房间"
		lan_started = false
		_lan_clear_remote()
	_lan_refresh_panel()

func _lan_on_joined() -> void:
	print("LAN_JOINED")
	_lan_relax_timeout()
	lan_status = "已连上房主，等房主发地图"
	net_hello.rpc_id(1, lan_name)
	_lan_refresh_panel()

func _lan_on_join_fail() -> void:
	print("LAN_JOIN_FAIL")
	lan_status = "连接失败：确认同一 Wi-Fi、IP 没填错、房主已开房"
	multiplayer.multiplayer_peer = null
	lan_role = 0
	_lan_refresh_panel()

func _lan_on_host_left() -> void:
	print("LAN_HOST_LEFT")
	_lan_host_gone()

func _lan_host_gone() -> void :
	if lan_role != 2:
		return
	_toast("房主已经退出 / 断线，进度已保存，回到联机界面")
	time_scale = 0.0
	_save_game()
	_lan_close()
	_lan_clear_remote()
	lan_status = "房主已经退出 / 断线，房间已关闭"
	if lan_panel == null:
		_lan_build_panel()
	lan_panel.visible = true
	_lan_refresh_panel()

# ---------------- RPC：握手 ----------------

@rpc("authority", "call_remote", "reliable")
func net_host_exit() -> void:
	if lan_role != 2:
		return
	_toast("房主退出了游戏，本局结束")
	time_scale = 0.0
	_save_game()
	_lan_close()
	_lan_clear_remote()
	_back_to_menu()

@rpc("authority", "call_remote", "reliable")
func net_save_sync(d: Dictionary) -> void:
	if lan_role != 2:
		return
	# 房主把自己的最新进度发过来：日夜/资源/总部血量/建筑归属与库存 + 队友镜像数据
	# 判断"这次是不是老队友重连"：房主那侧存着上次的队友营地 + 队友名字
	var al_in: Dictionary = d.get("ally", {})
	var al_c: Array = (al_in.get("c", []) as Array)
	var al_nm: String = str(al_in.get("nm", ""))
	var rejoin: bool = al_c.size() >= 2 and (absf(float(al_c[0])) > 0.5 or absf(float(al_c[1])) > 0.5)
	if rejoin and al_nm != "" and lan_name != "" and al_nm != lan_name:
		rejoin = false
	if d.has("day"):
		var nd: int = int(d.get("day", day))
		if nd > day:
			day = nd
			season = _season_of_day(day)
			_apply_season()
	if rejoin:
		# 重连：房主发的资源/总部血量是他自己的，不能盖掉队友自己的家底
		if d.has("ally"):
			var al0: Dictionary = d.get("ally", {})
			lan_ally_name = str(al0.get("nm", lan_ally_name))
			lan_ally_structs = (al0.get("s", []) as Array).duplicate(true)
			lan_ally_camp = (al0.get("c", []) as Array).duplicate(true)
		print("LAN_SAVE_SYNC_REJOIN day=", day)
		return
	# 注意：这里只同步"世界进度"（第几天/季节），不再把房主的资源、总部血量、建筑归属
	# 硬灌到队友身上 —— 那会让队友的家底和楼都变成房主的，属于逻辑串味。
	if d.has("ally"):
		var al: Dictionary = d.get("ally", {})
		lan_ally_name = str(al.get("nm", ""))
		lan_ally_structs = (al.get("s", []) as Array).duplicate(true)
		lan_ally_camp = (al.get("c", []) as Array).duplicate(true)
	print("LAN_SAVE_SYNC day=", day, " blds=", (d.get("blds", []) as Array).size())


@rpc("any_peer", "call_remote", "reliable")
func net_hello(nm: String) -> void:
	if lan_role != 1:
		return
	var rid: int = multiplayer.get_remote_sender_id()
	lan_peer_name = nm
	lan_ally_returning = lan_ally_offline
	lan_ally_offline = false
	lan_status = nm + " 已进房"
	print("LAN_HELLO ", rid, " ", nm)
	lan_ally_name = nm
	net_welcome.rpc_id(rid, lan_name, _lan_ip())
	if lan_host_map_ok and lan_src_path != "":
		# 地图已经准备好了（无论开局没开局）：直接后台推过去，不用再逼房主点按钮
		lan_client_map_ok = false
		lan_map_tries = 0
		var _m0: String = "房主已开局，正在把当前地图发给你" if lan_started else "房主地图已就绪，正在发给你"
		net_lobby.rpc_id(rid, {"host_ok": true, "client_ok": false, "msg": _m0})
		lan_status = "队友 " + nm + " 已进房，正在同步地图 …"
		_lan_refresh_panel()
		if lan_started:
			_toast("队友进来了，正在后台同步地图")
		_lan_push_map({"path": lan_src_path, "meta": lan_src_meta})
		return
	net_lobby.rpc_id(rid, {"host_ok": lan_host_map_ok, "client_ok": false, "msg": "已进房，等房主生成并发送地图"})
	lan_status = nm + " 已进房，点「生成地图并发送」"
	_lan_refresh_panel()

@rpc("any_peer", "call_remote", "unreliable")
func net_fog_delta(idxs: Array) -> void :
	if not _lan_is():
		return
	for iv in idxs:
		var i: int = int(iv)
		if i < 0 or i >= fog_known.size():
			continue
		if not bool(fog_known[i]):
			fog_known[i] = true
			if fog_n > 0:
				_fog_fill_cell(i % fog_n, i / fog_n)

@rpc("any_peer", "call_remote", "reliable")
func net_fog_share(data: PackedByteArray) -> void :
	if not _lan_is():
		return
	if fog_known.size() <= 0 or data.size() != fog_known.size():
		return
	for i in range(data.size()):
		if int(data[i]) == 1 and not bool(fog_known[i]):
			fog_known[i] = true
			# 联机同步过来的探索格也要落进雾贴图，否则只有格子标记、雾不散
			if fog_n > 0:
				_fog_fill_cell(i % fog_n, i / fog_n)


func _lan_send_fog() -> void :
	if fog_known.size() <= 0:
		return
	var pid: int = _lan_peer_id()
	if pid <= 0:
		return
	# 第一次交换整张图，之后只发这半秒里新探明的格子（本来是每 0.5 秒灌一整张位图）
	if lan_fog_last.size() != fog_known.size():
		var full := PackedByteArray()
		full.resize(fog_known.size())
		for i in range(fog_known.size()):
			full[i] = 1 if bool(fog_known[i]) else 0
		lan_fog_last = full
		net_fog_share.rpc_id(pid, full)
		return
	var changed: Array = []
	for i in range(fog_known.size()):
		if bool(fog_known[i]) and lan_fog_last[i] == 0:
			lan_fog_last[i] = 1
			changed.append(i)
			# 一次最多送 600 格，剩下的下一拍自动接着送：
			# 开局贴脸扫描时可能有几千格同时点亮，一个超大 RPC 在手机上容易把包撑爆
			if changed.size() >= 600:
				break
	if changed.is_empty():
		return
	net_fog_delta.rpc_id(pid, changed)


@rpc("authority", "call_remote", "reliable")
func net_welcome(hn: String, hip: String) -> void:
	lan_status = "已进房：" + hn + "（" + hip + "）"
	print("LAN_WELCOME ", hn)
	_lan_refresh_panel()

# ---------------- 地图下发 ----------------

func _lan_push_map(desc: Dictionary) -> void :
	var src: String = str(desc.get("path", ""))
	if src == "" or not FileAccess.file_exists(src):
		_toast("本机没有可用地图文件")
		return
	var rid := _lan_peer_id()
	if rid <= 0:
		_toast("对方不在房间里")
		return
	var raw := FileAccess.get_file_as_bytes(src)
	var zp := "user://lan_map.zst"
	var zw := FileAccess.open_compressed(zp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if zw == null:
		_toast("地图压缩失败")
		return
	zw.store_buffer(raw)
	zw.close()
	var zraw := FileAccess.get_file_as_bytes(zp)
	lan_map_payload = zraw
	var total := zraw.size()
	var n := int(ceil(float(total) / float(LAN_CHUNK)))
	lan_send_total = n
	lan_send_i = 0
	net_map_begin.rpc_id(rid, n, total, desc)
	print("LAN_PUSH bytes=", total, " chunks=", n)
	lan_status = "发送地图 0%%（0/%d）" % n
	_lan_refresh_panel()
	for i in range(n):
		var a: int = i * LAN_CHUNK
		var b: int = mini(total, a + LAN_CHUNK)
		net_map_chunk.rpc_id(rid, i, zraw.slice(a, b))
		lan_send_i = i + 1
		if i % 2 == 1 or i == n - 1:
			lan_status = "发送地图 %d%%（%d/%d）" % [int(100.0 * float(lan_send_i) / float(n)), lan_send_i, n]
			_lan_refresh_panel()
		# 每块之间让主循环喘一口：手机上一口气灌十几包会把 ENet 发送队列灌爆，
		# 表现就是对方只收到第一块、之后再也没有下文
		await get_tree().process_frame
		await get_tree().process_frame
	net_map_end.rpc_id(rid)
	print("LAN_PUSH_DONE ", n)

@rpc("authority", "call_remote", "reliable")
func net_map_begin(n: int, total: int, desc: Dictionary) -> void:
	lan_map_total = n
	lan_map_got = 0
	lan_map_chunks = {}
	lan_map_desc = desc
	lan_map_done = false
	lan_map_tries = 0
	lan_status = "接收地图 0%%（0/%d）" % n
	print("LAN_MAP_BEGIN ", n, " ", total)
	_lan_refresh_panel()

@rpc("authority", "call_remote", "reliable")
func net_map_chunk(i: int, piece: PackedByteArray) -> void:
	if lan_map_chunks.has(i):
		return
	lan_map_chunks[i] = piece
	lan_map_got = lan_map_chunks.size()
	var pct := int(100.0 * float(lan_map_got) / float(maxi(1, lan_map_total)))
	lan_status = "接收地图 %d%%（%d/%d）" % [pct, lan_map_got, lan_map_total]
	if lan_map_got >= lan_map_total:
		print("LAN_MAP_CHUNKS_DONE")
	_lan_refresh_panel()

@rpc("authority", "call_remote", "reliable")
func net_map_end() -> void:
	lan_map_tries = 0
	_lan_try_assemble()

func _lan_try_assemble() -> void :
	if lan_map_done:
		return
	if lan_map_total <= 0:
		return
	if lan_map_chunks.size() < lan_map_total:
		var miss: Array = []
		for i in range(lan_map_total):
			if not lan_map_chunks.has(i):
				miss.append(i)
		lan_map_tries += 1
		if lan_map_tries <= 5 and miss.size() > 0:
			lan_status = "地图缺 %d 块，正在补齐（第 %d 次）" % [miss.size(), lan_map_tries]
			_lan_refresh_panel()
			for i in miss:
				net_resend_req.rpc_id(1, int(i))
			await get_tree().create_timer(1.6).timeout
			_lan_try_assemble()
		else:
			lan_status = "地图接收失败，请让房主重新发送"
			_lan_refresh_panel()
		return
	lan_map_done = true
	var allb := PackedByteArray()
	for i in range(lan_map_total):
		allb.append_array(lan_map_chunks[i])
	var zw := FileAccess.open("user://lan_map.zst", FileAccess.WRITE)
	zw.store_buffer(allb)
	zw.close()
	var zr := FileAccess.open_compressed("user://lan_map.zst", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if zr == null:
		lan_status = "地图解压失败"
		_lan_refresh_panel()
		return
	var plain := zr.get_buffer(zr.get_length())
	zr.close()
	var dw := FileAccess.open("user://lan_map.json", FileAccess.WRITE)
	dw.store_buffer(plain)
	dw.close()
	var meta: Dictionary = lan_map_desc.get("meta", {})
	var mw := FileAccess.open("user://lan_map.json.meta", FileAccess.WRITE)
	if mw != null:
		mw.store_string(JSON.stringify(meta))
		mw.close()
	lan_map_chunks = {}
	lan_status = "地图接收完毕，正在生成城市 …"
	_lan_refresh_panel()
	print("LAN_MAP_END bytes=", plain.size())
	await _lan_gen_remote_map("user://lan_map.json")

@rpc("any_peer", "call_remote", "reliable")
func net_resend_req(idx: int) -> void:
	if lan_role != 1:
		return
	if lan_map_payload.size() <= 0:
		return
	var a: int = idx * LAN_CHUNK
	if a >= lan_map_payload.size():
		return
	var b: int = mini(lan_map_payload.size(), a + LAN_CHUNK)
	var rid: int = multiplayer.get_remote_sender_id()
	net_map_chunk.rpc_id(rid, idx, lan_map_payload.slice(a, b))
	print("LAN_RESEND ", idx)

func _lan_gen_remote_map(path: String) -> void:
	var mm := _read_map_meta(path)
	if not mm.is_empty():
		map_lat = float(mm["lat"])
		map_lon = float(mm["lon"])
		map_size_m = float(mm["size"])
	current_map_json = path
	current_city_file = path
	if active_save_path == "":
		active_world_id = _next_world_id()
		active_save_path = _world_file(active_world_id)
		if map_name == "":
			map_name = "联机·" + lan_name
	await _gen_city_osm(path)
	lan_client_ready = true
	lan_client_map_ok = true
	net_client_ready.rpc_id(1)
	print("LAN_CLIENT_READY")
	lan_status = "本机地图已就绪"
	_lan_refresh_panel()

@rpc("any_peer", "call_remote", "reliable")
func net_client_ready() -> void:
	lan_client_ready = true
	lan_client_map_ok = true
	if lan_role == 1:
		# 客户端地图就绪：把房主当前最新进度同步过去（上次存档的改动直接生效）
		var rid2: int = multiplayer.get_remote_sender_id()
		var rl_ret: bool = lan_ally_returning or lan_ally_offline
		net_save_sync.rpc_id(rid2, {
			"day": day, 
			"ally": {"nm": lan_ally_name if rl_ret else "", "off": rl_ret, 
				"s": lan_ally_structs if rl_ret else [], "c": lan_ally_camp if rl_ret else []}, 
		})
		lan_ally_returning = false
	if lan_role == 1 and lan_started:
		# 队友是中途进房：地图已在他那边生成完，直接让他进游戏并告诉他房主营地位置
		net_start.rpc_id(multiplayer.get_remote_sender_id())
		if camp_pos != Vector3.ZERO:
			net_hq.rpc_id(multiplayer.get_remote_sender_id(), camp_pos.x, camp_pos.z, lan_name)
		lan_status = "队友已同步完成，正在进入游戏"
		print("LAN_MID_JOIN_START")
	elif lan_host_map_ok:
		lan_status = "双方都已就绪，可以开始游戏"
	else:
		lan_status = "对方地图已就绪（房主还在生成）"
	print("LAN_REMOTE_READY")
	_lan_refresh_panel()

@rpc("authority", "call_remote", "reliable")
func net_lobby(st: Dictionary) -> void:
	if lan_role != 2:
		return
	lan_host_map_ok = bool(st.get("host_ok", lan_host_map_ok))
	lan_client_map_ok = bool(st.get("client_ok", lan_client_map_ok))
	var msg: String = str(st.get("msg", ""))
	if msg != "":
		lan_status = msg
	_lan_refresh_panel()

# ---------------- 开局 ----------------

func _peek_save_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var pf := FileAccess.open(path, FileAccess.READ)
	if pf == null:
		return {}
	var txt := pf.get_as_text()
	pf.close()
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return d


func _lan_begin_as_host() -> void :
	if lan_role != 1:
		_toast("先创建房间")
		return
	var solo_host: bool = _lan_peer_id() <= 0
	if lan_started:
		return
	if lan_pick_for_host:
		_toast("先把新地图选好")
		return
	var src: String = lan_src_path
	if src == "" or not FileAccess.file_exists(src):
		src = _default_map_cache()
		if src == "" or not FileAccess.file_exists(src):
			src = "res://maps/basel.json"
		var mm0 := _read_map_meta(src)
		lan_src_meta = mm0 if not mm0.is_empty() else {"lat": 0.0, "lon": 0.0, "size": 1400.0}
		lan_src_path = src
		lan_src_label = "上次地图"
		lan_from_save = false
		lan_world_ready = false
	if not FileAccess.file_exists(src):
		_toast("地图文件不见了，重新选一次地图")
		return
	var rid := _lan_peer_id()
	lan_client_map_ok = false
	lan_map_tries = 0
	if not solo_host:
		net_lobby.rpc_id(rid, {"host_ok": false, "client_ok": false, "msg": "房主正在准备地图，请稍候"})
	if not lan_world_ready:
		lan_status = "生成地图中 …"
		_lan_refresh_panel()
		if active_world_id == "":
			active_world_id = _next_world_id()
			active_save_path = _world_file(active_world_id)
		map_lat = float(lan_src_meta.get("lat", map_lat))
		map_lon = float(lan_src_meta.get("lon", map_lon))
		map_size_m = float(lan_src_meta.get("size", map_size_m))
		map_seed = 0
		if map_name == "":
			map_name = "联机·" + lan_name
		current_map_json = src
		current_city_file = src
		_purge_world()
		await _gen_city_osm(src)
		if buildings.is_empty():
			lan_status = "地图生成失败，重新选一次地图"
			_lan_refresh_panel()
			if not solo_host:
				net_lobby.rpc_id(rid, {"host_ok": false, "client_ok": false, "msg": "房主地图生成失败，请等他重选地图"})
			return
		lan_world_ready = true
		# 联机存档独立：同一张地图时，房主开房即可直接读回上次联机进度
		if FileAccess.file_exists("user://lan_save.json"):
			active_save_path = "user://lan_save.json"
			var prev := _peek_save_json("user://lan_save.json")
			if not prev.is_empty() and str(prev.get("mjson", "")) == src:
				if _load_game():
					lan_from_save = true
					lan_src_label = "联机存档 · 第 %d 天" % day
					_toast("已载入联机存档（第 %d 天）" % day)
	lan_host_map_ok = true
	if solo_host:
		# 还没队友：地图自己先备好，等队友进房时再后台补发
		lan_status = "地图已就绪（暂无队友，可以直接进游戏）"
		_lan_refresh_panel()
		print("LAN_MAP_READY_SOLO")
		return
	net_lobby.rpc_id(rid, {"host_ok": true, "client_ok": lan_client_map_ok, "msg": "房主地图已就绪，正在发送"})
	lan_status = "发送地图 …"
	_lan_refresh_panel()
	await _lan_push_map({"path": src, "meta": lan_src_meta})
	if lan_started:
		return
	if lan_client_map_ok:
		lan_status = "双方都已就绪，可以开始游戏"
	else:
		lan_status = "地图已发送，等对方生成完成"
	_lan_refresh_panel()
	print("LAN_PUSH_ALL_DONE host_ok=", lan_host_map_ok, " client_ok=", lan_client_map_ok)

func _lan_ui_start() -> void :
	if lan_role != 1:
		_toast("只有房主能开始游戏")
		return
	if _lan_peer_id() <= 0:
		# 房主可以先自己进游戏，队友稍后进房时再后台发地图 + 同步当前进度
		if not lan_host_map_ok:
			_toast("先点「发送地图」把地图准备好")
			return
		if lan_started:
			return
		lan_started = true
		lan_save_ms = 0
		lan_last_snap_ms = Time.get_ticks_msec()
		print("LAN_START_SOLO_HOST")
		if lan_from_save and camp_pos != Vector3.ZERO:
			_lan_start_no_pick()
			_toast("联机开始（单人先玩）· 第 %d 天，队友进房后自动同步" % day)
		else:
			_lan_hide_panel_and_pick()
			_toast("联机开始（单人先玩），队友进房后自动同步地图与进度")
		return
	if not lan_host_map_ok:
		_toast("先点「发送地图」")
		return
	if not lan_client_map_ok:
		_toast("对方还没就绪，等对方生成完地图")
		return
	lan_started = true
	lan_last_snap_ms = Time.get_ticks_msec()
	_lan_relax_timeout(false)
	var rid := _lan_peer_id()
	net_start.rpc_id(rid)
	print("LAN_START_SENT save=", lan_from_save)
	if lan_from_save and camp_pos != Vector3.ZERO:
		# 房主带着存档开局：自己的营地/建筑都在，不用再选总部，只把营地坐标告诉对方
		_lan_start_no_pick()
		net_hq.rpc_id(rid, camp_pos.x, camp_pos.z, lan_name)
		_save_game()
		_toast("联机开始 · 第 %d 天，对方正在选总部" % day)
	else:
		_lan_hide_panel_and_pick()

func _lan_try_restore_own_base() -> bool:
	# 队友中途退出又进来：直接用房主记着的"他的营地坐标 + 他的设施"把基地摆回来，
	# 不再让他重新选总部（之前这个坑很致命）。
	if lan_role != 2:
		return false
	if camp_pos != Vector3.ZERO and hq_bld != null:
		return true
	var cp: Array = lan_ally_camp
	if cp.size() < 2:
		return false
	var cx: float = float(cp[0])
	var cz: float = float(cp[1])
	if absf(cx) < 0.5 and absf(cz) < 0.5:
		return false
	camp_pos = Vector3(cx, 0.0, cz)
	var hb: Dictionary = {}
	var bd0: float = 16.0
	for bb in buildings:
		var dd: float = Vector2(float(bb["pos"].x) - cx, float(bb["pos"].z) - cz).length()
		if dd < bd0:
			bd0 = dd
			hb = bb
	if not hb.is_empty():
		hq_bld = hb
		hb["role"] = "hq"
		hb["stock"] = maxf(float(hb.get("stock", 0.0)), 140.0)
		hb["stock_max"] = maxf(float(hb.get("stock_max", 0.0)), 180.0)
		_mark_role(hb)
	if nav_bits.size() == nav_n * nav_n:
		_nav_unblock_circle(camp_pos, 4.5)
	_apply_hq()
	for rec in lan_ally_structs:
		var ra: Array = rec as Array
		if ra.size() < 4:
			continue
		var kk := str(ra[3])
		if kk == "" or kk == "tower_ruin":
			continue
		var sn: int = structures.size()
		var tn: int = towers.size()
		_make_structure(kk, float(ra[0]), float(ra[1]), float(ra[2]))
		if kk == "tower":
			if towers.size() > tn:
				var tw0: Dictionary = towers[towers.size() - 1]
				tw0["built"] = 1.0
				tw0["crew"] = maxi(1, int(tw0.get("crew", 0)))
		elif structures.size() > sn:
			var st0: Dictionary = structures[structures.size() - 1]
			st0["built"] = 1.0
			st0["bt"] = 0.01
	lan_ally_offline = false
	_fog_bootstrap()
	if survivors.is_empty():
		_spawn_initial_survivors()
	phase = "day"
	_set_phase("day")
	_apply_daylight()
	time_scale = 1.0
	_pick_hud(true)
	_apply_quality()
	lan_ally_restored = true
	_save_game()
	print("LAN_CLIENT_BASE_RESTORED camp=", camp_pos, " structs=", lan_ally_structs.size())
	return true


func _lan_hide_panel_and_pick() -> void :
	lan_status = ""
	lan_save_ms = 0
	lan_last_snap_ms = Time.get_ticks_msec()
	if lan_panel != null and is_instance_valid(lan_panel):
		lan_panel.visible = false
	_show_menu_off()
	if settings_panel != null and is_instance_valid(settings_panel):
		settings_panel.visible = false
	if world_panel != null and is_instance_valid(world_panel):
		world_panel.visible = false
	if pause_panel != null and is_instance_valid(pause_panel):
		pause_panel.visible = false
	if pick_panel != null and is_instance_valid(pick_panel):
		pick_panel.visible = false
	_lan_lift_hud()
	_begin_pick()

func _lan_lift_hud() -> void :
	var tb: Node = ui_root.get_node_or_null("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = true
	_hud_restore_all()
	_pick_hud(false)

func _lan_start_no_pick() -> void:
	lan_save_ms = 0
	lan_last_snap_ms = Time.get_ticks_msec()
	if lan_panel != null and is_instance_valid(lan_panel):
		lan_panel.visible = false
	_show_menu_off()
	if settings_panel != null and is_instance_valid(settings_panel):
		settings_panel.visible = false
	time_scale = 1.0
	_hud_restore_all()
	_pick_hud(true)
	var tb: Node = ui_root.get_node_or_null("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = true

@rpc("authority", "call_remote", "reliable")
func net_start() -> void:
	print("LAN_START_RECV")
	lan_started = true
	lan_last_snap_ms = Time.get_ticks_msec()
	_lan_relax_timeout(false)
	if _lan_try_restore_own_base():
		_lan_start_no_pick()
		_toast("欢迎回来：总部和你的设施已恢复，不用再选总部")
		if _lan_peer_id() > 0:
			net_hq.rpc_id(1, camp_pos.x, camp_pos.z, lan_name)
		return
	_lan_hide_panel_and_pick()
	if OS.has_environment("LANCLIENT"):
		await get_tree().create_timer(1.0).timeout
		if OS.has_environment("LANTEST_HQI"):
			_lan_test_pick_hq(int(OS.get_environment("LANTEST_HQI")))
		else:
			var cc := _pick_candidates()
			if cc.size() > 0:
				_choose_hq(cc[0])
		print("LANCLIENT hq=", camp_pos)
		if OS.has_environment("LANTEST"):
			await _lan_test_build_and_scav()
		if OS.has_environment("LANZTEST"):
			await _lan_zt_test()

# ---------------- 营地位置广播 ----------------

@rpc("any_peer", "call_remote", "reliable")
func net_hq(x: float, z: float, nm: String) -> void:
	# 队友重连会把原来的营地坐标再发一遍，这时距离当然是 0，不能弹"离得太近"
	var same_as_before: bool = false
	if remote.has("camp_pos"):
		var oldc: Variant = remote.get("camp_pos", null)
		if oldc != null:
			var oc: Vector2 = oldc
			same_as_before = Vector2(x, z).distance_to(oc) < 3.0
	if camp_pos != Vector3.ZERO and not same_as_before and Vector2(x, z).distance_to(Vector2(camp_pos.x, camp_pos.z)) < 20.0:
		_toast("两个营地离得太近了，建议重新选点")
	remote["n"] = nm
	remote["camp_pos"] = Vector2(x, z)
	print("LAN_HQ_RECV ", x, ",", z)
	_lan_build_camp_mark()

# ---------------- 快照同步（只读镜像） ----------------

var remote_camp_key := ""
var remote_struct_key: Array = []

func _lan_linked() -> bool:
	if not _lan_is():
		return false
	var pp: MultiplayerPeer = multiplayer.multiplayer_peer
	if pp == null:
		return false
	return pp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _lan_peer_rtt(id: int) -> int:
	if id <= 0:
		return -1
	if not multiplayer.get_peers().has(id):
		return -1
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return -1
	var pkt: ENetPacketPeer = enet.get_peer(id)
	if pkt == null:
		return -1
	var v: float = float(pkt.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	return int(v)


func _lan_hud_tick() -> void:
	# 联机时屏幕右上角小字：两人名字 + 延迟；在线绿字、离线白字
	if lan_hud_me == null:
		lan_hud_me = Label.new()
		lan_hud_me.add_theme_font_size_override("font_size", 13)
		lan_hud_me.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		lan_hud_me.add_theme_constant_override("shadow_offset_x", 1)
		lan_hud_me.add_theme_constant_override("shadow_offset_y", 1)
		lan_hud_me.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lan_hud_me.anchor_left = 1.0
		lan_hud_me.anchor_right = 1.0
		lan_hud_me.offset_left = -300.0
		lan_hud_me.offset_right = -96.0
		lan_hud_me.offset_top = 86.0
		lan_hud_me.offset_bottom = 104.0
		lan_hud_me.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lan_hud_me)
		lan_hud_ally = Label.new()
		lan_hud_ally.add_theme_font_size_override("font_size", 13)
		lan_hud_ally.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		lan_hud_ally.add_theme_constant_override("shadow_offset_x", 1)
		lan_hud_ally.add_theme_constant_override("shadow_offset_y", 1)
		lan_hud_ally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lan_hud_ally.anchor_left = 1.0
		lan_hud_ally.anchor_right = 1.0
		lan_hud_ally.offset_left = -300.0
		lan_hud_ally.offset_right = -96.0
		lan_hud_ally.offset_top = 104.0
		lan_hud_ally.offset_bottom = 122.0
		lan_hud_ally.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lan_hud_ally)
	var show: bool = lan_started
	if lan_hud_me != null:
		lan_hud_me.visible = show
	var nowh: int = Time.get_ticks_msec()
	if nowh - lan_hud_ms < 400:
		return
	lan_hud_ms = nowh
	if lan_hud_ally != null:
		lan_hud_ally.visible = show
	if not show:
		return
	var pid: int = _lan_peer_id()
	var me_name: String = lan_name
	if me_name == "":
		me_name = "我"
	lan_hud_me.text = "%s（%s）  本机" % [me_name, "房主" if lan_role == 1 else "队友"]
	lan_hud_me.add_theme_color_override("font_color", Color(0.55, 0.98, 0.62))
	var an: String = lan_peer_name if lan_peer_name != "" else lan_ally_name
	if an == "":
		an = "队友"
	var never_joined: bool = (pid <= 0 and lan_peer_name == "" and lan_ally_name == "" and not lan_ally_offline)
	if never_joined:
		lan_hud_ally.text = "等待队友进房 …"
		lan_hud_ally.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
		return
	if pid > 0 and not lan_ally_offline:
		var r: int = _lan_peer_rtt(pid)
		lan_hud_ally.text = "%s  %s" % [an, ("%dms" % r) if r >= 0 else "在线"]
		lan_hud_ally.add_theme_color_override("font_color", Color(0.55, 0.98, 0.62))
	else:
		lan_hud_ally.text = "%s  离线" % an
		lan_hud_ally.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))


func _lan_send_snap() -> void:
	if not _lan_linked():
		return
	if camp_pos == Vector3.ZERO:
		return
	var us: Array = []
	for u in survivors:
		if not is_instance_valid(u):
			continue
		us.append([u.position.x, u.position.z, u.rotation.y, float(u.get_meta("squad", -1)), int(u.get_meta("uid", -1)), str(u.get_meta("state", "idle")), float(u.get_meta("hp", UNIT_HP))])
	var ss: Array = []
	for st in structures:
		var nd: Variant = st.get("node", null)
		if nd == null or not is_instance_valid(nd):
			continue
		ss.append([nd.position.x, nd.position.z, nd.rotation.y, str(st.get("type", ""))])
	for tw in towers:
		var tn: Variant = tw.get("node", null)
		if tn == null or not is_instance_valid(tn):
			continue
		ss.append([tn.position.x, tn.position.z, tn.rotation.y, "tower"])
	var snap := {
		"n": lan_name,
		"c": [camp_pos.x, camp_pos.z, camp_hp],
		"u": us,
		"s": ss,
		"d": day,
		"pp": survivors.size(),
		"f": food,
		"sv": _lan_stock_out.duplicate(),
	}
	_lan_stock_out.clear()
	var pids: int = _lan_peer_id()
	if pids <= 0:
		return
	if lan_role == 1 and pids <= 1:
		return
	net_snap.rpc_id(pids, snap)

var remote_snap_n := 0
var remote_from := 0

@rpc("any_peer", "call_remote", "unreliable")
func net_snap(snap: Dictionary) -> void:
	remote.merge(snap, true)
	lan_last_snap_ms = Time.get_ticks_msec()
	remote_from = lan_role
	_lan_apply_stock(snap.get("sv", {}))
	remote_snap_n += 1
	if remote_snap_n % 40 == 1:
		print("LAN_SNAP recv n=", remote_snap_n, " units=", (snap.get("u", []) as Array).size(), " structs=", (snap.get("s", []) as Array).size())
	_lan_apply_remote()

func _lm_open_spot() -> Vector2:
	var best := Vector2(0.0, -40.0)
	var bestc := -1.0
	for r in range(14, 156, 5):
		for ai in range(0, 360, 12):
			var a: float = deg_to_rad(float(ai))
			var p := Vector2(cos(a) * float(r), sin(a) * float(r))
			if _in_river(Vector3(p.x, 0.0, p.y)):
				continue
			if absf(_river_cx(p.y) - p.x) < _river_w(p.y) * 0.5 + 5.0:
				continue
			var c := 999.0
			for b in buildings:
				var bp: Vector2 = Vector2(float(b["pos"].x), float(b["pos"].z))
				var d: float = bp.distance_to(p) - float(b["rad"])
				if d < c:
					c = d
					if c < 9.0:
						break
			if c > bestc:
				bestc = c
				best = p
				if c > 42.0:
					return p
	return best

func _lan_drop_remote_all() -> void:
	for m in remote_units:
		if is_instance_valid(m):
			m.queue_free()
	remote_units.clear()
	for m2 in remote_structs:
		if is_instance_valid(m2):
			m2.queue_free()
	remote_structs.clear()
	remote_struct_key.clear()
	for m3 in remote_squad_marks:
		if is_instance_valid(m3):
			m3.queue_free()
	remote_squad_marks.clear()
	if remote_camp_mark != null and is_instance_valid(remote_camp_mark):
		remote_camp_mark.queue_free()
	remote_camp_mark = null
	remote_camp_key = ""

func _lan_apply_remote() -> void:
	# 世界重建 / 换地图会把镜像节点一起清掉，这里每次都自检重建，否则会"什么都看不到"
	if world_root == null or not is_instance_valid(world_root):
		return
	if not is_inside_tree():
		return
	var root_ok: bool = remote_root != null and is_instance_valid(remote_root) and remote_root.get_parent() == world_root
	if not root_ok:
		_lan_drop_remote_all()
		remote_root = Node3D.new()
		remote_root.name = "RemotePlayer"
		world_root.add_child(remote_root)
	var us: Array = remote.get("u", [])
	var bad_u := false
	for m in remote_units:
		if not is_instance_valid(m) or m.get_parent() != remote_root:
			bad_u = true
			break
	if bad_u:
		for m4 in remote_units:
			if is_instance_valid(m4):
				m4.queue_free()
		remote_units.clear()
	while remote_units.size() < us.size():
		remote_units.append(_lan_make_unit_mirror())
	while remote_units.size() > us.size():
		var extra: Node3D = remote_units.pop_back()
		if is_instance_valid(extra):
			extra.queue_free()
	for i in range(us.size()):
		var d: Array = us[i]
		var n: Node3D = remote_units[i]
		if not is_instance_valid(n):
			continue
		n.position = Vector3(float(d[0]), 0, float(d[1]))
		n.rotation.y = float(d[2])
		if d.size() > 4:
			n.set_meta("ruid", int(d[4]))
	var ss: Array = remote.get("s", [])
	# 对方设施镜像最多 600 个（再多也不会有人真建那么多），防止异常快照把所有节点全建出来
	var ss_cap: int = 600
	if ss.size() > ss_cap:
		ss = ss.slice(0, ss_cap)
	var bad_s := false
	for m5 in remote_structs:
		if not is_instance_valid(m5) or m5.get_parent() != remote_root:
			bad_s = true
			break
	if bad_s:
		for m6 in remote_structs:
			if is_instance_valid(m6):
				m6.queue_free()
		remote_structs.clear()
		remote_struct_key.clear()
	while remote_structs.size() < ss.size():
		remote_structs.append(_lan_make_struct_mirror())
	while remote_structs.size() > ss.size():
		var ex: Node3D = remote_structs.pop_back()
		if is_instance_valid(ex):
			ex.queue_free()
	for i in range(ss.size()):
		var d2: Array = ss[i]
		var n2: Node3D = remote_structs[i]
		if not is_instance_valid(n2):
			continue
		n2.position = Vector3(float(d2[0]), 0, float(d2[1]))
		n2.rotation.y = float(d2[2])
		_lan_reshape_struct(n2, str(d2[3]), i)
	# 对方小队：按小队聚合成方块标识（同款卡片，一半大小，灰色）
	var groups := {}
	for d3 in us:
		var sid: int = int(d3[3]) if d3.size() > 3 else -1
		if not groups.has(sid):
			groups[sid] = {"n": 0, "x": 0.0, "z": 0.0}
		var g: Dictionary = groups[sid]
		g["n"] = int(g["n"]) + 1
		g["x"] = float(g["x"]) + float(d3[0])
		g["z"] = float(g["z"]) + float(d3[1])
	var gkeys: Array = groups.keys()
	gkeys.sort()
	while remote_squad_marks.size() < gkeys.size():
		remote_squad_marks.append(_lan_make_squad_mark())
	while remote_squad_marks.size() > gkeys.size():
		var em: Node3D = remote_squad_marks.pop_back()
		if is_instance_valid(em):
			em.queue_free()
	for gi in range(gkeys.size()):
		var mk: Node3D = remote_squad_marks[gi]
		if not is_instance_valid(mk):
			continue
		var g2: Dictionary = groups[gkeys[gi]]
		var cnt: float = maxf(1.0, float(g2["n"]))
		var tx: float = float(g2["x"]) / cnt
		var tz: float = float(g2["z"]) / cnt
		mk.set_meta("tg", Vector2(tx, tz))
		if mk.position.x == 0.0 and mk.position.z == 0.0:
			mk.position = Vector3(tx, 2.2, tz)
		var ltr: Label3D = mk.get_node_or_null("Letter") as Label3D
		if ltr != null:
			var sid2: int = int(gkeys[gi])
			ltr.text = "对方" if sid2 < 0 else str(SQUAD_LETTERS[clampi(sid2, 0, SQUAD_LETTERS.size() - 1)])
	var cp: Array = remote.get("c", [])
	if cp.size() >= 2:
		var kk := "%.1f|%.1f|%s" % [float(cp[0]), float(cp[1]), str(remote.get("n", ""))]
		var mark_ok: bool = remote_camp_mark != null and is_instance_valid(remote_camp_mark) and remote_camp_mark.get_parent() == remote_root
		if kk != remote_camp_key or not mark_ok:
			remote_camp_key = kk
			remote["camp_pos"] = Vector2(float(cp[0]), float(cp[1]))
			_lan_build_camp_mark()
		if remote_camp_lbl != null and is_instance_valid(remote_camp_lbl):
			var chp: float = float(cp[2]) if cp.size() >= 3 else 100.0
			remote_camp_lbl.text = "%s  %d%%" % [str(remote.get("n", "对方营地")), int(clampf(chp, 0.0, 100.0))]
	if OS.has_environment("LANMIRROR"):
		var ltx := ""
		for mk2 in remote_squad_marks:
			if is_instance_valid(mk2):
				var l2: Label3D = mk2.get_node_or_null("Letter") as Label3D
				ltx += "[" + ("null" if l2 == null else l2.text) + "]"
		print("LANMIRROR units=%d structs=%d squads=%d letters=%s rootvis=%s" % [remote_units.size(), remote_structs.size(), remote_squad_marks.size(), ltx, str(remote_root.visible)])

func _lan_remote_icon_tick(delta: float) -> void:
	if remote_root == null or not is_instance_valid(remote_root):
		return
	var zd: float = clampf(cam_dist / 34.0, 1.0, 12.0)
	# 本地方块卡实际可见尺寸是选中框 0.030（未选中 0.0218），
	# 对方要"看着是自己的一半"，取 0.68 才能对上选中框的 1/2
	var f: float = zd * 0.68
	var lift: float = clampf((cam_dist - 70.0) * 0.14, 0.0, 140.0)
	for mk in remote_squad_marks:
		if not is_instance_valid(mk):
			continue
		mk.scale = Vector3.ONE * f
		var tg: Vector2 = mk.get_meta("tg", Vector2(mk.position.x, mk.position.z))
		var want := Vector3(tg.x, 2.2 + lift, tg.y)
		mk.position = mk.position.lerp(want, minf(1.0, delta * 7.0))
		var ltr: Label3D = mk.get_node_or_null("Letter") as Label3D
		if ltr != null:
			ltr.position.y = 2.6
	for st in remote_structs:
		if not is_instance_valid(st):
			continue
		var mk2: Node3D = st.get_node_or_null("Mark") as Node3D
		if mk2 != null:
			mk2.scale = Vector3.ONE * f
			mk2.position.y = _lan_mark_h(str(st.get_meta("k", ""))) + lift * 0.6
	if remote_camp_mark != null and is_instance_valid(remote_camp_mark):
		var cc: Node3D = remote_camp_mark.get_node_or_null("CampCard") as Node3D
		if cc != null:
			cc.scale = Vector3.ONE * f
			cc.position.y = 3.4 + lift * 0.6

func _lan_state_col(st_str: String, hp_v: float) -> Color:
	if hp_v <= 12.0:
		return Color(0.82, 0.22, 0.20)
	if st_str == "work" or st_str == "loot":
		return Color(0.86, 0.70, 0.24)
	if st_str == "haulback" or st_str == "haulreturn":
		return Color(0.30, 0.80, 0.74)
	if st_str == "guard":
		return Color(0.95, 0.55, 0.22)
	if st_str == "convoy":
		return Color(0.40, 0.66, 0.90)
	return Color(0.34, 0.52, 0.78)


func _lan_col_mat(c: Color) -> StandardMaterial3D:
	var k: String = "%.2f_%.2f_%.2f" % [c.r, c.g, c.b]
	if _lan_col_mats.has(k):
		return _lan_col_mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = c * 0.18
	_lan_col_mats[k] = m
	return m


func _lan_remote_mat() -> StandardMaterial3D:
	if remote_mat != null:
		return remote_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.50, 0.51, 0.535)
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = Color(0.028, 0.029, 0.032)
	remote_mat = m
	return m

func _lan_make_unit_mirror() -> Node3D:
	# 只当位置锚点用（对方的方块标识统一由 _lan_make_squad_mark 画）
	var n := Node3D.new()
	remote_root.add_child(n)
	return n

func _lan_gray_mark_tex() -> ImageTexture:
	if remote_mark_tex != null:
		return remote_mark_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := 58.0
	var corner_r := 17.0
	var thick := 4.0
	var bg := Color(0.06, 0.065, 0.07, 0.95)
	var tint := Color(0.42, 0.43, 0.45, 0.50)
	var border := Color(0.80, 0.81, 0.84, 1.0)
	for y in range(128):
		for x in range(128):
			var p := Vector2(float(x) - 63.5, float(y) - 63.5)
			var q := Vector2(absf(p.x) - (half - corner_r), absf(p.y) - (half - corner_r))
			var d: float = minf(maxf(q.x, q.y), 0.0) + Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() - corner_r
			if d <= 0.0 and d > -thick:
				img.set_pixel(x, y, border)
			elif d <= -thick:
				if d > -(thick + 7.0):
					img.set_pixel(x, y, tint)
				else:
					img.set_pixel(x, y, bg)
			elif d < 4.0:
				img.set_pixel(x, y, Color(0.80, 0.81, 0.84, clampf(1.0 - d / 4.0, 0.0, 1.0) * 0.30))
	var person := Color(0.95, 0.96, 0.98, 1.0)
	_disc_paint(img, Vector2(64, 26), 11.6, person)
	_seg_paint(img, Vector2(61.5, 37), Vector2(59, 69), 7.2, person)
	_seg_paint(img, Vector2(59, 43), Vector2(40, 54), 4.4, person)
	_seg_paint(img, Vector2(61.5, 43), Vector2(82, 36), 4.4, person)
	_seg_paint(img, Vector2(59, 68), Vector2(39, 103), 5.6, person)
	_seg_paint(img, Vector2(60.5, 68), Vector2(84, 100), 5.6, person)
	remote_mark_tex = ImageTexture.create_from_image(img)
	return remote_mark_tex

func _lan_make_squad_mark() -> Node3D:
	var root := Node3D.new()
	remote_root.add_child(root)
	var card := Sprite3D.new()
	card.name = "Card"
	card.texture = _lan_gray_mark_tex()
	card.pixel_size = 0.0218
	card.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	card.no_depth_test = true
	card.render_priority = 10
	root.add_child(card)
	var lb := Label3D.new()
	lb.name = "Letter"
	lb.font = load("res://fonts/cjk.otf")
	lb.font_size = 44
	lb.pixel_size = 0.0122
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.render_priority = 11
	lb.outline_size = 7
	lb.outline_modulate = Color(0.04, 0.04, 0.05)
	lb.modulate = Color(0.88, 0.89, 0.92)
	lb.position = Vector3(0, 2.6, 0)
	root.add_child(lb)
	return root

func _lan_make_struct_mirror() -> Node3D:
	var n := Node3D.new()
	remote_root.add_child(n)
	return n

func _lan_mark_h(kind: String) -> float:
	if kind == "tower":
		return 6.1
	if kind == "gate":
		return 3.9
	if kind == "wall":
		return 3.1
	var sz0: Vector3 = GHOST_SIZES.get(kind, Vector3(2.0, 2.0, 2.0))
	return sz0.y + 1.1

func _lan_reshape_struct(n: Node3D, kind: String, idx: int) -> void:
	if idx < remote_struct_key.size() and str(remote_struct_key[idx]) == kind and str(n.get_meta("k", "")) == kind:
		return
	if idx >= remote_struct_key.size():
		remote_struct_key.resize(idx + 1)
	remote_struct_key[idx] = kind
	n.set_meta("k", kind)
	for ch in n.get_children():
		ch.queue_free()
	var mark := Sprite3D.new()
	mark.name = "Mark"
	mark.texture = _lan_gray_mark_tex()
	mark.pixel_size = 0.0218
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.render_priority = 10
	mark.position = Vector3(0, _lan_mark_h(kind), 0)
	n.add_child(mark)
	var mat := _lan_remote_mat()
	if kind == "tower":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.12
		cyl.bottom_radius = 1.42
		cyl.height = 4.2
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.position = Vector3(0, 2.1, 0)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		var bx := BoxMesh.new()
		bx.size = Vector3(2.62, 0.48, 2.62)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = bx
		mi2.position = Vector3(0, 4.45, 0)
		mi2.material_override = mat
		n.add_child(mi2)
		var gm := CylinderMesh.new()
		gm.top_radius = 0.10
		gm.bottom_radius = 0.16
		gm.height = 1.7
		var mi3 := MeshInstance3D.new()
		mi3.mesh = gm
		mi3.rotation_degrees = Vector3(90, 0, 0)
		mi3.position = Vector3(0, 5.35, 0.5)
		mi3.material_override = mat
		n.add_child(mi3)
		return
	var sz: Vector3 = GHOST_SIZES.get(kind, Vector3(2.0, 2.0, 2.0))
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	b.mesh = bm
	b.position = Vector3(0, sz.y * 0.5, 0)
	b.material_override = mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(b)

func _lan_build_camp_mark() -> void:
	if remote_root == null or not is_instance_valid(remote_root):
		return
	var cpv: Variant = remote.get("camp_pos", null)
	if cpv == null:
		return
	var p2: Vector2 = cpv
	if remote_camp_mark != null and is_instance_valid(remote_camp_mark):
		remote_camp_mark.queue_free()
	remote_camp_mark = Node3D.new()
	remote_root.add_child(remote_camp_mark)
	remote_camp_mark.position = Vector3(p2.x, 0, p2.y)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 6.2
	tm.outer_radius = 6.7
	tm.rings = 36
	tm.ring_segments = 8
	ring.mesh = tm
	ring.position = Vector3(0, 0.10, 0)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.44, 0.455, 0.48)
	rm.emission_enabled = true
	rm.emission = Color(0.028, 0.028, 0.032)
	ring.material_override = rm
	remote_camp_mark.add_child(ring)
	var card := Sprite3D.new()
	card.name = "CampCard"
	card.texture = _lan_gray_mark_tex()
	card.pixel_size = 0.0218
	card.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	card.no_depth_test = true
	card.render_priority = 10
	card.position = Vector3(0, 3.4, 0)
	remote_camp_mark.add_child(card)
	var lb := Label3D.new()
	lb.text = str(remote.get("n", "对方营地"))
	lb.font = load("res://fonts/cjk.otf")
	lb.font_size = 34
	lb.pixel_size = 0.0058
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.modulate = Color(0.74, 0.75, 0.77)
	lb.outline_size = 10
	lb.position = Vector3(0, 4.5, 0)
	remote_camp_mark.add_child(lb)
	remote_camp_lbl = lb

func _lan_clear_remote() -> void:
	for n in remote_units:
		if is_instance_valid(n):
			n.queue_free()
	remote_units.clear()
	for n2 in remote_structs:
		if is_instance_valid(n2):
			n2.queue_free()
	remote_structs.clear()
	remote_struct_key.clear()
	if remote_camp_mark != null and is_instance_valid(remote_camp_mark):
		remote_camp_mark.queue_free()
	remote_camp_mark = null
	for n3 in remote_squad_marks:
		if is_instance_valid(n3):
			n3.queue_free()
	remote_squad_marks.clear()
	remote_camp_key = ""
	remote = {}

# ---------------- 房间面板 ----------------

var lan_panel: Control
var lan_info: Label
var lan_ip_edit: LineEdit
var lan_hist_box: HBoxContainer
var lan_ip_hist: Array = []

func _lan_open_panel() -> void:
	if lan_panel == null:
		_lan_build_panel()
	lan_panel.visible = true
	_lan_refresh_panel()

func _lan_close_panel() -> void:
	if lan_panel != null:
		lan_panel.visible = false
	_lan_close()
	if phase == "menu":
		menu_panel.visible = true

func _lan_build_panel() -> void:
	lan_panel = Control.new()
	lan_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.add_child(lan_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.06, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lan_panel.add_child(bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sc.offset_left = -320
	sc.offset_right = 320
	sc.offset_top = -352
	sc.offset_bottom = 352
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lan_panel.add_child(sc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(628, 0)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	var t := Label.new()
	t.text = "局域网联机"
	t.add_theme_font_size_override("font_size", 30)
	t.add_theme_color_override("font_color", Color(0.92, 0.95, 0.72))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var hint := Label.new()
	hint.text = "同一张地图，各自守自己的营地，不能操作对方"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.62, 0.68, 0.66))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	var iprow := Label.new()
	iprow.text = "本机 IP：%s　端口：%d" % [_lan_ip(), _lan_port()]
	iprow.add_theme_font_size_override("font_size", 17)
	iprow.add_theme_color_override("font_color", Color(0.75, 0.86, 0.72))
	iprow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(iprow)
	var name_row := HBoxContainer.new()
	name_row.name = "NameRow"
	name_row.add_theme_constant_override("separation", 10)
	vb.add_child(name_row)
	var nl := Label.new()
	nl.text = "昵称"
	nl.add_theme_font_size_override("font_size", 16)
	name_row.add_child(nl)
	var ne := LineEdit.new()
	ne.text = lan_name
	ne.placeholder_text = "你的名字"
	ne.custom_minimum_size = Vector2(250, 40)
	ne.add_theme_font_size_override("font_size", 18)
	ne.text_changed.connect(func(tx: String): lan_name = tx.strip_edges())
	name_row.add_child(ne)
	var ipc := HBoxContainer.new()
	ipc.name = "IpRow"
	ipc.add_theme_constant_override("separation", 10)
	vb.add_child(ipc)
	var il := Label.new()
	il.text = "房主IP"
	il.add_theme_font_size_override("font_size", 16)
	ipc.add_child(il)
	lan_ip_edit = LineEdit.new()
	lan_ip_edit.placeholder_text = "例如 192.168.1.23"
	lan_ip_edit.custom_minimum_size = Vector2(196, 40)
	lan_ip_edit.add_theme_font_size_override("font_size", 18)
	ipc.add_child(lan_ip_edit)
	# 最近 3 个连接过的 IP，点一下就填进去
	var hb := HBoxContainer.new()
	hb.name = "IpHist"
	hb.add_theme_constant_override("separation", 6)
	ipc.add_child(hb)
	lan_hist_box = hb
	_lan_hist_refresh()
	lan_btn_host = _big_btn("创建房间（当房主）", _lan_ui_host)
	vb.add_child(lan_btn_host)
	lan_btn_join = _big_btn("用上面的 IP 加入房间", _lan_ui_join)
	vb.add_child(lan_btn_join)
	# 双方状态卡
	var card := PanelContainer.new()
	var csb := _panel_style(0.92)
	csb.content_margin_left = 12
	csb.content_margin_right = 12
	csb.content_margin_top = 8
	csb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", csb)
	vb.add_child(card)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 4)
	card.add_child(cvb)
	lan_host_line = Label.new()
	lan_host_line.text = "● 房主　未开始"
	lan_host_line.add_theme_font_size_override("font_size", 17)
	cvb.add_child(lan_host_line)
	lan_client_line = Label.new()
	lan_client_line.text = "● 客户端　未开始"
	lan_client_line.add_theme_font_size_override("font_size", 17)
	cvb.add_child(lan_client_line)
	lan_info = Label.new()
	lan_info.text = ""
	lan_info.add_theme_font_size_override("font_size", 15)
	lan_info.add_theme_color_override("font_color", Color(0.86, 0.80, 0.55))
	lan_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lan_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan_info.custom_minimum_size = Vector2(0, 40)
	vb.add_child(lan_info)
	# ---- 房主专属：地图来源 + 发送 + 开始 ----
	lan_host_sec = VBoxContainer.new()
	lan_host_sec.add_theme_constant_override("separation", 6)
	vb.add_child(lan_host_sec)
	lan_map_lbl = Label.new()
	lan_map_lbl.text = "地图：未选择（默认用上次地图）"
	lan_map_lbl.add_theme_font_size_override("font_size", 15)
	lan_map_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 0.72))
	lan_map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lan_map_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan_host_sec.add_child(lan_map_lbl)
	var maprow := HBoxContainer.new()
	maprow.add_theme_constant_override("separation", 6)
	lan_host_sec.add_child(maprow)
	lan_btn_map_cache = _small_btn("上次地图", _lan_map_use_cache, 200, 38)
	lan_btn_map_cache.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	maprow.add_child(lan_btn_map_cache)
	lan_btn_map_save = _small_btn("用已有存档", _lan_map_open_saves, 200, 40)
	lan_btn_map_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	maprow.add_child(lan_btn_map_save)
	lan_btn_map_new = _small_btn("新建地图", _lan_map_new, 200, 38)
	lan_btn_map_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	maprow.add_child(lan_btn_map_new)
	lan_save_box = VBoxContainer.new()
	lan_save_box.add_theme_constant_override("separation", 4)
	lan_save_box.visible = false
	lan_host_sec.add_child(lan_save_box)
	lan_btn_send = _big_btn("发送地图给队友", _lan_ui_begin)
	var dsb1 := _panel_style(0.55)
	lan_btn_send.add_theme_stylebox_override("disabled", dsb1)
	lan_btn_send.add_theme_color_override("font_disabled_color", Color(0.48, 0.54, 0.48))
	lan_host_sec.add_child(lan_btn_send)
	lan_btn_start = _big_btn("开始游戏（双方就绪后）", _lan_ui_start)
	var dsb2 := _panel_style(0.55)
	lan_btn_start.add_theme_stylebox_override("disabled", dsb2)
	lan_btn_start.add_theme_color_override("font_disabled_color", Color(0.48, 0.54, 0.48))
	lan_host_sec.add_child(lan_btn_start)
	vb.add_child(_big_btn("返回", _lan_ui_back))
	lan_panel.visible = false

# ---------------- 房主选地图：上次地图 / 已有存档 / 新建 ----------------

func _lan_map_use_cache() -> void:
	if lan_started:
		return
	lan_pick_for_host = false
	lan_from_save = false
	lan_world_ready = false
	lan_host_map_ok = false
	lan_src_path = ""
	var cp: String = _default_map_cache()
	if cp == "" or not FileAccess.file_exists(cp):
		lan_src_label = "内置地图（没有下载过地图）"
		lan_src_meta = {"lat": 0.0, "lon": 0.0, "size": 1400.0}
	else:
		lan_src_path = cp
		var mm := _read_map_meta(cp)
		lan_src_meta = mm if not mm.is_empty() else {"lat": 0.0, "lon": 0.0, "size": 1400.0}
		lan_src_label = "上次下载的地图" + ("（%.1f km）" % (float(lan_src_meta.get("size", 1400.0)) / 1000.0))
	if lan_save_box != null:
		lan_save_box.visible = false
	lan_status = "点「发送地图给队友」把这张地图发过去"
	_lan_refresh_panel()

func _lan_map_open_saves() -> void:
	if lan_started or lan_save_box == null:
		return
	for c in lan_save_box.get_children():
		lan_save_box.remove_child(c)
		c.queue_free()
	var worlds: Array = _list_worlds()
	if worlds.is_empty():
		var le := Label.new()
		le.text = "还没有存档，用「新建地图」开一局"
		le.add_theme_font_size_override("font_size", 14)
		le.add_theme_color_override("font_color", Color(0.72, 0.74, 0.68))
		le.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lan_save_box.add_child(le)
	else:
		var le2 := Label.new()
		le2.text = "选一个存档：房主继续自己的营地，队友在这张地图上新开"
		le2.add_theme_font_size_override("font_size", 13)
		le2.add_theme_color_override("font_color", Color(0.72, 0.74, 0.68))
		le2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lan_save_box.add_child(le2)
		for w in worlds:
			var id2: String = str(w["id"])
			var b := Button.new()
			b.text = "%s｜第 %d 天｜%d m" % [str(w["name"]), int(w["day"]), int(float(w.get("msize", 1400.0)))]
			b.custom_minimum_size = Vector2(600, 40)
			b.add_theme_font_size_override("font_size", 15)
			b.add_theme_stylebox_override("normal", _panel_style(0.95))
			b.pressed.connect(_lan_host_load_save.bind(id2))
			lan_save_box.add_child(b)
	lan_save_box.visible = true
	_lan_refresh_panel()

func _lan_host_load_save(id: String) -> void:
	if lan_role != 1 or lan_started:
		return
	var wp: String = _world_file(id)
	var wm: Dictionary = _read_world_meta(wp)
	if wm.is_empty():
		_toast("存档读不出来")
		return
	var mj: String = str(wm.get("mjson", ""))
	if mj == "" or not FileAccess.file_exists(mj):
		_toast("这个存档的地图数据丢了")
		return
	lan_save_box.visible = false
	lan_status = "正在载入存档 …"
	_lan_refresh_panel()
	lan_panel.visible = false
	_show_menu_off()
	await _load_world(id)
	if camp_pos == Vector3.ZERO:
		_toast("载入存档失败")
		_lan_open_panel()
		return
	time_scale = 0.0
	lan_from_save = true
	lan_world_ready = true
	lan_host_map_ok = true
	lan_client_map_ok = false
	lan_src_path = current_map_json
	lan_src_meta = {"lat": map_lat, "lon": map_lon, "size": map_size_m}
	lan_src_label = "存档「%s」第 %d 天（%d 栋楼）" % [map_name, day, buildings.size()]
	lan_status = "存档已载入，点「发送地图给队友」"
	_lan_open_panel()

func _lan_map_new() -> void:
	if lan_role != 1 or lan_started:
		return
	lan_pick_for_host = true
	if lan_save_box != null:
		lan_save_box.visible = false
	lan_panel.visible = false
	_show_menu_off()
	await _open_map_picker()

func _lan_ui_host() -> void:
	if _lan_host():
		_lan_refresh_panel()

func _lan_hist_load() -> void:
	var arr: Array = []
	var f := FileAccess.open("user://lan_ip_hist.txt", FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var ln := f.get_line().strip_edges()
			if ln != "" and not arr.has(ln):
				arr.append(ln)
		f.close()
	lan_ip_hist = arr

func _lan_hist_save() -> void:
	var f := FileAccess.open("user://lan_ip_hist.txt", FileAccess.WRITE)
	if f == null:
		return
	for ip in lan_ip_hist:
		f.store_line(str(ip))
	f.close()

func _lan_hist_add(ip: String) -> void:
	var v := ip.strip_edges()
	if v == "":
		return
	_lan_hist_load()
	var arr: Array = [v]
	for h in lan_ip_hist:
		if str(h) != v:
			arr.append(str(h))
	while arr.size() > 3:
		arr.pop_back()
	lan_ip_hist = arr
	_lan_hist_save()
	_lan_hist_refresh()

func _lan_hist_fill(ip: String) -> void:
	if lan_ip_edit != null and is_instance_valid(lan_ip_edit):
		lan_ip_edit.text = ip

func _lan_hist_refresh() -> void:
	if lan_hist_box == null or not is_instance_valid(lan_hist_box):
		return
	for c in lan_hist_box.get_children():
		lan_hist_box.remove_child(c)
		c.queue_free()
	_lan_hist_load()
	for i in range(mini(3, lan_ip_hist.size())):
		var ip: String = str(lan_ip_hist[i])
		var b := _small_btn(ip, Callable(self, "_lan_hist_fill").bind(ip), 104, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = "填这个 IP"
		lan_hist_box.add_child(b)

func _lan_ui_join() -> void:
	_lan_hist_add(lan_ip_edit.text)
	_lan_join(lan_ip_edit.text)
	_lan_refresh_panel()

func _lan_ui_begin() -> void:
	_lan_begin_as_host()

func _lan_ui_back() -> void:
	var in_game: bool = phase == "day" or phase == "pick" or phase == "over"
	_lan_close_panel()
	if in_game:
		if _lan_is():
			_lan_close()
		_back_to_menu()

func _lan_refresh_panel() -> void:
	if lan_info == null or not is_instance_valid(lan_info):
		return
	var role_txt := ""
	if lan_role == 1:
		role_txt = "房主"
	elif lan_role == 2:
		role_txt = "客户端"
	lan_info.text = (role_txt + "｜" if role_txt != "" else "") + lan_status
	var host_txt := "未开始"
	var client_txt := "未开始"
	var host_col := Color(0.62, 0.66, 0.64)
	var client_col := Color(0.62, 0.66, 0.64)
	if lan_role == 0:
		pass
	elif lan_role == 1:
		if not lan_host_map_ok:
			host_txt = "生成中…" if lan_status.contains("生成") else "未就绪"
			host_col = Color(0.95, 0.78, 0.35)
		else:
			host_txt = "就绪 ✔"
			host_col = Color(0.5, 0.95, 0.6)
		if _lan_peer_id() <= 0:
			client_txt = "未连接"
			client_col = Color(0.62, 0.66, 0.64)
		elif lan_client_map_ok:
			client_txt = "就绪 ✔"
			client_col = Color(0.5, 0.95, 0.6)
		else:
			if lan_map_total > 0 and lan_map_got < lan_map_total:
				client_txt = "接收地图 %d/%d" % [lan_map_got, lan_map_total]
			elif lan_status.contains("发送地图"):
				client_txt = "接收中…"
			else:
				client_txt = "未就绪"
			client_col = Color(0.95, 0.78, 0.35)
	else:
		host_col = Color(0.5, 0.95, 0.6) if lan_host_map_ok else Color(0.62, 0.66, 0.64)
		host_txt = "就绪 ✔" if lan_host_map_ok else ("未连接" if lan_role != 2 else "未就绪")
		client_col = Color(0.5, 0.95, 0.6) if lan_client_map_ok else Color(0.95, 0.78, 0.35)
		if lan_client_map_ok:
			client_txt = "就绪 ✔"
		elif lan_map_total > 0 and lan_map_got < lan_map_total:
			client_txt = "接收地图 %d/%d" % [lan_map_got, lan_map_total]
		elif lan_status.contains("生成城市"):
			client_txt = "生成中…"
		else:
			client_txt = "未就绪"
	if lan_host_line != null and is_instance_valid(lan_host_line):
		lan_host_line.text = "● 房主　" + host_txt
		lan_host_line.add_theme_color_override("font_color", host_col)
	if lan_client_line != null and is_instance_valid(lan_client_line):
		lan_client_line.text = "● 客户端　" + client_txt
		lan_client_line.add_theme_color_override("font_color", client_col)
	var in_room: bool = lan_role != 0
	if lan_btn_host != null and is_instance_valid(lan_btn_host):
		lan_btn_host.visible = not in_room
		lan_btn_host.disabled = in_room
	if lan_btn_join != null and is_instance_valid(lan_btn_join):
		lan_btn_join.visible = not in_room
		lan_btn_join.disabled = in_room
	var ip_row: Node = lan_ip_edit.get_parent() if lan_ip_edit != null and is_instance_valid(lan_ip_edit) else null
	if ip_row != null and ip_row is CanvasItem:
		(ip_row as CanvasItem).visible = not in_room
	if lan_host_sec != null and is_instance_valid(lan_host_sec):
		lan_host_sec.visible = lan_role == 1
	if lan_map_lbl != null and is_instance_valid(lan_map_lbl):
		var ml: String = lan_src_label if lan_src_label != "" else "未选择（默认用上次地图）"
		if lan_from_save:
			ml = lan_src_label
		lan_map_lbl.text = "地图：" + ml
	if lan_btn_send != null and is_instance_valid(lan_btn_send):
		# 没有队友时也能先把地图准备好（生成 + 读联机存档），队友进房时直接后台推给他
		lan_btn_send.disabled = not (lan_role == 1 and not lan_started)
	if lan_btn_start != null and is_instance_valid(lan_btn_start):
		# 没有队友时也允许房主自己先开局（队友随时可以中途进房同步）
		var _solo_can: bool = lan_role == 1 and lan_host_map_ok and _lan_peer_id() <= 0 and not lan_started
		lan_btn_start.disabled = not (_solo_can or (lan_role == 1 and lan_host_map_ok and lan_client_map_ok and _lan_peer_id() > 0 and not lan_started))

@rpc("any_peer", "call_remote", "reliable")
func net_lock(id: int) -> void:
	var bv: Variant = _lan_bld_by_id(id)
	if bv == null:
		return
	var lb: Dictionary = bv
	lb["peer_lock_until"] = Time.get_ticks_msec() / 1000.0 + 50.0
	print("LAN_LOCK ", id)

func _struct_display_name(k: String) -> String:
	if k == "tower":
		return "哨塔"
	var dd: Dictionary = BUILD_DEFS.get(k, {})
	if dd.is_empty():
		return "设施"
	return str(dd.get("name", "设施"))

func _open_ro_panel(title: String, sub: String) -> void:
	if ro_panel == null or not is_instance_valid(ro_panel):
		ro_panel = PanelContainer.new()
		ro_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		ro_panel.offset_left = 12
		ro_panel.offset_right = 372
		ro_panel.offset_top = -190
		ro_panel.offset_bottom = -12
		ro_panel.add_theme_stylebox_override("panel", _panel_style(0.96))
		ui_root.add_child(ro_panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		ro_panel.add_child(v)
		var hr := HBoxContainer.new()
		v.add_child(hr)
		ro_title = Label.new()
		ro_title.add_theme_font_size_override("font_size", 19)
		ro_title.add_theme_color_override("font_color", Color(0.74, 0.75, 0.77))
		ro_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(ro_title)
		hr.add_child(_small_btn("✕", func(): ro_panel.visible = false, 40, 30))
		ro_sub = Label.new()
		ro_sub.add_theme_font_size_override("font_size", 14)
		ro_sub.add_theme_color_override("font_color", Color(0.62, 0.64, 0.64))
		ro_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ro_sub)
		var own := Label.new()
		own.name = "Owner"
		own.add_theme_font_size_override("font_size", 14)
		own.add_theme_color_override("font_color", Color(0.58, 0.60, 0.62))
		v.add_child(own)
	ro_title.text = title
	ro_sub.text = sub
	var ow: Label = ro_panel.find_child("Owner", true, false) as Label
	if ow != null:
		ow.text = "归属：" + str(remote.get("n", "对方")) + "（只读）"
	ro_panel.visible = true

func _lan_owned(b: Dictionary) -> bool:
	if remote.is_empty():
		return false
	var cpv: Variant = remote.get("camp_pos", null)
	if cpv == null:
		return false
	var rcp: Vector2 = cpv
	return Vector2(float(b["pos"].x), float(b["pos"].z)).distance_to(rcp) < 14.0

func _lan_blocked_bld(b: Dictionary) -> bool:
	if not _lan_is():
		return false
	if float(b.get("peer_lock_until", 0.0)) > Time.get_ticks_msec() / 1000.0:
		_toast("对方正在搜这栋楼，换一栋")
		return true
	var cpv: Variant = remote.get("camp_pos", null)
	if cpv == null:
		return false
	var rc: Vector2 = cpv
	if Vector2(float(b["pos"].x), float(b["pos"].z)).distance_to(rc) < 14.0:
		_toast("这是对方的营地，不能动")
		return true
	return false

# ---------------- 联机自测（沙箱两进程互连用） ----------------

func _lan_test_mode() -> void:
	if menu_panel != null:
		menu_panel.visible = false
	if OS.has_environment("LANHOST"):
		lan_name = "房主"
		_lan_host()
		if OS.has_environment("LANREAL"):
			_lan_map_use_cache()
			var g0 := 0
			while lan_conn <= 0 and g0 < 240:
				g0 += 1
				await get_tree().create_timer(0.5).timeout
			print("LANREAL peer=", lan_conn)
			await _lan_begin_as_host()
			var g1 := 0
			while not lan_client_map_ok and g1 < 240:
				g1 += 1
				await get_tree().create_timer(0.5).timeout
			print("LANREAL client_ready=", lan_client_map_ok, " host_ok=", lan_host_map_ok)
			_lan_ui_start()
			print("LANREAL started phase=", phase)
			await get_tree().create_timer(1.0).timeout
			var hc2 := _pick_candidates()
			if hc2.size() > 0:
				_choose_hq(hc2[0])
			print("LANREAL hq=", camp_pos)
		else:
			var cp: String = _default_map_cache()
			if cp == "" or not FileAccess.file_exists(cp):
				cp = "res://maps/basel.json"
			map_lat = 0.0
			map_lon = 0.0
			map_size_m = 1400.0
			active_world_id = _next_world_id()
			active_save_path = _world_file(active_world_id)
			await _gen_city_osm(cp)
			print("LANHOST map built, waiting peer")
			var guard := 0
			while lan_conn <= 0 and guard < 240:
				guard += 1
				await get_tree().create_timer(0.5).timeout
			print("LANHOST peer present=", lan_conn)
			lan_host_map_ok = true
			await _lan_push_map({"path": cp, "meta": {"lat": map_lat, "lon": map_lon, "size": map_size_m}})
			var g2 := 0
			while not lan_client_map_ok and g2 < 240:
				g2 += 1
				await get_tree().create_timer(0.5).timeout
			print("LANHOST peer ready=", lan_client_map_ok)
			net_start.rpc_id(_lan_peer_id())
			_begin_pick()
			print("LANHOST started")
			await get_tree().create_timer(1.0).timeout
			if OS.has_environment("LANTEST_HQI"):
				_lan_test_pick_hq(int(OS.get_environment("LANTEST_HQI")))
			else:
				var hc := _pick_candidates()
				if hc.size() > 0:
					_choose_hq(hc[0])
			print("LANHOST hq=", camp_pos)
		if OS.has_environment("LANTEST"):
			await _lan_test_build_and_scav()
		if OS.has_environment("LANZTEST"):
			await _lan_zt_test()
	else:
		lan_name = "客人"
		_lan_join(str(OS.get_environment("LANCLIENT")))
	var lim: float = float(OS.get_environment("LANQUIT")) if OS.has_environment("LANQUIT") else 90.0
	await get_tree().create_timer(lim).timeout
	print("LAN_TEST_END snap=", remote_snap_n, " peers=", lan_conn)
	get_tree().quit()

func _lan_shot_panel() -> void:
	_lan_open_panel()

# ---------------- 建筑存量共享（防止同一栋楼被两人各搜一遍） ----------------

var _lan_stock_last: Dictionary = {}
var _lan_stock_out: Dictionary = {}
var _lan_bld_idx: Dictionary = {}

func _lan_bid(b: Dictionary) -> int:
	var bid: int = int(b.get("id", 0))
	if bid != 0:
		return bid
	var p: Vector3 = b["pos"]
	return int(hash(Vector2(snappedf(p.x, 0.01), snappedf(p.z, 0.01))))

func _lan_bld_by_id(id: int) -> Variant:
	if _lan_bld_idx.is_empty():
		for b in buildings:
			_lan_bld_idx[_lan_bid(b)] = b
	if _lan_bld_idx.has(id):
		return _lan_bld_idx[id]
	return null

func _lan_scan_stock() -> void:
	if not _lan_is():
		return
	for b in buildings:
		var id: int = _lan_bid(b)
		var sv: float = float(b["stock"])
		var prev: float = float(_lan_stock_last.get(id, sv))
		if absf(sv - prev) > 0.35:
			_lan_stock_last[id] = sv
			_lan_stock_out[id] = sv

func _lan_apply_stock(sv: Dictionary) -> void:
	if sv.is_empty():
		return
	for k in sv.keys():
		var bv: Variant = _lan_bld_by_id(int(k))
		if bv == null:
			continue
		var b: Dictionary = bv
		var v: float = float(sv[k])
		if v < float(b["stock"]):
			b["stock"] = v
			_lan_stock_last[int(k)] = v
			if v <= 0.0:
				b["cd"] = 45.0

func _lan_blocked_pos(p: Vector3) -> String:
	if not _lan_is():
		return ""
	var cpv: Variant = remote.get("camp_pos", null)
	if cpv != null:
		var cp: Vector2 = cpv
		if Vector2(p.x, p.z).distance_to(cp) < 14.5:
			return "对方营地里不能建"
	for n in remote_structs:
		if is_instance_valid(n):
			if Vector2(p.x, p.z).distance_to(Vector2(n.position.x, n.position.z)) < 3.6:
				return "压到对方的建筑了"
	for n2 in remote_units:
		if is_instance_valid(n2):
			if Vector2(p.x, p.z).distance_to(Vector2(n2.position.x, n2.position.z)) < 1.6:
				return "对方的人在这"
	return ""

# ---------------- 联机自测：建造 / 搜索 / 冲突 ----------------

var lan_test_id := 0
var lan_test_bld: Dictionary = {}

func _lan_test_pick_hq(idx: int) -> void:
	var cand: Array = []
	for b in buildings:
		if float(b["rad"]) < 3.2:
			continue
		var d0: float = Vector2(float(b["pos"].x), float(b["pos"].z)).length()
		if d0 < 50.0 or d0 > 210.0:
			continue
		cand.append(b)
	cand.sort_custom(func(a, c): return float(a["pos"].x) < float(c["pos"].x))
	if cand.size() > idx:
		_choose_hq(cand[idx])
		print("LANTEST picked hq idx=", idx, " pos=", cand[idx]["pos"])

func _lan_test_build_and_scav() -> void:
	await get_tree().create_timer(2.0).timeout
	var px: float = camp_pos.x + 10.0
	var pz: float = camp_pos.z
	if OS.has_environment("LANTEST_BUILDNEAR"):
		var bw := 0.0
		while remote.get("camp_pos", null) == null and bw < 6.0:
			await get_tree().create_timer(0.3).timeout
			bw += 0.3
		var rpv: Variant = remote.get("camp_pos", null)
		if rpv == null:
			rpv = Vector2(camp_pos.x + 40.0, camp_pos.z)
			remote["camp_pos"] = rpv
			print("LANTEST buildnear faked remote camp")
		px = float(rpv[0]) + 8.0
		pz = float(rpv[1])
		print("LANTEST buildnear at ", px, ",", pz)
	var r1: String = _place_block_reason(Vector3(px, 0, pz))
	print("LANTEST place wall reason=[", r1, "]")
	_make_structure("wall", px, pz, 0.0)
	await get_tree().create_timer(1.2).timeout
	var r2: String = _place_block_reason(Vector3(px + 6.0, 0, pz))
	print("LANTEST place tower reason=[", r2, "]")
	_make_structure("tower", px + 6.0, pz, 0.0)
	print("LANTEST built structs=", structures.size(), " towers=", towers.size())
	var target: Dictionary = {}
	if OS.has_environment("LANTEST_TID"):
		var tv2: Variant = _lan_bld_by_id(int(OS.get_environment("LANTEST_TID")))
		if tv2 != null:
			target = tv2
			print("LANTEST tid target ", target.get("pos", Vector3.ZERO))
	if target.is_empty() and OS.has_environment("LANTEST_SHAREDBLD"):
		var wt := 0.0
		while remote.get("camp_pos", null) == null and wt < 6.0:
			await get_tree().create_timer(0.3).timeout
			wt += 0.3
		var rp: Variant = remote.get("camp_pos", null)
		if rp != null:
			print("LANTEST shared mid base ", camp_pos, " / ", rp)
		if rp != null:
			var mid: Vector3 = Vector3((camp_pos.x + float(rp.x)) * 0.5, 0.0, (camp_pos.z + float(rp.y)) * 0.5)
			var bds := 1e9
			for b in buildings:
				if b == hq_bld:
					continue
				if float(b["rad"]) < 3.0 or float(b["stock"]) <= 0.0:
					continue
				var d1: float = Vector2(b["pos"].x - camp_pos.x, b["pos"].z - camp_pos.z).length()
				var d2: float = Vector2(b["pos"].x - float(rp.x), b["pos"].z - float(rp.y)).length()
				if d1 < 16.0 or d2 < 16.0:
					continue
				var dm: float = Vector2(b["pos"].x - mid.x, b["pos"].z - mid.z).length()
				if dm < bds:
					bds = dm
					target = b
	if target.is_empty() and lan_test_id != 0:
		var tv: Variant = _lan_bld_by_id(lan_test_id)
		if tv != null:
			target = tv
	if target.is_empty():
		var bd := 1e9
		for b in buildings:
			if b == hq_bld:
				continue
			if float(b["rad"]) < 3.0 or float(b["stock"]) <= 0.0:
				continue
			var dd: float = Vector2(b["pos"].x - camp_pos.x, b["pos"].z - camp_pos.z).length()
			if dd >= 12.0 and dd < 80.0 and dd < bd:
				bd = dd
				target = b
	lan_test_bld = target
	lan_test_id = _lan_bid(target)
	print("LANTEST scav bld id=", lan_test_id, " stock0=", float(target.get("stock", 0.0)), " rad=", float(target.get("rad", 0.0)), " at=", target.get("pos", Vector3.ZERO))
	_select_squad(0)
	_order_scavenge(target)
	var uu: int = 0
	for u in survivors:
		if is_instance_valid(u):
			uu += 1
	print("LANTEST squad0=", _squad_count(0), " survivors=", uu, " phase=", phase, " convoys=", convoys.size())
	if not convoys.is_empty():
		var l0: Node3D = convoys[0]["leader"]
		print("LANTEST leader at=", l0.position, " pathn=", convoys[0]["path"].size())
	for i in range(9):
		await get_tree().create_timer(5.0).timeout
		var tst: float = -1.0
		if not lan_test_bld.is_empty():
			tst = float(lan_test_bld["stock"])
		var carrying := 0
		if not convoys.is_empty():
			var l1: Node3D = convoys[0]["leader"]
			print("LANTEST lead t=%d s at=" % ((i + 1) * 5), l1.position, " pidx=", convoys[0]["pidx"], " pathn=", convoys[0]["path"].size())
		for u in survivors:
			if is_instance_valid(u):
				carrying += int(u.get_meta("carry_n", 0))
		print("LANTEST t=%d s structs=%d towers=%d mirror_s=%d mirror_u=%d stock=%.1f food=%d ammo=%d scrap=%d" % [
			(i + 1) * 5, structures.size(), towers.size(), remote_structs.size(), remote_units.size(), tst, food, ammo, scrap
		], " carry=", carrying, " workers=", int(lan_test_bld.get("workers", 0)) if not lan_test_bld.is_empty() else -1)


# ---------------- 丧尸同步（房主权威，双端可打、伤害累加） ----------------

func _lan_z_mirror_tick(delta: float) -> void:
	for z in zombies:
		var n: Variant = z.get("n", null)
		if n == null or not is_instance_valid(n):
			continue
		var nn: Node3D = n
		var tp: Vector3 = z.get("tp", nn.position)
		nn.position = nn.position.lerp(tp, min(1.0, delta * 9.0))
		if z.has("rot"):
			nn.rotation.y = float(z["rot"])
		if float(z.get("flash", 0.0)) > 0.0:
			z["flash"] = max(0.0, float(z["flash"]) - delta)

func _lan_z_damage(z: Dictionary, dmg: float) -> void:
	if not _lan_is() or lan_role == 1:
		z["hp"] = float(z["hp"]) - dmg
		z["flash"] = 0.2
		z["hdmg"] = float(z.get("hdmg", 0.0)) + dmg
		if float(z["hp"]) <= 0.0:
			_lan_z_kill(z)
		return
	var zid: int = int(z.get("zid", -1))
	if zid < 0:
		return
	z["flash"] = 0.2
	_lan_zdmg_acc[zid] = float(_lan_zdmg_acc.get(zid, 0.0)) + dmg

func _lan_z_kill(z: Dictionary) -> void:
	var n: Variant = z.get("n", null)
	if n != null and is_instance_valid(n):
		_damage_effect((n as Node3D).position)
		_spawn_blood_stain((n as Node3D).position)
		_sec_kill_add((n as Node3D).position)
		(n as Node3D).queue_free()
	z["n"] = null
	var zk_id: int = int(z.get("zid", -1))
	if zk_id >= 0 and _lan_zmap.has(zk_id) and _lan_zmap[zk_id] == z:
		_lan_zmap.erase(zk_id)
	zombies.erase(z)
	var z_cd: float = float(z.get("cdmg", 0.0))
	var z_hd: float = float(z.get("hdmg", 0.0))
	if _lan_is() and lan_role == 1 and _lan_peer_id() > 1 and z_cd > z_hd and z_cd > 0.0:
		scrap += 1
		net_zreward.rpc_id(_lan_peer_id(), 1, "合力击杀")
	else:
		scrap += 2
	if _lan_is() and lan_role == 1 and _lan_peer_id() > 1:
		var zid: int = int(z.get("zid", -1))
		if zid >= 0:
			net_zdie.rpc_id(_lan_peer_id(), zid)

func _lan_flush_z_dmg() -> void:
	if lan_role != 2:
		_lan_zdmg_acc.clear()
		return
	if _lan_zdmg_acc.is_empty():
		return
	for k in _lan_zdmg_acc.keys():
		net_zdmg.rpc_id(1, int(k), float(_lan_zdmg_acc[k]))
	_lan_zdmg_acc.clear()

func _lan_host_flush_z_out() -> void:
	if lan_role != 1:
		return
	if _lan_peer_id() <= 1:
		return
	for k in _lan_zatk_acc.keys():
		if OS.has_environment("LANZTEST"):
			print("LAN_Z atk uid=", int(k), " dmg=", snappedf(float(_lan_zatk_acc[k]), 0.1))
		net_zatk.rpc_id(_lan_peer_id(), int(k), float(_lan_zatk_acc[k]))
	_lan_zatk_acc.clear()
	if _lan_zcamp_acc > 0.01:
		if OS.has_environment("LANZTEST"):
			print("LAN_Z camp dmg=", snappedf(_lan_zcamp_acc, 0.1))
		net_zcamp.rpc_id(_lan_peer_id(), _lan_zcamp_acc)
		_lan_zcamp_acc = 0.0

func _lan_send_zsnap() -> void:
	if lan_role != 1:
		return
	if not _lan_linked():
		return
	if _lan_peer_id() <= 1:
		return
	var zs: Array = []
	for z in zombies:
		var n: Variant = z.get("n", null)
		if n == null or not is_instance_valid(n):
			continue
		var nn: Node3D = n
		zs.append([int(z.get("zid", -1)), nn.position.x, nn.position.z, nn.rotation.y, float(z["hp"]), str(z.get("kind", "walker"))])
	net_zsnap.rpc_id(_lan_peer_id(), zs)

func _lan_nearest_remote_unit(pos: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for u in remote_units:
		if not is_instance_valid(u) or not u.visible:
			continue
		var d: float = Vector2(u.position.x - pos.x, u.position.z - pos.z).length()
		if d < bd:
			bd = d
			best = u
	return best

@rpc("any_peer", "call_remote", "unreliable")
func net_zsnap(zs: Array) -> void:
	if lan_role != 2:
		return
	_lan_zrecv_n += 1
	var seen := {}
	for a in zs:
		var zid: int = int(a[0])
		seen[zid] = true
		var z: Dictionary = _lan_zmap.get(zid, {})
		if z.is_empty():
			_spawn_zombie(Vector3(float(a[1]), 0.0, float(a[2])), str(a[5]))
			if zombies.is_empty():
				continue
			z = zombies[zombies.size() - 1]
			z["zid"] = zid
			z["hp"] = float(a[4])
			z["tp"] = Vector3(float(a[1]), 0.0, float(a[2]))
			z["rot"] = float(a[3])
			zombies.remove_at(zombies.size() - 1)
			zombies.append(z)
			_lan_zmap[zid] = z
		else:
			z["tp"] = Vector3(float(a[1]), 0.0, float(a[2]))
			z["rot"] = float(a[3])
			z["hp"] = float(a[4])
		z["seen_ms"] = Time.get_ticks_msec()
	# 房主那边消失的丧尸要跟着清掉，否则客户端会留下"幽灵丧尸"越积越多
	var nowz: int = Time.get_ticks_msec()
	for k in _lan_zmap.keys():
		if seen.has(k):
			continue
		var z2: Dictionary = _lan_zmap[k]
		if z2.is_empty():
			_lan_zmap.erase(k)
			continue
		var n2: Variant = z2.get("n", null)
		if n2 == null or not is_instance_valid(n2):
			_lan_zmap.erase(k)
			continue
		if nowz - int(z2.get("seen_ms", nowz)) > 5000:
			(n2 as Node3D).queue_free()
			z2["n"] = null
			z2["dead"] = true
			for zi2 in range(zombies.size() - 1, -1, -1):
				if zombies[zi2] == z2:
					zombies.remove_at(zi2)
			_lan_zmap.erase(k)
	if _lan_zrecv_n % 20 == 1:
		print("LAN_Z recv n=", _lan_zrecv_n, " count=", zs.size())

@rpc("any_peer", "call_remote", "reliable")
func net_zdie(zid: int) -> void:
	if lan_role != 2:
		return
	var z: Dictionary = _lan_zmap.get(zid, {})
	if z.is_empty():
		return
	var n: Variant = z.get("n", null)
	if n != null and is_instance_valid(n):
		_damage_effect((n as Node3D).position)
		_spawn_blood_stain((n as Node3D).position)
		_sec_kill_add((n as Node3D).position)
		(n as Node3D).queue_free()
	zombies.erase(z)
	_lan_zmap.erase(zid)

@rpc("any_peer", "call_remote", "reliable")
func net_zdmg(zid: int, dmg: float) -> void:
	if lan_role != 1:
		return
	for z in zombies:
		if int(z.get("zid", -1)) == zid:
			z["hp"] = float(z["hp"]) - dmg
			z["flash"] = 0.2
			z["cdmg"] = float(z.get("cdmg", 0.0)) + dmg
			print("LAN_Z dmg zid=", zid, " dmg=", snappedf(dmg, 0.1), " hp=", snappedf(float(z["hp"]), 0.1))
			if float(z["hp"]) <= 0.0:
				_lan_z_kill(z)
			break

@rpc("any_peer", "call_remote", "reliable")
func net_zatk(uid: int, dmg: float) -> void:
	if lan_role != 2:
		return
	for u in survivors:
		if is_instance_valid(u) and int(u.get_meta("uid", -1)) == uid:
			u.set_meta("hp", float(u.get_meta("hp", UNIT_HP)) - dmg)
			if OS.has_environment("LANZTEST"):
				print("LAN_Z hurt uid=", uid, " dmg=", snappedf(dmg, 0.1), " hp=", snappedf(float(u.get_meta("hp")), 0.1))
			break

@rpc("authority", "call_remote", "reliable")
func net_zreward(n_scrap: int, why: String) -> void :
	if lan_role != 2:
		return
	scrap += n_scrap
	print("LAN_REWARD role=2 +", n_scrap, " scrap=", scrap, " why=", why)
	_toast(why + " +" + str(n_scrap) + " 废料")


@rpc("any_peer", "call_remote", "reliable")
func net_zcamp(dmg: float) -> void:
	if lan_role != 2:
		return
	camp_hp -= dmg
	if camp_hp <= 0.0:
		camp_hp = 0.0
		_game_over()

func _lan_zt_test() -> void:
	await get_tree().create_timer(2.5).timeout
	_make_structure("tower", camp_pos.x + 14.0, camp_pos.z, 0.0)
	await get_tree().create_timer(0.3).timeout
	if not towers.is_empty():
		towers[towers.size() - 1]["built"] = 1.0
		print("LANZ tower ready role=", lan_role, " at ", towers[towers.size() - 1]["node"].position)
	if lan_role == 1:
		var rcp: Variant = remote.get("camp_pos", null)
		var base: Vector3 = camp_pos
		if rcp != null:
			base = Vector3(float(rcp[0]), 0.0, float(rcp[1]))
		for i in range(4):
			var a: float = TAU * float(i) / 4.0
			_spawn_zombie(base + Vector3(cos(a) * 1.6, 0, sin(a) * 1.6), "walker")
		print("LANZ spawn4 point-blank near ", base)
		if OS.has_environment("LANWAVE"):
			_start_wave()
			print("LANZ wave fired from ", camp_pos)
		if OS.has_environment("LANBRK"):
			var nb: Dictionary = {}
			var nd := 99999.0
			for b in buildings:
				if str(b.get("role", "")) == "" and float(b["stock"]) > 0.0:
					var d: float = b["pos"].distance_to(camp_pos)
					if d < nd:
						nd = d
						nb = b
			if not nb.is_empty():
				nb["role"] = "kitchen"
				_mark_role(nb)
				for i in range(2):
					var nu: Node3D = _spawn_unit(nb["pos"], true)
					nu.set_meta("bld", nb)
					nu.set_meta("state", "work")
					nu.position = nb["pos"]
					_set_inside(nu, true)
				nb["stock"] = 0.0
				nb["stock_max"] = 1.0
				nb["workers"] = 2
				var rad3: float = float(nb["rad"])
				for i in range(16):
					var a3: float = TAU * float(i) / 16.0
					_spawn_zombie(nb["pos"] + Vector3(cos(a3) * (rad3 * 0.55), 0.0, sin(a3) * (rad3 * 0.55)), "walker")
					if not zombies.is_empty():
						zombies[zombies.size() - 1]["dmg"] = 14.0
				print("LANBRK id=", int(nb.get("id", -1)), " rad=", snappedf(rad3, 0.1), " hp=", snappedf(float(nb["hp"]), 1.0))
			var gb2: Dictionary = {}
			var gd := 99999.0
			for b in buildings:
				if str(b.get("role", "")) == "" and float(b["stock"]) > 0.0 and b != nb:
					var d2: float = b["pos"].distance_to(camp_pos)
					if d2 < gd:
						gd = d2
						gb2 = b
			if not gb2.is_empty():
				for i in range(2):
					var nu2: Node3D = _spawn_unit(gb2["pos"], true)
					nu2.set_meta("bld", gb2)
					nu2.set_meta("state", "work")
					nu2.position = gb2["pos"]
					_set_inside(nu2, true)
				gb2["stock"] = 0.0
				gb2["stock_max"] = 1.0
				gb2["workers"] = 2
				var rad4: float = float(gb2["rad"])
				for i in range(6):
					var a4: float = TAU * float(i) / 6.0
					_spawn_zombie(gb2["pos"] + Vector3(cos(a4) * (rad4 + 1.2), 0.0, sin(a4) * (rad4 + 1.2)), "walker")
				print("LANBRK2 guard id=", int(gb2.get("id", -1)), " rad=", snappedf(rad4, 0.1))
	if lan_role == 2:
		print("LANZ client survivors=", survivors.size())
	for i in range(18):
		await get_tree().create_timer(2.0).timeout
		if lan_role == 1 and i == 2 and not zombies.is_empty():
			_lan_z_damage(zombies[0], 5.0)
			print("LANZ host extra shot hp=", snappedf(float(zombies[0]["hp"]), 0.1))
		var hps := 0.0
		for z in zombies:
			hps += max(0.0, float(z["hp"]))
		if lan_role == 1:
			var ru0: Node3D = _lan_nearest_remote_unit(camp_pos, 999.0)
			print("LANZ remote units=", remote_units.size(), " pp=", int(remote.get("pp", -1)), " nearest=", ("none" if ru0 == null else str(ru0.position)))
		var fseen := 0
		for fi in range(fog_known.size()):
			if bool(fog_known[fi]):
				fseen += 1
		print("LANZ fog=%d/%d" % [fseen, fog_known.size()])
		print("LANZ t=%d role=%d n=%d hp=%.1f scrap=%d" % [(i + 1) * 2, lan_role, zombies.size(), hps, scrap])
		if lan_role == 1 and OS.has_environment("LANBRK"):
			for b in buildings:
				if str(b.get("role", "")) == "kitchen":
					print("LANBRK tick w=", int(b["workers"]), " hp=", snappedf(float(b["hp"]), 1.0), " sq=", int(b.get("squad_in", 0)), " brk=", bool(b.get("breached", false)))
		for t in towers:
			if not is_instance_valid(t["node"]):
				continue
			var mind := 9999.0
			for z in zombies:
				if is_instance_valid(z["n"]):
					mind = min(mind, t["node"].position.distance_to(z["n"].position))
			print("LANZ tower built=%.2f cd=%.2f hp=%.0f range=%.0f mind=%.1f nz=%d" % [float(t.get("built", 1.0)), float(t["cd"]), float(t["hp"]), float(t["range"]), mind, zombies.size()])
			break

