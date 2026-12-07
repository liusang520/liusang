p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 建造耗时 ----------
R('''	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "desc": "自动开火，压制夜袭"},
	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "desc": "挡路、拖住丧尸", "hp": 400.0},
	"gate": {"name": "大门", "scrap": 15, "wood": 25, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0},
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "desc": "每天 +8 食物"},
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "desc": "每天 +3 废料 +3 木料"},
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "desc": "每天 +3 研究，满 100 出疫苗"},''',
'''	"tower": {"name": "哨塔", "scrap": 40, "wood": 0, "time": 16.0, "desc": "自动开火，压制夜袭"},
	"wall": {"name": "围墙", "scrap": 0, "wood": 15, "time": 7.0, "desc": "挡路、拖住丧尸", "hp": 400.0},
	"gate": {"name": "大门", "scrap": 15, "wood": 25, "time": 12.0, "desc": "厚门，自己人进出、丧尸得啃半天", "hp": 1600.0},
	"farm": {"name": "农场", "scrap": 25, "wood": 20, "time": 14.0, "desc": "每天 +8 食物"},
	"depot": {"name": "仓库", "scrap": 20, "wood": 15, "time": 12.0, "desc": "每天 +3 废料 +3 木料"},
	"lab": {"name": "研究台", "scrap": 45, "wood": 15, "time": 18.0, "desc": "每天 +3 研究，满 100 出疫苗"},''')

# ---------- 存档：工地按未完工保存（省事，读档直接视作完工）----------
# ---------- 施工系统 ----------
R('func _build_tower_at(x: float, z: float) -> void:', '''func _mark_site(t: Dictionary) -> void:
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


func _build_tick(dt: float) -> void:
	for st in structures:
		if not _site_of(st):
			continue
		var wb: int = int(st.get("workers", 0))
		st["built"] = min(1.0, float(st["built"]) + dt * (1.0 + 0.25 * float(wb)) / max(1.0, float(st.get("bt", 10.0)))
		var lbp: Variant = st.get("site_lbl", null)
		if is_instance_valid(lbp):
			lbp.text = "施工 %d%%" % int(float(st["built"]) * 100.0)
		if float(st["built"]) >= 1.0:
			_site_complete(st)
	for t in towers:
		if not _site_of(t):
			continue
		var wb2: int = int(t.get("crew", 0))
		t["built"] = min(1.0, float(t["built"]) + dt * (1.0 + 0.25 * float(wb2)) / max(1.0, float(t.get("bt", 10.0)))
		var lbt: Variant = t.get("site_lbl", null)
		if is_instance_valid(lbt):
			lbt.text = "施工 %d%%" % int(float(t["built"]) * 100.0)
		if float(t["built"]) >= 1.0:
			_site_complete(t)


func _site_complete(t: Dictionary) -> void:
	t["built"] = 1.0
	var lbl: Variant = t.get("site_lbl", null)
	if is_instance_valid(lbl):
		lbl.text = "完工"
		lbl.modulate = Color(0.55, 1.0, 0.6)
		# 两秒后移除提示
		var tw := create_tween()
		tw.tween_interval(1.6)
		tw.tween_callback(lbl.queue_free)
	t["site_lbl"] = null
	var nm: String = str(t.get("type", "哨塔"))
	if nm == "":
		nm = "哨塔"
	_toast("%s完工 · 开始正常工作" % {"tower": "哨塔", "wall": "围墙", "gate": "大门", "farm": "农场", "depot": "仓库", "lab": "研究台"}.get(nm, "工地"))
	_play_sfx(SFX_BUILD, -4.0)
	_update_ui()


func _build_tower_at(x: float, z: float) -> void:''')

# 塔加入工地状态
R('''	towers.append({"node": n, "h": 8.6, "range": 24.0, "dmg": 5.0, "cd": 0.0, "hp": 900.0, "max": 900.0, "crew": 0, "weapon": 0})''',
'''	towers.append({"node": n, "h": 8.6, "range": 24.0, "dmg": 5.0, "cd": 0.0, "hp": 900.0, "max": 900.0, "crew": 0, "weapon": 0, "type": "tower", "built": 0.0, "bt": float(BUILD_DEFS["tower"]["time"])})
	_mark_site(towers.back())''')

# 结构加入工地状态
R('''	var hp_map := {"wall": 400.0, "farm": 520.0, "depot": 600.0, "lab": 460.0}
	var st_hp: float = hp_map.get(kind, 400.0)
	structures.append({"node": n, "type": kind, "hp": st_hp, "max": st_hp, "workers": 0})''',
'''	var hp_map := {"wall": 400.0, "farm": 520.0, "depot": 600.0, "lab": 460.0}
	var st_hp: float = hp_map.get(kind, 400.0)
	structures.append({"node": n, "type": kind, "hp": st_hp, "max": st_hp, "workers": 0, "built": 0.0, "bt": float(BUILD_DEFS.get(kind, {}).get("time", 10.0))})
	_mark_site(structures.back())''')

# gate 分支同样登记工地并 return
R('''		structures.append({"node": n, "type": "gate", "hp": 1600.0, "max": 1600.0, "workers": 0})
		return''',
'''		structures.append({"node": n, "type": "gate", "hp": 1600.0, "max": 1600.0, "workers": 0, "built": 0.0, "bt": float(BUILD_DEFS["gate"]["time"])})
		_mark_site(structures.back())
		return''')

# ---------- 建造入口：工地未完工时拒绝（建造冷却）----------
R('''func _start_build(kind: String) -> void:
	var d: Dictionary = BUILD_DEFS[kind]''',
'''func _start_build(kind: String) -> void:
	var site := _site_active()
	if not site.is_empty():
		var frac: float = float(site.get("built", 0.0))
		_toast("上一处工地还在施工（%d%%），等它完工再建" % int(frac * 100.0))
		return
	var d: Dictionary = BUILD_DEFS[kind]''')
R('_toast("拖到位置松手即建 · 再按建造可换项")', '_toast("%s · 施工约 %d 秒，完工前不能再建" % [d["name"], int(d["time"])])')

# ---------- 建造范围提示 ----------
R('''	ghost_ring.rotation_degrees = Vector3(90, 0, 0)
	ghost.add_child(ghost_ring)''',
'''	ghost_ring.rotation_degrees = Vector3(90, 0, 0)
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
	world_root.add_child(build_range_ring)''')

R('	var kind := build_choice\n	_make_structure(kind, p.x, p.z, build_rot)', '''	var kind := build_choice
	_make_structure(kind, p.x, p.z, build_rot)''')

R('''func _cancel_build() -> void:
	build_mode = false''','''func _cancel_build() -> void:
	if build_range_ring != null:
		build_range_ring.visible = false
	build_mode = false''')

# ---------- 每帧推进施工，范围内圈显示 ----------
R('''	_demo_tick(dt)''','''	_build_tick(dt)
	if build_range_ring != null:
		build_range_ring.visible = build_mode
		build_range_ring.position = Vector3(camp_pos.x, 0.3, camp_pos.z)
	_demo_tick(dt)''')

# ---------- 塔未完工不开火 ----------
R('''func _towers_tick(delta: float) -> void:
	for t in towers:
		t["cd"] -= delta''','''func _towers_tick(delta: float) -> void:
	for t in towers:
		if not _site_of(t):
			continue
		t["cd"] -= delta''')

# ---------- 每日产出跳过工地 ----------
R('''	for st in structures:
		if st["type"] == "farm":
			farm_gain += 8''','''	for st in structures:
		if _site_of(st):
			continue
		if st["type"] == "farm":
			farm_gain += 8''')

# ---------- 结构面板：施工状态 ----------
R('''	st_crew.text = ("守卫 %d 人 · 火力 ×%.2f" % [crew, 1.0 + 0.22 * crew]) if tower else ("工人 %d 人" % crew)
	st_info.text = "耐久 %d / %d" % [int(hp), int(mx)]''','''	st_crew.text = ("守卫 %d 人 · 火力 ×%.2f" % [crew, 1.0 + 0.22 * crew]) if tower else ("工人 %d 人" % crew)
	if _site_of(t):
		st_info.text = "施工中 %d%% · 派工人可加速，完工才生效" % int(float(t.get("built", 0.0)) * 100.0)
		st_btn_weapon.visible = false
		st_btn_repair.visible = false
		st_btn_demolish.visible = false
		st_btn_convert.visible = false
		return
	st_info.text = "耐久 %d / %d" % [int(hp), int(mx)]''')

# ---------- 建造菜单按钮：不可负担置灰 ----------
R('''		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 40)''',
'''		var row := _small_btn("%s   %s" % [d["name"], cost.strip_edges()], func(): _start_build(k), 560, 40)
		row.set_meta("kind", k)
		build_rows.append(row)''')
R('var build_palette: PanelContainer', 'var build_palette: PanelContainer\nvar build_rows: Array = []\nvar build_range_ring: MeshInstance3D')
R('''	build_palette.visible = not build_palette.visible''','''	build_palette.visible = not build_palette.visible
	_refresh_palette()''')
R('func _toggle_palette() -> void:', '''func _refresh_palette() -> void:
	for r in build_rows:
		var b: Button = r
		var k: String = str(b.get_meta("kind", ""))
		if k == "":
			continue
		var d: Dictionary = BUILD_DEFS[k]
		var ok: bool = int(d["scrap"]) <= scrap and int(d["wood"]) <= wood
		b.disabled = not ok
		b.modulate = Color(1, 1, 1) if ok else Color(0.55, 0.55, 0.55)


func _toggle_palette() -> void:''')

# 资源变化时刷新按钮
R('''func _update_ui() -> void:''','''func _update_ui() -> void:
	if build_palette != null and build_palette.visible:
		_refresh_palette()''')

open(p, 'w', encoding='utf-8').write(s)
print('v11c ok')
