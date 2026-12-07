p = '/home/user/Doubao/chats/38454337479053314/game/scripts/main.gd'
s = open(p, encoding='utf-8').read()
T = '\t'

def R(old, new):
    global s
    assert old in s, old[:80]
    s = s.replace(old, new, 1)

# ---------- 变量 ----------
R('var trader_panel: PanelContainer', '''var trader_panel: PanelContainer
# 车辆
var fuel := 40
var vehicles: Array = []
var selected_vehicle: Dictionary = {}
var veh_panel: PanelContainer
# 警犬
var dogs: Array = []
const DOG_MAX := 2''')

# ---------- 建造定义 ----------
R('''	"antenna": {"name": "无线电塔", "scrap": 50, "wood": 20, "time": 20.0, "desc": "每两天广播招一名幸存者", "hp": 400.0},
}''','''	"antenna": {"name": "无线电塔", "scrap": 50, "wood": 20, "time": 20.0, "desc": "每两天广播招一名幸存者", "hp": 400.0},
	"garage": {"name": "车库", "scrap": 60, "wood": 25, "time": 20.0, "desc": "造一辆车，可载人快速搜刮", "hp": 800.0},
}''')
R('''	"antenna": Vector3(2.4, 8.0, 2.4),''','''	"antenna": Vector3(2.4, 8.0, 2.4),
	"garage": Vector3(6.0, 3.2, 5.6),''')

# ---------- 车库造型 ----------
R('''	elif kind == "antenna":
		cyl(n, 0.5, 6.0, Vector3(0, 3.0, 0), Color(0.55, 0.58, 0.6))
		box(n, Vector3(3.0, 0.2, 0.4), Vector3(0, 5.4, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.4, 0.2, 3.0), Vector3(0, 5.0, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(1.6, 0.12, 1.6), Vector3(0, 6.2, 0), Color(0.35, 0.6, 0.7), 0.5)''','''	elif kind == "antenna":
		cyl(n, 0.5, 6.0, Vector3(0, 3.0, 0), Color(0.55, 0.58, 0.6))
		box(n, Vector3(3.0, 0.2, 0.4), Vector3(0, 5.4, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(0.4, 0.2, 3.0), Vector3(0, 5.0, 0), Color(0.72, 0.75, 0.78))
		box(n, Vector3(1.6, 0.12, 1.6), Vector3(0, 6.2, 0), Color(0.35, 0.6, 0.7), 0.5)
	elif kind == "garage":
		box(n, Vector3(6.0, 3.0, 0.5), Vector3(0, 1.5, -2.6), Color(0.42, 0.44, 0.47))
		box(n, Vector3(0.5, 3.0, 5.6), Vector3(-2.8, 1.5, 0), Color(0.42, 0.44, 0.47))
		box(n, Vector3(0.5, 3.0, 5.6), Vector3(2.8, 1.5, 0), Color(0.42, 0.44, 0.47))
		box(n, Vector3(6.2, 0.25, 5.8), Vector3(0, 3.1, 0), Color(0.34, 0.36, 0.39))
		box(n, Vector3(4.0, 2.2, 0.2), Vector3(0, 1.1, 2.7), Color(0.85, 0.65, 0.25), 0.4)''')
R('var hp_map := {"wall": 400.0, "wall_wire": 120.0, "wall_metal": 900.0, "wall_brick": 1600.0, "gate": 1600.0, "gate_fort": 3500.0, "farm": 520.0, "depot": 600.0, "lab": 460.0, "antenna": 400.0}',
  'var hp_map := {"wall": 400.0, "wall_wire": 120.0, "wall_metal": 900.0, "wall_brick": 1600.0, "gate": 1600.0, "gate_fort": 3500.0, "farm": 520.0, "depot": 600.0, "lab": 460.0, "antenna": 400.0, "garage": 800.0}')
R('"antenna": "无线电塔", "tower_ruin": "哨塔废墟"', '"antenna": "无线电塔", "garage": "车库", "tower_ruin": "哨塔废墟"')

# 车库完工时出车
R('''	var nm: String = str(t.get("type", "哨塔"))
	if nm == "":
		nm = "哨塔"''','''	var nm: String = str(t.get("type", "哨塔"))
	if nm == "garage":
		_spawn_vehicle(t["node"].position + Vector3(0, 0, 6.0))
	if nm == "":
		nm = "哨塔"''')

# ---------- 车辆函数 ----------
R('func _toggle_minimap() -> void:','''func _spawn_vehicle(pos: Vector3) -> void:
	var car := Node3D.new()
	car.position = pos
	world_root.add_child(car)
	box(car, Vector3(3.4, 0.8, 1.8), Vector3(0, 0.7, 0), Color(0.32, 0.5, 0.55), 0.2)
	box(car, Vector3(1.8, 0.8, 1.6), Vector3(-0.2, 1.4, 0), Color(0.35, 0.55, 0.6), 0.2)
	for wx in [-1.4, 1.4]:
		for wz in [-1.0, 1.0]:
			var wh := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.42
			cm.bottom_radius = 0.42
			cm.height = 0.4
			wh.mesh = cm
			wh.rotation_degrees = Vector3(0, 0, 90)
			wh.position = Vector3(wx, 0.45, wz)
			wh.material_override = mat(Color(0.12, 0.12, 0.13), 0.3)
			car.add_child(wh)
	box(car, Vector3(0.3, 0.2, 0.3), Vector3(1.4, 0.8, 0.5), Color(1.0, 0.9, 0.5), 0.8)
	box(car, Vector3(0.3, 0.2, 0.3), Vector3(1.4, 0.8, -0.5), Color(1.0, 0.9, 0.5), 0.8)
	vehicles.append({"node": car, "riders": [], "hp": 300.0, "max": 300.0, "fuel": 30.0, "path": [], "pidx": 0, "dest": pos, "state": "idle", "dist": 0.0})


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


func _open_vehicle(v: Dictionary) -> void:
	selected_vehicle = v
	_select_units([])
	veh_panel.visible = true
	_refresh_veh_panel()


func _close_vehicle() -> void:
	veh_panel.visible = false
	selected_vehicle = {}


func _refresh_veh_panel() -> void:
	if not veh_panel.visible or selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	veh_info.text = "耐久 %d/%d · 汽油 %d · 车上 %d 人" % [int(v["hp"]), int(v["max"]), int(v["fuel"]), v["riders"].size()]


func _veh_board() -> void:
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


func _veh_dismount() -> void:
	if selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	var p: Vector3 = v["node"].position
	for u in v["riders"]:
		if is_instance_valid(u):
			u.visible = true
			u.position = p
			u.set_meta("state", "idle")
			u.set_meta("dest", p)
	v["riders"].clear()
	_toast("全员下车")
	_refresh_veh_panel()


func _veh_repair() -> void:
	if selected_vehicle.is_empty() or scrap < 8:
		_toast("修车要 8 废料")
		return
	var v: Dictionary = selected_vehicle
	scrap -= 8
	v["hp"] = min(float(v["max"]), float(v["hp"]) + float(v["max"]) * 0.3)
	_refresh_veh_panel()


func _order_vehicle_move(w: Vector3) -> void:
	if selected_vehicle.is_empty():
		return
	var v: Dictionary = selected_vehicle
	if int(v["fuel"]) <= 0:
		_toast("没油了，找商队换汽油")
		return
	v["dest"] = w
	v["path"] = _nav_path(v["node"].position, w)
	v["pidx"] = 0
	v["state"] = "move"


func _vehicles_tick(dt: float) -> void:
	for v in vehicles:
		if str(v["state"]) != "move":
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
			v["state"] = "idle"
			continue
		var np: Vector3 = car.position + dv.normalized() * 8.0 * dt
		np = _slide_walls(np, 1.2)
		var moved: float = car.position.distance_to(np)
		car.position = np
		car.rotation.y = atan2(dv.normalized().x, dv.normalized().z)
		v["dist"] = float(v["dist"]) + moved
		if float(v["dist"]) >= 30.0:
			v["dist"] = float(v["dist"]) - 30.0
			v["fuel"] = max(0, int(v["fuel"]) - 1)
			if int(v["fuel"]) == 0:
				v["state"] = "idle"
				_toast("车没油了")


func _toggle_minimap() -> void:''')

# ---------- 面板 UI ----------
R('''	trader_panel.visible = false''','''	trader_panel.visible = false

	# 车辆面板
	veh_panel = PanelContainer.new()
	veh_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	veh_panel.offset_left = -180
	veh_panel.offset_right = 180
	veh_panel.offset_top = -130
	veh_panel.offset_bottom = 130
	veh_panel.add_theme_stylebox_override("panel", _panel_style(0.97))
	ui_root.add_child(veh_panel)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 8)
	veh_panel.add_child(vv)
	var vtt := Label.new()
	vtt.text = "车辆"
	vtt.add_theme_font_size_override("font_size", 22)
	vtt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vv.add_child(vtt)
	veh_info = Label.new()
	veh_info.add_theme_font_size_override("font_size", 15)
	vv.add_child(veh_info)
	vv.add_child(_small_btn("上车（选中队伍）", func(): _veh_board(), 320, 36))
	vv.add_child(_small_btn("下车", func(): _veh_dismount(), 320, 36))
	vv.add_child(_small_btn("修车（8 废料）", func(): _veh_repair(), 320, 36))
	vv.add_child(_big_btn("关闭", func(): _close_vehicle()))
	veh_panel.visible = false''')
R('var veh_panel: PanelContainer','var veh_panel: PanelContainer\nvar veh_info: Label')

# ---------- 点击：车辆 ----------
R('''	if not selected_units.is_empty():
		var sx1: Variant = _structure_at(w, 2.0)''','''	if not selected_vehicle.is_empty():
		_order_vehicle_move(w)
		return
	var vh0 := _vehicle_at(w, 3.0)
	if vh0 != null:
		_open_vehicle(vh0)
		return
	if not selected_units.is_empty():
		var sx1: Variant = _structure_at(w, 2.0)''')

# ---------- 丧尸啃车 ----------
R('''		var tw: Variant = _tower_near(n.position, 3.5)''','''		var vnear: Dictionary = _vehicle_near(n.position, 3.0)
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
		var tw: Variant = _tower_near(n.position, 3.5)''')

# ---------- tick 调用 ----------
R('''	_towers_tick(dt)
	_survivors_tick(dt, delta)''','''	_towers_tick(dt)
	_vehicles_tick(dt)
	_dogs_tick(dt)
	_survivors_tick(dt, delta)''')

# ---------- HUD 显示汽油 ----------
R('lbl_res.text = "人力 %d  废料 %d  木料 %d  食物 %d  弹药 %d  药品 %d  研究 %d/100" % [survivors.size(), scrap, wood, food, ammo, med, int(tech)]',
  'lbl_res.text = "人力 %d  废料 %d  木料 %d  食物 %d  弹药 %d  汽油 %d  药品 %d  研究 %d/100" % [survivors.size(), scrap, wood, food, ammo, fuel, med, int(tech)]')

# 商队加汽油兑换
R('''	tv.add_child(_small_btn("20 食物 → 15 废料", func(): _trader_deal("food", 20, "scrap", 15), 360, 36))''','''	tv.add_child(_small_btn("20 食物 → 15 废料", func(): _trader_deal("food", 20, "scrap", 15), 360, 36))
	tv.add_child(_small_btn("15 废料 → 10 汽油", func(): _trader_deal("scrap", 15, "fuel", 10), 360, 36))''')

open(p, 'w', encoding='utf-8').write(s)
print('v14a ok')
