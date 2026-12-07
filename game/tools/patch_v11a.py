p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 人口上限可增长 ----------
R('const MAX_SURVIVORS := 8', 'var survivor_cap := 8')
R('for i in range(MAX_SURVIVORS):\n'+T+T+'var row := Label.new()', 'for i in range(12):\n'+T+T+'var row := Label.new()')
s = s.replace('survivors.size() >= MAX_SURVIVORS', 'survivors.size() >= survivor_cap')
s = s.replace('"人力已满（%d）" % MAX_SURVIVORS', '"人力已满（%d）" % survivor_cap')

# ---------- 顶栏齿轮：随时开设置 ----------
R(T+'lbl_hp = Label.new()\n'+T+'lbl_hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)',
  T+'var gear := _small_btn("⚙", func(): _open_settings(), 46, 34)\n'+T+'thb.add_child(gear)\n\n'
  +T+'lbl_hp = Label.new()\n'+T+'lbl_hp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)')

# ---------- 设置来源区分 ----------
R('var prev_speed := 1.0', 'var prev_speed := 1.0\nvar settings_from := "menu"')
R('''func _open_settings() -> void:
	settings_panel.visible = true
	menu_panel.visible = false
	pause_panel.visible = false''','''func _open_settings() -> void:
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
	settings_panel.visible = true
	menu_panel.visible = false
	pause_panel.visible = false''')
R('''func _close_settings() -> void:
	settings_panel.visible = false
	if phase == "menu":
		menu_panel.visible = true
	else:
		pause_panel.visible = true''','''func _close_settings() -> void:
	settings_panel.visible = false
	if settings_from == "menu":
		menu_panel.visible = true
	elif settings_from == "pause":
		pause_panel.visible = true
	else:
		time_scale = max(1.0, prev_speed)''')

# ---------- 总部：改造建筑本身，不搭营地 ----------
R('''func _choose_hq(b: Dictionary) -> void:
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
	phase = "day"''','''func _choose_hq(b: Dictionary) -> void:
	hq_bld = b
	camp_pos = Vector3(b["pos"].x, 0, b["pos"].z)
	b["role"] = "hq"
	b["stock"] = max(float(b["stock"]), 140.0)
	b["stock_max"] = max(float(b["stock_max"]), 180.0)
	_mark_role(b)
	for m in pick_marks:
		if is_instance_valid(m):
			m.queue_free()
	pick_marks.clear()
	_apply_hq()
	phase = "day"''')

# _build_camp 整体替换成 _apply_hq：只标记建筑 + 放三名幸存者
start = s.index('func _build_camp() -> void:')
end = s.index('func _begin_pick() -> void:')
s = s[:start] + '''func _apply_hq() -> void:
	if hq_bld.is_empty():
		return
	_mark_role(hq_bld)
	var sp_r: float = float(hq_bld["rad"]) + 3.0
	for i in range(3):
		var a := TAU * float(i) / 3.0 + 0.4
		_spawn_unit(camp_pos + Vector3(cos(a) * sp_r, 0, sin(a) * sp_r))
	survivor_cap = 8


''' + s[end:]

# 载入时用 _apply_hq
R(T*3+'_build_camp()\n'+T*3+'_set_phase("day")', T*3+'_apply_hq()\n'+T*3+'_set_phase("day")')
R(T*2+'_build_camp()\n'+T*2+'cam_target = camp_pos', T*2+'_apply_hq()\n'+T*2+'cam_target = camp_pos')

# 角色标记函数（供总部/设施共用）
R('func _begin_pick() -> void:', '''func _role_color(role: String) -> Color:
	var cs := {"hq": Color(0.95, 0.8, 0.25), "depot": Color(0.55, 0.75, 0.95), "shelter": Color(0.6, 0.9, 0.6), "kitchen": Color(0.95, 0.6, 0.35), "lab": Color(0.5, 0.85, 0.9), "clinic": Color(0.95, 0.65, 0.75)}
	return cs.get(role, Color(0.8, 0.8, 0.8))


func _role_name(role: String) -> String:
	var cs := {"hq": "总部", "depot": "仓库", "shelter": "避难所", "kitchen": "厨房", "lab": "研究站", "clinic": "医务室"}
	return cs.get(role, "未改造")


func _mark_role(b: Dictionary) -> void:
	var bn: Node3D = b["node"]
	if not is_instance_valid(bn):
		return
	var oldm := bn.get_node_or_null("RoleMark")
	if oldm != null:
		oldm.queue_free()
	var mk := Node3D.new()
	mk.name = "RoleMark"
	bn.add_child(mk)
	var role := str(b.get("role", ""))
	if role == "":
		return
	var col := _role_color(role)
	box(mk, Vector3(1.2, 0.9, 1.2), Vector3(0, float(b["h"]) + 0.35, 0), col, 0.5)
	var rr := MeshInstance3D.new()
	rr.mesh = CylinderMesh.new()
	(rr.mesh as CylinderMesh).top_radius = 0.12
	(rr.mesh as CylinderMesh).bottom_radius = 0.12
	(rr.mesh as CylinderMesh).height = 4.0
	rr.material_override = mat(col, 0.6)
	rr.position = Vector3(0, float(b["h"]) + 2.6, 0)
	mk.add_child(rr)
	var lb := Label3D.new()
	lb.text = _role_name(role)
	lb.font = load("res://fonts/cjk.otf")
	lb.font_size = 56
	lb.pixel_size = 0.02
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = col
	lb.outline_size = 12
	lb.no_depth_test = true
	lb.position = Vector3(0, float(b["h"]) + 4.6, 0)
	mk.add_child(lb)


func _begin_pick() -> void:''')

open(p, 'w', encoding='utf-8').write(s)
print('hq/settings patch ok')
