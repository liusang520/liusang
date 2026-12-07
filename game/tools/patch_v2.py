import re
p = 'scripts/main.gd'
s = open(p, encoding='utf-8').read()

def rep(old, new, cnt=1):
    global s
    n = s.count(old)
    assert n >= 1, "NOT FOUND: " + old[:60]
    s = s.replace(old, new, cnt)

# ---------------- 变量 ----------------
rep('''var rng := RandomNumberGenerator.new()''',
'''var rng := RandomNumberGenerator.new()

# 音频
var bgm: AudioStreamPlayer
var sfx: Array = []
var groan_cd := 0.0

const SAVE_PATH := "user://deadblock_save.json"
const SFX_SHOT := "res://audio/shot.wav"
const SFX_BUILD := "res://audio/build.wav"
const BGM_DAY := "res://audio/day_bgm.wav"
const BGM_NIGHT := "res://audio/night_bgm.wav"''')

# ---------------- _ready ----------------
rep('''	_build_ui()
	_set_phase("day")''',
'''	_build_ui()
	_setup_audio()
	_set_phase("day")''')

rep('''	_toast("白天：点建筑派人搜刮，攒废料建塔，撑到夜晚")''',
'''	_toast("白天：点建筑派人搜刮，攒废料建塔，撑到夜晚")
	_load_game()''')

# ---------------- 音效系统 ----------------
rep('''# ---------------------------------------------------------------- 阶段''',
'''# ---------------------------------------------------------------- 音频
func _setup_audio() -> void:
	bgm = AudioStreamPlayer.new()
	bgm.volume_db = -14.0
	bgm.stream = load(BGM_DAY)
	add_child(bgm)
	bgm.finished.connect(_loop_bgm)
	bgm.play()
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = -7.0
		add_child(p)
		sfx.append(p)


func _loop_bgm() -> void:
	bgm.play()


func _play_sfx(path: String, vol := -7.0) -> void:
	for p in sfx:
		if not p.playing:
			p.stream = load(path)
			p.volume_db = vol
			p.play()
			return


func _switch_bgm(path: String) -> void:
	if bgm.stream != null and bgm.stream.resource_path == path:
		return
	bgm.stream = load(path)
	bgm.play()


# ---------------------------------------------------------------- 存档
func _save_game() -> void:
	var tw: Array = []
	for t in towers:
		tw.append([t["node"].position.x, t["node"].position.z])
	var d := {
		"day": day,
		"scrap": scrap,
		"food": food,
		"ammo": ammo,
		"hp": camp_hp,
		"survivors": survivors.size(),
		"towers": tw,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()


func _load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	day = int(data.get("day", 1))
	scrap = int(data.get("scrap", 70))
	food = int(data.get("food", 40))
	ammo = int(data.get("ammo", 30))
	camp_hp = float(data.get("hp", 100.0))
	var extra: int = max(0, int(data.get("survivors", 3)) - 3)
	for i in range(extra):
		_add_survivor()
	for p in data.get("towers", []):
		_build_tower_at(float(p[0]), float(p[1]))
	_toast("读取存档：第 %d 天，营地 %d" % [day, int(camp_hp)])
	return true


func _clear_save() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("deadblock_save.json"):
		dir.remove("deadblock_save.json")


func _restart() -> void:
	_clear_save()
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- 阶段''')

# ---------------- 阶段：切 BGM + 存档 ----------------
rep('''		env.ambient_light_color = Color(0.5, 0.55, 0.63)
		env.background_color = Color(0.09, 0.12, 0.16)''',
'''		env.ambient_light_color = Color(0.5, 0.55, 0.63)
		env.background_color = Color(0.09, 0.12, 0.16)
		_switch_bgm(BGM_DAY)''')

rep('''		env.ambient_light_color = Color(0.3, 0.36, 0.52)
		env.background_color = Color(0.05, 0.06, 0.1)
		_start_wave()''',
'''		env.ambient_light_color = Color(0.3, 0.36, 0.52)
		env.background_color = Color(0.05, 0.06, 0.1)
		_switch_bgm(BGM_NIGHT)
		_start_wave()''')

# ---------------- 波次与丧尸类型 ----------------
old_wave = s[s.index('# ---------------------------------------------------------------- 波次'):s.index('# ---------------------------------------------------------------- 每帧')]
new_wave = '''# ---------------------------------------------------------------- 波次
func _start_wave() -> void:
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
	for i in range(total):
		var a := rng.randf() * TAU
		var r := rng.randf_range(64.0, 88.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var kind := "walker"
		if i < brutes:
			kind = "brute"
		elif i < brutes + runners:
			kind = "runner"
		_spawn_zombie(p, kind)


func _spawn_zombie(pos: Vector3, kind := "walker") -> void:
	var base_hp: float = 12.0 + day * 3.2
	var sp: float = 1.9 + min(1.7, day * 0.12)
	var h := 2.0
	var hp := base_hp
	var dmg := 2.5
	var model := "res://models/zombies/zombie_walker.glb"
	if kind == "runner":
		model = "res://models/zombies/zombie_runner.glb"
		hp = base_hp * 0.65
		sp *= 1.55
		dmg = 2.0
		h = 1.95
	elif kind == "brute":
		model = "res://models/zombies/zombie_brute.glb"
		hp = base_hp * 2.8
		sp *= 0.68
		dmg = 6.0
		h = 3.1
	var n := Node3D.new()
	n.position = pos
	world_root.add_child(n)
	spawn_model(n, model, h, rng.randf() * TAU)
	zombies.append({"n": n, "hp": hp, "max": hp, "sp": sp, "flash": 0.0, "atk": 0.0, "dmg": dmg, "kind": kind})


'''
s = s.replace(old_wave, new_wave, 1)

# ---------------- 丧尸啃营地：伤害与低吼 ----------------
rep('\t\t\tcamp_hp -= 2.5 * delta\n\t\t\tz["atk"] += delta\n\t\t\tif z["atk"] > 1.2:\n\t\t\t\tz["atk"] = 0.0\n\t\t\t\t_damage_effect(n.position)',
'\t\t\tcamp_hp -= float(z["dmg"]) * delta\n\t\t\tz["atk"] += delta\n\t\t\tif z["atk"] > 1.2:\n\t\t\t\tz["atk"] = 0.0\n\t\t\t\t_damage_effect(n.position)\n\t\t\t\tif groan_cd <= 0.0:\n\t\t\t\t\tgroan_cd = 2.2\n\t\t\t\t\t_play_sfx("res://audio/groan.wav", -10.0)')

# ---------------- 塔开火音效 ----------------
rep('''		_beam(origin, best["n"].position + Vector3(0, 1.0, 0))
		best["flash"] = 0.2
		ammo = max(0, ammo - 1)''',
'''		_beam(origin, best["n"].position + Vector3(0, 1.0, 0))
		best["flash"] = 0.2
		ammo = max(0, ammo - 1)
		_play_sfx(SFX_SHOT, -9.0)''')

# ---------------- 塔与幸存者构造重构 ----------------
rep('''	scrap -= TOWER_COST
	build_mode = false

	var n := Node3D.new()
	n.position = Vector3(w.x, 0, w.z)
	world_root.add_child(n)
	box(n, Vector3(3.0, 1.0, 3.0), Vector3(0, 0.5, 0), Color(0.28, 0.3, 0.32))
	cyl(n, 0.55, 6.0, Vector3(0, 4.0, 0), Color(0.45, 0.47, 0.5))
	box(n, Vector3(2.6, 1.4, 2.6), Vector3(0, 7.4, 0), Color(0.3, 0.55, 0.42), 0.35)
	cyl(n, 0.9, 1.2, Vector3(0, 8.6, 0), Color(0.85, 0.35, 0.25), 0.4)

	towers.append({"node": n, "h": 8.6, "range": 24.0, "dmg": 5.0, "cd": 0.0})
	_toast("自动塔就位，剩余废料 %d" % scrap)''',
'''	scrap -= TOWER_COST
	build_mode = false
	_build_tower_at(w.x, w.z)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	_toast("自动塔就位，剩余废料 %d" % scrap)


func _build_tower_at(x: float, z: float) -> void:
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
	towers.append({"node": n, "h": 8.6, "range": 24.0, "dmg": 5.0, "cd": 0.0})''')

rep('''	food -= RECRUIT_COST
	var camp := world_root.get_node("Camp")
	var s := Node3D.new()
	var a := rng.randf() * TAU
	var p := Vector3(cos(a) * 8.5, 0, sin(a) * 8.5)
	s.position = p
	camp.add_child(s)
	capsule(s, 0.42, 1.8, Vector3(0, 0.9, 0), Color(0.9, 0.78, 0.62))
	capsule(s, 0.26, 0.5, Vector3(0, 1.95, 0), Color(0.72, 0.64, 0.54))
	s.set_meta("base", p)
	s.set_meta("phase", rng.randf() * TAU)
	survivors.append(s)
	_toast("新幸存者加入，夜里有枪声了")''',
'''	food -= RECRUIT_COST
	_add_survivor()
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()
	_toast("新幸存者加入，夜里有枪声了")


func _add_survivor() -> void:
	var camp := world_root.get_node_or_null("Camp")
	if camp == null:
		camp = world_root
	var s := Node3D.new()
	var a := rng.randf() * TAU
	var p := Vector3(cos(a) * 8.5, 0, sin(a) * 8.5)
	s.position = p
	camp.add_child(s)
	spawn_model(s, Models.CHARS[survivors.size() % Models.CHARS.size()], 2.4, rng.randf() * TAU)
	s.set_meta("base", p)
	s.set_meta("phase", rng.randf() * TAU)
	survivors.append(s)''')

rep('''	scrap -= REPAIR_COST
	camp_hp = min(camp_max, camp_hp + 25.0)''',
'''	scrap -= REPAIR_COST
	camp_hp = min(camp_max, camp_hp + 25.0)
	_play_sfx(SFX_BUILD, -8.0)
	_save_game()''')

# ---------------- 天亮存档 ----------------
rep('''			day += 1
			_set_phase("day")
			scrap += 6
			food += 4''',
'''			day += 1
			_set_phase("day")
			scrap += 6
			food += 4
			_save_game()''')

# ---------------- 结局清档 ----------------
rep('''func _game_over() -> void:
	phase = "over"''',
'''func _game_over() -> void:
	phase = "over"
	_clear_save()
	_play_sfx("res://audio/night_bgm.wav", -18.0)''')

rep('''	var again := _make_btn("重新开始", func(): get_tree().reload_current_scene())''',
'''	var again := _make_btn("重新开始", func(): _restart())''')

# ---------------- 城市更密 ----------------
rep('''			if rng.randf() < 0.18:
				continue''',
'''			if rng.randf() < 0.07:
				continue''')
rep('''			var per_lot := rng.randi_range(1, 2)''',
'''			var per_lot := rng.randi_range(2, 3)''')

# ---------------- 低吼音效钩子 ----------------
rep('''	_zombies_tick(delta)
	_towers_tick(delta)
	_survivors_tick(delta)''',
'''	_zombies_tick(delta)
	_towers_tick(delta)
	_survivors_tick(delta)
	if groan_cd > 0.0:
		groan_cd -= delta''')

open(p, 'w', encoding='utf-8').write(s)
print('patched')
