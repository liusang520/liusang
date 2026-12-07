p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 变量 ----------
R('var camp_pos', 'var camp_pos') if 'var camp_pos' in s else None
R('var camp_hp := 100.0', '''var camp_hp := 100.0
var camp_pos := Vector3.ZERO
var hq_bld: Dictionary = {}
var pick_marks: Array = []''')

# ---------- _ready：先加载/选基地 ----------
R('''	_build_env()
	_build_camera()
	_gen_city()
	_build_camp()
	_build_ui()
	_setup_audio()
	_set_phase("day")
	if OS.has_environment("SHOT"):
		_shot_mode()
	_toast("选中幸存者 → 点建筑派人搜刮，点地面调动，夜里开枪守营")
	_load_game()''','''	_build_env()
	_build_camera()
	_gen_city()
	_build_ui()
	_setup_audio()
	var loaded := _load_game()
	if loaded:
		_build_camp()
		_set_phase("day")
	else:
		_begin_pick()
	if OS.has_environment("SHOT"):
		_shot_mode()
	if loaded:
		_toast("读档 · 第 %d 天 · 总部已就位" % day)
	else:
		_toast("选一处发光的建筑作为总部，点它开工")''')

# ---------- 选基地 ----------
R('func _build_camp() -> void:', '''func _begin_pick() -> void:
	phase = "pick"
	_build_pick_marks()
	cam_dist = 46.0
	cam_target = Vector3.ZERO
	_update_camera()


func _pick_candidates() -> Array:
	var scored: Array = []
	for b in buildings:
		var rad: float = float(b["rad"])
		if rad < 2.6:
			continue
		var d0: float = Vector2(b["pos"].x, b["pos"].z).length()
		if d0 > 26.0 or d0 < 4.0:
			continue
		var near := 999.0
		for ob in buildings:
			if ob == b:
				continue
			near = min(near, Vector2(ob["pos"].x - b["pos"].x, ob["pos"].z - b["pos"].z).length() - float(ob["rad"]))
		scored.append({"b": b, "score": near - d0 * 0.15})
	scored.sort_custom(func(a, c): return float(a["score"]) > float(c["score"]))
	var out: Array = []
	for i in range(min(4, scored.size())):
		out.append(scored[i]["b"])
	return out


func _build_pick_marks() -> void:
	for m in pick_marks:
		if is_instance_valid(m):
			m.queue_free()
	pick_marks.clear()
	for b in _pick_candidates():
		var n := Node3D.new()
		n.position = b["pos"] + Vector3(0, 0.4, 0)
		world_root.add_child(n)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = float(b["rad"]) + 1.2
		tm.outer_radius = float(b["rad"]) + 2.0
		tm.rings = 36
		ring.mesh = tm
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = Color(0.35, 1.0, 0.6, 0.9)
		ring.material_override = mm
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.position = Vector3(0, -0.35, 0)
		n.add_child(ring)
		var lbl := Label3D.new()
		lbl.text = "总部候选"
		lbl.font_size = 64
		lbl.pixel_size = 0.02
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(0.55, 1.0, 0.7)
		lbl.outline_size = 12
		lbl.position = Vector3(0, float(b["h"]) + 3.0, 0)
		lbl.no_depth_test = true
		n.add_child(lbl)
		var arrow := box(n, Vector3(0.9, 0.9, 2.6), Vector3(0, float(b["h"]) + 1.2, 0), Color(0.4, 1.0, 0.6), 0.3)
		arrow.rotation_degrees = Vector3(-90, 0, 0)
		pick_marks.append(n)


func _choose_hq(b: Dictionary) -> void:
	hq_bld = b
	camp_pos = Vector3(b["pos"].x, 0, b["pos"].z)
	b["role"] = "hq"
	b["stock"] = max(float(b["stock"]), 140.0)
	b["stock_max"] = max(float(b["stock_max"]), 180.0)
	for m in pick_marks:
		if is_instance_valid(m):
			m.queue_free()
	pick_marks.clear()
	_build_camp()
	phase = "day"
	scrap = 70
	food = 40
	ammo = 40
	wood = 40
	cam_target = camp_pos
	cam_dist = 26.0
	_update_camera()
	_set_phase("day")
	_toast("总部设在这里 · 先把周围的楼清出来，再拉围墙")
	print("HQ_DEBUG at ", camp_pos)


func _build_camp() -> void:''')

# ---------- 营地挪到总部 ----------
R(T+'var camp := Node3D.new()\n'+T+'camp.name = "Camp"\n'+T+'world_root.add_child(camp)',
  T+'var camp := Node3D.new()\n'+T+'camp.name = "Camp"\n'+T+'camp.position = Vector3(camp_pos.x, 0, camp_pos.z)\n'+T+'world_root.add_child(camp)')
R(T+'# 中央指挥帐篷\n'+T+'var tent := spawn_model(camp, "res://models/props/tent.glb", 4.6, 0.0)\n'+T+'if tent != null:\n'+T*2+'tent.position = Vector3.ZERO',
  T+'# 中央指挥帐篷（有总部建筑时让位）\n'+T+'if hq_bld.is_empty():\n'+T*2+'var tent := spawn_model(camp, "res://models/props/tent.glb", 4.6, 0.0)\n'+T*2+'if tent != null:\n'+T*3+'tent.position = Vector3.ZERO\n'
  +T+'else:\n'+T*2+'var hq_lbl := Label3D.new()\n'+T*2+'hq_lbl.text = "总部"\n'+T*2+'hq_lbl.font_size = 72\n'+T*2+'hq_lbl.pixel_size = 0.022\n'+T*2+'hq_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED\n'+T*2+'hq_lbl.modulate = Color(0.95, 0.85, 0.4)\n'+T*2+'hq_lbl.outline_size = 14\n'+T*2+'hq_lbl.no_depth_test = true\n'+T*2+'hq_lbl.position = Vector3(0, float(hq_bld["h"]) + 4.0, 0)\n'+T*2+'camp.add_child(hq_lbl)')
R(T+T+'var a := TAU * float(i) / 3.0 + 0.4\n'+T+T+'_spawn_unit(Vector3(cos(a) * 5.5, 0, sin(a) * 5.5))',
  T+T+'var a := TAU * float(i) / 3.0 + 0.4\n'+T+T+'var off := Vector3(cos(a) * 5.5, 0, sin(a) * 5.5)\n'+T+T+'_spawn_unit(camp_pos + off)')

# ---------- 点击：pick 阶段 ----------
R('''func _handle_tap(sp: Vector2) -> void:
	var w := _screen_to_world(sp)''','''func _handle_tap(sp: Vector2) -> void:
	var w := _screen_to_world(sp)
	if phase == "pick":
		for b in _pick_candidates():
			if Vector2(b["pos"].x - w.x, b["pos"].z - w.z).length() < float(b["rad"]) + 2.5:
				_choose_hq(b)
				return
		_toast("点发绿光的候选建筑作为总部")
		return''')

# ---------- 放置范围以营地为中心 ----------
R(T+'if Vector2(p.x, p.z).length() > 34.0:\n'+T*2+'return false', T+'if Vector2(p.x - camp_pos.x, p.z - camp_pos.z).length() > 34.0:\n'+T*2+'return false')
R(T+'if Vector2(p.x, p.z).length() > 34.0:\n'+T*2+'_toast("超出营地范围（34 米内），往回收一点")', T+'if Vector2(p.x - camp_pos.x, p.z - camp_pos.z).length() > 34.0:\n'+T*2+'_toast("超出营地范围（34 米内），往回收一点")')

# ---------- 丧尸/单位/招募 以营地为中心 ----------
R(T*2+'var aim := Vector3.ZERO', T*2+'var aim: Vector3 = camp_pos')
R(T+T*2+'_spawn_zombie(Vector3(cos(a) * 22.0, 0, sin(a) * 22.0), "walker")', T+T*2+'_spawn_zombie(camp_pos + Vector3(cos(a) * 22.0, 0, sin(a) * 22.0), "walker")')
R(T+'_spawn_unit(Vector3(cos(a) * 8.5, 0, sin(a) * 8.5))', T+'_spawn_unit(camp_pos + Vector3(cos(a) * 8.5, 0, sin(a) * 8.5))')
s = s.replace('u.get_meta("home", Vector3.ZERO)', 'u.get_meta("home", camp_pos)')

# ---------- 存档带总部坐标 ----------
R(T*2+'"hp": camp_hp,\n'+T*2+'"survivors": survivors.size(),',
  T*2+'"hp": camp_hp,\n'+T*2+'"hqx": camp_pos.x,\n'+T*2+'"hqz": camp_pos.z,\n'+T*2+'"survivors": survivors.size(),')
R(T+'camp_hp = float(data.get("hp", 100.0))',
  T+'camp_hp = float(data.get("hp", 100.0))\n'
  +T+'camp_pos = Vector3(float(data.get("hqx", 0.0)), 0.0, float(data.get("hqz", 0.0)))\n'
  +T+'hq_bld = {}\n'
  +T+'for hb in buildings:\n'+T*2+'if Vector2(hb["pos"].x - camp_pos.x, hb["pos"].z - camp_pos.z).length() < 2.0:\n'+T*3+'hq_bld = hb\n'+T*3+'hb["role"] = "hq"')

# ---------- 修复塔守卫撤人 ----------
R(T+T+T+'if bool(u.get_meta("towerg", false)) and int(u.get_meta("tslot", -1)) == 0:',
  T+T+T+'if bool(u.get_meta("towerg", false)):')

# ---------- _process：pick 阶段冻结 ----------
R('''func _process(delta: float) -> void:
	if phase == "over":
		return''','''func _process(delta: float) -> void:
	if phase == "over" or phase == "pick":
		return''')

open(p, 'w', encoding='utf-8').write(s)
print('pick patch ok')
